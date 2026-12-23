class_name VoidAudioPlayer
extends Node

const MIX_RATE: int = 22050
const AMBIENT_VOLUME_DB: float = -23.0
const SFX_VOLUME_DB: float = -10.0

var _muted: bool = false
var _is_headless: bool = false
var _ambient_player: AudioStreamPlayer = null
var _sfx_player: AudioStreamPlayer = null

var _ambient_stream: AudioStreamWAV = null
var _thud_stream: AudioStreamWAV = null
var _click_stream: AudioStreamWAV = null
var _retreat_stream: AudioStreamWAV = null


func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"

	_ambient_stream = _build_ambient_drone_wav(2.0)
	_thud_stream = _build_book_thud_wav(0.20)
	_click_stream = _build_dry_click_wav(0.036)
	_retreat_stream = _build_watcher_retreat_wav(0.24)

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientDronePlayer"
	_ambient_player.stream = _ambient_stream
	_ambient_player.volume_db = AMBIENT_VOLUME_DB
	add_child(_ambient_player)

	_sfx_player = AudioStreamPlayer.new()
	_sfx_player.name = "DrySfxPlayer"
	_sfx_player.volume_db = SFX_VOLUME_DB
	add_child(_sfx_player)

	if not _is_headless and not _muted:
		_ambient_player.play()


func set_muted(muted: bool) -> void:
	_muted = muted
	if _ambient_player == null:
		return
	if _muted:
		_ambient_player.stop()
		if _sfx_player != null:
			_sfx_player.stop()
	elif not _is_headless:
		if not _ambient_player.playing:
			_ambient_player.play()


func is_muted() -> bool:
	return _muted


func play_book_thud() -> void:
	_play_sfx(_thud_stream, SFX_VOLUME_DB)


func play_ui_click() -> void:
	_play_sfx(_click_stream, SFX_VOLUME_DB - 3.0)


func play_watcher_retreat() -> void:
	_play_sfx(_retreat_stream, SFX_VOLUME_DB - 5.0)


func _play_sfx(stream: AudioStreamWAV, volume_db: float) -> void:
	if _muted or _is_headless or _sfx_player == null or stream == null:
		return
	_sfx_player.stop()
	_sfx_player.stream = stream
	_sfx_player.volume_db = volume_db
	_sfx_player.play()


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


func _build_book_thud_wav(duration_sec: float) -> AudioStreamWAV:
	var sample_count: int = int(round(duration_sec * float(MIX_RATE)))
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4041
	var phase: float = 0.0
	var lowpass: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(duration_sec, 0.001)
		var env: float = exp(-progress * 8.5)
		var freq: float = lerpf(118.0, 42.0, clampf(progress * 2.2, 0.0, 1.0))
		phase += TAU * freq / float(MIX_RATE)

		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, 0.25)
		var burst_env: float = exp(-progress * 22.0)

		var sample: float = (sin(phase) * 0.68 * env) + (lowpass * 0.42 * burst_env)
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