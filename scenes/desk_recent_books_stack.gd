class_name DeskRecentBooksStack
extends Node3D

const MAX_RECENT_BOOKS: int = 3
const MATERIAL_TEX_SIZE: int = 256
const BASE_BOOK_LENGTH: float = 0.285
const BASE_BOOK_WIDTH: float = 0.205
const BASE_BOOK_THICKNESS: float = 0.036
const MIN_BOOK_THICKNESS: float = 0.022
const MAX_BOOK_THICKNESS: float = 0.056
const STACK_GAP_Y: float = 0.0005
const HOVER_LIFT_Y: float = 0.004
const HOVER_SLIDE_Z: float = 0.004
const HOVER_TWEEN_SEC: float = 0.12

# Base ortonormal (det = +1) que deita o livro fechado horizontalmente sobre o tampo:
# local +X (espessura) -> +Y (cima), local +Y (altura) -> -Z, local +Z (lombada) -> -X.
const FLAT_BOOK_BASIS: Basis = Basis(
	Vector3(0.0, 1.0, 0.0),
	Vector3(0.0, 0.0, -1.0),
	Vector3(-1.0, 0.0, 0.0)
)

static var _fallback_material_factory: ProceduralMaterialFactory = null

var _material_factory: ProceduralMaterialFactory = null
var _books_holder: Node3D = null
var _contact_shadow: MeshInstance3D = null
var _stack_entries: Array[Dictionary] = []
var _hovered_index: int = -1


func _ready() -> void:
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	_ensure_containers()


static func _get_fallback_material_factory() -> ProceduralMaterialFactory:
	if _fallback_material_factory == null:
		_fallback_material_factory = ProceduralMaterialFactory.new()
	return _fallback_material_factory


func _ensure_containers() -> void:
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	if _contact_shadow == null:
		_contact_shadow = MeshInstance3D.new()
		_contact_shadow.name = "StackContactShadow"
		var shadow_plane: PlaneMesh = PlaneMesh.new()
		shadow_plane.size = Vector2(BASE_BOOK_WIDTH + 0.09, BASE_BOOK_LENGTH + 0.09)
		_contact_shadow.mesh = shadow_plane
		_contact_shadow.material_override = _material_factory.get_contact_shadow_sdf_material(
			"rounded_rect",
			0.52
		)
		_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		_contact_shadow.position = Vector3(0.0, 0.0015, 0.0)
		_contact_shadow.visible = false
		add_child(_contact_shadow)
	if _books_holder == null:
		_books_holder = Node3D.new()
		_books_holder.name = "RecentBooksHolder"
		add_child(_books_holder)


func set_material_factory(factory: ProceduralMaterialFactory) -> void:
	_material_factory = factory if factory != null else _get_fallback_material_factory()
	if _contact_shadow != null:
		_contact_shadow.material_override = _material_factory.get_contact_shadow_sdf_material(
			"rounded_rect",
			0.52
		)


