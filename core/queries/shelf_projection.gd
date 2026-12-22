class_name ShelfProjection
extends RefCounted

var shelf_id: String = ""
var title: String = ""
var query_kind: String = ""
var query_value: String = ""
var items: Array[ShelfItem] = []


func _init(
	p_shelf_id: String = "",
	p_title: String = "",
	p_query_kind: String = "",
	p_query_value: String = "",
	p_items: Array[ShelfItem] = []
) -> void:
	shelf_id = p_shelf_id
	title = p_title
	query_kind = p_query_kind
	query_value = p_query_value
	items = p_items.duplicate()


func is_empty() -> bool:
	return items.is_empty()