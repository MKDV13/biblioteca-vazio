class_name MengerSpongeRig
extends Node3D

const FOG_COLOR: Vector3 = Vector3(0.008, 0.008, 0.012)
const BEACON_HIT_CENTER_OFFSET: Vector3 = Vector3(0.0, 0.72, 0.0)
const BEACON_HIT_RADIUS: float = 0.65
const RELIC_HIT_CENTER_OFFSET: Vector3 = Vector3(0.0, 0.90, 0.0)
const RELIC_HIT_RADIUS: float = 0.62
const PEDESTAL_NOTE_CENTER: Vector3 = Vector3(0.0, 0.21, 0.30)
const PEDESTAL_NOTE_SIZE: Vector2 = Vector2(0.22, 0.17)
const PEDESTAL_NOTE_THICKNESS: float = 0.008
const PEDESTAL_NOTE_LABEL_OFFSET: float = 0.0007
const PEDESTAL_NOTE_LABEL_MARGIN_X: float = 0.012
const PEDESTAL_NOTE_LABEL_FONT_SIZE: int = 18
const PEDESTAL_NOTE_LABEL_LINE_SPACING: float = 2.5
const PEDESTAL_NOTE_LABEL_BASE_PX: float = 0.00026
const PEDESTAL_NOTE_LABEL_MIN_PX: float = 0.00009
const PEDESTAL_NOTE_INK_COLOR: Color = Color(0.15, 0.10, 0.06, 0.88)

const PULSE_DURATION_SEC: float = 1.65
const ANOMALY_TRANSITION_SEC: float = 0.15
const PILLAR_SKEW_RAD: float = 0.0610865238 # ~3.5 graus
const PILLAR_SKEW_OFFSET: Vector3 = Vector3(0.06, 0.0, 0.06)

const SPONGE_SHADER_CODE: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

uniform vec3 player_world_pos = vec3(0.0, -2.85, 0.0);
uniform vec3 beacon_world_pos = vec3(0.0, -4.5, -10.5);
uniform vec3 fog_color = vec3(0.008, 0.008, 0.012);
uniform float u_beacon_glow_strength = 1.0;
uniform float u_slate_inversion = 0.0;
uniform float u_dead_glow = 0.0;
uniform vec3 u_pulse_origin = vec3(0.0);
uniform float u_pulse_radius = 0.0;
uniform float u_pulse_strength = 0.0;
uniform float u_loupe_highlight = 0.0;
uniform float u_pulse_anomalous = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

float hash21(vec2 p) {
	p = fract(p * vec2(123.34, 456.21));
	p += dot(p, p + 45.32);
	return fract(p.x * p.y);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 view_dir = normalize(player_world_pos - v_world_pos);
	float ndv = clamp(dot(n, view_dir), 0.0, 1.0);
	float h_from_floor = v_world_pos.y + 4.5;

	// Grade estrutural dos blocos de 3.0 m para AO sutil nas quinas.
	vec3 cell_uv = abs(fract(v_world_pos / 3.0 + vec3(0.5)) - vec3(0.5));
	float corner_ao = 1.0;
	if (n.y > 0.7) {
		float edge_x = smoothstep(0.0, 0.14, cell_uv.x);
		float edge_z = smoothstep(0.0, 0.14, cell_uv.z);
		corner_ao = mix(0.76, 1.0, min(edge_x, edge_z));
	} else if (n.y < -0.7) {
		corner_ao = mix(0.72, 1.0, min(smoothstep(0.0, 0.16, cell_uv.x), smoothstep(0.0, 0.16, cell_uv.z)));
	} else {
		float horiz = abs(n.x) > 0.5 ? cell_uv.z : cell_uv.x;
		corner_ao = mix(0.74, 1.0, min(smoothstep(0.0, 0.14, horiz), smoothstep(0.0, 0.14, cell_uv.y)));
	}

	float micro_grain = 0.94 + 0.06 * sin(v_world_pos.x * 5.7 + v_world_pos.y * 7.3 + v_world_pos.z * 6.1);
	float seam_mask = 1.0;
	vec3 surface_base = vec3(0.13, 0.125, 0.118);

	if (n.y > 0.7) {
		// Piso: lajes de ardosia escura (1.5 m x 1.5 m) com juntas finas e leve brilho rasante.
		vec2 inv_shift = vec2(0.37, 0.19) * u_slate_inversion;
		vec2 tile_coord = (v_world_pos.xz + inv_shift) / 1.5;
		float row_idx = floor(tile_coord.y);
		tile_coord.x += mod(row_idx, 2.0) * 0.5;
		vec2 tile_id = floor(tile_coord);
		vec2 tile_f = abs(fract(tile_coord) - vec2(0.5));
		float seam_d = min(0.5 - tile_f.x, 0.5 - tile_f.y);
		float tile_seam = smoothstep(0.012, 0.038, seam_d);
		seam_mask = tile_seam;
		float tile_var = 0.88 + 0.22 * hash21(tile_id);
		vec3 normal_slate = vec3(0.088, 0.090, 0.096) * tile_var;
		vec3 anomaly_slate = vec3(0.068, 0.095, 0.132) * (1.18 - 0.34 * tile_var);
		vec3 slate_col = mix(normal_slate, anomaly_slate, u_slate_inversion);
		float seam_tone = mix(0.42, 1.0, tile_seam);
		float inv_seam = mix(seam_tone, mix(1.45, 0.82, tile_seam), u_slate_inversion);
		float inv_ndv = 1.0 - ndv;
		float grazing = (inv_ndv * inv_ndv * inv_ndv) * 0.065;
		surface_base = slate_col * inv_seam * micro_grain + vec3(grazing * mix(0.85, 1.15, u_slate_inversion));
	} else if (n.y < -0.7) {
		// Teto: paineis/caixotoes rebaixados mais escuros.
		vec2 c_uv = abs(fract(v_world_pos.xz / 3.0) - vec2(0.5));
		float frame_d = max(c_uv.x, c_uv.y);
		float coffer_rib = smoothstep(0.37, 0.42, frame_d);
		float inner_bevel = smoothstep(0.28, 0.35, frame_d) * (1.0 - coffer_rib);
		float ceiling_seam = 1.0 - smoothstep(0.46, 0.50, frame_d);
		seam_mask = mix(0.55, 1.0, ceiling_seam);
		vec3 panel_col = vec3(0.064, 0.062, 0.060);
		vec3 rib_col = vec3(0.098, 0.094, 0.088);
		surface_base = mix(panel_col, rib_col, coffer_rib * 0.9 + inner_bevel * 0.35) * micro_grain;
	} else {
		// Paredes: silharia de pedra fosca + rodape escuro + friso/cornija perto do teto.
		float u_wall = abs(n.x) > 0.5 ? v_world_pos.z : v_world_pos.x;
		float row_h = 0.75;
		float row_id = floor((h_from_floor + 0.001) / row_h);
		vec2 block_uv = vec2((u_wall + mod(row_id, 2.0) * 0.75) / 1.5, h_from_floor / row_h);
		vec2 b_id = floor(block_uv);
		vec2 b_f = abs(fract(block_uv) - vec2(0.5));
		float b_seam = smoothstep(0.015, 0.045, min(0.5 - b_f.x, 0.5 - b_f.y));
		seam_mask = b_seam;
		float b_var = 0.90 + 0.16 * hash21(b_id);
		float dir_shade = 0.80 + 0.20 * max(n.z, -n.x * 0.5);
		vec3 ashlar = vec3(0.145, 0.138, 0.128) * b_var * dir_shade * mix(0.58, 1.0, b_seam);

		// Rodape escuro junto a FLOOR_Y = -4.5 (afetado por u_slate_inversion).
		if (h_from_floor < 0.65) {
			float baseboard = 1.0 - smoothstep(0.36, 0.44, h_from_floor);
			vec3 bb_normal = vec3(0.058, 0.056, 0.054);
			vec3 bb_anom = vec3(0.055, 0.088, 0.124);
			vec3 bb_col = mix(bb_normal, bb_anom, u_slate_inversion);
			float bb_d = (h_from_floor - 0.41) * 26.0;
			float bb_lip = exp(-(bb_d * bb_d)) * 0.04;
			ashlar = mix(ashlar, bb_col + vec3(bb_lip), baseboard);
		} else if (h_from_floor > 8.0) {
			// Friso/cornija perto do teto (FLOOR_Y + 9.0).
			float cornice = smoothstep(8.42, 8.55, h_from_floor);
			float fr_d = (h_from_floor - 8.32) * 18.0;
			float frieze_band = exp(-(fr_d * fr_d)) * 0.045;
			vec3 cornice_col = vec3(0.105, 0.098, 0.088) * dir_shade;
			ashlar = mix(ashlar, cornice_col, cornice) + vec3(frieze_band);
		}

		surface_base = ashlar * micro_grain;
	}

	surface_base *= corner_ao;

	// Iluminacao quente analitica (N.L + atenuacao radial) da lanterna ou nicho.
	vec3 lit = surface_base;
	if (u_beacon_glow_strength > 0.001) {
		vec3 light_pos = beacon_world_pos + vec3(0.0, 0.88, 0.0);
		vec3 to_light = light_pos - v_world_pos;
		float d_beacon = length(to_light);
		vec3 light_dir = to_light / max(d_beacon, 0.0001);
		float ndl = max(dot(n, light_dir), 0.0);
		float beacon_glow = exp(-d_beacon * 0.21) * (0.28 + 0.72 * ndl) * 0.62 * u_beacon_glow_strength;
		lit += vec3(0.96, 0.66, 0.34) * beacon_glow;

		// Sombra de contato suave no chao sob beacon_world_pos.
		if (n.y > 0.7) {
			float d_base_xz = length(v_world_pos.xz - beacon_world_pos.xz);
			float contact = smoothstep(0.18, 0.75, d_base_xz);
			lit *= mix(1.0, mix(0.42, 1.0, contact), clamp(u_beacon_glow_strength, 0.0, 1.0));
		}
	}

	// Anomalia de claridade difusa morta sem fonte fisica.
	if (u_dead_glow > 0.001) {
		lit += vec3(0.13, 0.16, 0.19) * u_dead_glow * (0.55 + 0.45 * abs(n.y));
	}

	// Faixa luminosa em anel do pulso acustico [F].
	if (u_pulse_strength > 0.001) {
		float d_pulse = length(v_world_pos - u_pulse_origin);
		float pulse_d = (d_pulse - u_pulse_radius) * 1.65;
		float ring = exp(-(pulse_d * pulse_d)) * u_pulse_strength;
		float seam_edge = 1.0 - seam_mask;
		float wall_seam_boost = mix(0.28 + 0.72 * seam_edge, 0.18 + 1.65 * seam_edge, u_loupe_highlight);
		vec3 base_pulse_col = mix(vec3(0.58, 0.74, 0.86), vec3(0.96, 0.74, 0.32), u_loupe_highlight);
		vec3 pulse_col = mix(base_pulse_col, vec3(0.42, 0.68, 0.94), clamp(u_pulse_anomalous, 0.0, 1.0));
		lit += pulse_col * ring * wall_seam_boost * 0.72;
		if (u_pulse_anomalous > 0.01) {
			float echo_d = (d_pulse - max(u_pulse_radius - 1.35, 0.0)) * 2.1;
			float echo_ring = exp(-(echo_d * echo_d)) * u_pulse_strength * 0.42 * u_pulse_anomalous;
			lit += vec3(0.36, 0.58, 0.88) * echo_ring * (0.45 + 0.55 * seam_edge);
		}
		if (u_loupe_highlight > 0.5 && d_pulse < u_pulse_radius) {
			float trail = exp(-(u_pulse_radius - d_pulse) * 0.28) * u_pulse_strength;
			lit += vec3(0.88, 0.66, 0.26) * seam_edge * trail * 0.28;
		}
	}

	float d_player = length(v_world_pos - player_world_pos);
	float fog_t = smoothstep(9.0, 24.0, d_player);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = max(mix(lit, fog_color, fog_t) + vec3(dither), vec3(0.0));
}
"""

const BEACON_SHADER_CODE: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

uniform vec3 player_world_pos = vec3(0.0, -2.85, 0.0);
uniform vec3 fog_color = vec3(0.008, 0.008, 0.012);
uniform float u_beacon_mode = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying float v_mat_id;
varying vec2 v_material_uv;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

void vertex() {
	v_mat_id = UV.x;
	v_material_uv = UV;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	vec3 view_dir = normalize(player_world_pos - v_world_pos);
	float ndv = clamp(dot(n, view_dir), 0.0, 1.0);
	float dir_light = 0.62 + 0.38 * max(dot(n, normalize(vec3(0.35, 0.85, 0.42))), 0.0);

	vec3 col;
	if (v_mat_id < 0.25) {
		// Pedra fosca do pedestal / nicho.
		col = vec3(0.16, 0.15, 0.14) * dir_light;
	} else if (v_mat_id < 0.75) {
		// Latao quente envelhecido da moldura / filetes / selo.
		float rim = pow(1.0 - ndv, 2.5) * 0.28;
		col = vec3(0.54, 0.40, 0.20) * (0.72 + 0.48 * dir_light) + vec3(0.32, 0.24, 0.12) * rim;
	} else if (v_mat_id < 0.9) {
		// Papel creme legivel, com filete de luz suave sincronizado com a lanterna.
		vec3 paper = vec3(0.91, 0.81, 0.62) * (0.84 + 0.16 * dir_light);
		float row_phase = fract(v_material_uv.y * 5.0);
		float ruled_line = 1.0 - smoothstep(0.465, 0.49, abs(row_phase - 0.5));
		float edge = 1.0 - smoothstep(0.0, 0.10, min(v_material_uv.y, 1.0 - v_material_uv.y));
		float lantern_pulse = 0.5 + 0.5 * sin(TIME * 2.4);
		col = mix(paper, vec3(0.36, 0.28, 0.17), ruled_line * 0.22);
		col += vec3(0.16, 0.095, 0.035) * edge * (0.20 + 0.18 * lantern_pulse);
	} else {
		// Nucleo iluminado: lanterna quente pulsante vs. artefato ambar discreto.
		if (u_beacon_mode < 0.5) {
			float pulse = 0.88 + 0.12 * sin(TIME * 2.4);
			float core = 0.78 + 0.22 * ndv;
			col = vec3(0.99, 0.76, 0.42) * pulse * core;
		} else {
			float subtle = 0.84 + 0.16 * sin(TIME * 1.9);
			col = vec3(0.84, 0.58, 0.24) * subtle * (0.68 + 0.32 * dir_light);
		}
	}

	float d_player = length(v_world_pos - player_world_pos);
	float fog_t = smoothstep(18.0, 32.0, d_player);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = max(mix(col, fog_color, fog_t) + vec3(dither), vec3(0.0));
}
"""

static var _sponge_shader: Shader = null
static var _beacon_shader: Shader = null
static var _pedestal_note_font: SystemFont = null

var _nodes_built: bool = false
var _active: bool = false
var _sponge_mm: MultiMeshInstance3D = null
var _beacon_mesh: MeshInstance3D = null
var _pedestal_note_labels_root: Node3D = null
var _pedestal_note_top_label: Label3D = null
var _pedestal_note_bottom_label: Label3D = null
var _last_note_locale: String = ""
var _floor_bridge_mesh: MeshInstance3D = null
var _lantern_mesh_with_letter: ArrayMesh = null
var _lantern_mesh_clean: ArrayMesh = null
var _relic_niche_mesh: ArrayMesh = null
var _lantern_with_letter_tri_count: int = 0
var _lantern_clean_tri_count: int = 0
var _relic_niche_tri_count: int = 0
var _sponge_material: ShaderMaterial = null
var _beacon_material: ShaderMaterial = null
var _instance_count: int = 0
var _beacon_triangle_count: int = 0
var _canonical_transforms: Array[Transform3D] = []
var _skewed_instance_index: int = -1
var _beacon_mode_is_relic: bool = false
var _pedestal_letter_visible: bool = true
var _pulse_active: bool = false
var _pulse_origin: Vector3 = Vector3.ZERO
var _pulse_radius: float = 0.0
var _pulse_max_radius: float = 18.0
var _pulse_strength: float = 0.0
var _pulse_elapsed: float = 0.0
var _pulse_highlight_seams: bool = false
var _slate_inversion_current: float = 0.0
var _slate_inversion_target: float = 0.0
var _dead_glow_current: float = 0.0
var _dead_glow_target: float = 0.0
var _last_sponge_focus_pos: Vector3 = Vector3(INF, INF, INF)
var _last_beacon_focus_pos: Vector3 = Vector3(INF, INF, INF)


func _ready() -> void:
	_ensure_nodes()
	visible = _active


func _ensure_nodes() -> void:
	if _nodes_built:
		return
	_nodes_built = true

	if _sponge_shader == null:
		_sponge_shader = Shader.new()
		_sponge_shader.code = SPONGE_SHADER_CODE
	if _beacon_shader == null:
		_beacon_shader = Shader.new()
		_beacon_shader.code = BEACON_SHADER_CODE

	var beacon_local_pos: Vector3 = MengerSpongeMath.get_return_beacon_position()

	_sponge_material = ShaderMaterial.new()
	_sponge_material.shader = _sponge_shader
	_sponge_material.set_shader_parameter(
		"player_world_pos",
		MengerSpongeMath.get_spawn_position() + Vector3(0.0, MengerSpongeMath.PLAYER_EYE_HEIGHT, 0.0)
	)
	_sponge_material.set_shader_parameter("beacon_world_pos", beacon_local_pos)
	_sponge_material.set_shader_parameter("fog_color", FOG_COLOR)
	_sponge_material.set_shader_parameter("u_beacon_glow_strength", 1.0)
	_sponge_material.set_shader_parameter("u_slate_inversion", 0.0)
	_sponge_material.set_shader_parameter("u_dead_glow", 0.0)
	_sponge_material.set_shader_parameter("u_pulse_origin", Vector3.ZERO)
	_sponge_material.set_shader_parameter("u_pulse_radius", 0.0)
	_sponge_material.set_shader_parameter("u_pulse_strength", 0.0)
	_sponge_material.set_shader_parameter("u_loupe_highlight", 0.0)
	_sponge_material.set_shader_parameter("u_pulse_anomalous", 0.0)

	_beacon_material = ShaderMaterial.new()
	_beacon_material.shader = _beacon_shader
	_beacon_material.set_shader_parameter(
		"player_world_pos",
		MengerSpongeMath.get_spawn_position() + Vector3(0.0, MengerSpongeMath.PLAYER_EYE_HEIGHT, 0.0)
	)
	_beacon_material.set_shader_parameter("fog_color", FOG_COLOR)
	_beacon_material.set_shader_parameter("u_beacon_mode", 0.0)

	var transforms: Array[Transform3D] = MengerSpongeMath.build_render_instance_transforms(true)
	_canonical_transforms = transforms.duplicate()
	_instance_count = transforms.size()
	_skewed_instance_index = -1

	var unit_box: BoxMesh = BoxMesh.new()
	unit_box.size = Vector3.ONE

	var mm: MultiMesh = MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_colors = false
	mm.mesh = unit_box
	mm.instance_count = _instance_count
	for idx: int in range(_instance_count):
		mm.set_instance_transform(idx, transforms[idx])

	_sponge_mm = MultiMeshInstance3D.new()
	_sponge_mm.name = "SpongeMultiMesh"
	_sponge_mm.multimesh = mm
	_sponge_mm.material_override = _sponge_material
	_sponge_mm.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_sponge_mm.extra_cull_margin = 32.0
	add_child(_sponge_mm)

	_lantern_mesh_with_letter = _build_lantern_mesh(true)
	_lantern_mesh_clean = _build_lantern_mesh(false)
	_lantern_with_letter_tri_count = _count_array_mesh_triangles(_lantern_mesh_with_letter)
	_lantern_clean_tri_count = _count_array_mesh_triangles(_lantern_mesh_clean)
	_relic_niche_mesh = _build_relic_niche_mesh()
	_relic_niche_tri_count = _count_array_mesh_triangles(_relic_niche_mesh)

	_beacon_triangle_count = _lantern_with_letter_tri_count
	_beacon_mode_is_relic = false
	_beacon_mesh = MeshInstance3D.new()
	_beacon_mesh.name = "ReturnBeaconMesh"
	_beacon_mesh.mesh = _lantern_mesh_with_letter
	_beacon_mesh.material_override = _beacon_material
	_beacon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_mesh.position = beacon_local_pos
	_beacon_mesh.rotation = Vector3.ZERO
	_beacon_mesh.visible = true
	add_child(_beacon_mesh)

	_pedestal_note_labels_root = Node3D.new()
	_pedestal_note_labels_root.name = "PedestalNoteLabelsRoot"
	_pedestal_note_labels_root.transform = Transform3D(_get_pedestal_note_basis(), PEDESTAL_NOTE_CENTER)
	_beacon_mesh.add_child(_pedestal_note_labels_root)

	var note_usable_w: float = PEDESTAL_NOTE_SIZE.x - 2.0 * PEDESTAL_NOTE_LABEL_MARGIN_X
	_pedestal_note_top_label = _create_pedestal_note_label("PedestalNoteTopLabel")
	_pedestal_note_top_label.position = Vector3(-note_usable_w * 0.5, 0.078, PEDESTAL_NOTE_LABEL_OFFSET)
	_pedestal_note_labels_root.add_child(_pedestal_note_top_label)

	_pedestal_note_bottom_label = _create_pedestal_note_label("PedestalNoteBottomLabel")
	_pedestal_note_bottom_label.position = Vector3(-note_usable_w * 0.5, -0.008, PEDESTAL_NOTE_LABEL_OFFSET)
	_pedestal_note_labels_root.add_child(_pedestal_note_bottom_label)

	_sync_pedestal_note_labels_visibility()
	refresh_localization(true)

	var bridge_plane: PlaneMesh = PlaneMesh.new()
	bridge_plane.size = Vector2(54.0, 54.0)
	bridge_plane.subdivide_width = 0
	bridge_plane.subdivide_depth = 0
	_floor_bridge_mesh = MeshInstance3D.new()
	_floor_bridge_mesh.name = "FloorBridgeMesh"
	_floor_bridge_mesh.mesh = bridge_plane
	_floor_bridge_mesh.material_override = _sponge_material
	_floor_bridge_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_floor_bridge_mesh.position = Vector3(0.0, MengerSpongeMath.FLOOR_Y - 0.01, 0.0)
	add_child(_floor_bridge_mesh)

	visible = _active


static func _count_array_mesh_triangles(mesh: ArrayMesh) -> int:
	if mesh == null or mesh.get_surface_count() <= 0:
		return 0
	var arrays: Array = mesh.surface_get_arrays(0)
	if arrays.size() <= Mesh.ARRAY_VERTEX:
		return 0
	var verts_var: Variant = arrays[Mesh.ARRAY_VERTEX]
	if verts_var is PackedVector3Array:
		return (verts_var as PackedVector3Array).size() / 3
	return 0


func _build_lantern_mesh(include_letter: bool) -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Pedestal escalonado em pedra fosca (mat_id = 0.0).
	_append_octagonal_frustum_to_surface(st, 0.00, 0.14, 0.38, 0.34, 0.0)
	_append_octagonal_frustum_to_surface(st, 0.14, 0.56, 0.24, 0.19, 0.0)
	_append_octagonal_frustum_to_surface(st, 0.56, 0.66, 0.28, 0.26, 0.0)
	# Base/colar da gaiola em latao quente (mat_id = 0.5).
	_append_octagonal_frustum_to_surface(st, 0.66, 0.72, 0.24, 0.20, 0.5)
	# Nucleo de vidro fosco iluminado (mat_id = 1.0).
	_append_octagonal_frustum_to_surface(st, 0.72, 1.06, 0.15, 0.15, 1.0)
	# Tampa / cobertura conica em latao quente (mat_id = 0.5).
	_append_octagonal_frustum_to_surface(st, 1.06, 1.24, 0.24, 0.05, 0.5)
	# Quatro montantes finos de latao ao redor do vidro (4 * 12 = 48 tris).
	var strut_offset: float = 0.115
	var strut_center_y: float = 0.86
	var strut_height: float = 0.43
	_append_box_to_surface(st, Vector3(strut_offset, strut_center_y, strut_offset), Vector3(0.032, strut_height, 0.032), 0.5)
	_append_box_to_surface(st, Vector3(-strut_offset, strut_center_y, strut_offset), Vector3(0.032, strut_height, 0.032), 0.5)
	_append_box_to_surface(st, Vector3(strut_offset, strut_center_y, -strut_offset), Vector3(0.032, strut_height, 0.032), 0.5)
	_append_box_to_surface(st, Vector3(-strut_offset, strut_center_y, -strut_offset), Vector3(0.032, strut_height, 0.032), 0.5)
	if include_letter:
		_append_pedestal_note_to_surface(st)
		_append_pedestal_tuning_fork_to_surface(st)
	return st.commit()


func _get_pedestal_note_basis() -> Basis:
	var x_axis: Vector3 = Vector3.RIGHT
	var y_axis: Vector3 = Vector3(0.0, 0.9063078, -0.4226183)
	var z_axis: Vector3 = x_axis.cross(y_axis).normalized()
	return Basis(x_axis, y_axis, z_axis)


func _append_pedestal_note_to_surface(st: SurfaceTool) -> void:
	var note_basis: Basis = _get_pedestal_note_basis()
	var half_size: Vector2 = PEDESTAL_NOTE_SIZE * 0.5
	var a: Vector3 = PEDESTAL_NOTE_CENTER + note_basis * Vector3(-half_size.x, -half_size.y, 0.0)
	var b: Vector3 = PEDESTAL_NOTE_CENTER + note_basis * Vector3(half_size.x, -half_size.y, 0.0)
	var c: Vector3 = PEDESTAL_NOTE_CENTER + note_basis * Vector3(half_size.x, half_size.y, 0.0)
	var d: Vector3 = PEDESTAL_NOTE_CENTER + note_basis * Vector3(-half_size.x, half_size.y, 0.0)
	var normal: Vector3 = (note_basis * Vector3.BACK).normalized()
	_emit_pedestal_note_face(st, a, b, c, d, normal)
	var back_offset: Vector3 = -normal * PEDESTAL_NOTE_THICKNESS
	_emit_quad(st, d + back_offset, c + back_offset, b + back_offset, a + back_offset, -normal, 0.0)
	_emit_quad(st, a, d, d + back_offset, a + back_offset, Vector3.LEFT, 0.0)
	_emit_quad(st, c, b, b + back_offset, c + back_offset, Vector3.RIGHT, 0.0)
	_emit_quad(st, b, a, a + back_offset, b + back_offset, Vector3.DOWN, 0.0)
	_emit_quad(st, d, c, c + back_offset, d + back_offset, Vector3.UP, 0.0)
	# A narrow raised crease makes the folded edge visible in silhouette.
	_append_box_to_surface(st, Vector3(0.035, 0.205, 0.35), Vector3(0.15, 0.008, 0.009), 0.82)


func _emit_pedestal_note_face(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	normal: Vector3
) -> void:
	var positions: Array[Vector3]
	var uv_y: Array[float]
	if (c - a).cross(b - a).dot(normal) >= 0.0:
		positions = [a, b, c, a, c, d]
		uv_y = [0.0, 0.0, 1.0, 0.0, 1.0, 1.0]
	else:
		positions = [a, d, c, a, c, b]
		uv_y = [0.0, 1.0, 1.0, 0.0, 1.0, 0.0]
	for vertex_index: int in range(positions.size()):
		st.set_uv(Vector2(0.82, uv_y[vertex_index]))
		st.set_normal(normal)
		st.add_vertex(positions[vertex_index])


func _append_pedestal_tuning_fork_to_surface(st: SurfaceTool) -> void:
	_append_box_to_surface(st, Vector3(-0.045, 0.21, 0.30), Vector3(0.012, 0.012, 0.055), 0.5)
	_append_box_to_surface(st, Vector3(-0.045, 0.255, 0.278), Vector3(0.038, 0.010, 0.012), 0.5)
	_append_box_to_surface(st, Vector3(-0.061, 0.25, 0.31), Vector3(0.009, 0.012, 0.045), 0.5)
	_append_box_to_surface(st, Vector3(-0.029, 0.25, 0.31), Vector3(0.009, 0.012, 0.045), 0.5)


func _build_relic_niche_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	# Nicho arquivistico projetado em +Z (virado para o corredor). Total: 11 * 12 = 132 tris.
	# Pedra fosca (mat_id = 0.0).
	_append_box_to_surface(st, Vector3(0.0, 0.90, 0.05), Vector3(0.62, 0.86, 0.10), 0.0)
	_append_box_to_surface(st, Vector3(0.0, 0.30, 0.12), Vector3(0.42, 0.60, 0.22), 0.0)
	_append_box_to_surface(st, Vector3(0.0, 0.62, 0.19), Vector3(0.58, 0.08, 0.32), 0.0)
	_append_box_to_surface(st, Vector3(-0.26, 0.94, 0.16), Vector3(0.10, 0.58, 0.22), 0.0)
	_append_box_to_surface(st, Vector3(0.26, 0.94, 0.16), Vector3(0.10, 0.58, 0.22), 0.0)
	_append_box_to_surface(st, Vector3(0.0, 1.27, 0.18), Vector3(0.66, 0.10, 0.28), 0.0)
	# Filetes e suporte em latao (mat_id = 0.5).
	_append_box_to_surface(st, Vector3(0.0, 0.668, 0.28), Vector3(0.46, 0.025, 0.04), 0.5)
	_append_box_to_surface(st, Vector3(0.0, 1.212, 0.28), Vector3(0.48, 0.025, 0.04), 0.5)
	_append_box_to_surface(st, Vector3(0.0, 0.72, 0.20), Vector3(0.18, 0.08, 0.08), 0.5)
	# Ficha / artefato ambar discreto (mat_id = 1.0) e selo de latao (mat_id = 0.5).
	_append_box_to_surface(st, Vector3(0.0, 0.93, 0.22), Vector3(0.20, 0.30, 0.035), 1.0)
	_append_box_to_surface(st, Vector3(0.0, 0.96, 0.245), Vector3(0.075, 0.075, 0.018), 0.5)
	return st.commit()


func _append_octagonal_frustum_to_surface(
	st: SurfaceTool,
	y0: float,
	y1: float,
	r0: float,
	r1: float,
	mat_id: float = 0.0
) -> void:
	const SIDES: int = 8
	var top_center: Vector3 = Vector3(0.0, y1, 0.0)
	var bot_center: Vector3 = Vector3(0.0, y0, 0.0)
	for i: int in range(SIDES):
		var a0: float = TAU * float(i) / float(SIDES) + PI * 0.125
		var a1: float = TAU * float(i + 1) / float(SIDES) + PI * 0.125
		var c0: float = cos(a0)
		var s0: float = sin(a0)
		var c1: float = cos(a1)
		var s1: float = sin(a1)
		var b0: Vector3 = Vector3(c0 * r0, y0, s0 * r0)
		var b1: Vector3 = Vector3(c1 * r0, y0, s1 * r0)
		var t1: Vector3 = Vector3(c1 * r1, y1, s1 * r1)
		var t0: Vector3 = Vector3(c0 * r1, y1, s0 * r1)
		var side_n: Vector3 = (t0 - b0).cross(b1 - b0).normalized()
		if side_n.dot(Vector3((c0 + c1) * 0.5, 0.0, (s0 + s1) * 0.5)) < 0.0:
			side_n = -side_n
		_emit_quad(st, b0, b1, t1, t0, side_n, mat_id)
		_emit_tri(st, top_center, t0, t1, Vector3.UP, mat_id)
		_emit_tri(st, bot_center, b1, b0, Vector3.DOWN, mat_id)


func _append_box_to_surface(
	st: SurfaceTool,
	center: Vector3,
	size: Vector3,
	mat_id: float = 0.0
) -> void:
	var h: Vector3 = size * 0.5
	var p000: Vector3 = center + Vector3(-h.x, -h.y, -h.z)
	var p100: Vector3 = center + Vector3(h.x, -h.y, -h.z)
	var p110: Vector3 = center + Vector3(h.x, h.y, -h.z)
	var p010: Vector3 = center + Vector3(-h.x, h.y, -h.z)
	var p001: Vector3 = center + Vector3(-h.x, -h.y, h.z)
	var p101: Vector3 = center + Vector3(h.x, -h.y, h.z)
	var p111: Vector3 = center + Vector3(h.x, h.y, h.z)
	var p011: Vector3 = center + Vector3(-h.x, h.y, h.z)

	# Front (+Z)
	_emit_quad(st, p001, p101, p111, p011, Vector3.BACK, mat_id)
	# Back (-Z)
	_emit_quad(st, p100, p000, p010, p110, Vector3.FORWARD, mat_id)
	# Left (-X)
	_emit_quad(st, p000, p001, p011, p010, Vector3.LEFT, mat_id)
	# Right (+X)
	_emit_quad(st, p101, p100, p110, p111, Vector3.RIGHT, mat_id)
	# Top (+Y)
	_emit_quad(st, p011, p111, p110, p010, Vector3.UP, mat_id)
	# Bottom (-Y)
	_emit_quad(st, p000, p100, p101, p001, Vector3.DOWN, mat_id)


func _emit_tri(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	normal: Vector3,
	mat_id: float = 0.0
) -> void:
	var uv: Vector2 = Vector2(mat_id, 0.0)
	var tri_n: Vector3 = (c - a).cross(b - a)
	if tri_n.dot(normal) >= 0.0:
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(a)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(b)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(c)
	else:
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(a)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(c)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(b)


func _emit_quad(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	normal: Vector3,
	mat_id: float = 0.0
) -> void:
	# Godot 4 usa winding horario (CW) para front-face: normal = (c - a).cross(b - a)
	var uv: Vector2 = Vector2(mat_id, 0.0)
	var tri_n: Vector3 = (c - a).cross(b - a)
	if tri_n.dot(normal) >= 0.0:
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(a)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(b)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(c)

		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(a)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(c)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(d)
	else:
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(a)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(d)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(c)

		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(a)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(c)
		st.set_uv(uv)
		st.set_normal(normal)
		st.add_vertex(b)


func _restore_skewed_pillar() -> void:
	if _skewed_instance_index < 0:
		return
	if (
		_sponge_mm != null
		and _sponge_mm.multimesh != null
		and _skewed_instance_index < _canonical_transforms.size()
		and _skewed_instance_index < _sponge_mm.multimesh.instance_count
	):
		_sponge_mm.multimesh.set_instance_transform(
			_skewed_instance_index,
			_canonical_transforms[_skewed_instance_index]
		)
	_skewed_instance_index = -1


func apply_sector_visual_state(sector_info: Dictionary) -> void:
	_ensure_nodes()
	_restore_skewed_pillar()

	var is_anchor: bool = bool(sector_info.get("is_anchor", false))
	var anomaly_active: bool = bool(sector_info.get("anomaly_active", false))
	var anomaly: int = int(sector_info.get("anomaly", MengerExpeditionState.ANOMALY_NONE))
	var has_relic: bool = bool(sector_info.get("has_relic", false))
	var niche_index: int = int(sector_info.get("niche_anchor_index", -1))
	var skew_index: int = int(sector_info.get("skew_pillar_index", -1))

	if (
		anomaly_active
		and anomaly == MengerExpeditionState.AnomalyType.ANOMALY_PILLAR_SKEW
		and _sponge_mm != null
		and _sponge_mm.multimesh != null
		and skew_index >= 0
		and skew_index < _canonical_transforms.size()
		and skew_index < _sponge_mm.multimesh.instance_count
	):
		var base_xf: Transform3D = _canonical_transforms[skew_index]
		var rot_basis: Basis = Basis(Vector3.UP, PILLAR_SKEW_RAD) * base_xf.basis
		var skewed_xf: Transform3D = Transform3D(rot_basis, base_xf.origin + PILLAR_SKEW_OFFSET)
		_sponge_mm.multimesh.set_instance_transform(skew_index, skewed_xf)
		_skewed_instance_index = skew_index

	var slate_inv: float = 1.0 if (
		anomaly_active and anomaly == MengerExpeditionState.AnomalyType.ANOMALY_SLATE_INVERSION
	) else 0.0
	var dead_glow: float = 1.0 if (
		anomaly_active and anomaly == MengerExpeditionState.AnomalyType.ANOMALY_DEAD_GLOW
	) else 0.0

	var glow_strength: float = 0.0
	var beacon_world_pos: Vector3 = position + MengerSpongeMath.get_return_beacon_position()

	if is_anchor:
		var anchor_pos: Vector3 = MengerSpongeMath.get_return_beacon_position()
		_beacon_mesh.mesh = _lantern_mesh_with_letter if _pedestal_letter_visible else _lantern_mesh_clean
		_beacon_triangle_count = (
			_lantern_with_letter_tri_count if _pedestal_letter_visible else _lantern_clean_tri_count
		)
		_beacon_mesh.position = anchor_pos
		_beacon_mesh.rotation = Vector3.ZERO
		_beacon_mesh.visible = true
		_beacon_mode_is_relic = false
		glow_strength = 1.0
		beacon_world_pos = position + anchor_pos
		if _beacon_material != null:
			_beacon_material.set_shader_parameter("u_beacon_mode", 0.0)
	elif has_relic:
		var anchors: Array[Dictionary] = MengerSpongeMath.get_relic_niche_anchors()
		if niche_index >= 0 and niche_index < anchors.size():
			var anchor: Dictionary = anchors[niche_index]
			var wall_pos: Vector3 = anchor.get("wall_pos", Vector3.ZERO) as Vector3
			var yaw_rad: float = float(anchor.get("yaw_rad", 0.0))
			_beacon_mesh.mesh = _relic_niche_mesh
			_beacon_triangle_count = _relic_niche_tri_count
			_beacon_mesh.position = wall_pos
			_beacon_mesh.rotation = Vector3(0.0, yaw_rad, 0.0)
			_beacon_mesh.visible = true
			_beacon_mode_is_relic = true
			glow_strength = 0.38
			beacon_world_pos = position + wall_pos
			if _beacon_material != null:
				_beacon_material.set_shader_parameter("u_beacon_mode", 1.0)
		else:
			_beacon_mesh.visible = false
			_beacon_mode_is_relic = false
			glow_strength = 0.0
	else:
		_beacon_mesh.visible = false
		_beacon_mode_is_relic = false
		glow_strength = 0.0

	if _beacon_mesh != null and _beacon_mesh.visible and _beacon_material != null and _last_sponge_focus_pos.is_finite():
		if _last_sponge_focus_pos.distance_squared_to(_last_beacon_focus_pos) > 0.000001:
			_beacon_material.set_shader_parameter("player_world_pos", _last_sponge_focus_pos)
			_last_beacon_focus_pos = _last_sponge_focus_pos

	if _sponge_material != null:
		_sponge_material.set_shader_parameter("beacon_world_pos", beacon_world_pos)
		_sponge_material.set_shader_parameter("u_beacon_glow_strength", glow_strength)
	_sync_pedestal_note_labels_visibility()
	_slate_inversion_target = slate_inv
	_dead_glow_target = dead_glow


func trigger_pulse_wave(origin: Vector3, max_radius: float, highlight_seams: bool, is_anomalous: bool = false) -> void:
	_ensure_nodes()
	_pulse_active = true
	_pulse_origin = origin
	_pulse_radius = 0.4
	_pulse_max_radius = maxf(max_radius, 4.0)
	_pulse_strength = 1.0
	_pulse_elapsed = 0.0
	_pulse_highlight_seams = highlight_seams
	if _sponge_material != null:
		_sponge_material.set_shader_parameter("u_pulse_origin", _pulse_origin)
		_sponge_material.set_shader_parameter("u_pulse_radius", _pulse_radius)
		_sponge_material.set_shader_parameter("u_pulse_strength", _pulse_strength)
		_sponge_material.set_shader_parameter("u_loupe_highlight", 1.0 if highlight_seams else 0.0)
		_sponge_material.set_shader_parameter("u_pulse_anomalous", 1.0 if is_anomalous else 0.0)


func tick_effects(delta: float) -> void:
	if is_nan(delta) or is_inf(delta) or delta <= 0.0:
		return
	if _pulse_active:
		_pulse_elapsed += delta
		var t: float = clampf(_pulse_elapsed / PULSE_DURATION_SEC, 0.0, 1.0)
		_pulse_radius = lerpf(0.4, _pulse_max_radius, 1.0 - pow(1.0 - t, 2.0))
		_pulse_strength = (1.0 - t) * (1.0 - t * 0.35)
		if t >= 1.0:
			_pulse_active = false
			_pulse_strength = 0.0
		if _sponge_material != null:
			_sponge_material.set_shader_parameter("u_pulse_radius", _pulse_radius)
			_sponge_material.set_shader_parameter("u_pulse_strength", _pulse_strength)

	var step_alpha: float = delta / ANOMALY_TRANSITION_SEC
	if not is_equal_approx(_slate_inversion_current, _slate_inversion_target):
		_slate_inversion_current = move_toward(_slate_inversion_current, _slate_inversion_target, step_alpha)
		if _sponge_material != null:
			_sponge_material.set_shader_parameter("u_slate_inversion", _slate_inversion_current)
	if not is_equal_approx(_dead_glow_current, _dead_glow_target):
		_dead_glow_current = move_toward(_dead_glow_current, _dead_glow_target, step_alpha)
		if _sponge_material != null:
			_sponge_material.set_shader_parameter("u_dead_glow", _dead_glow_current)


func set_active(active: bool) -> void:
	_ensure_nodes()
	_active = active
	visible = active
	if not active:
		_pulse_active = false
		_pulse_strength = 0.0
		_pulse_elapsed = 0.0
		_slate_inversion_current = 0.0
		_slate_inversion_target = 0.0
		_dead_glow_current = 0.0
		_dead_glow_target = 0.0
		_restore_skewed_pillar()
		if _sponge_material != null:
			_sponge_material.set_shader_parameter("u_pulse_strength", 0.0)
			_sponge_material.set_shader_parameter("u_loupe_highlight", 0.0)
			_sponge_material.set_shader_parameter("u_pulse_anomalous", 0.0)
			_sponge_material.set_shader_parameter("u_slate_inversion", 0.0)
			_sponge_material.set_shader_parameter("u_dead_glow", 0.0)


func is_active() -> bool:
	return _active


func update_shader_focus(player_world_pos: Vector3) -> void:
	_ensure_nodes()
	if _sponge_material != null and player_world_pos.distance_squared_to(_last_sponge_focus_pos) > 0.000001:
		_last_sponge_focus_pos = player_world_pos
		_sponge_material.set_shader_parameter("player_world_pos", player_world_pos)
	if (
		_beacon_material != null
		and _beacon_mesh != null
		and _beacon_mesh.visible
		and player_world_pos.distance_squared_to(_last_beacon_focus_pos) > 0.000001
	):
		_last_beacon_focus_pos = player_world_pos
		_beacon_material.set_shader_parameter("player_world_pos", player_world_pos)


func get_return_beacon_world_position() -> Vector3:
	_ensure_nodes()
	if _beacon_mesh != null and _beacon_mesh.is_inside_tree():
		return _beacon_mesh.global_position
	var local_beacon: Vector3 = _beacon_mesh.position if _beacon_mesh != null else MengerSpongeMath.get_return_beacon_position()
	return position + local_beacon


func set_pedestal_letter_visible(letter_visible: bool) -> void:
	_ensure_nodes()
	_pedestal_letter_visible = letter_visible
	if _beacon_mesh != null and not _beacon_mode_is_relic:
		_beacon_mesh.mesh = _lantern_mesh_with_letter if letter_visible else _lantern_mesh_clean
		_beacon_triangle_count = (
			_lantern_with_letter_tri_count if letter_visible else _lantern_clean_tri_count
		)
	_sync_pedestal_note_labels_visibility()


func _sync_pedestal_note_labels_visibility() -> void:
	if _pedestal_note_labels_root != null and is_instance_valid(_pedestal_note_labels_root):
		_pedestal_note_labels_root.visible = (
			_pedestal_letter_visible
			and not _beacon_mode_is_relic
			and _beacon_mesh != null
			and _beacon_mesh.visible
		)


static func _get_pedestal_note_font() -> SystemFont:
	if _pedestal_note_font == null:
		_pedestal_note_font = SystemFont.new()
		_pedestal_note_font.font_names = PackedStringArray([
			"Georgia",
			"Cambria",
			"Times New Roman",
			"DejaVu Serif",
			"Liberation Serif",
			"Noto Serif",
			"Segoe UI",
			"Serif",
		])
	return _pedestal_note_font


func _create_pedestal_note_label(label_name: String) -> Label3D:
	var lbl: Label3D = Label3D.new()
	lbl.name = label_name
	lbl.shaded = true
	lbl.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	lbl.double_sided = false
	lbl.alpha_cut = Label3D.ALPHA_CUT_DISABLED
	lbl.modulate = PEDESTAL_NOTE_INK_COLOR
	lbl.outline_size = 0
	lbl.font = _get_pedestal_note_font()
	lbl.font_size = PEDESTAL_NOTE_LABEL_FONT_SIZE
	lbl.line_spacing = PEDESTAL_NOTE_LABEL_LINE_SPACING
	lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_LEFT
	lbl.vertical_alignment = VERTICAL_ALIGNMENT_TOP
	return lbl


static func _split_pedestal_note_halves() -> Dictionary:
	var title: String = Localization.t("menger.pedestal_note.title")
	var body: String = Localization.t("menger.pedestal_note.body")
	var raw_paras: PackedStringArray = body.split("\n\n", false)
	if raw_paras.size() <= 1:
		return {"top": title, "bottom": body}
	var total_len: int = title.length() + 2
	for para: String in raw_paras:
		total_len += para.length() + 2
	var target_top_len: int = int(float(total_len) * 0.44)
	var acc_len: int = title.length() + 2
	var top_paras: PackedStringArray = PackedStringArray()
	var bottom_paras: PackedStringArray = PackedStringArray()
	for i: int in range(raw_paras.size()):
		var para: String = raw_paras[i]
		if i == 0 or (i < raw_paras.size() - 1 and acc_len + para.length() <= target_top_len):
			top_paras.append(para)
			acc_len += para.length() + 2
		else:
			bottom_paras.append(para)
	if bottom_paras.is_empty():
		bottom_paras.append(top_paras[top_paras.size() - 1])
		top_paras.remove_at(top_paras.size() - 1)
	var top_text: String = "%s\n\n%s" % [title, "\n\n".join(top_paras)]
	var bottom_text: String = "\n\n".join(bottom_paras)
	return {"top": top_text, "bottom": bottom_text}


static func _fit_note_label_3d(
	lbl: Label3D,
	raw_text: String,
	usable_w: float,
	usable_h: float,
	font_size: int,
	line_spacing: float,
	base_px: float,
	min_px: float
) -> void:
	if lbl == null:
		return
	lbl.text = raw_text
	var max_word_len: int = 0
	for raw_line: String in raw_text.split("\n"):
		for word: String in raw_line.split(" ", false):
			if word.length() > max_word_len:
				max_word_len = word.length()

	var px_size: float = base_px
	while true:
		var width_px: float = usable_w / px_size
		var chars_per_line: float = maxf(floorf(width_px / (float(font_size) * 0.56)) - 1.0, 8.0)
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
		var est_height: float = float(est_lines) * (float(font_size) * 1.28 + line_spacing) * px_size
		var longest_word_overflow: bool = float(max_word_len) * float(font_size) * 0.62 > width_px
		if px_size <= min_px or (est_height <= usable_h and not longest_word_overflow):
			break
		px_size = maxf(px_size * 0.90, min_px)

	lbl.pixel_size = px_size
	lbl.width = usable_w / px_size


func refresh_localization(force: bool = false) -> void:
	_ensure_nodes()
	var locale: String = Localization.get_locale()
	if not force and locale == _last_note_locale:
		return
	_last_note_locale = locale
	var halves: Dictionary = _split_pedestal_note_halves()
	var usable_w: float = PEDESTAL_NOTE_SIZE.x - 2.0 * PEDESTAL_NOTE_LABEL_MARGIN_X
	var usable_h: float = 0.070
	_fit_note_label_3d(
		_pedestal_note_top_label,
		str(halves.get("top", "")),
		usable_w,
		usable_h,
		PEDESTAL_NOTE_LABEL_FONT_SIZE,
		PEDESTAL_NOTE_LABEL_LINE_SPACING,
		PEDESTAL_NOTE_LABEL_BASE_PX,
		PEDESTAL_NOTE_LABEL_MIN_PX
	)
	_fit_note_label_3d(
		_pedestal_note_bottom_label,
		str(halves.get("bottom", "")),
		usable_w,
		usable_h,
		PEDESTAL_NOTE_LABEL_FONT_SIZE,
		PEDESTAL_NOTE_LABEL_LINE_SPACING,
		PEDESTAL_NOTE_LABEL_BASE_PX,
		PEDESTAL_NOTE_LABEL_MIN_PX
	)


func get_pedestal_note_top_label() -> Label3D:
	_ensure_nodes()
	return _pedestal_note_top_label


func get_pedestal_note_bottom_label() -> Label3D:
	_ensure_nodes()
	return _pedestal_note_bottom_label


func is_pedestal_letter_visible() -> bool:
	return _pedestal_letter_visible


func get_pedestal_note_world_position() -> Vector3:
	var local_note_pos: Vector3 = MengerSpongeMath.get_return_beacon_position() + PEDESTAL_NOTE_CENTER
	if is_inside_tree():
		return to_global(local_note_pos)
	return position + local_note_pos


func get_active_relic_world_position() -> Vector3:
	_ensure_nodes()
	if not _beacon_mode_is_relic or _beacon_mesh == null or not _beacon_mesh.visible:
		return Vector3.ZERO
	if _beacon_mesh.is_inside_tree():
		return _beacon_mesh.global_position
	return position + _beacon_mesh.position


func _intersect_target_sphere(
	center: Vector3,
	radius: float,
	ray_origin: Vector3,
	ray_dir: Vector3,
	max_distance: float
) -> bool:
	var dir_len_sq: float = ray_dir.length_squared()
	if dir_len_sq <= 0.000001 or max_distance <= 0.0:
		return false
	var dir: Vector3 = ray_dir / sqrt(dir_len_sq)
	var oc: Vector3 = ray_origin - center
	var b: float = oc.dot(dir)
	var c: float = oc.dot(oc) - radius * radius
	if c <= 0.0:
		return true
	if b > 0.0:
		return false
	var disc: float = b * b - c
	if disc < 0.0:
		return false
	var t_hit: float = -b - sqrt(disc)
	return t_hit >= 0.0 and t_hit <= max_distance


func is_aiming_at_return_beacon(
	ray_origin: Vector3,
	ray_dir: Vector3,
	max_distance: float = 5.5
) -> bool:
	_ensure_nodes()
	if (
		_beacon_mode_is_relic
		or _beacon_mesh == null
		or not _beacon_mesh.visible
	):
		return false
	var center: Vector3 = get_return_beacon_world_position() + BEACON_HIT_CENTER_OFFSET
	return _intersect_target_sphere(center, BEACON_HIT_RADIUS, ray_origin, ray_dir, max_distance)


func is_aiming_at_pedestal_note(
	ray_origin: Vector3,
	ray_dir: Vector3,
	max_distance: float = 4.2
) -> bool:
	_ensure_nodes()
	if (
		not _pedestal_letter_visible
		or _beacon_mode_is_relic
		or _beacon_mesh == null
		or not _beacon_mesh.visible
	):
		return false
	var dir_len_sq: float = ray_dir.length_squared()
	if dir_len_sq <= 0.000001 or max_distance <= 0.0:
		return false
	var dir: Vector3 = ray_dir / sqrt(dir_len_sq)
	var rig_transform: Transform3D = global_transform if is_inside_tree() else transform
	var note_basis: Basis = _get_pedestal_note_basis()
	var note_normal: Vector3 = (rig_transform.basis * note_basis * Vector3.BACK).normalized()
	var denominator: float = dir.dot(note_normal)
	if absf(denominator) <= 0.00001:
		return false
	var note_center_world: Vector3 = get_pedestal_note_world_position()
	var hit_distance: float = (note_center_world - ray_origin).dot(note_normal) / denominator
	if hit_distance < 0.0 or hit_distance > max_distance:
		return false
	var hit_local: Vector3 = rig_transform.affine_inverse() * (ray_origin + dir * hit_distance)
	var note_local: Vector3 = note_basis.inverse() * (
		hit_local - MengerSpongeMath.get_return_beacon_position() - PEDESTAL_NOTE_CENTER
	)
	return (
		absf(note_local.x) <= PEDESTAL_NOTE_SIZE.x * 0.5
		and absf(note_local.y) <= PEDESTAL_NOTE_SIZE.y * 0.5
		and absf(note_local.z) <= 0.005
	)


func is_aiming_at_relic_niche(
	ray_origin: Vector3,
	ray_dir: Vector3,
	max_distance: float = 4.5
) -> bool:
	_ensure_nodes()
	if not _beacon_mode_is_relic or _beacon_mesh == null or not _beacon_mesh.visible:
		return false
	var center: Vector3 = get_active_relic_world_position() + RELIC_HIT_CENTER_OFFSET
	return _intersect_target_sphere(center, RELIC_HIT_RADIUS, ray_origin, ray_dir, max_distance)


func get_total_triangle_count() -> int:
	_ensure_nodes()
	var mm_tris: int = _instance_count * 12
	var floor_tris: int = 2
	return mm_tris + _beacon_triangle_count + floor_tris


func get_render_node_count() -> int:
	_ensure_nodes()
	var count: int = 0
	if _sponge_mm != null and is_instance_valid(_sponge_mm) and _sponge_mm.multimesh != null:
		count += 1
	if _beacon_mesh != null and is_instance_valid(_beacon_mesh) and _beacon_mesh.mesh != null:
		count += 1
	if _floor_bridge_mesh != null and is_instance_valid(_floor_bridge_mesh) and _floor_bridge_mesh.mesh != null:
		count += 1
	return count
