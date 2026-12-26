class_name TestLote25cUiPolish
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://test_lote25c_settings.cfg"
const TMP_READING_PATH: String = "user://test_lote25c_reading.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_desk_hud_q_badge_and_book_bar_polish", "callable": Callable(self, "test_desk_hud_q_badge_and_book_bar_polish")},
		{"name": "test_scene_q_key_and_badge_toggle_shelves_sync", "callable": Callable(self, "test_scene_q_key_and_badge_toggle_shelves_sync")},
		{"name": "test_command_palette_help_overlay_and_import_dialog_polish", "callable": Callable(self, "test_command_palette_help_overlay_and_import_dialog_polish")},
		{"name": "test_pause_menu_compact_fit_and_settings_scroll_reset", "callable": Callable(self, "test_pause_menu_compact_fit_and_settings_scroll_reset")},
		{"name": "test_library_manager_and_book_preview_formatting", "callable": Callable(self, "test_library_manager_and_book_preview_formatting")},
	]


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	if FileAccess.file_exists(fs_path):
		DirAccess.remove_absolute(fs_path)
	var bak_path: String = fs_path + CatalogRepository.BACKUP_SUFFIX
	if FileAccess.file_exists(bak_path):
		DirAccess.remove_absolute(bak_path)


func _make_key_event(keycode: Key, ctrl: bool = false) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.echo = false
	ev.keycode = keycode
	ev.ctrl_pressed = ctrl
	return ev


func _build_fixture_snapshot() -> CatalogSnapshot:
	var src_a: SourceRecord = SourceRecord.new(
		"src_l25c_alpha",
		"Caderno do Capacete",
		"pdf_doc",
		2026,
		"2026-04-10",
		"user://inexistente_l25c_alpha.pdf",
		2,
		"page",
		"#8C3B2B",
		"Estudos de ergonomia."
	)
	var src_b: SourceRecord = SourceRecord.new(
		"src_l25c_beta",
		"Notas Únicas",
		"text_file",
		2025,
		"2025-11-01",
		"user://inexistente_l25c_beta.txt",
		1,
		"file",
		"#4A6B5D",
		"Arquivo individual."
	)
	var anc_a1: AnchorRecord = AnchorRecord.new(
		"anc_l25c_a1",
		src_a.id,
		"file:Capacete Moto Touring.pdf#page=5",
		"Viseira Fotocromática",
		"2026-04-10",
		"Anotação de teste.",
		["capacete", "projeto"],
		{}
	)
	var anc_a2: AnchorRecord = AnchorRecord.new(
		"anc_l25c_a2",
		src_a.id,
		"file:Capacete Moto Touring.pdf#page=6",
		"Ventilação Frontal",
		"2026-04-11",
		"Fluxo de ar.",
		["capacete"],
		{}
	)
	var anc_b1: AnchorRecord = AnchorRecord.new(
		"anc_l25c_b1",
		src_b.id,
		"file:notas_unicas.txt",
		"Único Item",
		"2025-11-01",
		"Conteúdo único.",
		["nota"],
		{}
	)
	return CatalogSnapshot.new(
		"1.0.0",
		"l25c_fixture",
		"2026-12-26T00:00:00Z",
		[src_a, src_b],
		[anc_a1, anc_a2, anc_b1]
	)


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(TMP_SETTINGS_PATH, TMP_READING_PATH, false)
	scene._ready()
	if scene._hud != null:
		scene._hud._ready()
	if scene._reader_panel != null:
		scene._reader_panel._ready()
	if scene._import_panel != null:
		scene._import_panel._ready()
	if scene._library_manager != null:
		scene._library_manager._ready()
	if scene._command_palette != null:
		scene._command_palette._ready()
	if scene._settings_panel != null:
		scene._settings_panel._ready()
	if scene._help_overlay != null:
		scene._help_overlay._ready()
	if scene.get_pause_menu_panel() != null:
		scene.get_pause_menu_panel()._ready()
	if scene._recent_books_stack != null:
		scene._recent_books_stack._ready()
	if scene._atmosphere_overlay != null:
		scene._atmosphere_overlay._ready()
	if scene._audio_player != null:
		scene._audio_player._ready()
		scene._audio_player.flush_prewarm_sync()
	if scene._desk_book_rig != null:
		scene._desk_book_rig._ready()
	if scene._preview_panel != null:
		scene._preview_panel._ready()
	if scene._material_factory != null:
		var deadline_ms: int = Time.get_ticks_msec() + 5000
		while not scene._material_factory.is_prewarm_ready() and Time.get_ticks_msec() < deadline_ms:
			scene._material_factory.poll_prewarm_step(4)
			OS.delay_msec(5)
	return scene


func _dispose_scene_headless(scene: LibraryVoidScene) -> void:
	if scene == null:
		return
	if scene._audio_player != null and is_instance_valid(scene._audio_player):
		scene._audio_player._exit_tree()
	if scene._reader_panel != null and is_instance_valid(scene._reader_panel):
		scene._reader_panel._exit_tree()
	scene._exit_tree()
	scene.free()


func _collect_labels_text(node: Node, out_texts: PackedStringArray) -> void:
	if node is Label:
		out_texts.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_labels_text(child, out_texts)


func test_desk_hud_q_badge_and_book_bar_polish() -> bool:
	var hud: DeskHud = DeskHud.new()
	hud._ready()
	var ok: bool = true

	var toggle_count: Dictionary = {"count": 0}
	hud.shelf_toggle_requested.connect(func() -> void: toggle_count["count"] = int(toggle_count["count"]) + 1)

	if hud.are_shelves_raised():
		printerr("  DeskHud deveria iniciar com are_shelves_raised() == false.")
		ok = false
	if not hud.is_shelf_action_badge_visible():
		printerr("  Pílula [Q] deveria iniciar visível em gameplay.")
		ok = false
	if hud.get_shelf_action_text() != "[Q] Erguer estantes":
		printerr("  Texto inicial inesperado da pílula [Q]: '%s'." % hud.get_shelf_action_text())
		ok = false

	hud.set_shelves_raised(true)
	if not hud.are_shelves_raised() or hud.get_shelf_action_text() != "[Q] Recolher estantes":
		printerr("  set_shelves_raised(true) deveria exibir '[Q] Recolher estantes'.")
		ok = false

	hud._shelf_action_button.pressed.emit()
	if int(toggle_count["count"]) != 1:
		printerr("  Clique na pílula [Q] deveria emitir shelf_toggle_requested 1 vez.")
		ok = false

	hud.set_shelves_raised(false)
	if hud.are_shelves_raised() or hud.get_shelf_action_text() != "[Q] Erguer estantes":
		printerr("  set_shelves_raised(false) deveria restaurar '[Q] Erguer estantes'.")
		ok = false

	# Ocultação automática ao abrir livro na mesa + truncamento de título longo
	var long_title: String = "Um título extremamente longo de volume enciclopédico que não deve esticar a barra inferior em 1280x720"
	hud.set_desk_book_mode(true, long_title, "1 / 12", false, true, false)
	if hud.is_shelf_action_badge_visible():
		printerr("  Pílula [Q] deveria ocultar com livro aberto na mesa.")
		ok = false
	if not hud._desk_book_label.clip_text or hud._desk_book_label.text_overrun_behavior != TextServer.OVERRUN_TRIM_ELLIPSIS:
		printerr("  Título da barra do livro deveria usar clip_text + OVERRUN_TRIM_ELLIPSIS.")
		ok = false
	if hud._desk_book_label.custom_minimum_size.x > 320.0:
		printerr("  Largura mínima do título da barra deveria ser limitada (obtido %.1f)." % hud._desk_book_label.custom_minimum_size.x)
		ok = false
	if hud._desk_book_label.tooltip_text != long_title:
		printerr("  Tooltip do título deveria preservar o título completo.")
		ok = false

	# Contraste dos botões de navegação ‹ e ›
	var prev_col: Color = hud._desk_prev_button.get_theme_color("font_color")
	var next_col: Color = hud._desk_next_button.get_theme_color("font_color")
	var prev_style: StyleBox = hud._desk_prev_button.get_theme_stylebox("normal")
	if not (prev_style is StyleBoxFlat) or prev_col.a < 0.9 or next_col.a < 0.9:
		printerr("  Botões ‹ / › deveriam usar StyleBoxFlat e fonte marfim de alto contraste.")
		ok = false

	hud.set_desk_book_mode(false)
	if not hud.is_shelf_action_badge_visible():
		printerr("  Pílula [Q] deveria reaparecer ao fechar o livro da mesa.")
		ok = false

	hud.set_gameplay_hud_visible(false)
	if hud.is_shelf_action_badge_visible():
		printerr("  Pílula [Q] deveria ocultar quando set_gameplay_hud_visible(false).")
		ok = false

	hud.set_gameplay_hud_visible(true)
	if not hud.is_shelf_action_badge_visible():
		printerr("  Pílula [Q] deveria reaparecer quando set_gameplay_hud_visible(true).")
		ok = false

	hud.free()
	return ok


func test_scene_q_key_and_badge_toggle_shelves_sync() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	scene._snapshot = _build_fixture_snapshot()

	if scene._hud.are_shelves_raised():
		printerr("  Cena deveria iniciar com estantes recolhidas no HUD.")
		ok = false

	# Tecla Q sem estantes ergue todas e sincroniza HUD
	scene._unhandled_input(_make_key_event(KEY_Q))
	if not scene._has_raised_shelves() or not scene._hud.are_shelves_raised():
		printerr("  Pressionar Q sem estantes deveria erguer estantes e atualizar _hud.are_shelves_raised().")
		ok = false
	if scene._hud.get_shelf_action_text() != "[Q] Recolher estantes":
		printerr("  Pílula [Q] deveria atualizar para '[Q] Recolher estantes'.")
		ok = false

	# Com modal aberto, tecla Q não deve recolher estantes
	scene._on_open_settings_requested()
	scene._unhandled_input(_make_key_event(KEY_Q))
	if not scene._has_raised_shelves():
		printerr("  Tecla Q com modal aberto não deveria alterar estado das estantes.")
		ok = false
	scene._close_topmost_modal()

	# Tecla Q com estantes erguidas recolhe e sincroniza HUD
	scene._unhandled_input(_make_key_event(KEY_Q))
	if scene._has_raised_shelves() or scene._hud.are_shelves_raised():
		printerr("  Pressionar Q com estantes erguidas deveria recolhê-las e atualizar _hud.are_shelves_raised().")
		ok = false
	if scene._hud.get_shelf_action_text() != "[Q] Erguer estantes":
		printerr("  Pílula [Q] deveria voltar para '[Q] Erguer estantes'.")
		ok = false

	# Clique na pílula [Q] também alterna
	scene._hud._shelf_action_button.pressed.emit()
	if not scene._has_raised_shelves() or not scene._hud.are_shelves_raised():
		printerr("  Clique na pílula [Q] deveria erguer estantes.")
		ok = false
	scene._hud._shelf_action_button.pressed.emit()
	if scene._has_raised_shelves() or scene._hud.are_shelves_raised():
		printerr("  Segundo clique na pílula [Q] deveria recolher estantes.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok


func test_command_palette_help_overlay_and_import_dialog_polish() -> bool:
	var ok: bool = true

	# CommandPalettePanel
	var palette: CommandPalettePanel = CommandPalettePanel.new()
	palette._ready()
	var snap: CatalogSnapshot = _build_fixture_snapshot()
	palette.open_palette(snap, null)

	var sel_style: StyleBox = palette._result_list.get_theme_stylebox("selected")
	var sel_focus_style: StyleBox = palette._result_list.get_theme_stylebox("selected_focus")
	if not (sel_style is StyleBoxFlat) or not (sel_focus_style is StyleBoxFlat):
		printerr("  CommandPalettePanel deveria estilizar selected/selected_focus com StyleBoxFlat.")
		ok = false
	else:
		var flat: StyleBoxFlat = sel_style as StyleBoxFlat
		if not (flat.border_color.r > flat.border_color.b):
			printerr("  Estilo de seleção do CommandPalettePanel deveria usar paleta âmbar/latão.")
			ok = false

	var found_config: bool = false
	for i: int in range(palette._result_list.item_count):
		var row_text: String = palette._result_list.get_item_text(i)
		if row_text.contains("\n"):
			printerr("  Linha da ação rápida não deveria conter quebra de linha crua: '%s'." % row_text)
			ok = false
		if not row_text.contains("·") or not row_text.contains("—"):
			printerr("  Linha da ação rápida deveria conter separadores '·' e '—': '%s'." % row_text)
			ok = false
		if row_text.contains("/config"):
			found_config = true
			if row_text.contains("(Esc)"):
				printerr("  Linha '/config' não deveria mais mencionar '(Esc)': '%s'." % row_text)
				ok = false
	if not found_config:
		printerr("  Ação '/config' não encontrada na lista da CommandPalettePanel.")
		ok = false
	palette.free()

	# HelpOverlay
	var help: HelpOverlay = HelpOverlay.new()
	help._ready()
	var help_texts: PackedStringArray = PackedStringArray()
	_collect_labels_text(help, help_texts)
	var joined_help: String = "\n".join(help_texts)
	if not joined_help.contains("Erguer ou recolher estantes"):
		printerr("  HelpOverlay deveria listar o atalho Q ('Erguer ou recolher estantes').")
		ok = false
	if not joined_help.contains("Menu de Pausa"):
		printerr("  HelpOverlay deveria atualizar Esc para 'Menu de Pausa'.")
		ok = false
	if joined_help.contains("← / →") or joined_help.contains("PageUp / ←") or joined_help.contains("PageDown / →"):
		printerr("  HelpOverlay ainda contém setas finas '←' ou '→'.")
		ok = false
	if not joined_help.contains("Esq / Dir"):
		printerr("  HelpOverlay deveria exibir 'Esq / Dir'.")
		ok = false
	help.free()

	# ImportDialogPanel
	var dialog: ImportDialogPanel = ImportDialogPanel.new()
	dialog._ready()
	dialog.open_dialog()
	var dialog_texts: PackedStringArray = PackedStringArray()
	_collect_labels_text(dialog, dialog_texts)
	var joined_dialog: String = "\n".join(dialog_texts)
	if joined_dialog.contains("Fases 1 e 2") or dialog._feedback_box.text.contains("Fase 1") or dialog._feedback_box.text.contains("Fase 2"):
		printerr("  ImportDialogPanel ainda exibe jargão de fases de desenvolvimento.")
		ok = false
	if not is_equal_approx(dialog.anchor_right, 1.0) or not is_equal_approx(dialog.anchor_bottom, 1.0):
		printerr("  ImportDialogPanel deveria preencher a viewport inteira.")
		ok = false
	var center_node: Control = dialog.find_child("ImportCenterContainer", true, false) as Control
	if center_node == null or not (center_node is CenterContainer) or not is_equal_approx(center_node.anchor_right, 1.0):
		printerr("  ImportDialogPanel deveria centralizar o modal com ImportCenterContainer full-rect.")
		ok = false
	dialog.free()

	return ok


func test_pause_menu_compact_fit_and_settings_scroll_reset() -> bool:
	var ok: bool = true

	# PauseMenuPanel
	var menu: PauseMenuPanel = PauseMenuPanel.new()
	menu._ready()
	menu.set_catalog_summary("user://library.json", 1, 1)
	if menu.get_catalog_display_summary_text() != "1 estante · 1 item":
		printerr("  Singular incorreto no resumo exibido: '%s'." % menu.get_catalog_display_summary_text())
		ok = false
	if menu._summary_label.text.contains("user://"):
		printerr("  Label visível do PauseMenuPanel não deveria exibir caminho interno user://.")
		ok = false
	if not menu.get_catalog_summary_text().contains("user://library.json"):
		printerr("  get_catalog_summary_text() deveria preservar compatibilidade com origin_label.")
		ok = false

	menu.set_catalog_summary("user://library.json", 5, 149)
	if menu.get_catalog_display_summary_text() != "5 estantes · 149 itens":
		printerr("  Plural incorreto no resumo exibido: '%s'." % menu.get_catalog_display_summary_text())
		ok = false

	var min_size: Vector2 = menu._content_vbox.get_combined_minimum_size()
	if min_size.y > 648.0:
		printerr("  PauseMenuPanel excede altura útil de 1280x720 (min_y=%.1f > 648.0)." % min_size.y)
		ok = false
	menu.free()

	# SettingsPanel
	var settings_panel: SettingsPanel = SettingsPanel.new()
	settings_panel._ready()
	settings_panel._scroll_container.scroll_vertical = 180
	var user_settings: UserSettings = UserSettings.new()
	settings_panel.open_settings(user_settings)
	if settings_panel.get_scroll_vertical() != 0:
		printerr("  open_settings() deveria resetar scroll_vertical para 0 (obtido %d)." % settings_panel.get_scroll_vertical())
		ok = false

	var checkboxes: Array[CheckBox] = [
		settings_panel._footsteps_checkbox,
		settings_panel._invert_y_checkbox,
		settings_panel._headbob_checkbox,
	]
	for cb: CheckBox in checkboxes:
		if cb == null:
			ok = false
			continue
		if cb.alignment != HORIZONTAL_ALIGNMENT_LEFT:
			printerr("  CheckBox '%s' deveria ter alinhamento à esquerda." % cb.name)
			ok = false
		if not cb.has_theme_icon_override("unchecked") or not cb.has_theme_icon_override("checked"):
			printerr("  CheckBox '%s' deveria definir ícones visíveis checked/unchecked." % cb.name)
			ok = false

	settings_panel.free()
	return ok


func test_library_manager_and_book_preview_formatting() -> bool:
	var ok: bool = true

	# LibraryManagerPanel
	if (
		LibraryManagerPanel.format_source_type_label("pdf_doc") != "PDF"
		or LibraryManagerPanel.format_source_type_label("docx_doc") != "DOCX"
		or LibraryManagerPanel.format_source_type_label("xlsx_doc") != "Planilha"
		or LibraryManagerPanel.format_source_type_label("pptx_doc") != "Apresentação"
		or LibraryManagerPanel.format_source_type_label("image_folder") != "Pasta de Imagens"
		or LibraryManagerPanel.format_source_type_label("image_file") != "Imagem"
		or LibraryManagerPanel.format_source_type_label("notebook_scan") != "Caderno"
		or LibraryManagerPanel.format_source_type_label("notion_table") != "Notion"
		or LibraryManagerPanel.format_source_type_label("notion_zip") != "Notion"
		or LibraryManagerPanel.format_source_type_label("text_file") != "Texto"
		or LibraryManagerPanel.format_source_type_label("csv_table") != "CSV"
		or LibraryManagerPanel.format_source_type_label("folder_shelf") != "Estante"
	):
		printerr("  format_source_type_label() retornou mapeamento divergente.")
		ok = false

	var snap: CatalogSnapshot = _build_fixture_snapshot()
	var postit_mut: AnchorMutationResult = CatalogEditor.create_postit(
		snap,
		"src_l25c_beta",
		"file:notas_unicas.txt",
		"Único post-it",
		["nota"],
		"yellow",
		0.5,
		0.5
	)
	if not postit_mut.ok or postit_mut.snapshot == null:
		printerr("  Falha ao criar post-it de fixture.")
		return false

	var mgr: LibraryManagerPanel = LibraryManagerPanel.new()
	mgr._ready()
	mgr.open_manager(postit_mut.snapshot)
	if not (mgr._source_list.get_theme_stylebox("selected") is StyleBoxFlat):
		printerr("  LibraryManagerPanel deveria aplicar StyleBoxFlat na seleção do ItemList.")
		ok = false

	var row_beta: String = mgr._source_list.get_item_text(1)
	if not row_beta.contains("Texto") or not row_beta.contains("1 item") or not row_beta.contains("1 post-it"):
		printerr("  Singular/tipo incorreto na lista do LibraryManagerPanel: '%s'." % row_beta)
		ok = false
	var row_alpha: String = mgr._source_list.get_item_text(0)
	if not row_alpha.contains("PDF") or not row_alpha.contains("2 itens") or not row_alpha.contains("0 post-its"):
		printerr("  Plural/tipo incorreto na lista do LibraryManagerPanel: '%s'." % row_alpha)
		ok = false
	mgr.free()

	# BookPreviewPanel
	var formatted_pdf: String = BookPreviewPanel.format_display_subtitle("Capacete · file:Capacete Moto Touring.pdf#page=5")
	if formatted_pdf != "Capacete · Página 5":
		printerr("  format_display_subtitle PDF divergente: '%s'." % formatted_pdf)
		ok = false
	var formatted_page: String = BookPreviewPanel.format_display_subtitle("Caderno · page:12")
	if formatted_page != "Caderno · Página 12":
		printerr("  format_display_subtitle page divergente: '%s'." % formatted_page)
		ok = false
	var formatted_file: String = BookPreviewPanel.format_display_subtitle("Pasta · file:sub/pasta/rascunho.png")
	if formatted_file != "Pasta · rascunho.png":
		printerr("  format_display_subtitle file divergente: '%s'." % formatted_file)
		ok = false

	var src: SourceRecord = snap.get_source("src_l25c_alpha")
	var anc: AnchorRecord = snap.anchors[0]
	var item: ShelfItem = ShelfItem.new(anc, src, src.id, anc.locator, anc.title, src.get_spine_color())
	var raw_data: Dictionary = BookPreviewPanel.build_preview_data(item, 0, 2)
	if str(raw_data.get("locator", "")) != anc.locator:
		printerr("  build_preview_data() não deveria alterar o campo 'locator'.")
		ok = false

	var preview: BookPreviewPanel = BookPreviewPanel.new()
	preview._ready()
	preview.show_preview(item, 0, 2)
	if preview._source_locator_label.text != "Caderno do Capacete · Página 5":
		printerr("  Exibição de subtítulo no BookPreviewPanel divergente: '%s'." % preview._source_locator_label.text)
		ok = false
	preview.free()

	return ok
