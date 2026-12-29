class_name OnDemandMediaLoader
extends RefCounted

const MAX_CACHE_ENTRIES: int = 3
const MAX_OPEN_ZIPS: int = 2
const MAX_CSV_INDEX_ENTRIES: int = 4
const MAX_READ_BYTES: int = 4 * 1024 * 1024
const IMAGE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp"]
const TEXT_EXTENSIONS: Array[String] = ["txt", "md"]
const DIRECT_CANDIDATE_EXTENSIONS: Array[String] = ["png", "jpg", "jpeg", "webp", "txt", "md"]
const SIDECAR_EXTENSIONS: Array[String] = ["pdf", "docx", "xlsx", "xlsm", "pptx"]
const SIDECAR_SOURCE_TYPES: Array[String] = ["pdf_doc", "docx_doc", "xlsx_workbook", "pptx_deck"]
const SIDECAR_LOCATOR_PREFIXES: Array[String] = ["page:", "section:", "sheet:", "slide:"]
const AUTO_SCANNED_IMAGE_NOTE: String = "Página escaneada sem texto extraível — exibida automaticamente como imagem."

var _cache: Dictionary = {}
var _cache_order: Array[String] = []
var _zip_readers: Dictionary = {}
var _zip_order: Array[String] = []
var _csv_indexes: Dictionary = {}
var _csv_index_order: Array[String] = []


static func is_sidecar_source_type(source_type: String) -> bool:
	return SIDECAR_SOURCE_TYPES.has(source_type.strip_edges().to_lower())


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		for key_var: Variant in _zip_readers.keys():
			var entry: Variant = _zip_readers[key_var]
			if entry is Dictionary:
				var reader: ZIPReader = (entry as Dictionary).get("reader", null) as ZIPReader
				if reader != null:
					reader.close()
		_zip_readers.clear()
		_zip_order.clear()


func load_item(
	source: SourceRecord,
	locator: String,
	prefer_image: bool = false,
	allow_auto_image_fallback: bool = true,
	max_side: int = SidecarRunner.DEFAULT_RENDER_MAX_SIDE
) -> MediaLoadResult:
	if source == null or source.path.strip_edges().is_empty():
		return MediaLoadResult.failure(
			"missing",
			"MISSING_SOURCE_PATH",
			Localization.t("media.err_missing_source_path")
		)

	var raw_path: String = source.path.strip_edges()
	var clean_locator: String = _normalize_locator_preserving_sheet_name(locator)
	var base_key: String = _make_cache_key(source.id, raw_path, clean_locator)
	var is_pdf_page: bool = _is_pdf_page_request(raw_path, clean_locator)
	var safe_max_side: int = maxi(max_side, 64)

	if is_pdf_page:
		var cached_pdf: MediaLoadResult = _lookup_pdf_cache(
			base_key,
			prefer_image,
			allow_auto_image_fallback,
			safe_max_side,
			true
		)
		if cached_pdf != null:
			return cached_pdf
	elif _cache.has(base_key):
		_touch_cache_key(base_key)
		return _cache[base_key] as MediaLoadResult

	var result: MediaLoadResult = null
	if clean_locator.begins_with("file:"):
		result = _load_file_locator(
			raw_path,
			clean_locator,
			prefer_image,
			allow_auto_image_fallback,
			safe_max_side
		)
	elif clean_locator.begins_with("zip:") or clean_locator.begins_with("zip_row:"):
		result = _load_zip_locator(raw_path, clean_locator)
	elif _file_or_resource_exists(raw_path):
		var ext: String = raw_path.get_extension().to_lower()
		if ext == "csv" and clean_locator.begins_with("row:"):
			result = _load_csv_row_from_file(raw_path, clean_locator.substr(4).strip_edges())
		elif is_pdf_page:
			result = _load_pdf_page_locator(
				raw_path,
				clean_locator,
				prefer_image,
				allow_auto_image_fallback,
				safe_max_side
			)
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
			Localization.t("media.err_file_not_found", {"path": raw_path}),
			raw_path
		)

	if result.ok:
		var store_key: String = base_key
		if is_pdf_page:
			store_key = base_key + (_pdf_image_suffix(safe_max_side) if result.kind == "image" else ":txt")
		_put_cache(store_key, result)

	return result


