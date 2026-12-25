class_name TestSidecarAdapter
extends RefCounted

const TMP_DOCX_PATH: String = "user://test_lote4_sample.docx"
const TMP_XLSX_PATH: String = "user://test_lote4_workbook.xlsx"
const TMP_LEGACY_DOC_PATH: String = "user://test_lote4_legacy.doc"
const TMP_BLANK_PDF_PATH: String = "user://test_lote5_blank.pdf"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_import_docx_via_sidecar_and_idempotency", "callable": Callable(self, "test_import_docx_via_sidecar_and_idempotency")},
		{"name": "test_on_demand_read_xlsx_and_cache_cap", "callable": Callable(self, "test_on_demand_read_xlsx_and_cache_cap")},
		{"name": "test_rejects_legacy_doc_format", "callable": Callable(self, "test_rejects_legacy_doc_format")},
		{"name": "test_missing_python_and_missing_file_fail_cleanly", "callable": Callable(self, "test_missing_python_and_missing_file_fail_cleanly")},
		{"name": "test_render_blank_pdf_on_demand_image_and_cleanup", "callable": Callable(self, "test_render_blank_pdf_on_demand_image_and_cleanup")},
		{"name": "test_daemon_warm_latency_rgba_and_shutdown", "callable": Callable(self, "test_daemon_warm_latency_rgba_and_shutdown")},
		{"name": "test_standalone_resolution_and_cleanup_stale_temps", "callable": Callable(self, "test_standalone_resolution_and_cleanup_stale_temps")},
	]


func _load_sample() -> CatalogSnapshot:
	var repo: CatalogRepository = CatalogRepository.new()
	var res: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not res.ok:
		return null
	return res.snapshot


func _remove_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK and not FileAccess.file_exists(path)


func _run_python_helper(code: String, target_user_path: String) -> bool:
	var py_bin: String = SidecarRunner.resolve_python_executable()
	if py_bin.is_empty():
		printerr("  Python do sidecar não encontrado para gerar fixture.")
		return false
	var target_fs: String = ProjectSettings.globalize_path(target_user_path)
	var out: Array = []
	var exit_code: int = OS.execute(py_bin, PackedStringArray(["-c", code, target_fs]), out, false, false)
	if exit_code != 0 or not FileAccess.file_exists(target_fs):
		printerr("  Helper Python falhou ao gerar fixture '%s' (exit=%d)." % [target_user_path, exit_code])
		return false
	return true


func test_import_docx_via_sidecar_and_idempotency() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var py_code: String = (
		"import sys, docx; "
		+ "d = docx.Document(); "
		+ "d.add_heading('Estrutura Mecânica', level=1); "
		+ "d.add_paragraph('Estudo de articulação com acentuação: névoa e aço.'); "
		+ "d.add_heading('Notas Finais', level=1); "
		+ "d.add_paragraph('Segunda seção do documento.'); "
		+ "d.save(sys.argv[1])"
	)
	if not _run_python_helper(py_code, TMP_DOCX_PATH):
		return false

	var passed: bool = true
	var first: ImportResult = CatalogImporter.import_path(snapshot, TMP_DOCX_PATH, "Caderno DOCX", "#4E5D6C")
	if not first.ok or first.snapshot == null:
		printerr("  Importação DOCX falhou: %s (%s)" % [first.error_code, first.error_message])
		passed = false
	elif first.added_sources != 1 or first.added_anchors != 2 or first.skipped_items != 0:
		printerr("  Contadores inesperados na 1ª importação DOCX: src=%d anc=%d skip=%d" % [first.added_sources, first.added_anchors, first.skipped_items])
		passed = false
	else:
		var doc_src: SourceRecord = AdapterUtils.find_source_by_path(first.snapshot, TMP_DOCX_PATH)
		if doc_src == null or doc_src.type != "docx_doc" or doc_src.locator_kind != "section":
			printerr("  SourceRecord DOCX inválido.")
			passed = false
		elif not AdapterUtils.has_anchor_locator(first.snapshot, doc_src.id, "section:1") or not AdapterUtils.has_anchor_locator(first.snapshot, doc_src.id, "section:2"):
			printerr("  Locators section:1 / section:2 ausentes.")
			passed = false
		else:
			var second: ImportResult = CatalogImporter.import_path(first.snapshot, TMP_DOCX_PATH)
			if not second.ok or second.added_sources != 0 or second.added_anchors != 0 or second.skipped_items != 2:
				printerr("  Idempotência DOCX falhou: src=%d anc=%d skip=%d" % [second.added_sources, second.added_anchors, second.skipped_items])
				passed = false

	if not _remove_file(TMP_DOCX_PATH):
		printerr("  Falha ao remover %s" % TMP_DOCX_PATH)
		passed = false

	return passed


