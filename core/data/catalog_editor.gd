class_name CatalogEditor
extends RefCounted

const USER_ANCHOR_PREFIX: String = "anc_user_"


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
			anchor.tags,
			anchor.meta
		))

	return CatalogSnapshot.new(
		snapshot.schema_version,
		snapshot.library_id,
		snapshot.updated_at,
		cloned_sources,
		cloned_anchors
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

	var next_snapshot: CatalogSnapshot = clone_snapshot(snapshot)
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

	var next_snapshot: CatalogSnapshot = clone_snapshot(snapshot)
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


static func _find_anchor_index(anchors: Array[AnchorRecord], anchor_id: String) -> int:
	for idx: int in range(anchors.size()):
		var current: AnchorRecord = anchors[idx]
		if current != null and current.id == anchor_id:
			return idx
	return -1


static func _generate_next_anchor_id(anchors: Array[AnchorRecord]) -> String:
	var used_ids: Dictionary = {}
	for anchor: AnchorRecord in anchors:
		if anchor != null and not anchor.id.is_empty():
			used_ids[anchor.id] = true

	var counter: int = 1
	while true:
		var candidate: String = "%s%03d" % [USER_ANCHOR_PREFIX, counter]
		if not used_ids.has(candidate):
			return candidate
		counter += 1

	return "%s001" % USER_ANCHOR_PREFIX


static func _now_utc_iso8601() -> String:
	return Time.get_datetime_string_from_system(true, false) + "Z"