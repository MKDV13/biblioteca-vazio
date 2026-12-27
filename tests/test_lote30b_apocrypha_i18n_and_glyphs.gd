class_name TestLote30bApocryphaI18nAndGlyphs
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote30b_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote30b_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote30b_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_all_16_books_parity_across_10_locales", "callable": Callable(self, "test_all_16_books_parity_across_10_locales")},
		{"name": "test_glyph_5x7_total_coverage_10_locales_16_books", "callable": Callable(self, "test_glyph_5x7_total_coverage_10_locales_16_books")},
		{"name": "test_spread_rendering_cyrillic_and_extended_latin", "callable": Callable(self, "test_spread_rendering_cyrillic_and_extended_latin")},
		{"name": "test_triggers_preserved_across_all_locales_and_ptbr_restored", "callable": Callable(self, "test_triggers_preserved_across_all_locales_and_ptbr_restored")},
		{"name": "test_live_language_switch_with_open_apocryphal_book_and_zero_orphans", "callable": Callable(self, "test_live_language_switch_with_open_apocryphal_book_and_zero_orphans")},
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


func _contains_cyrillic(text: String) -> bool:
	for i: int in range(text.length()):
		var code: int = text.unicode_at(i)
		if code >= 0x0400 and code <= 0x04FF:
			return true
	return false


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _compute_luma_stats(img: Image, x0: int, y0: int, x1: int, y1: int) -> Dictionary:
	var min_l: float = 1.0
	var max_l: float = 0.0
	var dark_count: int = 0
	var total: int = 0
	for y: int in range(maxi(0, y0), mini(img.get_height(), y1)):
		for x: int in range(maxi(0, x0), mini(img.get_width(), x1)):
			var c: Color = img.get_pixel(x, y)
			var luma: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if luma < min_l:
				min_l = luma
			if luma > max_l:
				max_l = luma
			if luma < 0.45:
				dark_count += 1
			total += 1
	return {
		"min": min_l,
		"max": max_l,
		"span": max_l - min_l,
		"dark_count": dark_count,
		"total": total,
	}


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


