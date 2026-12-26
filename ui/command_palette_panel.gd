class_name CommandPalettePanel
extends Control

signal closed()
signal result_selected(result: Dictionary)
signal action_selected(action_id: String)

const MAX_SEARCH_RESULTS: int = 30
const MAX_DISPLAY_TAGS: int = 4

const QUICK_ACTIONS: Array[Dictionary] = [
	{
		"action_id": "raise_all",
		"command": "/erguer",
		"title": "Erguer todas as estantes",
		"description": "Exibe todas as fontes no vazio",
	},
	{
		"action_id": "collapse_all",
		"command": "/recolher",
		"title": "Recolher estantes",
		"description": "Limpa as estantes ao redor da mesa",
	},
	{
		"action_id": "return_to_desk",
		"command": "/mesa",
		"title": "Voltar à mesa (R)",
		"description": "Centraliza o leitor diante da mesa",
	},
	{
		"action_id": "open_import",
		"command": "/importar",
		"title": "Importar arquivos ou pastas",
		"description": "Abre o importador assíncrono",
	},
	{
		"action_id": "open_manager",
		"command": "/acervo",
		"title": "Gerenciar acervo (M)",
		"description": "Renomear, recolorir, sincronizar ou remover",
	},
	{
		"action_id": "open_settings",
		"command": "/config",
		"title": "Configurações",
		"description": "Humor, eventos, tema, áudio, FOV e escala 3D",
	},
	{
		"action_id": "open_help",
		"command": "/ajuda",
		"title": "Ajuda e atalhos (F1)",
		"description": "Resumo de controles 3D, mesa e Leitor 2D",
	},
]

const KIND_LABELS: Dictionary = {
	"source": "FONTE",
	"page": "PÁGINA",
	"postit": "POST-IT",
	"fulltext": "TEXTO",
}

var _snapshot: CatalogSnapshot = null
var _reading_state: ReadingStateStore = null
var _anchor_tags_by_id: Dictionary = {}
var _source_tags_by_id: Dictionary = {}
var _query_text: String = ""
var _syncing_input: bool = false
var _entries: Array[Dictionary] = []
var _last_search_results: Array[Dictionary] = []
var _selected_index: int = -1

var _search_input: LineEdit = null
var _result_list: ItemList = null
var _empty_label: Label = null
var _hint_label: Label = null
var _close_button: Button = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func _unhandled_key_input(event: InputEvent) -> void:
	if not visible or not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return

	if _handle_navigation_key(key_event.keycode):
		var vp: Viewport = get_viewport()
		if vp != null:
			vp.set_input_as_handled()


func open_palette(snapshot: CatalogSnapshot, reading_state: ReadingStateStore = null) -> void:
	_snapshot = snapshot
	_reading_state = reading_state
	_rebuild_tag_indices()
	visible = true
	_query_text = ""
	_syncing_input = true
	if _search_input != null:
		_search_input.text = ""
	_syncing_input = false
	_refresh_entries()
	if _search_input != null and _search_input.is_inside_tree():
		_search_input.grab_focus()


func close_palette() -> void:
	if not visible:
		return
	visible = false
	closed.emit()


func set_query_text(text: String) -> void:
	_query_text = text
	if _search_input != null and _search_input.text != text:
		_syncing_input = true
		_search_input.text = text
		_search_input.caret_column = text.length()
		_syncing_input = false
	_refresh_entries()


func get_result_count() -> int:
	return _entries.size()


func get_selected_index() -> int:
	return _selected_index


func select_index(index: int) -> void:
	if _entries.is_empty():
		_selected_index = -1
		if _result_list != null:
			_result_list.deselect_all()
		return
	_selected_index = clampi(index, 0, _entries.size() - 1)
	if _result_list != null and _selected_index < _result_list.item_count:
		_result_list.select(_selected_index)
		_result_list.ensure_current_is_visible()


func activate_selected() -> bool:
	if _entries.is_empty() or _selected_index < 0 or _selected_index >= _entries.size():
		return false
	var entry: Dictionary = _entries[_selected_index]
	var kind: String = str(entry.get("entry_kind", ""))
	if kind == "action":
		var action_id: String = str(entry.get("action_id", ""))
		if action_id.is_empty():
			return false
		close_palette()
		action_selected.emit(action_id)
		return true
	if kind == "result":
		var result_var: Variant = entry.get("result", null)
		if result_var is Dictionary:
			var result_copy: Dictionary = (result_var as Dictionary).duplicate(true)
			close_palette()
			result_selected.emit(result_copy)
			return true
	return false


func get_matching_source_ids() -> Dictionary:
	return CatalogSearch.collect_matching_source_ids(_last_search_results)


func _handle_navigation_key(keycode: Key) -> bool:
	if keycode == KEY_ESCAPE:
		close_palette()
		return true
	if keycode == KEY_DOWN:
		if not _entries.is_empty():
			select_index((_selected_index + 1) % _entries.size())
		return true
	if keycode == KEY_UP:
		if not _entries.is_empty():
			var prev_idx: int = _selected_index - 1 if _selected_index > 0 else _entries.size() - 1
			select_index(prev_idx)
		return true
	if keycode == KEY_ENTER or keycode == KEY_KP_ENTER:
		activate_selected()
		return true
	return false


func _rebuild_tag_indices() -> void:
	_anchor_tags_by_id.clear()
	_source_tags_by_id.clear()
	if _snapshot == null:
		return

	var seen_by_source: Dictionary = {}
	for anchor: AnchorRecord in _snapshot.anchors:
		if anchor == null:
			continue
		var anc_tags: Array[String] = []
		if not anchor.tags.is_empty():
			for raw_tag: String in anchor.tags:
				var norm: String = CatalogRepository.normalize_tag(raw_tag)
				if not norm.is_empty() and not anc_tags.has(norm):
					anc_tags.append(norm)
		if not anchor.id.is_empty() and not anc_tags.is_empty():
			_anchor_tags_by_id[anchor.id] = anc_tags

		var sid: String = anchor.source_id
		if sid.is_empty() or anc_tags.is_empty():
			continue
		if not _source_tags_by_id.has(sid):
			var empty_tags: Array[String] = []
			_source_tags_by_id[sid] = empty_tags
			seen_by_source[sid] = {}
		var src_tags: Array[String] = _source_tags_by_id[sid] as Array[String]
		var src_seen: Dictionary = seen_by_source[sid] as Dictionary
		for t: String in anc_tags:
			if not src_seen.has(t):
				src_seen[t] = true
				src_tags.append(t)


func _refresh_entries() -> void:
	_entries.clear()
	_last_search_results.clear()
	if _result_list != null:
		_result_list.clear()

	var clean_query: String = _query_text.strip_edges()
	var action_mode: bool = clean_query.is_empty() or clean_query.begins_with("/")

	if action_mode:
		var needle: String = ""
		if clean_query.begins_with("/"):
			needle = CatalogSearch.normalize_text(clean_query.substr(1))
		for action_def: Dictionary in QUICK_ACTIONS:
			var cmd: String = str(action_def.get("command", ""))
			var title: String = str(action_def.get("title", ""))
			var desc: String = str(action_def.get("description", ""))
			var action_id: String = str(action_def.get("action_id", ""))
			if not needle.is_empty():
				var hay: String = CatalogSearch.normalize_text("%s %s %s %s" % [cmd, title, desc, action_id])
				if not hay.contains(needle):
					continue
			_entries.append({
				"entry_kind": "action",
				"action_id": action_id,
			})
			if _result_list != null:
				var row_text: String = "%s  ·  %s  —  %s" % [cmd, title, desc]
				var row_idx: int = _result_list.add_item(row_text)
				_result_list.set_item_tooltip(row_idx, desc)
		if _hint_label != null:
			_hint_label.text = "%d ação(ões) rápida(s) · digite texto ou #tag para buscar no acervo" % _entries.size()
		if _empty_label != null:
			_empty_label.visible = _entries.is_empty()
			_empty_label.text = "Nenhuma ação correspondente para '%s'." % clean_query
	else:
		_last_search_results = CatalogSearch.search(_snapshot, clean_query, MAX_SEARCH_RESULTS)
		for res: Dictionary in _last_search_results:
			_entries.append({
				"entry_kind": "result",
				"result": res,
			})
			if _result_list != null:
				var display_text: String = _format_search_result(res)
				var row_idx: int = _result_list.add_item(display_text)
				var tip: String = str(res.get("snippet", "")).strip_edges()
				if not tip.is_empty():
					_result_list.set_item_tooltip(row_idx, tip)
		if _hint_label != null:
			_hint_label.text = "%d resultado(s) · ↑/↓ navegar · Enter abrir · Esc fechar" % _entries.size()
		if _empty_label != null:
			_empty_label.visible = _entries.is_empty()
			_empty_label.text = "Nenhum resultado para '%s'." % clean_query

	if _entries.is_empty():
		_selected_index = -1
	else:
		select_index(0)


func _format_search_result(res: Dictionary) -> String:
	var source_id: String = str(res.get("source_id", ""))
	var anchor_id: String = str(res.get("anchor_id", ""))
	var match_kind: String = str(res.get("match_kind", "source"))
	var kind_label: String = str(KIND_LABELS.get(match_kind, match_kind.to_upper()))
	var title: String = str(res.get("title", source_id)).strip_edges()
	var subtitle: String = str(res.get("subtitle", "")).strip_edges()
	var snippet: String = str(res.get("snippet", "")).strip_edges()

	var fav_prefix: String = ""
	var progress_suffix: String = ""
	if _reading_state != null and not source_id.is_empty():
		if _reading_state.is_favorite(source_id):
			fav_prefix = "★ "
		var r_state: Dictionary = _reading_state.get_state(source_id)
		var progress_val: float = float(r_state.get("progress", 0.0))
		if progress_val > 0.0:
			progress_suffix = " · %d%%" % clampi(int(round(progress_val * 100.0)), 1, 100)

	var line1: String = "%s[%s] %s%s" % [fav_prefix, kind_label, title, progress_suffix]
	var tags_text: String = _collect_tags_preview(source_id, anchor_id)

	var detail_parts: PackedStringArray = PackedStringArray()
	if not subtitle.is_empty():
		detail_parts.append(subtitle)
	if not tags_text.is_empty():
		detail_parts.append(tags_text)
	if not snippet.is_empty():
		var short_snippet: String = snippet
		if short_snippet.length() > 86:
			short_snippet = short_snippet.substr(0, 83).strip_edges() + "..."
		detail_parts.append(short_snippet)

	if detail_parts.is_empty():
		return line1
	return "%s  —  %s" % [line1, " · ".join(detail_parts)]


func _collect_tags_preview(source_id: String, anchor_id: String) -> String:
	var tags_var: Variant = null
	if not anchor_id.is_empty() and _anchor_tags_by_id.has(anchor_id):
		tags_var = _anchor_tags_by_id[anchor_id]
	elif not source_id.is_empty() and _source_tags_by_id.has(source_id):
		tags_var = _source_tags_by_id[source_id]
	if not (tags_var is Array):
		return ""
	var tags: Array = tags_var as Array
	if tags.is_empty():
		return ""
	var shown: PackedStringArray = PackedStringArray()
	var count: int = mini(tags.size(), MAX_DISPLAY_TAGS)
	for idx: int in range(count):
		shown.append("#" + str(tags[idx]))
	return " ".join(shown)


func _on_search_input_changed(new_text: String) -> void:
	if _syncing_input:
		return
	_query_text = new_text
	_refresh_entries()


func _on_search_input_gui_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key_event: InputEventKey = event as InputEventKey
	if not key_event.pressed or key_event.echo:
		return
	if _handle_navigation_key(key_event.keycode):
		if _search_input != null:
			_search_input.accept_event()


func _on_result_selected(index: int) -> void:
	_selected_index = index


func _on_result_activated(index: int) -> void:
	select_index(index)
	activate_selected()


func _on_result_clicked(index: int, _at_position: Vector2, mouse_button_index: int) -> void:
	if mouse_button_index != MOUSE_BUTTON_LEFT:
		return
	select_index(index)
	activate_selected()


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.028, 0.022, 0.018, 0.80)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var main_panel: PanelContainer = PanelContainer.new()
	main_panel.name = "CommandPaletteMainPanel"
	main_panel.custom_minimum_size = Vector2(740.0, 460.0)
	var panel_style: StyleBoxFlat = StyleBoxFlat.new()
	panel_style.bg_color = Color(0.120, 0.100, 0.084, 0.98)
	panel_style.border_color = Color(0.46, 0.37, 0.27, 1.0)
	panel_style.set_border_width_all(1)
	panel_style.set_corner_radius_all(8)
	panel_style.content_margin_left = 16
	panel_style.content_margin_right = 16
	panel_style.content_margin_top = 14
	panel_style.content_margin_bottom = 14
	main_panel.add_theme_stylebox_override("panel", panel_style)
	center.add_child(main_panel)

	var root_vbox: VBoxContainer = VBoxContainer.new()
	root_vbox.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_vbox.size_flags_vertical = Control.SIZE_EXPAND_FILL
	root_vbox.add_theme_constant_override("separation", 10)
	main_panel.add_child(root_vbox)

	var top_bar: HBoxContainer = HBoxContainer.new()
	root_vbox.add_child(top_bar)

	var title_lbl: Label = Label.new()
	title_lbl.text = "Busca Global e Ações (Ctrl+K)"
	title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_lbl.add_theme_font_size_override("font_size", 17)
	title_lbl.add_theme_color_override("font_color", Color(0.95, 0.89, 0.80, 1.0))
	top_bar.add_child(title_lbl)

	_close_button = Button.new()
	_close_button.text = "Fechar (Esc)"
	_close_button.focus_mode = Control.FOCUS_NONE
	_close_button.pressed.connect(close_palette)
	top_bar.add_child(_close_button)

	_search_input = LineEdit.new()
	_search_input.name = "PaletteSearchInput"
	_search_input.placeholder_text = "Buscar título, #tag, cor:amarelo, tipo:pdf ou /ação..."
	_search_input.clear_button_enabled = true
	var input_style: StyleBoxFlat = StyleBoxFlat.new()
	input_style.bg_color = Color(0.175, 0.148, 0.122, 1.0)
	input_style.border_color = Color(0.55, 0.44, 0.32, 1.0)
	input_style.set_border_width_all(1)
	input_style.set_corner_radius_all(4)
	input_style.content_margin_left = 10
	input_style.content_margin_right = 10
	input_style.content_margin_top = 8
	input_style.content_margin_bottom = 8
	_search_input.add_theme_stylebox_override("normal", input_style)
	_search_input.add_theme_color_override("font_color", Color(0.96, 0.91, 0.83, 1.0))
	_search_input.text_changed.connect(_on_search_input_changed)
	_search_input.gui_input.connect(_on_search_input_gui_input)
	root_vbox.add_child(_search_input)

	_result_list = ItemList.new()
	_result_list.name = "PaletteResultList"
	_result_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_result_list.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_result_list.allow_reselect = true
	_result_list.focus_mode = Control.FOCUS_NONE
	var list_style: StyleBoxFlat = StyleBoxFlat.new()
	list_style.bg_color = Color(0.082, 0.068, 0.056, 1.0)
	list_style.border_color = Color(0.32, 0.26, 0.20, 1.0)
	list_style.set_border_width_all(1)
	list_style.set_corner_radius_all(4)
	list_style.set_content_margin_all(4)
	_result_list.add_theme_stylebox_override("panel", list_style)
	var selected_style: StyleBoxFlat = StyleBoxFlat.new()
	selected_style.bg_color = Color(0.24, 0.18, 0.11, 0.96)
	selected_style.border_color = Color(0.90, 0.72, 0.40, 0.85)
	selected_style.border_width_left = 3
	selected_style.border_width_top = 1
	selected_style.border_width_right = 1
	selected_style.border_width_bottom = 1
	selected_style.set_corner_radius_all(4)
	selected_style.content_margin_left = 8
	selected_style.content_margin_right = 8
	selected_style.content_margin_top = 4
	selected_style.content_margin_bottom = 4
	_result_list.add_theme_stylebox_override("selected", selected_style)
	_result_list.add_theme_stylebox_override("selected_focus", selected_style)
	_result_list.add_theme_constant_override("v_separation", 6)
	_result_list.add_theme_color_override("font_color", Color(0.92, 0.87, 0.78, 1.0))
	_result_list.add_theme_color_override("font_selected_color", Color(1.0, 0.92, 0.72, 1.0))
	_result_list.item_selected.connect(_on_result_selected)
	_result_list.item_activated.connect(_on_result_activated)
	_result_list.item_clicked.connect(_on_result_clicked)
	root_vbox.add_child(_result_list)

	_empty_label = Label.new()
	_empty_label.visible = false
	_empty_label.add_theme_font_size_override("font_size", 12)
	_empty_label.add_theme_color_override("font_color", Color(0.76, 0.66, 0.54, 1.0))
	root_vbox.add_child(_empty_label)

	_hint_label = Label.new()
	_hint_label.text = "↑/↓ navegar · Enter executar · Esc fechar"
	_hint_label.add_theme_font_size_override("font_size", 12)
	_hint_label.add_theme_color_override("font_color", Color(0.72, 0.65, 0.55, 1.0))
	root_vbox.add_child(_hint_label)
