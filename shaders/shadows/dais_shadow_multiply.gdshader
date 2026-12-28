shader_type spatial;
render_mode blend_mul, depth_draw_never, cull_back, unshaded, fog_disabled;

#include "res://shaders/shadows/desk_area_shadow.gdshaderinc"

uniform vec3 lamp_world_pos = vec3(0.54, 1.34, 0.04);
uniform float lamp_lit_factor : hint_range(0.0, 1.0) = 1.0;
uniform float shadow_intensity : hint_range(0.0, 1.0) = 1.0;
uniform float min_ambient_floor : hint_range(0.05, 1.0) = 0.28;
uniform float emitter_radius : hint_range(0.0, 0.6) = 0.145;
uniform float lamp_shadow_y_bias : hint_range(-0.5, 0.5) = 0.0;
uniform float contact_ao_radius : hint_range(0.01, 0.6) = 0.17;
uniform float contact_ao_strength : hint_range(0.0, 1.0) = 0.55;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	float eff_lit = clamp(lamp_lit_factor, 0.0, 1.0) * clamp(shadow_intensity, 0.0, 1.0);
	float eff_floor = clamp(min_ambient_floor, 0.05, 1.0);
	vec3 eff_lamp_pos = lamp_world_pos + vec3(0.0, lamp_shadow_y_bias, 0.0);
	float vis = eval_desk_area_visibility_lit(v_world_pos, eff_lamp_pos, emitter_radius, FRAGCOORD.xy, eff_lit);
	float area_atten = mix(eff_floor, 1.0, vis);
	float contact_ao = eval_desk_contact_ao(v_world_pos, contact_ao_radius, contact_ao_strength);
	float combined = area_atten * mix(1.0, contact_ao, 0.70);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = vec3(clamp(combined + dither, eff_floor * 0.72, 1.0));
}
