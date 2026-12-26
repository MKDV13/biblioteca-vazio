class_name TestLote25bGameHudAndPauseMenu
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://test_lote25b_settings.cfg"
const TMP_READING_PATH: String = "user://test_lote25b_reading.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_pause_menu_panel_isolated_state_and_signals", "callable": Callable(self, "test_pause_menu_panel_isolated_state_and_signals")},
		{"name": "test_desk_hud_minimalist_and_backwards_compat", "callable": Callable(self, "test_desk_hud_minimalist_and_backwards_compat")},
		{"name": "test_book_preview_panel_warm_style_and_lifecycle", "callable": Callable(self, "test_book_preview_panel_warm_style_and_lifecycle")},
		{"name": "test_scene_esc_flow_with_pause_menu_and_modals", "callable": Callable(self, "test_scene_esc_flow_with_pause_menu_and_modals")},
		{"name": "test_scene_pause_menu_sync_modal_exclusivity_and_clean_boot", "callable": Callable(self, "test_scene_pause_menu_sync_modal_exclusivity_and_clean_boot")},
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
		"src_l25b_alpha",
		"Caderno das Cinzas",
		"notebook_scan",
		2024,
		"2024-05-12",
		"user://inexistente_l25b_alpha",
		2,
		"page",
		"#8C3B2B",
		"Notas sobre iluminação quente."
	)
	var src_b: SourceRecord = SourceRecord.new(
		"src_l25b_beta",
		"Diário de Cartografia",
		"pdf_doc",
		2026,
		"2026-02-01",
		"user://inexistente_l25b_beta.pdf",
		1,
		"page",
		"#4A6B5D",
		"Mapas antigos."
	)
	var anc_a1: AnchorRecord = AnchorRecord.new(
		"anc_l25b_a1",
		src_a.id,
		"page:1",
		"Luminária",
		"2024-05-12",
		"Estudo de sombra longa.",
		["luz", "mesa"],
		{}
	)
	var anc_a2: AnchorRecord = AnchorRecord.new(
		"anc_l25b_a2",
		src_a.id,
		"page:2",
		"Estante Alta",
		"2024-05-13",
		"Madeira escura e latão.",
		["madeira"],
		{}
	)
	var anc_b1: AnchorRecord = AnchorRecord.new(
		"anc_l25b_b1",
		src_b.id,
		"page:1",
		"Bússola",
		"2026-02-01",
		"Rosa dos ventos em ouro velho.",
		["mapa", "latão"],
		{}
	)
	return CatalogSnapshot.new(
		"1.0.0",
		"l25b_fixture",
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


func test_pause_menu_panel_isolated_state_and_signals() -> bool:
	var menu: PauseMenuPanel = PauseMenuPanel.new()
	menu._ready()

	var ok: bool = true
	if menu.is_menu_open():
		printerr("  PauseMenuPanel deveria iniciar fechado.")
		ok = false

	var events: Dictionary = {
		"resume": 0,
		"raise_all": 0,
		"collapse": 0,
		"filter_tag": "",
		"search": 0,
		"settings": 0,
		"quit": 0,
		"vol_count": 0,
		"vol_last": -1.0,
		"events_toggle": 0,
		"audio_mute": 0,
	}
	menu.resume_requested.connect(func() -> void: events["resume"] = int(events["resume"]) + 1)
	menu.raise_all_requested.connect(func() -> void: events["raise_all"] = int(events["raise_all"]) + 1)
	menu.collapse_requested.connect(func() -> void: events["collapse"] = int(events["collapse"]) + 1)
	menu.filter_tag_requested.connect(func(raw: String) -> void: events["filter_tag"] = raw)
	menu.search_palette_requested.connect(func() -> void: events["search"] = int(events["search"]) + 1)
	menu.settings_requested.connect(func() -> void: events["settings"] = int(events["settings"]) + 1)
	menu.quit_requested.connect(func() -> void: events["quit"] = int(events["quit"]) + 1)
	menu.events_toggle_requested.connect(func() -> void: events["events_toggle"] = int(events["events_toggle"]) + 1)
	menu.audio_mute_toggle_requested.connect(func() -> void: events["audio_mute"] = int(events["audio_mute"]) + 1)
	menu.master_volume_changed.connect(
		func(v: float) -> void:
			events["vol_count"] = int(events["vol_count"]) + 1
			events["vol_last"] = v
	)

	menu.open_menu()
	if not menu.is_menu_open():
		printerr("  open_menu() deveria tornar is_menu_open() == true.")
		ok = false

	menu.set_catalog_summary("user://library.json", 5, 149)
	if menu.get_catalog_summary_text() != "5 estantes · 149 itens · user://library.json":
		printerr("  Resumo do acervo divergente: '%s'" % menu.get_catalog_summary_text())
		ok = false

	menu.set_available_tags(["mecha", "sonho"])
	menu.set_has_active_shelves(true)
	menu.set_events_enabled(false)
	menu.set_audio_muted(true)
	menu.set_master_volume(0.65)
	if int(events["vol_count"]) != 0:
		printerr("  set_master_volume() não deveria emitir master_volume_changed.")
		ok = false
	if absf(menu.get_master_volume() - 0.65) > 0.01:
		printerr("  get_master_volume() divergente: %.3f" % menu.get_master_volume())
		ok = false

	if menu._events_button.text != "Eventos: OFF" or menu._audio_button.text != "Som: OFF":
		printerr("  Toggles de rodapé não refletiram estado OFF.")
		ok = false

	menu._on_resume_pressed()
	menu.open_menu()
	menu._on_raise_all_pressed()
	menu._on_collapse_pressed()
	menu._on_filter_pressed()
	menu._on_search_pressed()
	menu._on_settings_pressed()
	menu._on_quit_pressed()
	menu._on_events_toggle_pressed()
	menu._on_audio_mute_pressed()
	menu._on_volume_slider_changed(35.0)

	if (
		int(events["resume"]) != 1
		or int(events["raise_all"]) != 1
		or int(events["collapse"]) != 1
		or str(events["filter_tag"]) != "mecha"
		or int(events["search"]) != 1
		or int(events["settings"]) != 1
		or int(events["quit"]) != 1
		or int(events["events_toggle"]) != 1
		or int(events["audio_mute"]) != 1
		or int(events["vol_count"]) != 1
		or absf(float(events["vol_last"]) - 0.35) > 0.01
	):
		printerr("  Nem todos os sinais do PauseMenuPanel foram emitidos corretamente: %s" % str(events))
		ok = false

	# Navegação teclado ↑/↓ + Enter + ESC
	menu.open_menu()
	menu._unhandled_key_input(_make_key_event(KEY_DOWN)) # índice 1 = Erguer Estantes
	menu._unhandled_key_input(_make_key_event(KEY_ENTER))
	if int(events["raise_all"]) != 2:
		printerr("  KEY_DOWN + KEY_ENTER deveria acionar raise_all_requested.")
		ok = false

	menu._unhandled_key_input(_make_key_event(KEY_UP)) # índice 0 = Continuar
	menu._unhandled_key_input(_make_key_event(KEY_ESCAPE))
	if menu.is_menu_open() or int(events["resume"]) != 2:
		printerr("  KEY_ESCAPE deveria fechar PauseMenuPanel e emitir resume_requested.")
		ok = false

	menu.free()
	return ok


func test_desk_hud_minimalist_and_backwards_compat() -> bool:
	var hud: DeskHud = DeskHud.new()
	hud._ready()

	var ok: bool = true
	# Em repouso: tudo limpo, sem barras de debug
	if hud.is_desk_bar_visible() or hud.is_carried_badge_visible() or hud.is_hint_visible():
		printerr("  DeskHud em repouso deveria ocultar barra da mesa, badge carregado e dica.")
		ok = false
	if hud.find_child("DeskBarPanel", true, false) != null:
		printerr("  DeskBarPanel de debug não deveria mais existir no DeskHud.")
		ok = false

	# Walk mode e retículo
	hud.set_walk_mode_captured(true)
	if not hud._crosshair_container.visible or not hud._key_guide_label.text.contains("Tab Cursor"):
		printerr("  set_walk_mode_captured(true) deveria exibir retículo e guia 'Tab Cursor'.")
		ok = false
	hud.set_walk_mode_captured(false)
	if hud._crosshair_container.visible or not hud._key_guide_label.text.contains("Tab Andar"):
		printerr("  set_walk_mode_captured(false) deveria ocultar retículo e mostrar 'Tab Andar'.")
		ok = false

	# Barra única de leitura na mesa + favorito
	hud.set_desk_book_mode(true, "Caderno de Teste", "2 / 7", true, true, false)
	if not hud.is_desk_bar_visible():
		printerr("  is_desk_bar_visible() deveria ser true após set_desk_book_mode(true, ...).")
		ok = false
	hud.set_desk_book_favorite(true)
	if hud._desk_favorite_button.text != "★":
		printerr("  Favorito ativo deveria exibir '★'.")
		ok = false
	hud.set_desk_book_favorite(false)
	if hud._desk_favorite_button.text != "☆":
		printerr("  Favorito inativo deveria exibir '☆'.")
		ok = false
	hud.set_desk_book_mode(false)
	if hud.is_desk_bar_visible():
		printerr("  is_desk_bar_visible() deveria ser false após fechar livro.")
		ok = false

	# Badge de livro carregado
	hud.set_carried_book("Atlas Antigo")
	if not hud.is_carried_badge_visible() or not hud._carry_label.text.contains("Atlas Antigo"):
		printerr("  Badge de livro carregado não exibiu título esperado.")
		ok = false
	hud.set_carried_book("")
	if hud.is_carried_badge_visible():
		printerr("  Badge de livro carregado deveria ocultar quando vazio.")
		ok = false

	# Dica contextual + anel do retículo
	hud.set_interaction_hint("Clique: pegar livro")
	if not hud.is_hint_visible() or not hud._crosshair_ring.visible:
		printerr("  set_interaction_hint deveria exibir pílula e anel do retículo.")
		ok = false
	hud.set_interaction_hint("")
	if hud.is_hint_visible() or hud._crosshair_ring.visible:
		printerr("  set_interaction_hint('') deveria ocultar pílula e anel.")
		ok = false

	# Visibilidade global do HUD de gameplay
	hud.set_carried_book("Livro X")
	hud.set_gameplay_hud_visible(false)
	if hud.is_gameplay_hud_visible() or hud.is_carried_badge_visible():
		printerr("  set_gameplay_hud_visible(false) deveria ocultar elementos de gameplay.")
		ok = false
	hud.set_gameplay_hud_visible(true)
	if not hud.is_gameplay_hud_visible() or not hud.is_carried_badge_visible():
		printerr("  set_gameplay_hud_visible(true) deveria restaurar elementos de gameplay.")
		ok = false

	# Erro e toast transitório
	hud.show_error("Erro de teste")
	if not hud._error_banner.visible:
		printerr("  show_error() deveria exibir ErrorBanner.")
		ok = false
	hud.clear_error()
	if hud._error_banner.visible:
		printerr("  clear_error() deveria ocultar ErrorBanner.")
		ok = false

	hud.set_status("user://library.json", 2, 10, "Estantes erguidas")
	if not hud._toast_banner.visible or hud._toast_label.text != "Estantes erguidas":
		printerr("  set_status com detail deveria exibir toast transitório.")
		ok = false

	hud.free()
	return ok


func test_book_preview_panel_warm_style_and_lifecycle() -> bool:
	var preview: BookPreviewPanel = BookPreviewPanel.new()
	preview._ready()

	var ok: bool = true
	var src: SourceRecord = SourceRecord.new(
		"src_prev_warm",
		"Caderno Quente",
		"notebook_scan",
		2026,
		"2026-12-26",
		"user://fake_warm",
		2,
		"page",
		"#8C3B2B",
		""
	)
	var anc: AnchorRecord = AnchorRecord.new(
		"anc_prev_warm",
		src.id,
		"page:1",
		"Estudo em Latão",
		"2026-12-26",
		"Observação de contraste e sombra quente.",
		["arte", "latao"],
		{}
	)
	var item: ShelfItem = ShelfItem.new(anc, src, src.id, anc.locator, anc.title, src.get_spine_color())

	preview.show_preview(item, 0, 2)
	if not preview.visible:
		printerr("  show_preview() deveria tornar BookPreviewPanel visível.")
		ok = false

	var card_style: StyleBox = preview._panel.get_theme_stylebox("panel")
	if not (card_style is StyleBoxFlat):
		printerr("  PreviewCard deveria usar StyleBoxFlat.")
		ok = false
	else:
		var flat: StyleBoxFlat = card_style as StyleBoxFlat
		# Obsidiana quente: R > B
		if not (flat.bg_color.r > flat.bg_color.b and flat.border_color.r > flat.border_color.b):
			printerr("  Paleta do BookPreviewPanel deveria ser quente (obsidiana/latão).")
			ok = false

	var title_font: Font = preview._title_label.get_theme_font("font")
	if not (title_font is SystemFont):
		printerr("  Título do BookPreviewPanel deveria usar SystemFont serifada.")
		ok = false

	if preview.find_child("TopAccentBar", true, false) == null:
		printerr("  BookPreviewPanel deveria ter TopAccentBar dourado.")
		ok = false

	preview.hide_preview(true)
	if preview.visible:
		printerr("  hide_preview(true) deveria ocultar BookPreviewPanel.")
		ok = false

	preview.free()
	return ok


func test_scene_esc_flow_with_pause_menu_and_modals() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var pause_menu: PauseMenuPanel = scene.get_pause_menu_panel()
	if pause_menu == null:
		printerr("  get_pause_menu_panel() retornou null.")
		_dispose_scene_headless(scene)
		return false

	# Sem modal aberto: ESC abre PauseMenuPanel e oculta HUD
	scene._unhandled_input(_make_key_event(KEY_ESCAPE))
	if not pause_menu.visible or not scene._is_modal_open():
		printerr("  ESC livre deveria abrir PauseMenuPanel e ativar _is_modal_open().")
		ok = false
	if scene._hud.is_gameplay_hud_visible():
		printerr("  HUD de gameplay deveria ocultar enquanto PauseMenuPanel estiver aberto.")
		ok = false

	# Novo ESC fecha PauseMenuPanel e restaura HUD
	scene._unhandled_input(_make_key_event(KEY_ESCAPE))
	if pause_menu.visible or scene._is_modal_open():
		printerr("  Segundo ESC deveria fechar PauseMenuPanel.")
		ok = false
	if not scene._hud.is_gameplay_hud_visible():
		printerr("  HUD de gameplay deveria reaparecer ao fechar PauseMenuPanel.")
		ok = false

	# Com SettingsPanel aberto: ESC fecha apenas SettingsPanel sem abrir PauseMenuPanel
	scene._on_open_settings_requested()
	if not scene._settings_panel.visible:
		printerr("  SettingsPanel deveria estar aberto.")
		ok = false
	scene._unhandled_input(_make_key_event(KEY_ESCAPE))
	if scene._settings_panel.visible or pause_menu.visible or scene._is_modal_open():
		printerr("  ESC com SettingsPanel aberto deveria fechar apenas SettingsPanel sem abrir PauseMenuPanel.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok


func test_scene_pause_menu_sync_modal_exclusivity_and_clean_boot() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var fixture: CatalogSnapshot = _build_fixture_snapshot()
	scene._snapshot = fixture
	scene._origin_label = "user://library.json"
	scene._sync_pause_menu_state()

	var pause_menu: PauseMenuPanel = scene.get_pause_menu_panel()
	if pause_menu == null:
		printerr("  PauseMenuPanel ausente na LibraryVoidScene.")
		_dispose_scene_headless(scene)
		return false

	# Resumo do acervo sincronizado
	var summary: String = pause_menu.get_catalog_summary_text()
	if not summary.contains("2 estantes") or not summary.contains("3 itens") or not summary.contains("user://library.json"):
		printerr("  Resumo sincronizado divergente no PauseMenuPanel: '%s'" % summary)
		ok = false

	# Volume do PauseMenuPanel propaga para VoidAudioPlayer e UserSettings
	scene._on_master_volume_changed(0.42)
	if absf(scene._audio_player.get_master_volume() - 0.42) > 0.01:
		printerr("  _on_master_volume_changed não atualizou VoidAudioPlayer.")
		ok = false
	if absf(scene.get_user_settings().master_volume - 0.42) > 0.01:
		printerr("  _on_master_volume_changed não atualizou UserSettings.")
		ok = false
	if absf(pause_menu.get_master_volume() - 0.42) > 0.01:
		printerr("  _on_master_volume_changed não sincronizou PauseMenuPanel.")
		ok = false

	# Exclusividade modal: Configurações fecha PauseMenuPanel e abre SettingsPanel
	scene._open_pause_menu()
	if not pause_menu.visible:
		printerr("  _open_pause_menu() deveria abrir PauseMenuPanel.")
		ok = false
	pause_menu.settings_requested.emit()
	if pause_menu.visible or not scene._settings_panel.visible:
		printerr("  Acionar Configurações no PauseMenuPanel deveria fechá-lo e abrir SettingsPanel.")
		ok = false

	# Exclusividade modal: Buscar fecha PauseMenuPanel e abre CommandPalettePanel
	scene._open_pause_menu()
	pause_menu.search_palette_requested.emit()
	if pause_menu.visible or not scene._command_palette.visible:
		printerr("  Acionar Buscar no PauseMenuPanel deveria fechá-lo e abrir CommandPalettePanel.")
		ok = false
	scene._close_topmost_modal()

	# Ausência do hack antigo de volume no DeskHud
	if scene._hud.find_child("MasterVolumeSlider", true, false) != null:
		printerr("  MasterVolumeSlider não deveria mais ser injetado dentro do DeskHud.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok
