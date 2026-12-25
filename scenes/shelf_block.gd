class_name ShelfBlock
extends Node3D

const COLLISION_LAYER_SHELF: int = 1
const COLLISION_LAYER_BOOK: int = 2

const SHELF_WIDTH: float = 1.9
const SHELF_HEIGHT: float = ShelfBookGroup.DEFAULT_SHELF_HEIGHT
const SHELF_DEPTH: float = 0.42
const FRAME_THICKNESS: float = ShelfBookGroup.DEFAULT_FRAME_THICKNESS
const HIDDEN_Y_MARGIN: float = 0.6
const RISE_DURATION_SEC: float = 0.65
const SINK_DURATION_SEC: float = 0.35

const SHELF_LEVEL_COUNT: int = ShelfBookGroup.MIN_SHELF_ROWS
const BOOK_BASE_WIDTH: float = 0.105
const BOOK_MIN_WIDTH: float = 0.068
const BOOK_COMPACT_MIN_WIDTH: float = 0.032
const BOOK_MAX_WIDTH: float = 0.205
const BOOK_BASE_HEIGHT: float = 0.36
const BOOK_BASE_DEPTH: float = 0.28
const CLOSED_BOOK_MESH_BASE_SIZE: Vector3 = Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)
const BOOK_RIB_VARIANTS: Array[int] = [0, 3, 4, 5]
const BOOK_GAP_X: float = 0.024
const BOOK_TILT_CLEARANCE: float = 0.018
const BOOK_HOVER_PULL_Z: float = 0.055
const BOOK_HOVER_LIFT_Y: float = 0.032
const BOOK_HOVER_TWEEN_SEC: float = 0.12

const BOOK_NUDGE_MIN_METERS: float = 0.045
const BOOK_NUDGE_MAX_METERS: float = 0.07
const BOOK_NUDGE_TWEEN_SEC: float = 0.42
const MATERIAL_TEX_SIZE: int = 256

const BOOK_FALL_TIP_SEC: float = 0.14
const BOOK_FALL_DROP_SEC: float = 0.30

const FRAME_COLOR_HIGHLIGHT: Color = Color(0.18, 0.16, 0.13, 1.0)
const LABEL_COLOR_NORMAL: Color = Color(0.84, 0.79, 0.70, 1.0)
const LABEL_COLOR_HIGHLIGHT: Color = Color(1.0, 0.88, 0.62, 1.0)
const ROW_LABEL_COLOR_NORMAL: Color = Color(0.84, 0.79, 0.69, 0.96)
const ROW_LABEL_COLOR_HIGHLIGHT: Color = Color(0.98, 0.89, 0.70, 1.0)

const MAX_BOOK_POSTIT_TABS: int = PostitQuery.DEFAULT_MAX_SHELF_TABS

static var _postit_tab_mesh: BoxMesh = null
static var _postit_materials: Dictionary = {}
static var _fallback_material_factory: ProceduralMaterialFactory = null
static var _closed_book_meshes: Dictionary = {}
static var _shelf_wood_meshes: Dictionary = {}

var projection: ShelfProjection = null
var _material_factory: ProceduralMaterialFactory = null
var _active_tween: Tween = null
var _frame_material: StandardMaterial3D = null
var _frame_highlight_material: StandardMaterial3D = null
var _frame_meshes: Array[MeshInstance3D] = []
var _trim_material: StandardMaterial3D = null
var _header_label: Label3D = null
var _row_labels: Array[Label3D] = []
var _hitbox_shape: CollisionShape3D = null
var _books_root: Node3D = null
var _book_entries: Array[Dictionary] = []
var _is_highlighted: bool = false
var _hovered_book_index: int = -1
var _level_count: int = SHELF_LEVEL_COUNT
var _shelf_height: float = SHELF_HEIGHT
var _labeled_row_count: int = 0


func configure(
	p_projection: ShelfProjection,
	p_material_factory: ProceduralMaterialFactory = null
) -> void:
	projection = p_projection
	if p_material_factory != null:
		_material_factory = p_material_factory
	elif _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	if projection != null:
		name = "Shelf_%s" % projection.shelf_id.replace(":", "_")
	_build_visuals()


static func _get_fallback_material_factory() -> ProceduralMaterialFactory:
	if _fallback_material_factory == null:
		_fallback_material_factory = ProceduralMaterialFactory.new()
	return _fallback_material_factory


func get_projection() -> ShelfProjection:
	return projection


func get_shelf_height() -> float:
	return _shelf_height


func get_level_count() -> int:
	return _level_count


func get_watcher_peek_y() -> float:
	return clampf(_shelf_height * 0.72, 1.65, 2.35)


func get_book_count() -> int:
	return _book_entries.size()


