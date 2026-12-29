class_name BookReaderPanel
extends Control

signal closed()
signal postit_create_requested(
	source_id: String,
	locator: String,
	color: String,
	u: float,
	v: float,
	edge: String
)
signal postit_move_requested(postit_id: String, u: float, v: float, edge: String)
signal postit_edit_requested(postit_id: String, note: String, raw_tags: Array, color: String)
signal postit_delete_requested(postit_id: String)
signal page_changed(item_index: int)

const THEME_PAPER: String = "paper"
const THEME_SEPIA: String = "sepia"
const THEME_HIGH_CONTRAST: String = "high_contrast"
const THEME_IDS: Array[String] = [THEME_PAPER, THEME_SEPIA, THEME_HIGH_CONTRAST]
const THEME_LABELS: Dictionary = {
	THEME_PAPER: "Papel",
	THEME_SEPIA: "Sépia",
	THEME_HIGH_CONTRAST: "Alto Contraste",
}

const MIN_FONT_SIZE: int = 13
const MAX_FONT_SIZE: int = 24
const DEFAULT_FONT_SIZE: int = 16
const MIN_COLUMN_WIDTH: int = 560
const MAX_COLUMN_WIDTH: int = 980
const DEFAULT_COLUMN_WIDTH: int = 740
const COLUMN_WIDTH_STEP: int = 60

const ZOOM_MIN: float = 0.25
const ZOOM_MAX: float = 3.0
const ZOOM_STEP: float = 1.25
const OPEN_FADE_DURATION_SEC: float = 0.14
const FIT_PAGE: int = 0
const FIT_WIDTH: int = 1
const FIT_MANUAL: int = 2

const NOTE_SIZE: Vector2 = Vector2(56.0, 42.0)
const TRAY_SWATCH_SIZE: Vector2 = Vector2(46.0, 40.0)
const CARD_SWATCH_SIZE: Vector2 = Vector2(30.0, 30.0)
const DRAG_THRESHOLD_PX: float = 5.0
const CLICK_THRESHOLD_PX: float = 5.0
const NOTE_PREVIEW_MAX_CHARS: int = 16
const SELECTION_COLOR: Color = Color(0.84, 0.56, 0.20, 1.0)
const CONFIRM_TIMEOUT_SEC: float = 3.0
const COLOR_LABELS: Dictionary = {
	"yellow": "Amarelo",
	"pink": "Rosa",
	"blue": "Azul",
	"green": "Verde",
	"white": "Branco",
}

const THEME_PALETTES: Dictionary = {
	THEME_PAPER: {
		"backdrop": Color(0.035, 0.028, 0.022, 0.88),
		"panel_bg": Color(0.125, 0.105, 0.088, 0.98),
		"panel_border": Color(0.45, 0.36, 0.26, 1.0),
		"stage_bg": Color(0.955, 0.928, 0.878, 1.0),
		"stage_border": Color(0.68, 0.58, 0.45, 1.0),
		"text_color": Color(0.15, 0.12, 0.09, 1.0),
		"ui_text": Color(0.93, 0.88, 0.80, 1.0),
		"ui_muted": Color(0.72, 0.65, 0.55, 1.0),
		"notice_color": Color(0.93, 0.82, 0.60, 1.0),
		"tree_bg": Color(0.090, 0.076, 0.064, 1.0),
		"tree_border": Color(0.32, 0.26, 0.20, 1.0),
		"tree_text": Color(0.88, 0.83, 0.75, 1.0),
		"tree_selected": Color(1.0, 0.91, 0.72, 1.0),
		"card_bg": Color(0.160, 0.135, 0.112, 1.0),
		"card_border": Color(0.42, 0.34, 0.25, 1.0),
		"input_bg": Color(0.20, 0.17, 0.14, 1.0),
		"input_border": Color(0.55, 0.45, 0.34, 1.0),
		"list_bg": Color(0.095, 0.080, 0.068, 1.0),
		"fallback_bg": Color(0.94, 0.90, 0.82, 1.0),
		"fallback_border": Color(0.62, 0.44, 0.26, 0.95),
		"fallback_text": Color(0.20, 0.14, 0.09, 1.0),
		"progress_track": Color(0.68, 0.58, 0.45, 0.24),
		"progress_fill": Color(0.54, 0.37, 0.20, 0.85),
	},
	THEME_SEPIA: {
		"backdrop": Color(0.032, 0.024, 0.016, 0.90),
		"panel_bg": Color(0.145, 0.112, 0.082, 0.98),
		"panel_border": Color(0.52, 0.39, 0.25, 1.0),
		"stage_bg": Color(0.910, 0.845, 0.735, 1.0),
		"stage_border": Color(0.58, 0.44, 0.29, 1.0),
		"text_color": Color(0.21, 0.14, 0.08, 1.0),
		"ui_text": Color(0.95, 0.88, 0.76, 1.0),
		"ui_muted": Color(0.75, 0.65, 0.50, 1.0),
		"notice_color": Color(0.96, 0.83, 0.55, 1.0),
		"tree_bg": Color(0.105, 0.082, 0.060, 1.0),
		"tree_border": Color(0.36, 0.27, 0.19, 1.0),
		"tree_text": Color(0.90, 0.83, 0.72, 1.0),
		"tree_selected": Color(1.0, 0.90, 0.66, 1.0),
		"card_bg": Color(0.180, 0.142, 0.105, 1.0),
		"card_border": Color(0.48, 0.36, 0.24, 1.0),
		"input_bg": Color(0.22, 0.175, 0.130, 1.0),
		"input_border": Color(0.60, 0.46, 0.31, 1.0),
		"list_bg": Color(0.112, 0.088, 0.064, 1.0),
		"fallback_bg": Color(0.89, 0.82, 0.70, 1.0),
		"fallback_border": Color(0.56, 0.38, 0.20, 0.95),
		"fallback_text": Color(0.24, 0.16, 0.09, 1.0),
		"progress_track": Color(0.58, 0.44, 0.29, 0.28),
		"progress_fill": Color(0.48, 0.30, 0.14, 0.88),
	},
	THEME_HIGH_CONTRAST: {
		"backdrop": Color(0.0, 0.0, 0.0, 0.94),
		"panel_bg": Color(0.04, 0.045, 0.055, 0.99),
		"panel_border": Color(0.92, 0.88, 0.76, 1.0),
		"stage_bg": Color(0.03, 0.035, 0.045, 1.0),
		"stage_border": Color(0.88, 0.84, 0.72, 1.0),
		"text_color": Color(0.98, 0.97, 0.93, 1.0),
		"ui_text": Color(0.98, 0.97, 0.93, 1.0),
		"ui_muted": Color(0.82, 0.80, 0.74, 1.0),
		"notice_color": Color(1.0, 0.92, 0.45, 1.0),
		"tree_bg": Color(0.02, 0.025, 0.032, 1.0),
		"tree_border": Color(0.78, 0.76, 0.68, 1.0),
		"tree_text": Color(0.96, 0.95, 0.90, 1.0),
		"tree_selected": Color(1.0, 0.92, 0.38, 1.0),
		"card_bg": Color(0.06, 0.068, 0.082, 1.0),
		"card_border": Color(0.85, 0.82, 0.72, 1.0),
		"input_bg": Color(0.02, 0.025, 0.035, 1.0),
		"input_border": Color(0.92, 0.88, 0.76, 1.0),
		"list_bg": Color(0.025, 0.03, 0.04, 1.0),
		"fallback_bg": Color(0.05, 0.05, 0.06, 1.0),
		"fallback_border": Color(1.0, 0.82, 0.32, 1.0),
		"fallback_text": Color(0.98, 0.97, 0.92, 1.0),
		"progress_track": Color(0.88, 0.84, 0.72, 0.25),
		"progress_fill": Color(1.0, 0.92, 0.38, 0.95),
	},
}

var _media_loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
var _projection: ShelfProjection = null
var _snapshot: CatalogSnapshot = null
var _current_item_index: int = -1
var _current_texture: ImageTexture = null
var _current_pdf_showing_image: bool = false
var _prefer_image_mode: bool = false
var _clean_note_mode: bool = false

var _reading_theme: String = THEME_PAPER
var _font_size_px: int = DEFAULT_FONT_SIZE
var _column_width_px: int = DEFAULT_COLUMN_WIDTH
var _postit_scope_all_book: bool = false

var _fit_mode: int = FIT_PAGE
var _zoom: float = 1.0
var _focus_mode: bool = false
var _panning: bool = false
var _pan_travel: float = 0.0

var _backdrop: ColorRect = null
var _main_panel: PanelContainer = null
var _stage_panel: PanelContainer = null
var _progress_track: ColorRect = null
var _progress_fill: ColorRect = null
var _reading_progress_ratio: float = 0.0
var _open_tween: Tween = null
var _image_scroll: ScrollContainer = null
var _text_stage: Control = null
var _text_scroll: ScrollContainer = null
var _text_column_margin: MarginContainer = null
var _zoom_box: HBoxContainer = null
var _zoom_label: Label = null
var _focus_button: Button = null
var _left_col: VBoxContainer = null
var _right_scroll: ScrollContainer = null
var _navigation_row: HFlowContainer = null

var _header_title_label: Label = null
var _theme_selector: OptionButton = null
var _syncing_theme_selector: bool = false
var _font_size_label: Label = null
var _column_width_label: Label = null
var _col_dec_button: Button = null
var _col_inc_button: Button = null
var _fit_width_button: Button = null
var _fit_page_button: Button = null
var _card_save_button: Button = null
var _card_tear_button: Button = null
var _export_md_button: Button = null
var _export_dialog: FileDialog = null
var _close_button: Button = null
var _left_title_label: Label = null
var _chapter_tree: Tree = null
var _tree_leaf_by_index: Dictionary = {}
var _syncing_tree: bool = false

var _viewer_header_label: Label = null
var _media_notice_label: Label = null
var _armed_hint_label: Label = null
var _texture_rect: TextureRect = null
var _text_view: RichTextLabel = null
var _fallback_panel: PanelContainer = null
var _fallback_text: RichTextLabel = null
var _prev_button: Button = null
var _pdf_mode_button: Button = null
var _next_button: Button = null

var _postit_layer: Control = null
var _postit_nodes: Dictionary = {}
var _page_postits: Array[AnchorRecord] = []
var _displayed_postit_entries: Array[Dictionary] = []
var _selected_postit_id: String = ""
var _card_loaded_id: String = ""
var _card_color: String = PostitQuery.DEFAULT_COLOR
var _armed_color: String = ""

var _tray_swatches: Dictionary = {}
var _card_swatches: Dictionary = {}
var _tray_drag_color: String = ""
var _tray_dragging: bool = false
var _tray_press_global: Vector2 = Vector2.ZERO
var _ghost: Panel = null

var _note_drag_id: String = ""
var _note_drag_moved: bool = false
var _note_drag_uv: Vector2 = Vector2.ZERO
var _note_drag_origin_uv: Vector2 = Vector2.ZERO
var _note_grab_offset: Vector2 = Vector2.ZERO
var _note_press_global: Vector2 = Vector2.ZERO
var _text_press_global: Vector2 = Vector2.ZERO

var _tray_title_label: Label = null
var _tray_hint_label: Label = null
var _scope_page_button: Button = null
var _scope_book_button: Button = null
var _list_title_label: Label = null
var _postit_list: ItemList = null
var _postit_empty_label: Label = null
var _card_panel: PanelContainer = null
var _card_title_label: Label = null
var _note_lbl: Label = null
var _tags_lbl: Label = null
var _tags_input: LineEdit = null
var _note_input: TextEdit = null
var _feedback_label: Label = null
var _tear_confirm_armed_id: String = ""
var _tear_confirm_deadline_msec: int = 0

# Controle de carga assíncrona via WorkerThreadPool (apenas CPU/IO fora da main thread)
var _media_load_mutex: Mutex = Mutex.new()
var _media_load_generation: int = 0
var _media_load_shutdown: bool = false
var _pending_media_tasks: Array[Dictionary] = []


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	set_process(false)
	_build_ui()


func _process(_delta: float) -> void:
	if not _pending_media_tasks.is_empty():
		poll_async_media_load()
	if not _tear_confirm_armed_id.is_empty() and Time.get_ticks_msec() >= _tear_confirm_deadline_msec:
		_disarm_tear_confirm()
	_sync_reader_process_state()


func _sync_reader_process_state() -> void:
	set_process(not _pending_media_tasks.is_empty() or not _tear_confirm_armed_id.is_empty())


func _exit_tree() -> void:
	_kill_open_tween(true)
	_shutdown_media_workers()


func _notification(what: int) -> void:
	if what == NOTIFICATION_PREDELETE:
		_shutdown_media_workers()


func get_media_loader() -> OnDemandMediaLoader:
	if _media_loader == null:
		_media_loader = OnDemandMediaLoader.new()
	return _media_loader


func set_media_loader(loader: OnDemandMediaLoader) -> void:
	_media_loader = loader if loader != null else OnDemandMediaLoader.new()


func set_reading_theme(theme_id: String) -> void:
	_reading_theme = _normalize_theme_id(theme_id)
	_sync_theme_selector()
	_apply_reading_theme()


func get_reading_theme() -> String:
	return _reading_theme


func set_font_size(size_px: int) -> void:
	_font_size_px = clampi(size_px, MIN_FONT_SIZE, MAX_FONT_SIZE)
	_apply_typography_settings()
	_layout_postit_notes()


func get_font_size() -> int:
	return _font_size_px


func set_column_width(width_px: int) -> void:
	_column_width_px = clampi(width_px, MIN_COLUMN_WIDTH, MAX_COLUMN_WIDTH)
	_update_text_column_layout()
	_layout_postit_notes()


func get_column_width() -> int:
	return _column_width_px


func set_postit_scope_all_book(all_book: bool) -> void:
	_postit_scope_all_book = all_book
	_update_scope_buttons()
	_refresh_postit_list()


func is_postit_scope_all_book() -> bool:
	return _postit_scope_all_book


func get_postit_list_count() -> int:
	return _displayed_postit_entries.size()


func activate_postit_list_index(index: int) -> void:
	_on_postit_list_selected(index)


func is_focus_mode() -> bool:
	return _focus_mode


func get_armed_color() -> String:
	return _armed_color


func get_current_item_index() -> int:
	return _current_item_index


func get_reading_progress_ratio() -> float:
	return _reading_progress_ratio


func is_prefer_image_mode() -> bool:
	return _prefer_image_mode


func is_showing_pdf_image() -> bool:
	return _current_pdf_showing_image


func set_prefer_image_mode(enabled: bool) -> void:
	_prefer_image_mode = enabled
	var item: ShelfItem = _get_current_item()
	if item != null and _is_pdf_page_item(item):
		_render_item_media(item, _prefer_image_mode, true if _prefer_image_mode else false)


func set_text_scroll_vertical(scroll_y: float) -> void:
	if _text_scroll == null:
		return
	var content_h: float = _compute_text_content_height()
	var view_h: float = _text_stage.size.y if (_text_stage != null and _text_stage.size.y > 0.0) else 400.0
	var max_scroll: float = maxf(content_h - view_h, 0.0)
	var target_y: float = clampf(scroll_y, 0.0, max_scroll)
	var vbar: VScrollBar = _text_scroll.get_v_scroll_bar()
	if vbar != null:
		if vbar.max_value < content_h:
			vbar.max_value = content_h
		if vbar.page <= 0.0 or vbar.page > content_h:
			vbar.page = minf(view_h, content_h)
		vbar.value = target_y
	_text_scroll.scroll_vertical = int(round(target_y))
	_layout_postit_notes()


func get_text_scroll_vertical() -> float:
	return _get_text_scroll_offset()


func get_postit_node_position(postit_id: String) -> Vector2:
	if not _postit_nodes.has(postit_id):
		return Vector2.ZERO
	var note: Panel = _postit_nodes[postit_id] as Panel
	return note.position if is_instance_valid(note) else Vector2.ZERO


func export_current_postits_to_markdown(target_path: String) -> Dictionary:
	var clean_path: String = target_path.strip_edges()
	if clean_path.is_empty():
		show_feedback(Localization.t("reader.err_export_empty_path"), true)
		return {"ok": false, "error": "EMPTY_PATH", "path": "", "source_id": ""}
	if _snapshot == null:
		show_feedback(Localization.t("reader.err_export_no_snapshot"), true)
		return {"ok": false, "error": "NULL_SNAPSHOT", "path": clean_path, "source_id": ""}

	var item: ShelfItem = _get_current_item()
	if item == null or item.source_id.strip_edges().is_empty():
		show_feedback(Localization.t("reader.err_export_no_source"), true)
		return {"ok": false, "error": "NO_ACTIVE_SOURCE", "path": clean_path, "source_id": ""}

	var localized_labels: Dictionary = {}
	for color_key: String in PostitQuery.VALID_COLORS:
		localized_labels[color_key] = _color_label(color_key)
	var export_err: int = MarkdownExporter.export_source_postits_to_file(
		_snapshot,
		item.source_id,
		clean_path,
		localized_labels
	)
	if export_err != OK:
		var err_msg: String = Localization.t("reader.err_export_failed", {"path": clean_path, "code": export_err})
		show_feedback(err_msg, true)
		return {"ok": false, "error": "EXPORT_FAILED_%d" % export_err, "path": clean_path, "source_id": item.source_id}

	show_feedback(Localization.t("reader.msg_exported", {"path": clean_path}), false)
	return {"ok": true, "error": "", "path": clean_path, "source_id": item.source_id}


func poll_async_media_load() -> bool:
	if _pending_media_tasks.is_empty():
		return false

	var current_gen: int = _get_media_load_generation()
	var remaining: Array[Dictionary] = []
	var applied_any: bool = false

	for entry: Dictionary in _pending_media_tasks:
		var task_id: int = int(entry.get("task_id", -1))
		if task_id >= 0 and WorkerThreadPool.is_task_completed(task_id):
			WorkerThreadPool.wait_for_task_completion(task_id)
			var job: Dictionary = entry["job"] as Dictionary
			var job_gen: int = int(job.get("generation", -1))
			var is_preload: bool = bool(job.get("is_preload", false))
			if visible and job_gen == current_gen and bool(job.get("done", false)):
				var res: MediaLoadResult = job.get("result", null) as MediaLoadResult
				var item: ShelfItem = job.get("item", null) as ShelfItem
				if res != null and item != null:
					if is_preload:
						if res.ok and item.source != null and _media_loader != null:
							_media_loader.put_cached(item.source, item.locator, res)
							var cur_item: ShelfItem = _get_current_item()
							if cur_item != null and cur_item.source != null:
								var cur_cached: MediaLoadResult = _media_loader.peek_cached(
									cur_item.source,
									cur_item.locator,
									_prefer_image_mode and _is_pdf_page_item(cur_item),
									true
								)
								if cur_cached != null:
									_media_loader.put_cached(cur_item.source, cur_item.locator, cur_cached)
					else:
						_apply_loaded_media_result(item, res, _is_pdf_page_item(item))
						_refresh_postit_overlay()
						_schedule_async_neighbor_preload(_current_item_index, current_gen)
						applied_any = true
		elif task_id >= 0:
			remaining.append(entry)

	_pending_media_tasks = remaining
	return applied_any


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if key_event.keycode == KEY_ESCAPE:
		if _has_active_postit_interaction():
			_cancel_active_postit_interaction()
			_mark_input_handled()
			return
		close_reader()
		_mark_input_handled()
		return

	if key_event.ctrl_pressed and key_event.keycode == KEY_S:
		if _card_panel != null and _card_panel.visible and not _selected_postit_id.is_empty():
			_on_card_save_pressed()
			_mark_input_handled()
		return

	if _is_text_input_focused():
		return

	match key_event.keycode:
		KEY_PAGEUP, KEY_LEFT:
			_on_prev_pressed()
			_mark_input_handled()
			return
		KEY_PAGEDOWN, KEY_RIGHT:
			_on_next_pressed()
			_mark_input_handled()
			return
		KEY_F:
			_set_focus_mode(not _focus_mode)
			_mark_input_handled()
			return
		KEY_PLUS, KEY_EQUAL, KEY_KP_ADD:
			if _image_scroll != null and _image_scroll.visible:
				_zoom_by(ZOOM_STEP)
				_mark_input_handled()
			return
		KEY_MINUS, KEY_KP_SUBTRACT:
			if _image_scroll != null and _image_scroll.visible:
				_zoom_by(1.0 / ZOOM_STEP)
				_mark_input_handled()
			return

	if key_event.unicode == 43 and _image_scroll != null and _image_scroll.visible:
		_zoom_by(ZOOM_STEP)
		_mark_input_handled()
	elif key_event.unicode == 45 and _image_scroll != null and _image_scroll.visible:
		_zoom_by(1.0 / ZOOM_STEP)
		_mark_input_handled()


func open_projection(
	projection: ShelfProjection,
	snapshot: CatalogSnapshot,
	initial_index: int = 0,
	armed_color: String = ""
) -> void:
	_set_clean_note_mode(false)
	_projection = projection
	_snapshot = snapshot
	_current_item_index = -1
	_current_pdf_showing_image = false
	_reset_postit_interaction()
	_set_armed_color(armed_color)
	visible = true
	_refresh_projection_view(initial_index)
	show_feedback("", false)
	_start_open_fade_in()


func open_ephemeral_note(title: String, body: String) -> void:
	var source_id: String = "ephemeral:pedestal_letter"
	var note_source: SourceRecord = SourceRecord.new(
		source_id,
		title,
		"text",
		0,
		"",
		"",
		1,
		"page",
		"#8B7958",
		body
	)
	var note_projection: ShelfProjection = ShelfProjection.new(
		source_id,
		title,
		"ephemeral_note",
		"",
		[
			ShelfItem.new(
				null,
				note_source,
				source_id,
				"page:1",
				title,
				note_source.get_spine_color()
			),
		]
	)
	_set_clean_note_mode(true)
	_projection = note_projection
	_current_item_index = -1
	_current_pdf_showing_image = false
	_reset_postit_interaction()
	visible = true
	_refresh_projection_view(0)
	show_feedback("", false)
	_start_open_fade_in()


func _kill_open_tween(restore_alpha: bool = true) -> void:
	if _open_tween != null and is_instance_valid(_open_tween):
		_open_tween.kill()
	_open_tween = null
	if restore_alpha:
		modulate.a = 1.0


func _start_open_fade_in() -> void:
	_kill_open_tween(true)
	if DisplayServer.get_name() == "headless" or not is_inside_tree():
		modulate.a = 1.0
		return
	modulate.a = 0.0
	_open_tween = create_tween()
	_open_tween.set_trans(Tween.TRANS_QUAD)
	_open_tween.set_ease(Tween.EASE_OUT)
	_open_tween.tween_property(self, "modulate:a", 1.0, OPEN_FADE_DURATION_SEC)
	_open_tween.finished.connect(_on_open_tween_finished)


func _on_open_tween_finished() -> void:
	_open_tween = null
	modulate.a = 1.0


func _update_reading_progress_bar() -> void:
	var total_items: int = _projection.items.size() if _projection != null else 0
	var should_show: bool = (
		not _clean_note_mode
		and _projection != null
		and total_items > 1
		and _current_item_index >= 0
		and _current_item_index < total_items
	)
	_reading_progress_ratio = (
		clampf(float(_current_item_index + 1) / float(total_items), 0.0, 1.0)
		if should_show
		else 0.0
	)
	if _progress_track != null:
		_progress_track.visible = should_show
	if _progress_fill != null:
		_progress_fill.anchor_right = _reading_progress_ratio


func _set_clean_note_mode(enabled: bool) -> void:
	if enabled:
		_set_focus_mode(false)
	_clean_note_mode = enabled
	if _left_col != null:
		_left_col.visible = not enabled
	if _right_scroll != null:
		_right_scroll.visible = not enabled
	if _export_md_button != null:
		_export_md_button.visible = not enabled
	if _navigation_row != null:
		_navigation_row.visible = not enabled
	if _viewer_header_label != null:
		_viewer_header_label.visible = not enabled
	_update_reading_progress_bar()


func refresh_postits(
	snapshot: CatalogSnapshot,
	preferred_postit_id: String = "",
	feedback_text: String = "",
	is_error: bool = false,
	focus_note: bool = false
) -> void:
	_snapshot = snapshot
	_reload_page_postits(preferred_postit_id, focus_note)
	if not feedback_text.is_empty():
		show_feedback(feedback_text, is_error)


func show_feedback(message: String, is_error: bool = false) -> void:
	if _feedback_label == null:
		return
	_feedback_label.text = message
	if is_error:
		_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.52, 1.0))
	else:
		_feedback_label.add_theme_color_override("font_color", Color(0.68, 0.90, 0.68, 1.0))


func close_reader() -> void:
	_kill_open_tween(true)
	if _export_dialog != null and _export_dialog.visible:
		_export_dialog.hide()
	_flush_dirty_postit_card()
	_disarm_tear_confirm()
	_bump_media_load_generation()
	poll_async_media_load()
	if not visible and _current_texture == null and _media_loader.get_cache_size() == 0:
		return
	visible = false
	_panning = false
	_pan_travel = 0.0
	_clean_note_mode = false
	_set_focus_mode(false)
	_reset_postit_interaction()
	_clear_loaded_texture()
	_media_loader.clear_cache()
	_clear_chapter_tree()
	_projection = null
	_set_clean_note_mode(false)
	_current_item_index = -1
	_current_pdf_showing_image = false
	_prefer_image_mode = false
	_update_reading_progress_bar()
	closed.emit()


func _has_active_postit_interaction() -> bool:
	return (
		not _armed_color.is_empty()
		or not _tray_drag_color.is_empty()
		or _tray_dragging
		or not _note_drag_id.is_empty()
	)


func _cancel_active_postit_interaction() -> void:
	_cancel_tray_drag()
	if not _note_drag_id.is_empty():
		if _postit_nodes.has(_note_drag_id):
			var dragged_note: Panel = _postit_nodes[_note_drag_id] as Panel
			if is_instance_valid(dragged_note):
				dragged_note.set_meta("u", _note_drag_origin_uv.x)
				dragged_note.set_meta("v", _note_drag_origin_uv.y)
				dragged_note.set_meta("edge", PostitQuery.infer_edge(_note_drag_origin_uv.x, _note_drag_origin_uv.y))
				_apply_note_style(dragged_note)
		_note_drag_id = ""
		_note_drag_moved = false
		_layout_postit_notes()
	_set_armed_color("")


func _is_text_input_focused() -> bool:
	var vp: Viewport = get_viewport()
	if vp == null:
		return false
	var owner_control: Control = vp.gui_get_focus_owner()
	if owner_control == null:
		return false
	return owner_control is LineEdit or owner_control is TextEdit


func _mark_input_handled() -> void:
	var vp: Viewport = get_viewport()
	if vp != null:
		vp.set_input_as_handled()


func _clear_loaded_texture() -> void:
	if _texture_rect != null:
		_texture_rect.texture = null
		_texture_rect.custom_minimum_size = Vector2.ZERO
	_current_texture = null


func _clear_chapter_tree() -> void:
	_tree_leaf_by_index.clear()
	if _chapter_tree != null:
		_chapter_tree.clear()


