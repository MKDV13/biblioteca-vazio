class_name ShelfBookGroup
extends RefCounted

const BOOK_SHELF_ID_SEPARATOR: String = "::"
const MIN_THICKNESS_FACTOR: float = 0.62
const MAX_THICKNESS_FACTOR: float = 1.85

const CHARS_PER_EQUIVALENT_PAGE: int = 2000
const MAX_ESTIMATED_PAGES_PER_ITEM: int = 120

const TEXT_VOLUME_EXTENSIONS: Array[String] = ["txt", "md", "docx"]
const TEXT_VOLUME_SOURCE_TYPES: Array[String] = ["text_doc", "docx_doc", "obsidian_vault"]
const EXCLUDED_VOLUME_EXTENSIONS: Array[String] = ["pdf", "png", "jpg", "jpeg", "webp"]
const EXCLUDED_VOLUME_SOURCE_TYPES: Array[String] = ["pdf_doc", "image_file", "notebook_scan"]

const MIN_SHELF_ROWS: int = 3
const MAX_SHELF_ROWS: int = 6
const DEFAULT_SHELF_HEIGHT: float = 2.4
const DEFAULT_FRAME_THICKNESS: float = 0.06
const DYNAMIC_BAND_HEIGHT: float = 0.56
const FALLBACK_ROW_NAME: String = "Geral"
const MISSING_ROW_INDEX: int = 999998
const FALLBACK_ROW_INDEX: int = 999999
const ROW_LABEL_MAX_CHARS: int = 24
const HEADER_TITLE_MAX_CHARS: int = 24
const HEADER_BASE_CLEARANCE_Y: float = 0.10
const HEADER_PER_EXTRA_ROW_Y: float = 0.025

var book_id: String = ""
var source_id: String = ""
var source: SourceRecord = null
var title: String = ""
var spine_color: Color = SourceRecord.DEFAULT_SPINE_COLOR
var items: Array[ShelfItem] = []
var item_count: int = 0
var effective_page_count: int = 0
var page_count: int = 0
var thickness_factor: float = MIN_THICKNESS_FACTOR
var postit_count: int = 0
var shelf_row: String = ""
var shelf_row_index: int = -1


func _init(
	p_book_id: String = "",
	p_source_id: String = "",
	p_source: SourceRecord = null,
	p_title: String = "",
	p_spine_color: Color = SourceRecord.DEFAULT_SPINE_COLOR,
	p_items: Array[ShelfItem] = [],
	p_shelf_row: String = "",
	p_shelf_row_index: int = -1,
	p_postit_count: int = 0
) -> void:
	book_id = p_book_id
	source_id = p_source_id
	source = p_source
	title = p_title
	spine_color = p_spine_color
	items = p_items.duplicate()
	item_count = items.size()
	effective_page_count = compute_effective_page_count(items)
	page_count = effective_page_count
	thickness_factor = compute_thickness_factor(effective_page_count)
	postit_count = maxi(p_postit_count, 0)
	shelf_row = p_shelf_row.strip_edges()
	shelf_row_index = p_shelf_row_index


func has_shelf_row() -> bool:
	return not shelf_row.is_empty()


func get_thickness_factor() -> float:
	return thickness_factor


static func estimate_pages_from_text_chars(char_count: int) -> int:
	if char_count <= 0:
		return 1
	var raw_pages: int = int(ceil(float(char_count) / float(CHARS_PER_EQUIVALENT_PAGE)))
	return clampi(raw_pages, 1, MAX_ESTIMATED_PAGES_PER_ITEM)


static func compute_item_equivalent_pages(item: ShelfItem) -> int:
	if item == null:
		return 0
	if not _is_text_volume_eligible(item):
		return 1
	if item.anchor == null:
		return 1

	var meta: Dictionary = item.anchor.meta
	if not meta.is_empty():
		if meta.has("text_chars"):
			var raw_tc: Variant = meta["text_chars"]
			if raw_tc is int or raw_tc is float:
				return estimate_pages_from_text_chars(int(raw_tc))
		if meta.has("char_count"):
			var raw_cc: Variant = meta["char_count"]
			if raw_cc is int or raw_cc is float:
				return estimate_pages_from_text_chars(int(raw_cc))
		if meta.has("estimated_pages"):
			var raw_est: Variant = meta["estimated_pages"]
			if raw_est is int or raw_est is float:
				return clampi(int(raw_est), 1, MAX_ESTIMATED_PAGES_PER_ITEM)

	# Fallback retrocompatível para catálogos antigos sem text_chars
	var stored_text_len: int = item.anchor.note.strip_edges().length()
	if stored_text_len > 0:
		return estimate_pages_from_text_chars(stored_text_len)
	return 1


