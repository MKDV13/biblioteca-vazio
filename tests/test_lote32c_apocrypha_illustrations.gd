class_name TestLote32cApocryphaIllustrations
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote32c_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote32c_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote32c_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_all_16_books_coverage_and_distinct_illustration_signatures", "callable": Callable(self, "test_all_16_books_coverage_and_distinct_illustration_signatures")},
		{"name": "test_i18n_captions_parity_and_glyph_coverage_10_locales", "callable": Callable(self, "test_i18n_captions_parity_and_glyph_coverage_10_locales")},
		{"name": "test_zero_hardcoded_ptbr_captions_in_other_locales", "callable": Callable(self, "test_zero_hardcoded_ptbr_captions_in_other_locales")},
		{"name": "test_apocrypha_spread_lru_cache_worker_prewarm_and_locale_invalidation", "callable": Callable(self, "test_apocrypha_spread_lru_cache_worker_prewarm_and_locale_invalidation")},
		{"name": "test_hd4000_budget_and_clean_teardown", "callable": Callable(self, "test_hd4000_budget_and_clean_teardown")},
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


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _contains_cyrillic(text: String) -> bool:
	for i: int in range(text.length()):
		var code: int = text.unicode_at(i)
		if code >= 0x0400 and code <= 0x04FF:
			return true
	return false


func _fnv1a_bytes(bytes: PackedByteArray) -> int:
	var h: int = 2166136261
	for i: int in range(bytes.size()):
		h = ((h ^ int(bytes[i])) * 16777619) & 0x7FFFFFFF
	return h


func _count_dark_pixels(img: Image, x0: int, y0: int, x1: int, y1: int) -> int:
	var dark: int = 0
	var sx: int = maxi(0, x0)
	var ex: int = mini(img.get_width(), x1)
	var sy: int = maxi(0, y0)
	var ey: int = mini(img.get_height(), y1)
	for y: int in range(sy, ey):
		for x: int in range(sx, ex):
			var c: Color = img.get_pixel(x, y)
			var luma: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			if luma < 0.45:
				dark += 1
	return dark


func _slice_region_bytes(img: Image, x0: int, y0: int, x1: int, y1: int) -> PackedByteArray:
	var out: PackedByteArray = PackedByteArray()
	var sx: int = maxi(0, x0)
	var ex: int = mini(img.get_width(), x1)
	var sy: int = maxi(0, y0)
	var ey: int = mini(img.get_height(), y1)
	for y: int in range(sy, ey):
		for x: int in range(sx, ex):
			var c: Color = img.get_pixel(x, y)
			out.append(clampi(int(round(c.r * 255.0)), 0, 255))
			out.append(clampi(int(round(c.g * 255.0)), 0, 255))
			out.append(clampi(int(round(c.b * 255.0)), 0, 255))
	return out


func _make_paper_bytes(w: int, h: int) -> PackedByteArray:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(w * h * 3)
	for i: int in range(0, bytes.size(), 3):
		bytes[i] = 224
		bytes[i + 1] = 212
		bytes[i + 2] = 188
	return bytes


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


