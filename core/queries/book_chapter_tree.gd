class_name BookChapterTree
extends RefCounted

const KIND_GROUP: String = "group"
const KIND_LEAF: String = "leaf"
const GROUP_CHAPTER: String = "chapter"
const GROUP_PDF_DOC: String = "pdf_doc"


static func build(items: Array[ShelfItem]) -> Dictionary:
	var root_nodes: Array[Dictionary] = []
	if items.is_empty():
		return {
			"nodes": root_nodes,
			"leaf_count": 0,
			"has_groups": false,
		}

	var has_normal_items: bool = false
	for item: ShelfItem in items:
		if item != null and not PostitQuery.is_postit_item(item):
			has_normal_items = true
			break

	var pdf_counts: Dictionary = {}
	var distinct_sources: Dictionary = {}
	var item_pdf_info: Array[Dictionary] = []

	for idx: int in range(items.size()):
		var item: ShelfItem = items[idx]
		if item == null or (has_normal_items and PostitQuery.is_postit_item(item)):
			item_pdf_info.append({"is_pdf": false})
			continue

		var src_key: String = item.source_id.strip_edges()
		if not src_key.is_empty():
			distinct_sources[src_key] = true

		var pdf_info: Dictionary = _extract_pdf_doc_info(item)
		item_pdf_info.append(pdf_info)
		if bool(pdf_info.get("is_pdf", false)):
			var doc_key: String = str(pdf_info.get("doc_key", ""))
			pdf_counts[doc_key] = int(pdf_counts.get(doc_key, 0)) + 1

	var has_multiple_sources: bool = distinct_sources.size() > 1
	var has_groups: bool = false
	var leaf_count: int = 0

	for idx: int in range(items.size()):
		var item: ShelfItem = items[idx]
		if item == null or (has_normal_items and PostitQuery.is_postit_item(item)):
			continue

		var chapter_segments: Array[Dictionary] = _extract_chapter_segments(item)
		var target_children: Array[Dictionary] = root_nodes

		for seg: Dictionary in chapter_segments:
			var chapter_group: Dictionary = _find_or_create_group(
				target_children,
				str(seg["key"]),
				GROUP_CHAPTER,
				str(seg["label"])
			)
			has_groups = true
			target_children = chapter_group["children"] as Array[Dictionary]

		var pdf_info: Dictionary = item_pdf_info[idx]
		var is_grouped_pdf: bool = false
		var doc_title: String = ""
		var page_num: int = 0

		if bool(pdf_info.get("is_pdf", false)):
			var doc_key: String = str(pdf_info.get("doc_key", ""))
			if int(pdf_counts.get(doc_key, 0)) >= 2:
				is_grouped_pdf = true
				doc_title = str(pdf_info.get("doc_title", "PDF"))
				page_num = int(pdf_info.get("page_num", 1))
				var pdf_group: Dictionary = _find_or_create_group(
					target_children,
					doc_key,
					GROUP_PDF_DOC,
					doc_title
				)
				has_groups = true
				target_children = pdf_group["children"] as Array[Dictionary]

		var leaf_label: String = ""
		if is_grouped_pdf:
			leaf_label = _format_pdf_page_label(item, doc_title, page_num)
		elif not chapter_segments.is_empty():
			leaf_label = _resolve_base_title(item, idx)
		else:
			leaf_label = _format_flat_leaf_label(item, idx, has_multiple_sources)

		var leaf_node: Dictionary = {
			"kind": KIND_LEAF,
			"group_kind": "",
			"key": "leaf:%d" % idx,
			"base_title": leaf_label,
			"label": leaf_label,
			"tooltip": _build_leaf_tooltip(item),
			"item_index": idx,
			"leaf_count": 1,
			"children": [] as Array[Dictionary],
		}
		target_children.append(leaf_node)
		leaf_count += 1

	_finalize_group_nodes(root_nodes)
	return {
		"nodes": root_nodes,
		"leaf_count": leaf_count,
		"has_groups": has_groups,
	}


