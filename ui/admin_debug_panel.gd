class_name AdminDebugPanel
extends Control

signal close_requested()
signal telemetry_refresh_requested()
signal trigger_event_requested(event_id: String)
signal force_next_event_requested()
signal clear_transients_requested()
signal tension_changed(value: float)
signal horror_intensity_changed(intensity: int)
signal pacing_multiplier_changed(multiplier: float)
signal spawn_apocrypha_requested(book_id: String)
signal open_apocrypha_requested(book_id: String)
signal unlock_all_apocrypha_requested()
signal reset_apocrypha_requested()
signal enter_menger_requested()
signal exit_menger_requested()
signal scene_action_requested(action_id: String)

const TELEMETRY_REFRESH_INTERVAL_SEC: float = 0.25

const INTENSITY_OPTIONS: Array[Dictionary] = [
	{"value": 1, "label": "1 — Sutil"},
	{"value": 2, "label": "2 — Equilibrado"},
	{"value": 3, "label": "3 — Intenso"},
]

const PACING_OPTIONS: Array[Dictionary] = [
	{"value": 1.0, "label": "1x (Normal)"},
	{"value": 5.0, "label": "5x (Rápido)"},
	{"value": 15.0, "label": "15x (Turbo)"},
]

const FILTER_INTENSITY_OPTIONS: Array[Dictionary] = [
	{"value": 0, "label": "Todas"},
	{"value": 1, "label": "1"},
	{"value": 2, "label": "2"},
	{"value": 3, "label": "3"},
]

var _ui_built: bool = false
var _syncing_ui: bool = false
var _telemetry_accum: float = 0.0
var _auto_close_on_trigger: bool = true

var _filter_phobia_id: String = ""
var _filter_intensity: int = 0
var _filter_search_text: String = ""

var _event_rows: Array[Dictionary] = []
var _apocrypha_rows: Array[Dictionary] = []

var _checkbox_icon_unchecked: ImageTexture = null
var _checkbox_icon_checked: ImageTexture = null

var _auto_close_checkbox: CheckBox = null
var _close_button: Button = null
var _telemetry_label: Label = null
var _tabs: TabContainer = null

var _intensity_selector: OptionButton = null
var _pacing_selector: OptionButton = null
var _tension_slider: HSlider = null
var _tension_value_label: Label = null
var _filter_phobia_selector: OptionButton = null
var _filter_intensity_selector: OptionButton = null
var _search_edit: LineEdit = null
var _event_count_label: Label = null

var _context_summary_label: Label = null


func _init() -> void:
	visible = false
	set_process(false)


func _ready() -> void:
	visible = false
	set_process(false)
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _process(delta: float) -> void:
	if not visible:
		set_process(false)
		return
	_telemetry_accum += maxf(delta, 0.0)
	if _telemetry_accum >= TELEMETRY_REFRESH_INTERVAL_SEC:
		_telemetry_accum = 0.0
		telemetry_refresh_requested.emit()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo:
		if key_event.keycode == KEY_ESCAPE or key_event.keycode == KEY_F9:
			close_panel()
			var vp: Viewport = get_viewport()
			if vp != null:
				vp.set_input_as_handled()


func open_panel(snapshot: Dictionary = {}) -> void:
	_build_ui()
	_telemetry_accum = 0.0
	visible = true
	set_process(true)
	refresh_state(snapshot)


func close_panel() -> void:
	if not visible:
		set_process(false)
		return
	visible = false
	set_process(false)
	_telemetry_accum = 0.0
	close_requested.emit()


func is_panel_open() -> bool:
	return visible


func is_auto_close_enabled() -> bool:
	return _auto_close_on_trigger


func set_auto_close_enabled(enabled: bool) -> void:
	_auto_close_on_trigger = enabled
	if _auto_close_checkbox != null:
		_syncing_ui = true
		_auto_close_checkbox.button_pressed = enabled
		_syncing_ui = false


func get_visible_event_row_count() -> int:
	_build_ui()
	var count: int = 0
	for entry: Dictionary in _event_rows:
		var row: Control = entry.get("row", null) as Control
		if row != null and row.visible:
			count += 1
	return count


func get_apocrypha_row_count() -> int:
	_build_ui()
	return _apocrypha_rows.size()