func test_all_16_books_coverage_and_distinct_illustration_signatures() -> bool:
	Localization.set_locale("pt_br")
	var books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	if books.size() != 16:
		printerr("  [32C] Esperado 16 livros apócrifos, obtido %d." % books.size())
		return false

	var ok: bool = true
	var used_ids: Dictionary = {}
	var per_book_counts: Dictionary = {}
	for book: Dictionary in books:
		var bid: String = str(book.get("id", ""))
		var diag_count: int = 0
		for page_var: Variant in (book.get("pages", []) as Array):
			if not (page_var is Dictionary):
				continue
			var raw_diag: String = str((page_var as Dictionary).get("diagram", "")).strip_edges()
			if raw_diag.is_empty():
				continue
			var resolved: String = ApocryphaIllustrations.resolve_illustration_id(raw_diag)
			if resolved.is_empty():
				printerr("  [32C] Livro '%s' referencia ilustração desconhecida: '%s'." % [bid, raw_diag])
				ok = false
				continue
			if resolved != raw_diag:
				printerr("  [32C] Livro '%s' deveria usar ID canônico em vez de alias '%s' -> '%s'." % [bid, raw_diag, resolved])
				ok = false
			diag_count += 1
			used_ids[resolved] = int(used_ids.get(resolved, 0)) + 1
		per_book_counts[bid] = diag_count
		if diag_count < 1:
			printerr("  [32C] Livro '%s' sem ilustração mapeada." % bid)
			ok = false

	if int(per_book_counts.get("apoc_dream_dissociation", 0)) != 2:
		printerr("  [32C] apoc_dream_dissociation deveria ter 2 ilustrações.")
		ok = false
	if int(per_book_counts.get("apoc_dream_false_lucidity", 0)) != 2:
		printerr("  [32C] apoc_dream_false_lucidity deveria ter 2 ilustrações.")
		ok = false

	var all_ids: Array[String] = ApocryphaIllustrations.get_all_illustration_ids()
	if all_ids.size() != 18 or used_ids.size() != 18:
		printerr("  [32C] Esperado 18 ilustrações únicas em uso (total=%d usadas=%d)." % [all_ids.size(), used_ids.size()])
		ok = false

	for id_name: String in all_ids:
		if int(used_ids.get(id_name, 0)) != 1:
			printerr("  [32C] Ilustração '%s' deveria ser usada exatamente 1 vez (usada=%d)." % [id_name, int(used_ids.get(id_name, 0))])
			ok = false

	# Renderiza as 18 ilustracoes e valida pixels nao vazios + hashes distintos
	var hashes: Dictionary = {}
	for id_name: String in all_ids:
		var buf: PackedByteArray = _make_paper_bytes(160, 160)
		var drew: bool = ApocryphaIllustrations.draw_illustration(buf, 160, 160, id_name, 12, 12, 136)
		if not drew:
			printerr("  [32C] Falha ao desenhar ilustração '%s'." % id_name)
			ok = false
			continue
		var img: Image = Image.create_from_data(160, 160, false, Image.FORMAT_RGB8, buf)
		var dark_px: int = _count_dark_pixels(img, 12, 12, 148, 148)
		var min_dark: int = 2500 if id_name == "menger_isometric" else 150
		if dark_px < min_dark:
			printerr("  [32C] Ilustração '%s' com poucos pixels escuros: %d (min=%d)." % [id_name, dark_px, min_dark])
			ok = false
		var h: int = _fnv1a_bytes(buf)
		if hashes.has(h):
			printerr("  [32C] Colisão de hash visual entre '%s' e '%s'." % [id_name, str(hashes[h])])
			ok = false
		else:
			hashes[h] = id_name

	# Verifica retrocompatibilidade de aliases legados
	var legacy_map: Dictionary = {
		"menger_section": "menger_isometric",
		"concentric_rings": "concentric_galleries",
		"grid_mark": "ring_metric_caliper",
	}
	for legacy_id: String in legacy_map.keys():
		var expected_id: String = str(legacy_map[legacy_id])
		if ApocryphaIllustrations.resolve_illustration_id(legacy_id) != expected_id:
			printerr("  [32C] Alias legado '%s' não resolveu para '%s'." % [legacy_id, expected_id])
			ok = false
		var b_leg: PackedByteArray = _make_paper_bytes(160, 160)
		var b_new: PackedByteArray = _make_paper_bytes(160, 160)
		if not ApocryphaIllustrations.draw_illustration(b_leg, 160, 160, legacy_id, 12, 12, 136):
			printerr("  [32C] Alias legado '%s' falhou ao desenhar." % legacy_id)
			ok = false
		ApocryphaIllustrations.draw_illustration(b_new, 160, 160, expected_id, 12, 12, 136)
		if b_leg != b_new:
			printerr("  [32C] Alias legado '%s' não produziu bitmap idêntico a '%s'." % [legacy_id, expected_id])
			ok = false

	return ok