func configure_recent_books(entries: Array[Dictionary]) -> void:
	_ensure_containers()
	clear_stack()

	var count: int = mini(entries.size(), MAX_RECENT_BOOKS)
	if count <= 0:
		return

	var edges_mat: StandardMaterial3D = _material_factory.get_paper_material(
		"page_edges",
		MATERIAL_TEX_SIZE
	)
	var y_cursor: float = 0.0

	for idx: int in range(count):
		var entry: Dictionary = entries[idx]
		var source_id: String = str(entry.get("source_id", "")).strip_edges()
		var title: String = str(entry.get("title", source_id)).strip_edges()
		var raw_key: String = str(entry.get("book_key", source_id)).strip_edges()
		var book_key: String = raw_key if not raw_key.is_empty() else ("recent_%d" % idx)
		var page_count: int = maxi(int(entry.get("page_count", 1)), 1)
		var dominant_color_hex: String = str(entry.get("dominant_color", "")).strip_edges()

		var thickness_factor: float = ShelfBookGroup.compute_thickness_factor(page_count)
		var thickness: float = clampf(
			BASE_BOOK_THICKNESS * thickness_factor,
			MIN_BOOK_THICKNESS,
			MAX_BOOK_THICKNESS
		)
		var tier_scale: float = 1.0 - float(idx) * 0.035
		var book_len: float = BASE_BOOK_LENGTH * tier_scale
		var book_wid: float = BASE_BOOK_WIDTH * tier_scale
		var book_size: Vector3 = Vector3(thickness, book_len, book_wid)

		var yaw_mag_deg: float = 3.2 + float(posmod(_stable_hash(book_key), 28)) * 0.1
		var yaw_sign: float = -1.0 if idx % 2 == 1 else 1.0
		var yaw_rad: float = deg_to_rad(yaw_mag_deg * yaw_sign)
		var offset_x: float = (float(posmod(_stable_hash(book_key + ":x"), 11)) - 5.0) * 0.0012
		var offset_z: float = (float(posmod(_stable_hash(book_key + ":z"), 11)) - 5.0) * 0.0012

		var center_y: float = y_cursor + thickness * 0.5
		var book_center: Vector3 = Vector3(offset_x, center_y, offset_z)
		var book_basis: Basis = Basis(Vector3.UP, yaw_rad) * FLAT_BOOK_BASIS

		var rib_count: int = ShelfBlock.BOOK_RIB_VARIANTS[
			posmod(_stable_hash(book_key + ":rib"), ShelfBlock.BOOK_RIB_VARIANTS.size())
		]
		var book_node: MeshInstance3D = MeshInstance3D.new()
		book_node.name = "RecentBook_%02d" % idx
		book_node.mesh = ShelfBlock.get_closed_book_mesh(book_size, rib_count)
		var mesh_scale: Vector3 = ShelfBlock.get_closed_book_mesh_scale(book_size)
		book_node.transform = Transform3D(book_basis * Basis.from_scale(mesh_scale), book_center)
		book_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF

		var base_cover_mat: StandardMaterial3D = _material_factory.get_book_cover_material(
			book_key,
			MATERIAL_TEX_SIZE
		)
		var applied_cover_mat: StandardMaterial3D = base_cover_mat
		if not dominant_color_hex.is_empty() and Color.html_is_valid(dominant_color_hex):
			var tint_mat: StandardMaterial3D = base_cover_mat.duplicate() as StandardMaterial3D
			var dom_col: Color = Color.html(dominant_color_hex)
			tint_mat.albedo_color = dom_col.lerp(Color.WHITE, 0.25)
			applied_cover_mat = tint_mat
		book_node.set_surface_override_material(0, applied_cover_mat)
		book_node.set_surface_override_material(1, edges_mat)
		_books_holder.add_child(book_node)

		_stack_entries.append({
			"index": idx,
			"source_id": source_id,
			"title": title,
			"book_key": book_key,
			"center": book_center,
			"basis": book_basis,
			"half_extents": book_size * 0.5,
			"node": book_node,
			"cover_mat": applied_cover_mat,
			"tween": null,
		})
		y_cursor += thickness + STACK_GAP_Y

	if _contact_shadow != null:
		_contact_shadow.visible = true


func set_hovered_book(index: int) -> void:
	var target_index: int = index if (index >= 0 and index < _stack_entries.size()) else -1
	if target_index == _hovered_index:
		return
	if _hovered_index >= 0 and _hovered_index < _stack_entries.size():
		_apply_hover_offset(_hovered_index, false)
	_hovered_index = target_index
	if _hovered_index >= 0:
		_apply_hover_offset(_hovered_index, true)


func get_hovered_book_index() -> int:
	return _hovered_index


func _apply_hover_offset(index: int, hovered: bool) -> void:
	if index < 0 or index >= _stack_entries.size():
		return
	var entry: Dictionary = _stack_entries[index]
	var prev_tween_var: Variant = entry.get("tween", null)
	if prev_tween_var is Tween and (prev_tween_var as Tween).is_valid():
		(prev_tween_var as Tween).kill()
	entry["tween"] = null
	var node_var: Variant = entry.get("node", null)
	if not (node_var is Node3D) or not is_instance_valid(node_var):
		return
	var node_ref: Node3D = node_var as Node3D
	var base_pos: Vector3 = entry["center"] as Vector3
	var target_pos: Vector3 = base_pos + (Vector3(0.0, HOVER_LIFT_Y, HOVER_SLIDE_Z) if hovered else Vector3.ZERO)
	if is_inside_tree():
		var tw: Tween = create_tween()
		tw.set_trans(Tween.TRANS_CUBIC)
		tw.set_ease(Tween.EASE_OUT)
		tw.tween_property(node_ref, "position", target_pos, HOVER_TWEEN_SEC)
		tw.tween_callback(func() -> void:
			if index >= 0 and index < _stack_entries.size():
				_stack_entries[index]["tween"] = null
		)
		entry["tween"] = tw
	else:
		node_ref.position = target_pos


