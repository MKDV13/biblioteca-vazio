class_name BookPreviewPanel
extends Control

const EXCERPT_MAX_CHARS: int = 160
const PAGE_POSTIT_SUMMARY_MAX_CHARS: int = 64
const PAGE_POSTIT_PREVIEW_LIMIT: int = 3
const EMPTY_NOTE_TEXT: String = "Sem nota cadastrada."
const FADE_IN_DURATION_SEC: float = 0.12
const FADE_OUT_DURATION_SEC: float = 0.10

const LAYOUT_META_KEYS: Array[String] = [
	"shelf_collection",
	"shelf_collection_title",
	"shelf_row",
	"shelf_row_index",
	"page",
	"total_pages",
]

const FORMAT_LABELS: Dictionary = {
	"pdf_doc": "PDF",
	"docx_doc": "DOCX",
	"xlsx_workbook": "XLSX",
	"pptx_deck": "PPTX",
	"notebook_scan": "CADERNO",
	"notion_table": "NOTION CSV",
	"notion_zip": "NOTION ZIP",
	"csv_table": "CSV",
	"image_folder": "PASTA",
	"image_file": "IMAGEM",
	"text_doc": "TEXTO",
}

const POSTIT_COLOR_LABELS: Dictionary = {
	"yellow": "amarelo",
	"pink": "rosa",
	"blue": "azul",
	"green": "verde",
	"white": "branco",
}

var _panel: PanelContainer = null
var _accent_bar: ColorRect = null
var _format_label: Label = null
var _position_label: Label = null
var _title_label: Label = null
var _source_locator_label: Label = null
var _shelf_row_label: Label = null
var _tags_label: Label = null
var _excerpt_label: Label = null
var _fade_tween: Tween = null
var _current_key: String = ""
var _last_item: ShelfItem = null
var _last_item_index: int = 0
var _last_total_items: int = 0
var _last_page_postits: Array[Dictionary] = []


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	visible = false
	modulate = Color(1.0, 1.0, 1.0, 0.0)


static func build_preview_data(
	item: ShelfItem,
	item_index: int = 0,
	total_items: int = 0,
	page_postits: Array[Dictionary] = []
) -> Dictionary:
	var title: String = Localization.t("preview.untitled")
	var source_title: String = Localization.t("preview.unknown_source")
	var format_label: String = Localization.t("preview.format_item")
	var locator: String = ""
	var shelf_row: String = ""
	var tags_text: String = Localization.t("preview.no_tags")
	var excerpt: String = Localization.t("preview.empty_note")
	var page_postits_text: String = _format_page_postits(page_postits)
	var item_position: String = ""
	var accent_color: Color = SourceRecord.DEFAULT_SPINE_COLOR

	if total_items > 0 and item_index >= 0:
		item_position = "%d / %d" % [item_index + 1, total_items]

	if item == null:
		return {
			"title": title,
			"source_title": source_title,
			"format_label": format_label,
			"locator": locator,
			"shelf_row": shelf_row,
			"tags_text": tags_text,
			"excerpt": excerpt,
			"item_position": item_position,
			"accent_color": accent_color,
		}

	accent_color = item.spine_color
	locator = item.locator.strip_edges()

	if item.source != null:
		if not item.source.title.strip_edges().is_empty():
			source_title = item.source.title.strip_edges()
		elif not item.source.id.strip_edges().is_empty():
			source_title = item.source.id.strip_edges()
		format_label = _resolve_format_label(item.source.type)
	elif not item.source_id.strip_edges().is_empty():
		source_title = item.source_id.strip_edges()

	if not item.display_title.strip_edges().is_empty():
		title = item.display_title.strip_edges()
	elif item.anchor != null and not item.anchor.title.strip_edges().is_empty():
		title = item.anchor.title.strip_edges()
	else:
		title = source_title

	if item.anchor != null:
		if not item.anchor.meta.is_empty():
			shelf_row = str(item.anchor.meta.get("shelf_row", "")).strip_edges()

		if not item.anchor.tags.is_empty():
			var formatted_tags: PackedStringArray = PackedStringArray()
			for tag: String in item.anchor.tags:
				var clean_tag: String = tag.strip_edges()
				if not clean_tag.is_empty():
					formatted_tags.append("#" + clean_tag)
			if not formatted_tags.is_empty():
				tags_text = "  ".join(formatted_tags)

		if page_postits_text.is_empty():
			var clean_note: String = _collapse_whitespace(item.anchor.note)
			if not clean_note.is_empty():
				excerpt = _truncate_text(clean_note, EXCERPT_MAX_CHARS)
			elif not item.anchor.meta.is_empty():
				var meta_summary: String = _build_meta_summary(item.anchor.meta)
				if not meta_summary.is_empty():
					excerpt = _truncate_text(meta_summary, EXCERPT_MAX_CHARS)
	if not page_postits_text.is_empty():
		excerpt = page_postits_text

	return {
		"title": title,
		"source_title": source_title,
		"format_label": format_label,
		"locator": locator,
		"shelf_row": shelf_row,
		"tags_text": tags_text,
		"excerpt": excerpt,
		"item_position": item_position,
		"accent_color": accent_color,
	}


func show_preview(
	item: ShelfItem,
	item_index: int = 0,
	total_items: int = 0,
	page_postits: Array[Dictionary] = []
) -> void:
	if item == null:
		hide_preview(false)
		return

	_last_item = item
	_last_item_index = item_index
	_last_total_items = total_items
	_last_page_postits = page_postits.duplicate(true)

	var data: Dictionary = build_preview_data(item, item_index, total_items, page_postits)
	var preview_key: String = "%s|%s|%s|%s|%d|%d" % [
		Localization.get_locale(),
		item.source_id,
		item.locator,
		str(data.get("shelf_row", "")),
		item_index,
		total_items,
	]
	preview_key += "|" + str(data.get("excerpt", ""))
	if preview_key != _current_key or not visible:
		_current_key = preview_key
		_apply_preview_data(data)

	_kill_fade_tween()
	visible = true
	if not _can_run_tween():
		modulate.a = 1.0
		return
	var tween: Tween = create_tween()
	_fade_tween = tween
	tween.tween_property(self, "modulate:a", 1.0, FADE_IN_DURATION_SEC)


func refresh_localization() -> void:
	if not visible or _last_item == null:
		return
	_current_key = ""
	var data: Dictionary = build_preview_data(_last_item, _last_item_index, _last_total_items, _last_page_postits)
	_apply_preview_data(data)


func hide_preview(immediate: bool = false) -> void:
	_current_key = ""
	_last_item = null
	_last_page_postits.clear()
	_kill_fade_tween()
	if immediate or not _can_run_tween():
		modulate.a = 0.0
		visible = false
		return
	if not visible:
		return

	var tween: Tween = create_tween()
	_fade_tween = tween
	tween.tween_property(self, "modulate:a", 0.0, FADE_OUT_DURATION_SEC)
	tween.tween_callback(_on_fade_out_finished)


func _can_run_tween() -> bool:
	return is_inside_tree() and DisplayServer.get_name() != "headless"


func _on_fade_out_finished() -> void:
	visible = false


func _kill_fade_tween() -> void:
	if _fade_tween != null and _fade_tween.is_valid():
		_fade_tween.kill()
	_fade_tween = null


static func format_display_subtitle(raw_subtitle: String) -> String:
	var clean: String = raw_subtitle.strip_edges()
	if clean.is_empty():
		return ""
	var parts: PackedStringArray = clean.split(" · ", false)
	var out_parts: PackedStringArray = PackedStringArray()
	for part: String in parts:
		var formatted: String = _format_locator_token(part.strip_edges())
		if not formatted.is_empty():
			out_parts.append(formatted)
	return " · ".join(out_parts)


