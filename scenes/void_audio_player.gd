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

const SFX_2D_POOL_SIZE: int = 6
const SFX_3D_POOL_SIZE: int = 4
const SFX_3D_UNIT_SIZE: float = 2.8
const SFX_3D_MAX_DISTANCE: float = 18.0
const RAIN_VOLUME_DB: float = -19.0
const RAIN_FADE_SPEED: float = 0.85
const RAIN_DURATION_SEC: float = 3.0
const AMBIENT_DURATION_SEC: float = 2.0
const MAX_NYQUIST_RATIO: float = 0.45
const FOOTSTEP_VARIANT_COUNT: int = 4

var _muted: bool = false
var _master_volume: float = DEFAULT_MASTER_VOLUME
var _is_headless: bool = false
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

var _ambient_stream: AudioStreamWAV = null
var _rain_stream: AudioStreamWAV = null
var _thud_streams: Dictionary = {}
var _postit_foley_streams: Dictionary = {}
var _rumble_streams: Dictionary = {}
var _footstep_streams: Dictionary = {}
var _page_turn_streams: Dictionary = {}
var _lamp_switch_streams: Dictionary = {}
var _lectern_slide_streams: Dictionary = {}
var _click_stream: AudioStreamWAV = null
var _retreat_stream: AudioStreamWAV = null
var _lamp_crackle_stream: AudioStreamWAV = null
var _distant_base_volume_db: float = DISTANT_VOLUME_DB

var _mood_id: String = ProceduralAtmosphereProfile.DEFAULT_MOOD
var _target_rain_intensity: float = 0.0
var _current_rain_intensity: float = 0.0

var _prewarm_mutex: Mutex = Mutex.new()
var _prewarm_task_id: int = -1
var _prewarm_job: Dictionary = {}
var _prewarm_ready: bool = false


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


static func _encode_safe_s16(sample: float) -> int:
	if is_nan(sample) or is_inf(sample):
		return 0
	return clampi(int(round(clampf(sample, -1.0, 1.0) * 32767.0)), -32768, 32767)


func _ready() -> void:
	_is_headless = DisplayServer.get_name() == "headless"

	_ambient_player = AudioStreamPlayer.new()
	_ambient_player.name = "AmbientDronePlayer"
	_ambient_player.volume_db = AMBIENT_VOLUME_DB + _get_master_volume_db()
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
		p2d.volume_db = SFX_VOLUME_DB + _get_master_volume_db()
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
		p3d.volume_db = SFX_VOLUME_DB + _get_master_volume_db()
		p3d.finished.connect(_on_sfx_3d_finished.bind(idx))
		add_child(p3d)
		_sfx_3d_pool.append(p3d)
		_sfx_3d_base_volumes.append(SFX_VOLUME_DB)
		_sfx_3d_transient.append(false)

	_start_prewarm_task()
	_sync_process_state()


func _process(delta: float) -> void:
	if _prewarm_task_id >= 0:
		poll_prewarm()

	if not is_equal_approx(_current_rain_intensity, _target_rain_intensity):
		var safe_delta: float = maxf(delta, 0.0)
		_current_rain_intensity = move_toward(
			_current_rain_intensity,
			_target_rain_intensity,
			safe_delta * RAIN_FADE_SPEED
		)
		_apply_rain_player_state()

	_sync_process_state()


func _exit_tree() -> void:
	_shutdown_prewarm()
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
	_sfx_2d_pool.clear()
	_sfx_2d_base_volumes.clear()
	_sfx_3d_pool.clear()
	_sfx_3d_base_volumes.clear()
	_sfx_3d_transient.clear()
	_ambient_stream = null
	_rain_stream = null
	_thud_streams.clear()
	_postit_foley_streams.clear()
	_rumble_streams.clear()
	_footstep_streams.clear()
	_page_turn_streams.clear()
	_lamp_switch_streams.clear()
	_lectern_slide_streams.clear()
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
		if _rain_player != null:
			_rain_player.stop()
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
	elif not _is_headless:
		if _ambient_player.stream != null and not _ambient_player.playing:
			_ambient_player.play()
		_apply_rain_player_state()