func test_on_demand_read_xlsx_and_cache_cap() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var py_code: String = (
		"import sys, openpyxl; "
		+ "wb = openpyxl.Workbook(); "
		+ "ws = wb.active; ws.title = 'Aba1'; ws.append(['Tema', 'Detalhe']); ws.append(['Mecha', 'Armadura na névoa']); "
		+ "[wb.create_sheet(f'Aba{n}').append(['Item', f'Valor {n}']) for n in (2, 3, 4)]; "
		+ "wb.save(sys.argv[1]); wb.close()"
	)
	if not _run_python_helper(py_code, TMP_XLSX_PATH):
		return false

	var passed: bool = true
	var imported: ImportResult = CatalogImporter.import_path(snapshot, TMP_XLSX_PATH)
	if not imported.ok or imported.snapshot == null or imported.added_anchors != 4:
		printerr("  Importação XLSX falhou: %s (%s)" % [imported.error_code, imported.error_message])
		passed = false

	if passed:
		var xlsx_src: SourceRecord = AdapterUtils.find_source_by_path(imported.snapshot, TMP_XLSX_PATH)
		var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
		var sheet_names: Array[String] = ["Aba1", "Aba2", "Aba3", "Aba4"]

		for sheet_name: String in sheet_names:
			var read_res: MediaLoadResult = loader.load_item(xlsx_src, "sheet:" + sheet_name)
			if not read_res.ok or read_res.kind != "text":
				printerr("  Leitura sob demanda de sheet:%s falhou: %s (%s)" % [sheet_name, read_res.error_code, read_res.error_message])
				passed = false
				break
			if sheet_name == "Aba1" and not read_res.text_content.contains("Armadura na névoa"):
				printerr("  Conteúdo UTF-8 de Aba1 não confere: %s" % read_res.text_content)
				passed = false
				break
			if loader.get_cache_size() > OnDemandMediaLoader.MAX_CACHE_ENTRIES:
				printerr("  Cache excedeu o limite %d: %d" % [OnDemandMediaLoader.MAX_CACHE_ENTRIES, loader.get_cache_size()])
				passed = false
				break

		if passed and loader.get_cache_size() != OnDemandMediaLoader.MAX_CACHE_ENTRIES:
			printerr("  Esperado cache em %d após 4 leituras, obtido %d" % [OnDemandMediaLoader.MAX_CACHE_ENTRIES, loader.get_cache_size()])
			passed = false

		loader.clear_cache()
		if passed and loader.get_cache_size() != 0:
			printerr("  clear_cache() não zerou o cache.")
			passed = false

	if not _remove_file(TMP_XLSX_PATH):
		printerr("  Falha ao remover %s" % TMP_XLSX_PATH)
		passed = false

	return passed


func test_rejects_legacy_doc_format() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var file: FileAccess = FileAccess.open(TMP_LEGACY_DOC_PATH, FileAccess.WRITE)
	if file == null:
		printerr("  Falha ao criar arquivo .doc temporário.")
		return false
	file.store_string("legacy binary doc")
	file.close()

	var passed: bool = true
	var res: ImportResult = CatalogImporter.import_path(snapshot, TMP_LEGACY_DOC_PATH)
	if res.ok or res.error_code != "UNSUPPORTED_FORMAT":
		printerr("  .doc legado deveria retornar UNSUPPORTED_FORMAT, obtido ok=%s code=%s" % [str(res.ok), res.error_code])
		passed = false

	if not _remove_file(TMP_LEGACY_DOC_PATH):
		printerr("  Falha ao remover %s" % TMP_LEGACY_DOC_PATH)
		passed = false

	return passed


func test_missing_python_and_missing_file_fail_cleanly() -> bool:
	var bad_python: Dictionary = SidecarRunner.inspect(
		"user://test_lote4_inexistente.pdf",
		"C:/caminho_inexistente_lote4/python_fake.exe"
	)
	if bool(bad_python.get("ok", true)) or str(bad_python.get("error_code", "")) != "PYTHON_NOT_FOUND":
		printerr("  Esperado PYTHON_NOT_FOUND, obtido: %s" % str(bad_python))
		return false

	var missing_file: Dictionary = SidecarRunner.inspect("user://test_lote4_inexistente.pdf")
	if bool(missing_file.get("ok", true)) or str(missing_file.get("error_code", "")) != "FILE_NOT_FOUND":
		printerr("  Esperado FILE_NOT_FOUND, obtido: %s" % str(missing_file))
		return false

	# Confirma que nenhum arquivo sidecar_tmp_*.json sobrou em user://
	var user_dir: DirAccess = DirAccess.open("user://")
	if user_dir != null and user_dir.list_dir_begin() == OK:
		while true:
			var entry: String = user_dir.get_next()
			if entry.is_empty():
				break
			if entry.begins_with("sidecar_tmp_") and entry.ends_with(".json"):
				user_dir.list_dir_end()
				printerr("  Arquivo temporário do sidecar não foi limpo: %s" % entry)
				return false
		user_dir.list_dir_end()

	return true


func test_render_blank_pdf_on_demand_image_and_cleanup() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var py_code: String = (
		"import sys; from pypdf import PdfWriter; "
		+ "w = PdfWriter(); "
		+ "[w.add_blank_page(width=595, height=842) for _ in range(4)]; "
		+ "f = open(sys.argv[1], 'wb'); w.write(f); f.close()"
	)
	if not _run_python_helper(py_code, TMP_BLANK_PDF_PATH):
		return false

	var passed: bool = true
	var imported: ImportResult = CatalogImporter.import_path(snapshot, TMP_BLANK_PDF_PATH, "PDF Escaneado Teste")
	if not imported.ok or imported.snapshot == null or imported.added_anchors != 4:
		printerr("  Importação de PDF em branco falhou: %s (%s)" % [imported.error_code, imported.error_message])
		passed = false

	if passed:
		var pdf_src: SourceRecord = AdapterUtils.find_source_by_path(imported.snapshot, TMP_BLANK_PDF_PATH)
		var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()

		# Modo padrão (auto): página sem texto deve renderizar automaticamente como imagem
		var auto_res: MediaLoadResult = loader.load_item(pdf_src, "page:1")
		if not auto_res.ok or auto_res.kind != "image" or auto_res.image == null:
			printerr("  Esperado fallback automático para imagem em page:1, obtido ok=%s kind=%s code=%s" % [str(auto_res.ok), auto_res.kind, auto_res.error_code])
			passed = false
		elif auto_res.image.get_width() <= 0 or auto_res.image.get_height() <= 0:
			printerr("  Imagem renderizada com dimensões inválidas.")
			passed = false

		# Alternância explícita para texto na mesma página deve retornar kind == "text"
		if passed:
			var txt_res: MediaLoadResult = loader.load_item(pdf_src, "page:1", false, false)
			if not txt_res.ok or txt_res.kind != "text":
				printerr("  Alternância explícita para texto falhou: ok=%s kind=%s" % [str(txt_res.ok), txt_res.kind])
				passed = false

		# Carrega páginas adicionais em modo imagem para validar teto de cache <= 3
		if passed:
			for page_num: int in [2, 3, 4]:
				var page_res: MediaLoadResult = loader.load_item(pdf_src, "page:%d" % page_num, true)
				if not page_res.ok or page_res.kind != "image" or page_res.image == null:
					printerr("  Renderização sob demanda falhou em page:%d (%s)" % [page_num, page_res.error_code])
					passed = false
					break
				if loader.get_cache_size() > OnDemandMediaLoader.MAX_CACHE_ENTRIES:
					printerr("  Cache excedeu o limite %d: %d" % [OnDemandMediaLoader.MAX_CACHE_ENTRIES, loader.get_cache_size()])
					passed = false
					break

		loader.clear_cache()
		if passed and loader.get_cache_size() != 0:
			printerr("  clear_cache() deveria zerar o cache após renderização PDF.")
			passed = false

	# Confirma que nenhum PNG ou JSON temporário sobrou em user://
	var user_dir: DirAccess = DirAccess.open("user://")
	if user_dir != null and user_dir.list_dir_begin() == OK:
		while true:
			var entry: String = user_dir.get_next()
			if entry.is_empty():
				break
			if (entry.begins_with("tmp_pdf_page_") and entry.ends_with(".png")) or (entry.begins_with("sidecar_tmp_") and entry.ends_with(".json")):
				printerr("  Arquivo temporário não foi removido em user://: %s" % entry)
				passed = false
				break
		user_dir.list_dir_end()

	if not _remove_file(TMP_BLANK_PDF_PATH):
		printerr("  Falha ao remover %s" % TMP_BLANK_PDF_PATH)
		passed = false

	return passed


