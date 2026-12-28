class_name TestLote32gCircularFloorplanLayout
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote32g_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote32g_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote32g_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_circular_floorplan_quadrants_cardinal_corridors_and_east_wing", "callable": Callable(self, "test_circular_floorplan_quadrants_cardinal_corridors_and_east_wing")},
		{"name": "test_apocrypha_west_wing_dedicated_fixed_and_direct_clickable", "callable": Callable(self, "test_apocrypha_west_wing_dedicated_fixed_and_direct_clickable")},
		{"name": "test_organic_open_ground_and_perimeter_vs_pure_taygeta_closed_ground", "callable": Callable(self, "test_organic_open_ground_and_perimeter_vs_pure_taygeta_closed_ground")},
		{"name": "test_scene_integration_direct_ground_clicks_summon_elevated_and_runtime_mode_switch", "callable": Callable(self, "test_scene_integration_direct_ground_clicks_summon_elevated_and_runtime_mode_switch")},
		{"name": "test_header_label_depth_hygiene_and_warm_desk_light_calibration", "callable": Callable(self, "test_header_label_depth_hygiene_and_warm_desk_light_calibration")},
		{"name": "test_hd4000_budget_and_zero_orphan_teardown", "callable": Callable(self, "test_hd4000_budget_and_zero_orphan_teardown")},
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


