class_name TestLote32eGl33VisualShaders
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote32e_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote32e_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote32e_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_bayer4_dithering_present_in_3d_gradient_shaders", "callable": Callable(self, "test_bayer4_dithering_present_in_3d_gradient_shaders")},
		{"name": "test_atmosphere_overlay_centered_grain_and_zero_overdraw", "callable": Callable(self, "test_atmosphere_overlay_centered_grain_and_zero_overdraw")},
		{"name": "test_analytical_specular_and_fresnel_on_brass_wood_and_spines", "callable": Callable(self, "test_analytical_specular_and_fresnel_on_brass_wood_and_spines")},
		{"name": "test_open_book_indirect_bounce_and_dirty_check_sync", "callable": Callable(self, "test_open_book_indirect_bounce_and_dirty_check_sync")},
		{"name": "test_hd4000_budget_no_s3tc_and_clean_teardown", "callable": Callable(self, "test_hd4000_budget_no_s3tc_and_clean_teardown")},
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


func _check_material_tex_size(mat: StandardMaterial3D, max_side: int, label: String) -> bool:
	if mat == null:
		printerr("  [%s] Material nulo." % label)
		return false
	for tex: Texture2D in [mat.albedo_texture, mat.roughness_texture, mat.normal_texture, mat.metallic_texture]:
		if tex == null:
			continue
		if tex.get_width() > max_side or tex.get_height() > max_side:
			printerr("  [%s] Textura excede %dx%d: %dx%d." % [label, max_side, max_side, tex.get_width(), tex.get_height()])
			return false
	return true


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
		"src_l32e_alpha",
		"Óptica do Abismo",
		"pdf_doc",
		2026,
		"2026-12-27",
		"user://inexistente_l32e_a.pdf",
		24,
		"page",
		"#6A3224"
	)
	var anchors: Array[AnchorRecord] = [
		AnchorRecord.new("anc_l32e_a1", src_a.id, "page:1", "Página 1", "2026-12-27", "Texto de teste para bounce.", ["lote32e"], {}),
		AnchorRecord.new("anc_l32e_a2", src_a.id, "page:2", "Página 2", "2026-12-27", "Segunda página de teste.", ["lote32e"], {}),
	]
	return CatalogSnapshot.new("1.0.0", "l32e_fixture", "2026-12-27T00:00:00Z", [src_a], anchors)


func test_bayer4_dithering_present_in_3d_gradient_shaders() -> bool:
	var ok: bool = true
	var shaders_to_check: Array[Dictionary] = [
		{"name": "FAUX_BOUNCE", "code": ProceduralMaterialFactory.FAUX_BOUNCE_SHADER_CODE, "no_discard": false},
		{"name": "LAMP_LIGHT_CONE", "code": ProceduralMaterialFactory.LAMP_LIGHT_CONE_SHADER_CODE, "no_discard": true},
		{"name": "TAYGETA_DRUM", "code": TaygetaArchitectureRig.BOOKSHELF_DRUM_SHADER_CODE, "no_discard": false},
		{"name": "TAYGETA_STONE", "code": TaygetaArchitectureRig.STONE_SHELL_SHADER_CODE, "no_discard": false},
		{"name": "TAYGETA_BALUSTRADE", "code": TaygetaArchitectureRig.BALUSTRADE_SHADER_CODE, "no_discard": false},
		{"name": "MENGER_SPONGE", "code": MengerSpongeRig.SPONGE_SHADER_CODE, "no_discard": false},
		{"name": "MENGER_BEACON", "code": MengerSpongeRig.BEACON_SHADER_CODE, "no_discard": false},
	]
	for entry: Dictionary in shaders_to_check:
		var lbl: String = str(entry["name"])
		var code: String = str(entry["code"])
		if not code.contains("bayer4") or not code.contains("FRAGCOORD.xy") or not code.contains("255.0"):
			printerr("  [%s] Dithering Bayer 4x4 ausente ou incompleto." % lbl)
			ok = false
		if bool(entry["no_discard"]) and code.contains("discard"):
			printerr("  [%s] Shader transparente/aditivo não deve usar discard." % lbl)
			ok = false

	# Instanciação limpa de rigs e materiais para garantir zero falha de criação
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var cone_mat: ShaderMaterial = factory.get_lamp_light_cone_material()
	var desk_std: StandardMaterial3D = factory.get_wood_material("desk_wood", 32)
	var bounce_mat: ShaderMaterial = factory.get_faux_bounce_material(desk_std, Vector3(0.64, 0.84, -0.14), 0.16)
	if cone_mat == null or cone_mat.shader == null or bounce_mat == null or bounce_mat.shader == null:
		printerr("  Falha ao criar ShaderMaterials de cone/faux_bounce.")
		ok = false

	var taygeta: TaygetaArchitectureRig = TaygetaArchitectureRig.new()
	taygeta.set_material_factory(factory)
	taygeta._ready()
	var menger: MengerSpongeRig = MengerSpongeRig.new()
	menger._ready()
	taygeta.free()
	menger.free()
	factory.clear_cache()
	return ok


func test_atmosphere_overlay_centered_grain_and_zero_overdraw() -> bool:
	var overlay: AtmosphereOverlay = AtmosphereOverlay.new()
	overlay._ready()
	var ok: bool = true

	var mat: ShaderMaterial = overlay.get_shader_material()
	var rect: ColorRect = overlay.get_overlay_rect()
	if mat == null or mat.shader == null or rect == null:
		printerr("  AtmosphereOverlay sem ShaderMaterial ou ColorRect.")
		overlay.free()
		return false

	var code: String = mat.shader.code
	if not code.contains("hash12(px + vec2(frame_tick * 17.0, frame_tick * 31.0)) - 0.5"):
		printerr("  Grão hash12 não está centrado em [-0.5, +0.5].")
		ok = false
	if not code.contains("interleaved_gradient_noise") or not code.contains("52.9829189"):
		printerr("  Debanding IGN foi removido acidentalmente.")
		ok = false

	# Com opção ligada e escala padrão, ColorRect visível
	if not rect.visible:
		printerr("  ColorRect deveria iniciar visível com grain_vignette_enabled = true.")
		ok = false

	# Desliga grain_vignette sem pulso ativo -> zero overdraw
	overlay.grain_vignette_enabled = false
	if rect.visible:
		printerr("  ColorRect deveria ficar visible == false quando grain_vignette_enabled == false e sem pulso.")
		ok = false

	# Pulso psicológico ativo deve religar o ColorRect automaticamente
	overlay.trigger_visual_pulse(AtmosphereOverlay.PULSE_COLD_FLASH, 0.6, 0.5)
	if not rect.visible:
		printerr("  ColorRect deveria religar quando um pulso psicológico é disparado.")
		ok = false

	# Após expirar o pulso, ColorRect volta a visible == false
	overlay.step_visual_pulses(0.6)
	if rect.visible:
		printerr("  ColorRect deveria voltar a visible == false após expiração do pulso.")
		ok = false

	# Reativar grain_vignette_enabled deve religar o ColorRect
	overlay.grain_vignette_enabled = true
	if not rect.visible:
		printerr("  ColorRect deveria religar quando grain_vignette_enabled volta para true.")
		ok = false

	overlay.free()
	return ok