static func get_postit_material(color: String) -> StandardMaterial3D:
	var key: String = PostitQuery.normalize_color(color)
	if _postit_materials.has(key):
		return _postit_materials[key] as StandardMaterial3D
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Postit3DLayout.get_color_albedo(key)
	mat.roughness = Postit3DLayout.ROUGHNESS
	mat.emission_enabled = true
	mat.emission = Postit3DLayout.get_color_emission(key)
	mat.emission_energy_multiplier = Postit3DLayout.EMISSION_ENERGY
	_postit_materials[key] = mat
	return mat


static func get_postit_tab_mesh() -> BoxMesh:
	if _postit_tab_mesh == null:
		_postit_tab_mesh = BoxMesh.new()
		_postit_tab_mesh.size = Postit3DLayout.TAB_SIZE
	return _postit_tab_mesh


static func get_closed_book_mesh(_size: Vector3, rib_count: int) -> ArrayMesh:
	var safe_ribs: int = clampi(rib_count, 0, ProceduralMeshBakery.BOOK_MAX_RIBS)
	var cache_key: String = str(safe_ribs)
	if not _closed_book_meshes.has(cache_key):
		_closed_book_meshes[cache_key] = ProceduralMeshBakery.build_closed_book_mesh(
			CLOSED_BOOK_MESH_BASE_SIZE,
			safe_ribs,
			701
		)
	return _closed_book_meshes[cache_key] as ArrayMesh


static func get_closed_book_mesh_scale(size: Vector3) -> Vector3:
	return Vector3(
		size.x / CLOSED_BOOK_MESH_BASE_SIZE.x,
		size.y / CLOSED_BOOK_MESH_BASE_SIZE.y,
		size.z / CLOSED_BOOK_MESH_BASE_SIZE.z
	)


static func resolve_book_rib_count(book_key: String) -> int:
	var stable_hash: int = book_key.strip_edges().hash()
	return BOOK_RIB_VARIANTS[posmod(stable_hash, BOOK_RIB_VARIANTS.size())]


func refresh_book_postit_tabs(book_index: int, tabs: Array[Dictionary]) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	_clear_book_postit_nodes(entry)
	if tabs.is_empty():
		return

	var body_variant: Variant = entry.get("body", null)
	if not (body_variant is StaticBody3D) or not is_instance_valid(body_variant):
		return
	var body: StaticBody3D = body_variant as StaticBody3D
	var book_size: Vector3 = entry.get("size", Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)) as Vector3

	var nodes: Array = []
	var limit: int = mini(tabs.size(), MAX_BOOK_POSTIT_TABS)
	for tab_idx: int in range(limit):
		var tab: Dictionary = tabs[tab_idx]
		var edge: String = str(tab.get("edge", "none"))
		var tab_node: MeshInstance3D = MeshInstance3D.new()
		tab_node.name = "PostitTab_%02d" % tab_idx
		tab_node.mesh = get_postit_tab_mesh()
		tab_node.material_override = get_postit_material(str(tab.get("color", PostitQuery.DEFAULT_COLOR)))
		tab_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		tab_node.position = Postit3DLayout.compute_shelf_tab_local_pos(
			book_size,
			float(tab.get("page_ratio", 0.5)),
			edge,
			tab_idx
		)
		tab_node.rotation = Postit3DLayout.compute_shelf_tab_local_rotation(edge)
		body.add_child(tab_node)
		nodes.append(tab_node)
	entry["postit_nodes"] = nodes


func _clear_book_postit_nodes(entry: Dictionary) -> void:
	var nodes_variant: Variant = entry.get("postit_nodes", [])
	if nodes_variant is Array:
		for node_variant: Variant in (nodes_variant as Array):
			if node_variant is Node and is_instance_valid(node_variant):
				var tab_node: Node = node_variant as Node
				var tab_parent: Node = tab_node.get_parent()
				if tab_parent != null:
					tab_parent.remove_child(tab_node)
				tab_node.queue_free()
	entry["postit_nodes"] = []


func get_book_group(book_index: int) -> ShelfBookGroup:
	if book_index < 0 or book_index >= _book_entries.size():
		return null
	var entry: Dictionary = _book_entries[book_index]
	var group_variant: Variant = entry.get("group", null)
	if group_variant is ShelfBookGroup:
		return group_variant as ShelfBookGroup
	return null


func get_book_item(book_index: int) -> ShelfItem:
	if book_index < 0 or book_index >= _book_entries.size():
		return null
	var entry: Dictionary = _book_entries[book_index]
	var item_variant: Variant = entry.get("preview_item", null)
	if item_variant is ShelfItem:
		return item_variant as ShelfItem
	return null


func get_book_node(book_index: int) -> StaticBody3D:
	if book_index < 0 or book_index >= _book_entries.size():
		return null
	var entry: Dictionary = _book_entries[book_index]
	var body_variant: Variant = entry.get("body", null)
	if body_variant is StaticBody3D and is_instance_valid(body_variant):
		return body_variant as StaticBody3D
	return null


