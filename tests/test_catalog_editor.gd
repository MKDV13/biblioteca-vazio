class_name TestCatalogEditor
extends RefCounted

const TMP_LOTE2_CATALOG_PATH: String = "user://test_lote2_tmp.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_create_anchor_immutable_and_normalized", "callable": Callable(self, "test_create_anchor_immutable_and_normalized")},
		{"name": "test_edit_anchor_preserves_meta_when_empty", "callable": Callable(self, "test_edit_anchor_preserves_meta_when_empty")},
		{"name": "test_rejects_invalid_inputs", "callable": Callable(self, "test_rejects_invalid_inputs")},
		{"name": "test_delete_anchor_and_missing_id", "callable": Callable(self, "test_delete_anchor_and_missing_id")},
		{"name": "test_roundtrip_editor_save_and_reload_tmp", "callable": Callable(self, "test_roundtrip_editor_save_and_reload_tmp")},
	]


func _load_sample() -> CatalogSnapshot:
	var repo: CatalogRepository = CatalogRepository.new()
	var result: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not result.ok:
		return null
	return result.snapshot


func test_create_anchor_immutable_and_normalized() -> bool:
	var original: CatalogSnapshot = _load_sample()
	if original == null:
		return false

	var initial_count: int = original.anchors.size()
	var res: AnchorMutationResult = CatalogEditor.upsert_anchor(
		original,
		"",
		"src_caderno_2017_01",
		"page:30",
		"Rascunho de cockpit",
		"2026-12-22",
		"Teste de criação",
		[" #Mecha ", "MECHA", "#Cockpit", ""]
	)
	if not res.ok or res.snapshot == null:
		printerr("  upsert_anchor falhou: %s (%s)" % [res.error_code, res.error_message])
		return false
	if original.anchors.size() != initial_count:
		printerr("  Snapshot original foi mutado in-place.")
		return false
	if res.snapshot.anchors.size() != initial_count + 1:
		printerr("  Snapshot novo deveria ter %d anchors, obteve %d" % [initial_count + 1, res.snapshot.anchors.size()])
		return false
	if res.anchor_id.is_empty():
		printerr("  anchor_id gerado não pode ser vazio.")
		return false

	var created: AnchorRecord = res.snapshot.anchors[res.snapshot.anchors.size() - 1]
	var expected_tags: Array[String] = ["mecha", "cockpit"]
	if created.id != res.anchor_id or created.tags != expected_tags:
		printerr("  Anchor criado divergente: id=%s tags=%s" % [created.id, str(created.tags)])
		return false
	return true


func test_edit_anchor_preserves_meta_when_empty() -> bool:
	var original: CatalogSnapshot = _load_sample()
	if original == null:
		return false

	var res: AnchorMutationResult = CatalogEditor.upsert_anchor(
		original,
		"anc_003",
		"src_notion_sonhos_2025",
		"row:dream_042",
		"Hangar submerso (revisado)",
		"2025-06-11",
		"Nota atualizada",
		["#Mecha", "agua"],
		{}
	)
	if not res.ok or res.snapshot == null:
		printerr("  Edição de anc_003 falhou: %s" % res.error_message)
		return false

	var edited: AnchorRecord = null
	for anchor: AnchorRecord in res.snapshot.anchors:
		if anchor.id == "anc_003":
			edited = anchor
			break

	if edited == null:
		printerr("  anc_003 não encontrado após edição.")
		return false
	if edited.title != "Hangar submerso (revisado)" or edited.note != "Nota atualizada":
		printerr("  Campos editados não foram atualizados.")
		return false
	if not edited.meta.has("lucidez") or int(edited.meta["lucidez"]) != 2:
		printerr("  meta.lucidez não foi preservado na edição.")
		return false
	if not edited.meta.has("observador_presente") or bool(edited.meta["observador_presente"]) != true:
		printerr("  meta.observador_presente não foi preservado na edição.")
		return false
	return true


func test_rejects_invalid_inputs() -> bool:
	var original: CatalogSnapshot = _load_sample()
	if original == null:
		return false

	var bad_source: AnchorMutationResult = CatalogEditor.upsert_anchor(
		original, "", "src_nao_existe", "page:1", "Título", "", "", []
	)
	if bad_source.ok or bad_source.error_code != "UNKNOWN_SOURCE":
		printerr("  Esperado UNKNOWN_SOURCE, obtido ok=%s code=%s" % [str(bad_source.ok), bad_source.error_code])
		return false

	var bad_locator: AnchorMutationResult = CatalogEditor.upsert_anchor(
		original, "", "src_caderno_2017_01", "   ", "Título", "", "", []
	)
	if bad_locator.ok or bad_locator.error_code != "EMPTY_LOCATOR":
		printerr("  Esperado EMPTY_LOCATOR, obtido ok=%s code=%s" % [str(bad_locator.ok), bad_locator.error_code])
		return false

	var bad_title: AnchorMutationResult = CatalogEditor.upsert_anchor(
		original, "", "src_caderno_2017_01", "page:9", "   ", "", "", []
	)
	if bad_title.ok or bad_title.error_code != "EMPTY_TITLE":
		printerr("  Esperado EMPTY_TITLE, obtido ok=%s code=%s" % [str(bad_title.ok), bad_title.error_code])
		return false

	return true


func test_delete_anchor_and_missing_id() -> bool:
	var original: CatalogSnapshot = _load_sample()
	if original == null:
		return false

	var del_ok: AnchorMutationResult = CatalogEditor.delete_anchor(original, "anc_002")
	if not del_ok.ok or del_ok.snapshot == null:
		printerr("  Exclusão de anc_002 falhou.")
		return false
	if original.anchors.size() != 4 or del_ok.snapshot.anchors.size() != 3:
		printerr("  Contagens após exclusão incorretas.")
		return false
	for anchor: AnchorRecord in del_ok.snapshot.anchors:
		if anchor.id == "anc_002":
			printerr("  anc_002 ainda presente após exclusão.")
			return false

	var del_missing: AnchorMutationResult = CatalogEditor.delete_anchor(del_ok.snapshot, "anc_inexistente")
	if del_missing.ok or del_missing.error_code != "ANCHOR_NOT_FOUND":
		printerr("  Esperado ANCHOR_NOT_FOUND para ID inexistente.")
		return false

	return true


func test_roundtrip_editor_save_and_reload_tmp() -> bool:
	var original: CatalogSnapshot = _load_sample()
	if original == null:
		return false

	var repo: CatalogRepository = CatalogRepository.new()
	var created: AnchorMutationResult = CatalogEditor.upsert_anchor(
		original,
		"",
		"src_caderno_2017_01",
		"page:40",
		"Post-it persistido",
		"2026-12-22",
		"Validando roundtrip Lote 2",
		["#Mecha", "persistencia"]
	)
	if not created.ok or created.snapshot == null:
		return false

	var passed: bool = true
	var save_err: Error = repo.save_user_catalog(created.snapshot, TMP_LOTE2_CATALOG_PATH)
	if save_err != OK:
		printerr("  save_user_catalog falhou com código %d" % save_err)
		passed = false
	else:
		var reloaded: CatalogLoadResult = repo.load_from_path(TMP_LOTE2_CATALOG_PATH)
		if not reloaded.ok or reloaded.snapshot == null:
			printerr("  Recarga falhou: %s" % reloaded.error_message)
			passed = false
		elif reloaded.snapshot.anchors.size() != 5:
			printerr("  Esperado 5 anchors após recarga, obtido %d" % reloaded.snapshot.anchors.size())
			passed = false
		else:
			var shelf: ShelfProjection = ShelfQuery.build_shelf_by_tag(reloaded.snapshot, "persistencia")
			if shelf.items.size() != 1 or shelf.items[0].locator != "page:40":
				printerr("  Projeção da tag 'persistencia' divergente após recarga.")
				passed = false

	if FileAccess.file_exists(TMP_LOTE2_CATALOG_PATH):
		var abs_path: String = ProjectSettings.globalize_path(TMP_LOTE2_CATALOG_PATH)
		var rm_err: Error = DirAccess.remove_absolute(abs_path)
		if rm_err != OK or FileAccess.file_exists(TMP_LOTE2_CATALOG_PATH):
			printerr("  Falha ao apagar %s" % TMP_LOTE2_CATALOG_PATH)
			passed = false

	return passed