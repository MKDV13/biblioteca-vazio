class_name TestLote38bFinalCraft
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote38b_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote38b_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote38b_apocrypha.json"
const TMP_MENGER_PATH: String = "user://tmp_test_lote38b_menger.json"
const TMP_STATS_PATH: String = "user://tmp_test_lote38b_stats.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_clock_tick_freeze_and_spatial_audio", "callable": Callable(self, "test_clock_tick_freeze_and_spatial_audio")},
		{"name": "test_chronophobia_clock_freeze_and_tick_distance_modal_gates", "callable": Callable(self, "test_chronophobia_clock_freeze_and_tick_distance_modal_gates")},
		{"name": "test_lamp_filament_thermal_inertia_and_immediate_zero", "callable": Callable(self, "test_lamp_filament_thermal_inertia_and_immediate_zero")},
		{"name": "test_reader_progress_bar_fade_foley_and_hd4000_budget", "callable": Callable(self, "test_reader_progress_bar_fade_foley_and_hd4000_budget")},
	]


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	printerr("  [38B] %s" % message)
	return false


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	for suffix: String in ["", CatalogRepository.TEMP_SUFFIX, CatalogRepository.BACKUP_SUFFIX, ".prev"]:
		var target: String = fs_path + suffix
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)


func _cleanup_temp_files() -> void:
	for path: String in [TMP_SETTINGS_PATH, TMP_READING_PATH, TMP_APOCRYPHA_PATH, TMP_MENGER_PATH, TMP_STATS_PATH]:
		_remove_file(path)


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (
		node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D
	) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _decode_pcm16(stream: AudioStreamWAV) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	if stream == null:
		return result
	var data: PackedByteArray = stream.data
	var sample_count: int = data.size() / 2
	result.resize(sample_count)
	for i: int in range(sample_count):
		result[i] = float(data.decode_s16(i * 2)) / 32768.0
	return result


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(
		TMP_SETTINGS_PATH,
		TMP_READING_PATH,
		false,
		TMP_APOCRYPHA_PATH
	)
	scene._menger_store_path = TMP_MENGER_PATH
	scene.configure_stats_store_path(TMP_STATS_PATH)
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


func _build_fixture_snapshot() -> CatalogSnapshot:
	var src_multi: SourceRecord = SourceRecord.new(
		"src_l38b_multi",
		"Ensaios de Relojoaria",
		"pdf_doc",
		2026,
		"2026-12-29",
		"user://inexistente_l38b_multi.pdf",
		3,
		"page",
		"#5C3E24",
		"Corpo base multi-página."
	)
	var src_single: SourceRecord = SourceRecord.new(
		"src_l38b_single",
		"Folha Única",
		"text",
		2026,
		"2026-12-29",
		"user://inexistente_l38b_single.txt",
		1,
		"page",
		"#2C4B5E",
		"Texto de uma única página."
	)
	var anchors: Array[AnchorRecord] = [
		AnchorRecord.new("anc_l38b_1", src_multi.id, "page:1", "Folha 1", "2026-12-29", "Página 1.", ["lote38b"], {}),
		AnchorRecord.new("anc_l38b_2", src_multi.id, "page:2", "Folha 2", "2026-12-29", "Página 2.", ["lote38b"], {}),
		AnchorRecord.new("anc_l38b_3", src_multi.id, "page:3", "Folha 3", "2026-12-29", "Página 3.", ["lote38b"], {}),
		AnchorRecord.new("anc_l38b_s1", src_single.id, "page:1", "Única", "2026-12-29", "Única.", ["lote38b"], {}),
	]
	return CatalogSnapshot.new("1.0.0", "l38b_fixture", "2026-12-29T00:00:00Z", [src_multi, src_single], anchors)


func test_clock_tick_freeze_and_spatial_audio() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ok: bool = true

	var rig: DeskClockRig = DeskClockRig.new()
	rig.ensure_initialized()
	rig.sync_system_time()

	var ticks: Array[int] = []
	rig.second_ticked.connect(func(sec: int) -> void:
		ticks.append(sec)
	)

	# Força mudança de segundo para validar emissão única
	rig._last_unix_second -= 1
	rig._process(0.016)
	ok = _check(ticks.size() == 1, "second_ticked deveria disparar 1x ao mudar _last_unix_second (obtido %d)." % ticks.size()) and ok
	rig._process(0.016)
	ok = _check(ticks.size() == 1, "second_ticked não deveria repetir no mesmo segundo.") and ok

	# Congelamento sem override manual pausa avanço e ressincroniza ao descongelar
	rig.set_time_frozen(true)
	ok = _check(rig.is_time_frozen() and not rig._manual_time_override, "set_time_frozen(true) deveria congelar sem alterar _manual_time_override.") and ok
	rig._last_unix_second -= 2
	rig._process(0.016)
	ok = _check(ticks.size() == 1, "second_ticked não deveria disparar enquanto congelado.") and ok
	rig.set_time_frozen(false)
	ok = _check(
		not rig.is_time_frozen()
		and not rig._manual_time_override
		and rig._last_unix_second == int(Time.get_unix_time_from_system()),
		"set_time_frozen(false) deveria ressincronizar via sync_system_time()."
	) and ok

	# Congelamento preserva _manual_time_override quando ativo
	rig.set_clock_time(4, 15, 30)
	rig.set_time_frozen(true)
	rig.set_time_frozen(false)
	var displayed: Dictionary = rig.get_displayed_time()
	ok = _check(
		rig._manual_time_override
		and int(displayed["hour"]) == 4
		and int(displayed["minute"]) == 15
		and int(displayed["second"]) == 30,
		"set_time_frozen() não deveria sobrescrever override manual do relógio."
	) and ok
	rig.free()

	# Áudio procedural tic/tac + player 3D dedicado sem consumir slots do pool
	var audio: VoidAudioPlayer = VoidAudioPlayer.new()
	audio._ready()
	audio.flush_prewarm_sync()

	ok = _check(
		audio.get_3d_pool_size() == VoidAudioPlayer.SFX_3D_POOL_SIZE,
		"Pool 3D não deveria ser alterado pelo tique-taque do relógio."
	) and ok
	ok = _check(
		audio._clock_tick_streams.is_empty(),
		"Streams tic/tac deveriam ser sintetizados sob demanda (não no prewarm)."
	) and ok

	var p3d: AudioStreamPlayer3D = audio._clock_tick_player_3d
	ok = _check(
		p3d != null
		and p3d.attenuation_model == AudioStreamPlayer3D.ATTENUATION_INVERSE_SQUARE_DISTANCE
		and is_equal_approx(p3d.unit_size, 0.55)
		and is_equal_approx(p3d.max_distance, 3.2),
		"Configuração espacial de _clock_tick_player_3d divergente."
	) and ok

	var tic_a: AudioStreamWAV = audio.get_clock_tick_stream(true)
	var tic_b: AudioStreamWAV = audio.get_clock_tick_stream(true)
	var tac: AudioStreamWAV = audio.get_clock_tick_stream(false)
	ok = _check(tic_a != null and tic_a == tic_b, "get_clock_tick_stream(true) deveria retornar stream cacheado.") and ok
	ok = _check(tac != null and tic_a != tac and tic_a.data != tac.data, "Streams tic e tac deveriam ser distintos.") and ok

	for pair: Array in [["tic", tic_a], ["tac", tac]]:
		var stream: AudioStreamWAV = pair[1] as AudioStreamWAV
		var pcm: PackedFloat32Array = _decode_pcm16(stream)
		var peak: float = 0.0
		var sum_val: float = 0.0
		for v: float in pcm:
			peak = maxf(peak, absf(v))
			sum_val += v
		var dc: float = absf(sum_val / float(maxi(pcm.size(), 1)))
		var first_edge: float = absf(pcm[0]) if not pcm.is_empty() else 1.0
		var last_edge: float = absf(pcm[pcm.size() - 1]) if not pcm.is_empty() else 1.0
		ok = _check(
			stream != null
			and stream.format == AudioStreamWAV.FORMAT_16_BITS
			and stream.mix_rate == VoidAudioPlayer.MIX_RATE
			and not stream.stereo
			and pcm.size() >= 700
			and pcm.size() <= 850
			and peak > 0.05
			and peak <= 0.65
			and dc < 0.02
			and first_edge <= 0.02
			and last_edge <= 0.02,
			"Cue '%s' violou invariantes PCM (len=%d, peak=%.4f, dc=%.5f, edges=%.4f/%.4f)." % [
				str(pair[0]), pcm.size(), peak, dc, first_edge, last_edge
			]
		) and ok

	# play_clock_tick_3d não consome slots do pool e respeita volume/mute
	var cursor_before: int = audio._sfx_3d_cursor
	var expected_db: float = audio.get_effective_channel_volume_db(VoidAudioPlayer.AMBIENT_VOLUME_DB - 3.5)
	audio.play_clock_tick_3d(Vector3(0.65, 0.82, -0.21), true)
	ok = _check(
		audio._sfx_3d_cursor == cursor_before
		and p3d.stream == tic_a
		and absf(p3d.volume_db - expected_db) < 0.05,
		"play_clock_tick_3d deveria usar player dedicado sem consumir pool 3D."
	) and ok

	audio.set_master_volume(0.0)
	ok = _check(
		p3d.volume_db <= VoidAudioPlayer.SILENT_MASTER_VOLUME_DB + 0.01,
		"_clock_tick_player_3d deveria silenciar quando master_volume == 0.0."
	) and ok
	audio.set_master_volume(VoidAudioPlayer.DEFAULT_MASTER_VOLUME)
	p3d.stream = null
	audio.set_muted(true)
	audio.play_clock_tick_3d(Vector3(0.65, 0.82, -0.21), false)
	ok = _check(p3d.stream == null, "play_clock_tick_3d não deveria atribuir stream quando muted == true.") and ok

	audio._exit_tree()
	audio.free()
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_clock_tick_freeze_and_spatial_audio deixou nós órfãos."
	) and ok
	return ok


func test_chronophobia_clock_freeze_and_tick_distance_modal_gates() -> bool:
	_cleanup_temp_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var audio: VoidAudioPlayer = scene._audio_player
	var clock: DeskClockRig = scene.get_desk_clock_rig()
	var p3d: AudioStreamPlayer3D = audio._clock_tick_player_3d if audio != null else null
	ok = _check(clock != null and p3d != null, "DeskClockRig ou _clock_tick_player_3d ausente na cena.") and ok

	if clock != null and p3d != null:
		# Perto da mesa (<= 3.5 m): tic em segundo par, tac em ímpar
		p3d.stream = null
		scene._on_desk_clock_second_ticked(2)
		ok = _check(p3d.stream == audio.get_clock_tick_stream(true), "Tick par próximo à mesa deveria tocar 'tic'.") and ok
		scene._on_desk_clock_second_ticked(3)
		ok = _check(p3d.stream == audio.get_clock_tick_stream(false), "Tick ímpar próximo à mesa deveria tocar 'tac'.") and ok

		# Longe da mesa (> 3.5 m): silencioso
		var saved_player_pos: Vector3 = scene._player_body.position
		scene._player_body.position = Vector3(12.0, 0.0, 12.0)
		p3d.stream = null
		scene._on_desk_clock_second_ticked(4)
		ok = _check(p3d.stream == null, "Tique-taque deveria silenciar quando câmera > 3.5 m do relógio.") and ok
		scene._player_body.position = saved_player_pos

		# Modal aberto: silencioso
		scene._settings_panel.visible = true
		p3d.stream = null
		scene._on_desk_clock_second_ticked(6)
		ok = _check(p3d.stream == null, "Tique-taque deveria silenciar com modal aberto.") and ok
		scene._settings_panel.visible = false

		# Menger noclip: silencioso
		scene._in_menger_noclip = true
		p3d.stream = null
		scene._on_desk_clock_second_ticked(8)
		ok = _check(p3d.stream == null, "Tique-taque deveria silenciar em Menger noclip.") and ok
		scene._in_menger_noclip = false

		# Cronofobia manual via _psych_dust_time_scale = 0.0
		scene._psych_dust_time_scale = 0.0
		scene._psych_dust_scale_target = 0.0
		scene._psych_dust_scale_remaining = 2.0
		scene._step_psychological_transients(0.1)
		ok = _check(clock.is_time_frozen(), "Cronofobia (_psych_dust_time_scale=0.0) deveria congelar o relógio.") and ok

		scene._reset_psychological_transients()
		ok = _check(not clock.is_time_frozen(), "_reset_psychological_transients() deveria descongelar o relógio.") and ok

		# Cronofobia via evento real chrono_dust_freeze
		ok = _check(scene.trigger_psychological_event_by_id("chrono_dust_freeze"), "Falha ao disparar chrono_dust_freeze.") and ok
		scene._step_psychological_transients(0.05)
		ok = _check(clock.is_time_frozen(), "chrono_dust_freeze deveria congelar DeskClockRig.") and ok
		for _i: int in range(100):
			scene._step_psychological_transients(0.1)
		ok = _check(not clock.is_time_frozen(), "DeskClockRig deveria retomar após fim de chrono_dust_freeze.") and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_chronophobia_clock_freeze_and_tick_distance_modal_gates deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_lamp_filament_thermal_inertia_and_immediate_zero() -> bool:
	_cleanup_temp_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var visual: Dictionary = scene.get_lamp_visual_parts()
	var inner_mat: StandardMaterial3D = visual.get("shade_inner_material", null) as StandardMaterial3D
	var outer_mat: StandardMaterial3D = visual.get("shade_outer_material", null) as StandardMaterial3D
	ok = _check(inner_mat != null and outer_mat != null and scene._bulb_material != null, "Materiais do abajur ausentes.") and ok

	# Boot headless inicia quente em 1.0
	ok = _check(
		is_equal_approx(scene._lamp_switch_factor, 1.0)
		and is_equal_approx(scene.get_lamp_filament_heat(), 1.0),
		"Boot headless deveria iniciar com _lamp_switch_factor == 1.0 e filament_heat == 1.0."
	) and ok

	# Desligar com transição térmica habilitada
	scene._lamp_allow_headless_transition = true
	scene.set_lamp_on(false, false, false)
	for _i: int in range(12):
		scene._update_lamp_switch_transition(0.01) # 0.12 s

	ok = _check(
		scene._lamp_switch_factor <= 0.01,
		"Após 0.12 s desligando, _lamp_switch_factor deveria estar fechado (obtido %.3f)." % scene._lamp_switch_factor
	) and ok
	ok = _check(
		scene.get_lamp_filament_heat() > 0.75,
		"Após 0.12 s desligando, filamento deveria ainda estar quente (obtido %.3f)." % scene.get_lamp_filament_heat()
	) and ok
	var ember_col: Color = scene._bulb_material.albedo_color
	ok = _check(
		ember_col.r > ember_col.g and ember_col.g > ember_col.b,
		"Lâmpada em resfriamento deveria apresentar tom âmbar/brasa (cor=%s)." % str(ember_col)
	) and ok

	# Avança até esfriar totalmente (~0.85 s total)
	for _i: int in range(80):
		scene._update_lamp_switch_transition(0.01) # +0.80 s = 0.92 s
	ok = _check(
		is_equal_approx(scene.get_lamp_filament_heat(), 0.0)
		and is_equal_approx(scene._desk_light.light_energy, 0.0)
		and is_equal_approx(inner_mat.emission_energy_multiplier, 0.0)
		and is_equal_approx(outer_mat.emission_energy_multiplier, 0.0),
		"Após resfriamento completo, energia e emissões deveriam estar zeradas (heat=%.3f, energy=%.3f)." % [
			scene.get_lamp_filament_heat(),
			scene._desk_light.light_energy,
		]
	) and ok

	# Religar com rampa rápida (~0.22 s)
	scene.set_lamp_on(true, false, false)
	for _i: int in range(12):
		scene._update_lamp_switch_transition(0.01) # 0.12 s
	ok = _check(
		is_equal_approx(scene._lamp_switch_factor, 1.0)
		and scene.get_lamp_filament_heat() > 0.45
		and scene.get_lamp_filament_heat() < 0.75,
		"Ao religar (0.12 s), filamento deveria estar aquecendo progressivamente (heat=%.3f)." % scene.get_lamp_filament_heat()
	) and ok
	for _i: int in range(20):
		scene._update_lamp_switch_transition(0.01)
	ok = _check(
		is_equal_approx(scene.get_lamp_filament_heat(), 1.0),
		"Filamento deveria atingir 1.0 após rampa de religar."
	) and ok

	# Desligamento imediato zera tudo na hora (contrato TestLote31b)
	scene.set_lamp_on(false, false, true)
	ok = _check(
		is_equal_approx(scene._lamp_switch_factor, 0.0)
		and is_equal_approx(scene.get_lamp_filament_heat(), 0.0)
		and is_equal_approx(scene._desk_light.light_energy, 0.0)
		and is_equal_approx(inner_mat.emission_energy_multiplier, 0.0)
		and is_equal_approx(outer_mat.emission_energy_multiplier, 0.0),
		"set_lamp_on(false, false, true) deveria zerar switch, filamento, luz e emissões imediatamente."
	) and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_lamp_filament_thermal_inertia_and_immediate_zero deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_reader_progress_bar_fade_foley_and_hd4000_budget() -> bool:
	_cleanup_temp_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ok: bool = true

	var snap: CatalogSnapshot = _build_fixture_snapshot()
	var shelves: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 4)
	var multi_proj: ShelfProjection = null
	var single_proj: ShelfProjection = null
	for proj: ShelfProjection in shelves:
		if proj.items.size() == 3:
			multi_proj = proj
		elif proj.items.size() == 1:
			single_proj = proj
	ok = _check(multi_proj != null and single_proj != null, "Fixture deveria gerar projeções de 3 páginas e 1 página.") and ok

	# BookReaderPanel isolado: progresso 2 px, temas, foco, clean note, fade/alpha
	var reader: BookReaderPanel = BookReaderPanel.new()
	reader._ready()
	ok = _check(
		reader._progress_track != null
		and reader._progress_fill != null
		and is_equal_approx(reader._progress_track.custom_minimum_size.y, 2.0)
		and reader._progress_track.mouse_filter == Control.MOUSE_FILTER_IGNORE
		and reader._progress_fill.mouse_filter == Control.MOUSE_FILTER_IGNORE,
		"Barra de progresso 2 px não configurada corretamente."
	) and ok

	reader.open_projection(multi_proj, snap, 0)
	ok = _check(
		reader._open_tween == null
		and is_equal_approx(reader.modulate.a, 1.0)
		and reader._progress_track.visible
		and absf(reader.get_reading_progress_ratio() - (1.0 / 3.0)) < 0.001,
		"Abertura em headless não deveria criar tween e progresso inicial deveria ser 1/3."
	) and ok

	reader._select_item(1)
	ok = _check(absf(reader.get_reading_progress_ratio() - (2.0 / 3.0)) < 0.001, "Progresso na página 2/3 divergiu.") and ok
	reader._select_item(2)
	ok = _check(absf(reader.get_reading_progress_ratio() - 1.0) < 0.001, "Progresso na página 3/3 deveria ser 1.0.") and ok

	# Permanece visível no Modo Foco (F)
	reader._set_focus_mode(true)
	ok = _check(reader.is_focus_mode() and reader._progress_track.visible, "Fio de progresso deveria permanecer visível no Modo Foco.") and ok
	reader._set_focus_mode(false)

	# Estilizado nos 3 temas
	var theme_colors: Array[Color] = []
	for tid: String in BookReaderPanel.THEME_IDS:
		reader.set_reading_theme(tid)
		theme_colors.append(reader._progress_fill.color)
	ok = _check(
		theme_colors.size() == 3
		and theme_colors[0] != theme_colors[1]
		and theme_colors[1] != theme_colors[2],
		"Cores do fio de progresso deveriam variar nos 3 temas."
	) and ok

	# Obra de 1 página: oculta
	reader.open_projection(single_proj, snap, 0)
	ok = _check(
		not reader._progress_track.visible and is_equal_approx(reader.get_reading_progress_ratio(), 0.0),
		"Fio de progresso deveria ocultar em obras de 1 página."
	) and ok

	# Modo nota limpa: oculta
	reader.open_ephemeral_note("Carta", "Corpo da carta.")
	ok = _check(
		not reader._progress_track.visible and is_equal_approx(reader.get_reading_progress_ratio(), 0.0),
		"Fio de progresso deveria ocultar em _clean_note_mode."
	) and ok

	# close_reader() restaura modulate.a == 1.0
	reader.modulate.a = 0.25
	reader.close_reader()
	ok = _check(
		not reader.visible and is_equal_approx(reader.modulate.a, 1.0),
		"close_reader() deveria restaurar modulate.a == 1.0."
	) and ok
	reader._exit_tree()
	reader.free()

	# Foley de virada de página no Leitor 2D integrado à LibraryVoidScene
	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = snap
	var audio: VoidAudioPlayer = scene._audio_player
	var fwd_stream: AudioStreamWAV = audio.get_page_turn_stream(1)
	var back_stream: AudioStreamWAV = audio.get_page_turn_stream(-1)

	# Abertura direta (como de estante): carga inicial não dispara foley
	var cursor_0: int = audio._sfx_2d_cursor
	scene._last_reader_page_index = -1
	scene._reader_panel.open_projection(multi_proj, snap, 0)
	ok = _check(
		audio._sfx_2d_cursor == cursor_0,
		"Carga inicial no Leitor 2D não deveria disparar foley de página."
	) and ok

	# Avançar página dispara foley forward
	scene._reader_panel._select_item(1)
	var fwd_slot: int = posmod(audio._sfx_2d_cursor - 1, audio.get_2d_pool_size())
	ok = _check(
		audio._sfx_2d_cursor == cursor_0 + 1
		and audio._sfx_2d_pool[fwd_slot].stream == fwd_stream,
		"Avançar página no Leitor 2D deveria disparar play_page_turn_foley(1)."
	) and ok

	# Voltar página dispara foley backward
	scene._reader_panel._select_item(0)
	var back_slot: int = posmod(audio._sfx_2d_cursor - 1, audio.get_2d_pool_size())
	ok = _check(
		audio._sfx_2d_cursor == cursor_0 + 2
		and audio._sfx_2d_pool[back_slot].stream == back_stream,
		"Voltar página no Leitor 2D deveria disparar play_page_turn_foley(-1)."
	) and ok

	scene._reader_panel.close_reader()

	# Reabertura em outro índice (simulando abertura pela mesa) também não dispara na carga inicial
	var cursor_reopen: int = audio._sfx_2d_cursor
	scene._last_reader_page_index = -1
	scene._reader_panel.open_projection(multi_proj, snap, 2)
	ok = _check(
		audio._sfx_2d_cursor == cursor_reopen,
		"Reabertura do Leitor 2D não deveria disparar foley na carga inicial."
	) and ok
	scene._reader_panel.close_reader()

	# Orçamento HD 4000 intacto
	var shadow_snap: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	var caster_count: int = int(shadow_snap.get("count", 0))
	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	ok = _check(
		caster_count <= DeskShadowConfig.MAX_SMALL_DESK_CASTERS
		and warm_light != null
		and not warm_light.shadow_enabled
		and _count_dynamic_lights(scene) == 1,
		"Orçamento HD 4000 violado (casters=%d, lights=%d)." % [caster_count, _count_dynamic_lights(scene)]
	) and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_reader_progress_bar_fade_foley_and_hd4000_budget deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok
