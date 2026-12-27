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
		{"name": "test_bug21_txt_size_bom_sheet_hash_and_zip_row_colon", "callable": Callable(self, "test_bug21_txt_size_bom_sheet_hash_and_zip_row_colon")},
		{"name": "test_bug26_bug33_and_zip_reader_cache_cap", "callable": Callable(self, "test_bug26_bug33_and_zip_reader_cache_cap")},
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
		"res://data/sample_sources/_missing_test_caderno",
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
		"res://data/sample_sources/_missing_test_notion/sonhos.csv",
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

	loader.clear_cache()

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


func test_bug21_txt_size_bom_sheet_hash_and_zip_row_colon() -> bool:
	var passed: bool = true
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()

	# 1. BOM UTF-8 removido em .txt
	var bom_path: String = "user://test_lote20_bom.txt"
	if not _write_temp_file(bom_path, "\uFEFFTexto sem BOM"):
		return false
	var bom_src: SourceRecord = SourceRecord.new("src_bom", "BOM", "text_note", 2026, "2026-12-25", bom_path, 1, "page")
	var bom_res: MediaLoadResult = loader.load_item(bom_src, "page:1")
	if not bom_res.ok or bom_res.text_content != "Texto sem BOM":
		printerr("  BOM não foi removido em .txt: '%s'" % bom_res.text_content)
		passed = false
	_remove_temp_file(bom_path)

	# 2. .txt > 4 MB rejeitado com FILE_TOO_LARGE
	var big_path: String = "user://test_lote20_big.txt"
	var big_file: FileAccess = FileAccess.open(big_path, FileAccess.WRITE)
	if big_file == null:
		return false
	var chunk: PackedByteArray = PackedByteArray()
	chunk.resize(1024 * 1024)
	chunk.fill(65)
	for _i: int in range(5):
		big_file.store_buffer(chunk)
	big_file.close()
	var big_src: SourceRecord = SourceRecord.new("src_big", "Grande", "text_note", 2026, "2026-12-25", big_path, 1, "page")
	var big_res: MediaLoadResult = loader.load_item(big_src, "page:1")
	if big_res.ok or big_res.error_code != "FILE_TOO_LARGE":
		printerr("  .txt > 4 MB deveria retornar FILE_TOO_LARGE, obteve ok=%s code=%s" % [str(big_res.ok), big_res.error_code])
		passed = false
	_remove_temp_file(big_path)

	# 3. Parsing de aba Excel com '#' e espaços preservados
	var parsed_sheet: Dictionary = loader._parse_file_locator("file:planilha.xlsx#sheet=Resumo #1 ")
	if str(parsed_sheet.get("rel_path", "")) != "planilha.xlsx" or str(parsed_sheet.get("sub_locator", "")) != "sheet:Resumo #1 ":
		printerr("  _parse_file_locator quebrou aba com '#' ou espaço: %s" % str(parsed_sheet))
		passed = false

	# 4. zip_row: com ':' dentro do row_key
	var zip_colon_path: String = "user://test_lote20_colon.zip"
	var packer: ZIPPacker = ZIPPacker.new()
	if packer.open(zip_colon_path) != OK:
		return false
	packer.start_file("Tables/eventos.csv")
	packer.write_file("id,Titulo\ntime:12:30,Reunião do Vazio\n".to_utf8_buffer())
	packer.close_file()
	packer.close()

	var colon_src: SourceRecord = SourceRecord.new("src_colon_zip", "ZIP Colon", "notion_zip", 2026, "2026-12-25", zip_colon_path, 1, "zip")
	var colon_res: MediaLoadResult = loader.load_item(colon_src, "zip_row:Tables/eventos.csv:time:12:30")
	if not colon_res.ok or not colon_res.text_content.contains("Reunião do Vazio"):
		printerr("  zip_row: com ':' no row_key falhou: ok=%s code=%s msg=%s" % [str(colon_res.ok), colon_res.error_code, colon_res.error_message])
		passed = false

	loader.clear_cache()
	if not _remove_temp_file(zip_colon_path):
		printerr("  Falha ao remover %s" % zip_colon_path)
		passed = false

	return passed


func test_bug26_bug33_and_zip_reader_cache_cap() -> bool:
	var passed: bool = true

	# BUG-26: predicado centralizado
	for st: String in ["pdf_doc", "docx_doc", "xlsx_workbook", "pptx_deck"]:
		if not OnDemandMediaLoader.is_sidecar_source_type(st):
			printerr("  is_sidecar_source_type deveria ser true para '%s'" % st)
			passed = false
	for st_non: String in ["image_folder", "text_note", "csv_table", "notion_zip"]:
		if OnDemandMediaLoader.is_sidecar_source_type(st_non):
			printerr("  is_sidecar_source_type deveria ser false para '%s'" % st_non)
			passed = false

	# BUG-33: peek_cached() não muta LRU nem faz I/O
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var t_paths: Array[String] = []
	var t_srcs: Array[SourceRecord] = []
	for i: int in range(4):
		var p: String = "user://test_lote20_peek_%d.txt" % i
		t_paths.append(p)
		if not _write_temp_file(p, "Conteúdo %d" % i):
			return false
		t_srcs.append(SourceRecord.new("src_pk_%d" % i, "PK %d" % i, "text_note", 2026, "2026-12-25", p, 1, "page"))

	# Antes de carregar, peek_cached deve retornar null sem I/O
	if loader.peek_cached(t_srcs[0], "page:1") != null or loader.get_cache_size() != 0:
		printerr("  peek_cached deveria retornar null sem carregar.")
		passed = false

	# Preenche cache com [0, 1, 2]; peek em 0 não pode tocar LRU; ao carregar 3, 0 deve ser evictado!
	loader.load_item(t_srcs[0], "page:1")
	loader.load_item(t_srcs[1], "page:1")
	loader.load_item(t_srcs[2], "page:1")
	var peeked_0: MediaLoadResult = loader.peek_cached(t_srcs[0], "page:1")
	if peeked_0 == null or peeked_0.text_content != "Conteúdo 0":
		printerr("  peek_cached deveria encontrar item 0.")
		passed = false
	loader.load_item(t_srcs[3], "page:1")
	if loader.peek_cached(t_srcs[0], "page:1") != null:
		printerr("  peek_cached não deveria ter promovido item 0 na LRU.")
		passed = false

	# OPT-17: cache de até 2 ZIPReader abertos e fechamento em clear_cache()
	var zip_paths: Array[String] = []
	for zi: int in range(3):
		var zp: String = "user://test_lote20_zipcap_%d.zip" % zi
		zip_paths.append(zp)
		var packer: ZIPPacker = ZIPPacker.new()
		if packer.open(zp) != OK:
			return false
		packer.start_file("nota.md")
		packer.write_file(("Nota ZIP %d" % zi).to_utf8_buffer())
		packer.close_file()
		packer.close()
		var zsrc: SourceRecord = SourceRecord.new("src_zc_%d" % zi, "ZC %d" % zi, "notion_zip", 2026, "2026-12-25", zp, 1, "zip")
		var zres: MediaLoadResult = loader.load_item(zsrc, "zip:nota.md")
		if not zres.ok:
			printerr("  Falha ao ler ZIP %d" % zi)
			passed = false
		if loader.get_open_zip_count() > OnDemandMediaLoader.MAX_OPEN_ZIPS:
			printerr("  ZIPReaders abertos excedeu %d: %d" % [OnDemandMediaLoader.MAX_OPEN_ZIPS, loader.get_open_zip_count()])
			passed = false

	loader.clear_cache()
	if loader.get_open_zip_count() != 0:
		printerr("  clear_cache() deveria fechar todos os ZIPReaders, restantes: %d" % loader.get_open_zip_count())
		passed = false

	for p: String in t_paths:
		_remove_temp_file(p)
	for zp: String in zip_paths:
		if not _remove_temp_file(zp):
			printerr("  Falha ao remover ZIP %s (handle preso?)" % zp)
			passed = false

	return passed