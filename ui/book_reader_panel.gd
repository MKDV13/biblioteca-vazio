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

var _media_loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
var _projection: ShelfProjection = null
var _snapshot: CatalogSnapshot = null
var _current_item_index: int = -1
var _current_texture: ImageTexture = null
var _current_pdf_showing_image: bool = false

const ZOOM_MIN: float = 0.25
const ZOOM_MAX: float = 3.0
const ZOOM_STEP: float = 1.25
const FIT_PAGE: int = 0
const FIT_WIDTH: int = 1
const FIT_MANUAL: int = 2

const NOTE_SIZE: Vector2 = Vector2(56.0, 42.0)
const TRAY_SWATCH_SIZE: Vector2 = Vector2(46.0, 40.0)
const CARD_SWATCH_SIZE: Vector2 = Vector2(30.0, 30.0)
const DRAG_THRESHOLD_PX: float = 5.0
const CLICK_THRESHOLD_PX: float = 5.0
const NOTE_PREVIEW_MAX_CHARS: int = 16
const SELECTION_COLOR: Color = Color(0.20, 0.58, 1.0, 1.0)
const COLOR_LABELS: Dictionary = {
	"yellow": "Amarelo",
	"pink": "Rosa",
	"blue": "Azul",
	"green": "Verde",
	"white": "Branco",
}

var _fit_mode: int = FIT_PAGE
var _zoom: float = 1.0
var _focus_mode: bool = false
var _panning: bool = false
var _pan_travel: float = 0.0
var _image_scroll: ScrollContainer = null
var _zoom_box: HBoxContainer = null
var _zoom_label: Label = null
var _focus_button: Button = null
var _left_col: VBoxContainer = null
var _right_scroll: ScrollContainer = null

var _header_title_label: Label = null
var _close_button: Button = null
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
var _note_grab_offset: Vector2 = Vector2.ZERO
var _note_press_global: Vector2 = Vector2.ZERO
var _text_press_global: Vector2 = Vector2.ZERO

var _postit_list: ItemList = null
var _postit_empty_label: Label = null
var _card_panel: PanelContainer = null
var _tags_input: LineEdit = null
var _note_input: TextEdit = null
var _feedback_label: Label = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func get_media_loader() -> OnDemandMediaLoader:
	if _media_loader == null:
		_media_loader = OnDemandMediaLoader.new()
	return _media_loader


func set_media_loader(loader: OnDemandMediaLoader) -> void:
	_media_loader = loader if loader != null else OnDemandMediaLoader.new()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo or key_event.keycode != KEY_ESCAPE:
		return
	if _armed_color.is_empty() and _tray_drag_color.is_empty() and _note_drag_id.is_empty():
		return
	_cancel_tray_drag()
	_note_drag_id = ""
	_set_armed_color("")
	get_viewport().set_input_as_handled()


func open_projection(
	projection: ShelfProjection,
	snapshot: CatalogSnapshot,
	initial_index: int = 0,
	armed_color: String = ""
) -> void:
	_projection = projection
	_snapshot = snapshot
	_current_item_index = -1
	_current_pdf_showing_image = false
	_reset_postit_interaction()
	_set_armed_color(armed_color)
	visible = true
	_refresh_projection_view(initial_index)
	show_feedback("", false)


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
		_feedback_label.add_theme_color_override("font_color", Color(1.0, 0.56, 0.56, 1.0))
	else:
		_feedback_label.add_theme_color_override("font_color", Color(0.68, 0.90, 0.72, 1.0))


func close_reader() -> void:
	if not visible and _current_texture == null and _media_loader.get_cache_size() == 0:
		return
	visible = false
	_set_focus_mode(false)
	_reset_postit_interaction()
	_clear_loaded_texture()
	_media_loader.clear_cache()
	_clear_chapter_tree()
	_projection = null
	_current_item_index = -1
	_current_pdf_showing_image = false
	closed.emit()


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
		_header_title_label.text = "Leitor 2D"
		_show_empty_shelf_state()
		return

	_header_title_label.text = "Estante: %s (%d)" % [_projection.title, _projection.items.size()]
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
				tree_item.set_custom_color(0, Color(0.86, 0.78, 0.62, 1.0))
			else:
				tree_item.set_custom_color(0, Color(0.88, 0.86, 0.80, 1.0))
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
	_text_view.visible = false
	_fallback_panel.visible = true
	_media_notice_label.visible = false
	_media_notice_label.text = ""
	_pdf_mode_button.visible = false
	_viewer_header_label.text = "Nenhum item disponível"
	_fallback_text.text = "Esta estante não possui itens para exibição no momento."
	_prev_button.disabled = true
	_next_button.disabled = true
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

	var previous_index: int = _current_item_index
	_current_item_index = index
	_selected_postit_id = ""
	_note_drag_id = ""
	_sync_tree_selection(index)

	var item: ShelfItem = _projection.items[index]
	var source_title: String = item.source.title if item.source != null else item.source_id
	_viewer_header_label.text = "%s — %s (%s)" % [item.display_title, source_title, item.locator]

	_prev_button.disabled = index <= 0
	_next_button.disabled = index >= _projection.items.size() - 1

	_reload_page_postits("", false)
	_render_item_media(item, false, true)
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
	var load_result: MediaLoadResult = _media_loader.load_item(
		item.source,
		item.locator,
		prefer_image,
		allow_auto_image_fallback
	)

	if load_result.ok and load_result.kind == "image" and load_result.image != null:
		_current_texture = ImageTexture.create_from_image(load_result.image)
		_texture_rect.texture = _current_texture
		_set_image_visible(true)
		_fit_mode = FIT_WIDTH if _current_texture.get_height() > _current_texture.get_width() else FIT_PAGE
		_apply_image_layout()
		_text_view.visible = false
		_fallback_panel.visible = false
		_current_pdf_showing_image = is_pdf_page
		_set_media_notice(load_result.text_content)
		_update_pdf_mode_button(is_pdf_page)
		return

	_clear_loaded_texture()
	_current_pdf_showing_image = false

	if load_result.ok and load_result.kind == "text":
		_set_image_visible(false)
		_text_view.text = load_result.text_content
		_text_view.visible = true
		_fallback_panel.visible = false
		_set_media_notice("")
		_update_pdf_mode_button(is_pdf_page)
		return

	_set_image_visible(false)
	_text_view.visible = false
	_fallback_panel.visible = true
	_fallback_text.text = _format_fallback_details(item, load_result)
	_set_media_notice("")
	_update_pdf_mode_button(is_pdf_page)


func _set_image_visible(show_image: bool) -> void:
	_image_scroll.visible = show_image
	_zoom_box.visible = show_image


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
	_focus_mode = enabled
	if _left_col != null:
		_left_col.visible = not enabled
		_right_scroll.visible = not enabled
		_focus_button.text = "Sair do foco" if enabled else "Foco"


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
		_pdf_mode_button.text = "Ver texto"
	else:
		_pdf_mode_button.text = "Ver página (imagem)"


func _format_fallback_details(item: ShelfItem, load_result: MediaLoadResult) -> String:
	var source_title: String = item.source.title if item.source != null else "(fonte desconhecida)"
	var source_path: String = item.source.path if item.source != null else "(sem caminho)"
	var lines: PackedStringArray = PackedStringArray([
		"Mídia indisponível para pré-visualização direta.",
		"",
		"Fonte: %s" % source_title,
		"Caminho: %s" % source_path,
		"Locator: %s" % item.locator,
		"Tipo de retorno: %s" % load_result.kind,
		"Código: %s" % load_result.error_code,
		"Detalhe: %s" % load_result.error_message,
	])

	var active_anchor: AnchorRecord = item.anchor
	if active_anchor != null and not active_anchor.meta.is_empty():
		lines.append("")
		lines.append("Metadados da âncora (%s):" % active_anchor.id)
		var keys: Array = active_anchor.meta.keys()
		keys.sort()
		for raw_key: Variant in keys:
			var key_text: String = str(raw_key)
			var val_text: String = _format_meta_value(active_anchor.meta[raw_key])
			lines.append("• %s: %s" % [key_text, val_text])
	elif item.source != null and not item.source.description.is_empty():
		lines.append("")
		lines.append("Descrição da fonte:")
		lines.append(item.source.description)

	return "\n".join(lines)


func _format_meta_value(value: Variant) -> String:
	if value is Array:
		var parts: PackedStringArray = PackedStringArray()
		for entry: Variant in (value as Array):
			parts.append(str(entry))
		return ", ".join(parts)
	if value is bool:
		return "sim" if (value as bool) else "não"
	return str(value)


# ---------------------------------------------------------------------------
# Post-its: estado, sobreposição sobre a folha e interação
# ---------------------------------------------------------------------------

func _color_label(color_key: String) -> String:
	return str(COLOR_LABELS.get(color_key, color_key))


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
			_armed_hint_label.text = "Clique na página para colar o post-it %s — Esc cancela" % _color_label(_armed_color).to_lower()
	var cursor: Control.CursorShape = Control.CURSOR_ARROW if _armed_color.is_empty() else Control.CURSOR_CROSS
	if _image_scroll != null:
		_image_scroll.mouse_default_cursor_shape = cursor
		_text_view.mouse_default_cursor_shape = cursor
		_fallback_text.mouse_default_cursor_shape = cursor
	_style_tray_swatches()


func _get_active_postit_host() -> Control:
	if _image_scroll != null and _image_scroll.visible and _current_texture != null:
		return _texture_rect
	if _text_view != null and _text_view.visible:
		return _text_view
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
	return Rect2(Vector2.ZERO, host.size)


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
	_postit_layer.visible = true
	_layout_postit_notes()


func _layout_postit_notes() -> void:
	if _postit_nodes.is_empty():
		return
	var content_rect: Rect2 = _get_content_rect()
	var has_area: bool = content_rect.size.x > 0.0 and content_rect.size.y > 0.0
	for note_var: Variant in _postit_nodes.values():
		var note: Panel = note_var as Panel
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
			if note.get_parent() != null:
				note.get_parent().remove_child(note)
			note.queue_free()
	_postit_nodes.clear()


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
	if focus_note and not _selected_postit_id.is_empty() and _note_input != null:
		_note_input.grab_focus()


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
	lines.append("Post-it %s" % _color_label(PostitQuery.extract_color(anchor)).to_lower())
	if not anchor.note.is_empty():
		lines.append(anchor.note)
	if not anchor.tags.is_empty():
		lines.append(_format_tags_hash(anchor.tags))
	var edge: String = PostitQuery.extract_edge(anchor)
	if edge == "top":
		lines.append("Aba: topo da folha")
	elif edge == "right":
		lines.append("Aba: lateral direita")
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
		_apply_note_style(note_var as Panel)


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
	_selected_postit_id = postit_id
	_restyle_all_notes()
	_sync_list_selection()
	_refresh_postit_card(changed)


func _sync_list_selection() -> void:
	if _postit_list == null:
		return
	_postit_list.deselect_all()
	for idx: int in range(_page_postits.size()):
		if _page_postits[idx].id == _selected_postit_id:
			_postit_list.select(idx)
			return


func _refresh_postit_list() -> void:
	if _postit_list == null:
		return
	_postit_list.clear()
	for anchor: AnchorRecord in _page_postits:
		var color_key: String = PostitQuery.extract_color(anchor)
		var row_index: int = _postit_list.add_item("%s · %s" % [_color_label(color_key), _build_note_preview(anchor)])
		var tint: Color = Postit3DLayout.get_color_albedo(color_key)
		_postit_list.set_item_custom_bg_color(row_index, Color(tint.r, tint.g, tint.b, 0.30))
		_postit_list.set_item_tooltip(row_index, _build_note_tooltip(anchor))
	_postit_empty_label.visible = _page_postits.is_empty()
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
		if _ghost.get_parent() != null:
			_ghost.get_parent().remove_child(_ghost)
		_ghost.queue_free()
	_ghost = null


func _cancel_tray_drag() -> void:
	_tray_drag_color = ""
	_tray_dragging = false
	_free_ghost()


