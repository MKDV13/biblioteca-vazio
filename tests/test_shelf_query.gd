class_name TestShelfQuery
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_list_all_tags_sorted_unique", "callable": Callable(self, "test_list_all_tags_sorted_unique")},
		{"name": "test_build_shelf_by_tag_mecha_cross_source", "callable": Callable(self, "test_build_shelf_by_tag_mecha_cross_source")},
		{"name": "test_build_shelf_by_missing_tag_returns_empty", "callable": Callable(self, "test_build_shelf_by_missing_tag_returns_empty")},
		{"name": "test_build_all_shelves_respects_max_shelves", "callable": Callable(self, "test_build_all_shelves_respects_max_shelves")},
		{"name": "test_compute_deterministic_slots_and_clearance", "callable": Callable(self, "test_compute_deterministic_slots_and_clearance")},
		{"name": "test_build_all_shelves_consolidates_collection_and_preserves_standalone", "callable": Callable(self, "test_build_all_shelves_consolidates_collection_and_preserves_standalone")},
		{"name": "test_build_all_shelves_legacy_10a_fallback_without_shelf_collection", "callable": Callable(self, "test_build_all_shelves_legacy_10a_fallback_without_shelf_collection")},
	]


func _load_sample_snapshot() -> CatalogSnapshot:
	var repo: CatalogRepository = CatalogRepository.new()
	var result: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not result.ok:
		return null
	return result.snapshot


func test_list_all_tags_sorted_unique() -> bool:
	var snapshot: CatalogSnapshot = _load_sample_snapshot()
	if snapshot == null:
		printerr("  Não foi possível carregar snapshot de exemplo.")
		return false

	var tags: Array[String] = ShelfQuery.list_all_tags(snapshot)
	var expected: Array[String] = [
		"agua",
		"arquitetura",
		"biblioteca",
		"estudo",
		"maquinaria",
		"mecha",
		"neblina",
	]
	if tags != expected:
		printerr("  Tags esperadas %s, obtidas %s" % [str(expected), str(tags)])
		return false
	return true


func test_build_shelf_by_tag_mecha_cross_source() -> bool:
	var snapshot: CatalogSnapshot = _load_sample_snapshot()
	if snapshot == null:
		return false

	var shelf_plain: ShelfProjection = ShelfQuery.build_shelf_by_tag(snapshot, "mecha")
	var shelf_hash_upper: ShelfProjection = ShelfQuery.build_shelf_by_tag(snapshot, " #MECHA ")

	if shelf_plain.items.size() != 2 or shelf_hash_upper.items.size() != 2:
		printerr("  Esperado 2 itens para #mecha, obtido %d / %d" % [shelf_plain.items.size(), shelf_hash_upper.items.size()])
		return false

	var first: ShelfItem = shelf_hash_upper.items[0]
	var second: ShelfItem = shelf_hash_upper.items[1]

	if first.source_id != "src_caderno_2017_01" or first.locator != "page:12":
		printerr("  Item 0 divergente: %s / %s" % [first.source_id, first.locator])
		return false
	if second.source_id != "src_notion_sonhos_2025" or second.locator != "row:dream_042":
		printerr("  Item 1 divergente: %s / %s" % [second.source_id, second.locator])
		return false

	var expected_color_a: Color = Color.from_string("#8C3B2B", Color.WHITE)
	var expected_color_b: Color = Color.from_string("#2E4A62", Color.WHITE)
	if not first.spine_color.is_equal_approx(expected_color_a):
		printerr("  Cor da lombada 0 divergente.")
		return false
	if not second.spine_color.is_equal_approx(expected_color_b):
		printerr("  Cor da lombada 1 divergente.")
		return false
	return true


func test_build_shelf_by_missing_tag_returns_empty() -> bool:
	var snapshot: CatalogSnapshot = _load_sample_snapshot()
	if snapshot == null:
		return false

	var projection: ShelfProjection = ShelfQuery.build_shelf_by_tag(snapshot, "#tag_inexistente")
	if projection == null:
		printerr("  Projeção não deve ser null.")
		return false
	if not projection.is_empty():
		printerr("  Projeção para tag inexistente deveria estar vazia.")
		return false
	if projection.query_value != "tag_inexistente":
		printerr("  query_value inesperado: %s" % projection.query_value)
		return false
	return true


