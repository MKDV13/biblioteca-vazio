class_name TestCatalogRepository
extends RefCounted

const TMP_USER_CATALOG_PATH: String = "user://test_catalog_tmp.json"
const TMP_ATOMIC_CATALOG_PATH: String = "user://test_lote19_atomic_tmp.json"
const TMP_COMPACT_CATALOG_PATH: String = "user://test_lote19_compact_tmp.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_load_sample_catalog_ok", "callable": Callable(self, "test_load_sample_catalog_ok")},
		{"name": "test_normalize_and_deduplicate_tags", "callable": Callable(self, "test_normalize_and_deduplicate_tags")},
		{"name": "test_rejects_unsupported_schema_version", "callable": Callable(self, "test_rejects_unsupported_schema_version")},
		{"name": "test_rejects_invalid_json", "callable": Callable(self, "test_rejects_invalid_json")},
		{"name": "test_rejects_orphan_anchor_source", "callable": Callable(self, "test_rejects_orphan_anchor_source")},
		{"name": "test_save_and_reload_tmp_user_catalog", "callable": Callable(self, "test_save_and_reload_tmp_user_catalog")},
		{"name": "test_atomic_save_backup_rotation_and_recovery", "callable": Callable(self, "test_atomic_save_backup_rotation_and_recovery")},
		{"name": "test_compact_json_for_large_catalog", "callable": Callable(self, "test_compact_json_for_large_catalog")},
	]


func test_load_sample_catalog_ok() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var result: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not result.ok or result.snapshot == null:
		printerr("  Falha ao carregar sample: %s (%s)" % [result.error_code, result.error_message])
		return false
	if result.snapshot.sources.size() != 2:
		printerr("  Esperado 2 sources, obtido %d" % result.snapshot.sources.size())
		return false
	if result.snapshot.anchors.size() != 4:
		printerr("  Esperado 4 anchors, obtido %d" % result.snapshot.anchors.size())
		return false

	var notebook: SourceRecord = result.snapshot.get_source("src_caderno_2017_01")
	var dreams: SourceRecord = result.snapshot.get_source("src_notion_sonhos_2025")
	if notebook == null or dreams == null:
		printerr("  Sources esperadas ausentes no índice.")
		return false
	if notebook.dominant_color != "#8C3B2B" or dreams.dominant_color != "#2E4A62":
		printerr("  Cores dominantes divergentes.")
		return false
	return true


func test_normalize_and_deduplicate_tags() -> bool:
	if CatalogRepository.normalize_tag(" #Mecha  ") != "mecha":
		printerr("  normalize_tag falhou para ' #Mecha  '")
		return false
	if CatalogRepository.normalize_tag("###  ARQUITETURA") != "arquitetura":
		printerr("  normalize_tag falhou para múltiplos #")
		return false

	var normalized: Array[String] = CatalogRepository.normalize_tags(
		["#Mecha ", "mecha", "MECHA", "", "   ", "#Estudo", "estudo"]
	)
	var expected: Array[String] = ["mecha", "estudo"]
	if normalized != expected:
		printerr("  normalize_tags divergente: %s != %s" % [str(normalized), str(expected)])
		return false
	return true


func test_rejects_unsupported_schema_version() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var raw_json: String = """
	{
		"schema_version": "2.0.0",
		"sources": [],
		"anchors": []
	}
	"""
	var result: CatalogLoadResult = repo.parse_json_text(raw_json, "memory://bad_version.json")
	if result.ok:
		printerr("  Esperado falha para schema_version 2.0.0")
		return false
	if result.error_code != "UNSUPPORTED_SCHEMA_VERSION":
		printerr("  error_code inesperado: %s" % result.error_code)
		return false
	return true


func test_rejects_invalid_json() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var result: CatalogLoadResult = repo.parse_json_text("{ invalid json ", "memory://broken.json")
	if result.ok:
		printerr("  Esperado falha para JSON inválido")
		return false
	if result.error_code != "INVALID_JSON":
		printerr("  error_code inesperado: %s" % result.error_code)
		return false
	return true


func test_rejects_orphan_anchor_source() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var raw_json: String = """
	{
		"schema_version": "1.0.0",
		"sources": [
			{
				"id": "src_valid",
				"title": "Fonte Válida",
				"type": "notebook_scan",
				"path": "res://data/fake",
				"locator_kind": "page"
			}
		],
		"anchors": [
			{
				"id": "anc_orphan",
				"source_id": "src_inexistente",
				"locator": "page:1",
				"title": "Órfã",
				"tags": ["mecha"]
			}
		]
	}
	"""
	var result: CatalogLoadResult = repo.parse_json_text(raw_json, "memory://orphan.json")
	if result.ok:
		printerr("  Esperado falha para anchor com source_id órfão")
		return false
	if result.error_code != "ORPHAN_ANCHOR_SOURCE":
		printerr("  error_code inesperado: %s" % result.error_code)
		return false
	return true


