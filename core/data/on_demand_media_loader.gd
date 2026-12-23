class_name OnDemandMediaLoader
extends RefCounted

const MAX_CACHE_ENTRIES: int = 3
const MAX_READ_BYTES: int = 4 * 1024 * 1024
const IMAGE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]
const TEXT_EXTENSIONS: Array[String] = ["txt", "md"]
const DIRECT_CANDIDATE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp", "txt", "md"]
const SIDECAR_EXTENSIONS: Array[String] = ["pdf", "docx", "xlsx", "xlsm", "pptx"]
const SIDECAR_LOCATOR_PREFIXES: Array[String] = ["page:", "section:", "sheet:", "slide:"]
const AUTO_SCANNED_IMAGE_NOTE: String = "Página escaneada sem texto extraível — exibida automaticamente como imagem."

var _cache: Dictionary = {}
var _cache_order: Array[String] = []


func load_item(
	source: SourceRecord,
	locator: String,
	prefer_image: bool = false,
	allow_auto_image_fallback: bool = true
) -> MediaLoadResult:
	if source == null or source.path.strip_edges().is_empty():
		return MediaLoadResult.failure(
			"missing",
			"MISSING_SOURCE_PATH",
			"A fonte não possui caminho configurado."
		)

	var raw_path: String = source.path.strip_edges()
	var clean_locator: String = locator.strip_edges()
	var base_key: String = _make_cache_key(source.id, raw_path, clean_locator)
	var is_pdf_page: bool = _is_pdf_page_request(raw_path, clean_locator)

	if is_pdf_page:
		var cached_pdf: MediaLoadResult = _lookup_pdf_cache(base_key, prefer_image, allow_auto_image_fallback)
		if cached_pdf != null:
			return cached_pdf
	elif _cache.has(base_key):
		_touch_cache_key(base_key)
		return _cache[base_key] as MediaLoadResult

	var result: MediaLoadResult = null
	if clean_locator.begins_with("file:"):
		result = _load_file_locator(raw_path, clean_locator, prefer_image, allow_auto_image_fallback)
	elif clean_locator.begins_with("zip:") or clean_locator.begins_with("zip_row:"):
		result = _load_zip_locator(raw_path, clean_locator)
	elif FileAccess.file_exists(raw_path):
		var ext: String = raw_path.get_extension().to_lower()
		if ext == "csv" and clean_locator.begins_with("row:"):
			result = _load_csv_row_from_file(raw_path, clean_locator.substr(4).strip_edges())
		elif is_pdf_page:
			result = _load_pdf_page_locator(raw_path, clean_locator, prefer_image, allow_auto_image_fallback)
		elif SIDECAR_EXTENSIONS.has(ext) and _is_sidecar_locator(clean_locator):
			result = _load_sidecar_locator(raw_path, clean_locator)
		else:
			result = _load_direct_file(raw_path)
	elif _directory_exists(raw_path):
		result = _load_from_directory_locator(raw_path, clean_locator)
	else:
		result = MediaLoadResult.failure(
			"missing",
			"FILE_NOT_FOUND",
			"Arquivo ou diretório não encontrado no disco: %s" % raw_path,
			raw_path
		)

	if result.ok:
		var store_key: String = base_key
		if is_pdf_page:
			store_key = base_key + (":img" if result.kind == "image" else ":txt")
		_put_cache(store_key, result)

	return result


func preload_neighbors(items: Array[ShelfItem], current_index: int) -> void:
	if items.is_empty() or current_index < 0 or current_index >= items.size():
		return

	var neighbor_indices: Array[int] = [current_index - 1, current_index + 1]
	for idx: int in neighbor_indices:
		if idx < 0 or idx >= items.size():
			continue
		var neighbor: ShelfItem = items[idx]
		if neighbor == null or neighbor.source == null:
			continue
		var neighbor_path: String = neighbor.source.path.strip_edges()
		var neighbor_loc: String = neighbor.locator.strip_edges()
		# Não dispara subprocesso do sidecar em pré-carga síncrona (fluidez na HD 4000)
		if _is_sidecar_backed_neighbor(neighbor.source, neighbor_path, neighbor_loc):
			continue
		var key: String = _make_cache_key(
			neighbor.source.id,
			neighbor_path,
			neighbor_loc
		)
		if not _cache.has(key):
			load_item(neighbor.source, neighbor_loc)

	var current_item: ShelfItem = items[current_index]
	if current_item != null and current_item.source != null:
		var current_path: String = current_item.source.path.strip_edges()
		var current_loc: String = current_item.locator.strip_edges()
		var current_base: String = _make_cache_key(current_item.source.id, current_path, current_loc)
		for candidate_key: String in [current_base, current_base + ":txt", current_base + ":img"]:
			if _cache.has(candidate_key):
				_touch_cache_key(candidate_key)


func get_cache_size() -> int:
	return _cache.size()


func clear_cache() -> void:
	_cache.clear()
	_cache_order.clear()


func _is_sidecar_backed_neighbor(source: SourceRecord, raw_path: String, clean_locator: String) -> bool:
	if source != null and source.type == "pdf_doc":
		return true
	var ext: String = raw_path.get_extension().to_lower()
	if SIDECAR_EXTENSIONS.has(ext):
		return true
	if clean_locator.begins_with("file:"):
		var parsed: Dictionary = _parse_file_locator(clean_locator)
		if not str(parsed.get("sub_locator", "")).is_empty():
			return true
	return false


func _parse_file_locator(clean_locator: String) -> Dictionary:
	var payload: String = clean_locator.substr(5).strip_edges()
	var hash_idx: int = payload.rfind("#")
	if hash_idx != -1:
		var fragment: String = payload.substr(hash_idx + 1).strip_edges()
		var candidate_rel: String = payload.substr(0, hash_idx).strip_edges().replace("\\", "/")
		if fragment.begins_with("page="):
			return {
				"rel_path": candidate_rel,
				"sub_locator": "page:" + fragment.substr(5).strip_edges(),
				"is_pdf_page": true,
			}
		if fragment.begins_with("section="):
			return {
				"rel_path": candidate_rel,
				"sub_locator": "section:" + fragment.substr(8).strip_edges(),
				"is_pdf_page": false,
			}
		if fragment.begins_with("sheet="):
			return {
				"rel_path": candidate_rel,
				"sub_locator": "sheet:" + fragment.substr(6).strip_edges(),
				"is_pdf_page": false,
			}
		if fragment.begins_with("slide="):
			return {
				"rel_path": candidate_rel,
				"sub_locator": "slide:" + fragment.substr(6).strip_edges(),
				"is_pdf_page": false,
			}

	return {
		"rel_path": payload.replace("\\", "/"),
		"sub_locator": "",
		"is_pdf_page": false,
	}


func _load_file_locator(
	raw_path: String,
	clean_locator: String,
	prefer_image: bool,
	allow_auto_image_fallback: bool
) -> MediaLoadResult:
	var parsed: Dictionary = _parse_file_locator(clean_locator)
	var rel_raw: String = str(parsed.get("rel_path", ""))
	var sub_locator: String = str(parsed.get("sub_locator", ""))

	if not _is_safe_relative_subpath(rel_raw):
		return MediaLoadResult.failure(
			"missing",
			"INVALID_LOCATOR_PATH",
			"Locator '%s' contém caminho inválido ou bloqueado (path traversal)." % clean_locator,
			raw_path
		)

	var target_path: String = ""
	if _directory_exists(raw_path):
		target_path = raw_path.path_join(rel_raw)
		if not FileAccess.file_exists(target_path):
			return MediaLoadResult.failure(
				"missing",
				"FILE_NOT_FOUND",
				"Arquivo '%s' não encontrado em '%s'." % [rel_raw, raw_path],
				target_path
			)
	elif FileAccess.file_exists(raw_path):
		if raw_path.get_file() != rel_raw:
			return MediaLoadResult.failure(
				"missing",
				"FILE_NOT_FOUND",
				"Locator '%s' não corresponde ao arquivo '%s'." % [clean_locator, raw_path],
				raw_path
			)
		target_path = raw_path
	else:
		return MediaLoadResult.failure(
			"missing",
			"FILE_NOT_FOUND",
			"Arquivo ou diretório não encontrado no disco: %s" % raw_path,
			raw_path
		)

	if not sub_locator.is_empty():
		var target_ext: String = target_path.get_extension().to_lower()
		if target_ext == "pdf" and sub_locator.begins_with("page:"):
			return _load_pdf_page_locator(target_path, sub_locator, prefer_image, allow_auto_image_fallback)
		if SIDECAR_EXTENSIONS.has(target_ext) and _is_sidecar_locator(sub_locator):
			return _load_sidecar_locator(target_path, sub_locator)
		return MediaLoadResult.failure(
			"unsupported",
			"UNSUPPORTED_FORMAT",
			"Locator composto '%s' não é suportado para '%s'." % [sub_locator, target_path],
			target_path
		)

	return _load_direct_file(target_path)


