class_name TestLote35MengerExpedition
extends RefCounted

const LOCALES: Array[String] = [
	"pt_br", "en", "es", "ru", "de", "fr", "it", "pl", "uk", "tr",
]
const TEMP_STORE_PATH: String = "user://tmp_test_lote35_expedition.json"
const TEMP_SCHEMA_PATH: String = "user://tmp_test_lote35_schema.json"
const TEMP_CORRUPT_PATH: String = "user://tmp_test_lote35_corrupt.json"
const TEMP_SCENE_SETTINGS_PATH: String = "user://tmp_test_lote35_scene_settings.cfg"
const TEMP_SCENE_READING_PATH: String = "user://tmp_test_lote35_scene_reading.json"
const TEMP_SCENE_APOCRYPHA_PATH: String = "user://tmp_test_lote35_scene_apocrypha.json"
const TEMP_SCENE_MENGER_PATH: String = "user://tmp_test_lote35_scene_menger.json"
const RELIC_IDS: Array[String] = [
	MengerRelicCatalog.ID_SLIP_01,
	MengerRelicCatalog.ID_SLIP_02,
	MengerRelicCatalog.ID_SLIP_03,
	MengerRelicCatalog.ID_SLIP_04,
	MengerRelicCatalog.ID_SLIP_05,
	MengerRelicCatalog.ID_TUNING_FORK,
	MengerRelicCatalog.ID_AMBER_LOUPE,
	MengerRelicCatalog.ID_CODEX,
]


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_menger_math_sector_deltas_niches_and_pillar_indices", "callable": Callable(self, "test_menger_math_sector_deltas_niches_and_pillar_indices")},
		{"name": "test_relic_catalog_readable_definitions_and_apocrypha_count", "callable": Callable(self, "test_relic_catalog_readable_definitions_and_apocrypha_count")},
		{"name": "test_expedition_store_atomic_roundtrip_and_validation", "callable": Callable(self, "test_expedition_store_atomic_roundtrip_and_validation")},
		{"name": "test_expedition_state_transitions_collection_and_pulse", "callable": Callable(self, "test_expedition_state_transitions_collection_and_pulse")},
		{"name": "test_menger_audio_cues_cache_mode_and_teardown", "callable": Callable(self, "test_menger_audio_cues_cache_mode_and_teardown")},
		{"name": "test_menger_rig_budget_note_targeting_and_beacon_ray", "callable": Callable(self, "test_menger_rig_budget_note_targeting_and_beacon_ray")},
		{"name": "test_scene_menger_note_visibility_and_ephemeral_reader", "callable": Callable(self, "test_scene_menger_note_visibility_and_ephemeral_reader")},
		{"name": "test_scene_menger_boundary_pulse_collection_and_extraction", "callable": Callable(self, "test_scene_menger_boundary_pulse_collection_and_extraction")},
		{"name": "test_unified_desk_item_contact_shadows", "callable": Callable(self, "test_unified_desk_item_contact_shadows")},
		{"name": "test_menger_i18n_key_parity_and_placeholders", "callable": Callable(self, "test_menger_i18n_key_parity_and_placeholders")},
		{"name": "test_release_readiness_version_pck_paths_and_pulse_guard", "callable": Callable(self, "test_release_readiness_version_pck_paths_and_pulse_guard")},
		{"name": "test_lote36b_desk_shadow_gpu_opt_and_settings_toggle", "callable": Callable(self, "test_lote36b_desk_shadow_gpu_opt_and_settings_toggle")},
	]


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	printerr("  [35A] %s" % message)
	return false


func _remove_file(path: String) -> void:
	var absolute_path: String = ProjectSettings.globalize_path(path)
	for suffix: String in ["", CatalogRepository.TEMP_SUFFIX, CatalogRepository.BACKUP_SUFFIX]:
		var target: String = absolute_path + suffix
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)


func _remove_scene_test_files() -> void:
	for path: String in [
		TEMP_SCENE_SETTINGS_PATH,
		TEMP_SCENE_READING_PATH,
		TEMP_SCENE_APOCRYPHA_PATH,
		TEMP_SCENE_MENGER_PATH,
		LibraryVoidScene.MENGER_PEDESTAL_NOTE_TEMP_PATH,
	]:
		_remove_file(path)


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(
		TEMP_SCENE_SETTINGS_PATH,
		TEMP_SCENE_READING_PATH,
		false,
		TEMP_SCENE_APOCRYPHA_PATH
	)
	scene._menger_store_path = TEMP_SCENE_MENGER_PATH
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


func _count_collision_shapes(node: Node) -> int:
	var count: int = 1 if node is CollisionShape3D else 0
	for child: Node in node.get_children():
		count += _count_collision_shapes(child)
	return count


func _check_shadows_off(node: Node) -> bool:
	if node is GeometryInstance3D:
		if (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return false
	for child: Node in node.get_children():
		if not _check_shadows_off(child):
			return false
	return true


func _write_text(path: String, text: String) -> bool:
	var file: FileAccess = FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		printerr("  [35A] Não foi possível criar arquivo temporário: %s." % path)
		return false
	file.store_string(text)
	file.close()
	return true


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
	for match_result: RegExMatch in regex.search_all(text):
		var placeholder: String = match_result.get_string()
		if not found.has(placeholder):
			found.append(placeholder)
	found.sort()
	return found


func test_menger_math_sector_deltas_niches_and_pillar_indices() -> bool:
	var ok: bool = true
	var spawn: Vector3 = MengerSpongeMath.get_spawn_position()
	var normal: Dictionary = MengerSpongeMath.resolve_walk_step_with_sector_delta(
		spawn,
		spawn + Vector3(2.0, 0.0, -3.0)
	)
	ok = _check(
		(normal["position"] as Vector3).distance_to(Vector3(2.0, MengerSpongeMath.FLOOR_Y, -3.0)) < 0.01
		and int(normal["delta_x"]) == 0
		and int(normal["delta_z"]) == 0
		and not bool(normal["wrapped"]),
		"passo livre ou deltas de setor divergentes."
	) and ok

	var wall_start: Vector3 = Vector3(-3.5, MengerSpongeMath.FLOOR_Y, -5.5)
	var wall_target: Vector3 = Vector3(-6.0, MengerSpongeMath.FLOOR_Y, -7.5)
	var slid: Dictionary = MengerSpongeMath.resolve_walk_step_with_sector_delta(wall_start, wall_target)
	var slid_pos: Vector3 = slid["position"] as Vector3
	ok = _check(
		slid_pos.distance_to(MengerSpongeMath.resolve_walk_position(wall_start, wall_target)) < 0.001
		and not MengerSpongeMath.is_point_inside_solid(
			slid_pos,
			MengerSpongeMath.PLAYER_RADIUS - 0.01
		)
		and slid_pos.z < wall_start.z - 1.5
		and slid_pos.x >= -4.5 + MengerSpongeMath.PLAYER_RADIUS - 0.15,
		"deslizamento junto à parede divergiu do resolvedor analítico."
	) and ok

	var wrap_cases: Array[Dictionary] = [
		{"from": Vector3(13.2, MengerSpongeMath.FLOOR_Y, 0.0), "to": Vector3(14.0, MengerSpongeMath.FLOOR_Y, 0.0), "dx": 1, "dz": 0},
		{"from": Vector3(-13.2, MengerSpongeMath.FLOOR_Y, 0.0), "to": Vector3(-14.0, MengerSpongeMath.FLOOR_Y, 0.0), "dx": -1, "dz": 0},
		{"from": Vector3(0.0, MengerSpongeMath.FLOOR_Y, 13.2), "to": Vector3(0.0, MengerSpongeMath.FLOOR_Y, 14.0), "dx": 0, "dz": 1},
		{"from": Vector3(0.0, MengerSpongeMath.FLOOR_Y, -13.2), "to": Vector3(0.0, MengerSpongeMath.FLOOR_Y, -14.0), "dx": 0, "dz": -1},
	]
	for test_case: Dictionary in wrap_cases:
		var from_pos: Vector3 = test_case["from"] as Vector3
		var to_pos: Vector3 = test_case["to"] as Vector3
		var resolved: Dictionary = MengerSpongeMath.resolve_walk_step_with_sector_delta(from_pos, to_pos)
		var final_pos: Vector3 = resolved["position"] as Vector3
		ok = _check(
			int(resolved["delta_x"]) == int(test_case["dx"])
			and int(resolved["delta_z"]) == int(test_case["dz"])
			and bool(resolved["wrapped"])
			and final_pos.distance_to(MengerSpongeMath.resolve_walk_position(from_pos, to_pos)) < 0.001
			and final_pos.x >= -13.5 and final_pos.x < 13.5
			and final_pos.z >= -13.5 and final_pos.z < 13.5
			and is_equal_approx(final_pos.y, MengerSpongeMath.FLOOR_Y),
			"cruzamento toroidal retornou delta ou posição incorreta: %s." % str(test_case)
		) and ok

	var anchors: Array[Dictionary] = MengerSpongeMath.get_relic_niche_anchors()
	ok = _check(anchors.size() == 4, "o catálogo geométrico não retornou quatro nichos.") and ok
	for anchor: Dictionary in anchors:
		var wall: Vector3 = anchor["wall_pos"] as Vector3
		var stand: Vector3 = anchor["stand_pos"] as Vector3
		ok = _check(
			(absf(absf(wall.x) - 4.5) < 0.001 or absf(absf(wall.z) - 4.5) < 0.001)
			and not MengerSpongeMath.is_point_inside_solid(stand, MengerSpongeMath.PLAYER_RADIUS)
			and stand.distance_to(spawn) > 5.0
			and stand.distance_to(MengerSpongeMath.get_return_beacon_position()) > 5.0
			and anchor.has("id") and anchor.has("normal") and anchor.has("yaw_rad"),
			"âncora de nicho inválida ou em zona de keepout: %s." % str(anchor)
		) and ok

	var pillar_indices: PackedInt32Array = MengerSpongeMath.get_skewable_corner_pillar_indices()
	ok = _check(not pillar_indices.is_empty(), "não foram encontrados pilares de quina inclináveis.") and ok
	for pillar_idx: int in pillar_indices:
		ok = _check(
			pillar_idx >= 0 and pillar_idx < 624,
			"índice de pilar fora do intervalo 0..623: %d." % pillar_idx
		) and ok
	ok = _check(
		MengerSpongeMath.build_level2_cell_centers().size() == 400
		and MengerSpongeMath.build_render_instance_transforms(true).size() == 624,
		"as contagens legadas de 400 voxels ou 624 transforms regrediram."
	) and ok
	return ok


func test_relic_catalog_readable_definitions_and_apocrypha_count() -> bool:
	var ok: bool = true
	var relics: Array[Dictionary] = MengerRelicCatalog.get_all_relics()
	var seen: Dictionary = {}
	var kinds: Dictionary = {"slip": 0, "tool": 0, "codex": 0}
	for relic: Dictionary in relics:
		var relic_id: String = str(relic.get("id", ""))
		seen[relic_id] = true
		var kind: String = str(relic.get("kind", ""))
		kinds[kind] = int(kinds.get(kind, 0)) + 1
	ok = _check(
		relics.size() == MengerRelicCatalog.RELIC_COUNT
		and seen.size() == MengerRelicCatalog.RELIC_COUNT
		and int(kinds.get("slip", 0)) == 5
		and int(kinds.get("tool", 0)) == 2
		and int(kinds.get("codex", 0)) == 1
		and MengerRelicCatalog.is_readable_relic(MengerRelicCatalog.ID_SLIP_01)
		and MengerRelicCatalog.is_readable_relic(MengerRelicCatalog.ID_CODEX)
		and not MengerRelicCatalog.is_readable_relic(MengerRelicCatalog.ID_TUNING_FORK),
		"contagem, unicidade ou classificação de leitura das oito relíquias divergiu."
	) and ok
	var eligible_relics: Array[Dictionary] = MengerRelicCatalog.get_eligible_relics_for_depth(
		8,
		[],
		[]
	)
	var fork_is_eligible: bool = false
	for eligible_relic: Dictionary in eligible_relics:
		if str(eligible_relic.get("id", "")) == MengerRelicCatalog.ID_TUNING_FORK:
			fork_is_eligible = true
	ok = _check(
		not fork_is_eligible,
		"diapasão ainda aparece como relíquia elegível nos nichos."
	) and ok

	for readable_id: String in [
		MengerRelicCatalog.ID_SLIP_01,
		MengerRelicCatalog.ID_SLIP_02,
		MengerRelicCatalog.ID_SLIP_03,
		MengerRelicCatalog.ID_SLIP_04,
		MengerRelicCatalog.ID_SLIP_05,
		MengerRelicCatalog.ID_CODEX,
	]:
		var book_def: Dictionary = MengerRelicCatalog.build_readable_book_def(readable_id)
		var pages_var: Variant = book_def.get("pages", null)
		ok = _check(
			not book_def.is_empty()
			and str(book_def.get("id", "")) == readable_id
			and pages_var is Array and (pages_var as Array).size() == 3,
			"book_def legível ausente ou incompatível com o renderer: %s." % readable_id
		) and ok
		if pages_var is Array and not (pages_var as Array).is_empty():
			var render_context: Dictionary = ApocryphaPageRenderer.build_render_context(book_def)
			var page_image: Image = ApocryphaPageRenderer.render_single_page_image(
				book_def,
				0,
				"right",
				128,
				128,
				render_context
			)
			ok = _check(
				page_image != null and not page_image.is_empty(),
				"render_single_page_image() não produziu imagem para %s." % readable_id
			) and ok

	ok = _check(
		ApocryphaCatalog.get_book_count() == 16,
		"o catálogo de apócrifos deixou de conter exatamente 16 livros."
	) and ok
	return ok


func test_expedition_store_atomic_roundtrip_and_validation() -> bool:
	_remove_file(TEMP_STORE_PATH)
	_remove_file(TEMP_SCHEMA_PATH)
	_remove_file(TEMP_CORRUPT_PATH)
	var ok: bool = true
	var store: MengerExpeditionStore = MengerExpeditionStore.new()
	var added: Array[String] = store.record_extraction(
		[
			MengerRelicCatalog.ID_SLIP_01,
			MengerRelicCatalog.ID_SLIP_01,
			"unknown_relic",
		],
		4,
		3
	)
	ok = _check(
		added == [MengerRelicCatalog.ID_SLIP_01]
		and store.get_extracted_relic_ids().size() == 1
		and not store.has_tuning_fork()
		and not store.has_amber_loupe()
		and not store.has_codex(),
		"record_extraction() não filtrou ou deduplicou IDs de forma estável."
	) and ok
	ok = _check(
		store.claim_pedestal_letter()
		and store.is_pedestal_letter_claimed()
		and store.has_tuning_fork()
		and not store.claim_pedestal_letter()
		and store.get_extracted_relic_ids().count(MengerRelicCatalog.ID_TUNING_FORK) == 1,
		"marco da carta não desbloqueou o diapasão de forma idempotente."
	) and ok
	ok = _check(
		store.mark_relic_read(MengerRelicCatalog.ID_SLIP_01)
		and not store.mark_relic_read(MengerRelicCatalog.ID_TUNING_FORK),
		"mark_relic_read() aceitou ferramenta ou recusou ficha extraída."
	) and ok
	store.record_extraction(
		[
			MengerRelicCatalog.ID_AMBER_LOUPE,
			MengerRelicCatalog.ID_CODEX,
			MengerRelicCatalog.ID_SLIP_02,
			MengerRelicCatalog.ID_SLIP_03,
			MengerRelicCatalog.ID_SLIP_04,
			MengerRelicCatalog.ID_SLIP_05,
		],
		6,
		2
	)
	store.record_rearchive(5, 4)
	ok = _check(
		store.has_amber_loupe()
		and store.has_codex()
		and store.get_extracted_slip_ids().size() == 5
		and store.max_depth_reached == 6
		and store.total_extractions == 2
		and store.total_rearchives == 1
		and store.total_sectors_visited == 9,
		"flags, tipos ou contadores de progressão divergiram."
	) and ok
	ok = _check(
		store.save_to_path(TEMP_STORE_PATH)
		and not FileAccess.file_exists(ProjectSettings.globalize_path(TEMP_STORE_PATH) + CatalogRepository.TEMP_SUFFIX),
		"gravação atômica falhou ou deixou arquivo .tmp."
	) and ok

	var loaded: MengerExpeditionStore = MengerExpeditionStore.new()
	ok = _check(
		loaded.load_from_path(TEMP_STORE_PATH)
		and loaded.to_dict() == store.to_dict()
		and loaded.read_relic_ids == [MengerRelicCatalog.ID_SLIP_01],
		"round-trip de persistência não preservou estado."
	) and ok
	ok = _check(
		_write_text(
			TEMP_SCHEMA_PATH,
			"{\"schema_version\":\"1.0.0\",\"extracted_relic_ids\":[],\"read_relic_ids\":[],\"max_depth_reached\":0,\"total_extractions\":0,\"total_rearchives\":0,\"total_sectors_visited\":0}"
		)
		and loaded.load_from_path(TEMP_SCHEMA_PATH)
		and not loaded.is_pedestal_letter_claimed(),
		"store antigo sem pedestal_letter_claimed não carregou retrocompativelmente."
	) and ok

	ok = _check(
		_write_text(TEMP_SCHEMA_PATH, "{\"schema_version\":\"9.9.9\"}")
		and not loaded.load_from_path(TEMP_SCHEMA_PATH)
		and loaded.extracted_relic_ids.is_empty()
		and loaded.last_error.contains("schema_version"),
		"schema incompatível não foi rejeitado com estado limpo e erro."
	) and ok
	ok = _check(
		_write_text(TEMP_CORRUPT_PATH, "{\"schema_version\":")
		and not loaded.load_from_path(TEMP_CORRUPT_PATH)
		and loaded.extracted_relic_ids.is_empty()
		and loaded.last_error.contains("invalid"),
		"JSON corrompido não foi rejeitado com estado limpo e erro."
	) and ok

	_remove_file(TEMP_STORE_PATH)
	_remove_file(TEMP_SCHEMA_PATH)
	_remove_file(TEMP_CORRUPT_PATH)
	return ok


func _find_seed_with_anomaly(coord: Vector2i, anomaly: int) -> int:
	var probe: MengerExpeditionState = MengerExpeditionState.new()
	for candidate_seed: int in range(1, 2000):
		probe.begin_expedition(candidate_seed, ArchivalDreadState.STAGE_0_ORDINARY, [])
		var info: Dictionary = probe.evaluate_sector(coord)
		if int(info.get("anomaly", MengerExpeditionState.ANOMALY_NONE)) == anomaly:
			return candidate_seed
	return -1


func test_expedition_state_transitions_collection_and_pulse() -> bool:
	var ok: bool = true
	var state: MengerExpeditionState = MengerExpeditionState.new()
	state.begin_expedition(3501, ArchivalDreadState.STAGE_0_ORDINARY, [])
	var anchor_info: Dictionary = state.evaluate_sector(Vector2i.ZERO)
	ok = _check(
		anchor_info == {
			"coord": Vector2i.ZERO,
			"display_coord": "0·0",
			"depth": 0,
			"is_anchor": true,
			"anomaly": MengerExpeditionState.ANOMALY_NONE,
			"anomaly_active": false,
			"has_relic": false,
			"relic_id": "",
			"niche_anchor_index": -1,
			"skew_pillar_index": -1,
		},
		"o setor âncora não retornou estado limpo canônico."
	) and ok

	var deterministic_a: Dictionary = state.evaluate_sector(Vector2i(1, 1))
	var deterministic_b: Dictionary = state.evaluate_sector(Vector2i(1, 1))
	ok = _check(
		deterministic_a == deterministic_b,
		"evaluate_sector() não é determinístico para a mesma run."
	) and ok

	var impossible_seed: int = _find_seed_with_anomaly(
		Vector2i(1, 0),
		MengerExpeditionState.ANOMALY_IMPOSSIBLE_COORD
	)
	if impossible_seed >= 0:
		state.begin_expedition(impossible_seed, ArchivalDreadState.STAGE_0_ORDINARY, [])
		var impossible_info: Dictionary = state.evaluate_sector(Vector2i(1, 0))
		ok = _check(
			str(impossible_info["display_coord"]) != "1·0",
			"coordenada impossível não divergiu da coordenada canônica."
		) and ok
	else:
		ok = _check(false, "não foi encontrada seed determinística para coordenada impossível.") and ok

	var anomaly_seed: int = _find_seed_with_anomaly(Vector2i(1, 0), MengerExpeditionState.ANOMALY_PILLAR_SKEW)
	if anomaly_seed < 0:
		anomaly_seed = _find_seed_with_anomaly(Vector2i(1, 0), MengerExpeditionState.ANOMALY_ACOUSTIC_DISSONANCE)
	state.begin_expedition(anomaly_seed, ArchivalDreadState.STAGE_0_ORDINARY, [])
	var entered: Dictionary = state.step_sector_transition(1, 0)
	var entered_info: Dictionary = entered.get("sector_info", {}) as Dictionary
	ok = _check(
		str(entered.get("outcome", "")) == "entered_sector"
		and bool(entered_info.get("anomaly_active", false)),
		"setor de teste não entrou com anomalia ativa."
	) and ok
	if int(entered_info.get("anomaly", 0)) == MengerExpeditionState.ANOMALY_PILLAR_SKEW:
		var pillars: PackedInt32Array = MengerSpongeMath.get_skewable_corner_pillar_indices()
		ok = _check(
			pillars.has(int(entered_info.get("skew_pillar_index", -1))),
			"anomalia de pilar selecionou um índice inexistente."
		) and ok
	var retreat: Dictionary = state.step_sector_transition(-1, 0)
	ok = _check(
		str(retreat.get("outcome", "")) == "anomaly_retreat_ok"
		and state.sector == Vector2i.ZERO
		and state.neutralized_sectors.has("1,0")
		and not bool(state.evaluate_sector(Vector2i(1, 0)).get("anomaly_active", true)),
		"recuo pelo corredor de entrada não neutralizou o setor."
	) and ok

	var rearchive_seed: int = _find_seed_with_anomaly(Vector2i(1, 0), MengerExpeditionState.ANOMALY_PILLAR_SKEW)
	if rearchive_seed < 0:
		rearchive_seed = anomaly_seed
	state.begin_expedition(rearchive_seed, ArchivalDreadState.STAGE_0_ORDINARY, [])
	state.step_sector_transition(1, 0)
	var collected: Dictionary = state.collect_current_sector_relic()
	ok = _check(
		bool(collected.get("collected", false))
		and not str(collected.get("relic_id", "")).is_empty(),
		"o nicho elegível não permitiu coleta determinística."
	) and ok
	var rearchived: Dictionary = state.step_sector_transition(1, 0)
	ok = _check(
		str(rearchived.get("outcome", "")) == "rearchived"
		and (rearchived.get("lost_relic_ids", []) as Array).size() == 1
		and state.carried_relic_ids.is_empty()
		and state.sector == Vector2i.ZERO,
		"ignorar anomalia não re-arquivou nem descartou a carga."
	) and ok

	state.begin_expedition(3502, ArchivalDreadState.STAGE_0_ORDINARY, [])
	state.step_sector_transition(1, 0)
	var picked: Dictionary = state.collect_current_sector_relic()
	var returned: Dictionary = state.step_sector_transition(-1, 0)
	if str(returned.get("outcome", "")) == "anomaly_retreat_ok":
		returned = state.step_sector_transition(0, 0)
	if state.sector != Vector2i.ZERO:
		state.neutralized_sectors[_coord_key_for_test(state.sector)] = true
		returned = state.step_sector_transition(-1, 0)
	var extraction: Dictionary = state.extract_at_anchor()
	ok = _check(
		bool(picked.get("collected", false))
		and bool(extraction.get("extracted", false))
		and (extraction.get("relic_ids", []) as Array).size() == 1,
		"coleta não foi extraída ao retornar à âncora."
	) and ok

	state.begin_expedition(3503, ArchivalDreadState.STAGE_0_ORDINARY, [])
	state.step_sector_transition(1, 0)
	var aborted: Dictionary = state.abort_expedition()
	ok = _check(
		bool(aborted.get("aborted", false))
		and state.carried_relic_ids.is_empty()
		and not state.active
		and state.sector == Vector2i.ZERO,
		"abort_expedition() não descartou a carga e limpou a run."
	) and ok

	state.begin_expedition(3504, ArchivalDreadState.STAGE_0_ORDINARY, [])
	var locked_pulse: Dictionary = state.trigger_acoustic_pulse(false, false)
	ok = _check(
		not bool(locked_pulse.get("triggered", true))
		and str(locked_pulse.get("reason", "")) == "no_tuning_fork"
		and is_zero_approx(float(locked_pulse.get("cooldown_remaining", -1.0)))
		and is_zero_approx(state.pulse_cooldown_remaining),
		"pulso sem diapasão não foi bloqueado sem alterar a recarga."
	) and ok
	var pulse: Dictionary = state.trigger_acoustic_pulse(true, true)
	ok = _check(
		bool(pulse.get("triggered", false))
		and is_equal_approx(float(pulse["cooldown_remaining"]), MengerExpeditionState.PULSE_COOLDOWN_FORK_SEC)
		and float(pulse["wave_radius"]) == MengerExpeditionState.PULSE_WAVE_RADIUS_FORK
		and bool(pulse["highlight_seams"])
		and int(pulse["distance_to_anchor"]) == 0,
		"upgrades de pulso não aplicaram recarga, raio, destaque e distância."
	) and ok
	ok = _check(
		not bool(state.trigger_acoustic_pulse(true, false)["triggered"]),
		"pulso foi aceito durante cooldown."
	) and ok
	state.tick(2.0)
	var base_pulse: Dictionary = state.trigger_acoustic_pulse(true, false)
	ok = _check(
		bool(base_pulse.get("triggered", false))
		and is_equal_approx(float(base_pulse["cooldown_remaining"]), MengerExpeditionState.PULSE_COOLDOWN_FORK_SEC)
		and float(base_pulse["wave_radius"]) == MengerExpeditionState.PULSE_WAVE_RADIUS_FORK
		and not bool(base_pulse["highlight_seams"]),
		"pulso com diapasão não respeitou cooldown e raio."
	) and ok

	var stage_zero: MengerExpeditionState = MengerExpeditionState.new()
	var stage_three: MengerExpeditionState = MengerExpeditionState.new()
	stage_zero.begin_expedition(3510, ArchivalDreadState.STAGE_0_ORDINARY, [])
	stage_three.begin_expedition(3510, ArchivalDreadState.STAGE_3_CATALOGED_READER, [])
	var anomalies_zero: int = 0
	var anomalies_three: int = 0
	var stage_outcome_changed: bool = false
	for x: int in range(-5, 6):
		for y: int in range(-5, 6):
			var coord: Vector2i = Vector2i(x, y)
			if coord == Vector2i.ZERO:
				continue
			var zero_anomaly: int = int(stage_zero.evaluate_sector(coord)["anomaly"])
			var three_anomaly: int = int(stage_three.evaluate_sector(coord)["anomaly"])
			if zero_anomaly != MengerExpeditionState.ANOMALY_NONE:
				anomalies_zero += 1
			if three_anomaly != MengerExpeditionState.ANOMALY_NONE:
				anomalies_three += 1
			if zero_anomaly != three_anomaly:
				stage_outcome_changed = true
	ok = _check(
		stage_outcome_changed and anomalies_three >= anomalies_zero,
		"anomalias não variaram de modo estável entre os Estágios 0 e 3."
	) and ok
	return ok


func _coord_key_for_test(coord: Vector2i) -> String:
	return "%d,%d" % [coord.x, coord.y]


func test_menger_audio_cues_cache_mode_and_teardown() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var audio: VoidAudioPlayer = VoidAudioPlayer.new()
	audio._ready()
	audio.flush_prewarm_sync()
	var ok: bool = true
	for cue_id: String in [
		"pulse_clean",
		"pulse_tuning_fork",
		"pulse_anomalous",
		"relic_pickup",
		"relic_extract",
	]:
		var stream: AudioStreamWAV = audio.get_menger_cue_stream(cue_id)
		ok = _check(
			stream != null
			and stream.mix_rate == VoidAudioPlayer.MIX_RATE
			and stream.format == AudioStreamWAV.FORMAT_16_BITS
			and not stream.stereo
			and stream.data.size() > 0
			and stream == audio.get_menger_cue_stream(cue_id),
			"cue Menger ausente, inválido ou não cacheado: %s." % cue_id
		) and ok

	audio.set_menger_mode(true)
	ok = _check(
		audio.is_menger_mode()
		and audio._ambient_player.stream == audio._menger_ambient_stream
		and audio._menger_ambient_stream != null
		and audio._menger_ambient_stream.mix_rate == VoidAudioPlayer.MIX_RATE
		and audio._menger_ambient_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD,
		"drone do Sub-Acervo não foi instalado em modo Menger."
	) and ok
	audio.set_menger_mode(false)
	ok = _check(
		not audio.is_menger_mode()
		and audio._ambient_player.stream == audio._ambient_stream,
		"modo Menger não restaurou o drone original."
	) and ok
	var nodes_before_play: int = audio.get_child_count()
	audio.play_menger_acoustic_pulse(false, true, Vector3(1.0, 0.0, 2.0))
	audio.play_menger_acoustic_pulse(true, false, Vector3.ZERO)
	audio.play_menger_relic_chime()
	audio.play_menger_relic_chime(true)
	ok = _check(
		audio.get_child_count() == nodes_before_play
		and audio.get_2d_pool_size() == VoidAudioPlayer.SFX_2D_POOL_SIZE
		and audio.get_3d_pool_size() == VoidAudioPlayer.SFX_3D_POOL_SIZE,
		"disparo de cue criou nós ou alterou pools existentes."
	) and ok
	audio._exit_tree()
	audio.free()
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	ok = _check(
		orphans_after <= orphans_before,
		"teardown de VoidAudioPlayer deixou nós órfãos (%d -> %d)." % [orphans_before, orphans_after]
	) and ok
	return ok


func test_menger_rig_budget_note_targeting_and_beacon_ray() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var rig: MengerSpongeRig = MengerSpongeRig.new()
	rig._ready()
	var ok: bool = true
	ok = _check(
		rig.get_render_node_count() == 3
		and rig.get_total_triangle_count() <= 8000,
		"orçamento do rig excedeu três nós renderizáveis ou 8000 triângulos."
	) and ok
	ok = _check(
		rig.is_pedestal_letter_visible()
		and rig._beacon_mesh.mesh == rig._lantern_mesh_with_letter,
		"variante inicial da lanterna não exibe carta e diapasão."
	) and ok
	ok = _check(
		_count_dynamic_lights(rig) == 0
		and _count_collision_shapes(rig) == 0
		and _check_shadows_off(rig),
		"rig da lanterna contém luz, colisor ou sombra habilitada."
	) and ok

	var note_pos: Vector3 = rig.get_pedestal_note_world_position()
	var note_ray_origin: Vector3 = note_pos + Vector3(0.0, 0.0, 2.0)
	ok = _check(
		rig.is_aiming_at_pedestal_note(note_ray_origin, Vector3.FORWARD)
		and not rig.is_aiming_at_pedestal_note(note_ray_origin, Vector3.BACK)
		and not rig.is_aiming_at_pedestal_note(
			note_pos + Vector3(0.0, 0.0, 6.0),
			Vector3.FORWARD
		),
		"mira analítica da nota não respeitou face, direção ou distância."
	) and ok
	rig.set_pedestal_letter_visible(false)
	ok = _check(
		not rig.is_pedestal_letter_visible()
		and rig._beacon_mesh.mesh == rig._lantern_mesh_clean
		and rig.get_total_triangle_count() <= 8000
		and not rig.is_aiming_at_pedestal_note(note_ray_origin, Vector3.FORWARD),
		"variante limpa excedeu orçamento ou deixou a carta selecionável."
	) and ok
	rig.set_pedestal_letter_visible(true)
	ok = _check(
		rig.get_total_triangle_count() <= 8000
		and rig.is_aiming_at_pedestal_note(note_ray_origin, Vector3.FORWARD),
		"variante com carta não foi restaurada dentro do orçamento."
	) and ok

	var beacon_pos: Vector3 = rig.get_return_beacon_world_position()
	var eye_near_beacon: Vector3 = beacon_pos + Vector3(0.0, 0.85, 3.0)
	ok = _check(
		rig.is_aiming_at_return_beacon(eye_near_beacon, Vector3.FORWARD, 5.5),
		"mira legada da lanterna em y=+0.85 deixou de funcionar."
	) and ok

	rig.apply_sector_visual_state({
		"is_anchor": false,
		"has_relic": true,
		"niche_anchor_index": 0,
		"anomaly_active": false,
	})
	ok = _check(
		not rig.is_aiming_at_pedestal_note(note_ray_origin, Vector3.FORWARD),
		"nota do pedestal permaneceu selecionável no modo nicho."
	) and ok
	rig.free()
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"teardown do rig deixou nós órfãos."
	) and ok
	return ok


