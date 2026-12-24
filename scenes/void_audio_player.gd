class_name VoidAudioPlayer
extends Node

const MIX_RATE: int = 22050
const AMBIENT_VOLUME_DB: float = -23.0
const SFX_VOLUME_DB: float = -10.0
const DISTANT_VOLUME_DB: float = -5.0
const DEFAULT_MASTER_VOLUME: float = 0.85
const SILENT_MASTER_VOLUME_DB: float = -80.0
const RUSTLE_DURATION_SEC: float = 0.82
const STEP_DURATION_SEC: float = 0.34
const STEP_INTERVAL_SEC: float = 0.52

var _muted: bool = false
var _master_volume: float = DEFAULT_MASTER_VOLUME
var _is_headless: bool = false
var _ambient_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null
var _distant_player: AudioStreamPlayer = null

var _ambient_stream: AudioStreamWAV = null
var _thud_streams: Dictionary = {}
var _postit_foley_streams: Dictionary = {}
var _click_stream: AudioStreamWAV = null
var _retreat_stream: AudioStreamWAV = null
var _lamp_crackle_stream: AudioStreamWAV = null
var _sfx_base_volume_db: float = SFX_VOLUME_DB
var _distant_base_volume_db: float = DISTANT_VOLUME_DB


func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"

	_ambient_stream = _build_ambient_drone_wav(2.0)
	_get_book_thud_stream(1.0)
	_click_stream = _build_dry_click_wav(0.036)
	_retreat_stream = _build_watcher_retreat_wav(0.24)
	_lamp_crackle_stream = _build_lamp_crackle_wav(0.075)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientDronePlayer"
	_ambient_player.stream = _ambient_stream
	_ambient_player.volume_db = AMBIENT_VOLUME_DB + _get_master_volume_db()
	add_child(_ambient_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "DrySfxPlayer"
	_sfx_player.volume_db = SFX_VOLUME_DB + _get_master_volume_db()
	add_child(_sfx_player)

	_distant_player = AudioStreamPlayer.new()
	_distant_player.name = "DistantSoundPlayer"
	_distant_player.finished.connect(_on_distant_sound_finished)
	add_child(_distant_player)

	if not _is_headless and not _muted:
		_ambient_player.play()


func _exit_tree() -> void:
	if _ambient_player != null:
		_ambient_player.stop()
		_ambient_player.stream = null
	if _sfx_player != null:
		_sfx_player.stop()
		_sfx_player.stream = null
	if _distant_player != null:
		_distant_player.stop()
		_distant_player.stream = null
	_ambient_stream = null
	_thud_streams.clear()
	_postit_foley_streams.clear()
	_click_stream = null
	_retreat_stream = null
	_lamp_crackle_stream = null


func set_muted(muted: bool) -> void:
	_muted = muted
	if _ambient_player == null:
		return
	if _muted:
		_ambient_player.stop()
		if _sfx_player != null:
			_sfx_player.stop()
		if _distant_player != null:
			_distant_player.stop()
			_distant_player.stream = null
	elif not _is_headless:
		if not _ambient_player.playing:
			_ambient_player.play()


func is_muted() -> bool:
	return _muted


func set_master_volume(value: float) -> void:
	_master_volume = clampf(value, 0.0, 1.0)
	var master_db: float = _get_master_volume_db()
	if _ambient_player != null:
		_ambient_player.volume_db = AMBIENT_VOLUME_DB + master_db
	if _sfx_player != null:
		_sfx_player.volume_db = _sfx_base_volume_db + master_db
	if _distant_player != null and _distant_player.stream != null:
		_distant_player.volume_db = _distant_base_volume_db + master_db


func get_master_volume() -> float:
	return _master_volume


func _get_master_volume_db() -> float:
	if _master_volume <= 0.001:
		return SILENT_MASTER_VOLUME_DB
	return linear_to_db(_master_volume)


func play_book_thud(thickness_factor: float = 1.0) -> void:
	_play_sfx(_get_book_thud_stream(thickness_factor), SFX_VOLUME_DB)


func play_postit_foley(action: String) -> void:
	var clean_action: String = action.strip_edges().to_lower()
	if not _postit_foley_streams.has(clean_action):
		_postit_foley_streams[clean_action] = _build_postit_foley_wav(clean_action)
	var stream: AudioStreamWAV = _postit_foley_streams[clean_action] as AudioStreamWAV
	_play_sfx(stream, SFX_VOLUME_DB - 4.0)


func play_ui_click() -> void:
	_play_sfx(_click_stream, SFX_VOLUME_DB - 3.0)


func play_watcher_retreat() -> void:
	_play_sfx(_retreat_stream, SFX_VOLUME_DB - 5.0)


func play_lamp_flicker() -> void:
	_play_sfx(_lamp_crackle_stream, SFX_VOLUME_DB - 9.0)


func play_distant_sound_cue(cue: Dictionary) -> void:
	if _muted or _is_headless or _distant_player == null:
		return

	var subtype: String = str(cue.get("subtype", ""))
	if subtype != AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE and subtype != AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS:
		return

	var pan: float = clampf(float(cue.get("pan", 0.0)), -0.85, 0.85)
	var volume_scale: float = clampf(float(cue.get("volume_scale", 0.25)), 0.25, 0.55)
	var step_count: int = clampi(int(cue.get("step_count", 0)), 2, 5)
	var stream: AudioStreamWAV = _build_distant_sound_wav(subtype, pan, step_count)
	if stream == null:
		return

	_distant_player.stop()
	_distant_player.stream = null
	_distant_player.stream = stream
	_distant_base_volume_db = linear_to_db(volume_scale) + DISTANT_VOLUME_DB
	_distant_player.volume_db = _distant_base_volume_db + _get_master_volume_db()
	_distant_player.play()


func _on_distant_sound_finished() -> void:
	if _distant_player != null and not _distant_player.playing:
		_distant_player.stream = null


func _play_sfx(stream: AudioStreamWAV, volume_db: float) -> void:
	if _muted or _is_headless or _sfx_player == null or stream == null:
		return
	_sfx_player.stop()
	_sfx_player.stream = stream
	_sfx_base_volume_db = volume_db
	_sfx_player.volume_db = volume_db + _get_master_volume_db()
	_sfx_player.play()


func _build_lamp_crackle_wav(duration_sec: float) -> AudioStreamWAV:
	var sample_count: int = int(round(duration_sec * float(MIX_RATE)))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5713
	var lowpass: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(duration_sec, 0.001)
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, 0.38)
		var envelope: float = exp(-progress * 16.0)
		var tone: float = sin(TAU * (760.0 - 240.0 * progress) * t) * 0.25
		var sample: float = (lowpass * 0.48 + tone) * envelope * 0.20
		var s16: int = clampi(int(round(sample * 32767.0)), -32768, 32767)
		pcm.encode_s16(idx * 2, s16)

	return _finalize_oneshot_wav(pcm)


func _build_distant_sound_wav(subtype: String, pan: float, step_count: int) -> AudioStreamWAV:
	var is_steps: bool = subtype == AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS
	var duration_sec: float = RUSTLE_DURATION_SEC
	if is_steps:
		duration_sec = float(step_count - 1) * STEP_INTERVAL_SEC + STEP_DURATION_SEC

	var sample_count: int = int(round(duration_sec * float(MIX_RATE)))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 4)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.randomize()
	var lowpass: float = 0.0
	var pan_angle: float = (clampf(pan, -1.0, 1.0) + 1.0) * PI * 0.25
	var left_gain: float = cos(pan_angle)
	var right_gain: float = sin(pan_angle)

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, 0.12 if is_steps else 0.075)
		var sample: float = 0.0

		if is_steps:
			var step_idx: int = int(floor(t / STEP_INTERVAL_SEC))
			var local_t: float = t - float(step_idx) * STEP_INTERVAL_SEC
			if step_idx < step_count and local_t < STEP_DURATION_SEC:
				var step_progress: float = local_t / STEP_DURATION_SEC
				var envelope: float = exp(-step_progress * 7.5)
				var phase: float = TAU * (76.0 * local_t - 24.0 * local_t * local_t)
				var footfall: float = sin(phase) * 0.30 + lowpass * 0.46
				sample = footfall * envelope * sin(PI * step_progress)
		else:
			var rustle_progress: float = t / RUSTLE_DURATION_SEC
			var envelope: float = pow(maxf(sin(PI * rustle_progress), 0.0), 0.65)
			var dry_tick: float = noise_raw * 0.16 * exp(-rustle_progress * 12.0)
			sample = (lowpass * 0.62 + dry_tick) * envelope * 0.48

		sample *= 1.45
		sample = clampf(sample, -0.9, 0.9)
		var left_s16: int = clampi(int(round(sample * left_gain * 32767.0)), -32768, 32767)
		var right_s16: int = clampi(int(round(sample * right_gain * 32767.0)), -32768, 32767)
		pcm.encode_s16(idx * 4, left_s16)
		pcm.encode_s16(idx * 4 + 2, right_s16)

	return _finalize_stereo_oneshot_wav(pcm)


func _build_ambient_drone_wav(duration_sec: float) -> AudioStreamWAV:
	var sample_count: int = int(round(duration_sec * float(MIX_RATE)))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	# Frequências com número inteiro exato de ciclos em 2.0s para loop contínuo sem estalo
	var f1: float = 54.0
	var f2: float = 81.0
	var f3: float = 108.5

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var lfo: float = 0.85 + 0.15 * sin(TAU * 0.5 * t)
		var sample: float = (
			sin(TAU * f1 * t) * 0.42
			+ sin(TAU * f2 * t) * 0.24
			+ sin(TAU * f3 * t) * 0.10
		) * 0.22 * lfo
		var s16: int = clampi(int(round(sample * 32767.0)), -32768, 32767)
		pcm.encode_s16(idx * 2, s16)

	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = sample_count
	wav.data = pcm
	return wav


func _get_book_thud_stream(thickness_factor: float) -> AudioStreamWAV:
	var bucket: float = roundf(clampf(thickness_factor, 0.5, 3.0) * 10.0) / 10.0
	if not _thud_streams.has(bucket):
		_thud_streams[bucket] = _build_book_thud_wav(bucket)
	return _thud_streams[bucket] as AudioStreamWAV


func _build_book_thud_wav(thickness_factor: float) -> AudioStreamWAV:
	var profile: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_profile(
		thickness_factor
	)
	var decay_sec: float = float(profile["decay_sec"])
	var base_freq_hz: float = float(profile["base_freq_hz"])
	var lowpass_hz: float = float(profile["lowpass_hz"])
	var gain_scale: float = float(profile["gain_scale"])
	var duration_sec: float = decay_sec * 3.2
	var sample_count: int = int(round(duration_sec * float(MIX_RATE)))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4041 + int(round(thickness_factor * 100.0))
	var phase: float = 0.0
	var lowpass: float = 0.0
	var lowpass_alpha: float = 1.0 - exp(-TAU * lowpass_hz / float(MIX_RATE))

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(decay_sec, 0.001)
		var env: float = exp(-progress)
		var freq: float = lerpf(
			base_freq_hz,
			base_freq_hz * 0.36,
			clampf(progress * 0.72, 0.0, 1.0)
		)
		phase += TAU * freq / float(MIX_RATE)

		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, lowpass_alpha)
		var burst_env: float = exp(-progress * 2.6)

		var sample: float = clampf(
			(sin(phase) * 0.68 * env + lowpass * 0.42 * burst_env) * gain_scale,
			-0.9,
			0.9
		)
		var s16: int = clampi(int(round(sample * 32767.0)), -32768, 32767)
		pcm.encode_s16(idx * 2, s16)

	return _finalize_oneshot_wav(pcm)


func _build_postit_foley_wav(action: String) -> AudioStreamWAV:
	var profile: Dictionary = ProceduralAtmosphereProfile.compute_postit_foley_profile(action)
	var duration_sec: float = float(profile["duration_sec"])
	var band_center_hz: float = float(profile["band_center_hz"])
	var gain_scale: float = float(profile["gain_scale"])
	var pitch_sweep: float = float(profile["pitch_sweep"])
	var sample_count: int = int(round(duration_sec * float(MIX_RATE)))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7817 if action == "attach" else 9271
	var lowpass: float = 0.0
	var filter_alpha: float = 1.0 - exp(-TAU * band_center_hz / float(MIX_RATE))

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(duration_sec, 0.001)
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, filter_alpha)
		var band_noise: float = noise_raw - lowpass
		var freq: float = band_center_hz * (1.0 + pitch_sweep * progress)
		var envelope: float = pow(maxf(sin(PI * progress), 0.0), 0.7)
		var paper_scrape: float = band_noise * 0.58 + sin(TAU * freq * t) * 0.18
		var sample: float = clampf(paper_scrape * envelope * gain_scale, -0.9, 0.9)
		var s16: int = clampi(int(round(sample * 32767.0)), -32768, 32767)
		pcm.encode_s16(idx * 2, s16)

	return _finalize_oneshot_wav(pcm)


func _build_dry_click_wav(duration_sec: float) -> AudioStreamWAV:
	var sample_count: int = int(round(duration_sec * float(MIX_RATE)))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8821

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(duration_sec, 0.001)
		var env: float = exp(-progress * 18.0)
		var tone: float = sin(TAU * 620.0 * t) * 0.35 + sin(TAU * 1340.0 * t) * 0.20
		var knock: float = rng.randf_range(-1.0, 1.0) * 0.25 * exp(-progress * 32.0)
		var sample: float = (tone + knock) * env * 0.65
		var s16: int = clampi(int(round(sample * 32767.0)), -32768, 32767)
		pcm.encode_s16(idx * 2, s16)

	return _finalize_oneshot_wav(pcm)


func _build_watcher_retreat_wav(duration_sec: float) -> AudioStreamWAV:
	var sample_count: int = int(round(duration_sec * float(MIX_RATE)))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9099
	var lowpass: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(duration_sec, 0.001)
		var env: float = sin(PI * progress) * (1.0 - progress * 0.35)
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, 0.12)
		var hum: float = sin(TAU * lerpf(92.0, 56.0, progress) * t) * 0.22
		var sample: float = (lowpass * 0.45 + hum) * env * 0.55
		var s16: int = clampi(int(round(sample * 32767.0)), -32768, 32767)
		pcm.encode_s16(idx * 2, s16)

	return _finalize_oneshot_wav(pcm)


func _finalize_oneshot_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = pcm
	return wav


func _finalize_stereo_oneshot_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = true
	wav.loop_mode = AudioStreamWAV.LOOP_DISABLED
	wav.data = pcm
	return wav