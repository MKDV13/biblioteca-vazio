shader_type spatial;
render_mode cull_back;

#include "res://shaders/shadows/desk_area_shadow.gdshaderinc"

uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_albedo_texture = false;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_roughness_texture = false;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal_texture = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 1.05;
uniform vec2 uv_scale = vec2(106.4, 106.4);
uniform vec3 lamp_world_pos = vec3(0.54, 1.34, 0.04);
uniform float lamp_lit_factor : hint_range(0.0, 1.0) = 1.0;
uniform float shadow_intensity : hint_range(0.0, 1.0) = 1.0;
uniform float min_ambient_floor : hint_range(0.05, 1.0) = 0.16;
uniform float emitter_radius : hint_range(0.0, 0.6) = 0.145;
uniform float lamp_shadow_y_bias : hint_range(-0.5, 0.5) = 0.0;
uniform float specular_shadow_floor : hint_range(0.0, 1.0) = 0.05;
uniform float contact_ao_radius : hint_range(0.01, 0.6) = 0.17;
uniform float contact_ao_strength : hint_range(0.0, 1.0) = 0.55;
uniform int debug_shadow_mask : hint_range(0, 1) = 0;

varying vec3 v_world_pos;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	if (debug_shadow_mask == 1) {
		vec3 eff_lamp_pos = lamp_world_pos + vec3(0.0, lamp_shadow_y_bias, 0.0);
		float vis = eval_desk_area_visibility(v_world_pos, eff_lamp_pos, emitter_radius, FRAGCOORD.xy);
		ALBEDO = vec3(0.0);
		EMISSION = vec3(vis);
		ROUGHNESS = 1.0;
		SPECULAR = 0.0;
		METALLIC = 0.0;
	} else {
		vec2 scaled_uv = UV * uv_scale;
		vec3 col = vec3(1.0);
		if (has_albedo_texture) {
			col = texture(albedo_texture, scaled_uv).rgb;
		}
		float rough = 0.85;
		if (has_roughness_texture) {
			rough = texture(roughness_texture, scaled_uv).r;
		}
		float contact_ao = eval_desk_contact_ao(v_world_pos, contact_ao_radius, contact_ao_strength);
		ALBEDO = col;
		ROUGHNESS = clamp(rough, 0.08, 1.0);
		SPECULAR = 0.5;
		METALLIC = 0.0;
		AO = mix(1.0, contact_ao, 0.55);
		BACKLIGHT = vec3(contact_ao, 0.0, 0.0);
		if (has_normal_texture) {
			NORMAL_MAP = texture(normal_texture, scaled_uv).rgb;
			NORMAL_MAP_DEPTH = normal_scale;
		}
	}
}

void light() {
	if (debug_shadow_mask != 1) {
		vec3 N = normalize(NORMAL);
		vec3 L = normalize(LIGHT);
		float ndotl = max(dot(N, L), 0.0);
		if (ndotl > 0.0001 && ATTENUATION > 0.0005) {
			vec3 V = normalize(VIEW);
			vec3 H = normalize(L + V);
			float ndotv = max(dot(N, V), 0.0001);
			float ndoth = max(dot(N, H), 0.0);
			float vdoth = max(dot(V, H), 0.0);

			float eff_lit = clamp(lamp_lit_factor, 0.0, 1.0) * clamp(shadow_intensity, 0.0, 1.0);
			vec3 eff_lamp_pos = lamp_world_pos + vec3(0.0, lamp_shadow_y_bias, 0.0);
			float vis = eval_desk_area_visibility_lit(v_world_pos, eff_lamp_pos, emitter_radius, FRAGCOORD.xy, eff_lit);
			float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
			float eff_floor = clamp(min_ambient_floor, 0.05, 1.0);
			float eff_spec_floor = clamp(specular_shadow_floor, 0.0, 1.0);
			float direct_atten = clamp(mix(eff_floor, 1.0, vis) + dither * 0.5, eff_floor, 1.0);
			float spec_atten = clamp(mix(eff_spec_floor, 1.0, vis * vis) + dither * 0.5, eff_spec_floor, 1.0);
			float contact_ao = BACKLIGHT.r;

			DIFFUSE_LIGHT += (ndotl * direct_atten * contact_ao) * (LIGHT_COLOR / PI) * ATTENUATION;

			float rough = clamp(ROUGHNESS, 0.08, 1.0);
			float alpha = max(rough * rough, 0.0064);
			float a2 = alpha * alpha;
			float d_denom = ndoth * ndoth * (a2 - 1.0) + 1.0;
			float D = a2 / max(PI * d_denom * d_denom, 0.0001);
			float k = alpha * 0.5;
			float g_vis = 0.25 / max((ndotv * (1.0 - k) + k) * (ndotl * (1.0 - k) + k), 0.0001);
			float F = 0.04 + 0.96 * pow(1.0 - vdoth, 5.0);
			float spec_brdf = D * g_vis * F * ndotl;

			SPECULAR_LIGHT += spec_brdf * LIGHT_COLOR * ATTENUATION * spec_atten * contact_ao;
		}
	}
}
