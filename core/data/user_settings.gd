class_name UserSettings
extends RefCounted

const DEFAULT_PATH: String = "user://settings.cfg"

const VALID_MOOD_PRESETS: Array[String] = ["amber_vigil", "cold_rain", "pure_silence"]
const VALID_EVENT_PROFILES: Array[String] = ["off", "contemplative", "full_liminal"]
const VALID_ARCHITECTURE_MODES: Array[String] = ["organic", "tier_0", "tier_1", "tier_2", "tier_3"]
const VALID_READER_THEMES: Array[String] = ["ivory_paper", "sepia_night", "high_contrast"]
const VALID_RENDER_SCALE_PROFILES: Array[String] = ["auto", "hd4000_75", "balanced_85", "native_100"]

const DEFAULT_POSTIT_COLOR_LABELS: Dictionary = {
	"yellow": "Nota",
	"pink": "Importante",
	"blue": "Referência",
	"green": "Ideia",
	"white": "Rascunho",
}

const MIN_VOLUME: float = 0.0
const MAX_VOLUME: float = 1.0
const MIN_MOUSE_SENSITIVITY: float = 0.0008
const MAX_MOUSE_SENSITIVITY: float = 0.008
const MIN_FOV_DEG: float = 50.0
const MAX_FOV_DEG: float = 75.0
const MIN_GRAIN_INTENSITY: float = 0.0
const MAX_GRAIN_INTENSITY: float = 1.0
const MIN_READER_FONT_SIZE: int = 13
const MAX_READER_FONT_SIZE: int = 28
const MIN_READER_COLUMN_WIDTH: int = 560
const MAX_READER_COLUMN_WIDTH: int = 1120
const MIN_HORROR_INTENSITY: int = 1
const MAX_HORROR_INTENSITY: int = 3
const DEFAULT_HORROR_INTENSITY: int = 2

# Geral
var language: String = Localization.DEFAULT_LOCALE

# Áudio
var master_volume: float = 1.0
var ambient_volume: float = 1.0
var sfx_volume: float = 1.0
var muted: bool = false
var footsteps_enabled: bool = true

# Controles & Câmera
var mouse_sensitivity: float = 0.0025
var invert_y: bool = false
var fov_deg: float = 62.0
var headbob_enabled: bool = true

# Atmosfera
var mood_preset: String = "amber_vigil"
var event_profile: String = "full_liminal"
var architecture_mode: String = "organic"
var grain_intensity: float = 1.0
var horror_intensity: int = DEFAULT_HORROR_INTENSITY
var enabled_phobias: Dictionary = PsychologicalEventCatalog.get_default_enabled_phobias()

# Leitor 2D
var reader_theme: String = "sepia_night"
var reader_font_size: int = 16
var reader_column_width: int = 780

# Gráficos
var render_scale_profile: String = "auto"
var desk_item_shadows_enabled: bool = true

# Post-its
var postit_color_labels: Dictionary = {}


func _init() -> void:
	reset_defaults()


func reset_defaults() -> void:
	language = Localization.DEFAULT_LOCALE
	master_volume = 1.0
	ambient_volume = 1.0
	sfx_volume = 1.0
	muted = false
	footsteps_enabled = true

	mouse_sensitivity = 0.0025
	invert_y = false
	fov_deg = 62.0
	headbob_enabled = true

	mood_preset = "amber_vigil"
	event_profile = "full_liminal"
	architecture_mode = "organic"
	grain_intensity = 1.0
	horror_intensity = DEFAULT_HORROR_INTENSITY
	enabled_phobias = PsychologicalEventCatalog.get_default_enabled_phobias()

	reader_theme = "sepia_night"
	reader_font_size = 16
	reader_column_width = 780

	render_scale_profile = "auto"
	desk_item_shadows_enabled = true
	postit_color_labels = DEFAULT_POSTIT_COLOR_LABELS.duplicate(true)


func clamp_all() -> void:
	language = Localization.normalize_locale(language)
	master_volume = _safe_clampf(master_volume, MIN_VOLUME, MAX_VOLUME, 1.0)
	ambient_volume = _safe_clampf(ambient_volume, MIN_VOLUME, MAX_VOLUME, 1.0)
	sfx_volume = _safe_clampf(sfx_volume, MIN_VOLUME, MAX_VOLUME, 1.0)

	mouse_sensitivity = _safe_clampf(mouse_sensitivity, MIN_MOUSE_SENSITIVITY, MAX_MOUSE_SENSITIVITY, 0.0025)
	fov_deg = _safe_clampf(fov_deg, MIN_FOV_DEG, MAX_FOV_DEG, 62.0)

	var clean_mood: String = mood_preset.strip_edges().to_lower()
	mood_preset = clean_mood if VALID_MOOD_PRESETS.has(clean_mood) else "amber_vigil"

	var clean_profile: String = event_profile.strip_edges().to_lower()
	event_profile = clean_profile if VALID_EVENT_PROFILES.has(clean_profile) else "full_liminal"

	var clean_arch: String = architecture_mode.strip_edges().to_lower()
	architecture_mode = clean_arch if VALID_ARCHITECTURE_MODES.has(clean_arch) else "organic"

	grain_intensity = _safe_clampf(grain_intensity, MIN_GRAIN_INTENSITY, MAX_GRAIN_INTENSITY, 1.0)
	horror_intensity = clampi(horror_intensity, MIN_HORROR_INTENSITY, MAX_HORROR_INTENSITY)

	var sanitized_phobias: Dictionary = {}
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		sanitized_phobias[phobia_id] = bool(enabled_phobias.get(phobia_id, true))
	enabled_phobias = sanitized_phobias

	var clean_theme: String = reader_theme.strip_edges().to_lower()
	reader_theme = clean_theme if VALID_READER_THEMES.has(clean_theme) else "sepia_night"

	reader_font_size = clampi(reader_font_size, MIN_READER_FONT_SIZE, MAX_READER_FONT_SIZE)
	reader_column_width = clampi(reader_column_width, MIN_READER_COLUMN_WIDTH, MAX_READER_COLUMN_WIDTH)

	var clean_scale: String = render_scale_profile.strip_edges().to_lower()
	render_scale_profile = clean_scale if VALID_RENDER_SCALE_PROFILES.has(clean_scale) else "auto"

	var sanitized_labels: Dictionary = {}
	for key_var: Variant in DEFAULT_POSTIT_COLOR_LABELS.keys():
		var color_key: String = str(key_var)
		var fallback_label: String = str(DEFAULT_POSTIT_COLOR_LABELS[color_key])
		var raw_label: String = str(postit_color_labels.get(color_key, fallback_label)).strip_edges()
		sanitized_labels[color_key] = fallback_label if raw_label.is_empty() else raw_label
	postit_color_labels = sanitized_labels


func load_from_path(path: String = DEFAULT_PATH) -> int:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return ERR_INVALID_PARAMETER

	var config: ConfigFile = ConfigFile.new()
	var err: Error = config.load(clean_path)
	if err != OK:
		var prev_path: String = clean_path + ".prev"
		if FileAccess.file_exists(prev_path):
			var prev_config: ConfigFile = ConfigFile.new()
			if prev_config.load(prev_path) == OK:
				config = prev_config
				err = OK
	if err != OK:
		return err

	language = str(config.get_value("general", "language", language))

	master_volume = _read_float(config.get_value("audio", "master_volume", master_volume), master_volume)
	ambient_volume = _read_float(config.get_value("audio", "ambient_volume", ambient_volume), ambient_volume)
	sfx_volume = _read_float(config.get_value("audio", "sfx_volume", sfx_volume), sfx_volume)
	muted = bool(config.get_value("audio", "muted", muted))
	footsteps_enabled = bool(config.get_value("audio", "footsteps_enabled", footsteps_enabled))

	mouse_sensitivity = _read_float(config.get_value("controls", "mouse_sensitivity", mouse_sensitivity), mouse_sensitivity)
	invert_y = bool(config.get_value("controls", "invert_y", invert_y))
	fov_deg = _read_float(config.get_value("controls", "fov_deg", fov_deg), fov_deg)
	headbob_enabled = bool(config.get_value("controls", "headbob_enabled", headbob_enabled))

	mood_preset = str(config.get_value("atmosphere", "mood_preset", mood_preset))
	event_profile = str(config.get_value("atmosphere", "event_profile", event_profile))
	architecture_mode = str(config.get_value("atmosphere", "architecture_mode", architecture_mode))
	grain_intensity = _read_float(config.get_value("atmosphere", "grain_intensity", grain_intensity), grain_intensity)
	horror_intensity = _read_int(config.get_value("atmosphere", "horror_intensity", DEFAULT_HORROR_INTENSITY), DEFAULT_HORROR_INTENSITY)

	var loaded_phobias: Dictionary = PsychologicalEventCatalog.get_default_enabled_phobias()
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		loaded_phobias[phobia_id] = bool(config.get_value("phobias", phobia_id, true))
	enabled_phobias = loaded_phobias

	reader_theme = str(config.get_value("reader", "reader_theme", reader_theme))
	reader_font_size = _read_int(config.get_value("reader", "reader_font_size", reader_font_size), reader_font_size)
	reader_column_width = _read_int(config.get_value("reader", "reader_column_width", reader_column_width), reader_column_width)

	render_scale_profile = str(config.get_value("graphics", "render_scale_profile", render_scale_profile))
	desk_item_shadows_enabled = bool(config.get_value("graphics", "desk_item_shadows_enabled", desk_item_shadows_enabled))

	for key_var: Variant in DEFAULT_POSTIT_COLOR_LABELS.keys():
		var color_key: String = str(key_var)
		var fallback_label: String = str(DEFAULT_POSTIT_COLOR_LABELS[color_key])
		postit_color_labels[color_key] = str(config.get_value("postits", "label_" + color_key, fallback_label))

	clamp_all()
	return OK


func save_to_path(path: String = DEFAULT_PATH) -> int:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return ERR_INVALID_PARAMETER

	clamp_all()
	var config: ConfigFile = ConfigFile.new()

	config.set_value("general", "language", language)

	config.set_value("audio", "master_volume", master_volume)
	config.set_value("audio", "ambient_volume", ambient_volume)
	config.set_value("audio", "sfx_volume", sfx_volume)
	config.set_value("audio", "muted", muted)
	config.set_value("audio", "footsteps_enabled", footsteps_enabled)

	config.set_value("controls", "mouse_sensitivity", mouse_sensitivity)
	config.set_value("controls", "invert_y", invert_y)
	config.set_value("controls", "fov_deg", fov_deg)
	config.set_value("controls", "headbob_enabled", headbob_enabled)

	config.set_value("atmosphere", "mood_preset", mood_preset)
	config.set_value("atmosphere", "event_profile", event_profile)
	config.set_value("atmosphere", "architecture_mode", architecture_mode)
	config.set_value("atmosphere", "grain_intensity", grain_intensity)
	config.set_value("atmosphere", "horror_intensity", horror_intensity)

	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		config.set_value("phobias", phobia_id, bool(enabled_phobias.get(phobia_id, true)))

	config.set_value("reader", "reader_theme", reader_theme)
	config.set_value("reader", "reader_font_size", reader_font_size)
	config.set_value("reader", "reader_column_width", reader_column_width)

	config.set_value("graphics", "render_scale_profile", render_scale_profile)
	config.set_value("graphics", "desk_item_shadows_enabled", desk_item_shadows_enabled)

	for key_var: Variant in DEFAULT_POSTIT_COLOR_LABELS.keys():
		var color_key: String = str(key_var)
		var label: String = str(postit_color_labels.get(color_key, DEFAULT_POSTIT_COLOR_LABELS[color_key]))
		config.set_value("postits", "label_" + color_key, label)

	var text: String = config.encode_to_text()
	return CatalogRepository.write_text_file_atomic(clean_path, text, false)


func resolve_3d_scale(adapter_name: String = "") -> float:
	clamp_all()
	match render_scale_profile:
		"hd4000_75":
			return 0.75
		"balanced_85":
			return 0.85
		"native_100":
			return 1.0
		_:
			var resolved_adapter: String = adapter_name.strip_edges()
			if resolved_adapter.is_empty() and DisplayServer.get_name() != "headless":
				resolved_adapter = RenderingServer.get_video_adapter_name().strip_edges()
			var lowered: String = resolved_adapter.to_lower()
			if (
				lowered.contains("hd graphics 3000")
				or lowered.contains("hd graphics 4000")
				or lowered.contains("ivybridge")
				or lowered.contains("ivy bridge")
				or lowered.contains("sandybridge")
				or lowered.contains("sandy bridge")
			):
				return 0.75
			return 1.0


func to_dictionary() -> Dictionary:
	clamp_all()
	return {
		"language": language,
		"master_volume": master_volume,
		"ambient_volume": ambient_volume,
		"sfx_volume": sfx_volume,
		"muted": muted,
		"footsteps_enabled": footsteps_enabled,
		"mouse_sensitivity": mouse_sensitivity,
		"invert_y": invert_y,
		"fov_deg": fov_deg,
		"headbob_enabled": headbob_enabled,
		"mood_preset": mood_preset,
		"event_profile": event_profile,
		"architecture_mode": architecture_mode,
		"grain_intensity": grain_intensity,
		"horror_intensity": horror_intensity,
		"enabled_phobias": enabled_phobias.duplicate(true),
		"reader_theme": reader_theme,
		"reader_font_size": reader_font_size,
		"reader_column_width": reader_column_width,
		"render_scale_profile": render_scale_profile,
		"desk_item_shadows_enabled": desk_item_shadows_enabled,
		"postit_color_labels": postit_color_labels.duplicate(true),
	}


func apply_from_dictionary(data: Dictionary) -> void:
	if data.has("language"):
		language = str(data["language"])
	if data.has("master_volume"):
		master_volume = _read_float(data["master_volume"], master_volume)
	if data.has("ambient_volume"):
		ambient_volume = _read_float(data["ambient_volume"], ambient_volume)
	if data.has("sfx_volume"):
		sfx_volume = _read_float(data["sfx_volume"], sfx_volume)
	if data.has("muted"):
		muted = bool(data["muted"])
	if data.has("footsteps_enabled"):
		footsteps_enabled = bool(data["footsteps_enabled"])

	if data.has("mouse_sensitivity"):
		mouse_sensitivity = _read_float(data["mouse_sensitivity"], mouse_sensitivity)
	if data.has("invert_y"):
		invert_y = bool(data["invert_y"])
	if data.has("fov_deg"):
		fov_deg = _read_float(data["fov_deg"], fov_deg)
	if data.has("headbob_enabled"):
		headbob_enabled = bool(data["headbob_enabled"])

	if data.has("mood_preset"):
		mood_preset = str(data["mood_preset"])
	if data.has("event_profile"):
		event_profile = str(data["event_profile"])
	if data.has("architecture_mode"):
		architecture_mode = str(data["architecture_mode"])
	if data.has("grain_intensity"):
		grain_intensity = _read_float(data["grain_intensity"], grain_intensity)
	if data.has("horror_intensity"):
		horror_intensity = _read_int(data["horror_intensity"], horror_intensity)
	if data.has("enabled_phobias") and data["enabled_phobias"] is Dictionary:
		var incoming_phobias: Dictionary = data["enabled_phobias"] as Dictionary
		for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
			if incoming_phobias.has(phobia_id):
				enabled_phobias[phobia_id] = bool(incoming_phobias[phobia_id])

	if data.has("reader_theme"):
		reader_theme = str(data["reader_theme"])
	if data.has("reader_font_size"):
		reader_font_size = _read_int(data["reader_font_size"], reader_font_size)
	if data.has("reader_column_width"):
		reader_column_width = _read_int(data["reader_column_width"], reader_column_width)

	if data.has("render_scale_profile"):
		render_scale_profile = str(data["render_scale_profile"])
	if data.has("desk_item_shadows_enabled"):
		desk_item_shadows_enabled = bool(data["desk_item_shadows_enabled"])

	if data.has("postit_color_labels") and data["postit_color_labels"] is Dictionary:
		var incoming_labels: Dictionary = data["postit_color_labels"] as Dictionary
		for key_var: Variant in DEFAULT_POSTIT_COLOR_LABELS.keys():
			var color_key: String = str(key_var)
			if incoming_labels.has(color_key):
				postit_color_labels[color_key] = str(incoming_labels[color_key])

	clamp_all()


func is_phobia_enabled(phobia_id: String) -> bool:
	var clean_id: String = phobia_id.strip_edges().to_lower()
	if not PsychologicalEventCatalog.ALL_PHOBIAS.has(clean_id):
		return false
	return bool(enabled_phobias.get(clean_id, true))


func set_phobia_enabled(phobia_id: String, enabled: bool) -> void:
	var clean_id: String = phobia_id.strip_edges().to_lower()
	if not PsychologicalEventCatalog.ALL_PHOBIAS.has(clean_id):
		return
	enabled_phobias[clean_id] = enabled


func to_dict() -> Dictionary:
	return to_dictionary()


func from_dict(data: Dictionary) -> void:
	apply_from_dictionary(data)


func save_to_file(path: String = DEFAULT_PATH) -> int:
	return save_to_path(path)


func load_from_file(path: String = DEFAULT_PATH) -> int:
	return load_from_path(path)


static func resolve_initial_locale_from_os(os_locale: String = OS.get_locale()) -> String:
	var clean: String = os_locale.strip_edges().to_lower().replace("-", "_")
	if clean.is_empty():
		return Localization.DEFAULT_LOCALE
	if Localization.SUPPORTED_LOCALES.has(clean):
		return clean
	var primary: String = clean.split("_")[0]
	if primary == "pt":
		return "pt_br"
	if Localization.SUPPORTED_LOCALES.has(primary):
		return primary
	return Localization.DEFAULT_LOCALE


static func _safe_clampf(value: float, min_val: float, max_val: float, fallback: float) -> float:
	if is_nan(value) or is_inf(value):
		return clampf(fallback, min_val, max_val)
	return clampf(value, min_val, max_val)


static func _read_float(value: Variant, fallback: float) -> float:
	var result: float = fallback
	if value is float:
		result = value as float
	elif value is int:
		result = float(value as int)
	else:
		return fallback
	if is_nan(result) or is_inf(result):
		return fallback
	return result


static func _read_int(value: Variant, fallback: int) -> int:
	if value is int:
		return value as int
	if value is float:
		var num: float = value as float
		if is_nan(num) or is_inf(num):
			return fallback
		return int(num)
	return fallback
