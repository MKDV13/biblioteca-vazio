class_name SettingsPanel
extends Control

signal closed()
signal settings_changed(settings: UserSettings)

const MOOD_OPTIONS: Array[Dictionary] = [
	{"id": "amber_vigil", "label": "Vigília Âmbar"},
	{"id": "cold_rain", "label": "Chuva Fria"},
	{"id": "pure_silence", "label": "Silêncio Puro"},
]

const EVENT_PROFILE_OPTIONS: Array[Dictionary] = [
	{"id": "off", "label": "Desligado"},
	{"id": "contemplative", "label": "Contemplativo"},
	{"id": "full_liminal", "label": "Liminal Completo"},
]

const READER_THEME_OPTIONS: Array[Dictionary] = [
	{"id": "ivory_paper", "label": "Papel Marfim"},
	{"id": "sepia_night", "label": "Sépia Noturno"},
	{"id": "high_contrast", "label": "Alto Contraste"},
]

const RENDER_SCALE_OPTIONS: Array[Dictionary] = [
	{"id": "auto", "label": "Automática"},
	{"id": "hd4000_75", "label": "HD 4000 (75%)"},
	{"id": "balanced_85", "label": "Equilibrada (85%)"},
	{"id": "native_100", "label": "Nativa (100%)"},
]

var _working_settings: UserSettings = UserSettings.new()
var _syncing_ui: bool = false

var _mood_selector: OptionButton = null
var _event_profile_selector: OptionButton = null
var _grain_slider: HSlider = null
var _grain_value_label: Label = null
var _reader_theme_selector: OptionButton = null
var _render_scale_selector: OptionButton = null
var _master_volume_slider: HSlider = null
var _master_volume_value_label: Label = null
var _footsteps_checkbox: CheckBox = null
var _mouse_sens_slider: HSlider = null
var _mouse_sens_value_label: Label = null
var _invert_y_checkbox: CheckBox = null
var _fov_slider: HSlider = null
var _fov_value_label: Label = null
var _headbob_checkbox: CheckBox = null
var _restore_button: Button = null
var _close_button: Button = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_sync_controls_from_settings()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
		close_settings()
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func open_settings(settings: UserSettings) -> void:
	_working_settings = UserSettings.new()
	if settings != null:
		_working_settings.apply_from_dictionary(settings.to_dictionary())
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	visible = true


func close_settings() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func get_current_settings() -> UserSettings:
	_working_settings.clamp_all()
	return _working_settings


func restore_defaults() -> void:
	_working_settings.reset_defaults()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_mood_preset(preset: String) -> void:
	_working_settings.mood_preset = preset
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_event_profile(profile: String) -> void:
	_working_settings.event_profile = profile
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_reader_theme(theme_id: String) -> void:
	_working_settings.reader_theme = theme_id
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_render_scale_profile(profile: String) -> void:
	_working_settings.render_scale_profile = profile
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_master_volume(value: float) -> void:
	_working_settings.master_volume = value
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_mouse_sensitivity(value: float) -> void:
	_working_settings.mouse_sensitivity = value
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_fov_deg(value: float) -> void:
	_working_settings.fov_deg = value
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_grain_intensity(value: float) -> void:
	_working_settings.grain_intensity = value
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_headbob_enabled(enabled: bool) -> void:
	_working_settings.headbob_enabled = enabled
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_footsteps_enabled(enabled: bool) -> void:
	_working_settings.footsteps_enabled = enabled
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_invert_y(enabled: bool) -> void:
	_working_settings.invert_y = enabled
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func _sync_controls_from_settings() -> void:
	_syncing_ui = true
	_working_settings.clamp_all()

	_select_option_by_id(_mood_selector, MOOD_OPTIONS, _working_settings.mood_preset)
	_select_option_by_id(_event_profile_selector, EVENT_PROFILE_OPTIONS, _working_settings.event_profile)
	_select_option_by_id(_reader_theme_selector, READER_THEME_OPTIONS, _working_settings.reader_theme)
	_select_option_by_id(_render_scale_selector, RENDER_SCALE_OPTIONS, _working_settings.render_scale_profile)

	if _grain_slider != null:
		_grain_slider.value = roundf(_working_settings.grain_intensity * 100.0)
	if _grain_value_label != null:
		_grain_value_label.text = "%d%%" % int(round(_working_settings.grain_intensity * 100.0))

	if _master_volume_slider != null:
		_master_volume_slider.value = roundf(_working_settings.master_volume * 100.0)
	if _master_volume_value_label != null:
		_master_volume_value_label.text = "%d%%" % int(round(_working_settings.master_volume * 100.0))

	if _footsteps_checkbox != null:
		_footsteps_checkbox.button_pressed = _working_settings.footsteps_enabled

	if _mouse_sens_slider != null:
		_mouse_sens_slider.value = _working_settings.mouse_sensitivity
	if _mouse_sens_value_label != null:
		_mouse_sens_value_label.text = "%.4f" % _working_settings.mouse_sensitivity

	if _invert_y_checkbox != null:
		_invert_y_checkbox.button_pressed = _working_settings.invert_y

	if _fov_slider != null:
		_fov_slider.value = roundf(_working_settings.fov_deg)
	if _fov_value_label != null:
		_fov_value_label.text = "%d°" % int(round(_working_settings.fov_deg))

	if _headbob_checkbox != null:
		_headbob_checkbox.button_pressed = _working_settings.headbob_enabled

	_syncing_ui = false


func _select_option_by_id(selector: OptionButton, options: Array[Dictionary], target_id: String) -> void:
	if selector == null:
		return
	for idx: int in range(options.size()):
		if str(options[idx]["id"]) == target_id:
			selector.selected = idx
			return
	if selector.item_count > 0:
		selector.selected = 0


func _emit_changed() -> void:
	if _syncing_ui:
		return
	_working_settings.clamp_all()
	settings_changed.emit(_working_settings)


func _on_mood_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= MOOD_OPTIONS.size():
		return
	_working_settings.mood_preset = str(MOOD_OPTIONS[index]["id"])
	_emit_changed()


func _on_event_profile_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= EVENT_PROFILE_OPTIONS.size():
		return
	_working_settings.event_profile = str(EVENT_PROFILE_OPTIONS[index]["id"])
	_emit_changed()


func _on_reader_theme_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= READER_THEME_OPTIONS.size():
		return
	_working_settings.reader_theme = str(READER_THEME_OPTIONS[index]["id"])
	_emit_changed()


func _on_render_scale_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= RENDER_SCALE_OPTIONS.size():
		return
	_working_settings.render_scale_profile = str(RENDER_SCALE_OPTIONS[index]["id"])
	_emit_changed()


func _on_grain_changed(value: float) -> void:
	if _grain_value_label != null:
		_grain_value_label.text = "%d%%" % int(round(value))
	if _syncing_ui:
		return
	_working_settings.grain_intensity = value / 100.0
	_emit_changed()


func _on_master_volume_changed(value: float) -> void:
	if _master_volume_value_label != null:
		_master_volume_value_label.text = "%d%%" % int(round(value))
	if _syncing_ui:
		return
	_working_settings.master_volume = value / 100.0
	_emit_changed()


func _on_mouse_sens_changed(value: float) -> void:
	if _mouse_sens_value_label != null:
		_mouse_sens_value_label.text = "%.4f" % value
	if _syncing_ui:
		return
	_working_settings.mouse_sensitivity = value
	_emit_changed()


func _on_fov_changed(value: float) -> void:
	if _fov_value_label != null:
		_fov_value_label.text = "%d°" % int(round(value))
	if _syncing_ui:
		return
	_working_settings.fov_deg = value
	_emit_changed()


func _on_footsteps_toggled(pressed: bool) -> void:
	if _syncing_ui:
		return
	_working_settings.footsteps_enabled = pressed
	_emit_changed()


func _on_invert_y_toggled(pressed: bool) -> void:
	if _syncing_ui:
		return
	_working_settings.invert_y = pressed
	_emit_changed()


func _on_headbob_toggled(pressed: bool) -> void:
	if _syncing_ui:
		return
	_working_settings.headbob_enabled = pressed
	_emit_changed()


func _add_section_header(parent: VBoxContainer, text: String) -> void:
	var sep: HSeparator = HSeparator.new()
	parent.add_child(sep)
	var lbl: Label = Label.new()
	lbl.text = text
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	parent.add_child(lbl)


func _create_option_row(
	parent: VBoxContainer,
	label_text: String,
	node_name: String,
	options: Array[Dictionary],
	callback: Callable
) -> OptionButton:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	row.add_child(lbl)

	var selector: OptionButton = OptionButton.new()
	selector.name = node_name
	selector.custom_minimum_size = Vector2(220.0, 0.0)
	selector.focus_mode = Control.FOCUS_NONE
	for opt: Dictionary in options:
		selector.add_item(str(opt["label"]))
	selector.item_selected.connect(callback)
	row.add_child(selector)
	return selector