func _place_postit_at_mouse(color_key: String) -> bool:
	var item: ShelfItem = _get_current_item()
	if item == null:
		show_feedback("Nenhuma página aberta para receber o post-it.", true)
		return false
	var host: Control = _get_active_postit_host()
	if host == null or _postit_layer == null:
		show_feedback("A página atual não tem área visível para post-its.", true)
		return false

	var clip_host: Control = _image_scroll if host == _texture_rect else host
	var content_rect: Rect2 = _get_content_rect()
	var point: Vector2 = _postit_layer.get_local_mouse_position()
	if (
		not clip_host.get_global_rect().has_point(get_global_mouse_position())
		or not PostitCanvasMath.is_point_over_content(point, content_rect)
	):
		show_feedback("Solte o post-it sobre a página.", true)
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
	if index < 0 or index >= _page_postits.size():
		return
	_select_postit(_page_postits[index].id)


func _on_card_swatch_input(event: InputEvent, color_key: String) -> void:
	if event is InputEventMouseButton:
		var button_event: InputEventMouseButton = event as InputEventMouseButton
		if button_event.button_index == MOUSE_BUTTON_LEFT and button_event.pressed:
			_card_color = color_key
			_style_card_swatches()


func _on_card_save_pressed() -> void:
	if _selected_postit_id.is_empty():
		show_feedback("Selecione um post-it para salvar.", true)
		return
	postit_edit_requested.emit(
		_selected_postit_id,
		_note_input.text,
		_parse_tags_input(_tags_input.text),
		_card_color
	)


func _on_card_delete_pressed() -> void:
	if _selected_postit_id.is_empty():
		show_feedback("Selecione um post-it para arrancar.", true)
		return
	postit_delete_requested.emit(_selected_postit_id)


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.015, 0.02, 0.032, 0.88)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	# Painel fixado por âncoras proporcionais (~92% x ~86%), sem depender do tamanho mínimo
	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "ReaderMainPanel"
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.075, 0.085, 0.115, 0.98)
	panel_style.border_color = Color(0.28, 0.30, 0.36, 1.0)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14
	main_panel.add_theme_stylebox_override("panel", panel_style)
	add_child(main_panel)
	main_panel.anchor_left = 0.04
	main_panel.anchor_top = 0.05
	main_panel.anchor_right = 0.96
	main_panel.anchor_bottom = 0.91
	main_panel.offset_left = 0.0
	main_panel.offset_top = 0.0
	main_panel.offset_right = 0.0
	main_panel.offset_bottom = 0.0
	main_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	main_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	main_panel.clip_contents = true

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	main_panel.add_child(root_vbox)

	# Barra superior
	var top_bar: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(top_bar)

	_header_title_label = Label.new()
	_header_title_label.text = "Leitor 2D"
	_header_title_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_header_title_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_header_title_label.add_theme_font_size_override("font_size", 18)
	top_bar.add_child(_header_title_label)

	_close_button = Button.new()
	_close_button.text = "Fechar (Esc)"
	_close_button.pressed.connect(close_reader)
	top_bar.add_child(_close_button)

	# Corpo em 3 colunas
	var columns: HBoxContainer = HBoxContainer.new()
	columns.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	columns.size_flags_vertical = Control.SIZE_EXPAND_FILL
	columns.add_theme_constant_override("separation", 14)
	root_vbox.add_child(columns)

	# Coluna 1 (Esquerda): sumário recolhível (capítulos/subcapítulos/PDFs)
	var left_col: VBoxContainer = VBoxContainer.new()
	_left_col = left_col
	left_col.custom_minimum_size = Vector2(260.0, 0.0)
	left_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left_col.size_flags_stretch_ratio = 1.0
	left_col.add_theme_constant_override("separation", 6)
	columns.add_child(left_col)

	var left_title: Label = Label.new()
	left_title.text = "Sumário"
	left_col.add_child(left_title)

	_chapter_tree = Tree.new()
	_chapter_tree.name = "ChapterTree"
	_chapter_tree.hide_root = true
	_chapter_tree.columns = 1
	_chapter_tree.select_mode = Tree.SELECT_SINGLE
	_chapter_tree.allow_reselect = false
	_chapter_tree.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_chapter_tree.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var tree_style: StyleBoxFlat = StyleBoxFlat.new()
	tree_style.bg_color = Color(0.052, 0.060, 0.082, 1.0)
	tree_style.border_color = Color(0.22, 0.24, 0.30, 1.0)
	tree_style.set_border_width_all(1)
	tree_style.set_corner_radius_all(4)
	tree_style.set_content_margin_all(4)
	_chapter_tree.add_theme_stylebox_override("panel", tree_style)
	_chapter_tree.add_theme_color_override("font_color", Color(0.84, 0.85, 0.88, 1.0))
	_chapter_tree.add_theme_color_override("font_selected_color", Color(1.0, 0.93, 0.78, 1.0))
	_chapter_tree.item_selected.connect(_on_chapter_tree_item_selected)
	left_col.add_child(_chapter_tree)

	# Coluna 2 (Centro): visualizador sob demanda
	var center_col: VBoxContainer = VBoxContainer.new()
	center_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_col.size_flags_stretch_ratio = 1.8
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
	_media_notice_label.add_theme_color_override("font_color", Color(0.88, 0.80, 0.62, 1.0))
	center_col.add_child(_media_notice_label)

	_armed_hint_label = Label.new()
	_armed_hint_label.visible = false
	_armed_hint_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_armed_hint_label.add_theme_font_size_override("font_size", 12)
	_armed_hint_label.add_theme_color_override("font_color", Color(1.0, 0.90, 0.52, 1.0))
	center_col.add_child(_armed_hint_label)

	var stage_panel: PanelContainer = PanelContainer.new()
	stage_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var stage_style: StyleBoxFlat = StyleBoxFlat.new()
	stage_style.bg_color = Color(0.045, 0.052, 0.072, 1.0)
	stage_style.border_color = Color(0.18, 0.20, 0.25, 1.0)
	stage_style.set_border_width_all(1)
	stage_style.set_corner_radius_all(4)
	stage_style.content_margin_left = 10
	stage_style.content_margin_right = 10
	stage_style.content_margin_top = 10
	stage_style.content_margin_bottom = 10
	stage_panel.add_theme_stylebox_override("panel", stage_style)
	center_col.add_child(stage_panel)

	var stage_stack: VBoxContainer = VBoxContainer.new()
	stage_stack.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stage_stack.size_flags_vertical = Control.SIZE_EXPAND_FILL
	stage_panel.add_child(stage_stack)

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

	# Camada dos post-its colados: filha do conteúdo, acompanha zoom e rolagem
	_postit_layer = Control.new()
	_postit_layer.name = "PostitLayer"
	_postit_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_texture_rect.add_child(_postit_layer)
	_postit_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_postit_layer.resized.connect(_layout_postit_notes)

	_text_view = RichTextLabel.new()
	_text_view.visible = false
	_text_view.custom_minimum_size = Vector2(0.0, 260.0)
	_text_view.bbcode_enabled = false
	_text_view.selection_enabled = true
	_text_view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_text_view.gui_input.connect(_on_text_host_gui_input)
	stage_stack.add_child(_text_view)

	_fallback_panel = PanelContainer.new()
	_fallback_panel.visible = true
	_fallback_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fallback_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fallback_style: StyleBoxFlat = StyleBoxFlat.new()
	fallback_style.bg_color = Color(0.10, 0.09, 0.08, 0.92)
	fallback_style.border_color = Color(0.50, 0.36, 0.22, 0.9)
	fallback_style.set_border_width_all(1)
	fallback_style.set_corner_radius_all(4)
	fallback_style.content_margin_left = 12
	fallback_style.content_margin_right = 12
	fallback_style.content_margin_top = 12
	fallback_style.content_margin_bottom = 12
	_fallback_panel.add_theme_stylebox_override("panel", fallback_style)
	stage_stack.add_child(_fallback_panel)

	_fallback_text = RichTextLabel.new()
	_fallback_text.custom_minimum_size = Vector2(0.0, 200.0)
	_fallback_text.bbcode_enabled = false
	_fallback_text.selection_enabled = true
	_fallback_text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_fallback_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_fallback_text.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_fallback_text.gui_input.connect(_on_text_host_gui_input)
	_fallback_panel.add_child(_fallback_text)

	var nav_row: HFlowContainer = HFlowContainer.new()
	nav_row.alignment = FlowContainer.ALIGNMENT_CENTER
	nav_row.add_theme_constant_override("h_separation", 8)
	nav_row.add_theme_constant_override("v_separation", 4)
	center_col.add_child(nav_row)

	_prev_button = Button.new()
	_prev_button.text = "Anterior"
	_prev_button.pressed.connect(_on_prev_pressed)
	nav_row.add_child(_prev_button)

	_pdf_mode_button = Button.new()
	_pdf_mode_button.text = "Ver página (imagem)"
	_pdf_mode_button.visible = false
	_pdf_mode_button.pressed.connect(_on_pdf_mode_toggled)
	nav_row.add_child(_pdf_mode_button)

	_next_button = Button.new()
	_next_button.text = "Próximo"
	_next_button.pressed.connect(_on_next_pressed)
	nav_row.add_child(_next_button)

	_zoom_box = HBoxContainer.new()
	_zoom_box.visible = false
	_zoom_box.add_theme_constant_override("separation", 4)
	nav_row.add_child(_zoom_box)

	var zoom_out_button: Button = Button.new()
	zoom_out_button.text = "-"
	zoom_out_button.pressed.connect(_zoom_by.bind(1.0 / ZOOM_STEP))
	_zoom_box.add_child(zoom_out_button)

	_zoom_label = Label.new()
	_zoom_label.text = "100%"
	_zoom_label.custom_minimum_size = Vector2(48.0, 0.0)
	_zoom_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_zoom_box.add_child(_zoom_label)

	var zoom_in_button: Button = Button.new()
	zoom_in_button.text = "+"
	zoom_in_button.pressed.connect(_zoom_by.bind(ZOOM_STEP))
	_zoom_box.add_child(zoom_in_button)

	var fit_width_button: Button = Button.new()
	fit_width_button.text = "Largura"
	fit_width_button.pressed.connect(_set_fit_mode.bind(FIT_WIDTH))
	_zoom_box.add_child(fit_width_button)

	var fit_page_button: Button = Button.new()
	fit_page_button.text = "Página"
	fit_page_button.pressed.connect(_set_fit_mode.bind(FIT_PAGE))
	_zoom_box.add_child(fit_page_button)

	_focus_button = Button.new()
	_focus_button.text = "Foco"
	_focus_button.pressed.connect(func() -> void: _set_focus_mode(not _focus_mode))
	nav_row.add_child(_focus_button)

	_build_postit_column(columns)


func _build_postit_column(columns: HBoxContainer) -> void:
	# Coluna 3 (Direita): bandeja de bloquinhos, cartão compacto e lista da página
	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.name = "PostitColumnScroll"
	right_scroll.custom_minimum_size = Vector2(320.0, 0.0)
	right_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_scroll.size_flags_stretch_ratio = 1.2
	right_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	right_scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_SHOW_ALWAYS
	_right_scroll = right_scroll
	columns.add_child(right_scroll)

	var right_col: VBoxContainer = VBoxContainer.new()
	right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right_col.add_theme_constant_override("separation", 6)
	right_scroll.add_child(right_col)

	var tray_title: Label = Label.new()
	tray_title.text = "Bandeja de post-its"
	right_col.add_child(tray_title)

	var tray_hint: Label = Label.new()
	tray_hint.text = "Arraste para a página ou clique para armar."
	tray_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	tray_hint.add_theme_font_size_override("font_size", 11)
	tray_hint.add_theme_color_override("font_color", Color(0.62, 0.65, 0.72, 1.0))
	right_col.add_child(tray_hint)

	var tray_row: HBoxContainer = HBoxContainer.new()
	tray_row.add_theme_constant_override("separation", 6)
	right_col.add_child(tray_row)
	for color_key: String in PostitQuery.VALID_COLORS:
		var tray_swatch: Panel = _make_swatch(
			color_key,
			TRAY_SWATCH_SIZE,
			"%s — arraste para a página ou clique para armar" % _color_label(color_key)
		)
		tray_swatch.gui_input.connect(_on_tray_swatch_input.bind(color_key))
		tray_row.add_child(tray_swatch)
		_tray_swatches[color_key] = tray_swatch

	_card_panel = PanelContainer.new()
	_card_panel.name = "PostitCard"
	_card_panel.visible = false
	var card_style: StyleBoxFlat = StyleBoxFlat.new()
	card_style.bg_color = Color(0.105, 0.115, 0.150, 1.0)
	card_style.border_color = Color(0.30, 0.33, 0.40, 1.0)
	card_style.set_border_width_all(1)
	card_style.set_corner_radius_all(4)
	card_style.set_content_margin_all(8)
	_card_panel.add_theme_stylebox_override("panel", card_style)
	right_col.add_child(_card_panel)

	var card_col: VBoxContainer = VBoxContainer.new()
	card_col.add_theme_constant_override("separation", 5)
	_card_panel.add_child(card_col)

	var card_title: Label = Label.new()
	card_title.text = "Post-it selecionado"
	card_col.add_child(card_title)

	var card_colors_row: HBoxContainer = HBoxContainer.new()
	card_colors_row.add_theme_constant_override("separation", 6)
	card_col.add_child(card_colors_row)
	for color_key: String in PostitQuery.VALID_COLORS:
		var card_swatch: Panel = _make_swatch(color_key, CARD_SWATCH_SIZE, _color_label(color_key))
		card_swatch.gui_input.connect(_on_card_swatch_input.bind(color_key))
		card_colors_row.add_child(card_swatch)
		_card_swatches[color_key] = card_swatch

	var note_lbl: Label = Label.new()
	note_lbl.text = "Nota"
	card_col.add_child(note_lbl)

	_note_input = TextEdit.new()
	_note_input.custom_minimum_size = Vector2(0.0, 84.0)
	_note_input.placeholder_text = "Escreva a nota do post-it"
	var note_style: StyleBoxFlat = StyleBoxFlat.new()
	note_style.bg_color = Color(0.13, 0.15, 0.20, 1.0)
	note_style.border_color = Color(0.45, 0.50, 0.62, 1.0)
	note_style.set_border_width_all(1)
	note_style.set_corner_radius_all(3)
	note_style.set_content_margin_all(4)
	_note_input.add_theme_stylebox_override("normal", note_style)
	_note_input.add_theme_stylebox_override("read_only", note_style)
	_note_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	card_col.add_child(_note_input)

	var tags_lbl: Label = Label.new()
	tags_lbl.text = "#tags"
	card_col.add_child(tags_lbl)

	_tags_input = LineEdit.new()
	_tags_input.placeholder_text = "#mecha #estudo #neblina"
	card_col.add_child(_tags_input)

	var card_actions: HBoxContainer = HBoxContainer.new()
	card_actions.add_theme_constant_override("separation", 6)
	card_col.add_child(card_actions)

	var save_button: Button = Button.new()
	save_button.text = "Salvar"
	save_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	save_button.pressed.connect(_on_card_save_pressed)
	card_actions.add_child(save_button)

	var tear_button: Button = Button.new()
	tear_button.text = "Arrancar"
	tear_button.pressed.connect(_on_card_delete_pressed)
	card_actions.add_child(tear_button)

	var list_title: Label = Label.new()
	list_title.text = "Post-its desta página"
	right_col.add_child(list_title)

	_postit_list = ItemList.new()
	_postit_list.custom_minimum_size = Vector2(0.0, 96.0)
	_postit_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_postit_list.item_selected.connect(_on_postit_list_selected)
	right_col.add_child(_postit_list)

	_postit_empty_label = Label.new()
	_postit_empty_label.text = "Nenhum post-it nesta página."
	_postit_empty_label.add_theme_font_size_override("font_size", 11)
	_postit_empty_label.add_theme_color_override("font_color", Color(0.62, 0.65, 0.72, 1.0))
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


func _on_pdf_mode_toggled() -> void:
	var item: ShelfItem = _get_current_item()
	if item == null or not _is_pdf_page_item(item):
		return
	if _current_pdf_showing_image:
		_render_item_media(item, false, false)
	else:
		_render_item_media(item, true, true)
