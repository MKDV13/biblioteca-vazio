class_name TaygetaArchitecture
extends RefCounted

const MODE_ORGANIC: String = "organic"
const MODE_TIER_0: String = "tier_0"
const MODE_TIER_1: String = "tier_1"
const MODE_TIER_2: String = "tier_2"
const MODE_TIER_3: String = "tier_3"

const VALID_MODES: Array[String] = [
	MODE_ORGANIC,
	MODE_TIER_0,
	MODE_TIER_1,
	MODE_TIER_2,
	MODE_TIER_3,
]

const DEFAULT_DESK_CLEARANCE: float = 4.6
const TIER_0_ARENA_RADIUS: float = 9.5

const RING_0_CAPACITY: int = 7
const RING_1_CAPACITY: int = 8
const UPPER_GALLERY_CAPACITY: int = 9

const RING_0_RADIUS: float = 5.25
const RING_1_RADIUS: float = 7.40
const UPPER_GALLERY_Y: float = 3.65
const GALLERY_LEVEL_SPACING: float = 3.90
const GALLERY_RADIAL_OFFSET: float = 0.55
const MONOLITH_RADIAL_OFFSET: float = 0.72

const MONOLITH_BAY_WIDTH: float = 2.15
const MONOLITH_BAY_HEIGHT: float = 3.55
const MONOLITH_BAY_DEPTH: float = 0.44
const MONOLITH_SHELF_LEVELS: int = 6

const MAX_MONOLITH_BOOKS: int = 640
const LOD_BOOK_BASE_SIZE: Vector3 = Vector3(0.105, 0.36, 0.28)

const MONOLITH_BOOK_PALETTE: Array[Color] = [
	Color(0.32, 0.11, 0.12, 1.0), # bordô profundo
	Color(0.11, 0.19, 0.30, 1.0), # azul-marinho escuro
	Color(0.12, 0.24, 0.16, 1.0), # musgo escuro
	Color(0.36, 0.23, 0.11, 1.0), # ocre queimado
	Color(0.29, 0.14, 0.10, 1.0), # mogno
	Color(0.17, 0.20, 0.25, 1.0), # ardósia
	Color(0.30, 0.19, 0.12, 1.0), # couro marrom
	Color(0.25, 0.13, 0.22, 1.0), # ameixa
	Color(0.23, 0.24, 0.13, 1.0), # oliva
	Color(0.34, 0.28, 0.20, 1.0), # linho envelhecido
]


static func normalize_mode(raw_mode: String) -> String:
	var clean: String = raw_mode.strip_edges().to_lower()
	if VALID_MODES.has(clean):
		return clean
	return MODE_ORGANIC


static func compute_growth_tier(
	shelf_count: int,
	item_count: int,
	mode_override: String = MODE_ORGANIC
) -> Dictionary:
	var safe_shelves: int = maxi(shelf_count, 0)
	var safe_items: int = maxi(item_count, 0)
	var clean_mode: String = normalize_mode(mode_override)

	var tier: int = 0
	var is_override: bool = false
	match clean_mode:
		MODE_TIER_0:
			tier = 0
			is_override = true
		MODE_TIER_1:
			tier = 1
			is_override = true
		MODE_TIER_2:
			tier = 2
			is_override = true
		MODE_TIER_3:
			tier = 3
			is_override = true
		_:
			if safe_shelves >= 15 or safe_items >= 400:
				tier = 3
			elif safe_shelves >= 8 or safe_items >= 160:
				tier = 2
			elif safe_shelves >= 4 or safe_items >= 40:
				tier = 1
			else:
				tier = 0

	var growth_ratio: float = (
		float(tier) / 3.0
		if is_override
		else maxf(
			clampf(float(safe_shelves) / 15.0, 0.0, 1.0),
			clampf(float(safe_items) / 400.0, 0.0, 1.0)
		)
	)

	var tier_id: String = "estudo_intimo"
	var tier_name: String = "Estúdio Íntimo"
	var arena_radius: float = TIER_0_ARENA_RADIUS
	var pillar_count: int = 0
	var pillar_height: float = 0.0
	var pillar_radius: float = 0.0
	var upper_gallery_levels: int = 0
	var gallery_heights: PackedFloat32Array = PackedFloat32Array()
	var monolith_bay_count: int = 0
	var brass_ring_radii: PackedFloat32Array = PackedFloat32Array()
	var fog_density_scale: float = 1.0

	if tier == 1:
		tier_id = "galeria_inicial"
		tier_name = "Galeria Inicial"
		arena_radius = 11.5
		pillar_count = 8
		pillar_height = 11.0
		pillar_radius = 7.4
		upper_gallery_levels = 1
		gallery_heights = PackedFloat32Array([UPPER_GALLERY_Y])
		monolith_bay_count = 10
		brass_ring_radii = PackedFloat32Array([5.2])
		fog_density_scale = 0.90
	elif tier == 2:
		tier_id = "anfiteatro_taygeta"
		tier_name = "Anfiteatro Taygeta"
		arena_radius = 13.5
		pillar_count = 12
		pillar_height = 17.5
		pillar_radius = 9.2
		upper_gallery_levels = 2
		gallery_heights = PackedFloat32Array([UPPER_GALLERY_Y, UPPER_GALLERY_Y + GALLERY_LEVEL_SPACING])
		monolith_bay_count = 24
		brass_ring_radii = PackedFloat32Array([5.2, 8.2])
		fog_density_scale = 0.78
	elif tier >= 3:
		tier_id = "torre_monumental"
		tier_name = "Torre Monumental"
		arena_radius = 15.5
		pillar_count = 16
		pillar_height = 24.0
		pillar_radius = 10.8
		upper_gallery_levels = 3
		gallery_heights = PackedFloat32Array([
			UPPER_GALLERY_Y,
			UPPER_GALLERY_Y + GALLERY_LEVEL_SPACING,
			UPPER_GALLERY_Y + GALLERY_LEVEL_SPACING * 2.0,
		])
		monolith_bay_count = 42
		brass_ring_radii = PackedFloat32Array([5.2, 8.2, 10.6])
		fog_density_scale = 0.66

	return {
		"tier": tier,
		"tier_id": tier_id,
		"tier_name": tier_name,
		"mode": clean_mode,
		"growth_ratio": growth_ratio,
		"arena_radius": arena_radius,
		"pillar_count": pillar_count,
		"pillar_height": pillar_height,
		"pillar_radius": pillar_radius,
		"upper_gallery_levels": upper_gallery_levels,
		"gallery_heights": gallery_heights,
		"monolith_bay_count": monolith_bay_count,
		"brass_ring_radii": brass_ring_radii,
		"fog_density_scale": fog_density_scale,
	}


static func compute_taygeta_shelf_slots(
	shelf_count: int,
	tier_info: Dictionary,
	seed_value: int = 42
) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	if shelf_count <= 0:
		return slots

	var base_descs: Array[Dictionary] = ShelfQuery.compute_deterministic_slot_descriptors(
		shelf_count,
		seed_value,
		DEFAULT_DESK_CLEARANCE
	)

	var pillar_radius: float = float(tier_info.get("pillar_radius", 0.0))
	var tier_num: int = int(tier_info.get("tier", 0))

	var base_r1: float = RING_1_RADIUS
	if pillar_radius > 0.0 and absf(pillar_radius - RING_1_RADIUS) < 0.70:
		base_r1 = pillar_radius - 0.75

	var r_upper: float = (pillar_radius + GALLERY_RADIAL_OFFSET) if pillar_radius > 0.0 else 8.20

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value ^ 0x271828

	var ring0_count: int = mini(shelf_count, RING_0_CAPACITY)
	var ring1_count: int = mini(maxi(shelf_count - RING_0_CAPACITY, 0), RING_1_CAPACITY)
	var remaining_upper: int = maxi(shelf_count - RING_0_CAPACITY - RING_1_CAPACITY, 0)

	# Anel 0 — arco frontal confortável (acesso imediato a pé)
	var step0_rad: float = deg_to_rad(28.0)
	var span0_rad: float = step0_rad * float(maxi(ring0_count - 1, 0))
	for local_idx: int in range(ring0_count):
		var t: float = 0.5 if ring0_count == 1 else float(local_idx) / float(ring0_count - 1)
		var angle: float = lerpf(-span0_rad * 0.5, span0_rad * 0.5, t)
		var jitter: float = _extract_radial_jitter(base_descs, local_idx, rng, -0.08, 0.12)
		var radius: float = maxf(RING_0_RADIUS + jitter, 5.05)
		slots.append(_make_shelf_slot(local_idx, 0, 0, 0.0, radius, angle, false, 0))

	# Anel 1 — piso concêntrico (convocável)
	var step1_rad: float = deg_to_rad(26.0)
	var span1_rad: float = step1_rad * float(maxi(ring1_count - 1, 0))
	for local_idx: int in range(ring1_count):
		var slot_idx: int = RING_0_CAPACITY + local_idx
		var t: float = 0.5 if ring1_count == 1 else float(local_idx) / float(ring1_count - 1)
		var angle: float = lerpf(-span1_rad * 0.5, span1_rad * 0.5, t)
		var jitter: float = _extract_radial_jitter(base_descs, slot_idx, rng, -0.06, 0.10)
		var radius: float = maxf(base_r1 + jitter, DEFAULT_DESK_CLEARANCE + 1.5)
		slots.append(_make_shelf_slot(slot_idx, 1, 0, 0.0, radius, angle, true, tier_num))

	# Galerias Superiores (nível 1 em y=3.65; excedentes > 24 vão para nível 2 em y=7.55)
	var upper_cursor: int = 0
	var elev_tier: int = 1
	while upper_cursor < remaining_upper:
		var level_count: int = mini(remaining_upper - upper_cursor, UPPER_GALLERY_CAPACITY)
		var target_y: float = UPPER_GALLERY_Y + float(elev_tier - 1) * GALLERY_LEVEL_SPACING
		var step_u_rad: float = deg_to_rad(22.0)
		var span_u_rad: float = step_u_rad * float(maxi(level_count - 1, 0))
		for local_idx: int in range(level_count):
			var slot_idx: int = RING_0_CAPACITY + RING_1_CAPACITY + upper_cursor + local_idx
			var t: float = 0.5 if level_count == 1 else float(local_idx) / float(level_count - 1)
			var angle: float = lerpf(-span_u_rad * 0.5, span_u_rad * 0.5, t)
			slots.append(_make_shelf_slot(slot_idx, 1, elev_tier, target_y, r_upper, angle, true, tier_num))
		upper_cursor += level_count
		elev_tier += 1

	return slots


