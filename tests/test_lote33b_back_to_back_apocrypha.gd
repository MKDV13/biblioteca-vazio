class_name TestLote33bBackToBackApocrypha
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote33b_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote33b_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote33b_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_four_corners_back_to_back_gondola_geometry_and_orientations", "callable": Callable(self, "test_four_corners_back_to_back_gondola_geometry_and_orientations")},
		{"name": "test_apocrypha_second_shelf_on_demand_capacity_slicing", "callable": Callable(self, "test_apocrypha_second_shelf_on_demand_capacity_slicing")},
		{"name": "test_user_overflow_without_east_wing_and_zero_gondola_overlap", "callable": Callable(self, "test_user_overflow_without_east_wing_and_zero_gondola_overlap")},
		{"name": "test_scene_integration_gondola_routing_localization_and_shadows", "callable": Callable(self, "test_scene_integration_gondola_routing_localization_and_shadows")},
		{"name": "test_hd4000_budget_and_clean_teardown", "callable": Callable(self, "test_hd4000_budget_and_clean_teardown")},
	]


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(fs_path):
		DirAccess.remove_absolute(fs_path)
	for suffix: String in [CatalogRepository.BACKUP_SUFFIX, CatalogRepository.TEMP_SUFFIX]:
		var extra_path: String = fs_path + suffix
		if FileAccess.file_exists(extra_path):
			DirAccess.remove_absolute(extra_path)


func _build_fixture_snapshot(shelf_count: int) -> CatalogSnapshot:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(shelf_count):
		var source_id: String = "src_l33b_%02d" % i
		sources.append(SourceRecord.new(
			source_id,
			"Volume %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-28",
			"user://inexistente_l33b_%02d.pdf" % i,
			1,
			"page",
			"#714030"
		))
		anchors.append(AnchorRecord.new(
			"anc_l33b_%02d_1" % i,
			source_id,
			"page:1",
			"Página de teste %02d" % (i + 1),
			"2026-12-28",
			"Conteúdo temporário da suíte Lote 33B.",
			["lote33b"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l33b_fixture", "2026-12-28T00:00:00Z", sources, anchors)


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
	while not scene._shelf_cascade_projections.is_empty() and guard < 300:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _slot_obb_corners_xz(slot: Dictionary) -> Array[Vector2]:
	var transform: Transform3D = slot.get("transform", Transform3D.IDENTITY) as Transform3D
	var half_width: float = ShelfBlock.SHELF_WIDTH * 0.5
	var half_depth: float = ShelfBlock.SHELF_DEPTH * 0.5
	var corners: Array[Vector2] = []
	for local_point: Vector3 in [
		Vector3(-half_width, 0.0, -half_depth),
		Vector3(half_width, 0.0, -half_depth),
		Vector3(half_width, 0.0, half_depth),
		Vector3(-half_width, 0.0, half_depth),
	]:
		var world_point: Vector3 = transform * local_point
		corners.append(Vector2(world_point.x, world_point.z))
	return corners


func _obbs_overlap_2d(first: Array[Vector2], second: Array[Vector2]) -> bool:
	for polygon: Array[Vector2] in [first, second]:
		for index: int in range(polygon.size()):
			var edge: Vector2 = polygon[(index + 1) % polygon.size()] - polygon[index]
			var axis: Vector2 = Vector2(-edge.y, edge.x).normalized()
			var min_first: float = INF
			var max_first: float = -INF
			var min_second: float = INF
			var max_second: float = -INF
			for point: Vector2 in first:
				min_first = minf(min_first, point.dot(axis))
				max_first = maxf(max_first, point.dot(axis))
			for point: Vector2 in second:
				min_second = minf(min_second, point.dot(axis))
				max_second = maxf(max_second, point.dot(axis))
			if max_first <= min_second + 0.001 or max_second <= min_first + 0.001:
				return false
	return true


func test_four_corners_back_to_back_gondola_geometry_and_orientations() -> bool:
	var expected: Dictionary = {
		"history": {
			"corner": "northeast",
			"slot0": Vector3(9.30, 0.0, -2.93),
			"slot1": Vector3(9.30, 0.0, -3.37),
			"front0": Vector3(0.0, 0.0, 1.0),
			"front1": Vector3(0.0, 0.0, -1.0),
		},
		"curiosities": {
			"corner": "southeast",
			"slot0": Vector3(9.30, 0.0, 2.93),
			"slot1": Vector3(9.30, 0.0, 3.37),
			"front0": Vector3(0.0, 0.0, -1.0),
			"front1": Vector3(0.0, 0.0, 1.0),
		},
		"events": {
			"corner": "southwest",
			"slot0": Vector3(-9.30, 0.0, 2.93),
			"slot1": Vector3(-9.30, 0.0, 3.37),
			"front0": Vector3(0.0, 0.0, -1.0),
			"front1": Vector3(0.0, 0.0, 1.0),
		},
		"misc": {
			"corner": "northwest",
			"slot0": Vector3(-9.30, 0.0, -2.93),
			"slot1": Vector3(-9.30, 0.0, -3.37),
			"front0": Vector3(0.0, 0.0, 1.0),
			"front1": Vector3(0.0, 0.0, -1.0),
		},
	}
	var ok: bool = true
	for category_value: Variant in expected.keys():
		var category: String = str(category_value)
		var expected_data: Dictionary = expected[category] as Dictionary
		var positions: Array[Vector3] = [
			expected_data["slot0"] as Vector3,
			expected_data["slot1"] as Vector3,
		]
		var expected_fronts: Array[Vector3] = [
			expected_data["front0"] as Vector3,
			expected_data["front1"] as Vector3,
		]
		var actual_slots: Array[Dictionary] = []
		for wing_slot: int in range(TaygetaArchitecture.APOCRYPHA_GONDOLA_SLOTS_PER_CORNER):
			var descriptor: Dictionary = TaygetaArchitecture.compute_apocrypha_wing_slot(category, wing_slot)
			actual_slots.append(descriptor)
			var position: Vector3 = descriptor["position"] as Vector3
			var transform: Transform3D = descriptor["transform"] as Transform3D
			var front: Vector3 = (-transform.basis.z).normalized()
			if not position.is_equal_approx(positions[wing_slot]):
				printerr("  [33B] %s slot %d fora da posição esperada: %s." % [category, wing_slot, str(position)])
				ok = false
			if front.dot(expected_fronts[wing_slot]) < 0.999:
				printerr("  [33B] %s slot %d com frente local -Z incorreta: %s." % [category, wing_slot, str(front)])
				ok = false
			if bool(descriptor.get("summonable", true)) or int(descriptor.get("elevation_tier", -1)) != 0:
				printerr("  [33B] %s slot %d deve ser fixo e térreo." % [category, wing_slot])
				ok = false
			if str(descriptor.get("apocrypha_corner", "")) != str(expected_data["corner"]):
				printerr("  [33B] %s slot %d não contém metadado do canto." % [category, wing_slot])
				ok = false
			if int(descriptor.get("apocrypha_wing_slot", -1)) != wing_slot:
				printerr("  [33B] %s slot %d não contém metadado do slot." % [category, wing_slot])
				ok = false
		var center_distance: float = (actual_slots[0]["position"] as Vector3).distance_to(actual_slots[1]["position"] as Vector3)
		if absf(center_distance - 0.44) > 0.001 or absf(center_distance - ShelfBlock.SHELF_DEPTH - 0.02) > 0.001:
			printerr("  [33B] %s gôndolas deveriam ficar a 0.44 m, obtido %.3f." % [category, center_distance])
			ok = false
	return ok


func test_apocrypha_second_shelf_on_demand_capacity_slicing() -> bool:
	var store: ApocryphaStateStore = ApocryphaStateStore.new()
	store.mark_discovered("apoc_ledger_01", 1)
	store.mark_discovered("apoc_ledger_02", 2)
	var two_book_projections: Array[ShelfProjection] = store.build_apocrypha_shelf_projections(2)
	if two_book_projections.size() != 1:
		printerr("  [33B] Dois livros devem caber em uma projeção, obtido %d." % two_book_projections.size())
		return false
	if two_book_projections[0].shelf_id != "apocrypha:history" or ApocryphaStateStore.get_projection_wing_slot_index(two_book_projections[0]) != 0:
		printerr("  [33B] A projeção primária não usa ID/category ou wing slot 0.")
		return false

	store.mark_discovered("apoc_ledger_03", 3)
	var three_book_projections: Array[ShelfProjection] = store.build_apocrypha_shelf_projections(2)
	if three_book_projections.size() != 2:
		printerr("  [33B] Três livros devem gerar duas projeções, obtido %d." % three_book_projections.size())
		return false
	if three_book_projections[0].shelf_id != "apocrypha:history" or ApocryphaStateStore.get_projection_wing_slot_index(three_book_projections[0]) != 0:
		printerr("  [33B] A projeção primária deve usar slot 0.")
		return false
	if three_book_projections[1].shelf_id != "apocrypha:history_2" or ApocryphaStateStore.get_projection_wing_slot_index(three_book_projections[1]) != 1:
		printerr("  [33B] A projeção secundária deve usar ID _2 e slot 1.")
		return false
	if not three_book_projections[1].title.ends_with(" II"):
		printerr("  [33B] O título da segunda projeção deve terminar com ' II'.")
		return false
	return true


func test_user_overflow_without_east_wing_and_zero_gondola_overlap() -> bool:
	var organic_tier: Dictionary = TaygetaArchitecture.compute_growth_tier(34, 0, TaygetaArchitecture.MODE_ORGANIC)
	var organic_slots: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(34, organic_tier, 42)
	var tier_3_info: Dictionary = TaygetaArchitecture.compute_growth_tier(34, 0, TaygetaArchitecture.MODE_TIER_3)
	var tier_3_slots: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(34, tier_3_info, 42)
	var ok: bool = true
	if organic_slots.size() != 34 or tier_3_slots.size() != 34:
		printerr("  [33B] Esperadas 34 vagas em organic e tier_3.")
		return false
	if int(organic_tier["tier"]) != 3 or int(tier_3_info["tier"]) != 3:
		printerr("  [33B] Fixture de 34 estantes deveria estar no Tier 3.")
		ok = false
	for index: int in range(16):
		var organic_pos: Vector3 = organic_slots[index]["position"] as Vector3
		var tier_3_pos: Vector3 = tier_3_slots[index]["position"] as Vector3
		if (
			absf(Vector2(organic_pos.x, organic_pos.z).length() - 7.00) > 0.01
			or absf(Vector2(tier_3_pos.x, tier_3_pos.z).length() - 7.00) > 0.01
			or int(organic_slots[index]["ring_index"]) != 0
			or int(tier_3_slots[index]["ring_index"]) != 0
			or int(organic_slots[index]["elevation_tier"]) != 0
			or int(tier_3_slots[index]["elevation_tier"]) != 0
			or bool(organic_slots[index]["summonable"])
			or bool(tier_3_slots[index]["summonable"])
		):
			printerr("  [33B] Slot interno %d deveria permanecer em R=7.00 m." % index)
			ok = false
	for index: int in range(16, 32):
		var slot: Dictionary = organic_slots[index]
		var position: Vector3 = slot["position"] as Vector3
		var radius: float = Vector2(position.x, position.z).length()
		if int(slot["ring_index"]) != 2 or int(slot["elevation_tier"]) != 0 or bool(slot["summonable"]) or absf(position.y) > 0.001 or radius < 12.89:
			printerr("  [33B] organic slot %d deveria ocupar o perímetro térreo." % index)
			ok = false
	for index: int in range(32, 34):
		if int(organic_slots[index]["elevation_tier"]) < 1 or not bool(organic_slots[index]["summonable"]):
			printerr("  [33B] organic slot %d deveria estar elevado e ser convocável." % index)
			ok = false
	for index: int in range(16, 34):
		if int(tier_3_slots[index]["elevation_tier"]) < 1 or not bool(tier_3_slots[index]["summonable"]):
			printerr("  [33B] tier_3 slot %d deveria estar elevado e ser convocável." % index)
			ok = false

	var tier_0_at_16: Dictionary = TaygetaArchitecture.compute_growth_tier(16, 0, TaygetaArchitecture.MODE_TIER_0)
	var tier_0_at_17: Dictionary = TaygetaArchitecture.compute_growth_tier(17, 0, TaygetaArchitecture.MODE_TIER_0)
	if not is_equal_approx(float(tier_0_at_16["arena_radius"]), TaygetaArchitecture.TIER_0_ARENA_RADIUS):
		printerr("  [33B] tier_0 com 16 estantes deveria manter o raio inicial.")
		ok = false
	if not is_equal_approx(float(tier_0_at_17["arena_radius"]), TaygetaArchitecture.TIER_0_PERIMETER_ARENA_RADIUS):
		printerr("  [33B] tier_0 deveria expandir para R=14.40 ao ultrapassar 16 estantes.")
		ok = false

	var ground_user_slots: Array[Dictionary] = organic_slots.slice(0, 32)
	var gondola_slots: Array[Dictionary] = []
	for category: String in ["history", "curiosities", "events", "misc"]:
		for wing_slot: int in range(TaygetaArchitecture.APOCRYPHA_GONDOLA_SLOTS_PER_CORNER):
			gondola_slots.append(TaygetaArchitecture.compute_apocrypha_wing_slot(category, wing_slot))
	for user_slot: Dictionary in ground_user_slots:
		var user_position: Vector3 = user_slot["position"] as Vector3
		var user_obb: Array[Vector2] = _slot_obb_corners_xz(user_slot)
		for gondola_slot: Dictionary in gondola_slots:
			var gondola_position: Vector3 = gondola_slot["position"] as Vector3
			if user_position.distance_to(gondola_position) < 2.15:
				printerr("  [33B] Vaga de usuário e gôndola ficaram a menos de 2.15 m.")
				ok = false
			if _obbs_overlap_2d(user_obb, _slot_obb_corners_xz(gondola_slot)):
				printerr("  [33B] OBB de estante de usuário sobrepõe uma vaga de gôndola Ø.")
				ok = false
	return ok


func test_scene_integration_gondola_routing_localization_and_shadows() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	scene._snapshot = _build_fixture_snapshot(1)
	var user_projections: Array[ShelfProjection] = ShelfQuery.build_all_shelves(
		scene._snapshot,
		"by_source",
		LibraryVoidScene.MAX_SHELVES
	)
	var store: ApocryphaStateStore = scene.get_apocrypha_store()
	store.mark_discovered("apoc_ledger_01", 1)
	store.mark_discovered("apoc_ledger_02", 2)
	store.mark_discovered("apoc_ledger_03", 3)
	var apocrypha_projections: Array[ShelfProjection] = store.build_apocrypha_shelf_projections(1)
	if user_projections.size() != 1 or apocrypha_projections.size() != 2:
		printerr("  [33B] Fixtures deveriam produzir uma estante de usuário e duas apócrifas.")
		_dispose_scene_headless(scene)
		return false
	var projections: Array[ShelfProjection] = user_projections.duplicate()
	projections.append_array(apocrypha_projections)
	var descriptors: Array[Dictionary] = scene._compute_slot_descriptors_for_projections(projections)
	scene._present_projections(projections, "Lote 33B")
	_flush_shelf_cascade(scene)
	if scene._active_shelves.size() != 3:
		printerr("  [33B] Cena deveria erguer uma estante de usuário e duas Ø.")
		ok = false
	else:
		var user_shelf: ShelfBlock = scene._active_shelves[0]
		var user_expected_slots: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(
			1,
			scene._current_architecture_tier_info,
			LibraryVoidScene.LAYOUT_SEED
		)
		var user_expected: Vector3 = user_expected_slots[0]["position"] as Vector3
		if not user_shelf.position.is_equal_approx(user_expected):
			printerr("  [33B] Roteamento das gôndolas deslocou a estante de usuário.")
			ok = false
		for apoc_index: int in range(2):
			var shelf: ShelfBlock = scene._active_shelves[apoc_index + 1]
			var expected_descriptor: Dictionary = TaygetaArchitecture.compute_apocrypha_wing_slot(
				"history",
				apoc_index
			)
			var expected_position: Vector3 = expected_descriptor["position"] as Vector3
			if not shelf.position.is_equal_approx(expected_position):
				printerr("  [33B] Estante apócrifa slot %d não foi posicionada pela gôndola." % apoc_index)
				ok = false
			if shelf.get_elevation_tier() != 0 or shelf.is_distant_or_elevated():
				printerr("  [33B] Estante apócrifa slot %d deve permanecer fixa no térreo." % apoc_index)
				ok = false

		scene.refresh_localization()
		if not scene._active_shelves[2].projection.title.ends_with(" II"):
			printerr("  [33B] refresh_localization() removeu o sufixo da segunda estante.")
			ok = false
		if scene.get_shelf_shadow_count() != 3:
			printerr("  [33B] Esperadas sombras térreas para a estante de usuário e duas Ø, obtido %d." % scene.get_shelf_shadow_count())
			ok = false
		else:
			for apoc_index: int in range(2):
				var shadow: Transform3D = scene.get_shelf_shadow_transform(apoc_index + 1)
				var apoc_position: Vector3 = scene._active_shelves[apoc_index + 1].position
				if absf(shadow.origin.x - apoc_position.x) > 0.001 or absf(shadow.origin.z - apoc_position.z) > 0.001:
					printerr("  [33B] Sombra da estante apócrifa slot %d ausente do layout." % apoc_index)
					ok = false
	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_hd4000_budget_and_clean_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var ok: bool = true
	var orphan_count_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var wall_image: Image = ProceduralTextureBakery.create_taygeta_bookshelf_wall_image(256, 42)
	if wall_image == null or wall_image.is_compressed():
		printerr("  [33B] Textura procedural não pode estar ausente/comprimida (COMPRESS_S3TC proibido).")
		ok = false

	var scene: LibraryVoidScene = _boot_scene_headless()
	if _count_dynamic_lights(scene) != 1:
		printerr("  [33B] Cena deve manter dynamic_light_count == 1.")
		ok = false
	var light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	if light == null or light.shadow_enabled:
		printerr("  [33B] WarmDeskLight deve existir com shadow_enabled == false.")
		ok = false
	_dispose_scene_headless(scene)
	if is_instance_valid(scene):
		printerr("  [33B] A cena permaneceu válida após teardown.")
		ok = false
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var orphan_count_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphan_count_after > orphan_count_before:
		printerr("  [33B] Nós órfãos após teardown: %d -> %d." % [orphan_count_before, orphan_count_after])
		ok = false
	return ok
