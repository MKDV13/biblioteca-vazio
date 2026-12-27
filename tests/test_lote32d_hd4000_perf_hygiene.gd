class_name TestLote32dHd4000PerfHygiene
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote32d_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote32d_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote32d_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_contact_shadows_consolidated_sdf_multimesh", "callable": Callable(self, "test_contact_shadows_consolidated_sdf_multimesh")},
		{"name": "test_dust_calibrated_no_discard_and_parented_to_lamp", "callable": Callable(self, "test_dust_calibrated_no_discard_and_parented_to_lamp")},
		{"name": "test_desk_book_rig_emission_enabled_never_toggles", "callable": Callable(self, "test_desk_book_rig_emission_enabled_never_toggles")},
		{"name": "test_hot_paths_recent_stack_hygiene_and_shared_shelf_watcher", "callable": Callable(self, "test_hot_paths_recent_stack_hygiene_and_shared_shelf_watcher")},
		{"name": "test_hd4000_budget_and_clean_teardown", "callable": Callable(self, "test_hd4000_budget_and_clean_teardown")},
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


func _cleanup_tmp_files() -> void:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _count_reflection_probes(node: Node) -> int:
	var count: int = 1 if node is ReflectionProbe else 0
	for child: Node in node.get_children():
		count += _count_reflection_probes(child)
	return count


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


func _build_fixture_snapshot() -> CatalogSnapshot:
	var src_a: SourceRecord = SourceRecord.new(
		"src_l32d_alpha",
		"Compêndio de Geometria",
		"pdf_doc",
		2026,
		"2026-12-27",
		"user://inexistente_l32d_a.pdf",
		20,
		"page",
		"#5C3828"
	)
	var src_b: SourceRecord = SourceRecord.new(
		"src_l32d_beta",
		"Notas de Campo",
		"pdf_doc",
		2026,
		"2026-12-27",
		"user://inexistente_l32d_b.pdf",
		12,
		"page",
		"#2B4A5A"
	)
	var anchors: Array[AnchorRecord] = [
		AnchorRecord.new("anc_l32d_a1", src_a.id, "page:1", "Página 1", "2026-12-27", "Texto A1.", ["lote32d"], {}),
		AnchorRecord.new("anc_l32d_a2", src_a.id, "page:2", "Página 2", "2026-12-27", "Texto A2.", ["lote32d"], {}),
		AnchorRecord.new("anc_l32d_b1", src_b.id, "page:1", "Página 1", "2026-12-27", "Texto B1.", ["lote32d"], {}),
	]
	return CatalogSnapshot.new("1.0.0", "l32d_fixture", "2026-12-27T00:00:00Z", [src_a, src_b], anchors)


func test_contact_shadows_consolidated_sdf_multimesh() -> bool:
	_cleanup_tmp_files()
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var mm_node: MultiMeshInstance3D = scene.get_contact_shadow_multimesh()
	if mm_node == null or mm_node.name != "DeskContactShadowsMultiMesh":
		printerr("  DeskContactShadowsMultiMesh ausente.")
		_dispose_scene_headless(scene)
		_cleanup_tmp_files()
		return false

	var mm: MultiMesh = mm_node.multimesh
	if mm == null or mm.instance_count < 12:
		printerr("  MultiMesh de contact shadows deveria ter >= 12 instâncias.")
		ok = false
	elif mm.use_colors or not mm.use_custom_data:
		printerr("  DeskContactShadowsMultiMesh deveria usar use_colors=false e use_custom_data=true.")
		ok = false

	if not (mm_node.material_override is ShaderMaterial):
		printerr("  DeskContactShadowsMultiMesh deveria usar ShaderMaterial SDF.")
		ok = false
	else:
		var sdf_mat: ShaderMaterial = mm_node.material_override as ShaderMaterial
		if sdf_mat.shader == null or not sdf_mat.shader.code.contains("sdf"):
			printerr("  Shader de DeskContactShadowsMultiMesh não é SDF.")
			ok = false
		if sdf_mat.get_shader_parameter("albedo_texture") != null:
			printerr("  Shader SDF não deve depender de textura.")
			ok = false

	var legacy_names: Array[String] = [
		"DeskFootContactShadow_0",
		"DeskFootContactShadow_1",
		"DeskFootContactShadow_2",
		"DeskFootContactShadow_3",
		"LecternContactShadow",
		"DeskModeSwitchContactShadow",
		"LampBaseContactShadow",
		"PostitContactShadow_yellow",
		"PostitContactShadow_pink",
		"PostitContactShadow_blue",
		"PostitContactShadow_green",
		"PostitContactShadow_white",
	]
	for legacy_name: String in legacy_names:
		if scene.find_child(legacy_name, true, false) != null:
			printerr("  Nó legado de contact shadow ainda presente: %s" % legacy_name)
			ok = false

	# Verifica atualização pontual de instância ao mover bloquinho e alternar atril
	if mm != null and scene._postit_pad_shadow_indices.has("yellow"):
		var yellow_idx: int = int(scene._postit_pad_shadow_indices["yellow"])
		var before_pos: Vector3 = scene.get_contact_shadow_transform(yellow_idx).origin
		var target_xz: Vector2 = Vector2(-0.92, 0.34)
		scene.set_postit_pad_position("yellow", target_xz)
		var after_pos: Vector3 = scene.get_contact_shadow_transform(yellow_idx).origin
		if after_pos.distance_to(before_pos) < 0.05:
			printerr("  Sombra do post-it amarelo não acompanhou movimentação no MultiMesh.")
			ok = false
		var pad_yellow: StaticBody3D = scene._postit_pads["yellow"] as StaticBody3D
		if absf(after_pos.x - pad_yellow.position.x) > 0.001 or absf(after_pos.z - pad_yellow.position.z) > 0.001:
			printerr("  Origem da sombra do post-it divergente da posição real do bloquinho.")
			ok = false
	else:
		printerr("  Índice de sombra do post-it amarelo não registrado.")
		ok = false

	if mm != null:
		var lec_before: Vector3 = scene.get_contact_shadow_transform(LibraryVoidScene.CONTACT_SHADOW_IDX_LECTERN).origin
		scene.set_lectern_pulled(true, false, false)
		var lec_after: Vector3 = scene.get_contact_shadow_transform(LibraryVoidScene.CONTACT_SHADOW_IDX_LECTERN).origin
		if lec_after.z <= lec_before.z + 0.20:
			printerr("  Sombra do atril não avançou no MultiMesh ao puxar (%.3f -> %.3f)." % [lec_before.z, lec_after.z])
			ok = false
		var lec_origin: Vector3 = scene._desk_lectern_root.position
		if absf(lec_after.x - lec_origin.x) > 0.001 or absf(lec_after.z - lec_origin.z) > 0.001:
			printerr("  Sombra do atril divergente da posição real do atril.")
			ok = false

	_dispose_scene_headless(scene)
	_cleanup_tmp_files()
	return ok


func test_dust_calibrated_no_discard_and_parented_to_lamp() -> bool:
	_cleanup_tmp_files()
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var dust_node: MultiMeshInstance3D = scene._dust_multimesh_node
	var lamp_pivot: Node3D = scene._lamp_lean_pivot
	if dust_node == null or lamp_pivot == null:
		printerr("  _dust_multimesh_node ou _lamp_lean_pivot ausente.")
		_dispose_scene_headless(scene)
		_cleanup_tmp_files()
		return false

	if dust_node.get_parent() != lamp_pivot:
		printerr("  _dust_multimesh_node deveria ser filho de _lamp_lean_pivot.")
		ok = false

	var dust_mat: ShaderMaterial = dust_node.material_override as ShaderMaterial
	if dust_mat == null or dust_mat.shader == null:
		printerr("  Material/shader de poeira ausente.")
		ok = false
	else:
		if dust_mat.shader.code.contains("discard"):
			printerr("  Shader de poeira da cena não deve conter 'discard'.")
			ok = false
		if ProceduralMaterialFactory.GPU_DUST_MULTIMESH_SHADER_CODE.contains("discard"):
			printerr("  GPU_DUST_MULTIMESH_SHADER_CODE não deve conter 'discard'.")
			ok = false
		var cone_h: float = float(dust_mat.get_shader_parameter("cone_height"))
		var base_world_y: float = LibraryVoidScene.DESK_SURFACE_Y + dust_node.position.y - cone_h
		if base_world_y < LibraryVoidScene.DESK_SURFACE_Y + 0.005:
			printerr("  Base do cone de poeira atravessa ou toca o tampo: y=%.4f vs mesa=%.4f." % [base_world_y, LibraryVoidScene.DESK_SURFACE_Y])
			ok = false

	# Abajur ligado: visível e dust_time avança
	scene.set_lamp_on(true, false, true)
	if not dust_node.visible:
		printerr("  Poeira deveria estar visível quando o abajur está aceso.")
		ok = false
	var time_on_before: float = float(dust_mat.get_shader_parameter("dust_time"))
	scene._step_psychological_transients(0.25)
	var time_on_after: float = float(dust_mat.get_shader_parameter("dust_time"))
	if time_on_after <= time_on_before:
		printerr("  dust_time deveria avançar com abajur ligado (%.4f -> %.4f)." % [time_on_before, time_on_after])
		ok = false

	# Abajur desligado: invisível e dust_time pausado
	scene.set_lamp_on(false, false, true)
	if dust_node.visible:
		printerr("  Poeira deveria estar oculta quando o abajur está apagado.")
		ok = false
	var time_off_before: float = float(dust_mat.get_shader_parameter("dust_time"))
	scene._step_psychological_transients(0.5)
	var time_off_after: float = float(dust_mat.get_shader_parameter("dust_time"))
	if not is_equal_approx(time_off_after, time_off_before):
		printerr("  dust_time deveria pausar com abajur apagado (%.4f -> %.4f)." % [time_off_before, time_off_after])
		ok = false

	_dispose_scene_headless(scene)
	_cleanup_tmp_files()
	return ok


func test_desk_book_rig_emission_enabled_never_toggles() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig._ready()
	rig.set_open_static(12)

	var left_img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	left_img.fill(Color(0.92, 0.88, 0.80, 1.0))
	var right_img: Image = Image.create(16, 16, false, Image.FORMAT_RGBA8)
	right_img.fill(Color(0.90, 0.86, 0.78, 1.0))
	rig.set_live_page_images(left_img, right_img)

	var ok: bool = true
	var mats: Array[StandardMaterial3D] = [
		rig._open_page_material,
		rig.get_left_live_page_material(),
		rig.get_right_live_page_material(),
		rig._center_gutter_material,
	]

	# Apagado
	rig.set_page_lamp_bounce(0.0)
	for m: StandardMaterial3D in mats:
		if m == null:
			printerr("  Material de página nulo no DeskBookRig.")
			ok = false
			continue
		if not m.emission_enabled:
			printerr("  emission_enabled desligou quando abajur apagado.")
			ok = false
		if not is_equal_approx(m.emission_energy_multiplier, 0.0):
			printerr("  emission_energy_multiplier deveria ser 0.0 apagado, obtido %.4f." % m.emission_energy_multiplier)
			ok = false

	# Aceso
	rig.set_page_lamp_bounce(0.42)
	for m: StandardMaterial3D in mats:
		if m == null:
			continue
		if not m.emission_enabled:
			printerr("  emission_enabled deveria permanecer true aceso.")
			ok = false
		if m.emission_energy_multiplier <= 0.0:
			printerr("  emission_energy_multiplier deveria ser > 0.0 aceso.")
			ok = false

	# Apagado novamente
	rig.set_page_lamp_bounce(0.0)
	for m: StandardMaterial3D in mats:
		if m == null:
			continue
		if not m.emission_enabled or not is_equal_approx(m.emission_energy_multiplier, 0.0):
			printerr("  Ciclo aceso->apagado violou invariante de emission_enabled/energy.")
			ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_hot_paths_recent_stack_hygiene_and_shared_shelf_watcher() -> bool:
	_cleanup_tmp_files()
	var ok: bool = true

	# 1. CameraMicroPhysics reutiliza Dictionary e mantém chaves/valores esperados
	var mp: CameraMicroPhysics = CameraMicroPhysics.new()
	var out_a: Dictionary = mp.step(1.0 / 60.0, 2.8, 2.8, true, 0.02, 0.0)
	var out_b: Dictionary = mp.step(1.0 / 60.0, 2.8, 2.8, true, 0.02, 0.0)
	if not is_same(out_a, out_b):
		printerr("  CameraMicroPhysics.step() deveria reutilizar o mesmo Dictionary de saída.")
		ok = false
	for k: String in ["camera_offset", "camera_roll_rad", "hand_sway_offset", "footstep_triggered", "step_index"]:
		if not out_b.has(k):
			printerr("  Chave ausente em CameraMicroPhysics.step(): %s." % k)
			ok = false
	var out_noop: Dictionary = mp.step(0.0, 0.0, 2.8, true, 0.0, 0.0)
	if not is_same(out_a, out_noop) or bool(out_noop["footstep_triggered"]):
		printerr("  CameraMicroPhysics.step(0.0, ...) falhou em reusar Dictionary ou retornou passo.")
		ok = false

	# 2. AtmosphereScheduler.step_psychological expira cooldowns corretamente
	var sched: AtmosphereScheduler = AtmosphereScheduler.new(42, 60.0, 60.0)
	sched._psych_event_cooldowns["ev_short"] = 0.5
	sched._psych_event_cooldowns["ev_long"] = 5.0
	var ctx: Dictionary = {"events_enabled": true, "modal_open": false, "lamp_on": true, "has_shelves": true}
	sched.step_psychological(1.0, ctx)
	if sched._psych_event_cooldowns.has("ev_short"):
		printerr("  Cooldown 'ev_short' deveria ter expirado após 1.0s.")
		ok = false
	if absf(float(sched._psych_event_cooldowns.get("ev_long", 0.0)) - 4.0) > 0.001:
		printerr("  Cooldown 'ev_long' deveria restar ~4.0s.")
		ok = false

	# 3. DeskBookRig.pick_open_book_local preserva left_page/center/right_page/miss
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig._ready()
	rig.set_open_static(20)
	var hit_l: Dictionary = rig.pick_open_book_local(Vector3(-0.14, 1.0, 0.0), Vector3.DOWN)
	var hit_c: Dictionary = rig.pick_open_book_local(Vector3(0.0, 1.0, 0.0), Vector3.DOWN)
	var hit_r: Dictionary = rig.pick_open_book_local(Vector3(0.14, 1.0, 0.0), Vector3.DOWN)
	var hit_m: Dictionary = rig.pick_open_book_local(Vector3(1.5, 1.0, 1.5), Vector3.DOWN)
	if (
		str(hit_l.get("zone", "")) != "left_page"
		or str(hit_c.get("zone", "")) != "center"
		or str(hit_r.get("zone", "")) != "right_page"
		or bool(hit_m.get("hit", false))
	):
		printerr("  pick_open_book_local divergente: L=%s C=%s R=%s M=%s" % [str(hit_l), str(hit_c), str(hit_r), str(hit_m)])
		ok = false
	rig.free()
	factory.clear_cache()

	# 4. _recent_books_stack invisível não instancia meshes filhos
	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = _build_fixture_snapshot()
	scene.get_reading_state().record_open("src_l32d_alpha", 0, 20, "page:1", 1000)
	scene.get_reading_state().record_open("src_l32d_beta", 0, 12, "page:1", 2000)
	scene._refresh_recent_books_stack()
	if scene._recent_books_stack.get_book_count() != 2:
		printerr("  _recent_books_stack deveria manter contagem lógica 2.")
		ok = false
	if scene._recent_books_stack._books_holder != null and scene._recent_books_stack._books_holder.get_child_count() != 0:
		printerr("  _recent_books_stack invisível não deveria criar meshes filhos.")
		ok = false
	_dispose_scene_headless(scene)

	# 5. Duas ativações de ShelfWatcher reutilizam exatamente os mesmos recursos
	var w1: ShelfWatcher = ShelfWatcher.new()
	w1.configure(1.0, 0.9, 0.4, 1.8)
	var w2: ShelfWatcher = ShelfWatcher.new()
	w2.configure(-1.0, 0.9, 0.4, 1.8)
	var h1: MeshInstance3D = w1.find_child("HeadMesh", true, false) as MeshInstance3D
	var h2: MeshInstance3D = w2.find_child("HeadMesh", true, false) as MeshInstance3D
	var s1: MeshInstance3D = w1.find_child("ShoulderMesh", true, false) as MeshInstance3D
	var s2: MeshInstance3D = w2.find_child("ShoulderMesh", true, false) as MeshInstance3D
	var e1: MeshInstance3D = w1.find_child("Eye_L", true, false) as MeshInstance3D
	var e2: MeshInstance3D = w2.find_child("Eye_L", true, false) as MeshInstance3D
	if (
		h1 == null or h2 == null or s1 == null or s2 == null or e1 == null or e2 == null
		or h1.mesh != h2.mesh
		or h1.material_override != h2.material_override
		or s1.mesh != s2.mesh
		or s1.material_override != s2.material_override
		or e1.mesh != e2.mesh
		or e1.material_override != e2.material_override
	):
		printerr("  Instâncias de ShelfWatcher não compartilharam recursos de mesh/material.")
		ok = false
	w1.free()
	w2.free()

	_cleanup_tmp_files()
	return ok


func test_hd4000_budget_and_clean_teardown() -> bool:
	_cleanup_tmp_files()
	var ok: bool = true

	var checked_files: Array[String] = [
		"res://core/render/procedural_material_factory.gd",
		"res://core/queries/camera_micro_physics.gd",
		"res://core/queries/atmosphere_scheduler.gd",
		"res://scenes/library_void_scene.gd",
		"res://scenes/desk_book_rig.gd",
		"res://scenes/shelf_watcher.gd",
	]
	for path: String in checked_files:
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("COMPRESS_S3TC"):
			printerr("  Uso proibido de COMPRESS_S3TC encontrado em %s." % path)
			ok = false

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = _build_fixture_snapshot()
	scene.get_reading_state().record_open("src_l32d_alpha", 0, 20, "page:1", 1000)
	scene._refresh_recent_books_stack()

	if _count_dynamic_lights(scene) != 1:
		printerr("  dynamic_light_count violado: %d." % _count_dynamic_lights(scene))
		ok = false
	if _count_reflection_probes(scene) != 0:
		printerr("  ReflectionProbe proibido detectado na cena.")
		ok = false

	scene.set_lamp_on(false, false, true)
	scene.set_lamp_on(true, false, true)
	scene.set_lectern_pulled(true, false, false)
	scene.set_postit_pad_position("yellow", Vector2(-0.85, 0.30))
	scene._step_psychological_transients(0.1)

	var w: ShelfWatcher = ShelfWatcher.new()
	w.configure(1.0, 0.9, 0.4, 1.8)
	w.free()

	_dispose_scene_headless(scene)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos após teardown (antes=%d, depois=%d)." % [orphans_before, orphans_after])
		ok = false

	_cleanup_tmp_files()
	return ok
