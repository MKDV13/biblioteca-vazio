class_name ShelfQuery
extends RefCounted

const DEFAULT_LAYOUT_SEED: int = 42
const DEFAULT_MAX_SHELVES: int = 12
const DEFAULT_SHELVES_PER_SECTOR: int = 24
const GENERIC_FORMAT_TAGS: Array[String] = [
	"pdf",
	"docx",
	"xlsx",
	"pptx",
	"csv",
	"txt",
	"md",
	"zip",
]


static func list_all_tags(snapshot: CatalogSnapshot) -> Array[String]:
	var tags: Array[String] = []
	if snapshot == null:
		return tags

	var seen: Dictionary = {}
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		for raw_tag: String in anchor.tags:
			var normalized: String = CatalogRepository.normalize_tag(raw_tag)
			if not normalized.is_empty() and not seen.has(normalized):
				seen[normalized] = true
				tags.append(normalized)

	tags.sort()
	return tags


static func list_tags_with_counts(snapshot: CatalogSnapshot) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	if snapshot == null:
		return result

	var counts: Dictionary = {}
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		var seen_in_anchor: Dictionary = {}
		for raw_tag: String in anchor.tags:
			var normalized: String = CatalogRepository.normalize_tag(raw_tag)
			if normalized.is_empty() or seen_in_anchor.has(normalized):
				continue
			seen_in_anchor[normalized] = true
			counts[normalized] = int(counts.get(normalized, 0)) + 1

	for tag_key: Variant in counts.keys():
		var clean_tag: String = str(tag_key)
		result.append({
			"tag": "#" + clean_tag,
			"count": int(counts[tag_key]),
		})

	result.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var ca: int = int(a.get("count", 0))
			var cb: int = int(b.get("count", 0))
			if ca != cb:
				return ca > cb
			return str(a.get("tag", "")) < str(b.get("tag", ""))
	)
	return result


static func build_shelf_by_tag(snapshot: CatalogSnapshot, raw_tag: String) -> ShelfProjection:
	var normalized: String = CatalogRepository.normalize_tag(raw_tag)
	var title: String = "#" + normalized if not normalized.is_empty() else "#"
	var empty_items: Array[ShelfItem] = []

	if snapshot == null or normalized.is_empty():
		return ShelfProjection.new("tag:" + normalized, title, "tag", normalized, empty_items)

	var source_map: Dictionary = _build_source_map(snapshot)
	var items: Array[ShelfItem] = []

	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		if not _anchor_has_tag(anchor, normalized):
			continue
		var source: SourceRecord = source_map.get(anchor.source_id, null) as SourceRecord
		items.append(_make_shelf_item(anchor, source))

	return ShelfProjection.new("tag:" + normalized, title, "tag", normalized, items)


static func build_shelf_by_postit_color(
	snapshot: CatalogSnapshot,
	color: String
) -> ShelfProjection:
	var norm_color: String = PostitQuery.normalize_color(color)
	var title: String = "Post-its: %s" % norm_color.capitalize()
	var items: Array[ShelfItem] = []
	if snapshot == null:
		return ShelfProjection.new("postit_color:" + norm_color, title, "postit_color", norm_color, items)

	var source_map: Dictionary = _build_source_map(snapshot)
	for anchor: AnchorRecord in snapshot.anchors:
		if not PostitQuery.is_postit(anchor):
			continue
		if PostitQuery.extract_color(anchor) != norm_color:
			continue
		var source: SourceRecord = source_map.get(anchor.source_id, null) as SourceRecord
		items.append(_make_shelf_item(anchor, source))

	return ShelfProjection.new("postit_color:" + norm_color, title, "postit_color", norm_color, items)


static func build_annotated_shelves(
	snapshot: CatalogSnapshot,
	max_shelves: int = DEFAULT_SHELVES_PER_SECTOR
) -> Array[ShelfProjection]:
	if snapshot == null or max_shelves <= 0:
		return []

	var annotated_source_ids: Dictionary = {}
	for anchor: AnchorRecord in snapshot.anchors:
		if PostitQuery.is_postit(anchor):
			var src_id: String = anchor.source_id.strip_edges()
			if not src_id.is_empty():
				annotated_source_ids[src_id] = true

	if annotated_source_ids.is_empty():
		return []

	var all_annotated: Array[ShelfProjection] = _build_all_shelf_buckets(
		snapshot,
		"by_source",
		annotated_source_ids
	)
	if all_annotated.size() <= max_shelves:
		return all_annotated
	return all_annotated.slice(0, max_shelves)


static func count_total_shelves(
	snapshot: CatalogSnapshot,
	mode: String = "by_source"
) -> int:
	if snapshot == null:
		return 0
	return _build_all_shelf_buckets(snapshot, mode).size()


static func build_all_shelves(
	snapshot: CatalogSnapshot,
	mode: String = "by_source",
	max_shelves: int = DEFAULT_MAX_SHELVES,
	sector_index: int = 0,
	shelves_per_sector: int = DEFAULT_SHELVES_PER_SECTOR
) -> Array[ShelfProjection]:
	var projections: Array[ShelfProjection] = []
	if snapshot == null or max_shelves <= 0 or shelves_per_sector <= 0:
		return projections

	var all_buckets: Array[ShelfProjection] = _build_all_shelf_buckets(snapshot, mode)
	if all_buckets.is_empty():
		return projections

	var safe_sector: int = maxi(sector_index, 0)
	var safe_per_sector: int = maxi(shelves_per_sector, 1)
	var start_idx: int = safe_sector * safe_per_sector
	if start_idx >= all_buckets.size():
		return projections

	var page_limit: int = mini(max_shelves, safe_per_sector)
	var end_idx: int = mini(start_idx + page_limit, all_buckets.size())
	for idx: int in range(start_idx, end_idx):
		projections.append(all_buckets[idx])
	return projections


static func _build_all_shelf_buckets(
	snapshot: CatalogSnapshot,
	mode: String = "by_source",
	allowed_source_ids: Dictionary = {}
) -> Array[ShelfProjection]:
	var projections: Array[ShelfProjection] = []
	if snapshot == null:
		return projections

	if mode == "by_tag":
		var all_tags: Array[String] = list_all_tags(snapshot)
		for tag: String in all_tags:
			var tag_proj: ShelfProjection = build_shelf_by_tag(snapshot, tag)
			if not tag_proj.is_empty():
				projections.append(tag_proj)
		return projections

	var anchors_by_source: Dictionary = {}
	var postit_counts_by_source: Dictionary = {}
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		var src_id: String = anchor.source_id
		if PostitQuery.is_postit(anchor):
			postit_counts_by_source[src_id] = int(postit_counts_by_source.get(src_id, 0)) + 1
			continue
		if not anchors_by_source.has(src_id):
			anchors_by_source[src_id] = []
		(anchors_by_source[src_id] as Array).append(anchor)

	var filter_sources: bool = not allowed_source_ids.is_empty()
	var collection_buckets: Dictionary = {}
	var ordered_buckets: Array[Dictionary] = []

	for source: SourceRecord in snapshot.sources:
		if source == null:
			continue
		if filter_sources and not allowed_source_ids.has(source.id):
			continue
		var raw_anchor_list_var: Variant = anchors_by_source.get(source.id, [])
		if not (raw_anchor_list_var is Array) or (raw_anchor_list_var as Array).is_empty():
			continue

		var source_anchors: Array[AnchorRecord] = []
		var source_items: Array[ShelfItem] = []
		for anc_var: Variant in (raw_anchor_list_var as Array):
			if anc_var is AnchorRecord:
				var anc: AnchorRecord = anc_var as AnchorRecord
				source_anchors.append(anc)
				source_items.append(_make_shelf_item(anc, source))

		if source_items.is_empty():
			continue

		var src_postit_count: int = int(postit_counts_by_source.get(source.id, 0))
		var col_info: Dictionary = _resolve_source_collection(source, source_anchors)
		if not col_info.is_empty():
			var col_key: String = str(col_info.get("key", "")).strip_edges()
			var col_title: String = str(col_info.get("title", "")).strip_edges()
			if col_title.is_empty():
				col_title = col_key

			if collection_buckets.has(col_key):
				var existing: Dictionary = collection_buckets[col_key] as Dictionary
				var existing_items: Array[ShelfItem] = existing["items"] as Array[ShelfItem]
				for item: ShelfItem in source_items:
					existing_items.append(item)
				var existing_pc: Dictionary = existing["postit_counts"] as Dictionary
				if src_postit_count > 0:
					existing_pc[source.id] = src_postit_count
				if bool(col_info.get("explicit_title", false)) and not bool(existing.get("explicit_title", false)):
					existing["title"] = col_title
					existing["explicit_title"] = true
			else:
				var pc_map: Dictionary = {}
				if src_postit_count > 0:
					pc_map[source.id] = src_postit_count
				var bucket: Dictionary = {
					"shelf_id": "collection:" + col_key,
					"title": col_title,
					"query_kind": "collection",
					"query_value": col_key,
					"items": source_items,
					"postit_counts": pc_map,
					"explicit_title": bool(col_info.get("explicit_title", false)),
				}
				collection_buckets[col_key] = bucket
				ordered_buckets.append(bucket)
		else:
			var resolved_title: String = source.title.strip_edges()
			if resolved_title.is_empty():
				resolved_title = source.id
			var pc_map_single: Dictionary = {}
			if src_postit_count > 0:
				pc_map_single[source.id] = src_postit_count
			ordered_buckets.append({
				"shelf_id": "source:" + source.id,
				"title": resolved_title,
				"query_kind": "source",
				"query_value": source.id,
				"items": source_items,
				"postit_counts": pc_map_single,
			})

	for bucket: Dictionary in ordered_buckets:
		var typed_items: Array[ShelfItem] = bucket["items"] as Array[ShelfItem]
		var proj: ShelfProjection = ShelfProjection.new(
			str(bucket["shelf_id"]),
			str(bucket["title"]),
			str(bucket["query_kind"]),
			str(bucket["query_value"]),
			typed_items
		)
		var pc_dict: Dictionary = bucket.get("postit_counts", {}) as Dictionary
		if not pc_dict.is_empty():
			proj.set_meta("postit_counts_by_source", pc_dict)
		projections.append(proj)

	return projections


