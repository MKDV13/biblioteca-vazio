class_name LibraryVoidScene
extends Node3D

const VOID_BG_COLOR: Color = Color(0.031, 0.039, 0.059, 1.0)
const WARM_LAMP_COLOR: Color = Color(1.0, 0.745, 0.463, 1.0)
const LAYOUT_SEED: int = ShelfQuery.DEFAULT_LAYOUT_SEED
const MAX_SHELVES: int = ShelfQuery.DEFAULT_MAX_SHELVES
const DESK_CLEARANCE_RADIUS: float = 4.6
const STAGGER_DELAY_SEC: float = 0.06

const CAMERA_SEATED_POS: Vector3 = Vector3(0.0, 1.48, 1.42)
const CAMERA_INITIAL_PITCH_RAD: float = deg_to_rad(-11.0)
const CAMERA_YAW_LIMIT_RAD: float = deg_to_rad(56.0)
const CAMERA_PITCH_MIN_RAD: float = deg_to_rad(-26.0)
const CAMERA_PITCH_MAX_RAD: float = deg_to_rad(20.0)
const CAMERA_LOOK_SENSITIVITY: float = 0.0035
const CAMERA_SMOOTH_SPEED: float = 10.0

const CLICK_DRAG_THRESHOLD_PX: float = 8.0
const RAYCAST_MAX_DISTANCE: float = 60.0

var _repository: CatalogRepository = CatalogRepository.new()
var _snapshot: CatalogSnapshot = null
var _origin_label: String = "indisponível"

var _shelves_root: Node3D = null
var _active_shelves: Array[ShelfBlock] = []
var _retiring_shelves: Array[ShelfBlock] = []
var _hovered_shelf: ShelfBlock = null
var _hovered_book_shelf: ShelfBlock = null
var _hovered_book_index: int = -1

var _view_mode: String = "none"
var _current_filter_tag: String = ""
var _open_shelf_id: String = ""

var _camera_pivot: Node3D = null
var _camera: Camera3D = null
var _is_looking: bool = false
var _left_pressing: bool = false
var _left_press_pos: Vector2 = Vector2.ZERO
var _target_yaw: float = 0.0
var _target_pitch: float = CAMERA_INITIAL_PITCH_RAD
var _current_yaw: float = 0.0
var _current_pitch: float = CAMERA_INITIAL_PITCH_RAD

var _hud: DeskHud = null
var _preview_panel: BookPreviewPanel = null
var _reader_panel: BookReaderPanel = null
var _import_panel: ImportDialogPanel = null


func _ready() -> void:
	_build_environment()
	_build_floor()
	_build_desk_and_warm_light()
	_build_camera()

	_shelves_root = Node3D.new()
	_shelves_root.name = "ShelvesRoot"
	add_child(_shelves_root)

	_build_hud()
	_build_preview_overlay()
	_build_reader_overlay()
	_build_import_overlay()
	_load_initial_catalog()
	print("[BOOT_OK]")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey:
		var key_event: InputEventKey = event as InputEventKey
		if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
			if _import_panel != null and _import_panel.visible:
				_import_panel.close_dialog()
				get_viewport().set_input_as_handled()
			elif _reader_panel != null and _reader_panel.visible:
				_reader_panel.close_reader()
				get_viewport().set_input_as_handled()
		return

	if _is_modal_open():
		return

	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_RIGHT:
			_is_looking = mouse_button.pressed
			if _is_looking:
				_clear_hover_highlight()
		elif mouse_button.button_index == MOUSE_BUTTON_LEFT:
			if mouse_button.pressed:
				_left_pressing = true
				_left_press_pos = mouse_button.position
			elif _left_pressing:
				_left_pressing = false
				if mouse_button.position.distance_to(_left_press_pos) <= CLICK_DRAG_THRESHOLD_PX:
					var book_hit: Dictionary = _pick_book_at(mouse_button.position)
					if not book_hit.is_empty():
						var book_shelf: ShelfBlock = book_hit["shelf"] as ShelfBlock
						# TODO(Lote 6.1): passar book_hit["item_index"] / anchor_id para abrir direto no item clicado
						_open_shelf_in_reader(book_shelf)
					else:
						var clicked_shelf: ShelfBlock = _pick_shelf_at(mouse_button.position)
						if clicked_shelf != null:
							_open_shelf_in_reader(clicked_shelf)
	elif event is InputEventMouseMotion:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		if _is_looking:
			_target_yaw = clampf(
				_target_yaw - motion.relative.x * CAMERA_LOOK_SENSITIVITY,
				-CAMERA_YAW_LIMIT_RAD,
				CAMERA_YAW_LIMIT_RAD
			)
			_target_pitch = clampf(
				_target_pitch - motion.relative.y * CAMERA_LOOK_SENSITIVITY,
				CAMERA_PITCH_MIN_RAD,
				CAMERA_PITCH_MAX_RAD
			)
		else:
			_update_hover_at(motion.position)


func _process(delta: float) -> void:
	if _camera_pivot == null:
		return
	var weight: float = clampf(delta * CAMERA_SMOOTH_SPEED, 0.0, 1.0)
	_current_yaw = lerpf(_current_yaw, _target_yaw, weight)
	_current_pitch = lerpf(_current_pitch, _target_pitch, weight)
	_camera_pivot.rotation = Vector3(_current_pitch, _current_yaw, 0.0)


func _is_modal_open() -> bool:
	var reader_open: bool = _reader_panel != null and _reader_panel.visible
	var import_open: bool = _import_panel != null and _import_panel.visible
	return reader_open or import_open


func _build_environment() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "VoidEnvironment"

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = VOID_BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.11, 0.13, 0.18, 1.0)
	env.ambient_light_energy = 0.55

	env.fog_enabled = true
	env.fog_light_color = VOID_BG_COLOR
	env.fog_light_energy = 1.0
	env.fog_density = 0.045

	world_env.environment = env
	add_child(world_env)


func _build_floor() -> void:
	var floor_mesh_node: MeshInstance3D = MeshInstance3D.new()
	floor_mesh_node.name = "VoidFloor"

	var plane: PlaneMesh = PlaneMesh.new()
	plane.size = Vector2(140.0, 140.0)
	floor_mesh_node.mesh = plane

	var floor_mat: StandardMaterial3D = StandardMaterial3D.new()
	floor_mat.albedo_color = Color(0.045, 0.052, 0.072, 1.0)
	floor_mat.roughness = 0.96
	floor_mesh_node.material_override = floor_mat

	add_child(floor_mesh_node)


func _build_desk_and_warm_light() -> void:
	var desk_root: Node3D = Node3D.new()
	desk_root.name = "LibrarianDesk"
	add_child(desk_root)

	var wood_mat: StandardMaterial3D = StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.20, 0.14, 0.10, 1.0)
	wood_mat.roughness = 0.82

	var metal_mat: StandardMaterial3D = StandardMaterial3D.new()
	metal_mat.albedo_color = Color(0.14, 0.14, 0.16, 1.0)
	metal_mat.roughness = 0.55

	var shade_mat: StandardMaterial3D = StandardMaterial3D.new()
	shade_mat.albedo_color = Color(0.22, 0.28, 0.22, 1.0)
	shade_mat.roughness = 0.65

	_add_box_primitive(desk_root, "DeskTop", Vector3(2.2, 0.08, 1.05), Vector3(0.0, 0.78, 0.0), wood_mat)

	var leg_offsets: Array[Vector3] = [
		Vector3(-0.98, 0.37, -0.42),
		Vector3(0.98, 0.37, -0.42),
		Vector3(-0.98, 0.37, 0.42),
		Vector3(0.98, 0.37, 0.42),
	]
	for idx: int in range(leg_offsets.size()):
		_add_box_primitive(desk_root, "DeskLeg_%d" % idx, Vector3(0.08, 0.74, 0.08), leg_offsets[idx], wood_mat)

	# Micro-ajuste: deslocada mais à direita e atrás para liberar a base acima do HUD
	var lamp_x: float = 0.88
	var lamp_z: float = -0.30
	_add_cylinder_primitive(desk_root, "LampBase", 0.12, 0.14, 0.04, Vector3(lamp_x, 0.84, lamp_z), metal_mat)
	_add_cylinder_primitive(desk_root, "LampStem", 0.022, 0.022, 0.48, Vector3(lamp_x, 1.10, lamp_z), metal_mat)
	_add_cylinder_primitive(desk_root, "LampShade", 0.08, 0.19, 0.15, Vector3(lamp_x - 0.04, 1.35, lamp_z), shade_mat)

	# Lâmpada unshaded levemente exposta sob a borda da cúpula (zero luz dinâmica adicional)
	var bulb_node: MeshInstance3D = MeshInstance3D.new()
	bulb_node.name = "LampBulbVisual"
	var bulb_mesh: SphereMesh = SphereMesh.new()
	bulb_mesh.radius = 0.052
	bulb_mesh.height = 0.104
	bulb_mesh.radial_segments = 12
	bulb_mesh.rings = 8
	bulb_node.mesh = bulb_mesh
	var bulb_mat: StandardMaterial3D = StandardMaterial3D.new()
	bulb_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	bulb_mat.albedo_color = Color(1.0, 0.90, 0.66, 1.0)
	bulb_node.material_override = bulb_mat
	bulb_node.position = Vector3(lamp_x - 0.04, 1.245, lamp_z)
	desk_root.add_child(bulb_node)

	# Única luz dinâmica ativa na cena
	var desk_light: OmniLight3D = OmniLight3D.new()
	desk_light.name = "WarmDeskLight"
	desk_light.position = Vector3(lamp_x - 0.24, 1.18, lamp_z + 0.16)
	desk_light.light_color = WARM_LAMP_COLOR
	desk_light.light_energy = 2.85
	desk_light.omni_range = 10.8
	desk_light.omni_attenuation = 1.55
	desk_light.shadow_enabled = false
	desk_root.add_child(desk_light)


func _add_box_primitive(
	parent: Node3D,
	node_name: String,
	size: Vector3,
	pos: Vector3,
	material: Material
) -> void:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	var mesh: BoxMesh = BoxMesh.new()
	mesh.size = size
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)


func _add_cylinder_primitive(
	parent: Node3D,
	node_name: String,
	top_radius: float,
	bottom_radius: float,
	height: float,
	pos: Vector3,
	material: Material
) -> void:
	var instance: MeshInstance3D = MeshInstance3D.new()
	instance.name = node_name
	var mesh: CylinderMesh = CylinderMesh.new()
	mesh.top_radius = top_radius
	mesh.bottom_radius = bottom_radius
	mesh.height = height
	mesh.radial_segments = 16
	instance.mesh = mesh
	instance.material_override = material
	instance.position = pos
	parent.add_child(instance)


func _build_camera() -> void:
	_camera_pivot = Node3D.new()
	_camera_pivot.name = "SeatedCameraPivot"
	_camera_pivot.position = CAMERA_SEATED_POS
	_camera_pivot.rotation = Vector3(_current_pitch, _current_yaw, 0.0)
	add_child(_camera_pivot)

	_camera = Camera3D.new()
	_camera.name = "DeskCamera"
	_camera.fov = 58.0
	_camera.near = 0.05
	_camera.far = 90.0
	_camera.current = true
	_camera_pivot.add_child(_camera)


func _build_hud() -> void:
	_hud = DeskHud.new()
	_hud.name = "DeskHud"
	add_child(_hud)
	_hud.raise_all_requested.connect(_on_raise_all_requested)
	_hud.filter_tag_requested.connect(_on_filter_tag_requested)
	_hud.collapse_requested.connect(_on_collapse_requested)
	_hud.open_reader_requested.connect(_on_open_reader_requested)
	_hud.import_requested.connect(_on_open_import_requested)


