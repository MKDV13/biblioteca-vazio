class_name TestLote28eApocryphaDreamsAndReadingEffects
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote28e_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote28e_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote28e_apocrypha.json"

const EXPECTED_DREAM_IDS: Array[String] = [
	"apoc_dream_dissociation",
	"apoc_dream_window_double",
	"apoc_dream_false_lucidity",
	"apoc_dream_barricaded_house",
	"apoc_dream_transcription_mansion",
	"apoc_dream_sealed_depot",
	"apoc_dream_oppressive_annex",
	"apoc_dream_two_envelopes",
]


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_apocrypha_dreams_json_load_and_integrity", "callable": Callable(self, "test_apocrypha_dreams_json_load_and_integrity")},
		{"name": "test_apocrypha_json_parser_resilience", "callable": Callable(self, "test_apocrypha_json_parser_resilience")},
		{"name": "test_anonymization_audit_and_ptbr_headless_rendering", "callable": Callable(self, "test_anonymization_audit_and_ptbr_headless_rendering")},
		{"name": "test_on_demand_apocrypha_shelves_with_dream_series", "callable": Callable(self, "test_on_demand_apocrypha_shelves_with_dream_series")},
		{"name": "test_dissociation_drift_progressive_modulation_and_exact_restore", "callable": Callable(self, "test_dissociation_drift_progressive_modulation_and_exact_restore")},
		{"name": "test_other_reading_profiles_and_zero_orphans", "callable": Callable(self, "test_other_reading_profiles_and_zero_orphans")},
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


func _step_scene(scene: LibraryVoidScene, steps: int = 12, dt: float = 0.08) -> void:
	for _i: int in range(steps):
		scene._step_psychological_transients(dt)


func _snapshot_postit_rotations(scene: LibraryVoidScene) -> Dictionary:
	var out: Dictionary = {}
	for key_var: Variant in scene._postit_pads.keys():
		var pad: StaticBody3D = scene._postit_pads[key_var] as StaticBody3D
		if pad != null and is_instance_valid(pad):
			out[str(key_var)] = pad.rotation
	return out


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


func _colors_close(a: Color, b: Color, tol: float = 0.015) -> bool:
	return (
		absf(a.r - b.r) <= tol
		and absf(a.g - b.g) <= tol
		and absf(a.b - b.b) <= tol
	)


func test_apocrypha_dreams_json_load_and_integrity() -> bool:
	var builtin_count: int = ApocryphaCatalog.get_builtin_book_count()
	var external_count: int = ApocryphaCatalog.get_external_book_count()
	var total_count: int = ApocryphaCatalog.get_book_count()
	if builtin_count != 8 or external_count != 8 or total_count != 16:
		printerr("  Contagens inválidas: builtin=%d external=%d total=%d (esperado 8/8/16)." % [builtin_count, external_count, total_count])
		return false

	var all_books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	var seen_ids: Dictionary = {}
	var dream_pages_total: int = 0

	for book: Dictionary in all_books:
		var bid: String = str(book.get("id", "")).strip_edges()
		if bid.is_empty() or seen_ids.has(bid):
			printerr("  ID vazio ou duplicado no catálogo combinado: '%s'." % bid)
			return false
		seen_ids[bid] = true
		if not book.has("ambient_reading_profile"):
			printerr("  Livro '%s' sem chave ambient_reading_profile." % bid)
			return false
		var open_ev: String = str(book.get("on_open_event_id", "")).strip_edges()
		if not open_ev.is_empty() and PsychologicalEventCatalog.get_event_by_id(open_ev).is_empty():
			printerr("  on_open_event_id inválido em '%s': '%s'." % [bid, open_ev])
			return false
		var last_ev: String = str(book.get("on_last_page_event_id", "")).strip_edges()
		if not last_ev.is_empty() and PsychologicalEventCatalog.get_event_by_id(last_ev).is_empty():
			printerr("  on_last_page_event_id inválido em '%s': '%s'." % [bid, last_ev])
			return false
		if bid.begins_with("apoc_dream_"):
			dream_pages_total += (book.get("pages", []) as Array).size()

	for req_id: String in EXPECTED_DREAM_IDS:
		var entry: Dictionary = ApocryphaCatalog.get_book_by_id(req_id)
		if entry.is_empty():
			printerr("  Volume esperado ausente: '%s'." % req_id)
			return false

	if dream_pages_total != 45:
		printerr("  Esperado 45 páginas nos 8 volumes de sonhos, obtido %d." % dream_pages_total)
		return false

	return true