func test_all_16_books_parity_across_10_locales() -> bool:
	var ok: bool = true
	var locales: Array[String] = Localization.get_supported_locales()
	if locales.size() != 10:
		printerr("  Esperado 10 locales, obtido %d." % locales.size())
		return false

	Localization.set_locale("pt_br")
	ApocryphaCatalog.clear_i18n_cache()
	var base_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	if base_books.size() != 16:
		printerr("  Esperado 16 livros em pt_br, obtido %d." % base_books.size())
		return false

	var base_by_id: Dictionary = {}
	var base_ids: Array[String] = []
	for b: Dictionary in base_books:
		var bid: String = str(b.get("id", ""))
		base_ids.append(bid)
		base_by_id[bid] = b

	var must_differ: Array[String] = ["en", "ru", "uk", "tr"]
	var cats: Array[String] = ApocryphaCatalog.get_all_categories()

	for locale: String in locales:
		Localization.set_locale(locale)
		if locale != "pt_br":
			var overlay_path: String = ApocryphaCatalog.get_locale_file_path(locale)
			if not FileAccess.file_exists(overlay_path):
				printerr("  Arquivo de tradução ausente: %s" % overlay_path)
				ok = false
				continue
		for cat: String in cats:
			var cat_label: String = ApocryphaCatalog.get_category_label(cat)
			if not cat_label.begins_with("Ø · "):
				printerr("  [%s] rótulo inválido para categoria '%s': '%s'" % [locale, cat, cat_label])
				ok = false
			if (locale == "ru" or locale == "uk") and not _contains_cyrillic(cat_label):
				printerr("  [%s] categoria '%s' sem cirílico: '%s'" % [locale, cat, cat_label])
				ok = false

		var loc_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
		if loc_books.size() != 16:
			printerr("  [%s] esperado 16 livros, obtido %d." % [locale, loc_books.size()])
			ok = false
			continue

		var loc_ids: Array[String] = []
		var differ_count: int = 0
		for book: Dictionary in loc_books:
			var bid: String = str(book.get("id", ""))
			loc_ids.append(bid)
			if not base_by_id.has(bid):
				printerr("  [%s] ID inesperado: '%s'" % [locale, bid])
				ok = false
				continue
			var base_book: Dictionary = base_by_id[bid] as Dictionary
			var title: String = str(book.get("title", "")).strip_edges()
			if title.is_empty():
				printerr("  [%s/%s] título vazio." % [locale, bid])
				ok = false
			if title != str(base_book.get("title", "")).strip_edges():
				differ_count += 1
			if (locale == "ru" or locale == "uk") and not _contains_cyrillic(title):
				printerr("  [%s/%s] título sem cirílico: '%s'" % [locale, bid, title])
				ok = false

			var b_pages: Array = base_book.get("pages", []) as Array
			var l_pages: Array = book.get("pages", []) as Array
			if l_pages.size() != b_pages.size():
				printerr("  [%s/%s] contagem de páginas divergente: esperado %d, obtido %d." % [
					locale, bid, b_pages.size(), l_pages.size()
				])
				ok = false
				continue
			for i: int in range(b_pages.size()):
				var bp: Dictionary = b_pages[i] as Dictionary
				var lp: Dictionary = l_pages[i] as Dictionary
				if str(lp.get("heading", "")).strip_edges().is_empty():
					printerr("  [%s/%s p%d] heading vazio." % [locale, bid, i])
					ok = false
				if str(lp.get("body", "")).strip_edges().is_empty():
					printerr("  [%s/%s p%d] body vazio." % [locale, bid, i])
					ok = false
				if str(lp.get("diagram", "")) != str(bp.get("diagram", "")):
					printerr("  [%s/%s p%d] diagram divergente: '%s' != '%s'" % [
						locale, bid, i, str(lp.get("diagram", "")), str(bp.get("diagram", ""))
					])
					ok = false

		if loc_ids != base_ids:
			printerr("  [%s] lista/ordem de IDs divergente do pt_br." % locale)
			ok = false
		if must_differ.has(locale) and differ_count < 16:
			printerr("  [%s] esperado que todos os 16 títulos difiram de pt_br (obtido %d)." % [locale, differ_count])
			ok = false

	Localization.set_locale("pt_br")
	return ok


func test_glyph_5x7_total_coverage_10_locales_16_books() -> bool:
	var ok: bool = true
	var dot_rows: Array = ProceduralPageComposer.GLYPH_5X7["."] as Array
	var cyrillic_unique: Array[String] = [
		"Б", "Г", "Д", "Ё", "Ж", "З", "И", "Й", "Л", "П", "У", "Ф", "Ц", "Ч",
		"Ш", "Щ", "Ъ", "Ы", "Ь", "Э", "Ю", "Я", "Є", "Ї", "Ґ",
	]
	for g: String in cyrillic_unique:
		if not ApocryphaPageRenderer.has_glyph(g):
			printerr("  Glifo cirílico ausente: '%s'" % g)
			ok = false
		var rows: Array = ApocryphaPageRenderer.EXTRA_GLYPHS_5X7.get(g, dot_rows) as Array
		if rows == dot_rows:
			printerr("  Glifo cirílico '%s' não pode ser igual ao fallback '.'." % g)
			ok = false

	var sample_chars: Array[String] = [
		"ß", "ẞ", "œ", "Œ", "æ", "Æ", "ł", "Ł", "ą", "Ą", "ć", "Ć", "ę", "Ę",
		"ń", "Ń", "ś", "Ś", "ź", "Ź", "ż", "Ż", "ğ", "Ğ", "ş", "Ş", "ı", "İ",
		"ü", "Ü", "ö", "Ö", "ä", "Ä", "ñ", "Ñ", "¿", "¡", "«", "»", "—", "–", "…",
		"а", "я", "ё", "є", "і", "ї", "ґ", "А", "Я", "Ё", "Є", "І", "Ї", "Ґ",
	]
	for ch: String in sample_chars:
		if not ApocryphaPageRenderer.has_glyph(ch):
			printerr("  has_glyph('%s') retornou false." % ch)
			ok = false

	if ApocryphaPageRenderer.has_glyph("★"):
		printerr("  has_glyph('★') deveria retornar false para caractere não suportado.")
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
		var books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
		for book: Dictionary in books:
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
				if not ApocryphaPageRenderer.has_glyph(ch):
					missing[ch] = int(missing.get(ch, 0)) + 1
		if not missing.is_empty():
			printerr("  [%s] caracteres sem glifo 5x7 nos 16 livros apócrifos: %s" % [locale, str(missing)])
			ok = false

	Localization.set_locale("pt_br")
	return ok


func test_spread_rendering_cyrillic_and_extended_latin() -> bool:
	var ok: bool = true
	var locale_bytes: Dictionary = {}
	var target_locales: Array[String] = ["pt_br", "ru", "uk", "de", "pl", "tr"]

	for locale: String in target_locales:
		Localization.set_locale(locale)
		var menger: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_curio_menger")
		var diss: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_dream_dissociation")

		var sp0: Dictionary = ApocryphaPageRenderer.render_book_spread_images(menger, 0, 384, 512)
		var sp1: Dictionary = ApocryphaPageRenderer.render_book_spread_images(menger, 1, 384, 512)
		var sp_end: Dictionary = ApocryphaPageRenderer.render_book_spread_images(diss, 7, 384, 512)

		var checks: Array[Dictionary] = [
			{"name": "%s_flyleaf" % locale, "img": sp0.get("left", null)},
			{"name": "%s_p1" % locale, "img": sp0.get("right", null)},
			{"name": "%s_p2_menger" % locale, "img": sp1.get("left", null)},
			{"name": "%s_endleaf" % locale, "img": sp_end.get("right", null)},
		]
		for entry: Dictionary in checks:
			var label: String = str(entry["name"])
			var img: Image = entry["img"] as Image
			if img == null or img.is_empty():
				printerr("  Imagem nula ou vazia: %s." % label)
				ok = false
				continue
			if img.get_width() != 384 or img.get_height() != 512 or img.get_format() != Image.FORMAT_RGB8:
				printerr("  Dimensão/formato inválido em %s." % label)
				ok = false
			var stats: Dictionary = _compute_luma_stats(img, 24, 24, 356, 260)
			if label.ends_with("_endleaf"):
				stats = _compute_luma_stats(img, 24, 180, 356, 496)
			if float(stats["span"]) < 0.25 or int(stats["dark_count"]) < 40:
				printerr("  Pouca tinta renderizada em %s: %s" % [label, str(stats)])
				ok = false

		var diag_stats: Dictionary = _compute_luma_stats(sp1.get("left", null) as Image, 90, 240, 290, 440)
		if int(diag_stats["dark_count"]) < 2500:
			printerr("  [%s] diagrama menger_section parece vazio: %s" % [locale, str(diag_stats)])
			ok = false

		locale_bytes[locale] = (sp0.get("right", null) as Image).get_data()

	if locale_bytes["ru"] == locale_bytes["pt_br"]:
		printerr("  Spread renderizado em 'ru' não deveria ser idêntico ao 'pt_br'.")
		ok = false
	if locale_bytes["ru"] == locale_bytes["de"]:
		printerr("  Spread renderizado em 'ru' não deveria ser idêntico ao 'de'.")
		ok = false
	if locale_bytes["uk"] == locale_bytes["ru"]:
		printerr("  Spread renderizado em 'uk' não deveria ser idêntico ao 'ru'.")
		ok = false

	Localization.set_locale("pt_br")
	return ok


func test_triggers_preserved_across_all_locales_and_ptbr_restored() -> bool:
	var ok: bool = true
	Localization.set_locale("pt_br")
	var base_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	var fields: Array[String] = [
		"category",
		"series_id",
		"series_order",
		"cover_color_hex",
		"cover_style",
		"spawn_mode",
		"min_tension",
		"on_open_event_id",
		"on_last_page_event_id",
		"on_last_page_action",
		"ambient_reading_profile",
	]

	for locale: String in Localization.get_supported_locales():
		Localization.set_locale(locale)
		var loc_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
		if loc_books.size() != base_books.size():
			printerr("  [%s] quantidade de livros alterada." % locale)
			ok = false
			continue
		for i: int in range(base_books.size()):
			var bb: Dictionary = base_books[i]
			var lb: Dictionary = loc_books[i]
			var bid: String = str(bb.get("id", ""))
			for f: String in fields:
				if str(lb.get(f, "")) != str(bb.get(f, "")):
					printerr("  [%s/%s] campo estrutural '%s' alterado: '%s' != '%s'" % [
						locale, bid, f, str(lb.get(f, "")), str(bb.get(f, ""))
					])
					ok = false

		var gate: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_event_menger_gate")
		if str(gate.get("on_last_page_action", "")) != "noclip_menger":
			printerr("  [%s] gatilho noclip_menger perdido em apoc_event_menger_gate." % locale)
			ok = false
		if str(gate.get("on_last_page_event_id", "")) != "mega_abyss_infrasound":
			printerr("  [%s] on_last_page_event_id perdido em apoc_event_menger_gate." % locale)
			ok = false

	Localization.set_locale("pt_br")
	if Localization.get_locale() != "pt_br":
		printerr("  Falha ao restaurar 'pt_br'.")
		ok = false
	return ok


func test_live_language_switch_with_open_apocryphal_book_and_zero_orphans() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	Localization.set_locale("pt_br")

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	if not scene.open_apocryphal_book_on_desk("apoc_curio_menger"):
		printerr("  Falha ao abrir apoc_curio_menger.")
		_dispose_scene_headless(scene)
		return false

	var pt_title: String = scene._carried_book_group.title
	var pt_tex: Texture2D = scene._desk_book_rig._right_live_page_material.albedo_texture
	var pt_bytes: PackedByteArray = pt_tex.get_image().get_data() if pt_tex != null else PackedByteArray()

	# Troca ao vivo para russo
	scene._settings_panel.set_language("ru")
	var ru_title: String = scene._carried_book_group.title
	var ru_tex: Texture2D = scene._desk_book_rig._right_live_page_material.albedo_texture
	var ru_bytes: PackedByteArray = ru_tex.get_image().get_data() if ru_tex != null else PackedByteArray()
	if not _contains_cyrillic(ru_title) or ru_title == pt_title:
		printerr("  Título do apócrifo aberto não atualizou para 'ru': '%s'" % ru_title)
		ok = false
	if ru_bytes.is_empty() or ru_bytes == pt_bytes:
		printerr("  Spread do apócrifo aberto não foi re-renderizado ao trocar para 'ru'.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento HD 4000 violado em 'ru': %d." % _count_dynamic_lights(scene))
		ok = false

	# Troca ao vivo para inglês
	scene._settings_panel.set_language("en")
	var en_title: String = scene._carried_book_group.title
	var en_tex: Texture2D = scene._desk_book_rig._right_live_page_material.albedo_texture
	var en_bytes: PackedByteArray = en_tex.get_image().get_data() if en_tex != null else PackedByteArray()
	if en_title != "Notebook of Cubic Subdivisions":
		printerr("  Título do apócrifo aberto em 'en' inesperado: '%s'" % en_title)
		ok = false
	if en_bytes.is_empty() or en_bytes == ru_bytes or en_bytes == pt_bytes:
		printerr("  Spread do apócrifo aberto não foi re-renderizado ao trocar para 'en'.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento HD 4000 violado em 'en': %d." % _count_dynamic_lights(scene))
		ok = false

	# Restaura pt_br e fecha
	scene._settings_panel.set_language("pt_br")
	if scene._carried_book_group.title != pt_title:
		printerr("  Falha ao restaurar título 'pt_br' no livro aberto.")
		ok = false
	scene._close_desk_book_animated()

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos no Lote 30B: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	Localization.set_locale("pt_br")
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
