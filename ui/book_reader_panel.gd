class_name BookReaderPanel
extends Control

signal closed()
signal save_anchor_requested(
	anchor_id: String,
	source_id: String,
	locator: String,
	title: String,
	date_text: String,
	note: String,
	raw_tags: Array,
	meta: Dictionary
)
signal delete_anchor_requested(anchor_id: String)

var _media_loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
var _projection: ShelfProjection = null
var _snapshot: CatalogSnapshot = null
var _current_item_index: int = -1
var _matching_anchors: Array[AnchorRecord] = []
var _editing_anchor_id: String = ""
var _current_texture: ImageTexture = null
var _current_pdf_showing_image: bool = false

const ZOOM_MIN: float = 0.25
const ZOOM_MAX: float = 3.0
const ZOOM_STEP: float = 1.25
const FIT_PAGE: int = 0
const FIT_WIDTH: int = 1
const FIT_MANUAL: int = 2

var _fit_mode: int = FIT_PAGE
var _zoom: float = 1.0
var _focus_mode: bool = false
var _panning: bool = false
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
var _texture_rect: TextureRect = null
var _text_view: RichTextLabel = null
var _fallback_panel: PanelContainer = null
var _fallback_text: RichTextLabel = null
var _prev_button: Button = null
var _pdf_mode_button: Button = null
var _next_button: Button = null

var _anchor_list: ItemList = null
var _title_input: LineEdit = null
var _date_input: LineEdit = null
var _tags_input: LineEdit = null
var _note_input: TextEdit = null
var _new_anchor_button: Button = null
var _save_anchor_button: Button = null
var _delete_anchor_button: Button = null
var _feedback_label: Label = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func open_projection(
	projection: ShelfProjection,
	snapshot: CatalogSnapshot,
	initial_index: int = 0
) -> void:
	_projection = projection
	_snapshot = snapshot
	_current_item_index = -1
	_editing_anchor_id = ""
	_current_pdf_showing_image = false
	visible = true
	_refresh_projection_view(initial_index, "")
	show_feedback("", false)


func refresh_after_mutation(
	projection: ShelfProjection,
	snapshot: CatalogSnapshot,
	preferred_anchor_id: String = "",
	feedback_text: String = "",
	is_error: bool = false
) -> void:
	_projection = projection
	_snapshot = snapshot
	var target_index: int = maxi(_current_item_index, 0)
	if _projection != null and not preferred_anchor_id.is_empty():
		for idx: int in range(_projection.items.size()):
			var item: ShelfItem = _projection.items[idx]
			if item != null and item.anchor != null and item.anchor.id == preferred_anchor_id:
				target_index = idx
				break
	_refresh_projection_view(target_index, preferred_anchor_id)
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
	_clear_loaded_texture()
	_media_loader.clear_cache()
	_clear_chapter_tree()
	_projection = null
	_matching_anchors.clear()
	_current_item_index = -1
	_editing_anchor_id = ""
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


func _refresh_projection_view(requested_index: int, preferred_anchor_id: String) -> void:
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
	_select_item(clamped_index, preferred_anchor_id)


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
	_matching_anchors.clear()
	_editing_anchor_id = ""
	_current_pdf_showing_image = false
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
	_anchor_list.clear()
	_clear_anchor_form()
	_set_anchor_controls_enabled(false)


func _select_item(index: int, preferred_anchor_id: String = "") -> void:
	if _projection == null or index < 0 or index >= _projection.items.size():
		_show_empty_shelf_state()
		return

	_current_item_index = index
	_sync_tree_selection(index)

	var item: ShelfItem = _projection.items[index]
	var source_title: String = item.source.title if item.source != null else item.source_id
	_viewer_header_label.text = "%s — %s (%s)" % [item.display_title, source_title, item.locator]

	_prev_button.disabled = index <= 0
	_next_button.disabled = index >= _projection.items.size() - 1

	_populate_anchors_for_item(item, preferred_anchor_id)
	_render_item_media(item, false, true)
	_media_loader.preload_neighbors(_projection.items, index)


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
			_image_scroll.accept_event()
	elif event is InputEventMouseMotion and _panning:
		var motion: InputEventMouseMotion = event as InputEventMouseMotion
		_image_scroll.scroll_horizontal -= int(motion.relative.x)
		_image_scroll.scroll_vertical -= int(motion.relative.y)
		_image_scroll.accept_event()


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

	var active_anchor: AnchorRecord = _get_selected_anchor_or_item_anchor(item)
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


