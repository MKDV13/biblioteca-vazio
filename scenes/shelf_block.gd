class_name ShelfBlock
extends Node3D

const COLLISION_LAYER_SHELF: int = 1
const COLLISION_LAYER_BOOK: int = 2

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
const BOOK_HOVER_PULL_Z: float = 0.055
const BOOK_HOVER_TWEEN_SEC: float = 0.12

const FRAME_COLOR_NORMAL: Color = Color(0.11, 0.12, 0.14, 1.0)
const FRAME_COLOR_HIGHLIGHT: Color = Color(0.22, 0.20, 0.17, 1.0)
const LABEL_COLOR_NORMAL: Color = Color(0.92, 0.88, 0.80, 1.0)
const LABEL_COLOR_HIGHLIGHT: Color = Color(1.0, 0.90, 0.66, 1.0)

var projection: ShelfProjection = null
var _active_tween: Tween = null
var _frame_material: StandardMaterial3D = null
var _header_label: Label3D = null
var _hitbox_shape: CollisionShape3D = null
var _books_root: Node3D = null
var _book_entries: Array[Dictionary] = []
var _is_highlighted: bool = false
var _hovered_book_index: int = -1


func configure(p_projection: ShelfProjection) -> void:
	projection = p_projection
	if projection != null:
		name = "Shelf_%s" % projection.shelf_id.replace(":", "_")
	_build_visuals()


func get_projection() -> ShelfProjection:
	return projection


func get_book_count() -> int:
	return _book_entries.size()


func get_book_item(item_index: int) -> ShelfItem:
	if item_index < 0 or item_index >= _book_entries.size():
		return null
	var entry: Dictionary = _book_entries[item_index]
	var item_variant: Variant = entry.get("item", null)
	if item_variant is ShelfItem:
		return item_variant as ShelfItem
	return null


func get_book_node(item_index: int) -> StaticBody3D:
	if item_index < 0 or item_index >= _book_entries.size():
		return null
	var entry: Dictionary = _book_entries[item_index]
	var body_variant: Variant = entry.get("body", null)
	if body_variant is StaticBody3D and is_instance_valid(body_variant):
		return body_variant as StaticBody3D
	return null


func set_highlighted(enabled: bool) -> void:
	if _is_highlighted == enabled:
		return
	_is_highlighted = enabled
	if _frame_material != null:
		_frame_material.albedo_color = FRAME_COLOR_HIGHLIGHT if enabled else FRAME_COLOR_NORMAL
	if _header_label != null:
		_header_label.modulate = LABEL_COLOR_HIGHLIGHT if enabled else LABEL_COLOR_NORMAL


func set_book_highlighted(item_index: int, enabled: bool) -> void:
	if item_index < 0 or item_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[item_index]
	if enabled and bool(entry.get("carried", false)):
		return
	if enabled and _hovered_book_index != -1 and _hovered_book_index != item_index:
		_apply_book_hover_state(_hovered_book_index, false)
	_apply_book_hover_state(item_index, enabled)
	if enabled:
		_hovered_book_index = item_index
	elif _hovered_book_index == item_index:
		_hovered_book_index = -1


func clear_book_highlights() -> void:
	if _hovered_book_index != -1:
		_apply_book_hover_state(_hovered_book_index, false)
		_hovered_book_index = -1


func set_book_carried(item_index: int, carried: bool) -> void:
	if item_index < 0 or item_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[item_index]
	entry["carried"] = carried

	if carried and _hovered_book_index == item_index:
		_hovered_book_index = -1

	var prev_tween_variant: Variant = entry.get("tween", null)
	if prev_tween_variant is Tween:
		var prev_tween: Tween = prev_tween_variant as Tween
		if prev_tween.is_valid():
			prev_tween.kill()
	entry["tween"] = null

	var body_variant: Variant = entry.get("body", null)
	if body_variant is StaticBody3D and is_instance_valid(body_variant):
		var body: StaticBody3D = body_variant as StaticBody3D
		var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
		body.position = base_pos
		body.visible = not carried

	var mat_variant: Variant = entry.get("material", null)
	if mat_variant is StandardMaterial3D:
		var mat: StandardMaterial3D = mat_variant as StandardMaterial3D
		var base_color: Color = entry.get("base_color", SourceRecord.DEFAULT_SPINE_COLOR) as Color
		mat.albedo_color = base_color
		mat.emission_enabled = false

	var shape_variant: Variant = entry.get("shape", null)
	if shape_variant is CollisionShape3D and is_instance_valid(shape_variant):
		(shape_variant as CollisionShape3D).disabled = carried


func get_hidden_y() -> float:
	return HIDDEN_Y_OFFSET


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
	tween.tween_property(self, "position:y", HIDDEN_Y_OFFSET, SINK_DURATION_SEC)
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


func _kill_all_book_tweens() -> void:
	for entry: Dictionary in _book_entries:
		var tween_variant: Variant = entry.get("tween", null)
		if tween_variant is Tween:
			var book_tween: Tween = tween_variant as Tween
			if book_tween.is_valid():
				book_tween.kill()
		entry["tween"] = null


