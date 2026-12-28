class_name ArchivalDreadState
extends RefCounted

enum SessionStage {
	STAGE_0_ORDINARY = 0,
	STAGE_1_SUBTLE_DRIFT = 1,
	STAGE_2_ARCHIVAL_DOUBT = 2,
	STAGE_3_CATALOGED_READER = 3,
}

const STAGE_0_ORDINARY: int = SessionStage.STAGE_0_ORDINARY
const STAGE_1_SUBTLE_DRIFT: int = SessionStage.STAGE_1_SUBTLE_DRIFT
const STAGE_2_ARCHIVAL_DOUBT: int = SessionStage.STAGE_2_ARCHIVAL_DOUBT
const STAGE_3_CATALOGED_READER: int = SessionStage.STAGE_3_CATALOGED_READER

const MUTATION_DESK_STACK_ZERO_ALIGN: String = "desk_stack_zero_align"
const MUTATION_SHELF_RING_MISALIGNMENT: String = "shelf_ring_misalignment"

const MAX_ACTIVE_PERSISTENT_MUTATIONS: int = 2
const PERSISTENT_MUTATION_COOLDOWN_SEC: float = 180.0
const WINDOW_TITLE_COOLDOWN_SEC: float = 240.0
const WINDOW_TITLE_HOLD_MIN_SEC: float = 90.0
const WINDOW_TITLE_HOLD_MAX_SEC: float = 180.0
const OFF_CAMERA_DWELL_SEC: float = 1.5
const OFF_CAMERA_CHECK_INTERVAL_SEC: float = 0.5
const DEFAULT_OFF_CAMERA_MAX_DOT: float = 0.15
const DEFAULT_OFF_CAMERA_MIN_DISTANCE: float = 0.5
const SHELF_MISALIGNMENT_MIN_DEG: float = 2.0
const SHELF_MISALIGNMENT_MAX_DEG: float = 2.5

const I18N_KEY_WINDOW_TITLE_EXTRA_VOLUME: String = "dread.window_title.extra_volume"
const I18N_KEY_WINDOW_TITLE_CLOCK: String = "dread.window_title.clock"
const I18N_KEY_WINDOW_TITLE_CATALOGING: String = "dread.window_title.cataloging"
const I18N_KEY_PAGE_FOOTNOTE_CROSSREF: String = "dread.page_footnote.crossref"
const I18N_KEY_CLOCK_TIMESTAMP_LABEL: String = "dread.hud.real_clock_timestamp"

const STAGE_1_TIME_SEC: float = 480.0
const STAGE_1_BOOKS_COUNT: int = 3
const STAGE_1_BOOKS_MIN_TIME_SEC: float = 240.0

const STAGE_2_TIME_SEC: float = 900.0
const STAGE_2_BOOKS_COUNT: int = 5
const STAGE_2_BOOKS_MIN_TIME_SEC: float = 540.0
const STAGE_2_APOCRYPHA_COUNT: int = 2
const STAGE_2_APOCRYPHA_MIN_TIME_SEC: float = 360.0

const STAGE_3_TIME_SEC: float = 1500.0
const STAGE_3_BOOKS_COUNT: int = 8
const STAGE_3_BOOKS_MIN_TIME_SEC: float = 960.0

const MAX_SESSION_BOOK_HISTORY: int = 64

var _session_elapsed_sec: float = 0.0
var _stage: int = STAGE_0_ORDINARY
var _books_opened_count: int = 0
var _apocrypha_opened_count: int = 0
var _book_open_counts: Dictionary = {}
var _book_history: Array[Dictionary] = []
var _dissonance_footnote_used_books: Dictionary = {}

var _active_mutations: Dictionary = {}
var _mutation_cooldown_remaining: float = 0.0

var _window_title_cooldown_remaining: float = 0.0
var _window_title_anomaly_remaining: float = 0.0
var _window_title_anomaly_active: bool = false
var _window_title_variant_cursor: int = 0

var _off_camera_dwell_by_target: Dictionary = {}


static func _is_finite(val: float) -> bool:
	return not (is_nan(val) or is_inf(val))


static func _is_finite_vec3(v: Vector3) -> bool:
	return _is_finite(v.x) and _is_finite(v.y) and _is_finite(v.z)


static func _safe_dict_int(dict: Dictionary, key: String, fallback: int = 0) -> int:
	if not dict.has(key):
		return fallback
	var raw: Variant = dict[key]
	if raw is int:
		return raw as int
	if raw is float:
		var f: float = raw as float
		if not _is_finite(f):
			return fallback
		return int(f)
	if raw is String:
		var s: String = (raw as String).strip_edges()
		if s.is_valid_int():
			return s.to_int()
	return fallback


static func evaluate_session_stage(
	elapsed_sec: float,
	books_opened_count: int,
	apocrypha_opened_count: int
) -> int:
	var safe_elapsed: float = maxf(elapsed_sec, 0.0) if _is_finite(elapsed_sec) else 0.0
	var safe_books: int = maxi(books_opened_count, 0)
	var safe_apoc: int = maxi(apocrypha_opened_count, 0)

	if (
		safe_elapsed >= STAGE_3_TIME_SEC
		or (safe_books >= STAGE_3_BOOKS_COUNT and safe_elapsed >= STAGE_3_BOOKS_MIN_TIME_SEC)
	):
		return STAGE_3_CATALOGED_READER

	if (
		safe_elapsed >= STAGE_2_TIME_SEC
		or (safe_books >= STAGE_2_BOOKS_COUNT and safe_elapsed >= STAGE_2_BOOKS_MIN_TIME_SEC)
		or (safe_apoc >= STAGE_2_APOCRYPHA_COUNT and safe_elapsed >= STAGE_2_APOCRYPHA_MIN_TIME_SEC)
	):
		return STAGE_2_ARCHIVAL_DOUBT

	if (
		safe_elapsed >= STAGE_1_TIME_SEC
		or (safe_books >= STAGE_1_BOOKS_COUNT and safe_elapsed >= STAGE_1_BOOKS_MIN_TIME_SEC)
	):
		return STAGE_1_SUBTLE_DRIFT

	return STAGE_0_ORDINARY


static func is_target_safely_off_camera(
	cam_pos: Vector3,
	cam_forward: Vector3,
	target_pos: Vector3,
	max_forward_dot: float = DEFAULT_OFF_CAMERA_MAX_DOT,
	min_distance: float = DEFAULT_OFF_CAMERA_MIN_DISTANCE
) -> bool:
	if not (_is_finite_vec3(cam_pos) and _is_finite_vec3(cam_forward) and _is_finite_vec3(target_pos)):
		return false
	if not _is_finite(max_forward_dot) or not _is_finite(min_distance):
		return false
	if cam_forward.is_zero_approx():
		return false
	var safe_min_dist: float = maxf(min_distance, 0.001)
	var to_target: Vector3 = target_pos - cam_pos
	var dist: float = to_target.length()
	if not _is_finite(dist) or dist < safe_min_dist:
		return false
	var fwd_norm: Vector3 = cam_forward.normalized()
	var dir_norm: Vector3 = to_target / dist
	return fwd_norm.dot(dir_norm) < max_forward_dot


static func compute_shelf_misalignment_transform(
	canonical_xf: Transform3D,
	yaw_deg: float,
	has_back_to_back_twin: bool = false,
	shelf_width: float = 1.9
) -> Transform3D:
	var sign_val: float = -1.0 if (yaw_deg < 0.0 and _is_finite(yaw_deg)) else 1.0
	var raw_mag: float = absf(yaw_deg) if _is_finite(yaw_deg) else SHELF_MISALIGNMENT_MIN_DEG
	var clamped_mag: float = clampf(raw_mag, SHELF_MISALIGNMENT_MIN_DEG, SHELF_MISALIGNMENT_MAX_DEG)
	var yaw_rad: float = deg_to_rad(clamped_mag * sign_val)

	var base_basis: Basis = canonical_xf.basis.orthonormalized()
	var rotated_basis: Basis = Basis(Vector3.UP, yaw_rad) * base_basis
	var origin: Vector3 = canonical_xf.origin

	if has_back_to_back_twin:
		var safe_width: float = maxf(shelf_width, 0.1) if _is_finite(shelf_width) else 1.9
		var front_dir: Vector3 = (-base_basis.z).normalized()
		var clearance_shift: float = (safe_width * 0.5) * sin(absf(yaw_rad)) + 0.015
		origin += front_dir * clearance_shift

	return Transform3D(rotated_basis, origin)


static func format_real_clock_timestamp(
	time_dict: Dictionary,
	offset_minutes: int = 0
) -> String:
	var raw_hour: int = _safe_dict_int(time_dict, "hour", 0)
	var raw_minute: int = _safe_dict_int(time_dict, "minute", 0)
	var total_minutes: int = posmod(raw_hour * 60 + raw_minute + offset_minutes, 1440)
	var hour_24: int = int(total_minutes / 60)
	var minute_60: int = total_minutes % 60
	return "%02d:%02d" % [hour_24, minute_60]


