class_name SettingsPanel
extends Control

signal closed()
signal settings_changed(settings: UserSettings)

const CONFIRM_TIMEOUT_SEC: float = 3.0
const DEFAULT_MOUSE_SENSITIVITY: float = 0.0025

const MOOD_OPTIONS: Array[Dictionary] = [
	{"id": "amber_vigil", "label_key": "settings.mood_amber_vigil"},
	{"id": "cold_rain", "label_key": "settings.mood_cold_rain"},
	{"id": "pure_silence", "label_key": "settings.mood_pure_silence"},
]

const EVENT_PROFILE_OPTIONS: Array[Dictionary] = [
	{"id": "off", "label_key": "settings.event_off"},
	{"id": "contemplative", "label_key": "settings.event_contemplative"},
	{"id": "full_liminal", "label_key": "settings.event_full_liminal"},
]

const HORROR_INTENSITY_OPTIONS: Array[Dictionary] = [
	{"id": "1", "value": 1, "label_key": "settings.horror_1"},
	{"id": "2", "value": 2, "label_key": "settings.horror_2"},
	{"id": "3", "value": 3, "label_key": "settings.horror_3"},
]

const ARCHITECTURE_MODE_OPTIONS: Array[Dictionary] = [
	{"id": "organic", "label_key": "settings.arch_organic"},
	{"id": "tier_0", "label_key": "settings.arch_tier_0"},
	{"id": "tier_1", "label_key": "settings.arch_tier_1"},
	{"id": "tier_2", "label_key": "settings.arch_tier_2"},
	{"id": "tier_3", "label_key": "settings.arch_tier_3"},
]

const READER_THEME_OPTIONS: Array[Dictionary] = [
	{"id": "ivory_paper", "label_key": "settings.theme_ivory_paper"},
	{"id": "sepia_night", "label_key": "settings.theme_sepia_night"},
	{"id": "high_contrast", "label_key": "settings.theme_high_contrast"},
]

const RENDER_SCALE_OPTIONS: Array[Dictionary] = [
	{"id": "auto", "label_key": "settings.scale_auto"},
	{"id": "hd4000_75", "label_key": "settings.scale_hd4000_75"},
	{"id": "balanced_85", "label_key": "settings.scale_balanced_85"},
	{"id": "native_100", "label_key": "settings.scale_native_100"},
]

var _working_settings: UserSettings = UserSettings.new()
var _syncing_ui: bool = false
var _supported_locales: Array[String] = []

var _title_label: Label = null
var _footer_note_label: Label = null
var _section_headers: Array[Dictionary] = []
var _row_labels: Array[Dictionary] = []
var _phobias_header_label: Label = null

var _language_selector: OptionButton = null
var _mood_selector: OptionButton = null
var _event_profile_selector: OptionButton = null
var _horror_intensity_selector: OptionButton = null
var _phobia_checkboxes: Dictionary = {}
var _architecture_mode_selector: OptionButton = null
var _checkbox_icon_unchecked: ImageTexture = null
var _checkbox_icon_checked: ImageTexture = null
var _grain_slider: HSlider = null
var _grain_value_label: Label = null
var _reader_theme_selector: OptionButton = null
var _render_scale_selector: OptionButton = null
var _desk_item_shadows_checkbox: CheckBox = null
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
var _update_request: HTTPRequest = null
var _update_version_label: Label = null
var _update_check_button: Button = null
var _update_status_label: Label = null
var _update_open_release_button: Button = null
var _update_check_in_progress: bool = false
var _update_status_key: String = ""
var _update_status_params: Dictionary = {}
var _latest_release_url: String = ""
var _scroll_container: ScrollContainer = null
var _main_panel: PanelContainer = null
var _restore_confirm_armed: bool = false
var _restore_confirm_deadline_msec: int = 0


static func format_mouse_sensitivity_percent(value: float) -> String:
	var safe_val: float = DEFAULT_MOUSE_SENSITIVITY if (is_nan(value) or is_inf(value)) else value
	return "%d%%" % maxi(int(round((safe_val / DEFAULT_MOUSE_SENSITIVITY) * 100.0)), 1)


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	_build_ui()
	_sync_controls_from_settings()


func _process(_delta: float) -> void:
	if _restore_confirm_armed and Time.get_ticks_msec() >= _restore_confirm_deadline_msec:
		_disarm_restore_confirm()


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
	_disarm_restore_confirm()
	_working_settings = UserSettings.new()
	if settings != null:
		_working_settings.apply_from_dictionary(settings.to_dictionary())
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	visible = true
	_sync_panel_width()
	_reset_scroll_to_top()
	if is_inside_tree():
		call_deferred("_reset_scroll_to_top")


func _sync_panel_width() -> void:
	if _main_panel == null:
		return
	var target_w: float = 700.0
	if is_inside_tree():
		var vp: Viewport = get_viewport()
		if vp != null:
			var vp_w: float = vp.get_visible_rect().size.x
			if vp_w > 0.0 and vp_w < 740.0:
				target_w = clampf(vp_w - 40.0, 480.0, 700.0)
	_main_panel.custom_minimum_size = Vector2(target_w, 540.0)


func get_scroll_vertical() -> int:
	if _scroll_container == null:
		return 0
	return _scroll_container.scroll_vertical


func _reset_scroll_to_top() -> void:
	if _scroll_container != null:
		_scroll_container.scroll_vertical = 0


func close_settings() -> void:
	_disarm_restore_confirm()
	if not visible:
		return
	visible = false
	closed.emit()


func get_current_settings() -> UserSettings:
	_working_settings.clamp_all()
	return _working_settings


func _disarm_restore_confirm() -> void:
	_restore_confirm_armed = false
	_restore_confirm_deadline_msec = 0
	if _restore_button != null:
		_restore_button.text = Localization.t("settings.restore_defaults")
	set_process(false)


func _on_restore_button_pressed() -> void:
	var now_ms: int = Time.get_ticks_msec()
	if _restore_confirm_armed and now_ms < _restore_confirm_deadline_msec:
		_disarm_restore_confirm()
		restore_defaults()
		return
	_restore_confirm_armed = true
	_restore_confirm_deadline_msec = now_ms + int(CONFIRM_TIMEOUT_SEC * 1000.0)
	if _restore_button != null:
		_restore_button.text = Localization.t("ui.confirm_again")
	set_process(true)


func restore_defaults() -> void:
	_disarm_restore_confirm()
	_working_settings.reset_defaults()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_language(locale: String) -> void:
	_working_settings.language = Localization.normalize_locale(locale)
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func get_language_selector() -> OptionButton:
	return _language_selector


func refresh_localization() -> void:
	if _title_label != null:
		_title_label.text = Localization.t("settings.title")
	if _restore_button != null:
		_restore_button.text = Localization.t("settings.restore_defaults")
	_disarm_restore_confirm()
	if _close_button != null:
		_close_button.text = Localization.t("settings.close")
	if _phobias_header_label != null:
		_phobias_header_label.text = Localization.t("settings.phobias_header")
	if _footer_note_label != null:
		_footer_note_label.text = Localization.t("settings.footer_note")
	if _update_version_label != null:
		_update_version_label.text = Localization.t("update.current_version", {"version": UpdateChecker.get_current_version()})
	if _update_check_button != null:
		_update_check_button.text = Localization.t("update.check")
	if _update_open_release_button != null:
		_update_open_release_button.text = Localization.t("update.open_release")
	if _update_status_label != null and not _update_status_key.is_empty():
		_update_status_label.text = Localization.t(_update_status_key, _update_status_params)

	for header_entry: Dictionary in _section_headers:
		var lbl: Label = header_entry.get("label", null) as Label
		if lbl != null:
			lbl.text = Localization.t(str(header_entry.get("key", "")))

	for row_entry: Dictionary in _row_labels:
		var lbl: Label = row_entry.get("label", null) as Label
		if lbl != null:
			lbl.text = Localization.t(str(row_entry.get("key", "")))

	_refresh_option_labels(_mood_selector, MOOD_OPTIONS)
	_refresh_option_labels(_event_profile_selector, EVENT_PROFILE_OPTIONS)
	_refresh_option_labels(_horror_intensity_selector, HORROR_INTENSITY_OPTIONS)
	_refresh_option_labels(_architecture_mode_selector, ARCHITECTURE_MODE_OPTIONS)
	_refresh_option_labels(_reader_theme_selector, READER_THEME_OPTIONS)
	_refresh_option_labels(_render_scale_selector, RENDER_SCALE_OPTIONS)

	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		var cb_var: Variant = _phobia_checkboxes.get(phobia_id, null)
		if cb_var is CheckBox:
			var cb: CheckBox = cb_var as CheckBox
			var phobia_text: String = Localization.t("settings.phobia_" + phobia_id)
			cb.text = phobia_text
			cb.tooltip_text = phobia_text

	if _footsteps_checkbox != null:
		_footsteps_checkbox.text = Localization.t("settings.footsteps")
	if _invert_y_checkbox != null:
		_invert_y_checkbox.text = Localization.t("settings.invert_y")
	if _headbob_checkbox != null:
		_headbob_checkbox.text = Localization.t("settings.headbob")
	if _desk_item_shadows_checkbox != null:
		_desk_item_shadows_checkbox.text = Localization.t("settings.desk_item_shadows")


func _refresh_option_labels(selector: OptionButton, options: Array[Dictionary]) -> void:
	if selector == null:
		return
	var saved_sel: int = selector.selected
	for idx: int in range(options.size()):
		if idx < selector.item_count:
			selector.set_item_text(idx, Localization.t(str(options[idx]["label_key"])))
	if saved_sel >= 0 and saved_sel < selector.item_count:
		selector.selected = saved_sel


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


func set_horror_intensity(level: int) -> void:
	_working_settings.horror_intensity = level
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func set_phobia_enabled(phobia_id: String, enabled: bool) -> void:
	_working_settings.set_phobia_enabled(phobia_id, enabled)
	_working_settings.clamp_all()
	_sync_controls_from_settings()
	settings_changed.emit(_working_settings)


func get_phobia_checkbox(phobia_id: String) -> CheckBox:
	var clean_id: String = phobia_id.strip_edges().to_lower()
	var cb_var: Variant = _phobia_checkboxes.get(clean_id, null)
	if cb_var is CheckBox:
		return cb_var as CheckBox
	return null


func set_architecture_mode(mode: String) -> void:
	_working_settings.architecture_mode = mode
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


func set_desk_item_shadows_enabled(enabled: bool) -> void:
	_working_settings.desk_item_shadows_enabled = enabled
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

	if _language_selector != null:
		var lang_idx: int = _supported_locales.find(_working_settings.language)
		_language_selector.selected = maxi(lang_idx, 0)

	_select_option_by_id(_mood_selector, MOOD_OPTIONS, _working_settings.mood_preset)
	_select_option_by_id(_event_profile_selector, EVENT_PROFILE_OPTIONS, _working_settings.event_profile)
	_select_option_by_id(_horror_intensity_selector, HORROR_INTENSITY_OPTIONS, str(_working_settings.horror_intensity))
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		var cb_var: Variant = _phobia_checkboxes.get(phobia_id, null)
		if cb_var is CheckBox:
			(cb_var as CheckBox).button_pressed = _working_settings.is_phobia_enabled(phobia_id)
	_select_option_by_id(_architecture_mode_selector, ARCHITECTURE_MODE_OPTIONS, _working_settings.architecture_mode)
	_select_option_by_id(_reader_theme_selector, READER_THEME_OPTIONS, _working_settings.reader_theme)
	_select_option_by_id(_render_scale_selector, RENDER_SCALE_OPTIONS, _working_settings.render_scale_profile)
	if _desk_item_shadows_checkbox != null:
		_desk_item_shadows_checkbox.button_pressed = _working_settings.desk_item_shadows_enabled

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
		_mouse_sens_value_label.text = format_mouse_sensitivity_percent(_working_settings.mouse_sensitivity)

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


func _on_language_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= _supported_locales.size():
		return
	_working_settings.language = _supported_locales[index]
	_emit_changed()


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


func _on_horror_intensity_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= HORROR_INTENSITY_OPTIONS.size():
		return
	_working_settings.horror_intensity = int(HORROR_INTENSITY_OPTIONS[index]["value"])
	_emit_changed()


func _on_phobia_toggled(pressed: bool, phobia_id: String) -> void:
	if _syncing_ui:
		return
	_working_settings.set_phobia_enabled(phobia_id, pressed)
	_emit_changed()


func _on_architecture_mode_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= ARCHITECTURE_MODE_OPTIONS.size():
		return
	_working_settings.architecture_mode = str(ARCHITECTURE_MODE_OPTIONS[index]["id"])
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


func _on_desk_item_shadows_toggled(pressed: bool) -> void:
	if _syncing_ui:
		return
	_working_settings.desk_item_shadows_enabled = pressed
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
		_mouse_sens_value_label.text = format_mouse_sensitivity_percent(value)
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


func _add_section_header(parent: VBoxContainer, text_key: String, add_separator: bool = true) -> void:
	if add_separator:
		var sep: HSeparator = HSeparator.new()
		parent.add_child(sep)
	var lbl: Label = Label.new()
	lbl.text = Localization.t(text_key)
	lbl.add_theme_font_size_override("font_size", 14)
	lbl.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	parent.add_child(lbl)
	_section_headers.append({"label": lbl, "key": text_key})


func _build_checkbox_icon(checked: bool) -> ImageTexture:
	var size: int = 18
	var img: Image = Image.create(size, size, false, Image.FORMAT_RGBA8)
	var bg_col: Color = Color(0.84, 0.64, 0.32, 1.0) if checked else Color(0.08, 0.065, 0.052, 1.0)
	var border_col: Color = Color(0.96, 0.82, 0.52, 1.0) if checked else Color(0.76, 0.62, 0.40, 0.95)
	var mark_col: Color = Color(0.06, 0.045, 0.032, 1.0)

	for y: int in range(size):
		for x: int in range(size):
			var on_border: bool = (x < 2 or x >= size - 2 or y < 2 or y >= size - 2)
			var is_corner: bool = (x == 0 or x == size - 1) and (y == 0 or y == size - 1)
			if is_corner:
				img.set_pixel(x, y, Color(0.0, 0.0, 0.0, 0.0))
			elif on_border:
				img.set_pixel(x, y, border_col)
			else:
				img.set_pixel(x, y, bg_col)

	if checked:
		var mark_points: Array[Vector2i] = [
			Vector2i(4, 9), Vector2i(5, 10), Vector2i(6, 11), Vector2i(7, 12),
			Vector2i(8, 11), Vector2i(9, 10), Vector2i(10, 9), Vector2i(11, 8),
			Vector2i(12, 7), Vector2i(13, 6),
		]
		for pt: Vector2i in mark_points:
			img.set_pixel(pt.x, pt.y, mark_col)
			if pt.y + 1 < size - 2:
				img.set_pixel(pt.x, pt.y + 1, mark_col)
			if pt.x + 1 < size - 2 and pt.y > 6:
				img.set_pixel(pt.x + 1, pt.y, mark_col)

	return ImageTexture.create_from_image(img)


func _style_checkbox(cb: CheckBox) -> void:
	cb.alignment = HORIZONTAL_ALIGNMENT_LEFT
	cb.focus_mode = Control.FOCUS_NONE
	cb.add_theme_constant_override("h_separation", 10)
	cb.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	cb.add_theme_color_override("font_pressed_color", Color(0.96, 0.91, 0.82, 1.0))
	cb.add_theme_color_override("font_hover_color", Color(1.0, 0.92, 0.72, 1.0))
	cb.add_theme_color_override("font_hover_pressed_color", Color(1.0, 0.92, 0.72, 1.0))

	if _checkbox_icon_unchecked == null:
		_checkbox_icon_unchecked = _build_checkbox_icon(false)
	if _checkbox_icon_checked == null:
		_checkbox_icon_checked = _build_checkbox_icon(true)
	cb.add_theme_icon_override("unchecked", _checkbox_icon_unchecked)
	cb.add_theme_icon_override("checked", _checkbox_icon_checked)
	cb.add_theme_icon_override("unchecked_disabled", _checkbox_icon_unchecked)
	cb.add_theme_icon_override("checked_disabled", _checkbox_icon_checked)

	var cb_style: StyleBoxFlat = StyleBoxFlat.new()
	cb_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	cb_style.content_margin_left = 2
	cb_style.content_margin_right = 2
	cb_style.content_margin_top = 3
	cb_style.content_margin_bottom = 3
	cb.add_theme_stylebox_override("normal", cb_style)
	cb.add_theme_stylebox_override("pressed", cb_style)
	cb.add_theme_stylebox_override("hover", cb_style)
	cb.add_theme_stylebox_override("hover_pressed", cb_style)
	cb.add_theme_stylebox_override("focus", cb_style)


func _create_option_row(
	parent: VBoxContainer,
	label_key: String,
	node_name: String,
	options: Array[Dictionary],
	callback: Callable
) -> OptionButton:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	parent.add_child(row)

	var lbl: Label = Label.new()
	lbl.text = Localization.t(label_key)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	row.add_child(lbl)
	_row_labels.append({"label": lbl, "key": label_key})

	var selector: OptionButton = OptionButton.new()
	selector.name = node_name
	selector.custom_minimum_size = Vector2(220.0, 0.0)
	selector.focus_mode = Control.FOCUS_NONE
	for opt: Dictionary in options:
		selector.add_item(Localization.t(str(opt["label_key"])))
	selector.item_selected.connect(callback)
	row.add_child(selector)
	return selector


func _create_slider_row(
	parent: VBoxContainer,
	label_key: String,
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
	lbl.text = Localization.t(label_key)
	lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lbl.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	row.add_child(lbl)
	_row_labels.append({"label": lbl, "key": label_key})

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


func _on_backdrop_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var mb: InputEventMouseButton = event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed:
			close_settings()


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.030, 0.024, 0.018, 0.82)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.gui_input.connect(_on_backdrop_gui_input)
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.mouse_filter = Control.MOUSE_FILTER_IGNORE
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "SettingsMainPanel"
	main_panel.mouse_filter = Control.MOUSE_FILTER_STOP
	main_panel.custom_minimum_size = Vector2(700.0, 540.0)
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
	root_vbox.add_theme_constant_override("separation", 10)
	main_panel.add_child(root_vbox)

	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 8)
	root_vbox.add_child(top_bar)

	_title_label = Label.new()
	_title_label.text = Localization.t("settings.title")
	_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_label.add_theme_font_size_override("font_size", 18)
	_title_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.80, 1.0))
	top_bar.add_child(_title_label)

	_restore_button = Button.new()
	_restore_button.name = "RestoreDefaultsButton"
	_restore_button.text = Localization.t("settings.restore_defaults")
	_restore_button.focus_mode = Control.FOCUS_NONE
	_restore_button.pressed.connect(_on_restore_button_pressed)
	top_bar.add_child(_restore_button)

	_close_button = Button.new()
	_close_button.name = "CloseSettingsButton"
	_close_button.text = Localization.t("settings.close")
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_settings)
	top_bar.add_child(_close_button)

	_scroll_container = ScrollContainer.new()
	_scroll_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scroll_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_scroll_container.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_vbox.add_child(_scroll_container)

	var form: VBoxContainer = VBoxContainer.new()
	form.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	form.add_theme_constant_override("separation", 10)
	_scroll_container.add_child(form)

	_add_section_header(form, "settings.section_language", false)
	var lang_row: HBoxContainer = HBoxContainer.new()
	lang_row.add_theme_constant_override("separation", 10)
	form.add_child(lang_row)

	var lang_lbl: Label = Label.new()
	lang_lbl.text = Localization.t("settings.language")
	lang_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	lang_lbl.add_theme_color_override("font_color", Color(0.91, 0.86, 0.77, 1.0))
	lang_row.add_child(lang_lbl)
	_row_labels.append({"label": lang_lbl, "key": "settings.language"})

	_supported_locales = Localization.get_supported_locales()
	_language_selector = OptionButton.new()
	_language_selector.name = "LanguageSelector"
	_language_selector.custom_minimum_size = Vector2(220.0, 0.0)
	_language_selector.focus_mode = Control.FOCUS_NONE
	for loc: String in _supported_locales:
		_language_selector.add_item(Localization.get_locale_display_name(loc))
	_language_selector.item_selected.connect(_on_language_selected)
	lang_row.add_child(_language_selector)

	_add_section_header(form, "settings.section_atmosphere")
	_mood_selector = _create_option_row(
		form,
		"settings.mood",
		"MoodSelector",
		MOOD_OPTIONS,
		_on_mood_selected
	)
	_event_profile_selector = _create_option_row(
		form,
		"settings.event_profile",
		"EventProfileSelector",
		EVENT_PROFILE_OPTIONS,
		_on_event_profile_selected
	)
	_horror_intensity_selector = _create_option_row(
		form,
		"settings.horror_intensity",
		"HorrorIntensitySelector",
		HORROR_INTENSITY_OPTIONS,
		_on_horror_intensity_selected
	)

	_phobias_header_label = Label.new()
	_phobias_header_label.text = Localization.t("settings.phobias_header")
	_phobias_header_label.add_theme_font_size_override("font_size", 12)
	_phobias_header_label.add_theme_color_override("font_color", Color(0.84, 0.75, 0.58, 1.0))
	form.add_child(_phobias_header_label)

	var phobias_grid: GridContainer = GridContainer.new()
	phobias_grid.name = "PhobiasGrid"
	phobias_grid.columns = 2
	phobias_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	phobias_grid.add_theme_constant_override("h_separation", 12)
	phobias_grid.add_theme_constant_override("v_separation", 4)
	form.add_child(phobias_grid)

	_phobia_checkboxes.clear()
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		var cb: CheckBox = CheckBox.new()
		cb.name = "PhobiaCheckBox_%s" % phobia_id
		var label_text: String = Localization.t("settings.phobia_" + phobia_id)
		cb.text = label_text
		cb.tooltip_text = label_text
		cb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		cb.clip_text = false
		_style_checkbox(cb)
		cb.add_theme_font_size_override("font_size", 12)
		cb.toggled.connect(_on_phobia_toggled.bind(phobia_id))
		phobias_grid.add_child(cb)
		_phobia_checkboxes[phobia_id] = cb

	_architecture_mode_selector = _create_option_row(
		form,
		"settings.architecture_mode",
		"ArchitectureModeSelector",
		ARCHITECTURE_MODE_OPTIONS,
		_on_architecture_mode_selected
	)
	var grain_pair: Array = _create_slider_row(
		form,
		"settings.grain_vignette",
		"GrainIntensitySlider",
		0.0,
		100.0,
		1.0,
		_on_grain_changed
	)
	_grain_slider = grain_pair[0] as HSlider
	_grain_value_label = grain_pair[1] as Label

	_add_section_header(form, "settings.section_reader_graphics")
	_reader_theme_selector = _create_option_row(
		form,
		"settings.reader_theme",
		"ReaderThemeSelector",
		READER_THEME_OPTIONS,
		_on_reader_theme_selected
	)
	_render_scale_selector = _create_option_row(
		form,
		"settings.render_scale",
		"RenderScaleSelector",
		RENDER_SCALE_OPTIONS,
		_on_render_scale_selected
	)
	_desk_item_shadows_checkbox = CheckBox.new()
	_desk_item_shadows_checkbox.name = "DeskItemShadowsCheckBox"
	_desk_item_shadows_checkbox.text = Localization.t("settings.desk_item_shadows")
	_style_checkbox(_desk_item_shadows_checkbox)
	_desk_item_shadows_checkbox.toggled.connect(_on_desk_item_shadows_toggled)
	form.add_child(_desk_item_shadows_checkbox)

	_add_section_header(form, "settings.section_audio_camera")
	var vol_pair: Array = _create_slider_row(
		form,
		"settings.master_volume",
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
	_footsteps_checkbox.text = Localization.t("settings.footsteps")
	_style_checkbox(_footsteps_checkbox)
	_footsteps_checkbox.toggled.connect(_on_footsteps_toggled)
	form.add_child(_footsteps_checkbox)

	var sens_pair: Array = _create_slider_row(
		form,
		"settings.mouse_sensitivity",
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
	_invert_y_checkbox.text = Localization.t("settings.invert_y")
	_style_checkbox(_invert_y_checkbox)
	_invert_y_checkbox.toggled.connect(_on_invert_y_toggled)
	form.add_child(_invert_y_checkbox)

	var fov_pair: Array = _create_slider_row(
		form,
		"settings.fov",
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
	_headbob_checkbox.text = Localization.t("settings.headbob")
	_style_checkbox(_headbob_checkbox)
	_headbob_checkbox.toggled.connect(_on_headbob_toggled)
	form.add_child(_headbob_checkbox)

	_add_section_header(form, "update.section")
	_update_version_label = Label.new()
	_update_version_label.name = "CurrentVersionLabel"
	_update_version_label.text = Localization.t("update.current_version", {"version": UpdateChecker.get_current_version()})
	_update_version_label.add_theme_font_size_override("font_size", 12)
	form.add_child(_update_version_label)

	_update_check_button = Button.new()
	_update_check_button.name = "CheckUpdatesButton"
	_update_check_button.text = Localization.t("update.check")
	_update_check_button.focus_mode = Control.FOCUS_NONE
	_update_check_button.pressed.connect(_on_update_check_pressed)
	form.add_child(_update_check_button)

	_update_status_label = Label.new()
	_update_status_label.name = "UpdateStatusLabel"
	_update_status_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_update_status_label.add_theme_font_size_override("font_size", 12)
	form.add_child(_update_status_label)

	_update_open_release_button = Button.new()
	_update_open_release_button.name = "OpenReleaseButton"
	_update_open_release_button.text = Localization.t("update.open_release")
	_update_open_release_button.focus_mode = Control.FOCUS_NONE
	_update_open_release_button.visible = false
	_update_open_release_button.pressed.connect(_on_open_release_pressed)
	form.add_child(_update_open_release_button)

	_footer_note_label = Label.new()
	_footer_note_label.text = Localization.t("settings.footer_note")
	_footer_note_label.add_theme_font_size_override("font_size", 11)
	_footer_note_label.add_theme_color_override("font_color", Color(0.72, 0.65, 0.55, 1.0))
	root_vbox.add_child(_footer_note_label)

	_update_request = HTTPRequest.new()
	_update_request.name = "UpdateHTTPRequest"
	_update_request.timeout = 8.0
	_update_request.max_redirects = 3
	_update_request.request_completed.connect(_on_update_request_completed)
	add_child(_update_request)


func _on_update_check_pressed() -> void:
	if _update_check_in_progress:
		return
	if _update_request == null or not is_inside_tree():
		_set_update_status("update.error")
		return

	_update_check_in_progress = true
	_update_check_button.disabled = true
	_update_open_release_button.visible = false
	_latest_release_url = ""
	_set_update_status("update.checking")
	var headers: PackedStringArray = PackedStringArray([
		"User-Agent: Biblioteca-UpdateChecker/1.0",
		"Accept: application/vnd.github+json",
		"X-GitHub-Api-Version: 2022-11-28",
	])
	var request_error: Error = _update_request.request(
		UpdateChecker.GITHUB_API_URL,
		headers,
		HTTPClient.METHOD_GET
	)
	if request_error != OK:
		_finish_update_check("update.error")


func _on_update_request_completed(
	result: int,
	response_code: int,
	_response_headers: PackedStringArray,
	body: PackedByteArray
) -> void:
	if result != HTTPRequest.RESULT_SUCCESS:
		_finish_update_check("update.error")
		return
	if response_code == 403 or response_code == 429:
		_finish_update_check("update.rate_limited")
		return
	if response_code != 200:
		_finish_update_check("update.error")
		return

	var release: Dictionary = UpdateChecker.parse_github_release_payload(body.get_string_from_utf8())
	if not bool(release.get("valid", false)):
		_finish_update_check("update.error")
		return

	var latest_tag: String = str(release["tag_name"])
	if UpdateChecker.is_update_available(UpdateChecker.get_current_version(), latest_tag):
		_latest_release_url = str(release["html_url"])
		_update_open_release_button.visible = true
		_finish_update_check("update.available", {"tag": latest_tag})
	else:
		_finish_update_check("update.latest")


func _finish_update_check(status_key: String, params: Dictionary = {}) -> void:
	_update_check_in_progress = false
	if _update_check_button != null:
		_update_check_button.disabled = false
	_set_update_status(status_key, params)


func _set_update_status(status_key: String, params: Dictionary = {}) -> void:
	_update_status_key = status_key
	_update_status_params = params.duplicate()
	if _update_status_label != null:
		_update_status_label.text = Localization.t(status_key, params)


func _on_open_release_pressed() -> void:
	if _latest_release_url.begins_with(UpdateChecker.RELEASES_URL_PREFIX):
		OS.shell_open(_latest_release_url)
