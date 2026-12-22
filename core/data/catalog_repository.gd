class_name CatalogRepository
extends RefCounted

const SUPPORTED_SCHEMA_VERSION: String = "1.0.0"
const SAMPLE_CATALOG_PATH: String = "res://data/sample_library.json"
const USER_CATALOG_PATH: String = "user://library.json"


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
	if FileAccess.file_exists(USER_CATALOG_PATH):
		var user_result: CatalogLoadResult = load_from_path(USER_CATALOG_PATH)
		user_result.is_sample_fallback = false
		return user_result

	var sample_result: CatalogLoadResult = load_from_path(SAMPLE_CATALOG_PATH)
	sample_result.is_sample_fallback = true
	return sample_result


func load_from_path(path: String) -> CatalogLoadResult:
	if path.strip_edges().is_empty():
		return CatalogLoadResult.failure("EMPTY_PATH", "Caminho do catálogo vazio.", path)

	if not FileAccess.file_exists(path):
		return CatalogLoadResult.failure(
			"FILE_NOT_FOUND",
			"Arquivo de catálogo não encontrado: %s" % path,
			path
		)

	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return CatalogLoadResult.failure(
			"FILE_OPEN_ERROR",
			"Falha ao abrir catálogo (%s): código %d" % [path, FileAccess.get_open_error()],
			path
		)

	var raw_text: String = file.get_as_text()
	file.close()
	return parse_json_text(raw_text, path)


func parse_json_text(raw_text: String, origin_path: String = "") -> CatalogLoadResult:
	if raw_text.strip_edges().is_empty():
		return CatalogLoadResult.failure("EMPTY_CONTENT", "Conteúdo JSON do catálogo está vazio.", origin_path)

	var json: JSON = JSON.new()
	var parse_error: Error = json.parse(raw_text)
	if parse_error != OK:
		return CatalogLoadResult.failure(
			"INVALID_JSON",
			"JSON inválido na linha %d: %s" % [json.get_error_line(), json.get_error_message()],
			origin_path
		)

	var root_variant: Variant = json.data
	if not (root_variant is Dictionary):
		return CatalogLoadResult.failure(
			"INVALID_ROOT",
			"A raiz do catálogo deve ser um objeto JSON.",
			origin_path
		)

	var root: Dictionary = root_variant as Dictionary
	var schema_variant: Variant = root.get("schema_version", null)
	if not (schema_variant is String):
		return CatalogLoadResult.failure(
			"MISSING_SCHEMA_VERSION",
			"Campo 'schema_version' ausente ou inválido.",
			origin_path
		)

	var schema_version: String = (schema_variant as String).strip_edges()
	if schema_version != SUPPORTED_SCHEMA_VERSION:
		return CatalogLoadResult.failure(
			"UNSUPPORTED_SCHEMA_VERSION",
			"Versão de schema incompatível: '%s' (esperada '%s')." % [schema_version, SUPPORTED_SCHEMA_VERSION],
			origin_path
		)

	var library_id: String = _read_optional_string(root, "library_id")
	var updated_at: String = _read_optional_string(root, "updated_at")

	var raw_sources_variant: Variant = root.get("sources", null)
	if not (raw_sources_variant is Array):
		return CatalogLoadResult.failure(
			"INVALID_SOURCES",
			"Campo 'sources' deve ser uma lista.",
			origin_path
		)

	var raw_anchors_variant: Variant = root.get("anchors", null)
	if not (raw_anchors_variant is Array):
		return CatalogLoadResult.failure(
			"INVALID_ANCHORS",
			"Campo 'anchors' deve ser uma lista.",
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
				"Item sources[%d] deve ser um objeto JSON." % idx,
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
				"ID de source duplicado: '%s'." % source_id,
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
				"Item anchors[%d] deve ser um objeto JSON." % idx,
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
				"ID de anchor duplicado: '%s'." % anchor_id,
				origin_path
			)

		var source_id: String = (anchor_dict["source_id"] as String).strip_edges()
		if not seen_source_ids.has(source_id):
			return CatalogLoadResult.failure(
				"ORPHAN_ANCHOR_SOURCE",
				"Anchor '%s' referencia source_id inexistente: '%s'." % [anchor_id, source_id],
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


func save_user_catalog(snapshot: CatalogSnapshot, path: String = USER_CATALOG_PATH) -> Error:
	if snapshot == null:
		return ERR_INVALID_PARAMETER
	if path.strip_edges().is_empty():
		return ERR_INVALID_PARAMETER
	if snapshot.schema_version != SUPPORTED_SCHEMA_VERSION:
		return ERR_INVALID_DATA

	var payload: Dictionary = snapshot.to_dict()
	var serialized: String = JSON.stringify(payload, "  ")
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()

	file.store_string(serialized)
	file.close()
	return OK


func _validate_source_dict(source_dict: Dictionary, idx: int) -> String:
	var required_strings: Array[String] = ["id", "title", "type", "path", "locator_kind"]
	for key: String in required_strings:
		var value: Variant = source_dict.get(key, null)
		if not (value is String) or (value as String).strip_edges().is_empty():
			return "sources[%d].%s deve ser string não vazia." % [idx, key]

	if source_dict.has("year") and not _is_int_compatible(source_dict["year"]):
		return "sources[%d].year deve ser numérico." % idx
	if source_dict.has("item_count"):
		if not _is_int_compatible(source_dict["item_count"]) or _read_int(source_dict["item_count"]) < 0:
			return "sources[%d].item_count deve ser inteiro >= 0." % idx

	var optional_strings: Array[String] = ["date", "dominant_color", "description"]
	for key: String in optional_strings:
		if source_dict.has(key) and not (source_dict[key] is String):
			return "sources[%d].%s deve ser string." % [idx, key]

	return ""


func _validate_anchor_dict(anchor_dict: Dictionary, idx: int) -> String:
	var required_strings: Array[String] = ["id", "source_id", "locator", "title"]
	for key: String in required_strings:
		var value: Variant = anchor_dict.get(key, null)
		if not (value is String) or (value as String).strip_edges().is_empty():
			return "anchors[%d].%s deve ser string não vazia." % [idx, key]

	var optional_strings: Array[String] = ["date", "note"]
	for key: String in optional_strings:
		if anchor_dict.has(key) and not (anchor_dict[key] is String):
			return "anchors[%d].%s deve ser string." % [idx, key]

	if anchor_dict.has("tags"):
		var tags_variant: Variant = anchor_dict["tags"]
		if not (tags_variant is Array):
			return "anchors[%d].tags deve ser lista de strings." % idx
		for tag_entry: Variant in (tags_variant as Array):
			if not (tag_entry is String):
				return "anchors[%d].tags contém item não-string." % idx

	if anchor_dict.has("meta") and not (anchor_dict["meta"] is Dictionary):
		return "anchors[%d].meta deve ser objeto JSON." % idx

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