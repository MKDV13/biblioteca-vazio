class_name CatalogEditor
extends RefCounted

const USER_ANCHOR_PREFIX: String = "anc_user_"
const POSTIT_ANCHOR_PREFIX: String = "anc_postit_"
const POSTIT_DEFAULT_TITLE: String = "Post-it"
const POSTIT_TITLE_MAX_CHARS: int = 48


static func clone_snapshot(snapshot: CatalogSnapshot) -> CatalogSnapshot:
	if snapshot == null:
		return null

	var cloned_sources: Array[SourceRecord] = []
	for source: SourceRecord in snapshot.sources:
		if source == null:
			continue
		cloned_sources.append(SourceRecord.new(
			source.id,
			source.title,
			source.type,
			source.year,
			source.date,
			source.path,
			source.item_count,
			source.locator_kind,
			source.dominant_color,
			source.description
		))

	var cloned_anchors: Array[AnchorRecord] = []
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		cloned_anchors.append(AnchorRecord.new(
			anchor.id,
			anchor.source_id,
			anchor.locator,
			anchor.title,
			anchor.date,
			anchor.note,
			anchor.tags.duplicate(),
			anchor.meta.duplicate(true)
		))

	return CatalogSnapshot.new(
		snapshot.schema_version,
		snapshot.library_id,
		snapshot.updated_at,
		cloned_sources,
		cloned_anchors
	)


static func clone_snapshot_cow(snapshot: CatalogSnapshot) -> CatalogSnapshot:
	if snapshot == null:
		return null

	return CatalogSnapshot.new(
		snapshot.schema_version,
		snapshot.library_id,
		snapshot.updated_at,
		snapshot.sources,
		snapshot.anchors
	)


static func upsert_anchor(
	snapshot: CatalogSnapshot,
	anchor_id: String,
	source_id: String,
	locator: String,
	title: String,
	date_text: String,
	note: String,
	raw_tags: Array,
	meta: Dictionary = {}
) -> AnchorMutationResult:
	if snapshot == null:
		return AnchorMutationResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var clean_source_id: String = source_id.strip_edges()
	if clean_source_id.is_empty() or snapshot.get_source(clean_source_id) == null:
		return AnchorMutationResult.failure(
			"UNKNOWN_SOURCE",
			"Fonte inexistente no catálogo: '%s'." % clean_source_id
		)

	var clean_locator: String = locator.strip_edges()
	if clean_locator.is_empty():
		return AnchorMutationResult.failure("EMPTY_LOCATOR", "Locator do post-it não pode ser vazio.")

	var clean_title: String = title.strip_edges()
	if clean_title.is_empty():
		return AnchorMutationResult.failure("EMPTY_TITLE", "Título do post-it não pode ser vazio.")

	var next_snapshot: CatalogSnapshot = clone_snapshot_cow(snapshot)
	var clean_anchor_id: String = anchor_id.strip_edges()
	if clean_anchor_id.is_empty():
		clean_anchor_id = _generate_next_anchor_id(next_snapshot.anchors)

	var normalized_tags: Array[String] = CatalogRepository.normalize_tags(raw_tags)
	var clean_date: String = date_text.strip_edges()
	var clean_note: String = note.strip_edges()

	var existing_index: int = _find_anchor_index(next_snapshot.anchors, clean_anchor_id)
	var final_meta: Dictionary = meta.duplicate(true)
	if existing_index != -1:
		var existing_anchor: AnchorRecord = next_snapshot.anchors[existing_index]
		if meta.is_empty() and existing_anchor != null:
			final_meta = existing_anchor.meta.duplicate(true)
		next_snapshot.anchors[existing_index] = AnchorRecord.new(
			clean_anchor_id,
			clean_source_id,
			clean_locator,
			clean_title,
			clean_date,
			clean_note,
			normalized_tags,
			final_meta
		)
	else:
		next_snapshot.anchors.append(AnchorRecord.new(
			clean_anchor_id,
			clean_source_id,
			clean_locator,
			clean_title,
			clean_date,
			clean_note,
			normalized_tags,
			final_meta
		))

	next_snapshot.updated_at = _now_utc_iso8601()
	return AnchorMutationResult.success(next_snapshot, clean_anchor_id)


static func delete_anchor(snapshot: CatalogSnapshot, anchor_id: String) -> AnchorMutationResult:
	if snapshot == null:
		return AnchorMutationResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var clean_anchor_id: String = anchor_id.strip_edges()
	if clean_anchor_id.is_empty():
		return AnchorMutationResult.failure("ANCHOR_NOT_FOUND", "ID do post-it vazio.")

	var next_snapshot: CatalogSnapshot = clone_snapshot_cow(snapshot)
	var existing_index: int = _find_anchor_index(next_snapshot.anchors, clean_anchor_id)
	if existing_index == -1:
		return AnchorMutationResult.failure(
			"ANCHOR_NOT_FOUND",
			"Post-it não encontrado: '%s'." % clean_anchor_id,
			clean_anchor_id
		)

	next_snapshot.anchors.remove_at(existing_index)
	next_snapshot.updated_at = _now_utc_iso8601()
	return AnchorMutationResult.success(next_snapshot, clean_anchor_id)


static func create_postit(
	snapshot: CatalogSnapshot,
	source_id: String,
	locator: String,
	note: String = "",
	raw_tags: Array = [],
	color: String = PostitQuery.DEFAULT_COLOR,
	u: float = PostitQuery.DEFAULT_POS_U,
	v: float = PostitQuery.DEFAULT_POS_V,
	explicit_edge: String = "",
	title: String = "",
	date_text: String = ""
) -> AnchorMutationResult:
	if snapshot == null:
		return AnchorMutationResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var clean_source_id: String = source_id.strip_edges()
	if clean_source_id.is_empty() or snapshot.get_source(clean_source_id) == null:
		return AnchorMutationResult.failure(
			"UNKNOWN_SOURCE",
			"Fonte inexistente no catálogo: '%s'." % clean_source_id
		)

	var clean_locator: String = locator.strip_edges()
	if clean_locator.is_empty():
		return AnchorMutationResult.failure("EMPTY_LOCATOR", "Locator do post-it não pode ser vazio.")

	var next_snapshot: CatalogSnapshot = clone_snapshot_cow(snapshot)
	var new_id: String = _generate_next_id_with_prefix(next_snapshot.anchors, POSTIT_ANCHOR_PREFIX)
	var normalized_tags: Array[String] = CatalogRepository.normalize_tags(raw_tags)
	var clean_note: String = note.strip_edges()
	var resolved_title: String = _resolve_postit_title(title, clean_note, normalized_tags)
	var clean_date: String = date_text.strip_edges()
	if clean_date.is_empty():
		clean_date = Time.get_date_string_from_system(true)

	var postit_meta: Dictionary = PostitQuery.build_postit_meta(
		color,
		u,
		v,
		explicit_edge,
		{}
	)

	next_snapshot.anchors.append(AnchorRecord.new(
		new_id,
		clean_source_id,
		clean_locator,
		resolved_title,
		clean_date,
		clean_note,
		normalized_tags,
		postit_meta
	))
	next_snapshot.updated_at = _now_utc_iso8601()
	return AnchorMutationResult.success(next_snapshot, new_id)


static func update_postit(
	snapshot: CatalogSnapshot,
	postit_id: String,
	note: String,
	raw_tags: Array,
	color: String,
	u: float,
	v: float,
	explicit_edge: String = "",
	title: String = "",
	date_text: String = ""
) -> AnchorMutationResult:
	if snapshot == null:
		return AnchorMutationResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var clean_id: String = postit_id.strip_edges()
	if clean_id.is_empty():
		return AnchorMutationResult.failure("ANCHOR_NOT_FOUND", "ID do post-it vazio.")

	var next_snapshot: CatalogSnapshot = clone_snapshot_cow(snapshot)
	var existing_index: int = _find_anchor_index(next_snapshot.anchors, clean_id)
	if existing_index == -1:
		return AnchorMutationResult.failure(
			"ANCHOR_NOT_FOUND",
			"Post-it não encontrado: '%s'." % clean_id,
			clean_id
		)

	var existing_anchor: AnchorRecord = next_snapshot.anchors[existing_index]
	if not PostitQuery.is_postit(existing_anchor):
		return AnchorMutationResult.failure(
			"NOT_A_POSTIT",
			"A âncora '%s' não é um post-it e não pode ser editada por update_postit." % clean_id,
			clean_id
		)

	var normalized_tags: Array[String] = CatalogRepository.normalize_tags(raw_tags)
	var clean_note: String = note.strip_edges()
	var resolved_title: String = _resolve_postit_title(title, clean_note, normalized_tags)
	var clean_date: String = date_text.strip_edges()
	if clean_date.is_empty():
		clean_date = existing_anchor.date

	var updated_meta: Dictionary = PostitQuery.build_postit_meta(
		color,
		u,
		v,
		explicit_edge,
		existing_anchor.meta
	)

	next_snapshot.anchors[existing_index] = AnchorRecord.new(
		clean_id,
		existing_anchor.source_id,
		existing_anchor.locator,
		resolved_title,
		clean_date,
		clean_note,
		normalized_tags,
		updated_meta
	)
	next_snapshot.updated_at = _now_utc_iso8601()
	return AnchorMutationResult.success(next_snapshot, clean_id)


static func delete_postit(snapshot: CatalogSnapshot, postit_id: String) -> AnchorMutationResult:
	if snapshot == null:
		return AnchorMutationResult.failure("NULL_SNAPSHOT", "Catálogo atual não está carregado.")

	var clean_id: String = postit_id.strip_edges()
	if clean_id.is_empty():
		return AnchorMutationResult.failure("ANCHOR_NOT_FOUND", "ID do post-it vazio.")

	var next_snapshot: CatalogSnapshot = clone_snapshot_cow(snapshot)
	var existing_index: int = _find_anchor_index(next_snapshot.anchors, clean_id)
	if existing_index == -1:
		return AnchorMutationResult.failure(
			"ANCHOR_NOT_FOUND",
			"Post-it não encontrado: '%s'." % clean_id,
			clean_id
		)

	var existing_anchor: AnchorRecord = next_snapshot.anchors[existing_index]
	if not PostitQuery.is_postit(existing_anchor):
		return AnchorMutationResult.failure(
			"NOT_A_POSTIT",
			"A âncora '%s' não é um post-it; remoção bloqueada para proteger a página/documento." % clean_id,
			clean_id
		)

	next_snapshot.anchors.remove_at(existing_index)
	next_snapshot.updated_at = _now_utc_iso8601()
	return AnchorMutationResult.success(next_snapshot, clean_id)


static func update_source_metadata(
	snapshot: CatalogSnapshot,
	source_id: String,
	updates: Dictionary
) -> Dictionary:
	if snapshot == null:
		return {
			"ok": false,
			"error_code": "NULL_SNAPSHOT",
			"error_message": "Catálogo atual não está carregado.",
			"source_id": "",
			"snapshot": null,
			"updated_anchors": 0,
		}

	var clean_source_id: String = source_id.strip_edges()
	var source_index: int = _find_source_index(snapshot.sources, clean_source_id)
	if clean_source_id.is_empty() or source_index == -1:
		return {
			"ok": false,
			"error_code": "SOURCE_NOT_FOUND",
			"error_message": "Fonte não encontrada: '%s'." % clean_source_id,
			"source_id": clean_source_id,
			"snapshot": null,
			"updated_anchors": 0,
		}

	var existing_source: SourceRecord = snapshot.sources[source_index]
	var next_title: String = existing_source.title
	var next_color: String = existing_source.dominant_color
	var next_description: String = existing_source.description
	var next_year: int = existing_source.year
	var next_date: String = existing_source.date

	if updates.has("title"):
		next_title = str(updates["title"]).strip_edges()
		if next_title.is_empty():
			return {
				"ok": false,
				"error_code": "EMPTY_TITLE",
				"error_message": "Título da fonte não pode ser vazio.",
				"source_id": clean_source_id,
				"snapshot": null,
				"updated_anchors": 0,
			}

	if updates.has("dominant_color"):
		var raw_color: String = str(updates["dominant_color"]).strip_edges()
		if raw_color.is_empty():
			next_color = ""
		else:
			var sanitized: String = AdapterUtils.sanitize_hex_color(raw_color)
			if sanitized.is_empty():
				return {
					"ok": false,
					"error_code": "INVALID_COLOR",
					"error_message": "Cor hexadecimal inválida: '%s'." % raw_color,
					"source_id": clean_source_id,
					"snapshot": null,
					"updated_anchors": 0,
				}
			next_color = sanitized

	if updates.has("description"):
		next_description = str(updates["description"]).strip_edges()

	if updates.has("year"):
		var raw_year: Variant = updates["year"]
		if raw_year is int or raw_year is float:
			next_year = int(raw_year)

	if updates.has("date") and updates["date"] is String:
		next_date = (updates["date"] as String).strip_edges()

	var update_tags: bool = updates.has("tags")
	var normalized_tags: Array[String] = []
	if update_tags:
		var raw_tags_var: Variant = updates["tags"]
		if raw_tags_var is Array:
			normalized_tags = CatalogRepository.normalize_tags(raw_tags_var as Array)
		elif raw_tags_var is PackedStringArray:
			var packed_as_array: Array = []
			for tag_entry: String in (raw_tags_var as PackedStringArray):
				packed_as_array.append(tag_entry)
			normalized_tags = CatalogRepository.normalize_tags(packed_as_array)
		elif raw_tags_var is String:
			normalized_tags = AdapterUtils.parse_tags_cell(raw_tags_var as String)

	var update_shelf_row: bool = updates.has("shelf_row")
	var next_shelf_row: String = str(updates.get("shelf_row", "")).strip_edges()

	var update_shelf_row_index: bool = updates.has("shelf_row_index")
	var next_shelf_row_index: int = -1
	if update_shelf_row_index:
		var raw_row_idx: Variant = updates["shelf_row_index"]
		if raw_row_idx is int or raw_row_idx is float:
			next_shelf_row_index = int(raw_row_idx)

	var update_collection: bool = updates.has("shelf_collection") or updates.has("collection")
	var next_collection: String = ""
	if updates.has("shelf_collection"):
		next_collection = str(updates["shelf_collection"]).strip_edges()
	elif updates.has("collection"):
		next_collection = str(updates["collection"]).strip_edges()

	var update_collection_title: bool = updates.has("shelf_collection_title")
	var next_collection_title: String = str(updates.get("shelf_collection_title", "")).strip_edges()

	var next_snapshot: CatalogSnapshot = clone_snapshot_cow(snapshot)
	next_snapshot.sources[source_index] = SourceRecord.new(
		existing_source.id,
		next_title,
		existing_source.type,
		next_year,
		next_date,
		existing_source.path,
		existing_source.item_count,
		existing_source.locator_kind,
		next_color,
		next_description
	)
	next_snapshot.rebuild_index()

	var updated_anchors: int = 0
	var needs_anchor_update: bool = (
		update_tags
		or update_shelf_row
		or update_shelf_row_index
		or update_collection
		or update_collection_title
	)
	if needs_anchor_update:
		for idx: int in range(next_snapshot.anchors.size()):
			var anc: AnchorRecord = next_snapshot.anchors[idx]
			if anc == null or anc.source_id != clean_source_id:
				continue
			if PostitQuery.is_postit(anc):
				continue

			var next_anc_tags: Array[String] = normalized_tags if update_tags else anc.tags
			var next_meta: Dictionary = anc.meta.duplicate(true)
			if update_shelf_row:
				if next_shelf_row.is_empty():
					next_meta.erase("shelf_row")
				else:
					next_meta["shelf_row"] = next_shelf_row
			if update_shelf_row_index:
				if next_shelf_row_index < 0:
					next_meta.erase("shelf_row_index")
				else:
					next_meta["shelf_row_index"] = next_shelf_row_index
			if update_collection:
				if next_collection.is_empty():
					next_meta.erase("shelf_collection")
				else:
					next_meta["shelf_collection"] = next_collection
			if update_collection_title:
				if next_collection_title.is_empty():
					next_meta.erase("shelf_collection_title")
				else:
					next_meta["shelf_collection_title"] = next_collection_title

			next_snapshot.anchors[idx] = AnchorRecord.new(
				anc.id,
				anc.source_id,
				anc.locator,
				anc.title,
				anc.date,
				anc.note,
				next_anc_tags,
				next_meta
			)
			updated_anchors += 1

	next_snapshot.updated_at = _now_utc_iso8601()
	return {
		"ok": true,
		"error_code": "",
		"error_message": "",
		"source_id": clean_source_id,
		"snapshot": next_snapshot,
		"updated_anchors": updated_anchors,
	}


static func delete_source(snapshot: CatalogSnapshot, source_id: String) -> Dictionary:
	if snapshot == null:
		return {
			"ok": false,
			"error_code": "NULL_SNAPSHOT",
			"error_message": "Catálogo atual não está carregado.",
			"source_id": "",
			"snapshot": null,
			"removed_anchors": 0,
			"removed_postits": 0,
		}

	var clean_source_id: String = source_id.strip_edges()
	var source_index: int = _find_source_index(snapshot.sources, clean_source_id)
	if clean_source_id.is_empty() or source_index == -1:
		return {
			"ok": false,
			"error_code": "SOURCE_NOT_FOUND",
			"error_message": "Fonte não encontrada: '%s'." % clean_source_id,
			"source_id": clean_source_id,
			"snapshot": null,
			"removed_anchors": 0,
			"removed_postits": 0,
		}

	var remaining_sources: Array[SourceRecord] = []
	for source: SourceRecord in snapshot.sources:
		if source == null or source.id == clean_source_id:
			continue
		remaining_sources.append(source)

	var remaining_anchors: Array[AnchorRecord] = []
	var removed_anchors: int = 0
	var removed_postits: int = 0
	for anchor: AnchorRecord in snapshot.anchors:
		if anchor == null:
			continue
		if anchor.source_id == clean_source_id:
			if PostitQuery.is_postit(anchor):
				removed_postits += 1
			else:
				removed_anchors += 1
			continue
		remaining_anchors.append(anchor)

	var next_snapshot: CatalogSnapshot = CatalogSnapshot.new(
		snapshot.schema_version,
		snapshot.library_id,
		_now_utc_iso8601(),
		remaining_sources,
		remaining_anchors
	)
	return {
		"ok": true,
		"error_code": "",
		"error_message": "",
		"source_id": clean_source_id,
		"snapshot": next_snapshot,
		"removed_anchors": removed_anchors,
		"removed_postits": removed_postits,
	}


static func _resolve_postit_title(
	explicit_title: String,
	clean_note: String,
	normalized_tags: Array[String]
) -> String:
	var candidate: String = explicit_title.strip_edges()
	if candidate.is_empty() and not clean_note.is_empty():
		var first_line: String = clean_note.replace("\r", "\n").split("\n", false)[0].strip_edges()
		candidate = first_line
	if candidate.is_empty() and not normalized_tags.is_empty():
		candidate = "#" + normalized_tags[0]
	if candidate.is_empty():
		return POSTIT_DEFAULT_TITLE
	if candidate.length() > POSTIT_TITLE_MAX_CHARS:
		return candidate.substr(0, POSTIT_TITLE_MAX_CHARS - 3).strip_edges() + "..."
	return candidate


static func _find_source_index(sources: Array[SourceRecord], source_id: String) -> int:
	for idx: int in range(sources.size()):
		var current: SourceRecord = sources[idx]
		if current != null and current.id == source_id:
			return idx
	return -1


static func _find_anchor_index(anchors: Array[AnchorRecord], anchor_id: String) -> int:
	for idx: int in range(anchors.size()):
		var current: AnchorRecord = anchors[idx]
		if current != null and current.id == anchor_id:
			return idx
	return -1


static func _generate_next_anchor_id(anchors: Array[AnchorRecord]) -> String:
	return _generate_next_id_with_prefix(anchors, USER_ANCHOR_PREFIX)


static func _generate_next_id_with_prefix(anchors: Array[AnchorRecord], prefix: String) -> String:
	var used_ids: Dictionary = {}
	for anchor: AnchorRecord in anchors:
		if anchor != null and not anchor.id.is_empty():
			used_ids[anchor.id] = true

	var counter: int = 1
	while true:
		var candidate: String = "%s%03d" % [prefix, counter]
		if not used_ids.has(candidate):
			return candidate
		counter += 1

	return "%s001" % prefix


static func _now_utc_iso8601() -> String:
	return Time.get_datetime_string_from_system(true, false) + "Z"