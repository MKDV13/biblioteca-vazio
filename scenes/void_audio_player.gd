class_name VoidAudioPlayer
extends Node

const MIX_RATE: int = 22050
const AMBIENT_VOLUME_DB: float = -23.0
const SFX_VOLUME_DB: float = -10.0
const DISTANT_VOLUME_DB: float = -5.0
const DEFAULT_MASTER_VOLUME: float = 0.85
const MASTER_GAIN_BOOST_DB: float = 6.0
const MAX_EFFECTIVE_VOLUME_DB: float = -1.0
const SILENT_MASTER_VOLUME_DB: float = -80.0
const RUSTLE_DURATION_SEC: float = 0.82
const STEP_DURATION_SEC: float = 0.34
const STEP_INTERVAL_SEC: float = 0.52

const SFX_2D_POOL_SIZE: int = 6
const SFX_3D_POOL_SIZE: int = 4
const SFX_3D_UNIT_SIZE: float = 2.8
const SFX_3D_MAX_DISTANCE: float = 18.0
const CLOCK_TICK_UNIT_SIZE: float = 0.55
const CLOCK_TICK_MAX_DISTANCE: float = 3.2
const CLOCK_TICK_VOLUME_DB: float = AMBIENT_VOLUME_DB - 3.5
const RAIN_VOLUME_DB: float = -19.0
const RAIN_FADE_SPEED: float = 0.85
const RAIN_DURATION_SEC: float = 3.0
const AMBIENT_DURATION_SEC: float = 2.0
const LAMP_CRACKLE_DURATION_SEC: float = 0.52
const MAX_NYQUIST_RATIO: float = 0.45
const FOOTSTEP_VARIANT_COUNT: int = 4

const AMBIENT_DUCK_ATTACK_SPEED: float = 4.5
const AMBIENT_DUCK_RELEASE_SPEED: float = 1.15
const PSYCH_FALLBACK_CUE: String = "wood_creak"
const VOLUME_VARIATION_NORM_CYCLE: Array[float] = [
	0.0, -0.72, 0.64, -0.96, 0.88, -0.42, 0.50, -0.84, 1.0, -0.58, 0.34,
]

const PSYCHOLOGICAL_CUE_TYPES: Array[String] = [
	"heartbeat",
	"triple_knock",
	"whisper_paper",
	"abyss_infrasound",
	"irregular_tick",
	"wood_creak",
	"heavy_scrape",
	"water_drop",
	"eerie_exhale",
	"pendulum_toll",
]

var _muted: bool = false
var _master_volume: float = DEFAULT_MASTER_VOLUME
var _is_headless: bool = false
var _master_limiter: AudioEffectLimiter = null
var _ambient_player: AudioStreamPlayer = null
var _rain_player: AudioStreamPlayer = null
var _distant_player: AudioStreamPlayer = null
var _sfx_2d_pool: Array[AudioStreamPlayer] = []
var _sfx_2d_base_volumes: Array[float] = []
var _sfx_2d_cursor: int = 0
var _sfx_3d_pool: Array[AudioStreamPlayer3D] = []
var _sfx_3d_base_volumes: Array[float] = []
var _sfx_3d_transient: Array[bool] = []
var _sfx_3d_cursor: int = 0
var _clock_tick_host: Node = null
var _clock_tick_player_3d: AudioStreamPlayer3D = null

var _ambient_stream: AudioStreamWAV = null
var _menger_ambient_stream: AudioStreamWAV = null
var _rain_stream: AudioStreamWAV = null
var _thud_streams: Dictionary = {}
var _postit_foley_streams: Dictionary = {}
var _rumble_streams: Dictionary = {}
var _footstep_streams: Dictionary = {}
var _page_turn_streams: Dictionary = {}
var _lamp_switch_streams: Dictionary = {}
var _lamp_power_cut_streams: Dictionary = {}
var _lectern_slide_streams: Dictionary = {}
var _book_pickup_stream: AudioStreamWAV = null
var _book_cover_open_stream: AudioStreamWAV = null
var _clock_scroll_streams: Dictionary = {}
var _clock_tick_streams: Dictionary = {}
var _last_desk_tuning_fork_stream: AudioStreamWAV = null
var _psych_sfx_cache: Dictionary = {}
var _menger_sfx_cache: Dictionary = {}
var _distant_sound_cache: Dictionary = {}
var _click_stream: AudioStreamWAV = null
var _retreat_stream: AudioStreamWAV = null
var _lamp_crackle_stream: AudioStreamWAV = null
var _distant_base_volume_db: float = DISTANT_VOLUME_DB

var _mood_id: String = ProceduralAtmosphereProfile.DEFAULT_MOOD
var _target_rain_intensity: float = 0.0
var _current_rain_intensity: float = 0.0
var _ambient_duck_factor: float = 1.0
var _ambient_duck_target: float = 1.0
var _ambient_duck_hold_remaining: float = 0.0
var _menger_mode: bool = false

var _prewarm_mutex: Mutex = Mutex.new()
var _prewarm_task_id: int = -1
var _prewarm_job: Dictionary = {}
var _prewarm_ready: bool = false
var _variation_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _volume_variation_step: int = 0


static func clamp_nyquist_hz(freq_hz: float, sample_rate: int = MIX_RATE) -> float:
	var safe_rate: float = float(maxi(sample_rate, 1000))
	var max_hz: float = safe_rate * MAX_NYQUIST_RATIO
	if is_nan(freq_hz):
		return 1.0
	if is_inf(freq_hz):
		return max_hz if freq_hz > 0.0 else 1.0
	return clampf(freq_hz, 1.0, max_hz)


static func compute_one_pole_alpha(cutoff_hz: float, sample_rate: int = MIX_RATE) -> float:
	var safe_rate: float = float(maxi(sample_rate, 1000))
	var safe_hz: float = clamp_nyquist_hz(cutoff_hz, int(safe_rate))
	var alpha: float = 1.0 - exp(-TAU * safe_hz / safe_rate)
	return clampf(alpha, 0.0001, 0.9999)


static func _apply_two_pole_lowpass(
	samples: PackedFloat32Array,
	cutoff_hz: float,
	sample_rate: int = MIX_RATE
) -> void:
	var count: int = samples.size()
	if count <= 0:
		return
	var alpha: float = compute_one_pole_alpha(cutoff_hz, sample_rate)
	var lp1: float = 0.0
	var lp2: float = 0.0
	for idx: int in range(count):
		var x: float = samples[idx]
		if is_nan(x) or is_inf(x):
			x = 0.0
		lp1 = lerpf(lp1, x, alpha)
		lp2 = lerpf(lp2, lp1, alpha)
		samples[idx] = lp2


static func _encode_safe_s16(sample: float) -> int:
	if is_nan(sample) or is_inf(sample):
		return 0
	return clampi(int(round(clampf(sample, -1.0, 1.0) * 32767.0)), -32768, 32767)


func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"
	if _is_headless:
		_variation_rng.seed = 29041
	else:
		_variation_rng.randomize()
		if AudioServer.get_bus_count() > 0:
			var has_limiter: bool = false
			var effect_count: int = AudioServer.get_bus_effect_count(0)
			for eff_idx: int in range(effect_count):
				if AudioServer.get_bus_effect(0, eff_idx) is AudioEffectLimiter:
					has_limiter = true
					break
			if not has_limiter:
				var limiter: AudioEffectLimiter = AudioEffectLimiter.new()
				limiter.ceiling_db = -0.6
				limiter.threshold_db = -2.0
				limiter.soft_clip_db = 2.0
				AudioServer.add_bus_effect(0, limiter)
				_master_limiter = limiter

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientDronePlayer"
	_ambient_player.volume_db = _compute_effective_volume_db(AMBIENT_VOLUME_DB)
	add_child(_ambient_player)

	_rain_player = AudioStreamPlayer.new()
	_rain_player.name = "DistantRainPlayer"
	_rain_player.volume_db = SILENT_MASTER_VOLUME_DB
	add_child(_rain_player)

	_distant_player = AudioStreamPlayer.new()
	_distant_player.name = "DistantSoundPlayer"
	_distant_player.finished.connect(_on_distant_sound_finished)
	add_child(_distant_player)

	_sfx_2d_pool.clear()
	_sfx_2d_base_volumes.clear()
	for idx: int in range(SFX_2D_POOL_SIZE):
		var p2d: AudioStreamPlayer = AudioStreamPlayer.new()
		p2d.name = "Sfx2DPool_%d" % idx
		p2d.volume_db = _compute_effective_volume_db(SFX_VOLUME_DB)
		add_child(p2d)
		_sfx_2d_pool.append(p2d)
		_sfx_2d_base_volumes.append(SFX_VOLUME_DB)

	_sfx_3d_pool.clear()
	_sfx_3d_base_volumes.clear()
	_sfx_3d_transient.clear()
	for idx: int in range(SFX_3D_POOL_SIZE):
		var p3d: AudioStreamPlayer3D = AudioStreamPlayer3D.new()
		p3d.name = "Sfx3DPool_%d" % idx
		p3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		p3d.unit_size = SFX_3D_UNIT_SIZE
		p3d.max_distance = SFX_3D_MAX_DISTANCE
		p3d.volume_db = _compute_effective_volume_db(SFX_VOLUME_DB)
		p3d.finished.connect(_on_sfx_3d_finished.bind(idx))
		add_child(p3d)
		_sfx_3d_pool.append(p3d)
		_sfx_3d_base_volumes.append(SFX_VOLUME_DB)
		_sfx_3d_transient.append(false)

	# Contêiner intermediário preserva o contrato de filhos diretos AudioStreamPlayer3D em TestLote23.
	_clock_tick_host = Node.new()
	_clock_tick_host.name = "ClockTick3DHost"
	add_child(_clock_tick_host)

	_clock_tick_player_3d = AudioStreamPlayer3D.new()
	_clock_tick_player_3d.name = "ClockTickPlayer3D"
	_clock_tick_player_3d.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
	_clock_tick_player_3d.unit_size = CLOCK_TICK_UNIT_SIZE
	_clock_tick_player_3d.max_distance = CLOCK_TICK_MAX_DISTANCE
	_clock_tick_player_3d.volume_db = _compute_effective_volume_db(CLOCK_TICK_VOLUME_DB)
	_clock_tick_host.add_child(_clock_tick_player_3d)

	_start_prewarm_task()
	_sync_process_state()


func _process(delta: float) -> void:
	if _prewarm_task_id >= 0:
		poll_prewarm()

	var safe_delta: float = maxf(delta, 0.0)
	var duck_changed: bool = false
	if _ambient_duck_hold_remaining > 0.0:
		_ambient_duck_hold_remaining = maxf(_ambient_duck_hold_remaining - safe_delta, 0.0)
		var next_down: float = move_toward(
			_ambient_duck_factor,
			_ambient_duck_target,
			safe_delta * AMBIENT_DUCK_ATTACK_SPEED
		)
		if not is_equal_approx(next_down, _ambient_duck_factor):
			_ambient_duck_factor = next_down
			duck_changed = true
	elif not is_equal_approx(_ambient_duck_factor, 1.0):
		var next_up: float = move_toward(
			_ambient_duck_factor,
			1.0,
			safe_delta * AMBIENT_DUCK_RELEASE_SPEED
		)
		if not is_equal_approx(next_up, _ambient_duck_factor):
			_ambient_duck_factor = next_up
			duck_changed = true

	if duck_changed:
		_apply_ambient_player_state()
		_apply_rain_player_state()

	if not is_equal_approx(_current_rain_intensity, _target_rain_intensity):
		_current_rain_intensity = move_toward(
			_current_rain_intensity,
			_target_rain_intensity,
			safe_delta * RAIN_FADE_SPEED
		)
		_apply_rain_player_state()

	_sync_process_state()


func _exit_tree() -> void:
	_shutdown_prewarm()
	if _master_limiter != null and AudioServer.get_bus_count() > 0:
		var eff_idx: int = AudioServer.get_bus_effect_count(0) - 1
		while eff_idx >= 0:
			if AudioServer.get_bus_effect(0, eff_idx) == _master_limiter:
				AudioServer.remove_bus_effect(0, eff_idx)
			eff_idx -= 1
	_master_limiter = null
	if _ambient_player != null:
		_ambient_player.stop()
		_ambient_player.stream = null
	if _rain_player != null:
		_rain_player.stop()
		_rain_player.stream = null
	if _distant_player != null:
		_distant_player.stop()
		_distant_player.stream = null
	for p2d: AudioStreamPlayer in _sfx_2d_pool:
		if is_instance_valid(p2d):
			p2d.stop()
			p2d.stream = null
	for p3d: AudioStreamPlayer3D in _sfx_3d_pool:
		if is_instance_valid(p3d):
			p3d.stop()
			p3d.stream = null
	if _clock_tick_player_3d != null and is_instance_valid(_clock_tick_player_3d):
		_clock_tick_player_3d.stop()
		_clock_tick_player_3d.stream = null
	_clock_tick_player_3d = null
	_clock_tick_host = null
	_sfx_2d_pool.clear()
	_sfx_2d_base_volumes.clear()
	_sfx_3d_pool.clear()
	_sfx_3d_base_volumes.clear()
	_sfx_3d_transient.clear()
	_ambient_stream = null
	_menger_ambient_stream = null
	_rain_stream = null
	_thud_streams.clear()
	_postit_foley_streams.clear()
	_rumble_streams.clear()
	_footstep_streams.clear()
	_page_turn_streams.clear()
	_lamp_switch_streams.clear()
	_lamp_power_cut_streams.clear()
	_lectern_slide_streams.clear()
	_book_pickup_stream = null
	_book_cover_open_stream = null
	_clock_scroll_streams.clear()
	_clock_tick_streams.clear()
	_last_desk_tuning_fork_stream = null
	_psych_sfx_cache.clear()
	_menger_sfx_cache.clear()
	_distant_sound_cache.clear()
	_click_stream = null
	_retreat_stream = null
	_lamp_crackle_stream = null


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_shutdown_prewarm()


func get_2d_pool_size() -> int:
	return _sfx_2d_pool.size()


func get_3d_pool_size() -> int:
	return _sfx_3d_pool.size()


func is_audio_prewarm_ready() -> bool:
	return _prewarm_ready


func set_muted(muted: bool) -> void:
	_muted = muted
	if _ambient_player == null:
		return
	if _muted:
		_ambient_player.stop()
		_apply_ambient_player_state()
		if _rain_player != null:
			_rain_player.stop()
		_apply_rain_player_state()
		if _distant_player != null:
			_distant_player.stop()
			_distant_player.stream = null
		for p2d: AudioStreamPlayer in _sfx_2d_pool:
			if is_instance_valid(p2d):
				p2d.stop()
		for idx: int in range(_sfx_3d_pool.size()):
			var p3d: AudioStreamPlayer3D = _sfx_3d_pool[idx]
			if is_instance_valid(p3d):
				p3d.stop()
				if idx < _sfx_3d_transient.size() and _sfx_3d_transient[idx]:
					p3d.stream = null
					_sfx_3d_transient[idx] = false
		if _clock_tick_player_3d != null and is_instance_valid(_clock_tick_player_3d):
			_clock_tick_player_3d.stop()
	else:
		_apply_ambient_player_state()
		if not _is_headless and _ambient_player.stream != null and not _ambient_player.playing:
			_ambient_player.play()
		_apply_rain_player_state()


func is_muted() -> bool:
	return _muted


func set_master_volume(value: float) -> void:
	if is_nan(value) or is_inf(value):
		return
	_master_volume = clampf(value, 0.0, 1.0)
	if _ambient_player != null:
		_apply_ambient_player_state()
	if _rain_player != null:
		_apply_rain_player_state()
	if _distant_player != null and _distant_player.stream != null:
		_distant_player.volume_db = _compute_effective_volume_db(_distant_base_volume_db)
	for idx: int in range(_sfx_2d_pool.size()):
		var p2d: AudioStreamPlayer = _sfx_2d_pool[idx]
		if is_instance_valid(p2d):
			var base_db: float = _sfx_2d_base_volumes[idx] if idx < _sfx_2d_base_volumes.size() else SFX_VOLUME_DB
			p2d.volume_db = _compute_effective_volume_db(base_db)
	for idx: int in range(_sfx_3d_pool.size()):
		var p3d: AudioStreamPlayer3D = _sfx_3d_pool[idx]
		if is_instance_valid(p3d):
			var base_db: float = _sfx_3d_base_volumes[idx] if idx < _sfx_3d_base_volumes.size() else SFX_VOLUME_DB
			p3d.volume_db = _compute_effective_volume_db(base_db)
	if _clock_tick_player_3d != null and is_instance_valid(_clock_tick_player_3d):
		_clock_tick_player_3d.volume_db = _compute_effective_volume_db(CLOCK_TICK_VOLUME_DB)


func get_master_volume() -> float:
	return _master_volume


func get_effective_master_gain_db() -> float:
	return _get_master_volume_db()


func get_effective_channel_volume_db(base_db: float) -> float:
	return _compute_effective_volume_db(base_db)


func set_rain_intensity(intensity: float) -> void:
	if is_nan(intensity) or is_inf(intensity):
		return
	_target_rain_intensity = clampf(intensity, 0.0, 1.0)
	if _rain_stream != null and _rain_player != null and _rain_player.stream == null:
		_rain_player.stream = _rain_stream
	_apply_rain_player_state()
	_sync_process_state()


func get_rain_intensity() -> float:
	return _target_rain_intensity


func set_mood(mood_id: String) -> void:
	var profile: Dictionary = ProceduralAtmosphereProfile.get_mood_profile(mood_id)
	_mood_id = str(profile.get("mood_id", ProceduralAtmosphereProfile.DEFAULT_MOOD))
	set_rain_intensity(float(profile.get("rain_intensity", 0.0)))


func get_mood() -> String:
	return _mood_id


func poll_prewarm() -> bool:
	if _prewarm_ready:
		return true
	if _prewarm_task_id < 0:
		return false
	if not WorkerThreadPool.is_task_completed(_prewarm_task_id):
		return false

	WorkerThreadPool.wait_for_task_completion(_prewarm_task_id)
	_prewarm_task_id = -1
	var job_done: bool = bool(_prewarm_job.get("done", false))
	var buffers_var: Variant = _prewarm_job.get("buffers", {})
	_prewarm_job = {}

	if job_done and buffers_var is Dictionary:
		_finalize_prewarm_buffers(buffers_var as Dictionary)
	_sync_process_state()
	return _prewarm_ready


func flush_prewarm_sync() -> void:
	if _prewarm_ready:
		_sync_process_state()
		return
	if _prewarm_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_prewarm_task_id)
		_prewarm_task_id = -1
		var job_done: bool = bool(_prewarm_job.get("done", false))
		var buffers_var: Variant = _prewarm_job.get("buffers", {})
		_prewarm_job = {}
		if job_done and buffers_var is Dictionary:
			_finalize_prewarm_buffers(buffers_var as Dictionary)
	if not _prewarm_ready:
		var sync_job: Dictionary = {"cancel": false, "done": false, "buffers": {}}
		_prewarm_worker_task(sync_job)
		if bool(sync_job.get("done", false)):
			var sync_buffers: Variant = sync_job.get("buffers", {})
			if sync_buffers is Dictionary:
				_finalize_prewarm_buffers(sync_buffers as Dictionary)
	_sync_process_state()