func peek_cached(
	source: SourceRecord,
	locator: String,
	prefer_image: bool = false,
	allow_auto_image_fallback: bool = true,
	max_side: int = SidecarRunner.DEFAULT_RENDER_MAX_SIDE
) -> MediaLoadResult:
	if source == null or source.path.strip_edges().is_empty():
		return null

	var raw_path: String = source.path.strip_edges()
	var clean_locator: String = _normalize_locator_preserving_sheet_name(locator)
	var base_key: String = _make_cache_key(source.id, raw_path, clean_locator)
	var is_pdf_page: bool = _is_pdf_page_request(raw_path, clean_locator)
	var safe_max_side: int = maxi(max_side, 64)

	if is_pdf_page:
		return _lookup_pdf_cache(
			base_key,
			prefer_image,
			allow_auto_image_fallback,
			safe_max_side,
			false
		)

	if _cache.has(base_key):
		return _cache[base_key] as MediaLoadResult
	return null


func put_cached(
	source: SourceRecord,
	locator: String,
	result: MediaLoadResult,
	_prefer_image: bool = false,
	max_side: int = SidecarRunner.DEFAULT_RENDER_MAX_SIDE
) -> void:
	if source == null or source.path.strip_edges().is_empty() or result == null or not result.ok:
		return
	var raw_path: String = source.path.strip_edges()
	var clean_locator: String = _normalize_locator_preserving_sheet_name(locator)
	var base_key: String = _make_cache_key(source.id, raw_path, clean_locator)
	var is_pdf_page: bool = _is_pdf_page_request(raw_path, clean_locator)
	var safe_max_side: int = maxi(max_side, 64)
	var store_key: String = base_key
	if is_pdf_page:
		store_key = base_key + (_pdf_image_suffix(safe_max_side) if result.kind == "image" else ":txt")
	_put_cache(store_key, result)


func preload_neighbors(items: Array[ShelfItem], current_index: int) -> void:
	if items.is_empty() or current_index < 0 or current_index >= items.size():
		return

	var daemon_ready: bool = SidecarRunner.is_daemon_running()
	var neighbor_indices: Array[int] = [current_index - 1, current_index + 1]
	for idx: int in neighbor_indices:
		if idx < 0 or idx >= items.size():
			continue
		var neighbor: ShelfItem = items[idx]
		if neighbor == null or neighbor.source == null:
			continue
		var neighbor_path: String = neighbor.source.path.strip_edges()
		var neighbor_loc: String = _normalize_locator_preserving_sheet_name(neighbor.locator)
		# Sem daemon ativo, não dispara subprocesso CLI em pré-carga síncrona (fluidez na HD 4000).
		if _is_sidecar_backed_neighbor(neighbor.source, neighbor_path, neighbor_loc) and not daemon_ready:
			continue
		if peek_cached(neighbor.source, neighbor_loc) == null:
			load_item(neighbor.source, neighbor_loc)

	var current_item: ShelfItem = items[current_index]
	if current_item != null and current_item.source != null:
		var current_path: String = current_item.source.path.strip_edges()
		var current_loc: String = _normalize_locator_preserving_sheet_name(current_item.locator)
		var current_base: String = _make_cache_key(current_item.source.id, current_path, current_loc)
		for candidate_key: String in [current_base, current_base + ":txt", current_base + ":img"]:
			if _cache.has(candidate_key):
				_touch_cache_key(candidate_key)


func get_cache_size() -> int:
	return _cache.size()


func get_open_zip_count() -> int:
	return _zip_readers.size()


func clear_cache() -> void:
	_cache.clear()
	_cache_order.clear()
	_csv_indexes.clear()
	_csv_index_order.clear()
	_close_all_zip_readers()


func _normalize_locator_preserving_sheet_name(raw_locator: String) -> String:
	var left_trimmed: String = raw_locator.strip_edges(true, false)
	if left_trimmed.begins_with("sheet:"):
		return "sheet:" + left_trimmed.substr(6)
	if left_trimmed.begins_with("file:") and left_trimmed.contains("#sheet="):
		return left_trimmed
	return raw_locator.strip_edges()


