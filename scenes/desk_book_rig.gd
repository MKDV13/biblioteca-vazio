class_name DeskBookRig
extends Node3D

const BOOK_WIDTH: float = 0.28
const BOOK_LENGTH: float = 0.37
const COVER_THICKNESS: float = 0.013
const COVER_OVERHANG: float = 0.007
const BASE_PAGES_THICKNESS: float = 0.034
const MIN_PAGES_THICKNESS: float = 0.018
const MAX_PAGES_THICKNESS: float = 0.064
const SPINE_THICKNESS: float = 0.016
const PAGE_GUTTER_HALF_GAP: float = 0.0012
const CENTER_GUTTER_HALF_WIDTH: float = 0.0075
const PAGE_ARCH_HEIGHT: float = 0.010
const NOTE_CURVE_CLEARANCE_Y: float = 0.0022
const MIN_SIDE_THICKNESS_RATIO: float = 0.18
const MIN_BOOK_PAGE_WIDTH: float = 0.10
const MIN_BOOK_PAGE_DEPTH: float = 0.14
const MESH_CACHE_LIMIT: int = 64

const LOOSE_SHEET_WIDTH: float = 0.168
const LOOSE_SHEET_HEIGHT: float = 0.228
const LOOSE_SHEET_THICKNESS: float = 0.0008
const LOOSE_SHEET_STACK_GAP: float = 0.0012
const LOOSE_SHEET_LABEL_OFFSET: float = 0.0007
const LOOSE_SHEET_MARGIN_X: float = 0.016
const LOOSE_SHEET_MARGIN_Z: float = 0.018
const LOOSE_SHEET_FONT_SIZE: int = 24
const LOOSE_SHEET_BASE_PIXEL_SIZE: float = 0.00034
const LOOSE_SHEET_MIN_PIXEL_SIZE: float = 0.00016
const LOOSE_SHEET_INK_COLOR: Color = Color(0.14, 0.10, 0.06, 0.90)
const LOOSE_SHEET_FLIP_DURATION_SEC: float = 0.28
const LOOSE_SHEET_SWAP_DURATION_SEC: float = 0.32
const LOOSE_SHEET_FLIP_LIFT_Y: float = 0.036
const LOOSE_SHEET_FLIP_TILT_DEG: float = 8.0
const LOOSE_SHEET_SWAP_LIFT_Y: float = 0.030
const LOOSE_SHEET_SWAP_SLIDE_X: float = 0.185

const PICKUP_DURATION_SEC: float = 0.22
const DEPOSIT_DURATION_SEC: float = 0.22
const SETTLE_DURATION_SEC: float = 0.08
const OPEN_COVER_DURATION_SEC: float = 0.26
const CLOSE_COVER_DURATION_SEC: float = 0.18
const PAGE_TURN_DURATION_SEC: float = 0.18
const MOUNT_TRANSITION_DURATION_SEC: float = 0.24
const MATERIAL_TEX_SIZE: int = 256
const PAGE_LAMP_BOUNCE_COLOR: Color = Color(1.0, 0.93, 0.80, 1.0)
const MAX_PAGE_LAMP_BOUNCE: float = 0.85

# Folha frontal estende-se em -X: rotação negativa em Z faz o arco passar por cima (+Y).
const COVER_OPEN_RAD: float = 0.0
const COVER_CLOSED_RAD: float = deg_to_rad(-166.0)
const PAGE_RIGHT_RAD: float = deg_to_rad(6.0)
const PAGE_LEFT_RAD: float = deg_to_rad(168.0)

# Base ortonormal (det = +1) que deita o livro fechado horizontalmente sobre o tampo:
# local +X (espessura) -> +Y (cima), local +Y (altura) -> -Z (frente), local +Z (lombada) -> -X (dobradiça).
const DESK_CLOSED_LOCAL_BASIS: Basis = Basis(
	Vector3(0.0, 1.0, 0.0),
	Vector3(0.0, 0.0, -1.0),
	Vector3(-1.0, 0.0, 0.0)
)

var _book_root: Node3D = null
var _back_cover_mesh: MeshInstance3D = null
var _front_cover_pivot: Node3D = null
var _front_cover_mesh: MeshInstance3D = null
var _page_flip_pivot: Node3D = null
var _turning_leaf_mesh: MeshInstance3D = null
var _left_pages_mesh: MeshInstance3D = null
var _right_pages_mesh: MeshInstance3D = null
var _center_gutter_mesh: MeshInstance3D = null
var _bookmark_ribbon: MeshInstance3D = null
var _contact_shadow: MeshInstance3D = null
var _loose_sheet_root: Node3D = null
var _loose_under_holder: Node3D = null
var _loose_under_sheets: Array[Node3D] = []
var _loose_under_rest_xforms: Array[Transform3D] = []
var _loose_under_top_label: Label3D = null
var _loose_active_pivot: Node3D = null
var _loose_active_mesh: MeshInstance3D = null
var _loose_front_label: Label3D = null
var _loose_back_label: Label3D = null

static var _fallback_material_factory: ProceduralMaterialFactory = null
static var _postit_note_mesh: BoxMesh = null
static var _loose_sheet_font: SystemFont = null
static var _loose_sheet_box_mesh: BoxMesh = null
static var _open_block_mesh_cache: Dictionary = {}
static var _back_cover_mesh_cache: Dictionary = {}
static var _front_cover_mesh_cache: Dictionary = {}
static var _turning_leaf_mesh_cache: Dictionary = {}
static var _center_gutter_mesh_cache: Dictionary = {}

var _material_factory: ProceduralMaterialFactory = null
var _book_key: String = "default"
var _cover_dominant_color_hex: String = ""
var _cover_meshes: Array[MeshInstance3D] = []
var _source_book_size: Vector3 = Vector3(
	ShelfBlock.CLOSED_BOOK_MESH_BASE_SIZE.x,
	BOOK_LENGTH,
	BOOK_WIDTH
)
var _book_page_width: float = BOOK_WIDTH
var _book_page_depth: float = BOOK_LENGTH
var _book_rib_count: int = 4
var _has_source_dimensions: bool = false
var _transit_scale: Vector3 = Vector3.ONE
var _transit_start_scale: Vector3 = Vector3.ONE
var _transit_end_scale: Vector3 = Vector3.ONE
var _cover_material: StandardMaterial3D = null
var _open_page_material: StandardMaterial3D = null
var _page_edges_material: StandardMaterial3D = null
var _center_gutter_material: StandardMaterial3D = null
var _left_live_page_material: StandardMaterial3D = null
var _right_live_page_material: StandardMaterial3D = null
var _page_lamp_bounce: float = 0.0
var _turning_leaf_material: ShaderMaterial = null
var _ribbon_material: StandardMaterial3D = null
var _shadow_material: ShaderMaterial = null

var _transit_mesh: MeshInstance3D = null
var _transit_start_xform: Transform3D = Transform3D.IDENTITY
var _transit_end_xform: Transform3D = Transform3D.IDENTITY
var _transit_target_node: Node3D = null
var _transit_arc_height: float = 0.14
var _transit_spin_rad: float = 0.0

var _current_pages_thickness: float = BASE_PAGES_THICKNESS
var _has_reading_progress: bool = false
var _reading_progress: float = 0.5
var _left_pages_thickness: float = BASE_PAGES_THICKNESS * 0.5
var _right_pages_thickness: float = BASE_PAGES_THICKNESS * 0.5
var _last_mesh_signature: String = ""
var _last_transit_signature: String = ""
var _mesh_rebuild_count: int = 0

var _transit_tween: Tween = null
var _cover_tween: Tween = null
var _settle_tween: Tween = null
var _page_tween: Tween = null
var _mount_tween: Tween = null
var _mount_start_xform: Transform3D = Transform3D.IDENTITY
var _mount_end_xform: Transform3D = Transform3D.IDENTITY
var _rest_mount_transform: Transform3D = Transform3D.IDENTITY
var _has_rest_mount_transform: bool = false

var _postit_projection: Dictionary = {}
var _postit_roots: Array[Node3D] = []
var _postit_tab_pick_entries: Array[Dictionary] = []
var _dissonance_footnote_override: String = ""
var _is_book_visible: bool = false
var _is_loose_sheet_mode: bool = false
var _loose_sheet_pages: Array[String] = []
var _loose_sheet_current_page: int = 0
var _loose_sheet_count: int = 1
var _loose_sheet_tween: Tween = null
var _loose_sheet_last_transition: String = ""


func _ready() -> void:
	if not _has_rest_mount_transform:
		_rest_mount_transform = transform
		_has_rest_mount_transform = true
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	if _book_root == null:
		_build_rig()
	set_page_count(3)
	set_book_visible(false)


func _can_run_tween() -> bool:
	return is_inside_tree() and get_tree() != null


static func _get_fallback_material_factory() -> ProceduralMaterialFactory:
	if _fallback_material_factory == null:
		_fallback_material_factory = ProceduralMaterialFactory.new()
	return _fallback_material_factory


static func _quantize_half_mm(value: float) -> int:
	return roundi(value * 2000.0)


static func _put_cached_mesh(cache: Dictionary, key: String, mesh: ArrayMesh) -> void:
	if cache.size() >= MESH_CACHE_LIMIT and not cache.has(key):
		cache.clear()
	cache[key] = mesh


static func _get_cached_open_block_mesh(
	page_width: float,
	page_depth: float,
	block_thickness: float,
	is_right_side: bool
) -> ArrayMesh:
	var key: String = "%d|%d|%d|%d" % [
		_quantize_half_mm(page_width),
		_quantize_half_mm(page_depth),
		_quantize_half_mm(block_thickness),
		1 if is_right_side else 0,
	]
	if _open_block_mesh_cache.has(key):
		return _open_block_mesh_cache[key] as ArrayMesh
	var mesh: ArrayMesh = ProceduralMeshBakery.build_open_book_block_mesh(
		page_width,
		page_depth,
		block_thickness,
		is_right_side,
		PAGE_ARCH_HEIGHT,
		8
	)
	_put_cached_mesh(_open_block_mesh_cache, key, mesh)
	return mesh


static func _get_cached_back_cover_mesh(
	page_width: float,
	page_depth: float
) -> ArrayMesh:
	var key: String = "%d|%d|%d|%d|%d" % [
		_quantize_half_mm(page_width),
		_quantize_half_mm(page_depth),
		_quantize_half_mm(COVER_THICKNESS),
		_quantize_half_mm(SPINE_THICKNESS),
		_quantize_half_mm(COVER_OVERHANG),
	]
	if _back_cover_mesh_cache.has(key):
		return _back_cover_mesh_cache[key] as ArrayMesh
	var mesh: ArrayMesh = ProceduralMeshBakery.build_open_book_back_and_spine_mesh(
		page_width,
		page_depth,
		COVER_THICKNESS,
		SPINE_THICKNESS,
		COVER_OVERHANG
	)
	_put_cached_mesh(_back_cover_mesh_cache, key, mesh)
	return mesh


static func _get_cached_front_cover_mesh(
	page_width: float,
	page_depth: float
) -> ArrayMesh:
	var key: String = "%d|%d|%d|%d" % [
		_quantize_half_mm(page_width),
		_quantize_half_mm(page_depth),
		_quantize_half_mm(COVER_THICKNESS),
		_quantize_half_mm(COVER_OVERHANG),
	]
	if _front_cover_mesh_cache.has(key):
		return _front_cover_mesh_cache[key] as ArrayMesh
	var mesh: ArrayMesh = ProceduralMeshBakery.build_open_book_front_cover_mesh(
		page_width,
		page_depth,
		COVER_THICKNESS,
		COVER_OVERHANG
	)
	_put_cached_mesh(_front_cover_mesh_cache, key, mesh)
	return mesh


static func _get_cached_turning_leaf_mesh(
	page_width: float,
	page_depth: float
) -> ArrayMesh:
	var key: String = "%d|%d" % [
		_quantize_half_mm(page_width),
		_quantize_half_mm(page_depth),
	]
	if _turning_leaf_mesh_cache.has(key):
		return _turning_leaf_mesh_cache[key] as ArrayMesh
	var mesh: ArrayMesh = ProceduralMeshBakery.build_turning_leaf_mesh(
		page_width,
		page_depth,
		8
	)
	_put_cached_mesh(_turning_leaf_mesh_cache, key, mesh)
	return mesh


static func _emit_gutter_quad(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	v3: Vector3,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color,
	expected_normal: Vector3,
	smooth_group: int = -1
) -> void:
	# Godot 4 usa winding horário (CW) para front-face: normal = (v2 - v0).cross(v1 - v0)
	var tri_n: Vector3 = (v2 - v0).cross(v1 - v0)
	st.set_smooth_group(smooth_group)
	if tri_n.dot(expected_normal) >= 0.0:
		st.set_color(c0)
		st.add_vertex(v0)
		st.set_color(c1)
		st.add_vertex(v1)
		st.set_color(c2)
		st.add_vertex(v2)

		st.set_color(c0)
		st.add_vertex(v0)
		st.set_color(c2)
		st.add_vertex(v2)
		st.set_color(c3)
		st.add_vertex(v3)
	else:
		st.set_color(c0)
		st.add_vertex(v0)
		st.set_color(c3)
		st.add_vertex(v3)
		st.set_color(c2)
		st.add_vertex(v2)

		st.set_color(c0)
		st.add_vertex(v0)
		st.set_color(c2)
		st.add_vertex(v2)
		st.set_color(c1)
		st.add_vertex(v1)


static func _get_cached_center_gutter_mesh(
	page_depth: float,
	left_h: float,
	right_h: float
) -> ArrayMesh:
	var key: String = "%d|%d|%d" % [
		_quantize_half_mm(page_depth),
		_quantize_half_mm(left_h),
		_quantize_half_mm(right_h),
	]
	if _center_gutter_mesh_cache.has(key):
		return _center_gutter_mesh_cache[key] as ArrayMesh

	var hz: float = maxf(page_depth, 0.05) * 0.5
	var min_h: float = minf(left_h, right_h)
	var y_center: float = maxf(min_h - 0.0022, 0.0012)
	var xs: Array[float] = [
		-CENTER_GUTTER_HALF_WIDTH,
		-0.0035,
		0.0,
		0.0035,
		CENTER_GUTTER_HALF_WIDTH,
	]
	var ys: Array[float] = [
		left_h + 0.0004,
		lerpf(y_center, left_h, 0.55),
		y_center,
		lerpf(y_center, right_h, 0.55),
		right_h + 0.0004,
	]
	var aos: Array[float] = [0.60, 0.46, 0.30, 0.46, 0.60]

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 4 quads superiores (8 tris) + 4 tampas frontais em +Z (8 tris) + 4 tampas traseiras em -Z (8 tris) = 24 tris
	for i: int in range(4):
		var x0: float = xs[i]
		var x1: float = xs[i + 1]
		var y0: float = ys[i]
		var y1: float = ys[i + 1]
		var c0: Color = Color(aos[i], aos[i], aos[i], 1.0)
		var c1: Color = Color(aos[i + 1], aos[i + 1], aos[i + 1], 1.0)
		var c0_bot: Color = Color(aos[i] * 0.72, aos[i] * 0.72, aos[i] * 0.72, 1.0)
		var c1_bot: Color = Color(aos[i + 1] * 0.72, aos[i + 1] * 0.72, aos[i + 1] * 0.72, 1.0)

		_emit_gutter_quad(
			st,
			Vector3(x0, y0, -hz),
			Vector3(x1, y1, -hz),
			Vector3(x1, y1, hz),
			Vector3(x0, y0, hz),
			c0, c1, c1, c0,
			Vector3.UP,
			1
		)
		_emit_gutter_quad(
			st,
			Vector3(x0, 0.0, hz),
			Vector3(x0, y0, hz),
			Vector3(x1, y1, hz),
			Vector3(x1, 0.0, hz),
			c0_bot, c0, c1, c1_bot,
			Vector3(0.0, 0.0, 1.0),
			-1
		)
		_emit_gutter_quad(
			st,
			Vector3(x1, 0.0, -hz),
			Vector3(x1, y1, -hz),
			Vector3(x0, y0, -hz),
			Vector3(x0, 0.0, -hz),
			c1_bot, c1, c0, c0_bot,
			Vector3(0.0, 0.0, -1.0),
			-1
		)

	st.generate_normals()
	st.index()
	var mesh: ArrayMesh = st.commit()
	mesh.surface_set_name(0, "center_gutter")
	_put_cached_mesh(_center_gutter_mesh_cache, key, mesh)
	return mesh


func set_material_factory(factory: ProceduralMaterialFactory = null) -> void:
	_material_factory = factory if factory != null else _get_fallback_material_factory()
	if _book_root != null:
		_refresh_cover_material()


func set_book_key(book_key: String, dominant_color_hex: String = "") -> void:
	var clean_hex: String = dominant_color_hex.strip_edges()
	if _book_key == book_key:
		if _cover_dominant_color_hex != clean_hex:
			_cover_dominant_color_hex = clean_hex
			if _book_root != null:
				_refresh_cover_material()
		return
	clear_live_pages()
	_has_reading_progress = false
	_reading_progress = 0.5
	_has_source_dimensions = false
	_source_book_size = Vector3(
		ShelfBlock.CLOSED_BOOK_MESH_BASE_SIZE.x,
		BOOK_LENGTH,
		BOOK_WIDTH
	)
	_book_page_width = BOOK_WIDTH
	_book_page_depth = BOOK_LENGTH
	_book_rib_count = 4
	_book_key = book_key
	_cover_dominant_color_hex = clean_hex
	if _book_root != null:
		_refresh_cover_material()


func set_book_cover_color(dominant_color_hex: String) -> void:
	var clean_hex: String = dominant_color_hex.strip_edges()
	if _cover_dominant_color_hex == clean_hex:
		return
	_cover_dominant_color_hex = clean_hex
	if _book_root != null:
		_refresh_cover_material()


func get_cover_material() -> StandardMaterial3D:
	return _cover_material


func get_cover_dominant_color() -> String:
	return _cover_dominant_color_hex


func set_live_page_images(left_image: Image, right_image: Image) -> void:
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	var left_mat: StandardMaterial3D = null
	if left_image != null and not left_image.is_empty():
		left_mat = _material_factory.create_live_page_material(
			left_image,
			MATERIAL_TEX_SIZE,
			ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
		)
	var right_mat: StandardMaterial3D = null
	if right_image != null and not right_image.is_empty():
		right_mat = _material_factory.create_live_page_material(
			right_image,
			MATERIAL_TEX_SIZE,
			ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
		)
	set_live_page_materials(left_mat, right_mat)


func set_page_lamp_bounce(intensity: float) -> void:
	var safe_intensity: float = 0.0 if (is_nan(intensity) or is_inf(intensity)) else intensity
	_page_lamp_bounce = clampf(safe_intensity, 0.0, MAX_PAGE_LAMP_BOUNCE)
	_apply_page_lamp_bounce_to_active_materials()


func get_page_lamp_bounce() -> float:
	return _page_lamp_bounce


func _configure_reading_page_material(mat: StandardMaterial3D) -> void:
	if mat == null:
		return
	mat.normal_enabled = true
	mat.normal_scale = minf(mat.normal_scale, ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE)
	mat.roughness = maxf(mat.roughness, ProceduralMaterialFactory.LIVE_PAGE_ROUGHNESS)
	mat.metallic = 0.0
	mat.metallic_specular = ProceduralMaterialFactory.LIVE_PAGE_METALLIC_SPECULAR
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if mat.emission_texture != mat.albedo_texture:
		mat.emission_texture = mat.albedo_texture
	mat.emission = PAGE_LAMP_BOUNCE_COLOR


func get_left_live_page_material() -> StandardMaterial3D:
	return _left_live_page_material


func get_right_live_page_material() -> StandardMaterial3D:
	return _right_live_page_material


func _apply_page_lamp_bounce_to_material(mat: StandardMaterial3D) -> void:
	if mat == null:
		return
	mat.emission_enabled = true
	mat.emission_operator = BaseMaterial3D.EMISSION_OP_MULTIPLY
	if mat.emission_texture != mat.albedo_texture:
		mat.emission_texture = mat.albedo_texture
	mat.emission = PAGE_LAMP_BOUNCE_COLOR
	mat.emission_energy_multiplier = _page_lamp_bounce if _page_lamp_bounce > 0.001 else 0.0


func _apply_page_lamp_bounce_to_active_materials() -> void:
	_apply_page_lamp_bounce_to_material(_open_page_material)
	_apply_page_lamp_bounce_to_material(_left_live_page_material)
	_apply_page_lamp_bounce_to_material(_right_live_page_material)
	if _center_gutter_material != null:
		_center_gutter_material.emission_enabled = true
		_center_gutter_material.emission = Color(0.30, 0.25, 0.19, 1.0)
		_center_gutter_material.emission_energy_multiplier = (_page_lamp_bounce * 0.40) if _page_lamp_bounce > 0.001 else 0.0


func set_live_page_materials(
	left_mat: StandardMaterial3D,
	right_mat: StandardMaterial3D
) -> void:
	_left_live_page_material = left_mat
	_right_live_page_material = right_mat
	_apply_live_page_materials_to_meshes()


func clear_live_pages() -> void:
	_left_live_page_material = null
	_right_live_page_material = null
	_apply_live_page_materials_to_meshes()
	if _turning_leaf_material != null:
		_turning_leaf_material.set_shader_parameter("has_page_texture", false)


func set_dissonance_footnote_override(text: String) -> void:
	_dissonance_footnote_override = text.strip_edges()


func get_dissonance_footnote_override() -> String:
	return _dissonance_footnote_override


func clear_dissonance_footnote_override() -> void:
	_dissonance_footnote_override = ""


func _apply_live_page_materials_to_meshes() -> void:
	var active_right: StandardMaterial3D = (
		_right_live_page_material if _right_live_page_material != null else _open_page_material
	)
	var active_left: StandardMaterial3D = (
		_left_live_page_material if _left_live_page_material != null else _open_page_material
	)
	_configure_reading_page_material(active_right)
	_apply_page_lamp_bounce_to_material(active_right)
	_configure_reading_page_material(active_left)
	_apply_page_lamp_bounce_to_material(active_left)
	if _right_pages_mesh != null:
		_right_pages_mesh.set_surface_override_material(0, active_right)
	if _left_pages_mesh != null:
		_left_pages_mesh.set_surface_override_material(0, active_left)


func set_book_dimensions(book_size: Vector3, rib_count: int) -> void:
	var thick_x: float = absf(book_size.x)
	var depth_y: float = absf(book_size.y)
	var width_z: float = absf(book_size.z)
	if width_z < MIN_BOOK_PAGE_WIDTH and thick_x >= MIN_BOOK_PAGE_WIDTH and thick_x > width_z * 1.5:
		var tmp_dim: float = thick_x
		thick_x = width_z
		width_z = tmp_dim
	width_z = maxf(width_z, MIN_BOOK_PAGE_WIDTH)
	depth_y = maxf(depth_y, MIN_BOOK_PAGE_DEPTH)
	_source_book_size = Vector3(thick_x, depth_y, width_z)
	_book_page_width = width_z
	_book_page_depth = depth_y
	_book_rib_count = rib_count
	_has_source_dimensions = true
	_apply_thickness(_resolve_pages_thickness())


func _refresh_cover_material() -> void:
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	if not _cover_dominant_color_hex.is_empty() and Color.html_is_valid(_cover_dominant_color_hex):
		var dom_col: Color = Color.html(_cover_dominant_color_hex)
		var style: String = ShelfBlock._resolve_book_cover_style(_book_key)
		_cover_material = _material_factory.get_bound_cover_material(dom_col, style, MATERIAL_TEX_SIZE)
	else:
		_cover_material = _material_factory.get_book_cover_material(_book_key, MATERIAL_TEX_SIZE)
	for cover_mesh: MeshInstance3D in _cover_meshes:
		if is_instance_valid(cover_mesh):
			cover_mesh.set_surface_override_material(0, _cover_material)
			if cover_mesh.mesh != null and cover_mesh.mesh.get_surface_count() > 1:
				cover_mesh.set_surface_override_material(1, _page_edges_material)
	if _transit_mesh != null and is_instance_valid(_transit_mesh):
		_transit_mesh.set_surface_override_material(0, _cover_material)


func set_page_count(page_count: int) -> void:
	if _has_source_dimensions:
		_apply_thickness(_resolve_pages_thickness())
	else:
		var factor: float = ShelfBookGroup.compute_thickness_factor(page_count)
		_apply_thickness(clampf(BASE_PAGES_THICKNESS * factor, MIN_PAGES_THICKNESS, MAX_PAGES_THICKNESS))


func set_reading_progress(current_index: int, total_items: int) -> void:
	if total_items <= 1:
		_has_reading_progress = false
		_reading_progress = 0.5
	else:
		_has_reading_progress = true
		_reading_progress = clampf(float(current_index) / float(total_items - 1), 0.0, 1.0)
	_apply_thickness(_current_pages_thickness)


func get_reading_progress() -> float:
	return _reading_progress


func get_left_pages_thickness() -> float:
	return _left_pages_thickness


func get_right_pages_thickness() -> float:
	return _right_pages_thickness


func get_mesh_rebuild_count() -> int:
	return _mesh_rebuild_count


func get_bookmark_ribbon_local_position() -> Vector3:
	if _bookmark_ribbon != null:
		return _bookmark_ribbon.position
	return Vector3.ZERO


func get_book_page_width() -> float:
	return LOOSE_SHEET_WIDTH if _is_loose_sheet_mode else _book_page_width


func get_book_page_depth() -> float:
	return LOOSE_SHEET_HEIGHT if _is_loose_sheet_mode else _book_page_depth


func get_desk_shadow_box() -> Dictionary:
	if _is_loose_sheet_mode:
		var stack_h: float = maxf(
			float(_loose_sheet_count) * LOOSE_SHEET_THICKNESS
				+ float(maxi(_loose_sheet_count - 1, 0)) * LOOSE_SHEET_STACK_GAP,
			0.004
		)
		return {
			"half_x": LOOSE_SHEET_WIDTH * 0.5,
			"half_z": LOOSE_SHEET_HEIGHT * 0.5,
			"height": stack_h,
		}
	return {
		"half_x": 0.22,
		"half_z": 0.15,
		"height": 0.055,
	}


func has_center_gutter_mesh() -> bool:
	return _center_gutter_mesh != null and _center_gutter_mesh.mesh != null


func get_page_blocks_inner_gap_meters() -> float:
	if _left_pages_mesh != null and _right_pages_mesh != null:
		return _right_pages_mesh.position.x - _left_pages_mesh.position.x
	return PAGE_GUTTER_HALF_GAP * 2.0


func set_rest_mount_transform(rest_transform: Transform3D) -> void:
	_rest_mount_transform = Transform3D(rest_transform.basis.orthonormalized(), rest_transform.origin)
	_has_rest_mount_transform = true


func reset_reading_mount_transform() -> void:
	cancel_mount_tween()
	if _has_rest_mount_transform:
		transform = _rest_mount_transform


func set_reading_mount_transform(
	target_transform: Transform3D,
	animated: bool = true,
	on_finished: Callable = Callable()
) -> void:
	cancel_mount_tween()
	var clean_target: Transform3D = Transform3D(
		target_transform.basis.orthonormalized(),
		target_transform.origin
	)
	if not animated or not _can_run_tween() or DisplayServer.get_name() == "headless":
		transform = clean_target
		if on_finished.is_valid():
			on_finished.call()
		return

	_mount_start_xform = Transform3D(transform.basis.orthonormalized(), transform.origin)
	_mount_end_xform = clean_target
	var tween: Tween = create_tween()
	_mount_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(_step_mount_transform, 0.0, 1.0, MOUNT_TRANSITION_DURATION_SEC)
	tween.tween_callback(_on_mount_transform_done.bind(on_finished))


func get_reading_tilt_rad() -> float:
	var up_axis: Vector3 = transform.basis.y.normalized()
	return acos(clampf(up_axis.dot(Vector3.UP), -1.0, 1.0))


func set_cover_open_progress(t: float) -> void:
	if _front_cover_pivot == null:
		return
	var clamped_t: float = clampf(t, 0.0, 1.0)
	_front_cover_pivot.rotation = Vector3(
		0.0,
		0.0,
		lerpf(COVER_CLOSED_RAD, COVER_OPEN_RAD, clamped_t)
	)
	if _center_gutter_mesh != null:
		_center_gutter_mesh.visible = clamped_t >= 0.45 and _book_root != null and _book_root.visible


func get_front_cover_min_local_y() -> float:
	if _front_cover_mesh == null or _front_cover_mesh.mesh == null or _front_cover_pivot == null or _book_root == null:
		return 0.0
	var local_xf: Transform3D = _book_root.transform * _front_cover_pivot.transform * _front_cover_mesh.transform
	var min_y: float = INF
	for surf_idx: int in range(_front_cover_mesh.mesh.get_surface_count()):
		var arrays: Array = _front_cover_mesh.mesh.surface_get_arrays(surf_idx)
		if arrays.size() <= Mesh.ARRAY_VERTEX:
			continue
		var verts_var: Variant = arrays[Mesh.ARRAY_VERTEX]
		if not (verts_var is PackedVector3Array):
			continue
		for v: Vector3 in (verts_var as PackedVector3Array):
			var tv: Vector3 = local_xf * v
			if tv.y < min_y:
				min_y = tv.y
	return min_y if min_y < INF else 0.0


func set_book_visible(is_visible: bool) -> void:
	_is_book_visible = is_visible
	if _book_root != null:
		_book_root.visible = is_visible and not _is_loose_sheet_mode
	if _loose_sheet_root != null:
		_loose_sheet_root.visible = is_visible and _is_loose_sheet_mode
	if _contact_shadow != null:
		_contact_shadow.visible = is_visible
		if is_visible:
			_reset_contact_shadow(not _is_loose_sheet_mode)
	if not is_visible:
		clear_postits()
		if _page_flip_pivot != null:
			_page_flip_pivot.visible = false
		if _turning_leaf_material != null:
			_turning_leaf_material.set_shader_parameter("turn_progress", 0.0)


func set_presentation_mode(is_loose_sheet: bool) -> void:
	_cancel_loose_sheet_tween()
	_is_loose_sheet_mode = is_loose_sheet
	if _book_root != null:
		_book_root.visible = _is_book_visible and not _is_loose_sheet_mode
	if _loose_sheet_root != null:
		_loose_sheet_root.visible = _is_book_visible and _is_loose_sheet_mode
	if _contact_shadow != null:
		_contact_shadow.visible = _is_book_visible
		_reset_contact_shadow(_is_book_visible and not _is_loose_sheet_mode)


func is_loose_sheet_mode() -> bool:
	return _is_loose_sheet_mode


func get_loose_sheet_count() -> int:
	return _loose_sheet_count


func get_loose_sheet_current_page() -> int:
	return _loose_sheet_current_page


func get_loose_sheet_last_transition() -> String:
	return _loose_sheet_last_transition


func get_loose_sheet_front_label() -> Label3D:
	return _loose_front_label


func get_loose_sheet_back_label() -> Label3D:
	return _loose_back_label


func get_loose_sheet_under_top_label() -> Label3D:
	return _loose_under_top_label


func get_loose_sheet_active_face_label() -> Label3D:
	if (_loose_sheet_current_page % 2) == 1:
		return _loose_back_label
	return _loose_front_label


static func _get_loose_sheet_font() -> SystemFont:
	if _loose_sheet_font == null:
		_loose_sheet_font = SystemFont.new()
		_loose_sheet_font.font_names = PackedStringArray([
			"Georgia",
			"Cambria",
			"Times New Roman",
			"DejaVu Serif",
			"Liberation Serif",
			"Noto Serif",
			"Segoe UI",
			"Serif",
		])
	return _loose_sheet_font


static func _get_loose_sheet_box_mesh() -> BoxMesh:
	if _loose_sheet_box_mesh == null:
		_loose_sheet_box_mesh = BoxMesh.new()
		_loose_sheet_box_mesh.size = Vector3(LOOSE_SHEET_WIDTH, LOOSE_SHEET_THICKNESS, LOOSE_SHEET_HEIGHT)
	return _loose_sheet_box_mesh


func _create_loose_sheet_label(label_name: String, is_back_face: bool) -> Label3D:
	var lbl: Label3D = Label3D.new()
	lbl.name = label_name
	lbl.shaded = true
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.double_sided = false
	lbl.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	lbl.modulate = LOOSE_SHEET_INK_COLOR
	lbl.outline_size = 0
	lbl.font = _get_loose_sheet_font()
	lbl.font_size = LOOSE_SHEET_FONT_SIZE
	lbl.line_spacing = 4.0
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	var usable_w: float = LOOSE_SHEET_WIDTH - 2.0 * LOOSE_SHEET_MARGIN_X
	var usable_h: float = LOOSE_SHEET_HEIGHT - 2.0 * LOOSE_SHEET_MARGIN_Z
	var y_off: float = LOOSE_SHEET_THICKNESS * 0.5 + LOOSE_SHEET_LABEL_OFFSET
	if not is_back_face:
		lbl.position = Vector3(-usable_w * 0.5, y_off, -usable_h * 0.5)
		lbl.rotation = Vector3(-PI * 0.5, 0.0, 0.0)
	else:
		lbl.position = Vector3(usable_w * 0.5, -y_off, -usable_h * 0.5)
		lbl.basis = Basis(
			Vector3(-1.0, 0.0, 0.0),
			Vector3(0.0, 0.0, -1.0),
			Vector3(0.0, -1.0, 0.0)
		)
	return lbl


func _fit_loose_sheet_label(lbl: Label3D, raw_text: String) -> void:
	if lbl == null:
		return
	lbl.text = raw_text
	var usable_w: float = LOOSE_SHEET_WIDTH - 2.0 * LOOSE_SHEET_MARGIN_X
	var usable_h: float = LOOSE_SHEET_HEIGHT - 2.0 * LOOSE_SHEET_MARGIN_Z
	var max_word_len: int = 0
	for raw_line: String in raw_text.split("\n"):
		for word: String in raw_line.split(" ", false):
			if word.length() > max_word_len:
				max_word_len = word.length()

	var px_size: float = LOOSE_SHEET_BASE_PIXEL_SIZE
	while true:
		var width_px: float = usable_w / px_size
		var chars_per_line: float = maxf(floorf(width_px / (float(LOOSE_SHEET_FONT_SIZE) * 0.62)) - 2.0, 8.0)
		var est_lines: int = 0
		for raw_line: String in raw_text.split("\n"):
			if raw_line.is_empty():
				est_lines += 1
				continue
			var line_len: int = 0
			var line_rows: int = 1
			for word: String in raw_line.split(" ", false):
				var wlen: int = word.length()
				if line_len == 0:
					line_len = wlen
				elif float(line_len + 1 + wlen) <= chars_per_line:
					line_len += 1 + wlen
				else:
					line_rows += 1
					line_len = wlen
			est_lines += line_rows
		est_lines = maxi(est_lines, 1)
		var est_height: float = float(est_lines) * (float(LOOSE_SHEET_FONT_SIZE) * 1.32 + lbl.line_spacing) * px_size
		var longest_word_overflow: bool = float(max_word_len) * float(LOOSE_SHEET_FONT_SIZE) * 0.65 > width_px
		if px_size <= LOOSE_SHEET_MIN_PIXEL_SIZE or (est_height <= usable_h and not longest_word_overflow):
			break
		px_size = maxf(px_size * 0.90, LOOSE_SHEET_MIN_PIXEL_SIZE)

	lbl.pixel_size = px_size
	lbl.width = usable_w / px_size


func _get_loose_sheet_page_text(page_index: int) -> String:
	if page_index < 0 or page_index >= _loose_sheet_pages.size():
		return ""
	return _loose_sheet_pages[page_index]


func _get_loose_sheet_base_y() -> float:
	var under_count: int = maxi(_loose_sheet_count - 1, 0)
	return LOOSE_SHEET_THICKNESS * 0.5 + float(under_count) * (LOOSE_SHEET_THICKNESS + LOOSE_SHEET_STACK_GAP) + 0.0012


func _free_loose_under_sheets() -> void:
	_loose_under_top_label = null
	_loose_under_rest_xforms.clear()
	for node: Node3D in _loose_under_sheets:
		if is_instance_valid(node):
			var p: Node = node.get_parent()
			if p != null:
				p.remove_child(node)
			node.free()
	_loose_under_sheets.clear()


func _rebuild_loose_under_sheets() -> void:
	_free_loose_under_sheets()
	if _loose_under_holder == null:
		return
	var under_count: int = maxi(_loose_sheet_count - 1, 0)
	for i: int in range(under_count):
		var sheet_root: Node3D = Node3D.new()
		sheet_root.name = "UnderSheet_%02d" % i
		var mesh_node: MeshInstance3D = MeshInstance3D.new()
		mesh_node.name = "UnderSheetMesh_%02d" % i
		mesh_node.mesh = _get_loose_sheet_box_mesh()
		mesh_node.material_override = _open_page_material
		mesh_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		sheet_root.add_child(mesh_node)
		var sign_val: float = -1.0 if (i % 2) == 0 else 1.0
		var yaw_deg: float = sign_val * (1.35 + float(i % 3) * 0.25)
		var off_x: float = sign_val * (0.0013 + float(i % 2) * 0.0005)
		var off_z: float = (-sign_val) * (0.0012 + float((i + 1) % 2) * 0.0005)
		var pos_y: float = LOOSE_SHEET_THICKNESS * 0.5 + float(i) * (LOOSE_SHEET_THICKNESS + LOOSE_SHEET_STACK_GAP) + 0.0012
		sheet_root.position = Vector3(off_x, pos_y, off_z)
		sheet_root.rotation = Vector3(0.0, deg_to_rad(yaw_deg), 0.0)
		_loose_under_holder.add_child(sheet_root)
		_loose_under_sheets.append(sheet_root)
		_loose_under_rest_xforms.append(sheet_root.transform)
		if i == under_count - 1:
			_loose_under_top_label = _create_loose_sheet_label("UnderTopFaceLabel", false)
			_loose_under_top_label.visible = false
			sheet_root.add_child(_loose_under_top_label)


func _restore_loose_under_sheet_transforms() -> void:
	for i: int in range(mini(_loose_under_sheets.size(), _loose_under_rest_xforms.size())):
		var node: Node3D = _loose_under_sheets[i]
		if is_instance_valid(node):
			node.transform = _loose_under_rest_xforms[i]


func _apply_loose_sheet_resting_state() -> void:
	if _loose_sheet_root == null or _loose_active_pivot == null:
		return
	_loose_sheet_root.position = Vector3.ZERO
	_restore_loose_under_sheet_transforms()
	var total_pages: int = _loose_sheet_pages.size()
	_loose_sheet_current_page = clampi(_loose_sheet_current_page, 0, maxi(total_pages - 1, 0))
	var sheet_idx: int = _loose_sheet_current_page / 2
	var is_back: bool = (_loose_sheet_current_page % 2) == 1
	_loose_active_pivot.position = Vector3(0.0, _get_loose_sheet_base_y(), 0.0)
	_loose_active_pivot.rotation = Vector3(0.0, 0.0, PI if is_back else 0.0)
	_fit_loose_sheet_label(_loose_front_label, _get_loose_sheet_page_text(sheet_idx * 2))
	_fit_loose_sheet_label(_loose_back_label, _get_loose_sheet_page_text(sheet_idx * 2 + 1))
	if _loose_under_top_label != null:
		_loose_under_top_label.visible = false
	if _loose_active_mesh != null:
		_loose_active_mesh.material_override = _open_page_material
	if _contact_shadow != null and _is_loose_sheet_mode:
		_reset_contact_shadow(false)


func set_loose_sheet_pages(page_texts: Array[String], current_page: int = 0) -> void:
	_cancel_loose_sheet_tween()
	_loose_sheet_pages = page_texts.duplicate()
	_loose_sheet_count = maxi(int(ceili(float(maxi(_loose_sheet_pages.size(), 1)) / 2.0)), 1)
	_loose_sheet_current_page = clampi(current_page, 0, maxi(_loose_sheet_pages.size() - 1, 0))
	_rebuild_loose_under_sheets()
	_apply_loose_sheet_resting_state()


func set_loose_sheet_page(page_index: int) -> void:
	_cancel_loose_sheet_tween()
	_loose_sheet_current_page = clampi(page_index, 0, maxi(_loose_sheet_pages.size() - 1, 0))
	_apply_loose_sheet_resting_state()


func play_loose_sheet_transition(
	from_page: int,
	to_page: int,
	on_finished: Callable = Callable()
) -> void:
	_cancel_loose_sheet_tween()
	var max_page: int = maxi(_loose_sheet_pages.size() - 1, 0)
	var clean_from: int = clampi(from_page, 0, max_page)
	var clean_to: int = clampi(to_page, 0, max_page)
	var from_sheet: int = clean_from / 2
	var to_sheet: int = clean_to / 2

	if from_sheet == to_sheet:
		var to_back: bool = (clean_to % 2) == 1
		_loose_sheet_last_transition = "flip_front_to_back" if to_back else "flip_back_to_front"
		_loose_sheet_current_page = clean_to
		if not _can_run_tween() or DisplayServer.get_name() == "headless" or _loose_active_pivot == null:
			_apply_loose_sheet_resting_state()
			if on_finished.is_valid():
				on_finished.call()
			return

		_fit_loose_sheet_label(_loose_front_label, _get_loose_sheet_page_text(from_sheet * 2))
		_fit_loose_sheet_label(_loose_back_label, _get_loose_sheet_page_text(from_sheet * 2 + 1))
		if _loose_under_top_label != null:
			_loose_under_top_label.visible = false
		var base_y: float = _get_loose_sheet_base_y()
		var start_z: float = PI if (clean_from % 2) == 1 else 0.0
		var end_z: float = PI if to_back else 0.0
		var tween: Tween = create_tween()
		_loose_sheet_tween = tween
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_IN_OUT)
		tween.tween_method(
			_step_loose_sheet_flip.bind(base_y, start_z, end_z),
			0.0,
			1.0,
			LOOSE_SHEET_FLIP_DURATION_SEC
		)
		tween.tween_callback(_on_loose_sheet_transition_done.bind(on_finished))
	else:
		var forward: bool = clean_to > clean_from
		_loose_sheet_last_transition = "swap_next" if forward else "swap_prev"
		_loose_sheet_current_page = clean_to
		if not _can_run_tween() or DisplayServer.get_name() == "headless" or _loose_active_pivot == null:
			_apply_loose_sheet_resting_state()
			if on_finished.is_valid():
				on_finished.call()
			return

		_fit_loose_sheet_label(_loose_front_label, _get_loose_sheet_page_text(from_sheet * 2))
		_fit_loose_sheet_label(_loose_back_label, _get_loose_sheet_page_text(from_sheet * 2 + 1))
		var from_z: float = PI if (clean_from % 2) == 1 else 0.0
		var base_y: float = _get_loose_sheet_base_y()
		var top_under: Node3D = _loose_under_sheets[_loose_under_sheets.size() - 1] if not _loose_under_sheets.is_empty() else null
		var under_rest: Transform3D = _loose_under_rest_xforms[_loose_under_rest_xforms.size() - 1] if not _loose_under_rest_xforms.is_empty() else Transform3D.IDENTITY
		var under_y: float = under_rest.origin.y
		if _loose_under_top_label != null:
			_fit_loose_sheet_label(_loose_under_top_label, _get_loose_sheet_page_text(clean_to))
			_loose_under_top_label.visible = true

		var slide_sign: float = 1.0 if forward else -1.0
		var tween_swap: Tween = create_tween()
		_loose_sheet_tween = tween_swap
		tween_swap.set_trans(Tween.TRANS_CUBIC)
		tween_swap.set_ease(Tween.EASE_IN_OUT)
		tween_swap.tween_method(
			_step_loose_sheet_swap.bind(base_y, under_y, from_z, slide_sign, top_under, under_rest),
			0.0,
			1.0,
			LOOSE_SHEET_SWAP_DURATION_SEC
		)
		tween_swap.tween_callback(_on_loose_sheet_transition_done.bind(on_finished))


func _step_loose_sheet_flip(t: float, base_y: float, start_z: float, end_z: float) -> void:
	if _loose_active_pivot == null:
		return
	var clamped: float = clampf(t, 0.0, 1.0)
	var arc: float = sin(clamped * PI)
	_loose_active_pivot.position = Vector3(0.0, base_y + arc * LOOSE_SHEET_FLIP_LIFT_Y, 0.0)
	_loose_active_pivot.rotation = Vector3(
		arc * deg_to_rad(LOOSE_SHEET_FLIP_TILT_DEG),
		0.0,
		lerpf(start_z, end_z, clamped)
	)


func _step_loose_sheet_swap(
	t: float,
	base_y: float,
	under_y: float,
	from_z: float,
	slide_sign: float,
	top_under: Node3D,
	under_rest: Transform3D
) -> void:
	if _loose_active_pivot == null:
		return
	var clamped: float = clampf(t, 0.0, 1.0)
	if clamped <= 0.55:
		var p1: float = clamped / 0.55
		var lift: float = sin(p1 * PI * 0.5) * LOOSE_SHEET_SWAP_LIFT_Y
		_loose_active_pivot.position = Vector3(
			lerpf(0.0, slide_sign * LOOSE_SHEET_SWAP_SLIDE_X, p1),
			base_y + lift,
			0.0
		)
		_loose_active_pivot.rotation = Vector3(0.0, 0.0, from_z)
		if top_under != null and is_instance_valid(top_under):
			top_under.position = under_rest.origin.lerp(Vector3(0.0, base_y, 0.0), p1)
			top_under.rotation = Vector3(0.0, lerpf(under_rest.basis.get_euler().y, 0.0, p1), 0.0)
	else:
		var p2: float = (clamped - 0.55) / 0.45
		var tuck_y: float = maxf(under_y - 0.001, 0.0004)
		_loose_active_pivot.position = Vector3(
			lerpf(slide_sign * LOOSE_SHEET_SWAP_SLIDE_X, 0.0, p2),
			lerpf(base_y + LOOSE_SHEET_SWAP_LIFT_Y * 0.35, tuck_y, p2),
			0.0
		)
		_loose_active_pivot.rotation = Vector3(0.0, 0.0, from_z)
		if top_under != null and is_instance_valid(top_under):
			top_under.position = Vector3(0.0, base_y, 0.0)
			top_under.rotation = Vector3.ZERO


func _on_loose_sheet_transition_done(on_finished: Callable) -> void:
	_loose_sheet_tween = null
	_apply_loose_sheet_resting_state()
	if on_finished.is_valid():
		on_finished.call()


func _cancel_loose_sheet_tween() -> void:
	if _loose_sheet_tween != null and _loose_sheet_tween.is_valid():
		_loose_sheet_tween.kill()
	_loose_sheet_tween = null
	_restore_loose_under_sheet_transforms()
	if _loose_under_top_label != null:
		_loose_under_top_label.visible = false


func set_desk_postits(projection: Dictionary) -> void:
	_postit_projection = projection.duplicate(true)
	_rebuild_postit_nodes()


func clear_postits() -> void:
	_postit_projection = {}
	_free_postit_nodes()


func get_postit_tab_pick_entries() -> Array[Dictionary]:
	return _postit_tab_pick_entries.duplicate(true)


func _free_postit_nodes() -> void:
	_postit_tab_pick_entries.clear()
	for root: Node3D in _postit_roots:
		if is_instance_valid(root):
			var root_parent: Node = root.get_parent()
			if root_parent != null:
				root_parent.remove_child(root)
			root.free()
	_postit_roots.clear()


func _rebuild_postit_nodes() -> void:
	_free_postit_nodes()
	if _postit_projection.is_empty() or _right_pages_mesh == null or _left_pages_mesh == null:
		return

	var left_size: Vector3 = Vector3(_book_page_width, _left_pages_thickness, _book_page_depth)
	var right_size: Vector3 = Vector3(_book_page_width, _right_pages_thickness, _book_page_depth)

	var left_holder: Node3D = Node3D.new()
	left_holder.name = "LeftPostitTabs"
	_left_pages_mesh.add_child(left_holder)
	_postit_roots.append(left_holder)

	var left_tabs: Array = _projection_list("left_tabs")
	var left_ratios: PackedFloat32Array = _compute_side_tab_ratios(left_tabs, "left")
	for tab_idx: int in range(left_tabs.size()):
		var left_tab: Dictionary = left_tabs[tab_idx] as Dictionary
		_add_side_tab(left_holder, left_tab, left_ratios[tab_idx], left_size, "left", tab_idx, false)

	var right_tabs: Array = _projection_list("right_tabs")
	var right_ratios: PackedFloat32Array = _compute_side_tab_ratios(right_tabs, "right")
	for tab_idx: int in range(right_tabs.size()):
		var right_tab: Dictionary = right_tabs[tab_idx] as Dictionary
		_add_side_tab(_right_pages_mesh, right_tab, right_ratios[tab_idx], right_size, "right", tab_idx, true)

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
		var edge_offset: Vector3 = Postit3DLayout.compute_desk_note_edge_offset(edge)
		var local_x: float = surface_pos.x + right_size.x * 0.5 + edge_offset.x
		var local_z: float = surface_pos.z + edge_offset.z
		var page_u: float = clampf(local_x / maxf(right_size.x, 0.04), 0.0, 1.0)
		var arch_y: float = ProceduralMeshBakery.sample_open_page_arch_y(page_u, PAGE_ARCH_HEIGHT)
		var slope: float = ProceduralMeshBakery.sample_open_page_arch_slope(page_u, PAGE_ARCH_HEIGHT, right_size.x)
		note_node.position = Vector3(
			local_x,
			right_size.y + arch_y + surface_pos.y + NOTE_CURVE_CLEARANCE_Y,
			local_z
		)
		note_node.rotation = Vector3(0.0, 0.0, atan2(slope, 1.0))
		_right_pages_mesh.add_child(note_node)
		_postit_roots.append(note_node)


func _compute_side_tab_ratios(side_tabs: Array, side: String) -> PackedFloat32Array:
	var ratios: PackedFloat32Array = PackedFloat32Array()
	ratios.resize(side_tabs.size())
	if side_tabs.is_empty():
		return ratios

	var min_ratio: float = 1.0
	var max_ratio: float = 0.0
	for raw_tab: Variant in side_tabs:
		if not (raw_tab is Dictionary):
			continue
		var r_val: float = clampf(float((raw_tab as Dictionary).get("page_ratio", 0.5)), 0.0, 1.0)
		min_ratio = minf(min_ratio, r_val)
		max_ratio = maxf(max_ratio, r_val)

	var current_page_index: int = int(_postit_projection.get("current_page_index", -1))
	var total_pages: int = int(_postit_projection.get("total_pages", 0))
	for i: int in range(side_tabs.size()):
		var raw_tab: Variant = side_tabs[i]
		if not (raw_tab is Dictionary):
			ratios[i] = 0.5
			continue
		var tab: Dictionary = raw_tab as Dictionary
		var page_index: int = int(tab.get("page_index", -1))
		if page_index >= 0 and current_page_index >= 0 and total_pages > 0:
			var side_page_count: int = current_page_index if side == "left" else total_pages - current_page_index - 1
			if side_page_count <= 1:
				ratios[i] = 0.5
			else:
				var offset: int = page_index if side == "left" else page_index - current_page_index - 1
				ratios[i] = clampf(float(offset) / float(side_page_count - 1), 0.0, 1.0)
		elif is_equal_approx(min_ratio, max_ratio):
			ratios[i] = 0.5
		else:
			var raw_ratio: float = float(tab.get("page_ratio", 0.5))
			ratios[i] = clampf((raw_ratio - min_ratio) / (max_ratio - min_ratio), 0.0, 1.0)
	return ratios


func _add_side_tab(
	parent: Node3D,
	tab: Dictionary,
	computed_ratio: float,
	block_size: Vector3,
	side: String,
	tab_idx: int,
	track_as_root: bool
) -> void:
	var tab_color: String = str(tab.get("color", PostitQuery.DEFAULT_COLOR))
	var tab_node: MeshInstance3D = MeshInstance3D.new()
	tab_node.name = "PostitTab_%s_%02d" % [side, tab_idx]
	tab_node.mesh = ShelfBlock.get_postit_tab_mesh()
	tab_node.material_override = ShelfBlock.get_postit_material(tab_color)
	tab_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	tab_node.position = Postit3DLayout.compute_desk_side_tab_local_pos(
		block_size,
		computed_ratio,
		side,
		tab_idx
	)
	var side_is_right: bool = side == "right"
	tab_node.position.x += block_size.x * 0.5 if side_is_right else -block_size.x * 0.5
	var stack_ratio: float = clampf(tab_node.position.y / maxf(block_size.y, 0.004) + 0.5, 0.0, 1.0)
	tab_node.position.y = (
		block_size.y * stack_ratio
		+ ProceduralMeshBakery.sample_open_page_arch_y(1.0, PAGE_ARCH_HEIGHT)
	)
	tab_node.rotation = Postit3DLayout.DESK_TAB_ROTATION
	parent.add_child(tab_node)
	if track_as_root:
		_postit_roots.append(tab_node)

	var pages_origin: Vector3 = (
		_right_pages_mesh.position if side_is_right else _left_pages_mesh.position
	) + (_book_root.position if _book_root != null else Vector3.ZERO)
	var tab_center_rig: Vector3 = pages_origin + tab_node.position
	var tab_half_ext: Vector3 = Vector3(
		Postit3DLayout.TAB_LENGTH * 0.5 + 0.002,
		maxf(Postit3DLayout.TAB_THICKNESS * 0.5, 0.006),
		Postit3DLayout.TAB_WIDTH * 0.5 + 0.002
	)
	var anchor_id: String = str(tab.get("anchor_id", tab.get("id", "")))
	_postit_tab_pick_entries.append({
		"center": tab_center_rig,
		"extents": tab_half_ext,
		"anchor_id": anchor_id,
		"page_index": int(tab.get("page_index", -1)),
		"side": side,
		"color": tab_color,
	})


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


func get_desk_closed_local_transform() -> Transform3D:
	var half_thickness: float = clampf(
		_source_book_size.x * 0.5 if _has_source_dimensions else (COVER_THICKNESS + _current_pages_thickness * 0.5),
		0.010,
		0.12
	)
	return Transform3D(
		DESK_CLOSED_LOCAL_BASIS,
		Vector3(_book_page_width * 0.5, half_thickness, 0.0)
	)


func get_desk_closed_global_transform() -> Transform3D:
	var base_xform: Transform3D = (
		_book_root.global_transform
		if (_book_root != null and _book_root.is_inside_tree())
		else (global_transform if is_inside_tree() else transform)
	)
	return base_xform * get_desk_closed_local_transform()


func pick_open_book_local(
	local_origin: Vector3,
	local_dir: Vector3,
	max_dist: float = 10.0
) -> Dictionary:
	if max_dist <= 0.0:
		return {"hit": false}
	if _is_loose_sheet_mode:
		if _loose_sheet_root == null or not _loose_sheet_root.visible:
			return {"hit": false}
		var half_w: float = LOOSE_SHEET_WIDTH * 0.5
		var half_h: float = LOOSE_SHEET_HEIGHT * 0.5
		var top_y: float = _get_loose_sheet_base_y() + 0.004
		var t_sheet: float = ShelfPicking.intersect_ray_aabb(
			local_origin,
			local_dir,
			Vector3(-half_w, 0.0, -half_h),
			Vector3(half_w, top_y, half_h),
			max_dist
		)
		if t_sheet < 0.0:
			return {"hit": false}
		var hit_pos: Vector3 = local_origin + local_dir * t_sheet
		var zone: String = "center"
		if hit_pos.x < -half_w * 0.36:
			zone = "left_page"
		elif hit_pos.x > half_w * 0.36:
			zone = "right_page"
		return {
			"hit": true,
			"zone": zone,
			"distance": t_sheet,
		}
	if _book_root == null or not _book_root.visible:
		return {"hit": false}
	if _left_pages_mesh == null or not _left_pages_mesh.visible:
		return {"hit": false}
	if _front_cover_pivot != null and absf(_front_cover_pivot.rotation.z - COVER_OPEN_RAD) > deg_to_rad(30.0):
		return {"hit": false}

	# Prioridade 1: abas laterais de post-it 3D
	var best_tab_dist: float = max_dist + 1.0
	var best_tab: Dictionary = {}
	for entry: Dictionary in _postit_tab_pick_entries:
		var center: Vector3 = entry["center"] as Vector3
		var ext: Vector3 = entry["extents"] as Vector3
		var search_limit: float = best_tab_dist if not best_tab.is_empty() else max_dist
		var t_tab: float = ShelfPicking.intersect_ray_aabb(
			local_origin,
			local_dir,
			center - ext,
			center + ext,
			search_limit
		)
		if t_tab >= 0.0 and t_tab < best_tab_dist:
			best_tab_dist = t_tab
			best_tab = entry

	if not best_tab.is_empty():
		return {
			"hit": true,
			"zone": "postit_tab",
			"page_index": int(best_tab.get("page_index", -1)),
			"anchor_id": str(best_tab.get("anchor_id", "")),
			"side": str(best_tab.get("side", "")),
			"color": str(best_tab.get("color", PostitQuery.DEFAULT_COLOR)),
			"distance": best_tab_dist,
		}

	# Prioridade 2: superfície da página esquerda, centro/vinco ou página direita
	var root_off: Vector3 = _book_root.position
	var half_gap: float = PAGE_GUTTER_HALF_GAP
	var center_half_x: float = half_gap + 0.014
	var half_z: float = _book_page_depth * 0.5
	var y_min: float = root_off.y + COVER_THICKNESS
	var left_y_max: float = y_min + _left_pages_thickness + PAGE_ARCH_HEIGHT
	var right_y_max: float = y_min + _right_pages_thickness + PAGE_ARCH_HEIGHT
	var center_y_max: float = maxf(left_y_max, right_y_max)

	var best_zone: String = ""
	var best_zone_dist: float = max_dist + 1.0

	var t_left: float = ShelfPicking.intersect_ray_aabb(
		local_origin,
		local_dir,
		Vector3(root_off.x - (half_gap + _book_page_width), y_min, root_off.z - half_z),
		Vector3(root_off.x - center_half_x, left_y_max, root_off.z + half_z),
		max_dist
	)
	if t_left >= 0.0 and t_left < best_zone_dist:
		best_zone_dist = t_left
		best_zone = "left_page"

	var center_limit: float = best_zone_dist if not best_zone.is_empty() else max_dist
	var t_center: float = ShelfPicking.intersect_ray_aabb(
		local_origin,
		local_dir,
		Vector3(root_off.x - center_half_x, y_min, root_off.z - half_z),
		Vector3(root_off.x + center_half_x, center_y_max, root_off.z + half_z),
		center_limit
	)
	if t_center >= 0.0 and t_center < best_zone_dist:
		best_zone_dist = t_center
		best_zone = "center"

	var right_limit: float = best_zone_dist if not best_zone.is_empty() else max_dist
	var t_right: float = ShelfPicking.intersect_ray_aabb(
		local_origin,
		local_dir,
		Vector3(root_off.x + center_half_x, y_min, root_off.z - half_z),
		Vector3(root_off.x + (half_gap + _book_page_width), right_y_max, root_off.z + half_z),
		right_limit
	)
	if t_right >= 0.0 and t_right < best_zone_dist:
		best_zone_dist = t_right
		best_zone = "right_page"

	if best_zone.is_empty():
		return {"hit": false}

	return {
		"hit": true,
		"zone": best_zone,
		"distance": best_zone_dist,
	}


func pick_open_book_world(
	world_origin: Vector3,
	world_dir: Vector3,
	max_dist: float = 10.0
) -> Dictionary:
	if max_dist <= 0.0 or world_dir.length_squared() <= ShelfPicking.EPSILON * ShelfPicking.EPSILON:
		return {"hit": false}
	var world_xf: Transform3D = global_transform if is_inside_tree() else transform
	var inv_xf: Transform3D = world_xf.affine_inverse()
	var local_origin: Vector3 = inv_xf * world_origin
	var local_dir_raw: Vector3 = inv_xf.basis * world_dir.normalized()
	var local_dir_len: float = local_dir_raw.length()
	if local_dir_len <= ShelfPicking.EPSILON:
		return {"hit": false}
	var result: Dictionary = pick_open_book_local(
		local_origin,
		local_dir_raw / local_dir_len,
		max_dist * local_dir_len
	)
	if bool(result.get("hit", false)):
		result["distance"] = float(result.get("distance", 0.0)) / local_dir_len
	return result


func play_pickup_arc(
	start_global: Transform3D,
	hand_target: Node3D,
	page_count: int,
	on_finished: Callable
) -> void:
	cancel_transit_tween()
	set_page_count(page_count)

	_transit_start_xform = start_global
	_transit_target_node = hand_target
	_transit_end_xform = (
		hand_target.global_transform
		if (is_instance_valid(hand_target) and hand_target.is_inside_tree())
		else start_global
	)
	_transit_start_scale = start_global.basis.get_scale()
	_transit_end_scale = (
		_transit_end_xform.basis.get_scale()
		if is_instance_valid(_transit_target_node)
		else _transit_scale
	)
	_transit_arc_height = 0.16
	_transit_spin_rad = deg_to_rad(18.0)

	if not _can_run_tween() or _transit_mesh == null:
		_on_transit_done(on_finished)
		return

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
	page_count: int,
	on_finished: Callable
) -> void:
	cancel_transit_tween()
	set_page_count(page_count)
	set_book_visible(false)

	_transit_start_xform = start_global
	_transit_target_node = null
	_transit_end_xform = get_desk_closed_global_transform()
	_transit_start_scale = start_global.basis.get_scale()
	_transit_end_scale = _transit_scale
	_transit_arc_height = 0.18
	_transit_spin_rad = deg_to_rad(-12.0)

	if not _can_run_tween() or _transit_mesh == null:
		_on_transit_done(on_finished)
		return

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

	if _is_loose_sheet_mode:
		_apply_loose_sheet_resting_state()
		if _loose_sheet_root != null:
			_loose_sheet_root.position = Vector3(0.0, 0.008, 0.0)
		if not _can_run_tween() or DisplayServer.get_name() == "headless":
			if _loose_sheet_root != null:
				_loose_sheet_root.position = Vector3.ZERO
			_on_open_cover_done(on_finished)
			return
		var sheet_settle: Tween = create_tween()
		_settle_tween = sheet_settle
		sheet_settle.set_trans(Tween.TRANS_QUAD)
		sheet_settle.set_ease(Tween.EASE_OUT)
		sheet_settle.tween_property(_loose_sheet_root, "position:y", 0.0, SETTLE_DURATION_SEC)
		sheet_settle.tween_callback(_on_open_cover_done.bind(on_finished))
		return

	if _book_root != null:
		_book_root.position = Vector3(0.0, 0.008, 0.0)
	if _front_cover_pivot != null:
		_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_CLOSED_RAD)
	if _left_pages_mesh != null:
		_left_pages_mesh.visible = false
	if _center_gutter_mesh != null:
		_center_gutter_mesh.visible = false
	if _page_flip_pivot != null:
		_page_flip_pivot.visible = false
	_reset_contact_shadow(false)

	if not _can_run_tween():
		if _book_root != null:
			_book_root.position = Vector3.ZERO
		if _front_cover_pivot != null:
			_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_OPEN_RAD)
		_reset_contact_shadow(true)
		_on_open_cover_done(on_finished)
		return

	# Micro-assentamento físico no tampo ao pousar
	var settle: Tween = create_tween()
	_settle_tween = settle
	settle.set_trans(Tween.TRANS_QUAD)
	settle.set_ease(Tween.EASE_OUT)
	settle.tween_property(_book_root, "position:y", 0.0, SETTLE_DURATION_SEC)

	# Abertura articulada da capa por cima do livro + alargamento da sombra SDF
	var tween: Tween = create_tween()
	_cover_tween = tween
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(_front_cover_pivot, "rotation:z", COVER_OPEN_RAD, OPEN_COVER_DURATION_SEC)
	if _contact_shadow != null:
		tween.tween_property(_contact_shadow, "scale:x", 1.94, OPEN_COVER_DURATION_SEC)
		tween.tween_property(_contact_shadow, "position:x", 0.0, OPEN_COVER_DURATION_SEC)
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

	_apply_turning_leaf_texture(forward)
	_step_page_turn(0.0, start_rot, end_rot)
	_page_flip_pivot.visible = true

	if not _can_run_tween():
		_on_page_turn_done(on_finished)
		return

	var tween: Tween = create_tween()
	_page_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN_OUT)
	tween.tween_method(
		_step_page_turn.bind(start_rot, end_rot),
		0.0,
		1.0,
		PAGE_TURN_DURATION_SEC
	)
	tween.tween_callback(_on_page_turn_done.bind(on_finished))


func _apply_turning_leaf_texture(forward: bool) -> void:
	if _turning_leaf_material == null:
		return
	var primary_mat: StandardMaterial3D = _right_live_page_material if forward else _left_live_page_material
	var fallback_mat: StandardMaterial3D = _left_live_page_material if forward else _right_live_page_material
	var page_tex: Texture2D = null
	if primary_mat != null and primary_mat.albedo_texture != null:
		page_tex = primary_mat.albedo_texture
	elif fallback_mat != null and fallback_mat.albedo_texture != null:
		page_tex = fallback_mat.albedo_texture

	if page_tex != null:
		_turning_leaf_material.set_shader_parameter("page_texture", page_tex)
		_turning_leaf_material.set_shader_parameter("has_page_texture", true)
	else:
		_turning_leaf_material.set_shader_parameter("has_page_texture", false)


func _step_page_turn(progress: float, start_rot: float, end_rot: float) -> void:
	var clamped: float = clampf(progress, 0.0, 1.0)
	if _page_flip_pivot != null:
		_page_flip_pivot.rotation = Vector3(0.0, 0.0, lerpf(start_rot, end_rot, clamped))
	if _turning_leaf_material != null:
		_turning_leaf_material.set_shader_parameter("turn_progress", clamped)


func play_close_cover(on_finished: Callable = Callable()) -> void:
	clear_postits()
	cancel_cover_tween()
	cancel_settle_tween()
	cancel_page_tween()
	if _is_loose_sheet_mode:
		if _loose_sheet_root == null or not _loose_sheet_root.visible:
			if on_finished.is_valid():
				on_finished.call()
			return
		_on_close_cover_done(on_finished)
		return
	if _book_root == null or not _book_root.visible:
		if on_finished.is_valid():
			on_finished.call()
		return

	if _left_pages_mesh != null:
		_left_pages_mesh.visible = false
	if _center_gutter_mesh != null:
		_center_gutter_mesh.visible = false

	if not _can_run_tween():
		if _front_cover_pivot != null:
			_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_CLOSED_RAD)
		_reset_contact_shadow(false)
		_on_close_cover_done(on_finished)
		return

	var closed_shadow_x: float = (_book_page_width + SPINE_THICKNESS) * 0.5
	var tween: Tween = create_tween()
	_cover_tween = tween
	tween.set_parallel(true)
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(_front_cover_pivot, "rotation:z", COVER_CLOSED_RAD, CLOSE_COVER_DURATION_SEC)
	if _contact_shadow != null:
		tween.tween_property(_contact_shadow, "scale:x", 1.0, CLOSE_COVER_DURATION_SEC)
		tween.tween_property(_contact_shadow, "position:x", closed_shadow_x, CLOSE_COVER_DURATION_SEC)
	tween.chain().tween_callback(_on_close_cover_done.bind(on_finished))


func set_open_static(page_count: int = 3) -> void:
	cancel_all_tweens()
	if _is_loose_sheet_mode:
		set_book_visible(true)
		_apply_loose_sheet_resting_state()
		_reset_contact_shadow(false)
		return
	set_page_count(page_count)
	set_book_visible(true)
	if _book_root != null:
		_book_root.position = Vector3.ZERO
	if _front_cover_pivot != null:
		_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_OPEN_RAD)
	if _left_pages_mesh != null:
		_left_pages_mesh.visible = true
	if _center_gutter_mesh != null:
		_center_gutter_mesh.visible = true
	if _page_flip_pivot != null:
		_page_flip_pivot.visible = false
	_reset_contact_shadow(true)


func cancel_all_tweens() -> void:
	cancel_transit_tween()
	cancel_cover_tween()
	cancel_settle_tween()
	cancel_page_tween()
	cancel_mount_tween()


func cancel_and_hide() -> void:
	cancel_all_tweens()
	reset_reading_mount_transform()
	clear_dissonance_footnote_override()
	clear_live_pages()
	_loose_sheet_pages.clear()
	_loose_sheet_current_page = 0
	_loose_sheet_count = 1
	_loose_sheet_last_transition = ""
	_free_loose_under_sheets()
	_is_loose_sheet_mode = false
	_has_reading_progress = false
	_reading_progress = 0.5
	if _transit_mesh != null:
		_transit_mesh.visible = false
	if _book_root != null:
		_book_root.position = Vector3.ZERO
	set_book_visible(false)
	if _front_cover_pivot != null:
		_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_CLOSED_RAD)
	if _left_pages_mesh != null:
		_left_pages_mesh.visible = false
	if _center_gutter_mesh != null:
		_center_gutter_mesh.visible = false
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
	_cancel_loose_sheet_tween()
	if _page_tween != null and _page_tween.is_valid():
		_page_tween.kill()
	_page_tween = null
	if _page_flip_pivot != null:
		_page_flip_pivot.visible = false
	if _turning_leaf_material != null:
		_turning_leaf_material.set_shader_parameter("turn_progress", 0.0)


func cancel_mount_tween() -> void:
	if _mount_tween != null and _mount_tween.is_valid():
		_mount_tween.kill()
	_mount_tween = null


func _step_mount_transform(t: float) -> void:
	var clamped: float = clampf(t, 0.0, 1.0)
	var pos: Vector3 = _mount_start_xform.origin.lerp(_mount_end_xform.origin, clamped)
	var q_start: Quaternion = _mount_start_xform.basis.get_rotation_quaternion()
	var q_end: Quaternion = _mount_end_xform.basis.get_rotation_quaternion()
	var blended_basis: Basis = Basis(q_start.slerp(q_end, clamped))
	transform = Transform3D(blended_basis, pos)


func _on_mount_transform_done(on_finished: Callable) -> void:
	_mount_tween = null
	transform = _mount_end_xform
	if on_finished.is_valid():
		on_finished.call()


func _reset_contact_shadow(opened: bool) -> void:
	if _contact_shadow == null:
		return
	if _is_loose_sheet_mode:
		if _contact_shadow.mesh is PlaneMesh:
			(_contact_shadow.mesh as PlaneMesh).size = Vector2(
				LOOSE_SHEET_WIDTH + 0.05,
				LOOSE_SHEET_HEIGHT + 0.05
			)
		_contact_shadow.scale = Vector3.ONE
		_contact_shadow.position = Vector3(0.0, 0.0015, 0.0)
		return
	if _contact_shadow.mesh is PlaneMesh:
		(_contact_shadow.mesh as PlaneMesh).size = Vector2(
			_book_page_width + 0.09,
			_book_page_depth + 0.09
		)
	if opened:
		_contact_shadow.scale = Vector3(1.94, 1.0, 1.0)
		_contact_shadow.position = Vector3(0.0, 0.002, 0.0)
	else:
		_contact_shadow.scale = Vector3(1.0, 1.0, 1.0)
		_contact_shadow.position = Vector3((_book_page_width + SPINE_THICKNESS) * 0.5, 0.002, 0.0)


func _reveal_left_pages_mid_open() -> void:
	if _book_root != null and _book_root.visible:
		if _left_pages_mesh != null:
			_left_pages_mesh.visible = true
		if _center_gutter_mesh != null:
			_center_gutter_mesh.visible = true


func _step_transit_arc(t: float) -> void:
	if _transit_mesh == null or not _transit_mesh.is_inside_tree():
		return
	var end_xform: Transform3D = _transit_end_xform
	if _transit_target_node != null and is_instance_valid(_transit_target_node) and _transit_target_node.is_inside_tree():
		end_xform = _transit_target_node.global_transform

	var pos: Vector3 = _transit_start_xform.origin.lerp(end_xform.origin, t)
	pos.y += sin(t * PI) * _transit_arc_height

	var start_quat: Quaternion = _transit_start_xform.basis.orthonormalized().get_rotation_quaternion()
	var end_quat: Quaternion = end_xform.basis.orthonormalized().get_rotation_quaternion()
	var blended_quat: Quaternion = start_quat.slerp(end_quat, t)
	var spin_quat: Quaternion = Quaternion(Vector3.UP, sin(t * PI) * _transit_spin_rad)
	var final_scale: Vector3 = _transit_start_scale.lerp(_transit_end_scale, t)
	var final_basis: Basis = Basis(blended_quat * spin_quat) * Basis.from_scale(final_scale)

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
	_settle_tween = null
	if not _is_loose_sheet_mode:
		if _left_pages_mesh != null:
			_left_pages_mesh.visible = true
		if _center_gutter_mesh != null:
			_center_gutter_mesh.visible = true
	if on_finished.is_valid():
		on_finished.call()


func _on_page_turn_done(on_finished: Callable) -> void:
	_page_tween = null
	if _page_flip_pivot != null:
		_page_flip_pivot.visible = false
	if _turning_leaf_material != null:
		_turning_leaf_material.set_shader_parameter("turn_progress", 0.0)
	if on_finished.is_valid():
		on_finished.call()


func _on_close_cover_done(on_finished: Callable) -> void:
	_cover_tween = null
	_cancel_loose_sheet_tween()
	_is_loose_sheet_mode = false
	reset_reading_mount_transform()
	set_book_visible(false)
	clear_dissonance_footnote_override()
	clear_live_pages()
	if on_finished.is_valid():
		on_finished.call()


