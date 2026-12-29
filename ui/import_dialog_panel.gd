class_name ImportDialogPanel
extends Control

signal closed()
signal import_requested(raw_path: String, custom_title: String, dominant_color: String)
signal import_cancel_requested()

var _header_label: Label = null
var _path_label: Label = null
var _title_label: Label = null
var _color_label: Label = null
var _showing_default_hint: bool = true

var _path_input: LineEdit = null
var _pick_folder_button: Button = null
var _pick_file_button: Button = null
var _title_input: LineEdit = null
var _color_input: LineEdit = null
var _import_button: Button = null
var _cancel_button: Button = null
var _close_button: Button = null
var _progress_box: VBoxContainer = null
var _progress_status_label: Label = null
var _progress_bar: ProgressBar = null
var _feedback_box: RichTextLabel = null
var _file_dialog: FileDialog = null
var _import_in_progress: bool = false


static func should_use_native_file_dialog() -> bool:
	return DisplayServer.get_name() != "headless"


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func open_dialog() -> void:
	visible = true
	set_import_in_progress(false)
	_showing_default_hint = true
	if _feedback_box != null:
		_feedback_box.text = Localization.t("import.supported_hint")
	if _path_input != null and _path_input.is_inside_tree():
		_path_input.grab_focus()


func refresh_localization() -> void:
	if _header_label != null:
		_header_label.text = Localization.t("import.title")
	if _close_button != null:
		_close_button.text = Localization.t("import.close")
	if _path_label != null:
		_path_label.text = Localization.t("import.path_label")
	if _path_input != null:
		_path_input.placeholder_text = Localization.t("import.path_placeholder")
	if _pick_folder_button != null:
		_pick_folder_button.text = Localization.t("import.pick_folder")
	if _pick_file_button != null:
		_pick_file_button.text = Localization.t("import.pick_file")
	if _title_label != null:
		_title_label.text = Localization.t("import.title_label")
	if _title_input != null:
		_title_input.placeholder_text = Localization.t("import.title_placeholder")
	if _color_label != null:
		_color_label.text = Localization.t("import.color_label")
	if _color_input != null:
		_color_input.placeholder_text = Localization.t("import.color_placeholder")
	if _cancel_button != null:
		_cancel_button.text = Localization.t("import.cancel")
	if _import_button != null:
		_import_button.text = Localization.t("import.import_button")
	if _showing_default_hint and _feedback_box != null:
		_feedback_box.text = Localization.t("import.supported_hint")


func close_dialog() -> void:
	if _file_dialog != null and _file_dialog.visible:
		_file_dialog.hide()
	if _import_in_progress:
		import_cancel_requested.emit()
		set_import_in_progress(false)
	if not visible:
		return
	visible = false
	closed.emit()


func set_import_in_progress(
	active: bool,
	status_text: String = "",
	progress_ratio: float = -1.0
) -> void:
	_import_in_progress = active

	if _import_button != null:
		_import_button.disabled = active
	if _pick_folder_button != null:
		_pick_folder_button.disabled = active
	if _pick_file_button != null:
		_pick_file_button.disabled = active
	if _path_input != null:
		_path_input.editable = not active
	if _title_input != null:
		_title_input.editable = not active
	if _color_input != null:
		_color_input.editable = not active
	if _cancel_button != null:
		_cancel_button.visible = active
		_cancel_button.disabled = not active
	if _progress_box != null:
		_progress_box.visible = active
	if _progress_status_label != null:
		if not status_text.strip_edges().is_empty():
			_progress_status_label.text = status_text.strip_edges()
		elif active:
			_progress_status_label.text = Localization.t("import.in_progress_default")
		else:
			_progress_status_label.text = ""
	if _progress_bar != null:
		if not active:
			_progress_bar.indeterminate = false
			_progress_bar.show_percentage = true
			_progress_bar.value = 0.0
		elif progress_ratio < 0.0:
			_progress_bar.indeterminate = true
			_progress_bar.show_percentage = false
			_progress_bar.value = 0.0
		else:
			_progress_bar.indeterminate = false
			_progress_bar.show_percentage = true
			_progress_bar.value = clampf(progress_ratio, 0.0, 1.0) * 100.0


func is_import_in_progress() -> bool:
	return _import_in_progress