func _is_sidecar_backed_neighbor(source: SourceRecord, raw_path: String, clean_locator: String) -> bool:
	if source != null and is_sidecar_source_type(source.type):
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
	var payload: String = clean_locator.substr(5)
	if payload.begins_with(" ") or payload.begins_with("\t"):
		payload = payload.strip_edges(true, false)

	var markers: Array[String] = ["#page=", "#section=", "#sheet=", "#slide="]
	var best_idx: int = -1
	var best_marker: String = ""
	for marker: String in markers:
		var idx: int = payload.rfind(marker)
		if idx > best_idx:
			best_idx = idx
			best_marker = marker

	if best_idx != -1:
		var candidate_rel: String = payload.substr(0, best_idx).strip_edges().replace("\\", "/")
		var raw_value: String = payload.substr(best_idx + best_marker.length())
		if best_marker == "#page=":
			return {
				"rel_path": candidate_rel,
				"sub_locator": "page:" + raw_value.strip_edges(),
				"is_pdf_page": true,
			}
		if best_marker == "#section=":
			return {
				"rel_path": candidate_rel,
				"sub_locator": "section:" + raw_value.strip_edges(),
				"is_pdf_page": false,
			}
		if best_marker == "#sheet=":
			return {
				"rel_path": candidate_rel,
				"sub_locator": "sheet:" + raw_value,
				"is_pdf_page": false,
			}
		if best_marker == "#slide=":
			return {
				"rel_path": candidate_rel,
				"sub_locator": "slide:" + raw_value.strip_edges(),
				"is_pdf_page": false,
			}

	return {
		"rel_path": payload.strip_edges().replace("\\", "/"),
		"sub_locator": "",
		"is_pdf_page": false,
	}


func _load_file_locator(
	raw_path: String,
	clean_locator: String,
	prefer_image: bool,
	allow_auto_image_fallback: bool,
	max_side: int
) -> MediaLoadResult:
	var parsed: Dictionary = _parse_file_locator(clean_locator)
	var rel_raw: String = str(parsed.get("rel_path", ""))
	var sub_locator: String = str(parsed.get("sub_locator", ""))

	if not _is_safe_relative_subpath(rel_raw):
		return MediaLoadResult.failure(
			"missing",
			"INVALID_LOCATOR_PATH",
			Localization.t("media.err_invalid_locator_path", {"locator": clean_locator}),
			raw_path
		)

	var target_path: String = ""
	if _directory_exists(raw_path):
		target_path = raw_path.path_join(rel_raw)
		if not _file_or_resource_exists(target_path):
			return MediaLoadResult.failure(
				"missing",
				"FILE_NOT_FOUND",
				Localization.t("media.err_file_not_found_in_dir", {"rel": rel_raw, "dir": raw_path}),
				target_path
			)
	elif _file_or_resource_exists(raw_path):
		if raw_path.get_file() != rel_raw:
			return MediaLoadResult.failure(
				"missing",
				"FILE_NOT_FOUND",
				Localization.t("media.err_locator_mismatch", {"locator": clean_locator, "path": raw_path}),
				raw_path
			)
		target_path = raw_path
	else:
		return MediaLoadResult.failure(
			"missing",
			"FILE_NOT_FOUND",
			Localization.t("media.err_file_not_found", {"path": raw_path}),
			raw_path
		)

	if not sub_locator.is_empty():
		var target_ext: String = target_path.get_extension().to_lower()
		if target_ext == "pdf" and sub_locator.begins_with("page:"):
			return _load_pdf_page_locator(target_path, sub_locator, prefer_image, allow_auto_image_fallback, max_side)
		if SIDECAR_EXTENSIONS.has(target_ext) and _is_sidecar_locator(sub_locator):
			return _load_sidecar_locator(target_path, sub_locator)
		return MediaLoadResult.failure(
			"unsupported",
			"UNSUPPORTED_FORMAT",
			Localization.t("media.err_compound_unsupported", {"sub_locator": sub_locator, "path": target_path}),
			target_path
		)

	return _load_direct_file(target_path)


