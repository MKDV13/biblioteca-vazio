class_name TestLote32fReleaseAndI18nHygiene
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote32f_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote32f_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote32f_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_i18n_parity_palette_placeholder_and_shelf_block_refresh", "callable": Callable(self, "test_i18n_parity_palette_placeholder_and_shelf_block_refresh")},
		{"name": "test_multilingual_catalog_search_and_localized_filters", "callable": Callable(self, "test_multilingual_catalog_search_and_localized_filters")},
		{"name": "test_ui_overflow_fixes_settings_help_hud_pause_reader", "callable": Callable(self, "test_ui_overflow_fixes_settings_help_hud_pause_reader")},
		{"name": "test_release_f9_lock_and_lazy_build", "callable": Callable(self, "test_release_f9_lock_and_lazy_build")},
		{"name": "test_clean_first_boot_sample_sources_and_project_godot", "callable": Callable(self, "test_clean_first_boot_sample_sources_and_project_godot")},
		{"name": "test_zero_tree_warnings_persistence_os_locale_hd4000_and_orphans", "callable": Callable(self, "test_zero_tree_warnings_persistence_os_locale_hd4000_and_orphans")},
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


func _cleanup_tmp_files() -> void:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)


func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK or not (parser.data is Dictionary):
		return {}
	return parser.data as Dictionary


func _extract_placeholders(text: String) -> Array[String]:
	var regex: RegEx = RegEx.new()
	regex.compile("\\{[a-zA-Z0-9_]+\\}")
	var found: Array[String] = []
	for m: RegExMatch in regex.search_all(text):
		var token: String = m.get_string()
		if not found.has(token):
			found.append(token)
	found.sort()
	return found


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


func _count_reflection_probes(node: Node) -> int:
	var count: int = 1 if node is ReflectionProbe else 0
	for child: Node in node.get_children():
		count += _count_reflection_probes(child)
	return count


func _boot_scene_headless(auto_save: bool = false) -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(TMP_SETTINGS_PATH, TMP_READING_PATH, auto_save, TMP_APOCRYPHA_PATH)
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


func test_i18n_parity_palette_placeholder_and_shelf_block_refresh() -> bool:
	var ok: bool = true
	Localization.clear_cache()
	var locales: Array[String] = Localization.get_supported_locales()
	var base_dict: Dictionary = _load_json_dict(Localization.get_locale_file_path("pt_br"))
	if base_dict.is_empty():
		printerr("  [32F] pt_br.json vazio ou inválido.")
		return false

	var base_keys: Array[String] = []
	for raw_k: Variant in base_dict.keys():
		base_keys.append(str(raw_k))
	base_keys.sort()

	for locale: String in locales:
		var dict: Dictionary = _load_json_dict(Localization.get_locale_file_path(locale))
		if dict.is_empty():
			printerr("  [32F/%s] JSON vazio ou inválido." % locale)
			ok = false
			continue

		var loc_keys: Array[String] = []
		for raw_k: Variant in dict.keys():
			loc_keys.append(str(raw_k))
		loc_keys.sort()
		if loc_keys != base_keys:
			printerr("  [32F/%s] conjunto de chaves diverge de pt_br (esperado %d, obtido %d)." % [locale, base_keys.size(), loc_keys.size()])
			ok = false

		for key: String in base_keys:
			if not dict.has(key):
				continue
			var base_val: String = str(base_dict[key])
			var loc_val: String = str(dict[key])
			if loc_val.strip_edges().is_empty():
				printerr("  [32F/%s] valor vazio em '%s'." % [locale, key])
				ok = false
			var base_ph: Array[String] = _extract_placeholders(base_val)
			var loc_ph: Array[String] = _extract_placeholders(loc_val)
			if base_ph != loc_ph:
				printerr("  [32F/%s] placeholders divergentes em '%s': %s vs %s." % [locale, key, str(base_ph), str(loc_ph)])
				ok = false

			if key.begins_with("page.") or key.begins_with("apocrypha."):
				var stripped_val: String = loc_val
				for ph: String in loc_ph:
					stripped_val = stripped_val.replace(ph, "")
				for i: int in range(stripped_val.length()):
					var ch: String = stripped_val.substr(i, 1)
					if ch == " " or ch == "\n" or ch == "\r" or ch == "\t":
						continue
					if not BitmapTypography.has_glyph(ch):
						printerr("  [32F/%s] glifo ausente em BitmapTypography para '%s' em '%s'." % [locale, ch, key])
						ok = false
					if key.begins_with("apocrypha.") and not ApocryphaPageRenderer.has_glyph(ch):
						printerr("  [32F/%s] glifo ausente em ApocryphaPageRenderer para '%s' em '%s'." % [locale, ch, key])
						ok = false

		if locale != "pt_br":
			var ph_val: String = str(dict.get("palette.placeholder", ""))
			if ph_val.contains("cor:amarelo") or ph_val.contains("tipo:pdf"):
				printerr("  [32F/%s] palette.placeholder ainda contém PT-BR hardcoded: '%s'." % [locale, ph_val])
				ok = false

	# Testa ShelfBlock.refresh_localization() em pt_br -> en -> ru -> pt_br
	Localization.set_locale("pt_br")
	var src: SourceRecord = SourceRecord.new("src_32f_sh", "Arquivo 32F", "pdf_doc", 2026, "", "user://inex_32f.pdf", 3, "page", "#8C3B2B")
	var items: Array[ShelfItem] = [
		ShelfItem.new(AnchorRecord.new("a1", src.id, "page:1", "Um", "", "", [], {"shelf_row": "Linha A", "shelf_row_index": 0}), src, src.id, "page:1", "Um", src.get_spine_color()),
		ShelfItem.new(AnchorRecord.new("a2", src.id, "page:2", "Dois", "", "", [], {"shelf_row": "Linha A", "shelf_row_index": 0}), src, src.id, "page:2", "Dois", src.get_spine_color()),
	]
	var proj: ShelfProjection = ShelfProjection.new("shelf:32f", "Arquivo 32F", "source", src.id, items)
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var shelf: ShelfBlock = ShelfBlock.new()
	shelf.configure(proj, factory, 1)

	var header: Label3D = shelf.get_node_or_null("HeaderLabel") as Label3D
	if header == null:
		printerr("  [32F] HeaderLabel ausente em ShelfBlock.")
		shelf.free()
		factory.clear_cache()
		return false

	if not header.text.contains("livro") or not header.text.contains("prateleira"):
		printerr("  [32F] Cabeçalho PT-BR inesperado: '%s'." % header.text)
		ok = false

	Localization.set_locale("en")
	shelf.refresh_localization()
	if not header.text.contains("book") or not header.text.contains("row"):
		printerr("  [32F] ShelfBlock.refresh_localization() falhou em 'en': '%s'." % header.text)
		ok = false

	Localization.set_locale("ru")
	shelf.refresh_localization()
	if not _contains_cyrillic(header.text):
		printerr("  [32F] ShelfBlock.refresh_localization() falhou em 'ru' (sem cirílico): '%s'." % header.text)
		ok = false

	Localization.set_locale("pt_br")
	shelf.refresh_localization()
	shelf.free()
	factory.clear_cache()
	ShelfBlock.reset_shared_spine_label_atlas()
	return ok


func test_multilingual_catalog_search_and_localized_filters() -> bool:
	var ok: bool = true

	var norm_cases: Array[Array] = [
		["łódź", "lodz"],
		["ząćęńśźż", "zacenszz"],
		["şeker", "seker"],
		["İstanbul", "istanbul"],
		["ğış", "gis"],
		["straße", "strasse"],
		["ёлка", "елка"],
	]
	for pair: Array in norm_cases:
		var raw: String = str(pair[0])
		var expected: String = str(pair[1])
		var got: String = CatalogSearch.normalize_text(raw)
		if got != expected:
			printerr("  [32F] normalize_text('%s') esperado '%s', obtido '%s'." % [raw, expected, got])
			ok = false

	var color_queries: Array[String] = [
		"cor:amarelo", "color:yellow", "farbe:gelb", "couleur:jaune",
		"colore:giallo", "kolor:żółty", "цвет:жёлтый", "колір:жовтий", "renk:sarı",
	]
	for cq: String in color_queries:
		var parsed: Dictionary = CatalogSearch.parse_query(cq)
		var colors: Array[String] = parsed["colors"] as Array[String]
		if colors != ["yellow"]:
			printerr("  [32F] parse_query('%s') esperado colors=['yellow'], obtido %s." % [cq, str(colors)])
			ok = false

	var type_queries: Array[String] = [
		"tipo:pdf", "type:pdf", "typ:pdf", "formato:pdf", "format:pdf", "тип:pdf", "tür:pdf",
	]
	for tq: String in type_queries:
		var parsed_t: Dictionary = CatalogSearch.parse_query(tq)
		var types: Array[String] = parsed_t["types"] as Array[String]
		if types != ["pdf"]:
			printerr("  [32F] parse_query('%s') esperado types=['pdf'], obtido %s." % [tq, str(types)])
			ok = false

	# Busca real com diacríticos PL/TR/DE/RU e filtro de cor localizado
	var src: SourceRecord = SourceRecord.new("src_ml", "Atlas Łódź", "pdf_doc", 2026, "", "user://ml.pdf", 4, "page", "#334455")
	var anchors: Array[AnchorRecord] = [
		AnchorRecord.new("a_pl", src.id, "page:1", "Kanał Łódź", "", "", [], {}),
		AnchorRecord.new("a_tr", src.id, "page:2", "İstanbul şeker", "", "", [], {}),
		AnchorRecord.new("a_de", src.id, "page:3", "Große Straße", "", "", [], {}),
		AnchorRecord.new("a_ru", src.id, "page:4", "Чёрная ёлка", "", "", [], {}),
		AnchorRecord.new("a_pi", src.id, "page:4", "", "", "Nota amarela", ["t"], PostitQuery.build_postit_meta("yellow", 0.5, 0.5)),
	]
	var snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "ml", "2026-12-27T00:00:00Z", [src], anchors)
	if CatalogSearch.search(snap, "lodz").is_empty():
		printerr("  [32F] Busca 'lodz' deveria encontrar 'Łódź'.")
		ok = false
	if CatalogSearch.search(snap, "istanbul seker").is_empty():
		printerr("  [32F] Busca 'istanbul seker' deveria encontrar 'İstanbul şeker'.")
		ok = false
	if CatalogSearch.search(snap, "strasse").is_empty():
		printerr("  [32F] Busca 'strasse' deveria encontrar 'Straße'.")
		ok = false
	if CatalogSearch.search(snap, "елка").is_empty():
		printerr("  [32F] Busca 'елка' deveria encontrar 'ёлка'.")
		ok = false
	if CatalogSearch.search(snap, "farbe:gelb").size() != 1:
		printerr("  [32F] Busca 'farbe:gelb' deveria encontrar exatamente 1 post-it amarelo.")
		ok = false

	return ok


func test_ui_overflow_fixes_settings_help_hud_pause_reader() -> bool:
	var ok: bool = true

	# 1. SettingsPanel
	var sp: SettingsPanel = SettingsPanel.new()
	sp._ready()
	var sp_panel: PanelContainer = sp.find_child("SettingsMainPanel", true, false) as PanelContainer
	if sp_panel == null or sp_panel.custom_minimum_size.x < 700.0:
		printerr("  [32F] SettingsMainPanel largura mínima deveria ser >= 700.0.")
		ok = false
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		var cb: CheckBox = sp.get_phobia_checkbox(phobia_id)
		if cb == null or cb.autowrap_mode != TextServer.AUTOWRAP_WORD_SMART:
			printerr("  [32F] CheckBox de fobia '%s' sem AUTOWRAP_WORD_SMART." % phobia_id)
			ok = false
	sp.free()

	# 2. HelpOverlay
	var help: HelpOverlay = HelpOverlay.new()
	help._ready()
	var help_scroll: ScrollContainer = help.find_child("HelpColumnsScroll", true, false) as ScrollContainer
	if help_scroll == null or help_scroll.vertical_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED:
		printerr("  [32F] HelpOverlay deveria envolver as 3 colunas em ScrollContainer vertical.")
		ok = false
	help.free()

	# 3. DeskHud
	var hud: DeskHud = DeskHud.new()
	hud._ready()
	if hud._key_guide_label == null or hud._key_guide_label.grow_horizontal != Control.GROW_DIRECTION_BEGIN or hud._key_guide_label.offset_left > -440.0:
		printerr("  [32F] DeskHud._key_guide_label deveria usar GROW_DIRECTION_BEGIN e offset_left <= -440.")
		ok = false
	var long_title: String = "Titel mit sehr langem Namen für Bibliothekstest in 1280x720"
	hud.set_desk_book_mode(true, long_title, "1 / 4", false, true, false)
	if (
		hud._desk_book_label == null
		or hud._desk_book_label.custom_minimum_size.x < 180.0
		or not hud._desk_book_label.clip_text
		or hud._desk_book_label.text_overrun_behavior != TextServer.OVERRUN_TRIM_ELLIPSIS
		or hud._desk_book_label.tooltip_text != long_title
	):
		printerr("  [32F] DeskHud._desk_book_label sem min_width>=180/TRIM_ELLIPSIS/tooltip.")
		ok = false
	hud.free()

	# 4. PauseMenuPanel
	var pause: PauseMenuPanel = PauseMenuPanel.new()
	pause._ready()
	var pause_card: PanelContainer = pause.find_child("PauseMenuCard", true, false) as PanelContainer
	if pause_card == null or (pause_card.offset_right - pause_card.offset_left) < 480.0:
		printerr("  [32F] PauseMenuCard deveria ter largura >= 480 px.")
		ok = false
	pause.free()

	# 5. BookReaderPanel
	var reader: BookReaderPanel = BookReaderPanel.new()
	reader._ready()
	var h_lbl: Label = reader._header_title_label
	if (
		h_lbl == null
		or not h_lbl.clip_text
		or h_lbl.size_flags_horizontal != Control.SIZE_EXPAND_FILL
		or h_lbl.custom_minimum_size.x < 100.0
	):
		printerr("  [32F] BookReaderPanel._header_title_label sem clip_text/SIZE_EXPAND_FILL/min_width>=100.")
		ok = false
	reader._exit_tree()
	reader.free()

	return ok


func test_release_f9_lock_and_lazy_build() -> bool:
	_cleanup_tmp_files()
	var ok: bool = true

	if LibraryVoidScene.is_admin_panel_allowed(false, false, PackedStringArray()):
		printerr("  [32F] is_admin_panel_allowed(false, false, []) deveria retornar false.")
		ok = false
	if not LibraryVoidScene.is_admin_panel_allowed(false, false, PackedStringArray(["--admin-panel"])):
		printerr("  [32F] is_admin_panel_allowed(false, false, ['--admin-panel']) deveria retornar true.")
		ok = false
	if not LibraryVoidScene.is_admin_panel_allowed(true, false, PackedStringArray()):
		printerr("  [32F] is_admin_panel_allowed(true, false, []) deveria retornar true.")
		ok = false

	var scene: LibraryVoidScene = _boot_scene_headless(false)
	if scene.has_admin_debug_panel() or scene._admin_panel != null or scene.find_child("AdminDebugPanel", true, false) != null:
		printerr("  [32F] AdminDebugPanel não deveria ser instanciado no boot normal (lazy-build).")
		ok = false

	if LibraryVoidScene.is_admin_panel_allowed():
		var opened: bool = scene.toggle_admin_panel()
		if not opened or not scene.has_admin_debug_panel() or not scene.is_admin_panel_open():
			printerr("  [32F] toggle_admin_panel() deveria criar e abrir AdminDebugPanel sob demanda.")
			ok = false
		scene.toggle_admin_panel()

	_dispose_scene_headless(scene)
	_cleanup_tmp_files()
	return ok


func test_clean_first_boot_sample_sources_and_project_godot() -> bool:
	var ok: bool = true

	var repo: CatalogRepository = CatalogRepository.new()
	var load_res: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if not load_res.ok or load_res.snapshot == null:
		printerr("  [32F] Falha ao carregar sample_library.json: %s" % load_res.error_message)
		return false

	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	for anchor: AnchorRecord in load_res.snapshot.anchors:
		var src: SourceRecord = load_res.snapshot.get_source(anchor.source_id)
		var media_res: MediaLoadResult = loader.load_item(src, anchor.locator)
		if not media_res.ok or media_res.kind != "text" or media_res.text_content.strip_edges().is_empty():
			printerr("  [32F] Falha ao abrir sample source '%s' (%s): ok=%s code=%s msg=%s" % [
				anchor.source_id,
				anchor.locator,
				str(media_res.ok),
				media_res.error_code,
				media_res.error_message,
			])
			ok = false
	loader.clear_cache()

	var godot_cfg: String = FileAccess.get_file_as_string("res://project.godot")
	if godot_cfg.contains("multi_bounce_occlusion"):
		printerr("  [32F] project.godot ainda contém 'multi_bounce_occlusion'.")
		ok = false
	if godot_cfg.contains("rendering_device/driver.windows=\"d3d12\""):
		printerr("  [32F] project.godot ainda contém rendering_device/driver.windows=\"d3d12\".")
		ok = false
	if not godot_cfg.contains("renderer/rendering_method=\"gl_compatibility\""):
		printerr("  [32F] project.godot perdeu renderer gl_compatibility.")
		ok = false

	return ok


func test_zero_tree_warnings_persistence_os_locale_hd4000_and_orphans() -> bool:
	_cleanup_tmp_files()
	Localization.set_locale("pt_br")
	var ok: bool = true

	var os_cases: Array[Array] = [
		["pt_BR", "pt_br"],
		["pt-PT", "pt_br"],
		["en_US", "en"],
		["es_ES", "es"],
		["ru_RU", "ru"],
		["de_DE", "de"],
		["fr_FR", "fr"],
		["it_IT", "it"],
		["pl_PL", "pl"],
		["uk_UA", "uk"],
		["tr_TR", "tr"],
		["ja_JP", "pt_br"],
		["", "pt_br"],
	]
	for pair: Array in os_cases:
		var got_loc: String = UserSettings.resolve_initial_locale_from_os(str(pair[0]))
		if got_loc != str(pair[1]):
			printerr("  [32F] resolve_initial_locale_from_os('%s') esperado '%s', obtido '%s'." % [str(pair[0]), str(pair[1]), got_loc])
			ok = false

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless(true)

	# _open_source_on_desk fora da árvore não deve disparar warning !is_inside_tree()
	var repo: CatalogRepository = CatalogRepository.new()
	var sample_res: CatalogLoadResult = repo.load_from_path(CatalogRepository.SAMPLE_CATALOG_PATH)
	if sample_res.ok and sample_res.snapshot != null:
		scene._snapshot = sample_res.snapshot
		if not scene._open_source_on_desk("src_caderno_2017_01", 0, false):
			printerr("  [32F] _open_source_on_desk('src_caderno_2017_01', 0, false) retornou false.")
			ok = false
		scene._cancel_book_interaction(true)
	else:
		ok = false

	# Debounce de UserSettings (~1.5s)
	_remove_file(TMP_SETTINGS_PATH)
	scene._on_master_volume_changed(0.62)
	if FileAccess.file_exists(TMP_SETTINGS_PATH):
		printerr("  [32F] Debounce deveria aguardar 1.5s antes de gravar settings.")
		ok = false
	scene._step_user_settings_save_debounce(0.8)
	if FileAccess.file_exists(TMP_SETTINGS_PATH):
		printerr("  [32F] Debounce não deveria gravar com apenas 0.8s.")
		ok = false
	scene._step_user_settings_save_debounce(0.8)
	if not FileAccess.file_exists(TMP_SETTINGS_PATH):
		printerr("  [32F] Debounce deveria gravar settings após >= 1.5s.")
		ok = false

	# Persistência de apócrifos no quit
	_remove_file(TMP_APOCRYPHA_PATH)
	scene.get_apocrypha_store().mark_discovered("apoc_ledger_01", 1234)
	scene._on_quit_requested()
	if not FileAccess.file_exists(TMP_APOCRYPHA_PATH):
		printerr("  [32F] _on_quit_requested() deveria salvar _apocrypha_store sujo.")
		ok = false

	# Orçamento HD 4000
	if _count_dynamic_lights(scene) != 1:
		printerr("  [32F] dynamic_light_count != 1: %d." % _count_dynamic_lights(scene))
		ok = false
	if _count_reflection_probes(scene) != 0:
		printerr("  [32F] ReflectionProbe proibido detectado.")
		ok = false

	var scene_src: String = FileAccess.get_file_as_string("res://scenes/library_void_scene.gd")
	if scene_src.contains("COMPRESS_S3TC"):
		printerr("  [32F] COMPRESS_S3TC proibido detectado em library_void_scene.gd.")
		ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  [32F] Vazamento de nós órfãos após teardown (antes=%d, depois=%d)." % [orphans_before, orphans_after])
		ok = false

	Localization.set_locale("pt_br")
	_cleanup_tmp_files()
	return ok
