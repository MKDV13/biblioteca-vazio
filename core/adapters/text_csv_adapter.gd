class_name TextCsvAdapter
extends RefCounted

const MAX_ROWS: int = 1000
const MAX_TEXT_BYTES: int = 4 * 1024 * 1024


static func import_text_file(
	snapshot: CatalogSnapshot,
	file_path: String,
	custom_title: String = "",
	dominant_color: String = ""
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_path: String = AdapterUtils.normalize_slashes(file_path)
	if normalized_path.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho do arquivo de texto vazio.")
	if not FileAccess.file_exists(normalized_path):
		return ImportResult.failure("FILE_NOT_FOUND", "Arquivo não encontrado: %s" % normalized_path)

	var ext: String = normalized_path.get_extension().to_lower()
	if ext != "txt" and ext != "md":
		return ImportResult.failure(
			"UNSUPPORTED_FORMAT",
			"Esperado arquivo .txt ou .md, recebido '.%s'." % ext
		)

	var file: FileAccess = FileAccess.open(normalized_path, FileAccess.READ)
	if file == null:
		return ImportResult.failure(
			"FILE_OPEN_ERROR",
			"Falha ao abrir arquivo (%s): código %d" % [normalized_path, FileAccess.get_open_error()]
		)
	if file.get_length() > MAX_TEXT_BYTES:
		file.close()
		return ImportResult.failure(
			"FILE_TOO_LARGE",
			"Arquivo excede o limite de 4 MB para leitura direta: %s" % normalized_path
		)
	var raw_text: String = file.get_as_text()
	file.close()

	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var file_name: String = normalized_path.get_file()
	var default_title: String = AdapterUtils.strip_notion_hash(file_name.get_basename())
	if default_title.is_empty():
		default_title = file_name
	var clean_title: String = custom_title.strip_edges()
	var resolved_title: String = clean_title if not clean_title.is_empty() else default_title
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)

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
			"text_doc",
			int(now_dict.get("year", 0)),
			Time.get_date_string_from_system(true),
			normalized_path,
			1,
			"file",
			clean_color,
			"Documento de texto importado (%s)." % file_name
		)
		next_snapshot.sources.append(target_source)
		next_snapshot.rebuild_index()
		added_sources = 1
	else:
		var source_changed: bool = false
		if not clean_title.is_empty() and target_source.title != clean_title:
			target_source.title = clean_title
			source_changed = true
		if not clean_color.is_empty() and target_source.dominant_color != clean_color:
			target_source.dominant_color = clean_color
			source_changed = true
		if source_changed:
			updated_sources = 1

	var locator: String = "file:" + file_name
	if AdapterUtils.has_anchor_locator(next_snapshot, target_source.id, locator, true):
		skipped_items += 1
	else:
		var date_text: String = ""
		var tags: Array[String] = []
		var meta: Dictionary = {}
		if ext == "md":
			var props: Dictionary = AdapterUtils.parse_markdown_properties(raw_text)
			date_text = str(props.get("date", ""))
			var raw_tags: Variant = props.get("tags", [])
			if raw_tags is Array:
				tags = CatalogRepository.normalize_tags(raw_tags as Array)
			var raw_meta: Variant = props.get("meta", {})
			if raw_meta is Dictionary:
				meta = (raw_meta as Dictionary).duplicate(true)

		var text_chars: int = AdapterUtils.strip_bom(raw_text).length()
		meta["text_chars"] = text_chars
		meta["estimated_pages"] = ShelfBookGroup.estimate_pages_from_text_chars(text_chars)

		var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
		anchor_ids[new_anchor_id] = true
		next_snapshot.anchors.append(AnchorRecord.new(
			new_anchor_id,
			target_source.id,
			locator,
			resolved_title,
			date_text,
			"",
			tags,
			meta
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
		[]
	)


static func import_csv_file(
	snapshot: CatalogSnapshot,
	file_path: String,
	custom_title: String = "",
	dominant_color: String = ""
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_path: String = AdapterUtils.normalize_slashes(file_path)
	if normalized_path.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho do CSV vazio.")
	if not FileAccess.file_exists(normalized_path):
		return ImportResult.failure("FILE_NOT_FOUND", "Arquivo CSV não encontrado: %s" % normalized_path)

	var file: FileAccess = FileAccess.open(normalized_path, FileAccess.READ)
	if file == null:
		return ImportResult.failure(
			"FILE_OPEN_ERROR",
			"Falha ao abrir CSV (%s): código %d" % [normalized_path, FileAccess.get_open_error()]
		)
	if file.get_length() > MAX_TEXT_BYTES:
		file.close()
		return ImportResult.failure(
			"FILE_TOO_LARGE",
			"CSV excede o limite de 4 MB para leitura direta: %s" % normalized_path
		)
	var raw_text: String = file.get_as_text()
	file.close()

	return import_csv_text(snapshot, raw_text, normalized_path, custom_title, dominant_color)


static func import_csv_text(
	snapshot: CatalogSnapshot,
	raw_text: String,
	source_path: String,
	custom_title: String = "",
	dominant_color: String = ""
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_path: String = AdapterUtils.normalize_slashes(source_path)
	if normalized_path.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho de origem do CSV vazio.")

	var parsed_rows: Array[PackedStringArray] = AdapterUtils.parse_csv_text(raw_text)
	if parsed_rows.size() < 2:
		return ImportResult.failure(
			"EMPTY_CSV",
			"CSV não possui cabeçalho e ao menos uma linha de dados: %s" % normalized_path
		)

	var headers: PackedStringArray = parsed_rows[0]
	var valid_rows: Array[PackedStringArray] = []
	for idx: int in range(1, parsed_rows.size()):
		if not AdapterUtils.is_csv_row_empty(parsed_rows[idx]):
			valid_rows.append(parsed_rows[idx])

	if valid_rows.is_empty():
		return ImportResult.failure(
			"EMPTY_CSV",
			"Todas as linhas de dados do CSV estão vazias: %s" % normalized_path
		)

	var warnings: Array[String] = []
	if valid_rows.size() > MAX_ROWS:
		warnings.append(
			"CSV contém %d linhas; importação limitada às primeiras %d." % [valid_rows.size(), MAX_ROWS]
		)
		valid_rows = valid_rows.slice(0, MAX_ROWS)

	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var file_name: String = normalized_path.get_file()
	var default_title: String = AdapterUtils.strip_notion_hash(file_name.get_basename())
	if default_title.is_empty():
		default_title = file_name
	var clean_title: String = custom_title.strip_edges()
	var resolved_title: String = clean_title if not clean_title.is_empty() else default_title
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)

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
			"csv_table",
			int(now_dict.get("year", 0)),
			Time.get_date_string_from_system(true),
			normalized_path,
			valid_rows.size(),
			"row",
			clean_color,
			"Tabela CSV importada (%d linhas)." % valid_rows.size()
		)
		next_snapshot.sources.append(target_source)
		next_snapshot.rebuild_index()
		added_sources = 1
	else:
		var source_changed: bool = false
		if target_source.item_count != valid_rows.size():
			target_source.item_count = valid_rows.size()
			source_changed = true
		if not clean_title.is_empty() and target_source.title != clean_title:
			target_source.title = clean_title
			source_changed = true
		if not clean_color.is_empty() and target_source.dominant_color != clean_color:
			target_source.dominant_color = clean_color
			source_changed = true
		if source_changed:
			updated_sources = 1

	var locator_set: Dictionary = AdapterUtils.build_anchor_locator_set(next_snapshot, true)
	var id_cursor: Dictionary = {}

	for row_idx: int in range(valid_rows.size()):
		var mapped: Dictionary = AdapterUtils.map_csv_row_to_fields(headers, valid_rows[row_idx], row_idx + 1)
		var locator: String = "row:" + str(mapped.get("row_key", str(row_idx + 1)))
		var loc_key: String = AdapterUtils.make_anchor_locator_key(target_source.id, locator)
		if locator_set.has(loc_key):
			skipped_items += 1
			continue

		var row_tags: Array[String] = []
		var raw_tags: Variant = mapped.get("tags", [])
		if raw_tags is Array:
			row_tags = CatalogRepository.normalize_tags(raw_tags as Array)

		var row_meta: Dictionary = {}
		var raw_meta: Variant = mapped.get("meta", {})
		if raw_meta is Dictionary:
			row_meta = (raw_meta as Dictionary).duplicate(true)

		var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp", id_cursor)
		anchor_ids[new_anchor_id] = true
		locator_set[loc_key] = true
		next_snapshot.anchors.append(AnchorRecord.new(
			new_anchor_id,
			target_source.id,
			locator,
			str(mapped.get("title", "Linha %d" % (row_idx + 1))),
			str(mapped.get("date", "")),
			str(mapped.get("note", "")),
			row_tags,
			row_meta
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


static func import_catalog_json(
	snapshot: CatalogSnapshot,
	file_path: String
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_path: String = AdapterUtils.normalize_slashes(file_path)
	if normalized_path.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho do JSON vazio.")

	var repo: CatalogRepository = CatalogRepository.new()
	var load_result: CatalogLoadResult = repo.load_from_path(normalized_path)
	if not load_result.ok or load_result.snapshot == null:
		return ImportResult.failure(load_result.error_code, load_result.error_message)

	var incoming: CatalogSnapshot = load_result.snapshot
	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)
	var source_by_path_key: Dictionary = {}
	for existing_src: SourceRecord in next_snapshot.sources:
		if existing_src == null:
			continue
		var existing_key: String = AdapterUtils.normalize_path_key(existing_src.path)
		if not existing_key.is_empty() and not source_by_path_key.has(existing_key):
			source_by_path_key[existing_key] = existing_src

	var source_id_map: Dictionary = {}
	var warnings: Array[String] = []

	var added_sources: int = 0
	var updated_sources: int = 0
	var added_anchors: int = 0
	var skipped_items: int = 0

	for src: SourceRecord in incoming.sources:
		if src == null:
			continue
		var norm_src_path: String = AdapterUtils.normalize_slashes(src.path)
		var path_key: String = AdapterUtils.normalize_path_key(norm_src_path)
		if source_by_path_key.has(path_key):
			var existing_by_path: SourceRecord = source_by_path_key[path_key] as SourceRecord
			source_id_map[src.id] = existing_by_path.id
			skipped_items += 1
			continue

		var target_id: String = src.id
		if source_ids.has(target_id):
			target_id = AdapterUtils.build_unique_source_id(source_ids, src.title)
		source_ids[target_id] = true
		source_id_map[src.id] = target_id

		var new_src: SourceRecord = SourceRecord.new(
			target_id,
			src.title,
			src.type,
			src.year,
			src.date,
			norm_src_path,
			src.item_count,
			src.locator_kind,
			src.dominant_color,
			src.description
		)
		next_snapshot.sources.append(new_src)
		if not path_key.is_empty():
			source_by_path_key[path_key] = new_src
		added_sources += 1

	next_snapshot.rebuild_index()

	var normal_locator_set: Dictionary = AdapterUtils.build_anchor_locator_set(next_snapshot, true)
	var postit_sig_set: Dictionary = AdapterUtils.build_postit_signature_set(next_snapshot)
	var existing_postit_ids: Dictionary = {}
	for existing_anc: AnchorRecord in next_snapshot.anchors:
		if existing_anc != null and PostitQuery.is_postit(existing_anc) and not existing_anc.id.is_empty():
			existing_postit_ids[existing_anc.id] = true
	var id_cursor: Dictionary = {}

	for anc: AnchorRecord in incoming.anchors:
		if anc == null:
			continue
		if not source_id_map.has(anc.source_id):
			warnings.append("Anchor '%s' ignorado por source_id não mapeado: '%s'." % [anc.id, anc.source_id])
			skipped_items += 1
			continue

		var mapped_source_id: String = str(source_id_map[anc.source_id])
		if PostitQuery.is_postit(anc):
			var sig: String = AdapterUtils.make_postit_signature(mapped_source_id, anc)
			if (not anc.id.is_empty() and existing_postit_ids.has(anc.id)) or postit_sig_set.has(sig):
				skipped_items += 1
				continue

			var postit_id: String = anc.id
			if postit_id.is_empty() or anchor_ids.has(postit_id):
				postit_id = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_postit", id_cursor)
			anchor_ids[postit_id] = true
			existing_postit_ids[postit_id] = true
			postit_sig_set[sig] = true

			next_snapshot.anchors.append(AnchorRecord.new(
				postit_id,
				mapped_source_id,
				anc.locator,
				anc.title,
				anc.date,
				anc.note,
				CatalogRepository.normalize_tags(anc.tags),
				anc.meta
			))
			added_anchors += 1
			continue

		var loc_key: String = AdapterUtils.make_anchor_locator_key(mapped_source_id, anc.locator)
		if normal_locator_set.has(loc_key):
			skipped_items += 1
			continue

		var target_anchor_id: String = anc.id
		if target_anchor_id.is_empty() or anchor_ids.has(target_anchor_id):
			target_anchor_id = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp", id_cursor)
		anchor_ids[target_anchor_id] = true
		normal_locator_set[loc_key] = true

		next_snapshot.anchors.append(AnchorRecord.new(
			target_anchor_id,
			mapped_source_id,
			anc.locator,
			anc.title,
			anc.date,
			anc.note,
			CatalogRepository.normalize_tags(anc.tags),
			anc.meta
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