class_name TaygetaArchitectureRig
extends Node3D

const EMERGE_DURATION_SEC: float = 0.85
const SUBMERGE_DURATION_SEC: float = 0.45
const MATERIAL_TEX_SIZE: int = 256
const EXTRA_CULL_MARGIN: float = 4.0

const MONOLITH_BOOKS_SHADER_CODE: String = """shader_type spatial;
render_mode cull_back;

varying vec3 v_book_color;

void vertex() {
	v_book_color = INSTANCE_CUSTOM.rgb;
}

void fragment() {
	float ao = clamp(UV2.x, 0.0, 1.0);
	float is_pages = step(1.5, UV2.y);
	vec3 page_col = vec3(0.68, 0.62, 0.50);
	vec3 base_col = mix(v_book_color * mix(0.68, 1.0, ao), page_col * ao, is_pages);
	ALBEDO = base_col;
	ROUGHNESS = mix(0.78, 0.94, is_pages);
	METALLIC = 0.0;
}
"""

static var _pillar_mesh_cache: Dictionary = {}
static var _gallery_mesh_cache: Dictionary = {}
static var _monolith_bay_mesh: ArrayMesh = null
static var _rings_mesh_cache: Dictionary = {}
static var _monolith_books_material: ShaderMaterial = null
static var _fallback_material_factory: ProceduralMaterialFactory = null

var _material_factory: ProceduralMaterialFactory = null
var _nodes_built: bool = false
var _rings_root: Node3D = null
var _brass_rings_mesh: MeshInstance3D = null
var _rising_root: Node3D = null
var _pillars_wood_mm: MultiMeshInstance3D = null
var _pillars_brass_mm: MultiMeshInstance3D = null
var _galleries_wood_mm: MultiMeshInstance3D = null
var _galleries_brass_mm: MultiMeshInstance3D = null
var _monolith_bays_mm: MultiMeshInstance3D = null
var _monolith_books_mm: MultiMeshInstance3D = null

var _current_tier_info: Dictionary = TaygetaArchitecture.compute_growth_tier(0, 0, TaygetaArchitecture.MODE_TIER_0)
var _current_tier: int = 0
var _emerged: bool = false
var _active_tween: Tween = null
var _instance_counts: Dictionary = {
	"pillars": 0,
	"galleries": 0,
	"monolith_bays": 0,
	"monolith_books": 0,
	"brass_rings": 0,
}


func _ready() -> void:
	_ensure_nodes()


func _exit_tree() -> void:
	_kill_tween()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_kill_tween()


func set_material_factory(factory: ProceduralMaterialFactory) -> void:
	_material_factory = factory
	if _nodes_built:
		_apply_materials()


func get_current_tier() -> int:
	return _current_tier


func get_current_tier_info() -> Dictionary:
	return _current_tier_info.duplicate(true)


func is_emerged() -> bool:
	return _emerged


func get_instance_counts() -> Dictionary:
	return _instance_counts.duplicate(true)


func apply_tier(
	tier_info: Dictionary,
	seed_value: int = 42,
	emerged: bool = true,
	animated: bool = false
) -> void:
	_ensure_nodes()
	_apply_materials()

	_current_tier_info = tier_info.duplicate(true)
	_current_tier = int(_current_tier_info.get("tier", 0))

	var layout: Dictionary = TaygetaArchitecture.build_architecture_layout(_current_tier_info, seed_value)
	var pillars_raw: Array = layout.get("pillars", []) as Array
	var galleries_raw: Array = layout.get("gallery_arcs", []) as Array
	var monolith_bays_raw: Array = layout.get("monolith_bays", []) as Array
	var monolith_books_raw: Array = layout.get("monolith_books", []) as Array
	var rings_var: Variant = layout.get("brass_rings", PackedFloat32Array())
	var brass_rings: PackedFloat32Array = rings_var as PackedFloat32Array if rings_var is PackedFloat32Array else PackedFloat32Array()

	var pillar_height: float = float(_current_tier_info.get("pillar_height", 12.0))
	var gallery_radius: float = float(layout.get("gallery_radius", 8.4))
	var gallery_arc_rad: float = float(layout.get("gallery_arc_rad", 0.52))

	# 1. Anéis concêntricos de latão no piso (1 único draw call)
	if brass_rings.is_empty():
		_brass_rings_mesh.mesh = null
		_brass_rings_mesh.visible = false
	else:
		_brass_rings_mesh.mesh = _get_combined_rings_mesh(brass_rings)
		_brass_rings_mesh.visible = true

	# 2. Pilares (madeira + latão)
	if pillars_raw.is_empty() or pillar_height <= 0.0:
		_clear_multimesh(_pillars_wood_mm)
		_clear_multimesh(_pillars_brass_mm)
	else:
		var pillar_meshes: Dictionary = _get_pillar_meshes(pillar_height)
		_populate_white_multimesh(_pillars_wood_mm, pillar_meshes["wood_mesh"] as ArrayMesh, pillars_raw)
		_populate_white_multimesh(_pillars_brass_mm, pillar_meshes["brass_mesh"] as ArrayMesh, pillars_raw)

	# 3. Arcos de galeria (madeira + latão)
	if galleries_raw.is_empty():
		_clear_multimesh(_galleries_wood_mm)
		_clear_multimesh(_galleries_brass_mm)
	else:
		var gallery_meshes: Dictionary = _get_gallery_meshes(gallery_radius, gallery_arc_rad)
		_populate_white_multimesh(_galleries_wood_mm, gallery_meshes["wood_mesh"] as ArrayMesh, galleries_raw)
		_populate_white_multimesh(_galleries_brass_mm, gallery_meshes["brass_mesh"] as ArrayMesh, galleries_raw)

	# 4. Baias monolíticas
	if monolith_bays_raw.is_empty():
		_clear_multimesh(_monolith_bays_mm)
	else:
		_populate_white_multimesh(_monolith_bays_mm, _get_monolith_bay_mesh(), monolith_bays_raw)

	# 5. Livros em silhueta nas baias monolíticas (1 único draw call, sem textura)
	_populate_monolith_books_multimesh(monolith_books_raw)

	_instance_counts = {
		"pillars": pillars_raw.size(),
		"galleries": galleries_raw.size(),
		"monolith_bays": monolith_bays_raw.size(),
		"monolith_books": monolith_books_raw.size(),
		"brass_rings": brass_rings.size(),
	}

	set_emerged(emerged, animated)


func set_emerged(emerged: bool, animated: bool = true) -> void:
	_ensure_nodes()
	_emerged = emerged
	_kill_tween()

	var target_y: float = 0.0 if emerged else _get_submerged_y()
	var has_structure: bool = _current_tier > 0

	if not has_structure:
		_rising_root.position.y = target_y
		_rising_root.visible = false
		return

	if not animated or not _can_run_tween():
		_rising_root.position.y = target_y
		_rising_root.visible = emerged
		return

	if emerged:
		_rising_root.visible = true
		var tween: Tween = create_tween()
		_active_tween = tween
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(_rising_root, "position:y", 0.0, EMERGE_DURATION_SEC)
		tween.tween_callback(_on_emerge_finished)
	else:
		var tween_out: Tween = create_tween()
		_active_tween = tween_out
		tween_out.set_trans(Tween.TRANS_CUBIC)
		tween_out.set_ease(Tween.EASE_IN)
		tween_out.tween_property(_rising_root, "position:y", target_y, SUBMERGE_DURATION_SEC)
		tween_out.tween_callback(_on_submerge_finished)


func _on_emerge_finished() -> void:
	_active_tween = null


func _on_submerge_finished() -> void:
	_active_tween = null
	if not _emerged and _rising_root != null:
		_rising_root.visible = false


func _get_submerged_y() -> float:
	var h: float = float(_current_tier_info.get("pillar_height", 12.0))
	return -maxf(h + 1.5, 13.5)


func _kill_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _can_run_tween() -> bool:
	return is_inside_tree() and DisplayServer.get_name() != "headless"


func _ensure_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_rings_root = Node3D.new()
	_rings_root.name = "BrassRingsRoot"
	add_child(_rings_root)

	_brass_rings_mesh = MeshInstance3D.new()
	_brass_rings_mesh.name = "ConcentricBrassRingsMesh"
	_brass_rings_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_brass_rings_mesh.extra_cull_margin = EXTRA_CULL_MARGIN
	_brass_rings_mesh.visible = false
	_rings_root.add_child(_brass_rings_mesh)

	_rising_root = Node3D.new()
	_rising_root.name = "RisingArchitectureRoot"
	_rising_root.visible = false
	add_child(_rising_root)

	_pillars_wood_mm = _create_multimesh_node("PillarsWoodMultiMesh")
	_pillars_brass_mm = _create_multimesh_node("PillarsBrassMultiMesh")
	_galleries_wood_mm = _create_multimesh_node("GalleriesWoodMultiMesh")
	_galleries_brass_mm = _create_multimesh_node("GalleriesBrassMultiMesh")
	_monolith_bays_mm = _create_multimesh_node("MonolithBaysMultiMesh")
	_monolith_books_mm = _create_multimesh_node("MonolithBooksMultiMesh")

	_rising_root.add_child(_pillars_wood_mm)
	_rising_root.add_child(_pillars_brass_mm)
	_rising_root.add_child(_galleries_wood_mm)
	_rising_root.add_child(_galleries_brass_mm)
	_rising_root.add_child(_monolith_bays_mm)
	_rising_root.add_child(_monolith_books_mm)

	_apply_materials()


func _create_multimesh_node(node_name: String) -> MultiMeshInstance3D:
	var inst: MultiMeshInstance3D = MultiMeshInstance3D.new()
	inst.name = node_name
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.extra_cull_margin = EXTRA_CULL_MARGIN
	inst.visible = false
	return inst


func _get_factory() -> ProceduralMaterialFactory:
	if _material_factory != null:
		return _material_factory
	if _fallback_material_factory == null:
		_fallback_material_factory = ProceduralMaterialFactory.new()
	return _fallback_material_factory


func _apply_materials() -> void:
	var factory: ProceduralMaterialFactory = _get_factory()
	var wood_mat: StandardMaterial3D = factory.get_wood_material("shelf_wood", MATERIAL_TEX_SIZE)
	var brass_mat: StandardMaterial3D = factory.get_lamp_metal_material(MATERIAL_TEX_SIZE)
	var books_mat: ShaderMaterial = _get_monolith_books_material()

	_brass_rings_mesh.material_override = brass_mat
	_pillars_wood_mm.material_override = wood_mat
	_pillars_brass_mm.material_override = brass_mat
	_galleries_wood_mm.material_override = wood_mat
	_galleries_brass_mm.material_override = brass_mat
	_monolith_bays_mm.material_override = wood_mat
	_monolith_books_mm.material_override = books_mat


static func _get_monolith_books_material() -> ShaderMaterial:
	if _monolith_books_material == null:
		var shader: Shader = Shader.new()
		shader.code = MONOLITH_BOOKS_SHADER_CODE
		var mat: ShaderMaterial = ShaderMaterial.new()
		mat.shader = shader
		_monolith_books_material = mat
	return _monolith_books_material


static func _clear_multimesh(inst: MultiMeshInstance3D) -> void:
	if inst == null:
		return
	inst.multimesh = null
	inst.visible = false


static func _populate_white_multimesh(
	inst: MultiMeshInstance3D,
	mesh: ArrayMesh,
	transforms: Array
) -> void:
	if inst == null or mesh == null or transforms.is_empty():
		_clear_multimesh(inst)
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	# OpenGL 3.3: use_colors = true com Color.WHITE preserva o AO em vertex color da malha.
	mm.use_colors = true
	mm.use_custom_data = false
	mm.mesh = mesh
	mm.instance_count = transforms.size()
	for i: int in range(transforms.size()):
		mm.set_instance_transform(i, transforms[i] as Transform3D)
		mm.set_instance_color(i, Color.WHITE)
	inst.multimesh = mm
	inst.visible = true


func _populate_monolith_books_multimesh(books: Array) -> void:
	if _monolith_books_mm == null or books.is_empty():
		_clear_multimesh(_monolith_books_mm)
		return
	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = true
	mm.use_custom_data = true
	mm.mesh = ShelfBlock.get_shelf_book_lod_mesh()
	mm.instance_count = books.size()
	for i: int in range(books.size()):
		var entry: Dictionary = books[i] as Dictionary
		var xf: Transform3D = entry.get("transform", Transform3D.IDENTITY) as Transform3D
		var col: Color = entry.get("color", Color(0.24, 0.16, 0.12, 1.0)) as Color
		mm.set_instance_transform(i, xf)
		mm.set_instance_color(i, col)
		mm.set_instance_custom_data(i, col)
	_monolith_books_mm.multimesh = mm
	_monolith_books_mm.visible = true


static func _get_pillar_meshes(height: float) -> Dictionary:
	var key: String = "%.2f" % height
	if not _pillar_mesh_cache.has(key):
		_pillar_mesh_cache[key] = ProceduralMeshBakery.build_taygeta_pillar_mesh(0.24, height)
	return _pillar_mesh_cache[key] as Dictionary


static func _get_gallery_meshes(radius: float, arc_rad: float) -> Dictionary:
	var key: String = "%.2f:%.4f" % [radius, arc_rad]
	if not _gallery_mesh_cache.has(key):
		_gallery_mesh_cache[key] = ProceduralMeshBakery.build_taygeta_gallery_arc_mesh(
			radius,
			arc_rad,
			1.15,
			0.92
		)
	return _gallery_mesh_cache[key] as Dictionary


static func _get_monolith_bay_mesh() -> ArrayMesh:
	if _monolith_bay_mesh == null:
		_monolith_bay_mesh = ProceduralMeshBakery.build_taygeta_monolith_bay_mesh(
			TaygetaArchitecture.MONOLITH_BAY_WIDTH,
			TaygetaArchitecture.MONOLITH_BAY_HEIGHT,
			TaygetaArchitecture.MONOLITH_BAY_DEPTH,
			TaygetaArchitecture.MONOLITH_SHELF_LEVELS
		)
	return _monolith_bay_mesh


static func _get_combined_rings_mesh(radii: PackedFloat32Array) -> ArrayMesh:
	var key_parts: PackedStringArray = PackedStringArray()
	for r: float in radii:
		key_parts.append("%.2f" % r)
	var key: String = "|".join(key_parts)
	if _rings_mesh_cache.has(key):
		return _rings_mesh_cache[key] as ArrayMesh

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	for r: float in radii:
		var single_ring: ArrayMesh = ProceduralMeshBakery.build_concentric_brass_ring_mesh(r, 0.055, 48)
		st.append_from(single_ring, 0, Transform3D.IDENTITY)
	st.index()
	var combined: ArrayMesh = st.commit()
	combined.surface_set_name(0, "concentric_brass_rings")
	_rings_mesh_cache[key] = combined
	return combined
