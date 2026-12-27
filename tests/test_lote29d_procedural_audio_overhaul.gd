class_name TestLote29dProceduralAudioOverhaul
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote29d_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote29d_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote29d_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_lamp_audio_family_prewarm_and_dedicated_streams", "callable": Callable(self, "test_lamp_audio_family_prewarm_and_dedicated_streams")},
		{"name": "test_reformed_cues_physical_signatures", "callable": Callable(self, "test_reformed_cues_physical_signatures")},
		{"name": "test_catalog_72_events_audio_hygiene", "callable": Callable(self, "test_catalog_72_events_audio_hygiene")},
		{"name": "test_pitch_scale_micro_variation_and_ui_click_stability", "callable": Callable(self, "test_pitch_scale_micro_variation_and_ui_click_stability")},
		{"name": "test_library_void_scene_lamp_3d_routing_and_silent_events", "callable": Callable(self, "test_library_void_scene_lamp_3d_routing_and_silent_events")},
		{"name": "test_prewarm_worker_thread_pool_and_clean_teardown", "callable": Callable(self, "test_prewarm_worker_thread_pool_and_clean_teardown")},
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


func _validate_pcm_stream(
	stream: AudioStreamWAV,
	label: String,
	min_duration_sec: float = 0.03,
	max_peak: float = 0.92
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
	if duration_sec < min_duration_sec:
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
	if peak <= 0.05 or peak > max_peak:
		printerr("  [%s] Pico fora de (0.05, %.2f]: %.4f" % [label, max_peak, peak])
		return false
	var dc: float = absf(sum_val / float(sample_count))
	if dc > 0.03:
		printerr("  [%s] DC offset elevado: %.5f" % [label, dc])
		return false
	return true


func _compute_slice_metrics(stream: AudioStreamWAV, start_sec: float, end_sec: float) -> Dictionary:
	var pcm: PackedByteArray = stream.data
	var total_samples: int = int(pcm.size() / 2)
	var i0: int = clampi(int(round(start_sec * float(VoidAudioPlayer.MIX_RATE))), 0, total_samples)
	var i1: int = clampi(int(round(end_sec * float(VoidAudioPlayer.MIX_RATE))), i0, total_samples)
	var n: int = maxi(i1 - i0, 1)
	var sum_sq: float = 0.0
	var peak: float = 0.0
	for i: int in range(i0, i1):
		var s: float = float(pcm.decode_s16(i * 2)) / 32767.0
		sum_sq += s * s
		peak = maxf(peak, absf(s))
	return {"peak": peak, "rms": sqrt(sum_sq / float(n))}


func _compute_zcr(stream: AudioStreamWAV) -> float:
	var pcm: PackedByteArray = stream.data
	var count: int = int(pcm.size() / 2)
	if count < 2:
		return 0.0
	var crossings: int = 0
	var prev: int = pcm.decode_s16(0)
	for i: int in range(1, count):
		var cur: int = pcm.decode_s16(i * 2)
		if (prev >= 0 and cur < 0) or (prev < 0 and cur >= 0):
			crossings += 1
		prev = cur
	return float(crossings) / float(count - 1)


func _compute_hp_rms(stream: AudioStreamWAV, cutoff_hz: float) -> float:
	var pcm: PackedByteArray = stream.data
	var count: int = int(pcm.size() / 2)
	if count < 2:
		return 0.0
	var alpha: float = VoidAudioPlayer.compute_one_pole_alpha(cutoff_hz, VoidAudioPlayer.MIX_RATE)
	var lp: float = 0.0
	var sum_sq: float = 0.0
	for i: int in range(count):
		var s: float = float(pcm.decode_s16(i * 2)) / 32767.0
		lp = lerpf(lp, s, alpha)
		var hp: float = s - lp
		sum_sq += hp * hp
	return sqrt(sum_sq / float(count))


func test_lamp_audio_family_prewarm_and_dedicated_streams() -> bool:
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	var sw_on: AudioStreamWAV = player.get_lamp_switch_stream(true)
	var sw_off: AudioStreamWAV = player.get_lamp_switch_stream(false)
	var crackle: AudioStreamWAV = player.get_lamp_crackle_stream()
	var cut_heavy: AudioStreamWAV = player.get_lamp_power_cut_stream(true)
	var cut_soft: AudioStreamWAV = player.get_lamp_power_cut_stream(false)

	if not _validate_pcm_stream(sw_on, "lamp_switch_on", 0.04, 0.92):
		ok = false
	if not _validate_pcm_stream(sw_off, "lamp_switch_off", 0.04, 0.92):
		ok = false
	if not _validate_pcm_stream(crackle, "lamp_crackle", 0.35, 0.92):
		ok = false
	if not _validate_pcm_stream(cut_heavy, "lamp_cut_heavy", 0.20, 0.92):
		ok = false
	if not _validate_pcm_stream(cut_soft, "lamp_cut_soft", 0.18, 0.92):
		ok = false

	if sw_on != null and sw_off != null and sw_on.data == sw_off.data:
		printerr("  lamp_switch on e off devem ser distintos.")
		ok = false
	if cut_heavy != null and cut_soft != null and cut_heavy.data == cut_soft.data:
		printerr("  lamp_power_cut heavy e soft devem ser distintos.")
		ok = false
	if crackle != null and player._lamp_crackle_stream != crackle:
		printerr("  get_lamp_crackle_stream() deve retornar o stream pré-aquecido.")
		ok = false

	_dispose_audio_player(player)
	return ok


func test_reformed_cues_physical_signatures() -> bool:
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	var cue_types: Array[String] = VoidAudioPlayer.get_psychological_cue_types()
	if cue_types.size() != 10:
		printerr("  Esperado 10 cues psicológicos, obtido %d." % cue_types.size())
		_dispose_audio_player(player)
		return false

	var streams: Array[AudioStreamWAV] = []
	for cue_type: String in cue_types:
		var s: AudioStreamWAV = player.get_psychological_cue_stream(cue_type)
		if not _validate_pcm_stream(s, cue_type, 0.25, 0.855):
			ok = false
		streams.append(s)

	for i: int in range(streams.size()):
		for j: int in range(i + 1, streams.size()):
			if streams[i] != null and streams[j] != null and streams[i].data == streams[j].data:
				printerr("  Cues '%s' e '%s' geraram PCM idêntico." % [cue_types[i], cue_types[j]])
				ok = false

	var retreat: AudioStreamWAV = player._retreat_stream
	if not _validate_pcm_stream(retreat, "watcher_retreat", 0.20, 0.855):
		ok = false
	else:
		var retreat_zcr: float = _compute_zcr(retreat)
		if retreat_zcr < 0.035:
			printerr("  watcher_retreat ZCR baixo demais (som tonal demais): %.4f." % retreat_zcr)
			ok = false

	# lamp_switch: transiente curto, energia concentrada < 30ms, ZCR alto
	for pair: Array in [["lamp_switch_on", player.get_lamp_switch_stream(true)], ["lamp_switch_off", player.get_lamp_switch_stream(false)]]:
		var lbl: String = str(pair[0])
		var sw: AudioStreamWAV = pair[1] as AudioStreamWAV
		if sw == null:
			continue
		var total_m: Dictionary = _compute_slice_metrics(sw, 0.0, 0.055)
		var early_m: Dictionary = _compute_slice_metrics(sw, 0.0, 0.030)
		var tail_m: Dictionary = _compute_slice_metrics(sw, 0.035, 0.055)
		var crest: float = float(total_m["peak"]) / maxf(float(total_m["rms"]), 0.0001)
		var zcr: float = _compute_zcr(sw)
		if crest < 2.5:
			printerr("  [%s] Crest factor insuficiente para estalo mecânico: %.2f." % [lbl, crest])
			ok = false
		if float(tail_m["rms"]) >= float(early_m["rms"]) * 0.40:
			printerr("  [%s] Cauda excessiva (early=%.4f tail=%.4f)." % [lbl, float(early_m["rms"]), float(tail_m["rms"])])
			ok = false
		if zcr < 0.05:
			printerr("  [%s] ZCR baixo para clique metálico/baquelite: %.4f." % [lbl, zcr])
			ok = false

	# lamp_crackle: arcos impulsivos de alta frequência sem senoide contínua
	var crackle: AudioStreamWAV = player.get_lamp_crackle_stream()
	if crackle != null:
		var dur: float = float(crackle.data.size() / 2) / float(VoidAudioPlayer.MIX_RATE)
		var cr_total: Dictionary = _compute_slice_metrics(crackle, 0.0, dur)
		var cr_crest: float = float(cr_total["peak"]) / maxf(float(cr_total["rms"]), 0.0001)
		var cr_hp_rms: float = _compute_hp_rms(crackle, 2000.0)
		if cr_crest < 3.0:
			printerr("  [lamp_crackle] Crest factor insuficiente para micro-arcos: %.2f." % cr_crest)
			ok = false
		if cr_hp_rms < float(cr_total["rms"]) * 0.25:
			printerr("  [lamp_crackle] Energia HP >2kHz baixa demais (hp=%.4f total=%.4f)." % [cr_hp_rms, float(cr_total["rms"])])
			ok = false

	# water_drop: bolha curta inicial + reflexões abafadas sem segundo bloop forte
	var wd: AudioStreamWAV = player.get_psychological_cue_stream("water_drop")
	if wd != null:
		var wd_dur: float = float(wd.data.size() / 2) / float(VoidAudioPlayer.MIX_RATE)
		var wd_early: Dictionary = _compute_slice_metrics(wd, 0.0, 0.035)
		var wd_tail: Dictionary = _compute_slice_metrics(wd, 0.040, wd_dur)
		if float(wd_tail["peak"]) >= float(wd_early["peak"]) * 0.45:
			printerr("  [water_drop] Pico da cauda alto demais (early=%.4f tail=%.4f)." % [float(wd_early["peak"]), float(wd_tail["peak"])])
			ok = false
		if float(wd_tail["rms"]) >= float(wd_early["rms"]) * 0.45:
			printerr("  [water_drop] RMS da cauda alto demais (early=%.4f tail=%.4f)." % [float(wd_early["rms"]), float(wd_tail["rms"])])
			ok = false

	_dispose_audio_player(player)
	return ok


func test_catalog_72_events_audio_hygiene() -> bool:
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

	var must_be_silent: Array[String] = [
		"phono_sudden_dead_silence",
		"chrono_world_stop_hush",
		"chrono_dust_reverse_drift",
		"claustro_aisle_hush",
		"scopo_twin_aisle_gaze",
		"scopo_mirror_stare_freeze",
		"chrono_reverse_dust_vortex",
		"cog_false_save_timestamp",
		"cog_memory_loop_flash",
		"cog_wrong_page_number_blink",
		"cog_whisper_margin_note",
		"cog_postit_deja_vu_prompt",
		"auto_shelf_book_fall",
		"phono_phantom_extra_step",
		"auto_ghost_page_turn",
		"auto_page_flutter_draft",
		"auto_shelf_book_nudge",
		"auto_postit_corner_curl",
		"auto_postit_relocate",
	]

	for ev: Dictionary in all_events:
		var ev_id: String = str(ev.get("id", ""))
		var ch: String = str(ev.get("channel", ""))
		var params: Dictionary = ev.get("params", {}) as Dictionary
		var cue: String = str(params.get("sfx_cue", "")).strip_edges().to_lower()
		var overlay_eff: String = str(params.get("overlay_effect", "")).strip_edges()
		if not overlay_eff.is_empty():
			overlay_count += 1

		if ch == "lamp" and not cue.is_empty():
			printerr("  Evento de lâmpada '%s' ainda referencia sfx_cue='%s'." % [ev_id, cue])
			ok = false
		if must_be_silent.has(ev_id) and not cue.is_empty():
			printerr("  Evento '%s' deveria ter sfx_cue vazio, encontrado '%s'." % [ev_id, cue])
			ok = false
		if not cue.is_empty():
			if not expected_cues.has(cue):
				printerr("  Evento '%s' usa cue desconhecido '%s'." % [ev_id, cue])
				ok = false
			else:
				cue_counts[cue] = int(cue_counts[cue]) + 1

	if overlay_count > 28:
		printerr("  Excesso de overlays no catálogo: %d/72 (limite <= 28)." % overlay_count)
		ok = false

	for c: String in expected_cues:
		var cnt: int = int(cue_counts.get(c, 0))
		if cnt < 1:
			printerr("  Cue psicológico '%s' não é mais referenciado por nenhum evento." % c)
			ok = false

	if int(cue_counts.get("heartbeat", 0)) > 4:
		printerr("  Cue 'heartbeat' reciclado demais: %d eventos (limite <= 4)." % int(cue_counts.get("heartbeat", 0)))
		ok = false

	return ok


func test_pitch_scale_micro_variation_and_ui_click_stability() -> bool:
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	var observed_3d: Array[float] = []
	var lamp_pos: Vector3 = Vector3(0.88, 1.16, -0.30)

	for i: int in range(8):
		if i % 2 == 0:
			player.play_psychological_sfx_3d("triple_knock", lamp_pos, 0.85)
		else:
			player.play_lamp_flicker_3d(lamp_pos, 0.90)
		var slot: int = (player._sfx_3d_cursor - 1 + player._sfx_3d_pool.size()) % player._sfx_3d_pool.size()
		var p3d: AudioStreamPlayer3D = player._sfx_3d_pool[slot]
		var ps: float = p3d.pitch_scale
		observed_3d.append(ps)
		if ps < 0.93 or ps > 1.07:
			printerr("  pitch_scale 3D fora de [0.93, 1.07]: %.4f." % ps)
			ok = false

	var min_p: float = observed_3d[0]
	var max_p: float = observed_3d[0]
	for ps: float in observed_3d:
		min_p = minf(min_p, ps)
		max_p = maxf(max_p, ps)
	if (max_p - min_p) < 0.005:
		printerr("  Esperada variação real de pitch_scale 3D (min=%.4f max=%.4f)." % [min_p, max_p])
		ok = false

	var observed_2d: Array[float] = []
	for _i: int in range(6):
		player.play_psychological_sfx_2d("heartbeat", 0.7)
		var slot2: int = (player._sfx_2d_cursor - 1 + player._sfx_2d_pool.size()) % player._sfx_2d_pool.size()
		var ps2: float = player._sfx_2d_pool[slot2].pitch_scale
		observed_2d.append(ps2)
		if ps2 < 0.93 or ps2 > 1.07:
			printerr("  pitch_scale 2D fora de [0.93, 1.07]: %.4f." % ps2)
			ok = false

	# Verifica que play_ui_click() reseta pitch_scale exatamente para 1.0 em todos os slots 2D
	for _i: int in range(player.get_2d_pool_size()):
		player.play_ui_click()
		var slot_c: int = (player._sfx_2d_cursor - 1 + player._sfx_2d_pool.size()) % player._sfx_2d_pool.size()
		if not is_equal_approx(player._sfx_2d_pool[slot_c].pitch_scale, 1.0):
			printerr("  play_ui_click() não resetou pitch_scale para 1.0 (obtido %.4f)." % player._sfx_2d_pool[slot_c].pitch_scale)
			ok = false

	_dispose_audio_player(player)
	return ok


func test_library_void_scene_lamp_3d_routing_and_silent_events() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	var lamp_pos: Vector3 = scene._get_lamp_audio_world_pos()
	var audio: VoidAudioPlayer = scene._audio_player

	var lamp_events: Array[String] = [
		"nycto_filament_sigh",
		"nycto_amber_chill_shift",
		"nycto_lamp_stutter_crackle",
		"nycto_cold_halo_flash",
		"nycto_blackout_blink",
		"nycto_unlit_switch_click",
		"auto_living_lamp_lean",
	]

	for ev_id: String in lamp_events:
		scene.set_lamp_on(ev_id != "nycto_unlit_switch_click", false, true)
		var prev_cursor: int = audio._sfx_3d_cursor
		if not scene.trigger_psychological_event_by_id(ev_id):
			printerr("  Falha ao disparar evento '%s'." % ev_id)
			ok = false
			continue
		if _count_dynamic_lights(scene) != 1:
			printerr("  Orçamento de luz dinâmica violado após '%s': %d." % [ev_id, _count_dynamic_lights(scene)])
			ok = false

		var used_slot: int = (audio._sfx_3d_cursor - 1 + audio._sfx_3d_pool.size()) % audio._sfx_3d_pool.size()
		var p3d: AudioStreamPlayer3D = audio._sfx_3d_pool[used_slot]
		if ev_id == "nycto_blackout_blink":
			if p3d.stream != audio.get_lamp_power_cut_stream(true) or p3d.position.distance_to(lamp_pos) > 0.01:
				printerr("  nycto_blackout_blink não roteou lamp_cut_heavy na posição do abajur.")
				ok = false
		elif ev_id == "nycto_cold_halo_flash":
			if p3d.stream != audio.get_lamp_power_cut_stream(false) or p3d.position.distance_to(lamp_pos) > 0.01:
				printerr("  nycto_cold_halo_flash não roteou lamp_cut_soft na posição do abajur.")
				ok = false
		elif ev_id == "nycto_lamp_stutter_crackle" or ev_id == "nycto_filament_sigh" or ev_id == "auto_living_lamp_lean":
			if p3d.stream != audio.get_lamp_crackle_stream() or p3d.position.distance_to(lamp_pos) > 0.01:
				printerr("  '%s' não roteou lamp_crackle na posição do abajur." % ev_id)
				ok = false
		elif ev_id == "nycto_unlit_switch_click":
			var is_sw: bool = (p3d.stream == audio.get_lamp_switch_stream(true) or p3d.stream == audio.get_lamp_switch_stream(false))
			if not is_sw or p3d.position.distance_to(lamp_pos) > 0.01:
				printerr("  nycto_unlit_switch_click não roteou lamp_switch na posição do abajur.")
				ok = false
		elif ev_id == "nycto_amber_chill_shift":
			if audio._sfx_3d_cursor != prev_cursor:
				printerr("  nycto_amber_chill_shift deveria permanecer silencioso sem disparar cue 3D.")
				ok = false

	# Eventos silenciosos não devem carregar heartbeat nem irregular_tick no cache lazy
	audio._psych_sfx_cache.clear()
	if not scene.trigger_psychological_event_by_id("phono_sudden_dead_silence"):
		printerr("  Falha ao disparar phono_sudden_dead_silence.")
		ok = false
	if not scene.trigger_psychological_event_by_id("chrono_world_stop_hush"):
		printerr("  Falha ao disparar chrono_world_stop_hush.")
		ok = false
	if audio._psych_sfx_cache.has("heartbeat") or audio._psych_sfx_cache.has("irregular_tick"):
		printerr("  Eventos de silêncio não deveriam carregar cues psicológicos no cache.")
		ok = false
	if audio._ambient_duck_hold_remaining <= 0.0:
		printerr("  Eventos de silêncio deveriam acionar duck_ambient.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_prewarm_worker_thread_pool_and_clean_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ok: bool = true

	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()
	if not player.is_audio_prewarm_ready():
		printerr("  flush_prewarm_sync() não concluiu prewarm.")
		ok = false
	if not player._lamp_power_cut_streams.has("heavy") or not player._lamp_power_cut_streams.has("soft"):
		printerr("  lamp_cut_heavy / lamp_cut_soft não foram pré-aquecidos no WorkerThreadPool.")
		ok = false
	if player._lamp_crackle_stream == null:
		printerr("  _lamp_crackle_stream não foi pré-aquecido.")
		ok = false
	if not player._psych_sfx_cache.is_empty():
		printerr("  _psych_sfx_cache deve permanecer lazy/vazio após prewarm de boot.")
		ok = false
	_dispose_audio_player(player)

	var scene: LibraryVoidScene = _boot_scene_headless()
	scene.trigger_psychological_event_by_id("nycto_blackout_blink")
	scene.trigger_psychological_event_by_id("nycto_lamp_stutter_crackle")
	scene.trigger_psychological_event_by_id("phono_sudden_dead_silence")
	_dispose_scene_headless(scene)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos detectado: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
