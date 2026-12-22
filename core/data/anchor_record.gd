class_name AnchorRecord
extends RefCounted

var id: String = ""
var source_id: String = ""
var locator: String = ""
var title: String = ""
var date: String = ""
var note: String = ""
var tags: Array[String] = []
var meta: Dictionary = {}


func _init(
	p_id: String = "",
	p_source_id: String = "",
	p_locator: String = "",
	p_title: String = "",
	p_date: String = "",
	p_note: String = "",
	p_tags: Array[String] = [],
	p_meta: Dictionary = {}
) -> void:
	id = p_id
	source_id = p_source_id
	locator = p_locator
	title = p_title
	date = p_date
	note = p_note
	tags = p_tags.duplicate()
	meta = p_meta.duplicate(true)


func has_tag(normalized_tag: String) -> bool:
	if normalized_tag.is_empty():
		return false
	return tags.has(normalized_tag)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"source_id": source_id,
		"locator": locator,
		"title": title,
		"date": date,
		"note": note,
		"tags": tags.duplicate(),
		"meta": meta.duplicate(true),
	}