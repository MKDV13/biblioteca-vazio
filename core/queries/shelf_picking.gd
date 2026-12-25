class_name ShelfPicking
extends RefCounted

const EPSILON: float = 0.000001
const DEFAULT_MAX_DIST: float = 60.0


static func intersect_ray_aabb(
	origin: Vector3,
	dir: Vector3,
	aabb_min: Vector3,
	aabb_max: Vector3,
	max_dist: float = DEFAULT_MAX_DIST
) -> float:
	if max_dist <= 0.0:
		return -1.0
	var dir_len_sq: float = dir.length_squared()
	if dir_len_sq <= EPSILON * EPSILON:
		return -1.0
	var d: Vector3 = dir / sqrt(dir_len_sq)

	var t_min: float = 0.0
	var t_max: float = max_dist

	# Eixo X
	if absf(d.x) < EPSILON:
		if origin.x < aabb_min.x or origin.x > aabb_max.x:
			return -1.0
	else:
		var inv_x: float = 1.0 / d.x
		var tx1: float = (aabb_min.x - origin.x) * inv_x
		var tx2: float = (aabb_max.x - origin.x) * inv_x
		if tx1 > tx2:
			var tmp_x: float = tx1
			tx1 = tx2
			tx2 = tmp_x
		t_min = maxf(t_min, tx1)
		t_max = minf(t_max, tx2)
		if t_min > t_max:
			return -1.0

	# Eixo Y
	if absf(d.y) < EPSILON:
		if origin.y < aabb_min.y or origin.y > aabb_max.y:
			return -1.0
	else:
		var inv_y: float = 1.0 / d.y
		var ty1: float = (aabb_min.y - origin.y) * inv_y
		var ty2: float = (aabb_max.y - origin.y) * inv_y
		if ty1 > ty2:
			var tmp_y: float = ty1
			ty1 = ty2
			ty2 = tmp_y
		t_min = maxf(t_min, ty1)
		t_max = minf(t_max, ty2)
		if t_min > t_max:
			return -1.0

	# Eixo Z
	if absf(d.z) < EPSILON:
		if origin.z < aabb_min.z or origin.z > aabb_max.z:
			return -1.0
	else:
		var inv_z: float = 1.0 / d.z
		var tz1: float = (aabb_min.z - origin.z) * inv_z
		var tz2: float = (aabb_max.z - origin.z) * inv_z
		if tz1 > tz2:
			var tmp_z: float = tz1
			tz1 = tz2
			tz2 = tmp_z
		t_min = maxf(t_min, tz1)
		t_max = minf(t_max, tz2)
		if t_min > t_max:
			return -1.0

	if t_min < 0.0 or t_min > max_dist:
		return -1.0
	return t_min


static func intersect_ray_obb(
	origin: Vector3,
	dir: Vector3,
	center: Vector3,
	basis: Basis,
	half_extents: Vector3,
	max_dist: float = DEFAULT_MAX_DIST
) -> float:
	if max_dist <= 0.0:
		return -1.0
	var dir_len_sq: float = dir.length_squared()
	if dir_len_sq <= EPSILON * EPSILON:
		return -1.0
	var d: Vector3 = dir / sqrt(dir_len_sq)

	var ortho: Basis = basis.orthonormalized()
	var inv_basis: Basis = ortho.transposed()
	var local_origin: Vector3 = inv_basis * (origin - center)
	var local_dir: Vector3 = inv_basis * d

	return intersect_ray_aabb(local_origin, local_dir, -half_extents, half_extents, max_dist)


static func pick_book_in_local_space(
	local_origin: Vector3,
	local_dir: Vector3,
	entries: Array,
	max_dist: float = DEFAULT_MAX_DIST
) -> Dictionary:
	var best_hit: bool = false
	var best_index: int = -1
	var best_dist: float = max_dist + 1.0

	var dir_len_sq: float = local_dir.length_squared()
	if max_dist <= 0.0 or dir_len_sq <= EPSILON * EPSILON:
		return {
			"hit": false,
			"item_index": -1,
			"distance": -1.0,
		}
	var norm_dir: Vector3 = local_dir / sqrt(dir_len_sq)

	for i: int in range(entries.size()):
		var raw_entry: Variant = entries[i]
		if not (raw_entry is Dictionary):
			continue
		var entry: Dictionary = raw_entry as Dictionary
		if bool(entry.get("carried", false)):
			continue

		var raw_size: Variant = entry.get("size", null)
		if not (raw_size is Vector3):
			continue
		var size_vec: Vector3 = raw_size as Vector3
		var half_ext: Vector3 = size_vec * 0.5
		if half_ext.x <= 0.0 or half_ext.y <= 0.0 or half_ext.z <= 0.0:
			continue

		var center: Vector3 = Vector3.ZERO
		var basis: Basis = Basis.IDENTITY

		var raw_xform: Variant = entry.get("current_transform", null)
		if raw_xform is Transform3D:
			var xf: Transform3D = raw_xform as Transform3D
			center = xf.origin
			basis = xf.basis
		elif bool(entry.get("fallen", false)):
			center = entry.get("fallen_pos", entry.get("base_pos", Vector3.ZERO)) as Vector3
			var f_rot_var: Variant = entry.get("fallen_rot", Vector3.ZERO)
			if f_rot_var is Vector3:
				basis = Basis.from_euler(f_rot_var as Vector3)
			elif f_rot_var is Basis:
				basis = f_rot_var as Basis
		else:
			if entry.has("current_pos") and entry["current_pos"] is Vector3:
				center = entry["current_pos"] as Vector3
			else:
				center = entry.get("base_pos", Vector3.ZERO) as Vector3
				var nudge_off: float = float(entry.get("nudge_offset", 0.0))
				var hover_pull: float = float(entry.get("hover_pull", 0.0))
				center.z -= (nudge_off + hover_pull)

			if entry.has("base_rotation") and entry["base_rotation"] is Vector3:
				var rot_vec: Vector3 = entry["base_rotation"] as Vector3
				if not rot_vec.is_zero_approx():
					basis = Basis.from_euler(rot_vec)
			elif entry.has("tilt_rad"):
				var tilt: float = float(entry.get("tilt_rad", 0.0))
				if absf(tilt) > EPSILON:
					basis = Basis.from_euler(Vector3(0.0, 0.0, tilt))

		var t: float = -1.0
		var search_limit: float = best_dist if best_hit else max_dist
		if basis.is_equal_approx(Basis.IDENTITY):
			t = intersect_ray_aabb(local_origin, norm_dir, center - half_ext, center + half_ext, search_limit)
		else:
			t = intersect_ray_obb(local_origin, norm_dir, center, basis, half_ext, search_limit)

		if t >= 0.0 and t < best_dist:
			best_hit = true
			best_index = int(entry.get("item_index", i))
			best_dist = t

	if not best_hit:
		return {
			"hit": false,
			"item_index": -1,
			"distance": -1.0,
		}
	return {
		"hit": true,
		"item_index": best_index,
		"distance": best_dist,
	}
