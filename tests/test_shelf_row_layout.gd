class_name TestShelfRowLayout
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_fallback_without_shelf_row_preserves_default_layout", "callable": Callable(self, "test_fallback_without_shelf_row_preserves_default_layout")},
		{"name": "test_orders_rows_by_index_with_stable_name_fallback", "callable": Callable(self, "test_orders_rows_by_index_with_stable_name_fallback")},
		{"name": "test_dynamic_height_and_level_count_3_to_6", "callable": Callable(self, "test_dynamic_height_and_level_count_3_to_6")},
		{"name": "test_row_cap_merges_overflow_deterministically_without_losing_books", "callable": Callable(self, "test_row_cap_merges_overflow_deterministically_without_losing_books")},
		{"name": "test_preview_shows_shelf_row_and_truncates_utf8_label", "callable": Callable(self, "test_preview_shows_shelf_row_and_truncates_utf8_label")},
		{"name": "test_left_to_right_books_header_truncation_and_safe_y", "callable": Callable(self, "test_left_to_right_books_header_truncation_and_safe_y")},
	]


func _make_book(
	src_id: String,
	title: String,
	row_name: String,
	row_index: int,
	pages: int = 1
) -> ShelfBookGroup:
	var src: SourceRecord = SourceRecord.new(src_id, title, "pdf_doc", 2026, "", "user://fake/" + src_id + ".pdf", pages, "page", "#5A4636", "")
	var items: Array[ShelfItem] = []
	for p: int in range(1, maxi(pages, 1) + 1):
		var meta: Dictionary = {}
		if not row_name.is_empty():
			meta["shelf_row"] = row_name
		if row_index >= 0:
			meta["shelf_row_index"] = row_index
		var anc: AnchorRecord = AnchorRecord.new("anc_%s_%d" % [src_id, p], src_id, "page:%d" % p, "Página %d" % p, "", "", ["caso"], meta)
		items.append(ShelfItem.new(anc, src, src_id, anc.locator, anc.title, src.get_spine_color()))
	return ShelfBookGroup.new("book:" + src_id, src_id, src, title, src.get_spine_color(), items, row_name, row_index)


func test_fallback_without_shelf_row_preserves_default_layout() -> bool:
	var repo: CatalogRepository = CatalogRepository.new()
	var loaded: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not loaded.ok or loaded.snapshot == null:
		return false

	var mecha_proj: ShelfProjection = ShelfQuery.build_shelf_by_tag(loaded.snapshot, "mecha")
	var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(mecha_proj)
	var layout: Dictionary = ShelfBookGroup.build_shelf_rows(groups)

	if bool(layout.get("has_labeled_rows", true)):
		printerr("  Estante sem shelf_row não deveria ativar layout rotulado.")
		return false
	if int(layout.get("level_count", 0)) != ShelfBookGroup.MIN_SHELF_ROWS:
		printerr("  Esperado level_count == 3 no fallback, obtido %d." % int(layout.get("level_count", 0)))
		return false
	if not (layout.get("rows", []) as Array).is_empty():
		printerr("  rows deveria ser vazio no modo fallback.")
		return false
	var h3: float = ShelfBookGroup.compute_shelf_height(3)
	if not is_equal_approx(h3, ShelfBookGroup.DEFAULT_SHELF_HEIGHT):
		printerr("  Altura para 3 níveis deveria permanecer %.2f, obtido %.2f." % [ShelfBookGroup.DEFAULT_SHELF_HEIGHT, h3])
		return false
	return true