func test_i18n_captions_parity_and_glyph_coverage_10_locales() -> bool:
	var ok: bool = true
	var locales: Array[String] = Localization.get_supported_locales()
	var ids: Array[String] = ApocryphaIllustrations.get_all_illustration_ids()

	for locale: String in locales:
		Localization.set_locale(locale)
		var missing_glyphs: Dictionary = {}
		for id_name: String in ids:
			var key: String = ApocryphaIllustrations.get_caption_i18n_key(id_name)
			var val: String = Localization.t(key)
			if val.strip_edges().is_empty() or val == key:
				printerr("  [32C/%s] Chave de legenda ausente ou vazia: '%s'." % [locale, key])
				ok = false
				continue
			if (locale == "ru" or locale == "uk") and not _contains_cyrillic(val):
				printerr("  [32C/%s] Legenda '%s' deveria conter cirílico: '%s'." % [locale, key, val])
				ok = false
			var upper_val: String = BitmapTypography.to_display_upper(val)
			for text_sample: String in [val, upper_val]:
				for i: int in range(text_sample.length()):
					var ch: String = text_sample.substr(i, 1)
					if ch == " ":
						continue
					if not BitmapTypography.has_glyph(ch):
						missing_glyphs[ch] = true
		if not missing_glyphs.is_empty():
			printerr("  [32C/%s] Glifos não suportados nas legendas apocrypha.fig.*: %s" % [locale, str(missing_glyphs.keys())])
			ok = false

	Localization.set_locale("pt_br")
	return ok


func test_zero_hardcoded_ptbr_captions_in_other_locales() -> bool:
	var ok: bool = true
	var caption_slices: Dictionary = {}
	for locale: String in ["pt_br", "en", "ru"]:
		Localization.set_locale(locale)
		var house_book: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_dream_barricaded_house")
		var ctx: Dictionary = ApocryphaPageRenderer.build_render_context(house_book)
		var img: Image = ApocryphaPageRenderer.render_single_page_image(house_book, 2, "left", 384, 512, ctx)
		if img == null or img.is_empty():
			printerr("  [32C/%s] Falha ao renderizar página ilustrada de apoc_dream_barricaded_house." % locale)
			ok = false
			continue
		var cap_bytes: PackedByteArray = _slice_region_bytes(img, 36, 410, 340, 452)
		var cap_dark: int = _count_dark_pixels(img, 36, 410, 340, 452)
		if cap_dark < 30:
			printerr("  [32C/%s] Faixa de legenda parece vazia (dark=%d)." % [locale, cap_dark])
			ok = false
		caption_slices[locale] = _fnv1a_bytes(cap_bytes)

	if caption_slices["pt_br"] == caption_slices["en"]:
		printerr("  [32C] Legenda em 'en' não deveria ser idêntica à legenda em 'pt_br'.")
		ok = false
	if caption_slices["pt_br"] == caption_slices["ru"] or caption_slices["en"] == caption_slices["ru"]:
		printerr("  [32C] Legenda em 'ru' deveria diferir de 'pt_br' e 'en'.")
		ok = false

	Localization.set_locale("pt_br")
	return ok


func test_apocrypha_spread_lru_cache_worker_prewarm_and_locale_invalidation() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	Localization.set_locale("pt_br")

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	if not scene.open_apocryphal_book_on_desk("apoc_dream_dissociation"):
		printerr("  [32C] Falha ao abrir apoc_dream_dissociation.")
		_dispose_scene_headless(scene)
		return false

	# 1. Segunda aplicacao do mesmo spread deve dar cache hit rapido
	var applied_hit: bool = scene._apply_apocryphal_spread_to_desk("apoc_dream_dissociation", 0)
	var stats_hit: Dictionary = scene.get_apocrypha_cache_stats()
	if not applied_hit or not bool(stats_hit.get("last_hit", false)):
		printerr("  [32C] Re-leitura do mesmo spread não bateu em cache hit: %s" % str(stats_hit))
		ok = false
	if float(stats_hit.get("last_apply_ms", 999.0)) > 5.0:
		printerr("  [32C] Cache hit muito lento: %.3f ms." % float(stats_hit.get("last_apply_ms", -1.0)))
		ok = false

	# 2. Aguarda pre-aquecimento do proximo spread no WorkerThreadPool e verifica hit
	var deadline_ms: int = Time.get_ticks_msec() + 5000
	while Time.get_ticks_msec() < deadline_ms:
		scene._poll_apocrypha_page_jobs()
		var st: Dictionary = scene.get_apocrypha_cache_stats()
		if int(st.get("size", 0)) >= 4 and int(st.get("in_flight", 0)) == 0:
			break
		OS.delay_msec(10)

	scene._apply_apocryphal_spread_to_desk("apoc_dream_dissociation", 1)
	var stats_next: Dictionary = scene.get_apocrypha_cache_stats()
	if not bool(stats_next.get("last_hit", false)):
		printerr("  [32C] Spread vizinho pré-aquecido deveria bater em cache hit: %s" % str(stats_next))
		ok = false

	# 3. Troca de idioma invalida/re-renderiza cache com sucesso
	var pt_tex: Texture2D = scene._desk_book_rig._right_live_page_material.albedo_texture
	var pt_bytes: PackedByteArray = pt_tex.get_image().get_data() if pt_tex != null else PackedByteArray()
	scene._settings_panel.set_language("en")
	var en_tex: Texture2D = scene._desk_book_rig._right_live_page_material.albedo_texture
	var en_bytes: PackedByteArray = en_tex.get_image().get_data() if en_tex != null else PackedByteArray()
	if en_bytes.is_empty() or en_bytes == pt_bytes:
		printerr("  [32C] Troca de idioma para 'en' não re-renderizou o spread apócrifo.")
		ok = false

	# 4. Pressao LRU: tamanho do cache nunca excede MAX_APOCRYPHA_PAGE_CACHE (32)
	var all_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	for book: Dictionary in all_books:
		var bid: String = str(book.get("id", ""))
		var pages: Array = book.get("pages", []) as Array
		for p_idx: int in range(0, pages.size(), 2):
			scene._apply_apocryphal_spread_to_desk(bid, p_idx)
			scene._poll_apocrypha_page_jobs()
			if scene.get_apocrypha_page_cache_size() > LibraryVoidScene.MAX_APOCRYPHA_PAGE_CACHE:
				printerr("  [32C] Cache LRU excedeu limite (%d > %d)." % [
					scene.get_apocrypha_page_cache_size(),
					LibraryVoidScene.MAX_APOCRYPHA_PAGE_CACHE,
				])
				ok = false

	scene._close_desk_book_animated()
	_dispose_scene_headless(scene)
	Localization.set_locale("pt_br")
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_hd4000_budget_and_clean_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	Localization.set_locale("pt_br")

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	if not scene.open_apocryphal_book_on_desk("apoc_curio_menger"):
		printerr("  [32C] Falha ao abrir apoc_curio_menger.")
		ok = false
	scene._on_desk_page_turn_requested(1)

	if _count_dynamic_lights(scene) != 1:
		printerr("  [32C] dynamic_light_count != 1: %d." % _count_dynamic_lights(scene))
		ok = false

	var left_mat: StandardMaterial3D = scene._desk_book_rig.get_left_live_page_material()
	var right_mat: StandardMaterial3D = scene._desk_book_rig.get_right_live_page_material()
	for entry: Dictionary in [{"side": "left", "mat": left_mat}, {"side": "right", "mat": right_mat}]:
		var mat: StandardMaterial3D = entry["mat"] as StandardMaterial3D
		if mat == null or mat.albedo_texture == null:
			printerr("  [32C] Material/textura %s ausente." % str(entry["side"]))
			ok = false
			continue
		var img: Image = mat.albedo_texture.get_image()
		if img == null or img.is_empty():
			printerr("  [32C] Imagem %s vazia." % str(entry["side"]))
			ok = false
		elif img.is_compressed() or img.get_format() != Image.FORMAT_RGB8 or not img.has_mipmaps():
			printerr("  [32C] Imagem %s fora do orçamento HD 4000 (fmt=%d compressed=%s mipmaps=%s)." % [
				str(entry["side"]), img.get_format(), str(img.is_compressed()), str(img.has_mipmaps())
			])
			ok = false

	scene._close_desk_book_animated()
	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  [32C] Vazamento de nós órfãos: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
