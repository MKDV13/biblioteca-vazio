class_name TaygetaArchitectureRig
extends Node3D

const EMERGE_DURATION_SEC: float = 0.85
const SUBMERGE_DURATION_SEC: float = 0.45
const MATERIAL_TEX_SIZE: int = 256
const WALL_TEX_SIZE: int = 512
const WALL_TEX_SEED: int = 42
const EXTRA_CULL_MARGIN: float = 8.0
const ABYSS_COLOR: Vector3 = Vector3(0.008, 0.008, 0.012)

const BOOKSHELF_DRUM_SHADER_CODE: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

uniform sampler2D wall_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform float lamp_factor : hint_range(0.0, 2.0) = 1.0;
uniform float tower_height = 36.5;
uniform float fade_start : hint_range(0.0, 1.0) = 0.42;
uniform vec3 abyss_color = vec3(0.008, 0.008, 0.012);

varying float v_world_y;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

void vertex() {
	v_world_y = max((MODEL_MATRIX * vec4(VERTEX, 1.0)).y, 0.0);
}

void fragment() {
	vec3 tex_col = texture(wall_texture, UV).rgb;
	float lf = clamp(lamp_factor, 0.0, 1.0);
	float h_norm = clamp(v_world_y / max(tower_height, 1.0), 0.0, 1.0);
	float abyss_fade = 1.0 - smoothstep(fade_start, 0.96, h_norm);
	float lower_falloff = mix(0.88, 0.66, smoothstep(0.0, 0.55, h_norm));
	vec3 tint = mix(vec3(0.18, 0.19, 0.24), vec3(1.18, 0.94, 0.70), lf);
	vec3 lit = tex_col * tint * (clamp(COLOR.r, 0.0, 1.0) * lower_falloff);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = max(mix(abyss_color, lit, abyss_fade) + vec3(dither), vec3(0.0));
}
"""

const STONE_SHELL_SHADER_CODE: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

uniform vec3 stone_lit_color : source_color = vec3(0.365, 0.295, 0.215);
uniform vec3 stone_dark_color : source_color = vec3(0.042, 0.041, 0.048);
uniform float lamp_factor : hint_range(0.0, 2.0) = 1.0;
uniform float tower_height = 36.5;
uniform float fade_start : hint_range(0.0, 1.0) = 0.42;
uniform vec3 abyss_color = vec3(0.008, 0.008, 0.012);

varying float v_world_y;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

void vertex() {
	v_world_y = max((MODEL_MATRIX * vec4(VERTEX, 1.0)).y, 0.0);
}

void fragment() {
	float ao = clamp(COLOR.r, 0.0, 1.0);
	float lf = clamp(lamp_factor, 0.0, 1.0);
	float h_norm = clamp(v_world_y / max(tower_height, 1.0), 0.0, 1.0);
	float abyss_fade = 1.0 - smoothstep(fade_start, 0.96, h_norm);
	float grain = 0.95 + 0.05 * sin(v_world_y * 7.5 + UV.x * 19.0);
	vec3 base_col = mix(stone_dark_color, stone_lit_color, lf);
	vec3 lit = base_col * (ao * grain);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = max(mix(abyss_color, lit, abyss_fade * smoothstep(0.02, 0.08, ao)) + vec3(dither), vec3(0.0));
}
"""

const BALUSTRADE_SHADER_CODE: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

uniform vec3 wood_lit_color : source_color = vec3(0.44, 0.31, 0.18);
uniform vec3 wood_dark_color : source_color = vec3(0.052, 0.044, 0.042);
uniform float lamp_factor : hint_range(0.0, 2.0) = 1.0;
uniform float tower_height = 36.5;
uniform float fade_start : hint_range(0.0, 1.0) = 0.42;
uniform vec3 abyss_color = vec3(0.008, 0.008, 0.012);

varying float v_world_y;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

void vertex() {
	v_world_y = max((MODEL_MATRIX * vec4(VERTEX, 1.0)).y, 0.0);
}

void fragment() {
	float ao = clamp(COLOR.r, 0.0, 1.0);
	float lf = clamp(lamp_factor, 0.0, 1.0);
	float h_norm = clamp(v_world_y / max(tower_height, 1.0), 0.0, 1.0);
	float abyss_fade = 1.0 - smoothstep(fade_start, 0.96, h_norm);
	vec3 base_col = mix(wood_dark_color, wood_lit_color, lf);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = max(mix(abyss_color, base_col * ao, abyss_fade) + vec3(dither), vec3(0.0));
}
"""

static var _drum_mesh_cache: Dictionary = {}
static var _stone_shell_mesh_cache: Dictionary = {}
static var _balustrade_mesh_cache: Dictionary = {}
static var _central_dais_mesh_cache: Dictionary = {}
static var _rings_mesh_cache: Dictionary = {}

static var _drum_shader: Shader = null
static var _stone_shell_shader: Shader = null
static var _balustrade_shader: Shader = null
static var _dais_stone_material: StandardMaterial3D = null
static var _fallback_material_factory: ProceduralMaterialFactory = null

var _material_factory: ProceduralMaterialFactory = null
var _nodes_built: bool = false

var _floor_root: Node3D = null
var _central_dais_stone_mesh: MeshInstance3D = null
var _central_dais_brass_mesh: MeshInstance3D = null
var _brass_rings_mesh: MeshInstance3D = null

var _rising_root: Node3D = null
var _bookshelf_drum_mesh: MeshInstance3D = null
var _stone_shell_mesh: MeshInstance3D = null
var _balustrades_mm: MultiMeshInstance3D = null

var _drum_material: ShaderMaterial = null
var _stone_shell_material: ShaderMaterial = null
var _balustrade_material: ShaderMaterial = null
var _dais_shadow_material: ShaderMaterial = null
var _dais_stone_instance_mat: StandardMaterial3D = null
var _dais_brass_instance_mat: StandardMaterial3D = null

var _current_tier_info: Dictionary = TaygetaArchitecture.compute_growth_tier(0, 0, TaygetaArchitecture.MODE_TIER_0)
var _current_tier: int = 0
var _open_ground_floor: bool = true
var _drum_start_floor: int = 1
var _emerged: bool = false
var _lamp_factor: float = 1.0
var _lamp_world_pos: Vector3 = Vector3(0.54, 1.34, 0.04)
var _last_synced_lamp_factor: float = -1.0
var _last_synced_tower_height: float = -1.0
var _last_synced_fade_start: float = -1.0
var _static_uniforms_synced: bool = false
var _active_tween: Tween = null
var _instance_counts: Dictionary = {
	"drum_floors": 0,
	"drum_segments": 0,
	"balustrade_rings": 0,
	"has_central_dais": 0,
	"brass_rings": 0,
	"pillars": 0,
	"galleries": 0,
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


func set_lamp_factor(factor: float) -> void:
	var safe_factor: float = 0.0 if (is_nan(factor) or is_inf(factor)) else clampf(factor, 0.0, 2.0)
	if _static_uniforms_synced and absf(safe_factor - _lamp_factor) <= 0.0005:
		return
	_lamp_factor = safe_factor
	if _nodes_built:
		_sync_shader_uniforms()


func get_lamp_factor() -> float:
	return _lamp_factor


func set_lamp_world_pos(world_pos: Vector3) -> void:
	var safe_pos: Vector3 = world_pos
	if (
		is_nan(safe_pos.x) or is_inf(safe_pos.x)
		or is_nan(safe_pos.y) or is_inf(safe_pos.y)
		or is_nan(safe_pos.z) or is_inf(safe_pos.z)
	):
		safe_pos = Vector3(0.54, 1.34, 0.04)
	if safe_pos.distance_squared_to(_lamp_world_pos) <= 0.000001:
		return
	_lamp_world_pos = safe_pos
	if _dais_shadow_material != null:
		_dais_shadow_material.set_shader_parameter("lamp_world_pos", _lamp_world_pos)


func get_lamp_world_pos() -> Vector3:
	return _lamp_world_pos


func get_dais_shadow_material() -> ShaderMaterial:
	return _dais_shadow_material


func get_current_tier() -> int:
	return _current_tier


func get_current_tier_info() -> Dictionary:
	return _current_tier_info.duplicate(true)


func is_ground_floor_open() -> bool:
	return _open_ground_floor


func get_drum_start_floor() -> int:
	return _drum_start_floor


func is_emerged() -> bool:
	return _emerged


func get_instance_counts() -> Dictionary:
	return _instance_counts.duplicate(true)


func get_total_triangle_count() -> int:
	if not _nodes_built:
		return 0
	var total: int = 0
	var mesh_nodes: Array[MeshInstance3D] = [
		_central_dais_stone_mesh,
		_central_dais_brass_mesh,
		_brass_rings_mesh,
		_bookshelf_drum_mesh,
		_stone_shell_mesh,
	]
	for node: MeshInstance3D in mesh_nodes:
		if node != null and node.mesh is ArrayMesh:
			total += ProceduralMeshBakery.get_triangle_count(node.mesh as ArrayMesh)
	if _balustrades_mm != null and _balustrades_mm.multimesh != null:
		var mm: MultiMesh = _balustrades_mm.multimesh
		if mm.mesh is ArrayMesh and mm.instance_count > 0:
			total += ProceduralMeshBakery.get_triangle_count(mm.mesh as ArrayMesh) * mm.instance_count
	return total


func get_render_node_count() -> int:
	if not _nodes_built:
		return 0
	var count: int = 0
	var mesh_nodes: Array[MeshInstance3D] = [
		_central_dais_stone_mesh,
		_central_dais_brass_mesh,
		_brass_rings_mesh,
		_bookshelf_drum_mesh,
		_stone_shell_mesh,
	]
	for node: MeshInstance3D in mesh_nodes:
		if node != null and node.mesh != null and node.visible:
			count += 1
	if (
		_balustrades_mm != null
		and _balustrades_mm.multimesh != null
		and _balustrades_mm.multimesh.mesh != null
		and _balustrades_mm.multimesh.instance_count > 0
		and _balustrades_mm.visible
	):
		count += 1
	return count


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
	_open_ground_floor = bool(_current_tier_info.get("open_ground_floor", _current_tier == 0))
	_drum_start_floor = 1 if _open_ground_floor else 0

	var drum_floors: int = int(_current_tier_info.get("drum_floors", 0))
	var drum_segments: int = int(_current_tier_info.get("drum_segments", TaygetaArchitecture.DRUM_SEGMENTS))
	var drum_radius: float = float(_current_tier_info.get("drum_radius", 0.0))
	var floor_height: float = float(_current_tier_info.get("floor_height", TaygetaArchitecture.FLOOR_HEIGHT))
	var has_dais: bool = bool(_current_tier_info.get("has_central_dais", false))
	var raw_rings: Variant = _current_tier_info.get("brass_ring_radii", PackedFloat32Array())
	var brass_rings: PackedFloat32Array = raw_rings as PackedFloat32Array if raw_rings is PackedFloat32Array else PackedFloat32Array()

	# 1. Pódio circular central (fixo no piso, iluminado pela OmniLight3D real)
	if has_dais:
		var dais_meshes: Dictionary = _get_central_dais_meshes(
			TaygetaArchitecture.CENTRAL_DAIS_INNER_RADIUS,
			TaygetaArchitecture.CENTRAL_DAIS_OUTER_RADIUS
		)
		_central_dais_stone_mesh.mesh = dais_meshes["stone_mesh"] as ArrayMesh
		_central_dais_stone_mesh.visible = true
		_central_dais_brass_mesh.mesh = dais_meshes["brass_mesh"] as ArrayMesh
		_central_dais_brass_mesh.visible = true
	else:
		_central_dais_stone_mesh.mesh = null
		_central_dais_stone_mesh.visible = false
		_central_dais_brass_mesh.mesh = null
		_central_dais_brass_mesh.visible = false

	# 2. Anéis concêntricos de latão no piso (1 draw call)
	if brass_rings.is_empty():
		_brass_rings_mesh.mesh = null
		_brass_rings_mesh.visible = false
	else:
		_brass_rings_mesh.mesh = _get_combined_rings_mesh(brass_rings)
		_brass_rings_mesh.visible = true

	# 3. Tambor cilíndrico contínuo de estantes + carcaça de pedra + balaustradas (MultiMesh)
	var upper_balustrade_count: int = 0
	if drum_floors > 0 and drum_radius > 0.0:
		var wall_tex: ImageTexture = ProceduralTextureBakery.create_taygeta_bookshelf_wall_texture(
			WALL_TEX_SIZE,
			seed_value if seed_value != 0 else WALL_TEX_SEED
		)
		if _drum_material != null:
			_drum_material.set_shader_parameter("wall_texture", wall_tex)

		if drum_floors > _drum_start_floor:
			_bookshelf_drum_mesh.mesh = _get_drum_mesh(
				drum_radius,
				floor_height,
				drum_floors,
				drum_segments,
				_drum_start_floor
			)
			_bookshelf_drum_mesh.visible = true
		else:
			_bookshelf_drum_mesh.mesh = null
			_bookshelf_drum_mesh.visible = false

		_stone_shell_mesh.mesh = _get_stone_shell_mesh(
			drum_radius,
			floor_height,
			drum_floors,
			drum_segments,
			TaygetaArchitecture.BALCONY_DECK_DEPTH,
			_open_ground_floor
		)
		_stone_shell_mesh.visible = true

		upper_balustrade_count = maxi(drum_floors - 1, 0)
		if upper_balustrade_count > 0:
			var bal_radius: float = drum_radius - TaygetaArchitecture.BALCONY_DECK_DEPTH
			var bal_mesh: ArrayMesh = _get_balustrade_mesh(bal_radius, drum_segments)
			var bal_transforms: Array[Transform3D] = []
			for lv: int in range(1, drum_floors):
				var bal_y: float = float(lv) * floor_height
				if _open_ground_floor and lv == 1:
					bal_y = maxf(bal_y - 0.24, 3.55) + 0.24
				bal_transforms.append(Transform3D(Basis.IDENTITY, Vector3(0.0, bal_y, 0.0)))
			_populate_white_multimesh(_balustrades_mm, bal_mesh, bal_transforms)
		else:
			_clear_multimesh(_balustrades_mm)
	else:
		_bookshelf_drum_mesh.mesh = null
		_bookshelf_drum_mesh.visible = false
		_stone_shell_mesh.mesh = null
		_stone_shell_mesh.visible = false
		_clear_multimesh(_balustrades_mm)

	_instance_counts = {
		"drum_floors": drum_floors,
		"drum_segments": drum_segments if drum_floors > 0 else 0,
		"balustrade_rings": upper_balustrade_count,
		"has_central_dais": 1 if has_dais else 0,
		"brass_rings": brass_rings.size(),
		"pillars": drum_segments if drum_floors > 0 else 0,
		"galleries": upper_balustrade_count,
	}

	_sync_shader_uniforms()
	set_emerged(emerged, animated)


func set_emerged(emerged: bool, animated: bool = true) -> void:
	_ensure_nodes()
	_emerged = emerged
	_kill_tween()

	var target_y: float = 0.0 if emerged else _get_submerged_y()
	var has_structure: bool = _current_tier > 0 and int(_current_tier_info.get("drum_floors", 0)) > 0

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
	var h: float = float(_current_tier_info.get("drum_floors", 0)) * float(_current_tier_info.get("floor_height", TaygetaArchitecture.FLOOR_HEIGHT))
	return -(maxf(h, 12.0) + 2.0)


func _kill_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _can_run_tween() -> bool:
	return is_inside_tree() and DisplayServer.get_name() != "headless"


func _resolve_fade_start(tier: int) -> float:
	if tier <= 1:
		return 0.72
	if tier == 2:
		return 0.52
	return 0.42


func _sync_shader_uniforms() -> void:
	var floors: int = maxi(int(_current_tier_info.get("drum_floors", 1)), 1)
	var floor_h: float = float(_current_tier_info.get("floor_height", TaygetaArchitecture.FLOOR_HEIGHT))
	var tower_h: float = maxf(float(floors) * floor_h, 1.0)
	var fade_start: float = _resolve_fade_start(_current_tier)

	var need_static: bool = not _static_uniforms_synced
	var need_tower_h: bool = need_static or absf(tower_h - _last_synced_tower_height) > 0.0005
	var need_fade: bool = need_static or absf(fade_start - _last_synced_fade_start) > 0.0005
	var need_lamp: bool = need_static or absf(_lamp_factor - _last_synced_lamp_factor) > 0.0005

	if need_static or need_tower_h or need_fade or need_lamp:
		for mat: ShaderMaterial in [_drum_material, _stone_shell_material, _balustrade_material]:
			if mat == null:
				continue
			if need_lamp:
				mat.set_shader_parameter("lamp_factor", _lamp_factor)
			if need_tower_h:
				mat.set_shader_parameter("tower_height", tower_h)
			if need_fade:
				mat.set_shader_parameter("fade_start", fade_start)
			if need_static:
				mat.set_shader_parameter("abyss_color", ABYSS_COLOR)

	if _dais_shadow_material != null:
		if need_static:
			_dais_shadow_material.set_shader_parameter("lamp_world_pos", _lamp_world_pos)
		if need_lamp:
			_dais_shadow_material.set_shader_parameter("lamp_lit_factor", clampf(_lamp_factor, 0.0, 1.0))

	_last_synced_lamp_factor = _lamp_factor
	_last_synced_tower_height = tower_h
	_last_synced_fade_start = fade_start
	_static_uniforms_synced = true


func _ensure_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	_floor_root = Node3D.new()
	_floor_root.name = "FloorArchitectureRoot"
	add_child(_floor_root)

	_central_dais_stone_mesh = _create_mesh_node("CentralDaisStone")
	_central_dais_brass_mesh = _create_mesh_node("CentralDaisBrass")
	_brass_rings_mesh = _create_mesh_node("ConcentricBrassRingsMesh")
	_floor_root.add_child(_central_dais_stone_mesh)
	_floor_root.add_child(_central_dais_brass_mesh)
	_floor_root.add_child(_brass_rings_mesh)

	_rising_root = Node3D.new()
	_rising_root.name = "RisingArchitectureRoot"
	_rising_root.visible = false
	add_child(_rising_root)

	_bookshelf_drum_mesh = _create_mesh_node("BookshelfDrum")
	_stone_shell_mesh = _create_mesh_node("StoneShell")
	_balustrades_mm = _create_multimesh_node("BalustradesMultiMesh")
	_rising_root.add_child(_bookshelf_drum_mesh)
	_rising_root.add_child(_stone_shell_mesh)
	_rising_root.add_child(_balustrades_mm)

	_ensure_shader_materials()
	_apply_materials()
	_sync_shader_uniforms()


func _create_mesh_node(node_name: String) -> MeshInstance3D:
	var inst: MeshInstance3D = MeshInstance3D.new()
	inst.name = node_name
	inst.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	inst.extra_cull_margin = EXTRA_CULL_MARGIN
	inst.visible = false
	return inst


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


func _ensure_shader_materials() -> void:
	if _drum_shader == null:
		_drum_shader = Shader.new()
		_drum_shader.code = BOOKSHELF_DRUM_SHADER_CODE
	if _stone_shell_shader == null:
		_stone_shell_shader = Shader.new()
		_stone_shell_shader.code = STONE_SHELL_SHADER_CODE
	if _balustrade_shader == null:
		_balustrade_shader = Shader.new()
		_balustrade_shader.code = BALUSTRADE_SHADER_CODE

	if _drum_material == null:
		_drum_material = ShaderMaterial.new()
		_drum_material.shader = _drum_shader
	if _stone_shell_material == null:
		_stone_shell_material = ShaderMaterial.new()
		_stone_shell_material.shader = _stone_shell_shader
	if _balustrade_material == null:
		_balustrade_material = ShaderMaterial.new()
		_balustrade_material.shader = _balustrade_shader


func _apply_materials() -> void:
	_ensure_shader_materials()
	var factory: ProceduralMaterialFactory = _get_factory()
	var brass_mat: StandardMaterial3D = factory.get_lamp_metal_material(MATERIAL_TEX_SIZE)
	var dais_mat: StandardMaterial3D = _get_dais_stone_material()

	if _dais_shadow_material == null:
		_dais_shadow_material = factory.get_desk_shadow_multiply_pass_material().duplicate() as ShaderMaterial
		_static_uniforms_synced = false
	if _dais_stone_instance_mat == null:
		_dais_stone_instance_mat = dais_mat.duplicate() as StandardMaterial3D
		_dais_stone_instance_mat.next_pass = _dais_shadow_material
	_dais_brass_instance_mat = brass_mat.duplicate() as StandardMaterial3D
	_dais_brass_instance_mat.next_pass = _dais_shadow_material

	_central_dais_stone_mesh.material_override = _dais_stone_instance_mat
	_central_dais_brass_mesh.material_override = _dais_brass_instance_mat
	_brass_rings_mesh.material_override = brass_mat
	_bookshelf_drum_mesh.material_override = _drum_material
	_stone_shell_mesh.material_override = _stone_shell_material
	_balustrades_mm.material_override = _balustrade_material


static func _get_dais_stone_material() -> StandardMaterial3D:
	if _dais_stone_material == null:
		var mat: StandardMaterial3D = StandardMaterial3D.new()
		mat.albedo_color = Color(0.19, 0.17, 0.145, 1.0)
		mat.roughness = 0.88
		mat.metallic = 0.0
		mat.metallic_specular = 0.14
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = false
		_dais_stone_material = mat
	return _dais_stone_material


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


static func _get_drum_mesh(
	radius: float,
	floor_height: float,
	floor_count: int,
	segments: int,
	start_floor: int = 0
) -> ArrayMesh:
	var key: String = "%.2f:%.2f:%d:%d:%d" % [radius, floor_height, floor_count, segments, start_floor]
	if not _drum_mesh_cache.has(key):
		_drum_mesh_cache[key] = ProceduralMeshBakery.build_taygeta_bookshelf_drum_mesh(
			radius,
			floor_height,
			floor_count,
			segments,
			start_floor
		)
	return _drum_mesh_cache[key] as ArrayMesh


static func _get_stone_shell_mesh(
	radius: float,
	floor_height: float,
	floor_count: int,
	segments: int,
	deck_depth: float,
	open_ground_floor: bool = false
) -> ArrayMesh:
	var key: String = "%.2f:%.2f:%d:%d:%.2f:%d" % [radius, floor_height, floor_count, segments, deck_depth, 1 if open_ground_floor else 0]
	if not _stone_shell_mesh_cache.has(key):
		_stone_shell_mesh_cache[key] = ProceduralMeshBakery.build_taygeta_stone_shell_mesh(
			radius,
			floor_height,
			floor_count,
			segments,
			deck_depth,
			open_ground_floor
		)
	return _stone_shell_mesh_cache[key] as ArrayMesh


static func _get_balustrade_mesh(
	inner_radius: float,
	segments: int
) -> ArrayMesh:
	var key: String = "%.2f:%d" % [inner_radius, segments]
	if not _balustrade_mesh_cache.has(key):
		_balustrade_mesh_cache[key] = ProceduralMeshBakery.build_taygeta_balustrade_ring_mesh(
			inner_radius,
			segments,
			0.94,
			3
		)
	return _balustrade_mesh_cache[key] as ArrayMesh


static func _get_central_dais_meshes(
	inner_radius: float,
	outer_radius: float
) -> Dictionary:
	var key: String = "%.2f:%.2f" % [inner_radius, outer_radius]
	if not _central_dais_mesh_cache.has(key):
		_central_dais_mesh_cache[key] = ProceduralMeshBakery.build_taygeta_central_dais_mesh(
			inner_radius,
			outer_radius
		)
	return _central_dais_mesh_cache[key] as Dictionary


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