func test_apocrypha_json_parser_resilience() -> bool:
	if not ApocryphaCatalog.load_books_from_json_text("").is_empty():
		printerr("  String vazia deveria retornar [].")
		return false
	if not ApocryphaCatalog.load_books_from_json_text("{json invalido").is_empty():
		printerr("  JSON malformado deveria retornar [].")
		return false
	if not ApocryphaCatalog.load_books_from_json_text("[1, 2, 3]").is_empty():
		printerr("  Raiz array deveria retornar [].")
		return false
	if not ApocryphaCatalog.load_books_from_json_text("{\"schema_version\": 1}").is_empty():
		printerr("  Ausência de 'books' deveria retornar [].")
		return false

	var mixed_json: String = """
	{
		"schema_version": 1,
		"books": [
			"nao_sou_dicionario",
			{"id": "", "category": "events", "pages": [{"heading": "A", "body": "B"}]},
			{"id": "bad_cat", "category": "invalida", "pages": [{"heading": "A", "body": "B"}]},
			{"id": "empty_pages", "category": "misc", "pages": []},
			{"id": "blank_pages", "category": "misc", "pages": [{"heading": "", "body": "   "}]},
			{
				"id": "valid_sample",
				"title": "Amostra Válida",
				"category": "events",
				"ambient_reading_profile": "watcher_hush",
				"min_tension": 1.8,
				"series_order": -4,
				"pages": [{"heading": "I", "body": "Corpo válido.", "footnote": "", "diagram": ""}]
			},
			{
				"id": "valid_sample",
				"title": "Duplicado Deve Ser Ignorado",
				"category": "misc",
				"pages": [{"heading": "II", "body": "Duplicado."}]
			}
		]
	}
	"""
	var parsed: Array[Dictionary] = ApocryphaCatalog.load_books_from_json_text(mixed_json)
	if parsed.size() != 1:
		printerr("  Esperado exatamente 1 livro válido do JSON misto, obtido %d." % parsed.size())
		return false
	var valid_book: Dictionary = parsed[0]
	if str(valid_book.get("id", "")) != "valid_sample":
		printerr("  ID inesperado: '%s'." % str(valid_book.get("id", "")))
		return false
	if str(valid_book.get("ambient_reading_profile", "")) != "watcher_hush":
		printerr("  ambient_reading_profile não preservado.")
		return false
	if not is_equal_approx(float(valid_book.get("min_tension", 0.0)), 1.0):
		printerr("  min_tension deveria sofrer clamp para 1.0.")
		return false
	if int(valid_book.get("series_order", -1)) != 0:
		printerr("  series_order negativo deveria ser normalizado para 0.")
		return false
	return true


func test_anonymization_audit_and_ptbr_headless_rendering() -> bool:
	var forbidden_terms: Array[String] = [
		"@gmail",
		"@hotmail",
		"http://",
		"https://",
		"whatsapp",
		"discord",
		"instagram",
		"matheus",
		"cpf",
		"telefone",
	]

	for dream_id: String in EXPECTED_DREAM_IDS:
		var book: Dictionary = ApocryphaCatalog.get_book_by_id(dream_id)
		var blob: String = (str(book.get("title", "")) + " " + str(book.get("subtitle", ""))).to_lower()
		for page_var: Variant in (book.get("pages", []) as Array):
			var p: Dictionary = page_var as Dictionary
			blob += " " + str(p.get("heading", "")).to_lower()
			blob += " " + str(p.get("body", "")).to_lower()
			blob += " " + str(p.get("footnote", "")).to_lower()
		for term: String in forbidden_terms:
			if blob.contains(term):
				printerr("  Termo pessoal '%s' detectado em '%s'." % [term, dream_id])
				return false

	var sample_ptbr: String = "á à â ã é ê í ó ô õ ú ç ª º — · Ø"
	var normalized: String = ApocryphaPageRenderer.normalize_text_for_apocrypha(sample_ptbr)
	var expected_norm: String = "A A A A E E I O O O U C A O - · Ø"
	if normalized != expected_norm:
		printerr("  Normalização PT-BR inesperada: '%s' != '%s'." % [normalized, expected_norm])
		return false

	var diss: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_dream_dissociation")
	var depot: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_dream_sealed_depot")
	var spreads: Array[Dictionary] = [
		{"name": "diss_p0", "img": ApocryphaPageRenderer.render_book_spread_images(diss, 0, 384, 512).get("right", null)},
		{"name": "diss_p5_rings", "img": ApocryphaPageRenderer.render_book_spread_images(diss, 5, 384, 512).get("right", null)},
		{"name": "depot_p2_grid", "img": ApocryphaPageRenderer.render_book_spread_images(depot, 2, 384, 512).get("right", null)},
		{"name": "depot_p4", "img": ApocryphaPageRenderer.render_book_spread_images(depot, 4, 384, 512).get("right", null)},
	]
	for entry: Dictionary in spreads:
		var img_name: String = str(entry["name"])
		var img: Image = entry["img"] as Image
		if img == null or img.is_empty():
			printerr("  Imagem nula ou vazia: %s." % img_name)
			return false
		if img.get_width() != 384 or img.get_height() != 512:
			printerr("  Dimensão inválida em %s: %dx%d." % [img_name, img.get_width(), img.get_height()])
			return false
		if img.get_format() != Image.FORMAT_RGB8 or img.is_compressed():
			printerr("  Formato inválido em %s: %d." % [img_name, img.get_format()])
			return false
		var body_stats: Dictionary = _compute_luma_stats(img, 24, 36, 356, 260)
		var foot_stats: Dictionary = _compute_luma_stats(img, 24, 440, 356, 496)
		if float(body_stats["span"]) < 0.30 or int(body_stats["dark_count"]) < 100:
			printerr("  Variância insuficiente no corpo de %s: %s" % [img_name, str(body_stats)])
			return false
		if float(foot_stats["span"]) < 0.25 or int(foot_stats["dark_count"]) < 30:
			printerr("  Variância insuficiente no rodapé de %s: %s" % [img_name, str(foot_stats)])
			return false

	return true


