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
const TIER_0_ARENA_RADIUS: float = 12.6
const TIER_0_PERIMETER_ARENA_RADIUS: float = 14.4

const ORGANIC_TIER_1_SHELVES: int = 16
const ORGANIC_TIER_1_ITEMS: int = 450
const ORGANIC_TIER_2_SHELVES: int = 22
const ORGANIC_TIER_2_ITEMS: int = 800
const ORGANIC_TIER_3_SHELVES: int = 30
const ORGANIC_TIER_3_ITEMS: int = 1200

const FLOOR_HEIGHT: float = 3.65
const DRUM_SEGMENTS: int = 24
const BALCONY_DECK_DEPTH: float = 1.05
const CENTRAL_DAIS_INNER_RADIUS: float = 1.95
const CENTRAL_DAIS_OUTER_RADIUS: float = 2.35

const INNER_RING_RADIUS: float = 7.00
const INNER_RING_CAPACITY: int = 16
const EAST_WING_CAPACITY: int = 4
const FLOOR_INNER_AND_WING_CAPACITY: int = 20
const PERIMETER_RING_CAPACITY: int = 16
const PERIMETER_MIN_RADIUS: float = 12.90

const WING_X_OFFSET: float = 9.30
const WING_Z_INNER: float = 2.20
const WING_Z_OUTER: float = 4.50
const QUADRANT_ANGLES_DEG: Array[float] = [
	-18.0, 18.0, -36.0, 36.0, -54.0, 54.0, -72.0, 72.0,
	-108.0, 108.0, -126.0, 126.0, -144.0, 144.0, -162.0, 162.0,
]

const RING_0_CAPACITY: int = INNER_RING_CAPACITY
const RING_1_CAPACITY: int = EAST_WING_CAPACITY
const UPPER_GALLERY_CAPACITY: int = 12

const RING_0_RADIUS: float = INNER_RING_RADIUS
const RING_1_RADIUS: float = 9.30
const UPPER_GALLERY_Y: float = FLOOR_HEIGHT
const GALLERY_LEVEL_SPACING: float = FLOOR_HEIGHT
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
			if safe_shelves >= ORGANIC_TIER_3_SHELVES or safe_items >= ORGANIC_TIER_3_ITEMS:
				tier = 3
			elif safe_shelves >= ORGANIC_TIER_2_SHELVES or safe_items >= ORGANIC_TIER_2_ITEMS:
				tier = 2
			elif safe_shelves >= ORGANIC_TIER_1_SHELVES or safe_items >= ORGANIC_TIER_1_ITEMS:
				tier = 1
			else:
				tier = 0

	var growth_ratio: float = (
		float(tier) / 3.0
		if is_override
		else maxf(
			clampf(float(safe_shelves) / float(ORGANIC_TIER_3_SHELVES), 0.0, 1.0),
			clampf(float(safe_items) / float(ORGANIC_TIER_3_ITEMS), 0.0, 1.0)
		)
	)

	var open_ground_floor: bool = (clean_mode == MODE_TIER_0 or clean_mode == MODE_ORGANIC)

	var tier_id: String = "estudo_intimo"
	var tier_name: String = "Vazio Puro"
	var arena_radius: float = (
		TIER_0_PERIMETER_ARENA_RADIUS
		if safe_shelves > FLOOR_INNER_AND_WING_CAPACITY
		else TIER_0_ARENA_RADIUS
	)
	var drum_radius: float = 0.0
	var drum_floors: int = 0
	var drum_segments: int = DRUM_SEGMENTS
	# Mantem o pódio central desligado durante todo o Tier 0 para preservar o Vazio Puro até o Tier 1.
	var has_central_dais: bool = false
	var pillar_count: int = 0
	var pillar_height: float = 0.0
	var pillar_radius: float = 0.0
	var upper_gallery_levels: int = 0
	var gallery_heights: PackedFloat32Array = PackedFloat32Array()
	var monolith_bay_count: int = 0
	var brass_ring_radii: PackedFloat32Array = PackedFloat32Array()
	var fog_density_scale: float = 0.88

	if tier == 1:
		tier_id = "galeria_inicial"
		tier_name = "Galeria Taygeta"
		arena_radius = 12.4
		drum_radius = 13.4
		drum_floors = 2
		has_central_dais = true
		pillar_count = DRUM_SEGMENTS
		pillar_height = FLOOR_HEIGHT * 2.0
		pillar_radius = 13.25
		upper_gallery_levels = 1
		gallery_heights = PackedFloat32Array([FLOOR_HEIGHT])
		monolith_bay_count = 48
		brass_ring_radii = PackedFloat32Array([7.00])
		fog_density_scale = 0.80
	elif tier == 2:
		tier_id = "anfiteatro_taygeta"
		tier_name = "Anfiteatro Taygeta"
		arena_radius = 13.4
		drum_radius = 14.4
		drum_floors = 5
		has_central_dais = true
		pillar_count = DRUM_SEGMENTS
		pillar_height = FLOOR_HEIGHT * 5.0
		pillar_radius = 14.25
		upper_gallery_levels = 4
		gallery_heights = PackedFloat32Array([
			FLOOR_HEIGHT,
			FLOOR_HEIGHT * 2.0,
			FLOOR_HEIGHT * 3.0,
			FLOOR_HEIGHT * 4.0,
		])
		monolith_bay_count = 120
		brass_ring_radii = PackedFloat32Array([7.00, 11.60])
		fog_density_scale = 0.72
	elif tier >= 3:
		tier_id = "torre_monumental"
		tier_name = "Biblioteca de Taygeta"
		arena_radius = 14.4
		drum_radius = 15.4
		drum_floors = 10
		has_central_dais = true
		pillar_count = DRUM_SEGMENTS
		pillar_height = FLOOR_HEIGHT * 10.0
		pillar_radius = 15.25
		upper_gallery_levels = 9
		gallery_heights = PackedFloat32Array()
		for lv: int in range(1, 10):
			gallery_heights.append(FLOOR_HEIGHT * float(lv))
		monolith_bay_count = 240
		brass_ring_radii = PackedFloat32Array([7.00, 11.60, 13.80])
		fog_density_scale = 0.64

	return {
		"tier": tier,
		"tier_id": tier_id,
		"tier_name": tier_name,
		"mode": clean_mode,
		"growth_ratio": growth_ratio,
		"open_ground_floor": open_ground_floor,
		"arena_radius": arena_radius,
		"floor_height": FLOOR_HEIGHT,
		"drum_radius": drum_radius,
		"drum_floors": drum_floors,
		"drum_segments": drum_segments,
		"has_central_dais": has_central_dais,
		"pillar_count": pillar_count,
		"pillar_height": pillar_height,
		"pillar_radius": pillar_radius,
		"upper_gallery_levels": upper_gallery_levels,
		"gallery_heights": gallery_heights,
		"monolith_bay_count": monolith_bay_count,
		"brass_ring_radii": brass_ring_radii,
		"fog_density_scale": fog_density_scale,
	}


