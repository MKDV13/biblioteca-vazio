class_name DeskBookRig
extends Node3D

const BOOK_WIDTH: float = 0.28
const BOOK_LENGTH: float = 0.37
const COVER_THICKNESS: float = 0.013
const BASE_PAGES_THICKNESS: float = 0.034
const MIN_PAGES_THICKNESS: float = 0.018
const MAX_PAGES_THICKNESS: float = 0.064
const SPINE_THICKNESS: float = 0.016

const PICKUP_DURATION_SEC: float = 0.22
const DEPOSIT_DURATION_SEC: float = 0.22
const SETTLE_DURATION_SEC: float = 0.08
const OPEN_COVER_DURATION_SEC: float = 0.26
const CLOSE_COVER_DURATION_SEC: float = 0.18
const PAGE_TURN_DURATION_SEC: float = 0.18
const MATERIAL_TEX_SIZE: int = 256

const COVER_CLOSED_RAD: float = 0.0
const COVER_OPEN_RAD: float = deg_to_rad(158.0)
const PAGE_RIGHT_RAD: float = deg_to_rad(6.0)
const PAGE_LEFT_RAD: float = deg_to_rad(156.0)

var _book_root: Node3D = null
var _front_cover_pivot: Node3D = null
var _page_flip_pivot: Node3D = null
var _spine_mesh_node: MeshInstance3D = null
var _spine_band_top: MeshInstance3D = null
var _spine_band_bottom: MeshInstance3D = null
var _left_pages_mesh: MeshInstance3D = null
var _right_pages_mesh: MeshInstance3D = null
var _left_open_page_mesh: MeshInstance3D = null
var _right_open_page_mesh: MeshInstance3D = null
var _bookmark_ribbon: MeshInstance3D = null
var _contact_shadow: MeshInstance3D = null

static var _fallback_material_factory: ProceduralMaterialFactory = null

var _material_factory: ProceduralMaterialFactory = null
var _book_key: String = "default"
var _cover_meshes: Array[MeshInstance3D] = []
var _cover_material: StandardMaterial3D = null
var _trim_material: StandardMaterial3D = null
var _open_page_material: StandardMaterial3D = null
var _page_edges_material: StandardMaterial3D = null
var _ribbon_material: StandardMaterial3D = null
var _shadow_material: StandardMaterial3D = null

var _transit_mesh: MeshInstance3D = null
var _transit_material: StandardMaterial3D = null
var _transit_start_xform: Transform3D = Transform3D.IDENTITY
var _transit_end_xform: Transform3D = Transform3D.IDENTITY
var _transit_target_node: Node3D = null
var _transit_arc_height: float = 0.14
var _transit_spin_rad: float = 0.0

var _current_pages_thickness: float = BASE_PAGES_THICKNESS
var _transit_tween: Tween = null
var _cover_tween: Tween = null
var _settle_tween: Tween = null
var _page_tween: Tween = null

static var _postit_note_mesh: BoxMesh = null

var _postit_projection: Dictionary = {}
var _postit_roots: Array[Node3D] = []


func _ready() -> void:
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	_build_rig()
	set_page_count(3)
	set_book_visible(false)


static func _get_fallback_material_factory() -> ProceduralMaterialFactory:
	if _fallback_material_factory == null:
		_fallback_material_factory = ProceduralMaterialFactory.new()
	return _fallback_material_factory


func set_material_factory(factory: ProceduralMaterialFactory = null) -> void:
	_material_factory = factory if factory != null else _get_fallback_material_factory()
	if _book_root != null:
		_refresh_cover_material()


func set_book_key(book_key: String) -> void:
	if _book_key == book_key:
		return
	_book_key = book_key
	if _book_root != null:
		_refresh_cover_material()


func _refresh_cover_material() -> void:
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	_cover_material = _material_factory.get_book_cover_material(_book_key, MATERIAL_TEX_SIZE)
	for cover_mesh: MeshInstance3D in _cover_meshes:
		if is_instance_valid(cover_mesh):
			cover_mesh.material_override = _cover_material


func set_cover_color(color: Color) -> void:
	if _transit_material != null:
		_transit_material.albedo_color = color


