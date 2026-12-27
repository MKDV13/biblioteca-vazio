class_name TestLote31dZoomAndMasterVolume
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote31d_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote31d_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote31d_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_max_zoom_ceiling_safe_fov_and_sensitivity", "callable": Callable(self, "test_max_zoom_ceiling_safe_fov_and_sensitivity")},
		{"name": "test_master_volume_boost_mute_safety_and_29f_pcm_preserved", "callable": Callable(self, "test_master_volume_boost_mute_safety_and_29f_pcm_preserved")},
		{"name": "test_hd4000_budget_single_light_and_zero_orphans", "callable": Callable(self, "test_hd4000_budget_single_light_and_zero_orphans")},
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


func _make_wheel_event(button_index: MouseButton) -> InputEventMouseButton:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = button_index
	return ev


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _compute_pcm_peak(stream: AudioStreamWAV) -> float:
	if stream == null or stream.data.size() < 2:
		return 0.0
	var pcm: PackedByteArray = stream.data
	var sample_count: int = int(pcm.size() / 2)
	var peak: float = 0.0
	for i: int in range(sample_count):
		var norm: float = float(pcm.decode_s16(i * 2)) / 32767.0
		if is_nan(norm) or is_inf(norm):
			return -1.0
		peak = maxf(peak, absf(norm))
	return peak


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


func test_max_zoom_ceiling_safe_fov_and_sensitivity() -> bool:
	var ok: bool = true

	# Matemática pura de teto de zoom e piso seguro de FOV
	var min_fov_62: float = DeskTactileMath.compute_target_min_fov_deg(62.0)
	var mag_62: float = DeskTactileMath.compute_zoom_magnification(62.0, min_fov_62)
	if min_fov_62 < 14.0 or min_fov_62 > 16.5:
		printerr("  min_fov_62 fora de [14.0, 16.5]: %.3f" % min_fov_62)
		ok = false
	if absf(mag_62 - 4.5) > 0.08:
		printerr("  mag_62 esperado ~4.5x, obtido %.3fx." % mag_62)
		ok = false

	var min_fov_50: float = DeskTactileMath.compute_target_min_fov_deg(50.0)
	if min_fov_50 < DeskTactileMath.MIN_SAFE_ZOOM_FOV_DEG - 0.001:
		printerr("  min_fov_50 violou piso seguro %.1f°: %.3f°" % [DeskTactileMath.MIN_SAFE_ZOOM_FOV_DEG, min_fov_50])
		ok = false

	var min_fov_nan: float = DeskTactileMath.compute_target_min_fov_deg(NAN)
	if is_nan(min_fov_nan) or is_inf(min_fov_nan) or min_fov_nan < DeskTactileMath.MIN_SAFE_ZOOM_FOV_DEG:
		printerr("  compute_target_min_fov_deg(NAN) retornou valor inválido: %.3f" % min_fov_nan)
		ok = false

	var zoom_fov_full: float = DeskTactileMath.compute_zoom_fov(62.0, 1.0, min_fov_62)
	if absf(zoom_fov_full - min_fov_62) > 0.001:
		printerr("  compute_zoom_fov em 1.0 divergente: %.3f vs %.3f" % [zoom_fov_full, min_fov_62])
		ok = false

	var sens_zoomed: float = DeskTactileMath.compute_zoom_sensitivity_scale(62.0, min_fov_62)
	if sens_zoomed > 0.30 or sens_zoomed < DeskTactileMath.MIN_SENSITIVITY_SCALE - 0.001:
		printerr("  Escala de sensibilidade em zoom máximo inesperada: %.3f" % sens_zoomed)
		ok = false

	# Integração real na LibraryVoidScene
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var scene: LibraryVoidScene = _boot_scene_headless()

	for _i: int in range(10):
		scene._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	for _i: int in range(40):
		scene._process(0.05)

	var zoom_lvl: float = scene.get_zoom_level()
	var zoom_mag: float = scene.get_zoom_factor()
	var cam_fov: float = scene._camera.fov if scene._camera != null else 0.0
	var cam_near: float = scene._camera.near if scene._camera != null else 0.0

	if zoom_lvl < 0.99:
		printerr("  10 scrolls deveriam saturar zoom_level em ~1.0, obtido %.3f." % zoom_lvl)
		ok = false
	if zoom_mag < 4.4 or zoom_mag > 4.6:
		printerr("  zoom_factor máximo esperado em [4.4, 4.6], obtido %.3fx." % zoom_mag)
		ok = false
	if cam_fov < 14.0 or cam_fov > 16.5:
		printerr("  camera.fov em zoom máximo fora de [14.0, 16.5]: %.3f°" % cam_fov)
		ok = false
	if cam_near <= 0.0 or cam_near > 0.05:
		printerr("  camera.near inesperado para leitura de perto: %.4f" % cam_near)
		ok = false
	if not scene._hud.is_zoom_indicator_visible():
		printerr("  Badge de zoom deveria estar visível em zoom máximo.")
		ok = false
	elif scene._hud.get_zoom_indicator_text() != "4.5×":
		printerr("  Texto do badge esperado '4.5×', obtido '%s'." % scene._hud.get_zoom_indicator_text())
		ok = false

	# Mesmo com offset psicológico negativo máximo, FOV respeita piso seguro (>= 13.0°)
	scene._trigger_psych_camera_offset(-4.5, 0.0, 2.0)
	if scene._camera.fov < 13.0:
		printerr("  FOV com offset psicológico caiu abaixo de 13.0°: %.3f°" % scene._camera.fov)
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_master_volume_boost_mute_safety_and_29f_pcm_preserved() -> bool:
	var ok: bool = true

	if not is_equal_approx(VoidAudioPlayer.MASTER_GAIN_BOOST_DB, 6.0):
		printerr("  MASTER_GAIN_BOOST_DB esperado 6.0, obtido %.3f." % VoidAudioPlayer.MASTER_GAIN_BOOST_DB)
		ok = false

	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	# Volume padrão (0.85) com boost +6.0 dB
	var expected_default_master_db: float = linear_to_db(VoidAudioPlayer.DEFAULT_MASTER_VOLUME) + 6.0
	var actual_default_master_db: float = player.get_effective_master_gain_db()
	if absf(actual_default_master_db - expected_default_master_db) > 0.05:
		printerr("  Master gain dB padrão divergente: %.3f vs %.3f" % [actual_default_master_db, expected_default_master_db])
		ok = false

	var expected_default_ambient_db: float = VoidAudioPlayer.AMBIENT_VOLUME_DB + expected_default_master_db
	if absf(player._ambient_player.volume_db - expected_default_ambient_db) > 0.05:
		printerr("  Ambient volume_db padrão divergente: %.3f vs %.3f" % [player._ambient_player.volume_db, expected_default_ambient_db])
		ok = false

	player.play_page_turn_foley(1)
	var expected_turn_db: float = clampf(
		VoidAudioPlayer.SFX_VOLUME_DB - 5.5 + expected_default_master_db,
		VoidAudioPlayer.SILENT_MASTER_VOLUME_DB,
		VoidAudioPlayer.MAX_EFFECTIVE_VOLUME_DB
	)
	var turn_p2d: AudioStreamPlayer = player._sfx_2d_pool[0]
	if absf(turn_p2d.volume_db - expected_turn_db) > 0.05:
		printerr("  page_turn volume_db divergente: %.3f vs %.3f" % [turn_p2d.volume_db, expected_turn_db])
		ok = false
	if turn_p2d.volume_db > VoidAudioPlayer.MAX_EFFECTIVE_VOLUME_DB + 0.001:
		printerr("  page_turn volume_db excedeu teto anti-clipping: %.3f" % turn_p2d.volume_db)
		ok = false

	player.play_psychological_sfx_3d("wood_creak", Vector3(1.0, 1.0, -2.0), 1.0)
	var expected_creak_db: float = clampf(
		VoidAudioPlayer.SFX_VOLUME_DB - 1.5 + expected_default_master_db,
		VoidAudioPlayer.SILENT_MASTER_VOLUME_DB,
		VoidAudioPlayer.MAX_EFFECTIVE_VOLUME_DB
	)
	var creak_p3d: AudioStreamPlayer3D = player._sfx_3d_pool[0]
	if absf(creak_p3d.volume_db - expected_creak_db) > 0.05:
		printerr("  wood_creak 3D volume_db divergente: %.3f vs %.3f" % [creak_p3d.volume_db, expected_creak_db])
		ok = false
	if creak_p3d.volume_db > VoidAudioPlayer.MAX_EFFECTIVE_VOLUME_DB + 0.001:
		printerr("  wood_creak 3D volume_db excedeu teto anti-clipping: %.3f" % creak_p3d.volume_db)
		ok = false

	# Volume máximo (1.0): boost +6.0 dB e teto anti-clipping respeitado
	player.set_master_volume(1.0)
	if absf(player.get_effective_master_gain_db() - 6.0) > 0.05:
		printerr("  Master gain dB em 1.0 esperado 6.0, obtido %.3f" % player.get_effective_master_gain_db())
		ok = false
	if absf(player._ambient_player.volume_db - (-17.0)) > 0.05:
		printerr("  Ambient volume_db em 1.0 esperado -17.0, obtido %.3f" % player._ambient_player.volume_db)
		ok = false

	player.play_psychological_sfx_2d("heartbeat", 1.5)
	var hb_p2d: AudioStreamPlayer = player._sfx_2d_pool[1]
	if hb_p2d.volume_db > VoidAudioPlayer.MAX_EFFECTIVE_VOLUME_DB + 0.001:
		printerr("  heartbeat 2D em escala 1.5 excedeu teto anti-clipping: %.3f" % hb_p2d.volume_db)
		ok = false
	if player.get_effective_channel_volume_db(0.0) > VoidAudioPlayer.MAX_EFFECTIVE_VOLUME_DB + 0.001:
		printerr("  get_effective_channel_volume_db(0.0) excedeu teto anti-clipping.")
		ok = false

	# Volume zerado (0.0): todos os canais permanecem mudos
	player.set_master_volume(0.0)
	if player.get_effective_master_gain_db() > VoidAudioPlayer.SILENT_MASTER_VOLUME_DB + 0.01:
		printerr("  Master gain dB com volume 0.0 não ficou mudo: %.3f" % player.get_effective_master_gain_db())
		ok = false
	if player._ambient_player.volume_db > VoidAudioPlayer.SILENT_MASTER_VOLUME_DB + 0.01:
		printerr("  Ambient não ficou mudo com volume 0.0: %.3f" % player._ambient_player.volume_db)
		ok = false
	for p2d: AudioStreamPlayer in player._sfx_2d_pool:
		if p2d.volume_db > VoidAudioPlayer.SILENT_MASTER_VOLUME_DB + 0.01:
			printerr("  Canal 2D não ficou mudo com volume 0.0: %.3f" % p2d.volume_db)
			ok = false
	for p3d: AudioStreamPlayer3D in player._sfx_3d_pool:
		if p3d.volume_db > VoidAudioPlayer.SILENT_MASTER_VOLUME_DB + 0.01:
			printerr("  Canal 3D não ficou mudo com volume 0.0: %.3f" % p3d.volume_db)
			ok = false

	# Preservação dos picos PCM do Lote 29F
	var peak_limits: Dictionary = {
		"page_turn_fwd": {"stream": player.get_page_turn_stream(1), "max": 0.65},
		"lectern_slide_in": {"stream": player.get_lectern_slide_stream(true), "max": 0.65},
		"wood_creak": {"stream": player.get_psychological_cue_stream("wood_creak"), "max": 0.65},
		"eerie_exhale": {"stream": player.get_psychological_cue_stream("eerie_exhale"), "max": 0.48},
	}
	for cue_name: String in peak_limits.keys():
		var entry: Dictionary = peak_limits[cue_name] as Dictionary
		var peak: float = _compute_pcm_peak(entry["stream"] as AudioStreamWAV)
		var max_allowed: float = float(entry["max"])
		if peak <= 0.05 or peak > max_allowed:
			printerr("  Pico PCM 29F alterado em '%s': %.4f (esperado (0.05, %.2f])" % [cue_name, peak, max_allowed])
			ok = false

	player._exit_tree()
	player.free()
	return ok


func test_hd4000_budget_single_light_and_zero_orphans() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var light_count: int = _count_dynamic_lights(scene)
	if light_count != 1:
		printerr("  Orçamento HD 4000 violado: dynamic_light_count=%d (esperado 1)." % light_count)
		ok = false

	scene.set_scroll_zoom_level(1.0)
	for _i: int in range(30):
		scene._process(0.05)

	if scene._audio_player != null:
		scene._audio_player.set_master_volume(1.0)
		scene._audio_player.play_page_turn_foley(1)
		scene._audio_player.play_psychological_sfx_3d("wood_creak", Vector3(1.5, 1.0, -2.0), 1.0)
		scene._audio_player.set_master_volume(0.0)
		scene._audio_player.set_master_volume(VoidAudioPlayer.DEFAULT_MASTER_VOLUME)

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos detectado: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	return ok
