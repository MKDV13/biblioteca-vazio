class_name TestLote28dMengerNoclip
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote28d_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote28d_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote28d_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_menger_sponge_math_level2_geometry_and_wrapping", "callable": Callable(self, "test_menger_sponge_math_level2_geometry_and_wrapping")},
		{"name": "test_menger_analytical_walk_collision_and_toroidal_wrap", "callable": Callable(self, "test_menger_analytical_walk_collision_and_toroidal_wrap")},
		{"name": "test_menger_sponge_rig_intel_hd4000_budget_and_beacon_ray", "callable": Callable(self, "test_menger_sponge_rig_intel_hd4000_budget_and_beacon_ray")},
		{"name": "test_scene_menger_noclip_cycle_visibility_lights_and_integrity", "callable": Callable(self, "test_scene_menger_noclip_cycle_visibility_lights_and_integrity")},
		{"name": "test_apocrypha_menger_gate_last_page_triggers_noclip", "callable": Callable(self, "test_apocrypha_menger_gate_last_page_triggers_noclip")},
		{"name": "test_dark_edge_noclip_trigger_guards_and_zero_orphans", "callable": Callable(self, "test_dark_edge_noclip_trigger_guards_and_zero_orphans")},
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


func _count_collision_shapes(node: Node) -> int:
	var count: int = 1 if (node is CollisionShape3D) else 0
	for child: Node in node.get_children():
		count += _count_collision_shapes(child)
	return count


func _check_shadows_off(node: Node) -> bool:
	if node is GeometryInstance3D:
		if (node as GeometryInstance3D).cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			return false
	for child: Node in node.get_children():
		if not _check_shadows_off(child):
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


func test_menger_sponge_math_level2_geometry_and_wrapping() -> bool:
	var centers: PackedVector3Array = MengerSpongeMath.build_level2_cell_centers()
	if centers.size() != 400:
		printerr("  Esperado 400 sub-cubos sólidos no Nível 2, obtido %d." % centers.size())
		return false

	# Túnel principal central deve estar livre
	if MengerSpongeMath.is_level2_voxel_solid(4, 4, 4):
		printerr("  Centro (4,4,4) deveria ser vazio.")
		return false
	if MengerSpongeMath.is_level2_voxel_solid(4, 3, 0) or MengerSpongeMath.is_level2_voxel_solid(0, 3, 4):
		printerr("  Túneis centrais X e Z deveriam ser vazios.")
		return false

	# Túneis secundários nos cantos (bloco 0,0,0 -> subcentro 1,1,0) devem estar livres e quina (0,0,0) sólida
	if not MengerSpongeMath.is_level2_voxel_solid(0, 0, 0):
		printerr("  Quina (0,0,0) deveria ser sólida.")
		return false
	if MengerSpongeMath.is_level2_voxel_solid(1, 1, 0):
		printerr("  Túnel secundário (1,1,0) deveria ser vazio.")
		return false
	if MengerSpongeMath.is_level2_voxel_solid(-1, 0, 0) or MengerSpongeMath.is_level2_voxel_solid(9, 0, 0):
		printerr("  Voxels fora de 0..8 devem retornar false.")
		return false

	var spawn: Vector3 = MengerSpongeMath.get_spawn_position()
	var beacon: Vector3 = MengerSpongeMath.get_return_beacon_position()
	if MengerSpongeMath.is_point_inside_solid(spawn, MengerSpongeMath.PLAYER_RADIUS):
		printerr("  Spawn deveria estar livre de sólidos com margem PLAYER_RADIUS.")
		return false
	if MengerSpongeMath.is_point_inside_solid(beacon, MengerSpongeMath.PLAYER_RADIUS):
		printerr("  Farol de retorno deveria estar livre de sólidos com margem PLAYER_RADIUS.")
		return false

	# Valida wrapping toroidal estritamente em [-13.5, +13.5)
	var half: float = MengerSpongeMath.CELL_SIZE * 0.5
	var samples: Array[Vector3] = [
		Vector3(13.5, MengerSpongeMath.FLOOR_Y, -13.5),
		Vector3(14.2, MengerSpongeMath.FLOOR_Y, 27.9),
		Vector3(-14.0, MengerSpongeMath.FLOOR_Y, -41.1),
		Vector3(0.0, MengerSpongeMath.FLOOR_Y, 0.0),
	]
	for s: Vector3 in samples:
		var w: Vector3 = MengerSpongeMath.wrap_toroidal_xz(s)
		if w.x < -half or w.x >= half or w.z < -half or w.z >= half:
			printerr("  wrap_toroidal_xz fora de [-13.5, +13.5): %s -> %s" % [str(s), str(w)])
			return false
		if not is_equal_approx(w.y, s.y):
			printerr("  wrap_toroidal_xz não deve alterar Y.")
			return false

	var transforms: Array[Transform3D] = MengerSpongeMath.build_render_instance_transforms(true)
	if transforms.size() != 624 or transforms.size() > 640:
		printerr("  Esperado 624 instâncias com vizinhos (<= 640), obtido %d." % transforms.size())
		return false

	return true


func test_menger_analytical_walk_collision_and_toroidal_wrap() -> bool:
	var spawn: Vector3 = MengerSpongeMath.get_spawn_position()
	var free_step: Vector3 = MengerSpongeMath.resolve_walk_position(spawn, spawn + Vector3(2.0, 0.0, -3.0))
	if free_step.distance_to(Vector3(2.0, MengerSpongeMath.FLOOR_Y, -3.0)) > 0.01:
		printerr("  Caminhada livre no túnel central falhou: %s" % str(free_step))
		return false

	# Bloco sólido em gx=0..2, gz=0..2 -> x in [-13.5, -4.5], z in [-13.5, -4.5]
	# Posição no corredor central x=-3.5, z=-5.5 tentando entrar diagonalmente em x=-6.0, z=-7.5
	var near_wall: Vector3 = Vector3(-3.5, MengerSpongeMath.FLOOR_Y, -5.5)
	var diag_target: Vector3 = Vector3(-6.0, MengerSpongeMath.FLOOR_Y, -7.5)
	var slid: Vector3 = MengerSpongeMath.resolve_walk_position(near_wall, diag_target)
	if MengerSpongeMath.is_point_inside_solid(slid, MengerSpongeMath.PLAYER_RADIUS - 0.01):
		printerr("  Jogador penetrou em bloco sólido após resolve_walk_position: %s" % str(slid))
		return false
	if slid.z >= near_wall.z - 1.5:
		printerr("  Deslizamento suave ao longo de Z não funcionou: antes=%s depois=%s" % [str(near_wall), str(slid)])
		return false
	if slid.x < -4.5 + MengerSpongeMath.PLAYER_RADIUS - 0.15:
		printerr("  Bloqueio em X contra pilar falhou: %s" % str(slid))
		return false

	# Wrapping contínuo atravessando x > +13.5 -> reaparece próximo de -13.5
	var before_wrap: Vector3 = Vector3(13.2, MengerSpongeMath.FLOOR_Y, 0.0)
	var after_wrap: Vector3 = MengerSpongeMath.resolve_walk_position(before_wrap, Vector3(14.0, MengerSpongeMath.FLOOR_Y, 0.0))
	if after_wrap.x >= -12.0:
		printerr("  Wrapping toroidal ao cruzar x=+13.5 falhou: obtido %s" % str(after_wrap))
		return false
	if not is_equal_approx(after_wrap.y, MengerSpongeMath.FLOOR_Y):
		printerr("  Y deveria permanecer FLOOR_Y após resolve_walk_position.")
		return false

	return true


func test_menger_sponge_rig_intel_hd4000_budget_and_beacon_ray() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var rig: MengerSpongeRig = MengerSpongeRig.new()
	rig._ready()

	var ok: bool = true
	var tris: int = rig.get_total_triangle_count()
	if tris <= 0 or tris > 8000:
		printerr("  Orçamento de triângulos violado: %d (limite 8000)." % tris)
		ok = false
	var nodes_count: int = rig.get_render_node_count()
	if nodes_count <= 0 or nodes_count > 3:
		printerr("  Orçamento de nós renderizáveis violado: %d (limite 3)." % nodes_count)
		ok = false
	if not _check_shadows_off(rig):
		printerr("  Todos os nós do MengerSpongeRig devem ter cast_shadow = OFF.")
		ok = false
	if _count_dynamic_lights(rig) != 0:
		printerr("  MengerSpongeRig não pode conter luzes dinâmicas.")
		ok = false
	if _count_collision_shapes(rig) != 0:
		printerr("  MengerSpongeRig não pode conter CollisionShape3D.")
		ok = false

	var beacon_pos: Vector3 = rig.get_return_beacon_world_position()
	var eye_near_beacon: Vector3 = beacon_pos + Vector3(0.0, 0.85, 3.0)
	if not rig.is_aiming_at_return_beacon(eye_near_beacon, Vector3(0.0, 0.0, -1.0), 5.5):
		printerr("  is_aiming_at_return_beacon deveria acertar mirando diretamente para o farol.")
		ok = false
	if rig.is_aiming_at_return_beacon(eye_near_beacon, Vector3(0.0, 0.0, 1.0), 5.5):
		printerr("  is_aiming_at_return_beacon deveria falhar mirando na direção oposta.")
		ok = false
	if rig.is_aiming_at_return_beacon(beacon_pos + Vector3(0.0, 0.85, 10.0), Vector3(0.0, 0.0, -1.0), 5.5):
		printerr("  is_aiming_at_return_beacon deveria falhar além de max_distance.")
		ok = false

	rig.free()
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos no MengerSpongeRig: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	return ok


