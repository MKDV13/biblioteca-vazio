class_name ImportDialogPanel
extends Control

signal closed()
signal import_requested(raw_path: String, custom_title: String, dominant_color: String)

var _path_input: LineEdit = null
var _pick_folder_button: Button = null
var _pick_file_button: Button = null
var _title_input: LineEdit = null
var _color_input: LineEdit = null
var _import_button: Button = null
var _close_button: Button = null
var _feedback_box: RichTextLabel = null
var _file_dialog: FileDialog = null


func _ready() -> void:
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func open_dialog() -> void:
	visible = true
	if _feedback_box != null:
		_feedback_box.text = "Selecione uma pasta ou arquivo (Fase 1: .zip, .csv, .json, .txt, .md, imagens | Fase 2: .pdf, .docx, .xlsx, .xlsm, .pptx)."
	if _path_input != null:
		_path_input.grab_focus()


func close_dialog() -> void:
	if _file_dialog != null and _file_dialog.visible:
		_file_dialog.hide()
	if not visible:
		return
	visible = false
	closed.emit()


func show_import_result(result: ImportResult, saved_to_disk: bool = true) -> void:
	if _feedback_box == null:
		return
	if result == null:
		_feedback_box.text = "ERRO: resultado de importação nulo."
		return

	if not result.ok:
		var err_lines: PackedStringArray = PackedStringArray([
			"FALHA NA IMPORTAÇÃO [%s]" % result.error_code,
			result.error_message,
		])
		if not result.warnings.is_empty():
			err_lines.append("")
			err_lines.append("Avisos:")
			for warning: String in result.warnings:
				err_lines.append("• %s" % warning)
		_feedback_box.text = "\n".join(err_lines)
		return

	var status_line: String = "Salvo em %s." % CatalogRepository.USER_CATALOG_PATH if saved_to_disk else "Nenhuma alteração nova para gravar."
	var lines: PackedStringArray = PackedStringArray([
		"IMPORTAÇÃO CONCLUÍDA — %s" % status_line,
		"• Fontes adicionadas: %d" % result.added_sources,
		"• Fontes atualizadas: %d" % result.updated_sources,
		"• Âncoras adicionadas: %d" % result.added_anchors,
		"• Itens ignorados (já existentes): %d" % result.skipped_items,
	])
	if not result.warnings.is_empty():
		lines.append("")
		lines.append("Avisos (%d):" % result.warnings.size())
		var max_preview: int = mini(result.warnings.size(), 12)
		for idx: int in range(max_preview):
			lines.append("• %s" % result.warnings[idx])
		if result.warnings.size() > max_preview:
			lines.append("• ... (+%d avisos)" % (result.warnings.size() - max_preview))

	_feedback_box.text = "\n".join(lines)


func show_error(message: String) -> void:
	if _feedback_box == null:
		return
	_feedback_box.text = "ERRO: %s" % message


