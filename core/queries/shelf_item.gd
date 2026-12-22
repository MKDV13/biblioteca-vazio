class_name ShelfItem
extends RefCounted

var anchor: AnchorRecord = null
var source: SourceRecord = null
var source_id: String = ""
var locator: String = ""
var display_title: String = ""
var spine_color: Color = SourceRecord.DEFAULT_SPINE_COLOR


func _init(
	p_anchor: AnchorRecord = null,
	p_source: SourceRecord = null,
	p_source_id: String = "",
	p_locator: String = "",
	p_display_title: String = "",
	p_spine_color: Color = SourceRecord.DEFAULT_SPINE_COLOR
) -> void:
	anchor = p_anchor
	source = p_source
	source_id = p_source_id
	locator = p_locator
	display_title = p_display_title
	spine_color = p_spine_color