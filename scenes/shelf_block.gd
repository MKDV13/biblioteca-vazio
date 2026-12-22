class_name ShelfBlock
extends Node3D

const SHELF_WIDTH: float = 1.9
const SHELF_HEIGHT: float = 2.4
const SHELF_DEPTH: float = 0.42
const FRAME_THICKNESS: float = 0.06
const HIDDEN_Y_OFFSET: float = -SHELF_HEIGHT - 0.6
const RISE_DURATION_SEC: float = 0.65
const SINK_DURATION_SEC: float = 0.35

const SHELF_LEVEL_COUNT: int = 3
const MAX_BOOKS_PER_LEVEL: int = 12
const BOOK_BASE_WIDTH: float = 0.11
const BOOK_BASE_HEIGHT: float = 0.36
const BOOK_BASE_DEPTH: float = 0.28

const FRAME_COLOR_NORMAL: Color = Color(0.11, 0.12, 0.14, 1.0)
const FRAME_COLOR_HIGHLIGHT: Color = Color(0.22, 0.20, 0.17, 1.0)
const LABEL_COLOR_NORMAL: Color = Color(0.92, 0.88, 0.80, 1.0)
const LABEL_COLOR_HIGHLIGHT: Color = Color(1.0, 0.90, 0.66, 1.0)

var projection: ShelfProjection = null
var _active_tween: Tween = null
var _frame_material: StandardMaterial3D = null
var _books_material: StandardMaterial3D = null
var _books_multimesh_node: MultiMeshInstance3D = null
var _header_label: Label3D = null
var _hitbox_shape: CollisionShape3D = null
var _is_highlighted: bool = false


func configure(p_projection: ShelfProjection) -> void:
	projection = p_projection
	if projection != null:
		name = "Shelf_%s" % projection.shelf_id.replace(":", "_")
	_build_visuals()


func get_projection() -> ShelfProjection:
	return projection


func set_highlighted(enabled: bool) -> void:
	if _is_highlighted == enabled:
		return
	_is_highlighted = enabled
	if _frame_material != null:
		_frame_material.albedo_color = FRAME_COLOR_HIGHLIGHT if enabled else FRAME_COLOR_NORMAL
	if _header_label != null:
		_header_label.modulate = LABEL_COLOR_HIGHLIGHT if enabled else LABEL_COLOR_NORMAL


func get_hidden_y() -> float:
	return HIDDEN_Y_OFFSET


func rise_to(target_y: float = 0.0, delay_sec: float = 0.0) -> void:
	_kill_active_tween()
	if _hitbox_shape != null:
		_hitbox_shape.disabled = false
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	if delay_sec > 0.0:
		tween.tween_interval(delay_sec)
	tween.tween_property(self, "position:y", target_y, RISE_DURATION_SEC)


func sink_and_free(delay_sec: float = 0.0) -> void:
	_kill_active_tween()
	set_highlighted(false)
	if _hitbox_shape != null:
		_hitbox_shape.disabled = true
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	if delay_sec > 0.0:
		tween.tween_interval(delay_sec)
	tween.tween_property(self, "position:y", HIDDEN_Y_OFFSET, SINK_DURATION_SEC)
	tween.tween_callback(queue_free)


func cancel_and_free_immediately() -> void:
	_kill_active_tween()
	if _hitbox_shape != null:
		_hitbox_shape.disabled = true
	queue_free()


func _kill_active_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _build_visuals() -> void:
	for child: Node in get_children():
		child.queue_free()
	_is_highlighted = false

	_frame_material = StandardMaterial3D.new()
	_frame_material.albedo_color = FRAME_COLOR_NORMAL
	_frame_material.roughness = 0.9

	_books_material = StandardMaterial3D.new()
	_books_material.albedo_color = Color(1.0, 1.0, 1.0, 1.0)
	_books_material.roughness = 0.78
	_books_material.vertex_color_use_as_albedo = true

	_build_frame()
	_build_books_multimesh()
	_build_header_label()
	_build_hitbox()


func _build_frame() -> void:
	var frame_root: Node3D = Node3D.new()
	frame_root.name = "Frame"
	add_child(frame_root)

	_add_frame_box(
		frame_root,
		"Base",
		Vector3(SHELF_WIDTH, FRAME_THICKNESS, SHELF_DEPTH),
		Vector3(0.0, FRAME_THICKNESS * 0.5, 0.0)
	)
	_add_frame_box(
		frame_root,
		"Top",
		Vector3(SHELF_WIDTH, FRAME_THICKNESS, SHELF_DEPTH),
		Vector3(0.0, SHELF_HEIGHT - FRAME_THICKNESS * 0.5, 0.0)
	)

	var side_height: float = SHELF_HEIGHT - FRAME_THICKNESS * 2.0
	var side_x: float = (SHELF_WIDTH - FRAME_THICKNESS) * 0.5
	_add_frame_box(
		frame_root,
		"LeftSide",
		Vector3(FRAME_THICKNESS, side_height, SHELF_DEPTH),
		Vector3(-side_x, SHELF_HEIGHT * 0.5, 0.0)
	)
	_add_frame_box(
		frame_root,
		"RightSide",
		Vector3(FRAME_THICKNESS, side_height, SHELF_DEPTH),
		Vector3(side_x, SHELF_HEIGHT * 0.5, 0.0)
	)

	_add_frame_box(
		frame_root,
		"BackPanel",
		Vector3(SHELF_WIDTH - FRAME_THICKNESS * 2.0, side_height, 0.03),
		Vector3(0.0, SHELF_HEIGHT * 0.5, SHELF_DEPTH * 0.5 - 0.015)
	)

	var inner_width: float = SHELF_WIDTH - FRAME_THICKNESS * 2.0
	var inner_depth: float = SHELF_DEPTH - 0.04
	for level: int in range(1, SHELF_LEVEL_COUNT):
		var shelf_y: float = _get_level_surface_y(level) - FRAME_THICKNESS * 0.5
		_add_frame_box(
			frame_root,
			"Plank_%d" % level,
			Vector3(inner_width, FRAME_THICKNESS * 0.75, inner_depth),
			Vector3(0.0, shelf_y, -0.01)
		)


