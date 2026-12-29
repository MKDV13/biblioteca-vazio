class_name TestLote37aReleaseFixes
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote37a_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote37a_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote37a_apocrypha.json"
const TMP_MENGER_PATH: String = "user://tmp_test_lote37a_menger.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_menger_math_cache_and_impossible_coord_neutralization", "callable": Callable(self, "test_menger_math_cache_and_impossible_coord_neutralization")},
		{"name": "test_audio_unmute_menger_rain_pause_and_duck_reset", "callable": Callable(self, "test_audio_unmute_menger_rain_pause_and_duck_reset")},
		{"name": "test_reader_async_cache_population_clean_note_focus_guard_and_panning_reset", "callable": Callable(self, "test_reader_async_cache_population_clean_note_focus_guard_and_panning_reset")},
		{"name": "test_settings_nan_inf_prev_fallback_and_adapters_pck_safety", "callable": Callable(self, "test_settings_nan_inf_prev_fallback_and_adapters_pck_safety")},
		{"name": "test_menger_store_bak_recovery_and_desk_tactile_tangential_and_basis", "callable": Callable(self, "test_menger_store_bak_recovery_and_desk_tactile_tangential_and_basis")},
		{"name": "test_scene_menger_input_blocks_hud_no_dup_hover_clear_and_live_i18n", "callable": Callable(self, "test_scene_menger_input_blocks_hud_no_dup_hover_clear_and_live_i18n")},
	]


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	printerr("  [37A] %s" % message)
	return false


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	for suffix: String in ["", CatalogRepository.TEMP_SUFFIX, CatalogRepository.BACKUP_SUFFIX, ".prev"]:
		var target: String = fs_path + suffix
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)


func _cleanup_temp_files() -> void:
	for path: String in [TMP_SETTINGS_PATH, TMP_READING_PATH, TMP_APOCRYPHA_PATH, TMP_MENGER_PATH]:
		_remove_file(path)


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(
		TMP_SETTINGS_PATH,
		TMP_READING_PATH,
		false,
		TMP_APOCRYPHA_PATH
	)
	scene._menger_store_path = TMP_MENGER_PATH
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
	if scene._reader_panel != null and is_instance_valid(scene._reader_panel) and scene._reader_panel.visible:
		scene._reader_panel.close_reader()
	if scene.is_in_menger_noclip():
		scene.exit_menger_noclip()
	if scene._audio_player != null and is_instance_valid(scene._audio_player):
		scene._audio_player._exit_tree()
	if scene._reader_panel != null and is_instance_valid(scene._reader_panel):
		scene._reader_panel._exit_tree()
	scene._exit_tree()
	scene.free()


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (
		node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D
	) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _find_seed_with_anomaly(coord: Vector2i, target_anomaly: int) -> int:
	var probe: MengerExpeditionState = MengerExpeditionState.new()
	for candidate_seed: int in range(1, 2000):
		probe.begin_expedition(candidate_seed, ArchivalDreadState.STAGE_0_ORDINARY, [])
		if int(probe.evaluate_sector(coord).get("anomaly", MengerExpeditionState.ANOMALY_NONE)) == target_anomaly:
			return candidate_seed
	return -1


func test_menger_math_cache_and_impossible_coord_neutralization() -> bool:
	var ok: bool = true

	var anchors_a: Array[Dictionary] = MengerSpongeMath.get_relic_niche_anchors()
	var original_id: String = str(anchors_a[0]["id"])
	anchors_a[0]["id"] = "mutated"
	var anchors_b: Array[Dictionary] = MengerSpongeMath.get_relic_niche_anchors()
	ok = _check(
		anchors_b.size() == 4 and str(anchors_b[0]["id"]) == original_id,
		"cache de get_relic_niche_anchors() foi corrompido por mutação da cópia."
	) and ok

	var pillars_a: PackedInt32Array = MengerSpongeMath.get_skewable_corner_pillar_indices()
	var original_pillar_0: int = pillars_a[0]
	pillars_a[0] = -999
	var pillars_b: PackedInt32Array = MengerSpongeMath.get_skewable_corner_pillar_indices()
	ok = _check(
		not pillars_b.is_empty() and pillars_b[0] == original_pillar_0,
		"cache de get_skewable_corner_pillar_indices() foi corrompido por mutação da cópia."
	) and ok

	var impossible_seed: int = _find_seed_with_anomaly(
		Vector2i(1, 0),
		MengerExpeditionState.ANOMALY_IMPOSSIBLE_COORD
	)
	ok = _check(impossible_seed >= 0, "seed com ANOMALY_IMPOSSIBLE_COORD não encontrada.") and ok
	if impossible_seed >= 0:
		var state: MengerExpeditionState = MengerExpeditionState.new()
		state.begin_expedition(impossible_seed, ArchivalDreadState.STAGE_0_ORDINARY, [])
		var entered: Dictionary = state.step_sector_transition(1, 0)
		var active_info: Dictionary = entered.get("sector_info", {}) as Dictionary
		ok = _check(
			bool(active_info.get("anomaly_active", false))
			and str(active_info.get("display_coord", "")) != "1·0",
			"ANOMALY_IMPOSSIBLE_COORD ativo não distorceu display_coord."
		) and ok

		var retreat: Dictionary = state.step_sector_transition(-1, 0)
		ok = _check(
			str(retreat.get("outcome", "")) == "anomaly_retreat_ok"
			and state.neutralized_sectors.has("1,0"),
			"recuo não neutralizou setor (1,0)."
		) and ok

		var after_info: Dictionary = state.evaluate_sector(Vector2i(1, 0))
		ok = _check(
			not bool(after_info.get("anomaly_active", true))
			and str(after_info.get("display_coord", "")) == "1·0",
			"B09: setor neutralizado continuou exibindo display_coord distorcido: '%s'." % str(after_info.get("display_coord", ""))
		) and ok

		var reenter: Dictionary = state.step_sector_transition(1, 0)
		var reenter_info: Dictionary = reenter.get("sector_info", {}) as Dictionary
		ok = _check(
			str(reenter.get("outcome", "")) == "entered_sector"
			and not bool(reenter_info.get("anomaly_active", true))
			and str(reenter_info.get("display_coord", "")) == "1·0",
			"cache do setor ativo não refletiu coordenada real após reentrada."
		) and ok

		var collect_res: Dictionary = state.collect_current_sector_relic()
		if bool(collect_res.get("collected", false)):
			var post_collect: Dictionary = state.evaluate_sector(state.sector)
			ok = _check(
				not bool(post_collect.get("has_relic", true)),
				"cache do setor ativo não foi invalidado após collect_current_sector_relic()."
			) and ok

		state.abort_expedition()
		ok = _check(
			not state._cached_sector_valid and state.sector == Vector2i.ZERO,
			"abort_expedition() não invalidou cache do setor ativo."
		) and ok

	return ok


func test_audio_unmute_menger_rain_pause_and_duck_reset() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var audio: VoidAudioPlayer = VoidAudioPlayer.new()
	audio._ready()
	audio.flush_prewarm_sync()
	var ok: bool = true

	var expected_ambient_db: float = audio.get_effective_channel_volume_db(VoidAudioPlayer.AMBIENT_VOLUME_DB)
	audio.set_muted(true)
	ok = _check(
		is_equal_approx(audio._ambient_player.volume_db, VoidAudioPlayer.SILENT_MASTER_VOLUME_DB),
		"set_muted(true) não silenciou _ambient_player.volume_db."
	) and ok

	audio.set_muted(false)
	ok = _check(
		absf(audio._ambient_player.volume_db - expected_ambient_db) < 0.05,
		"B04: set_muted(false) não restaurou _ambient_player.volume_db (esperado %.2f, obtido %.2f)." % [
			expected_ambient_db,
			audio._ambient_player.volume_db,
		]
	) and ok

	audio.set_rain_intensity(0.7)
	audio._current_rain_intensity = 0.7
	audio._apply_rain_player_state()
	var active_rain_db: float = audio._rain_player.volume_db
	ok = _check(
		active_rain_db > VoidAudioPlayer.SILENT_MASTER_VOLUME_DB + 1.0,
		"chuva não ficou audível antes de entrar no Menger."
	) and ok

	audio.set_menger_mode(true)
	ok = _check(
		is_equal_approx(audio._rain_player.volume_db, VoidAudioPlayer.SILENT_MASTER_VOLUME_DB),
		"B11: set_menger_mode(true) não pausou/silenciou a chuva."
	) and ok

	audio.duck_ambient(5.0, 0.1)
	audio._ambient_duck_factor = 0.1
	audio.set_menger_mode(false)
	ok = _check(
		is_equal_approx(audio.get_ambient_duck_factor(), 1.0)
		and absf(audio._rain_player.volume_db - active_rain_db) < 0.05
		and absf(audio._ambient_player.volume_db - expected_ambient_db) < 0.05,
		"B11: sair do Menger não zerou ducking ou não restaurou chuva/ambiente."
	) and ok

	audio._exit_tree()
	audio.free()
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_audio_unmute_menger_rain_pause_and_duck_reset deixou nós órfãos."
	) and ok
	return ok


