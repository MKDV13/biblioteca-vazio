class_name TestLote38aDeskClock
extends RefCounted

const LOCALES: Array[String] = [
	"de", "en", "es", "fr", "it", "pl", "pt_br", "ru", "tr", "uk",
]
const CLOCK_KEYS: Array[String] = [
	"status.hint_clock_open",
	"status.hint_clock_close",
	"clock.scroll.title",
	"clock.scroll.time_line",
	"clock.scroll.docs_line",
	"clock.scroll.activity_line",
	"clock.scroll.menger_line",
]
const TMP_SETTINGS_PATH: String = "user://tmp_test_lote38a_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote38a_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote38a_apocrypha.json"
const TMP_MENGER_PATH: String = "user://tmp_test_lote38a_menger.json"
const TMP_STATS_PATH: String = "user://tmp_test_lote38a_stats.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_library_stats_store_counters_duration_roundtrip_and_bak_recovery", "callable": Callable(self, "test_library_stats_store_counters_duration_roundtrip_and_bak_recovery")},
		{"name": "test_desk_clock_rig_hands_scroll_toggle_and_label3d_hd4000", "callable": Callable(self, "test_desk_clock_rig_hands_scroll_toggle_and_label3d_hd4000")},
		{"name": "test_desk_clock_i18n_parity_and_live_locale_switch", "callable": Callable(self, "test_desk_clock_i18n_parity_and_live_locale_switch")},
		{"name": "test_desk_clock_keepout_shadows_tuning_fork_audio_and_hd4000_budget", "callable": Callable(self, "test_desk_clock_keepout_shadows_tuning_fork_audio_and_hd4000_budget")},
	]


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	printerr("  [38A] %s" % message)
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
	var count: int = 1 if (
		node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D
	) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _estimate_wrapped_height(
	raw_text: String,
	usable_w: float,
	font_size: int,
	line_spacing: float,
	px_size: float
) -> float:
	var width_px: float = usable_w / maxf(px_size, 0.00001)
	var chars_per_line: float = maxf(floorf(width_px / (float(font_size) * 0.56)) - 1.0, 8.0)
	var est_lines: int = 0
	for raw_line: String in raw_text.split("\n"):
		if raw_line.is_empty():
			est_lines += 1
			continue
		var line_len: int = 0
		var line_rows: int = 1
		for word: String in raw_line.split(" ", false):
			var wlen: int = word.length()
			if line_len == 0:
				line_len = wlen
			elif float(line_len + 1 + wlen) <= chars_per_line:
				line_len += 1 + wlen
			else:
				line_rows += 1
				line_len = wlen
		est_lines += line_rows
	est_lines = maxi(est_lines, 1)
	return float(est_lines) * (float(font_size) * 1.28 + line_spacing) * px_size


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


func test_library_stats_store_counters_duration_roundtrip_and_bak_recovery() -> bool:
	_cleanup_temp_files()
	var ok: bool = true

	var store: LibraryStatsStore = LibraryStatsStore.new()
	ok = _check(
		LibraryStatsStore.format_duration(0.0) == "00h 00m"
		and LibraryStatsStore.format_duration(840.0) == "00h 14m"
		and LibraryStatsStore.format_duration(45720.0) == "12h 42m"
		and LibraryStatsStore.format_duration(-12.0) == "00h 00m"
		and LibraryStatsStore.format_duration(NAN) == "00h 00m",
		"format_duration() retornou valor inesperado."
	) and ok

	store.record_session_start("2026-04-12")
	store.add_playtime(45720.0)
	store.add_playtime(-10.0)
	store.add_playtime(INF)
	store.record_document_opened("book_a")
	store.record_document_opened("book_a")
	store.record_document_opened("apoc:menger")
	store.record_document_opened("   ")
	store.record_page_turned(3)
	store.record_page_turned(0)
	store.record_postit_created(2)
	ok = _check(
		store.first_opened_date == "2026-04-12"
		and store.sessions_count == 1
		and is_equal_approx(store.total_playtime_seconds, 45720.0)
		and store.documents_opened_total == 3
		and store.get_unique_documents_count() == 2
		and store.pages_turned_total == 3
		and store.postits_created_total == 2
		and store.is_dirty(),
		"contadores em memória de LibraryStatsStore divergiram."
	) and ok

	ok = _check(store.save_to_path(TMP_STATS_PATH) and not store.is_dirty(), "save_to_path() inicial falhou.") and ok

	var loaded: LibraryStatsStore = LibraryStatsStore.new()
	ok = _check(
		loaded.load_from_path(TMP_STATS_PATH)
		and loaded.first_opened_date == "2026-04-12"
		and loaded.sessions_count == 1
		and is_equal_approx(loaded.total_playtime_seconds, 45720.0)
		and loaded.documents_opened_total == 3
		and loaded.get_unique_documents_count() == 2
		and loaded.pages_turned_total == 3
		and loaded.postits_created_total == 2
		and not loaded.is_dirty(),
		"roundtrip save/load de LibraryStatsStore divergiu."
	) and ok

	# Segunda gravação gera .bak preservando o estado anterior
	loaded.record_page_turned(5)
	ok = _check(loaded.save_to_path(TMP_STATS_PATH), "segunda gravação falhou.") and ok
	var bak_path: String = TMP_STATS_PATH + CatalogRepository.BACKUP_SUFFIX
	ok = _check(FileAccess.file_exists(bak_path), "arquivo .bak não foi criado após segunda gravação.") and ok

	# Corrompe o arquivo primário e confirma recuperação automática via .bak
	var bad_file: FileAccess = FileAccess.open(TMP_STATS_PATH, FileAccess.WRITE)
	if bad_file != null:
		bad_file.store_string("{corrupted-json")
		bad_file.close()
	var recovered: LibraryStatsStore = LibraryStatsStore.new()
	ok = _check(
		recovered.load_from_path(TMP_STATS_PATH)
		and recovered.first_opened_date == "2026-04-12"
		and recovered.pages_turned_total == 3,
		"recuperação automática via .bak falhou (err='%s', pages=%d)." % [
			recovered.last_error,
			recovered.pages_turned_total,
		]
	) and ok

	_cleanup_temp_files()
	return ok


func test_desk_clock_rig_hands_scroll_toggle_and_label3d_hd4000() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ok: bool = true

	var rig: DeskClockRig = DeskClockRig.new()
	rig.ensure_initialized()

	rig.set_clock_time(3, 0, 0)
	ok = _check(
		absf(rig.get_hour_hand_pivot().rotation.z - (-PI * 0.5)) < 0.001
		and absf(rig.get_minute_hand_pivot().rotation.z) < 0.001
		and absf(rig.get_second_hand_pivot().rotation.z) < 0.001,
		"ponteiros em 03:00:00 divergiram."
	) and ok

	rig.set_clock_time(6, 30, 45)
	var expected_sec: float = -TAU * (45.0 / 60.0)
	var expected_min: float = -TAU * ((30.0 + 45.0 / 60.0) / 60.0)
	var expected_hr: float = -TAU * ((6.0 + 30.0 / 60.0 + 45.0 / 3600.0) / 12.0)
	ok = _check(
		absf(rig.get_second_hand_pivot().rotation.z - expected_sec) < 0.001
		and absf(rig.get_minute_hand_pivot().rotation.z - expected_min) < 0.001
		and absf(rig.get_hour_hand_pivot().rotation.z - expected_hr) < 0.001,
		"ponteiros em 06:30:45 divergiram."
	) and ok

	var lbl: Label3D = rig.get_stats_label()
	ok = _check(
		lbl != null
		and lbl.shaded
		and lbl.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		and not lbl.double_sided
		and lbl.alpha_cut == Label3D.ALPHA_CUT_DISABLED
		and lbl.outline_size == 0
		and lbl.font != null
		and not lbl.visible,
		"propriedades iniciais do Label3D do pergaminho inválidas."
	) and ok

	# Confirma cast_shadow OFF em todos os MeshInstance3D do rig
	var stack: Array[Node] = [rig]
	while not stack.is_empty():
		var cur: Node = stack.pop_back() as Node
		if cur is GeometryInstance3D:
			var gi: GeometryInstance3D = cur as GeometryInstance3D
			ok = _check(
				gi.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF,
				"cast_shadow deveria ser OFF em '%s'." % gi.name
			) and ok
		for child: Node in cur.get_children():
			stack.append(child)

	# Alternar fora da SceneTree sem !is_inside_tree()
	ok = _check(
		rig.toggle_scroll(true)
		and rig.is_scroll_open()
		and is_equal_approx(rig.get_scroll_progress(), 1.0)
		and lbl.visible,
		"abrir pergaminho fora da árvore falhou."
	) and ok

	ok = _check(
		not rig.toggle_scroll(true)
		and not rig.is_scroll_open()
		and is_equal_approx(rig.get_scroll_progress(), 0.0)
		and not lbl.visible,
		"recolher pergaminho fora da árvore falhou."
	) and ok

	rig.free()
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"DeskClockRig deixou nós órfãos após free()."
	) and ok
	return ok


func test_desk_clock_i18n_parity_and_live_locale_switch() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var ok: bool = true

	var base_dict: Dictionary = _load_json_dict(Localization.get_locale_file_path("pt_br"))
	for loc: String in LOCALES:
		var dict: Dictionary = _load_json_dict(Localization.get_locale_file_path(loc))
		for key: String in CLOCK_KEYS:
			ok = _check(
				dict.has(key) and not str(dict.get(key, "")).strip_edges().is_empty(),
				"[%s] chave '%s' ausente ou vazia." % [loc, key]
			) and ok
			var base_ph: Array[String] = _extract_placeholders(str(base_dict.get(key, "")))
			var loc_ph: Array[String] = _extract_placeholders(str(dict.get(key, "")))
			ok = _check(
				base_ph == loc_ph,
				"[%s] placeholders divergentes em '%s': %s != %s" % [loc, key, str(loc_ph), str(base_ph)]
			) and ok
			if loc == "ru" or loc == "uk":
				ok = _check(
					_contains_cyrillic(str(dict.get(key, ""))),
					"[%s] chave '%s' deveria conter cirílico." % [loc, key]
				) and ok

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var clock: DeskClockRig = scene.get_desk_clock_rig()
	ok = _check(clock != null, "DeskClockRig não foi criado na cena.") and ok
	if clock != null:
		scene.get_stats_store().add_playtime(45720.0)
		scene.get_stats_store().record_document_opened("book_a")
		scene.get_stats_store().record_page_turned(12)
		scene.get_stats_store().record_postit_created(4)
		scene.toggle_desk_clock_scroll(false)
		var lbl: Label3D = clock.get_stats_label()

		var pt_text: String = lbl.text
		Localization.set_locale("en")
		scene.refresh_localization()
		var en_text: String = lbl.text
		Localization.set_locale("ru")
		scene.refresh_localization()
		var ru_text: String = lbl.text
		ok = _check(
			pt_text != en_text
			and en_text != ru_text
			and _contains_cyrillic(ru_text)
			and pt_text.contains("12h 42m"),
			"troca ao vivo pt_br -> en -> ru não atualizou texto do pergaminho."
		) and ok

		var usable_w: float = DeskClockRig.SCROLL_OPEN_LENGTH - 2.0 * DeskClockRig.SCROLL_MARGIN_X
		var usable_h: float = DeskClockRig.SCROLL_HEIGHT - 2.0 * DeskClockRig.SCROLL_MARGIN_Y
		for loc: String in LOCALES:
			Localization.set_locale(loc)
			scene.refresh_localization()
			var est_h: float = _estimate_wrapped_height(
				lbl.text,
				usable_w,
				lbl.font_size,
				lbl.line_spacing,
				lbl.pixel_size
			)
			var world_w: float = lbl.width * lbl.pixel_size
			ok = _check(
				absf(world_w - usable_w) < 0.002
				and est_h <= usable_h + 0.001
				and lbl.text.contains(Localization.t("clock.scroll.title")),
				"overflow no Label3D do pergaminho em '%s' (world_w=%.4f/%.4f, est_h=%.4f/%.4f, px=%.5f)." % [
					loc, world_w, usable_w, est_h, usable_h, lbl.pixel_size
				]
			) and ok

	Localization.set_locale("pt_br")
	scene.refresh_localization()
	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_desk_clock_i18n_parity_and_live_locale_switch deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_desk_clock_keepout_shadows_tuning_fork_audio_and_hd4000_budget() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	# 1. Prewarm headless pulou os 3 buffers PCM do diapasão
	var audio: VoidAudioPlayer = scene._audio_player
	ok = _check(
		audio != null
		and not audio._menger_sfx_cache.has("pulse_clean")
		and not audio._menger_sfx_cache.has("pulse_tuning_fork")
		and not audio._menger_sfx_cache.has("pulse_anomalous"),
		"prewarm headless deveria pular os 3 buffers PCM do diapasão."
	) and ok

	# 2. Keepout bloqueia post-it sobre o relógio
	scene.set_postit_pad_position("yellow", LibraryVoidScene.DESK_CLOCK_POS_XZ)
	var yellow_pos: Vector2 = scene.get_postit_pad_positions().get("yellow", Vector2.ZERO) as Vector2
	var min_clear: float = LibraryVoidScene.DESK_CLOCK_KEEPOUT_RADIUS + LibraryVoidScene.POSTIT_PAD_RADIUS - 0.002
	ok = _check(
		yellow_pos.distance_to(LibraryVoidScene.DESK_CLOCK_POS_XZ) >= min_clear,
		"keepout não impediu post-it sobre o relógio (dist=%.4f < %.4f)." % [
			yellow_pos.distance_to(LibraryVoidScene.DESK_CLOCK_POS_XZ),
			min_clear,
		]
	) and ok

	# 3. Todas as relíquias desbloqueadas respeitam limite de 20 casters
	scene._menger_store.claim_pedestal_letter()
	scene._menger_store.record_extraction([
		MengerRelicCatalog.ID_SLIP_01,
		MengerRelicCatalog.ID_SLIP_02,
		MengerRelicCatalog.ID_SLIP_03,
		MengerRelicCatalog.ID_SLIP_04,
		MengerRelicCatalog.ID_SLIP_05,
		MengerRelicCatalog.ID_AMBER_LOUPE,
		MengerRelicCatalog.ID_CODEX,
	], 6, 12)
	scene._refresh_menger_desk_relics_visuals()
	var snap: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	var caster_count: int = int(snap.get("count", 0))
	ok = _check(
		caster_count > 0 and caster_count <= DeskShadowConfig.MAX_SMALL_DESK_CASTERS,
		"u_small_caster_count fora do limite com todas as relíquias: %d (max %d)." % [
			caster_count,
			DeskShadowConfig.MAX_SMALL_DESK_CASTERS,
		]
	) and ok

	# 4. Clique no Diapasão na mesa usa novo timbre limpo (_synthesize_tuning_fork_pcm(false, true))
	scene._interact_menger_desk_relic(MengerRelicCatalog.ID_TUNING_FORK)
	var fork_stream: AudioStreamWAV = audio.get_last_desk_tuning_fork_stream()
	var expected_fork: AudioStreamWAV = audio.get_menger_cue_stream("pulse_tuning_fork")
	var fork_pcm: PackedFloat32Array = _decode_pcm16(fork_stream)
	var fork_peak: float = 0.0
	for v: float in fork_pcm:
		fork_peak = maxf(fork_peak, absf(v))
	ok = _check(
		fork_stream != null
		and fork_stream == expected_fork
		and fork_pcm.size() >= int(2.2 * float(VoidAudioPlayer.MIX_RATE))
		and fork_peak > 0.35
		and fork_peak < 0.95,
		"clique no diapasão da mesa não usou o stream limpo esperado (len=%d, peak=%.4f)." % [
			fork_pcm.size(),
			fork_peak,
		]
	) and ok

	# 5. Cue cacheado de mola/papel do pergaminho
	var scroll_open_a: AudioStreamWAV = audio.get_clock_scroll_stream(true)
	var scroll_open_b: AudioStreamWAV = audio.get_clock_scroll_stream(true)
	var scroll_close: AudioStreamWAV = audio.get_clock_scroll_stream(false)
	for entry: Array in [["open", scroll_open_a], ["close", scroll_close]]:
		var stream: AudioStreamWAV = entry[1] as AudioStreamWAV
		var buf: PackedFloat32Array = _decode_pcm16(stream)
		var peak: float = 0.0
		var sum_val: float = 0.0
		for v: float in buf:
			peak = maxf(peak, absf(v))
			sum_val += v
		var dc: float = absf(sum_val / float(maxi(buf.size(), 1)))
		ok = _check(
			stream != null and buf.size() > 1000 and peak > 0.05 and peak < 0.95 and dc < 0.02,
			"cue do pergaminho '%s' falhou invariantes PCM (len=%d, peak=%.4f, dc=%.5f)." % [
				str(entry[0]), buf.size(), peak, dc
			]
		) and ok
	ok = _check(scroll_open_a == scroll_open_b, "get_clock_scroll_stream(true) deveria retornar stream cacheado.") and ok

	# 6. Orçamento HD 4000
	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	ok = _check(
		warm_light != null
		and not warm_light.shadow_enabled
		and _count_dynamic_lights(scene) == 1,
		"orçamento de luz/sombra HD 4000 violado."
	) and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_desk_clock_keepout_shadows_tuning_fork_audio_and_hd4000_budget deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok
