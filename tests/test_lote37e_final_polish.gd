class_name TestLote37eFinalPolish
extends RefCounted

const LOCALES: Array[String] = [
	"de", "en", "es", "fr", "it", "pl", "pt_br", "ru", "tr", "uk",
]
const TMP_SETTINGS_PATH: String = "user://tmp_test_lote37e_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote37e_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote37e_apocrypha.json"
const TMP_MENGER_PATH: String = "user://tmp_test_lote37e_menger.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_shelf_hover_and_preview_with_open_desk_book", "callable": Callable(self, "test_shelf_hover_and_preview_with_open_desk_book")},
		{"name": "test_diegetic_3d_labels_letter_and_resting_slips_all_10_locales", "callable": Callable(self, "test_diegetic_3d_labels_letter_and_resting_slips_all_10_locales")},
		{"name": "test_tuning_fork_pcm_normal_and_anomalous_dsp", "callable": Callable(self, "test_tuning_fork_pcm_normal_and_anomalous_dsp")},
		{"name": "test_lote37e_hd4000_budget_and_zero_orphans", "callable": Callable(self, "test_lote37e_hd4000_budget_and_zero_orphans")},
	]


func _check(condition: bool, message: String) -> bool:
	if condition:
		return true
	printerr("  [37E] %s" % message)
	return false


func _remove_file(path: String) -> void:
	var fs_path: String = ProjectSettings.globalize_path(path) if (path.begins_with("user://") or path.begins_with("res://")) else path
	for suffix: String in ["", CatalogRepository.TEMP_SUFFIX, CatalogRepository.BACKUP_SUFFIX, ".prev"]:
		var target: String = fs_path + suffix
		if FileAccess.file_exists(target):
			DirAccess.remove_absolute(target)


func _cleanup_temp_files() -> void:
	for path: String in [TMP_SETTINGS_PATH, TMP_READING_PATH, TMP_APOCRYPHA_PATH, TMP_MENGER_PATH]:
		_remove_file(path)


func _boot_scene_headless() -> LibraryVoidScene:
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	scene.configure_persistence_paths(
		TMP_SETTINGS_PATH,
		TMP_READING_PATH,
		false,
		TMP_APOCRYPHA_PATH
	)
	scene._menger_store_path = TMP_MENGER_PATH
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
	if scene._reader_panel != null and is_instance_valid(scene._reader_panel) and scene._reader_panel.visible:
		scene._reader_panel.close_reader()
	if scene.is_in_menger_noclip():
		scene.exit_menger_noclip()
	if scene._audio_player != null and is_instance_valid(scene._audio_player):
		scene._audio_player._exit_tree()
	if scene._reader_panel != null and is_instance_valid(scene._reader_panel):
		scene._reader_panel._exit_tree()
	scene._exit_tree()
	scene.free()


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (
		node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D
	) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _estimate_wrapped_height(
	raw_text: String,
	usable_w: float,
	font_size: int,
	line_spacing: float,
	px_size: float
) -> float:
	var width_px: float = usable_w / maxf(px_size, 0.00001)
	var chars_per_line: float = maxf(floorf(width_px / (float(font_size) * 0.56)) - 1.0, 8.0)
	var est_lines: int = 0
	for raw_line: String in raw_text.split("\n"):
		if raw_line.is_empty():
			est_lines += 1
			continue
		var line_len: int = 0
		var line_rows: int = 1
		for word: String in raw_line.split(" ", false):
			var wlen: int = word.length()
			if line_len == 0:
				line_len = wlen
			elif float(line_len + 1 + wlen) <= chars_per_line:
				line_len += 1 + wlen
			else:
				line_rows += 1
				line_len = wlen
		est_lines += line_rows
	est_lines = maxi(est_lines, 1)
	return float(est_lines) * (float(font_size) * 1.28 + line_spacing) * px_size


func _decode_pcm16(stream: AudioStreamWAV) -> PackedFloat32Array:
	var result: PackedFloat32Array = PackedFloat32Array()
	if stream == null:
		return result
	var data: PackedByteArray = stream.data
	var sample_count: int = data.size() / 2
	result.resize(sample_count)
	for i: int in range(sample_count):
		var raw: int = data.decode_s16(i * 2)
		result[i] = float(raw) / 32768.0
	return result


