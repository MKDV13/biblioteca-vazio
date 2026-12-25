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
		{"name": "test_cow_preserves_immutability_and_reuses_untouched_records", "callable": Callable(self, "test_cow_preserves_immutability_and_reuses_untouched_records")},
		{"name": "test_update_source_metadata_and_validations", "callable": Callable(self, "test_update_source_metadata_and_validations")},
		{"name": "test_delete_source_removes_anchors_and_counts_postits", "callable": Callable(self, "test_delete_source_removes_anchors_and_counts_postits")},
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


func test_cow_preserves_immutability_and_reuses_untouched_records() -> bool:
	var original: CatalogSnapshot = _load_sample()
	if original == null:
		return false

	var created: AnchorMutationResult = CatalogEditor.create_postit(
		original,
		"src_caderno_2017_01",
		"page:12",
		"Nota inicial",
		["ideia"],
		"yellow",
		0.4,
		0.2
	)
	if not created.ok or created.snapshot == null:
		printerr("  create_postit falhou: %s" % created.error_message)
		return false

	var before_update: CatalogSnapshot = created.snapshot
	var untouched_source_before: SourceRecord = before_update.sources[0]
	var untouched_anchor_before: AnchorRecord = before_update.anchors[0]
	var target_postit_before: AnchorRecord = before_update.anchors[before_update.anchors.size() - 1]
	var old_note: String = target_postit_before.note

	var updated: AnchorMutationResult = CatalogEditor.update_postit(
		before_update,
		created.anchor_id,
		"Nota revisada CoW",
		["ideia", "revisado"],
		"blue",
		0.5,
		0.3
	)
	if not updated.ok or updated.snapshot == null:
		printerr("  update_postit falhou: %s" % updated.error_message)
		return false

	var after_update: CatalogSnapshot = updated.snapshot
	if after_update.sources[0] != untouched_source_before:
		printerr("  CoW deveria reutilizar SourceRecord intocado por referência.")
		return false
	if after_update.anchors[0] != untouched_anchor_before:
		printerr("  CoW deveria reutilizar AnchorRecord intocado por referência.")
		return false

	var target_postit_after: AnchorRecord = after_update.anchors[after_update.anchors.size() - 1]
	if target_postit_after == target_postit_before:
		printerr("  Registro editado deveria ser uma nova instância AnchorRecord.")
		return false
	if target_postit_before.note != old_note or target_postit_after.note != "Nota revisada CoW":
		printerr("  Snapshot anterior foi mutado ou novo valor incorreto.")
		return false
	return true


func test_update_source_metadata_and_validations() -> bool:
	var original: CatalogSnapshot = _load_sample()
	if original == null:
		return false

	# Adiciona um post-it na fonte para garantir que ele não seja sobrescrito por update_source_metadata
	var postit_res: AnchorMutationResult = CatalogEditor.create_postit(
		original,
		"src_caderno_2017_01",
		"page:12",
		"Post-it preservado",
		["pessoal"],
		"pink",
		0.2,
		0.1
	)
	if not postit_res.ok or postit_res.snapshot == null:
		return false

	var base_snap: CatalogSnapshot = postit_res.snapshot
	var postit_before: AnchorRecord = base_snap.anchors[base_snap.anchors.size() - 1]
	var orig_src: SourceRecord = base_snap.get_source("src_caderno_2017_01")
	var orig_title: String = orig_src.title

	var missing_res: Dictionary = CatalogEditor.update_source_metadata(base_snap, "src_nope", {"title": "X"})
	if bool(missing_res.get("ok", false)) or str(missing_res.get("error_code", "")) != "SOURCE_NOT_FOUND":
		printerr("  Esperado SOURCE_NOT_FOUND.")
		return false

	var empty_title_res: Dictionary = CatalogEditor.update_source_metadata(base_snap, "src_caderno_2017_01", {"title": "   "})
	if bool(empty_title_res.get("ok", false)) or str(empty_title_res.get("error_code", "")) != "EMPTY_TITLE":
		printerr("  Esperado EMPTY_TITLE.")
		return false

	var bad_color_res: Dictionary = CatalogEditor.update_source_metadata(base_snap, "src_caderno_2017_01", {"dominant_color": "nao-hex"})
	if bool(bad_color_res.get("ok", false)) or str(bad_color_res.get("error_code", "")) != "INVALID_COLOR":
		printerr("  Esperado INVALID_COLOR.")
		return false

	var ok_res: Dictionary = CatalogEditor.update_source_metadata(
		base_snap,
		"src_caderno_2017_01",
		{
			"title": "Caderno Revisado",
			"dominant_color": "3a5f7d",
			"description": "Descrição atualizada",
			"tags": ["#Acervo", "CADERNO", "acervo"],
			"shelf_row": "Prateleira A",
			"collection": "Desenhos",
		}
	)
	if not bool(ok_res.get("ok", false)) or ok_res.get("snapshot", null) == null:
		printerr("  update_source_metadata falhou: %s" % str(ok_res.get("error_message", "")))
		return false

	var next_snap: CatalogSnapshot = ok_res["snapshot"] as CatalogSnapshot
	if base_snap.get_source("src_caderno_2017_01").title != orig_title:
		printerr("  Snapshot anterior foi mutado.")
		return false

	var updated_src: SourceRecord = next_snap.get_source("src_caderno_2017_01")
	if updated_src == null or updated_src.title != "Caderno Revisado" or updated_src.dominant_color != "#3A5F7D" or updated_src.description != "Descrição atualizada":
		printerr("  Metadados da fonte incorretos após update.")
		return false

	var updated_anchors: int = int(ok_res.get("updated_anchors", 0))
	if updated_anchors != 2:
		printerr("  Esperado 2 âncoras não-postit atualizadas, obtido %d." % updated_anchors)
		return false

	var expected_tags: Array[String] = ["acervo", "caderno"]
	var postit_after: AnchorRecord = null
	for anc: AnchorRecord in next_snap.anchors:
		if anc.id == postit_res.anchor_id:
			postit_after = anc
			continue
		if anc.source_id == "src_caderno_2017_01":
			if anc.tags != expected_tags:
				printerr("  Tags da âncora não atualizadas: %s" % str(anc.tags))
				return false
			if str(anc.meta.get("shelf_row", "")) != "Prateleira A" or str(anc.meta.get("shelf_collection", "")) != "Desenhos":
				printerr("  shelf_row/shelf_collection ausentes em meta.")
				return false

	if postit_after != postit_before:
		printerr("  Post-it deveria permanecer intacto (mesma referência) após update_source_metadata.")
		return false

	return true


func test_delete_source_removes_anchors_and_counts_postits() -> bool:
	var original: CatalogSnapshot = _load_sample()
	if original == null:
		return false

	var p1: AnchorMutationResult = CatalogEditor.create_postit(original, "src_caderno_2017_01", "page:12", "Post-it 1")
	var p2: AnchorMutationResult = CatalogEditor.create_postit(p1.snapshot, "src_caderno_2017_01", "page:18", "Post-it 2")
	if not p2.ok or p2.snapshot == null:
		return false

	var missing_del: Dictionary = CatalogEditor.delete_source(p2.snapshot, "src_inexistente")
	if bool(missing_del.get("ok", false)) or str(missing_del.get("error_code", "")) != "SOURCE_NOT_FOUND":
		printerr("  Esperado SOURCE_NOT_FOUND em delete_source.")
		return false

	var del_res: Dictionary = CatalogEditor.delete_source(p2.snapshot, "src_caderno_2017_01")
	if not bool(del_res.get("ok", false)) or del_res.get("snapshot", null) == null:
		printerr("  delete_source falhou: %s" % str(del_res.get("error_message", "")))
		return false

	if int(del_res.get("removed_anchors", -1)) != 2 or int(del_res.get("removed_postits", -1)) != 2:
		printerr("  Contagens incorretas: anc=%d postits=%d" % [int(del_res.get("removed_anchors", -1)), int(del_res.get("removed_postits", -1))])
		return false

	var next_snap: CatalogSnapshot = del_res["snapshot"] as CatalogSnapshot
	if next_snap.get_source("src_caderno_2017_01") != null:
		printerr("  Fonte removida ainda presente.")
		return false
	if next_snap.sources.size() != 1 or next_snap.get_source("src_notion_sonhos_2025") == null:
		printerr("  Fonte restante foi perdida.")
		return false
	if next_snap.anchors.size() != 2:
		printerr("  Esperado 2 âncoras restantes de src_notion_sonhos_2025, obtido %d." % next_snap.anchors.size())
		return false
	if p2.snapshot.sources.size() != 2 or p2.snapshot.anchors.size() != 6:
		printerr("  Snapshot anterior foi mutado por delete_source.")
		return false

	return true