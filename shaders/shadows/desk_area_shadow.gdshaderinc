uniform vec3 desk_top_min = vec3(-1.10, 0.74, -0.525);
uniform vec3 desk_top_max = vec3(1.10, 0.82, 0.525);
uniform vec2 desk_leg_0_xz = vec2(-0.985, -0.420);
uniform vec2 desk_leg_1_xz = vec2(0.985, -0.420);
uniform vec2 desk_leg_2_xz = vec2(-0.985, 0.420);
uniform vec2 desk_leg_3_xz = vec2(0.985, 0.420);
uniform float desk_leg_half_size = 0.04;
uniform float desk_leg_min_y = 0.0;
uniform float desk_leg_max_y = 0.74;

const float DESK_SHADOW_GOLDEN_ANGLE = 2.39996323;

float bayer4(ivec2 p) {
	int x = p.x & 3;
	int y = p.y & 3;
	int b = (((x ^ y) & 1) << 3) | ((y & 1) << 2) | ((((x >> 1) ^ (y >> 1)) & 1) << 1) | ((y >> 1) & 1);
	return (float(b) + 0.5) / 16.0 - 0.5;
}

bool hit_aabb_segment(vec3 ro, vec3 rd, vec3 bmin, vec3 bmax) {
	vec3 safe_rd = mix(rd, vec3(1e-6), lessThan(abs(rd), vec3(1e-6)));
	vec3 inv_d = 1.0 / safe_rd;
	vec3 t0 = (bmin - ro) * inv_d;
	vec3 t1 = (bmax - ro) * inv_d;
	vec3 tmin = min(t0, t1);
	vec3 tmax = max(t0, t1);
	float t_enter = max(max(tmin.x, tmin.y), tmin.z);
	float t_exit = min(min(tmax.x, tmax.y), tmax.z);
	return (t_exit >= max(t_enter, 0.002)) && (t_enter <= 0.998);
}

bool ray_hits_desk_volumes(vec3 ro, vec3 sample_pos) {
	vec3 rd = sample_pos - ro;
	if (hit_aabb_segment(ro, rd, desk_top_min, desk_top_max)) {
		return true;
	}
	vec3 leg_h = vec3(desk_leg_half_size, 0.0, desk_leg_half_size);
	vec3 l0_min = vec3(desk_leg_0_xz.x, desk_leg_min_y, desk_leg_0_xz.y) - leg_h;
	vec3 l0_max = vec3(desk_leg_0_xz.x, desk_leg_max_y, desk_leg_0_xz.y) + leg_h;
	if (hit_aabb_segment(ro, rd, l0_min, l0_max)) {
		return true;
	}
	vec3 l1_min = vec3(desk_leg_1_xz.x, desk_leg_min_y, desk_leg_1_xz.y) - leg_h;
	vec3 l1_max = vec3(desk_leg_1_xz.x, desk_leg_max_y, desk_leg_1_xz.y) + leg_h;
	if (hit_aabb_segment(ro, rd, l1_min, l1_max)) {
		return true;
	}
	vec3 l2_min = vec3(desk_leg_2_xz.x, desk_leg_min_y, desk_leg_2_xz.y) - leg_h;
	vec3 l2_max = vec3(desk_leg_2_xz.x, desk_leg_max_y, desk_leg_2_xz.y) + leg_h;
	if (hit_aabb_segment(ro, rd, l2_min, l2_max)) {
		return true;
	}
	vec3 l3_min = vec3(desk_leg_3_xz.x, desk_leg_min_y, desk_leg_3_xz.y) - leg_h;
	vec3 l3_max = vec3(desk_leg_3_xz.x, desk_leg_max_y, desk_leg_3_xz.y) + leg_h;
	if (hit_aabb_segment(ro, rd, l3_min, l3_max)) {
		return true;
	}
	return false;
}

float eval_desk_area_visibility(vec3 world_pos, vec3 lamp_pos, float emitter_radius, vec2 frag_xy) {
	float desk_top_y = max(desk_top_max.y, desk_leg_max_y);
	if (world_pos.y >= lamp_pos.y - 0.05 || world_pos.y >= desk_top_y + 0.005) {
		return 1.0;
	}
	if (lamp_pos.y > desk_top_y + 0.05) {
		vec2 legs_min = min(min(desk_leg_0_xz, desk_leg_1_xz), min(desk_leg_2_xz, desk_leg_3_xz)) - vec2(desk_leg_half_size);
		vec2 legs_max = max(max(desk_leg_0_xz, desk_leg_1_xz), max(desk_leg_2_xz, desk_leg_3_xz)) + vec2(desk_leg_half_size);
		vec2 b_min = min(desk_top_min.xz, legs_min);
		vec2 b_max = max(desk_top_max.xz, legs_max);
		float proj_scale = (lamp_pos.y - world_pos.y) / (lamp_pos.y - desk_top_y);
		vec2 r_vec = vec2(max(emitter_radius, 0.0));
		vec2 s_min = lamp_pos.xz - r_vec;
		vec2 s_max = lamp_pos.xz + r_vec;
		vec2 proj_min = min(b_min, s_max + (b_min - s_max) * proj_scale) - vec2(0.35);
		vec2 proj_max = max(b_max, s_min + (b_max - s_min) * proj_scale) + vec2(0.35);
		if (world_pos.x < proj_min.x || world_pos.x > proj_max.x || world_pos.z < proj_min.y || world_pos.z > proj_max.y) {
			return 1.0;
		}
	}

	vec3 ro = world_pos + vec3(0.0, 0.004, 0.0);
	float safe_radius = max(emitter_radius, 0.0);
	if (safe_radius <= 0.0001) {
		return ray_hits_desk_volumes(ro, lamp_pos) ? 0.0 : 1.0;
	}

	float ign = fract(52.9829189 * fract(dot(frag_xy, vec2(0.06711056, 0.00583715))));
	float base_angle = ign * 6.2831853;
	float lit_sum = 0.0;
	for (int i = 0; i < 16; i++) {
		float fi = float(i);
		float r = sqrt((fi + 0.5) / 16.0) * safe_radius;
		float a = fi * DESK_SHADOW_GOLDEN_ANGLE + base_angle;
		vec3 sample_pos = lamp_pos + vec3(cos(a) * r, ((fi + 0.5) / 16.0 - 0.5) * 0.14, sin(a) * r);
		if (!ray_hits_desk_volumes(ro, sample_pos)) {
			lit_sum += 1.0;
		}
	}
	return lit_sum / 16.0;
}

float eval_desk_area_visibility_lit(vec3 world_pos, vec3 lamp_pos, float emitter_radius, vec2 frag_xy, float lit_factor) {
	float lit = clamp(lit_factor, 0.0, 1.0);
	if (lit <= 0.001) {
		return 1.0;
	}
	float raw_vis = eval_desk_area_visibility(world_pos, lamp_pos, emitter_radius, frag_xy);
	return mix(1.0, raw_vis, lit);
}

float eval_desk_contact_ao(vec3 world_pos, float radius, float strength) {
	float safe_r = max(radius, 0.01);
	float inner_r = min(desk_leg_half_size * 0.75, safe_r * 0.5);
	float d0 = length(world_pos.xz - desk_leg_0_xz);
	float d1 = length(world_pos.xz - desk_leg_1_xz);
	float d2 = length(world_pos.xz - desk_leg_2_xz);
	float d3 = length(world_pos.xz - desk_leg_3_xz);
	float min_d = min(min(d0, d1), min(d2, d3));
	float f = 1.0 - smoothstep(inner_r, safe_r, min_d);
	float occ = f * f;
	float y_fade = 1.0 - smoothstep(0.04, 0.20, abs(world_pos.y - desk_leg_min_y));
	float s = clamp(strength, 0.0, 1.0);
	return 1.0 - occ * y_fade * s;
}
