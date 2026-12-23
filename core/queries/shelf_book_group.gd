class_name ShelfBookGroup
extends RefCounted

const BOOK_SHELF_ID_SEPARATOR: String = "::"
const MIN_THICKNESS_FACTOR: float = 0.62
const MAX_THICKNESS_FACTOR: float = 1.85

var book_id: String = ""
var source_id: String = ""
var source: SourceRecord = null
var title: String = ""
var spine_color: Color = SourceRecord.DEFAULT_SPINE_COLOR
var items: Array[ShelfItem] = []
var page_count: int = 0


func _init(
	p_book_id: String = "",
	p_source_id: String = "",
	p_source: SourceRecord = null,
	p_title: String = "",
	p_spine_color: Color = SourceRecord.DEFAULT_SPINE_COLOR,
	p_items: Array[ShelfItem] = []
) -> void:
	book_id = p_book_id
	source_id = p_source_id
	source = p_source
	title = p_title
	spine_color = p_spine_color
	items = p_items.duplicate()
	page_count = items.size()


static func group_projection_items(projection: ShelfProjection) -> Array[ShelfBookGroup]:
	var groups: Array[ShelfBookGroup] = []
	if projection == null or projection.items.is_empty():
		return groups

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
		var typed_items: Array[ShelfItem] = []
		for entry: Variant in raw_list:
			if entry is ShelfItem:
				typed_items.append(entry as ShelfItem)
		if typed_items.is_empty():
			continue

		var first: ShelfItem = typed_items[0]
		var src: SourceRecord = first.source
		var resolved_title: String = ""
		if src != null and not src.title.strip_edges().is_empty():
			resolved_title = src.title.strip_edges()
		elif not first.display_title.strip_edges().is_empty():
			resolved_title = first.display_title.strip_edges()
		else:
			resolved_title = first.source_id

		var color: Color = src.get_spine_color() if src != null else first.spine_color
		var group: ShelfBookGroup = ShelfBookGroup.new(
			"book:" + key,
			first.source_id,
			src,
			resolved_title,
			color,
			typed_items
		)
		groups.append(group)

	return groups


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
	if page_count <= 1:
		if not items.is_empty() and items[0] != null:
			return items[0].locator
		return ""

	var kind: String = source.locator_kind.strip_edges().to_lower() if source != null else ""
	if kind == "page":
		return "%d páginas" % page_count
	if kind == "slide":
		return "%d slides" % page_count
	if kind == "sheet":
		return "%d abas" % page_count
	if kind == "section":
		return "%d seções" % page_count
	return "%d itens" % page_count