class_name TestLote31bLampAndRecentBookCraft
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote31b_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote31b_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote31b_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_lamp_multimaterial_geometry_and_lighting_reaction", "callable": Callable(self, "test_lamp_multimaterial_geometry_and_lighting_reaction")},
		{"name": "test_recent_book_clean_geometry_no_clipping_and_picking", "callable": Callable(self, "test_recent_book_clean_geometry_no_clipping_and_picking")},
		{"name": "test_lamp_psychological_events_preserved_without_errors", "callable": Callable(self, "test_lamp_psychological_events_preserved_without_errors")},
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


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _validate_mesh(mesh: ArrayMesh, label: String, require_non_negative_y: bool = true) -> bool:
	if mesh == null or mesh.get_surface_count() <= 0:
		printerr("  [%s] ArrayMesh nulo ou sem superfícies." % label)
		return false
	for surf_idx: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surf_idx)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
		if verts.is_empty() or norms.size() != verts.size():
			printerr("  [%s] Vértices/normais inválidos na superfície %d." % [label, surf_idx])
			return false
		for i: int in range(verts.size()):
			var v: Vector3 = verts[i]
			var n: Vector3 = norms[i]
			if is_nan(v.x) or is_nan(v.y) or is_nan(v.z) or is_inf(v.x) or is_inf(v.y) or is_inf(v.z):
				printerr("  [%s] Vértice NaN/Inf: %s" % [label, str(v)])
				return false
			if require_non_negative_y and v.y < -0.0005:
				printerr("  [%s] Vértice abaixo de y=0: %.5f" % [label, v.y])
				return false
			if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or absf(n.length() - 1.0) > 0.03:
				printerr("  [%s] Normal não unitária ou NaN: %s (len=%.4f)" % [label, str(n), n.length()])
				return false
	return true


func _check_material_tex_size(mat: StandardMaterial3D, max_side: int, label: String) -> bool:
	if mat == null:
		printerr("  [%s] Material nulo." % label)
		return false
	for tex: Texture2D in [mat.albedo_texture, mat.roughness_texture, mat.normal_texture]:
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
		"src_l31b_alpha",
		"Tratado de Óptica",
		"pdf_doc",
		2026,
		"2026-12-27",
		"user://inexistente_l31b_a.pdf",
		24,
		"page",
		"#6A3224"
	)
	var src_b: SourceRecord = SourceRecord.new(
		"src_l31b_beta",
		"Notas do Arquivo",
		"pdf_doc",
		2026,
		"2026-12-27",
		"user://inexistente_l31b_b.pdf",
		12,
		"page",
		"#2C4B5E"
	)
	var anchors: Array[AnchorRecord] = [
		AnchorRecord.new("anc_l31b_a1", src_a.id, "page:1", "Folha 1", "2026-12-27", "Texto A1.", ["lote31b"], {}),
		AnchorRecord.new("anc_l31b_a2", src_a.id, "page:2", "Folha 2", "2026-12-27", "Texto A2.", ["lote31b"], {}),
		AnchorRecord.new("anc_l31b_b1", src_b.id, "page:1", "Folha 1", "2026-12-27", "Texto B1.", ["lote31b"], {}),
		AnchorRecord.new("anc_l31b_b2", src_b.id, "page:2", "Folha 2", "2026-12-27", "Texto B2.", ["lote31b"], {}),
	]
	return CatalogSnapshot.new("1.0.0", "l31b_fixture", "2026-12-27T00:00:00Z", [src_a, src_b], anchors)


