class_name AtmosphereOverlay
extends Control

const DEFAULT_MOOD_TINT: Color = Color(0.02, 0.018, 0.015, 1.0)

const PULSE_VIGNETTE: String = "vignette_pulse"
const PULSE_TUNNEL_SQUEEZE: String = "tunnel_squeeze"
const PULSE_COLD_FLASH: String = "cold_flash"
const PULSE_PERIPHERAL_TREMOR: String = "peripheral_tremor"

const VALID_PULSE_TYPES: Array[String] = [
	PULSE_VIGNETTE,
	PULSE_TUNNEL_SQUEEZE,
	PULSE_COLD_FLASH,
	PULSE_PERIPHERAL_TREMOR,
]

const PULSE_UNIFORM_MAP: Dictionary = {
	PULSE_VIGNETTE: "pulse_vignette",
	PULSE_TUNNEL_SQUEEZE: "tunnel_squeeze",
	PULSE_COLD_FLASH: "cold_flash",
	PULSE_PERIPHERAL_TREMOR: "peripheral_tremor",
}

const ATMOSPHERE_SHADER_CODE: String = """
shader_type canvas_item;

uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.62;
uniform float vignette_softness : hint_range(0.1, 1.5) = 0.68;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.045;
uniform float dither_strength : hint_range(0.0, 0.1) = 0.018;
uniform vec4 mood_tint : source_color = vec4(0.02, 0.018, 0.015, 1.0);
uniform float pulse_vignette : hint_range(0.0, 1.0) = 0.0;
uniform float tunnel_squeeze : hint_range(0.0, 1.0) = 0.0;
uniform float cold_flash : hint_range(0.0, 1.0) = 0.0;
uniform float peripheral_tremor : hint_range(0.0, 1.0) = 0.0;

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

// Interleaved Gradient Noise (IGN) for +/-0.5/255 debanding in 8-bit sRGB OpenGL 3.3
float interleaved_gradient_noise(vec2 frag_coord) {
	return fract(52.9829189 * fract(dot(frag_coord, vec2(0.06711056, 0.00583715))));
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered * vec2(1.18, 1.0));
	float squeeze_shift = tunnel_squeeze * 0.22;
	float vig = smoothstep(max(0.04, 0.28 - squeeze_shift), 0.28 + max(0.10, vignette_softness - squeeze_shift * 0.5), dist);
	float pulse_vig = smoothstep(0.12, 0.78, dist) * pulse_vignette * 0.42;

	vec2 px = floor(FRAGCOORD.xy);
	float frame_tick = floor(TIME * 10.0);
	float grain = hash12(px + vec2(frame_tick * 17.0, frame_tick * 31.0)) - 0.5;
	float tremor_osc = 0.0;
	if (peripheral_tremor > 0.001) {
		tremor_osc = (sin(TIME * 29.0) * 0.5 + 0.5) * peripheral_tremor * vig;
	}

	float ign = interleaved_gradient_noise(FRAGCOORD.xy);
	float ign_deband = (ign - 0.5) / 255.0;
	float grain_term = grain * (grain_strength * mix(0.25, 1.0, vig) + tremor_osc * 0.08);
	float vig_dither = (ign - 0.5) * dither_strength * smoothstep(0.0, 0.08, vig + pulse_vig);
	float alpha = vig * (vignette_intensity + tunnel_squeeze * 0.26) + pulse_vig + grain_term + cold_flash * 0.09 + vig_dither + ign_deband;
	vec3 cold_rgb = vec3(0.46, 0.58, 0.74);
	vec3 base_rgb = mix(mood_tint.rgb, cold_rgb, clamp(cold_flash * 0.32, 0.0, 0.32));
	vec3 rgb = clamp(base_rgb + vec3(ign_deband), vec3(0.0), vec3(1.0));
	COLOR = vec4(rgb, clamp(alpha, 0.0, 0.90));
}
"""

var _rect: ColorRect = null
var _material: ShaderMaterial = null
var _mood_tint: Color = DEFAULT_MOOD_TINT
var _intensity_scale: float = 1.0
var _pulse_states: Dictionary = {}

var grain_vignette_enabled: bool = true:
	set(value):
		if grain_vignette_enabled == value:
			_sync_rect_visibility()
			return
		grain_vignette_enabled = value
		_apply_grain_vignette_uniforms()
		_sync_rect_visibility()


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_init_pulse_states()
	_build_overlay()
	set_process(false)


func _process(delta: float) -> void:
	step_visual_pulses(delta)


func set_grain_vignette_enabled(enabled: bool) -> void:
	grain_vignette_enabled = enabled


func is_grain_vignette_enabled() -> bool:
	return grain_vignette_enabled


func get_overlay_rect() -> ColorRect:
	return _rect


func has_active_visual_pulse() -> bool:
	for effect_type: String in VALID_PULSE_TYPES:
		var state: Dictionary = _pulse_states.get(effect_type, {}) as Dictionary
		if float(state.get("current", 0.0)) > 0.001:
			return true
	return false


func set_intensity_scale(scale: float) -> void:
	var clamped: float = clampf(scale, 0.0, 1.2)
	_intensity_scale = clamped
	_apply_grain_vignette_uniforms()
	_sync_rect_visibility()


