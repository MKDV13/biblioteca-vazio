class_name TestBookChapterTree
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_nested_chapter_path_and_chapter_label_hierarchy", "callable": Callable(self, "test_nested_chapter_path_and_chapter_label_hierarchy")},
		{"name": "test_multipage_pdf_grouped_inside_folder_and_standalone", "callable": Callable(self, "test_multipage_pdf_grouped_inside_folder_and_standalone")},
		{"name": "test_flat_fallback_for_legacy_sources_without_chapters", "callable": Callable(self, "test_flat_fallback_for_legacy_sources_without_chapters")},
		{"name": "test_index_mapping_integrity_no_losses_or_duplicates", "callable": Callable(self, "test_index_mapping_integrity_no_losses_or_duplicates")},
	]


func _make_item(
	src: SourceRecord,
	anc_id: String,
	locator: String,
	title: String,
	meta: Dictionary = {}
) -> ShelfItem:
	var anc: AnchorRecord = AnchorRecord.new(anc_id, src.id, locator, title, "", "", ["teste"], meta)
	return ShelfItem.new(anc, src, src.id, locator, title, src.get_spine_color())


func test_nested_chapter_path_and_chapter_label_hierarchy() -> bool:
	var album_src: SourceRecord = SourceRecord.new(
		"src_evidencias",
		"Evidências",
		"image_folder",
		2026,
		"",
		"C:/Casos/Caso/02 Evidências/Fotos",
		4,
		"file"
	)
	var items: Array[ShelfItem] = [
		_make_item(album_src, "a0", "file:capa.png", "capa", {"chapter_path": []}),
		_make_item(album_src, "a1", "file:Lesões/foto_01.png", "foto_01", {"chapter_path": ["Lesões"]}),
		_make_item(album_src, "a2", "file:Lesões/Joelho/detalhe.jpeg", "detalhe", {"chapter_path": ["Lesões", "Joelho"]}),
		_make_item(album_src, "a3", "file:Calça/rasgo.png", "rasgo", {"chapter_path": [], "chapter_label": "Calça"}),
	]

	var result: Dictionary = BookChapterTree.build(items)
	if not bool(result.get("has_groups", false)) or int(result.get("leaf_count", 0)) != 4:
		printerr("  Esperado has_groups=true e leaf_count=4, obtido: %s" % str(result))
		return false

	var nodes: Array = result.get("nodes", []) as Array
	if nodes.size() != 3:
		printerr("  Esperado 3 nós raiz (capa, Lesões, Calça), obtido %d." % nodes.size())
		return false

	var n0: Dictionary = nodes[0] as Dictionary
	if str(n0.get("kind", "")) != BookChapterTree.KIND_LEAF or int(n0.get("item_index", -1)) != 0:
		printerr("  Nó 0 deveria ser folha de índice 0: %s" % str(n0))
		return false

	var n1: Dictionary = nodes[1] as Dictionary
	if str(n1.get("kind", "")) != BookChapterTree.KIND_GROUP or str(n1.get("label", "")) != "Lesões":
		printerr("  Nó 1 deveria ser grupo 'Lesões': %s" % str(n1))
		return false
	var lesoes_children: Array = n1.get("children", []) as Array
	if lesoes_children.size() != 2:
		printerr("  'Lesões' deveria conter 2 filhos (foto_01 + Joelho), obtido %d." % lesoes_children.size())
		return false
	var joelho_group: Dictionary = lesoes_children[1] as Dictionary
	if str(joelho_group.get("kind", "")) != BookChapterTree.KIND_GROUP or str(joelho_group.get("label", "")) != "Joelho":
		printerr("  Subcapítulo 'Joelho' não encontrado em 'Lesões'.")
		return false
	var joelho_leaves: Array = joelho_group.get("children", []) as Array
	if joelho_leaves.size() != 1 or int((joelho_leaves[0] as Dictionary).get("item_index", -1)) != 2:
		printerr("  Folha em 'Lesões/Joelho' deveria apontar para item_index 2.")
		return false

	var n2: Dictionary = nodes[2] as Dictionary
	if str(n2.get("kind", "")) != BookChapterTree.KIND_GROUP or str(n2.get("label", "")) != "Calça":
		printerr("  Nó 2 deveria usar chapter_label 'Calça': %s" % str(n2))
		return false

	return true


