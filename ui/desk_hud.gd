class_name DeskHud
extends CanvasLayer

signal raise_all_requested
signal filter_tag_requested(raw_tag: String)
signal collapse_requested
signal open_reader_requested
signal import_requested
signal walk_mode_toggle_requested
signal return_to_desk_requested
signal events_toggle_requested
signal audio_mute_toggle_requested
signal desk_page_turn_requested(delta: int)
signal desk_open_reader_2d_requested
signal desk_close_book_requested
signal search_palette_requested
signal library_manager_requested
signal settings_requested
signal help_requested
signal desk_favorite_toggle_requested
signal shelf_toggle_requested
signal desk_lectern_toggle_requested
signal desk_page_mode_toggle_requested

const COLOR_PANEL_BG: Color = Color(0.055, 0.044, 0.036, 0.84)
const COLOR_HINT_BG: Color = Color(0.055, 0.044, 0.036, 0.74)
const COLOR_SURFACE_HOVER: Color = Color(0.135, 0.105, 0.078, 0.90)
const COLOR_BRASS_BORDER: Color = Color(0.71, 0.56, 0.34, 0.65)
const COLOR_DIVIDER: Color = Color(0.58, 0.45, 0.28, 0.28)
const COLOR_TITLE: Color = Color(0.95, 0.90, 0.81, 1.0)
const COLOR_SECONDARY: Color = Color(0.74, 0.67, 0.57, 0.88)
const COLOR_ACCENT: Color = Color(0.90, 0.72, 0.40, 1.0)
const COLOR_ERROR: Color = Color(0.92, 0.44, 0.38, 1.0)
const COLOR_KEY_GUIDE: Color = Color(0.74, 0.67, 0.57, 0.48)
const COLOR_CROSSHAIR_DOT: Color = Color(0.95, 0.90, 0.81, 0.58)
const COLOR_CROSSHAIR_RING: Color = Color(0.90, 0.72, 0.40, 0.65)
const COLOR_WHISPER: Color = Color(0.90, 0.84, 0.74, 0.78)
const COLOR_RETICLE_GLITCH: Color = Color(0.92, 0.34, 0.24, 0.88)
const COLOR_RETICLE_ACOUSTIC: Color = Color(0.54, 0.78, 0.94, 0.88)
const TOAST_HOLD_SEC: float = 3.2
const TOAST_FADE_SEC: float = 0.45
const RETICLE_HOVER_RING_SCALE: float = 1.18
const RETICLE_CLICK_PULSE_SCALE: float = 1.32
const RETICLE_HOVER_SMOOTH_SPEED: float = 18.0
const RETICLE_PULSE_DECAY_SPEED: float = 16.0

var _ui_built: bool = false
var _gameplay_root: Control = null
var _gameplay_hud_visible: bool = true

var _crosshair_container: Control = null
var _crosshair_dot: Panel = null
var _crosshair_ring: Panel = null
var _crosshair_dot_style: StyleBoxFlat = null
var _crosshair_ring_style: StyleBoxFlat = null
var _subliminal_whisper_label: Label = null

var _whisper_active: bool = false
var _whisper_text: String = ""
var _whisper_elapsed: float = 0.0
var _whisper_duration: float = 1.4
var _reticle_glitch_active: bool = false
var _reticle_glitch_elapsed: float = 0.0
var _reticle_glitch_duration: float = 0.55
var _reticle_acoustic_active: bool = false
var _reticle_acoustic_elapsed: float = 0.0
var _reticle_acoustic_duration: float = 0.45
var _page_flicker_active: bool = false
var _page_flicker_elapsed: float = 0.0
var _page_flicker_duration: float = 0.65
var _page_flicker_original_text: String = ""
var _reticle_hover_active: bool = false
var _reticle_hover_blend: float = 0.0
var _reticle_click_pulse: float = 0.0

var _interaction_hint_banner: PanelContainer = null
var _interaction_hint_label: Label = null

var _toast_banner: PanelContainer = null
var _toast_label: Label = null
var _toast_tween: Tween = null

var _error_banner: PanelContainer = null
var _error_label: Label = null
var _error_dismiss_button: Button = null

var _carry_banner: PanelContainer = null
var _carry_label: Label = null

var _desk_book_banner: PanelContainer = null
var _desk_book_label: Label = null
var _desk_position_label: Label = null
var _desk_favorite_button: Button = null
var _desk_prev_button: Button = null
var _desk_next_button: Button = null
var _desk_lectern_button: Button = null
var _desk_page_mode_button: Button = null
var _desk_reader_2d_button: Button = null
var _desk_close_book_button: Button = null

var _shelf_action_banner: PanelContainer = null
var _shelf_action_button: Button = null

var _zoom_indicator_banner: PanelContainer = null
var _zoom_indicator_label: Label = null

var _key_guide_label: Label = null

var _tag_values: Array[String] = []
var _controls_enabled: bool = true
var _mouse_captured: bool = false
var _menger_mode: bool = false
var _events_enabled: bool = true
var _audio_muted: bool = false
var _shelves_raised: bool = false
var _shelves_toggle_visible: bool = true
var _last_origin_label: String = ""
var _last_shelf_count: int = 0
var _last_item_count: int = 0
var _has_carried_book: bool = false
var _last_carried_book_title: String = ""
var _has_desk_book: bool = false
var _last_desk_book_title: String = ""
var _last_desk_position_text: String = ""
var _interaction_hint_text: String = ""
var _desk_book_favorite: bool = false
var _desk_lectern_active: bool = false
var _desk_page_mode_supported: bool = false
var _desk_page_mode_is_image: bool = false
var _zoom_magnification: float = 1.0

var _style_pill_btn_normal: StyleBoxFlat = null
var _style_pill_btn_hover: StyleBoxFlat = null
var _style_pill_btn_active: StyleBoxFlat = null
var _style_pill_btn_disabled: StyleBoxFlat = null
var _style_nav_btn_normal: StyleBoxFlat = null
var _style_nav_btn_hover: StyleBoxFlat = null
var _style_nav_btn_disabled: StyleBoxFlat = null
var _style_shelf_btn_normal: StyleBoxFlat = null
var _style_shelf_btn_hover: StyleBoxFlat = null


func _ready() -> void:
	_ensure_ui_built()
	set_process(false)


func _process(delta: float) -> void:
	step_psychological_glitches(delta)
	_step_reticle_feedback(delta)


func _is_reticle_animating() -> bool:
	var target_hover: float = 1.0 if (_mouse_captured and _reticle_hover_active) else 0.0
	return absf(_reticle_hover_blend - target_hover) > 0.002 or _reticle_click_pulse > 0.002


func _sync_psych_process_state() -> void:
	set_process(
		_whisper_active
		or _reticle_glitch_active
		or _reticle_acoustic_active
		or _page_flicker_active
		or _is_reticle_animating()
	)


func _ensure_ui_built() -> void:
	if _ui_built:
		return
	_ui_built = true
	_build_styles()
	_build_ui()


func _can_run_tween() -> bool:
	return is_inside_tree() and DisplayServer.get_name() != "headless"


func _build_serif_font() -> SystemFont:
	var font: SystemFont = SystemFont.new()
	font.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Cambria", "Times New Roman", "Serif"])
	return font


func _build_styles() -> void:
	_style_pill_btn_normal = StyleBoxFlat.new()
	_style_pill_btn_normal.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_pill_btn_normal.border_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_pill_btn_normal.set_border_width_all(1)
	_style_pill_btn_normal.set_corner_radius_all(4)
	_style_pill_btn_normal.content_margin_left = 8
	_style_pill_btn_normal.content_margin_right = 8
	_style_pill_btn_normal.content_margin_top = 4
	_style_pill_btn_normal.content_margin_bottom = 4

	_style_pill_btn_hover = StyleBoxFlat.new()
	_style_pill_btn_hover.bg_color = COLOR_SURFACE_HOVER
	_style_pill_btn_hover.border_color = COLOR_BRASS_BORDER
	_style_pill_btn_hover.set_border_width_all(1)
	_style_pill_btn_hover.set_corner_radius_all(4)
	_style_pill_btn_hover.content_margin_left = 8
	_style_pill_btn_hover.content_margin_right = 8
	_style_pill_btn_hover.content_margin_top = 4
	_style_pill_btn_hover.content_margin_bottom = 4

	_style_pill_btn_active = StyleBoxFlat.new()
	_style_pill_btn_active.bg_color = Color(0.22, 0.16, 0.08, 0.92)
	_style_pill_btn_active.border_color = COLOR_ACCENT
	_style_pill_btn_active.set_border_width_all(1)
	_style_pill_btn_active.set_corner_radius_all(4)
	_style_pill_btn_active.content_margin_left = 8
	_style_pill_btn_active.content_margin_right = 8
	_style_pill_btn_active.content_margin_top = 4
	_style_pill_btn_active.content_margin_bottom = 4

	_style_pill_btn_disabled = StyleBoxFlat.new()
	_style_pill_btn_disabled.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_pill_btn_disabled.border_color = Color(0.0, 0.0, 0.0, 0.0)
	_style_pill_btn_disabled.set_border_width_all(1)
	_style_pill_btn_disabled.set_corner_radius_all(4)
	_style_pill_btn_disabled.content_margin_left = 8
	_style_pill_btn_disabled.content_margin_right = 8
	_style_pill_btn_disabled.content_margin_top = 4
	_style_pill_btn_disabled.content_margin_bottom = 4

	_style_nav_btn_normal = StyleBoxFlat.new()
	_style_nav_btn_normal.bg_color = Color(0.115, 0.092, 0.070, 0.88)
	_style_nav_btn_normal.border_color = Color(0.71, 0.56, 0.34, 0.52)
	_style_nav_btn_normal.set_border_width_all(1)
	_style_nav_btn_normal.set_corner_radius_all(4)
	_style_nav_btn_normal.content_margin_left = 9
	_style_nav_btn_normal.content_margin_right = 9
	_style_nav_btn_normal.content_margin_top = 3
	_style_nav_btn_normal.content_margin_bottom = 3

	_style_nav_btn_hover = StyleBoxFlat.new()
	_style_nav_btn_hover.bg_color = COLOR_SURFACE_HOVER
	_style_nav_btn_hover.border_color = COLOR_ACCENT
	_style_nav_btn_hover.set_border_width_all(1)
	_style_nav_btn_hover.set_corner_radius_all(4)
	_style_nav_btn_hover.content_margin_left = 9
	_style_nav_btn_hover.content_margin_right = 9
	_style_nav_btn_hover.content_margin_top = 3
	_style_nav_btn_hover.content_margin_bottom = 3

	_style_nav_btn_disabled = StyleBoxFlat.new()
	_style_nav_btn_disabled.bg_color = Color(0.08, 0.064, 0.050, 0.48)
	_style_nav_btn_disabled.border_color = Color(0.58, 0.45, 0.28, 0.22)
	_style_nav_btn_disabled.set_border_width_all(1)
	_style_nav_btn_disabled.set_corner_radius_all(4)
	_style_nav_btn_disabled.content_margin_left = 9
	_style_nav_btn_disabled.content_margin_right = 9
	_style_nav_btn_disabled.content_margin_top = 3
	_style_nav_btn_disabled.content_margin_bottom = 3

	_style_shelf_btn_normal = StyleBoxFlat.new()
	_style_shelf_btn_normal.bg_color = COLOR_PANEL_BG
	_style_shelf_btn_normal.border_color = COLOR_BRASS_BORDER
	_style_shelf_btn_normal.set_border_width_all(1)
	_style_shelf_btn_normal.set_corner_radius_all(8)
	_style_shelf_btn_normal.content_margin_left = 12
	_style_shelf_btn_normal.content_margin_right = 12
	_style_shelf_btn_normal.content_margin_top = 6
	_style_shelf_btn_normal.content_margin_bottom = 6

	_style_shelf_btn_hover = StyleBoxFlat.new()
	_style_shelf_btn_hover.bg_color = COLOR_SURFACE_HOVER
	_style_shelf_btn_hover.border_color = COLOR_ACCENT
	_style_shelf_btn_hover.set_border_width_all(1)
	_style_shelf_btn_hover.set_corner_radius_all(8)
	_style_shelf_btn_hover.content_margin_left = 12
	_style_shelf_btn_hover.content_margin_right = 12
	_style_shelf_btn_hover.content_margin_top = 6
	_style_shelf_btn_hover.content_margin_bottom = 6


func set_gameplay_hud_visible(visible_flag: bool) -> void:
	_ensure_ui_built()
	_gameplay_hud_visible = visible_flag
	if _gameplay_root != null:
		_gameplay_root.visible = visible_flag
	if not visible_flag:
		_reticle_hover_blend = 0.0
		_reticle_click_pulse = 0.0
		_apply_reticle_tactile_scale()
		clear_psychological_glitches()


func set_hud_dimmed(dimmed: bool) -> void:
	set_gameplay_hud_visible(not dimmed)


func is_gameplay_hud_visible() -> bool:
	return _gameplay_hud_visible


func is_desk_bar_visible() -> bool:
	return _gameplay_hud_visible and _desk_book_banner != null and _desk_book_banner.visible


func is_carried_badge_visible() -> bool:
	return _gameplay_hud_visible and _carry_banner != null and _carry_banner.visible


func is_hint_visible() -> bool:
	return _gameplay_hud_visible and _interaction_hint_banner != null and _interaction_hint_banner.visible


func is_shelf_action_badge_visible() -> bool:
	return _gameplay_hud_visible and _shelf_action_banner != null and _shelf_action_banner.visible


func refresh_localization() -> void:
	_ensure_ui_built()
	set_shelves_raised(_shelves_raised)
	set_carried_book(_last_carried_book_title)
	if _has_desk_book:
		var clean_title: String = _last_desk_book_title.strip_edges()
		if clean_title.is_empty():
			clean_title = Localization.t("hud.open_book_fallback")
		if _desk_book_label != null:
			_desk_book_label.text = clean_title
			_desk_book_label.tooltip_text = clean_title
		if _desk_position_label != null:
			var clean_pos: String = _last_desk_position_text.strip_edges()
			if _page_flicker_active:
				_page_flicker_original_text = Localization.t("hud.page_position", {"pos": clean_pos}) if not clean_pos.is_empty() else ""
			elif not clean_pos.is_empty():
				_desk_position_label.text = Localization.t("hud.page_position", {"pos": clean_pos})
			else:
				_desk_position_label.text = ""
	if _desk_prev_button != null:
		_desk_prev_button.tooltip_text = Localization.t("hud.prev_page_tooltip")
	if _desk_next_button != null:
		_desk_next_button.tooltip_text = Localization.t("hud.next_page_tooltip")
	if _desk_lectern_button != null:
		_desk_lectern_button.text = Localization.t("hud.lectern_button")
	set_desk_lectern_active(_desk_lectern_active)
	set_desk_page_mode(_desk_page_mode_is_image, _desk_page_mode_supported)
	if _desk_reader_2d_button != null:
		_desk_reader_2d_button.text = Localization.t("hud.reader_2d_button")
	if _desk_close_book_button != null:
		_desk_close_book_button.text = Localization.t("hud.close_button")
	set_desk_book_favorite(_desk_book_favorite)
	_refresh_key_guide()


func set_shelves_raised(raised: bool) -> void:
	_ensure_ui_built()
	_shelves_raised = raised
	if _shelf_action_button != null:
		_shelf_action_button.text = Localization.t("hud.shelves_collapse" if raised else "hud.shelves_raise")
		_shelf_action_button.tooltip_text = Localization.t("hud.shelves_collapse_tooltip" if raised else "hud.shelves_raise_tooltip")


func set_shelves_toggle_visible(show_button: bool) -> void:
	_ensure_ui_built()
	_shelves_toggle_visible = show_button
	_refresh_shelf_action_visibility()


func is_shelves_toggle_visible() -> bool:
	_ensure_ui_built()
	return _shelves_toggle_visible and _shelf_action_banner != null and _shelf_action_banner.visible


func are_shelves_raised() -> bool:
	return _shelves_raised


func get_shelf_action_text() -> String:
	if _shelf_action_button != null:
		return _shelf_action_button.text
	return Localization.t("hud.shelves_collapse" if _shelves_raised else "hud.shelves_raise")


func set_available_tags(tags: Array[String]) -> void:
	_tag_values = tags.duplicate()


func set_status(
	origin_label: String,
	shelf_count: int,
	item_count: int,
	detail: String = "",
	persistent: bool = false
) -> void:
	_ensure_ui_built()
	_last_origin_label = origin_label
	_last_shelf_count = shelf_count
	_last_item_count = item_count

	var clean_detail: String = detail.strip_edges()
	if clean_detail.is_empty():
		return
	_show_toast(clean_detail, persistent)


func clear_status() -> void:
	_ensure_ui_built()
	_kill_toast_tween()
	if _toast_banner != null:
		_toast_banner.visible = false
		_toast_banner.modulate.a = 1.0
	if _toast_label != null:
		_toast_label.text = ""


func set_walk_mode_captured(captured: bool) -> void:
	_ensure_ui_built()
	_mouse_captured = captured
	if _crosshair_container != null:
		_crosshair_container.visible = captured
	if not captured:
		_reticle_hover_blend = 0.0
		_reticle_click_pulse = 0.0
		_apply_reticle_tactile_scale()
	_sync_psych_process_state()
	_refresh_key_guide()
	_refresh_hint_layout()


func set_events_enabled(enabled: bool) -> void:
	_events_enabled = enabled


func set_audio_muted(muted: bool) -> void:
	_audio_muted = muted


func set_carried_book(book_title: String) -> void:
	_ensure_ui_built()
	var clean: String = book_title.strip_edges()
	_last_carried_book_title = clean
	_has_carried_book = not clean.is_empty()
	if _carry_banner == null or _carry_label == null:
		return
	if _has_carried_book:
		_carry_label.text = Localization.t("hud.carrying", {"title": clean})
		_carry_banner.visible = true
	else:
		_carry_label.text = ""
		_carry_banner.visible = false


func set_desk_book_mode(
	active: bool,
	title: String = "",
	position_text: String = "",
	can_prev: bool = false,
	can_next: bool = false,
	turning: bool = false
) -> void:
	_ensure_ui_built()
	_has_desk_book = active
	if _desk_book_banner == null:
		return
	_desk_book_banner.visible = active
	_refresh_hint_layout()
	_refresh_shelf_action_visibility()
	if not active:
		_last_desk_book_title = ""
		_last_desk_position_text = ""
		return

	_last_desk_book_title = title.strip_edges()
	_last_desk_position_text = position_text.strip_edges()

	var clean_title: String = _last_desk_book_title
	if clean_title.is_empty():
		clean_title = Localization.t("hud.open_book_fallback")
	_desk_book_label.text = clean_title
	_desk_book_label.tooltip_text = clean_title

	_restore_page_label_visuals()
	var clean_pos: String = _last_desk_position_text
	if not clean_pos.is_empty():
		_desk_position_label.text = Localization.t("hud.page_position", {"pos": clean_pos})
		_desk_position_label.visible = true
	else:
		_desk_position_label.text = ""
		_desk_position_label.visible = false

	_desk_prev_button.disabled = turning or not can_prev
	_desk_next_button.disabled = turning or not can_next
	if _desk_lectern_button != null:
		_desk_lectern_button.disabled = not _controls_enabled
	if _desk_page_mode_button != null:
		_desk_page_mode_button.disabled = not _controls_enabled
	_desk_reader_2d_button.disabled = not _controls_enabled
	_desk_close_book_button.disabled = false
	if _desk_favorite_button != null:
		_desk_favorite_button.disabled = not _controls_enabled


func set_desk_lectern_active(active: bool) -> void:
	_ensure_ui_built()
	_desk_lectern_active = active
	if _desk_lectern_button == null:
		return
	if active:
		_desk_lectern_button.tooltip_text = Localization.t("hud.lectern_retract_tooltip")
		_desk_lectern_button.add_theme_color_override("font_color", COLOR_ACCENT)
		_desk_lectern_button.add_theme_stylebox_override("normal", _style_pill_btn_active)
	else:
		_desk_lectern_button.tooltip_text = Localization.t("hud.lectern_pull_tooltip")
		_desk_lectern_button.add_theme_color_override("font_color", COLOR_TITLE)
		_desk_lectern_button.add_theme_stylebox_override("normal", _style_pill_btn_normal)


func is_desk_lectern_active() -> bool:
	return _desk_lectern_active


func set_desk_page_mode(is_image: bool, supported: bool = true) -> void:
	_ensure_ui_built()
	_desk_page_mode_is_image = is_image
	_desk_page_mode_supported = supported
	if _desk_page_mode_button == null:
		return
	_desk_page_mode_button.visible = supported
	if is_image:
		_desk_page_mode_button.text = Localization.t("hud.desk_mode_image_button")
		_desk_page_mode_button.tooltip_text = Localization.t("hud.desk_mode_to_text_tooltip")
		_desk_page_mode_button.add_theme_color_override("font_color", COLOR_ACCENT)
		_desk_page_mode_button.add_theme_stylebox_override("normal", _style_pill_btn_active)
	else:
		_desk_page_mode_button.text = Localization.t("hud.desk_mode_text_button")
		_desk_page_mode_button.tooltip_text = Localization.t("hud.desk_mode_to_image_tooltip")
		_desk_page_mode_button.add_theme_color_override("font_color", COLOR_TITLE)
		_desk_page_mode_button.add_theme_stylebox_override("normal", _style_pill_btn_normal)


func is_desk_page_mode_image() -> bool:
	return _desk_page_mode_is_image


func is_desk_page_mode_button_visible() -> bool:
	return (
		_gameplay_hud_visible
		and _desk_book_banner != null
		and _desk_book_banner.visible
		and _desk_page_mode_button != null
		and _desk_page_mode_button.visible
	)


func get_desk_page_mode_button_text() -> String:
	if _desk_page_mode_button != null:
		return _desk_page_mode_button.text
	return ""


func set_zoom_magnification(mag: float) -> void:
	_ensure_ui_built()
	var safe_mag: float = 1.0
	if not (is_nan(mag) or is_inf(mag)):
		safe_mag = maxf(mag, 1.0)
	_zoom_magnification = safe_mag
	if _zoom_indicator_banner == null or _zoom_indicator_label == null:
		return
	var should_show: bool = safe_mag > 1.05
	_zoom_indicator_banner.visible = should_show
	_zoom_indicator_label.text = ("%.1f×" % safe_mag) if should_show else ""


func is_zoom_indicator_visible() -> bool:
	return _gameplay_hud_visible and _zoom_indicator_banner != null and _zoom_indicator_banner.visible


func get_zoom_indicator_text() -> String:
	if _zoom_indicator_label != null:
		return _zoom_indicator_label.text
	return ""


func set_desk_book_favorite(is_favorite: bool) -> void:
	_ensure_ui_built()
	_desk_book_favorite = is_favorite
	if _desk_favorite_button == null:
		return
	if is_favorite:
		_desk_favorite_button.text = "★"
		_desk_favorite_button.tooltip_text = Localization.t("hud.favorite_remove_tooltip")
		_desk_favorite_button.add_theme_color_override("font_color", COLOR_ACCENT)
	else:
		_desk_favorite_button.text = "☆"
		_desk_favorite_button.tooltip_text = Localization.t("hud.favorite_add_tooltip")
		_desk_favorite_button.add_theme_color_override("font_color", COLOR_TITLE)


func set_interaction_hint(text: String) -> void:
	_ensure_ui_built()
	_interaction_hint_text = text.strip_edges()
	var has_hint: bool = not _interaction_hint_text.is_empty()
	_reticle_hover_active = has_hint
	if _interaction_hint_banner != null and _interaction_hint_label != null:
		_interaction_hint_label.text = _interaction_hint_text
		_interaction_hint_banner.visible = has_hint
	if _crosshair_ring != null:
		_crosshair_ring.visible = has_hint
	_sync_psych_process_state()
	_refresh_hint_layout()


func get_interaction_hint() -> String:
	return _interaction_hint_text


func show_error(message: String) -> void:
	_ensure_ui_built()
	if _error_banner == null or _error_label == null:
		return
	_error_label.text = message
	_error_banner.visible = true