func _create_slider_row(
	parent: VBoxContainer,
	label_text: String,
	node_name: String,
	min_val: float,
	max_val: float,
	step_val: float,
	callback: Callable
) -> Array:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = label_text
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	row.add_child(lbl)

	var slider: HSlider = HSlider.new()
	slider.name = node_name
	slider.min_value = min_val
	slider.max_value = max_val
	slider.step = step_val
	slider.custom_minimum_size = Vector2(180.0, 20.0)
	slider.focus_mode = Control.FOCUS_NONE
	slider.value_changed.connect(callback)
	row.add_child(slider)

	var value_lbl: Label = Label.new()
	value_lbl.custom_minimum_size = Vector2(56.0, 0.0)
	value_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	value_lbl.add_theme_color_override("font_color", Color(0.84, 0.77, 0.65, 1.0))
	row.add_child(value_lbl)
	return [slider, value_lbl]


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.030, 0.024, 0.018, 0.82)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "SettingsMainPanel"
	main_panel.custom_minimum_size = Vector2(640.0, 540.0)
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
	root_vbox.add_theme_constant_override("separation", 10)
	main_panel.add_child(root_vbox)

	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_vbox.add_child(top_bar)

	var title_lbl: Label = Label.new()
	title_lbl.text = "Configurações"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.89, 0.80, 1.0))
	top_bar.add_child(title_lbl)

	_restore_button = Button.new()
	_restore_button.name = "RestoreDefaultsButton"
	_restore_button.text = "Restaurar padrões"
	_restore_button.focus_mode = Control.FOCUS_NONE
	_restore_button.pressed.connect(restore_defaults)
	top_bar.add_child(_restore_button)

	_close_button = Button.new()
	_close_button.name = "CloseSettingsButton"
	_close_button.text = "Fechar (Esc)"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_settings)
	top_bar.add_child(_close_button)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(scroll)

	var form: VBoxContainer = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 10)
	scroll.add_child(form)

	_add_section_header(form, "Atmosfera")
	_mood_selector = _create_option_row(
		form,
		"Humor do vazio",
		"MoodSelector",
		MOOD_OPTIONS,
		_on_mood_selected
	)
	_event_profile_selector = _create_option_row(
		form,
		"Perfil de eventos",
		"EventProfileSelector",
		EVENT_PROFILE_OPTIONS,
		_on_event_profile_selected
	)
	var grain_pair: Array = _create_slider_row(
		form,
		"Grão / Vinheta",
		"GrainIntensitySlider",
		0.0,
		100.0,
		1.0,
		_on_grain_changed
	)
	_grain_slider = grain_pair[0] as HSlider
	_grain_value_label = grain_pair[1] as Label

	_add_section_header(form, "Leitor 2D e Gráficos")
	_reader_theme_selector = _create_option_row(
		form,
		"Tema do Leitor 2D",
		"ReaderThemeSelector",
		READER_THEME_OPTIONS,
		_on_reader_theme_selected
	)
	_render_scale_selector = _create_option_row(
		form,
		"Escala 3D",
		"RenderScaleSelector",
		RENDER_SCALE_OPTIONS,
		_on_render_scale_selected
	)

	_add_section_header(form, "Áudio e Câmera")
	var vol_pair: Array = _create_slider_row(
		form,
		"Volume master",
		"MasterVolumeSlider",
		0.0,
		100.0,
		1.0,
		_on_master_volume_changed
	)
	_master_volume_slider = vol_pair[0] as HSlider
	_master_volume_value_label = vol_pair[1] as Label

	_footsteps_checkbox = CheckBox.new()
	_footsteps_checkbox.name = "FootstepsCheckBox"
	_footsteps_checkbox.text = "Passos 3D ao caminhar"
	_footsteps_checkbox.focus_mode = Control.FOCUS_NONE
	_footsteps_checkbox.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	_footsteps_checkbox.toggled.connect(_on_footsteps_toggled)
	form.add_child(_footsteps_checkbox)

	var sens_pair: Array = _create_slider_row(
		form,
		"Sensibilidade do mouse",
		"MouseSensitivitySlider",
		UserSettings.MIN_MOUSE_SENSITIVITY,
		UserSettings.MAX_MOUSE_SENSITIVITY,
		0.0001,
		_on_mouse_sens_changed
	)
	_mouse_sens_slider = sens_pair[0] as HSlider
	_mouse_sens_value_label = sens_pair[1] as Label

	_invert_y_checkbox = CheckBox.new()
	_invert_y_checkbox.name = "InvertYCheckBox"
	_invert_y_checkbox.text = "Inverter eixo vertical (Y)"
	_invert_y_checkbox.focus_mode = Control.FOCUS_NONE
	_invert_y_checkbox.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	_invert_y_checkbox.toggled.connect(_on_invert_y_toggled)
	form.add_child(_invert_y_checkbox)

	var fov_pair: Array = _create_slider_row(
		form,
		"Campo de visão (FOV)",
		"FovSlider",
		UserSettings.MIN_FOV_DEG,
		UserSettings.MAX_FOV_DEG,
		1.0,
		_on_fov_changed
	)
	_fov_slider = fov_pair[0] as HSlider
	_fov_value_label = fov_pair[1] as Label

	_headbob_checkbox = CheckBox.new()
	_headbob_checkbox.name = "HeadbobCheckBox"
	_headbob_checkbox.text = "Headbob / Micro-física da câmera"
	_headbob_checkbox.focus_mode = Control.FOCUS_NONE
	_headbob_checkbox.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	_headbob_checkbox.toggled.connect(_on_headbob_toggled)
	form.add_child(_headbob_checkbox)

	var note_lbl: Label = Label.new()
	note_lbl.text = "Alterações são aplicadas imediatamente e salvas em user://settings.cfg ao sair."
	note_lbl.add_theme_font_size_override("font_size", 11)
	note_lbl.add_theme_color_override("font_color", Color(0.72, 0.65, 0.55, 1.0))
	root_vbox.add_child(note_lbl)