func test_multipage_pdf_grouped_inside_folder_and_standalone() -> bool:
	var album_src: SourceRecord = SourceRecord.new(
		"src_laudos",
		"Laudos",
		"image_folder",
		2026,
		"",
		"C:/Casos/Caso/01 Docs/Laudos",
		5,
		"file"
	)
	var items: Array[ShelfItem] = []
	for p: int in range(1, 5):
		items.append(_make_item(
			album_src,
			"a_bo_%d" % p,
			"file:Oficiais/BO202606091804976.pdf.pdf#page=%d" % p,
			"BO202606091804976 — Página %d" % p,
			{"chapter_path": ["Oficiais"]}
		))
	# PDF de 1 única página não deve criar pasta redundante
	items.append(_make_item(
		album_src,
		"a_unico",
		"file:Oficiais/recibo.pdf#page=1",
		"recibo — Página 1",
		{"chapter_path": ["Oficiais"]}
	))

	var result: Dictionary = BookChapterTree.build(items)
	var root_nodes: Array = result.get("nodes", []) as Array
	if root_nodes.size() != 1:
		printerr("  Esperado 1 ramo raiz 'Oficiais', obtido %d." % root_nodes.size())
		return false

	var oficiais: Dictionary = root_nodes[0] as Dictionary
	var children: Array = oficiais.get("children", []) as Array
	if children.size() != 2:
		printerr("  'Oficiais' deveria conter 2 filhos (grupo BO + folha recibo), obtido %d." % children.size())
		return false

	var bo_group: Dictionary = children[0] as Dictionary
	if str(bo_group.get("group_kind", "")) != BookChapterTree.GROUP_PDF_DOC:
		printerr("  BO deveria ser grupo pdf_doc.")
		return false
	if str(bo_group.get("label", "")) != "BO202606091804976 (4 págs.)":
		printerr("  Rótulo do grupo PDF divergente: '%s'" % str(bo_group.get("label", "")))
		return false

	var bo_pages: Array = bo_group.get("children", []) as Array
	if bo_pages.size() != 4:
		printerr("  Grupo BO deveria ter 4 páginas folha, obtido %d." % bo_pages.size())
		return false
	if str((bo_pages[0] as Dictionary).get("label", "")) != "Página 1" or str((bo_pages[3] as Dictionary).get("label", "")) != "Página 4":
		printerr("  Rótulos de páginas folha divergentes: %s / %s" % [str(bo_pages[0]), str(bo_pages[3])])
		return false

	var single_leaf: Dictionary = children[1] as Dictionary
	if str(single_leaf.get("kind", "")) != BookChapterTree.KIND_LEAF or int(single_leaf.get("item_index", -1)) != 4:
		printerr("  PDF de 1 página deveria ficar como folha direta (índice 4).")
		return false

	# Também testa PDF standalone (SourceRecord tipo pdf_doc com locators page:1..3)
	var standalone_pdf: SourceRecord = SourceRecord.new(
		"src_handwrite",
		"Terceiro teste real do Handwrite",
		"pdf_doc",
		2026,
		"",
		"user://handwrite.pdf",
		3,
		"page"
	)
	var standalone_items: Array[ShelfItem] = [
		_make_item(standalone_pdf, "h1", "page:1", "Página 1"),
		_make_item(standalone_pdf, "h2", "page:2", "Página 2"),
		_make_item(standalone_pdf, "h3", "page:3", "Página 3"),
	]
	var standalone_tree: Dictionary = BookChapterTree.build(standalone_items)
	var s_nodes: Array = standalone_tree.get("nodes", []) as Array
	if s_nodes.size() != 1 or str((s_nodes[0] as Dictionary).get("label", "")) != "Terceiro teste real do Handwrite (3 págs.)":
		printerr("  PDF standalone multipágina deveria agrupar em 1 nó: %s" % str(s_nodes))
		return false

	return true


