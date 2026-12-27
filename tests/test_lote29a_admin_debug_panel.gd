class_name TestLote29aAdminDebugPanel
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote29a_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote29a_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote29a_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_initial_state_zero_cost_and_light_budget", "callable": Callable(self, "test_initial_state_zero_cost_and_light_budget")},
		{"name": "test_event_and_apocrypha_filters", "callable": Callable(self, "test_event_and_apocrypha_filters")},
		{"name": "test_trigger_event_auto_close_preserves_transient", "callable": Callable(self, "test_trigger_event_auto_close_preserves_transient")},
		{"name": "test_tension_intensity_pacing_and_force_trigger", "callable": Callable(self, "test_tension_intensity_pacing_and_force_trigger")},
		{"name": "test_apocrypha_debug_actions_and_catalog_isolation", "callable": Callable(self, "test_apocrypha_debug_actions_and_catalog_isolation")},
		{"name": "test_menger_signals_key_shortcuts_and_zero_orphans", "callable": Callable(self, "test_menger_signals_key_shortcuts_and_zero_orphans")},
	]


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	if FileAccess.file_exists(fs_path):
		DirAccess.remove_absolute(fs_path)
	var bak_path: String = fs_path + CatalogRepository.BACKUP_SUFFIX
	if FileAccess.file_exists(bak_path):
		DirAccess.remove_absolute(bak_path)
	var tmp_path: String = fs_path + CatalogRepository.TEMP_SUFFIX
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _make_key_event(keycode: Key, pressed: bool = true, echo: bool = false) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = pressed
	ev.echo = echo
	return ev


func _build_fixture_snapshot(shelf_count: int = 2) -> CatalogSnapshot:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(shelf_count):
		var sid: String = "src_l29a_%02d" % i
		sources.append(SourceRecord.new(
			sid,
			"Volume Teste %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-26",
			"user://inexistente_l29a_%02d.pdf" % i,
			2,
			"page",
			"#5C4B3B"
		))
		anchors.append(AnchorRecord.new(
			"anc_l29a_%02d_1" % i,
			sid,
			"page:1",
			"Folha Um",
			"2026-12-26",
			"Registro normal.",
			["vazio"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l29a_fixture", "2026-12-26T00:00:00Z", sources, anchors)


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(TMP_SETTINGS_PATH, TMP_READING_PATH, false, TMP_APOCRYPHA_PATH)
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
	if scene.get_admin_debug_panel() != null:
		scene.get_admin_debug_panel()._ready()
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


func _flush_shelf_cascade(scene: LibraryVoidScene) -> void:
	var guard: int = 0
	while not scene._shelf_cascade_projections.is_empty() and guard < 120:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1


func test_initial_state_zero_cost_and_light_budget() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var panel: AdminDebugPanel = scene.get_admin_debug_panel()
	if panel == null:
		printerr("  get_admin_debug_panel() retornou null.")
		_dispose_scene_headless(scene)
		return false
	if scene.is_admin_panel_open() or panel.is_panel_open() or panel.visible:
		printerr("  AdminDebugPanel deveria iniciar fechado.")
		ok = false
	if panel.is_processing():
		printerr("  AdminDebugPanel deve ter is_processing() == false enquanto oculto.")
		ok = false
	if not is_equal_approx(scene.get_debug_pacing_multiplier(), 1.0):
		printerr("  Multiplicador inicial esperado 1.0, obtido %.2f." % scene.get_debug_pacing_multiplier())
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado: %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_event_and_apocrypha_filters() -> bool:
	var panel: AdminDebugPanel = AdminDebugPanel.new()
	panel._ready()
	panel.open_panel({})

	var ok: bool = true
	if not panel.is_processing():
		printerr("  AdminDebugPanel deveria ativar _process enquanto aberto.")
		ok = false
	if panel.get_visible_event_row_count() != 72:
		printerr("  Esperado 72 eventos visíveis sem filtro, obtido %d." % panel.get_visible_event_row_count())
		ok = false

	panel.set_event_filters("nyctophobia", 0, "")
	if panel.get_visible_event_row_count() != 9:
		printerr("  Esperado 9 eventos de nyctophobia, obtido %d." % panel.get_visible_event_row_count())
		ok = false

	panel.set_event_filters("nyctophobia", 3, "")
	if panel.get_visible_event_row_count() != 3:
		printerr("  Esperado 3 eventos de nyctophobia intensidade 3, obtido %d." % panel.get_visible_event_row_count())
		ok = false

	panel.set_event_filters("", 0, "blackout")
	if panel.get_visible_event_row_count() != 1:
		printerr("  Esperado 1 evento para busca 'blackout', obtido %d." % panel.get_visible_event_row_count())
		ok = false

	if panel.get_apocrypha_row_count() != 16:
		printerr("  Esperado 16 livros apócrifos, obtido %d." % panel.get_apocrypha_row_count())
		ok = false

	panel.close_panel()
	if panel.is_processing():
		printerr("  AdminDebugPanel deveria desativar _process ao fechar.")
		ok = false

	panel.free()
	return ok


func test_trigger_event_auto_close_preserves_transient() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var panel: AdminDebugPanel = scene.get_admin_debug_panel()
	if panel == null:
		_dispose_scene_headless(scene)
		return false

	scene.toggle_admin_panel()
	if not scene.is_admin_panel_open():
		printerr("  Painel deveria abrir com toggle_admin_panel().")
		ok = false

	panel.trigger_event_requested.emit("nycto_blackout_blink")

	if scene.is_admin_panel_open() or panel.is_processing():
		printerr("  Painel deveria fechar automaticamente antes do disparo.")
		ok = false
	if scene.get_last_triggered_psychological_event_id() != "nycto_blackout_blink":
		printerr("  Último evento esperado 'nycto_blackout_blink', obtido '%s'." % scene.get_last_triggered_psychological_event_id())
		ok = false

	var transients_now: Dictionary = scene.get_active_psychological_transients()
	if float(transients_now.get("lamp_override_factor", 1.0)) >= 0.5:
		printerr("  Transiente de blackout não ficou ativo após disparo: %.3f." % float(transients_now.get("lamp_override_factor", 1.0)))
		ok = false

	scene._update_temporal_events(0.016)
	var transients_after: Dictionary = scene.get_active_psychological_transients()
	if float(transients_after.get("lamp_override_factor", 1.0)) >= 0.5:
		printerr("  Transiente foi limpo indevidamente no próximo frame: %.3f." % float(transients_after.get("lamp_override_factor", 1.0)))
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_tension_intensity_pacing_and_force_trigger() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var panel: AdminDebugPanel = scene.get_admin_debug_panel()
	scene.set_psychological_tension(0.95)
	if absf(scene.get_psychological_tension() - 0.95) > 0.001:
		printerr("  set_psychological_tension(0.95) falhou: obtido %.3f." % scene.get_psychological_tension())
		ok = false

	panel.horror_intensity_changed.emit(3)
	if scene._scheduler.get_horror_intensity() != 3 or scene.get_user_settings().horror_intensity != 3:
		printerr("  horror_intensity_changed(3) não sincronizou scheduler/UserSettings.")
		ok = false

	scene.set_debug_pacing_multiplier(15.0)
	if not is_equal_approx(scene.get_debug_pacing_multiplier(), 15.0):
		printerr("  get_debug_pacing_multiplier() esperado 15.0, obtido %.2f." % scene.get_debug_pacing_multiplier())
		ok = false

	scene.set_debug_pacing_multiplier(99.0)
	if not is_equal_approx(scene.get_debug_pacing_multiplier(), 20.0):
		printerr("  Clamp superior do pacing deveria ser 20.0, obtido %.2f." % scene.get_debug_pacing_multiplier())
		ok = false

	scene.set_debug_pacing_multiplier(15.0)
	var cd_before: float = scene._apocrypha_auto_spawn_cooldown_remaining
	scene._update_temporal_events(0.2)
	var cd_drop: float = cd_before - scene._apocrypha_auto_spawn_cooldown_remaining
	if absf(cd_drop - 3.0) > 0.05:
		printerr("  Pacing 15x deveria descontar ~3.0s em 0.2s, descontou %.3f." % cd_drop)
		ok = false

	var forced_id: String = scene.force_trigger_next_psychological_event()
	if forced_id.is_empty() or PsychologicalEventCatalog.get_event_by_id(forced_id).is_empty():
		printerr("  force_trigger_next_psychological_event() retornou ID inválido: '%s'." % forced_id)
		ok = false
	if scene.get_last_triggered_psychological_event_id() != forced_id:
		printerr("  Último evento divergente do forçado: '%s' != '%s'." % [scene.get_last_triggered_psychological_event_id(), forced_id])
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_apocrypha_debug_actions_and_catalog_isolation() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var panel: AdminDebugPanel = scene.get_admin_debug_panel()
	scene._snapshot = _build_fixture_snapshot(2)
	scene.get_reading_state().record_open("src_l29a_00", 1, 5, "page:2")
	scene._on_raise_all_requested()
	_flush_shelf_cascade(scene)

	# Drop via sinal
	scene.toggle_admin_panel()
	panel.spawn_apocrypha_requested.emit("apoc_event_blackout")
	if scene.is_admin_panel_open():
		printerr("  Painel deveria fechar automaticamente ao disparar Drop.")
		ok = false
	if not scene.has_active_apocryphal_drop() or scene.get_active_apocryphal_drop_book_id() != "apoc_event_blackout":
		printerr("  Drop apócrifo não foi spawnado corretamente.")
		ok = false

	# Abrir apoc_dream_dissociation via sinal
	scene.toggle_admin_panel()
	panel.open_apocrypha_requested.emit("apoc_dream_dissociation")
	if scene.is_admin_panel_open():
		printerr("  Painel deveria fechar automaticamente ao disparar Abrir.")
		ok = false
	if scene.get_active_apocryphal_book_id() != "apoc_dream_dissociation":
		printerr("  Livro apócrifo ativo inesperado: '%s'." % scene.get_active_apocryphal_book_id())
		ok = false
	if scene.get_active_apocrypha_reading_profile() != "dissociation_drift":
		printerr("  Perfil ativo esperado 'dissociation_drift', obtido '%s'." % scene.get_active_apocrypha_reading_profile())
		ok = false

	# Desbloquear todos os 16
	panel.unlock_all_apocrypha_requested.emit()
	if scene.get_apocrypha_store().get_discovered_count() != 16:
		printerr("  Esperado 16 apócrifos descobertos, obtido %d." % scene.get_apocrypha_store().get_discovered_count())
		ok = false
	if scene.get_apocrypha_store().get_active_categories().size() != 4:
		printerr("  Esperado 4 categorias ativas.")
		ok = false
	if scene.get_apocryphal_shelf_count() != 4:
		printerr("  Esperado 4 estantes Ø erguidas, obtido %d." % scene.get_apocryphal_shelf_count())
		ok = false

	# Resetar descobertas para 0 sem afetar ReadingStateStore
	panel.reset_apocrypha_requested.emit()
	if scene.get_apocrypha_store().get_discovered_count() != 0:
		printerr("  Esperado 0 apócrifos após reset, obtido %d." % scene.get_apocrypha_store().get_discovered_count())
		ok = false
	if scene.get_apocryphal_shelf_count() != 0:
		printerr("  Esperado 0 estantes Ø após reset, obtido %d." % scene.get_apocryphal_shelf_count())
		ok = false
	if scene.get_reading_state().get_last_page_index("src_l29a_00", 5) != 1:
		printerr("  Reset de apócrifos não pode alterar ReadingStateStore.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_menger_signals_key_shortcuts_and_zero_orphans() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var panel: AdminDebugPanel = scene.get_admin_debug_panel()
	var pause_menu: PauseMenuPanel = scene.get_pause_menu_panel()

	# F9 abre painel
	scene._unhandled_input(_make_key_event(KEY_F9))
	if not scene.is_admin_panel_open():
		printerr("  F9 deveria abrir AdminDebugPanel.")
		ok = false

	# Esc fecha apenas AdminDebugPanel sem abrir PauseMenuPanel
	scene._unhandled_input(_make_key_event(KEY_ESCAPE))
	if scene.is_admin_panel_open() or (pause_menu != null and pause_menu.visible):
		printerr("  ESC com AdminDebugPanel aberto deveria fechá-lo sem abrir PauseMenuPanel.")
		ok = false

	# Entrada e saída da Esponja de Menger via sinais
	scene._unhandled_input(_make_key_event(KEY_F9))
	panel.enter_menger_requested.emit()
	if not scene.is_in_menger_noclip():
		printerr("  enter_menger_requested deveria ativar is_in_menger_noclip().")
		ok = false
	if scene.is_admin_panel_open():
		printerr("  Painel deveria fechar automaticamente ao entrar na Esponja de Menger.")
		ok = false

	scene._unhandled_input(_make_key_event(KEY_F9))
	panel.exit_menger_requested.emit()
	if scene.is_in_menger_noclip():
		printerr("  exit_menger_requested deveria desativar is_in_menger_noclip().")
		ok = false
	if scene._player_body.position.distance_to(LibraryVoidScene.PLAYER_START_POS) > 0.01:
		printerr("  Saída do cubo deveria devolver jogador para PLAYER_START_POS.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado: %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos detectado no Lote 29A: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
