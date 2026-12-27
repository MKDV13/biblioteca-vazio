class_name Localization
extends RefCounted

const DEFAULT_LOCALE: String = "pt_br"
const I18N_DIR: String = "res://data/i18n"

const SUPPORTED_LOCALES: Array[String] = [
	"pt_br",
	"en",
	"es",
	"ru",
	"de",
	"fr",
	"it",
	"pl",
	"uk",
	"tr",
]

const LOCALE_DISPLAY_NAMES: Dictionary = {
	"pt_br": "Português (Brasil)",
	"en": "English",
	"es": "Español",
	"ru": "Русский",
	"de": "Deutsch",
	"fr": "Français",
	"it": "Italiano",
	"pl": "Polski",
	"uk": "Українська",
	"tr": "Türkçe",
}

static var _current_locale: String = DEFAULT_LOCALE
static var _tables: Dictionary = {}


static func get_supported_locales() -> Array[String]:
	var result: Array[String] = []
	for locale: String in SUPPORTED_LOCALES:
		result.append(locale)
	return result


static func get_locale_display_name(locale: String) -> String:
	var norm: String = normalize_locale(locale)
	return str(LOCALE_DISPLAY_NAMES.get(norm, norm))


static func normalize_locale(locale: String) -> String:
	var clean: String = locale.strip_edges().to_lower().replace("-", "_")
	if SUPPORTED_LOCALES.has(clean):
		return clean
	return DEFAULT_LOCALE


static func get_locale() -> String:
	return _current_locale


static func set_locale(locale: String) -> String:
	var norm: String = normalize_locale(locale)
	_current_locale = norm
	_ensure_loaded(DEFAULT_LOCALE)
	_ensure_loaded(norm)
	return _current_locale


static func get_locale_file_path(locale: String) -> String:
	return "%s/%s.json" % [I18N_DIR, normalize_locale(locale)]


static func clear_cache() -> void:
	_tables.clear()


static func t(key: String, params: Dictionary = {}) -> String:
	var clean_key: String = key.strip_edges()
	if clean_key.is_empty():
		return ""

	var resolved: String = ""
	var active_table: Dictionary = _ensure_loaded(_current_locale)
	if active_table.has(clean_key):
		var raw_val: String = str(active_table[clean_key])
		if not raw_val.is_empty():
			resolved = raw_val

	if resolved.is_empty() and _current_locale != DEFAULT_LOCALE:
		var fallback_table: Dictionary = _ensure_loaded(DEFAULT_LOCALE)
		if fallback_table.has(clean_key):
			var fb_val: String = str(fallback_table[clean_key])
			if not fb_val.is_empty():
				resolved = fb_val

	if resolved.is_empty():
		resolved = clean_key

	if not params.is_empty():
		for p_key: Variant in params.keys():
			resolved = resolved.replace("{%s}" % str(p_key), str(params[p_key]))

	return resolved


static func get_keys_for_locale(locale: String) -> Array[String]:
	var clean: String = locale.strip_edges().to_lower().replace("-", "_")
	if not SUPPORTED_LOCALES.has(clean):
		return []
	var table: Dictionary = _ensure_loaded(clean)
	var keys: Array[String] = []
	for raw_key: Variant in table.keys():
		keys.append(str(raw_key))
	keys.sort()
	return keys


static func _ensure_loaded(locale: String) -> Dictionary:
	var clean: String = normalize_locale(locale)
	if _tables.has(clean):
		var cached_var: Variant = _tables[clean]
		if cached_var is Dictionary:
			return cached_var as Dictionary

	var file_path: String = "%s/%s.json" % [I18N_DIR, clean]
	var loaded: Dictionary = {}
	if not FileAccess.file_exists(file_path):
		push_error("Localization: missing locale file '%s'." % file_path)
		_tables[clean] = loaded
		return loaded

	var file: FileAccess = FileAccess.open(file_path, FileAccess.READ)
	if file == null:
		push_error("Localization: failed to open '%s' (err=%d)." % [file_path, FileAccess.get_open_error()])
		_tables[clean] = loaded
		return loaded

	var text: String = file.get_as_text()
	file.close()

	var parser: JSON = JSON.new()
	var parse_err: Error = parser.parse(text)
	if parse_err != OK or not (parser.data is Dictionary):
		push_error("Localization: invalid JSON in '%s' (line %d: %s)." % [
			file_path,
			parser.get_error_line(),
			parser.get_error_message(),
		])
		_tables[clean] = loaded
		return loaded

	var raw_dict: Dictionary = parser.data as Dictionary
	for raw_key: Variant in raw_dict.keys():
		var k: String = str(raw_key)
		var v: Variant = raw_dict[raw_key]
		if v is String:
			loaded[k] = v as String
		else:
			loaded[k] = str(v)

	_tables[clean] = loaded
	return loaded
