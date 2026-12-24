class_name OfficePdfAdapter
extends RefCounted

const SOURCE_TYPE_BY_FORMAT: Dictionary = {
	"pdf": "pdf_doc",
	"docx": "docx_doc",
	"xlsx": "xlsx_workbook",
	"pptx": "pptx_deck",
}


static func import_document(
	snapshot: CatalogSnapshot,
	file_path: String,
	custom_title: String = "",
	dominant_color: String = "",
	python_override: String = ""
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_path: String = AdapterUtils.normalize_slashes(file_path)
	if normalized_path.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho do documento vazio.")

	var inspected: Dictionary = SidecarRunner.inspect(normalized_path, python_override)
	var warnings: Array[String] = _extract_warnings(inspected)
	if not bool(inspected.get("ok", false)):
		return ImportResult.failure(
			str(inspected.get("error_code", "SIDECAR_ERROR")),
			str(inspected.get("error_message", "Falha ao inspecionar documento no sidecar.")),
			warnings
		)

	var fmt: String = str(inspected.get("format", "")).strip_edges().to_lower()
	var source_type: String = str(SOURCE_TYPE_BY_FORMAT.get(fmt, "office_doc"))
	var locator_kind: String = str(inspected.get("locator_kind", "page")).strip_edges()
	if locator_kind.is_empty():
		locator_kind = "page"

	var raw_items_variant: Variant = inspected.get("items", [])
	var raw_items: Array = raw_items_variant as Array if raw_items_variant is Array else []
	if raw_items.is_empty():
		return ImportResult.failure(
			"EMPTY_DOCUMENT",
			"Nenhum item indexável encontrado em: %s" % normalized_path,
			warnings
		)

	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var default_title: String = str(inspected.get("title", "")).strip_edges()
	if default_title.is_empty():
		default_title = normalized_path.get_file().get_basename()
	if default_title.is_empty():
		default_title = normalized_path.get_file()
	var clean_title: String = custom_title.strip_edges()
	var resolved_title: String = clean_title if not clean_title.is_empty() else default_title
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)
	var item_count: int = int(inspected.get("item_count", raw_items.size()))

	var added_sources: int = 0
	var updated_sources: int = 0
	var added_anchors: int = 0
	var skipped_items: int = 0

	var target_source: SourceRecord = AdapterUtils.find_source_by_path(next_snapshot, normalized_path)
	if target_source == null:
		var new_source_id: String = AdapterUtils.build_unique_source_id(source_ids, resolved_title)
		source_ids[new_source_id] = true
		var now_dict: Dictionary = Time.get_datetime_dict_from_system(true)
		target_source = SourceRecord.new(
			new_source_id,
			resolved_title,
			source_type,
			int(now_dict.get("year", 0)),
			Time.get_date_string_from_system(true),
			normalized_path,
			item_count,
			locator_kind,
			clean_color,
			"Documento %s importado via sidecar (%d itens)." % [fmt.to_upper(), item_count]
		)
		next_snapshot.sources.append(target_source)
		next_snapshot.rebuild_index()
		added_sources = 1
	else:
		var source_changed: bool = false
		if target_source.item_count != item_count:
			target_source.item_count = item_count
			source_changed = true
		if not clean_title.is_empty() and target_source.title != clean_title:
			target_source.title = clean_title
			source_changed = true
		if not clean_color.is_empty() and target_source.dominant_color != clean_color:
			target_source.dominant_color = clean_color
			source_changed = true
		if source_changed:
			updated_sources = 1

	var doc_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(resolved_title, 32))

	for entry: Variant in raw_items:
		if not (entry is Dictionary):
			skipped_items += 1
			continue
		var item_dict: Dictionary = entry as Dictionary
		var locator: String = str(item_dict.get("locator", "")).strip_edges()
		if locator.is_empty():
			skipped_items += 1
			continue

		if AdapterUtils.has_anchor_locator(next_snapshot, target_source.id, locator):
			skipped_items += 1
			continue

		var item_title: String = str(item_dict.get("title", locator)).strip_edges()
		if item_title.is_empty():
			item_title = locator

		var raw_tags: Array = []
		var item_tags_variant: Variant = item_dict.get("tags", [])
		if item_tags_variant is Array:
			raw_tags = (item_tags_variant as Array).duplicate()
		if not fmt.is_empty():
			raw_tags.append(fmt)
		if not doc_tag.is_empty():
			raw_tags.append(doc_tag)

		var item_meta: Dictionary = {}
		var meta_variant: Variant = item_dict.get("meta", {})
		if meta_variant is Dictionary:
			item_meta = (meta_variant as Dictionary).duplicate(true)
		if fmt == "docx":
			var docx_chars: int = AdapterUtils.resolve_docx_section_text_chars(item_meta, normalized_path, raw_items.size())
			item_meta["text_chars"] = docx_chars
			item_meta["estimated_pages"] = ShelfBookGroup.estimate_pages_from_text_chars(docx_chars)

		var preview_text: String = str(item_dict.get("preview", "")).strip_edges()
		var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
		anchor_ids[new_anchor_id] = true

		next_snapshot.anchors.append(AnchorRecord.new(
			new_anchor_id,
			target_source.id,
			locator,
			item_title,
			"",
			preview_text,
			CatalogRepository.normalize_tags(raw_tags),
			item_meta
		))
		added_anchors += 1

	if added_sources > 0 or updated_sources > 0 or added_anchors > 0:
		AdapterUtils.touch_updated_at(next_snapshot)

	return ImportResult.success(
		next_snapshot,
		added_sources,
		updated_sources,
		added_anchors,
		skipped_items,
		warnings
	)


static func _extract_warnings(payload: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var raw_variant: Variant = payload.get("warnings", [])
	if raw_variant is Array:
		for item: Variant in (raw_variant as Array):
			var text: String = str(item).strip_edges()
			if not text.is_empty():
				out.append(text)
	return out