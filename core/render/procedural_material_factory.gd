class_name ProceduralMaterialFactory
extends RefCounted

const DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.DEFAULT_TEX_SIZE
const DESK_DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.FLOOR_DEFAULT_TEX_SIZE
const FLOOR_DEFAULT_TEX_SIZE: int = ProceduralTextureBakery.FLOOR_DEFAULT_TEX_SIZE
const DEFAULT_DUST_TEX_SIZE: int = ProceduralTextureBakery.DEFAULT_DUST_TEX_SIZE
const DEFAULT_CONTACT_SHADOW_SIZE: int = ProceduralTextureBakery.DEFAULT_CONTACT_SHADOW_SIZE
const BOOK_VARIANT_COUNT: int = 8
const COVER_NEUTRAL_ALBEDO_GAIN: float = 1.18
const LIVE_PAGE_NORMAL_SCALE: float = 0.08
const LIVE_PAGE_ROUGHNESS: float = 0.96
const LIVE_PAGE_METALLIC_SPECULAR: float = 0.06

const SEED_DESK_WOOD: int = 101
const SEED_SHELF_WOOD: int = 131
const SEED_FLOOR_WOOD: int = 163
const SEED_OPEN_PAGE: int = 303
const SEED_PAGE_EDGES: int = 337
const SEED_LAMP_METAL: int = 404
const SEED_BOOK_COVER_BASE: int = 202

const LAMP_METAL_BASE_COLOR: Color = Color(0.24, 0.20, 0.15, 1.0)
const LAMP_BRASS_BASE_COLOR: Color = Color(0.56, 0.41, 0.20, 1.0)
const LAMP_SHADE_OUTER_BASE_COLOR: Color = Color(0.11, 0.31, 0.19, 1.0)
const LAMP_SHADE_OUTER_EMISSION: Color = Color(0.24, 0.44, 0.22, 1.0)
const LAMP_SHADE_INNER_ALBEDO: Color = Color(0.98, 0.88, 0.66, 1.0)
const LAMP_SHADE_INNER_EMISSION: Color = Color(1.0, 0.78, 0.42, 1.0)
const BOOKMARK_RIBBON_BASE_COLOR: Color = Color(0.48, 0.08, 0.13, 1.0)
const SEED_LAMP_BRASS: int = 419
const SEED_LAMP_SHADE_OUTER: int = 433
const SEED_BOOKMARK_RIBBON: int = 449
const FLOOR_TRIPLANAR_SCALE: Vector3 = Vector3(0.76, 0.76, 0.76)
const FLOOR_PLANAR_UV_SCALE: Vector3 = Vector3(140.0 * 0.76, 140.0 * 0.76, 1.0)
const FLOOR_NORMAL_SCALE: float = 1.05
const DUST_PARTICLE_TINT: Color = Color(1.0, 0.90, 0.72, 0.24)

const LAMP_CONE_COLOR: Color = Color(1.0, 0.78, 0.44, 1.0)
const LAMP_CONE_INTENSITY: float = 0.11
const LAMP_CONE_FLICKER_MULTIPLIER: float = 1.0
const LAMP_CONE_FRESNEL_POWER: float = 2.2
const LAMP_CONE_EDGE_SOFTNESS: float = 0.15

const LAMP_LIGHT_CONE_SHADER_CODE: String = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec4 cone_color : source_color = vec4(1.0, 0.78, 0.44, 1.0);
uniform float cone_intensity : hint_range(0.0, 1.0) = 0.11;
uniform float flicker_multiplier : hint_range(0.0, 2.0) = 1.0;
uniform float fresnel_power : hint_range(0.5, 6.0) = 2.2;
uniform float edge_softness : hint_range(0.01, 0.5) = 0.15;

varying float v_vert_fade;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

void vertex() {
	float top_fade = smoothstep(0.0, max(edge_softness, 0.01), UV.y);
	float bottom_fade = pow(clamp(1.0 - UV.y, 0.0, 1.0), 1.85);
	v_vert_fade = top_fade * bottom_fade;
}

void fragment() {
	float ndotv = abs(dot(normalize(NORMAL), normalize(VIEW)));
	float fresnel = pow(clamp(ndotv, 0.0, 1.0), fresnel_power);
	float drift_a = sin(UV.x * 12.56637 + UV.y * 5.0 - TIME * 0.42);
	float drift_b = cos(UV.x * 18.84955 - UV.y * 7.5 + TIME * 0.27);
	float air_density = 0.90 + 0.10 * (0.5 + 0.25 * drift_a + 0.25 * drift_b);
	float v_grad = clamp(COLOR.a, 0.0, 1.0);
	float alpha = v_vert_fade * fresnel * air_density * mix(0.65, 1.0, v_grad) * cone_intensity * flicker_multiplier;
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = cone_color.rgb;
	ALPHA = clamp(alpha + dither * step(0.001, alpha), 0.0, 0.85);
}
"""

const CONTACT_SHADOW_SDF_SHADER_CODE: String = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_back, unshaded;

uniform vec4 shadow_color : source_color = vec4(0.03, 0.02, 0.015, 1.0);
uniform float opacity : hint_range(0.0, 1.0) = 0.54;
uniform float shape_mode : hint_range(0.0, 1.0) = 1.0;

varying vec4 v_custom;

void vertex() {
	v_custom = INSTANCE_CUSTOM;
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float mode = v_custom.y > 0.5 ? v_custom.z : shape_mode;
	float eff_opacity = v_custom.y > 0.5 ? v_custom.x : (v_custom.x > 0.001 ? v_custom.x : opacity);
	float alpha = 0.0;
	if (mode >= 0.5) {
		vec2 q = abs(p) - vec2(0.38);
		float out_len = length(max(q, vec2(0.0)));
		float sdf = out_len + min(max(q.x, q.y), 0.0) - 0.14;
		if (sdf <= 0.0) {
			alpha = mix(0.98, 0.84, smoothstep(-0.36, 0.0, sdf));
		} else {
			float t_out = clamp(sdf / 0.36, 0.0, 1.0);
			float falloff = 1.0 - smoothstep(0.0, 1.0, t_out);
			alpha = 0.84 * pow(falloff, 1.8);
		}
	} else {
		float dist = length(p);
		float env = 1.0 - smoothstep(0.45, 0.94, dist);
		alpha = clamp(exp(-dist * dist * 2.5) * env, 0.0, 1.0);
	}
	ALBEDO = shadow_color.rgb;
	ALPHA = clamp(alpha * eff_opacity, 0.0, 0.95);
}
"""

const SHELF_BOOKS_MULTIMESH_SHADER_CODE: String = """shader_type spatial;
render_mode cull_back;

uniform sampler2DArray albedo_array : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray orm_array : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2DArray normal_array : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform sampler2D spine_atlas : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_spine_atlas = false;
uniform vec2 atlas_grid_size = vec2(32.0, 4.0);
uniform vec3 default_cover_tint : source_color = vec3(0.42, 0.27, 0.17);
uniform vec3 highlight_color : source_color = vec3(0.95, 0.78, 0.38);

varying vec2 v_atlas_tile;
varying float v_style_index;
varying vec3 v_cover_tint;
varying float v_highlight;

void vertex() {
	v_atlas_tile = floor(INSTANCE_CUSTOM.xy);
	v_style_index = clamp(floor(INSTANCE_CUSTOM.z), 0.0, 2.0);
	vec3 packed_tint = fract(INSTANCE_CUSTOM.xyz);
	v_cover_tint = (dot(packed_tint, vec3(1.0)) > 0.005) ? packed_tint : default_cover_tint;
	v_highlight = clamp(INSTANCE_CUSTOM.w, 0.0, 1.0);
}

void fragment() {
	// Em OpenGL 3.3 (gl_compatibility), MultiMesh com use_colors = false entrega COLOR = (0,0,0) no fragment().
	// UV2.x carrega AO assado e UV2.y carrega a máscara (0.0 = capa, 1.0 = lombada, 2.0 = page_edges).
	float ao = clamp(UV2.x, 0.0, 1.0);
	float is_pages = step(1.5, UV2.y);
	float is_spine = step(0.5, UV2.y) * (1.0 - is_pages);
	float layer = mix(v_style_index, 3.0, is_pages);

	vec3 tex_albedo = texture(albedo_array, vec3(UV, layer)).rgb;
	vec2 orm = texture(orm_array, vec3(UV, layer)).rg;
	vec3 n_map = texture(normal_array, vec3(UV, layer)).rgb;

	vec3 cover_grain = clamp(tex_albedo * 1.18, vec3(0.0), vec3(1.18));
	vec3 cover_col = clamp(cover_grain * v_cover_tint, vec3(0.0), vec3(1.0));
	float cover_ao = mix(0.72, 1.0, ao);
	vec3 base_col = mix(cover_col * cover_ao, tex_albedo * ao, is_pages);
	float rough_val = orm.r;
	float metal_val = mix(orm.g, 0.0, is_pages);
	vec3 label_emission = vec3(0.0);
	float gold_mask = 0.0;

	if (has_spine_atlas && is_spine > 0.5) {
		vec2 inv_grid = 1.0 / max(atlas_grid_size, vec2(1.0));
		vec2 tile_min = v_atlas_tile * inv_grid + vec2(0.0010, 0.0010);
		vec2 tile_max = (v_atlas_tile + vec2(1.0)) * inv_grid - vec2(0.0010, 0.0010);
		vec2 atlas_uv = clamp(mix(tile_min, tile_max, clamp(UV, vec2(0.0), vec2(1.0))), tile_min, tile_max);
		vec4 label_sample = texture(spine_atlas, atlas_uv);
		float fiber_mod = mix(0.84, 1.08, dot(tex_albedo, vec3(0.333)));
		base_col = mix(base_col, label_sample.rgb * fiber_mod * mix(0.84, 1.0, ao), label_sample.a);
		label_emission = label_sample.rgb * (label_sample.a * 0.022);
		if (v_style_index < 0.5) {
			gold_mask = label_sample.a * smoothstep(0.25, 0.55, dot(label_sample.rgb, vec3(0.333)));
			rough_val = mix(rough_val, 0.38, gold_mask * 0.75);
			metal_val = mix(metal_val, 0.45, gold_mask * 0.7);
		}
	}

	vec3 v_dir = normalize(VIEW);
	vec3 n_dir = normalize(NORMAL);
	float fresnel_grazing = pow(1.0 - max(dot(n_dir, v_dir), 0.0), 4.0);
	float leather_mask = (v_style_index < 0.5) ? (1.0 - is_pages) : 0.0;
	float effective_gold = max(gold_mask, orm.g * (1.0 - is_pages));
	vec3 gold_half = normalize(v_dir + normalize(vec3(0.22, 0.58, 0.78)));
	vec3 spec_sheen = base_col * (fresnel_grazing * 0.14 * leather_mask) + vec3(1.0, 0.84, 0.48) * (pow(max(dot(n_dir, gold_half), 0.0), 28.0) * effective_gold * 0.24);

	ALBEDO = base_col;
	ROUGHNESS = clamp(rough_val, 0.18, 0.99);
	METALLIC = clamp(metal_val, 0.0, 1.0);
	NORMAL_MAP = n_map;
	NORMAL_MAP_DEPTH = mix(0.46, 0.48, is_pages);
	EMISSION = highlight_color * (v_highlight * 0.42) + label_emission + spec_sheen;
}
"""

const POSTIT_TABS_MULTIMESH_SHADER_CODE: String = """shader_type spatial;
render_mode cull_back;

void fragment() {
	ALBEDO = COLOR.rgb;
	EMISSION = COLOR.rgb * 0.15;
	ROUGHNESS = 0.88;
	METALLIC = 0.0;
}
"""

const TURNING_LEAF_SHADER_CODE: String = """shader_type spatial;
render_mode cull_disabled;

uniform float turn_progress : hint_range(0.0, 1.0) = 0.0;
uniform float arch_amplitude : hint_range(0.0, 0.15) = 0.028;
uniform sampler2D page_texture : source_color, filter_linear_mipmap, repeat_disable;
uniform bool has_page_texture = false;
uniform vec3 paper_tint : source_color = vec3(0.95, 0.90, 0.81);

void vertex() {
	float arch_sin = sin(turn_progress * PI);
	float arch = sin(UV.x * PI) * arch_sin * arch_amplitude;
	VERTEX.y += arch;
	float slope = cos(UV.x * PI) * arch_sin * arch_amplitude * 8.0;
	NORMAL = normalize(vec3(-slope, 1.0, 0.0));
}

void fragment() {
	vec3 col = paper_tint;
	if (has_page_texture) {
		col = texture(page_texture, UV).rgb * paper_tint;
	}
	float spine_shade = mix(0.68, 1.0, smoothstep(0.0, 0.15, UV.x));
	ALBEDO = col * spine_shade;
	ROUGHNESS = 0.90;
	METALLIC = 0.0;
}
"""