func _load_csv_row_from_file(csv_path: String, row_key: String) -> MediaLoadResult:
	if row_key.is_empty():
		return MediaLoadResult.failure(
			"missing",
			"EMPTY_ROW_KEY",
			"Chave de linha CSV vazia para '%s'." % csv_path,
			csv_path
		)

	var file: FileAccess = FileAccess.open(csv_path, FileAccess.READ)
	if file == null:
		return MediaLoadResult.failure(
			"missing",
			"FILE_OPEN_ERROR",
			"Falha ao abrir CSV (%s): código %d" % [csv_path, FileAccess.get_open_error()],
			csv_path
		)
	if file.get_length() > MAX_READ_BYTES:
		file.close()
		return MediaLoadResult.failure(
			"unsupported",
			"FILE_TOO_LARGE",
			"CSV excede 4 MB para leitura sob demanda: %s" % csv_path,
			csv_path
		)
	var raw_text: String = file.get_as_text()
	file.close()

	return _extract_csv_row_result(raw_text, row_key, csv_path)


func _load_zip_locator(zip_path: String, clean_locator: String) -> MediaLoadResult:
	if not FileAccess.file_exists(zip_path):
		return MediaLoadResult.failure(
			"missing",
			"FILE_NOT_FOUND",
			"Arquivo .zip não encontrado no disco: %s" % zip_path,
			zip_path
		)

	if zip_path.get_extension().to_lower() != "zip":
		return MediaLoadResult.failure(
			"unsupported",
			"UNSUPPORTED_FORMAT",
			"Locator ZIP exige origem .zip: %s" % zip_path,
			zip_path
		)

	var is_zip_row: bool = clean_locator.begins_with("zip_row:")
	var entry_path: String = ""
	var row_key: String = ""

	if is_zip_row:
		var payload: String = clean_locator.substr(8).strip_edges()
		var sep_idx: int = payload.rfind(":")
		if sep_idx <= 0 or sep_idx >= payload.length() - 1:
			return MediaLoadResult.failure(
				"missing",
				"INVALID_ZIP_LOCATOR",
				"Locator zip_row malformado: '%s'." % clean_locator,
				zip_path
			)
		entry_path = payload.substr(0, sep_idx).replace("\\", "/")
		row_key = payload.substr(sep_idx + 1).strip_edges()
	else:
		entry_path = clean_locator.substr(4).strip_edges().replace("\\", "/")

	if not _is_safe_relative_subpath(entry_path):
		return MediaLoadResult.failure(
			"missing",
			"INVALID_LOCATOR_PATH",
			"Entrada ZIP bloqueada ou inválida: '%s'." % entry_path,
			zip_path
		)

	var reader: ZIPReader = ZIPReader.new()
	var open_err: Error = reader.open(zip_path)
	if open_err != OK:
		return MediaLoadResult.failure(
			"missing",
			"ZIP_OPEN_FAILED",
			"Falha ao abrir .zip (%s): código %d" % [zip_path, open_err],
			zip_path
		)

	if not reader.file_exists(entry_path):
		reader.close()
		return MediaLoadResult.failure(
			"missing",
			"ZIP_ENTRY_NOT_FOUND",
			"Entrada '%s' não encontrada em '%s'." % [entry_path, zip_path],
			zip_path
		)

	var raw_bytes: PackedByteArray = reader.read_file(entry_path)
	reader.close()

	if raw_bytes.size() > MAX_READ_BYTES:
		return MediaLoadResult.failure(
			"unsupported",
			"ENTRY_TOO_LARGE",
			"Entrada '%s' excede 4 MB (%d bytes)." % [entry_path, raw_bytes.size()],
			zip_path
		)

	var resolved_display: String = "%s#%s" % [zip_path, entry_path]
	var text_content: String = raw_bytes.get_string_from_utf8()
	if is_zip_row:
		return _extract_csv_row_result(text_content, row_key, resolved_display)

	return MediaLoadResult.success_text(resolved_display, AdapterUtils.strip_bom(text_content))


func _extract_csv_row_result(raw_csv_text: String, row_key: String, resolved_display: String) -> MediaLoadResult:
	var parsed_rows: Array[PackedStringArray] = AdapterUtils.parse_csv_text(raw_csv_text)
	if parsed_rows.size() < 2:
		return MediaLoadResult.failure(
			"missing",
			"CSV_ROW_NOT_FOUND",
			"CSV sem linhas de dados em '%s'." % resolved_display,
			resolved_display
		)

	var headers: PackedStringArray = parsed_rows[0]
	var data_rows: Array[PackedStringArray] = []
	for idx: int in range(1, parsed_rows.size()):
		if not AdapterUtils.is_csv_row_empty(parsed_rows[idx]):
			data_rows.append(parsed_rows[idx])

	var id_col_index: int = -1
	for col_idx: int in range(headers.size()):
		if AdapterUtils.ID_HEADERS.has(AdapterUtils.normalize_header_key(headers[col_idx])):
			id_col_index = col_idx
			break

	if id_col_index != -1:
		for row: PackedStringArray in data_rows:
			if id_col_index < row.size():
				var cell_key: String = row[id_col_index].strip_edges()
				if cell_key == row_key or cell_key == "row:" + row_key:
					var formatted_by_id: String = AdapterUtils.format_csv_row_as_text(headers, row)
					return MediaLoadResult.success_text(resolved_display, formatted_by_id)

	if row_key.is_valid_int():
		var idx_1based: int = row_key.to_int()
		if idx_1based >= 1 and idx_1based <= data_rows.size():
			var formatted_by_idx: String = AdapterUtils.format_csv_row_as_text(headers, data_rows[idx_1based - 1])
			return MediaLoadResult.success_text(resolved_display, formatted_by_idx)

	return MediaLoadResult.failure(
		"missing",
		"CSV_ROW_NOT_FOUND",
		"Linha '%s' não encontrada no CSV '%s'." % [row_key, resolved_display],
		resolved_display
	)


func _load_from_directory_locator(dir_path: String, clean_locator: String) -> MediaLoadResult:
	if not clean_locator.begins_with("page:"):
		return MediaLoadResult.failure(
			"missing",
			"UNRESOLVED_DIRECTORY_LOCATOR",
			"Locator '%s' não aponta para um arquivo direto em '%s'." % [clean_locator, dir_path],
			dir_path
		)

	var page_token: String = clean_locator.substr(5).strip_edges()
	if page_token.is_empty():
		return MediaLoadResult.failure(
			"missing",
			"EMPTY_PAGE_TOKEN",
			"Locator de página sem índice em '%s'." % dir_path,
			dir_path
		)

	var prefixes: Array[String] = [page_token, "page_" + page_token]
	for prefix: String in prefixes:
		for ext: String in DIRECT_CANDIDATE_EXTENSIONS:
			var candidate: String = dir_path.path_join("%s.%s" % [prefix, ext])
			if FileAccess.file_exists(candidate):
				return _load_direct_file(candidate)

	return MediaLoadResult.failure(
		"missing",
		"PAGE_FILE_NOT_FOUND",
		"Nenhum arquivo direto encontrado para '%s' em '%s'." % [clean_locator, dir_path],
		dir_path
	)


func _load_direct_file(path: String) -> MediaLoadResult:
	var ext: String = path.get_extension().to_lower()
	if IMAGE_EXTENSIONS.has(ext):
		var fs_path: String = _to_filesystem_path(path)
		var loaded_image: Image = Image.load_from_file(fs_path)
		if loaded_image == null or loaded_image.is_empty():
			return MediaLoadResult.failure(
				"unsupported",
				"IMAGE_DECODE_ERROR",
				"Falha ao decodificar imagem: %s" % path,
				path
			)
		return MediaLoadResult.success_image(path, loaded_image)

	if TEXT_EXTENSIONS.has(ext):
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			return MediaLoadResult.failure(
				"missing",
				"FILE_OPEN_ERROR",
				"Falha ao abrir arquivo de texto (%s): código %d" % [path, FileAccess.get_open_error()],
				path
			)
		var content: String = file.get_as_text()
		file.close()
		return MediaLoadResult.success_text(path, content)

	var ext_label: String = "." + ext if not ext.is_empty() else "(sem extensão)"
	return MediaLoadResult.failure(
		"unsupported",
		"UNSUPPORTED_FORMAT",
		"Formato '%s' não é suportado pelo leitor 2D neste lote: %s" % [ext_label, path],
		path
	)


func _is_sidecar_locator(clean_locator: String) -> bool:
	for prefix: String in SIDECAR_LOCATOR_PREFIXES:
		if clean_locator.begins_with(prefix):
			return true
	return false


func _is_pdf_page_request(raw_path: String, clean_locator: String) -> bool:
	if raw_path.get_extension().to_lower() == "pdf" and clean_locator.begins_with("page:"):
		return true
	if clean_locator.begins_with("file:"):
		var parsed: Dictionary = _parse_file_locator(clean_locator)
		if bool(parsed.get("is_pdf_page", false)):
			var rel_path: String = str(parsed.get("rel_path", ""))
			return rel_path.get_extension().to_lower() == "pdf"
	return false


func _lookup_pdf_cache(
	base_key: String,
	prefer_image: bool,
	allow_auto_image_fallback: bool
) -> MediaLoadResult:
	if prefer_image:
		var img_key: String = base_key + ":img"
		if _cache.has(img_key):
			_touch_cache_key(img_key)
			return _cache[img_key] as MediaLoadResult
		return null

	var txt_key: String = base_key + ":txt"
	if _cache.has(txt_key):
		_touch_cache_key(txt_key)
		return _cache[txt_key] as MediaLoadResult

	if allow_auto_image_fallback:
		var auto_img_key: String = base_key + ":img"
		if _cache.has(auto_img_key):
			var cached_img: MediaLoadResult = _cache[auto_img_key] as MediaLoadResult
			if cached_img != null and cached_img.text_content == AUTO_SCANNED_IMAGE_NOTE:
				_touch_cache_key(auto_img_key)
				return cached_img

	return null


func _load_pdf_page_locator(
	raw_path: String,
	clean_locator: String,
	prefer_image: bool,
	allow_auto_image_fallback: bool
) -> MediaLoadResult:
	if prefer_image:
		return _render_pdf_page_to_image(raw_path, clean_locator, false)

	var data: Dictionary = SidecarRunner.read(raw_path, clean_locator)
	if not bool(data.get("ok", false)):
		return _build_sidecar_failure(data, raw_path)

	var is_empty_scanned: bool = false
	var meta_variant: Variant = data.get("meta", {})
	if meta_variant is Dictionary:
		is_empty_scanned = bool((meta_variant as Dictionary).get("empty_scanned_page", false))
	var content: String = str(data.get("content", "")).strip_edges()

	if allow_auto_image_fallback and (is_empty_scanned or content.is_empty()):
		return _render_pdf_page_to_image(raw_path, clean_locator, true)

	return _format_sidecar_text_result(data, raw_path, clean_locator)


func _render_pdf_page_to_image(
	raw_path: String,
	clean_locator: String,
	is_auto_scanned: bool
) -> MediaLoadResult:
	var tmp_png_user: String = "user://tmp_pdf_page_%d_%d.png" % [Time.get_ticks_usec(), randi()]
	var tmp_png_fs: String = ProjectSettings.globalize_path(tmp_png_user)

	var render_data: Dictionary = SidecarRunner.render_pdf_page(raw_path, clean_locator, tmp_png_fs)
	if not bool(render_data.get("ok", false)):
		_remove_temp_file_absolute(tmp_png_fs)
		return _build_sidecar_failure(render_data, raw_path)

	var loaded_image: Image = Image.load_from_file(tmp_png_fs)
	_remove_temp_file_absolute(tmp_png_fs)

	if loaded_image == null or loaded_image.is_empty():
		return MediaLoadResult.failure(
			"unsupported",
			"IMAGE_DECODE_ERROR",
			"Falha ao carregar imagem PNG renderizada para '%s' (%s)." % [raw_path, clean_locator],
			raw_path
		)

	var img_result: MediaLoadResult = MediaLoadResult.success_image(
		"%s#%s" % [raw_path, clean_locator],
		loaded_image
	)
	if is_auto_scanned:
		img_result.text_content = AUTO_SCANNED_IMAGE_NOTE
	return img_result


func _remove_temp_file_absolute(fs_path: String) -> void:
	if not fs_path.is_empty() and FileAccess.file_exists(fs_path):
		DirAccess.remove_absolute(fs_path)


func _load_sidecar_locator(raw_path: String, clean_locator: String) -> MediaLoadResult:
	var data: Dictionary = SidecarRunner.read(raw_path, clean_locator)
	if not bool(data.get("ok", false)):
		return _build_sidecar_failure(data, raw_path)
	return _format_sidecar_text_result(data, raw_path, clean_locator)


func _build_sidecar_failure(data: Dictionary, raw_path: String) -> MediaLoadResult:
	var err_code: String = str(data.get("error_code", "SIDECAR_ERROR"))
	var err_msg: String = str(data.get("error_message", "Falha ao ler documento via sidecar."))
	var fail_kind: String = "missing" if (err_code == "FILE_NOT_FOUND" or err_code == "LOCATOR_NOT_FOUND") else "unsupported"
	return MediaLoadResult.failure(fail_kind, err_code, err_msg, raw_path)


func _format_sidecar_text_result(data: Dictionary, raw_path: String, clean_locator: String) -> MediaLoadResult:
	var content: String = str(data.get("content", ""))
	var is_truncated: bool = bool(data.get("truncated", false))
	var warnings_lines: PackedStringArray = PackedStringArray()
	var raw_warnings: Variant = data.get("warnings", [])
	if raw_warnings is Array:
		for item: Variant in (raw_warnings as Array):
			var w_text: String = str(item).strip_edges()
			if not w_text.is_empty():
				warnings_lines.append("[Aviso] %s" % w_text)

	var blocks: PackedStringArray = PackedStringArray()
	if not warnings_lines.is_empty():
		blocks.append("\n".join(warnings_lines))
	if not content.is_empty():
		blocks.append(content)
	elif warnings_lines.is_empty():
		blocks.append("(Conteúdo textual vazio para este locator.)")
	if is_truncated:
		blocks.append("\n[Texto truncado pelo limite de leitura sob demanda.]")

	return MediaLoadResult.success_text("%s#%s" % [raw_path, clean_locator], "\n\n".join(blocks))


func _is_safe_relative_subpath(rel_path: String) -> bool:
	if rel_path.is_empty() or rel_path.begins_with("/") or rel_path.contains(":"):
		return false
	for segment: String in rel_path.split("/"):
		if segment.is_empty() or segment == "." or segment == "..":
			return false
	return true


func _directory_exists(path: String) -> bool:
	return DirAccess.dir_exists_absolute(_to_filesystem_path(path))


func _to_filesystem_path(path: String) -> String:
	if path.begins_with("res://") or path.begins_with("user://"):
		return ProjectSettings.globalize_path(path)
	return path


func _make_cache_key(source_id: String, raw_path: String, clean_locator: String) -> String:
	return "%s|%s|%s" % [source_id, raw_path, clean_locator]


func _put_cache(key: String, result: MediaLoadResult) -> void:
	if _cache.has(key):
		_cache[key] = result
		_touch_cache_key(key)
		return

	while _cache_order.size() >= MAX_CACHE_ENTRIES:
		var oldest_key: String = _cache_order[0]
		_cache_order.remove_at(0)
		_cache.erase(oldest_key)

	_cache[key] = result
	_cache_order.append(key)


func _touch_cache_key(key: String) -> void:
	var idx: int = _cache_order.find(key)
	if idx != -1:
		_cache_order.remove_at(idx)
	_cache_order.append(key)