func _build_fixture_snapshot(shelf_count: int) -> CatalogSnapshot:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(shelf_count):
		var sid: String = "src_l32g_%02d" % i
		sources.append(SourceRecord.new(
			sid,
			"Tomo %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-27",
			"user://inexistente_l32g_%02d.pdf" % i,
			2,
			"page",
			"#7A3B2E"
		))
		anchors.append(AnchorRecord.new(
			"anc_l32g_%02d_1" % i,
			sid,
			"page:1",
			"Página 1 (%02d)" % (i + 1),
			"2026-12-27",
			"Conteúdo de teste Lote 32G.",
			["lote32g"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l32g_fixture", "2026-12-27T00:00:00Z", sources, anchors)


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
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _count_physics_colliders(node: Node) -> int:
	var count: int = 1 if (node is CollisionShape3D or node is PhysicsBody3D) else 0
	for child: Node in node.get_children():
		count += _count_physics_colliders(child)
	return count


func _count_renderable_nodes(node: Node) -> int:
	var count: int = 1 if (node is MeshInstance3D or node is MultiMeshInstance3D) else 0
	for child: Node in node.get_children():
		count += _count_renderable_nodes(child)
	return count


func _slot_obb_corners_xz(slot: Dictionary, half_w: float = ShelfBlock.SHELF_WIDTH * 0.5, half_d: float = ShelfBlock.SHELF_DEPTH * 0.5) -> Array[Vector2]:
	var xf: Transform3D = slot.get("transform", Transform3D.IDENTITY) as Transform3D
	var locals: Array[Vector3] = [
		Vector3(-half_w, 0.0, -half_d),
		Vector3(half_w, 0.0, -half_d),
		Vector3(half_w, 0.0, half_d),
		Vector3(-half_w, 0.0, half_d),
	]
	var corners: Array[Vector2] = []
	for lp: Vector3 in locals:
		var wp: Vector3 = xf * lp
		corners.append(Vector2(wp.x, wp.z))
	return corners


func _obbs_overlap_2d(a: Array[Vector2], b: Array[Vector2]) -> bool:
	var polys: Array[Array] = [a, b]
	for poly: Array in polys:
		for i: int in range(poly.size()):
			var p0: Vector2 = poly[i] as Vector2
			var p1: Vector2 = poly[(i + 1) % poly.size()] as Vector2
			var edge: Vector2 = p1 - p0
			if edge.length_squared() <= 0.000001:
				continue
			var axis: Vector2 = Vector2(-edge.y, edge.x).normalized()
			var min_a: float = INF
			var max_a: float = -INF
			for pa: Vector2 in a:
				var proj_a: float = pa.dot(axis)
				min_a = minf(min_a, proj_a)
				max_a = maxf(max_a, proj_a)
			var min_b: float = INF
			var max_b: float = -INF
			for pb: Vector2 in b:
				var proj_b: float = pb.dot(axis)
				min_b = minf(min_b, proj_b)
				max_b = maxf(max_b, proj_b)
			if max_a <= min_b + 0.001 or max_b <= min_a + 0.001:
				return false
	return true


func test_circular_floorplan_quadrants_cardinal_corridors_and_east_wing() -> bool:
	var ok: bool = true
	var ti: Dictionary = TaygetaArchitecture.compute_growth_tier(20, 100, TaygetaArchitecture.MODE_ORGANIC)
	var user_slots: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(20, ti, 42)
	if user_slots.size() != 20:
		printerr("  [32G] Esperados 20 slots de usuário, obtido %d." % user_slots.size())
		return false

	var expected_angles_deg: Array[float] = [
		-18.0, 18.0, -36.0, 36.0, -54.0, 54.0, -72.0, 72.0,
		-108.0, 108.0, -126.0, 126.0, -144.0, 144.0, -162.0, 162.0,
	]

	for i: int in range(16):
		var s: Dictionary = user_slots[i]
		var pos: Vector3 = s["position"] as Vector3
		var r: float = Vector2(pos.x, pos.z).length()
		if absf(r - 7.00) > 0.01:
			printerr("  [32G] Slot interno %d deveria estar em R=7.00, obtido %.3f." % [i, r])
			ok = false
		var ang_deg: float = rad_to_deg(float(s["angle_rad"]))
		if absf(ang_deg - expected_angles_deg[i]) > 0.05:
			printerr("  [32G] Slot interno %d com ângulo %.2f° (esperado %.2f°)." % [i, ang_deg, expected_angles_deg[i]])
			ok = false
		if int(s["ring_index"]) != 0 or int(s["elevation_tier"]) != 0 or bool(s["summonable"]):
			printerr("  [32G] Slot interno %d deveria ter ring=0, elev=0, summonable=false." % i)
			ok = false

		# Corredores cardeais livres (N/S: |x| >= 1.15; E/W: |z| >= 1.15)
		var corners: Array[Vector2] = _slot_obb_corners_xz(s)
		var min_abs_x: float = INF
		var min_abs_z: float = INF
		for c: Vector2 in corners:
			min_abs_x = minf(min_abs_x, absf(c.x))
			min_abs_z = minf(min_abs_z, absf(c.y))
		if i < 2 and min_abs_x < 1.15:
			printerr("  [32G] Slot %d invadiu corredor Norte (min |x|=%.3f)." % [i, min_abs_x])
			ok = false
		if (i == 6 or i == 7 or i == 8 or i == 9) and min_abs_z < 1.15:
			printerr("  [32G] Slot %d invadiu corredor Leste/Oeste (min |z|=%.3f)." % [i, min_abs_z])
			ok = false
		if i >= 14 and min_abs_x < 1.15:
			printerr("  [32G] Slot %d invadiu corredor Sul (min |x|=%.3f)." % [i, min_abs_x])
			ok = false

	# Slots 16..19 ocupam o anel perimetral térreo, não uma ala leste.
	for k: int in range(4):
		var s: Dictionary = user_slots[16 + k]
		var pos: Vector3 = s["position"] as Vector3
		var r: float = Vector2(pos.x, pos.z).length()
		if absf(r - TaygetaArchitecture.PERIMETER_MIN_RADIUS) > 0.01 or absf(pos.y) > 0.001:
			printerr("  [32G] Slot perimetral %d deveria estar em R=12.90, y=0 (obtido R=%.3f, y=%.3f)." % [16 + k, r, pos.y])
			ok = false
		if int(s["ring_index"]) != 2 or int(s["elevation_tier"]) != 0 or bool(s["summonable"]):
			printerr("  [32G] Slot perimetral %d deveria ser térreo e não summonable." % [16 + k])
			ok = false

	# Junta as 4 gôndolas Ø completas; slots costas com costas são intencionalmente próximos.
	var all_floor_slots: Array[Dictionary] = user_slots.duplicate()
	for cat: String in ["history", "curiosities", "events", "misc"]:
		for wing_slot: int in range(TaygetaArchitecture.APOCRYPHA_GONDOLA_SLOTS_PER_CORNER):
			all_floor_slots.append(TaygetaArchitecture.compute_apocrypha_wing_slot(cat, wing_slot))

	for i: int in range(all_floor_slots.size()):
		var pi: Vector3 = all_floor_slots[i]["position"] as Vector3
		var obb_i: Array[Vector2] = _slot_obb_corners_xz(all_floor_slots[i])
		for j: int in range(i + 1, all_floor_slots.size()):
			var pj: Vector3 = all_floor_slots[j]["position"] as Vector3
			var dist: float = pi.distance_to(pj)
			var category_i: String = str(all_floor_slots[i].get("apocrypha_category", ""))
			var category_j: String = str(all_floor_slots[j].get("apocrypha_category", ""))
			if dist < 2.15 and (category_i.is_empty() or category_i != category_j):
				printerr("  [32G] Distância insuficiente entre slots %d e %d: %.3f m." % [i, j, dist])
				ok = false
			var obb_j: Array[Vector2] = _slot_obb_corners_xz(all_floor_slots[j])
			if _obbs_overlap_2d(obb_i, obb_j):
				printerr("  [32G] Sobreposição OBB detectada entre slots %d e %d." % [i, j])
				ok = false

	return ok


func test_apocrypha_west_wing_dedicated_fixed_and_direct_clickable() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var ok: bool = true

	var expected: Dictionary = {
		"history": {"corner": "northeast", "pos": Vector3(9.30, 0.0, -2.93), "fwd": Vector3(0.0, 0.0, 1.0)},
		"curiosities": {"corner": "southeast", "pos": Vector3(9.30, 0.0, 2.93), "fwd": Vector3(0.0, 0.0, -1.0)},
		"events": {"corner": "southwest", "pos": Vector3(-9.30, 0.0, 2.93), "fwd": Vector3(0.0, 0.0, -1.0)},
		"misc": {"corner": "northwest", "pos": Vector3(-9.30, 0.0, -2.93), "fwd": Vector3(0.0, 0.0, 1.0)},
	}
	for cat_var: Variant in expected.keys():
		var cat: String = str(cat_var)
		var slot: Dictionary = TaygetaArchitecture.compute_apocrypha_wing_slot(cat)
		var exp_data: Dictionary = expected[cat] as Dictionary
		var pos: Vector3 = slot["position"] as Vector3
		var xf: Transform3D = slot["transform"] as Transform3D
		var fwd: Vector3 = (-xf.basis.z).normalized()
		if not pos.is_equal_approx(exp_data["pos"] as Vector3):
			printerr("  [32G] Categoria Ø '%s' em posição inesperada: %s." % [cat, str(pos)])
			ok = false
		if fwd.dot(exp_data["fwd"] as Vector3) < 0.99:
			printerr("  [32G] Categoria Ø '%s' com direção inesperada: %s." % [cat, str(fwd)])
			ok = false
		if bool(slot["summonable"]) or int(slot["ring_index"]) != 1 or int(slot["elevation_tier"]) != 0:
			printerr("  [32G] Categoria Ø '%s' deveria ser ring=1, elev=0, summonable=false." % cat)
			ok = false
		if str(slot.get("apocrypha_corner", "")) != str(exp_data["corner"]):
			printerr("  [32G] Categoria Ø '%s' não foi roteada ao canto %s." % [cat, str(exp_data["corner"])])
			ok = false

	# Descoberta incremental sobre 20 estantes de usuário já erguidas na cena
	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = _build_fixture_snapshot(20)
	scene._on_raise_all_requested()
	_flush_shelf_cascade(scene)

	var sample_by_cat: Array[Dictionary] = [
		{"cat": "misc", "book_id": "apoc_dream_dissociation"},
		{"cat": "history", "book_id": "apoc_ledger_01"},
		{"cat": "events", "book_id": "apoc_event_blackout"},
		{"cat": "curiosities", "book_id": "apoc_curio_menger"},
	]
	for entry: Dictionary in sample_by_cat:
		var bid: String = str(entry["book_id"])
		var bdef: Dictionary = ApocryphaCatalog.get_book_by_id(bid)
		if bdef.is_empty():
			continue
		var real_cat: String = str(bdef.get("category", ""))
		scene.open_apocryphal_book_on_desk(bid)
		scene._cancel_book_interaction(false)
		var expected_slot: Dictionary = TaygetaArchitecture.compute_apocrypha_wing_slot(real_cat)
		var expected_pos: Vector3 = expected_slot["position"] as Vector3
		var found: ShelfBlock = null
		for sh: ShelfBlock in scene._active_shelves:
			if is_instance_valid(sh) and sh.projection != null and sh.projection.query_kind == "apocrypha" and sh.projection.query_value == real_cat:
				found = sh
				break
		if found == null:
			printerr("  [32G] Estante Ø '%s' não surgiu após descobrir '%s'." % [real_cat, bid])
			ok = false
			continue
		if not found.position.is_equal_approx(expected_pos):
			printerr("  [32G] Estante Ø '%s' fora do slot dedicado: %s vs %s." % [real_cat, str(found.position), str(expected_pos)])
			ok = false
		if found.is_distant_or_elevated():
			printerr("  [32G] Estante Ø '%s' não deveria disparar summon." % real_cat)
			ok = false

	# Verifica que nenhuma estante de usuário foi deslocada para x < -8.0 na faixa das alas Oeste
	for sh: ShelfBlock in scene._active_shelves:
		if is_instance_valid(sh) and sh.projection != null and sh.projection.query_kind != "apocrypha":
			if sh.position.x < -8.0:
				printerr("  [32G] Estante de usuário '%s' invadiu a Ala Ø Oeste (%s)." % [sh.projection.shelf_id, str(sh.position)])
				ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_organic_open_ground_and_perimeter_vs_pure_taygeta_closed_ground() -> bool:
	var ok: bool = true
	var rig: TaygetaArchitectureRig = TaygetaArchitectureRig.new()
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	rig.set_material_factory(factory)

	# 1. Modo organic: evolui 0 -> 2 -> 5 -> 10 mantendo open_ground_floor = true e drum_start_floor = 1
	var organic_cases: Array[Dictionary] = [
		{"shelves": 5, "tier": 0, "floors": 0},
		{"shelves": 18, "tier": 1, "floors": 2},
		{"shelves": 24, "tier": 2, "floors": 5},
		{"shelves": 32, "tier": 3, "floors": 10},
	]
	for cfg: Dictionary in organic_cases:
		var ti: Dictionary = TaygetaArchitecture.compute_growth_tier(int(cfg["shelves"]), 0, TaygetaArchitecture.MODE_ORGANIC)
		if int(ti["tier"]) != int(cfg["tier"]) or int(ti["drum_floors"]) != int(cfg["floors"]):
			printerr("  [32G] Progressão organic inesperada para %d estantes: %s." % [int(cfg["shelves"]), str(ti)])
			ok = false
		if not bool(ti.get("open_ground_floor", false)):
			printerr("  [32G] organic tier %d deveria ter open_ground_floor=true." % int(cfg["tier"]))
			ok = false
		rig.apply_tier(ti, 42, true, false)
		if not rig.is_ground_floor_open() or rig.get_drum_start_floor() != 1:
			printerr("  [32G] Rig organic tier %d com open=%s start=%d." % [int(cfg["tier"]), str(rig.is_ground_floor_open()), rig.get_drum_start_floor()])
			ok = false

		var drum_floors: int = int(ti["drum_floors"])
		if drum_floors >= 2:
			var drum_node: MeshInstance3D = rig.find_child("BookshelfDrum", true, false) as MeshInstance3D
			if drum_node == null or not (drum_node.mesh is ArrayMesh):
				printerr("  [32G] BookshelfDrum ausente em organic tier %d." % int(cfg["tier"]))
				ok = false
			else:
				var arrays: Array = (drum_node.mesh as ArrayMesh).surface_get_arrays(0)
				var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
				var min_y: float = INF
				for v: Vector3 in verts:
					min_y = minf(min_y, v.y)
				if min_y < TaygetaArchitecture.FLOOR_HEIGHT - 0.001:
					printerr("  [32G] organic tier %d tem geometria de BookshelfDrum no térreo (min_y=%.3f)." % [int(cfg["tier"]), min_y])
					ok = false

			# Folga vertical do intradorso da 1ª varanda em StoneShell (>= 3.55 m)
			var shell_node: MeshInstance3D = rig.find_child("StoneShell", true, false) as MeshInstance3D
			if shell_node != null and shell_node.mesh is ArrayMesh:
				var s_arrays: Array = (shell_node.mesh as ArrayMesh).surface_get_arrays(0)
				var s_verts: PackedVector3Array = s_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
				var drum_r: float = float(ti["drum_radius"])
				var balcony_min_y: float = INF
				for sv: Vector3 in s_verts:
					var flat_r: float = Vector2(sv.x, sv.z).length()
					if flat_r < drum_r - 0.35 and sv.y > 0.5:
						balcony_min_y = minf(balcony_min_y, sv.y)
				if balcony_min_y < 3.549:
					printerr("  [32G] Intradorso da 1ª varanda em organic tier %d abaixo de 3.55m: %.3f." % [int(cfg["tier"]), balcony_min_y])
					ok = false

	# Em organic (tier 2, 24 estantes), slots 16..23 vão para perímetro térreo real.
	var org_t2: Dictionary = TaygetaArchitecture.compute_growth_tier(24, 0, TaygetaArchitecture.MODE_ORGANIC)
	var org_slots_24: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(24, org_t2, 42)
	for idx: int in range(16, 24):
		var s: Dictionary = org_slots_24[idx]
		var pos: Vector3 = s["position"] as Vector3
		var r: float = Vector2(pos.x, pos.z).length()
		if int(s["elevation_tier"]) != 0 or absf(pos.y) > 0.001 or bool(s["summonable"]):
			printerr("  [32G] Slot %d em organic deveria estar no perímetro térreo real." % idx)
			ok = false
		if r < 12.89:
			printerr("  [32G] Slot perimetral %d com raio menor que 12.90m: %.3f." % [idx, r])
			ok = false

	# Em organic (tier 3, 38 estantes), 16..31 no perímetro térreo e 32+ na galeria elevada.
	var org_t3: Dictionary = TaygetaArchitecture.compute_growth_tier(38, 0, TaygetaArchitecture.MODE_ORGANIC)
	var org_slots_38: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(38, org_t3, 42)
	for idx: int in range(16, 32):
		var floor_slot: Dictionary = org_slots_38[idx]
		var floor_pos: Vector3 = floor_slot["position"] as Vector3
		var floor_radius: float = Vector2(floor_pos.x, floor_pos.z).length()
		if int(floor_slot["elevation_tier"]) != 0 or absf(floor_pos.y) > 0.001 or bool(floor_slot["summonable"]):
			printerr("  [32G] Slot %d em organic tier 3 deveria estar no perímetro térreo." % idx)
			ok = false
		if floor_radius < TaygetaArchitecture.PERIMETER_MIN_RADIUS - 0.01:
			printerr("  [32G] Slot perimetral %d abaixo de R=12.90 (%.3f)." % [idx, floor_radius])
			ok = false
	for idx: int in range(32, org_slots_38.size()):
		if int(org_slots_38[idx]["elevation_tier"]) < 1 or not bool(org_slots_38[idx]["summonable"]):
			printerr("  [32G] Slot %d (33ª estante ou posterior) em organic tier 3 deveria subir." % idx)
			ok = false

	# 2. Modos Taygeta Puros (tier_1/2/3): open_ground_floor = false, drum_start_floor = 0, y=0 fechado
	for mode: String in [TaygetaArchitecture.MODE_TIER_1, TaygetaArchitecture.MODE_TIER_2, TaygetaArchitecture.MODE_TIER_3]:
		var pure_ti: Dictionary = TaygetaArchitecture.compute_growth_tier(24, 0, mode)
		if bool(pure_ti.get("open_ground_floor", true)):
			printerr("  [32G] Modo puro '%s' deveria ter open_ground_floor=false." % mode)
			ok = false
		rig.apply_tier(pure_ti, 42, true, false)
		if rig.is_ground_floor_open() or rig.get_drum_start_floor() != 0:
			printerr("  [32G] Rig modo puro '%s' com open=%s start=%d." % [mode, str(rig.is_ground_floor_open()), rig.get_drum_start_floor()])
			ok = false
		var drum_p: MeshInstance3D = rig.find_child("BookshelfDrum", true, false) as MeshInstance3D
		if drum_p != null and drum_p.mesh is ArrayMesh:
			var p_verts: PackedVector3Array = (drum_p.mesh as ArrayMesh).surface_get_arrays(0)[Mesh.ARRAY_VERTEX] as PackedVector3Array
			var p_min_y: float = INF
			for pv: Vector3 in p_verts:
				p_min_y = minf(p_min_y, pv.y)
			if p_min_y > 0.001:
				printerr("  [32G] Modo puro '%s' deveria fechar o tambor desde y=0 (min_y=%.3f)." % [mode, p_min_y])
				ok = false

		var balcony_inner_r: float = float(pure_ti["drum_radius"]) - TaygetaArchitecture.BALCONY_DECK_DEPTH
		if balcony_inner_r < 12.34:
			printerr("  [32G] Modo puro '%s' sem folga da varanda para alas externas (balcony_inner=%.2f)." % [mode, balcony_inner_r])
			ok = false

		var pure_slots: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(24, pure_ti, 42)
		for idx: int in range(20, 24):
			if int(pure_slots[idx]["elevation_tier"]) < 1 or not bool(pure_slots[idx]["summonable"]):
				printerr("  [32G] Slot %d no modo puro '%s' deveria ir para galeria elevada." % [idx, mode])
				ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_scene_integration_direct_ground_clicks_summon_elevated_and_runtime_mode_switch() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var ok: bool = true

	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = _build_fixture_snapshot(24)
	scene.get_apocrypha_store().mark_discovered("apoc_event_blackout")
	scene._on_raise_all_requested()
	_flush_shelf_cascade(scene)

	if scene._active_shelves.size() != 25:
		printerr("  [32G] Esperadas 25 estantes ativas (24 usuário + 1 Ø), obtido %d." % scene._active_shelves.size())
		_dispose_scene_headless(scene)
		return false

	# No modo organic, todas as 25 estantes estão no térreo e não usam summon
	for i: int in range(scene._active_shelves.size()):
		var sh: ShelfBlock = scene._active_shelves[i]
		if sh.is_distant_or_elevated() or sh.get_elevation_tier() != 0:
			printerr("  [32G] Em organic, estante %d (%s) não deveria ser elevada/summonable." % [i, sh.name])
			ok = false
		if scene.summon_shelf_to_front(i, false):
			printerr("  [32G] summon_shelf_to_front(%d) deveria retornar false em organic." % i)
			ok = false

	# Alterna organic -> tier_3 com estantes erguidas
	var next_settings: UserSettings = UserSettings.new()
	next_settings.apply_from_dictionary(scene.get_user_settings().to_dictionary())
	next_settings.architecture_mode = TaygetaArchitecture.MODE_TIER_3
	scene._on_settings_panel_changed(next_settings)

	var rig: TaygetaArchitectureRig = scene.get_taygeta_architecture_rig()
	if rig.is_ground_floor_open() or rig.get_drum_start_floor() != 0:
		printerr("  [32G] Troca para tier_3 não fechou o térreo do rig.")
		ok = false

	# As 4 estantes de usuário 20..23 agora estão elevadas (y >= 3.65, summonable=true)
	for idx: int in range(20, 24):
		var sh: ShelfBlock = scene._active_shelves[idx]
		if sh.get_elevation_tier() < 1 or sh.position.y < 3.64 or not sh.is_distant_or_elevated():
			printerr("  [32G] Em tier_3, estante %d deveria estar elevada (elev=%d, y=%.2f)." % [idx, sh.get_elevation_tier(), sh.position.y])
			ok = false

	# Ø continua na Ala Oeste no térreo sem summon
	var apoc_sh: ShelfBlock = scene._active_shelves[24]
	if apoc_sh.projection == null or apoc_sh.projection.query_kind != "apocrypha" or apoc_sh.is_distant_or_elevated():
		printerr("  [32G] Estante Ø não permaneceu clicável direto na Ala Oeste em tier_3.")
		ok = false

	# Queda de livro nunca pode atingir estante elevada
	for _attempt: int in range(8):
		scene._trigger_book_fall_event()
	for idx: int in range(20, 24):
		var elevated: ShelfBlock = scene._active_shelves[idx]
		for bi: int in range(elevated.get_book_count()):
			if elevated.is_book_fallen(bi) or elevated.is_book_falling(bi):
				printerr("  [32G] _trigger_book_fall_event() derrubou livro da estante elevada %d." % idx)
				ok = false

	# Invocar estante elevada 21 traz para o anel interno 0..15
	if not scene.summon_shelf_to_front(21, false):
		printerr("  [32G] summon_shelf_to_front(21, false) deveria funcionar em tier_3.")
		ok = false
	elif scene._active_shelves[21].get_ring_index() != 0 or scene._active_shelves[21].get_elevation_tier() != 0:
		printerr("  [32G] Estante 21 não foi para o anel interno após summon.")
		ok = false

	# Alterna tier_3 -> organic com estantes erguidas: todas voltam ao térreo
	next_settings.architecture_mode = TaygetaArchitecture.MODE_ORGANIC
	scene._on_settings_panel_changed(next_settings)
	if not rig.is_ground_floor_open() or rig.get_drum_start_floor() != 1:
		printerr("  [32G] Volta para organic não reabriu o térreo do rig.")
		ok = false
	for i: int in range(scene._active_shelves.size()):
		var sh: ShelfBlock = scene._active_shelves[i]
		if sh.get_elevation_tier() != 0 or absf(sh.position.y) > 0.01 or sh.is_distant_or_elevated():
			printerr("  [32G] Após voltar para organic, estante %d não retornou ao térreo (y=%.2f, elev=%d)." % [i, sh.position.y, sh.get_elevation_tier()])
			ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_header_label_depth_hygiene_and_warm_desk_light_calibration() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var ok: bool = true

	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = _build_fixture_snapshot(1)
	scene._on_raise_all_requested()
	_flush_shelf_cascade(scene)

	if scene._active_shelves.is_empty():
		printerr("  [32G] Nenhuma estante erguida para validar HeaderLabel.")
		_dispose_scene_headless(scene)
		return false

	var header: Label3D = scene._active_shelves[0].get_node_or_null("HeaderLabel") as Label3D
	if header == null:
		printerr("  [32G] HeaderLabel ausente.")
		ok = false
	else:
		if header.alpha_cut != Label3D.ALPHA_CUT_OPAQUE_PREPASS:
			printerr("  [32G] HeaderLabel alpha_cut esperado ALPHA_CUT_OPAQUE_PREPASS, obtido %d." % header.alpha_cut)
			ok = false
		if header.no_depth_test:
			printerr("  [32G] HeaderLabel no_depth_test deveria ser false.")
			ok = false
		if absf(header.visibility_range_end - 19.0) > 0.01:
			printerr("  [32G] HeaderLabel visibility_range_end esperado 19.0, obtido %.2f." % header.visibility_range_end)
			ok = false

	var light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	if light == null:
		printerr("  [32G] WarmDeskLight ausente.")
		ok = false
	else:
		if light.omni_range < 15.0:
			printerr("  [32G] WarmDeskLight omni_range deveria ser >= 15.0, obtido %.2f." % light.omni_range)
			ok = false
		if absf(light.omni_attenuation - 1.45) > 0.01:
			printerr("  [32G] WarmDeskLight omni_attenuation esperado 1.45, obtido %.2f." % light.omni_attenuation)
			ok = false
		if light.shadow_enabled:
			printerr("  [32G] WarmDeskLight shadow_enabled deveria ser false.")
			ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  [32G] Orçamento violado: esperada exatamente 1 luz dinâmica, obtido %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_hd4000_budget_and_zero_orphan_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var ok: bool = true

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	if TaygetaArchitecture.DRUM_SEGMENTS != 24:
		printerr("  [32G] DRUM_SEGMENTS deveria permanecer 24, obtido %d." % TaygetaArchitecture.DRUM_SEGMENTS)
		ok = false

	var default_drum: ArrayMesh = ProceduralMeshBakery.build_taygeta_bookshelf_drum_mesh(15.4, 3.65, 10, 24)
	if ProceduralMeshBakery.get_triangle_count(default_drum) != 480:
		printerr("  [32G] Default build_taygeta_bookshelf_drum_mesh deveria manter 480 tris, obtido %d." % ProceduralMeshBakery.get_triangle_count(default_drum))
		ok = false

	var wall_img: Image = ProceduralTextureBakery.create_taygeta_bookshelf_wall_image(512, 42)
	if wall_img == null or wall_img.is_compressed():
		printerr("  [32G] Textura de parede não pode ser nula nem comprimida (COMPRESS_S3TC proibido).")
		ok = false

	var scene: LibraryVoidScene = _boot_scene_headless()
	var rig: TaygetaArchitectureRig = scene.get_taygeta_architecture_rig()
	for mode: String in [TaygetaArchitecture.MODE_TIER_0, TaygetaArchitecture.MODE_ORGANIC, TaygetaArchitecture.MODE_TIER_1, TaygetaArchitecture.MODE_TIER_2, TaygetaArchitecture.MODE_TIER_3]:
		var ti: Dictionary = TaygetaArchitecture.compute_growth_tier(32, 0, mode)
		rig.apply_tier(ti, 42, true, false)
		if _count_renderable_nodes(rig) > 6:
			printerr("  [32G] [%s] TaygetaArchitectureRig excedeu 6 nós renderizáveis (%d)." % [mode, _count_renderable_nodes(rig)])
			ok = false
		if _count_physics_colliders(rig) != 0:
			printerr("  [32G] [%s] TaygetaArchitectureRig não pode ter colisores." % mode)
			ok = false
		if rig.get_total_triangle_count() > 9000:
			printerr("  [32G] [%s] TaygetaArchitectureRig excedeu 9000 tris (%d)." % [mode, rig.get_total_triangle_count()])
			ok = false

	if _count_dynamic_lights(scene) != 1:
		printerr("  [32G] Cena deve manter exatamente 1 luz dinâmica.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  [32G] Nós órfãos detectados após teardown: %d -> %d." % [orphans_before, orphans_after])
		ok = false

	return ok