func set_event_filters(phobia_id: String, intensity: int, search_text: String = "") -> void:
	_build_ui()
	_filter_phobia_id = phobia_id.strip_edges().to_lower()
	_filter_intensity = clampi(intensity, 0, 3)
	_filter_search_text = search_text.strip_edges().to_lower()

	_syncing_ui = true
	if _filter_phobia_selector != null:
		var selected_idx: int = 0
		if not _filter_phobia_id.is_empty():
			for idx: int in range(PsychologicalEventCatalog.ALL_PHOBIAS.size()):
				if PsychologicalEventCatalog.ALL_PHOBIAS[idx] == _filter_phobia_id:
					selected_idx = idx + 1
					break
		_filter_phobia_selector.selected = selected_idx
	if _filter_intensity_selector != null:
		var int_idx: int = 0
		for idx: int in range(FILTER_INTENSITY_OPTIONS.size()):
			if int(FILTER_INTENSITY_OPTIONS[idx]["value"]) == _filter_intensity:
				int_idx = idx
				break
		_filter_intensity_selector.selected = int_idx
	if _search_edit != null and _search_edit.text != search_text:
		_search_edit.text = search_text
	_syncing_ui = false

	_apply_event_filters()


func refresh_state(snapshot: Dictionary) -> void:
	_build_ui()
	_syncing_ui = true

	var tension: float = clampf(float(snapshot.get("tension", 0.0)), 0.0, 1.0)
	var horror_intensity: int = clampi(int(snapshot.get("horror_intensity", 2)), 1, 3)
	var pacing_mult: float = clampf(float(snapshot.get("pacing_multiplier", 1.0)), 1.0, 20.0)
	var last_event_id: String = str(snapshot.get("last_event_id", "")).strip_edges()
	var active_apoc_id: String = str(snapshot.get("active_apocrypha_id", "")).strip_edges()
	var active_apoc_profile: String = str(snapshot.get("active_apocrypha_profile", "")).strip_edges()
	var in_menger: bool = bool(snapshot.get("in_menger", false))
	var apoc_shelves: int = int(snapshot.get("apocrypha_shelf_count", 0))

	if _tension_slider != null:
		_tension_slider.value = tension
	if _tension_value_label != null:
		_tension_value_label.text = "%.2f" % tension

	if _intensity_selector != null:
		for idx: int in range(INTENSITY_OPTIONS.size()):
			if int(INTENSITY_OPTIONS[idx]["value"]) == horror_intensity:
				_intensity_selector.selected = idx
				break

	if _pacing_selector != null:
		var best_idx: int = 0
		var best_diff: float = 999.0
		for idx: int in range(PACING_OPTIONS.size()):
			var diff: float = absf(float(PACING_OPTIONS[idx]["value"]) - pacing_mult)
			if diff < best_diff:
				best_diff = diff
				best_idx = idx
		_pacing_selector.selected = best_idx

	if _telemetry_label != null:
		var last_ev_txt: String = last_event_id if not last_event_id.is_empty() else "nenhum"
		var apoc_txt: String = "nenhum"
		if not active_apoc_id.is_empty():
			apoc_txt = "%s (%s)" % [
				active_apoc_id,
				active_apoc_profile if not active_apoc_profile.is_empty() else "neutro",
			]
		var menger_txt: String = "ATIVO" if in_menger else "fora"
		_telemetry_label.text = (
			"Tensão: %.2f  |  Intensidade: %d  |  Pacing: %.0fx  |  Último Evento: %s\n" % [
				tension, horror_intensity, pacing_mult, last_ev_txt
			]
			+ "Apócrifo/Perfil: %s  |  Menger: %s  |  Estantes Ø: %d" % [
				apoc_txt, menger_txt, apoc_shelves
			]
		)

	var discovered_lookup: Dictionary = {}
	var raw_discovered: Variant = snapshot.get("discovered_apocrypha_ids", [])
	if raw_discovered is Array:
		for item: Variant in (raw_discovered as Array):
			discovered_lookup[str(item).strip_edges()] = true

	for entry: Dictionary in _apocrypha_rows:
		var bid: String = str(entry.get("id", ""))
		var status_lbl: Label = entry.get("status_label", null) as Label
		if status_lbl != null:
			var is_disc: bool = discovered_lookup.has(bid)
			status_lbl.text = "Descoberto" if is_disc else "Oculto"
			status_lbl.add_theme_color_override(
				"font_color",
				Color(0.68, 0.90, 0.62, 1.0) if is_disc else Color(0.68, 0.62, 0.56, 1.0)
			)

	if _context_summary_label != null:
		var ctx_var: Variant = snapshot.get("psych_context", {})
		var ctx: Dictionary = ctx_var as Dictionary if ctx_var is Dictionary else {}
		_context_summary_label.text = (
			"lamp_on: %s   |   has_shelves: %s   |   desk_book_open: %s\n" % [
				_fmt_bool(bool(ctx.get("lamp_on", false))),
				_fmt_bool(bool(ctx.get("has_shelves", false))),
				_fmt_bool(bool(ctx.get("desk_book_open", false))),
			]
			+ "taygeta_active: %s   |   walking: %s   |   zooming: %s   |   idle_sec: %.1fs\n" % [
				_fmt_bool(bool(ctx.get("taygeta_active", false))),
				_fmt_bool(bool(ctx.get("walking", false))),
				_fmt_bool(bool(ctx.get("zooming", false))),
				float(ctx.get("idle_sec", 0.0)),
			]
			+ "events_enabled: %s   |   sound_enabled: %s   |   looking_up: %s" % [
				_fmt_bool(bool(ctx.get("events_enabled", false))),
				_fmt_bool(bool(ctx.get("sound_enabled", false))),
				_fmt_bool(bool(ctx.get("looking_up", false))),
			]
		)

	_syncing_ui = false


static func _fmt_bool(value: bool) -> String:
	return "true" if value else "false"


func _apply_event_filters() -> void:
	var visible_count: int = 0
	for entry: Dictionary in _event_rows:
		var row: Control = entry.get("row", null) as Control
		if row == null:
			continue
		var ev_phobia: String = str(entry.get("phobia", ""))
		var ev_int: int = int(entry.get("intensity", 0))
		var blob: String = str(entry.get("search_blob", ""))
		var match_phobia: bool = _filter_phobia_id.is_empty() or ev_phobia == _filter_phobia_id
		var match_int: bool = _filter_intensity == 0 or ev_int == _filter_intensity
		var match_text: bool = _filter_search_text.is_empty() or blob.contains(_filter_search_text)
		var show: bool = match_phobia and match_int and match_text
		row.visible = show
		if show:
			visible_count += 1
	if _event_count_label != null:
		_event_count_label.text = "%d / %d" % [visible_count, _event_rows.size()]


func _on_auto_close_toggled(pressed: bool) -> void:
	if _syncing_ui:
		return
	_auto_close_on_trigger = pressed


func _on_intensity_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= INTENSITY_OPTIONS.size():
		return
	horror_intensity_changed.emit(int(INTENSITY_OPTIONS[index]["value"]))


func _on_pacing_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= PACING_OPTIONS.size():
		return
	pacing_multiplier_changed.emit(float(PACING_OPTIONS[index]["value"]))


func _on_tension_slider_changed(value: float) -> void:
	if _tension_value_label != null:
		_tension_value_label.text = "%.2f" % value
	if _syncing_ui:
		return
	tension_changed.emit(value)


func _on_max_tension_pressed() -> void:
	if _tension_slider != null:
		_syncing_ui = true
		_tension_slider.value = 1.0
		if _tension_value_label != null:
			_tension_value_label.text = "1.00"
		_syncing_ui = false
	tension_changed.emit(1.0)


func _on_filter_phobia_selected(index: int) -> void:
	if _syncing_ui:
		return
	if index <= 0:
		_filter_phobia_id = ""
	else:
		var phobia_idx: int = index - 1
		if phobia_idx >= 0 and phobia_idx < PsychologicalEventCatalog.ALL_PHOBIAS.size():
			_filter_phobia_id = PsychologicalEventCatalog.ALL_PHOBIAS[phobia_idx]
		else:
			_filter_phobia_id = ""
	_apply_event_filters()


func _on_filter_intensity_selected(index: int) -> void:
	if _syncing_ui or index < 0 or index >= FILTER_INTENSITY_OPTIONS.size():
		return
	_filter_intensity = int(FILTER_INTENSITY_OPTIONS[index]["value"])
	_apply_event_filters()


func _on_search_text_changed(new_text: String) -> void:
	if _syncing_ui:
		return
	_filter_search_text = new_text.strip_edges().to_lower()
	_apply_event_filters()


func _on_trigger_event_button_pressed(event_id: String) -> void:
	trigger_event_requested.emit(event_id)


func _on_spawn_apocrypha_button_pressed(book_id: String) -> void:
	spawn_apocrypha_requested.emit(book_id)


func _on_open_apocrypha_button_pressed(book_id: String) -> void:
	open_apocrypha_requested.emit(book_id)


func _on_scene_action_button_pressed(action_id: String) -> void:
	scene_action_requested.emit(action_id)


func _build_checkbox_icon(checked: bool) -> ImageTexture:
	var size: int = 16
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
			Vector2i(4, 8), Vector2i(5, 9), Vector2i(6, 10), Vector2i(7, 9),
			Vector2i(8, 8), Vector2i(9, 7), Vector2i(10, 6), Vector2i(11, 5),
		]
		for pt: Vector2i in mark_points:
			img.set_pixel(pt.x, pt.y, mark_col)
			if pt.y + 1 < size - 2:
				img.set_pixel(pt.x, pt.y + 1, mark_col)

	return ImageTexture.create_from_image(img)


func _style_checkbox(cb: CheckBox) -> void:
	cb.focus_mode = Control.FOCUS_NONE
	cb.add_theme_constant_override("h_separation", 8)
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
	cb_style.content_margin_top = 2
	cb_style.content_margin_bottom = 2
	cb.add_theme_stylebox_override("normal", cb_style)
	cb.add_theme_stylebox_override("pressed", cb_style)
	cb.add_theme_stylebox_override("hover", cb_style)
	cb.add_theme_stylebox_override("hover_pressed", cb_style)
	cb.add_theme_stylebox_override("focus", cb_style)


func _make_inner_box_style(bg: Color, border: Color, pad_h: int = 10, pad_v: int = 6) -> StyleBoxFlat:
	var st: StyleBoxFlat = StyleBoxFlat.new()
	st.bg_color = bg
	st.border_color = border
	st.set_border_width_all(1)
	st.set_corner_radius_all(5)
	st.content_margin_left = pad_h
	st.content_margin_right = pad_h
	st.content_margin_top = pad_v
	st.content_margin_bottom = pad_v
	return st


func _build_ui() -> void:
	if _ui_built:
		return
	_ui_built = true

	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.025, 0.020, 0.016, 0.72)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "AdminMainPanel"
	main_panel.custom_minimum_size = Vector2(760.0, 540.0)
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.105, 0.088, 0.074, 0.96)
	panel_style.border_color = Color(0.56, 0.44, 0.28, 1.0)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 12
	panel_style.content_margin_bottom = 12
	main_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(main_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 8)
	main_panel.add_child(root_vbox)

	# Cabeçalho fixo
	var header: HBoxContainer = HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	root_vbox.add_child(header)

	var title_lbl: Label = Label.new()
	title_lbl.text = "ADMIN / SANDBOX [F9]"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 16)
	title_lbl.add_theme_color_override("font_color", Color(0.96, 0.82, 0.52, 1.0))
	header.add_child(title_lbl)

	_auto_close_checkbox = CheckBox.new()
	_auto_close_checkbox.name = "AutoCloseCheckBox"
	_auto_close_checkbox.text = "Fechar painel ao disparar"
	_auto_close_checkbox.button_pressed = _auto_close_on_trigger
	_auto_close_checkbox.add_theme_font_size_override("font_size", 12)
	_style_checkbox(_auto_close_checkbox)
	_auto_close_checkbox.toggled.connect(_on_auto_close_toggled)
	header.add_child(_auto_close_checkbox)

	_close_button = Button.new()
	_close_button.name = "CloseAdminButton"
	_close_button.text = "Fechar [F9/Esc]"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_panel)
	header.add_child(_close_button)

	# Barra de telemetria ao vivo
	var telemetry_panel: PanelContainer = PanelContainer.new()
	telemetry_panel.name = "TelemetryBar"
	telemetry_panel.add_theme_stylebox_override(
		"panel",
		_make_inner_box_style(Color(0.068, 0.056, 0.046, 0.96), Color(0.38, 0.30, 0.20, 1.0), 10, 6)
	)
	root_vbox.add_child(telemetry_panel)

	_telemetry_label = Label.new()
	_telemetry_label.name = "TelemetryLabel"
	_telemetry_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_telemetry_label.add_theme_font_size_override("font_size", 11)
	_telemetry_label.add_theme_color_override("font_color", Color(0.90, 0.84, 0.72, 1.0))
	_telemetry_label.text = "Tensão: 0.00  |  Intensidade: 2  |  Pacing: 1x  |  Último Evento: nenhum\nApócrifo/Perfil: nenhum  |  Menger: fora  |  Estantes Ø: 0"
	telemetry_panel.add_child(_telemetry_label)

	# TabContainer com 3 abas
	_tabs = TabContainer.new()
	_tabs.name = "AdminTabs"
	_tabs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tabs.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_child(_tabs)

	_build_events_tab(_tabs)
	_build_apocrypha_tab(_tabs)
	_build_world_tab(_tabs)

	_tabs.set_tab_title(0, "Eventos (72)")
	_tabs.set_tab_title(1, "Apócrifos (16)")
	_tabs.set_tab_title(2, "Mundo & Cubo")


func _build_events_tab(parent: TabContainer) -> void:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.name = "EventsTab"
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 6)
	parent.add_child(tab)

	# Controles rápidos linha 1
	var quick_row1: HBoxContainer = HBoxContainer.new()
	quick_row1.add_theme_constant_override("separation", 8)
	tab.add_child(quick_row1)

	var int_lbl: Label = Label.new()
	int_lbl.text = "Intensidade:"
	int_lbl.add_theme_font_size_override("font_size", 12)
	quick_row1.add_child(int_lbl)

	_intensity_selector = OptionButton.new()
	_intensity_selector.name = "AdminIntensitySelector"
	_intensity_selector.focus_mode = Control.FOCUS_NONE
	_intensity_selector.custom_minimum_size = Vector2(140.0, 0.0)
	for opt: Dictionary in INTENSITY_OPTIONS:
		_intensity_selector.add_item(str(opt["label"]))
	_intensity_selector.item_selected.connect(_on_intensity_selected)
	quick_row1.add_child(_intensity_selector)

	var pace_lbl: Label = Label.new()
	pace_lbl.text = "Pacing:"
	pace_lbl.add_theme_font_size_override("font_size", 12)
	quick_row1.add_child(pace_lbl)

	_pacing_selector = OptionButton.new()
	_pacing_selector.name = "AdminPacingSelector"
	_pacing_selector.focus_mode = Control.FOCUS_NONE
	_pacing_selector.custom_minimum_size = Vector2(130.0, 0.0)
	for opt: Dictionary in PACING_OPTIONS:
		_pacing_selector.add_item(str(opt["label"]))
	_pacing_selector.item_selected.connect(_on_pacing_selected)
	quick_row1.add_child(_pacing_selector)

	var force_btn: Button = Button.new()
	force_btn.name = "ForceNextEventButton"
	force_btn.text = "Forçar Próximo Elegível"
	force_btn.focus_mode = Control.FOCUS_NONE
	force_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	force_btn.pressed.connect(func() -> void: force_next_event_requested.emit())
	quick_row1.add_child(force_btn)

	# Controles rápidos linha 2 (Tensão + Limpar)
	var quick_row2: HBoxContainer = HBoxContainer.new()
	quick_row2.add_theme_constant_override("separation", 8)
	tab.add_child(quick_row2)

	var ten_lbl: Label = Label.new()
	ten_lbl.text = "Tensão:"
	ten_lbl.add_theme_font_size_override("font_size", 12)
	quick_row2.add_child(ten_lbl)

	_tension_slider = HSlider.new()
	_tension_slider.name = "AdminTensionSlider"
	_tension_slider.min_value = 0.0
	_tension_slider.max_value = 1.0
	_tension_slider.step = 0.01
	_tension_slider.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tension_slider.focus_mode = Control.FOCUS_NONE
	_tension_slider.value_changed.connect(_on_tension_slider_changed)
	quick_row2.add_child(_tension_slider)

	_tension_value_label = Label.new()
	_tension_value_label.custom_minimum_size = Vector2(40.0, 0.0)
	_tension_value_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_tension_value_label.text = "0.00"
	quick_row2.add_child(_tension_value_label)

	var max_ten_btn: Button = Button.new()
	max_ten_btn.name = "MaxTensionButton"
	max_ten_btn.text = "Tensão Máx (1.0)"
	max_ten_btn.focus_mode = Control.FOCUS_NONE
	max_ten_btn.pressed.connect(_on_max_tension_pressed)
	quick_row2.add_child(max_ten_btn)

	var clear_btn: Button = Button.new()
	clear_btn.name = "ClearTransientsButton"
	clear_btn.text = "Limpar Transientes"
	clear_btn.focus_mode = Control.FOCUS_NONE
	clear_btn.pressed.connect(func() -> void: clear_transients_requested.emit())
	quick_row2.add_child(clear_btn)

	# Filtros
	var filter_row: HBoxContainer = HBoxContainer.new()
	filter_row.add_theme_constant_override("separation", 8)
	tab.add_child(filter_row)

	_filter_phobia_selector = OptionButton.new()
	_filter_phobia_selector.name = "EventPhobiaFilter"
	_filter_phobia_selector.focus_mode = Control.FOCUS_NONE
	_filter_phobia_selector.custom_minimum_size = Vector2(220.0, 0.0)
	_filter_phobia_selector.add_item("Todas")
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		_filter_phobia_selector.add_item(PsychologicalEventCatalog.get_phobia_label(phobia_id))
	_filter_phobia_selector.item_selected.connect(_on_filter_phobia_selected)
	filter_row.add_child(_filter_phobia_selector)

	_filter_intensity_selector = OptionButton.new()
	_filter_intensity_selector.name = "EventIntensityFilter"
	_filter_intensity_selector.focus_mode = Control.FOCUS_NONE
	_filter_intensity_selector.custom_minimum_size = Vector2(86.0, 0.0)
	for opt: Dictionary in FILTER_INTENSITY_OPTIONS:
		_filter_intensity_selector.add_item(str(opt["label"]))
	_filter_intensity_selector.item_selected.connect(_on_filter_intensity_selected)
	filter_row.add_child(_filter_intensity_selector)

	_search_edit = LineEdit.new()
	_search_edit.name = "EventSearchEdit"
	_search_edit.placeholder_text = "Buscar evento..."
	_search_edit.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_search_edit.text_changed.connect(_on_search_text_changed)
	filter_row.add_child(_search_edit)

	_event_count_label = Label.new()
	_event_count_label.name = "EventCountLabel"
	_event_count_label.custom_minimum_size = Vector2(58.0, 0.0)
	_event_count_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_event_count_label.add_theme_font_size_override("font_size", 11)
	_event_count_label.add_theme_color_override("font_color", Color(0.84, 0.77, 0.65, 1.0))
	filter_row.add_child(_event_count_label)

	# Lista rolável dos 72 eventos
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab.add_child(scroll)

	var list_box: VBoxContainer = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 3)
	scroll.add_child(list_box)

	_event_rows.clear()
	var row_style: StyleBoxFlat = _make_inner_box_style(
		Color(0.082, 0.068, 0.056, 0.90),
		Color(0.28, 0.22, 0.16, 0.85),
		8,
		4
	)
	var all_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events()
	for ev: Dictionary in all_events:
		var ev_id: String = str(ev.get("id", "")).strip_edges()
		var ev_phobia: String = str(ev.get("phobia", "")).strip_edges().to_lower()
		var ev_int: int = int(ev.get("intensity", 1))
		var ev_channel: String = str(ev.get("channel", "")).strip_edges().to_lower()

		var row_panel: PanelContainer = PanelContainer.new()
		row_panel.name = "EventRow_%s" % ev_id
		row_panel.add_theme_stylebox_override("panel", row_style)
		list_box.add_child(row_panel)

		var row_hbox: HBoxContainer = HBoxContainer.new()
		row_hbox.add_theme_constant_override("separation", 8)
		row_panel.add_child(row_hbox)

		var info_lbl: Label = Label.new()
		info_lbl.text = "[%d] %s — %s / %s" % [ev_int, ev_id, ev_channel, ev_phobia]
		info_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_lbl.add_theme_font_size_override("font_size", 11)
		info_lbl.add_theme_color_override("font_color", Color(0.92, 0.87, 0.78, 1.0))
		row_hbox.add_child(info_lbl)

		var trig_btn: Button = Button.new()
		trig_btn.text = "Disparar"
		trig_btn.focus_mode = Control.FOCUS_NONE
		trig_btn.custom_minimum_size = Vector2(74.0, 0.0)
		trig_btn.pressed.connect(_on_trigger_event_button_pressed.bind(ev_id))
		row_hbox.add_child(trig_btn)

		_event_rows.append({
			"row": row_panel,
			"id": ev_id,
			"phobia": ev_phobia,
			"intensity": ev_int,
			"channel": ev_channel,
			"search_blob": ("%s %s %s" % [ev_id, ev_channel, ev_phobia]).to_lower(),
		})

	_apply_event_filters()


func _build_apocrypha_tab(parent: TabContainer) -> void:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.name = "ApocryphaTab"
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 6)
	parent.add_child(tab)

	var top_actions: HBoxContainer = HBoxContainer.new()
	top_actions.add_theme_constant_override("separation", 8)
	tab.add_child(top_actions)

	var spawn_next_btn: Button = Button.new()
	spawn_next_btn.name = "SpawnNextApocryphaButton"
	spawn_next_btn.text = "Spawnar Próximo Não Descoberto"
	spawn_next_btn.focus_mode = Control.FOCUS_NONE
	spawn_next_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	spawn_next_btn.pressed.connect(_on_spawn_apocrypha_button_pressed.bind(""))
	top_actions.add_child(spawn_next_btn)

	var unlock_btn: Button = Button.new()
	unlock_btn.name = "UnlockAllApocryphaButton"
	unlock_btn.text = "Desbloquear Todos (16)"
	unlock_btn.focus_mode = Control.FOCUS_NONE
	unlock_btn.pressed.connect(func() -> void: unlock_all_apocrypha_requested.emit())
	top_actions.add_child(unlock_btn)

	var reset_btn: Button = Button.new()
	reset_btn.name = "ResetApocryphaButton"
	reset_btn.text = "Resetar Descobertas (0)"
	reset_btn.focus_mode = Control.FOCUS_NONE
	reset_btn.pressed.connect(func() -> void: reset_apocrypha_requested.emit())
	top_actions.add_child(reset_btn)

	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	tab.add_child(scroll)

	var list_box: VBoxContainer = VBoxContainer.new()
	list_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	list_box.add_theme_constant_override("separation", 4)
	scroll.add_child(list_box)

	_apocrypha_rows.clear()
	var row_style: StyleBoxFlat = _make_inner_box_style(
		Color(0.082, 0.068, 0.056, 0.90),
		Color(0.28, 0.22, 0.16, 0.85),
		8,
		5
	)
	var all_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	for book: Dictionary in all_books:
		var bid: String = str(book.get("id", "")).strip_edges()
		var title: String = str(book.get("title", bid))
		var cat_label: String = ApocryphaCatalog.get_category_label(str(book.get("category", "")))
		var profile: String = str(book.get("ambient_reading_profile", "")).strip_edges()
		if profile.is_empty():
			profile = "neutro"

		var row_panel: PanelContainer = PanelContainer.new()
		row_panel.name = "ApocryphaRow_%s" % bid
		row_panel.add_theme_stylebox_override("panel", row_style)
		list_box.add_child(row_panel)

		var row_hbox: HBoxContainer = HBoxContainer.new()
		row_hbox.add_theme_constant_override("separation", 8)
		row_panel.add_child(row_hbox)

		var info_vbox: VBoxContainer = VBoxContainer.new()
		info_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		info_vbox.add_theme_constant_override("separation", 1)
		row_hbox.add_child(info_vbox)

		var title_lbl: Label = Label.new()
		title_lbl.text = "%s" % title
		title_lbl.add_theme_font_size_override("font_size", 12)
		title_lbl.add_theme_color_override("font_color", Color(0.95, 0.89, 0.78, 1.0))
		info_vbox.add_child(title_lbl)

		var meta_lbl: Label = Label.new()
		meta_lbl.text = "%s  ·  perfil: %s  ·  id: %s" % [cat_label, profile, bid]
		meta_lbl.add_theme_font_size_override("font_size", 10)
		meta_lbl.add_theme_color_override("font_color", Color(0.76, 0.69, 0.58, 1.0))
		info_vbox.add_child(meta_lbl)

		var status_lbl: Label = Label.new()
		status_lbl.text = "Oculto"
		status_lbl.custom_minimum_size = Vector2(76.0, 0.0)
		status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		status_lbl.add_theme_font_size_override("font_size", 11)
		status_lbl.add_theme_color_override("font_color", Color(0.68, 0.62, 0.56, 1.0))
		row_hbox.add_child(status_lbl)

		var drop_btn: Button = Button.new()
		drop_btn.text = "Drop"
		drop_btn.focus_mode = Control.FOCUS_NONE
		drop_btn.custom_minimum_size = Vector2(56.0, 0.0)
		drop_btn.pressed.connect(_on_spawn_apocrypha_button_pressed.bind(bid))
		row_hbox.add_child(drop_btn)

		var open_btn: Button = Button.new()
		open_btn.text = "Abrir"
		open_btn.focus_mode = Control.FOCUS_NONE
		open_btn.custom_minimum_size = Vector2(58.0, 0.0)
		open_btn.pressed.connect(_on_open_apocrypha_button_pressed.bind(bid))
		row_hbox.add_child(open_btn)

		_apocrypha_rows.append({
			"row": row_panel,
			"id": bid,
			"status_label": status_lbl,
		})


func _build_world_tab(parent: TabContainer) -> void:
	var tab: VBoxContainer = VBoxContainer.new()
	tab.name = "WorldTab"
	tab.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tab.size_flags_vertical = Control.SIZE_EXPAND_FILL
	tab.add_theme_constant_override("separation", 12)
	parent.add_child(tab)

	var menger_hdr: Label = Label.new()
	menger_hdr.text = "Esponja de Menger"
	menger_hdr.add_theme_font_size_override("font_size", 14)
	menger_hdr.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	tab.add_child(menger_hdr)

	var menger_row: HBoxContainer = HBoxContainer.new()
	menger_row.add_theme_constant_override("separation", 10)
	tab.add_child(menger_row)

	var enter_btn: Button = Button.new()
	enter_btn.name = "EnterMengerButton"
	enter_btn.text = "Entrar na Esponja de Menger"
	enter_btn.focus_mode = Control.FOCUS_NONE
	enter_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	enter_btn.pressed.connect(func() -> void: enter_menger_requested.emit())
	menger_row.add_child(enter_btn)

	var exit_btn: Button = Button.new()
	exit_btn.name = "ExitMengerButton"
	exit_btn.text = "Sair do Cubo para a Mesa"
	exit_btn.focus_mode = Control.FOCUS_NONE
	exit_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	exit_btn.pressed.connect(func() -> void: exit_menger_requested.emit())
	menger_row.add_child(exit_btn)

	var sep1: HSeparator = HSeparator.new()
	tab.add_child(sep1)

	var scene_hdr: Label = Label.new()
	scene_hdr.text = "Estado Rápido da Cena"
	scene_hdr.add_theme_font_size_override("font_size", 14)
	scene_hdr.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	tab.add_child(scene_hdr)

	var actions_grid: GridContainer = GridContainer.new()
	actions_grid.columns = 2
	actions_grid.add_theme_constant_override("h_separation", 10)
	actions_grid.add_theme_constant_override("v_separation", 8)
	tab.add_child(actions_grid)

	var quick_actions: Array[Dictionary] = [
		{"id": "toggle_lamp", "label": "Alternar Abajur"},
		{"id": "toggle_shelves", "label": "Alternar Estantes [Q]"},
		{"id": "toggle_walk", "label": "Ir/Voltar Caminhada"},
		{"id": "return_to_desk", "label": "Resetar Câmera [R]"},
	]
	for act: Dictionary in quick_actions:
		var act_id: String = str(act["id"])
		var btn: Button = Button.new()
		btn.name = "SceneAction_%s" % act_id
		btn.text = str(act["label"])
		btn.focus_mode = Control.FOCUS_NONE
		btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		btn.pressed.connect(_on_scene_action_button_pressed.bind(act_id))
		actions_grid.add_child(btn)

	var sep2: HSeparator = HSeparator.new()
	tab.add_child(sep2)

	var ctx_hdr: Label = Label.new()
	ctx_hdr.text = "Resumo de Contexto Psicológico"
	ctx_hdr.add_theme_font_size_override("font_size", 14)
	ctx_hdr.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	tab.add_child(ctx_hdr)

	var ctx_panel: PanelContainer = PanelContainer.new()
	ctx_panel.add_theme_stylebox_override(
		"panel",
		_make_inner_box_style(Color(0.068, 0.056, 0.046, 0.96), Color(0.38, 0.30, 0.20, 1.0), 12, 10)
	)
	tab.add_child(ctx_panel)

	_context_summary_label = Label.new()
	_context_summary_label.name = "ContextSummaryLabel"
	_context_summary_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_context_summary_label.add_theme_font_size_override("font_size", 12)
	_context_summary_label.add_theme_color_override("font_color", Color(0.90, 0.84, 0.72, 1.0))
	_context_summary_label.text = "lamp_on: true   |   has_shelves: false   |   desk_book_open: false\ntaygeta_active: false   |   walking: false   |   zooming: false   |   idle_sec: 0.0s"
	ctx_panel.add_child(_context_summary_label)
