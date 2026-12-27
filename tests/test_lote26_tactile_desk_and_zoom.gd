class_name TestLote26TactileDeskAndZoom
extends RefCounted

const TMP_STATE_PATH: String = "user://test_lote26_reading_state.json"
const TMP_SETTINGS_PATH: String = "user://test_lote26_settings.cfg"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_desk_tactile_math_zoom_ray_plane_and_keepout", "callable": Callable(self, "test_desk_tactile_math_zoom_ray_plane_and_keepout")},
		{"name": "test_lectern_mesh_and_audio_foley_synthesis", "callable": Callable(self, "test_lectern_mesh_and_audio_foley_synthesis")},
		{"name": "test_reading_state_store_desk_layout_persistence", "callable": Callable(self, "test_reading_state_store_desk_layout_persistence")},
		{"name": "test_desk_book_rig_tilted_lectern_analytical_picking", "callable": Callable(self, "test_desk_book_rig_tilted_lectern_analytical_picking")},
		{"name": "test_scene_lamp_lectern_and_postits_headless", "callable": Callable(self, "test_scene_lamp_lectern_and_postits_headless")},
		{"name": "test_scene_hybrid_zoom_hud_and_help_overlay", "callable": Callable(self, "test_scene_hybrid_zoom_hud_and_help_overlay")},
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


func _make_wheel_event(button_index: MouseButton) -> InputEventMouseButton:
	var ev: InputEventMouseButton = InputEventMouseButton.new()
	ev.pressed = true
	ev.button_index = button_index
	return ev


func _validate_mesh_normals_and_bounds(mesh: ArrayMesh, label: String, require_non_negative_y: bool = true) -> bool:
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
				printerr("  [%s] Vértice NaN/Inf encontrado: %s" % [label, str(v)])
				return false
			if require_non_negative_y and v.y < -0.0005:
				printerr("  [%s] Vértice abaixo de y=0: %.5f" % [label, v.y])
				return false
			if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or absf(n.length() - 1.0) > 0.02:
				printerr("  [%s] Normal não unitária ou NaN: %s (len=%.4f)" % [label, str(n), n.length()])
				return false
	return true


func _validate_pcm_stream(stream: AudioStreamWAV, label: String) -> bool:
	if stream == null:
		printerr("  [%s] AudioStreamWAV nulo." % label)
		return false
	if stream.format != AudioStreamWAV.FORMAT_16_BITS or stream.mix_rate != VoidAudioPlayer.MIX_RATE:
		printerr("  [%s] Formato/taxa inválidos." % label)
		return false
	var pcm: PackedByteArray = stream.data
	if pcm.size() < 200 or (pcm.size() % 2) != 0:
		printerr("  [%s] Tamanho PCM inválido: %d." % [label, pcm.size()])
		return false
	var peak: float = 0.0
	var count: int = int(pcm.size() / 2)
	for i: int in range(count):
		var norm: float = float(pcm.decode_s16(i * 2)) / 32767.0
		if is_nan(norm) or is_inf(norm) or absf(norm) > 1.001:
			printerr("  [%s] Sample inválido no índice %d." % [label, i])
			return false
		peak = maxf(peak, absf(norm))
	if peak <= 0.005:
		printerr("  [%s] Stream quase silencioso (peak=%.5f)." % [label, peak])
		return false
	return true


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(TMP_SETTINGS_PATH, TMP_STATE_PATH, false)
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


func _collect_labels_text(node: Node, out_texts: PackedStringArray) -> void:
	if node is Label:
		out_texts.append((node as Label).text)
	for child: Node in node.get_children():
		_collect_labels_text(child, out_texts)


func test_desk_tactile_math_zoom_ray_plane_and_keepout() -> bool:
	var ok: bool = true

	# Zoom híbrido
	var z0: float = DeskTactileMath.step_scroll_zoom(0.0, 1, 0.16)
	if absf(z0 - 0.16) > 0.0001:
		printerr("  step_scroll_zoom(0, +1) deveria dar 0.16, obtido %.4f." % z0)
		ok = false
	if not is_equal_approx(DeskTactileMath.step_scroll_zoom(0.95, 2, 0.16), 1.0):
		printerr("  step_scroll_zoom deveria clampar em 1.0.")
		ok = false
	if not is_equal_approx(DeskTactileMath.step_scroll_zoom(0.05, -2, 0.16), 0.0):
		printerr("  step_scroll_zoom deveria clampar em 0.0.")
		ok = false
	if is_nan(DeskTactileMath.step_scroll_zoom(NAN, 1, 0.16)):
		printerr("  step_scroll_zoom falhou ao sanitizar NAN.")
		ok = false

	# Scroll + hold sem conflito
	if absf(DeskTactileMath.resolve_target_zoom(0.32, true, 0.78) - 0.78) > 0.0001:
		printerr("  resolve_target_zoom deveria elevar scroll 0.32 para hold 0.78.")
		ok = false
	if absf(DeskTactileMath.resolve_target_zoom(0.92, true, 0.78) - 0.92) > 0.0001:
		printerr("  resolve_target_zoom deveria preservar scroll 0.92 > hold 0.78.")
		ok = false
	if absf(DeskTactileMath.resolve_target_zoom(0.32, false, 0.78) - 0.32) > 0.0001:
		printerr("  resolve_target_zoom com hold=false deveria retornar scroll 0.32.")
		ok = false

	# FOV, magnificação exponencial e escala de sensibilidade por tangente
	var fov_rest: float = DeskTactileMath.compute_zoom_fov(60.0, 0.0, 24.0)
	var fov_full: float = DeskTactileMath.compute_zoom_fov(60.0, 1.0, 24.0)
	var fov_mid: float = DeskTactileMath.compute_zoom_fov(60.0, 0.5, 24.0)
	var mag_rest: float = DeskTactileMath.compute_zoom_magnification(60.0, fov_rest)
	var mag_mid: float = DeskTactileMath.compute_zoom_magnification(60.0, fov_mid)
	var mag_full: float = DeskTactileMath.compute_zoom_magnification(60.0, fov_full)
	if not is_equal_approx(fov_rest, 60.0) or not is_equal_approx(fov_full, 24.0) or absf(mag_mid - sqrt(mag_full)) > 0.02:
		printerr("  compute_zoom_fov exponencial divergente: rest=%.2f mid=%.2f (mag=%.3f vs sqrt=%.3f) full=%.2f" % [fov_rest, fov_mid, mag_mid, sqrt(mag_full), fov_full])
		ok = false
	if not is_equal_approx(mag_rest, 1.0) or mag_full < 2.5 or mag_full > 3.0:
		printerr("  compute_zoom_magnification inesperado: rest=%.2f full=%.2f" % [mag_rest, mag_full])
		ok = false
	if not is_equal_approx(DeskTactileMath.compute_zoom_sensitivity_scale(60.0, 60.0), 1.0):
		printerr("  sensibilidade em 1.0x deveria ser 1.0.")
		ok = false
	if not is_equal_approx(DeskTactileMath.compute_zoom_sensitivity_scale(60.0, 5.0), DeskTactileMath.MIN_SENSITIVITY_SCALE):
		printerr("  sensibilidade deveria clampar em %.2f." % DeskTactileMath.MIN_SENSITIVITY_SCALE)
		ok = false

	# Interseção raio-plano horizontal
	var hit_ok: Dictionary = DeskTactileMath.intersect_ray_horizontal_plane(
		Vector3(0.2, 1.82, 0.5),
		Vector3(0.0, -1.0, 0.0),
		0.82
	)
	if not bool(hit_ok.get("hit", false)) or not (hit_ok["point"] as Vector3).is_equal_approx(Vector3(0.2, 0.82, 0.5)):
		printerr("  intersect_ray_horizontal_plane falhou em acerto vertical: %s" % str(hit_ok))
		ok = false
	var hit_parallel: Dictionary = DeskTactileMath.intersect_ray_horizontal_plane(
		Vector3(0.0, 1.5, 0.0),
		Vector3(1.0, 0.0, 0.0),
		0.82
	)
	if bool(hit_parallel.get("hit", false)):
		printerr("  Raio paralelo deveria retornar hit=false.")
		ok = false
	var hit_behind: Dictionary = DeskTactileMath.intersect_ray_horizontal_plane(
		Vector3(0.0, 1.5, 0.0),
		Vector3(0.0, 1.0, 0.0),
		0.82
	)
	if bool(hit_behind.get("hit", false)):
		printerr("  Raio apontando para longe do plano deveria retornar hit=false.")
		ok = false

	# Keep-out e limites da mesa
	var desk_min: Vector2 = Vector2(-1.06, -0.49)
	var desk_max: Vector2 = Vector2(1.06, 0.49)
	var pad_r: float = 0.04
	var lamp_circles: Array[Dictionary] = [{"center": Vector2(0.88, -0.30), "radius": 0.165}]
	var rects: Array[Rect2] = [Rect2(Vector2(-0.30, -0.17), Vector2(0.68, 0.44))]

	var clamped_corner: Vector2 = DeskTactileMath.clamp_and_resolve_pad_xz(Vector2(5.0, 5.0), desk_min, desk_max, pad_r, lamp_circles, rects)
	if clamped_corner.x > desk_max.x - pad_r + 0.001 or clamped_corner.y > desk_max.y - pad_r + 0.001:
		printerr("  clamp_and_resolve_pad_xz excedeu bordas da mesa: %s" % str(clamped_corner))
		ok = false

	var pushed_lamp: Vector2 = DeskTactileMath.clamp_and_resolve_pad_xz(Vector2(0.88, -0.30), desk_min, desk_max, pad_r, lamp_circles, rects)
	if pushed_lamp.distance_to(Vector2(0.88, -0.30)) < 0.165 + pad_r - 0.002:
		printerr("  Post-it não foi empurrado para fora da base do abajur: %s" % str(pushed_lamp))
		ok = false

	var pushed_rect: Vector2 = DeskTactileMath.clamp_and_resolve_pad_xz(Vector2(0.04, 0.05), desk_min, desk_max, pad_r, lamp_circles, rects)
	var expanded: Rect2 = Rect2(Vector2(-0.30 - pad_r, -0.17 - pad_r), Vector2(0.68 + pad_r * 2.0, 0.44 + pad_r * 2.0))
	if (
		pushed_rect.x > expanded.position.x + 0.002
		and pushed_rect.x < expanded.end.x - 0.002
		and pushed_rect.y > expanded.position.y + 0.002
		and pushed_rect.y < expanded.end.y - 0.002
	):
		printerr("  Post-it permaneceu dentro da área proibida do livro: %s" % str(pushed_rect))
		ok = false

	var nan_pos: Vector2 = DeskTactileMath.clamp_and_resolve_pad_xz(Vector2(NAN, INF), desk_min, desk_max, pad_r, [], [])
	if is_nan(nan_pos.x) or is_nan(nan_pos.y) or is_inf(nan_pos.x) or is_inf(nan_pos.y):
		printerr("  clamp_and_resolve_pad_xz retornou NaN/Inf.")
		ok = false

	return ok