static func compute_effective_page_count(p_items: Array[ShelfItem]) -> int:
	if p_items.is_empty():
		return 0

	var total_normal: int = 0
	var has_normal: bool = false
	var normal_locators: Dictionary = {}
	var postit_items: Array[ShelfItem] = []

	for item: ShelfItem in p_items:
		if item == null:
			continue
		if PostitQuery.is_postit_item(item):
			postit_items.append(item)
			continue
		has_normal = true
		var norm_loc: String = item.locator.strip_edges()
		if not norm_loc.is_empty():
			normal_locators[norm_loc] = true
		total_normal += compute_item_equivalent_pages(item)

	var seen_postit_locators: Dictionary = {}
	var uncovered_postit_count: int = 0
	for p_item: ShelfItem in postit_items:
		var p_loc: String = p_item.locator.strip_edges()
		if not p_loc.is_empty() and (normal_locators.has(p_loc) or seen_postit_locators.has(p_loc)):
			continue
		if not p_loc.is_empty():
			seen_postit_locators[p_loc] = true
		uncovered_postit_count += 1

	if has_normal:
		return maxi(total_normal, 1) + uncovered_postit_count
	return uncovered_postit_count


static func group_projection_items(projection: ShelfProjection) -> Array[ShelfBookGroup]:
	var groups: Array[ShelfBookGroup] = []
	if projection == null or projection.items.is_empty():
		return groups

	var meta_postit_counts: Dictionary = {}
	if projection.has_meta("postit_counts_by_source"):
		var raw_pc_var: Variant = projection.get_meta("postit_counts_by_source")
		if raw_pc_var is Dictionary:
			meta_postit_counts = raw_pc_var as Dictionary

	var grouped_items: Dictionary = {}
	var ordered_keys: Array[String] = []

	for idx: int in range(projection.items.size()):
		var item: ShelfItem = projection.items[idx]
		if item == null:
			continue
		var key: String = item.source_id.strip_edges()
		if key.is_empty():
			key = "__ungrouped_%d" % idx
		if not grouped_items.has(key):
			grouped_items[key] = []
			ordered_keys.append(key)
		(grouped_items[key] as Array).append(item)

	for key: String in ordered_keys:
		var raw_list: Array = grouped_items[key] as Array
		var normal_items: Array[ShelfItem] = []
		var postit_items: Array[ShelfItem] = []
		for entry: Variant in raw_list:
			if not (entry is ShelfItem):
				continue
			var typed_item: ShelfItem = entry as ShelfItem
			if PostitQuery.is_postit_item(typed_item):
				postit_items.append(typed_item)
			else:
				normal_items.append(typed_item)

		# Caso misto (BUG-10): preserva todas as páginas normais e acrescenta locators
		# de post-its ainda ausentes (sem duplicar páginas já presentes).
		var effective_items: Array[ShelfItem] = []
		var seen_locators: Dictionary = {}
		for normal_item: ShelfItem in normal_items:
			effective_items.append(normal_item)
			var norm_loc: String = normal_item.locator.strip_edges()
			if not norm_loc.is_empty():
				seen_locators[norm_loc] = true
		for postit_item: ShelfItem in postit_items:
			var loc_key: String = postit_item.locator.strip_edges()
			if not loc_key.is_empty() and seen_locators.has(loc_key):
				continue
			if not loc_key.is_empty():
				seen_locators[loc_key] = true
			effective_items.append(postit_item)

		if effective_items.is_empty():
			continue

		var first: ShelfItem = effective_items[0]
		var src: SourceRecord = first.source
		var resolved_title: String = ""
		if src != null and not src.title.strip_edges().is_empty():
			resolved_title = src.title.strip_edges()
		elif not first.display_title.strip_edges().is_empty():
			resolved_title = first.display_title.strip_edges()
		else:
			resolved_title = first.source_id

		var row_info: Dictionary = _extract_shelf_row_info(effective_items)
		var color: Color = src.get_spine_color() if src != null else first.spine_color
		var resolved_postit_count: int = maxi(postit_items.size(), int(meta_postit_counts.get(key, 0)))
		var group: ShelfBookGroup = ShelfBookGroup.new(
			"book:" + key,
			first.source_id,
			src,
			resolved_title,
			color,
			effective_items,
			str(row_info.get("shelf_row", "")),
			int(row_info.get("shelf_row_index", -1)),
			resolved_postit_count
		)
		groups.append(group)

	return groups