func play_book_thud(
	thickness_factor: float = 1.0,
	material_style: String = ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER
) -> void:
	_play_sfx(get_book_thud_stream(thickness_factor, material_style), SFX_VOLUME_DB)


func play_book_thud_3d(
	world_pos: Vector3,
	thickness_factor: float = 1.0,
	material_style: String = ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER
) -> void:
	_play_sfx_3d(
		get_book_thud_stream(thickness_factor, material_style),
		world_pos,
		SFX_VOLUME_DB + _next_volume_variation_db(1.2),
		false,
		_next_pitch_variation(0.95, 1.05)
	)


func play_book_cover_close_3d(
	world_pos: Vector3,
	thickness_factor: float = 1.0,
	material_style: String = ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER
) -> void:
	var muffled_factor: float = clampf(thickness_factor * 0.9, 0.5, 3.0)
	_play_sfx_3d(
		get_book_thud_stream(muffled_factor, material_style),
		world_pos,
		SFX_VOLUME_DB - 5.0 + _next_volume_variation_db(1.0),
		false,
		_next_pitch_variation(0.82, 0.90)
	)


func play_shelf_rumble_3d(world_pos: Vector3, rising: bool = true) -> void:
	_play_sfx_3d(
		get_shelf_rumble_stream(rising),
		world_pos,
		SFX_VOLUME_DB - 1.5 + _next_volume_variation_db(1.2),
		false,
		_next_pitch_variation(0.95, 1.05)
	)


func play_footstep_3d(world_pos: Vector3, step_index: int = 0) -> void:
	_play_sfx_3d(
		get_footstep_stream(step_index),
		world_pos,
		SFX_VOLUME_DB - 7.5 + _next_volume_variation_db(1.2),
		false,
		_next_pitch_variation(0.95, 1.05)
	)


func play_page_turn_foley(direction: int = 1) -> void:
	_play_sfx(
		get_page_turn_stream(direction),
		SFX_VOLUME_DB - 5.5 + _next_volume_variation_db(1.2),
		_next_pitch_variation(0.95, 1.05)
	)


func play_lamp_switch_3d(world_pos: Vector3, turning_on: bool = true) -> void:
	_play_sfx_3d(
		get_lamp_switch_stream(turning_on),
		world_pos,
		SFX_VOLUME_DB - 2.5,
		false,
		_next_pitch_variation(0.97, 1.03)
	)


func play_lectern_slide_3d(world_pos: Vector3, pulling_forward: bool = true) -> void:
	_play_sfx_3d(
		get_lectern_slide_stream(pulling_forward),
		world_pos,
		SFX_VOLUME_DB - 3.0 + _next_volume_variation_db(1.2),
		false,
		_next_pitch_variation(0.95, 1.05)
	)


func play_book_pickup_3d(world_pos: Vector3) -> void:
	_play_sfx_3d(
		get_book_pickup_stream(),
		world_pos,
		SFX_VOLUME_DB - 3.5,
		false,
		_next_pitch_variation(0.95, 1.05)
	)


func play_book_cover_open_3d(world_pos: Vector3) -> void:
	_play_sfx_3d(
		get_book_cover_open_stream(),
		world_pos,
		SFX_VOLUME_DB - 3.0,
		false,
		_next_pitch_variation(0.96, 1.04)
	)


static func get_psychological_cue_types() -> Array[String]:
	var result: Array[String] = []
	for cue_type: String in PSYCHOLOGICAL_CUE_TYPES:
		result.append(cue_type)
	return result


func get_psychological_cue_stream(cue_type: String) -> AudioStreamWAV:
	var clean_cue: String = cue_type.strip_edges().to_lower()
	if not PSYCHOLOGICAL_CUE_TYPES.has(clean_cue):
		clean_cue = PSYCH_FALLBACK_CUE
	if not _psych_sfx_cache.has(clean_cue):
		_psych_sfx_cache[clean_cue] = _finalize_oneshot_wav(
			_synthesize_psychological_cue_pcm(clean_cue)
		)
	return _psych_sfx_cache[clean_cue] as AudioStreamWAV


func play_psychological_sfx_3d(
	cue_type: String,
	world_pos: Vector3,
	intensity_scale: float = 1.0
) -> void:
	if _muted:
		return
	var safe_scale: float = clampf(intensity_scale if (not is_nan(intensity_scale) and not is_inf(intensity_scale)) else 1.0, 0.1, 1.5)
	var cue_db: float = SFX_VOLUME_DB - 1.5 + linear_to_db(safe_scale)
	_play_sfx_3d(
		get_psychological_cue_stream(cue_type),
		world_pos,
		cue_db,
		false,
		_next_pitch_variation(0.94, 1.06)
	)


func play_psychological_sfx_2d(
	cue_type: String,
	intensity_scale: float = 1.0
) -> void:
	if _muted:
		return
	var safe_scale: float = clampf(intensity_scale if (not is_nan(intensity_scale) and not is_inf(intensity_scale)) else 1.0, 0.1, 1.5)
	var cue_db: float = SFX_VOLUME_DB - 1.5 + linear_to_db(safe_scale)
	_play_sfx(
		get_psychological_cue_stream(cue_type),
		cue_db,
		_next_pitch_variation(0.94, 1.06)
	)


func duck_ambient(duration_sec: float = 3.0, target_linear: float = 0.0) -> void:
	var safe_dur: float = duration_sec if (not is_nan(duration_sec) and not is_inf(duration_sec)) else 0.0
	var safe_target: float = target_linear if (not is_nan(target_linear) and not is_inf(target_linear)) else 0.0
	_ambient_duck_hold_remaining = maxf(safe_dur, 0.0)
	_ambient_duck_target = clampf(safe_target, 0.0, 1.0)
	if _ambient_duck_hold_remaining <= 0.0:
		_ambient_duck_target = 1.0
	_apply_ambient_player_state()
	_apply_rain_player_state()
	_sync_process_state()


func get_ambient_duck_factor() -> float:
	return _ambient_duck_factor


func play_postit_foley(action: String) -> void:
	var clean_action: String = action.strip_edges().to_lower()
	if not _postit_foley_streams.has(clean_action):
		_postit_foley_streams[clean_action] = _finalize_oneshot_wav(
			_synthesize_postit_foley_pcm(clean_action)
		)
	var stream: AudioStreamWAV = _postit_foley_streams[clean_action] as AudioStreamWAV
	var base_db: float = (SFX_VOLUME_DB - 6.0) if clean_action == "lift" else (SFX_VOLUME_DB - 4.0)
	_play_sfx(
		stream,
		base_db + _next_volume_variation_db(1.0),
		_next_pitch_variation(0.95, 1.05)
	)


func play_ui_click() -> void:
	if _click_stream == null:
		_click_stream = _finalize_oneshot_wav(_synthesize_dry_click_pcm(0.036))
	_play_sfx(_click_stream, SFX_VOLUME_DB - 3.0)


func play_watcher_retreat() -> void:
	if _retreat_stream == null:
		_retreat_stream = _finalize_oneshot_wav(_synthesize_watcher_retreat_pcm(0.26))
	_play_sfx(_retreat_stream, SFX_VOLUME_DB - 5.0)


func play_lamp_flicker() -> void:
	_play_sfx(
		get_lamp_crackle_stream(),
		SFX_VOLUME_DB - 9.0,
		_next_pitch_variation(0.94, 1.06)
	)


func play_lamp_flicker_3d(world_pos: Vector3, intensity_scale: float = 1.0) -> void:
	if _muted:
		return
	var safe_scale: float = clampf(
		intensity_scale if (not is_nan(intensity_scale) and not is_inf(intensity_scale)) else 1.0,
		0.1,
		1.5
	)
	var cue_db: float = SFX_VOLUME_DB - 4.0 + linear_to_db(safe_scale)
	_play_sfx_3d(
		get_lamp_crackle_stream(),
		world_pos,
		cue_db,
		false,
		_next_pitch_variation(0.94, 1.06)
	)


func play_lamp_power_cut_3d(
	world_pos: Vector3,
	heavy_blackout: bool = true,
	intensity_scale: float = 1.0
) -> void:
	if _muted:
		return
	var safe_scale: float = clampf(
		intensity_scale if (not is_nan(intensity_scale) and not is_inf(intensity_scale)) else 1.0,
		0.1,
		1.5
	)
	var base_db: float = (SFX_VOLUME_DB - 2.0) if heavy_blackout else (SFX_VOLUME_DB - 4.5)
	_play_sfx_3d(
		get_lamp_power_cut_stream(heavy_blackout),
		world_pos,
		base_db + linear_to_db(safe_scale),
		false,
		_next_pitch_variation(0.94, 1.06)
	)


func get_distant_sound_stream(
	subtype: String,
	pan: float = 0.0,
	step_count: int = 2,
	stereo: bool = true
) -> AudioStreamWAV:
	if subtype != AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE and subtype != AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS:
		return null
	var is_steps: bool = subtype == AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS
	var clamped_pan: float = clampf(pan, -0.85, 0.85) if stereo else 0.0
	var pan_bucket: int = roundi(clamped_pan * 20.0) if stereo else 0
	var safe_steps: int = clampi(step_count, 2, 5) if is_steps else 0
	var cache_key: String = "%s|%d|%d|%d" % [subtype, 1 if stereo else 0, pan_bucket, safe_steps]
	if _distant_sound_cache.has(cache_key):
		return _distant_sound_cache[cache_key] as AudioStreamWAV
	var quantized_pan: float = float(pan_bucket) * 0.05
	var pcm: PackedByteArray = _synthesize_distant_sound_pcm(
		subtype,
		quantized_pan,
		safe_steps if is_steps else 2,
		stereo
	)
	var stream: AudioStreamWAV = _finalize_stereo_oneshot_wav(pcm) if stereo else _finalize_oneshot_wav(pcm)
	if stream != null:
		_distant_sound_cache[cache_key] = stream
	return stream


func play_distant_sound_cue(cue: Dictionary) -> void:
	if _muted or _is_headless or _distant_player == null:
		return

	var subtype: String = str(cue.get("subtype", ""))
	if subtype != AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE and subtype != AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS:
		return

	var pan: float = clampf(float(cue.get("pan", 0.0)), -0.85, 0.85)
	var volume_scale: float = clampf(float(cue.get("volume_scale", 0.25)), 0.25, 0.55)
	var step_count: int = clampi(int(cue.get("step_count", 0)), 2, 5)
	var stream: AudioStreamWAV = get_distant_sound_stream(subtype, pan, step_count, true)
	if stream == null:
		return

	_distant_player.stop()
	_distant_player.stream = null
	_distant_player.stream = stream
	_distant_base_volume_db = linear_to_db(volume_scale) + DISTANT_VOLUME_DB
	_distant_player.volume_db = _compute_effective_volume_db(_distant_base_volume_db)
	_distant_player.play()


func play_distant_sound_cue_3d(cue: Dictionary, world_pos: Vector3) -> void:
	if _muted:
		return
	var subtype: String = str(cue.get("subtype", ""))
	if subtype != AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE and subtype != AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS:
		return

	var volume_scale: float = clampf(float(cue.get("volume_scale", 0.25)), 0.25, 0.55)
	var step_count: int = clampi(int(cue.get("step_count", 0)), 2, 5)
	var stream: AudioStreamWAV = get_distant_sound_stream(subtype, 0.0, step_count, false)
	if stream == null:
		return
	var cue_db: float = linear_to_db(volume_scale) + DISTANT_VOLUME_DB
	_play_sfx_3d(stream, world_pos, cue_db, true)


func get_ambient_stream() -> AudioStreamWAV:
	if _ambient_stream == null:
		_ambient_stream = _finalize_loop_wav(_synthesize_ambient_drone_pcm(AMBIENT_DURATION_SEC))
	return _ambient_stream


func set_menger_mode(active: bool) -> void:
	var was_menger: bool = _menger_mode
	_menger_mode = active
	if not active:
		_stop_active_menger_cues()
		_ambient_duck_hold_remaining = 0.0
		_ambient_duck_target = 1.0
		_ambient_duck_factor = 1.0
	if _ambient_player != null:
		var next_stream: AudioStreamWAV = _get_menger_ambient_stream() if active else get_ambient_stream()
		if _ambient_player.stream != next_stream:
			_ambient_player.stop()
			_ambient_player.stream = next_stream
		_apply_ambient_player_state()
		if not _is_headless and not _muted and next_stream != null and not _ambient_player.playing:
			_ambient_player.play()
	if was_menger and not active:
		_play_sfx(
			get_menger_cue_stream("exit_exhale"),
			SFX_VOLUME_DB - 6.0,
			_next_pitch_variation(0.96, 1.04)
		)
	_apply_rain_player_state()
	_sync_process_state()


func _stop_active_menger_cues() -> void:
	if _menger_sfx_cache.is_empty():
		return
	var menger_streams: Array = _menger_sfx_cache.values()
	for p2d: AudioStreamPlayer in _sfx_2d_pool:
		if is_instance_valid(p2d) and p2d.stream != null and menger_streams.has(p2d.stream):
			p2d.stop()
			p2d.stream = null
	for idx: int in range(_sfx_3d_pool.size()):
		var p3d: AudioStreamPlayer3D = _sfx_3d_pool[idx]
		if is_instance_valid(p3d) and p3d.stream != null and menger_streams.has(p3d.stream):
			p3d.stop()
			p3d.stream = null
			if idx < _sfx_3d_transient.size():
				_sfx_3d_transient[idx] = false


func is_menger_mode() -> bool:
	return _menger_mode


func get_menger_cue_stream(cue_id: String) -> AudioStreamWAV:
	var clean_id: String = cue_id.strip_edges().to_lower()
	if not [
		"pulse_clean",
		"pulse_tuning_fork",
		"pulse_anomalous",
		"relic_pickup",
		"relic_extract",
		"exit_exhale",
	].has(clean_id):
		return null
	if not _menger_sfx_cache.has(clean_id):
		_menger_sfx_cache[clean_id] = _finalize_oneshot_wav(
			_synthesize_menger_cue_pcm(clean_id)
		)
	return _menger_sfx_cache[clean_id] as AudioStreamWAV


func play_menger_acoustic_pulse(
	is_anomalous: bool,
	has_tuning_fork: bool,
	world_pos: Vector3
) -> void:
	var cue_id: String = "pulse_anomalous" if is_anomalous else (
		"pulse_tuning_fork" if has_tuning_fork else "pulse_clean"
	)
	_play_sfx_3d(
		get_menger_cue_stream(cue_id),
		world_pos,
		SFX_VOLUME_DB - 4.0,
		false,
		_next_pitch_variation(0.98, 1.02)
	)


func play_menger_relic_chime(is_extraction: bool = false) -> void:
	var cue_id: String = "relic_extract" if is_extraction else "relic_pickup"
	_play_sfx(get_menger_cue_stream(cue_id), SFX_VOLUME_DB - 5.0)


func get_desk_tuning_fork_stream() -> AudioStreamWAV:
	return get_menger_cue_stream("pulse_tuning_fork")


func get_last_desk_tuning_fork_stream() -> AudioStreamWAV:
	return _last_desk_tuning_fork_stream


func play_desk_tuning_fork(world_pos: Vector3 = Vector3.ZERO) -> AudioStreamWAV:
	var stream: AudioStreamWAV = get_desk_tuning_fork_stream()
	_last_desk_tuning_fork_stream = stream
	if stream == null:
		return null
	if world_pos != Vector3.ZERO:
		_play_sfx_3d(
			stream,
			world_pos,
			SFX_VOLUME_DB - 5.0,
			false,
			_next_pitch_variation(0.99, 1.01)
		)
	else:
		_play_sfx(stream, SFX_VOLUME_DB - 5.0, _next_pitch_variation(0.99, 1.01))
	return stream


func get_clock_scroll_stream(opening: bool = true) -> AudioStreamWAV:
	var key: String = "open" if opening else "close"
	if not _clock_scroll_streams.has(key):
		_clock_scroll_streams[key] = _finalize_oneshot_wav(_synthesize_clock_scroll_pcm(opening))
	return _clock_scroll_streams[key] as AudioStreamWAV


func play_clock_scroll_foley(opening: bool = true, world_pos: Vector3 = Vector3.ZERO) -> void:
	var stream: AudioStreamWAV = get_clock_scroll_stream(opening)
	if stream == null:
		return
	var pitch: float = _next_pitch_variation(0.97, 1.03)
	if world_pos != Vector3.ZERO:
		_play_sfx_3d(stream, world_pos, SFX_VOLUME_DB - 5.5, false, pitch)
	else:
		_play_sfx(stream, SFX_VOLUME_DB - 5.5, pitch)


func get_clock_tick_stream(is_tic: bool = true) -> AudioStreamWAV:
	var key: String = "tic" if is_tic else "tac"
	if not _clock_tick_streams.has(key):
		_clock_tick_streams[key] = _finalize_oneshot_wav(_synthesize_clock_tick_pcm(is_tic))
	return _clock_tick_streams[key] as AudioStreamWAV


func play_clock_tick_3d(world_pos: Vector3, is_tic: bool = true) -> void:
	if _muted or _master_volume <= 0.001:
		return
	if _clock_tick_player_3d == null or not is_instance_valid(_clock_tick_player_3d):
		return
	var stream: AudioStreamWAV = get_clock_tick_stream(is_tic)
	if stream == null:
		return
	_clock_tick_player_3d.stop()
	if _clock_tick_player_3d.is_inside_tree():
		_clock_tick_player_3d.global_position = world_pos
	else:
		_clock_tick_player_3d.position = world_pos
	_clock_tick_player_3d.stream = stream
	_clock_tick_player_3d.pitch_scale = _next_pitch_variation(0.985, 1.015)
	_clock_tick_player_3d.volume_db = _compute_effective_volume_db(CLOCK_TICK_VOLUME_DB)
	if not _is_headless:
		_clock_tick_player_3d.play()


func _get_menger_ambient_stream() -> AudioStreamWAV:
	if _menger_ambient_stream == null:
		_menger_ambient_stream = _finalize_loop_wav(_synthesize_menger_ambient_pcm())
	return _menger_ambient_stream


func get_rain_stream() -> AudioStreamWAV:
	if _rain_stream == null:
		_rain_stream = _finalize_loop_wav(_synthesize_rain_loop_pcm(RAIN_DURATION_SEC))
	return _rain_stream


func get_book_thud_stream(
	thickness_factor: float = 1.0,
	material_style: String = ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER
) -> AudioStreamWAV:
	var cache_key: String = _make_thud_cache_key(thickness_factor, material_style)
	if not _thud_streams.has(cache_key):
		var bucket: float = roundf(clampf(thickness_factor, 0.5, 3.0) * 10.0) / 10.0
		var style: String = ProceduralAtmosphereProfile.normalize_thud_material_style(material_style)
		_thud_streams[cache_key] = _finalize_oneshot_wav(
			_synthesize_book_thud_pcm(bucket, style)
		)
	return _thud_streams[cache_key] as AudioStreamWAV


func get_shelf_rumble_stream(rising: bool = true) -> AudioStreamWAV:
	var key: String = "rise" if rising else "sink"
	if not _rumble_streams.has(key):
		_rumble_streams[key] = _finalize_oneshot_wav(_synthesize_shelf_rumble_pcm(rising))
	return _rumble_streams[key] as AudioStreamWAV


func get_footstep_stream(step_index: int = 0) -> AudioStreamWAV:
	var variant: int = posmod(step_index, FOOTSTEP_VARIANT_COUNT)
	if not _footstep_streams.has(variant):
		_footstep_streams[variant] = _finalize_oneshot_wav(_synthesize_footstep_pcm(variant))
	return _footstep_streams[variant] as AudioStreamWAV


func get_page_turn_stream(direction: int = 1) -> AudioStreamWAV:
	var key: String = "fwd" if direction >= 0 else "back"
	if not _page_turn_streams.has(key):
		_page_turn_streams[key] = _finalize_oneshot_wav(_synthesize_page_turn_pcm(direction))
	return _page_turn_streams[key] as AudioStreamWAV


func get_lamp_switch_stream(turning_on: bool = true) -> AudioStreamWAV:
	var key: String = "on" if turning_on else "off"
	if not _lamp_switch_streams.has(key):
		_lamp_switch_streams[key] = _finalize_oneshot_wav(_synthesize_lamp_switch_pcm(turning_on))
	return _lamp_switch_streams[key] as AudioStreamWAV


func get_lamp_crackle_stream() -> AudioStreamWAV:
	if _lamp_crackle_stream == null:
		_lamp_crackle_stream = _finalize_oneshot_wav(_synthesize_lamp_crackle_pcm(LAMP_CRACKLE_DURATION_SEC))
	return _lamp_crackle_stream


func get_lamp_power_cut_stream(heavy_blackout: bool = true) -> AudioStreamWAV:
	var key: String = "heavy" if heavy_blackout else "soft"
	if not _lamp_power_cut_streams.has(key):
		_lamp_power_cut_streams[key] = _finalize_oneshot_wav(_synthesize_lamp_power_cut_pcm(heavy_blackout))
	return _lamp_power_cut_streams[key] as AudioStreamWAV


func get_lectern_slide_stream(pulling_forward: bool = true) -> AudioStreamWAV:
	var key: String = "in" if pulling_forward else "out"
	if not _lectern_slide_streams.has(key):
		_lectern_slide_streams[key] = _finalize_oneshot_wav(_synthesize_lectern_slide_pcm(pulling_forward))
	return _lectern_slide_streams[key] as AudioStreamWAV


func get_book_pickup_stream() -> AudioStreamWAV:
	if _book_pickup_stream == null:
		_book_pickup_stream = _finalize_oneshot_wav(_synthesize_book_pickup_pcm())
	return _book_pickup_stream


func get_book_cover_open_stream() -> AudioStreamWAV:
	if _book_cover_open_stream == null:
		_book_cover_open_stream = _finalize_oneshot_wav(_synthesize_book_cover_open_pcm())
	return _book_cover_open_stream


func _start_prewarm_task() -> void:
	if _prewarm_ready or _prewarm_task_id >= 0:
		return
	_prewarm_job = {
		"cancel": false,
		"done": false,
		"buffers": {},
		"skip_menger_tuning_fork": _is_headless,
	}
	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_prewarm_worker_task").bind(_prewarm_job),
		false,
		"VoidAudioPrewarm"
	)
	if task_id >= 0:
		_prewarm_task_id = task_id
	else:
		_prewarm_worker_task(_prewarm_job)
		if bool(_prewarm_job.get("done", false)):
			var buffers_var: Variant = _prewarm_job.get("buffers", {})
			if buffers_var is Dictionary:
				_finalize_prewarm_buffers(buffers_var as Dictionary)
		_prewarm_job = {}


func _shutdown_prewarm() -> void:
	_prewarm_mutex.lock()
	if not _prewarm_job.is_empty():
		_prewarm_job["cancel"] = true
	_prewarm_mutex.unlock()
	if _prewarm_task_id >= 0:
		WorkerThreadPool.wait_for_task_completion(_prewarm_task_id)
		_prewarm_task_id = -1
	_prewarm_job = {}


func _is_prewarm_cancelled(job: Dictionary) -> bool:
	_prewarm_mutex.lock()
	var cancelled: bool = bool(job.get("cancel", false))
	_prewarm_mutex.unlock()
	return cancelled


func _prewarm_worker_task(job: Dictionary) -> void:
	# WorkerThreadPool executes PURE CPU PCM synthesis only: never touch Node/SceneTree/AudioServer.
	var buffers: Dictionary = {}
	var jobs: Array[Dictionary] = [
		{"key": "ambient", "kind": "ambient"},
		{"key": "menger_ambient", "kind": "menger_ambient"},
		{"key": "rain", "kind": "rain"},
		{"key": "click", "kind": "click"},
		{"key": "retreat", "kind": "retreat"},
		{"key": "lamp_crackle", "kind": "lamp_crackle"},
		{"key": "thud_1.0_leather", "kind": "thud", "style": ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER},
		{"key": "thud_1.0_linen", "kind": "thud", "style": ProceduralAtmosphereProfile.THUD_MATERIAL_LINEN},
		{"key": "thud_1.0_matte_board", "kind": "thud", "style": ProceduralAtmosphereProfile.THUD_MATERIAL_MATTE_BOARD},
		{"key": "rumble_rise", "kind": "rumble", "rising": true},
		{"key": "rumble_sink", "kind": "rumble", "rising": false},
		{"key": "page_turn_fwd", "kind": "page_turn", "direction": 1},
		{"key": "page_turn_back", "kind": "page_turn", "direction": -1},
		{"key": "footstep_0", "kind": "footstep", "variant": 0},
		{"key": "footstep_1", "kind": "footstep", "variant": 1},
		{"key": "footstep_2", "kind": "footstep", "variant": 2},
		{"key": "footstep_3", "kind": "footstep", "variant": 3},
		{"key": "postit_attach", "kind": "postit", "action": ProceduralAtmosphereProfile.FOLEY_ACTION_ATTACH},
		{"key": "postit_detach", "kind": "postit", "action": ProceduralAtmosphereProfile.FOLEY_ACTION_DETACH},
		{"key": "postit_lift", "kind": "postit", "action": "lift"},
		{"key": "lamp_switch_on", "kind": "lamp_switch", "turning_on": true},
		{"key": "lamp_switch_off", "kind": "lamp_switch", "turning_on": false},
		{"key": "lamp_cut_heavy", "kind": "lamp_power_cut", "heavy": true},
		{"key": "lamp_cut_soft", "kind": "lamp_power_cut", "heavy": false},
		{"key": "lectern_slide_in", "kind": "lectern_slide", "pulling_forward": true},
		{"key": "lectern_slide_out", "kind": "lectern_slide", "pulling_forward": false},
		{"key": "book_pickup", "kind": "book_pickup"},
		{"key": "book_cover_open", "kind": "book_cover_open"},
	]
	if not bool(job.get("skip_menger_tuning_fork", false)):
		jobs.append({"key": "menger_pulse_clean", "kind": "menger_cue", "cue_id": "pulse_clean"})
		jobs.append({"key": "menger_pulse_tuning_fork", "kind": "menger_cue", "cue_id": "pulse_tuning_fork"})
		jobs.append({"key": "menger_pulse_anomalous", "kind": "menger_cue", "cue_id": "pulse_anomalous"})

	for entry: Dictionary in jobs:
		if _is_prewarm_cancelled(job):
			return
		var key: String = str(entry["key"])
		var kind: String = str(entry["kind"])
		var pcm: PackedByteArray = PackedByteArray()
		if kind == "ambient":
			pcm = _synthesize_ambient_drone_pcm(AMBIENT_DURATION_SEC)
		elif kind == "menger_ambient":
			pcm = _synthesize_menger_ambient_pcm()
		elif kind == "rain":
			pcm = _synthesize_rain_loop_pcm(RAIN_DURATION_SEC)
		elif kind == "click":
			pcm = _synthesize_dry_click_pcm(0.036)
		elif kind == "retreat":
			pcm = _synthesize_watcher_retreat_pcm(0.26)
		elif kind == "lamp_crackle":
			pcm = _synthesize_lamp_crackle_pcm(LAMP_CRACKLE_DURATION_SEC)
		elif kind == "thud":
			pcm = _synthesize_book_thud_pcm(1.0, str(entry["style"]))
		elif kind == "rumble":
			pcm = _synthesize_shelf_rumble_pcm(bool(entry["rising"]))
		elif kind == "page_turn":
			pcm = _synthesize_page_turn_pcm(int(entry["direction"]))
		elif kind == "footstep":
			pcm = _synthesize_footstep_pcm(int(entry["variant"]))
		elif kind == "postit":
			pcm = _synthesize_postit_foley_pcm(str(entry["action"]))
		elif kind == "lamp_switch":
			pcm = _synthesize_lamp_switch_pcm(bool(entry["turning_on"]))
		elif kind == "lamp_power_cut":
			pcm = _synthesize_lamp_power_cut_pcm(bool(entry["heavy"]))
		elif kind == "lectern_slide":
			pcm = _synthesize_lectern_slide_pcm(bool(entry["pulling_forward"]))
		elif kind == "book_pickup":
			pcm = _synthesize_book_pickup_pcm()
		elif kind == "book_cover_open":
			pcm = _synthesize_book_cover_open_pcm()
		elif kind == "menger_cue":
			pcm = _synthesize_menger_cue_pcm(str(entry["cue_id"]))
		buffers[key] = pcm

	_prewarm_mutex.lock()
	if not bool(job.get("cancel", false)):
		job["buffers"] = buffers
		job["done"] = true
	_prewarm_mutex.unlock()


func _finalize_prewarm_buffers(buffers: Dictionary) -> void:
	if _ambient_stream == null and buffers.has("ambient"):
		_ambient_stream = _finalize_loop_wav(buffers["ambient"] as PackedByteArray)
	if _menger_ambient_stream == null and buffers.has("menger_ambient"):
		_menger_ambient_stream = _finalize_loop_wav(buffers["menger_ambient"] as PackedByteArray)
	if _rain_stream == null and buffers.has("rain"):
		_rain_stream = _finalize_loop_wav(buffers["rain"] as PackedByteArray)
	if _click_stream == null and buffers.has("click"):
		_click_stream = _finalize_oneshot_wav(buffers["click"] as PackedByteArray)
	if _retreat_stream == null and buffers.has("retreat"):
		_retreat_stream = _finalize_oneshot_wav(buffers["retreat"] as PackedByteArray)
	if _lamp_crackle_stream == null and buffers.has("lamp_crackle"):
		_lamp_crackle_stream = _finalize_oneshot_wav(buffers["lamp_crackle"] as PackedByteArray)

	for style: String in [
		ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER,
		ProceduralAtmosphereProfile.THUD_MATERIAL_LINEN,
		ProceduralAtmosphereProfile.THUD_MATERIAL_MATTE_BOARD,
	]:
		var key: String = "thud_1.0_%s" % style
		var cache_key: String = _make_thud_cache_key(1.0, style)
		if not _thud_streams.has(cache_key) and buffers.has(key):
			_thud_streams[cache_key] = _finalize_oneshot_wav(buffers[key] as PackedByteArray)

	if not _rumble_streams.has("rise") and buffers.has("rumble_rise"):
		_rumble_streams["rise"] = _finalize_oneshot_wav(buffers["rumble_rise"] as PackedByteArray)
	if not _rumble_streams.has("sink") and buffers.has("rumble_sink"):
		_rumble_streams["sink"] = _finalize_oneshot_wav(buffers["rumble_sink"] as PackedByteArray)

	if not _page_turn_streams.has("fwd") and buffers.has("page_turn_fwd"):
		_page_turn_streams["fwd"] = _finalize_oneshot_wav(buffers["page_turn_fwd"] as PackedByteArray)
	if not _page_turn_streams.has("back") and buffers.has("page_turn_back"):
		_page_turn_streams["back"] = _finalize_oneshot_wav(buffers["page_turn_back"] as PackedByteArray)

	for variant: int in range(FOOTSTEP_VARIANT_COUNT):
		var step_key: String = "footstep_%d" % variant
		if not _footstep_streams.has(variant) and buffers.has(step_key):
			_footstep_streams[variant] = _finalize_oneshot_wav(buffers[step_key] as PackedByteArray)

	for action: String in [
		ProceduralAtmosphereProfile.FOLEY_ACTION_ATTACH,
		ProceduralAtmosphereProfile.FOLEY_ACTION_DETACH,
		"lift",
	]:
		var pkey: String = "postit_%s" % action
		if not _postit_foley_streams.has(action) and buffers.has(pkey):
			_postit_foley_streams[action] = _finalize_oneshot_wav(buffers[pkey] as PackedByteArray)

	if not _lamp_switch_streams.has("on") and buffers.has("lamp_switch_on"):
		_lamp_switch_streams["on"] = _finalize_oneshot_wav(buffers["lamp_switch_on"] as PackedByteArray)
	if not _lamp_switch_streams.has("off") and buffers.has("lamp_switch_off"):
		_lamp_switch_streams["off"] = _finalize_oneshot_wav(buffers["lamp_switch_off"] as PackedByteArray)
	if not _lamp_power_cut_streams.has("heavy") and buffers.has("lamp_cut_heavy"):
		_lamp_power_cut_streams["heavy"] = _finalize_oneshot_wav(buffers["lamp_cut_heavy"] as PackedByteArray)
	if not _lamp_power_cut_streams.has("soft") and buffers.has("lamp_cut_soft"):
		_lamp_power_cut_streams["soft"] = _finalize_oneshot_wav(buffers["lamp_cut_soft"] as PackedByteArray)
	if not _lectern_slide_streams.has("in") and buffers.has("lectern_slide_in"):
		_lectern_slide_streams["in"] = _finalize_oneshot_wav(buffers["lectern_slide_in"] as PackedByteArray)
	if not _lectern_slide_streams.has("out") and buffers.has("lectern_slide_out"):
		_lectern_slide_streams["out"] = _finalize_oneshot_wav(buffers["lectern_slide_out"] as PackedByteArray)
	if _book_pickup_stream == null and buffers.has("book_pickup"):
		_book_pickup_stream = _finalize_oneshot_wav(buffers["book_pickup"] as PackedByteArray)
	if _book_cover_open_stream == null and buffers.has("book_cover_open"):
		_book_cover_open_stream = _finalize_oneshot_wav(buffers["book_cover_open"] as PackedByteArray)
	for cue_id: String in ["pulse_clean", "pulse_tuning_fork", "pulse_anomalous"]:
		var mkey: String = "menger_%s" % cue_id
		if not _menger_sfx_cache.has(cue_id) and buffers.has(mkey):
			_menger_sfx_cache[cue_id] = _finalize_oneshot_wav(buffers[mkey] as PackedByteArray)

	if _ambient_player != null and _ambient_player.stream == null and _ambient_stream != null:
		_ambient_player.stream = _get_menger_ambient_stream() if _menger_mode else _ambient_stream
		_apply_ambient_player_state()
		if not _is_headless and not _muted and not _ambient_player.playing:
			_ambient_player.play()

	if _rain_player != null and _rain_player.stream == null and _rain_stream != null:
		_rain_player.stream = _rain_stream
		_apply_rain_player_state()

	_prewarm_ready = true


func _apply_ambient_player_state() -> void:
	if _ambient_player == null:
		return
	var duck: float = clampf(_ambient_duck_factor, 0.0, 1.0)
	if _muted or duck <= 0.001 or _master_volume <= 0.001:
		_ambient_player.volume_db = SILENT_MASTER_VOLUME_DB
		return
	_ambient_player.volume_db = _compute_effective_volume_db(AMBIENT_VOLUME_DB + linear_to_db(duck))


func _apply_rain_player_state() -> void:
	if _rain_player == null:
		return
	if _menger_mode:
		_rain_player.volume_db = SILENT_MASTER_VOLUME_DB
		if _rain_player.playing:
			_rain_player.stop()
		return
	var active_intensity: float = clampf(_current_rain_intensity * _ambient_duck_factor, 0.0, 1.0)
	if _muted or active_intensity <= 0.002 or _master_volume <= 0.001:
		_rain_player.volume_db = SILENT_MASTER_VOLUME_DB
		if _rain_player.playing and (_muted or _target_rain_intensity <= 0.002):
			_rain_player.stop()
		return
	_rain_player.volume_db = _compute_effective_volume_db(RAIN_VOLUME_DB + linear_to_db(active_intensity))
	if not _is_headless and _rain_player.stream != null and not _rain_player.playing:
		_rain_player.play()


func _sync_process_state() -> void:
	var needs_process: bool = (
		_prewarm_task_id >= 0
		or not is_equal_approx(_current_rain_intensity, _target_rain_intensity)
		or _ambient_duck_hold_remaining > 0.0
		or not is_equal_approx(_ambient_duck_factor, 1.0)
	)
	set_process(needs_process)


func _on_distant_sound_finished() -> void:
	if _distant_player != null and not _distant_player.playing:
		_distant_player.stream = null


func _on_sfx_3d_finished(slot_idx: int) -> void:
	if slot_idx < 0 or slot_idx >= _sfx_3d_pool.size():
		return
	var p3d: AudioStreamPlayer3D = _sfx_3d_pool[slot_idx]
	if is_instance_valid(p3d) and not p3d.playing and slot_idx < _sfx_3d_transient.size() and _sfx_3d_transient[slot_idx]:
		p3d.stream = null
		_sfx_3d_transient[slot_idx] = false


func _get_master_volume_db() -> float:
	if _master_volume <= 0.001:
		return SILENT_MASTER_VOLUME_DB
	return linear_to_db(_master_volume) + MASTER_GAIN_BOOST_DB


func _compute_effective_volume_db(base_db: float) -> float:
	if _master_volume <= 0.001:
		return SILENT_MASTER_VOLUME_DB
	var safe_base: float = base_db if (not is_nan(base_db) and not is_inf(base_db)) else SILENT_MASTER_VOLUME_DB
	return clampf(safe_base + _get_master_volume_db(), SILENT_MASTER_VOLUME_DB, MAX_EFFECTIVE_VOLUME_DB)


func _acquire_2d_slot() -> int:
	var count: int = _sfx_2d_pool.size()
	if count <= 0:
		return -1
	var chosen: int = _sfx_2d_cursor % count
	for offset: int in range(count):
		var candidate: int = (_sfx_2d_cursor + offset) % count
		var player: AudioStreamPlayer = _sfx_2d_pool[candidate]
		if is_instance_valid(player) and not player.playing:
			chosen = candidate
			break
	_sfx_2d_cursor = (chosen + 1) % count
	return chosen


func _acquire_3d_slot() -> int:
	var count: int = _sfx_3d_pool.size()
	if count <= 0:
		return -1
	var chosen: int = _sfx_3d_cursor % count
	for offset: int in range(count):
		var candidate: int = (_sfx_3d_cursor + offset) % count
		var player: AudioStreamPlayer3D = _sfx_3d_pool[candidate]
		if is_instance_valid(player) and not player.playing:
			chosen = candidate
			break
	_sfx_3d_cursor = (chosen + 1) % count
	return chosen


func _next_pitch_variation(min_scale: float, max_scale: float) -> float:
	return _variation_rng.randf_range(min_scale, max_scale)


func _next_volume_variation_db(max_delta_db: float = 1.2) -> float:
	var norm: float = VOLUME_VARIATION_NORM_CYCLE[_volume_variation_step % VOLUME_VARIATION_NORM_CYCLE.size()]
	_volume_variation_step += 1
	return norm * max_delta_db