static func collect_leaf_indices(tree_result: Dictionary) -> Array[int]:
	var indices: Array[int] = []
	var raw_nodes: Variant = tree_result.get("nodes", [])
	if raw_nodes is Array:
		_collect_leaf_indices_recursive(raw_nodes as Array, indices)
	return indices


static func _collect_leaf_indices_recursive(nodes: Array, out_indices: Array[int]) -> void:
	for node_var: Variant in nodes:
		if not (node_var is Dictionary):
			continue
		var node: Dictionary = node_var as Dictionary
		if str(node.get("kind", "")) == KIND_LEAF:
			out_indices.append(int(node.get("item_index", -1)))
		else:
			var children_var: Variant = node.get("children", [])
			if children_var is Array:
				_collect_leaf_indices_recursive(children_var as Array, out_indices)


static func _find_or_create_group(
	siblings: Array[Dictionary],
	group_key: String,
	group_kind: String,
	base_title: String
) -> Dictionary:
	for existing: Dictionary in siblings:
		if str(existing.get("kind", "")) == KIND_GROUP and str(existing.get("key", "")) == group_key:
			return existing

	var created_children: Array[Dictionary] = []
	var created: Dictionary = {
		"kind": KIND_GROUP,
		"group_kind": group_kind,
		"key": group_key,
		"base_title": base_title,
		"label": base_title,
		"tooltip": base_title,
		"item_index": -1,
		"leaf_count": 0,
		"children": created_children,
	}
	siblings.append(created)
	return created


static func _finalize_group_nodes(nodes: Array[Dictionary]) -> int:
	var subtotal: int = 0
	for node: Dictionary in nodes:
		if str(node.get("kind", "")) == KIND_LEAF:
			subtotal += 1
			continue

		var children: Array[Dictionary] = node["children"] as Array[Dictionary]
		var count: int = _finalize_group_nodes(children)
		node["leaf_count"] = count
		var base_title: String = str(node.get("base_title", ""))
		if str(node.get("group_kind", "")) == GROUP_PDF_DOC:
			var unit: String = "pág." if count == 1 else "págs."
			node["label"] = "%s (%d %s)" % [base_title, count, unit]
			node["tooltip"] = node["label"]
		else:
			node["label"] = base_title
			var item_unit: String = "item" if count == 1 else "itens"
			node["tooltip"] = "%s (%d %s)" % [base_title, count, item_unit]
		subtotal += count
	return subtotal


static func _extract_chapter_segments(item: ShelfItem) -> Array[Dictionary]:
	var segments: Array[Dictionary] = []
	if item == null or item.anchor == null or item.anchor.meta.is_empty():
		return segments

	var meta: Dictionary = item.anchor.meta
	var path_segs: Array[String] = []
	var raw_path: Variant = meta.get("chapter_path", [])
	if raw_path is Array:
		for raw_seg: Variant in (raw_path as Array):
			var clean_seg: String = str(raw_seg).strip_edges()
			if not clean_seg.is_empty():
				path_segs.append(clean_seg)

	var chapter_label: String = str(meta.get("chapter_label", "")).strip_edges()

	if not path_segs.is_empty():
		for seg: String in path_segs:
			segments.append({
				"key": "chap:" + seg,
				"label": seg,
			})
		if not chapter_label.is_empty():
			if segments.size() == 1:
				segments[0]["label"] = chapter_label
			elif not chapter_label.contains("/") and not chapter_label.contains(">"):
				segments[segments.size() - 1]["label"] = chapter_label
	elif not chapter_label.is_empty():
		segments.append({
			"key": "chap:" + chapter_label,
			"label": chapter_label,
		})

	return segments


static func _extract_pdf_doc_info(item: ShelfItem) -> Dictionary:
	if item == null:
		return {"is_pdf": false}

	var clean_loc: String = item.locator.strip_edges()

	# Caso 1: PDF embutido em livro-pasta (file:<caminho_relativo>#page=<n>)
	if clean_loc.begins_with("file:"):
		var hash_idx: int = clean_loc.rfind("#page=")
		if hash_idx > 5:
			var rel_path: String = clean_loc.substr(5, hash_idx - 5).strip_edges().replace("\\", "/")
			var page_token: String = clean_loc.substr(hash_idx + 6).strip_edges()
			if rel_path.get_extension().to_lower() == "pdf" and page_token.is_valid_int():
				return {
					"is_pdf": true,
					"doc_key": "pdf_file:%s|%s" % [item.source_id.strip_edges(), rel_path],
					"doc_title": _clean_pdf_title(rel_path.get_file()),
					"page_num": page_token.to_int(),
				}

	# Caso 2: SourceRecord PDF direto (page:<n>)
	if clean_loc.begins_with("page:") and item.source != null:
		var is_pdf_source: bool = (
			item.source.type == "pdf_doc"
			or item.source.path.strip_edges().get_extension().to_lower() == "pdf"
		)
		if is_pdf_source:
			var page_token: String = clean_loc.substr(5).strip_edges()
			if page_token.is_valid_int():
				var doc_title: String = item.source.title.strip_edges()
				if doc_title.is_empty():
					doc_title = _clean_pdf_title(item.source.path.strip_edges().get_file())
				if doc_title.is_empty():
					doc_title = item.source_id.strip_edges()
				return {
					"is_pdf": true,
					"doc_key": "pdf_src:%s" % item.source_id.strip_edges(),
					"doc_title": doc_title,
					"page_num": page_token.to_int(),
				}

	return {"is_pdf": false}


static func _clean_pdf_title(file_name: String) -> String:
	var title: String = file_name.strip_edges()
	while title.to_lower().ends_with(".pdf") and title.length() > 4:
		title = title.substr(0, title.length() - 4)
	title = title.strip_edges()
	return title if not title.is_empty() else file_name


static func _format_pdf_page_label(item: ShelfItem, doc_title: String, page_num: int) -> String:
	var fallback: String = "Página %d" % maxi(page_num, 1)
	var raw_title: String = item.display_title.strip_edges()
	if raw_title.is_empty():
		return fallback

	var em_prefix: String = "%s — " % doc_title
	if not doc_title.is_empty() and raw_title.begins_with(em_prefix):
		var stripped: String = raw_title.substr(em_prefix.length()).strip_edges()
		if not stripped.is_empty():
			return stripped

	var dash_prefix: String = "%s - " % doc_title
	if not doc_title.is_empty() and raw_title.begins_with(dash_prefix):
		var stripped_dash: String = raw_title.substr(dash_prefix.length()).strip_edges()
		if not stripped_dash.is_empty():
			return stripped_dash

	return raw_title


static func _resolve_base_title(item: ShelfItem, fallback_index: int) -> String:
	var clean_title: String = item.display_title.strip_edges()
	if not clean_title.is_empty():
		return clean_title
	var clean_loc: String = item.locator.strip_edges()
	if not clean_loc.is_empty():
		return clean_loc
	return "Item %d" % (fallback_index + 1)


static func _format_flat_leaf_label(
	item: ShelfItem,
	fallback_index: int,
	has_multiple_sources: bool
) -> String:
	var base_title: String = _resolve_base_title(item, fallback_index)
	if not has_multiple_sources:
		return base_title
	var source_title: String = item.source.title.strip_edges() if item.source != null else item.source_id.strip_edges()
	if not source_title.is_empty() and source_title != base_title:
		return "%s — %s" % [base_title, source_title]
	return base_title


static func _build_leaf_tooltip(item: ShelfItem) -> String:
	var title: String = item.display_title.strip_edges()
	var source_title: String = item.source.title.strip_edges() if item.source != null else item.source_id.strip_edges()
	var loc: String = item.locator.strip_edges()
	if not source_title.is_empty() and source_title != title:
		return "%s — %s (%s)" % [title, source_title, loc]
	return "%s (%s)" % [title, loc]