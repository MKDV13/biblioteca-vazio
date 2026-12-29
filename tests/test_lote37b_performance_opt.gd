class_name TestLote37bPerformanceOpt
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote37b_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote37b_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote37b_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_shader_alu_optimizations_and_guards", "callable": Callable(self, "test_shader_alu_optimizations_and_guards")},
		{"name": "test_atmosphere_scheduler_empty_backoff_and_readonly_filtering", "callable": Callable(self, "test_atmosphere_scheduler_empty_backoff_and_readonly_filtering")},
		{"name": "test_shared_shaders_prewarm_and_unshaded_mesh_tangents", "callable": Callable(self, "test_shared_shaders_prewarm_and_unshaded_mesh_tangents")},
		{"name": "test_void_audio_player_menger_prewarm_and_distant_cache", "callable": Callable(self, "test_void_audio_player_menger_prewarm_and_distant_cache")},
		{"name": "test_scene_overlay_modal_cull_atlas_batch_dirty_checks_and_budget", "callable": Callable(self, "test_scene_overlay_modal_cull_atlas_batch_dirty_checks_and_budget")},
	]


func _check(cond: bool, msg: String) -> bool:
	if not cond:
		printerr("  [L37B] %s" % msg)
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


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _build_fixture_snapshot(source_count: int) -> CatalogSnapshot:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(source_count):
		var sid: String = "src_l37b_%02d" % i
		sources.append(SourceRecord.new(
			sid,
			"Tomo Otimizado %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-29",
			"user://inexistente_l37b_%02d.pdf" % i,
			2,
			"page",
			"#8C3B2B"
		))
		anchors.append(AnchorRecord.new(
			"anc_l37b_%02d_1" % i,
			sid,
			"page:1",
			"Capítulo 1",
			"2026-12-29",
			"Texto de fixture do Lote 37B.",
			["lote37b"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l37b_fixture", "2026-12-29T00:00:00Z", sources, anchors)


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
	# Em SceneTree real os filhos executam _ready() (ocultando modais) antes do pai.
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


func test_shader_alu_optimizations_and_guards() -> bool:
	var ok: bool = true

	var inc_code: String = FileAccess.get_file_as_string(DeskShadowConfig.DESK_AREA_SHADOW_INC_PATH)
	ok = _check(inc_code.contains("DESK_VOGEL_OFFSETS"), "desk_area_shadow.gdshaderinc sem DESK_VOGEL_OFFSETS.") and ok
	ok = _check(not inc_code.contains("i < 16"), "desk_area_shadow.gdshaderinc ainda contém loop de 16 amostras.") and ok
	ok = _check(inc_code.contains("2.39996323") and inc_code.contains("52.9829189"), "Tokens de sombra obrigatórios removidos.") and ok
	var eval_start: int = inc_code.find("float eval_desk_area_visibility(")
	var eval_end: int = inc_code.find("float eval_desk_area_visibility_lit(")
	var eval_body: String = inc_code.substr(eval_start, maxi(eval_end - eval_start, 0)) if eval_start >= 0 else ""
	ok = _check(not eval_body.is_empty() and not eval_body.contains("sqrt("), "eval_desk_area_visibility ainda contém sqrt().") and ok

	var sponge_code: String = MengerSpongeRig.SPONGE_SHADER_CODE
	ok = _check(sponge_code.contains("if (u_beacon_glow_strength > 0.001)"), "SPONGE_SHADER_CODE sem guarda u_beacon_glow_strength.") and ok
	ok = _check(sponge_code.contains("if (h_from_floor < 0.65)") and sponge_code.contains("h_from_floor > 8.0"), "SPONGE_SHADER_CODE sem guardas de rodapé/friso.") and ok
	ok = _check(not sponge_code.contains("pow("), "SPONGE_SHADER_CODE ainda contém pow().") and ok

	var books_code: String = ProceduralMaterialFactory.SHELF_BOOKS_MULTIMESH_SHADER_CODE
	ok = _check(books_code.contains("GOLD_LIGHT_DIR"), "SHELF_BOOKS_MULTIMESH_SHADER_CODE sem GOLD_LIGHT_DIR pré-normalizado.") and ok
	ok = _check(not books_code.contains("normalize(vec3(0.22, 0.58, 0.78))"), "SHELF_BOOKS_MULTIMESH_SHADER_CODE ainda normaliza constante por fragmento.") and ok
	ok = _check(books_code.contains("if (effective_gold > 0.001)"), "SHELF_BOOKS_MULTIMESH_SHADER_CODE sem guarda effective_gold.") and ok

	var bounce_code: String = ProceduralMaterialFactory.FAUX_BOUNCE_SHADER_CODE
	ok = _check(bounce_code.contains("if (tabletop_mask > 0.001)"), "FAUX_BOUNCE_SHADER_CODE sem guarda tabletop_mask.") and ok

	var proj_code: String = ProceduralMaterialFactory.SHELF_PROJECTED_SHADOW_SHADER_CODE
	ok = _check(proj_code.contains("varying vec2 v_away_local;") and proj_code.contains("varying float v_shadow_len;"), "SHELF_PROJECTED_SHADOW_SHADER_CODE não moveu invariantes para varying.") and ok

	var overlay_code: String = AtmosphereOverlay.ATMOSPHERE_SHADER_CODE
	ok = _check(overlay_code.contains("if (peripheral_tremor > 0.001)"), "AtmosphereOverlay sem guarda peripheral_tremor.") and ok

	return ok


func test_atmosphere_scheduler_empty_backoff_and_readonly_filtering() -> bool:
	var ok: bool = true

	var ro_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events_readonly()
	ok = _check(ro_events.size() == PsychologicalEventCatalog.EXPECTED_EVENT_COUNT, "get_all_events_readonly() deveria retornar 72 eventos.") and ok
	var ro_events_2: Array[Dictionary] = PsychologicalEventCatalog.get_all_events_readonly()
	ok = _check(is_same(ro_events, ro_events_2), "get_all_events_readonly() deveria reutilizar a mesma referência do catálogo.") and ok

	var pub_events: Array[Dictionary] = PsychologicalEventCatalog.get_all_events()
	ok = _check(pub_events.size() == PsychologicalEventCatalog.EXPECTED_EVENT_COUNT and not is_same(pub_events, ro_events), "get_all_events() deveria continuar retornando cópia.") and ok

	var sched: AtmosphereScheduler = AtmosphereScheduler.new(77, 0.2, 0.3)
	sched.set_horror_intensity(3)
	for phobia_id: String in PsychologicalEventCatalog.ALL_PHOBIAS:
		sched.set_phobia_enabled(phobia_id, false)

	var ctx: Dictionary = {
		"events_enabled": true,
		"modal_open": false,
		"lamp_on": true,
		"has_shelves": true,
		"sound_enabled": true,
	}
	var fired_empty: Dictionary = sched.step_psychological(1.0, ctx)
	ok = _check(fired_empty.is_empty(), "step_psychological não deveria disparar sem fobias ativas.") and ok
	ok = _check(sched.get_psych_cooldown_remaining() >= 1.4, "step_psychological deveria aplicar backoff de 1.5s quando eligible está vazio (obtido %.3f)." % sched.get_psych_cooldown_remaining()) and ok

	sched.set_phobia_enabled(PsychologicalEventCatalog.PHOBIA_NYCTOPHOBIA, true)
	var picked: Dictionary = sched.force_pick_psychological_event(ctx, PsychologicalEventCatalog.PHOBIA_NYCTOPHOBIA)
	ok = _check(not picked.is_empty(), "force_pick_psychological_event deveria retornar evento elegível.") and ok
	var picked_id: String = str(picked.get("id", ""))
	picked["phobia"] = "mutated_caller_value"
	var original: Dictionary = PsychologicalEventCatalog.get_event_by_id(picked_id)
	ok = _check(str(original.get("phobia", "")) == PsychologicalEventCatalog.PHOBIA_NYCTOPHOBIA, "Mutar o evento retornado não deve corromper o catálogo interno.") and ok

	return ok


func test_shared_shaders_prewarm_and_unshaded_mesh_tangents() -> bool:
	var ok: bool = true

	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var cs_a: ShaderMaterial = factory.get_contact_shadow_sdf_material("radial", 0.45)
	var cs_b: ShaderMaterial = factory.get_contact_shadow_sdf_material("rounded_rect", 0.72)
	ok = _check(cs_a != cs_b and cs_a.shader != null and cs_a.shader == cs_b.shader, "Variantes de contact_shadow_sdf deveriam compartilhar o mesmo Shader.") and ok

	var ms_a: ShaderMaterial = factory.get_metal_specular_fresnel_pass_material(true)
	var ms_b: ShaderMaterial = factory.get_metal_specular_fresnel_pass_material(false)
	ok = _check(ms_a != ms_b and ms_a.shader != null and ms_a.shader == ms_b.shader, "Variantes de metal_spec_fresnel deveriam compartilhar o mesmo Shader.") and ok

	var base_a: StandardMaterial3D = StandardMaterial3D.new()
	var base_b: StandardMaterial3D = StandardMaterial3D.new()
	var fb_a: ShaderMaterial = factory.get_faux_bounce_material(base_a, Vector3(0.1, 0.2, 0.3), 0.2)
	var fb_b: ShaderMaterial = factory.get_faux_bounce_material(base_b, Vector3(0.4, 0.5, 0.6), 0.4)
	ok = _check(fb_a != fb_b and fb_a.shader != null and fb_a.shader == fb_b.shader, "Variantes de faux_bounce deveriam compartilhar o mesmo Shader.") and ok

	var prewarm_factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var prewarm_size: int = 32
	prewarm_factory.start_prewarm_library_assets(prewarm_size, prewarm_size, prewarm_size, false)
	var deadline_ms: int = Time.get_ticks_msec() + 10000
	while not prewarm_factory.is_prewarm_ready() and Time.get_ticks_msec() < deadline_ms:
		prewarm_factory.poll_prewarm_step(4)
		OS.delay_msec(2)
	ok = _check(prewarm_factory.is_prewarm_ready(), "Prewarm não concluiu no timeout.") and ok
	ok = _check(prewarm_factory._shelf_book_arrays_cache.has(prewarm_size), "Prewarm deveria popular _shelf_book_arrays_cache.") and ok
	ok = _check(prewarm_factory.get_cache_size() == 1 + ProceduralMaterialFactory.BOOK_VARIANT_COUNT + 2, "Prewarm de _shelf_book_arrays_cache não deve inflar _material_cache (obtido %d)." % prewarm_factory.get_cache_size()) and ok
	prewarm_factory.clear_cache()
	factory.clear_cache()

	var bakery_src: String = FileAccess.get_file_as_string("res://core/render/procedural_mesh_bakery.gd")
	ok = _check(bakery_src.contains("static func _finalize_surface(st: SurfaceTool, generate_tangents: bool = true)"), "ProceduralMeshBakery._finalize_surface sem parâmetro opcional generate_tangents.") and ok
	ok = _check(bakery_src.contains("if generate_tangents:\r\n\t\tst.generate_tangents()") or bakery_src.contains("if generate_tangents:\n\t\tst.generate_tangents()"), "ProceduralMeshBakery._finalize_surface não guarda st.generate_tangents().") and ok
	ok = _check(bakery_src.count("_finalize_surface(st, false)") + bakery_src.count("_finalize_surface(st_stone, false)") >= 6, "Esperadas >= 6 chamadas unshaded com generate_tangents = false em ProceduralMeshBakery.") and ok

	# Em Godot 4.8 ArrayMesh sintetiza tangentes octaédricas empacotadas junto com normais; validamos integridade dos meshes.
	var cone_mesh: ArrayMesh = ProceduralMeshBakery.build_lamp_light_cone_mesh()
	var cone_arrays: Array = cone_mesh.surface_get_arrays(0)
	ok = _check(cone_arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array and not (cone_arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).is_empty(), "build_lamp_light_cone_mesh perdeu normais.") and ok

	var drum_mesh: ArrayMesh = ProceduralMeshBakery.build_taygeta_bookshelf_drum_mesh(12.0, 3.65, 2, 16)
	var drum_arrays: Array = drum_mesh.surface_get_arrays(0)
	ok = _check(drum_arrays[Mesh.ARRAY_NORMAL] is PackedVector3Array and not (drum_arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array).is_empty(), "build_taygeta_bookshelf_drum_mesh perdeu normais.") and ok

	var desk_mesh: ArrayMesh = ProceduralMeshBakery.build_desk_wood_mesh(Vector3(2.2, 0.08, 1.05), 0.74)
	var desk_arrays: Array = desk_mesh.surface_get_arrays(0)
	ok = _check(desk_arrays[Mesh.ARRAY_TANGENT] is PackedFloat32Array and not (desk_arrays[Mesh.ARRAY_TANGENT] as PackedFloat32Array).is_empty(), "build_desk_wood_mesh deve manter ARRAY_TANGENT.") and ok

	return ok


func test_void_audio_player_menger_prewarm_and_distant_cache() -> bool:
	var ok: bool = true
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var audio: VoidAudioPlayer = VoidAudioPlayer.new()
	audio._ready()
	audio.flush_prewarm_sync()

	ok = _check(audio._menger_ambient_stream != null, "flush_prewarm_sync() deveria pré-aquecer _menger_ambient_stream.") and ok
	if audio._menger_ambient_stream != null:
		ok = _check(audio._menger_ambient_stream.mix_rate == VoidAudioPlayer.MIX_RATE and audio._menger_ambient_stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "_menger_ambient_stream pré-aquecido com parâmetros inválidos.") and ok
	ok = _check(audio._psych_sfx_cache.is_empty(), "_psych_sfx_cache deve permanecer lazy/vazio após prewarm de boot.") and ok

	var s1: AudioStreamWAV = audio.get_distant_sound_stream(AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE, -0.32, 2, true)
	var s2: AudioStreamWAV = audio.get_distant_sound_stream(AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE, -0.31, 2, true)
	ok = _check(s1 != null and s1 == s2, "get_distant_sound_stream() deveria reutilizar cache quantizado.") and ok
	var st1: AudioStreamWAV = audio.get_distant_sound_stream(AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS, 0.0, 3, false)
	var st2: AudioStreamWAV = audio.get_distant_sound_stream(AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS, 0.0, 3, false)
	ok = _check(st1 != null and st1 == st2 and st1 != s1, "Cache de sons distantes deveria separar subtipos/mono/estereo.") and ok

	audio._exit_tree()
	ok = _check(audio._distant_sound_cache.is_empty(), "_exit_tree() deveria limpar _distant_sound_cache.") and ok
	audio.free()
	ok = _check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before, "VoidAudioPlayer deixou nós órfãos.") and ok
	return ok


func test_scene_overlay_modal_cull_atlas_batch_dirty_checks_and_budget() -> bool:
	_cleanup_tmp_files()
	var ok: bool = true
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))

	var scene: LibraryVoidScene = _boot_scene_headless()
	var overlay: AtmosphereOverlay = scene._atmosphere_overlay
	var overlay_rect: ColorRect = overlay.get_overlay_rect() if overlay != null else null
	ok = _check(overlay != null and overlay_rect != null and overlay.visible and overlay_rect.visible, "AtmosphereOverlay deveria iniciar visível em gameplay.") and ok

	if scene._settings_panel != null:
		scene._settings_panel.visible = true
		scene._sync_atmosphere_overlay_intensity()
		ok = _check(is_equal_approx(overlay.get_intensity_scale(), 0.0), "Com modal opaco aberto, intensity_scale deveria ser 0.0 (obtido %.3f)." % overlay.get_intensity_scale()) and ok
		ok = _check(not overlay.visible and not overlay_rect.visible, "Com modal opaco aberto sem pulso, AtmosphereOverlay deveria ficar oculto.") and ok
		scene._settings_panel.visible = false
		scene._sync_atmosphere_overlay_intensity()
		ok = _check(overlay.visible and overlay_rect.visible and overlay.get_intensity_scale() > 0.0, "Ao fechar modal, AtmosphereOverlay deveria restaurar visibilidade e intensidade.") and ok

	# Batch único no SpineLabelAtlas durante cascata de 6 estantes
	scene._snapshot = _build_fixture_snapshot(6)
	var projections: Array[ShelfProjection] = ShelfQuery.build_all_shelves(scene._snapshot, "by_source", 6)
	var uploads_before: int = scene._spine_label_atlas.get_upload_count()
	scene._present_projections(projections, "Teste Batch 37B")
	var guard: int = 0
	while not scene._shelf_cascade_projections.is_empty() and guard < 80:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1
	var uploads_delta: int = scene._spine_label_atlas.get_upload_count() - uploads_before
	ok = _check(scene._active_shelves.size() == 6 and uploads_delta == 1, "Cascata de 6 estantes deveria fazer exatamente 1 upload no SpineLabelAtlas (delta=%d, estantes=%d)." % [uploads_delta, scene._active_shelves.size()]) and ok

	# Dirty-checks de Taygeta, Menger e poeira invisível durante Menger
	var taygeta: TaygetaArchitectureRig = scene.get_taygeta_architecture_rig()
	taygeta.set_lamp_factor(0.77)
	taygeta.set_lamp_factor(0.7701)
	ok = _check(is_equal_approx(taygeta.get_lamp_factor(), 0.77), "TaygetaArchitectureRig.set_lamp_factor deveria ignorar micro-variação <= 0.0005.") and ok

	var menger: MengerSpongeRig = scene.get_menger_sponge_rig()
	menger._beacon_mesh.visible = false
	menger.update_shader_focus(Vector3(1.0, 2.0, 3.0))
	var hidden_beacon_pos: Vector3 = menger._beacon_material.get_shader_parameter("player_world_pos") as Vector3
	ok = _check(hidden_beacon_pos.distance_to(Vector3(1.0, 2.0, 3.0)) > 0.1, "MengerSpongeRig não deve atualizar uniforms de _beacon_mesh oculto.") and ok
	menger._beacon_mesh.visible = true
	menger.update_shader_focus(Vector3(1.0, 2.0, 3.0))
	var shown_beacon_pos: Vector3 = menger._beacon_material.get_shader_parameter("player_world_pos") as Vector3
	ok = _check(shown_beacon_pos.distance_to(Vector3(1.0, 2.0, 3.0)) <= 0.001, "MengerSpongeRig deveria sincronizar _beacon_mesh quando visível.") and ok

	scene.set_lamp_on(true, false, true)
	scene.enter_menger_noclip("admin_debug")
	var dust_before_menger: float = float(scene._dust_material.get_shader_parameter("dust_time")) if scene._dust_material != null else 0.0
	scene._step_psychological_transients(0.4)
	var dust_after_menger: float = float(scene._dust_material.get_shader_parameter("dust_time")) if scene._dust_material != null else 0.0
	ok = _check(is_equal_approx(dust_before_menger, dust_after_menger), "dust_time deveria congelar durante Esponja de Menger.") and ok
	scene.exit_menger_noclip()

	# Orçamento HD 4000 mantido
	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	ok = _check(warm_light != null and not warm_light.shadow_enabled, "WarmDeskLight deve manter shadow_enabled == false.") and ok
	ok = _check(_count_dynamic_lights(scene) == 1, "dynamic_light_count violado (%d)." % _count_dynamic_lights(scene)) and ok

	for path: String in [
		"res://shaders/shadows/desk_area_shadow.gdshaderinc",
		"res://core/render/procedural_material_factory.gd",
		"res://core/render/procedural_mesh_bakery.gd",
		"res://core/queries/atmosphere_scheduler.gd",
		"res://core/queries/psychological_event_catalog.gd",
		"res://ui/atmosphere_overlay.gd",
		"res://scenes/menger_sponge_rig.gd",
		"res://scenes/taygeta_architecture_rig.gd",
		"res://scenes/shelf_block.gd",
		"res://scenes/void_audio_player.gd",
		"res://scenes/library_void_scene.gd",
	]:
		var src: String = FileAccess.get_file_as_string(path)
		ok = _check(not src.contains("COMPRESS_S3TC"), "Uso proibido de COMPRESS_S3TC em %s." % path) and ok

	_dispose_scene_headless(scene)
	ok = _check(int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before, "Vazamento de nós órfãos após teardown.") and ok
	_cleanup_tmp_files()
	return ok
