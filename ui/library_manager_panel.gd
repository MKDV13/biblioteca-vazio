class_name LibraryManagerPanel
extends Control

signal closed()
signal rename_source_requested(source_id: String, new_title: String)
signal recolor_source_requested(source_id: String, hex_color: String)
signal sync_source_requested(source_id: String)
signal export_source_requested(source_id: String)
signal remove_source_requested(source_id: String)

const CONFIRM_TIMEOUT_SEC: float = 3.0

const PRESET_SPINE_COLORS: Array[String] = [
	"#8C3B2B",
	"#2E4A62",
	"#4A6B5D",
	"#6E5A3C",
	"#5B3E66",
	"#7A4E2D",
]

var _snapshot: CatalogSnapshot = null
var _filtered_sources: Array[SourceRecord] = []
var _selected_source_id: String = ""

var _title_label: Label = null
var _insp_title_label: Label = null
var _rename_label: Label = null
var _color_label: Label = null

var _filter_input: LineEdit = null
var _source_list: ItemList = null
var _empty_label: Label = null
var _count_label: Label = null

var _info_id_label: Label = null
var _info_type_label: Label = null
var _info_path_label: Label = null
var _info_counts_label: Label = null

var _rename_input: LineEdit = null
var _rename_button: Button = null
var _color_input: LineEdit = null
var _color_preview: ColorRect = null
var _recolor_button: Button = null
var _sync_button: Button = null
var _export_button: Button = null
var _remove_button: Button = null
var _close_button: Button = null
var _feedback_label: Label = null
var _remove_confirm_armed_id: String = ""
var _remove_confirm_deadline_msec: int = 0


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	_build_ui()


func _process(_delta: float) -> void:
	if not _remove_confirm_armed_id.is_empty() and Time.get_ticks_msec() >= _remove_confirm_deadline_msec:
		_disarm_remove_confirm()


static func format_source_type_label(raw_type: String) -> String:
	var key: String = raw_type.strip_edges().to_lower()
	match key:
		"pdf_doc":
			return Localization.t("library.type_pdf_doc")
		"docx_doc":
			return Localization.t("library.type_docx_doc")
		"xlsx_doc", "xlsx_workbook":
			return Localization.t("library.type_xlsx_doc")
		"pptx_doc", "pptx_deck":
			return Localization.t("library.type_pptx_doc")
		"image_folder":
			return Localization.t("library.type_image_folder")
		"image_file":
			return Localization.t("library.type_image_file")
		"notebook_scan":
			return Localization.t("library.type_notebook_scan")
		"notion_table", "notion_zip":
			return Localization.t("library.type_notion_table")
		"text_file", "text_doc":
			return Localization.t("library.type_text_file")
		"csv_table":
			return Localization.t("library.type_csv_table")
		"folder_shelf", "shelf_folder":
			return Localization.t("library.type_folder_shelf")
		"":
			return Localization.t("library.type_unknown")
		_:
			return key.replace("_", " ").capitalize()


static func format_count_label(count: int, singular: String, plural: String) -> String:
	return "%d %s" % [count, singular if count == 1 else plural]


func _on_line_edit_gui_input(event: InputEvent, field: LineEdit) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
		if field != null:
			field.release_focus()
			field.accept_event()
		close_manager()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
		close_manager()
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func open_manager(snapshot: CatalogSnapshot) -> void:
	_disarm_remove_confirm()
	visible = true
	refresh_sources(snapshot)
	show_feedback("", false)
	if _filter_input != null and _filter_input.is_inside_tree():
		_filter_input.grab_focus()


func refresh_sources(snapshot: CatalogSnapshot) -> void:
	_snapshot = snapshot
	_rebuild_source_list()


func refresh_localization() -> void:
	if _title_label != null:
		_title_label.text = Localization.t("library.title")
	if _close_button != null:
		_close_button.text = Localization.t("library.close")
	if _filter_input != null:
		_filter_input.placeholder_text = Localization.t("library.filter_placeholder")
	if _empty_label != null:
		_empty_label.text = Localization.t("library.empty")
	if _insp_title_label != null:
		_insp_title_label.text = Localization.t("library.details_title")
	if _rename_label != null:
		_rename_label.text = Localization.t("library.rename_label")
	if _rename_button != null:
		_rename_button.text = Localization.t("library.rename_button")
	if _color_label != null:
		_color_label.text = Localization.t("library.color_label")
	if _recolor_button != null:
		_recolor_button.text = Localization.t("library.recolor_button")
	if _sync_button != null:
		_sync_button.text = Localization.t("library.sync_button")
	if _export_button != null:
		_export_button.text = Localization.t("library.export_button")
	if _remove_button != null:
		_remove_button.text = Localization.t("library.remove_button")
	_disarm_remove_confirm()
	_rebuild_source_list()


func close_manager() -> void:
	_disarm_remove_confirm()
	if not visible:
		return
	visible = false
	closed.emit()


func show_feedback(message: String, is_error: bool = false) -> void:
	if _feedback_label == null:
		return
	_feedback_label.text = message
	if is_error:
		_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.52, 1.0))
	else:
		_feedback_label.add_theme_color_override("font_color", Color(0.68, 0.90, 0.68, 1.0))


func get_displayed_source_count() -> int:
	return _filtered_sources.size()


func get_selected_source_id() -> String:
	return _selected_source_id


func select_source_by_id(source_id: String) -> bool:
	var clean_id: String = source_id.strip_edges()
	for idx: int in range(_filtered_sources.size()):
		if _filtered_sources[idx].id == clean_id:
			_disarm_remove_confirm()
			_selected_source_id = clean_id
			if _source_list != null:
				_source_list.select(idx)
			_populate_inspector(_filtered_sources[idx])
			return true
	return false


func request_rename_selected(new_title: String) -> bool:
	if _selected_source_id.is_empty():
		show_feedback(Localization.t("library.err_select_rename"), true)
		return false
	var clean_title: String = new_title.strip_edges()
	if clean_title.is_empty():
		show_feedback(Localization.t("library.err_empty_title"), true)
		return false
	rename_source_requested.emit(_selected_source_id, clean_title)
	return true


func request_recolor_selected(hex_color: String) -> bool:
	if _selected_source_id.is_empty():
		show_feedback(Localization.t("library.err_select_recolor"), true)
		return false
	var sanitized: String = AdapterUtils.sanitize_hex_color(hex_color)
	if sanitized.is_empty():
		show_feedback(Localization.t("library.err_invalid_color", {"color": hex_color.strip_edges()}), true)
		return false
	if _color_input != null:
		_color_input.text = sanitized
	_update_color_preview(sanitized)
	recolor_source_requested.emit(_selected_source_id, sanitized)
	return true


func request_sync_selected() -> bool:
	if _selected_source_id.is_empty():
		show_feedback(Localization.t("library.err_select_sync"), true)
		return false
	sync_source_requested.emit(_selected_source_id)
	return true


func request_export_selected() -> bool:
	if _selected_source_id.is_empty():
		show_feedback(Localization.t("library.err_select_export"), true)
		return false
	export_source_requested.emit(_selected_source_id)
	return true


func _disarm_remove_confirm() -> void:
	_remove_confirm_armed_id = ""
	_remove_confirm_deadline_msec = 0
	if _remove_button != null:
		_remove_button.text = Localization.t("library.remove_button")
	set_process(false)


func _on_remove_button_pressed() -> void:
	if _selected_source_id.is_empty():
		request_remove_selected()
		return
	var now_ms: int = Time.get_ticks_msec()
	if _remove_confirm_armed_id == _selected_source_id and now_ms < _remove_confirm_deadline_msec:
		_disarm_remove_confirm()
		request_remove_selected()
		return
	_remove_confirm_armed_id = _selected_source_id
	_remove_confirm_deadline_msec = now_ms + int(CONFIRM_TIMEOUT_SEC * 1000.0)
	if _remove_button != null:
		_remove_button.text = Localization.t("ui.confirm_again")
	set_process(true)


func request_remove_selected() -> bool:
	if _selected_source_id.is_empty():
		show_feedback(Localization.t("library.err_select_remove"), true)
		return false
	remove_source_requested.emit(_selected_source_id)
	return true


func _rebuild_source_list() -> void:
	_disarm_remove_confirm()
	_filtered_sources.clear()
	if _source_list != null:
		_source_list.clear()

	if _snapshot == null:
		_selected_source_id = ""
		if _count_label != null:
			_count_label.text = format_count_label(0, Localization.t("library.source_singular"), Localization.t("library.source_plural"))
		if _empty_label != null:
			_empty_label.visible = true
		_populate_inspector(null)
		return

	var filter_text: String = _filter_input.text.strip_edges().to_lower() if _filter_input != null else ""
	var postit_counts: Dictionary = _count_postits_by_source(_snapshot)
	var item_counts: Dictionary = _count_items_by_source(_snapshot)

	for src: SourceRecord in _snapshot.sources:
		if src == null:
			continue
		if not filter_text.is_empty():
			var type_label: String = format_source_type_label(src.type)
			var haystack: String = ("%s %s %s %s %s" % [src.title, src.id, src.type, type_label, src.path]).to_lower()
			if not haystack.contains(filter_text):
				continue
		_filtered_sources.append(src)

	var preserved_idx: int = -1
	for idx: int in range(_filtered_sources.size()):
		var src: SourceRecord = _filtered_sources[idx]
		var n_items: int = int(item_counts.get(src.id, src.item_count))
		var n_postits: int = int(postit_counts.get(src.id, 0))
		var label: String = "%s  [%s · %s · %s]" % [
			src.title if not src.title.is_empty() else src.id,
			format_source_type_label(src.type),
			format_count_label(n_items, Localization.t("library.item_singular"), Localization.t("library.item_plural")),
			format_count_label(n_postits, Localization.t("library.postit_singular"), Localization.t("library.postit_plural")),
		]
		if _source_list != null:
			var row_idx: int = _source_list.add_item(label)
			var spine_col: Color = src.get_spine_color()
			_source_list.set_item_custom_bg_color(row_idx, Color(spine_col.r, spine_col.g, spine_col.b, 0.28))
			_source_list.set_item_tooltip(row_idx, "%s\n%s" % [src.id, src.path])
		if src.id == _selected_source_id:
			preserved_idx = idx

	if _count_label != null:
		_count_label.text = format_count_label(_filtered_sources.size(), Localization.t("library.source_singular"), Localization.t("library.source_plural"))
	if _empty_label != null:
		_empty_label.visible = _filtered_sources.is_empty()

	if _filtered_sources.is_empty():
		_selected_source_id = ""
		_populate_inspector(null)
	elif preserved_idx != -1:
		if _source_list != null:
			_source_list.select(preserved_idx)
		_populate_inspector(_filtered_sources[preserved_idx])
	else:
		_selected_source_id = _filtered_sources[0].id
		if _source_list != null:
			_source_list.select(0)
		_populate_inspector(_filtered_sources[0])


func _populate_inspector(source: SourceRecord) -> void:
	var has_source: bool = source != null
	if _rename_input != null:
		_rename_input.editable = has_source
		_rename_input.text = source.title if has_source else ""
	if _rename_button != null:
		_rename_button.disabled = not has_source
	if _color_input != null:
		_color_input.editable = has_source
		_color_input.text = source.dominant_color if has_source else ""
	if _recolor_button != null:
		_recolor_button.disabled = not has_source
	if _sync_button != null:
		_sync_button.disabled = not has_source
	if _export_button != null:
		_export_button.disabled = not has_source
	if _remove_button != null:
		_remove_button.disabled = not has_source

	if not has_source:
		if _info_id_label != null:
			_info_id_label.text = Localization.t("library.info_id", {"value": "—"})
		if _info_type_label != null:
			_info_type_label.text = Localization.t("library.info_type", {"value": "—"})
		if _info_path_label != null:
			_info_path_label.text = Localization.t("library.info_path", {"value": "—"})
		if _info_counts_label != null:
			_info_counts_label.text = Localization.t("library.counts_pair", {
				"items": format_count_label(0, Localization.t("library.item_singular"), Localization.t("library.item_plural")),
				"postits": format_count_label(0, Localization.t("library.postit_singular"), Localization.t("library.postit_plural")),
			})
		_update_color_preview("")
		return

	var n_items: int = int(_count_items_by_source(_snapshot).get(source.id, source.item_count))
	var n_postits: int = int(_count_postits_by_source(_snapshot).get(source.id, 0))
	if _info_id_label != null:
		_info_id_label.text = Localization.t("library.info_id", {"value": source.id})
	if _info_type_label != null:
		_info_type_label.text = Localization.t("library.info_type", {"value": format_source_type_label(source.type)})
	if _info_path_label != null:
		_info_path_label.text = Localization.t("library.info_path", {"value": source.path})
	if _info_counts_label != null:
		_info_counts_label.text = Localization.t("library.counts_pair", {
			"items": format_count_label(n_items, Localization.t("library.item_singular"), Localization.t("library.item_plural")),
			"postits": format_count_label(n_postits, Localization.t("library.postit_singular"), Localization.t("library.postit_plural")),
		})
	_update_color_preview(source.dominant_color)


func _update_color_preview(hex_color: String) -> void:
	if _color_preview == null:
		return
	var sanitized: String = AdapterUtils.sanitize_hex_color(hex_color)
	if sanitized.is_empty():
		_color_preview.color = SourceRecord.DEFAULT_SPINE_COLOR
	else:
		_color_preview.color = Color.from_string(sanitized, SourceRecord.DEFAULT_SPINE_COLOR)


func _count_items_by_source(snapshot: CatalogSnapshot) -> Dictionary:
	var counts: Dictionary = {}
	if snapshot == null:
		return counts
	for anc: AnchorRecord in snapshot.anchors:
		if anc == null or PostitQuery.is_postit(anc):
			continue
		counts[anc.source_id] = int(counts.get(anc.source_id, 0)) + 1
	return counts


func _count_postits_by_source(snapshot: CatalogSnapshot) -> Dictionary:
	var counts: Dictionary = {}
	if snapshot == null:
		return counts
	for anc: AnchorRecord in snapshot.anchors:
		if anc == null or not PostitQuery.is_postit(anc):
			continue
		counts[anc.source_id] = int(counts.get(anc.source_id, 0)) + 1
	return counts


func _on_source_list_selected(index: int) -> void:
	if index < 0 or index >= _filtered_sources.size():
		return
	_disarm_remove_confirm()
	var src: SourceRecord = _filtered_sources[index]
	_selected_source_id = src.id
	_populate_inspector(src)


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.032, 0.026, 0.020, 0.84)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "LibraryManagerMainPanel"
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.120, 0.100, 0.084, 0.98)
	panel_style.border_color = Color(0.46, 0.37, 0.27, 1.0)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14
	main_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(main_panel)
	main_panel.anchor_left = 0.08
	main_panel.anchor_top = 0.08
	main_panel.anchor_right = 0.92
	main_panel.anchor_bottom = 0.92
	main_panel.offset_left = 0.0
	main_panel.offset_top = 0.0
	main_panel.offset_right = 0.0
	main_panel.offset_bottom = 0.0
	main_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	main_panel.grow_vertical = Control.GROW_DIRECTION_BOTH

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	main_panel.add_child(root_vbox)

	var top_bar: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(top_bar)

	_title_label = Label.new()
	_title_label.text = Localization.t("library.title")
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.80, 1.0))
	top_bar.add_child(_title_label)

	_count_label = Label.new()
	_count_label.text = format_count_label(0, Localization.t("library.source_singular"), Localization.t("library.source_plural"))
	_count_label.add_theme_color_override("font_color", Color(0.76, 0.68, 0.56, 1.0))
	top_bar.add_child(_count_label)

	_close_button = Button.new()
	_close_button.text = Localization.t("library.close")
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_manager)
	top_bar.add_child(_close_button)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	root_vbox.add_child(columns)

	# Coluna esquerda: filtro + lista de fontes
	var left_col: VBoxContainer = VBoxContainer.new()
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.4
	left_col.add_theme_constant_override("separation", 6)
	columns.add_child(left_col)

	_filter_input = LineEdit.new()
	_filter_input.name = "SourceFilterInput"
	_filter_input.placeholder_text = Localization.t("library.filter_placeholder")
	_filter_input.text_changed.connect(func(_text: String) -> void: _rebuild_source_list())
	_filter_input.gui_input.connect(_on_line_edit_gui_input.bind(_filter_input))
	left_col.add_child(_filter_input)

	_source_list = ItemList.new()
	_source_list.name = "SourceList"
	_source_list.focus_mode = Control.FOCUS_NONE
	_source_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_source_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list_style: StyleBoxFlat = StyleBoxFlat.new()
	list_style.bg_color = Color(0.082, 0.068, 0.056, 1.0)
	list_style.border_color = Color(0.32, 0.26, 0.20, 1.0)
	list_style.set_border_width_all(1)
	list_style.set_corner_radius_all(4)
	list_style.set_content_margin_all(4)
	_source_list.add_theme_stylebox_override("panel", list_style)
	var selected_style: StyleBoxFlat = StyleBoxFlat.new()
	selected_style.bg_color = Color(0.24, 0.18, 0.11, 0.96)
	selected_style.border_color = Color(0.90, 0.72, 0.40, 0.85)
	selected_style.border_width_left = 3
	selected_style.border_width_top = 1
	selected_style.border_width_right = 1
	selected_style.border_width_bottom = 1
	selected_style.set_corner_radius_all(4)
	selected_style.content_margin_left = 8
	selected_style.content_margin_right = 8
	selected_style.content_margin_top = 4
	selected_style.content_margin_bottom = 4
	_source_list.add_theme_stylebox_override("selected", selected_style)
	_source_list.add_theme_stylebox_override("selected_focus", selected_style)
	_source_list.add_theme_constant_override("v_separation", 4)
	_source_list.add_theme_color_override("font_color", Color(0.92, 0.87, 0.78, 1.0))
	_source_list.add_theme_color_override("font_selected_color", Color(1.0, 0.92, 0.72, 1.0))
	_source_list.item_selected.connect(_on_source_list_selected)
	left_col.add_child(_source_list)

	_empty_label = Label.new()
	_empty_label.text = Localization.t("library.empty")
	_empty_label.add_theme_font_size_override("font_size", 12)
	_empty_label.add_theme_color_override("font_color", Color(0.72, 0.65, 0.55, 1.0))
	left_col.add_child(_empty_label)

	# Coluna direita: inspetor e ações
	var right_panel: PanelContainer = PanelContainer.new()
	right_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_panel.size_flags_stretch_ratio = 1.0
	var insp_style: StyleBoxFlat = StyleBoxFlat.new()
	insp_style.bg_color = Color(0.155, 0.130, 0.108, 1.0)
	insp_style.border_color = Color(0.40, 0.32, 0.24, 1.0)
	insp_style.set_border_width_all(1)
	insp_style.set_corner_radius_all(4)
	insp_style.set_content_margin_all(12)
	right_panel.add_theme_stylebox_override("panel", insp_style)
	columns.add_child(right_panel)

	var insp_col: VBoxContainer = VBoxContainer.new()
	insp_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	insp_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_col.add_theme_constant_override("separation", 8)
	right_panel.add_child(insp_col)

	_insp_title_label = Label.new()
	_insp_title_label.text = Localization.t("library.details_title")
	_insp_title_label.add_theme_font_size_override("font_size", 15)
	_insp_title_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.78, 1.0))
	insp_col.add_child(_insp_title_label)

	_info_id_label = Label.new()
	_info_id_label.text = Localization.t("library.info_id", {"value": "—"})
	_info_id_label.add_theme_font_size_override("font_size", 12)
	_info_id_label.add_theme_color_override("font_color", Color(0.84, 0.77, 0.67, 1.0))
	insp_col.add_child(_info_id_label)

	_info_type_label = Label.new()
	_info_type_label.text = Localization.t("library.info_type", {"value": "—"})
	_info_type_label.add_theme_font_size_override("font_size", 12)
	_info_type_label.add_theme_color_override("font_color", Color(0.84, 0.77, 0.67, 1.0))
	insp_col.add_child(_info_type_label)

	_info_path_label = Label.new()
	_info_path_label.text = Localization.t("library.info_path", {"value": "—"})
	_info_path_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_path_label.add_theme_font_size_override("font_size", 12)
	_info_path_label.add_theme_color_override("font_color", Color(0.84, 0.77, 0.67, 1.0))
	insp_col.add_child(_info_path_label)

	_info_counts_label = Label.new()
	_info_counts_label.text = Localization.t("library.counts_pair", {
		"items": format_count_label(0, Localization.t("library.item_singular"), Localization.t("library.item_plural")),
		"postits": format_count_label(0, Localization.t("library.postit_singular"), Localization.t("library.postit_plural")),
	})
	_info_counts_label.add_theme_font_size_override("font_size", 12)
	_info_counts_label.add_theme_color_override("font_color", Color(0.92, 0.84, 0.68, 1.0))
	insp_col.add_child(_info_counts_label)

	_rename_label = Label.new()
	_rename_label.text = Localization.t("library.rename_label")
	_rename_label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78, 1.0))
	insp_col.add_child(_rename_label)

	var rename_row: HBoxContainer = HBoxContainer.new()
	rename_row.add_theme_constant_override("separation", 6)
	insp_col.add_child(rename_row)

	_rename_input = LineEdit.new()
	_rename_input.name = "RenameInput"
	_rename_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_rename_input.text_submitted.connect(func(new_text: String) -> void: request_rename_selected(new_text))
	_rename_input.gui_input.connect(_on_line_edit_gui_input.bind(_rename_input))
	rename_row.add_child(_rename_input)

	_rename_button = Button.new()
	_rename_button.name = "RenameButton"
	_rename_button.text = Localization.t("library.rename_button")
	_rename_button.focus_mode = Control.FOCUS_NONE
	_rename_button.pressed.connect(func() -> void: request_rename_selected(_rename_input.text))
	rename_row.add_child(_rename_button)

	_color_label = Label.new()
	_color_label.text = Localization.t("library.color_label")
	_color_label.add_theme_color_override("font_color", Color(0.93, 0.88, 0.78, 1.0))
	insp_col.add_child(_color_label)

	var presets_row: HBoxContainer = HBoxContainer.new()
	presets_row.add_theme_constant_override("separation", 6)
	insp_col.add_child(presets_row)
	for preset_hex: String in PRESET_SPINE_COLORS:
		var preset_btn: Button = Button.new()
		preset_btn.text = ""
		preset_btn.custom_minimum_size = Vector2(28.0, 24.0)
		preset_btn.tooltip_text = preset_hex
		preset_btn.focus_mode = Control.FOCUS_NONE
		var p_style: StyleBoxFlat = StyleBoxFlat.new()
		p_style.bg_color = Color.from_string(preset_hex, SourceRecord.DEFAULT_SPINE_COLOR)
		p_style.border_color = Color(0.90, 0.84, 0.74, 0.7)
		p_style.set_border_width_all(1)
		p_style.set_corner_radius_all(3)
		preset_btn.add_theme_stylebox_override("normal", p_style)
		preset_btn.pressed.connect(func() -> void: request_recolor_selected(preset_hex))
		presets_row.add_child(preset_btn)

	var color_row: HBoxContainer = HBoxContainer.new()
	color_row.add_theme_constant_override("separation", 6)
	insp_col.add_child(color_row)

	_color_preview = ColorRect.new()
	_color_preview.custom_minimum_size = Vector2(26.0, 26.0)
	_color_preview.color = SourceRecord.DEFAULT_SPINE_COLOR
	color_row.add_child(_color_preview)

	_color_input = LineEdit.new()
	_color_input.name = "ColorInput"
	_color_input.placeholder_text = "#8C3B2B"
	_color_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_color_input.text_changed.connect(func(txt: String) -> void: _update_color_preview(txt))
	_color_input.text_submitted.connect(func(txt: String) -> void: request_recolor_selected(txt))
	_color_input.gui_input.connect(_on_line_edit_gui_input.bind(_color_input))
	color_row.add_child(_color_input)

	_recolor_button = Button.new()
	_recolor_button.name = "RecolorButton"
	_recolor_button.text = Localization.t("library.recolor_button")
	_recolor_button.focus_mode = Control.FOCUS_NONE
	_recolor_button.pressed.connect(func() -> void: request_recolor_selected(_color_input.text))
	color_row.add_child(_recolor_button)

	var actions_spacer: Control = Control.new()
	actions_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	insp_col.add_child(actions_spacer)

	_sync_button = Button.new()
	_sync_button.name = "SyncButton"
	_sync_button.text = Localization.t("library.sync_button")
	_sync_button.focus_mode = Control.FOCUS_NONE
	_sync_button.pressed.connect(func() -> void: request_sync_selected())
	insp_col.add_child(_sync_button)

	_export_button = Button.new()
	_export_button.name = "ExportButton"
	_export_button.text = Localization.t("library.export_button")
	_export_button.focus_mode = Control.FOCUS_NONE
	_export_button.pressed.connect(func() -> void: request_export_selected())
	insp_col.add_child(_export_button)

	_remove_button = Button.new()
	_remove_button.name = "RemoveButton"
	_remove_button.text = Localization.t("library.remove_button")
	_remove_button.focus_mode = Control.FOCUS_NONE
	_remove_button.add_theme_color_override("font_color", Color(1.0, 0.62, 0.58, 1.0))
	_remove_button.pressed.connect(_on_remove_button_pressed)
	insp_col.add_child(_remove_button)

	_feedback_label = Label.new()
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.text = ""
	root_vbox.add_child(_feedback_label)