func test_flat_fallback_for_legacy_sources_without_chapters() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var loaded: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not loaded.ok or loaded.snapshot == null:
		return false

	# Estante por fonte antiga: Caderno de Rascunhos 2017 (notebook_scan com page:12, page:18 — NÃO é PDF)
	var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(loaded.snapshot, "by_source", 12)
	if shelves.size() < 2:
		return false

	var caderno_tree: Dictionary = BookChapterTree.build(shelves[0].items)
	if bool(caderno_tree.get("has_groups", true)):
		printerr("  Caderno de Rascunhos 2017 não deveria criar grupos (fallback plano esperado).")
		return false
	var caderno_nodes: Array = caderno_tree.get("nodes", []) as Array
	if caderno_nodes.size() != shelves[0].items.size():
		printerr("  Fallback plano perdeu nós no Caderno de Rascunhos.")
		return false

	# Estante cruzada #mecha (2 fontes antigas): deve manter folhas diretas com título da fonte
	var mecha_proj: ShelfProjection = ShelfQuery.build_shelf_by_tag(loaded.snapshot, "mecha")
	var mecha_tree: Dictionary = BookChapterTree.build(mecha_proj.items)
	if bool(mecha_tree.get("has_groups", true)):
		printerr("  Estante #mecha antiga não deveria criar grupos.")
		return false
	var mecha_nodes: Array = mecha_tree.get("nodes", []) as Array
	if mecha_nodes.size() != 2:
		printerr("  Esperado 2 folhas diretas em #mecha, obtido %d." % mecha_nodes.size())
		return false
	var first_label: String = str((mecha_nodes[0] as Dictionary).get("label", ""))
	if not first_label.contains("Caderno de Rascunhos 2017"):
		printerr("  Folha em estante multi-fonte deveria preservar título da fonte: '%s'" % first_label)
		return false

	return true


func test_index_mapping_integrity_no_losses_or_duplicates() -> bool:
	var src_a: SourceRecord = SourceRecord.new("src_a", "Álbum A", "image_folder", 2026, "", "C:/A", 6, "file")
	var src_b: SourceRecord = SourceRecord.new("src_b", "Boletim B", "pdf_doc", 2026, "", "C:/B.pdf", 2, "page")

	var items: Array[ShelfItem] = [
		_make_item(src_a, "i0", "file:01/a.png", "a", {"chapter_path": ["01"]}),
		_make_item(src_a, "i1", "file:01/doc.pdf#page=1", "doc — Página 1", {"chapter_path": ["01"]}),
		_make_item(src_a, "i2", "file:01/doc.pdf#page=2", "doc — Página 2", {"chapter_path": ["01"]}),
		_make_item(src_a, "i3", "file:02/Sub/b.jpeg", "b", {"chapter_path": ["02", "Sub"]}),
		_make_item(src_a, "i4", "file:solto.txt", "solto", {}),
		_make_item(src_b, "i5", "page:1", "Página 1", {}),
		_make_item(src_b, "i6", "page:2", "Página 2", {}),
	]

	var tree: Dictionary = BookChapterTree.build(items)
	var leaf_indices: Array[int] = BookChapterTree.collect_leaf_indices(tree)
	if int(tree.get("leaf_count", 0)) != items.size() or leaf_indices.size() != items.size():
		printerr("  Contagem divergente: esperado %d, obtido count=%d leaves=%d." % [items.size(), int(tree.get("leaf_count", 0)), leaf_indices.size()])
		return false

	var seen: Dictionary = {}
	for idx: int in leaf_indices:
		if idx < 0 or idx >= items.size() or seen.has(idx):
			printerr("  Índice inválido ou duplicado no sumário: %d (%s)" % [idx, str(leaf_indices)])
			return false
		seen[idx] = true

	var expected_order: Array[int] = [0, 1, 2, 3, 4, 5, 6]
	if leaf_indices != expected_order:
		printerr("  Ordem dos índices alterada: esperado %s, obtido %s" % [str(expected_order), str(leaf_indices)])
		return false

	return true