static func compute_deterministic_slot_descriptors(
	count: int,
	seed_value: int = DEFAULT_LAYOUT_SEED,
	clearance_radius: float = 4.6
) -> Array[Dictionary]:
	var descriptors: Array[Dictionary] = []
	if count <= 0:
		return descriptors

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value

	var min_radius: float = maxf(clearance_radius, 3.0)
	var base_radius: float = maxf(min_radius + 0.65, 5.25)

	var remaining: int = count
	var ring_index: int = 0
	var slot_index: int = 0
	var ring_radius: float = base_radius

	while remaining > 0:
		var ring_cap: int = 6
		var max_step_deg: float = 28.0
		var max_span_deg: float = 140.0
		var radial_jitter_min: float = -0.10
		var radial_jitter_max: float = 0.22

		if ring_index == 1:
			ring_cap = 10
			max_step_deg = 24.0
			max_span_deg = 216.0
			radial_jitter_min = -0.12
			radial_jitter_max = 0.26
		elif ring_index == 2:
			ring_cap = 16
			max_step_deg = 18.0
			max_span_deg = 270.0
			radial_jitter_min = -0.14
			radial_jitter_max = 0.28
		elif ring_index >= 3:
			var safe_chord: float = 2.75
			var arc_span_rad: float = deg_to_rad(280.0)
			ring_cap = maxi(16, int(floor((arc_span_rad * ring_radius) / safe_chord)) + 1)
			max_step_deg = 280.0 / float(maxi(ring_cap - 1, 1))
			max_span_deg = 280.0
			radial_jitter_min = -0.14
			radial_jitter_max = 0.28

		var ring_count: int = mini(remaining, ring_cap)
		var step_rad: float = deg_to_rad(max_step_deg)
		var span_rad: float = minf(deg_to_rad(max_span_deg), step_rad * float(maxi(ring_count - 1, 0)))

		for local_idx: int in range(ring_count):
			var t: float = 0.5 if ring_count == 1 else float(local_idx) / float(ring_count - 1)
			var angle: float = lerpf(-span_rad * 0.5, span_rad * 0.5, t)
			var radius: float = maxf(ring_radius + rng.randf_range(radial_jitter_min, radial_jitter_max), min_radius)
			var elevation_y: float = 0.0
			var pos: Vector3 = Vector3(sin(angle) * radius, elevation_y, -cos(angle) * radius)
			var xform: Transform3D = Transform3D(Basis.IDENTITY, pos).looking_at(Vector3(0.0, elevation_y, 0.0), Vector3.UP)
			descriptors.append({
				"slot_index": slot_index,
				"transform": xform,
				"ring_index": ring_index,
				"elevation_y": elevation_y,
				"scale_tier": 0,
				"radius": radius,
				"angle_rad": angle,
			})
			slot_index += 1

		remaining -= ring_count
		ring_index += 1
		if ring_index == 1:
			ring_radius += 2.85
		elif ring_index == 2:
			ring_radius += 3.05
		else:
			ring_radius += 3.15

	return descriptors


static func compute_deterministic_slots(
	count: int,
	seed_value: int = DEFAULT_LAYOUT_SEED,
	clearance_radius: float = 4.6
) -> Array[Transform3D]:
	var slots: Array[Transform3D] = []
	var descriptors: Array[Dictionary] = compute_deterministic_slot_descriptors(
		count,
		seed_value,
		clearance_radius
	)
	for desc: Dictionary in descriptors:
		slots.append(desc["transform"] as Transform3D)
	return slots


static func _build_source_map(snapshot: CatalogSnapshot) -> Dictionary:
	var map: Dictionary = {}
	for source: SourceRecord in snapshot.sources:
		if source != null:
			map[source.id] = source
	return map