func _compute_band_rms(stream: AudioStreamWAV, low_hz: float, high_hz: float) -> float:
	if stream == null or stream.data.size() < 4:
		return 0.0
	var pcm: PackedByteArray = stream.data
	var sample_count: int = int(pcm.size() / 2)
	var lp_alpha: float = VoidAudioPlayer.compute_one_pole_alpha(high_hz, stream.mix_rate)
	var hp_alpha: float = VoidAudioPlayer.compute_one_pole_alpha(low_hz, stream.mix_rate)
	var lp: float = 0.0
	var hp: float = 0.0
	var sum_sq: float = 0.0
	for i: int in range(sample_count):
		var x: float = float(pcm.decode_s16(i * 2)) / 32767.0
		lp = lerpf(lp, x, lp_alpha)
		hp = lerpf(hp, lp, hp_alpha)
		var band: float = lp - hp
		sum_sq += band * band
	return sqrt(sum_sq / float(maxi(sample_count, 1)))


func _count_omni_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_omni_lights(child)
	return count


func test_lectern_mesh_and_audio_foley_synthesis() -> bool:
	var ok: bool = true

	var meshes: Dictionary = ProceduralMeshBakery.build_desk_lectern_mesh(0.44, 0.28, 0.28, DeskTactileMath.DEFAULT_LECTERN_TILT_DEG)
	var wood_mesh: ArrayMesh = meshes.get("wood_mesh", null) as ArrayMesh
	var brass_mesh: ArrayMesh = meshes.get("brass_mesh", null) as ArrayMesh
	if not _validate_mesh_normals_and_bounds(wood_mesh, "lectern_wood", true):
		ok = false
	if not _validate_mesh_normals_and_bounds(brass_mesh, "lectern_brass", true):
		ok = false

	var total_tris: int = ProceduralMeshBakery.get_triangle_count(wood_mesh) + ProceduralMeshBakery.get_triangle_count(brass_mesh)
	if total_tris <= 0 or total_tris > 260:
		printerr("  Orçamento de triângulos do atril inválido: %d (esperado <= 260)." % total_tris)
		ok = false

	# Verifica que a placa inclinada do atril ergue o lado -Z acima da base
	if wood_mesh != null:
		var aabb: AABB = wood_mesh.get_aabb()
		if aabb.end.y < 0.14:
			printerr("  Atril inclinado deveria ter altura >= 0.14m, obtido %.4f." % aabb.end.y)
			ok = false

	# Acabamento de leitura fosco e sem efeito lixa nas páginas vivas
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var sample_page: Image = ProceduralPageComposer.compose_text_page("Leitura", "Teste de nitidez no atril.", "1", "right")
	var live_mat: StandardMaterial3D = factory.create_live_page_material(
		sample_page,
		64,
		ProceduralMaterialFactory.LIVE_PAGE_NORMAL_SCALE
	)
	if live_mat == null:
		printerr("  create_live_page_material retornou nulo.")
		ok = false
	else:
		if not live_mat.normal_enabled or live_mat.normal_scale > 0.12:
			printerr("  normal_scale da página viva deveria estar <= 0.12 (obtido %.4f)." % live_mat.normal_scale)
			ok = false
		if live_mat.roughness < 0.94 or not is_equal_approx(live_mat.metallic, 0.0) or live_mat.metallic_specular > 0.08:
			printerr("  roughness/metallic/specular inadequados para papel fosco (r=%.2f m=%.2f s=%.2f)." % [live_mat.roughness, live_mat.metallic, live_mat.metallic_specular])
			ok = false
	factory.clear_cache()

	var player: VoidAudioPlayer = VoidAudioPlayer.new()
	player._ready()
	player.flush_prewarm_sync()

	var sw_on: AudioStreamWAV = player.get_lamp_switch_stream(true)
	var sw_off: AudioStreamWAV = player.get_lamp_switch_stream(false)
	var sl_in: AudioStreamWAV = player.get_lectern_slide_stream(true)
	var sl_out: AudioStreamWAV = player.get_lectern_slide_stream(false)

	if not _validate_pcm_stream(sw_on, "lamp_switch_on"):
		ok = false
	if not _validate_pcm_stream(sw_off, "lamp_switch_off"):
		ok = false
	if not _validate_pcm_stream(sl_in, "lectern_slide_in"):
		ok = false
	if not _validate_pcm_stream(sl_out, "lectern_slide_out"):
		ok = false
	if sw_on != null and sw_off != null and sw_on.data == sw_off.data:
		printerr("  lamp_switch on/off deveriam ter timbres distintos.")
		ok = false
	if sl_in != null and sl_out != null and sl_in.data == sl_out.data:
		printerr("  lectern_slide in/out deveriam ter perfis distintos.")
		ok = false

	# Verifica ausência de clipping, DC baixo e energia real na faixa de madeira (150–1200 Hz)
	for slide_pair: Array in [["lectern_slide_in", sl_in], ["lectern_slide_out", sl_out]]:
		var sl_label: String = str(slide_pair[0])
		var sl_stream: AudioStreamWAV = slide_pair[1] as AudioStreamWAV
		if sl_stream == null:
			continue
		var count: int = int(sl_stream.data.size() / 2)
		var peak: float = 0.0
		var sum_val: float = 0.0
		var sum_sq: float = 0.0
		for i: int in range(count):
			var s: float = float(sl_stream.data.decode_s16(i * 2)) / 32767.0
			peak = maxf(peak, absf(s))
			sum_val += s
			sum_sq += s * s
		var mean_dc: float = absf(sum_val / float(maxi(count, 1)))
		var total_rms: float = sqrt(sum_sq / float(maxi(count, 1)))
		var wood_rms: float = _compute_band_rms(sl_stream, 150.0, 1200.0)
		if peak > 0.85:
			printerr("  [%s] Pico excessivo / próximo de clipping: %.4f." % [sl_label, peak])
			ok = false
		if mean_dc > 0.03:
			printerr("  [%s] Offset DC elevado: %.5f." % [sl_label, mean_dc])
			ok = false
		if wood_rms <= 0.03 or wood_rms < total_rms * 0.45:
			printerr("  [%s] Energia insuficiente na faixa de madeira 150-1200 Hz (wood_rms=%.4f total_rms=%.4f)." % [sl_label, wood_rms, total_rms])
			ok = false

	player.play_lamp_switch_3d(Vector3(0.88, 1.16, -0.30), false)
	player.play_lamp_switch_3d(Vector3(0.88, 1.16, -0.30), true)
	player.play_lectern_slide_3d(Vector3(DeskTactileMath.LECTERN_PULLED_XZ.x, 0.82, DeskTactileMath.LECTERN_PULLED_XZ.y), true)
	player.play_lectern_slide_3d(Vector3(DeskTactileMath.LECTERN_REST_XZ.x, 0.82, DeskTactileMath.LECTERN_REST_XZ.y), false)

	player._exit_tree()
	player.free()
	return ok


