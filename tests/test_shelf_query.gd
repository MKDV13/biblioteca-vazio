class_name TestShelfQuery
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_list_all_tags_sorted_unique", "callable": Callable(self, "test_list_all_tags_sorted_unique")},
		{"name": "test_build_shelf_by_tag_mecha_cross_source", "callable": Callable(self, "test_build_shelf_by_tag_mecha_cross_source")},
		{"name": "test_build_shelf_by_missing_tag_returns_empty", "callable": Callable(self, "test_build_shelf_by_missing_tag_returns_empty")},
		{"name": "test_build_all_shelves_respects_max_shelves", "callable": Callable(self, "test_build_all_shelves_respects_max_shelves")},
		{"name": "test_compute_deterministic_slots_and_clearance", "callable": Callable(self, "test_compute_deterministic_slots_and_clearance")},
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