func test_scene_menger_note_visibility_and_ephemeral_reader() -> bool:
	_remove_scene_test_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	var source_count_before: int = scene._snapshot.sources.size() if scene._snapshot != null else 0
	var note_progress_before: int = scene.get_reading_state().get_last_page_index(
		"menger:pedestal_note",
		1
	)

	ok = _check(
		scene.enter_menger_noclip("manual")
		and not scene._hud.is_shelves_toggle_visible()
		and scene._menger_rig.is_pedestal_letter_visible()
		and not scene._menger_store.has_tuning_fork(),
		"entrar no Sub-Acervo não ocultou o botão [Q]."
	) and ok
	scene._trigger_menger_acoustic_pulse()
	ok = _check(
		not scene._menger_rig._pulse_active
		and is_zero_approx(scene._menger_expedition.pulse_cooldown_remaining)
		and not scene._hud._toast_label.text.contains("[F]"),
		"pulso ou hint [F] apareceu antes de obter o diapasão."
	) and ok

	var shelves_before: bool = scene._has_raised_shelves()
	var q_event: InputEventKey = InputEventKey.new()
	q_event.keycode = KEY_Q
	q_event.pressed = true
	scene._unhandled_input(q_event)
	ok = _check(
		scene._has_raised_shelves() == shelves_before,
		"a tecla [Q] alterou estantes durante a expedição."
	) and ok

	ok = _check(
		scene._claim_menger_pedestal_letter()
		and scene._reader_panel.visible
		and scene._menger_store.is_pedestal_letter_claimed()
		and scene._menger_store.has_tuning_fork()
		and not scene._menger_rig.is_pedestal_letter_visible()
		and scene._hud._toast_label.text.contains(
			Localization.t("menger.hud.pulse_fork_hint")
		)
		and scene._reader_panel._text_view.text.begins_with(
			Localization.t("menger.pedestal_note.body")
		)
		and not scene._reader_panel._text_view.text.contains("MISSING_SOURCE_PATH"),
		"coleta não desbloqueou o diapasão, ocultou a carta e abriu a nota."
	) and ok
	ok = _check(
		scene._reader_panel._clean_note_mode
		and not scene._reader_panel._left_col.visible
		and not scene._reader_panel._right_scroll.visible
		and not scene._reader_panel._export_md_button.visible
		and not scene._reader_panel._navigation_row.visible
		and not scene._reader_panel._viewer_header_label.visible
		and scene._reader_panel._header_title_label.text == Localization.t("menger.pedestal_note.title"),
		"modo nota limpa deixou controles de livro visíveis ou duplicou o título."
	) and ok
	ok = _check(
		(scene._snapshot.sources.size() if scene._snapshot != null else 0) == source_count_before
		and scene.get_reading_state().get_last_page_index(
			"menger:pedestal_note",
			1
		) == note_progress_before,
		"abrir a nota alterou catálogo ou progresso de leitura."
	) and ok

	var escape_event: InputEventKey = InputEventKey.new()
	escape_event.keycode = KEY_ESCAPE
	escape_event.pressed = true
	scene._unhandled_input(escape_event)
	ok = _check(
		not scene._reader_panel.visible
		and scene.is_in_menger_noclip()
		and not scene._hud.is_shelves_toggle_visible()
		and scene._hud._toast_banner.visible
		and scene._hud._toast_label.visible
		and scene._hud._toast_label.text.contains(
			Localization.t("menger.hud.pulse_fork_hint")
		)
		and not FileAccess.file_exists(
			ProjectSettings.globalize_path(LibraryVoidScene.MENGER_PEDESTAL_NOTE_TEMP_PATH)
		),
		"fechar a nota não manteve o status do diapasão visível no Menger."
	) and ok

	ok = _check(
		scene.exit_menger_noclip()
		and scene._menger_desk_fork_node.visible
		and scene._menger_desk_letter_node.visible,
		"carta e diapasão não foram exibidos na mesa após a coleta."
	) and ok
	scene._interact_menger_desk_relic("pedestal_letter")
	ok = _check(
		scene._reader_panel.visible
		and scene._reader_panel._clean_note_mode
		and scene._reader_panel._text_view.text.contains(
			Localization.t("menger.pedestal_note.body")
		),
		"clique na carta da mesa não abriu a nota limpa."
	) and ok
	if scene._reader_panel.visible:
		scene._reader_panel.close_reader()
	ok = _check(
		not scene._reader_panel.visible
		and not scene.is_in_menger_noclip()
		and scene._hud.is_shelves_toggle_visible(),
		"fechar a carta da mesa não retornou ao fluxo normal."
	) and ok
	ok = _check(
		scene.enter_menger_noclip("manual")
		and not scene._menger_rig.is_pedestal_letter_visible()
		and scene._menger_store.has_tuning_fork()
		and scene._hud._toast_label.text.contains(
			Localization.t("menger.hud.pulse_fork_hint")
		),
		"reentrada mostrou carta já coletada ou ocultou o hint do diapasão."
	) and ok
	scene._trigger_menger_acoustic_pulse()
	ok = _check(
		scene._menger_rig._pulse_active
		and scene._menger_expedition.pulse_cooldown_remaining > 0.0,
		"pulso não funcionou após desbloquear o diapasão."
	) and ok
	var normal_projection: ShelfProjection = ShelfProjection.new(
		"test:normal-reader",
		"Livro comum",
		"test",
		"",
		[]
	)
	scene._reader_panel.open_projection(normal_projection, scene._snapshot, 0)
	ok = _check(
		not scene._reader_panel._clean_note_mode
		and scene._reader_panel._left_col.visible
		and scene._reader_panel._right_scroll.visible
		and scene._reader_panel._export_md_button.visible
		and scene._reader_panel._navigation_row.visible,
		"abrir um livro comum não restaurou todos os controles do ReaderPanel."
	) and ok
	scene._reader_panel.close_reader()

	ok = _check(
		scene.exit_menger_noclip()
		and scene._hud.is_shelves_toggle_visible()
		and scene._hud.get_shelf_action_text() == Localization.t(
			"hud.shelves_collapse" if scene._has_raised_shelves() else "hud.shelves_raise"
		),
		"sair do Sub-Acervo não restaurou [Q] ou sincronizou o rótulo das estantes."
	) and ok
	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"integração da nota deixou nós órfãos."
	) and ok
	_remove_scene_test_files()
	return ok


func test_scene_menger_boundary_pulse_collection_and_extraction() -> bool:
	_remove_scene_test_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	ok = _check(scene.enter_menger_noclip("manual"), "entrada no Sub-Acervo falhou.") and ok
	scene._menger_store.claim_pedestal_letter()
	scene._menger_expedition.begin_expedition(
		3502,
		ArchivalDreadState.STAGE_0_ORDINARY,
		scene._menger_store.get_extracted_relic_ids()
	)
	scene._menger_rig.apply_sector_visual_state(
		scene._menger_expedition.evaluate_sector(Vector2i.ZERO)
	)

	scene._current_yaw = 0.0
	scene._player_body.position = Vector3(13.2, MengerSpongeMath.FLOOR_Y, 0.0)
	scene._update_walk_movement(0.2, Vector2(1.0, 0.0))
	ok = _check(
		scene._menger_expedition.sector == Vector2i.RIGHT
		and scene._player_body.position.x < -12.0,
		"cruzar a fronteira toroidal não iniciou transição para o setor adjacente."
	) and ok

	scene._trigger_menger_acoustic_pulse()
	ok = _check(
		scene._menger_expedition.pulse_cooldown_remaining > 0.0
		and scene._menger_rig._pulse_active,
		"pulso [F] não acionou o efeito e a recarga no setor."
	) and ok

	scene._collect_menger_sector_relic()
	ok = _check(
		scene._menger_expedition.carried_relic_ids.size() == 1,
		"o setor atravessado não permitiu coletar a relíquia."
	) and ok

	scene._player_body.position = Vector3(-13.2, MengerSpongeMath.FLOOR_Y, 0.0)
	scene._update_walk_movement(0.2, Vector2(-1.0, 0.0))
	ok = _check(
		scene._menger_expedition.sector == Vector2i.ZERO
		and scene._menger_expedition.carried_relic_ids.size() == 1,
		"retornar pelo corredor de entrada não preservou a relíquia na âncora."
	) and ok

	scene._extract_and_exit_menger_noclip()
	ok = _check(
		not scene.is_in_menger_noclip()
		and scene._menger_store.get_extracted_slip_ids().has(MengerRelicCatalog.ID_SLIP_01)
		and scene._menger_desk_relics_root != null
		and not scene._menger_desk_slip_nodes.is_empty()
		and scene._menger_desk_slip_nodes[0].visible,
		"extração não atualizou o Menger store e o artefato físico na mesa."
	) and ok
	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"fluxo completo de expedição deixou nós órfãos."
	) and ok
	_remove_scene_test_files()
	return ok


