class_name TestLote32bEditorialTypography
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote32b_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote32b_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote32b_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_mixed_case_glyph_coverage_10_locales_and_16_apocrypha", "callable": Callable(self, "test_mixed_case_glyph_coverage_10_locales_and_16_apocrypha")},
		{"name": "test_procedural_page_composer_cyrillic_pl_tr_de_and_budget", "callable": Callable(self, "test_procedural_page_composer_cyrillic_pl_tr_de_and_budget")},
		{"name": "test_case_distinction_and_proportional_metrics", "callable": Callable(self, "test_case_distinction_and_proportional_metrics")},
		{"name": "test_asymmetric_gutter_shadow_left_vs_right", "callable": Callable(self, "test_asymmetric_gutter_shadow_left_vs_right")},
		{"name": "test_editorial_layout_balance_and_scene_zero_orphans", "callable": Callable(self, "test_editorial_layout_balance_and_scene_zero_orphans")},
	]


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	if FileAccess.file_exists(fs_path):
		DirAccess.remove_absolute(fs_path)
	var bak_path: String = fs_path + CatalogRepository.BACKUP_SUFFIX
	if FileAccess.file_exists(bak_path):
		DirAccess.remove_absolute(bak_path)
	var tmp_path: String = fs_path + CatalogRepository.TEMP_SUFFIX
	if FileAccess.file_exists(tmp_path):
		DirAccess.remove_absolute(tmp_path)