func _build_ui() -> void:
	var backdrop: ColorRect = ColorRect.new()
	backdrop.name = "Backdrop"
	backdrop.color = Color(0.02, 0.025, 0.04, 0.78)
	backdrop.mouse_filter = Control.MOUSE_FILTER_STOP
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)

	var center: CenterContainer = CenterContainer.new()
	center.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(center)

	var panel: PanelContainer = PanelContainer.new()
	panel.custom_minimum_size = Vector2(680.0, 420.0)
	var style: StyleBoxFlat = StyleBoxFlat.new()
	style.bg_color = Color(0.075, 0.085, 0.115, 0.97)
	style.border_color = Color(0.28, 0.30, 0.36, 1.0)
	style.set_border_width_all(1)
	style.set_corner_radius_all(8)
	style.content_margin_left = 16
	style.content_margin_right = 16
	style.content_margin_top = 14
	style.content_margin_bottom = 14
	panel.add_theme_stylebox_override("panel", style)
	center.add_child(panel)

	var vbox: VBoxContainer = VBoxContainer.new()
	vbox.add_theme_constant_override("separation", 10)
	panel.add_child(vbox)

	var top_bar: HBoxContainer = HBoxContainer.new()
	vbox.add_child(top_bar)

	var header: Label = Label.new()
	header.text = "Importar para o Catálogo (Fases 1 e 2)"
	header.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_theme_font_size_override("font_size", 17)
	top_bar.add_child(header)

	_close_button = Button.new()
	_close_button.text = "Fechar (Esc)"
	_close_button.pressed.connect(close_dialog)
	top_bar.add_child(_close_button)

	var path_label: Label = Label.new()
	path_label.text = "Caminho da pasta ou arquivo (Windows C:\\..., res:// ou user://)"
	vbox.add_child(path_label)

	var path_row: HBoxContainer = HBoxContainer.new()
	path_row.add_theme_constant_override("separation", 6)
	vbox.add_child(path_row)

	_path_input = LineEdit.new()
	_path_input.placeholder_text = "Ex: C:\\MeusArquivos\\Caderno2017, export_notion.zip ou documento.pdf"
	_path_input.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_path_input.text_submitted.connect(_on_path_submitted)
	path_row.add_child(_path_input)

	_pick_folder_button = Button.new()
	_pick_folder_button.text = "Escolher pasta"
	_pick_folder_button.pressed.connect(_on_pick_folder_pressed)
	path_row.add_child(_pick_folder_button)

	_pick_file_button = Button.new()
	_pick_file_button.text = "Escolher arquivo"
	_pick_file_button.pressed.connect(_on_pick_file_pressed)
	path_row.add_child(_pick_file_button)

	var meta_row: HBoxContainer = HBoxContainer.new()
	meta_row.add_theme_constant_override("separation", 10)
	vbox.add_child(meta_row)

	var title_col: VBoxContainer = VBoxContainer.new()
	title_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	meta_row.add_child(title_col)

	var title_label: Label = Label.new()
	title_label.text = "Título da fonte (opcional)"
	title_col.add_child(title_label)

	_title_input = LineEdit.new()
	_title_input.placeholder_text = "Usa o nome da pasta/arquivo se vazio"
	title_col.add_child(_title_input)

	var color_col: VBoxContainer = VBoxContainer.new()
	color_col.custom_minimum_size = Vector2(190.0, 0.0)
	meta_row.add_child(color_col)

	var color_label: Label = Label.new()
	color_label.text = "Cor da lombada (opcional)"
	color_col.add_child(color_label)

	_color_input = LineEdit.new()
	_color_input.placeholder_text = "#8C3B2B"
	color_col.add_child(_color_input)

	var action_row: HBoxContainer = HBoxContainer.new()
	action_row.alignment = BoxContainer.ALIGNMENT_END
	vbox.add_child(action_row)

	_import_button = Button.new()
	_import_button.text = "Importar"
	_import_button.custom_minimum_size = Vector2(140.0, 0.0)
	_import_button.pressed.connect(_on_import_pressed)
	action_row.add_child(_import_button)

	var feedback_panel: PanelContainer = PanelContainer.new()
	feedback_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var fb_style: StyleBoxFlat = StyleBoxFlat.new()
	fb_style.bg_color = Color(0.045, 0.052, 0.072, 1.0)
	fb_style.border_color = Color(0.18, 0.20, 0.25, 1.0)
	fb_style.set_border_width_all(1)
	fb_style.set_corner_radius_all(4)
	fb_style.content_margin_left = 10
	fb_style.content_margin_right = 10
	fb_style.content_margin_top = 8
	fb_style.content_margin_bottom = 8
	feedback_panel.add_theme_stylebox_override("panel", fb_style)
	vbox.add_child(feedback_panel)

	_feedback_box = RichTextLabel.new()
	_feedback_box.bbcode_enabled = false
	_feedback_box.selection_enabled = true
	_feedback_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_feedback_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	feedback_panel.add_child(_feedback_box)

	_file_dialog = FileDialog.new()
	_file_dialog.name = "ImportFileDialog"
	_file_dialog.access = FileDialog.ACCESS_FILESYSTEM
	_file_dialog.use_native_dialog = false
	_file_dialog.dir_selected.connect(_on_file_dialog_selected)
	_file_dialog.file_selected.connect(_on_file_dialog_selected)
	add_child(_file_dialog)


func _on_pick_folder_pressed() -> void:
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_DIR
	_file_dialog.filters = PackedStringArray()
	_file_dialog.title = "Escolher pasta para importar"
	_file_dialog.popup_centered_ratio(0.65)


func _on_pick_file_pressed() -> void:
	_file_dialog.file_mode = FileDialog.FILE_MODE_OPEN_FILE
	_file_dialog.filters = PackedStringArray([
		"*.zip, *.csv, *.json, *.txt, *.md, *.png, *.jpg, *.jpeg, *.webp, *.pdf, *.docx, *.xlsx, *.xlsm, *.pptx ; Arquivos suportados (Fases 1 e 2)",
		"*.pdf, *.docx, *.xlsx, *.xlsm, *.pptx ; Documentos PDF e Office (Fase 2)",
		"*.zip, *.csv, *.json, *.txt, *.md, *.png, *.jpg, *.jpeg, *.webp ; Arquivos nativos (Fase 1)"
	])
	_file_dialog.title = "Escolher arquivo para importar"
	_file_dialog.popup_centered_ratio(0.65)


func _on_file_dialog_selected(selected_path: String) -> void:
	_path_input.text = selected_path


func _on_path_submitted(_new_text: String) -> void:
	_on_import_pressed()


func _on_import_pressed() -> void:
	var raw_path: String = _path_input.text.strip_edges()
	if raw_path.is_empty():
		show_error("Informe ou escolha uma pasta/arquivo antes de importar.")
		return

	var raw_color: String = _color_input.text.strip_edges()
	var valid_color: String = AdapterUtils.sanitize_hex_color(raw_color)
	if not raw_color.is_empty() and valid_color.is_empty():
		show_error("Cor inválida '%s'. Use formato hex #RRGGBB ou deixe em branco." % raw_color)
		return

	import_requested.emit(raw_path, _title_input.text.strip_edges(), valid_color)