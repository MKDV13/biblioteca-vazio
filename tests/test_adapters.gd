class_name TestAdapters
extends RefCounted

const TMP_FOLDER_PATH: String = "user://test_lote3_folder"
const TMP_CSV_COMMA_PATH: String = "user://test_lote3_comma.csv"
const TMP_CSV_SEMI_PATH: String = "user://test_lote3_semi.csv"
const TMP_MD_PATH: String = "user://test_lote3_note.md"
const TMP_JSON_VALID_PATH: String = "user://test_lote3_valid.json"
const TMP_JSON_INVALID_PATH: String = "user://test_lote3_invalid.json"
const TMP_JSON_POSTITS_PATH: String = "user://test_lote19_postits_merge.json"
const TMP_ZIP_PATH: String = "user://test_lote3_notion.zip"
const TMP_ZIP_BROKEN_PATH: String = "user://test_lote3_broken.zip"
const TMP_LEGACY_DOC_PATH: String = "user://test_lote3_legacy.doc"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_folder_adapter_and_idempotency", "callable": Callable(self, "test_folder_adapter_and_idempotency")},
		{"name": "test_csv_adapter_comma_and_semicolon", "callable": Callable(self, "test_csv_adapter_comma_and_semicolon")},
		{"name": "test_markdown_adapter_properties_and_tags", "callable": Callable(self, "test_markdown_adapter_properties_and_tags")},
		{"name": "test_catalog_json_merge_and_reject_invalid", "callable": Callable(self, "test_catalog_json_merge_and_reject_invalid")},
		{"name": "test_catalog_json_merge_preserves_postits_and_idempotent", "callable": Callable(self, "test_catalog_json_merge_preserves_postits_and_idempotent")},
		{"name": "test_windows_unc_and_case_insensitive_paths", "callable": Callable(self, "test_windows_unc_and_case_insensitive_paths")},
		{"name": "test_csv_escaped_quotes_in_header_and_multiline", "callable": Callable(self, "test_csv_escaped_quotes_in_header_and_multiline")},
		{"name": "test_notion_zip_adapter_via_zippacker", "callable": Callable(self, "test_notion_zip_adapter_via_zippacker")},
		{"name": "test_catalog_importer_rejects_legacy_doc", "callable": Callable(self, "test_catalog_importer_rejects_legacy_doc")},
	]


func _load_sample() -> CatalogSnapshot:
	var repo: CatalogRepository = CatalogRepository.new()
	var res: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not res.ok:
		return null
	return res.snapshot


