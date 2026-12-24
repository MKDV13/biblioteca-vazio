class_name TestPostitQuery
extends RefCounted

const TMP_ROUNDTRIP_DIR_USER: String = "user://test_lote11a_postit_roundtrip"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_postit_crud_multiple_per_page_and_refuses_real_page_delete", "callable": Callable(self, "test_postit_crud_multiple_per_page_and_refuses_real_page_delete")},
		{"name": "test_color_normalization_pos_clamp_and_edge_inference", "callable": Callable(self, "test_color_normalization_pos_clamp_and_edge_inference")},
		{"name": "test_build_shelf_tabs_ratios_order_and_max_tabs_cap", "callable": Callable(self, "test_build_shelf_tabs_ratios_order_and_max_tabs_cap")},
		{"name": "test_build_desk_projection_splits_left_current_right_across_pages", "callable": Callable(self, "test_build_desk_projection_splits_left_current_right_across_pages")},
		{"name": "test_shelf_book_group_and_chapter_tree_shielding_and_tag_filter_edge_case", "callable": Callable(self, "test_shelf_book_group_and_chapter_tree_shielding_and_tag_filter_edge_case")},
		{"name": "test_roundtrip_save_and_reload_library_json_preserves_postits", "callable": Callable(self, "test_roundtrip_save_and_reload_library_json_preserves_postits")},
	]


func _build_pdf_book_snapshot(page_count: int = 5) -> CatalogSnapshot:
	var src: SourceRecord = SourceRecord.new(
		"src_bo_pdf",
		"Boletim de Ocorrência",
		"pdf_doc",
		2026,
		"2026-12-20",
		"user://fake_bo.pdf",
		page_count,
		"page",
		"#6A4C3B",
		"PDF sintético para testes de post-it."
	)
	var anchors: Array[AnchorRecord] = []
	for p: int in range(1, page_count + 1):
		anchors.append(AnchorRecord.new(
			"anc_bo_p%d" % p,
			src.id,
			"page:%d" % p,
			"Página %d" % p,
			"2026-12-20",
			"",
			["pdf", "caso_teste"],
			{"page": p, "total_pages": page_count}
		))
	return CatalogSnapshot.new("1.0.0", "test-postits", "2026-12-20T00:00:00Z", [src], anchors)


func _build_page_locators(page_count: int) -> Array[String]:
	var locators: Array[String] = []
	for p: int in range(1, page_count + 1):
		locators.append("page:%d" % p)
	return locators


func _find_anchor(snapshot: CatalogSnapshot, anchor_id: String) -> AnchorRecord:
	if snapshot == null:
		return null
	for anc: AnchorRecord in snapshot.anchors:
		if anc != null and anc.id == anchor_id:
			return anc
	return null


func test_postit_crud_multiple_per_page_and_refuses_real_page_delete() -> bool:
	var base_snap: CatalogSnapshot = _build_pdf_book_snapshot(4)
	var initial_count: int = base_snap.anchors.size()

	# Cria 2 post-its distintos na mesma página (page:2)
	var c1: AnchorMutationResult = CatalogEditor.create_postit(
		base_snap,
		"src_bo_pdf",
		"page:2",
		"Verificar placa do veículo",
		["#Prova", "Revisar"],
		"PINK",
		0.92,
		0.35
	)
	if not c1.ok or c1.snapshot == null:
		printerr("  create_postit 1 falhou: %s (%s)" % [c1.error_code, c1.error_message])
		return false
	if base_snap.anchors.size() != initial_count:
		printerr("  create_postit mutou o snapshot original.")
		return false

	var c2: AnchorMutationResult = CatalogEditor.create_postit(
		c1.snapshot,
		"src_bo_pdf",
		"page:2",
		"Conferir horário da testemunha",
		["urgente"],
		"blue",
		0.30,
		0.05
	)
	if not c2.ok or c2.snapshot == null or c2.anchor_id == c1.anchor_id:
		printerr("  create_postit 2 falhou ou colidiu ID: %s vs %s" % [c1.anchor_id, c2.anchor_id])
		return false

	var page2_postits: Array[AnchorRecord] = PostitQuery.get_postits_for_page(c2.snapshot, "src_bo_pdf", "page:2")
	if page2_postits.size() != 2:
		printerr("  Esperado 2 post-its na page:2, obtido %d." % page2_postits.size())
		return false

	# Atualiza o primeiro post-it e confirma preservação de kind='postit' + borda explícita
	var u1: AnchorMutationResult = CatalogEditor.update_postit(
		c2.snapshot,
		c1.anchor_id,
		"Placa confirmada no laudo",
		["#Prova", "confirmado"],
		"green",
		0.45,
		0.60,
		"top"
	)
	if not u1.ok or u1.snapshot == null:
		printerr("  update_postit falhou: %s (%s)" % [u1.error_code, u1.error_message])
		return false

	var updated_anc: AnchorRecord = _find_anchor(u1.snapshot, c1.anchor_id)
	if updated_anc == null or not PostitQuery.is_postit(updated_anc):
		printerr("  Post-it perdeu kind='postit' após update_postit.")
		return false
	if PostitQuery.extract_color(updated_anc) != "green" or PostitQuery.extract_edge(updated_anc) != "top":
		printerr("  Cor ou borda não atualizadas corretamente.")
		return false
	if updated_anc.note != "Placa confirmada no laudo" or not updated_anc.has_tag("confirmado"):
		printerr("  Nota ou tag não atualizadas corretamente.")
		return false

	# Recusa explícita ao tentar editar ou apagar uma página real (anc_bo_p2)
	var bad_update: AnchorMutationResult = CatalogEditor.update_postit(
		u1.snapshot,
		"anc_bo_p2",
		"Tentativa indevida",
		[],
		"yellow",
		0.5,
		0.5
	)
	if bad_update.ok or bad_update.error_code != "NOT_A_POSTIT":
		printerr("  update_postit deveria recusar âncora comum com NOT_A_POSTIT, obtido %s." % bad_update.error_code)
		return false

	var bad_delete: AnchorMutationResult = CatalogEditor.delete_postit(u1.snapshot, "anc_bo_p2")
	if bad_delete.ok or bad_delete.error_code != "NOT_A_POSTIT":
		printerr("  delete_postit deveria recusar página real com NOT_A_POSTIT, obtido %s." % bad_delete.error_code)
		return false
	if _find_anchor(u1.snapshot, "anc_bo_p2") == null:
		printerr("  Página real anc_bo_p2 foi removida indevidamente.")
		return false

	# Remove apenas o primeiro post-it e mantém o segundo + todas as páginas reais
	var d1: AnchorMutationResult = CatalogEditor.delete_postit(u1.snapshot, c1.anchor_id)
	if not d1.ok or d1.snapshot == null:
		printerr("  delete_postit falhou em post-it válido: %s" % d1.error_code)
		return false
	if _find_anchor(d1.snapshot, c1.anchor_id) != null:
		printerr("  Post-it deletado ainda existe no snapshot.")
		return false
	if _find_anchor(d1.snapshot, c2.anchor_id) == null or _find_anchor(d1.snapshot, "anc_bo_p2") == null:
		printerr("  delete_postit afetou outros registros além do alvo.")
		return false

	return true


func test_color_normalization_pos_clamp_and_edge_inference() -> bool:
	for valid_color: String in ["yellow", "pink", "blue", "green", "white"]:
		if PostitQuery.normalize_color("  " + valid_color.to_upper() + " ") != valid_color:
			printerr("  Cor válida não normalizada: %s" % valid_color)
			return false
	if PostitQuery.normalize_color("roxo_invalido") != "yellow" or PostitQuery.normalize_color("") != "yellow":
		printerr("  Fallback de cor deveria ser 'yellow'.")
		return false

	# infer_edge: top (v <= 0.12), right (u >= 0.88), none (meio)
	if PostitQuery.infer_edge(0.50, 0.12) != "top":
		printerr("  v=0.12 deveria inferir 'top'.")
		return false
	if PostitQuery.infer_edge(0.95, 0.08) != "top":
		printerr("  Canto superior direito (v <= 0.12) deveria priorizar 'top'.")
		return false
	if PostitQuery.infer_edge(0.88, 0.50) != "right":
		printerr("  u=0.88, v=0.50 deveria inferir 'right'.")
		return false
	if PostitQuery.infer_edge(0.50, 0.50) != "none":
		printerr("  Centro (0.5, 0.5) deveria inferir 'none'.")
		return false

	# Clamp de (u, v) em [0.0, 1.0] e override explícito de borda
	var clamped_meta: Dictionary = PostitQuery.build_postit_meta("magenta", 1.75, -0.40, "")
	var raw_pos: Array = clamped_meta["postit_pos"] as Array
	if not is_equal_approx(float(raw_pos[0]), 1.0) or not is_equal_approx(float(raw_pos[1]), 0.0):
		printerr("  Coordenadas fora do intervalo não foram clampadas: %s" % str(raw_pos))
		return false
	if str(clamped_meta["postit_color"]) != "yellow" or str(clamped_meta["postit_edge"]) != "top":
		printerr("  Normalização de cor/borda divergente: %s" % str(clamped_meta))
		return false

	var override_meta: Dictionary = PostitQuery.build_postit_meta("white", 0.50, 0.50, "right")
	if str(override_meta["postit_edge"]) != "right":
		printerr("  Override explícito de borda ('right') não foi respeitado.")
		return false

	return true


