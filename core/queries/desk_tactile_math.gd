class_name DeskTactileMath
extends RefCounted

const MIN_ZOOM_LEVEL: float = 0.0
const MAX_ZOOM_LEVEL: float = 1.0
const DEFAULT_SCROLL_STEP: float = 0.14
const DEFAULT_HOLD_TARGET: float = 0.78
const DEFAULT_MAX_ZOOM_MAGNIFICATION: float = 4.5
const DEFAULT_MIN_FOV_DEG: float = 15.2
const MIN_SAFE_ZOOM_FOV_DEG: float = 14.0
const MIN_SENSITIVITY_SCALE: float = 0.16
const RAY_PLANE_EPSILON: float = 0.00001
const DEFAULT_LECTERN_TILT_DEG: float = 26.0
const LECTERN_REST_XZ: Vector2 = Vector2(0.04, -0.34)
const LECTERN_PULLED_XZ: Vector2 = Vector2(0.10, 0.06)
const LECTERN_PULLED_YAW_DEG: float = 8.0


static func step_scroll_zoom(
	current_scroll: float,
	wheel_delta: int,
	step: float = DEFAULT_SCROLL_STEP
) -> float:
	var safe_current: float = _sanitize_float(current_scroll, 0.0)
	var safe_step: float = maxf(_sanitize_float(step, DEFAULT_SCROLL_STEP), 0.0)
	return clampf(safe_current + float(wheel_delta) * safe_step, MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)


static func resolve_target_zoom(
	scroll_zoom: float,
	hold_zoom_active: bool,
	hold_target: float = DEFAULT_HOLD_TARGET
) -> float:
	var safe_scroll: float = clampf(_sanitize_float(scroll_zoom, 0.0), MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
	if not hold_zoom_active:
		return safe_scroll
	var safe_hold: float = clampf(_sanitize_float(hold_target, DEFAULT_HOLD_TARGET), MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
	return maxf(safe_scroll, safe_hold)


static func compute_target_min_fov_deg(
	base_fov_deg: float,
	max_magnification: float = DEFAULT_MAX_ZOOM_MAGNIFICATION,
	min_safe_fov_deg: float = MIN_SAFE_ZOOM_FOV_DEG
) -> float:
	var safe_base: float = clampf(_sanitize_float(base_fov_deg, 58.0), 15.0, 120.0)
	var safe_mag: float = maxf(_sanitize_float(max_magnification, DEFAULT_MAX_ZOOM_MAGNIFICATION), 1.0)
	var safe_floor: float = minf(clampf(_sanitize_float(min_safe_fov_deg, MIN_SAFE_ZOOM_FOV_DEG), 10.0, 120.0), safe_base)
	var half_tan: float = tan(deg_to_rad(safe_base * 0.5)) / safe_mag
	var target_fov: float = rad_to_deg(2.0 * atan(half_tan))
	return clampf(target_fov, safe_floor, safe_base)


static func compute_exp_damp_alpha(speed: float, delta: float) -> float:
	var safe_speed: float = maxf(_sanitize_float(speed, 0.0), 0.0)
	var safe_delta: float = maxf(_sanitize_float(delta, 0.0), 0.0)
	if safe_speed <= 0.0 or safe_delta <= 0.0:
		return 0.0
	return clampf(1.0 - exp(-safe_speed * safe_delta), 0.0, 1.0)


static func compute_zoom_fov(
	base_fov_deg: float,
	zoom_level: float,
	min_fov_deg: float = DEFAULT_MIN_FOV_DEG
) -> float:
	var safe_base: float = clampf(_sanitize_float(base_fov_deg, 58.0), 15.0, 120.0)
	var eff_min: float = minf(clampf(_sanitize_float(min_fov_deg, DEFAULT_MIN_FOV_DEG), 10.0, 120.0), safe_base)
	var safe_zoom: float = clampf(_sanitize_float(zoom_level, 0.0), MIN_ZOOM_LEVEL, MAX_ZOOM_LEVEL)
	if safe_zoom <= 0.0 or eff_min >= safe_base - 0.0001:
		return safe_base
	if safe_zoom >= 1.0:
		return eff_min
	var base_tan: float = tan(deg_to_rad(safe_base * 0.5))
	var min_tan: float = tan(deg_to_rad(eff_min * 0.5))
	if absf(min_tan) <= RAY_PLANE_EPSILON:
		return eff_min
	var max_mag: float = maxf(base_tan / min_tan, 1.0)
	var mag_z: float = pow(max_mag, safe_zoom)
	var fov_z: float = rad_to_deg(2.0 * atan(base_tan / mag_z))
	return clampf(fov_z, eff_min, safe_base)


static func compute_zoom_magnification(
	base_fov_deg: float,
	current_fov_deg: float
) -> float:
	var safe_base: float = clampf(_sanitize_float(base_fov_deg, 58.0), 15.0, 120.0)
	var safe_cur: float = clampf(_sanitize_float(current_fov_deg, safe_base), 5.0, 120.0)
	if safe_cur >= safe_base - 0.0001:
		return 1.0
	var denom: float = tan(deg_to_rad(safe_cur * 0.5))
	if absf(denom) <= RAY_PLANE_EPSILON:
		return 1.0
	var num: float = tan(deg_to_rad(safe_base * 0.5))
	return maxf(num / denom, 1.0)


static func compute_zoom_sensitivity_scale(
	base_fov_deg: float,
	current_fov_deg: float
) -> float:
	if is_nan(base_fov_deg) or is_inf(base_fov_deg) or base_fov_deg <= 0.001:
		return 1.0
	if is_nan(current_fov_deg) or is_inf(current_fov_deg) or current_fov_deg <= 0.001:
		return 1.0
	var safe_base: float = clampf(base_fov_deg, 15.0, 120.0)
	var safe_cur: float = clampf(current_fov_deg, 1.0, 120.0)
	var base_tan: float = tan(deg_to_rad(safe_base * 0.5))
	if absf(base_tan) <= RAY_PLANE_EPSILON:
		return 1.0
	var cur_tan: float = tan(deg_to_rad(safe_cur * 0.5))
	return clampf(cur_tan / base_tan, MIN_SENSITIVITY_SCALE, 1.0)


static func intersect_ray_horizontal_plane(
	ray_origin: Vector3,
	ray_dir: Vector3,
	plane_y: float
) -> Dictionary:
	if (
		not _is_finite_vec3(ray_origin)
		or not _is_finite_vec3(ray_dir)
		or is_nan(plane_y)
		or is_inf(plane_y)
	):
		return {"hit": false, "point": Vector3.ZERO}
	if ray_dir.length_squared() <= RAY_PLANE_EPSILON * RAY_PLANE_EPSILON:
		return {"hit": false, "point": Vector3.ZERO}
	if absf(ray_dir.y) <= RAY_PLANE_EPSILON:
		return {"hit": false, "point": Vector3.ZERO}

	var t: float = (plane_y - ray_origin.y) / ray_dir.y
	if is_nan(t) or is_inf(t) or t <= 0.0:
		return {"hit": false, "point": Vector3.ZERO}

	var point: Vector3 = ray_origin + ray_dir * t
	point.y = plane_y
	if not _is_finite_vec3(point):
		return {"hit": false, "point": Vector3.ZERO}
	return {"hit": true, "point": point, "t": t}


static func clamp_and_resolve_pad_xz(
	target_xz: Vector2,
	desk_min_xz: Vector2,
	desk_max_xz: Vector2,
	pad_radius: float,
	forbidden_circles: Array[Dictionary],
	forbidden_rects: Array[Rect2]
) -> Vector2:
	var min_x: float = minf(_sanitize_float(desk_min_xz.x, -1.0), _sanitize_float(desk_max_xz.x, 1.0))
	var max_x: float = maxf(_sanitize_float(desk_min_xz.x, -1.0), _sanitize_float(desk_max_xz.x, 1.0))
	var min_z: float = minf(_sanitize_float(desk_min_xz.y, -0.5), _sanitize_float(desk_max_xz.y, 0.5))
	var max_z: float = maxf(_sanitize_float(desk_min_xz.y, -0.5), _sanitize_float(desk_max_xz.y, 0.5))
	var desk_center: Vector2 = Vector2((min_x + max_x) * 0.5, (min_z + max_z) * 0.5)

	var safe_radius: float = maxf(_sanitize_float(pad_radius, 0.0), 0.0)
	var inner_min_x: float = min_x + safe_radius
	var inner_max_x: float = max_x - safe_radius
	if inner_min_x > inner_max_x:
		inner_min_x = desk_center.x
		inner_max_x = desk_center.x

	var inner_min_z: float = min_z + safe_radius
	var inner_max_z: float = max_z - safe_radius
	if inner_min_z > inner_max_z:
		inner_min_z = desk_center.y
		inner_max_z = desk_center.y

	var pos: Vector2 = target_xz
	if not _is_finite_vec2(pos):
		pos = desk_center

	pos.x = clampf(pos.x, inner_min_x, inner_max_x)
	pos.y = clampf(pos.y, inner_min_z, inner_max_z)

	for _iter: int in range(12):
		var moved: bool = false

		for circle: Dictionary in forbidden_circles:
			var raw_center: Variant = circle.get("center", Vector2.ZERO)
			if not (raw_center is Vector2):
				continue
			var c_center: Vector2 = raw_center as Vector2
			if not _is_finite_vec2(c_center):
				continue
			var c_radius: float = maxf(_sanitize_float(float(circle.get("radius", 0.0)), 0.0), 0.0)
			var min_dist: float = c_radius + safe_radius
			if min_dist <= 0.0:
				continue
			var delta: Vector2 = pos - c_center
			var dist: float = delta.length()
			if dist < min_dist - 0.0001:
				var push_dir: Vector2 = Vector2.RIGHT
				if dist > 0.0001:
					push_dir = delta / dist
				else:
					var to_center: Vector2 = desk_center - c_center
					if to_center.length() > 0.0001:
						push_dir = to_center.normalized()
				var radial_pos: Vector2 = c_center + push_dir * min_dist
				var radial_inside: bool = (
					radial_pos.x >= inner_min_x - 0.0001
					and radial_pos.x <= inner_max_x + 0.0001
					and radial_pos.y >= inner_min_z - 0.0001
					and radial_pos.y <= inner_max_z + 0.0001
				)
				if radial_inside:
					pos = radial_pos
				else:
					var r_out: float = min_dist + 0.0005
					var r_sq: float = r_out * r_out
					var candidates: Array[Vector2] = []
					for bx: float in [inner_min_x, inner_max_x]:
						var dx_b: float = bx - c_center.x
						var rem_z_sq: float = r_sq - dx_b * dx_b
						if rem_z_sq >= 0.0:
							var oz: float = sqrt(rem_z_sq)
							candidates.append(Vector2(bx, c_center.y + oz))
							candidates.append(Vector2(bx, c_center.y - oz))
					for bz: float in [inner_min_z, inner_max_z]:
						var dz_b: float = bz - c_center.y
						var rem_x_sq: float = r_sq - dz_b * dz_b
						if rem_x_sq >= 0.0:
							var ox: float = sqrt(rem_x_sq)
							candidates.append(Vector2(c_center.x + ox, bz))
							candidates.append(Vector2(c_center.x - ox, bz))
					var to_center_dir: Vector2 = desk_center - c_center
					if to_center_dir.length_squared() > 0.0000001:
						candidates.append(c_center + to_center_dir.normalized() * r_out)
					var best_cand: Vector2 = radial_pos
					var best_cost: float = INF
					for cand: Vector2 in candidates:
						if (
							cand.x >= inner_min_x - 0.0001
							and cand.x <= inner_max_x + 0.0001
							and cand.y >= inner_min_z - 0.0001
							and cand.y <= inner_max_z + 0.0001
						):
							var cost: float = pos.distance_squared_to(cand)
							if cost < best_cost:
								best_cost = cost
								best_cand = cand
					pos = best_cand
				moved = true

		for rect: Rect2 in forbidden_rects:
			if not _is_finite_vec2(rect.position) or not _is_finite_vec2(rect.size):
				continue
			var r_min_x: float = minf(rect.position.x, rect.position.x + rect.size.x) - safe_radius
			var r_max_x: float = maxf(rect.position.x, rect.position.x + rect.size.x) + safe_radius
			var r_min_z: float = minf(rect.position.y, rect.position.y + rect.size.y) - safe_radius
			var r_max_z: float = maxf(rect.position.y, rect.position.y + rect.size.y) + safe_radius

			if pos.x > r_min_x and pos.x < r_max_x and pos.y > r_min_z and pos.y < r_max_z:
				var candidates: Array[Vector2] = [
					Vector2(r_min_x, pos.y),
					Vector2(r_max_x, pos.y),
					Vector2(pos.x, r_min_z),
					Vector2(pos.x, r_max_z),
				]
				var best_inside_bounds: Vector2 = pos
				var best_inside_cost: float = INF
				var best_fallback: Vector2 = candidates[0]
				var best_fallback_cost: float = INF

				for cand: Vector2 in candidates:
					var cost: float = pos.distance_squared_to(cand)
					if cost < best_fallback_cost:
						best_fallback_cost = cost
						best_fallback = cand
					if (
						cand.x >= inner_min_x - 0.0001
						and cand.x <= inner_max_x + 0.0001
						and cand.y >= inner_min_z - 0.0001
						and cand.y <= inner_max_z + 0.0001
					):
						if cost < best_inside_cost:
							best_inside_cost = cost
							best_inside_bounds = cand

				if best_inside_cost < INF:
					pos = best_inside_bounds
				else:
					pos = best_fallback
				moved = true

		var clamped_x: float = clampf(pos.x, inner_min_x, inner_max_x)
		var clamped_z: float = clampf(pos.y, inner_min_z, inner_max_z)
		if not is_equal_approx(clamped_x, pos.x) or not is_equal_approx(clamped_z, pos.y):
			pos.x = clamped_x
			pos.y = clamped_z
			moved = true

		if not moved:
			break

	if not _is_finite_vec2(pos):
		return desk_center
	return pos


static func compute_lectern_pose(
	pulled: bool,
	desk_surface_y: float = 0.82
) -> Transform3D:
	var xz: Vector2 = LECTERN_PULLED_XZ if pulled else LECTERN_REST_XZ
	var safe_y: float = _sanitize_float(desk_surface_y, 0.82)
	var basis: Basis = Basis(Vector3.UP, deg_to_rad(LECTERN_PULLED_YAW_DEG)) if pulled else Basis.IDENTITY
	return Transform3D(basis, Vector3(xz.x, safe_y, xz.y))


static func compute_lectern_book_mount_transform(
	lectern_transform: Transform3D,
	tilt_deg: float = DEFAULT_LECTERN_TILT_DEG,
	_board_height: float = 0.28,
	base_thickness: float = 0.018,
	board_thickness: float = 0.014,
	depth: float = 0.28,
	book_depth: float = 0.34
) -> Transform3D:
	var safe_tilt_deg: float = clampf(_sanitize_float(tilt_deg, DEFAULT_LECTERN_TILT_DEG), 15.0, 65.0)
	var tilt_rad: float = deg_to_rad(safe_tilt_deg)
	var board_basis: Basis = Basis(Vector3.RIGHT, tilt_rad)
	var pivot: Vector3 = Vector3(0.0, maxf(_sanitize_float(base_thickness, 0.018), 0.005), maxf(_sanitize_float(depth, 0.28), 0.12) * 0.5 - 0.022)
	var z_off: float = -clampf(_sanitize_float(book_depth, 0.34) * 0.5 + 0.010, 0.12, 0.20)
	var local_off: Vector3 = Vector3(0.0, maxf(_sanitize_float(board_thickness, 0.014), 0.004) + 0.0015, z_off)
	var local_mount: Transform3D = Transform3D(board_basis, pivot + board_basis * local_off)
	return lectern_transform * local_mount


static func _sanitize_float(value: float, fallback: float) -> float:
	if is_nan(value) or is_inf(value):
		return fallback
	return value


static func _is_finite_vec2(v: Vector2) -> bool:
	return not (is_nan(v.x) or is_inf(v.x) or is_nan(v.y) or is_inf(v.y))


static func _is_finite_vec3(v: Vector3) -> bool:
	return not (is_nan(v.x) or is_inf(v.x) or is_nan(v.y) or is_inf(v.y) or is_nan(v.z) or is_inf(v.z))
