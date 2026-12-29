class_name PauseMenuPanel
extends Control

signal resume_requested
signal raise_all_requested
signal collapse_requested
signal filter_tag_requested(raw_tag: String)
signal return_to_desk_requested
signal search_palette_requested
signal import_requested
signal library_manager_requested
signal settings_requested
signal help_requested
signal events_toggle_requested
signal audio_mute_toggle_requested
signal master_volume_changed(volume: float)
signal quit_requested

const COLOR_VEIL: Color = Color(0.025, 0.020, 0.016, 0.72)
const COLOR_PANEL_BG: Color = Color(0.055, 0.044, 0.036, 0.90)
const COLOR_SURFACE_HOVER: Color = Color(0.135, 0.105, 0.078, 0.90)
const COLOR_BRASS_BORDER: Color = Color(0.71, 0.56, 0.34, 0.65)
const COLOR_DIVIDER: Color = Color(0.58, 0.45, 0.28, 0.28)
const COLOR_PANEL_BORDER: Color = Color(0.58, 0.45, 0.28, 0.35)
const COLOR_TITLE: Color = Color(0.95, 0.90, 0.81, 1.0)
const COLOR_SECONDARY: Color = Color(0.74, 0.67, 0.57, 0.88)
const COLOR_ACCENT: Color = Color(0.90, 0.72, 0.40, 1.0)
const COLOR_MUTED_TEXT: Color = Color(0.74, 0.67, 0.57, 0.55)
const COLOR_QUIT_ACCENT: Color = Color(0.92, 0.44, 0.38, 1.0)

var _ui_built: bool = false
var _syncing_ui: bool = false
var _selected_index: int = 0
var _has_active_shelves: bool = false
var _menger_mode: bool = false
var _master_volume: float = 0.8
var _events_enabled: bool = true
var _audio_muted: bool = false
var _tag_values: Array[String] = []
var _catalog_summary_text: String = ""
var _catalog_display_summary_text: String = ""
var _has_catalog_summary: bool = false
var _last_origin_label: String = ""
var _last_shelf_count: int = 0
var _last_item_count: int = 0

var _scroll_container: ScrollContainer = null
var _content_vbox: VBoxContainer = null
var _shelves_row: HBoxContainer = null
var _tag_divider: ColorRect = null
var _tag_row: HBoxContainer = null
var _action_buttons: Array[Button] = []
var _title_label: Label = null
var _tag_header_label: Label = null
var _summary_label: Label = null
var _resume_button: Button = null
var _raise_all_button: Button = null
var _collapse_button: Button = null
var _search_button: Button = null
var _return_desk_button: Button = null
var _import_button: Button = null
var _manager_button: Button = null
var _settings_button: Button = null
var _help_button: Button = null
var _quit_button: Button = null

var _tag_selector: OptionButton = null
var _tag_input: LineEdit = null
var _filter_button: Button = null

var _audio_button: Button = null
var _volume_slider: HSlider = null
var _volume_value_label: Label = null
var _events_button: Button = null

var _style_btn_normal: StyleBoxFlat = null
var _style_btn_selected: StyleBoxFlat = null
var _style_btn_pressed: StyleBoxFlat = null
var _style_btn_secondary_normal: StyleBoxFlat = null
var _style_btn_secondary_hover: StyleBoxFlat = null


func _init() -> void:
	visible = false


func _ready() -> void:
	_ensure_ui_built()


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_catalog_summary_text = Localization.t("pause.summary_loading")
	_catalog_display_summary_text = Localization.t("pause.summary_display", {
		"shelves": 0,
		"shelf_word": Localization.t("pause.shelf_plural"),
		"items": 0,
		"item_word": Localization.t("pause.item_plural"),
	})
	mouse_filter = Control.MOUSE_FILTER_STOP
	focus_mode = Control.FOCUS_ALL
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_styles()
	_build_ui()
	_apply_button_selection(0, false)