func _write_text(path: String, content: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(content)
	file.close()
	return true


func _remove_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK and not FileAccess.file_exists(path)


func _remove_dir_empty(path: String) -> bool:
	var abs_path: String = ProjectSettings.globalize_path(path)
	if not DirAccess.dir_exists_absolute(abs_path):
		return true
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK and not DirAccess.dir_exists_absolute(abs_path)


func test_folder_adapter_and_idempotency() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var abs_dir: String = ProjectSettings.globalize_path(TMP_FOLDER_PATH)
	if DirAccess.make_dir_recursive_absolute(abs_dir) != OK:
		printerr("  Falha ao criar pasta temporária: %s" % TMP_FOLDER_PATH)
		return false

	var file_a: String = TMP_FOLDER_PATH + "/01_esboco.txt"
	var file_b: String = TMP_FOLDER_PATH + "/02_nota.md"
	var passed: bool = true

	if not _write_text(file_a, "Esboço A") or not _write_text(file_b, "# Nota B\nConteúdo"):
		printerr("  Falha ao gravar arquivos na pasta temporária.")
		passed = false

	if passed:
		var first: ImportResult = FolderMediaAdapter.import_folder(snapshot, TMP_FOLDER_PATH, "Pasta Lote 3", "#4A6B5D")
		if not first.ok or first.snapshot == null:
			printerr("  Primeira importação falhou: %s (%s)" % [first.error_code, first.error_message])
			passed = false
		elif first.added_sources != 1 or first.added_anchors != 2 or first.skipped_items != 0:
			printerr("  Contadores inesperados na 1ª importação: src=%d anc=%d skip=%d" % [first.added_sources, first.added_anchors, first.skipped_items])
			passed = false
		else:
			var imported_src: SourceRecord = AdapterUtils.find_source_by_path(first.snapshot, TMP_FOLDER_PATH)
			if imported_src == null or imported_src.locator_kind != "file":
				printerr("  SourceRecord da pasta não encontrado ou locator_kind incorreto.")
				passed = false
			elif not AdapterUtils.has_anchor_locator(first.snapshot, imported_src.id, "file:01_esboco.txt"):
				printerr("  Locator file:01_esboco.txt ausente.")
				passed = false
			else:
				var second: ImportResult = FolderMediaAdapter.import_folder(first.snapshot, TMP_FOLDER_PATH)
				if not second.ok or second.added_sources != 0 or second.added_anchors != 0 or second.skipped_items != 2:
					printerr("  Idempotência falhou na 2ª importação: src=%d anc=%d skip=%d" % [second.added_sources, second.added_anchors, second.skipped_items])
					passed = false

	var clean_a: bool = _remove_file(file_a)
	var clean_b: bool = _remove_file(file_b)
	var clean_dir: bool = _remove_dir_empty(TMP_FOLDER_PATH)
	if not (clean_a and clean_b and clean_dir):
		printerr("  Falha na limpeza da pasta temporária.")
		passed = false

	return passed


func test_csv_adapter_comma_and_semicolon() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var csv_comma: String = "\uFEFFid,Título,Data,Tags,Nota,Lucidez\n"
	csv_comma += "d01,\"Torre, chuva e metal\",2026-01-10,\"#Mecha, chuva\",\"Escala imensa, silêncio\",3\n"
	# Campo entre aspas com ';' interno para validar delimitador ';'
	var csv_semi: String = "Nome;Data;Etiquetas;Resumo;Local\n"
	csv_semi += "Ponte quebrada;2026-02-14;\"#Arquitetura; neblina\";\"Vento frio, névoa\";Vazio\n"

	var passed: bool = true
	if not _write_text(TMP_CSV_COMMA_PATH, csv_comma) or not _write_text(TMP_CSV_SEMI_PATH, csv_semi):
		printerr("  Falha ao criar CSVs temporários.")
		passed = false

	if passed:
		var res_comma: ImportResult = TextCsvAdapter.import_csv_file(snapshot, TMP_CSV_COMMA_PATH)
		if not res_comma.ok or res_comma.added_sources != 1 or res_comma.added_anchors != 1:
			printerr("  Importação CSV vírgula falhou: %s" % res_comma.error_message)
			passed = false
		else:
			var added: AnchorRecord = res_comma.snapshot.anchors[res_comma.snapshot.anchors.size() - 1]
			var expected_tags: Array[String] = ["mecha", "chuva"]
			if added.locator != "row:d01" or added.title != "Torre, chuva e metal":
				printerr("  Campos CSV vírgula incorretos: loc=%s title=%s" % [added.locator, added.title])
				passed = false
			elif added.tags != expected_tags or str(added.meta.get("Lucidez", "")) != "3":
				printerr("  Tags ou meta CSV vírgula incorretos: tags=%s meta=%s" % [str(added.tags), str(added.meta)])
				passed = false
			else:
				var res_semi: ImportResult = TextCsvAdapter.import_csv_file(res_comma.snapshot, TMP_CSV_SEMI_PATH)
				if not res_semi.ok or res_semi.added_sources != 1 or res_semi.added_anchors != 1:
					printerr("  Importação CSV ponto-e-vírgula falhou: %s" % res_semi.error_message)
					passed = false
				else:
					var semi_anc: AnchorRecord = res_semi.snapshot.anchors[res_semi.snapshot.anchors.size() - 1]
					var expected_semi_tags: Array[String] = ["arquitetura", "neblina"]
					if semi_anc.locator != "row:1" or semi_anc.tags != expected_semi_tags or str(semi_anc.meta.get("Local", "")) != "Vazio":
						printerr("  Campos CSV ponto-e-vírgula incorretos: loc=%s tags=%s meta=%s" % [semi_anc.locator, str(semi_anc.tags), str(semi_anc.meta)])
						passed = false

	if not (_remove_file(TMP_CSV_COMMA_PATH) and _remove_file(TMP_CSV_SEMI_PATH)):
		printerr("  Falha ao remover CSVs temporários.")
		passed = false

	return passed


func test_markdown_adapter_properties_and_tags() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var md_content: String = "# Estudo de Armadura\n"
	md_content += "Data: 2026-03-01\n"
	md_content += "Tags: #Mecha, grafite, #Estudo\n"
	md_content += "Tecnica: nanquim\n"
	md_content += "\nCorpo da anotação em markdown.\n"

	var passed: bool = true
	if not _write_text(TMP_MD_PATH, md_content):
		printerr("  Falha ao gravar .md temporário.")
		passed = false

	if passed:
		var res: ImportResult = TextCsvAdapter.import_text_file(snapshot, TMP_MD_PATH)
		if not res.ok or res.added_sources != 1 or res.added_anchors != 1:
			printerr("  Importação .md falhou: %s" % res.error_message)
			passed = false
		else:
			var anc: AnchorRecord = res.snapshot.anchors[res.snapshot.anchors.size() - 1]
			var expected_tags: Array[String] = ["mecha", "grafite", "estudo"]
			if anc.locator != "file:test_lote3_note.md" or anc.date != "2026-03-01":
				printerr("  Locator ou data do .md incorretos: %s / %s" % [anc.locator, anc.date])
				passed = false
			elif anc.tags != expected_tags or str(anc.meta.get("Tecnica", "")) != "nanquim":
				printerr("  Tags ou meta do .md incorretos: %s / %s" % [str(anc.tags), str(anc.meta)])
				passed = false

	if not _remove_file(TMP_MD_PATH):
		printerr("  Falha ao remover .md temporário.")
		passed = false

	return passed


func test_catalog_json_merge_and_reject_invalid() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var valid_json: String = """
	{
		"schema_version": "1.0.0",
		"library_id": "extra-lib",
		"updated_at": "2026-12-22T00:00:00Z",
		"sources": [
			{
				"id": "src_extra_01",
				"title": "Caderno Extra 2026",
				"type": "notebook_scan",
				"year": 2026,
				"date": "2026-04-01",
				"path": "user://fake_extra_2026",
				"item_count": 10,
				"locator_kind": "page",
				"dominant_color": "#5B3E66",
				"description": "Fonte externa para merge"
			}
		],
		"anchors": [
			{
				"id": "anc_extra_01",
				"source_id": "src_extra_01",
				"locator": "page:3",
				"title": "Chassi leve",
				"date": "2026-04-02",
				"note": "Teste merge JSON",
				"tags": ["#Mecha", "extra"],
				"meta": {"peso": "leve"}
			}
		]
	}
	"""
	var invalid_json: String = "{ quebrado"

	var passed: bool = true
	if not _write_text(TMP_JSON_VALID_PATH, valid_json) or not _write_text(TMP_JSON_INVALID_PATH, invalid_json):
		printerr("  Falha ao gravar JSONs temporários.")
		passed = false

	if passed:
		var ok_merge: ImportResult = TextCsvAdapter.import_catalog_json(snapshot, TMP_JSON_VALID_PATH)
		if not ok_merge.ok or ok_merge.added_sources != 1 or ok_merge.added_anchors != 1:
			printerr("  Merge JSON válido falhou: %s" % ok_merge.error_message)
			passed = false
		else:
			var repeat_merge: ImportResult = TextCsvAdapter.import_catalog_json(ok_merge.snapshot, TMP_JSON_VALID_PATH)
			if not repeat_merge.ok or repeat_merge.added_sources != 0 or repeat_merge.added_anchors != 0 or repeat_merge.skipped_items < 2:
				printerr("  Reimportação JSON não foi idempotente.")
				passed = false

		var bad_merge: ImportResult = TextCsvAdapter.import_catalog_json(snapshot, TMP_JSON_INVALID_PATH)
		if bad_merge.ok or bad_merge.error_code != "INVALID_JSON":
			printerr("  JSON inválido deveria falhar com INVALID_JSON, obteve ok=%s code=%s" % [str(bad_merge.ok), bad_merge.error_code])
			passed = false

	if not (_remove_file(TMP_JSON_VALID_PATH) and _remove_file(TMP_JSON_INVALID_PATH)):
		printerr("  Falha ao remover JSONs temporários.")
		passed = false

	return passed


func test_notion_zip_adapter_via_zippacker() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var passed: bool = true
	var packer: ZIPPacker = ZIPPacker.new()
	if packer.open(TMP_ZIP_PATH) != OK:
		printerr("  Falha ao criar ZIPPacker em %s" % TMP_ZIP_PATH)
		return false

	var csv_entry: String = "Export/Sonhos a1b2c3d4e5f60718293a4b5c6d7e8f90.csv"
	var csv_body: String = "id,Title,Tags,Lucidez\ndream_99,Torre Mecânica,\"#Mecha, torre\",4\n"
	packer.start_file(csv_entry)
	packer.write_file(csv_body.to_utf8_buffer())
	packer.close_file()

	var md_entry: String = "Export/Notas/Estudo Hangar 0123456789abcdef0123456789abcdef.md"
	var md_body: String = "# Estudo Hangar\nData: 2026-05-05\nTags: mecha, hangar\n\nDetalhes do hangar.\n"
	packer.start_file(md_entry)
	packer.write_file(md_body.to_utf8_buffer())
	packer.close_file()
	packer.close()

	var first: ImportResult = CatalogImporter.import_path(snapshot, TMP_ZIP_PATH)
	if not first.ok or first.added_sources != 1 or first.added_anchors != 2:
		printerr("  Importação ZIP falhou: code=%s msg=%s src=%d anc=%d" % [first.error_code, first.error_message, first.added_sources, first.added_anchors])
		passed = false
	else:
		var zip_src: SourceRecord = AdapterUtils.find_source_by_path(first.snapshot, TMP_ZIP_PATH)
		if zip_src == null or zip_src.type != "notion_zip":
			printerr("  SourceRecord notion_zip ausente.")
			passed = false
		else:
			var expected_csv_loc: String = "zip_row:%s:dream_99" % csv_entry
			var expected_md_loc: String = "zip:" + md_entry
			var found_csv: bool = false
			var found_md: bool = false
			for anc: AnchorRecord in first.snapshot.anchors:
				if anc.source_id != zip_src.id:
					continue
				if anc.locator == expected_csv_loc and anc.title == "Torre Mecânica":
					found_csv = true
				elif anc.locator == expected_md_loc and anc.title == "Estudo Hangar":
					found_md = true
			if not found_csv or not found_md:
				printerr("  Âncoras esperadas do ZIP não conferem (csv=%s md=%s)." % [str(found_csv), str(found_md)])
				passed = false

			var second: ImportResult = CatalogImporter.import_path(first.snapshot, TMP_ZIP_PATH)
			if not second.ok or second.added_sources != 0 or second.added_anchors != 0 or second.skipped_items != 2:
				printerr("  Idempotência do ZIP falhou: src=%d anc=%d skip=%d" % [second.added_sources, second.added_anchors, second.skipped_items])
				passed = false

	# Testa ZIP inexistente e corrompido
	var missing_zip: ImportResult = NotionZipAdapter.import_zip_file(snapshot, "user://test_lote3_nao_existe.zip")
	if missing_zip.ok or missing_zip.error_code != "ZIP_OPEN_FAILED":
		printerr("  ZIP inexistente deveria retornar ZIP_OPEN_FAILED.")
		passed = false

	if _write_text(TMP_ZIP_BROKEN_PATH, "nao e um arquivo zip valido"):
		var broken_zip: ImportResult = NotionZipAdapter.import_zip_file(snapshot, TMP_ZIP_BROKEN_PATH)
		if broken_zip.ok or broken_zip.error_code != "ZIP_OPEN_FAILED":
			printerr("  ZIP corrompido deveria retornar ZIP_OPEN_FAILED.")
			passed = false

	if not (_remove_file(TMP_ZIP_PATH) and _remove_file(TMP_ZIP_BROKEN_PATH)):
		printerr("  Falha ao remover ZIPs temporários.")
		passed = false

	return passed


func test_catalog_importer_rejects_legacy_doc() -> bool:
	var snapshot: CatalogSnapshot = _load_sample()
	if snapshot == null:
		return false

	var passed: bool = true
	if not _write_text(TMP_LEGACY_DOC_PATH, "legacy binary doc"):
		printerr("  Falha ao criar .doc temporário.")
		return false

	var result: ImportResult = CatalogImporter.import_path(snapshot, TMP_LEGACY_DOC_PATH)
	if result.ok:
		printerr("  Esperava falha ao importar .doc legado, mas retornou ok=true.")
		passed = false
	if result.error_code != "UNSUPPORTED_FORMAT":
		printerr("  Esperava UNSUPPORTED_FORMAT, obteve: " + result.error_code)
		passed = false
	if not _remove_file(TMP_LEGACY_DOC_PATH):
		printerr("  Falha ao remover .doc temporário.")
		passed = false

	return passed


func test_catalog_json_merge_preserves_postits_and_idempotent() -> bool:
	var base: CatalogSnapshot = _load_sample()
	if base == null:
		return false

	# Adiciona um post-it existente em page:99 para garantir que não bloqueia a âncora real de page:99
	var p_existing: AnchorMutationResult = CatalogEditor.create_postit(
		base,
		"src_caderno_2017_01",
		"page:99",
		"Post-it prévio",
		["nota"],
		"yellow",
		0.1,
		0.1
	)
	if not p_existing.ok or p_existing.snapshot == null:
		return false

	var sample_src: SourceRecord = base.get_source("src_caderno_2017_01")
	var merge_payload: String = JSON.stringify({
		"schema_version": "1.0.0",
		"library_id": "merge-postits",
		"updated_at": "2026-12-25T00:00:00Z",
		"sources": [sample_src.to_dict()],
		"anchors": [
			{
				"id": "anc_real_99",
				"source_id": "src_caderno_2017_01",
				"locator": "page:99",
				"title": "Página 99 real",
				"date": "2026-12-25",
				"note": "",
				"tags": ["pagina"],
				"meta": {"page": 99}
			},
			{
				"id": "anc_postit_ext_1",
				"source_id": "src_caderno_2017_01",
				"locator": "page:12",
				"title": "Lembrete externo 1",
				"date": "2026-12-25",
				"note": "Post-it importado A",
				"tags": ["externo"],
				"meta": {
					"kind": "postit",
					"postit_color": "pink",
					"postit_pos": [0.25, 0.35],
					"postit_edge": "none"
				}
			},
			{
				"id": "anc_postit_ext_2",
				"source_id": "src_caderno_2017_01",
				"locator": "page:12",
				"title": "Lembrete externo 2",
				"date": "2026-12-25",
				"note": "Post-it importado B",
				"tags": ["externo"],
				"meta": {
					"kind": "postit",
					"postit_color": "blue",
					"postit_pos": [0.85, 0.15],
					"postit_edge": "right"
				}
			}
		]
	}, "  ")

	var passed: bool = true
	if not _write_text(TMP_JSON_POSTITS_PATH, merge_payload):
		return false

	var first: ImportResult = TextCsvAdapter.import_catalog_json(p_existing.snapshot, TMP_JSON_POSTITS_PATH)
	if not first.ok or first.added_sources != 0 or first.added_anchors != 3:
		printerr("  1º merge com post-its falhou: ok=%s src=%d anc=%d msg=%s" % [str(first.ok), first.added_sources, first.added_anchors, first.error_message])
		passed = false
	else:
		var postits_p12: Array[AnchorRecord] = PostitQuery.get_postits_for_page(first.snapshot, "src_caderno_2017_01", "page:12")
		if postits_p12.size() != 2:
			printerr("  Esperado 2 post-its preservados em page:12, obtido %d." % postits_p12.size())
			passed = false
		else:
			var second: ImportResult = TextCsvAdapter.import_catalog_json(first.snapshot, TMP_JSON_POSTITS_PATH)
			if not second.ok or second.added_sources != 0 or second.added_anchors != 0 or second.skipped_items < 4:
				printerr("  2º merge com post-its não foi idempotente: src=%d anc=%d skip=%d" % [second.added_sources, second.added_anchors, second.skipped_items])
				passed = false

	if not _remove_file(TMP_JSON_POSTITS_PATH):
		printerr("  Falha ao remover fixture temporária de post-its.")
		passed = false

	return passed


func test_windows_unc_and_case_insensitive_paths() -> bool:
	var unc_norm: String = AdapterUtils.normalize_slashes("\\\\servidor\\pasta\\\\sub\\arq.pdf")
	if unc_norm != "//servidor/pasta/sub/arq.pdf":
		printerr("  UNC normalizado incorretamente: '%s'" % unc_norm)
		return false

	var win_src: SourceRecord = SourceRecord.new(
		"src_win",
		"Doc Win",
		"pdf_doc",
		2026,
		"2026-12-25",
		"C:\\Docs\\Acervo\\Livro.pdf",
		10,
		"page",
		"#556677",
		""
	)
	var unc_src: SourceRecord = SourceRecord.new(
		"src_unc",
		"Doc UNC",
		"pdf_doc",
		2026,
		"2026-12-25",
		"\\\\Servidor\\Share\\Manual.pdf",
		5,
		"page",
		"#776655",
		""
	)
	var snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "win-paths", "2026-12-25T00:00:00Z", [win_src, unc_src], [])

	if AdapterUtils.find_source_by_path(snap, "c:/docs/acervo/livro.pdf") != win_src:
		printerr("  Busca case-insensitive Windows drive falhou.")
		return false
	if AdapterUtils.find_source_by_path(snap, "//servidor/share/manual.pdf") != unc_src:
		printerr("  Busca case-insensitive UNC falhou.")
		return false
	return true