func test_save_and_reload_tmp_user_catalog() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var sample_result: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not sample_result.ok or sample_result.snapshot == null:
		printerr("  Falha ao carregar sample antes de salvar.")
		return false

	var passed: bool = true
	var save_err: Error = repo.save_user_catalog(sample_result.snapshot, TMP_USER_CATALOG_PATH)
	if save_err != OK:
		printerr("  save_user_catalog falhou com código %d" % save_err)
		passed = false
	else:
		var reload_result: CatalogLoadResult = repo.load_from_path(TMP_USER_CATALOG_PATH)
		if not reload_result.ok or reload_result.snapshot == null:
			printerr("  Recarga do catálogo temporário falhou: %s" % reload_result.error_message)
			passed = false
		elif reload_result.snapshot.sources.size() != 2 or reload_result.snapshot.anchors.size() != 4:
			printerr("  Contagens divergentes após salvar/recarregar.")
			passed = false

	# Limpeza obrigatória do arquivo temporário (nunca tocar em user://library.json)
	if FileAccess.file_exists(TMP_USER_CATALOG_PATH):
		var abs_path: String = ProjectSettings.globalize_path(TMP_USER_CATALOG_PATH)
		var remove_err: Error = DirAccess.remove_absolute(abs_path)
		if remove_err != OK or FileAccess.file_exists(TMP_USER_CATALOG_PATH):
			printerr("  Falha ao remover arquivo temporário: %s" % TMP_USER_CATALOG_PATH)
			passed = false

	return passed


func _cleanup_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return true
	var abs_path: String = ProjectSettings.globalize_path(path)
	var err: Error = DirAccess.remove_absolute(abs_path)
	return err == OK and not FileAccess.file_exists(path)


func _write_raw(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(text)
	file.close()
	return true


func test_atomic_save_backup_rotation_and_recovery() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var sample_result: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not sample_result.ok or sample_result.snapshot == null:
		printerr("  Falha ao carregar sample.")
		return false

	var bak_path: String = TMP_ATOMIC_CATALOG_PATH + CatalogRepository.BACKUP_SUFFIX
	var tmp_path: String = TMP_ATOMIC_CATALOG_PATH + CatalogRepository.TEMP_SUFFIX
	var passed: bool = true

	_cleanup_file(TMP_ATOMIC_CATALOG_PATH)
	_cleanup_file(bak_path)
	_cleanup_file(tmp_path)

	# 1º save: cria arquivo principal com 4 âncoras
	if repo.save_user_catalog(sample_result.snapshot, TMP_ATOMIC_CATALOG_PATH) != OK:
		printerr("  1º save atômico falhou.")
		passed = false
	elif FileAccess.file_exists(tmp_path):
		printerr("  Arquivo .tmp residual após 1º save.")
		passed = false

	# 2º save: com 1 âncora extra -> deve rotacionar versão de 4 âncoras para .bak
	var mut: AnchorMutationResult = CatalogEditor.upsert_anchor(
		sample_result.snapshot,
		"",
		"src_caderno_2017_01",
		"page:99",
		"Versão 2",
		"2026-12-25",
		"Teste rotação",
		["backup"]
	)
	if passed and (not mut.ok or mut.snapshot == null):
		printerr("  Mutação antes do 2º save falhou.")
		passed = false
	elif passed and repo.save_user_catalog(mut.snapshot, TMP_ATOMIC_CATALOG_PATH) != OK:
		printerr("  2º save atômico falhou.")
		passed = false
	elif passed and not FileAccess.file_exists(bak_path):
		printerr("  Backup .bak não foi criado após 2º save.")
		passed = false
	elif passed and FileAccess.file_exists(tmp_path):
		printerr("  Arquivo .tmp residual após 2º save.")
		passed = false

	# Corrompe o arquivo principal com JSON truncado e valida recuperação automática do .bak
	if passed:
		if not _write_raw(TMP_ATOMIC_CATALOG_PATH, "{ \"schema_version\": \"1.0.0\", \"sources\": ["):
			printerr("  Falha ao simular corrupção JSON.")
			passed = false
		else:
			var rec_json: CatalogLoadResult = repo.load_from_path(TMP_ATOMIC_CATALOG_PATH)
			if not rec_json.ok or rec_json.snapshot == null:
				printerr("  Recuperação por .bak (JSON inválido) falhou: %s" % rec_json.error_message)
				passed = false
			elif not repo.last_recovered_from_backup or not rec_json.origin_path.ends_with(".bak"):
				printerr("  Metadados de recuperação incorretos: flag=%s origin=%s" % [str(repo.last_recovered_from_backup), rec_json.origin_path])
				passed = false
			elif repo.last_recovery_error_code != "INVALID_JSON" or rec_json.snapshot.anchors.size() != 4:
				printerr("  Conteúdo recuperado divergente: err=%s anchors=%d" % [repo.last_recovery_error_code, rec_json.snapshot.anchors.size()])
				passed = false

	# Corrompe o arquivo principal deixando vazio e valida recuperação automática do .bak
	if passed:
		if not _write_raw(TMP_ATOMIC_CATALOG_PATH, "   \n  "):
			printerr("  Falha ao simular arquivo vazio.")
			passed = false
		else:
			var rec_empty: CatalogLoadResult = repo.load_from_path(TMP_ATOMIC_CATALOG_PATH)
			if not rec_empty.ok or rec_empty.snapshot == null:
				printerr("  Recuperação por .bak (arquivo vazio) falhou: %s" % rec_empty.error_message)
				passed = false
			elif not repo.last_recovered_from_backup or repo.last_recovery_error_code != "EMPTY_CONTENT":
				printerr("  Esperado recuperação com EMPTY_CONTENT, obteve flag=%s code=%s" % [str(repo.last_recovered_from_backup), repo.last_recovery_error_code])
				passed = false

	var c1: bool = _cleanup_file(TMP_ATOMIC_CATALOG_PATH)
	var c2: bool = _cleanup_file(bak_path)
	var c3: bool = _cleanup_file(tmp_path)
	if not (c1 and c2 and c3):
		printerr("  Falha na limpeza dos arquivos temporários atômicos.")
		passed = false

	return passed


func test_compact_json_for_large_catalog() -> bool:
	var src: SourceRecord = SourceRecord.new(
		"src_large",
		"Grande Catálogo",
		"notebook_scan",
		2026,
		"2026-12-25",
		"user://fake_large",
		1000,
		"page",
		"#445566",
		"Teste de compactação JSON"
	)
	var anchors: Array[AnchorRecord] = []
	for idx: int in range(1000):
		anchors.append(AnchorRecord.new(
			"anc_big_%04d" % idx,
			"src_large",
			"page:%d" % (idx + 1),
			"Página %d" % (idx + 1),
			"2026-12-25",
			"",
			["lote"],
			{"idx": idx}
		))
	var big_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "large-lib", "2026-12-25T00:00:00Z", [src], anchors)
	var repo: CatalogRepository = CatalogRepository.new()
	var bak_path: String = TMP_COMPACT_CATALOG_PATH + CatalogRepository.BACKUP_SUFFIX
	var tmp_path: String = TMP_COMPACT_CATALOG_PATH + CatalogRepository.TEMP_SUFFIX
	var passed: bool = true

	_cleanup_file(TMP_COMPACT_CATALOG_PATH)
	_cleanup_file(bak_path)
	_cleanup_file(tmp_path)

	var save_err: Error = repo.save_user_catalog(big_snap, TMP_COMPACT_CATALOG_PATH)
	if save_err != OK:
		printerr("  Falha ao salvar catálogo grande: %d" % save_err)
		passed = false
	else:
		var raw_file: FileAccess = FileAccess.open(TMP_COMPACT_CATALOG_PATH, FileAccess.READ)
		if raw_file == null:
			printerr("  Falha ao ler JSON compacto salvo.")
			passed = false
		else:
			var raw_text: String = raw_file.get_as_text()
			raw_file.close()
			if raw_text.contains("\n  "):
				printerr("  JSON com >= 1000 âncoras não foi serializado de forma compacta.")
				passed = false
			else:
				var reloaded: CatalogLoadResult = repo.load_from_path(TMP_COMPACT_CATALOG_PATH)
				if not reloaded.ok or reloaded.snapshot == null:
					printerr("  Falha ao recarregar JSON compacto: %s" % reloaded.error_message)
					passed = false
				elif reloaded.snapshot.schema_version != "1.0.0" or reloaded.snapshot.anchors.size() != 1000:
					printerr("  Dados divergentes após reload compacto: schema=%s count=%d" % [reloaded.snapshot.schema_version, reloaded.snapshot.anchors.size()])
					passed = false

	var c1: bool = _cleanup_file(TMP_COMPACT_CATALOG_PATH)
	var c2: bool = _cleanup_file(bak_path)
	var c3: bool = _cleanup_file(tmp_path)
	if not (c1 and c2 and c3):
		printerr("  Falha na limpeza do catálogo compacto temporário.")
		passed = false

	return passed