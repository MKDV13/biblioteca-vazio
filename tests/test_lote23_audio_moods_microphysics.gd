class_name TestLote23AudioMoodsMicrophysics
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_audio_polyphonic_pools_3d_and_material_foley", "callable": Callable(self, "test_audio_polyphonic_pools_3d_and_material_foley")},
		{"name": "test_nyquist_safety_and_worker_thread_pool_prewarm", "callable": Callable(self, "test_nyquist_safety_and_worker_thread_pool_prewarm")},
		{"name": "test_atmosphere_moods_and_distant_rain_layer", "callable": Callable(self, "test_atmosphere_moods_and_distant_rain_layer")},
		{"name": "test_atmosphere_scheduler_profiles_off_contemplative_liminal", "callable": Callable(self, "test_atmosphere_scheduler_profiles_off_contemplative_liminal")},
		{"name": "test_atmosphere_overlay_ign_debanding_and_mood_tint", "callable": Callable(self, "test_atmosphere_overlay_ign_debanding_and_mood_tint")},
		{"name": "test_camera_micro_physics_bob_footsteps_sway_and_disable_convergence", "callable": Callable(self, "test_camera_micro_physics_bob_footsteps_sway_and_disable_convergence")},
	]


func _dispose_audio_player(player: VoidAudioPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	player._exit_tree()
	player.free()


func _validate_pcm_stream(stream: AudioStreamWAV, label: String, min_bytes: int = 200) -> bool:
	if stream == null:
		printerr("  [%s] AudioStreamWAV retornou nulo." % label)
		return false
	if stream.format != AudioStreamWAV.FORMAT_16_BITS:
		printerr("  [%s] Formato esperado 16-bit." % label)
		return false
	if stream.mix_rate != VoidAudioPlayer.MIX_RATE:
		printerr("  [%s] mix_rate inesperado: %d" % [label, stream.mix_rate])
		return false
	var pcm: PackedByteArray = stream.data
	if pcm.size() < min_bytes or (pcm.size() % 2) != 0:
		printerr("  [%s] Tamanho PCM inválido: %d bytes" % [label, pcm.size()])
		return false

	var sample_count: int = int(pcm.size() / 2)
	var peak: float = 0.0
	for idx: int in range(sample_count):
		var s16: int = pcm.decode_s16(idx * 2)
		var norm: float = float(s16) / 32767.0
		if is_nan(norm) or is_inf(norm) or absf(norm) > 1.001:
			printerr("  [%s] Sample fora de [-1, 1] ou inválido no índice %d: %d" % [label, idx, s16])
			return false
		peak = maxf(peak, absf(norm))
	if peak <= 0.002:
		printerr("  [%s] Buffer praticamente silencioso (peak=%.5f)." % [label, peak])
		return false
	return true


func _compute_zero_crossing_rate(stream: AudioStreamWAV) -> float:
	if stream == null or stream.data.size() < 4:
		return 0.0
	var pcm: PackedByteArray = stream.data
	var sample_count: int = int(pcm.size() / 2)
	var crossings: int = 0
	var prev: int = pcm.decode_s16(0)
	for idx: int in range(1, sample_count):
		var cur: int = pcm.decode_s16(idx * 2)
		if (prev >= 0 and cur < 0) or (prev < 0 and cur >= 0):
			crossings += 1
		prev = cur
	return float(crossings) / float(maxi(sample_count - 1, 1))


func test_audio_polyphonic_pools_3d_and_material_foley() -> bool:
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	if player.get_2d_pool_size() < 4:
		printerr("  Pool 2D menor que 4: %d" % player.get_2d_pool_size())
		ok = false
	if player.get_3d_pool_size() < 4:
		printerr("  Pool 3D menor que 4: %d" % player.get_3d_pool_size())
		ok = false

	# Verifica configuração espacial obrigatória dos AudioStreamPlayer3D
	var p3d_count: int = 0
	for child: Node in player.get_children():
		if child is AudioStreamPlayer3D:
			p3d_count += 1
			var p3d: AudioStreamPlayer3D = child as AudioStreamPlayer3D
			if p3d.attenuation_model != AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE:
				printerr("  AudioStreamPlayer3D sem ATTENUATION_INVERSE_DISTANCE.")
				ok = false
			if not is_equal_approx(p3d.unit_size, 2.8) or not is_equal_approx(p3d.max_distance, 18.0):
				printerr("  AudioStreamPlayer3D com unit_size=%.2f / max_distance=%.2f inesperados." % [p3d.unit_size, p3d.max_distance])
				ok = false
	if p3d_count != player.get_3d_pool_size():
		printerr("  Contagem de filhos AudioStreamPlayer3D divergente: %d vs %d" % [p3d_count, player.get_3d_pool_size()])
		ok = false

	# Retrocompatibilidade de todos os play_*
	player.play_book_thud(1.0)
	player.play_postit_foley("attach")
	player.play_postit_foley("detach")
	player.play_ui_click()
	player.play_watcher_retreat()
	player.play_lamp_flicker()
	player.play_distant_sound_cue({"subtype": AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE, "pan": -0.4, "volume_scale": 0.4})

	# Novos métodos 3D e foley
	player.play_book_thud_3d(Vector3(1.0, 0.8, -2.0), 1.0, "leather")
	player.play_book_thud_3d(Vector3(-1.5, 0.8, -2.0), 1.0, "linen")
	player.play_book_thud_3d(Vector3(2.2, 0.8, -1.5), 1.0, "matte_board")
	player.play_shelf_rumble_3d(Vector3(0.0, 1.0, -5.0), true)
	player.play_shelf_rumble_3d(Vector3(0.0, 1.0, -5.0), false)
	player.play_footstep_3d(Vector3(0.2, 0.0, 0.4), 0)
	player.play_footstep_3d(Vector3(-0.2, 0.0, 0.8), 1)
	player.play_page_turn_foley(1)
	player.play_page_turn_foley(-1)
	player.play_distant_sound_cue_3d(
		{"subtype": AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS, "step_count": 3, "volume_scale": 0.38},
		Vector3(4.0, 0.0, -4.0)
	)
	player.play_distant_sound_cue_3d(
		{"subtype": AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE, "volume_scale": 0.35},
		Vector3(-3.0, 1.0, -3.0)
	)

	# 3 materiais de thud devem produzir buffers/espectros distintos
	var thud_leather: AudioStreamWAV = player.get_book_thud_stream(1.0, "leather")
	var thud_linen: AudioStreamWAV = player.get_book_thud_stream(1.0, "linen")
	var thud_matte: AudioStreamWAV = player.get_book_thud_stream(1.0, "matte_board")
	if thud_leather == null or thud_linen == null or thud_matte == null:
		printerr("  Algum stream de thud por material retornou nulo.")
		ok = false
	else:
		if thud_leather.data == thud_linen.data or thud_leather.data == thud_matte.data or thud_linen.data == thud_matte.data:
			printerr("  [FEAT-08] Materiais leather/linen/matte_board produziram PCM idêntico.")
			ok = false
		if thud_matte.data.size() >= thud_leather.data.size():
			printerr("  [FEAT-08] matte_board deveria ser mais seco/curto que leather (%d vs %d bytes)." % [thud_matte.data.size(), thud_leather.data.size()])
			ok = false
		var zcr_leather: float = _compute_zero_crossing_rate(thud_leather)
		var zcr_matte: float = _compute_zero_crossing_rate(thud_matte)
		if zcr_matte <= zcr_leather:
			printerr("  [FEAT-08] matte_board deveria ter espectro mais agudo/brilhante que leather (zcr %.4f vs %.4f)." % [zcr_matte, zcr_leather])
			ok = false

	# Rumble rising vs sinking, footsteps 0 vs 1, page turn fwd vs back
	var rumble_rise: AudioStreamWAV = player.get_shelf_rumble_stream(true)
	var rumble_sink: AudioStreamWAV = player.get_shelf_rumble_stream(false)
	var step_0: AudioStreamWAV = player.get_footstep_stream(0)
	var step_1: AudioStreamWAV = player.get_footstep_stream(1)
	var turn_fwd: AudioStreamWAV = player.get_page_turn_stream(1)
	var turn_back: AudioStreamWAV = player.get_page_turn_stream(-1)
	if rumble_rise.data == rumble_sink.data:
		printerr("  Shelf rumble rising e sinking deveriam ser distintos.")
		ok = false
	if step_0.data == step_1.data:
		printerr("  Footsteps 0 e 1 deveriam ter variação tonal.")
		ok = false
	if turn_fwd.data == turn_back.data:
		printerr("  Page turn fwd e back deveriam ser distintos.")
		ok = false

	# Mute e volume mestre (incluindo clamp)
	player.set_master_volume(1.8)
	if not is_equal_approx(player.get_master_volume(), 1.0):
		printerr("  get_master_volume não clampou valor > 1.0.")
		ok = false
	player.set_master_volume(-0.4)
	if not is_equal_approx(player.get_master_volume(), 0.0):
		printerr("  get_master_volume não clampou valor < 0.0.")
		ok = false
	player.set_master_volume(0.65)
	if not is_equal_approx(player.get_master_volume(), 0.65):
		printerr("  get_master_volume não preservou 0.65.")
		ok = false
	player.set_muted(true)
	if not player.is_muted():
		printerr("  set_muted(true) não refletiu em is_muted().")
		ok = false
	player.play_ui_click()
	player.play_book_thud_3d(Vector3.ZERO, 1.0, "leather")
	player.set_muted(false)
	if player.is_muted():
		printerr("  set_muted(false) não refletiu em is_muted().")
		ok = false

	_dispose_audio_player(player)
	return ok


func test_nyquist_safety_and_worker_thread_pool_prewarm() -> bool:
	var max_safe: float = float(VoidAudioPlayer.MIX_RATE) * 0.45
	if not is_equal_approx(VoidAudioPlayer.clamp_nyquist_hz(99999.0), max_safe):
		printerr("  [BUG-22] clamp_nyquist_hz não limitou frequência acima de Nyquist.")
		return false
	if not is_equal_approx(VoidAudioPlayer.clamp_nyquist_hz(-200.0), 1.0):
		printerr("  [BUG-22] clamp_nyquist_hz não limitou frequência negativa a 1.0 Hz.")
		return false
	if not is_equal_approx(VoidAudioPlayer.clamp_nyquist_hz(NAN), 1.0):
		printerr("  [BUG-22] clamp_nyquist_hz falhou com NAN.")
		return false
	if not is_equal_approx(VoidAudioPlayer.clamp_nyquist_hz(INF), max_safe):
		printerr("  [BUG-22] clamp_nyquist_hz falhou com INF.")
		return false

	var alpha_low: float = VoidAudioPlayer.compute_one_pole_alpha(120.0)
	var alpha_high: float = VoidAudioPlayer.compute_one_pole_alpha(50000.0)
	var alpha_nan: float = VoidAudioPlayer.compute_one_pole_alpha(NAN)
	if alpha_low <= 0.0 or alpha_low >= 1.0 or alpha_high <= 0.0 or alpha_high >= 1.0 or alpha_nan <= 0.0 or alpha_nan >= 1.0:
		printerr("  [BUG-22] compute_one_pole_alpha fora de (0, 1).")
		return false
	if alpha_high <= alpha_low:
		printerr("  [BUG-22] compute_one_pole_alpha deveria ser monotônico crescente.")
		return false

	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	if not player.is_audio_prewarm_ready():
		printerr("  [OPT-12] flush_prewarm_sync() não deixou is_audio_prewarm_ready() == true.")
		ok = false

	var streams_to_check: Array[Dictionary] = [
		{"name": "ambient", "stream": player.get_ambient_stream()},
		{"name": "rain", "stream": player.get_rain_stream()},
		{"name": "thud_leather", "stream": player.get_book_thud_stream(1.0, "leather")},
		{"name": "thud_linen", "stream": player.get_book_thud_stream(1.0, "linen")},
		{"name": "thud_matte", "stream": player.get_book_thud_stream(1.0, "matte_board")},
		{"name": "rumble_rise", "stream": player.get_shelf_rumble_stream(true)},
		{"name": "rumble_sink", "stream": player.get_shelf_rumble_stream(false)},
		{"name": "footstep_0", "stream": player.get_footstep_stream(0)},
		{"name": "footstep_3", "stream": player.get_footstep_stream(3)},
		{"name": "page_turn_fwd", "stream": player.get_page_turn_stream(1)},
		{"name": "page_turn_back", "stream": player.get_page_turn_stream(-1)},
		{"name": "click", "stream": player._click_stream},
		{"name": "retreat", "stream": player._retreat_stream},
		{"name": "lamp_crackle", "stream": player._lamp_crackle_stream},
	]
	for entry: Dictionary in streams_to_check:
		var stream: AudioStreamWAV = entry["stream"] as AudioStreamWAV
		if not _validate_pcm_stream(stream, str(entry["name"])):
			ok = false

	_dispose_audio_player(player)

	# Valida cancelamento imediato de WorkerThreadPool em _exit_tree()
	var fast_exit_player: VoidAudioPlayer = VoidAudioPlayer.new()
	fast_exit_player._ready()
	_dispose_audio_player(fast_exit_player)

	return ok


func test_atmosphere_moods_and_distant_rain_layer() -> bool:
	var moods: Array[String] = ProceduralAtmosphereProfile.get_available_moods()
	if moods.size() != 3 or not moods.has("calm") or not moods.has("rainy") or not moods.has("liminal"):
		printerr("  [FEAT-12] get_available_moods inválido: %s" % str(moods))
		return false

	if ProceduralAtmosphereProfile.normalize_mood_id("  RAINY ") != ProceduralAtmosphereProfile.MOOD_RAINY:
		printerr("  [FEAT-12] normalize_mood_id falhou para '  RAINY '.")
		return false
	if ProceduralAtmosphereProfile.normalize_mood_id("desconhecido") != ProceduralAtmosphereProfile.MOOD_LIMINAL:
		printerr("  [FEAT-12] normalize_mood_id deveria cair em 'liminal'.")
		return false

	var required_keys: Array[String] = [
		"mood_id",
		"display_name",
		"rain_intensity",
		"fog_density_scale",
		"ambient_energy_scale",
		"vignette_tint",
		"vignette_scale",
		"event_interval_scale",
	]
	for mood_id: String in moods:
		var profile: Dictionary = ProceduralAtmosphereProfile.get_mood_profile(mood_id)
		for key: String in required_keys:
			if not profile.has(key):
				printerr("  [FEAT-12] Campo '%s' ausente no humor '%s'." % [key, mood_id])
				return false
		if not (profile["vignette_tint"] is Color):
			printerr("  [FEAT-12] vignette_tint deveria ser Color no humor '%s'." % mood_id)
			return false

	var calm_prof: Dictionary = ProceduralAtmosphereProfile.get_mood_profile("calm")
	var rainy_prof: Dictionary = ProceduralAtmosphereProfile.get_mood_profile("rainy")
	var liminal_prof: Dictionary = ProceduralAtmosphereProfile.get_mood_profile("liminal")
	if not is_equal_approx(float(calm_prof["rain_intensity"]), 0.0):
		printerr("  [FEAT-12] Humor 'calm' deveria ter chuva 0.0.")
		return false
	if float(rainy_prof["rain_intensity"]) <= 0.5:
		printerr("  [FEAT-12] Humor 'rainy' deveria ter chuva > 0.5.")
		return false
	if float(liminal_prof["rain_intensity"]) <= 0.0 or float(liminal_prof["rain_intensity"]) >= float(rainy_prof["rain_intensity"]):
		printerr("  [FEAT-12] Humor 'liminal' deveria ter chuva intermediária sutil.")
		return false

	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	var rain_wav: AudioStreamWAV = player.get_rain_stream()
	if rain_wav == null or rain_wav.loop_mode != AudioStreamWAV.LOOP_FORWARD:
		printerr("  [FEAT-12] Rain stream deveria usar LOOP_FORWARD.")
		ok = false

	player.set_mood("rainy")
	if player.get_mood() != "rainy" or player.get_rain_intensity() <= 0.5:
		printerr("  [FEAT-12] set_mood('rainy') não atualizou chuva > 0.5 (obtido %.3f)." % player.get_rain_intensity())
		ok = false

	for _i: int in range(120):
		player._process(0.05)
	if player.is_processing():
		printerr("  [OPT-12] VoidAudioPlayer continuou com _process ativo após concluir fade de chuva.")
		ok = false

	player.set_mood("calm")
	if player.get_mood() != "calm" or not is_equal_approx(player.get_rain_intensity(), 0.0):
		printerr("  [FEAT-12] set_mood('calm') deveria zerar chuva (obtido %.3f)." % player.get_rain_intensity())
		ok = false

	player.set_rain_intensity(2.5)
	if not is_equal_approx(player.get_rain_intensity(), 1.0):
		printerr("  [FEAT-12] set_rain_intensity não clampou > 1.0.")
		ok = false
	player.set_rain_intensity(-0.5)
	if not is_equal_approx(player.get_rain_intensity(), 0.0):
		printerr("  [FEAT-12] set_rain_intensity não clampou < 0.0.")
		ok = false

	_dispose_audio_player(player)
	return ok


func test_atmosphere_scheduler_profiles_off_contemplative_liminal() -> bool:
	var profiles: Array[String] = AtmosphereScheduler.get_available_profiles()
	if profiles.size() != 3 or not profiles.has("off") or not profiles.has("contemplative") or not profiles.has("liminal"):
		printerr("  get_available_profiles inválido: %s" % str(profiles))
		return false

	if AtmosphereScheduler.normalize_profile_id("  CONTEMPLATIVE ") != AtmosphereScheduler.PROFILE_CONTEMPLATIVE:
		printerr("  normalize_profile_id falhou para '  CONTEMPLATIVE '.")
		return false
	if AtmosphereScheduler.normalize_profile_id("invalido") != AtmosphereScheduler.PROFILE_LIMINAL:
		printerr("  normalize_profile_id deveria cair em 'liminal'.")
		return false

	var ctx: Dictionary = {
		"events_enabled": true,
		"sound_enabled": true,
		"modal_open": false,
		"has_shelves": true,
		"has_fall_candidates": true,
		"has_nudge_candidate": true,
	}

	# Default deve ser "liminal"
	var sched_off: AtmosphereScheduler = AtmosphereScheduler.new(1234, 4.0, 6.0)
	if sched_off.get_profile() != AtmosphereScheduler.PROFILE_LIMINAL:
		printerr("  Perfil default deveria ser 'liminal'.")
		return false

	# "off" nunca agenda nem dispara em 600s
	sched_off.set_profile(AtmosphereScheduler.PROFILE_OFF)
	for _i: int in range(600):
		if sched_off.step_contextual(1.0, ctx) != AtmosphereScheduler.EVENT_NONE:
			printerr("  Perfil 'off' disparou evento em step_contextual.")
			return false
	for _i: int in range(100):
		if sched_off.step(1.0, 3, true, false) != AtmosphereScheduler.EVENT_NONE:
			printerr("  Perfil 'off' disparou evento em step.")
			return false

	# "contemplative" vs "liminal" ao longo de 600s com mesma seed
	var sched_contemplative: AtmosphereScheduler = AtmosphereScheduler.new(2028, 10.0, 14.0)
	sched_contemplative.set_profile(AtmosphereScheduler.PROFILE_CONTEMPLATIVE)
	var sched_liminal: AtmosphereScheduler = AtmosphereScheduler.new(2028, 10.0, 14.0)
	sched_liminal.set_profile(AtmosphereScheduler.PROFILE_LIMINAL)

	var cont_events: Array[String] = []
	var liminal_events: Array[String] = []
	for _i: int in range(600):
		var ec: String = sched_contemplative.step_contextual(1.0, ctx)
		if ec != AtmosphereScheduler.EVENT_NONE:
			cont_events.append(ec)
			if ec == AtmosphereScheduler.EVENT_SHELF_WATCHER or ec == AtmosphereScheduler.EVENT_BOOK_FALL:
				printerr("  Perfil 'contemplative' disparou evento intrusivo: %s" % ec)
				return false
		var el: String = sched_liminal.step_contextual(1.0, ctx)
		if el != AtmosphereScheduler.EVENT_NONE:
			liminal_events.append(el)

	if cont_events.is_empty() or liminal_events.is_empty():
		printerr("  Esperado disparos em 'contemplative' (%d) e 'liminal' (%d)." % [cont_events.size(), liminal_events.size()])
		return false

	var cont_avg_interval: float = 600.0 / float(cont_events.size())
	var liminal_avg_interval: float = 600.0 / float(liminal_events.size())
	if cont_avg_interval <= liminal_avg_interval * 1.6:
		printerr("  Intervalo médio de 'contemplative' (%.2fs) deveria ser > 1.6x de 'liminal' (%.2fs)." % [cont_avg_interval, liminal_avg_interval])
		return false

	if not liminal_events.has(AtmosphereScheduler.EVENT_SHELF_WATCHER) and not liminal_events.has(AtmosphereScheduler.EVENT_BOOK_FALL):
		printerr("  Perfil 'liminal' deveria preservar eventos intrusivos: %s" % str(liminal_events))
		return false

	return true


func test_atmosphere_overlay_ign_debanding_and_mood_tint() -> bool:
	var overlay: AtmosphereOverlay = AtmosphereOverlay.new()
	overlay._ready()

	var ok: bool = true
	var mat: ShaderMaterial = overlay.get_shader_material()
	if mat == null or mat.shader == null:
		printerr("  [OPT-14] AtmosphereOverlay sem ShaderMaterial.")
		overlay.free()
		return false

	var code: String = mat.shader.code
	var required_tokens: Array[String] = [
		"52.9829189",
		"0.06711056",
		"0.00583715",
		"FRAGCOORD.xy",
		"255.0",
		"mood_tint",
	]
	for token: String in required_tokens:
		if not code.contains(token):
			printerr("  [OPT-14] Token IGN/tint ausente no shader: %s" % token)
			ok = false

	if not overlay.get_mood_tint().is_equal_approx(AtmosphereOverlay.DEFAULT_MOOD_TINT):
		printerr("  mood_tint default divergente.")
		ok = false

	var rainy_tint: Color = Color(0.014, 0.018, 0.026, 1.0)
	overlay.set_mood_tint(rainy_tint)
	if not overlay.get_mood_tint().is_equal_approx(rainy_tint):
		printerr("  get_mood_tint não retornou cor configurada.")
		ok = false
	var shader_tint: Variant = mat.get_shader_parameter("mood_tint")
	if not (shader_tint is Color) or not (shader_tint as Color).is_equal_approx(rainy_tint):
		printerr("  Uniform mood_tint não foi atualizado no ShaderMaterial.")
		ok = false

	overlay.set_intensity_scale(0.5)
	if not is_equal_approx(overlay.get_intensity_scale(), 0.5):
		printerr("  get_intensity_scale não retornou 0.5.")
		ok = false
	var vig_param: float = float(mat.get_shader_parameter("vignette_intensity"))
	if absf(vig_param - 0.31) > 0.001:
		printerr("  vignette_intensity inesperado para scale 0.5: %.4f" % vig_param)
		ok = false

	overlay.set_intensity_scale(5.0)
	if not is_equal_approx(overlay.get_intensity_scale(), 1.2):
		printerr("  set_intensity_scale não clampou em 1.2.")
		ok = false

	overlay.free()
	return ok


func test_camera_micro_physics_bob_footsteps_sway_and_disable_convergence() -> bool:
	var mp: CameraMicroPhysics = CameraMicroPhysics.new()
	if not mp.is_enabled() or not is_equal_approx(mp.get_intensity(), 1.0):
		printerr("  [FEAT-14] Defaults de CameraMicroPhysics inesperados.")
		return false

	mp.set_intensity(2.5)
	if not is_equal_approx(mp.get_intensity(), 1.5):
		printerr("  [FEAT-14] Clamp superior de intensity falhou.")
		return false
	mp.set_intensity(-0.5)
	if not is_equal_approx(mp.get_intensity(), 0.0):
		printerr("  [FEAT-14] Clamp inferior de intensity falhou.")
		return false
	mp.set_intensity(1.0)

	var max_cam_len: float = 0.0
	var max_roll: float = 0.0
	var footsteps: int = 0
	var prev_triggered: bool = false
	var last_step_index: int = 0

	# 2s de caminhada a 60 FPS
	for _i: int in range(120):
		var out: Dictionary = mp.step(1.0 / 60.0, 2.8, 2.8, true, 0.0)
		var cam_off: Vector3 = out["camera_offset"] as Vector3
		var roll: float = float(out["camera_roll_rad"])
		var triggered: bool = bool(out["footstep_triggered"])
		var step_idx: int = int(out["step_index"])

		max_cam_len = maxf(max_cam_len, cam_off.length())
		max_roll = maxf(max_roll, absf(roll))
		if absf(roll) > CameraMicroPhysics.MAX_CAMERA_ROLL_RAD + 0.0001:
			printerr("  [FEAT-14] camera_roll_rad excedeu limite: %.5f" % roll)
			return false
		if triggered and prev_triggered:
			printerr("  [FEAT-14] Disparo duplo consecutivo de footstep_triggered.")
			return false
		if triggered:
			footsteps += 1
			if step_idx != last_step_index + 1:
				printerr("  [FEAT-14] step_index não incrementou corretamente: %d -> %d" % [last_step_index, step_idx])
				return false
			last_step_index = step_idx
		prev_triggered = triggered

	if max_cam_len < 0.005:
		printerr("  [FEAT-14] camera_offset muito fraco durante caminhada: %.5f" % max_cam_len)
		return false
	if footsteps < 2 or footsteps > 6:
		printerr("  [FEAT-14] Contagem de passos inesperada em 2s: %d" % footsteps)
		return false

	# Giro deve gerar inércia lateral em hand_sway_offset respeitando limite de roll
	var max_sway_x: float = 0.0
	for _i: int in range(15):
		var turn_out: Dictionary = mp.step(1.0 / 60.0, 0.0, 2.8, true, 0.08)
		var sway: Vector3 = turn_out["hand_sway_offset"] as Vector3
		var turn_roll: float = float(turn_out["camera_roll_rad"])
		max_sway_x = maxf(max_sway_x, absf(sway.x))
		if absf(turn_roll) > CameraMicroPhysics.MAX_CAMERA_ROLL_RAD + 0.0001:
			printerr("  [FEAT-14] Roll durante giro excedeu 0.012 rad: %.5f" % turn_roll)
			return false
	if max_sway_x < 0.005:
		printerr("  [FEAT-14] hand_sway_offset não respondeu a yaw_delta: %.5f" % max_sway_x)
		return false

	# Desabilitar: offsets visuais convergem a zero, passos silenciosos ainda avançam durante caminhada
	mp.set_enabled(false)
	var steps_while_disabled: int = 0
	var final_out: Dictionary = {}
	for _i: int in range(120):
		final_out = mp.step(1.0 / 60.0, 2.8, 2.8, true, 0.08)
		if bool(final_out["footstep_triggered"]):
			steps_while_disabled += 1
	var end_cam: Vector3 = final_out["camera_offset"] as Vector3
	var end_roll: float = float(final_out["camera_roll_rad"])
	var end_sway: Vector3 = final_out["hand_sway_offset"] as Vector3
	if end_cam.length() > 0.0001 or absf(end_roll) > 0.0001 or end_sway.length() > 0.0001:
		printerr("  [FEAT-14] Offsets não convergiram a zero com enabled=false: cam=%s roll=%.5f sway=%s" % [str(end_cam), end_roll, str(end_sway)])
		return false
	if steps_while_disabled < 2:
		printerr("  [FEAT-14] Esperado passos silenciosos continuando com enabled=false: %d" % steps_while_disabled)
		return false

	# delta <= 0 é no-op seguro e reset() zera tudo
	var noop_out: Dictionary = mp.step(0.0, 2.8, 2.8, true, 0.0)
	if bool(noop_out["footstep_triggered"]):
		printerr("  [FEAT-14] delta <= 0 não deveria disparar passo.")
		return false

	mp.reset()
	var after_reset: Dictionary = mp.step(0.0, 0.0, 2.8, true, 0.0)
	if int(after_reset["step_index"]) != 0 or (after_reset["camera_offset"] as Vector3) != Vector3.ZERO:
		printerr("  [FEAT-14] reset() não zerou estado interno.")
		return false

	return true