func test_build_all_shelves_respects_max_shelves() -> bool:
	var snapshot: CatalogSnapshot = _load_sample_snapshot()
	if snapshot == null:
		return false

	var by_source_all: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snapshot, "by_source", 12)
	if by_source_all.size() != 2:
		printerr("  Esperado 2 estantes em by_source, obtido %d" % by_source_all.size())
		return false

	var by_source_limited: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snapshot, "by_source", 1)
	if by_source_limited.size() != 1:
		printerr("  max_shelves=1 não respeitado em by_source: %d" % by_source_limited.size())
		return false

	var by_tag_limited: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snapshot, "by_tag", 3)
	if by_tag_limited.size() != 3:
		printerr("  max_shelves=3 não respeitado em by_tag: %d" % by_tag_limited.size())
		return false

	return true


func test_compute_deterministic_slots_and_clearance() -> bool:
	var clearance: float = 4.5
	var slots_a: Array[Transform3D] = ShelfQuery.compute_deterministic_slots(8, 42, clearance)
	var slots_b: Array[Transform3D] = ShelfQuery.compute_deterministic_slots(8, 42, clearance)

	if slots_a.size() != 8 or slots_b.size() != 8:
		printerr("  Esperado 8 slots, obtido %d / %d" % [slots_a.size(), slots_b.size()])
		return false

	for idx: int in range(slots_a.size()):
		if not slots_a[idx].origin.is_equal_approx(slots_b[idx].origin):
			printerr("  Slot %d não é determinístico na posição." % idx)
			return false
		if not slots_a[idx].basis.is_equal_approx(slots_b[idx].basis):
			printerr("  Slot %d não é determinístico na rotação." % idx)
			return false
		var horizontal_dist: float = Vector2(slots_a[idx].origin.x, slots_a[idx].origin.z).length()
		if horizontal_dist < clearance:
			printerr("  Slot %d invadiu o raio livre da mesa (%.2f < %.2f)." % [idx, horizontal_dist, clearance])
			return false

	return true


func test_build_all_shelves_consolidates_collection_and_preserves_standalone() -> bool:
	var sample: CatalogSnapshot = _load_sample_snapshot()
	if sample == null:
		return false

	var snap: CatalogSnapshot = CatalogEditor.clone_snapshot(sample)
	var row_names: Array[String] = [
		"01 Documentos",
		"02 Boletins",
		"03 Evidências",
		"04 Orçamentos",
		"05 Laudos",
	]

	for r_idx: int in range(row_names.size()):
		var row_name: String = row_names[r_idx]
		var pdf_id: String = "src_caso_pdf_%d" % r_idx
		var album_id: String = "src_caso_album_%d" % r_idx
		snap.sources.append(SourceRecord.new(
			pdf_id,
			"PDF %d" % r_idx,
			"pdf_doc",
			2026,
			"",
			"C:/Casos/Caso Batida Moto/%s/doc_%d.pdf" % [row_name, r_idx],
			2,
			"page",
			"#6A4C3B",
			""
		))
		snap.sources.append(SourceRecord.new(
			album_id,
			"Álbum %d" % r_idx,
			"image_folder",
			2026,
			"",
			"C:/Casos/Caso Batida Moto/%s/Prints_%d" % [row_name, r_idx],
			1,
			"file",
			"#4E5D6C",
			""
		))

		for page_num: int in [1, 2]:
			snap.anchors.append(AnchorRecord.new(
				"anc_caso_pdf_%d_%d" % [r_idx, page_num],
				pdf_id,
				"page:%d" % page_num,
				"Página %d" % page_num,
				"",
				"",
				["caso_batida_moto", "pdf"],
				{
					"shelf_collection": "caso_batida_moto",
					"shelf_collection_title": "Caso Batida Moto",
					"shelf_row": row_name,
					"shelf_row_index": r_idx,
				}
			))
		snap.anchors.append(AnchorRecord.new(
			"anc_caso_album_%d" % r_idx,
			album_id,
			"file:foto.png",
			"Foto %d" % r_idx,
			"",
			"",
			["caso_batida_moto"],
			{
				"shelf_collection": "caso_batida_moto",
				"shelf_collection_title": "Caso Batida Moto",
				"shelf_row": row_name,
				"shelf_row_index": r_idx,
			}
		))

	snap.rebuild_index()
	var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 12)

	# 2 fontes avulsas do sample + 1 única estante consolidada para os 10 livros da pasta-estante
	if shelves.size() != 3:
		printerr("  Esperado 3 estantes (2 avulsas + 1 coleção), obtido %d." % shelves.size())
		return false

	var col_shelf: ShelfProjection = shelves[2]
	if col_shelf.title != "Caso Batida Moto":
		printerr("  Título esperado 'Caso Batida Moto', obtido '%s'." % col_shelf.title)
		return false

	var books: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(col_shelf)
	if books.size() != 10:
		printerr("  Estante consolidada deveria conter 10 livros, obtido %d." % books.size())
		return false

	var row_layout: Dictionary = ShelfBookGroup.build_shelf_rows(books)
	var rows: Array = row_layout.get("rows", []) as Array
	if rows.size() != 5:
		printerr("  Estante consolidada deveria conter 5 prateleiras, obtido %d." % rows.size())
		return false

	return true