func get_book_size(book_index: int) -> Vector3:
	if book_index < 0 or book_index >= _book_entries.size():
		return Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)
	return _book_entries[book_index].get(
		"size",
		Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)
	) as Vector3


func get_book_rib_count(book_index: int) -> int:
	if book_index < 0 or book_index >= _book_entries.size():
		return resolve_book_rib_count("")
	return int(_book_entries[book_index].get("rib_count", resolve_book_rib_count("")))


func is_book_fallen(book_index: int) -> bool:
	if book_index < 0 or book_index >= _book_entries.size():
		return false
	return bool(_book_entries[book_index].get("fallen", false))


func get_fall_candidate_indices() -> Array[int]:
	var candidates: Array[int] = []
	for idx: int in range(_book_entries.size()):
		var entry: Dictionary = _book_entries[idx]
		if bool(entry.get("carried", false)) or bool(entry.get("fallen", false)):
			continue
		if idx == _hovered_book_index:
			continue
		candidates.append(idx)
	return candidates


func get_nudge_candidates() -> Array[Dictionary]:
	var candidates: Array[Dictionary] = []
	for idx: int in range(_book_entries.size()):
		var entry: Dictionary = _book_entries[idx]
		if bool(entry.get("carried", false)) or bool(entry.get("fallen", false)):
			continue
		if bool(entry.get("nudged", false)) or idx == _hovered_book_index:
			continue

		var body_variant: Variant = entry.get("body", null)
		if not (body_variant is StaticBody3D) or not is_instance_valid(body_variant):
			continue
		var body: StaticBody3D = body_variant as StaticBody3D
		if not body.visible or get_book_group(idx) == null or get_book_item(idx) == null:
			continue
		var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
		if not is_equal_approx(body.position.z, base_pos.z):
			continue

		candidates.append({
			"key": get_book_nudge_key(idx),
			"world_pos": body.global_position,
			"item_index": idx,
			"level": int(entry.get("level", 0)),
		})
	return candidates


func get_book_nudge_key(book_index: int) -> String:
	if book_index < 0 or book_index >= _book_entries.size():
		return ""
	var shelf_id: String = projection.shelf_id if projection != null else name
	return "%s:%d:%d" % [shelf_id, get_instance_id(), book_index]


func nudge_book(book_index: int, distance: float) -> bool:
	if book_index < 0 or book_index >= _book_entries.size():
		return false
	var entry: Dictionary = _book_entries[book_index]
	if bool(entry.get("carried", false)) or bool(entry.get("fallen", false)):
		return false
	if bool(entry.get("nudged", false)):
		return false

	var body_variant: Variant = entry.get("body", null)
	if not (body_variant is StaticBody3D) or not is_instance_valid(body_variant):
		return false

	var body: StaticBody3D = body_variant as StaticBody3D
	var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
	var offset: float = clampf(distance, BOOK_NUDGE_MIN_METERS, BOOK_NUDGE_MAX_METERS)
	_kill_book_tween(entry)
	entry["nudged"] = true
	entry["nudge_offset"] = offset

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_SINE)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(body, "position:z", base_pos.z - offset, BOOK_NUDGE_TWEEN_SEC)
	entry["tween"] = tween
	return true


func drop_book(book_index: int, on_impact: Callable = Callable()) -> bool:
	if book_index < 0 or book_index >= _book_entries.size():
		return false
	var entry: Dictionary = _book_entries[book_index]
	if bool(entry.get("carried", false)) or bool(entry.get("fallen", false)):
		return false

	var body_variant: Variant = entry.get("body", null)
	if not (body_variant is StaticBody3D) or not is_instance_valid(body_variant):
		return false

	var body: StaticBody3D = body_variant as StaticBody3D
	if _hovered_book_index == book_index:
		_hovered_book_index = -1

	_kill_book_tween(entry)
	entry["fallen"] = true
	entry["nudged"] = false
	entry["nudge_offset"] = 0.0

	var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
	var book_size: Vector3 = entry.get("size", Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)) as Vector3
	var yaw_offset: float = deg_to_rad(float(((book_index * 29) % 36) - 18))
	var z_offset: float = -0.44 - float((book_index * 13) % 7) * 0.025
	var x_jitter: float = float(((book_index * 17) % 9) - 4) * 0.015

	var tip_pos: Vector3 = Vector3(base_pos.x, base_pos.y - 0.02, -0.26)
	var tip_rot: Vector3 = Vector3(deg_to_rad(-24.0), yaw_offset * 0.35, deg_to_rad(14.0))

	var floor_pos: Vector3 = Vector3(
		clampf(base_pos.x + x_jitter, -SHELF_WIDTH * 0.45, SHELF_WIDTH * 0.45),
		book_size.x * 0.5 + 0.005,
		z_offset
	)
	var floor_rot: Vector3 = Vector3(0.0, yaw_offset, PI * 0.5)
	entry["fallen_pos"] = floor_pos
	entry["fallen_rot"] = floor_rot

	_set_book_material_highlight(entry, false)

	var tween: Tween = create_tween()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(body, "position", tip_pos, BOOK_FALL_TIP_SEC)
	tween.tween_property(body, "rotation", tip_rot, BOOK_FALL_TIP_SEC)

	tween.chain()
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_QUAD)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(body, "position", floor_pos, BOOK_FALL_DROP_SEC)
	tween.tween_property(body, "rotation", floor_rot, BOOK_FALL_DROP_SEC)

	if on_impact.is_valid():
		tween.chain().tween_callback(on_impact)

	entry["tween"] = tween
	return true


func restore_fallen_book(book_index: int) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	entry["fallen"] = false
	entry["nudged"] = false
	entry["nudge_offset"] = 0.0
	_kill_book_tween(entry)
	var body_variant: Variant = entry.get("body", null)
	if body_variant is StaticBody3D and is_instance_valid(body_variant):
		var body: StaticBody3D = body_variant as StaticBody3D
		body.position = entry.get("base_pos", Vector3.ZERO) as Vector3
		body.rotation = entry.get("base_rotation", Vector3.ZERO) as Vector3


func set_highlighted(enabled: bool) -> void:
	if _is_highlighted == enabled:
		return
	_is_highlighted = enabled
	if enabled and _frame_material != null and _frame_highlight_material == null:
		_frame_highlight_material = _frame_material.duplicate() as StandardMaterial3D
		_frame_highlight_material.albedo_color = FRAME_COLOR_HIGHLIGHT
	for frame_mesh: MeshInstance3D in _frame_meshes:
		if is_instance_valid(frame_mesh):
			frame_mesh.material_override = (
				_frame_highlight_material if enabled else _frame_material
			)
	if _header_label != null:
		_header_label.modulate = LABEL_COLOR_HIGHLIGHT if enabled else LABEL_COLOR_NORMAL
	for row_lbl: Label3D in _row_labels:
		if is_instance_valid(row_lbl):
			row_lbl.modulate = ROW_LABEL_COLOR_HIGHLIGHT if enabled else ROW_LABEL_COLOR_NORMAL


func set_book_highlighted(book_index: int, enabled: bool) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	if enabled and bool(entry.get("carried", false)):
		return
	if enabled and _hovered_book_index != -1 and _hovered_book_index != book_index:
		_apply_book_hover_state(_hovered_book_index, false)
	_apply_book_hover_state(book_index, enabled)
	if enabled:
		_hovered_book_index = book_index
	elif _hovered_book_index == book_index:
		_hovered_book_index = -1


func clear_book_highlights() -> void:
	if _hovered_book_index != -1:
		_apply_book_hover_state(_hovered_book_index, false)
		_hovered_book_index = -1


func set_book_carried(book_index: int, carried: bool) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	entry["carried"] = carried
	entry["fallen"] = false
	entry["nudged"] = false
	entry["nudge_offset"] = 0.0

	if carried and _hovered_book_index == book_index:
		_hovered_book_index = -1

	_kill_book_tween(entry)

	var body_variant: Variant = entry.get("body", null)
	if body_variant is StaticBody3D and is_instance_valid(body_variant):
		var body: StaticBody3D = body_variant as StaticBody3D
		var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
		body.position = base_pos
		body.rotation = entry.get("base_rotation", Vector3.ZERO) as Vector3
		body.visible = not carried

	_set_book_material_highlight(entry, false)

	var shape_variant: Variant = entry.get("shape", null)
	if shape_variant is CollisionShape3D and is_instance_valid(shape_variant):
		(shape_variant as CollisionShape3D).disabled = carried


func get_hidden_y() -> float:
	return -_shelf_height - HIDDEN_Y_MARGIN


func rise_to(target_y: float = 0.0, delay_sec: float = 0.0) -> void:
	_kill_active_tween()
	_set_all_colliders_disabled(false)
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	if delay_sec > 0.0:
		tween.tween_interval(delay_sec)
	tween.tween_property(self, "position:y", target_y, RISE_DURATION_SEC)


func sink_and_free(delay_sec: float = 0.0) -> void:
	_kill_active_tween()
	clear_book_highlights()
	set_highlighted(false)
	_set_all_colliders_disabled(true)
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	if delay_sec > 0.0:
		tween.tween_interval(delay_sec)
	tween.tween_property(self, "position:y", get_hidden_y(), SINK_DURATION_SEC)
	tween.tween_callback(queue_free)


func cancel_and_free_immediately() -> void:
	_kill_active_tween()
	_kill_all_book_tweens()
	_set_all_colliders_disabled(true)
	queue_free()


