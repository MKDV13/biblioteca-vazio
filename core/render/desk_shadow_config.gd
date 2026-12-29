class_name DeskShadowConfig
extends RefCounted

const DESK_AREA_SHADOW_INC_PATH: String = "res://shaders/shadows/desk_area_shadow.gdshaderinc"
const VOID_FLOOR_SHADOW_SHADER_PATH: String = "res://shaders/shadows/void_floor_shadow.gdshader"
const DAIS_SHADOW_MULTIPLY_SHADER_PATH: String = "res://shaders/shadows/dais_shadow_multiply.gdshader"
const MAX_SMALL_DESK_CASTERS: int = 20

const DESK_TOP_MIN: Vector3 = Vector3(-1.10, 0.74, -0.525)
const DESK_TOP_MAX: Vector3 = Vector3(1.10, 0.82, 0.525)
const LEG_POSITIONS_XZ: Array[Vector2] = [
	Vector2(-0.985, -0.420),
	Vector2(0.985, -0.420),
	Vector2(-0.985, 0.420),
	Vector2(0.985, 0.420),
]
const LEG_HALF_SIZE: float = 0.04
const LEG_MIN_Y: float = 0.0
const LEG_MAX_Y: float = 0.74

const DEFAULT_LAMP_WORLD_POS: Vector3 = Vector3(0.54, 1.34, 0.04)
const DEFAULT_LAMP_LIT_FACTOR: float = 1.0
const DEFAULT_SHADOW_INTENSITY: float = 1.0

const EMITTER_RADIUS: float = 0.145
const LAMP_SHADOW_Y_BIAS: float = 0.0
const FLOOR_DIFFUSE_SHADOW_FLOOR: float = 0.16
const FLOOR_SPECULAR_SHADOW_FLOOR: float = 0.05
const DAIS_SHADOW_FLOOR: float = 0.28
const CONTACT_AO_RADIUS: float = 0.17
const CONTACT_AO_STRENGTH: float = 0.55


static func _apply_shared_parameters(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	mat.set_shader_parameter("desk_top_min", DESK_TOP_MIN)
	mat.set_shader_parameter("desk_top_max", DESK_TOP_MAX)
	mat.set_shader_parameter("desk_leg_0_xz", LEG_POSITIONS_XZ[0])
	mat.set_shader_parameter("desk_leg_1_xz", LEG_POSITIONS_XZ[1])
	mat.set_shader_parameter("desk_leg_2_xz", LEG_POSITIONS_XZ[2])
	mat.set_shader_parameter("desk_leg_3_xz", LEG_POSITIONS_XZ[3])
	mat.set_shader_parameter("desk_leg_half_size", LEG_HALF_SIZE)
	mat.set_shader_parameter("desk_leg_min_y", LEG_MIN_Y)
	mat.set_shader_parameter("desk_leg_max_y", LEG_MAX_Y)
	mat.set_shader_parameter("lamp_world_pos", DEFAULT_LAMP_WORLD_POS)
	mat.set_shader_parameter("lamp_lit_factor", DEFAULT_LAMP_LIT_FACTOR)
	mat.set_shader_parameter("shadow_intensity", DEFAULT_SHADOW_INTENSITY)
	mat.set_shader_parameter("emitter_radius", EMITTER_RADIUS)
	mat.set_shader_parameter("lamp_shadow_y_bias", LAMP_SHADOW_Y_BIAS)
	mat.set_shader_parameter("contact_ao_radius", CONTACT_AO_RADIUS)
	mat.set_shader_parameter("contact_ao_strength", CONTACT_AO_STRENGTH)


static func apply_to_floor_material(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	_apply_shared_parameters(mat)
	mat.set_shader_parameter("min_ambient_floor", FLOOR_DIFFUSE_SHADOW_FLOOR)
	mat.set_shader_parameter("specular_shadow_floor", FLOOR_SPECULAR_SHADOW_FLOOR)
	mat.set_shader_parameter("debug_shadow_mask", 0)


static func apply_to_dais_material(mat: ShaderMaterial) -> void:
	if mat == null:
		return
	_apply_shared_parameters(mat)
	mat.set_shader_parameter("min_ambient_floor", DAIS_SHADOW_FLOOR)


static func pack_small_desk_casters(
	descriptors: Array[Dictionary],
	lamp_world_pos: Vector3 = DEFAULT_LAMP_WORLD_POS,
	desk_top_y: float = DESK_TOP_MAX.y
) -> Dictionary:
	var pos_yaw: PackedVector4Array = PackedVector4Array()
	var ext_op: PackedVector4Array = PackedVector4Array()
	var rot_reach: PackedVector4Array = PackedVector4Array()
	pos_yaw.resize(MAX_SMALL_DESK_CASTERS)
	ext_op.resize(MAX_SMALL_DESK_CASTERS)
	rot_reach.resize(MAX_SMALL_DESK_CASTERS)
	pos_yaw.fill(Vector4.ZERO)
	ext_op.fill(Vector4.ZERO)
	rot_reach.fill(Vector4.ZERO)

	var lamp_height: float = maxf(lamp_world_pos.y - desk_top_y, 0.01)
	var count: int = mini(descriptors.size(), MAX_SMALL_DESK_CASTERS)
	for i: int in range(count):
		var descriptor: Dictionary = descriptors[i]
		var center: Vector3 = descriptor.get("center", Vector3.ZERO) as Vector3
		var half_extents: Vector3 = descriptor.get("half_extents", Vector3.ZERO) as Vector3
		var yaw: float = float(descriptor.get("yaw", 0.0))
		var weight: float = clampf(float(descriptor.get("weight", 0.0)), 0.0, 1.0)
		var hx: float = maxf(half_extents.x, 0.0)
		var hy: float = maxf(half_extents.y, 0.0)
		var hz: float = maxf(half_extents.z, 0.0)
		pos_yaw[i] = Vector4(center.x, center.y, center.z, yaw)
		ext_op[i] = Vector4(hx, hy, hz, weight)

		var c: float = cos(yaw)
		var s: float = sin(yaw)
		var caster_top_y: float = center.y + hy
		var height: float = maxf(caster_top_y - desk_top_y, 0.0)
		var denom: float = maxf(lamp_world_pos.y - caster_top_y, 0.01)
		var projection_top: float = clampf(lamp_height / denom, 1.0, 6.0)
		var box_radius_xz: float = Vector2(hx, hz).length()
		var lamp_dist_xz: float = Vector2(center.x - lamp_world_pos.x, center.z - lamp_world_pos.z).length()
		var penumbra: float = clampf(height * 0.28 + 0.0015, 0.0015, 0.035)
		var reach: float = (
			box_radius_xz * projection_top
			+ lamp_dist_xz * maxf(projection_top - 1.0, 0.0)
			+ penumbra * projection_top
			+ 0.035
		)
		var reach_sq: float = (reach * reach) if weight > 0.001 else 0.0
		rot_reach[i] = Vector4(c, s, reach_sq, 0.0)

	return {
		"count": count,
		"pos_yaw": pos_yaw,
		"ext_op": ext_op,
		"rot_reach": rot_reach,
	}


static func apply_small_desk_casters(
	mat: ShaderMaterial,
	descriptors: Array[Dictionary],
	lamp_world_pos: Vector3 = DEFAULT_LAMP_WORLD_POS,
	desk_top_y: float = DESK_TOP_MAX.y
) -> Dictionary:
	var packed: Dictionary = pack_small_desk_casters(descriptors, lamp_world_pos, desk_top_y)
	apply_packed_small_desk_casters(mat, packed)
	return packed


static func apply_packed_small_desk_casters(mat: ShaderMaterial, packed: Dictionary) -> void:
	if mat != null:
		mat.set_shader_parameter("u_small_caster_count", int(packed["count"]))
		mat.set_shader_parameter("u_small_caster_pos_yaw", packed["pos_yaw"])
		mat.set_shader_parameter("u_small_caster_ext_op", packed["ext_op"])
		if packed.has("rot_reach"):
			mat.set_shader_parameter("u_small_caster_rot_reach", packed["rot_reach"])