static func build_shelf_rows(
	groups: Array[ShelfBookGroup],
	max_rows: int = MAX_SHELF_ROWS
) -> Dictionary:
	var safe_max_rows: int = maxi(max_rows, 1)
	var has_any_row: bool = false
	for group: ShelfBookGroup in groups:
		if group != null and group.has_shelf_row():
			has_any_row = true
			break

	if not has_any_row:
		return {
			"has_labeled_rows": false,
			"level_count": MIN_SHELF_ROWS,
			"rows": [],
			"overflow_merged": false,
		}

	var buckets_by_name: Dictionary = {}
	var ordered_buckets: Array[Dictionary] = []

	for group: ShelfBookGroup in groups:
		if group == null:
			continue
		var row_name: String = group.shelf_row
		var sort_index: int = group.shelf_row_index
		if row_name.is_empty():
			row_name = FALLBACK_ROW_NAME
			sort_index = FALLBACK_ROW_INDEX
		elif sort_index < 0:
			sort_index = MISSING_ROW_INDEX

		if not buckets_by_name.has(row_name):
			var bucket_books: Array[ShelfBookGroup] = [group]
			var bucket: Dictionary = {
				"row_name": row_name,
				"row_index": sort_index,
				"books": bucket_books,
				"is_overflow": false,
				"overflow_row_count": 0,
			}
			buckets_by_name[row_name] = bucket
			ordered_buckets.append(bucket)
		else:
			var existing: Dictionary = buckets_by_name[row_name] as Dictionary
			(existing["books"] as Array[ShelfBookGroup]).append(group)
			if sort_index < int(existing["row_index"]):
				existing["row_index"] = sort_index

	ordered_buckets.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return _compare_row_buckets(a, b)
	)

	var overflow_merged: bool = false
	var final_rows: Array[Dictionary] = []

	if ordered_buckets.size() <= safe_max_rows:
		final_rows = ordered_buckets
	else:
		overflow_merged = true
		var keep_individual: int = maxi(safe_max_rows - 1, 0)
		for idx: int in range(keep_individual):
			final_rows.append(ordered_buckets[idx])

		var merged_books: Array[ShelfBookGroup] = []
		var merged_count: int = ordered_buckets.size() - keep_individual
		for idx: int in range(keep_individual, ordered_buckets.size()):
			var raw_books_var: Variant = ordered_buckets[idx].get("books", [])
			if raw_books_var is Array:
				for b_var: Variant in (raw_books_var as Array):
					if b_var is ShelfBookGroup:
						merged_books.append(b_var as ShelfBookGroup)

		final_rows.append({
			"row_name": "Outros (%d)" % merged_count,
			"row_index": FALLBACK_ROW_INDEX,
			"books": merged_books,
			"is_overflow": true,
			"overflow_row_count": merged_count,
		})

	var level_count: int = clampi(final_rows.size(), MIN_SHELF_ROWS, maxi(safe_max_rows, MIN_SHELF_ROWS))
	return {
		"has_labeled_rows": true,
		"level_count": level_count,
		"rows": final_rows,
		"overflow_merged": overflow_merged,
	}


static func compute_shelf_height(
	level_count: int,
	base_height: float = DEFAULT_SHELF_HEIGHT,
	frame_thickness: float = DEFAULT_FRAME_THICKNESS,
	band_height: float = DYNAMIC_BAND_HEIGHT
) -> float:
	var safe_levels: int = clampi(level_count, MIN_SHELF_ROWS, MAX_SHELF_ROWS)
	if safe_levels <= MIN_SHELF_ROWS:
		return base_height
	return maxf(base_height, frame_thickness * 2.0 + float(safe_levels) * band_height)


static func compute_header_label_y(shelf_height: float, level_count: int) -> float:
	var safe_levels: int = clampi(level_count, MIN_SHELF_ROWS, MAX_SHELF_ROWS)
	var extra_rows: int = maxi(safe_levels - MIN_SHELF_ROWS, 0)
	return shelf_height + HEADER_BASE_CLEARANCE_Y + float(extra_rows) * HEADER_PER_EXTRA_ROW_Y


