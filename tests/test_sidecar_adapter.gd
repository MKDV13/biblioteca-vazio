class_name TestSidecarAdapter
extends RefCounted

const TMP_DOCX_PATH: String = "user://test_lote4_sample.docx"
const TMP_XLSX_PATH: String = "user://test_lote4_workbook.xlsx"
const TMP_LEGACY_DOC_PATH: String = "user://test_lote4_legacy.doc"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_import_docx_via_sidecar_and_idempotency", "callable": Callable(self, "test_import_docx_via_sidecar_and_idempotency")},
		{"name": "test_on_demand_read_xlsx_and_cache_cap", "callable": Callable(self, "test_on_demand_read_xlsx_and_cache_cap")},
		{"name": "test_rejects_legacy_doc_format", "callable": Callable(self, "test_rejects_legacy_doc_format")},
		{"name": "test_missing_python_and_missing_file_fail_cleanly", "callable": Callable(self, "test_missing_python_and_missing_file_fail_cleanly")},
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