class_name FolderMediaAdapter
extends RefCounted

const MAX_FILES: int = 500
const GENERAL_SHELF_ROW_NAME: String = "Geral"

const SUPPORTED_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp", "txt", "md"]
const TEXT_VOLUME_EXTENSIONS: Array[String] = ["txt", "md"]
const OFFICE_PDF_EXTENSIONS: Array[String] = ["pdf", "docx", "xlsx", "xlsm", "pptx"]
const LEGACY_OFFICE_EXTENSIONS: Array[String] = ["doc", "xls", "ppt"]

const IGNORED_DIR_NAMES: Array[String] = [
	".git",
	".hg",
	".svn",
	".vscode",
	".idea",
	".venv",
	"venv",
	"__pycache__",
	"node_modules",
	"$recycle.bin",
	"system volume information",
]

const IGNORED_FILE_NAMES: Array[String] = [
	".ds_store",
	"thumbs.db",
	"desktop.ini",
]


static func import_folder(
	snapshot: CatalogSnapshot,
	folder_path: String,
	custom_title: String = "",
	dominant_color: String = "",
	recursive: bool = false
) -> ImportResult:
	if snapshot == null:
		return ImportResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var normalized_folder: String = AdapterUtils.normalize_slashes(folder_path)
	if normalized_folder.is_empty():
		return ImportResult.failure("EMPTY_PATH", "Caminho da pasta vazio.")

	var fs_folder: String = AdapterUtils.to_filesystem_path(normalized_folder)
	if not DirAccess.dir_exists_absolute(fs_folder):
		return ImportResult.failure(
			"FOLDER_NOT_FOUND",
			"Pasta não encontrada no disco: %s" % normalized_folder
		)

	if recursive:
		var level1_dirs: Array[String] = _list_immediate_subdirs(fs_folder)
		if not level1_dirs.is_empty():
			return _import_hierarchical_folder(
				snapshot,
				normalized_folder,
				fs_folder,
				level1_dirs,
				custom_title,
				dominant_color
			)

	return _import_flat_folder(
		snapshot,
		normalized_folder,
		fs_folder,
		custom_title,
		dominant_color
	)


static func _import_flat_folder(
	snapshot: CatalogSnapshot,
	normalized_folder: String,
	fs_folder: String,
	custom_title: String,
	dominant_color: String
) -> ImportResult:
	var warnings: Array[String] = []
	var collected_media_files: Array[String] = []
	var collected_office_files: Array[String] = []
	var collected_csv_files: Array[String] = []
	_scan_flat_directory(
		fs_folder,
		collected_media_files,
		collected_office_files,
		collected_csv_files,
		warnings
	)
	collected_media_files.sort()
	collected_office_files.sort()
	collected_csv_files.sort()

	if collected_media_files.is_empty() and collected_office_files.is_empty() and collected_csv_files.is_empty():
		return ImportResult.failure(
			"EMPTY_FOLDER",
			"Nenhum arquivo suportado (.png, .jpg, .jpeg, .webp, .txt, .md, .csv, .pdf, .docx, .xlsx, .xlsm, .pptx) encontrado em: %s" % normalized_folder,
			warnings
		)

	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var folder_name: String = normalized_folder.get_file()
	if folder_name.is_empty():
		folder_name = "pasta_importada"
	var clean_title: String = custom_title.strip_edges()
	var resolved_title: String = clean_title if not clean_title.is_empty() else folder_name
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)
	var folder_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(folder_name, 32))

	var now_dict: Dictionary = Time.get_datetime_dict_from_system(true)
	var current_year: int = int(now_dict.get("year", 0))
	var current_date: String = Time.get_date_string_from_system(true)

	var added_sources: int = 0
	var updated_sources: int = 0
	var added_anchors: int = 0
	var skipped_items: int = 0
	var total_anchors_seen: int = 0

	# Bloco 1: mídia direta (.png, .jpg, .jpeg, .webp, .txt, .md)
	if not collected_media_files.is_empty():
		var total_found: int = collected_media_files.size()
		if total_found > MAX_FILES:
			warnings.append(
				"Pasta contém %d arquivos suportados; importação limitada aos primeiros %d." % [total_found, MAX_FILES]
			)
			collected_media_files = collected_media_files.slice(0, MAX_FILES)

		var target_source: SourceRecord = AdapterUtils.find_source_by_path(next_snapshot, normalized_folder)
		if target_source == null:
			var new_source_id: String = AdapterUtils.build_unique_source_id(source_ids, resolved_title)
			source_ids[new_source_id] = true
			target_source = SourceRecord.new(
				new_source_id,
				resolved_title,
				"image_folder",
				current_year,
				current_date,
				normalized_folder,
				collected_media_files.size(),
				"file",
				clean_color,
				"Pasta local importada (%d arquivos suportados)." % collected_media_files.size()
			)
			next_snapshot.sources.append(target_source)
			next_snapshot.rebuild_index()
			added_sources += 1
		else:
			var source_changed: bool = false
			if target_source.item_count != collected_media_files.size():
				target_source.item_count = collected_media_files.size()
				source_changed = true
			if not clean_title.is_empty() and target_source.title != clean_title:
				target_source.title = clean_title
				source_changed = true
			if not clean_color.is_empty() and target_source.dominant_color != clean_color:
				target_source.dominant_color = clean_color
				source_changed = true
			if source_changed:
				updated_sources += 1

		var base_tags: Array[String] = []
		if not folder_tag.is_empty():
			base_tags.append(folder_tag)

		for rel_path: String in collected_media_files:
			total_anchors_seen += 1
			var locator: String = "file:" + rel_path
			if AdapterUtils.has_anchor_locator(next_snapshot, target_source.id, locator, true):
				skipped_items += 1
				continue

			var file_name: String = rel_path.get_file()
			var item_title: String = file_name.get_basename()
			if item_title.is_empty():
				item_title = file_name

			var item_meta: Dictionary = {}
			var ext: String = file_name.get_extension().to_lower()
			if TEXT_VOLUME_EXTENSIONS.has(ext):
				_attach_text_volume_meta(item_meta, AdapterUtils.measure_text_file_chars(normalized_folder.path_join(rel_path)))

			var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
			anchor_ids[new_anchor_id] = true
			next_snapshot.anchors.append(AnchorRecord.new(
				new_anchor_id,
				target_source.id,
				locator,
				item_title,
				"",
				"",
				base_tags,
				item_meta
			))
			added_anchors += 1

	# Bloco 2: documentos PDF/Office em pasta rasa (sem exigir imagens ou subpastas)
	if not collected_office_files.is_empty():
		var batch_paths: Array[String] = []
		var seen_batch_paths: Dictionary = {}
		for fname: String in collected_office_files:
			_register_batch_path(normalized_folder.path_join(fname), batch_paths, seen_batch_paths)

		var batch_map: Dictionary = {}
		var batch_payload: Dictionary = SidecarRunner.inspect_batch(batch_paths)
		if bool(batch_payload.get("ok", false)):
			var raw_results_var: Variant = batch_payload.get("results", [])
			if raw_results_var is Array:
				var raw_results: Array = raw_results_var as Array
				var count: int = mini(batch_paths.size(), raw_results.size())
				for idx: int in range(count):
					if raw_results[idx] is Dictionary:
						batch_map[batch_paths[idx]] = raw_results[idx] as Dictionary
		else:
			warnings.append(
				"Inspeção em lote de documentos falhou (%s): %s" % [
					str(batch_payload.get("error_code", "SIDECAR_ERROR")),
					str(batch_payload.get("error_message", "Erro desconhecido.")),
				]
			)

		var is_single_doc: bool = (
			collected_media_files.is_empty()
			and collected_csv_files.is_empty()
			and collected_office_files.size() == 1
		)

		for fname: String in collected_office_files:
			var ext: String = fname.get_extension().to_lower()
			var doc_norm_path: String = normalized_folder.path_join(fname)
			var doc_res: Dictionary = batch_map.get(doc_norm_path, {}) as Dictionary
			if doc_res.is_empty() or not bool(doc_res.get("ok", false)):
				warnings.append(
					"Documento ignorado '%s' (%s): %s" % [
						fname,
						str(doc_res.get("error_code", "SIDECAR_ERROR")),
						str(doc_res.get("error_message", "Sem resultado do sidecar.")),
					]
				)
				continue

			_append_batch_warnings(doc_res, warnings)
			var meta_info: Dictionary = _resolve_office_source_meta(ext)
			var doc_source_type: String = str(meta_info["source_type"])
			var doc_locator_kind: String = str(meta_info["locator_kind"])
			var doc_title: String = (
				clean_title
				if (is_single_doc and not clean_title.is_empty())
				else _clean_file_title(fname, ext)
			)

			var planned_anchors: Array[Dictionary] = []
			var doc_description: String = ""
			if ext == "pdf":
				var page_count: int = maxi(int(doc_res.get("page_count", doc_res.get("item_count", 0))), 0)
				if page_count <= 0:
					warnings.append("PDF sem páginas em '%s'." % fname)
					continue
				doc_description = "Pasta: %s · PDF (%d páginas)" % [folder_name, page_count]
				for page_num: int in range(1, page_count + 1):
					planned_anchors.append({
						"locator": "page:%d" % page_num,
						"title": "Página %d" % page_num,
						"tags": _combine_tags([folder_tag, "pdf"]),
						"note": "",
						"meta": {
							"page": page_num,
							"total_pages": page_count,
						},
					})
			else:
				var raw_items_var: Variant = doc_res.get("items", [])
				if not (raw_items_var is Array) or (raw_items_var as Array).is_empty():
					warnings.append("Documento '%s' sem itens extraíveis." % fname)
					continue
				var raw_items: Array = raw_items_var as Array
				doc_description = "Pasta: %s · %s (%d itens)" % [folder_name, ext.to_upper(), raw_items.size()]
				for item_var: Variant in raw_items:
					if not (item_var is Dictionary):
						continue
					var item_dict: Dictionary = item_var as Dictionary
					var item_loc: String = str(item_dict.get("locator", "")).strip_edges()
					if item_loc.is_empty():
						continue
					var item_title: String = str(item_dict.get("title", item_loc)).strip_edges()
					var item_tags: Array[String] = _combine_tags([folder_tag, str(doc_res.get("format", ext))])
					var item_meta: Dictionary = {}
					var raw_meta: Variant = item_dict.get("meta", {})
					if raw_meta is Dictionary:
						item_meta = (raw_meta as Dictionary).duplicate(true)
					if ext == "docx":
						var docx_chars: int = AdapterUtils.resolve_docx_section_text_chars(
							item_meta,
							doc_norm_path,
							raw_items.size()
						)
						_attach_text_volume_meta(item_meta, docx_chars)
					planned_anchors.append({
						"locator": item_loc,
						"title": item_title,
						"tags": item_tags,
						"note": str(item_dict.get("preview", "")).strip_edges(),
						"meta": item_meta,
					})

			if planned_anchors.is_empty():
				continue

			if planned_anchors.size() > MAX_FILES:
				warnings.append(
					"Documento '%s' excede %d itens; limitado aos primeiros %d." % [doc_title, MAX_FILES, MAX_FILES]
				)
				planned_anchors = planned_anchors.slice(0, MAX_FILES)

			var doc_source: SourceRecord = AdapterUtils.find_source_by_path(next_snapshot, doc_norm_path)
			if doc_source == null:
				var doc_source_id: String = AdapterUtils.build_unique_source_id(source_ids, doc_title)
				source_ids[doc_source_id] = true
				doc_source = SourceRecord.new(
					doc_source_id,
					doc_title,
					doc_source_type,
					current_year,
					current_date,
					doc_norm_path,
					planned_anchors.size(),
					doc_locator_kind,
					clean_color,
					doc_description
				)
				next_snapshot.sources.append(doc_source)
				next_snapshot.rebuild_index()
				added_sources += 1
			else:
				var doc_changed: bool = false
				if doc_source.item_count != planned_anchors.size():
					doc_source.item_count = planned_anchors.size()
					doc_changed = true
				if is_single_doc and not clean_title.is_empty() and doc_source.title != clean_title:
					doc_source.title = clean_title
					doc_changed = true
				if not clean_color.is_empty() and doc_source.dominant_color != clean_color:
					doc_source.dominant_color = clean_color
					doc_changed = true
				if doc_changed:
					updated_sources += 1

			for anc_plan: Dictionary in planned_anchors:
				total_anchors_seen += 1
				var anc_locator: String = str(anc_plan["locator"])
				if AdapterUtils.has_anchor_locator(next_snapshot, doc_source.id, anc_locator, true):
					skipped_items += 1
					continue
				var new_anc_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
				anchor_ids[new_anc_id] = true
				var typed_tags: Array[String] = []
				for t_var: Variant in (anc_plan["tags"] as Array):
					typed_tags.append(str(t_var))
				next_snapshot.anchors.append(AnchorRecord.new(
					new_anc_id,
					doc_source.id,
					anc_locator,
					str(anc_plan["title"]),
					"",
					str(anc_plan["note"]),
					typed_tags,
					(anc_plan["meta"] as Dictionary).duplicate(true)
				))
				added_anchors += 1

	# Bloco 3: tabelas CSV em pasta rasa
	if not collected_csv_files.is_empty():
		for fname: String in collected_csv_files:
			var csv_norm_path: String = normalized_folder.path_join(fname)
			var csv_res: ImportResult = TextCsvAdapter.import_csv_file(next_snapshot, csv_norm_path, "", clean_color)
			for w_text: String in csv_res.warnings:
				warnings.append(w_text)
			if csv_res.ok and csv_res.snapshot != null:
				next_snapshot = csv_res.snapshot
				added_sources += csv_res.added_sources
				updated_sources += csv_res.updated_sources
				added_anchors += csv_res.added_anchors
				skipped_items += csv_res.skipped_items
				total_anchors_seen += csv_res.added_anchors + csv_res.skipped_items
				source_ids = AdapterUtils.collect_source_ids(next_snapshot)
				anchor_ids = AdapterUtils.collect_anchor_ids(next_snapshot)
			else:
				warnings.append("CSV ignorado '%s' (%s): %s" % [fname, csv_res.error_code, csv_res.error_message])

	if total_anchors_seen == 0 and added_anchors == 0 and skipped_items == 0:
		return ImportResult.failure(
			"EMPTY_FOLDER",
			"Nenhum item importável encontrado em: %s" % normalized_folder,
			warnings
		)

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


static func _import_hierarchical_folder(
	snapshot: CatalogSnapshot,
	normalized_folder: String,
	fs_folder: String,
	level1_dirs: Array[String],
	custom_title: String,
	dominant_color: String
) -> ImportResult:
	var warnings: Array[String] = []
	var folder_name: String = normalized_folder.get_file()
	if folder_name.is_empty():
		folder_name = "pasta_importada"
	var clean_custom_title: String = custom_title.strip_edges()
	var collection_title: String = clean_custom_title if not clean_custom_title.is_empty() else folder_name
	var shelf_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(collection_title, 48))
	var collection_key: String = shelf_tag if not shelf_tag.is_empty() else "estante"
	var clean_color: String = AdapterUtils.sanitize_hex_color(dominant_color)

	# Monta lista ordenada de prateleiras (subpastas nível 1 + "Geral" se houver arquivos soltos na raiz)
	var row_specs: Array[Dictionary] = []
	for idx: int in range(level1_dirs.size()):
		var row_name: String = level1_dirs[idx]
		row_specs.append({
			"row_name": row_name,
			"row_index": idx,
			"norm_dir": normalized_folder.path_join(row_name),
			"fs_dir": fs_folder.path_join(row_name),
			"is_virtual_root": false,
		})

	var root_files: Array[String] = _list_immediate_files(fs_folder)
	if not root_files.is_empty():
		row_specs.append({
			"row_name": GENERAL_SHELF_ROW_NAME,
			"row_index": row_specs.size(),
			"norm_dir": normalized_folder,
			"fs_dir": fs_folder,
			"is_virtual_root": true,
		})

	# Fase 1: varredura pura no disco coletando planos de livros e caminhos para 1 única chamada batch no sidecar
	var book_plans: Array[Dictionary] = []
	var batch_paths: Array[String] = []
	var seen_batch_paths: Dictionary = {}

	for row_spec: Dictionary in row_specs:
		var row_name: String = str(row_spec["row_name"])
		var row_index: int = int(row_spec["row_index"])
		var row_norm_dir: String = str(row_spec["norm_dir"])
		var row_fs_dir: String = str(row_spec["fs_dir"])
		var is_virtual_root: bool = bool(row_spec["is_virtual_root"])

		var row_files: Array[String] = _list_immediate_files(row_fs_dir)
		var loose_media_files: Array[String] = []

		for fname: String in row_files:
			var ext: String = fname.get_extension().to_lower()
			if LEGACY_OFFICE_EXTENSIONS.has(ext):
				warnings.append(
					"Arquivo legado ignorado em '%s': %s (converta para formato moderno)." % [row_name, fname]
				)
				continue

			if OFFICE_PDF_EXTENSIONS.has(ext):
				var doc_norm_path: String = row_norm_dir.path_join(fname)
				_register_batch_path(doc_norm_path, batch_paths, seen_batch_paths)
				book_plans.append({
					"kind": "standalone_doc",
					"row_name": row_name,
					"row_index": row_index,
					"source_path": doc_norm_path,
					"title": _clean_file_title(fname, ext),
					"ext": ext,
					"file_name": fname,
				})
			elif SUPPORTED_EXTENSIONS.has(ext):
				loose_media_files.append(fname)

		if not is_virtual_root:
			var level2_dirs: Array[String] = _list_immediate_subdirs(row_fs_dir)
			for sub_name: String in level2_dirs:
				var album_norm_dir: String = row_norm_dir.path_join(sub_name)
				var album_fs_dir: String = row_fs_dir.path_join(sub_name)
				var album_entries: Array[Dictionary] = []
				_scan_album_recursive(
					album_fs_dir,
					album_norm_dir,
					"",
					[],
					album_entries,
					batch_paths,
					seen_batch_paths,
					warnings
				)
				if not album_entries.is_empty():
					book_plans.append({
						"kind": "album_dir",
						"row_name": row_name,
						"row_index": row_index,
						"source_path": album_norm_dir,
						"title": sub_name,
						"entries": album_entries,
					})

		if not loose_media_files.is_empty():
			loose_media_files.sort()
			book_plans.append({
				"kind": "loose_media",
				"row_name": row_name,
				"row_index": row_index,
				"source_path": row_norm_dir,
				"title": "%s — Anexos" % row_name,
				"files": loose_media_files,
			})

	if book_plans.is_empty():
		return ImportResult.failure(
			"EMPTY_FOLDER",
			"Nenhum arquivo suportado encontrado na pasta-estante: %s" % normalized_folder
		)

	# Fase 2: inspeção em lote no sidecar Python (no máximo 1 chamada por importação de pasta)
	var batch_map: Dictionary = {}
	if not batch_paths.is_empty():
		var batch_payload: Dictionary = SidecarRunner.inspect_batch(batch_paths)
		if bool(batch_payload.get("ok", false)):
			var raw_results_var: Variant = batch_payload.get("results", [])
			if raw_results_var is Array:
				var raw_results: Array = raw_results_var as Array
				var count: int = mini(batch_paths.size(), raw_results.size())
				for idx: int in range(count):
					if raw_results[idx] is Dictionary:
						batch_map[batch_paths[idx]] = raw_results[idx] as Dictionary
		else:
			warnings.append(
				"Inspeção em lote de documentos falhou (%s): %s" % [
					str(batch_payload.get("error_code", "SIDECAR_ERROR")),
					str(batch_payload.get("error_message", "Erro desconhecido.")),
				]
			)

	# Fase 3: materialização idempotente no snapshot clonado
	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	var source_ids: Dictionary = AdapterUtils.collect_source_ids(next_snapshot)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var now_dict: Dictionary = Time.get_datetime_dict_from_system(true)
	var current_year: int = int(now_dict.get("year", 0))
	var current_date: String = Time.get_date_string_from_system(true)

	var added_sources: int = 0
	var updated_sources: int = 0
	var added_anchors: int = 0
	var skipped_items: int = 0
	var total_anchors_seen: int = 0

	for plan: Dictionary in book_plans:
		var kind: String = str(plan["kind"])
		var row_name: String = str(plan["row_name"])
		var row_index: int = int(plan["row_index"])
		var source_path: String = str(plan["source_path"])
		var book_title: String = str(plan["title"])
		var row_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(row_name, 32))

		var planned_anchors: Array[Dictionary] = []
		var source_type: String = "image_folder"
		var locator_kind: String = "file"
		var description: String = "Estante: %s · Prateleira: %s" % [collection_title, row_name]

		if kind == "standalone_doc":
			var ext: String = str(plan["ext"])
			var meta_info: Dictionary = _resolve_office_source_meta(ext)
			source_type = str(meta_info["source_type"])
			locator_kind = str(meta_info["locator_kind"])
			var doc_res: Dictionary = batch_map.get(source_path, {}) as Dictionary
			if doc_res.is_empty() or not bool(doc_res.get("ok", false)):
				warnings.append(
					"Documento ignorado '%s' (%s): %s" % [
						str(plan["file_name"]),
						str(doc_res.get("error_code", "SIDECAR_ERROR")),
						str(doc_res.get("error_message", "Sem resultado do sidecar.")),
					]
				)
				continue

			_append_batch_warnings(doc_res, warnings)
			if ext == "pdf":
				var page_count: int = maxi(int(doc_res.get("page_count", doc_res.get("item_count", 0))), 0)
				if page_count <= 0:
					warnings.append("PDF sem páginas em '%s'." % str(plan["file_name"]))
					continue
				description = "Estante: %s · Prateleira: %s · PDF (%d páginas)" % [collection_title, row_name, page_count]
				for page_num: int in range(1, page_count + 1):
					planned_anchors.append({
						"locator": "page:%d" % page_num,
						"title": "Página %d" % page_num,
						"tags": _combine_tags([shelf_tag, row_tag, "pdf"]),
						"note": "",
						"meta": {
							"shelf_collection": collection_key,
							"shelf_collection_title": collection_title,
							"shelf_row": row_name,
							"shelf_row_index": row_index,
							"chapter_path": [],
							"page": page_num,
							"total_pages": page_count,
						},
					})
			else:
				var raw_items_var: Variant = doc_res.get("items", [])
				if not (raw_items_var is Array) or (raw_items_var as Array).is_empty():
					warnings.append("Documento '%s' sem itens extraíveis." % str(plan["file_name"]))
					continue
				var raw_items: Array = raw_items_var as Array
				description = "Estante: %s · Prateleira: %s · %s (%d itens)" % [collection_title, row_name, ext.to_upper(), raw_items.size()]
				for item_var: Variant in raw_items:
					if not (item_var is Dictionary):
						continue
					var item_dict: Dictionary = item_var as Dictionary
					var item_loc: String = str(item_dict.get("locator", "")).strip_edges()
					if item_loc.is_empty():
						continue
					var item_title: String = str(item_dict.get("title", item_loc)).strip_edges()
					var item_tags: Array[String] = _combine_tags([shelf_tag, row_tag, str(doc_res.get("format", ext))])
					var item_meta: Dictionary = {}
					var raw_meta: Variant = item_dict.get("meta", {})
					if raw_meta is Dictionary:
						item_meta = (raw_meta as Dictionary).duplicate(true)
					item_meta["shelf_collection"] = collection_key
					item_meta["shelf_collection_title"] = collection_title
					item_meta["shelf_row"] = row_name
					item_meta["shelf_row_index"] = row_index
					item_meta["chapter_path"] = []
					if ext == "docx":
						var docx_chars: int = AdapterUtils.resolve_docx_section_text_chars(
							item_meta,
							source_path,
							raw_items.size()
						)
						_attach_text_volume_meta(item_meta, docx_chars)
					planned_anchors.append({
						"locator": item_loc,
						"title": item_title,
						"tags": item_tags,
						"note": str(item_dict.get("preview", "")).strip_edges(),
						"meta": item_meta,
					})

		elif kind == "loose_media":
			var files_list: Array = plan["files"] as Array
			description = "Estante: %s · Prateleira: %s · Anexos soltos (%d arquivos)" % [collection_title, row_name, files_list.size()]
			for fname_var: Variant in files_list:
				var fname: String = str(fname_var)
				var ext: String = fname.get_extension().to_lower()
				var loose_meta: Dictionary = {
					"shelf_collection": collection_key,
					"shelf_collection_title": collection_title,
					"shelf_row": row_name,
					"shelf_row_index": row_index,
					"chapter_path": [],
				}
				if TEXT_VOLUME_EXTENSIONS.has(ext):
					_attach_text_volume_meta(loose_meta, AdapterUtils.measure_text_file_chars(source_path.path_join(fname)))
				planned_anchors.append({
					"locator": "file:" + fname,
					"title": _clean_file_title(fname, ext),
					"tags": _combine_tags([shelf_tag, row_tag]),
					"note": "",
					"meta": loose_meta,
				})

		elif kind == "album_dir":
			var entries: Array = plan["entries"] as Array
			var book_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(book_title, 32))
			for entry_var: Variant in entries:
				if not (entry_var is Dictionary):
					continue
				var entry: Dictionary = entry_var as Dictionary
				var entry_kind: String = str(entry["kind"])
				var rel_path: String = str(entry["rel_path"])
				var chapter_path: Array = (entry["chapter_path"] as Array).duplicate()
				var fname: String = str(entry["file_name"])
				var ext: String = str(entry["ext"])

				if entry_kind == "direct_media":
					var direct_meta: Dictionary = {
						"shelf_collection": collection_key,
						"shelf_collection_title": collection_title,
						"shelf_row": row_name,
						"shelf_row_index": row_index,
						"chapter_path": chapter_path,
					}
					if TEXT_VOLUME_EXTENSIONS.has(ext):
						_attach_text_volume_meta(direct_meta, AdapterUtils.measure_text_file_chars(source_path.path_join(rel_path)))
					planned_anchors.append({
						"locator": "file:" + rel_path,
						"title": _clean_file_title(fname, ext),
						"tags": _combine_tags([shelf_tag, row_tag, book_tag]),
						"note": "",
						"meta": direct_meta,
					})
				elif entry_kind == "embedded_doc":
					var full_doc_path: String = str(entry["full_norm_path"])
					var doc_res: Dictionary = batch_map.get(full_doc_path, {}) as Dictionary
					if doc_res.is_empty() or not bool(doc_res.get("ok", false)):
						warnings.append(
							"Documento em álbum ignorado '%s' (%s): %s" % [
								rel_path,
								str(doc_res.get("error_code", "SIDECAR_ERROR")),
								str(doc_res.get("error_message", "Sem resultado do sidecar.")),
							]
						)
						continue

					_append_batch_warnings(doc_res, warnings)
					var doc_title: String = _clean_file_title(fname, ext)
					if ext == "pdf":
						var page_count: int = maxi(int(doc_res.get("page_count", doc_res.get("item_count", 0))), 0)
						for page_num: int in range(1, page_count + 1):
							planned_anchors.append({
								"locator": "file:%s#page=%d" % [rel_path, page_num],
								"title": "%s — Página %d" % [doc_title, page_num],
								"tags": _combine_tags([shelf_tag, row_tag, book_tag, "pdf"]),
								"note": "",
								"meta": {
									"shelf_collection": collection_key,
									"shelf_collection_title": collection_title,
									"shelf_row": row_name,
									"shelf_row_index": row_index,
									"chapter_path": chapter_path.duplicate(),
									"page": page_num,
									"total_pages": page_count,
								},
							})
					else:
						var raw_items_var: Variant = doc_res.get("items", [])
						if raw_items_var is Array:
							var raw_items_arr: Array = raw_items_var as Array
							for item_var: Variant in raw_items_arr:
								if not (item_var is Dictionary):
									continue
								var item_dict: Dictionary = item_var as Dictionary
								var raw_sub_loc: String = str(item_dict.get("locator", "")).strip_edges()
								var composite_loc: String = _compose_file_sub_locator(rel_path, raw_sub_loc)
								if composite_loc.is_empty():
									continue
								var sub_title: String = str(item_dict.get("title", raw_sub_loc)).strip_edges()
								var item_meta: Dictionary = {}
								var raw_meta: Variant = item_dict.get("meta", {})
								if raw_meta is Dictionary:
									item_meta = (raw_meta as Dictionary).duplicate(true)
								item_meta["shelf_collection"] = collection_key
								item_meta["shelf_collection_title"] = collection_title
								item_meta["shelf_row"] = row_name
								item_meta["shelf_row_index"] = row_index
								item_meta["chapter_path"] = chapter_path.duplicate()
								if ext == "docx":
									var emb_chars: int = AdapterUtils.resolve_docx_section_text_chars(
										item_meta,
										full_doc_path,
										raw_items_arr.size()
									)
									_attach_text_volume_meta(item_meta, emb_chars)
								planned_anchors.append({
									"locator": composite_loc,
									"title": "%s — %s" % [doc_title, sub_title],
									"tags": _combine_tags([shelf_tag, row_tag, book_tag, str(doc_res.get("format", ext))]),
									"note": str(item_dict.get("preview", "")).strip_edges(),
									"meta": item_meta,
								})
			description = "Estante: %s · Prateleira: %s · Álbum (%d itens)" % [collection_title, row_name, planned_anchors.size()]

		if planned_anchors.is_empty():
			continue

		if planned_anchors.size() > MAX_FILES:
			warnings.append(
				"Livro '%s' excede %d itens; limitado aos primeiros %d." % [book_title, MAX_FILES, MAX_FILES]
			)
			planned_anchors = planned_anchors.slice(0, MAX_FILES)

		var target_source: SourceRecord = AdapterUtils.find_source_by_path(next_snapshot, source_path)
		if target_source == null:
			var new_source_id: String = AdapterUtils.build_unique_source_id(source_ids, book_title)
			source_ids[new_source_id] = true
			target_source = SourceRecord.new(
				new_source_id,
				book_title,
				source_type,
				current_year,
				current_date,
				source_path,
				planned_anchors.size(),
				locator_kind,
				clean_color,
				description
			)
			next_snapshot.sources.append(target_source)
			next_snapshot.rebuild_index()
			added_sources += 1
		else:
			var source_changed: bool = false
			if target_source.item_count != planned_anchors.size():
				target_source.item_count = planned_anchors.size()
				source_changed = true
			if not clean_color.is_empty() and target_source.dominant_color != clean_color:
				target_source.dominant_color = clean_color
				source_changed = true
			if source_changed:
				updated_sources += 1

		for anc_plan: Dictionary in planned_anchors:
			total_anchors_seen += 1
			var anc_locator: String = str(anc_plan["locator"])
			if AdapterUtils.has_anchor_locator(next_snapshot, target_source.id, anc_locator, true):
				skipped_items += 1
				continue

			var new_anchor_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
			anchor_ids[new_anchor_id] = true
			var typed_tags: Array[String] = []
			for t_var: Variant in (anc_plan["tags"] as Array):
				typed_tags.append(str(t_var))

			next_snapshot.anchors.append(AnchorRecord.new(
				new_anchor_id,
				target_source.id,
				anc_locator,
				str(anc_plan["title"]),
				"",
				str(anc_plan["note"]),
				typed_tags,
				(anc_plan["meta"] as Dictionary).duplicate(true)
			))
			added_anchors += 1

	if total_anchors_seen == 0:
		return ImportResult.failure(
			"EMPTY_FOLDER",
			"Nenhum item importável encontrado na pasta-estante: %s" % normalized_folder
		)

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


static func _attach_text_volume_meta(meta: Dictionary, char_count: int) -> void:
	var safe_chars: int = maxi(char_count, 0)
	meta["text_chars"] = safe_chars
	meta["estimated_pages"] = ShelfBookGroup.estimate_pages_from_text_chars(safe_chars)


static func _scan_flat_directory(
	abs_dir_path: String,
	out_media_files: Array[String],
	out_office_files: Array[String],
	out_csv_files: Array[String],
	warnings: Array[String]
) -> void:
	var dir: DirAccess = DirAccess.open(abs_dir_path)
	if dir == null:
		return

	dir.include_hidden = false
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		return

	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if dir.current_is_dir():
			continue
		if _is_ignored_file_name(entry):
			continue
		var ext: String = entry.get_extension().to_lower()
		if LEGACY_OFFICE_EXTENSIONS.has(ext):
			warnings.append("Arquivo legado ignorado: %s (converta para formato moderno)." % entry)
		elif SUPPORTED_EXTENSIONS.has(ext):
			out_media_files.append(entry)
		elif OFFICE_PDF_EXTENSIONS.has(ext):
			out_office_files.append(entry)
		elif ext == "csv":
			out_csv_files.append(entry)

	dir.list_dir_end()


static func _list_immediate_subdirs(abs_dir_path: String) -> Array[String]:
	var subdirs: Array[String] = []
	var dir: DirAccess = DirAccess.open(abs_dir_path)
	if dir == null:
		return subdirs

	dir.include_hidden = false
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		return subdirs

	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if dir.current_is_dir() and not _is_ignored_dir_name(entry):
			subdirs.append(entry)

	dir.list_dir_end()
	subdirs.sort()
	return subdirs


static func _list_immediate_files(abs_dir_path: String) -> Array[String]:
	var files: Array[String] = []
	var dir: DirAccess = DirAccess.open(abs_dir_path)
	if dir == null:
		return files

	dir.include_hidden = false
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		return files

	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if not dir.current_is_dir() and not _is_ignored_file_name(entry):
			files.append(entry)

	dir.list_dir_end()
	files.sort()
	return files


static func _scan_album_recursive(
	abs_dir_path: String,
	norm_dir_path: String,
	rel_prefix: String,
	chapter_segments: Array[String],
	out_entries: Array[Dictionary],
	batch_paths: Array[String],
	seen_batch_paths: Dictionary,
	warnings: Array[String]
) -> void:
	var files: Array[String] = _list_immediate_files(abs_dir_path)
	for fname: String in files:
		var ext: String = fname.get_extension().to_lower()
		var rel_path: String = fname if rel_prefix.is_empty() else "%s/%s" % [rel_prefix, fname]
		if LEGACY_OFFICE_EXTENSIONS.has(ext):
			warnings.append("Arquivo legado ignorado no álbum: %s (converta para formato moderno)." % rel_path)
			continue

		if OFFICE_PDF_EXTENSIONS.has(ext):
			var full_norm_path: String = norm_dir_path.path_join(fname)
			_register_batch_path(full_norm_path, batch_paths, seen_batch_paths)
			out_entries.append({
				"kind": "embedded_doc",
				"rel_path": rel_path,
				"full_norm_path": full_norm_path,
				"file_name": fname,
				"ext": ext,
				"chapter_path": chapter_segments.duplicate(),
			})
		elif SUPPORTED_EXTENSIONS.has(ext):
			out_entries.append({
				"kind": "direct_media",
				"rel_path": rel_path,
				"file_name": fname,
				"ext": ext,
				"chapter_path": chapter_segments.duplicate(),
			})

	var subdirs: Array[String] = _list_immediate_subdirs(abs_dir_path)
	for sub_name: String in subdirs:
		var next_abs: String = abs_dir_path.path_join(sub_name)
		var next_norm: String = norm_dir_path.path_join(sub_name)
		var next_rel: String = sub_name if rel_prefix.is_empty() else "%s/%s" % [rel_prefix, sub_name]
		var next_chapters: Array[String] = chapter_segments.duplicate()
		next_chapters.append(sub_name)
		_scan_album_recursive(
			next_abs,
			next_norm,
			next_rel,
			next_chapters,
			out_entries,
			batch_paths,
			seen_batch_paths,
			warnings
		)


static func _register_batch_path(
	norm_path: String,
	batch_paths: Array[String],
	seen_batch_paths: Dictionary
) -> void:
	if not seen_batch_paths.has(norm_path):
		seen_batch_paths[norm_path] = true
		batch_paths.append(norm_path)


static func _is_ignored_dir_name(dir_name: String) -> bool:
	var lowered: String = dir_name.strip_edges().to_lower()
	if lowered.is_empty() or lowered.begins_with("."):
		return true
	return IGNORED_DIR_NAMES.has(lowered)


static func _is_ignored_file_name(file_name: String) -> bool:
	var lowered: String = file_name.strip_edges().to_lower()
	if lowered.is_empty() or lowered.begins_with(".") or lowered.begins_with("~$"):
		return true
	return IGNORED_FILE_NAMES.has(lowered)


static func _clean_file_title(file_name: String, ext: String) -> String:
	var title: String = file_name
	var suffix: String = "." + ext.to_lower()
	if not ext.is_empty():
		while title.to_lower().ends_with(suffix) and title.length() > suffix.length():
			title = title.substr(0, title.length() - suffix.length())
	title = title.strip_edges()
	return title if not title.is_empty() else file_name


static func _resolve_office_source_meta(ext: String) -> Dictionary:
	if ext == "pdf":
		return {"source_type": "pdf_doc", "locator_kind": "page"}
	if ext == "docx":
		return {"source_type": "docx_doc", "locator_kind": "section"}
	if ext == "xlsx" or ext == "xlsm":
		return {"source_type": "xlsx_workbook", "locator_kind": "sheet"}
	if ext == "pptx":
		return {"source_type": "pptx_deck", "locator_kind": "slide"}
	return {"source_type": "text_doc", "locator_kind": "file"}


static func _compose_file_sub_locator(rel_path: String, raw_sub_loc: String) -> String:
	if raw_sub_loc.begins_with("page:"):
		return "file:%s#page=%s" % [rel_path, raw_sub_loc.substr(5).strip_edges()]
	if raw_sub_loc.begins_with("section:"):
		return "file:%s#section=%s" % [rel_path, raw_sub_loc.substr(8).strip_edges()]
	if raw_sub_loc.begins_with("sheet:"):
		return "file:%s#sheet=%s" % [rel_path, raw_sub_loc.substr(6).strip_edges()]
	if raw_sub_loc.begins_with("slide:"):
		return "file:%s#slide=%s" % [rel_path, raw_sub_loc.substr(6).strip_edges()]
	return ""


static func _combine_tags(raw_tags: Array[String]) -> Array[String]:
	var result: Array[String] = []
	var seen: Dictionary = {}
	for raw_tag: String in raw_tags:
		var clean: String = CatalogRepository.normalize_tag(raw_tag)
		if not clean.is_empty() and not seen.has(clean):
			seen[clean] = true
			result.append(clean)
	return result


static func _append_batch_warnings(doc_res: Dictionary, out_warnings: Array[String]) -> void:
	var raw_warnings: Variant = doc_res.get("warnings", [])
	if raw_warnings is Array:
		for item: Variant in (raw_warnings as Array):
			var text: String = str(item).strip_edges()
			if not text.is_empty():
				out_warnings.append(text)