func test_analytical_specular_and_fresnel_on_brass_wood_and_spines() -> bool:
	var ok: bool = true

	# 1. Lombadas MultiMesh: Fresnel de couro + centelha dourada, sem COLOR.
	var mm_code: String = ProceduralMaterialFactory.SHELF_BOOKS_MULTIMESH_SHADER_CODE
	if mm_code.contains("COLOR."):
		printerr("  SHELF_BOOKS_MULTIMESH_SHADER_CODE não deve referenciar COLOR.")
		ok = false
	for token: String in ["v_style_index < 0.5", "gold_mask", "fresnel_grazing", "spec_sheen", "pow(1.0 - max(dot(n_dir, v_dir), 0.0), 4.0)"]:
		if not mm_code.contains(token):
			printerr("  Token ausente em SHELF_BOOKS_MULTIMESH_SHADER_CODE: %s" % token)
			ok = false

	# 2. Latão e metal com next_pass analítico + Schlick Fresnel preservando StandardMaterial3D e cache
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var brass_mat: StandardMaterial3D = factory.get_lamp_brass_material(256)
	var metal_mat: StandardMaterial3D = factory.get_lamp_metal_material(256)
	if factory.get_cache_size() != 2:
		printerr("  Pass auxiliar de Fresnel não deve poluir _material_cache (esperado 2, obtido %d)." % factory.get_cache_size())
		ok = false
	if not _check_material_tex_size(brass_mat, 256, "lamp_brass"):
		ok = false
	if not _check_material_tex_size(metal_mat, 256, "lamp_metal"):
		ok = false

	var brass_pass: ShaderMaterial = brass_mat.next_pass as ShaderMaterial
	var metal_pass: ShaderMaterial = metal_mat.next_pass as ShaderMaterial
	if brass_pass == null or metal_pass == null or brass_pass.shader == null or metal_pass.shader == null:
		printerr("  lamp_brass/lamp_metal sem next_pass ShaderMaterial de especular/Fresnel.")
		ok = false
	else:
		var mcode: String = brass_pass.shader.code
		if mcode.contains("discard"):
			printerr("  METAL_SPECULAR_FRESNEL_SHADER_CODE não deve conter discard.")
			ok = false
		for token: String in ["lamp_world_pos", "lamp_lit_factor", "schlick_h", "fresnel_rim", "pow(1.0 - ndotv, 4.0)"]:
			if not mcode.contains(token):
				printerr("  Token ausente em METAL_SPECULAR_FRESNEL_SHADER_CODE: %s" % token)
				ok = false

	# 3. Madeira envernizada da mesa: especular/Fresnel e uniforms do bounce do livro aberto
	var fcode: String = ProceduralMaterialFactory.FAUX_BOUNCE_SHADER_CODE
	for token: String in ["lamp_world_pos", "lamp_lit_factor", "varnish_spec_strength", "fresnel_wood", "book_bounce_pos", "book_open_factor", "book_bounce"]:
		if not fcode.contains(token):
			printerr("  Token ausente em FAUX_BOUNCE_SHADER_CODE: %s" % token)
			ok = false

	factory.clear_cache()
	if factory.get_cache_size() != 0:
		printerr("  clear_cache() não zerou cache.")
		ok = false
	return ok