func is_muted() -> bool:
	return _muted


func set_master_volume(value: float) -> void:
	if is_nan(value) or is_inf(value):
		return
	_master_volume = clampf(value, 0.0, 1.0)
	var master_db: float = _get_master_volume_db()
	if _ambient_player != null:
		_ambient_player.volume_db = AMBIENT_VOLUME_DB + master_db
	if _rain_player != null:
		_apply_rain_player_state()
	if _distant_player != null and _distant_player.stream != null:
		_distant_player.volume_db = _distant_base_volume_db + master_db
	for idx: int in range(_sfx_2d_pool.size()):
		var p2d: AudioStreamPlayer = _sfx_2d_pool[idx]
		if is_instance_valid(p2d):
			var base_db: float = _sfx_2d_base_volumes[idx] if idx < _sfx_2d_base_volumes.size() else SFX_VOLUME_DB
			p2d.volume_db = base_db + master_db
	for idx: int in range(_sfx_3d_pool.size()):
		var p3d: AudioStreamPlayer3D = _sfx_3d_pool[idx]
		if is_instance_valid(p3d):
			var base_db: float = _sfx_3d_base_volumes[idx] if idx < _sfx_3d_base_volumes.size() else SFX_VOLUME_DB
			p3d.volume_db = base_db + master_db


func get_master_volume() -> float:
	return _master_volume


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
	_play_sfx_3d(get_book_thud_stream(thickness_factor, material_style), world_pos, SFX_VOLUME_DB)


func play_shelf_rumble_3d(world_pos: Vector3, rising: bool = true) -> void:
	_play_sfx_3d(get_shelf_rumble_stream(rising), world_pos, SFX_VOLUME_DB - 1.5)


func play_footstep_3d(world_pos: Vector3, step_index: int = 0) -> void:
	_play_sfx_3d(get_footstep_stream(step_index), world_pos, SFX_VOLUME_DB - 7.5)


func play_page_turn_foley(direction: int = 1) -> void:
	_play_sfx(get_page_turn_stream(direction), SFX_VOLUME_DB - 3.5)


func play_lamp_switch_3d(world_pos: Vector3, turning_on: bool = true) -> void:
	_play_sfx_3d(get_lamp_switch_stream(turning_on), world_pos, SFX_VOLUME_DB - 2.5)


func play_lectern_slide_3d(world_pos: Vector3, pulling_forward: bool = true) -> void:
	_play_sfx_3d(get_lectern_slide_stream(pulling_forward), world_pos, SFX_VOLUME_DB - 3.0)


func play_postit_foley(action: String) -> void:
	var clean_action: String = action.strip_edges().to_lower()
	if not _postit_foley_streams.has(clean_action):
		_postit_foley_streams[clean_action] = _finalize_oneshot_wav(
			_synthesize_postit_foley_pcm(clean_action)
		)
	var stream: AudioStreamWAV = _postit_foley_streams[clean_action] as AudioStreamWAV
	_play_sfx(stream, SFX_VOLUME_DB - 4.0)


func play_ui_click() -> void:
	if _click_stream == null:
		_click_stream = _finalize_oneshot_wav(_synthesize_dry_click_pcm(0.036))
	_play_sfx(_click_stream, SFX_VOLUME_DB - 3.0)


func play_watcher_retreat() -> void:
	if _retreat_stream == null:
		_retreat_stream = _finalize_oneshot_wav(_synthesize_watcher_retreat_pcm(0.24))
	_play_sfx(_retreat_stream, SFX_VOLUME_DB - 5.0)


func play_lamp_flicker() -> void:
	if _lamp_crackle_stream == null:
		_lamp_crackle_stream = _finalize_oneshot_wav(_synthesize_lamp_crackle_pcm(0.075))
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
	var pcm: PackedByteArray = _synthesize_distant_sound_pcm(subtype, pan, step_count, true)
	var stream: AudioStreamWAV = _finalize_stereo_oneshot_wav(pcm)
	if stream == null:
		return

	_distant_player.stop()
	_distant_player.stream = null
	_distant_player.stream = stream
	_distant_base_volume_db = linear_to_db(volume_scale) + DISTANT_VOLUME_DB
	_distant_player.volume_db = _distant_base_volume_db + _get_master_volume_db()
	_distant_player.play()


func play_distant_sound_cue_3d(cue: Dictionary, world_pos: Vector3) -> void:
	if _muted:
		return
	var subtype: String = str(cue.get("subtype", ""))
	if subtype != AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE and subtype != AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS:
		return

	var volume_scale: float = clampf(float(cue.get("volume_scale", 0.25)), 0.25, 0.55)
	var step_count: int = clampi(int(cue.get("step_count", 0)), 2, 5)
	var pcm: PackedByteArray = _synthesize_distant_sound_pcm(subtype, 0.0, step_count, false)
	var stream: AudioStreamWAV = _finalize_oneshot_wav(pcm)
	if stream == null:
		return
	var cue_db: float = linear_to_db(volume_scale) + DISTANT_VOLUME_DB
	_play_sfx_3d(stream, world_pos, cue_db, true)


func get_ambient_stream() -> AudioStreamWAV:
	if _ambient_stream == null:
		_ambient_stream = _finalize_loop_wav(_synthesize_ambient_drone_pcm(AMBIENT_DURATION_SEC))
	return _ambient_stream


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


func get_lectern_slide_stream(pulling_forward: bool = true) -> AudioStreamWAV:
	var key: String = "in" if pulling_forward else "out"
	if not _lectern_slide_streams.has(key):
		_lectern_slide_streams[key] = _finalize_oneshot_wav(_synthesize_lectern_slide_pcm(pulling_forward))
	return _lectern_slide_streams[key] as AudioStreamWAV


func _start_prewarm_task() -> void:
	if _prewarm_ready or _prewarm_task_id >= 0:
		return
	_prewarm_job = {"cancel": false, "done": false, "buffers": {}}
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
		{"key": "lamp_switch_on", "kind": "lamp_switch", "turning_on": true},
		{"key": "lamp_switch_off", "kind": "lamp_switch", "turning_on": false},
		{"key": "lectern_slide_in", "kind": "lectern_slide", "pulling_forward": true},
		{"key": "lectern_slide_out", "kind": "lectern_slide", "pulling_forward": false},
	]

	for entry: Dictionary in jobs:
		if _is_prewarm_cancelled(job):
			return
		var key: String = str(entry["key"])
		var kind: String = str(entry["kind"])
		var pcm: PackedByteArray = PackedByteArray()
		if kind == "ambient":
			pcm = _synthesize_ambient_drone_pcm(AMBIENT_DURATION_SEC)
		elif kind == "rain":
			pcm = _synthesize_rain_loop_pcm(RAIN_DURATION_SEC)
		elif kind == "click":
			pcm = _synthesize_dry_click_pcm(0.036)
		elif kind == "retreat":
			pcm = _synthesize_watcher_retreat_pcm(0.24)
		elif kind == "lamp_crackle":
			pcm = _synthesize_lamp_crackle_pcm(0.075)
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
		elif kind == "lectern_slide":
			pcm = _synthesize_lectern_slide_pcm(bool(entry["pulling_forward"]))
		buffers[key] = pcm

	if _is_prewarm_cancelled(job):
		return
	job["buffers"] = buffers
	job["done"] = true


func _finalize_prewarm_buffers(buffers: Dictionary) -> void:
	if _ambient_stream == null and buffers.has("ambient"):
		_ambient_stream = _finalize_loop_wav(buffers["ambient"] as PackedByteArray)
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
	]:
		var pkey: String = "postit_%s" % action
		if not _postit_foley_streams.has(action) and buffers.has(pkey):
			_postit_foley_streams[action] = _finalize_oneshot_wav(buffers[pkey] as PackedByteArray)

	if not _lamp_switch_streams.has("on") and buffers.has("lamp_switch_on"):
		_lamp_switch_streams["on"] = _finalize_oneshot_wav(buffers["lamp_switch_on"] as PackedByteArray)
	if not _lamp_switch_streams.has("off") and buffers.has("lamp_switch_off"):
		_lamp_switch_streams["off"] = _finalize_oneshot_wav(buffers["lamp_switch_off"] as PackedByteArray)
	if not _lectern_slide_streams.has("in") and buffers.has("lectern_slide_in"):
		_lectern_slide_streams["in"] = _finalize_oneshot_wav(buffers["lectern_slide_in"] as PackedByteArray)
	if not _lectern_slide_streams.has("out") and buffers.has("lectern_slide_out"):
		_lectern_slide_streams["out"] = _finalize_oneshot_wav(buffers["lectern_slide_out"] as PackedByteArray)

	if _ambient_player != null and _ambient_player.stream == null and _ambient_stream != null:
		_ambient_player.stream = _ambient_stream
		_ambient_player.volume_db = AMBIENT_VOLUME_DB + _get_master_volume_db()
		if not _is_headless and not _muted and not _ambient_player.playing:
			_ambient_player.play()

	if _rain_player != null and _rain_player.stream == null and _rain_stream != null:
		_rain_player.stream = _rain_stream
		_apply_rain_player_state()

	_prewarm_ready = true


func _apply_rain_player_state() -> void:
	if _rain_player == null:
		return
	var active_intensity: float = clampf(_current_rain_intensity, 0.0, 1.0)
	if _muted or active_intensity <= 0.002:
		_rain_player.volume_db = SILENT_MASTER_VOLUME_DB
		if _rain_player.playing and (_muted or _target_rain_intensity <= 0.002):
			_rain_player.stop()
		return
	_rain_player.volume_db = RAIN_VOLUME_DB + linear_to_db(active_intensity) + _get_master_volume_db()
	if not _is_headless and _rain_player.stream != null and not _rain_player.playing:
		_rain_player.play()


func _sync_process_state() -> void:
	var needs_process: bool = (
		_prewarm_task_id >= 0
		or not is_equal_approx(_current_rain_intensity, _target_rain_intensity)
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
	return linear_to_db(_master_volume)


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


func _play_sfx(stream: AudioStreamWAV, volume_db: float) -> void:
	if _muted or stream == null or _sfx_2d_pool.is_empty():
		return
	var slot: int = _acquire_2d_slot()
	if slot < 0:
		return
	var player: AudioStreamPlayer = _sfx_2d_pool[slot]
	if not is_instance_valid(player):
		return
	player.stop()
	player.stream = stream
	_sfx_2d_base_volumes[slot] = volume_db
	player.volume_db = volume_db + _get_master_volume_db()
	if not _is_headless:
		player.play()


func _play_sfx_3d(
	stream: AudioStreamWAV,
	world_pos: Vector3,
	volume_db: float,
	is_transient: bool = false
) -> void:
	if _muted or stream == null or _sfx_3d_pool.is_empty():
		return
	var slot: int = _acquire_3d_slot()
	if slot < 0:
		return
	var player: AudioStreamPlayer3D = _sfx_3d_pool[slot]
	if not is_instance_valid(player):
		return
	player.stop()
	if player.is_inside_tree():
		player.global_position = world_pos
	else:
		player.position = world_pos
	player.stream = stream
	_sfx_3d_base_volumes[slot] = volume_db
	_sfx_3d_transient[slot] = is_transient
	player.volume_db = volume_db + _get_master_volume_db()
	if not _is_headless:
		player.play()


static func _make_thud_cache_key(thickness_factor: float, material_style: String) -> String:
	var bucket: float = roundf(clampf(thickness_factor, 0.5, 3.0) * 10.0) / 10.0
	var style: String = ProceduralAtmosphereProfile.normalize_thud_material_style(material_style)
	return "%.1f|%s" % [bucket, style]


static func _synthesize_lamp_crackle_pcm(duration_sec: float) -> PackedByteArray:
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 5713
	var lowpass: float = 0.0
	var alpha: float = compute_one_pole_alpha(1800.0, MIX_RATE)
	var phase: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(duration_sec, 0.001)
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, alpha)
		var freq: float = clamp_nyquist_hz(760.0 - 240.0 * progress, MIX_RATE)
		phase += TAU * freq / float(MIX_RATE)
		var envelope: float = exp(-progress * 16.0)
		var tone: float = sin(phase) * 0.25
		var sample: float = (lowpass * 0.48 + tone) * envelope * 0.20
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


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
	var duration_sec: float = 0.26
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 8317 if forward else 8387
	var lp: float = 0.0
	var hp: float = 0.0
	var lp_hz: float = 3800.0 if forward else 3250.0
	var hp_hz: float = 680.0 if forward else 820.0
	var alpha_lp: float = compute_one_pole_alpha(lp_hz, MIX_RATE)
	var alpha_hp: float = compute_one_pole_alpha(hp_hz, MIX_RATE)

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / duration_sec
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lp = lerpf(lp, noise_raw, alpha_lp)
		hp = lerpf(hp, lp, alpha_hp)
		var band: float = lp - hp

		# Organic two-lobe rustle: lift off + settle down
		var lobe_a: float = exp(-pow((progress - (0.30 if forward else 0.36)) / 0.19, 2.0))
		var lobe_b: float = exp(-pow((progress - (0.72 if forward else 0.66)) / 0.17, 2.0)) * 0.62
		var sweep_mod: float = 0.85 + 0.15 * sin(TAU * (3.5 if forward else 2.8) * t)
		var env: float = (lobe_a + lobe_b) * smoothstep(0.0, 0.06, progress) * (1.0 - smoothstep(0.90, 1.0, progress))
		var sample: float = band * env * sweep_mod * 0.78
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


static func _synthesize_lamp_switch_pcm(turning_on: bool) -> PackedByteArray:
	var duration_sec: float = 0.068
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 7103 if turning_on else 7151
	var f_body: float = clamp_nyquist_hz(1680.0 if turning_on else 1320.0, MIX_RATE)
	var f_snap: float = clamp_nyquist_hz(3120.0 if turning_on else 2480.0, MIX_RATE)
	var hp_prev: float = 0.0
	var lp_prev: float = 0.0
	var alpha_hp: float = compute_one_pole_alpha(950.0, MIX_RATE)
	var alpha_lp: float = compute_one_pole_alpha(4600.0 if turning_on else 3600.0, MIX_RATE)
	var click_b_time: float = 0.011

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lp_prev = lerpf(lp_prev, noise_raw, alpha_lp)
		hp_prev = lerpf(hp_prev, lp_prev, alpha_hp)
		var snap_noise: float = lp_prev - hp_prev

		# Primeiro estalo: pressão na mola de latão/baquelite
		var env_a: float = exp(-t * 240.0)
		var pulse_a: float = (sin(TAU * f_body * t) * 0.44 + snap_noise * 0.56) * env_a * 0.72

		# Segundo estalo: trava mecânica (~11 ms depois)
		var pulse_b: float = 0.0
		if t >= click_b_time:
			var tb: float = t - click_b_time
			var env_b: float = exp(-tb * 210.0)
			pulse_b = (sin(TAU * f_snap * tb) * 0.36 + sin(TAU * (f_body * 0.62) * tb) * 0.28 + snap_noise * 0.48) * env_b

		var sample: float = clampf((pulse_a + pulse_b) * 0.78, -0.92, 0.92)
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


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
	var bp_body: PackedFloat32Array = _compute_biquad_bp_coeffs(195.0 if pulling_forward else 220.0, 3.5, MIX_RATE)
	var bd_x1: float = 0.0
	var bd_x2: float = 0.0
	var bd_y1: float = 0.0
	var bd_y2: float = 0.0

	var bp_scrape: PackedFloat32Array = _compute_biquad_bp_coeffs(860.0 if pulling_forward else 980.0, 1.8, MIX_RATE)
	var sc_x1: float = 0.0
	var sc_x2: float = 0.0
	var sc_y1: float = 0.0
	var sc_y2: float = 0.0

	var bp_grain: PackedFloat32Array = _compute_biquad_bp_coeffs(2100.0, 2.6, MIX_RATE)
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
	var slip_decay: float = exp(-inv_rate / 0.0045)
	var slip_countdown: float = 0.002
	var peak: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) * inv_rate
		var white: float = rng.randf_range(-1.0, 1.0)
		var out_s: float = 0.0

		# Breakaway seco inicial
		if t <= 0.022:
			var br_env: float = smoothstep(0.0, 0.0015, t) * exp(-t / 0.0055)
			var br_in: float = white * br_env
			var br_y: float = bp_break[0] * br_in + bp_break[2] * br_x2 - bp_break[3] * br_y1 - bp_break[4] * br_y2
			br_x2 = br_x1
			br_x1 = br_in
			br_y2 = br_y1
			br_y1 = br_y
			out_s += br_y * 0.68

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

		var exc: float = white * (slip_env * 0.86 + 0.14 * vel) * (0.25 + 0.75 * vel) if vel > 0.001 else 0.0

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

		out_s += bd_y * 1.15 + sc_y * 0.62 + gr_y * 0.11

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
		peak = maxf(peak, absf(out_s))

	# Fade-in/fade-out de 4 ms e normalização segura (pico ~0.72)
	var fade_samples: int = maxi(int(round(0.004 * float(MIX_RATE))), 1)
	var norm_gain: float = (0.72 / peak) if peak > 0.0001 else 0.0
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)
	for idx: int in range(sample_count):
		var env_edge: float = 1.0
		if idx < fade_samples:
			env_edge = float(idx) / float(fade_samples)
		elif idx >= sample_count - fade_samples:
			env_edge = float(sample_count - 1 - idx) / float(fade_samples)
		var final_s: float = clampf(samples[idx] * norm_gain * env_edge, -0.95, 0.95)
		pcm.encode_s16(idx * 2, _encode_safe_s16(final_s))

	return pcm


static func _synthesize_postit_foley_pcm(action: String) -> PackedByteArray:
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


static func _synthesize_watcher_retreat_pcm(duration_sec: float) -> PackedByteArray:
	var sample_count: int = maxi(int(round(duration_sec * float(MIX_RATE))), 1)
	var pcm: PackedByteArray = PackedByteArray()
	pcm.resize(sample_count * 2)

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 9099
	var lowpass: float = 0.0
	var lp_alpha: float = compute_one_pole_alpha(450.0, MIX_RATE)
	var phase: float = 0.0

	for idx: int in range(sample_count):
		var t: float = float(idx) / float(MIX_RATE)
		var progress: float = t / maxf(duration_sec, 0.001)
		var env: float = sin(PI * progress) * (1.0 - progress * 0.35)
		var noise_raw: float = rng.randf_range(-1.0, 1.0)
		lowpass = lerpf(lowpass, noise_raw, lp_alpha)
		var freq: float = clamp_nyquist_hz(lerpf(92.0, 56.0, progress), MIX_RATE)
		phase += TAU * freq / float(MIX_RATE)
		var hum: float = sin(phase) * 0.22
		var sample: float = (lowpass * 0.45 + hum) * env * 0.55
		pcm.encode_s16(idx * 2, _encode_safe_s16(sample))

	return pcm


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
