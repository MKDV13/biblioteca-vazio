class_name AtmosphereOverlay
extends Control

const DEFAULT_MOOD_TINT: Color = Color(0.02, 0.018, 0.015, 1.0)

const ATMOSPHERE_SHADER_CODE: String = """
shader_type canvas_item;

uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.62;
uniform float vignette_softness : hint_range(0.1, 1.5) = 0.68;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.045;
uniform float dither_strength : hint_range(0.0, 0.1) = 0.018;
uniform vec4 mood_tint : source_color = vec4(0.02, 0.018, 0.015, 1.0);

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
	float vig = smoothstep(0.28, 0.28 + vignette_softness, dist);

	vec2 px = floor(FRAGCOORD.xy);
	float frame_tick = floor(TIME * 10.0);
	float grain = hash12(px + vec2(frame_tick * 17.0, frame_tick * 31.0));

	float ign = interleaved_gradient_noise(FRAGCOORD.xy);
	float ign_deband = (ign - 0.5) / 255.0;
	float alpha = vig * vignette_intensity + grain * grain_strength + (ign - 0.5) * dither_strength + ign_deband;
	vec3 rgb = clamp(mood_tint.rgb + vec3(ign_deband), vec3(0.0), vec3(1.0));
	COLOR = vec4(rgb, clamp(alpha, 0.0, 0.86));
}
"""

var _rect: ColorRect = null
var _material: ShaderMaterial = null
var _mood_tint: Color = DEFAULT_MOOD_TINT
var _intensity_scale: float = 1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_overlay()


func set_intensity_scale(scale: float) -> void:
	var clamped: float = clampf(scale, 0.0, 1.2)
	_intensity_scale = clamped
	if _material == null:
		return
	_material.set_shader_parameter("vignette_intensity", 0.62 * clamped)
	_material.set_shader_parameter("grain_strength", 0.045 * clamped)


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


func _build_overlay() -> void:
	var shader: Shader = Shader.new()
	shader.code = ATMOSPHERE_SHADER_CODE

	_material = ShaderMaterial.new()
	_material.shader = shader
	_material.set_shader_parameter("vignette_intensity", 0.62 * _intensity_scale)
	_material.set_shader_parameter("grain_strength", 0.045 * _intensity_scale)
	_material.set_shader_parameter("mood_tint", _mood_tint)

	_rect = ColorRect.new()
	_rect.name = "InscryptionFilterRect"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_rect.material = _material
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