static func compute_apocrypha_wing_slot(category: String) -> Dictionary:
	var clean_cat: String = category.strip_edges().to_lower()
	var slot_index: int = 103
	var pos: Vector3 = Vector3(-WING_X_OFFSET, 0.0, WING_Z_OUTER)
	var look_dir: Vector3 = Vector3(0.0, 0.0, -1.0)
	match clean_cat:
		"history":
			slot_index = 100
			pos = Vector3(-WING_X_OFFSET, 0.0, -WING_Z_INNER)
			look_dir = Vector3(0.0, 0.0, -1.0)
		"curiosities":
			slot_index = 101
			pos = Vector3(-WING_X_OFFSET, 0.0, -WING_Z_OUTER)
			look_dir = Vector3(0.0, 0.0, 1.0)
		"events":
			slot_index = 102
			pos = Vector3(-WING_X_OFFSET, 0.0, WING_Z_INNER)
			look_dir = Vector3(0.0, 0.0, 1.0)
		_:
			slot_index = 103
			pos = Vector3(-WING_X_OFFSET, 0.0, WING_Z_OUTER)
			look_dir = Vector3(0.0, 0.0, -1.0)
	return _make_wing_shelf_slot(slot_index, 1, 0, pos, look_dir, false, 0, "west_apocrypha")