func test_csv_escaped_quotes_in_header_and_multiline() -> bool:
	var csv_text: String = "\"Col \"\"A;B\"\"\";\"Nota\";\"Tags\"\n"
	csv_text += "\"Linha 1\nLinha 2\";\"Texto com \"\"aspas\"\" e ; ponto\";\"#Mecha; vazio\"\n"

	var detected: String = AdapterUtils.detect_csv_delimiter(csv_text.get_slice("\n", 0))
	if detected != ";":
		printerr("  Esperado delimitador ';', obtido '%s'." % detected)
		return false

	var rows: Array[PackedStringArray] = AdapterUtils.parse_csv_text(csv_text)
	if rows.size() != 2:
		printerr("  Esperado 2 linhas CSV, obtido %d." % rows.size())
		return false
	if rows[0][0] != "Col \"A;B\"":
		printerr("  Cabeçalho com aspas escapadas incorreto: '%s'" % rows[0][0])
		return false
	if rows[1][0] != "Linha 1\nLinha 2":
		printerr("  Campo multilinha incorreto: '%s'" % rows[1][0])
		return false
	if rows[1][1] != "Texto com \"aspas\" e ; ponto":
		printerr("  Campo com aspas escapadas incorreto: '%s'" % rows[1][1])
		return false
	return true