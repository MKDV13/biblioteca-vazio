class_name MengerExpeditionStore
extends RefCounted

const DEFAULT_STORE_PATH: String = "user://menger_expedition.json"
const SCHEMA_VERSION: String = "1.0.0"

var extracted_relic_ids: Array[String] = []
var read_relic_ids: Array[String] = []
var pedestal_letter_claimed: bool = false
var max_depth_reached: int = 0
var total_extractions: int = 0
var total_rearchives: int = 0
var total_sectors_visited: int = 0
var last_error: String = ""


func reset() -> void:
	extracted_relic_ids.clear()
	read_relic_ids.clear()
	pedestal_letter_claimed = false
	max_depth_reached = 0
	total_extractions = 0
	total_rearchives = 0
	total_sectors_visited = 0
	last_error = ""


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
			last_error = "Primary store is missing; backup rejected: %s" % backup_error
			return false
		last_error = "Store file does not exist: %s" % clean_path
		return false

	if _load_single_file(clean_path):
		return true
	var primary_error: String = last_error
	var backup_path: String = clean_path + CatalogRepository.BACKUP_SUFFIX
	if FileAccess.file_exists(backup_path) and _load_single_file(backup_path):
		return true
	var backup_error: String = last_error if FileAccess.file_exists(backup_path) else "Backup file is missing."
	reset()
	last_error = "Store rejected (%s); %s" % [primary_error, backup_error]
	return false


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
		last_error = "Atomic store write failed (code %d)." % write_err
		return false
	last_error = ""
	return true


func has_relic(relic_id: String) -> bool:
	return extracted_relic_ids.has(relic_id.strip_edges())


func has_tuning_fork() -> bool:
	return has_relic(MengerRelicCatalog.ID_TUNING_FORK)


func is_pedestal_letter_claimed() -> bool:
	return pedestal_letter_claimed


func claim_pedestal_letter() -> bool:
	if pedestal_letter_claimed:
		return false
	pedestal_letter_claimed = true
	if not extracted_relic_ids.has(MengerRelicCatalog.ID_TUNING_FORK):
		extracted_relic_ids.append(MengerRelicCatalog.ID_TUNING_FORK)
	last_error = ""
	return true


func has_amber_loupe() -> bool:
	return has_relic(MengerRelicCatalog.ID_AMBER_LOUPE)


func has_codex() -> bool:
	return has_relic(MengerRelicCatalog.ID_CODEX)


func get_extracted_relic_ids() -> Array[String]:
	return extracted_relic_ids.duplicate()


func get_extracted_slip_ids() -> Array[String]:
	var slips: Array[String] = []
	for relic_id: String in extracted_relic_ids:
		if str(MengerRelicCatalog.get_relic_by_id(relic_id).get("kind", "")) == "slip":
			slips.append(relic_id)
	return slips


func record_extraction(
	relic_ids: Array[String],
	max_depth: int,
	sectors_visited: int = 0
) -> Array[String]:
	var added: Array[String] = []
	for raw_id: String in relic_ids:
		var relic_id: String = raw_id.strip_edges()
		if MengerRelicCatalog.get_relic_by_id(relic_id).is_empty() or extracted_relic_ids.has(relic_id):
			continue
		extracted_relic_ids.append(relic_id)
		added.append(relic_id)
	total_extractions += 1
	_update_run_totals(max_depth, sectors_visited)
	last_error = ""
	return added


func record_rearchive(max_depth: int, sectors_visited: int = 0) -> void:
	total_rearchives += 1
	_update_run_totals(max_depth, sectors_visited)
	last_error = ""


func mark_relic_read(relic_id: String) -> bool:
	var clean_id: String = relic_id.strip_edges()
	if not has_relic(clean_id) or not MengerRelicCatalog.is_readable_relic(clean_id):
		return false
	if read_relic_ids.has(clean_id):
		return false
	read_relic_ids.append(clean_id)
	last_error = ""
	return true


func to_dict() -> Dictionary:
	return {
		"schema_version": SCHEMA_VERSION,
		"extracted_relic_ids": extracted_relic_ids.duplicate(),
		"read_relic_ids": read_relic_ids.duplicate(),
		"pedestal_letter_claimed": pedestal_letter_claimed,
		"max_depth_reached": max_depth_reached,
		"total_extractions": total_extractions,
		"total_rearchives": total_rearchives,
		"total_sectors_visited": total_sectors_visited,
	}


