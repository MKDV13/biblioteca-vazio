class_name LibraryStatsStore
extends RefCounted

const DEFAULT_STORE_PATH: String = "user://library_stats.json"
const SCHEMA_VERSION: String = "1.0.0"
const AUTO_SAVE_INTERVAL_SEC: float = 30.0

var first_opened_date: String = ""
var total_playtime_seconds: float = 0.0
var sessions_count: int = 0
var documents_opened_total: int = 0
var unique_documents_opened: Array[String] = []
var pages_turned_total: int = 0
var postits_created_total: int = 0
var last_error: String = ""
var _dirty: bool = false


func reset() -> void:
	first_opened_date = ""
	total_playtime_seconds = 0.0
	sessions_count = 0
	documents_opened_total = 0
	unique_documents_opened.clear()
	pages_turned_total = 0
	postits_created_total = 0
	last_error = ""
	_dirty = false


func is_dirty() -> bool:
	return _dirty


static func today_iso_date() -> String:
	var dt: Dictionary = Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [
		int(dt.get("year", 2026)),
		int(dt.get("month", 1)),
		int(dt.get("day", 1)),
	]


static func _is_valid_iso_date(date_str: String) -> bool:
	if date_str.length() != 10:
		return false
	if date_str[4] != "-" or date_str[7] != "-":
		return false
	for i: int in range(10):
		if i == 4 or i == 7:
			continue
		var code: int = date_str.unicode_at(i)
		if code < 48 or code > 57:
			return false
	var month: int = int(date_str.substr(5, 2))
	var day: int = int(date_str.substr(8, 2))
	return month >= 1 and month <= 12 and day >= 1 and day <= 31


func ensure_first_opened_date(date_override: String = "") -> String:
	if first_opened_date.is_empty():
		var clean_override: String = date_override.strip_edges()
		if _is_valid_iso_date(clean_override):
			first_opened_date = clean_override
		else:
			first_opened_date = today_iso_date()
		_dirty = true
	return first_opened_date


func record_session_start(date_override: String = "") -> void:
	ensure_first_opened_date(date_override)
	sessions_count += 1
	_dirty = true


func add_playtime(delta_seconds: float) -> void:
	if is_nan(delta_seconds) or is_inf(delta_seconds) or delta_seconds <= 0.0:
		return
	total_playtime_seconds += delta_seconds
	_dirty = true


func record_document_opened(doc_key: String) -> void:
	var clean_key: String = doc_key.strip_edges()
	if clean_key.is_empty():
		return
	ensure_first_opened_date()
	documents_opened_total += 1
	if not unique_documents_opened.has(clean_key):
		unique_documents_opened.append(clean_key)
	_dirty = true


func record_page_turned(count: int = 1) -> void:
	if count <= 0:
		return
	pages_turned_total += count
	_dirty = true


func record_postit_created(count: int = 1) -> void:
	if count <= 0:
		return
	postits_created_total += count
	_dirty = true


func get_unique_documents_count() -> int:
	return unique_documents_opened.size()


static func format_duration(seconds: float) -> String:
	var safe_sec: float = 0.0
	if not (is_nan(seconds) or is_inf(seconds) or seconds < 0.0):
		safe_sec = seconds
	var total_minutes: int = int(floor(safe_sec / 60.0))
	var hours: int = total_minutes / 60
	var minutes: int = total_minutes % 60
	return "%02dh %02dm" % [hours, minutes]


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"first_opened_date": first_opened_date,
		"total_playtime_seconds": total_playtime_seconds,
		"sessions_count": sessions_count,
		"documents_opened_total": documents_opened_total,
		"unique_documents_opened": unique_documents_opened.duplicate(),
		"pages_turned_total": pages_turned_total,
		"postits_created_total": postits_created_total,
	}


func save_to_path(path: String = DEFAULT_STORE_PATH) -> bool:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		last_error = "Store path is empty."
		return false
	var write_err: int = CatalogRepository.write_text_file_atomic(
		clean_path,
		JSON.stringify(to_dict(), "  "),
		true
	)
	if write_err != OK:
		last_error = "Atomic stats write failed (code %d)." % write_err
		return false
	_dirty = false
	last_error = ""
	return true


func load_from_path(path: String = DEFAULT_STORE_PATH) -> bool:
	reset()
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		last_error = "Store path is empty."
		return false
	if not FileAccess.file_exists(clean_path):
		var backup_only: String = clean_path + CatalogRepository.BACKUP_SUFFIX
		if FileAccess.file_exists(backup_only):
			if _load_single_file(backup_only):
				return true
			var backup_error: String = last_error
			reset()
			last_error = "Primary stats store is missing; backup rejected: %s" % backup_error
			return false
		last_error = "Stats store file does not exist: %s" % clean_path
		return false

	if _load_single_file(clean_path):
		return true
	var primary_error: String = last_error
	var backup_path: String = clean_path + CatalogRepository.BACKUP_SUFFIX
	if FileAccess.file_exists(backup_path) and _load_single_file(backup_path):
		return true
	var backup_error: String = last_error if FileAccess.file_exists(backup_path) else "Backup file is missing."
	reset()
	last_error = "Stats store rejected (%s); %s" % [primary_error, backup_error]
	return false


func _load_single_file(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		last_error = "Could not open stats store (code %d)." % FileAccess.get_open_error()
		return false
	var raw_text: String = file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		last_error = "Stats JSON is empty."
		return false

	var parser: JSON = JSON.new()
	if parser.parse(raw_text) != OK:
		last_error = "Stats JSON is invalid at line %d: %s" % [
			parser.get_error_line(),
			parser.get_error_message(),
		]
		return false
	if not (parser.data is Dictionary):
		last_error = "Stats root must be a JSON object."
		return false
	var root: Dictionary = parser.data as Dictionary
	if str(root.get("schema_version", "")) != SCHEMA_VERSION:
		last_error = "Unsupported schema_version '%s'; expected '%s'." % [
			str(root.get("schema_version", "")),
			SCHEMA_VERSION,
		]
		return false

	var first_date_var: Variant = root.get("first_opened_date", "")
	if not (first_date_var is String):
		last_error = "first_opened_date must be a string."
		return false
	var clean_date: String = (first_date_var as String).strip_edges()
	if not clean_date.is_empty() and not _is_valid_iso_date(clean_date):
		last_error = "first_opened_date must be empty or YYYY-MM-DD."
		return false

	var playtime_var: Variant = root.get("total_playtime_seconds", null)
	if not _is_nonnegative_finite_number(playtime_var):
		last_error = "total_playtime_seconds must be a finite non-negative number."
		return false

	var sessions_var: Variant = root.get("sessions_count", null)
	var docs_var: Variant = root.get("documents_opened_total", null)
	var pages_var: Variant = root.get("pages_turned_total", null)
	var postits_var: Variant = root.get("postits_created_total", null)
	if not (
		_is_nonnegative_integer(sessions_var)
		and _is_nonnegative_integer(docs_var)
		and _is_nonnegative_integer(pages_var)
		and _is_nonnegative_integer(postits_var)
	):
		last_error = "Stats counters must be non-negative integers."
		return false

	var unique_var: Variant = root.get("unique_documents_opened", null)
	if not (unique_var is Array):
		last_error = "unique_documents_opened must be an array."
		return false

	var loaded_unique: Array[String] = []
	for raw_key: Variant in unique_var as Array:
		if not (raw_key is String):
			continue
		var clean_key: String = (raw_key as String).strip_edges()
		if clean_key.is_empty() or loaded_unique.has(clean_key):
			continue
		loaded_unique.append(clean_key)

	first_opened_date = clean_date
	total_playtime_seconds = float(playtime_var)
	sessions_count = int(sessions_var)
	documents_opened_total = int(docs_var)
	unique_documents_opened = loaded_unique
	pages_turned_total = int(pages_var)
	postits_created_total = int(postits_var)
	_dirty = false
	last_error = ""
	return true


static func _is_nonnegative_finite_number(value: Variant) -> bool:
	if value is int:
		return int(value) >= 0
	if value is float:
		var number: float = float(value)
		return not (is_nan(number) or is_inf(number)) and number >= 0.0
	return false


static func _is_nonnegative_integer(value: Variant) -> bool:
	if value is int:
		return int(value) >= 0
	if value is float:
		var number: float = float(value)
		return not (is_nan(number) or is_inf(number)) and number >= 0.0 and is_equal_approx(number, roundf(number))
	return false