func refresh_localization() -> void:
	_ensure_ui_built()
	if _title_label != null:
		_title_label.text = Localization.t("pause.title")
	_set_menu_button_text(_resume_button, "pause.resume", "")
	_set_menu_button_text(_raise_all_button, "pause.raise_all", "")
	_set_menu_button_text(_collapse_button, "pause.collapse_all", "")
	_set_menu_button_text(_search_button, "pause.search", "Ctrl+K")
	_set_menu_button_text(_return_desk_button, "pause.return_to_desk", "R")
	_set_menu_button_text(_import_button, "pause.import", "")
	_set_menu_button_text(_manager_button, "pause.library_manager", "M")
	_set_menu_button_text(_settings_button, "pause.settings", "")
	_set_menu_button_text(_help_button, "pause.help", "F1")
	_set_menu_button_text(_quit_button, "pause.quit", "")

	if _tag_header_label != null:
		_tag_header_label.text = Localization.t("pause.tag_filter_header")
	if _tag_input != null:
		_tag_input.placeholder_text = Localization.t("pause.tag_placeholder")
	if _filter_button != null:
		_filter_button.text = Localization.t("pause.filter_button")

	if _has_catalog_summary:
		set_catalog_summary(_last_origin_label, _last_shelf_count, _last_item_count)
	else:
		_catalog_summary_text = Localization.t("pause.summary_loading")
		_catalog_display_summary_text = Localization.t("pause.summary_display", {
			"shelves": 0,
			"shelf_word": Localization.t("pause.shelf_plural"),
			"items": 0,
			"item_word": Localization.t("pause.item_plural"),
		})
		if _summary_label != null:
			_summary_label.text = _catalog_display_summary_text

	set_available_tags(_tag_values)
	set_events_enabled(_events_enabled)
	set_audio_muted(_audio_muted)
	set_has_active_shelves(_has_active_shelves)


func _set_menu_button_text(btn: Button, key: String, shortcut_hint: String) -> void:
	if btn == null:
		return
	var label_text: String = Localization.t(key)
	btn.text = label_text if shortcut_hint.is_empty() else "%s   (%s)" % [label_text, shortcut_hint]


func _build_serif_font() -> SystemFont:
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Cambria", "Times New Roman", "Serif"])
	return font


func _build_styles() -> void:
	_style_btn_normal = StyleBoxFlat.new()
	_style_btn_normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_btn_normal.border_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_btn_normal.border_width_left = 3
	_style_btn_normal.set_corner_radius_all(3)
	_style_btn_normal.content_margin_left = 12
	_style_btn_normal.content_margin_right = 12
	_style_btn_normal.content_margin_top = 5
	_style_btn_normal.content_margin_bottom = 5

	_style_btn_selected = StyleBoxFlat.new()
	_style_btn_selected.bg_color = COLOR_SURFACE_HOVER
	_style_btn_selected.border_color = COLOR_ACCENT
	_style_btn_selected.border_width_left = 3
	_style_btn_selected.border_width_top = 1
	_style_btn_selected.border_width_right = 1
	_style_btn_selected.border_width_bottom = 1
	_style_btn_selected.set_corner_radius_all(3)
	_style_btn_selected.content_margin_left = 12
	_style_btn_selected.content_margin_right = 12
	_style_btn_selected.content_margin_top = 5
	_style_btn_selected.content_margin_bottom = 5

	_style_btn_pressed = StyleBoxFlat.new()
	_style_btn_pressed.bg_color = Color(0.18, 0.14, 0.095, 0.96)
	_style_btn_pressed.border_color = COLOR_ACCENT
	_style_btn_pressed.border_width_left = 3
	_style_btn_pressed.set_corner_radius_all(3)
	_style_btn_pressed.content_margin_left = 12
	_style_btn_pressed.content_margin_right = 12
	_style_btn_pressed.content_margin_top = 5
	_style_btn_pressed.content_margin_bottom = 5

	_style_btn_secondary_normal = StyleBoxFlat.new()
	_style_btn_secondary_normal.bg_color = Color(0.095, 0.075, 0.058, 0.72)
	_style_btn_secondary_normal.border_color = COLOR_DIVIDER
	_style_btn_secondary_normal.set_border_width_all(1)
	_style_btn_secondary_normal.set_corner_radius_all(4)
	_style_btn_secondary_normal.content_margin_left = 10
	_style_btn_secondary_normal.content_margin_right = 10
	_style_btn_secondary_normal.content_margin_top = 4
	_style_btn_secondary_normal.content_margin_bottom = 4

	_style_btn_secondary_hover = StyleBoxFlat.new()
	_style_btn_secondary_hover.bg_color = COLOR_SURFACE_HOVER
	_style_btn_secondary_hover.border_color = COLOR_BRASS_BORDER
	_style_btn_secondary_hover.set_border_width_all(1)
	_style_btn_secondary_hover.set_corner_radius_all(4)
	_style_btn_secondary_hover.content_margin_left = 10
	_style_btn_secondary_hover.content_margin_right = 10
	_style_btn_secondary_hover.content_margin_top = 4
	_style_btn_secondary_hover.content_margin_bottom = 4