func _play_sfx(stream: AudioStreamWAV, volume_db: float, pitch_scale: float = 1.0) -> void:
	if _muted or stream == null or _sfx_2d_pool.is_empty():
		return
	var slot: int = _acquire_2d_slot()
	if slot < 0:
		return
	var player: AudioStreamPlayer = _sfx_2d_pool[slot]
	if not is_instance_valid(player):
		return
	var safe_pitch: float = clampf(
		pitch_scale if (not is_nan(pitch_scale) and not is_inf(pitch_scale)) else 1.0,
		0.5,
		2.0
	)
	player.stop()
	player.stream = stream
	player.pitch_scale = safe_pitch
	_sfx_2d_base_volumes[slot] = volume_db
	player.volume_db = _compute_effective_volume_db(volume_db)
	if not _is_headless:
		player.play()


func _play_sfx_3d(
	stream: AudioStreamWAV,
	world_pos: Vector3,
	volume_db: float,
	is_transient: bool = false,
	pitch_scale: float = 1.0
) -> void:
	if _muted or stream == null or _sfx_3d_pool.is_empty():
		return
	var slot: int = _acquire_3d_slot()
	if slot < 0:
		return
	var player: AudioStreamPlayer3D = _sfx_3d_pool[slot]
	if not is_instance_valid(player):
		return
	var safe_pitch: float = clampf(
		pitch_scale if (not is_nan(pitch_scale) and not is_inf(pitch_scale)) else 1.0,
		0.5,
		2.0
	)
	player.stop()
	if player.is_inside_tree():
		player.global_position = world_pos
	else:
		player.position = world_pos
	player.stream = stream
	player.pitch_scale = safe_pitch
	_sfx_3d_base_volumes[slot] = volume_db
	_sfx_3d_transient[slot] = is_transient
	player.volume_db = _compute_effective_volume_db(volume_db)
	if not _is_headless:
		player.play()


static func _make_thud_cache_key(thickness_factor: float, material_style: String) -> String:
	var bucket: float = roundf(clampf(thickness_factor, 0.5, 3.0) * 10.0) / 10.0
	var style: String = ProceduralAtmosphereProfile.normalize_thud_material_style(material_style)
	return "%.1f|%s" % [bucket, style]


static func _synthesize_psychological_cue_pcm(cue_type: String) -> PackedByteArray:
	match cue_type:
		"heartbeat":
			return _synthesize_psych_heartbeat_pcm()
		"triple_knock":
			return _synthesize_psych_triple_knock_pcm()
		"whisper_paper":
			return _synthesize_psych_whisper_paper_pcm()
		"abyss_infrasound":
			return _synthesize_psych_abyss_infrasound_pcm()
		"irregular_tick":
			return _synthesize_psych_irregular_tick_pcm()
		"wood_creak":
			return _synthesize_psych_wood_creak_pcm()
		"heavy_scrape":
			return _synthesize_psych_heavy_scrape_pcm()
		"water_drop":
			return _synthesize_psych_water_drop_pcm()
		"eerie_exhale":
			return _synthesize_psych_eerie_exhale_pcm()
		"pendulum_toll":
			return _synthesize_psych_pendulum_toll_pcm()
		_:
			return _synthesize_psych_wood_creak_pcm()


static func _finalize_safe_psych_pcm(
	samples: PackedFloat32Array,
	target_peak: float = 0.78,
	fade_sec: float = 0.008
) -> PackedByteArray:
	var sample_count: int = samples.size()
	var pcm: PackedByteArray = PackedByteArray()
	if sample_count <= 0:
		return pcm

	var sum_val: float = 0.0
	for idx: int in range(sample_count):
		var v: float = samples[idx]
		if is_nan(v) or is_inf(v):
			v = 0.0
			samples[idx] = 0.0
		sum_val += v

	var dc_offset: float = sum_val / float(sample_count)
	var max_abs: float = 0.0
	for idx: int in range(sample_count):
		var centered: float = samples[idx] - dc_offset
		samples[idx] = centered
		max_abs = maxf(max_abs, absf(centered))

	var clamped_target: float = clampf(target_peak, 0.1, 0.85)
	var gain: float = (clamped_target / max_abs) if max_abs > 0.0001 else 0.0
	var fade_samples: int = clampi(int(round(fade_sec * float(MIX_RATE))), 1, maxi(sample_count / 4, 1))

	pcm.resize(sample_count * 2)
	for idx: int in range(sample_count):
		var edge: float = 1.0
		if idx < fade_samples:
			edge = float(idx) / float(fade_samples)
		elif idx >= sample_count - fade_samples:
			edge = float(sample_count - 1 - idx) / float(fade_samples)
		var final_s: float = clampf(samples[idx] * gain * edge, -0.85, 0.85)
		pcm.encode_s16(idx * 2, _encode_safe_s16(final_s))

	return pcm


static func _synthesize_psych_heartbeat_pcm() -> PackedByteArray:
	var duration_sec: float = 0.95
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var phase_a: float = 0.0
	var phase_b: float = 0.0
	var lp: float = 0.0
	var lp_alpha: float = compute_one_pole_alpha(120.0, MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9101

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var s: float = 0.0
		lp = lerpf(lp, rng.randf_range(-1.0, 1.0), lp_alpha)

		# Lub (48-64 Hz)
		if t <= 0.24:
			var u: float = t / 0.24
			var env_a: float = smoothstep(0.0, 0.08, u) * exp(-u * 6.2)
			var f_a: float = clamp_nyquist_hz(lerpf(64.0, 48.0, u), MIX_RATE)
			phase_a += TAU * f_a * inv_rate
			s += (sin(phase_a) * 0.82 + lp * 0.22) * env_a

		# Dub (52-68 Hz, mais seco)
		if t >= 0.29 and t <= 0.54:
			var u2: float = (t - 0.29) / 0.25
			var env_b: float = smoothstep(0.0, 0.07, u2) * exp(-u2 * 7.8) * 0.72
			var f_b: float = clamp_nyquist_hz(lerpf(68.0, 50.0, u2), MIX_RATE)
			phase_b += TAU * f_b * inv_rate
			s += (sin(phase_b) * 0.80 + lp * 0.25) * env_b

		samples[idx] = s

	return _finalize_safe_psych_pcm(samples, 0.80, 0.012)


static func _synthesize_psych_triple_knock_pcm() -> PackedByteArray:
	var duration_sec: float = 1.08
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var dry: PackedFloat32Array = PackedFloat32Array()
	dry.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9203

	var hit_times: Array[float] = [0.04, 0.33, 0.71]
	var hit_gains: Array[float] = [0.92, 0.78, 1.0]
	var bp_knuckle: PackedFloat32Array = _compute_biquad_bp_coeffs(1200.0, 1.6, MIX_RATE)
	var kx1: float = 0.0
	var kx2: float = 0.0
	var ky1: float = 0.0
	var ky2: float = 0.0
	var m0_hz: float = clamp_nyquist_hz(138.0, MIX_RATE)
	var m1_hz: float = clamp_nyquist_hz(278.0, MIX_RATE)
	var m2_hz: float = clamp_nyquist_hz(495.0, MIX_RATE)

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var white: float = rng.randf_range(-1.0, 1.0)
		var knuckle_in: float = 0.0
		var modal_sum: float = 0.0
		for k: int in range(hit_times.size()):
			var dt: float = t - hit_times[k]
			if dt >= 0.0 and dt <= 0.20:
				var g: float = hit_gains[k]
				if dt <= 0.008:
					knuckle_in += white * exp(-dt / 0.0014) * g
				var atk: float = smoothstep(0.0, 0.0015, dt)
				modal_sum += (
					sin(TAU * m0_hz * dt) * exp(-dt / 0.032) * 0.56
					+ sin(TAU * m1_hz * dt) * exp(-dt / 0.018) * 0.34
					+ sin(TAU * m2_hz * dt) * exp(-dt / 0.010) * 0.20
				) * atk * g

		var ky: float = bp_knuckle[0] * knuckle_in + bp_knuckle[2] * kx2 - bp_knuckle[3] * ky1 - bp_knuckle[4] * ky2
		kx2 = kx1
		kx1 = knuckle_in
		ky2 = ky1
		ky1 = ky
		dry[idx] = modal_sum + ky * 0.72

	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var refl_delay: int = int(round(0.034 * float(MIX_RATE)))
	var refl_lp: float = 0.0
	var refl_alpha: float = compute_one_pole_alpha(1800.0, MIX_RATE)
	for idx: int in range(sample_count):
		var delayed: float = dry[idx - refl_delay] if idx >= refl_delay else 0.0
		refl_lp = lerpf(refl_lp, delayed, refl_alpha)
		samples[idx] = dry[idx] + refl_lp * 0.22

	return _finalize_safe_psych_pcm(samples, 0.78, 0.008)


static func _synthesize_psych_whisper_paper_pcm() -> PackedByteArray:
	var duration_sec: float = 0.90
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9311

	var fiber_alpha: float = compute_one_pole_alpha(18.0, MIX_RATE)
	var fiber_lp: float = 0.0

	var alpha_hp900: float = compute_one_pole_alpha(900.0, MIX_RATE)
	var alpha_lp4400: float = compute_one_pole_alpha(4400.0, MIX_RATE)
	var hp_lp_900: float = 0.0
	var lp_4400: float = 0.0

	# TPT SVF faixa larga de papel (Q = 0.78)
	var k_paper: float = 1.0 / 0.78
	var p_ic1: float = 0.0
	var p_ic2: float = 0.0

	# TPT SVF atrito abafado de papelao (450 Hz, Q = 0.85)
	var k_card: float = 1.0 / 0.85
	var fc_card: float = clamp_nyquist_hz(450.0, MIX_RATE)
	var g_c: float = tan(PI * fc_card * inv_rate)
	var a1_c: float = 1.0 / (1.0 + g_c * (g_c + k_card))
	var a2_c: float = g_c * a1_c
	var a3_c: float = g_c * a2_c
	var c_ic1: float = 0.0
	var c_ic2: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var p: float = float(idx) / float(maxi(sample_count - 1, 1))
		var white: float = rng.randf_range(-1.0, 1.0)

		var lobe1: float = 0.0
		if t >= 0.08 and t <= 0.44:
			var u1: float = (t - 0.08) / 0.36
			lobe1 = clampf(pow(u1, 0.75) * pow(maxf(1.0 - u1, 0.0), 1.55) / 0.244, 0.0, 1.0)
		var lobe2: float = 0.0
		if t >= 0.52 and t <= 0.82:
			var u2: float = (t - 0.52) / 0.30
			lobe2 = clampf(pow(u2, 0.85) * pow(maxf(1.0 - u2, 0.0), 1.45) / 0.246, 0.0, 1.0) * 0.58
		var gesture_env: float = lobe1 + lobe2

		fiber_lp = lerpf(fiber_lp, rng.randf_range(-1.0, 1.0), fiber_alpha)
		var fiber_mod: float = clampf(0.76 + fiber_lp * 10.5, 0.22, 1.38)

		var fc_paper: float = clamp_nyquist_hz(
			clampf(lerpf(2750.0, 2150.0, p) + fiber_lp * 14000.0, 1400.0, 4400.0),
			MIX_RATE
		)
		var g_p: float = tan(PI * fc_paper * inv_rate)
		var a1_p: float = 1.0 / (1.0 + g_p * (g_p + k_paper))
		var a2_p: float = g_p * a1_p
		var a3_p: float = g_p * a2_p
		var v3_p: float = white - p_ic2
		var v1_p: float = a1_p * p_ic1 + a2_p * v3_p
		var v2_p: float = p_ic2 + a2_p * p_ic1 + a3_p * v3_p
		p_ic1 = 2.0 * v1_p - p_ic1
		p_ic2 = 2.0 * v2_p - p_ic2
		var bp_paper: float = k_paper * v1_p

		lp_4400 = lerpf(lp_4400, white, alpha_lp4400)
		hp_lp_900 = lerpf(hp_lp_900, lp_4400, alpha_hp900)
		var crisp_band: float = lp_4400 - hp_lp_900

		var v3_c: float = white - c_ic2
		var v1_c: float = a1_c * c_ic1 + a2_c * v3_c
		var v2_c: float = c_ic2 + a2_c * c_ic1 + a3_c * v3_c
		c_ic1 = 2.0 * v1_c - c_ic1
		c_ic2 = 2.0 * v2_c - c_ic2
		var bp_card: float = k_card * v1_c

		samples[idx] = (bp_paper * 0.64 + crisp_band * 0.38 + bp_card * 0.18) * gesture_env * fiber_mod

	return _finalize_safe_psych_pcm(samples, 0.70, 0.015)


static func _synthesize_psych_abyss_infrasound_pcm() -> PackedByteArray:
	var duration_sec: float = 1.65
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9419

	var alpha_lp78: float = compute_one_pole_alpha(78.0, MIX_RATE)
	var alpha_hp24: float = compute_one_pole_alpha(24.0, MIX_RATE)
	var drift_alpha: float = compute_one_pole_alpha(1.2, MIX_RATE)

	var lp1: float = 0.0
	var lp2: float = 0.0
	var hp_s: float = 0.0
	var drift_lp: float = 0.0
	var phase_a: float = 0.0
	var phase_b: float = 0.0

	for idx: int in range(sample_count):
		var p: float = float(idx) / float(maxi(sample_count - 1, 1))
		var white: float = rng.randf_range(-1.0, 1.0)
		lp1 = lerpf(lp1, white, alpha_lp78)
		lp2 = lerpf(lp2, lp1, alpha_lp78)
		hp_s = lerpf(hp_s, lp2, alpha_hp24)
		var deep_noise: float = lp2 - hp_s

		var f_a: float = clamp_nyquist_hz(lerpf(38.0, 33.0, p), MIX_RATE)
		var f_b: float = clamp_nyquist_hz(lerpf(57.0, 50.0, p), MIX_RATE)
		phase_a += TAU * f_a * inv_rate
		phase_b += TAU * f_b * inv_rate
		var sub_sustain: float = sin(phase_a) * 0.14 + sin(phase_b) * 0.07

		drift_lp = lerpf(drift_lp, rng.randf_range(-1.0, 1.0), drift_alpha)
		var drift_mod: float = clampf(1.0 + drift_lp * 18.0, 0.78, 1.22)
		var env: float = smoothstep(0.0, 0.28, p) * (1.0 - smoothstep(0.68, 1.0, p))
		samples[idx] = (deep_noise * 9.0 + sub_sustain) * env * drift_mod

	return _finalize_safe_psych_pcm(samples, 0.78, 0.030)


static func _synthesize_psych_irregular_tick_pcm() -> PackedByteArray:
	var duration_sec: float = 1.12
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9521

	var ticks: Array[float] = [0.052, 0.318, 0.487, 0.858, 1.016]
	var bp_esc_tic: PackedFloat32Array = _compute_biquad_bp_coeffs(2550.0, 2.0, MIX_RATE)
	var bp_esc_tac: PackedFloat32Array = _compute_biquad_bp_coeffs(2050.0, 2.0, MIX_RATE)
	var bp_body_tic: PackedFloat32Array = _compute_biquad_bp_coeffs(600.0, 2.4, MIX_RATE)
	var bp_body_tac: PackedFloat32Array = _compute_biquad_bp_coeffs(495.0, 2.4, MIX_RATE)

	var ex1: float = 0.0
	var ex2: float = 0.0
	var ey1: float = 0.0
	var ey2: float = 0.0
	var ax1: float = 0.0
	var ax2: float = 0.0
	var ay1: float = 0.0
	var ay2: float = 0.0
	var bx1: float = 0.0
	var bx2: float = 0.0
	var by1: float = 0.0
	var by2: float = 0.0
	var cx1: float = 0.0
	var cx2: float = 0.0
	var cy1: float = 0.0
	var cy2: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var white: float = rng.randf_range(-1.0, 1.0)
		var tic_esc_in: float = 0.0
		var tac_esc_in: float = 0.0
		var tic_body_in: float = 0.0
		var tac_body_in: float = 0.0

		for k: int in range(ticks.size()):
			var dt: float = t - ticks[k]
			if dt >= 0.0 and dt <= 0.036:
				var is_tic: bool = (k % 2) == 0
				var esc_env: float = exp(-dt / 0.0011) if dt <= 0.006 else 0.0
				var body_env: float = smoothstep(0.0, 0.0008, dt) * exp(-dt / 0.007)
				if is_tic:
					tic_esc_in += white * esc_env
					tic_body_in += white * body_env
				else:
					tac_esc_in += white * esc_env
					tac_body_in += white * body_env

		var ey: float = bp_esc_tic[0] * tic_esc_in + bp_esc_tic[2] * ex2 - bp_esc_tic[3] * ey1 - bp_esc_tic[4] * ey2
		ex2 = ex1
		ex1 = tic_esc_in
		ey2 = ey1
		ey1 = ey

		var ay: float = bp_esc_tac[0] * tac_esc_in + bp_esc_tac[2] * ax2 - bp_esc_tac[3] * ay1 - bp_esc_tac[4] * ay2
		ax2 = ax1
		ax1 = tac_esc_in
		ay2 = ay1
		ay1 = ay

		var by: float = bp_body_tic[0] * tic_body_in + bp_body_tic[2] * bx2 - bp_body_tic[3] * by1 - bp_body_tic[4] * by2
		bx2 = bx1
		bx1 = tic_body_in
		by2 = by1
		by1 = by

		var cy: float = bp_body_tac[0] * tac_body_in + bp_body_tac[2] * cx2 - bp_body_tac[3] * cy1 - bp_body_tac[4] * cy2
		cx2 = cx1
		cx1 = tac_body_in
		cy2 = cy1
		cy1 = cy

		samples[idx] = (ey + ay) * 0.85 + (by + cy) * 0.62

	return _finalize_safe_psych_pcm(samples, 0.74, 0.005)


static func _synthesize_psych_wood_creak_pcm() -> PackedByteArray:
	var duration_sec: float = 0.90
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var exc_buf: PackedFloat32Array = PackedFloat32Array()
	exc_buf.resize(sample_count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9613

	# Stick-slip caótico em 2 pequenos clusters (22 micro-impulsos irregulares)
	var cursor_t: float = 0.04
	for cluster_idx: int in range(2):
		if cluster_idx == 1:
			cursor_t = maxf(cursor_t + 0.095, 0.48)
		var count_in_cluster: int = 12 if cluster_idx == 0 else 10
		for _j: int in range(count_in_cluster):
			var gap: float = rng.randf_range(0.012, 0.042)
			if _j == 4 or _j == 8:
				gap = rng.randf_range(0.045, 0.085)
			cursor_t += gap
			if cursor_t >= duration_sec - 0.06:
				break
			var start_idx: int = int(round(cursor_t * float(MIX_RATE)))
			var burst_len: int = clampi(int(round(rng.randf_range(0.0024, 0.0048) * float(MIX_RATE))), 12, 120)
			var amp: float = rng.randf_range(0.35, 1.0)
			for k: int in range(burst_len):
				var pos: int = start_idx + k
				if pos >= sample_count:
					break
				var u: float = float(k) / float(maxi(burst_len - 1, 1))
				var env: float = smoothstep(0.0, 0.25, u) * exp(-u * 3.4)
				exc_buf[pos] += rng.randf_range(-1.0, 1.0) * amp * env

	var bp_low: PackedFloat32Array = _compute_biquad_bp_coeffs(185.0, 2.2, MIX_RATE)
	var bp_mid: PackedFloat32Array = _compute_biquad_bp_coeffs(640.0, 2.6, MIX_RATE)
	var bp_high: PackedFloat32Array = _compute_biquad_bp_coeffs(1050.0, 1.6, MIX_RATE)
	var lx1: float = 0.0
	var lx2: float = 0.0
	var ly1: float = 0.0
	var ly2: float = 0.0
	var mx1: float = 0.0
	var mx2: float = 0.0
	var my1: float = 0.0
	var my2: float = 0.0
	var hx1: float = 0.0
	var hx2: float = 0.0
	var hy1: float = 0.0
	var hy2: float = 0.0

	var dry: PackedFloat32Array = PackedFloat32Array()
	dry.resize(sample_count)
	for idx: int in range(sample_count):
		var exc: float = exc_buf[idx]
		var ly: float = bp_low[0] * exc + bp_low[2] * lx2 - bp_low[3] * ly1 - bp_low[4] * ly2
		lx2 = lx1
		lx1 = exc
		ly2 = ly1
		ly1 = ly

		var my: float = bp_mid[0] * exc + bp_mid[2] * mx2 - bp_mid[3] * my1 - bp_mid[4] * my2
		mx2 = mx1
		mx1 = exc
		my2 = my1
		my1 = my

		var hy: float = bp_high[0] * exc + bp_high[2] * hx2 - bp_high[3] * hy1 - bp_high[4] * hy2
		hx2 = hx1
		hx1 = exc
		hy2 = hy1
		hy1 = hy

		dry[idx] = ly * 0.78 + my * 0.58 + hy * 0.22

	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var refl_delay: int = int(round(0.028 * float(MIX_RATE)))
	var refl_lp: float = 0.0
	var refl_alpha: float = compute_one_pole_alpha(1200.0, MIX_RATE)
	for idx: int in range(sample_count):
		var delayed: float = dry[idx - refl_delay] if idx >= refl_delay else 0.0
		refl_lp = lerpf(refl_lp, delayed, refl_alpha)
		samples[idx] = dry[idx] + refl_lp * 0.22

	_apply_two_pole_lowpass(samples, 1550.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.58, 0.012)


static func _synthesize_psych_heavy_scrape_pcm() -> PackedByteArray:
	var duration_sec: float = 1.30
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var dry: PackedFloat32Array = PackedFloat32Array()
	dry.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9719

	var brown: float = 0.0
	var rough_alpha: float = compute_one_pole_alpha(4.5, MIX_RATE)
	var rough_lp: float = 0.0

	# TPT SVF subgrave (90..190 Hz, Q = 1.2)
	var k_sub: float = 1.0 / 1.2
	var s_ic1: float = 0.0
	var s_ic2: float = 0.0

	# TPT SVF grao aspero stick-slip (320..950 Hz, Q = 1.1)
	var k_mid: float = 1.0 / 1.1
	var m_ic1: float = 0.0
	var m_ic2: float = 0.0
	var slip_countdown: float = 0.004
	var slip_env: float = 0.0
	var slip_decay: float = exp(-inv_rate / 0.0065)
	var grain_hz: float = 540.0
	var grain_target_hz: float = 540.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var p: float = float(idx) / float(maxi(sample_count - 1, 1))
		var white: float = rng.randf_range(-1.0, 1.0)

		var drag1: float = 0.0
		if t >= 0.06 and t <= 0.62:
			var u1: float = (t - 0.06) / 0.56
			drag1 = smoothstep(0.0, 0.22, u1) * (1.0 - smoothstep(0.82, 1.0, u1))
		var drag2: float = 0.0
		if t >= 0.74 and t <= 1.20:
			var u2: float = (t - 0.74) / 0.46
			drag2 = smoothstep(0.0, 0.20, u2) * (1.0 - smoothstep(0.80, 1.0, u2)) * 0.86
		var drag_env: float = drag1 + drag2

		brown = clampf(brown * 0.985 + white * 0.18, -1.5, 1.5)
		rough_lp = lerpf(rough_lp, rng.randf_range(-1.0, 1.0), rough_alpha)
		var fc_sub: float = clamp_nyquist_hz(
			clampf(lerpf(168.0, 102.0, p) + rough_lp * 180.0, 90.0, 190.0),
			MIX_RATE
		)
		var g_s: float = tan(PI * fc_sub * inv_rate)
		var a1_s: float = 1.0 / (1.0 + g_s * (g_s + k_sub))
		var a2_s: float = g_s * a1_s
		var a3_s: float = g_s * a2_s
		var sub_in: float = brown * drag_env
		var v3_s: float = sub_in - s_ic2
		var v1_s: float = a1_s * s_ic1 + a2_s * v3_s
		var v2_s: float = s_ic2 + a2_s * s_ic1 + a3_s * v3_s
		s_ic1 = 2.0 * v1_s - s_ic1
		s_ic2 = 2.0 * v2_s - s_ic2
		var bp_sub: float = k_sub * v1_s

		slip_countdown -= inv_rate
		if drag_env > 0.04 and slip_countdown <= 0.0:
			if rng.randf() < 0.20:
				slip_countdown = rng.randf_range(0.055, 0.095)
			else:
				slip_countdown = rng.randf_range(0.014, 0.058)
			slip_env = maxf(slip_env, rng.randf_range(0.45, 1.0))
			grain_target_hz = rng.randf_range(340.0, 910.0)
		slip_env *= slip_decay
		grain_hz = lerpf(grain_hz, grain_target_hz, 0.004)

		var fc_mid: float = clamp_nyquist_hz(clampf(grain_hz, 320.0, 950.0), MIX_RATE)
		var g_m: float = tan(PI * fc_mid * inv_rate)
		var a1_m: float = 1.0 / (1.0 + g_m * (g_m + k_mid))
		var a2_m: float = g_m * a1_m
		var a3_m: float = g_m * a2_m
		var mid_in: float = white * drag_env * (0.22 + 0.88 * slip_env)
		var v3_m: float = mid_in - m_ic2
		var v1_m: float = a1_m * m_ic1 + a2_m * v3_m
		var v2_m: float = m_ic2 + a2_m * m_ic1 + a3_m * v3_m
		m_ic1 = 2.0 * v1_m - m_ic1
		m_ic2 = 2.0 * v2_m - m_ic2
		var bp_mid: float = k_mid * v1_m

		dry[idx] = bp_sub * 0.85 + bp_mid * 0.62

	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var refl_delay: int = int(round(0.036 * float(MIX_RATE)))
	var refl_lp: float = 0.0
	var refl_alpha: float = compute_one_pole_alpha(1400.0, MIX_RATE)
	for idx: int in range(sample_count):
		var delayed: float = dry[idx - refl_delay] if idx >= refl_delay else 0.0
		refl_lp = lerpf(refl_lp, delayed, refl_alpha)
		samples[idx] = dry[idx] + refl_lp * 0.22

	return _finalize_safe_psych_pcm(samples, 0.78, 0.015)


static func _synthesize_psych_water_drop_pcm() -> PackedByteArray:
	var duration_sec: float = 0.42
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var dry: PackedFloat32Array = PackedFloat32Array()
	dry.resize(sample_count)
	var wet_lp_buf: PackedFloat32Array = PackedFloat32Array()
	wet_lp_buf.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9773

	var bp_impact: PackedFloat32Array = _compute_biquad_bp_coeffs(2600.0, 1.6, MIX_RATE)
	var ix1: float = 0.0
	var ix2: float = 0.0
	var iy1: float = 0.0
	var iy2: float = 0.0
	var wet_lp: float = 0.0
	var wet_alpha: float = compute_one_pole_alpha(1400.0, MIX_RATE)
	var bubble_phase: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var white: float = rng.randf_range(-1.0, 1.0)
		var impact_in: float = white * exp(-t / 0.0012) if t <= 0.005 else 0.0
		var iy: float = bp_impact[0] * impact_in + bp_impact[2] * ix2 - bp_impact[3] * iy1 - bp_impact[4] * iy2
		ix2 = ix1
		ix1 = impact_in
		iy2 = iy1
		iy1 = iy

		var bubble_s: float = 0.0
		if t >= 0.003 and t <= 0.026:
			var u: float = (t - 0.003) / 0.023
			var freq: float = clamp_nyquist_hz(lerpf(1250.0, 2650.0, pow(u, 0.65)), MIX_RATE)
			bubble_phase += TAU * freq * inv_rate
			bubble_s = sin(bubble_phase) * smoothstep(0.0, 0.08, u) * exp(-u * 5.5)

		var dry_s: float = iy * 0.65 + bubble_s * 0.92
		dry[idx] = dry_s
		wet_lp = lerpf(wet_lp, dry_s, wet_alpha)
		wet_lp_buf[idx] = wet_lp

	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var d1: int = int(round(0.042 * float(MIX_RATE)))
	var d2: int = int(round(0.088 * float(MIX_RATE)))
	var d3: int = int(round(0.145 * float(MIX_RATE)))
	for idx: int in range(sample_count):
		var s: float = dry[idx]
		if idx >= d1:
			s += wet_lp_buf[idx - d1] * 0.22
		if idx >= d2:
			s += wet_lp_buf[idx - d2] * 0.11
		if idx >= d3:
			s += wet_lp_buf[idx - d3] * 0.05
		samples[idx] = s

	return _finalize_safe_psych_pcm(samples, 0.74, 0.002)


static func _synthesize_psych_eerie_exhale_pcm() -> PackedByteArray:
	var duration_sec: float = 1.55
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9817
	var turb_rng: RandomNumberGenerator = RandomNumberGenerator.new()
	turb_rng.seed = 9829

	# Ruido rosa profundo (3 one-poles suaves, zero ruido branco cru)
	var alpha_p0: float = compute_one_pole_alpha(40.0, MIX_RATE)
	var alpha_p1: float = compute_one_pole_alpha(260.0, MIX_RATE)
	var alpha_p2: float = compute_one_pole_alpha(1150.0, MIX_RATE)
	var p0: float = 0.0
	var p1: float = 0.0
	var p2: float = 0.0

	# Deriva aperiodica lenta de folego (1.8 Hz LP)
	var drift_alpha: float = compute_one_pole_alpha(1.8, MIX_RATE)
	var drift_lp: float = 0.0

	# Formantes largos de boca/garganta relaxada (TPT SVF, Q = 0.55..0.62)
	var k_chest: float = 1.0 / 0.62
	var t_ic1: float = 0.0
	var t_ic2: float = 0.0

	var k_mouth: float = 1.0 / 0.58
	var m_ic1: float = 0.0
	var m_ic2: float = 0.0

	var k_air: float = 1.0 / 0.55
	var a_ic1: float = 0.0
	var a_ic2: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var white: float = rng.randf_range(-1.0, 1.0)
		p0 = lerpf(p0, white, alpha_p0)
		p1 = lerpf(p1, white, alpha_p1)
		p2 = lerpf(p2, white, alpha_p2)
		var pink: float = p0 * 1.45 + p1 * 0.90 + p2 * 0.55

		var inhale_env: float = 0.0
		if t >= 0.03 and t <= 0.17:
			var u_in: float = (t - 0.03) / 0.14
			inhale_env = sin(PI * u_in) * 0.055

		var exhale_env: float = 0.0
		if t >= 0.20 and t <= 1.48:
			var u_ex: float = (t - 0.20) / 1.28
			exhale_env = smoothstep(0.20, 0.52, t) * pow(maxf(1.0 - u_ex, 0.0), 1.95)

		var base_env: float = inhale_env + exhale_env
		drift_lp = lerpf(drift_lp, turb_rng.randf_range(-1.0, 1.0), drift_alpha)
		var drift_mod: float = clampf(1.0 + drift_lp * 14.0, 0.78, 1.22)
		var p_ex: float = clampf((t - 0.20) / 1.28, 0.0, 1.0)

		var fc_chest: float = clamp_nyquist_hz(lerpf(340.0, 210.0, p_ex), MIX_RATE)
		var g_t: float = tan(PI * fc_chest * inv_rate)
		var a1_t: float = 1.0 / (1.0 + g_t * (g_t + k_chest))
		var a2_t: float = g_t * a1_t
		var a3_t: float = g_t * a2_t
		var v3_t: float = pink - t_ic2
		var v1_t: float = a1_t * t_ic1 + a2_t * v3_t
		var v2_t: float = t_ic2 + a2_t * t_ic1 + a3_t * v3_t
		t_ic1 = 2.0 * v1_t - t_ic1
		t_ic2 = 2.0 * v2_t - t_ic2
		var bp_chest: float = k_chest * v1_t

		var fc_mouth: float = clamp_nyquist_hz(lerpf(920.0, 620.0, p_ex), MIX_RATE)
		var g_m: float = tan(PI * fc_mouth * inv_rate)
		var a1_m: float = 1.0 / (1.0 + g_m * (g_m + k_mouth))
		var a2_m: float = g_m * a1_m
		var a3_m: float = g_m * a2_m
		var v3_m: float = pink - m_ic2
		var v1_m: float = a1_m * m_ic1 + a2_m * v3_m
		var v2_m: float = m_ic2 + a2_m * m_ic1 + a3_m * v3_m
		m_ic1 = 2.0 * v1_m - m_ic1
		m_ic2 = 2.0 * v2_m - m_ic2
		var bp_mouth: float = k_mouth * v1_m

		var fc_air: float = clamp_nyquist_hz(lerpf(1350.0, 1050.0, p_ex), MIX_RATE)
		var g_a: float = tan(PI * fc_air * inv_rate)
		var a1_a: float = 1.0 / (1.0 + g_a * (g_a + k_air))
		var a2_a: float = g_a * a1_a
		var a3_a: float = g_a * a2_a
		var v3_a: float = pink - a_ic2
		var v1_a: float = a1_a * a_ic1 + a2_a * v3_a
		var v2_a: float = a_ic2 + a2_a * a_ic1 + a3_a * v3_a
		a_ic1 = 2.0 * v1_a - a_ic1
		a_ic2 = 2.0 * v2_a - a_ic2
		var bp_air: float = k_air * v1_a

		samples[idx] = (bp_chest * 0.58 + bp_mouth * 0.36 + bp_air * 0.14) * base_env * drift_mod

	_apply_two_pole_lowpass(samples, 1850.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.44, 0.055)


static func _synthesize_psych_pendulum_toll_pcm() -> PackedByteArray:
	var duration_sec: float = 1.65
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9851

	var hammer_lp: float = 0.0
	var hammer_alpha: float = compute_one_pole_alpha(360.0, MIX_RATE)
	var freqs: Array[float] = [98.0, 196.0, 235.0, 294.0, 412.0]
	var amps: Array[float] = [0.54, 0.26, 0.22, 0.16, 0.10]
	var decays: Array[float] = [1.65, 2.55, 3.40, 4.50, 6.20]

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var attack: float = smoothstep(0.0, 0.006, t)
		var beat: float = 0.90 + 0.10 * sin(TAU * 1.3 * t)
		var bronze: float = 0.0
		for k: int in range(freqs.size()):
			var fk: float = clamp_nyquist_hz(freqs[k], MIX_RATE)
			bronze += sin(TAU * fk * t) * amps[k] * exp(-t * decays[k])
		var hammer: float = 0.0
		if t <= 0.022:
			hammer_lp = lerpf(hammer_lp, rng.randf_range(-1.0, 1.0), hammer_alpha)
			hammer = hammer_lp * smoothstep(0.0, 0.002, t) * exp(-t / 0.0085) * 0.65
		samples[idx] = bronze * attack * beat + hammer

	return _finalize_safe_psych_pcm(samples, 0.78, 0.010)


static func _synthesize_lamp_crackle_pcm(duration_sec: float = LAMP_CRACKLE_DURATION_SEC) -> PackedByteArray:
	var safe_dur: float = maxf(duration_sec, 0.05)
	var sample_count: int = maxi(int(round(safe_dur * float(MIX_RATE))), 1)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5713

	var arc_env: PackedFloat32Array = PackedFloat32Array()
	arc_env.resize(sample_count)
	var arc_count: int = 14
	var min_t: float = minf(0.015, safe_dur * 0.08)
	var max_t: float = maxf(safe_dur - 0.025, min_t + 0.01)
	var span_t: float = max_t - min_t
	var ting_times: Array[float] = []
	var ting_freqs: Array[float] = []
	var ting_amps: Array[float] = []

	for arc_idx: int in range(arc_count):
		var base_t: float = min_t + (float(arc_idx) + rng.randf_range(0.12, 0.88)) * (span_t / float(arc_count))
		var arc_dur: float = rng.randf_range(0.0004, 0.0014)
		var arc_amp: float = rng.randf_range(0.45, 1.0)
		if arc_idx == 2 or arc_idx == 6 or arc_idx == 10:
			arc_amp = rng.randf_range(0.85, 1.0)
			ting_times.append(base_t)
			ting_freqs.append(clamp_nyquist_hz(rng.randf_range(3900.0, 5200.0), MIX_RATE))
			ting_amps.append(rng.randf_range(0.04, 0.065))
		var start_i: int = int(round(base_t * float(MIX_RATE)))
		var len_i: int = clampi(int(round(arc_dur * float(MIX_RATE))), 3, 40)
		for k: int in range(len_i):
			var pos: int = start_i + k
			if pos >= sample_count:
				break
			var u: float = float(k) / float(maxi(len_i, 1))
			arc_env[pos] = maxf(arc_env[pos], arc_amp * exp(-u * 1.9))

	# 3 quedas curtas e irregulares de tensão no hum sutil de rede (120 + 240 Hz)
	var dip_a: float = safe_dur * 0.24
	var dip_b: float = safe_dur * 0.57
	var dip_c: float = safe_dur * 0.83
	var f_hum1: float = clamp_nyquist_hz(120.0, MIX_RATE)
	var f_hum2: float = clamp_nyquist_hz(240.0, MIX_RATE)

	var hp_lp1: float = 0.0
	var hp_alpha: float = compute_one_pole_alpha(2600.0, MIX_RATE)

	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var p: float = t / safe_dur
		var white: float = rng.randf_range(-1.0, 1.0)
		hp_lp1 = lerpf(hp_lp1, white, hp_alpha)
		var hp1: float = white - hp_lp1

		var sag: float = (
			1.0
			- 0.65 * exp(-pow((t - dip_a) / 0.022, 2.0))
			- 0.52 * exp(-pow((t - dip_b) / 0.018, 2.0))
			- 0.58 * exp(-pow((t - dip_c) / 0.026, 2.0))
		)
		var hum_env: float = smoothstep(0.0, 0.08, p) * (1.0 - smoothstep(0.84, 1.0, p)) * maxf(sag, 0.15)
		var hum: float = (sin(TAU * f_hum1 * t) * 0.72 + sin(TAU * f_hum2 * t) * 0.28) * 0.042 * hum_env
		var arc: float = hp1 * arc_env[idx] * 0.95

		var glass_ting: float = 0.0
		for ti: int in range(ting_times.size()):
			var dt: float = t - ting_times[ti]
			if dt >= 0.0 and dt <= 0.055:
				glass_ting += sin(TAU * ting_freqs[ti] * dt) * ting_amps[ti] * exp(-dt / 0.012)

		samples[idx] = hum + arc + glass_ting

	return _finalize_safe_psych_pcm(samples, 0.76, 0.008)


static func _synthesize_lamp_power_cut_pcm(heavy_blackout: bool) -> PackedByteArray:
	var duration_sec: float = 0.28 if heavy_blackout else 0.24
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5801 if heavy_blackout else 5839
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	if heavy_blackout:
		var hp_lp: float = 0.0
		var hp_alpha: float = compute_one_pole_alpha(2400.0, MIX_RATE)
		var bp_relay: PackedFloat32Array = _compute_biquad_bp_coeffs(220.0, 1.8, MIX_RATE)
		var bp_glass: PackedFloat32Array = _compute_biquad_bp_coeffs(4600.0, 3.0, MIX_RATE)
		var rx1: float = 0.0
		var rx2: float = 0.0
		var ry1: float = 0.0
		var ry2: float = 0.0
		var gx1: float = 0.0
		var gx2: float = 0.0
		var gy1: float = 0.0
		var gy2: float = 0.0
		var f_hum1: float = clamp_nyquist_hz(120.0, MIX_RATE)
		var f_hum2: float = clamp_nyquist_hz(240.0, MIX_RATE)

		for idx: int in range(sample_count):
			var t: float = float(idx) * inv_rate
			var white: float = rng.randf_range(-1.0, 1.0)
			hp_lp = lerpf(hp_lp, white, hp_alpha)
			var hp_n: float = white - hp_lp

			var snap: float = hp_n * exp(-t * 1100.0) * 0.95 if t <= 0.008 else 0.0
			var relay_in: float = white * exp(-t / 0.018) if t <= 0.09 else 0.0
			var ry: float = bp_relay[0] * relay_in + bp_relay[2] * rx2 - bp_relay[3] * ry1 - bp_relay[4] * ry2
			rx2 = rx1
			rx1 = relay_in
			ry2 = ry1
			ry1 = ry

			var hum: float = 0.0
			if t <= 0.065:
				hum = (sin(TAU * f_hum1 * t) * 0.72 + sin(TAU * f_hum2 * t) * 0.28) * exp(-t / 0.020) * 0.22

			var glass_in: float = 0.0
			if t >= 0.19 and t <= 0.202:
				var dt_g: float = t - 0.19
				glass_in = white * exp(-dt_g / 0.0018)
			var gy: float = bp_glass[0] * glass_in + bp_glass[2] * gx2 - bp_glass[3] * gy1 - bp_glass[4] * gy2
			gx2 = gx1
			gx1 = glass_in
			gy2 = gy1
			gy1 = gy

			samples[idx] = snap + ry * 0.85 + hum + gy * 0.24
	else:
		var bp_g1: PackedFloat32Array = _compute_biquad_bp_coeffs(3800.0, 3.0, MIX_RATE)
		var bp_g2: PackedFloat32Array = _compute_biquad_bp_coeffs(5100.0, 3.0, MIX_RATE)
		var g1x1: float = 0.0
		var g1x2: float = 0.0
		var g1y1: float = 0.0
		var g1y2: float = 0.0
		var g2x1: float = 0.0
		var g2x2: float = 0.0
		var g2y1: float = 0.0
		var g2y2: float = 0.0
		var hp_lp: float = 0.0
		var hp_alpha: float = compute_one_pole_alpha(2600.0, MIX_RATE)
		var f_hum: float = clamp_nyquist_hz(120.0, MIX_RATE)

		for idx: int in range(sample_count):
			var t: float = float(idx) * inv_rate
			var white: float = rng.randf_range(-1.0, 1.0)
			hp_lp = lerpf(hp_lp, white, hp_alpha)
			var hp_n: float = white - hp_lp

			var in1: float = 0.0
			if t >= 0.014 and t <= 0.022:
				in1 = white * exp(-(t - 0.014) / 0.0012)
			var y1: float = bp_g1[0] * in1 + bp_g1[2] * g1x2 - bp_g1[3] * g1y1 - bp_g1[4] * g1y2
			g1x2 = g1x1
			g1x1 = in1
			g1y2 = g1y1
			g1y1 = y1

			var in2: float = 0.0
			if t >= 0.098 and t <= 0.106:
				in2 = white * exp(-(t - 0.098) / 0.0010)
			var y2: float = bp_g2[0] * in2 + bp_g2[2] * g2x2 - bp_g2[3] * g2y1 - bp_g2[4] * g2y2
			g2x2 = g2x1
			g2x1 = in2
			g2y2 = g2y1
			g2y1 = y2

			var residue: float = 0.0
			if t <= 0.18:
				var p_res: float = t / 0.18
				residue = (sin(TAU * f_hum * t) * 0.06 + hp_n * 0.05) * (1.0 - smoothstep(0.35, 1.0, p_res))

			samples[idx] = y1 * 0.85 + y2 * 0.68 + residue

	return _finalize_safe_psych_pcm(samples, 0.78 if heavy_blackout else 0.70, 0.0025)


static func _synthesize_distant_sound_pcm(
	subtype: String,
	pan: float,
	step_count: int,
	stereo: bool
) -> PackedByteArray:
	var is_steps: bool = subtype == AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS
	var duration_sec: float = RUSTLE_DURATION_SEC
	if is_steps:
		duration_sec = float(step_count - 1) * STEP_INTERVAL_SEC + STEP_DURATION_SEC

	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var bytes_per_frame: int = 4 if stereo else 2
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * bytes_per_frame)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 3191 if is_steps else 3557
	var lowpass: float = 0.0
	var lp_alpha: float = compute_one_pole_alpha(460.0 if is_steps else 280.0, MIX_RATE)
	var pan_angle: float = (clampf(pan, -1.0, 1.0) + 1.0) * PI * 0.25
	var left_gain: float = cos(pan_angle)
	var right_gain: float = sin(pan_angle)
	var step_phase: float = 0.0
	var last_step_idx: int = -1

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, lp_alpha)
		var sample: float = 0.0

		if is_steps:
			var step_idx: int = int(floor(t / STEP_INTERVAL_SEC))
			var local_t: float = t - float(step_idx) * STEP_INTERVAL_SEC
			if step_idx != last_step_idx:
				last_step_idx = step_idx
				step_phase = 0.0
			if step_idx < step_count and local_t < STEP_DURATION_SEC:
				var step_progress: float = local_t / STEP_DURATION_SEC
				var envelope: float = exp(-step_progress * 7.5)
				var freq: float = clamp_nyquist_hz(76.0 - 48.0 * local_t, MIX_RATE)
				step_phase += TAU * freq / float(MIX_RATE)
				var footfall: float = sin(step_phase) * 0.30 + lowpass * 0.46
				sample = footfall * envelope * sin(PI * step_progress)
		else:
			var rustle_progress: float = t / RUSTLE_DURATION_SEC
			var envelope: float = pow(maxf(sin(PI * rustle_progress), 0.0), 0.65)
			var dry_tick: float = lowpass * 0.16 * exp(-rustle_progress * 12.0)
			sample = (lowpass * 0.62 + dry_tick) * envelope * 0.48

		sample = clampf(sample * 1.45, -0.9, 0.9)
		if stereo:
			pcm.encode_s16(idx * 4, _encode_safe_s16(sample * left_gain))
			pcm.encode_s16(idx * 4 + 2, _encode_safe_s16(sample * right_gain))
		else:
			pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


static func _synthesize_ambient_drone_pcm(duration_sec: float) -> PackedByteArray:
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	# Exact integer cycle counts over 2.0s for a seamless loop without clicks
	var f1: float = clamp_nyquist_hz(54.0, MIX_RATE)
	var f2: float = clamp_nyquist_hz(81.0, MIX_RATE)
	var f3: float = clamp_nyquist_hz(108.5, MIX_RATE)

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var lfo: float = 0.85 + 0.15 * sin(TAU * 0.5 * t)
		var sample: float = (
			sin(TAU * f1 * t) * 0.42
			+ sin(TAU * f2 * t) * 0.24
			+ sin(TAU * f3 * t) * 0.10
		) * 0.22 * lfo
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


static func _synthesize_menger_ambient_pcm() -> PackedByteArray:
	var duration_sec: float = AMBIENT_DURATION_SEC
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 35041
	var low_alpha: float = compute_one_pole_alpha(96.0, MIX_RATE)
	var mid_alpha: float = compute_one_pole_alpha(310.0, MIX_RATE)
	var low_lp: float = 0.0
	var mid_lp: float = 0.0
	var phase_a: float = 0.0
	var phase_b: float = 0.0
	var phase_c: float = 0.0
	var f_a: float = clamp_nyquist_hz(43.5, MIX_RATE)
	var f_b: float = clamp_nyquist_hz(57.0, MIX_RATE)
	var f_c: float = clamp_nyquist_hz(71.0, MIX_RATE)
	for idx: int in range(sample_count):
		var white: float = rng.randf_range(-1.0, 1.0)
		low_lp = lerpf(low_lp, white, low_alpha)
		mid_lp = lerpf(mid_lp, low_lp, mid_alpha)
		phase_a += TAU * f_a / float(MIX_RATE)
		phase_b += TAU * f_b / float(MIX_RATE)
		phase_c += TAU * f_c / float(MIX_RATE)
		var t: float = float(idx) / float(MIX_RATE)
		var slow_breath: float = 0.86 + 0.14 * sin(TAU * 0.5 * t)
		samples[idx] = (
			(low_lp * 0.32 + (mid_lp - low_lp * 0.48) * 0.22)
			+ sin(phase_a) * 0.07
			+ sin(phase_b) * 0.045
			+ sin(phase_c) * 0.025
		) * slow_breath * 0.20

	var crossfade_samples: int = mini(int(round(0.06 * float(MIX_RATE))), sample_count / 4)
	for idx: int in range(crossfade_samples):
		var weight: float = float(idx) / float(maxi(crossfade_samples, 1))
		var tail_idx: int = sample_count - crossfade_samples + idx
		samples[tail_idx] = lerpf(samples[tail_idx], samples[idx], weight)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)
	for idx: int in range(sample_count):
		pcm.encode_s16(idx * 2, _encode_safe_s16(samples[idx]))
	return pcm


static func _synthesize_tuning_fork_pcm(
	is_anomalous: bool,
	has_tuning_fork: bool = true
) -> PackedByteArray:
	var duration_sec: float = 2.80 if (is_anomalous or has_tuning_fork) else 2.45
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var dry: PackedFloat32Array = PackedFloat32Array()
	dry.resize(sample_count)

	var f0: float = clamp_nyquist_hz(416.0, MIX_RATE)
	var f_tine_b_clean: float = clamp_nyquist_hz(f0 + 0.72, MIX_RATE)
	var f_clang2: float = clamp_nyquist_hz(6.27 * f0, MIX_RATE)
	var f_clang1: float = clamp_nyquist_hz(2.76 * f0, MIX_RATE)
	var f_octave: float = clamp_nyquist_hz(2.0 * f0, MIX_RATE)
	var f_ghost_tritone: float = clamp_nyquist_hz(1.41421356 * f0, MIX_RATE)
	var f_ghost_m2: float = clamp_nyquist_hz(1.05946309 * f0, MIX_RATE)

	var phase_a: float = 0.0
	var phase_b: float = 0.0
	var phase_clang2: float = 0.0
	var phase_clang1: float = 0.0
	var phase_oct: float = 0.0
	var phase_tritone: float = 0.0
	var phase_m2: float = 0.0
	var inv_rate: float = 1.0 / float(MIX_RATE)

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var sample: float = 0.0

		if not is_anomalous:
			phase_a += TAU * f0 * inv_rate
			phase_b += TAU * f_tine_b_clean * inv_rate
			phase_clang2 += TAU * f_clang2 * inv_rate
			phase_clang1 += TAU * f_clang1 * inv_rate
			phase_oct += TAU * f_octave * inv_rate

			var body_env_a: float = exp(-t / 1.15)
			var body_env_b: float = exp(-t / 1.18)
			var tine_a: float = sin(phase_a) * body_env_a
			var tine_b: float = sin(phase_b) * 0.35 * body_env_b
			var clang_2: float = sin(phase_clang2) * 0.19 * exp(-t / 0.021)
			var clang_1: float = sin(phase_clang1) * 0.05 * exp(-t / 0.038)
			var stem_oct: float = sin(phase_oct) * 0.028 * exp(-t / 0.20)
			sample = tine_a + tine_b + clang_2 + clang_1 + stem_oct
		else:
			var freq_a: float = clamp_nyquist_hz(f0 - 17.5 * (1.0 - exp(-t / 0.95)), MIX_RATE)
			var freq_b: float = clamp_nyquist_hz(f0 + 6.4 - 4.0 * (1.0 - exp(-t / 1.10)), MIX_RATE)
			phase_a += TAU * freq_a * inv_rate
			phase_b += TAU * freq_b * inv_rate
			phase_clang2 += TAU * f_clang2 * inv_rate
			phase_clang1 += TAU * f_clang1 * inv_rate
			phase_tritone += TAU * f_ghost_tritone * inv_rate
			phase_m2 += TAU * f_ghost_m2 * inv_rate

			var tine_a_anom: float = sin(phase_a) * 0.95 * exp(-t / 1.10)
			var tine_b_anom: float = sin(phase_b) * 0.42 * exp(-t / 1.05)
			var clang_2_anom: float = sin(phase_clang2) * 0.18 * exp(-t / 0.020)
			var clang_1_anom: float = sin(phase_clang1) * 0.045 * exp(-t / 0.036)
			var ghost_tri_env: float = smoothstep(0.0, 0.045, t) * exp(-t / 0.92) * (0.84 + 0.16 * sin(TAU * 1.9 * t))
			var ghost_m2_env: float = smoothstep(0.02, 0.12, t) * exp(-t / 0.78)
			var ghost_tritone: float = sin(phase_tritone) * 0.26 * ghost_tri_env
			var ghost_m2: float = sin(phase_m2) * 0.13 * ghost_m2_env
			sample = tine_a_anom + tine_b_anom + clang_2_anom + clang_1_anom + ghost_tritone + ghost_m2

		dry[idx] = sample

	# Subtle stone-chamber early reflections (pure delayed, lowpassed signal; zero added noise)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var tap1_delay: int = int(round((0.096 if is_anomalous else 0.078) * float(MIX_RATE)))
	var tap2_delay: int = int(round((0.210 if is_anomalous else 0.162) * float(MIX_RATE)))
	var tap3_delay: int = int(round((0.355 if is_anomalous else 0.274) * float(MIX_RATE)))
	var tap1_gain: float = 0.15 if is_anomalous else 0.14
	var tap2_gain: float = 0.10 if is_anomalous else 0.09
	var tap3_gain: float = 0.06 if is_anomalous else 0.05
	var room_alpha: float = compute_one_pole_alpha(1350.0 if is_anomalous else 1800.0, MIX_RATE)
	var room_lp: float = 0.0

	var sum_val: float = 0.0
	for idx: int in range(sample_count):
		var wet_in: float = 0.0
		if idx >= tap1_delay:
			wet_in += dry[idx - tap1_delay] * tap1_gain
		if idx >= tap2_delay:
			wet_in += dry[idx - tap2_delay] * tap2_gain
		if idx >= tap3_delay:
			wet_in += dry[idx - tap3_delay] * tap3_gain
		room_lp = lerpf(room_lp, wet_in, room_alpha)
		var mixed: float = dry[idx] + room_lp
		if is_nan(mixed) or is_inf(mixed):
			mixed = 0.0
		samples[idx] = mixed
		sum_val += mixed

	var dc_offset: float = sum_val / float(sample_count)
	var max_abs: float = 0.0
	for idx: int in range(sample_count):
		var centered: float = samples[idx] - dc_offset
		samples[idx] = centered
		max_abs = maxf(max_abs, absf(centered))

	var target_peak: float = 0.62
	var gain: float = (target_peak / max_abs) if max_abs > 0.0001 else 0.0
	var fade_in_samples: int = maxi(int(round(0.0025 * float(MIX_RATE))), 1)
	var fade_out_samples: int = clampi(int(round(0.140 * float(MIX_RATE))), 1, maxi(sample_count / 3, 1))

	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)
	for idx: int in range(sample_count):
		var edge: float = 1.0
		if idx < fade_in_samples:
			var u_in: float = float(idx) / float(fade_in_samples)
			edge = 0.5 - 0.5 * cos(PI * u_in)
		elif idx >= sample_count - fade_out_samples:
			var u_out: float = float(sample_count - 1 - idx) / float(fade_out_samples)
			edge = 0.5 - 0.5 * cos(PI * u_out)
		var out_sample: float = clampf(samples[idx] * gain * edge, -0.92, 0.92)
		pcm.encode_s16(idx * 2, _encode_safe_s16(out_sample))
	return pcm


static func _synthesize_menger_cue_pcm(cue_id: String) -> PackedByteArray:
	if cue_id == "exit_exhale":
		return _synthesize_menger_exit_exhale_pcm()
	if cue_id == "pulse_tuning_fork":
		return _synthesize_tuning_fork_pcm(false, true)
	if cue_id == "pulse_clean":
		return _synthesize_tuning_fork_pcm(false, false)
	if cue_id == "pulse_anomalous":
		return _synthesize_tuning_fork_pcm(true, true)
	var duration_sec: float = 0.46
	var center_hz: float = 460.0
	var tone_a_hz: float = 74.0
	var tone_b_hz: float = 111.0
	var target_peak: float = 0.58
	match cue_id:
		"relic_pickup":
			duration_sec = 0.34
			center_hz = 1040.0
			tone_a_hz = 392.0
			tone_b_hz = 587.0
			target_peak = 0.48
		"relic_extract":
			duration_sec = 0.72
			center_hz = 680.0
			tone_a_hz = 440.0
			tone_b_hz = 660.0
			target_peak = 0.52

	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 35053 + absi(cue_id.hash() % 10000)
	var lp_a: float = 0.0
	var lp_b: float = 0.0
	var lp_alpha_a: float = compute_one_pole_alpha(520.0, MIX_RATE)
	var lp_alpha_b: float = compute_one_pole_alpha(2450.0, MIX_RATE)
	var bp: PackedFloat32Array = _compute_biquad_bp_coeffs(center_hz, 1.35, MIX_RATE)
	var x1: float = 0.0
	var x2: float = 0.0
	var y1: float = 0.0
	var y2: float = 0.0
	var phase_a: float = 0.0
	var phase_b: float = 0.0
	var safe_tone_a: float = clamp_nyquist_hz(tone_a_hz, MIX_RATE)
	var safe_tone_b: float = clamp_nyquist_hz(tone_b_hz, MIX_RATE)

	for idx: int in range(sample_count):
		var progress: float = float(idx) / float(maxi(sample_count - 1, 1))
		var t: float = float(idx) / float(MIX_RATE)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp_a = lerpf(lp_a, white, lp_alpha_a)
		lp_b = lerpf(lp_b, lp_a, lp_alpha_b)
		var shaped_noise: float = (lp_a - lp_b) * 1.25 + lp_b * 0.42
		var resonator: float = bp[0] * shaped_noise + bp[2] * x2 - bp[3] * y1 - bp[4] * y2
		x2 = x1
		x1 = shaped_noise
		y2 = y1
		y1 = resonator
		phase_a += TAU * safe_tone_a / float(MIX_RATE)
		phase_b += TAU * safe_tone_b / float(MIX_RATE)

		var attack: float = smoothstep(0.0, 0.018, t)
		var release: float = 1.0 - smoothstep(0.58, 1.0, progress)
		var envelope: float = attack * release
		var tones: float = sin(phase_a) * 0.14 + sin(phase_b) * 0.08
		if cue_id == "pulse_anomalous":
			tones = sin(phase_a) * 0.09 + sin(phase_b * 1.013) * 0.08
		elif cue_id == "relic_pickup" or cue_id == "relic_extract":
			var chime_env: float = exp(-t * 3.8) * smoothstep(0.0, 0.012, t)
			tones *= chime_env
		samples[idx] = (resonator * 1.8 + shaped_noise * 0.28 + tones) * envelope

	_apply_two_pole_lowpass(samples, 2400.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, target_peak, 0.008)


static func _synthesize_rain_loop_pcm(duration_sec: float) -> PackedByteArray:
	var safe_dur: float = maxf(duration_sec, 0.5)
	var sample_count: int = maxi(int(round(safe_dur * float(MIX_RATE))), 1)
	var crossfade_samples: int = mini(int(round(0.04 * float(MIX_RATE))), sample_count / 4)
	var raw_samples: PackedFloat32Array = PackedFloat32Array()
	raw_samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6421
	var lp_a: float = 0.0
	var lp_b: float = 0.0
	var hp_prev: float = 0.0
	var drop_lp: float = 0.0
	var drop_env: float = 0.0

	var alpha_lp_a: float = compute_one_pole_alpha(920.0, MIX_RATE)
	var alpha_lp_b: float = compute_one_pole_alpha(640.0, MIX_RATE)
	var alpha_hp: float = compute_one_pole_alpha(140.0, MIX_RATE)
	var alpha_drop: float = compute_one_pole_alpha(1150.0, MIX_RATE)

	for idx: int in range(sample_count):
		var progress: float = float(idx) / float(sample_count)
		var white: float = rng.randf_range(-1.0, 1.0)
		lp_a = lerpf(lp_a, white, alpha_lp_a)
		lp_b = lerpf(lp_b, lp_a, alpha_lp_b)
		hp_prev = lerpf(hp_prev, lp_b, alpha_hp)
		var body_rain: float = lp_b - hp_prev

		# Occasional muffled distant droplets
		if rng.randf() < 0.0018:
			drop_env = maxf(drop_env, rng.randf_range(0.18, 0.42))
		drop_env *= 0.9962
		drop_lp = lerpf(drop_lp, white * drop_env, alpha_drop)

		# Slow periodic breath (exactly 1 cycle across loop duration)
		var breath: float = 0.78 + 0.22 * sin(TAU * progress)
		var sample: float = clampf((body_rain * 0.74 + drop_lp * 0.42) * breath, -0.85, 0.85)
		raw_samples[idx] = sample

	# Crossfade tail into head for click-free forward looping
	for cf_idx: int in range(crossfade_samples):
		var weight: float = float(cf_idx) / float(maxi(crossfade_samples, 1))
		var tail_idx: int = sample_count - crossfade_samples + cf_idx
		raw_samples[tail_idx] = lerpf(raw_samples[tail_idx], raw_samples[cf_idx], weight)

	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)
	for idx: int in range(sample_count):
		pcm.encode_s16(idx * 2, _encode_safe_s16(raw_samples[idx]))
	return pcm


static func _synthesize_book_thud_pcm(
	thickness_factor: float,
	material_style: String = ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER
) -> PackedByteArray:
	var profile: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_material_profile(
		thickness_factor,
		material_style
	)
	var style: String = str(profile["material_style"])
	var decay_sec: float = maxf(float(profile["decay_sec"]), 0.02)
	var base_freq_hz: float = clamp_nyquist_hz(float(profile["base_freq_hz"]), MIX_RATE)
	var lowpass_hz: float = clamp_nyquist_hz(float(profile["lowpass_hz"]), MIX_RATE)
	var friction_hz: float = clamp_nyquist_hz(float(profile["friction_hz"]), MIX_RATE)
	var gain_scale: float = float(profile["gain_scale"])
	var body_mix: float = float(profile["body_mix"])
	var noise_mix: float = float(profile["noise_mix"])
	var friction_mix: float = float(profile["friction_mix"])
	var harmonic_ratio: float = float(profile["harmonic_ratio"])
	var harmonic_mix: float = float(profile["harmonic_mix"])

	var duration_sec: float = decay_sec * 3.2
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var style_seed: int = 11
	if style == ProceduralAtmosphereProfile.THUD_MATERIAL_LINEN:
		style_seed = 29
	elif style == ProceduralAtmosphereProfile.THUD_MATERIAL_MATTE_BOARD:
		style_seed = 47

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 4041 + int(round(thickness_factor * 100.0)) + style_seed * 17
	var phase: float = 0.0
	var harmonic_phase: float = 0.0
	var lowpass: float = 0.0
	var friction_lp: float = 0.0
	var friction_hp: float = 0.0
	var lowpass_alpha: float = compute_one_pole_alpha(lowpass_hz, MIX_RATE)
	var friction_lp_alpha: float = compute_one_pole_alpha(friction_hz, MIX_RATE)
	var friction_hp_alpha: float = compute_one_pole_alpha(friction_hz * 0.42, MIX_RATE)

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / decay_sec
		var env: float = exp(-progress)
		var freq: float = clamp_nyquist_hz(
			lerpf(base_freq_hz, base_freq_hz * 0.36, clampf(progress * 0.72, 0.0, 1.0)),
			MIX_RATE
		)
		var harmonic_freq: float = clamp_nyquist_hz(freq * harmonic_ratio, MIX_RATE)
		phase += TAU * freq / float(MIX_RATE)
		harmonic_phase += TAU * harmonic_freq / float(MIX_RATE)

		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, lowpass_alpha)
		friction_lp = lerpf(friction_lp, noise_raw, friction_lp_alpha)
		friction_hp = lerpf(friction_hp, friction_lp, friction_hp_alpha)
		var friction_band: float = friction_lp - friction_hp

		var burst_env: float = exp(-progress * 2.6)
		var friction_env: float = exp(-progress * 3.8)
		var body: float = (sin(phase) * body_mix + sin(harmonic_phase) * harmonic_mix) * env
		var impact: float = lowpass * noise_mix * burst_env + friction_band * friction_mix * friction_env
		var sample: float = clampf((body + impact) * gain_scale, -0.9, 0.9)
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


static func _synthesize_shelf_rumble_pcm(rising: bool) -> PackedByteArray:
	var duration_sec: float = 0.72
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 2311 if rising else 2377
	var low_lp: float = 0.0
	var scrape_lp: float = 0.0
	var scrape_hp: float = 0.0
	var alpha_low: float = compute_one_pole_alpha(185.0, MIX_RATE)
	var alpha_scrape_lp: float = compute_one_pole_alpha(420.0, MIX_RATE)
	var alpha_scrape_hp: float = compute_one_pole_alpha(190.0, MIX_RATE)
	var phase: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / duration_sec
		var start_hz: float = 46.0 if rising else 64.0
		var end_hz: float = 68.0 if rising else 40.0
		var freq: float = clamp_nyquist_hz(lerpf(start_hz, end_hz, progress), MIX_RATE)
		phase += TAU * freq / float(MIX_RATE)

		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		low_lp = lerpf(low_lp, noise_raw, alpha_low)
		scrape_lp = lerpf(scrape_lp, noise_raw, alpha_scrape_lp)
		scrape_hp = lerpf(scrape_hp, scrape_lp, alpha_scrape_hp)
		var scrape_band: float = scrape_lp - scrape_hp

		var attack: float = smoothstep(0.0, 0.14, progress)
		var release: float = 1.0 - smoothstep(0.68, 1.0, progress)
		var env: float = attack * release
		var rumble_lfo: float = 0.82 + 0.18 * sin(TAU * 7.5 * t)
		var sample: float = (
			sin(phase) * 0.34
			+ low_lp * 0.56
			+ scrape_band * 0.28
		) * env * rumble_lfo * 0.72
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


static func _synthesize_footstep_pcm(step_index: int) -> PackedByteArray:
	var variant: int = posmod(step_index, FOOTSTEP_VARIANT_COUNT)
	var base_freqs: Array[float] = [86.0, 96.0, 82.0, 92.0]
	var cutoff_hzs: Array[float] = [520.0, 620.0, 480.0, 580.0]
	var duration_sec: float = 0.145
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 6113 + variant * 101
	var lp: float = 0.0
	var alpha_lp: float = compute_one_pole_alpha(cutoff_hzs[variant], MIX_RATE)
	var base_hz: float = clamp_nyquist_hz(base_freqs[variant], MIX_RATE)
	var phase: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / duration_sec
		var freq: float = clamp_nyquist_hz(lerpf(base_hz, base_hz * 0.52, progress), MIX_RATE)
		phase += TAU * freq / float(MIX_RATE)

		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise_raw, alpha_lp)

		var heel_env: float = exp(-progress * 11.5)
		var toe_t: float = maxf(progress - 0.34, 0.0)
		var toe_env: float = exp(-toe_t * 14.0) * smoothstep(0.28, 0.40, progress) * 0.45
		var wood_env: float = heel_env + toe_env
		var sample: float = (sin(phase) * 0.48 + lp * 0.62) * wood_env * 0.55
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


static func _synthesize_page_turn_pcm(direction: int) -> PackedByteArray:
	var forward: bool = direction >= 0
	var duration_sec: float = 0.27
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8317 if forward else 8387

	# Ruido inclinado para rosa/marrom (zero ruido branco cru)
	var alpha_p0: float = compute_one_pole_alpha(180.0, MIX_RATE)
	var alpha_p1: float = compute_one_pole_alpha(850.0, MIX_RATE)
	var alpha_p2: float = compute_one_pole_alpha(1900.0, MIX_RATE)
	var p0: float = 0.0
	var p1: float = 0.0
	var p2: float = 0.0

	var hp_lp: float = 0.0
	var alpha_hp: float = compute_one_pole_alpha(280.0 if forward else 310.0, MIX_RATE)
	var bp_paper: PackedFloat32Array = _compute_biquad_bp_coeffs(1050.0 if forward else 920.0, 0.85, MIX_RATE)
	var px1: float = 0.0
	var px2: float = 0.0
	var py1: float = 0.0
	var py2: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / duration_sec
		var white: float = rng.randf_range(-1.0, 1.0)
		p0 = lerpf(p0, white, alpha_p0)
		p1 = lerpf(p1, white, alpha_p1)
		p2 = lerpf(p2, white, alpha_p2)
		var tilted: float = p0 * 0.55 + p1 * 0.65 + p2 * 0.45

		hp_lp = lerpf(hp_lp, tilted, alpha_hp)
		var warm_paper: float = tilted - hp_lp
		var bp_y: float = bp_paper[0] * warm_paper + bp_paper[2] * px2 - bp_paper[3] * py1 - bp_paper[4] * py2
		px2 = px1
		px1 = warm_paper
		py2 = py1
		py1 = bp_y
		var body: float = warm_paper * 0.52 + bp_y * 0.58

		# Soft two-lobe rustle: lift off + settle down
		var lobe_a: float = exp(-pow((progress - (0.31 if forward else 0.37)) / 0.22, 2.0))
		var lobe_b: float = exp(-pow((progress - (0.71 if forward else 0.65)) / 0.20, 2.0)) * 0.64
		var sweep_mod: float = 0.88 + 0.12 * sin(TAU * (2.9 if forward else 2.3) * t)
		var env: float = (lobe_a + lobe_b) * smoothstep(0.0, 0.10, progress) * (1.0 - smoothstep(0.86, 1.0, progress))
		samples[idx] = body * env * sweep_mod

	_apply_two_pole_lowpass(samples, 2100.0 if forward else 1850.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.48, 0.014)


static func _synthesize_lamp_switch_pcm(turning_on: bool) -> PackedByteArray:
	var duration_sec: float = 0.055
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7103 if turning_on else 7151
	var lp_pre: float = 0.0
	var hp_pre: float = 0.0
	var alpha_pre_lp: float = compute_one_pole_alpha(4500.0, MIX_RATE)
	var alpha_pre_hp: float = compute_one_pole_alpha(1800.0, MIX_RATE)
	var lp_main: float = 0.0
	var alpha_main_hp: float = compute_one_pole_alpha(2800.0, MIX_RATE)
	var bp_body: PackedFloat32Array = _compute_biquad_bp_coeffs(520.0 if turning_on else 410.0, 1.6, MIX_RATE)
	var bx1: float = 0.0
	var bx2: float = 0.0
	var by1: float = 0.0
	var by2: float = 0.0
	var f_ping: float = clamp_nyquist_hz(4200.0 if turning_on else 3850.0, MIX_RATE)
	var latch_time: float = 0.009

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var white: float = rng.randf_range(-1.0, 1.0)
		lp_pre = lerpf(lp_pre, white, alpha_pre_lp)
		hp_pre = lerpf(hp_pre, lp_pre, alpha_pre_hp)
		var pre_band: float = lp_pre - hp_pre

		# Tempo 1: pré-tensão seca da mola (0 ms)
		var pre_s: float = pre_band * exp(-t * 480.0) * 0.62

		# Tempo 2: trava principal de latão/baquelite (9 ms)
		var latch_s: float = 0.0
		var body_in: float = 0.0
		if t >= latch_time:
			var tb: float = t - latch_time
			lp_main = lerpf(lp_main, white, alpha_main_hp)
			var main_hp: float = white - lp_main
			var click_imp: float = main_hp * exp(-tb * 950.0) * 1.05
			body_in = white * exp(-tb * 320.0)
			var spring_ping: float = sin(TAU * f_ping * tb) * 0.055 * exp(-tb * 420.0)
			latch_s = click_imp + spring_ping

		var by: float = bp_body[0] * body_in + bp_body[2] * bx2 - bp_body[3] * by1 - bp_body[4] * by2
		bx2 = bx1
		bx1 = body_in
		by2 = by1
		by1 = by

		samples[idx] = pre_s + latch_s + by * 0.78

	return _finalize_safe_psych_pcm(samples, 0.78, 0.0012)


static func _compute_biquad_bp_coeffs(center_hz: float, q: float, sample_rate: int = MIX_RATE) -> PackedFloat32Array:
	var safe_rate: float = float(maxi(sample_rate, 1000))
	var safe_hz: float = clamp_nyquist_hz(center_hz, int(safe_rate))
	var safe_q: float = maxf(q, 0.25)
	var w0: float = TAU * safe_hz / safe_rate
	var sin_w0: float = sin(w0)
	var cos_w0: float = cos(w0)
	var alpha: float = sin_w0 / (2.0 * safe_q)
	var a0: float = 1.0 + alpha
	var coeffs: PackedFloat32Array = PackedFloat32Array()
	coeffs.resize(5)
	# Ganho de pico unitário: b0, b1(=0), b2(=-b0), a1, a2
	coeffs[0] = alpha / a0
	coeffs[1] = 0.0
	coeffs[2] = -alpha / a0
	coeffs[3] = (-2.0 * cos_w0) / a0
	coeffs[4] = (1.0 - alpha) / a0
	return coeffs


static func _synthesize_lectern_slide_pcm(pulling_forward: bool) -> PackedByteArray:
	var duration_sec: float = 0.28 if pulling_forward else 0.24
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7309 if pulling_forward else 7349

	# 1. Breakaway inicial (0..22 ms): descolamento da fricção estática
	var bp_break: PackedFloat32Array = _compute_biquad_bp_coeffs(480.0 if pulling_forward else 540.0, 2.4, MIX_RATE)
	var br_x1: float = 0.0
	var br_x2: float = 0.0
	var br_y1: float = 0.0
	var br_y2: float = 0.0

	# 2. Ressonadores paralelos para o corpo stick-slip madeira-sobre-madeira
	var bp_body: PackedFloat32Array = _compute_biquad_bp_coeffs(195.0 if pulling_forward else 220.0, 3.2, MIX_RATE)
	var bd_x1: float = 0.0
	var bd_x2: float = 0.0
	var bd_y1: float = 0.0
	var bd_y2: float = 0.0

	var bp_scrape: PackedFloat32Array = _compute_biquad_bp_coeffs(780.0 if pulling_forward else 860.0, 1.5, MIX_RATE)
	var sc_x1: float = 0.0
	var sc_x2: float = 0.0
	var sc_y1: float = 0.0
	var sc_y2: float = 0.0

	var bp_grain: PackedFloat32Array = _compute_biquad_bp_coeffs(1250.0, 1.4, MIX_RATE)
	var gr_x1: float = 0.0
	var gr_x2: float = 0.0
	var gr_y1: float = 0.0
	var gr_y2: float = 0.0

	# 3. Pulso grave filtrado para o assento final (últimos 45 ms)
	var bp_thump: PackedFloat32Array = _compute_biquad_bp_coeffs(260.0, 2.2, MIX_RATE)
	var th_x1: float = 0.0
	var th_x2: float = 0.0
	var th_y1: float = 0.0
	var th_y2: float = 0.0
	var settle_phase: float = 0.0
	var settle_f0: float = clamp_nyquist_hz(142.0 if pulling_forward else 156.0, MIX_RATE)

	var slide_start: float = 0.015
	var slide_end: float = maxf(duration_sec - 0.035, slide_start + 0.05)
	var slide_span: float = slide_end - slide_start
	var settle_start: float = maxf(duration_sec - 0.045, 0.0)

	var slip_env: float = 0.0
	var slip_smooth: float = 0.0
	var slip_smooth_alpha: float = compute_one_pole_alpha(450.0, MIX_RATE)
	var wood_noise: float = 0.0
	var wood_noise_alpha: float = compute_one_pole_alpha(1800.0, MIX_RATE)
	var slip_decay: float = exp(-inv_rate / 0.0045)
	var slip_countdown: float = 0.002

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var white: float = rng.randf_range(-1.0, 1.0)
		wood_noise = lerpf(wood_noise, white, wood_noise_alpha)
		var out_s: float = 0.0

		# Breakaway suave inicial
		if t <= 0.022:
			var br_env: float = smoothstep(0.0, 0.004, t) * exp(-t / 0.007)
			var br_in: float = wood_noise * br_env
			var br_y: float = bp_break[0] * br_in + bp_break[2] * br_x2 - bp_break[3] * br_y1 - bp_break[4] * br_y2
			br_x2 = br_x1
			br_x1 = br_in
			br_y2 = br_y1
			br_y1 = br_y
			out_s += br_y * 0.52

		# Corpo granular stick-slip
		var vel: float = 0.0
		if t >= slide_start and t <= slide_end:
			var u: float = clampf((t - slide_start) / slide_span, 0.0, 1.0)
			vel = clampf(pow(u, 0.65) * pow(1.0 - u, 1.35) / 0.284, 0.0, 1.0)

		slip_countdown -= inv_rate
		if vel > 0.02 and slip_countdown <= 0.0:
			var rate_hz: float = lerpf(35.0, 95.0, vel)
			slip_countdown = rng.randf_range(0.60, 1.45) / rate_hz
			slip_env = maxf(slip_env, rng.randf_range(0.55, 1.0))
		slip_env *= slip_decay
		slip_smooth = lerpf(slip_smooth, slip_env, slip_smooth_alpha)

		var exc: float = wood_noise * (slip_smooth * 0.86 + 0.14 * vel) * (0.25 + 0.75 * vel) if vel > 0.001 else 0.0

		var bd_y: float = bp_body[0] * exc + bp_body[2] * bd_x2 - bp_body[3] * bd_y1 - bp_body[4] * bd_y2
		bd_x2 = bd_x1
		bd_x1 = exc
		bd_y2 = bd_y1
		bd_y1 = bd_y

		var sc_y: float = bp_scrape[0] * exc + bp_scrape[2] * sc_x2 - bp_scrape[3] * sc_y1 - bp_scrape[4] * sc_y2
		sc_x2 = sc_x1
		sc_x1 = exc
		sc_y2 = sc_y1
		sc_y1 = sc_y

		var gr_y: float = bp_grain[0] * exc + bp_grain[2] * gr_x2 - bp_grain[3] * gr_y1 - bp_grain[4] * gr_y2
		gr_x2 = gr_x1
		gr_x1 = exc
		gr_y2 = gr_y1
		gr_y1 = gr_y

		out_s += bd_y * 1.18 + sc_y * 0.48 + gr_y * 0.09

		# Batidinha abafada de assento final
		if t >= settle_start:
			var ts: float = t - settle_start
			var th_env: float = smoothstep(0.0, 0.002, ts) * exp(-ts / 0.011)
			var th_in: float = white * th_env
			var th_y: float = bp_thump[0] * th_in + bp_thump[2] * th_x2 - bp_thump[3] * th_y1 - bp_thump[4] * th_y2
			th_x2 = th_x1
			th_x1 = th_in
			th_y2 = th_y1
			th_y1 = th_y
			var pitch_drop: float = lerpf(1.0, 0.78, clampf(ts / 0.045, 0.0, 1.0))
			settle_phase += TAU * clamp_nyquist_hz(settle_f0 * pitch_drop, MIX_RATE) * inv_rate
			out_s += (sin(settle_phase) * 0.36 + th_y * 0.55) * th_env

		if is_nan(out_s) or is_inf(out_s):
			out_s = 0.0
		samples[idx] = out_s

	_apply_two_pole_lowpass(samples, 1650.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.55, 0.006)


