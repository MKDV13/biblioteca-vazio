class_name FolderSync
extends RefCounted


static func scan_source_diff(snapshot: CatalogSnapshot, source_id: String) -> Dictionary:
	var clean_source_id: String = source_id.strip_edges()
	var added_paths: Array[String] = []
	var removed_locators: Array[String] = []

	if snapshot == null:
		return _make_diff_error(clean_source_id, "Catálogo atual não está carregado.")
	if clean_source_id.is_empty():
		return _make_diff_error(clean_source_id, "ID da fonte vazio.")

	var source: SourceRecord = snapshot.get_source(clean_source_id)
	if source == null:
		return _make_diff_error(clean_source_id, "Fonte não encontrada no catálogo: '%s'." % clean_source_id)

	var normalized_folder: String = AdapterUtils.normalize_slashes(source.path)
	if normalized_folder.is_empty():
		return _make_diff_error(clean_source_id, "Fonte '%s' não possui caminho configurado." % clean_source_id)

	if normalized_folder.begins_with("res://"):
		return _make_diff_error(
			clean_source_id,
			"Fontes embutidas (res://) são somente-leitura e não podem ser sincronizadas: %s" % normalized_folder
		)

	var fs_dir: String = AdapterUtils.to_filesystem_path(normalized_folder)
	if not DirAccess.dir_exists_absolute(fs_dir):
		return _make_diff_error(
			clean_source_id,
			"Caminho da fonte não é um diretório existente no disco: %s" % normalized_folder
		)

	var existing_rel_keys: Dictionary = {}
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null or anchor.source_id != clean_source_id:
			continue
		if PostitQuery.is_postit(anchor):
			continue
		var rel_path: String = _extract_rel_path_from_locator(anchor.locator)
		if rel_path.is_empty():
			continue
		var rel_key: String = _normalize_rel_key(rel_path)
		existing_rel_keys[rel_key] = true
		var abs_expected: String = fs_dir.path_join(rel_path)
		if not FileAccess.file_exists(abs_expected):
			if not removed_locators.has(anchor.locator):
				removed_locators.append(anchor.locator)

	# Ignora subpastas/arquivos que já pertençam a outra SourceRecord própria (ex.: pasta-estante hierárquica)
	var other_source_path_keys: Dictionary = {}
	for other_src: SourceRecord in snapshot.sources:
		if other_src == null or other_src.id == clean_source_id:
			continue
		var other_key: String = AdapterUtils.normalize_path_key(other_src.path)
		if not other_key.is_empty():
			other_source_path_keys[other_key] = true

	var discovered: Array[Dictionary] = []
	_scan_recursive_for_diff(
		fs_dir,
		normalized_folder,
		"",
		other_source_path_keys,
		discovered
	)

	var unchanged_count: int = 0
	for entry: Dictionary in discovered:
		var rel_path: String = str(entry["rel_path"])
		var full_norm_path: String = str(entry["full_norm_path"])
		var rel_key: String = _normalize_rel_key(rel_path)
		var full_key: String = AdapterUtils.normalize_path_key(full_norm_path)
		if existing_rel_keys.has(rel_key) or other_source_path_keys.has(full_key):
			unchanged_count += 1
		else:
			added_paths.append(full_norm_path)

	added_paths.sort()
	removed_locators.sort()

	return {
		"ok": true,
		"source_id": clean_source_id,
		"added_paths": added_paths,
		"removed_locators": removed_locators,
		"unchanged_count": unchanged_count,
		"error": "",
	}


static func sync_folder_source(snapshot: CatalogSnapshot, source_id: String) -> ImportResult:
	var diff: Dictionary = scan_source_diff(snapshot, source_id)
	if not bool(diff.get("ok", false)):
		return ImportResult.failure("SYNC_SCAN_FAILED", str(diff.get("error", "Falha ao inspecionar pasta.")))

	var clean_source_id: String = str(diff["source_id"])
	var added_paths: Array[String] = diff["added_paths"] as Array[String]
	var removed_locators: Array[String] = diff["removed_locators"] as Array[String]
	var unchanged_count: int = int(diff.get("unchanged_count", 0))

	var warnings: Array[String] = []
	if not removed_locators.is_empty():
		warnings.append(
			"%d item(ns) registrado(s) não foram encontrados no disco; âncoras e post-its preservados." % removed_locators.size()
		)

	var next_snapshot: CatalogSnapshot = CatalogEditor.clone_snapshot(snapshot)
	if added_paths.is_empty():
		return ImportResult.success(
			next_snapshot,
			0,
			0,
			0,
			unchanged_count,
			warnings
		)

	var target_source: SourceRecord = next_snapshot.get_source(clean_source_id)
	var normalized_folder: String = AdapterUtils.normalize_slashes(target_source.path)
	var folder_name: String = normalized_folder.get_file()
	if folder_name.is_empty():
		folder_name = target_source.title

	var inherited_meta: Dictionary = _collect_inherited_shelf_meta(next_snapshot, clean_source_id)
	var base_tags: Array[String] = _collect_base_tags(next_snapshot, clean_source_id, folder_name)
	var anchor_ids: Dictionary = AdapterUtils.collect_anchor_ids(next_snapshot)

	var media_entries: Array[Dictionary] = []
	var office_entries: Array[Dictionary] = []
	var batch_paths: Array[String] = []
	var seen_batch_paths: Dictionary = {}

	for full_norm_path: String in added_paths:
		var rel_path: String = _compute_relative_path(normalized_folder, full_norm_path)
		if rel_path.is_empty():
			continue
		var fname: String = rel_path.get_file()
		var ext: String = fname.get_extension().to_lower()
		var chapter_path: Array[String] = _extract_chapter_path(rel_path)

		if FolderMediaAdapter.OFFICE_PDF_EXTENSIONS.has(ext):
			if not seen_batch_paths.has(full_norm_path):
				seen_batch_paths[full_norm_path] = true
				batch_paths.append(full_norm_path)
			office_entries.append({
				"rel_path": rel_path,
				"full_norm_path": full_norm_path,
				"file_name": fname,
				"ext": ext,
				"chapter_path": chapter_path,
			})
		elif FolderMediaAdapter.SUPPORTED_EXTENSIONS.has(ext):
			media_entries.append({
				"rel_path": rel_path,
				"full_norm_path": full_norm_path,
				"file_name": fname,
				"ext": ext,
				"chapter_path": chapter_path,
			})

	var added_anchors: int = 0
	var skipped_items: int = unchanged_count

	for entry: Dictionary in media_entries:
		var rel_path: String = str(entry["rel_path"])
		var full_norm_path: String = str(entry["full_norm_path"])
		var fname: String = str(entry["file_name"])
		var ext: String = str(entry["ext"])
		var locator: String = "file:" + rel_path

		if AdapterUtils.has_anchor_locator(next_snapshot, clean_source_id, locator, true):
			skipped_items += 1
			continue

		var item_meta: Dictionary = inherited_meta.duplicate(true)
		var chapter_path: Array[String] = entry["chapter_path"] as Array[String]
		if not chapter_path.is_empty() or inherited_meta.has("shelf_row"):
			item_meta["chapter_path"] = chapter_path.duplicate()
		if FolderMediaAdapter.TEXT_VOLUME_EXTENSIONS.has(ext):
			var chars: int = AdapterUtils.measure_text_file_chars(full_norm_path)
			item_meta["text_chars"] = maxi(chars, 0)
			item_meta["estimated_pages"] = ShelfBookGroup.estimate_pages_from_text_chars(maxi(chars, 0))

		var new_anc_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
		anchor_ids[new_anc_id] = true
		next_snapshot.anchors.append(AnchorRecord.new(
			new_anc_id,
			clean_source_id,
			locator,
			_clean_title(fname, ext),
			"",
			"",
			base_tags.duplicate(),
			item_meta
		))
		added_anchors += 1

	if not office_entries.is_empty():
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

		for entry: Dictionary in office_entries:
			var rel_path: String = str(entry["rel_path"])
			var full_norm_path: String = str(entry["full_norm_path"])
			var fname: String = str(entry["file_name"])
			var ext: String = str(entry["ext"])
			var chapter_path: Array[String] = entry["chapter_path"] as Array[String]
			var doc_res: Dictionary = batch_map.get(full_norm_path, {}) as Dictionary
			if doc_res.is_empty() or not bool(doc_res.get("ok", false)):
				warnings.append(
					"Documento ignorado na sincronização '%s' (%s): %s" % [
						rel_path,
						str(doc_res.get("error_code", "SIDECAR_ERROR")),
						str(doc_res.get("error_message", "Sem resultado do sidecar.")),
					]
				)
				continue

			var raw_warns_var: Variant = doc_res.get("warnings", [])
			if raw_warns_var is Array:
				for w_var: Variant in (raw_warns_var as Array):
					var w_text: String = str(w_var).strip_edges()
					if not w_text.is_empty():
						warnings.append(w_text)

			var doc_title: String = _clean_title(fname, ext)
			var doc_tags: Array[String] = base_tags.duplicate()
			var fmt_tag: String = CatalogRepository.normalize_tag(str(doc_res.get("format", ext)))
			if not fmt_tag.is_empty() and not doc_tags.has(fmt_tag):
				doc_tags.append(fmt_tag)

			if ext == "pdf":
				var page_count: int = maxi(int(doc_res.get("page_count", doc_res.get("item_count", 0))), 0)
				for page_num: int in range(1, page_count + 1):
					var pdf_loc: String = "file:%s#page=%d" % [rel_path, page_num]
					if AdapterUtils.has_anchor_locator(next_snapshot, clean_source_id, pdf_loc, true):
						skipped_items += 1
						continue
					var pdf_meta: Dictionary = inherited_meta.duplicate(true)
					pdf_meta["chapter_path"] = chapter_path.duplicate()
					pdf_meta["page"] = page_num
					pdf_meta["total_pages"] = page_count
					var new_pdf_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
					anchor_ids[new_pdf_id] = true
					next_snapshot.anchors.append(AnchorRecord.new(
						new_pdf_id,
						clean_source_id,
						pdf_loc,
						"%s — Página %d" % [doc_title, page_num],
						"",
						"",
						doc_tags.duplicate(),
						pdf_meta
					))
					added_anchors += 1
			else:
				var raw_items_var: Variant = doc_res.get("items", [])
				if raw_items_var is Array:
					var raw_items: Array = raw_items_var as Array
					for item_var: Variant in raw_items:
						if not (item_var is Dictionary):
							continue
						var item_dict: Dictionary = item_var as Dictionary
						var raw_sub_loc: String = str(item_dict.get("locator", "")).strip_edges()
						var comp_loc: String = _compose_file_sub_locator(rel_path, raw_sub_loc)
						if comp_loc.is_empty():
							continue
						if AdapterUtils.has_anchor_locator(next_snapshot, clean_source_id, comp_loc, true):
							skipped_items += 1
							continue
						var item_meta: Dictionary = inherited_meta.duplicate(true)
						var raw_meta_var: Variant = item_dict.get("meta", {})
						if raw_meta_var is Dictionary:
							for k_var: Variant in (raw_meta_var as Dictionary).keys():
								item_meta[k_var] = (raw_meta_var as Dictionary)[k_var]
						item_meta["chapter_path"] = chapter_path.duplicate()
						if ext == "docx":
							var chars: int = AdapterUtils.resolve_docx_section_text_chars(
								item_meta,
								full_norm_path,
								raw_items.size()
							)
							item_meta["text_chars"] = maxi(chars, 0)
							item_meta["estimated_pages"] = ShelfBookGroup.estimate_pages_from_text_chars(maxi(chars, 0))
						var sub_title: String = str(item_dict.get("title", raw_sub_loc)).strip_edges()
						var new_doc_id: String = AdapterUtils.build_unique_anchor_id(anchor_ids, "anc_imp")
						anchor_ids[new_doc_id] = true
						next_snapshot.anchors.append(AnchorRecord.new(
							new_doc_id,
							clean_source_id,
							comp_loc,
							"%s — %s" % [doc_title, sub_title],
							"",
							str(item_dict.get("preview", "")).strip_edges(),
							doc_tags.duplicate(),
							item_meta
						))
						added_anchors += 1

	var updated_sources: int = 0
	var non_postit_count: int = 0
	for anc: AnchorRecord in next_snapshot.anchors:
		if anc != null and anc.source_id == clean_source_id and not PostitQuery.is_postit(anc):
			non_postit_count += 1
	if target_source.item_count != non_postit_count:
		target_source.item_count = non_postit_count
		updated_sources = 1

	if updated_sources > 0 or added_anchors > 0:
		AdapterUtils.touch_updated_at(next_snapshot)

	return ImportResult.success(
		next_snapshot,
		0,
		updated_sources,
		added_anchors,
		skipped_items,
		warnings
	)


static func _make_diff_error(source_id: String, message: String) -> Dictionary:
	var empty_added: Array[String] = []
	var empty_removed: Array[String] = []
	return {
		"ok": false,
		"source_id": source_id,
		"added_paths": empty_added,
		"removed_locators": empty_removed,
		"unchanged_count": 0,
		"error": message,
	}


static func _scan_recursive_for_diff(
	abs_dir_path: String,
	norm_dir_path: String,
	rel_prefix: String,
	other_source_path_keys: Dictionary,
	out_entries: Array[Dictionary]
) -> void:
	var dir: DirAccess = DirAccess.open(abs_dir_path)
	if dir == null:
		return

	dir.include_hidden = false
	dir.include_navigational = false
	if dir.list_dir_begin() != OK:
		return

	var subdirs: Array[String] = []
	var files: Array[String] = []
	while true:
		var entry: String = dir.get_next()
		if entry.is_empty():
			break
		if dir.current_is_dir():
			if not _is_ignored_dir_name(entry):
				subdirs.append(entry)
		else:
			if not _is_ignored_file_name(entry):
				files.append(entry)
	dir.list_dir_end()

	files.sort()
	subdirs.sort()

	for fname: String in files:
		var ext: String = fname.get_extension().to_lower()
		if not FolderMediaAdapter.SUPPORTED_EXTENSIONS.has(ext) and not FolderMediaAdapter.OFFICE_PDF_EXTENSIONS.has(ext):
			continue
		var rel_path: String = fname if rel_prefix.is_empty() else "%s/%s" % [rel_prefix, fname]
		var full_norm_path: String = norm_dir_path.path_join(fname)
		out_entries.append({
			"rel_path": rel_path,
			"full_norm_path": full_norm_path,
		})

	for sub_name: String in subdirs:
		var next_norm: String = norm_dir_path.path_join(sub_name)
		if other_source_path_keys.has(AdapterUtils.normalize_path_key(next_norm)):
			continue
		var next_abs: String = abs_dir_path.path_join(sub_name)
		var next_rel: String = sub_name if rel_prefix.is_empty() else "%s/%s" % [rel_prefix, sub_name]
		_scan_recursive_for_diff(
			next_abs,
			next_norm,
			next_rel,
			other_source_path_keys,
			out_entries
		)