static func compute_taygeta_shelf_slots(
	shelf_count: int,
	tier_info: Dictionary,
	seed_value: int = 42
) -> Array[Dictionary]:
	var slots: Array[Dictionary] = []
	if shelf_count <= 0:
		return slots

	var _unused_seed: int = seed_value
	var drum_radius: float = float(tier_info.get("drum_radius", 0.0))
	var drum_floors: int = int(tier_info.get("drum_floors", 0))
	var floor_h: float = float(tier_info.get("floor_height", FLOOR_HEIGHT))
	var tier_num: int = int(tier_info.get("tier", 0))
	var open_ground_floor: bool = bool(tier_info.get("open_ground_floor", tier_num == 0))

	var inner_count: int = mini(shelf_count, INNER_RING_CAPACITY)
	var east_wing_count: int = mini(maxi(shelf_count - INNER_RING_CAPACITY, 0), EAST_WING_CAPACITY)
	var overflow_count: int = maxi(shelf_count - FLOOR_INNER_AND_WING_CAPACITY, 0)

	# 1. Anel Interno — 4 arcos x 4 em R = 7.00 m (preenchimento frontal-simétrico, 4 corredores cardeais abertos)
	for local_idx: int in range(inner_count):
		var angle_rad: float = deg_to_rad(QUADRANT_ANGLES_DEG[local_idx])
		slots.append(_make_shelf_slot(local_idx, 0, 0, 0.0, INNER_RING_RADIUS, angle_rad, false, 0))

	# 2. Ala Externa Leste (+X) — estantes 17..20 (espelho da Ala Oeste Ø, térreo caminhável direto)
	var east_positions: Array[Vector3] = [
		Vector3(WING_X_OFFSET, 0.0, -WING_Z_INNER),
		Vector3(WING_X_OFFSET, 0.0, -WING_Z_OUTER),
		Vector3(WING_X_OFFSET, 0.0, WING_Z_INNER),
		Vector3(WING_X_OFFSET, 0.0, WING_Z_OUTER),
	]
	var east_look_dirs: Array[Vector3] = [
		Vector3(0.0, 0.0, -1.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(0.0, 0.0, -1.0),
	]
	for local_idx: int in range(east_wing_count):
		var slot_idx: int = INNER_RING_CAPACITY + local_idx
		slots.append(_make_wing_shelf_slot(
			slot_idx,
			1,
			0,
			east_positions[local_idx],
			east_look_dirs[local_idx],
			false,
			tier_num,
			"east_wing"
		))

	if overflow_count <= 0:
		return slots

	var r_upper: float = (drum_radius - 1.65) if drum_radius > 0.0 else 11.75

	# 3. Transbordo (estantes 21+)
	if open_ground_floor:
		var r_perim: float = maxf(PERIMETER_MIN_RADIUS, drum_radius - 0.50)
		var perim_count: int = mini(overflow_count, PERIMETER_RING_CAPACITY)
		for local_idx: int in range(perim_count):
			var slot_idx: int = FLOOR_INNER_AND_WING_CAPACITY + local_idx
			var angle_rad: float = deg_to_rad(QUADRANT_ANGLES_DEG[local_idx])
			slots.append(_make_shelf_slot(slot_idx, 2, 0, 0.0, r_perim, angle_rad, false, tier_num))

		var remaining_after_perim: int = overflow_count - perim_count
		if remaining_after_perim > 0:
			var base_idx: int = FLOOR_INNER_AND_WING_CAPACITY + perim_count
			if drum_floors >= 2:
				var upper_cursor: int = 0
				var elev_tier: int = 1
				while upper_cursor < remaining_after_perim:
					var level_count: int = mini(remaining_after_perim - upper_cursor, UPPER_GALLERY_CAPACITY)
					var target_y: float = floor_h * float(elev_tier)
					var step_u_rad: float = deg_to_rad(22.0)
					var span_u_rad: float = step_u_rad * float(maxi(level_count - 1, 0))
					for local_idx: int in range(level_count):
						var slot_idx: int = base_idx + upper_cursor + local_idx
						var t: float = 0.5 if level_count == 1 else float(local_idx) / float(level_count - 1)
						var angle: float = lerpf(-span_u_rad * 0.5, span_u_rad * 0.5, t)
						slots.append(_make_shelf_slot(slot_idx, 3, elev_tier, target_y, r_upper, angle, true, tier_num))
					upper_cursor += level_count
					elev_tier += 1
			else:
				var r_extra: float = r_perim + 2.8
				for local_idx: int in range(remaining_after_perim):
					var slot_idx: int = base_idx + local_idx
					var ring_pos: int = local_idx % QUADRANT_ANGLES_DEG.size()
					var ring_step: int = int(floor(float(local_idx) / float(QUADRANT_ANGLES_DEG.size())))
					var angle_rad: float = deg_to_rad(QUADRANT_ANGLES_DEG[ring_pos])
					slots.append(_make_shelf_slot(slot_idx, 3 + ring_step, 0, 0.0, r_extra + float(ring_step) * 2.8, angle_rad, false, tier_num))
	else:
		# Modos Taygeta puros (térreo cenográfico fechado): estantes 21+ vão para galerias superiores (2º+ andar)
		var upper_cursor: int = 0
		var elev_tier: int = 1
		while upper_cursor < overflow_count:
			var level_count: int = mini(overflow_count - upper_cursor, UPPER_GALLERY_CAPACITY)
			var target_y: float = floor_h * float(elev_tier)
			var step_u_rad: float = deg_to_rad(22.0)
			var span_u_rad: float = step_u_rad * float(maxi(level_count - 1, 0))
			for local_idx: int in range(level_count):
				var slot_idx: int = FLOOR_INNER_AND_WING_CAPACITY + upper_cursor + local_idx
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
	var target_elev: int = int(target_slot.get("elevation_tier", 0))
	var is_summonable: bool = bool(target_slot.get("summonable", target_elev >= 1))
	if not is_summonable:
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


static func _make_wing_shelf_slot(
	slot_index: int,
	ring_index: int,
	elevation_tier: int,
	pos: Vector3,
	look_dir: Vector3,
	summonable: bool,
	scale_tier: int,
	zone: String
) -> Dictionary:
	var target_y: float = pos.y
	var safe_dir: Vector3 = look_dir.normalized() if look_dir.length_squared() > 0.0001 else Vector3(0.0, 0.0, -1.0)
	var xform: Transform3D = Transform3D(Basis.IDENTITY, pos).looking_at(pos + safe_dir, Vector3.UP)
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
		"radius": Vector2(pos.x, pos.z).length(),
		"angle_rad": atan2(pos.x, -pos.z),
		"summonable": summonable,
		"scale_tier": scale_tier,
		"zone": zone,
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