func clear_error() -> void:
	_ensure_ui_built()
	if _error_banner == null or _error_label == null:
		return
	_error_label.text = ""
	_error_banner.visible = false


func set_controls_enabled(enabled: bool) -> void:
	_ensure_ui_built()
	_controls_enabled = enabled
	if _desk_favorite_button != null:
		_desk_favorite_button.disabled = not enabled
	if _desk_lectern_button != null:
		_desk_lectern_button.disabled = not enabled
	if _desk_page_mode_button != null:
		_desk_page_mode_button.disabled = not enabled
	if _desk_reader_2d_button != null:
		_desk_reader_2d_button.disabled = not enabled
	if _shelf_action_button != null:
		_shelf_action_button.disabled = not enabled


func _show_toast(text: String, persistent: bool = false) -> void:
	if _toast_banner == null or _toast_label == null:
		return
	_kill_toast_tween()
	_toast_label.text = text
	_toast_banner.modulate = Color(1.0, 1.0, 1.0, 1.0)
	_toast_banner.visible = true
	if not persistent and _can_run_tween():
		var tween: Tween = create_tween()
		_toast_tween = tween
		tween.tween_interval(TOAST_HOLD_SEC)
		tween.tween_property(_toast_banner, "modulate:a", 0.0, TOAST_FADE_SEC)
		tween.tween_callback(_on_toast_fade_finished)


func _on_toast_fade_finished() -> void:
	if _toast_banner != null:
		_toast_banner.visible = false
		_toast_banner.modulate.a = 1.0


func _kill_toast_tween() -> void:
	if _toast_tween != null and _toast_tween.is_valid():
		_toast_tween.kill()
	_toast_tween = null


func set_menger_mode(active: bool) -> void:
	_ensure_ui_built()
	if _menger_mode == active:
		return
	_menger_mode = active
	_refresh_key_guide()


func get_error_dismiss_button() -> Button:
	_ensure_ui_built()
	return _error_dismiss_button


func _refresh_key_guide() -> void:
	if _key_guide_label == null:
		return
	var tab_label: String = Localization.t("hud.key_guide_cursor" if _mouse_captured else "hud.key_guide_walk")
	var full_guide: String = Localization.t("hud.key_guide", {"tab_mode": tab_label})
	if _menger_mode:
		var filtered_parts: PackedStringArray = PackedStringArray()
		for part: String in full_guide.split(" · ", false):
			if not part.contains("Ctrl+K"):
				filtered_parts.append(part)
		full_guide = " · ".join(filtered_parts)
	_key_guide_label.text = full_guide


func _refresh_hint_layout() -> void:
	if _interaction_hint_banner == null:
		return
	_interaction_hint_banner.anchor_left = 0.5
	_interaction_hint_banner.anchor_right = 0.5
	_interaction_hint_banner.anchor_top = 1.0
	_interaction_hint_banner.anchor_bottom = 1.0
	_interaction_hint_banner.offset_left = -220.0
	_interaction_hint_banner.offset_right = 220.0
	var bottom_y: float = -78.0 if _has_desk_book else -24.0
	_interaction_hint_banner.offset_top = bottom_y - 26.0
	_interaction_hint_banner.offset_bottom = bottom_y
	_interaction_hint_banner.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_interaction_hint_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN


func _refresh_shelf_action_visibility() -> void:
	if _shelf_action_banner == null:
		return
	_shelf_action_banner.visible = _shelves_toggle_visible and not _has_desk_book


func _style_nav_pill_button(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 18)
	btn.add_theme_color_override("font_color", Color(0.98, 0.94, 0.86, 1.0))
	btn.add_theme_color_override("font_hover_color", COLOR_ACCENT)
	btn.add_theme_color_override("font_pressed_color", COLOR_ACCENT)
	btn.add_theme_color_override("font_disabled_color", Color(0.76, 0.69, 0.59, 0.48))
	btn.add_theme_stylebox_override("normal", _style_nav_btn_normal)
	btn.add_theme_stylebox_override("hover", _style_nav_btn_hover)
	btn.add_theme_stylebox_override("focus", _style_nav_btn_hover)
	btn.add_theme_stylebox_override("pressed", _style_nav_btn_hover)
	btn.add_theme_stylebox_override("disabled", _style_nav_btn_disabled)


func _style_pill_button(btn: Button) -> void:
	btn.focus_mode = Control.FOCUS_NONE
	btn.add_theme_font_size_override("font_size", 12)
	btn.add_theme_color_override("font_color", COLOR_TITLE)
	btn.add_theme_color_override("font_hover_color", COLOR_ACCENT)
	btn.add_theme_color_override("font_pressed_color", COLOR_ACCENT)
	btn.add_theme_color_override("font_disabled_color", Color(0.74, 0.67, 0.57, 0.35))
	btn.add_theme_stylebox_override("normal", _style_pill_btn_normal)
	btn.add_theme_stylebox_override("hover", _style_pill_btn_hover)
	btn.add_theme_stylebox_override("focus", _style_pill_btn_hover)
	btn.add_theme_stylebox_override("pressed", _style_pill_btn_hover)
	btn.add_theme_stylebox_override("disabled", _style_pill_btn_disabled)


