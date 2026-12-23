class_name AtmosphereOverlay
extends Control

const ATMOSPHERE_SHADER_CODE: String = """
shader_type canvas_item;

uniform float vignette_intensity : hint_range(0.0, 1.0) = 0.62;
uniform float vignette_softness : hint_range(0.1, 1.5) = 0.68;
uniform float grain_strength : hint_range(0.0, 0.2) = 0.045;
uniform float dither_strength : hint_range(0.0, 0.1) = 0.018;
uniform vec3 tint_color : source_color = vec3(0.02, 0.018, 0.015);

float hash12(vec2 p) {
	vec3 p3 = fract(vec3(p.xyx) * 0.1031);
	p3 += dot(p3, p3.yzx + 33.33);
	return fract((p3.x + p3.y) * p3.z);
}

void fragment() {
	vec2 centered = UV - vec2(0.5);
	float dist = length(centered * vec2(1.18, 1.0));
	float vig = smoothstep(0.28, 0.28 + vignette_softness, dist);

	vec2 px = floor(FRAGCOORD.xy);
	float frame_tick = floor(TIME * 10.0);
	float grain = hash12(px + vec2(frame_tick * 17.0, frame_tick * 31.0));

	// Dither Bayer 2x2 barato para quebrar banding de névoa escura em gl_compatibility
	vec2 bayer_pos = mod(px, 2.0);
	float bayer = (bayer_pos.x + bayer_pos.y * 2.0) * 0.25;

	float alpha = vig * vignette_intensity + grain * grain_strength + bayer * dither_strength;
	COLOR = vec4(tint_color, clamp(alpha, 0.0, 0.86));
}
"""

var _rect: ColorRect = null
var _material: ShaderMaterial = null


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_overlay()


func set_intensity_scale(scale: float) -> void:
	if _material == null:
		return
	var clamped: float = clampf(scale, 0.0, 1.2)
	_material.set_shader_parameter("vignette_intensity", 0.62 * clamped)
	_material.set_shader_parameter("grain_strength", 0.045 * clamped)


func _build_overlay() -> void:
	var shader: Shader = Shader.new()
	shader.code = ATMOSPHERE_SHADER_CODE

	_material = ShaderMaterial.new()
	_material.shader = shader

	_rect = ColorRect.new()
	_rect.name = "InscryptionFilterRect"
	_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_rect.color = Color(1.0, 1.0, 1.0, 1.0)
	_rect.material = _material
	add_child(_rect)
	_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)