func set_page_count(page_count: int) -> void:
	var factor: float = ShelfBookGroup.compute_thickness_factor(page_count)
	var pages_h: float = clampf(BASE_PAGES_THICKNESS * factor, MIN_PAGES_THICKNESS, MAX_PAGES_THICKNESS)
	_apply_thickness(pages_h)


func set_book_visible(is_visible: bool) -> void:
	if _book_root != null:
		_book_root.visible = is_visible
	if _contact_shadow != null:
		_contact_shadow.visible = is_visible
	if not is_visible:
		clear_postits()
		if _page_flip_pivot != null:
			_page_flip_pivot.visible = false


func set_desk_postits(projection: Dictionary) -> void:
	_postit_projection = projection.duplicate(true)
	_rebuild_postit_nodes()


func clear_postits() -> void:
	_postit_projection = {}
	_free_postit_nodes()


func _free_postit_nodes() -> void:
	for root: Node3D in _postit_roots:
		if is_instance_valid(root):
			var root_parent: Node = root.get_parent()
			if root_parent != null:
				root_parent.remove_child(root)
			root.queue_free()
	_postit_roots.clear()


func _rebuild_postit_nodes() -> void:
	_free_postit_nodes()
	if _postit_projection.is_empty() or _right_pages_mesh == null or _left_pages_mesh == null:
		return
	if not (_right_pages_mesh.mesh is BoxMesh) or not (_left_pages_mesh.mesh is BoxMesh):
		return

	var right_size: Vector3 = (_right_pages_mesh.mesh as BoxMesh).size
	var left_size: Vector3 = (_left_pages_mesh.mesh as BoxMesh).size

	# O bloco esquerdo vive no pivô da capa (rotacionado): o suporte girado em PI espelha X/Y locais.
	var left_holder: Node3D = Node3D.new()
	left_holder.name = "LeftPostitTabs"
	left_holder.rotation = Vector3(0.0, 0.0, PI)
	_left_pages_mesh.add_child(left_holder)
	_postit_roots.append(left_holder)

	var left_tabs: Array = _projection_list("left_tabs")
	for tab_idx: int in range(left_tabs.size()):
		var left_tab: Dictionary = left_tabs[tab_idx] as Dictionary
		left_tab["page_ratio"] = _get_side_tab_ratio(left_tab, left_tabs, "left")
		_add_side_tab(left_holder, left_tab, left_size, "left", tab_idx, false)

	var right_tabs: Array = _projection_list("right_tabs")
	for tab_idx: int in range(right_tabs.size()):
		var right_tab: Dictionary = right_tabs[tab_idx] as Dictionary
		right_tab["page_ratio"] = _get_side_tab_ratio(right_tab, right_tabs, "right")
		_add_side_tab(_right_pages_mesh, right_tab, right_size, "right", tab_idx, true)

	var page_size: Vector2 = Vector2(right_size.x, right_size.z)
	var notes: Array = _projection_list("current_page_postits")
	for note_idx: int in range(notes.size()):
		var note: Dictionary = notes[note_idx] as Dictionary
		var edge: String = str(note.get("edge", "none"))
		var note_node: MeshInstance3D = MeshInstance3D.new()
		note_node.name = "PostitNote_%02d" % note_idx
		note_node.mesh = _get_postit_note_mesh()
		note_node.material_override = ShelfBlock.get_postit_material(str(note.get("color", PostitQuery.DEFAULT_COLOR)))
		note_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		var surface_pos: Vector3 = Postit3DLayout.compute_desk_page_local_pos(
			page_size,
			float(note.get("u", PostitQuery.DEFAULT_POS_U)),
			float(note.get("v", PostitQuery.DEFAULT_POS_V)),
			note_idx
		)
		note_node.position = (
			surface_pos
			+ Vector3(0.0, right_size.y * 0.5, 0.0)
			+ Postit3DLayout.compute_desk_note_edge_offset(edge)
		)
		_right_pages_mesh.add_child(note_node)
		_postit_roots.append(note_node)