static func _format_locator_token(raw_token: String) -> String:
	if raw_token.is_empty():
		return ""
	if raw_token.begins_with("file:"):
		var body: String = raw_token.substr(5).strip_edges()
		var hash_idx: int = body.rfind("#")
		if hash_idx != -1:
			var fragment: String = body.substr(hash_idx + 1).strip_edges()
			var frag_label: String = _format_locator_fragment(fragment)
			if not frag_label.is_empty():
				return frag_label
			body = body.substr(0, hash_idx).strip_edges()
		var normalized_path: String = body.replace("\\", "/")
		var base_name: String = normalized_path.get_file()
		return base_name if not base_name.is_empty() else body
	if raw_token.begins_with("page:"):
		return Localization.t("preview.locator_page", {"num": raw_token.substr(5).strip_edges()})
	if raw_token.begins_with("section:"):
		return Localization.t("preview.locator_section", {"num": raw_token.substr(8).strip_edges()})
	if raw_token.begins_with("sheet:"):
		return Localization.t("preview.locator_sheet", {"num": raw_token.substr(6).strip_edges()})
	if raw_token.begins_with("slide:"):
		return Localization.t("preview.locator_slide", {"num": raw_token.substr(6).strip_edges()})
	if raw_token.begins_with("row:"):
		return Localization.t("preview.locator_row", {"num": raw_token.substr(4).strip_edges()})
	return raw_token


static func _format_locator_fragment(fragment: String) -> String:
	if fragment.begins_with("page="):
		return Localization.t("preview.locator_page", {"num": fragment.substr(5).strip_edges()})
	if fragment.begins_with("section="):
		return Localization.t("preview.locator_section", {"num": fragment.substr(8).strip_edges()})
	if fragment.begins_with("sheet="):
		return Localization.t("preview.locator_sheet", {"num": fragment.substr(6).strip_edges()})
	if fragment.begins_with("slide="):
		return Localization.t("preview.locator_slide", {"num": fragment.substr(6).strip_edges()})
	if fragment.begins_with("row="):
		return Localization.t("preview.locator_row", {"num": fragment.substr(4).strip_edges()})
	return ""


func _apply_preview_data(data: Dictionary) -> void:
	if _panel == null:
		return

	var accent: Color = data.get("accent_color", SourceRecord.DEFAULT_SPINE_COLOR) as Color
	_accent_bar.color = accent
	_format_label.text = str(data.get("format_label", Localization.t("preview.format_item")))
	_position_label.text = str(data.get("item_position", ""))
	_title_label.text = str(data.get("title", Localization.t("preview.untitled")))

	var src_text: String = str(data.get("source_title", ""))
	var loc_text: String = str(data.get("locator", ""))
	var raw_subtitle: String = "%s · %s" % [src_text, loc_text] if not loc_text.is_empty() else src_text
	_source_locator_label.text = format_display_subtitle(raw_subtitle)

	var row_text: String = str(data.get("shelf_row", "")).strip_edges()
	if not row_text.is_empty():
		_shelf_row_label.text = Localization.t("preview.shelf_row", {"row": row_text})
		_shelf_row_label.visible = true
	else:
		_shelf_row_label.text = ""
		_shelf_row_label.visible = false

	_tags_label.text = str(data.get("tags_text", Localization.t("preview.no_tags")))
	_excerpt_label.text = str(data.get("excerpt", Localization.t("preview.empty_note")))


func _build_serif_font() -> SystemFont:
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Cambria", "Times New Roman", "Serif"])
	return font