func _apply_thickness(pages_h: float) -> void:
	_current_pages_thickness = clampf(pages_h, MIN_PAGES_THICKNESS, MAX_PAGES_THICKNESS)
	var ratio: float = _reading_progress if _has_reading_progress else 0.5
	var left_share: float = lerpf(MIN_SIDE_THICKNESS_RATIO, 1.0 - MIN_SIDE_THICKNESS_RATIO, ratio)
	var right_share: float = 1.0 - left_share
	var total_stack_budget: float = maxf(_current_pages_thickness * 2.0, MIN_PAGES_THICKNESS)
	_left_pages_thickness = maxf(total_stack_budget * left_share, 0.004)
	_right_pages_thickness = maxf(total_stack_budget * right_share, 0.004)

	if _transit_mesh != null:
		var transit_sig: String = "%d|%d|%d|%d" % [
			_quantize_half_mm(_source_book_size.x),
			_quantize_half_mm(_source_book_size.y),
			_quantize_half_mm(_source_book_size.z),
			_book_rib_count,
		]
		if transit_sig != _last_transit_signature:
			_last_transit_signature = transit_sig
			_transit_mesh.mesh = ShelfBlock.get_closed_book_mesh(
				_source_book_size,
				_book_rib_count
			)
			_transit_scale = ShelfBlock.get_closed_book_mesh_scale(_source_book_size)
			_transit_mesh.set_surface_override_material(0, _cover_material)
			_transit_mesh.set_surface_override_material(1, _page_edges_material)

	var mesh_sig: String = "%d|%d|%d|%d" % [
		_quantize_half_mm(_book_page_width),
		_quantize_half_mm(_book_page_depth),
		_quantize_half_mm(_left_pages_thickness),
		_quantize_half_mm(_right_pages_thickness),
	]
	if mesh_sig == _last_mesh_signature:
		return

	_last_mesh_signature = mesh_sig
	_mesh_rebuild_count += 1

	if _right_pages_mesh != null:
		_right_pages_mesh.mesh = _get_cached_open_block_mesh(
			_book_page_width,
			_book_page_depth,
			_right_pages_thickness,
			true
		)
		_right_pages_mesh.position = Vector3(PAGE_GUTTER_HALF_GAP, COVER_THICKNESS, 0.0)
		_right_pages_mesh.set_surface_override_material(
			0,
			_right_live_page_material if _right_live_page_material != null else _open_page_material
		)
		_right_pages_mesh.set_surface_override_material(1, _page_edges_material)

	if _left_pages_mesh != null:
		_left_pages_mesh.mesh = _get_cached_open_block_mesh(
			_book_page_width,
			_book_page_depth,
			_left_pages_thickness,
			false
		)
		_left_pages_mesh.position = Vector3(-PAGE_GUTTER_HALF_GAP, COVER_THICKNESS, 0.0)
		_left_pages_mesh.set_surface_override_material(
			0,
			_left_live_page_material if _left_live_page_material != null else _open_page_material
		)
		_left_pages_mesh.set_surface_override_material(1, _page_edges_material)

	if _center_gutter_mesh != null:
		_center_gutter_mesh.mesh = _get_cached_center_gutter_mesh(
			_book_page_depth,
			_left_pages_thickness,
			_right_pages_thickness
		)
		_center_gutter_mesh.position = Vector3(0.0, COVER_THICKNESS, 0.0)
		_center_gutter_mesh.material_override = _center_gutter_material

	if _page_flip_pivot != null:
		var pivot_base_h: float = maxf(_left_pages_thickness, _right_pages_thickness)
		_page_flip_pivot.position = Vector3(
			0.0,
			COVER_THICKNESS + pivot_base_h
				+ ProceduralMeshBakery.sample_open_page_arch_y(0.44, PAGE_ARCH_HEIGHT)
				+ 0.004,
			0.0
		)
	if _turning_leaf_mesh != null:
		_turning_leaf_mesh.mesh = _get_cached_turning_leaf_mesh(
			_book_page_width,
			_book_page_depth
		)
		_turning_leaf_mesh.position = Vector3.ZERO
		if _turning_leaf_material != null:
			_turning_leaf_mesh.material_override = _turning_leaf_material

	if _bookmark_ribbon != null:
		var ribbon_u: float = lerpf(0.82, 0.22, ratio)
		_bookmark_ribbon.position = Vector3(
			PAGE_GUTTER_HALF_GAP + _book_page_width * ribbon_u,
			COVER_THICKNESS + _right_pages_thickness
				+ ProceduralMeshBakery.sample_open_page_arch_y(ribbon_u, PAGE_ARCH_HEIGHT)
				+ 0.002,
			_book_page_depth * 0.5 + 0.022
		)
		_bookmark_ribbon.rotation = Vector3(0.0, deg_to_rad(lerpf(12.0, -8.0, ratio)), 0.0)

	if _contact_shadow != null and _contact_shadow.mesh is PlaneMesh:
		(_contact_shadow.mesh as PlaneMesh).size = Vector2(
			_book_page_width + 0.09,
			_book_page_depth + 0.09
		)

	if _back_cover_mesh != null:
		_back_cover_mesh.mesh = _get_cached_back_cover_mesh(
			_book_page_width,
			_book_page_depth
		)
		_back_cover_mesh.set_surface_override_material(0, _cover_material)

	if _front_cover_mesh != null:
		_front_cover_mesh.mesh = _get_cached_front_cover_mesh(
			_book_page_width,
			_book_page_depth
		)
		_front_cover_mesh.set_surface_override_material(0, _cover_material)

	if not _postit_projection.is_empty():
		_rebuild_postit_nodes()


func _resolve_pages_thickness() -> float:
	var max_allowed: float = minf(MAX_PAGES_THICKNESS, _book_page_width * 0.42)
	return clampf(
		BASE_PAGES_THICKNESS
			* _source_book_size.x
			/ ShelfBlock.CLOSED_BOOK_MESH_BASE_SIZE.x,
		MIN_PAGES_THICKNESS,
		maxf(max_allowed, MIN_PAGES_THICKNESS)
	)


func _build_rig() -> void:
	if _material_factory == null:
		_material_factory = _get_fallback_material_factory()
	_cover_meshes.clear()
	_last_mesh_signature = ""
	_last_transit_signature = ""

	_cover_material = _material_factory.get_book_cover_material(_book_key, MATERIAL_TEX_SIZE)
	_open_page_material = _material_factory.get_paper_material("open_page", MATERIAL_TEX_SIZE).duplicate() as StandardMaterial3D
	_configure_reading_page_material(_open_page_material)
	_apply_page_lamp_bounce_to_material(_open_page_material)
	_page_edges_material = _material_factory.get_paper_material("page_edges", MATERIAL_TEX_SIZE)
	_center_gutter_material = StandardMaterial3D.new()
	_center_gutter_material.albedo_color = Color(0.84, 0.78, 0.67, 1.0)
	_center_gutter_material.vertex_color_use_as_albedo = true
	_center_gutter_material.transparency = BaseMaterial3D.TRANSPARENCY_DISABLED
	_center_gutter_material.roughness = ProceduralMaterialFactory.LIVE_PAGE_ROUGHNESS
	_center_gutter_material.metallic = 0.0
	_center_gutter_material.metallic_specular = ProceduralMaterialFactory.LIVE_PAGE_METALLIC_SPECULAR
	_center_gutter_material.emission_enabled = true
	_center_gutter_material.emission = Color(0.30, 0.25, 0.19, 1.0)
	_center_gutter_material.emission_energy_multiplier = (_page_lamp_bounce * 0.40) if _page_lamp_bounce > 0.001 else 0.0
	_turning_leaf_material = _material_factory.get_turning_leaf_material().duplicate() as ShaderMaterial

	_ribbon_material = StandardMaterial3D.new()
	_ribbon_material.albedo_color = Color(0.42, 0.14, 0.12, 1.0)
	_ribbon_material.roughness = 0.88

	# Sombra de contato analítica SDF (rounded_rect) sem custo de shadow map
	_shadow_material = _material_factory.get_contact_shadow_sdf_material("rounded_rect", 0.54)

	_contact_shadow = MeshInstance3D.new()
	_contact_shadow.name = "ContactShadow"
	var shadow_plane: PlaneMesh = PlaneMesh.new()
	shadow_plane.size = Vector2(_book_page_width + 0.09, _book_page_depth + 0.09)
	_contact_shadow.mesh = shadow_plane
	_contact_shadow.material_override = _shadow_material
	_contact_shadow.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_contact_shadow.position = Vector3((_book_page_width + SPINE_THICKNESS) * 0.5, 0.002, 0.0)
	add_child(_contact_shadow)

	_book_root = Node3D.new()
	_book_root.name = "DeskBookRoot"
	add_child(_book_root)

	_loose_sheet_root = Node3D.new()
	_loose_sheet_root.name = "LooseSheetRoot"
	_loose_sheet_root.visible = false
	add_child(_loose_sheet_root)

	_loose_under_holder = Node3D.new()
	_loose_under_holder.name = "UnderSheetsHolder"
	_loose_sheet_root.add_child(_loose_under_holder)

	_loose_active_pivot = Node3D.new()
	_loose_active_pivot.name = "ActiveSheetPivot"
	_loose_sheet_root.add_child(_loose_active_pivot)

	_loose_active_mesh = MeshInstance3D.new()
	_loose_active_mesh.name = "ActiveSheetMesh"
	_loose_active_mesh.mesh = _get_loose_sheet_box_mesh()
	_loose_active_mesh.material_override = _open_page_material
	_loose_active_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_loose_active_pivot.add_child(_loose_active_mesh)

	_loose_front_label = _create_loose_sheet_label("FrontFaceLabel", false)
	_loose_active_pivot.add_child(_loose_front_label)

	_loose_back_label = _create_loose_sheet_label("BackFaceLabel", true)
	_loose_active_pivot.add_child(_loose_back_label)

	# Peça 1 (BUG-08): capa traseira (+X) + lombada central fixas sobre o tampo
	_back_cover_mesh = MeshInstance3D.new()
	_back_cover_mesh.name = "BackAndSpineCover"
	_back_cover_mesh.position = Vector3.ZERO
	_book_root.add_child(_back_cover_mesh)
	_cover_meshes.append(_back_cover_mesh)

	# Peça 2 (BUG-08): capa frontal/esquerda articulada na dobradiça esquerda
	_front_cover_pivot = Node3D.new()
	_front_cover_pivot.name = "FrontCoverPivot"
	_front_cover_pivot.position = Vector3(-SPINE_THICKNESS * 0.5, COVER_THICKNESS, 0.0)
	_front_cover_pivot.rotation = Vector3(0.0, 0.0, COVER_CLOSED_RAD)
	_book_root.add_child(_front_cover_pivot)

	_front_cover_mesh = MeshInstance3D.new()
	_front_cover_mesh.name = "FrontCover"
	_front_cover_mesh.position = Vector3(0.0, -COVER_THICKNESS, 0.0)
	_front_cover_pivot.add_child(_front_cover_mesh)
	_cover_meshes.append(_front_cover_mesh)

	_right_pages_mesh = MeshInstance3D.new()
	_right_pages_mesh.name = "RightPagesBlock"
	_right_pages_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_right_pages_mesh.position = Vector3(PAGE_GUTTER_HALF_GAP, COVER_THICKNESS, 0.0)
	_book_root.add_child(_right_pages_mesh)

	# Fita marcadora discreta na borda inferior (move-se com set_reading_progress)
	_bookmark_ribbon = MeshInstance3D.new()
	_bookmark_ribbon.name = "BookmarkRibbon"
	var ribbon_box: BoxMesh = BoxMesh.new()
	ribbon_box.size = Vector3(0.018, 0.003, 0.068)
	_bookmark_ribbon.mesh = ribbon_box
	_bookmark_ribbon.material_override = _ribbon_material
	_bookmark_ribbon.rotation = Vector3(0.0, deg_to_rad(10.0), 0.0)
	_book_root.add_child(_bookmark_ribbon)

	_left_pages_mesh = MeshInstance3D.new()
	_left_pages_mesh.name = "LeftPagesBlock"
	_left_pages_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_left_pages_mesh.position = Vector3(-PAGE_GUTTER_HALF_GAP, COVER_THICKNESS, 0.0)
	_left_pages_mesh.visible = false
	_book_root.add_child(_left_pages_mesh)

	_center_gutter_mesh = MeshInstance3D.new()
	_center_gutter_mesh.name = "CenterGutterMesh"
	_center_gutter_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_center_gutter_mesh.position = Vector3(0.0, COVER_THICKNESS, 0.0)
	_center_gutter_mesh.material_override = _center_gutter_material
	_center_gutter_mesh.visible = false
	_book_root.add_child(_center_gutter_mesh)

	# Pivô da folha flexível (FEAT-04) deformada por vertex shader
	_page_flip_pivot = Node3D.new()
	_page_flip_pivot.name = "PageFlipPivot"
	_page_flip_pivot.visible = false
	_book_root.add_child(_page_flip_pivot)

	_turning_leaf_mesh = MeshInstance3D.new()
	_turning_leaf_mesh.name = "TurningLeaf"
	_turning_leaf_mesh.material_override = _turning_leaf_material
	_turning_leaf_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_turning_leaf_mesh.position = Vector3.ZERO
	_page_flip_pivot.add_child(_turning_leaf_mesh)

	# Exemplar leve para animação de voo em arco (top_level)
	_transit_mesh = MeshInstance3D.new()
	_transit_mesh.name = "BookTransitVisual"
	_transit_mesh.top_level = true
	_transit_mesh.visible = false
	add_child(_transit_mesh)
	_cover_meshes.append(_transit_mesh)