static func _anchor_has_tag(anchor: AnchorRecord, normalized_tag: String) -> bool:
	if normalized_tag.is_empty():
		return false
	var prefix: String = normalized_tag + "/"
	for raw_tag: String in anchor.tags:
		var norm: String = CatalogRepository.normalize_tag(raw_tag)
		if norm == normalized_tag or norm.begins_with(prefix):
			return true
	return false


static func _make_shelf_item(anchor: AnchorRecord, source: SourceRecord) -> ShelfItem:
	var title: String = anchor.title.strip_edges()
	if title.is_empty():
		title = anchor.locator
	var spine_color: Color = source.get_spine_color() if source != null else SourceRecord.DEFAULT_SPINE_COLOR
	return ShelfItem.new(
		anchor,
		source,
		anchor.source_id,
		anchor.locator,
		title,
		spine_color
	)


static func _resolve_source_collection(
	source: SourceRecord,
	source_anchors: Array[AnchorRecord]
) -> Dictionary:
	# 1. Metadado explícito gravado pela importação recursiva (Hotfix 10B.1+)
	for anchor: AnchorRecord in source_anchors:
		if anchor == null or anchor.meta.is_empty():
			continue
		var raw_col: String = str(anchor.meta.get("shelf_collection", "")).strip_edges()
		if raw_col.is_empty():
			continue
		var col_key: String = CatalogRepository.normalize_tag(raw_col)
		if col_key.is_empty():
			col_key = AdapterUtils.slugify_id(raw_col, 48)
		var col_title: String = str(anchor.meta.get("shelf_collection_title", "")).strip_edges()
		if col_title.is_empty():
			col_title = raw_col
		return {
			"key": col_key,
			"title": col_title,
			"explicit_title": true,
		}

	# 2. Fallback determinístico para catálogos já salvos no Lote 10A (sem shelf_collection explícito)
	var first_row_anchor: AnchorRecord = null
	var row_name: String = ""
	for anchor: AnchorRecord in source_anchors:
		if anchor == null or anchor.meta.is_empty():
			continue
		var raw_row: String = str(anchor.meta.get("shelf_row", "")).strip_edges()
		if not raw_row.is_empty():
			first_row_anchor = anchor
			row_name = raw_row
			break

	if first_row_anchor == null:
		return {}

	var norm_path: String = AdapterUtils.normalize_slashes(source.path)
	var parent_dir: String = _extract_parent_folder_from_row_path(norm_path, row_name, source.type)
	if not parent_dir.is_empty():
		var folder_title: String = parent_dir.get_file().strip_edges()
		if not folder_title.is_empty() and not folder_title.ends_with(":"):
			var path_key: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(folder_title, 48))
			if not path_key.is_empty():
				return {
					"key": path_key,
					"title": folder_title,
					"explicit_title": true,
				}

	var row_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(row_name, 32))
	for raw_tag: String in first_row_anchor.tags:
		var candidate_tag: String = CatalogRepository.normalize_tag(raw_tag)
		if candidate_tag.is_empty() or candidate_tag == row_tag or GENERIC_FORMAT_TAGS.has(candidate_tag):
			continue
		return {
			"key": candidate_tag,
			"title": _humanize_collection_slug(candidate_tag),
			"explicit_title": false,
		}

	return {}


static func _extract_parent_folder_from_row_path(
	norm_path: String,
	row_name: String,
	source_type: String
) -> String:
	if norm_path.is_empty() or row_name.is_empty():
		return ""

	if row_name == FolderMediaAdapter.GENERAL_SHELF_ROW_NAME:
		var candidate_dir: String = norm_path if source_type == "image_folder" else norm_path.get_base_dir()
		var base_name: String = candidate_dir.get_file().strip_edges()
		if not base_name.is_empty() and not base_name.ends_with(":"):
			return candidate_dir
		return ""

	var segments: PackedStringArray = norm_path.split("/", true)
	var lowered_row: String = row_name.to_lower()
	for idx: int in range(segments.size() - 1, 0, -1):
		var seg: String = segments[idx]
		if seg == row_name or seg.to_lower() == lowered_row:
			var parent_seg: String = segments[idx - 1].strip_edges()
			if parent_seg.is_empty() or parent_seg.ends_with(":"):
				return ""
			var prefix: PackedStringArray = segments.slice(0, idx)
			return "/".join(prefix)

	return ""


static func _humanize_collection_slug(slug: String) -> String:
	var words: PackedStringArray = slug.replace("-", "_").split("_", false)
	if words.is_empty():
		return slug
	var formatted: PackedStringArray = PackedStringArray()
	for word: String in words:
		if word.length() <= 1:
			formatted.append(word.to_upper())
		else:
			formatted.append(word.substr(0, 1).to_upper() + word.substr(1))
	return " ".join(formatted)