const GPU_DUST_MULTIMESH_SHADER_CODE: String = """shader_type spatial;
render_mode blend_add, unshaded, depth_draw_never, cull_disabled;

uniform vec4 dust_color : source_color = vec4(1.0, 0.90, 0.72, 0.28);
uniform float flicker_multiplier : hint_range(0.0, 2.0) = 1.0;
uniform float turbulence_impulse : hint_range(0.0, 2.0) = 0.0;
uniform float cone_height = 0.52;
uniform float cone_top_radius = 0.16;
uniform float cone_bottom_radius = 0.52;

varying float v_alpha;

void vertex() {
	float phase = INSTANCE_CUSTOM.x;
	float radius_seed = clamp(INSTANCE_CUSTOM.y, 0.05, 1.0);
	float speed = max(INSTANCE_CUSTOM.z, 0.08);
	float y_offset = INSTANCE_CUSTOM.w;

	float t = TIME * speed + phase;
	float turb_amp = 1.0 + turbulence_impulse * 1.35;
	float y_norm = fract(y_offset + TIME * speed * 0.045 + sin(t * 0.37) * 0.025);
	float local_y = -y_norm * max(cone_height, 0.05);

	float max_r = mix(cone_top_radius, cone_bottom_radius, y_norm);
	float orbit_r = max_r * sqrt(radius_seed);
	float lx = sin(t * 1.31 + phase * 1.7) * orbit_r * turb_amp + cos(t * 0.53) * 0.02 * turb_amp;
	float lz = cos(t * 1.13 + phase * 2.3) * orbit_r * turb_amp + sin(t * 0.41) * 0.02 * turb_amp;
	vec3 drift = vec3(lx, local_y, lz);

	float radial_ratio = length(vec2(lx, lz)) / max(max_r, 0.001);
	float radial_mask = 1.0 - smoothstep(0.62, 1.02, radial_ratio);
	float vertical_mask = smoothstep(0.0, 0.16, y_norm) * (1.0 - smoothstep(0.76, 1.0, y_norm));
	float twinkle = 0.65 + 0.35 * sin(t * 3.1 + phase * 5.3);
	v_alpha = clamp(radial_mask * vertical_mask * twinkle * flicker_multiplier * (1.0 + turbulence_impulse * 0.35), 0.0, 1.5);

	float sx = length(MODELVIEW_MATRIX[0].xyz);
	float sy = length(MODELVIEW_MATRIX[1].xyz);
	float sz = length(MODELVIEW_MATRIX[2].xyz);
	vec3 center_view = (MODELVIEW_MATRIX * vec4(drift, 1.0)).xyz;
	MODELVIEW_MATRIX = mat4(
		vec4(sx, 0.0, 0.0, 0.0),
		vec4(0.0, sy, 0.0, 0.0),
		vec4(0.0, 0.0, sz, 0.0),
		vec4(center_view, 1.0)
	);
}

void fragment() {
	vec2 p = UV * 2.0 - vec2(1.0);
	float r2 = dot(p, p);
	float soft_disk = pow(max(1.0 - r2, 0.0), 2.0);
	ALBEDO = dust_color.rgb;
	ALPHA = clamp(soft_disk * dust_color.a * v_alpha, 0.0, 1.0);
}
"""

const METAL_SPECULAR_FRESNEL_SHADER_CODE: String = """shader_type spatial;
render_mode blend_add, depth_draw_never, cull_back, unshaded;

uniform vec3 lamp_world_pos = vec3(0.54, 1.34, 0.04);
uniform float lamp_lit_factor : hint_range(0.0, 2.0) = 1.0;
uniform vec3 specular_tint : source_color = vec3(1.0, 0.82, 0.48);
uniform vec3 rim_tint : source_color = vec3(0.92, 0.72, 0.38);
uniform float specular_strength : hint_range(0.0, 1.5) = 0.34;
uniform float rim_strength : hint_range(0.0, 1.5) = 0.16;
uniform float shininess : hint_range(4.0, 128.0) = 42.0;
uniform float f0 : hint_range(0.0, 1.0) = 0.78;

varying vec3 v_world_pos;
varying vec3 v_world_normal;

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
}

void fragment() {
	vec3 N = normalize(v_world_normal);
	vec3 V = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	vec3 to_lamp = lamp_world_pos - v_world_pos;
	float dist = length(to_lamp);
	vec3 L = to_lamp / max(dist, 0.0001);
	vec3 H = normalize(L + V);
	float ndotl = max(dot(N, L), 0.0);
	float ndoth = max(dot(N, H), 0.0);
	float ndotv = max(dot(N, V), 0.0);
	float att = 1.0 / (1.0 + dist * dist * 1.4);
	float schlick_h = f0 + (1.0 - f0) * pow(1.0 - max(dot(H, V), 0.0), 5.0);
	float spec = pow(ndoth, shininess) * ndotl * schlick_h * att * specular_strength * clamp(lamp_lit_factor, 0.0, 2.0);
	float fresnel_rim = pow(1.0 - ndotv, 4.0) * mix(0.18, 1.0, clamp(lamp_lit_factor, 0.0, 1.0)) * att * rim_strength;
	ALBEDO = specular_tint * spec + rim_tint * fresnel_rim;
	ALPHA = 1.0;
}
"""

const FAUX_BOUNCE_SHADER_CODE: String = """shader_type spatial;
render_mode cull_back;

uniform vec4 albedo_color : source_color = vec4(1.0, 1.0, 1.0, 1.0);
uniform sampler2D albedo_texture : source_color, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_albedo_texture = false;
uniform sampler2D roughness_texture : hint_default_white, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_roughness_texture = false;
uniform float roughness_val : hint_range(0.0, 1.0) = 0.85;
uniform sampler2D normal_texture : hint_normal, filter_linear_mipmap_anisotropic, repeat_enable;
uniform bool has_normal_texture = false;
uniform float normal_scale : hint_range(0.0, 2.0) = 0.54;
uniform float metallic_val : hint_range(0.0, 1.0) = 0.0;
uniform bool use_vertex_color = true;
uniform vec2 uv_scale = vec2(1.0, 1.0);

uniform vec3 bounce_origin = vec3(0.64, 0.84, -0.14);
uniform float bounce_strength : hint_range(0.0, 1.5) = 0.16;
uniform float bounce_falloff : hint_range(0.05, 8.0) = 1.6;
uniform float lamp_flicker : hint_range(0.0, 2.0) = 1.0;
uniform vec3 lamp_world_pos = vec3(0.54, 1.34, 0.04);
uniform float lamp_lit_factor : hint_range(0.0, 2.0) = 1.0;
uniform float varnish_spec_strength : hint_range(0.0, 0.5) = 0.09;
uniform vec3 book_bounce_pos = vec3(0.04, 0.86, 0.05);
uniform float book_open_factor : hint_range(0.0, 1.0) = 0.0;

uniform vec4 desk_caster_book_xz = vec4(0.04, -0.34, 0.22, 0.14);
uniform float desk_caster_book_height : hint_range(0.0, 1.0) = 0.14;
uniform float desk_caster_book_active : hint_range(0.0, 1.0) = 0.0;
uniform vec4 desk_caster_stack_xz = vec4(-0.70, -0.02, 0.103, 0.138);
uniform float desk_caster_stack_height : hint_range(0.0, 1.0) = 0.0;
uniform float desk_caster_stack_active : hint_range(0.0, 1.0) = 0.0;
uniform vec3 lamp_base_xz_radius = vec3(0.88, -0.30, 0.135);
uniform float lamp_base_contact_strength : hint_range(0.0, 1.0) = 0.0;

varying vec3 v_world_pos;
varying vec3 v_world_normal;
varying vec3 v_vert_color;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

float compute_desk_box_shadow(vec3 p, vec3 lamp_pos, vec4 caster_xz, float height, float active_f) {
	if (active_f <= 0.001 || height <= 0.001) {
		return 0.0;
	}
	vec3 d = lamp_pos - p;
	if (d.y <= 0.04) {
		return 0.0;
	}
	float t_top = clamp(height / d.y, 0.0, 0.90);
	vec2 rel = p.xz - caster_xz.xy;
	vec2 half_ext = max(caster_xz.zw, vec2(0.01, 0.01));
	vec2 v = d.xz;
	float inv_vx = (abs(v.x) > 0.0001) ? (1.0 / v.x) : (v.x >= 0.0 ? 10000.0 : -10000.0);
	float inv_vz = (abs(v.y) > 0.0001) ? (1.0 / v.y) : (v.y >= 0.0 ? 10000.0 : -10000.0);
	float tx1 = (-half_ext.x - rel.x) * inv_vx;
	float tx2 = (half_ext.x - rel.x) * inv_vx;
	float tz1 = (-half_ext.y - rel.y) * inv_vz;
	float tz2 = (half_ext.y - rel.y) * inv_vz;
	float t_in = max(min(tx1, tx2), min(tz1, tz2));
	float t_out = min(max(tx1, tx2), max(tz1, tz2));
	float t_seg = clamp(0.5 * (t_in + t_out), 0.0, t_top);

	vec2 hit_seg = rel + v * t_seg;
	vec2 q_seg = abs(hit_seg) - half_ext;
	float sdf_seg = length(max(q_seg, vec2(0.0))) + min(max(q_seg.x, q_seg.y), 0.0);

	vec2 hit_top = rel + v * t_top;
	vec2 q_top = abs(hit_top) - half_ext;
	float sdf_top = length(max(q_top, vec2(0.0))) + min(max(q_top.x, q_top.y), 0.0);

	float best_sdf = sdf_seg;
	float best_t = t_seg;
	if (sdf_top < sdf_seg) {
		best_sdf = sdf_top;
		best_t = t_top;
	}
	float penumbra = 0.010 + 0.14 * best_t;
	return (1.0 - smoothstep(-penumbra * 0.45, penumbra, best_sdf)) * clamp(active_f, 0.0, 1.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_world_normal = normalize(mat3(MODEL_MATRIX) * NORMAL);
	v_vert_color = COLOR.rgb;
}

void fragment() {
	vec2 scaled_uv = UV * uv_scale;
	vec3 col = albedo_color.rgb;
	if (has_albedo_texture) {
		col *= texture(albedo_texture, scaled_uv).rgb;
	}
	if (use_vertex_color) {
		col *= v_vert_color;
	}
	float rough = roughness_val;
	if (has_roughness_texture) {
		rough = texture(roughness_texture, scaled_uv).r * roughness_val;
	}

	vec3 N = normalize(v_world_normal);
	vec3 V = normalize(CAMERA_POSITION_WORLD - v_world_pos);
	float lit_gate = min(clamp(lamp_lit_factor, 0.0, 2.0), clamp(lamp_flicker, 0.0, 2.0));
	float lit_clamped = clamp(lit_gate, 0.0, 1.0);

	float tabletop_mask = smoothstep(0.78, 0.818, v_world_pos.y) * (1.0 - smoothstep(0.828, 0.86, v_world_pos.y)) * smoothstep(0.70, 0.92, N.y);
	float book_occ = compute_desk_box_shadow(v_world_pos, lamp_world_pos, desk_caster_book_xz, desk_caster_book_height, desk_caster_book_active);
	float stack_occ = compute_desk_box_shadow(v_world_pos, lamp_world_pos, desk_caster_stack_xz, desk_caster_stack_height, desk_caster_stack_active);
	float desk_obj_occ = max(book_occ, stack_occ) * tabletop_mask;
	float lamp_base_d = length(v_world_pos.xz - lamp_base_xz_radius.xy);
	float lamp_base_ao = (1.0 - smoothstep(lamp_base_xz_radius.z * 0.72, lamp_base_xz_radius.z * 1.42, lamp_base_d)) * lamp_base_contact_strength * tabletop_mask;
	float desk_shadow_atten = max(1.0 - desk_obj_occ * lit_clamped * 0.56 - lamp_base_ao * 0.36, 0.28);
	float spec_suppress = clamp(desk_obj_occ * lit_clamped * 0.90 + lamp_base_ao, 0.0, 1.0);

	ALBEDO = col * desk_shadow_atten;
	ROUGHNESS = clamp(rough, 0.05, 1.0);
	METALLIC = clamp(metallic_val, 0.0, 1.0);
	SPECULAR = mix(0.5, 0.06, spec_suppress);
	if (has_normal_texture) {
		NORMAL_MAP = texture(normal_texture, scaled_uv).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}

	vec3 to_bounce = bounce_origin - v_world_pos;
	float dist = length(to_bounce);
	vec3 bounce_dir = to_bounce / max(dist, 0.0001);
	float att = 1.0 / (1.0 + dist * dist * bounce_falloff);
	float hemi = clamp(dot(N, bounce_dir) * 0.5 + 0.5, 0.0, 1.0);
	vec3 lamp_bounce = ALBEDO * vec3(1.0, 0.59, 0.24) * bounce_strength * att * hemi * lamp_flicker * mix(1.0, 0.45, spec_suppress);

	vec3 to_lamp = lamp_world_pos - v_world_pos;
	float lamp_dist = length(to_lamp);
	vec3 L = to_lamp / max(lamp_dist, 0.0001);
	vec3 H = normalize(L + V);
	float lamp_att = 1.0 / (1.0 + lamp_dist * lamp_dist * 1.45);
	float ndotl = max(dot(N, L), 0.0);
	float ndoth = max(dot(N, H), 0.0);
	float ndotv = max(dot(N, V), 0.0);
	float gloss = clamp(1.0 - rough * 0.72, 0.15, 1.0);
	float fresnel_wood = 0.04 + 0.96 * pow(1.0 - ndotv, 4.0);
	float varnish_spec = (pow(ndoth, 28.0) * ndotl * 0.85 + fresnel_wood * 0.22 * ndotl) * gloss * lamp_att * varnish_spec_strength * lit_gate;
	vec3 varnish_col = vec3(1.0, 0.80, 0.50) * varnish_spec * (1.0 - spec_suppress);

	vec3 to_book = book_bounce_pos - v_world_pos;
	float book_dist = length(to_book);
	vec3 book_dir = to_book / max(book_dist, 0.0001);
	float book_att = 1.0 / (1.0 + book_dist * book_dist * 10.5);
	float book_hemi = clamp(dot(N, book_dir) * 0.45 + 0.55, 0.0, 1.0);
	vec3 book_bounce = ALBEDO * vec3(1.0, 0.93, 0.78) * (0.12 * book_att * book_hemi * clamp(book_open_factor, 0.0, 1.0) * lit_gate);

	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	EMISSION = max(lamp_bounce + book_bounce + varnish_col + vec3(dither), vec3(0.0));
}
"""

const FLOOR_ANALYTICAL_SHADOW_SHADER_CODE: String = """shader_type spatial;
render_mode cull_back;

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
uniform float shadow_intensity : hint_range(0.0, 1.0) = 0.86;
uniform float min_ambient_floor : hint_range(0.05, 1.0) = 0.38;

varying vec3 v_world_pos;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

float area_erf01(float u) {
	float x = clamp(u, -4.0, 4.0);
	float x2 = x * x;
	float a = 0.147;
	float e = sqrt(max(1.0 - exp(-x2 * (1.27323954 + a * x2) / (1.0 + a * x2)), 0.0));
	float s = (x >= 0.0) ? e : -e;
	return clamp(0.5 * (1.0 + s), 0.0, 1.0);
}

float eval_area_box_occ(vec2 p_rel, vec2 half_ext, float sigma) {
	float inv_s = 1.0 / max(sigma, 0.01);
	float ox = area_erf01((half_ext.x - p_rel.x) * inv_s) - area_erf01((-half_ext.x - p_rel.x) * inv_s);
	float oz = area_erf01((half_ext.y - p_rel.y) * inv_s) - area_erf01((-half_ext.y - p_rel.y) * inv_s);
	return clamp(ox * oz, 0.0, 1.0);
}

vec2 eval_desk_leg_shadow(vec2 p_xz, vec2 lamp_xz, vec2 leg_xz) {
	vec2 rel = p_xz - leg_xz;
	float leg_dist = length(rel);
	float foot_raw = 1.0 - smoothstep(0.042, 0.26, leg_dist);
	float foot_contact = foot_raw * foot_raw;

	vec2 away_raw = leg_xz - lamp_xz;
	float away_len = length(away_raw);
	vec2 away_dir = (away_len > 0.0001) ? (away_raw / away_len) : vec2(0.0, 1.0);
	vec2 side_dir = vec2(-away_dir.y, away_dir.x);
	float along = dot(rel, away_dir);
	float along_pos = max(along, 0.0);
	float perp = abs(dot(rel, side_dir));

	float half_w = 0.048 + along_pos * 0.44;
	float cross_mask = 1.0 - smoothstep(half_w * 0.22, half_w, perp);
	float forward_mask = smoothstep(-0.04, 0.05, along);
	float len_fade_raw = 1.0 - smoothstep(0.08, 0.74, along_pos);
	float len_fade = len_fade_raw * len_fade_raw;
	float dilution = 0.090 / (0.090 + along_pos * 0.58);
	float leg_tail = clamp(cross_mask * forward_mask * len_fade * dilution, 0.0, 1.0);

	return vec2(leg_tail, foot_contact);
}

vec3 compute_desk_floor_shadow(vec3 p, vec3 lamp_pos) {
	vec3 d = lamp_pos - p;
	if (d.y <= 0.05) {
		return vec3(0.0);
	}
	float light_radius = 0.29;
	float top_occ = 0.0;
	float leg_occ = 0.0;
	float foot_contact_occ = 0.0;

	float t_top = (0.79 - p.y) / d.y;
	if (t_top > 0.0 && t_top < 1.0) {
		vec2 hit_xz = p.xz + d.xz * t_top;
		float horiz_dist = length(hit_xz - p.xz);
		float sigma_plane = clamp(light_radius * t_top + horiz_dist * 0.055 + 0.045, 0.14, 0.52);
		float proj_occ = eval_area_box_occ(hit_xz, vec2(1.10, 0.525), sigma_plane);
		float under_desk_core = eval_area_box_occ(p.xz, vec2(1.00, 0.46), 0.38);

		vec2 q_fragment = abs(p.xz) - vec2(1.10, 0.525);
		float outside_dist = length(max(q_fragment, vec2(0.0)));
		float far_raw = 1.0 - smoothstep(0.95, 3.35, outside_dist);
		float far_fade = far_raw * far_raw;
		top_occ = clamp((proj_occ * mix(0.58, 1.0, under_desk_core) + under_desk_core * 0.16) * far_fade, 0.0, 1.0);
	}

	vec2 l0 = eval_desk_leg_shadow(p.xz, lamp_pos.xz, vec2(-0.985, -0.420));
	vec2 l1 = eval_desk_leg_shadow(p.xz, lamp_pos.xz, vec2(0.985, -0.420));
	vec2 l2 = eval_desk_leg_shadow(p.xz, lamp_pos.xz, vec2(-0.985, 0.420));
	vec2 l3 = eval_desk_leg_shadow(p.xz, lamp_pos.xz, vec2(0.985, 0.420));
	leg_occ = max(max(l0.x, l1.x), max(l2.x, l3.x));
	foot_contact_occ = max(max(l0.y, l1.y), max(l2.y, l3.y));

	return vec3(clamp(top_occ, 0.0, 1.0), clamp(leg_occ, 0.0, 1.0), clamp(foot_contact_occ, 0.0, 1.0));
}

float compute_desk_shadow_attenuation(vec3 desk_shadow, float lit_factor, float intensity, float ambient_floor) {
	float lit = clamp(lit_factor, 0.0, 1.0);
	float eff_floor = clamp(ambient_floor, 0.05, 1.0);
	float body_occ = 1.0 - (1.0 - desk_shadow.x) * (1.0 - desk_shadow.y * 0.72);
	float body_atten = mix(1.0, eff_floor, clamp(body_occ * lit * intensity, 0.0, 1.0));
	float foot_floor = max(eff_floor * 0.74, 0.30);
	float foot_atten = mix(1.0, foot_floor, clamp(desk_shadow.z * lit * intensity, 0.0, 1.0));
	return clamp(min(body_atten, foot_atten), foot_floor, 1.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec2 scaled_uv = UV * uv_scale;
	vec3 col = vec3(1.0);
	if (has_albedo_texture) {
		col = texture(albedo_texture, scaled_uv).rgb;
	}
	float rough = 0.85;
	if (has_roughness_texture) {
		rough = texture(roughness_texture, scaled_uv).r;
	}
	ALBEDO = col;
	ROUGHNESS = clamp(rough, 0.08, 1.0);
	SPECULAR = 0.5;
	METALLIC = 0.0;
	if (has_normal_texture) {
		NORMAL_MAP = texture(normal_texture, scaled_uv).rgb;
		NORMAL_MAP_DEPTH = normal_scale;
	}
}

void light() {
	vec3 N = normalize(NORMAL);
	vec3 L = normalize(LIGHT);
	vec3 V = normalize(VIEW);
	vec3 H = normalize(L + V);
	float ndotl = max(dot(N, L), 0.0);
	float ndotv = max(dot(N, V), 0.0001);
	float ndoth = max(dot(N, H), 0.0);
	float vdoth = max(dot(V, H), 0.0);

	vec3 desk_shadow = compute_desk_floor_shadow(v_world_pos, lamp_world_pos);
	float lit = clamp(lamp_lit_factor, 0.0, 1.0);
	float body_occ = 1.0 - (1.0 - desk_shadow.x) * (1.0 - desk_shadow.y * 0.72);
	float atten = compute_desk_shadow_attenuation(desk_shadow, lit, shadow_intensity, min_ambient_floor);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	float atten_dithered = clamp(atten + dither * 0.5, 0.28, 1.0);
	float occ_eff = clamp(max(body_occ, desk_shadow.z) * lit * shadow_intensity, 0.0, 1.0);

	float bounce_fill = occ_eff * 0.085 * (0.35 + 0.65 * ndotl);
	DIFFUSE_LIGHT += (ndotl * atten_dithered + bounce_fill) * (LIGHT_COLOR / PI) * ATTENUATION;

	float eff_rough = clamp(mix(ROUGHNESS, min(ROUGHNESS + 0.10, 0.94), occ_eff * 0.45), 0.08, 1.0);
	float alpha = max(eff_rough * eff_rough, 0.0064);
	float a2 = alpha * alpha;
	float d_denom = ndoth * ndoth * (a2 - 1.0) + 1.0;
	float D = a2 / max(PI * d_denom * d_denom, 0.0001);
	float k = alpha * 0.5;
	float vis = 0.25 / max((ndotv * (1.0 - k) + k) * (ndotl * (1.0 - k) + k), 0.0001);
	float F = 0.04 + 0.96 * pow(1.0 - vdoth, 5.0);
	float spec_brdf = D * vis * F * ndotl;

	float spec_atten = mix(1.0, max(min_ambient_floor * 0.92, 0.36), occ_eff);
	float foot_spec_atten = mix(1.0, 0.26, clamp(desk_shadow.z * lit * shadow_intensity, 0.0, 1.0));
	SPECULAR_LIGHT += spec_brdf * LIGHT_COLOR * ATTENUATION * min(spec_atten, foot_spec_atten);
}
"""

const DESK_SHADOW_MULTIPLY_SHADER_CODE: String = """shader_type spatial;
render_mode blend_mul, depth_draw_never, cull_back, unshaded, fog_disabled;

uniform vec3 lamp_world_pos = vec3(0.54, 1.34, 0.04);
uniform float lamp_lit_factor : hint_range(0.0, 1.0) = 1.0;
uniform float shadow_intensity : hint_range(0.0, 1.0) = 0.86;
uniform float min_ambient_floor : hint_range(0.05, 1.0) = 0.38;

varying vec3 v_world_pos;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

float area_erf01(float u) {
	float x = clamp(u, -4.0, 4.0);
	float x2 = x * x;
	float a = 0.147;
	float e = sqrt(max(1.0 - exp(-x2 * (1.27323954 + a * x2) / (1.0 + a * x2)), 0.0));
	float s = (x >= 0.0) ? e : -e;
	return clamp(0.5 * (1.0 + s), 0.0, 1.0);
}

float eval_area_box_occ(vec2 p_rel, vec2 half_ext, float sigma) {
	float inv_s = 1.0 / max(sigma, 0.01);
	float ox = area_erf01((half_ext.x - p_rel.x) * inv_s) - area_erf01((-half_ext.x - p_rel.x) * inv_s);
	float oz = area_erf01((half_ext.y - p_rel.y) * inv_s) - area_erf01((-half_ext.y - p_rel.y) * inv_s);
	return clamp(ox * oz, 0.0, 1.0);
}

vec2 eval_desk_leg_shadow(vec2 p_xz, vec2 lamp_xz, vec2 leg_xz) {
	vec2 rel = p_xz - leg_xz;
	float leg_dist = length(rel);
	float foot_raw = 1.0 - smoothstep(0.042, 0.26, leg_dist);
	float foot_contact = foot_raw * foot_raw;

	vec2 away_raw = leg_xz - lamp_xz;
	float away_len = length(away_raw);
	vec2 away_dir = (away_len > 0.0001) ? (away_raw / away_len) : vec2(0.0, 1.0);
	vec2 side_dir = vec2(-away_dir.y, away_dir.x);
	float along = dot(rel, away_dir);
	float along_pos = max(along, 0.0);
	float perp = abs(dot(rel, side_dir));

	float half_w = 0.048 + along_pos * 0.44;
	float cross_mask = 1.0 - smoothstep(half_w * 0.22, half_w, perp);
	float forward_mask = smoothstep(-0.04, 0.05, along);
	float len_fade_raw = 1.0 - smoothstep(0.08, 0.74, along_pos);
	float len_fade = len_fade_raw * len_fade_raw;
	float dilution = 0.090 / (0.090 + along_pos * 0.58);
	float leg_tail = clamp(cross_mask * forward_mask * len_fade * dilution, 0.0, 1.0);

	return vec2(leg_tail, foot_contact);
}

vec3 compute_desk_floor_shadow(vec3 p, vec3 lamp_pos) {
	vec3 d = lamp_pos - p;
	if (d.y <= 0.05) {
		return vec3(0.0);
	}
	float light_radius = 0.29;
	float top_occ = 0.0;
	float leg_occ = 0.0;
	float foot_contact_occ = 0.0;

	float t_top = (0.79 - p.y) / d.y;
	if (t_top > 0.0 && t_top < 1.0) {
		vec2 hit_xz = p.xz + d.xz * t_top;
		float horiz_dist = length(hit_xz - p.xz);
		float sigma_plane = clamp(light_radius * t_top + horiz_dist * 0.055 + 0.045, 0.14, 0.52);
		float proj_occ = eval_area_box_occ(hit_xz, vec2(1.10, 0.525), sigma_plane);
		float under_desk_core = eval_area_box_occ(p.xz, vec2(1.00, 0.46), 0.38);

		vec2 q_fragment = abs(p.xz) - vec2(1.10, 0.525);
		float outside_dist = length(max(q_fragment, vec2(0.0)));
		float far_raw = 1.0 - smoothstep(0.95, 3.35, outside_dist);
		float far_fade = far_raw * far_raw;
		top_occ = clamp((proj_occ * mix(0.58, 1.0, under_desk_core) + under_desk_core * 0.16) * far_fade, 0.0, 1.0);
	}

	vec2 l0 = eval_desk_leg_shadow(p.xz, lamp_pos.xz, vec2(-0.985, -0.420));
	vec2 l1 = eval_desk_leg_shadow(p.xz, lamp_pos.xz, vec2(0.985, -0.420));
	vec2 l2 = eval_desk_leg_shadow(p.xz, lamp_pos.xz, vec2(-0.985, 0.420));
	vec2 l3 = eval_desk_leg_shadow(p.xz, lamp_pos.xz, vec2(0.985, 0.420));
	leg_occ = max(max(l0.x, l1.x), max(l2.x, l3.x));
	foot_contact_occ = max(max(l0.y, l1.y), max(l2.y, l3.y));

	return vec3(clamp(top_occ, 0.0, 1.0), clamp(leg_occ, 0.0, 1.0), clamp(foot_contact_occ, 0.0, 1.0));
}

float compute_desk_shadow_attenuation(vec3 desk_shadow, float lit_factor, float intensity, float ambient_floor) {
	float lit = clamp(lit_factor, 0.0, 1.0);
	float eff_floor = clamp(ambient_floor, 0.05, 1.0);
	float body_occ = 1.0 - (1.0 - desk_shadow.x) * (1.0 - desk_shadow.y * 0.72);
	float body_atten = mix(1.0, eff_floor, clamp(body_occ * lit * intensity, 0.0, 1.0));
	float foot_floor = max(eff_floor * 0.74, 0.30);
	float foot_atten = mix(1.0, foot_floor, clamp(desk_shadow.z * lit * intensity, 0.0, 1.0));
	return clamp(min(body_atten, foot_atten), foot_floor, 1.0);
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
}

void fragment() {
	vec3 desk_shadow = compute_desk_floor_shadow(v_world_pos, lamp_world_pos);
	float atten = compute_desk_shadow_attenuation(desk_shadow, lamp_lit_factor, shadow_intensity, min_ambient_floor);
	float dither = bayer4(ivec2(FRAGCOORD.xy)) / 255.0;
	ALBEDO = vec3(clamp(atten + dither * 0.5, 0.28, 1.0));
}
"""

const SHELF_PROJECTED_SHADOW_SHADER_CODE: String = """shader_type spatial;
render_mode blend_mix, depth_draw_never, cull_disabled, unshaded;

uniform vec4 shadow_color : source_color = vec4(0.025, 0.018, 0.014, 1.0);
uniform vec3 lamp_world_pos = vec3(0.54, 1.34, 0.04);
uniform float lamp_lit_factor : hint_range(0.0, 1.0) = 1.0;
uniform float contact_opacity : hint_range(0.0, 1.0) = 0.56;
uniform float projected_opacity : hint_range(0.0, 1.0) = 0.48;

varying vec3 v_world_pos;
varying vec3 v_shelf_center;
varying vec3 v_shelf_right;
varying vec3 v_shelf_fwd;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

void vertex() {
	v_world_pos = (MODEL_MATRIX * vec4(VERTEX, 1.0)).xyz;
	v_shelf_center = MODEL_MATRIX[3].xyz;
	v_shelf_right = normalize(MODEL_MATRIX[0].xyz);
	v_shelf_fwd = normalize(MODEL_MATRIX[2].xyz);
}

void fragment() {
	vec3 rel = v_world_pos - v_shelf_center;
	vec3 r_axis = normalize(v_shelf_right);
	vec3 f_axis = normalize(v_shelf_fwd);
	vec2 local_xz = vec2(dot(rel, r_axis), dot(rel, f_axis));

	vec2 half_shelf = vec2(0.95, 0.21);
	vec2 q_base = abs(local_xz) - half_shelf;
	float sdf_base = length(max(q_base, vec2(0.0))) + min(max(q_base.x, q_base.y), 0.0);
	float contact_alpha = (1.0 - smoothstep(-0.04, 0.16, sdf_base)) * contact_opacity;

	vec2 away_world = v_shelf_center.xz - lamp_world_pos.xz;
	float dist_lamp = length(away_world);
	vec2 away_dir_w = (dist_lamp > 0.001) ? (away_world / dist_lamp) : vec2(0.0, 1.0);
	vec2 away_local_raw = vec2(dot(away_dir_w, r_axis.xz), dot(away_dir_w, f_axis.xz));
	float away_local_len = length(away_local_raw);
	vec2 away_local = (away_local_len > 0.001) ? (away_local_raw / away_local_len) : vec2(0.0, 1.0);

	float shadow_len = clamp(1.25 + dist_lamp * 0.14, 1.40, 2.35);
	float t_s = clamp(dot(local_xz, away_local), 0.0, shadow_len);
	vec2 shifted = local_xz - away_local * t_s;
	vec2 q_proj = abs(shifted) - half_shelf;
	float sdf_proj = length(max(q_proj, vec2(0.0))) + min(max(q_proj.x, q_proj.y), 0.0);
	float t_norm = clamp(t_s / max(shadow_len, 0.01), 0.0, 1.0);
	float penumbra = mix(0.08, 0.52, t_norm);
	float proj_shape = 1.0 - smoothstep(-0.04, penumbra, sdf_proj);
	float tail_fade = pow(clamp(1.0 - t_norm, 0.0, 1.0), 1.45);
	float lamp_range_fade = 1.0 - smoothstep(10.5, 16.0, dist_lamp);
	float lit = clamp(lamp_lit_factor, 0.0, 1.0);
	float proj_alpha = proj_shape * tail_fade * lamp_range_fade * projected_opacity * lit;

	vec2 uv_c = abs(UV * 2.0 - vec2(1.0));
	float quad_edge_fade = 1.0 - smoothstep(0.84, 0.99, max(uv_c.x, uv_c.y));
	float alpha = max(contact_alpha * mix(0.45, 1.0, lit), proj_alpha) * quad_edge_fade;
	float dither = (bayer4(ivec2(FRAGCOORD.xy)) / 255.0) * step(0.001, alpha);

	ALBEDO = shadow_color.rgb;
	ALPHA = clamp(alpha + dither, 0.0, 0.72);
}
"""

const PREWARM_KIND_WOOD: String = "wood"
const PREWARM_KIND_BOOK_COVER: String = "book_cover"
const PREWARM_KIND_PAPER: String = "paper"

# Paleta sóbria de biblioteca escura (8 variantes fixas no pool compartilhado)
const BOOK_COVER_VARIANTS: Array[Dictionary] = [
	{
		"variant_index": 0,
		"style": ProceduralTextureBakery.COVER_STYLE_LEATHER,
		"base_color": Color(0.25, 0.145, 0.095, 1.0),
	},
	{
		"variant_index": 1,
		"style": ProceduralTextureBakery.COVER_STYLE_LINEN,
		"base_color": Color(0.28, 0.115, 0.125, 1.0),
	},
	{
		"variant_index": 2,
		"style": ProceduralTextureBakery.COVER_STYLE_LEATHER,
		"base_color": Color(0.135, 0.215, 0.155, 1.0),
	},
	{
		"variant_index": 3,
		"style": ProceduralTextureBakery.COVER_STYLE_LINEN,
		"base_color": Color(0.115, 0.185, 0.235, 1.0),
	},
	{
		"variant_index": 4,
		"style": ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
		"base_color": Color(0.165, 0.175, 0.195, 1.0),
	},
	{
		"variant_index": 5,
		"style": ProceduralTextureBakery.COVER_STYLE_LEATHER,
		"base_color": Color(0.31, 0.195, 0.115, 1.0),
	},
	{
		"variant_index": 6,
		"style": ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
		"base_color": Color(0.275, 0.225, 0.155, 1.0),
	},
	{
		"variant_index": 7,
		"style": ProceduralTextureBakery.COVER_STYLE_LINEN,
		"base_color": Color(0.215, 0.135, 0.195, 1.0),
	},
]

var _material_cache: Dictionary = {}
var _aux_shader_pass_cache: Dictionary = {}
var _shelf_book_arrays_cache: Dictionary = {}

var _prewarm_mutex: Mutex = Mutex.new()
var _prewarm_cancel_requested: bool = false
var _prewarm_active: bool = false
var _prewarm_completed: bool = false
var _prewarm_target_keys: Array[String] = []
var _prewarm_tasks: Array[Dictionary] = []
var _prewarm_upload_queue: Array[Dictionary] = []
var _prewarm_pending_maps: Dictionary = {}


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		if _prewarm_mutex is Mutex:
			_prewarm_mutex.lock()
			_prewarm_cancel_requested = true
			_prewarm_mutex.unlock()
		else:
			_prewarm_cancel_requested = true
		for task_entry: Dictionary in _prewarm_tasks:
			var task_id: int = int(task_entry.get("task_id", -1))
			if task_id >= 0:
				WorkerThreadPool.wait_for_task_completion(task_id)
		_prewarm_tasks.clear()
		_prewarm_upload_queue.clear()
		_prewarm_pending_maps.clear()
		_prewarm_target_keys.clear()
		_prewarm_active = false
		_prewarm_completed = false


func clear_cache() -> void:
	shutdown_prewarm()
	_material_cache.clear()
	_aux_shader_pass_cache.clear()
	_shelf_book_arrays_cache.clear()


func get_cache_size() -> int:
	return _material_cache.size()


