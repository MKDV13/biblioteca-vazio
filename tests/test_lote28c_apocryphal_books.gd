class_name TestLote28cApocryphalBooks
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote28c_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote28c_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_apocrypha_state.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_psychological_catalog_archival_tone_audit", "callable": Callable(self, "test_psychological_catalog_archival_tone_audit")},
		{"name": "test_apocrypha_catalog_data_driven_integrity", "callable": Callable(self, "test_apocrypha_catalog_data_driven_integrity")},
		{"name": "test_apocrypha_state_store_isolation_and_on_demand_shelves", "callable": Callable(self, "test_apocrypha_state_store_isolation_and_on_demand_shelves")},
		{"name": "test_apocrypha_page_renderer_headless_format_and_diagrams", "callable": Callable(self, "test_apocrypha_page_renderer_headless_format_and_diagrams")},
		{"name": "test_scene_integration_spawn_collect_desk_read_and_on_demand_shelf", "callable": Callable(self, "test_scene_integration_spawn_collect_desk_read_and_on_demand_shelf")},
		{"name": "test_scene_reopen_from_apocryphal_shelf_isolation_and_zero_orphans", "callable": Callable(self, "test_scene_reopen_from_apocryphal_shelf_isolation_and_zero_orphans")},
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


func _build_fixture_snapshot(shelf_count: int = 2) -> CatalogSnapshot:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(shelf_count):
		var sid: String = "src_l28c_%02d" % i
		sources.append(SourceRecord.new(
			sid,
			"Volume Normal %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-26",
			"user://inexistente_l28c_%02d.pdf" % i,
			2,
			"page",
			"#5C4B3B"
		))
		anchors.append(AnchorRecord.new(
			"anc_l28c_%02d_1" % i,
			sid,
			"page:1",
			"Folha Um",
			"2026-12-26",
			"Registro normal.",
			["vazio"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l28c_fixture", "2026-12-26T00:00:00Z", sources, anchors)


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


func _flush_shelf_cascade(scene: LibraryVoidScene) -> void:
	var guard: int = 0
	while not scene._shelf_cascade_projections.is_empty() and guard < 120:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1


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


func test_psychological_catalog_archival_tone_audit() -> bool:
	if PsychologicalEventCatalog.get_event_count() != 72:
		printerr("  Esperado 72 eventos, obtido %d." % PsychologicalEventCatalog.get_event_count())
		return false

	var forbidden: Array[String] = [
		"Não vire agora",
		"Você não estava sozinho",
		"quem olha",
		"Quem deixou o abajur aceso?",
		"Alguém releu isto",
		"Essa nota não é sua letra",
	]

	var cog_events: Array[Dictionary] = PsychologicalEventCatalog.get_events_by_phobia(
		PsychologicalEventCatalog.PHOBIA_COGNITIVE_DISSONANCE
	)
	if cog_events.size() != 9:
		printerr("  Esperado 9 eventos cognitive_dissonance, obtido %d." % cog_events.size())
		return false

	var expected_samples: Dictionary = {
		"cog_hud_count_flicker": "+1 volume sem origem catalogada",
		"cog_false_save_timestamp": "Catálogo salvo há 1.096 dias",
		"cog_phantom_search_echo": "Consulta em cache: índice vazio",
		"cog_memory_loop_flash": "Carimbo de abertura repetido",
	}

	var all_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events()
	for ev: Dictionary in all_events:
		var ev_id: String = str(ev.get("id", ""))
		var params: Dictionary = ev.get("params", {}) as Dictionary
		var pool_var: Variant = params.get("text_pool", null)
		if not (pool_var is Array):
			continue
		var pool: Array = pool_var as Array
		for phrase_var: Variant in pool:
			var phrase: String = str(phrase_var)
			for banned: String in forbidden:
				if phrase.to_lower().contains(banned.to_lower()):
					printerr("  Frase proibida '%s' encontrada em '%s': '%s'." % [banned, ev_id, phrase])
					return false

	for ev_id: String in expected_samples.keys():
		var ev: Dictionary = PsychologicalEventCatalog.get_event_by_id(ev_id)
		var pool: Array = (ev.get("params", {}) as Dictionary).get("text_pool", []) as Array
		var needle: String = str(expected_samples[ev_id])
		if not pool.has(needle):
			printerr("  Mensagem arquivística esperada ausente em '%s': '%s'." % [ev_id, needle])
			return false

	return true


func test_apocrypha_catalog_data_driven_integrity() -> bool:
	var cats: Array[String] = ApocryphaCatalog.get_all_categories()
	if cats.size() != 4:
		printerr("  Esperado 4 categorias, obtido %d." % cats.size())
		return false
	for cat: String in cats:
		var label: String = ApocryphaCatalog.get_category_label(cat)
		if not label.begins_with("Ø · "):
			printerr("  Rótulo inválido para categoria '%s': '%s'." % [cat, label])
			return false

	if ApocryphaCatalog.get_builtin_book_count() != 8 or ApocryphaCatalog.get_book_count() < 8:
		printerr("  Esperado 8 livros apócrifos embutidos e >= 8 no total, obtido builtin=%d total=%d." % [ApocryphaCatalog.get_builtin_book_count(), ApocryphaCatalog.get_book_count()])
		return false

	var books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	var seen_ids: Dictionary = {}
	var ledger_orders: Array[int] = []
	for book: Dictionary in books:
		var bid: String = str(book.get("id", ""))
		if bid.is_empty() or seen_ids.has(bid):
			printerr("  ID apócrifo vazio ou duplicado: '%s'." % bid)
			return false
		seen_ids[bid] = true
		var cat: String = str(book.get("category", ""))
		if not cats.has(cat):
			printerr("  Categoria inválida em '%s': '%s'." % [bid, cat])
			return false
		var pages_var: Variant = book.get("pages", null)
		if not (pages_var is Array) or (pages_var as Array).is_empty():
			printerr("  Livro '%s' sem páginas." % bid)
			return false
		var open_ev: String = str(book.get("on_open_event_id", ""))
		if not open_ev.is_empty() and PsychologicalEventCatalog.get_event_by_id(open_ev).is_empty():
			printerr("  on_open_event_id inválido em '%s': '%s'." % [bid, open_ev])
			return false
		var last_ev: String = str(book.get("on_last_page_event_id", ""))
		if not last_ev.is_empty() and PsychologicalEventCatalog.get_event_by_id(last_ev).is_empty():
			printerr("  on_last_page_event_id inválido em '%s': '%s'." % [bid, last_ev])
			return false
		if str(book.get("series_id", "")) == "taygeta_ledger":
			ledger_orders.append(int(book.get("series_order", 0)))

	ledger_orders.sort()
	if ledger_orders != [1, 2, 3]:
		printerr("  Série 'taygeta_ledger' deveria ter ordens [1, 2, 3], obtido %s." % str(ledger_orders))
		return false

	var menger_gate: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_event_menger_gate")
	if (
		str(menger_gate.get("on_last_page_action", "")) != "noclip_menger"
		or str(menger_gate.get("on_last_page_event_id", "")) != "mega_abyss_infrasound"
	):
		printerr("  apoc_event_menger_gate sem ganchos esperados para o Lote 28D.")
		return false

	var has_menger_diag: bool = false
	for page_var: Variant in (menger_gate.get("pages", []) as Array):
		if str((page_var as Dictionary).get("diagram", "")) == "vanishing_corridor":
			has_menger_diag = true
	if not has_menger_diag:
		printerr("  apoc_event_menger_gate deveria conter página com diagrama 'vanishing_corridor'.")
		return false

	return true


func test_apocrypha_state_store_isolation_and_on_demand_shelves() -> bool:
	_remove_file(TMP_APOCRYPHA_PATH)
	var store: ApocryphaStateStore = ApocryphaStateStore.new()
	if not store.get_active_categories().is_empty() or not store.build_apocrypha_shelf_projections().is_empty():
		printerr("  Com 0 descobertos, categorias e estantes apócrifas devem ser vazias.")
		return false

	if not store.mark_discovered("apoc_ledger_03", 100):
		printerr("  1ª descoberta de apoc_ledger_03 deveria retornar true.")
		return false
	if store.mark_discovered("apoc_ledger_03", 101):
		printerr("  Descoberta duplicada deveria retornar false (idempotente).")
		return false
	if not store.mark_discovered("apoc_misc_margin", 102):
		printerr("  1ª descoberta de apoc_misc_margin deveria retornar true.")
		return false
	if not store.mark_discovered("apoc_ledger_01", 103):
		printerr("  1ª descoberta de apoc_ledger_01 deveria retornar true.")
		return false
	if store.mark_discovered("apoc_inexistente"):
		printerr("  ID inexistente não deve ser descoberto.")
		return false

	store.mark_opened("apoc_ledger_01")
	store.mark_completed("apoc_ledger_01")

	var active_cats: Array[String] = store.get_active_categories()
	if active_cats.size() != 2 or active_cats[0] != "history" or active_cats[1] != "misc":
		printerr("  Esperado categorias ativas [history, misc], obtido %s." % str(active_cats))
		return false

	var projs: Array[ShelfProjection] = store.build_apocrypha_shelf_projections()
	if projs.size() != 2:
		printerr("  Esperado 2 estantes sob demanda, obtido %d." % projs.size())
		return false

	var history_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(projs[0])
	if history_groups.size() != 2:
		printerr("  Estante history deveria conter 2 livros agrupados.")
		return false
	if history_groups[0].source_id != "apocrypha:apoc_ledger_01" or history_groups[1].source_id != "apocrypha:apoc_ledger_03":
		printerr("  Estante history fora da ordem canônica de série: [%s, %s]." % [history_groups[0].source_id, history_groups[1].source_id])
		return false
	if history_groups[0].shelf_row != history_groups[1].shelf_row or history_groups[0].shelf_row.is_empty():
		printerr("  Livros da mesma série deveriam compartilhar a mesma prateleira.")
		return false

	var misc_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(projs[1])
	if misc_groups.size() != 1 or misc_groups[0].shelf_row != ApocryphaStateStore.STANDALONE_ROW_LABEL:
		printerr("  Estante misc deveria colocar livro avulso na prateleira 'Avulsos'.")
		return false

	if not store.save_to_file(TMP_APOCRYPHA_PATH):
		printerr("  Falha ao salvar apocrypha_state temporário.")
		return false

	var reloaded: ApocryphaStateStore = ApocryphaStateStore.new()
	if not reloaded.load_from_file(TMP_APOCRYPHA_PATH):
		printerr("  Falha ao recarregar apocrypha_state temporário.")
		_remove_file(TMP_APOCRYPHA_PATH)
		return false
	if reloaded.get_discovered_count() != 3:
		printerr("  Round-trip esperava 3 livros descobertos, obtido %d." % reloaded.get_discovered_count())
		_remove_file(TMP_APOCRYPHA_PATH)
		return false
	if not reloaded.is_completed("apoc_ledger_01") or reloaded.is_completed("apoc_ledger_03"):
		printerr("  Round-trip divergiu no estado completed.")
		_remove_file(TMP_APOCRYPHA_PATH)
		return false
	var d_ids: Array[String] = reloaded.get_discovered_book_ids()
	if d_ids != ["apoc_ledger_03", "apoc_misc_margin", "apoc_ledger_01"]:
		printerr("  Ordem de descoberta não preservada no round-trip: %s." % str(d_ids))
		_remove_file(TMP_APOCRYPHA_PATH)
		return false

	_remove_file(TMP_APOCRYPHA_PATH)
	return true


func test_apocrypha_page_renderer_headless_format_and_diagrams() -> bool:
	var menger_book: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_curio_menger")
	var rings_book: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_ledger_02")

	var spread_m0: Dictionary = ApocryphaPageRenderer.render_book_spread_images(menger_book, 0, 384, 512)
	var spread_m1: Dictionary = ApocryphaPageRenderer.render_book_spread_images(menger_book, 1, 384, 512)
	var spread_r1: Dictionary = ApocryphaPageRenderer.render_book_spread_images(rings_book, 1, 384, 512)

	var images_to_check: Array[Dictionary] = [
		{"name": "menger_flyleaf", "img": spread_m0.get("left", null)},
		{"name": "menger_p1", "img": spread_m0.get("right", null)},
		{"name": "menger_p2_diagram", "img": spread_m1.get("left", null)},
		{"name": "rings_p2_diagram", "img": spread_r1.get("left", null)},
	]

	for entry: Dictionary in images_to_check:
		var img_name: String = str(entry["name"])
		var img: Image = entry["img"] as Image
		if img == null or img.is_empty():
			printerr("  Imagem nula ou vazia: %s." % img_name)
			return false
		if img.get_width() != 384 or img.get_height() != 512:
			printerr("  Dimensão incorreta em %s: %dx%d." % [img_name, img.get_width(), img.get_height()])
			return false
		if img.get_format() != Image.FORMAT_RGB8 or img.is_compressed():
			printerr("  Formato inválido ou comprimido em %s: %d." % [img_name, img.get_format()])
			return false
		var text_stats: Dictionary = _compute_luma_stats(img, 24, 24, 350, 260)
		if float(text_stats["span"]) < 0.30 or int(text_stats["dark_count"]) < 50:
			printerr("  Variância insuficiente de texto em %s: %s" % [img_name, str(text_stats)])
			return false

	# Verifica renderização real dos diagramas na metade inferior
	var menger_diag_stats: Dictionary = _compute_luma_stats(spread_m1["left"] as Image, 90, 240, 290, 440)
	if int(menger_diag_stats["dark_count"]) < 2500:
		printerr("  Diagrama Esponja de Menger parece vazio: %s" % str(menger_diag_stats))
		return false
	var rings_diag_stats: Dictionary = _compute_luma_stats(spread_r1["left"] as Image, 90, 240, 290, 440)
	if int(rings_diag_stats["dark_count"]) < 300:
		printerr("  Diagrama concentric_rings parece vazio: %s" % str(rings_diag_stats))
		return false

	return true


func test_scene_integration_spawn_collect_desk_read_and_on_demand_shelf() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene._snapshot = _build_fixture_snapshot(2)
	scene._on_raise_all_requested()
	_flush_shelf_cascade(scene)

	if scene.get_apocryphal_shelf_count() != 0:
		printerr("  Com 0 apócrifos descobertos, get_apocryphal_shelf_count() deveria ser 0.")
		ok = false

	if not scene.spawn_apocryphal_book("apoc_event_blackout"):
		printerr("  spawn_apocryphal_book('apoc_event_blackout') falhou.")
		ok = false
	if not scene.has_active_apocryphal_drop() or scene.get_active_apocryphal_drop_book_id() != "apoc_event_blackout":
		printerr("  Estado de drop físico inválido após spawn.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado após spawn: %d." % _count_dynamic_lights(scene))
		ok = false

	if not scene.collect_active_apocryphal_drop():
		printerr("  collect_active_apocryphal_drop() falhou.")
		ok = false
	if scene.has_active_apocryphal_drop():
		printerr("  Drop físico deveria ter sido removido após coleta.")
		ok = false
	if scene.get_active_apocryphal_book_id() != "apoc_event_blackout":
		printerr("  Livro apócrifo não está aberto na mesa após coleta.")
		ok = false
	if scene._book_anim_state.state != BookAnimationState.State.OPEN_ON_DESK:
		printerr("  Estado do livro deveria ser OPEN_ON_DESK, obtido %d." % scene._book_anim_state.state)
		ok = false
	if scene.get_apocryphal_shelf_count() != 1:
		printerr("  Após coletar 1 livro de 'events', deveria surgir silenciosamente 1 estante Ø (obtido %d)." % scene.get_apocryphal_shelf_count())
		ok = false
	if scene.get_last_triggered_psychological_event_id() != "cog_hud_count_flicker":
		printerr("  on_open_event_id esperado 'cog_hud_count_flicker', obtido '%s'." % scene.get_last_triggered_psychological_event_id())
		ok = false

	# Avança até a última página (3 páginas -> 2 viradas)
	scene._on_desk_page_turn_requested(1)
	scene._on_desk_page_turn_requested(1)

	if not scene.get_apocrypha_store().is_completed("apoc_event_blackout"):
		printerr("  Livro deveria estar marcado como completed ao chegar na última página.")
		ok = false
	if scene.get_last_triggered_psychological_event_id() != "nycto_blackout_blink":
		printerr("  on_last_page_event_id esperado 'nycto_blackout_blink', obtido '%s'." % scene.get_last_triggered_psychological_event_id())
		ok = false
	if not scene.get_reading_state().get_state("apocrypha:apoc_event_blackout").is_empty():
		printerr("  ReadingStateStore não pode conter entradas de livros apócrifos.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado ao ler apócrifo: %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_scene_reopen_from_apocryphal_shelf_isolation_and_zero_orphans() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene._snapshot = _build_fixture_snapshot(1)
	scene._on_raise_all_requested()
	_flush_shelf_cascade(scene)

	# Abre apoc_curio_menger diretamente
	if not scene.open_apocryphal_book_on_desk("apoc_curio_menger"):
		printerr("  open_apocryphal_book_on_desk('apoc_curio_menger') falhou.")
		ok = false
	if scene._desk_book_rig._right_live_page_material == null or scene._desk_book_rig._right_live_page_material.albedo_texture == null:
		printerr("  Textura procedural da página direita não foi aplicada ao DeskBookRig.")
		ok = false

	# Verifica que não abre o Reader 2D / SidecarRunner para livros apócrifos
	scene._open_current_book_in_reader_2d()
	if scene._reader_panel != null and scene._reader_panel.visible:
		printerr("  Livros apócrifos não devem abrir BookReaderPanel.")
		ok = false

	# Fecha e confirma reabertura a partir da estante Ø + gancho noclip_menger
	scene._close_desk_book_animated()
	if scene.get_apocryphal_shelf_count() != 1:
		printerr("  Deveria existir 1 estante Ø (curiosities).")
		ok = false

	var apoc_shelf: ShelfBlock = null
	for shelf: ShelfBlock in scene._active_shelves:
		if is_instance_valid(shelf) and shelf.projection != null and shelf.projection.query_kind == "apocrypha":
			apoc_shelf = shelf
			break
	if apoc_shelf == null or apoc_shelf.get_book_count() < 1:
		printerr("  Estante Ø inválida ou vazia.")
		ok = false
	elif not scene.open_apocryphal_book_on_desk("apoc_curio_menger", apoc_shelf, 0):
		printerr("  Reabertura a partir da estante Ø falhou.")
		ok = false

	# Testa gancho noclip_menger do apoc_event_menger_gate
	scene.open_apocryphal_book_on_desk("apoc_event_menger_gate")
	scene._jump_desk_book_to_page(2)
	if scene.get_last_apocrypha_action() != "noclip_menger":
		printerr("  Gancho esperado 'noclip_menger', obtido '%s'." % scene.get_last_apocrypha_action())
		ok = false
	if scene.get_last_triggered_psychological_event_id() != "mega_abyss_infrasound":
		printerr("  Evento de última página esperado 'mega_abyss_infrasound', obtido '%s'." % scene.get_last_triggered_psychological_event_id())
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
