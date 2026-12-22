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

var _repository: CatalogRepository = CatalogRepository.new()
var _snapshot: CatalogSnapshot = null
var _origin_label: String = "indisponível"

var _shelves_root: Node3D = null
var _active_shelves: Array[ShelfBlock] = []
var _retiring_shelves: Array[ShelfBlock] = []

var _camera_pivot: Node3D = null
var _is_looking: bool = false
var _target_yaw: float = 0.0
var _target_pitch: float = CAMERA_INITIAL_PITCH_RAD
var _current_yaw: float = 0.0
var _current_pitch: float = CAMERA_INITIAL_PITCH_RAD

var _hud: DeskHud = null


func _ready() -> void:
	_build_environment()
	_build_floor()
	_build_desk_and_warm_light()
	_build_camera()

	_shelves_root = Node3D.new()
	_shelves_root.name = "ShelvesRoot"
	add_child(_shelves_root)

	_build_hud()
	_load_initial_catalog()
	print("[BOOT_OK]")


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mouse_button: InputEventMouseButton = event as InputEventMouseButton
		if mouse_button.button_index == MOUSE_BUTTON_RIGHT:
			_is_looking = mouse_button.pressed
	elif event is InputEventMouseMotion and _is_looking:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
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


func _process(delta: float) -> void:
	if _camera_pivot == null:
		return
	var weight: float = clampf(delta * CAMERA_SMOOTH_SPEED, 0.0, 1.0)
	_current_yaw = lerpf(_current_yaw, _target_yaw, weight)
	_current_pitch = lerpf(_current_pitch, _target_pitch, weight)
	_camera_pivot.rotation = Vector3(_current_pitch, _current_yaw, 0.0)


func _build_environment() -> void:
	var world_env: WorldEnvironment = WorldEnvironment.new()
	world_env.name = "VoidEnvironment"

	var env: Environment = Environment.new()
	env.background_mode = Environment.BG_COLOR
	env.background_color = VOID_BG_COLOR
	env.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR
	env.ambient_light_color = Color(0.11, 0.13, 0.18, 1.0)
	env.ambient_light_energy = 0.55

	# Névoa tradicional leve, compatível com gl_compatibility (sem volumetric_fog)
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

	# Tampo da mesa
	_add_box_primitive(desk_root, "DeskTop", Vector3(2.2, 0.08, 1.05), Vector3(0.0, 0.78, 0.0), wood_mat)

	# 4 pernas
	var leg_offsets: Array[Vector3] = [
		Vector3(-0.98, 0.37, -0.42),
		Vector3(0.98, 0.37, -0.42),
		Vector3(-0.98, 0.37, 0.42),
		Vector3(0.98, 0.37, 0.42),
	]
	for idx: int in range(leg_offsets.size()):
		_add_box_primitive(desk_root, "DeskLeg_%d" % idx, Vector3(0.08, 0.74, 0.08), leg_offsets[idx], wood_mat)

	# Luminária de mesa (lado direito)
	var lamp_x: float = 0.72
	var lamp_z: float = -0.18
	_add_cylinder_primitive(desk_root, "LampBase", 0.12, 0.14, 0.04, Vector3(lamp_x, 0.84, lamp_z), metal_mat)
	_add_cylinder_primitive(desk_root, "LampStem", 0.022, 0.022, 0.46, Vector3(lamp_x, 1.09, lamp_z), metal_mat)
	_add_cylinder_primitive(desk_root, "LampShade", 0.08, 0.19, 0.16, Vector3(lamp_x - 0.04, 1.33, lamp_z), shade_mat)

	# Única luz dinâmica ativa na cena (calor na mesa, sem sombra para HD 4000)
	var desk_light: OmniLight3D = OmniLight3D.new()
	desk_light.name = "WarmDeskLight"
	desk_light.position = Vector3(lamp_x - 0.06, 1.24, lamp_z + 0.02)
	desk_light.light_color = WARM_LAMP_COLOR
	desk_light.light_energy = 2.6
	desk_light.omni_range = 11.5
	desk_light.omni_attenuation = 1.45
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

	var camera: Camera3D = Camera3D.new()
	camera.name = "DeskCamera"
	camera.fov = 58.0
	camera.near = 0.05
	camera.far = 90.0
	camera.current = true
	_camera_pivot.add_child(camera)


func _build_hud() -> void:
	_hud = DeskHud.new()
	_hud.name = "DeskHud"
	add_child(_hud)
	_hud.raise_all_requested.connect(_on_raise_all_requested)
	_hud.filter_tag_requested.connect(_on_filter_tag_requested)
	_hud.collapse_requested.connect(_on_collapse_requested)


func _load_initial_catalog() -> void:
	var result: CatalogLoadResult = _repository.load_default()
	if not result.ok or result.snapshot == null:
		_snapshot = null
		_origin_label = result.origin_path.get_file() if not result.origin_path.is_empty() else "desconhecida"
		_hud.set_controls_enabled(false)
		_hud.set_available_tags([])
		_hud.show_error("[%s] %s" % [result.error_code, result.error_message])
		_hud.set_status(_origin_label, 0, 0, "Falha ao carregar catálogo")
		return

	_snapshot = result.snapshot
	_origin_label = result.origin_path.get_file()
	if result.is_sample_fallback:
		_origin_label += " (exemplo)"

	_hud.clear_error()
	_hud.set_controls_enabled(true)
	_hud.set_available_tags(ShelfQuery.list_all_tags(_snapshot))
	_hud.set_status(_origin_label, 0, 0, "Pronto — clique direito para olhar ao redor")


func _on_raise_all_requested() -> void:
	if _snapshot == null:
		return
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

	var projection: ShelfProjection = ShelfQuery.build_shelf_by_tag(_snapshot, normalized)
	if projection.is_empty():
		_retire_active_shelves()
		_hud.set_status(_origin_label, 0, 0, "Nenhuma âncora para #%s" % normalized)
		return

	var single_list: Array[ShelfProjection] = [projection]
	_present_projections(single_list, "Filtro: #%s" % normalized)


func _on_collapse_requested() -> void:
	_retire_active_shelves()
	_hud.set_status(_origin_label, 0, 0, "Estantes recolhidas")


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
	# Cliques rápidos: libera imediatamente estantes que já estavam afundando para evitar acúmulo/sobreposição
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