func clear_stack() -> void:
	_hovered_index = -1
	var mats_to_release: Array = []
	for entry: Dictionary in _stack_entries:
		var tw_var: Variant = entry.get("tween", null)
		if tw_var is Tween and (tw_var as Tween).is_valid():
			(tw_var as Tween).kill()
		entry["tween"] = null
		if entry.has("cover_mat"):
			mats_to_release.append(entry["cover_mat"])
		var node_var: Variant = entry.get("node", null)
		if node_var is Node3D and is_instance_valid(node_var):
			var node_ref: Node3D = node_var as Node3D
			if node_ref is MeshInstance3D:
				var mi: MeshInstance3D = node_ref as MeshInstance3D
				if mi.mesh != null:
					for s_idx: int in range(mi.mesh.get_surface_count()):
						mi.set_surface_override_material(s_idx, null)
				mi.material_override = null
			var parent_ref: Node = node_ref.get_parent()
			if parent_ref != null:
				parent_ref.remove_child(node_ref)
			node_ref.free()
	_stack_entries.clear()
	mats_to_release.clear()
	if _contact_shadow != null:
		_contact_shadow.visible = false


func get_book_count() -> int:
	return _stack_entries.size()


func get_book_local_center(index: int) -> Vector3:
	if index < 0 or index >= _stack_entries.size():
		return Vector3.ZERO
	return _stack_entries[index]["center"] as Vector3


func get_book_world_center(index: int) -> Vector3:
	if index < 0 or index >= _stack_entries.size():
		return Vector3.ZERO
	var world_xf: Transform3D = global_transform if is_inside_tree() else transform
	return world_xf * (_stack_entries[index]["center"] as Vector3)


func pick_book_world(
	world_origin: Vector3,
	world_dir: Vector3,
	max_dist: float = 10.0
) -> Dictionary:
	if _stack_entries.is_empty() or max_dist <= 0.0:
		return {"hit": false}
	if world_dir.length_squared() <= ShelfPicking.EPSILON * ShelfPicking.EPSILON:
		return {"hit": false}

	var world_xf: Transform3D = global_transform if is_inside_tree() else transform
	var inv_xf: Transform3D = world_xf.affine_inverse()
	var local_origin: Vector3 = inv_xf * world_origin
	var local_dir_raw: Vector3 = inv_xf.basis * world_dir.normalized()
	var local_dir_len: float = local_dir_raw.length()
	if local_dir_len <= ShelfPicking.EPSILON:
		return {"hit": false}
	var local_dir: Vector3 = local_dir_raw / local_dir_len
	var local_max_dist: float = max_dist * local_dir_len

	var best_dist: float = local_max_dist + 1.0
	var best_entry: Dictionary = {}

	for entry: Dictionary in _stack_entries:
		var search_limit: float = best_dist if not best_entry.is_empty() else local_max_dist
		var t_hit: float = ShelfPicking.intersect_ray_obb(
			local_origin,
			local_dir,
			entry["center"] as Vector3,
			entry["basis"] as Basis,
			entry["half_extents"] as Vector3,
			search_limit
		)
		if t_hit >= 0.0 and t_hit < best_dist:
			best_dist = t_hit
			best_entry = entry

	if best_entry.is_empty():
		return {"hit": false}

	return {
		"hit": true,
		"source_id": str(best_entry.get("source_id", "")),
		"index": int(best_entry.get("index", -1)),
		"distance": best_dist / local_dir_len,
	}


static func _stable_hash(text: String) -> int:
	var h: int = 2166136261
	for idx: int in range(text.length()):
		h = ((h ^ text.unicode_at(idx)) * 16777619) & 0x7FFFFFFF
	return h