static func resolve_dread_text(
	key: String,
	fallback_template: String,
	params: Dictionary = {}
) -> String:
	var clean_key: String = key.strip_edges()
	var resolved: String = ""
	if not clean_key.is_empty():
		var candidate: String = Localization.t(clean_key, params)
		if not candidate.is_empty() and candidate != clean_key:
			resolved = candidate
	if resolved.is_empty():
		resolved = fallback_template
		if not params.is_empty():
			for p_key: Variant in params.keys():
				resolved = resolved.replace("{%s}" % str(p_key), str(params[p_key]))
	return resolved


static func build_window_title_anomaly(
	base_title: String,
	catalog_count: int,
	stage: int,
	time_dict: Dictionary,
	variant_index: int
) -> Dictionary:
	var clean_base: String = base_title.strip_edges()
	if clean_base.is_empty():
		clean_base = "Biblioteca"
	var safe_count: int = maxi(catalog_count, 0)

	if stage < STAGE_2_ARCHIVAL_DOUBT:
		return {
			"title": clean_base,
			"i18n_key": "",
			"args": [],
			"active": false,
			"variant": -1,
		}

	var variant_count: int = 3 if stage >= STAGE_3_CATALOGED_READER else 2
	var variant: int = posmod(variant_index, variant_count)

	if variant == 0:
		var extra_count: int = safe_count + 1
		var title_0: String = resolve_dread_text(
			I18N_KEY_WINDOW_TITLE_EXTRA_VOLUME,
			"{base_title} — {count} volumes",
			{"base_title": clean_base, "count": extra_count}
		)
		return {
			"title": title_0,
			"i18n_key": I18N_KEY_WINDOW_TITLE_EXTRA_VOLUME,
			"args": [clean_base, extra_count],
			"active": true,
			"variant": 0,
		}

	if variant == 1:
		var clock_str: String = format_real_clock_timestamp(time_dict, 0)
		var title_1: String = resolve_dread_text(
			I18N_KEY_WINDOW_TITLE_CLOCK,
			"{base_title} — {time}",
			{"base_title": clean_base, "time": clock_str}
		)
		return {
			"title": title_1,
			"i18n_key": I18N_KEY_WINDOW_TITLE_CLOCK,
			"args": [clean_base, clock_str],
			"active": true,
			"variant": 1,
		}

	var title_2: String = resolve_dread_text(
		I18N_KEY_WINDOW_TITLE_CATALOGING,
		"{base_title} — Registro em curso",
		{"base_title": clean_base}
	)
	return {
		"title": title_2,
		"i18n_key": I18N_KEY_WINDOW_TITLE_CATALOGING,
		"args": [clean_base],
		"active": true,
		"variant": 2,
	}


static func resolve_false_save_timestamp_text(
	stage: int,
	time_dict: Dictionary
) -> String:
	if stage < STAGE_1_SUBTLE_DRIFT:
		return ""
	var offset_minutes: int = 2 if stage >= STAGE_2_ARCHIVAL_DOUBT else 0
	var clock_str: String = format_real_clock_timestamp(time_dict, offset_minutes)
	return resolve_dread_text(
		I18N_KEY_CLOCK_TIMESTAMP_LABEL,
		"Última leitura registrada: {time}",
		{"time": clock_str}
	)


func reset_session() -> void:
	_session_elapsed_sec = 0.0
	_stage = STAGE_0_ORDINARY
	_books_opened_count = 0
	_apocrypha_opened_count = 0
	_book_open_counts.clear()
	_book_history.clear()
	_dissonance_footnote_used_books.clear()
	_active_mutations.clear()
	_mutation_cooldown_remaining = 0.0
	_window_title_cooldown_remaining = 0.0
	_window_title_anomaly_remaining = 0.0
	_window_title_anomaly_active = false
	_window_title_variant_cursor = 0
	_off_camera_dwell_by_target.clear()


func advance_session(delta: float, enabled: bool = true) -> int:
	if not enabled or not _is_finite(delta) or delta <= 0.0:
		return _stage

	_session_elapsed_sec += delta
	if _mutation_cooldown_remaining > 0.0:
		_mutation_cooldown_remaining = maxf(0.0, _mutation_cooldown_remaining - delta)
	if _window_title_cooldown_remaining > 0.0:
		_window_title_cooldown_remaining = maxf(0.0, _window_title_cooldown_remaining - delta)
	if _window_title_anomaly_active and _window_title_anomaly_remaining > 0.0:
		_window_title_anomaly_remaining = maxf(0.0, _window_title_anomaly_remaining - delta)

	var evaluated: int = evaluate_session_stage(
		_session_elapsed_sec,
		_books_opened_count,
		_apocrypha_opened_count
	)
	if evaluated > _stage:
		_stage = evaluated
	return _stage


func record_book_opened(
	book_id: String,
	book_title: String,
	is_apocrypha: bool,
	session_sec: float = -1.0
) -> void:
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty():
		return
	var clean_title: String = book_title.strip_edges()
	if clean_title.is_empty():
		clean_title = clean_id

	var eff_time: float = _session_elapsed_sec
	if _is_finite(session_sec) and session_sec >= 0.0:
		eff_time = session_sec
		if eff_time > _session_elapsed_sec:
			_session_elapsed_sec = eff_time

	_books_opened_count += 1
	if is_apocrypha:
		_apocrypha_opened_count += 1
	_book_open_counts[clean_id] = int(_book_open_counts.get(clean_id, 0)) + 1

	_book_history.append({
		"book_id": clean_id,
		"title": clean_title,
		"is_apocrypha": is_apocrypha,
		"session_sec": eff_time,
	})
	while _book_history.size() > MAX_SESSION_BOOK_HISTORY:
		_book_history.remove_at(0)

	var evaluated: int = evaluate_session_stage(
		_session_elapsed_sec,
		_books_opened_count,
		_apocrypha_opened_count
	)
	if evaluated > _stage:
		_stage = evaluated


func resolve_page_dissonance_footnote(
	book_id: String,
	is_apocrypha: bool,
	ignore_stage_gate: bool = false,
	consume: bool = true
) -> Dictionary:
	var inactive: Dictionary = {
		"active": false,
		"i18n_key": "",
		"referenced_book_id": "",
		"referenced_title": "",
		"fallback_text": "",
	}
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty():
		return inactive
	if not ignore_stage_gate and _stage < STAGE_2_ARCHIVAL_DOUBT:
		return inactive
	if not is_apocrypha:
		return inactive
	if get_book_open_count(clean_id) < 2:
		return inactive
	if _dissonance_footnote_used_books.has(clean_id):
		return inactive

	var ref_id: String = ""
	var ref_title: String = ""
	for i: int in range(_book_history.size() - 1, -1, -1):
		var entry: Dictionary = _book_history[i]
		var other_id: String = str(entry.get("book_id", "")).strip_edges()
		var other_title: String = str(entry.get("title", "")).strip_edges()
		if not other_id.is_empty() and other_id != clean_id and not other_title.is_empty():
			ref_id = other_id
			ref_title = other_title
			break

	if ref_id.is_empty() or ref_title.is_empty():
		return inactive

	if consume:
		_dissonance_footnote_used_books[clean_id] = true

	var footnote_text: String = resolve_dread_text(
		I18N_KEY_PAGE_FOOTNOTE_CROSSREF,
		"Ref. cruzada: {title}",
		{"title": ref_title}
	)
	return {
		"active": true,
		"i18n_key": I18N_KEY_PAGE_FOOTNOTE_CROSSREF,
		"referenced_book_id": ref_id,
		"referenced_title": ref_title,
		"fallback_text": footnote_text,
	}


func can_activate_mutation(mutation_id: String) -> bool:
	var clean_id: String = mutation_id.strip_edges()
	if clean_id.is_empty():
		return false
	if _active_mutations.has(clean_id):
		return false
	if _active_mutations.size() >= MAX_ACTIVE_PERSISTENT_MUTATIONS:
		return false
	if _mutation_cooldown_remaining > 0.0:
		return false
	if clean_id == MUTATION_DESK_STACK_ZERO_ALIGN:
		return _stage >= STAGE_1_SUBTLE_DRIFT
	if clean_id == MUTATION_SHELF_RING_MISALIGNMENT:
		return _stage >= STAGE_2_ARCHIVAL_DOUBT
	return false


func activate_mutation(mutation_id: String, metadata: Dictionary = {}) -> bool:
	if not can_activate_mutation(mutation_id):
		return false
	var clean_id: String = mutation_id.strip_edges()
	_active_mutations[clean_id] = {
		"activated_at_sec": _session_elapsed_sec,
		"metadata": metadata.duplicate(true),
	}
	_mutation_cooldown_remaining = PERSISTENT_MUTATION_COOLDOWN_SEC
	return true


func clear_mutation(mutation_id: String) -> bool:
	var clean_id: String = mutation_id.strip_edges()
	if not _active_mutations.has(clean_id):
		return false
	_active_mutations.erase(clean_id)
	return true


func clear_all_mutations() -> void:
	_active_mutations.clear()
	_off_camera_dwell_by_target.clear()


func has_active_mutation(mutation_id: String) -> bool:
	return _active_mutations.has(mutation_id.strip_edges())


func get_active_mutation_count() -> int:
	return _active_mutations.size()


func get_active_mutation_ids() -> Array[String]:
	var ids: Array[String] = []
	for raw_id: Variant in _active_mutations.keys():
		ids.append(str(raw_id))
	ids.sort()
	return ids


func get_mutation_cooldown_remaining() -> float:
	return _mutation_cooldown_remaining


func update_off_camera_dwell(target_id: String, is_off_camera: bool, dt: float) -> float:
	var clean_id: String = target_id.strip_edges()
	if clean_id.is_empty():
		return 0.0
	if not is_off_camera or not _is_finite(dt) or dt <= 0.0:
		if not is_off_camera:
			_off_camera_dwell_by_target.erase(clean_id)
		return float(_off_camera_dwell_by_target.get(clean_id, 0.0))
	var updated: float = float(_off_camera_dwell_by_target.get(clean_id, 0.0)) + dt
	_off_camera_dwell_by_target[clean_id] = updated
	return updated


func is_off_camera_dwell_ready(
	target_id: String,
	required_sec: float = OFF_CAMERA_DWELL_SEC
) -> bool:
	var clean_id: String = target_id.strip_edges()
	if clean_id.is_empty():
		return false
	var safe_req: float = maxf(required_sec, 0.0) if _is_finite(required_sec) else OFF_CAMERA_DWELL_SEC
	return float(_off_camera_dwell_by_target.get(clean_id, 0.0)) >= safe_req


func reset_off_camera_dwell(target_id: String = "") -> void:
	var clean_id: String = target_id.strip_edges()
	if clean_id.is_empty():
		_off_camera_dwell_by_target.clear()
	else:
		_off_camera_dwell_by_target.erase(clean_id)


func can_trigger_window_title_anomaly() -> bool:
	if _stage < STAGE_2_ARCHIVAL_DOUBT:
		return false
	if _window_title_anomaly_active:
		return false
	if _window_title_cooldown_remaining > 0.0:
		return false
	return true


func begin_window_title_anomaly(hold_sec: float) -> int:
	var safe_hold: float = clampf(
		hold_sec if _is_finite(hold_sec) else WINDOW_TITLE_HOLD_MIN_SEC,
		WINDOW_TITLE_HOLD_MIN_SEC,
		WINDOW_TITLE_HOLD_MAX_SEC
	)
	var used_variant: int = _window_title_variant_cursor
	_window_title_variant_cursor += 1
	_window_title_anomaly_active = true
	_window_title_anomaly_remaining = safe_hold
	_window_title_cooldown_remaining = WINDOW_TITLE_COOLDOWN_SEC + safe_hold
	return used_variant


func end_window_title_anomaly() -> void:
	_window_title_anomaly_active = false
	_window_title_anomaly_remaining = 0.0


func is_window_title_anomaly_active() -> bool:
	return _window_title_anomaly_active


func is_window_title_anomaly_expired() -> bool:
	return _window_title_anomaly_active and _window_title_anomaly_remaining <= 0.0


func get_window_title_cooldown_remaining() -> float:
	return _window_title_cooldown_remaining


func get_stage() -> int:
	return _stage


func get_session_elapsed_sec() -> float:
	return _session_elapsed_sec


func get_books_opened_count() -> int:
	return _books_opened_count


func get_apocrypha_opened_count() -> int:
	return _apocrypha_opened_count


func get_book_open_count(book_id: String) -> int:
	return int(_book_open_counts.get(book_id.strip_edges(), 0))


func get_session_book_history() -> Array[Dictionary]:
	var out: Array[Dictionary] = []
	for entry: Dictionary in _book_history:
		out.append(entry.duplicate(true))
	return out


func get_debug_snapshot() -> Dictionary:
	return {
		"stage": _stage,
		"session_elapsed_sec": _session_elapsed_sec,
		"books_opened_count": _books_opened_count,
		"apocrypha_opened_count": _apocrypha_opened_count,
		"active_mutations": get_active_mutation_ids(),
		"active_mutation_count": _active_mutations.size(),
		"mutation_cooldown_remaining": _mutation_cooldown_remaining,
		"window_title_anomaly_active": _window_title_anomaly_active,
		"window_title_anomaly_remaining": _window_title_anomaly_remaining,
		"window_title_cooldown_remaining": _window_title_cooldown_remaining,
		"window_title_variant_cursor": _window_title_variant_cursor,
		"history_size": _book_history.size(),
		"dissonance_footnotes_used": _dissonance_footnote_used_books.keys(),
		"off_camera_dwell": _off_camera_dwell_by_target.duplicate(true),
	}