func _add_frame_box(parent: Node3D, box_name: String, size: Vector3, pos: Vector3) -> void:
	var mesh_instance: MeshInstance3D = MeshInstance3D.new()
	mesh_instance.name = box_name
	var box_mesh: BoxMesh = BoxMesh.new()
	box_mesh.size = size
	mesh_instance.mesh = box_mesh
	mesh_instance.material_override = _frame_material
	mesh_instance.position = pos
	parent.add_child(mesh_instance)


func _build_books_multimesh() -> void:
	_books_multimesh_node = MultiMeshInstance3D.new()
	_books_multimesh_node.name = "BooksMultiMesh"

	var book_mesh: BoxMesh = BoxMesh.new()
	book_mesh.size = Vector3(BOOK_BASE_WIDTH, BOOK_BASE_HEIGHT, BOOK_BASE_DEPTH)

	var multimesh: MultiMesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_colors = true
	multimesh.mesh = book_mesh

	var items: Array[ShelfItem] = []
	if projection != null:
		items = projection.items

	var max_slots: int = SHELF_LEVEL_COUNT * MAX_BOOKS_PER_LEVEL
	var visible_count: int = mini(items.size(), max_slots)
	multimesh.instance_count = visible_count

	var inner_width: float = SHELF_WIDTH - FRAME_THICKNESS * 2.0 - 0.14
	var x_start: float = -inner_width * 0.5 + BOOK_BASE_WIDTH * 0.5
	var x_step: float = BOOK_BASE_WIDTH + 0.025
	if MAX_BOOKS_PER_LEVEL > 1:
		x_step = minf(x_step, (inner_width - BOOK_BASE_WIDTH) / float(MAX_BOOKS_PER_LEVEL - 1))

	for idx: int in range(visible_count):
		var item: ShelfItem = items[idx]
		var level: int = idx / MAX_BOOKS_PER_LEVEL
		var col: int = idx % MAX_BOOKS_PER_LEVEL

		var height_factor: float = 0.88 + float((idx * 7) % 5) * 0.055
		var width_factor: float = 0.85 + float((idx * 3) % 4) * 0.08
		var book_height: float = BOOK_BASE_HEIGHT * height_factor

		var surface_y: float = _get_level_surface_y(level)
		var pos_x: float = x_start + float(col) * x_step
		var pos_y: float = surface_y + book_height * 0.5
		var pos_z: float = -0.02

		var book_basis: Basis = Basis.IDENTITY.scaled(Vector3(width_factor, height_factor, 1.0))
		var book_transform: Transform3D = Transform3D(book_basis, Vector3(pos_x, pos_y, pos_z))

		multimesh.set_instance_transform(idx, book_transform)
		multimesh.set_instance_color(idx, item.spine_color)

	_books_multimesh_node.multimesh = multimesh
	_books_multimesh_node.material_override = _books_material
	add_child(_books_multimesh_node)


func _build_header_label() -> void:
	_header_label = Label3D.new()
	_header_label.name = "HeaderLabel"
	var title_text: String = "Estante"
	var count_text: int = 0
	if projection != null:
		title_text = projection.title
		count_text = projection.items.size()

	_header_label.text = "%s\n(%d %s)" % [title_text, count_text, "item" if count_text == 1 else "itens"]
	_header_label.font_size = 38
	_header_label.pixel_size = 0.0045
	_header_label.modulate = LABEL_COLOR_NORMAL
	_header_label.outline_size = 6
	_header_label.outline_modulate = Color(0.03, 0.04, 0.06, 1.0)
	_header_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_header_label.position = Vector3(0.0, SHELF_HEIGHT + 0.24, -0.02)
	_header_label.rotation = Vector3(0.0, PI, 0.0)
	add_child(_header_label)


func _build_hitbox() -> void:
	var body: StaticBody3D = StaticBody3D.new()
	body.name = "ShelfHitbox"
	add_child(body)

	var shape_node: CollisionShape3D = CollisionShape3D.new()
	shape_node.name = "BoxShape"
	var box_shape: BoxShape3D = BoxShape3D.new()
	box_shape.size = Vector3(SHELF_WIDTH, SHELF_HEIGHT, SHELF_DEPTH)
	shape_node.shape = box_shape
	shape_node.position = Vector3(0.0, SHELF_HEIGHT * 0.5, 0.0)
	body.add_child(shape_node)
	_hitbox_shape = shape_node


func _get_level_surface_y(level_index: int) -> float:
	var usable_height: float = SHELF_HEIGHT - FRAME_THICKNESS * 2.0
	var band_height: float = usable_height / float(SHELF_LEVEL_COUNT)
	return FRAME_THICKNESS + float(level_index) * band_height