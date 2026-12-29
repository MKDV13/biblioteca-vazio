class_name HelpOverlay
extends Control

signal closed()

var _title_label: Label = null
var _footer_label: Label = null
var _close_button: Button = null
var _columns_scroll: ScrollContainer = null
var _main_panel: PanelContainer = null
var _localized_labels: Array[Dictionary] = []


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	resized.connect(_sync_responsive_size)
	_sync_responsive_size()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo and (key_event.keycode == KEY_ESCAPE or key_event.keycode == KEY_F1):
		close_help()
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func open_help() -> void:
	visible = true
	_sync_responsive_size()
	if _columns_scroll != null:
		_columns_scroll.scroll_vertical = 0


func _sync_responsive_size() -> void:
	if _main_panel == null:
		return
	var target_w: float = 880.0
	var target_h: float = 500.0
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var vp_size: Vector2 = vp.get_visible_rect().size
			if vp_size.x > 0.0 and vp_size.y > 0.0:
				target_w = clampf(vp_size.x - 48.0, 480.0, 880.0)
				target_h = clampf(vp_size.y - 48.0, 320.0, minf(560.0, vp_size.y * 0.86))
	_main_panel.custom_minimum_size = Vector2(target_w, target_h)


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close_help()


func close_help() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func toggle_help() -> void:
	if visible:
		close_help()
	else:
		open_help()


func refresh_localization() -> void:
	if _title_label != null:
		_title_label.text = Localization.t("help.title")
	if _close_button != null:
		_close_button.text = Localization.t("help.close")
	if _footer_label != null:
		_footer_label.text = Localization.t("help.footer")
	for entry: Dictionary in _localized_labels:
		var lbl: Label = entry.get("label", null) as Label
		if lbl != null:
			lbl.text = Localization.t(str(entry.get("key", "")))


func _add_shortcut_section(parent: HBoxContainer, heading_key: String, rows: Array[Array]) -> void:
	var card: PanelContainer = PanelContainer.new()
	card.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var card_style: StyleBoxFlat = StyleBoxFlat.new()
	card_style.bg_color = Color(0.155, 0.130, 0.108, 1.0)
	card_style.border_color = Color(0.38, 0.30, 0.22, 1.0)
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(5)
	card_style.set_content_margin_all(12)
	card.add_theme_stylebox_override("panel", card_style)
	parent.add_child(card)

	var col: VBoxContainer = VBoxContainer.new()
	col.add_theme_constant_override("separation", 8)
	card.add_child(col)

	var title: Label = Label.new()
	title.text = Localization.t(heading_key)
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	col.add_child(title)
	_localized_labels.append({"label": title, "key": heading_key})

	var sep: HSeparator = HSeparator.new()
	col.add_child(sep)

	for row_data: Array in rows:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		col.add_child(line)

		var k_key: String = str(row_data[0])
		var d_key: String = str(row_data[1])

		var key_lbl: Label = Label.new()
		key_lbl.text = Localization.t(k_key)
		key_lbl.custom_minimum_size = Vector2(104.0, 0.0)
		key_lbl.size_flags_horizontal = Control.SIZE_FILL
		key_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		key_lbl.add_theme_font_size_override("font_size", 12)
		key_lbl.add_theme_color_override("font_color", Color(1.0, 0.89, 0.64, 1.0))
		line.add_child(key_lbl)
		_localized_labels.append({"label": key_lbl, "key": k_key})

		var desc_lbl: Label = Label.new()
		desc_lbl.text = Localization.t(d_key)
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.90, 0.85, 0.77, 1.0))
		line.add_child(desc_lbl)
		_localized_labels.append({"label": desc_lbl, "key": d_key})


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.028, 0.022, 0.018, 0.80)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "HelpMainPanel"
	main_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	main_panel.custom_minimum_size = Vector2(880.0, 500.0)
	_main_panel = main_panel
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.120, 0.100, 0.084, 0.98)
	panel_style.border_color = Color(0.46, 0.37, 0.27, 1.0)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 18
	panel_style.content_margin_right = 18
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14
	main_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(main_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 12)
	main_panel.add_child(root_vbox)

	var top_bar: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(top_bar)

	_title_label = Label.new()
	_title_label.text = Localization.t("help.title")
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.80, 1.0))
	top_bar.add_child(_title_label)

	_close_button = Button.new()
	_close_button.text = Localization.t("help.close")
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_help)
	top_bar.add_child(_close_button)

	_columns_scroll = ScrollContainer.new()
	_columns_scroll.name = "HelpColumnsScroll"
	_columns_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_columns_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_columns_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_columns_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	root_vbox.add_child(_columns_scroll)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	columns.add_theme_constant_override("separation", 12)
	_columns_scroll.add_child(columns)

	_localized_labels.clear()
	_add_shortcut_section(columns, "help.section_explore", [
		["help.key_wasd", "help.desc_wasd"],
		["help.key_tab", "help.desc_tab"],
		["help.key_rmb", "help.desc_rmb"],
		["help.key_zoom", "help.desc_zoom"],
		["help.key_interact", "help.desc_interact"],
		["help.key_q", "help.desc_q"],
		["help.key_r", "help.desc_r"],
		["help.key_ctrl_k", "help.desc_ctrl_k"],
		["help.key_m", "help.desc_m"],
		["help.key_esc_pause", "help.desc_esc_pause"],
		["help.key_f1", "help.desc_f1"],
	])

	_add_shortcut_section(columns, "help.section_desk", [
		["help.key_l", "help.desc_l"],
		["help.key_t", "help.desc_t"],
		["help.key_drag_pad", "help.desc_drag_pad"],
		["help.key_click_pages", "help.desc_click_pages"],
		["help.key_desk_arrows", "help.desc_desk_arrows"],
		["help.key_tabs", "help.desc_tabs"],
		["help.key_spine_center", "help.desc_spine_center"],
		["help.key_color_pads", "help.desc_color_pads"],
		["help.key_recent_stack", "help.desc_recent_stack"],
	])

	_add_shortcut_section(columns, "help.section_reader", [
		["help.key_reader_prev", "help.desc_reader_prev"],
		["help.key_reader_next", "help.desc_reader_next"],
		["help.key_reader_zoom", "help.desc_reader_zoom"],
		["help.key_reader_focus", "help.desc_reader_focus"],
		["help.key_reader_esc", "help.desc_reader_esc"],
	])

	_footer_label = Label.new()
	_footer_label.text = Localization.t("help.footer")
	_footer_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_footer_label.add_theme_font_size_override("font_size", 12)
	_footer_label.add_theme_color_override("font_color", Color(0.75, 0.67, 0.56, 1.0))
	root_vbox.add_child(_footer_label)