func _build_ui() -> void:
	_panel = PanelContainer.new()
	_panel.name = "PreviewCard"
	_panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_panel.clip_contents = true
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.055, 0.044, 0.036, 0.88)
	style.border_color = Color(0.71, 0.56, 0.34, 0.58)
	style.set_border_width_all(1)
	style.set_corner_radius_all(6)
	style.content_margin_left = 0
	style.content_margin_right = 14
	style.content_margin_top = 0
	style.content_margin_bottom = 12
	_panel.add_theme_stylebox_override("panel", style)
	add_child(_panel)

	_panel.anchor_left = 1.0
	_panel.anchor_right = 1.0
	_panel.anchor_top = 0.5
	_panel.anchor_bottom = 0.5
	_panel.offset_left = -336.0
	_panel.offset_right = -20.0
	_panel.offset_top = -148.0
	_panel.offset_bottom = 148.0
	_panel.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_panel.grow_vertical = Control.GROW_DIRECTION_BOTH

	var outer_col: VBoxContainer = VBoxContainer.new()
	outer_col.mouse_filter = Control.MOUSE_FILTER_IGNORE
	outer_col.add_theme_constant_override("separation", 0)
	_panel.add_child(outer_col)

	var top_accent: ColorRect = ColorRect.new()
	top_accent.name = "TopAccentBar"
	top_accent.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_accent.custom_minimum_size = Vector2(0.0, 2.0)
	top_accent.color = Color(0.90, 0.72, 0.40, 0.72)
	outer_col.add_child(top_accent)

	var body_margin: MarginContainer = MarginContainer.new()
	body_margin.mouse_filter = Control.MOUSE_FILTER_IGNORE
	body_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body_margin.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body_margin.add_theme_constant_override("margin_top", 10)
	outer_col.add_child(body_margin)

	var row: HBoxContainer = HBoxContainer.new()
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_theme_constant_override("separation", 12)
	body_margin.add_child(row)

	_accent_bar = ColorRect.new()
	_accent_bar.name = "AccentBar"
	_accent_bar.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_accent_bar.custom_minimum_size = Vector2(4.0, 0.0)
	_accent_bar.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_accent_bar.color = SourceRecord.DEFAULT_SPINE_COLOR
	row.add_child(_accent_bar)

	var content: VBoxContainer = VBoxContainer.new()
	content.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_constant_override("separation", 6)
	row.add_child(content)

	var top_meta: HBoxContainer = HBoxContainer.new()
	top_meta.mouse_filter = Control.MOUSE_FILTER_IGNORE
	content.add_child(top_meta)

	_format_label = Label.new()
	_format_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_format_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_format_label.add_theme_font_size_override("font_size", 11)
	_format_label.add_theme_color_override("font_color", Color(0.90, 0.72, 0.40, 0.95))
	top_meta.add_child(_format_label)

	_position_label = Label.new()
	_position_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_position_label.add_theme_font_size_override("font_size", 11)
	_position_label.add_theme_color_override("font_color", Color(0.74, 0.67, 0.57, 0.88))
	top_meta.add_child(_position_label)

	_title_label = Label.new()
	_title_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_title_label.add_theme_font_override("font", _build_serif_font())
	_title_label.add_theme_font_size_override("font_size", 17)
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.90, 0.81, 1.0))
	content.add_child(_title_label)

	_source_locator_label = Label.new()
	_source_locator_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_source_locator_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_source_locator_label.add_theme_font_size_override("font_size", 12)
	_source_locator_label.add_theme_color_override("font_color", Color(0.74, 0.67, 0.57, 0.88))
	content.add_child(_source_locator_label)

	_shelf_row_label = Label.new()
	_shelf_row_label.name = "ShelfRowLabel"
	_shelf_row_label.visible = false
	_shelf_row_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf_row_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_shelf_row_label.add_theme_font_size_override("font_size", 11)
	_shelf_row_label.add_theme_color_override("font_color", Color(0.84, 0.72, 0.48, 0.92))
	content.add_child(_shelf_row_label)

	_tags_label = Label.new()
	_tags_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tags_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tags_label.add_theme_font_size_override("font_size", 12)
	_tags_label.add_theme_color_override("font_color", Color(0.90, 0.72, 0.40, 0.95))
	content.add_child(_tags_label)

	var divider: ColorRect = ColorRect.new()
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = Color(0.58, 0.45, 0.28, 0.35)
	content.add_child(divider)

	_excerpt_label = Label.new()
	_excerpt_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_excerpt_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_excerpt_label.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_excerpt_label.add_theme_font_size_override("font_size", 13)
	_excerpt_label.add_theme_color_override("font_color", Color(0.88, 0.83, 0.75, 0.94))
	content.add_child(_excerpt_label)