func _build_preview_overlay() -> void:
	var preview_layer: CanvasLayer = CanvasLayer.new()
	preview_layer.name = "PreviewLayer"
	preview_layer.layer = 8
	add_child(preview_layer)

	_preview_panel = BookPreviewPanel.new()
	_preview_panel.name = "BookPreviewPanel"
	preview_layer.add_child(_preview_panel)


func _build_reader_overlay() -> void:
	var reader_layer: CanvasLayer = CanvasLayer.new()
	reader_layer.name = "ReaderLayer"
	reader_layer.layer = 10
	add_child(reader_layer)

	_reader_panel = BookReaderPanel.new()
	_reader_panel.name = "BookReaderPanel"
	reader_layer.add_child(_reader_panel)
	_reader_panel.closed.connect(_on_reader_closed)
	_reader_panel.save_anchor_requested.connect(_on_save_anchor_requested)
	_reader_panel.delete_anchor_requested.connect(_on_delete_anchor_requested)


func _build_import_overlay() -> void:
	var import_layer: CanvasLayer = CanvasLayer.new()
	import_layer.name = "ImportLayer"
	import_layer.layer = 12
	add_child(import_layer)

	_import_panel = ImportDialogPanel.new()
	_import_panel.name = "ImportDialogPanel"
	import_layer.add_child(_import_panel)
	_import_panel.closed.connect(_on_import_closed)
	_import_panel.import_requested.connect(_on_import_path_requested)


func _load_initial_catalog() -> void:
	var result: CatalogLoadResult = _repository.load_default()
	if not result.ok or result.snapshot == null:
		_snapshot = null
		_origin_label = result.origin_path if not result.origin_path.is_empty() else "desconhecida"
		_hud.set_controls_enabled(false)
		_hud.set_available_tags([])
		_hud.show_error("[%s] %s" % [result.error_code, result.error_message])
		_hud.set_status(_origin_label, 0, 0, "Falha ao carregar catálogo")
		return

	_snapshot = result.snapshot
	if result.is_sample_fallback:
		_origin_label = "%s (exemplo)" % result.origin_path.get_file()
	else:
		_origin_label = result.origin_path

	_hud.clear_error()
	_hud.set_controls_enabled(true)
	_hud.set_available_tags(ShelfQuery.list_all_tags(_snapshot))
	_hud.set_status(_origin_label, 0, 0, "Clique em uma estante ou use o painel")


func _on_raise_all_requested() -> void:
	if _snapshot == null:
		return
	_view_mode = "all"
	_current_filter_tag = ""
	var projections: Array[ShelfProjection] = ShelfQuery.build_all_shelves(
		_snapshot,
		"by_source",
		MAX_SHELVES
	)
	_present_projections(projections, "Modo: todas as fontes")


func _on_filter_tag_requested(raw_tag: String) -> void:
	if _snapshot == null:
		return
	var normalized: String = CatalogRepository.normalize_tag(raw_tag)
	if normalized.is_empty():
		_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), "Informe ou selecione uma tag")
		return

	_view_mode = "tag"
	_current_filter_tag = normalized
	var projection: ShelfProjection = ShelfQuery.build_shelf_by_tag(_snapshot, normalized)
	if projection.is_empty():
		_retire_active_shelves()
		_hud.set_status(_origin_label, 0, 0, "Nenhuma âncora para #%s" % normalized)
		return

	var single_list: Array[ShelfProjection] = [projection]
	_present_projections(single_list, "Filtro: #%s" % normalized)


func _on_collapse_requested() -> void:
	_view_mode = "none"
	_current_filter_tag = ""
	_retire_active_shelves()
	_hud.set_status(_origin_label, 0, 0, "Estantes recolhidas")