func _get_side_tab_ratio(tab: Dictionary, side_tabs: Array, side: String) -> float:
	var page_index: int = int(tab.get("page_index", -1))
	var current_page_index: int = int(_postit_projection.get("current_page_index", -1))
	var total_pages: int = int(_postit_projection.get("total_pages", 0))
	if page_index >= 0 and current_page_index >= 0 and total_pages > 0:
		var side_page_count: int = current_page_index if side == "left" else total_pages - current_page_index - 1
		if side_page_count <= 1:
			return 0.5
		var offset: int = page_index if side == "left" else page_index - current_page_index - 1
		return clampf(float(offset) / float(side_page_count - 1), 0.0, 1.0)

	var min_ratio: float = 1.0
	var max_ratio: float = 0.0
	for raw_tab: Variant in side_tabs:
		if not (raw_tab is Dictionary):
			continue
		var ratio: float = clampf(float((raw_tab as Dictionary).get("page_ratio", 0.5)), 0.0, 1.0)
		min_ratio = minf(min_ratio, ratio)
		max_ratio = maxf(max_ratio, ratio)
	if is_equal_approx(min_ratio, max_ratio):
		return 0.5
	return clampf((float(tab.get("page_ratio", 0.5)) - min_ratio) / (max_ratio - min_ratio), 0.0, 1.0)


func _add_side_tab(
	parent: Node3D,
	tab: Dictionary,
	block_size: Vector3,
	side: String,
	tab_idx: int,
	track_as_root: bool
) -> void:
	var tab_node: MeshInstance3D = MeshInstance3D.new()
	tab_node.name = "PostitTab_%s_%02d" % [side, tab_idx]
	tab_node.mesh = ShelfBlock.get_postit_tab_mesh()
	tab_node.material_override = ShelfBlock.get_postit_material(str(tab.get("color", PostitQuery.DEFAULT_COLOR)))
	tab_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tab_node.position = Postit3DLayout.compute_desk_side_tab_local_pos(
		block_size,
		float(tab.get("page_ratio", 0.5)),
		side,
		tab_idx
	)
	tab_node.rotation = Postit3DLayout.DESK_TAB_ROTATION
	parent.add_child(tab_node)
	if track_as_root:
		_postit_roots.append(tab_node)


func _projection_list(key: String) -> Array:
	var raw: Variant = _postit_projection.get(key, [])
	if raw is Array:
		return raw as Array
	return []


static func _get_postit_note_mesh() -> BoxMesh:
	if _postit_note_mesh == null:
		_postit_note_mesh = BoxMesh.new()
		_postit_note_mesh.size = Postit3DLayout.NOTE_SIZE
	return _postit_note_mesh


func get_desk_closed_global_transform() -> Transform3D:
	if _book_root != null and _book_root.is_inside_tree():
		return _book_root.global_transform
	return global_transform


func play_pickup_arc(
	start_global: Transform3D,
	hand_target: Node3D,
	cover_color: Color,
	page_count: int,
	on_finished: Callable
) -> void:
	cancel_transit_tween()
	set_cover_color(cover_color)
	set_page_count(page_count)

	_transit_start_xform = start_global
	_transit_target_node = hand_target
	_transit_end_xform = hand_target.global_transform if is_instance_valid(hand_target) else start_global
	_transit_arc_height = 0.16
	_transit_spin_rad = deg_to_rad(18.0)

	_transit_mesh.global_transform = start_global
	_transit_mesh.visible = true

	var tween: Tween = create_tween()
	_transit_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_method(_step_transit_arc, 0.0, 1.0, PICKUP_DURATION_SEC)
	tween.tween_callback(_on_transit_done.bind(on_finished))


func play_deposit_arc(
	start_global: Transform3D,
	cover_color: Color,
	page_count: int,
	on_finished: Callable
) -> void:
	cancel_transit_tween()
	set_cover_color(cover_color)
	set_page_count(page_count)
	set_book_visible(false)

	_transit_start_xform = start_global
	_transit_target_node = null
	_transit_end_xform = get_desk_closed_global_transform()
	_transit_arc_height = 0.18
	_transit_spin_rad = deg_to_rad(-12.0)

	_transit_mesh.global_transform = start_global
	_transit_mesh.visible = true

	var tween: Tween = create_tween()
	_transit_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_step_transit_arc, 0.0, 1.0, DEPOSIT_DURATION_SEC)
	tween.tween_callback(_on_transit_done.bind(on_finished))


