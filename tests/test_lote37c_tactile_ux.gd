class_name TestLote37cTactileUx
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote37c_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote37c_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote37c_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_i18n_new_confirm_keys_and_lote30a_parity", "callable": Callable(self, "test_i18n_new_confirm_keys_and_lote30a_parity")},
		{"name": "test_audio_organic_variation_and_three_new_cues", "callable": Callable(self, "test_audio_organic_variation_and_three_new_cues")},
		{"name": "test_walk_inertia_and_roll_sync", "callable": Callable(self, "test_walk_inertia_and_roll_sync")},
		{"name": "test_desk_book_dominant_color_shelf_return_recent_hover_and_watcher_startle", "callable": Callable(self, "test_desk_book_dominant_color_shelf_return_recent_hover_and_watcher_startle")},
		{"name": "test_ui_polish_settings_percent_error_dismiss_backdrop_and_confirmations", "callable": Callable(self, "test_ui_polish_settings_percent_error_dismiss_backdrop_and_confirmations")},
		{"name": "test_menger_double_tap_r_anomaly_shader_lerp_accessibility_and_hd4000_budget", "callable": Callable(self, "test_menger_double_tap_r_anomaly_shader_lerp_accessibility_and_hd4000_budget")},
	]


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		printerr("  [L37C] %s" % msg)
		return false
	return true


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	if FileAccess.file_exists(fs_path):
		DirAccess.remove_absolute(fs_path)
	for suffix: String in [CatalogRepository.BACKUP_SUFFIX, CatalogRepository.TEMP_SUFFIX]:
		var extra_path: String = fs_path + suffix
		if FileAccess.file_exists(extra_path):
			DirAccess.remove_absolute(extra_path)


func _cleanup_tmp_files() -> void:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	_remove_file(TMP_READING_PATH.substr(0, TMP_READING_PATH.length() - 5) + "_menger.json")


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


func _make_lmb_press(pos: Vector2 = Vector2(4.0, 4.0)) -> InputEventMouseButton:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.button_index = MOUSE_BUTTON_LEFT
	ev.pressed = true
	ev.position = pos
	return ev


func _make_key_press(keycode: Key, ctrl: bool = false) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.keycode = keycode
	ev.pressed = true
	ev.echo = false
	ev.ctrl_pressed = ctrl
	return ev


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
	if scene.get_admin_debug_panel() != null:
		scene.get_admin_debug_panel()._ready()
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
	scene._sync_atmosphere_overlay_intensity()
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


func _build_fixture_snapshot_with_postits() -> CatalogSnapshot:
	var sources: Array[SourceRecord] = [
		SourceRecord.new(
			"src_l37c_a",
			"Manuscrito Alfa",
			"text_file",
			2026,
			"2026-12-29",
			"user://inexistente_l37c_a.txt",
			2,
			"page",
			"#2E4A62",
			"Conteúdo alfa."
		),
		SourceRecord.new(
			"src_l37c_b",
			"Manuscrito Beta",
			"text_file",
			2026,
			"2026-12-29",
			"user://inexistente_l37c_b.txt",
			1,
			"page",
			"#8C3B2B",
			"Conteúdo beta."
		),
	]
	var anchors: Array[AnchorRecord] = [
		AnchorRecord.new("anc_l37c_1", "src_l37c_a", "page:1", "Página 1", "2026-12-29", "Texto 1", ["lote37c"], {}),
		AnchorRecord.new("anc_l37c_2", "src_l37c_a", "page:2", "Página 2", "2026-12-29", "Texto 2", ["lote37c"], {}),
		AnchorRecord.new("postit_l37c_1", "src_l37c_a", "page:1", "Nota 1", "2026-12-29", "Rascunho inicial", ["postit", "nota"], {"kind": "postit", "color": "yellow", "u": 0.4, "v": 0.4, "edge": "none"}),
		AnchorRecord.new("postit_l37c_2", "src_l37c_a", "page:1", "Nota 2", "2026-12-29", "Segunda nota", ["postit"], {"kind": "postit", "color": "blue", "u": 0.6, "v": 0.6, "edge": "none"}),
	]
	return CatalogSnapshot.new("1.0.0", "l37c_fixture", "2026-12-29T00:00:00Z", sources, anchors)


