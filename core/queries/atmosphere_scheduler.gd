class_name AtmosphereScheduler
extends RefCounted

const EVENT_NONE: String = ""
const EVENT_BOOK_FALL: String = "book_fall"
const EVENT_SHELF_WATCHER: String = "shelf_watcher"

const DEFAULT_SEED: int = 1337
const DEFAULT_MIN_INTERVAL_SEC: float = 18.0
const DEFAULT_MAX_INTERVAL_SEC: float = 34.0
const BOOK_FALL_WEIGHT: float = 0.55

const FLICKER_MAX_DROP: float = 0.32
const FLICKER_MAX_BOOST: float = 0.14
const FLICKER_MIN_FLOOR: float = 0.25

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _enabled: bool = true
var _min_interval_sec: float = DEFAULT_MIN_INTERVAL_SEC
var _max_interval_sec: float = DEFAULT_MAX_INTERVAL_SEC
var _cooldown_remaining: float = DEFAULT_MIN_INTERVAL_SEC


func _init(
	p_seed: int = DEFAULT_SEED,
	p_min_interval_sec: float = DEFAULT_MIN_INTERVAL_SEC,
	p_max_interval_sec: float = DEFAULT_MAX_INTERVAL_SEC
) -> void:
	_rng.seed = p_seed
	_min_interval_sec = maxf(p_min_interval_sec, 0.1)
	_max_interval_sec = maxf(p_max_interval_sec, _min_interval_sec)
	reset_timer()


func set_enabled(p_enabled: bool) -> void:
	_enabled = p_enabled
	if _enabled and _cooldown_remaining <= 0.0:
		reset_timer()


func is_enabled() -> bool:
	return _enabled


func get_time_until_next() -> float:
	return _cooldown_remaining


func reset_timer() -> void:
	_cooldown_remaining = _rng.randf_range(_min_interval_sec, _max_interval_sec)


func step(
	delta: float,
	active_shelf_count: int,
	has_fall_candidates: bool,
	modal_open: bool
) -> String:
	if not _enabled or modal_open or active_shelf_count <= 0 or delta <= 0.0:
		return EVENT_NONE

	_cooldown_remaining -= delta
	if _cooldown_remaining > 0.0:
		return EVENT_NONE

	reset_timer()
	if has_fall_candidates:
		var roll: float = _rng.randf()
		if roll < BOOK_FALL_WEIGHT:
			return EVENT_BOOK_FALL
		return EVENT_SHELF_WATCHER

	return EVENT_SHELF_WATCHER


static func compute_lamp_flicker(time_sec: float, base_energy: float) -> float:
	var slow_wave: float = sin(time_sec * 1.9) * 0.045
	var tremor: float = sin(time_sec * 13.7) * cos(time_sec * 7.3) * 0.04
	var dip_gate: float = maxf(0.0, sin(time_sec * 0.85) * sin(time_sec * 3.1 + 1.2))
	var micro_dip: float = -0.22 * pow(dip_gate, 4.0)
	var candidate: float = base_energy + slow_wave + tremor + micro_dip

	var min_allowed: float = maxf(base_energy - FLICKER_MAX_DROP, FLICKER_MIN_FLOOR)
	var max_allowed: float = base_energy + FLICKER_MAX_BOOST
	return clampf(candidate, min_allowed, max_allowed)


static func is_point_in_camera_cone(
	camera_pos: Vector3,
	camera_forward: Vector3,
	target_pos: Vector3,
	max_angle_deg: float = 28.0,
	max_distance: float = 26.0
) -> bool:
	if camera_forward.is_zero_approx():
		return false

	var to_target: Vector3 = target_pos - camera_pos
	var dist: float = to_target.length()
	if dist <= 0.0001 or dist > max_distance:
		return false

	var forward_norm: Vector3 = camera_forward.normalized()
	var target_dir: Vector3 = to_target / dist
	var min_dot: float = cos(deg_to_rad(clampf(max_angle_deg, 1.0, 179.0)))
	return forward_norm.dot(target_dir) >= min_dot