func _build_ui() -> void:
	var veil: ColorRect = ColorRect.new()
	veil.name = "PauseVeil"
	veil.color = COLOR_VEIL
	veil.mouse_filter = Control.MOUSE_FILTER_STOP
	veil.gui_input.connect(_on_veil_gui_input)
	add_child(veil)
	veil.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var panel: PanelContainer = PanelContainer.new()
	panel.name = "PauseMenuCard"
	panel.mouse_filter = Control.MOUSE_FILTER_STOP
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = COLOR_PANEL_BG
	panel_style.border_color = COLOR_PANEL_BORDER
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(6)
	panel_style.content_margin_left = 22
	panel_style.content_margin_right = 22
	panel_style.content_margin_top = 16
	panel_style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", panel_style)
	add_child(panel)

	panel.anchor_left = 0.0
	panel.anchor_right = 0.0
	panel.anchor_top = 0.0
	panel.anchor_bottom = 1.0
	panel.offset_left = 48.0
	panel.offset_right = 528.0
	panel.offset_top = 20.0
	panel.offset_bottom = -20.0
	panel.custom_minimum_size = Vector2(480.0, 0.0)

	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	panel.add_child(_scroll_container)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	_content_vbox = root_vbox
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 4)
	_scroll_container.add_child(root_vbox)

	# Cabeçalho serifado
	_title_label = Label.new()
	_title_label.name = "PauseTitleLabel"
	_title_label.text = Localization.t("pause.title")
	_title_label.add_theme_font_override("font", _build_serif_font())
	_title_label.add_theme_font_size_override("font_size", 19)
	_title_label.add_theme_color_override("font_color", COLOR_TITLE)
	root_vbox.add_child(_title_label)

	_summary_label = Label.new()
	_summary_label.name = "CatalogSummaryLabel"
	_summary_label.text = _catalog_display_summary_text
	_summary_label.clip_text = true
	_summary_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_summary_label.add_theme_font_size_override("font_size", 12)
	_summary_label.add_theme_color_override("font_color", COLOR_SECONDARY)
	root_vbox.add_child(_summary_label)

	root_vbox.add_child(_make_divider())

	# Coluna vertical de ações principais
	_action_buttons.clear()

	_resume_button = _create_menu_button("ResumeButton", Localization.t("pause.resume"), "")
	_resume_button.pressed.connect(_on_resume_pressed)
	root_vbox.add_child(_resume_button)
	_register_action_button(_resume_button)

	var shelves_row: HBoxContainer = HBoxContainer.new()
	_shelves_row = shelves_row
	shelves_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(shelves_row)

	_raise_all_button = _create_menu_button("RaiseAllButton", Localization.t("pause.raise_all"), "")
	_raise_all_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_raise_all_button.pressed.connect(_on_raise_all_pressed)
	shelves_row.add_child(_raise_all_button)
	_register_action_button(_raise_all_button)

	_collapse_button = _create_menu_button("CollapseButton", Localization.t("pause.collapse_all"), "")
	_collapse_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_collapse_button.pressed.connect(_on_collapse_pressed)
	shelves_row.add_child(_collapse_button)
	_register_action_button(_collapse_button)

	_search_button = _create_menu_button("SearchPaletteButton", Localization.t("pause.search"), "Ctrl+K")
	_search_button.pressed.connect(_on_search_pressed)
	root_vbox.add_child(_search_button)
	_register_action_button(_search_button)

	_return_desk_button = _create_menu_button("ReturnToDeskButton", Localization.t("pause.return_to_desk"), "R")
	_return_desk_button.pressed.connect(_on_return_to_desk_pressed)
	root_vbox.add_child(_return_desk_button)
	_register_action_button(_return_desk_button)

	_import_button = _create_menu_button("ImportButton", Localization.t("pause.import"), "")
	_import_button.pressed.connect(_on_import_pressed)
	root_vbox.add_child(_import_button)
	_register_action_button(_import_button)

	_manager_button = _create_menu_button("LibraryManagerButton", Localization.t("pause.library_manager"), "M")
	_manager_button.pressed.connect(_on_manager_pressed)
	root_vbox.add_child(_manager_button)
	_register_action_button(_manager_button)

	_settings_button = _create_menu_button("SettingsButton", Localization.t("pause.settings"), "")
	_settings_button.pressed.connect(_on_settings_pressed)
	root_vbox.add_child(_settings_button)
	_register_action_button(_settings_button)

	_help_button = _create_menu_button("HelpButton", Localization.t("pause.help"), "F1")
	_help_button.pressed.connect(_on_help_pressed)
	root_vbox.add_child(_help_button)
	_register_action_button(_help_button)

	_quit_button = _create_menu_button("QuitButton", Localization.t("pause.quit"), "", true)
	_quit_button.pressed.connect(_on_quit_pressed)
	root_vbox.add_child(_quit_button)
	_register_action_button(_quit_button)

	_tag_divider = _make_divider()
	root_vbox.add_child(_tag_divider)

	# Filtro rápido por tag
	_tag_header_label = Label.new()
	_tag_header_label.text = Localization.t("pause.tag_filter_header")
	_tag_header_label.add_theme_font_size_override("font_size", 11)
	_tag_header_label.add_theme_color_override("font_color", COLOR_ACCENT)
	root_vbox.add_child(_tag_header_label)

	var tag_row: HBoxContainer = HBoxContainer.new()
	_tag_row = tag_row
	tag_row.add_theme_constant_override("separation", 6)
	root_vbox.add_child(tag_row)

	_tag_selector = OptionButton.new()
	_tag_selector.name = "PauseTagSelector"
	_tag_selector.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tag_selector.custom_minimum_size = Vector2(120.0, 0.0)
	_tag_selector.focus_mode = Control.FOCUS_NONE
	_style_input_control(_tag_selector)
	tag_row.add_child(_tag_selector)

	_tag_input = LineEdit.new()
	_tag_input.name = "PauseTagInput"
	_tag_input.placeholder_text = Localization.t("pause.tag_placeholder")
	_tag_input.custom_minimum_size = Vector2(110.0, 0.0)
	_tag_input.add_theme_font_size_override("font_size", 12)
	_tag_input.add_theme_color_override("font_color", COLOR_TITLE)
	_tag_input.add_theme_color_override("font_placeholder_color", COLOR_MUTED_TEXT)
	_style_line_edit(_tag_input)
	_tag_input.text_submitted.connect(_on_tag_input_submitted)
	_tag_input.gui_input.connect(_on_tag_input_gui_input)
	tag_row.add_child(_tag_input)

	_filter_button = _create_secondary_button("PauseFilterButton", Localization.t("pause.filter_button"))
	_filter_button.pressed.connect(_on_filter_pressed)
	tag_row.add_child(_filter_button)

	# Espaço flexível antes do rodapé
	var flex_spacer: Control = Control.new()
	flex_spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	flex_spacer.custom_minimum_size = Vector2(0.0, 4.0)
	root_vbox.add_child(flex_spacer)

	root_vbox.add_child(_make_divider())

	# Rodapé compacto de sessão
	var footer_row: HBoxContainer = HBoxContainer.new()
	footer_row.add_theme_constant_override("separation", 8)
	root_vbox.add_child(footer_row)

	_audio_button = _create_secondary_button("PauseAudioButton", Localization.t("pause.sound_on"))
	_audio_button.custom_minimum_size = Vector2(80.0, 0.0)
	_audio_button.pressed.connect(_on_audio_mute_pressed)
	footer_row.add_child(_audio_button)

	_volume_slider = HSlider.new()
	_volume_slider.name = "PauseVolumeSlider"
	_volume_slider.min_value = 0.0
	_volume_slider.max_value = 100.0
	_volume_slider.step = 1.0
	_volume_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_volume_slider.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_volume_slider.custom_minimum_size = Vector2(72.0, 18.0)
	_volume_slider.focus_mode = Control.FOCUS_NONE
	_volume_slider.value = roundf(_master_volume * 100.0)
	_volume_slider.value_changed.connect(_on_volume_slider_changed)
	footer_row.add_child(_volume_slider)

	_volume_value_label = Label.new()
	_volume_value_label.name = "PauseVolumeValueLabel"
	_volume_value_label.text = "%d%%" % int(round(_master_volume * 100.0))
	_volume_value_label.custom_minimum_size = Vector2(38.0, 0.0)
	_volume_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_volume_value_label.add_theme_font_size_override("font_size", 12)
	_volume_value_label.add_theme_color_override("font_color", COLOR_SECONDARY)
	footer_row.add_child(_volume_value_label)

	_events_button = _create_secondary_button("PauseEventsButton", Localization.t("pause.events_on"))
	_events_button.custom_minimum_size = Vector2(96.0, 0.0)
	_events_button.pressed.connect(_on_events_toggle_pressed)
	footer_row.add_child(_events_button)

	set_available_tags(_tag_values)
	set_events_enabled(_events_enabled)
	set_audio_muted(_audio_muted)
	set_has_active_shelves(_has_active_shelves)


