class_name TestLote31aReaderImageModeAndDeskSwitch
extends RefCounted

const TMP_SETTINGS_PATH: String = "user://tmp_test_lote31a_settings.cfg"
const TMP_READING_PATH: String = "user://tmp_test_lote31a_reading.json"
const TMP_APOCRYPHA_PATH: String = "user://tmp_test_lote31a_apocrypha.json"

const NEW_I18N_KEYS: Array[String] = [
	"hud.desk_mode_text_button",
	"hud.desk_mode_image_button",
	"hud.desk_mode_to_image_tooltip",
	"hud.desk_mode_to_text_tooltip",
	"status.hint_mode_switch_image",
	"status.hint_mode_switch_text",
	"status.desk_mode_text_only",
]


class _StubPdfMediaLoader extends OnDemandMediaLoader:
	var calls: Array[Dictionary] = []

	func peek_cached(
		_source: SourceRecord,
		_locator: String,
		_prefer_image: bool = false,
		_allow_auto_image_fallback: bool = true,
		_max_side: int = SidecarRunner.DEFAULT_RENDER_MAX_SIDE
	) -> MediaLoadResult:
		return null

	func load_item(
		source: SourceRecord,
		locator: String,
		prefer_image: bool = false,
		_allow_auto_image_fallback: bool = true,
		_max_side: int = SidecarRunner.DEFAULT_RENDER_MAX_SIDE
	) -> MediaLoadResult:
		var src_path: String = source.path if source != null else ""
		calls.append({
			"path": src_path,
			"locator": locator,
			"prefer_image": prefer_image,
		})
		var is_pdf: bool = src_path.get_extension().to_lower() == "pdf" and locator.begins_with("page:")
		if is_pdf and prefer_image:
			var img: Image = Image.create(64, 96, false, Image.FORMAT_RGBA8)
			img.fill(Color(0.95, 0.92, 0.85, 1.0))
			for y: int in range(36, 56):
				for x: int in range(10, 54):
					img.set_pixel(x, y, Color(0.12, 0.10, 0.08, 1.0))
			return MediaLoadResult.success_image("%s#%s" % [src_path, locator], img)
		return MediaLoadResult.success_text("%s#%s" % [src_path, locator], "Texto sintetico para %s" % locator)


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_reader_image_mode_persists_across_navigation", "callable": Callable(self, "test_reader_image_mode_persists_across_navigation")},
		{"name": "test_compose_image_page_and_desk_book_rig_anisotropic_filter", "callable": Callable(self, "test_compose_image_page_and_desk_book_rig_anisotropic_filter")},
		{"name": "test_desk_mode_switch_mesh_picking_toggle_and_hud_sync", "callable": Callable(self, "test_desk_mode_switch_mesh_picking_toggle_and_hud_sync")},
		{"name": "test_i18n_parity_for_lote31a_keys_across_10_locales", "callable": Callable(self, "test_i18n_parity_for_lote31a_keys_across_10_locales")},
		{"name": "test_hd4000_budget_and_clean_teardown", "callable": Callable(self, "test_hd4000_budget_and_clean_teardown")},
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