static func _resolve_format_label(raw_type: String) -> String:
	var key: String = raw_type.strip_edges().to_lower()
	if key.is_empty():
		return Localization.t("preview.format_item")
	match key:
		"notebook_scan":
			return Localization.t("preview.format_notebook_scan")
		"image_folder":
			return Localization.t("preview.format_image_folder")
		"image_file":
			return Localization.t("preview.format_image_file")
		"text_doc":
			return Localization.t("preview.format_text_doc")
	if FORMAT_LABELS.has(key):
		return str(FORMAT_LABELS[key])
	return key.to_upper()


static func _collapse_whitespace(raw_text: String) -> String:
	var normalized: String = raw_text.replace("\r", " ").replace("\n", " ").replace("\t", " ")
	var parts: PackedStringArray = normalized.split(" ", false)
	return " ".join(parts).strip_edges()


static func _format_page_postits(page_postits: Array[Dictionary]) -> String:
	if page_postits.is_empty():
		return ""
	var lines: PackedStringArray = PackedStringArray()
	var visible_count: int = mini(page_postits.size(), PAGE_POSTIT_PREVIEW_LIMIT)
	for idx: int in range(visible_count):
		var postit: Dictionary = page_postits[idx]
		var color_key: String = str(postit.get("color", "")).strip_edges().to_lower()
		var color_label: String = ""
		if POSTIT_COLOR_LABELS.has(color_key):
			color_label = Localization.t("preview.color_" + color_key)
		else:
			color_label = color_key
		if color_label.is_empty():
			color_label = Localization.t("preview.color_none")
		var summary: String = _collapse_whitespace(str(postit.get("note", "")))
		if summary.is_empty():
			summary = Localization.t("preview.postit_no_summary")
		lines.append(Localization.t("preview.postit_line", {
			"color": color_label,
			"summary": _truncate_text(summary, PAGE_POSTIT_SUMMARY_MAX_CHARS),
		}))
	if page_postits.size() > visible_count:
		lines.append(Localization.t("preview.postit_more", {"count": page_postits.size() - visible_count}))
	return "\n".join(lines)


static func _truncate_text(text: String, max_chars: int) -> String:
	if max_chars <= 0 or text.length() <= max_chars:
		return text
	if max_chars <= 3:
		return text.substr(0, max_chars)
	return text.substr(0, max_chars - 3).strip_edges() + "..."


static func _build_meta_summary(meta: Dictionary) -> String:
	var keys: Array = meta.keys()
	keys.sort()
	var pairs: PackedStringArray = PackedStringArray()
	for raw_key: Variant in keys:
		var key_str: String = str(raw_key).strip_edges()
		if key_str.is_empty() or LAYOUT_META_KEYS.has(key_str):
			continue
		var val: Variant = meta[raw_key]
		var val_str: String = ""
		if val is Array:
			var arr_parts: PackedStringArray = PackedStringArray()
			for entry: Variant in (val as Array):
				var clean_entry: String = _collapse_whitespace(str(entry))
				if not clean_entry.is_empty():
					arr_parts.append(clean_entry)
			val_str = " / ".join(arr_parts) if key_str == "chapter_path" else ", ".join(arr_parts)
		elif val is bool:
			val_str = Localization.t("preview.bool_yes" if (val as bool) else "preview.bool_no")
		else:
			val_str = _collapse_whitespace(str(val))
		if not val_str.is_empty():
			pairs.append("%s: %s" % [key_str, val_str])
		if pairs.size() >= 4:
			break
	return " · ".join(pairs)