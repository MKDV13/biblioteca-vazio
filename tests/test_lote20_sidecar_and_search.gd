class_name TestLote20SidecarAndSearch
extends RefCounted

const TMP_PDF_PATH: String = "user://test_lote20_integration.pdf"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_catalog_search_parse_query_ptbr_and_aliases", "callable": Callable(self, "test_catalog_search_parse_query_ptbr_and_aliases")},
		{"name": "test_catalog_search_filters_postits_fulltext_and_determinism", "callable": Callable(self, "test_catalog_search_filters_postits_fulltext_and_determinism")},
		{"name": "test_integration_loader_max_side_384_and_fts5_search", "callable": Callable(self, "test_integration_loader_max_side_384_and_fts5_search")},
	]


func _build_fixture_snapshot() -> CatalogSnapshot:
	var src_pdf: SourceRecord = SourceRecord.new(
		"src_pdf_rel",
		"Relatório de Articulação",
		"pdf_doc",
		2026,
		"2026-12-25",
		"user://relatorio_articulacao.pdf",
		3,
		"page",
		"#8C3B2B",
		"Estudo técnico sobre névoa e engrenagens."
	)
	var src_docx: SourceRecord = SourceRecord.new(
		"src_docx_notas",
		"Notas do Projeto",
		"docx_doc",
		2026,
		"2026-12-20",
		"user://notas_projeto.docx",
		2,
		"section",
		"#2E4A62",
		"Anotações sobre iluminação quente e escala."
	)
	var src_img: SourceRecord = SourceRecord.new(
		"src_img_capa",
		"Prancha Ilustrada",
		"image_file",
		2025,
		"2025-10-10",
		"user://prancha.png",
		1,
		"file",
		"#445566",
		"Referência visual de hangar."
	)

	var a1: AnchorRecord = AnchorRecord.new(
		"anc_p1",
		"src_pdf_rel",
		"page:1",
		"Introdução à Névoa",
		"",
		"Primeira página com conceitos básicos.",
		["nevoa", "estudo"],
		{"shelf_collection": "engenharia", "shelf_collection_title": "Engenharia"}
	)
	var a2: AnchorRecord = AnchorRecord.new(
		"anc_p2",
		"src_pdf_rel",
		"page:2",
		"Junta Hidráulica",
		"",
		"Esquema de torque e pressão.",
		["mecha", "estudo"],
		{}
	)
	var a3: AnchorRecord = AnchorRecord.new(
		"anc_d1",
		"src_docx_notas",
		"section:1",
		"Coração do Sistema",
		"",
		"Resumo de arquitetura offline.",
		["arquitetura"],
		{}
	)
	var a_postit: AnchorRecord = AnchorRecord.new(
		"anc_pi1",
		"src_pdf_rel",
		"page:2",
		"",
		"",
		"Revisar cálculo de articulação urgente",
		["revisar", "mecha"],
		PostitQuery.build_postit_meta("pink", 0.72, 0.25)
	)
	var a_postit_yellow: AnchorRecord = AnchorRecord.new(
		"anc_pi2",
		"src_docx_notas",
		"section:1",
		"",
		"",
		"Conferir paleta âmbar",
		["paleta"],
		PostitQuery.build_postit_meta("yellow", 0.30, 0.40)
	)
	var a_img: AnchorRecord = AnchorRecord.new(
		"anc_i1",
		"src_img_capa",
		"file:prancha.png",
		"Hangar Noturno",
		"",
		"Vista lateral da armadura.",
		["mecha"],
		{}
	)

	return CatalogSnapshot.new(
		"1.0.0",
		"test-lote20",
		"2026-12-25T00:00:00Z",
		[src_pdf, src_docx, src_img],
		[a1, a2, a3, a_postit, a_postit_yellow, a_img]
	)


func test_catalog_search_parse_query_ptbr_and_aliases() -> bool:
	var empty_q: Dictionary = CatalogSearch.parse_query("   ")
	if not bool(empty_q.get("is_empty", false)):
		printerr("  Query vazia deveria marcar is_empty=true.")
		return false

	var q: Dictionary = CatalogSearch.parse_query("Articulação #Mecha cor:rosa tipo:pdf \"luz quente\"")
	var terms: Array[String] = q["terms"] as Array[String]
	var tags: Array[String] = q["tags"] as Array[String]
	var colors: Array[String] = q["colors"] as Array[String]
	var types: Array[String] = q["types"] as Array[String]

	if not terms.has("articulacao") or not terms.has("luz quente"):
		printerr("  Termos normalizados inesperados: %s" % str(terms))
		return false
	if not tags.has("mecha"):
		printerr("  Tags inesperadas: %s" % str(tags))
		return false
	if not colors.has("pink"):
		printerr("  Alias cor:rosa deveria mapear para pink: %s" % str(colors))
		return false
	if not types.has("pdf"):
		printerr("  Alias tipo:pdf inesperado: %s" % str(types))
		return false
	return true


func test_catalog_search_filters_postits_fulltext_and_determinism() -> bool:
	var snap: CatalogSnapshot = _build_fixture_snapshot()

	if not CatalogSearch.search(snap, "").is_empty():
		printerr("  Query vazia deveria retornar array vazio.")
		return false

	# Accent-insensitive PT-BR
	var accent_hits: Array[Dictionary] = CatalogSearch.search(snap, "coracao")
	if accent_hits.is_empty() or str(accent_hits[0].get("anchor_id", "")) != "anc_d1":
		printerr("  Busca accent-insensitive 'coracao' falhou: %s" % str(accent_hits))
		return false

	# #tag + tipo:pdf
	var tag_pdf_hits: Array[Dictionary] = CatalogSearch.search(snap, "#mecha tipo:pdf")
	if tag_pdf_hits.is_empty():
		printerr("  Busca '#mecha tipo:pdf' não retornou resultados.")
		return false
	for h: Dictionary in tag_pdf_hits:
		if str(h.get("source_id", "")) != "src_pdf_rel":
			printerr("  Filtro tipo:pdf vazou fonte errada: %s" % str(h))
			return false

	# Filtro cor:rosa retorna apenas post-it rosa e preserva item_index = 1 (page:2)
	var pink_hits: Array[Dictionary] = CatalogSearch.search(snap, "cor:rosa urgente")
	if pink_hits.size() != 1:
		printerr("  Esperado exatamente 1 post-it rosa para 'cor:rosa urgente', obtido %d" % pink_hits.size())
		return false
	var pi_hit: Dictionary = pink_hits[0]
	if str(pi_hit.get("match_kind", "")) != "postit" or str(pi_hit.get("postit_color", "")) != "pink":
		printerr("  Metadados do post-it inválidos: %s" % str(pi_hit))
		return false
	if int(pi_hit.get("item_index", -1)) != 1:
		printerr("  item_index de page:2 deveria ser 1, obtido %d" % int(pi_hit.get("item_index", -1)))
		return false

	# Fusão de extra_fulltext_hits
	var ft_extra: Array = [
		{
			"source_id": "src_pdf_rel",
			"locator": "page:1",
			"title": "Trecho FTS5",
			"snippet": "encontrado via indice sqlite",
			"rank": -3.2,
		}
	]
	var combined_a: Array[Dictionary] = CatalogSearch.search(snap, "nevoa", 20, ft_extra)
	var combined_b: Array[Dictionary] = CatalogSearch.search(snap, "nevoa", 20, ft_extra)
	var found_ft: bool = false
	for h: Dictionary in combined_a:
		if str(h.get("match_kind", "")) == "fulltext" and str(h.get("anchor_id", "")) == "anc_p1":
			found_ft = true
	if not found_ft:
		printerr("  Hit fulltext não foi fundido corretamente: %s" % str(combined_a))
		return false

	# Determinismo
	if combined_a.size() != combined_b.size():
		printerr("  Tamanhos divergentes entre buscas idênticas.")
		return false
	for i: int in range(combined_a.size()):
		if str(combined_a[i].get("source_id", "")) != str(combined_b[i].get("source_id", "")) or str(combined_a[i].get("match_kind", "")) != str(combined_b[i].get("match_kind", "")) or str(combined_a[i].get("locator", "")) != str(combined_b[i].get("locator", "")):
			printerr("  Ordenação não determinística no índice %d." % i)
			return false

	var matched_ids: Dictionary = CatalogSearch.collect_matching_source_ids(pink_hits)
	if matched_ids.size() != 1 or not matched_ids.has("src_pdf_rel"):
		printerr("  collect_matching_source_ids retornou mapa inesperado: %s" % str(matched_ids))
		return false

	return true


func test_integration_loader_max_side_384_and_fts5_search() -> bool:
	var py_bin: String = SidecarRunner.resolve_python_executable()
	if py_bin.is_empty():
		printerr("  Python não encontrado para integração do Lote 20.")
		return false

	var pdf_fs: String = ProjectSettings.globalize_path(TMP_PDF_PATH)
	var py_code: String = (
		"import sys; from pypdf import PdfWriter; "
		+ "w = PdfWriter(); w.add_blank_page(width=600, height=800); "
		+ "f = open(sys.argv[1], 'wb'); w.write(f); f.close()"
	)
	var out: Array = []
	if OS.execute(py_bin, PackedStringArray(["-c", py_code, pdf_fs]), out, false, false) != 0:
		printerr("  Falha ao gerar PDF de integração.")
		return false

	var passed: bool = true
	var src: SourceRecord = SourceRecord.new(
		"src_int_pdf",
		"Caderno Integrado",
		"pdf_doc",
		2026,
		"2026-12-25",
		TMP_PDF_PATH,
		1,
		"page"
	)
	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var thumb_res: MediaLoadResult = loader.load_item(src, "page:1", true, true, 384)
	if not thumb_res.ok or thumb_res.kind != "image" or thumb_res.image == null:
		printerr("  load_item(max_side=384) falhou: %s (%s)" % [thumb_res.error_code, thumb_res.error_message])
		passed = false
	elif maxi(thumb_res.image.get_width(), thumb_res.image.get_height()) > 384:
		printerr("  Preview 3D excedeu 384 px: %dx%d" % [thumb_res.image.get_width(), thumb_res.image.get_height()])
		passed = false

	# Indexa texto via FTS5 no daemon e funde em CatalogSearch
	if passed:
		var idx_res: Dictionary = SidecarRunner.index_texts([
			{
				"source_id": "src_int_pdf",
				"locator": "page:1",
				"title": "Página 1",
				"text": "Esboço da biblioteca no vazio eterno",
			}
		], true)
		if not bool(idx_res.get("ok", false)):
			printerr("  index_texts falhou: %s" % str(idx_res))
			passed = false
		else:
			var srch_res: Dictionary = SidecarRunner.search_text("esboco vazio")
			if not bool(srch_res.get("ok", false)) or int(srch_res.get("count", 0)) < 1:
				printerr("  search_text falhou: %s" % str(srch_res))
				passed = false
			else:
				var snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "int20", "2026-12-25T00:00:00Z", [src], [])
				var merged: Array[Dictionary] = CatalogSearch.search(snap, "esboco", 10, srch_res.get("hits", []) as Array)
				var has_ft: bool = false
				for h: Dictionary in merged:
					if str(h.get("match_kind", "")) == "fulltext" and str(h.get("source_id", "")) == "src_int_pdf":
						has_ft = true
				if not has_ft:
					printerr("  Fusão FTS5 + CatalogSearch falhou: %s" % str(merged))
					passed = false

	loader.clear_cache()
	SidecarRunner.shutdown_daemon()
	if FileAccess.file_exists(pdf_fs):
		DirAccess.remove_absolute(pdf_fs)
	return passed