func test_orders_rows_by_index_with_stable_name_fallback() -> bool:
	var books: Array[ShelfBookGroup] = [
		_make_book("s_geral", "Resumo", "", -1, 1),
		_make_book("s_evid", "Fotos", "02 Evidências", 1, 4),
		_make_book("s_doc", "Boletim", "01 Documentos", 0, 3),
		_make_book("s_extra_b", "Extras B", "Zeta", -1, 1),
		_make_book("s_extra_a", "Extras A", "Alfa", -1, 1),
		_make_book("s_doc2", "Laudo", "01 Documentos", 0, 2),
	]

	var layout: Dictionary = ShelfBookGroup.build_shelf_rows(books)
	if not bool(layout.get("has_labeled_rows", false)):
		printerr("  Esperado has_labeled_rows == true.")
		return false

	var rows: Array = layout.get("rows", []) as Array
	if rows.size() != 5:
		printerr("  Esperado 5 linhas distintas, obtido %d." % rows.size())
		return false

	var expected_order: Array[String] = ["01 Documentos", "02 Evidências", "Alfa", "Zeta", "Geral"]
	for idx: int in range(expected_order.size()):
		var row_name: String = str((rows[idx] as Dictionary).get("row_name", ""))
		if row_name != expected_order[idx]:
			printerr("  Ordem divergente no índice %d: esperado '%s', obtido '%s'." % [idx, expected_order[idx], row_name])
			return false

	var doc_books: Array = (rows[0] as Dictionary).get("books", []) as Array
	if doc_books.size() != 2:
		printerr("  '01 Documentos' deveria agrupar 2 livros, obtido %d." % doc_books.size())
		return false
	return true


func test_dynamic_height_and_level_count_3_to_6() -> bool:
	var h3: float = ShelfBookGroup.compute_shelf_height(3)
	var h4: float = ShelfBookGroup.compute_shelf_height(4)
	var h5: float = ShelfBookGroup.compute_shelf_height(5)
	var h6: float = ShelfBookGroup.compute_shelf_height(6)

	if not is_equal_approx(h3, 2.4):
		printerr("  h3 esperado 2.40, obtido %.3f." % h3)
		return false
	if h4 < h3 - 0.001 or h5 <= h4 or h6 <= h5:
		printerr("  Crescimento de altura inconsistente: h3=%.2f h4=%.2f h5=%.2f h6=%.2f" % [h3, h4, h5, h6])
		return false

	var two_row_books: Array[ShelfBookGroup] = [
		_make_book("a", "A", "01 Doc", 0, 1),
		_make_book("b", "B", "02 Fotos", 1, 1),
	]
	var two_layout: Dictionary = ShelfBookGroup.build_shelf_rows(two_row_books)
	if int(two_layout.get("level_count", 0)) != 3:
		printerr("  2 linhas rotuladas devem manter piso mínimo de 3 níveis.")
		return false
	return true


func test_row_cap_merges_overflow_deterministically_without_losing_books() -> bool:
	var books: Array[ShelfBookGroup] = []
	for i: int in range(8):
		books.append(_make_book("s_%d" % i, "Livro %d" % i, "%02d Pasta %d" % [i + 1, i + 1], i, i + 1))

	var layout: Dictionary = ShelfBookGroup.build_shelf_rows(books, ShelfBookGroup.MAX_SHELF_ROWS)
	if not bool(layout.get("overflow_merged", false)):
		printerr("  8 prateleiras deveriam acionar overflow_merged == true.")
		return false
	if int(layout.get("level_count", 0)) != 6:
		printerr("  level_count esperado 6, obtido %d." % int(layout.get("level_count", 0)))
		return false

	var rows: Array = layout.get("rows", []) as Array
	if rows.size() != 6:
		printerr("  rows.size() esperado 6, obtido %d." % rows.size())
		return false

	var last_row: Dictionary = rows[5] as Dictionary
	if not bool(last_row.get("is_overflow", false)) or int(last_row.get("overflow_row_count", 0)) != 3:
		printerr("  Última prateleira deveria consolidar 3 linhas excedentes: %s" % str(last_row))
		return false
	if str(last_row.get("row_name", "")) != "Outros (3)":
		printerr("  Nome esperado 'Outros (3)', obtido '%s'." % str(last_row.get("row_name", "")))
		return false

	var total_books_preserved: int = 0
	for r_var: Variant in rows:
		total_books_preserved += ((r_var as Dictionary).get("books", []) as Array).size()
	if total_books_preserved != 8:
		printerr("  Nenhum livro deveria ser perdido no cap (esperado 8, obtido %d)." % total_books_preserved)
		return false
	return true


func test_preview_shows_shelf_row_and_truncates_utf8_label() -> bool:
	var book: ShelfBookGroup = _make_book("s_bo", "Boletim de Ocorrência", "01 Documentos Oficiais", 0, 3)
	var cover_item: ShelfItem = book.build_cover_preview_item()
	var preview: Dictionary = BookPreviewPanel.build_preview_data(cover_item, 0, 1)

	if str(preview.get("shelf_row", "")) != "01 Documentos Oficiais":
		printerr("  Preview deveria expor shelf_row, obtido '%s'." % str(preview.get("shelf_row", "")))
		return false
	if str(preview.get("excerpt", "")) != BookPreviewPanel.EMPTY_NOTE_TEXT:
		printerr("  Chaves internas de layout não deveriam poluir excerpt sem nota: '%s'." % str(preview.get("excerpt", "")))
		return false

	var long_row: String = "01 Documentação Técnica e Perícias Complementares"
	var truncated: String = ShelfBookGroup.truncate_row_label(long_row, 24)
	if truncated.length() > 24 or not truncated.ends_with("..."):
		printerr("  Truncamento de etiqueta falhou (len=%d): '%s'" % [truncated.length(), truncated])
		return false
	if not truncated.contains("Documentação"):
		printerr("  Acentuação UTF-8 perdida no truncamento: '%s'" % truncated)
		return false
	return true


func test_left_to_right_books_header_truncation_and_safe_y() -> bool:
	# 1. Livros posicionados da esquerda (+X) para a direita (-X) na frente (-Z) da estante
	var widths: Array[float] = [0.12, 0.10, 0.14]
	var inner_width: float = 1.64
	var gap: float = 0.024
	var xs: Array[float] = ShelfBookGroup.compute_row_book_x_positions(widths, inner_width, gap)
	if xs.size() != 3:
		printerr("  Esperado 3 posições X, obtido %d." % xs.size())
		return false
	if not (xs[0] > xs[1] and xs[1] > xs[2]):
		printerr("  Ordem esquerda->direita (+X -> -X) violada: %s" % str(xs))
		return false
	if not is_equal_approx(xs[0], inner_width * 0.5 - widths[0] * 0.5):
		printerr("  Primeiro livro não alinhou à borda esquerda: %.4f" % xs[0])
		return false
	var edge_gap_01: float = (xs[0] - widths[0] * 0.5) - (xs[1] + widths[1] * 0.5)
	if absf(edge_gap_01 - gap) > 0.001:
		printerr("  Espaçamento entre livro 0 e 1 divergente: %.4f" % edge_gap_01)
		return false

	# 2. Truncamento UTF-8 do título do topo da estante
	var long_title: String = "Documentação Jurídica Extraordinária de Sinistro Rodoviário"
	var short_title: String = ShelfBookGroup.truncate_header_title(long_title)
	if short_title.length() > ShelfBookGroup.HEADER_TITLE_MAX_CHARS or not short_title.ends_with("..."):
		printerr("  Truncamento do título de topo falhou (len=%d): '%s'" % [short_title.length(), short_title])
		return false
	if not short_title.contains("Documentação"):
		printerr("  Acentuação UTF-8 perdida no título de topo: '%s'" % short_title)
		return false

	# 3. Folga vertical segura acima da tábua superior para 3 a 6 prateleiras
	var prev_clearance: float = 0.0
	for levels: int in [3, 4, 5, 6]:
		var h: float = ShelfBookGroup.compute_shelf_height(levels)
		var header_y: float = ShelfBookGroup.compute_header_label_y(h, levels)
		var clearance: float = header_y - h
		if clearance < ShelfBookGroup.HEADER_BASE_CLEARANCE_Y - 0.0001:
			printerr("  Folga do título insuficiente para %d prateleiras: %.3f" % [levels, clearance])
			return false
		if levels > 3 and clearance <= prev_clearance:
			printerr("  Folga deveria crescer em estantes mais altas (%d prateleiras)." % levels)
			return false
		prev_clearance = clearance

	return true