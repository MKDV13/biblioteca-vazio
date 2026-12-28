class_name TestLote34ArchivalDread
extends RefCounted

const LOCALES: Array[String] = [
	"pt_br", "en", "es", "ru", "de", "fr", "it", "pl", "uk", "tr",
]

const DREAD_KEYS: Array[String] = [
	"dread.window_title.extra_volume",
	"dread.window_title.clock",
	"dread.window_title.cataloging",
	"dread.page_footnote.crossref",
	"dread.hud.real_clock_timestamp",
]


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_session_stages_are_cumulative_and_resettable", "callable": Callable(self, "test_session_stages_are_cumulative_and_resettable")},
		{"name": "test_persistent_and_window_mutation_cooldowns", "callable": Callable(self, "test_persistent_and_window_mutation_cooldowns")},
		{"name": "test_scheduler_reset_off_profile_and_event_catalog", "callable": Callable(self, "test_scheduler_reset_off_profile_and_event_catalog")},
		{"name": "test_off_camera_gate_dwell_and_shelf_transform", "callable": Callable(self, "test_off_camera_gate_dwell_and_shelf_transform")},
		{"name": "test_clock_window_title_and_false_save_text", "callable": Callable(self, "test_clock_window_title_and_false_save_text")},
		{"name": "test_page_dissonance_override_and_clean_render", "callable": Callable(self, "test_page_dissonance_override_and_clean_render")},
		{"name": "test_dread_translations_and_placeholders_in_all_locales", "callable": Callable(self, "test_dread_translations_and_placeholders_in_all_locales")},
	]


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	printerr("  [34] %s" % message)
	return false


func _extract_placeholders(text: String) -> Array[String]:
	var regex: RegEx = RegEx.new()
	regex.compile("\\{[a-zA-Z0-9_]+\\}")
	var found: Array[String] = []
	for match_result: RegExMatch in regex.search_all(text):
		var token: String = match_result.get_string()
		if not found.has(token):
			found.append(token)
	found.sort()
	return found


func _expected_placeholders_for_key(key: String) -> Array[String]:
	match key:
		"dread.window_title.extra_volume":
			return ["{base_title}", "{count}"]
		"dread.window_title.clock":
			return ["{base_title}", "{time}"]
		"dread.window_title.cataloging":
			return ["{base_title}"]
		"dread.page_footnote.crossref":
			return ["{title}"]
		"dread.hud.real_clock_timestamp":
			return ["{time}"]
	return []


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


func test_session_stages_are_cumulative_and_resettable() -> bool:
	var ok: bool = true
	ok = _check(
		ArchivalDreadState.evaluate_session_stage(0.0, 0, 0)
		== ArchivalDreadState.SessionStage.STAGE_0_ORDINARY,
		"tempo inicial deveria permanecer no estágio 0."
	) and ok
	ok = _check(
		ArchivalDreadState.evaluate_session_stage(
			ArchivalDreadState.STAGE_1_TIME_SEC, 0, 0
		) == ArchivalDreadState.SessionStage.STAGE_1_SUBTLE_DRIFT,
		"limiar por tempo do estágio 1 divergente."
	) and ok
	ok = _check(
		ArchivalDreadState.evaluate_session_stage(
			ArchivalDreadState.STAGE_1_BOOKS_MIN_TIME_SEC,
			ArchivalDreadState.STAGE_1_BOOKS_COUNT,
			0
		) == ArchivalDreadState.SessionStage.STAGE_1_SUBTLE_DRIFT,
		"combinação de livros do estágio 1 não foi reconhecida."
	) and ok
	ok = _check(
		ArchivalDreadState.evaluate_session_stage(
			ArchivalDreadState.STAGE_2_TIME_SEC, 0, 0
		) == ArchivalDreadState.SessionStage.STAGE_2_ARCHIVAL_DOUBT,
		"limiar por tempo do estágio 2 divergente."
	) and ok
	ok = _check(
		ArchivalDreadState.evaluate_session_stage(
			ArchivalDreadState.STAGE_2_BOOKS_MIN_TIME_SEC,
			ArchivalDreadState.STAGE_2_BOOKS_COUNT,
			0
		) == ArchivalDreadState.SessionStage.STAGE_2_ARCHIVAL_DOUBT,
		"combinação de livros do estágio 2 não foi reconhecida."
	) and ok
	ok = _check(
		ArchivalDreadState.evaluate_session_stage(
			ArchivalDreadState.STAGE_2_APOCRYPHA_MIN_TIME_SEC,
			0,
			ArchivalDreadState.STAGE_2_APOCRYPHA_COUNT
		) == ArchivalDreadState.SessionStage.STAGE_2_ARCHIVAL_DOUBT,
		"combinação de apócrifos do estágio 2 não foi reconhecida."
	) and ok
	ok = _check(
		ArchivalDreadState.evaluate_session_stage(ArchivalDreadState.STAGE_3_TIME_SEC, 0, 0)
		== ArchivalDreadState.SessionStage.STAGE_3_CATALOGED_READER,
		"limiar por tempo do estágio 3 divergente."
	) and ok
	ok = _check(
		ArchivalDreadState.evaluate_session_stage(
			ArchivalDreadState.STAGE_3_BOOKS_MIN_TIME_SEC,
			ArchivalDreadState.STAGE_3_BOOKS_COUNT,
			0
		) == ArchivalDreadState.SessionStage.STAGE_3_CATALOGED_READER,
		"combinação de livros do estágio 3 não foi reconhecida."
	) and ok

	var state: ArchivalDreadState = ArchivalDreadState.new()
	state.advance_session(ArchivalDreadState.STAGE_1_TIME_SEC)
	state.record_book_opened("volume-a", "Volume A", false, 120.0)
	ok = _check(
		state.get_stage() == ArchivalDreadState.SessionStage.STAGE_1_SUBTLE_DRIFT
		and is_equal_approx(state.get_session_elapsed_sec(), ArchivalDreadState.STAGE_1_TIME_SEC),
		"o estágio deveria ser monotônico apesar de registro com horário anterior."
	) and ok
	state.reset_session()
	ok = _check(
		state.get_stage() == ArchivalDreadState.SessionStage.STAGE_0_ORDINARY
		and is_equal_approx(state.get_session_elapsed_sec(), 0.0)
		and state.get_books_opened_count() == 0
		and state.get_apocrypha_opened_count() == 0
		and state.get_session_book_history().is_empty(),
		"reset_session() não limpou estágio e histórico."
	) and ok
	return ok


func test_persistent_and_window_mutation_cooldowns() -> bool:
	var ok: bool = true
	ok = _check(
		ArchivalDreadState.MAX_ACTIVE_PERSISTENT_MUTATIONS == 2,
		"o teto de mutações persistentes deveria ser 2."
	) and ok

	var state: ArchivalDreadState = ArchivalDreadState.new()
	state.advance_session(ArchivalDreadState.STAGE_2_TIME_SEC)
	var variant: int = state.begin_window_title_anomaly(1.0)
	ok = _check(
		variant == 0
		and state.is_window_title_anomaly_active()
		and not state.can_trigger_window_title_anomaly()
		and is_equal_approx(
			state.get_window_title_cooldown_remaining(),
			ArchivalDreadState.WINDOW_TITLE_COOLDOWN_SEC
				+ ArchivalDreadState.WINDOW_TITLE_HOLD_MIN_SEC
		),
		"hold mínimo ou cooldown do título não foi aplicado."
	) and ok
	state.end_window_title_anomaly()
	state.advance_session(
		ArchivalDreadState.WINDOW_TITLE_COOLDOWN_SEC
		+ ArchivalDreadState.WINDOW_TITLE_HOLD_MIN_SEC
		- 1.0
	)
	ok = _check(
		not state.can_trigger_window_title_anomaly()
		and is_equal_approx(state.get_window_title_cooldown_remaining(), 1.0),
		"cooldown do título terminou antes do prazo."
	) and ok
	state.advance_session(1.0)
	ok = _check(
		state.can_trigger_window_title_anomaly(),
		"cooldown do título não terminou no prazo."
	) and ok

	var mutation_state: ArchivalDreadState = ArchivalDreadState.new()
	mutation_state.advance_session(ArchivalDreadState.STAGE_3_TIME_SEC)
	var desk_mutation: String = ArchivalDreadState.MUTATION_DESK_STACK_ZERO_ALIGN
	var shelf_mutation: String = ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT
	ok = _check(
		mutation_state.activate_mutation(desk_mutation)
		and mutation_state.has_active_mutation(desk_mutation)
		and not mutation_state.can_activate_mutation(shelf_mutation),
		"ativação persistente ou cooldown inicial da mesa inválido."
	) and ok
	mutation_state.advance_session(
		ArchivalDreadState.PERSISTENT_MUTATION_COOLDOWN_SEC - 0.5
	)
	ok = _check(
		not mutation_state.can_activate_mutation(shelf_mutation)
		and is_equal_approx(mutation_state.get_mutation_cooldown_remaining(), 0.5),
		"cooldown de mutação persistente terminou antes do prazo."
	) and ok
	mutation_state.advance_session(0.5)
	ok = _check(
		mutation_state.activate_mutation(shelf_mutation)
		and mutation_state.get_active_mutation_count()
			== ArchivalDreadState.MAX_ACTIVE_PERSISTENT_MUTATIONS
		and not mutation_state.can_activate_mutation("unsupported_mutation"),
		"o teto de mutações ativas não foi respeitado."
	) and ok
	ok = _check(
		mutation_state.clear_mutation(desk_mutation)
		and mutation_state.clear_mutation(shelf_mutation)
		and mutation_state.get_active_mutation_count() == 0,
		"limpeza explícita das mutações falhou."
	) and ok
	return ok


func test_scheduler_reset_off_profile_and_event_catalog() -> bool:
	var ok: bool = true
	ok = _check(
		PsychologicalEventCatalog.get_all_events().size() == 72,
		"o catálogo psicológico deveria continuar contendo 72 eventos."
	) and ok

	var scheduler: AtmosphereScheduler = AtmosphereScheduler.new()
	scheduler.set_tension(0.72)
	scheduler.step_dread(ArchivalDreadState.STAGE_2_TIME_SEC)
	var dread: ArchivalDreadState = scheduler.get_dread_state()
	var mutation: String = ArchivalDreadState.MUTATION_SHELF_RING_MISALIGNMENT
	dread.activate_mutation(mutation)
	dread.begin_window_title_anomaly(ArchivalDreadState.WINDOW_TITLE_HOLD_MIN_SEC)
	ok = _check(
		scheduler.get_dread_stage() == ArchivalDreadState.SessionStage.STAGE_2_ARCHIVAL_DOUBT
		and is_equal_approx(scheduler.get_tension(), 0.72)
		and dread.has_active_mutation(mutation)
		and dread.is_window_title_anomaly_active(),
		"integração do estado dread alterou tensão ou não ativou efeitos."
	) and ok
	scheduler.reset_pacing_state()
	ok = _check(
		scheduler.get_dread_stage() == ArchivalDreadState.SessionStage.STAGE_0_ORDINARY
		and is_equal_approx(scheduler.get_tension(), 0.0)
		and dread.get_active_mutation_count() == 0
		and not dread.is_window_title_anomaly_active(),
		"reset_pacing_state() não limpou o estado integrado."
	) and ok

	var off_scheduler: AtmosphereScheduler = AtmosphereScheduler.new()
	off_scheduler.step_dread(ArchivalDreadState.STAGE_2_TIME_SEC)
	var off_dread: ArchivalDreadState = off_scheduler.get_dread_state()
	off_dread.activate_mutation(mutation)
	off_dread.begin_window_title_anomaly(ArchivalDreadState.WINDOW_TITLE_HOLD_MIN_SEC)
	off_scheduler.set_profile(AtmosphereScheduler.PROFILE_OFF)
	ok = _check(
		not off_scheduler.is_dread_enabled()
		and off_dread.get_active_mutation_count() == 0
		and not off_dread.is_window_title_anomaly_active(),
		"PROFILE_OFF não encerrou os efeitos persistentes e temporários."
	) and ok

	var disabled_scheduler: AtmosphereScheduler = AtmosphereScheduler.new()
	disabled_scheduler.step_dread(ArchivalDreadState.STAGE_2_TIME_SEC)
	var disabled_dread: ArchivalDreadState = disabled_scheduler.get_dread_state()
	disabled_dread.activate_mutation(mutation)
	disabled_dread.begin_window_title_anomaly(ArchivalDreadState.WINDOW_TITLE_HOLD_MIN_SEC)
	disabled_scheduler.set_enabled(false)
	ok = _check(
		not disabled_scheduler.is_dread_enabled()
		and disabled_dread.get_active_mutation_count() == 0
		and not disabled_dread.is_window_title_anomaly_active(),
		"desativação do scheduler não encerrou os efeitos dread."
	) and ok
	return ok


func test_off_camera_gate_dwell_and_shelf_transform() -> bool:
	var ok: bool = true
	var cam_pos: Vector3 = Vector3.ZERO
	var cam_forward: Vector3 = Vector3(0.0, 0.0, -1.0)
	ok = _check(
		not ArchivalDreadState.is_target_safely_off_camera(
			cam_pos, cam_forward, Vector3(0.0, 0.0, -5.0)
		)
		and not ArchivalDreadState.is_target_safely_off_camera(
			cam_pos, cam_forward, Vector3(0.0, 0.0, -0.2)
		),
		"gate aceitou alvo à frente ou mais próximo que min_distance."
	) and ok
	ok = _check(
		ArchivalDreadState.is_target_safely_off_camera(
			cam_pos, cam_forward, Vector3(0.0, 0.0, 5.0)
		)
		and ArchivalDreadState.is_target_safely_off_camera(
			cam_pos, cam_forward, Vector3(5.0, 0.0, 0.0)
		),
		"gate rejeitou alvo atrás ou fora do cone visual."
	) and ok

	var dwell: ArchivalDreadState = ArchivalDreadState.new()
	dwell.update_off_camera_dwell("target", true, 0.5)
	dwell.update_off_camera_dwell("target", true, 0.5)
	ok = _check(
		not dwell.is_off_camera_dwell_ready("target")
		and is_equal_approx(dwell.update_off_camera_dwell("target", true, 0.49), 1.49),
		"dwell contínuo ficou pronto antes de 1,5 s."
	) and ok
	dwell.update_off_camera_dwell("target", false, 0.01)
	ok = _check(
		not dwell.is_off_camera_dwell_ready("target")
		and is_equal_approx(dwell.update_off_camera_dwell("target", true, 1.49), 1.49),
		"dwell não reiniciou quando o alvo voltou à câmera."
	) and ok
	dwell.update_off_camera_dwell("target", true, 0.01)
	ok = _check(
		dwell.is_off_camera_dwell_ready("target", ArchivalDreadState.OFF_CAMERA_DWELL_SEC),
		"dwell não ficou pronto ao alcançar 1,5 s."
	) and ok
	dwell.reset_off_camera_dwell("target")
	ok = _check(
		not dwell.is_off_camera_dwell_ready("target"),
		"reset do dwell deixou progresso residual."
	) and ok

	var canonical: Transform3D = Transform3D(
		Basis(Vector3.UP, deg_to_rad(13.0)),
		Vector3(3.0, 0.0, 4.0)
	)
	var canonical_before: Transform3D = canonical
	var ordinary_xf: Transform3D = ArchivalDreadState.compute_shelf_misalignment_transform(
		canonical, 2.25, false, 1.9
	)
	var delta_basis: Basis = ordinary_xf.basis * canonical.basis.inverse()
	var applied_deg: float = absf(rad_to_deg(delta_basis.get_euler().y))
	ok = _check(
		is_equal_approx(applied_deg, 2.25)
		and ordinary_xf.origin.is_equal_approx(canonical.origin)
		and canonical.is_equal_approx(canonical_before),
		"rotação não ficou contida ou o transform canônico foi alterado."
	) and ok

	var twin_xf: Transform3D = ArchivalDreadState.compute_shelf_misalignment_transform(
		canonical, -8.0, true, 1.9
	)
	var twin_delta_basis: Basis = twin_xf.basis * canonical.basis.inverse()
	var twin_applied_deg: float = absf(rad_to_deg(twin_delta_basis.get_euler().y))
	var expected_clearance: float = (1.9 * 0.5) * sin(deg_to_rad(2.5)) + 0.015
	var actual_clearance: float = twin_xf.origin.distance_to(canonical.origin)
	ok = _check(
		is_equal_approx(twin_applied_deg, ArchivalDreadState.SHELF_MISALIGNMENT_MAX_DEG)
		and is_equal_approx(actual_clearance, expected_clearance)
		and canonical.is_equal_approx(canonical_before),
		"clamp angular ou clearance costas com costas divergente."
	) and ok
	return ok


func test_clock_window_title_and_false_save_text() -> bool:
	var ok: bool = true
	Localization.set_locale("pt_br")
	ok = _check(
		ArchivalDreadState.format_real_clock_timestamp({"hour": 23, "minute": 59}, 2)
		== "00:01"
		and ArchivalDreadState.format_real_clock_timestamp({"hour": 0, "minute": 0}, 0)
		== "00:00",
		"formatação do relógio não tratou wrap de 24 horas."
	) and ok
	ok = _check(
		ArchivalDreadState.format_real_clock_timestamp({}) == "00:00"
		and ArchivalDreadState.format_real_clock_timestamp(
			{"hour": "invalid", "minute": []}
		) == "00:00",
		"dicionário vazio ou inválido não retornou fallback seguro."
	) and ok

	var time_dict: Dictionary = {"hour": 7, "minute": 8}
	var extra: Dictionary = ArchivalDreadState.build_window_title_anomaly(
		"Arquivo", 4, ArchivalDreadState.SessionStage.STAGE_2_ARCHIVAL_DOUBT, time_dict, 0
	)
	var clock: Dictionary = ArchivalDreadState.build_window_title_anomaly(
		"Arquivo", 4, ArchivalDreadState.SessionStage.STAGE_2_ARCHIVAL_DOUBT, time_dict, 1
	)
	var cataloging: Dictionary = ArchivalDreadState.build_window_title_anomaly(
		"Arquivo", 4, ArchivalDreadState.SessionStage.STAGE_3_CATALOGED_READER, time_dict, 2
	)
	ok = _check(
		bool(extra.get("active", false))
		and str(extra.get("i18n_key", "")) == ArchivalDreadState.I18N_KEY_WINDOW_TITLE_EXTRA_VOLUME
		and str(extra.get("title", "")).contains("5")
		and bool(clock.get("active", false))
		and str(clock.get("i18n_key", "")) == ArchivalDreadState.I18N_KEY_WINDOW_TITLE_CLOCK
		and str(clock.get("title", "")).contains("07:08")
		and bool(cataloging.get("active", false))
		and str(cataloging.get("i18n_key", "")) == ArchivalDreadState.I18N_KEY_WINDOW_TITLE_CATALOGING,
		"variantes de título para estágio 2/3 divergentes."
	) and ok
	var ordinary: Dictionary = ArchivalDreadState.build_window_title_anomaly(
		"Arquivo", 4, ArchivalDreadState.SessionStage.STAGE_1_SUBTLE_DRIFT, time_dict, 0
	)
	ok = _check(
		not bool(ordinary.get("active", true))
		and str(ordinary.get("title", "")) == "Arquivo",
		"variante de título apareceu antes do estágio 2."
	) and ok

	var ordinary_timestamp: String = ArchivalDreadState.resolve_false_save_timestamp_text(
		ArchivalDreadState.SessionStage.STAGE_0_ORDINARY, time_dict
	)
	var subtle_timestamp: String = ArchivalDreadState.resolve_false_save_timestamp_text(
		ArchivalDreadState.SessionStage.STAGE_1_SUBTLE_DRIFT, time_dict
	)
	var doubt_timestamp: String = ArchivalDreadState.resolve_false_save_timestamp_text(
		ArchivalDreadState.SessionStage.STAGE_2_ARCHIVAL_DOUBT, {"hour": 23, "minute": 59}
	)
	ok = _check(
		ordinary_timestamp.is_empty()
		and subtle_timestamp.contains("07:08")
		and doubt_timestamp.contains("00:01"),
		"timestamp de salvamento falso divergiu por estágio."
	) and ok
	Localization.set_locale("pt_br")
	return ok


func test_page_dissonance_override_and_clean_render() -> bool:
	var ok: bool = true
	var ordinary: ArchivalDreadState = ArchivalDreadState.new()
	ordinary.record_book_opened("apoc-a", "Apocrypha A", true)
	ordinary.record_book_opened("apoc-a", "Apocrypha A", true)
	ok = _check(
		not bool(ordinary.resolve_page_dissonance_footnote("apoc-a", true).get("active", false)),
		"nota de dissonância ativou no estágio 0."
	) and ok

	var subtle: ArchivalDreadState = ArchivalDreadState.new()
	subtle.advance_session(ArchivalDreadState.STAGE_1_TIME_SEC)
	subtle.record_book_opened("apoc-b", "Apocrypha B", true)
	subtle.record_book_opened("apoc-b", "Apocrypha B", true)
	ok = _check(
		not bool(subtle.resolve_page_dissonance_footnote("apoc-b", true).get("active", false)),
		"nota de dissonância ativou no estágio 1."
	) and ok

	var state: ArchivalDreadState = ArchivalDreadState.new()
	state.advance_session(ArchivalDreadState.STAGE_2_TIME_SEC)
	state.record_book_opened("reference", "Volume de Referência", false)
	state.record_book_opened("apoc-c", "Apocrypha C", true)
	ok = _check(
		not bool(state.resolve_page_dissonance_footnote("apoc-c", true).get("active", false)),
		"nota ativou na primeira abertura do apócrifo."
	) and ok
	state.record_book_opened("apoc-c", "Apocrypha C", true)
	var footnote: Dictionary = state.resolve_page_dissonance_footnote("apoc-c", true)
	ok = _check(
		bool(footnote.get("active", false))
		and str(footnote.get("referenced_book_id", "")) == "reference"
		and str(footnote.get("referenced_title", "")) == "Volume de Referência"
		and str(footnote.get("i18n_key", "")) == ArchivalDreadState.I18N_KEY_PAGE_FOOTNOTE_CROSSREF,
		"segunda abertura não apontou ao último livro distinto consultado."
	) and ok
	state.record_book_opened("apoc-c", "Apocrypha C", true)
	ok = _check(
		not bool(state.resolve_page_dissonance_footnote("apoc-c", true).get("active", false)),
		"nota repetiu em reabertura posterior do mesmo livro."
	) and ok

	var no_reference: ArchivalDreadState = ArchivalDreadState.new()
	no_reference.advance_session(ArchivalDreadState.STAGE_2_TIME_SEC)
	no_reference.record_book_opened("apoc-d", "Apocrypha D", true)
	no_reference.record_book_opened("apoc-d", "Apocrypha D", true)
	ok = _check(
		not bool(no_reference.resolve_page_dissonance_footnote("apoc-d", true).get("active", false)),
		"nota ativou sem outro livro distinto no histórico."
	) and ok

	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_dissonance_footnote_override("  Referência: Volume A  ")
	ok = _check(
		not rig.is_inside_tree()
		and rig.get_dissonance_footnote_override() == "Referência: Volume A",
		"override do DeskBookRig não foi armazenado sem whitespace."
	) and ok
	rig.clear_dissonance_footnote_override()
	ok = _check(
		rig.get_dissonance_footnote_override().is_empty() and not rig.is_inside_tree(),
		"override não foi limpo ou o rig entrou inesperadamente na SceneTree."
	) and ok
	rig.free()

	var book: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_ledger_02")
	if book.is_empty():
		printerr("  [34] livro apócrifo para renderização não encontrado.")
		return false
	var book_before: Dictionary = book.duplicate(true)
	var render_context: Dictionary = ApocryphaPageRenderer.build_render_context(book)
	render_context["dissonance_footnote"] = "Referência cruzada: Volume de Referência"
	render_context["dissonance_footnote_page_number"] = 1
	var rendered: Image = ApocryphaPageRenderer.render_single_page_image(
		book, 0, "right", 384, 512, render_context
	)
	ok = _check(
		rendered != null and not rendered.is_empty() and book == book_before,
		"renderização com footnote não produziu imagem limpa ou alterou dados do catálogo."
	) and ok
	return ok


func test_dread_translations_and_placeholders_in_all_locales() -> bool:
	var ok: bool = true
	var params: Dictionary = {
		"base_title": "Archive",
		"count": 6,
		"time": "12:34",
		"title": "Volume A",
	}
	Localization.clear_cache()
	for locale: String in LOCALES:
		var locale_table: Dictionary = _load_json_dict(Localization.get_locale_file_path(locale))
		if locale_table.is_empty():
			printerr("  [34/%s] arquivo de tradução ausente, inválido ou vazio." % locale)
			ok = false
			continue
		Localization.set_locale(locale)
		var loaded_table: Dictionary = Localization._tables.get(locale, {}) as Dictionary
		for key: String in DREAD_KEYS:
			if not locale_table.has(key):
				printerr("  [34/%s] chave ausente: %s." % [locale, key])
				ok = false
				continue
			var raw_value: Variant = locale_table[key]
			if not (raw_value is String) or str(raw_value).strip_edges().is_empty():
				printerr("  [34/%s] valor não é uma string não vazia: %s." % [locale, key])
				ok = false
				continue
			var translation: String = raw_value as String
			var expected: Array[String] = _expected_placeholders_for_key(key)
			if _extract_placeholders(translation) != expected:
				printerr(
					"  [34/%s] placeholders divergentes em %s: %s."
					% [locale, key, str(_extract_placeholders(translation))]
				)
				ok = false
			if not loaded_table.has(key):
				printerr("  [34/%s] Localization não carregou a chave %s." % [locale, key])
				ok = false
				continue
			var fallback_marker: String = "FALLBACK::%s" % key
			var resolved: String = ArchivalDreadState.resolve_dread_text(
				key, fallback_marker, params
			)
			if resolved == fallback_marker or resolved == key or resolved.contains("{"):
				printerr(
					"  [34/%s] resolve_dread_text não resolveu a tradução %s: '%s'."
					% [locale, key, resolved]
				)
				ok = false

	Localization.clear_cache()
	Localization.set_locale("pt_br")
	return ok
