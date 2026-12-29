class_name MengerRelicCatalog
extends RefCounted

const RELIC_COUNT: int = 8

const PRESENTATION_BOUND_BOOK: String = "bound_book"
const PRESENTATION_LOOSE_SHEET: String = "loose_sheet"

const ID_SLIP_01: String = "menger_slip_01"
const ID_SLIP_02: String = "menger_slip_02"
const ID_SLIP_03: String = "menger_slip_03"
const ID_SLIP_04: String = "menger_slip_04"
const ID_SLIP_05: String = "menger_slip_05"
const ID_TUNING_FORK: String = "menger_tool_tuning_fork"
const ID_AMBER_LOUPE: String = "menger_tool_amber_loupe"
const ID_CODEX: String = "menger_codex_sub_archive"

const DESK_SLOT_SLIP_STACK: Vector3 = Vector3(-0.68, 0.82, -0.36)
const DESK_SLOT_CODEX: Vector3 = Vector3(-0.46, 0.82, -0.36)
const DESK_SLOT_TUNING_FORK: Vector3 = Vector3(-0.56, 0.82, 0.37)
const DESK_SLOT_PEDESTAL_LETTER: Vector3 = Vector3(-0.38, 0.82, 0.38)
const DESK_SLOT_AMBER_LOUPE: Vector3 = Vector3(0.56, 0.82, 0.37)

const _RELICS: Array[Dictionary] = [
	{"id": ID_SLIP_01, "kind": "slip", "min_depth": 1, "clue_anomaly": "pillar_skew"},
	{"id": ID_SLIP_02, "kind": "slip", "min_depth": 2, "clue_anomaly": "impossible_coord"},
	{"id": ID_SLIP_03, "kind": "slip", "min_depth": 3, "clue_anomaly": "acoustic_dissonance"},
	{"id": ID_SLIP_04, "kind": "slip", "min_depth": 4, "clue_anomaly": "slate_inversion"},
	{"id": ID_SLIP_05, "kind": "slip", "min_depth": 5, "clue_anomaly": "dead_glow"},
	{"id": ID_TUNING_FORK, "kind": "tool", "min_depth": 2, "origin": "pedestal"},
	{"id": ID_AMBER_LOUPE, "kind": "tool", "min_depth": 4},
	{"id": ID_CODEX, "kind": "codex", "min_depth": 6},
]


static func get_all_relics() -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for relic: Dictionary in _RELICS:
		result.append(relic.duplicate(true))
	return result


static func get_relic_by_id(relic_id: String) -> Dictionary:
	var clean_id: String = relic_id.strip_edges()
	for relic: Dictionary in _RELICS:
		if str(relic["id"]) == clean_id:
			return relic.duplicate(true)
	return {}


static func is_readable_relic(relic_id: String) -> bool:
	var relic: Dictionary = get_relic_by_id(relic_id)
	if relic.is_empty():
		return false
	var kind: String = str(relic.get("kind", ""))
	return kind == "slip" or kind == "codex"


static func is_loose_sheet_relic(relic_id: String) -> bool:
	var relic: Dictionary = get_relic_by_id(relic_id)
	if relic.is_empty():
		return false
	return str(relic.get("kind", "")) == "slip"


static func get_eligible_relics_for_depth(
	depth: int,
	owned_ids: Array[String],
	carried_ids: Array[String]
) -> Array[Dictionary]:
	var result: Array[Dictionary] = []
	for relic: Dictionary in _RELICS:
		var relic_id: String = str(relic["id"])
		if (
			str(relic.get("origin", "")) == "pedestal"
			or int(relic["min_depth"]) > depth
			or owned_ids.has(relic_id)
			or carried_ids.has(relic_id)
		):
			continue
		result.append(relic.duplicate(true))
	result.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var depth_a: int = int(a["min_depth"])
			var depth_b: int = int(b["min_depth"])
			if depth_a != depth_b:
				return depth_a < depth_b
			return str(a["id"]) < str(b["id"])
	)
	return result


static func build_readable_book_def(relic_id: String) -> Dictionary:
	var relic: Dictionary = get_relic_by_id(relic_id)
	if relic.is_empty() or not is_readable_relic(relic_id):
		return {}

	var clean_id: String = str(relic["id"])
	var key_prefix: String = "menger.relic.%s" % clean_id
	var pages: Array[Dictionary] = []
	for page_index: int in range(3):
		pages.append({
			"heading": Localization.t(
				"apocrypha.page_heading_fallback",
				{"num": page_index + 1}
			),
			"body": Localization.t("%s.page_%d" % [key_prefix, page_index + 1]),
			"footnote": Localization.t("%s.code" % key_prefix),
			"diagram": "",
		})

	return {
		"id": clean_id,
		"title": Localization.t("%s.title" % key_prefix),
		"subtitle": Localization.t("%s.code" % key_prefix),
		"category": ApocryphaCatalog.CATEGORY_CURIOSITIES,
		"series_id": "menger_sub_archive",
		"series_label": Localization.t("menger.relic.codex_series"),
		"series_order": int(relic.get("min_depth", 0)),
		"cover_color_hex": "#343A3B" if str(relic.get("kind", "")) == "codex" else "#6B624D",
		"cover_style": "linen",
		"spawn_mode": "desk_drop",
		"presentation_mode": PRESENTATION_LOOSE_SHEET if str(relic.get("kind", "")) == "slip" else PRESENTATION_BOUND_BOOK,
		"is_loose_sheet": str(relic.get("kind", "")) == "slip",
		"min_tension": 0.0,
		"on_open_event_id": "",
		"on_last_page_event_id": "",
		"on_last_page_action": "",
		"ambient_reading_profile": "",
		"short_label": Localization.t("%s.short_label" % key_prefix),
		"description": Localization.t("%s.desc" % key_prefix),
		"pages": pages,
	}
