class_name TestLote30aI18nCoreAndUi
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://test_lote30a_settings.cfg"
const TMP_READING_PATH: String = "user://test_lote30a_reading.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_all_10_locale_json_parity_and_placeholders", "callable": Callable(self, "test_all_10_locale_json_parity_and_placeholders")},
		{"name": "test_localization_engine_lookup_params_fallback_and_normalization", "callable": Callable(self, "test_localization_engine_lookup_params_fallback_and_normalization")},
		{"name": "test_user_settings_language_persistence_and_fallback", "callable": Callable(self, "test_user_settings_language_persistence_and_fallback")},
		{"name": "test_live_language_switch_in_scene_and_settings_panel", "callable": Callable(self, "test_live_language_switch_in_scene_and_settings_panel")},
		{"name": "test_hd4000_light_budget_and_clean_teardown", "callable": Callable(self, "test_hd4000_light_budget_and_clean_teardown")},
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


func _extract_printf_specifiers(text: String) -> Array[String]:
	var regex: RegEx = RegEx.new()
	regex.compile("%[sd]")
	var found: Array[String] = []
	for m: RegExMatch in regex.search_all(text):
		found.append(m.get_string())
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


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(TMP_SETTINGS_PATH, TMP_READING_PATH, false)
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


func test_all_10_locale_json_parity_and_placeholders() -> bool:
	var locales: Array[String] = Localization.get_supported_locales()
	var expected_locales: Array[String] = ["pt_br", "en", "es", "ru", "de", "fr", "it", "pl", "uk", "tr"]
	if locales != expected_locales:
		printerr("  SUPPORTED_LOCALES divergente: %s" % str(locales))
		return false

	var base_dict: Dictionary = _load_json_dict(Localization.get_locale_file_path("pt_br"))
	if base_dict.is_empty():
		printerr("  pt_br.json ausente, inválido ou vazio.")
		return false

	var base_keys: Array[String] = []
	for raw_k: Variant in base_dict.keys():
		base_keys.append(str(raw_k))
	base_keys.sort()

	var ok: bool = true
	for locale: String in locales:
		var file_path: String = Localization.get_locale_file_path(locale)
		if not FileAccess.file_exists(file_path):
			printerr("  Arquivo ausente: %s" % file_path)
			ok = false
			continue
		var dict: Dictionary = _load_json_dict(file_path)
		if dict.is_empty():
			printerr("  JSON inválido ou vazio: %s" % file_path)
			ok = false
			continue

		var loc_keys: Array[String] = []
		for raw_k: Variant in dict.keys():
			loc_keys.append(str(raw_k))
		loc_keys.sort()

		if loc_keys != base_keys:
			for bk: String in base_keys:
				if not dict.has(bk):
					printerr("  [%s] chave ausente: '%s'" % [locale, bk])
					ok = false
			for lk: String in loc_keys:
				if not base_dict.has(lk):
					printerr("  [%s] chave extra inesperada: '%s'" % [locale, lk])
					ok = false

		for key: String in base_keys:
			if not dict.has(key):
				continue
			var base_val: String = str(base_dict[key])
			var loc_val: String = str(dict[key])
			if loc_val.strip_edges().is_empty():
				printerr("  [%s] valor vazio para chave '%s'" % [locale, key])
				ok = false
			var base_ph: Array[String] = _extract_placeholders(base_val)
			var loc_ph: Array[String] = _extract_placeholders(loc_val)
			if base_ph != loc_ph:
				printerr("  [%s] placeholders divergentes em '%s': esperado %s, obtido %s" % [
					locale, key, str(base_ph), str(loc_ph)
				])
				ok = false
			var base_printf: Array[String] = _extract_printf_specifiers(base_val)
			var loc_printf: Array[String] = _extract_printf_specifiers(loc_val)
			if base_printf != loc_printf:
				printerr("  [%s] especificadores %%s/%%d divergentes em '%s': esperado %s, obtido %s" % [
					locale, key, str(base_printf), str(loc_printf)
				])
				ok = false
			if key == "menger.pedestal_note.body" and loc_val.contains("[F]"):
				printerr("  [%s] menger.pedestal_note.body não deve mencionar '[F]'." % locale)
				ok = false
			if key.begins_with("help.") and (loc_val.contains("←") or loc_val.contains("→")):
				printerr("  [%s] help.* contém seta fina proibida em '%s': '%s'" % [locale, key, loc_val])
				ok = false

		if locale == "ru" or locale == "uk":
			var sample_title: String = str(dict.get("pause.title", ""))
			if not _contains_cyrillic(sample_title):
				printerr("  [%s] pause.title deveria conter caracteres cirílicos: '%s'" % [locale, sample_title])
				ok = false

	return ok


