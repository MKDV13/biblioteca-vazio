class_name TestLote29cBookSpreadsAndBinding
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote29c_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote29c_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote29c_apocrypha.json"


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_real_spreads_no_repeated_page", "callable": Callable(self, "test_real_spreads_no_repeated_page")},
		{"name": "test_scene_full_spread_turning_and_menger_noclip_trigger", "callable": Callable(self, "test_scene_full_spread_turning_and_menger_noclip_trigger")},
		{"name": "test_desk_book_rig_center_gutter_mesh_and_inner_gap", "callable": Callable(self, "test_desk_book_rig_center_gutter_mesh_and_inner_gap")},
		{"name": "test_preview_panel_hidden_for_apocrypha_and_zoom", "callable": Callable(self, "test_preview_panel_hidden_for_apocrypha_and_zoom")},
		{"name": "test_all_16_apocrypha_books_glyph_coverage", "callable": Callable(self, "test_all_16_apocrypha_books_glyph_coverage")},
		{"name": "test_hd4000_budget_and_zero_orphans", "callable": Callable(self, "test_hd4000_budget_and_zero_orphans")},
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


func _build_fixture_snapshot() -> CatalogSnapshot:
	var src: SourceRecord = SourceRecord.new(
		"src_l29c_normal",
		"Caderno Comum 29C",
		"pdf_doc",
		2026,
		"2026-12-26",
		"user://inexistente_l29c_normal.pdf",
		4,
		"page",
		"#5C4B3B",
		"Fixture para teste de preview e spreads."
	)
	var anchors: Array[AnchorRecord] = []
	for i: int in range(4):
		anchors.append(AnchorRecord.new(
			"anc_l29c_%d" % i,
			src.id,
			"page:%d" % (i + 1),
			"Folha %d" % (i + 1),
			"2026-12-26",
			"Anotação de teste %d." % (i + 1),
			["lote29c"],
			{}
		))
	return CatalogSnapshot.new("1.0.0", "l29c_fixture", "2026-12-26T00:00:00Z", [src], anchors)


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


func test_real_spreads_no_repeated_page() -> bool:
	var ok: bool = true

	var empty_spread: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(0, 0)
	if int(empty_spread["left_index"]) != -1 or int(empty_spread["right_index"]) != -1 or not bool(empty_spread["is_flyleaf"]):
		printerr("  Spread vazio inesperado: %s" % str(empty_spread))
		ok = false

	for total: int in [1, 3, 4, 5, 8]:
		var spreads: Array[Dictionary] = []
		var seen_pages: Dictionary = {}
		var idx: int = 0
		while idx < total:
			var sp: Dictionary = ApocryphaPageRenderer.resolve_spread_page_indices(idx, total)
			spreads.append(sp)
			var l_idx: int = int(sp["left_index"])
			var r_idx: int = int(sp["right_index"])
			if l_idx >= 0:
				if seen_pages.has(l_idx):
					printerr("  Página repetida %d em total=%d (left): %s" % [l_idx, total, str(sp)])
					ok = false
				seen_pages[l_idx] = true
			if r_idx >= 0:
				if seen_pages.has(r_idx):
					printerr("  Página repetida %d em total=%d (right): %s" % [r_idx, total, str(sp)])
					ok = false
				seen_pages[r_idx] = true
			var next_idx: int = 1 if idx == 0 else (l_idx + 2)
			if next_idx <= idx or next_idx >= total:
				break
			idx = next_idx

		for k: int in range(spreads.size() - 1):
			var prev_right: int = int(spreads[k]["right_index"])
			var next_left: int = int(spreads[k + 1]["left_index"])
			if prev_right >= 0 and prev_right == next_left:
				printerr("  Janela deslizante detectada em total=%d: página %d foi de right para left." % [total, prev_right])
				ok = false

		if seen_pages.size() != total:
			printerr("  Cobertura incompleta para total=%d: vistos=%d." % [total, seen_pages.size()])
			ok = false

		if total == 3:
			if (
				spreads.size() != 2
				or not bool(spreads[0]["is_flyleaf"]) or int(spreads[0]["right_index"]) != 0
				or int(spreads[1]["left_index"]) != 1 or int(spreads[1]["right_index"]) != 2
				or bool(spreads[1]["is_endleaf"])
			):
				printerr("  Spreads inesperados para 3 páginas: %s" % str(spreads))
				ok = false
		elif total == 8:
			var last_sp: Dictionary = spreads[spreads.size() - 1]
			if int(last_sp["left_index"]) != 7 or int(last_sp["right_index"]) != -1 or not bool(last_sp["is_endleaf"]):
				printerr("  Último spread de 8 páginas deveria ser [P8 | Endleaf]: %s" % str(last_sp))
				ok = false

	# Renderização efetiva da folha de guarda final em livro de 8 páginas
	var diss: Dictionary = ApocryphaCatalog.get_book_by_id("apoc_dream_dissociation")
	var last_images: Dictionary = ApocryphaPageRenderer.render_book_spread_images(diss, 7, 384, 512)
	var left_img: Image = last_images.get("left", null) as Image
	var right_img: Image = last_images.get("right", null) as Image
	if left_img == null or right_img == null:
		printerr("  Imagens do último spread de apoc_dream_dissociation nulas.")
		ok = false
	elif left_img.get_format() != Image.FORMAT_RGB8 or right_img.get_format() != Image.FORMAT_RGB8:
		printerr("  Formato inválido no último spread (esperado FORMAT_RGB8).")
		ok = false
	elif left_img.get_data() == right_img.get_data():
		printerr("  Folha de guarda final não pode repetir a página esquerda.")
		ok = false

	return ok


