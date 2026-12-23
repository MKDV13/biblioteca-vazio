class_name ShelfQuery
extends RefCounted

const DEFAULT_LAYOUT_SEED: int = 42
const DEFAULT_MAX_SHELVES: int = 12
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


static func build_all_shelves(
	snapshot: CatalogSnapshot,
	mode: String = "by_source",
	max_shelves: int = DEFAULT_MAX_SHELVES
) -> Array[ShelfProjection]:
	var projections: Array[ShelfProjection] = []
	if snapshot == null or max_shelves <= 0:
		return projections

	if mode == "by_tag":
		var all_tags: Array[String] = list_all_tags(snapshot)
		for tag: String in all_tags:
			if projections.size() >= max_shelves:
				break
			var tag_proj: ShelfProjection = build_shelf_by_tag(snapshot, tag)
			if not tag_proj.is_empty():
				projections.append(tag_proj)
		return projections

	var anchors_by_source: Dictionary = {}
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		var src_id: String = anchor.source_id
		if not anchors_by_source.has(src_id):
			anchors_by_source[src_id] = []
		(anchors_by_source[src_id] as Array).append(anchor)

	var collection_buckets: Dictionary = {}
	var ordered_buckets: Array[Dictionary] = []

	for source: SourceRecord in snapshot.sources:
		if source == null:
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
				if bool(col_info.get("explicit_title", false)) and not bool(existing.get("explicit_title", false)):
					existing["title"] = col_title
					existing["explicit_title"] = true
			elif ordered_buckets.size() < max_shelves:
				var bucket: Dictionary = {
					"shelf_id": "collection:" + col_key,
					"title": col_title,
					"query_kind": "collection",
					"query_value": col_key,
					"items": source_items,
					"explicit_title": bool(col_info.get("explicit_title", false)),
				}
				collection_buckets[col_key] = bucket
				ordered_buckets.append(bucket)
		else:
			if ordered_buckets.size() >= max_shelves:
				continue
			var resolved_title: String = source.title.strip_edges()
			if resolved_title.is_empty():
				resolved_title = source.id
			ordered_buckets.append({
				"shelf_id": "source:" + source.id,
				"title": resolved_title,
				"query_kind": "source",
				"query_value": source.id,
				"items": source_items,
			})

	for bucket: Dictionary in ordered_buckets:
		if projections.size() >= max_shelves:
			break
		var typed_items: Array[ShelfItem] = bucket["items"] as Array[ShelfItem]
		projections.append(ShelfProjection.new(
			str(bucket["shelf_id"]),
			str(bucket["title"]),
			str(bucket["query_kind"]),
			str(bucket["query_value"]),
			typed_items
		))

	return projections


static func compute_deterministic_slots(
	count: int,
	seed_value: int = DEFAULT_LAYOUT_SEED,
	clearance_radius: float = 4.6
) -> Array[Transform3D]:
	var slots: Array[Transform3D] = []
	if count <= 0:
		return slots

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_value

	var min_radius: float = maxf(clearance_radius, 3.0)
	var inner_radius: float = maxf(min_radius + 0.65, 5.25)
	var outer_radius: float = inner_radius + 2.85
	var inner_cap: int = mini(count, 6)
	var outer_count: int = maxi(count - inner_cap, 0)

	var inner_step: float = deg_to_rad(28.0)
	var inner_span: float = minf(deg_to_rad(140.0), inner_step * float(maxi(inner_cap - 1, 0)))

	for idx: int in range(inner_cap):
		var t: float = 0.5 if inner_cap == 1 else float(idx) / float(inner_cap - 1)
		var angle: float = lerpf(-inner_span * 0.5, inner_span * 0.5, t)
		var radius: float = maxf(inner_radius + rng.randf_range(-0.10, 0.22), min_radius)
		var pos: Vector3 = Vector3(sin(angle) * radius, 0.0, -cos(angle) * radius)
		slots.append(Transform3D(Basis.IDENTITY, pos).looking_at(Vector3.ZERO, Vector3.UP))

	if outer_count > 0:
		var outer_step: float = deg_to_rad(24.0)
		var outer_span: float = minf(deg_to_rad(148.0), outer_step * float(maxi(outer_count - 1, 0)))
		for idx: int in range(outer_count):
			var t: float = 0.5 if outer_count == 1 else float(idx) / float(outer_count - 1)
			var angle: float = lerpf(-outer_span * 0.5, outer_span * 0.5, t)
			var radius: float = maxf(outer_radius + rng.randf_range(-0.12, 0.26), min_radius)
			var pos: Vector3 = Vector3(sin(angle) * radius, 0.0, -cos(angle) * radius)
			slots.append(Transform3D(Basis.IDENTITY, pos).looking_at(Vector3.ZERO, Vector3.UP))

	return slots


static func _build_source_map(snapshot: CatalogSnapshot) -> Dictionary:
	var map: Dictionary = {}
	for source: SourceRecord in snapshot.sources:
		if source != null:
			map[source.id] = source
	return map


static func _anchor_has_tag(anchor: AnchorRecord, normalized_tag: String) -> bool:
	for raw_tag: String in anchor.tags:
		if CatalogRepository.normalize_tag(raw_tag) == normalized_tag:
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