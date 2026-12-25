class_name TestLote24ReaderManagerImport
extends RefCounted

const TMP_LONG_TXT_USER: String = "user://test_lote24_long.txt"
const TMP_EXPORT_MD_USER: String = "user://test_lote24_export.md"
const TMP_FLAT_PDF_DIR: String = "user://test_lote24_flat_pdf"
const TMP_FLAT_MIXED_DIR: String = "user://test_lote24_flat_mixed"
const TMP_ASYNC_DIR: String = "user://test_lote24_async_folder"
const TMP_SYNC_DIR: String = "user://test_lote24_sync_folder"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_book_reader_themes_typography_all_book_and_esc_drag", "callable": Callable(self, "test_book_reader_themes_typography_all_book_and_esc_drag")},
		{"name": "test_book_reader_postit_scroll_sync_and_markdown_export", "callable": Callable(self, "test_book_reader_postit_scroll_sync_and_markdown_export")},
		{"name": "test_folder_media_adapter_flat_pdf_only_and_mixed_no_images", "callable": Callable(self, "test_folder_media_adapter_flat_pdf_only_and_mixed_no_images")},
		{"name": "test_import_dialog_progress_cancel_and_cleanup", "callable": Callable(self, "test_import_dialog_progress_cancel_and_cleanup")},
		{"name": "test_async_import_worker_real_import_and_cancel", "callable": Callable(self, "test_async_import_worker_real_import_and_cancel")},
		{"name": "test_folder_sync_and_library_manager_panel", "callable": Callable(self, "test_folder_sync_and_library_manager_panel")},
	]


func _write_text(path: String, content: String) -> bool:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	DirAccess.make_dir_recursive_absolute(fs_path.get_base_dir())
	var file: FileAccess = FileAccess.open(fs_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return true


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	if FileAccess.file_exists(fs_path):
		DirAccess.remove_absolute(fs_path)


func _remove_dir_recursive(user_dir_path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(user_dir_path)
	if not DirAccess.dir_exists_absolute(fs_path):
		return
	_remove_fs_dir_recursive(fs_path)


func _remove_fs_dir_recursive(fs_path: String) -> void:
	var dir: DirAccess = DirAccess.open(fs_path)
	if dir == null:
		return
	dir.include_hidden = true
	dir.include_navigational = false
	if dir.list_dir_begin() == OK:
		while true:
			var entry: String = dir.get_next()
			if entry.is_empty():
				break
			var child_fs: String = fs_path.path_join(entry)
			if dir.current_is_dir():
				_remove_fs_dir_recursive(child_fs)
			else:
				DirAccess.remove_absolute(child_fs)
		dir.list_dir_end()
	DirAccess.remove_absolute(fs_path)


func _create_blank_pdf(fs_path: String, page_count: int) -> bool:
	var py_bin: String = SidecarRunner.resolve_python_executable()
	if py_bin.is_empty():
		printerr("  Python do sidecar não encontrado para gerar PDF de teste.")
		return false
	DirAccess.make_dir_recursive_absolute(fs_path.get_base_dir())
	var py_code: String = (
		"import sys; from pypdf import PdfWriter; "
		+ "w = PdfWriter(); "
		+ "[w.add_blank_page(595, 842) for _ in range(int(sys.argv[2]))]; "
		+ "f = open(sys.argv[1], 'wb'); w.write(f); f.close()"
	)
	var out: Array = []
	var exit_code: int = OS.execute(
		py_bin,
		PackedStringArray(["-c", py_code, fs_path, str(maxi(page_count, 1))]),
		out,
		false,
		false
	)
	return exit_code == 0 and FileAccess.file_exists(fs_path)


func _make_key_event(keycode: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.echo = false
	ev.keycode = keycode
	return ev


func test_book_reader_themes_typography_all_book_and_esc_drag() -> bool:
	var src: SourceRecord = SourceRecord.new(
		"src_l24_reader",
		"Caderno de Testes",
		"notebook_scan",
		2026,
		"2026-12-25",
		"user://inexistente_l24_reader",
		3,
		"page",
		"#8C3B2B",
		"Volume de teste do Leitor 2D."
	)
	var items: Array[ShelfItem] = []
	var anchors: Array[AnchorRecord] = []
	for page_num: int in range(1, 4):
		var anc: AnchorRecord = AnchorRecord.new(
			"anc_p%d" % page_num,
			src.id,
			"page:%d" % page_num,
			"Página %d" % page_num,
			"",
			"Conteúdo da página %d." % page_num,
			["teste"],
			{}
		)
		anchors.append(anc)
		items.append(ShelfItem.new(anc, src, src.id, anc.locator, anc.title, src.get_spine_color()))

	var base_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "l24", "2026-12-25T00:00:00Z", [src], anchors)
	var m1: AnchorMutationResult = CatalogEditor.create_postit(base_snap, src.id, "page:1", "Nota página 1", ["p1"], "yellow", 0.3, 0.3)
	var m2: AnchorMutationResult = CatalogEditor.create_postit(m1.snapshot, src.id, "page:3", "Nota página 3", ["p3"], "pink", 0.6, 0.7)
	if not m2.ok or m2.snapshot == null:
		printerr("  Falha ao criar post-its de fixture.")
		return false

	var proj: ShelfProjection = ShelfProjection.new("shelf_l24", "Caderno L24", "source", src.id, items)
	var reader: BookReaderPanel = BookReaderPanel.new()
	reader._ready()

	var ok: bool = true
	var closed_counter: Dictionary = {"count": 0}
	reader.closed.connect(func() -> void: closed_counter["count"] = int(closed_counter["count"]) + 1)

	# Temas e aliases
	if reader.get_reading_theme() != BookReaderPanel.THEME_PAPER:
		printerr("  Tema padrão deveria ser 'paper', obtido '%s'." % reader.get_reading_theme())
		ok = false
	reader.set_reading_theme("sepia")
	if reader.get_reading_theme() != BookReaderPanel.THEME_SEPIA:
		printerr("  Tema 'sepia' não aplicado.")
		ok = false
	reader.set_reading_theme("high_contrast")
	if reader.get_reading_theme() != BookReaderPanel.THEME_HIGH_CONTRAST:
		printerr("  Tema 'high_contrast' não aplicado.")
		ok = false
	reader.set_reading_theme("ivory_paper")
	if reader.get_reading_theme() != BookReaderPanel.THEME_PAPER:
		printerr("  Alias 'ivory_paper' deveria mapear para 'paper'.")
		ok = false
	reader.set_reading_theme("inexistente")
	if reader.get_reading_theme() != BookReaderPanel.THEME_PAPER:
		printerr("  Tema inválido deveria cair em 'paper'.")
		ok = false

	# Tipografia e largura com clamping
	reader.set_font_size(99)
	if reader.get_font_size() != BookReaderPanel.MAX_FONT_SIZE:
		printerr("  Clamp superior de fonte falhou: %d" % reader.get_font_size())
		ok = false
	reader.set_font_size(5)
	if reader.get_font_size() != BookReaderPanel.MIN_FONT_SIZE:
		printerr("  Clamp inferior de fonte falhou: %d" % reader.get_font_size())
		ok = false
	reader.set_font_size(18)
	if reader.get_font_size() != 18:
		printerr("  set_font_size(18) falhou.")
		ok = false

	reader.set_column_width(2000)
	if reader.get_column_width() != BookReaderPanel.MAX_COLUMN_WIDTH:
		printerr("  Clamp superior de largura falhou: %d" % reader.get_column_width())
		ok = false
	reader.set_column_width(100)
	if reader.get_column_width() != BookReaderPanel.MIN_COLUMN_WIDTH:
		printerr("  Clamp inferior de largura falhou: %d" % reader.get_column_width())
		ok = false
	reader.set_column_width(820)
	if reader.get_column_width() != 820:
		printerr("  set_column_width(820) falhou.")
		ok = false

	# Aba "Todo o livro" e navegação direta
	reader.open_projection(proj, m2.snapshot, 0)
	if reader.is_postit_scope_all_book() or reader.get_postit_list_count() != 1:
		printerr("  Escopo 'Esta página' deveria listar 1 post-it, obtido %d." % reader.get_postit_list_count())
		ok = false
	reader.set_postit_scope_all_book(true)
	if not reader.is_postit_scope_all_book() or reader.get_postit_list_count() != 2:
		printerr("  Escopo 'Todo o livro' deveria listar 2 post-its, obtido %d." % reader.get_postit_list_count())
		ok = false
	reader.activate_postit_list_index(1)
	if reader.get_current_item_index() != 2:
		printerr("  Clicar no post-it da página 3 deveria navegar para índice 2, obtido %d." % reader.get_current_item_index())
		ok = false

	# Atalhos PageUp / PageDown / F
	reader._unhandled_key_input(_make_key_event(KEY_PAGEUP))
	if reader.get_current_item_index() != 1:
		printerr("  PageUp deveria voltar para índice 1, obtido %d." % reader.get_current_item_index())
		ok = false
	reader._unhandled_key_input(_make_key_event(KEY_PAGEDOWN))
	if reader.get_current_item_index() != 2:
		printerr("  PageDown deveria avançar para índice 2, obtido %d." % reader.get_current_item_index())
		ok = false
	reader._unhandled_key_input(_make_key_event(KEY_F))
	if not reader.is_focus_mode():
		printerr("  Tecla F deveria ativar modo foco.")
		ok = false
	reader._unhandled_key_input(_make_key_event(KEY_F))
	if reader.is_focus_mode():
		printerr("  Segunda tecla F deveria sair do modo foco.")
		ok = false

	# BUG-13: Esc cancela cor armada e drag antes de fechar
	reader._set_armed_color("pink")
	reader._unhandled_key_input(_make_key_event(KEY_ESCAPE))
	if not reader.visible or not reader.get_armed_color().is_empty() or int(closed_counter["count"]) != 0:
		printerr("  Esc com cor armada deveria desarmar sem fechar o leitor.")
		ok = false

	reader._tray_drag_color = "blue"
	reader._tray_dragging = true
	reader._unhandled_key_input(_make_key_event(KEY_ESCAPE))
	if not reader.visible or reader._tray_dragging or int(closed_counter["count"]) != 0:
		printerr("  Esc com drag em andamento deveria cancelar drag sem fechar o leitor.")
		ok = false

	reader._unhandled_key_input(_make_key_event(KEY_ESCAPE))
	if reader.visible or int(closed_counter["count"]) != 1:
		printerr("  Esc sem interação ativa deveria fechar o leitor.")
		ok = false

	reader.free()
	return ok


func test_book_reader_postit_scroll_sync_and_markdown_export() -> bool:
	_remove_file(TMP_LONG_TXT_USER)
	_remove_file(TMP_EXPORT_MD_USER)

	var lines: PackedStringArray = PackedStringArray()
	for idx: int in range(1, 161):
		lines.append("Linha %03d — conteúdo longo de teste para rolagem no Leitor 2D." % idx)
	if not _write_text(TMP_LONG_TXT_USER, "\n".join(lines)):
		printerr("  Falha ao criar arquivo de texto longo temporário.")
		return false

	var src: SourceRecord = SourceRecord.new(
		"src_l24_scroll",
		"Manuscrito Longo",
		"text_doc",
		2026,
		"2026-12-25",
		TMP_LONG_TXT_USER,
		1,
		"file",
		"#6E5A3C",
		"Texto longo para teste de scroll."
	)
	var anc: AnchorRecord = AnchorRecord.new(
		"anc_long_1",
		src.id,
		"file:test_lote24_long.txt",
		"Manuscrito Longo",
		"",
		"",
		["texto"],
		{}
	)
	var base_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "l24_scroll", "2026-12-25T00:00:00Z", [src], [anc])
	var mut: AnchorMutationResult = CatalogEditor.create_postit(
		base_snap,
		src.id,
		anc.locator,
		"Anotação ancorada no meio do texto",
		["scroll"],
		"yellow",
		0.5,
		0.5
	)
	if not mut.ok or mut.snapshot == null:
		_remove_file(TMP_LONG_TXT_USER)
		return false

	var item: ShelfItem = ShelfItem.new(anc, src, src.id, anc.locator, anc.title, src.get_spine_color())
	var proj: ShelfProjection = ShelfProjection.new("shelf_scroll", "Manuscrito Longo", "source", src.id, [item])

	var reader: BookReaderPanel = BookReaderPanel.new()
	reader._ready()
	reader.open_projection(proj, mut.snapshot, 0)
	reader._text_stage.size = Vector2(680.0, 320.0)
	reader._layout_postit_notes()

	var ok: bool = true
	var pos_top: Vector2 = reader.get_postit_node_position(mut.anchor_id)
	reader.set_text_scroll_vertical(180.0)
	var pos_scrolled: Vector2 = reader.get_postit_node_position(mut.anchor_id)

	if absf(reader.get_text_scroll_vertical() - 180.0) > 1.0:
		printerr("  scroll_vertical esperado 180.0, obtido %.2f." % reader.get_text_scroll_vertical())
		ok = false
	var delta_y: float = pos_top.y - pos_scrolled.y
	if absf(delta_y - 180.0) > 1.5:
		printerr("  Post-it deveria acompanhar rolagem (delta_y=%.2f, esperado ~180.0)." % delta_y)
		ok = false

	# Exportação .md
	var export_res: Dictionary = reader.export_current_postits_to_markdown(TMP_EXPORT_MD_USER)
	if not bool(export_res.get("ok", false)):
		printerr("  export_current_postits_to_markdown falhou: %s" % str(export_res))
		ok = false
	elif not FileAccess.file_exists(TMP_EXPORT_MD_USER):
		printerr("  Arquivo .md exportado não encontrado.")
		ok = false
	else:
		var md_file: FileAccess = FileAccess.open(TMP_EXPORT_MD_USER, FileAccess.READ)
		var md_text: String = md_file.get_as_text() if md_file != null else ""
		if md_file != null:
			md_file.close()
		if not md_text.contains("# Manuscrito Longo") or not md_text.contains("Anotação ancorada no meio do texto"):
			printerr("  Conteúdo do .md exportado incompleto.")
			ok = false

	reader.close_reader()
	reader.free()
	_remove_file(TMP_LONG_TXT_USER)
	_remove_file(TMP_EXPORT_MD_USER)
	return ok


func test_folder_media_adapter_flat_pdf_only_and_mixed_no_images() -> bool:
	_remove_dir_recursive(TMP_FLAT_PDF_DIR)
	_remove_dir_recursive(TMP_FLAT_MIXED_DIR)

	var pdf_only_fs: String = ProjectSettings.globalize_path(TMP_FLAT_PDF_DIR).path_join("documento_unico.pdf")
	if not _create_blank_pdf(pdf_only_fs, 2):
		_remove_dir_recursive(TMP_FLAT_PDF_DIR)
		return false

	var base_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "l24_flat", "2026-12-25T00:00:00Z", [], [])
	var ok: bool = true

	var res_pdf: ImportResult = FolderMediaAdapter.import_folder(base_snap, TMP_FLAT_PDF_DIR)
	if not res_pdf.ok or res_pdf.snapshot == null:
		printerr("  Pasta rasa só de PDFs falhou: %s (%s)" % [res_pdf.error_code, res_pdf.error_message])
		ok = false
	elif res_pdf.added_sources != 1 or res_pdf.added_anchors != 2:
		printerr("  Esperado 1 source e 2 âncoras para PDF rasa, obtido src=%d anc=%d." % [res_pdf.added_sources, res_pdf.added_anchors])
		ok = false
	elif res_pdf.snapshot.sources[0].type != "pdf_doc":
		printerr("  Tipo esperado pdf_doc, obtido '%s'." % res_pdf.snapshot.sources[0].type)
		ok = false
	else:
		var repeat_pdf: ImportResult = FolderMediaAdapter.import_folder(res_pdf.snapshot, TMP_FLAT_PDF_DIR)
		if not repeat_pdf.ok or repeat_pdf.added_sources != 0 or repeat_pdf.added_anchors != 0 or repeat_pdf.skipped_items != 2:
			printerr("  Idempotência da pasta rasa de PDFs falhou.")
			ok = false

	# Pasta rasa mista (PDF + TXT, sem imagens e sem subpastas)
	var mixed_pdf_fs: String = ProjectSettings.globalize_path(TMP_FLAT_MIXED_DIR).path_join("relatorio.pdf")
	if ok and not _create_blank_pdf(mixed_pdf_fs, 1):
		ok = false
	if ok and not _write_text(TMP_FLAT_MIXED_DIR.path_join("notas.txt"), "Anotações da pasta mista"):
		ok = false
	if ok:
		var res_mixed: ImportResult = FolderMediaAdapter.import_folder(base_snap, TMP_FLAT_MIXED_DIR)
		if not res_mixed.ok or res_mixed.snapshot == null:
			printerr("  Pasta rasa mista (PDF+TXT) falhou: %s (%s)" % [res_mixed.error_code, res_mixed.error_message])
			ok = false
		elif res_mixed.added_sources != 2 or res_mixed.added_anchors != 2:
			printerr("  Esperado 2 sources e 2 âncoras para pasta mista, obtido src=%d anc=%d." % [res_mixed.added_sources, res_mixed.added_anchors])
			ok = false

	_remove_dir_recursive(TMP_FLAT_PDF_DIR)
	_remove_dir_recursive(TMP_FLAT_MIXED_DIR)
	return ok


func test_import_dialog_progress_cancel_and_cleanup() -> bool:
	var dialog: ImportDialogPanel = ImportDialogPanel.new()
	dialog._ready()

	var ok: bool = true
	if DisplayServer.get_name() == "headless" and ImportDialogPanel.should_use_native_file_dialog():
		printerr("  Em headless should_use_native_file_dialog() deveria retornar false.")
		ok = false

	var cancel_state: Dictionary = {"count": 0}
	var close_state: Dictionary = {"count": 0}
	dialog.import_cancel_requested.connect(func() -> void: cancel_state["count"] = int(cancel_state["count"]) + 1)
	dialog.closed.connect(func() -> void: close_state["count"] = int(close_state["count"]) + 1)

	dialog.open_dialog()
	if not dialog.visible or dialog.is_import_in_progress():
		printerr("  Estado inicial após open_dialog() inválido.")
		ok = false

	dialog.set_import_in_progress(true, "Importando 2/5...", 0.4)
	if not dialog.is_import_in_progress():
		printerr("  is_import_in_progress() deveria ser true.")
		ok = false
	if not dialog._import_button.disabled or not dialog._pick_folder_button.disabled or not dialog._pick_file_button.disabled:
		printerr("  Botões de ação/seleção deveriam estar desabilitados durante importação.")
		ok = false
	if dialog._path_input.editable or dialog._title_input.editable or dialog._color_input.editable:
		printerr("  Campos de texto não deveriam ser editáveis durante importação.")
		ok = false
	if not dialog._cancel_button.visible or dialog._cancel_button.disabled or not dialog._progress_box.visible:
		printerr("  Barra de progresso e botão Cancelar deveriam estar visíveis/ativos.")
		ok = false
	if dialog._progress_bar.indeterminate or absf(dialog._progress_bar.value - 40.0) > 0.1:
		printerr("  ProgressBar deveria marcar 40%% determinado (ind=%s val=%.2f)." % [str(dialog._progress_bar.indeterminate), dialog._progress_bar.value])
		ok = false

	dialog._on_cancel_pressed()
	if int(cancel_state["count"]) != 1:
		printerr("  import_cancel_requested deveria ter sido emitido 1 vez.")
		ok = false

	dialog.set_import_in_progress(true, "Preparando...", -1.0)
	if not dialog._progress_bar.indeterminate:
		printerr("  progress_ratio=-1.0 deveria ativar modo indeterminado.")
		ok = false

	dialog.set_import_in_progress(false)
	if dialog.is_import_in_progress() or dialog._import_button.disabled or dialog._cancel_button.visible or dialog._progress_box.visible:
		printerr("  set_import_in_progress(false) não restaurou estado interativo.")
		ok = false

	dialog.close_dialog()
	if dialog.visible or int(close_state["count"]) != 1:
		printerr("  close_dialog() deveria ocultar diálogo e emitir closed.")
		ok = false

	dialog.free()
	return ok


func test_async_import_worker_real_import_and_cancel() -> bool:
	_remove_dir_recursive(TMP_ASYNC_DIR)
	if not _write_text(TMP_ASYNC_DIR.path_join("pag_01.txt"), "Página um"):
		return false
	if not _write_text(TMP_ASYNC_DIR.path_join("pag_02.txt"), "Página dois"):
		_remove_dir_recursive(TMP_ASYNC_DIR)
		return false

	var base_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "l24_async", "2026-12-25T00:00:00Z", [], [])
	var worker: AsyncImportWorker = AsyncImportWorker.new()
	var ok: bool = true

	if not worker.start_import(base_snap, TMP_ASYNC_DIR, "Pasta Assíncrona", "#4A6B5D"):
		printerr("  start_import() retornou false.")
		ok = false

	if ok:
		var deadline_ms: int = Time.get_ticks_msec() + 8000
		var polled: Dictionary = {"done": false}
		while Time.get_ticks_msec() < deadline_ms:
			polled = worker.poll_result()
			if bool(polled.get("done", false)):
				break
			OS.delay_msec(10)

		if not bool(polled.get("done", false)):
			printerr("  AsyncImportWorker não concluiu dentro do timeout.")
			ok = false
		elif bool(polled.get("cancelled", false)):
			printerr("  Importação válida não deveria retornar cancelled=true.")
			ok = false
		else:
			var res: ImportResult = polled.get("result", null) as ImportResult
			var out_snap: CatalogSnapshot = polled.get("snapshot", null) as CatalogSnapshot
			if res == null or not res.ok or out_snap == null:
				printerr("  Resultado assíncrono inválido.")
				ok = false
			elif res.added_sources != 1 or res.added_anchors != 2:
				printerr("  Esperado 1 source e 2 âncoras no async, obtido src=%d anc=%d." % [res.added_sources, res.added_anchors])
				ok = false
			elif not base_snap.sources.is_empty():
				printerr("  Snapshot original foi mutado pelo AsyncImportWorker.")
				ok = false

	worker.wait_and_cleanup()

	# Fluxo de cancelamento seguro
	if ok:
		if not worker.start_import(base_snap, TMP_ASYNC_DIR, "Cancel Test"):
			printerr("  start_import() para cancelamento retornou false.")
			ok = false
		else:
			worker.cancel()
			var cancel_deadline_ms: int = Time.get_ticks_msec() + 8000
			var cancel_polled: Dictionary = {"done": false}
			while Time.get_ticks_msec() < cancel_deadline_ms:
				cancel_polled = worker.poll_result()
				if bool(cancel_polled.get("done", false)):
					break
				OS.delay_msec(10)
			if not bool(cancel_polled.get("done", false)):
				printerr("  Cancelamento assíncrono não finalizou no timeout.")
				ok = false
			elif not bool(cancel_polled.get("cancelled", false)):
				printerr("  poll_result() deveria reportar cancelled=true após cancel().")
				ok = false
			elif cancel_polled.get("snapshot", null) != null:
				printerr("  Importação cancelada deveria descartar snapshot resultante.")
				ok = false

	worker.wait_and_cleanup()
	_remove_dir_recursive(TMP_ASYNC_DIR)
	return ok


func test_folder_sync_and_library_manager_panel() -> bool:
	_remove_dir_recursive(TMP_SYNC_DIR)
	if not _write_text(TMP_SYNC_DIR.path_join("a.txt"), "Arquivo A"):
		return false
	if not _write_text(TMP_SYNC_DIR.path_join("b.md"), "# Arquivo B\nCorpo"):
		_remove_dir_recursive(TMP_SYNC_DIR)
		return false

	var base_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "l24_sync", "2026-12-25T00:00:00Z", [], [])
	var imp: ImportResult = FolderMediaAdapter.import_folder(base_snap, TMP_SYNC_DIR, "Pasta Sync", "#2E4A62")
	if not imp.ok or imp.snapshot == null or imp.snapshot.sources.is_empty():
		_remove_dir_recursive(TMP_SYNC_DIR)
		return false

	var src_id: String = imp.snapshot.sources[0].id
	var postit_mut: AnchorMutationResult = CatalogEditor.create_postit(
		imp.snapshot,
		src_id,
		"file:a.txt",
		"Post-it protegido no sync",
		["sync"],
		"green",
		0.4,
		0.4
	)
	if not postit_mut.ok or postit_mut.snapshot == null:
		_remove_dir_recursive(TMP_SYNC_DIR)
		return false

	var ok: bool = true
	if not _write_text(TMP_SYNC_DIR.path_join("c.txt"), "Arquivo C adicionado"):
		ok = false

	var synced_snap: CatalogSnapshot = postit_mut.snapshot
	if ok:
		var diff: Dictionary = FolderSync.scan_source_diff(postit_mut.snapshot, src_id)
		var added: Array = diff.get("added_paths", []) as Array
		var removed: Array = diff.get("removed_locators", []) as Array
		if not bool(diff.get("ok", false)):
			printerr("  scan_source_diff falhou: %s" % str(diff.get("error", "")))
			ok = false
		elif added.size() != 1 or not str(added[0]).ends_with("c.txt"):
			printerr("  scan_source_diff deveria detectar c.txt, obtido: %s" % str(added))
			ok = false
		elif not removed.is_empty() or int(diff.get("unchanged_count", 0)) != 2:
			printerr("  Contadores inesperados no diff: removed=%s unchanged=%s" % [str(removed), str(diff.get("unchanged_count", 0))])
			ok = false

	if ok:
		var sync_res: ImportResult = FolderSync.sync_folder_source(postit_mut.snapshot, src_id)
		if not sync_res.ok or sync_res.snapshot == null:
			printerr("  sync_folder_source falhou: %s (%s)" % [sync_res.error_code, sync_res.error_message])
			ok = false
		elif sync_res.added_anchors != 1 or sync_res.updated_sources != 1:
			printerr("  Esperado 1 âncora adicionada e 1 source atualizada no sync, obtido anc=%d upd=%d." % [sync_res.added_anchors, sync_res.updated_sources])
			ok = false
		else:
			synced_snap = sync_res.snapshot
			var kept_postits: Array[AnchorRecord] = PostitQuery.get_postits_for_page(synced_snap, src_id, "file:a.txt")
			if kept_postits.size() != 1 or kept_postits[0].note != "Post-it protegido no sync":
				printerr("  Post-it do usuário não foi preservado após sync.")
				ok = false
			var sync_repeat: ImportResult = FolderSync.sync_folder_source(synced_snap, src_id)
			if not sync_repeat.ok or sync_repeat.added_anchors != 0 or sync_repeat.updated_sources != 0:
				printerr("  Idempotência do FolderSync falhou.")
				ok = false

	# Testa LibraryManagerPanel e todos os sinais
	var mgr: LibraryManagerPanel = LibraryManagerPanel.new()
	mgr._ready()
	var events: Dictionary = {
		"closed": false,
		"rename": "",
		"recolor": "",
		"sync": "",
		"export": "",
		"remove": "",
	}
	mgr.closed.connect(func() -> void: events["closed"] = true)
	mgr.rename_source_requested.connect(func(sid: String, title: String) -> void: events["rename"] = "%s|%s" % [sid, title])
	mgr.recolor_source_requested.connect(func(sid: String, hex_col: String) -> void: events["recolor"] = "%s|%s" % [sid, hex_col])
	mgr.sync_source_requested.connect(func(sid: String) -> void: events["sync"] = sid)
	mgr.export_source_requested.connect(func(sid: String) -> void: events["export"] = sid)
	mgr.remove_source_requested.connect(func(sid: String) -> void: events["remove"] = sid)

	mgr.open_manager(synced_snap)
	if not mgr.visible or mgr.get_displayed_source_count() != 1 or mgr.get_selected_source_id() != src_id:
		printerr("  LibraryManagerPanel não exibiu/selecionou a fonte corretamente.")
		ok = false
	if mgr.request_recolor_selected("cor_invalida"):
		printerr("  LibraryManagerPanel deveria rejeitar cor hexadecimal inválida.")
		ok = false
	if not mgr.request_rename_selected("Pasta Renomeada"):
		ok = false
	if not mgr.request_recolor_selected("#8c3b2b"):
		ok = false
	if not mgr.request_sync_selected():
		ok = false
	if not mgr.request_export_selected():
		ok = false
	if not mgr.request_remove_selected():
		ok = false
	mgr.close_manager()

	if str(events["rename"]) != "%s|Pasta Renomeada" % src_id:
		printerr("  Sinal rename_source_requested divergente: %s" % str(events["rename"]))
		ok = false
	if str(events["recolor"]) != "%s|#8C3B2B" % src_id:
		printerr("  Sinal recolor_source_requested divergente: %s" % str(events["recolor"]))
		ok = false
	if str(events["sync"]) != src_id or str(events["export"]) != src_id or str(events["remove"]) != src_id:
		printerr("  Sinais sync/export/remove divergentes: %s" % str(events))
		ok = false
	if not bool(events["closed"]) or mgr.visible:
		printerr("  Sinal closed não emitido ou painel permaneceu visível.")
		ok = false

	mgr.free()
	_remove_dir_recursive(TMP_SYNC_DIR)
	return ok
