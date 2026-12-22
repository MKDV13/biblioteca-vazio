class_name DeskHud
extends CanvasLayer

signal raise_all_requested
signal filter_tag_requested(raw_tag: String)
signal collapse_requested

var _error_banner: PanelContainer = null
var _error_label: Label = null
var _raise_all_button: Button = null
var _tag_selector: OptionButton = null
var _tag_input: LineEdit = null
var _filter_button: Button = null
var _collapse_button: Button = null
var _status_label: Label = null
var _tag_values: Array[String] = []


func _ready() -> void:
	_build_ui()


func set_available_tags(tags: Array[String]) -> void:
	_tag_values = tags.duplicate()
	if _tag_selector == null:
		return
	_tag_selector.clear()
	if _tag_values.is_empty():
		_tag_selector.add_item("(sem tags)")
		_tag_selector.disabled = true
		return
	for tag: String in _tag_values:
		_tag_selector.add_item("#" + tag)
	_tag_selector.selected = 0
	_tag_selector.disabled = false


func set_status(origin_label: String, shelf_count: int, item_count: int, detail: String = "") -> void:
	if _status_label == null:
		return
	var base_text: String = "Origem: %s | Estantes: %d | Itens: %d" % [origin_label, shelf_count, item_count]
	if not detail.is_empty():
		base_text += " | %s" % detail
	_status_label.text = base_text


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
	if _raise_all_button != null:
		_raise_all_button.disabled = not enabled
	if _tag_selector != null:
		_tag_selector.disabled = (not enabled) or _tag_values.is_empty()
	if _tag_input != null:
		_tag_input.editable = enabled
	if _filter_button != null:
		_filter_button.disabled = not enabled
	if _collapse_button != null:
		_collapse_button.disabled = not enabled


func _build_ui() -> void:
	var root_margin: MarginContainer = MarginContainer.new()
	root_margin.name = "HudMargin"
	root_margin.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	root_margin.offset_top = -132.0
	root_margin.add_theme_constant_override("margin_left", 16)
	root_margin.add_theme_constant_override("margin_right", 16)
	root_margin.add_theme_constant_override("margin_bottom", 14)
	add_child(root_margin)

	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 8)
	root_margin.add_child(stack)

	# Faixa explícita de erro (visível apenas quando CatalogLoadResult.ok == false)
	_error_banner = PanelContainer.new()
	_error_banner.name = "ErrorBanner"
	_error_banner.visible = false
	var error_style: StyleBoxFlat = StyleBoxFlat.new()
	error_style.bg_color = Color(0.38, 0.11, 0.11, 0.94)
	error_style.border_color = Color(0.85, 0.32, 0.32, 1.0)
	error_style.set_border_width_all(1)
	error_style.set_corner_radius_all(4)
	error_style.content_margin_left = 12
	error_style.content_margin_right = 12
	error_style.content_margin_top = 6
	error_style.content_margin_bottom = 6
	_error_banner.add_theme_stylebox_override("panel", error_style)
	stack.add_child(_error_banner)

	_error_label = Label.new()
	_error_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_error_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.90, 1.0))
	_error_banner.add_child(_error_label)

	# Painel inferior principal
	var bar_panel: PanelContainer = PanelContainer.new()
	bar_panel.name = "DeskBarPanel"
	var bar_style: StyleBoxFlat = StyleBoxFlat.new()
	bar_style.bg_color = Color(0.06, 0.07, 0.10, 0.88)
	bar_style.border_color = Color(0.24, 0.26, 0.32, 0.9)
	bar_style.set_border_width_all(1)
	bar_style.set_corner_radius_all(6)
	bar_style.content_margin_left = 12
	bar_style.content_margin_right = 12
	bar_style.content_margin_top = 10
	bar_style.content_margin_bottom = 10
	bar_panel.add_theme_stylebox_override("panel", bar_style)
	stack.add_child(bar_panel)

	var bar_content: VBoxContainer = VBoxContainer.new()
	bar_content.add_theme_constant_override("separation", 8)
	bar_panel.add_child(bar_content)

	var controls_row: HBoxContainer = HBoxContainer.new()
	controls_row.add_theme_constant_override("separation", 8)
	bar_content.add_child(controls_row)

	_raise_all_button = Button.new()
	_raise_all_button.text = "Erguer todas"
	_raise_all_button.pressed.connect(_on_raise_all_pressed)
	controls_row.add_child(_raise_all_button)

	_tag_selector = OptionButton.new()
	_tag_selector.custom_minimum_size = Vector2(170.0, 0.0)
	controls_row.add_child(_tag_selector)

	_tag_input = LineEdit.new()
	_tag_input.placeholder_text = "Tag rápida (ex: #mecha)"
	_tag_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_tag_input.text_submitted.connect(_on_tag_input_submitted)
	controls_row.add_child(_tag_input)

	_filter_button = Button.new()
	_filter_button.text = "Filtrar por tag"
	_filter_button.pressed.connect(_on_filter_pressed)
	controls_row.add_child(_filter_button)

	_collapse_button = Button.new()
	_collapse_button.text = "Recolher"
	_collapse_button.pressed.connect(_on_collapse_pressed)
	controls_row.add_child(_collapse_button)

	_status_label = Label.new()
	_status_label.text = "Origem: carregando... | Estantes: 0 | Itens: 0"
	_status_label.add_theme_color_override("font_color", Color(0.76, 0.78, 0.84, 1.0))
	bar_content.add_child(_status_label)


func _on_raise_all_pressed() -> void:
	raise_all_requested.emit()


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