func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _kill_book_tween(entry: Dictionary) -> void:
	var tween_variant: Variant = entry.get("tween", null)
	if tween_variant is Tween:
		var book_tween: Tween = tween_variant as Tween
		if book_tween.is_valid():
			book_tween.kill()
	entry["tween"] = null


func _kill_all_book_tweens() -> void:
	for entry: Dictionary in _book_entries:
		_kill_book_tween(entry)


func _set_all_colliders_disabled(disabled: bool) -> void:
	if _hitbox_shape != null and is_instance_valid(_hitbox_shape):
		_hitbox_shape.disabled = disabled
	for entry: Dictionary in _book_entries:
		var shape_variant: Variant = entry.get("shape", null)
		if shape_variant is CollisionShape3D and is_instance_valid(shape_variant):
			var is_carried: bool = bool(entry.get("carried", false))
			(shape_variant as CollisionShape3D).disabled = disabled or is_carried


func _apply_book_hover_state(book_index: int, enabled: bool) -> void:
	if book_index < 0 or book_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[book_index]
	var body_variant: Variant = entry.get("body", null)
	if not (body_variant is StaticBody3D) or not is_instance_valid(body_variant):
		return

	var body: StaticBody3D = body_variant as StaticBody3D
	var is_fallen: bool = bool(entry.get("fallen", false))
	_kill_book_tween(entry)

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	if is_fallen:
		var fallen_pos: Vector3 = entry.get("fallen_pos", body.position) as Vector3
		var target_y: float = fallen_pos.y + BOOK_HOVER_LIFT_Y if enabled else fallen_pos.y
		tween.tween_property(body, "position:y", target_y, BOOK_HOVER_TWEEN_SEC)
	else:
		var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
		var nudge_offset: float = float(entry.get("nudge_offset", 0.0))
		var target_z: float = base_pos.z - nudge_offset
		if enabled:
			target_z -= BOOK_HOVER_PULL_Z
		tween.tween_property(body, "position:z", target_z, BOOK_HOVER_TWEEN_SEC)
	entry["tween"] = tween

	_set_book_material_highlight(entry, enabled)


func _set_book_material_highlight(entry: Dictionary, enabled: bool) -> void:
	var mesh_variant: Variant = entry.get("mesh", null)
	var material_variant: Variant = entry.get("material", null)
	if not (mesh_variant is MeshInstance3D) or not (material_variant is StandardMaterial3D):
		return
	var mesh_node: MeshInstance3D = mesh_variant as MeshInstance3D
	var shared_material: StandardMaterial3D = material_variant as StandardMaterial3D
	if not is_instance_valid(mesh_node):
		return

	if enabled:
		var hover_variant: Variant = entry.get("hover_material", null)
		var hover_material: StandardMaterial3D = null
		if hover_variant is StandardMaterial3D:
			hover_material = hover_variant as StandardMaterial3D
		else:
			hover_material = shared_material.duplicate() as StandardMaterial3D
			var base_color: Color = entry.get(
				"base_color",
				SourceRecord.DEFAULT_SPINE_COLOR
			) as Color
			hover_material.albedo_color = entry.get("hover_color", base_color) as Color
			hover_material.emission_enabled = true
			hover_material.emission = entry.get("hover_color", base_color) as Color
			hover_material.emission_energy_multiplier = 0.22
			entry["hover_material"] = hover_material
		mesh_node.set_surface_override_material(0, hover_material)
	else:
		mesh_node.set_surface_override_material(0, null)
		entry["hover_material"] = null


func _build_visuals() -> void:
	_kill_all_book_tweens()
	_book_entries.clear()
	_row_labels.clear()
	_hovered_book_index = -1
	_frame_meshes.clear()
	_frame_highlight_material = null
	for child: Node in get_children():
		child.queue_free()
	_is_highlighted = false

	var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(projection)
	var row_layout: Dictionary = ShelfBookGroup.build_shelf_rows(groups, ShelfBookGroup.MAX_SHELF_ROWS)
	var has_labeled_rows: bool = bool(row_layout.get("has_labeled_rows", false))

	_level_count = clampi(
		int(row_layout.get("level_count", SHELF_LEVEL_COUNT)),
		ShelfBookGroup.MIN_SHELF_ROWS,
		ShelfBookGroup.MAX_SHELF_ROWS
	)
	_shelf_height = ShelfBookGroup.compute_shelf_height(_level_count, SHELF_HEIGHT, FRAME_THICKNESS)
	var rows: Array = row_layout.get("rows", []) as Array
	_labeled_row_count = rows.size() if has_labeled_rows else 0

	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	_frame_material = _material_factory.get_wood_material("shelf_wood", 512)

	_trim_material = StandardMaterial3D.new()
	_trim_material.albedo_color = Color(0.56, 0.45, 0.27, 1.0)
	_trim_material.metallic = 0.32
	_trim_material.roughness = 0.54

	_build_frame()
	if has_labeled_rows:
		_build_labeled_row_books(rows)
	else:
		_build_sequential_books(groups)
	_build_header_label()
	_build_hitbox()


