class_name TestFolderShelfImport
extends RefCounted

const TMP_ROOT_USER: String = "user://test_lote10a_shelf_root"
const TMP_FLAT_USER: String = "user://test_lote10a_flat_root"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_recursive_shelf_folder_hierarchy_and_grouping", "callable": Callable(self, "test_recursive_shelf_folder_hierarchy_and_grouping")},
		{"name": "test_composite_pdf_locator_jpeg_and_path_traversal_block", "callable": Callable(self, "test_composite_pdf_locator_jpeg_and_path_traversal_block")},
		{"name": "test_recursive_shelf_folder_idempotency", "callable": Callable(self, "test_recursive_shelf_folder_idempotency")},
		{"name": "test_shallow_folder_fallback_preserves_single_book", "callable": Callable(self, "test_shallow_folder_fallback_preserves_single_book")},
	]


func _load_sample() -> CatalogSnapshot:
	var repo: CatalogRepository = CatalogRepository.new()
	var res: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not res.ok:
		return null
	return res.snapshot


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


func _write_text_file(fs_path: String, content: String) -> bool:
	var parent_dir: String = fs_path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(parent_dir)
	var file: FileAccess = FileAccess.open(fs_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return true


func _write_tiny_image(fs_path: String, as_jpg: bool) -> bool:
	var parent_dir: String = fs_path.get_base_dir()
	DirAccess.make_dir_recursive_absolute(parent_dir)
	var img: Image = Image.create(12, 12, false, Image.FORMAT_RGBA8)
	img.fill(Color(0.35, 0.45, 0.55, 1.0))
	var err: Error = img.save_jpg(fs_path) if as_jpg else img.save_png(fs_path)
	return err == OK


func _build_hierarchical_fixture(root_user_path: String) -> bool:
	_remove_dir_recursive(root_user_path)
	var root_fs: String = ProjectSettings.globalize_path(root_user_path)
	var shelf_fs: String = root_fs.path_join("Caso Batida Moto")
	DirAccess.make_dir_recursive_absolute(shelf_fs)

	# Pastas ocultas/sistema que devem ser ignoradas
	if not _write_text_file(shelf_fs.path_join(".git/config.txt"), "ignorado"):
		return false
	if not _write_tiny_image(shelf_fs.path_join("__pycache__/lixo.png"), false):
		return false

	# Arquivo solto na pasta-mãe -> prateleira "Geral"
	if not _write_text_file(shelf_fs.path_join("resumo_geral.txt"), "Resumo inicial do caso."):
		return false

	# Prateleira 1: 01 Documentos (PDF com extensão duplicada + DOCX + .doc legado ignorado com aviso)
	var row1_fs: String = shelf_fs.path_join("01 Documentos")
	DirAccess.make_dir_recursive_absolute(row1_fs)
	if not _write_text_file(row1_fs.path_join("rascunho_antigo.doc"), "binario legado"):
		return false

	# Prateleira 2: 02 Evidências (prints soltos .png/.jpeg agrupados + subpasta nível 2 Lesões com subcapítulos e PDF embutido)
	var row2_fs: String = shelf_fs.path_join("02 Evidências")
	if not _write_tiny_image(row2_fs.path_join("print_01.png"), false):
		return false
	if not _write_tiny_image(row2_fs.path_join("print_02.jpeg"), true):
		return false

	var album_fs: String = row2_fs.path_join("Lesões")
	if not _write_tiny_image(album_fs.path_join("capa.jpeg"), true):
		return false
	if not _write_tiny_image(album_fs.path_join("Detalhes/joelho.png"), false):
		return false

	var pdf_bo_fs: String = row1_fs.path_join("Boletim de Ocorrência.pdf.pdf")
	var docx_rel_fs: String = row1_fs.path_join("Relatório Técnico.docx")
	var pdf_laudo_fs: String = album_fs.path_join("Laudos/exame médico.pdf")
	DirAccess.make_dir_recursive_absolute(pdf_laudo_fs.get_base_dir())

	var py_bin: String = SidecarRunner.resolve_python_executable()
	if py_bin.is_empty():
		printerr("  Python do sidecar não encontrado para gerar fixtures do Lote 10A.")
		return false

	var py_code: String = (
		"import sys, docx; from pypdf import PdfWriter; "
		+ "w1 = PdfWriter(); [w1.add_blank_page(595, 842) for _ in range(3)]; "
		+ "open(sys.argv[1], 'wb').write(b''); f1 = open(sys.argv[1], 'wb'); w1.write(f1); f1.close(); "
		+ "d = docx.Document(); d.add_heading('Ocorrência', level=1); d.add_paragraph('Registro técnico.'); d.save(sys.argv[2]); "
		+ "w2 = PdfWriter(); [w2.add_blank_page(595, 842) for _ in range(2)]; "
		+ "f2 = open(sys.argv[3], 'wb'); w2.write(f2); f2.close()"
	)
	var out: Array = []
	var exit_code: int = OS.execute(
		py_bin,
		PackedStringArray(["-c", py_code, pdf_bo_fs, docx_rel_fs, pdf_laudo_fs]),
		out,
		false,
		false
	)
	if exit_code != 0:
		printerr("  Falha ao gerar PDFs/DOCX da fixture (exit=%d)." % exit_code)
		return false
	return true


func test_recursive_shelf_folder_hierarchy_and_grouping() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false
	if not _build_hierarchical_fixture(TMP_ROOT_USER):
		_remove_dir_recursive(TMP_ROOT_USER)
		return false

	var shelf_user_path: String = TMP_ROOT_USER.path_join("Caso Batida Moto")
	var res: ImportResult = CatalogImporter.import_path(snapshot, shelf_user_path)
	var passed: bool = true

	if not res.ok or res.snapshot == null:
		printerr("  Importação hierárquica falhou: %s (%s)" % [res.error_code, res.error_message])
		passed = false

	# Esperado 5 SourceRecords:
	# 1) Boletim de Ocorrência.pdf.pdf (pdf_doc, 3 páginas)
	# 2) Relatório Técnico.docx (docx_doc, 1 seção)
	# 3) Lesões (álbum nível 2: capa.jpeg + Detalhes/joelho.png + Laudos/exame médico.pdf#page=1..2 = 4 âncoras)
	# 4) 02 Evidências — Anexos (print_01.png + print_02.jpeg = 2 âncoras em 1 único SourceRecord)
	# 5) Geral — Anexos (resumo_geral.txt = 1 âncora)
	if passed and res.added_sources != 5:
		printerr("  Esperado 5 SourceRecords, obtido %d." % res.added_sources)
		passed = false
	if passed and res.added_anchors != 11:
		printerr("  Esperado 11 AnchorRecords (3+1+4+2+1), obtido %d." % res.added_anchors)
		passed = false

	# Deve conter aviso do .doc legado sem abortar
	if passed:
		var found_legacy_warn: bool = false
		for warn: String in res.warnings:
			if warn.contains("rascunho_antigo.doc"):
				found_legacy_warn = true
				break
		if not found_legacy_warn:
			printerr("  Aviso esperado para rascunho_antigo.doc não encontrado: %s" % str(res.warnings))
			passed = false

	# Valida estante pela tag compartilhada da pasta-mãe
	if passed:
		var expected_tag: String = CatalogRepository.normalize_tag(AdapterUtils.slugify_id("Caso Batida Moto", 48))
		var shelf_proj: ShelfProjection = ShelfQuery.build_shelf_by_tag(res.snapshot, expected_tag)
		if shelf_proj.items.size() != 11:
			printerr("  Tag compartilhada #%s deveria conter 11 itens, obtido %d." % [expected_tag, shelf_proj.items.size()])
			passed = false

		var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(shelf_proj)
		if passed and groups.size() != 5:
			printerr("  ShelfBookGroup deveria agrupar a estante em 5 livros, obtido %d." % groups.size())
			passed = false

		# Checa shelf_row, shelf_row_index, chapter_path e ausência de .git/__pycache__
		var saw_row0: bool = false
		var saw_row1: bool = false
		var saw_geral: bool = false
		var saw_chapter_detalhes: bool = false
		var saw_embedded_pdf_p2: bool = false
		var saw_pdf_bo_p3: bool = false

		for item: ShelfItem in shelf_proj.items:
			if item.locator.contains(".git") or item.locator.contains("__pycache__"):
				printerr("  Item de pasta ignorada vazou para o catálogo: %s" % item.locator)
				passed = false
				break
			var meta: Dictionary = item.anchor.meta
			var s_row: String = str(meta.get("shelf_row", ""))
			var s_idx: int = int(meta.get("shelf_row_index", -1))
			if s_row == "01 Documentos" and s_idx == 0:
				saw_row0 = true
			elif s_row == "02 Evidências" and s_idx == 1:
				saw_row1 = true
			elif s_row == "Geral" and s_idx == 2:
				saw_geral = true

			if item.locator == "file:Detalhes/joelho.png":
				var chap: Array = meta.get("chapter_path", []) as Array
				if chap.size() == 1 and str(chap[0]) == "Detalhes":
					saw_chapter_detalhes = true
			if item.locator == "file:Laudos/exame médico.pdf#page=2":
				var chap_pdf: Array = meta.get("chapter_path", []) as Array
				if chap_pdf.size() == 1 and str(chap_pdf[0]) == "Laudos":
					saw_embedded_pdf_p2 = true
			if item.locator == "page:3" and item.source != null and item.source.type == "pdf_doc":
				saw_pdf_bo_p3 = true

		if passed and (not saw_row0 or not saw_row1 or not saw_geral):
			printerr("  Metadados shelf_row/shelf_row_index incompletos: r0=%s r1=%s geral=%s" % [str(saw_row0), str(saw_row1), str(saw_geral)])
			passed = false
		if passed and (not saw_chapter_detalhes or not saw_embedded_pdf_p2 or not saw_pdf_bo_p3):
			printerr("  Metadados/locators específicos ausentes: detalhes=%s pdf_emb=%s pdf_bo=%s" % [str(saw_chapter_detalhes), str(saw_embedded_pdf_p2), str(saw_pdf_bo_p3)])
			passed = false

	_remove_dir_recursive(TMP_ROOT_USER)
	return passed


func test_composite_pdf_locator_jpeg_and_path_traversal_block() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false
	if not _build_hierarchical_fixture(TMP_ROOT_USER):
		_remove_dir_recursive(TMP_ROOT_USER)
		return false

	var shelf_user_path: String = TMP_ROOT_USER.path_join("Caso Batida Moto")
	var res: ImportResult = CatalogImporter.import_path(snapshot, shelf_user_path)
	var passed: bool = res.ok and res.snapshot != null

	if passed:
		var album_path: String = AdapterUtils.normalize_slashes(shelf_user_path.path_join("02 Evidências/Lesões"))
		var album_src: SourceRecord = AdapterUtils.find_source_by_path(res.snapshot, album_path)
		if album_src == null:
			printerr("  SourceRecord do álbum Lesões não encontrado: %s" % album_path)
			passed = false
		else:
			var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()

			# 1. Leitura de .jpeg dentro do álbum
			var jpg_res: MediaLoadResult = loader.load_item(album_src, "file:capa.jpeg")
			if not jpg_res.ok or jpg_res.kind != "image" or jpg_res.image == null:
				printerr("  Falha ao carregar .jpeg no álbum: %s (%s)" % [jpg_res.error_code, jpg_res.error_message])
				passed = false

			# 2. Leitura de locator composto file:...#page=2 (PDF em branco -> fallback automático para imagem PNG via sidecar)
			if passed:
				var pdf_emb_res: MediaLoadResult = loader.load_item(album_src, "file:Laudos/exame médico.pdf#page=2")
				if not pdf_emb_res.ok or pdf_emb_res.kind != "image" or pdf_emb_res.image == null:
					printerr("  Falha ao carregar file:...#page=2: ok=%s kind=%s code=%s msg=%s" % [str(pdf_emb_res.ok), pdf_emb_res.kind, pdf_emb_res.error_code, pdf_emb_res.error_message])
					passed = false

			# 3. Bloqueio estrito de path traversal (..) em locator simples e composto
			if passed:
				var trav1: MediaLoadResult = loader.load_item(album_src, "file:../print_01.png")
				var trav2: MediaLoadResult = loader.load_item(album_src, "file:Laudos/../../01 Documentos/Boletim de Ocorrência.pdf.pdf#page=1")
				if trav1.ok or trav1.error_code != "INVALID_LOCATOR_PATH":
					printerr("  Path traversal simples deveria retornar INVALID_LOCATOR_PATH, obtido %s" % trav1.error_code)
					passed = false
				elif trav2.ok or trav2.error_code != "INVALID_LOCATOR_PATH":
					printerr("  Path traversal composto deveria retornar INVALID_LOCATOR_PATH, obtido %s" % trav2.error_code)
					passed = false

			if passed and loader.get_cache_size() > OnDemandMediaLoader.MAX_CACHE_ENTRIES:
				printerr("  Cache excedeu o limite máximo: %d" % loader.get_cache_size())
				passed = false

			loader.clear_cache()

	# Garante zero temporários sobrando em user://
	if passed:
		var user_dir: DirAccess = DirAccess.open("user://")
		if user_dir != null and user_dir.list_dir_begin() == OK:
			while true:
				var entry: String = user_dir.get_next()
				if entry.is_empty():
					break
				if (
					(entry.begins_with("tmp_pdf_page_") and entry.ends_with(".png"))
					or (entry.begins_with("sidecar_tmp_") and entry.ends_with(".json"))
					or (entry.begins_with("sidecar_batch_in_") and entry.ends_with(".json"))
				):
					user_dir.list_dir_end()
					printerr("  Temporário residual encontrado em user://: %s" % entry)
					passed = false
					break
			if passed:
				user_dir.list_dir_end()

	_remove_dir_recursive(TMP_ROOT_USER)
	return passed


func test_recursive_shelf_folder_idempotency() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false
	if not _build_hierarchical_fixture(TMP_ROOT_USER):
		_remove_dir_recursive(TMP_ROOT_USER)
		return false

	var shelf_user_path: String = TMP_ROOT_USER.path_join("Caso Batida Moto")
	var first: ImportResult = CatalogImporter.import_path(snapshot, shelf_user_path)
	var passed: bool = first.ok and first.snapshot != null

	if passed:
		var second: ImportResult = CatalogImporter.import_path(first.snapshot, shelf_user_path)
		if not second.ok or second.snapshot == null:
			printerr("  Segunda importação falhou: %s" % second.error_code)
			passed = false
		elif second.added_sources != 0 or second.updated_sources != 0 or second.added_anchors != 0:
			printerr("  Idempotência violada: add_src=%d upd_src=%d add_anc=%d" % [second.added_sources, second.updated_sources, second.added_anchors])
			passed = false
		elif second.skipped_items != first.added_anchors:
			printerr("  Esperado skipped_items == %d, obtido %d." % [first.added_anchors, second.skipped_items])
			passed = false
		elif second.snapshot.sources.size() != first.snapshot.sources.size() or second.snapshot.anchors.size() != first.snapshot.anchors.size():
			printerr("  Total de sources/anchors mudou na reimportação.")
			passed = false

	_remove_dir_recursive(TMP_ROOT_USER)
	return passed


func test_shallow_folder_fallback_preserves_single_book() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	_remove_dir_recursive(TMP_FLAT_USER)
	var flat_fs: String = ProjectSettings.globalize_path(TMP_FLAT_USER)
	DirAccess.make_dir_recursive_absolute(flat_fs)
	_write_tiny_image(flat_fs.path_join("foto_01.png"), false)
	_write_tiny_image(flat_fs.path_join("foto_02.jpeg"), true)
	_write_text_file(flat_fs.path_join("nota.txt"), "Anotação simples")
	_write_text_file(flat_fs.path_join(".git/ignorado.txt"), "ignorado")

	var res: ImportResult = CatalogImporter.import_path(snapshot, TMP_FLAT_USER)
	var passed: bool = true
	if not res.ok or res.snapshot == null:
		printerr("  Importação de pasta rasa falhou: %s (%s)" % [res.error_code, res.error_message])
		passed = false
	elif res.added_sources != 1 or res.added_anchors != 3:
		printerr("  Pasta rasa deveria gerar 1 SourceRecord e 3 âncoras, obtido src=%d anc=%d" % [res.added_sources, res.added_anchors])
		passed = false

	_remove_dir_recursive(TMP_FLAT_USER)
	return passed