func _make_divider() -> ColorRect:
	var divider: ColorRect = ColorRect.new()
	divider.custom_minimum_size = Vector2(0.0, 1.0)
	divider.color = COLOR_DIVIDER
	divider.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return divider


func _make_spacer(height_px: float) -> Control:
	var spacer: Control = Control.new()
	spacer.custom_minimum_size = Vector2(0.0, height_px)
	spacer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return spacer


func _create_menu_button(node_name: String, label_text: String, shortcut_hint: String, is_quit: bool = false) -> Button:
	var btn: Button = Button.new()
	btn.name = node_name
	btn.alignment = HORIZONTAL_ALIGNMENT_LEFT
	btn.focus_mode = Control.FOCUS_NONE
	btn.text = label_text if shortcut_hint.is_empty() else "%s   (%s)" % [label_text, shortcut_hint]
	btn.add_theme_font_size_override("font_size", 13)
	btn.add_theme_color_override("font_color", COLOR_QUIT_ACCENT if is_quit else COLOR_TITLE)
	btn.add_theme_color_override("font_hover_color", COLOR_QUIT_ACCENT if is_quit else COLOR_TITLE)
	btn.add_theme_color_override("font_pressed_color", COLOR_ACCENT if not is_quit else COLOR_QUIT_ACCENT)
	btn.add_theme_color_override("font_focus_color", COLOR_QUIT_ACCENT if is_quit else COLOR_TITLE)
	btn.add_theme_stylebox_override("normal", _style_btn_normal)
	btn.add_theme_stylebox_override("hover", _style_btn_selected)
	btn.add_theme_stylebox_override("focus", _style_btn_selected)
	btn.add_theme_stylebox_override("pressed", _style_btn_pressed)
	btn.set_meta("is_quit", is_quit)
	return btn