func test_reader_async_cache_population_clean_note_focus_guard_and_panning_reset() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ok: bool = true

	var reader: BookReaderPanel = BookReaderPanel.new()
	reader._ready()
	var loader: OnDemandMediaLoader = reader.get_media_loader()

	var src: SourceRecord = SourceRecord.new(
		"src_37a_cache",
		"Volume Cache 37A",
		"text_doc",
		2026,
		"",
		"user://inexistente_37a_cache.txt",
		2,
		"page"
	)
	var item_0: ShelfItem = ShelfItem.new(null, src, src.id, "page:1", "P1", src.get_spine_color())
	var item_1: ShelfItem = ShelfItem.new(null, src, src.id, "page:2", "P2", src.get_spine_color())
	var proj: ShelfProjection = ShelfProjection.new("shelf:37a", "Cache 37A", "source", src.id, [item_0, item_1])
	var loaded_res: MediaLoadResult = MediaLoadResult.success_text("page:1", "Conteudo em cache")

	reader._projection = proj
	reader._apply_loaded_media_result(item_0, loaded_res, false)
	var peeked: MediaLoadResult = loader.peek_cached(src, "page:1")
	ok = _check(
		peeked != null and peeked.ok and peeked.text_content == "Conteudo em cache",
		"B03: _apply_loaded_media_result() não populou cache de OnDemandMediaLoader."
	) and ok

	reader._panning = true
	reader._select_item(1)
	ok = _check(not reader._panning, "B14: _select_item() não resetou _panning.") and ok

	reader._panning = true
	reader.close_reader()
	ok = _check(not reader._panning, "B14: close_reader() não resetou _panning.") and ok

	reader.open_ephemeral_note("Carta", "Texto da carta")
	reader._set_focus_mode(true)
	ok = _check(
		reader._clean_note_mode
		and not reader._focus_mode
		and not reader._left_col.visible
		and not reader._right_scroll.visible,
		"B14: _set_focus_mode(true) não foi bloqueado em _clean_note_mode."
	) and ok
	reader._set_focus_mode(false)
	ok = _check(
		not reader._left_col.visible and not reader._right_scroll.visible,
		"B14: _set_focus_mode(false) reexibiu colunas laterais em _clean_note_mode."
	) and ok

	ok = _check(
		reader._chapter_tree.focus_mode == Control.FOCUS_NONE
		and reader._postit_list.focus_mode == Control.FOCUS_NONE
		and reader._card_save_button.focus_mode == Control.FOCUS_NONE
		and reader._card_tear_button.focus_mode == Control.FOCUS_NONE,
		"B14: controles não-textuais do BookReaderPanel deveriam usar FOCUS_NONE."
	) and ok

	reader.close_reader()
	reader._exit_tree()
	reader.free()

	var pause_menu: PauseMenuPanel = PauseMenuPanel.new()
	pause_menu._ready()
	ok = _check(
		pause_menu.focus_mode == Control.FOCUS_ALL,
		"B05: PauseMenuPanel deveria usar FOCUS_ALL."
	) and ok
	pause_menu.free()

	var settings_panel: SettingsPanel = SettingsPanel.new()
	settings_panel._ready()
	ok = _check(
		settings_panel._update_check_button.focus_mode == Control.FOCUS_NONE
		and settings_panel._update_open_release_button.focus_mode == Control.FOCUS_NONE,
		"B14: botões de atualização em SettingsPanel deveriam usar FOCUS_NONE."
	) and ok
	settings_panel.free()

	var manager_panel: LibraryManagerPanel = LibraryManagerPanel.new()
	manager_panel._ready()
	ok = _check(
		manager_panel._source_list.focus_mode == Control.FOCUS_NONE
		and manager_panel._rename_button.focus_mode == Control.FOCUS_NONE
		and manager_panel._recolor_button.focus_mode == Control.FOCUS_NONE,
		"B14: controles não-textuais em LibraryManagerPanel deveriam usar FOCUS_NONE."
	) and ok
	manager_panel.free()

	var import_panel: ImportDialogPanel = ImportDialogPanel.new()
	import_panel._ready()
	ok = _check(
		import_panel._close_button.focus_mode == Control.FOCUS_NONE
		and import_panel._pick_folder_button.focus_mode == Control.FOCUS_NONE
		and import_panel._pick_file_button.focus_mode == Control.FOCUS_NONE
		and import_panel._cancel_button.focus_mode == Control.FOCUS_NONE
		and import_panel._import_button.focus_mode == Control.FOCUS_NONE,
		"B14: botões de ImportDialogPanel deveriam usar FOCUS_NONE."
	) and ok
	import_panel.free()

	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_reader_async_cache_population_clean_note_focus_guard_and_panning_reset deixou nós órfãos."
	) and ok
	return ok


