class_name ShelfQuery
extends RefCounted

const DEFAULT_MAX_SHELVES: int = 12
const DEFAULT_LAYOUT_SEED: int = 42
const RING_BASE_MARGIN: float = 1.2
const RING_DEPTH_STEP: float = 3.2
const BASE_SLOTS_PER_RING: int = 5
const RING_ARC_HALF_ANGLE_RAD: float = deg_to_rad(62.0)


static func list_all_tags(snapshot: CatalogSnapshot) -> Array[String]:
	var tags: Array[String] = []
	if snapshot == null:
		return tags

	var seen: Dictionary = {}
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		for raw_tag: String in anchor.tags:
			var tag: String = CatalogRepository.normalize_tag(raw_tag)
			if tag.is_empty() or seen.has(tag):
				continue
			seen[tag] = true
			tags.append(tag)

	tags.sort()
	return tags


static func resolve_source(snapshot: CatalogSnapshot, source_id: String) -> SourceRecord:
	if snapshot == null or source_id.is_empty():
		return null
	return snapshot.get_source(source_id)


static func build_shelf_by_tag(snapshot: CatalogSnapshot, raw_tag: String) -> ShelfProjection:
	var normalized: String = CatalogRepository.normalize_tag(raw_tag)
	var shelf_title: String = "#" + normalized if not normalized.is_empty() else "#"
	var items: Array[ShelfItem] = []

	if snapshot != null and not normalized.is_empty():
		for anchor: AnchorRecord in snapshot.anchors:
			if anchor == null or not anchor.has_tag(normalized):
				continue
			var source: SourceRecord = resolve_source(snapshot, anchor.source_id)
			if source == null:
				continue
			var item: ShelfItem = ShelfItem.new(
				anchor,
				source,
				source.id,
				anchor.locator,
				anchor.title,
				source.get_spine_color()
			)
			items.append(item)

	return ShelfProjection.new(
		"tag:" + normalized,
		shelf_title,
		"tag",
		normalized,
		items
	)


static func build_shelves_by_tags(
	snapshot: CatalogSnapshot,
	raw_tags: Array[String],
	max_shelves: int = DEFAULT_MAX_SHELVES
) -> Array[ShelfProjection]:
	var shelves: Array[ShelfProjection] = []
	if snapshot == null or max_shelves <= 0:
		return shelves

	var seen: Dictionary = {}
	for raw_tag: String in raw_tags:
		if shelves.size() >= max_shelves:
			break
		var normalized: String = CatalogRepository.normalize_tag(raw_tag)
		if normalized.is_empty() or seen.has(normalized):
			continue
		seen[normalized] = true
		shelves.append(build_shelf_by_tag(snapshot, normalized))

	return shelves


static func build_all_shelves(
	snapshot: CatalogSnapshot,
	mode: String = "by_source",
	max_shelves: int = DEFAULT_MAX_SHELVES
) -> Array[ShelfProjection]:
	var shelves: Array[ShelfProjection] = []
	if snapshot == null or max_shelves <= 0:
		return shelves

	if mode == "by_tag":
		var all_tags: Array[String] = list_all_tags(snapshot)
		return build_shelves_by_tags(snapshot, all_tags, max_shelves)

	for source: SourceRecord in snapshot.sources:
		if shelves.size() >= max_shelves:
			break
		if source == null:
			continue

		var items: Array[ShelfItem] = []
		for anchor: AnchorRecord in snapshot.anchors:
			if anchor == null or anchor.source_id != source.id:
				continue
			items.append(ShelfItem.new(
				anchor,
				source,
				source.id,
				anchor.locator,
				anchor.title,
				source.get_spine_color()
			))

		if items.is_empty():
			items.append(ShelfItem.new(
				null,
				source,
				source.id,
				"%s:0" % source.locator_kind,
				source.title,
				source.get_spine_color()
			))

		shelves.append(ShelfProjection.new(
			"source:" + source.id,
			source.title,
			"source",
			source.id,
			items
		))

	return shelves


static func compute_deterministic_slots(
	shelf_count: int,
	layout_seed: int = DEFAULT_LAYOUT_SEED,
	desk_clearance_radius: float = 4.5
) -> Array[Transform3D]:
	var slots: Array[Transform3D] = []
	if shelf_count <= 0:
		return slots

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = layout_seed

	var safe_clearance: float = maxf(desk_clearance_radius, 0.5)
	var remaining: int = shelf_count
	var ring_index: int = 0

	while remaining > 0:
		var ring_capacity: int = BASE_SLOTS_PER_RING + ring_index * 2
		var count_in_ring: int = mini(remaining, ring_capacity)
		var ring_radius: float = safe_clearance + RING_BASE_MARGIN + float(ring_index) * RING_DEPTH_STEP
		var angular_step: float = 0.0
		if count_in_ring > 1:
			angular_step = (RING_ARC_HALF_ANGLE_RAD * 2.0) / float(count_in_ring - 1)
		var max_angle_jitter: float = minf(angular_step * 0.12, deg_to_rad(2.5))

		for slot_idx: int in range(count_in_ring):
			var base_angle: float = 0.0
			if count_in_ring > 1:
				base_angle = -RING_ARC_HALF_ANGLE_RAD + angular_step * float(slot_idx)
			var angle: float = base_angle + rng.randf_range(-max_angle_jitter, max_angle_jitter)
			var radius: float = ring_radius + rng.randf_range(0.0, 0.35)
			var position: Vector3 = Vector3(sin(angle) * radius, 0.0, -cos(angle) * radius)

			var to_desk: Vector3 = Vector3.ZERO - position
			to_desk.y = 0.0
			var basis: Basis = Basis.IDENTITY
			if not to_desk.is_zero_approx():
				basis = Basis.looking_at(to_desk.normalized(), Vector3.UP)

			slots.append(Transform3D(basis, position))

		remaining -= count_in_ring
		ring_index += 1

	return slots