func _get_selected_anchor_or_item_anchor(item: ShelfItem) -> AnchorRecord:
	for anchor: AnchorRecord in _matching_anchors:
		if anchor != null and anchor.id == _editing_anchor_id:
			return anchor
	if item != null:
		return item.anchor
	return null


func _populate_anchors_for_item(item: ShelfItem, preferred_anchor_id: String) -> void:
	_matching_anchors.clear()
	_anchor_list.clear()
	_set_anchor_controls_enabled(true)

	if _snapshot != null:
		for anchor: AnchorRecord in _snapshot.anchors:
			if anchor == null:
				continue
			if anchor.source_id == item.source_id and anchor.locator == item.locator:
				_matching_anchors.append(anchor)

	if _matching_anchors.is_empty():
		_editing_anchor_id = ""
		_clear_anchor_form()
		_delete_anchor_button.disabled = true
		return

	var selected_idx: int = 0
	for idx: int in range(_matching_anchors.size()):
		var anchor: AnchorRecord = _matching_anchors[idx]
		var tag_preview: String = _format_tags_csv(anchor.tags)
		var row_label: String = anchor.title
		if not tag_preview.is_empty():
			row_label += " [%s]" % tag_preview
		_anchor_list.add_item(row_label)

		if not preferred_anchor_id.is_empty() and anchor.id == preferred_anchor_id:
			selected_idx = idx
		elif preferred_anchor_id.is_empty() and item.anchor != null and anchor.id == item.anchor.id:
			selected_idx = idx

	_anchor_list.select(selected_idx)
	_load_anchor_into_form(_matching_anchors[selected_idx])


func _load_anchor_into_form(anchor: AnchorRecord) -> void:
	if anchor == null:
		_editing_anchor_id = ""
		_clear_anchor_form()
		_delete_anchor_button.disabled = true
		return

	_editing_anchor_id = anchor.id
	_title_input.text = anchor.title
	_date_input.text = anchor.date
	_tags_input.text = _format_tags_csv(anchor.tags)
	_note_input.text = anchor.note
	_delete_anchor_button.disabled = false


func _clear_anchor_form() -> void:
	_title_input.text = ""
	_date_input.text = ""
	_tags_input.text = ""
	_note_input.text = ""


func _set_anchor_controls_enabled(enabled: bool) -> void:
	_title_input.editable = enabled
	_date_input.editable = enabled
	_tags_input.editable = enabled
	_note_input.editable = enabled
	_new_anchor_button.disabled = not enabled
	_save_anchor_button.disabled = not enabled
	_delete_anchor_button.disabled = (not enabled) or _editing_anchor_id.is_empty()


func _format_tags_csv(tags: Array[String]) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for tag: String in tags:
		parts.append(tag)
	return ", ".join(parts)


func _parse_tags_csv(raw_text: String) -> Array:
	var parsed: Array = []
	for token: String in raw_text.split(","):
		var clean: String = token.strip_edges()
		if not clean.is_empty():
			parsed.append(clean)
	return parsed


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

	_text_view = RichTextLabel.new()
	_text_view.visible = false
	_text_view.custom_minimum_size = Vector2(0.0, 260.0)
	_text_view.bbcode_enabled = false
	_text_view.selection_enabled = true
	_text_view.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_text_view.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_text_view.size_flags_vertical = Control.SIZE_EXPAND_FILL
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

	# Coluna 3 (Direita): Post-its (anchors) dentro de ScrollContainer leve
	var right_scroll: ScrollContainer = ScrollContainer.new()
	right_scroll.name = "AnchorFormScroll"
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
	right_col.add_theme_constant_override("separation", 3)
	right_scroll.add_child(right_col)

	var right_title: Label = Label.new()
	right_title.text = "Post-its (Anchors)"
	right_col.add_child(right_title)

	_anchor_list = ItemList.new()
	_anchor_list.custom_minimum_size = Vector2(0.0, 72.0)
	_anchor_list.item_selected.connect(_on_anchor_list_selected)
	right_col.add_child(_anchor_list)

	var title_lbl: Label = Label.new()
	title_lbl.text = "Título"
	right_col.add_child(title_lbl)

	_title_input = LineEdit.new()
	_title_input.placeholder_text = "Título do post-it"
	right_col.add_child(_title_input)

	var date_lbl: Label = Label.new()
	date_lbl.text = "Data"
	right_col.add_child(date_lbl)

	_date_input = LineEdit.new()
	_date_input.placeholder_text = "AAAA-MM-DD (opcional)"
	right_col.add_child(_date_input)

	var tags_lbl: Label = Label.new()
	tags_lbl.text = "Tags (separadas por vírgula)"
	right_col.add_child(tags_lbl)

	_tags_input = LineEdit.new()
	_tags_input.placeholder_text = "mecha, estudo, neblina"
	right_col.add_child(_tags_input)

	var note_lbl: Label = Label.new()
	note_lbl.text = "Nota"
	right_col.add_child(note_lbl)

	_note_input = TextEdit.new()
	_note_input.custom_minimum_size = Vector2(0.0, 84.0)
	var note_style: StyleBoxFlat = StyleBoxFlat.new()
	note_style.bg_color = Color(0.13, 0.15, 0.20, 1.0)
	note_style.border_color = Color(0.45, 0.50, 0.62, 1.0)
	note_style.set_border_width_all(1)
	note_style.set_corner_radius_all(3)
	note_style.set_content_margin_all(4)
	_note_input.add_theme_stylebox_override("normal", note_style)
	_note_input.add_theme_stylebox_override("read_only", note_style)
	_note_input.wrap_mode = TextEdit.LINE_WRAPPING_BOUNDARY
	right_col.add_child(_note_input)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.add_theme_constant_override("separation", 6)
	right_col.add_child(action_row)

	_new_anchor_button = Button.new()
	_new_anchor_button.text = "Novo post-it"
	_new_anchor_button.pressed.connect(_on_new_anchor_pressed)
	action_row.add_child(_new_anchor_button)

	_save_anchor_button = Button.new()
	_save_anchor_button.text = "Salvar post-it"
	_save_anchor_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_save_anchor_button.pressed.connect(_on_save_anchor_pressed)
	action_row.add_child(_save_anchor_button)

	_delete_anchor_button = Button.new()
	_delete_anchor_button.text = "Excluir post-it"
	_delete_anchor_button.pressed.connect(_on_delete_anchor_pressed)
	right_col.add_child(_delete_anchor_button)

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
		_select_item(item_index, "")


func _on_prev_pressed() -> void:
	if _current_item_index > 0:
		_select_item(_current_item_index - 1, "")


func _on_next_pressed() -> void:
	if _projection != null and _current_item_index < _projection.items.size() - 1:
		_select_item(_current_item_index + 1, "")


func _on_pdf_mode_toggled() -> void:
	if _projection == null or _current_item_index < 0 or _current_item_index >= _projection.items.size():
		return
	var item: ShelfItem = _projection.items[_current_item_index]
	if not _is_pdf_page_item(item):
		return
	if _current_pdf_showing_image:
		_render_item_media(item, false, false)
	else:
		_render_item_media(item, true, true)


func _on_anchor_list_selected(index: int) -> void:
	if index < 0 or index >= _matching_anchors.size():
		return
	_load_anchor_into_form(_matching_anchors[index])
	if _projection != null and _current_item_index >= 0 and _current_item_index < _projection.items.size():
		if _fallback_panel.visible:
			_render_item_media(_projection.items[_current_item_index], false, false)


func _on_new_anchor_pressed() -> void:
	_anchor_list.deselect_all()
	_editing_anchor_id = ""
	_clear_anchor_form()
	_delete_anchor_button.disabled = true
	if _projection != null and _current_item_index >= 0 and _current_item_index < _projection.items.size():
		var item: ShelfItem = _projection.items[_current_item_index]
		show_feedback("Novo post-it para %s" % item.locator, false)


func _on_save_anchor_pressed() -> void:
	if _projection == null or _current_item_index < 0 or _current_item_index >= _projection.items.size():
		show_feedback("Nenhum item selecionado.", true)
		return

	var item: ShelfItem = _projection.items[_current_item_index]
	var raw_tags: Array = _parse_tags_csv(_tags_input.text)
	save_anchor_requested.emit(
		_editing_anchor_id,
		item.source_id,
		item.locator,
		_title_input.text,
		_date_input.text,
		_note_input.text,
		raw_tags,
		{}
	)


func _on_delete_anchor_pressed() -> void:
	if _editing_anchor_id.is_empty():
		show_feedback("Selecione um post-it existente para excluir.", true)
		return
	delete_anchor_requested.emit(_editing_anchor_id)