func _build_frame() -> void:
	var frame_root: Node3D = Node3D.new()
	frame_root.name = "Frame"
	add_child(frame_root)

	var shelf_y_positions: PackedFloat32Array = PackedFloat32Array()
	for level: int in range(1, _level_count):
		shelf_y_positions.append(_get_level_surface_y(level) - FRAME_THICKNESS * 0.5)

	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = "ShelfWoodMesh"
	var mesh_cache_key: String = "%s:%s:%s" % [
		str(SHELF_WIDTH),
		str(_shelf_height),
		str(SHELF_DEPTH),
	]
	for shelf_y: float in shelf_y_positions:
		mesh_cache_key += ":%s" % str(shelf_y)
	if not _shelf_wood_meshes.has(mesh_cache_key):
		_shelf_wood_meshes[mesh_cache_key] = ProceduralMeshBakery.build_shelf_wood_mesh(
			SHELF_WIDTH,
			_shelf_height,
			SHELF_DEPTH,
			shelf_y_positions,
			FRAME_THICKNESS * 0.75,
			FRAME_THICKNESS,
			0.03,
			0.004
		)
	mesh_instance.mesh = _shelf_wood_meshes[mesh_cache_key] as ArrayMesh
	mesh_instance.material_override = _frame_material
	frame_root.add_child(mesh_instance)
	_frame_meshes.append(mesh_instance)


func _build_sequential_books(groups: Array[ShelfBookGroup]) -> void:
	_books_root = Node3D.new()
	_books_root.name = "BooksRoot"
	add_child(_books_root)

	var inner_width: float = SHELF_WIDTH - FRAME_THICKNESS * 2.0 - 0.14
	var left_edge_x: float = inner_width * 0.5
	var right_edge_x: float = -inner_width * 0.5

	var level: int = 0
	var cursor_x: float = left_edge_x

	for idx: int in range(groups.size()):
		var group: ShelfBookGroup = groups[idx]
		var thickness_factor: float = ShelfBookGroup.compute_thickness_factor(group.page_count)
		var book_width: float = clampf(BOOK_BASE_WIDTH * thickness_factor, BOOK_MIN_WIDTH, BOOK_MAX_WIDTH)
		var height_factor: float = 0.90 + float((idx * 7) % 5) * 0.05
		var book_height: float = BOOK_BASE_HEIGHT * height_factor

		if cursor_x - book_width < right_edge_x and cursor_x < left_edge_x:
			level += 1
			cursor_x = left_edge_x
		if level >= _level_count:
			break

		var pos_x: float = cursor_x - book_width * 0.5
		var remaining_width: float = cursor_x - book_width - right_edge_x
		var last_in_row: bool = idx == groups.size() - 1
		if not last_in_row:
			var next_group: ShelfBookGroup = groups[idx + 1]
			var next_width: float = clampf(
				BOOK_BASE_WIDTH * ShelfBookGroup.compute_thickness_factor(next_group.page_count),
				BOOK_MIN_WIDTH,
				BOOK_MAX_WIDTH
			)
			last_in_row = cursor_x - book_width - BOOK_GAP_X - next_width < right_edge_x
		cursor_x -= book_width + BOOK_GAP_X
		_spawn_book_node(
			group,
			level,
			pos_x,
			book_width,
			book_height,
			last_in_row and remaining_width >= BOOK_TILT_CLEARANCE
		)