func _on_open_reader_requested() -> void:
	if _active_shelves.is_empty():
		return
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf):
			_open_shelf_in_reader(shelf)
			return


func _on_open_import_requested() -> void:
	if _snapshot == null or _import_panel == null:
		return
	if _reader_panel != null and _reader_panel.visible:
		_reader_panel.close_reader()
	_is_looking = false
	_left_pressing = false
	_clear_hover_highlight()
	_import_panel.open_dialog()


func _on_import_closed() -> void:
	_is_looking = false
	_left_pressing = false


func _on_import_path_requested(raw_path: String, custom_title: String, dominant_color: String) -> void:
	if _snapshot == null:
		_import_panel.show_error("Catálogo não carregado.")
		return

	var result: ImportResult = CatalogImporter.import_path(
		_snapshot,
		raw_path,
		custom_title,
		dominant_color
	)
	if not result.ok or result.snapshot == null:
		_import_panel.show_import_result(result, false)
		return

	var must_save: bool = result.has_changes() or not FileAccess.file_exists(CatalogRepository.USER_CATALOG_PATH)
	if must_save:
		var save_err: Error = _repository.save_user_catalog(result.snapshot)
		if save_err != OK:
			var io_msg: String = "Falha ao gravar %s (código %d)." % [CatalogRepository.USER_CATALOG_PATH, save_err]
			_import_panel.show_error(io_msg)
			_hud.show_error(io_msg)
			return
		_origin_label = CatalogRepository.USER_CATALOG_PATH

	_snapshot = result.snapshot
	_hud.clear_error()
	_hud.set_available_tags(ShelfQuery.list_all_tags(_snapshot))
	_rebuild_active_view_after_mutation()
	_import_panel.show_import_result(result, must_save)


func _open_shelf_in_reader(shelf: ShelfBlock) -> void:
	if shelf == null or _reader_panel == null or _snapshot == null:
		return
	var projection: ShelfProjection = shelf.get_projection()
	if projection == null:
		return
	_is_looking = false
	_left_pressing = false
	_clear_hover_highlight()
	_open_shelf_id = projection.shelf_id
	_reader_panel.open_projection(projection, _snapshot, 0)


func _on_reader_closed() -> void:
	_open_shelf_id = ""
	_is_looking = false
	_left_pressing = false


func _on_save_anchor_requested(
	anchor_id: String,
	source_id: String,
	locator: String,
	title: String,
	date_text: String,
	note: String,
	raw_tags: Array,
	meta: Dictionary
) -> void:
	var mutation: AnchorMutationResult = CatalogEditor.upsert_anchor(
		_snapshot,
		anchor_id,
		source_id,
		locator,
		title,
		date_text,
		note,
		raw_tags,
		meta
	)
	_apply_catalog_mutation(mutation, "Salvo em %s" % CatalogRepository.USER_CATALOG_PATH)


func _on_delete_anchor_requested(anchor_id: String) -> void:
	var mutation: AnchorMutationResult = CatalogEditor.delete_anchor(_snapshot, anchor_id)
	_apply_catalog_mutation(mutation, "Post-it excluído e salvo em %s" % CatalogRepository.USER_CATALOG_PATH)


func _apply_catalog_mutation(mutation: AnchorMutationResult, success_message: String) -> void:
	if mutation == null or not mutation.ok or mutation.snapshot == null:
		var err_code: String = mutation.error_code if mutation != null else "UNKNOWN_ERROR"
		var err_msg: String = mutation.error_message if mutation != null else "Erro desconhecido."
		var full_err: String = "[%s] %s" % [err_code, err_msg]
		_reader_panel.show_feedback(full_err, true)
		_hud.show_error(full_err)
		return

	var save_err: Error = _repository.save_user_catalog(mutation.snapshot)
	if save_err != OK:
		var io_msg: String = "Falha ao gravar %s (código %d)." % [CatalogRepository.USER_CATALOG_PATH, save_err]
		_reader_panel.show_feedback(io_msg, true)
		_hud.show_error(io_msg)
		return

	_snapshot = mutation.snapshot
	_origin_label = CatalogRepository.USER_CATALOG_PATH
	_hud.clear_error()
	_hud.set_available_tags(ShelfQuery.list_all_tags(_snapshot))

	var updated_open_projection: ShelfProjection = _rebuild_active_view_after_mutation()
	if _reader_panel != null and _reader_panel.visible:
		_reader_panel.refresh_after_mutation(
			updated_open_projection,
			_snapshot,
			mutation.anchor_id,
			success_message,
			false
		)


func _rebuild_active_view_after_mutation() -> ShelfProjection:
	if _snapshot == null:
		_retire_active_shelves()
		return null

	var projections: Array[ShelfProjection] = []
	var detail: String = ""

	if _view_mode == "all":
		projections = ShelfQuery.build_all_shelves(_snapshot, "by_source", MAX_SHELVES)
		detail = "Modo: todas as fontes"
		_present_projections(projections, detail)
	elif _view_mode == "tag" and not _current_filter_tag.is_empty():
		var tag_proj: ShelfProjection = ShelfQuery.build_shelf_by_tag(_snapshot, _current_filter_tag)
		if tag_proj.is_empty():
			_retire_active_shelves()
			_hud.set_status(_origin_label, 0, 0, "Nenhuma âncora restante para #%s" % _current_filter_tag)
			return tag_proj
		projections = [tag_proj]
		detail = "Filtro: #%s" % _current_filter_tag
		_present_projections(projections, detail)
	else:
		_hud.set_status(_origin_label, _active_shelves.size(), _count_active_items(), "Catálogo atualizado")

	for projection: ShelfProjection in projections:
		if projection.shelf_id == _open_shelf_id:
			return projection

	if not projections.is_empty():
		_open_shelf_id = projections[0].shelf_id
		return projections[0]

	if _open_shelf_id.begins_with("tag:"):
		return ShelfQuery.build_shelf_by_tag(_snapshot, _open_shelf_id.substr(4))

	return null


func _pick_book_at(screen_pos: Vector2) -> Dictionary:
	if _camera == null:
		return {}
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return {}

	var ray_origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var ray_end: Vector3 = ray_origin + _camera.project_ray_normal(screen_pos) * RAYCAST_MAX_DISTANCE
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.collision_mask = ShelfBlock.COLLISION_LAYER_BOOK

	var hit: Dictionary = world_3d.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return {}

	var collider_variant: Variant = hit.get("collider", null)
	if not (collider_variant is StaticBody3D):
		return {}
	var body: StaticBody3D = collider_variant as StaticBody3D
	if not body.has_meta("shelf_block") or not body.has_meta("item_index"):
		return {}

	var shelf_variant: Variant = body.get_meta("shelf_block")
	if not (shelf_variant is ShelfBlock):
		return {}
	var shelf: ShelfBlock = shelf_variant as ShelfBlock
	if not is_instance_valid(shelf) or not _active_shelves.has(shelf):
		return {}

	var item_index: int = int(body.get_meta("item_index"))
	var item: ShelfItem = shelf.get_book_item(item_index)
	if item == null:
		return {}

	return {
		"shelf": shelf,
		"item_index": item_index,
		"item": item,
	}


func _pick_shelf_at(screen_pos: Vector2) -> ShelfBlock:
	if _camera == null:
		return null
	var world_3d: World3D = get_world_3d()
	if world_3d == null:
		return null

	var ray_origin: Vector3 = _camera.project_ray_origin(screen_pos)
	var ray_end: Vector3 = ray_origin + _camera.project_ray_normal(screen_pos) * RAYCAST_MAX_DISTANCE
	var query: PhysicsRayQueryParameters3D = PhysicsRayQueryParameters3D.create(ray_origin, ray_end)
	query.collide_with_areas = false
	query.collide_with_bodies = true
	query.collision_mask = ShelfBlock.COLLISION_LAYER_SHELF

	var hit: Dictionary = world_3d.direct_space_state.intersect_ray(query)
	if hit.is_empty():
		return null

	var collider_variant: Variant = hit.get("collider", null)
	if not (collider_variant is Node):
		return null
	var parent_node: Node = (collider_variant as Node).get_parent()
	if parent_node is ShelfBlock:
		var shelf: ShelfBlock = parent_node as ShelfBlock
		if _active_shelves.has(shelf):
			return shelf
	return null


func _update_hover_at(screen_pos: Vector2) -> void:
	var book_hit: Dictionary = _pick_book_at(screen_pos)
	if not book_hit.is_empty():
		var hit_shelf: ShelfBlock = book_hit["shelf"] as ShelfBlock
		var hit_index: int = int(book_hit["item_index"])
		var hit_item: ShelfItem = book_hit["item"] as ShelfItem

		if hit_shelf == _hovered_book_shelf and hit_index == _hovered_book_index:
			return

		_clear_hover_highlight()
		_hovered_book_shelf = hit_shelf
		_hovered_book_index = hit_index
		_hovered_book_shelf.set_book_highlighted(hit_index, true)
		if _preview_panel != null:
			_preview_panel.show_preview(hit_item, hit_index, hit_shelf.get_book_count())
		return

	var shelf_hit: ShelfBlock = _pick_shelf_at(screen_pos)
	if shelf_hit == _hovered_shelf and _hovered_book_shelf == null:
		return

	_clear_hover_highlight()
	if shelf_hit != null and is_instance_valid(shelf_hit):
		_hovered_shelf = shelf_hit
		_hovered_shelf.set_highlighted(true)


func _clear_hover_highlight() -> void:
	if _hovered_book_shelf != null and is_instance_valid(_hovered_book_shelf):
		_hovered_book_shelf.clear_book_highlights()
	_hovered_book_shelf = null
	_hovered_book_index = -1

	if _hovered_shelf != null and is_instance_valid(_hovered_shelf):
		_hovered_shelf.set_highlighted(false)
	_hovered_shelf = null

	if _preview_panel != null:
		_preview_panel.hide_preview(false)


func _present_projections(projections: Array[ShelfProjection], detail: String) -> void:
	_retire_active_shelves()

	var slots: Array[Transform3D] = ShelfQuery.compute_deterministic_slots(
		projections.size(),
		LAYOUT_SEED,
		DESK_CLEARANCE_RADIUS
	)

	var total_items: int = 0
	for idx: int in range(projections.size()):
		var projection: ShelfProjection = projections[idx]
		var slot: Transform3D = slots[idx]
		total_items += projection.items.size()

		var shelf: ShelfBlock = ShelfBlock.new()
		shelf.configure(projection)
		var hidden_origin: Vector3 = Vector3(slot.origin.x, shelf.get_hidden_y(), slot.origin.z)
		shelf.transform = Transform3D(slot.basis, hidden_origin)
		_shelves_root.add_child(shelf)
		shelf.rise_to(0.0, float(idx) * STAGGER_DELAY_SEC)
		_active_shelves.append(shelf)

	_hud.set_status(_origin_label, _active_shelves.size(), total_items, detail)


func _retire_active_shelves() -> void:
	_clear_hover_highlight()
	for old_shelf: ShelfBlock in _retiring_shelves:
		if is_instance_valid(old_shelf):
			old_shelf.cancel_and_free_immediately()
	_retiring_shelves.clear()

	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf):
			shelf.sink_and_free(0.0)
			_retiring_shelves.append(shelf)
	_active_shelves.clear()


func _count_active_items() -> int:
	var total: int = 0
	for shelf: ShelfBlock in _active_shelves:
		if is_instance_valid(shelf) and shelf.projection != null:
			total += shelf.projection.items.size()
	return total