func _build_ui() -> void:
	_gameplay_root = Control.new()
	_gameplay_root.name = "GameplayHudRoot"
	_gameplay_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_gameplay_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_gameplay_root.visible = _gameplay_hud_visible
	add_child(_gameplay_root)

	# 1. Retículo mínimo no centro (visível apenas em modo Walk/capturado)
	_crosshair_container = Control.new()
	_crosshair_container.name = "WalkCrosshair"
	_crosshair_container.visible = false
	_crosshair_container.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_container.anchor_left = 0.5
	_crosshair_container.anchor_right = 0.5
	_crosshair_container.anchor_top = 0.5
	_crosshair_container.anchor_bottom = 0.5
	_crosshair_container.offset_left = -8.0
	_crosshair_container.offset_right = 8.0
	_crosshair_container.offset_top = -8.0
	_crosshair_container.offset_bottom = 8.0
	_crosshair_container.pivot_offset = Vector2(8.0, 8.0)
	_gameplay_root.add_child(_crosshair_container)

	_crosshair_ring = Panel.new()
	_crosshair_ring.name = "CrosshairRing"
	_crosshair_ring.visible = false
	_crosshair_ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_ring.anchor_left = 0.5
	_crosshair_ring.anchor_right = 0.5
	_crosshair_ring.anchor_top = 0.5
	_crosshair_ring.anchor_bottom = 0.5
	_crosshair_ring.offset_left = -7.0
	_crosshair_ring.offset_right = 7.0
	_crosshair_ring.offset_top = -7.0
	_crosshair_ring.offset_bottom = 7.0
	_crosshair_ring.pivot_offset = Vector2(7.0, 7.0)
	var ring_style: StyleBoxFlat = StyleBoxFlat.new()
	ring_style.bg_color = Color(0.0, 0.0, 0.0, 0.0)
	ring_style.border_color = COLOR_CROSSHAIR_RING
	ring_style.set_border_width_all(1)
	ring_style.set_corner_radius_all(7)
	_crosshair_ring_style = ring_style
	_crosshair_ring.add_theme_stylebox_override("panel", ring_style)
	_crosshair_container.add_child(_crosshair_ring)

	_crosshair_dot = Panel.new()
	_crosshair_dot.name = "CrosshairDot"
	_crosshair_dot.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair_dot.anchor_left = 0.5
	_crosshair_dot.anchor_right = 0.5
	_crosshair_dot.anchor_top = 0.5
	_crosshair_dot.anchor_bottom = 0.5
	_crosshair_dot.offset_left = -2.0
	_crosshair_dot.offset_right = 2.0
	_crosshair_dot.offset_top = -2.0
	_crosshair_dot.offset_bottom = 2.0
	_crosshair_dot.pivot_offset = Vector2(2.0, 2.0)
	var dot_style: StyleBoxFlat = StyleBoxFlat.new()
	dot_style.bg_color = COLOR_CROSSHAIR_DOT
	dot_style.set_corner_radius_all(2)
	_crosshair_dot_style = dot_style
	_crosshair_dot.add_theme_stylebox_override("panel", dot_style)
	_crosshair_container.add_child(_crosshair_dot)

	_subliminal_whisper_label = Label.new()
	_subliminal_whisper_label.name = "SubliminalWhisperLabel"
	_subliminal_whisper_label.visible = false
	_subliminal_whisper_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_subliminal_whisper_label.anchor_left = 0.5
	_subliminal_whisper_label.anchor_right = 0.5
	_subliminal_whisper_label.anchor_top = 0.0
	_subliminal_whisper_label.anchor_bottom = 0.0
	_subliminal_whisper_label.offset_left = -260.0
	_subliminal_whisper_label.offset_right = 260.0
	_subliminal_whisper_label.offset_top = 104.0
	_subliminal_whisper_label.offset_bottom = 132.0
	_subliminal_whisper_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var whisper_font: SystemFont = _build_serif_font()
	whisper_font.font_italic = true
	_subliminal_whisper_label.add_theme_font_override("font", whisper_font)
	_subliminal_whisper_label.add_theme_font_size_override("font_size", 13)
	_subliminal_whisper_label.add_theme_color_override("font_color", COLOR_WHISPER)
	_subliminal_whisper_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	_subliminal_whisper_label.add_theme_constant_override("shadow_offset_y", 1)
	_gameplay_root.add_child(_subliminal_whisper_label)

	# 2. Dica contextual flutuante
	_interaction_hint_banner = PanelContainer.new()
	_interaction_hint_banner.name = "InteractionHintBanner"
	_interaction_hint_banner.visible = false
	_interaction_hint_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interaction_hint_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var hint_style: StyleBoxFlat = StyleBoxFlat.new()
	hint_style.bg_color = COLOR_HINT_BG
	hint_style.border_color = COLOR_DIVIDER
	hint_style.set_border_width_all(1)
	hint_style.set_corner_radius_all(12)
	hint_style.content_margin_left = 12
	hint_style.content_margin_right = 12
	hint_style.content_margin_top = 3
	hint_style.content_margin_bottom = 3
	_interaction_hint_banner.add_theme_stylebox_override("panel", hint_style)
	_gameplay_root.add_child(_interaction_hint_banner)

	_interaction_hint_label = Label.new()
	_interaction_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interaction_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interaction_hint_label.add_theme_font_size_override("font_size", 12)
	_interaction_hint_label.add_theme_color_override("font_color", COLOR_TITLE)
	_interaction_hint_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.65))
	_interaction_hint_label.add_theme_constant_override("shadow_offset_y", 1)
	_interaction_hint_banner.add_child(_interaction_hint_label)
	_refresh_hint_layout()

	# 3. Barra única de leitura na mesa (visível somente com livro aberto na mesa)
	var desk_anchor: CenterContainer = CenterContainer.new()
	desk_anchor.name = "DeskBookBottomAnchor"
	desk_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk_anchor.anchor_left = 0.0
	desk_anchor.anchor_right = 1.0
	desk_anchor.anchor_top = 1.0
	desk_anchor.anchor_bottom = 1.0
	desk_anchor.offset_top = -72.0
	desk_anchor.offset_bottom = -22.0
	desk_anchor.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_gameplay_root.add_child(desk_anchor)

	_desk_book_banner = PanelContainer.new()
	_desk_book_banner.name = "DeskBookBanner"
	_desk_book_banner.visible = false
	var desk_style: StyleBoxFlat = StyleBoxFlat.new()
	desk_style.bg_color = COLOR_PANEL_BG
	desk_style.border_color = COLOR_BRASS_BORDER
	desk_style.set_border_width_all(1)
	desk_style.set_corner_radius_all(8)
	desk_style.content_margin_left = 14
	desk_style.content_margin_right = 10
	desk_style.content_margin_top = 6
	desk_style.content_margin_bottom = 6
	_desk_book_banner.add_theme_stylebox_override("panel", desk_style)
	desk_anchor.add_child(_desk_book_banner)

	var desk_row: HBoxContainer = HBoxContainer.new()
	desk_row.add_theme_constant_override("separation", 8)
	_desk_book_banner.add_child(desk_row)

	_desk_book_label = Label.new()
	_desk_book_label.name = "DeskBookTitleLabel"
	_desk_book_label.custom_minimum_size = Vector2(180.0, 0.0)
	_desk_book_label.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_desk_book_label.clip_text = true
	_desk_book_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_desk_book_label.max_lines_visible = 1
	_desk_book_label.add_theme_font_override("font", _build_serif_font())
	_desk_book_label.add_theme_font_size_override("font_size", 14)
	_desk_book_label.add_theme_color_override("font_color", COLOR_TITLE)
	desk_row.add_child(_desk_book_label)

	_desk_position_label = Label.new()
	_desk_position_label.name = "DeskBookPositionLabel"
	_desk_position_label.add_theme_font_size_override("font_size", 12)
	_desk_position_label.add_theme_color_override("font_color", COLOR_SECONDARY)
	desk_row.add_child(_desk_position_label)

	var v_div: ColorRect = ColorRect.new()
	v_div.custom_minimum_size = Vector2(1.0, 18.0)
	v_div.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	v_div.color = COLOR_DIVIDER
	v_div.mouse_filter = Control.MOUSE_FILTER_IGNORE
	desk_row.add_child(v_div)

	_desk_favorite_button = Button.new()
	_desk_favorite_button.name = "DeskFavoriteButton"
	_desk_favorite_button.text = "☆"
	_desk_favorite_button.custom_minimum_size = Vector2(28.0, 0.0)
	_desk_favorite_button.tooltip_text = Localization.t("hud.favorite_add_tooltip")
	_style_pill_button(_desk_favorite_button)
	_desk_favorite_button.add_theme_font_size_override("font_size", 14)
	_desk_favorite_button.pressed.connect(_on_desk_favorite_pressed)
	desk_row.add_child(_desk_favorite_button)
	set_desk_book_favorite(_desk_book_favorite)

	_desk_prev_button = Button.new()
	_desk_prev_button.name = "DeskPrevButton"
	_desk_prev_button.text = "‹"
	_desk_prev_button.custom_minimum_size = Vector2(30.0, 26.0)
	_desk_prev_button.tooltip_text = Localization.t("hud.prev_page_tooltip")
	_style_nav_pill_button(_desk_prev_button)
	_desk_prev_button.pressed.connect(_on_desk_prev_pressed)
	desk_row.add_child(_desk_prev_button)

	_desk_next_button = Button.new()
	_desk_next_button.name = "DeskNextButton"
	_desk_next_button.text = "›"
	_desk_next_button.custom_minimum_size = Vector2(30.0, 26.0)
	_desk_next_button.tooltip_text = Localization.t("hud.next_page_tooltip")
	_style_nav_pill_button(_desk_next_button)
	_desk_next_button.pressed.connect(_on_desk_next_pressed)
	desk_row.add_child(_desk_next_button)

	_desk_lectern_button = Button.new()
	_desk_lectern_button.name = "DeskLecternButton"
	_desk_lectern_button.text = Localization.t("hud.lectern_button")
	_desk_lectern_button.tooltip_text = Localization.t("hud.lectern_pull_tooltip")
	_style_pill_button(_desk_lectern_button)
	_desk_lectern_button.pressed.connect(_on_desk_lectern_pressed)
	desk_row.add_child(_desk_lectern_button)
	set_desk_lectern_active(_desk_lectern_active)

	_desk_page_mode_button = Button.new()
	_desk_page_mode_button.name = "DeskPageModeButton"
	_desk_page_mode_button.visible = false
	_style_pill_button(_desk_page_mode_button)
	_desk_page_mode_button.pressed.connect(_on_desk_page_mode_pressed)
	desk_row.add_child(_desk_page_mode_button)
	set_desk_page_mode(_desk_page_mode_is_image, _desk_page_mode_supported)

	_desk_reader_2d_button = Button.new()
	_desk_reader_2d_button.name = "DeskReader2DButton"
	_desk_reader_2d_button.text = Localization.t("hud.reader_2d_button")
	_style_pill_button(_desk_reader_2d_button)
	_desk_reader_2d_button.pressed.connect(_on_desk_reader_2d_pressed)
	desk_row.add_child(_desk_reader_2d_button)

	_desk_close_book_button = Button.new()
	_desk_close_book_button.name = "DeskCloseBookButton"
	_desk_close_book_button.text = Localization.t("hud.close_button")
	_style_pill_button(_desk_close_book_button)
	_desk_close_book_button.pressed.connect(_on_desk_close_book_pressed)
	desk_row.add_child(_desk_close_book_button)

	# 4. Indicador discreto de livro carregado (canto inferior esquerdo)
	_carry_banner = PanelContainer.new()
	_carry_banner.name = "CarryBanner"
	_carry_banner.visible = false
	_carry_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carry_banner.anchor_left = 0.0
	_carry_banner.anchor_right = 0.0
	_carry_banner.anchor_top = 1.0
	_carry_banner.anchor_bottom = 1.0
	_carry_banner.offset_left = 20.0
	_carry_banner.offset_right = 360.0
	_carry_banner.offset_top = -54.0
	_carry_banner.offset_bottom = -22.0
	_carry_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var carry_style: StyleBoxFlat = StyleBoxFlat.new()
	carry_style.bg_color = COLOR_PANEL_BG
	carry_style.border_color = COLOR_BRASS_BORDER
	carry_style.set_border_width_all(1)
	carry_style.set_corner_radius_all(6)
	carry_style.content_margin_left = 12
	carry_style.content_margin_right = 12
	carry_style.content_margin_top = 5
	carry_style.content_margin_bottom = 5
	_carry_banner.add_theme_stylebox_override("panel", carry_style)
	_gameplay_root.add_child(_carry_banner)

	_carry_label = Label.new()
	_carry_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carry_label.clip_text = true
	_carry_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_carry_label.add_theme_font_size_override("font_size", 12)
	_carry_label.add_theme_color_override("font_color", COLOR_ACCENT)
	_carry_banner.add_child(_carry_label)

	# 4b. Indicador/atalho clicável [Q] de estantes (canto inferior direito)
	_shelf_action_banner = PanelContainer.new()
	_shelf_action_banner.name = "ShelfActionBanner"
	_shelf_action_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_shelf_action_banner.anchor_left = 1.0
	_shelf_action_banner.anchor_right = 1.0
	_shelf_action_banner.anchor_top = 1.0
	_shelf_action_banner.anchor_bottom = 1.0
	_shelf_action_banner.offset_left = -210.0
	_shelf_action_banner.offset_right = -20.0
	_shelf_action_banner.offset_top = -54.0
	_shelf_action_banner.offset_bottom = -22.0
	_shelf_action_banner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_shelf_action_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	_shelf_action_banner.add_theme_stylebox_override("panel", StyleBoxEmpty.new())
	_gameplay_root.add_child(_shelf_action_banner)

	_shelf_action_button = Button.new()
	_shelf_action_button.name = "ShelfActionButton"
	_shelf_action_button.focus_mode = Control.FOCUS_NONE
	_shelf_action_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_shelf_action_button.add_theme_font_size_override("font_size", 12)
	_shelf_action_button.add_theme_color_override("font_color", COLOR_TITLE)
	_shelf_action_button.add_theme_color_override("font_hover_color", COLOR_ACCENT)
	_shelf_action_button.add_theme_color_override("font_pressed_color", COLOR_ACCENT)
	_shelf_action_button.add_theme_color_override("font_disabled_color", Color(0.74, 0.67, 0.57, 0.42))
	_shelf_action_button.add_theme_stylebox_override("normal", _style_shelf_btn_normal)
	_shelf_action_button.add_theme_stylebox_override("hover", _style_shelf_btn_hover)
	_shelf_action_button.add_theme_stylebox_override("focus", _style_shelf_btn_hover)
	_shelf_action_button.add_theme_stylebox_override("pressed", _style_shelf_btn_hover)
	_shelf_action_button.add_theme_stylebox_override("disabled", _style_shelf_btn_normal)
	_shelf_action_button.pressed.connect(_on_shelf_action_pressed)
	_shelf_action_banner.add_child(_shelf_action_button)

	# 4c. Indicador mínimo de zoom óptico (visível apenas quando em zoom > 1.05x)
	_zoom_indicator_banner = PanelContainer.new()
	_zoom_indicator_banner.name = "ZoomIndicatorBanner"
	_zoom_indicator_banner.visible = false
	_zoom_indicator_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zoom_indicator_banner.anchor_left = 1.0
	_zoom_indicator_banner.anchor_right = 1.0
	_zoom_indicator_banner.anchor_top = 1.0
	_zoom_indicator_banner.anchor_bottom = 1.0
	_zoom_indicator_banner.offset_left = -92.0
	_zoom_indicator_banner.offset_right = -20.0
	_zoom_indicator_banner.offset_top = -86.0
	_zoom_indicator_banner.offset_bottom = -60.0
	_zoom_indicator_banner.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_zoom_indicator_banner.grow_vertical = Control.GROW_DIRECTION_BEGIN
	var zoom_style: StyleBoxFlat = StyleBoxFlat.new()
	zoom_style.bg_color = COLOR_HINT_BG
	zoom_style.border_color = COLOR_BRASS_BORDER
	zoom_style.set_border_width_all(1)
	zoom_style.set_corner_radius_all(6)
	zoom_style.content_margin_left = 8
	zoom_style.content_margin_right = 8
	zoom_style.content_margin_top = 2
	zoom_style.content_margin_bottom = 2
	_zoom_indicator_banner.add_theme_stylebox_override("panel", zoom_style)
	_gameplay_root.add_child(_zoom_indicator_banner)

	_zoom_indicator_label = Label.new()
	_zoom_indicator_label.name = "ZoomIndicatorLabel"
	_zoom_indicator_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_zoom_indicator_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_indicator_label.add_theme_font_size_override("font_size", 12)
	_zoom_indicator_label.add_theme_color_override("font_color", COLOR_ACCENT)
	_zoom_indicator_banner.add_child(_zoom_indicator_label)
	set_zoom_magnification(_zoom_magnification)

	# 5. Micro-toast transitório de status + banner de erro (topo central)
	var top_anchor: CenterContainer = CenterContainer.new()
	top_anchor.name = "HudTopCenter"
	top_anchor.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_anchor.anchor_left = 0.0
	top_anchor.anchor_right = 1.0
	top_anchor.anchor_top = 0.0
	top_anchor.anchor_bottom = 0.0
	top_anchor.offset_top = 16.0
	top_anchor.offset_bottom = 96.0
	_gameplay_root.add_child(top_anchor)

	var top_stack: VBoxContainer = VBoxContainer.new()
	top_stack.mouse_filter = Control.MOUSE_FILTER_IGNORE
	top_stack.add_theme_constant_override("separation", 6)
	top_anchor.add_child(top_stack)

	_error_banner = PanelContainer.new()
	_error_banner.name = "ErrorBanner"
	_error_banner.visible = false
	var error_style: StyleBoxFlat = StyleBoxFlat.new()
	error_style.bg_color = Color(0.14, 0.055, 0.048, 0.92)
	error_style.border_color = COLOR_ERROR
	error_style.set_border_width_all(1)
	error_style.set_corner_radius_all(6)
	error_style.content_margin_left = 14
	error_style.content_margin_right = 8
	error_style.content_margin_top = 6
	error_style.content_margin_bottom = 6
	_error_banner.add_theme_stylebox_override("panel", error_style)
	top_stack.add_child(_error_banner)

	var error_row: HBoxContainer = HBoxContainer.new()
	error_row.add_theme_constant_override("separation", 8)
	_error_banner.add_child(error_row)

	_error_label = Label.new()
	_error_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.custom_minimum_size = Vector2(360.0, 0.0)
	_error_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_error_label.add_theme_font_size_override("font_size", 12)
	_error_label.add_theme_color_override("font_color", COLOR_ERROR)
	error_row.add_child(_error_label)

	_error_dismiss_button = Button.new()
	_error_dismiss_button.name = "ErrorDismissButton"
	_error_dismiss_button.text = "×"
	_error_dismiss_button.focus_mode = Control.FOCUS_NONE
	_error_dismiss_button.custom_minimum_size = Vector2(24.0, 24.0)
	_error_dismiss_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	_style_pill_button(_error_dismiss_button)
	_error_dismiss_button.add_theme_font_size_override("font_size", 14)
	_error_dismiss_button.add_theme_color_override("font_color", COLOR_ERROR)
	_error_dismiss_button.add_theme_color_override("font_hover_color", COLOR_TITLE)
	_error_dismiss_button.pressed.connect(clear_error)
	error_row.add_child(_error_dismiss_button)

	_toast_banner = PanelContainer.new()
	_toast_banner.name = "StatusToastBanner"
	_toast_banner.visible = false
	_toast_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var toast_style: StyleBoxFlat = StyleBoxFlat.new()
	toast_style.bg_color = COLOR_HINT_BG
	toast_style.border_color = COLOR_DIVIDER
	toast_style.set_border_width_all(1)
	toast_style.set_corner_radius_all(6)
	toast_style.content_margin_left = 14
	toast_style.content_margin_right = 14
	toast_style.content_margin_top = 4
	toast_style.content_margin_bottom = 4
	_toast_banner.add_theme_stylebox_override("panel", toast_style)
	top_stack.add_child(_toast_banner)

	_toast_label = Label.new()
	_toast_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_toast_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast_label.add_theme_font_size_override("font_size", 12)
	_toast_label.add_theme_color_override("font_color", COLOR_SECONDARY)
	_toast_banner.add_child(_toast_label)

	# 6. Micro-guia de teclas ultra discreto (canto superior direito)
	_key_guide_label = Label.new()
	_key_guide_label.name = "KeyGuideLabel"
	_key_guide_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_key_guide_label.anchor_left = 1.0
	_key_guide_label.anchor_right = 1.0
	_key_guide_label.anchor_top = 0.0
	_key_guide_label.anchor_bottom = 0.0
	_key_guide_label.offset_left = -460.0
	_key_guide_label.offset_right = -18.0
	_key_guide_label.offset_top = 14.0
	_key_guide_label.offset_bottom = 34.0
	_key_guide_label.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_key_guide_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_key_guide_label.add_theme_font_size_override("font_size", 12)
	_key_guide_label.add_theme_color_override("font_color", COLOR_KEY_GUIDE)
	_key_guide_label.add_theme_color_override("font_shadow_color", Color(0.0, 0.0, 0.0, 0.55))
	_key_guide_label.add_theme_constant_override("shadow_offset_y", 1)
	_gameplay_root.add_child(_key_guide_label)
	_refresh_key_guide()
	set_shelves_raised(_shelves_raised)
	_refresh_shelf_action_visibility()


func _on_raise_all_pressed() -> void:
	raise_all_requested.emit()


func _on_open_reader_pressed() -> void:
	open_reader_requested.emit()


func _on_import_pressed() -> void:
	import_requested.emit()


func _on_walk_mode_pressed() -> void:
	walk_mode_toggle_requested.emit()


func _on_return_to_desk_pressed() -> void:
	return_to_desk_requested.emit()


func _on_events_toggle_pressed() -> void:
	events_toggle_requested.emit()


func _on_audio_mute_toggle_pressed() -> void:
	audio_mute_toggle_requested.emit()


func _on_desk_prev_pressed() -> void:
	desk_page_turn_requested.emit(-1)


func _on_desk_next_pressed() -> void:
	desk_page_turn_requested.emit(1)


func _on_desk_lectern_pressed() -> void:
	desk_lectern_toggle_requested.emit()


func _on_desk_page_mode_pressed() -> void:
	desk_page_mode_toggle_requested.emit()


func _on_desk_reader_2d_pressed() -> void:
	desk_open_reader_2d_requested.emit()


func _on_desk_close_book_pressed() -> void:
	desk_close_book_requested.emit()


func _on_search_palette_pressed() -> void:
	search_palette_requested.emit()


func _on_library_manager_pressed() -> void:
	library_manager_requested.emit()


func _on_settings_pressed() -> void:
	settings_requested.emit()


func _on_help_pressed() -> void:
	help_requested.emit()


func _on_desk_favorite_pressed() -> void:
	desk_favorite_toggle_requested.emit()


func _on_shelf_action_pressed() -> void:
	shelf_toggle_requested.emit()


func _on_filter_pressed() -> void:
	if not _tag_values.is_empty():
		filter_tag_requested.emit(_tag_values[0])
		return
	filter_tag_requested.emit("")


func _on_tag_input_submitted(new_text: String) -> void:
	filter_tag_requested.emit(new_text)


func _on_collapse_pressed() -> void:
	collapse_requested.emit()


func trigger_subliminal_whisper(text: String, duration_sec: float = 1.4) -> void:
	_ensure_ui_built()
	if not _gameplay_hud_visible:
		return
	var clean: String = text.strip_edges()
	if clean.is_empty() or _subliminal_whisper_label == null:
		return
	var safe_dur: float = 1.4 if (is_nan(duration_sec) or is_inf(duration_sec)) else clampf(duration_sec, 0.15, 8.0)
	_whisper_active = true
	_whisper_text = clean
	_whisper_elapsed = 0.0
	_whisper_duration = safe_dur
	_subliminal_whisper_label.text = clean
	_subliminal_whisper_label.modulate = Color(1.0, 1.0, 1.0, 0.85)
	_subliminal_whisper_label.visible = true
	_sync_psych_process_state()


func trigger_reticle_glitch(duration_sec: float = 0.55) -> void:
	_ensure_ui_built()
	if not _gameplay_hud_visible:
		return
	var safe_dur: float = 0.55 if (is_nan(duration_sec) or is_inf(duration_sec)) else clampf(duration_sec, 0.10, 4.0)
	_reticle_glitch_active = true
	_reticle_glitch_elapsed = 0.0
	_reticle_glitch_duration = safe_dur
	if _crosshair_dot_style != null:
		_crosshair_dot_style.bg_color = COLOR_RETICLE_GLITCH
	if _crosshair_ring_style != null:
		_crosshair_ring_style.border_color = COLOR_RETICLE_GLITCH
	if _crosshair_container != null:
		_crosshair_container.offset_left = -8.0 + 1.5
		_crosshair_container.offset_right = 8.0 + 1.5
	_sync_psych_process_state()


func trigger_reticle_acoustic_pulse(duration_sec: float = 0.48) -> void:
	_ensure_ui_built()
	if not _gameplay_hud_visible:
		return
	var safe_dur: float = 0.48 if (is_nan(duration_sec) or is_inf(duration_sec)) else clampf(duration_sec, 0.10, 4.0)
	_reticle_acoustic_active = true
	_reticle_acoustic_elapsed = 0.0
	_reticle_acoustic_duration = safe_dur
	if _crosshair_ring != null:
		_crosshair_ring.visible = true
	if _crosshair_ring_style != null and not _reticle_glitch_active:
		_crosshair_ring_style.border_color = COLOR_RETICLE_ACOUSTIC
	_sync_psych_process_state()


func is_reticle_acoustic_pulse_active() -> bool:
	return _gameplay_hud_visible and _reticle_acoustic_active


func trigger_page_label_flicker(duration_sec: float = 0.65) -> void:
	_ensure_ui_built()
	if not _gameplay_hud_visible or not _has_desk_book or _desk_position_label == null or not _desk_position_label.visible:
		return
	var safe_dur: float = 0.65 if (is_nan(duration_sec) or is_inf(duration_sec)) else clampf(duration_sec, 0.10, 4.0)
	if not _page_flicker_active:
		_page_flicker_original_text = _desk_position_label.text
	_page_flicker_active = true
	_page_flicker_elapsed = 0.0
	_page_flicker_duration = safe_dur
	_desk_position_label.modulate = Color(1.0, 1.0, 1.0, 0.55)
	_sync_psych_process_state()


func step_psychological_glitches(delta: float) -> void:
	var safe_delta: float = maxf(delta, 0.0)

	if _whisper_active:
		_whisper_elapsed += safe_delta
		if _whisper_elapsed >= _whisper_duration:
			_whisper_active = false
			_whisper_text = ""
			_whisper_elapsed = 0.0
			if _subliminal_whisper_label != null:
				_subliminal_whisper_label.visible = false
				_subliminal_whisper_label.modulate = Color.WHITE
				_subliminal_whisper_label.text = ""
		elif _subliminal_whisper_label != null:
			var progress: float = clampf(_whisper_elapsed / maxf(_whisper_duration, 0.01), 0.0, 1.0)
			var alpha: float = 0.85
			if progress > 0.70:
				alpha = 0.85 * clampf((1.0 - progress) / 0.30, 0.0, 1.0)
			_subliminal_whisper_label.modulate = Color(1.0, 1.0, 1.0, alpha)

	if _reticle_glitch_active:
		_reticle_glitch_elapsed += safe_delta
		if _reticle_glitch_elapsed >= _reticle_glitch_duration:
			_reticle_glitch_active = false
			_reticle_glitch_elapsed = 0.0
			_restore_reticle_visuals()
		else:
			var jx: float = sin(_reticle_glitch_elapsed * 95.0) * 1.5
			var jy: float = cos(_reticle_glitch_elapsed * 73.0) * 1.5
			if _crosshair_container != null:
				_crosshair_container.offset_left = -8.0 + jx
				_crosshair_container.offset_right = 8.0 + jx
				_crosshair_container.offset_top = -8.0 + jy
				_crosshair_container.offset_bottom = 8.0 + jy
			var glitch_phase: bool = fmod(_reticle_glitch_elapsed, 0.14) < 0.08
			if _crosshair_dot_style != null:
				_crosshair_dot_style.bg_color = COLOR_RETICLE_GLITCH if glitch_phase else COLOR_CROSSHAIR_DOT
			if _crosshair_ring_style != null:
				_crosshair_ring_style.border_color = COLOR_RETICLE_GLITCH if glitch_phase else COLOR_CROSSHAIR_RING

	if _reticle_acoustic_active:
		_reticle_acoustic_elapsed += safe_delta
		if _reticle_acoustic_elapsed >= _reticle_acoustic_duration:
			_reticle_acoustic_active = false
			_reticle_acoustic_elapsed = 0.0
			if not _reticle_glitch_active:
				_restore_reticle_visuals()
			if _crosshair_ring != null:
				_crosshair_ring.visible = _reticle_hover_active
		elif not _reticle_glitch_active:
			var ax: float = sin(_reticle_acoustic_elapsed * 64.0) * 1.2
			var ay: float = cos(_reticle_acoustic_elapsed * 52.0) * 1.0
			if _crosshair_container != null:
				_crosshair_container.offset_left = -8.0 + ax
				_crosshair_container.offset_right = 8.0 + ax
				_crosshair_container.offset_top = -8.0 + ay
				_crosshair_container.offset_bottom = 8.0 + ay
			if _crosshair_ring != null:
				_crosshair_ring.visible = true
			if _crosshair_ring_style != null:
				var pulse_alpha: float = 0.45 + 0.45 * (1.0 - clampf(_reticle_acoustic_elapsed / maxf(_reticle_acoustic_duration, 0.01), 0.0, 1.0))
				_crosshair_ring_style.border_color = Color(
					COLOR_RETICLE_ACOUSTIC.r,
					COLOR_RETICLE_ACOUSTIC.g,
					COLOR_RETICLE_ACOUSTIC.b,
					pulse_alpha
				)

	if _page_flicker_active:
		_page_flicker_elapsed += safe_delta
		if _page_flicker_elapsed >= _page_flicker_duration:
			_restore_page_label_visuals()
		elif _desk_position_label != null:
			var p: float = clampf(_page_flicker_elapsed / maxf(_page_flicker_duration, 0.01), 0.0, 1.0)
			var blink_wrong: bool = p >= 0.18 and p <= 0.62
			_desk_position_label.text = Localization.t("hud.page_flicker_zero") if blink_wrong else _page_flicker_original_text
			var flick_a: float = 0.45 + 0.55 * absf(sin(_page_flicker_elapsed * 38.0))
			_desk_position_label.modulate = Color(1.0, 1.0, 1.0, clampf(flick_a, 0.35, 1.0))

	_sync_psych_process_state()


func clear_psychological_glitches() -> void:
	_whisper_active = false
	_whisper_text = ""
	_whisper_elapsed = 0.0
	if _subliminal_whisper_label != null:
		_subliminal_whisper_label.visible = false
		_subliminal_whisper_label.modulate = Color.WHITE
		_subliminal_whisper_label.text = ""
	_reticle_glitch_active = false
	_reticle_glitch_elapsed = 0.0
	_reticle_acoustic_active = false
	_reticle_acoustic_elapsed = 0.0
	if _crosshair_ring != null:
		_crosshair_ring.visible = _reticle_hover_active
	_reticle_hover_blend = 0.0
	_reticle_click_pulse = 0.0
	_apply_reticle_tactile_scale()
	_restore_reticle_visuals()
	_restore_page_label_visuals()
	set_process(false)


func pulse_reticle_interact() -> void:
	_ensure_ui_built()
	if not _gameplay_hud_visible or not _mouse_captured:
		return
	_reticle_click_pulse = 1.0
	_apply_reticle_tactile_scale()
	_sync_psych_process_state()


func get_reticle_scale() -> Vector2:
	if _crosshair_container != null:
		return _crosshair_container.scale
	return Vector2.ONE


func _step_reticle_feedback(delta: float) -> void:
	var safe_delta: float = maxf(delta, 0.0)
	var target_hover: float = 1.0 if (_mouse_captured and _reticle_hover_active) else 0.0
	if absf(_reticle_hover_blend - target_hover) > 0.002:
		var hover_alpha: float = DeskTactileMath.compute_exp_damp_alpha(RETICLE_HOVER_SMOOTH_SPEED, safe_delta)
		_reticle_hover_blend = lerpf(_reticle_hover_blend, target_hover, hover_alpha)
		if absf(_reticle_hover_blend - target_hover) <= 0.002:
			_reticle_hover_blend = target_hover
	if _reticle_click_pulse > 0.002:
		var pulse_alpha: float = DeskTactileMath.compute_exp_damp_alpha(RETICLE_PULSE_DECAY_SPEED, safe_delta)
		_reticle_click_pulse = lerpf(_reticle_click_pulse, 0.0, pulse_alpha)
		if _reticle_click_pulse <= 0.002:
			_reticle_click_pulse = 0.0
	_apply_reticle_tactile_scale()
	_sync_psych_process_state()


func _apply_reticle_tactile_scale() -> void:
	if _crosshair_container == null:
		return
	var hover_scale: float = lerpf(1.0, RETICLE_HOVER_RING_SCALE, _reticle_hover_blend)
	var pulse_scale: float = lerpf(1.0, RETICLE_CLICK_PULSE_SCALE, _reticle_click_pulse)
	var final_scale: float = maxf(hover_scale, pulse_scale)
	_crosshair_container.scale = Vector2(final_scale, final_scale)


func _restore_reticle_visuals() -> void:
	if _crosshair_container != null:
		_crosshair_container.offset_left = -8.0
		_crosshair_container.offset_right = 8.0
		_crosshair_container.offset_top = -8.0
		_crosshair_container.offset_bottom = 8.0
	if _crosshair_dot_style != null:
		_crosshair_dot_style.bg_color = COLOR_CROSSHAIR_DOT
	if _crosshair_ring_style != null:
		_crosshair_ring_style.border_color = COLOR_CROSSHAIR_RING


func _restore_page_label_visuals() -> void:
	if _page_flicker_active and _desk_position_label != null:
		_desk_position_label.text = _page_flicker_original_text
		_desk_position_label.modulate = Color.WHITE
	_page_flicker_active = false
	_page_flicker_elapsed = 0.0
	_page_flicker_original_text = ""


func is_subliminal_whisper_visible() -> bool:
	return _gameplay_hud_visible and _whisper_active and _subliminal_whisper_label != null and _subliminal_whisper_label.visible


func get_subliminal_whisper_text() -> String:
	return _whisper_text if is_subliminal_whisper_visible() else ""


func is_reticle_glitch_active() -> bool:
	return _gameplay_hud_visible and _reticle_glitch_active