func test_settings_nan_inf_prev_fallback_and_adapters_pck_safety() -> bool:
	_cleanup_temp_files()
	var ok: bool = true

	# B08: UserSettings rejeitando NaN/INF e recuperando .prev
	var settings: UserSettings = UserSettings.new()
	settings.master_volume = 0.5
	settings.fov_deg = 60.0
	settings.apply_from_dictionary({
		"master_volume": NAN,
		"fov_deg": INF,
		"grain_intensity": -INF,
	})
	ok = _check(
		is_equal_approx(settings.master_volume, 0.5)
		and is_equal_approx(settings.fov_deg, 60.0)
		and is_equal_approx(settings.grain_intensity, 1.0),
		"B08: UserSettings não rejeitou NaN/INF."
	) and ok

	ok = _check(settings.save_to_path(TMP_SETTINGS_PATH) == OK, "falha ao salvar settings temporário.") and ok
	var fs_settings: String = ProjectSettings.globalize_path(TMP_SETTINGS_PATH)
	var fs_prev: String = fs_settings + ".prev"
	ok = _check(DirAccess.rename_absolute(fs_settings, fs_prev) == OK, "falha ao mover settings para .prev.") and ok
	var recovered_settings: UserSettings = UserSettings.new()
	ok = _check(
		recovered_settings.load_from_path(TMP_SETTINGS_PATH) == OK
		and is_equal_approx(recovered_settings.master_volume, 0.5)
		and is_equal_approx(recovered_settings.fov_deg, 60.0),
		"B08: UserSettings não recuperou arquivo .prev quando o primário está ausente."
	) and ok

	# B16a: normalize_slashes removendo aspas envolventes
	ok = _check(
		AdapterUtils.normalize_slashes("\"C:\\Users\\Test\\book.pdf\"") == "C:/Users/Test/book.pdf"
		and AdapterUtils.normalize_slashes("'C:\\Users\\Test\\dir\\'") == "C:/Users/Test/dir",
		"B16a: AdapterUtils.normalize_slashes() não removeu aspas envolventes."
	) and ok

	# B07: FolderSync recusando origem res://
	var res_src: SourceRecord = SourceRecord.new("src_res_ro", "Sample", "folder_shelf", 2026, "", "res://data/sample_sources", 1, "file")
	var res_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "ro", "2026-12-29T00:00:00Z", [res_src], [])
	var res_diff: Dictionary = FolderSync.scan_source_diff(res_snap, "src_res_ro")
	ok = _check(
		not bool(res_diff.get("ok", true)) and str(res_diff.get("error", "")).contains("somente-leitura"),
		"B07: FolderSync não bloqueou sincronização de origem res://."
	) and ok

	# B07: SidecarRunner standalone sem script empacotado retorna ""
	ok = _check(
		SidecarRunner.resolve_sidecar_script_path(true, "C:/nonexistent_pck_dir_37a") == "",
		"B07: resolve_sidecar_script_path(true, ...) não retornou vazio para dir inexistente."
	) and ok

	# B16g: _tcp_read_line_locked consumindo _daemon_rx_leftover
	var prev_leftover: PackedByteArray = SidecarRunner._daemon_rx_leftover
	var prev_tcp: StreamPeerTCP = SidecarRunner._daemon_tcp
	SidecarRunner._daemon_tcp = null
	SidecarRunner._daemon_rx_leftover = "{\"ok\":true}\ntail".to_utf8_buffer()
	var line_bytes: PackedByteArray = SidecarRunner._tcp_read_line_locked(Time.get_ticks_msec() + 50)
	var remaining_leftover: String = SidecarRunner._daemon_rx_leftover.get_string_from_utf8()
	SidecarRunner._daemon_rx_leftover = prev_leftover
	SidecarRunner._daemon_tcp = prev_tcp
	ok = _check(
		line_bytes.get_string_from_utf8() == "{\"ok\":true}" and remaining_leftover == "tail",
		"B16g: _tcp_read_line_locked() não consumiu _daemon_rx_leftover corretamente."
	) and ok

	# B07: ApocryphaStateStore não purga IDs quando catálogo externo falha ao abrir
	var apoc_store: ApocryphaStateStore = ApocryphaStateStore.new()
	apoc_store.mark_discovered("apoc_ledger_01", 10)
	ok = _check(apoc_store.save_to_file(TMP_APOCRYPHA_PATH), "falha ao salvar apocrypha temporário.") and ok
	var apoc_reload: ApocryphaStateStore = ApocryphaStateStore.new()
	apoc_reload._external_catalog_paths_override = ["res://data/does_not_exist_apocrypha_37a.json"]
	ok = _check(
		apoc_reload.load_from_file(TMP_APOCRYPHA_PATH)
		and apoc_reload.is_discovered("apoc_ledger_01"),
		"B07: ApocryphaStateStore purgou IDs quando catálogo externo falhou ao abrir."
	) and ok

	# B15: CatalogEditor.clone_snapshot() clona tags/meta profundamente
	var orig_src: SourceRecord = SourceRecord.new("src_clone", "Clone", "text_file", 2026, "", "user://c.txt", 1, "page")
	var orig_anc: AnchorRecord = AnchorRecord.new("anc_clone", "src_clone", "page:1", "A", "", "", ["alpha"], {"nested": {"k": "v"}})
	var orig_snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "clone", "2026-12-29T00:00:00Z", [orig_src], [orig_anc])
	var cloned_snap: CatalogSnapshot = CatalogEditor.clone_snapshot(orig_snap)
	cloned_snap.anchors[0].tags.append("beta")
	(cloned_snap.anchors[0].meta["nested"] as Dictionary)["k"] = "changed"
	ok = _check(
		orig_snap.anchors[0].tags == ["alpha"]
		and str((orig_snap.anchors[0].meta["nested"] as Dictionary)["k"]) == "v",
		"B15: CatalogEditor.clone_snapshot() compartilhou referências de AnchorRecord."
	) and ok

	_cleanup_temp_files()
	return ok


func test_menger_store_bak_recovery_and_desk_tactile_tangential_and_basis() -> bool:
	_cleanup_temp_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ok: bool = true

	# B08: MengerExpeditionStore recupera .bak quando primário está ausente
	var store: MengerExpeditionStore = MengerExpeditionStore.new()
	store.claim_pedestal_letter()
	ok = _check(store.save_to_path(TMP_MENGER_PATH), "falha ao salvar MengerExpeditionStore.") and ok
	var fs_menger: String = ProjectSettings.globalize_path(TMP_MENGER_PATH)
	var fs_menger_bak: String = fs_menger + CatalogRepository.BACKUP_SUFFIX
	ok = _check(DirAccess.rename_absolute(fs_menger, fs_menger_bak) == OK, "falha ao mover menger store para .bak.") and ok
	var recovered_store: MengerExpeditionStore = MengerExpeditionStore.new()
	ok = _check(
		recovered_store.load_from_path(TMP_MENGER_PATH) and recovered_store.has_tuning_fork(),
		"B08: MengerExpeditionStore não recuperou .bak."
	) and ok

	var scene: LibraryVoidScene = _boot_scene_headless()
	ok = _check(
		scene._menger_store != null and scene._menger_store.has_tuning_fork(),
		"B08: LibraryVoidScene não carregou MengerExpeditionStore a partir do .bak."
	) and ok
	_dispose_scene_headless(scene)

	# B12: empurrão tangencial entre borda direita da mesa e base do abajur
	var lamp_circles: Array[Dictionary] = [{"center": Vector2(0.88, -0.30), "radius": 0.165}]
	var desk_min: Vector2 = Vector2(-1.06, -0.49)
	var desk_max: Vector2 = Vector2(1.06, 0.49)
	var pad_r: float = 0.04
	var resolved_pad: Vector2 = DeskTactileMath.clamp_and_resolve_pad_xz(
		Vector2(1.02, -0.30),
		desk_min,
		desk_max,
		pad_r,
		lamp_circles,
		[]
	)
	ok = _check(
		resolved_pad.x >= desk_min.x + pad_r - 0.001
		and resolved_pad.x <= desk_max.x - pad_r + 0.001
		and resolved_pad.y >= desk_min.y + pad_r - 0.001
		and resolved_pad.y <= desk_max.y - pad_r + 0.001
		and resolved_pad.distance_to(Vector2(0.88, -0.30)) >= 0.165 + pad_r - 0.001,
		"B12: resolução tangencial falhou entre borda da mesa e abajur: %s." % str(resolved_pad)
	) and ok

	# B16d: set_book_key reseta _has_source_dimensions
	var rig: DeskBookRig = DeskBookRig.new()
	rig._ready()
	rig.set_book_dimensions(Vector3(0.08, 0.32, 0.22), 3)
	ok = _check(rig._has_source_dimensions, "set_book_dimensions não ativou _has_source_dimensions.") and ok
	rig.set_book_key("other_book_key_37a")
	ok = _check(not rig._has_source_dimensions, "B16d: set_book_key() não resetou _has_source_dimensions.") and ok
	rig.free()

	# B13: DeskRecentBooksStack sem cisalhamento (colunas ortogonais)
	var stack: DeskRecentBooksStack = DeskRecentBooksStack.new()
	stack._ready()
	stack.configure_recent_books([
		{"source_id": "src_s1", "title": "Livro 1", "book_key": "src_s1", "page_count": 20},
	])
	var book_node: MeshInstance3D = stack._books_holder.get_child(0) as MeshInstance3D
	var bx: Vector3 = book_node.transform.basis.x.normalized()
	var by: Vector3 = book_node.transform.basis.y.normalized()
	var bz: Vector3 = book_node.transform.basis.z.normalized()
	ok = _check(
		absf(bx.dot(by)) < 0.001 and absf(bx.dot(bz)) < 0.001 and absf(by.dot(bz)) < 0.001,
		"B13: basis de DeskRecentBooksStack apresentou cisalhamento."
	) and ok
	stack.clear_stack()
	stack.free()

	# B16c: ShelfWatcher.retreat_and_free() fora da árvore chama queue_free()
	var watcher: ShelfWatcher = ShelfWatcher.new()
	watcher.configure(1.0, 0.9, 0.4, 1.8)
	watcher.retreat_and_free()
	ok = _check(watcher.is_queued_for_deletion(), "B16c: ShelfWatcher.retreat_and_free() não chamou queue_free() fora da árvore.") and ok
	watcher.free()

	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_menger_store_bak_recovery_and_desk_tactile_tangential_and_basis deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_scene_menger_input_blocks_hud_no_dup_hover_clear_and_live_i18n() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	ok = _check(
		warm_light != null and not warm_light.shadow_enabled and _count_dynamic_lights(scene) == 1,
		"orçamento de luz violado no boot."
	) and ok

	# B06: bloqueios dentro da Esponja de Menger
	ok = _check(scene.enter_menger_noclip("manual"), "falha ao entrar na Esponja.") and ok
	scene._sync_pause_menu_state()
	var pause_menu: PauseMenuPanel = scene.get_pause_menu_panel()
	ok = _check(
		pause_menu._raise_all_button.disabled
		and not pause_menu._raise_all_button.visible
		and pause_menu._import_button.disabled
		and pause_menu._manager_button.disabled
		and pause_menu._search_button.disabled,
		"B06: PauseMenuPanel não desabilitou/ocultou ações de estante/catálogo no Menger."
	) and ok

	var ctrl_k: InputEventKey = InputEventKey.new()
	ctrl_k.pressed = true
	ctrl_k.ctrl_pressed = true
	ctrl_k.keycode = KEY_K
	scene._unhandled_input(ctrl_k)
	var key_m: InputEventKey = InputEventKey.new()
	key_m.pressed = true
	key_m.keycode = KEY_M
	scene._unhandled_input(key_m)
	scene._on_raise_all_requested()
	scene._on_open_import_requested()
	scene._on_open_library_manager_requested()
	ok = _check(
		not scene._command_palette.visible
		and not scene._library_manager.visible
		and not scene._import_panel.visible
		and scene._active_shelves.is_empty(),
		"B06: Ctrl+K, M ou ações de estante/catálogo não foram bloqueadas no Menger."
	) and ok

	# B16e: sem duplicação de distance_to_anchor na HUD do Menger
	scene._menger_store.claim_pedestal_letter()
	scene._menger_store.record_extraction([MengerRelicCatalog.ID_AMBER_LOUPE], 4, 1)
	scene._menger_expedition.begin_expedition(3701, ArchivalDreadState.STAGE_0_ORDINARY, scene._menger_store.get_extracted_relic_ids())
	scene._trigger_menger_acoustic_pulse()
	var dist_token: String = Localization.t("menger.hud.distance_to_anchor", {"distance": 0})
	var status_text: String = scene._hud._toast_label.text if scene._hud._toast_label != null else ""
	ok = _check(
		status_text.count(dist_token) == 1,
		"B16e: distance_to_anchor apareceu %d vezes na HUD do Menger: '%s'." % [status_text.count(dist_token), status_text]
	) and ok

	scene.exit_menger_noclip()

	# B12: limpar _hovered_desk_relic_id ao mirar no vazio
	scene._hovered_desk_relic_id = MengerRelicCatalog.ID_CODEX
	scene._hud.set_interaction_hint("Relíquia")
	var saved_camera: Camera3D = scene._camera
	scene._camera = null
	scene._update_hover_at(Vector2(-10000.0, -10000.0))
	scene._camera = saved_camera
	ok = _check(
		scene._hovered_desk_relic_id.is_empty() and not scene._hud.is_hint_visible(),
		"B12: hover de relíquia não foi limpo ao mirar no vazio."
	) and ok

	# B10: refresh_localization() em relíquia legível na mesa e lombada apócrifa
	scene._menger_store.record_extraction([MengerRelicCatalog.ID_SLIP_01], 1, 1)
	var opened_slip: bool = scene.open_apocryphal_book_on_desk(MengerRelicCatalog.ID_SLIP_01)
	ok = _check(opened_slip, "não foi possível abrir ficha legível na mesa.") and ok
	var pt_title: String = scene._carried_projection.title if scene._carried_projection != null else ""
	Localization.set_locale("en")
	scene.refresh_localization()
	var en_title: String = scene._carried_projection.title if scene._carried_projection != null else ""
	ok = _check(
		not en_title.is_empty() and en_title != pt_title,
		"B10: refresh_localization() não atualizou título da relíquia legível aberta ('%s' vs '%s')." % [pt_title, en_title]
	) and ok

	Localization.set_locale("pt_br")
	var apoc_proj: ShelfProjection = ApocryphaStateStore.build_book_projection("apoc_ledger_01")
	apoc_proj.query_kind = "apocrypha"
	apoc_proj.query_value = ApocryphaCatalog.CATEGORY_HISTORY
	var shelf: ShelfBlock = ShelfBlock.new()
	var test_atlas: SpineLabelAtlas = SpineLabelAtlas.new()
	shelf.set_spine_label_atlas(test_atlas)
	shelf.configure(apoc_proj, scene._material_factory, 1)
	var pt_spine_title: String = str(shelf._book_entries[0]["title"])
	Localization.set_locale("en")
	shelf.refresh_localization()
	var en_spine_title: String = str(shelf._book_entries[0]["title"])
	ok = _check(
		not en_spine_title.is_empty() and en_spine_title != pt_spine_title,
		"B10: ShelfBlock.refresh_localization() não atualizou título apócrifo na lombada ('%s' vs '%s')." % [pt_spine_title, en_spine_title]
	) and ok
	shelf.free()

	Localization.set_locale("pt_br")
	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_scene_menger_input_blocks_hud_no_dup_hover_clear_and_live_i18n deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok
