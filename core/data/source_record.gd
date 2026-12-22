class_name SourceRecord
extends RefCounted

const DEFAULT_SPINE_COLOR: Color = Color(0.36, 0.34, 0.32, 1.0)

var id: String = ""
var title: String = ""
var type: String = ""
var year: int = 0
var date: String = ""
var path: String = ""
var item_count: int = 0
var locator_kind: String = ""
var dominant_color: String = ""
var description: String = ""


func _init(
	p_id: String = "",
	p_title: String = "",
	p_type: String = "",
	p_year: int = 0,
	p_date: String = "",
	p_path: String = "",
	p_item_count: int = 0,
	p_locator_kind: String = "",
	p_dominant_color: String = "",
	p_description: String = ""
) -> void:
	id = p_id
	title = p_title
	type = p_type
	year = p_year
	date = p_date
	path = p_path
	item_count = p_item_count
	locator_kind = p_locator_kind
	dominant_color = p_dominant_color
	description = p_description


func get_spine_color(fallback: Color = DEFAULT_SPINE_COLOR) -> Color:
	if dominant_color.is_empty():
		return fallback
	if not Color.html_is_valid(dominant_color):
		return fallback
	return Color.from_string(dominant_color, fallback)


func to_dict() -> Dictionary:
	return {
		"id": id,
		"title": title,
		"type": type,
		"year": year,
		"date": date,
		"path": path,
		"item_count": item_count,
		"locator_kind": locator_kind,
		"dominant_color": dominant_color,
		"description": description,
	}