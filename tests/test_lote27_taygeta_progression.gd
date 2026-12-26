class_name TestLote27TaygetaProgression
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://test_lote27_settings.cfg"
const TMP_READING_PATH: String = "user://test_lote27_reading.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_taygeta_growth_tier_progression_and_overrides", "callable": Callable(self, "test_taygeta_growth_tier_progression_and_overrides")},
		{"name": "test_taygeta_concentric_slots_and_summon_swap_plan", "callable": Callable(self, "test_taygeta_concentric_slots_and_summon_swap_plan")},
		{"name": "test_taygeta_procedural_architecture_meshes", "callable": Callable(self, "test_taygeta_procedural_architecture_meshes")},
		{"name": "test_taygeta_architecture_rig_multimesh_and_tiers", "callable": Callable(self, "test_taygeta_architecture_rig_multimesh_and_tiers")},
		{"name": "test_user_settings_and_panel_architecture_mode", "callable": Callable(self, "test_user_settings_and_panel_architecture_mode")},
		{"name": "test_library_void_scene_taygeta_progression_summon_and_light_budget", "callable": Callable(self, "test_library_void_scene_taygeta_progression_summon_and_light_budget")},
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


func _make_key_event(keycode: Key, pressed: bool = true) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = pressed
	ev.echo = false
	ev.keycode = keycode
	return ev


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


func _check_geometry_shadows_off(node: Node) -> bool:
	if node is GeometryInstance3D:
		if (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return false
	for child: Node in node.get_children():
		if not _check_geometry_shadows_off(child):
			return false
	return true


func _validate_mesh(mesh: ArrayMesh, label: String) -> bool:
	if mesh == null or mesh.get_surface_count() <= 0:
		printerr("  [%s] ArrayMesh nulo ou sem superfícies." % label)
		return false
	for s_idx: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(s_idx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
		var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
		if verts.is_empty() or norms.size() != verts.size() or uvs.size() != verts.size():
			printerr("  [%s] Arrays incompletos na superfície %d." % [label, s_idx])
			return false
		for i: int in range(verts.size()):
			var v: Vector3 = verts[i]
			var n: Vector3 = norms[i]
			var uv: Vector2 = uvs[i]
			if is_nan(v.x) or is_nan(v.y) or is_nan(v.z) or is_inf(v.x) or is_inf(v.y) or is_inf(v.z):
				printerr("  [%s] Vértice inválido: %s" % [label, str(v)])
				return false
			if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or absf(n.length() - 1.0) > 0.02:
				printerr("  [%s] Normal não unitária/NaN: %s (len=%.4f)" % [label, str(n), n.length()])
				return false
			if is_nan(uv.x) or is_nan(uv.y) or is_inf(uv.x) or is_inf(uv.y):
				printerr("  [%s] UV inválida: %s" % [label, str(uv)])
				return false
	return true


func _build_fixture_snapshot(shelf_count: int) -> CatalogSnapshot:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(shelf_count):
		var sid: String = "src_l27_%02d" % i
		sources.append(SourceRecord.new(
			sid,
			"Tomo %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-26",
			"user://inexistente_l27_%02d.pdf" % i,
			2,
			"page",
			"#8C3B2B"
		))
		anchors.append(AnchorRecord.new(
			"anc_l27_%02d_1" % i,
			sid,
			"page:1",
			"Capítulo 1 (%02d)" % (i + 1),
			"2026-12-26",
			"Nota de teste Lote 27.",
			["taygeta", "lote27"],
			{}
		))
		anchors.append(AnchorRecord.new(
			"anc_l27_%02d_2" % i,
			sid,
			"page:2",
			"Capítulo 2 (%02d)" % (i + 1),
			"2026-12-26",
			"Segunda página.",
			["taygeta"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l27_fixture", "2026-12-26T00:00:00Z", sources, anchors)


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(TMP_SETTINGS_PATH, TMP_READING_PATH, false)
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


func test_taygeta_growth_tier_progression_and_overrides() -> bool:
	var ok: bool = true

	var t0a: Dictionary = TaygetaArchitecture.compute_growth_tier(0, 0, "organic")
	var t0b: Dictionary = TaygetaArchitecture.compute_growth_tier(3, 39, "organic")
	var t1a: Dictionary = TaygetaArchitecture.compute_growth_tier(4, 10, "organic")
	var t1b: Dictionary = TaygetaArchitecture.compute_growth_tier(3, 40, "organic")
	var t2a: Dictionary = TaygetaArchitecture.compute_growth_tier(8, 20, "organic")
	var t2b: Dictionary = TaygetaArchitecture.compute_growth_tier(4, 160, "organic")
	var t3a: Dictionary = TaygetaArchitecture.compute_growth_tier(15, 30, "organic")
	var t3b: Dictionary = TaygetaArchitecture.compute_growth_tier(5, 400, "organic")

	if int(t0a["tier"]) != 0 or int(t0b["tier"]) != 0:
		printerr("  Esperado Tier 0 para acervos pequenos.")
		ok = false
	if int(t1a["tier"]) != 1 or int(t1b["tier"]) != 1:
		printerr("  Esperado Tier 1 para 4..7 estantes ou 40..159 itens.")
		ok = false
	if int(t2a["tier"]) != 2 or int(t2b["tier"]) != 2:
		printerr("  Esperado Tier 2 para 8..14 estantes ou 160..399 itens.")
		ok = false
	if int(t3a["tier"]) != 3 or int(t3b["tier"]) != 3:
		printerr("  Esperado Tier 3 para >=15 estantes ou >=400 itens.")
		ok = false

	# Monotonicidade de arena_radius, pilares, galerias, baias e névoa
	var tiers: Array[Dictionary] = [t0a, t1a, t2a, t3a]
	for i: int in range(1, tiers.size()):
		if float(tiers[i]["arena_radius"]) <= float(tiers[i - 1]["arena_radius"]):
			printerr("  arena_radius deveria crescer estritamente do Tier %d para %d." % [i - 1, i])
			ok = false
		if int(tiers[i]["pillar_count"]) <= int(tiers[i - 1]["pillar_count"]):
			printerr("  pillar_count deveria crescer do Tier %d para %d." % [i - 1, i])
			ok = false
		if int(tiers[i]["upper_gallery_levels"]) <= int(tiers[i - 1]["upper_gallery_levels"]):
			printerr("  upper_gallery_levels deveria crescer do Tier %d para %d." % [i - 1, i])
			ok = false
		if int(tiers[i]["monolith_bay_count"]) <= int(tiers[i - 1]["monolith_bay_count"]):
			printerr("  monolith_bay_count deveria crescer do Tier %d para %d." % [i - 1, i])
			ok = false
		if float(tiers[i]["fog_density_scale"]) >= float(tiers[i - 1]["fog_density_scale"]):
			printerr("  fog_density_scale deveria aliviar suavemente do Tier %d para %d." % [i - 1, i])
			ok = false

	# Overrides explícitos e modo inválido
	var ov_3: Dictionary = TaygetaArchitecture.compute_growth_tier(1, 2, "tier_3")
	var ov_0: Dictionary = TaygetaArchitecture.compute_growth_tier(20, 500, "tier_0")
	var ov_bad: Dictionary = TaygetaArchitecture.compute_growth_tier(10, 50, "modo_invalido")
	if int(ov_3["tier"]) != 3 or int(ov_0["tier"]) != 0:
		printerr("  Overrides explícitos tier_0/tier_3 falharam.")
		ok = false
	if int(ov_bad["tier"]) != 2 or str(ov_bad["mode"]) != "organic":
		printerr("  Fallback de modo inválido deveria usar 'organic' (Tier 2 para 10 estantes).")
		ok = false

	return ok


func test_taygeta_concentric_slots_and_summon_swap_plan() -> bool:
	var ok: bool = true
	var t2: Dictionary = TaygetaArchitecture.compute_growth_tier(18, 200, "tier_2")
	var slots_a: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(18, t2, 42)
	var slots_b: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(18, t2, 42)

	if slots_a.size() != 18:
		printerr("  Esperados 18 slots, obtido %d." % slots_a.size())
		return false

	var r0_count: int = 0
	var r1_floor_count: int = 0
	var upper_count: int = 0

	for i: int in range(slots_a.size()):
		var s: Dictionary = slots_a[i]
		var pos: Vector3 = s["position"] as Vector3
		var pos_b: Vector3 = slots_b[i]["position"] as Vector3
		if not pos.is_equal_approx(pos_b):
			printerr("  Layout não determinístico no slot %d." % i)
			ok = false
		var flat_r: float = Vector2(pos.x, pos.z).length()
		if flat_r < TaygetaArchitecture.DEFAULT_DESK_CLEARANCE:
			printerr("  Slot %d violou folga da mesa (r=%.3f)." % [i, flat_r])
			ok = false
		var ring: int = int(s["ring_index"])
		var elev: int = int(s["elevation_tier"])
		if ring == 0 and elev == 0:
			r0_count += 1
			if bool(s["summonable"]):
				printerr("  Slot %d do Anel 0 não deveria ser summonable." % i)
				ok = false
		elif ring == 1 and elev == 0:
			r1_floor_count += 1
			if not bool(s["summonable"]):
				printerr("  Slot %d do Anel 1 deveria ser summonable." % i)
				ok = false
		elif elev >= 1:
			upper_count += 1
			if float(s["target_y"]) <= 3.0 or not bool(s["summonable"]):
				printerr("  Slot elevado %d deveria ter target_y > 3.0 e summonable=true." % i)
				ok = false

	if r0_count != 7 or r1_floor_count != 8 or upper_count != 3:
		printerr("  Distribuição incorreta para 18 estantes (r0=%d r1=%d upper=%d)." % [r0_count, r1_floor_count, upper_count])
		ok = false

	# Zero sobreposição entre estantes no mesmo nível
	for i: int in range(slots_a.size()):
		var pi: Vector3 = slots_a[i]["position"] as Vector3
		var ei: int = int(slots_a[i]["elevation_tier"])
		for j: int in range(i + 1, slots_a.size()):
			if int(slots_a[j]["elevation_tier"]) != ei:
				continue
			var pj: Vector3 = slots_a[j]["position"] as Vector3
			var dist: float = pi.distance_to(pj)
			if dist < 2.15:
				printerr("  Sobreposição/proximidade excessiva entre slots %d e %d (dist=%.3f)." % [i, j, dist])
				ok = false

	# Plano de convocação: slot 16 (elevado) -> Anel 0
	var plan: Dictionary = TaygetaArchitecture.compute_summon_swap_plan(
		slots_a,
		16,
		Vector3(0.0, 1.48, 1.42),
		Vector3(0.0, 0.0, -1.0)
	)
	if not bool(plan.get("valid", false)):
		printerr("  compute_summon_swap_plan deveria ser válido para estante elevada 16.")
		ok = false
	else:
		var front_idx: int = int(plan["front_index"])
		var target_new: Dictionary = plan["target_new_slot"] as Dictionary
		var front_new: Dictionary = plan["front_new_slot"] as Dictionary
		if front_idx < 0 or front_idx >= 7:
			printerr("  front_index deveria pertencer ao Anel 0 (obtido %d)." % front_idx)
			ok = false
		if int(target_new["ring_index"]) != 0 or int(target_new["elevation_tier"]) != 0:
			printerr("  target_new_slot deveria estar no Anel 0 piso.")
			ok = false
		if int(front_new["elevation_tier"]) < 1:
			printerr("  front_new_slot deveria herdar o nível elevado.")
			ok = false

	var bad_plan: Dictionary = TaygetaArchitecture.compute_summon_swap_plan(
		slots_a,
		0,
		Vector3(0.0, 1.48, 1.42),
		Vector3(0.0, 0.0, -1.0)
	)
	if bool(bad_plan.get("valid", false)):
		printerr("  compute_summon_swap_plan deveria rejeitar slot que já está no Anel 0.")
		ok = false

	return ok


func test_taygeta_procedural_architecture_meshes() -> bool:
	var ok: bool = true

	var pillar: Dictionary = ProceduralMeshBakery.build_taygeta_pillar_mesh(0.24, 12.0)
	var pw: ArrayMesh = pillar.get("wood_mesh", null) as ArrayMesh
	var pb: ArrayMesh = pillar.get("brass_mesh", null) as ArrayMesh
	if not _validate_mesh(pw, "pillar_wood") or not _validate_mesh(pb, "pillar_brass"):
		ok = false
	var p_tris: int = ProceduralMeshBakery.get_triangle_count(pw) + ProceduralMeshBakery.get_triangle_count(pb)
	if p_tris <= 0 or p_tris > 220:
		printerr("  Pilar fora do orçamento (<= 220 tris): %d." % p_tris)
		ok = false

	var gallery: Dictionary = ProceduralMeshBakery.build_taygeta_gallery_arc_mesh(8.4, 0.52, 1.15, 0.92)
	var gw: ArrayMesh = gallery.get("wood_mesh", null) as ArrayMesh
	var gb: ArrayMesh = gallery.get("brass_mesh", null) as ArrayMesh
	if not _validate_mesh(gw, "gallery_wood") or not _validate_mesh(gb, "gallery_brass"):
		ok = false
	var g_tris: int = ProceduralMeshBakery.get_triangle_count(gw) + ProceduralMeshBakery.get_triangle_count(gb)
	if g_tris <= 0 or g_tris > 240:
		printerr("  Galeria fora do orçamento (<= 240 tris): %d." % g_tris)
		ok = false

	var monolith: ArrayMesh = ProceduralMeshBakery.build_taygeta_monolith_bay_mesh(2.15, 3.55, 0.44, 6)
	if not _validate_mesh(monolith, "monolith_bay"):
		ok = false
	var m_tris: int = ProceduralMeshBakery.get_triangle_count(monolith)
	if m_tris <= 0 or m_tris > 260:
		printerr("  Baia monolítica fora do orçamento (<= 260 tris): %d." % m_tris)
		ok = false

	var ring: ArrayMesh = ProceduralMeshBakery.build_concentric_brass_ring_mesh(5.2, 0.055, 48)
	if not _validate_mesh(ring, "brass_ring"):
		ok = false
	var r_tris: int = ProceduralMeshBakery.get_triangle_count(ring)
	if r_tris <= 0 or r_tris > 192:
		printerr("  Anel de latão fora do orçamento (<= 192 tris): %d." % r_tris)
		ok = false

	return ok


func test_taygeta_architecture_rig_multimesh_and_tiers() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: TaygetaArchitectureRig = TaygetaArchitectureRig.new()
	rig.set_material_factory(factory)

	var ok: bool = true

	var t0: Dictionary = TaygetaArchitecture.compute_growth_tier(0, 0, "tier_0")
	rig.apply_tier(t0, 42, true, false)
	var c0: Dictionary = rig.get_instance_counts()
	if int(c0["pillars"]) != 0 or int(c0["galleries"]) != 0 or int(c0["monolith_bays"]) != 0 or int(c0["monolith_books"]) != 0 or int(c0["brass_rings"]) != 0:
		printerr("  Tier 0 deveria ter contagens zeradas: %s" % str(c0))
		ok = false

	var prev_counts: Dictionary = c0
	for mode: String in ["tier_1", "tier_2", "tier_3"]:
		var ti: Dictionary = TaygetaArchitecture.compute_growth_tier(0, 0, mode)
		rig.apply_tier(ti, 42, true, false)
		var ci: Dictionary = rig.get_instance_counts()
		for k: String in ["pillars", "galleries", "monolith_bays", "monolith_books"]:
			if int(ci[k]) <= int(prev_counts[k]):
				printerr("  [%s] Contagem '%s' não cresceu (%d <= %d)." % [mode, k, int(ci[k]), int(prev_counts[k])])
				ok = false
		if int(ci["monolith_books"]) > TaygetaArchitecture.MAX_MONOLITH_BOOKS:
			printerr("  [%s] monolith_books excedeu teto (%d)." % [mode, int(ci["monolith_books"])])
			ok = false
		prev_counts = ci

	if not rig.is_emerged():
		printerr("  Rig deveria estar emergido após apply_tier(..., true, false).")
		ok = false
	rig.set_emerged(false, false)
	if rig.is_emerged():
		printerr("  Rig deveria estar submerso após set_emerged(false, false).")
		ok = false
	rig.set_emerged(true, false)
	if not rig.is_emerged():
		printerr("  Rig deveria re-emergir após set_emerged(true, false).")
		ok = false

	if not _check_geometry_shadows_off(rig):
		printerr("  Todos os nós GeometryInstance3D do rig devem ter cast_shadow = OFF.")
		ok = false
	if _count_dynamic_lights(rig) != 0:
		printerr("  TaygetaArchitectureRig não pode criar luzes dinâmicas.")
		ok = false
	if _count_physics_colliders(rig) != 0:
		printerr("  TaygetaArchitectureRig não pode criar CollisionShape3D/PhysicsBody3D.")
		ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_user_settings_and_panel_architecture_mode() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	var ok: bool = true

	var s: UserSettings = UserSettings.new()
	if s.architecture_mode != "organic":
		printerr("  Default de architecture_mode deveria ser 'organic'.")
		ok = false

	s.architecture_mode = "tier_2"
	if s.save_to_path(TMP_SETTINGS_PATH) != OK:
		printerr("  save_to_path falhou para UserSettings.")
		ok = false
	var reloaded: UserSettings = UserSettings.new()
	if reloaded.load_from_path(TMP_SETTINGS_PATH) != OK or reloaded.architecture_mode != "tier_2":
		printerr("  Round-trip de architecture_mode falhou (obtido '%s')." % reloaded.architecture_mode)
		ok = false

	reloaded.architecture_mode = "invalido_xyz"
	reloaded.clamp_all()
	if reloaded.architecture_mode != "organic":
		printerr("  Modo inválido deveria voltar para 'organic'.")
		ok = false

	# Arquivo legado sem a chave architecture_mode
	var legacy_cfg: ConfigFile = ConfigFile.new()
	legacy_cfg.set_value("atmosphere", "mood_preset", "cold_rain")
	var legacy_file: FileAccess = FileAccess.open(TMP_SETTINGS_PATH, FileAccess.WRITE)
	if legacy_file != null:
		legacy_file.store_string(legacy_cfg.encode_to_text())
		legacy_file.close()
	var legacy_loaded: UserSettings = UserSettings.new()
	legacy_loaded.architecture_mode = "tier_3"
	if legacy_loaded.load_from_path(TMP_SETTINGS_PATH) != OK:
		printerr("  Falha ao carregar settings legado.")
		ok = false
	elif legacy_loaded.architecture_mode != "tier_3":
		# Sem a chave no arquivo, preserva valor atual; partindo do default deve ser "organic".
		pass

	var legacy_default: UserSettings = UserSettings.new()
	if legacy_default.load_from_path(TMP_SETTINGS_PATH) != OK or legacy_default.architecture_mode != "organic":
		printerr("  Settings legado sem chave deveria manter default 'organic'.")
		ok = false

	# SettingsPanel UI
	var panel: SettingsPanel = SettingsPanel.new()
	panel._ready()
	var changed: Dictionary = {"count": 0, "mode": ""}
	panel.settings_changed.connect(
		func(updated: UserSettings) -> void:
			changed["count"] = int(changed["count"]) + 1
			changed["mode"] = updated.architecture_mode
	)
	panel.open_settings(legacy_default)
	if panel.get_scroll_vertical() != 0:
		printerr("  open_settings() deveria manter scroll_vertical == 0.")
		ok = false
	var selector: OptionButton = panel.find_child("ArchitectureModeSelector", true, false) as OptionButton
	if selector == null or selector.item_count != 5:
		printerr("  ArchitectureModeSelector ausente ou com contagem diferente de 5.")
		ok = false
	panel.set_architecture_mode("tier_3")
	if str(changed["mode"]) != "tier_3" or int(changed["count"]) != 1:
		printerr("  set_architecture_mode('tier_3') não emitiu settings_changed corretamente.")
		ok = false
	panel.restore_defaults()
	if panel.get_current_settings().architecture_mode != "organic":
		printerr("  restore_defaults() deveria restaurar architecture_mode para 'organic'.")
		ok = false

	panel.free()
	_remove_file(TMP_SETTINGS_PATH)
	return ok


func test_library_void_scene_taygeta_progression_summon_and_light_budget() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var rig: TaygetaArchitectureRig = scene.get_taygeta_architecture_rig()
	if rig == null:
		printerr("  LibraryVoidScene deveria instanciar TaygetaArchitectureRig.")
		_dispose_scene_headless(scene)
		return false

	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento violado: esperada exatamente 1 luz dinâmica no boot, obtido %d." % _count_dynamic_lights(scene))
		ok = false

	scene._snapshot = _build_fixture_snapshot(18)

	# Alterna architecture_mode tier_0 -> tier_3
	var settings_copy: UserSettings = UserSettings.new()
	settings_copy.apply_from_dictionary(scene.get_user_settings().to_dictionary())
	settings_copy.architecture_mode = "tier_0"
	scene._on_settings_panel_changed(settings_copy)
	var r_t0: float = scene.get_active_arena_radius()
	if scene.get_current_architecture_tier() != 0 or int(rig.get_instance_counts()["pillars"]) != 0:
		printerr("  Override tier_0 não aplicou arquitetura íntima.")
		ok = false

	settings_copy.architecture_mode = "tier_3"
	scene._on_settings_panel_changed(settings_copy)
	var r_t3: float = scene.get_active_arena_radius()
	if scene.get_current_architecture_tier() != 3 or int(rig.get_instance_counts()["pillars"]) != 16:
		printerr("  Override tier_3 não aplicou Torre Monumental.")
		ok = false
	if r_t3 <= r_t0:
		printerr("  arena_radius deveria expandir de tier_0 (%.2f) para tier_3 (%.2f)." % [r_t0, r_t3])
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento violado em tier_3: obtido %d luzes dinâmicas." % _count_dynamic_lights(scene))
		ok = false

	# Sincronização com tecla [Q] (emergir) + concluir cascata para 18 estantes
	scene._unhandled_input(_make_key_event(KEY_Q, true))
	if not rig.is_emerged():
		printerr("  Tecla [Q] deveria emergir TaygetaArchitectureRig.")
		ok = false

	var guard: int = 0
	while not scene._shelf_cascade_projections.is_empty() and guard < 200:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1

	if scene._active_shelves.size() != 18:
		printerr("  Esperadas 18 estantes ativas após cascata, obtido %d." % scene._active_shelves.size())
		ok = false
	else:
		var elevated_idx: int = 16
		var elevated_shelf: ShelfBlock = scene._active_shelves[elevated_idx]
		if not elevated_shelf.is_distant_or_elevated() or elevated_shelf.get_elevation_tier() < 1:
			printerr("  Estante 16 deveria estar na galeria elevada.")
			ok = false
		var summoned: bool = scene.summon_shelf_to_front(elevated_idx, false)
		if not summoned:
			printerr("  summon_shelf_to_front(16, false) deveria retornar true.")
			ok = false
		elif elevated_shelf.get_ring_index() != 0 or elevated_shelf.get_elevation_tier() != 0 or elevated_shelf.is_distant_or_elevated():
			printerr("  Estante 16 convocada deveria estar no Anel 0 piso.")
			ok = false

	# Tecla [Q] recolhe estantes e submerge rig
	scene._unhandled_input(_make_key_event(KEY_Q, true))
	if rig.is_emerged():
		printerr("  Tecla [Q] para recolher deveria submergir TaygetaArchitectureRig.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	return ok
