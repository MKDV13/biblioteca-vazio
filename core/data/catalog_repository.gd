class_name CatalogRepository
extends RefCounted

const SUPPORTED_SCHEMA_VERSION: String = "1.0.0"
const SAMPLE_CATALOG_PATH: String = "res://data/sample_library.json"
const USER_CATALOG_PATH: String = "user://library.json"
const COMPACT_JSON_ANCHOR_THRESHOLD: int = 1000
const BACKUP_SUFFIX: String = ".bak"
const TEMP_SUFFIX: String = ".tmp"

var last_recovered_from_backup: bool = false
var last_recovery_source_path: String = ""
var last_recovery_error_code: String = ""


static func normalize_tag(raw_tag: String) -> String:
	var cleaned: String = raw_tag.strip_edges().to_lower()
	while cleaned.begins_with("#"):
		cleaned = cleaned.substr(1).strip_edges()
	return cleaned


static func normalize_tags(raw_tags: Array) -> Array[String]:
	var normalized: Array[String] = []
	var seen: Dictionary = {}
	for entry: Variant in raw_tags:
		if not (entry is String):
			continue
		var tag: String = normalize_tag(entry as String)
		if tag.is_empty() or seen.has(tag):
			continue
		seen[tag] = true
		normalized.append(tag)
	return normalized


func load_default() -> CatalogLoadResult:
	last_recovered_from_backup = false
	last_recovery_source_path = ""
	last_recovery_error_code = ""

	if FileAccess.file_exists(USER_CATALOG_PATH):
		var user_result: CatalogLoadResult = load_from_path(USER_CATALOG_PATH, true)
		user_result.is_sample_fallback = false
		return user_result

	var backup_path: String = USER_CATALOG_PATH + BACKUP_SUFFIX
	if FileAccess.file_exists(backup_path):
		var bak_result: CatalogLoadResult = load_from_path(backup_path, false)
		if bak_result.ok and bak_result.snapshot != null:
			last_recovered_from_backup = true
			last_recovery_source_path = backup_path
			last_recovery_error_code = "FILE_NOT_FOUND"
			bak_result.is_sample_fallback = false
			return bak_result

	var sample_result: CatalogLoadResult = load_from_path(SAMPLE_CATALOG_PATH, false)
	sample_result.is_sample_fallback = true
	return sample_result


func load_from_path(path: String, allow_backup_fallback: bool = true) -> CatalogLoadResult:
	if allow_backup_fallback:
		last_recovered_from_backup = false
		last_recovery_source_path = ""
		last_recovery_error_code = ""

	if path.strip_edges().is_empty():
		return CatalogLoadResult.failure("EMPTY_PATH", Localization.t("catalog.err_empty_path"), path)

	if not FileAccess.file_exists(path):
		return CatalogLoadResult.failure(
			"FILE_NOT_FOUND",
			Localization.t("catalog.err_file_not_found", {"path": path}),
			path
		)

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return CatalogLoadResult.failure(
			"FILE_OPEN_ERROR",
			Localization.t("catalog.err_file_open", {"path": path, "code": FileAccess.get_open_error()}),
			path
		)

	var raw_text: String = file.get_as_text()
	file.close()
	var result: CatalogLoadResult = parse_json_text(raw_text, path)

	if not result.ok and allow_backup_fallback and (result.error_code == "EMPTY_CONTENT" or result.error_code == "INVALID_JSON"):
		var backup_path: String = path + BACKUP_SUFFIX
		if FileAccess.file_exists(backup_path):
			var bak_result: CatalogLoadResult = load_from_path(backup_path, false)
			if bak_result.ok and bak_result.snapshot != null:
				last_recovered_from_backup = true
				last_recovery_source_path = backup_path
				last_recovery_error_code = result.error_code
				return bak_result

	return result


func parse_json_text(raw_text: String, origin_path: String = "") -> CatalogLoadResult:
	if raw_text.strip_edges().is_empty():
		return CatalogLoadResult.failure("EMPTY_CONTENT", Localization.t("catalog.err_empty_content"), origin_path)

	var json: JSON = JSON.new()
	var parse_error: Error = json.parse(raw_text)
	if parse_error != OK:
		return CatalogLoadResult.failure(
			"INVALID_JSON",
			Localization.t("catalog.err_invalid_json", {"line": json.get_error_line(), "message": json.get_error_message()}),
			origin_path
		)

	var root_variant: Variant = json.data
	if not (root_variant is Dictionary):
		return CatalogLoadResult.failure(
			"INVALID_ROOT",
			Localization.t("catalog.err_invalid_root"),
			origin_path
		)

	var root: Dictionary = root_variant as Dictionary
	var schema_variant: Variant = root.get("schema_version", null)
	if not (schema_variant is String):
		return CatalogLoadResult.failure(
			"MISSING_SCHEMA_VERSION",
			Localization.t("catalog.err_missing_schema"),
			origin_path
		)

	var schema_version: String = (schema_variant as String).strip_edges()
	if schema_version != SUPPORTED_SCHEMA_VERSION:
		return CatalogLoadResult.failure(
			"UNSUPPORTED_SCHEMA_VERSION",
			Localization.t("catalog.err_unsupported_schema", {"found": schema_version, "expected": SUPPORTED_SCHEMA_VERSION}),
			origin_path
		)

	var library_id: String = _read_optional_string(root, "library_id")
	var updated_at: String = _read_optional_string(root, "updated_at")

	var raw_sources_variant: Variant = root.get("sources", null)
	if not (raw_sources_variant is Array):
		return CatalogLoadResult.failure(
			"INVALID_SOURCES",
			Localization.t("catalog.err_invalid_sources"),
			origin_path
		)

	var raw_anchors_variant: Variant = root.get("anchors", null)
	if not (raw_anchors_variant is Array):
		return CatalogLoadResult.failure(
			"INVALID_ANCHORS",
			Localization.t("catalog.err_invalid_anchors"),
			origin_path
		)

	var parsed_sources: Array[SourceRecord] = []
	var seen_source_ids: Dictionary = {}
	var raw_sources: Array = raw_sources_variant as Array
	for idx: int in range(raw_sources.size()):
		var entry: Variant = raw_sources[idx]
		if not (entry is Dictionary):
			return CatalogLoadResult.failure(
				"INVALID_SOURCE_ENTRY",
				Localization.t("catalog.err_source_not_object", {"index": idx}),
				origin_path
			)
		var source_dict: Dictionary = entry as Dictionary
		var source_error: String = _validate_source_dict(source_dict, idx)
		if not source_error.is_empty():
			return CatalogLoadResult.failure("INVALID_SOURCE_ENTRY", source_error, origin_path)

		var source_id: String = (source_dict["id"] as String).strip_edges()
		if seen_source_ids.has(source_id):
			return CatalogLoadResult.failure(
				"DUPLICATE_SOURCE_ID",
				Localization.t("catalog.err_duplicate_source_id", {"id": source_id}),
				origin_path
			)

		var source_record: SourceRecord = SourceRecord.new(
			source_id,
			(source_dict["title"] as String).strip_edges(),
			(source_dict["type"] as String).strip_edges(),
			_read_int(source_dict.get("year", 0)),
			_read_optional_string(source_dict, "date"),
			(source_dict["path"] as String).strip_edges(),
			_read_int(source_dict.get("item_count", 0)),
			(source_dict["locator_kind"] as String).strip_edges(),
			_read_optional_string(source_dict, "dominant_color"),
			_read_optional_string(source_dict, "description")
		)
		seen_source_ids[source_id] = true
		parsed_sources.append(source_record)

	var parsed_anchors: Array[AnchorRecord] = []
	var seen_anchor_ids: Dictionary = {}
	var raw_anchors: Array = raw_anchors_variant as Array
	for idx: int in range(raw_anchors.size()):
		var entry: Variant = raw_anchors[idx]
		if not (entry is Dictionary):
			return CatalogLoadResult.failure(
				"INVALID_ANCHOR_ENTRY",
				Localization.t("catalog.err_anchor_not_object", {"index": idx}),
				origin_path
			)
		var anchor_dict: Dictionary = entry as Dictionary
		var anchor_error: String = _validate_anchor_dict(anchor_dict, idx)
		if not anchor_error.is_empty():
			return CatalogLoadResult.failure("INVALID_ANCHOR_ENTRY", anchor_error, origin_path)

		var anchor_id: String = (anchor_dict["id"] as String).strip_edges()
		if seen_anchor_ids.has(anchor_id):
			return CatalogLoadResult.failure(
				"DUPLICATE_ANCHOR_ID",
				Localization.t("catalog.err_duplicate_anchor_id", {"id": anchor_id}),
				origin_path
			)

		var source_id: String = (anchor_dict["source_id"] as String).strip_edges()
		if not seen_source_ids.has(source_id):
			return CatalogLoadResult.failure(
				"ORPHAN_ANCHOR_SOURCE",
				Localization.t("catalog.err_orphan_anchor_source", {"anchor_id": anchor_id, "source_id": source_id}),
				origin_path
			)

		var raw_tags: Array = []
		if anchor_dict.has("tags"):
			raw_tags = anchor_dict["tags"] as Array

		var meta_dict: Dictionary = {}
		if anchor_dict.has("meta"):
			meta_dict = anchor_dict["meta"] as Dictionary

		var anchor_record: AnchorRecord = AnchorRecord.new(
			anchor_id,
			source_id,
			(anchor_dict["locator"] as String).strip_edges(),
			(anchor_dict["title"] as String).strip_edges(),
			_read_optional_string(anchor_dict, "date"),
			_read_optional_string(anchor_dict, "note"),
			normalize_tags(raw_tags),
			meta_dict
		)
		seen_anchor_ids[anchor_id] = true
		parsed_anchors.append(anchor_record)

	var snapshot: CatalogSnapshot = CatalogSnapshot.new(
		schema_version,
		library_id,
		updated_at,
		parsed_sources,
		parsed_anchors
	)
	return CatalogLoadResult.success(snapshot, origin_path, false)


static func write_text_file_atomic(target_path: String, content: String, keep_backup: bool = true) -> int:
	var clean_target: String = target_path.strip_edges()
	if clean_target.is_empty():
		return ERR_INVALID_PARAMETER

	var abs_target: String = clean_target
	if clean_target.begins_with("user://") or clean_target.begins_with("res://"):
		abs_target = ProjectSettings.globalize_path(clean_target)

	var parent_dir: String = abs_target.get_base_dir()
	if not parent_dir.is_empty() and not DirAccess.dir_exists_absolute(parent_dir):
		var mkdir_err: Error = DirAccess.make_dir_recursive_absolute(parent_dir)
		if mkdir_err != OK:
			return mkdir_err

	var abs_tmp: String = abs_target + TEMP_SUFFIX
	var abs_bak: String = abs_target + BACKUP_SUFFIX

	var file: FileAccess = FileAccess.open(abs_tmp, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()

	var store_ok: bool = file.store_string(content)
	file.flush()
	var file_err: Error = file.get_error()
	file.close()

	if not store_ok or file_err != OK:
		if FileAccess.file_exists(abs_tmp):
			DirAccess.remove_absolute(abs_tmp)
		return file_err if file_err != OK else ERR_FILE_CANT_WRITE

	if FileAccess.file_exists(abs_target):
		if keep_backup:
			if FileAccess.file_exists(abs_bak):
				var rm_bak_err: Error = DirAccess.remove_absolute(abs_bak)
				if rm_bak_err != OK:
					if FileAccess.file_exists(abs_tmp):
						DirAccess.remove_absolute(abs_tmp)
					return rm_bak_err

			var to_bak_err: Error = DirAccess.rename_absolute(abs_target, abs_bak)
			if to_bak_err != OK:
				if FileAccess.file_exists(abs_tmp):
					DirAccess.remove_absolute(abs_tmp)
				return to_bak_err

			var promote_err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
			if promote_err != OK:
				if FileAccess.file_exists(abs_bak) and not FileAccess.file_exists(abs_target):
					DirAccess.rename_absolute(abs_bak, abs_target)
				if FileAccess.file_exists(abs_tmp):
					DirAccess.remove_absolute(abs_tmp)
				return promote_err
		else:
			var abs_prev: String = abs_target + ".prev"
			if FileAccess.file_exists(abs_prev):
				var rm_prev_err: Error = DirAccess.remove_absolute(abs_prev)
				if rm_prev_err != OK:
					if FileAccess.file_exists(abs_tmp):
						DirAccess.remove_absolute(abs_tmp)
					return rm_prev_err

			var to_prev_err: Error = DirAccess.rename_absolute(abs_target, abs_prev)
			if to_prev_err != OK:
				if FileAccess.file_exists(abs_tmp):
					DirAccess.remove_absolute(abs_tmp)
				return to_prev_err

			var promote_err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
			if promote_err != OK:
				if FileAccess.file_exists(abs_prev) and not FileAccess.file_exists(abs_target):
					DirAccess.rename_absolute(abs_prev, abs_target)
				if FileAccess.file_exists(abs_tmp):
					DirAccess.remove_absolute(abs_tmp)
				return promote_err

			if FileAccess.file_exists(abs_prev):
				DirAccess.remove_absolute(abs_prev)
	else:
		var create_err: Error = DirAccess.rename_absolute(abs_tmp, abs_target)
		if create_err != OK:
			if FileAccess.file_exists(abs_tmp):
				DirAccess.remove_absolute(abs_tmp)
			return create_err

	return OK


func save_user_catalog(snapshot: CatalogSnapshot, path: String = USER_CATALOG_PATH) -> Error:
	if snapshot == null:
		return ERR_INVALID_PARAMETER
	if path.strip_edges().is_empty():
		return ERR_INVALID_PARAMETER
	if snapshot.schema_version != SUPPORTED_SCHEMA_VERSION:
		return ERR_INVALID_DATA

	var payload: Dictionary = snapshot.to_dict()
	var serialized: String = ""
	if snapshot.anchors.size() >= COMPACT_JSON_ANCHOR_THRESHOLD:
		serialized = JSON.stringify(payload)
	else:
		serialized = JSON.stringify(payload, "  ")
	return write_text_file_atomic(path, serialized, true) as Error


func _validate_source_dict(source_dict: Dictionary, idx: int) -> String:
	var required_strings: Array[String] = ["id", "title", "type", "path", "locator_kind"]
	for key: String in required_strings:
		var value: Variant = source_dict.get(key, null)
		if not (value is String) or (value as String).strip_edges().is_empty():
			return Localization.t("catalog.err_source_req_string", {"index": idx, "field": key})

	if source_dict.has("year") and not _is_int_compatible(source_dict["year"]):
		return Localization.t("catalog.err_source_year_int", {"index": idx})
	if source_dict.has("item_count"):
		if not _is_int_compatible(source_dict["item_count"]) or _read_int(source_dict["item_count"]) < 0:
			return Localization.t("catalog.err_source_item_count", {"index": idx})

	var optional_strings: Array[String] = ["date", "dominant_color", "description"]
	for key: String in optional_strings:
		if source_dict.has(key) and not (source_dict[key] is String):
			return Localization.t("catalog.err_source_opt_string", {"index": idx, "field": key})

	return ""


func _validate_anchor_dict(anchor_dict: Dictionary, idx: int) -> String:
	var required_strings: Array[String] = ["id", "source_id", "locator", "title"]
	for key: String in required_strings:
		var value: Variant = anchor_dict.get(key, null)
		if not (value is String) or (value as String).strip_edges().is_empty():
			return Localization.t("catalog.err_anchor_req_string", {"index": idx, "field": key})

	var optional_strings: Array[String] = ["date", "note"]
	for key: String in optional_strings:
		if anchor_dict.has(key) and not (anchor_dict[key] is String):
			return Localization.t("catalog.err_anchor_opt_string", {"index": idx, "field": key})

	if anchor_dict.has("tags"):
		var tags_variant: Variant = anchor_dict["tags"]
		if not (tags_variant is Array):
			return Localization.t("catalog.err_anchor_tags_array", {"index": idx})
		for tag_entry: Variant in (tags_variant as Array):
			if not (tag_entry is String):
				return Localization.t("catalog.err_anchor_tags_item", {"index": idx})

	if anchor_dict.has("meta") and not (anchor_dict["meta"] is Dictionary):
		return Localization.t("catalog.err_anchor_meta_dict", {"index": idx})

	return ""


func _read_optional_string(data: Dictionary, key: String) -> String:
	if not data.has(key):
		return ""
	var value: Variant = data[key]
	if value is String:
		return (value as String).strip_edges()
	return ""


func _is_int_compatible(value: Variant) -> bool:
	return value is int or value is float


func _read_int(value: Variant) -> int:
	if value is int:
		return value as int
	if value is float:
		return int(value as float)
	return 0