func test_localization_engine_lookup_params_fallback_and_normalization() -> bool:
	var ok: bool = true
	Localization.clear_cache()

	if Localization.normalize_locale("EN-us") != "pt_br":
		printerr("  EN-us inválido deveria cair em 'pt_br'.")
		ok = false
	if Localization.normalize_locale("PT-BR") != "pt_br":
		printerr("  PT-BR deveria normalizar para 'pt_br'.")
		ok = false
	if Localization.normalize_locale("  RU ") != "ru":
		printerr("  '  RU ' deveria normalizar para 'ru'.")
		ok = false
	if Localization.normalize_locale("xx_invalid") != "pt_br":
		printerr("  Locale inválido deveria normalizar para 'pt_br'.")
		ok = false

	if Localization.get_locale_display_name("ru") != "Русский":
		printerr("  Nome nativo de 'ru' incorreto.")
		ok = false
	if Localization.get_locale_display_name("uk") != "Українська":
		printerr("  Nome nativo de 'uk' incorreto.")
		ok = false
	if Localization.get_locale_display_name("tr") != "Türkçe":
		printerr("  Nome nativo de 'tr' incorreto.")
		ok = false

	Localization.set_locale("pt_br")
	if Localization.t("hud.page_position", {"pos": "3 / 10"}) != "Pág. 3 / 10":
		printerr("  Placeholder pt_br incorreto.")
		ok = false
	if Localization.get_keys_for_locale("pt_br").size() < 200:
		printerr("  get_keys_for_locale('pt_br') retornou poucas chaves.")
		ok = false

	Localization.set_locale("en")
	if Localization.t("settings.title") != "Settings":
		printerr("  Tradução 'en' de settings.title incorreta.")
		ok = false
	if Localization.t("hud.carrying", {"title": "Atlas"}) != "In hand: Atlas":
		printerr("  Placeholder 'en' incorreto.")
		ok = false

	Localization.set_locale("ru")
	var ru_title: String = Localization.t("settings.title")
	if not _contains_cyrillic(ru_title):
		printerr("  settings.title em 'ru' sem cirílico: '%s'" % ru_title)
		ok = false

	Localization.set_locale("uk")
	var uk_resume: String = Localization.t("pause.resume")
	if not _contains_cyrillic(uk_resume):
		printerr("  pause.resume em 'uk' sem cirílico: '%s'" % uk_resume)
		ok = false

	Localization.set_locale("tr")
	if Localization.t("settings.title") != "Ayarlar":
		printerr("  settings.title em 'tr' incorreto.")
		ok = false

	# Fallback para pt_br quando chave só existe no fallback
	var en_table: Dictionary = Localization._tables.get("en", {}) as Dictionary
	var removed_val: String = str(en_table.get("settings.title", ""))
	en_table.erase("settings.title")
	Localization.set_locale("en")
	if Localization.t("settings.title") != "Configurações":
		printerr("  Fallback para pt_br falhou quando chave foi removida de 'en'.")
		ok = false
	if not removed_val.is_empty():
		en_table["settings.title"] = removed_val

	# Fallback para a própria chave quando inexistente em qualquer tabela
	if Localization.t("missing.key.xyz") != "missing.key.xyz":
		printerr("  Fallback para chave crua falhou.")
		ok = false

	Localization.clear_cache()
	Localization.set_locale("pt_br")
	return ok


func test_user_settings_language_persistence_and_fallback() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	var ok: bool = true

	var s: UserSettings = UserSettings.new()
	if s.language != "pt_br":
		printerr("  Default de UserSettings.language deveria ser 'pt_br'.")
		ok = false

	s.language = "ru"
	var save_err: int = s.save_to_path(TMP_SETTINGS_PATH)
	if save_err != OK:
		printerr("  save_to_path falhou: %d" % save_err)
		ok = false

	var reloaded: UserSettings = UserSettings.new()
	var load_err: int = reloaded.load_from_path(TMP_SETTINGS_PATH)
	if load_err != OK or reloaded.language != "ru":
		printerr("  Roundtrip de UserSettings.language='ru' falhou (err=%d, lang='%s')." % [load_err, reloaded.language])
		ok = false

	var d: Dictionary = reloaded.to_dict()
	d["language"] = "pl"
	reloaded.from_dict(d)
	if reloaded.language != "pl":
		printerr("  to_dict/from_dict falhou para language='pl'.")
		ok = false

	reloaded.from_dict({"language": "klingon_99"})
	if reloaded.language != "pt_br":
		printerr("  Valor corrompido de language deveria cair em 'pt_br'.")
		ok = false

	reloaded.language = "tr"
	reloaded.reset_defaults()
	if reloaded.language != "pt_br":
		printerr("  reset_defaults() deveria restaurar language='pt_br'.")
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	return ok


func test_live_language_switch_in_scene_and_settings_panel() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	Localization.set_locale("pt_br")

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var lang_sel: OptionButton = scene._settings_panel.get_language_selector()
	if lang_sel == null or lang_sel.item_count != 10:
		printerr("  LanguageSelector deveria conter exatamente 10 idiomas.")
		ok = false
	else:
		var supported: Array[String] = Localization.get_supported_locales()
		for idx: int in range(supported.size()):
			var expected_name: String = Localization.get_locale_display_name(supported[idx])
			if lang_sel.get_item_text(idx) != expected_name:
				printerr("  Item %d do LanguageSelector divergente: '%s' != '%s'." % [
					idx, lang_sel.get_item_text(idx), expected_name
				])
				ok = false

	# Troca ao vivo para inglês
	scene._settings_panel.set_language("en")
	if Localization.get_locale() != "en" or scene.get_user_settings().language != "en":
		printerr("  Troca ao vivo para 'en' não atualizou Localization/UserSettings.")
		ok = false
	if scene._hud.get_shelf_action_text() != "[Q] Raise shelves":
		printerr("  HUD não atualizou para 'en': '%s'" % scene._hud.get_shelf_action_text())
		ok = false
	if scene._pause_menu._events_button.text != "Events: ON":
		printerr("  PauseMenu não atualizou para 'en': '%s'" % scene._pause_menu._events_button.text)
		ok = false

	# Troca ao vivo para russo (cirílico)
	scene._settings_panel.set_language("ru")
	if not _contains_cyrillic(scene._hud.get_shelf_action_text()):
		printerr("  HUD não exibiu cirílico em 'ru': '%s'" % scene._hud.get_shelf_action_text())
		ok = false
	if not _contains_cyrillic(scene._pause_menu._resume_button.text):
		printerr("  PauseMenu não exibiu cirílico em 'ru': '%s'" % scene._pause_menu._resume_button.text)
		ok = false
	if not _contains_cyrillic(scene._settings_panel._title_label.text):
		printerr("  SettingsPanel não exibiu cirílico em 'ru'.")
		ok = false

	# Troca ao vivo para turco
	scene._settings_panel.set_language("tr")
	if scene._settings_panel._title_label.text != "Ayarlar":
		printerr("  SettingsPanel não atualizou para 'tr': '%s'" % scene._settings_panel._title_label.text)
		ok = false
	if scene._help_overlay._close_button.text != "Kapat (Esc / F1)":
		printerr("  HelpOverlay não atualizou para 'tr': '%s'" % scene._help_overlay._close_button.text)
		ok = false

	# Restaura pt_br para não contaminar outras suítes
	scene._settings_panel.set_language("pt_br")
	if Localization.get_locale() != "pt_br" or scene._hud.get_shelf_action_text() != "[Q] Erguer estantes":
		printerr("  Falha ao restaurar 'pt_br' ao final do teste.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	Localization.set_locale("pt_br")
	return ok


func test_hd4000_light_budget_and_clean_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	Localization.set_locale("pt_br")

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var locales_cycle: Array[String] = ["en", "ru", "uk", "tr", "pt_br"]
	for loc: String in locales_cycle:
		scene._settings_panel.set_language(loc)
		var light_count: int = _count_dynamic_lights(scene)
		if light_count != 1:
			printerr("  Orçamento HD 4000 violado em '%s': dynamic_light_count=%d (esperado 1)." % [loc, light_count])
			ok = false

	Localization.set_locale("pt_br")
	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok
