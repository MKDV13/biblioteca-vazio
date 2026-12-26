class_name ReadingStateStore
extends RefCounted

const SCHEMA_VERSION: String = "1.0.0"
const DEFAULT_PATH: String = "user://reading_state.json"

var _entries: Dictionary = {}
var _desk_postit_positions: Dictionary = {}
var _desk_lectern_pulled: bool = false
var _dirty: bool = false


func load_from_path(path: String = DEFAULT_PATH) -> int:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return ERR_INVALID_PARAMETER

	if not FileAccess.file_exists(clean_path):
		var backup_only: String = clean_path + CatalogRepository.BACKUP_SUFFIX
		if FileAccess.file_exists(backup_only):
			return _load_single_file(backup_only)
		return ERR_FILE_NOT_FOUND

	var primary_err: int = _load_single_file(clean_path)
	if primary_err == OK:
		return OK

	if primary_err == ERR_PARSE_ERROR or primary_err == ERR_INVALID_DATA:
		var backup_path: String = clean_path + CatalogRepository.BACKUP_SUFFIX
		if FileAccess.file_exists(backup_path):
			var bak_err: int = _load_single_file(backup_path)
			if bak_err == OK:
				return OK

	return primary_err


func save_to_path(path: String = DEFAULT_PATH) -> int:
	var clean_path: String = path.strip_edges()
	if clean_path.is_empty():
		return ERR_INVALID_PARAMETER

	var serialized_positions: Dictionary = {}
	for color_var: Variant in _desk_postit_positions.keys():
		var color_key: String = str(color_var)
		var pos_var: Variant = _desk_postit_positions[color_var]
		if pos_var is Vector2:
			var pos: Vector2 = pos_var as Vector2
			if not (is_nan(pos.x) or is_inf(pos.x) or is_nan(pos.y) or is_inf(pos.y)):
				serialized_positions[color_key] = {"x": pos.x, "z": pos.y}

	var payload: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"entries": _entries.duplicate(true),
		"desk_postit_positions": serialized_positions,
		"desk_lectern_pulled": _desk_lectern_pulled,
	}
	var serialized: String = JSON.stringify(payload, "  ")
	var write_err: int = CatalogRepository.write_text_file_atomic(clean_path, serialized, true)
	if write_err == OK:
		_dirty = false
	return write_err


func record_open(
	source_id: String,
	page_index: int,
	total_items: int,
	locator: String = "",
	timestamp: int = -1
) -> void:
	var clean_id: String = source_id.strip_edges()
	if clean_id.is_empty():
		return

	var existing: Dictionary = _entries.get(clean_id, {}) as Dictionary
	var safe_total: int = maxi(total_items, 0)
	if safe_total == 0 and existing.has("total_items"):
		safe_total = maxi(int(existing["total_items"]), 0)

	var clamped_page: int = _clamp_page_index(page_index, safe_total)
	var prev_count: int = maxi(int(existing.get("open_count", 0)), 0)
	var prev_favorite: bool = bool(existing.get("favorite", false))
	var resolved_ts: int = timestamp if timestamp >= 0 else int(Time.get_unix_time_from_system())

	_entries[clean_id] = {
		"last_locator": locator.strip_edges(),
		"last_page_index": clamped_page,
		"total_items": safe_total,
		"progress": _compute_progress(clamped_page, safe_total),
		"open_count": prev_count + 1,
		"last_opened_at": resolved_ts,
		"favorite": prev_favorite,
	}
	_dirty = true


func update_position(
	source_id: String,
	page_index: int,
	total_items: int,
	locator: String = "",
	timestamp: int = -1
) -> void:
	var clean_id: String = source_id.strip_edges()
	if clean_id.is_empty():
		return

	var existing: Dictionary = _entries.get(clean_id, {}) as Dictionary
	var safe_total: int = maxi(total_items, 0)
	if safe_total == 0 and existing.has("total_items"):
		safe_total = maxi(int(existing["total_items"]), 0)

	var clamped_page: int = _clamp_page_index(page_index, safe_total)
	var prev_count: int = maxi(int(existing.get("open_count", 0)), 0)
	var open_count: int = prev_count if prev_count > 0 else 1
	var prev_favorite: bool = bool(existing.get("favorite", false))
	var prev_ts: int = int(existing.get("last_opened_at", 0))
	var resolved_ts: int = timestamp if timestamp >= 0 else (prev_ts if prev_ts > 0 else int(Time.get_unix_time_from_system()))
	var clean_locator: String = locator.strip_edges()
	if clean_locator.is_empty() and existing.has("last_locator"):
		clean_locator = str(existing["last_locator"]).strip_edges()

	_entries[clean_id] = {
		"last_locator": clean_locator,
		"last_page_index": clamped_page,
		"total_items": safe_total,
		"progress": _compute_progress(clamped_page, safe_total),
		"open_count": open_count,
		"last_opened_at": resolved_ts,
		"favorite": prev_favorite,
	}
	_dirty = true


func get_state(source_id: String) -> Dictionary:
	var clean_id: String = source_id.strip_edges()
	if clean_id.is_empty() or not _entries.has(clean_id):
		return {}
	return (_entries[clean_id] as Dictionary).duplicate(true)


func get_last_page_index(source_id: String, total_items: int = -1) -> int:
	var clean_id: String = source_id.strip_edges()
	if clean_id.is_empty() or not _entries.has(clean_id):
		return 0

	var entry: Dictionary = _entries[clean_id] as Dictionary
	var stored_page: int = int(entry.get("last_page_index", 0))
	var effective_total: int = total_items if total_items >= 0 else int(entry.get("total_items", 0))
	return _clamp_page_index(stored_page, effective_total)


func set_favorite(source_id: String, enabled: bool) -> void:
	var clean_id: String = source_id.strip_edges()
	if clean_id.is_empty():
		return

	if not _entries.has(clean_id):
		_entries[clean_id] = {
			"last_locator": "",
			"last_page_index": 0,
			"total_items": 0,
			"progress": 0.0,
			"open_count": 0,
			"last_opened_at": 0,
			"favorite": enabled,
		}
		_dirty = true
		return

	var entry: Dictionary = _entries[clean_id] as Dictionary
	if bool(entry.get("favorite", false)) != enabled:
		entry["favorite"] = enabled
		_dirty = true


func is_favorite(source_id: String) -> bool:
	var clean_id: String = source_id.strip_edges()
	if clean_id.is_empty() or not _entries.has(clean_id):
		return false
	return bool((_entries[clean_id] as Dictionary).get("favorite", false))


func get_recent_sources(limit: int = 5, exclude_source_id: String = "") -> PackedStringArray:
	var result: PackedStringArray = PackedStringArray()
	if limit <= 0:
		return result

	var excluded: String = exclude_source_id.strip_edges()
	var sortable: Array[Dictionary] = []

	for key_var: Variant in _entries.keys():
		var src_id: String = str(key_var)
		if src_id.is_empty() or src_id == excluded:
			continue
		var entry: Dictionary = _entries[key_var] as Dictionary
		var last_opened_at: int = int(entry.get("last_opened_at", 0))
		var open_count: int = int(entry.get("open_count", 0))
		if last_opened_at <= 0 and open_count <= 0:
			continue
		sortable.append({
			"source_id": src_id,
			"last_opened_at": last_opened_at,
		})

	sortable.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var ta: int = int(a["last_opened_at"])
			var tb: int = int(b["last_opened_at"])
			if ta != tb:
				return ta > tb
			return str(a["source_id"]) < str(b["source_id"])
	)

	var count: int = mini(sortable.size(), limit)
	for idx: int in range(count):
		result.append(str(sortable[idx]["source_id"]))

	return result


func remove_source(source_id: String) -> void:
	var clean_id: String = source_id.strip_edges()
	if _entries.erase(clean_id):
		_dirty = true


func set_desk_postit_positions(positions: Dictionary) -> void:
	var sanitized: Dictionary = _sanitize_desk_postit_positions(positions)
	var changed: bool = sanitized.size() != _desk_postit_positions.size()
	if not changed:
		for key_var: Variant in sanitized.keys():
			if not _desk_postit_positions.has(key_var):
				changed = true
				break
			var next_pos: Vector2 = sanitized[key_var] as Vector2
			var prev_pos: Vector2 = _desk_postit_positions[key_var] as Vector2
			if not next_pos.is_equal_approx(prev_pos):
				changed = true
				break
	if changed:
		_desk_postit_positions = sanitized
		_dirty = true


func get_desk_postit_positions() -> Dictionary:
	return _desk_postit_positions.duplicate(true)


func set_desk_lectern_pulled(pulled: bool) -> void:
	if _desk_lectern_pulled != pulled:
		_desk_lectern_pulled = pulled
		_dirty = true


func is_desk_lectern_pulled() -> bool:
	return _desk_lectern_pulled


func mark_dirty() -> void:
	_dirty = true


func is_dirty() -> bool:
	return _dirty


func clear() -> void:
	_entries.clear()
	_desk_postit_positions.clear()
	_desk_lectern_pulled = false
	_dirty = true


func _load_single_file(path: String) -> int:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()

	var raw_text: String = file.get_as_text()
	file.close()

	if raw_text.strip_edges().is_empty():
		return ERR_PARSE_ERROR

	var json: JSON = JSON.new()
	if json.parse(raw_text) != OK:
		return ERR_PARSE_ERROR

	if not (json.data is Dictionary):
		return ERR_INVALID_DATA

	var root: Dictionary = json.data as Dictionary
	var raw_entries_var: Variant = root.get("entries", null)
	if not (raw_entries_var is Dictionary):
		return ERR_INVALID_DATA

	var sanitized_entries: Dictionary = {}
	var raw_entries: Dictionary = raw_entries_var as Dictionary
	for key_var: Variant in raw_entries.keys():
		var src_id: String = str(key_var).strip_edges()
		if src_id.is_empty():
			continue
		var entry_var: Variant = raw_entries[key_var]
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var total_items: int = maxi(_read_int(entry.get("total_items", 0)), 0)
		var page_index: int = _clamp_page_index(_read_int(entry.get("last_page_index", 0)), total_items)
		var progress: float = clampf(_read_float(entry.get("progress", _compute_progress(page_index, total_items))), 0.0, 1.0)
		sanitized_entries[src_id] = {
			"last_locator": str(entry.get("last_locator", "")).strip_edges(),
			"last_page_index": page_index,
			"total_items": total_items,
			"progress": progress,
			"open_count": maxi(_read_int(entry.get("open_count", 0)), 0),
			"last_opened_at": maxi(_read_int(entry.get("last_opened_at", 0)), 0),
			"favorite": bool(entry.get("favorite", false)),
		}

	_entries = sanitized_entries
	var raw_positions_var: Variant = root.get("desk_postit_positions", null)
	if raw_positions_var is Dictionary:
		_desk_postit_positions = _sanitize_desk_postit_positions(raw_positions_var as Dictionary)
	else:
		_desk_postit_positions = {}
	var raw_lectern_var: Variant = root.get("desk_lectern_pulled", false)
	_desk_lectern_pulled = bool(raw_lectern_var) if raw_lectern_var is bool else false
	_dirty = false
	return OK


static func _sanitize_desk_postit_positions(raw_positions: Dictionary) -> Dictionary:
	var sanitized: Dictionary = {}
	for key_var: Variant in raw_positions.keys():
		var color_key: String = str(key_var).strip_edges().to_lower()
		if not PostitQuery.VALID_COLORS.has(color_key):
			continue
		var val: Variant = raw_positions[key_var]
		if val is Vector2:
			var vec: Vector2 = val as Vector2
			if not (is_nan(vec.x) or is_inf(vec.x) or is_nan(vec.y) or is_inf(vec.y)):
				sanitized[color_key] = vec
		elif val is Dictionary:
			var dict_val: Dictionary = val as Dictionary
			if not dict_val.has("x") or not dict_val.has("z"):
				continue
			var x_val: float = _read_float(dict_val.get("x", 0.0))
			var z_val: float = _read_float(dict_val.get("z", 0.0))
			if not (is_nan(x_val) or is_inf(x_val) or is_nan(z_val) or is_inf(z_val)):
				sanitized[color_key] = Vector2(x_val, z_val)
	return sanitized


static func _clamp_page_index(page_index: int, total_items: int) -> int:
	if total_items <= 0:
		return 0
	return clampi(page_index, 0, total_items - 1)


static func _compute_progress(page_index: int, total_items: int) -> float:
	if total_items <= 0:
		return 0.0
	var clamped_page: int = clampi(page_index, 0, total_items - 1)
	return clampf(float(clamped_page + 1) / float(total_items), 0.0, 1.0)


static func _read_int(value: Variant) -> int:
	if value is int:
		return value as int
	if value is float:
		return int(value as float)
	return 0


static func _read_float(value: Variant) -> float:
	if value is float:
		return value as float
	if value is int:
		return float(value as int)
	return 0.0
