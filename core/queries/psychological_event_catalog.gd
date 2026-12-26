class_name PsychologicalEventCatalog
extends RefCounted

const PHOBIA_NYCTOPHOBIA: String = "nyctophobia"
const PHOBIA_SCOPOPHOBIA: String = "scopophobia"
const PHOBIA_MEGALOPHOBIA: String = "megalophobia"
const PHOBIA_AUTOMATONOPHOBIA: String = "automatonophobia"
const PHOBIA_PHONOPHOBIA: String = "phonophobia"
const PHOBIA_CLAUSTROPHOBIA: String = "claustrophobia"
const PHOBIA_COGNITIVE_DISSONANCE: String = "cognitive_dissonance"
const PHOBIA_CHRONOPHOBIA: String = "chronophobia"

const ALL_PHOBIAS: Array[String] = [
	PHOBIA_NYCTOPHOBIA,
	PHOBIA_SCOPOPHOBIA,
	PHOBIA_MEGALOPHOBIA,
	PHOBIA_AUTOMATONOPHOBIA,
	PHOBIA_PHONOPHOBIA,
	PHOBIA_CLAUSTROPHOBIA,
	PHOBIA_COGNITIVE_DISSONANCE,
	PHOBIA_CHRONOPHOBIA,
]

const PHOBIA_LABELS: Dictionary = {
	PHOBIA_NYCTOPHOBIA: "Nictofobia (Escuro & Luz)",
	PHOBIA_SCOPOPHOBIA: "Escopofobia (Presença & Observação)",
	PHOBIA_MEGALOPHOBIA: "Megalofobia (Escala & Abismo)",
	PHOBIA_AUTOMATONOPHOBIA: "Automatonofobia (Objetos Vivos)",
	PHOBIA_PHONOPHOBIA: "Fonofobia (Som Espacial 3D)",
	PHOBIA_CLAUSTROPHOBIA: "Claustrofobia (Espaço Sufocante)",
	PHOBIA_COGNITIVE_DISSONANCE: "Dissonância Cognitiva (Memória & HUD)",
	PHOBIA_CHRONOPHOBIA: "Cronofobia (Tempo & Percepção)",
}

const VALID_CHANNELS: Array[String] = [
	"lamp",
	"watcher",
	"shelf",
	"desk",
	"audio",
	"environment",
	"camera",
	"hud",
	"dust",
	"taygeta",
]

const EXPECTED_EVENT_COUNT: int = 72

static var _cached_events: Array[Dictionary] = []
static var _cached_by_id: Dictionary = {}


static func get_all_phobias() -> Array[String]:
	var result: Array[String] = []
	for phobia_id: String in ALL_PHOBIAS:
		result.append(phobia_id)
	return result


static func get_phobia_label(phobia_id: String) -> String:
	var clean_id: String = phobia_id.strip_edges().to_lower()
	return str(PHOBIA_LABELS.get(clean_id, ""))


static func get_default_enabled_phobias() -> Dictionary:
	var map: Dictionary = {}
	for phobia_id: String in ALL_PHOBIAS:
		map[phobia_id] = true
	return map


static func get_all_events() -> Array[Dictionary]:
	_ensure_catalog()
	var copy: Array[Dictionary] = []
	for event_def: Dictionary in _cached_events:
		copy.append(event_def.duplicate(true))
	return copy


static func get_event_by_id(event_id: String) -> Dictionary:
	_ensure_catalog()
	var clean_id: String = event_id.strip_edges()
	if not _cached_by_id.has(clean_id):
		return {}
	return (_cached_by_id[clean_id] as Dictionary).duplicate(true)


static func get_events_by_phobia(phobia_id: String) -> Array[Dictionary]:
	_ensure_catalog()
	var clean_phobia: String = phobia_id.strip_edges().to_lower()
	var result: Array[Dictionary] = []
	if not ALL_PHOBIAS.has(clean_phobia):
		return result
	for event_def: Dictionary in _cached_events:
		if str(event_def.get("phobia", "")) == clean_phobia:
			result.append(event_def.duplicate(true))
	return result


static func get_event_count() -> int:
	_ensure_catalog()
	return _cached_events.size()