func _update_run_totals(max_depth: int, sectors_visited: int) -> void:
	max_depth_reached = maxi(max_depth_reached, maxi(max_depth, 0))
	total_sectors_visited += maxi(sectors_visited, 0)


func _load_single_file(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		last_error = "Could not open store (code %d)." % FileAccess.get_open_error()
		return false
	var raw_text: String = file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		last_error = "Store JSON is empty."
		return false

	var parser: JSON = JSON.new()
	if parser.parse(raw_text) != OK:
		last_error = "Store JSON is invalid at line %d: %s" % [
			parser.get_error_line(),
			parser.get_error_message(),
		]
		return false
	if not (parser.data is Dictionary):
		last_error = "Store root must be a JSON object."
		return false
	var root: Dictionary = parser.data as Dictionary
	if str(root.get("schema_version", "")) != SCHEMA_VERSION:
		last_error = "Unsupported schema_version '%s'; expected '%s'." % [
			str(root.get("schema_version", "")),
			SCHEMA_VERSION,
		]
		return false

	var extracted_var: Variant = root.get("extracted_relic_ids", null)
	var read_var: Variant = root.get("read_relic_ids", null)
	if not (extracted_var is Array) or not (read_var is Array):
		last_error = "Store relic ID fields must be arrays."
		return false
	var pedestal_letter_claimed_var: Variant = root.get("pedestal_letter_claimed", false)
	if not (pedestal_letter_claimed_var is bool):
		last_error = "Store pedestal_letter_claimed field must be a boolean."
		return false
	var max_depth_var: Variant = root.get("max_depth_reached", null)
	var extractions_var: Variant = root.get("total_extractions", null)
	var rearchives_var: Variant = root.get("total_rearchives", null)
	var visited_var: Variant = root.get("total_sectors_visited", null)
	if not (
		_is_nonnegative_integer(max_depth_var)
		and _is_nonnegative_integer(extractions_var)
		and _is_nonnegative_integer(rearchives_var)
		and _is_nonnegative_integer(visited_var)
	):
		last_error = "Store counters must be non-negative integers."
		return false

	var loaded_extracted: Array[String] = _sanitize_relic_ids(extracted_var as Array)
	var loaded_read: Array[String] = _sanitize_relic_ids(read_var as Array)
	var extracted_lookup: Dictionary = {}
	for relic_id: String in loaded_extracted:
		extracted_lookup[relic_id] = true
	var valid_read: Array[String] = []
	for relic_id: String in loaded_read:
		if MengerRelicCatalog.is_readable_relic(relic_id) and extracted_lookup.has(relic_id):
			valid_read.append(relic_id)

	extracted_relic_ids = loaded_extracted
	read_relic_ids = []
	for raw_id: Variant in read_var as Array:
		if not (raw_id is String):
			continue
		var read_id: String = (raw_id as String).strip_edges()
		if valid_read.has(read_id) and not read_relic_ids.has(read_id):
			read_relic_ids.append(read_id)
	max_depth_reached = int(max_depth_var)
	total_extractions = int(extractions_var)
	total_rearchives = int(rearchives_var)
	total_sectors_visited = int(visited_var)
	pedestal_letter_claimed = bool(pedestal_letter_claimed_var)
	last_error = ""
	return true


func _sanitize_relic_ids(raw_ids: Array) -> Array[String]:
	var result: Array[String] = []
	for raw_id: Variant in raw_ids:
		if not (raw_id is String):
			continue
		var relic_id: String = (raw_id as String).strip_edges()
		if (
			relic_id.is_empty()
			or MengerRelicCatalog.get_relic_by_id(relic_id).is_empty()
			or result.has(relic_id)
		):
			continue
		result.append(relic_id)
	return result


static func _is_nonnegative_integer(value: Variant) -> bool:
	if value is int:
		return int(value) >= 0
	if value is float:
		var number: float = float(value)
		return not (is_nan(number) or is_inf(number)) and number >= 0.0 and is_equal_approx(number, roundf(number))
	return false