func test_daemon_warm_latency_rgba_and_shutdown() -> bool:
	var pdf_path: String = "user://test_lote20_daemon.pdf"
	var py_code: String = (
		"import sys; from pypdf import PdfWriter; "
		+ "w = PdfWriter(); "
		+ "w.add_blank_page(width=595, height=842); "
		+ "w.add_blank_page(width=595, height=842); "
		+ "f = open(sys.argv[1], 'wb'); w.write(f); f.close()"
	)
	if not _run_python_helper(py_code, pdf_path):
		return false

	var passed: bool = true
	# Aquecimento (inicia daemon se não estiver rodando).
	var warm_1: Dictionary = SidecarRunner.read_pdf_page(pdf_path, 1, true, 384)
	if not bool(warm_1.get("ok", false)) or str(warm_1.get("kind", "")) != "image":
		printerr("  Falha no 1º read_pdf_page via daemon: %s" % str(warm_1))
		passed = false
	elif not SidecarRunner.is_daemon_running():
		printerr("  Daemon deveria estar ativo após read_pdf_page.")
		passed = false

	if passed:
		var img1: Image = warm_1.get("image", null) as Image
		if img1 == null or img1.get_format() != Image.FORMAT_RGBA8:
			printerr("  Imagem retornada deveria ser FORMAT_RGBA8.")
			passed = false
		elif maxi(img1.get_width(), img1.get_height()) > 384:
			printerr("  Imagem excedeu max_side 384: %dx%d" % [img1.get_width(), img1.get_height()])
			passed = false

	if passed:
		var t0: int = Time.get_ticks_usec()
		var warm_2: Dictionary = SidecarRunner.read_pdf_page(pdf_path, 2, true, 384)
		var elapsed_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		if not bool(warm_2.get("ok", false)) or str(warm_2.get("kind", "")) != "image":
			printerr("  Falha no 2º read_pdf_page quente: %s" % str(warm_2))
			passed = false
		elif elapsed_ms >= 150.0:
			printerr("  2º read_pdf_page quente excedeu 150 ms: %.2f ms" % elapsed_ms)
			passed = false

		var t1: int = Time.get_ticks_usec()
		var read_warm: Dictionary = SidecarRunner.read(pdf_path, "page:1")
		var read_ms: float = float(Time.get_ticks_usec() - t1) / 1000.0
		if passed and not bool(read_warm.get("ok", false)):
			printerr("  read quente falhou via daemon: %s" % str(read_warm))
			passed = false
		elif passed and read_ms >= 150.0:
			printerr("  read quente excedeu 150 ms: %.2f ms" % read_ms)
			passed = false

	SidecarRunner.shutdown_daemon()
	if passed and SidecarRunner.is_daemon_running():
		printerr("  Daemon deveria estar encerrado após shutdown_daemon().")
		passed = false

	if not _remove_file(pdf_path):
		printerr("  Falha ao remover %s (possível handle preso!)" % pdf_path)
		passed = false

	return passed


func test_standalone_resolution_and_cleanup_stale_temps() -> bool:
	var fake_root: String = ProjectSettings.globalize_path("user://test_lote20_fake_exe")
	var runtime_dir: String = fake_root.path_join("sidecar_runtime")
	var script_dir: String = fake_root.path_join("sidecar")
	if DirAccess.make_dir_recursive_absolute(runtime_dir) != OK or DirAccess.make_dir_recursive_absolute(script_dir) != OK:
		printerr("  Falha ao criar diretórios falsos standalone.")
		return false

	var fake_py: String = runtime_dir.path_join("python.exe")
	var fake_script: String = script_dir.path_join("extract_doc.py")
	var f_py: FileAccess = FileAccess.open(fake_py, FileAccess.WRITE)
	var f_sc: FileAccess = FileAccess.open(fake_script, FileAccess.WRITE)
	if f_py == null or f_sc == null:
		printerr("  Falha ao gravar arquivos falsos standalone.")
		return false
	f_py.store_string("stub")
	f_py.close()
	f_sc.store_string("# stub")
	f_sc.close()

	var passed: bool = true
	var resolved_py: String = SidecarRunner.resolve_python_executable_for_env("", true, fake_root)
	var resolved_sc: String = SidecarRunner.resolve_sidecar_script_path(true, fake_root)
	if AdapterUtils.normalize_path_key(resolved_py) != AdapterUtils.normalize_path_key(fake_py):
		printerr("  Resolução standalone de python.exe falhou: '%s'" % resolved_py)
		passed = false
	if AdapterUtils.normalize_path_key(resolved_sc) != AdapterUtils.normalize_path_key(fake_script):
		printerr("  Resolução standalone de extract_doc.py falhou: '%s'" % resolved_sc)
		passed = false

	# Testa cleanup_stale_temp_files()
	var stale_paths: Array[String] = [
		"user://sidecar_tmp_lote20_stale.json",
		"user://sidecar_batch_in_lote20_stale.json",
		"user://sidecar_daemon_lote20_stale.json",
		"user://tmp_pdf_page_lote20_stale.png",
	]
	for sp: String in stale_paths:
		var sf: FileAccess = FileAccess.open(sp, FileAccess.WRITE)
		if sf != null:
			sf.store_string("{}")
			sf.close()
	var cleaned: int = SidecarRunner.cleanup_stale_temp_files()
	if cleaned < stale_paths.size():
		printerr("  cleanup_stale_temp_files removeu apenas %d (esperado >= %d)" % [cleaned, stale_paths.size()])
		passed = false
	for sp: String in stale_paths:
		if FileAccess.file_exists(sp):
			printerr("  Arquivo residual não removido: %s" % sp)
			passed = false

	DirAccess.remove_absolute(fake_py)
	DirAccess.remove_absolute(fake_script)
	DirAccess.remove_absolute(runtime_dir)
	DirAccess.remove_absolute(script_dir)
	DirAccess.remove_absolute(fake_root)
	return passed