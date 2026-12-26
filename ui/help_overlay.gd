class_name HelpOverlay
extends Control

signal closed()

var _close_button: Button = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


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


func _add_shortcut_section(parent: HBoxContainer, heading: String, rows: Array[Array]) -> void:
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
	title.text = heading
	title.add_theme_font_size_override("font_size", 15)
	title.add_theme_color_override("font_color", Color(0.95, 0.84, 0.62, 1.0))
	col.add_child(title)

	var sep: HSeparator = HSeparator.new()
	col.add_child(sep)

	for row_data: Array in rows:
		var line: HBoxContainer = HBoxContainer.new()
		line.add_theme_constant_override("separation", 8)
		col.add_child(line)

		var key_lbl: Label = Label.new()
		key_lbl.text = str(row_data[0])
		key_lbl.custom_minimum_size = Vector2(118.0, 0.0)
		key_lbl.add_theme_font_size_override("font_size", 12)
		key_lbl.add_theme_color_override("font_color", Color(1.0, 0.89, 0.64, 1.0))
		line.add_child(key_lbl)

		var desc_lbl: Label = Label.new()
		desc_lbl.text = str(row_data[1])
		desc_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		desc_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		desc_lbl.add_theme_font_size_override("font_size", 12)
		desc_lbl.add_theme_color_override("font_color", Color(0.90, 0.85, 0.77, 1.0))
		line.add_child(desc_lbl)


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.028, 0.022, 0.018, 0.80)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "HelpMainPanel"
	main_panel.custom_minimum_size = Vector2(880.0, 500.0)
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

	var title_lbl: Label = Label.new()
	title_lbl.text = "Ajuda e Atalhos (F1)"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 18)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.89, 0.80, 1.0))
	top_bar.add_child(title_lbl)

	_close_button = Button.new()
	_close_button.text = "Fechar (Esc / F1)"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_help)
	top_bar.add_child(_close_button)

	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 12)
	root_vbox.add_child(columns)

	_add_shortcut_section(columns, "Exploração 3D", [
		["WASD", "Caminhar pelo vazio"],
		["Tab", "Alternar modo olhar / cursor"],
		["Botão Dir.", "Girar câmera (cursor) / Zoom (andar)"],
		["Scroll / Z", "Zoom óptico gradual ou segurar"],
		["Clique / E", "Pegar livro, pousar ou interagir"],
		["Q", "Erguer ou recolher estantes"],
		["R", "Voltar rapidamente à mesa"],
		["Ctrl+K", "Busca global e ações rápidas"],
		["M", "Gerenciar acervo"],
		["Esc", "Fechar modal / Menu de Pausa"],
		["F1", "Mostrar ou ocultar esta ajuda"],
	])

	_add_shortcut_section(columns, "Mesa de Leitura", [
		["L", "Acender / apagar abajur"],
		["T", "Puxar / recuar atril"],
		["Arrastar bloquinho", "Reposicionar post-its na mesa"],
		["Clique páginas", "Virar folha (esq. / dir.)"],
		["Esq / Dir", "Folhear páginas no livro 3D"],
		["Abas post-it", "Saltar direto à página marcada"],
		["Centro / vinco", "Abrir livro no Leitor 2D"],
		["Blocos de cor", "Armar post-it e abrir leitor"],
		["Pilha recentes", "Reabrir últimos livros lidos"],
	])

	_add_shortcut_section(columns, "Leitor 2D", [
		["PageUp / Esq", "Página anterior"],
		["PageDown / Dir", "Próxima página"],
		["+ / -", "Aumentar ou reduzir zoom (imagem)"],
		["F", "Alternar modo foco"],
		["Esc", "Cancelar arrasto / fechar leitor"],
	])

	var footer: Label = Label.new()
	footer.text = "Dica: na busca Ctrl+K, digite '/' para listar comandos rápidos ou '#tag' para filtrar âncoras."
	footer.add_theme_font_size_override("font_size", 12)
	footer.add_theme_color_override("font_color", Color(0.75, 0.67, 0.56, 1.0))
	root_vbox.add_child(footer)