func start_prewarm_library_assets(
	shelf_wood_size: int = 512,
	cover_tex_size: int = 256,
	paper_tex_size: int = 256
) -> void:
	if _prewarm_active or _prewarm_completed:
		return

	var safe_shelf_size: int = ProceduralTextureBakery.clamp_tex_size(shelf_wood_size)
	var safe_cover_size: int = ProceduralTextureBakery.clamp_tex_size(cover_tex_size)
	var safe_paper_size: int = ProceduralTextureBakery.clamp_tex_size(paper_tex_size)

	var planned_jobs: Array[Dictionary] = []

	# 1. Madeira das estantes (shelf_wood)
	var shelf_key: String = "wood:%s:%d" % [ProceduralTextureBakery.WOOD_PRESET_SHELF, safe_shelf_size]
	planned_jobs.append({
		"kind": PREWARM_KIND_WOOD,
		"cache_key": shelf_key,
		"preset": ProceduralTextureBakery.WOOD_PRESET_SHELF,
		"seed_val": SEED_SHELF_WOOD,
		"tex_size": safe_shelf_size,
		"maps": {},
		"baked": false,
	})

	# 2. Pool finito completo de capas de livros (0 .. BOOK_VARIANT_COUNT - 1)
	for variant_idx: int in range(BOOK_VARIANT_COUNT):
		var template: Dictionary = BOOK_COVER_VARIANTS[variant_idx]
		var cover_key: String = "book_cover:%d:%d" % [variant_idx, safe_cover_size]
		planned_jobs.append({
			"kind": PREWARM_KIND_BOOK_COVER,
			"cache_key": cover_key,
			"variant_index": variant_idx,
			"style": str(template["style"]),
			"base_color": template["base_color"] as Color,
			"seed_val": SEED_BOOK_COVER_BASE + variant_idx * 19,
			"tex_size": safe_cover_size,
			"maps": {},
			"baked": false,
		})

	# 3. Papéis de corte (page_edges) e página aberta (paper_page -> open_page)
	var paper_kinds: Array[String] = [
		ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES,
		ProceduralTextureBakery.PAPER_KIND_PAPER_PAGE,
	]
	for raw_paper_kind: String in paper_kinds:
		var resolved_paper: String = ProceduralTextureBakery.normalize_paper_kind(raw_paper_kind)
		var is_edges: bool = resolved_paper == ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES
		var paper_key: String = "paper:%s:%d" % [resolved_paper, safe_paper_size]
		planned_jobs.append({
			"kind": PREWARM_KIND_PAPER,
			"cache_key": paper_key,
			"paper_kind": resolved_paper,
			"seed_val": SEED_PAGE_EDGES if is_edges else SEED_OPEN_PAGE,
			"tex_size": safe_paper_size,
			"maps": {},
			"baked": false,
		})

	_prewarm_target_keys.clear()
	_prewarm_tasks.clear()
	_prewarm_upload_queue.clear()
	_prewarm_pending_maps.clear()

	_set_prewarm_cancelled(false)

	var seen_keys: Dictionary = {}
	for job: Dictionary in planned_jobs:
		var cache_key: String = str(job["cache_key"])
		if seen_keys.has(cache_key):
			continue
		seen_keys[cache_key] = true
		_prewarm_target_keys.append(cache_key)
		if _material_cache.has(cache_key):
			continue
		var task_id: int = WorkerThreadPool.add_task(
			Callable(self, "_prewarm_worker_task").bind(job),
			false,
			"Prewarm_" + cache_key
		)
		_prewarm_tasks.append({
			"task_id": task_id,
			"cache_key": cache_key,
			"job": job,
		})

	if _prewarm_tasks.is_empty():
		_prewarm_active = false
		_prewarm_completed = true
	else:
		_prewarm_active = true
		_prewarm_completed = false


func poll_prewarm_step(max_uploads: int = 1) -> bool:
	if _prewarm_completed:
		return true
	if not _prewarm_active and _prewarm_tasks.is_empty() and _prewarm_upload_queue.is_empty():
		return false

	# 1. Recolhe tasks concluídas no WorkerThreadPool (sempre com wait_for_task_completion)
	var remaining_tasks: Array[Dictionary] = []
	for task_entry: Dictionary in _prewarm_tasks:
		var task_id: int = int(task_entry["task_id"])
		if WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
			var cache_key: String = str(task_entry.get("cache_key", ""))
			var job: Dictionary = task_entry["job"] as Dictionary
			if bool(job.get("baked", false)) and not _material_cache.has(cache_key) and not _prewarm_pending_maps.has(cache_key):
				_prewarm_pending_maps[cache_key] = job["maps"]
				_prewarm_upload_queue.append(job)
		else:
			remaining_tasks.append(task_entry)
	_prewarm_tasks = remaining_tasks

	# 2. Faz upload fatiado de ImageTexture + StandardMaterial3D na main thread
	var safe_max_uploads: int = maxi(max_uploads, 1)
	var uploads_done: int = 0
	while uploads_done < safe_max_uploads and not _prewarm_upload_queue.is_empty():
		var job: Dictionary = _prewarm_upload_queue.pop_front() as Dictionary
		var cache_key: String = str(job["cache_key"])
		if _material_cache.has(cache_key):
			_prewarm_pending_maps.erase(cache_key)
			continue

		var maps: Dictionary = {}
		if _prewarm_pending_maps.has(cache_key):
			maps = _prewarm_pending_maps[cache_key] as Dictionary
			_prewarm_pending_maps.erase(cache_key)
		elif job.get("maps", null) is Dictionary:
			maps = job["maps"] as Dictionary

		if maps.is_empty():
			continue

		var mat: StandardMaterial3D = _materialize_prewarm_job(job, maps)
		if mat != null:
			_material_cache[cache_key] = mat
			uploads_done += 1

	# 3. Atualiza conclusão quando não restam tasks nem uploads pendentes
	if _prewarm_tasks.is_empty() and _prewarm_upload_queue.is_empty():
		_prewarm_pending_maps.clear()
		_prewarm_active = false
		_prewarm_completed = true
		return true

	return false


func is_prewarm_ready() -> bool:
	return _prewarm_completed and _prewarm_tasks.is_empty() and _prewarm_upload_queue.is_empty()


func get_prewarm_progress() -> float:
	if _prewarm_completed:
		return 1.0
	if _prewarm_target_keys.is_empty():
		return 0.0

	var cached_count: int = 0
	var baked_pending_count: int = 0
	for cache_key: String in _prewarm_target_keys:
		if _material_cache.has(cache_key):
			cached_count += 1
		elif _prewarm_pending_maps.has(cache_key):
			baked_pending_count += 1

	var weighted_done: float = float(cached_count) + float(baked_pending_count) * 0.5
	var ratio: float = weighted_done / float(_prewarm_target_keys.size())
	return clampf(ratio, 0.0, 0.99)


func shutdown_prewarm() -> void:
	_set_prewarm_cancelled(true)

	for task_entry: Dictionary in _prewarm_tasks:
		var task_id: int = int(task_entry["task_id"])
		WorkerThreadPool.wait_for_task_completion(task_id)

	_prewarm_tasks.clear()
	_prewarm_upload_queue.clear()
	_prewarm_pending_maps.clear()
	_prewarm_target_keys.clear()
	_prewarm_active = false
	_prewarm_completed = false

	_set_prewarm_cancelled(false)


func get_wood_material(
	preset: String,
	tex_size: int = -1
) -> StandardMaterial3D:
	var resolved_preset: String = ProceduralTextureBakery.normalize_wood_preset(preset)
	var is_desk: bool = resolved_preset == ProceduralTextureBakery.WOOD_PRESET_DESK
	var is_floor: bool = resolved_preset == ProceduralTextureBakery.WOOD_PRESET_FLOOR

	var requested_size: int = tex_size
	if requested_size == -1:
		requested_size = FLOOR_DEFAULT_TEX_SIZE if is_floor else (DESK_DEFAULT_TEX_SIZE if is_desk else DEFAULT_TEX_SIZE)
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(requested_size)

	var cache_key: String = "wood:%s:%d" % [resolved_preset, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var maps: Dictionary = _consume_prewarmed_maps(cache_key)
	var already_mipmapped: bool = not maps.is_empty()
	if not already_mipmapped:
		var seed_val: int = SEED_DESK_WOOD if is_desk else (SEED_FLOOR_WOOD if is_floor else SEED_SHELF_WOOD)
		maps = ProceduralTextureBakery.bake_wood_maps(resolved_preset, seed_val, safe_size)

	var mat: StandardMaterial3D = _finalize_wood_material(resolved_preset, maps, already_mipmapped)
	_material_cache[cache_key] = mat
	return mat


func get_paper_material(
	kind: String,
	tex_size: int = DEFAULT_TEX_SIZE
) -> StandardMaterial3D:
	var resolved_kind: String = ProceduralTextureBakery.normalize_paper_kind(kind)
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "paper:%s:%d" % [resolved_kind, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var maps: Dictionary = _consume_prewarmed_maps(cache_key)
	var already_mipmapped: bool = not maps.is_empty()
	if not already_mipmapped:
		var is_edges: bool = resolved_kind == ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES
		var seed_val: int = SEED_PAGE_EDGES if is_edges else SEED_OPEN_PAGE
		maps = ProceduralTextureBakery.bake_paper_maps(resolved_kind, seed_val, safe_size)

	var mat: StandardMaterial3D = _finalize_paper_material(resolved_kind, maps, already_mipmapped)
	_material_cache[cache_key] = mat
	return mat


func create_live_page_material(
	page_image: Image,
	base_paper_tex_size: int = DEFAULT_TEX_SIZE,
	reading_normal_scale: float = -1.0
) -> StandardMaterial3D:
	var base_mat: StandardMaterial3D = get_paper_material(
		ProceduralTextureBakery.PAPER_KIND_OPEN_PAGE,
		base_paper_tex_size
	)
	if page_image == null or page_image.is_empty():
		return base_mat

	var live_mat: StandardMaterial3D = base_mat.duplicate() as StandardMaterial3D
	var upload_img: Image = page_image
	if not upload_img.has_mipmaps():
		upload_img = page_image.duplicate() as Image
		if upload_img.is_compressed():
			upload_img.decompress()
		upload_img.generate_mipmaps(false)

	live_mat.albedo_color = Color.WHITE
	live_mat.albedo_texture = ImageTexture.create_from_image(upload_img)
	live_mat.vertex_color_use_as_albedo = true
	live_mat.vertex_color_is_srgb = false
	live_mat.metallic = 0.0
	live_mat.metallic_specular = LIVE_PAGE_METALLIC_SPECULAR
	live_mat.roughness = maxf(base_mat.roughness, LIVE_PAGE_ROUGHNESS)
	live_mat.normal_enabled = true
	if reading_normal_scale >= 0.0:
		live_mat.normal_scale = clampf(reading_normal_scale, 0.0, 0.25)
	live_mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	return live_mat


func get_metal_specular_fresnel_pass_material(is_brass: bool = true) -> ShaderMaterial:
	var cache_key: String = "metal_spec_fresnel:brass" if is_brass else "metal_spec_fresnel:metal"
	if _aux_shader_pass_cache.has(cache_key):
		return _aux_shader_pass_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = METAL_SPECULAR_FRESNEL_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("lamp_world_pos", Vector3(0.54, 1.34, 0.04))
	mat.set_shader_parameter("lamp_lit_factor", 1.0)
	if is_brass:
		mat.set_shader_parameter("specular_tint", Color(1.0, 0.82, 0.48))
		mat.set_shader_parameter("rim_tint", Color(0.92, 0.72, 0.38))
		mat.set_shader_parameter("specular_strength", 0.34)
		mat.set_shader_parameter("rim_strength", 0.16)
		mat.set_shader_parameter("shininess", 42.0)
		mat.set_shader_parameter("f0", 0.78)
	else:
		mat.set_shader_parameter("specular_tint", Color(0.95, 0.76, 0.46))
		mat.set_shader_parameter("rim_tint", Color(0.76, 0.60, 0.36))
		mat.set_shader_parameter("specular_strength", 0.24)
		mat.set_shader_parameter("rim_strength", 0.12)
		mat.set_shader_parameter("shininess", 32.0)
		mat.set_shader_parameter("f0", 0.68)

	_aux_shader_pass_cache[cache_key] = mat
	return mat


func get_lamp_metal_material(tex_size: int = DEFAULT_TEX_SIZE) -> StandardMaterial3D:
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "lamp_metal:%d" % safe_size
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var maps: Dictionary = ProceduralTextureBakery.bake_brushed_metal_maps(
		LAMP_METAL_BASE_COLOR,
		SEED_LAMP_METAL,
		safe_size
	)
	var mat: StandardMaterial3D = _build_pbr_material(maps, 0.32, 0.78, true)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	mat.next_pass = get_metal_specular_fresnel_pass_material(false)
	_material_cache[cache_key] = mat
	return mat


func get_lamp_brass_material(tex_size: int = DEFAULT_TEX_SIZE) -> StandardMaterial3D:
	var safe_size: int = clampi(ProceduralTextureBakery.clamp_tex_size(tex_size), ProceduralTextureBakery.MIN_TEX_SIZE, 256)
	var cache_key: String = "lamp_brass:%d" % safe_size
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var total_pixels: int = safe_size * safe_size
	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels)
	heights.resize(total_pixels)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = SEED_LAMP_BRASS
	var row_jitter: PackedFloat32Array = PackedFloat32Array()
	row_jitter.resize(safe_size)
	for y: int in range(safe_size):
		row_jitter[y] = rng.randf_range(-1.0, 1.0)

	var inv_size: float = 1.0 / float(safe_size)
	var base_r: float = LAMP_BRASS_BASE_COLOR.r
	var base_g: float = LAMP_BRASS_BASE_COLOR.g
	var base_b: float = LAMP_BRASS_BASE_COLOR.b

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_off: int = y * safe_size
		var rj: float = row_jitter[y]
		var band: float = sin(v * 38.0 * TAU) * 0.14 + rj * 0.18
		for x: int in range(safe_size):
			var u: float = float(x) * inv_size
			var idx: int = row_off + x
			var patina: float = sin(u * 4.0 * TAU + v * 2.0 * TAU) * cos(u * 3.0 * TAU - v * 5.0 * TAU)
			var grain: float = sin(u * 6.0 * TAU + rj * 1.9) * 0.08
			var brush: float = clampf(0.56 + band * 0.45 + grain + patina * 0.09, 0.0, 1.0)
			heights[idx] = brush

			var shade: float = lerpf(0.76, 1.14, brush)
			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(clampf(base_r * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 1] = clampi(int(clampf(base_g * shade * (0.97 + 0.04 * patina), 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 2] = clampi(int(clampf(base_b * shade * (0.94 + 0.06 * patina), 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 3] = 255

			# Mantém roughness_texture em [0.78..1.0] para que mat.roughness = 0.35 resulte em ~0.27..0.35 efetivo
			var r_mod: float = clampf(0.78 + (1.0 - brush) * 0.22, 0.78, 1.0)
			rough_bytes[idx] = clampi(int(r_mod * 255.0 + 0.5), 0, 255)

	var maps: Dictionary = {
		"albedo": Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes),
		"roughness": Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes),
		"normal": ProceduralTextureBakery.height_to_normal_image(heights, safe_size, safe_size, 1.3, true),
	}
	var mat: StandardMaterial3D = _build_pbr_material(maps, 0.36, 0.74, true)
	mat.roughness = 0.35
	mat.metallic = 0.74
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	mat.next_pass = get_metal_specular_fresnel_pass_material(true)
	_material_cache[cache_key] = mat
	return mat


func get_lamp_shade_outer_material(tex_size: int = DEFAULT_TEX_SIZE) -> StandardMaterial3D:
	var safe_size: int = clampi(ProceduralTextureBakery.clamp_tex_size(tex_size), ProceduralTextureBakery.MIN_TEX_SIZE, 256)
	var cache_key: String = "lamp_shade_outer:%d" % safe_size
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var total_pixels: int = safe_size * safe_size
	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels)
	heights.resize(total_pixels)

	var inv_size: float = 1.0 / float(safe_size)
	var base_r: float = LAMP_SHADE_OUTER_BASE_COLOR.r
	var base_g: float = LAMP_SHADE_OUTER_BASE_COLOR.g
	var base_b: float = LAMP_SHADE_OUTER_BASE_COLOR.b
	var pleats: float = 28.0
	var warp_freq: float = float(maxi(24, safe_size / 2))

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_off: int = y * safe_size
		var weft: float = sin(v * warp_freq * TAU) * 0.5 + 0.5
		var rim_fade: float = lerpf(0.84, 1.0, sin(clampf(v, 0.0, 1.0) * PI))
		for x: int in range(safe_size):
			var u: float = float(x) * inv_size
			var idx: int = row_off + x
			var pleat: float = sin(u * pleats * TAU) * 0.5 + 0.5
			var warp: float = sin(u * warp_freq * 0.85 * TAU) * 0.5 + 0.5
			var weave: float = (warp * 0.5 + weft * 0.5) * 0.18
			var h: float = clampf(pleat * 0.72 + weave + 0.08, 0.0, 1.0)
			heights[idx] = h

			var shade: float = lerpf(0.74, 1.18, h) * rim_fade
			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(clampf(base_r * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 1] = clampi(int(clampf(base_g * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 2] = clampi(int(clampf(base_b * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 3] = 255

			var r_mod: float = clampf(0.80 + (1.0 - pleat) * 0.14 + (1.0 - weft) * 0.06, 0.80, 1.0)
			rough_bytes[idx] = clampi(int(r_mod * 255.0 + 0.5), 0, 255)

	var maps: Dictionary = {
		"albedo": Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes),
		"roughness": Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes),
		"normal": ProceduralTextureBakery.height_to_normal_image(heights, safe_size, safe_size, 1.75, true),
	}
	var mat: StandardMaterial3D = _build_pbr_material(maps, 0.42, 0.0, true)
	mat.roughness = 0.62
	mat.metallic = 0.0
	mat.emission_enabled = true
	mat.emission = LAMP_SHADE_OUTER_EMISSION
	mat.emission_energy_multiplier = 0.22
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	_material_cache[cache_key] = mat
	return mat


func get_lamp_shade_inner_material(tex_size: int = DEFAULT_TEX_SIZE) -> StandardMaterial3D:
	var safe_size: int = clampi(ProceduralTextureBakery.clamp_tex_size(tex_size), ProceduralTextureBakery.MIN_TEX_SIZE, 256)
	var cache_key: String = "lamp_shade_inner:%d" % safe_size
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var maps: Dictionary = ProceduralTextureBakery.bake_paper_maps(
		ProceduralTextureBakery.PAPER_KIND_OPEN_PAGE,
		SEED_OPEN_PAGE + 41,
		safe_size
	)
	var mat: StandardMaterial3D = _build_pbr_material(maps, 0.25, 0.0, true)
	mat.albedo_color = LAMP_SHADE_INNER_ALBEDO
	mat.metallic = 0.0
	mat.roughness = 0.72
	mat.emission_enabled = true
	mat.emission = LAMP_SHADE_INNER_EMISSION
	mat.emission_energy_multiplier = 1.05
	mat.cull_mode = BaseMaterial3D.CULL_BACK
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	_material_cache[cache_key] = mat
	return mat


func get_recent_book_cover_material(
	book_key: String,
	dominant_color_hex: String = "",
	tex_size: int = DEFAULT_TEX_SIZE
) -> StandardMaterial3D:
	var safe_size: int = clampi(ProceduralTextureBakery.clamp_tex_size(tex_size), ProceduralTextureBakery.MIN_TEX_SIZE, 256)
	var base_mat: StandardMaterial3D = get_book_cover_material(book_key, safe_size)
	var clean_hex: String = dominant_color_hex.strip_edges()
	if clean_hex.is_empty() or not Color.html_is_valid(clean_hex):
		return base_mat

	var cache_key: String = "recent_book_cover:%s:%s:%d" % [book_key.strip_edges(), clean_hex.to_lower(), safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var tinted: StandardMaterial3D = base_mat.duplicate() as StandardMaterial3D
	var dom_col: Color = Color.html(clean_hex)
	tinted.albedo_color = dom_col.lerp(Color(0.88, 0.84, 0.78, 1.0), 0.28)
	_material_cache[cache_key] = tinted
	return tinted


func get_bookmark_ribbon_material(tex_size: int = 64) -> StandardMaterial3D:
	var safe_size: int = clampi(ProceduralTextureBakery.clamp_tex_size(tex_size), ProceduralTextureBakery.MIN_TEX_SIZE, 128)
	var cache_key: String = "bookmark_ribbon:%d" % safe_size
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var total_pixels: int = safe_size * safe_size
	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels)
	heights.resize(total_pixels)

	var inv_size: float = 1.0 / float(safe_size)
	var base_r: float = BOOKMARK_RIBBON_BASE_COLOR.r
	var base_g: float = BOOKMARK_RIBBON_BASE_COLOR.g
	var base_b: float = BOOKMARK_RIBBON_BASE_COLOR.b

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_off: int = y * safe_size
		var rib_v: float = sin(v * 20.0 * TAU) * 0.5 + 0.5
		for x: int in range(safe_size):
			var u: float = float(x) * inv_size
			var idx: int = row_off + x
			var edge_hem: float = 1.0 if (u < 0.08 or u > 0.92) else 0.0
			var silk: float = sin(u * 14.0 * TAU) * 0.5 + 0.5
			var h: float = clampf(0.45 + rib_v * 0.28 + silk * 0.12 + edge_hem * 0.15, 0.0, 1.0)
			heights[idx] = h

			var shade: float = lerpf(0.84, 1.14, h) * (0.88 if edge_hem > 0.5 else 1.0)
			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(clampf(base_r * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 1] = clampi(int(clampf(base_g * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 2] = clampi(int(clampf(base_b * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 3] = 255

			var r_mod: float = clampf(0.82 + (1.0 - silk) * 0.18, 0.82, 1.0)
			rough_bytes[idx] = clampi(int(r_mod * 255.0 + 0.5), 0, 255)

	var maps: Dictionary = {
		"albedo": Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes),
		"roughness": Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes),
		"normal": ProceduralTextureBakery.height_to_normal_image(heights, safe_size, safe_size, 1.1, true),
	}
	var mat: StandardMaterial3D = _build_pbr_material(maps, 0.28, 0.0, true)
	mat.roughness = 0.56
	mat.metallic = 0.0
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	_material_cache[cache_key] = mat
	return mat


func get_lamp_light_cone_material() -> ShaderMaterial:
	var cache_key: String = "lamp_light_cone"
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = LAMP_LIGHT_CONE_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = 1
	mat.set_shader_parameter("cone_color", LAMP_CONE_COLOR)
	mat.set_shader_parameter("cone_intensity", LAMP_CONE_INTENSITY)
	mat.set_shader_parameter("flicker_multiplier", LAMP_CONE_FLICKER_MULTIPLIER)
	mat.set_shader_parameter("fresnel_power", LAMP_CONE_FRESNEL_POWER)
	mat.set_shader_parameter("edge_softness", LAMP_CONE_EDGE_SOFTNESS)

	_material_cache[cache_key] = mat
	return mat


func get_lamp_inner_glow_material() -> StandardMaterial3D:
	var cache_key: String = "lamp_inner_glow"
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color(0.95, 0.78, 0.46, 1.0)
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.74, 0.36, 1.0)
	mat.emission_energy_multiplier = 0.85
	mat.roughness = 0.42
	mat.metallic = 0.25
	mat.cull_mode = BaseMaterial3D.CULL_BACK

	_material_cache[cache_key] = mat
	return mat


func get_contact_shadow_material(
	shape: String = "radial",
	opacity: float = 0.58,
	tex_size: int = DEFAULT_CONTACT_SHADOW_SIZE
) -> StandardMaterial3D:
	var resolved_shape: String = ProceduralTextureBakery.normalize_contact_shadow_shape(shape)
	var safe_opacity: float = clampf(opacity, 0.05, 0.95)
	var opacity_key: int = roundi(safe_opacity * 100.0)
	var safe_size: int = ProceduralTextureBakery.clamp_contact_shadow_size(tex_size)

	var cache_key: String = "contact_shadow:%s:%d:%d" % [resolved_shape, opacity_key, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var shadow_img: Image = ProceduralTextureBakery.bake_contact_shadow_image(resolved_shape, safe_size)
	if shadow_img != null and not shadow_img.is_empty():
		shadow_img.generate_mipmaps(false)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = -1
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.albedo_color = Color(1.0, 1.0, 1.0, safe_opacity)
	if shadow_img != null and not shadow_img.is_empty():
		mat.albedo_texture = ImageTexture.create_from_image(shadow_img)

	_material_cache[cache_key] = mat
	return mat


func get_contact_shadow_sdf_material(
	shape: String = "rounded_rect",
	opacity: float = 0.54
) -> ShaderMaterial:
	var resolved_shape: String = ProceduralTextureBakery.normalize_contact_shadow_shape(shape)
	var safe_opacity: float = clampf(opacity, 0.05, 0.95)
	var opacity_key: int = roundi(safe_opacity * 100.0)
	var cache_key: String = "contact_shadow_sdf:%s:%d" % [resolved_shape, opacity_key]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = CONTACT_SHADOW_SDF_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = -1
	mat.set_shader_parameter("opacity", safe_opacity)
	mat.set_shader_parameter(
		"shape_mode",
		1.0 if resolved_shape == ProceduralTextureBakery.CONTACT_SHADOW_SHAPE_ROUNDED_RECT else 0.0
	)

	_material_cache[cache_key] = mat
	return mat


static func pack_contact_shadow_custom_data(shape: String, opacity: float) -> Color:
	var resolved: String = ProceduralTextureBakery.normalize_contact_shadow_shape(shape)
	var shape_val: float = 1.0 if resolved == ProceduralTextureBakery.CONTACT_SHADOW_SHAPE_ROUNDED_RECT else 0.0
	return Color(clampf(opacity, 0.0, 0.95), 1.0, shape_val, 0.0)


static func pack_shelf_book_custom_data(
	tile_col: int,
	tile_row: int,
	style_index: int,
	highlight: float,
	cover_tint: Color
) -> Color:
	var r: float = clampf(cover_tint.r, 0.01, 0.99)
	var g: float = clampf(cover_tint.g, 0.01, 0.99)
	var b: float = clampf(cover_tint.b, 0.01, 0.99)
	return Color(
		float(maxi(tile_col, 0)) + r,
		float(maxi(tile_row, 0)) + g,
		float(clampi(style_index, 0, 2)) + b,
		clampf(highlight, 0.0, 1.0)
	)


func get_shelf_books_multimesh_material(
	spine_atlas_texture: Texture2D = null,
	tex_size: int = DEFAULT_TEX_SIZE
) -> ShaderMaterial:
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "shelf_books_mm:%d" % safe_size
	if _material_cache.has(cache_key):
		var cached: ShaderMaterial = _material_cache[cache_key] as ShaderMaterial
		cached.set_shader_parameter("atlas_grid_size", Vector2(float(SpineLabelAtlas.GRID_COLS), float(SpineLabelAtlas.GRID_ROWS)))
		if spine_atlas_texture != null:
			cached.set_shader_parameter("spine_atlas", spine_atlas_texture)
			cached.set_shader_parameter("has_spine_atlas", true)
		elif cached.get_shader_parameter("spine_atlas") == null:
			cached.set_shader_parameter("has_spine_atlas", false)
		return cached

	var arrays_bundle: Dictionary = _get_or_build_shelf_book_texture_arrays(safe_size)
	var shader: Shader = Shader.new()
	shader.code = SHELF_BOOKS_MULTIMESH_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("albedo_array", arrays_bundle.get("albedo_array", null))
	mat.set_shader_parameter("orm_array", arrays_bundle.get("orm_array", null))
	mat.set_shader_parameter("normal_array", arrays_bundle.get("normal_array", null))
	mat.set_shader_parameter("atlas_grid_size", Vector2(float(SpineLabelAtlas.GRID_COLS), float(SpineLabelAtlas.GRID_ROWS)))
	var has_atlas: bool = spine_atlas_texture != null
	mat.set_shader_parameter("has_spine_atlas", has_atlas)
	if has_atlas:
		mat.set_shader_parameter("spine_atlas", spine_atlas_texture)

	_material_cache[cache_key] = mat
	return mat


func get_postit_tabs_multimesh_material() -> ShaderMaterial:
	var cache_key: String = "postit_tabs_mm"
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = POSTIT_TABS_MULTIMESH_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	_material_cache[cache_key] = mat
	return mat


func get_turning_leaf_material(page_texture: Texture2D = null) -> ShaderMaterial:
	var cache_key: String = "turning_leaf:base"
	var base_mat: ShaderMaterial = null
	if _material_cache.has(cache_key):
		base_mat = _material_cache[cache_key] as ShaderMaterial
	else:
		var shader: Shader = Shader.new()
		shader.code = TURNING_LEAF_SHADER_CODE
		base_mat = ShaderMaterial.new()
		base_mat.shader = shader
		base_mat.set_shader_parameter("turn_progress", 0.0)
		base_mat.set_shader_parameter("arch_amplitude", 0.028)
		base_mat.set_shader_parameter("has_page_texture", false)
		base_mat.set_shader_parameter("paper_tint", Color(0.95, 0.90, 0.81, 1.0))
		_material_cache[cache_key] = base_mat

	if page_texture == null:
		return base_mat

	var instance_mat: ShaderMaterial = base_mat.duplicate() as ShaderMaterial
	instance_mat.set_shader_parameter("page_texture", page_texture)
	instance_mat.set_shader_parameter("has_page_texture", true)
	return instance_mat


func get_gpu_dust_multimesh_material() -> ShaderMaterial:
	var cache_key: String = "gpu_dust_mm"
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = GPU_DUST_MULTIMESH_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = 1
	mat.set_shader_parameter("dust_color", Color(1.0, 0.90, 0.72, 0.28))
	mat.set_shader_parameter("flicker_multiplier", 1.0)
	mat.set_shader_parameter("turbulence_impulse", 0.0)
	mat.set_shader_parameter("cone_height", 0.52)
	mat.set_shader_parameter("cone_top_radius", 0.16)
	mat.set_shader_parameter("cone_bottom_radius", 0.52)
	_material_cache[cache_key] = mat
	return mat


func get_faux_bounce_material(
	base_mat: StandardMaterial3D,
	bounce_origin: Vector3 = Vector3(0.64, 0.84, -0.14),
	bounce_strength: float = 0.16
) -> ShaderMaterial:
	var base_id: int = base_mat.get_instance_id() if base_mat != null else 0
	var ox: int = roundi(bounce_origin.x * 1000.0)
	var oy: int = roundi(bounce_origin.y * 1000.0)
	var oz: int = roundi(bounce_origin.z * 1000.0)
	var safe_strength: float = clampf(bounce_strength, 0.0, 1.5)
	var sq: int = roundi(safe_strength * 1000.0)
	var cache_key: String = "faux_bounce:%d:%d:%d:%d:%d" % [base_id, ox, oy, oz, sq]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = FAUX_BOUNCE_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("bounce_origin", bounce_origin)
	mat.set_shader_parameter("bounce_strength", safe_strength)
	mat.set_shader_parameter("bounce_falloff", 1.6)
	mat.set_shader_parameter("lamp_flicker", 1.0)
	mat.set_shader_parameter("lamp_world_pos", Vector3(0.54, 1.34, 0.04))
	mat.set_shader_parameter("lamp_lit_factor", 1.0)
	mat.set_shader_parameter("varnish_spec_strength", 0.09)
	mat.set_shader_parameter("book_bounce_pos", Vector3(0.04, 0.86, 0.05))
	mat.set_shader_parameter("book_open_factor", 0.0)
	mat.set_shader_parameter("desk_caster_book_xz", Vector4(0.04, -0.34, 0.22, 0.14))
	mat.set_shader_parameter("desk_caster_book_height", 0.14)
	mat.set_shader_parameter("desk_caster_book_active", 0.0)
	mat.set_shader_parameter("desk_caster_stack_xz", Vector4(-0.70, -0.02, 0.103, 0.138))
	mat.set_shader_parameter("desk_caster_stack_height", 0.0)
	mat.set_shader_parameter("desk_caster_stack_active", 0.0)
	mat.set_shader_parameter("lamp_base_xz_radius", Vector3(0.88, -0.30, 0.135))
	mat.set_shader_parameter("lamp_base_contact_strength", 0.0)

	if base_mat != null:
		mat.set_shader_parameter("albedo_color", base_mat.albedo_color)
		mat.set_shader_parameter("roughness_val", base_mat.roughness)
		mat.set_shader_parameter("metallic_val", base_mat.metallic)
		mat.set_shader_parameter("normal_scale", base_mat.normal_scale)
		mat.set_shader_parameter("use_vertex_color", base_mat.vertex_color_use_as_albedo)
		mat.set_shader_parameter("uv_scale", Vector2(base_mat.uv1_scale.x, base_mat.uv1_scale.y))
		var has_albedo: bool = base_mat.albedo_texture != null
		mat.set_shader_parameter("has_albedo_texture", has_albedo)
		if has_albedo:
			mat.set_shader_parameter("albedo_texture", base_mat.albedo_texture)
		var has_rough: bool = base_mat.roughness_texture != null
		mat.set_shader_parameter("has_roughness_texture", has_rough)
		if has_rough:
			mat.set_shader_parameter("roughness_texture", base_mat.roughness_texture)
		var has_normal: bool = base_mat.normal_texture != null
		mat.set_shader_parameter("has_normal_texture", has_normal)
		if has_normal:
			mat.set_shader_parameter("normal_texture", base_mat.normal_texture)
	else:
		mat.set_shader_parameter("albedo_color", Color.WHITE)
		mat.set_shader_parameter("roughness_val", 0.85)
		mat.set_shader_parameter("metallic_val", 0.0)
		mat.set_shader_parameter("normal_scale", 0.54)
		mat.set_shader_parameter("use_vertex_color", true)
		mat.set_shader_parameter("uv_scale", Vector2.ONE)
		mat.set_shader_parameter("has_albedo_texture", false)
		mat.set_shader_parameter("has_roughness_texture", false)
		mat.set_shader_parameter("has_normal_texture", false)

	_material_cache[cache_key] = mat
	return mat


func get_floor_analytical_shadow_material(base_mat: StandardMaterial3D) -> ShaderMaterial:
	var base_id: int = base_mat.get_instance_id() if base_mat != null else 0
	var cache_key: String = "floor_analytical_shadow:%d" % base_id
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = FLOOR_ANALYTICAL_SHADOW_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("lamp_world_pos", Vector3(0.54, 1.34, 0.04))
	mat.set_shader_parameter("lamp_lit_factor", 1.0)
	mat.set_shader_parameter("shadow_intensity", 0.86)
	mat.set_shader_parameter("min_ambient_floor", 0.38)

	if base_mat != null:
		mat.set_shader_parameter("normal_scale", base_mat.normal_scale)
		mat.set_shader_parameter("uv_scale", Vector2(base_mat.uv1_scale.x, base_mat.uv1_scale.y))
		var has_albedo: bool = base_mat.albedo_texture != null
		mat.set_shader_parameter("has_albedo_texture", has_albedo)
		if has_albedo:
			mat.set_shader_parameter("albedo_texture", base_mat.albedo_texture)
		var has_rough: bool = base_mat.roughness_texture != null
		mat.set_shader_parameter("has_roughness_texture", has_rough)
		if has_rough:
			mat.set_shader_parameter("roughness_texture", base_mat.roughness_texture)
		var has_normal: bool = base_mat.normal_texture != null
		mat.set_shader_parameter("has_normal_texture", has_normal)
		if has_normal:
			mat.set_shader_parameter("normal_texture", base_mat.normal_texture)
	else:
		mat.set_shader_parameter("normal_scale", FLOOR_NORMAL_SCALE)
		mat.set_shader_parameter("uv_scale", Vector2(FLOOR_PLANAR_UV_SCALE.x, FLOOR_PLANAR_UV_SCALE.y))
		mat.set_shader_parameter("has_albedo_texture", false)
		mat.set_shader_parameter("has_roughness_texture", false)
		mat.set_shader_parameter("has_normal_texture", false)

	_material_cache[cache_key] = mat
	return mat


func get_desk_shadow_multiply_pass_material() -> ShaderMaterial:
	var cache_key: String = "desk_shadow_mul_pass"
	if _aux_shader_pass_cache.has(cache_key):
		return _aux_shader_pass_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = DESK_SHADOW_MULTIPLY_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.set_shader_parameter("lamp_world_pos", Vector3(0.54, 1.34, 0.04))
	mat.set_shader_parameter("lamp_lit_factor", 1.0)
	mat.set_shader_parameter("shadow_intensity", 0.86)
	mat.set_shader_parameter("min_ambient_floor", 0.38)

	_aux_shader_pass_cache[cache_key] = mat
	return mat


func get_shelf_projected_shadow_material() -> ShaderMaterial:
	var cache_key: String = "shelf_projected_shadow"
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as ShaderMaterial

	var shader: Shader = Shader.new()
	shader.code = SHELF_PROJECTED_SHADOW_SHADER_CODE

	var mat: ShaderMaterial = ShaderMaterial.new()
	mat.shader = shader
	mat.render_priority = -1
	mat.set_shader_parameter("shadow_color", Color(0.025, 0.018, 0.014, 1.0))
	mat.set_shader_parameter("lamp_world_pos", Vector3(0.54, 1.34, 0.04))
	mat.set_shader_parameter("lamp_lit_factor", 1.0)
	mat.set_shader_parameter("contact_opacity", 0.56)
	mat.set_shader_parameter("projected_opacity", 0.48)

	_material_cache[cache_key] = mat
	return mat


func _get_or_build_shelf_book_texture_arrays(safe_size: int) -> Dictionary:
	if _shelf_book_arrays_cache.has(safe_size):
		return _shelf_book_arrays_cache[safe_size] as Dictionary

	var albedo_images: Array[Image] = []
	var orm_images: Array[Image] = []
	var normal_images: Array[Image] = []

	var styles: Array[String] = [
		ProceduralTextureBakery.COVER_STYLE_LEATHER,
		ProceduralTextureBakery.COVER_STYLE_LINEN,
		ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
	]
	for style: String in styles:
		var maps: Dictionary = ProceduralTextureBakery.bake_neutral_book_cover_style_maps(style, safe_size)
		_generate_maps_mipmaps(maps)
		albedo_images.append(maps["albedo"] as Image)
		orm_images.append(maps["orm"] as Image)
		normal_images.append(maps["normal"] as Image)

	# Camada 3: page_edges (empacota roughness R8 em RG8 com G = 0)
	var edge_maps: Dictionary = ProceduralTextureBakery.bake_paper_maps(
		ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES,
		SEED_PAGE_EDGES,
		safe_size
	)
	var edge_albedo: Image = edge_maps["albedo"] as Image
	var edge_rough: Image = edge_maps["roughness"] as Image
	var edge_normal: Image = edge_maps["normal"] as Image
	var edge_orm: Image = _pack_r8_into_rg8(edge_rough)
	edge_albedo.generate_mipmaps(false)
	edge_orm.generate_mipmaps(false)
	edge_normal.generate_mipmaps(true)
	albedo_images.append(edge_albedo)
	orm_images.append(edge_orm)
	normal_images.append(edge_normal)

	var albedo_array: Texture2DArray = Texture2DArray.new()
	var orm_array: Texture2DArray = Texture2DArray.new()
	var normal_array: Texture2DArray = Texture2DArray.new()
	var err_a: Error = albedo_array.create_from_images(albedo_images)
	var err_o: Error = orm_array.create_from_images(orm_images)
	var err_n: Error = normal_array.create_from_images(normal_images)
	if err_a != OK or err_o != OK or err_n != OK:
		printerr("ProceduralMaterialFactory: falha ao criar Texture2DArray (a=%d o=%d n=%d)." % [err_a, err_o, err_n])

	var bundle: Dictionary = {
		"albedo_array": albedo_array,
		"orm_array": orm_array,
		"normal_array": normal_array,
	}
	_shelf_book_arrays_cache[safe_size] = bundle
	return bundle


static func _pack_r8_into_rg8(r8_img: Image) -> Image:
	var w: int = r8_img.get_width()
	var h: int = r8_img.get_height()
	var total_pixels: int = w * h
	var src_data: PackedByteArray = r8_img.get_data()
	var rg_bytes: PackedByteArray = PackedByteArray()
	rg_bytes.resize(total_pixels * 2)
	if r8_img.get_format() == Image.FORMAT_R8 and src_data.size() >= total_pixels:
		for i: int in range(total_pixels):
			rg_bytes[i * 2] = src_data[i]
			rg_bytes[i * 2 + 1] = 0
	else:
		for y: int in range(h):
			var row_off: int = y * w
			for x: int in range(w):
				var off: int = (row_off + x) * 2
				rg_bytes[off] = clampi(int(r8_img.get_pixel(x, y).r * 255.0 + 0.5), 0, 255)
				rg_bytes[off + 1] = 0
	return Image.create_from_data(w, h, false, Image.FORMAT_RG8, rg_bytes)


func get_dust_particle_material(tex_size: int = DEFAULT_DUST_TEX_SIZE) -> StandardMaterial3D:
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "dust_particle:%d" % safe_size
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var dust_img: Image = ProceduralTextureBakery.bake_dust_particle_image(safe_size)
	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	mat.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	mat.render_priority = 1
	mat.albedo_color = DUST_PARTICLE_TINT
	mat.vertex_color_use_as_albedo = true
	if dust_img != null and not dust_img.is_empty():
		mat.albedo_texture = ImageTexture.create_from_image(dust_img)

	_material_cache[cache_key] = mat
	return mat


static func resolve_book_cover_variant(book_key: String) -> Dictionary:
	var clean_key: String = book_key.strip_edges()
	var hash_val: int = _stable_hash_fnv1a(clean_key)
	var variant_idx: int = posmod(hash_val, BOOK_VARIANT_COUNT)
	var template: Dictionary = BOOK_COVER_VARIANTS[variant_idx]
	return {
		"variant_index": int(template["variant_index"]),
		"style": str(template["style"]),
		"base_color": template["base_color"] as Color,
	}


func get_book_cover_material(
	book_key: String,
	tex_size: int = DEFAULT_TEX_SIZE
) -> StandardMaterial3D:
	var variant: Dictionary = resolve_book_cover_variant(book_key)
	var variant_idx: int = int(variant["variant_index"])
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "book_cover:%d:%d" % [variant_idx, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var style: String = str(variant["style"])
	var maps: Dictionary = _consume_prewarmed_maps(cache_key)
	var already_mipmapped: bool = not maps.is_empty()
	if not already_mipmapped:
		var base_color: Color = variant["base_color"] as Color
		var seed_val: int = SEED_BOOK_COVER_BASE + variant_idx * 19
		maps = ProceduralTextureBakery.bake_book_cover_maps(
			style,
			base_color,
			seed_val,
			safe_size
		)

	var mat: StandardMaterial3D = _finalize_book_cover_material(style, maps, already_mipmapped)
	_material_cache[cache_key] = mat
	return mat


func get_neutral_book_cover_material(
	style: String,
	tex_size: int = DEFAULT_TEX_SIZE
) -> StandardMaterial3D:
	var resolved_style: String = ProceduralTextureBakery.normalize_book_cover_style(style)
	var safe_size: int = ProceduralTextureBakery.clamp_tex_size(tex_size)
	var cache_key: String = "neutral_book_cover:%s:%d" % [resolved_style, safe_size]
	if _material_cache.has(cache_key):
		return _material_cache[cache_key] as StandardMaterial3D

	var maps: Dictionary = ProceduralTextureBakery.bake_neutral_book_cover_style_maps(
		resolved_style,
		safe_size
	)
	_generate_maps_mipmaps(maps)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.roughness = 1.0
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_scale = 0.46
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false

	var albedo_img: Image = maps.get("albedo", null) as Image
	if albedo_img != null and not albedo_img.is_empty():
		mat.albedo_texture = ImageTexture.create_from_image(albedo_img)

	var orm_img: Image = maps.get("orm", null) as Image
	if orm_img != null and not orm_img.is_empty():
		var orm_tex: ImageTexture = ImageTexture.create_from_image(orm_img)
		mat.roughness_texture = orm_tex
		if resolved_style == ProceduralTextureBakery.COVER_STYLE_LEATHER:
			mat.metallic = 1.0
			mat.metallic_texture = orm_tex
			mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GREEN
		else:
			mat.metallic = 0.0
	else:
		mat.metallic = 0.0

	var normal_img: Image = maps.get("normal", null) as Image
	if normal_img != null and not normal_img.is_empty():
		mat.normal_texture = ImageTexture.create_from_image(normal_img)

	_material_cache[cache_key] = mat
	return mat


func _prewarm_worker_task(job: Dictionary) -> void:
	# Executado em WorkerThreadPool: APENAS CPU (Image + generate_mipmaps), zero RenderingServer/ImageTexture
	if _is_prewarm_cancelled():
		return

	var kind: String = str(job["kind"])
	var seed_val: int = int(job["seed_val"])
	var tex_size: int = int(job["tex_size"])
	var maps: Dictionary = {}

	if kind == PREWARM_KIND_WOOD:
		maps = ProceduralTextureBakery.bake_wood_maps(str(job["preset"]), seed_val, tex_size)
	elif kind == PREWARM_KIND_BOOK_COVER:
		maps = ProceduralTextureBakery.bake_book_cover_maps(
			str(job["style"]),
			job["base_color"] as Color,
			seed_val,
			tex_size
		)
	elif kind == PREWARM_KIND_PAPER:
		maps = ProceduralTextureBakery.bake_paper_maps(str(job["paper_kind"]), seed_val, tex_size)
	else:
		return

	if _is_prewarm_cancelled() or maps.is_empty():
		return

	_generate_maps_mipmaps(maps)

	if _is_prewarm_cancelled():
		return

	job["maps"] = maps
	job["baked"] = true


func _is_prewarm_cancelled() -> bool:
	_prewarm_mutex.lock()
	var cancelled: bool = _prewarm_cancel_requested
	_prewarm_mutex.unlock()
	return cancelled


func _set_prewarm_cancelled(cancelled: bool) -> void:
	_prewarm_mutex.lock()
	_prewarm_cancel_requested = cancelled
	_prewarm_mutex.unlock()


func _consume_prewarmed_maps(cache_key: String) -> Dictionary:
	if _prewarm_pending_maps.has(cache_key):
		var ready_maps: Dictionary = _prewarm_pending_maps[cache_key] as Dictionary
		_prewarm_pending_maps.erase(cache_key)
		return ready_maps

	for idx: int in range(_prewarm_tasks.size()):
		var task_entry: Dictionary = _prewarm_tasks[idx]
		if str(task_entry.get("cache_key", "")) != cache_key:
			continue
		var task_id: int = int(task_entry["task_id"])
		if WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
			var job: Dictionary = task_entry["job"] as Dictionary
			_prewarm_tasks.remove_at(idx)
			if bool(job.get("baked", false)) and job.get("maps", null) is Dictionary:
				return job["maps"] as Dictionary
		break

	return {}


func _materialize_prewarm_job(job: Dictionary, maps: Dictionary) -> StandardMaterial3D:
	var kind: String = str(job["kind"])
	if kind == PREWARM_KIND_WOOD:
		return _finalize_wood_material(str(job["preset"]), maps, true)
	if kind == PREWARM_KIND_BOOK_COVER:
		return _finalize_book_cover_material(str(job["style"]), maps, true)
	if kind == PREWARM_KIND_PAPER:
		return _finalize_paper_material(str(job["paper_kind"]), maps, true)
	return null


static func _finalize_wood_material(
	resolved_preset: String,
	maps: Dictionary,
	already_mipmapped: bool
) -> StandardMaterial3D:
	var is_desk: bool = resolved_preset == ProceduralTextureBakery.WOOD_PRESET_DESK
	var is_floor: bool = resolved_preset == ProceduralTextureBakery.WOOD_PRESET_FLOOR
	var normal_scale: float = 0.54 if is_desk else (FLOOR_NORMAL_SCALE if is_floor else 0.54)

	var mat: StandardMaterial3D = _build_pbr_material(maps, normal_scale, 0.0, not already_mipmapped)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	if is_floor:
		mat.uv1_triplanar = false
		mat.uv1_world_triplanar = false
		mat.uv1_scale = FLOOR_PLANAR_UV_SCALE
	else:
		mat.vertex_color_use_as_albedo = true
		mat.vertex_color_is_srgb = false
	return mat


static func _finalize_paper_material(
	resolved_kind: String,
	maps: Dictionary,
	already_mipmapped: bool
) -> StandardMaterial3D:
	var is_edges: bool = resolved_kind == ProceduralTextureBakery.PAPER_KIND_PAGE_EDGES
	var mat: StandardMaterial3D = _build_pbr_material(
		maps,
		0.48 if is_edges else 0.30,
		0.0,
		not already_mipmapped
	)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	return mat


static func _finalize_book_cover_material(
	style: String,
	maps: Dictionary,
	already_mipmapped: bool
) -> StandardMaterial3D:
	var normal_scale: float = 0.36
	if style == ProceduralTextureBakery.COVER_STYLE_LEATHER:
		normal_scale = 0.52
	elif style == ProceduralTextureBakery.COVER_STYLE_LINEN:
		normal_scale = 0.46

	var mat: StandardMaterial3D = _build_pbr_material(maps, normal_scale, 0.0, not already_mipmapped)
	mat.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	mat.vertex_color_use_as_albedo = true
	mat.vertex_color_is_srgb = false
	return mat


static func _generate_maps_mipmaps(maps: Dictionary) -> void:
	var albedo_img: Image = maps.get("albedo", null) as Image
	if albedo_img != null and not albedo_img.is_empty() and not albedo_img.has_mipmaps():
		albedo_img.generate_mipmaps(false)

	var rough_img: Image = maps.get("roughness", null) as Image
	if rough_img != null and not rough_img.is_empty() and not rough_img.has_mipmaps():
		rough_img.generate_mipmaps(false)

	var normal_img: Image = maps.get("normal", null) as Image
	if normal_img != null and not normal_img.is_empty() and not normal_img.has_mipmaps():
		normal_img.generate_mipmaps(true)

	var metallic_img: Image = maps.get("metallic", null) as Image
	if metallic_img != null and not metallic_img.is_empty() and not metallic_img.has_mipmaps():
		metallic_img.generate_mipmaps(false)

	var orm_img: Image = maps.get("orm", null) as Image
	if orm_img != null and not orm_img.is_empty() and not orm_img.has_mipmaps():
		orm_img.generate_mipmaps(false)


static func _build_pbr_material(
	maps: Dictionary,
	normal_scale: float,
	metallic: float,
	with_mipmaps: bool = false
) -> StandardMaterial3D:
	if with_mipmaps:
		_generate_maps_mipmaps(maps)

	var mat: StandardMaterial3D = StandardMaterial3D.new()
	mat.albedo_color = Color.WHITE
	mat.metallic = clampf(metallic, 0.0, 1.0)
	mat.roughness = 1.0
	mat.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
	mat.normal_enabled = true
	mat.normal_scale = clampf(normal_scale, 0.25, 1.50)

	var albedo_img: Image = maps.get("albedo", null) as Image
	if albedo_img != null and not albedo_img.is_empty():
		mat.albedo_texture = ImageTexture.create_from_image(albedo_img)

	var rough_img: Image = maps.get("roughness", null) as Image
	if rough_img != null and not rough_img.is_empty():
		mat.roughness_texture = ImageTexture.create_from_image(rough_img)

	var normal_img: Image = maps.get("normal", null) as Image
	if normal_img != null and not normal_img.is_empty():
		mat.normal_texture = ImageTexture.create_from_image(normal_img)

	var metallic_img: Image = maps.get("metallic", null) as Image
	if metallic_img != null and not metallic_img.is_empty():
		mat.metallic = 1.0
		mat.metallic_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_RED
		mat.metallic_texture = ImageTexture.create_from_image(metallic_img)

	return mat


static func _stable_hash_fnv1a(text: String) -> int:
	var h: int = 2166136261
	for idx: int in range(text.length()):
		h = ((h ^ text.unicode_at(idx)) * 16777619) & 0x7FFFFFFF
	return h