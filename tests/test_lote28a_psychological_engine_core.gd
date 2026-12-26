class_name TestLote28aPsychologicalEngineCore
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://test_lote28a_settings.cfg"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_psychological_catalog_integrity_and_eligibility", "callable": Callable(self, "test_psychological_catalog_integrity_and_eligibility")},
		{"name": "test_atmosphere_scheduler_tension_director_and_phobia_filtering", "callable": Callable(self, "test_atmosphere_scheduler_tension_director_and_phobia_filtering")},
		{"name": "test_user_settings_horror_intensity_and_phobias_persistence", "callable": Callable(self, "test_user_settings_horror_intensity_and_phobias_persistence")},
		{"name": "test_void_audio_player_psychological_foley_lazy_cache_and_duck_ambient", "callable": Callable(self, "test_void_audio_player_psychological_foley_lazy_cache_and_duck_ambient")},
		{"name": "test_atmosphere_overlay_visual_pulses_and_idle_zero_cost", "callable": Callable(self, "test_atmosphere_overlay_visual_pulses_and_idle_zero_cost")},
		{"name": "test_atmosphere_scheduler_legacy_backwards_compatibility_and_reset", "callable": Callable(self, "test_atmosphere_scheduler_legacy_backwards_compatibility_and_reset")},
	]


func _cleanup_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK and not FileAccess.file_exists(path)


func _dispose_audio_player(player: VoidAudioPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	player._exit_tree()
	player.free()


func test_psychological_catalog_integrity_and_eligibility() -> bool:
	var phobias: Array[String] = PsychologicalEventCatalog.get_all_phobias()
	if phobias.size() != 8:
		printerr("  Esperado exatamente 8 fobias, obtido %d." % phobias.size())
		return false

	for phobia_id: String in phobias:
		if PsychologicalEventCatalog.get_phobia_label(phobia_id).is_empty():
			printerr("  Fobia '%s' sem rótulo legível." % phobia_id)
			return false

	var defaults: Dictionary = PsychologicalEventCatalog.get_default_enabled_phobias()
	if defaults.size() != 8:
		printerr("  get_default_enabled_phobias deveria conter 8 chaves.")
		return false
	for phobia_id: String in phobias:
		if not bool(defaults.get(phobia_id, false)):
			printerr("  Fobia default '%s' deveria iniciar habilitada." % phobia_id)
			return false

	if PsychologicalEventCatalog.get_event_count() != 72:
		printerr("  Esperado get_event_count() == 72, obtido %d." % PsychologicalEventCatalog.get_event_count())
		return false

	var all_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events()
	if all_events.size() != 72:
		printerr("  get_all_events() retornou %d eventos (esperado 72)." % all_events.size())
		return false

	var seen_ids: Dictionary = {}
	var count_by_phobia: Dictionary = {}
	var count_by_intensity: Dictionary = {1: 0, 2: 0, 3: 0}
	var count_by_phobia_intensity: Dictionary = {}

	for ev: Dictionary in all_events:
		var ev_id: String = str(ev.get("id", ""))
		var phobia: String = str(ev.get("phobia", ""))
		var intensity: int = int(ev.get("intensity", 0))
		var channel: String = str(ev.get("channel", ""))
		var cooldown_sec: float = float(ev.get("cooldown_sec", 0.0))
		var weight: float = float(ev.get("weight", 0.0))

		if ev_id.is_empty() or seen_ids.has(ev_id):
			printerr("  ID vazio ou duplicado no catálogo: '%s'." % ev_id)
			return false
		seen_ids[ev_id] = true

		if not phobias.has(phobia):
			printerr("  Fobia inválida em '%s': '%s'." % [ev_id, phobia])
			return false
		if intensity < 1 or intensity > 3:
			printerr("  Intensidade inválida em '%s': %d." % [ev_id, intensity])
			return false
		if not PsychologicalEventCatalog.VALID_CHANNELS.has(channel):
			printerr("  Canal inválido em '%s': '%s'." % [ev_id, channel])
			return false
		if cooldown_sec <= 0.0 or weight <= 0.0:
			printerr("  Cooldown/weight inválido em '%s' (cd=%.2f w=%.2f)." % [ev_id, cooldown_sec, weight])
			return false
		if not (ev.get("requires", null) is Dictionary) or not (ev.get("params", null) is Dictionary):
			printerr("  requires/params deve ser Dictionary em '%s'." % ev_id)
			return false

		count_by_phobia[phobia] = int(count_by_phobia.get(phobia, 0)) + 1
		count_by_intensity[intensity] = int(count_by_intensity.get(intensity, 0)) + 1
		var pi_key: String = "%s:%d" % [phobia, intensity]
		count_by_phobia_intensity[pi_key] = int(count_by_phobia_intensity.get(pi_key, 0)) + 1

	for phobia_id: String in phobias:
		var by_phobia: Array[Dictionary] = PsychologicalEventCatalog.get_events_by_phobia(phobia_id)
		if int(count_by_phobia.get(phobia_id, 0)) != 9 or by_phobia.size() != 9:
			printerr("  Fobia '%s' deveria ter exatamente 9 eventos (obtido %d)." % [phobia_id, by_phobia.size()])
			return false
		for lvl: int in [1, 2, 3]:
			var pi_key: String = "%s:%d" % [phobia_id, lvl]
			if int(count_by_phobia_intensity.get(pi_key, 0)) != 3:
				printerr("  Fobia '%s' nível %d deveria ter exatamente 3 eventos." % [phobia_id, lvl])
				return false

	for lvl: int in [1, 2, 3]:
		if int(count_by_intensity.get(lvl, 0)) != 24:
			printerr("  Nível %d deveria ter exatamente 24 eventos no catálogo." % lvl)
			return false

	if not PsychologicalEventCatalog.get_event_by_id("evento_inexistente").is_empty():
		printerr("  get_event_by_id deveria retornar {} para ID inexistente.")
		return false

	# Filtros de elegibilidade
	var ev_blackout: Dictionary = PsychologicalEventCatalog.get_event_by_id("nycto_blackout_blink")
	var ev_abyss_off: Dictionary = PsychologicalEventCatalog.get_event_by_id("nycto_abyss_swallow")
	var ev_zoom: Dictionary = PsychologicalEventCatalog.get_event_by_id("scopo_zoom_vanish")
	var ev_taygeta: Dictionary = PsychologicalEventCatalog.get_event_by_id("mega_abyss_infrasound")
	if ev_blackout.is_empty() or ev_abyss_off.is_empty() or ev_zoom.is_empty() or ev_taygeta.is_empty():
		printerr("  Eventos esperados não encontrados por ID.")
		return false

	var base_ctx: Dictionary = {
		"lamp_on": true,
		"has_shelves": true,
		"taygeta_active": false,
		"zooming": false,
		"idle_sec": 0.0,
		"sound_enabled": true,
		"modal_open": false,
	}
	if PsychologicalEventCatalog.is_event_eligible(ev_blackout, base_ctx, 2, defaults):
		printerr("  nycto_blackout_blink (int 3) não deveria ser elegível com max_intensity=2.")
		return false
	if not PsychologicalEventCatalog.is_event_eligible(ev_blackout, base_ctx, 3, defaults):
		printerr("  nycto_blackout_blink deveria ser elegível com lamp_on=true e max_intensity=3.")
		return false

	var disabled_nycto: Dictionary = defaults.duplicate(true)
	disabled_nycto[PsychologicalEventCatalog.PHOBIA_NYCTOPHOBIA] = false
	if PsychologicalEventCatalog.is_event_eligible(ev_blackout, base_ctx, 3, disabled_nycto):
		printerr("  Evento de nictofobia deveria ser bloqueado quando a fobia está desativada.")
		return false

	if PsychologicalEventCatalog.is_event_eligible(ev_abyss_off, base_ctx, 3, defaults):
		printerr("  nycto_abyss_swallow não deveria ser elegível com lamp_on=true e idle=0.")
		return false
	var dark_idle_ctx: Dictionary = base_ctx.duplicate(true)
	dark_idle_ctx["lamp_on"] = false
	dark_idle_ctx["lamp_off"] = true
	dark_idle_ctx["idle_sec"] = 9.0
	if not PsychologicalEventCatalog.is_event_eligible(ev_abyss_off, dark_idle_ctx, 3, defaults):
		printerr("  nycto_abyss_swallow deveria ser elegível no escuro e parado >= 6s.")
		return false

	if PsychologicalEventCatalog.is_event_eligible(ev_zoom, base_ctx, 3, defaults):
		printerr("  scopo_zoom_vanish não deveria ser elegível sem zooming=true.")
		return false
	var zoom_ctx: Dictionary = base_ctx.duplicate(true)
	zoom_ctx["zooming"] = true
	if not PsychologicalEventCatalog.is_event_eligible(ev_zoom, zoom_ctx, 3, defaults):
		printerr("  scopo_zoom_vanish deveria ser elegível com zooming=true.")
		return false

	if PsychologicalEventCatalog.is_event_eligible(ev_taygeta, base_ctx, 3, defaults):
		printerr("  mega_abyss_infrasound não deveria ser elegível sem taygeta_active=true.")
		return false
	var taygeta_ctx: Dictionary = base_ctx.duplicate(true)
	taygeta_ctx["taygeta_active"] = true
	if not PsychologicalEventCatalog.is_event_eligible(ev_taygeta, taygeta_ctx, 3, defaults):
		printerr("  mega_abyss_infrasound deveria ser elegível com taygeta_active=true.")
		return false

	return true


func test_atmosphere_scheduler_tension_director_and_phobia_filtering() -> bool:
	var lit_ctx: Dictionary = {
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
	var dark_ctx: Dictionary = lit_ctx.duplicate(true)
	dark_ctx["lamp_on"] = false
	dark_ctx["lamp_off"] = true

	# 1. Tensão sobe mais rápido no escuro
	var sched_lit: AtmosphereScheduler = AtmosphereScheduler.new(100, 120.0, 120.0)
	var sched_dark: AtmosphereScheduler = AtmosphereScheduler.new(100, 120.0, 120.0)
	sched_lit.step_psychological(10.0, lit_ctx)
	sched_dark.step_psychological(10.0, dark_ctx)
	if sched_dark.get_tension() <= sched_lit.get_tension():
		printerr("  Tensão no escuro (%.4f) deveria crescer mais rápido que com luz (%.4f)." % [sched_dark.get_tension(), sched_lit.get_tension()])
		return false

	# 2. Determinismo com mesma seed + queda de tensão ao disparar
	var sched_a: AtmosphereScheduler = AtmosphereScheduler.new(2028, 1.0, 1.2)
	var sched_b: AtmosphereScheduler = AtmosphereScheduler.new(2028, 1.0, 1.2)
	sched_a.set_horror_intensity(3)
	sched_b.set_horror_intensity(3)
	sched_a.set_tension(0.8)
	sched_b.set_tension(0.8)

	var ids_a: Array[String] = []
	var ids_b: Array[String] = []
	var saw_drop: bool = false
	for _i: int in range(30):
		var before_t: float = sched_a.get_tension()
		var ev_a: Dictionary = sched_a.step_psychological(1.3, lit_ctx)
		var ev_b: Dictionary = sched_b.step_psychological(1.3, lit_ctx)
		if not ev_a.is_empty():
			ids_a.append(str(ev_a.get("id", "")))
			if sched_a.get_tension() < before_t:
				saw_drop = true
			if not ev_a.has("seed") or not ev_a.has("tension_at_trigger") or not ev_a.has("effective_intensity"):
				printerr("  Evento disparado sem metadados obrigatórios (seed/tension_at_trigger/effective_intensity).")
				return false
		if not ev_b.is_empty():
			ids_b.append(str(ev_b.get("id", "")))

	if ids_a.size() < 8:
		printerr("  Esperado >= 8 eventos psicológicos disparados, obtido %d." % ids_a.size())
		return false
	if ids_a != ids_b:
		printerr("  Sequência psicológica não determinística: %s != %s" % [str(ids_a), str(ids_b)])
		return false
	if not saw_drop:
		printerr("  Tensão não caiu após disparar eventos psicológicos.")
		return false

	# 3. Janela anti-repetição (últimos 8 IDs distintos quando há pool amplo)
	for i: int in range(ids_a.size()):
		var window_start: int = maxi(0, i - AtmosphereScheduler.PSYCH_RECENT_WINDOW_SIZE)
		for j: int in range(window_start, i):
			if ids_a[i] == ids_a[j]:
				printerr("  Repetição dentro da janela de 8 detectada: '%s' em %d e %d." % [ids_a[i], j, i])
				return false

	# 4. Filtro de fobias desabilitadas bloqueia 100%
	var sched_filter: AtmosphereScheduler = AtmosphereScheduler.new(515, 0.5, 0.6)
	sched_filter.set_horror_intensity(3)
	sched_filter.set_phobia_enabled(PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA, false)
	if sched_filter.is_phobia_enabled(PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA):
		printerr("  is_phobia_enabled deveria retornar false após desabilitar phonophobia.")
		return false
	for _i: int in range(30):
		var picked: Dictionary = sched_filter.force_pick_psychological_event(lit_ctx)
		if str(picked.get("phobia", "")) == PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA:
			printerr("  Evento de fobia desativada foi sorteado.")
			return false
	if not sched_filter.force_pick_psychological_event(lit_ctx, PsychologicalEventCatalog.PHOBIA_PHONOPHOBIA).is_empty():
		printerr("  force_pick_psychological_event com filtro de fobia desativada deveria retornar {}.")
		return false

	# 5. PROFILE_OFF nunca dispara
	var sched_off: AtmosphereScheduler = AtmosphereScheduler.new(77, 0.2, 0.3)
	sched_off.set_profile(AtmosphereScheduler.PROFILE_OFF)
	for _i: int in range(20):
		if not sched_off.step_psychological(2.0, lit_ctx).is_empty():
			printerr("  PROFILE_OFF disparou evento psicológico.")
			return false

	# 6. PROFILE_CONTEMPLATIVE limita intensidade efetiva a 1 mesmo se horror_intensity = 3
	var sched_cont: AtmosphereScheduler = AtmosphereScheduler.new(88, 0.5, 0.6)
	sched_cont.set_horror_intensity(3)
	sched_cont.set_profile(AtmosphereScheduler.PROFILE_CONTEMPLATIVE)
	var cont_fired: int = 0
	for _i: int in range(25):
		var ev_c: Dictionary = sched_cont.force_pick_psychological_event(lit_ctx)
		if ev_c.is_empty():
			continue
		cont_fired += 1
		if int(ev_c.get("intensity", 0)) != 1 or int(ev_c.get("effective_intensity", 0)) != 1:
			printerr("  PROFILE_CONTEMPLATIVE disparou evento com intensidade > 1: %s" % str(ev_c))
			return false
	if cont_fired == 0:
		printerr("  PROFILE_CONTEMPLATIVE não disparou nenhum evento de nível 1.")
		return false

	return true


func test_user_settings_horror_intensity_and_phobias_persistence() -> bool:
	var tmp_file: String = TMP_SETTINGS_PATH + CatalogRepository.TEMP_SUFFIX
	_cleanup_file(TMP_SETTINGS_PATH)
	_cleanup_file(tmp_file)

	var ok: bool = true
	var s: UserSettings = UserSettings.new()
	if s.horror_intensity != UserSettings.DEFAULT_HORROR_INTENSITY:
		printerr("  Default horror_intensity deveria ser 2.")
		ok = false
	if s.enabled_phobias.size() != 8 or not s.is_phobia_enabled(PsychologicalEventCatalog.PHOBIA_SCOPOPHOBIA):
		printerr("  Defaults de enabled_phobias deveriam incluir as 8 fobias ativas.")
		ok = false

	# Clamp 1..3 e aplicação parcial de fobias via from_dict
	s.from_dict({
		"horror_intensity": 99,
		"enabled_phobias": {
			"nyctophobia": false,
			"chronophobia": false,
			"fobia_inexistente": false,
		},
	})
	if s.horror_intensity != UserSettings.MAX_HORROR_INTENSITY:
		printerr("  Clamp superior de horror_intensity falhou: %d." % s.horror_intensity)
		ok = false
	if s.is_phobia_enabled("nyctophobia") or s.is_phobia_enabled("chronophobia"):
		printerr("  Fobias desabilitadas via from_dict não foram aplicadas.")
		ok = false
	if not s.is_phobia_enabled("megalophobia") or s.enabled_phobias.size() != 8:
		printerr("  Sanitização de enabled_phobias deveria preservar as 8 fobias válidas.")
		ok = false

	s.horror_intensity = -5
	s.clamp_all()
	if s.horror_intensity != UserSettings.MIN_HORROR_INTENSITY:
		printerr("  Clamp inferior de horror_intensity falhou: %d." % s.horror_intensity)
		ok = false

	s.horror_intensity = 3
	s.set_phobia_enabled("phonophobia", false)
	if s.save_to_file(TMP_SETTINGS_PATH) != OK:
		printerr("  save_to_file falhou.")
		ok = false

	var reloaded: UserSettings = UserSettings.new()
	if reloaded.load_from_file(TMP_SETTINGS_PATH) != OK:
		printerr("  load_from_file falhou.")
		ok = false
	elif (
		reloaded.horror_intensity != 3
		or reloaded.is_phobia_enabled("nyctophobia")
		or reloaded.is_phobia_enabled("chronophobia")
		or reloaded.is_phobia_enabled("phonophobia")
		or not reloaded.is_phobia_enabled("claustrophobia")
	):
		printerr("  Round-trip de horror_intensity/enabled_phobias divergente: int=%d map=%s" % [reloaded.horror_intensity, str(reloaded.enabled_phobias)])
		ok = false

	# Retrocompatibilidade com arquivo legado sem as novas chaves
	var legacy_cfg: ConfigFile = ConfigFile.new()
	legacy_cfg.set_value("atmosphere", "mood_preset", "cold_rain")
	var f: FileAccess = FileAccess.open(TMP_SETTINGS_PATH, FileAccess.WRITE)
	if f != null:
		f.store_string(legacy_cfg.encode_to_text())
		f.close()
	var legacy: UserSettings = UserSettings.new()
	if legacy.load_from_file(TMP_SETTINGS_PATH) != OK:
		printerr("  Falha ao carregar settings.cfg legado.")
		ok = false
	elif legacy.horror_intensity != 2 or legacy.enabled_phobias.size() != 8:
		printerr("  Defaults legados incorretos: int=%d size=%d" % [legacy.horror_intensity, legacy.enabled_phobias.size()])
		ok = false
	else:
		for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
			if not legacy.is_phobia_enabled(phobia_id):
				printerr("  Arquivo legado deveria habilitar '%s' por padrão." % phobia_id)
				ok = false

	var c1: bool = _cleanup_file(TMP_SETTINGS_PATH)
	var c2: bool = _cleanup_file(tmp_file)
	if not (c1 and c2):
		printerr("  Falha ao limpar arquivos temporários do Teste Lote 28A.")
		ok = false
	return ok


func test_void_audio_player_psychological_foley_lazy_cache_and_duck_ambient() -> bool:
	var cue_types: Array[String] = VoidAudioPlayer.get_psychological_cue_types()
	if cue_types.size() != 10:
		printerr("  Esperado exatamente 10 cues psicológicos, obtido %d." % cue_types.size())
		return false

	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	# Garante lazy synthesis: nada deve ter sido pré-aquecido no boot
	if not player._psych_sfx_cache.is_empty():
		printerr("  _psych_sfx_cache não deveria ser populado no prewarm de boot.")
		ok = false

	for cue_type: String in cue_types:
		var stream_1: AudioStreamWAV = player.get_psychological_cue_stream(cue_type)
		var stream_2: AudioStreamWAV = player.get_psychological_cue_stream(cue_type)
		if stream_1 == null or stream_1 != stream_2:
			printerr("  Cache lazy falhou para cue '%s'." % cue_type)
			ok = false
			continue
		if stream_1.format != AudioStreamWAV.FORMAT_16_BITS or stream_1.mix_rate != VoidAudioPlayer.MIX_RATE:
			printerr("  Formato/mix_rate inválido em '%s'." % cue_type)
			ok = false
			continue
		var pcm: PackedByteArray = stream_1.data
		if pcm.size() < 200 or (pcm.size() % 2) != 0:
			printerr("  PCM vazio ou tamanho inválido em '%s': %d." % [cue_type, pcm.size()])
			ok = false
			continue
		var sample_count: int = int(pcm.size() / 2)
		var peak: float = 0.0
		for i: int in range(sample_count):
			var norm: float = float(pcm.decode_s16(i * 2)) / 32767.0
			if is_nan(norm) or is_inf(norm) or absf(norm) > 1.001:
				printerr("  Sample inválido em '%s' idx=%d." % [cue_type, i])
				ok = false
				break
			peak = maxf(peak, absf(norm))
		if peak <= 0.05 or peak > 0.855:
			printerr("  Pico fora da faixa segura (0.05, 0.85] em '%s': %.4f." % [cue_type, peak])
			ok = false
		var first_s: float = absf(float(pcm.decode_s16(0)) / 32767.0)
		var last_s: float = absf(float(pcm.decode_s16((sample_count - 1) * 2)) / 32767.0)
		if first_s > 0.02 or last_s > 0.02:
			printerr("  Fade nas bordas ausente em '%s' (first=%.4f last=%.4f)." % [cue_type, first_s, last_s])
			ok = false

	# Fallback seguro para cue desconhecido
	if player.get_psychological_cue_stream("cue_inexistente") == null:
		printerr("  Fallback de cue desconhecido retornou nulo.")
		ok = false

	# Chamadas 3D/2D não devem falhar
	player.play_psychological_sfx_3d("triple_knock", Vector3(2.0, 1.0, -3.0), 0.85)
	player.play_psychological_sfx_2d("heartbeat", 0.75)

	# Ducking suave e retorno para 1.0 + _process desativado no fim
	player.duck_ambient(2.0, 0.0)
	if not player.is_processing():
		printerr("  duck_ambient deveria ativar _process.")
		ok = false
	for _i: int in range(20):
		player._process(0.05)
	if player.get_ambient_duck_factor() >= 0.25:
		printerr("  get_ambient_duck_factor() deveria ter caído durante duck_ambient (obtido %.3f)." % player.get_ambient_duck_factor())
		ok = false
	for _i: int in range(80):
		player._process(0.05)
	if not is_equal_approx(player.get_ambient_duck_factor(), 1.0):
		printerr("  get_ambient_duck_factor() deveria restaurar para 1.0 (obtido %.3f)." % player.get_ambient_duck_factor())
		ok = false
	if player.is_processing():
		printerr("  VoidAudioPlayer deveria desligar _process após concluir ducking.")
		ok = false

	_dispose_audio_player(player)
	return ok


func test_atmosphere_overlay_visual_pulses_and_idle_zero_cost() -> bool:
	var overlay: AtmosphereOverlay = AtmosphereOverlay.new()
	overlay._ready()

	var ok: bool = true
	if overlay.is_processing():
		printerr("  AtmosphereOverlay deveria iniciar com _process desativado em repouso.")
		ok = false

	var mat: ShaderMaterial = overlay.get_shader_material()
	if mat == null or mat.shader == null:
		printerr("  AtmosphereOverlay sem ShaderMaterial.")
		overlay.free()
		return false
	var code: String = mat.shader.code
	if code.contains("SCREEN_TEXTURE") or code.contains("for (") or code.contains("for(") or code.contains("while"):
		printerr("  Shader do AtmosphereOverlay não pode conter SCREEN_TEXTURE ou loops.")
		ok = false

	var effects: Array[String] = [
		AtmosphereOverlay.PULSE_VIGNETTE,
		AtmosphereOverlay.PULSE_TUNNEL_SQUEEZE,
		AtmosphereOverlay.PULSE_COLD_FLASH,
		AtmosphereOverlay.PULSE_PERIPHERAL_TREMOR,
	]
	for eff: String in effects:
		overlay.trigger_visual_pulse(eff, 0.72, 1.0)
		if not overlay.is_processing():
			printerr("  trigger_visual_pulse('%s') deveria ativar _process." % eff)
			ok = false
		if absf(overlay.get_active_pulse_strength(eff) - 0.72) > 0.001:
			printerr("  Força inicial inesperada em '%s': %.4f." % [eff, overlay.get_active_pulse_strength(eff)])
			ok = false
		overlay.step_visual_pulses(0.5)
		var mid: float = overlay.get_active_pulse_strength(eff)
		if mid <= 0.05 or mid >= 0.72:
			printerr("  Decaimento intermediário inesperado em '%s': %.4f." % [eff, mid])
			ok = false
		overlay.step_visual_pulses(0.6)
		if not is_equal_approx(overlay.get_active_pulse_strength(eff), 0.0):
			printerr("  Pulso '%s' deveria zerar após concluir duração." % eff)
			ok = false
		if overlay.is_processing():
			printerr("  AtmosphereOverlay deveria desligar _process quando '%s' zerou." % eff)
			ok = false

	overlay.trigger_visual_pulse("cold_flash", 0.5, 2.0)
	overlay.clear_visual_pulses()
	if overlay.is_processing() or not is_equal_approx(overlay.get_active_pulse_strength("cold_flash"), 0.0):
		printerr("  clear_visual_pulses deveria zerar pulsos e desligar _process.")
		ok = false

	overlay.free()
	return ok


func test_atmosphere_scheduler_legacy_backwards_compatibility_and_reset() -> bool:
	var zero_cds: Dictionary = {
		AtmosphereScheduler.EVENT_BOOK_FALL: 0.0,
		AtmosphereScheduler.EVENT_SHELF_WATCHER: 0.0,
		AtmosphereScheduler.EVENT_LAMP_FLICKER: 0.0,
		AtmosphereScheduler.EVENT_DISTANT_SOUND: 0.0,
		AtmosphereScheduler.EVENT_BOOK_NUDGE: 0.0,
	}
	var sched: AtmosphereScheduler = AtmosphereScheduler.new(2026, 0.5, 0.6, zero_cds)
	var ctx: Dictionary = {
		"events_enabled": true,
		"sound_enabled": true,
		"modal_open": false,
		"has_shelves": true,
		"has_fall_candidates": true,
		"has_nudge_candidate": true,
		"lamp_on": true,
		"taygeta_active": true,
	}

	var seen_legacy: Dictionary = {}
	for _i: int in range(60):
		var ev: String = sched.step_contextual(1.0, ctx)
		if ev != AtmosphereScheduler.EVENT_NONE:
			seen_legacy[ev] = true
	for expected_ev: String in AtmosphereScheduler.ALL_EVENT_TYPES:
		if not seen_legacy.has(expected_ev):
			printerr("  Tipo legado '%s' ausente na regressão de step_contextual." % expected_ev)
			return false

	# step() legado continua retornando apenas EVENT_BOOK_FALL / EVENT_SHELF_WATCHER
	var legacy_step_ok: bool = false
	for _i: int in range(20):
		var ev_step: String = sched.step(1.0, 2, true, false)
		if ev_step == AtmosphereScheduler.EVENT_BOOK_FALL or ev_step == AtmosphereScheduler.EVENT_SHELF_WATCHER:
			legacy_step_ok = true
		elif ev_step != AtmosphereScheduler.EVENT_NONE:
			printerr("  step() legado retornou tipo inesperado: '%s'." % ev_step)
			return false
	if not legacy_step_ok:
		printerr("  step() legado nunca disparou em 20 passos.")
		return false

	# Popula estado psicológico e valida reset_pacing_state()
	sched.set_tension(0.85)
	var triggered: Dictionary = sched.force_pick_psychological_event(ctx)
	if triggered.is_empty() or sched.get_last_psychological_event().is_empty():
		printerr("  Falha ao popular estado psicológico antes do reset.")
		return false

	sched.reset_pacing_state()
	if (
		sched.get_last_event_type() != AtmosphereScheduler.EVENT_NONE
		or not is_equal_approx(sched.get_tension(), 0.0)
		or not sched.get_last_psychological_event().is_empty()
		or not sched._psych_event_cooldowns.is_empty()
		or not sched._recent_event_ids.is_empty()
	):
		printerr("  reset_pacing_state() não limpou completamente o estado legado + psicológico.")
		return false

	return true