func _build_labeled_row_books(rows: Array) -> void:
	_books_root = Node3D.new()
	_books_root.name = "BooksRoot"
	add_child(_books_root)

	var inner_width: float = SHELF_WIDTH - FRAME_THICKNESS * 2.0 - 0.14

	for row_idx: int in range(rows.size()):
		if row_idx >= _level_count:
			break
		var row_dict: Dictionary = rows[row_idx] as Dictionary
		var level: int = _level_count - 1 - row_idx
		var row_name: String = str(row_dict.get("row_name", ""))
		_build_row_label(level, row_name, row_idx)

		var raw_books_var: Variant = row_dict.get("books", [])
		if not (raw_books_var is Array):
			continue
		var row_books: Array[ShelfBookGroup] = []
		for b_var: Variant in (raw_books_var as Array):
			if b_var is ShelfBookGroup:
				row_books.append(b_var as ShelfBookGroup)
		if row_books.is_empty():
			continue

		var desired_widths: Array[float] = []
		var total_desired: float = 0.0
		for book: ShelfBookGroup in row_books:
			var w: float = clampf(
				BOOK_BASE_WIDTH * ShelfBookGroup.compute_thickness_factor(book.page_count),
				BOOK_MIN_WIDTH,
				BOOK_MAX_WIDTH
			)
			desired_widths.append(w)
			total_desired += w
		total_desired += BOOK_GAP_X * float(maxi(row_books.size() - 1, 0))

		var width_scale: float = 1.0
		if total_desired > inner_width and total_desired > 0.001:
			width_scale = inner_width / total_desired
		var row_gap: float = maxf(BOOK_GAP_X * width_scale, 0.006)

		var final_widths: Array[float] = []
		for desired_w: float in desired_widths:
			final_widths.append(maxf(desired_w * width_scale, BOOK_COMPACT_MIN_WIDTH))

		var x_positions: Array[float] = ShelfBookGroup.compute_row_book_x_positions(
			final_widths,
			inner_width,
			row_gap
		)

		for local_idx: int in range(x_positions.size()):
			var group: ShelfBookGroup = row_books[local_idx]
			var book_width: float = final_widths[local_idx]
			var book_idx_seed: int = _book_entries.size()
			var height_factor: float = 0.90 + float((book_idx_seed * 7) % 5) * 0.05
			var book_height: float = BOOK_BASE_HEIGHT * height_factor
			var right_edge_x: float = -inner_width * 0.5
			var remaining_width: float = (
				x_positions[local_idx] - book_width * 0.5 - right_edge_x
			)
			var allow_tilt: bool = (
				local_idx == x_positions.size() - 1
				and remaining_width >= BOOK_TILT_CLEARANCE
			)
			_spawn_book_node(
				group,
				level,
				x_positions[local_idx],
				book_width,
				book_height,
				allow_tilt
			)


func _spawn_book_node(
	group: ShelfBookGroup,
	level: int,
	pos_x: float,
	book_width: float,
	book_height: float,
	allow_tilt: bool = false
) -> void:
	var idx: int = _book_entries.size()
	var jitter: Dictionary = ProceduralAtmosphereProfile.compute_shelf_book_jitter(
		group.source_id,
		allow_tilt
	)
	var height_scale: float = float(jitter.get("height_scale", 1.0))
	var depth_offset: float = float(jitter.get("depth_offset", 0.0))
	var tilt_rad: float = deg_to_rad(float(jitter.get("tilt_deg", 0.0)))
	var book_size: Vector3 = Vector3(book_width, book_height * height_scale, BOOK_BASE_DEPTH)
	var surface_y: float = _get_level_surface_y(level)
	var base_pos: Vector3 = Vector3(
		pos_x,
		surface_y + book_size.y * 0.5 * cos(tilt_rad)
			+ book_size.x * 0.5 * absf(sin(tilt_rad)),
		-0.02 + depth_offset
	)

	var book_body: StaticBody3D = StaticBody3D.new()
	book_body.name = "Book_%02d" % idx
	book_body.position = base_pos
	book_body.rotation.z = tilt_rad
	book_body.collision_layer = COLLISION_LAYER_BOOK
	book_body.collision_mask = 0

	var first_anchor_id: String = ""
	if not group.items.is_empty() and group.items[0].anchor != null:
		first_anchor_id = group.items[0].anchor.id

	book_body.set_meta("shelf_block", self)
	book_body.set_meta("item_index", idx)
	book_body.set_meta("source_id", group.source_id)
	book_body.set_meta("book_key", group.source_id)
	book_body.set_meta("anchor_id", first_anchor_id)
	book_body.set_meta("page_count", group.page_count)
	book_body.set_meta("shelf_row", group.shelf_row)

	var base_color: Color = _mood_darken_spine_color(group.spine_color)
	var hover_color: Color = base_color.lightened(0.24)
	var book_key: String = group.source_id
	var rib_count: int = resolve_book_rib_count(book_key)
	var book_mat: StandardMaterial3D = _material_factory.get_book_cover_material(
		book_key,
		MATERIAL_TEX_SIZE
	)
	var page_edges_mat: StandardMaterial3D = _material_factory.get_paper_material(
		"page_edges",
		MATERIAL_TEX_SIZE
	)

	var mesh_node: MeshInstance3D = MeshInstance3D.new()
	mesh_node.name = "SpineMesh"
	mesh_node.mesh = get_closed_book_mesh(book_size, rib_count)
	mesh_node.scale = get_closed_book_mesh_scale(book_size)
	mesh_node.rotation.y = PI
	mesh_node.set_surface_override_material(0, book_mat)
	mesh_node.set_surface_override_material(1, page_edges_mat)
	book_body.add_child(mesh_node)

	var trim_node: MeshInstance3D = MeshInstance3D.new()
	trim_node.name = "SpineTrim"
	var trim_mesh: BoxMesh = BoxMesh.new()
	trim_mesh.size = Vector3(book_size.x + 0.004, 0.012, 0.006)
	trim_node.mesh = trim_mesh
	trim_node.material_override = _trim_material
	trim_node.position = Vector3(0.0, book_size.y * 0.30, -book_size.z * 0.5 + 0.002)
	book_body.add_child(trim_node)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "BookCollider"
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = book_size
	shape_node.shape = box_shape
	book_body.add_child(shape_node)

	_books_root.add_child(book_body)
	_book_entries.append({
		"body": book_body,
		"mesh": mesh_node,
		"material": book_mat,
		"hover_material": null,
		"shape": shape_node,
		"group": group,
		"preview_item": group.build_cover_preview_item(),
		"item_index": idx,
		"level": level,
		"size": book_size,
		"rib_count": rib_count,
		"base_pos": base_pos,
		"base_rotation": Vector3(0.0, 0.0, tilt_rad),
		"fallen_pos": base_pos,
		"fallen_rot": Vector3.ZERO,
		"base_color": base_color,
		"hover_color": hover_color,
		"book_key": book_key,
		"tween": null,
		"carried": false,
		"fallen": false,
		"nudged": false,
		"nudge_offset": 0.0,
		"postit_nodes": [],
	})


