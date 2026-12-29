class_name ApocryphaStateStore
extends RefCounted

const SCHEMA_VERSION: String = "1.0.0"
const DEFAULT_PATH: String = "user://apocrypha_state.json"
const STANDALONE_ROW_LABEL: String = "Avulsos"
const STANDALONE_ROW_INDEX: int = 1000
# 6 fileiras maximas (ShelfBookGroup.MAX_SHELF_ROWS) x 12 livros confortaveis por fileira (inner_width ~1.64 m).
const BOOKS_PER_APOCRYPHA_ROW_CAPACITY: int = 12
const MAX_BOOKS_PER_APOCRYPHA_SHELF: int = ShelfBookGroup.MAX_SHELF_ROWS * BOOKS_PER_APOCRYPHA_ROW_CAPACITY
const MAX_APOCRYPHA_SHELVES_PER_CATEGORY: int = TaygetaArchitecture.APOCRYPHA_GONDOLA_SLOTS_PER_CORNER

var _path: String = DEFAULT_PATH
var _entries: Dictionary = {}
var _next_discovered_order: int = 1
var _dirty: bool = false
var _external_catalog_paths_override: Array[String] = []


func set_storage_path(path: String) -> void:
	_path = path.strip_edges()


func get_storage_path() -> String:
	return _path


func is_dirty() -> bool:
	return _dirty


func clear() -> void:
	_entries.clear()
	_next_discovered_order = 1
	_dirty = true


func load_from_file(path: String = "") -> bool:
	var target_path: String = path.strip_edges() if not path.strip_edges().is_empty() else _path
	if target_path.is_empty():
		return false

	if not FileAccess.file_exists(target_path):
		var backup_only: String = target_path + CatalogRepository.BACKUP_SUFFIX
		if FileAccess.file_exists(backup_only):
			return _load_single_file(backup_only)
		return false

	if _load_single_file(target_path):
		return true

	var backup_path: String = target_path + CatalogRepository.BACKUP_SUFFIX
	if FileAccess.file_exists(backup_path):
		return _load_single_file(backup_path)

	return false


func save_to_file(path: String = "") -> bool:
	var target_path: String = path.strip_edges() if not path.strip_edges().is_empty() else _path
	if target_path.is_empty():
		return false

	var serialized_entries: Dictionary = {}
	for key_var: Variant in _entries.keys():
		var book_id: String = str(key_var)
		serialized_entries[book_id] = (_entries[key_var] as Dictionary).duplicate(true)

	var payload: Dictionary = {
		"schema_version": SCHEMA_VERSION,
		"next_discovered_order": _next_discovered_order,
		"entries": serialized_entries,
	}
	var serialized: String = JSON.stringify(payload, "  ")
	var write_err: int = CatalogRepository.write_text_file_atomic(target_path, serialized, true)
	if write_err == OK:
		_dirty = false
		return true
	return false


func mark_discovered(book_id: String, timestamp_unix: int = -1) -> bool:
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty() or ApocryphaCatalog.get_book_by_id(clean_id).is_empty():
		return false
	if _entries.has(clean_id):
		return false

	var resolved_ts: int = timestamp_unix if timestamp_unix >= 0 else int(Time.get_unix_time_from_system())
	_entries[clean_id] = {
		"book_id": clean_id,
		"discovered_order": _next_discovered_order,
		"discovered_at_unix": resolved_ts,
		"read_count": 0,
		"completed": false,
	}
	_next_discovered_order += 1
	_dirty = true
	return true


func mark_opened(book_id: String) -> void:
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty() or ApocryphaCatalog.get_book_by_id(clean_id).is_empty():
		return
	if not _entries.has(clean_id):
		mark_discovered(clean_id)
	var entry: Dictionary = _entries[clean_id] as Dictionary
	entry["read_count"] = maxi(int(entry.get("read_count", 0)), 0) + 1
	_dirty = true


func mark_completed(book_id: String) -> void:
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty() or ApocryphaCatalog.get_book_by_id(clean_id).is_empty():
		return
	if not _entries.has(clean_id):
		mark_discovered(clean_id)
	var entry: Dictionary = _entries[clean_id] as Dictionary
	if not bool(entry.get("completed", false)):
		entry["completed"] = true
		_dirty = true


func is_discovered(book_id: String) -> bool:
	var clean_id: String = book_id.strip_edges()
	return not clean_id.is_empty() and _entries.has(clean_id)


func is_completed(book_id: String) -> bool:
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty() or not _entries.has(clean_id):
		return false
	return bool((_entries[clean_id] as Dictionary).get("completed", false))


func get_entry(book_id: String) -> Dictionary:
	var clean_id: String = book_id.strip_edges()
	if clean_id.is_empty() or not _entries.has(clean_id):
		return {}
	return (_entries[clean_id] as Dictionary).duplicate(true)


func get_discovered_count() -> int:
	return _entries.size()


func get_discovered_book_ids() -> Array[String]:
	var sortable: Array[Dictionary] = []
	for key_var: Variant in _entries.keys():
		var entry: Dictionary = _entries[key_var] as Dictionary
		sortable.append({
			"book_id": str(key_var),
			"discovered_order": int(entry.get("discovered_order", 0)),
		})
	sortable.sort_custom(
		func(a: Dictionary, b: Dictionary) -> bool:
			var oa: int = int(a["discovered_order"])
			var ob: int = int(b["discovered_order"])
			if oa != ob:
				return oa < ob
			return str(a["book_id"]) < str(b["book_id"])
	)
	var ids: Array[String] = []
	for row: Dictionary in sortable:
		ids.append(str(row["book_id"]))
	return ids


func get_undiscovered_book_ids() -> Array[String]:
	var result: Array[String] = []
	var all_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	for book_def: Dictionary in all_books:
		var book_id: String = str(book_def.get("id", "")).strip_edges()
		if not book_id.is_empty() and not _entries.has(book_id):
			result.append(book_id)
	return result


func get_active_categories() -> Array[String]:
	var active: Array[String] = []
	if _entries.is_empty():
		return active

	var present_cats: Dictionary = {}
	for key_var: Variant in _entries.keys():
		var book_def: Dictionary = ApocryphaCatalog.get_book_by_id(str(key_var))
		if book_def.is_empty():
			continue
		var cat: String = str(book_def.get("category", "")).strip_edges().to_lower()
		if not cat.is_empty():
			present_cats[cat] = true

	for cat: String in ApocryphaCatalog.ALL_CATEGORIES:
		if present_cats.has(cat):
			active.append(cat)
	return active


static func build_book_projection(
	book_id: String,
	row_label: String = "",
	row_index: int = -1,
	discovered_order: int = 0
) -> ShelfProjection:
	var book_def: Dictionary = ApocryphaCatalog.get_book_by_id(book_id)
	if book_def.is_empty():
		return null

	var clean_id: String = str(book_def.get("id", book_id)).strip_edges()
	var source_id: String = ApocryphaCatalog.make_source_id(clean_id)
	var title: String = str(book_def.get("title", clean_id))
	var subtitle: String = str(book_def.get("subtitle", ""))
	var color_hex: String = str(book_def.get("cover_color_hex", "#3A2322"))
	var pages_var: Variant = book_def.get("pages", [])
	var pages: Array = pages_var as Array if pages_var is Array else []
	var page_count: int = maxi(pages.size(), 1)

	var source: SourceRecord = SourceRecord.new(
		source_id,
		title,
		"apocrypha",
		0,
		"",
		"",
		page_count,
		"page",
		color_hex,
		subtitle
	)
	var spine_color: Color = source.get_spine_color()
	var items: Array[ShelfItem] = []

	for page_idx: int in range(pages.size()):
		var page_dict: Dictionary = pages[page_idx] as Dictionary if pages[page_idx] is Dictionary else {}
		var heading: String = str(page_dict.get("heading", Localization.t("apocrypha.page_heading_fallback", {"num": page_idx + 1})))
		var body: String = str(page_dict.get("body", ""))
		var footnote: String = str(page_dict.get("footnote", ""))
		var diagram: String = str(page_dict.get("diagram", ""))
		var locator: String = "page:%d" % (page_idx + 1)
		var anchor_id: String = "%s:p%d" % [source_id, page_idx]
		var meta: Dictionary = {
			"apocrypha_book_id": clean_id,
			"apocrypha_page_index": page_idx,
			"apocrypha_discovered_order": discovered_order,
			"apocrypha_diagram": diagram,
			"apocrypha_footnote": footnote,
		}
		if not row_label.strip_edges().is_empty():
			meta["shelf_row"] = row_label.strip_edges()
			if row_index >= 0:
				meta["shelf_row_index"] = row_index
		var anchor: AnchorRecord = AnchorRecord.new(
			anchor_id,
			source_id,
			locator,
			heading,
			"",
			body,
			["apocrifo", str(book_def.get("category", ""))],
			meta
		)
		items.append(ShelfItem.new(anchor, source, source_id, locator, heading, spine_color))

	return ShelfProjection.new(source_id, title, "apocrypha", clean_id, items)


static func get_projection_wing_slot_index(projection: ShelfProjection) -> int:
	if projection == null:
		return 0
	if projection.has_meta("wing_slot_index"):
		return clampi(int(projection.get_meta("wing_slot_index")), 0, MAX_APOCRYPHA_SHELVES_PER_CATEGORY - 1)
	if projection.has_meta("apocrypha_wing_slot_index"):
		return clampi(int(projection.get_meta("apocrypha_wing_slot_index")), 0, MAX_APOCRYPHA_SHELVES_PER_CATEGORY - 1)
	if projection.shelf_id.ends_with("_2"):
		return 1
	return 0


static func _build_apocrypha_category_projection(
	category: String,
	book_projs: Array[ShelfProjection],
	wing_slot_index: int
) -> ShelfProjection:
	var shelf_items: Array[ShelfItem] = []
	for book_proj: ShelfProjection in book_projs:
		if book_proj == null:
			continue
		for item: ShelfItem in book_proj.items:
			shelf_items.append(item)
	if shelf_items.is_empty():
		return null
	var base_id: String = ApocryphaCatalog.SOURCE_ID_PREFIX + category
	var base_label: String = ApocryphaCatalog.get_category_label(category)
	var shelf_id: String = base_id if wing_slot_index == 0 else "%s_%d" % [base_id, wing_slot_index + 1]
	var title: String = base_label if wing_slot_index == 0 else "%s II" % base_label
	var proj: ShelfProjection = ShelfProjection.new(shelf_id, title, "apocrypha", category, shelf_items)
	proj.set_meta("wing_slot_index", wing_slot_index)
	proj.set_meta("apocrypha_wing_slot_index", wing_slot_index)
	proj.set_meta("apocrypha_category", category)
	return proj


func build_apocrypha_shelf_projections(
	max_books_per_shelf: int = MAX_BOOKS_PER_APOCRYPHA_SHELF
) -> Array[ShelfProjection]:
	var projections: Array[ShelfProjection] = []
	var active_cats: Array[String] = get_active_categories()
	if active_cats.is_empty():
		return projections

	var capacity: int = maxi(max_books_per_shelf, 1)
	var discovered_ids: Array[String] = get_discovered_book_ids()

	for cat: String in active_cats:
		var series_buckets: Dictionary = {}
		var standalone_books: Array[Dictionary] = []

		for book_id: String in discovered_ids:
			var book_def: Dictionary = ApocryphaCatalog.get_book_by_id(book_id)
			if book_def.is_empty() or str(book_def.get("category", "")) != cat:
				continue
			var entry: Dictionary = _entries[book_id] as Dictionary
			var d_order: int = int(entry.get("discovered_order", 0))
			var series_id: String = str(book_def.get("series_id", "")).strip_edges()
			var record: Dictionary = {
				"book_id": book_id,
				"book_def": book_def,
				"discovered_order": d_order,
				"series_order": int(book_def.get("series_order", 0)),
			}
			if series_id.is_empty():
				standalone_books.append(record)
			else:
				if not series_buckets.has(series_id):
					var s_label: String = str(book_def.get("series_label", "")).strip_edges()
					if s_label.is_empty():
						s_label = series_id
					series_buckets[series_id] = {
						"series_id": series_id,
						"series_label": s_label,
						"min_discovered_order": d_order,
						"books": [],
					}
				var bucket: Dictionary = series_buckets[series_id] as Dictionary
				(bucket["books"] as Array).append(record)
				if d_order < int(bucket["min_discovered_order"]):
					bucket["min_discovered_order"] = d_order

		var ordered_series: Array[Dictionary] = []
		for s_key: Variant in series_buckets.keys():
			ordered_series.append(series_buckets[s_key] as Dictionary)
		ordered_series.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				var ma: int = int(a["min_discovered_order"])
				var mb: int = int(b["min_discovered_order"])
				if ma != mb:
					return ma < mb
				return str(a["series_id"]) < str(b["series_id"])
		)

		var ordered_book_projs: Array[ShelfProjection] = []

		# Séries primeiro, agrupadas na mesma prateleira e em ordem canônica (series_order)
		for row_idx: int in range(ordered_series.size()):
			var bucket: Dictionary = ordered_series[row_idx]
			var row_label: String = str(bucket["series_label"])
			var books_in_series: Array = bucket["books"] as Array
			books_in_series.sort_custom(
				func(a: Variant, b: Variant) -> bool:
					var da: Dictionary = a as Dictionary
					var db: Dictionary = b as Dictionary
					var sa: int = int(da["series_order"])
					var sb: int = int(db["series_order"])
					if sa != sb:
						return sa < sb
					return str(da["book_id"]) < str(db["book_id"])
			)
			for rec_var: Variant in books_in_series:
				var rec: Dictionary = rec_var as Dictionary
				var book_proj: ShelfProjection = build_book_projection(
					str(rec["book_id"]),
					row_label,
					row_idx,
					int(rec["discovered_order"])
				)
				if book_proj != null and not book_proj.items.is_empty():
					ordered_book_projs.append(book_proj)

		# Avulsos na sequência exata em que foram descobertos (discovered_order)
		standalone_books.sort_custom(
			func(a: Dictionary, b: Dictionary) -> bool:
				var oa: int = int(a["discovered_order"])
				var ob: int = int(b["discovered_order"])
				if oa != ob:
					return oa < ob
				return str(a["book_id"]) < str(b["book_id"])
		)
		for rec: Dictionary in standalone_books:
			var book_proj: ShelfProjection = build_book_projection(
				str(rec["book_id"]),
				Localization.t("apocrypha.standalone_row"),
				STANDALONE_ROW_INDEX,
				int(rec["discovered_order"])
			)
			if book_proj != null and not book_proj.items.is_empty():
				ordered_book_projs.append(book_proj)

		if ordered_book_projs.is_empty():
			continue

		if ordered_book_projs.size() <= capacity:
			var primary_proj: ShelfProjection = _build_apocrypha_category_projection(cat, ordered_book_projs, 0)
			if primary_proj != null:
				projections.append(primary_proj)
		else:
			var primary_books: Array[ShelfProjection] = ordered_book_projs.slice(0, capacity)
			var secondary_books: Array[ShelfProjection] = ordered_book_projs.slice(capacity)
			var primary_proj: ShelfProjection = _build_apocrypha_category_projection(cat, primary_books, 0)
			if primary_proj != null:
				projections.append(primary_proj)
			var secondary_proj: ShelfProjection = _build_apocrypha_category_projection(cat, secondary_books, 1)
			if secondary_proj != null:
				projections.append(secondary_proj)

	return projections


func _load_single_file(path: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return false
	var raw_text: String = file.get_as_text()
	file.close()
	if raw_text.strip_edges().is_empty():
		return false

	var json: JSON = JSON.new()
	if json.parse(raw_text) != OK:
		return false
	if not (json.data is Dictionary):
		return false

	var root: Dictionary = json.data as Dictionary
	if str(root.get("schema_version", "")) != SCHEMA_VERSION:
		return false
	var raw_entries_var: Variant = root.get("entries", null)
	if not (raw_entries_var is Dictionary):
		return false

	var external_paths: Array[String] = (
		_external_catalog_paths_override
		if not _external_catalog_paths_override.is_empty()
		else ApocryphaCatalog.EXTERNAL_BOOKS_PATHS
	)
	var external_catalog_available: bool = true
	for ext_path: String in external_paths:
		var ext_file: FileAccess = FileAccess.open(ext_path, FileAccess.READ)
		if ext_file == null:
			push_error("ApocryphaStateStore: falha ao abrir catálogo externo '%s' (código %d); IDs existentes preservados." % [
				ext_path,
				FileAccess.get_open_error(),
			])
			external_catalog_available = false
			break
		ext_file.close()
	if external_catalog_available and _external_catalog_paths_override.is_empty() and ApocryphaCatalog.get_external_book_count() <= 0:
		push_error("ApocryphaStateStore: catálogo externo de apócrifos indisponível ou vazio; IDs existentes preservados.")
		external_catalog_available = false

	var sanitized: Dictionary = {}
	var max_order: int = 0
	var raw_entries: Dictionary = raw_entries_var as Dictionary
	for key_var: Variant in raw_entries.keys():
		var book_id: String = str(key_var).strip_edges()
		if book_id.is_empty() or (external_catalog_available and ApocryphaCatalog.get_book_by_id(book_id).is_empty()):
			continue
		var entry_var: Variant = raw_entries[key_var]
		if not (entry_var is Dictionary):
			continue
		var entry: Dictionary = entry_var as Dictionary
		var d_order: int = maxi(_read_int(entry.get("discovered_order", 0)), 1)
		if d_order > max_order:
			max_order = d_order
		sanitized[book_id] = {
			"book_id": book_id,
			"discovered_order": d_order,
			"discovered_at_unix": maxi(_read_int(entry.get("discovered_at_unix", 0)), 0),
			"read_count": maxi(_read_int(entry.get("read_count", 0)), 0),
			"completed": bool(entry.get("completed", false)),
		}

	_entries = sanitized
	var stored_next: int = maxi(_read_int(root.get("next_discovered_order", 1)), 1)
	_next_discovered_order = maxi(stored_next, max_order + 1)
	_dirty = false
	return true


static func _read_int(value: Variant) -> int:
	if value is int:
		return value as int
	if value is float:
		return int(value as float)
	return 0