func test_i18n_new_confirm_keys_and_lote30a_parity() -> bool:
	var ok: bool = true
	var locales: Array[String] = Localization.get_supported_locales()
	for loc: String in locales:
		var dict: Dictionary = _load_json_dict(Localization.get_locale_file_path(loc))
		for key: String in ["ui.confirm_again", "menger.hint_abort_confirm"]:
			ok = _check(dict.has(key), "[%s] chave ausente: '%s'." % [loc, key]) and ok
			var val: String = str(dict.get(key, "")).strip_edges()
			ok = _check(not val.is_empty(), "[%s] valor vazio para '%s'." % [loc, key]) and ok
			if loc == "ru" or loc == "uk":
				ok = _check(_contains_cyrillic(val), "[%s] '%s' deveria conter cirílico." % [loc, key]) and ok
	return ok


func test_audio_organic_variation_and_three_new_cues() -> bool:
	var ok: bool = true
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var audio: VoidAudioPlayer = VoidAudioPlayer.new()
	audio._ready()
	audio.flush_prewarm_sync()

	ok = _check(audio._postit_foley_streams.has("lift"), "prewarm deveria incluir post-it 'lift'.") and ok
	ok = _check(audio._psych_sfx_cache.is_empty(), "_psych_sfx_cache deve permanecer vazio após prewarm.") and ok

	var pitches: Array[float] = []
	var vols: Array[float] = []
	for i: int in range(6):
		audio.play_page_turn_foley(1)
		var slot: int = posmod(audio._sfx_2d_cursor - 1, audio._sfx_2d_pool.size())
		var p2d: AudioStreamPlayer = audio._sfx_2d_pool[slot]
		ok = _check(p2d.pitch_scale >= 0.949 and p2d.pitch_scale <= 1.051, "pitch de page_turn fora de 0.95..1.05: %.4f" % p2d.pitch_scale) and ok
		pitches.append(p2d.pitch_scale)
		vols.append(audio._sfx_2d_base_volumes[slot])
	var has_pitch_var: bool = false
	var has_vol_var: bool = false
	for i: int in range(1, pitches.size()):
		if not is_equal_approx(pitches[i], pitches[0]):
			has_pitch_var = true
		if not is_equal_approx(vols[i], vols[0]):
			has_vol_var = true
	ok = _check(has_pitch_var and has_vol_var, "play_page_turn_foley deveria variar pitch e volume.") and ok

	audio.play_footstep_3d(Vector3(1.0, 0.0, 0.0), 0)
	var step_slot: int = posmod(audio._sfx_3d_cursor - 1, audio._sfx_3d_pool.size())
	var step_p: float = audio._sfx_3d_pool[step_slot].pitch_scale
	ok = _check(step_p >= 0.949 and step_p <= 1.051, "pitch de footstep fora de 0.95..1.05: %.4f" % step_p) and ok

	audio.play_book_thud_3d(Vector3.ZERO, 1.0, ProceduralAtmosphereProfile.THUD_MATERIAL_LEATHER)
	var thud_slot: int = posmod(audio._sfx_3d_cursor - 1, audio._sfx_3d_pool.size())
	var thud_p: float = audio._sfx_3d_pool[thud_slot].pitch_scale
	ok = _check(thud_p >= 0.949 and thud_p <= 1.051, "pitch de book_thud fora de 0.95..1.05: %.4f" % thud_p) and ok

	audio.play_shelf_rumble_3d(Vector3.ZERO, true)
	var rum_slot: int = posmod(audio._sfx_3d_cursor - 1, audio._sfx_3d_pool.size())
	var rum_p: float = audio._sfx_3d_pool[rum_slot].pitch_scale
	ok = _check(rum_p >= 0.949 and rum_p <= 1.051, "pitch de shelf_rumble fora de 0.95..1.05: %.4f" % rum_p) and ok

	audio.play_lectern_slide_3d(Vector3.ZERO, true)
	var lec_slot: int = posmod(audio._sfx_3d_cursor - 1, audio._sfx_3d_pool.size())
	var lec_p: float = audio._sfx_3d_pool[lec_slot].pitch_scale
	ok = _check(lec_p >= 0.949 and lec_p <= 1.051, "pitch de lectern_slide fora de 0.95..1.05: %.4f" % lec_p) and ok

	# 3 novos cues físicos
	audio.play_book_cover_close_3d(Vector3(0.0, 0.74, -0.5), 1.0, ProceduralAtmosphereProfile.THUD_MATERIAL_LINEN)
	var close_slot: int = posmod(audio._sfx_3d_cursor - 1, audio._sfx_3d_pool.size())
	var close_p: float = audio._sfx_3d_pool[close_slot].pitch_scale
	ok = _check(close_p >= 0.819 and close_p <= 0.901, "play_book_cover_close_3d deveria usar pitch abafado 0.82..0.90 (%.4f)." % close_p) and ok

	audio.play_postit_foley("lift")
	var lift_stream: AudioStreamWAV = audio._postit_foley_streams.get("lift", null) as AudioStreamWAV
	ok = _check(lift_stream != null and lift_stream.data.size() > 100 and lift_stream.mix_rate == VoidAudioPlayer.MIX_RATE, "Cue post-it 'lift' inválido.") and ok

	audio.set_menger_mode(true)
	audio.set_menger_mode(false)
	var exhale_stream: AudioStreamWAV = audio._menger_sfx_cache.get("exit_exhale", null) as AudioStreamWAV
	ok = _check(exhale_stream != null and exhale_stream.data.size() > 100, "Sair do Menger deveria acionar cue 'exit_exhale'.") and ok
	ok = _check(audio._psych_sfx_cache.is_empty(), "'exit_exhale' não deve poluir _psych_sfx_cache.") and ok

	audio._exit_tree()
	audio.free()
	ok = _check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before, "VoidAudioPlayer deixou nós órfãos.") and ok
	return ok


func test_walk_inertia_and_roll_sync() -> bool:
	_cleanup_tmp_files()
	var ok: bool = true
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var target: Vector3 = Vector3(0.0, 0.0, -4.2)
	var v1: Vector3 = WalkController.smooth_horizontal_velocity(Vector3.ZERO, target, 0.016)
	ok = _check(v1.length() > 0.1 and v1.length() < target.length(), "Aceleração exponencial deveria ser progressiva (%.3f)." % v1.length()) and ok
	var v2: Vector3 = WalkController.smooth_horizontal_velocity(v1, target, 0.05)
	ok = _check(v2.length() > v1.length(), "Velocidade deveria continuar subindo.") and ok
	var dec: Vector3 = WalkController.smooth_horizontal_velocity(target, Vector3.ZERO, 0.05)
	ok = _check(dec.length() > 0.1 and dec.length() < target.length(), "Desaceleração deveria ser suave.") and ok
	var stopped: Vector3 = WalkController.smooth_horizontal_velocity(Vector3(0.005, 0.0, 0.0), Vector3.ZERO, 0.5)
	ok = _check(stopped.is_zero_approx(), "Abaixo do epsilon deveria zerar limpo.") and ok

	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._current_yaw = 1.25
	scene._target_yaw = 1.25
	scene._prev_camera_yaw = 1.25
	scene._return_to_desk()
	ok = _check(is_equal_approx(scene._prev_camera_yaw, scene._current_yaw), "_return_to_desk() não sincronizou _prev_camera_yaw.") and ok

	scene._current_yaw = -0.9
	scene._prev_camera_yaw = -0.9
	scene.enter_menger_noclip("admin_debug")
	ok = _check(is_equal_approx(scene._prev_camera_yaw, scene._current_yaw), "enter_menger_noclip() não sincronizou _prev_camera_yaw.") and ok
	scene.exit_menger_noclip()

	_dispose_scene_headless(scene)
	ok = _check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before, "Vazamento de nós órfãos no teste de caminhada.") and ok
	_cleanup_tmp_files()
	return ok


func test_desk_book_dominant_color_shelf_return_recent_hover_and_watcher_startle() -> bool:
	var ok: bool = true
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	# 1. DeskBookRig dominant_color
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig._ready()
	rig.set_book_key("src_color_test", "#2E4A62")
	var expected_col: Color = ProceduralMaterialFactory.calibrate_cover_tint(Color.html("#2E4A62"))
	var cover_mat: StandardMaterial3D = rig.get_cover_material()
	ok = _check(cover_mat != null and cover_mat.albedo_color.is_equal_approx(expected_col), "DeskBookRig não propagou dominant_color calibrado para _cover_material.") and ok
	rig.free()

	# 2. ShelfBlock apply_search_highlight mata tween e set_book_carried fora da árvore é determinístico
	ShelfBlock.reset_shared_spine_label_atlas()
	var src: SourceRecord = SourceRecord.new("sb_src_0", "Volume 0", "text_file", 2026, "2026-12-29", "user://x.txt", 3, "page", "#8C3B2B")
	var proj: ShelfProjection = ShelfProjection.new("shelf:l37c", "L37C", "by_source", "sb_src_0", [
		ShelfItem.new(null, src, "sb_src_0", "page:1", "Volume 0", src.get_spine_color()),
	])
	var shelf: ShelfBlock = ShelfBlock.new()
	shelf.configure(proj, factory)
	var rest_pos: Vector3 = shelf.get_book_local_position(0)
	shelf.set_book_carried(0, true)
	shelf.set_book_carried(0, false)
	ok = _check(shelf.get_book_local_position(0).is_equal_approx(rest_pos), "set_book_carried(0, false) fora da árvore deve restaurar exatamente a posição de repouso.") and ok
	var shelf_src: String = FileAccess.get_file_as_string("res://scenes/shelf_block.gd")
	var apply_idx: int = shelf_src.find("func apply_search_highlight(")
	var apply_end: int = shelf_src.find("func set_highlighted(", apply_idx) if apply_idx >= 0 else -1
	var apply_body: String = shelf_src.substr(apply_idx, apply_end - apply_idx) if (apply_idx >= 0 and apply_end > apply_idx) else ""
	ok = _check(apply_body.contains("_kill_book_tween(entry)"), "apply_search_highlight() deveria chamar _kill_book_tween(entry).") and ok
	ok = _check(shelf_src.contains("BOOK_RETURN_SETTLE_SEC: float = 0.14"), "ShelfBlock deveria definir encaixe suave de 0.14s.") and ok
	shelf.free()
	ShelfBlock.reset_shared_spine_label_atlas()

	# 3. DeskRecentBooksStack hover +4 mm
	var stack: DeskRecentBooksStack = DeskRecentBooksStack.new()
	stack.set_material_factory(factory)
	stack._ready()
	stack.configure_recent_books([
		{"source_id": "rec_0", "title": "Recente 1", "book_key": "rec_0", "page_count": 40, "dominant_color": "#4A2B1D"},
	])
	var base_y: float = stack.get_book_local_center(0).y
	stack.set_hovered_book(0)
	var hovered_node: Node3D = stack._stack_entries[0]["node"] as Node3D
	ok = _check(absf((hovered_node.position.y - base_y) - DeskRecentBooksStack.HOVER_LIFT_Y) <= 0.0005, "Hover na pilha de recentes deveria elevar +4 mm.") and ok
	stack.set_hovered_book(-1)
	ok = _check(absf(hovered_node.position.y - base_y) <= 0.0005, "Sair do hover deveria restaurar altura base na pilha de recentes.") and ok
	stack.clear_stack()
	stack.free()

	# 4. ShelfWatcher micro-sobressalto ~3° ao ser flagrado
	var watcher: ShelfWatcher = ShelfWatcher.new()
	watcher.configure(1.0, 0.95, 0.42, 1.8)
	watcher.appear()
	var rot_before: float = watcher._head_pivot.rotation.z
	watcher.notify_spotted(false)
	var rot_after: float = watcher._head_pivot.rotation.z
	var delta_deg: float = rad_to_deg(absf(rot_after - rot_before))
	ok = _check(absf(delta_deg - ShelfWatcher.STARTLE_TILT_DEG) <= 0.1, "ShelfWatcher deveria sobressaltar ~3° ao ser flagrado (obtido %.2f°)." % delta_deg) and ok
	watcher.free()

	factory.clear_cache()
	ok = _check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before, "Vazamento de nós órfãos nos testes 3D/mesa.") and ok
	return ok


func test_ui_polish_settings_percent_error_dismiss_backdrop_and_confirmations() -> bool:
	var ok: bool = true
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var docs_dir: String = OS.get_system_dir(OS.SYSTEM_DIR_DOCUMENTS).strip_edges()

	# 1. SettingsPanel: % sensibilidade, 2 cliques em Restaurar padrões, backdrop
	var settings_panel: SettingsPanel = SettingsPanel.new()
	settings_panel._ready()
	var initial: UserSettings = UserSettings.new()
	initial.fov_deg = 71.0
	settings_panel.open_settings(initial)
	ok = _check(settings_panel._mouse_sens_value_label.text == "100%", "Sensibilidade padrão deveria exibir '100%%' (obtido '%s')." % settings_panel._mouse_sens_value_label.text) and ok
	settings_panel.set_mouse_sensitivity(0.0050)
	ok = _check(settings_panel._mouse_sens_value_label.text == "200%", "Dobro da sensibilidade deveria exibir '200%%' (obtido '%s')." % settings_panel._mouse_sens_value_label.text) and ok

	settings_panel._restore_button.pressed.emit()
	ok = _check(settings_panel._restore_button.text == Localization.t("ui.confirm_again"), "1º clique em Restaurar padrões deveria exibir ui.confirm_again.") and ok
	ok = _check(is_equal_approx(settings_panel.get_current_settings().fov_deg, 71.0), "1º clique em Restaurar padrões não deveria resetar ainda.") and ok
	settings_panel._restore_button.pressed.emit()
	ok = _check(is_equal_approx(settings_panel.get_current_settings().fov_deg, 62.0), "2º clique em Restaurar padrões deveria restaurar.") and ok
	settings_panel._restore_button.pressed.emit()
	settings_panel.close_settings()
	ok = _check(not settings_panel.visible and not settings_panel._restore_confirm_armed, "Fechar SettingsPanel deveria desarmar confirmação.") and ok

	settings_panel.open_settings(initial)
	settings_panel._on_backdrop_gui_input(_make_lmb_press())
	ok = _check(not settings_panel.visible, "Clique no backdrop deveria fechar SettingsPanel.") and ok
	settings_panel.free()

	# 2. LibraryManagerPanel: 2 cliques em Remover + reset ao fechar
	var snap: CatalogSnapshot = _build_fixture_snapshot_with_postits()
	var mgr: LibraryManagerPanel = LibraryManagerPanel.new()
	mgr._ready()
	var remove_count: Array[int] = [0]
	mgr.remove_source_requested.connect(func(_sid: String) -> void: remove_count[0] += 1)
	mgr.open_manager(snap)
	mgr._remove_button.pressed.emit()
	ok = _check(remove_count[0] == 0 and mgr._remove_button.text == Localization.t("ui.confirm_again"), "1º clique em Remover deveria pedir confirmação.") and ok
	mgr._remove_button.pressed.emit()
	ok = _check(remove_count[0] == 1, "2º clique em Remover deveria emitir remove_source_requested.") and ok
	mgr._remove_button.pressed.emit()
	mgr.close_manager()
	ok = _check(mgr._remove_confirm_armed_id.is_empty(), "Fechar LibraryManagerPanel deveria resetar confirmação armada.") and ok
	mgr.free()

	# 3. DeskHud: botão × no error_banner e omissão de Ctrl+K no Menger
	var hud: DeskHud = DeskHud.new()
	hud._ready()
	var dismiss_btn: Button = hud.get_error_dismiss_button()
	ok = _check(dismiss_btn != null and dismiss_btn.focus_mode == Control.FOCUS_NONE, "Botão × do error_banner deve existir com FOCUS_NONE.") and ok
	hud.show_error("Erro de teste")
	ok = _check(hud._error_banner.visible, "_error_banner deveria estar visível após show_error().") and ok
	dismiss_btn.pressed.emit()
	ok = _check(not hud._error_banner.visible, "Botão × deveria dispensar _error_banner.") and ok
	hud.set_menger_mode(true)
	ok = _check(not hud._key_guide_label.text.contains("Ctrl+K"), "No modo Menger, dica do HUD deveria omitir Ctrl+K ('%s')." % hud._key_guide_label.text) and ok
	hud.set_menger_mode(false)
	ok = _check(hud._key_guide_label.text.contains("Ctrl+K"), "Fora do modo Menger, dica do HUD deveria mostrar Ctrl+K.") and ok
	hud.free()

	# 4. PauseMenuPanel, HelpOverlay, CommandPalettePanel backdrops + HelpOverlay scroll
	var pause: PauseMenuPanel = PauseMenuPanel.new()
	pause._ready()
	pause.open_menu()
	pause._on_veil_gui_input(_make_lmb_press())
	ok = _check(not pause.visible, "Clique no backdrop deveria fechar PauseMenuPanel.") and ok
	pause.free()

	var help: HelpOverlay = HelpOverlay.new()
	help._ready()
	help.open_help()
	ok = _check(help._columns_scroll != null, "HelpOverlay deveria usar ScrollContainer.") and ok
	help._on_backdrop_gui_input(_make_lmb_press())
	ok = _check(not help.visible, "Clique no backdrop deveria fechar HelpOverlay.") and ok
	help.free()

	var palette: CommandPalettePanel = CommandPalettePanel.new()
	palette._ready()
	palette.open_palette(snap)
	palette._on_backdrop_gui_input(_make_lmb_press())
	ok = _check(not palette.visible, "Clique no backdrop deveria fechar CommandPalettePanel.") and ok
	palette.free()

	# 5. ImportDialogPanel FileDialog em OS.SYSTEM_DIR_DOCUMENTS
	var import_dlg: ImportDialogPanel = ImportDialogPanel.new()
	import_dlg._ready()
	if not docs_dir.is_empty():
		ok = _check(import_dlg._file_dialog.current_dir.to_lower().replace("\\", "/") == docs_dir.to_lower().replace("\\", "/"), "ImportDialogPanel FileDialog deveria iniciar em Documents.") and ok
	import_dlg.free()

	# 6. BookReaderPanel: FileDialog Documents, auto-save post-it sujo, Ctrl+S, 2 cliques em Rasgar
	var reader: BookReaderPanel = BookReaderPanel.new()
	reader._ready()
	if not docs_dir.is_empty():
		ok = _check(reader._export_dialog.current_dir.to_lower().replace("\\", "/") == docs_dir.to_lower().replace("\\", "/"), "BookReaderPanel FileDialog deveria iniciar em Documents.") and ok

	var edits: Array[Dictionary] = []
	var deletes: Array[String] = []
	reader.postit_edit_requested.connect(func(pid: String, note: String, tags: Array, color: String) -> void:
		edits.append({"id": pid, "note": note, "tags": tags, "color": color})
	)
	reader.postit_delete_requested.connect(func(pid: String) -> void:
		deletes.append(pid)
	)
	var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 4)
	reader.open_projection(shelves[0], snap, 0)
	reader._select_postit("postit_l37c_1")
	reader._note_input.text = "Editado e não salvo ainda"
	reader._select_postit("postit_l37c_2")
	ok = _check(edits.size() == 1 and str(edits[0]["id"]) == "postit_l37c_1" and str(edits[0]["note"]) == "Editado e não salvo ainda", "Trocar de post-it deveria auto-salvar nota suja.") and ok

	reader._note_input.text = "Salvo por Ctrl+S"
	reader._on_text_field_gui_input(_make_key_press(KEY_S, true), reader._note_input)
	ok = _check(edits.size() == 2 and str(edits[1]["note"]) == "Salvo por Ctrl+S", "Ctrl+S deveria salvar a nota do post-it.") and ok

	reader._note_input.text = "Salvo ao fechar"
	reader.close_reader()
	ok = _check(edits.size() == 3 and str(edits[2]["note"]) == "Salvo ao fechar", "Fechar leitor deveria auto-salvar nota suja.") and ok

	reader.open_projection(shelves[0], snap, 0)
	reader._select_postit("postit_l37c_1")
	reader._card_tear_button.pressed.emit()
	ok = _check(deletes.is_empty() and reader._card_tear_button.text == Localization.t("ui.confirm_again"), "1º clique em Rasgar post-it deveria pedir confirmação.") and ok
	reader._card_tear_button.pressed.emit()
	ok = _check(deletes.size() == 1 and deletes[0] == "postit_l37c_1", "2º clique em Rasgar post-it deveria emitir postit_delete_requested.") and ok
	reader.close_reader()
	reader._exit_tree()
	reader.free()

	ok = _check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before, "Vazamento de nós órfãos nos testes de UI.") and ok
	return ok


func test_menger_double_tap_r_anomaly_shader_lerp_accessibility_and_hd4000_budget() -> bool:
	_cleanup_tmp_files()
	var ok: bool = true
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	# Shader: u_pulse_anomalous presente e sem pow()
	var sponge_code: String = MengerSpongeRig.SPONGE_SHADER_CODE
	ok = _check(sponge_code.contains("uniform float u_pulse_anomalous"), "SPONGE_SHADER_CODE sem uniform u_pulse_anomalous.") and ok
	ok = _check(not sponge_code.contains("pow("), "SPONGE_SHADER_CODE não deve conter pow().") and ok

	# Lerp suave de anomalia
	var rig: MengerSpongeRig = MengerSpongeRig.new()
	rig._ready()
	rig.apply_sector_visual_state({
		"is_anchor": false,
		"anomaly_active": true,
		"anomaly": MengerExpeditionState.AnomalyType.ANOMALY_SLATE_INVERSION,
		"has_relic": false,
		"niche_anchor_index": -1,
		"skew_pillar_index": -1,
	})
	rig.tick_effects(0.05)
	var mid_slate: float = float(rig._sponge_material.get_shader_parameter("u_slate_inversion"))
	ok = _check(mid_slate > 0.05 and mid_slate < 0.95, "u_slate_inversion deveria fazer lerp suave (~0.15s), obtido %.3f." % mid_slate) and ok
	rig.tick_effects(0.20)
	var end_slate: float = float(rig._sponge_material.get_shader_parameter("u_slate_inversion"))
	ok = _check(is_equal_approx(end_slate, 1.0), "u_slate_inversion deveria convergir para 1.0 (obtido %.3f)." % end_slate) and ok
	rig.trigger_pulse_wave(Vector3.ZERO, 18.0, false, true)
	ok = _check(is_equal_approx(float(rig._sponge_material.get_shader_parameter("u_pulse_anomalous")), 1.0), "trigger_pulse_wave anômalo deveria setar u_pulse_anomalous=1.0.") and ok
	rig.free()

	var scene: LibraryVoidScene = _boot_scene_headless()
	ok = _check(scene.enter_menger_noclip("admin_debug"), "Falha ao entrar no Menger.") and ok

	# Sem relíquias: R sai imediatamente
	scene._return_to_desk()
	ok = _check(not scene.is_in_menger_noclip(), "R sem relíquias deveria sair do Menger imediatamente.") and ok

	# Com relíquia carregada: R exige duplo toque em 3.0s
	scene.enter_menger_noclip("admin_debug")
	scene._menger_expedition.carried_relic_ids.append("menger_slip_01")
	scene._return_to_desk()
	ok = _check(scene.is_in_menger_noclip() and scene._menger_abort_confirm_remaining > 0.0, "1º R com relíquias não deveria abandonar o Menger.") and ok
	ok = _check(scene._hud._toast_label.text.contains(Localization.t("menger.hint_abort_confirm")), "1º R com relíquias deveria exibir menger.hint_abort_confirm.") and ok
	scene._return_to_desk()
	ok = _check(not scene.is_in_menger_noclip(), "2º R dentro da janela deveria sair do Menger.") and ok

	# Acessibilidade visual + cooldown + direção do nicho
	scene.enter_menger_noclip("admin_debug")
	scene._menger_store.record_extraction(["menger_tool_tuning_fork"], 1, 1)
	scene._menger_expedition.pulse_cooldown_remaining = 1.4
	scene._menger_niche_hint_dir = Vector2i.RIGHT
	scene._menger_expedition.sector = Vector2i(1, 0)
	scene._menger_expedition._invalidate_sector_cache()
	scene._update_menger_hud_status()
	ok = _check(scene._hud._toast_label.text.contains("1.4s"), "HUD do Menger deveria mostrar cooldown numérico do [F]: '%s'." % scene._hud._toast_label.text) and ok
	if bool(scene._menger_expedition.evaluate_sector(scene._menger_expedition.sector).get("has_relic", false)):
		ok = _check(scene._hud._toast_label.text.contains("▶"), "HUD do Menger deveria exibir direção simbólica do nicho.") and ok
	scene._hud.trigger_reticle_acoustic_pulse(0.5)
	ok = _check(scene._hud.is_reticle_acoustic_pulse_active(), "trigger_reticle_acoustic_pulse deveria ativar indicação visual na retícula.") and ok
	scene.exit_menger_noclip()

	# Orçamento HD 4000
	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	ok = _check(warm_light != null and not warm_light.shadow_enabled, "WarmDeskLight deve manter shadow_enabled == false.") and ok
	ok = _check(_count_dynamic_lights(scene) == 1, "dynamic_light_count violado (%d)." % _count_dynamic_lights(scene)) and ok

	_dispose_scene_headless(scene)
	ok = _check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before, "Vazamento de nós órfãos após teardown.") and ok
	_cleanup_tmp_files()
	return ok
