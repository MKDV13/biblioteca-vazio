class_name MengerExpeditionState
extends RefCounted

enum AnomalyType {
	ANOMALY_NONE = 0,
	ANOMALY_PILLAR_SKEW = 1,
	ANOMALY_IMPOSSIBLE_COORD = 2,
	ANOMALY_ACOUSTIC_DISSONANCE = 3,
	ANOMALY_SLATE_INVERSION = 4,
	ANOMALY_DEAD_GLOW = 5,
}

const ANOMALY_NONE: int = AnomalyType.ANOMALY_NONE
const ANOMALY_PILLAR_SKEW: int = AnomalyType.ANOMALY_PILLAR_SKEW
const ANOMALY_IMPOSSIBLE_COORD: int = AnomalyType.ANOMALY_IMPOSSIBLE_COORD
const ANOMALY_ACOUSTIC_DISSONANCE: int = AnomalyType.ANOMALY_ACOUSTIC_DISSONANCE
const ANOMALY_SLATE_INVERSION: int = AnomalyType.ANOMALY_SLATE_INVERSION
const ANOMALY_DEAD_GLOW: int = AnomalyType.ANOMALY_DEAD_GLOW

const PULSE_COOLDOWN_BASE_SEC: float = 3.2
const PULSE_COOLDOWN_FORK_SEC: float = 1.8
const PULSE_WAVE_RADIUS_BASE: float = 18.0
const PULSE_WAVE_RADIUS_FORK: float = 26.0

var active: bool = false
var run_seed: int = 0
var dread_stage: int = ArchivalDreadState.SessionStage.STAGE_0_ORDINARY
var sector: Vector2i = Vector2i.ZERO
var previous_sector: Vector2i = Vector2i.ZERO
var entry_dir: Vector2i = Vector2i.ZERO
var depth: int = 0
var max_depth_this_run: int = 0
var sectors_visited_count: int = 0
var carried_relic_ids: Array[String] = []
var owned_relic_ids: Array[String] = []
var collected_sectors: Dictionary = {}
var neutralized_sectors: Dictionary = {}
var pulse_cooldown_remaining: float = 0.0

var _cached_sector_info: Dictionary = {}
var _cached_sector_valid: bool = false
var _cached_sector_coord: Vector2i = Vector2i.ZERO
var _cached_sector_prev: Vector2i = Vector2i.ZERO
var _cached_sector_neutralized: bool = false
var _cached_sector_collected: bool = false


func _invalidate_sector_cache() -> void:
	_cached_sector_valid = false
	_cached_sector_info = {}


func begin_expedition(
	seed: int,
	dread_stage_value: int,
	owned_ids: Array[String]
) -> Dictionary:
	active = true
	run_seed = seed
	dread_stage = clampi(
		dread_stage_value,
		ArchivalDreadState.SessionStage.STAGE_0_ORDINARY,
		ArchivalDreadState.SessionStage.STAGE_3_CATALOGED_READER
	)
	sector = Vector2i.ZERO
	previous_sector = Vector2i.ZERO
	entry_dir = Vector2i.ZERO
	depth = 0
	max_depth_this_run = 0
	sectors_visited_count = 0
	carried_relic_ids.clear()
	owned_relic_ids.clear()
	for relic_id: String in owned_ids:
		var clean_id: String = relic_id.strip_edges()
		if not MengerRelicCatalog.get_relic_by_id(clean_id).is_empty() and not owned_relic_ids.has(clean_id):
			owned_relic_ids.append(clean_id)
	collected_sectors.clear()
	neutralized_sectors.clear()
	pulse_cooldown_remaining = 0.0
	_invalidate_sector_cache()
	return get_debug_snapshot()


func evaluate_sector(coord: Vector2i) -> Dictionary:
	var coord_key: String = _coord_key(coord)
	var is_neutralized: bool = neutralized_sectors.has(coord_key)
	var is_collected: bool = collected_sectors.has(coord_key)
	if (
		coord == sector
		and _cached_sector_valid
		and _cached_sector_coord == coord
		and _cached_sector_prev == previous_sector
		and _cached_sector_neutralized == is_neutralized
		and _cached_sector_collected == is_collected
	):
		return _cached_sector_info.duplicate()

	if coord == Vector2i.ZERO:
		var anchor_info: Dictionary = {
			"coord": Vector2i.ZERO,
			"display_coord": "0·0",
			"depth": 0,
			"is_anchor": true,
			"anomaly": ANOMALY_NONE,
			"anomaly_active": false,
			"has_relic": false,
			"relic_id": "",
			"niche_anchor_index": -1,
			"skew_pillar_index": -1,
		}
		if coord == sector:
			_cached_sector_info = anchor_info.duplicate()
			_cached_sector_coord = coord
			_cached_sector_prev = previous_sector
			_cached_sector_neutralized = is_neutralized
			_cached_sector_collected = is_collected
			_cached_sector_valid = true
		return anchor_info

	var sector_depth: int = absi(coord.x) + absi(coord.y)
	var anomaly: int = _select_anomaly(coord, sector_depth)
	var anomaly_active: bool = anomaly != ANOMALY_NONE and not is_neutralized
	var display_coord: String = "%d·%d" % [coord.x, coord.y]
	if anomaly_active and anomaly == ANOMALY_IMPOSSIBLE_COORD:
		if previous_sector != coord:
			display_coord = "%d·%d" % [previous_sector.x, previous_sector.y]
		else:
			display_coord = "%d·%d" % [-coord.y, -coord.x]
		if display_coord == "%d·%d" % [coord.x, coord.y]:
			display_coord = "%d·%d" % [coord.x + 1, coord.y]

	var relic_id: String = ""
	var niche_index: int = -1
	if not is_collected:
		var eligible: Array[Dictionary] = MengerRelicCatalog.get_eligible_relics_for_depth(
			sector_depth,
			owned_relic_ids,
			carried_relic_ids
		)
		if not eligible.is_empty():
			var relic_hash: int = _sector_hash(coord, 311)
			relic_id = str(eligible[posmod(relic_hash, eligible.size())]["id"])
			var anchors: Array[Dictionary] = MengerSpongeMath.get_relic_niche_anchors()
			niche_index = posmod(_sector_hash(coord, 733), anchors.size())

	var skew_index: int = -1
	if anomaly == ANOMALY_PILLAR_SKEW:
		var pillars: PackedInt32Array = MengerSpongeMath.get_skewable_corner_pillar_indices()
		if not pillars.is_empty():
			skew_index = pillars[posmod(_sector_hash(coord, 997), pillars.size())]

	var info: Dictionary = {
		"coord": coord,
		"display_coord": display_coord,
		"depth": sector_depth,
		"is_anchor": false,
		"anomaly": anomaly,
		"anomaly_active": anomaly_active,
		"has_relic": not relic_id.is_empty(),
		"relic_id": relic_id,
		"niche_anchor_index": niche_index,
		"skew_pillar_index": skew_index,
	}
	if coord == sector:
		_cached_sector_info = info.duplicate()
		_cached_sector_coord = coord
		_cached_sector_prev = previous_sector
		_cached_sector_neutralized = is_neutralized
		_cached_sector_collected = is_collected
		_cached_sector_valid = true
	return info


func step_sector_transition(delta_x: int, delta_z: int) -> Dictionary:
	var step: Vector2i = Vector2i(delta_x, delta_z)
	if step == Vector2i.ZERO:
		return {"outcome": "noop"}
	if not active:
		return {"outcome": "inactive"}

	var current_info: Dictionary = evaluate_sector(sector)
	if bool(current_info.get("anomaly_active", false)):
		var old_sector: Vector2i = sector
		if step == -entry_dir and entry_dir != Vector2i.ZERO:
			neutralized_sectors[_coord_key(old_sector)] = true
			sector = previous_sector
			depth = absi(sector.x) + absi(sector.y)
			entry_dir = Vector2i.ZERO
			_invalidate_sector_cache()
			return {
				"outcome": "anomaly_retreat_ok",
				"neutralized_coord": old_sector,
				"sector": sector,
				"sector_info": evaluate_sector(sector),
			}

		var lost_ids: Array[String] = carried_relic_ids.duplicate()
		carried_relic_ids.clear()
		sector = Vector2i.ZERO
		depth = 0
		previous_sector = Vector2i.ZERO
		entry_dir = Vector2i.ZERO
		_invalidate_sector_cache()
		return {
			"outcome": "rearchived",
			"lost_relic_ids": lost_ids,
			"from_sector": old_sector,
			"sector": Vector2i.ZERO,
			"sector_info": evaluate_sector(Vector2i.ZERO),
		}

	var next_sector: Vector2i = sector + step
	previous_sector = sector
	sector = next_sector
	entry_dir = step
	depth = absi(sector.x) + absi(sector.y)
	max_depth_this_run = maxi(max_depth_this_run, depth)
	sectors_visited_count += 1
	_invalidate_sector_cache()
	return {
		"outcome": "entered_sector",
		"sector": sector,
		"sector_info": evaluate_sector(sector),
	}


func collect_current_sector_relic() -> Dictionary:
	var info: Dictionary = evaluate_sector(sector)
	var relic_id: String = str(info.get("relic_id", ""))
	var key: String = _coord_key(sector)
	if not active or relic_id.is_empty() or collected_sectors.has(key):
		return {
			"collected": false,
			"relic_id": "",
			"carried_count": carried_relic_ids.size(),
		}
	collected_sectors[key] = true
	if not carried_relic_ids.has(relic_id):
		carried_relic_ids.append(relic_id)
	_invalidate_sector_cache()
	return {
		"collected": true,
		"relic_id": relic_id,
		"carried_count": carried_relic_ids.size(),
	}


func trigger_acoustic_pulse(has_tuning_fork: bool, has_amber_loupe: bool) -> Dictionary:
	var info: Dictionary = evaluate_sector(sector)
	var anomalous: bool = bool(info.get("anomaly_active", false))
	if not has_tuning_fork:
		return {
			"triggered": false,
			"reason": "no_tuning_fork",
			"cooldown_remaining": pulse_cooldown_remaining,
			"is_anomalous": anomalous,
			"cue_variant": "",
			"highlight_seams": false,
			"niche_hint_dir": Vector2i.ZERO,
			"distance_to_anchor": -1,
			"wave_radius": PULSE_WAVE_RADIUS_BASE,
		}
	if pulse_cooldown_remaining > 0.0 or not active:
		return {
			"triggered": false,
			"cooldown_remaining": pulse_cooldown_remaining,
			"is_anomalous": anomalous,
			"cue_variant": "",
			"highlight_seams": false,
			"niche_hint_dir": Vector2i.ZERO,
			"distance_to_anchor": -1,
			"wave_radius": PULSE_WAVE_RADIUS_FORK if has_tuning_fork else PULSE_WAVE_RADIUS_BASE,
		}

	pulse_cooldown_remaining = PULSE_COOLDOWN_FORK_SEC if has_tuning_fork else PULSE_COOLDOWN_BASE_SEC
	var niche_hint: Vector2i = Vector2i.ZERO
	if has_tuning_fork and bool(info.get("has_relic", false)):
		var hint_directions: Array[Vector2i] = [
			Vector2i.LEFT,
			Vector2i.RIGHT,
			Vector2i.UP,
			Vector2i.DOWN,
		]
		var anchor_index: int = int(info.get("niche_anchor_index", -1))
		if anchor_index >= 0 and anchor_index < hint_directions.size():
			niche_hint = hint_directions[anchor_index]
	return {
		"triggered": true,
		"cooldown_remaining": pulse_cooldown_remaining,
		"is_anomalous": anomalous,
		"cue_variant": "pulse_anomalous" if anomalous else ("pulse_tuning_fork" if has_tuning_fork else "pulse_clean"),
		"highlight_seams": has_amber_loupe,
		"niche_hint_dir": niche_hint,
		"distance_to_anchor": absi(sector.x) + absi(sector.y) if has_amber_loupe else -1,
		"wave_radius": PULSE_WAVE_RADIUS_FORK if has_tuning_fork else PULSE_WAVE_RADIUS_BASE,
	}


func extract_at_anchor() -> Dictionary:
	if not active or sector != Vector2i.ZERO:
		return {"extracted": false}
	var result: Dictionary = {
		"extracted": true,
		"relic_ids": carried_relic_ids.duplicate(),
		"max_depth": max_depth_this_run,
		"sectors_visited": sectors_visited_count,
	}
	active = false
	carried_relic_ids.clear()
	_invalidate_sector_cache()
	return result


func abort_expedition() -> Dictionary:
	var discarded: Array[String] = carried_relic_ids.duplicate()
	active = false
	sector = Vector2i.ZERO
	previous_sector = Vector2i.ZERO
	entry_dir = Vector2i.ZERO
	depth = 0
	max_depth_this_run = 0
	sectors_visited_count = 0
	carried_relic_ids.clear()
	owned_relic_ids.clear()
	collected_sectors.clear()
	neutralized_sectors.clear()
	pulse_cooldown_remaining = 0.0
	_invalidate_sector_cache()
	return {"aborted": true, "discarded_relic_ids": discarded}


func tick(delta: float) -> void:
	if is_nan(delta) or is_inf(delta) or delta <= 0.0:
		return
	pulse_cooldown_remaining = maxf(0.0, pulse_cooldown_remaining - delta)


func get_hud_snapshot(has_amber_loupe: bool, has_tuning_fork: bool = false) -> Dictionary:
	var info: Dictionary = evaluate_sector(sector)
	var snapshot: Dictionary = {
		"active": active,
		"coord": sector,
		"display_coord": str(info.get("display_coord", "0·0")),
		"depth": depth,
		"carried_count": carried_relic_ids.size(),
		"has_relic": bool(info.get("has_relic", false)),
		"anomaly_active": bool(info.get("anomaly_active", false)),
		"pulse_cooldown_remaining": pulse_cooldown_remaining,
		"has_tuning_fork": has_tuning_fork,
	}
	if has_amber_loupe:
		snapshot["distance_to_anchor"] = absi(sector.x) + absi(sector.y)
	return snapshot


func get_debug_snapshot() -> Dictionary:
	return {
		"active": active,
		"run_seed": run_seed,
		"dread_stage": dread_stage,
		"sector": sector,
		"previous_sector": previous_sector,
		"entry_dir": entry_dir,
		"depth": depth,
		"max_depth_this_run": max_depth_this_run,
		"sectors_visited_count": sectors_visited_count,
		"carried_relic_ids": carried_relic_ids.duplicate(),
		"owned_relic_ids": owned_relic_ids.duplicate(),
		"collected_sectors": collected_sectors.duplicate(true),
		"neutralized_sectors": neutralized_sectors.duplicate(true),
		"pulse_cooldown_remaining": pulse_cooldown_remaining,
	}


func _select_anomaly(coord: Vector2i, sector_depth: int) -> int:
	var chance: float = clampf(0.26 + float(sector_depth) * 0.045 + float(dread_stage) * 0.035, 0.26, 0.58)
	var roll: float = float(posmod(_sector_hash(coord, 101), 10000)) / 10000.0
	if roll >= chance:
		return ANOMALY_NONE
	return 1 + posmod(_sector_hash(coord, 211), 5)


func _sector_hash(coord: Vector2i, salt: int) -> int:
	return hash("%d|%d|%d|%d|%d" % [
		run_seed,
		coord.x,
		coord.y,
		dread_stage,
		salt,
	])


static func _coord_key(coord: Vector2i) -> String:
	return "%d,%d" % [coord.x, coord.y]