func test_scene_menger_noclip_cycle_visibility_lights_and_integrity() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var sources_before: int = scene._snapshot.sources.size() if scene._snapshot != null else 0
	scene.get_reading_state().record_open("src_integrity_check", 2, 10, "page:3")

	var rig: MengerSpongeRig = scene.get_menger_sponge_rig()
	if rig == null or rig.is_active() or rig.visible:
		printerr("  MengerSpongeRig deveria iniciar inativo e oculto.")
		ok = false
	if scene.is_in_menger_noclip():
		printerr("  Cena deveria iniciar fora do noclip.")
		ok = false

	if not scene.enter_menger_noclip("manual"):
		printerr("  enter_menger_noclip('manual') falhou.")
		ok = false
	if scene.enter_menger_noclip("manual"):
		printerr("  enter_menger_noclip deve ser idempotente (retornar false quando já ativo).")
		ok = false
	if not scene.is_in_menger_noclip() or not rig.is_active() or not rig.visible:
		printerr("  Estado ativo do Menger noclip inválido.")
		ok = false
	if scene._floor_body.visible or scene._desk_root.visible or scene._shelves_root.visible or scene._taygeta_rig.visible:
		printerr("  Elementos da biblioteca deveriam estar ocultos durante o noclip.")
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado dentro da Esponja: %d." % _count_dynamic_lights(scene))
		ok = false
	if scene._player_body.position.distance_to(MengerSpongeMath.get_spawn_position()) > 0.01:
		printerr("  Jogador deveria estar no spawn da Esponja de Menger.")
		ok = false

	# Testa caminhada analítica com atualização do shader focus
	var moved_from: Vector3 = scene._player_body.position
	scene._update_walk_movement(0.5, Vector2(0.0, 1.0))
	if scene._player_body.position.distance_to(moved_from) < 0.5:
		printerr("  Caminhada dentro da Esponja deveria avançar o jogador.")
		ok = false

	if not scene.exit_menger_noclip():
		printerr("  exit_menger_noclip() falhou.")
		ok = false
	if scene.is_in_menger_noclip() or rig.is_active() or rig.visible:
		printerr("  MengerSpongeRig deveria ficar inativo após sair.")
		ok = false
	if not scene._floor_body.visible or not scene._desk_root.visible or not scene._shelves_root.visible or not scene._taygeta_rig.visible:
		printerr("  Elementos da biblioteca deveriam ser restaurados ao sair.")
		ok = false
	if scene._player_body.position.distance_to(LibraryVoidScene.PLAYER_START_POS) > 0.01:
		printerr("  Jogador deveria retornar a PLAYER_START_POS ao sair.")
		ok = false
	if (scene._snapshot.sources.size() if scene._snapshot != null else 0) != sources_before:
		printerr("  Catálogo foi alterado indevidamente pelo ciclo de noclip.")
		ok = false
	if scene.get_reading_state().get_last_page_index("src_integrity_check", 10) != 2:
		printerr("  ReadingStateStore perdeu progresso durante ciclo de noclip.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_apocrypha_menger_gate_last_page_triggers_noclip() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	if not scene.open_apocryphal_book_on_desk("apoc_event_menger_gate"):
		printerr("  Falha ao abrir apoc_event_menger_gate na mesa.")
		ok = false
	scene._jump_desk_book_to_page(2)

	if not scene.is_in_menger_noclip():
		printerr("  Última página de apoc_event_menger_gate deveria acionar noclip automaticamente.")
		ok = false
	if scene.get_last_apocrypha_action() != "noclip_menger":
		printerr("  Ação esperada 'noclip_menger', obtida '%s'." % scene.get_last_apocrypha_action())
		ok = false
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado após gatilho apócrifo: %d." % _count_dynamic_lights(scene))
		ok = false

	if not scene.exit_menger_noclip():
		printerr("  Falha ao sair do noclip após gatilho apócrifo.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_dark_edge_noclip_trigger_guards_and_zero_orphans() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene._user_settings.horror_intensity = 3
	scene._scheduler.set_enabled(true)
	scene._scheduler.set_horror_intensity(3)
	scene._current_yaw = 0.0
	scene._player_body.position = Vector3(0.0, 0.0, -scene.get_active_arena_radius())

	# 1. Abajur aceso -> não pode acumular nem entrar
	scene.set_lamp_on(true, false, true)
	for _i: int in range(25):
		scene._update_walk_movement(0.2, Vector2(0.0, 1.0))
	if scene.is_in_menger_noclip() or scene.get_menger_edge_push_elapsed() > 0.0:
		printerr("  Empurrar a borda com abajur aceso não deveria disparar noclip.")
		ok = false

	# 2. Abajur apagado, mas horror_intensity < 3 -> não pode acumular nem entrar
	scene.set_lamp_on(false, false, true)
	scene._user_settings.horror_intensity = 2
	scene._scheduler.set_horror_intensity(2)
	for _i: int in range(25):
		scene._update_walk_movement(0.2, Vector2(0.0, 1.0))
	if scene.is_in_menger_noclip() or scene.get_menger_edge_push_elapsed() > 0.0:
		printerr("  Empurrar a borda com horror_intensity < 3 não deveria disparar noclip.")
		ok = false

	# 3. Abajur apagado + horror_intensity == 3 + eventos ativos -> dispara após >= 3.5 s
	scene._user_settings.horror_intensity = 3
	scene._scheduler.set_horror_intensity(3)
	scene._player_body.position = Vector3(0.0, 0.0, -scene.get_active_arena_radius())
	for _i: int in range(20):
		if scene.is_in_menger_noclip():
			break
		scene._update_walk_movement(0.2, Vector2(0.0, 1.0))
	if not scene.is_in_menger_noclip():
		printerr("  Empurrar a borda escura por >= 3.5 s deveria disparar noclip (elapsed=%.2f)." % scene.get_menger_edge_push_elapsed())
		ok = false

	# 4. Atalho R (_return_to_desk) devolve com segurança contra softlock
	scene._return_to_desk()
	if scene.is_in_menger_noclip():
		printerr("  _return_to_desk() deveria sair do Menger noclip imediatamente.")
		ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos detectado no Lote 28D: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
