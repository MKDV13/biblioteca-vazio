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

var _error_banner: PanelContainer = null
var _error_label: Label = null
var _interaction_hint_banner: PanelContainer = null
var _interaction_hint_label: Label = null
var _carry_banner: PanelContainer = null
var _carry_label: Label = null
var _desk_book_banner: PanelContainer = null
var _desk_book_label: Label = null
var _desk_favorite_button: Button = null
var _desk_prev_button: Button = null
var _desk_next_button: Button = null
var _desk_reader_2d_button: Button = null
var _desk_close_book_button: Button = null
var _crosshair: ColorRect = null
var _raise_all_button: Button = null
var _open_reader_button: Button = null
var _import_button: Button = null
var _walk_mode_button: Button = null
var _desk_shortcut_button: Button = null
var _tag_selector: OptionButton = null
var _tag_input: LineEdit = null
var _filter_button: Button = null
var _collapse_button: Button = null
var _status_label: Label = null
var _search_button: Button = null
var _manager_button: Button = null
var _settings_button: Button = null
var _help_button: Button = null
var _events_button: Button = null
var _audio_button: Button = null
var _tag_values: Array[String] = []
var _controls_enabled: bool = true
var _last_shelf_count: int = 0
var _has_carried_book: bool = false
var _has_desk_book: bool = false
var _interaction_hint_text: String = ""
var _desk_book_favorite: bool = false


func _ready() -> void:
	_build_ui()


func set_available_tags(tags: Array[String]) -> void:
	_tag_values = tags.duplicate()
	if _tag_selector == null:
		return
	var previous_tag: String = ""
	if _tag_selector.selected >= 0 and _tag_selector.selected < _tag_selector.item_count:
		previous_tag = _tag_selector.get_item_text(_tag_selector.selected)

	_tag_selector.clear()
	if _tag_values.is_empty():
		_tag_selector.add_item("(sem tags)")
		_tag_selector.disabled = true
		return

	var restored_idx: int = 0
	for idx: int in range(_tag_values.size()):
		var label: String = "#" + _tag_values[idx]
		_tag_selector.add_item(label)
		if label == previous_tag:
			restored_idx = idx
	_tag_selector.selected = restored_idx
	_tag_selector.disabled = not _controls_enabled


func set_status(origin_label: String, shelf_count: int, item_count: int, detail: String = "") -> void:
	_last_shelf_count = shelf_count
	_refresh_open_reader_button()
	if _status_label == null:
		return
	var base_text: String = "Origem: %s | Estantes: %d | Itens: %d" % [origin_label, shelf_count, item_count]
	if not detail.is_empty():
		base_text += " | %s" % detail
	_status_label.text = base_text


func set_walk_mode_captured(captured: bool) -> void:
	if _walk_mode_button != null:
		_walk_mode_button.text = "Cursor (Tab)" if captured else "Andar (Tab)"
	if _crosshair != null:
		_crosshair.visible = captured


func set_events_enabled(enabled: bool) -> void:
	if _events_button != null:
		_events_button.text = "Eventos: ON" if enabled else "Eventos: OFF"


func set_audio_muted(muted: bool) -> void:
	if _audio_button != null:
		_audio_button.text = "Som: OFF" if muted else "Som: ON"


func set_carried_book(book_title: String) -> void:
	var clean: String = book_title.strip_edges()
	_has_carried_book = not clean.is_empty()
	_refresh_open_reader_button()
	if _carry_banner == null or _carry_label == null:
		return
	if _has_carried_book:
		_carry_label.text = "Na mão: %s — clique na mesa para depositar e abrir (ou R para voltar à mesa)" % clean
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
	_has_desk_book = active
	_refresh_open_reader_button()
	if _desk_book_banner == null:
		return
	_desk_book_banner.visible = active
	if not active:
		return

	var clean_title: String = title.strip_edges()
	if clean_title.is_empty():
		clean_title = "Livro aberto"
	if not position_text.strip_edges().is_empty():
		_desk_book_label.text = "Na mesa: %s (%s)" % [clean_title, position_text.strip_edges()]
	else:
		_desk_book_label.text = "Na mesa: %s" % clean_title

	_desk_prev_button.disabled = turning or not can_prev
	_desk_next_button.disabled = turning or not can_next
	_desk_reader_2d_button.disabled = not _controls_enabled
	_desk_close_book_button.disabled = false
	if _desk_favorite_button != null:
		_desk_favorite_button.disabled = not _controls_enabled


func set_desk_book_favorite(is_favorite: bool) -> void:
	_desk_book_favorite = is_favorite
	if _desk_favorite_button == null:
		return
	if is_favorite:
		_desk_favorite_button.text = "★"
		_desk_favorite_button.tooltip_text = "Remover dos favoritos"
		_desk_favorite_button.add_theme_color_override("font_color", Color(1.0, 0.84, 0.36, 1.0))
	else:
		_desk_favorite_button.text = "☆"
		_desk_favorite_button.tooltip_text = "Marcar como favorito"
		_desk_favorite_button.add_theme_color_override("font_color", Color(0.92, 0.86, 0.74, 1.0))


func set_interaction_hint(text: String) -> void:
	_interaction_hint_text = text.strip_edges()
	if _interaction_hint_banner == null or _interaction_hint_label == null:
		return
	_interaction_hint_label.text = _interaction_hint_text
	_interaction_hint_banner.visible = not _interaction_hint_text.is_empty()


func get_interaction_hint() -> String:
	return _interaction_hint_text


func show_error(message: String) -> void:
	if _error_banner == null or _error_label == null:
		return
	_error_label.text = "ERRO DE CATÁLOGO: %s" % message
	_error_banner.visible = true


func clear_error() -> void:
	if _error_banner == null or _error_label == null:
		return
	_error_label.text = ""
	_error_banner.visible = false


func set_controls_enabled(enabled: bool) -> void:
	_controls_enabled = enabled
	if _raise_all_button != null:
		_raise_all_button.disabled = not enabled
	_refresh_open_reader_button()
	if _import_button != null:
		_import_button.disabled = not enabled
	if _walk_mode_button != null:
		_walk_mode_button.disabled = not enabled
	if _desk_shortcut_button != null:
		_desk_shortcut_button.disabled = not enabled
	if _tag_selector != null:
		_tag_selector.disabled = (not enabled) or _tag_values.is_empty()
	if _tag_input != null:
		_tag_input.editable = enabled
	if _filter_button != null:
		_filter_button.disabled = not enabled
	if _collapse_button != null:
		_collapse_button.disabled = not enabled
	if _search_button != null:
		_search_button.disabled = not enabled
	if _manager_button != null:
		_manager_button.disabled = not enabled
	if _desk_favorite_button != null:
		_desk_favorite_button.disabled = not enabled
	if _desk_reader_2d_button != null:
		_desk_reader_2d_button.disabled = not enabled


func _refresh_open_reader_button() -> void:
	if _open_reader_button == null:
		return
	var has_target: bool = _last_shelf_count > 0 or _has_carried_book or _has_desk_book
	_open_reader_button.disabled = (not _controls_enabled) or (not has_target)


func _build_ui() -> void:
	_crosshair = ColorRect.new()
	_crosshair.name = "WalkCrosshair"
	_crosshair.visible = false
	_crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_crosshair.color = Color(0.95, 0.90, 0.78, 0.78)
	add_child(_crosshair)
	_crosshair.anchor_left = 0.5
	_crosshair.anchor_right = 0.5
	_crosshair.anchor_top = 0.5
	_crosshair.anchor_bottom = 0.5
	_crosshair.offset_left = -2.0
	_crosshair.offset_right = 2.0
	_crosshair.offset_top = -2.0
	_crosshair.offset_bottom = 2.0

	var anchor_box: CenterContainer = CenterContainer.new()
	anchor_box.name = "HudBottomCenter"
	anchor_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	anchor_box.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	anchor_box.grow_vertical = Control.GROW_DIRECTION_BEGIN
	anchor_box.offset_bottom = -8.0
	add_child(anchor_box)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 5)
	anchor_box.add_child(stack)

	_interaction_hint_banner = PanelContainer.new()
	_interaction_hint_banner.name = "InteractionHintBanner"
	_interaction_hint_banner.visible = false
	_interaction_hint_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interaction_hint_banner.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	var hint_style: StyleBoxFlat = StyleBoxFlat.new()
	hint_style.bg_color = Color(0.06, 0.052, 0.042, 0.84)
	hint_style.border_color = Color(0.46, 0.37, 0.25, 0.72)
	hint_style.set_border_width_all(1)
	hint_style.set_corner_radius_all(4)
	hint_style.content_margin_left = 10
	hint_style.content_margin_right = 10
	hint_style.content_margin_top = 2
	hint_style.content_margin_bottom = 2
	_interaction_hint_banner.add_theme_stylebox_override("panel", hint_style)
	stack.add_child(_interaction_hint_banner)

	_interaction_hint_label = Label.new()
	_interaction_hint_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_interaction_hint_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_interaction_hint_label.add_theme_font_size_override("font_size", 12)
	_interaction_hint_label.add_theme_color_override("font_color", Color(0.95, 0.89, 0.76, 1.0))
	_interaction_hint_banner.add_child(_interaction_hint_label)

	_error_banner = PanelContainer.new()
	_error_banner.name = "ErrorBanner"
	_error_banner.visible = false
	var error_style: StyleBoxFlat = StyleBoxFlat.new()
	error_style.bg_color = Color(0.38, 0.11, 0.11, 0.94)
	error_style.border_color = Color(0.85, 0.32, 0.32, 1.0)
	error_style.set_border_width_all(1)
	error_style.set_corner_radius_all(4)
	error_style.content_margin_left = 10
	error_style.content_margin_right = 10
	error_style.content_margin_top = 4
	error_style.content_margin_bottom = 4
	_error_banner.add_theme_stylebox_override("panel", error_style)
	stack.add_child(_error_banner)

	_error_label = Label.new()
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.custom_minimum_size = Vector2(640.0, 0.0)
	_error_label.add_theme_font_size_override("font_size", 13)
	_error_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.90, 1.0))
	_error_banner.add_child(_error_label)

	_carry_banner = PanelContainer.new()
	_carry_banner.name = "CarryBanner"
	_carry_banner.visible = false
	_carry_banner.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var carry_style: StyleBoxFlat = StyleBoxFlat.new()
	carry_style.bg_color = Color(0.11, 0.09, 0.06, 0.90)
	carry_style.border_color = Color(0.62, 0.48, 0.28, 0.92)
	carry_style.set_border_width_all(1)
	carry_style.set_corner_radius_all(4)
	carry_style.content_margin_left = 10
	carry_style.content_margin_right = 10
	carry_style.content_margin_top = 3
	carry_style.content_margin_bottom = 3
	_carry_banner.add_theme_stylebox_override("panel", carry_style)
	stack.add_child(_carry_banner)

	_carry_label = Label.new()
	_carry_label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_carry_label.add_theme_font_size_override("font_size", 12)
	_carry_label.add_theme_color_override("font_color", Color(0.96, 0.88, 0.72, 1.0))
	_carry_banner.add_child(_carry_label)

	# Barra híbrida para o livro 3D aberto na mesa (folhear 3D + atalho para Leitor 2D)
	_desk_book_banner = PanelContainer.new()
	_desk_book_banner.name = "DeskBookBanner"
	_desk_book_banner.visible = false
	var desk_book_style: StyleBoxFlat = StyleBoxFlat.new()
	desk_book_style.bg_color = Color(0.09, 0.08, 0.065, 0.94)
	desk_book_style.border_color = Color(0.66, 0.52, 0.30, 0.95)
	desk_book_style.set_border_width_all(1)
	desk_book_style.set_corner_radius_all(4)
	desk_book_style.content_margin_left = 10
	desk_book_style.content_margin_right = 10
	desk_book_style.content_margin_top = 4
	desk_book_style.content_margin_bottom = 4
	_desk_book_banner.add_theme_stylebox_override("panel", desk_book_style)
	stack.add_child(_desk_book_banner)

	var desk_book_row: HBoxContainer = HBoxContainer.new()
	desk_book_row.add_theme_constant_override("separation", 6)
	_desk_book_banner.add_child(desk_book_row)

	_desk_book_label = Label.new()
	_desk_book_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_desk_book_label.add_theme_font_size_override("font_size", 12)
	_desk_book_label.add_theme_color_override("font_color", Color(0.96, 0.89, 0.75, 1.0))
	desk_book_row.add_child(_desk_book_label)

	_desk_favorite_button = Button.new()
	_desk_favorite_button.name = "DeskFavoriteButton"
	_desk_favorite_button.text = "☆"
	_desk_favorite_button.custom_minimum_size = Vector2(30.0, 0.0)
	_desk_favorite_button.focus_mode = Control.FOCUS_NONE
	_desk_favorite_button.add_theme_font_size_override("font_size", 13)
	_desk_favorite_button.tooltip_text = "Marcar como favorito"
	_desk_favorite_button.pressed.connect(_on_desk_favorite_pressed)
	desk_book_row.add_child(_desk_favorite_button)
	set_desk_book_favorite(_desk_book_favorite)

	_desk_prev_button = Button.new()
	_desk_prev_button.text = "◀ Anterior"
	_desk_prev_button.focus_mode = Control.FOCUS_NONE
	_desk_prev_button.add_theme_font_size_override("font_size", 12)
	_desk_prev_button.pressed.connect(_on_desk_prev_pressed)
	desk_book_row.add_child(_desk_prev_button)

	_desk_next_button = Button.new()
	_desk_next_button.text = "Próxima ▶"
	_desk_next_button.focus_mode = Control.FOCUS_NONE
	_desk_next_button.add_theme_font_size_override("font_size", 12)
	_desk_next_button.pressed.connect(_on_desk_next_pressed)
	desk_book_row.add_child(_desk_next_button)

	_desk_reader_2d_button = Button.new()
	_desk_reader_2d_button.text = "Leitor 2D (Zoom)"
	_desk_reader_2d_button.focus_mode = Control.FOCUS_NONE
	_desk_reader_2d_button.add_theme_font_size_override("font_size", 12)
	_desk_reader_2d_button.pressed.connect(_on_desk_reader_2d_pressed)
	desk_book_row.add_child(_desk_reader_2d_button)

	_desk_close_book_button = Button.new()
	_desk_close_book_button.text = "Fechar livro"
	_desk_close_book_button.focus_mode = Control.FOCUS_NONE
	_desk_close_book_button.add_theme_font_size_override("font_size", 12)
	_desk_close_book_button.pressed.connect(_on_desk_close_book_pressed)
	desk_book_row.add_child(_desk_close_book_button)

	var bar_panel: PanelContainer = PanelContainer.new()
	bar_panel.name = "DeskBarPanel"
	var bar_style: StyleBoxFlat = StyleBoxFlat.new()
	bar_style.bg_color = Color(0.05, 0.055, 0.072, 0.88)
	bar_style.border_color = Color(0.24, 0.25, 0.28, 0.88)
	bar_style.set_border_width_all(1)
	bar_style.set_corner_radius_all(5)
	bar_style.content_margin_left = 10
	bar_style.content_margin_right = 10
	bar_style.content_margin_top = 6
	bar_style.content_margin_bottom = 6
	bar_panel.add_theme_stylebox_override("panel", bar_style)
	stack.add_child(bar_panel)

	var bar_content: VBoxContainer = VBoxContainer.new()
	bar_content.add_theme_constant_override("separation", 4)
	bar_panel.add_child(bar_content)

	var controls_row: HBoxContainer = HBoxContainer.new()
	controls_row.add_theme_constant_override("separation", 5)
	bar_content.add_child(controls_row)

	_raise_all_button = Button.new()
	_raise_all_button.text = "Erguer todas"
	_raise_all_button.focus_mode = Control.FOCUS_NONE
	_raise_all_button.pressed.connect(_on_raise_all_pressed)
	controls_row.add_child(_raise_all_button)

	_open_reader_button = Button.new()
	_open_reader_button.text = "Abrir"
	_open_reader_button.disabled = true
	_open_reader_button.focus_mode = Control.FOCUS_NONE
	_open_reader_button.pressed.connect(_on_open_reader_pressed)
	controls_row.add_child(_open_reader_button)

	_import_button = Button.new()
	_import_button.text = "Importar"
	_import_button.focus_mode = Control.FOCUS_NONE
	_import_button.pressed.connect(_on_import_pressed)
	controls_row.add_child(_import_button)

	_walk_mode_button = Button.new()
	_walk_mode_button.text = "Andar (Tab)"
	_walk_mode_button.focus_mode = Control.FOCUS_NONE
	_walk_mode_button.pressed.connect(_on_walk_mode_pressed)
	controls_row.add_child(_walk_mode_button)

	_desk_shortcut_button = Button.new()
	_desk_shortcut_button.text = "Mesa (R)"
	_desk_shortcut_button.focus_mode = Control.FOCUS_NONE
	_desk_shortcut_button.pressed.connect(_on_return_to_desk_pressed)
	controls_row.add_child(_desk_shortcut_button)

	_tag_selector = OptionButton.new()
	_tag_selector.custom_minimum_size = Vector2(110.0, 0.0)
	_tag_selector.focus_mode = Control.FOCUS_NONE
	controls_row.add_child(_tag_selector)

	_tag_input = LineEdit.new()
	_tag_input.placeholder_text = "#mecha"
	_tag_input.custom_minimum_size = Vector2(112.0, 0.0)
	_tag_input.text_submitted.connect(_on_tag_input_submitted)
	controls_row.add_child(_tag_input)

	_filter_button = Button.new()
	_filter_button.text = "Filtrar"
	_filter_button.focus_mode = Control.FOCUS_NONE
	_filter_button.pressed.connect(_on_filter_pressed)
	controls_row.add_child(_filter_button)

	_collapse_button = Button.new()
	_collapse_button.text = "Recolher"
	_collapse_button.focus_mode = Control.FOCUS_NONE
	_collapse_button.pressed.connect(_on_collapse_pressed)
	controls_row.add_child(_collapse_button)

	var status_row: HBoxContainer = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 6)
	bar_content.add_child(status_row)

	_status_label = Label.new()
	_status_label.text = "Origem: carregando... | Estantes: 0 | Itens: 0"
	_status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_status_label.custom_minimum_size = Vector2(260.0, 0.0)
	_status_label.clip_text = true
	_status_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_status_label.add_theme_font_size_override("font_size", 12)
	_status_label.add_theme_color_override("font_color", Color(0.74, 0.75, 0.78, 1.0))
	status_row.add_child(_status_label)

	_search_button = Button.new()
	_search_button.name = "SearchPaletteButton"
	_search_button.text = "Buscar"
	_search_button.tooltip_text = "Busca global (Ctrl+K)"
	_search_button.focus_mode = Control.FOCUS_NONE
	_search_button.add_theme_font_size_override("font_size", 12)
	_search_button.pressed.connect(_on_search_palette_pressed)
	status_row.add_child(_search_button)

	_manager_button = Button.new()
	_manager_button.name = "LibraryManagerButton"
	_manager_button.text = "Acervo"
	_manager_button.tooltip_text = "Gerenciar acervo (M)"
	_manager_button.focus_mode = Control.FOCUS_NONE
	_manager_button.add_theme_font_size_override("font_size", 12)
	_manager_button.pressed.connect(_on_library_manager_pressed)
	status_row.add_child(_manager_button)

	_settings_button = Button.new()
	_settings_button.name = "SettingsButton"
	_settings_button.text = "Config"
	_settings_button.tooltip_text = "Configurações (Esc)"
	_settings_button.focus_mode = Control.FOCUS_NONE
	_settings_button.add_theme_font_size_override("font_size", 12)
	_settings_button.pressed.connect(_on_settings_pressed)
	status_row.add_child(_settings_button)

	_help_button = Button.new()
	_help_button.name = "HelpButton"
	_help_button.text = "Ajuda"
	_help_button.tooltip_text = "Ajuda e atalhos (F1)"
	_help_button.focus_mode = Control.FOCUS_NONE
	_help_button.add_theme_font_size_override("font_size", 12)
	_help_button.pressed.connect(_on_help_pressed)
	status_row.add_child(_help_button)

	_events_button = Button.new()
	_events_button.text = "Eventos: ON"
	_events_button.focus_mode = Control.FOCUS_NONE
	_events_button.add_theme_font_size_override("font_size", 12)
	_events_button.pressed.connect(_on_events_toggle_pressed)
	status_row.add_child(_events_button)

	_audio_button = Button.new()
	_audio_button.text = "Som: ON"
	_audio_button.focus_mode = Control.FOCUS_NONE
	_audio_button.add_theme_font_size_override("font_size", 12)
	_audio_button.pressed.connect(_on_audio_mute_toggle_pressed)
	status_row.add_child(_audio_button)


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


func _on_filter_pressed() -> void:
	var typed: String = _tag_input.text.strip_edges()
	if not typed.is_empty():
		filter_tag_requested.emit(typed)
		return
	var selected_idx: int = _tag_selector.selected
	if selected_idx >= 0 and selected_idx < _tag_values.size():
		filter_tag_requested.emit(_tag_values[selected_idx])
		return
	filter_tag_requested.emit("")


func _on_tag_input_submitted(new_text: String) -> void:
	filter_tag_requested.emit(new_text)


func _on_collapse_pressed() -> void:
	collapse_requested.emit()