static func truncate_row_label(raw_label: String, max_chars: int = ROW_LABEL_MAX_CHARS) -> String:
	return _truncate_label_utf8(raw_label, max_chars)


static func truncate_header_title(raw_title: String, max_chars: int = HEADER_TITLE_MAX_CHARS) -> String:
	return _truncate_label_utf8(raw_title, max_chars)


static func compute_row_book_x_positions(
	book_widths: Array[float],
	inner_width: float,
	gap: float
) -> Array[float]:
	# Frente da estante aponta para -Z: para o observador olhando de frente, +X é esquerda e -X é direita.
	var positions: Array[float] = []
	if book_widths.is_empty() or inner_width <= 0.0:
		return positions

	var left_edge_x: float = inner_width * 0.5
	var right_edge_x: float = -inner_width * 0.5
	var cursor_x: float = left_edge_x
	var safe_gap: float = maxf(gap, 0.0)

	for idx: int in range(book_widths.size()):
		var w: float = maxf(book_widths[idx], 0.001)
		if idx > 0 and cursor_x - w < right_edge_x - 0.002:
			break
		var center_x: float = cursor_x - w * 0.5
		positions.append(center_x)
		cursor_x -= w + safe_gap

	return positions


static func compute_thickness_factor(p_page_count: int) -> float:
	var safe_pages: int = maxi(p_page_count, 1)
	var raw_factor: float = MIN_THICKNESS_FACTOR + log(float(safe_pages)) * 0.26
	return clampf(raw_factor, MIN_THICKNESS_FACTOR, MAX_THICKNESS_FACTOR)


static func parse_book_shelf_id(shelf_id: String) -> Dictionary:
	var sep_idx: int = shelf_id.find(BOOK_SHELF_ID_SEPARATOR)
	if sep_idx == -1:
		return {
			"parent_shelf_id": shelf_id,
			"source_id": "",
		}
	return {
		"parent_shelf_id": shelf_id.substr(0, sep_idx),
		"source_id": shelf_id.substr(sep_idx + BOOK_SHELF_ID_SEPARATOR.length()),
	}


static func find_group_for_source(
	projection: ShelfProjection,
	target_source_id: String
) -> ShelfBookGroup:
	if projection == null or target_source_id.strip_edges().is_empty():
		return null
	var groups: Array[ShelfBookGroup] = group_projection_items(projection)
	for group: ShelfBookGroup in groups:
		if group.source_id == target_source_id:
			return group
	return null


func to_projection(parent_projection: ShelfProjection = null) -> ShelfProjection:
	if parent_projection != null:
		if parent_projection.query_kind == "source" and parent_projection.query_value == source_id:
			return ShelfProjection.new(
				parent_projection.shelf_id,
				title,
				"source",
				source_id,
				items
			)
		var composite_id: String = "%s%s%s" % [
			parent_projection.shelf_id,
			BOOK_SHELF_ID_SEPARATOR,
			source_id,
		]
		return ShelfProjection.new(
			composite_id,
			title,
			parent_projection.query_kind,
			parent_projection.query_value,
			items
		)

	return ShelfProjection.new(
		"source:" + source_id,
		title,
		"source",
		source_id,
		items
	)


func build_cover_preview_item() -> ShelfItem:
	var aggregated_tags: Array[String] = []
	var seen_tags: Dictionary = {}
	var first_note: String = ""
	var first_date: String = ""
	var first_meta: Dictionary = {}

	for item: ShelfItem in items:
		if item == null or item.anchor == null:
			continue
		var anc: AnchorRecord = item.anchor
		for tag: String in anc.tags:
			var clean_tag: String = tag.strip_edges()
			if not clean_tag.is_empty() and not seen_tags.has(clean_tag):
				seen_tags[clean_tag] = true
				aggregated_tags.append(clean_tag)
		if first_note.is_empty() and not anc.note.strip_edges().is_empty():
			first_note = anc.note
		if first_date.is_empty() and not anc.date.strip_edges().is_empty():
			first_date = anc.date
		if first_meta.is_empty() and not anc.meta.is_empty():
			first_meta = anc.meta.duplicate(true)

	first_meta.erase("shelf_collection")
	first_meta.erase("shelf_collection_title")
	first_meta.erase("text_chars")
	first_meta.erase("estimated_pages")
	first_meta.erase("vault_root")
	first_meta.erase("vault_rel_path")
	first_meta.erase("links")
	first_meta.erase("embeds")
	first_meta.erase("file_mtime")
	first_meta.erase("file_size")
	first_meta.erase("obsidian_attachment")
	first_meta.erase("obsidian_partition")
	first_meta.erase("obsidian_vault")

	if not shelf_row.is_empty():
		first_meta["shelf_row"] = shelf_row
		if shelf_row_index >= 0:
			first_meta["shelf_row_index"] = shelf_row_index

	var locator_label: String = _build_count_locator_label()
	var preview_anchor: AnchorRecord = AnchorRecord.new(
		book_id,
		source_id,
		locator_label,
		title,
		first_date,
		first_note,
		aggregated_tags,
		first_meta
	)
	return ShelfItem.new(
		preview_anchor,
		source,
		source_id,
		locator_label,
		title,
		spine_color
	)


func _build_count_locator_label() -> String:
	if item_count <= 1:
		if not items.is_empty() and items[0] != null:
			return items[0].locator
		return ""

	var kind: String = source.locator_kind.strip_edges().to_lower() if source != null else ""
	if kind == "page":
		return "%d páginas" % item_count
	if kind == "slide":
		return "%d slides" % item_count
	if kind == "sheet":
		return "%d abas" % item_count
	if kind == "section":
		return "%d seções" % item_count
	return "%d itens" % item_count


static func _is_text_volume_eligible(item: ShelfItem) -> bool:
	if item == null or PostitQuery.is_postit_item(item):
		return false

	var ext: String = _extract_item_extension(item)
	if EXCLUDED_VOLUME_EXTENSIONS.has(ext):
		return false
	if TEXT_VOLUME_EXTENSIONS.has(ext):
		return true

	if item.source != null:
		var src_type: String = item.source.type.strip_edges().to_lower()
		if EXCLUDED_VOLUME_SOURCE_TYPES.has(src_type):
			return false
		if TEXT_VOLUME_SOURCE_TYPES.has(src_type):
			return true

	return false


static func _extract_item_extension(item: ShelfItem) -> String:
	if item == null:
		return ""
	var clean_loc: String = item.locator.strip_edges()
	if clean_loc.begins_with("file:"):
		var rel_part: String = clean_loc.substr(5).strip_edges()
		var hash_idx: int = rel_part.rfind("#")
		if hash_idx != -1:
			rel_part = rel_part.substr(0, hash_idx).strip_edges()
		var loc_ext: String = rel_part.get_extension().to_lower()
		if not loc_ext.is_empty():
			return loc_ext
	if item.source != null:
		return item.source.path.strip_edges().get_extension().to_lower()
	return ""


static func _truncate_label_utf8(raw_text: String, max_chars: int) -> String:
	var clean: String = raw_text.strip_edges()
	if max_chars <= 0 or clean.length() <= max_chars:
		return clean
	if max_chars <= 3:
		return clean.substr(0, max_chars)
	return clean.substr(0, max_chars - 3).strip_edges() + "..."


static func _extract_shelf_row_info(typed_items: Array[ShelfItem]) -> Dictionary:
	var resolved_row: String = ""
	var resolved_index: int = -1
	for item: ShelfItem in typed_items:
		if item == null or item.anchor == null or item.anchor.meta.is_empty():
			continue
		var meta: Dictionary = item.anchor.meta
		var raw_row: String = str(meta.get("shelf_row", "")).strip_edges()
		if raw_row.is_empty():
			continue
		resolved_row = raw_row
		if meta.has("shelf_row_index"):
			var idx_val: Variant = meta["shelf_row_index"]
			if idx_val is int or idx_val is float:
				resolved_index = int(idx_val)
		break
	return {
		"shelf_row": resolved_row,
		"shelf_row_index": resolved_index,
	}


static func _compare_row_buckets(a: Dictionary, b: Dictionary) -> bool:
	var idx_a: int = int(a.get("row_index", MISSING_ROW_INDEX))
	var idx_b: int = int(b.get("row_index", MISSING_ROW_INDEX))
	if idx_a != idx_b:
		return idx_a < idx_b
	var name_a: String = str(a.get("row_name", ""))
	var name_b: String = str(b.get("row_name", ""))
	var cmp: int = name_a.naturalnocasecmp_to(name_b)
	if cmp != 0:
		return cmp < 0
	return name_a < name_b