func _lum(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114


func _pixel_diff(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _avg_rect_luma(img: Image, x0: int, y0: int, x1: int, y1: int) -> float:
	var sum_l: float = 0.0
	var cnt: int = 0
	var sx: int = maxi(0, x0)
	var ex: int = mini(img.get_width(), x1)
	var sy: int = maxi(0, y0)
	var ey: int = mini(img.get_height(), y1)
	for y: int in range(sy, ey, 2):
		for x: int in range(sx, ex, 2):
			sum_l += _lum(img.get_pixel(x, y))
			cnt += 1
	return (sum_l / float(cnt)) if cnt > 0 else 0.0


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(TMP_SETTINGS_PATH, TMP_READING_PATH, false, TMP_APOCRYPHA_PATH)
	scene._ready()
	if scene._hud != null:
		scene._hud._ready()
	if scene._reader_panel != null:
		scene._reader_panel._ready()
	if scene._import_panel != null:
		scene._import_panel._ready()
	if scene._library_manager != null:
		scene._library_manager._ready()
	if scene._command_palette != null:
		scene._command_palette._ready()
	if scene._settings_panel != null:
		scene._settings_panel._ready()
	if scene._help_overlay != null:
		scene._help_overlay._ready()
	if scene.get_pause_menu_panel() != null:
		scene.get_pause_menu_panel()._ready()
	if scene._recent_books_stack != null:
		scene._recent_books_stack._ready()
	if scene._atmosphere_overlay != null:
		scene._atmosphere_overlay._ready()
	if scene._audio_player != null:
		scene._audio_player._ready()
		scene._audio_player.flush_prewarm_sync()
	if scene._desk_book_rig != null:
		scene._desk_book_rig._ready()
	if scene._preview_panel != null:
		scene._preview_panel._ready()
	if scene._material_factory != null:
		var deadline_ms: int = Time.get_ticks_msec() + 5000
		while not scene._material_factory.is_prewarm_ready() and Time.get_ticks_msec() < deadline_ms:
			scene._material_factory.poll_prewarm_step(4)
			OS.delay_msec(5)
	return scene


func _dispose_scene_headless(scene: LibraryVoidScene) -> void:
	if scene == null:
		return
	if scene._audio_player != null and is_instance_valid(scene._audio_player):
		scene._audio_player._exit_tree()
	if scene._reader_panel != null and is_instance_valid(scene._reader_panel):
		scene._reader_panel._exit_tree()
	scene._exit_tree()
	scene.free()


func test_mixed_case_glyph_coverage_10_locales_and_16_apocrypha() -> bool:
	var ok: bool = true

	var required_chars: String = (
		"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789"
		+ ".,;:!?-—–'\"()[]/«»…¿¡%·°*Ø×№"
		+ "ÁÀÂÃÄÅÉÈÊËÍÌÎÏÓÒÔÕÖÚÙÛÜÝŸÇÑ"
		+ "áàâãäåéèêëíìîïóòôõöúùûüýÿçñ"
		+ "ßẞœŒæÆøĄąĆćĘęŁłŃńŚśŹźŻżĞğŞşİı"
		+ "АБВГДЕЁЖЗИЙКЛМНОПРСТУФХЦЧШЩЪЫЬЭЮЯЄІЇҐ"
		+ "абвгдеёжзийклмнопрстуфхцчшщъыьэюяєіїґ"
	)
	for i: int in range(required_chars.length()):
		var ch: String = required_chars.substr(i, 1)
		if not BitmapTypography.has_glyph(ch):
			printerr("  [32B] BitmapTypography.has_glyph('%s') retornou false." % ch)
			ok = false
		if not ApocryphaPageRenderer.has_glyph(ch):
			printerr("  [32B] ApocryphaPageRenderer.has_glyph('%s') retornou false." % ch)
			ok = false

	if BitmapTypography.has_glyph("★"):
		printerr("  [32B] BitmapTypography.has_glyph('★') deveria retornar false.")
		ok = false

	var locales: Array[String] = Localization.get_supported_locales()
	var cats: Array[String] = ApocryphaCatalog.get_all_categories()
	for locale: String in locales:
		Localization.set_locale(locale)
		var missing: Dictionary = {}
		var texts: Array[String] = [
			Localization.t("apocrypha.untitled"),
			Localization.t("apocrypha.flyleaf_footer", {"count": 8}),
			Localization.t("apocrypha.endleaf_colophon", {"count": 8}),
		]
		for cat: String in cats:
			texts.append(ApocryphaCatalog.get_category_label(cat))
		for book: Dictionary in ApocryphaCatalog.get_all_books():
			texts.append(str(book.get("title", "")))
			texts.append(str(book.get("subtitle", "")))
			texts.append(str(book.get("series_label", "")))
			for page_var: Variant in (book.get("pages", []) as Array):
				if not (page_var is Dictionary):
					continue
				var p: Dictionary = page_var as Dictionary
				texts.append(str(p.get("heading", "")))
				texts.append(str(p.get("body", "")))
				texts.append(str(p.get("footnote", "")))
		for raw_text: String in texts:
			for i: int in range(raw_text.length()):
				var ch: String = raw_text.substr(i, 1)
				if ch == " " or ch == "\n" or ch == "\r" or ch == "\t":
					continue
				if not BitmapTypography.has_glyph(ch):
					missing[ch] = int(missing.get(ch, 0)) + 1
		if not missing.is_empty():
			printerr("  [32B/%s] caracteres sem glifo nos 16 apócrifos: %s" % [locale, str(missing)])
			ok = false

	Localization.set_locale("pt_br")
	return ok


func test_procedural_page_composer_cyrillic_pl_tr_de_and_budget() -> bool:
	var ok: bool = true
	var samples: Dictionary = {
		"ru": {"title": "Библиотека пустоты", "body": "Запись в каталоге: шёпот страниц и ёж у стены.\n\nПовторная проверка кириллицы без потери знаков."},
		"uk": {"title": "Бібліотека порожнечі", "body": "Її єдиний запис містить ґанок і сторінки у тиші.\n\nПовторна перевірка української абетки."},
		"pl": {"title": "Pamięć ksiąg", "body": "Zażółć gęślą jaźń — słowa zapisane na łamach.\n\nKrótki akapit z ogonkiem i kreską."},
		"tr": {"title": "Kayıp Dizin", "body": "Işık söndüğünde İstanbul arşivleri sessizleşir.\n\nİkinci paragraf Türkçe karakterlerle."},
		"de": {"title": "Großes Verzeichnis", "body": "Die Straße führt durch äußere Räume und ältere Säle.\n\nZweiter Absatz mit ß, ä, ö und ü."},
	}

	var base_paper: Image = ProceduralPageComposer.build_paper_base_image(288, 384, 404, "")
	var rendered_data: Dictionary = {}

	for lang: String in samples.keys():
		var entry: Dictionary = samples[lang] as Dictionary
		var title: String = str(entry["title"])
		var body: String = str(entry["body"])
		var dots_body: String = ""
		for i: int in range(body.length()):
			var c: String = body.substr(i, 1)
			dots_body += c if (c == " " or c == "\n") else "."

		var t0: int = Time.get_ticks_usec()
		var img: Image = ProceduralPageComposer.compose_text_page(title, body, "1 / 8", "right", PackedStringArray(), base_paper, 288, 384)
		var ms: float = float(Time.get_ticks_usec() - t0) / 1000.0
		var dot_img: Image = ProceduralPageComposer.compose_text_page(title, dots_body, "1 / 8", "right", PackedStringArray(), base_paper, 288, 384)

		if img == null or img.get_width() != 288 or img.get_height() != 384 or img.get_format() != Image.FORMAT_RGBA8:
			printerr("  [32B/%s] imagem inválida retornada pelo ProceduralPageComposer." % lang)
			ok = false
			continue
		if ms >= 250.0:
			printerr("  [32B/%s] compose_text_page excedeu orçamento: %.2f ms." % [lang, ms])
			ok = false

		var diff_vs_dots: int = 0
		for y: int in range(60, 260):
			for x: int in range(44, 258):
				if _pixel_diff(img.get_pixel(x, y), dot_img.get_pixel(x, y)) > 0.08:
					diff_vs_dots += 1
		if diff_vs_dots < 200:
			printerr("  [32B/%s] texto colapsou para fallback '.' (diff=%d px)." % [lang, diff_vs_dots])
			ok = false
		rendered_data[lang] = img.get_data()

	if rendered_data["ru"] == rendered_data["uk"]:
		printerr("  [32B] páginas RU e UK deveriam produzir bitmaps distintos.")
		ok = false
	if rendered_data["pl"] == rendered_data["tr"] or rendered_data["de"] == rendered_data["pl"]:
		printerr("  [32B] páginas PL, TR e DE deveriam produzir bitmaps distintos.")
		ok = false

	return ok


func test_case_distinction_and_proportional_metrics() -> bool:
	var ok: bool = true
	var pairs: Array[Array] = [
		["a", "A"],
		["e", "E"],
		["б", "Б"],
		["ж", "Ж"],
		["é", "e"],
		["ç", "c"],
		["ğ", "g"],
		["ł", "l"],
	]
	for pair: Array in pairs:
		var ch_a: String = str(pair[0])
		var ch_b: String = str(pair[1])
		var ba: Dictionary = BitmapTypography.get_glyph_bitmap(ch_a)
		var bb: Dictionary = BitmapTypography.get_glyph_bitmap(ch_b)
		if (ba["rows"] as Array) == (bb["rows"] as Array) and (ba["top_rows"] as Array) == (bb["top_rows"] as Array):
			printerr("  [32B] '%s' e '%s' geraram o mesmo bitmap." % [ch_a, ch_b])
			ok = false

	var w_iiii: int = BitmapTypography.measure_text_width("iiii")
	var w_mmmm: int = BitmapTypography.measure_text_width("mmmm")
	if w_iiii >= w_mmmm:
		printerr("  [32B] largura proporcional falhou: 'iiii'=%d >= 'mmmm'=%d." % [w_iiii, w_mmmm])
		ok = false

	var w_llll: int = BitmapTypography.measure_text_width("llll")
	var w_wwww: int = BitmapTypography.measure_text_width("wwww")
	if w_llll >= w_wwww:
		printerr("  [32B] largura proporcional falhou: 'llll'=%d >= 'wwww'=%d." % [w_llll, w_wwww])
		ok = false

	var w_cyr_i: int = BitmapTypography.measure_text_width("іііі")
	var w_cyr_sh: int = BitmapTypography.measure_text_width("шшшш")
	if w_cyr_i >= w_cyr_sh:
		printerr("  [32B] largura proporcional cirílica falhou: 'іііі'=%d >= 'шшшш'=%d." % [w_cyr_i, w_cyr_sh])
		ok = false

	var sample: String = "Um pequeno parágrafo com palavras variadas em caixa mista para testar quebra por pixel."
	var wrapped: PackedStringArray = BitmapTypography.wrap_text_lines(sample, 120, 1)
	if wrapped.size() < 2:
		printerr("  [32B] wrap_text_lines deveria quebrar em múltiplas linhas.")
		ok = false
	for line: String in wrapped:
		var lw: int = BitmapTypography.measure_text_width(line, 1)
		if lw > 120:
			printerr("  [32B] linha excedeu max_width_px=120 (%d px): '%s'." % [lw, line])
			ok = false

	return ok


func test_asymmetric_gutter_shadow_left_vs_right() -> bool:
	var ok: bool = true

	# 1. ProceduralPageComposer paper base left vs right
	var p_left: Image = ProceduralPageComposer.build_paper_base_image(288, 384, 404, "left")
	var p_right: Image = ProceduralPageComposer.build_paper_base_image(288, 384, 404, "right")
	var pl_l: float = _avg_rect_luma(p_left, 0, 80, 18, 300)
	var pl_c: float = _avg_rect_luma(p_left, 110, 80, 178, 300)
	var pl_r: float = _avg_rect_luma(p_left, 270, 80, 288, 300)
	if pl_r >= pl_c - 0.08 or pl_r >= pl_l:
		printerr("  [32B] Composer 'left' sem gutter shadow à direita (L=%.3f C=%.3f R=%.3f)." % [pl_l, pl_c, pl_r])
		ok = false

	var pr_l: float = _avg_rect_luma(p_right, 0, 80, 18, 300)
	var pr_c: float = _avg_rect_luma(p_right, 110, 80, 178, 300)
	var pr_r: float = _avg_rect_luma(p_right, 270, 80, 288, 300)
	if pr_l >= pr_c - 0.08 or pr_l >= pr_r:
		printerr("  [32B] Composer 'right' sem gutter shadow à esquerda (L=%.3f C=%.3f R=%.3f)." % [pr_l, pr_c, pr_r])
		ok = false

	# 2. ApocryphaPageRenderer spread (left = pág. 2, right = pág. 3)
	Localization.set_locale("pt_br")
	var diss: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_dream_dissociation")
	var spread: Dictionary = ApocryphaPageRenderer.render_book_spread_images(diss, 1, 384, 512)
	var a_left: Image = spread.get("left", null) as Image
	var a_right: Image = spread.get("right", null) as Image
	if a_left == null or a_right == null:
		printerr("  [32B] spread apócrifo retornou imagem nula.")
		return false

	var al_l: float = _avg_rect_luma(a_left, 0, 100, 18, 400)
	var al_c: float = _avg_rect_luma(a_left, 150, 100, 234, 400)
	var al_r: float = _avg_rect_luma(a_left, 366, 100, 384, 400)
	if al_r >= al_c - 0.08 or al_r >= al_l:
		printerr("  [32B] Apocrypha 'left' sem gutter shadow à direita (L=%.3f C=%.3f R=%.3f)." % [al_l, al_c, al_r])
		ok = false

	var ar_l: float = _avg_rect_luma(a_right, 0, 100, 18, 400)
	var ar_c: float = _avg_rect_luma(a_right, 150, 100, 234, 400)
	var ar_r: float = _avg_rect_luma(a_right, 366, 100, 384, 400)
	if ar_l >= ar_c - 0.08 or ar_l >= ar_r:
		printerr("  [32B] Apocrypha 'right' sem gutter shadow à esquerda (L=%.3f C=%.3f R=%.3f)." % [ar_l, ar_c, ar_r])
		ok = false

	return ok


func test_editorial_layout_balance_and_scene_zero_orphans() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	Localization.set_locale("pt_br")

	var ok: bool = true
	var diss: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_dream_dissociation")
	var spread0: Dictionary = ApocryphaPageRenderer.render_book_spread_images(diss, 0, 384, 512)
	var p1: Image = spread0.get("right", null) as Image
	if p1 == null or p1.is_empty():
		printerr("  [32B] página 1 de apoc_dream_dissociation nula.")
		return false

	# Verifica que o corpo se distribui verticalmente (topo E miolo/rodape), sem ficar espremido
	var top_dark: int = 0
	var mid_dark: int = 0
	var folio_dark: int = 0
	for y: int in range(70, 165):
		for x: int in range(58, 344):
			if _lum(p1.get_pixel(x, y)) < 0.45:
				top_dark += 1
	for y: int in range(165, 360):
		for x: int in range(58, 344):
			if _lum(p1.get_pixel(x, y)) < 0.45:
				mid_dark += 1
	for y: int in range(450, 480):
		for x: int in range(140, 265):
			if _lum(p1.get_pixel(x, y)) < 0.45:
				folio_dark += 1
	if top_dark < 200 or mid_dark < 200 or folio_dark < 20:
		printerr("  [32B] distribuição editorial insuficiente (top=%d mid=%d folio=%d)." % [top_dark, mid_dark, folio_dark])
		ok = false

	# Integracao completa na cena + orcamento HD 4000 + zero orfaos
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()

	if not scene.open_apocryphal_book_on_desk("apoc_dream_dissociation"):
		printerr("  [32B] falha ao abrir apoc_dream_dissociation na mesa.")
		ok = false
	scene._on_desk_page_turn_requested(1)
	if _count_dynamic_lights(scene) != 1:
		printerr("  [32B] dynamic_light_count != 1: %d." % _count_dynamic_lights(scene))
		ok = false
	scene._close_desk_book_animated()

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  [32B] vazamento de nós órfãos: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