func _load_csv_row_from_file(csv_path: String, row_key: String) -> MediaLoadResult:
	if row_key.is_empty():
		return MediaLoadResult.failure(
			"missing",
			"EMPTY_ROW_KEY",
			Localization.t("media.err_empty_row_key", {"path": csv_path}),
			csv_path
		)

	var mtime: int = _get_file_mtime(csv_path)
	var index_key: String = "file|" + AdapterUtils.normalize_path_key(csv_path)
	var cached_index: Dictionary = _get_csv_index(index_key, mtime)
	if not cached_index.is_empty():
		return _lookup_csv_index(cached_index, row_key, csv_path)

	var file: FileAccess = FileAccess.open(csv_path, FileAccess.READ)
	if file == null:
		return MediaLoadResult.failure(
			"missing",
			"FILE_OPEN_ERROR",
			Localization.t("media.err_csv_open", {"path": csv_path, "code": FileAccess.get_open_error()}),
			csv_path
		)
	if file.get_length() > MAX_READ_BYTES:
		file.close()
		return MediaLoadResult.failure(
			"unsupported",
			"FILE_TOO_LARGE",
			Localization.t("media.err_csv_too_large", {"path": csv_path}),
			csv_path
		)
	var raw_text: String = file.get_as_text()
	file.close()

	var built: Dictionary = _build_csv_index(raw_text, mtime)
	if bool(built.get("has_rows", false)):
		_put_csv_index(index_key, built)
		return _lookup_csv_index(built, row_key, csv_path)
	return MediaLoadResult.failure(
		"missing",
		"CSV_ROW_NOT_FOUND",
		Localization.t("media.err_csv_no_rows", {"path": csv_path}),
		csv_path
	)


func _parse_zip_row_locator(clean_locator: String) -> Dictionary:
	var payload: String = clean_locator.substr(8).strip_edges()
	var lowered: String = payload.to_lower()
	var csv_sep_idx: int = lowered.find(".csv:")
	if csv_sep_idx > 0:
		var split_at: int = csv_sep_idx + 4
		return {
			"entry_path": payload.substr(0, split_at).replace("\\", "/"),
			"row_key": payload.substr(split_at + 1).strip_edges(),
		}
	var sep_idx: int = payload.rfind(":")
	if sep_idx <= 0 or sep_idx >= payload.length() - 1:
		return {"entry_path": "", "row_key": ""}
	return {
		"entry_path": payload.substr(0, sep_idx).replace("\\", "/"),
		"row_key": payload.substr(sep_idx + 1).strip_edges(),
	}


