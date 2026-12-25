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

const THUD_MATERIAL_LEATHER: String = "leather"
const THUD_MATERIAL_LINEN: String = "linen"
const THUD_MATERIAL_MATTE_BOARD: String = "matte_board"

const MOOD_CALM: String = "calm"
const MOOD_RAINY: String = "rainy"
const MOOD_LIMINAL: String = "liminal"
const DEFAULT_MOOD: String = MOOD_LIMINAL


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


static func normalize_thud_material_style(material_style: String) -> String:
	var clean: String = material_style.strip_edges().to_lower()
	if clean == THUD_MATERIAL_LINEN or clean == THUD_MATERIAL_MATTE_BOARD:
		return clean
	return THUD_MATERIAL_LEATHER


static func compute_book_thud_material_profile(
	thickness_factor: float,
	material_style: String = THUD_MATERIAL_LEATHER
) -> Dictionary:
	var base: Dictionary = compute_book_thud_profile(thickness_factor)
	var style: String = normalize_thud_material_style(material_style)
	var base_freq: float = float(base["base_freq_hz"])
	var base_decay: float = float(base["decay_sec"])
	var base_lp: float = float(base["lowpass_hz"])
	var base_gain: float = float(base["gain_scale"])

	if style == THUD_MATERIAL_LINEN:
		return {
			"material_style": style,
			"base_freq_hz": base_freq * 1.03,
			"decay_sec": base_decay * 0.94,
			"lowpass_hz": base_lp * 0.72,
			"gain_scale": clampf(base_gain * 0.88, 0.05, 0.98),
			"body_mix": 0.54,
			"noise_mix": 0.44,
			"friction_hz": 1750.0,
			"friction_mix": 0.26,
			"harmonic_ratio": 1.0,
			"harmonic_mix": 0.06,
		}
	if style == THUD_MATERIAL_MATTE_BOARD:
		return {
			"material_style": style,
			"base_freq_hz": base_freq * 1.26,
			"decay_sec": base_decay * 0.70,
			"lowpass_hz": base_lp * 1.42,
			"gain_scale": clampf(base_gain * 0.92, 0.05, 0.98),
			"body_mix": 0.50,
			"noise_mix": 0.56,
			"friction_hz": 2650.0,
			"friction_mix": 0.16,
			"harmonic_ratio": 2.15,
			"harmonic_mix": 0.24,
		}
	return {
		"material_style": style,
		"base_freq_hz": base_freq * 0.88,
		"decay_sec": base_decay * 1.15,
		"lowpass_hz": base_lp * 0.86,
		"gain_scale": clampf(base_gain, 0.05, 0.98),
		"body_mix": 0.76,
		"noise_mix": 0.32,
		"friction_hz": 620.0,
		"friction_mix": 0.08,
		"harmonic_ratio": 0.5,
		"harmonic_mix": 0.22,
	}


static func normalize_mood_id(mood_id: String) -> String:
	var clean: String = mood_id.strip_edges().to_lower()
	if clean == MOOD_CALM or clean == MOOD_RAINY or clean == MOOD_LIMINAL:
		return clean
	return DEFAULT_MOOD


static func get_available_moods() -> Array[String]:
	var moods: Array[String] = [
		MOOD_CALM,
		MOOD_RAINY,
		MOOD_LIMINAL,
	]
	return moods


static func get_mood_profile(mood_id: String) -> Dictionary:
	var normalized: String = normalize_mood_id(mood_id)
	if normalized == MOOD_CALM:
		return {
			"mood_id": MOOD_CALM,
			"display_name": "Sereno",
			"rain_intensity": 0.0,
			"fog_density_scale": 0.84,
			"ambient_energy_scale": 1.12,
			"vignette_tint": Color(0.024, 0.020, 0.015, 1.0),
			"vignette_scale": 0.82,
			"event_interval_scale": 1.45,
		}
	if normalized == MOOD_RAINY:
		return {
			"mood_id": MOOD_RAINY,
			"display_name": "Chuva Distante",
			"rain_intensity": 0.72,
			"fog_density_scale": 1.18,
			"ambient_energy_scale": 0.94,
			"vignette_tint": Color(0.014, 0.018, 0.026, 1.0),
			"vignette_scale": 0.96,
			"event_interval_scale": 1.15,
		}
	return {
		"mood_id": MOOD_LIMINAL,
		"display_name": "Liminal",
		"rain_intensity": 0.15,
		"fog_density_scale": 1.0,
		"ambient_energy_scale": 1.0,
		"vignette_tint": Color(0.020, 0.018, 0.015, 1.0),
		"vignette_scale": 1.06,
		"event_interval_scale": 1.0,
	}


static func _hash_unit(key: String, salt: String) -> float:
	var h: int = _stable_hash_fnv1a(key + "|" + salt)
	return float(posmod(h, 100000)) / 99999.0


static func _stable_hash_fnv1a(text: String) -> int:
	var h: int = 2166136261
	for idx: int in range(text.length()):
		h = ((h ^ text.unicode_at(idx)) * 16777619) & 0x7FFFFFFF
	return h