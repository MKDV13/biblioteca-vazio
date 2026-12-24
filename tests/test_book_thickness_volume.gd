class_name TestBookThicknessVolume
extends RefCounted

const TMP_VOLUME_DIR_USER: String = "user://test_lote12d_text_volume"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_monotonic_thickness_for_txt_md_docx_volumes", "callable": Callable(self, "test_monotonic_thickness_for_txt_md_docx_volumes")},
		{"name": "test_pdf_and_image_folder_invariance_against_text_or_bytes", "callable": Callable(self, "test_pdf_and_image_folder_invariance_against_text_or_bytes")},
		{"name": "test_retrocompatibility_for_legacy_anchors_without_text_chars", "callable": Callable(self, "test_retrocompatibility_for_legacy_anchors_without_text_chars")},
		{"name": "test_postits_with_giant_notes_never_change_thickness", "callable": Callable(self, "test_postits_with_giant_notes_never_change_thickness")},
		{"name": "test_folder_adapter_and_docx_fallback_record_text_chars", "callable": Callable(self, "test_folder_adapter_and_docx_fallback_record_text_chars")},
	]


func _make_single_book_group(
	src_id: String,
	src_type: String,
	src_path: String,
	locator: String,
	locator_kind: String,
	note_text: String,
	meta: Dictionary
) -> ShelfBookGroup:
	var src: SourceRecord = SourceRecord.new(
		src_id,
		src_id,
		src_type,
		2026,
		"2026-12-24",
		src_path,
		1,
		locator_kind,
		"#6A4C3B",
		""
	)
	var anc: AnchorRecord = AnchorRecord.new(
		"anc_" + src_id,
		src_id,
		locator,
		src_id,
		"",
		note_text,
		["volume_teste"],
		meta
	)
	var item: ShelfItem = ShelfItem.new(anc, src, src_id, locator, anc.title, src.get_spine_color())
	var proj: ShelfProjection = ShelfProjection.new("source:" + src_id, src.title, "source", src_id, [item])
	var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(proj)
	return groups[0] if not groups.is_empty() else null


func test_monotonic_thickness_for_txt_md_docx_volumes() -> bool:
	if ShelfBookGroup.estimate_pages_from_text_chars(0) != 1:
		printerr("  0 chars deveria estimar 1 página.")
		return false
	if ShelfBookGroup.estimate_pages_from_text_chars(300) != 1:
		printerr("  300 chars deveria estimar 1 página.")
		return false
	if ShelfBookGroup.estimate_pages_from_text_chars(16000) != 8:
		printerr("  16000 chars deveria estimar 8 páginas.")
		return false
	if ShelfBookGroup.estimate_pages_from_text_chars(80000) != 40:
		printerr("  80000 chars deveria estimar 40 páginas.")
		return false
	if ShelfBookGroup.estimate_pages_from_text_chars(999999) != ShelfBookGroup.MAX_ESTIMATED_PAGES_PER_ITEM:
		printerr("  Teto MAX_ESTIMATED_PAGES_PER_ITEM não respeitado.")
		return false

	var short_txt: ShelfBookGroup = _make_single_book_group(
		"src_short_txt", "text_doc", "user://curto.txt", "file:curto.txt", "file", "",
		{"text_chars": 300}
	)
	var medium_md: ShelfBookGroup = _make_single_book_group(
		"src_med_md", "text_doc", "user://medio.md", "file:medio.md", "file", "",
		{"text_chars": 16000}
	)
	var long_docx: ShelfBookGroup = _make_single_book_group(
		"src_long_docx", "docx_doc", "user://longo.docx", "section:1", "section", "",
		{"char_count": 80000}
	)
	var giant_txt: ShelfBookGroup = _make_single_book_group(
		"src_giant_txt", "text_doc", "user://gigante.txt", "file:gigante.txt", "file", "",
		{"text_chars": 400000}
	)

	if short_txt == null or medium_md == null or long_docx == null or giant_txt == null:
		return false

	# Contagem real de itens para navegação/sumário não cria páginas falsas
	if short_txt.item_count != 1 or medium_md.item_count != 1 or long_docx.item_count != 1:
		printerr("  item_count foi inflado indevidamente: %d / %d / %d" % [short_txt.item_count, medium_md.item_count, long_docx.item_count])
		return false

	var f_short: float = short_txt.get_thickness_factor()
	var f_med: float = medium_md.get_thickness_factor()
	var f_long: float = long_docx.get_thickness_factor()
	var f_giant: float = giant_txt.get_thickness_factor()

	if not is_equal_approx(f_short, ShelfBookGroup.MIN_THICKNESS_FACTOR):
		printerr("  Texto curto (~300 chars) deveria ficar no piso mínimo %.2f, obtido %.4f." % [ShelfBookGroup.MIN_THICKNESS_FACTOR, f_short])
		return false
	if not (f_short < f_med and f_med < f_long and f_long <= f_giant):
		printerr("  Progressão de espessura não é monotônica: %.4f < %.4f < %.4f <= %.4f" % [f_short, f_med, f_long, f_giant])
		return false
	if f_med - f_short < 0.35:
		printerr("  Diferença entre curto e médio muito pequena: %.4f vs %.4f" % [f_short, f_med])
		return false
	if not is_equal_approx(f_giant, ShelfBookGroup.MAX_THICKNESS_FACTOR):
		printerr("  Texto gigante deveria respeitar clamp MAX_THICKNESS_FACTOR (%.2f), obtido %.4f." % [ShelfBookGroup.MAX_THICKNESS_FACTOR, f_giant])
		return false

	return true