func _load_zip_locator(zip_path: String, clean_locator: String) -> MediaLoadResult:
	if not FileAccess.file_exists(zip_path):
		return MediaLoadResult.failure(
			"missing",
			"FILE_NOT_FOUND",
			Localization.t("media.err_zip_not_found", {"path": zip_path}),
			zip_path
		)

	if zip_path.get_extension().to_lower() != "zip":
		return MediaLoadResult.failure(
			"unsupported",
			"UNSUPPORTED_FORMAT",
			Localization.t("media.err_zip_required", {"path": zip_path}),
			zip_path
		)

	var is_zip_row: bool = clean_locator.begins_with("zip_row:")
	var entry_path: String = ""
	var row_key: String = ""

	if is_zip_row:
		var parsed_zr: Dictionary = _parse_zip_row_locator(clean_locator)
		entry_path = str(parsed_zr.get("entry_path", ""))
		row_key = str(parsed_zr.get("row_key", ""))
		if entry_path.is_empty() or row_key.is_empty():
			return MediaLoadResult.failure(
				"missing",
				"INVALID_ZIP_LOCATOR",
				Localization.t("media.err_zip_malformed", {"locator": clean_locator}),
				zip_path
			)
	else:
		entry_path = clean_locator.substr(4).strip_edges().replace("\\", "/")

	if not _is_safe_relative_subpath(entry_path):
		return MediaLoadResult.failure(
			"missing",
			"INVALID_LOCATOR_PATH",
			Localization.t("media.err_zip_entry_blocked", {"entry": entry_path}),
			zip_path
		)

	var resolved_display: String = "%s#%s" % [zip_path, entry_path]
	var zip_mtime: int = _get_file_mtime(zip_path)
	if is_zip_row:
		var csv_key: String = "zip|%s|%s" % [AdapterUtils.normalize_path_key(zip_path), entry_path]
		var cached_csv: Dictionary = _get_csv_index(csv_key, zip_mtime)
		if not cached_csv.is_empty():
			return _lookup_csv_index(cached_csv, row_key, resolved_display)

	var zip_result: Dictionary = _acquire_zip_reader(zip_path, zip_mtime)
	if not bool(zip_result.get("ok", false)):
		return MediaLoadResult.failure(
			"missing",
			"ZIP_OPEN_FAILED",
			Localization.t("media.err_zip_open_failed", {"path": zip_path, "code": int(zip_result.get("error", FAILED))}),
			zip_path
		)

	var reader: ZIPReader = zip_result["reader"] as ZIPReader
	if not reader.file_exists(entry_path):
		return MediaLoadResult.failure(
			"missing",
			"ZIP_ENTRY_NOT_FOUND",
			Localization.t("media.err_zip_entry_not_found", {"entry": entry_path, "path": zip_path}),
			zip_path
		)

	var raw_bytes: PackedByteArray = reader.read_file(entry_path)
	if raw_bytes.size() > MAX_READ_BYTES:
		return MediaLoadResult.failure(
			"unsupported",
			"ENTRY_TOO_LARGE",
			Localization.t("media.err_entry_too_large", {"entry": entry_path, "bytes": raw_bytes.size()}),
			zip_path
		)

	var text_content: String = raw_bytes.get_string_from_utf8()
	if is_zip_row:
		var built: Dictionary = _build_csv_index(text_content, zip_mtime)
		if bool(built.get("has_rows", false)):
			var csv_store_key: String = "zip|%s|%s" % [AdapterUtils.normalize_path_key(zip_path), entry_path]
			_put_csv_index(csv_store_key, built)
			return _lookup_csv_index(built, row_key, resolved_display)
		return MediaLoadResult.failure(
			"missing",
			"CSV_ROW_NOT_FOUND",
			Localization.t("media.err_csv_no_rows", {"path": resolved_display}),
			resolved_display
		)

	return MediaLoadResult.success_text(resolved_display, AdapterUtils.strip_bom(text_content))


func _build_csv_index(raw_csv_text: String, mtime: int) -> Dictionary:
	var parsed_rows: Array[PackedStringArray] = AdapterUtils.parse_csv_text(raw_csv_text)
	if parsed_rows.size() < 2:
		return {"has_rows": false, "mtime": mtime}

	var headers: PackedStringArray = parsed_rows[0]
	var id_col_index: int = -1
	for col_idx: int in range(headers.size()):
		if AdapterUtils.ID_HEADERS.has(AdapterUtils.normalize_header_key(headers[col_idx])):
			id_col_index = col_idx
			break

	var by_id: Dictionary = {}
	var by_index: Array[String] = []
	for idx: int in range(1, parsed_rows.size()):
		var row: PackedStringArray = parsed_rows[idx]
		if AdapterUtils.is_csv_row_empty(row):
			continue
		var formatted: String = AdapterUtils.format_csv_row_as_text(headers, row)
		by_index.append(formatted)
		if id_col_index != -1 and id_col_index < row.size():
			var cell_key: String = row[id_col_index].strip_edges()
			if not cell_key.is_empty():
				if not by_id.has(cell_key):
					by_id[cell_key] = formatted
				if cell_key.begins_with("row:"):
					var stripped_key: String = cell_key.substr(4).strip_edges()
					if not stripped_key.is_empty() and not by_id.has(stripped_key):
						by_id[stripped_key] = formatted

	return {
		"has_rows": not by_index.is_empty(),
		"mtime": mtime,
		"by_id": by_id,
		"by_index": by_index,
	}


func _lookup_csv_index(index_data: Dictionary, row_key: String, resolved_display: String) -> MediaLoadResult:
	var by_id: Dictionary = index_data.get("by_id", {}) as Dictionary
	if by_id.has(row_key):
		return MediaLoadResult.success_text(resolved_display, str(by_id[row_key]))
	if by_id.has("row:" + row_key):
		return MediaLoadResult.success_text(resolved_display, str(by_id["row:" + row_key]))

	var by_index: Array = index_data.get("by_index", []) as Array
	if row_key.is_valid_int():
		var idx_1based: int = row_key.to_int()
		if idx_1based >= 1 and idx_1based <= by_index.size():
			return MediaLoadResult.success_text(resolved_display, str(by_index[idx_1based - 1]))

	return MediaLoadResult.failure(
		"missing",
		"CSV_ROW_NOT_FOUND",
		Localization.t("media.err_csv_row_not_found", {"row_key": row_key, "path": resolved_display}),
		resolved_display
	)


func _get_csv_index(key: String, expected_mtime: int) -> Dictionary:
	if not _csv_indexes.has(key):
		return {}
	var entry: Dictionary = _csv_indexes[key] as Dictionary
	if int(entry.get("mtime", -1)) != expected_mtime:
		_csv_indexes.erase(key)
		_csv_index_order.erase(key)
		return {}
	_touch_order(_csv_index_order, key)
	return entry


func _put_csv_index(key: String, index_data: Dictionary) -> void:
	if _csv_indexes.has(key):
		_csv_indexes[key] = index_data
		_touch_order(_csv_index_order, key)
		return
	while _csv_index_order.size() >= MAX_CSV_INDEX_ENTRIES:
		var oldest: String = _csv_index_order[0]
		_csv_index_order.remove_at(0)
		_csv_indexes.erase(oldest)
	_csv_indexes[key] = index_data
	_csv_index_order.append(key)


func _acquire_zip_reader(zip_path: String, zip_mtime: int) -> Dictionary:
	var key: String = AdapterUtils.normalize_path_key(zip_path)
	if _zip_readers.has(key):
		var entry: Dictionary = _zip_readers[key] as Dictionary
		if int(entry.get("mtime", -1)) == zip_mtime:
			_touch_order(_zip_order, key)
			return {"ok": true, "reader": entry["reader"]}
		_close_zip_key(key)

	var reader: ZIPReader = ZIPReader.new()
	var open_err: Error = reader.open(zip_path)
	if open_err != OK:
		return {"ok": false, "error": open_err}

	while _zip_order.size() >= MAX_OPEN_ZIPS:
		var oldest_key: String = _zip_order[0]
		_close_zip_key(oldest_key)

	_zip_readers[key] = {"reader": reader, "mtime": zip_mtime}
	_zip_order.append(key)
	return {"ok": true, "reader": reader}


func _close_zip_key(key: String) -> void:
	if _zip_readers.has(key):
		var entry: Dictionary = _zip_readers[key] as Dictionary
		var reader: ZIPReader = entry.get("reader", null) as ZIPReader
		if reader != null:
			reader.close()
		_zip_readers.erase(key)
	_zip_order.erase(key)


func _close_all_zip_readers() -> void:
	var keys: Array = _zip_readers.keys()
	for key_var: Variant in keys:
		var entry: Dictionary = _zip_readers[key_var] as Dictionary
		var reader: ZIPReader = entry.get("reader", null) as ZIPReader
		if reader != null:
			reader.close()
	_zip_readers.clear()
	_zip_order.clear()


func _load_from_directory_locator(dir_path: String, clean_locator: String) -> MediaLoadResult:
	if not clean_locator.begins_with("page:"):
		return MediaLoadResult.failure(
			"missing",
			"UNRESOLVED_DIRECTORY_LOCATOR",
			Localization.t("media.err_unresolved_dir_locator", {"locator": clean_locator, "dir": dir_path}),
			dir_path
		)

	var page_token: String = clean_locator.substr(5).strip_edges()
	if page_token.is_empty():
		return MediaLoadResult.failure(
			"missing",
			"EMPTY_PAGE_TOKEN",
			Localization.t("media.err_empty_page_token", {"dir": dir_path}),
			dir_path
		)

	var prefixes: Array[String] = [page_token, "page_" + page_token]
	for prefix: String in prefixes:
		for ext: String in DIRECT_CANDIDATE_EXTENSIONS:
			var candidate: String = dir_path.path_join("%s.%s" % [prefix, ext])
			if _file_or_resource_exists(candidate):
				return _load_direct_file(candidate)

	return MediaLoadResult.failure(
		"missing",
		"PAGE_FILE_NOT_FOUND",
		Localization.t("media.err_page_file_not_found", {"locator": clean_locator, "dir": dir_path}),
		dir_path
	)