static func _synthesize_book_pickup_pcm() -> PackedByteArray:
	var duration_sec: float = 0.19
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7621

	var alpha_p0: float = compute_one_pole_alpha(160.0, MIX_RATE)
	var alpha_p1: float = compute_one_pole_alpha(720.0, MIX_RATE)
	var alpha_p2: float = compute_one_pole_alpha(1750.0, MIX_RATE)
	var p0: float = 0.0
	var p1: float = 0.0
	var p2: float = 0.0

	var bp_body: PackedFloat32Array = _compute_biquad_bp_coeffs(170.0, 2.4, MIX_RATE)
	var bd_x1: float = 0.0
	var bd_x2: float = 0.0
	var bd_y1: float = 0.0
	var bd_y2: float = 0.0

	var bp_cloth: PackedFloat32Array = _compute_biquad_bp_coeffs(340.0, 1.8, MIX_RATE)
	var cl_x1: float = 0.0
	var cl_x2: float = 0.0
	var cl_y1: float = 0.0
	var cl_y2: float = 0.0

	var bp_brush: PackedFloat32Array = _compute_biquad_bp_coeffs(820.0, 1.4, MIX_RATE)
	var br_x1: float = 0.0
	var br_x2: float = 0.0
	var br_y1: float = 0.0
	var br_y2: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var progress: float = t / duration_sec
		var white: float = rng.randf_range(-1.0, 1.0)
		p0 = lerpf(p0, white, alpha_p0)
		p1 = lerpf(p1, white, alpha_p1)
		p2 = lerpf(p2, white, alpha_p2)
		var tilted: float = p0 * 0.58 + p1 * 0.62 + p2 * 0.42

		var body_env: float = smoothstep(0.0, 0.005, t) * exp(-t / 0.022)
		var slide_env: float = exp(-pow((t - 0.075) / 0.048, 2.0)) * smoothstep(0.0, 0.14, progress) * (1.0 - smoothstep(0.84, 1.0, progress))

		var body_in: float = tilted * body_env
		var bd_y: float = bp_body[0] * body_in + bp_body[2] * bd_x2 - bp_body[3] * bd_y1 - bp_body[4] * bd_y2
		bd_x2 = bd_x1
		bd_x1 = body_in
		bd_y2 = bd_y1
		bd_y1 = bd_y

		var slide_in: float = tilted * slide_env
		var cl_y: float = bp_cloth[0] * slide_in + bp_cloth[2] * cl_x2 - bp_cloth[3] * cl_y1 - bp_cloth[4] * cl_y2
		cl_x2 = cl_x1
		cl_x1 = slide_in
		cl_y2 = cl_y1
		cl_y1 = cl_y

		var br_y: float = bp_brush[0] * slide_in + bp_brush[2] * br_x2 - bp_brush[3] * br_y1 - bp_brush[4] * br_y2
		br_x2 = br_x1
		br_x1 = slide_in
		br_y2 = br_y1
		br_y1 = br_y

		var out_s: float = bd_y * 1.15 + cl_y * 0.85 + br_y * 0.48
		if is_nan(out_s) or is_inf(out_s):
			out_s = 0.0
		samples[idx] = out_s

	_apply_two_pole_lowpass(samples, 1750.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.50, 0.008)


static func _synthesize_book_cover_open_pcm() -> PackedByteArray:
	var duration_sec: float = 0.26
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7687

	var alpha_p0: float = compute_one_pole_alpha(150.0, MIX_RATE)
	var alpha_p1: float = compute_one_pole_alpha(760.0, MIX_RATE)
	var alpha_p2: float = compute_one_pole_alpha(1850.0, MIX_RATE)
	var p0: float = 0.0
	var p1: float = 0.0
	var p2: float = 0.0

	var bp_hinge_lo: PackedFloat32Array = _compute_biquad_bp_coeffs(260.0, 2.6, MIX_RATE)
	var hl_x1: float = 0.0
	var hl_x2: float = 0.0
	var hl_y1: float = 0.0
	var hl_y2: float = 0.0

	var bp_hinge_hi: PackedFloat32Array = _compute_biquad_bp_coeffs(620.0, 1.8, MIX_RATE)
	var hh_x1: float = 0.0
	var hh_x2: float = 0.0
	var hh_y1: float = 0.0
	var hh_y2: float = 0.0

	var bp_pages: PackedFloat32Array = _compute_biquad_bp_coeffs(980.0, 1.1, MIX_RATE)
	var pg_x1: float = 0.0
	var pg_x2: float = 0.0
	var pg_y1: float = 0.0
	var pg_y2: float = 0.0

	var bp_settle: PackedFloat32Array = _compute_biquad_bp_coeffs(145.0, 2.0, MIX_RATE)
	var st_x1: float = 0.0
	var st_x2: float = 0.0
	var st_y1: float = 0.0
	var st_y2: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var progress: float = t / duration_sec
		var white: float = rng.randf_range(-1.0, 1.0)
		p0 = lerpf(p0, white, alpha_p0)
		p1 = lerpf(p1, white, alpha_p1)
		p2 = lerpf(p2, white, alpha_p2)
		var tilted: float = p0 * 0.56 + p1 * 0.64 + p2 * 0.44

		var edge_fade: float = smoothstep(0.0, 0.08, progress) * (1.0 - smoothstep(0.88, 1.0, progress))
		var hinge_env: float = exp(-pow((t - 0.070) / 0.044, 2.0)) * edge_fade
		var pages_env: float = exp(-pow((t - 0.160) / 0.052, 2.0)) * edge_fade
		var settle_env: float = exp(-pow((t - 0.205) / 0.028, 2.0)) * edge_fade

		var hinge_in: float = tilted * hinge_env
		var hl_y: float = bp_hinge_lo[0] * hinge_in + bp_hinge_lo[2] * hl_x2 - bp_hinge_lo[3] * hl_y1 - bp_hinge_lo[4] * hl_y2
		hl_x2 = hl_x1
		hl_x1 = hinge_in
		hl_y2 = hl_y1
		hl_y1 = hl_y

		var hh_y: float = bp_hinge_hi[0] * hinge_in + bp_hinge_hi[2] * hh_x2 - bp_hinge_hi[3] * hh_y1 - bp_hinge_hi[4] * hh_y2
		hh_x2 = hh_x1
		hh_x1 = hinge_in
		hh_y2 = hh_y1
		hh_y1 = hh_y

		var pages_in: float = tilted * pages_env
		var pg_y: float = bp_pages[0] * pages_in + bp_pages[2] * pg_x2 - bp_pages[3] * pg_y1 - bp_pages[4] * pg_y2
		pg_x2 = pg_x1
		pg_x1 = pages_in
		pg_y2 = pg_y1
		pg_y1 = pg_y

		var settle_in: float = tilted * settle_env
		var st_y: float = bp_settle[0] * settle_in + bp_settle[2] * st_x2 - bp_settle[3] * st_y1 - bp_settle[4] * st_y2
		st_x2 = st_x1
		st_x1 = settle_in
		st_y2 = st_y1
		st_y1 = st_y

		var out_s: float = hl_y * 1.05 + hh_y * 0.56 + pg_y * 0.72 + st_y * 0.90
		if is_nan(out_s) or is_inf(out_s):
			out_s = 0.0
		samples[idx] = out_s

	_apply_two_pole_lowpass(samples, 1850.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.52, 0.010)


static func _synthesize_menger_exit_exhale_pcm() -> PackedByteArray:
	var duration_sec: float = 0.52
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 37059
	var svf_low: float = 0.0
	var svf_band: float = 0.0
	var q_damp: float = 1.0 / 1.35

	for idx: int in range(sample_count):
		var progress: float = float(idx) / float(maxi(sample_count - 1, 1))
		var fc: float = clamp_nyquist_hz(lerpf(680.0, 195.0, progress), MIX_RATE)
		var f_coeff: float = 2.0 * sin(PI * fc / float(MIX_RATE))
		var white: float = rng.randf_range(-1.0, 1.0)
		var svf_high: float = white - svf_low - q_damp * svf_band
		svf_band += f_coeff * svf_high
		svf_low += f_coeff * svf_band
		var env: float = smoothstep(0.0, 0.14, progress) * pow(maxf(1.0 - progress, 0.0), 1.65)
		samples[idx] = (svf_band * 0.85 + svf_low * 0.25) * env

	_apply_two_pole_lowpass(samples, 1650.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.44, 0.012)


static func _synthesize_postit_lift_pcm() -> PackedByteArray:
	var duration_sec: float = 0.095
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 37011
	var svf_low: float = 0.0
	var svf_band: float = 0.0
	var q_damp: float = 1.0 / 1.4

	for idx: int in range(sample_count):
		var progress: float = float(idx) / float(maxi(sample_count - 1, 1))
		var fc: float = clamp_nyquist_hz(lerpf(1350.0, 1900.0, progress), MIX_RATE)
		var f_coeff: float = 2.0 * sin(PI * fc / float(MIX_RATE))
		var white: float = rng.randf_range(-1.0, 1.0)
		var svf_high: float = white - svf_low - q_damp * svf_band
		svf_band += f_coeff * svf_high
		svf_low += f_coeff * svf_band
		var env: float = smoothstep(0.0, 0.20, progress) * pow(maxf(1.0 - progress, 0.0), 1.35)
		samples[idx] = svf_band * env

	_apply_two_pole_lowpass(samples, 1850.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.42, 0.008)


static func _synthesize_postit_foley_pcm(action: String) -> PackedByteArray:
	if action == "lift":
		return _synthesize_postit_lift_pcm()
	var profile: Dictionary = ProceduralAtmosphereProfile.compute_postit_foley_profile(action)
	var duration_sec: float = maxf(float(profile["duration_sec"]), 0.01)
	var band_center_hz: float = clamp_nyquist_hz(float(profile["band_center_hz"]), MIX_RATE)
	var gain_scale: float = float(profile["gain_scale"])
	var pitch_sweep: float = float(profile["pitch_sweep"])
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7817 if action == ProceduralAtmosphereProfile.FOLEY_ACTION_ATTACH else 9271
	var lowpass: float = 0.0
	var filter_alpha: float = compute_one_pole_alpha(band_center_hz, MIX_RATE)
	var phase: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / duration_sec
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, filter_alpha)
		var band_noise: float = noise_raw - lowpass
		var freq: float = clamp_nyquist_hz(band_center_hz * (1.0 + pitch_sweep * progress), MIX_RATE)
		phase += TAU * freq / float(MIX_RATE)
		var envelope: float = pow(maxf(sin(PI * progress), 0.0), 0.7)
		var paper_scrape: float = band_noise * 0.58 + sin(phase) * 0.18
		var sample: float = clampf(paper_scrape * envelope * gain_scale, -0.9, 0.9)
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


static func _synthesize_dry_click_pcm(duration_sec: float) -> PackedByteArray:
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8821
	var f1: float = clamp_nyquist_hz(620.0, MIX_RATE)
	var f2: float = clamp_nyquist_hz(1340.0, MIX_RATE)

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(duration_sec, 0.001)
		var env: float = exp(-progress * 18.0)
		var tone: float = sin(TAU * f1 * t) * 0.35 + sin(TAU * f2 * t) * 0.20
		var knock: float = rng.randf_range(-1.0, 1.0) * 0.25 * exp(-progress * 32.0)
		var sample: float = (tone + knock) * env * 0.65
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


static func _synthesize_clock_scroll_pcm(opening: bool) -> PackedByteArray:
	var duration_sec: float = 0.24 if opening else 0.20
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 38101 if opening else 38102

	# Layer 1: soft parchment unroll/retract friction via TPT SVF bandpass
	var svf_low: float = 0.0
	var svf_band: float = 0.0
	var q_damp: float = 1.0 / 1.4

	# Layer 2: subtle brass spring micro-clicks via biquad bandpass (zero dominant pure sine)
	var spring_bp: PackedFloat32Array = _compute_biquad_bp_coeffs(
		clamp_nyquist_hz(1280.0, MIX_RATE),
		2.6,
		MIX_RATE
	)
	var bx1: float = 0.0
	var bx2: float = 0.0
	var by1: float = 0.0
	var by2: float = 0.0
	var click_positions: Array[float] = [0.05, 0.24, 0.46, 0.68, 0.88]
	if not opening:
		click_positions = [0.08, 0.34, 0.62, 0.86]

	var f_start: float = 1050.0 if opening else 1400.0
	var f_end: float = 1450.0 if opening else 950.0

	for idx: int in range(sample_count):
		var progress: float = float(idx) / float(maxi(sample_count - 1, 1))
		var white: float = rng.randf_range(-1.0, 1.0)
		var fc: float = clamp_nyquist_hz(lerpf(f_start, f_end, progress), MIX_RATE)
		var f_coeff: float = 2.0 * sin(PI * fc / float(MIX_RATE))
		var svf_high: float = white - svf_low - q_damp * svf_band
		svf_band += f_coeff * svf_high
		svf_low += f_coeff * svf_band

		var paper_env: float = smoothstep(0.0, 0.14, progress) * (1.0 - smoothstep(0.70, 1.0, progress))
		var paper_layer: float = svf_band * paper_env * 0.88

		var click_env: float = 0.0
		for cp: float in click_positions:
			var dist: float = progress - cp
			if dist >= 0.0 and dist < 0.055:
				click_env += exp(-dist * 115.0)
		var spring_in: float = white * clampf(click_env, 0.0, 1.4)
		var spring_out: float = spring_bp[0] * spring_in + spring_bp[2] * bx2 - spring_bp[3] * by1 - spring_bp[4] * by2
		bx2 = bx1
		bx1 = spring_in
		by2 = by1
		by1 = spring_out

		samples[idx] = paper_layer + spring_out * 0.22

	_apply_two_pole_lowpass(samples, 1950.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.52, 0.010)


static func _synthesize_clock_tick_pcm(is_tic: bool) -> PackedByteArray:
	var duration_sec: float = 0.035
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var inv_rate: float = 1.0 / float(MIX_RATE)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 38201 if is_tic else 38202

	var bp_esc: PackedFloat32Array = _compute_biquad_bp_coeffs(
		clamp_nyquist_hz(1580.0 if is_tic else 1320.0, MIX_RATE),
		3.2,
		MIX_RATE
	)
	var bp_case: PackedFloat32Array = _compute_biquad_bp_coeffs(
		clamp_nyquist_hz(620.0 if is_tic else 540.0, MIX_RATE),
		2.4,
		MIX_RATE
	)
	var ex1: float = 0.0
	var ex2: float = 0.0
	var ey1: float = 0.0
	var ey2: float = 0.0
	var cx1: float = 0.0
	var cx2: float = 0.0
	var cy1: float = 0.0
	var cy2: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var white: float = rng.randf_range(-1.0, 1.0)
		var esc_env: float = exp(-t * 520.0)
		if t >= 0.0038:
			esc_env += exp(-(t - 0.0038) * 680.0) * 0.42
		var esc_in: float = white * esc_env
		var esc_out: float = bp_esc[0] * esc_in + bp_esc[2] * ex2 - bp_esc[3] * ey1 - bp_esc[4] * ey2
		ex2 = ex1
		ex1 = esc_in
		ey2 = ey1
		ey1 = esc_out

		var case_in: float = white * exp(-t * 210.0)
		var case_out: float = bp_case[0] * case_in + bp_case[2] * cx2 - bp_case[3] * cy1 - bp_case[4] * cy2
		cx2 = cx1
		cx1 = case_in
		cy2 = cy1
		cy1 = case_out

		samples[idx] = esc_out * 0.78 + case_out * 0.46

	_apply_two_pole_lowpass(samples, 1900.0, MIX_RATE)
	return _finalize_safe_psych_pcm(samples, 0.56, 0.0018)


static func _synthesize_watcher_retreat_pcm(duration_sec: float = 0.26) -> PackedByteArray:
	var safe_dur: float = maxf(duration_sec, 0.05)
	var sample_count: int = maxi(int(round(safe_dur * float(MIX_RATE))), 1)
	var samples: PackedFloat32Array = PackedFloat32Array()
	samples.resize(sample_count)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9099
	var svf_low: float = 0.0
	var svf_band: float = 0.0
	var q_damp: float = 1.0 / 1.6

	for idx: int in range(sample_count):
		var progress: float = float(idx) / float(maxi(sample_count - 1, 1))
		var fc: float = clamp_nyquist_hz(lerpf(950.0, 320.0, progress), MIX_RATE)
		var f_coeff: float = 2.0 * sin(PI * fc / float(MIX_RATE))
		var white: float = rng.randf_range(-1.0, 1.0)
		var svf_high: float = white - svf_low - q_damp * svf_band
		svf_band += f_coeff * svf_high
		svf_low += f_coeff * svf_band
		var env: float = smoothstep(0.0, 0.18, progress) * pow(maxf(1.0 - progress, 0.0), 1.45)
		samples[idx] = svf_band * env

	return _finalize_safe_psych_pcm(samples, 0.68, 0.008)


func _finalize_loop_wav(pcm: PackedByteArray) -> AudioStreamWAV:
	var wav: AudioStreamWAV = AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = MIX_RATE
	wav.stereo = false
	wav.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wav.loop_begin = 0
	wav.loop_end = int(pcm.size() / 2)
	wav.data = pcm
	return wav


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