static func is_event_eligible(
	event_def: Dictionary,
	context: Dictionary,
	max_intensity: int,
	enabled_phobias: Dictionary
) -> bool:
	if event_def.is_empty():
		return false
	if max_intensity <= 0:
		return false

	var phobia_id: String = str(event_def.get("phobia", "")).strip_edges().to_lower()
	if not ALL_PHOBIAS.has(phobia_id):
		return false
	if not bool(enabled_phobias.get(phobia_id, true)):
		return false

	var intensity: int = int(event_def.get("intensity", 0))
	if intensity < 1 or intensity > 3 or intensity > max_intensity:
		return false

	var channel: String = str(event_def.get("channel", "")).strip_edges().to_lower()
	if not VALID_CHANNELS.has(channel):
		return false

	if bool(context.get("modal_open", false)):
		return false
	if context.has("events_enabled") and not bool(context["events_enabled"]):
		return false

	var sound_enabled: bool = bool(context.get("sound_enabled", true))
	if channel == "audio" and not sound_enabled:
		return false

	var requires_var: Variant = event_def.get("requires", {})
	if not (requires_var is Dictionary):
		return false
	var req: Dictionary = requires_var as Dictionary
	if req.is_empty():
		return true

	# Determina estado consistente de lamp_on / lamp_off
	var lamp_on: bool = true
	if context.has("lamp_on"):
		lamp_on = bool(context["lamp_on"])
	elif context.has("lamp_off"):
		lamp_on = not bool(context["lamp_off"])
	var lamp_off: bool = bool(context["lamp_off"]) if context.has("lamp_off") else (not lamp_on)

	var has_shelves: bool = (
		bool(context["has_shelves"])
		if context.has("has_shelves")
		else int(context.get("active_shelf_count", 0)) > 0
	)
	var has_fall_candidate: bool = (
		bool(context["has_fall_candidate"])
		if context.has("has_fall_candidate")
		else bool(context.get("has_fall_candidates", false))
	)
	var has_nudge_candidate: bool = bool(context.get("has_nudge_candidate", false))
	var taygeta_active: bool = bool(context.get("taygeta_active", false))
	var zooming: bool = bool(context.get("zooming", false))
	var desk_book_open: bool = bool(context.get("desk_book_open", false))
	var has_postits: bool = bool(context.get("has_postits", false))
	var walking: bool = bool(context.get("walking", false))
	var idle_sec: float = float(context.get("idle_sec", 0.0))

	for raw_key: Variant in req.keys():
		var key: String = str(raw_key)
		var expected: Variant = req[raw_key]
		if key == "lamp_on":
			if bool(expected) and not lamp_on:
				return false
			if not bool(expected) and lamp_on:
				return false
		elif key == "lamp_off":
			if bool(expected) and not lamp_off:
				return false
			if not bool(expected) and lamp_off:
				return false
		elif key == "has_shelves":
			if bool(expected) and not has_shelves:
				return false
			if not bool(expected) and has_shelves:
				return false
		elif key == "has_fall_candidate":
			if bool(expected) and not has_fall_candidate:
				return false
			if not bool(expected) and has_fall_candidate:
				return false
		elif key == "has_nudge_candidate":
			if bool(expected) and not has_nudge_candidate:
				return false
			if not bool(expected) and has_nudge_candidate:
				return false
		elif key == "taygeta_active":
			if bool(expected) and not taygeta_active:
				return false
			if not bool(expected) and taygeta_active:
				return false
		elif key == "zooming":
			if bool(expected) and not zooming:
				return false
			if not bool(expected) and zooming:
				return false
		elif key == "desk_book_open":
			if bool(expected) and not desk_book_open:
				return false
			if not bool(expected) and desk_book_open:
				return false
		elif key == "has_postits":
			if bool(expected) and not has_postits:
				return false
			if not bool(expected) and has_postits:
				return false
		elif key == "walking":
			if bool(expected) and not walking:
				return false
			if not bool(expected) and walking:
				return false
		elif key == "sound_enabled":
			if bool(expected) and not sound_enabled:
				return false
			if not bool(expected) and sound_enabled:
				return false
		elif key == "min_idle_sec":
			var min_idle: float = float(expected)
			if is_nan(idle_sec) or is_inf(idle_sec) or idle_sec < min_idle:
				return false

	return true


static func _make_event(
	p_id: String,
	p_phobia: String,
	p_intensity: int,
	p_channel: String,
	p_cooldown_sec: float,
	p_weight: float,
	p_requires: Dictionary,
	p_params: Dictionary
) -> Dictionary:
	return {
		"id": p_id,
		"phobia": p_phobia,
		"intensity": p_intensity,
		"channel": p_channel,
		"cooldown_sec": p_cooldown_sec,
		"weight": p_weight,
		"requires": p_requires.duplicate(true),
		"params": p_params.duplicate(true),
	}


static func _register(event_def: Dictionary) -> void:
	_cached_events.append(event_def)
	_cached_by_id[str(event_def["id"])] = event_def


static func _ensure_catalog() -> void:
	if _cached_events.size() == EXPECTED_EVENT_COUNT:
		return
	_cached_events.clear()
	_cached_by_id.clear()

	# 1. NYCTOPHOBIA (9 eventos: 3x int 1, 3x int 2, 3x int 3)
	_register(_make_event("nycto_filament_sigh", PHOBIA_NYCTOPHOBIA, 1, "lamp", 50.0, 1.15, {"lamp_on": true}, {
		"sfx_cue": "", "overlay_effect": "", "duration_sec": 0.9, "magnitude": 0.35, "legacy_type": "lamp_flicker",
	}))
	_register(_make_event("nycto_amber_chill_shift", PHOBIA_NYCTOPHOBIA, 1, "lamp", 65.0, 0.95, {"lamp_on": true}, {
		"sfx_cue": "", "overlay_effect": "cold_flash", "duration_sec": 1.6, "magnitude": 0.32,
	}))
	_register(_make_event("nycto_outer_dark_creep", PHOBIA_NYCTOPHOBIA, 1, "environment", 60.0, 1.0, {"lamp_off": true}, {
		"sfx_cue": "eerie_exhale", "overlay_effect": "vignette_pulse", "duration_sec": 2.2, "magnitude": 0.40,
	}))
	_register(_make_event("nycto_lamp_stutter_crackle", PHOBIA_NYCTOPHOBIA, 2, "lamp", 75.0, 1.05, {"lamp_on": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "vignette_pulse", "duration_sec": 1.4, "magnitude": 0.58, "legacy_type": "lamp_flicker",
	}))
	_register(_make_event("nycto_shadow_bloom_corner", PHOBIA_NYCTOPHOBIA, 2, "environment", 85.0, 0.90, {"lamp_off": true}, {
		"sfx_cue": "abyss_infrasound", "overlay_effect": "tunnel_squeeze", "duration_sec": 2.6, "magnitude": 0.55,
	}))
	_register(_make_event("nycto_cold_halo_flash", PHOBIA_NYCTOPHOBIA, 2, "lamp", 90.0, 0.85, {"lamp_on": true}, {
		"sfx_cue": "water_drop", "overlay_effect": "cold_flash", "duration_sec": 1.2, "magnitude": 0.52,
	}))
	_register(_make_event("nycto_blackout_blink", PHOBIA_NYCTOPHOBIA, 3, "lamp", 130.0, 0.82, {"lamp_on": true}, {
		"sfx_cue": "eerie_exhale", "overlay_effect": "vignette_pulse", "duration_sec": 2.1, "magnitude": 0.82,
	}))
	_register(_make_event("nycto_unlit_switch_click", PHOBIA_NYCTOPHOBIA, 3, "lamp", 125.0, 0.80, {"lamp_off": true}, {
		"sfx_cue": "triple_knock", "overlay_effect": "cold_flash", "duration_sec": 1.4, "magnitude": 0.78,
	}))
	_register(_make_event("nycto_abyss_swallow", PHOBIA_NYCTOPHOBIA, 3, "environment", 160.0, 0.70, {"lamp_off": true, "min_idle_sec": 6.0}, {
		"sfx_cue": "heartbeat", "overlay_effect": "tunnel_squeeze", "duration_sec": 3.2, "magnitude": 0.85,
	}))

	# 2. SCOPOPHOBIA (9 eventos: 3x int 1, 3x int 2, 3x int 3)
	_register(_make_event("scopo_peripheral_glimpse", PHOBIA_SCOPOPHOBIA, 1, "watcher", 70.0, 1.05, {"has_shelves": true}, {
		"sfx_cue": "", "overlay_effect": "peripheral_tremor", "duration_sec": 1.5, "magnitude": 0.35, "legacy_type": "shelf_watcher",
	}))
	_register(_make_event("scopo_silent_neck_chill", PHOBIA_SCOPOPHOBIA, 1, "camera", 65.0, 0.90, {"min_idle_sec": 5.0}, {
		"sfx_cue": "eerie_exhale", "overlay_effect": "peripheral_tremor", "duration_sec": 1.8, "magnitude": 0.34,
	}))
	_register(_make_event("scopo_gallery_silhouette", PHOBIA_SCOPOPHOBIA, 1, "taygeta", 80.0, 0.88, {"taygeta_active": true}, {
		"sfx_cue": "", "overlay_effect": "vignette_pulse", "duration_sec": 2.0, "magnitude": 0.38,
	}))
	_register(_make_event("scopo_shelf_watcher_peek", PHOBIA_SCOPOPHOBIA, 2, "watcher", 90.0, 1.02, {"has_shelves": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "vignette_pulse", "duration_sec": 2.2, "magnitude": 0.56, "legacy_type": "shelf_watcher",
	}))
	_register(_make_event("scopo_zoom_vanish", PHOBIA_SCOPOPHOBIA, 2, "watcher", 95.0, 0.96, {"has_shelves": true, "zooming": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "cold_flash", "duration_sec": 1.3, "magnitude": 0.60,
	}))
	_register(_make_event("scopo_behind_breath", PHOBIA_SCOPOPHOBIA, 2, "audio", 100.0, 0.92, {"min_idle_sec": 6.0}, {
		"sfx_cue": "eerie_exhale", "overlay_effect": "peripheral_tremor", "duration_sec": 2.0, "magnitude": 0.58,
	}))
	_register(_make_event("scopo_twin_aisle_gaze", PHOBIA_SCOPOPHOBIA, 3, "watcher", 145.0, 0.78, {"has_shelves": true}, {
		"sfx_cue": "heartbeat", "overlay_effect": "tunnel_squeeze", "duration_sec": 2.8, "magnitude": 0.80, "legacy_type": "shelf_watcher",
	}))
	_register(_make_event("scopo_desk_shoulder_shadow", PHOBIA_SCOPOPHOBIA, 3, "desk", 140.0, 0.76, {"desk_book_open": true}, {
		"sfx_cue": "eerie_exhale", "overlay_effect": "vignette_pulse", "duration_sec": 2.4, "magnitude": 0.78,
	}))
	_register(_make_event("scopo_mirror_stare_freeze", PHOBIA_SCOPOPHOBIA, 3, "camera", 165.0, 0.68, {"has_shelves": true, "lamp_off": true}, {
		"sfx_cue": "heartbeat", "overlay_effect": "peripheral_tremor", "duration_sec": 2.9, "magnitude": 0.84,
	}))

	# 3. MEGALOPHOBIA (9 eventos: 3x int 1, 3x int 2, 3x int 3)
	_register(_make_event("mega_distant_vault_hum", PHOBIA_MEGALOPHOBIA, 1, "environment", 60.0, 1.0, {}, {
		"sfx_cue": "abyss_infrasound", "overlay_effect": "", "duration_sec": 2.4, "magnitude": 0.34,
	}))
	_register(_make_event("mega_tower_creak_high", PHOBIA_MEGALOPHOBIA, 1, "taygeta", 65.0, 0.96, {"taygeta_active": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "", "duration_sec": 1.8, "magnitude": 0.36,
	}))
	_register(_make_event("mega_horizon_fog_recede", PHOBIA_MEGALOPHOBIA, 1, "environment", 70.0, 0.90, {}, {
		"sfx_cue": "", "overlay_effect": "cold_flash", "duration_sec": 2.2, "magnitude": 0.30,
	}))
	_register(_make_event("mega_abyss_infrasound", PHOBIA_MEGALOPHOBIA, 2, "taygeta", 95.0, 0.98, {"taygeta_active": true}, {
		"sfx_cue": "abyss_infrasound", "overlay_effect": "vignette_pulse", "duration_sec": 3.0, "magnitude": 0.58,
	}))
	_register(_make_event("mega_monolith_shift_groan", PHOBIA_MEGALOPHOBIA, 2, "shelf", 105.0, 0.90, {"has_shelves": true}, {
		"sfx_cue": "heavy_scrape", "overlay_effect": "peripheral_tremor", "duration_sec": 2.4, "magnitude": 0.56,
	}))
	_register(_make_event("mega_pendulum_void_echo", PHOBIA_MEGALOPHOBIA, 2, "environment", 100.0, 0.92, {}, {
		"sfx_cue": "pendulum_toll", "overlay_effect": "vignette_pulse", "duration_sec": 2.6, "magnitude": 0.54,
	}))
	_register(_make_event("mega_drum_tremor_descent", PHOBIA_MEGALOPHOBIA, 3, "taygeta", 155.0, 0.78, {"taygeta_active": true}, {
		"sfx_cue": "abyss_infrasound", "overlay_effect": "tunnel_squeeze", "duration_sec": 3.5, "magnitude": 0.82,
	}))
	_register(_make_event("mega_infinite_bell_toll", PHOBIA_MEGALOPHOBIA, 3, "audio", 150.0, 0.75, {}, {
		"sfx_cue": "pendulum_toll", "overlay_effect": "cold_flash", "duration_sec": 2.8, "magnitude": 0.76,
	}))
	_register(_make_event("mega_vertigo_fov_stretch", PHOBIA_MEGALOPHOBIA, 3, "camera", 170.0, 0.70, {"taygeta_active": true}, {
		"sfx_cue": "abyss_infrasound", "overlay_effect": "peripheral_tremor", "duration_sec": 3.0, "magnitude": 0.80,
	}))

	# 4. AUTOMATONOPHOBIA (9 eventos: 3x int 1, 3x int 2, 3x int 3)
	_register(_make_event("auto_shelf_book_nudge", PHOBIA_AUTOMATONOPHOBIA, 1, "shelf", 55.0, 1.12, {"has_shelves": true, "has_nudge_candidate": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "", "duration_sec": 1.1, "magnitude": 0.35, "legacy_type": "book_nudge",
	}))
	_register(_make_event("auto_page_flutter_draft", PHOBIA_AUTOMATONOPHOBIA, 1, "desk", 60.0, 0.95, {"desk_book_open": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "", "duration_sec": 1.2, "magnitude": 0.30,
	}))
	_register(_make_event("auto_postit_corner_curl", PHOBIA_AUTOMATONOPHOBIA, 1, "desk", 65.0, 0.92, {"has_postits": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "", "duration_sec": 1.0, "magnitude": 0.32,
	}))
	_register(_make_event("auto_postit_relocate", PHOBIA_AUTOMATONOPHOBIA, 2, "desk", 95.0, 0.98, {"has_postits": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "peripheral_tremor", "duration_sec": 1.6, "magnitude": 0.56,
	}))
	_register(_make_event("auto_shelf_book_fall", PHOBIA_AUTOMATONOPHOBIA, 2, "shelf", 85.0, 1.05, {"has_shelves": true, "has_fall_candidate": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "vignette_pulse", "duration_sec": 1.8, "magnitude": 0.62, "legacy_type": "book_fall",
	}))
	_register(_make_event("auto_lectern_micro_creep", PHOBIA_AUTOMATONOPHOBIA, 2, "desk", 100.0, 0.88, {"desk_book_open": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "", "duration_sec": 1.5, "magnitude": 0.50,
	}))
	_register(_make_event("auto_ghost_page_turn", PHOBIA_AUTOMATONOPHOBIA, 3, "desk", 140.0, 0.82, {"desk_book_open": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "cold_flash", "duration_sec": 1.8, "magnitude": 0.78,
	}))
	_register(_make_event("auto_shelf_chorus_nudge", PHOBIA_AUTOMATONOPHOBIA, 3, "shelf", 150.0, 0.78, {"has_shelves": true, "has_nudge_candidate": true}, {
		"sfx_cue": "heavy_scrape", "overlay_effect": "peripheral_tremor", "duration_sec": 2.4, "magnitude": 0.80, "legacy_type": "book_nudge",
	}))
	_register(_make_event("auto_living_lamp_lean", PHOBIA_AUTOMATONOPHOBIA, 3, "lamp", 155.0, 0.72, {"lamp_on": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "vignette_pulse", "duration_sec": 2.2, "magnitude": 0.76,
	}))

	# 5. PHONOPHOBIA (9 eventos: 3x int 1, 3x int 2, 3x int 3)
	_register(_make_event("phono_distant_rustle", PHOBIA_PHONOPHOBIA, 1, "audio", 45.0, 1.15, {"sound_enabled": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "", "duration_sec": 1.0, "magnitude": 0.34, "legacy_type": "distant_sound",
	}))
	_register(_make_event("phono_single_water_drop", PHOBIA_PHONOPHOBIA, 1, "audio", 55.0, 1.0, {"sound_enabled": true}, {
		"sfx_cue": "water_drop", "overlay_effect": "", "duration_sec": 0.9, "magnitude": 0.32,
	}))
	_register(_make_event("phono_wood_settle_creak", PHOBIA_PHONOPHOBIA, 1, "audio", 60.0, 0.96, {"sound_enabled": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "", "duration_sec": 1.2, "magnitude": 0.36,
	}))
	_register(_make_event("phono_triple_knock", PHOBIA_PHONOPHOBIA, 2, "audio", 90.0, 1.02, {"sound_enabled": true}, {
		"sfx_cue": "triple_knock", "overlay_effect": "vignette_pulse", "duration_sec": 1.5, "magnitude": 0.60,
	}))
	_register(_make_event("phono_phantom_extra_step", PHOBIA_PHONOPHOBIA, 2, "audio", 88.0, 0.94, {"sound_enabled": true, "walking": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "peripheral_tremor", "duration_sec": 1.4, "magnitude": 0.56,
	}))
	_register(_make_event("phono_heavy_drag_aisle", PHOBIA_PHONOPHOBIA, 2, "audio", 105.0, 0.92, {"sound_enabled": true, "has_shelves": true}, {
		"sfx_cue": "heavy_scrape", "overlay_effect": "", "duration_sec": 1.8, "magnitude": 0.58,
	}))
	_register(_make_event("phono_sudden_dead_silence", PHOBIA_PHONOPHOBIA, 3, "audio", 160.0, 0.78, {"sound_enabled": true}, {
		"sfx_cue": "heartbeat", "overlay_effect": "tunnel_squeeze", "duration_sec": 4.2, "magnitude": 0.82, "duck_ambient_sec": 4.2,
	}))
	_register(_make_event("phono_close_ear_exhale", PHOBIA_PHONOPHOBIA, 3, "audio", 145.0, 0.76, {"sound_enabled": true, "min_idle_sec": 5.0}, {
		"sfx_cue": "eerie_exhale", "overlay_effect": "cold_flash", "duration_sec": 1.6, "magnitude": 0.84,
	}))
	_register(_make_event("phono_knock_under_desk", PHOBIA_PHONOPHOBIA, 3, "desk", 140.0, 0.80, {"sound_enabled": true}, {
		"sfx_cue": "triple_knock", "overlay_effect": "vignette_pulse", "duration_sec": 1.8, "magnitude": 0.80,
	}))

	# 6. CLAUSTROPHOBIA (9 eventos: 3x int 1, 3x int 2, 3x int 3)
	_register(_make_event("claustro_vignette_tighten", PHOBIA_CLAUSTROPHOBIA, 1, "environment", 60.0, 1.0, {}, {
		"sfx_cue": "", "overlay_effect": "vignette_pulse", "duration_sec": 2.1, "magnitude": 0.36,
	}))
	_register(_make_event("claustro_fog_breath_in", PHOBIA_CLAUSTROPHOBIA, 1, "environment", 68.0, 0.94, {}, {
		"sfx_cue": "eerie_exhale", "overlay_effect": "tunnel_squeeze", "duration_sec": 2.4, "magnitude": 0.34,
	}))
	_register(_make_event("claustro_aisle_hush", PHOBIA_CLAUSTROPHOBIA, 1, "audio", 72.0, 0.88, {"has_shelves": true}, {
		"sfx_cue": "heartbeat", "overlay_effect": "vignette_pulse", "duration_sec": 1.8, "magnitude": 0.32,
	}))
	_register(_make_event("claustro_fog_crush", PHOBIA_CLAUSTROPHOBIA, 2, "environment", 100.0, 0.98, {}, {
		"sfx_cue": "abyss_infrasound", "overlay_effect": "tunnel_squeeze", "duration_sec": 3.0, "magnitude": 0.60,
	}))
	_register(_make_event("claustro_shelves_lean_illusion", PHOBIA_CLAUSTROPHOBIA, 2, "shelf", 110.0, 0.88, {"has_shelves": true}, {
		"sfx_cue": "wood_creak", "overlay_effect": "tunnel_squeeze", "duration_sec": 2.6, "magnitude": 0.56,
	}))
	_register(_make_event("claustro_zoom_tunnel_lock", PHOBIA_CLAUSTROPHOBIA, 2, "camera", 95.0, 0.92, {"zooming": true}, {
		"sfx_cue": "heartbeat", "overlay_effect": "tunnel_squeeze", "duration_sec": 2.2, "magnitude": 0.62,
	}))
	_register(_make_event("claustro_walls_closing_pulse", PHOBIA_CLAUSTROPHOBIA, 3, "environment", 160.0, 0.76, {"has_shelves": true}, {
		"sfx_cue": "heavy_scrape", "overlay_effect": "tunnel_squeeze", "duration_sec": 3.6, "magnitude": 0.84,
	}))
	_register(_make_event("claustro_heartbeat_suffocation", PHOBIA_CLAUSTROPHOBIA, 3, "camera", 150.0, 0.78, {"lamp_off": true}, {
		"sfx_cue": "heartbeat", "overlay_effect": "vignette_pulse", "duration_sec": 3.1, "magnitude": 0.82,
	}))
	_register(_make_event("claustro_ceiling_drop_dread", PHOBIA_CLAUSTROPHOBIA, 3, "taygeta", 170.0, 0.72, {"taygeta_active": true}, {
		"sfx_cue": "abyss_infrasound", "overlay_effect": "tunnel_squeeze", "duration_sec": 3.4, "magnitude": 0.80,
	}))

	# 7. COGNITIVE DISSONANCE (9 eventos: 3x int 1, 3x int 2, 3x int 3)
	_register(_make_event("cog_hud_count_flicker", PHOBIA_COGNITIVE_DISSONANCE, 1, "hud", 65.0, 0.98, {}, {
		"sfx_cue": "", "overlay_effect": "", "duration_sec": 1.6, "magnitude": 0.30,
		"text_pool": ["+1 volume sem origem catalogada", "Última reconciliação: ontem", "Índice deslocado em 1 posição"],
	}))
	_register(_make_event("cog_whisper_margin_note", PHOBIA_COGNITIVE_DISSONANCE, 1, "hud", 70.0, 0.95, {"desk_book_open": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "", "duration_sec": 2.0, "magnitude": 0.34,
		"text_pool": ["Folha marcada antes da sessão", "Anotação de margem sem autor", "Registro prévio desta página"],
	}))
	_register(_make_event("cog_familiar_title_glitch", PHOBIA_COGNITIVE_DISSONANCE, 1, "hud", 75.0, 0.92, {"has_shelves": true}, {
		"sfx_cue": "", "overlay_effect": "peripheral_tremor", "duration_sec": 1.8, "magnitude": 0.32,
		"text_pool": ["Volume já consultado neste ciclo", "Classificação alterada na lombada", "Estante fora da ordenação"],
	}))
	_register(_make_event("cog_subliminal_whisper_toast", PHOBIA_COGNITIVE_DISSONANCE, 2, "hud", 100.0, 0.98, {}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "cold_flash", "duration_sec": 2.1, "magnitude": 0.56,
		"text_pool": ["Catálogo reconciliado: +1 entrada", "Referência cruzada sem destino", "Sessão anterior não encerrada"],
	}))
	_register(_make_event("cog_wrong_page_number_blink", PHOBIA_COGNITIVE_DISSONANCE, 2, "hud", 105.0, 0.90, {"desk_book_open": true}, {
		"sfx_cue": "irregular_tick", "overlay_effect": "peripheral_tremor", "duration_sec": 1.9, "magnitude": 0.54,
		"text_pool": ["Página 0 / 0", "Paginação divergente", "Folha duplicada no índice"],
	}))
	_register(_make_event("cog_postit_deja_vu_prompt", PHOBIA_COGNITIVE_DISSONANCE, 2, "hud", 110.0, 0.88, {"has_postits": true}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "vignette_pulse", "duration_sec": 2.2, "magnitude": 0.55,
		"text_pool": ["Marcador sem data de criação", "Nota anexada em revisão anterior", "Posição de lembrete divergente"],
	}))
	_register(_make_event("cog_false_save_timestamp", PHOBIA_COGNITIVE_DISSONANCE, 3, "hud", 155.0, 0.78, {}, {
		"sfx_cue": "pendulum_toll", "overlay_effect": "cold_flash", "duration_sec": 2.6, "magnitude": 0.76,
		"text_pool": ["Catálogo salvo há 1.096 dias", "Última leitura registrada: 03:17", "Divergência de carimbo temporal"],
	}))
	_register(_make_event("cog_phantom_search_echo", PHOBIA_COGNITIVE_DISSONANCE, 3, "hud", 160.0, 0.74, {"min_idle_sec": 6.0}, {
		"sfx_cue": "whisper_paper", "overlay_effect": "peripheral_tremor", "duration_sec": 2.5, "magnitude": 0.78,
		"text_pool": ["Consulta em cache: índice vazio", "Referência aponta para ala não mapeada", "Termo retido de sessão anterior"],
	}))
	_register(_make_event("cog_memory_loop_flash", PHOBIA_COGNITIVE_DISSONANCE, 3, "hud", 180.0, 0.68, {}, {
		"sfx_cue": "heartbeat", "overlay_effect": "cold_flash", "duration_sec": 2.4, "magnitude": 0.84,
		"text_pool": ["Carimbo de abertura repetido", "Mesmo minuto registrado duas vezes", "Cópia de leitura sem arquivo-fonte"],
	}))

	# 8. CHRONOPHOBIA (9 eventos: 3x int 1, 3x int 2, 3x int 3)
	_register(_make_event("chrono_dust_slowdown", PHOBIA_CHRONOPHOBIA, 1, "dust", 55.0, 1.0, {}, {
		"sfx_cue": "", "overlay_effect": "", "duration_sec": 2.8, "magnitude": 0.35, "dust_time_scale": 0.22,
	}))
	_register(_make_event("chrono_faint_irregular_tick", PHOBIA_CHRONOPHOBIA, 1, "audio", 60.0, 0.96, {"sound_enabled": true}, {
		"sfx_cue": "irregular_tick", "overlay_effect": "", "duration_sec": 1.6, "magnitude": 0.34,
	}))
	_register(_make_event("chrono_dust_reverse_drift", PHOBIA_CHRONOPHOBIA, 1, "dust", 70.0, 0.92, {}, {
		"sfx_cue": "water_drop", "overlay_effect": "", "duration_sec": 2.4, "magnitude": 0.38, "dust_time_scale": -0.45,
	}))
	_register(_make_event("chrono_dust_freeze", PHOBIA_CHRONOPHOBIA, 2, "dust", 95.0, 1.0, {}, {
		"sfx_cue": "irregular_tick", "overlay_effect": "cold_flash", "duration_sec": 3.0, "magnitude": 0.58, "dust_time_scale": 0.0,
	}))
	_register(_make_event("chrono_pendulum_stutter", PHOBIA_CHRONOPHOBIA, 2, "audio", 100.0, 0.92, {"sound_enabled": true}, {
		"sfx_cue": "pendulum_toll", "overlay_effect": "vignette_pulse", "duration_sec": 2.4, "magnitude": 0.56,
	}))
	_register(_make_event("chrono_idle_time_dilation", PHOBIA_CHRONOPHOBIA, 2, "camera", 105.0, 0.88, {"min_idle_sec": 6.0}, {
		"sfx_cue": "irregular_tick", "overlay_effect": "peripheral_tremor", "duration_sec": 2.6, "magnitude": 0.54,
	}))
	_register(_make_event("chrono_world_stop_hush", PHOBIA_CHRONOPHOBIA, 3, "dust", 160.0, 0.80, {}, {
		"sfx_cue": "irregular_tick", "overlay_effect": "cold_flash", "duration_sec": 4.0, "magnitude": 0.82, "dust_time_scale": 0.0, "duck_ambient_sec": 4.0,
	}))
	_register(_make_event("chrono_midnight_bell_loop", PHOBIA_CHRONOPHOBIA, 3, "audio", 155.0, 0.76, {"sound_enabled": true}, {
		"sfx_cue": "pendulum_toll", "overlay_effect": "vignette_pulse", "duration_sec": 3.2, "magnitude": 0.80,
	}))
	_register(_make_event("chrono_reverse_dust_vortex", PHOBIA_CHRONOPHOBIA, 3, "dust", 165.0, 0.74, {"lamp_on": true}, {
		"sfx_cue": "heartbeat", "overlay_effect": "tunnel_squeeze", "duration_sec": 3.4, "magnitude": 0.82, "dust_time_scale": -1.35,
	}))