func _load_direct_file(path: String) -> MediaLoadResult:
	var ext: String = path.get_extension().to_lower()
	if IMAGE_EXTENSIONS.has(ext):
		var access_path: String = _resolve_access_path(path)
		var loaded_image: Image = null
		if FileAccess.file_exists(access_path):
			loaded_image = Image.load_from_file(access_path)
		if (loaded_image == null or loaded_image.is_empty()) and access_path.begins_with("res://") and ResourceLoader.exists(access_path):
			var res: Resource = ResourceLoader.load(access_path)
			if res is Texture2D:
				loaded_image = (res as Texture2D).get_image()
			elif res is Image:
				loaded_image = res as Image
		if loaded_image == null or loaded_image.is_empty():
			return MediaLoadResult.failure(
				"unsupported",
				"IMAGE_DECODE_ERROR",
				Localization.t("media.err_image_decode", {"path": path}),
				path
			)
		return MediaLoadResult.success_image(path, loaded_image)

	if TEXT_EXTENSIONS.has(ext):
		var file: FileAccess = FileAccess.open(path, FileAccess.READ)
		if file == null:
			return MediaLoadResult.failure(
				"missing",
				"FILE_OPEN_ERROR",
				Localization.t("media.err_text_open", {"path": path, "code": FileAccess.get_open_error()}),
				path
			)
		if file.get_length() > MAX_READ_BYTES:
			file.close()
			return MediaLoadResult.failure(
				"unsupported",
				"FILE_TOO_LARGE",
				Localization.t("media.err_text_too_large", {"path": path}),
				path
			)
		var content: String = AdapterUtils.strip_bom(file.get_as_text())
		file.close()
		return MediaLoadResult.success_text(path, content)

	var ext_label: String = "." + ext if not ext.is_empty() else Localization.t("media.err_no_extension")
	return MediaLoadResult.failure(
		"unsupported",
		"UNSUPPORTED_FORMAT",
		Localization.t("media.err_unsupported_format", {"ext": ext_label, "path": path}),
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


func _pdf_image_suffix(max_side: int) -> String:
	if max_side == SidecarRunner.DEFAULT_RENDER_MAX_SIDE:
		return ":img"
	return ":img:%d" % max_side


func _lookup_pdf_cache(
	base_key: String,
	prefer_image: bool,
	allow_auto_image_fallback: bool,
	max_side: int,
	touch_lru: bool
) -> MediaLoadResult:
	var img_key: String = base_key + _pdf_image_suffix(max_side)
	if prefer_image:
		if _cache.has(img_key):
			if touch_lru:
				_touch_cache_key(img_key)
			return _cache[img_key] as MediaLoadResult
		return null

	var txt_key: String = base_key + ":txt"
	if _cache.has(txt_key):
		if touch_lru:
			_touch_cache_key(txt_key)
		return _cache[txt_key] as MediaLoadResult

	if allow_auto_image_fallback:
		if _cache.has(img_key):
			var cached_img: MediaLoadResult = _cache[img_key] as MediaLoadResult
			if cached_img != null and (
				cached_img.text_content == AUTO_SCANNED_IMAGE_NOTE
				or cached_img.text_content == Localization.t("media.auto_scanned_note")
			):
				if touch_lru:
					_touch_cache_key(img_key)
				return cached_img

	return null


func _load_pdf_page_locator(
	raw_path: String,
	clean_locator: String,
	prefer_image: bool,
	allow_auto_image_fallback: bool,
	max_side: int
) -> MediaLoadResult:
	var page_token: String = clean_locator.substr(5).strip_edges() if clean_locator.begins_with("page:") else ""
	if not page_token.is_valid_int() or page_token.to_int() < 1:
		return MediaLoadResult.failure(
			"missing",
			"LOCATOR_NOT_FOUND",
			Localization.t("media.err_invalid_pdf_locator", {"locator": clean_locator}),
			raw_path
		)

	var page_num: int = page_token.to_int()
	var data: Dictionary = SidecarRunner.read_pdf_page(
		raw_path,
		page_num,
		prefer_image,
		max_side,
		allow_auto_image_fallback
	)
	if not bool(data.get("ok", false)):
		return _build_sidecar_failure(data, raw_path)

	var kind: String = str(data.get("kind", "text"))
	if kind == "image":
		var loaded_image: Image = data.get("image", null) as Image
		if loaded_image == null or loaded_image.is_empty():
			return MediaLoadResult.failure(
				"unsupported",
				"IMAGE_DECODE_ERROR",
				Localization.t("media.err_pdf_image_decode", {"path": raw_path, "locator": clean_locator}),
				raw_path
			)
		var img_result: MediaLoadResult = MediaLoadResult.success_image(
			"%s#%s" % [raw_path, clean_locator],
			loaded_image
		)
		if bool(data.get("auto_scanned", false)):
			img_result.text_content = Localization.t("media.auto_scanned_note")
		return img_result

	return _format_sidecar_text_result(data, raw_path, clean_locator)


func _load_sidecar_locator(raw_path: String, clean_locator: String) -> MediaLoadResult:
	var data: Dictionary = SidecarRunner.read(raw_path, clean_locator)
	if not bool(data.get("ok", false)):
		return _build_sidecar_failure(data, raw_path)
	return _format_sidecar_text_result(data, raw_path, clean_locator)


func _build_sidecar_failure(data: Dictionary, raw_path: String) -> MediaLoadResult:
	var err_code: String = str(data.get("error_code", "SIDECAR_ERROR"))
	var err_msg: String = str(data.get("error_message", Localization.t("media.err_sidecar_default")))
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
				warnings_lines.append(Localization.t("media.warning_prefix", {"text": w_text}))

	var blocks: PackedStringArray = PackedStringArray()
	if not warnings_lines.is_empty():
		blocks.append("\n".join(warnings_lines))
	if not content.is_empty():
		blocks.append(content)
	elif warnings_lines.is_empty():
		blocks.append(Localization.t("media.empty_text_content"))
	if is_truncated:
		blocks.append("\n" + Localization.t("media.truncated_notice"))

	return MediaLoadResult.success_text("%s#%s" % [raw_path, clean_locator], "\n\n".join(blocks))


func _is_safe_relative_subpath(rel_path: String) -> bool:
	if rel_path.is_empty() or rel_path.begins_with("/") or rel_path.contains(":"):
		return false
	for segment: String in rel_path.split("/"):
		if segment.is_empty() or segment == "." or segment == "..":
			return false
	return true


func _get_file_mtime(path: String) -> int:
	var access_path: String = _resolve_access_path(path)
	if not FileAccess.file_exists(access_path):
		return -1
	return FileAccess.get_modified_time(access_path)


func _file_or_resource_exists(path: String) -> bool:
	if FileAccess.file_exists(path):
		return true
	var clean: String = AdapterUtils.normalize_slashes(path)
	if clean.begins_with("res://") and IMAGE_EXTENSIONS.has(clean.get_extension().to_lower()):
		return ResourceLoader.exists(clean)
	return false


func _directory_exists(path: String) -> bool:
	return DirAccess.dir_exists_absolute(_resolve_access_path(path))


func _resolve_access_path(path: String) -> String:
	var clean: String = AdapterUtils.normalize_slashes(path)
	if clean.begins_with("res://") or clean.begins_with("user://"):
		return clean
	return AdapterUtils.to_filesystem_path(clean)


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
	_touch_order(_cache_order, key)


func _touch_order(order_list: Array[String], key: String) -> void:
	var idx: int = order_list.find(key)
	if idx != -1:
		order_list.remove_at(idx)
	order_list.append(key)
