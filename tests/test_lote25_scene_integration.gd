class_name TestLote25SceneIntegration
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://test_lote25_settings.cfg"
const TMP_READING_PATH: String = "user://test_lote25_reading.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_settings_id_mappings_and_fallbacks", "callable": Callable(self, "test_settings_id_mappings_and_fallbacks")},
		{"name": "test_command_palette_search_tags_actions_and_selection", "callable": Callable(self, "test_command_palette_search_tags_actions_and_selection")},
		{"name": "test_settings_panel_and_help_overlay", "callable": Callable(self, "test_settings_panel_and_help_overlay")},
		{"name": "test_desk_hud_expanded_signals_favorite_and_hint", "callable": Callable(self, "test_desk_hud_expanded_signals_favorite_and_hint")},
		{"name": "test_library_void_scene_headless_boot_settings_stack_and_visuals", "callable": Callable(self, "test_library_void_scene_headless_boot_settings_stack_and_visuals")},
		{"name": "test_modal_exclusivity_search_manager_and_reading_badges", "callable": Callable(self, "test_modal_exclusivity_search_manager_and_reading_badges")},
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
		"src_l25_alpha",
		"Caderno de Sonhos",
		"notebook_scan",
		2025,
		"2025-11-10",
		"user://inexistente_alpha",
		2,
		"page",
		"#8C3B2B",
		"Relatos noturnos sobre torres e neblina."
	)
	var src_b: SourceRecord = SourceRecord.new(
		"src_l25_beta",
		"Atlas de Botânica",
		"pdf_doc",
		2026,
		"2026-01-15",
		"user://inexistente_beta.pdf",
		2,
		"page",
		"#4A6B5D",
		"Catalogação ilustrada de samambaias."
	)
	var anc_a1: AnchorRecord = AnchorRecord.new(
		"anc_l25_a1",
		src_a.id,
		"page:1",
		"Torre do Relógio",
		"2025-11-10",
		"Sonhei com uma biblioteca sem teto.",
		["sonho", "arquitetura"],
		{}
	)
	var anc_a2: AnchorRecord = AnchorRecord.new(
		"anc_l25_a2",
		src_a.id,
		"page:2",
		"Escada em Espiral",
		"2025-11-11",
		"Degraus de madeira escura.",
		["sonho", "escada"],
		{}
	)
	var anc_b1: AnchorRecord = AnchorRecord.new(
		"anc_l25_b1",
		src_b.id,
		"page:1",
		"Samambaia Real",
		"2026-01-15",
		"Espécie encontrada em encosta úmida.",
		["botanica", "planta"],
		{}
	)
	var anc_b2: AnchorRecord = AnchorRecord.new(
		"anc_l25_b2",
		src_b.id,
		"page:2",
		"Musgo Boreal",
		"2026-01-16",
		"Cobertura densa e fria.",
		["botanica", "frio"],
		{}
	)
	return CatalogSnapshot.new(
		"1.0.0",
		"l25_fixture",
		"2026-12-26T00:00:00Z",
		[src_a, src_b],
		[anc_a1, anc_a2, anc_b1, anc_b2]
	)


func test_settings_id_mappings_and_fallbacks() -> bool:
	var ok: bool = true

	# Moods
	if LibraryVoidScene.map_mood_preset_to_atmosphere_id("amber_vigil") != "liminal":
		printerr("  amber_vigil deveria mapear para 'liminal'.")
		ok = false
	if LibraryVoidScene.map_mood_preset_to_atmosphere_id("cold_rain") != "rainy":
		printerr("  cold_rain deveria mapear para 'rainy'.")
		ok = false
	if LibraryVoidScene.map_mood_preset_to_atmosphere_id("pure_silence") != "calm":
		printerr("  pure_silence deveria mapear para 'calm'.")
		ok = false
	if LibraryVoidScene.map_mood_preset_to_atmosphere_id("  COLD_RAIN ") != "rainy":
		printerr("  normalização de caixa/espaço em mood falhou.")
		ok = false
	if LibraryVoidScene.map_mood_preset_to_atmosphere_id("desconhecido") != "liminal":
		printerr("  fallback de mood desconhecido deveria ser 'liminal'.")
		ok = false

	# Event profiles
	if LibraryVoidScene.map_event_profile_to_scheduler_id("off") != "off":
		printerr("  off deveria mapear para 'off'.")
		ok = false
	if LibraryVoidScene.map_event_profile_to_scheduler_id("contemplative") != "contemplative":
		printerr("  contemplative deveria mapear para 'contemplative'.")
		ok = false
	if LibraryVoidScene.map_event_profile_to_scheduler_id("full_liminal") != "liminal":
		printerr("  full_liminal deveria mapear para 'liminal'.")
		ok = false
	if LibraryVoidScene.map_event_profile_to_scheduler_id("  FULL_LIMINAL ") != "liminal":
		printerr("  normalização de caixa/espaço em event_profile falhou.")
		ok = false
	if LibraryVoidScene.map_event_profile_to_scheduler_id("invalido") != "liminal":
		printerr("  fallback de event_profile desconhecido deveria ser 'liminal'.")
		ok = false

	# Reader themes
	if LibraryVoidScene.map_reader_theme_to_panel_id("ivory_paper") != "paper":
		printerr("  ivory_paper deveria mapear para 'paper'.")
		ok = false
	if LibraryVoidScene.map_reader_theme_to_panel_id("sepia_night") != "sepia":
		printerr("  sepia_night deveria mapear para 'sepia'.")
		ok = false
	if LibraryVoidScene.map_reader_theme_to_panel_id("high_contrast") != "high_contrast":
		printerr("  high_contrast deveria mapear para 'high_contrast'.")
		ok = false
	if LibraryVoidScene.map_reader_theme_to_panel_id("  SEPIA_NIGHT ") != "sepia":
		printerr("  normalização de caixa/espaço em reader_theme falhou.")
		ok = false
	if LibraryVoidScene.map_reader_theme_to_panel_id("desconhecido") != "paper":
		printerr("  fallback de reader_theme desconhecido deveria ser 'paper'.")
		ok = false

	return ok


func test_command_palette_search_tags_actions_and_selection() -> bool:
	var snap: CatalogSnapshot = _build_fixture_snapshot()
	var reading: ReadingStateStore = ReadingStateStore.new()
	reading.record_open("src_l25_alpha", 1, 2, "page:2", 1000)
	reading.set_favorite("src_l25_alpha", true)

	var palette: CommandPalettePanel = CommandPalettePanel.new()
	palette._ready()

	var events: Dictionary = {
		"closed": 0,
		"action": "",
		"result": {},
	}
	palette.closed.connect(func() -> void: events["closed"] = int(events["closed"]) + 1)
	palette.action_selected.connect(func(aid: String) -> void: events["action"] = aid)
	palette.result_selected.connect(func(res: Dictionary) -> void: events["result"] = res)

	var ok: bool = true
	palette.open_palette(snap, reading)
	if not palette.visible or palette.get_result_count() != 7:
		printerr("  Ao abrir vazio deveria mostrar 7 ações rápidas, obtido %d." % palette.get_result_count())
		ok = false

	# Modo ações com '/' e navegação teclado
	palette.set_query_text("/config")
	if palette.get_result_count() != 1:
		printerr("  Filtro '/config' deveria retornar 1 ação, obtido %d." % palette.get_result_count())
		ok = false
	palette._unhandled_key_input(_make_key_event(KEY_ENTER))
	if palette.visible or str(events["action"]) != "open_settings":
		printerr("  Enter em '/config' deveria emitir action_selected('open_settings') e fechar.")
		ok = false

	# Busca textual real + Down/Up
	palette.open_palette(snap, reading)
	palette.set_query_text("Escada")
	if palette.get_result_count() < 1:
		printerr("  Busca por 'Escada' deveria encontrar resultado.")
		ok = false
	var matched_ids: Dictionary = palette.get_matching_source_ids()
	if not matched_ids.has("src_l25_alpha"):
		printerr("  get_matching_source_ids() deveria incluir src_l25_alpha.")
		ok = false
	palette._unhandled_key_input(_make_key_event(KEY_ENTER))
	var selected_res: Dictionary = events["result"] as Dictionary
	if str(selected_res.get("source_id", "")) != "src_l25_alpha" or int(selected_res.get("item_index", -1)) != 1:
		printerr("  result_selected divergente para 'Escada': %s" % str(selected_res))
		ok = false

	# Busca por #tag + navegação ↑/↓ + Esc
	palette.open_palette(snap, reading)
	palette.set_query_text("#botanica")
	if palette.get_result_count() < 2:
		printerr("  Busca por '#botanica' deveria encontrar >= 2 itens, obtido %d." % palette.get_result_count())
		ok = false
	palette._unhandled_key_input(_make_key_event(KEY_DOWN))
	if palette.get_selected_index() != 1:
		printerr("  KEY_DOWN deveria mover seleção para índice 1.")
		ok = false
	palette._unhandled_key_input(_make_key_event(KEY_UP))
	if palette.get_selected_index() != 0:
		printerr("  KEY_UP deveria voltar seleção para índice 0.")
		ok = false
	var closed_before_esc: int = int(events["closed"])
	palette._unhandled_key_input(_make_key_event(KEY_ESCAPE))
	if palette.visible or int(events["closed"]) != closed_before_esc + 1:
		printerr("  KEY_ESCAPE deveria fechar a paleta e emitir closed.")
		ok = false

	palette.free()
	return ok


func test_settings_panel_and_help_overlay() -> bool:
	var panel: SettingsPanel = SettingsPanel.new()
	panel._ready()

	var initial: UserSettings = UserSettings.new()
	initial.mood_preset = "amber_vigil"
	initial.event_profile = "full_liminal"
	initial.reader_theme = "sepia_night"
	initial.fov_deg = 62.0

	var changed_state: Dictionary = {"count": 0, "last": null}
	var closed_state: Dictionary = {"count": 0}
	panel.settings_changed.connect(
		func(s: UserSettings) -> void:
			changed_state["count"] = int(changed_state["count"]) + 1
			changed_state["last"] = s.to_dictionary()
	)
	panel.closed.connect(func() -> void: closed_state["count"] = int(closed_state["count"]) + 1)

	var ok: bool = true
	panel.open_settings(initial)
	if not panel.visible or int(changed_state["count"]) != 0:
		printerr("  open_settings() deveria exibir painel sem emitir settings_changed.")
		ok = false

	panel.set_mood_preset("cold_rain")
	panel.set_event_profile("contemplative")
	panel.set_reader_theme("high_contrast")
	panel.set_render_scale_profile("hd4000_75")
	panel.set_fov_deg(70.0)
	panel.set_master_volume(0.45)
	panel.set_mouse_sensitivity(0.0042)
	panel.set_grain_intensity(0.35)
	panel.set_headbob_enabled(false)

	var cur: UserSettings = panel.get_current_settings()
	if (
		cur.mood_preset != "cold_rain"
		or cur.event_profile != "contemplative"
		or cur.reader_theme != "high_contrast"
		or cur.render_scale_profile != "hd4000_75"
		or not is_equal_approx(cur.fov_deg, 70.0)
		or not is_equal_approx(cur.master_volume, 0.45)
		or not is_equal_approx(cur.mouse_sensitivity, 0.0042)
		or not is_equal_approx(cur.grain_intensity, 0.35)
		or cur.headbob_enabled
	):
		printerr("  SettingsPanel não refletiu alterações: %s" % str(cur.to_dictionary()))
		ok = false

	if int(changed_state["count"]) < 9:
		printerr("  settings_changed deveria ter sido emitido a cada alteração (%d)." % int(changed_state["count"]))
		ok = false

	# Restaurar padrões
	panel.restore_defaults()
	var reset_s: UserSettings = panel.get_current_settings()
	if (
		reset_s.mood_preset != "amber_vigil"
		or reset_s.event_profile != "full_liminal"
		or reset_s.reader_theme != "sepia_night"
		or not reset_s.headbob_enabled
		or not is_equal_approx(reset_s.fov_deg, 62.0)
	):
		printerr("  restore_defaults() não restaurou valores padrão: %s" % str(reset_s.to_dictionary()))
		ok = false

	panel._unhandled_key_input(_make_key_event(KEY_ESCAPE))
	if panel.visible or int(closed_state["count"]) != 1:
		printerr("  Esc deveria fechar SettingsPanel.")
		ok = false

	# HelpOverlay (F1)
	var help: HelpOverlay = HelpOverlay.new()
	help._ready()
	var help_closed: Dictionary = {"count": 0}
	help.closed.connect(func() -> void: help_closed["count"] = int(help_closed["count"]) + 1)

	if help.visible:
		printerr("  HelpOverlay deveria iniciar oculto.")
		ok = false
	help.toggle_help()
	if not help.visible:
		printerr("  toggle_help() deveria abrir HelpOverlay.")
		ok = false
	help.toggle_help()
	if help.visible or int(help_closed["count"]) != 1:
		printerr("  Segundo toggle_help() deveria fechar e emitir closed.")
		ok = false
	help.open_help()
	help._unhandled_key_input(_make_key_event(KEY_F1))
	if help.visible or int(help_closed["count"]) != 2:
		printerr("  KEY_F1 com HelpOverlay aberto deveria fechar e emitir closed.")
		ok = false

	panel.free()
	help.free()
	return ok


func test_desk_hud_expanded_signals_favorite_and_hint() -> bool:
	var hud: DeskHud = DeskHud.new()
	hud._ready()

	var counts: Dictionary = {
		"search": 0,
		"manager": 0,
		"settings": 0,
		"help": 0,
		"fav": 0,
	}
	hud.search_palette_requested.connect(func() -> void: counts["search"] = int(counts["search"]) + 1)
	hud.library_manager_requested.connect(func() -> void: counts["manager"] = int(counts["manager"]) + 1)
	hud.settings_requested.connect(func() -> void: counts["settings"] = int(counts["settings"]) + 1)
	hud.help_requested.connect(func() -> void: counts["help"] = int(counts["help"]) + 1)
	hud.desk_favorite_toggle_requested.connect(func() -> void: counts["fav"] = int(counts["fav"]) + 1)

	var ok: bool = true
	hud._on_search_palette_pressed()
	hud._on_library_manager_pressed()
	hud._on_settings_pressed()
	hud._on_help_pressed()
	hud._on_desk_favorite_pressed()

	if (
		int(counts["search"]) != 1
		or int(counts["manager"]) != 1
		or int(counts["settings"]) != 1
		or int(counts["help"]) != 1
		or int(counts["fav"]) != 1
	):
		printerr("  Algum novo sinal de DeskHud não foi emitido: %s" % str(counts))
		ok = false

	hud.set_desk_book_mode(true, "Volume Teste", "1 / 4", false, true, false)
	hud.set_desk_book_favorite(true)
	if hud._desk_favorite_button.text != "★":
		printerr("  set_desk_book_favorite(true) deveria exibir '★', obtido '%s'." % hud._desk_favorite_button.text)
		ok = false
	hud.set_desk_book_favorite(false)
	if hud._desk_favorite_button.text != "☆":
		printerr("  set_desk_book_favorite(false) deveria exibir '☆', obtido '%s'." % hud._desk_favorite_button.text)
		ok = false

	hud.set_interaction_hint("Clique: pegar livro")
	if hud.get_interaction_hint() != "Clique: pegar livro" or not hud._interaction_hint_banner.visible:
		printerr("  set_interaction_hint não exibiu dica.")
		ok = false
	hud.set_interaction_hint("")
	if not hud.get_interaction_hint().is_empty() or hud._interaction_hint_banner.visible:
		printerr("  set_interaction_hint('') deveria ocultar banner.")
		ok = false

	hud.free()
	return ok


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


func test_library_void_scene_headless_boot_settings_stack_and_visuals() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()

	var ok: bool = true

	# Presença dos novos painéis e nós 3D
	if scene._command_palette == null or scene._library_manager == null or scene._settings_panel == null or scene._help_overlay == null:
		printerr("  Um ou mais painéis modais não foram instanciados.")
		ok = false
	if scene._recent_books_stack == null:
		printerr("  DeskRecentBooksStack não foi instanciado.")
		ok = false
	if scene._floor_compass_ring == null or scene._floor_compass_ring.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		printerr("  FloorCompassRing ausente ou com cast_shadow ligado.")
		ok = false
	if scene._desk_wood_node == null or not (scene._desk_wood_node.material_override is ShaderMaterial):
		printerr("  DeskWoodMesh deveria usar ShaderMaterial faux bounce.")
		ok = false
	if scene._dust_multimesh_node == null or scene._dust_multimesh_node.multimesh == null:
		printerr("  LampDustMultiMesh ausente.")
		ok = false
	else:
		var mm: MultiMesh = scene._dust_multimesh_node.multimesh
		if mm.use_colors or not mm.use_custom_data or mm.instance_count != LibraryVoidScene.DUST_PARTICLE_COUNT:
			printerr("  LampDustMultiMesh deveria usar use_colors=false e use_custom_data=true.")
			ok = false
		if not (scene._dust_multimesh_node.material_override is ShaderMaterial):
			printerr("  LampDustMultiMesh deveria usar ShaderMaterial GPU.")
			ok = false

	# Sincronização completa de _apply_user_settings()
	var s: UserSettings = scene.get_user_settings()
	s.mood_preset = "cold_rain"
	s.event_profile = "contemplative"
	s.reader_theme = "high_contrast"
	s.fov_deg = 71.0
	s.headbob_enabled = false
	s.master_volume = 0.55
	s.grain_intensity = 0.40
	scene._apply_user_settings()

	if scene._audio_player.get_mood() != "rainy" or scene._audio_player.get_rain_intensity() <= 0.5:
		printerr("  _apply_user_settings() não sincronizou VoidAudioPlayer para 'rainy'.")
		ok = false
	if scene._scheduler.get_profile() != "contemplative" or not scene._scheduler.is_enabled():
		printerr("  _apply_user_settings() não sincronizou AtmosphereScheduler para 'contemplative'.")
		ok = false
	if scene._reader_panel.get_reading_theme() != "high_contrast":
		printerr("  _apply_user_settings() não sincronizou BookReaderPanel para 'high_contrast'.")
		ok = false
	if absf(scene._camera.fov - 71.0) > 0.01:
		printerr("  _apply_user_settings() não aplicou FOV=71 no Camera3D.")
		ok = false
	if scene._camera_micro_physics.is_enabled():
		printerr("  _apply_user_settings() não desativou CameraMicroPhysics.")
		ok = false
	if absf(scene._audio_player.get_master_volume() - 0.55) > 0.01:
		printerr("  _apply_user_settings() não aplicou volume master=0.55.")
		ok = false

	# Silêncio puro + eventos off
	s.mood_preset = "pure_silence"
	s.event_profile = "off"
	s.reader_theme = "ivory_paper"
	scene._apply_user_settings()
	if scene._audio_player.get_mood() != "calm" or not is_equal_approx(scene._audio_player.get_rain_intensity(), 0.0):
		printerr("  pure_silence deveria mapear para 'calm' com chuva 0.0.")
		ok = false
	if scene._scheduler.get_profile() != "off" or scene._scheduler.is_enabled():
		printerr("  event_profile='off' deveria desabilitar AtmosphereScheduler.")
		ok = false
	if scene._reader_panel.get_reading_theme() != "paper":
		printerr("  ivory_paper deveria mapear para 'paper' no BookReaderPanel.")
		ok = false

	# Teardown limpo sem auto-save lixo
	_dispose_scene_headless(scene)

	if FileAccess.file_exists(TMP_SETTINGS_PATH) or FileAccess.file_exists(TMP_READING_PATH):
		printerr("  auto_save=false não deveria gravar arquivos temporários.")
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok


func test_modal_exclusivity_search_manager_and_reading_badges() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()

	var ok: bool = true
	var fixture: CatalogSnapshot = _build_fixture_snapshot()
	scene._snapshot = fixture

	# Inicialmente nenhum modal aberto
	if scene._is_modal_open():
		printerr("  Nenhum modal deveria iniciar aberto.")
		ok = false

	# Verifica _is_modal_open() e exclusividade entre os 6 painéis
	scene._on_search_palette_toggle_requested()
	if not scene._is_modal_open() or not scene._command_palette.visible:
		printerr("  CommandPalettePanel deveria estar aberto.")
		ok = false

	scene._on_open_library_manager_requested()
	if not scene._is_modal_open() or not scene._library_manager.visible or scene._command_palette.visible:
		printerr("  Abrir LibraryManagerPanel deveria fechar CommandPalettePanel.")
		ok = false

	scene._on_open_settings_requested()
	if not scene._is_modal_open() or not scene._settings_panel.visible or scene._library_manager.visible:
		printerr("  Abrir SettingsPanel deveria fechar LibraryManagerPanel.")
		ok = false

	scene._on_help_toggle_requested()
	if not scene._is_modal_open() or not scene._help_overlay.visible or scene._settings_panel.visible:
		printerr("  Abrir HelpOverlay deveria fechar SettingsPanel.")
		ok = false

	scene._on_open_import_requested()
	if not scene._is_modal_open() or not scene._import_panel.visible or scene._help_overlay.visible:
		printerr("  Abrir ImportDialogPanel deveria fechar HelpOverlay.")
		ok = false

	# Esc fecha o modal aberto sem abrir outro
	scene._unhandled_input(_make_key_event(KEY_ESCAPE))
	if scene._is_modal_open() or scene._settings_panel.visible:
		printerr("  Esc com modal aberto deveria apenas fechar o modal sem abrir SettingsPanel.")
		ok = false

	# Esc com cena livre abre PauseMenuPanel
	scene._unhandled_input(_make_key_event(KEY_ESCAPE))
	if scene.get_pause_menu_panel() == null or not scene.get_pause_menu_panel().visible:
		printerr("  Esc em estado livre deveria abrir PauseMenuPanel.")
		ok = false
	scene._close_topmost_modal()

	# Badges de ReadingStateStore propagados em ShelfBlock
	var rstore: ReadingStateStore = scene.get_reading_state()
	rstore.record_open("src_l25_alpha", 1, 2, "page:2", 5000)
	rstore.set_favorite("src_l25_alpha", true)
	var expected_flags: int = SpineLabelAtlas.BADGE_HAS_PROGRESS | SpineLabelAtlas.BADGE_IS_FAVORITE
	if scene._compute_source_badge_flags("src_l25_alpha") != expected_flags:
		printerr("  _compute_source_badge_flags() divergente para fonte lida+favorita.")
		ok = false

	scene._refresh_recent_books_stack()
	if scene._recent_books_stack.get_book_count() != 1:
		printerr("  DeskRecentBooksStack deveria refletir 1 livro recente.")
		ok = false

	# Mutação via LibraryManagerPanel handler (com auto_save=false, não toca user://library.json)
	scene._on_manager_rename_source_requested("src_l25_alpha", "Caderno Renomeado")
	if scene._snapshot.get_source("src_l25_alpha").title != "Caderno Renomeado":
		printerr("  _on_manager_rename_source_requested não atualizou título da fonte.")
		ok = false
	scene._on_manager_recolor_source_requested("src_l25_alpha", "#2E4A62")
	if scene._snapshot.get_source("src_l25_alpha").dominant_color != "#2E4A62":
		printerr("  _on_manager_recolor_source_requested não atualizou cor da fonte.")
		ok = false

	# Seleção na CommandPalettePanel destaca estante e abre livro na página exata
	scene._on_command_palette_result_selected({
		"source_id": "src_l25_alpha",
		"item_index": 1,
		"match_kind": "page",
		"locator": "page:2",
	})
	if scene._active_shelves.is_empty():
		printerr("  Selecionar resultado da busca deveria erguer estante correspondente.")
		ok = false
	if not scene._reader_panel.visible or scene._reader_panel.get_current_item_index() != 1:
		printerr("  Selecionar resultado 'page' deveria abrir Leitor 2D no item_index=1.")
		ok = false
	scene._reader_panel.close_reader()

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok
