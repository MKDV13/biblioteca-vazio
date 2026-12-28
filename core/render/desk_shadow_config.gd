class_name DeskShadowConfig
extends RefCounted

const DESK_AREA_SHADOW_INC_PATH: String = "res://shaders/shadows/desk_area_shadow.gdshaderinc"
const VOID_FLOOR_SHADOW_SHADER_PATH: String = "res://shaders/shadows/void_floor_shadow.gdshader"
const DAIS_SHADOW_MULTIPLY_SHADER_PATH: String = "res://shaders/shadows/dais_shadow_multiply.gdshader"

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
