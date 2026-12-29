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
const PSYCH_DEFAULT_MIN_INTERVAL_SEC: float = 34.0
const PSYCH_DEFAULT_MAX_INTERVAL_SEC: float = 60.0
const PSYCH_EMPTY_ELIGIBLE_BACKOFF_SEC: float = 1.5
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

const MIN_HORROR_INTENSITY: int = 1
const MAX_HORROR_INTENSITY: int = 3
const DEFAULT_HORROR_INTENSITY: int = 2
const PSYCH_RECENT_WINDOW_SIZE: int = 8
const PSYCH_RNG_SEED_XOR: int = 0x5A3C9E17
const TENSION_DROP_BY_INTENSITY: Dictionary = {
	1: 0.25,
	2: 0.45,
	3: 0.68,
}

var _rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _psych_rng: RandomNumberGenerator = RandomNumberGenerator.new()
var _enabled: bool = true
var _min_interval_sec: float = DEFAULT_MIN_INTERVAL_SEC
var _max_interval_sec: float = DEFAULT_MAX_INTERVAL_SEC
var _cooldown_remaining: float = DEFAULT_MIN_INTERVAL_SEC
var _psych_cooldown_remaining: float = DEFAULT_MIN_INTERVAL_SEC
var _last_event_type: String = EVENT_NONE
var _type_cooldowns: Dictionary = {}
var _type_cooldown_remaining: Dictionary = {}
var _event_weights: Dictionary = {}
var _profile: String = PROFILE_LIMINAL

var _horror_intensity: int = DEFAULT_HORROR_INTENSITY
var _enabled_phobias: Dictionary = {}
var _tension: float = 0.0
var _psych_event_cooldowns: Dictionary = {}
var _expired_ids_scratch: Array[String] = []
var _recent_event_ids: Array[String] = []
var _last_psychological_event: Dictionary = {}
var _dread_state: ArchivalDreadState = ArchivalDreadState.new()


func _init(
	p_seed: int = DEFAULT_SEED,
	p_min_interval_sec: float = DEFAULT_MIN_INTERVAL_SEC,
	p_max_interval_sec: float = DEFAULT_MAX_INTERVAL_SEC,
	p_type_cooldowns: Dictionary = {}
) -> void:
	_rng.seed = p_seed
	_psych_rng.seed = p_seed ^ PSYCH_RNG_SEED_XOR
	_min_interval_sec = maxf(p_min_interval_sec, 0.1)
	_max_interval_sec = maxf(p_max_interval_sec, _min_interval_sec)

	_type_cooldowns = DEFAULT_TYPE_COOLDOWNS.duplicate(true)
	for raw_key: Variant in p_type_cooldowns.keys():
		var ev_type: String = str(raw_key).strip_edges()
		if ALL_EVENT_TYPES.has(ev_type):
			_type_cooldowns[ev_type] = maxf(float(p_type_cooldowns[raw_key]), 0.0)

	_event_weights = DEFAULT_EVENT_WEIGHTS.duplicate(true)
	_enabled_phobias = PsychologicalEventCatalog.get_default_enabled_phobias()
	reset_pacing_state()
	reset_timer()


func set_enabled(p_enabled: bool) -> void:
	_enabled = p_enabled
	if _enabled and _profile != PROFILE_OFF:
		if _cooldown_remaining <= 0.0:
			reset_timer()
		if _psych_cooldown_remaining <= 0.0:
			_reset_psych_timer()
	elif not _enabled:
		_dread_state.clear_all_mutations()
		_dread_state.end_window_title_anomaly()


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
		_psych_cooldown_remaining = 0.0
		_dread_state.clear_all_mutations()
		_dread_state.end_window_title_anomaly()
	else:
		reset_timer()
		_reset_psych_timer()


func get_time_until_next() -> float:
	return _cooldown_remaining


func get_psych_cooldown_remaining() -> float:
	return _psych_cooldown_remaining


func get_last_event_type() -> String:
	return _last_event_type


func get_rng() -> RandomNumberGenerator:
	return _rng


func pick_next_seed() -> int:
	return _rng.randi()


func randomize_seed() -> void:
	_rng.randomize()
	_psych_rng.randomize()
	reset_timer()
	_reset_psych_timer()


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
	_psych_event_cooldowns.clear()
	_expired_ids_scratch.clear()
	_recent_event_ids.clear()
	_tension = 0.0
	_last_psychological_event = {}
	_dread_state.reset_session()
	_reset_psych_timer()


func get_dread_state() -> ArchivalDreadState:
	return _dread_state


func get_dread_stage() -> int:
	return _dread_state.get_stage()


func is_dread_enabled() -> bool:
	return _enabled and _profile != PROFILE_OFF


func step_dread(delta: float, modal_open: bool = false) -> int:
	if not is_dread_enabled() or modal_open:
		return _dread_state.get_stage()
	return _dread_state.advance_session(delta, true)


func record_dread_book_opened(
	book_id: String,
	book_title: String,
	is_apocrypha: bool
) -> void:
	if not is_dread_enabled():
		return
	_dread_state.record_book_opened(book_id, book_title, is_apocrypha)


func get_dread_debug_snapshot() -> Dictionary:
	var snap: Dictionary = _dread_state.get_debug_snapshot()
	snap["dread_enabled"] = is_dread_enabled()
	snap["profile"] = _profile
	return snap


func set_horror_intensity(level: int) -> void:
	_horror_intensity = clampi(level, MIN_HORROR_INTENSITY, MAX_HORROR_INTENSITY)


func get_horror_intensity() -> int:
	return _horror_intensity


func set_enabled_phobias(phobias: Dictionary) -> void:
	var sanitized: Dictionary = PsychologicalEventCatalog.get_default_enabled_phobias()
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		if phobias.has(phobia_id):
			sanitized[phobia_id] = bool(phobias[phobia_id])
	_enabled_phobias = sanitized


func get_enabled_phobias() -> Dictionary:
	return _enabled_phobias.duplicate(true)


func set_phobia_enabled(phobia_id: String, enabled: bool) -> void:
	var clean_id: String = phobia_id.strip_edges().to_lower()
	if not PsychologicalEventCatalog.ALL_PHOBIAS.has(clean_id):
		return
	_enabled_phobias[clean_id] = enabled


func is_phobia_enabled(phobia_id: String) -> bool:
	var clean_id: String = phobia_id.strip_edges().to_lower()
	if not PsychologicalEventCatalog.ALL_PHOBIAS.has(clean_id):
		return false
	return bool(_enabled_phobias.get(clean_id, true))


func get_tension() -> float:
	return _tension


func set_tension(value: float) -> void:
	if is_nan(value) or is_inf(value):
		_tension = 0.0
		return
	_tension = clampf(value, 0.0, 1.0)


func get_last_psychological_event() -> Dictionary:
	return _last_psychological_event.duplicate(true)


func _get_eligible_psychological_events_readonly(context: Dictionary) -> Array[Dictionary]:
	var eligible: Array[Dictionary] = []
	var events_enabled: bool = bool(context.get("events_enabled", _enabled))
	var modal_open: bool = bool(context.get("modal_open", false))
	if not _enabled or _profile == PROFILE_OFF or not events_enabled or modal_open:
		return eligible

	var effective_intensity: int = _get_effective_horror_intensity()
	var all_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events_readonly()
	var non_recent: Array[Dictionary] = []

	for event_def: Dictionary in all_events:
		var ev_id: String = str(event_def.get("id", ""))
		if float(_psych_event_cooldowns.get(ev_id, 0.0)) > 0.0:
			continue
		if not PsychologicalEventCatalog.is_event_eligible(
			event_def,
			context,
			effective_intensity,
			_enabled_phobias
		):
			continue
		eligible.append(event_def)
		if not _recent_event_ids.has(ev_id):
			non_recent.append(event_def)

	if not non_recent.is_empty():
		return non_recent
	return eligible


func get_eligible_psychological_events(context: Dictionary) -> Array[Dictionary]:
	var readonly_events: Array[Dictionary] = _get_eligible_psychological_events_readonly(context)
	var copy: Array[Dictionary] = []
	for event_def: Dictionary in readonly_events:
		copy.append(event_def.duplicate(true))
	return copy


func step_psychological(delta: float, context: Dictionary) -> Dictionary:
	var events_enabled: bool = bool(context.get("events_enabled", _enabled))
	var modal_open: bool = bool(context.get("modal_open", false))
	if not _enabled or _profile == PROFILE_OFF or not events_enabled or modal_open or delta <= 0.0:
		return {}

	if not _psych_event_cooldowns.is_empty():
		_expired_ids_scratch.clear()
		for raw_id: Variant in _psych_event_cooldowns:
			var ev_id: String = str(raw_id)
			var rem: float = float(_psych_event_cooldowns[ev_id]) - delta
			if rem <= 0.0:
				_expired_ids_scratch.append(ev_id)
			else:
				_psych_event_cooldowns[ev_id] = rem
		for exp_id: String in _expired_ids_scratch:
			_psych_event_cooldowns.erase(exp_id)

	_advance_tension(delta, context)

	_psych_cooldown_remaining -= delta
	if _psych_cooldown_remaining > 0.0:
		return {}

	var eligible: Array[Dictionary] = _get_eligible_psychological_events_readonly(context)
	if eligible.is_empty():
		_psych_cooldown_remaining = PSYCH_EMPTY_ELIGIBLE_BACKOFF_SEC
		return {}

	var chosen: Dictionary = _pick_weighted_psychological_event(eligible)
	return _commit_psychological_event(chosen)


func force_pick_psychological_event(
	context: Dictionary,
	phobia_filter: String = ""
) -> Dictionary:
	var eligible: Array[Dictionary] = _get_eligible_psychological_events_readonly(context)
	if eligible.is_empty():
		return {}

	var clean_filter: String = phobia_filter.strip_edges().to_lower()
	if not clean_filter.is_empty():
		var filtered: Array[Dictionary] = []
		for event_def: Dictionary in eligible:
			if str(event_def.get("phobia", "")) == clean_filter:
				filtered.append(event_def)
		if filtered.is_empty():
			return {}
		eligible = filtered

	var chosen: Dictionary = _pick_weighted_psychological_event(eligible)
	return _commit_psychological_event(chosen)


func _get_effective_horror_intensity() -> int:
	if _profile == PROFILE_OFF:
		return 0
	if _profile == PROFILE_CONTEMPLATIVE:
		return 1
	return clampi(_horror_intensity, MIN_HORROR_INTENSITY, MAX_HORROR_INTENSITY)


func _reset_psych_timer() -> void:
	if _profile == PROFILE_OFF:
		_psych_cooldown_remaining = 0.0
		return
	var psych_min: float = _min_interval_sec
	var psych_max: float = _max_interval_sec
	if (
		is_equal_approx(_min_interval_sec, DEFAULT_MIN_INTERVAL_SEC)
		and is_equal_approx(_max_interval_sec, DEFAULT_MAX_INTERVAL_SEC)
	):
		psych_min = PSYCH_DEFAULT_MIN_INTERVAL_SEC
		psych_max = PSYCH_DEFAULT_MAX_INTERVAL_SEC
	var scale: float = _get_interval_scale()
	var tension_speedup: float = lerpf(1.0, 0.72, clampf(_tension, 0.0, 1.0))
	_psych_cooldown_remaining = _psych_rng.randf_range(
		psych_min * scale * tension_speedup,
		psych_max * scale * tension_speedup
	)


func _advance_tension(delta: float, context: Dictionary) -> void:
	var effective_intensity: int = _get_effective_horror_intensity()
	var rate: float = 0.008 + float(maxi(effective_intensity - 1, 0)) * 0.004
	if _profile == PROFILE_CONTEMPLATIVE:
		rate *= 0.55

	var lamp_off: bool = bool(context.get("lamp_off", false))
	if not lamp_off and context.has("lamp_on"):
		lamp_off = not bool(context["lamp_on"])
	if lamp_off:
		rate += 0.014

	if float(context.get("idle_sec", 0.0)) > 8.0:
		rate += 0.009
	if bool(context.get("taygeta_active", false)):
		rate += 0.006
	if bool(context.get("zooming", false)):
		rate += 0.008

	_tension = clampf(_tension + rate * delta, 0.0, 1.0)


func _pick_weighted_psychological_event(eligible: Array[Dictionary]) -> Dictionary:
	if eligible.size() == 1:
		return eligible[0]

	var total_weight: float = 0.0
	var weights: Array[float] = []
	for event_def: Dictionary in eligible:
		var base_w: float = maxf(float(event_def.get("weight", 0.5)), 0.01)
		var ev_int: int = int(event_def.get("intensity", 1))
		var tension_affinity: float = 1.0
		if ev_int == 3:
			tension_affinity = lerpf(0.35, 1.55, _tension)
		elif ev_int == 2:
			tension_affinity = lerpf(0.75, 1.20, _tension)
		else:
			tension_affinity = lerpf(1.25, 0.70, _tension)
		var w: float = maxf(base_w * tension_affinity, 0.01)
		weights.append(w)
		total_weight += w

	var roll: float = _psych_rng.randf() * total_weight
	var acc: float = 0.0
	for idx: int in range(eligible.size()):
		acc += weights[idx]
		if roll <= acc:
			return eligible[idx]
	return eligible[eligible.size() - 1]


func _commit_psychological_event(chosen: Dictionary) -> Dictionary:
	var ev_id: String = str(chosen.get("id", ""))
	var ev_int: int = clampi(int(chosen.get("intensity", 1)), MIN_HORROR_INTENSITY, MAX_HORROR_INTENSITY)
	var cd_sec: float = maxf(float(chosen.get("cooldown_sec", 45.0)), 0.0)
	var tension_at_trigger: float = _tension

	if not ev_id.is_empty():
		_psych_event_cooldowns[ev_id] = cd_sec
		_recent_event_ids.append(ev_id)
		while _recent_event_ids.size() > PSYCH_RECENT_WINDOW_SIZE:
			_recent_event_ids.remove_at(0)

	var drop: float = float(TENSION_DROP_BY_INTENSITY.get(ev_int, 0.35))
	_tension = clampf(_tension - drop, 0.0, 1.0)
	_reset_psych_timer()

	var enriched: Dictionary = chosen.duplicate(true)
	enriched["seed"] = _psych_rng.randi()
	enriched["tension_at_trigger"] = tension_at_trigger
	enriched["effective_intensity"] = _get_effective_horror_intensity()
	_last_psychological_event = enriched.duplicate(true)
	return enriched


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