func show_import_result(result: ImportResult, saved_to_disk: bool = true) -> void:
	if _import_in_progress:
		set_import_in_progress(false)
	_showing_default_hint = false
	if _feedback_box == null:
		return
	if result == null:
		_feedback_box.text = Localization.t("import.error_null_result")
		return

	if not result.ok:
		var err_lines: PackedStringArray = PackedStringArray([
			Localization.t("import.failed_header", {"code": result.error_code}),
			result.error_message,
		])
		if not result.warnings.is_empty():
			err_lines.append("")
			err_lines.append(Localization.t("import.warnings_header"))
			for warning: String in result.warnings:
				err_lines.append("• %s" % warning)
		_feedback_box.text = "\n".join(err_lines)
		return

	var status_line: String = (
		Localization.t("import.status_saved", {"path": CatalogRepository.USER_CATALOG_PATH})
		if saved_to_disk
		else Localization.t("import.status_no_changes")
	)
	var lines: PackedStringArray = PackedStringArray([
		Localization.t("import.done_header", {"status": status_line}),
		Localization.t("import.added_sources", {"count": result.added_sources}),
		Localization.t("import.updated_sources", {"count": result.updated_sources}),
		Localization.t("import.added_anchors", {"count": result.added_anchors}),
		Localization.t("import.skipped_items", {"count": result.skipped_items}),
	])
	if not result.warnings.is_empty():
		lines.append("")
		lines.append(Localization.t("import.warnings_count_header", {"count": result.warnings.size()}))
		var max_preview: int = mini(result.warnings.size(), 12)
		for idx: int in range(max_preview):
			lines.append("• %s" % result.warnings[idx])
		if result.warnings.size() > max_preview:
			lines.append(Localization.t("import.warnings_more", {"count": result.warnings.size() - max_preview}))

	_feedback_box.text = "\n".join(lines)


func show_error(message: String) -> void:
	_showing_default_hint = false
	if _feedback_box == null:
		return
	_feedback_box.text = Localization.t("import.error_prefix", {"message": message})


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.028, 0.022, 0.018, 0.80)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.name = "ImportCenterContainer"
	add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "ImportMainPanel"
	panel.custom_minimum_size = Vector2(700.0, 460.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.115, 0.098, 0.082, 0.98)
	style.border_color = Color(0.46, 0.37, 0.27, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var top_bar: HBoxContainer = HBoxContainer.new()
	vbox.add_child(top_bar)

	_header_label = Label.new()
	_header_label.text = Localization.t("import.title")
	_header_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_label.add_theme_font_size_override("font_size", 17)
	top_bar.add_child(_header_label)

	_close_button = Button.new()
	_close_button.text = Localization.t("import.close")
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_dialog)
	top_bar.add_child(_close_button)

	_path_label = Label.new()
	_path_label.text = Localization.t("import.path_label")
	vbox.add_child(_path_label)

	var path_row: HBoxContainer = HBoxContainer.new()
	path_row.add_theme_constant_override("separation", 6)
	vbox.add_child(path_row)

	_path_input = LineEdit.new()
	_path_input.placeholder_text = Localization.t("import.path_placeholder")
	_path_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_input.text_submitted.connect(_on_path_submitted)
	_path_input.gui_input.connect(_on_line_edit_gui_input.bind(_path_input))
	path_row.add_child(_path_input)

	_pick_folder_button = Button.new()
	_pick_folder_button.text = Localization.t("import.pick_folder")
	_pick_folder_button.focus_mode = Control.FOCUS_NONE
	_pick_folder_button.pressed.connect(_on_pick_folder_pressed)
	path_row.add_child(_pick_folder_button)

	_pick_file_button = Button.new()
	_pick_file_button.text = Localization.t("import.pick_file")
	_pick_file_button.focus_mode = Control.FOCUS_NONE
	_pick_file_button.pressed.connect(_on_pick_file_pressed)
	path_row.add_child(_pick_file_button)

	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	vbox.add_child(meta_row)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(title_col)

	_title_label = Label.new()
	_title_label.text = Localization.t("import.title_label")
	title_col.add_child(_title_label)

	_title_input = LineEdit.new()
	_title_input.placeholder_text = Localization.t("import.title_placeholder")
	_title_input.gui_input.connect(_on_line_edit_gui_input.bind(_title_input))
	title_col.add_child(_title_input)

	var color_col: VBoxContainer = VBoxContainer.new()
	color_col.custom_minimum_size = Vector2(190.0, 0.0)
	meta_row.add_child(color_col)

	_color_label = Label.new()
	_color_label.text = Localization.t("import.color_label")
	color_col.add_child(_color_label)

	_color_input = LineEdit.new()
	_color_input.placeholder_text = Localization.t("import.color_placeholder")
	_color_input.gui_input.connect(_on_line_edit_gui_input.bind(_color_input))
	color_col.add_child(_color_input)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_END
	action_row.add_theme_constant_override("separation", 8)
	vbox.add_child(action_row)

	_cancel_button = Button.new()
	_cancel_button.name = "CancelImportButton"
	_cancel_button.text = Localization.t("import.cancel")
	_cancel_button.focus_mode = Control.FOCUS_NONE
	_cancel_button.custom_minimum_size = Vector2(110.0, 0.0)
	_cancel_button.visible = false
	_cancel_button.disabled = true
	_cancel_button.pressed.connect(_on_cancel_pressed)
	action_row.add_child(_cancel_button)

	_import_button = Button.new()
	_import_button.name = "ImportButton"
	_import_button.text = Localization.t("import.import_button")
	_import_button.focus_mode = Control.FOCUS_NONE
	_import_button.custom_minimum_size = Vector2(140.0, 0.0)
	_import_button.pressed.connect(_on_import_pressed)
	action_row.add_child(_import_button)

	_progress_box = VBoxContainer.new()
	_progress_box.name = "ImportProgressBox"
	_progress_box.visible = false
	_progress_box.add_theme_constant_override("separation", 4)
	vbox.add_child(_progress_box)

	_progress_status_label = Label.new()
	_progress_status_label.text = ""
	_progress_status_label.add_theme_font_size_override("font_size", 12)
	_progress_status_label.add_theme_color_override("font_color", Color(0.92, 0.83, 0.67, 1.0))
	_progress_box.add_child(_progress_status_label)

	_progress_bar = ProgressBar.new()
	_progress_bar.name = "ImportProgressBar"
	_progress_bar.min_value = 0.0
	_progress_bar.max_value = 100.0
	_progress_bar.value = 0.0
	_progress_bar.custom_minimum_size = Vector2(0.0, 18.0)
	_progress_box.add_child(_progress_bar)

	var feedback_panel: PanelContainer = PanelContainer.new()
	feedback_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fb_style: StyleBoxFlat = StyleBoxFlat.new()
	fb_style.bg_color = Color(0.072, 0.062, 0.052, 1.0)
	fb_style.border_color = Color(0.32, 0.26, 0.20, 1.0)
	fb_style.set_border_width_all(1)
	fb_style.set_corner_radius_all(4)
	fb_style.content_margin_left = 10
	fb_style.content_margin_right = 10
	fb_style.content_margin_top = 8
	fb_style.content_margin_bottom = 8
	feedback_panel.add_theme_stylebox_override("panel", fb_style)
	vbox.add_child(feedback_panel)

	_feedback_box = RichTextLabel.new()
	_feedback_box.bbcode_enabled = false
	_feedback_box.selection_enabled = true
	_feedback_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_feedback_box.add_theme_color_override("default_color", Color(0.90, 0.85, 0.77, 1.0))
	feedback_panel.add_child(_feedback_box)

	_file_dialog = FileDialog.new()
	_file_dialog.name = "ImportFileDialog"
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = should_use_native_file_dialog()
	var docs_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).strip_edges()
	if not docs_dir.is_empty():
		_file_dialog.current_dir = docs_dir
	_file_dialog.dir_selected.connect(_on_file_dialog_selected)
	_file_dialog.file_selected.connect(_on_file_dialog_selected)
	add_child(_file_dialog)


