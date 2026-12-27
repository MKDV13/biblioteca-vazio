class_name TestLote32aInputCaptureAndTactile
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote32a_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote32a_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote32a_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_3d_actions_preserve_aim_lock_and_tab_no_wasd_hitch", "callable": Callable(self, "test_3d_actions_preserve_aim_lock_and_tab_no_wasd_hitch")},
		{"name": "test_2d_modals_suspend_and_restore_aim_lock", "callable": Callable(self, "test_2d_modals_suspend_and_restore_aim_lock")},
		{"name": "test_alt_tab_focus_and_menger_exit_restore", "callable": Callable(self, "test_alt_tab_focus_and_menger_exit_restore")},
		{"name": "test_exponential_zoom_tangent_sensitivity_damping_microphysics_and_hysteresis", "callable": Callable(self, "test_exponential_zoom_tangent_sensitivity_damping_microphysics_and_hysteresis")},
		{"name": "test_new_book_foley_reticle_pulse_hd4000_budget_and_zero_orphans", "callable": Callable(self, "test_new_book_foley_reticle_pulse_hd4000_budget_and_zero_orphans")},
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


func _pick_first_non_apocryphal_source_id(scene: LibraryVoidScene) -> String:
	if scene == null or scene._snapshot == null:
		return ""
	for src: SourceRecord in scene._snapshot.sources:
		if src == null:
			continue
		if ApocryphaCatalog.is_apocryphal_source_id(src.id):
			continue
		if scene._build_projection_for_source(src.id) != null:
			return src.id
	return ""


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


func _validate_foley_stream(stream: AudioStreamWAV, label: String) -> bool:
	if stream == null:
		printerr("  [%s] AudioStreamWAV nulo." % label)
		return false
	if stream.format != AudioStreamWAV.FORMAT_16_BITS or stream.mix_rate != VoidAudioPlayer.MIX_RATE:
		printerr("  [%s] Formato/taxa inválidos (fmt=%d rate=%d)." % [label, stream.format, stream.mix_rate])
		return false
	var pcm: PackedByteArray = stream.data
	if pcm.size() < 400 or (pcm.size() % 2) != 0:
		printerr("  [%s] Tamanho PCM inválido: %d bytes." % [label, pcm.size()])
		return false
	var count: int = int(pcm.size() / 2)
	var peak: float = 0.0
	var sum_val: float = 0.0
	for i: int in range(count):
		var s: float = float(pcm.decode_s16(i * 2)) / 32767.0
		if is_nan(s) or is_inf(s) or absf(s) > 1.001:
			printerr("  [%s] Sample inválido no índice %d." % [label, i])
			return false
		peak = maxf(peak, absf(s))
		sum_val += s
	var dc: float = absf(sum_val / float(maxi(count, 1)))
	var first_amp: float = absf(float(pcm.decode_s16(0)) / 32767.0)
	var last_amp: float = absf(float(pcm.decode_s16((count - 1) * 2)) / 32767.0)
	if peak <= 0.05 or peak > 0.65:
		printerr("  [%s] Pico fora de (0.05, 0.65]: %.4f." % [label, peak])
		return false
	if dc >= 0.02:
		printerr("  [%s] DC offset elevado: %.5f." % [label, dc])
		return false
	if first_amp > 0.02 or last_amp > 0.02:
		printerr("  [%s] Fade de borda insuficiente (start=%.4f end=%.4f)." % [label, first_amp, last_amp])
		return false
	return true