func get_intensity_scale() -> float:
	return _intensity_scale


func set_mood_tint(tint: Color) -> void:
	_mood_tint = Color(
		clampf(tint.r, 0.0, 1.0),
		clampf(tint.g, 0.0, 1.0),
		clampf(tint.b, 0.0, 1.0),
		clampf(tint.a, 0.0, 1.0)
	)
	if _material == null:
		return
	_material.set_shader_parameter("mood_tint", _mood_tint)


func get_mood_tint() -> Color:
	return _mood_tint


func get_shader_material() -> ShaderMaterial:
	return _material


func trigger_visual_pulse(
	effect_type: String,
	strength: float = 0.65,
	duration_sec: float = 1.8
) -> void:
	var clean_type: String = effect_type.strip_edges().to_lower()
	if not VALID_PULSE_TYPES.has(clean_type):
		return
	if _pulse_states.is_empty():
		_init_pulse_states()

	var safe_strength: float = 0.0 if (is_nan(strength) or is_inf(strength)) else clampf(strength, 0.0, 1.0)
	var safe_dur: float = 1.8 if (is_nan(duration_sec) or is_inf(duration_sec)) else clampf(duration_sec, 0.05, 15.0)
	if safe_strength <= 0.0001:
		return

	_pulse_states[clean_type] = {
		"peak": safe_strength,
		"elapsed": 0.0,
		"duration": safe_dur,
		"current": safe_strength,
	}
	_apply_pulse_uniform(clean_type, safe_strength)
	_sync_rect_visibility()
	set_process(true)


func step_visual_pulses(delta: float) -> void:
	if _pulse_states.is_empty():
		set_process(false)
		return
	var safe_delta: float = maxf(delta, 0.0)
	var any_active: bool = false

	for effect_type: String in VALID_PULSE_TYPES:
		var state: Dictionary = _pulse_states.get(effect_type, {}) as Dictionary
		var peak: float = float(state.get("peak", 0.0))
		if peak <= 0.0:
			continue
		var dur: float = maxf(float(state.get("duration", 1.0)), 0.05)
		var elapsed: float = float(state.get("elapsed", 0.0)) + safe_delta
		if elapsed >= dur:
			state["peak"] = 0.0
			state["elapsed"] = 0.0
			state["current"] = 0.0
			_pulse_states[effect_type] = state
			_apply_pulse_uniform(effect_type, 0.0)
			continue

		var progress: float = clampf(elapsed / dur, 0.0, 1.0)
		var env: float = cos(progress * PI * 0.5)
		var value: float = peak * maxf(env, 0.0)
		state["elapsed"] = elapsed
		state["current"] = value
		_pulse_states[effect_type] = state
		_apply_pulse_uniform(effect_type, value)
		if value > 0.0001:
			any_active = true

	if not any_active:
		set_process(false)
	_sync_rect_visibility()


func clear_visual_pulses() -> void:
	_init_pulse_states()
	for effect_type: String in VALID_PULSE_TYPES:
		_apply_pulse_uniform(effect_type, 0.0)
	set_process(false)
	_sync_rect_visibility()


func get_active_pulse_strength(effect_type: String) -> float:
	var clean_type: String = effect_type.strip_edges().to_lower()
	if not _pulse_states.has(clean_type):
		return 0.0
	var state: Dictionary = _pulse_states[clean_type] as Dictionary
	return clampf(float(state.get("current", 0.0)), 0.0, 1.0)


func _init_pulse_states() -> void:
	_pulse_states.clear()
	for effect_type: String in VALID_PULSE_TYPES:
		_pulse_states[effect_type] = {
			"peak": 0.0,
			"elapsed": 0.0,
			"duration": 1.0,
			"current": 0.0,
		}


func _apply_pulse_uniform(effect_type: String, value: float) -> void:
	if _material == null or not PULSE_UNIFORM_MAP.has(effect_type):
		return
	var uniform_name: String = str(PULSE_UNIFORM_MAP[effect_type])
	_material.set_shader_parameter(uniform_name, clampf(value, 0.0, 1.0))


func _apply_grain_vignette_uniforms() -> void:
	if _material == null:
		return
	var eff_scale: float = _intensity_scale if grain_vignette_enabled else 0.0
	_material.set_shader_parameter("vignette_intensity", 0.62 * eff_scale)
	_material.set_shader_parameter("grain_strength", 0.045 * eff_scale)


func _sync_rect_visibility() -> void:
	var should_show: bool = (grain_vignette_enabled and _intensity_scale > 0.001) or has_active_visual_pulse()
	visible = should_show
	if _rect != null:
		_rect.visible = should_show


func _build_overlay() -> void:
	var shader: Shader = Shader.new()
	shader.code = ATMOSPHERE_SHADER_CODE

	_material = ShaderMaterial.new()
	_material.shader = shader
	_apply_grain_vignette_uniforms()
	_material.set_shader_parameter("mood_tint", _mood_tint)
	for effect_type: String in VALID_PULSE_TYPES:
		_apply_pulse_uniform(effect_type, 0.0)

	_rect = ColorRect.new()
	_rect.name = "InscryptionFilterRect"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_rect.material = _material
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_sync_rect_visibility()