func _refresh_projection_view(requested_index: int) -> void:
	_clear_chapter_tree()
	if _projection == null:
		if _header_title_label != null:
			_header_title_label.text = Localization.t("reader.title")
			_header_title_label.tooltip_text = _header_title_label.text
		_show_empty_shelf_state()
		return

	if _header_title_label != null:
		_header_title_label.text = _projection.title if _clean_note_mode else Localization.t("reader.shelf_header", {
			"title": _projection.title,
			"count": _projection.items.size(),
		})
		_header_title_label.tooltip_text = _header_title_label.text
	if _projection.items.is_empty():
		_show_empty_shelf_state()
		return

	var tree_model: Dictionary = BookChapterTree.build(_projection.items)
	_populate_chapter_tree(tree_model)

	var clamped_index: int = clampi(requested_index, 0, _projection.items.size() - 1)
	_select_item(clamped_index)


func _populate_chapter_tree(tree_model: Dictionary) -> void:
	if _chapter_tree == null:
		return
	_syncing_tree = true
	_chapter_tree.clear()
	_tree_leaf_by_index.clear()

	var root_item: TreeItem = _chapter_tree.create_item()
	var nodes_var: Variant = tree_model.get("nodes", [])
	if nodes_var is Array:
		_append_tree_nodes(root_item, nodes_var as Array)

	_syncing_tree = false


func _append_tree_nodes(parent_item: TreeItem, nodes: Array) -> void:
	for node_var: Variant in nodes:
		if not (node_var is Dictionary):
			continue
		var node: Dictionary = node_var as Dictionary
		var kind: String = str(node.get("kind", ""))
		var label: String = str(node.get("label", ""))
		var tooltip: String = str(node.get("tooltip", label))

		var tree_item: TreeItem = _chapter_tree.create_item(parent_item)
		tree_item.set_text(0, label)
		tree_item.set_tooltip_text(0, tooltip)

		if kind == BookChapterTree.KIND_GROUP:
			tree_item.set_metadata(0, {"kind": BookChapterTree.KIND_GROUP})
			tree_item.collapsed = true
			if str(node.get("group_kind", "")) == BookChapterTree.GROUP_PDF_DOC:
				tree_item.set_custom_color(0, Color(0.92, 0.79, 0.56, 1.0))
			else:
				tree_item.set_custom_color(0, Color(0.90, 0.85, 0.76, 1.0))
			var children_var: Variant = node.get("children", [])
			if children_var is Array:
				_append_tree_nodes(tree_item, children_var as Array)
		else:
			var item_index: int = int(node.get("item_index", -1))
			tree_item.set_metadata(0, {
				"kind": BookChapterTree.KIND_LEAF,
				"item_index": item_index,
			})
			if item_index >= 0:
				_tree_leaf_by_index[item_index] = tree_item


func _sync_tree_selection(index: int) -> void:
	if _chapter_tree == null or not _tree_leaf_by_index.has(index):
		return
	var leaf_var: Variant = _tree_leaf_by_index[index]
	if not (leaf_var is TreeItem):
		return
	var leaf: TreeItem = leaf_var as TreeItem

	_syncing_tree = true
	var root_item: TreeItem = _chapter_tree.get_root()
	var parent: TreeItem = leaf.get_parent()
	while parent != null and parent != root_item:
		parent.collapsed = false
		parent = parent.get_parent()

	leaf.select(0)
	_chapter_tree.scroll_to_item(leaf, false)
	_syncing_tree = false


func _show_empty_shelf_state() -> void:
	_current_item_index = -1
	_current_pdf_showing_image = false
	_selected_postit_id = ""
	_clear_loaded_texture()
	_set_image_visible(false)
	_set_text_visible(false)
	_fallback_panel.visible = true
	_media_notice_label.visible = false
	_media_notice_label.text = ""
	_pdf_mode_button.visible = false
	_viewer_header_label.text = Localization.t("reader.no_items")
	_fallback_text.text = Localization.t("reader.empty_shelf")
	_prev_button.disabled = true
	_next_button.disabled = true
	_update_reading_progress_bar()
	_reload_page_postits("", false)
	_refresh_postit_overlay()


func _get_current_item() -> ShelfItem:
	if _projection == null or _current_item_index < 0 or _current_item_index >= _projection.items.size():
		return null
	return _projection.items[_current_item_index]


func _select_item(index: int) -> void:
	if _projection == null or index < 0 or index >= _projection.items.size():
		_show_empty_shelf_state()
		return

	if index != _current_item_index:
		_flush_dirty_postit_card()
	_disarm_tear_confirm()
	var previous_index: int = _current_item_index
	_current_item_index = index
	_panning = false
	_pan_travel = 0.0
	_selected_postit_id = ""
	_note_drag_id = ""
	_reset_text_scroll()
	_sync_tree_selection(index)

	var item: ShelfItem = _projection.items[index]
	var source_title: String = item.source.title if item.source != null else item.source_id
	_viewer_header_label.text = "" if _clean_note_mode else "%s — %s (%s)" % [
		item.display_title,
		source_title,
		item.locator,
	]

	_prev_button.disabled = index <= 0
	_next_button.disabled = index >= _projection.items.size() - 1
	_update_reading_progress_bar()

	_reload_page_postits("", false)
	if _clean_note_mode:
		_clear_loaded_texture()
		_current_pdf_showing_image = false
		_set_image_visible(false)
		_set_text_visible(true)
		_text_view.text = item.source.description if item.source != null else ""
		_fallback_panel.visible = false
		_set_media_notice("")
		_update_pdf_mode_button(false)
		_refresh_postit_overlay()
	else:
		var want_image: bool = _prefer_image_mode and _is_pdf_page_item(item)
		_render_item_media(item, want_image, true)
		if not is_inside_tree() or DisplayServer.get_name() == "headless":
			_media_loader.preload_neighbors(_projection.items, index)
	if index != previous_index:
		page_changed.emit(index)


func _is_pdf_page_item(item: ShelfItem) -> bool:
	if item == null or item.source == null:
		return false
	var clean_loc: String = item.locator.strip_edges()
	var ext: String = item.source.path.strip_edges().get_extension().to_lower()
	if ext == "pdf" and clean_loc.begins_with("page:"):
		return true
	if clean_loc.begins_with("file:"):
		var hash_idx: int = clean_loc.rfind("#page=")
		if hash_idx > 5:
			var rel_path: String = clean_loc.substr(5, hash_idx - 5).strip_edges()
			return rel_path.get_extension().to_lower() == "pdf"
	return false


func _render_item_media(
	item: ShelfItem,
	prefer_image: bool = false,
	allow_auto_image_fallback: bool = true
) -> void:
	_load_and_show_media(item, prefer_image, allow_auto_image_fallback)
	_refresh_postit_overlay()


func _load_and_show_media(
	item: ShelfItem,
	prefer_image: bool,
	allow_auto_image_fallback: bool
) -> void:
	var is_pdf_page: bool = _is_pdf_page_item(item)
	var generation: int = _bump_media_load_generation()

	var cached: MediaLoadResult = _media_loader.peek_cached(
		item.source,
		item.locator,
		prefer_image,
		allow_auto_image_fallback
	)
	if cached != null:
		_apply_loaded_media_result(item, cached, is_pdf_page)
		_schedule_async_neighbor_preload(_current_item_index, generation)
		return

	# Fallback síncrono imediato fora da árvore ou em --headless (preserva testes existentes).
	if not is_inside_tree() or DisplayServer.get_name() == "headless" or _is_media_shutdown():
		var load_result: MediaLoadResult = _media_loader.load_item(
			item.source,
			item.locator,
			prefer_image,
			allow_auto_image_fallback
		)
		if (
			is_pdf_page
			and prefer_image
			and (load_result == null or not load_result.ok)
			and (load_result == null or load_result.error_code != "FILE_NOT_FOUND")
		):
			load_result = _media_loader.load_item(item.source, item.locator, false, false)
		_apply_loaded_media_result(item, load_result, is_pdf_page)
		return

	# Carga assíncrona via WorkerThreadPool (somente CPU/IO; ImageTexture criada na main thread).
	var src_copy: SourceRecord = _clone_source_record(item.source)

	_set_media_notice(Localization.t("reader.loading_page"))
	var job: Dictionary = {
		"generation": generation,
		"source": src_copy,
		"locator": item.locator,
		"prefer_image": prefer_image,
		"allow_auto_image_fallback": allow_auto_image_fallback,
		"is_pdf_page": is_pdf_page,
		"is_preload": false,
		"item": item,
		"done": false,
		"result": null,
	}
	var task_id: int = WorkerThreadPool.add_task(
		Callable(self, "_media_load_worker_task").bind(job),
		true,
		"BookReaderMediaLoad"
	)
	if task_id >= 0:
		_pending_media_tasks.append({
			"task_id": task_id,
			"job": job,
		})
		set_process(true)
	else:
		var sync_fallback: MediaLoadResult = _media_loader.load_item(
			item.source,
			item.locator,
			prefer_image,
			allow_auto_image_fallback
		)
		_apply_loaded_media_result(item, sync_fallback, is_pdf_page)


func _media_load_worker_task(job: Dictionary) -> void:
	var job_gen: int = int(job.get("generation", -1))
	if _is_media_shutdown() or job_gen != _get_media_load_generation():
		return

	var worker_loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var source_rec: SourceRecord = job.get("source", null) as SourceRecord
	var job_locator: String = str(job.get("locator", ""))
	var job_prefer_image: bool = bool(job.get("prefer_image", false))
	var job_allow_fallback: bool = bool(job.get("allow_auto_image_fallback", true))
	var res: MediaLoadResult = worker_loader.load_item(
		source_rec,
		job_locator,
		job_prefer_image,
		job_allow_fallback
	)
	if (
		bool(job.get("is_pdf_page", false))
		and job_prefer_image
		and (res == null or not res.ok)
		and (res == null or res.error_code != "FILE_NOT_FOUND")
	):
		res = worker_loader.load_item(source_rec, job_locator, false, false)
	worker_loader.clear_cache()

	if _is_media_shutdown() or job_gen != _get_media_load_generation():
		return

	job["result"] = res
	job["done"] = true


func _clone_source_record(src: SourceRecord) -> SourceRecord:
	if src == null:
		return null
	return SourceRecord.new(
		src.id,
		src.title,
		src.type,
		src.year,
		src.date,
		src.path,
		src.item_count,
		src.locator_kind,
		src.dominant_color,
		src.description
	)


func _is_sidecar_backed_item(item: ShelfItem) -> bool:
	if item == null or item.source == null:
		return false
	if OnDemandMediaLoader.is_sidecar_source_type(item.source.type):
		return true
	var ext: String = item.source.path.strip_edges().get_extension().to_lower()
	if OnDemandMediaLoader.SIDECAR_EXTENSIONS.has(ext):
		return true
	if _is_pdf_page_item(item):
		return true
	return false


func _is_locator_already_pending(source_id: String, locator: String, generation: int) -> bool:
	for entry: Dictionary in _pending_media_tasks:
		var job_var: Variant = entry.get("job", null)
		if not (job_var is Dictionary):
			continue
		var job: Dictionary = job_var as Dictionary
		if int(job.get("generation", -1)) != generation:
			continue
		var pending_src: SourceRecord = job.get("source", null) as SourceRecord
		if pending_src != null and pending_src.id == source_id and str(job.get("locator", "")) == locator:
			return true
	return false


func _schedule_async_neighbor_preload(center_index: int, generation: int) -> void:
	if (
		not visible
		or _projection == null
		or _clean_note_mode
		or not is_inside_tree()
		or DisplayServer.get_name() == "headless"
		or _is_media_shutdown()
	):
		return
	var daemon_ready: bool = SidecarRunner.is_daemon_running()
	for idx: int in [center_index - 1, center_index + 1]:
		if idx < 0 or idx >= _projection.items.size():
			continue
		var neighbor: ShelfItem = _projection.items[idx]
		if neighbor == null or neighbor.source == null:
			continue
		if _is_sidecar_backed_item(neighbor) and not daemon_ready:
			continue
		if _media_loader.peek_cached(neighbor.source, neighbor.locator) != null:
			continue
		if _is_locator_already_pending(neighbor.source.id, neighbor.locator, generation):
			continue
		var preload_job: Dictionary = {
			"generation": generation,
			"source": _clone_source_record(neighbor.source),
			"locator": neighbor.locator,
			"prefer_image": false,
			"allow_auto_image_fallback": true,
			"is_pdf_page": _is_pdf_page_item(neighbor),
			"is_preload": true,
			"item": neighbor,
			"done": false,
			"result": null,
		}
		var task_id: int = WorkerThreadPool.add_task(
			Callable(self, "_media_load_worker_task").bind(preload_job),
			false,
			"BookReaderMediaPreload"
		)
		if task_id >= 0:
			_pending_media_tasks.append({
				"task_id": task_id,
				"job": preload_job,
			})
			set_process(true)


func _apply_loaded_media_result(
	item: ShelfItem,
	load_result: MediaLoadResult,
	is_pdf_page: bool
) -> void:
	if load_result != null and load_result.ok and item != null and item.source != null and _media_loader != null:
		_media_loader.put_cached(item.source, item.locator, load_result)
	if load_result != null and load_result.ok and load_result.kind == "image" and load_result.image != null:
		_current_texture = ImageTexture.create_from_image(load_result.image)
		_texture_rect.texture = _current_texture
		_set_image_visible(true)
		_fit_mode = FIT_WIDTH if _current_texture.get_height() > _current_texture.get_width() else FIT_PAGE
		_apply_image_layout()
		_set_text_visible(false)
		_fallback_panel.visible = false
		_current_pdf_showing_image = is_pdf_page
		_set_media_notice(load_result.text_content)
		_update_pdf_mode_button(is_pdf_page)
		return

	_clear_loaded_texture()
	_current_pdf_showing_image = false

	if load_result != null and load_result.ok and load_result.kind == "text":
		_set_image_visible(false)
		_text_view.text = load_result.text_content
		_set_text_visible(true)
		_update_text_column_layout()
		_fallback_panel.visible = false
		_set_media_notice("")
		_update_pdf_mode_button(is_pdf_page)
		return

	_set_image_visible(false)
	_set_text_visible(false)
	_fallback_panel.visible = true
	_fallback_text.text = _format_fallback_details(item, load_result)
	_set_media_notice("")
	_update_pdf_mode_button(is_pdf_page)


func _bump_media_load_generation() -> int:
	_media_load_mutex.lock()
	_media_load_generation += 1
	var next_gen: int = _media_load_generation
	_media_load_mutex.unlock()
	return next_gen


func _get_media_load_generation() -> int:
	_media_load_mutex.lock()
	var current_gen: int = _media_load_generation
	_media_load_mutex.unlock()
	return current_gen


func _is_media_shutdown() -> bool:
	_media_load_mutex.lock()
	var shutting_down: bool = _media_load_shutdown
	_media_load_mutex.unlock()
	return shutting_down


func _wait_all_pending_media_tasks() -> void:
	if _pending_media_tasks.is_empty():
		return
	var tasks_to_wait: Array[Dictionary] = _pending_media_tasks.duplicate()
	_pending_media_tasks.clear()
	for entry: Dictionary in tasks_to_wait:
		var task_id: int = int(entry.get("task_id", -1))
		if task_id >= 0:
			WorkerThreadPool.wait_for_task_completion(task_id)


func _shutdown_media_workers() -> void:
	_media_load_mutex.lock()
	_media_load_shutdown = true
	_media_load_generation += 1
	_media_load_mutex.unlock()
	_wait_all_pending_media_tasks()


func _set_image_visible(show_image: bool) -> void:
	if _image_scroll != null:
		_image_scroll.visible = show_image
	if _zoom_box != null:
		_zoom_box.visible = show_image


func _set_text_visible(show_text: bool) -> void:
	if _text_stage != null:
		_text_stage.visible = show_text


func _reset_text_scroll() -> void:
	if _text_scroll != null:
		_text_scroll.scroll_vertical = 0
		var vbar: VScrollBar = _text_scroll.get_v_scroll_bar()
		if vbar != null:
			vbar.value = 0.0
	if _fallback_text != null:
		var fb_vbar: VScrollBar = _fallback_text.get_v_scroll_bar()
		if fb_vbar != null:
			fb_vbar.value = 0.0


func _get_text_scroll_offset() -> float:
	if _text_scroll == null:
		return 0.0
	var vbar: VScrollBar = _text_scroll.get_v_scroll_bar()
	if vbar != null:
		return maxf(float(vbar.value), 0.0)
	return maxf(float(_text_scroll.scroll_vertical), 0.0)


func _get_fallback_scroll_offset() -> float:
	if _fallback_text == null:
		return 0.0
	var vbar: VScrollBar = _fallback_text.get_v_scroll_bar()
	if vbar != null:
		return maxf(float(vbar.value), 0.0)
	return 0.0


func _compute_text_content_height() -> float:
	var stage_h: float = _text_stage.size.y if (_text_stage != null and _text_stage.size.y > 0.0) else 260.0
	var measured_h: float = stage_h

	if _text_view != null:
		measured_h = maxf(measured_h, float(_text_view.get_content_height()))
		measured_h = maxf(measured_h, _text_view.size.y)
		if not _text_view.text.is_empty():
			var line_count: int = _text_view.text.count("\n") + 1
			var est_line_h: float = float(_font_size_px) * 1.38
			var est_h: float = float(line_count) * est_line_h + 24.0
			measured_h = maxf(measured_h, est_h)

	if _text_scroll != null:
		var vbar: VScrollBar = _text_scroll.get_v_scroll_bar()
		if vbar != null and vbar.max_value > measured_h:
			measured_h = float(vbar.max_value)

	return maxf(measured_h, stage_h)


func _update_text_column_layout() -> void:
	if _text_column_margin == null or _text_scroll == null:
		return
	var avail_w: float = _text_scroll.size.x
	if avail_w <= 0.0:
		avail_w = _text_stage.size.x if _text_stage != null else float(_column_width_px)
	var target_w: float = float(_column_width_px)
	var side_pad: int = maxi(int(floor((avail_w - target_w) * 0.5)), 8)
	_text_column_margin.add_theme_constant_override("margin_left", side_pad)
	_text_column_margin.add_theme_constant_override("margin_right", side_pad)
	_text_column_margin.add_theme_constant_override("margin_top", 8)
	_text_column_margin.add_theme_constant_override("margin_bottom", 16)
	if _column_width_label != null:
		_column_width_label.text = "%dpx" % _column_width_px


func _on_text_stage_resized() -> void:
	_update_text_column_layout()
	_layout_postit_notes()


func _on_text_scroll_changed(_value: float) -> void:
	_layout_postit_notes()


func _apply_image_layout() -> void:
	if _current_texture == null or _image_scroll == null:
		return
	var viewport_size: Vector2 = _image_scroll.size
	if viewport_size.x <= 40.0 or viewport_size.y <= 40.0:
		return
	var tex_size: Vector2 = Vector2(_current_texture.get_size())
	if tex_size.x <= 0.0 or tex_size.y <= 0.0:
		return
	if _fit_mode == FIT_WIDTH:
		_zoom = (viewport_size.x - 18.0) / tex_size.x
	elif _fit_mode == FIT_PAGE:
		_zoom = minf((viewport_size.x - 4.0) / tex_size.x, (viewport_size.y - 4.0) / tex_size.y)
	_zoom = clampf(_zoom, 0.05, ZOOM_MAX)
	_texture_rect.custom_minimum_size = tex_size * _zoom
	_zoom_label.text = "%d%%" % roundi(_zoom * 100.0)


func _zoom_by(factor: float) -> void:
	_fit_mode = FIT_MANUAL
	_zoom = clampf(_zoom * factor, ZOOM_MIN, ZOOM_MAX)
	_apply_image_layout()


func _set_fit_mode(mode: int) -> void:
	_fit_mode = mode
	_apply_image_layout()


func _set_focus_mode(enabled: bool) -> void:
	if _clean_note_mode:
		return
	_focus_mode = enabled
	if _left_col != null:
		_left_col.visible = not enabled
	if _right_scroll != null:
		_right_scroll.visible = not enabled
	if _focus_button != null:
		_focus_button.text = Localization.t("reader.focus_exit" if enabled else "reader.focus_enter")


func _on_image_gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton:
		var button_event: InputEventMouseButton = event as InputEventMouseButton
		if button_event.pressed and button_event.ctrl_pressed:
			if button_event.button_index == MOUSE_BUTTON_WHEEL_UP:
				_zoom_by(ZOOM_STEP)
				_image_scroll.accept_event()
				return
			if button_event.button_index == MOUSE_BUTTON_WHEEL_DOWN:
				_zoom_by(1.0 / ZOOM_STEP)
				_image_scroll.accept_event()
				return
		if button_event.button_index == MOUSE_BUTTON_LEFT or button_event.button_index == MOUSE_BUTTON_MIDDLE:
			_panning = button_event.pressed
			if button_event.button_index == MOUSE_BUTTON_LEFT:
				if button_event.pressed:
					_pan_travel = 0.0
				elif not _armed_color.is_empty() and _pan_travel <= CLICK_THRESHOLD_PX:
					_place_postit_at_mouse(_armed_color)
			_image_scroll.accept_event()
	elif event is InputEventMouseMotion and _panning:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_pan_travel += motion.relative.length()
		_image_scroll.scroll_horizontal -= int(motion.relative.x)
		_image_scroll.scroll_vertical -= int(motion.relative.y)
		_image_scroll.accept_event()


func _on_text_host_gui_input(event: InputEvent) -> void:
	if _armed_color.is_empty() or not (event is InputEventMouseButton):
		return
	var button_event: InputEventMouseButton = event as InputEventMouseButton
	if button_event.button_index != MOUSE_BUTTON_LEFT:
		return
	if button_event.pressed:
		_text_press_global = get_global_mouse_position()
	elif get_global_mouse_position().distance_to(_text_press_global) <= CLICK_THRESHOLD_PX:
		_place_postit_at_mouse(_armed_color)


func _set_media_notice(notice_text: String) -> void:
	var clean: String = notice_text.strip_edges()
	_media_notice_label.text = clean
	_media_notice_label.visible = not clean.is_empty()


func _update_pdf_mode_button(is_pdf_page: bool) -> void:
	_pdf_mode_button.visible = is_pdf_page
	if not is_pdf_page:
		return
	if _current_pdf_showing_image:
		_pdf_mode_button.text = Localization.t("reader.pdf_show_text")
	else:
		_pdf_mode_button.text = Localization.t("reader.pdf_show_image")


func _format_fallback_details(item: ShelfItem, load_result: MediaLoadResult) -> String:
	var source_title: String = item.source.title if item.source != null else Localization.t("reader.fallback_unknown_source")
	var source_path: String = item.source.path if item.source != null else Localization.t("reader.fallback_no_path")
	var kind_str: String = load_result.kind if load_result != null else "missing"
	var code_str: String = load_result.error_code if load_result != null else "UNKNOWN_ERROR"
	var msg_str: String = load_result.error_message if load_result != null else Localization.t("reader.fallback_null_result")
	var lines: PackedStringArray = PackedStringArray([
		Localization.t("reader.fallback_header"),
		"",
		Localization.t("reader.fallback_source", {"value": source_title}),
		Localization.t("reader.fallback_path", {"value": source_path}),
		Localization.t("reader.fallback_locator", {"value": item.locator}),
		Localization.t("reader.fallback_kind", {"value": kind_str}),
		Localization.t("reader.fallback_code", {"value": code_str}),
		Localization.t("reader.fallback_detail", {"value": msg_str}),
	])

	var active_anchor: AnchorRecord = item.anchor
	if active_anchor != null and not active_anchor.meta.is_empty():
		lines.append("")
		lines.append(Localization.t("reader.fallback_meta_header", {"id": active_anchor.id}))
		var keys: Array = active_anchor.meta.keys()
		keys.sort()
		for raw_key: Variant in keys:
			var key_text: String = str(raw_key)
			var val_text: String = _format_meta_value(active_anchor.meta[raw_key])
			lines.append("• %s: %s" % [key_text, val_text])
	elif item.source != null and not item.source.description.is_empty():
		lines.append("")
		lines.append(Localization.t("reader.fallback_source_desc"))
		lines.append(item.source.description)

	return "\n".join(lines)


func _format_meta_value(value: Variant) -> String:
	if value is Array:
		var parts: PackedStringArray = PackedStringArray()
		for entry: Variant in (value as Array):
			parts.append(str(entry))
		return ", ".join(parts)
	if value is bool:
		return Localization.t("reader.bool_yes" if (value as bool) else "reader.bool_no")
	return str(value)


# ---------------------------------------------------------------------------
# Temas quentes e tipografia
# ---------------------------------------------------------------------------

static func _normalize_theme_id(theme_id: String) -> String:
	var clean: String = theme_id.strip_edges().to_lower()
	if clean == "ivory_paper" or clean == THEME_PAPER:
		return THEME_PAPER
	if clean == "sepia_night" or clean == THEME_SEPIA:
		return THEME_SEPIA
	if clean == THEME_HIGH_CONTRAST:
		return THEME_HIGH_CONTRAST
	return THEME_PAPER


func _sync_theme_selector() -> void:
	if _theme_selector == null:
		return
	_syncing_theme_selector = true
	var idx: int = THEME_IDS.find(_reading_theme)
	_theme_selector.selected = maxi(idx, 0)
	_syncing_theme_selector = false


func _apply_typography_settings() -> void:
	if _text_view != null:
		_text_view.add_theme_font_size_override("normal_font_size", _font_size_px)
		_text_view.add_theme_font_size_override("bold_font_size", _font_size_px)
		_text_view.add_theme_font_size_override("italics_font_size", _font_size_px)
		_text_view.add_theme_font_size_override("mono_font_size", maxi(_font_size_px - 1, MIN_FONT_SIZE))
	if _fallback_text != null:
		_fallback_text.add_theme_font_size_override("normal_font_size", maxi(_font_size_px - 1, MIN_FONT_SIZE))
	if _font_size_label != null:
		_font_size_label.text = "%dpx" % _font_size_px


func _apply_reading_theme() -> void:
	if _main_panel == null:
		return
	var pal: Dictionary = THEME_PALETTES.get(_reading_theme, THEME_PALETTES[THEME_PAPER]) as Dictionary

	if _backdrop != null:
		_backdrop.color = pal["backdrop"] as Color

	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = pal["panel_bg"] as Color
	panel_style.border_color = pal["panel_border"] as Color
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14
	_main_panel.add_theme_stylebox_override("panel", panel_style)

	if _stage_panel != null:
		var stage_style: StyleBoxFlat = StyleBoxFlat.new()
		stage_style.bg_color = pal["stage_bg"] as Color
		stage_style.border_color = pal["stage_border"] as Color
		stage_style.set_border_width_all(1)
		stage_style.set_corner_radius_all(4)
		stage_style.content_margin_left = 10
		stage_style.content_margin_right = 10
		stage_style.content_margin_top = 10
		stage_style.content_margin_bottom = 10
		_stage_panel.add_theme_stylebox_override("panel", stage_style)

	if _progress_track != null:
		_progress_track.color = pal["progress_track"] as Color
	if _progress_fill != null:
		_progress_fill.color = pal["progress_fill"] as Color

	if _text_view != null:
		_text_view.add_theme_color_override("default_color", pal["text_color"] as Color)

	if _fallback_panel != null:
		var fb_style: StyleBoxFlat = StyleBoxFlat.new()
		fb_style.bg_color = pal["fallback_bg"] as Color
		fb_style.border_color = pal["fallback_border"] as Color
		fb_style.set_border_width_all(1)
		fb_style.set_corner_radius_all(4)
		fb_style.content_margin_left = 12
		fb_style.content_margin_right = 12
		fb_style.content_margin_top = 12
		fb_style.content_margin_bottom = 12
		_fallback_panel.add_theme_stylebox_override("panel", fb_style)

	if _fallback_text != null:
		_fallback_text.add_theme_color_override("default_color", pal["fallback_text"] as Color)

	if _chapter_tree != null:
		var tree_style: StyleBoxFlat = StyleBoxFlat.new()
		tree_style.bg_color = pal["tree_bg"] as Color
		tree_style.border_color = pal["tree_border"] as Color
		tree_style.set_border_width_all(1)
		tree_style.set_corner_radius_all(4)
		tree_style.set_content_margin_all(4)
		_chapter_tree.add_theme_stylebox_override("panel", tree_style)
		_chapter_tree.add_theme_color_override("font_color", pal["tree_text"] as Color)
		_chapter_tree.add_theme_color_override("font_selected_color", pal["tree_selected"] as Color)

	if _card_panel != null:
		var card_style: StyleBoxFlat = StyleBoxFlat.new()
		card_style.bg_color = pal["card_bg"] as Color
		card_style.border_color = pal["card_border"] as Color
		card_style.set_border_width_all(1)
		card_style.set_corner_radius_all(4)
		card_style.set_content_margin_all(8)
		_card_panel.add_theme_stylebox_override("panel", card_style)

	if _note_input != null:
		var note_style: StyleBoxFlat = StyleBoxFlat.new()
		note_style.bg_color = pal["input_bg"] as Color
		note_style.border_color = pal["input_border"] as Color
		note_style.set_border_width_all(1)
		note_style.set_corner_radius_all(3)
		note_style.set_content_margin_all(4)
		_note_input.add_theme_stylebox_override("normal", note_style)
		_note_input.add_theme_stylebox_override("read_only", note_style)
		_note_input.add_theme_color_override("font_color", pal["ui_text"] as Color)

	if _postit_list != null:
		var list_style: StyleBoxFlat = StyleBoxFlat.new()
		list_style.bg_color = pal["list_bg"] as Color
		list_style.border_color = pal["tree_border"] as Color
		list_style.set_border_width_all(1)
		list_style.set_corner_radius_all(4)
		list_style.set_content_margin_all(4)
		_postit_list.add_theme_stylebox_override("panel", list_style)
		_postit_list.add_theme_color_override("font_color", pal["ui_text"] as Color)

	var ui_text_color: Color = pal["ui_text"] as Color
	var ui_muted_color: Color = pal["ui_muted"] as Color
	var notice_color: Color = pal["notice_color"] as Color
	for lbl: Label in [
		_header_title_label,
		_left_title_label,
		_viewer_header_label,
		_tray_title_label,
		_card_title_label,
		_note_lbl,
		_tags_lbl,
		_list_title_label,
		_font_size_label,
		_column_width_label,
		_zoom_label,
	]:
		if lbl != null:
			lbl.add_theme_color_override("font_color", ui_text_color)

	for muted_lbl: Label in [_tray_hint_label, _postit_empty_label]:
		if muted_lbl != null:
			muted_lbl.add_theme_color_override("font_color", ui_muted_color)

	if _media_notice_label != null:
		_media_notice_label.add_theme_color_override("font_color", notice_color)


# ---------------------------------------------------------------------------
# Post-its: estado, sobreposição ancorada ao scroll e interação
# ---------------------------------------------------------------------------

func _color_label(color_key: String) -> String:
	if COLOR_LABELS.has(color_key):
		return Localization.t("reader.color_" + color_key)
	return color_key


func refresh_localization() -> void:
	if _header_title_label != null:
		if _projection == null:
			_header_title_label.text = Localization.t("reader.title")
		elif _clean_note_mode:
			_header_title_label.text = _projection.title
		else:
			_header_title_label.text = Localization.t("reader.shelf_header", {
				"title": _projection.title,
				"count": _projection.items.size(),
			})
		_header_title_label.tooltip_text = _header_title_label.text
	if _theme_selector != null:
		var saved_sel: int = _theme_selector.selected
		for idx: int in range(THEME_IDS.size()):
			if idx < _theme_selector.item_count:
				_theme_selector.set_item_text(idx, Localization.t("reader.theme_" + THEME_IDS[idx]))
		if saved_sel >= 0 and saved_sel < _theme_selector.item_count:
			_theme_selector.selected = saved_sel
	if _col_dec_button != null:
		_col_dec_button.tooltip_text = Localization.t("reader.col_dec_tooltip")
	if _col_inc_button != null:
		_col_inc_button.tooltip_text = Localization.t("reader.col_inc_tooltip")
	if _export_md_button != null:
		_export_md_button.text = Localization.t("reader.export_md")
	if _close_button != null:
		_close_button.text = Localization.t("reader.close")
	if _left_title_label != null:
		_left_title_label.text = Localization.t("reader.outline_title")
	if _prev_button != null:
		_prev_button.text = Localization.t("reader.prev_button")
	if _next_button != null:
		_next_button.text = Localization.t("reader.next_button")
	if _pdf_mode_button != null and _pdf_mode_button.visible:
		_update_pdf_mode_button(true)
	if _fit_width_button != null:
		_fit_width_button.text = Localization.t("reader.fit_width")
	if _fit_page_button != null:
		_fit_page_button.text = Localization.t("reader.fit_page")
	if _focus_button != null:
		_focus_button.text = Localization.t("reader.focus_exit" if _focus_mode else "reader.focus_enter")
	if _tray_title_label != null:
		_tray_title_label.text = Localization.t("reader.tray_title")
	if _tray_hint_label != null:
		_tray_hint_label.text = Localization.t("reader.tray_hint")
	for color_key: String in _tray_swatches.keys():
		var swatch: Panel = _tray_swatches[color_key] as Panel
		if is_instance_valid(swatch):
			swatch.tooltip_text = Localization.t("reader.swatch_tooltip", {"color": _color_label(color_key)})
	for color_key: String in _card_swatches.keys():
		var swatch: Panel = _card_swatches[color_key] as Panel
		if is_instance_valid(swatch):
			swatch.tooltip_text = _color_label(color_key)
	if _card_title_label != null:
		_card_title_label.text = Localization.t("reader.card_title")
	if _note_lbl != null:
		_note_lbl.text = Localization.t("reader.note_label")
	if _note_input != null:
		_note_input.placeholder_text = Localization.t("reader.note_placeholder")
	if _tags_lbl != null:
		_tags_lbl.text = Localization.t("reader.tags_label")
	if _tags_input != null:
		_tags_input.placeholder_text = Localization.t("reader.tags_placeholder")
	if _card_save_button != null:
		_card_save_button.text = Localization.t("reader.save_button")
	if _card_tear_button != null:
		_card_tear_button.text = Localization.t("reader.tear_button")
	_disarm_tear_confirm()
	if _scope_page_button != null:
		_scope_page_button.text = Localization.t("reader.scope_page")
	if _scope_book_button != null:
		_scope_book_button.text = Localization.t("reader.scope_book")
	if _export_dialog != null:
		_export_dialog.title = Localization.t("reader.export_dialog_title")
		_export_dialog.filters = PackedStringArray(["*.md ; %s" % Localization.t("reader.export_filter_md")])
	if not _armed_color.is_empty() and _armed_hint_label != null:
		_armed_hint_label.text = Localization.t("reader.armed_hint", {"color": _color_label(_armed_color).to_lower()})
	_update_scope_buttons()
	_refresh_postit_list()
	if _projection == null or _projection.items.is_empty():
		if _viewer_header_label != null:
			_viewer_header_label.text = Localization.t("reader.no_items")
		if _fallback_text != null and _fallback_panel != null and _fallback_panel.visible:
			_fallback_text.text = Localization.t("reader.empty_shelf")


func _format_tags_hash(tags: Array[String]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for tag: String in tags:
		parts.append("#" + tag)
	return " ".join(parts)


func _parse_tags_input(raw_text: String) -> Array:
	var parsed: Array = []
	var flattened: String = raw_text.replace(",", " ").replace("\t", " ")
	for token: String in flattened.split(" ", false):
		var clean: String = token.strip_edges()
		if not clean.is_empty():
			parsed.append(clean)
	return parsed


func _find_page_postit(postit_id: String) -> AnchorRecord:
	if postit_id.is_empty():
		return null
	for anchor: AnchorRecord in _page_postits:
		if anchor != null and anchor.id == postit_id:
			return anchor
	return null


func _reset_postit_interaction() -> void:
	_cancel_tray_drag()
	_note_drag_id = ""
	_note_drag_moved = false
	_selected_postit_id = ""
	_card_loaded_id = ""
	_set_armed_color("")
	_clear_postit_nodes()
	_page_postits.clear()
	_displayed_postit_entries.clear()
	if _postit_list != null:
		_postit_list.clear()
	if _postit_empty_label != null:
		_postit_empty_label.visible = true
	if _card_panel != null:
		_card_panel.visible = false


func _set_armed_color(color_key: String) -> void:
	_armed_color = "" if color_key.strip_edges().is_empty() else PostitQuery.normalize_color(color_key)
	if _armed_hint_label != null:
		_armed_hint_label.visible = not _armed_color.is_empty()
		if not _armed_color.is_empty():
			_armed_hint_label.text = Localization.t("reader.armed_hint", {"color": _color_label(_armed_color).to_lower()})
	var cursor: Control.CursorShape = Control.CURSOR_ARROW if _armed_color.is_empty() else Control.CURSOR_CROSS
	if _image_scroll != null:
		_image_scroll.mouse_default_cursor_shape = cursor
	if _text_view != null:
		_text_view.mouse_default_cursor_shape = cursor
	if _fallback_text != null:
		_fallback_text.mouse_default_cursor_shape = cursor
	_style_tray_swatches()


func _get_active_postit_host() -> Control:
	if _image_scroll != null and _image_scroll.visible and _current_texture != null:
		return _texture_rect
	if _text_stage != null and _text_stage.visible:
		return _text_stage
	if _fallback_panel != null and _fallback_panel.visible:
		return _fallback_text
	return null


func _get_content_rect() -> Rect2:
	var host: Control = _get_active_postit_host()
	if host == null:
		return Rect2()
	if host == _texture_rect:
		var tex_size: Vector2 = Vector2(_current_texture.get_size())
		if tex_size.x <= 0.0 or tex_size.y <= 0.0 or host.size.x <= 0.0 or host.size.y <= 0.0:
			return Rect2()
		var scale_factor: float = minf(host.size.x / tex_size.x, host.size.y / tex_size.y)
		var shown_size: Vector2 = tex_size * scale_factor
		return Rect2((host.size - shown_size) * 0.5, shown_size)
	if host == _text_stage:
		var stage_w: float = host.size.x
		if stage_w <= 0.0:
			return Rect2()
		var col_w: float = minf(stage_w, float(_column_width_px))
		var col_x: float = maxf((stage_w - col_w) * 0.5, 0.0)
		var content_h: float = _compute_text_content_height()
		var scroll_y: float = _get_text_scroll_offset()
		return Rect2(Vector2(col_x, -scroll_y), Vector2(col_w, content_h))
	var fb_scroll_y: float = _get_fallback_scroll_offset()
	var fb_height: float = maxf(host.size.y, float(_fallback_text.get_content_height())) if _fallback_text != null else host.size.y
	return Rect2(Vector2(0.0, -fb_scroll_y), Vector2(host.size.x, fb_height))


func _refresh_postit_overlay() -> void:
	if _postit_layer == null:
		return
	var host: Control = _get_active_postit_host()
	if host == null:
		_postit_layer.visible = false
		return
	if _postit_layer.get_parent() != host:
		var old_parent: Node = _postit_layer.get_parent()
		if old_parent != null:
			old_parent.remove_child(_postit_layer)
		host.add_child(_postit_layer)
		_postit_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_postit_layer.clip_contents = (host != _texture_rect)
	_postit_layer.visible = true
	_layout_postit_notes()


func _layout_postit_notes() -> void:
	if _postit_nodes.is_empty():
		return
	var content_rect: Rect2 = _get_content_rect()
	var has_area: bool = content_rect.size.x > 0.0 and content_rect.size.y > 0.0
	for note_var: Variant in _postit_nodes.values():
		var note: Panel = note_var as Panel
		if not is_instance_valid(note):
			continue
		note.visible = has_area
		if has_area:
			_place_note(note, Vector2(float(note.get_meta("u")), float(note.get_meta("v"))), content_rect)


func _place_note(note: Panel, uv: Vector2, content_rect: Rect2) -> void:
	var note_rect: Rect2 = PostitCanvasMath.compute_note_rect(uv, content_rect, NOTE_SIZE)
	note.position = note_rect.position
	note.size = note_rect.size


func _clear_postit_nodes() -> void:
	for note_var: Variant in _postit_nodes.values():
		var note: Panel = note_var as Panel
		if is_instance_valid(note):
			_free_node_safe(note)
	_postit_nodes.clear()


func _free_node_safe(node: Node) -> void:
	if node == null or not is_instance_valid(node):
		return
	if node.get_parent() != null:
		node.get_parent().remove_child(node)
	if node.is_inside_tree():
		node.queue_free()
	else:
		node.free()


func _reload_page_postits(preferred_postit_id: String, focus_note: bool) -> void:
	_clear_postit_nodes()
	_page_postits.clear()
	var item: ShelfItem = _get_current_item()
	if item != null:
		_page_postits = PostitQuery.get_postits_for_page(_snapshot, item.source_id, item.locator)

	if not preferred_postit_id.is_empty() and _find_page_postit(preferred_postit_id) != null:
		_selected_postit_id = preferred_postit_id
	elif _find_page_postit(_selected_postit_id) == null:
		_selected_postit_id = ""

	if _postit_layer != null:
		for anchor: AnchorRecord in _page_postits:
			var note: Panel = _create_note_node(anchor)
			_postit_layer.add_child(note)
			_postit_nodes[anchor.id] = note
			_apply_note_style(note)

	_refresh_postit_list()
	_refresh_postit_card(false)
	_layout_postit_notes()
	if focus_note and not _selected_postit_id.is_empty() and _note_input != null and _note_input.is_inside_tree():
		_note_input.grab_focus()


func _collect_all_book_postit_entries() -> Array[Dictionary]:
	var entries: Array[Dictionary] = []
	if _projection == null or _snapshot == null:
		return entries

	var seen_pages: Dictionary = {}
	for idx: int in range(_projection.items.size()):
		var item: ShelfItem = _projection.items[idx]
		if item == null:
			continue
		var page_key: String = "%s\u001F%s" % [item.source_id.strip_edges(), item.locator.strip_edges()]
		if seen_pages.has(page_key):
			continue
		seen_pages[page_key] = true
		var postits: Array[AnchorRecord] = PostitQuery.get_postits_for_page(
			_snapshot,
			item.source_id,
			item.locator
		)
		for anc: AnchorRecord in postits:
			entries.append({
				"anchor": anc,
				"item_index": idx,
				"locator": item.locator,
				"source_id": item.source_id,
			})
	return entries


func _update_scope_buttons() -> void:
	if _scope_page_button != null:
		_scope_page_button.button_pressed = not _postit_scope_all_book
	if _scope_book_button != null:
		_scope_book_button.button_pressed = _postit_scope_all_book
	if _list_title_label != null:
		_list_title_label.text = Localization.t("reader.list_book_title" if _postit_scope_all_book else "reader.list_page_title")


func _create_note_node(anchor: AnchorRecord) -> Panel:
	var pos: Vector2 = PostitQuery.extract_pos(anchor)
	var note: Panel = Panel.new()
	note.custom_minimum_size = NOTE_SIZE
	note.size = NOTE_SIZE
	note.mouse_filter = Control.MOUSE_FILTER_PASS
	note.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	note.tooltip_text = _build_note_tooltip(anchor)
	note.set_meta("postit_id", anchor.id)
	note.set_meta("color", PostitQuery.extract_color(anchor))
	note.set_meta("edge", PostitQuery.extract_edge(anchor))
	note.set_meta("u", pos.x)
	note.set_meta("v", pos.y)

	var label: Label = Label.new()
	label.text = _build_note_preview(anchor)
	label.mouse_filter = Control.MOUSE_FILTER_IGNORE
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.clip_text = true
	label.add_theme_font_size_override("font_size", 10)
	label.add_theme_color_override("font_color", Color(0.14, 0.11, 0.07, 1.0))
	note.add_child(label)
	label.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT, Control.PRESET_MODE_MINSIZE, 4)

	note.gui_input.connect(_on_note_gui_input.bind(note))
	return note


func _build_note_preview(anchor: AnchorRecord) -> String:
	var first_line: String = ""
	var lines: PackedStringArray = anchor.note.replace("\r", "\n").split("\n", false)
	if not lines.is_empty():
		first_line = lines[0].strip_edges()
	if first_line.is_empty() and not anchor.tags.is_empty():
		first_line = "#" + anchor.tags[0]
	if first_line.is_empty():
		return "·"
	if first_line.length() > NOTE_PREVIEW_MAX_CHARS:
		return first_line.substr(0, NOTE_PREVIEW_MAX_CHARS - 1).strip_edges() + "…"
	return first_line


func _build_note_tooltip(anchor: AnchorRecord) -> String:
	var lines: PackedStringArray = PackedStringArray()
	lines.append(Localization.t("reader.note_tooltip_header", {"color": _color_label(PostitQuery.extract_color(anchor)).to_lower()}))
	if not anchor.note.is_empty():
		lines.append(anchor.note)
	if not anchor.tags.is_empty():
		lines.append(_format_tags_hash(anchor.tags))
	var edge: String = PostitQuery.extract_edge(anchor)
	if edge == "top":
		lines.append(Localization.t("reader.tab_top"))
	elif edge == "right":
		lines.append(Localization.t("reader.tab_right"))
	return "\n".join(lines)


func _apply_note_style(note: Panel) -> void:
	var color_key: String = str(note.get_meta("color", PostitQuery.DEFAULT_COLOR))
	var edge: String = str(note.get_meta("edge", "none"))
	var selected: bool = str(note.get_meta("postit_id", "")) == _selected_postit_id
	var base_color: Color = Postit3DLayout.get_color_albedo(color_key)
	var border_width: int = 2 if selected else 1
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = base_color
	style.border_color = SELECTION_COLOR if selected else base_color.darkened(0.5)
	style.set_border_width_all(border_width)
	if edge == "top":
		style.border_width_top = 5
	elif edge == "right":
		style.border_width_right = 5
	style.set_corner_radius_all(2)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	style.shadow_size = 3
	style.shadow_offset = Vector2(1.0, 2.0)
	note.add_theme_stylebox_override("panel", style)


func _restyle_all_notes() -> void:
	for note_var: Variant in _postit_nodes.values():
		var note: Panel = note_var as Panel
		if is_instance_valid(note):
			_apply_note_style(note)


func _on_note_gui_input(event: InputEvent, note: Panel) -> void:
	var postit_id: String = str(note.get_meta("postit_id", ""))
	if event is InputEventMouseButton:
		var button_event: InputEventMouseButton = event as InputEventMouseButton
		if button_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if button_event.pressed:
			note.move_to_front()
			_note_drag_id = postit_id
			_note_drag_moved = false
			_note_drag_origin_uv = Vector2(float(note.get_meta("u")), float(note.get_meta("v")))
			_note_drag_uv = _note_drag_origin_uv
			_note_press_global = get_global_mouse_position()
			_note_grab_offset = (note.position + note.size * 0.5) - _postit_layer.get_local_mouse_position()
			_select_postit(postit_id)
			note.accept_event()
		elif _note_drag_id == postit_id:
			var moved: bool = _note_drag_moved
			var final_uv: Vector2 = _note_drag_uv
			_note_drag_id = ""
			_note_drag_moved = false
			if moved:
				postit_move_requested.emit(
					postit_id,
					final_uv.x,
					final_uv.y,
					PostitQuery.infer_edge(final_uv.x, final_uv.y)
				)
			note.accept_event()
	elif event is InputEventMouseMotion and _note_drag_id == postit_id:
		if not _note_drag_moved and get_global_mouse_position().distance_to(_note_press_global) < DRAG_THRESHOLD_PX:
			note.accept_event()
			return
		var content_rect: Rect2 = _get_content_rect()
		if content_rect.size.x <= 0.0 or content_rect.size.y <= 0.0:
			return
		_note_drag_moved = true
		var center_point: Vector2 = _postit_layer.get_local_mouse_position() + _note_grab_offset
		_note_drag_uv = PostitCanvasMath.canvas_point_to_uv(center_point, content_rect)
		note.set_meta("u", _note_drag_uv.x)
		note.set_meta("v", _note_drag_uv.y)
		note.set_meta("edge", PostitQuery.infer_edge(_note_drag_uv.x, _note_drag_uv.y))
		_apply_note_style(note)
		_place_note(note, _note_drag_uv, content_rect)
		note.accept_event()


func _select_postit(postit_id: String) -> void:
	var changed: bool = postit_id != _selected_postit_id
	if changed:
		_flush_dirty_postit_card()
		_disarm_tear_confirm()
	_selected_postit_id = postit_id
	_restyle_all_notes()
	_sync_list_selection()
	_refresh_postit_card(changed)


func _sync_list_selection() -> void:
	if _postit_list == null:
		return
	_postit_list.deselect_all()
	for idx: int in range(_displayed_postit_entries.size()):
		var anc: AnchorRecord = _displayed_postit_entries[idx].get("anchor", null) as AnchorRecord
		if anc != null and anc.id == _selected_postit_id:
			_postit_list.select(idx)
			return


func _refresh_postit_list() -> void:
	_displayed_postit_entries.clear()
	if _postit_scope_all_book:
		_displayed_postit_entries = _collect_all_book_postit_entries()
	else:
		for anchor: AnchorRecord in _page_postits:
			_displayed_postit_entries.append({
				"anchor": anchor,
				"item_index": _current_item_index,
				"locator": anchor.locator,
				"source_id": anchor.source_id,
			})

	_update_scope_buttons()
	if _postit_list == null:
		return
	_postit_list.clear()
	for entry: Dictionary in _displayed_postit_entries:
		var anchor: AnchorRecord = entry["anchor"] as AnchorRecord
		var item_idx: int = int(entry["item_index"])
		var color_key: String = PostitQuery.extract_color(anchor)
		var label_text: String = "%s · %s" % [_color_label(color_key), _build_note_preview(anchor)]
		if _postit_scope_all_book:
			label_text = Localization.t("reader.list_book_prefix", {"page": item_idx + 1, "label": label_text})
		var row_index: int = _postit_list.add_item(label_text)
		var tint: Color = Postit3DLayout.get_color_albedo(color_key)
		_postit_list.set_item_custom_bg_color(row_index, Color(tint.r, tint.g, tint.b, 0.30))
		_postit_list.set_item_tooltip(row_index, _build_note_tooltip(anchor))
	if _postit_empty_label != null:
		_postit_empty_label.visible = _displayed_postit_entries.is_empty()
		_postit_empty_label.text = Localization.t("reader.list_book_empty" if _postit_scope_all_book else "reader.list_page_empty")
	_sync_list_selection()


func _refresh_postit_card(force_reload: bool) -> void:
	if _card_panel == null:
		return
	var anchor: AnchorRecord = _find_page_postit(_selected_postit_id)
	_card_panel.visible = anchor != null
	if anchor == null:
		_card_loaded_id = ""
		return
	if not force_reload and _card_loaded_id == anchor.id:
		return
	_disarm_tear_confirm()
	_card_loaded_id = anchor.id
	_card_color = PostitQuery.extract_color(anchor)
	_note_input.text = anchor.note
	_tags_input.text = _format_tags_hash(anchor.tags)
	_style_card_swatches()


func _make_swatch(color_key: String, swatch_size: Vector2, tip: String) -> Panel:
	var swatch: Panel = Panel.new()
	swatch.custom_minimum_size = swatch_size
	swatch.mouse_filter = Control.MOUSE_FILTER_STOP
	swatch.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	swatch.tooltip_text = tip
	_style_swatch(swatch, color_key, false)
	return swatch


func _style_swatch(swatch: Panel, color_key: String, highlighted: bool) -> void:
	var base_color: Color = Postit3DLayout.get_color_albedo(color_key)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = base_color
	style.border_color = SELECTION_COLOR if highlighted else base_color.darkened(0.5)
	style.set_border_width_all(3 if highlighted else 1)
	style.set_corner_radius_all(3)
	swatch.add_theme_stylebox_override("panel", style)


func _style_tray_swatches() -> void:
	for color_key: String in _tray_swatches.keys():
		_style_swatch(_tray_swatches[color_key] as Panel, color_key, color_key == _armed_color)


func _style_card_swatches() -> void:
	for color_key: String in _card_swatches.keys():
		_style_swatch(_card_swatches[color_key] as Panel, color_key, color_key == _card_color)


func _on_tray_swatch_input(event: InputEvent, color_key: String) -> void:
	if event is InputEventMouseButton:
		var button_event: InputEventMouseButton = event as InputEventMouseButton
		if button_event.button_index != MOUSE_BUTTON_LEFT:
			return
		if button_event.pressed:
			_tray_drag_color = color_key
			_tray_dragging = false
			_tray_press_global = get_global_mouse_position()
		elif _tray_drag_color == color_key:
			var was_dragging: bool = _tray_dragging
			_cancel_tray_drag()
			if was_dragging:
				_place_postit_at_mouse(color_key)
			else:
				_set_armed_color("" if _armed_color == color_key else color_key)
	elif event is InputEventMouseMotion and _tray_drag_color == color_key:
		var mouse_global: Vector2 = get_global_mouse_position()
		if not _tray_dragging:
			if mouse_global.distance_to(_tray_press_global) < DRAG_THRESHOLD_PX:
				return
			_tray_dragging = true
			_start_ghost(color_key)
		_move_ghost()


func _start_ghost(color_key: String) -> void:
	_free_ghost()
	_ghost = Panel.new()
	_ghost.custom_minimum_size = NOTE_SIZE
	_ghost.size = NOTE_SIZE
	_ghost.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_ghost.modulate = Color(1.0, 1.0, 1.0, 0.85)
	var base_color: Color = Postit3DLayout.get_color_albedo(color_key)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = base_color
	style.border_color = base_color.darkened(0.5)
	style.set_border_width_all(1)
	style.set_corner_radius_all(2)
	style.shadow_color = Color(0.0, 0.0, 0.0, 0.45)
	style.shadow_size = 5
	style.shadow_offset = Vector2(2.0, 3.0)
	_ghost.add_theme_stylebox_override("panel", style)
	add_child(_ghost)


func _move_ghost() -> void:
	if _ghost != null:
		_ghost.global_position = get_global_mouse_position() - NOTE_SIZE * 0.5


func _free_ghost() -> void:
	if _ghost != null:
		_free_node_safe(_ghost)
	_ghost = null


func _cancel_tray_drag() -> void:
	_tray_drag_color = ""
	_tray_dragging = false
	_free_ghost()


func _place_postit_at_mouse(color_key: String) -> bool:
	var item: ShelfItem = _get_current_item()
	if item == null:
		show_feedback(Localization.t("reader.err_no_page_for_postit"), true)
		return false
	var host: Control = _get_active_postit_host()
	if host == null or _postit_layer == null:
		show_feedback(Localization.t("reader.err_no_visible_area"), true)
		return false

	var clip_host: Control = _image_scroll if host == _texture_rect else host
	var content_rect: Rect2 = _get_content_rect()
	var point: Vector2 = _postit_layer.get_local_mouse_position()
	if (
		not clip_host.get_global_rect().has_point(get_global_mouse_position())
		or not PostitCanvasMath.is_point_over_content(point, content_rect)
	):
		show_feedback(Localization.t("reader.err_drop_on_page"), true)
		return false

	var uv: Vector2 = PostitCanvasMath.canvas_point_to_uv(point, content_rect)
	_set_armed_color("")
	postit_create_requested.emit(
		item.source_id,
		item.locator,
		PostitQuery.normalize_color(color_key),
		uv.x,
		uv.y,
		PostitQuery.infer_edge(uv.x, uv.y)
	)
	return true


func _on_postit_list_selected(index: int) -> void:
	if index < 0 or index >= _displayed_postit_entries.size():
		return
	var entry: Dictionary = _displayed_postit_entries[index]
	var anchor: AnchorRecord = entry.get("anchor", null) as AnchorRecord
	if anchor == null:
		return
	var target_item_index: int = int(entry.get("item_index", _current_item_index))
	if target_item_index >= 0 and target_item_index != _current_item_index:
		_select_item(target_item_index)
	_select_postit(anchor.id)


func _on_card_swatch_input(event: InputEvent, color_key: String) -> void:
	if event is InputEventMouseButton:
		var button_event: InputEventMouseButton = event as InputEventMouseButton
		if button_event.button_index == MOUSE_BUTTON_LEFT and button_event.pressed:
			_card_color = color_key
			_style_card_swatches()


func _normalize_tags_for_compare(raw_tags: Array) -> Array[String]:
	var result: Array[String] = []
	for tag_var: Variant in raw_tags:
		var clean: String = CatalogRepository.normalize_tag(str(tag_var))
		if not clean.is_empty() and not result.has(clean):
			result.append(clean)
	result.sort()
	return result


func _has_dirty_postit_card() -> bool:
	if _card_panel == null or not _card_panel.visible or _card_loaded_id.is_empty():
		return false
	if _note_input == null or _tags_input == null:
		return false
	var anchor: AnchorRecord = _find_page_postit(_card_loaded_id)
	if anchor == null and _snapshot != null:
		anchor = _snapshot.get_anchor(_card_loaded_id)
	if anchor == null:
		return false
	if _note_input.text != anchor.note:
		return true
	if _card_color != PostitQuery.extract_color(anchor):
		return true
	var cur_tags: Array[String] = _normalize_tags_for_compare(_parse_tags_input(_tags_input.text))
	var saved_tags: Array[String] = _normalize_tags_for_compare(anchor.tags)
	return cur_tags != saved_tags


func _flush_dirty_postit_card() -> bool:
	if not _has_dirty_postit_card():
		return false
	postit_edit_requested.emit(
		_card_loaded_id,
		_note_input.text,
		_parse_tags_input(_tags_input.text),
		_card_color
	)
	return true


func _disarm_tear_confirm() -> void:
	_tear_confirm_armed_id = ""
	_tear_confirm_deadline_msec = 0
	if _card_tear_button != null:
		_card_tear_button.text = Localization.t("reader.tear_button")
	_sync_reader_process_state()


func _on_card_save_pressed() -> void:
	if _selected_postit_id.is_empty():
		show_feedback(Localization.t("reader.err_select_save"), true)
		return
	_disarm_tear_confirm()
	postit_edit_requested.emit(
		_selected_postit_id,
		_note_input.text,
		_parse_tags_input(_tags_input.text),
		_card_color
	)


func _on_card_delete_pressed() -> void:
	if _selected_postit_id.is_empty():
		show_feedback(Localization.t("reader.err_select_delete"), true)
		return
	var now_ms: int = Time.get_ticks_msec()
	if _tear_confirm_armed_id == _selected_postit_id and now_ms < _tear_confirm_deadline_msec:
		_disarm_tear_confirm()
		postit_delete_requested.emit(_selected_postit_id)
		return
	_tear_confirm_armed_id = _selected_postit_id
	_tear_confirm_deadline_msec = now_ms + int(CONFIRM_TIMEOUT_SEC * 1000.0)
	if _card_tear_button != null:
		_card_tear_button.text = Localization.t("ui.confirm_again")
	_sync_reader_process_state()


func _on_theme_selector_selected(index: int) -> void:
	if _syncing_theme_selector:
		return
	if index >= 0 and index < THEME_IDS.size():
		set_reading_theme(THEME_IDS[index])


func _on_export_md_pressed() -> void:
	var item: ShelfItem = _get_current_item()
	if item == null or item.source_id.strip_edges().is_empty():
		show_feedback(Localization.t("reader.err_export_no_source"), true)
		return
	if _export_dialog == null:
		return
	var base_name: String = AdapterUtils.slugify_id(
		item.source.title if item.source != null else item.source_id,
		40
	)
	_export_dialog.current_file = "%s_postits.md" % base_name
	_export_dialog.popup_centered_ratio(0.6)


func _on_export_file_selected(selected_path: String) -> void:
	export_current_postits_to_markdown(selected_path)


func _build_ui() -> void:
	_backdrop = ColorRect.new()
	_backdrop.name = "Backdrop"
	_backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(_backdrop)
	_backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Painel fixado por âncoras proporcionais (~92% x ~86%)
	_main_panel = PanelContainer.new()
	_main_panel.name = "ReaderMainPanel"
	add_child(_main_panel)
	_main_panel.anchor_left = 0.04
	_main_panel.anchor_top = 0.05
	_main_panel.anchor_right = 0.96
	_main_panel.anchor_bottom = 0.91
	_main_panel.offset_left = 0.0
	_main_panel.offset_top = 0.0
	_main_panel.offset_right = 0.0
	_main_panel.offset_bottom = 0.0
	_main_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_main_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_main_panel.clip_contents = true

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	_main_panel.add_child(root_vbox)

	# Barra superior com título, temas, tipografia, largura, exportar .md e fechar
	var top_bar: HBoxContainer = HBoxContainer.new()
	top_bar.add_theme_constant_override("separation", 6)
	root_vbox.add_child(top_bar)

	_header_title_label = Label.new()
	_header_title_label.text = Localization.t("reader.title")
	_header_title_label.tooltip_text = _header_title_label.text
	_header_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title_label.custom_minimum_size = Vector2(100.0, 0.0)
	_header_title_label.clip_text = true
	_header_title_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_header_title_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	_header_title_label.add_theme_font_size_override("font_size", 17)
	top_bar.add_child(_header_title_label)

	_theme_selector = OptionButton.new()
	_theme_selector.name = "ThemeSelector"
	_theme_selector.focus_mode = Control.FOCUS_NONE
	for tid: String in THEME_IDS:
		_theme_selector.add_item(Localization.t("reader.theme_" + tid))
	_theme_selector.item_selected.connect(_on_theme_selector_selected)
	top_bar.add_child(_theme_selector)

	var font_dec_btn: Button = Button.new()
	font_dec_btn.text = "A-"
	font_dec_btn.focus_mode = Control.FOCUS_NONE
	font_dec_btn.pressed.connect(func() -> void: set_font_size(_font_size_px - 1))
	top_bar.add_child(font_dec_btn)

	_font_size_label = Label.new()
	_font_size_label.custom_minimum_size = Vector2(38.0, 0.0)
	_font_size_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_font_size_label.add_theme_font_size_override("font_size", 12)
	top_bar.add_child(_font_size_label)

	var font_inc_btn: Button = Button.new()
	font_inc_btn.text = "A+"
	font_inc_btn.focus_mode = Control.FOCUS_NONE
	font_inc_btn.pressed.connect(func() -> void: set_font_size(_font_size_px + 1))
	top_bar.add_child(font_inc_btn)

	_col_dec_button = Button.new()
	_col_dec_button.text = "◧"
	_col_dec_button.tooltip_text = Localization.t("reader.col_dec_tooltip")
	_col_dec_button.focus_mode = Control.FOCUS_NONE
	_col_dec_button.pressed.connect(func() -> void: set_column_width(_column_width_px - COLUMN_WIDTH_STEP))
	top_bar.add_child(_col_dec_button)

	_column_width_label = Label.new()
	_column_width_label.custom_minimum_size = Vector2(46.0, 0.0)
	_column_width_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_column_width_label.add_theme_font_size_override("font_size", 12)
	top_bar.add_child(_column_width_label)

	_col_inc_button = Button.new()
	_col_inc_button.text = "◨"
	_col_inc_button.tooltip_text = Localization.t("reader.col_inc_tooltip")
	_col_inc_button.focus_mode = Control.FOCUS_NONE
	_col_inc_button.pressed.connect(func() -> void: set_column_width(_column_width_px + COLUMN_WIDTH_STEP))
	top_bar.add_child(_col_inc_button)

	_export_md_button = Button.new()
	_export_md_button.name = "ExportMdButton"
	_export_md_button.text = Localization.t("reader.export_md")
	_export_md_button.focus_mode = Control.FOCUS_NONE
	_export_md_button.pressed.connect(_on_export_md_pressed)
	top_bar.add_child(_export_md_button)

	_close_button = Button.new()
	_close_button.text = Localization.t("reader.close")
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_reader)
	top_bar.add_child(_close_button)

	# Corpo em 3 colunas
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	root_vbox.add_child(columns)

	# Coluna 1 (Esquerda): sumário recolhível
	var left_col: VBoxContainer = VBoxContainer.new()
	_left_col = left_col
	left_col.custom_minimum_size = Vector2(240.0, 0.0)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 0.95
	left_col.add_theme_constant_override("separation", 6)
	columns.add_child(left_col)

	_left_title_label = Label.new()
	_left_title_label.text = Localization.t("reader.outline_title")
	left_col.add_child(_left_title_label)

	_chapter_tree = Tree.new()
	_chapter_tree.name = "ChapterTree"
	_chapter_tree.hide_root = true
	_chapter_tree.columns = 1
	_chapter_tree.select_mode = Tree.SELECT_SINGLE
	_chapter_tree.allow_reselect = false
	_chapter_tree.focus_mode = Control.FOCUS_NONE
	_chapter_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_chapter_tree.item_selected.connect(_on_chapter_tree_item_selected)
	left_col.add_child(_chapter_tree)

	# Coluna 2 (Centro): visualizador sob demanda
	var center_col: VBoxContainer = VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.size_flags_stretch_ratio = 1.9
	center_col.add_theme_constant_override("separation", 8)
	columns.add_child(center_col)

	_viewer_header_label = Label.new()
	_viewer_header_label.text = ""
	_viewer_header_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	center_col.add_child(_viewer_header_label)

	_media_notice_label = Label.new()
	_media_notice_label.visible = false
	_media_notice_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_media_notice_label.add_theme_font_size_override("font_size", 12)
	center_col.add_child(_media_notice_label)

	_armed_hint_label = Label.new()
	_armed_hint_label.visible = false
	_armed_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_armed_hint_label.add_theme_font_size_override("font_size", 12)
	_armed_hint_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52, 1.0))
	center_col.add_child(_armed_hint_label)

	_stage_panel = PanelContainer.new()
	_stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.add_child(_stage_panel)

	var stage_stack: VBoxContainer = VBoxContainer.new()
	stage_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_stage_panel.add_child(stage_stack)

	_progress_track = ColorRect.new()
	_progress_track.name = "ReadingProgressTrack"
	_progress_track.visible = false
	_progress_track.custom_minimum_size = Vector2(0.0, 2.0)
	_progress_track.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_progress_track.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_progress_track.mouse_filter = Control.MOUSE_FILTER_IGNORE
	stage_stack.add_child(_progress_track)

	_progress_fill = ColorRect.new()
	_progress_fill.name = "ReadingProgressFill"
	_progress_fill.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_progress_fill.anchor_left = 0.0
	_progress_fill.anchor_top = 0.0
	_progress_fill.anchor_right = 0.0
	_progress_fill.anchor_bottom = 1.0
	_progress_fill.offset_left = 0.0
	_progress_fill.offset_top = 0.0
	_progress_fill.offset_right = 0.0
	_progress_fill.offset_bottom = 0.0
	_progress_track.add_child(_progress_fill)

	_image_scroll = ScrollContainer.new()
	_image_scroll.visible = false
	_image_scroll.custom_minimum_size = Vector2(280.0, 260.0)
	_image_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_image_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_image_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_image_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_image_scroll.gui_input.connect(_on_image_gui_input)
	_image_scroll.resized.connect(_apply_image_layout)
	stage_stack.add_child(_image_scroll)

	_texture_rect = TextureRect.new()
	_texture_rect.mouse_filter = Control.MOUSE_FILTER_PASS
	_texture_rect.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_texture_rect.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_texture_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_texture_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	_image_scroll.add_child(_texture_rect)

	# Host de texto com rolagem explícita para ancorar post-its ao deslocamento vertical (BUG-25)
	_text_stage = Control.new()
	_text_stage.name = "TextStage"
	_text_stage.visible = false
	_text_stage.clip_contents = true
	_text_stage.custom_minimum_size = Vector2(0.0, 260.0)
	_text_stage.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_stage.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_stage.resized.connect(_on_text_stage_resized)
	stage_stack.add_child(_text_stage)

	_text_scroll = ScrollContainer.new()
	_text_scroll.name = "TextScroll"
	_text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_text_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	_text_scroll.resized.connect(_on_text_stage_resized)
	_text_stage.add_child(_text_scroll)
	_text_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var text_vbar: VScrollBar = _text_scroll.get_v_scroll_bar()
	if text_vbar != null:
		text_vbar.value_changed.connect(_on_text_scroll_changed)

	_text_column_margin = MarginContainer.new()
	_text_column_margin.name = "TextColumnMargin"
	_text_column_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_scroll.add_child(_text_column_margin)

	_text_view = RichTextLabel.new()
	_text_view.name = "TextView"
	_text_view.fit_content = true
	_text_view.scroll_active = false
	_text_view.bbcode_enabled = false
	_text_view.selection_enabled = true
	_text_view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_view.gui_input.connect(_on_text_host_gui_input)
	_text_view.resized.connect(_layout_postit_notes)
	_text_column_margin.add_child(_text_view)

	# Camada dos post-its colados
	_postit_layer = Control.new()
	_postit_layer.name = "PostitLayer"
	_postit_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texture_rect.add_child(_postit_layer)
	_postit_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_postit_layer.resized.connect(_layout_postit_notes)

	_fallback_panel = PanelContainer.new()
	_fallback_panel.visible = true
	_fallback_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fallback_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_stack.add_child(_fallback_panel)

	_fallback_text = RichTextLabel.new()
	_fallback_text.custom_minimum_size = Vector2(0.0, 200.0)
	_fallback_text.bbcode_enabled = false
	_fallback_text.selection_enabled = true
	_fallback_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fallback_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fallback_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fallback_text.gui_input.connect(_on_text_host_gui_input)
	var fb_vbar: VScrollBar = _fallback_text.get_v_scroll_bar()
	if fb_vbar != null:
		fb_vbar.value_changed.connect(_on_text_scroll_changed)
	_fallback_panel.add_child(_fallback_text)

	var nav_row: HFlowContainer = HFlowContainer.new()
	_navigation_row = nav_row
	nav_row.alignment = FlowContainer.ALIGNMENT_CENTER
	nav_row.add_theme_constant_override("h_separation", 8)
	nav_row.add_theme_constant_override("v_separation", 4)
	center_col.add_child(nav_row)

	_prev_button = Button.new()
	_prev_button.text = Localization.t("reader.prev_button")
	_prev_button.focus_mode = Control.FOCUS_NONE
	_prev_button.pressed.connect(_on_prev_pressed)
	nav_row.add_child(_prev_button)

	_pdf_mode_button = Button.new()
	_pdf_mode_button.text = Localization.t("reader.pdf_show_image")
	_pdf_mode_button.visible = false
	_pdf_mode_button.focus_mode = Control.FOCUS_NONE
	_pdf_mode_button.pressed.connect(_on_pdf_mode_toggled)
	nav_row.add_child(_pdf_mode_button)

	_next_button = Button.new()
	_next_button.text = Localization.t("reader.next_button")
	_next_button.focus_mode = Control.FOCUS_NONE
	_next_button.pressed.connect(_on_next_pressed)
	nav_row.add_child(_next_button)

	_zoom_box = HBoxContainer.new()
	_zoom_box.visible = false
	_zoom_box.add_theme_constant_override("separation", 4)
	nav_row.add_child(_zoom_box)

	var zoom_out_button: Button = Button.new()
	zoom_out_button.text = "-"
	zoom_out_button.focus_mode = Control.FOCUS_NONE
	zoom_out_button.pressed.connect(_zoom_by.bind(1.0 / ZOOM_STEP))
	_zoom_box.add_child(zoom_out_button)

	_zoom_label = Label.new()
	_zoom_label.text = "100%"
	_zoom_label.custom_minimum_size = Vector2(48.0, 0.0)
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_box.add_child(_zoom_label)

	var zoom_in_button: Button = Button.new()
	zoom_in_button.text = "+"
	zoom_in_button.focus_mode = Control.FOCUS_NONE
	zoom_in_button.pressed.connect(_zoom_by.bind(ZOOM_STEP))
	_zoom_box.add_child(zoom_in_button)

	_fit_width_button = Button.new()
	_fit_width_button.text = Localization.t("reader.fit_width")
	_fit_width_button.focus_mode = Control.FOCUS_NONE
	_fit_width_button.pressed.connect(_set_fit_mode.bind(FIT_WIDTH))
	_zoom_box.add_child(_fit_width_button)

	_fit_page_button = Button.new()
	_fit_page_button.text = Localization.t("reader.fit_page")
	_fit_page_button.focus_mode = Control.FOCUS_NONE
	_fit_page_button.pressed.connect(_set_fit_mode.bind(FIT_PAGE))
	_zoom_box.add_child(_fit_page_button)

	_focus_button = Button.new()
	_focus_button.text = Localization.t("reader.focus_enter")
	_focus_button.focus_mode = Control.FOCUS_NONE
	_focus_button.pressed.connect(func() -> void: _set_focus_mode(not _focus_mode))
	nav_row.add_child(_focus_button)

	_build_postit_column(columns)

	_export_dialog = FileDialog.new()
	_export_dialog.name = "ExportPostitsDialog"
	_export_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_export_dialog.file_mode = FileDialog.FILE_MODE_SAVE_FILE
	_export_dialog.use_native_dialog = DisplayServer.get_name() != "headless"
	var docs_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).strip_edges()
	if not docs_dir.is_empty():
		_export_dialog.current_dir = docs_dir
	_export_dialog.filters = PackedStringArray(["*.md ; %s" % Localization.t("reader.export_filter_md")])
	_export_dialog.title = Localization.t("reader.export_dialog_title")
	_export_dialog.file_selected.connect(_on_export_file_selected)
	add_child(_export_dialog)

	_sync_theme_selector()
	_apply_typography_settings()
	_update_text_column_layout()
	_apply_reading_theme()
	_update_scope_buttons()


func _build_postit_column(columns: HBoxContainer) -> void:
	# Coluna 3 (Direita): bandeja de bloquinhos, cartão compacto, alternância e lista
	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.name = "PostitColumnScroll"
	right_scroll.custom_minimum_size = Vector2(310.0, 0.0)
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_stretch_ratio = 1.15
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_right_scroll = right_scroll
	columns.add_child(right_scroll)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	right_scroll.add_child(right_col)

	_tray_title_label = Label.new()
	_tray_title_label.text = Localization.t("reader.tray_title")
	right_col.add_child(_tray_title_label)

	_tray_hint_label = Label.new()
	_tray_hint_label.text = Localization.t("reader.tray_hint")
	_tray_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_tray_hint_label.add_theme_font_size_override("font_size", 11)
	right_col.add_child(_tray_hint_label)

	var tray_row: HBoxContainer = HBoxContainer.new()
	tray_row.add_theme_constant_override("separation", 6)
	right_col.add_child(tray_row)
	for color_key: String in PostitQuery.VALID_COLORS:
		var tray_swatch: Panel = _make_swatch(
			color_key,
			TRAY_SWATCH_SIZE,
			Localization.t("reader.swatch_tooltip", {"color": _color_label(color_key)})
		)
		tray_swatch.gui_input.connect(_on_tray_swatch_input.bind(color_key))
		tray_row.add_child(tray_swatch)
		_tray_swatches[color_key] = tray_swatch

	_card_panel = PanelContainer.new()
	_card_panel.name = "PostitCard"
	_card_panel.visible = false
	right_col.add_child(_card_panel)

	var card_col: VBoxContainer = VBoxContainer.new()
	card_col.add_theme_constant_override("separation", 5)
	_card_panel.add_child(card_col)

	_card_title_label = Label.new()
	_card_title_label.text = Localization.t("reader.card_title")
	card_col.add_child(_card_title_label)

	var card_colors_row: HBoxContainer = HBoxContainer.new()
	card_colors_row.add_theme_constant_override("separation", 6)
	card_col.add_child(card_colors_row)
	for color_key: String in PostitQuery.VALID_COLORS:
		var card_swatch: Panel = _make_swatch(color_key, CARD_SWATCH_SIZE, _color_label(color_key))
		card_swatch.gui_input.connect(_on_card_swatch_input.bind(color_key))
		card_colors_row.add_child(card_swatch)
		_card_swatches[color_key] = card_swatch

	_note_lbl = Label.new()
	_note_lbl.text = Localization.t("reader.note_label")
	card_col.add_child(_note_lbl)

	_note_input = TextEdit.new()
	_note_input.custom_minimum_size = Vector2(0.0, 84.0)
	_note_input.placeholder_text = Localization.t("reader.note_placeholder")
	_note_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	_note_input.gui_input.connect(_on_text_field_gui_input.bind(_note_input))
	card_col.add_child(_note_input)

	_tags_lbl = Label.new()
	_tags_lbl.text = Localization.t("reader.tags_label")
	card_col.add_child(_tags_lbl)

	_tags_input = LineEdit.new()
	_tags_input.placeholder_text = Localization.t("reader.tags_placeholder")
	_tags_input.gui_input.connect(_on_text_field_gui_input.bind(_tags_input))
	card_col.add_child(_tags_input)

	var card_actions: HBoxContainer = HBoxContainer.new()
	card_actions.add_theme_constant_override("separation", 6)
	card_col.add_child(card_actions)

	_card_save_button = Button.new()
	_card_save_button.text = Localization.t("reader.save_button")
	_card_save_button.focus_mode = Control.FOCUS_NONE
	_card_save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_card_save_button.pressed.connect(_on_card_save_pressed)
	card_actions.add_child(_card_save_button)

	_card_tear_button = Button.new()
	_card_tear_button.text = Localization.t("reader.tear_button")
	_card_tear_button.focus_mode = Control.FOCUS_NONE
	_card_tear_button.pressed.connect(_on_card_delete_pressed)
	card_actions.add_child(_card_tear_button)

	var scope_row: HBoxContainer = HBoxContainer.new()
	scope_row.add_theme_constant_override("separation", 4)
	right_col.add_child(scope_row)

	_scope_page_button = Button.new()
	_scope_page_button.name = "ScopePageButton"
	_scope_page_button.text = Localization.t("reader.scope_page")
	_scope_page_button.toggle_mode = true
	_scope_page_button.focus_mode = Control.FOCUS_NONE
	_scope_page_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scope_page_button.pressed.connect(func() -> void: set_postit_scope_all_book(false))
	scope_row.add_child(_scope_page_button)

	_scope_book_button = Button.new()
	_scope_book_button.name = "ScopeBookButton"
	_scope_book_button.text = Localization.t("reader.scope_book")
	_scope_book_button.toggle_mode = true
	_scope_book_button.focus_mode = Control.FOCUS_NONE
	_scope_book_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_scope_book_button.pressed.connect(func() -> void: set_postit_scope_all_book(true))
	scope_row.add_child(_scope_book_button)

	_list_title_label = Label.new()
	_list_title_label.text = Localization.t("reader.list_page_title")
	right_col.add_child(_list_title_label)

	_postit_list = ItemList.new()
	_postit_list.name = "PostitList"
	_postit_list.custom_minimum_size = Vector2(0.0, 96.0)
	_postit_list.focus_mode = Control.FOCUS_NONE
	_postit_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_postit_list.item_selected.connect(_on_postit_list_selected)
	right_col.add_child(_postit_list)

	_postit_empty_label = Label.new()
	_postit_empty_label.text = Localization.t("reader.list_page_empty")
	_postit_empty_label.add_theme_font_size_override("font_size", 11)
	right_col.add_child(_postit_empty_label)

	_feedback_label = Label.new()
	_feedback_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_feedback_label.text = ""
	right_col.add_child(_feedback_label)


func _on_chapter_tree_item_selected() -> void:
	if _syncing_tree or _chapter_tree == null:
		return
	var selected: TreeItem = _chapter_tree.get_selected()
	if selected == null:
		return

	var meta_var: Variant = selected.get_metadata(0)
	if not (meta_var is Dictionary):
		return
	var meta: Dictionary = meta_var as Dictionary
	var kind: String = str(meta.get("kind", ""))

	# Clicar em nó de grupo apenas expande/recolhe sem acionar o sidecar/loader
	if kind == BookChapterTree.KIND_GROUP:
		_syncing_tree = true
		selected.collapsed = not selected.collapsed
		selected.deselect(0)
		_syncing_tree = false
		return

	if kind == BookChapterTree.KIND_LEAF:
		var item_index: int = int(meta.get("item_index", -1))
		if item_index < 0 or item_index == _current_item_index:
			return
		_select_item(item_index)


func _on_prev_pressed() -> void:
	if _current_item_index > 0:
		_select_item(_current_item_index - 1)


func _on_next_pressed() -> void:
	if _projection != null and _current_item_index < _projection.items.size() - 1:
		_select_item(_current_item_index + 1)


func _on_text_field_gui_input(event: InputEvent, field: Control) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if key_event.pressed and not key_event.echo and key_event.ctrl_pressed and key_event.keycode == KEY_S:
		_on_card_save_pressed()
		if field != null:
			field.accept_event()
		_mark_input_handled()
		return
	if key_event.pressed and not key_event.echo and key_event.keycode == KEY_ESCAPE:
		if field != null:
			field.release_focus()
			field.accept_event()
		if _has_active_postit_interaction():
			_cancel_active_postit_interaction()
		else:
			close_reader()


func _on_pdf_mode_toggled() -> void:
	var item: ShelfItem = _get_current_item()
	if item == null or not _is_pdf_page_item(item):
		return
	if _current_pdf_showing_image:
		_prefer_image_mode = false
		_render_item_media(item, false, false)
	else:
		_prefer_image_mode = true
		_render_item_media(item, true, true)
