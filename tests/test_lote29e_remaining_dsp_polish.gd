class_name TestLote29eRemainingDspPolish
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote29e_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote29e_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote29e_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_reformed_4_cues_pcm_integrity_and_distinctness", "callable": Callable(self, "test_reformed_4_cues_pcm_integrity_and_distinctness")},
		{"name": "test_eerie_exhale_organic_attack_and_high_freq_air_presence", "callable": Callable(self, "test_eerie_exhale_organic_attack_and_high_freq_air_presence")},
		{"name": "test_catalog_eerie_exhale_reuse_cut_and_invariants", "callable": Callable(self, "test_catalog_eerie_exhale_reuse_cut_and_invariants")},
		{"name": "test_all_10_cues_coverage_prewarm_and_zero_orphans", "callable": Callable(self, "test_all_10_cues_coverage_prewarm_and_zero_orphans")},
		{"name": "test_library_void_scene_integrated_dispatch_and_teardown", "callable": Callable(self, "test_library_void_scene_integrated_dispatch_and_teardown")},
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


func _dispose_audio_player(player: VoidAudioPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	player._exit_tree()
	player.free()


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


func _validate_psych_pcm(
	stream: AudioStreamWAV,
	label: String,
	min_duration_sec: float = 0.0
) -> bool:
	if stream == null:
		printerr("  [%s] Stream nulo." % label)
		return false
	if stream.format != AudioStreamWAV.FORMAT_16_BITS:
		printerr("  [%s] Formato esperado 16-bit." % label)
		return false
	if stream.mix_rate != VoidAudioPlayer.MIX_RATE:
		printerr("  [%s] mix_rate inesperado: %d" % [label, stream.mix_rate])
		return false
	var pcm: PackedByteArray = stream.data
	if pcm.size() < 200 or (pcm.size() % 2) != 0:
		printerr("  [%s] Tamanho PCM inválido: %d" % [label, pcm.size()])
		return false
	var sample_count: int = int(pcm.size() / 2)
	var duration_sec: float = float(sample_count) / float(VoidAudioPlayer.MIX_RATE)
	if min_duration_sec > 0.0 and duration_sec < min_duration_sec:
		printerr("  [%s] Duração curta demais: %.3fs (< %.3fs)" % [label, duration_sec, min_duration_sec])
		return false

	var peak: float = 0.0
	var sum_val: float = 0.0
	for i: int in range(sample_count):
		var norm: float = float(pcm.decode_s16(i * 2)) / 32767.0
		if is_nan(norm) or is_inf(norm):
			printerr("  [%s] Sample NaN/INF no índice %d." % [label, i])
			return false
		peak = maxf(peak, absf(norm))
		sum_val += norm
	if peak <= 0.05 or peak > 0.851:
		printerr("  [%s] Pico fora de (0.05, 0.851]: %.4f" % [label, peak])
		return false
	var dc: float = absf(sum_val / float(sample_count))
	if dc >= 0.02:
		printerr("  [%s] DC offset residual elevado: %.5f (>= 0.02)" % [label, dc])
		return false
	var first_s: float = absf(float(pcm.decode_s16(0)) / 32767.0)
	var last_s: float = absf(float(pcm.decode_s16((sample_count - 1) * 2)) / 32767.0)
	if first_s > 0.02 or last_s > 0.02:
		printerr("  [%s] Fade nas bordas ausente (first=%.4f last=%.4f)" % [label, first_s, last_s])
		return false
	return true


func _compute_ratio_rms(stream: AudioStreamWAV, start_ratio: float, end_ratio: float) -> float:
	var pcm: PackedByteArray = stream.data
	var total: int = int(pcm.size() / 2)
	var i0: int = clampi(int(round(start_ratio * float(total))), 0, total)
	var i1: int = clampi(int(round(end_ratio * float(total))), i0, total)
	var n: int = maxi(i1 - i0, 1)
	var sum_sq: float = 0.0
	for i: int in range(i0, i1):
		var s: float = float(pcm.decode_s16(i * 2)) / 32767.0
		sum_sq += s * s
	return sqrt(sum_sq / float(n))


func _compute_hp_rms(stream: AudioStreamWAV, cutoff_hz: float) -> float:
	var pcm: PackedByteArray = stream.data
	var total: int = int(pcm.size() / 2)
	if total < 2:
		return 0.0
	var alpha: float = VoidAudioPlayer.compute_one_pole_alpha(cutoff_hz, VoidAudioPlayer.MIX_RATE)
	var lp: float = 0.0
	var sum_sq: float = 0.0
	for i: int in range(total):
		var s: float = float(pcm.decode_s16(i * 2)) / 32767.0
		lp = lerpf(lp, s, alpha)
		var hp: float = s - lp
		sum_sq += hp * hp
	return sqrt(sum_sq / float(total))


func test_reformed_4_cues_pcm_integrity_and_distinctness() -> bool:
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	var cues: Array[String] = ["eerie_exhale", "whisper_paper", "heavy_scrape", "abyss_infrasound"]
	var streams: Array[AudioStreamWAV] = []

	for cue: String in cues:
		var stream: AudioStreamWAV = player.get_psychological_cue_stream(cue)
		if not _validate_psych_pcm(stream, cue, 0.80):
			ok = false
		streams.append(stream)

	for i: int in range(streams.size()):
		for j: int in range(i + 1, streams.size()):
			if streams[i] != null and streams[j] != null and streams[i].data == streams[j].data:
				printerr("  Cues '%s' e '%s' geraram PCM idêntico." % [cues[i], cues[j]])
				ok = false

	_dispose_audio_player(player)
	return ok


func test_eerie_exhale_organic_attack_and_high_freq_air_presence() -> bool:
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	var stream: AudioStreamWAV = player.get_psychological_cue_stream("eerie_exhale")
	if not _validate_psych_pcm(stream, "eerie_exhale", 1.20):
		_dispose_audio_player(player)
		return false

	var early_rms: float = _compute_ratio_rms(stream, 0.0, 0.12)
	var mid_rms: float = _compute_ratio_rms(stream, 0.25, 0.55)
	if early_rms >= mid_rms * 0.65:
		printerr("  [eerie_exhale] Ataque rápido demais (early_rms=%.4f mid_rms=%.4f)." % [early_rms, mid_rms])
		ok = false

	var total_rms: float = _compute_ratio_rms(stream, 0.0, 1.0)
	var hp_1500_rms: float = _compute_hp_rms(stream, 1500.0)
	var hp_ratio: float = hp_1500_rms / maxf(total_rms, 0.0001)
	if hp_1500_rms <= 0.012 or hp_ratio < 0.15:
		printerr("  [eerie_exhale] Ar fricativo >1.5kHz insuficiente (hp_rms=%.4f total_rms=%.4f ratio=%.3f)." % [hp_1500_rms, total_rms, hp_ratio])
		ok = false

	_dispose_audio_player(player)
	return ok


func test_catalog_eerie_exhale_reuse_cut_and_invariants() -> bool:
	var all_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events()
	if all_events.size() != 72:
		printerr("  Esperado 72 eventos, obtido %d." % all_events.size())
		return false
	if PsychologicalEventCatalog.get_all_phobias().size() != 8:
		printerr("  Esperado 8 fobias.")
		return false

	var ok: bool = true
	var overlay_count: int = 0
	var cue_counts: Dictionary = {}
	var expected_cues: Array[String] = VoidAudioPlayer.get_psychological_cue_types()
	for c: String in expected_cues:
		cue_counts[c] = 0

	var eerie_users: Array[String] = []
	var must_be_cleared: Array[String] = [
		"scopo_silent_neck_chill",
		"nycto_outer_dark_creep",
		"scopo_desk_shoulder_shadow",
		"claustro_fog_breath_in",
	]

	for ev: Dictionary in all_events:
		var ev_id: String = str(ev.get("id", ""))
		var params: Dictionary = ev.get("params", {}) as Dictionary
		var cue: String = str(params.get("sfx_cue", "")).strip_edges().to_lower()
		var overlay_eff: String = str(params.get("overlay_effect", "")).strip_edges()
		if not overlay_eff.is_empty():
			overlay_count += 1

		if must_be_cleared.has(ev_id) and not cue.is_empty():
			printerr("  Evento '%s' deveria ter sfx_cue == '', encontrado '%s'." % [ev_id, cue])
			ok = false

		if not cue.is_empty():
			if not expected_cues.has(cue):
				printerr("  Evento '%s' referencia cue desconhecido '%s'." % [ev_id, cue])
				ok = false
			else:
				cue_counts[cue] = int(cue_counts[cue]) + 1
			if cue == "eerie_exhale":
				eerie_users.append(ev_id)

	if overlay_count > 28:
		printerr("  Excesso de overlays no catálogo: %d/72 (limite <= 28)." % overlay_count)
		ok = false

	for c: String in expected_cues:
		var cnt: int = int(cue_counts.get(c, 0))
		if cnt < 1:
			printerr("  Cue '%s' não é referenciado por nenhum evento." % c)
			ok = false

	if eerie_users.size() != 2 or not eerie_users.has("scopo_behind_breath") or not eerie_users.has("phono_close_ear_exhale"):
		printerr("  eerie_exhale deveria ser usado exclusivamente em scopo_behind_breath e phono_close_ear_exhale; obtido: %s" % str(eerie_users))
		ok = false

	return ok


func test_all_10_cues_coverage_prewarm_and_zero_orphans() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	if not player.is_audio_prewarm_ready():
		printerr("  flush_prewarm_sync() não concluiu prewarm.")
		ok = false
	if not player._psych_sfx_cache.is_empty():
		printerr("  _psych_sfx_cache deveria iniciar vazio antes da síntese lazy.")
		ok = false

	var expected_cues: Array[String] = VoidAudioPlayer.get_psychological_cue_types()
	if expected_cues.size() != 10:
		printerr("  Esperado 10 cues psicológicos, obtido %d." % expected_cues.size())
		ok = false

	for cue: String in expected_cues:
		var s1: AudioStreamWAV = player.get_psychological_cue_stream(cue)
		var s2: AudioStreamWAV = player.get_psychological_cue_stream(cue)
		if s1 == null or s1 != s2:
			printerr("  Cache lazy inconsistente para cue '%s'." % cue)
			ok = false
			continue
		if not _validate_psych_pcm(s1, cue, 0.20):
			ok = false

	_dispose_audio_player(player)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos no VoidAudioPlayer: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	return ok


func test_library_void_scene_integrated_dispatch_and_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	var audio: VoidAudioPlayer = scene._audio_player

	audio._psych_sfx_cache.clear()
	if not scene.trigger_psychological_event_by_id("scopo_silent_neck_chill"):
		printerr("  Falha ao disparar scopo_silent_neck_chill.")
		ok = false
	if audio._psych_sfx_cache.has("eerie_exhale"):
		printerr("  scopo_silent_neck_chill não deveria carregar eerie_exhale no cache.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado após scopo_silent_neck_chill: %d." % _count_dynamic_lights(scene))
		ok = false

	var events: Array[String] = [
		"scopo_behind_breath",
		"phono_close_ear_exhale",
		"phono_heavy_drag_aisle",
		"mega_distant_vault_hum",
	]
	for ev_id: String in events:
		if not scene.trigger_psychological_event_by_id(ev_id):
			printerr("  Falha ao disparar evento '%s'." % ev_id)
			ok = false
		if ev_id == "scopo_behind_breath" and not audio._psych_sfx_cache.has("eerie_exhale"):
			printerr("  scopo_behind_breath deveria carregar eerie_exhale no cache.")
			ok = false
		if _count_dynamic_lights(scene) != 1:
			printerr("  Orçamento de luz dinâmica violado após '%s': %d." % [ev_id, _count_dynamic_lights(scene)])
			ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos na LibraryVoidScene: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