func _count_detached_descendants(node: Node, root_inside_tree: bool) -> int:
	var count: int = 0
	for child: Node in node.get_children():
		if child.get_parent() != node or child.is_inside_tree() != root_inside_tree:
			count += 1
		count += _count_detached_descendants(child, root_inside_tree)
	return count


func test_unified_desk_item_contact_shadows() -> bool:
	_remove_scene_test_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	var material: ShaderMaterial = scene._desk_small_shadow_material
	var snapshot: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	var count: int = int(snapshot.get("count", 0))
	var pos_yaw: PackedVector4Array = snapshot.get("pos_yaw", PackedVector4Array()) as PackedVector4Array
	var ext_op: PackedVector4Array = snapshot.get("ext_op", PackedVector4Array()) as PackedVector4Array
	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	var initial_collision_count: int = _count_collision_shapes(scene)
	ok = _check(
		scene._desk_root != null
		and scene._desk_root.find_child("DeskItemsContactShadowsMultiMesh", true, false) == null,
		"DeskItemsContactShadowsMultiMesh ainda existe sob _desk_root."
	) and ok
	ok = _check(
		material != null
		and material.shader != null
		and material.shader.resource_path == DeskShadowConfig.DAIS_SHADOW_MULTIPLY_SHADER_PATH
		and scene._desk_bounce_material.next_pass == material,
		"passe analítico de caixas pequenas não está anexado ao material do tampo."
	) and ok
	ok = _check(
		count > 0
		and count <= DeskShadowConfig.MAX_SMALL_DESK_CASTERS
		and pos_yaw.size() == DeskShadowConfig.MAX_SMALL_DESK_CASTERS
		and ext_op.size() == DeskShadowConfig.MAX_SMALL_DESK_CASTERS
		and material != null
		and int(material.get_shader_parameter("u_small_caster_count")) == count,
		"uniforms compactados de casters pequenos ausentes, inválidos ou fora do limite."
	) and ok
	for i: int in range(count):
		var center: Vector4 = pos_yaw[i]
		var extents: Vector4 = ext_op[i]
		ok = _check(
			not is_nan(center.x) and not is_inf(center.x)
			and not is_nan(center.y) and not is_inf(center.y)
			and not is_nan(center.z) and not is_inf(center.z)
			and extents.x > 0.0 and extents.y > 0.0 and extents.z > 0.0
			and extents.w > 0.0 and extents.w <= 1.0,
			"caster pequeno contém centro, extensões ou peso inválido no slot %d." % i
		) and ok
	for i: int in range(count, DeskShadowConfig.MAX_SMALL_DESK_CASTERS):
		ok = _check(
			pos_yaw[i] == Vector4.ZERO and ext_op[i] == Vector4.ZERO,
			"slot não utilizado deve permanecer zerado: %d." % i
		) and ok

	ok = _check(
		warm_light != null
		and not warm_light.shadow_enabled
		and _count_dynamic_lights(scene) == 1
		and _count_detached_descendants(scene, scene.is_inside_tree()) == 0,
		"luz dinâmica, sombras rasterizadas ou nós fora da árvore divergiram do orçamento."
	) and ok

	var postit_color: String = PostitQuery.VALID_COLORS[0]
	var pad: StaticBody3D = scene._postit_pads[postit_color] as StaticBody3D
	var original_center: Vector4 = pos_yaw[0]
	var original_xz: Vector2 = Vector2(pad.position.x, pad.position.z)
	var moved_ok: bool = scene.set_postit_pad_position(
		postit_color,
		original_xz + Vector2(0.0, -0.20)
	)
	var moved_snapshot: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	var moved_pos_yaw: PackedVector4Array = moved_snapshot["pos_yaw"] as PackedVector4Array
	var moved_center: Vector4 = moved_pos_yaw[0]
	ok = _check(
		moved_ok
		and Vector2(moved_center.x, moved_center.z).distance_to(original_xz) > 0.10
		and Vector2(moved_center.x, moved_center.z).distance_to(
			Vector2(pad.position.x, pad.position.z)
		) < 0.0001,
		"mover o post-it não atualizou imediatamente o centro do caster no material."
	) and ok
	scene._set_postit_pad_lifted(postit_color, true)
	var lifted_snapshot: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	var lifted_pos_yaw: PackedVector4Array = lifted_snapshot["pos_yaw"] as PackedVector4Array
	ok = _check(
		lifted_pos_yaw[0].y > moved_center.y
		and is_equal_approx(
			lifted_pos_yaw[0].y - moved_center.y,
			LibraryVoidScene.POSTIT_PAD_HOVER_LIFT_Y
		),
		"elevar o post-it não atualizou o centro vertical do caster."
	) and ok
	scene._set_postit_pad_lifted(postit_color, false)
	var restored_snapshot: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	pos_yaw = restored_snapshot["pos_yaw"] as PackedVector4Array

	var count_before_claim: int = int(restored_snapshot["count"])
	var claimed_letter: bool = scene._claim_menger_pedestal_letter()
	var claimed_snapshot: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	var claimed_pos_yaw: PackedVector4Array = claimed_snapshot["pos_yaw"] as PackedVector4Array
	var claimed_ext_op: PackedVector4Array = claimed_snapshot["ext_op"] as PackedVector4Array
	var count_after_claim: int = int(claimed_snapshot["count"])
	ok = _check(
		claimed_letter and count_after_claim == count_before_claim + 4,
		"reivindicar a carta deveria acrescentar exatamente três barras do diapasão e a carta."
	) and ok
	if scene._reader_panel != null and scene._reader_panel.visible:
		scene._reader_panel.close_reader()

	var fork_basis: Basis = Basis(Vector3.UP, scene._menger_desk_fork_node.rotation.y)
	var expected_fork_centers: Array[Vector3] = [
		scene._menger_desk_fork_node.position + fork_basis * Vector3(0.0, 0.0, -0.055),
		scene._menger_desk_fork_node.position + fork_basis * Vector3(-0.018, 0.0, 0.032),
		scene._menger_desk_fork_node.position + fork_basis * Vector3(0.018, 0.0, 0.032),
	]
	var fork_centers: Array[Vector3] = []
	for expected: Vector3 in expected_fork_centers:
		var found: bool = false
		for i: int in range(count_before_claim, count_after_claim):
			var center: Vector4 = claimed_pos_yaw[i]
			var actual: Vector3 = Vector3(center.x, center.y, center.z)
			if actual.distance_to(expected) < 0.0001:
				fork_centers.append(actual)
				ok = _check(
					claimed_ext_op[i].x * 2.0 < 0.053,
					"cada barra do diapasão deve ser mais estreita que o objeto completo."
				) and ok
				found = true
				break
		ok = _check(found, "caster de uma das três barras do diapasão não foi encontrado.") and ok
	ok = _check(
		fork_centers.size() == 3
		and fork_centers[0].distance_to(fork_centers[1]) > 0.01
		and fork_centers[0].distance_to(fork_centers[2]) > 0.01
		and fork_centers[1].distance_to(fork_centers[2]) > 0.01,
		"as três barras do diapasão devem ter centros distintos e manter aberto o vão do U."
	) and ok
	ok = _check(
		_count_collision_shapes(scene) == initial_collision_count,
		"sombras analíticas criaram formas de colisão adicionais."
	) and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"sistema analítico unificado deixou nós órfãos."
	) and ok
	_remove_scene_test_files()
	return ok