func _on_line_edit_gui_input(event: InputEvent, field: LineEdit) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
		if field != null:
			field.release_focus()
			field.accept_event()
		close_dialog()


func _on_pick_folder_pressed() -> void:
	if _import_in_progress:
		return
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_file_dialog.filters = PackedStringArray()
	_file_dialog.title = Localization.t("import.dialog_folder_title")
	_file_dialog.popup_centered_ratio(0.65)


func _on_pick_file_pressed() -> void:
	if _import_in_progress:
		return
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.filters = PackedStringArray([
		"*.zip, *.csv, *.json, *.txt, *.md, *.png, *.jpg, *.jpeg, *.webp, *.pdf, *.docx, *.xlsx, *.xlsm, *.pptx ; %s" % Localization.t("import.filter_all"),
		"*.pdf, *.docx, *.xlsx, *.xlsm, *.pptx ; %s" % Localization.t("import.filter_docs"),
		"*.zip, *.csv, *.json, *.txt, *.md, *.png, *.jpg, *.jpeg, *.webp ; %s" % Localization.t("import.filter_text_img")
	])
	_file_dialog.title = Localization.t("import.dialog_file_title")
	_file_dialog.popup_centered_ratio(0.65)


func _on_file_dialog_selected(selected_path: String) -> void:
	_path_input.text = selected_path


func _on_path_submitted(_new_text: String) -> void:
	_on_import_pressed()


func _on_cancel_pressed() -> void:
	if not _import_in_progress:
		return
	if _progress_status_label != null:
		_progress_status_label.text = Localization.t("import.canceling")
	import_cancel_requested.emit()


func _on_import_pressed() -> void:
	if _import_in_progress:
		return
	var raw_path: String = _path_input.text.strip_edges()
	if raw_path.is_empty():
		show_error(Localization.t("import.error_missing_path"))
		return

	var raw_color: String = _color_input.text.strip_edges()
	var valid_color: String = AdapterUtils.sanitize_hex_color(raw_color)
	if not raw_color.is_empty() and valid_color.is_empty():
		show_error(Localization.t("import.error_invalid_color", {"color": raw_color}))
		return

	import_requested.emit(raw_path, _title_input.text.strip_edges(), valid_color)