func test_build_shelf_tabs_ratios_order_and_max_tabs_cap() -> bool:
	var snap: CatalogSnapshot = _build_pdf_book_snapshot(5)
	var locators: Array[String] = _build_page_locators(5)

	# Insere fora de ordem de página (p5, p1, p3) para testar ordenação determinística
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:5", "Fim", [], "pink", 0.90, 0.40).snapshot
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:1", "Início", [], "yellow", 0.20, 0.05).snapshot
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:3", "Meio", [], "blue", 0.50, 0.50).snapshot

	var tabs: Array[Dictionary] = PostitQuery.build_shelf_tabs(snap, "src_bo_pdf", locators, 8)
	if tabs.size() != 3:
		printerr("  Esperado 3 abas na estante, obtido %d." % tabs.size())
		return false

	if int(tabs[0]["page_index"]) != 0 or not is_equal_approx(float(tabs[0]["page_ratio"]), 0.0):
		printerr("  Aba 0 divergente: %s" % str(tabs[0]))
		return false
	if int(tabs[1]["page_index"]) != 2 or not is_equal_approx(float(tabs[1]["page_ratio"]), 0.5):
		printerr("  Aba 1 divergente: %s" % str(tabs[1]))
		return false
	if int(tabs[2]["page_index"]) != 4 or not is_equal_approx(float(tabs[2]["page_ratio"]), 1.0):
		printerr("  Aba 2 divergente: %s" % str(tabs[2]))
		return false

	# Adiciona mais 7 post-its (total 10) e verifica cap max_tabs = 8
	for i: int in range(7):
		var page_loc: String = "page:%d" % ((i % 5) + 1)
		snap = CatalogEditor.create_postit(snap, "src_bo_pdf", page_loc, "Extra %d" % i, [], "green", 0.92, 0.20).snapshot

	var capped_a: Array[Dictionary] = PostitQuery.build_shelf_tabs(snap, "src_bo_pdf", locators, 8)
	var capped_b: Array[Dictionary] = PostitQuery.build_shelf_tabs(snap, "src_bo_pdf", locators, 8)
	if capped_a.size() != 8 or capped_a != capped_b:
		printerr("  Cap max_tabs=8 ou determinismo falhou (size=%d)." % capped_a.size())
		return false

	return true


func test_build_desk_projection_splits_left_current_right_across_pages() -> bool:
	var snap: CatalogSnapshot = _build_pdf_book_snapshot(5)
	var locators: Array[String] = _build_page_locators(5)

	# 1 na p1 (idx 0), 2 na p3 (idx 2), 1 na p5 (idx 4)
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:1", "Nota p1", ["inicio"], "yellow", 0.15, 0.08).snapshot
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:3", "Nota p3 A", ["chave"], "pink", 0.91, 0.30).snapshot
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:3", "Nota p3 B", ["detalhe"], "blue", 0.40, 0.65).snapshot
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:5", "Nota p5", ["fim"], "white", 0.95, 0.70).snapshot

	# Na página 3 (índice 2): 1 left, 2 current, 1 right
	var proj_p3: Dictionary = PostitQuery.build_desk_projection(snap, "src_bo_pdf", 2, locators, 8)
	var left_p3: Array = proj_p3["left_tabs"] as Array
	var curr_p3: Array = proj_p3["current_page_postits"] as Array
	var right_p3: Array = proj_p3["right_tabs"] as Array
	if int(proj_p3["total_postits"]) != 4 or left_p3.size() != 1 or curr_p3.size() != 2 or right_p3.size() != 1:
		printerr("  Split na página 3 divergente: total=%d L=%d C=%d R=%d" % [int(proj_p3["total_postits"]), left_p3.size(), curr_p3.size(), right_p3.size()])
		return false

	var curr_a: Dictionary = curr_p3[0] as Dictionary
	var curr_b: Dictionary = curr_p3[1] as Dictionary
	if str(curr_a["color"]) != "pink" or str(curr_a["edge"]) != "right" or str(curr_a["note"]) != "Nota p3 A":
		printerr("  Post-it atual A divergente: %s" % str(curr_a))
		return false
	if str(curr_b["color"]) != "blue" or str(curr_b["edge"]) != "none" or not (curr_b["tags"] as Array).has("detalhe"):
		printerr("  Post-it atual B divergente: %s" % str(curr_b))
		return false

	# Avança para página 5 (índice 4): 3 left, 1 current, 0 right
	var proj_p5: Dictionary = PostitQuery.build_desk_projection(snap, "src_bo_pdf", 4, locators, 8)
	if (proj_p5["left_tabs"] as Array).size() != 3 or (proj_p5["current_page_postits"] as Array).size() != 1 or not (proj_p5["right_tabs"] as Array).is_empty():
		printerr("  Split na página 5 divergente: %s" % str(proj_p5))
		return false

	# Recua para página 1 (índice 0): 0 left, 1 current, 3 right
	var proj_p1: Dictionary = PostitQuery.build_desk_projection(snap, "src_bo_pdf", 0, locators, 8)
	if not (proj_p1["left_tabs"] as Array).is_empty() or (proj_p1["current_page_postits"] as Array).size() != 1 or (proj_p1["right_tabs"] as Array).size() != 3:
		printerr("  Split na página 1 divergente: %s" % str(proj_p1))
		return false

	return true


func test_shelf_book_group_and_chapter_tree_shielding_and_tag_filter_edge_case() -> bool:
	var snap: CatalogSnapshot = _build_pdf_book_snapshot(3)
	# Adiciona 2 post-its na page:3 com tag exclusiva 'urgente_postit' e 1 na page:1
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:1", "Lembrete p1", ["caso_teste"], "yellow", 0.2, 0.05).snapshot
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:3", "Urgente A", ["caso_teste", "urgente_postit"], "pink", 0.9, 0.2).snapshot
	snap = CatalogEditor.create_postit(snap, "src_bo_pdf", "page:3", "Urgente B", ["urgente_postit"], "blue", 0.4, 0.5).snapshot

	# 1. Estante completa (by_source): continua 1 livro com page_count == 3 (não 6!)
	var all_shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 12)
	if all_shelves.size() != 1:
		printerr("  Esperado 1 estante em by_source, obtido %d." % all_shelves.size())
		return false

	var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(all_shelves[0])
	if groups.size() != 1:
		printerr("  Esperado 1 livro agrupado, obtido %d." % groups.size())
		return false
	if groups[0].page_count != 3 or groups[0].items.size() != 3:
		printerr("  Post-its inflaram page_count: obtido %d (esperado 3)." % groups[0].page_count)
		return false
	if groups[0].postit_count != 3:
		printerr("  postit_count esperado 3, obtido %d." % groups[0].postit_count)
		return false

	# 2. BookChapterTree ignora os 3 post-its quando há páginas normais (sem duplicar páginas)
	var tree_res: Dictionary = BookChapterTree.build(all_shelves[0].items)
	if int(tree_res.get("leaf_count", 0)) != 3:
		printerr("  BookChapterTree duplicou páginas com post-its: leaf_count=%d (esperado 3)." % int(tree_res.get("leaf_count", 0)))
		return false

	# 3. Caso de borda: filtro por tag que bate APENAS em post-its (#urgente_postit)
	var tag_proj: ShelfProjection = ShelfQuery.build_shelf_by_tag(snap, "urgente_postit")
	if tag_proj.items.size() != 2:
		printerr("  Filtro #urgente_postit deveria retornar os 2 post-its, obtido %d." % tag_proj.items.size())
		return false

	var tag_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(tag_proj)
	if tag_groups.size() != 1:
		printerr("  Livro sumiu no filtro de tag exclusivo de post-it (size=%d)." % tag_groups.size())
		return false
	if tag_groups[0].items.size() != 1 or tag_groups[0].items[0].locator != "page:3":
		printerr("  Filtro de tag só-post-it deveria apontar para locator 'page:3' deduplicado: %s" % str(tag_groups[0].items.size()))
		return false

	var tag_tree: Dictionary = BookChapterTree.build(tag_groups[0].items)
	if int(tag_tree.get("leaf_count", 0)) != 1:
		printerr("  BookChapterTree deveria exibir a folha alvo quando projeção contém apenas post-it.")
		return false

	return true


func test_roundtrip_save_and_reload_library_json_preserves_postits() -> bool:
	var snap: CatalogSnapshot = _build_pdf_book_snapshot(3)
	var c1: AnchorMutationResult = CatalogEditor.create_postit(
		snap,
		"src_bo_pdf",
		"page:2",
		"Anotação persistida em JSON",
		["#Estudo", "prova_chave"],
		"green",
		0.89,
		0.42
	)
	if not c1.ok or c1.snapshot == null:
		return false
	var saved_snap: CatalogSnapshot = c1.snapshot

	var dir_fs: String = ProjectSettings.globalize_path(TMP_ROUNDTRIP_DIR_USER)
	var file_user_path: String = TMP_ROUNDTRIP_DIR_USER.path_join("library.json")
	var file_fs_path: String = ProjectSettings.globalize_path(file_user_path)
	DirAccess.make_dir_recursive_absolute(dir_fs)

	var serialized_sources: Array = []
	for src: SourceRecord in saved_snap.sources:
		serialized_sources.append({
			"id": src.id,
			"title": src.title,
			"type": src.type,
			"year": src.year,
			"date": src.date,
			"path": src.path,
			"item_count": src.item_count,
			"locator_kind": src.locator_kind,
			"dominant_color": src.dominant_color,
			"description": src.description,
		})
	var serialized_anchors: Array = []
	for anc: AnchorRecord in saved_snap.anchors:
		serialized_anchors.append(anc.to_dict())

	var payload: Dictionary = {
		"schema_version": saved_snap.schema_version,
		"library_id": saved_snap.library_id,
		"updated_at": saved_snap.updated_at,
		"sources": serialized_sources,
		"anchors": serialized_anchors,
	}

	var f: FileAccess = FileAccess.open(file_fs_path, FileAccess.WRITE)
	if f == null:
		DirAccess.remove_absolute(dir_fs)
		return false
	f.store_string(JSON.stringify(payload, "\t"))
	f.close()

	var repo: CatalogRepository = CatalogRepository.new()
	var loaded: CatalogLoadResult = repo.load_from_path(file_user_path)
	var passed: bool = true

	if not loaded.ok or loaded.snapshot == null:
		printerr("  Reload de library.json com post-its falhou: %s (%s)" % [loaded.error_code, loaded.error_message])
		passed = false
	else:
		var reloaded_postits: Array[AnchorRecord] = PostitQuery.get_postits_for_page(loaded.snapshot, "src_bo_pdf", "page:2")
		if reloaded_postits.size() != 1:
			printerr("  Esperado 1 post-it recarregado na page:2, obtido %d." % reloaded_postits.size())
			passed = false
		else:
			var p: AnchorRecord = reloaded_postits[0]
			var pos: Vector2 = PostitQuery.extract_pos(p)
			if p.id != c1.anchor_id or p.note != "Anotação persistida em JSON":
				printerr("  ID ou nota divergentes após roundtrip.")
				passed = false
			elif PostitQuery.extract_color(p) != "green" or PostitQuery.extract_edge(p) != "right":
				printerr("  Cor ou borda divergentes após roundtrip.")
				passed = false
			elif absf(pos.x - 0.89) > 0.0001 or absf(pos.y - 0.42) > 0.0001:
				printerr("  Coordenadas (u, v) divergentes após roundtrip: %s" % str(pos))
				passed = false
			elif not p.has_tag("estudo") or not p.has_tag("prova_chave"):
				printerr("  Tags divergentes após roundtrip: %s" % str(p.tags))
				passed = false

	if FileAccess.file_exists(file_fs_path):
		DirAccess.remove_absolute(file_fs_path)
	if DirAccess.dir_exists_absolute(dir_fs):
		DirAccess.remove_absolute(dir_fs)

	return passed