class_name AtmosphereScheduler
extends RefCounted

const EVENT_NONE: String = ""
const EVENT_BOOK_FALL: String = "book_fall"
const EVENT_SHELF_WATCHER: String = "shelf_watcher"
const EVENT_LAMP_FLICKER: String = "lamp_flicker"
const EVENT_DISTANT_SOUND: String = "distant_sound"
const EVENT_BOOK_NUDGE: String = "book_nudge"

const ALL_EVENT_TYPES: Array[String] = [
	EVENT_BOOK_FALL,
	EVENT_SHELF_WATCHER,
	EVENT_LAMP_FLICKER,
	EVENT_DISTANT_SOUND,
	EVENT_BOOK_NUDGE,
]

const DEFAULT_SEED: int = 1337
const DEFAULT_MIN_INTERVAL_SEC: float = 18.0
const DEFAULT_MAX_INTERVAL_SEC: float = 34.0
const BOOK_FALL_WEIGHT: float = 0.55

const DEFAULT_TYPE_COOLDOWNS: Dictionary = {
	EVENT_BOOK_FALL: 65.0,
	EVENT_SHELF_WATCHER: 75.0,
	EVENT_LAMP_FLICKER: 35.0,
	EVENT_DISTANT_SOUND: 30.0,
	EVENT_BOOK_NUDGE: 45.0,
}

const DEFAULT_EVENT_WEIGHTS: Dictionary = {
	EVENT_BOOK_FALL: 0.20,
	EVENT_SHELF_WATCHER: 0.15,
	EVENT_LAMP_FLICKER: 0.25,
	EVENT_DISTANT_SOUND: 0.22,
	EVENT_BOOK_NUDGE: 0.18,
}

const PROFILE_OFF: String = "off"
const PROFILE_CONTEMPLATIVE: String = "contemplative"
const PROFILE_LIMINAL: String = "liminal"
const CONTEMPLATIVE_INTERVAL_SCALE: float = 2.2

const CONTEMPLATIVE_EVENT_WEIGHTS: Dictionary = {
	EVENT_BOOK_FALL: 0.0,
	EVENT_SHELF_WATCHER: 0.0,
	EVENT_LAMP_FLICKER: 0.32,
	EVENT_DISTANT_SOUND: 0.44,
	EVENT_BOOK_NUDGE: 0.24,
}

const FLICKER_MAX_DROP: float = 0.32
const FLICKER_MAX_BOOST: float = 0.14
const FLICKER_MIN_FLOOR: float = 0.25

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _enabled: bool = true
var _min_interval_sec: float = DEFAULT_MIN_INTERVAL_SEC
var _max_interval_sec: float = DEFAULT_MAX_INTERVAL_SEC
var _cooldown_remaining: float = DEFAULT_MIN_INTERVAL_SEC
var _last_event_type: String = EVENT_NONE
var _type_cooldowns: Dictionary = {}
var _type_cooldown_remaining: Dictionary = {}
var _event_weights: Dictionary = {}
var _profile: String = PROFILE_LIMINAL


func _init(
	p_seed: int = DEFAULT_SEED,
	p_min_interval_sec: float = DEFAULT_MIN_INTERVAL_SEC,
	p_max_interval_sec: float = DEFAULT_MAX_INTERVAL_SEC,
	p_type_cooldowns: Dictionary = {}
) -> void:
	_rng.seed = p_seed
	_min_interval_sec = maxf(p_min_interval_sec, 0.1)
	_max_interval_sec = maxf(p_max_interval_sec, _min_interval_sec)

	_type_cooldowns = DEFAULT_TYPE_COOLDOWNS.duplicate(true)
	for raw_key: Variant in p_type_cooldowns.keys():
		var ev_type: String = str(raw_key).strip_edges()
		if ALL_EVENT_TYPES.has(ev_type):
			_type_cooldowns[ev_type] = maxf(float(p_type_cooldowns[raw_key]), 0.0)

	_event_weights = DEFAULT_EVENT_WEIGHTS.duplicate(true)
	reset_pacing_state()
	reset_timer()


func set_enabled(p_enabled: bool) -> void:
	_enabled = p_enabled
	if _enabled and _profile != PROFILE_OFF and _cooldown_remaining <= 0.0:
		reset_timer()


func is_enabled() -> bool:
	return _enabled


static func normalize_profile_id(profile_id: String) -> String:
	var clean: String = profile_id.strip_edges().to_lower()
	if clean == PROFILE_OFF or clean == PROFILE_CONTEMPLATIVE or clean == PROFILE_LIMINAL:
		return clean
	return PROFILE_LIMINAL


static func get_available_profiles() -> Array[String]:
	var profiles: Array[String] = [
		PROFILE_OFF,
		PROFILE_CONTEMPLATIVE,
		PROFILE_LIMINAL,
	]
	return profiles


func get_profile() -> String:
	return _profile


func set_profile(profile_id: String) -> void:
	var normalized: String = normalize_profile_id(profile_id)
	if normalized == _profile:
		return
	_profile = normalized
	if _profile == PROFILE_OFF:
		_cooldown_remaining = 0.0
	else:
		reset_timer()


func get_time_until_next() -> float:
	return _cooldown_remaining


func get_last_event_type() -> String:
	return _last_event_type


func get_rng() -> RandomNumberGenerator:
	return _rng


func pick_next_seed() -> int:
	return _rng.randi()


func set_type_cooldown(event_type: String, cooldown_sec: float) -> void:
	var clean_type: String = event_type.strip_edges()
	if not ALL_EVENT_TYPES.has(clean_type):
		return
	_type_cooldowns[clean_type] = maxf(cooldown_sec, 0.0)


func get_type_cooldown_remaining(event_type: String) -> float:
	return maxf(float(_type_cooldown_remaining.get(event_type, 0.0)), 0.0)


func reset_pacing_state() -> void:
	_last_event_type = EVENT_NONE
	_type_cooldown_remaining.clear()
	for ev_type: String in ALL_EVENT_TYPES:
		_type_cooldown_remaining[ev_type] = 0.0


func reset_timer() -> void:
	if _profile == PROFILE_OFF:
		_cooldown_remaining = 0.0
		return
	var scale: float = _get_interval_scale()
	_cooldown_remaining = _rng.randf_range(
		_min_interval_sec * scale,
		_max_interval_sec * scale
	)


func step(
	delta: float,
	active_shelf_count: int,
	has_fall_candidates: bool,
	modal_open: bool
) -> String:
	if not _enabled or _profile == PROFILE_OFF or _profile == PROFILE_CONTEMPLATIVE or modal_open or active_shelf_count <= 0 or delta <= 0.0:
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


func get_eligible_events(
	context: Dictionary,
	apply_anti_repeat: bool = true
) -> Array[String]:
	var eligible: Array[String] = []
	var events_enabled: bool = bool(context.get("events_enabled", _enabled))
	var modal_open: bool = bool(context.get("modal_open", false))
	if not _enabled or _profile == PROFILE_OFF or not events_enabled or modal_open:
		return eligible

	var sound_enabled: bool = bool(context.get("sound_enabled", true))
	var has_shelves: bool = false
	if context.has("has_shelves"):
		has_shelves = bool(context["has_shelves"])
	else:
		has_shelves = int(context.get("active_shelf_count", 0)) > 0
	var has_fall_candidates: bool = bool(context.get("has_fall_candidates", false))
	var has_nudge_candidate: bool = bool(context.get("has_nudge_candidate", false))

	for ev_type: String in ALL_EVENT_TYPES:
		if not _is_event_allowed_by_profile(ev_type):
			continue
		if get_type_cooldown_remaining(ev_type) > 0.0:
			continue
		if _is_event_allowed_by_context(
			ev_type,
			sound_enabled,
			has_shelves,
			has_fall_candidates,
			has_nudge_candidate
		):
			eligible.append(ev_type)

	if apply_anti_repeat and eligible.size() > 1 and not _last_event_type.is_empty():
		var prev_idx: int = eligible.find(_last_event_type)
		if prev_idx != -1:
			eligible.remove_at(prev_idx)

	return eligible


func step_contextual(delta: float, context: Dictionary) -> String:
	var events_enabled: bool = bool(context.get("events_enabled", _enabled))
	var modal_open: bool = bool(context.get("modal_open", false))
	if not _enabled or _profile == PROFILE_OFF or not events_enabled or modal_open or delta <= 0.0:
		return EVENT_NONE

	for ev_type: String in ALL_EVENT_TYPES:
		var rem: float = float(_type_cooldown_remaining.get(ev_type, 0.0))
		if rem > 0.0:
			_type_cooldown_remaining[ev_type] = maxf(rem - delta, 0.0)

	_cooldown_remaining -= delta
	if _cooldown_remaining > 0.0:
		return EVENT_NONE

	var eligible: Array[String] = get_eligible_events(context, true)
	if eligible.is_empty():
		_cooldown_remaining = 0.0
		return EVENT_NONE

	var chosen: String = _pick_weighted_event(eligible)
	_last_event_type = chosen
	_type_cooldown_remaining[chosen] = maxf(float(_type_cooldowns.get(chosen, 0.0)), 0.0)
	reset_timer()
	return chosen


func _is_event_allowed_by_context(
	ev_type: String,
	sound_enabled: bool,
	has_shelves: bool,
	has_fall_candidates: bool,
	has_nudge_candidate: bool
) -> bool:
	if ev_type == EVENT_LAMP_FLICKER:
		return true
	if ev_type == EVENT_DISTANT_SOUND:
		return sound_enabled
	if ev_type == EVENT_BOOK_NUDGE:
		return has_shelves and has_nudge_candidate
	if ev_type == EVENT_BOOK_FALL:
		return has_shelves and has_fall_candidates
	if ev_type == EVENT_SHELF_WATCHER:
		return has_shelves
	return false


func _get_interval_scale() -> float:
	if _profile == PROFILE_OFF:
		return 0.0
	if _profile == PROFILE_CONTEMPLATIVE:
		return CONTEMPLATIVE_INTERVAL_SCALE
	return 1.0


func _is_event_allowed_by_profile(ev_type: String) -> bool:
	if _profile == PROFILE_OFF:
		return false
	if _profile == PROFILE_CONTEMPLATIVE:
		return ev_type != EVENT_BOOK_FALL and ev_type != EVENT_SHELF_WATCHER
	return true


func _pick_weighted_event(eligible: Array[String]) -> String:
	if eligible.size() == 1:
		return eligible[0]

	var weights: Dictionary = (
		CONTEMPLATIVE_EVENT_WEIGHTS
		if _profile == PROFILE_CONTEMPLATIVE
		else _event_weights
	)
	var total_weight: float = 0.0
	for ev_type: String in eligible:
		total_weight += maxf(float(weights.get(ev_type, 0.1)), 0.001)

	var roll: float = _rng.randf() * total_weight
	var acc: float = 0.0
	for ev_type: String in eligible:
		acc += maxf(float(weights.get(ev_type, 0.1)), 0.001)
		if roll <= acc:
			return ev_type
	return eligible[eligible.size() - 1]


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