func test_3d_actions_preserve_aim_lock_and_tab_no_wasd_hitch() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	# Alternar Tab com _walk_latched=false não deve travar o movimento WASD
	scene._walk_latched = false
	scene._unhandled_input(_make_key_event(KEY_TAB, true))
	if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
		printerr("  Tab deveria ativar _preferred_aim_locked e _mouse_captured.")
		ok = false
	if scene._walk_latched:
		printerr("  Tab não deveria acionar _reset_walk_state() / _walk_latched=true.")
		ok = false
	if scene._hud == null or not scene._hud._mouse_captured:
		printerr("  DeskHud não refletiu captura ativa após Tab.")
		ok = false

	# Abrir livro na mesa e concluir _on_desk_cover_opened() preserva mira travada
	var src_id: String = _pick_first_non_apocryphal_source_id(scene)
	if src_id.is_empty():
		printerr("  Nenhuma fonte não-apócrifa disponível para teste.")
		ok = false
	else:
		scene._open_source_on_desk(src_id, -1, false)
		scene._on_desk_cover_opened()
		if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
			printerr("  _on_desk_cover_opened() perdeu a mira travada (pref=%s cap=%s)." % [str(scene.is_preferred_aim_locked()), str(scene.is_mouse_captured())])
			ok = false
		if DisplayServer.get_name() != "headless" and Input.mouse_mode != Input.MOUSE_MODE_CAPTURED:
			printerr("  Input.mouse_mode não permaneceu CAPTURED após abrir capa na mesa.")
			ok = false

	# Atalho R (_return_to_desk) também preserva mira travada
	scene._return_to_desk()
	if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
		printerr("  _return_to_desk() perdeu a mira travada (pref=%s cap=%s)." % [str(scene.is_preferred_aim_locked()), str(scene.is_mouse_captured())])
		ok = false

	# Alternar Tab novamente solta a mira sem engasgar WASD
	scene._walk_latched = false
	scene._unhandled_input(_make_key_event(KEY_TAB, true))
	if scene.is_preferred_aim_locked() or scene.is_mouse_captured():
		printerr("  Segundo Tab deveria liberar a mira travada.")
		ok = false
	if scene._walk_latched:
		printerr("  Segundo Tab não deveria engasgar WASD (_walk_latched=true).")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_2d_modals_suspend_and_restore_aim_lock() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene._set_mouse_captured(true)
	if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
		printerr("  Falha ao travar mira antes dos testes de modal.")
		ok = false

	# PauseMenu suspende captura preservando intenção e restaura ao fechar
	scene._open_pause_menu()
	if not scene.is_preferred_aim_locked() or scene.is_mouse_captured():
		printerr("  PauseMenu deveria suspender captura mantendo _preferred_aim_locked=true.")
		ok = false
	scene._close_pause_menu()
	if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
		printerr("  Fechar PauseMenu deveria restaurar captura automaticamente.")
		ok = false

	# SettingsPanel round-trip (via _on_generic_modal_closed)
	scene._on_open_settings_requested()
	if not scene.is_preferred_aim_locked() or scene.is_mouse_captured():
		printerr("  SettingsPanel deveria suspender captura mantendo _preferred_aim_locked=true.")
		ok = false
	scene._settings_panel.close_settings()
	if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
		printerr("  Fechar SettingsPanel deveria restaurar captura automaticamente.")
		ok = false

	# BookReaderPanel aberto a partir de uma estante ativa
	scene._on_raise_all_requested()
	var shelf_to_open: ShelfBlock = null
	for shelf: ShelfBlock in scene._active_shelves:
		if is_instance_valid(shelf):
			shelf_to_open = shelf
			break
	if shelf_to_open == null:
		printerr("  Nenhuma estante ativa disponível após _on_raise_all_requested().")
		ok = false
	else:
		scene._open_shelf_in_reader(shelf_to_open, 0)
		if not scene._reader_panel.visible:
			printerr("  BookReaderPanel deveria ficar visível.")
			ok = false
		if not scene.is_preferred_aim_locked() or scene.is_mouse_captured():
			printerr("  BookReaderPanel deveria suspender captura mantendo _preferred_aim_locked=true.")
			ok = false
		scene._reader_panel.close_reader()
		if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
			printerr("  Fechar BookReaderPanel deveria restaurar captura automaticamente.")
			ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_alt_tab_focus_and_menger_exit_restore() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene._set_mouse_captured(true)
	scene._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_OUT)
	if scene.is_window_focused():
		printerr("  WM_WINDOW_FOCUS_OUT deveria marcar _window_focused=false.")
		ok = false
	if not scene.is_preferred_aim_locked() or scene.is_mouse_captured():
		printerr("  WM_WINDOW_FOCUS_OUT deveria suspender captura preservando intenção.")
		ok = false

	scene._notification(Node.NOTIFICATION_WM_WINDOW_FOCUS_IN)
	if not scene.is_window_focused():
		printerr("  WM_WINDOW_FOCUS_IN deveria marcar _window_focused=true.")
		ok = false
	if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
		printerr("  WM_WINDOW_FOCUS_IN deveria restaurar captura automaticamente.")
		ok = false

	# Ciclo Menger partindo de mira travada (deve restaurar true)
	if not scene.enter_menger_noclip("test_locked"):
		printerr("  enter_menger_noclip('test_locked') falhou.")
		ok = false
	scene._set_mouse_captured(false)
	if not scene.exit_menger_noclip():
		printerr("  exit_menger_noclip() falhou no caso locked.")
		ok = false
	if not scene.is_preferred_aim_locked() or not scene.is_mouse_captured():
		printerr("  exit_menger_noclip() deveria restaurar _pre_menger_walking=true.")
		ok = false

	# Ciclo Menger partindo de cursor livre (deve restaurar false)
	scene._set_mouse_captured(false)
	if not scene.enter_menger_noclip("test_unlocked"):
		printerr("  enter_menger_noclip('test_unlocked') falhou.")
		ok = false
	scene._set_mouse_captured(true)
	if not scene.exit_menger_noclip():
		printerr("  exit_menger_noclip() falhou no caso unlocked.")
		ok = false
	if scene.is_preferred_aim_locked() or scene.is_mouse_captured():
		printerr("  exit_menger_noclip() deveria restaurar _pre_menger_walking=false.")
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_exponential_zoom_tangent_sensitivity_damping_microphysics_and_hysteresis() -> bool:
	var ok: bool = true

	# Curva exponencial de zoom: em z=0.5 para base=62° e M_max=4.5x, magnificação ~ sqrt(4.5) = 2.12x
	var base_fov: float = 62.0
	var min_fov: float = DeskTactileMath.compute_target_min_fov_deg(base_fov, 4.5, DeskTactileMath.MIN_SAFE_ZOOM_FOV_DEG)
	var mid_fov: float = DeskTactileMath.compute_zoom_fov(base_fov, 0.5, min_fov)
	var mid_mag: float = DeskTactileMath.compute_zoom_magnification(base_fov, mid_fov)
	var expected_mid_mag: float = sqrt(4.5)
	if absf(mid_mag - expected_mid_mag) > 0.03:
		printerr("  Magnificação em zoom=0.5 esperada ~%.3fx, obtida %.3fx (mid_fov=%.3f°)." % [expected_mid_mag, mid_mag, mid_fov])
		ok = false

	# Sensibilidade por razão de tangentes e piso 0.16
	if not is_equal_approx(DeskTactileMath.MIN_SENSITIVITY_SCALE, 0.16):
		printerr("  MIN_SENSITIVITY_SCALE esperado 0.16, obtido %.3f." % DeskTactileMath.MIN_SENSITIVITY_SCALE)
		ok = false
	var sens_max_zoom: float = DeskTactileMath.compute_zoom_sensitivity_scale(base_fov, min_fov)
	if sens_max_zoom >= 0.24 or sens_max_zoom < 0.16:
		printerr("  Sensibilidade em 4.5x fora de [0.16, 0.24): %.4f." % sens_max_zoom)
		ok = false
	var sens_clamped: float = DeskTactileMath.compute_zoom_sensitivity_scale(base_fov, 2.0)
	if not is_equal_approx(sens_clamped, 0.16):
		printerr("  Sensibilidade em FOV extremo deveria clampar em 0.16, obtido %.4f." % sens_clamped)
		ok = false

	# Damping exponencial independente de FPS (30 FPS vs 120 FPS em 1.0 s)
	var v30: float = 0.0
	var a30: float = DeskTactileMath.compute_exp_damp_alpha(4.0, 1.0 / 30.0)
	for _i: int in range(30):
		v30 = lerpf(v30, 1.0, a30)
	var v120: float = 0.0
	var a120: float = DeskTactileMath.compute_exp_damp_alpha(4.0, 1.0 / 120.0)
	for _i: int in range(120):
		v120 = lerpf(v120, 1.0, a120)
	if absf(v30 - v120) > 0.001:
		printerr("  Damping exponencial divergiu entre 30 FPS e 120 FPS: %.6f vs %.6f." % [v30, v120])
		ok = false

	# Micro-física atenuada em zoom=1.0 vs zoom=0.0
	var mp_rest: CameraMicroPhysics = CameraMicroPhysics.new()
	var mp_zoom: CameraMicroPhysics = CameraMicroPhysics.new()
	var out_rest: Dictionary = {}
	var out_zoom: Dictionary = {}
	for _i: int in range(60):
		out_rest = mp_rest.step(1.0 / 60.0, 0.0, 2.8, true, 0.04, 0.0)
		out_zoom = mp_zoom.step(1.0 / 60.0, 0.0, 2.8, true, 0.04, 1.0)
	var off_rest_len: float = (out_rest["camera_offset"] as Vector3).length()
	var off_zoom_len: float = (out_zoom["camera_offset"] as Vector3).length()
	var roll_rest_abs: float = absf(float(out_rest["camera_roll_rad"]))
	var roll_zoom_abs: float = absf(float(out_zoom["camera_roll_rad"]))
	if off_rest_len <= 0.0005 or off_zoom_len > off_rest_len * 0.25:
		printerr("  Respiração não atenuou no zoom máximo (rest=%.5f zoom=%.5f)." % [off_rest_len, off_zoom_len])
		ok = false
	if roll_rest_abs <= 0.001 or roll_zoom_abs > roll_rest_abs * 0.25:
		printerr("  Roll não atenuou no zoom máximo (rest=%.5f zoom=%.5f)." % [roll_rest_abs, roll_zoom_abs])
		ok = false

	# Banda de histerese do BookPreviewPanel (hide > 0.18, show < 0.10)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	var scene: LibraryVoidScene = _boot_scene_headless()
	var src_id: String = _pick_first_non_apocryphal_source_id(scene)
	if src_id.is_empty():
		printerr("  Nenhuma fonte não-apócrifa disponível para teste de histerese.")
		ok = false
	else:
		scene._open_source_on_desk(src_id, -1, false)
		scene._on_desk_cover_opened()
		if not scene._preview_panel.visible:
			printerr("  BookPreviewPanel deveria iniciar visível com livro aberto na mesa em zoom=0.")
			ok = false
		# Dentro da banda (0.14): permanece visível
		scene._current_zoom_level = 0.14
		scene.set_scroll_zoom_level(0.14)
		scene._update_optical_zoom(0.0)
		if not scene._preview_panel.visible:
			printerr("  BookPreviewPanel ocultou cedo demais em zoom=0.14 (hide > 0.18).")
			ok = false
		# Acima de 0.18: oculta
		scene._current_zoom_level = 0.22
		scene.set_scroll_zoom_level(0.22)
		scene._update_optical_zoom(0.0)
		if scene._preview_panel.visible or not scene._desk_preview_hidden_by_zoom:
			printerr("  BookPreviewPanel deveria ocultar em zoom=0.22.")
			ok = false
		# De volta dentro da banda (0.12): permanece oculto (sem piscar)
		scene._current_zoom_level = 0.12
		scene.set_scroll_zoom_level(0.12)
		scene._update_optical_zoom(0.0)
		if scene._preview_panel.visible or not scene._desk_preview_hidden_by_zoom:
			printerr("  BookPreviewPanel não respeitou histerese ao voltar para zoom=0.12 (show < 0.10).")
			ok = false
		# Abaixo de 0.10: reaparece
		scene._current_zoom_level = 0.08
		scene.set_scroll_zoom_level(0.08)
		scene._update_optical_zoom(0.0)
		if not scene._preview_panel.visible or scene._desk_preview_hidden_by_zoom:
			printerr("  BookPreviewPanel deveria reaparecer em zoom=0.08.")
			ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_new_book_foley_reticle_pulse_hd4000_budget_and_zero_orphans() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	# Validação DSP dos novos foleys procedurais
	var pickup_stream: AudioStreamWAV = scene._audio_player.get_book_pickup_stream()
	var cover_stream: AudioStreamWAV = scene._audio_player.get_book_cover_open_stream()
	if not _validate_foley_stream(pickup_stream, "book_pickup"):
		ok = false
	if not _validate_foley_stream(cover_stream, "book_cover_open"):
		ok = false
	if pickup_stream != null and cover_stream != null and pickup_stream.data == cover_stream.data:
		printerr("  book_pickup e book_cover_open não podem ter PCM idêntico.")
		ok = false
	scene._audio_player.play_book_pickup_3d(Vector3(0.5, 1.1, -1.5))
	scene._audio_player.play_book_cover_open_3d(LibraryVoidScene.DESK_BOOK_FLAT_POS)

	# Pulso sutil de escala na retícula do DeskHud + âncora inferior 31C intacta
	var hud: DeskHud = scene._hud
	hud.set_walk_mode_captured(true)
	hud.set_interaction_hint("Clique: pegar livro")
	for _i: int in range(25):
		hud._process(0.05)
	if hud.get_reticle_scale().x <= 1.10:
		printerr("  Retícula não expandiu no hover: %.3f." % hud.get_reticle_scale().x)
		ok = false
	if not is_equal_approx(hud._interaction_hint_banner.anchor_top, 1.0):
		printerr("  Âncora inferior do Lote 31C foi alterada: %.2f." % hud._interaction_hint_banner.anchor_top)
		ok = false

	hud.pulse_reticle_interact()
	if hud.get_reticle_scale().x < 1.28:
		printerr("  Pulso de clique da retícula insuficiente: %.3f." % hud.get_reticle_scale().x)
		ok = false
	hud.set_interaction_hint("")
	for _i: int in range(40):
		hud._process(0.05)
	if absf(hud.get_reticle_scale().x - 1.0) > 0.01:
		printerr("  Retícula não voltou para escala 1.0 após encerrar hover/clique: %.3f." % hud.get_reticle_scale().x)
		ok = false
	if hud.is_processing():
		printerr("  DeskHud continuou com _process ativo após estabilizar retícula.")
		ok = false

	# Orçamento HD 4000: exatamente 1 luz dinâmica
	var light_count: int = _count_dynamic_lights(scene)
	if light_count != 1:
		printerr("  Orçamento HD 4000 violado: dynamic_light_count=%d (esperado 1)." % light_count)
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos detectado no Lote 32A: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	return ok