func test_scene_full_spread_turning_and_menger_noclip_trigger() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	# 1. apoc_curio_menger (3 páginas)
	if not scene.open_apocryphal_book_on_desk("apoc_curio_menger"):
		printerr("  Falha ao abrir apoc_curio_menger.")
		_dispose_scene_headless(scene)
		return false
	if scene._hud._desk_position_label.text != "Pág. 1 / 3":
		printerr("  Posição inicial esperada 'Pág. 1 / 3', obtida '%s'." % scene._hud._desk_position_label.text)
		ok = false
	scene._on_desk_page_turn_requested(1)
	if scene._book_anim_state.item_index != 1 or scene._hud._desk_position_label.text != "Pág. 2–3 / 3":
		printerr("  Após 1 virada em 3 págs esperado idx=1 e 'Pág. 2–3 / 3', obtido idx=%d '%s'." % [scene._book_anim_state.item_index, scene._hud._desk_position_label.text])
		ok = false
	if not scene._hud._desk_next_button.disabled:
		printerr("  Botão próxima página deveria estar desabilitado no último spread [2–3 / 3].")
		ok = false
	scene._on_desk_page_turn_requested(1)
	if scene._book_anim_state.item_index != 1:
		printerr("  Virar além do fim em 3 págs não deveria alterar item_index (obtido %d)." % scene._book_anim_state.item_index)
		ok = false
	scene._on_desk_page_turn_requested(-1)
	if scene._book_anim_state.item_index != 0 or scene._hud._desk_position_label.text != "Pág. 1 / 3":
		printerr("  Voltar do spread [2–3 / 3] deveria retornar para idx=0 'Pág. 1 / 3'.")
		ok = false

	# 2. apoc_event_menger_gate (3 páginas) -> 1 virada já exibe última página e dispara noclip_menger
	scene.open_apocryphal_book_on_desk("apoc_event_menger_gate")
	if scene.is_in_menger_noclip():
		printerr("  Não deveria entrar em noclip já no spread 0.")
		ok = false
	scene._on_desk_page_turn_requested(1)
	if not scene.is_in_menger_noclip() or scene.get_last_apocrypha_action() != "noclip_menger":
		printerr("  Spread final de apoc_event_menger_gate deveria disparar noclip_menger.")
		ok = false
	scene.exit_menger_noclip()

	# 3. apoc_dream_dissociation (8 páginas) -> 4 viradas até [P8 | Endleaf]
	scene.open_apocryphal_book_on_desk("apoc_dream_dissociation")
	var expected_indices: Array[int] = [1, 3, 5, 7]
	var expected_labels: Array[String] = ["Pág. 2–3 / 8", "Pág. 4–5 / 8", "Pág. 6–7 / 8", "Pág. 8 / 8"]
	for i: int in range(expected_indices.size()):
		scene._on_desk_page_turn_requested(1)
		if scene._book_anim_state.item_index != expected_indices[i]:
			printerr("  Virada %d em 8 págs esperada idx=%d, obtido %d." % [i + 1, expected_indices[i], scene._book_anim_state.item_index])
			ok = false
		if scene._hud._desk_position_label.text != expected_labels[i]:
			printerr("  Virada %d em 8 págs esperada label '%s', obtido '%s'." % [i + 1, expected_labels[i], scene._hud._desk_position_label.text])
			ok = false
	if not is_equal_approx(scene.get_active_apocrypha_reading_progress(), 1.0):
		printerr("  Progresso final em apoc_dream_dissociation esperado 1.0, obtido %.3f." % scene.get_active_apocrypha_reading_progress())
		ok = false
	scene._on_desk_page_turn_requested(1)
	if scene._book_anim_state.item_index != 7:
		printerr("  5ª virada em 8 págs deveria permanecer em idx=7, obtido %d." % scene._book_anim_state.item_index)
		ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_desk_book_rig_center_gutter_mesh_and_inner_gap() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig._ready()

	var ok: bool = true
	if not rig.has_center_gutter_mesh():
		printerr("  has_center_gutter_mesh() retornou false.")
		ok = false
	var inner_gap: float = rig.get_page_blocks_inner_gap_meters()
	if inner_gap > 0.005 or inner_gap < 0.0:
		printerr("  get_page_blocks_inner_gap_meters() fora da faixa [0, 0.005]: %.5f" % inner_gap)
		ok = false

	var gutter: MeshInstance3D = rig.get_node_or_null("DeskBookRoot/CenterGutterMesh") as MeshInstance3D
	if gutter == null or not (gutter.mesh is ArrayMesh):
		printerr("  CenterGutterMesh ausente ou sem ArrayMesh.")
		ok = false
	else:
		var tris: int = ProceduralMeshBakery.get_triangle_count(gutter.mesh as ArrayMesh)
		if tris <= 0 or tris > 32:
			printerr("  Orçamento de triângulos de CenterGutterMesh inválido: %d (esperado 1..32)." % tris)
			ok = false
		if gutter.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			printerr("  CenterGutterMesh deveria ter cast_shadow OFF.")
			ok = false
		var mat: StandardMaterial3D = gutter.material_override as StandardMaterial3D
		if mat == null or mat.transparency != BaseMaterial3D.TRANSPARENCY_DISABLED:
			printerr("  CenterGutterMesh deveria usar StandardMaterial3D opaco.")
			ok = false
		if gutter.visible:
			printerr("  CenterGutterMesh deveria iniciar oculto com livro fechado.")
			ok = false

		rig.set_open_static(12)
		if not gutter.visible:
			printerr("  CenterGutterMesh deveria estar visível após set_open_static(12).")
			ok = false
		rig.set_cover_open_progress(0.0)
		if gutter.visible:
			printerr("  CenterGutterMesh deveria estar oculto com capa fechada (t=0.0).")
			ok = false
		rig.set_cover_open_progress(1.0)
		if not gutter.visible:
			printerr("  CenterGutterMesh deveria estar visível com capa aberta (t=1.0).")
			ok = false
		rig.play_close_cover()
		if gutter.visible:
			printerr("  CenterGutterMesh deveria ocultar em play_close_cover().")
			ok = false
		rig.set_open_static(12)
		rig.cancel_and_hide()
		if gutter.visible:
			printerr("  CenterGutterMesh deveria ocultar em cancel_and_hide().")
			ok = false

	# Verifica também orçamento e recuo dos grampos do atril (sem invadir o rodapé das páginas)
	var lectern_meshes: Dictionary = ProceduralMeshBakery.build_desk_lectern_mesh(0.44, 0.28, 0.28, DeskTactileMath.DEFAULT_LECTERN_TILT_DEG)
	var wood_mesh: ArrayMesh = lectern_meshes.get("wood_mesh", null) as ArrayMesh
	var brass_mesh: ArrayMesh = lectern_meshes.get("brass_mesh", null) as ArrayMesh
	var total_tris: int = ProceduralMeshBakery.get_triangle_count(wood_mesh) + ProceduralMeshBakery.get_triangle_count(brass_mesh)
	if total_tris <= 0 or total_tris > 260:
		printerr("  Orçamento do atril inválido após ajuste: %d (esperado <= 260)." % total_tris)
		ok = false
	if brass_mesh != null:
		var pivot: Vector3 = Vector3(0.0, 0.018, 0.28 * 0.5 - 0.022)
		var inv_board: Transform3D = Transform3D(Basis(Vector3.RIGHT, deg_to_rad(DeskTactileMath.DEFAULT_LECTERN_TILT_DEG)), pivot).affine_inverse()
		var arrays: Array = brass_mesh.surface_get_arrays(0)
		var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
		for v: Vector3 in verts:
			var lv: Vector3 = inv_board * v
			if lv.z < -0.008:
				printerr("  Trava de latão do atril invadiu área da página (local z=%.4f < -0.008)." % lv.z)
				ok = false
				break
			if lv.y > 0.036:
				printerr("  Trava de latão do atril alta demais (local y=%.4f > 0.036)." % lv.y)
				ok = false
				break

	rig.free()
	factory.clear_cache()
	return ok


func test_preview_panel_hidden_for_apocrypha_and_zoom() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	# 1. Livro apócrifo aberto -> preview oculto
	scene.open_apocryphal_book_on_desk("apoc_curio_menger")
	if scene._preview_panel != null and scene._preview_panel.visible:
		printerr("  BookPreviewPanel deveria estar oculto durante leitura de livro apócrifo.")
		ok = false
	scene._close_desk_book_animated()

	# 2. Livro normal aberto sem zoom -> preview visível
	var snap: CatalogSnapshot = _build_fixture_snapshot()
	scene._snapshot = snap
	var all_projs: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 4)
	var proj: ShelfProjection = all_projs[0] if not all_projs.is_empty() else null
	if proj == null or proj.items.is_empty():
		printerr("  Fixture de livro normal vazia.")
		_dispose_scene_headless(scene)
		return false

	scene._carried_projection = proj
	scene._carried_item = proj.items[0]
	scene._carried_book_group = ShelfBookGroup.new(
		"book:src_l29c_normal",
		"src_l29c_normal",
		proj.items[0].source,
		proj.title,
		proj.items[0].spine_color,
		proj.items
	)
	scene._book_anim_state.begin_pickup(proj.shelf_id, "src_l29c_normal", 0, proj.items.size())
	scene._book_anim_state.finish_pickup()
	scene._book_anim_state.begin_deposit()
	scene._book_anim_state.finish_deposit_and_open()
	scene._on_desk_cover_opened()

	if scene._preview_panel == null or not scene._preview_panel.visible:
		printerr("  BookPreviewPanel deveria estar visível para livro normal sem zoom.")
		ok = false

	# 3. Zoom > 0.2 -> preview oculto
	scene.set_scroll_zoom_level(0.5)
	for _i: int in range(30):
		scene._process(0.05)
	if scene.get_zoom_level() <= 0.2 or scene._preview_panel.visible:
		printerr("  Com zoom=%.3f, BookPreviewPanel deveria estar oculto (visible=%s)." % [scene.get_zoom_level(), str(scene._preview_panel.visible)])
		ok = false

	# 4. Zerar zoom -> preview retorna
	scene.set_scroll_zoom_level(0.0)
	for _i: int in range(40):
		scene._process(0.05)
	if scene.get_zoom_level() > 0.05 or not scene._preview_panel.visible:
		printerr("  Ao zerar zoom (%.3f), BookPreviewPanel deveria reaparecer (visible=%s)." % [scene.get_zoom_level(), str(scene._preview_panel.visible)])
		ok = false

	scene._close_desk_book_animated()
	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_all_16_apocrypha_books_glyph_coverage() -> bool:
	var ok: bool = true
	var dot_rows: Array = ProceduralPageComposer.GLYPH_5X7["."] as Array

	if not ApocryphaPageRenderer.has_glyph("~") or not ApocryphaPageRenderer.has_glyph("^"):
		printerr("  Glifos '~' e '^' devem existir em ApocryphaPageRenderer.")
		ok = false
	if (ApocryphaPageRenderer.EXTRA_GLYPHS_5X7.get("~", dot_rows) as Array) == dot_rows:
		printerr("  Glifo '~' não pode ser igual ao fallback '.'.")
		ok = false
	if (ApocryphaPageRenderer.EXTRA_GLYPHS_5X7.get("^", dot_rows) as Array) == dot_rows:
		printerr("  Glifo '^' não pode ser igual ao fallback '.'.")
		ok = false

	var books: Array[Dictionary] = ApocryphaCatalog.get_all_books()
	if books.size() != 16:
		printerr("  Esperado 16 livros no ApocryphaCatalog, obtido %d." % books.size())
		ok = false

	var missing: Dictionary = {}
	for book: Dictionary in books:
		var fields: Array[String] = [
			str(book.get("title", "")),
			str(book.get("subtitle", "")),
			str(book.get("series_label", "")),
		]
		for page_var: Variant in (book.get("pages", []) as Array):
			if not (page_var is Dictionary):
				continue
			var p: Dictionary = page_var as Dictionary
			fields.append(str(p.get("heading", "")))
			fields.append(str(p.get("body", "")))
			fields.append(str(p.get("footnote", "")))
		for raw_text: String in fields:
			var norm: String = ApocryphaPageRenderer.normalize_text_for_apocrypha(raw_text)
			for i: int in range(norm.length()):
				var ch: String = norm.substr(i, 1)
				if ch == " " or ch == "\n" or ch == "\r":
					continue
				if not ApocryphaPageRenderer.has_glyph(ch):
					missing[ch] = int(missing.get(ch, 0)) + 1

	if not missing.is_empty():
		printerr("  Caracteres sem glifo 5x7 nos 16 livros apócrifos: %s" % str(missing))
		ok = false

	return ok


func test_hd4000_budget_and_zero_orphans() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	scene.open_apocryphal_book_on_desk("apoc_dream_dissociation")
	scene.set_lectern_pulled(true, false, false)
	scene._on_desk_page_turn_requested(1)
	scene.set_scroll_zoom_level(0.4)
	for _i: int in range(10):
		scene._process(0.05)
	scene.set_scroll_zoom_level(0.0)
	scene._on_desk_page_turn_requested(1)
	scene.set_lectern_pulled(false, false, false)
	scene._close_desk_book_animated()

	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento de luz dinâmica violado: %d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Vazamento de nós órfãos no Lote 29C: antes=%d depois=%d." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