func _create_secondary_button(node_name: String, label_text: String) -> Button:
	var btn: Button = Button.new()
	btn.name = node_name
	btn.text = label_text
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", COLOR_TITLE)
	btn.add_theme_color_override("font_hover_color", COLOR_ACCENT)
	btn.add_theme_color_override("font_pressed_color", COLOR_ACCENT)
	btn.add_theme_stylebox_override("normal", _style_btn_secondary_normal)
	btn.add_theme_stylebox_override("hover", _style_btn_secondary_hover)
	btn.add_theme_stylebox_override("focus", _style_btn_secondary_hover)
	btn.add_theme_stylebox_override("pressed", _style_btn_secondary_hover)
	return btn


func _style_input_control(btn: OptionButton) -> void:
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", COLOR_TITLE)
	btn.add_theme_color_override("font_disabled_color", COLOR_MUTED_TEXT)
	btn.add_theme_stylebox_override("normal", _style_btn_secondary_normal)
	btn.add_theme_stylebox_override("hover", _style_btn_secondary_hover)
	btn.add_theme_stylebox_override("pressed", _style_btn_secondary_hover)
	btn.add_theme_stylebox_override("disabled", _style_btn_secondary_normal)


func _style_line_edit(line_edit: LineEdit) -> void:
	var normal: StyleBoxFlat = StyleBoxFlat.new()
	normal.bg_color = Color(0.08, 0.064, 0.050, 0.85)
	normal.border_color = COLOR_DIVIDER
	normal.set_border_width_all(1)
	normal.set_corner_radius_all(4)
	normal.content_margin_left = 8
	normal.content_margin_right = 8
	normal.content_margin_top = 4
	normal.content_margin_bottom = 4

	var focused: StyleBoxFlat = normal.duplicate() as StyleBoxFlat
	focused.border_color = COLOR_BRASS_BORDER
	line_edit.add_theme_stylebox_override("normal", normal)
	line_edit.add_theme_stylebox_override("focus", focused)


func _register_action_button(btn: Button) -> void:
	var idx: int = _action_buttons.size()
	_action_buttons.append(btn)
	btn.mouse_entered.connect(func() -> void: _apply_button_selection(idx, false))