func _load_json_dict(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var file: FileAccess = FileAccess.open(path, FileAccess.READ)
	if file == null:
		return {}
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK or not (parser.data is Dictionary):
		return {}
	return parser.data as Dictionary


func _contains_cyrillic(text: String) -> bool:
	for i: int in range(text.length()):
		var code: int = text.unicode_at(i)
		if code >= 0x0400 and code <= 0x04FF:
			return true
	return false


func _lum(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114


func _pixel_diff(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _count_dynamic_lights(node: Node) -> int:
	var count: int = 1 if (node is OmniLight3D or node is SpotLight3D or node is DirectionalLight3D) else 0
	for child: Node in node.get_children():
		count += _count_dynamic_lights(child)
	return count


func _validate_mesh(mesh: ArrayMesh, label: String, check_non_negative_y: bool) -> bool:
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
			if check_non_negative_y and v.y < -0.0005:
				printerr("  [%s] Vértice abaixo de y=0: %.5f" % [label, v.y])
				return false
			if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or absf(n.length() - 1.0) > 0.02:
				printerr("  [%s] Normal não unitária ou NaN: %s" % [label, str(n)])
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


func test_reader_image_mode_persists_across_navigation() -> bool:
	var pdf_src: SourceRecord = SourceRecord.new(
		"src_l31a_pdf",
		"Documento PDF L31A",
		"pdf_doc",
		2026,
		"2026-12-27",
		"user://fake_l31a_doc.pdf",
		3,
		"page",
		"#5A4B3C",
		"Fixture PDF para persistência de modo imagem."
	)
	var txt_src: SourceRecord = SourceRecord.new(
		"src_l31a_txt",
		"Nota Texto L31A",
		"text_file",
		2026,
		"2026-12-27",
		"user://fake_l31a_note.txt",
		1,
		"file",
		"#445566",
		"Fixture texto não-PDF."
	)

	var anchors: Array[AnchorRecord] = []
	var items: Array[ShelfItem] = []
	for p: int in range(1, 4):
		var anc: AnchorRecord = AnchorRecord.new(
			"anc_pdf_%d" % p,
			pdf_src.id,
			"page:%d" % p,
			"Página %d" % p,
			"",
			"Corpo %d" % p,
			["pdf"],
			{}
		)
		anchors.append(anc)
		items.append(ShelfItem.new(anc, pdf_src, pdf_src.id, anc.locator, anc.title, pdf_src.get_spine_color()))

	var txt_anc: AnchorRecord = AnchorRecord.new(
		"anc_txt_1",
		txt_src.id,
		"file:nota.txt",
		"Nota Solta",
		"",
		"Texto simples",
		["nota"],
		{}
	)
	anchors.append(txt_anc)
	items.append(ShelfItem.new(txt_anc, txt_src, txt_src.id, txt_anc.locator, txt_anc.title, txt_src.get_spine_color()))

	var snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "l31a_fixture", "2026-12-27T00:00:00Z", [pdf_src, txt_src], anchors)
	var proj: ShelfProjection = ShelfProjection.new("shelf_l31a", "Estante L31A", "source", pdf_src.id, items)

	var reader: BookReaderPanel = BookReaderPanel.new()
	var stub: _StubPdfMediaLoader = _StubPdfMediaLoader.new()
	reader._ready()
	reader.set_media_loader(stub)
	reader.open_projection(proj, snap, 0)

	var ok: bool = true
	if reader.is_prefer_image_mode() or reader.is_showing_pdf_image():
		printerr("  Leitor deveria iniciar em modo texto.")
		ok = false
	if not reader._pdf_mode_button.visible:
		printerr("  Botão alternar PDF texto/imagem deveria estar visível na página PDF.")
		ok = false

	# Ativa Modo Imagem
	reader._on_pdf_mode_toggled()
	if not reader.is_prefer_image_mode() or not reader.is_showing_pdf_image() or not reader._image_scroll.visible:
		printerr("  Ativar Modo Imagem falhou na página 1.")
		ok = false

	# Próxima página (idx 1)
	reader._on_next_pressed()
	if reader.get_current_item_index() != 1 or not reader.is_showing_pdf_image() or not reader._image_scroll.visible:
		printerr("  Modo imagem não persistiu ao avançar para página 2.")
		ok = false

	# Próxima página (idx 2)
	reader._on_next_pressed()
	if reader.get_current_item_index() != 2 or not reader.is_showing_pdf_image() or not reader._image_scroll.visible:
		printerr("  Modo imagem não persistiu ao avançar para página 3.")
		ok = false

	# Página anterior (idx 1)
	reader._on_prev_pressed()
	if reader.get_current_item_index() != 1 or not reader.is_showing_pdf_image() or not reader._image_scroll.visible:
		printerr("  Modo imagem não persistiu ao voltar para página 2.")
		ok = false

	# Clique no Sumário para idx 0
	var leaf0: TreeItem = reader._tree_leaf_by_index.get(0, null) as TreeItem
	if leaf0 == null:
		printerr("  TreeItem ausente para índice 0 no Sumário.")
		ok = false
	else:
		leaf0.select(0)
		reader._on_chapter_tree_item_selected()
		if reader.get_current_item_index() != 0 or not reader.is_showing_pdf_image():
			printerr("  Modo imagem não persistiu ao clicar na página 1 no Sumário.")
			ok = false

	# Item não-PDF (.txt, idx 3) deve cair para texto sem perder preferência _prefer_image_mode
	var leaf3: TreeItem = reader._tree_leaf_by_index.get(3, null) as TreeItem
	if leaf3 == null:
		printerr("  TreeItem ausente para índice 3 (.txt) no Sumário.")
		ok = false
	else:
		leaf3.select(0)
		reader._on_chapter_tree_item_selected()
		if reader.get_current_item_index() != 3 or reader.is_showing_pdf_image() or not reader._text_stage.visible:
			printerr("  Item .txt deveria cair para modo texto.")
			ok = false
		if not reader.is_prefer_image_mode():
			printerr("  Item .txt não deveria apagar a preferência _prefer_image_mode.")
			ok = false

	# Retornar para página PDF (idx 2) deve voltar automaticamente ao Modo Imagem
	var leaf2: TreeItem = reader._tree_leaf_by_index.get(2, null) as TreeItem
	if leaf2 != null:
		leaf2.select(0)
		reader._on_chapter_tree_item_selected()
		if reader.get_current_item_index() != 2 or not reader.is_showing_pdf_image() or not reader._image_scroll.visible:
			printerr("  Voltar ao PDF após item .txt deveria retomar automaticamente Modo Imagem.")
			ok = false

	# Desativar explicitamente volta a texto e permanece em texto ao navegar
	reader._on_pdf_mode_toggled()
	if reader.is_prefer_image_mode() or reader.is_showing_pdf_image():
		printerr("  Desativar Modo Imagem falhou.")
		ok = false
	reader._on_prev_pressed()
	if reader.is_showing_pdf_image():
		printerr("  Após voltar a texto, navegação não deveria reativar Modo Imagem.")
		ok = false

	reader.close_reader()
	reader._exit_tree()
	reader.free()
	return ok


func test_compose_image_page_and_desk_book_rig_anisotropic_filter() -> bool:
	var ok: bool = true
	var base_paper: Image = ProceduralPageComposer.build_paper_base_image(512, 512)
	var base_snapshot: PackedByteArray = base_paper.get_data()

	var src: Image = Image.create(240, 320, false, Image.FORMAT_RGBA8)
	src.fill(Color(1.0, 1.0, 1.0, 1.0))
	for y: int in range(130, 190):
		for x: int in range(30, 210):
			src.set_pixel(x, y, Color(0.05, 0.04, 0.03, 1.0))
	var src_snapshot: PackedByteArray = src.get_data()

	var composed_hi: Image = ProceduralPageComposer.compose_image_page(
		src,
		"",
		"1 / 4",
		"right",
		base_paper,
		ProceduralPageComposer.DEFAULT_PDF_IMAGE_PAGE_WIDTH,
		ProceduralPageComposer.DEFAULT_PDF_IMAGE_PAGE_HEIGHT
	)
	if composed_hi == null or composed_hi.get_width() != 512 or composed_hi.get_height() != 680:
		printerr("  Dimensão inesperada de compose_image_page hi-res: %s." % str(composed_hi.get_size() if composed_hi != null else Vector2i.ZERO))
		ok = false
	if composed_hi.get_format() != Image.FORMAT_RGBA8:
		printerr("  Formato esperado FORMAT_RGBA8.")
		ok = false
	if base_paper.get_data() != base_snapshot or src.get_data() != src_snapshot:
		printerr("  compose_image_page mutou base_paper ou source_image.")
		ok = false

	# Verifica contraste da faixa escura e preservação do tom papel creme no fundo branco
	var white_pt: Color = composed_hi.get_pixel(270, 160)
	var dark_pt: Color = composed_hi.get_pixel(270, 340)
	if white_pt.r >= 0.94 or not (white_pt.r > white_pt.g and white_pt.g > white_pt.b):
		printerr("  Fundo branco da imagem estourou ou perdeu tom quente: %s." % str(white_pt))
		ok = false
	if _lum(dark_pt) >= 0.25 or (_lum(white_pt) - _lum(dark_pt)) < 0.45:
		printerr("  Contraste insuficiente na faixa escura (dark=%.3f white=%.3f)." % [_lum(dark_pt), _lum(white_pt)])
		ok = false

	# Helper compose_pdf_image_page inclui numeração no rodapé
	var pdf_p_labeled: Image = ProceduralPageComposer.compose_pdf_image_page(src, 2, 10, "left", base_paper)
	var pdf_p_unlabeled: Image = ProceduralPageComposer.compose_pdf_image_page(src, 0, 0, "left", base_paper)
	if pdf_p_labeled == null or pdf_p_labeled.get_width() != 512 or pdf_p_labeled.get_height() != 680:
		printerr("  compose_pdf_image_page retornou dimensão inválida.")
		ok = false
	var footer_diff: int = 0
	for y: int in range(620, 665):
		for x: int in range(30, 180):
			if _pixel_diff(pdf_p_labeled.get_pixel(x, y), pdf_p_unlabeled.get_pixel(x, y)) > 0.04:
				footer_diff += 1
	if footer_diff < 12:
		printerr("  Numeração de rodapé ausente em compose_pdf_image_page (%d px)." % footer_diff)
		ok = false

	# Verifica filtragem anisotrópica + mipmaps + zero COMPRESS_S3TC no DeskBookRig
	var rig: DeskBookRig = DeskBookRig.new()
	rig._ready()
	rig.set_open_static(4)
	rig.set_live_page_images(pdf_p_labeled, composed_hi)
	for pair: Array in [
		["left", rig.get_left_live_page_material()],
		["right", rig.get_right_live_page_material()],
	]:
		var side_name: String = str(pair[0])
		var mat: StandardMaterial3D = pair[1] as StandardMaterial3D
		if mat == null or mat.albedo_texture == null:
			printerr("  Material vivo '%s' ou textura nula no DeskBookRig." % side_name)
			ok = false
			continue
		if mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
			printerr("  Material vivo '%s' sem TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC." % side_name)
			ok = false
		var tex_img: Image = mat.albedo_texture.get_image()
		if tex_img == null or not tex_img.has_mipmaps():
			printerr("  Textura viva '%s' sem mipmaps." % side_name)
			ok = false
		elif tex_img.get_format() == Image.FORMAT_DXT1 or tex_img.get_format() == Image.FORMAT_DXT5 or tex_img.get_format() == Image.FORMAT_DXT3:
			printerr("  Textura viva '%s' usou compressão proibida S3TC/DXT." % side_name)
			ok = false

	rig.free()
	return ok


func test_desk_mode_switch_mesh_picking_toggle_and_hud_sync() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	Localization.set_locale("pt_br")

	var ok: bool = true
	var switch_meshes: Dictionary = ProceduralMeshBakery.build_desk_mode_switch_mesh()
	var wood_mesh: ArrayMesh = switch_meshes.get("base_wood_mesh", null) as ArrayMesh
	var brass_mesh: ArrayMesh = switch_meshes.get("base_brass_mesh", null) as ArrayMesh
	var lever_mesh: ArrayMesh = switch_meshes.get("lever_mesh", null) as ArrayMesh
	if not _validate_mesh(wood_mesh, "switch_wood", true):
		ok = false
	if not _validate_mesh(brass_mesh, "switch_brass", true):
		ok = false
	if not _validate_mesh(lever_mesh, "switch_lever", true):
		ok = false
	var total_tris: int = (
		ProceduralMeshBakery.get_triangle_count(wood_mesh)
		+ ProceduralMeshBakery.get_triangle_count(brass_mesh)
		+ ProceduralMeshBakery.get_triangle_count(lever_mesh)
	)
	if total_tris <= 0 or total_tris > 600:
		printerr("  Orçamento de triângulos do interruptor fora do esperado: %d." % total_tris)
		ok = false

	var scene: LibraryVoidScene = _boot_scene_headless()
	if scene._desk_mode_switch_root == null or scene._desk_mode_switch_body == null or scene._desk_mode_switch_lever_pivot == null:
		printerr("  Nós do interruptor físico ausentes na mesa.")
		_dispose_scene_headless(scene)
		return false

	# Picking analítico acerta o centro do interruptor e erra longe dele
	var sw_pos: Vector3 = scene._desk_mode_switch_root.position
	if not scene._pick_mode_switch_world(sw_pos + Vector3(0.0, 0.03, 0.5), Vector3(0.0, 0.0, -1.0)):
		printerr("  _pick_mode_switch_world deveria atingir o interruptor.")
		ok = false
	if scene._pick_mode_switch_world(sw_pos + Vector3(0.5, 0.03, 0.5), Vector3(0.0, 0.0, -1.0)):
		printerr("  _pick_mode_switch_world não deveria atingir fora do interruptor.")
		ok = false

	# Estado inicial: modo texto
	if scene.get_desk_3d_page_mode() != LibraryVoidScene.DESK_3D_MODE_TEXT or scene.is_desk_3d_image_mode():
		printerr("  Modo inicial deveria ser 'text'.")
		ok = false
	if absf(scene.get_desk_mode_switch_lever_angle_rad() - LibraryVoidScene.DESK_MODE_SWITCH_TEXT_TILT_RAD) > 0.001:
		printerr("  Ângulo inicial da alavanca incorreto.")
		ok = false

	# Abre fixture de livro PDF na mesa e testa alternância + sincronia HUD
	var pdf_src: SourceRecord = SourceRecord.new(
		"src_l31a_desk_pdf",
		"Caderno PDF Mesa",
		"pdf_doc",
		2026,
		"2026-12-27",
		"user://inexistente_l31a_desk.pdf",
		2,
		"page",
		"#6A4E3B",
		"Fixture PDF de mesa."
	)
	var pdf_items: Array[ShelfItem] = []
	for p: int in range(1, 3):
		var anc: AnchorRecord = AnchorRecord.new("anc_dp_%d" % p, pdf_src.id, "page:%d" % p, "Folha %d" % p, "", "Texto %d" % p, ["pdf"], {})
		pdf_items.append(ShelfItem.new(anc, pdf_src, pdf_src.id, anc.locator, anc.title, pdf_src.get_spine_color()))
	var pdf_proj: ShelfProjection = ShelfProjection.new("shelf_dp", "Caderno PDF Mesa", "source", pdf_src.id, pdf_items)
	scene._carried_projection = pdf_proj
	scene._carried_item = pdf_items[0]
	scene._book_anim_state.begin_pickup(pdf_proj.shelf_id, pdf_src.id, 0, pdf_items.size())
	scene._book_anim_state.finish_pickup()
	scene._book_anim_state.begin_deposit()
	scene._book_anim_state.finish_deposit_and_open()
	scene._book_anim_state.finish_opening()
	scene._sync_desk_book_ui(false)

	if not scene.is_current_desk_book_image_capable():
		printerr("  Livro PDF aberto deveria reportar suporte a imagem.")
		ok = false
	if not scene._hud.is_desk_page_mode_button_visible() or scene._hud.get_desk_page_mode_button_text() != "3D: Texto":
		printerr("  Botão DeskHud deveria estar visível com '3D: Texto', obtido '%s'." % scene._hud.get_desk_page_mode_button_text())
		ok = false

	# Alterna para Modo Imagem via toggle_desk_3d_page_mode()
	scene.toggle_desk_3d_page_mode()
	if not scene.is_desk_3d_image_mode() or scene.get_desk_3d_page_mode() != LibraryVoidScene.DESK_3D_MODE_IMAGE:
		printerr("  toggle_desk_3d_page_mode() deveria ativar Modo Imagem.")
		ok = false
	if absf(scene.get_desk_mode_switch_lever_angle_rad() - LibraryVoidScene.DESK_MODE_SWITCH_IMAGE_TILT_RAD) > 0.001:
		printerr("  Alavanca não basculou para o ângulo de Modo Imagem.")
		ok = false
	if not scene._hud.is_desk_page_mode_image() or scene._hud.get_desk_page_mode_button_text() != "3D: Imagem":
		printerr("  DeskHud não sincronizou para '3D: Imagem'.")
		ok = false

	# Alterna de volta via botão do DeskHud
	scene._hud._desk_page_mode_button.pressed.emit()
	if scene.is_desk_3d_image_mode() or absf(scene.get_desk_mode_switch_lever_angle_rad() - LibraryVoidScene.DESK_MODE_SWITCH_TEXT_TILT_RAD) > 0.001:
		printerr("  Botão do DeskHud não retornou ao Modo Texto / ângulo original.")
		ok = false

	# Livro apócrifo: deve manter modo texto com botão oculto sem erro
	scene._cancel_book_interaction(false)
	if scene.open_apocryphal_book_on_desk("apoc_curio_menger"):
		if scene.is_current_desk_book_image_capable():
			printerr("  Livro apócrifo não deveria suportar modo imagem 3D.")
			ok = false
		scene.set_desk_3d_page_mode("image", false, false)
		if scene.is_desk_3d_image_mode():
			printerr("  Livro apócrifo deveria permanecer em modo texto ao tentar ativar imagem.")
			ok = false
		if scene._hud.is_desk_page_mode_button_visible():
			printerr("  Botão DeskHud deveria ficar oculto em livro apócrifo.")
			ok = false

	_dispose_scene_headless(scene)
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok


func test_i18n_parity_for_lote31a_keys_across_10_locales() -> bool:
	var locales: Array[String] = Localization.get_supported_locales()
	if locales.size() != 10:
		printerr("  Esperados 10 idiomas suportados, obtido %d." % locales.size())
		return false

	var base_dict: Dictionary = _load_json_dict(Localization.get_locale_file_path("pt_br"))
	if base_dict.is_empty():
		printerr("  pt_br.json vazio ou inválido.")
		return false

	var ok: bool = true
	for locale: String in locales:
		var dict: Dictionary = _load_json_dict(Localization.get_locale_file_path(locale))
		if dict.is_empty():
			printerr("  [%s] JSON vazio ou inválido." % locale)
			ok = false
			continue
		if dict.size() != base_dict.size():
			printerr("  [%s] Contagem de chaves divergente (%d vs %d)." % [locale, dict.size(), base_dict.size()])
			ok = false
		for key: String in NEW_I18N_KEYS:
			if not dict.has(key):
				printerr("  [%s] Chave nova ausente: '%s'." % [locale, key])
				ok = false
			elif str(dict[key]).strip_edges().is_empty():
				printerr("  [%s] Chave nova vazia: '%s'." % [locale, key])
				ok = false
			elif (locale == "ru" or locale == "uk") and not _contains_cyrillic(str(dict[key])):
				printerr("  [%s] Chave '%s' deveria conter cirílico: '%s'." % [locale, key, str(dict[key])])
				ok = false
	return ok


func test_hd4000_budget_and_clean_teardown() -> bool:
	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	Localization.set_locale("pt_br")

	var orphans_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = _boot_scene_headless()
	var ok: bool = true

	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento HD 4000 violado no boot: lights=%d." % _count_dynamic_lights(scene))
		ok = false
	if scene._desk_mode_switch_root != null and _count_dynamic_lights(scene._desk_mode_switch_root) != 0:
		printerr("  Interruptor físico não pode adicionar luz dinâmica.")
		ok = false

	scene.toggle_desk_3d_page_mode()
	scene.toggle_desk_3d_page_mode()
	if _count_dynamic_lights(scene) != 1:
		printerr("  Orçamento HD 4000 violado após alternar interruptor: lights=%d." % _count_dynamic_lights(scene))
		ok = false

	_dispose_scene_headless(scene)
	var orphans_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphans_after > orphans_before:
		printerr("  Nós órfãos detectados após teardown (antes=%d, depois=%d)." % [orphans_before, orphans_after])
		ok = false

	_remove_file(TMP_SETTINGS_PATH)
	_remove_file(TMP_READING_PATH)
	_remove_file(TMP_APOCRYPHA_PATH)
	return ok