static func _extract_rel_path_from_locator(locator: String) -> String:
	var clean: String = locator.strip_edges()
	if not clean.begins_with("file:"):
		return ""
	var payload: String = clean.substr(5)
	for marker: String in ["#page=", "#section=", "#sheet=", "#slide="]:
		var idx: int = payload.rfind(marker)
		if idx != -1:
			return payload.substr(0, idx).strip_edges().replace("\\", "/")
	return payload.strip_edges().replace("\\", "/")


static func _normalize_rel_key(rel_path: String) -> String:
	var norm: String = rel_path.strip_edges().replace("\\", "/")
	if OS.get_name() == "Windows":
		return norm.to_lower()
	return norm


static func _compute_relative_path(base_norm_folder: String, full_norm_path: String) -> String:
	var prefix: String = base_norm_folder
	if not prefix.ends_with("/"):
		prefix += "/"
	var full_check: String = full_norm_path
	var prefix_check: String = prefix
	if OS.get_name() == "Windows" and not full_norm_path.begins_with("res://"):
		full_check = full_check.to_lower()
		prefix_check = prefix_check.to_lower()
	if full_check.begins_with(prefix_check):
		return full_norm_path.substr(prefix.length())
	return full_norm_path.get_file()


static func _extract_chapter_path(rel_path: String) -> Array[String]:
	var segments: PackedStringArray = rel_path.replace("\\", "/").split("/", false)
	var out: Array[String] = []
	for idx: int in range(maxi(segments.size() - 1, 0)):
		out.append(segments[idx])
	return out


static func _collect_inherited_shelf_meta(snapshot: CatalogSnapshot, source_id: String) -> Dictionary:
	var keys: Array[String] = [
		"shelf_collection",
		"shelf_collection_title",
		"shelf_row",
		"shelf_row_index",
	]
	for anc: AnchorRecord in snapshot.anchors:
		if anc == null or anc.source_id != source_id or PostitQuery.is_postit(anc):
			continue
		var inherited: Dictionary = {}
		for key: String in keys:
			if anc.meta.has(key):
				inherited[key] = anc.meta[key]
		if not inherited.is_empty():
			return inherited
	return {}


static func _collect_base_tags(
	snapshot: CatalogSnapshot,
	source_id: String,
	folder_name: String
) -> Array[String]:
	var tags: Array[String] = []
	var seen: Dictionary = {}
	for anc: AnchorRecord in snapshot.anchors:
		if anc == null or anc.source_id != source_id or PostitQuery.is_postit(anc):
			continue
		for t: String in anc.tags:
			var clean: String = CatalogRepository.normalize_tag(t)
			if not clean.is_empty() and not seen.has(clean):
				seen[clean] = true
				tags.append(clean)
		if not tags.is_empty():
			return tags
	var fallback_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id(folder_name, 32))
	if not fallback_tag.is_empty():
		tags.append(fallback_tag)
	return tags


static func _clean_title(file_name: String, ext: String) -> String:
	var title: String = file_name
	var suffix: String = "." + ext.to_lower()
	if not ext.is_empty():
		while title.to_lower().ends_with(suffix) and title.length() > suffix.length():
			title = title.substr(0, title.length() - suffix.length())
	title = title.strip_edges()
	return title if not title.is_empty() else file_name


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


static func _is_ignored_dir_name(dir_name: String) -> bool:
	var lowered: String = dir_name.strip_edges().to_lower()
	if lowered.is_empty() or lowered.begins_with("."):
		return true
	return FolderMediaAdapter.IGNORED_DIR_NAMES.has(lowered)


static func _is_ignored_file_name(file_name: String) -> bool:
	var lowered: String = file_name.strip_edges().to_lower()
	if lowered.is_empty() or lowered.begins_with(".") or lowered.begins_with("~$"):
		return true
	return FolderMediaAdapter.IGNORED_FILE_NAMES.has(lowered)