func test_lamp_multimaterial_geometry_and_lighting_reaction() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var ok: bool = true

	var parts: Dictionary = ProceduralMeshBakery.build_desk_lamp_parts()
	var brass_mesh: ArrayMesh = parts.get("brass_mesh", null) as ArrayMesh
	var outer_mesh: ArrayMesh = parts.get("shade_outer_mesh", null) as ArrayMesh
	var inner_mesh: ArrayMesh = parts.get("shade_inner_mesh", null) as ArrayMesh

	if not _validate_mesh(brass_mesh, "lamp_brass", true):
		ok = false
	if not _validate_mesh(outer_mesh, "lamp_shade_outer", true):
		ok = false
	if not _validate_mesh(inner_mesh, "lamp_shade_inner", true):
		ok = false

	if brass_mesh != null and absf(brass_mesh.get_aabb().position.y) > 0.002:
		printerr("  Base de latão do abajur não apoiada em y=0.0: %.4f." % brass_mesh.get_aabb().position.y)
		ok = false

	var total_tris: int = (
		ProceduralMeshBakery.get_triangle_count(brass_mesh)
		+ ProceduralMeshBakery.get_triangle_count(outer_mesh)
		+ ProceduralMeshBakery.get_triangle_count(inner_mesh)
	)
	if total_tris <= 0 or total_tris > 1400:
		printerr("  Orçamento de triângulos do abajur excedido (<= 1400): %d." % total_tris)
		ok = false

	var scene: LibraryVoidScene = _boot_scene_headless()
	var visual: Dictionary = scene.get_lamp_visual_parts()
	var brass_node: MeshInstance3D = visual.get("brass_node", null) as MeshInstance3D
	var outer_node: MeshInstance3D = visual.get("shade_outer_node", null) as MeshInstance3D
	var inner_node: MeshInstance3D = visual.get("shade_inner_node", null) as MeshInstance3D

	if brass_node == null or outer_node == null or inner_node == null:
		printerr("  Partes visuais do abajur ausentes na cena.")
		_dispose_scene_headless(scene)
		return false

	var brass_mat: StandardMaterial3D = brass_node.material_override as StandardMaterial3D
	var outer_mat: StandardMaterial3D = outer_node.material_override as StandardMaterial3D
	var inner_mat: StandardMaterial3D = inner_node.material_override as StandardMaterial3D

	if brass_mat == null or outer_mat == null or inner_mat == null:
		printerr("  Um ou mais materiais do abajur são nulos.")
		ok = false
	else:
		if brass_mat == outer_mat or brass_mat == inner_mat or outer_mat == inner_mat:
			printerr("  Latão, cúpula externa e forro interno devem usar materiais distintos.")
			ok = false
		if brass_mat.metallic < 0.65 or brass_mat.roughness > 0.45:
			printerr("  Material de latão incoerente (metallic=%.2f, roughness=%.2f)." % [brass_mat.metallic, brass_mat.roughness])
			ok = false
		if outer_mat.metallic > 0.05 or inner_mat.metallic > 0.05:
			printerr("  Cúpula externa/interna não deveriam ser metálicas.")
			ok = false
		if inner_mat.emission_energy_multiplier <= 0.1 or outer_mat.emission_energy_multiplier <= 0.01:
			printerr("  Cúpula deveria emitir brilho quente/sutil quando abajur está aceso.")
			ok = false

	if _count_dynamic_lights(scene) != 1:
		printerr("  dynamic_light_count violado com abajur ligado: %d." % _count_dynamic_lights(scene))
		ok = false

	# Desliga o abajur e verifica reação da cúpula
	scene.set_lamp_on(false, false, true)
	if inner_mat != null and not is_equal_approx(inner_mat.emission_energy_multiplier, 0.0):
		printerr("  Forro interno deveria zerar emissão quando desligado: %.4f." % inner_mat.emission_energy_multiplier)
		ok = false
	if outer_mat != null and not is_equal_approx(outer_mat.emission_energy_multiplier, 0.0):
		printerr("  Cúpula externa deveria zerar emissão quando desligada: %.4f." % outer_mat.emission_energy_multiplier)
		ok = false

	# Religa e verifica retorno do brilho e picking
	scene.set_lamp_on(true, false, true)
	if inner_mat != null and inner_mat.emission_energy_multiplier <= 0.1:
		printerr("  Forro interno não reacendeu ao religar o abajur.")
		ok = false
	var ray_origin: Vector3 = Vector3(LibraryVoidScene.LAMP_POS_XZ.x, LibraryVoidScene.DESK_SURFACE_Y + 0.50, 0.8)
	if not scene._pick_lamp_world(ray_origin, Vector3(0.0, 0.0, -1.0)):
		printerr("  _pick_lamp_world deveria continuar atingindo o abajur.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  dynamic_light_count violado após alternar abajur: %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_recent_book_clean_geometry_no_clipping_and_picking() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var ok: bool = true

	var book_mesh: ArrayMesh = ProceduralMeshBakery.build_recent_desk_book_mesh(0.206, 0.276, 0.036, 3, true, 811)
	if not _validate_mesh(book_mesh, "recent_desk_book", true):
		ok = false
	if book_mesh == null or book_mesh.get_surface_count() != 3:
		printerr("  Volume encadernado recente deveria ter 3 superfícies (cover, page_edges, ribbon).")
		ok = false
	else:
		if book_mesh.surface_get_name(0) != "cover" or book_mesh.surface_get_name(1) != "page_edges" or book_mesh.surface_get_name(2) != "ribbon":
			printerr("  Nomes de superfície inesperados: %s / %s / %s." % [book_mesh.surface_get_name(0), book_mesh.surface_get_name(1), book_mesh.surface_get_name(2)])
			ok = false
		var tris: int = ProceduralMeshBakery.get_triangle_count(book_mesh)
		if tris <= 0 or tris > 500:
			printerr("  Orçamento de triângulos do livro recente excedido (<= 500): %d." % tris)
			ok = false

		# Verifica recuo real do bloco de folhas dentro das capas
		var p_arrays: Array = book_mesh.surface_get_arrays(1)
		var p_verts: PackedVector3Array = p_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var p_min_z: float = INF
		var p_max_z: float = -INF
		var p_max_x: float = -INF
		var p_min_y: float = INF
		var p_max_y: float = -INF
		for v: Vector3 in p_verts:
			p_min_z = minf(p_min_z, v.z)
			p_max_z = maxf(p_max_z, v.z)
			p_max_x = maxf(p_max_x, v.x)
			p_min_y = minf(p_min_y, v.y)
			p_max_y = maxf(p_max_y, v.y)
		if p_min_z < -0.276 * 0.5 + 0.002 or p_max_z > 0.276 * 0.5 - 0.002 or p_max_x > 0.206 * 0.5 - 0.002:
			printerr("  Bloco de páginas não respeitou recuo interno nas capas (x<=%.4f, z=%.4f..%.4f)." % [p_max_x, p_min_z, p_max_z])
			ok = false
		if p_min_y < 0.002 or p_max_y > 0.036 - 0.002:
			printerr("  Bloco de páginas interpenetra capas superior/inferior (y=%.4f..%.4f)." % [p_min_y, p_max_y])
			ok = false

	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = _build_fixture_snapshot()
	var rstore: ReadingStateStore = scene.get_reading_state()
	rstore.record_open("src_l31b_beta", 0, 12, "page:1", 1000)
	rstore.record_open("src_l31b_alpha", 1, 24, "page:2", 2000)
	scene._refresh_recent_books_stack()

	if scene._recent_books_stack == null or scene._recent_books_stack.visible:
		printerr("  Pilha legada DeskRecentBooksStack deveria estar oculta.")
		ok = false
	elif scene._recent_books_stack.get_book_count() != 2:
		printerr("  Pilha lógica DeskRecentBooksStack deveria manter 2 itens para compatibilidade.")
		ok = false

	var entries: Array[Dictionary] = scene.get_recent_books_craft_entries()
	if entries.size() != 2:
		printerr("  Esperados 2 volumes encadernados limpos na cena, obtido %d." % entries.size())
		_dispose_scene_headless(scene)
		return false

	var aabb0: AABB = entries[0]["local_aabb"] as AABB
	var aabb1: AABB = entries[1]["local_aabb"] as AABB
	if absf(aabb0.position.y) > 0.001:
		printerr("  Volume inferior não apoiado exatamente em DESK_SURFACE_Y (local y=%.4f)." % aabb0.position.y)
		ok = false
	if aabb1.position.y < aabb0.end.y - 0.0001:
		printerr("  Sobreposição vertical entre volumes recentes: v0_max=%.4f, v1_min=%.4f." % [aabb0.end.y, aabb1.position.y])
		ok = false
	if aabb0.intersects(aabb1):
		printerr("  AABBs dos volumes recentes se interpenetram: %s vs %s." % [str(aabb0), str(aabb1)])
		ok = false

	# Verifica distância segura das bordas da mesa e do atril
	var root_pos: Vector3 = scene._recent_books_craft_root.position
	if root_pos.x - 0.11 < LibraryVoidScene.DESK_TOP_MIN_XZ.x or root_pos.x + 0.11 > DeskTactileMath.LECTERN_REST_XZ.x - LibraryVoidScene.LECTERN_WIDTH * 0.5:
		printerr("  Posição do livro recente muito próxima da borda da mesa ou do atril: %s." % str(root_pos))
		ok = false

	# Picking dos dois volumes e reabertura
	for entry: Dictionary in entries:
		var expected_sid: String = str(entry["source_id"])
		var world_center: Vector3 = scene._recent_books_craft_root.position + (entry["center_local"] as Vector3)
		var hit: Dictionary = scene._pick_recent_book_world(world_center + Vector3(0.5, 0.0, 0.0), Vector3.LEFT)
		if not bool(hit.get("hit", false)) or str(hit.get("source_id", "")) != expected_sid:
			printerr("  Picking do livro recente falhou para '%s': %s." % [expected_sid, str(hit)])
			ok = false

	scene._open_source_on_desk("src_l31b_alpha", -1, false)
	if scene._book_anim_state.source_id != "src_l31b_alpha":
		printerr("  Reabertura do livro recente via _open_source_on_desk falhou.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_lamp_psychological_events_preserved_without_errors() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var settings: UserSettings = scene.get_user_settings()
	settings.horror_intensity = 2
	scene._apply_user_settings()
	scene.set_lamp_on(true, false, true)

	var visual: Dictionary = scene.get_lamp_visual_parts()
	var pivot: Node3D = visual.get("lean_pivot", null) as Node3D
	var inner_mat: StandardMaterial3D = visual.get("shade_inner_material", null) as StandardMaterial3D
	if pivot == null or inner_mat == null:
		printerr("  Pivô de inclinação ou material interno ausente.")
		_dispose_scene_headless(scene)
		return false

	# auto_living_lamp_lean
	if not scene.trigger_psychological_event_by_id("auto_living_lamp_lean"):
		printerr("  trigger_psychological_event_by_id('auto_living_lamp_lean') retornou false.")
		ok = false
	var rot_start: Vector3 = pivot.rotation
	if is_nan(rot_start.x) or is_nan(rot_start.y) or is_nan(rot_start.z) or rot_start.length() <= 0.001:
		printerr("  auto_living_lamp_lean não inclinou o pivô do abajur: %s." % str(rot_start))
		ok = false

	for _i: int in range(60):
		scene._step_psychological_transients(0.1)
	if pivot.rotation.length() > 0.001:
		printerr("  Pivô de inclinação não retornou ao neutro após auto_living_lamp_lean: %s." % str(pivot.rotation))
		ok = false

	# nycto_blackout_blink
	var energy_before: float = scene._desk_light.light_energy
	var inner_em_before: float = inner_mat.emission_energy_multiplier
	if not scene.trigger_psychological_event_by_id("nycto_blackout_blink"):
		printerr("  trigger_psychological_event_by_id('nycto_blackout_blink') retornou false.")
		ok = false
	if scene._desk_light.light_energy >= energy_before * 0.25:
		printerr("  nycto_blackout_blink não reduziu energia da luz.")
		ok = false
	if inner_mat.emission_energy_multiplier >= inner_em_before * 0.25:
		printerr("  nycto_blackout_blink não reduziu brilho interno da cúpula.")
		ok = false

	for _i: int in range(40):
		scene._step_psychological_transients(0.1)
	if absf(scene._desk_light.light_energy - energy_before) > 0.05:
		printerr("  Energia da luz não retornou ao normal após nycto_blackout_blink.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  dynamic_light_count violado após eventos psicológicos: %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_hd4000_budget_no_s3tc_and_clean_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var ok: bool = true

	var checked_files: Array[String] = [
		"res://core/render/procedural_mesh_bakery.gd",
		"res://core/render/procedural_material_factory.gd",
		"res://scenes/library_void_scene.gd",
	]
	for path: String in checked_files:
		var text: String = FileAccess.get_file_as_string(path)
		if text.contains("COMPRESS_S3TC"):
			printerr("  Uso proibido de COMPRESS_S3TC encontrado em %s." % path)
			ok = false

	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	if not _check_material_tex_size(factory.get_lamp_brass_material(256), 256, "lamp_brass"):
		ok = false
	if not _check_material_tex_size(factory.get_lamp_shade_outer_material(256), 256, "lamp_shade_outer"):
		ok = false
	if not _check_material_tex_size(factory.get_lamp_shade_inner_material(256), 256, "lamp_shade_inner"):
		ok = false
	if not _check_material_tex_size(factory.get_bookmark_ribbon_material(64), 256, "bookmark_ribbon"):
		ok = false
	factory.clear_cache()

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	scene._snapshot = _build_fixture_snapshot()
	scene.get_reading_state().record_open("src_l31b_alpha", 0, 24, "page:1", 1000)
	scene.get_reading_state().record_open("src_l31b_beta", 0, 12, "page:1", 2000)
	scene._refresh_recent_books_stack()

	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado: %d." % _count_dynamic_lights(scene))
		ok = false

	scene.set_lamp_on(false, false, true)
	scene.set_lamp_on(true, false, true)
	_dispose_scene_headless(scene)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos após teardown (antes=%d, depois=%d)." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