func test_build_all_shelves_legacy_10a_fallback_without_shelf_collection() -> bool:
	var standalone: SourceRecord = SourceRecord.new(
		"src_avulso",
		"Caderno Avulso",
		"pdf_doc",
		2026,
		"",
		"C:/Docs/Caderno Avulso.pdf",
		1,
		"page"
	)
	var legacy_doc: SourceRecord = SourceRecord.new(
		"src_l10a_bo",
		"Boletim",
		"pdf_doc",
		2026,
		"",
		"C:/Casos/Caso Batida Moto/01 Documentos/Boletim.pdf",
		2,
		"page"
	)
	var legacy_album: SourceRecord = SourceRecord.new(
		"src_l10a_lesoes",
		"Lesões",
		"image_folder",
		2026,
		"",
		"C:/Casos/Caso Batida Moto/02 Evidências/Lesões",
		1,
		"file"
	)
	var legacy_geral: SourceRecord = SourceRecord.new(
		"src_l10a_geral",
		"Geral — Anexos",
		"image_folder",
		2026,
		"",
		"C:/Casos/Caso Batida Moto",
		1,
		"file"
	)

	var anchors: Array[AnchorRecord] = [
		AnchorRecord.new("a_avulso", standalone.id, "page:1", "Página 1", "", "", ["pdf"], {}),
		AnchorRecord.new("a_bo_1", legacy_doc.id, "page:1", "Página 1", "", "", ["caso_batida_moto", "01_documentos", "pdf"], {"shelf_row": "01 Documentos", "shelf_row_index": 0}),
		AnchorRecord.new("a_bo_2", legacy_doc.id, "page:2", "Página 2", "", "", ["caso_batida_moto", "01_documentos", "pdf"], {"shelf_row": "01 Documentos", "shelf_row_index": 0}),
		AnchorRecord.new("a_les", legacy_album.id, "file:foto.jpeg", "Foto", "", "", ["caso_batida_moto", "02_evidencias"], {"shelf_row": "02 Evidências", "shelf_row_index": 1}),
		AnchorRecord.new("a_ger", legacy_geral.id, "file:nota.txt", "Nota", "", "", ["caso_batida_moto", "geral"], {"shelf_row": "Geral", "shelf_row_index": 2}),
	]
	var snap: CatalogSnapshot = CatalogSnapshot.new(
		"1.0.0",
		"legacy-10a",
		"",
		[standalone, legacy_doc, legacy_album, legacy_geral],
		anchors
	)

	var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 12)
	if shelves.size() != 2:
		printerr("  Fallback Lote 10A deveria gerar 2 estantes (1 avulsa + 1 consolidada), obtido %d." % shelves.size())
		return false
	if shelves[0].title != "Caderno Avulso":
		printerr("  Estante 0 deveria ser 'Caderno Avulso', obtido '%s'." % shelves[0].title)
		return false
	if shelves[1].title != "Caso Batida Moto":
		printerr("  Estante 1 deveria consolidar como 'Caso Batida Moto', obtido '%s'." % shelves[1].title)
		return false

	var books: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(shelves[1])
	if books.size() != 3:
		printerr("  Estante consolidada legada deveria conter 3 livros, obtido %d." % books.size())
		return false
	return true