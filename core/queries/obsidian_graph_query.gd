class_name ObsidianGraphQuery
extends RefCounted


static func build_graph_index(snapshot: CatalogSnapshot) -> Dictionary:
	var anchors_by_id: Dictionary = {}
	var outgoing_by_id: Dictionary = {}
	var backlinks_by_id: Dictionary = {}
	var unresolved_by_id: Dictionary = {}
	var node_count: int = 0
	var edge_count: int = 0
	var unresolved_count: int = 0
	var ambiguous_count: int = 0

	if snapshot == null:
		return {
			"anchors_by_id": anchors_by_id,
			"outgoing_by_id": outgoing_by_id,
			"backlinks_by_id": backlinks_by_id,
			"unresolved_by_id": unresolved_by_id,
			"stats": {
				"node_count": 0,
				"edge_count": 0,
				"unresolved_count": 0,
				"ambiguous_count": 0,
			},
		}

	# Primeira etapa O(N): indexa âncoras não-postit por id
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null or PostitQuery.is_postit(anchor):
			continue
		if anchor.id.is_empty():
			continue
		anchors_by_id[anchor.id] = anchor
		node_count += 1

	# Segunda etapa O(N + E): deriva links de saída, backlinks e links não resolvidos
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null or PostitQuery.is_postit(anchor) or anchor.meta.is_empty():
			continue
		var from_id: String = anchor.id
		var from_title: String = _resolve_anchor_title(anchor)

		var raw_links: Variant = anchor.meta.get("links", [])
		var raw_embeds: Variant = anchor.meta.get("embeds", [])
		var has_links: bool = raw_links is Array and not (raw_links as Array).is_empty()
		var has_embeds: bool = raw_embeds is Array and not (raw_embeds as Array).is_empty()
		if not has_links and not has_embeds:
			continue

		var out_list: Array[Dictionary] = []
		var unres_list: Array[Dictionary] = []

		var collections: Array[Dictionary] = []
		if has_links:
			collections.append({"items": raw_links as Array, "is_embed": false})
		if has_embeds:
			collections.append({"items": raw_embeds as Array, "is_embed": true})

		for col: Dictionary in collections:
			var is_embed: bool = bool(col["is_embed"])
			var items: Array = col["items"] as Array
			for entry_var: Variant in items:
				if not (entry_var is Dictionary):
					continue
				var entry: Dictionary = entry_var as Dictionary
				var resolved: bool = bool(entry.get("resolved", false))
				var ambiguous: bool = bool(entry.get("ambiguous", false))
				var target_id: String = str(entry.get("target_anchor_id", "")).strip_edges()
				var target_anchor: AnchorRecord = anchors_by_id.get(target_id, null) as AnchorRecord if not target_id.is_empty() else null

				var out_entry: Dictionary = {
					"raw": str(entry.get("raw", "")),
					"target": str(entry.get("target", "")),
					"subpath": str(entry.get("subpath", "")),
					"alias": str(entry.get("alias", "")),
					"is_block": bool(entry.get("is_block", false)),
					"is_embed": is_embed,
					"resolved": resolved,
					"ambiguous": ambiguous,
					"target_anchor_id": target_id if resolved else "",
					"target_source_id": str(entry.get("target_source_id", "")) if resolved else "",
					"target_locator": str(entry.get("target_locator", "")) if resolved else "",
					"target_title": _resolve_anchor_title(target_anchor) if target_anchor != null else "",
				}
				out_list.append(out_entry)

				if resolved and not target_id.is_empty():
					edge_count += 1
					if ambiguous:
						ambiguous_count += 1
					if target_id != from_id:
						if not backlinks_by_id.has(target_id):
							var empty_bl: Array[Dictionary] = []
							backlinks_by_id[target_id] = empty_bl
						var bl_list: Array[Dictionary] = backlinks_by_id[target_id] as Array[Dictionary]
						bl_list.append({
							"from_anchor_id": from_id,
							"from_source_id": anchor.source_id,
							"from_locator": anchor.locator,
							"from_title": from_title,
							"raw": str(entry.get("raw", "")),
							"subpath": str(entry.get("subpath", "")),
							"alias": str(entry.get("alias", "")),
							"is_embed": is_embed,
							"ambiguous": ambiguous,
						})
				else:
					unresolved_count += 1
					unres_list.append(out_entry)

		if not out_list.is_empty():
			outgoing_by_id[from_id] = out_list
		if not unres_list.is_empty():
			unresolved_by_id[from_id] = unres_list

	for key_var: Variant in backlinks_by_id.keys():
		var bl_arr: Array[Dictionary] = backlinks_by_id[key_var] as Array[Dictionary]
		bl_arr.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				return _compare_backlinks(a, b)
		)

	return {
		"anchors_by_id": anchors_by_id,
		"outgoing_by_id": outgoing_by_id,
		"backlinks_by_id": backlinks_by_id,
		"unresolved_by_id": unresolved_by_id,
		"stats": {
			"node_count": node_count,
			"edge_count": edge_count,
			"unresolved_count": unresolved_count,
			"ambiguous_count": ambiguous_count,
		},
	}


static func get_backlinks(snapshot: CatalogSnapshot, target_anchor_id: String) -> Array[Dictionary]:
	var backlinks: Array[Dictionary] = []
	var clean_target: String = target_anchor_id.strip_edges()
	if snapshot == null or clean_target.is_empty():
		return backlinks

	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null or PostitQuery.is_postit(anchor) or anchor.meta.is_empty():
			continue
		if anchor.id == clean_target:
			continue
		var from_title: String = _resolve_anchor_title(anchor)
		_collect_backlinks_from_array(anchor, from_title, anchor.meta.get("links", []), false, clean_target, backlinks)
		_collect_backlinks_from_array(anchor, from_title, anchor.meta.get("embeds", []), true, clean_target, backlinks)

	backlinks.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			return _compare_backlinks(a, b)
	)
	return backlinks


static func get_outgoing_links(
	snapshot: CatalogSnapshot,
	source_anchor_id: String,
	include_embeds: bool = true
) -> Array[Dictionary]:
	var outgoing: Array[Dictionary] = []
	var clean_source: String = source_anchor_id.strip_edges()
	if snapshot == null or clean_source.is_empty():
		return outgoing

	var source_anchor: AnchorRecord = null
	var titles_by_id: Dictionary = {}
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null or PostitQuery.is_postit(anchor):
			continue
		titles_by_id[anchor.id] = _resolve_anchor_title(anchor)
		if anchor.id == clean_source:
			source_anchor = anchor

	if source_anchor == null or source_anchor.meta.is_empty():
		return outgoing

	_collect_outgoing_from_array(source_anchor.meta.get("links", []), false, titles_by_id, outgoing)
	if include_embeds:
		_collect_outgoing_from_array(source_anchor.meta.get("embeds", []), true, titles_by_id, outgoing)
	return outgoing


static func get_neighbors(snapshot: CatalogSnapshot, anchor_id: String) -> Dictionary:
	var clean_id: String = anchor_id.strip_edges()
	var outgoing: Array[Dictionary] = []
	var backlinks: Array[Dictionary] = []
	var unresolved: Array[Dictionary] = []

	if snapshot == null or clean_id.is_empty():
		return {
			"anchor_id": clean_id,
			"outgoing": outgoing,
			"backlinks": backlinks,
			"unresolved": unresolved,
		}

	var index: Dictionary = build_graph_index(snapshot)
	var all_out: Array[Dictionary] = get_outgoing_from_index(index, clean_id)
	for entry: Dictionary in all_out:
		if bool(entry.get("resolved", false)):
			outgoing.append(entry)
		else:
			unresolved.append(entry)

	backlinks = get_backlinks_from_index(index, clean_id)
	return {
		"anchor_id": clean_id,
		"outgoing": outgoing,
		"backlinks": backlinks,
		"unresolved": unresolved,
	}


static func get_backlinks_from_index(graph_index: Dictionary, target_anchor_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var clean_target: String = target_anchor_id.strip_edges()
	if clean_target.is_empty():
		return out
	var bl_map: Dictionary = graph_index.get("backlinks_by_id", {}) as Dictionary
	if not bl_map.has(clean_target):
		return out
	var raw_arr: Variant = bl_map[clean_target]
	if raw_arr is Array:
		for item_var: Variant in (raw_arr as Array):
			if item_var is Dictionary:
				out.append((item_var as Dictionary).duplicate(true))
	return out


static func get_outgoing_from_index(graph_index: Dictionary, source_anchor_id: String) -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	var clean_source: String = source_anchor_id.strip_edges()
	if clean_source.is_empty():
		return out
	var out_map: Dictionary = graph_index.get("outgoing_by_id", {}) as Dictionary
	if not out_map.has(clean_source):
		return out
	var raw_arr: Variant = out_map[clean_source]
	if raw_arr is Array:
		for item_var: Variant in (raw_arr as Array):
			if item_var is Dictionary:
				out.append((item_var as Dictionary).duplicate(true))
	return out


static func _collect_backlinks_from_array(
	anchor: AnchorRecord,
	from_title: String,
	raw_arr: Variant,
	is_embed: bool,
	target_anchor_id: String,
	out_backlinks: Array[Dictionary]
) -> void:
	if not (raw_arr is Array):
		return
	for entry_var: Variant in (raw_arr as Array):
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		if not bool(entry.get("resolved", false)):
			continue
		if str(entry.get("target_anchor_id", "")).strip_edges() != target_anchor_id:
			continue
		out_backlinks.append({
			"from_anchor_id": anchor.id,
			"from_source_id": anchor.source_id,
			"from_locator": anchor.locator,
			"from_title": from_title,
			"raw": str(entry.get("raw", "")),
			"subpath": str(entry.get("subpath", "")),
			"alias": str(entry.get("alias", "")),
			"is_embed": is_embed,
			"ambiguous": bool(entry.get("ambiguous", false)),
		})


static func _collect_outgoing_from_array(
	raw_arr: Variant,
	is_embed: bool,
	titles_by_id: Dictionary,
	out_list: Array[Dictionary]
) -> void:
	if not (raw_arr is Array):
		return
	for entry_var: Variant in (raw_arr as Array):
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var resolved: bool = bool(entry.get("resolved", false))
		var target_id: String = str(entry.get("target_anchor_id", "")).strip_edges() if resolved else ""
		out_list.append({
			"raw": str(entry.get("raw", "")),
			"target": str(entry.get("target", "")),
			"subpath": str(entry.get("subpath", "")),
			"alias": str(entry.get("alias", "")),
			"is_block": bool(entry.get("is_block", false)),
			"is_embed": is_embed,
			"resolved": resolved,
			"ambiguous": bool(entry.get("ambiguous", false)) if resolved else false,
			"target_anchor_id": target_id,
			"target_source_id": str(entry.get("target_source_id", "")) if resolved else "",
			"target_locator": str(entry.get("target_locator", "")) if resolved else "",
			"target_title": str(titles_by_id.get(target_id, "")) if not target_id.is_empty() else "",
		})


static func _resolve_anchor_title(anchor: AnchorRecord) -> String:
	if anchor == null:
		return ""
	var t: String = anchor.title.strip_edges()
	return t if not t.is_empty() else anchor.locator


static func _compare_backlinks(a: Dictionary, b: Dictionary) -> bool:
	var ta: String = str(a.get("from_title", "")).to_lower()
	var tb: String = str(b.get("from_title", "")).to_lower()
	if ta != tb:
		return ta < tb
	var ida: String = str(a.get("from_anchor_id", ""))
	var idb: String = str(b.get("from_anchor_id", ""))
	if ida != idb:
		return ida < idb
	return str(a.get("raw", "")) < str(b.get("raw", ""))