func test_open_book_indirect_bounce_and_dirty_check_sync() -> bool:
	_cleanup_tmp_files()
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene._snapshot = _build_fixture_snapshot()
	var desk_mat: ShaderMaterial = scene._desk_bounce_material
	var lectern_mat: ShaderMaterial = scene._lectern_bounce_material
	if desk_mat == null or lectern_mat == null:
		printerr("  Materiais faux bounce da mesa/atril ausentes na cena.")
		_dispose_scene_headless(scene)
		_cleanup_tmp_files()
		return false

	# Em repouso (sem livro aberto): book_open_factor == 0.0
	if not is_equal_approx(float(desk_mat.get_shader_parameter("book_open_factor")), 0.0):
		printerr("  book_open_factor na mesa deveria iniciar em 0.0.")
		ok = false
	if not is_equal_approx(float(lectern_mat.get_shader_parameter("book_open_factor")), 0.0):
		printerr("  book_open_factor no atril deveria iniciar em 0.0.")
		ok = false

	# Dirty-check: chamadas repetidas sem alteração real não gravam uniforms
	var writes_before: int = scene.get_shader_uniform_sync_write_count()
	scene._sync_desk_visual_shader_uniforms()
	scene._sync_desk_visual_shader_uniforms()
	scene._sync_desk_visual_shader_uniforms()
	var writes_after_noop: int = scene.get_shader_uniform_sync_write_count()
	if writes_after_noop != writes_before:
		printerr("  Dirty-check falhou: %d escrita(s) redundante(s) sem mudança de estado." % (writes_after_noop - writes_before))
		ok = false

	# Abrir livro com lâmpada acesa -> book_open_factor > 0.0
	scene.set_lamp_on(true, false, true)
	if not scene._open_source_on_desk("src_l32e_alpha", 0, false):
		printerr("  Falha ao abrir src_l32e_alpha na mesa.")
		ok = false
	if float(desk_mat.get_shader_parameter("book_open_factor")) <= 0.0:
		printerr("  book_open_factor na mesa deveria ser > 0.0 com livro aberto e lâmpada acesa.")
		ok = false
	if float(lectern_mat.get_shader_parameter("book_open_factor")) <= 0.0:
		printerr("  book_open_factor no atril deveria ser > 0.0 com livro aberto e lâmpada acesa.")
		ok = false

	# Apagar lâmpada -> zera book_open_factor e lamp_lit_factor
	scene.set_lamp_on(false, false, true)
	if not is_equal_approx(float(desk_mat.get_shader_parameter("book_open_factor")), 0.0):
		printerr("  book_open_factor deveria zerar quando o abajur está apagado.")
		ok = false
	if not is_equal_approx(float(desk_mat.get_shader_parameter("lamp_lit_factor")), 0.0):
		printerr("  lamp_lit_factor deveria zerar quando o abajur está apagado.")
		ok = false
	if scene._lamp_brass_fresnel_material != null and not is_equal_approx(float(scene._lamp_brass_fresnel_material.get_shader_parameter("lamp_lit_factor")), 0.0):
		printerr("  lamp_lit_factor do latão deveria acompanhar o abajur apagado.")
		ok = false

	# Religar lâmpada -> restaura book_open_factor > 0.0
	scene.set_lamp_on(true, false, true)
	if float(desk_mat.get_shader_parameter("book_open_factor")) <= 0.0:
		printerr("  book_open_factor deveria voltar a > 0.0 ao religar o abajur.")
		ok = false

	# Puxar atril deve atualizar book_bounce_pos
	var book_pos_flat: Vector3 = desk_mat.get_shader_parameter("book_bounce_pos") as Vector3
	scene.set_lectern_pulled(true, false, false)
	var book_pos_lectern: Vector3 = desk_mat.get_shader_parameter("book_bounce_pos") as Vector3
	if book_pos_flat.distance_to(book_pos_lectern) < 0.02:
		printerr("  book_bounce_pos deveria acompanhar o livro ao puxar o atril.")
		ok = false

	# Fechar livro -> book_open_factor volta para 0.0
	scene._close_desk_book_animated()
	if not is_equal_approx(float(desk_mat.get_shader_parameter("book_open_factor")), 0.0):
		printerr("  book_open_factor deveria voltar para 0.0 após fechar o livro.")
		ok = false
	if not is_equal_approx(float(lectern_mat.get_shader_parameter("book_open_factor")), 0.0):
		printerr("  book_open_factor do atril deveria voltar para 0.0 após fechar o livro.")
		ok = false

	_dispose_scene_headless(scene)
	_cleanup_tmp_files()
	return ok


func test_hd4000_budget_no_s3tc_and_clean_teardown() -> bool:
	_cleanup_tmp_files()
	var ok: bool = true

	var checked_files: Array[String] = [
		"res://core/render/procedural_material_factory.gd",
		"res://scenes/taygeta_architecture_rig.gd",
		"res://scenes/menger_sponge_rig.gd",
		"res://scenes/library_void_scene.gd",
		"res://ui/atmosphere_overlay.gd",
	]
	for path: String in checked_files:
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("COMPRESS_S3TC"):
			printerr("  Uso proibido de COMPRESS_S3TC encontrado em %s." % path)
			ok = false

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = _build_fixture_snapshot()

	if _count_dynamic_lights(scene) != 1:
		printerr("  dynamic_light_count violado: %d." % _count_dynamic_lights(scene))
		ok = false
	if _count_reflection_probes(scene) != 0:
		printerr("  ReflectionProbe proibido detectado na cena.")
		ok = false

	scene._open_source_on_desk("src_l32e_alpha", 0, false)
	scene.set_lamp_on(false, false, true)
	scene.set_lamp_on(true, false, true)
	scene._close_desk_book_animated()
	_dispose_scene_headless(scene)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos após teardown (antes=%d, depois=%d)." % [orphans_before, orphans_after])
		ok = false

	_cleanup_tmp_files()
	return ok