func test_pdf_and_image_folder_invariance_against_text_or_bytes() -> bool:
	# 1. PDF multipágina (3 páginas) com char_count alto em meta deve continuar exatamente com 3 páginas
	var pdf_src: SourceRecord = SourceRecord.new(
		"src_pdf_inv", "PDF Invariante", "pdf_doc", 2026, "", "user://inv.pdf", 3, "page"
	)
	var pdf_items: Array[ShelfItem] = []
	for p: int in range(1, 4):
		var anc: AnchorRecord = AnchorRecord.new(
			"anc_pdf_%d" % p, pdf_src.id, "page:%d" % p, "Página %d" % p, "", "", ["pdf"],
			{"page": p, "char_count": 50000, "text_chars": 50000}
		)
		pdf_items.append(ShelfItem.new(anc, pdf_src, pdf_src.id, anc.locator, anc.title, pdf_src.get_spine_color()))

	var pdf_proj: ShelfProjection = ShelfProjection.new("source:" + pdf_src.id, pdf_src.title, "source", pdf_src.id, pdf_items)
	var pdf_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(pdf_proj)
	if pdf_groups.size() != 1:
		return false
	if pdf_groups[0].effective_page_count != 3 or pdf_groups[0].page_count != 3:
		printerr("  PDF multipágina não deve ser inflado por char_count/text_chars: obtido %d." % pdf_groups[0].effective_page_count)
		return false
	if not is_equal_approx(pdf_groups[0].get_thickness_factor(), ShelfBookGroup.compute_thickness_factor(3)):
		printerr("  thickness_factor do PDF divergiu do cálculo de 3 páginas.")
		return false

	# 2. Pasta de imagens (3 imagens) deve continuar exatamente com 3 itens
	var img_src: SourceRecord = SourceRecord.new(
		"src_imgs_inv", "Álbum Fotos", "image_folder", 2026, "", "user://album_fotos", 3, "file"
	)
	var img_items: Array[ShelfItem] = []
	for fname: String in ["a.png", "b.jpeg", "c.webp"]:
		var anc_img: AnchorRecord = AnchorRecord.new(
			"anc_img_" + fname, img_src.id, "file:" + fname, fname, "", "", ["fotos"],
			{"text_chars": 80000, "byte_size": 5000000}
		)
		img_items.append(ShelfItem.new(anc_img, img_src, img_src.id, anc_img.locator, anc_img.title, img_src.get_spine_color()))

	var img_proj: ShelfProjection = ShelfProjection.new("source:" + img_src.id, img_src.title, "source", img_src.id, img_items)
	var img_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(img_proj)
	if img_groups.size() != 1:
		return false
	if img_groups[0].effective_page_count != 3 or not is_equal_approx(img_groups[0].get_thickness_factor(), ShelfBookGroup.compute_thickness_factor(3)):
		printerr("  Pasta de imagens não deveria usar estimativa por chars/bytes: obtido %d." % img_groups[0].effective_page_count)
		return false

	return true


func test_retrocompatibility_for_legacy_anchors_without_text_chars() -> bool:
	# 1. Âncora antiga de .txt sem text_chars e sem nota -> 1 página, espessura mínima
	var legacy_empty: ShelfBookGroup = _make_single_book_group(
		"src_legacy_empty", "text_doc", "user://antigo.txt", "file:antigo.txt", "file", "", {}
	)
	if legacy_empty == null or legacy_empty.effective_page_count != 1:
		printerr("  Âncora legada vazia falhou.")
		return false
	if not is_equal_approx(legacy_empty.get_thickness_factor(), ShelfBookGroup.MIN_THICKNESS_FACTOR):
		printerr("  Âncora legada vazia deveria usar MIN_THICKNESS_FACTOR.")
		return false

	# 2. Âncora antiga de .md sem text_chars mas com texto armazenado em note (~10.000 chars) -> fallback 5 páginas
	var stored_note: String = "a".repeat(10000)
	var legacy_note: ShelfBookGroup = _make_single_book_group(
		"src_legacy_note", "text_doc", "user://antigo.md", "file:antigo.md", "file", stored_note, {}
	)
	if legacy_note == null or legacy_note.effective_page_count != 5:
		printerr("  Fallback por nota legada esperado 5 páginas, obtido %d." % (legacy_note.effective_page_count if legacy_note != null else -1))
		return false

	# 3. Catálogo de exemplo existente continua intacto
	var repo: CatalogRepository = CatalogRepository.new()
	var loaded: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not loaded.ok or loaded.snapshot == null:
		return false
	var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(loaded.snapshot, "by_source", 12)
	if shelves.size() != 2:
		return false
	for shelf: ShelfProjection in shelves:
		var groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(shelf)
		if groups.size() != 1 or groups[0].item_count != shelf.items.size():
			printerr("  Regressão detectada no catálogo de exemplo em %s." % shelf.shelf_id)
			return false

	return true


func test_postits_with_giant_notes_never_change_thickness() -> bool:
	var txt_src: SourceRecord = SourceRecord.new(
		"src_txt_postit", "Diário Curto", "text_doc", 2026, "", "user://diario.txt", 1, "file"
	)
	var base_anc: AnchorRecord = AnchorRecord.new(
		"anc_txt_1", txt_src.id, "file:diario.txt", "Diário Curto", "", "", ["diario"],
		{"text_chars": 400, "estimated_pages": 1}
	)
	var snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "test-postit-vol", "", [txt_src], [base_anc])

	var before_shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 12)
	var before_group: ShelfBookGroup = ShelfBookGroup.group_projection_items(before_shelves[0])[0]
	var baseline_factor: float = before_group.get_thickness_factor()

	var giant_note: String = "Nota de post-it muito extensa. ".repeat(1500)
	var c1: AnchorMutationResult = CatalogEditor.create_postit(snap, txt_src.id, "file:diario.txt", giant_note, ["diario"], "yellow", 0.5, 0.5)
	var c2: AnchorMutationResult = CatalogEditor.create_postit(c1.snapshot, txt_src.id, "file:diario.txt", giant_note, ["diario"], "pink", 0.9, 0.2)
	if not c1.ok or not c2.ok or c2.snapshot == null:
		return false

	# Injeta até text_chars artificial no post-it para garantir blindagem total
	for anc: AnchorRecord in c2.snapshot.anchors:
		if PostitQuery.is_postit(anc):
			anc.meta["text_chars"] = 90000

	var after_shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(c2.snapshot, "by_source", 12)
	var after_group: ShelfBookGroup = ShelfBookGroup.group_projection_items(after_shelves[0])[0]

	if after_group.item_count != 1 or after_group.effective_page_count != 1 or after_group.page_count != 1:
		printerr("  Post-its alteraram contagens do livro: item=%d eff=%d" % [after_group.item_count, after_group.effective_page_count])
		return false
	if not is_equal_approx(after_group.get_thickness_factor(), baseline_factor):
		printerr("  Post-its com notas gigantes alteraram thickness_factor: %.4f != %.4f" % [after_group.get_thickness_factor(), baseline_factor])
		return false
	if after_group.postit_count != 2:
		printerr("  postit_count esperado 2, obtido %d." % after_group.postit_count)
		return false

	return true


