class_name TestMediaLoader
extends RefCounted

const TMP_TEXT_PATH: String = "user://test_lote2_page.txt"
const TMP_CSV_PATH: String = "user://test_lote2_sample.csv"
const TMP_FOLDER_PATH: String = "user://test_lote3_media_folder"
const TMP_ZIP_PATH: String = "user://test_lote3_media.zip"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_missing_path_returns_explicit_missing", "callable": Callable(self, "test_missing_path_returns_explicit_missing")},
		{"name": "test_csv_returns_missing_or_unsupported", "callable": Callable(self, "test_csv_returns_missing_or_unsupported")},
		{"name": "test_loads_temporary_txt_file", "callable": Callable(self, "test_loads_temporary_txt_file")},
		{"name": "test_cache_cap_and_clear", "callable": Callable(self, "test_cache_cap_and_clear")},
		{"name": "test_file_locator_in_temp_folder", "callable": Callable(self, "test_file_locator_in_temp_folder")},
		{"name": "test_zip_and_zip_row_locators", "callable": Callable(self, "test_zip_and_zip_row_locators")},
		{"name": "test_blocks_path_traversal_in_file_locator", "callable": Callable(self, "test_blocks_path_traversal_in_file_locator")},
	]


func _write_temp_file(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return true


func _remove_temp_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK and not FileAccess.file_exists(path)


func _remove_temp_dir(path: String) -> bool:
	var abs_path: String = ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(abs_path):
		return true
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK and not DirAccess.dir_exists_absolute(abs_path)


func test_missing_path_returns_explicit_missing() -> bool:
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var missing_source: SourceRecord = SourceRecord.new(
		"src_caderno_2017_01",
		"Caderno 2017",
		"notebook_scan",
		2017,
		"2017-08-14",
		"res://data/sample_sources/caderno_2017",
		48,
		"page"
	)
	var res: MediaLoadResult = loader.load_item(missing_source, "page:12")
	if res.ok:
		printerr("  Esperado ok == false para caminho inexistente.")
		return false
	if res.kind != "missing" or res.error_code.is_empty():
		printerr("  Esperado kind='missing' com error_code, obtido kind='%s' code='%s'" % [res.kind, res.error_code])
		return false
	return true


func test_csv_returns_missing_or_unsupported() -> bool:
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var sample_csv_source: SourceRecord = SourceRecord.new(
		"src_notion_sonhos_2025",
		"Sonhos Notion",
		"notion_table",
		2025,
		"2025-11-03",
		"res://data/sample_sources/notion_sonhos/sonhos.csv",
		124,
		"row"
	)
	var sample_res: MediaLoadResult = loader.load_item(sample_csv_source, "row:dream_042")
	if sample_res.ok or (sample_res.kind != "missing" and sample_res.kind != "unsupported"):
		printerr("  Retorno inesperado para CSV ausente: ok=%s kind=%s" % [str(sample_res.ok), sample_res.kind])
		return false

	var passed: bool = true
	if not _write_temp_file(TMP_CSV_PATH, "id,titulo\ndream_042,Hangar\n"):
		printerr("  Falha ao criar CSV temporário.")
		return false

	var existing_csv_source: SourceRecord = SourceRecord.new(
		"src_tmp_csv",
		"CSV Temporário",
		"csv_table",
		2026,
		"2026-12-22",
		TMP_CSV_PATH,
		1,
		"row"
	)
	# Locator que NÃO é row: permanece unsupported em CSV existente
	var non_row_res: MediaLoadResult = loader.load_item(existing_csv_source, "page:1")
	if non_row_res.ok or non_row_res.kind != "unsupported" or non_row_res.error_code != "UNSUPPORTED_FORMAT":
		printerr("  Esperado unsupported/UNSUPPORTED_FORMAT para CSV sem locator row:, obtido kind='%s' code='%s'" % [non_row_res.kind, non_row_res.error_code])
		passed = false

	# Locator row: carrega a linha sob demanda como texto legível
	var row_res: MediaLoadResult = loader.load_item(existing_csv_source, "row:dream_042")
	if not row_res.ok or row_res.kind != "text" or not row_res.text_content.contains("Hangar"):
		printerr("  Esperado texto contendo 'Hangar' para row:dream_042, obtido ok=%s kind=%s" % [str(row_res.ok), row_res.kind])
		passed = false

	if not _remove_temp_file(TMP_CSV_PATH):
		printerr("  Falha ao limpar %s" % TMP_CSV_PATH)
		passed = false

	return passed


func test_loads_temporary_txt_file() -> bool:
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var expected_text: String = "Página 12 — estudo de ombro mecânico."
	if not _write_temp_file(TMP_TEXT_PATH, expected_text):
		printerr("  Falha ao gravar arquivo .txt temporário.")
		return false

	var passed: bool = true
	var txt_source: SourceRecord = SourceRecord.new(
		"src_tmp_txt",
		"Nota Temporária",
		"text_note",
		2026,
		"2026-12-22",
		TMP_TEXT_PATH,
		1,
		"page"
	)
	var res: MediaLoadResult = loader.load_item(txt_source, "page:1")
	if not res.ok or res.kind != "text" or res.text_content != expected_text:
		printerr("  Falha ao ler .txt temporário: ok=%s kind=%s" % [str(res.ok), res.kind])
		passed = false

	if not _remove_temp_file(TMP_TEXT_PATH):
		printerr("  Falha ao limpar %s" % TMP_TEXT_PATH)
		passed = false

	return passed


func test_cache_cap_and_clear() -> bool:
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var temp_paths: Array[String] = []
	var passed: bool = true

	for idx: int in range(5):
		var path: String = "user://test_lote2_cache_%d.txt" % idx
		temp_paths.append(path)
		if not _write_temp_file(path, "Conteúdo %d" % idx):
			printerr("  Falha ao criar arquivo temporário %s" % path)
			passed = false
			break

	if passed:
		for idx: int in range(temp_paths.size()):
			var src: SourceRecord = SourceRecord.new(
				"src_cache_%d" % idx,
				"Cache %d" % idx,
				"text_note",
				2026,
				"2026-12-22",
				temp_paths[idx],
				1,
				"page"
			)
			var res: MediaLoadResult = loader.load_item(src, "page:1")
			if not res.ok:
				printerr("  Falha ao carregar item de cache %d" % idx)
				passed = false
				break
			if loader.get_cache_size() > OnDemandMediaLoader.MAX_CACHE_ENTRIES:
				printerr("  Cache excedeu o teto de %d: %d" % [OnDemandMediaLoader.MAX_CACHE_ENTRIES, loader.get_cache_size()])
				passed = false
				break

	if passed and loader.get_cache_size() != OnDemandMediaLoader.MAX_CACHE_ENTRIES:
		printerr("  Esperado cache cheio em %d, obtido %d" % [OnDemandMediaLoader.MAX_CACHE_ENTRIES, loader.get_cache_size()])
		passed = false

	loader.clear_cache()
	if passed and loader.get_cache_size() != 0:
		printerr("  clear_cache() deveria zerar o cache, obtido %d" % loader.get_cache_size())
		passed = false

	for path: String in temp_paths:
		if not _remove_temp_file(path):
			printerr("  Falha ao limpar %s" % path)
			passed = false

	return passed


func test_file_locator_in_temp_folder() -> bool:
	var abs_dir: String = ProjectSettings.globalize_path(TMP_FOLDER_PATH)
	if DirAccess.make_dir_recursive_absolute(abs_dir) != OK:
		printerr("  Falha ao criar pasta temporária de mídia.")
		return false

	var file_path: String = TMP_FOLDER_PATH + "/anotacao.txt"
	var expected: String = "Conteúdo carregado via file:anotacao.txt"
	var passed: bool = true

	if not _write_temp_file(file_path, expected):
		printerr("  Falha ao criar arquivo na pasta temporária.")
		passed = false

	if passed:
		var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
		var folder_src: SourceRecord = SourceRecord.new(
			"src_tmp_folder",
			"Pasta Mídia",
			"image_folder",
			2026,
			"2026-12-22",
			TMP_FOLDER_PATH,
			1,
			"file"
		)
		var res: MediaLoadResult = loader.load_item(folder_src, "file:anotacao.txt")
		if not res.ok or res.kind != "text" or res.text_content != expected:
			printerr("  Leitura de file:anotacao.txt falhou: ok=%s kind=%s code=%s" % [str(res.ok), res.kind, res.error_code])
			passed = false

	if not (_remove_temp_file(file_path) and _remove_temp_dir(TMP_FOLDER_PATH)):
		printerr("  Falha ao limpar pasta temporária de mídia.")
		passed = false

	return passed


func test_zip_and_zip_row_locators() -> bool:
	var packer: ZIPPacker = ZIPPacker.new()
	if packer.open(TMP_ZIP_PATH) != OK:
		printerr("  Falha ao criar ZIP temporário de mídia.")
		return false

	packer.start_file("Notes/diario.md")
	packer.write_file("# Diário no ZIP\nTexto interno.".to_utf8_buffer())
	packer.close_file()

	packer.start_file("Tables/sonhos.csv")
	packer.write_file("id,Titulo,Local\ns07,Biblioteca Submersa,Vazio\n".to_utf8_buffer())
	packer.close_file()
	packer.close()

	var passed: bool = true
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var zip_src: SourceRecord = SourceRecord.new(
		"src_tmp_zip",
		"ZIP Mídia",
		"notion_zip",
		2026,
		"2026-12-22",
		TMP_ZIP_PATH,
		2,
		"zip"
	)

	var md_res: MediaLoadResult = loader.load_item(zip_src, "zip:Notes/diario.md")
	if not md_res.ok or md_res.kind != "text" or not md_res.text_content.contains("Texto interno."):
		printerr("  Falha em zip:Notes/diario.md: ok=%s code=%s" % [str(md_res.ok), md_res.error_code])
		passed = false

	var row_res: MediaLoadResult = loader.load_item(zip_src, "zip_row:Tables/sonhos.csv:s07")
	if not row_res.ok or row_res.kind != "text" or not row_res.text_content.contains("Biblioteca Submersa"):
		printerr("  Falha em zip_row:Tables/sonhos.csv:s07: ok=%s code=%s" % [str(row_res.ok), row_res.error_code])
		passed = false

	if not _remove_temp_file(TMP_ZIP_PATH):
		printerr("  Falha ao remover ZIP temporário de mídia.")
		passed = false

	return passed


func test_blocks_path_traversal_in_file_locator() -> bool:
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var folder_src: SourceRecord = SourceRecord.new(
		"src_traversal",
		"Pasta Teste",
		"image_folder",
		2026,
		"2026-12-22",
		TMP_FOLDER_PATH,
		1,
		"file"
	)
	var res: MediaLoadResult = loader.load_item(folder_src, "file:../segredo.txt")
	if res.ok or res.error_code != "INVALID_LOCATOR_PATH":
		printerr("  Path traversal deveria ser bloqueado com INVALID_LOCATOR_PATH, obteve ok=%s code=%s" % [str(res.ok), res.error_code])
		return false
	return true