func play_open_cover(on_finished: Callable = Callable()) -> void:
	cancel_cover_tween()
	cancel_settle_tween()
	cancel_page_tween()
	set_book_visible(true)

	if _book_root != null:
		_book_root.position = Vector3(0.0, 0.008, 0.0)
	if _front_cover_pivot != null:
		_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_CLOSED_RAD)
	if _left_pages_mesh != null:
		_left_pages_mesh.visible = false
	if _page_flip_pivot != null:
		_page_flip_pivot.visible = false
	_reset_contact_shadow(false)

	# Micro-assentamento físico no tampo ao pousar
	var settle: Tween = create_tween()
	_settle_tween = settle
	settle.set_trans(Tween.TRANS_QUAD)
	settle.set_ease(Tween.EASE_OUT)
	settle.tween_property(_book_root, "position:y", 0.0, SETTLE_DURATION_SEC)

	# Abertura da capa + alargamento da sombra de contato
	var tween: Tween = create_tween()
	_cover_tween = tween
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_front_cover_pivot, "rotation:z", COVER_OPEN_RAD, OPEN_COVER_DURATION_SEC)
	if _contact_shadow != null:
		tween.tween_property(_contact_shadow, "scale:x", 1.88, OPEN_COVER_DURATION_SEC)
		tween.tween_property(_contact_shadow, "position:x", -BOOK_WIDTH * 0.44, OPEN_COVER_DURATION_SEC)
	tween.tween_callback(_reveal_left_pages_mid_open).set_delay(OPEN_COVER_DURATION_SEC * 0.46)
	tween.chain().tween_callback(_on_open_cover_done.bind(on_finished))


func play_page_turn(direction: int, on_finished: Callable = Callable()) -> void:
	cancel_page_tween()
	if _page_flip_pivot == null:
		if on_finished.is_valid():
			on_finished.call()
		return

	var forward: bool = direction >= 0
	var start_rot: float = PAGE_RIGHT_RAD if forward else PAGE_LEFT_RAD
	var end_rot: float = PAGE_LEFT_RAD if forward else PAGE_RIGHT_RAD

	_page_flip_pivot.rotation = Vector3(0.0, 0.0, start_rot)
	_page_flip_pivot.visible = true

	var tween: Tween = create_tween()
	_page_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_property(_page_flip_pivot, "rotation:z", end_rot, PAGE_TURN_DURATION_SEC)
	tween.tween_callback(_on_page_turn_done.bind(on_finished))


func play_close_cover(on_finished: Callable = Callable()) -> void:
	clear_postits()
	cancel_cover_tween()
	cancel_settle_tween()
	cancel_page_tween()
	if _book_root == null or not _book_root.visible:
		if on_finished.is_valid():
			on_finished.call()
		return

	if _left_pages_mesh != null:
		_left_pages_mesh.visible = false

	var tween: Tween = create_tween()
	_cover_tween = tween
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(_front_cover_pivot, "rotation:z", COVER_CLOSED_RAD, CLOSE_COVER_DURATION_SEC)
	if _contact_shadow != null:
		tween.tween_property(_contact_shadow, "scale:x", 1.0, CLOSE_COVER_DURATION_SEC)
		tween.tween_property(_contact_shadow, "position:x", 0.0, CLOSE_COVER_DURATION_SEC)
	tween.chain().tween_callback(_on_close_cover_done.bind(on_finished))


func set_open_static(cover_color: Color, page_count: int = 3) -> void:
	cancel_all_tweens()
	set_cover_color(cover_color)
	set_page_count(page_count)
	set_book_visible(true)
	if _book_root != null:
		_book_root.position = Vector3.ZERO
	if _front_cover_pivot != null:
		_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_OPEN_RAD)
	if _left_pages_mesh != null:
		_left_pages_mesh.visible = true
	if _page_flip_pivot != null:
		_page_flip_pivot.visible = false
	_reset_contact_shadow(true)


func cancel_all_tweens() -> void:
	cancel_transit_tween()
	cancel_cover_tween()
	cancel_settle_tween()
	cancel_page_tween()


func cancel_and_hide() -> void:
	cancel_all_tweens()
	if _transit_mesh != null:
		_transit_mesh.visible = false
	if _book_root != null:
		_book_root.position = Vector3.ZERO
	set_book_visible(false)
	if _front_cover_pivot != null:
		_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_CLOSED_RAD)
	if _left_pages_mesh != null:
		_left_pages_mesh.visible = false
	_reset_contact_shadow(false)


func cancel_transit_tween() -> void:
	if _transit_tween != null and _transit_tween.is_valid():
		_transit_tween.kill()
	_transit_tween = null
	_transit_target_node = null
	if _transit_mesh != null:
		_transit_mesh.visible = false


func cancel_cover_tween() -> void:
	if _cover_tween != null and _cover_tween.is_valid():
		_cover_tween.kill()
	_cover_tween = null


func cancel_settle_tween() -> void:
	if _settle_tween != null and _settle_tween.is_valid():
		_settle_tween.kill()
	_settle_tween = null


func cancel_page_tween() -> void:
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	_page_tween = null
	if _page_flip_pivot != null:
		_page_flip_pivot.visible = false


func _reset_contact_shadow(opened: bool) -> void:
	if _contact_shadow == null:
		return
	if opened:
		_contact_shadow.scale = Vector3(1.88, 1.0, 1.0)
		_contact_shadow.position = Vector3(-BOOK_WIDTH * 0.44, 0.002, 0.0)
	else:
		_contact_shadow.scale = Vector3(1.0, 1.0, 1.0)
		_contact_shadow.position = Vector3(0.0, 0.002, 0.0)


func _reveal_left_pages_mid_open() -> void:
	if _left_pages_mesh != null and _book_root != null and _book_root.visible:
		_left_pages_mesh.visible = true


func _step_transit_arc(t: float) -> void:
	if _transit_mesh == null:
		return
	var end_xform: Transform3D = _transit_end_xform
	if _transit_target_node != null and is_instance_valid(_transit_target_node):
		end_xform = _transit_target_node.global_transform

	var pos: Vector3 = _transit_start_xform.origin.lerp(end_xform.origin, t)
	pos.y += sin(t * PI) * _transit_arc_height

	var start_quat: Quaternion = _transit_start_xform.basis.orthonormalized().get_rotation_quaternion()
	var end_quat: Quaternion = end_xform.basis.orthonormalized().get_rotation_quaternion()
	var blended_quat: Quaternion = start_quat.slerp(end_quat, t)
	var spin_quat: Quaternion = Quaternion(Vector3.UP, sin(t * PI) * _transit_spin_rad)
	var final_basis: Basis = Basis(blended_quat * spin_quat)

	_transit_mesh.global_transform = Transform3D(final_basis, pos)


func _on_transit_done(on_finished: Callable) -> void:
	_transit_tween = null
	_transit_target_node = null
	if _transit_mesh != null:
		_transit_mesh.visible = false
	if on_finished.is_valid():
		on_finished.call()


func _on_open_cover_done(on_finished: Callable) -> void:
	_cover_tween = null
	if _left_pages_mesh != null:
		_left_pages_mesh.visible = true
	if on_finished.is_valid():
		on_finished.call()


func _on_page_turn_done(on_finished: Callable) -> void:
	_page_tween = null
	if _page_flip_pivot != null:
		_page_flip_pivot.visible = false
	if on_finished.is_valid():
		on_finished.call()


func _on_close_cover_done(on_finished: Callable) -> void:
	_cover_tween = null
	set_book_visible(false)
	if on_finished.is_valid():
		on_finished.call()


func _apply_thickness(pages_h: float) -> void:
	_current_pages_thickness = pages_h
	var total_closed_h: float = COVER_THICKNESS * 2.0 + pages_h

	if _spine_mesh_node != null and _spine_mesh_node.mesh is BoxMesh:
		var spine_box: BoxMesh = _spine_mesh_node.mesh as BoxMesh
		spine_box.size = Vector3(SPINE_THICKNESS, total_closed_h + 0.004, BOOK_LENGTH)
		_spine_mesh_node.position = Vector3(
			-BOOK_WIDTH * 0.5 - SPINE_THICKNESS * 0.5 + 0.002,
			total_closed_h * 0.5,
			0.0
		)

	for band_node: MeshInstance3D in [_spine_band_top, _spine_band_bottom]:
		if band_node != null and band_node.mesh is BoxMesh:
			var band_box: BoxMesh = band_node.mesh as BoxMesh
			band_box.size = Vector3(SPINE_THICKNESS + 0.004, total_closed_h + 0.006, 0.012)
			band_node.position.x = -BOOK_WIDTH * 0.5 - SPINE_THICKNESS * 0.5 + 0.001
			band_node.position.y = total_closed_h * 0.5

	if _right_pages_mesh != null and _right_pages_mesh.mesh is BoxMesh:
		var right_box: BoxMesh = _right_pages_mesh.mesh as BoxMesh
		right_box.size = Vector3(BOOK_WIDTH - 0.024, pages_h, BOOK_LENGTH - 0.024)
		_right_pages_mesh.position = Vector3(0.004, COVER_THICKNESS + pages_h * 0.5, 0.0)
		if _right_open_page_mesh != null and _right_open_page_mesh.mesh is BoxMesh:
			var right_page_box: BoxMesh = _right_open_page_mesh.mesh as BoxMesh
			right_page_box.size = Vector3(right_box.size.x - 0.008, 0.001, right_box.size.z - 0.008)
			_right_open_page_mesh.position = Vector3(0.0, pages_h * 0.5 + 0.001, 0.0)

	if _front_cover_pivot != null:
		_front_cover_pivot.position = Vector3(-BOOK_WIDTH * 0.5, COVER_THICKNESS + pages_h, 0.0)

	if _left_pages_mesh != null and _left_pages_mesh.mesh is BoxMesh:
		var left_box: BoxMesh = _left_pages_mesh.mesh as BoxMesh
		var left_h: float = maxf(pages_h * 0.44, 0.008)
		left_box.size = Vector3(BOOK_WIDTH - 0.028, left_h, BOOK_LENGTH - 0.028)
		_left_pages_mesh.position = Vector3(BOOK_WIDTH * 0.5, -left_h * 0.52, 0.0)
		if _left_open_page_mesh != null and _left_open_page_mesh.mesh is BoxMesh:
			var left_page_box: BoxMesh = _left_open_page_mesh.mesh as BoxMesh
			left_page_box.size = Vector3(left_box.size.x - 0.008, 0.001, left_box.size.z - 0.008)
			_left_open_page_mesh.position = Vector3(0.0, left_h * 0.5 + 0.001, 0.0)

	if _page_flip_pivot != null:
		_page_flip_pivot.position = Vector3(-BOOK_WIDTH * 0.5, COVER_THICKNESS + pages_h + 0.004, 0.0)

	if _bookmark_ribbon != null:
		_bookmark_ribbon.position = Vector3(0.02, COVER_THICKNESS + pages_h * 0.36, BOOK_LENGTH * 0.5 + 0.022)

	if _transit_mesh != null and _transit_mesh.mesh is BoxMesh:
		var transit_box: BoxMesh = _transit_mesh.mesh as BoxMesh
		transit_box.size = Vector3(BOOK_WIDTH, total_closed_h, BOOK_LENGTH)

	if not _postit_projection.is_empty():
		_rebuild_postit_nodes()


func _build_rig() -> void:
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	_cover_meshes.clear()
	_cover_material = _material_factory.get_book_cover_material(_book_key, MATERIAL_TEX_SIZE)

	# Detalhes metálicos foscos na lombada e capa (reagem à luz quente única sem adicionar luzes)
	_trim_material = StandardMaterial3D.new()
	_trim_material.albedo_color = Color(0.56, 0.45, 0.27, 1.0)
	_trim_material.metallic = 0.35
	_trim_material.roughness = 0.52

	_open_page_material = _material_factory.get_paper_material("open_page", MATERIAL_TEX_SIZE)
	_page_edges_material = _material_factory.get_paper_material("page_edges", MATERIAL_TEX_SIZE)

	_ribbon_material = StandardMaterial3D.new()
	_ribbon_material.albedo_color = Color(0.42, 0.14, 0.12, 1.0)
	_ribbon_material.roughness = 0.88

	_transit_material = StandardMaterial3D.new()
	_transit_material.albedo_color = SourceRecord.DEFAULT_SPINE_COLOR
	_transit_material.roughness = 0.84

	# Sombra de contato leve sem custo de shadow map
	_shadow_material = StandardMaterial3D.new()
	_shadow_material.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_shadow_material.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_shadow_material.albedo_color = Color(0.0, 0.0, 0.0, 0.40)

	_contact_shadow = MeshInstance3D.new()
	_contact_shadow.name = "ContactShadow"
	var shadow_plane: PlaneMesh = PlaneMesh.new()
	shadow_plane.size = Vector2(BOOK_WIDTH + 0.09, BOOK_LENGTH + 0.09)
	_contact_shadow.mesh = shadow_plane
	_contact_shadow.material_override = _shadow_material
	_contact_shadow.position = Vector3(0.0, 0.002, 0.0)
	add_child(_contact_shadow)

	_book_root = Node3D.new()
	_book_root.name = "DeskBookRoot"
	add_child(_book_root)

	# Capa traseira
	var back_cover: MeshInstance3D = MeshInstance3D.new()
	back_cover.name = "BackCover"
	var back_mesh: BoxMesh = BoxMesh.new()
	back_mesh.size = Vector3(BOOK_WIDTH, COVER_THICKNESS, BOOK_LENGTH)
	back_cover.mesh = back_mesh
	back_cover.material_override = _cover_material
	back_cover.position = Vector3(0.0, COVER_THICKNESS * 0.5, 0.0)
	_book_root.add_child(back_cover)
	_cover_meshes.append(back_cover)

	# Lombada + 2 frisos dourados foscos
	var total_closed_height: float = COVER_THICKNESS * 2.0 + _current_pages_thickness
	_spine_mesh_node = MeshInstance3D.new()
	_spine_mesh_node.name = "Spine"
	var spine_mesh: BoxMesh = BoxMesh.new()
	spine_mesh.size = Vector3(SPINE_THICKNESS, total_closed_height + 0.004, BOOK_LENGTH)
	_spine_mesh_node.mesh = spine_mesh
	_spine_mesh_node.material_override = _cover_material
	_book_root.add_child(_spine_mesh_node)
	_cover_meshes.append(_spine_mesh_node)

	_spine_band_top = MeshInstance3D.new()
	_spine_band_top.name = "SpineBandTop"
	var band_top_mesh: BoxMesh = BoxMesh.new()
	band_top_mesh.size = Vector3(SPINE_THICKNESS + 0.004, total_closed_height + 0.006, 0.012)
	_spine_band_top.mesh = band_top_mesh
	_spine_band_top.material_override = _trim_material
	_spine_band_top.position = Vector3(0.0, total_closed_height * 0.5, -BOOK_LENGTH * 0.34)
	_book_root.add_child(_spine_band_top)

	_spine_band_bottom = MeshInstance3D.new()
	_spine_band_bottom.name = "SpineBandBottom"
	var band_bottom_mesh: BoxMesh = BoxMesh.new()
	band_bottom_mesh.size = Vector3(SPINE_THICKNESS + 0.004, total_closed_height + 0.006, 0.012)
	_spine_band_bottom.mesh = band_bottom_mesh
	_spine_band_bottom.material_override = _trim_material
	_spine_band_bottom.position = Vector3(0.0, total_closed_height * 0.5, BOOK_LENGTH * 0.34)
	_book_root.add_child(_spine_band_bottom)

	# Bloco de páginas direito
	_right_pages_mesh = MeshInstance3D.new()
	_right_pages_mesh.name = "RightPagesBlock"
	var right_pages_box: BoxMesh = BoxMesh.new()
	right_pages_box.size = Vector3(BOOK_WIDTH - 0.024, _current_pages_thickness, BOOK_LENGTH - 0.024)
	_right_pages_mesh.mesh = right_pages_box
	_right_pages_mesh.material_override = _page_edges_material
	_book_root.add_child(_right_pages_mesh)

	_right_open_page_mesh = MeshInstance3D.new()
	_right_open_page_mesh.name = "RightOpenPage"
	var right_open_page_box: BoxMesh = BoxMesh.new()
	right_open_page_box.size = Vector3(BOOK_WIDTH - 0.032, 0.001, BOOK_LENGTH - 0.032)
	_right_open_page_mesh.mesh = right_open_page_box
	_right_open_page_mesh.material_override = _open_page_material
	_right_open_page_mesh.position = Vector3(0.0, _current_pages_thickness * 0.5 + 0.001, 0.0)
	_right_pages_mesh.add_child(_right_open_page_mesh)

	# Fita marcadora discreta na borda inferior
	_bookmark_ribbon = MeshInstance3D.new()
	_bookmark_ribbon.name = "BookmarkRibbon"
	var ribbon_box: BoxMesh = BoxMesh.new()
	ribbon_box.size = Vector3(0.018, 0.003, 0.068)
	_bookmark_ribbon.mesh = ribbon_box
	_bookmark_ribbon.material_override = _ribbon_material
	_bookmark_ribbon.rotation = Vector3(0.0, deg_to_rad(10.0), 0.0)
	_book_root.add_child(_bookmark_ribbon)

	# Pivô da capa frontal
	_front_cover_pivot = Node3D.new()
	_front_cover_pivot.name = "FrontCoverPivot"
	_book_root.add_child(_front_cover_pivot)

	var front_cover: MeshInstance3D = MeshInstance3D.new()
	front_cover.name = "FrontCover"
	var front_mesh: BoxMesh = BoxMesh.new()
	front_mesh.size = Vector3(BOOK_WIDTH, COVER_THICKNESS, BOOK_LENGTH)
	front_cover.mesh = front_mesh
	front_cover.material_override = _cover_material
	front_cover.position = Vector3(BOOK_WIDTH * 0.5, COVER_THICKNESS * 0.5, 0.0)
	_front_cover_pivot.add_child(front_cover)
	_cover_meshes.append(front_cover)

	# Placa/friso discreto na capa frontal
	var cover_inlay: MeshInstance3D = MeshInstance3D.new()
	cover_inlay.name = "FrontCoverInlay"
	var inlay_mesh: BoxMesh = BoxMesh.new()
	inlay_mesh.size = Vector3(BOOK_WIDTH * 0.58, 0.002, 0.044)
	cover_inlay.mesh = inlay_mesh
	cover_inlay.material_override = _trim_material
	cover_inlay.position = Vector3(BOOK_WIDTH * 0.52, COVER_THICKNESS + 0.001, -0.05)
	_front_cover_pivot.add_child(cover_inlay)

	# Bloco de páginas esquerdo
	_left_pages_mesh = MeshInstance3D.new()
	_left_pages_mesh.name = "LeftPagesBlock"
	var left_pages_box: BoxMesh = BoxMesh.new()
	left_pages_box.size = Vector3(BOOK_WIDTH - 0.028, _current_pages_thickness * 0.44, BOOK_LENGTH - 0.028)
	_left_pages_mesh.mesh = left_pages_box
	_left_pages_mesh.material_override = _page_edges_material
	_left_pages_mesh.visible = false
	_front_cover_pivot.add_child(_left_pages_mesh)

	_left_open_page_mesh = MeshInstance3D.new()
	_left_open_page_mesh.name = "LeftOpenPage"
	var left_open_page_box: BoxMesh = BoxMesh.new()
	left_open_page_box.size = Vector3(BOOK_WIDTH - 0.036, 0.001, BOOK_LENGTH - 0.036)
	_left_open_page_mesh.mesh = left_open_page_box
	_left_open_page_mesh.material_override = _open_page_material
	_left_open_page_mesh.position = Vector3(
		0.0,
		_current_pages_thickness * 0.22 + 0.001,
		0.0
	)
	_left_pages_mesh.add_child(_left_open_page_mesh)

	# Pivô de folha fina para animação curta de folhear
	_page_flip_pivot = Node3D.new()
	_page_flip_pivot.name = "PageFlipPivot"
	_page_flip_pivot.visible = false
	_book_root.add_child(_page_flip_pivot)

	var leaf_mesh_node: MeshInstance3D = MeshInstance3D.new()
	leaf_mesh_node.name = "TurningLeaf"
	var leaf_box: BoxMesh = BoxMesh.new()
	leaf_box.size = Vector3(BOOK_WIDTH - 0.026, 0.004, BOOK_LENGTH - 0.026)
	leaf_mesh_node.mesh = leaf_box
	leaf_mesh_node.material_override = _open_page_material
	leaf_mesh_node.position = Vector3((BOOK_WIDTH - 0.026) * 0.5, 0.0, 0.0)
	_page_flip_pivot.add_child(leaf_mesh_node)

	# Exemplar leve para animação de voo em arco (top_level)
	_transit_mesh = MeshInstance3D.new()
	_transit_mesh.name = "BookTransitVisual"
	_transit_mesh.top_level = true
	var transit_box: BoxMesh = BoxMesh.new()
	transit_box.size = Vector3(BOOK_WIDTH, total_closed_height, BOOK_LENGTH)
	_transit_mesh.mesh = transit_box
	_transit_mesh.material_override = _transit_material
	_transit_mesh.visible = false
	add_child(_transit_mesh)