func test_folder_adapter_and_docx_fallback_record_text_chars() -> bool:
	var dir_fs: String = ProjectSettings.globalize_path(TMP_VOLUME_DIR_USER)
	_remove_fs_dir_recursive(dir_fs)
	DirAccess.make_dir_recursive_absolute(dir_fs)

	var short_text: String = "x".repeat(320)
	var medium_text: String = "y".repeat(16000)

	var f_short: FileAccess = FileAccess.open(dir_fs.path_join("01_curto.txt"), FileAccess.WRITE)
	if f_short == null:
		return false
	f_short.store_string(short_text)
	f_short.close()

	var f_med: FileAccess = FileAccess.open(dir_fs.path_join("02_medio.md"), FileAccess.WRITE)
	if f_med == null:
		_remove_fs_dir_recursive(dir_fs)
		return false
	f_med.store_string(medium_text)
	f_med.close()

	var tiny_img: Image = Image.create(8, 8, false, Image.FORMAT_RGBA8)
	tiny_img.fill(Color(0.2, 0.3, 0.4, 1.0))
	tiny_img.save_png(dir_fs.path_join("03_foto.png"))

	# DOCX sintético leve para validar fallback de AdapterUtils.resolve_docx_section_text_chars via XML
	var docx_user_path: String = TMP_VOLUME_DIR_USER.path_join("sintetico.docx")
	var docx_fs_path: String = ProjectSettings.globalize_path(docx_user_path)
	var body_chunk: String = "Texto de teste DOCX com acentuação. ".repeat(400)
	var xml_payload: String = "<w:document><w:body><w:p><w:r><w:t>%s</w:t></w:r></w:p></w:body></w:document>" % body_chunk
	var packer: ZIPPacker = ZIPPacker.new()
	var zip_ok: bool = false
	if packer.open(docx_fs_path) == OK:
		packer.start_file("word/document.xml")
		packer.write_file(xml_payload.to_utf8_buffer())
		packer.close_file()
		packer.close()
		zip_ok = true

	var passed: bool = zip_ok
	if passed:
		var resolved_docx_chars: int = AdapterUtils.resolve_docx_section_text_chars({}, docx_user_path, 1)
		if resolved_docx_chars < 12000:
			printerr("  Fallback XML de .docx contou poucos caracteres: %d" % resolved_docx_chars)
			passed = false

	if passed:
		var empty_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "vol-test", "", [], [])
		var imp: ImportResult = FolderMediaAdapter.import_folder(empty_snap, TMP_VOLUME_DIR_USER, "Pasta Volume", "", false)
		if not imp.ok or imp.snapshot == null or imp.added_anchors != 3:
			printerr("  Importação de pasta rasa falhou: %s (%d)" % [imp.error_code, imp.added_anchors])
			passed = false
		else:
			var by_loc: Dictionary = {}
			for anc: AnchorRecord in imp.snapshot.anchors:
				by_loc[anc.locator] = anc

			var a_short: AnchorRecord = by_loc.get("file:01_curto.txt", null) as AnchorRecord
			var a_med: AnchorRecord = by_loc.get("file:02_medio.md", null) as AnchorRecord
			var a_img: AnchorRecord = by_loc.get("file:03_foto.png", null) as AnchorRecord
			if a_short == null or a_med == null or a_img == null:
				printerr("  Âncoras esperadas não encontradas na importação.")
				passed = false
			elif int(a_short.meta.get("text_chars", -1)) != 320 or int(a_short.meta.get("estimated_pages", -1)) != 1 or not a_short.note.is_empty():
				printerr("  Metadados de 01_curto.txt divergentes: %s" % str(a_short.meta))
				passed = false
			elif int(a_med.meta.get("text_chars", -1)) != 16000 or int(a_med.meta.get("estimated_pages", -1)) != 8 or not a_med.note.is_empty():
				printerr("  Metadados de 02_medio.md divergentes: %s" % str(a_med.meta))
				passed = false
			elif a_img.meta.has("text_chars") or a_img.meta.has("estimated_pages"):
				printerr("  Imagem não deveria receber text_chars/estimated_pages: %s" % str(a_img.meta))
				passed = false
			else:
				# Pasta rasa mista: 1 (curto) + 8 (médio) + 1 (foto) = 10 páginas equivalentes, mantendo item_count == 3
				var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(imp.snapshot, "by_source", 12)
				var group: ShelfBookGroup = ShelfBookGroup.group_projection_items(shelves[0])[0]
				if group.item_count != 3 or group.effective_page_count != 10:
					printerr("  Contagem mista esperada item_count=3, effective_page_count=10; obtido %d / %d" % [group.item_count, group.effective_page_count])
					passed = false

	_remove_fs_dir_recursive(dir_fs)
	return passed


func _remove_fs_dir_recursive(fs_path: String) -> void:
	if not DirAccess.dir_exists_absolute(fs_path):
		return
	var dir: DirAccess = DirAccess.open(fs_path)
	if dir != null and dir.list_dir_begin() == OK:
		while true:
			var entry: String = dir.get_next()
			if entry.is_empty():
				break
			var child_fs: String = fs_path.path_join(entry)
			if dir.current_is_dir():
				_remove_fs_dir_recursive(child_fs)
			else:
				DirAccess.remove_absolute(child_fs)
		dir.list_dir_end()
	DirAccess.remove_absolute(fs_path)