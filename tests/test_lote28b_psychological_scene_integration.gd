class_name TestLote28bPsychologicalSceneIntegration
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://test_lote28b_settings.cfg"
const TMP_READING_PATH: String = "user://test_lote28b_reading.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_all_72_events_requires_and_dispatch_zero_errors_single_light", "callable": Callable(self, "test_all_72_events_requires_and_dispatch_zero_errors_single_light")},
		{"name": "test_reversible_transients_decay_and_modal_reset", "callable": Callable(self, "test_reversible_transients_decay_and_modal_reset")},
		{"name": "test_desk_channel_non_destructive_postit_relocate", "callable": Callable(self, "test_desk_channel_non_destructive_postit_relocate")},
		{"name": "test_desk_hud_psychological_hooks_and_modal_hide", "callable": Callable(self, "test_desk_hud_psychological_hooks_and_modal_hide")},
		{"name": "test_settings_panel_intensity_and_8_phobias_scene_sync", "callable": Callable(self, "test_settings_panel_intensity_and_8_phobias_scene_sync")},
		{"name": "test_temporal_loop_deterministic_stress_phobia_filter_and_zero_orphans", "callable": Callable(self, "test_temporal_loop_deterministic_stress_phobia_filter_and_zero_orphans")},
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


func _build_fixture_snapshot(shelf_count: int = 4) -> CatalogSnapshot:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(shelf_count):
		var sid: String = "src_l28b_%02d" % i
		sources.append(SourceRecord.new(
			sid,
			"Tomo Psicológico %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-26",
			"user://inexistente_l28b_%02d.pdf" % i,
			2,
			"page",
			"#8C3B2B"
		))
		anchors.append(AnchorRecord.new(
			"anc_l28b_%02d_1" % i,
			sid,
			"page:1",
			"Página Um",
			"2026-12-26",
			"Anotação de teste Lote 28B.",
			["vazio", "lote28b"],
			{}
		))
		anchors.append(AnchorRecord.new(
			"anc_l28b_%02d_2" % i,
			sid,
			"page:2",
			"Página Dois",
			"2026-12-26",
			"Segunda página de teste.",
			["vazio"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l28b_fixture", "2026-12-26T00:00:00Z", sources, anchors)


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


func _spawn_shelves_sync(scene: LibraryVoidScene, count: int) -> void:
	scene._snapshot = _build_fixture_snapshot(count)
	var projections: Array[ShelfProjection] = ShelfQuery.build_all_shelves(scene._snapshot, "by_source", count)
	scene._present_projections(projections, "Teste 28B")
	var guard: int = 0
	while not scene._shelf_cascade_projections.is_empty() and guard < 120:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1


func _is_finite_float(val: float) -> bool:
	return not (is_nan(val) or is_inf(val))


func test_all_72_events_requires_and_dispatch_zero_errors_single_light() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var s: UserSettings = scene.get_user_settings()
	s.architecture_mode = "tier_2"
	scene._apply_user_settings()
	_spawn_shelves_sync(scene, 4)

	var ctx: Dictionary = scene.get_psychological_context_snapshot()
	var required_ctx_keys: Array[String] = [
		"events_enabled",
		"sound_enabled",
		"modal_open",
		"lamp_on",
		"lamp_off",
		"lamp_off_sec",
		"has_shelves",
		"shelf_count",
		"active_shelf_count",
		"has_fall_candidate",
		"has_fall_candidates",
		"has_nudge_candidate",
		"taygeta_active",
		"taygeta_tier",
		"zooming",
		"desk_book_open",
		"has_postits",
		"lectern_pulled",
		"idle_sec",
		"walking",
		"looking_up",
	]
	for k: String in required_ctx_keys:
		if not ctx.has(k):
			printerr("  Chave ausente em get_psychological_context_snapshot(): '%s'." % k)
			ok = false

	# Verifica que todas as chaves usadas em requires nos 72 eventos têm cobertura no contexto
	var all_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events()
	if all_events.size() != 72:
		printerr("  Esperados 72 eventos no catálogo, obtido %d." % all_events.size())
		_dispose_scene_headless(scene)
		return false

	for ev: Dictionary in all_events:
		var req: Dictionary = ev.get("requires", {}) as Dictionary
		for rk_var: Variant in req.keys():
			var rk: String = str(rk_var)
			if rk == "min_idle_sec":
				if not ctx.has("idle_sec"):
					printerr("  Chave 'idle_sec' ausente para 'min_idle_sec'.")
					ok = false
			elif not ctx.has(rk):
				printerr("  Requisito '%s' do evento '%s' ausente no contexto da cena." % [rk, str(ev.get("id", ""))])
				ok = false

	if scene.trigger_psychological_event_by_id("evento_inexistente"):
		printerr("  trigger_psychological_event_by_id deveria retornar false para ID inválido.")
		ok = false

	var dispatched: int = 0
	for ev: Dictionary in all_events:
		var ev_id: String = str(ev.get("id", ""))
		if not scene.trigger_psychological_event_by_id(ev_id):
			printerr("  Falha ao disparar evento '%s'." % ev_id)
			ok = false
			continue
		if scene.get_last_triggered_psychological_event_id() != ev_id:
			printerr("  get_last_triggered_psychological_event_id() divergente após '%s'." % ev_id)
			ok = false
		var tr: Dictionary = scene.get_active_psychological_transients()
		for tr_key: String in ["fog_scale", "camera_roll_rad", "camera_fov_offset", "dust_time_scale", "lamp_override_factor", "taygeta_dim_factor"]:
			if not tr.has(tr_key) or not _is_finite_float(float(tr[tr_key])):
				printerr("  Transiente inválido '%s' após evento '%s'." % [tr_key, ev_id])
				ok = false
		if not _is_finite_float(scene._camera.fov) or not _is_finite_float(scene._void_environment.fog_density):
			printerr("  FOV/fog_density NaN ou Inf após evento '%s'." % ev_id)
			ok = false
		if _count_dynamic_lights(scene) != 1:
			printerr("  Orçamento de luz dinâmica violado após '%s': %d." % [ev_id, _count_dynamic_lights(scene)])
			ok = false
		dispatched += 1

	if dispatched != 72:
		printerr("  Apenas %d/72 eventos foram despachados." % dispatched)
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok


func test_reversible_transients_decay_and_modal_reset() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var s: UserSettings = scene.get_user_settings()
	s.architecture_mode = "tier_2"
	scene._apply_user_settings()
	scene.set_lamp_on(true, false, true)
	var base_fov: float = scene._camera.fov
	var base_fog: float = scene._void_environment.fog_density
	var rig: TaygetaArchitectureRig = scene.get_taygeta_architecture_rig()

	# Dispara eventos de 5 canais com transientes reversíveis
	scene.trigger_psychological_event_by_id("nycto_blackout_blink")
	scene.trigger_psychological_event_by_id("claustro_fog_crush")
	scene.trigger_psychological_event_by_id("mega_vertigo_fov_stretch")
	scene.trigger_psychological_event_by_id("chrono_dust_freeze")
	scene.trigger_psychological_event_by_id("mega_drum_tremor_descent")

	var tr_active: Dictionary = scene.get_active_psychological_transients()
	if float(tr_active["lamp_override_factor"]) >= 0.25:
		printerr("  nycto_blackout_blink deveria derrubar lamp_override_factor (<0.25), obtido %.3f." % float(tr_active["lamp_override_factor"]))
		ok = false
	if float(tr_active["fog_scale"]) <= 1.2 or scene._void_environment.fog_density <= base_fog * 1.15:
		printerr("  claustro_fog_crush deveria aumentar fog_scale/fog_density.")
		ok = false
	if absf(float(tr_active["camera_fov_offset"])) < 1.5 or absf(scene._camera.fov - base_fov) < 1.5:
		printerr("  mega_vertigo_fov_stretch deveria deslocar FOV temporariamente.")
		ok = false
	if not is_equal_approx(float(tr_active["dust_time_scale"]), 0.0):
		printerr("  chrono_dust_freeze deveria congelar dust_time_scale em 0.0, obtido %.3f." % float(tr_active["dust_time_scale"]))
		ok = false
	if float(tr_active["taygeta_dim_factor"]) >= 0.7 or rig.get_lamp_factor() >= 0.7:
		printerr("  mega_drum_tremor_descent deveria escurecer Taygeta temporariamente (rig=%.3f)." % rig.get_lamp_factor())
		ok = false
	if scene._atmosphere_overlay.get_active_pulse_strength(AtmosphereOverlay.PULSE_TUNNEL_SQUEEZE) <= 0.1:
		printerr("  Overlay deveria estar com tunnel_squeeze ativo.")
		ok = false

	# Avança tempo até retorno completo ao neutro
	for _i: int in range(100):
		scene._step_psychological_transients(0.1)

	var tr_settled: Dictionary = scene.get_active_psychological_transients()
	if (
		absf(float(tr_settled["fog_scale"]) - 1.0) > 0.005
		or absf(float(tr_settled["camera_roll_rad"])) > 0.001
		or absf(float(tr_settled["camera_fov_offset"])) > 0.01
		or absf(float(tr_settled["dust_time_scale"]) - 1.0) > 0.005
		or absf(float(tr_settled["lamp_override_factor"]) - 1.0) > 0.005
		or absf(float(tr_settled["taygeta_dim_factor"]) - 1.0) > 0.005
	):
		printerr("  Transientes não retornaram ao neutro: %s" % str(tr_settled))
		ok = false
	if absf(scene._camera.fov - base_fov) > 0.05 or absf(scene._void_environment.fog_density - base_fog) > 0.001:
		printerr("  FOV/fog_density não retornaram aos valores base.")
		ok = false

	# Re-dispara e valida reset imediato ao abrir modal
	scene.trigger_psychological_event_by_id("nycto_blackout_blink")
	scene.trigger_psychological_event_by_id("claustro_fog_crush")
	scene.trigger_psychological_event_by_id("mega_vertigo_fov_stretch")
	scene.trigger_psychological_event_by_id("chrono_dust_freeze")
	scene._on_open_settings_requested()
	var tr_modal: Dictionary = scene.get_active_psychological_transients()
	if (
		not is_equal_approx(float(tr_modal["fog_scale"]), 1.0)
		or not is_equal_approx(float(tr_modal["camera_roll_rad"]), 0.0)
		or not is_equal_approx(float(tr_modal["camera_fov_offset"]), 0.0)
		or not is_equal_approx(float(tr_modal["dust_time_scale"]), 1.0)
		or not is_equal_approx(float(tr_modal["lamp_override_factor"]), 1.0)
		or not is_equal_approx(float(tr_modal["taygeta_dim_factor"]), 1.0)
	):
		printerr("  Abrir modal deveria resetar imediatamente todos os transientes: %s" % str(tr_modal))
		ok = false
	scene._close_topmost_modal()

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok


func test_desk_channel_non_destructive_postit_relocate() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var store: ReadingStateStore = scene.get_reading_state()
	var initial_positions: Dictionary = scene.get_postit_pad_positions()
	store.set_desk_postit_positions(initial_positions)
	store.set_desk_lectern_pulled(false)
	if store.save_to_path(TMP_READING_PATH) != OK:
		printerr("  Falha ao salvar reading_state inicial.")
		_dispose_scene_headless(scene)
		_remove_file(TMP_READING_PATH)
		return false

	var saved_before: String = FileAccess.get_file_as_string(TMP_READING_PATH)
	if store.is_dirty():
		printerr("  ReadingStateStore deveria iniciar limpo após save_to_path().")
		ok = false

	var moved_any: bool = false
	for _attempt: int in range(6):
		scene.trigger_psychological_event_by_id("auto_postit_relocate")
		var after_positions: Dictionary = scene.get_postit_pad_positions()
		for color_var: Variant in initial_positions.keys():
			var c_key: String = str(color_var)
			var p_before: Vector2 = initial_positions[color_var] as Vector2
			var p_after: Vector2 = after_positions[c_key] as Vector2
			if p_after.distance_to(p_before) >= 0.02:
				moved_any = true
			if (
				p_after.x < LibraryVoidScene.DESK_TOP_MIN_XZ.x + LibraryVoidScene.POSTIT_PAD_RADIUS - 0.002
				or p_after.x > LibraryVoidScene.DESK_TOP_MAX_XZ.x - LibraryVoidScene.POSTIT_PAD_RADIUS + 0.002
				or p_after.y < LibraryVoidScene.DESK_TOP_MIN_XZ.y + LibraryVoidScene.POSTIT_PAD_RADIUS - 0.002
				or p_after.y > LibraryVoidScene.DESK_TOP_MAX_XZ.y - LibraryVoidScene.POSTIT_PAD_RADIUS + 0.002
			):
				printerr("  Bloquinho '%s' saiu dos limites da mesa: %s" % [c_key, str(p_after)])
				ok = false

	if not moved_any:
		printerr("  auto_postit_relocate não moveu nenhum bloquinho visualmente.")
		ok = false

	# Dispara também curl de post-it e micro-creep do atril (100% reversíveis)
	var lectern_rest_pos: Vector3 = scene._desk_lectern_root.position
	scene.trigger_psychological_event_by_id("auto_postit_corner_curl")
	scene.trigger_psychological_event_by_id("auto_lectern_micro_creep")
	if scene._desk_lectern_root.position.distance_to(lectern_rest_pos) < 0.005:
		printerr("  auto_lectern_micro_creep não aplicou deslocamento visual no atril.")
		ok = false
	for _i: int in range(40):
		scene._step_psychological_transients(0.1)
	if scene._desk_lectern_root.position.distance_to(lectern_rest_pos) > 0.001:
		printerr("  auto_lectern_micro_creep não restaurou a posição exata do atril.")
		ok = false

	if store.is_dirty():
		printerr("  Eventos psicológicos da mesa não podem marcar ReadingStateStore como dirty.")
		ok = false
	var saved_after: String = FileAccess.get_file_as_string(TMP_READING_PATH)
	if saved_after != saved_before:
		printerr("  Arquivo salvo de ReadingStateStore foi alterado por eventos psicológicos.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok


func test_desk_hud_psychological_hooks_and_modal_hide() -> bool:
	var hud: DeskHud = DeskHud.new()
	hud._ready()
	var ok: bool = true

	if hud.is_processing():
		printerr("  DeskHud deveria iniciar com _process desativado em repouso.")
		ok = false

	# 1. Sussurro subliminar
	hud.trigger_subliminal_whisper("Você já abriu este tomo", 1.0)
	if not hud.is_subliminal_whisper_visible() or hud.get_subliminal_whisper_text() != "Você já abriu este tomo":
		printerr("  trigger_subliminal_whisper não exibiu o texto esperado.")
		ok = false
	if not hud.is_processing():
		printerr("  trigger_subliminal_whisper deveria ativar _process.")
		ok = false
	hud.step_psychological_glitches(1.2)
	if hud.is_subliminal_whisper_visible() or not hud.get_subliminal_whisper_text().is_empty():
		printerr("  Sussurro subliminar deveria ocultar após concluir duration_sec.")
		ok = false

	# 2. Micro-glitch de retículo
	hud.trigger_reticle_glitch(0.5)
	if not hud.is_reticle_glitch_active():
		printerr("  trigger_reticle_glitch não ativou estado de glitch.")
		ok = false
	hud.step_psychological_glitches(0.1)
	hud.step_psychological_glitches(0.6)
	if hud.is_reticle_glitch_active():
		printerr("  Retículo deveria encerrar glitch após duration_sec.")
		ok = false
	if not is_equal_approx(hud._crosshair_container.offset_left, -8.0) or not is_equal_approx(hud._crosshair_container.offset_top, -8.0):
		printerr("  Retículo não restaurou offsets exatos (-8, -8).")
		ok = false
	if not hud._crosshair_dot_style.bg_color.is_equal_approx(DeskHud.COLOR_CROSSHAIR_DOT):
		printerr("  Retículo não restaurou cor exata do ponto.")
		ok = false

	# 3. Tremor no rótulo da página
	hud.set_desk_book_mode(true, "Volume Teste", "3 / 10", true, true, false)
	hud.trigger_page_label_flicker(0.6)
	hud.step_psychological_glitches(0.25)
	if hud._desk_position_label.text != "Pág. 0 / 0":
		printerr("  Durante flicker de página, texto esperado 'Pág. 0 / 0', obtido '%s'." % hud._desk_position_label.text)
		ok = false
	hud.step_psychological_glitches(0.6)
	if hud._desk_position_label.text != "Pág. 3 / 10":
		printerr("  Rótulo da página não restaurou texto exato 'Pág. 3 / 10', obtido '%s'." % hud._desk_position_label.text)
		ok = false
	if hud.is_processing():
		printerr("  DeskHud deveria desligar _process quando todos os glitches terminam.")
		ok = false

	# 4. Ocultação automática ao abrir modal (set_gameplay_hud_visible(false))
	hud.trigger_subliminal_whisper("Não vire agora", 2.0)
	hud.trigger_reticle_glitch(2.0)
	hud.trigger_page_label_flicker(2.0)
	hud.set_gameplay_hud_visible(false)
	if hud.is_subliminal_whisper_visible() or hud.is_reticle_glitch_active() or hud.is_processing():
		printerr("  Ocultar HUD deveria limpar imediatamente sussurro/glitch e desligar _process.")
		ok = false
	hud.set_gameplay_hud_visible(true)
	if hud._desk_position_label.text != "Pág. 3 / 10":
		printerr("  Rótulo da página deveria permanecer 'Pág. 3 / 10' ao restaurar HUD.")
		ok = false

	hud.free()
	return ok


func test_settings_panel_intensity_and_8_phobias_scene_sync() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var panel: SettingsPanel = scene._settings_panel
	var initial: UserSettings = scene.get_user_settings()
	initial.horror_intensity = 1
	initial.set_phobia_enabled(PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA, false)

	panel._scroll_container.scroll_vertical = 220
	panel.open_settings(initial)
	if panel.get_scroll_vertical() != 0:
		printerr("  open_settings() deveria resetar scroll_vertical == 0, obtido %d." % panel.get_scroll_vertical())
		ok = false

	var selector: OptionButton = panel.find_child("HorrorIntensitySelector", true, false) as OptionButton
	if selector == null or selector.item_count != 3 or selector.selected != 0:
		printerr("  HorrorIntensitySelector inválido ou não sincronizado com intensidade=1.")
		ok = false

	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		var cb: CheckBox = panel.get_phobia_checkbox(phobia_id)
		if cb == null:
			printerr("  CheckBox ausente para fobia '%s'." % phobia_id)
			ok = false
			continue
		var expected_label: String = PsychologicalEventCatalog.get_phobia_label(phobia_id)
		if cb.text != expected_label:
			printerr("  Rótulo divergente para '%s': '%s' != '%s'." % [phobia_id, cb.text, expected_label])
			ok = false
		if not cb.has_theme_icon_override("checked") or not cb.has_theme_icon_override("unchecked"):
			printerr("  CheckBox '%s' sem ícones procedurais do Lote 25C." % phobia_id)
			ok = false
		var expected_pressed: bool = phobia_id != PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA
		if cb.button_pressed != expected_pressed:
			printerr("  Estado inicial do CheckBox '%s' incorreto." % phobia_id)
			ok = false

	# Alteração na UI propaga imediatamente via settings_changed para UserSettings e AtmosphereScheduler
	panel.set_horror_intensity(3)
	panel.set_phobia_enabled(PsychologicalEventCatalog.PHOBIA_NYCTOPHOBIA, false)
	if scene.get_user_settings().horror_intensity != 3 or scene._scheduler.get_horror_intensity() != 3:
		printerr("  horror_intensity=3 não propagou para UserSettings/_atmosphere_scheduler.")
		ok = false
	if (
		scene.get_user_settings().is_phobia_enabled(PsychologicalEventCatalog.PHOBIA_NYCTOPHOBIA)
		or scene._scheduler.is_phobia_enabled(PsychologicalEventCatalog.PHOBIA_NYCTOPHOBIA)
		or scene._scheduler.is_phobia_enabled(PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA)
	):
		printerr("  Fobias desativadas não propagaram para UserSettings/_atmosphere_scheduler.")
		ok = false

	# Restaurar padrões restaura intensidade 2 e todas as 8 fobias marcadas
	panel.restore_defaults()
	if scene.get_user_settings().horror_intensity != 2 or scene._scheduler.get_horror_intensity() != 2:
		printerr("  restore_defaults() deveria restaurar horror_intensity == 2.")
		ok = false
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		if not scene._scheduler.is_phobia_enabled(phobia_id) or not panel.get_phobia_checkbox(phobia_id).button_pressed:
			printerr("  restore_defaults() não reativou fobia '%s'." % phobia_id)
			ok = false

	panel.close_settings()
	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok


func test_temporal_loop_deterministic_stress_phobia_filter_and_zero_orphans() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var s: UserSettings = scene.get_user_settings()
	s.architecture_mode = "tier_2"
	s.event_profile = "full_liminal"
	s.horror_intensity = 3
	s.set_phobia_enabled(PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA, false)
	scene._apply_user_settings()
	_spawn_shelves_sync(scene, 4)
	scene.set_lamp_on(false, false, true)
	scene._scheduler._min_interval_sec = 0.8
	scene._scheduler._max_interval_sec = 1.2
	scene._scheduler.reset_pacing_state()

	var fired_ids: Array[String] = []
	var max_lamp_off_sec: float = 0.0
	for _i: int in range(80):
		var prev_id: String = scene.get_last_triggered_psychological_event_id()
		scene._update_temporal_events(2.0)
		scene._step_psychological_transients(2.0)
		max_lamp_off_sec = maxf(max_lamp_off_sec, scene._lamp_off_elapsed_sec)
		var cur_id: String = scene.get_last_triggered_psychological_event_id()
		if cur_id != prev_id and not cur_id.is_empty():
			fired_ids.append(cur_id)
			var ev_def: Dictionary = PsychologicalEventCatalog.get_event_by_id(cur_id)
			if str(ev_def.get("phobia", "")) == PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA:
				printerr("  Loop temporal disparou fobia desativada 'phonophobia': %s" % cur_id)
				ok = false

	if fired_ids.size() < 5:
		printerr("  Esperados >= 5 eventos no estresse do loop temporal, obtido %d." % fired_ids.size())
		ok = false
	var tension: float = scene.get_psychological_tension()
	if not _is_finite_float(tension) or tension < 0.0 or tension > 1.0:
		printerr("  Tensão fora de [0, 1]: %s" % str(tension))
		ok = false
	if max_lamp_off_sec <= 0.0:
		printerr("  _lamp_off_elapsed_sec deveria crescer com o abajur apagado.")
		ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos detectado: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok
