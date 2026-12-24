class_name PostitQuery
extends RefCounted

const KIND_POSTIT: String = "postit"
const DEFAULT_COLOR: String = "yellow"
const VALID_COLORS: Array[String] = ["yellow", "pink", "blue", "green", "white"]
const VALID_EDGES: Array[String] = ["none", "top", "right"]

const TOP_EDGE_MAX_V: float = 0.12
const RIGHT_EDGE_MIN_U: float = 0.88
const DEFAULT_POS_U: float = 0.5
const DEFAULT_POS_V: float = 0.5
const DEFAULT_MAX_SHELF_TABS: int = 8
const DEFAULT_MAX_DESK_TABS_PER_SIDE: int = 8


static func is_postit(anchor: AnchorRecord) -> bool:
	if anchor == null or anchor.meta.is_empty():
		return false
	return str(anchor.meta.get("kind", "")).strip_edges().to_lower() == KIND_POSTIT


static func is_postit_item(item: ShelfItem) -> bool:
	return item != null and is_postit(item.anchor)


static func normalize_color(color: String) -> String:
	var clean: String = color.strip_edges().to_lower()
	if VALID_COLORS.has(clean):
		return clean
	return DEFAULT_COLOR


static func clamp_pos(u: float, v: float) -> Vector2:
	return Vector2(clampf(u, 0.0, 1.0), clampf(v, 0.0, 1.0))


static func infer_edge(u: float, v: float) -> String:
	var clamped: Vector2 = clamp_pos(u, v)
	if clamped.y <= TOP_EDGE_MAX_V + 0.00001:
		return "top"
	if clamped.x >= RIGHT_EDGE_MIN_U - 0.00001:
		return "right"
	return "none"


static func normalize_edge(
	edge: String,
	u: float = DEFAULT_POS_U,
	v: float = DEFAULT_POS_V
) -> String:
	var clean: String = edge.strip_edges().to_lower()
	if VALID_EDGES.has(clean):
		return clean
	return infer_edge(u, v)


static func extract_color(anchor: AnchorRecord) -> String:
	if anchor == null or anchor.meta.is_empty():
		return DEFAULT_COLOR
	return normalize_color(str(anchor.meta.get("postit_color", "")))


static func extract_pos(anchor: AnchorRecord) -> Vector2:
	if anchor == null or anchor.meta.is_empty():
		return Vector2(DEFAULT_POS_U, DEFAULT_POS_V)
	var raw_pos: Variant = anchor.meta.get("postit_pos", null)
	if raw_pos is Array:
		var arr: Array = raw_pos as Array
		if arr.size() >= 2:
			var u_val: Variant = arr[0]
			var v_val: Variant = arr[1]
			if (u_val is float or u_val is int) and (v_val is float or v_val is int):
				return clamp_pos(float(u_val), float(v_val))
	return Vector2(DEFAULT_POS_U, DEFAULT_POS_V)


static func extract_edge(anchor: AnchorRecord) -> String:
	var pos: Vector2 = extract_pos(anchor)
	if anchor == null or anchor.meta.is_empty():
		return infer_edge(pos.x, pos.y)
	return normalize_edge(str(anchor.meta.get("postit_edge", "")), pos.x, pos.y)


static func build_postit_meta(
	color: String,
	u: float,
	v: float,
	explicit_edge: String = "",
	base_meta: Dictionary = {}
) -> Dictionary:
	var next_meta: Dictionary = base_meta.duplicate(true)
	var clamped: Vector2 = clamp_pos(u, v)
	next_meta["kind"] = KIND_POSTIT
	next_meta["postit_color"] = normalize_color(color)
	next_meta["postit_pos"] = [clamped.x, clamped.y]
	next_meta["postit_edge"] = normalize_edge(explicit_edge, clamped.x, clamped.y)
	return next_meta


static func compute_page_ratio(page_index: int, total_pages: int) -> float:
	if total_pages <= 1:
		return 0.5
	return clampf(float(page_index) / float(total_pages - 1), 0.0, 1.0)


static func get_postits_for_page(
	catalog: CatalogSnapshot,
	source_id: String,
	locator: String
) -> Array[AnchorRecord]:
	var result: Array[AnchorRecord] = []
	if catalog == null:
		return result

	var clean_source: String = source_id.strip_edges()
	var clean_locator: String = locator.strip_edges()
	if clean_source.is_empty() or clean_locator.is_empty():
		return result

	for anchor: AnchorRecord in catalog.anchors:
		if not is_postit(anchor):
			continue
		if anchor.source_id.strip_edges() != clean_source:
			continue
		if anchor.locator.strip_edges() != clean_locator:
			continue
		result.append(anchor)

	return result


static func build_shelf_tabs(
	catalog: CatalogSnapshot,
	source_id: String,
	ordered_page_locators: Array[String],
	max_tabs: int = DEFAULT_MAX_SHELF_TABS
) -> Array[Dictionary]:
	var tabs: Array[Dictionary] = []
	if catalog == null or ordered_page_locators.is_empty() or max_tabs <= 0:
		return tabs

	var entries: Array[Dictionary] = _collect_book_postit_entries(
		catalog,
		source_id,
		ordered_page_locators
	)
	var limit: int = mini(entries.size(), max_tabs)
	for idx: int in range(limit):
		tabs.append(_entry_to_tab_dict(entries[idx]))

	return tabs


static func build_desk_projection(
	catalog: CatalogSnapshot,
	source_id: String,
	current_page_index: int,
	ordered_page_locators: Array[String],
	max_tabs_per_side: int = DEFAULT_MAX_DESK_TABS_PER_SIDE
) -> Dictionary:
	var left_tabs: Array[Dictionary] = []
	var right_tabs: Array[Dictionary] = []
	var current_page_postits: Array[Dictionary] = []

	if catalog == null or ordered_page_locators.is_empty():
		return {
			"left_tabs": left_tabs,
			"right_tabs": right_tabs,
			"current_page_postits": current_page_postits,
			"total_postits": 0,
		}

	var entries: Array[Dictionary] = _collect_book_postit_entries(
		catalog,
		source_id,
		ordered_page_locators
	)
	var safe_cap: int = maxi(max_tabs_per_side, 0)

	for entry: Dictionary in entries:
		var page_idx: int = int(entry["page_index"])
		if page_idx < current_page_index:
			if left_tabs.size() < safe_cap:
				left_tabs.append(_entry_to_tab_dict(entry))
		elif page_idx > current_page_index:
			if right_tabs.size() < safe_cap:
				right_tabs.append(_entry_to_tab_dict(entry))
		else:
			var anc: AnchorRecord = entry["anchor"] as AnchorRecord
			var pos: Vector2 = entry["pos"] as Vector2
			current_page_postits.append({
				"id": anc.id,
				"color": str(entry["color"]),
				"u": pos.x,
				"v": pos.y,
				"edge": str(entry["edge"]),
				"note": anc.note,
				"tags": anc.tags.duplicate(),
				"locator": str(entry["locator"]),
				"page_index": page_idx,
			})

	return {
		"left_tabs": left_tabs,
		"right_tabs": right_tabs,
		"current_page_postits": current_page_postits,
		"total_postits": entries.size(),
	}


static func _collect_book_postit_entries(
	catalog: CatalogSnapshot,
	source_id: String,
	ordered_page_locators: Array[String]
) -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	var clean_source: String = source_id.strip_edges()
	if clean_source.is_empty() or ordered_page_locators.is_empty():
		return entries

	var locator_to_index: Dictionary = {}
	for page_idx: int in range(ordered_page_locators.size()):
		var clean_loc: String = ordered_page_locators[page_idx].strip_edges()
		if not clean_loc.is_empty() and not locator_to_index.has(clean_loc):
			locator_to_index[clean_loc] = page_idx

	var total_pages: int = ordered_page_locators.size()
	var order_idx: int = 0

	for anchor: AnchorRecord in catalog.anchors:
		if not is_postit(anchor):
			continue
		if anchor.source_id.strip_edges() != clean_source:
			continue
		var anc_loc: String = anchor.locator.strip_edges()
		if not locator_to_index.has(anc_loc):
			continue

		var page_idx: int = int(locator_to_index[anc_loc])
		var pos: Vector2 = extract_pos(anchor)
		entries.append({
			"anchor": anchor,
			"id": anchor.id,
			"color": extract_color(anchor),
			"pos": pos,
			"edge": extract_edge(anchor),
			"locator": anc_loc,
			"page_index": page_idx,
			"page_ratio": compute_page_ratio(page_idx, total_pages),
			"order_idx": order_idx,
		})
		order_idx += 1

	entries.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var pa: int = int(a["page_index"])
			var pb: int = int(b["page_index"])
			if pa != pb:
				return pa < pb
			return int(a["order_idx"]) < int(b["order_idx"])
	)
	return entries


static func _entry_to_tab_dict(entry: Dictionary) -> Dictionary:
	return {
		"id": str(entry["id"]),
		"color": str(entry["color"]),
		"page_index": int(entry["page_index"]),
		"page_ratio": float(entry["page_ratio"]),
		"edge": str(entry["edge"]),
		"locator": str(entry["locator"]),
	}