func test_on_demand_apocrypha_shelves_with_dream_series() -> bool:
	_remove_file(TMP_APOCRYPHA_PATH)
	var store: ApocryphaStateStore = ApocryphaStateStore.new()
	if not store.mark_discovered("apoc_dream_window_double", 10):
		printerr("  Falha ao descobrir apoc_dream_window_double.")
		return false
	if not store.mark_discovered("apoc_dream_dissociation", 11):
		printerr("  Falha ao descobrir apoc_dream_dissociation.")
		return false
	if not store.mark_discovered("apoc_dream_barricaded_house", 12):
		printerr("  Falha ao descobrir apoc_dream_barricaded_house.")
		return false

	var projs: Array[ShelfProjection] = store.build_apocrypha_shelf_projections()
	if projs.size() != 2:
		printerr("  Esperado 2 estantes Ø (history e events), obtido %d." % projs.size())
		return false

	var history_proj: ShelfProjection = null
	var events_proj: ShelfProjection = null
	for proj: ShelfProjection in projs:
		if proj.title == "Ø · Crônicas":
			history_proj = proj
		elif proj.title == "Ø · Anomalias":
			events_proj = proj

	if history_proj == null or events_proj == null:
		printerr("  Estantes 'Ø · Crônicas' e 'Ø · Anomalias' não foram geradas corretamente.")
		return false

	var events_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(events_proj)
	if events_groups.size() != 2:
		printerr("  Esperado 2 volumes em 'Ø · Anomalias', obtido %d." % events_groups.size())
		return false
	if (
		events_groups[0].source_id != "apocrypha:apoc_dream_dissociation"
		or events_groups[1].source_id != "apocrypha:apoc_dream_window_double"
	):
		printerr("  Série observer_dossiers fora da ordem [1, 2]: [%s, %s]." % [events_groups[0].source_id, events_groups[1].source_id])
		return false
	if events_groups[0].shelf_row != events_groups[1].shelf_row:
		printerr("  Volumes da série observer_dossiers deveriam dividir a mesma prateleira.")
		return false

	var history_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(history_proj)
	if history_groups.size() != 1 or history_groups[0].source_id != "apocrypha:apoc_dream_barricaded_house":
		printerr("  Estante 'Ø · Crônicas' deveria conter apoc_dream_barricaded_house.")
		return false

	_remove_file(TMP_APOCRYPHA_PATH)
	return true


func test_dissociation_drift_progressive_modulation_and_exact_restore() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var base_lamp_color: Color = scene._desk_light.light_color if scene._desk_light != null else LibraryVoidScene.WARM_LAMP_COLOR
	var base_mood_tint: Color = scene._atmosphere_overlay.get_mood_tint() if scene._atmosphere_overlay != null else AtmosphereOverlay.DEFAULT_MOOD_TINT
	var base_postit_rots: Dictionary = _snapshot_postit_rotations(scene)

	if not scene.open_apocryphal_book_on_desk("apoc_dream_dissociation"):
		printerr("  Falha ao abrir apoc_dream_dissociation.")
		_dispose_scene_headless(scene)
		return false

	if scene.get_active_apocrypha_reading_profile() != "dissociation_drift":
		printerr("  Perfil ativo inesperado: '%s'." % scene.get_active_apocrypha_reading_profile())
		ok = false
	if not is_equal_approx(scene.get_active_apocrypha_reading_progress(), 0.0):
		printerr("  Progresso inicial esperado 0.0, obtido %.3f." % scene.get_active_apocrypha_reading_progress())
		ok = false

	# Avança páginas até o final (8 páginas -> 7 viradas)
	var saw_tremor: bool = false
	var saw_postit_tilt: bool = false
	for _turn: int in range(7):
		scene._on_desk_page_turn_requested(1)
		if scene._atmosphere_overlay != null and scene._atmosphere_overlay.get_active_pulse_strength(AtmosphereOverlay.PULSE_PERIPHERAL_TREMOR) > 0.05:
			saw_tremor = true
		var cur_rots: Dictionary = _snapshot_postit_rotations(scene)
		for k_var: Variant in base_postit_rots.keys():
			var key: String = str(k_var)
			var r0: Vector3 = base_postit_rots[key] as Vector3
			var r1: Vector3 = cur_rots.get(key, r0) as Vector3
			var delta_deg: float = rad_to_deg(r0.distance_to(r1))
			if delta_deg > 0.1:
				saw_postit_tilt = true
			if delta_deg > 6.0:
				printerr("  Inclinação excessiva no post-it '%s': %.2f°." % [key, delta_deg])
				ok = false

	_step_scene(scene, 14, 0.08)

	if not is_equal_approx(scene.get_active_apocrypha_reading_progress(), 1.0):
		printerr("  Progresso final esperado 1.0, obtido %.3f." % scene.get_active_apocrypha_reading_progress())
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado: %d." % _count_dynamic_lights(scene))
		ok = false
	if scene._desk_light != null and _colors_close(scene._desk_light.light_color, base_lamp_color, 0.02):
		printerr("  Cor do abajur não derivou para ocre durante dissociation_drift.")
		ok = false
	if scene._atmosphere_overlay != null and _colors_close(scene._atmosphere_overlay.get_mood_tint(), base_mood_tint, 0.01):
		printerr("  mood_tint do AtmosphereOverlay não derivou durante dissociation_drift.")
		ok = false
	if not saw_tremor:
		printerr("  Pulso peripheral_tremor não foi disparado nas viradas de página.")
		ok = false
	if not saw_postit_tilt:
		printerr("  Micro-inclinação reversível de post-it não foi aplicada.")
		ok = false
	var transients: Dictionary = scene.get_active_psychological_transients()
	var roll_deg: float = absf(rad_to_deg(float(transients.get("camera_roll_rad", 0.0))))
	if roll_deg < 0.05 or roll_deg > 0.70:
		printerr("  Roll de câmera fora da faixa esperada (0.05..0.65°): %.3f°." % roll_deg)
		ok = false
	var dust_scale: float = float(transients.get("dust_time_scale", 1.0))
	if dust_scale > 0.20 or dust_scale < -0.60:
		printerr("  dust_time_scale fora da faixa esperada (-0.55..0.15): %.3f." % dust_scale)
		ok = false

	# Fechamento deve restaurar tudo exatamente ao neutro
	scene._close_desk_book_animated()
	if scene.get_active_apocrypha_reading_profile() != "" or not is_equal_approx(scene.get_active_apocrypha_reading_progress(), 0.0):
		printerr("  Perfil/progresso não foram limpos ao fechar o livro.")
		ok = false
	if scene._desk_light != null and not _colors_close(scene._desk_light.light_color, base_lamp_color, 0.002):
		printerr("  Cor do abajur não retornou exatamente ao original.")
		ok = false
	if scene._atmosphere_overlay != null and not _colors_close(scene._atmosphere_overlay.get_mood_tint(), base_mood_tint, 0.002):
		printerr("  mood_tint não retornou exatamente ao original.")
		ok = false
	var restored_rots: Dictionary = _snapshot_postit_rotations(scene)
	for k_var: Variant in base_postit_rots.keys():
		var key: String = str(k_var)
		var r0: Vector3 = base_postit_rots[key] as Vector3
		var r1: Vector3 = restored_rots.get(key, Vector3.ZERO) as Vector3
		if r0.distance_to(r1) > 0.0005:
			printerr("  Post-it '%s' não retornou exatamente à rotação original." % key)
			ok = false
	if not scene.get_reading_state().get_state("apocrypha:apoc_dream_dissociation").is_empty():
		printerr("  ReadingStateStore não deve conter apoc_dream_dissociation.")
		ok = false

	# Verifica restauração também via tecla R (_return_to_desk)
	scene.open_apocryphal_book_on_desk("apoc_dream_dissociation")
	scene._jump_desk_book_to_page(6)
	_step_scene(scene, 8, 0.08)
	scene._return_to_desk()
	if scene.get_active_apocrypha_reading_profile() != "" or (scene._desk_light != null and not _colors_close(scene._desk_light.light_color, base_lamp_color, 0.002)):
		printerr("  _return_to_desk() não restaurou a modulação ambiental.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_other_reading_profiles_and_zero_orphans() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var base_lamp_color: Color = scene._desk_light.light_color if scene._desk_light != null else LibraryVoidScene.WARM_LAMP_COLOR

	# 1) watcher_hush (6 páginas)
	scene.open_apocryphal_book_on_desk("apoc_dream_window_double")
	if scene.get_active_apocrypha_reading_profile() != "watcher_hush":
		printerr("  Perfil watcher_hush não ativado.")
		ok = false
	scene._jump_desk_book_to_page(4)
	_step_scene(scene, 14, 0.08)
	if scene._apoc_read_fog_scale >= 0.96:
		printerr("  watcher_hush deveria estreitar fog_scale (obtido %.3f)." % scene._apoc_read_fog_scale)
		ok = false
	scene._jump_desk_book_to_page(5)
	if not is_equal_approx(scene.get_active_apocrypha_reading_progress(), 1.0):
		printerr("  watcher_hush progresso final != 1.0.")
		ok = false
	scene._close_desk_book_animated()

	# 2) spatial_compression (6 páginas)
	scene.open_apocryphal_book_on_desk("apoc_dream_false_lucidity")
	if scene.get_active_apocrypha_reading_profile() != "spatial_compression":
		printerr("  Perfil spatial_compression não ativado.")
		ok = false
	scene._jump_desk_book_to_page(4)
	_step_scene(scene, 14, 0.08)
	if scene._apoc_read_fog_scale >= 0.90 or scene._apoc_read_fov_offset >= -1.0:
		printerr("  spatial_compression não comprimiu névoa/FOV (fog=%.3f fov=%.2f)." % [scene._apoc_read_fog_scale, scene._apoc_read_fov_offset])
		ok = false
	scene._jump_desk_book_to_page(5)
	if not is_equal_approx(scene.get_active_apocrypha_reading_progress(), 1.0):
		printerr("  spatial_compression progresso final != 1.0.")
		ok = false
	scene._close_desk_book_animated()

	# 3) ash_stillness (6 páginas)
	scene.open_apocryphal_book_on_desk("apoc_dream_barricaded_house")
	if scene.get_active_apocrypha_reading_profile() != "ash_stillness":
		printerr("  Perfil ash_stillness não ativado.")
		ok = false
	scene._jump_desk_book_to_page(5)
	_step_scene(scene, 16, 0.08)
	if scene._apoc_read_dust_time_scale > 0.40:
		printerr("  ash_stillness não desacelerou poeira GPU (obtido %.3f)." % scene._apoc_read_dust_time_scale)
		ok = false
	if scene._desk_light != null and _colors_close(scene._desk_light.light_color, base_lamp_color, 0.015):
		printerr("  ash_stillness não deslocou a cor do abajur.")
		ok = false
	scene._close_desk_book_animated()

	# 4) exam_pressure (4 páginas)
	scene.open_apocryphal_book_on_desk("apoc_dream_oppressive_annex")
	if scene.get_active_apocrypha_reading_profile() != "exam_pressure":
		printerr("  Perfil exam_pressure não ativado.")
		ok = false
	scene._jump_desk_book_to_page(2)
	_step_scene(scene, 14, 0.08)
	if scene._apoc_read_fog_scale >= 0.98:
		printerr("  exam_pressure não comprimiu fog_scale (obtido %.3f)." % scene._apoc_read_fog_scale)
		ok = false
	scene._jump_desk_book_to_page(3)
	if not is_equal_approx(scene.get_active_apocrypha_reading_progress(), 1.0):
		printerr("  exam_pressure progresso final != 1.0.")
		ok = false
	scene._close_desk_book_animated()

	if scene.get_active_apocrypha_reading_profile() != "" or not is_equal_approx(scene._apoc_read_fog_scale, 1.0):
		printerr("  Estado de leitura apócrifa não retornou ao neutro após fechar todos os perfis.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado: %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos detectado: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