func test_menger_i18n_key_parity_and_placeholders() -> bool:
	Localization.clear_cache()
	var base: Dictionary = _load_json_dict(Localization.get_locale_file_path("pt_br"))
	var menger_keys: Array[String] = []
	for raw_key: Variant in base.keys():
		var key: String = str(raw_key)
		if key.begins_with("menger."):
			menger_keys.append(key)
	menger_keys.sort()
	var ok: bool = _check(not menger_keys.is_empty(), "nenhuma chave menger.* foi carregada em pt_br.")
	for note_key: String in [
		"menger.prompt.read_pedestal_note",
		"menger.prompt.desk_pedestal_letter",
		"menger.pedestal_note.title",
		"menger.pedestal_note.body",
		"menger.hud.pulse_fork_hint",
	]:
		ok = _check(menger_keys.has(note_key), "chave obrigatória ausente: %s." % note_key) and ok
	for locale: String in LOCALES:
		var table: Dictionary = _load_json_dict(Localization.get_locale_file_path(locale))
		var local_keys: Array[String] = []
		for raw_key: Variant in table.keys():
			var key: String = str(raw_key)
			if key.begins_with("menger."):
				local_keys.append(key)
		local_keys.sort()
		ok = _check(
			not table.is_empty() and local_keys == menger_keys,
			"conjunto de chaves menger.* diverge em %s." % locale
		) and ok
		for key: String in menger_keys:
			var value: String = str(table.get(key, "")).strip_edges()
			ok = _check(
				not value.is_empty()
				and _extract_placeholders(value) == _extract_placeholders(str(base[key])),
				"valor vazio ou placeholders divergentes em %s/%s." % [locale, key]
			) and ok
		if table.has("menger.pedestal_note.body"):
			ok = _check(
				not str(table["menger.pedestal_note.body"]).contains("[F]"),
				"corpo da carta menciona [F] em %s." % locale
			) and ok
		Localization.set_locale(locale)
		for relic_id: String in [MengerRelicCatalog.ID_SLIP_01, MengerRelicCatalog.ID_CODEX]:
			var book_def: Dictionary = MengerRelicCatalog.build_readable_book_def(relic_id)
			var pages: Array = book_def.get("pages", []) as Array
			ok = _check(
				str(book_def.get("title", "")).strip_edges() != ""
				and pages.size() == 3
				and str((pages[0] as Dictionary).get("body", "")).strip_edges() != "",
				"book_def não resolveu conteúdo localizado em %s/%s." % [locale, relic_id]
			) and ok
	Localization.clear_cache()
	Localization.set_locale("pt_br")
	return ok


