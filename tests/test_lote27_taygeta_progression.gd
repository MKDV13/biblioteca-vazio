class_name TestLote27TaygetaProgression
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://test_lote27_settings.cfg"
const TMP_READING_PATH: String = "user://test_lote27_reading.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_taygeta_growth_tier_progression_and_overrides", "callable": Callable(self, "test_taygeta_growth_tier_progression_and_overrides")},
		{"name": "test_taygeta_bookshelf_wall_texture_quality_and_cache", "callable": Callable(self, "test_taygeta_bookshelf_wall_texture_quality_and_cache")},
		{"name": "test_taygeta_concentric_slots_and_summon_swap_plan", "callable": Callable(self, "test_taygeta_concentric_slots_and_summon_swap_plan")},
		{"name": "test_taygeta_procedural_architecture_meshes", "callable": Callable(self, "test_taygeta_procedural_architecture_meshes")},
		{"name": "test_taygeta_architecture_rig_hd4000_budget_and_tiers", "callable": Callable(self, "test_taygeta_architecture_rig_hd4000_budget_and_tiers")},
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


func _count_renderable_nodes(node: Node) -> int:
	var count: int = 1 if (node is MeshInstance3D or node is MultiMeshInstance3D) else 0
	for child: Node in node.get_children():
		count += _count_renderable_nodes(child)
	return count


func _check_geometry_shadows_off(node: Node) -> bool:
	if node is GeometryInstance3D:
		if (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return false
	for child: Node in node.get_children():
		if not _check_geometry_shadows_off(child):
			return false
	return true


func _check_no_alpha_or_discard_shaders(node: Node) -> bool:
	if node is GeometryInstance3D:
		var mat: Material = (node as GeometryInstance3D).material_override
		if mat is ShaderMaterial:
			var sh: Shader = (mat as ShaderMaterial).shader
			if sh != null:
				var code: String = sh.code
				if code.contains("blend_mix") or code.contains("blend_add") or code.contains("discard") or code.contains("ALPHA"):
					printerr("  Shader em '%s' contém blending ou discard proibido." % node.name)
					return false
	for child: Node in node.get_children():
		if not _check_no_alpha_or_discard_shaders(child):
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
			"Nota de teste Lote 27B.",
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
	var t0_typical: Dictionary = TaygetaArchitecture.compute_growth_tier(5, 149, "organic")
	var t0b: Dictionary = TaygetaArchitecture.compute_growth_tier(15, 449, "organic")
	var t1a: Dictionary = TaygetaArchitecture.compute_growth_tier(16, 10, "organic")
	var t1b: Dictionary = TaygetaArchitecture.compute_growth_tier(5, 450, "organic")
	var t1_max: Dictionary = TaygetaArchitecture.compute_growth_tier(21, 799, "organic")
	var t2a: Dictionary = TaygetaArchitecture.compute_growth_tier(22, 20, "organic")
	var t2b: Dictionary = TaygetaArchitecture.compute_growth_tier(5, 800, "organic")
	var t2_max: Dictionary = TaygetaArchitecture.compute_growth_tier(29, 1199, "organic")
	var t3a: Dictionary = TaygetaArchitecture.compute_growth_tier(30, 30, "organic")
	var t3b: Dictionary = TaygetaArchitecture.compute_growth_tier(5, 1200, "organic")

	if int(t0a["tier"]) != 0 or int(t0_typical["tier"]) != 0 or int(t0b["tier"]) != 0:
		printerr("  Esperado Tier 0 para acervos pequenos/médios (<16 estantes e <450 itens).")
		ok = false
	if int(t0_typical["drum_floors"]) != 0 or bool(t0_typical["has_central_dais"]) or str(t0_typical["tier_name"]) != "Vazio Puro":
		printerr("  Acervo típico (5 estantes / 149 itens) deve preservar o Vazio Puro: %s" % str(t0_typical))
		ok = false
	if int(t0b["drum_floors"]) != 0 or bool(t0b["has_central_dais"]):
		printerr("  Limite superior do Tier 0 (15 estantes / 449 itens) deve manter drum_floors=0 e has_central_dais=false: %s" % str(t0b))
		ok = false
	if int(t1a["tier"]) != 1 or int(t1b["tier"]) != 1 or int(t1_max["tier"]) != 1:
		printerr("  Esperado Tier 1 para 16..21 estantes ou 450..799 itens.")
		ok = false
	if int(t2a["tier"]) != 2 or int(t2b["tier"]) != 2 or int(t2_max["tier"]) != 2:
		printerr("  Esperado Tier 2 para 22..29 estantes ou 800..1199 itens.")
		ok = false
	if int(t3a["tier"]) != 3 or int(t3b["tier"]) != 3:
		printerr("  Esperado Tier 3 para >=30 estantes ou >=1200 itens.")
		ok = false

	# Valores exatos e rótulos/IDs do Lote 27C (raios recalibrados no Lote 32G)
	if int(t0a["drum_floors"]) != 0 or bool(t0a["has_central_dais"]) or not is_equal_approx(float(t0a["arena_radius"]), 12.6) or str(t0a["tier_id"]) != "estudo_intimo" or str(t0a["tier_name"]) != "Vazio Puro":
		printerr("  Tier 0 incorreto: %s" % str(t0a))
		ok = false
	if int(t1a["drum_floors"]) != 2 or not bool(t1a["has_central_dais"]) or not is_equal_approx(float(t1a["drum_radius"]), 13.4) or not is_equal_approx(float(t1a["arena_radius"]), 12.4) or str(t1a["tier_id"]) != "galeria_inicial" or str(t1a["tier_name"]) != "Galeria Taygeta":
		printerr("  Tier 1 incorreto: %s" % str(t1a))
		ok = false
	if int(t2a["drum_floors"]) != 5 or not bool(t2a["has_central_dais"]) or not is_equal_approx(float(t2a["drum_radius"]), 14.4) or not is_equal_approx(float(t2a["arena_radius"]), 13.4) or str(t2a["tier_id"]) != "anfiteatro_taygeta" or str(t2a["tier_name"]) != "Anfiteatro Taygeta":
		printerr("  Tier 2 incorreto: %s" % str(t2a))
		ok = false
	if int(t3a["drum_floors"]) != 10 or not bool(t3a["has_central_dais"]) or not is_equal_approx(float(t3a["drum_radius"]), 15.4) or not is_equal_approx(float(t3a["arena_radius"]), 14.4) or str(t3a["tier_id"]) != "torre_monumental" or str(t3a["tier_name"]) != "Biblioteca de Taygeta":
		printerr("  Tier 3 incorreto: %s" % str(t3a))
		ok = false

	# Monotonicidade de arena_radius (tiers com tambor 1->2->3), drum_floors, drum_radius, galerias e névoa
	var tiers: Array[Dictionary] = [t0a, t1a, t2a, t3a]
	for i: int in range(1, tiers.size()):
		if i >= 2 and float(tiers[i]["arena_radius"]) <= float(tiers[i - 1]["arena_radius"]):
			printerr("  arena_radius deveria crescer estritamente do Tier %d para %d." % [i - 1, i])
			ok = false
		if int(tiers[i]["drum_floors"]) <= int(tiers[i - 1]["drum_floors"]):
			printerr("  drum_floors deveria crescer do Tier %d para %d." % [i - 1, i])
			ok = false
		if float(tiers[i]["drum_radius"]) <= float(tiers[i - 1]["drum_radius"]):
			printerr("  drum_radius deveria crescer do Tier %d para %d." % [i - 1, i])
			ok = false
		if int(tiers[i]["upper_gallery_levels"]) <= int(tiers[i - 1]["upper_gallery_levels"]):
			printerr("  upper_gallery_levels deveria crescer do Tier %d para %d." % [i - 1, i])
			ok = false
		if float(tiers[i]["fog_density_scale"]) >= float(tiers[i - 1]["fog_density_scale"]):
			printerr("  fog_density_scale deveria aliviar suavemente do Tier %d para %d." % [i - 1, i])
			ok = false
		if not is_equal_approx(float(tiers[i]["floor_height"]), 3.65):
			printerr("  floor_height deveria ser 3.65 no Tier %d." % i)
			ok = false

	# Overrides explícitos e modo inválido
	var ov_0: Dictionary = TaygetaArchitecture.compute_growth_tier(35, 1500, "tier_0")
	var ov_1: Dictionary = TaygetaArchitecture.compute_growth_tier(1, 2, "tier_1")
	var ov_2: Dictionary = TaygetaArchitecture.compute_growth_tier(1, 2, "tier_2")
	var ov_3: Dictionary = TaygetaArchitecture.compute_growth_tier(1, 2, "tier_3")
	var ov_bad_t0: Dictionary = TaygetaArchitecture.compute_growth_tier(10, 50, "modo_invalido")
	var ov_bad_t2: Dictionary = TaygetaArchitecture.compute_growth_tier(22, 50, "modo_invalido")
	if int(ov_0["tier"]) != 0 or int(ov_0["drum_floors"]) != 0 or bool(ov_0["has_central_dais"]) or str(ov_0["tier_name"]) != "Vazio Puro":
		printerr("  Override explícito tier_0 falhou: %s" % str(ov_0))
		ok = false
	if int(ov_1["tier"]) != 1 or int(ov_1["drum_floors"]) != 2 or not bool(ov_1["has_central_dais"]) or str(ov_1["tier_name"]) != "Galeria Taygeta":
		printerr("  Override explícito tier_1 falhou: %s" % str(ov_1))
		ok = false
	if int(ov_2["tier"]) != 2 or int(ov_2["drum_floors"]) != 5 or not bool(ov_2["has_central_dais"]) or str(ov_2["tier_name"]) != "Anfiteatro Taygeta":
		printerr("  Override explícito tier_2 falhou: %s" % str(ov_2))
		ok = false
	if int(ov_3["tier"]) != 3 or int(ov_3["drum_floors"]) != 10 or not bool(ov_3["has_central_dais"]) or str(ov_3["tier_name"]) != "Biblioteca de Taygeta":
		printerr("  Override explícito tier_3 falhou: %s" % str(ov_3))
		ok = false
	if int(ov_bad_t0["tier"]) != 0 or int(ov_bad_t0["drum_floors"]) != 0 or str(ov_bad_t0["mode"]) != "organic":
		printerr("  Fallback de modo inválido deveria usar 'organic' (Tier 0 para 10 estantes).")
		ok = false
	if int(ov_bad_t2["tier"]) != 2 or int(ov_bad_t2["drum_floors"]) != 5 or str(ov_bad_t2["mode"]) != "organic":
		printerr("  Fallback de modo inválido deveria usar 'organic' (Tier 2 para 22 estantes).")
		ok = false

	return ok


func test_taygeta_bookshelf_wall_texture_quality_and_cache() -> bool:
	var ok: bool = true

	var img_a: Image = ProceduralTextureBakery.create_taygeta_bookshelf_wall_image(512, 42)
	var img_b: Image = ProceduralTextureBakery.create_taygeta_bookshelf_wall_image(512, 42)
	if img_a == null or img_a.is_empty():
		printerr("  create_taygeta_bookshelf_wall_image retornou nulo/vazio.")
		return false
	if img_a.get_width() != 512 or img_a.get_height() != 512:
		printerr("  Dimensão esperada 512x512, obtido %dx%d." % [img_a.get_width(), img_a.get_height()])
		ok = false
	if img_a.get_format() != Image.FORMAT_RGB8:
		printerr("  Formato esperado FORMAT_RGB8, obtido %d." % img_a.get_format())
		ok = false
	if img_a.is_compressed():
		printerr("  Textura do cilindro não pode usar compressão (COMPRESS_S3TC proibido).")
		ok = false
	if not img_a.has_mipmaps():
		printerr("  create_taygeta_bookshelf_wall_image deveria gerar mipmaps.")
		ok = false
	if img_a.get_data() != img_b.get_data():
		printerr("  Textura do cilindro não é determinística para mesma seed.")
		ok = false

	# Amostragem para verificar variância real, paleta sóbria e emenda horizontal seamless
	var min_lum: float = 1.0
	var max_lum: float = 0.0
	var lum_sum: float = 0.0
	var samples: int = 0
	var max_sat: float = 0.0
	for y: int in range(0, 512, 4):
		for x: int in range(0, 512, 4):
			var c: Color = img_a.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			min_lum = minf(min_lum, lum)
			max_lum = maxf(max_lum, lum)
			lum_sum += lum
			if lum >= 0.06:
				max_sat = maxf(max_sat, c.s)
			samples += 1

	var avg_lum: float = lum_sum / float(maxi(samples, 1))
	if max_lum - min_lum < 0.12:
		printerr("  Variância de luminância insuficiente na textura de estantes: delta=%.4f." % (max_lum - min_lum))
		ok = false
	if max_lum > 0.45 or avg_lum > 0.25 or avg_lum < 0.05:
		printerr("  Tom fora da paleta sombria sóbria (avg=%.3f max=%.3f)." % [avg_lum, max_lum])
		ok = false
	if max_sat > 0.72:
		printerr("  Saturação excessiva detectada na textura de estantes (max_sat=%.3f)." % max_sat)
		ok = false

	var seam_diff: float = 0.0
	for y: int in range(0, 512, 2):
		var c0: Color = img_a.get_pixel(0, y)
		var c1: Color = img_a.get_pixel(511, y)
		seam_diff += absf(c0.r - c1.r) + absf(c0.g - c1.g) + absf(c0.b - c1.b)
	var avg_seam_diff: float = seam_diff / float(256 * 3)
	if avg_seam_diff > 0.03:
		printerr("  Emenda horizontal visível na textura seamless (avg_diff=%.4f)." % avg_seam_diff)
		ok = false

	# Cache estático e mipmaps em ImageTexture
	var tex_1: ImageTexture = ProceduralTextureBakery.create_taygeta_bookshelf_wall_texture(512, 42)
	var tex_2: ImageTexture = ProceduralTextureBakery.create_taygeta_bookshelf_wall_texture(512, 42)
	if tex_1 == null or tex_1 != tex_2:
		printerr("  Cache de create_taygeta_bookshelf_wall_texture não reutilizou instância.")
		ok = false
	elif tex_1.get_width() != 512 or tex_1.get_height() != 512:
		printerr("  Dimensão de ImageTexture inesperada.")
		ok = false

	return ok


func test_taygeta_concentric_slots_and_summon_swap_plan() -> bool:
	var ok: bool = true

	# Valida folga do pódio central e do tambor em todos os tiers com tambor (1, 2 e 3)
	for mode: String in ["tier_1", "tier_2", "tier_3"]:
		var ti: Dictionary = TaygetaArchitecture.compute_growth_tier(23, 200, mode)
		var drum_r: float = float(ti["drum_radius"])
		var slots_m: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(23, ti, 42)
		for i: int in range(slots_m.size()):
			var pos: Vector3 = slots_m[i]["position"] as Vector3
			var flat_r: float = Vector2(pos.x, pos.z).length()
			if flat_r <= 2.6:
				printerr("  [%s] Slot %d invadiu o pódio central (r=%.3f)." % [mode, i, flat_r])
				ok = false
			if flat_r >= drum_r - 0.8:
				printerr("  [%s] Slot %d atravessou/encostou no tambor (r=%.3f vs drum=%.2f)." % [mode, i, flat_r, drum_r])
				ok = false
			if flat_r >= drum_r - 1.15:
				printerr("  [%s] Slot %d violou margem interna drum_radius-1.15 (r=%.3f vs max=%.2f)." % [mode, i, flat_r, drum_r - 1.15])
				ok = false

	var t2: Dictionary = TaygetaArchitecture.compute_growth_tier(23, 200, "tier_2")
	var slots_a: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(23, t2, 42)
	var slots_b: Array[Dictionary] = TaygetaArchitecture.compute_taygeta_shelf_slots(23, t2, 42)

	if slots_a.size() != 23:
		printerr("  Esperados 23 slots, obtido %d." % slots_a.size())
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
			if bool(s["summonable"]):
				printerr("  Slot %d da Ala Leste caminhável não deveria ser summonable." % i)
				ok = false
		elif elev >= 1:
			upper_count += 1
			if float(s["target_y"]) <= 3.0 or not bool(s["summonable"]):
				printerr("  Slot elevado %d deveria ter target_y > 3.0 e summonable=true." % i)
				ok = false

	if r0_count != 16 or r1_floor_count != 4 or upper_count != 3:
		printerr("  Distribuição incorreta para 23 estantes (r0=%d r1=%d upper=%d)." % [r0_count, r1_floor_count, upper_count])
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

	# Plano de convocação: slot 21 (elevado) -> Anel 0 (0..15)
	var plan: Dictionary = TaygetaArchitecture.compute_summon_swap_plan(
		slots_a,
		21,
		Vector3(0.0, 1.48, 1.42),
		Vector3(0.0, 0.0, -1.0)
	)
	if not bool(plan.get("valid", false)):
		printerr("  compute_summon_swap_plan deveria ser válido para estante elevada 21.")
		ok = false
	else:
		var front_idx: int = int(plan["front_index"])
		var target_new: Dictionary = plan["target_new_slot"] as Dictionary
		var front_new: Dictionary = plan["front_new_slot"] as Dictionary
		if front_idx < 0 or front_idx >= 16:
			printerr("  front_index deveria pertencer ao Anel 0 (0..15, obtido %d)." % front_idx)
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
	var wing_plan: Dictionary = TaygetaArchitecture.compute_summon_swap_plan(
		slots_a,
		16,
		Vector3(0.0, 1.48, 1.42),
		Vector3(0.0, 0.0, -1.0)
	)
	if bool(wing_plan.get("valid", false)):
		printerr("  compute_summon_swap_plan deveria rejeitar slot 16 da Ala Leste caminhável.")
		ok = false

	return ok


func test_taygeta_procedural_architecture_meshes() -> bool:
	var ok: bool = true

	# 1. Novas malhas do Lote 27B
	var drum: ArrayMesh = ProceduralMeshBakery.build_taygeta_bookshelf_drum_mesh(12.8, 3.65, 10, 24)
	if not _validate_mesh(drum, "taygeta_bookshelf_drum"):
		ok = false
	var drum_tris: int = ProceduralMeshBakery.get_triangle_count(drum)
	if drum_tris != 480:
		printerr("  Tambor Tier 3 deveria ter exatamente 480 tris, obtido %d." % drum_tris)
		ok = false
	else:
		# Verifica winding voltado para o interior do cilindro
		var arrays: Array = drum.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
		for i: int in range(verts.size()):
			var v: Vector3 = verts[i]
			var inward: Vector2 = Vector2(-v.x, -v.z).normalized()
			var n2: Vector2 = Vector2(norms[i].x, norms[i].z).normalized()
			if inward.dot(n2) < 0.85:
				printerr("  Normal do tambor não aponta para o interior no vértice %d." % i)
				ok = false
				break

	var shell: ArrayMesh = ProceduralMeshBakery.build_taygeta_stone_shell_mesh(12.8, 3.65, 10, 24, 1.05)
	if not _validate_mesh(shell, "taygeta_stone_shell"):
		ok = false
	var shell_tris: int = ProceduralMeshBakery.get_triangle_count(shell)
	if shell_tris <= 0 or shell_tris > 2600:
		printerr("  StoneShell fora do orçamento (<= 2600 tris): %d." % shell_tris)
		ok = false

	var bal: ArrayMesh = ProceduralMeshBakery.build_taygeta_balustrade_ring_mesh(11.75, 24, 0.94, 3)
	if not _validate_mesh(bal, "taygeta_balustrade_ring"):
		ok = false
	var bal_tris: int = ProceduralMeshBakery.get_triangle_count(bal)
	if bal_tris <= 0 or bal_tris > 460:
		printerr("  BalustradeRing fora do orçamento (<= 460 tris): %d." % bal_tris)
		ok = false

	var dais: Dictionary = ProceduralMeshBakery.build_taygeta_central_dais_mesh(1.95, 2.35)
	var ds: ArrayMesh = dais.get("stone_mesh", null) as ArrayMesh
	var db: ArrayMesh = dais.get("brass_mesh", null) as ArrayMesh
	if not _validate_mesh(ds, "dais_stone") or not _validate_mesh(db, "dais_brass"):
		ok = false
	var dais_tris: int = ProceduralMeshBakery.get_triangle_count(ds) + ProceduralMeshBakery.get_triangle_count(db)
	if dais_tris <= 0 or dais_tris > 320:
		printerr("  CentralDais fora do orçamento (<= 320 tris): %d." % dais_tris)
		ok = false
	if ds != null and ds.get_aabb().end.y > 0.015:
		printerr("  CentralDais alto demais (<= 0.015m): %.4f." % ds.get_aabb().end.y)
		ok = false

	# 2. Helpers legados mantidos íntegros
	var pillar: Dictionary = ProceduralMeshBakery.build_taygeta_pillar_mesh(0.24, 12.0)
	if not _validate_mesh(pillar.get("wood_mesh", null) as ArrayMesh, "pillar_wood") or not _validate_mesh(pillar.get("brass_mesh", null) as ArrayMesh, "pillar_brass"):
		ok = false
	var gallery: Dictionary = ProceduralMeshBakery.build_taygeta_gallery_arc_mesh(8.4, 0.52, 1.15, 0.92)
	if not _validate_mesh(gallery.get("wood_mesh", null) as ArrayMesh, "gallery_wood") or not _validate_mesh(gallery.get("brass_mesh", null) as ArrayMesh, "gallery_brass"):
		ok = false
	var monolith: ArrayMesh = ProceduralMeshBakery.build_taygeta_monolith_bay_mesh(2.15, 3.55, 0.44, 6)
	if not _validate_mesh(monolith, "monolith_bay"):
		ok = false
	var ring: ArrayMesh = ProceduralMeshBakery.build_concentric_brass_ring_mesh(5.2, 0.055, 48)
	if not _validate_mesh(ring, "brass_ring"):
		ok = false

	return ok


func test_taygeta_architecture_rig_hd4000_budget_and_tiers() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: TaygetaArchitectureRig = TaygetaArchitectureRig.new()
	rig.set_material_factory(factory)

	var ok: bool = true

	var t0: Dictionary = TaygetaArchitecture.compute_growth_tier(0, 0, "tier_0")
	rig.apply_tier(t0, 42, true, false)
	var c0: Dictionary = rig.get_instance_counts()
	if int(c0["drum_floors"]) != 0 or int(c0["has_central_dais"]) != 0 or int(c0["balustrade_rings"]) != 0 or rig.get_total_triangle_count() != 0 or rig.get_render_node_count() != 0:
		printerr("  Tier 0 deveria ter contagens/tris/nós ativos zerados: %s tris=%d nodes=%d" % [str(c0), rig.get_total_triangle_count(), rig.get_render_node_count()])
		ok = false

	var t0_org: Dictionary = TaygetaArchitecture.compute_growth_tier(5, 149, "organic")
	rig.apply_tier(t0_org, 42, true, false)
	var c0_org: Dictionary = rig.get_instance_counts()
	if int(c0_org["drum_floors"]) != 0 or int(c0_org["has_central_dais"]) != 0 or rig.get_total_triangle_count() != 0 or rig.get_render_node_count() != 0:
		printerr("  Modo organic com 5 estantes / 149 itens deve manter rig zerado: %s tris=%d nodes=%d" % [str(c0_org), rig.get_total_triangle_count(), rig.get_render_node_count()])
		ok = false

	var prev_tris: int = 0
	for mode: String in ["tier_1", "tier_2", "tier_3"]:
		var ti: Dictionary = TaygetaArchitecture.compute_growth_tier(0, 0, mode)
		rig.apply_tier(ti, 42, true, false)
		var tris: int = rig.get_total_triangle_count()
		var rn: int = rig.get_render_node_count()
		if tris <= prev_tris:
			printerr("  [%s] Contagem de triângulos deveria crescer (%d <= %d)." % [mode, tris, prev_tris])
			ok = false
		if rn > 6 or rn <= 0:
			printerr("  [%s] get_render_node_count() fora de 1..6: %d." % [mode, rn])
			ok = false
		prev_tris = tris

	# Orçamento HD 4000 no Tier 3 completo (10 andares, 360°)
	var t3_tris: int = rig.get_total_triangle_count()
	if t3_tris <= 1500 or t3_tris > 9000:
		printerr("  Orçamento de triângulos Tier 3 fora de (1500, 9000]: %d." % t3_tris)
		ok = false
	var tree_render_nodes: int = _count_renderable_nodes(rig)
	if tree_render_nodes > 6:
		printerr("  Total de nós renderizáveis na árvore excedeu 6: %d." % tree_render_nodes)
		ok = false

	# Controle do abajur (set_lamp_factor / get_lamp_factor)
	rig.set_lamp_factor(0.0)
	if not is_equal_approx(rig.get_lamp_factor(), 0.0):
		printerr("  get_lamp_factor() deveria retornar 0.0.")
		ok = false
	rig.set_lamp_factor(NAN)
	if is_nan(rig.get_lamp_factor()) or not is_equal_approx(rig.get_lamp_factor(), 0.0):
		printerr("  set_lamp_factor(NAN) deveria sanitizar para 0.0.")
		ok = false
	rig.set_lamp_factor(1.0)
	if not is_equal_approx(rig.get_lamp_factor(), 1.0):
		printerr("  get_lamp_factor() deveria retornar 1.0.")
		ok = false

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
	if not _check_no_alpha_or_discard_shaders(rig):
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
	else:
		var expected_labels: Array[String] = [
			"Orgânica (Vazio → Taygeta)",
			"Vazio Puro",
			"Galeria Taygeta (2 andares)",
			"Anfiteatro Taygeta (5 andares)",
			"Biblioteca de Taygeta (10 andares)",
		]
		for idx: int in range(expected_labels.size()):
			var actual_label: String = selector.get_item_text(idx)
			if actual_label != expected_labels[idx]:
				printerr("  Rótulo inesperado no ArchitectureModeSelector[%d]: '%s' (esperado '%s')." % [idx, actual_label, expected_labels[idx]])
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

	# Acoplamento ao abajur: desligar -> 0.0 (mesmo sob flicker), ligar -> 1.0
	if not is_equal_approx(rig.get_lamp_factor(), 1.0):
		printerr("  lamp_factor inicial do rig deveria ser 1.0, obtido %.3f." % rig.get_lamp_factor())
		ok = false
	scene.set_lamp_on(false, false, true)
	if not is_equal_approx(rig.get_lamp_factor(), 0.0):
		printerr("  set_lamp_on(false) deveria zerar get_lamp_factor() do rig (obtido %.3f)." % rig.get_lamp_factor())
		ok = false
	scene._apply_lamp_flicker_factor(0.8)
	if not is_equal_approx(rig.get_lamp_factor(), 0.0):
		printerr("  Flicker com abajur apagado não pode elevar get_lamp_factor() acima de 0.0.")
		ok = false
	scene.set_lamp_on(true, false, true)
	scene._restore_lamp_flicker()
	if not is_equal_approx(rig.get_lamp_factor(), 1.0):
		printerr("  set_lamp_on(true) deveria restaurar get_lamp_factor() para 1.0 (obtido %.3f)." % rig.get_lamp_factor())
		ok = false

	scene._snapshot = _build_fixture_snapshot(18)

	# Alterna architecture_mode tier_0 -> tier_3 (com abajur apagado e depois aceso)
	scene.set_lamp_on(false, false, true)
	var settings_copy: UserSettings = UserSettings.new()
	settings_copy.apply_from_dictionary(scene.get_user_settings().to_dictionary())
	settings_copy.architecture_mode = "tier_0"
	scene._on_settings_panel_changed(settings_copy)
	var r_t0: float = scene.get_active_arena_radius()
	if scene.get_current_architecture_tier() != 0 or int(rig.get_instance_counts()["drum_floors"]) != 0:
		printerr("  Override tier_0 não aplicou arquitetura íntima.")
		ok = false

	settings_copy.architecture_mode = "tier_3"
	scene._on_settings_panel_changed(settings_copy)
	var r_t3: float = scene.get_active_arena_radius()
	if scene.get_current_architecture_tier() != 3 or int(rig.get_instance_counts()["drum_floors"]) != 10:
		printerr("  Override tier_3 não aplicou Biblioteca de Taygeta de 10 andares.")
		ok = false
	if not is_equal_approx(rig.get_lamp_factor(), 0.0):
		printerr("  Troca de architecture_mode não preservou lamp_factor=0.0.")
		ok = false
	scene.set_lamp_on(true, false, true)
	if not is_equal_approx(rig.get_lamp_factor(), 1.0):
		printerr("  Religar abajur no Tier 3 deveria restaurar lamp_factor=1.0.")
		ok = false
	if r_t3 <= r_t0:
		printerr("  arena_radius deveria expandir de tier_0 (%.2f) para tier_3 (%.2f)." % [r_t0, r_t3])
		ok = false
	if rig.get_total_triangle_count() <= 1500 or rig.get_total_triangle_count() > 9000:
		printerr("  Orçamento de triângulos Tier 3 fora de (1500, 9000]: %d." % rig.get_total_triangle_count())
		ok = false
	if rig.get_render_node_count() > 6:
		printerr("  Nós renderizáveis excederam 6 no Tier 3: %d." % rig.get_render_node_count())
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento violado em tier_3: obtido %d luzes dinâmicas." % _count_dynamic_lights(scene))
		ok = false

	# Sincronização com tecla [Q] (emergir) + concluir cascata para 22 estantes (16 + 4 + 2 elevadas)
	scene._snapshot = _build_fixture_snapshot(22)
	scene._unhandled_input(_make_key_event(KEY_Q, true))
	if not rig.is_emerged():
		printerr("  Tecla [Q] deveria emergir TaygetaArchitectureRig.")
		ok = false

	var guard: int = 0
	while not scene._shelf_cascade_projections.is_empty() and guard < 200:
		scene._tick_shelf_cascade(LibraryVoidScene.SHELF_CASCADE_INTERVAL_SEC + 0.05)
		guard += 1

	if scene._active_shelves.size() != 22:
		printerr("  Esperadas 22 estantes ativas após cascata, obtido %d." % scene._active_shelves.size())
		ok = false
	else:
		var elevated_idx: int = 21
		var elevated_shelf: ShelfBlock = scene._active_shelves[elevated_idx]
		if not elevated_shelf.is_distant_or_elevated() or elevated_shelf.get_elevation_tier() < 1:
			printerr("  Estante 21 deveria estar na galeria elevada.")
			ok = false
		var summoned: bool = scene.summon_shelf_to_front(elevated_idx, false)
		if not summoned:
			printerr("  summon_shelf_to_front(21, false) deveria retornar true.")
			ok = false
		elif elevated_shelf.get_ring_index() != 0 or elevated_shelf.get_elevation_tier() != 0 or elevated_shelf.is_distant_or_elevated():
			printerr("  Estante 21 convocada deveria estar no Anel 0 piso.")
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