func _set_all_colliders_disabled(disabled: bool) -> void:
	if _hitbox_shape != null and is_instance_valid(_hitbox_shape):
		_hitbox_shape.disabled = disabled
	for entry: Dictionary in _book_entries:
		var shape_variant: Variant = entry.get("shape", null)
		if shape_variant is CollisionShape3D and is_instance_valid(shape_variant):
			var is_carried: bool = bool(entry.get("carried", false))
			(shape_variant as CollisionShape3D).disabled = disabled or is_carried


func _apply_book_hover_state(item_index: int, enabled: bool) -> void:
	if item_index < 0 or item_index >= _book_entries.size():
		return
	var entry: Dictionary = _book_entries[item_index]
	var body_variant: Variant = entry.get("body", null)
	var mat_variant: Variant = entry.get("material", null)
	if not (body_variant is StaticBody3D) or not is_instance_valid(body_variant):
		return

	var body: StaticBody3D = body_variant as StaticBody3D
	var base_pos: Vector3 = entry.get("base_pos", Vector3.ZERO) as Vector3
	var target_z: float = base_pos.z - BOOK_HOVER_PULL_Z if enabled else base_pos.z

	var prev_tween_variant: Variant = entry.get("tween", null)
	if prev_tween_variant is Tween:
		var prev_tween: Tween = prev_tween_variant as Tween
		if prev_tween.is_valid():
			prev_tween.kill()

	var tween: Tween = create_tween()
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(body, "position:z", target_z, BOOK_HOVER_TWEEN_SEC)
	entry["tween"] = tween

	if mat_variant is StandardMaterial3D:
		var mat: StandardMaterial3D = mat_variant as StandardMaterial3D
		var base_color: Color = entry.get("base_color", SourceRecord.DEFAULT_SPINE_COLOR) as Color
		var hover_color: Color = entry.get("hover_color", base_color) as Color
		mat.albedo_color = hover_color if enabled else base_color
		mat.emission_enabled = enabled
		if enabled:
			mat.emission = hover_color
			mat.emission_energy_multiplier = 0.22


func _build_visuals() -> void:
	_kill_all_book_tweens()
	_book_entries.clear()
	_hovered_book_index = -1
	for child: Node in get_children():
		child.queue_free()
	_is_highlighted = false

	_frame_material = StandardMaterial3D.new()
	_frame_material.albedo_color = FRAME_COLOR_NORMAL
	_frame_material.roughness = 0.9

	_build_frame()
	_build_individual_books()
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


func _build_individual_books() -> void:
	_books_root = Node3D.new()
	_books_root.name = "BooksRoot"
	add_child(_books_root)

	var items: Array[ShelfItem] = []
	if projection != null:
		items = projection.items

	var max_slots: int = SHELF_LEVEL_COUNT * MAX_BOOKS_PER_LEVEL
	var visible_count: int = mini(items.size(), max_slots)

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
		var book_size: Vector3 = Vector3(
			BOOK_BASE_WIDTH * width_factor,
			BOOK_BASE_HEIGHT * height_factor,
			BOOK_BASE_DEPTH
		)

		var surface_y: float = _get_level_surface_y(level)
		var base_pos: Vector3 = Vector3(
			x_start + float(col) * x_step,
			surface_y + book_size.y * 0.5,
			-0.02
		)

		var book_body: StaticBody3D = StaticBody3D.new()
		book_body.name = "Book_%02d" % idx
		book_body.position = base_pos
		book_body.collision_layer = COLLISION_LAYER_BOOK
		book_body.collision_mask = 0

		var anchor_id: String = item.anchor.id if item.anchor != null else ""
		book_body.set_meta("shelf_block", self)
		book_body.set_meta("item_index", idx)
		book_body.set_meta("source_id", item.source_id)
		book_body.set_meta("anchor_id", anchor_id)

		var base_color: Color = _mood_darken_spine_color(item.spine_color)
		var hover_color: Color = base_color.lightened(0.24)

		var book_mat: StandardMaterial3D = StandardMaterial3D.new()
		book_mat.albedo_color = base_color
		book_mat.roughness = 0.80

		var mesh_node: MeshInstance3D = MeshInstance3D.new()
		mesh_node.name = "SpineMesh"
		var box_mesh: BoxMesh = BoxMesh.new()
		box_mesh.size = book_size
		mesh_node.mesh = box_mesh
		mesh_node.material_override = book_mat
		book_body.add_child(mesh_node)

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
			"shape": shape_node,
			"item": item,
			"item_index": idx,
			"base_pos": base_pos,
			"base_color": base_color,
			"hover_color": hover_color,
			"tween": null,
			"carried": false,
		})


func _mood_darken_spine_color(raw_color: Color) -> Color:
	var muted: Color = raw_color.lerp(Color(0.16, 0.16, 0.18, 1.0), 0.28)
	return muted.darkened(0.18)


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
	body.collision_layer = COLLISION_LAYER_SHELF
	body.collision_mask = 0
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