func _build_row_label(level: int, raw_row_name: String, row_idx: int) -> void:
	var truncated: String = ShelfBookGroup.truncate_row_label(raw_row_name)
	if truncated.is_empty():
		return

	var row_label: Label3D = Label3D.new()
	row_label.name = "RowLabel_%02d" % row_idx
	row_label.text = truncated
	row_label.double_sided = false
	row_label.font_size = 24
	row_label.pixel_size = 0.00235
	row_label.modulate = ROW_LABEL_COLOR_NORMAL
	row_label.outline_size = 5
	row_label.outline_modulate = Color(0.02, 0.02, 0.03, 1.0)
	row_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var lip_y: float = _get_level_surface_y(level) - FRAME_THICKNESS * 0.45
	row_label.position = Vector3(0.0, lip_y, -SHELF_DEPTH * 0.5 - 0.035)
	row_label.rotation = Vector3(0.0, PI, 0.0)
	add_child(row_label)
	_row_labels.append(row_label)


func _mood_darken_spine_color(raw_color: Color) -> Color:
	var muted: Color = raw_color.lerp(Color(0.13, 0.125, 0.12, 1.0), 0.34)
	return muted.darkened(0.22)


func _build_header_label() -> void:
	_header_label = Label3D.new()
	_header_label.name = "HeaderLabel"
	var raw_title: String = "Estante"
	var item_count: int = 0
	if projection != null:
		raw_title = projection.title
		item_count = projection.items.size()

	var title_text: String = ShelfBookGroup.truncate_header_title(raw_title)
	var book_count: int = _book_entries.size()
	var book_word: String = "livro" if book_count == 1 else "livros"
	var item_word: String = "item" if item_count == 1 else "itens"
	if _labeled_row_count > 0:
		var row_word: String = "prateleira" if _labeled_row_count == 1 else "prateleiras"
		_header_label.text = "%s\n(%d %s · %d %s)" % [
			title_text,
			book_count,
			book_word,
			_labeled_row_count,
			row_word,
		]
	elif book_count == item_count:
		_header_label.text = "%s\n(%d %s)" % [title_text, book_count, book_word]
	else:
		_header_label.text = "%s\n(%d %s · %d %s)" % [title_text, book_count, book_word, item_count, item_word]

	_header_label.double_sided = false
	_header_label.font_size = 34
	_header_label.pixel_size = 0.0042
	_header_label.modulate = LABEL_COLOR_NORMAL
	_header_label.outline_size = 6
	_header_label.outline_modulate = Color(0.02, 0.02, 0.03, 1.0)
	_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	var header_y: float = ShelfBookGroup.compute_header_label_y(_shelf_height, _level_count)
	_header_label.position = Vector3(0.0, header_y, -0.02)
	_header_label.rotation = Vector3(0.0, PI, 0.0)
	add_child(_header_label)


func _build_hitbox() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ShelfHitbox"
	body.collision_layer = COLLISION_LAYER_SHELF
	body.collision_mask = 0
	add_child(body)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "BoxShape"
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(SHELF_WIDTH, _shelf_height, SHELF_DEPTH)
	shape_node.shape = box_shape
	shape_node.position = Vector3(0.0, _shelf_height * 0.5, 0.0)
	body.add_child(shape_node)
	_hitbox_shape = shape_node


func _get_level_surface_y(level_index: int) -> float:
	var usable_height: float = _shelf_height - FRAME_THICKNESS * 2.0
	var band_height: float = usable_height / float(_level_count)
	return FRAME_THICKNESS + float(level_index) * band_height