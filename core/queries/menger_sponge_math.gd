class_name MengerSpongeMath
extends RefCounted

const CELL_SIZE: float = 27.0
const SUB_CUBE_SIZE: float = 3.0
const GRID_DIM: int = 9
const FLOOR_Y: float = -4.5
const PLAYER_EYE_HEIGHT: float = 1.65
const PLAYER_BODY_MID_OFFSET_Y: float = 0.9
const PLAYER_RADIUS: float = 0.42
const SPAWN_POSITION: Vector3 = Vector3(0.0, FLOOR_Y, 0.0)
const RETURN_BEACON_POSITION: Vector3 = Vector3(0.0, FLOOR_Y, -10.5)

static var _cached_relic_niche_anchors: Array[Dictionary] = []
static var _cached_skewable_corner_pillar_indices: PackedInt32Array = PackedInt32Array()
static var _skewable_pillars_cached: bool = false


static func is_level2_voxel_solid(gx: int, gy: int, gz: int) -> bool:
	if gx < 0 or gx >= GRID_DIM or gy < 0 or gy >= GRID_DIM or gz < 0 or gz >= GRID_DIM:
		return false
	var l1: int = (
		(1 if (gx / 3) == 1 else 0)
		+ (1 if (gy / 3) == 1 else 0)
		+ (1 if (gz / 3) == 1 else 0)
	)
	if l1 >= 2:
		return false
	var l2: int = (
		(1 if (gx % 3) == 1 else 0)
		+ (1 if (gy % 3) == 1 else 0)
		+ (1 if (gz % 3) == 1 else 0)
	)
	return l2 < 2


static func voxel_to_local_center(gx: int, gy: int, gz: int) -> Vector3:
	var half: float = CELL_SIZE * 0.5
	return Vector3(
		-half + (float(gx) + 0.5) * SUB_CUBE_SIZE,
		-half + (float(gy) + 0.5) * SUB_CUBE_SIZE,
		-half + (float(gz) + 0.5) * SUB_CUBE_SIZE
	)


static func build_level2_cell_centers() -> PackedVector3Array:
	var centers: PackedVector3Array = PackedVector3Array()
	for gx: int in range(GRID_DIM):
		for gy: int in range(GRID_DIM):
			for gz: int in range(GRID_DIM):
				if is_level2_voxel_solid(gx, gy, gz):
					centers.append(voxel_to_local_center(gx, gy, gz))
	return centers


static func build_render_instance_transforms(include_neighbor_shells: bool = true) -> Array[Transform3D]:
	var transforms: Array[Transform3D] = []
	var cube_basis: Basis = Basis.from_scale(Vector3(SUB_CUBE_SIZE, SUB_CUBE_SIZE, SUB_CUBE_SIZE))
	var centers: PackedVector3Array = build_level2_cell_centers()
	for center: Vector3 in centers:
		transforms.append(Transform3D(cube_basis, center))

	if include_neighbor_shells:
		var pos_z_offset: Vector3 = Vector3(0.0, 0.0, CELL_SIZE)
		for gx: int in range(2, 7):
			for gy: int in range(2, 7):
				for gz: int in range(0, 6):
					if is_level2_voxel_solid(gx, gy, gz):
						transforms.append(Transform3D(cube_basis, voxel_to_local_center(gx, gy, gz) + pos_z_offset))

		var neg_z_offset: Vector3 = Vector3(0.0, 0.0, -CELL_SIZE)
		for gx: int in range(2, 7):
			for gy: int in range(2, 7):
				for gz: int in range(3, 9):
					if is_level2_voxel_solid(gx, gy, gz):
						transforms.append(Transform3D(cube_basis, voxel_to_local_center(gx, gy, gz) + neg_z_offset))

		var pos_x_offset: Vector3 = Vector3(CELL_SIZE, 0.0, 0.0)
		for gx: int in range(0, 6):
			for gy: int in range(2, 7):
				for gz: int in range(2, 7):
					if is_level2_voxel_solid(gx, gy, gz):
						transforms.append(Transform3D(cube_basis, voxel_to_local_center(gx, gy, gz) + pos_x_offset))

		var neg_x_offset: Vector3 = Vector3(-CELL_SIZE, 0.0, 0.0)
		for gx: int in range(3, 9):
			for gy: int in range(2, 7):
				for gz: int in range(2, 7):
					if is_level2_voxel_solid(gx, gy, gz):
						transforms.append(Transform3D(cube_basis, voxel_to_local_center(gx, gy, gz) + neg_x_offset))

	return transforms


static func get_spawn_position() -> Vector3:
	return SPAWN_POSITION


static func get_return_beacon_position() -> Vector3:
	return RETURN_BEACON_POSITION


static func _wrap_axis(value: float) -> float:
	var half: float = CELL_SIZE * 0.5
	var shifted: float = fposmod(value + half, CELL_SIZE)
	if shifted >= CELL_SIZE:
		shifted = 0.0
	return shifted - half


static func wrap_toroidal_xz(pos: Vector3) -> Vector3:
	return Vector3(_wrap_axis(pos.x), pos.y, _wrap_axis(pos.z))


static func is_point_inside_solid(pos: Vector3, margin: float = 0.0) -> bool:
	var sample_y: float = (FLOOR_Y + PLAYER_BODY_MID_OFFSET_Y) if absf(pos.y - FLOOR_Y) <= 0.15 else pos.y
	var half: float = CELL_SIZE * 0.5
	var gy: int = int(floor((sample_y + half) / SUB_CUBE_SIZE))
	if gy < 0 or gy >= GRID_DIM:
		return false

	var safe_margin: float = maxf(margin, 0.0)
	if safe_margin <= 0.00001:
		var wx: float = _wrap_axis(pos.x)
		var wz: float = _wrap_axis(pos.z)
		var gx: int = posmod(int(floor((wx + half) / SUB_CUBE_SIZE)), GRID_DIM)
		var gz: int = posmod(int(floor((wz + half) / SUB_CUBE_SIZE)), GRID_DIM)
		return is_level2_voxel_solid(gx, gy, gz)

	var min_gx: int = int(floor((pos.x - safe_margin + half) / SUB_CUBE_SIZE))
	var max_gx: int = int(floor((pos.x + safe_margin + half) / SUB_CUBE_SIZE))
	var min_gz: int = int(floor((pos.z - safe_margin + half) / SUB_CUBE_SIZE))
	var max_gz: int = int(floor((pos.z + safe_margin + half) / SUB_CUBE_SIZE))
	for ix: int in range(min_gx, max_gx + 1):
		var wrapped_gx: int = posmod(ix, GRID_DIM)
		for iz: int in range(min_gz, max_gz + 1):
			var wrapped_gz: int = posmod(iz, GRID_DIM)
			if is_level2_voxel_solid(wrapped_gx, gy, wrapped_gz):
				return true
	return false


static func resolve_walk_position(
	current_pos: Vector3,
	proposed_pos: Vector3,
	radius: float = PLAYER_RADIUS
) -> Vector3:
	var cur: Vector3 = wrap_toroidal_xz(Vector3(current_pos.x, FLOOR_Y, current_pos.z))
	var dx: float = proposed_pos.x - current_pos.x
	var dz: float = proposed_pos.z - current_pos.z

	if absf(dx) > 0.00001:
		var try_x: Vector3 = Vector3(cur.x + dx, FLOOR_Y, cur.z)
		if not is_point_inside_solid(try_x, radius):
			cur.x += dx
		elif absf(dx) > 0.0005:
			var lo_x: float = 0.0
			var hi_x: float = dx
			for _step: int in range(4):
				var mid_x: float = (lo_x + hi_x) * 0.5
				if not is_point_inside_solid(Vector3(cur.x + mid_x, FLOOR_Y, cur.z), radius):
					lo_x = mid_x
				else:
					hi_x = mid_x
			cur.x += lo_x

	if absf(dz) > 0.00001:
		var try_z: Vector3 = Vector3(cur.x, FLOOR_Y, cur.z + dz)
		if not is_point_inside_solid(try_z, radius):
			cur.z += dz
		elif absf(dz) > 0.0005:
			var lo_z: float = 0.0
			var hi_z: float = dz
			for _step: int in range(4):
				var mid_z: float = (lo_z + hi_z) * 0.5
				if not is_point_inside_solid(Vector3(cur.x, FLOOR_Y, cur.z + mid_z), radius):
					lo_z = mid_z
				else:
					hi_z = mid_z
			cur.z += lo_z

	cur = wrap_toroidal_xz(cur)
	cur.y = FLOOR_Y
	return cur


static func resolve_walk_step_with_sector_delta(
	current_pos: Vector3,
	proposed_pos: Vector3,
	radius: float = PLAYER_RADIUS
) -> Dictionary:
	var cur: Vector3 = wrap_toroidal_xz(Vector3(current_pos.x, FLOOR_Y, current_pos.z))
	var dx: float = proposed_pos.x - current_pos.x
	var dz: float = proposed_pos.z - current_pos.z

	if absf(dx) > 0.00001:
		var try_x: Vector3 = Vector3(cur.x + dx, FLOOR_Y, cur.z)
		if not is_point_inside_solid(try_x, radius):
			cur.x += dx
		elif absf(dx) > 0.0005:
			var lo_x: float = 0.0
			var hi_x: float = dx
			for _step: int in range(4):
				var mid_x: float = (lo_x + hi_x) * 0.5
				if not is_point_inside_solid(Vector3(cur.x + mid_x, FLOOR_Y, cur.z), radius):
					lo_x = mid_x
				else:
					hi_x = mid_x
			cur.x += lo_x

	if absf(dz) > 0.00001:
		var try_z: Vector3 = Vector3(cur.x, FLOOR_Y, cur.z + dz)
		if not is_point_inside_solid(try_z, radius):
			cur.z += dz
		elif absf(dz) > 0.0005:
			var lo_z: float = 0.0
			var hi_z: float = dz
			for _step: int in range(4):
				var mid_z: float = (lo_z + hi_z) * 0.5
				if not is_point_inside_solid(Vector3(cur.x, FLOOR_Y, cur.z + mid_z), radius):
					lo_z = mid_z
				else:
					hi_z = mid_z
			cur.z += lo_z

	var half: float = CELL_SIZE * 0.5
	var delta_x: int = int(floor((cur.x + half) / CELL_SIZE))
	var delta_z: int = int(floor((cur.z + half) / CELL_SIZE))
	cur = wrap_toroidal_xz(cur)
	cur.y = FLOOR_Y
	return {
		"position": cur,
		"delta_x": delta_x,
		"delta_z": delta_z,
		"wrapped": delta_x != 0 or delta_z != 0,
	}


static func get_relic_niche_anchors() -> Array[Dictionary]:
	if _cached_relic_niche_anchors.is_empty():
		var anchors: Array[Dictionary] = [
			{
				"id": "north_west",
				"wall_pos": Vector3(-4.5, FLOOR_Y, 9.0),
				"stand_pos": Vector3(-3.6, FLOOR_Y, 9.0),
				"normal": Vector3.RIGHT,
			},
			{
				"id": "north_east",
				"wall_pos": Vector3(4.5, FLOOR_Y, 9.0),
				"stand_pos": Vector3(3.6, FLOOR_Y, 9.0),
				"normal": Vector3.LEFT,
			},
			{
				"id": "south_west",
				"wall_pos": Vector3(-9.0, FLOOR_Y, -4.5),
				"stand_pos": Vector3(-9.0, FLOOR_Y, -3.6),
				"normal": Vector3.BACK,
			},
			{
				"id": "south_east",
				"wall_pos": Vector3(9.0, FLOOR_Y, 4.5),
				"stand_pos": Vector3(9.0, FLOOR_Y, 3.6),
				"normal": Vector3.FORWARD,
			},
		]
		for anchor: Dictionary in anchors:
			var normal: Vector3 = anchor["normal"] as Vector3
			anchor["yaw_rad"] = atan2(normal.x, normal.z)
		_cached_relic_niche_anchors = anchors

	var copy: Array[Dictionary] = []
	for anchor: Dictionary in _cached_relic_niche_anchors:
		copy.append(anchor.duplicate())
	return copy


static func get_skewable_corner_pillar_indices() -> PackedInt32Array:
	if not _skewable_pillars_cached:
		var indices: PackedInt32Array = PackedInt32Array()
		var seen_positions: Dictionary = {}
		var transforms: Array[Transform3D] = build_render_instance_transforms(true)
		for idx: int in range(transforms.size()):
			var origin: Vector3 = transforms[idx].origin
			if not (is_equal_approx(origin.y, -3.0) or is_equal_approx(origin.y, 0.0)):
				continue
			var wrapped: Vector3 = wrap_toroidal_xz(origin)
			var adjacent_to_corridor: bool = (
				absf(absf(wrapped.x) - 4.5) <= SUB_CUBE_SIZE * 0.5
				or absf(absf(wrapped.z) - 4.5) <= SUB_CUBE_SIZE * 0.5
			)
			if not adjacent_to_corridor:
				continue
			if not is_point_inside_solid(Vector3(wrapped.x, origin.y, wrapped.z)):
				continue
			var key: String = "%.1f|%.1f|%.1f" % [wrapped.x, origin.y, wrapped.z]
			if seen_positions.has(key):
				continue
			seen_positions[key] = true
			indices.append(idx)
		_cached_skewable_corner_pillar_indices = indices
		_skewable_pillars_cached = true
	return _cached_skewable_corner_pillar_indices.duplicate()
