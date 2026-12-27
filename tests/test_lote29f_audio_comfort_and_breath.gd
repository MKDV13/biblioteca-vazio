class_name TestLote29fAudioComfortAndBreath
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_audio_fatigue_control_and_harsh_highs_bounded", "callable": Callable(self, "test_audio_fatigue_control_and_harsh_highs_bounded")},
		{"name": "test_eerie_exhale_natural_warm_breath_profile", "callable": Callable(self, "test_eerie_exhale_natural_warm_breath_profile")},
		{"name": "test_catalog_hygiene_lectern_micro_creep_no_duplicate_sfx", "callable": Callable(self, "test_catalog_hygiene_lectern_micro_creep_no_duplicate_sfx")},
		{"name": "test_prewarm_sync_and_clean_teardown_zero_orphans", "callable": Callable(self, "test_prewarm_sync_and_clean_teardown_zero_orphans")},
	]


func _dispose_audio_player(player: VoidAudioPlayer) -> void:
	if player == null or not is_instance_valid(player):
		return
	player._exit_tree()
	player.free()


func _validate_pcm_stream(
	stream: AudioStreamWAV,
	label: String,
	max_peak: float = 0.65,
	max_edge_abs: float = 0.02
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
	if dc >= 0.02:
		printerr("  [%s] DC offset residual elevado: %.5f" % [label, dc])
		return false
	var first_s: float = absf(float(pcm.decode_s16(0)) / 32767.0)
	var last_s: float = absf(float(pcm.decode_s16((sample_count - 1) * 2)) / 32767.0)
	if first_s > max_edge_abs or last_s > max_edge_abs:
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


func _compute_two_pole_hp_rms(stream: AudioStreamWAV, cutoff_hz: float) -> float:
	var pcm: PackedByteArray = stream.data
	var total: int = int(pcm.size() / 2)
	if total < 2:
		return 0.0
	var alpha: float = VoidAudioPlayer.compute_one_pole_alpha(cutoff_hz, stream.mix_rate)
	var lp1: float = 0.0
	var lp2: float = 0.0
	var sum_sq: float = 0.0
	for i: int in range(total):
		var s: float = float(pcm.decode_s16(i * 2)) / 32767.0
		lp1 = lerpf(lp1, s, alpha)
		var hp1: float = s - lp1
		lp2 = lerpf(lp2, hp1, alpha)
		var hp2: float = hp1 - lp2
		sum_sq += hp2 * hp2
	return sqrt(sum_sq / float(total))


func _compute_band_rms(stream: AudioStreamWAV, low_hz: float, high_hz: float) -> float:
	var pcm: PackedByteArray = stream.data
	var total: int = int(pcm.size() / 2)
	if total < 2:
		return 0.0
	var lp_alpha: float = VoidAudioPlayer.compute_one_pole_alpha(high_hz, stream.mix_rate)
	var hp_alpha: float = VoidAudioPlayer.compute_one_pole_alpha(low_hz, stream.mix_rate)
	var lp: float = 0.0
	var hp: float = 0.0
	var sum_sq: float = 0.0
	for i: int in range(total):
		var s: float = float(pcm.decode_s16(i * 2)) / 32767.0
		lp = lerpf(lp, s, lp_alpha)
		hp = lerpf(hp, lp, hp_alpha)
		var band: float = lp - hp
		sum_sq += band * band
	return sqrt(sum_sq / float(total))


func test_audio_fatigue_control_and_harsh_highs_bounded() -> bool:
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	var labels: Array[String] = [
		"page_turn_fwd",
		"page_turn_back",
		"lectern_slide_in",
		"lectern_slide_out",
		"wood_creak",
		"eerie_exhale",
	]
	var streams: Array[AudioStreamWAV] = [
		player.get_page_turn_stream(1),
		player.get_page_turn_stream(-1),
		player.get_lectern_slide_stream(true),
		player.get_lectern_slide_stream(false),
		player.get_psychological_cue_stream("wood_creak"),
		player.get_psychological_cue_stream("eerie_exhale"),
	]

	for i: int in range(streams.size()):
		var lbl: String = labels[i]
		var st: AudioStreamWAV = streams[i]
		if not _validate_pcm_stream(st, lbl, 0.65, 0.02):
			ok = false
			continue
		var total_rms: float = _compute_ratio_rms(st, 0.0, 1.0)
		var harsh_3k_rms: float = _compute_two_pole_hp_rms(st, 3000.0)
		var harsh_ratio: float = harsh_3k_rms / maxf(total_rms, 0.0001)
		if harsh_ratio >= 0.22:
			printerr("  [%s] Razão de energia estridente (>3kHz) alta demais: %.3f (harsh=%.4f total=%.4f)" % [lbl, harsh_ratio, harsh_3k_rms, total_rms])
			ok = false

	for i: int in range(streams.size()):
		for j: int in range(i + 1, streams.size()):
			if streams[i] != null and streams[j] != null and streams[i].data == streams[j].data:
				printerr("  Streams '%s' e '%s' geraram PCM idêntico." % [labels[i], labels[j]])
				ok = false

	_dispose_audio_player(player)
	return ok


func test_eerie_exhale_natural_warm_breath_profile() -> bool:
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	var stream: AudioStreamWAV = player.get_psychological_cue_stream("eerie_exhale")
	if not _validate_pcm_stream(stream, "eerie_exhale", 0.48, 0.01):
		_dispose_audio_player(player)
		return false

	var sample_count: int = int(stream.data.size() / 2)
	var duration_sec: float = float(sample_count) / float(VoidAudioPlayer.MIX_RATE)
	if duration_sec < 1.40:
		printerr("  [eerie_exhale] Duração curta demais para expiração lenta: %.3fs (< 1.40s)" % duration_sec)
		ok = false

	var early_rms: float = _compute_ratio_rms(stream, 0.0, 0.15)
	var central_rms: float = _compute_ratio_rms(stream, 0.25, 0.60)
	if early_rms >= central_rms * 0.30:
		printerr("  [eerie_exhale] Entrada inicial alta demais (early=%.4f central=%.4f)." % [early_rms, central_rms])
		ok = false

	var total_rms: float = _compute_ratio_rms(stream, 0.0, 1.0)
	var harsh_3k_rms: float = _compute_two_pole_hp_rms(stream, 3000.0)
	var harsh_ratio: float = harsh_3k_rms / maxf(total_rms, 0.0001)
	if harsh_ratio >= 0.12:
		printerr("  [eerie_exhale] Chiado agudo (>3kHz) excessivo: ratio=%.3f (harsh=%.4f total=%.4f)." % [harsh_ratio, harsh_3k_rms, total_rms])
		ok = false

	var warm_rms: float = _compute_band_rms(stream, 180.0, 1200.0)
	if warm_rms <= harsh_3k_rms * 2.5:
		printerr("  [eerie_exhale] Faixa quente (180-1200Hz) deveria dominar agudos >3kHz (warm=%.4f harsh=%.4f)." % [warm_rms, harsh_3k_rms])
		ok = false

	_dispose_audio_player(player)
	return ok


func test_catalog_hygiene_lectern_micro_creep_no_duplicate_sfx() -> bool:
	var all_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events()
	if all_events.size() != 72:
		printerr("  Esperado 72 eventos, obtido %d." % all_events.size())
		return false
	if PsychologicalEventCatalog.get_all_phobias().size() != 8:
		printerr("  Esperado 8 fobias.")
		return false

	var ok: bool = true
	var lectern_ev: Dictionary = PsychologicalEventCatalog.get_event_by_id("auto_lectern_micro_creep")
	if lectern_ev.is_empty():
		printerr("  Evento auto_lectern_micro_creep não encontrado.")
		return false
	var lectern_params: Dictionary = lectern_ev.get("params", {}) as Dictionary
	var lectern_cue: String = str(lectern_params.get("sfx_cue", "")).strip_edges().to_lower()
	if not lectern_cue.is_empty():
		printerr("  auto_lectern_micro_creep deveria ter sfx_cue == '', obtido '%s'." % lectern_cue)
		ok = false

	var expected_cues: Array[String] = VoidAudioPlayer.get_psychological_cue_types()
	var cue_counts: Dictionary = {}
	for c: String in expected_cues:
		cue_counts[c] = 0

	for ev: Dictionary in all_events:
		var params: Dictionary = ev.get("params", {}) as Dictionary
		var cue: String = str(params.get("sfx_cue", "")).strip_edges().to_lower()
		if not cue.is_empty():
			if not expected_cues.has(cue):
				printerr("  Evento '%s' usa cue desconhecido '%s'." % [str(ev.get("id", "")), cue])
				ok = false
			else:
				cue_counts[cue] = int(cue_counts[cue]) + 1

	var wood_creak_count: int = int(cue_counts.get("wood_creak", 0))
	if wood_creak_count < 4:
		printerr("  wood_creak deveria permanecer ativo em >= 4 eventos, obtido %d." % wood_creak_count)
		ok = false

	for c: String in expected_cues:
		if int(cue_counts.get(c, 0)) < 1:
			printerr("  Cue psicológico '%s' não é referenciado por nenhum evento." % c)
			ok = false

	return ok


func test_prewarm_sync_and_clean_teardown_zero_orphans() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var ok: bool = true
	if not player.is_audio_prewarm_ready():
		printerr("  flush_prewarm_sync() não deixou is_audio_prewarm_ready() == true.")
		ok = false

	player.play_page_turn_foley(1)
	player.play_page_turn_foley(-1)
	player.play_lectern_slide_3d(Vector3(0.0, 0.82, 0.10), true)
	player.play_psychological_sfx_3d("wood_creak", Vector3(1.2, 1.0, -2.5), 0.75)
	player.play_psychological_sfx_2d("eerie_exhale", 0.80)

	_dispose_audio_player(player)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos detectado: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	return ok