func test_reading_state_store_desk_layout_persistence() -> bool:
	_remove_file(TMP_STATE_PATH)
	var ok: bool = true

	var store: ReadingStateStore = ReadingStateStore.new()
	if ReadingStateStore.SCHEMA_VERSION != "1.0.0":
		printerr("  SCHEMA_VERSION deveria permanecer '1.0.0'.")
		ok = false

	store.record_open("src_l26_book", 3, 12, "page:4", 12345)
	store.set_favorite("src_l26_book", true)
	store.set_desk_lectern_pulled(true)
	store.set_desk_postit_positions({
		"yellow": Vector2(0.62, 0.21),
		"blue": Vector2(-0.82, 0.28),
		"cor_invalida": Vector2(0.0, 0.0),
		"pink": Vector2(NAN, 0.1),
	})
	if not store.is_dirty():
		printerr("  Store deveria estar dirty após salvar layout da mesa.")
		ok = false
	if store.save_to_path(TMP_STATE_PATH) != OK:
		printerr("  save_to_path falhou.")
		_remove_file(TMP_STATE_PATH)
		return false

	var reloaded: ReadingStateStore = ReadingStateStore.new()
	if reloaded.load_from_path(TMP_STATE_PATH) != OK:
		printerr("  load_from_path falhou.")
		ok = false
	else:
		if not reloaded.is_desk_lectern_pulled():
			printerr("  desk_lectern_pulled não foi restaurado.")
			ok = false
		if not reloaded.is_favorite("src_l26_book") or reloaded.get_last_page_index("src_l26_book") != 3:
			printerr("  Estado de leitura existente não foi preservado.")
			ok = false
		var pos_map: Dictionary = reloaded.get_desk_postit_positions()
		if pos_map.size() != 2 or not (pos_map["yellow"] as Vector2).is_equal_approx(Vector2(0.62, 0.21)) or not (pos_map["blue"] as Vector2).is_equal_approx(Vector2(-0.82, 0.28)):
			printerr("  desk_postit_positions divergente após reload: %s" % str(pos_map))
			ok = false

	# Retrocompatibilidade com JSON legado sem campos de mesa
	var legacy_file: FileAccess = FileAccess.open(TMP_STATE_PATH, FileAccess.WRITE)
	if legacy_file != null:
		legacy_file.store_string(JSON.stringify({
			"schema_version": "1.0.0",
			"entries": {
				"legacy_src": {"last_locator": "page:2", "last_page_index": 1, "total_items": 5, "progress": 0.4, "open_count": 1, "last_opened_at": 100, "favorite": false}
			}
		}))
		legacy_file.close()
	var legacy_store: ReadingStateStore = ReadingStateStore.new()
	if legacy_store.load_from_path(TMP_STATE_PATH) != OK:
		printerr("  JSON legado sem campos de mesa deveria carregar com OK.")
		ok = false
	elif legacy_store.is_desk_lectern_pulled() or not legacy_store.get_desk_postit_positions().is_empty():
		printerr("  JSON legado deveria assumir atril recuado e mapa de post-its vazio.")
		ok = false
	elif legacy_store.get_last_page_index("legacy_src") != 1:
		printerr("  JSON legado perdeu entrada de leitura.")
		ok = false

	legacy_store.clear()
	if legacy_store.is_desk_lectern_pulled() or not legacy_store.get_desk_postit_positions().is_empty():
		printerr("  clear() não zerou estado de layout da mesa.")
		ok = false

	_remove_file(TMP_STATE_PATH)
	return ok


