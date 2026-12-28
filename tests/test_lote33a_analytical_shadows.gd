class_name TestLote33aAnalyticalShadows
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote33a_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote33a_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote33a_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_analytical_shadow_shaders_no_shadow_maps_and_no_discard", "callable": Callable(self, "test_analytical_shadow_shaders_no_shadow_maps_and_no_discard")},
		{"name": "test_desk_shadow_config_alignment_and_material_helpers", "callable": Callable(self, "test_desk_shadow_config_alignment_and_material_helpers")},
		{"name": "test_desk_floor_and_dais_shadow_uniforms_dirty_check", "callable": Callable(self, "test_desk_floor_and_dais_shadow_uniforms_dirty_check")},
		{"name": "test_shelf_shadows_multimesh_single_draw_call_and_ground_only", "callable": Callable(self, "test_shelf_shadows_multimesh_single_draw_call_and_ground_only")},
		{"name": "test_lote32d_and_taygeta_contracts_preserved", "callable": Callable(self, "test_lote32d_and_taygeta_contracts_preserved")},
		{"name": "test_hd4000_budget_and_clean_teardown", "callable": Callable(self, "test_hd4000_budget_and_clean_teardown")},
	]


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


func _build_fixture_snapshot(source_count: int) -> CatalogSnapshot:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(source_count):
		var source_id: String = "src_l33a_%02d" % i
		sources.append(SourceRecord.new(
			source_id,
			"Livro de teste %02d" % (i + 1),
			"pdf_doc",
			2026,
			"2026-12-28",
			"user://inexistente_l33a_%02d.pdf" % i,
			2,
			"page",
			"#8C3B2B"
		))
		anchors.append(AnchorRecord.new(
			"anc_l33a_%02d_1" % i,
			source_id,
			"page:1",
			"Página 1",
			"2026-12-28",
			"Texto de fixture do Lote 33A.",
			["lote33a"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l33a_fixture", "2026-12-28T00:00:00Z", sources, anchors)


func _set_architecture_mode(scene: LibraryVoidScene, mode: String) -> void:
	var settings_copy: UserSettings = UserSettings.new()
	settings_copy.apply_from_dictionary(scene.get_user_settings().to_dictionary())
	settings_copy.architecture_mode = mode
	scene._on_settings_panel_changed(settings_copy)


func _make_key_event(keycode: Key) -> InputEventKey:
	var ev: InputEventKey = InputEventKey.new()
	ev.pressed = true
	ev.echo = false
	ev.keycode = keycode
	return ev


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


func _count_physics_colliders(node: Node) -> int:
	var count: int = 1 if (node is CollisionShape3D or node is PhysicsBody3D) else 0
	for child: Node in node.get_children():
		count += _count_physics_colliders(child)
	return count


func _count_named_nodes(node: Node, target_name: String) -> int:
	var count: int = 1 if node.name == target_name else 0
	for child: Node in node.get_children():
		count += _count_named_nodes(child, target_name)
	return count


func test_analytical_shadow_shaders_no_shadow_maps_and_no_discard() -> bool:
	var ok: bool = true
	var inc_code: String = FileAccess.get_file_as_string(DeskShadowConfig.DESK_AREA_SHADOW_INC_PATH)
	var floor_code: String = FileAccess.get_file_as_string(DeskShadowConfig.VOID_FLOOR_SHADOW_SHADER_PATH)
	var dais_code: String = FileAccess.get_file_as_string(DeskShadowConfig.DAIS_SHADOW_MULTIPLY_SHADER_PATH)

	var modular_files: Array[Dictionary] = [
		{
			"name": "DESK_AREA_SHADOW_INC",
			"code": inc_code,
			"tokens": [
				"hit_aabb_segment",
				"ray_hits_desk_volumes",
				"eval_desk_area_visibility",
				"eval_desk_contact_ao",
				"bayer4",
				"2.39996323",
				"52.9829189",
				"0.004",
				"0.35",
			],
		},
		{
			"name": "VOID_FLOOR_SHADOW",
			"code": floor_code,
			"tokens": [
				"#include \"res://shaders/shadows/desk_area_shadow.gdshaderinc\"",
				"uniform sampler2D albedo_texture",
				"uniform sampler2D roughness_texture",
				"uniform sampler2D normal_texture",
				"uniform vec2 uv_scale",
				"uniform vec3 lamp_world_pos",
				"uniform float lamp_lit_factor",
				"uniform float shadow_intensity",
				"uniform float min_ambient_floor",
				"uniform float emitter_radius",
				"uniform float specular_shadow_floor",
				"uniform float contact_ao_radius",
				"uniform float contact_ao_strength",
				"uniform int debug_shadow_mask",
				"ALBEDO = col;",
				"void light()",
			],
		},
		{
			"name": "DAIS_SHADOW_MULTIPLY",
			"code": dais_code,
			"tokens": [
				"blend_mul",
				"unshaded",
				"#include \"res://shaders/shadows/desk_area_shadow.gdshaderinc\"",
				"eval_desk_area_visibility",
				"eval_desk_contact_ao",
				"bayer4",
				"uniform vec3 lamp_world_pos",
				"uniform float lamp_lit_factor",
				"uniform float min_ambient_floor",
				"uniform float emitter_radius",
			],
		},
	]
	for entry: Dictionary in modular_files:
		var shader_name: String = str(entry["name"])
		var code: String = str(entry["code"])
		if code.is_empty():
			printerr("  [%s] Arquivo de shader ausente ou vazio." % shader_name)
			ok = false
			continue
		if code.contains("discard"):
			printerr("  [%s] Shader modular não deve conter 'discard'." % shader_name)
			ok = false
		if code.contains("tanh"):
			printerr("  [%s] Shader modular não deve conter 'tanh' (compatibilidade GLSL ES 3.0)." % shader_name)
			ok = false
		for token: String in entry["tokens"]:
			if not code.contains(token):
				printerr("  [%s] Token esperado ausente: %s." % [shader_name, token])
				ok = false

	if floor_code.contains("bounce_fill"):
		printerr("  [VOID_FLOOR_SHADOW] Não deve conter 'bounce_fill' artificial.")
		ok = false

	var factory_src: String = FileAccess.get_file_as_string("res://core/render/procedural_material_factory.gd")
	if factory_src.contains("FLOOR_ANALYTICAL_SHADOW_SHADER_CODE") or factory_src.contains("DESK_SHADOW_MULTIPLY_SHADER_CODE"):
		printerr("  ProceduralMaterialFactory ainda contém constantes inline legadas de sombra do chão/pódio.")
		ok = false
	if not factory_src.contains("const FAUX_BOUNCE_SHADER_CODE") or not factory_src.contains("const SHELF_PROJECTED_SHADOW_SHADER_CODE"):
		printerr("  Constantes intactas FAUX_BOUNCE_SHADER_CODE ou SHELF_PROJECTED_SHADOW_SHADER_CODE ausentes.")
		ok = false

	var shader_contracts: Array[Dictionary] = [
		{
			"name": "SHELF_PROJECTED_SHADOW",
			"code": ProceduralMaterialFactory.SHELF_PROJECTED_SHADOW_SHADER_CODE,
			"uniforms": ["lamp_world_pos", "lamp_lit_factor"],
		},
		{
			"name": "FAUX_BOUNCE",
			"code": ProceduralMaterialFactory.FAUX_BOUNCE_SHADER_CODE,
			"uniforms": [
				"lamp_world_pos",
				"lamp_lit_factor",
				"desk_caster_book_active",
				"desk_caster_stack_active",
				"lamp_base_contact_strength",
			],
		},
	]
	for entry: Dictionary in shader_contracts:
		var shader_name: String = str(entry["name"])
		var code: String = str(entry["code"])
		if code.contains("discard"):
			printerr("  [%s] Shader analítico não deve conter 'discard'." % shader_name)
			ok = false
		for uniform_name: String in entry["uniforms"]:
			if not code.contains("uniform ") or not code.contains(uniform_name):
				printerr("  [%s] Uniform esperado ausente: %s." % [shader_name, uniform_name])
				ok = false

	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var floor_wood_resource: Material = factory.get_wood_material("floor_wood")
	if not (floor_wood_resource is StandardMaterial3D):
		printerr("  get_wood_material('floor_wood') deixou de retornar StandardMaterial3D.")
		ok = false
	else:
		var floor_wood: StandardMaterial3D = floor_wood_resource as StandardMaterial3D
		var albedo_before: Texture2D = floor_wood.albedo_texture
		var roughness_before: Texture2D = floor_wood.roughness_texture
		var normal_before: Texture2D = floor_wood.normal_texture
		var next_pass_before: Material = floor_wood.next_pass
		var floor_shadow: ShaderMaterial = factory.get_floor_analytical_shadow_material(floor_wood)
		if floor_shadow == null or floor_shadow.shader == null:
			printerr("  Falha ao criar o material modular do piso.")
			ok = false
		elif floor_shadow.shader.resource_path != DeskShadowConfig.VOID_FLOOR_SHADOW_SHADER_PATH:
			printerr("  Shader do piso deveria carregar de %s; obtido '%s'." % [DeskShadowConfig.VOID_FLOOR_SHADOW_SHADER_PATH, floor_shadow.shader.resource_path])
			ok = false
		if (
			floor_wood.albedo_texture != albedo_before
			or floor_wood.roughness_texture != roughness_before
			or floor_wood.normal_texture != normal_before
			or floor_wood.next_pass != next_pass_before
			or floor_wood.shading_mode != BaseMaterial3D.SHADING_MODE_PER_PIXEL
		):
			printerr("  Material compartilhado floor_wood foi alterado pelo passe analítico.")
			ok = false

	var desk_pass: ShaderMaterial = factory.get_desk_shadow_multiply_pass_material()
	var shelf_shadow: ShaderMaterial = factory.get_shelf_projected_shadow_material()
	if desk_pass == null or desk_pass.shader == null or shelf_shadow == null or shelf_shadow.shader == null:
		printerr("  Falha ao criar os materiais analíticos da mesa/estantes.")
		ok = false
	elif desk_pass.shader.resource_path != DeskShadowConfig.DAIS_SHADOW_MULTIPLY_SHADER_PATH:
		printerr("  Shader multiplicativo do pódio deveria carregar de %s; obtido '%s'." % [DeskShadowConfig.DAIS_SHADOW_MULTIPLY_SHADER_PATH, desk_pass.shader.resource_path])
		ok = false

	var scene: LibraryVoidScene = _boot_scene_headless()
	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	if warm_light == null or warm_light.shadow_enabled:
		printerr("  WarmDeskLight deve existir com shadow_enabled == false.")
		ok = false
	_dispose_scene_headless(scene)
	factory.clear_cache()
	return ok


func test_desk_shadow_config_alignment_and_material_helpers() -> bool:
	var ok: bool = true
	var config_src: String = FileAccess.get_file_as_string("res://core/render/desk_shadow_config.gd")
	if config_src.is_empty():
		printerr("  core/render/desk_shadow_config.gd ausente ou vazio.")
		return false
	for forbidden: String in ["Node", "SceneTree"]:
		if config_src.contains(forbidden):
			printerr("  DeskShadowConfig (core/) não deve referenciar '%s'." % forbidden)
			ok = false

	var desk_mesh: ArrayMesh = ProceduralMeshBakery.build_desk_wood_mesh(
		Vector3(2.2, 0.08, 1.05),
		0.74,
		0.08,
		0.085,
		6,
		501
	)
	var mesh_aabb: AABB = desk_mesh.get_aabb()
	var mesh_min: Vector3 = mesh_aabb.position
	var mesh_max: Vector3 = mesh_aabb.position + mesh_aabb.size
	if (
		absf(DeskShadowConfig.DESK_TOP_MIN.x - mesh_min.x) > 0.001
		or absf(DeskShadowConfig.DESK_TOP_MAX.x - mesh_max.x) > 0.001
		or absf(DeskShadowConfig.DESK_TOP_MIN.z - mesh_min.z) > 0.001
		or absf(DeskShadowConfig.DESK_TOP_MAX.z - mesh_max.z) > 0.001
		or absf(DeskShadowConfig.DESK_TOP_MAX.y - mesh_max.y) > 0.001
		or absf(DeskShadowConfig.LEG_MIN_Y - mesh_min.y) > 0.001
		or not is_equal_approx(DeskShadowConfig.DESK_TOP_MIN.y, 0.74)
		or not is_equal_approx(DeskShadowConfig.LEG_MAX_Y, 0.74)
		or not is_equal_approx(DeskShadowConfig.LEG_HALF_SIZE, 0.04)
		or DeskShadowConfig.LEG_POSITIONS_XZ.size() != 4
	):
		printerr("  Dimensões de DeskShadowConfig desalinhadas do AABB real da mesa (%s .. %s)." % [str(mesh_min), str(mesh_max)])
		ok = false

	if (
		not is_equal_approx(DeskShadowConfig.EMITTER_RADIUS, 0.145)
		or not is_equal_approx(DeskShadowConfig.LAMP_SHADOW_Y_BIAS, 0.0)
		or not is_equal_approx(DeskShadowConfig.FLOOR_DIFFUSE_SHADOW_FLOOR, 0.16)
		or not is_equal_approx(DeskShadowConfig.FLOOR_SPECULAR_SHADOW_FLOOR, 0.05)
		or not is_equal_approx(DeskShadowConfig.DAIS_SHADOW_FLOOR, 0.28)
		or not is_equal_approx(DeskShadowConfig.CONTACT_AO_RADIUS, 0.17)
		or not is_equal_approx(DeskShadowConfig.CONTACT_AO_STRENGTH, 0.55)
	):
		printerr("  Parâmetros calibrados de DeskShadowConfig divergem da especificação.")
		ok = false

	# Null-safety dos helpers
	DeskShadowConfig.apply_to_floor_material(null)
	DeskShadowConfig.apply_to_dais_material(null)

	var floor_mat: ShaderMaterial = ShaderMaterial.new()
	floor_mat.shader = ResourceLoader.load(DeskShadowConfig.VOID_FLOOR_SHADOW_SHADER_PATH) as Shader
	DeskShadowConfig.apply_to_floor_material(floor_mat)
	if (
		(floor_mat.get_shader_parameter("desk_top_min") as Vector3).distance_to(DeskShadowConfig.DESK_TOP_MIN) > 0.0001
		or (floor_mat.get_shader_parameter("desk_top_max") as Vector3).distance_to(DeskShadowConfig.DESK_TOP_MAX) > 0.0001
		or (floor_mat.get_shader_parameter("desk_leg_0_xz") as Vector2).distance_to(DeskShadowConfig.LEG_POSITIONS_XZ[0]) > 0.0001
		or (floor_mat.get_shader_parameter("desk_leg_3_xz") as Vector2).distance_to(DeskShadowConfig.LEG_POSITIONS_XZ[3]) > 0.0001
		or not is_equal_approx(float(floor_mat.get_shader_parameter("emitter_radius")), 0.145)
		or not is_equal_approx(float(floor_mat.get_shader_parameter("lamp_shadow_y_bias")), 0.0)
		or not is_equal_approx(float(floor_mat.get_shader_parameter("min_ambient_floor")), 0.16)
		or not is_equal_approx(float(floor_mat.get_shader_parameter("specular_shadow_floor")), 0.05)
		or not is_equal_approx(float(floor_mat.get_shader_parameter("contact_ao_radius")), 0.17)
		or not is_equal_approx(float(floor_mat.get_shader_parameter("contact_ao_strength")), 0.55)
		or int(floor_mat.get_shader_parameter("debug_shadow_mask")) != 0
	):
		printerr("  DeskShadowConfig.apply_to_floor_material() não aplicou todos os uniforms esperados.")
		ok = false

	var dais_mat: ShaderMaterial = ShaderMaterial.new()
	dais_mat.shader = ResourceLoader.load(DeskShadowConfig.DAIS_SHADOW_MULTIPLY_SHADER_PATH) as Shader
	DeskShadowConfig.apply_to_dais_material(dais_mat)
	if (
		(dais_mat.get_shader_parameter("desk_top_min") as Vector3).distance_to(DeskShadowConfig.DESK_TOP_MIN) > 0.0001
		or (dais_mat.get_shader_parameter("desk_top_max") as Vector3).distance_to(DeskShadowConfig.DESK_TOP_MAX) > 0.0001
		or (dais_mat.get_shader_parameter("desk_leg_1_xz") as Vector2).distance_to(DeskShadowConfig.LEG_POSITIONS_XZ[1]) > 0.0001
		or (dais_mat.get_shader_parameter("desk_leg_2_xz") as Vector2).distance_to(DeskShadowConfig.LEG_POSITIONS_XZ[2]) > 0.0001
		or not is_equal_approx(float(dais_mat.get_shader_parameter("emitter_radius")), 0.145)
		or not is_equal_approx(float(dais_mat.get_shader_parameter("lamp_shadow_y_bias")), 0.0)
		or not is_equal_approx(float(dais_mat.get_shader_parameter("min_ambient_floor")), 0.28)
		or not is_equal_approx(float(dais_mat.get_shader_parameter("contact_ao_radius")), 0.17)
		or not is_equal_approx(float(dais_mat.get_shader_parameter("contact_ao_strength")), 0.55)
	):
		printerr("  DeskShadowConfig.apply_to_dais_material() não aplicou todos os uniforms esperados.")
		ok = false

	return ok


func test_desk_floor_and_dais_shadow_uniforms_dirty_check() -> bool:
	_cleanup_tmp_files()
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	scene._snapshot = _build_fixture_snapshot(1)
	_set_architecture_mode(scene, "tier_2")

	var dais: TaygetaArchitectureRig = scene.get_taygeta_architecture_rig()
	var dais_shadow: ShaderMaterial = dais.get_dais_shadow_material() if dais != null else null
	var floor_shadow: ShaderMaterial = scene._floor_shadow_material
	var desk_shadow: ShaderMaterial = scene._desk_bounce_material
	if dais_shadow == null or floor_shadow == null or desk_shadow == null:
		printerr("  Material de sombra do dais/piso/tampo ausente.")
		_dispose_scene_headless(scene)
		_cleanup_tmp_files()
		return false
	if scene.get_current_architecture_tier() != 2 or scene.find_child("CentralDaisStone", true, false) == null:
		printerr("  Alternar para tier_2 deveria ativar CentralDais.")
		ok = false

	var lamp_pos: Vector3 = scene._compute_lamp_world_pos()
	if (
		not is_equal_approx(float(floor_shadow.get_shader_parameter("min_ambient_floor")), DeskShadowConfig.FLOOR_DIFFUSE_SHADOW_FLOOR)
		or not is_equal_approx(float(floor_shadow.get_shader_parameter("specular_shadow_floor")), DeskShadowConfig.FLOOR_SPECULAR_SHADOW_FLOOR)
		or not is_equal_approx(float(floor_shadow.get_shader_parameter("emitter_radius")), DeskShadowConfig.EMITTER_RADIUS)
		or not is_equal_approx(float(dais_shadow.get_shader_parameter("min_ambient_floor")), DeskShadowConfig.DAIS_SHADOW_FLOOR)
		or not is_equal_approx(float(dais_shadow.get_shader_parameter("emitter_radius")), DeskShadowConfig.EMITTER_RADIUS)
	):
		printerr("  Parâmetros calibrados aplicados na cena divergem de DeskShadowConfig.")
		ok = false
	if dais.get_lamp_world_pos().distance_to(lamp_pos) > 0.001:
		printerr("  TaygetaArchitectureRig não recebeu lamp_world_pos do abajur.")
		ok = false
	for material: ShaderMaterial in [floor_shadow, desk_shadow, dais_shadow]:
		var material_lamp_pos: Vector3 = material.get_shader_parameter("lamp_world_pos") as Vector3
		if material_lamp_pos.distance_to(lamp_pos) > 0.001:
			printerr("  lamp_world_pos divergente em material de sombra: %s." % str(material_lamp_pos))
			ok = false

	var closed_caster_active: float = float(desk_shadow.get_shader_parameter("desk_caster_book_active"))
	var closed_caster_height: float = float(desk_shadow.get_shader_parameter("desk_caster_book_height"))
	scene.set_lamp_on(true, false, true)
	if not scene._open_source_on_desk("src_l33a_00", 0, false):
		printerr("  Falha ao abrir o livro de fixture na mesa.")
		ok = false
	scene._sync_desk_visual_shader_uniforms()
	if (
		float(desk_shadow.get_shader_parameter("desk_caster_book_active")) < 0.5
		or float(desk_shadow.get_shader_parameter("desk_caster_book_height")) >= closed_caster_height
	):
		printerr("  Caster do livro aberto deveria estar ativo e mais baixo que o caster do atril fechado.")
		ok = false
	if (
		not is_equal_approx(float(floor_shadow.get_shader_parameter("lamp_lit_factor")), 1.0)
		or not is_equal_approx(float(desk_shadow.get_shader_parameter("lamp_lit_factor")), 1.0)
		or not is_equal_approx(float(dais_shadow.get_shader_parameter("lamp_lit_factor")), 1.0)
	):
		printerr("  lamp_lit_factor deveria ser 1.0 com o abajur aceso.")
		ok = false

	scene.set_lamp_on(false, false, true)
	scene._sync_desk_visual_shader_uniforms()
	if (
		not is_equal_approx(float(floor_shadow.get_shader_parameter("lamp_lit_factor")), 0.0)
		or not is_equal_approx(float(desk_shadow.get_shader_parameter("lamp_lit_factor")), 0.0)
		or not is_equal_approx(float(dais_shadow.get_shader_parameter("lamp_lit_factor")), 0.0)
	):
		printerr("  lamp_lit_factor deveria ser 0.0 com o abajur apagado.")
		ok = false

	scene.set_lamp_on(true, false, true)
	scene._sync_desk_visual_shader_uniforms()
	scene._close_desk_book_animated()
	scene._sync_desk_visual_shader_uniforms()
	if (
		not is_equal_approx(float(desk_shadow.get_shader_parameter("desk_caster_book_active")), closed_caster_active)
		or not is_equal_approx(float(desk_shadow.get_shader_parameter("desk_caster_book_height")), closed_caster_height)
	):
		printerr("  Caster deveria retornar ao baseline do atril fechado após fechar o livro.")
		ok = false

	var writes_before: int = scene.get_shader_uniform_sync_write_count()
	scene._sync_desk_visual_shader_uniforms()
	scene._sync_desk_visual_shader_uniforms()
	scene._sync_desk_visual_shader_uniforms()
	if scene.get_shader_uniform_sync_write_count() != writes_before:
		printerr("  Dirty-check estrito falhou em repouso: %d escrita(s) redundante(s)." % (scene.get_shader_uniform_sync_write_count() - writes_before))
		ok = false

	_dispose_scene_headless(scene)
	_cleanup_tmp_files()
	return ok


func test_shelf_shadows_multimesh_single_draw_call_and_ground_only() -> bool:
	_cleanup_tmp_files()
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	scene._snapshot = _build_fixture_snapshot(22)
	_set_architecture_mode(scene, "tier_3")
	scene._unhandled_input(_make_key_event(KEY_Q))

	var guard: int = 0
	while not scene._shelf_cascade_projections.is_empty() and guard < 200:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1

	var shadow_node: MultiMeshInstance3D = scene.get_shelf_shadow_multimesh()
	if shadow_node == null or shadow_node.name != "ShelfShadowsMultiMesh":
		printerr("  ShelfShadowsMultiMesh ausente.")
		ok = false
	else:
		if _count_named_nodes(scene, "ShelfShadowsMultiMesh") != 1:
			printerr("  Esperada uma única ShelfShadowsMultiMesh.")
			ok = false
		if shadow_node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			printerr("  ShelfShadowsMultiMesh deve ter cast_shadow == SHADOW_CASTING_SETTING_OFF.")
			ok = false
		if shadow_node.multimesh == null:
			printerr("  ShelfShadowsMultiMesh sem MultiMesh.")
			ok = false
		elif shadow_node.multimesh.instance_count != scene.get_shelf_shadow_count():
			printerr("  Contagem do MultiMesh divergente do número de sombras.")
			ok = false

	var ground_count: int = 0
	var elevated_count: int = 0
	for shelf: ShelfBlock in scene._active_shelves:
		if shelf.get_elevation_tier() == 0:
			ground_count += 1
		else:
			elevated_count += 1
	if scene._active_shelves.size() != 22 or elevated_count == 0:
		printerr("  Fixture tier_3 deveria erguer 22 estantes e incluir estantes elevadas.")
		ok = false
	if scene.get_shelf_shadow_count() != ground_count or ground_count >= scene._active_shelves.size():
		printerr("  Sombras deveriam incluir somente as %d estantes no térreo; obtido %d." % [ground_count, scene.get_shelf_shadow_count()])
		ok = false
	if scene.get_shelf_shadow_count() > 0:
		var shadow_xf: Transform3D = scene.get_shelf_shadow_transform(0)
		var origin: Vector3 = shadow_xf.origin
		if (
			absf(origin.y - 0.0014) > 0.0001
			or is_nan(origin.x) or is_inf(origin.x)
			or is_nan(origin.y) or is_inf(origin.y)
			or is_nan(origin.z) or is_inf(origin.z)
			or shadow_xf.basis.x.length_squared() < 0.001
		):
			printerr("  Transform da sombra não é válido ou não está no chão: %s." % str(shadow_xf))
			ok = false
	else:
		printerr("  Nenhuma sombra de estante foi gerada.")
		ok = false

	scene._unhandled_input(_make_key_event(KEY_Q))
	if scene.get_shelf_shadow_count() != 0:
		printerr("  Recolher estantes deveria zerar get_shelf_shadow_count().")
		ok = false

	_dispose_scene_headless(scene)
	_cleanup_tmp_files()
	return ok


func test_lote32d_and_taygeta_contracts_preserved() -> bool:
	_cleanup_tmp_files()
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	scene._snapshot = _build_fixture_snapshot(1)
	_set_architecture_mode(scene, "tier_2")

	var contact_shadows: MultiMeshInstance3D = scene.get_contact_shadow_multimesh()
	if contact_shadows == null or contact_shadows.multimesh == null or contact_shadows.multimesh.instance_count < 12:
		printerr("  DeskContactShadowsMultiMesh deveria conter >= 12 instâncias.")
		ok = false

	var rig: TaygetaArchitectureRig = scene.get_taygeta_architecture_rig()
	if rig == null or rig.get_current_tier() != 2:
		printerr("  TaygetaArchitectureRig deveria estar em tier_2.")
		ok = false
	elif rig.get_render_node_count() > 6 or _count_physics_colliders(rig) != 0:
		printerr("  Taygeta tier_2 excedeu 6 nós renderizáveis ou contém colisores (render=%d, colliders=%d)." % [rig.get_render_node_count(), _count_physics_colliders(rig)])
		ok = false

	if rig != null:
		var dais_shadow: ShaderMaterial = rig.get_dais_shadow_material()
		var shared_pass: ShaderMaterial = scene._material_factory.get_desk_shadow_multiply_pass_material()
		var dais_stone: MeshInstance3D = rig.find_child("CentralDaisStone", true, false) as MeshInstance3D
		var dais_material: StandardMaterial3D = dais_stone.material_override as StandardMaterial3D if dais_stone != null else null
		if (
			dais_shadow == null
			or shared_pass == null
			or dais_shadow == shared_pass
			or dais_material == null
			or dais_material.next_pass != dais_shadow
		):
			printerr("  Passe do dais deveria ser duplicado e anexado sem substituir o material compartilhado.")
			ok = false
		elif (
			shared_pass.next_pass != null
			or (shared_pass.get_shader_parameter("lamp_world_pos") as Vector3).distance_to(Vector3(0.54, 1.34, 0.04)) > 0.001
			or not is_equal_approx(float(shared_pass.get_shader_parameter("lamp_lit_factor")), 1.0)
		):
			printerr("  Material multiply compartilhado da ProceduralMaterialFactory foi mutado.")
			ok = false

	_dispose_scene_headless(scene)
	_cleanup_tmp_files()
	return ok


func test_hd4000_budget_and_clean_teardown() -> bool:
	_cleanup_tmp_files()
	var ok: bool = true
	for path: String in [
		"res://core/render/desk_shadow_config.gd",
		"res://core/render/procedural_material_factory.gd",
		"res://shaders/shadows/desk_area_shadow.gdshaderinc",
		"res://shaders/shadows/void_floor_shadow.gdshader",
		"res://shaders/shadows/dais_shadow_multiply.gdshader",
		"res://scenes/taygeta_architecture_rig.gd",
		"res://scenes/library_void_scene.gd",
	]:
		var source_text: String = FileAccess.get_file_as_string(path)
		if source_text.contains("COMPRESS_S3TC"):
			printerr("  Uso proibido de COMPRESS_S3TC encontrado em %s." % path)
			ok = false

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	if _count_dynamic_lights(scene) != 1:
		printerr("  dynamic_light_count deveria ser 1; obtido %d." % _count_dynamic_lights(scene))
		ok = false
	if _count_reflection_probes(scene) != 0:
		printerr("  ReflectionProbe proibido detectado na cena.")
		ok = false
	scene.set_lamp_on(false, false, true)
	scene.set_lamp_on(true, false, true)
	_dispose_scene_headless(scene)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos após teardown (antes=%d, depois=%d)." % [orphans_before, orphans_after])
		ok = false
	_cleanup_tmp_files()
	return ok
