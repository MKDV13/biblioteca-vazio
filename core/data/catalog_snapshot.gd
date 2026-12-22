class_name CatalogSnapshot
extends RefCounted

var schema_version: String = ""
var library_id: String = ""
var updated_at: String = ""
var sources: Array[SourceRecord] = []
var anchors: Array[AnchorRecord] = []
var sources_by_id: Dictionary = {}


func _init(
	p_schema_version: String = "",
	p_library_id: String = "",
	p_updated_at: String = "",
	p_sources: Array[SourceRecord] = [],
	p_anchors: Array[AnchorRecord] = []
) -> void:
	schema_version = p_schema_version
	library_id = p_library_id
	updated_at = p_updated_at
	sources = p_sources.duplicate()
	anchors = p_anchors.duplicate()
	rebuild_index()


func rebuild_index() -> void:
	sources_by_id.clear()
	for source: SourceRecord in sources:
		if source != null and not source.id.is_empty():
			sources_by_id[source.id] = source


func get_source(source_id: String) -> SourceRecord:
	if not sources_by_id.has(source_id):
		return null
	var found: Variant = sources_by_id[source_id]
	if found is SourceRecord:
		return found as SourceRecord
	return null


func to_dict() -> Dictionary:
	var serialized_sources: Array[Dictionary] = []
	for source: SourceRecord in sources:
		serialized_sources.append(source.to_dict())

	var serialized_anchors: Array[Dictionary] = []
	for anchor: AnchorRecord in anchors:
		serialized_anchors.append(anchor.to_dict())

	return {
		"schema_version": schema_version,
		"library_id": library_id,
		"updated_at": updated_at,
		"sources": serialized_sources,
		"anchors": serialized_anchors,
	}