class_name AtmosphereEventFx
extends RefCounted

const SOUND_SUBTYPE_PAGE_RUSTLE: String = "page_rustle"
const SOUND_SUBTYPE_DISTANT_STEPS: String = "distant_steps"
const VALID_SOUND_SUBTYPES: Array[String] = [
	SOUND_SUBTYPE_PAGE_RUSTLE,
	SOUND_SUBTYPE_DISTANT_STEPS,
]

const FLICKER_MIN_FACTOR: float = 0.35
const FLICKER_MAX_FACTOR: float = 1.0
const FLICKER_MIN_DURATION_SEC: float = 0.6
const FLICKER_MAX_DURATION_SEC: float = 1.4

const DEFAULT_NUDGE_MAX_DOT: float = 0.25

const SOUND_PAN_LIMIT: float = 0.85
const SOUND_VOLUME_MIN: float = 0.25
const SOUND_VOLUME_MAX: float = 0.55
const DISTANT_STEPS_MIN_COUNT: int = 2
const DISTANT_STEPS_MAX_COUNT: int = 5
const DEFAULT_FALLBACK_SEED: int = 1337


static func pick_lamp_flicker_duration(rng: RandomNumberGenerator = null) -> float:
	var active_rng: RandomNumberGenerator = rng
	if active_rng == null:
		active_rng = RandomNumberGenerator.new()
		active_rng.seed = DEFAULT_FALLBACK_SEED
	return active_rng.randf_range(FLICKER_MIN_DURATION_SEC, FLICKER_MAX_DURATION_SEC)


static func sample_lamp_flicker(
	elapsed: float,
	duration: float,
	seed_val: int
) -> float:
	if duration <= 0.0 or elapsed <= 0.0 or elapsed >= duration:
		return FLICKER_MAX_FACTOR

	var t: float = clampf(elapsed / duration, 0.0, 1.0)
	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = seed_val

	# Dois pulsos principais bem separados garantem >= 2 quedas curtas perceptíveis (< 0.75)
	var c1: float = rng.randf_range(0.16, 0.34)
	var w1: float = rng.randf_range(0.045, 0.075)
	var d1: float = rng.randf_range(0.36, 0.54)

	var c2: float = rng.randf_range(0.56, 0.78)
	var w2: float = rng.randf_range(0.050, 0.085)
	var d2: float = rng.randf_range(0.38, 0.58)

	# Micro-instabilidade intermediária sutil
	var c3: float = rng.randf_range(0.39, 0.51)
	var w3: float = rng.randf_range(0.025, 0.045)
	var d3: float = rng.randf_range(0.08, 0.18)

	var phase: float = rng.randf_range(0.0, TAU)

	var g1: float = exp(-pow((t - c1) / w1, 2.0)) * d1
	var g2: float = exp(-pow((t - c2) / w2, 2.0)) * d2
	var g3: float = exp(-pow((t - c3) / w3, 2.0)) * d3

	var edge_env: float = smoothstep(0.0, 0.05, t) * (1.0 - smoothstep(0.95, 1.0, t))
	var tremor: float = sin(t * 37.0 + phase) * 0.03 * sin(PI * t)

	var raw_factor: float = 1.0 - edge_env * (g1 + g2 + g3) + tremor
	return clampf(raw_factor, FLICKER_MIN_FACTOR, FLICKER_MAX_FACTOR)


static func pick_out_of_view_book(
	candidates: Array[Dictionary],
	camera_pos: Vector3,
	camera_forward: Vector3,
	excluded_book_key: String,
	max_dot: float = DEFAULT_NUDGE_MAX_DOT,
	rng: RandomNumberGenerator = null
) -> Dictionary:
	if candidates.is_empty() or camera_forward.is_zero_approx():
		return {}

	var forward_norm: Vector3 = camera_forward.normalized()
	var clean_excluded: String = excluded_book_key.strip_edges()
	var eligible: Array[Dictionary] = []

	for candidate: Dictionary in candidates:
		if not candidate.has("key") or not candidate.has("world_pos"):
			continue
		var key_str: String = str(candidate.get("key", "")).strip_edges()
		if key_str.is_empty():
			continue
		if not clean_excluded.is_empty() and key_str == clean_excluded:
			continue

		var pos_var: Variant = candidate.get("world_pos", null)
		if not (pos_var is Vector3):
			continue
		var world_pos: Vector3 = pos_var as Vector3
		var to_book: Vector3 = world_pos - camera_pos
		if to_book.is_zero_approx():
			continue

		var alignment: float = forward_norm.dot(to_book.normalized())
		if alignment > max_dot:
			continue

		eligible.append(candidate)

	if eligible.is_empty():
		return {}

	if rng != null:
		var picked_idx: int = rng.randi_range(0, eligible.size() - 1)
		return eligible[picked_idx].duplicate(true)

	return eligible[0].duplicate(true)


static func pick_distant_sound_cue(rng: RandomNumberGenerator = null) -> Dictionary:
	var active_rng: RandomNumberGenerator = rng
	if active_rng == null:
		active_rng = RandomNumberGenerator.new()
		active_rng.seed = DEFAULT_FALLBACK_SEED

	var subtype_idx: int = active_rng.randi_range(0, VALID_SOUND_SUBTYPES.size() - 1)
	var subtype: String = VALID_SOUND_SUBTYPES[subtype_idx]
	var pan: float = clampf(
		active_rng.randf_range(-SOUND_PAN_LIMIT, SOUND_PAN_LIMIT),
		-SOUND_PAN_LIMIT,
		SOUND_PAN_LIMIT
	)
	var volume_scale: float = clampf(
		active_rng.randf_range(SOUND_VOLUME_MIN, SOUND_VOLUME_MAX),
		SOUND_VOLUME_MIN,
		SOUND_VOLUME_MAX
	)
	var step_count: int = 0
	if subtype == SOUND_SUBTYPE_DISTANT_STEPS:
		step_count = active_rng.randi_range(DISTANT_STEPS_MIN_COUNT, DISTANT_STEPS_MAX_COUNT)

	return {
		"subtype": subtype,
		"pan": pan,
		"volume_scale": volume_scale,
		"step_count": step_count,
	}