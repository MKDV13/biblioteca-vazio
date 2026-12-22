class_name TestCatalogRepository
extends RefCounted

const TMP_USER_CATALOG_PATH: String = "user://test_catalog_tmp.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_load_sample_catalog_ok", "callable": Callable(self, "test_load_sample_catalog_ok")},
		{"name": "test_normalize_and_deduplicate_tags", "callable": Callable(self, "test_normalize_and_deduplicate_tags")},
		{"name": "test_rejects_unsupported_schema_version", "callable": Callable(self, "test_rejects_unsupported_schema_version")},
		{"name": "test_rejects_invalid_json", "callable": Callable(self, "test_rejects_invalid_json")},
		{"name": "test_rejects_orphan_anchor_source", "callable": Callable(self, "test_rejects_orphan_anchor_source")},
		{"name": "test_save_and_reload_tmp_user_catalog", "callable": Callable(self, "test_save_and_reload_tmp_user_catalog")},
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