func _apply_button_selection(index: int, focus_node: bool) -> void:
	if _action_buttons.is_empty():
		_selected_index = 0
		return
	_selected_index = clampi(index, 0, _action_buttons.size() - 1)
	for i: int in range(_action_buttons.size()):
		var btn: Button = _action_buttons[i]
		if btn == null:
			continue
		var is_selected: bool = (i == _selected_index)
		btn.add_theme_stylebox_override("normal", _style_btn_selected if is_selected else _style_btn_normal)
		if is_selected:
			if _scroll_container != null and is_inside_tree() and btn.is_inside_tree():
				_scroll_container.ensure_control_visible(btn)
			if focus_node and is_inside_tree():
				btn.grab_focus()


func _find_next_selectable_index(start: int, delta_dir: int) -> int:
	var count: int = _action_buttons.size()
	if count <= 0:
		return 0
	for offset: int in range(1, count + 1):
		var candidate_idx: int = posmod(start + delta_dir * offset, count)
		var btn: Button = _action_buttons[candidate_idx]
		if btn != null and btn.visible and not btn.disabled:
			return candidate_idx
	return 0


func _on_tag_input_gui_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
		if _tag_input != null:
			_tag_input.release_focus()
			_tag_input.accept_event()
		close_menu()
		resume_requested.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode == KEY_ESCAPE:
		close_menu()
		resume_requested.emit()
		_mark_input_handled()
		return

	if _tag_input != null and _tag_input.has_focus():
		return

	match key_event.keycode:
		KEY_DOWN:
			var next_idx: int = _find_next_selectable_index(_selected_index, 1)
			_apply_button_selection(next_idx, false)
			_mark_input_handled()
			return
		KEY_UP:
			var prev_idx: int = _find_next_selectable_index(_selected_index, -1)
			_apply_button_selection(prev_idx, false)
			_mark_input_handled()
			return
		KEY_ENTER, KEY_KP_ENTER:
			if _selected_index >= 0 and _selected_index < _action_buttons.size():
				var target: Button = _action_buttons[_selected_index]
				if target != null and target.visible and not target.disabled:
					target.pressed.emit()
			_mark_input_handled()
			return


func _mark_input_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func open_menu() -> void:
	_ensure_ui_built()
	visible = true
	_apply_button_selection(0, false)
	if is_inside_tree():
		grab_focus()


func close_menu() -> void:
	visible = false


func is_menu_open() -> bool:
	return visible


func set_catalog_summary(origin_label: String, shelf_count: int, item_count: int) -> void:
	_ensure_ui_built()
	_has_catalog_summary = true
	_last_origin_label = origin_label
	_last_shelf_count = shelf_count
	_last_item_count = item_count
	var shelf_word: String = Localization.t("pause.shelf_singular" if shelf_count == 1 else "pause.shelf_plural")
	var item_word: String = Localization.t("pause.item_singular" if item_count == 1 else "pause.item_plural")
	var clean_origin: String = origin_label.strip_edges()
	if clean_origin.is_empty():
		clean_origin = Localization.t("pause.unknown_origin")
	_catalog_summary_text = Localization.t("pause.summary_full", {
		"shelves": shelf_count,
		"shelf_word": shelf_word,
		"items": item_count,
		"item_word": item_word,
		"origin": clean_origin,
	})
	_catalog_display_summary_text = Localization.t("pause.summary_display", {
		"shelves": shelf_count,
		"shelf_word": shelf_word,
		"items": item_count,
		"item_word": item_word,
	})
	if _summary_label != null:
		_summary_label.text = _catalog_display_summary_text


func get_catalog_summary_text() -> String:
	return _catalog_summary_text


func get_catalog_display_summary_text() -> String:
	return _catalog_display_summary_text


func set_available_tags(tags: Array[String]) -> void:
	_ensure_ui_built()
	_tag_values = tags.duplicate()
	if _tag_selector == null:
		return
	var previous_tag: String = ""
	if _tag_selector.selected >= 0 and _tag_selector.selected < _tag_selector.item_count:
		previous_tag = _tag_selector.get_item_text(_tag_selector.selected)

	_tag_selector.clear()
	if _tag_values.is_empty():
		_tag_selector.add_item(Localization.t("pause.no_tags"))
		_tag_selector.disabled = true
		return

	var restored_idx: int = 0
	for idx: int in range(_tag_values.size()):
		var label: String = "#" + _tag_values[idx]
		_tag_selector.add_item(label)
		if label == previous_tag:
			restored_idx = idx
	_tag_selector.selected = restored_idx
	_tag_selector.disabled = _menger_mode


func set_events_enabled(enabled: bool) -> void:
	_ensure_ui_built()
	_events_enabled = enabled
	if _events_button != null:
		_events_button.text = Localization.t("pause.events_on" if enabled else "pause.events_off")


func set_audio_muted(muted: bool) -> void:
	_ensure_ui_built()
	_audio_muted = muted
	if _audio_button != null:
		_audio_button.text = Localization.t("pause.sound_off" if muted else "pause.sound_on")


func set_master_volume(volume: float) -> void:
	_ensure_ui_built()
	_master_volume = clampf(volume, 0.0, 1.0)
	_syncing_ui = true
	if _volume_slider != null:
		_volume_slider.value = roundf(_master_volume * 100.0)
	if _volume_value_label != null:
		_volume_value_label.text = "%d%%" % int(round(_master_volume * 100.0))
	_syncing_ui = false


func get_master_volume() -> float:
	return _master_volume


func set_has_active_shelves(active: bool) -> void:
	_ensure_ui_built()
	_has_active_shelves = active
	if _collapse_button != null:
		_collapse_button.add_theme_color_override("font_color", COLOR_TITLE if active else COLOR_MUTED_TEXT)
		_collapse_button.tooltip_text = "" if active else Localization.t("pause.no_active_shelves_tooltip")


func set_menger_mode(active: bool) -> void:
	_ensure_ui_built()
	_menger_mode = active
	for btn: Button in [
		_raise_all_button,
		_collapse_button,
		_search_button,
		_import_button,
		_manager_button,
	]:
		if btn != null:
			btn.disabled = active
			btn.visible = not active
	if _shelves_row != null:
		_shelves_row.visible = not active
	if _tag_divider != null:
		_tag_divider.visible = not active
	if _tag_header_label != null:
		_tag_header_label.visible = not active
	if _tag_row != null:
		_tag_row.visible = not active
	if _tag_selector != null:
		_tag_selector.disabled = active or _tag_values.is_empty()
	if _tag_input != null:
		_tag_input.editable = not active
	if _filter_button != null:
		_filter_button.disabled = active
	if active and _selected_index >= 0 and _selected_index < _action_buttons.size():
		var current_btn: Button = _action_buttons[_selected_index]
		if current_btn == null or not current_btn.visible or current_btn.disabled:
			_apply_button_selection(0, false)


func _on_veil_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			_on_resume_pressed()


func _on_resume_pressed() -> void:
	close_menu()
	resume_requested.emit()


func _on_raise_all_pressed() -> void:
	raise_all_requested.emit()


func _on_collapse_pressed() -> void:
	collapse_requested.emit()


func _on_search_pressed() -> void:
	search_palette_requested.emit()


func _on_return_to_desk_pressed() -> void:
	return_to_desk_requested.emit()


func _on_import_pressed() -> void:
	import_requested.emit()


func _on_manager_pressed() -> void:
	library_manager_requested.emit()


func _on_settings_pressed() -> void:
	settings_requested.emit()


func _on_help_pressed() -> void:
	help_requested.emit()


func _on_quit_pressed() -> void:
	quit_requested.emit()


func _on_filter_pressed() -> void:
	var typed: String = _tag_input.text.strip_edges() if _tag_input != null else ""
	if not typed.is_empty():
		filter_tag_requested.emit(typed)
		return
	if _tag_selector != null:
		var selected_idx: int = _tag_selector.selected
		if selected_idx >= 0 and selected_idx < _tag_values.size():
			filter_tag_requested.emit(_tag_values[selected_idx])
			return
	filter_tag_requested.emit("")


func _on_tag_input_submitted(new_text: String) -> void:
	filter_tag_requested.emit(new_text)


func _on_audio_mute_pressed() -> void:
	audio_mute_toggle_requested.emit()


func _on_events_toggle_pressed() -> void:
	events_toggle_requested.emit()


func _on_volume_slider_changed(value: float) -> void:
	if _volume_value_label != null:
		_volume_value_label.text = "%d%%" % int(round(value))
	if _syncing_ui:
		return
	_master_volume = clampf(value / 100.0, 0.0, 1.0)
	master_volume_changed.emit(_master_volume)