func test_release_readiness_version_pck_paths_and_pulse_guard() -> bool:
	_remove_scene_test_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ok: bool = true

	var app_version: String = str(ProjectSettings.get_setting("application/config/version", ""))
	ok = _check(
		app_version == "1.0.0",
		"application/config/version esperado '1.0.0', obtido '%s'." % app_version
	) and ok

	var sample_chars: int = AdapterUtils.measure_text_file_chars("res://data/sample_library.json")
	ok = _check(
		sample_chars > 0,
		"AdapterUtils.measure_text_file_chars('res://data/sample_library.json') retornou %d." % sample_chars
	) and ok

	var loader: OnDemandMediaLoader = OnDemandMediaLoader.new()
	var sample_dir_src: SourceRecord = SourceRecord.new(
		"src_caderno_2017_01",
		"Caderno 2017",
		"notebook_scan",
		2017,
		"2017-08-14",
		"res://data/sample_sources/caderno_2017",
		48,
		"page"
	)
	var page_res: MediaLoadResult = loader.load_item(sample_dir_src, "page:12")
	ok = _check(
		page_res.ok and page_res.kind == "text" and not page_res.text_content.strip_edges().is_empty(),
		"OnDemandMediaLoader falhou ao abrir sample res://dir page:12 (%s: %s)." % [
			page_res.error_code, page_res.error_message
		]
	) and ok

	var sample_csv_src: SourceRecord = SourceRecord.new(
		"src_notion_sonhos_2025",
		"Diário de Sonhos",
		"notion_table",
		2025,
		"2025-11-03",
		"res://data/sample_sources/notion_sonhos/sonhos.csv",
		124,
		"row"
	)
	var row_res: MediaLoadResult = loader.load_item(sample_csv_src, "row:dream_042")
	ok = _check(
		row_res.ok and row_res.kind == "text" and not row_res.text_content.strip_edges().is_empty(),
		"OnDemandMediaLoader falhou ao abrir sample res://csv row:dream_042 (%s: %s)." % [
			row_res.error_code, row_res.error_message
		]
	) and ok
	loader.clear_cache()

	var scene: LibraryVoidScene = _boot_scene_headless()
	ok = _check(
		scene.enter_menger_noclip("manual")
		and not scene._menger_store.has_tuning_fork(),
		"não foi possível entrar no Sub-Acervo sem diapasão."
	) and ok

	scene._trigger_menger_acoustic_pulse()
	ok = _check(
		not scene._menger_rig._pulse_active
		and is_zero_approx(scene._menger_expedition.pulse_cooldown_remaining),
		"_trigger_menger_acoustic_pulse() disparou pulso sem diapasão."
	) and ok

	var shelves_before: bool = scene._has_raised_shelves()
	var q_event: InputEventKey = InputEventKey.new()
	q_event.keycode = KEY_Q
	q_event.pressed = true
	scene._unhandled_input(q_event)
	scene._on_shelf_toggle_requested()
	ok = _check(
		scene._has_raised_shelves() == shelves_before,
		"[Q] ou _on_shelf_toggle_requested() alterou estantes dentro do Sub-Acervo."
	) and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_release_readiness_version_pck_paths_and_pulse_guard deixou nós órfãos."
	) and ok
	_remove_scene_test_files()
	return ok


func test_lote36b_desk_shadow_gpu_opt_and_settings_toggle() -> bool:
	_remove_scene_test_files()
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var ok: bool = true

	# 1. Pré-cálculo de rot_reach na CPU
	var descriptors: Array[Dictionary] = [
		{
			"center": Vector3(0.10, 0.85, -0.10),
			"half_extents": Vector3(0.04, 0.03, 0.05),
			"yaw": 0.65,
			"weight": 0.35,
		},
		{
			"center": Vector3(-0.30, 0.84, 0.15),
			"half_extents": Vector3(0.02, 0.015, 0.06),
			"yaw": -1.10,
			"weight": 0.40,
		},
	]
	var packed: Dictionary = DeskShadowConfig.pack_small_desk_casters(descriptors)
	var rot_reach: PackedVector4Array = packed.get("rot_reach", PackedVector4Array()) as PackedVector4Array
	ok = _check(
		rot_reach.size() == DeskShadowConfig.MAX_SMALL_DESK_CASTERS,
		"rot_reach deve ter tamanho fixo %d." % DeskShadowConfig.MAX_SMALL_DESK_CASTERS
	) and ok
	for i: int in range(descriptors.size()):
		var rr: Vector4 = rot_reach[i]
		ok = _check(
			absf(rr.x * rr.x + rr.y * rr.y - 1.0) < 0.001 and rr.z > 0.0,
			"rot_reach[%d] inválido: esperado cos^2+sin^2==1 e reach_sq>0 (obtido %s)." % [i, str(rr)]
		) and ok
	for i: int in range(descriptors.size(), DeskShadowConfig.MAX_SMALL_DESK_CASTERS):
		ok = _check(
			rot_reach[i] == Vector4.ZERO,
			"slot inativo rot_reach[%d] deveria ser ZERO." % i
		) and ok

	# 2. Auditoria estática dos shaders
	var inc_code: String = FileAccess.get_file_as_string(DeskShadowConfig.DESK_AREA_SHADOW_INC_PATH)
	ok = _check(
		inc_code.contains("uniform vec4 u_small_caster_rot_reach[20];"),
		"desk_area_shadow.gdshaderinc não declara u_small_caster_rot_reach[20]."
	) and ok
	var fn_start: int = inc_code.find("float eval_small_desk_caster_visibility(")
	var fn_end: int = inc_code.find("float eval_desk_area_visibility(")
	var small_fn_body: String = inc_code.substr(fn_start, fn_end - fn_start) if (fn_start >= 0 and fn_end > fn_start) else ""
	ok = _check(
		not small_fn_body.is_empty()
		and not small_fn_body.contains("sin(")
		and not small_fn_body.contains("cos("),
		"eval_small_desk_caster_visibility() não deve conter sin() ou cos()."
	) and ok

	var floor_code: String = FileAccess.get_file_as_string(DeskShadowConfig.VOID_FLOOR_SHADOW_SHADER_PATH)
	var light_start: int = floor_code.find("void light()")
	var light_body: String = floor_code.substr(light_start) if light_start >= 0 else ""
	ok = _check(
		floor_code.count("eval_desk_contact_ao(") == 1
		and not light_body.is_empty()
		and not light_body.contains("eval_desk_contact_ao(")
		and light_body.contains("if (ndotl > 0.0001 && ATTENUATION > 0.0005)"),
		"void_floor_shadow.gdshader deve ter early-out em light() e apenas 1 chamada a eval_desk_contact_ao()."
	) and ok

	# 3. Persistência e default de UserSettings.desk_item_shadows_enabled
	var settings_tmp: UserSettings = UserSettings.new()
	ok = _check(
		settings_tmp.desk_item_shadows_enabled,
		"default de desk_item_shadows_enabled deveria ser true."
	) and ok
	settings_tmp.desk_item_shadows_enabled = false
	var save_err: int = settings_tmp.save_to_path(TEMP_SCENE_SETTINGS_PATH)
	var reloaded: UserSettings = UserSettings.new()
	var load_err: int = reloaded.load_from_path(TEMP_SCENE_SETTINGS_PATH)
	ok = _check(
		save_err == OK and load_err == OK and not reloaded.desk_item_shadows_enabled,
		"roundtrip de desk_item_shadows_enabled=false falhou."
	) and ok
	reloaded.reset_defaults()
	ok = _check(
		reloaded.desk_item_shadows_enabled,
		"reset_defaults() deveria restaurar desk_item_shadows_enabled=true."
	) and ok
	_remove_file(TEMP_SCENE_SETTINGS_PATH)

	# 4. Tradução nos 10 idiomas
	for locale: String in LOCALES:
		Localization.set_locale(locale)
		var translated: String = Localization.t("settings.desk_item_shadows")
		ok = _check(
			not translated.strip_edges().is_empty() and translated != "settings.desk_item_shadows",
			"chave settings.desk_item_shadows ausente ou vazia em %s." % locale
		) and ok
	Localization.set_locale("pt_br")

	# 5. Integração ao vivo na cena e no SettingsPanel
	var scene: LibraryVoidScene = _boot_scene_headless()
	var initial_snap: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	var initial_count: int = int(initial_snap.get("count", 0))
	var initial_rr: PackedVector4Array = initial_snap.get("rot_reach", PackedVector4Array()) as PackedVector4Array
	ok = _check(
		initial_count > 0 and initial_rr.size() == DeskShadowConfig.MAX_SMALL_DESK_CASTERS,
		"estado inicial da cena deveria ter u_small_caster_count > 0 e rot_reach de tamanho 20."
	) and ok

	scene._settings_panel.set_desk_item_shadows_enabled(false)
	var off_snap: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	ok = _check(
		not scene.get_user_settings().desk_item_shadows_enabled
		and int(off_snap.get("count", -1)) == 0
		and int(scene._desk_small_shadow_material.get_shader_parameter("u_small_caster_count")) == 0,
		"desligar desk_item_shadows_enabled deveria zerar imediatamente u_small_caster_count."
	) and ok

	scene._settings_panel.set_desk_item_shadows_enabled(true)
	var on_snap: Dictionary = scene.get_desk_small_shadow_casters_snapshot()
	ok = _check(
		scene.get_user_settings().desk_item_shadows_enabled
		and int(on_snap.get("count", 0)) == initial_count
		and int(scene._desk_small_shadow_material.get_shader_parameter("u_small_caster_count")) == initial_count,
		"reativar desk_item_shadows_enabled deveria restaurar u_small_caster_count."
	) and ok

	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	ok = _check(
		warm_light != null
		and not warm_light.shadow_enabled
		and _count_dynamic_lights(scene) == 1
		and _count_detached_descendants(scene, scene.is_inside_tree()) == 0,
		"orçamento de luz/sombras/árvore violado após alternância do toggle."
	) and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_lote36b_desk_shadow_gpu_opt_and_settings_toggle deixou nós órfãos."
	) and ok
	_remove_scene_test_files()
	Localization.set_locale("pt_br")
	return ok
