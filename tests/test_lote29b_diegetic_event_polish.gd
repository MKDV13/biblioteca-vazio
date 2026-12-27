class_name TestLote29bDiegeticEventPolish
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote29b_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote29b_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote29b_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_apocrypha_auto_spawn_uses_tension_at_trigger", "callable": Callable(self, "test_apocrypha_auto_spawn_uses_tension_at_trigger")},
		{"name": "test_taygeta_gallery_watcher_no_teleport", "callable": Callable(self, "test_taygeta_gallery_watcher_no_teleport")},
		{"name": "test_shelf_watcher_presence_eyes_and_stare_hold", "callable": Callable(self, "test_shelf_watcher_presence_eyes_and_stare_hold")},
		{"name": "test_catalog_anti_pollution_overlays_and_diegetic_weights", "callable": Callable(self, "test_catalog_anti_pollution_overlays_and_diegetic_weights")},
		{"name": "test_atmosphere_overlay_soft_cold_flash_and_scheduler_randomize_seed", "callable": Callable(self, "test_atmosphere_overlay_soft_cold_flash_and_scheduler_randomize_seed")},
		{"name": "test_hd4000_budget_and_clean_teardown", "callable": Callable(self, "test_hd4000_budget_and_clean_teardown")},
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
		var sid: String = "src_l29b_%02d" % i
		sources.append(SourceRecord.new(
			sid,
			"Volume Diegético %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-26",
			"user://inexistente_l29b_%02d.pdf" % i,
			2,
			"page",
			"#5C4B3B"
		))
		anchors.append(AnchorRecord.new(
			"anc_l29b_%02d_1" % i,
			sid,
			"page:1",
			"Folha Um",
			"2026-12-26",
			"Registro de teste Lote 29B.",
			["vazio", "lote29b"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l29b_fixture", "2026-12-26T00:00:00Z", sources, anchors)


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


func _spawn_shelves_sync(scene: LibraryVoidScene, count: int) -> void:
	scene._snapshot = _build_fixture_snapshot(count)
	var projections: Array[ShelfProjection] = ShelfQuery.build_all_shelves(scene._snapshot, "by_source", count)
	scene._present_projections(projections, "Teste 29B")
	var guard: int = 0
	while not scene._shelf_cascade_projections.is_empty() and guard < 120:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1


func test_apocrypha_auto_spawn_uses_tension_at_trigger() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	if not is_equal_approx(LibraryVoidScene.APOCRYPHA_AUTO_SPAWN_MIN_TENSION, 0.52):
		printerr("  APOCRYPHA_AUTO_SPAWN_MIN_TENSION esperado 0.52, obtido %.3f." % LibraryVoidScene.APOCRYPHA_AUTO_SPAWN_MIN_TENSION)
		ok = false
	if not is_equal_approx(scene._apocrypha_auto_spawn_cooldown_remaining, 90.0):
		printerr("  Cooldown inicial de auto-spawn esperado 90.0s, obtido %.2f." % scene._apocrypha_auto_spawn_cooldown_remaining)
		ok = false

	# Simula cooldown inicial expirado e tensão já reduzida após disparo de evento
	scene._apocrypha_auto_spawn_cooldown_remaining = 0.0
	scene._scheduler.set_tension(0.18)

	var high_tension_ev: Dictionary = PsychologicalEventCatalog.get_event_by_id("nycto_blackout_blink")
	high_tension_ev["tension_at_trigger"] = 0.78
	if not scene._can_auto_spawn_apocrypha_for_event(high_tension_ev, false):
		printerr("  Evento int=3 com tension_at_trigger=0.78 deveria permitir auto-spawn mesmo após tensão cair para 0.18.")
		ok = false

	# Evento int=1 não deve habilitar auto-spawn
	var low_int_ev: Dictionary = PsychologicalEventCatalog.get_event_by_id("nycto_filament_sigh")
	low_int_ev["tension_at_trigger"] = 0.90
	if scene._can_auto_spawn_apocrypha_for_event(low_int_ev, false):
		printerr("  Evento de intensidade 1 não deveria disparar auto-spawn apócrifo.")
		ok = false

	# Tensão no disparo abaixo de 0.52 não deve habilitar
	var low_tension_ev: Dictionary = PsychologicalEventCatalog.get_event_by_id("auto_shelf_book_fall")
	low_tension_ev["tension_at_trigger"] = 0.45
	if scene._can_auto_spawn_apocrypha_for_event(low_tension_ev, false):
		printerr("  Evento com tension_at_trigger=0.45 (<0.52) não deveria habilitar auto-spawn.")
		ok = false

	# Valida spawn efetivo e reset de cooldown para 240.0s
	if not scene.spawn_apocryphal_book():
		printerr("  spawn_apocryphal_book() falhou.")
		ok = false
	elif not scene.has_active_apocryphal_drop():
		printerr("  has_active_apocryphal_drop() deveria ser true após spawn.")
		ok = false
	elif not is_equal_approx(scene._apocrypha_auto_spawn_cooldown_remaining, 240.0):
		printerr("  Cooldown pós-spawn esperado 240.0s, obtido %.2f." % scene._apocrypha_auto_spawn_cooldown_remaining)
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_taygeta_gallery_watcher_no_teleport() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var s: UserSettings = scene.get_user_settings()
	s.architecture_mode = "tier_2"
	scene._apply_user_settings()
	_spawn_shelves_sync(scene, 4)

	scene._trigger_shelf_watcher_event(false, true)
	var watcher: ShelfWatcher = scene._active_watcher
	if watcher == null or watcher.name != "TaygetaGalleryWatcher":
		printerr("  Esperado TaygetaGalleryWatcher ativo com Taygeta tier_2.")
		_dispose_scene_headless(scene)
		_remove_file(TMP_SETTINGS_PATH)
		_remove_file(TMP_READING_PATH)
		_remove_file(TMP_APOCRYPHA_PATH)
		return false

	var spawn_pos: Vector3 = watcher.position
	var spawn_radius: float = Vector2(spawn_pos.x, spawn_pos.z).length()
	if spawn_radius <= 4.0 or absf(spawn_pos.y - 3.65) > 0.05:
		printerr("  Posição inicial da galeria inválida: %s (r=%.2f)." % [str(spawn_pos), spawn_radius])
		ok = false

	watcher.appear()
	var after_pos: Vector3 = watcher.position
	if after_pos.distance_to(spawn_pos) > 0.001:
		printerr("  appear() alterou self.position do TaygetaGalleryWatcher: %s -> %s." % [str(spawn_pos), str(after_pos)])
		ok = false

	if watcher._head_pivot == null or absf(watcher._head_pivot.position.x) < 0.15:
		printerr("  appear() não animou _head_pivot.position.x localmente.")
		ok = false

	var world_peek: Vector3 = scene._get_watcher_world_position(watcher)
	var world_radius: float = Vector2(world_peek.x, world_peek.z).length()
	if world_radius <= 4.0 or absf(world_peek.y - 3.65) > 0.05:
		printerr("  Posição mundial de espiada fora da galeria: %s (r=%.2f)." % [str(world_peek), world_radius])
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_shelf_watcher_presence_eyes_and_stare_hold() -> bool:
	var ok: bool = true
	if ShelfWatcher.MAX_LIFETIME_SEC < 10.0:
		printerr("  ShelfWatcher.MAX_LIFETIME_SEC esperado >= 10.0, obtido %.2f." % ShelfWatcher.MAX_LIFETIME_SEC)
		ok = false
	if absf(ShelfWatcher.STARE_HOLD_SEC - 0.40) > 0.001:
		printerr("  ShelfWatcher.STARE_HOLD_SEC esperado 0.40, obtido %.2f." % ShelfWatcher.STARE_HOLD_SEC)
		ok = false

	var watcher: ShelfWatcher = ShelfWatcher.new()
	watcher.configure(1.0, 0.9, 0.4, 1.8)
	var base_pos: Vector3 = watcher.position
	watcher.appear()

	if watcher.position.distance_to(base_pos) > 0.001:
		printerr("  appear() não deveria mover self.position.")
		ok = false

	var eye_l: MeshInstance3D = watcher.find_child("Eye_L", true, false) as MeshInstance3D
	var eye_r: MeshInstance3D = watcher.find_child("Eye_R", true, false) as MeshInstance3D
	if eye_l == null or eye_r == null:
		printerr("  Olhos Eye_L / Eye_R não encontrados.")
		ok = false
	else:
		var mat_l: StandardMaterial3D = eye_l.material_override as StandardMaterial3D
		if mat_l == null or mat_l.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED or mat_l.albedo_color.r < 0.80:
			printerr("  Contraste/shading dos olhos insuficiente: %s." % str(mat_l.albedo_color if mat_l != null else Color.BLACK))
			ok = false

	# Avistamento sem zoom_vanish segura encarada por STARE_HOLD_SEC
	watcher.notify_spotted(false)
	if not watcher.is_spotted_staring() or watcher.is_retreating():
		printerr("  notify_spotted(false) deveria entrar em is_spotted_staring() sem recuar imediatamente.")
		ok = false

	watcher.advance_lifetime(0.20)
	if not watcher.is_spotted_staring() or watcher.is_retreating():
		printerr("  Após 0.20s (< 0.40s), ShelfWatcher deveria continuar encarando.")
		ok = false

	var triggered_retreat: bool = watcher.advance_lifetime(0.25)
	if not triggered_retreat or not watcher.is_retreating() or watcher.is_spotted_staring():
		printerr("  Após >= 0.40s, ShelfWatcher deveria encerrar encarada e recuar.")
		ok = false

	# Novo watcher: immediate_retreat=true recua na hora
	var instant_watcher: ShelfWatcher = ShelfWatcher.new()
	instant_watcher.configure(-1.0, 0.9, 0.4, 1.8)
	instant_watcher.appear()
	instant_watcher.notify_spotted(true)
	if not instant_watcher.is_retreating() or instant_watcher.is_spotted_staring():
		printerr("  notify_spotted(true) deveria recuar imediatamente.")
		ok = false

	watcher.free()
	instant_watcher.free()
	return ok


func test_catalog_anti_pollution_overlays_and_diegetic_weights() -> bool:
	var all_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events()
	if all_events.size() != 72:
		printerr("  Esperado 72 eventos no catálogo, obtido %d." % all_events.size())
		return false

	var overlay_count: int = 0
	var diegetic_weight: float = 0.0
	var abstract_weight: float = 0.0
	var standard_ctx: Dictionary = {
		"events_enabled": true,
		"sound_enabled": true,
		"modal_open": false,
		"lamp_on": true,
		"lamp_off": false,
		"has_shelves": true,
		"has_fall_candidate": true,
		"has_nudge_candidate": true,
		"taygeta_active": true,
		"zooming": false,
		"desk_book_open": true,
		"has_postits": true,
		"idle_sec": 0.0,
		"walking": false,
	}
	var defaults: Dictionary = PsychologicalEventCatalog.get_default_enabled_phobias()

	for ev: Dictionary in all_events:
		var ev_id: String = str(ev.get("id", ""))
		var params: Dictionary = ev.get("params", {}) as Dictionary
		var overlay_eff: String = str(params.get("overlay_effect", "")).strip_edges()
		if not overlay_eff.is_empty():
			overlay_count += 1

		var ch: String = str(ev.get("channel", ""))
		var lvl: int = int(ev.get("intensity", 1))
		var w: float = float(ev.get("weight", 0.0))
		if w <= 0.0:
			printerr("  Peso inválido (<= 0) em '%s'." % ev_id)
			return false

		# Eventos físicos/sutis que devem ficar sem overlay
		if (
			ev_id in [
				"scopo_peripheral_glimpse",
				"scopo_shelf_watcher_peek",
				"scopo_gallery_silhouette",
				"auto_shelf_book_fall",
				"auto_postit_relocate",
				"phono_triple_knock",
				"phono_knock_under_desk",
				"nycto_lamp_stutter_crackle",
				"cog_subliminal_whisper_toast",
			]
			and not overlay_eff.is_empty()
		):
			printerr("  Evento diegético/sutil '%s' não deveria disparar overlay_effect='%s'." % [ev_id, overlay_eff])
			return false

		if PsychologicalEventCatalog.is_event_eligible(ev, standard_ctx, 3, defaults):
			if ch in ["watcher", "shelf", "desk", "lamp"]:
				diegetic_weight += w
			elif ch in ["hud", "environment"]:
				abstract_weight += w

		if lvl <= 2 and ch in ["watcher", "shelf", "desk", "audio", "lamp", "dust", "hud"] and not overlay_eff.is_empty():
			printerr("  Evento nível %d no canal '%s' ('%s') ainda possui overlay_effect='%s'." % [lvl, ch, ev_id, overlay_eff])
			return false

	if overlay_count > 28:
		printerr("  Muitos eventos ainda usam overlay_effect: %d/72 (limite <= 28)." % overlay_count)
		return false

	if diegetic_weight <= abstract_weight:
		printerr("  Peso diegético (%.2f) deveria superar o abstrato (%.2f)." % [diegetic_weight, abstract_weight])
		return false

	return true


func test_atmosphere_overlay_soft_cold_flash_and_scheduler_randomize_seed() -> bool:
	var overlay: AtmosphereOverlay = AtmosphereOverlay.new()
	overlay._ready()
	var ok: bool = true

	var mat: ShaderMaterial = overlay.get_shader_material()
	if mat == null or mat.shader == null:
		printerr("  AtmosphereOverlay sem ShaderMaterial.")
		overlay.free()
		return false

	var code: String = mat.shader.code
	if code.contains("cold_flash * 0.20") or code.contains("cold_flash * 0.55"):
		printerr("  Shader ainda contém valores antigos agressivos de cold_flash (0.20 / 0.55).")
		ok = false
	if not code.contains("cold_flash * 0.09") or not code.contains("cold_flash * 0.32"):
		printerr("  Shader deveria conter valores suavizados cold_flash * 0.09 e cold_flash * 0.32.")
		ok = false

	for uniform_name: String in ["pulse_vignette", "tunnel_squeeze", "cold_flash", "peripheral_tremor"]:
		if not code.contains("uniform float " + uniform_name):
			printerr("  Uniform '%s' ausente no shader." % uniform_name)
			ok = false

	overlay.trigger_visual_pulse(AtmosphereOverlay.PULSE_COLD_FLASH, 0.8, 0.5)
	if absf(overlay.get_active_pulse_strength(AtmosphereOverlay.PULSE_COLD_FLASH) - 0.8) > 0.001:
		printerr("  trigger_visual_pulse(cold_flash) não atualizou força.")
		ok = false
	overlay.clear_visual_pulses()
	overlay.free()

	# Scheduler default: janela psicológica 34..60s, legada 18..34s
	var sched_default: AtmosphereScheduler = AtmosphereScheduler.new()
	if sched_default._psych_cooldown_remaining < AtmosphereScheduler.PSYCH_DEFAULT_MIN_INTERVAL_SEC - 0.001 or sched_default._psych_cooldown_remaining > AtmosphereScheduler.PSYCH_DEFAULT_MAX_INTERVAL_SEC + 0.001:
		printerr("  Timer psicológico default fora de [34, 60]: %.2f." % sched_default._psych_cooldown_remaining)
		ok = false
	if sched_default.get_time_until_next() < AtmosphereScheduler.DEFAULT_MIN_INTERVAL_SEC - 0.001 or sched_default.get_time_until_next() > AtmosphereScheduler.DEFAULT_MAX_INTERVAL_SEC + 0.001:
		printerr("  Timer legado default fora de [18, 34]: %.2f." % sched_default.get_time_until_next())
		ok = false

	# Determinismo com seed explícita preservado
	var det_a: AtmosphereScheduler = AtmosphereScheduler.new(4242, 1.0, 2.0)
	var det_b: AtmosphereScheduler = AtmosphereScheduler.new(4242, 1.0, 2.0)
	if not is_equal_approx(det_a._psych_cooldown_remaining, det_b._psych_cooldown_remaining):
		printerr("  Seed explícita não manteve determinismo no timer psicológico.")
		ok = false

	# randomize_seed() não quebra limites do scheduler
	sched_default.randomize_seed()
	if sched_default._psych_cooldown_remaining < AtmosphereScheduler.PSYCH_DEFAULT_MIN_INTERVAL_SEC - 0.001 or sched_default._psych_cooldown_remaining > AtmosphereScheduler.PSYCH_DEFAULT_MAX_INTERVAL_SEC + 0.001:
		printerr("  Timer psicológico após randomize_seed() fora de [34, 60]: %.2f." % sched_default._psych_cooldown_remaining)
		ok = false

	return ok


func test_hd4000_budget_and_clean_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var s: UserSettings = scene.get_user_settings()
	s.architecture_mode = "tier_2"
	s.horror_intensity = 3
	scene._apply_user_settings()
	_spawn_shelves_sync(scene, 4)

	scene._trigger_shelf_watcher_event(false, true)
	scene._update_temporal_events(0.1)
	scene.trigger_psychological_event_by_id("nycto_blackout_blink")
	scene.trigger_psychological_event_by_id("auto_shelf_book_fall")
	scene.spawn_apocryphal_book("apoc_event_blackout")
	for _i: int in range(30):
		scene._step_psychological_transients(0.1)

	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado: %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos no Lote 29B: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
