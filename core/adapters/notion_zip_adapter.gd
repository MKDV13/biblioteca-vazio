class_name NotionZipAdapter
extends RefCounted

const MAX_ENTRIES: int = 500
const MAX_ENTRY_BYTES: int = 4 * 1024 * 1024
const MAX_CSV_ROWS_PER_ENTRY: int = 1000


static func import_zip_file(
	snapshot: CatalogSnapshot,
	zip_path: String,
	custom_title: String = "",
	dominant_color: String = ""
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_zip: String = AdapterUtils.normalize_slashes(zip_path)
	if normalized_zip.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho do arquivo .zip vazio.")
	if not FileAccess.file_exists(normalized_zip):
		return ImportResult.failure(
			"ZIP_OPEN_FAILED",
			"Arquivo .zip não encontrado: %s" % normalized_zip
		)

	var reader: ZIPReader = ZIPReader.new()
	var open_err: Error = reader.open(normalized_zip)
	if open_err != OK:
		return ImportResult.failure(
			"ZIP_OPEN_FAILED",
			"Falha ao abrir arquivo .zip (%s): código %d" % [normalized_zip, open_err]
		)

	var raw_entries: PackedStringArray = reader.get_files()
	var sorted_entries: Array[String] = []
	for entry_name: String in raw_entries:
		var clean_entry: String = entry_name.replace("\\", "/")
		if clean_entry.is_empty() or clean_entry.ends_with("/"):
			continue
		sorted_entries.append(clean_entry)
	sorted_entries.sort()

	var warnings: Array[String] = []
	var candidate_records: Array[Dictionary] = []
	var processed_entries: int = 0

	for entry_path: String in sorted_entries:
		if processed_entries >= MAX_ENTRIES:
			warnings.append(
				"Arquivo .zip excede o limite de %d entradas; entradas restantes foram ignoradas." % MAX_ENTRIES
			)
			break
		processed_entries += 1

		var ext: String = entry_path.get_extension().to_lower()
		if ext != "csv" and ext != "md":
			warnings.append("Entrada ignorada (não .csv/.md): %s" % entry_path)
			continue

		var raw_bytes: PackedByteArray = reader.read_file(entry_path)
		if raw_bytes.size() > MAX_ENTRY_BYTES:
			warnings.append(
				"Entrada '%s' excede 4 MB (%d bytes) e foi ignorada." % [entry_path, raw_bytes.size()]
			)
			continue

		var text_content: String = raw_bytes.get_string_from_utf8()
		if ext == "csv":
			_collect_csv_entry_records(entry_path, text_content, candidate_records, warnings)
		elif ext == "md":
			_collect_markdown_entry_record(entry_path, text_content, candidate_records)

	reader.close()

	if candidate_records.is_empty():
		return ImportResult.failure(
			"EMPTY_NOTION_ZIP",
			"Nenhuma entrada .csv ou .md válida encontrada em: %s" % normalized_zip,
			warnings
		)

	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var zip_file_name: String = normalized_zip.get_file()
	var default_title: String = AdapterUtils.strip_notion_hash(zip_file_name.get_basename())
	if default_title.is_empty():
		default_title = zip_file_name
	var clean_title: String = custom_title.strip_edges()
	var resolved_title: String = clean_title if not clean_title.is_empty() else default_title
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)

	var added_sources: int = 0
	var updated_sources: int = 0
	var added_anchors: int = 0
	var skipped_items: int = 0

	var target_source: SourceRecord = AdapterUtils.find_source_by_path(next_snapshot, normalized_zip)
	if target_source == null:
		var new_source_id: String = AdapterUtils.build_unique_source_id(source_ids, resolved_title)
		source_ids[new_source_id] = true
		var now_dict: Dictionary = Time.get_datetime_dict_from_system(true)
		target_source = SourceRecord.new(
			new_source_id,
			resolved_title,
			"notion_zip",
			int(now_dict.get("year", 0)),
			Time.get_date_string_from_system(true),
			normalized_zip,
			candidate_records.size(),
			"zip",
			clean_color,
			"Exportação ZIP do Notion (%d registros)." % candidate_records.size()
		)
		next_snapshot.sources.append(target_source)
		next_snapshot.rebuild_index()
		added_sources = 1
	else:
		var source_changed: bool = false
		if target_source.item_count != candidate_records.size():
			target_source.item_count = candidate_records.size()
			source_changed = true
		if not clean_title.is_empty() and target_source.title != clean_title:
			target_source.title = clean_title
			source_changed = true
		if not clean_color.is_empty() and target_source.dominant_color != clean_color:
			target_source.dominant_color = clean_color
			source_changed = true
		if source_changed:
			updated_sources = 1

	for rec: Dictionary in candidate_records:
		var locator: String = str(rec.get("locator", ""))
		if locator.is_empty():
			skipped_items += 1
			continue
		if AdapterUtils.has_anchor_locator(next_snapshot, target_source.id, locator):
			skipped_items += 1
			continue

		var rec_tags: Array[String] = []
		var raw_tags: Variant = rec.get("tags", [])
		if raw_tags is Array:
			rec_tags = CatalogRepository.normalize_tags(raw_tags as Array)

		var rec_meta: Dictionary = {}
		var raw_meta: Variant = rec.get("meta", {})
		if raw_meta is Dictionary:
			rec_meta = (raw_meta as Dictionary).duplicate(true)

		var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
		anchor_ids[new_anchor_id] = true
		next_snapshot.anchors.append(AnchorRecord.new(
			new_anchor_id,
			target_source.id,
			locator,
			str(rec.get("title", "Registro")),
			str(rec.get("date", "")),
			str(rec.get("note", "")),
			rec_tags,
			rec_meta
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


static func _collect_csv_entry_records(
	entry_path: String,
	text_content: String,
	out_records: Array[Dictionary],
	warnings: Array[String]
) -> void:
	var parsed_rows: Array[PackedStringArray] = AdapterUtils.parse_csv_text(text_content)
	if parsed_rows.size() < 2:
		warnings.append("CSV vazio dentro do .zip: %s" % entry_path)
		return

	var headers: PackedStringArray = parsed_rows[0]
	var data_row_count: int = 0
	for idx: int in range(1, parsed_rows.size()):
		if AdapterUtils.is_csv_row_empty(parsed_rows[idx]):
			continue
		data_row_count += 1
		if data_row_count > MAX_CSV_ROWS_PER_ENTRY:
			warnings.append(
				"CSV '%s' excedeu %d linhas; linhas restantes ignoradas." % [entry_path, MAX_CSV_ROWS_PER_ENTRY]
			)
			break

		var mapped: Dictionary = AdapterUtils.map_csv_row_to_fields(headers, parsed_rows[idx], data_row_count)
		var row_key: String = str(mapped.get("row_key", str(data_row_count)))
		var meta: Dictionary = {}
		var raw_meta: Variant = mapped.get("meta", {})
		if raw_meta is Dictionary:
			meta = (raw_meta as Dictionary).duplicate(true)
		meta["zip_entry"] = entry_path

		out_records.append({
			"locator": "zip_row:%s:%s" % [entry_path, row_key],
			"title": str(mapped.get("title", "Linha %d" % data_row_count)),
			"date": str(mapped.get("date", "")),
			"note": str(mapped.get("note", "")),
			"tags": mapped.get("tags", []),
			"meta": meta,
		})


static func _collect_markdown_entry_record(
	entry_path: String,
	text_content: String,
	out_records: Array[Dictionary]
) -> void:
	var raw_stem: String = entry_path.get_file().get_basename()
	var clean_title: String = AdapterUtils.strip_notion_hash(raw_stem)
	if clean_title.is_empty():
		clean_title = entry_path.get_file()

	var props: Dictionary = AdapterUtils.parse_markdown_properties(text_content)
	var meta: Dictionary = {}
	var raw_meta: Variant = props.get("meta", {})
	if raw_meta is Dictionary:
		meta = (raw_meta as Dictionary).duplicate(true)
	meta["zip_entry"] = entry_path

	out_records.append({
		"locator": "zip:" + entry_path,
		"title": clean_title,
		"date": str(props.get("date", "")),
		"note": "",
		"tags": props.get("tags", []),
		"meta": meta,
	})