func test_desk_book_rig_tilted_lectern_analytical_picking() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	var rest_xf: Transform3D = Transform3D(Basis(Vector3.UP, deg_to_rad(-5.0)), Vector3(0.04, 0.82, 0.05))
	rig.transform = rest_xf
	rig.set_rest_mount_transform(rest_xf)
	rig._ready()
	rig.set_open_static(20)

	var ok: bool = true
	var lectern_xf: Transform3D = DeskTactileMath.compute_lectern_pose(true, 0.82)
	var tilted_xf: Transform3D = DeskTactileMath.compute_lectern_book_mount_transform(
		lectern_xf,
		DeskTactileMath.DEFAULT_LECTERN_TILT_DEG,
		0.28,
		0.018,
		0.014,
		0.28,
		rig.get_book_page_depth()
	)
	rig.set_reading_mount_transform(tilted_xf, false)

	var tilt_deg: float = rad_to_deg(rig.get_reading_tilt_rad())
	if absf(tilt_deg - DeskTactileMath.DEFAULT_LECTERN_TILT_DEG) > 0.5:
		printerr("  Inclinação esperada ~%.1f°, obtido %.2f°." % [DeskTactileMath.DEFAULT_LECTERN_TILT_DEG, tilt_deg])
		ok = false

	# Folhas abertas e folha virando não devem projetar auto-sombra dura no texto
	for node_path: String in ["DeskBookRoot/LeftPagesBlock", "DeskBookRoot/RightPagesBlock", "DeskBookRoot/PageFlipPivot/TurningLeaf"]:
		var page_node: MeshInstance3D = rig.get_node_or_null(node_path) as MeshInstance3D
		if page_node == null or page_node.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			printerr("  %s deveria ter cast_shadow = OFF." % node_path)
			ok = false

	# Normal da placa inclinada deve apontar para +Y e +Z (rumo ao leitor em z=+1.42)
	var rig_up: Vector3 = rig.transform.basis.y.normalized()
	if rig_up.z <= 0.35 or rig_up.y <= 0.70:
		printerr("  Face do livro no atril não está voltada para o leitor (+Z/+Y): %s" % str(rig_up))
		ok = false

	rig.set_desk_postits({
		"current_page_index": 4,
		"total_pages": 20,
		"left_tabs": [],
		"right_tabs": [
			{"id": "anc_tilted_8", "color": "green", "page_index": 8, "page_ratio": 0.42},
		],
		"current_page_postits": [],
	})

	var world_ray_dir: Vector3 = -rig_up
	var left_origin: Vector3 = rig.transform * Vector3(-0.14, 0.8, 0.0)
	var left_hit: Dictionary = rig.pick_open_book_world(left_origin, world_ray_dir)
	if not bool(left_hit.get("hit", false)) or str(left_hit.get("zone", "")) != "left_page":
		printerr("  Picking inclinado falhou para left_page: %s" % str(left_hit))
		ok = false

	var center_origin: Vector3 = rig.transform * Vector3(0.0, 0.8, 0.0)
	var center_hit: Dictionary = rig.pick_open_book_world(center_origin, world_ray_dir)
	if not bool(center_hit.get("hit", false)) or str(center_hit.get("zone", "")) != "center":
		printerr("  Picking inclinado falhou para center: %s" % str(center_hit))
		ok = false

	var right_origin: Vector3 = rig.transform * Vector3(0.14, 0.8, 0.0)
	var right_hit: Dictionary = rig.pick_open_book_world(right_origin, world_ray_dir)
	if not bool(right_hit.get("hit", false)) or str(right_hit.get("zone", "")) != "right_page":
		printerr("  Picking inclinado falhou para right_page: %s" % str(right_hit))
		ok = false

	var tab_entries: Array[Dictionary] = rig.get_postit_tab_pick_entries()
	if tab_entries.size() != 1:
		printerr("  Esperada 1 aba clicável no livro inclinado.")
		ok = false
	else:
		var tab_center_local: Vector3 = tab_entries[0]["center"] as Vector3
		var tab_origin: Vector3 = rig.transform * (tab_center_local + Vector3(0.0, 0.8, 0.0))
		var tab_hit: Dictionary = rig.pick_open_book_world(tab_origin, world_ray_dir)
		if (
			not bool(tab_hit.get("hit", false))
			or str(tab_hit.get("zone", "")) != "postit_tab"
			or int(tab_hit.get("page_index", -1)) != 8
			or str(tab_hit.get("anchor_id", "")) != "anc_tilted_8"
		):
			printerr("  Picking inclinado falhou para postit_tab: %s" % str(tab_hit))
			ok = false

	# Fechar/cancelar deve zerar inclinação residual
	rig.cancel_and_hide()
	if absf(rig.get_reading_tilt_rad()) > 0.01:
		printerr("  cancel_and_hide() deixou inclinação residual: %.4f rad." % rig.get_reading_tilt_rad())
		ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_scene_lamp_lectern_and_postits_headless() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_STATE_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	# Abajur inicial ligado e apenas 1 luz dinâmica na cena
	if _count_omni_lights(scene) != 1:
		printerr("  Esperada exatamente 1 luz dinâmica na cena, obtido %d." % _count_omni_lights(scene))
		ok = false
	if not scene.is_lamp_on():
		printerr("  Abajur deveria iniciar ligado.")
		ok = false
	if scene._desk_light.light_energy <= 0.1:
		printerr("  Luz da mesa deveria estar acesa no boot.")
		ok = false

	# Picking dedicado do abajur
	var lamp_ray_origin: Vector3 = Vector3(LibraryVoidScene.LAMP_POS_XZ.x, LibraryVoidScene.DESK_SURFACE_Y + 0.50, 0.8)
	if not scene._pick_lamp_world(lamp_ray_origin, Vector3(0.0, 0.0, -1.0)):
		printerr("  _pick_lamp_world deveria atingir a cúpula do abajur.")
		ok = false

	# Desligar abajur zera energia, cone, brilho interno e bounce
	scene.toggle_lamp(true)
	if scene.is_lamp_on():
		printerr("  toggle_lamp() deveria desligar o abajur.")
		ok = false
	if not is_equal_approx(scene._desk_light.light_energy, 0.0):
		printerr("  Energia da luz deveria ser 0.0 com abajur apagado: %.4f." % scene._desk_light.light_energy)
		ok = false
	if not is_equal_approx(scene._desk_book_rig.get_page_lamp_bounce(), 0.0):
		printerr("  page_lamp_bounce deveria ser 0.0 com abajur apagado: %.4f." % scene._desk_book_rig.get_page_lamp_bounce())
		ok = false
	if not is_equal_approx(float(scene._desk_bounce_material.get_shader_parameter("lamp_flicker")), 0.0):
		printerr("  Uniform lamp_flicker do tampo deveria ser 0.0 com abajur apagado.")
		ok = false
	if scene._lamp_inner_glow_node.visible or scene._lamp_light_cone_node.visible:
		printerr("  Glow interno e cone deveriam estar ocultos com abajur apagado.")
		ok = false

	# Flicker atmosférico nunca pode reacender abajur apagado nem o bounce das páginas
	scene._apply_lamp_flicker_factor(0.85)
	scene._start_lamp_flicker(false)
	if not is_equal_approx(scene._desk_light.light_energy, 0.0):
		printerr("  Flicker reacendeu um abajur apagado.")
		ok = false
	if not is_equal_approx(scene._desk_book_rig.get_page_lamp_bounce(), 0.0):
		printerr("  Flicker reacendeu page_lamp_bounce com abajur apagado.")
		ok = false

	# Religa via tecla L
	scene._unhandled_input(_make_key_event(KEY_L, true))
	if not scene.is_lamp_on() or scene._desk_light.light_energy <= 0.1:
		printerr("  Tecla L deveria reacender o abajur.")
		ok = false

	# Atril sempre presente, recuado no boot e puxável
	if scene._desk_lectern_root == null or not scene._desk_lectern_root.visible:
		printerr("  Atril deveria estar sempre visível sobre a mesa.")
		ok = false
	if scene.is_lectern_pulled():
		printerr("  Atril deveria iniciar recuado.")
		ok = false
	var rest_z: float = scene._desk_lectern_root.position.z
	scene.set_lectern_pulled(true, false, true)
	var pulled_z: float = scene._desk_lectern_root.position.z
	if not scene.is_lectern_pulled() or pulled_z <= rest_z + 0.25:
		printerr("  set_lectern_pulled(true) deveria trazer o atril à frente (rest=%.3f pulled=%.3f)." % [rest_z, pulled_z])
		ok = false
	if not scene._hud.is_desk_lectern_active():
		printerr("  DeskHud deveria refletir botão Atril ativo.")
		ok = false
	if scene._desk_book_rig.get_page_lamp_bounce() <= 0.25:
		printerr("  page_lamp_bounce deveria ser > 0.25 com abajur aceso no atril: %.4f." % scene._desk_book_rig.get_page_lamp_bounce())
		ok = false

	# Incidência direta da OmniLight3D sobre ambas as páginas no atril (dot(N, L) > 0.35)
	var mount_xf: Transform3D = scene._compute_target_desk_book_mount_transform()
	var page_n: Vector3 = mount_xf.basis.y.normalized()
	var light_pos: Vector3 = scene._desk_light.position
	var left_page_pos: Vector3 = mount_xf * Vector3(-0.14, 0.03, 0.0)
	var right_page_pos: Vector3 = mount_xf * Vector3(0.14, 0.03, 0.0)
	var ndotl_left: float = page_n.dot((light_pos - left_page_pos).normalized())
	var ndotl_right: float = page_n.dot((light_pos - right_page_pos).normalized())
	if ndotl_left <= 0.35 or ndotl_right <= 0.35:
		printerr("  Incidência rasante excessiva no atril (left=%.3f right=%.3f, esperado > 0.35)." % [ndotl_left, ndotl_right])
		ok = false

	# Desligamento imediato com atril puxado zera bounce mesmo durante flicker
	scene.set_lamp_on(false, false, true)
	if not is_equal_approx(scene._desk_book_rig.get_page_lamp_bounce(), 0.0):
		printerr("  set_lamp_on(false, false, true) deveria zerar page_lamp_bounce no atril.")
		ok = false
	scene._apply_lamp_flicker_factor(0.75)
	if not is_equal_approx(scene._desk_book_rig.get_page_lamp_bounce(), 0.0):
		printerr("  Flicker com abajur apagado não pode elevar page_lamp_bounce acima de 0.0.")
		ok = false
	scene.set_lamp_on(true, false, true)
	scene._restore_lamp_flicker()
	if scene._desk_book_rig.get_page_lamp_bounce() <= 0.25:
		printerr("  Religar abajur no atril deveria restaurar page_lamp_bounce > 0.25.")
		ok = false

	# Picking analítico do atril
	var lectern_origin: Vector3 = Vector3(DeskTactileMath.LECTERN_PULLED_XZ.x, LibraryVoidScene.DESK_SURFACE_Y + 0.11, 0.8)
	if not scene._pick_lectern_world(lectern_origin, Vector3(0.0, 0.0, -1.0)):
		printerr("  _pick_lectern_world deveria atingir o atril puxado.")
		ok = false

	# Tecla T recua o atril e reduz bounce para leitura plana
	scene._unhandled_input(_make_key_event(KEY_T, true))
	if scene.is_lectern_pulled() or not is_equal_approx(scene._desk_lectern_root.position.z, rest_z):
		printerr("  Tecla T deveria recuar o atril para a posição de repouso.")
		ok = false
	if absf(scene._desk_book_rig.get_page_lamp_bounce() - LibraryVoidScene.PAGE_LAMP_BOUNCE_FLAT) > 0.01:
		printerr("  Recuar atril deveria ajustar page_lamp_bounce para valor plano (~%.2f), obtido %.4f." % [LibraryVoidScene.PAGE_LAMP_BOUNCE_FLAT, scene._desk_book_rig.get_page_lamp_bounce()])
		ok = false

	# Post-its: consulta e reposicionamento clampado fora do abajur e dentro da mesa
	var pads: Dictionary = scene.get_postit_pad_positions()
	if pads.size() != PostitQuery.VALID_COLORS.size():
		printerr("  get_postit_pad_positions() deveria conter todas as 5 cores.")
		ok = false
	var moved_ok: bool = scene.set_postit_pad_position("yellow", Vector2(2.5, 2.5))
	if not moved_ok:
		printerr("  set_postit_pad_position('yellow', ...) deveria retornar true.")
		ok = false
	var yellow_after: Vector2 = scene.get_postit_pad_positions()["yellow"] as Vector2
	if yellow_after.x > LibraryVoidScene.DESK_TOP_MAX_XZ.x - LibraryVoidScene.POSTIT_PAD_RADIUS + 0.001:
		printerr("  Post-it amarelo excedeu a borda direita da mesa: %s" % str(yellow_after))
		ok = false
	scene.set_postit_pad_position("pink", LibraryVoidScene.LAMP_POS_XZ)
	var pink_after: Vector2 = scene.get_postit_pad_positions()["pink"] as Vector2
	if pink_after.distance_to(LibraryVoidScene.LAMP_POS_XZ) < 0.165 + LibraryVoidScene.POSTIT_PAD_RADIUS - 0.002:
		printerr("  Post-it rosa não respeitou keep-out do abajur: %s" % str(pink_after))
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_STATE_PATH)
	return ok


func test_scene_hybrid_zoom_hud_and_help_overlay() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_STATE_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true
	var base_fov: float = scene.get_user_settings().fov_deg

	if not is_equal_approx(scene.get_zoom_factor(), 1.0):
		printerr("  Zoom inicial deveria ser 1.0x.")
		ok = false
	if scene._hud.is_zoom_indicator_visible():
		printerr("  Indicador de zoom deveria estar oculto em 1.0x.")
		ok = false

	# Scroll aumenta nível de zoom e reduz FOV suavemente
	scene._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	scene._unhandled_input(_make_wheel_event(MOUSE_BUTTON_WHEEL_UP))
	for _i: int in range(30):
		scene._process(0.05)
	var scroll_zoom_lvl: float = scene.get_zoom_level()
	if scroll_zoom_lvl <= 0.25 or scene._camera.fov >= base_fov - 5.0:
		printerr("  Scroll deveria reduzir FOV suavemente (lvl=%.3f fov=%.2f base=%.2f)." % [scroll_zoom_lvl, scene._camera.fov, base_fov])
		ok = false
	if not scene._hud.is_zoom_indicator_visible() or not scene._hud.get_zoom_indicator_text().contains("×"):
		printerr("  Indicador de zoom deveria aparecer com sufixo '×': '%s'." % scene._hud.get_zoom_indicator_text())
		ok = false

	# Segurar Z eleva zoom acima do scroll; soltar Z retorna ao nível do scroll
	scene._unhandled_input(_make_key_event(KEY_Z, true))
	for _i: int in range(30):
		scene._process(0.05)
	var hold_zoom_lvl: float = scene.get_zoom_level()
	if hold_zoom_lvl < 0.75:
		printerr("  Segurar Z deveria elevar zoom até ~0.78, obtido %.3f." % hold_zoom_lvl)
		ok = false

	scene._unhandled_input(_make_key_event(KEY_Z, false))
	for _i: int in range(40):
		scene._process(0.05)
	if absf(scene.get_zoom_level() - scroll_zoom_lvl) > 0.02:
		printerr("  Soltar Z deveria voltar ao nível do scroll (%.3f vs %.3f)." % [scene.get_zoom_level(), scroll_zoom_lvl])
		ok = false

	# Zerar scroll oculta indicador de zoom
	scene.set_scroll_zoom_level(0.0)
	for _i: int in range(40):
		scene._process(0.05)
	if scene._hud.is_zoom_indicator_visible():
		printerr("  Indicador de zoom deveria ocultar ao voltar para 1.0x.")
		ok = false

	# Botão Atril no DeskHud
	var lectern_signal_count: Dictionary = {"count": 0}
	scene._hud.desk_lectern_toggle_requested.connect(func() -> void: lectern_signal_count["count"] = int(lectern_signal_count["count"]) + 1)
	scene._hud.set_desk_book_mode(true, "Volume Teste", "1 / 4", false, true, false)
	scene._hud._desk_lectern_button.pressed.emit()
	if int(lectern_signal_count["count"]) != 1 or not scene.is_lectern_pulled():
		printerr("  Botão Atril no DeskHud deveria emitir sinal e puxar o atril.")
		ok = false

	# HelpOverlay com novas entradas sem regredir TestLote25c
	var help_texts: PackedStringArray = PackedStringArray()
	_collect_labels_text(scene._help_overlay, help_texts)
	var joined_help: String = "\n".join(help_texts)
	for required: String in ["Acender / apagar abajur", "Puxar / recuar atril", "Scroll / Z", "Arrastar bloquinho"]:
		if not joined_help.contains(required):
			printerr("  HelpOverlay ausente da entrada esperada: '%s'." % required)
			ok = false
	if joined_help.contains("←") or joined_help.contains("→"):
		printerr("  HelpOverlay não pode conter setas finas ←/→.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_STATE_PATH)
	return ok