static func compute_summon_swap_plan(
	slots: Array[Dictionary],
	target_index: int,
	camera_pos: Vector3,
	camera_forward: Vector3
) -> Dictionary:
	if target_index < 0 or target_index >= slots.size():
		return {"valid": false}

	var target_slot: Dictionary = slots[target_index]
	var target_ring: int = int(target_slot.get("ring_index", 0))
	var target_elev: int = int(target_slot.get("elevation_tier", 0))
	if target_ring == 0 and target_elev == 0:
		return {"valid": false}

	var fwd_xz: Vector3 = Vector3(camera_forward.x, 0.0, camera_forward.z)
	if fwd_xz.length_squared() <= 0.0001:
		fwd_xz = Vector3(0.0, 0.0, -1.0)
	else:
		fwd_xz = fwd_xz.normalized()

	var cam_xz: Vector3 = Vector3(camera_pos.x, 0.0, camera_pos.z)

	var best_front_idx: int = -1
	var best_score: float = -INF

	for i: int in range(slots.size()):
		if i == target_index:
			continue
		var candidate: Dictionary = slots[i]
		if int(candidate.get("ring_index", 0)) != 0 or int(candidate.get("elevation_tier", 0)) != 0:
			continue
		var c_pos: Vector3 = candidate.get("position", Vector3.ZERO) as Vector3
		var to_slot: Vector3 = Vector3(c_pos.x - cam_xz.x, 0.0, c_pos.z - cam_xz.z)
		var align_cam: float = 0.0
		if to_slot.length_squared() > 0.0001:
			align_cam = fwd_xz.dot(to_slot.normalized())
		var angle_rad: float = float(candidate.get("angle_rad", 0.0))
		var score: float = align_cam * 0.85 + cos(angle_rad) * 0.15
		if score > best_score:
			best_score = score
			best_front_idx = i

	if best_front_idx < 0:
		return {"valid": false}

	return {
		"valid": true,
		"target_index": target_index,
		"front_index": best_front_idx,
		"target_new_slot": slots[best_front_idx].duplicate(true),
		"front_new_slot": target_slot.duplicate(true),
	}


