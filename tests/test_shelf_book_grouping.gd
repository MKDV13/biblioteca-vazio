class_name TestShelfBookGrouping
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_groups_multipage_pdf_into_single_book", "callable": Callable(self, "test_groups_multipage_pdf_into_single_book")},
		{"name": "test_groups_cross_source_tag_shelf_preserving_each_source", "callable": Callable(self, "test_groups_cross_source_tag_shelf_preserving_each_source")},
		{"name": "test_book_projection_and_composite_id_roundtrip", "callable": Callable(self, "test_book_projection_and_composite_id_roundtrip")},
		{"name": "test_thickness_factor_scales_and_clamps", "callable": Callable(self, "test_thickness_factor_scales_and_clamps")},
	]


func test_groups_multipage_pdf_into_single_book() -> bool:
	var pdf_source: SourceRecord = SourceRecord.new(
		"src_handwrite_pdf",
		"Terceiro teste real do Handwrite",
		"pdf_doc",
		2026,
		"2026-12-22",
		"user://handwrite.pdf",
		3,
		"page",
		"#6A4C3B",
		"PDF manuscrito de 3 páginas"
	)
	var anchors: Array[AnchorRecord] = [
		AnchorRecord.new("anc_p1", pdf_source.id, "page:1", "Página 1", "", "Nota da página 1", ["pdf", "manuscrito"], {}),
		AnchorRecord.new("anc_p2", pdf_source.id, "page:2", "Página 2", "", "", ["pdf"], {}),
		AnchorRecord.new("anc_p3", pdf_source.id, "page:3", "Página 3", "", "Nota da página 3", ["pdf", "rascunho"], {}),
	]
	var snapshot: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "test-pdf", "", [pdf_source], anchors)

	var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snapshot, "by_source", 12)
	if shelves.size() != 1:
		printerr("  Esperado 1 estante by_source, obtido %d." % shelves.size())
		return false

	var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(shelves[0])
	if groups.size() != 1:
		printerr("  PDF de 3 páginas deveria virar 1 livro, obtido %d." % groups.size())
		return false

	var book: ShelfBookGroup = groups[0]
	if book.page_count != 3 or book.items.size() != 3:
		printerr("  Esperado page_count == 3 e 3 items preservados, obtido %d / %d." % [book.page_count, book.items.size()])
		return false
	if book.title != "Terceiro teste real do Handwrite":
		printerr("  Título do livro agrupado divergente: %s" % book.title)
		return false
	if book.items[0].locator != "page:1" or book.items[1].locator != "page:2" or book.items[2].locator != "page:3":
		printerr("  Ordem ou locators das páginas alterados no agrupamento.")
		return false

	# Também agrupa em estante por tag (#pdf) em 1 único livro de 3 páginas
	var tag_shelf: ShelfProjection = ShelfQuery.build_shelf_by_tag(snapshot, "pdf")
	var tag_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(tag_shelf)
	if tag_groups.size() != 1 or tag_groups[0].page_count != 3:
		printerr("  Estante #pdf deveria agrupar as 3 páginas do mesmo PDF em 1 livro.")
		return false

	# Prévia da capa sem chamar sidecar
	var cover_item: ShelfItem = book.build_cover_preview_item()
	var preview_data: Dictionary = BookPreviewPanel.build_preview_data(cover_item, 0, 1)
	if str(preview_data.get("locator", "")) != "3 páginas":
		printerr("  Locator de prévia esperado '3 páginas', obtido '%s'." % str(preview_data.get("locator", "")))
		return false
	if not str(preview_data.get("tags_text", "")).contains("#manuscrito") or not str(preview_data.get("tags_text", "")).contains("#rascunho"):
		printerr("  Tags agregadas ausentes na prévia: %s" % str(preview_data.get("tags_text", "")))
		return false
	if str(preview_data.get("excerpt", "")) != "Nota da página 1":
		printerr("  Resumo da capa divergente: %s" % str(preview_data.get("excerpt", "")))
		return false
	return true


func test_groups_cross_source_tag_shelf_preserving_each_source() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var loaded: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not loaded.ok or loaded.snapshot == null:
		return false

	var mecha_shelf: ShelfProjection = ShelfQuery.build_shelf_by_tag(loaded.snapshot, "mecha")
	var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(mecha_shelf)
	if groups.size() != 2:
		printerr("  #mecha deveria gerar 2 livros distintos (2 sources), obtido %d." % groups.size())
		return false
	if groups[0].source_id != "src_caderno_2017_01" or groups[0].page_count != 1:
		printerr("  Livro 0 divergente em #mecha.")
		return false
	if groups[1].source_id != "src_notion_sonhos_2025" or groups[1].page_count != 1:
		printerr("  Livro 1 divergente em #mecha.")
		return false
	return true


func test_book_projection_and_composite_id_roundtrip() -> bool:
	var src: SourceRecord = SourceRecord.new("src_doc_a", "Caderno A", "notebook_scan", 2017, "", "res://fake", 2, "page")
	var anc_1: AnchorRecord = AnchorRecord.new("a1", src.id, "page:1", "P1", "", "", ["mecha"], {})
	var anc_2: AnchorRecord = AnchorRecord.new("a2", src.id, "page:2", "P2", "", "", ["mecha"], {})
	var snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "test", "", [src], [anc_1, anc_2])

	var tag_shelf: ShelfProjection = ShelfQuery.build_shelf_by_tag(snap, "mecha")
	var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(tag_shelf)
	var book_proj: ShelfProjection = groups[0].to_projection(tag_shelf)
	if book_proj.items.size() != 2:
		printerr("  Projeção do livro deveria preservar 2 âncoras.")
		return false

	var parsed: Dictionary = ShelfBookGroup.parse_book_shelf_id(book_proj.shelf_id)
	if str(parsed.get("parent_shelf_id", "")) != "tag:mecha" or str(parsed.get("source_id", "")) != "src_doc_a":
		printerr("  parse_book_shelf_id divergente: %s" % str(parsed))
		return false
	return true


func test_thickness_factor_scales_and_clamps() -> bool:
	var f0: float = ShelfBookGroup.compute_thickness_factor(0)
	var f1: float = ShelfBookGroup.compute_thickness_factor(1)
	var f3: float = ShelfBookGroup.compute_thickness_factor(3)
	var f20: float = ShelfBookGroup.compute_thickness_factor(20)
	var f999: float = ShelfBookGroup.compute_thickness_factor(999)

	if not is_equal_approx(f0, f1):
		printerr("  page_count=0 deveria usar piso seguro igual a 1.")
		return false
	if not (f1 < f3 and f3 < f20 and f20 <= f999):
		printerr("  Escala de espessura não é monotônica: %.3f, %.3f, %.3f, %.3f" % [f1, f3, f20, f999])
		return false
	if f999 > ShelfBookGroup.MAX_THICKNESS_FACTOR + 0.0001:
		printerr("  Espessura excedeu o teto máximo: %.3f" % f999)
		return false
	return true