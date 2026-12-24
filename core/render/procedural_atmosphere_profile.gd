class_name ProceduralAtmosphereProfile
extends RefCounted

const JITTER_MAX_DEPTH_OFFSET: float = 0.012
const JITTER_MIN_HEIGHT_SCALE: float = 0.95
const JITTER_MAX_HEIGHT_SCALE: float = 1.05
const JITTER_MAX_TILT_DEG: float = 2.2

const THUD_MIN_THICKNESS: float = 0.5
const THUD_MAX_THICKNESS: float = 3.0
const THUD_THIN_FREQ_HZ: float = 145.0
const THUD_THICK_FREQ_HZ: float = 62.0
const THUD_THIN_DECAY_SEC: float = 0.085
const THUD_THICK_DECAY_SEC: float = 0.24
const THUD_THIN_LOWPASS_HZ: float = 980.0
const THUD_THICK_LOWPASS_HZ: float = 320.0
const THUD_THIN_GAIN_SCALE: float = 0.62
const THUD_THICK_GAIN_SCALE: float = 0.96

const FOLEY_ACTION_ATTACH: String = "attach"
const FOLEY_ACTION_DETACH: String = "detach"


static func compute_shelf_book_jitter(
	book_key: String,
	allow_tilt: bool = false
) -> Dictionary:
	var clean_key: String = book_key.strip_edges()
	var depth_unit: float = _hash_unit(clean_key, "depth")
	var height_unit: float = _hash_unit(clean_key, "height")

	var depth_offset: float = clampf(
		lerpf(-JITTER_MAX_DEPTH_OFFSET, JITTER_MAX_DEPTH_OFFSET, depth_unit),
		-JITTER_MAX_DEPTH_OFFSET,
		JITTER_MAX_DEPTH_OFFSET
	)
	var height_scale: float = clampf(
		lerpf(JITTER_MIN_HEIGHT_SCALE, JITTER_MAX_HEIGHT_SCALE, height_unit),
		JITTER_MIN_HEIGHT_SCALE,
		JITTER_MAX_HEIGHT_SCALE
	)

	var tilt_deg: float = 0.0
	if allow_tilt:
		var tilt_unit: float = _hash_unit(clean_key, "tilt")
		tilt_deg = clampf(
			lerpf(-JITTER_MAX_TILT_DEG, JITTER_MAX_TILT_DEG, tilt_unit),
			-JITTER_MAX_TILT_DEG,
			JITTER_MAX_TILT_DEG
		)

	return {
		"depth_offset": depth_offset,
		"height_scale": height_scale,
		"tilt_deg": tilt_deg,
	}


static func compute_book_thud_profile(thickness_factor: float) -> Dictionary:
	var clamped: float = clampf(thickness_factor, THUD_MIN_THICKNESS, THUD_MAX_THICKNESS)
	var t: float = (clamped - THUD_MIN_THICKNESS) / (THUD_MAX_THICKNESS - THUD_MIN_THICKNESS)
	return {
		"base_freq_hz": lerpf(THUD_THIN_FREQ_HZ, THUD_THICK_FREQ_HZ, t),
		"decay_sec": lerpf(THUD_THIN_DECAY_SEC, THUD_THICK_DECAY_SEC, t),
		"lowpass_hz": lerpf(THUD_THIN_LOWPASS_HZ, THUD_THICK_LOWPASS_HZ, t),
		"gain_scale": lerpf(THUD_THIN_GAIN_SCALE, THUD_THICK_GAIN_SCALE, t),
	}


static func compute_postit_foley_profile(action: String) -> Dictionary:
	var clean: String = action.strip_edges().to_lower()
	if clean == FOLEY_ACTION_DETACH:
		return {
			"duration_sec": 0.115,
			"band_center_hz": 2650.0,
			"gain_scale": 0.56,
			"pitch_sweep": 0.38,
		}
	return {
		"duration_sec": 0.075,
		"band_center_hz": 1450.0,
		"gain_scale": 0.42,
		"pitch_sweep": -0.22,
	}


static func _hash_unit(key: String, salt: String) -> float:
	var h: int = _stable_hash_fnv1a(key + "|" + salt)
	return float(posmod(h, 100000)) / 99999.0


static func _stable_hash_fnv1a(text: String) -> int:
	var h: int = 2166136261
	for idx: int in range(text.length()):
		h = ((h ^ text.unicode_at(idx)) * 16777619) & 0x7FFFFFFF
	return h