func _goertzel_magnitude(
	samples: PackedFloat32Array,
	start_idx: int,
	length: int,
	target_hz: float,
	sample_rate: float
) -> float:
	if length <= 0 or start_idx < 0 or start_idx + length > samples.size():
		return 0.0
	var omega: float = TAU * target_hz / sample_rate
	var coeff: float = 2.0 * cos(omega)
	var q1: float = 0.0
	var q2: float = 0.0
	for i: int in range(length):
		var x: float = samples[start_idx + i]
		var q0: float = coeff * q1 - q2 + x
		q2 = q1
		q1 = q0
	var power: float = q1 * q1 + q2 * q2 - q1 * q2 * coeff
	return sqrt(maxf(power, 0.0)) / float(length)


func _find_ground_shelf_with_books(scene: LibraryVoidScene) -> ShelfBlock:
	for shelf: ShelfBlock in scene._active_shelves:
		if (
			shelf != null
			and is_instance_valid(shelf)
			and not shelf.is_distant_or_elevated()
			and shelf.get_book_count() > 0
		):
			return shelf
	return null


func _aim_ray_at_shelf_book(shelf: ShelfBlock, book_index: int) -> Dictionary:
	var book_xf: Transform3D = shelf.get_book_world_transform(book_index)
	var shelf_xf: Transform3D = shelf._get_safe_global_transform()
	var front_dir: Vector3 = (-shelf_xf.basis.z).normalized()
	var origin: Vector3 = book_xf.origin + front_dir * 1.4
	var dir: Vector3 = (book_xf.origin - origin).normalized()
	return {"origin": origin, "dir": dir}


func test_shelf_hover_and_preview_with_open_desk_book() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene._on_raise_all_requested()
	for _step: int in range(120):
		scene._tick_shelf_cascade(0.05)
	var target_shelf: ShelfBlock = _find_ground_shelf_with_books(scene)
	ok = _check(target_shelf != null, "nenhuma estante térrea com livros disponível após subir estantes.") and ok
	if target_shelf != null:
		# Garantir que is_rising() não bloqueie picking headless
		target_shelf._is_rising = false

		# Abre uma ficha na mesa (também testa hover de estante com ficha aberta)
		ok = _check(scene.open_apocryphal_book_on_desk(MengerRelicCatalog.ID_SLIP_01), "falha ao abrir ficha na mesa.") and ok
		ok = _check(scene._book_anim_state.is_open_on_desk(), "ficha não está OPEN_ON_DESK.") and ok

		# 1. Mirar no livro da estante com ficha/livro aberto na mesa
		var book_ray: Dictionary = _aim_ray_at_shelf_book(target_shelf, 0)
		scene.update_hover_for_world_ray(book_ray["origin"] as Vector3, book_ray["dir"] as Vector3)
		ok = _check(
			scene._hovered_book_shelf == target_shelf
			and scene._hovered_book_index == 0
			and scene._preview_panel != null
			and scene._preview_panel.visible
			and scene._preview_panel.mouse_filter == Control.MOUSE_FILTER_IGNORE
			and scene._hud.is_hint_visible()
			and scene._hud.get_interaction_hint() == Localization.t("status.hint_pick_book"),
			"hover de estante com ficha aberta na mesa falhou (shelf=%s, idx=%d, preview=%s, hint='%s')." % [
				str(scene._hovered_book_shelf != null),
				scene._hovered_book_index,
				str(scene._preview_panel.visible if scene._preview_panel != null else false),
				scene._hud.get_interaction_hint(),
			]
		) and ok

		# 2. Voltar a mirar em um elemento da mesa (abajur) limpa destaque e oculta cartão de estante
		var lamp_pos: Vector3 = Vector3(LibraryVoidScene.LAMP_POS_XZ.x, 0.95, LibraryVoidScene.LAMP_POS_XZ.y)
		scene.update_hover_for_world_ray(lamp_pos + Vector3(0.0, 0.35, 0.55), Vector3(0.0, -0.35, -0.55).normalized())
		ok = _check(
			scene._hovered_book_shelf == null
			and scene._hovered_lamp
			and not scene._preview_panel.visible
			and scene._hud.is_hint_visible(),
			"mirar no abajur não limpou hover da estante ou não ocultou cartão (shelf=%s, lamp=%s, preview=%s)." % [
				str(scene._hovered_book_shelf != null),
				str(scene._hovered_lamp),
				str(scene._preview_panel.visible),
			]
		) and ok

		# 3. Mirar novamente na estante -> volta destaque e cartão
		scene.update_hover_for_world_ray(book_ray["origin"] as Vector3, book_ray["dir"] as Vector3)
		ok = _check(
			scene._hovered_book_shelf == target_shelf and scene._preview_panel.visible,
			"retornar mira para estante não reativou hover e cartão."
		) and ok

		# 4. Mirar no vazio -> limpa tudo sem deixar estado preso
		scene.update_hover_for_world_ray(Vector3(0.0, 2.0, 0.0), Vector3.UP)
		ok = _check(
			scene._hovered_book_shelf == null
			and scene._hovered_shelf == null
			and not scene._preview_panel.visible
			and not scene._hud.is_hint_visible(),
			"mirar no vazio não limpou estado de hover/preview."
		) and ok

		# 5. Com livro apócrifo aberto, clicar em livro da estante inicia troca imediatamente
		scene.open_apocryphal_book_on_desk("apoc_curio_menger")
		scene.update_hover_for_world_ray(book_ray["origin"] as Vector3, book_ray["dir"] as Vector3)
		ok = _check(
			scene._hovered_book_shelf == target_shelf and scene._preview_panel.visible,
			"hover de estante com livro apócrifo aberto na mesa falhou."
		) and ok
		var clicked: bool = scene.try_primary_interact_for_world_ray(book_ray["origin"] as Vector3, book_ray["dir"] as Vector3)
		ok = _check(
			clicked
			and scene._hovered_book_shelf == null
			and not scene._preview_panel.visible,
			"clique em livro de estante com livro aberto na mesa não acionou troca limpa."
		) and ok
		if scene._book_anim_state.has_active_book():
			scene._cancel_book_interaction(true)

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_shelf_hover_and_preview_with_open_desk_book deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_diegetic_3d_labels_letter_and_resting_slips_all_10_locales() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene._menger_store.claim_pedestal_letter()
	scene._menger_store.record_extraction([MengerRelicCatalog.ID_SLIP_01, MengerRelicCatalog.ID_SLIP_02], 2, 1)
	scene._refresh_menger_desk_relics_visuals()

	var desk_letter_labels: Array[Label3D] = scene.get_menger_desk_letter_labels()
	var desk_slip_labels: Array[Label3D] = scene.get_menger_desk_slip_labels()
	var ped_top: Label3D = scene._menger_rig.get_pedestal_note_top_label()
	var ped_bot: Label3D = scene._menger_rig.get_pedestal_note_bottom_label()

	ok = _check(desk_letter_labels.size() == 2, "carta da mesa deve ter 2 Label3D.") and ok
	ok = _check(desk_slip_labels.size() == 5, "fichas em repouso na mesa devem ter 5 Label3D.") and ok
	ok = _check(ped_top != null and ped_bot != null, "carta do pedestal deve ter 2 Label3D.") and ok

	var all_labels: Array[Label3D] = []
	all_labels.append_array(desk_letter_labels)
	all_labels.append_array(desk_slip_labels)
	if ped_top != null:
		all_labels.append(ped_top)
	if ped_bot != null:
		all_labels.append(ped_bot)

	for lbl: Label3D in all_labels:
		ok = _check(
			lbl != null
			and lbl.shaded
			and lbl.cast_shadow == GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			and not lbl.double_sided
			and lbl.alpha_cut == Label3D.ALPHA_CUT_DISABLED
			and lbl.outline_size == 0
			and lbl.autowrap_mode == TextServer.AUTOWRAP_WORD_SMART
			and lbl.font != null,
			"propriedades HD4000 inválidas em Label3D '%s'." % (lbl.name if lbl != null else "null")
		) and ok

	# Visibilidade herdada no pedestal
	scene._menger_rig.set_pedestal_letter_visible(false)
	ok = _check(
		not scene._menger_rig._pedestal_note_labels_root.visible,
		"ocultar carta do pedestal não ocultou nó pai dos Label3D."
	) and ok
	scene._menger_rig.set_pedestal_letter_visible(true)
	ok = _check(
		scene._menger_rig._pedestal_note_labels_root.visible,
		"exibir carta do pedestal não restaurou visibilidade dos Label3D."
	) and ok

	# Atualização ao vivo: pt_br -> en -> ru -> pt_br
	var pt_letter: String = desk_letter_labels[0].text
	var pt_ped: String = ped_top.text
	var pt_slip: String = desk_slip_labels[0].text

	Localization.set_locale("en")
	scene.refresh_localization()
	var en_letter: String = desk_letter_labels[0].text
	var en_ped: String = ped_top.text
	var en_slip: String = desk_slip_labels[0].text

	Localization.set_locale("ru")
	scene.refresh_localization()
	var ru_letter: String = desk_letter_labels[0].text
	var ru_ped: String = ped_top.text
	var ru_slip: String = desk_slip_labels[0].text

	ok = _check(
		pt_letter != en_letter and en_letter != ru_letter
		and pt_ped != en_ped and en_ped != ru_ped
		and pt_slip != en_slip and en_slip != ru_slip
		and ru_letter.contains(Localization.t("menger.pedestal_note.title"))
		and ru_ped.contains(Localization.t("menger.pedestal_note.title"))
		and ru_slip.contains(Localization.t("menger.relic.menger_slip_01.title")),
		"refresh_localization() não atualizou Label3D da carta/fichas entre pt_br/en/ru."
	) and ok

	# Sem overflow nos 10 idiomas
	var ped_usable_w: float = MengerSpongeRig.PEDESTAL_NOTE_SIZE.x - 2.0 * MengerSpongeRig.PEDESTAL_NOTE_LABEL_MARGIN_X
	var ped_usable_h: float = 0.070
	for locale: String in LOCALES:
		Localization.set_locale(locale)
		scene.refresh_localization()
		var expected_title: String = Localization.t("menger.pedestal_note.title")
		var expected_slip_title: String = Localization.t("menger.relic.menger_slip_01.title")

		ok = _check(
			desk_letter_labels[0].text.contains(expected_title)
			and ped_top.text.contains(expected_title)
			and not desk_letter_labels[1].text.strip_edges().is_empty()
			and not ped_bot.text.strip_edges().is_empty()
			and desk_slip_labels[0].text.contains(expected_slip_title),
			"texto localizado ausente em '%s'." % locale
		) and ok

		# Largura e altura estimadas dentro da face útil
		for entry: Dictionary in [
			{"lbl": desk_letter_labels[0], "w": 0.130, "h": 0.077, "name": "desk_letter_top"},
			{"lbl": desk_letter_labels[1], "w": 0.130, "h": 0.077, "name": "desk_letter_bot"},
			{"lbl": ped_top, "w": ped_usable_w, "h": ped_usable_h, "name": "pedestal_top"},
			{"lbl": ped_bot, "w": ped_usable_w, "h": ped_usable_h, "name": "pedestal_bot"},
			{"lbl": desk_slip_labels[0], "w": 0.095, "h": 0.141, "name": "desk_slip_01"},
		]:
			var l: Label3D = entry["lbl"] as Label3D
			var uw: float = float(entry["w"])
			var uh: float = float(entry["h"])
			var world_w: float = l.width * l.pixel_size
			var est_h: float = _estimate_wrapped_height(l.text, uw, l.font_size, l.line_spacing, l.pixel_size)
			ok = _check(
				absf(world_w - uw) < 0.002 and est_h <= uh + 0.001,
				"overflow detectado em %s (%s): world_w=%.4f vs %.4f, est_h=%.4f vs %.4f (px=%.5f)." % [
					str(entry["name"]),
					locale,
					world_w,
					uw,
					est_h,
					uh,
					l.pixel_size,
				]
			) and ok

	Localization.set_locale("pt_br")
	scene.refresh_localization()
	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_diegetic_3d_labels_letter_and_resting_slips_all_10_locales deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok


func test_tuning_fork_pcm_normal_and_anomalous_dsp() -> bool:
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var audio: VoidAudioPlayer = VoidAudioPlayer.new()
	audio._ready()
	audio.flush_prewarm_sync()
	var ok: bool = true

	var s_clean: AudioStreamWAV = audio.get_menger_cue_stream("pulse_clean")
	var s_fork: AudioStreamWAV = audio.get_menger_cue_stream("pulse_tuning_fork")
	var s_anom: AudioStreamWAV = audio.get_menger_cue_stream("pulse_anomalous")

	for pair: Array in [
		["pulse_clean", s_clean],
		["pulse_tuning_fork", s_fork],
		["pulse_anomalous", s_anom],
	]:
		var cue_name: String = str(pair[0])
		var stream: AudioStreamWAV = pair[1] as AudioStreamWAV
		ok = _check(
			stream != null
			and stream.mix_rate == VoidAudioPlayer.MIX_RATE
			and stream.format == AudioStreamWAV.FORMAT_16_BITS
			and not stream.stereo
			and stream == audio.get_menger_cue_stream(cue_name),
			"stream %s ausente, inválido ou não cacheado." % cue_name
		) and ok

	var pcm_fork: PackedFloat32Array = _decode_pcm16(s_fork)
	var pcm_anom: PackedFloat32Array = _decode_pcm16(s_anom)
	var min_samples: int = int(2.2 * float(VoidAudioPlayer.MIX_RATE))
	ok = _check(
		pcm_fork.size() >= min_samples and pcm_anom.size() >= min_samples,
		"duração do diapasão curta demais (fork=%d, anom=%d)." % [pcm_fork.size(), pcm_anom.size()]
	) and ok

	var tail_len: int = int(0.020 * float(VoidAudioPlayer.MIX_RATE))
	for entry: Array in [["pulse_tuning_fork", pcm_fork], ["pulse_anomalous", pcm_anom]]:
		var label: String = str(entry[0])
		var buf: PackedFloat32Array = entry[1] as PackedFloat32Array
		var peak: float = 0.0
		var sum_val: float = 0.0
		for v: float in buf:
			peak = maxf(peak, absf(v))
			sum_val += v
		var dc: float = absf(sum_val / float(maxi(buf.size(), 1)))
		var tail_peak: float = 0.0
		for idx: int in range(maxi(buf.size() - tail_len, 0), buf.size()):
			tail_peak = maxf(tail_peak, absf(buf[idx]))
		ok = _check(
			peak > 0.35 and peak < 0.95 and dc < 0.01 and tail_peak < 0.01,
			"%s falhou invariantes PCM (peak=%.4f, dc=%.5f, tail=%.5f)." % [label, peak, dc, tail_peak]
		) and ok

	# Assinatura espectral distinta: normal concentra energia em f0=416Hz; anômalo tem trítono/segunda menor
	var win_start: int = int(0.30 * float(VoidAudioPlayer.MIX_RATE))
	var win_len: int = mini(int(1.50 * float(VoidAudioPlayer.MIX_RATE)), mini(pcm_fork.size(), pcm_anom.size()) - win_start)
	var f0_fork: float = _goertzel_magnitude(pcm_fork, win_start, win_len, 416.0, float(VoidAudioPlayer.MIX_RATE))
	var tri_fork: float = _goertzel_magnitude(pcm_fork, win_start, win_len, 416.0 * 1.41421356, float(VoidAudioPlayer.MIX_RATE))
	var m2_fork: float = _goertzel_magnitude(pcm_fork, win_start, win_len, 416.0 * 1.05946309, float(VoidAudioPlayer.MIX_RATE))

	var tri_anom: float = _goertzel_magnitude(pcm_anom, win_start, win_len, 416.0 * 1.41421356, float(VoidAudioPlayer.MIX_RATE))
	var m2_anom: float = _goertzel_magnitude(pcm_anom, win_start, win_len, 416.0 * 1.05946309, float(VoidAudioPlayer.MIX_RATE))

	var diff_sq: float = 0.0
	for i: int in range(win_len):
		var d: float = pcm_fork[win_start + i] - pcm_anom[win_start + i]
		diff_sq += d * d
	var diff_rms: float = sqrt(diff_sq / float(maxi(win_len, 1)))

	ok = _check(
		f0_fork > 0.05
		and tri_anom > tri_fork * 8.0
		and m2_anom > m2_fork * 4.0
		and diff_rms > 0.15,
		"assinatura espectral normal vs dissonante não ficou distinta (f0=%.4f, tri=%.5f/%.5f, m2=%.5f/%.5f, diff_rms=%.4f)." % [
			f0_fork,
			tri_fork,
			tri_anom,
			m2_fork,
			m2_anom,
			diff_rms,
		]
	) and ok

	audio._exit_tree()
	audio.free()
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_tuning_fork_pcm_normal_and_anomalous_dsp deixou nós órfãos."
	) and ok
	return ok


func test_lote37e_hd4000_budget_and_zero_orphans() -> bool:
	_cleanup_temp_files()
	Localization.set_locale("pt_br")
	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	var warm_light: OmniLight3D = scene.find_child("WarmDeskLight", true, false) as OmniLight3D
	ok = _check(
		warm_light != null
		and not warm_light.shadow_enabled
		and _count_dynamic_lights(scene) == 1,
		"orçamento de luz/sombra HD4000 violado."
	) and ok

	ok = _check(
		scene._menger_rig.get_render_node_count() == 3,
		"MengerSpongeRig.get_render_node_count() divergiu de 3."
	) and ok

	_dispose_scene_headless(scene)
	ok = _check(
		int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT)) <= orphans_before,
		"test_lote37e_hd4000_budget_and_zero_orphans deixou nós órfãos."
	) and ok
	_cleanup_temp_files()
	return ok