static func build_architecture_layout(
	tier_info: Dictionary,
	seed_value: int = 42
) -> Dictionary:
	var tier: int = int(tier_info.get("tier", 0))
	var pillar_count: int = int(tier_info.get("pillar_count", 0))
	var pillar_radius: float = float(tier_info.get("pillar_radius", 0.0))
	var raw_heights: Variant = tier_info.get("gallery_heights", PackedFloat32Array())
	var gallery_heights: PackedFloat32Array = raw_heights as PackedFloat32Array if raw_heights is PackedFloat32Array else PackedFloat32Array()
	var monolith_bay_count: int = int(tier_info.get("monolith_bay_count", 0))
	var raw_rings: Variant = tier_info.get("brass_ring_radii", PackedFloat32Array())
	var brass_rings: PackedFloat32Array = raw_rings as PackedFloat32Array if raw_rings is PackedFloat32Array else PackedFloat32Array()

	var pillars: Array[Transform3D] = []
	var gallery_arcs: Array[Transform3D] = []
	var monolith_bays: Array[Transform3D] = []
	var monolith_books: Array[Dictionary] = []

	if tier <= 0 or pillar_count <= 0 or pillar_radius <= 0.0:
		return {
			"tier": tier,
			"pillars": pillars,
			"gallery_arcs": gallery_arcs,
			"gallery_radius": 0.0,
			"gallery_arc_rad": 0.0,
			"monolith_bays": monolith_bays,
			"monolith_books": monolith_books,
			"brass_rings": PackedFloat32Array(),
		}

	var gallery_radius: float = pillar_radius + GALLERY_RADIAL_OFFSET
	var gallery_arc_rad: float = TAU / float(pillar_count)
	var monolith_radius: float = gallery_radius + MONOLITH_RADIAL_OFFSET

	# 1. Pilares (deslocados meio arco para manter vista frontal -Z limpa)
	for k: int in range(pillar_count):
		var angle: float = ((float(k) + 0.5) / float(pillar_count)) * TAU
		var pos: Vector3 = Vector3(sin(angle) * pillar_radius, 0.0, -cos(angle) * pillar_radius)
		var xform: Transform3D = Transform3D(Basis.IDENTITY, pos).looking_at(Vector3.ZERO, Vector3.UP)
		pillars.append(xform)

	# 2. Arcos de galeria alinhados exatamente entre os pilares
	for h_idx: int in range(gallery_heights.size()):
		var gal_y: float = gallery_heights[h_idx]
		for k: int in range(pillar_count):
			var center_ang: float = float(k) * gallery_arc_rad
			var xform: Transform3D = Transform3D(Basis(Vector3.UP, -center_ang), Vector3(0.0, gal_y, 0.0))
			gallery_arcs.append(xform)

	# 3. Baias monolíticas distribuídas entre o piso (corredor frontal livre) e as galerias
	if monolith_bay_count > 0:
		var floor_angles: PackedFloat32Array = PackedFloat32Array()
		var floor_candidates: int = maxi(pillar_count, 8)
		for k: int in range(floor_candidates):
			var ang: float = (float(k) / float(floor_candidates)) * TAU
			var signed_ang: float = wrapf(ang, -PI, PI)
			if absf(signed_ang) < deg_to_rad(25.0):
				continue
			floor_angles.append(ang)

		var target_floor: int = mini(floor_angles.size(), maxi(4, int(round(float(monolith_bay_count) * 0.35))))
		if gallery_heights.is_empty():
			target_floor = mini(floor_angles.size(), monolith_bay_count)

		for f_idx: int in range(target_floor):
			var ang_idx: int = int(floor(float(f_idx) * float(floor_angles.size()) / float(maxi(target_floor, 1))))
			ang_idx = clampi(ang_idx, 0, floor_angles.size() - 1)
			var ang: float = floor_angles[ang_idx]
			var pos: Vector3 = Vector3(sin(ang) * monolith_radius, 0.0, -cos(ang) * monolith_radius)
			monolith_bays.append(Transform3D(Basis.IDENTITY, pos).looking_at(Vector3.ZERO, Vector3.UP))

		var remaining_bays: int = monolith_bay_count - monolith_bays.size()
		var level_count: int = gallery_heights.size()
		if remaining_bays > 0 and level_count > 0:
			var base_per_level: int = remaining_bays / level_count
			var extra: int = remaining_bays % level_count
			for lv: int in range(level_count):
				var lv_bays: int = base_per_level + (1 if lv < extra else 0)
				if lv_bays <= 0:
					continue
				var bay_y: float = gallery_heights[lv]
				var phase: float = (0.5 / float(lv_bays)) * TAU if (lv % 2 == 1) else 0.0
				for b_idx: int in range(lv_bays):
					var ang: float = phase + (float(b_idx) / float(lv_bays)) * TAU
					var pos: Vector3 = Vector3(sin(ang) * monolith_radius, bay_y, -cos(ang) * monolith_radius)
					monolith_bays.append(
						Transform3D(Basis.IDENTITY, pos).looking_at(Vector3(0.0, bay_y, 0.0), Vector3.UP)
					)

	# 4. Livros em silhueta dentro das baias monolíticas (determinístico, <= MAX_MONOLITH_BOOKS)
	if not monolith_bays.is_empty():
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value ^ 0x5A3C1
		var books_per_bay: int = mini(18, maxi(6, int(630 / maxi(monolith_bays.size(), 1))))
		var frame_t: float = 0.055
		var usable_w: float = MONOLITH_BAY_WIDTH - frame_t * 2.0 - 0.14
		var usable_h: float = MONOLITH_BAY_HEIGHT - frame_t * 2.0
		var band_h: float = usable_h / float(MONOLITH_SHELF_LEVELS)

		for bay_xf: Transform3D in monolith_bays:
			if monolith_books.size() >= MAX_MONOLITH_BOOKS:
				break
			var placed_in_bay: int = 0
			var base_lv: int = rng.randi_range(0, MONOLITH_SHELF_LEVELS - 1)
			for lv_step: int in range(MONOLITH_SHELF_LEVELS):
				if placed_in_bay >= books_per_bay or monolith_books.size() >= MAX_MONOLITH_BOOKS:
					break
				var lv: int = (base_lv + lv_step) % MONOLITH_SHELF_LEVELS
				var surface_y: float = frame_t + float(lv) * band_h
				var cursor_x: float = -usable_w * 0.5 + rng.randf_range(0.02, 0.22)
				var max_x: float = usable_w * 0.5 - 0.04
				while cursor_x < max_x and placed_in_bay < books_per_bay and monolith_books.size() < MAX_MONOLITH_BOOKS:
					var bw: float = rng.randf_range(0.085, 0.175)
					if cursor_x + bw > max_x:
						break
					var bh: float = rng.randf_range(0.32, minf(0.46, band_h * 0.80))
					var bd: float = rng.randf_range(0.24, 0.30)
					var book_scale: Vector3 = Vector3(
						bw / LOD_BOOK_BASE_SIZE.x,
						bh / LOD_BOOK_BASE_SIZE.y,
						bd / LOD_BOOK_BASE_SIZE.z
					)
					var local_pos: Vector3 = Vector3(
						cursor_x + bw * 0.5,
						surface_y + bh * 0.5,
						-0.02 + rng.randf_range(-0.025, 0.025)
					)
					var local_basis: Basis = Basis(Vector3.UP, PI) * Basis.from_scale(book_scale)
					var book_xf: Transform3D = bay_xf * Transform3D(local_basis, local_pos)

					var base_col: Color = MONOLITH_BOOK_PALETTE[rng.randi_range(0, MONOLITH_BOOK_PALETTE.size() - 1)]
					var col: Color = Color.from_hsv(
						fposmod(base_col.h + rng.randf_range(-0.02, 0.02), 1.0),
						clampf(base_col.s + rng.randf_range(-0.05, 0.05), 0.10, 0.60),
						clampf(base_col.v + rng.randf_range(-0.04, 0.05), 0.12, 0.42),
						1.0
					)
					monolith_books.append({
						"transform": book_xf,
						"color": col,
					})
					placed_in_bay += 1
					cursor_x += bw + rng.randf_range(0.02, 0.24)

	return {
		"tier": tier,
		"pillars": pillars,
		"gallery_arcs": gallery_arcs,
		"gallery_radius": gallery_radius,
		"gallery_arc_rad": gallery_arc_rad,
		"monolith_bays": monolith_bays,
		"monolith_books": monolith_books,
		"brass_rings": brass_rings,
	}


static func _make_shelf_slot(
	slot_index: int,
	ring_index: int,
	elevation_tier: int,
	target_y: float,
	radius: float,
	angle_rad: float,
	summonable: bool,
	scale_tier: int
) -> Dictionary:
	var pos: Vector3 = Vector3(sin(angle_rad) * radius, target_y, -cos(angle_rad) * radius)
	var xform: Transform3D = Transform3D(Basis.IDENTITY, pos).looking_at(
		Vector3(0.0, target_y, 0.0),
		Vector3.UP
	)
	var yaw: float = xform.basis.get_euler().y
	return {
		"slot_index": slot_index,
		"ring_index": ring_index,
		"elevation_tier": elevation_tier,
		"target_y": target_y,
		"elevation_y": target_y,
		"position": pos,
		"yaw": yaw,
		"transform": xform,
		"radius": radius,
		"angle_rad": angle_rad,
		"summonable": summonable,
		"scale_tier": scale_tier,
	}


static func _extract_radial_jitter(
	base_descs: Array[Dictionary],
	index: int,
	rng: RandomNumberGenerator,
	min_j: float,
	max_j: float
) -> float:
	if index >= 0 and index < base_descs.size():
		var base_r: float = float(base_descs[index].get("radius", RING_0_RADIUS))
		var derived: float = fposmod(base_r * 13.73, 1.0)
		return lerpf(min_j, max_j, derived)
	return rng.randf_range(min_j, max_j)
