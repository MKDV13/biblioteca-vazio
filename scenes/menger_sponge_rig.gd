class_name MengerSpongeRig
extends Node3D

const FOG_COLOR: Vector3 = Vector3(0.008, 0.008, 0.012)
const BEACON_HIT_CENTER_OFFSET: Vector3 = Vector3(0.0, 0.72, 0.0)
const BEACON_HIT_RADIUS: float = 0.65

const SPONGE_SHADER_CODE: String = """shader_type spatial;
render_mode unshaded, fog_disabled, cull_back;

uniform vec3 player_world_pos = vec3(0.0, -2.85, 0.0);
uniform vec3 beacon_world_pos = vec3(0.0, -4.5, -10.5);
uniform vec3 fog_color = vec3(0.008, 0.008, 0.012);

varying vec3 v_world_pos;
varying vec3 v_world_normal;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize((MODEL_MATRIX * vec4(NORMAL, 0.0)).xyz);
}

void fragment() {
	vec3 n = normalize(v_world_normal);
	float up_bias = clamp(n.y * 0.5 + 0.5, 0.0, 1.0);
	float face_shade = mix(0.62, 1.04, abs(n.y)) * (0.82 + 0.18 * max(n.z, -n.x * 0.5));
	face_shade *= mix(0.84, 1.08, up_bias);

	vec3 cell_uv = abs(fract(v_world_pos / 3.0 + vec3(0.5)) - vec3(0.5));
	float seam_dist = min(min(cell_uv.x, cell_uv.y), cell_uv.z);
	float seam = smoothstep(0.0, 0.045, seam_dist);
	float micro_grain = 0.94 + 0.06 * sin(v_world_pos.x * 5.7 + v_world_pos.y * 7.3 + v_world_pos.z * 6.1);

	vec3 stone_base = vec3(0.14, 0.135, 0.128) * face_shade * mix(0.58, 1.0, seam) * micro_grain;

	float d_beacon = length(v_world_pos - (beacon_world_pos + vec3(0.0, 0.72, 0.0)));
	float beacon_glow = exp(-d_beacon * 0.22) * 0.48;
	vec3 lit = stone_base + vec3(0.95, 0.66, 0.34) * beacon_glow;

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

varying vec3 v_world_pos;
varying float v_local_y;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

void vertex() {
	v_local_y = VERTEX.y;
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float pulse = 0.86 + 0.14 * sin(TIME * 2.4);
	float lamp_mask = smoothstep(0.62, 0.72, v_local_y);
	vec3 base_col = vec3(0.26, 0.19, 0.12);
	vec3 lamp_col = vec3(0.98, 0.74, 0.38) * pulse;
	vec3 col = mix(base_col, lamp_col, lamp_mask);
	float d_player = length(v_world_pos - player_world_pos);
	float fog_t = smoothstep(18.0, 32.0, d_player);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = max(mix(col, fog_color, fog_t) + vec3(dither), vec3(0.0));
}
"""

static var _sponge_shader: Shader = null
static var _beacon_shader: Shader = null

var _nodes_built: bool = false
var _active: bool = false
var _sponge_mm: MultiMeshInstance3D = null
var _beacon_mesh: MeshInstance3D = null
var _floor_bridge_mesh: MeshInstance3D = null
var _sponge_material: ShaderMaterial = null
var _beacon_material: ShaderMaterial = null
var _instance_count: int = 0
var _beacon_triangle_count: int = 0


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

	_beacon_material = ShaderMaterial.new()
	_beacon_material.shader = _beacon_shader
	_beacon_material.set_shader_parameter(
		"player_world_pos",
		MengerSpongeMath.get_spawn_position() + Vector3(0.0, MengerSpongeMath.PLAYER_EYE_HEIGHT, 0.0)
	)
	_beacon_material.set_shader_parameter("fog_color", FOG_COLOR)

	var transforms: Array[Transform3D] = MengerSpongeMath.build_render_instance_transforms(true)
	_instance_count = transforms.size()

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

	var beacon_array_mesh: ArrayMesh = _build_beacon_mesh()
	_beacon_triangle_count = 24
	_beacon_mesh = MeshInstance3D.new()
	_beacon_mesh.name = "ReturnBeaconMesh"
	_beacon_mesh.mesh = beacon_array_mesh
	_beacon_mesh.material_override = _beacon_material
	_beacon_mesh.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_beacon_mesh.position = beacon_local_pos
	add_child(_beacon_mesh)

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


func _build_beacon_mesh() -> ArrayMesh:
	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_append_box_to_surface(st, Vector3(0.0, 0.34, 0.0), Vector3(0.46, 0.68, 0.46))
	_append_box_to_surface(st, Vector3(0.0, 0.88, 0.0), Vector3(0.28, 0.38, 0.28))
	return st.commit()


func _append_box_to_surface(st: SurfaceTool, center: Vector3, size: Vector3) -> void:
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
	_emit_quad(st, p001, p101, p111, p011, Vector3.BACK)
	# Back (-Z)
	_emit_quad(st, p100, p000, p010, p110, Vector3.FORWARD)
	# Left (-X)
	_emit_quad(st, p000, p001, p011, p010, Vector3.LEFT)
	# Right (+X)
	_emit_quad(st, p101, p100, p110, p111, Vector3.RIGHT)
	# Top (+Y)
	_emit_quad(st, p011, p111, p110, p010, Vector3.UP)
	# Bottom (-Y)
	_emit_quad(st, p000, p100, p101, p001, Vector3.DOWN)


func _emit_quad(
	st: SurfaceTool,
	a: Vector3,
	b: Vector3,
	c: Vector3,
	d: Vector3,
	normal: Vector3
) -> void:
	# Godot 4 usa winding horário (CW) para front-face: normal = (c - a).cross(b - a)
	var tri_n: Vector3 = (c - a).cross(b - a)
	if tri_n.dot(normal) >= 0.0:
		st.set_normal(normal)
		st.add_vertex(a)
		st.set_normal(normal)
		st.add_vertex(b)
		st.set_normal(normal)
		st.add_vertex(c)

		st.set_normal(normal)
		st.add_vertex(a)
		st.set_normal(normal)
		st.add_vertex(c)
		st.set_normal(normal)
		st.add_vertex(d)
	else:
		st.set_normal(normal)
		st.add_vertex(a)
		st.set_normal(normal)
		st.add_vertex(d)
		st.set_normal(normal)
		st.add_vertex(c)

		st.set_normal(normal)
		st.add_vertex(a)
		st.set_normal(normal)
		st.add_vertex(c)
		st.set_normal(normal)
		st.add_vertex(b)


func set_active(active: bool) -> void:
	_ensure_nodes()
	_active = active
	visible = active


func is_active() -> bool:
	return _active


func update_shader_focus(player_world_pos: Vector3) -> void:
	_ensure_nodes()
	if _sponge_material != null:
		_sponge_material.set_shader_parameter("player_world_pos", player_world_pos)
	if _beacon_material != null:
		_beacon_material.set_shader_parameter("player_world_pos", player_world_pos)


func get_return_beacon_world_position() -> Vector3:
	_ensure_nodes()
	if _beacon_mesh != null and _beacon_mesh.is_inside_tree():
		return _beacon_mesh.global_position
	var local_beacon: Vector3 = _beacon_mesh.position if _beacon_mesh != null else MengerSpongeMath.get_return_beacon_position()
	return position + local_beacon


func is_aiming_at_return_beacon(
	ray_origin: Vector3,
	ray_dir: Vector3,
	max_distance: float = 5.5
) -> bool:
	_ensure_nodes()
	var dir_len_sq: float = ray_dir.length_squared()
	if dir_len_sq <= 0.000001 or max_distance <= 0.0:
		return false
	var dir: Vector3 = ray_dir / sqrt(dir_len_sq)
	var center: Vector3 = get_return_beacon_world_position() + BEACON_HIT_CENTER_OFFSET
	var oc: Vector3 = ray_origin - center
	var b: float = oc.dot(dir)
	var c: float = oc.dot(oc) - BEACON_HIT_RADIUS * BEACON_HIT_RADIUS
	if c <= 0.0:
		return true
	if b > 0.0:
		return false
	var disc: float = b * b - c
	if disc < 0.0:
		return false
	var t_hit: float = -b - sqrt(disc)
	return t_hit >= 0.0 and t_hit <= max_distance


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
