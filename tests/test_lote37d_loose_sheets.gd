class_name TestLote37dLooseSheets
extends RefCounted

const LOCALES: Array[String] = [
	"de", "en", "es", "fr", "it", "pl", "pt_br", "ru", "tr", "uk",
]
const TMP_SETTINGS_PATH: String = "user://tmp_test_lote37d_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote37d_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote37d_apocrypha.json"
const TMP_MENGER_PATH: String = "user://tmp_test_lote37d_menger.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_loose_sheet_presentation_desk_lectern_and_thin_shadow", "callable": Callable(self, "test_loose_sheet_presentation_desk_lectern_and_thin_shadow")},
		{"name": "test_codex_and_bound_book_proportions_no_crush", "callable": Callable(self, "test_codex_and_bound_book_proportions_no_crush")},
		{"name": "test_loose_sheet_paging_transitions_labels_and_live_i18n", "callable": Callable(self, "test_loose_sheet_paging_transitions_labels_and_live_i18n")},
		{"name": "test_loose_sheet_reader_2d_sync_and_hd4000_budget", "callable": Callable(self, "test_loose_sheet_reader_2d_sync_and_hd4000_budget")},
	]


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	printerr("  [37D] %s" % message)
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


func test_loose_sheet_presentation_desk_lectern_and_thin_shadow() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	ok = _check(
		MengerRelicCatalog.is_loose_sheet_relic(MengerRelicCatalog.ID_SLIP_01)
		and MengerRelicCatalog.is_loose_sheet_relic(MengerRelicCatalog.ID_SLIP_02)
		and not MengerRelicCatalog.is_loose_sheet_relic(MengerRelicCatalog.ID_CODEX),
		"classificação is_loose_sheet_relic() divergiu para fichas/códice."
	) and ok

	for slip_id: String in [MengerRelicCatalog.ID_SLIP_01, MengerRelicCatalog.ID_SLIP_02]:
		var book_def: Dictionary = MengerRelicCatalog.build_readable_book_def(slip_id)
		ok = _check(
			str(book_def.get("presentation_mode", "")) == MengerRelicCatalog.PRESENTATION_LOOSE_SHEET
			and bool(book_def.get("is_loose_sheet", false)),
			"book_def de %s deveria expor presentation_mode='loose_sheet'." % slip_id
		) and ok

		var opened: bool = scene.open_apocryphal_book_on_desk(slip_id)
		var rig: DeskBookRig = scene._desk_book_rig
		var book_root: Node3D = rig.get_node_or_null("DeskBookRoot") as Node3D
		var loose_root: Node3D = rig.get_node_or_null("LooseSheetRoot") as Node3D
		var flat_caster: Dictionary = scene._compute_desk_caster_book(true)
		ok = _check(
			opened
			and rig.is_loose_sheet_mode()
			and book_root != null and not book_root.visible
			and loose_root != null and loose_root.visible
			and rig.get_loose_sheet_count() == 2
			and rig.get_book_page_width() >= 0.14
			and rig.get_book_page_depth() >= 0.20
			and float(flat_caster.get("height", 1.0)) < 0.015,
			"apresentação loose_sheet inválida na mesa para %s (count=%d, w=%.3f, d=%.3f, shadow_h=%.4f)." % [
				slip_id,
				rig.get_loose_sheet_count(),
				rig.get_book_page_width(),
				rig.get_book_page_depth(),
				float(flat_caster.get("height", 1.0)),
			]
		) and ok

		var sbox: Dictionary = rig.get_desk_shadow_box()
		ok = _check(
			float(sbox.get("height", 1.0)) < 0.01
			and float(sbox.get("half_x", 0.0)) >= 0.07
			and float(sbox.get("half_z", 0.0)) >= 0.10,
			"get_desk_shadow_box() em loose_sheet não reportou papel fino: %s." % str(sbox)
		) and ok

		scene.set_lectern_pulled(true, false, false)
		ok = _check(
			rig.get_reading_tilt_rad() > 0.35
			and loose_root != null and loose_root.visible
			and book_root != null and not book_root.visible,
			"atril não inclinou corretamente o maço de folhas soltas de %s (tilt=%.3f)." % [slip_id, rig.get_reading_tilt_rad()]
		) and ok
		scene.set_lectern_pulled(false, false, false)
		scene._close_desk_book_animated()

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_loose_sheet_presentation_desk_lectern_and_thin_shadow deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_codex_and_bound_book_proportions_no_crush() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var codex_def: Dictionary = MengerRelicCatalog.build_readable_book_def(MengerRelicCatalog.ID_CODEX)
	ok = _check(
		str(codex_def.get("presentation_mode", "")) == MengerRelicCatalog.PRESENTATION_BOUND_BOOK
		and not bool(codex_def.get("is_loose_sheet", true)),
		"book_def do Códice deveria expor presentation_mode='bound_book'."
	) and ok

	ok = _check(scene.open_apocryphal_book_on_desk(MengerRelicCatalog.ID_CODEX), "falha ao abrir o Códice na mesa.") and ok
	var rig: DeskBookRig = scene._desk_book_rig
	var book_root: Node3D = rig.get_node_or_null("DeskBookRoot") as Node3D
	var loose_root: Node3D = rig.get_node_or_null("LooseSheetRoot") as Node3D
	var codex_caster: Dictionary = scene._compute_desk_caster_book(true)
	ok = _check(
		not rig.is_loose_sheet_mode()
		and book_root != null and book_root.visible
		and loose_root != null and not loose_root.visible
		and rig.get_book_page_width() >= 0.10
		and rig.get_book_page_width() > rig.get_left_pages_thickness()
		and rig.get_book_page_width() > rig.get_right_pages_thickness()
		and is_equal_approx(float(codex_caster.get("height", 0.0)), 0.055),
		"Códice abriu com proporção inválida (w=%.3f, l=%.3f, r=%.3f, shadow_h=%.3f)." % [
			rig.get_book_page_width(),
			rig.get_left_pages_thickness(),
			rig.get_right_pages_thickness(),
			float(codex_caster.get("height", 0.0)),
		]
	) and ok

	scene.set_lectern_pulled(true, false, false)
	ok = _check(
		rig.get_reading_tilt_rad() > 0.35
		and rig.get_book_page_width() >= 0.10
		and rig.get_book_page_width() > rig.get_left_pages_thickness(),
		"Códice no atril perdeu proporção válida."
	) and ok
	scene.set_lectern_pulled(false, false, false)
	scene._close_desk_book_animated()

	# Livro normal (apócrifo) também mantém proporção realista encadernada
	ok = _check(scene.open_apocryphal_book_on_desk("apoc_curio_menger"), "falha ao abrir apoc_curio_menger.") and ok
	ok = _check(
		not rig.is_loose_sheet_mode()
		and rig.get_book_page_width() >= 0.10
		and rig.get_book_page_width() > rig.get_left_pages_thickness()
		and rig.get_book_page_width() > rig.get_right_pages_thickness(),
		"livro apócrifo abriu com proporção inválida."
	) and ok
	scene._close_desk_book_animated()

	# Guarda defensiva contra eixos X/Z invertidos em DeskBookRig.set_book_dimensions()
	var probe_rig: DeskBookRig = DeskBookRig.new()
	probe_rig._ready()
	probe_rig.set_book_dimensions(Vector3(0.20, 0.28, 0.032), 4)
	ok = _check(
		probe_rig.get_book_page_width() >= 0.10
		and probe_rig.get_book_page_width() > probe_rig.get_left_pages_thickness()
		and probe_rig.get_book_page_width() > probe_rig.get_right_pages_thickness(),
		"guarda de eixos invertidos falhou (w=%.3f, l=%.3f, r=%.3f)." % [
			probe_rig.get_book_page_width(),
			probe_rig.get_left_pages_thickness(),
			probe_rig.get_right_pages_thickness(),
		]
	) and ok
	probe_rig.free()

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_codex_and_bound_book_proportions_no_crush deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_loose_sheet_paging_transitions_labels_and_live_i18n() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	ok = _check(scene.open_apocryphal_book_on_desk(MengerRelicCatalog.ID_SLIP_01), "falha ao abrir menger_slip_01.") and ok
	var rig: DeskBookRig = scene._desk_book_rig
	var active_pivot: Node3D = rig.get_node_or_null("LooseSheetRoot/ActiveSheetPivot") as Node3D

	var front_lbl: Label3D = rig.get_loose_sheet_front_label()
	var back_lbl: Label3D = rig.get_loose_sheet_back_label()
	for lbl: Label3D in [front_lbl, back_lbl]:
		ok = _check(
			lbl != null
			and lbl.shaded
			and lbl.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and not lbl.double_sided
			and lbl.alpha_cut == Label3D.ALPHA_CUT_DISABLED
			and lbl.outline_size == 0
			and lbl.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART
			and lbl.font != null,
			"propriedades obrigatórias do Label3D da folha solta divergiram."
		) and ok

	var expected_p1: String = Localization.t("menger.relic.menger_slip_01.page_1")
	var expected_p2: String = Localization.t("menger.relic.menger_slip_01.page_2")
	var expected_p3: String = Localization.t("menger.relic.menger_slip_01.page_3")

	ok = _check(
		scene._book_anim_state.item_index == 0
		and scene._hud._desk_position_label.text == "Pág. 1 / 3"
		and scene._hud._desk_prev_button.disabled
		and not scene._hud._desk_next_button.disabled
		and rig.get_loose_sheet_active_face_label() == front_lbl
		and front_lbl.text.contains(expected_p1)
		and absf(active_pivot.rotation.z) < 0.001,
		"estado inicial da Pág. 1 / 3 divergiu (hud='%s')." % scene._hud._desk_position_label.text
	) and ok

	# 1 -> 2 (frente -> verso da folha 0)
	scene._on_desk_page_turn_requested(1)
	ok = _check(
		scene._book_anim_state.item_index == 1
		and scene._hud._desk_position_label.text == "Pág. 2 / 3"
		and rig.get_loose_sheet_last_transition() == "flip_front_to_back"
		and absf(active_pivot.rotation.z - PI) < 0.001
		and rig.get_loose_sheet_active_face_label() == back_lbl
		and back_lbl.text.contains(expected_p2),
		"virada 1 -> 2 divergiu (idx=%d, hud='%s', tr='%s', rot_z=%.3f)." % [
			scene._book_anim_state.item_index,
			scene._hud._desk_position_label.text,
			rig.get_loose_sheet_last_transition(),
			active_pivot.rotation.z,
		]
	) and ok

	# 2 -> 3 (troca para folha 1)
	scene._on_desk_page_turn_requested(1)
	ok = _check(
		scene._book_anim_state.item_index == 2
		and scene._hud._desk_position_label.text == "Pág. 3 / 3"
		and rig.get_loose_sheet_last_transition() == "swap_next"
		and absf(active_pivot.rotation.z) < 0.001
		and scene._hud._desk_next_button.disabled
		and rig.get_loose_sheet_active_face_label() == front_lbl
		and front_lbl.text.contains(expected_p3),
		"troca 2 -> 3 divergiu (idx=%d, hud='%s', tr='%s', rot_z=%.3f)." % [
			scene._book_anim_state.item_index,
			scene._hud._desk_position_label.text,
			rig.get_loose_sheet_last_transition(),
			active_pivot.rotation.z,
		]
	) and ok

	# 3 -> 2 -> 1 (retorno limpo)
	scene._on_desk_page_turn_requested(-1)
	ok = _check(
		scene._book_anim_state.item_index == 1
		and scene._hud._desk_position_label.text == "Pág. 2 / 3"
		and rig.get_loose_sheet_last_transition() == "swap_prev"
		and absf(active_pivot.rotation.z - PI) < 0.001,
		"retorno 3 -> 2 divergiu (idx=%d, hud='%s', tr='%s')." % [
			scene._book_anim_state.item_index,
			scene._hud._desk_position_label.text,
			rig.get_loose_sheet_last_transition(),
		]
	) and ok

	scene._on_desk_page_turn_requested(-1)
	ok = _check(
		scene._book_anim_state.item_index == 0
		and scene._hud._desk_position_label.text == "Pág. 1 / 3"
		and rig.get_loose_sheet_last_transition() == "flip_back_to_front"
		and absf(active_pivot.rotation.z) < 0.001,
		"retorno 2 -> 1 divergiu (idx=%d, hud='%s', tr='%s')." % [
			scene._book_anim_state.item_index,
			scene._hud._desk_position_label.text,
			rig.get_loose_sheet_last_transition(),
		]
	) and ok

	# Reentrância rápida em play_loose_sheet_transition() sem corromper transform
	rig.play_loose_sheet_transition(0, 1)
	rig.play_loose_sheet_transition(1, 2)
	rig.play_loose_sheet_transition(2, 1)
	rig.play_loose_sheet_transition(1, 0)
	ok = _check(
		rig.get_loose_sheet_current_page() == 0
		and absf(active_pivot.rotation.x) < 0.001
		and absf(active_pivot.rotation.z) < 0.001
		and absf(active_pivot.position.x) < 0.001,
		"transições rápidas deixaram transform corrompido (pos=%s, rot=%s)." % [
			str(active_pivot.position),
			str(active_pivot.rotation),
		]
	) and ok

	# Troca ao vivo de idioma: pt_br -> en -> ru -> pt_br
	var pt_text: String = rig.get_loose_sheet_active_face_label().text
	Localization.set_locale("en")
	scene.refresh_localization()
	var en_text: String = rig.get_loose_sheet_active_face_label().text
	Localization.set_locale("ru")
	scene.refresh_localization()
	var ru_text: String = rig.get_loose_sheet_active_face_label().text
	ok = _check(
		en_text != pt_text
		and ru_text != en_text
		and en_text.contains(Localization.t("menger.relic.menger_slip_01.page_1")) == false
		and ru_text.contains(Localization.t("menger.relic.menger_slip_01.page_1")),
		"refresh_localization() não atualizou Label3D ao vivo entre pt_br/en/ru."
	) and ok

	# Auto-ajuste determinístico dentro das bordas da folha nos 10 idiomas
	var usable_w: float = DeskBookRig.LOOSE_SHEET_WIDTH - 2.0 * DeskBookRig.LOOSE_SHEET_MARGIN_X
	for locale: String in LOCALES:
		Localization.set_locale(locale)
		scene.refresh_localization()
		var lbl_check: Label3D = rig.get_loose_sheet_active_face_label()
		var world_w: float = lbl_check.width * lbl_check.pixel_size
		ok = _check(
			lbl_check.pixel_size >= DeskBookRig.LOOSE_SHEET_MIN_PIXEL_SIZE - 0.00001
			and lbl_check.pixel_size <= DeskBookRig.LOOSE_SHEET_BASE_PIXEL_SIZE + 0.00001
			and absf(world_w - usable_w) < 0.002
			and lbl_check.text.contains(Localization.t("menger.relic.menger_slip_01.page_1")),
			"ajuste de Label3D inválido no locale %s (px=%.5f, world_w=%.4f vs usable=%.4f)." % [
				locale,
				lbl_check.pixel_size,
				world_w,
				usable_w,
			]
		) and ok

	Localization.set_locale("pt_br")
	scene.refresh_localization()
	scene._close_desk_book_animated()
	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_loose_sheet_paging_transitions_labels_and_live_i18n deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_loose_sheet_reader_2d_sync_and_hd4000_budget() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	ok = _check(scene.open_apocryphal_book_on_desk(MengerRelicCatalog.ID_SLIP_01), "falha ao abrir menger_slip_01.") and ok
	scene._on_desk_page_turn_requested(1)
	ok = _check(scene._book_anim_state.item_index == 1, "não avançou para página 2 (idx=1).") and ok

	scene._open_current_book_in_reader_2d()
	var reader: BookReaderPanel = scene._reader_panel
	ok = _check(
		reader != null
		and reader.visible
		and reader.get_current_item_index() == 1
		and not reader._fallback_panel.visible
		and reader._text_view.text.contains(Localization.t("menger.relic.menger_slip_01.page_2")),
		"Leitor 2D não abriu sincronizado na página 2 da ficha."
	) and ok

	reader._select_item(2)
	ok = _check(
		reader.get_current_item_index() == 2
		and not reader._fallback_panel.visible
		and reader._text_view.text.contains(Localization.t("menger.relic.menger_slip_01.page_3")),
		"navegação para página 3 no Leitor 2D falhou."
	) and ok

	reader.close_reader()
	var rig: DeskBookRig = scene._desk_book_rig
	ok = _check(
		not reader.visible
		and scene._book_anim_state.state == BookAnimationState.State.OPEN_ON_DESK
		and scene._book_anim_state.item_index == 2
		and scene._hud._desk_position_label.text == "Pág. 3 / 3"
		and rig.is_loose_sheet_mode()
		and rig.get_loose_sheet_current_page() == 2
		and rig.get_loose_sheet_active_face_label().text.contains(Localization.t("menger.relic.menger_slip_01.page_3")),
		"fechar Leitor 2D não retornou limpo para a ficha na mesa sincronizada na Pág. 3 / 3."
	) and ok

	scene._close_desk_book_animated()

	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	ok = _check(
		warm_light != null
		and not warm_light.shadow_enabled
		and _count_dynamic_lights(scene) == 1,
		"orçamento de luz/sombra HD4000 violado."
	) and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_loose_sheet_reader_2d_sync_and_hd4000_budget deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok
