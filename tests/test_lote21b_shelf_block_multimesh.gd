class_name TestLote21bShelfBlockMultimesh
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_multimesh_structure_zero_book_bodies_and_label_lod", "callable": Callable(self, "test_multimesh_structure_zero_book_bodies_and_label_lod")},
		{"name": "test_bug09_surface_alignment_and_spine_faces_neg_z", "callable": Callable(self, "test_bug09_surface_alignment_and_spine_faces_neg_z")},
		{"name": "test_dominant_color_custom_data_and_shared_spine_atlas", "callable": Callable(self, "test_dominant_color_custom_data_and_shared_spine_atlas")},
		{"name": "test_analytical_picking_carried_fallen_and_search_highlight", "callable": Callable(self, "test_analytical_picking_carried_fallen_and_search_highlight")},
		{"name": "test_postit_tabs_sync_and_bug14_falling_and_sink_tweens", "callable": Callable(self, "test_postit_tabs_sync_and_bug14_falling_and_sink_tweens")},
		{"name": "test_stress_24_books_48_tabs_and_clean_teardown", "callable": Callable(self, "test_stress_24_books_48_tabs_and_clean_teardown")},
		{"name": "test_cascade_shared_spine_atlas_integrity", "callable": Callable(self, "test_cascade_shared_spine_atlas_integrity")},
	]


func _build_sample_projection(
	shelf_id: String,
	title: String,
	book_specs: Array[Dictionary]
) -> ShelfProjection:
	var items: Array[ShelfItem] = []
	for i: int in range(book_specs.size()):
		var spec: Dictionary = book_specs[i]
		var sid: String = str(spec.get("source_id", "src_%02d" % i))
		var b_title: String = str(spec.get("title", "Livro %02d" % i))
		var color_hex: String = str(spec.get("dominant_color", "#8b3a2e"))
		var row_name: String = str(spec.get("row", ""))
		var row_index: int = int(spec.get("row_index", -1))
		var src: SourceRecord = SourceRecord.new(
			sid,
			b_title,
			"pdf_doc",
			2026,
			"",
			"user://%s.pdf" % sid,
			2,
			"page",
			color_hex
		)
		var meta: Dictionary = {}
		if not row_name.is_empty():
			meta["shelf_row"] = row_name
			meta["shelf_row_index"] = row_index
		var anc: AnchorRecord = AnchorRecord.new(
			"anc_%s_1" % sid,
			sid,
			"page:1",
			b_title,
			"",
			"Nota de teste",
			["teste"],
			meta
		)
		items.append(ShelfItem.new(anc, src, sid, "page:1", b_title, src.get_spine_color()))
	return ShelfProjection.new(shelf_id, title, "source", shelf_id, items)


func _collect_static_bodies(node: Node, out: Array[StaticBody3D]) -> void:
	if node is StaticBody3D:
		out.append(node as StaticBody3D)
	for child: Node in node.get_children():
		_collect_static_bodies(child, out)


func _collect_row_labels(node: Node, out: Array[Label3D]) -> void:
	if node is Label3D and node.name.begins_with("RowLabel_"):
		out.append(node as Label3D)
	for child: Node in node.get_children():
		_collect_row_labels(child, out)


func test_multimesh_structure_zero_book_bodies_and_label_lod() -> bool:
	ShelfBlock.reset_shared_spine_label_atlas()
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var specs: Array[Dictionary] = [
		{"source_id": "s_a", "title": "Caderno A", "dominant_color": "#a8322d", "row": "Topo", "row_index": 0},
		{"source_id": "s_b", "title": "Caderno B", "dominant_color": "#2f5f8f", "row": "Meio", "row_index": 1},
		{"source_id": "s_c", "title": "Caderno C", "dominant_color": "#3d7a47", "row": "Base", "row_index": 2},
	]
	var proj: ShelfProjection = _build_sample_projection("shelf:struct", "Arquivo Central", specs)
	var shelf: ShelfBlock = ShelfBlock.new()
	shelf.configure(proj, factory, 3)

	var sample_tabs: Array[Dictionary] = [
		{"color": "yellow", "page_ratio": 0.25, "edge": "right"},
		{"color": "pink", "page_ratio": 0.75, "edge": "top"},
	]
	shelf.refresh_shelf_postit_tabs_batch({0: sample_tabs, 2: sample_tabs})

	var bodies: Array[StaticBody3D] = []
	_collect_static_bodies(shelf, bodies)
	var ok: bool = true

	if bodies.size() != 1 or bodies[0].name != "ShelfHitbox":
		printerr("  Esperado apenas 1 StaticBody3D ('ShelfHitbox'), encontrado %d." % bodies.size())
		ok = false
	else:
		var shape_node: CollisionShape3D = bodies[0].get_node_or_null("BoxShape") as CollisionShape3D
		if shape_node == null or not (shape_node.shape is BoxShape3D):
			printerr("  ShelfHitbox sem BoxShape válido.")
			ok = false
		else:
			var box: BoxShape3D = shape_node.shape as BoxShape3D
			var expected_depth: float = ShelfBlock.SHELF_DEPTH + ShelfBlock.HITBOX_FRONT_EXPAND
			if absf(box.size.z - expected_depth) > 0.001 or absf(shape_node.position.z - (-ShelfBlock.HITBOX_FRONT_EXPAND * 0.5)) > 0.001:
				printerr("  ShelfHitbox não expandiu +0.09 m para -Z: size.z=%.4f pos.z=%.4f." % [box.size.z, shape_node.position.z])
				ok = false

	var books_mm_inst: MultiMeshInstance3D = shelf.get_books_multimesh_instance()
	if books_mm_inst == null or books_mm_inst.multimesh == null:
		printerr("  BooksMultiMesh ausente.")
		ok = false
	else:
		var b_mm: MultiMesh = books_mm_inst.multimesh
		if b_mm.instance_count != 3 or b_mm.use_colors or not b_mm.use_custom_data:
			printerr("  Configuração inválida de BooksMultiMesh (count=%d use_colors=%s use_custom=%s)." % [b_mm.instance_count, str(b_mm.use_colors), str(b_mm.use_custom_data)])
			ok = false
		if books_mm_inst.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			printerr("  BooksMultiMesh deveria ter shadows OFF.")
			ok = false
		if books_mm_inst.extra_cull_margin < 2.5:
			printerr("  BooksMultiMesh extra_cull_margin deveria ser >= 2.5, obtido %.2f." % books_mm_inst.extra_cull_margin)
			ok = false
	if shelf.get_node_or_null("BooksRoot/HeroBook_00") != null:
		printerr("  Pool legado BooksRoot/HeroBook_00 não deveria existir.")
		ok = false

	var tabs_mm_inst: MultiMeshInstance3D = shelf.get_postit_tabs_multimesh_instance()
	if tabs_mm_inst == null or tabs_mm_inst.multimesh == null:
		printerr("  PostitTabsMultiMesh ausente.")
		ok = false
	else:
		var t_mm: MultiMesh = tabs_mm_inst.multimesh
		if not t_mm.use_colors or t_mm.instance_count != 4:
			printerr("  Configuração inválida de PostitTabsMultiMesh (count=%d use_colors=%s)." % [t_mm.instance_count, str(t_mm.use_colors)])
			ok = false
		if tabs_mm_inst.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
			printerr("  PostitTabsMultiMesh deveria ter shadows OFF.")
			ok = false

	var row_labels: Array[Label3D] = []
	_collect_row_labels(shelf, row_labels)
	if row_labels.size() != 3:
		printerr("  Esperado 3 RowLabels, encontrado %d." % row_labels.size())
		ok = false
	for lbl: Label3D in row_labels:
		if lbl.outline_size != 0:
			printerr("  [OPT-16] RowLabel outline_size esperado 0, obtido %d." % lbl.outline_size)
			ok = false
		if absf(lbl.visibility_range_end - 10.5) > 0.01 or absf(lbl.visibility_range_end_margin - 1.5) > 0.01:
			printerr("  [OPT-16] RowLabel visibility_range inesperado: end=%.2f margin=%.2f." % [lbl.visibility_range_end, lbl.visibility_range_end_margin])
			ok = false
		if lbl.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
			printerr("  [OPT-16] RowLabel fade_mode deveria ser DISABLED.")
			ok = false
		if not lbl.modulate.is_equal_approx(ShelfBlock.ROW_LABEL_COLOR_NORMAL):
			printerr("  RowLabel modulate inesperado: %s (esperado %s)." % [str(lbl.modulate), str(ShelfBlock.ROW_LABEL_COLOR_NORMAL)])
			ok = false

	var header: Label3D = shelf.get_node_or_null("HeaderLabel") as Label3D
	if header == null:
		printerr("  HeaderLabel ausente.")
		ok = false
	else:
		if absf(header.visibility_range_end - 19.0) > 0.01 or header.visibility_range_fade_mode != GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED:
			printerr("  [OPT-16] HeaderLabel visibility_range inesperado: end=%.2f." % header.visibility_range_end)
			ok = false
		if not header.text.begins_with("III · "):
			printerr("  HeaderLabel deveria iniciar com 'III · ', obtido: '%s'." % header.text)
			ok = false

	shelf.free()
	factory.clear_cache()
	ShelfBlock.reset_shared_spine_label_atlas()
	return ok


func test_bug09_surface_alignment_and_spine_faces_neg_z() -> bool:
	ShelfBlock.reset_shared_spine_label_atlas()
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var specs: Array[Dictionary] = [
		{"source_id": "lv_0", "title": "Nivel 0", "row": "R0", "row_index": 3},
		{"source_id": "lv_1", "title": "Nivel 1", "row": "R1", "row_index": 2},
		{"source_id": "lv_2", "title": "Nivel 2", "row": "R2", "row_index": 1},
		{"source_id": "lv_3", "title": "Nivel 3", "row": "R3", "row_index": 0},
	]
	var proj: ShelfProjection = _build_sample_projection("shelf:align", "Alinhamento", specs)
	var shelf: ShelfBlock = ShelfBlock.new()
	shelf.configure(proj, factory)

	var mm_inst: MultiMeshInstance3D = shelf.get_books_multimesh_instance()
	var mm: MultiMesh = mm_inst.multimesh
	var lod_mesh: ArrayMesh = mm.mesh as ArrayMesh
	var arrays: Array = lod_mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] as PackedColorArray
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array

	var ok: bool = true
	var seen_levels: Dictionary = {}
	for idx: int in range(shelf.get_book_count()):
		var level: int = shelf.get_book_level(idx)
		seen_levels[level] = true
		var expected_y: float = ProceduralMeshBakery.compute_shelf_level_surface_y(
			level,
			shelf.get_level_count(),
			shelf.get_shelf_height(),
			ShelfBlock.FRAME_THICKNESS
		)
		var xf: Transform3D = shelf.get_book_multimesh_transform(idx)
		var normal_basis: Basis = xf.basis.inverse().transposed()
		var min_y: float = INF
		var spine_top_y: float = -INF
		var spine_bot_y: float = INF
		var saw_spine: bool = false

		for v_idx: int in range(verts.size()):
			var tv: Vector3 = xf * verts[v_idx]
			min_y = minf(min_y, tv.y)
			if colors[v_idx].b > 0.5:
				saw_spine = true
				var tn: Vector3 = (normal_basis * norms[v_idx]).normalized()
				if tn.z >= -0.05:
					printerr("  Lombada do livro %d não está voltada para -Z (n.z=%.3f)." % [idx, tn.z])
					ok = false
					break
				if tv.z >= xf.origin.z:
					printerr("  Vértice da lombada do livro %d atrás do centro (tv.z=%.4f origin.z=%.4f)." % [idx, tv.z, xf.origin.z])
					ok = false
					break
				if absf(uvs[v_idx].y) < 0.01:
					spine_top_y = maxf(spine_top_y, tv.y)
				if absf(uvs[v_idx].y - 1.0) < 0.01:
					spine_bot_y = minf(spine_bot_y, tv.y)

		if not ok:
			break
		if absf(min_y - expected_y) > 0.001:
			printerr("  [BUG-09] Livro %d (level=%d) min_y=%.5f != surface_y=%.5f." % [idx, level, min_y, expected_y])
			ok = false
			break
		if not saw_spine or spine_top_y <= spine_bot_y:
			printerr("  Orientação vertical UV.y da lombada inválida no livro %d (top=%.4f bot=%.4f)." % [idx, spine_top_y, spine_bot_y])
			ok = false
			break

	if not seen_levels.has(0) or seen_levels.size() < 4:
		printerr("  Esperado cobrir níveis 0..3, obtido %s." % str(seen_levels.keys()))
		ok = false

	shelf.free()
	factory.clear_cache()
	ShelfBlock.reset_shared_spine_label_atlas()
	return ok


func test_dominant_color_custom_data_and_shared_spine_atlas() -> bool:
	ShelfBlock.reset_shared_spine_label_atlas()
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()

	var proj_a: ShelfProjection = _build_sample_projection("shelf:a", "Estante A", [
		{"source_id": "color_book", "title": "Livro Cor", "dominant_color": "#b82925"},
	])
	var proj_b: ShelfProjection = _build_sample_projection("shelf:b", "Estante B", [
		{"source_id": "color_book", "title": "Livro Cor", "dominant_color": "#2258a8"},
	])

	var shelf_a: ShelfBlock = ShelfBlock.new()
	shelf_a.configure(proj_a, factory)
	var uploads_after_a: int = shelf_a.get_spine_label_atlas().get_upload_count()

	var shelf_b: ShelfBlock = ShelfBlock.new()
	shelf_b.configure(proj_b, factory)

	var ok: bool = true
	if shelf_a.get_spine_label_atlas() != shelf_b.get_spine_label_atlas():
		printerr("  Duas estantes deveriam compartilhar a mesma instância de SpineLabelAtlas.")
		ok = false
	if uploads_after_a != 1:
		printerr("  Upload lazy inicial esperado == 1, obtido %d." % uploads_after_a)
		ok = false

	var custom_a: Color = shelf_a.get_book_custom_data(0)
	var custom_b: Color = shelf_b.get_book_custom_data(0)
	var tint_a: Vector3 = Vector3(fposmod(custom_a.r, 1.0), fposmod(custom_a.g, 1.0), fposmod(custom_a.b, 1.0))
	var tint_b: Vector3 = Vector3(fposmod(custom_b.r, 1.0), fposmod(custom_b.g, 1.0), fposmod(custom_b.b, 1.0))
	if tint_a.distance_to(tint_b) < 0.08:
		printerr("  dominant_color distinto não refletiu em INSTANCE_CUSTOM (a=%s b=%s)." % [str(tint_a), str(tint_b)])
		ok = false

	# Pasta-estante com 12 livros compartilhando dominant_color (vazio e "#8b3a2e")
	for shared_color: String in ["", "#8b3a2e"]:
		var folder_specs: Array[Dictionary] = []
		for i: int in range(12):
			folder_specs.append({
				"source_id": "folder_%s_%02d" % [shared_color.replace("#", "hex"), i],
				"title": "Volume %02d" % i,
				"dominant_color": shared_color,
			})
		var folder_proj: ShelfProjection = _build_sample_projection("shelf:folder", "Pasta", folder_specs)
		var folder_shelf: ShelfBlock = ShelfBlock.new()
		folder_shelf.configure(folder_proj, factory)

		var distinct_tints: Array[Vector3] = []
		var seen_styles: Dictionary = {}
		var lum_sum: float = 0.0
		for i: int in range(folder_shelf.get_book_count()):
			var cd: Color = folder_shelf.get_book_custom_data(i)
			seen_styles[int(floor(cd.b))] = true
			var t_vec: Vector3 = Vector3(fposmod(cd.r, 1.0), fposmod(cd.g, 1.0), fposmod(cd.b, 1.0))
			lum_sum += t_vec.x * 0.299 + t_vec.y * 0.587 + t_vec.z * 0.114
			var is_distinct: bool = true
			for prev: Vector3 in distinct_tints:
				if prev.distance_to(t_vec) < 0.06:
					is_distinct = false
					break
			if is_distinct:
				distinct_tints.append(t_vec)

		var mean_lum: float = lum_sum / float(maxi(folder_shelf.get_book_count(), 1))
		if distinct_tints.size() < 5:
			printerr("  Pasta-estante ('%s') com pouca variação de cores: %d tons distintos (esperado >= 5)." % [shared_color, distinct_tints.size()])
			ok = false
		if mean_lum < 0.20:
			printerr("  Pasta-estante ('%s') escura demais: luminância média=%.3f (esperado >= 0.20)." % [shared_color, mean_lum])
			ok = false
		if seen_styles.size() < 3:
			printerr("  Pasta-estante ('%s') não distribuiu os 3 estilos: %s." % [shared_color, str(seen_styles.keys())])
			ok = false

		folder_shelf.free()

	# Hover/busca/carried diretamente no BooksMultiMesh (preserva SpineLabelAtlas sem troca para HeroBook)
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree != null and tree.root != null:
		tree.root.add_child(shelf_a)
		if shelf_a.get_node_or_null("BooksRoot/HeroBook_00") != null:
			printerr("  Pool legado BooksRoot/HeroBook_00 não deveria existir no hover.")
			ok = false
		var tile_col: int = int(floor(custom_a.r))
		var tile_row: int = int(floor(custom_a.g))
		if absf(custom_a.a) >= 0.01:
			printerr("  custom_data.a em repouso deveria ser 0.0, obtido %.3f." % custom_a.a)
			ok = false

		shelf_a.set_book_highlighted(0, true)
		var hover_xf: Transform3D = shelf_a.get_book_multimesh_transform(0)
		if hover_xf.basis.get_scale().length() <= 0.1:
			printerr("  Livro 0 deveria permanecer visível no BooksMultiMesh durante hover (escala=%s)." % str(hover_xf.basis.get_scale()))
			ok = false
		var hover_cd: Color = shelf_a.get_book_custom_data(0)
		if int(floor(hover_cd.r)) != tile_col or int(floor(hover_cd.g)) != tile_row:
			printerr("  atlas_tile mudou no hover: (%d,%d) != (%d,%d)." % [int(floor(hover_cd.r)), int(floor(hover_cd.g)), tile_col, tile_row])
			ok = false
		if absf(hover_cd.a - 0.22) >= 0.01:
			printerr("  custom_data.a no hover deveria ser ~0.22 (obtido %.3f)." % hover_cd.a)
			ok = false

		shelf_a.apply_search_highlight({"color_book": true})
		var search_xf: Transform3D = shelf_a.get_book_multimesh_transform(0)
		var search_cd: Color = shelf_a.get_book_custom_data(0)
		if search_xf.basis.get_scale().length() <= 0.1:
			printerr("  Livro 0 deveria permanecer visível no BooksMultiMesh durante busca.")
			ok = false
		if int(floor(search_cd.r)) != tile_col or int(floor(search_cd.g)) != tile_row:
			printerr("  atlas_tile mudou durante busca.")
			ok = false
		if absf(search_cd.a - 1.0) >= 0.01:
			printerr("  custom_data.a em busca deveria ser ~1.0 (obtido %.3f)." % search_cd.a)
			ok = false

		shelf_a.apply_search_highlight({})
		var hover_again_cd: Color = shelf_a.get_book_custom_data(0)
		if absf(hover_again_cd.a - 0.22) >= 0.01:
			printerr("  custom_data.a deveria voltar a ~0.22 ao limpar busca mantendo hover (obtido %.3f)." % hover_again_cd.a)
			ok = false

		shelf_a.clear_book_highlights()
		var rest_cd: Color = shelf_a.get_book_custom_data(0)
		if shelf_a.get_book_multimesh_transform(0).basis.get_scale().length() <= 0.1 or absf(rest_cd.a) >= 0.01:
			printerr("  clear_book_highlights() não restaurou visibilidade e custom_data.a=0.0 (a=%.3f)." % rest_cd.a)
			ok = false

		shelf_a.set_book_carried(0, true)
		if shelf_a.get_book_multimesh_transform(0).basis.get_scale().length() > 0.0001:
			printerr("  Livro 0 carregado deveria ter escala zero no BooksMultiMesh.")
			ok = false
		shelf_a.set_book_carried(0, false)
		var restored_cd: Color = shelf_a.get_book_custom_data(0)
		if shelf_a.get_book_multimesh_transform(0).basis.get_scale().length() <= 0.1:
			printerr("  Livro 0 não foi restaurado no BooksMultiMesh após set_book_carried(false).")
			ok = false
		if int(floor(restored_cd.r)) != tile_col or int(floor(restored_cd.g)) != tile_row:
			printerr("  atlas_tile do livro 0 não foi preservado após set_book_carried(false).")
			ok = false

		tree.root.remove_child(shelf_a)

	shelf_a.free()
	shelf_b.free()
	factory.clear_cache()
	ShelfBlock.reset_shared_spine_label_atlas()
	return ok


func test_analytical_picking_carried_fallen_and_search_highlight() -> bool:
	ShelfBlock.reset_shared_spine_label_atlas()
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var proj: ShelfProjection = _build_sample_projection("shelf:pick", "Picking", [
		{"source_id": "pick_0", "title": "Primeiro", "dominant_color": "#a8322d"},
		{"source_id": "pick_1", "title": "Segundo", "dominant_color": "#2f5f8f"},
	])
	var shelf: ShelfBlock = ShelfBlock.new()
	shelf.configure(proj, factory)
	shelf.transform = Transform3D(Basis(Vector3.UP, deg_to_rad(25.0)), Vector3(3.0, 0.0, -4.0))
	shelf.refresh_book_postit_tabs(0, [
		{"color": "yellow", "page_ratio": 0.5, "edge": "right"},
	])

	var ok: bool = true
	var rest_pos_0: Vector3 = shelf.get_book_local_position(0)
	var tab_slots_0: Array[int] = shelf.get_book_postit_tab_slots(0)
	var rest_tab_z: float = shelf.get_postit_tab_transform(tab_slots_0[0]).origin.z

	var local_hit: Dictionary = shelf.pick_book_local(
		Vector3(rest_pos_0.x, rest_pos_0.y, rest_pos_0.z - 2.0),
		Vector3(0.0, 0.0, 1.0)
	)
	if not bool(local_hit.get("hit", false)) or int(local_hit.get("item_index", -1)) != 0:
		printerr("  pick_book_local falhou para livro 0: %s." % str(local_hit))
		ok = false

	var world_pos_0: Vector3 = shelf.get_book_world_position(0)
	var world_dir: Vector3 = shelf.transform.basis.z.normalized()
	var world_hit: Dictionary = shelf.pick_book_world(world_pos_0 - world_dir * 2.0, world_dir)
	if not bool(world_hit.get("hit", false)) or int(world_hit.get("item_index", -1)) != 0:
		printerr("  pick_book_world falhou para livro 0: %s." % str(world_hit))
		ok = false

	shelf.set_book_carried(0, true)
	var carried_hit: Dictionary = shelf.pick_book_local(
		Vector3(rest_pos_0.x, rest_pos_0.y, rest_pos_0.z - 2.0),
		Vector3(0.0, 0.0, 1.0)
	)
	if bool(carried_hit.get("hit", false)):
		printerr("  Picking não deveria acertar livro carregado (carried=true): %s." % str(carried_hit))
		ok = false
	shelf.set_book_carried(0, false)

	shelf.apply_search_highlight({"pick_0": true})
	var pushed_pos_0: Vector3 = shelf.get_book_local_position(0)
	var pushed_tab_z: float = shelf.get_postit_tab_transform(tab_slots_0[0]).origin.z
	if absf((rest_pos_0.z - pushed_pos_0.z) - ShelfBlock.BOOK_SEARCH_PULL_Z) > 0.001:
		printerr("  apply_search_highlight não deslocou livro -0.035 m (delta=%.4f)." % (rest_pos_0.z - pushed_pos_0.z))
		ok = false
	if absf((rest_tab_z - pushed_tab_z) - ShelfBlock.BOOK_SEARCH_PULL_Z) > 0.001:
		printerr("  apply_search_highlight não moveu aba junto com o livro (delta=%.4f)." % (rest_tab_z - pushed_tab_z))
		ok = false
	if absf(shelf.get_book_custom_data(0).a - 1.0) > 0.01 or absf(shelf.get_book_custom_data(1).a) > 0.01:
		printerr("  INSTANCE_CUSTOM.a de busca incorreto (0=%.2f 1=%.2f)." % [shelf.get_book_custom_data(0).a, shelf.get_book_custom_data(1).a])
		ok = false

	shelf.apply_search_highlight({})
	if absf(shelf.get_book_local_position(0).z - rest_pos_0.z) > 0.001 or absf(shelf.get_book_custom_data(0).a) > 0.01:
		printerr("  apply_search_highlight({}) não restaurou livro à posição de repouso.")
		ok = false

	shelf.drop_book(1)
	var fallen_world_pos: Vector3 = shelf.get_book_world_position(1)
	var fallen_hit: Dictionary = shelf.pick_fallen_book_world(
		fallen_world_pos - world_dir * 2.0,
		world_dir
	)
	if not bool(fallen_hit.get("hit", false)) or int(fallen_hit.get("item_index", -1)) != 1:
		printerr("  pick_fallen_book_world falhou para livro caído 1: %s." % str(fallen_hit))
		ok = false

	shelf.free()
	factory.clear_cache()
	ShelfBlock.reset_shared_spine_label_atlas()
	return ok


func test_postit_tabs_sync_and_bug14_falling_and_sink_tweens() -> bool:
	ShelfBlock.reset_shared_spine_label_atlas()
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var tree: SceneTree = Engine.get_main_loop() as SceneTree
	if tree == null or tree.root == null:
		printerr("  SceneTree.root indisponível.")
		return false

	var proj: ShelfProjection = _build_sample_projection("shelf:bug14", "Queda e Abas", [
		{"source_id": "b_tabs", "title": "Com Abas"},
		{"source_id": "b_fall", "title": "Vai Cair"},
	])
	var shelf: ShelfBlock = ShelfBlock.new()
	tree.root.add_child(shelf)
	shelf.configure(proj, factory)
	shelf.refresh_book_postit_tabs(0, [
		{"color": "blue", "page_ratio": 0.3, "edge": "right"},
		{"color": "green", "page_ratio": 0.7, "edge": "top"},
	])

	var ok: bool = true
	var tab_slots_0: Array[int] = shelf.get_book_postit_tab_slots(0)

	shelf.set_book_carried(0, true)
	if shelf.get_book_multimesh_transform(0).basis.get_scale().length() > 0.0001:
		printerr("  Livro carregado deveria ter escala zero no BooksMultiMesh.")
		ok = false
	for slot_idx: int in tab_slots_0:
		if shelf.get_postit_tab_transform(slot_idx).basis.get_scale().length() > 0.0001:
			printerr("  Aba %d do livro carregado ficou visível no PostitTabsMultiMesh." % slot_idx)
			ok = false

	shelf.set_book_carried(0, false)
	for slot_idx: int in tab_slots_0:
		if shelf.get_postit_tab_transform(slot_idx).basis.get_scale().length() < 0.1:
			printerr("  Aba %d não foi restaurada ao devolver o livro." % slot_idx)
			ok = false

	shelf.rise_to(0.0, 0.0)
	if not shelf.is_rising():
		printerr("  [BUG-23] is_rising() deveria ser true durante rise_to().")
		ok = false

	var dropped: bool = shelf.drop_book(1)
	var fall_tween: Tween = shelf.get_book_active_tween(1)
	if not dropped or not shelf.is_book_falling(1) or fall_tween == null or not fall_tween.is_valid():
		printerr("  [BUG-14] drop_book(1) não iniciou estado falling/tween válido.")
		ok = false
	else:
		if shelf.get_book_multimesh_transform(1).basis.get_scale().length() <= 0.1:
			printerr("  Livro 1 em queda deveria permanecer visível no BooksMultiMesh.")
			ok = false
		shelf.set_book_highlighted(1, true)
		if not shelf.is_book_falling(1) or not fall_tween.is_valid():
			printerr("  [BUG-14] Hover durante queda cancelou o tween de queda.")
			ok = false

	shelf.sink_and_free(0.0)
	if shelf.is_rising():
		printerr("  [BUG-23] sink_and_free() não limpou is_rising().")
		ok = false
	if fall_tween != null and fall_tween.is_valid():
		printerr("  [BUG-14] sink_and_free() não matou tween de livro em queda.")
		ok = false

	tree.root.remove_child(shelf)
	shelf.free()
	factory.clear_cache()
	ShelfBlock.reset_shared_spine_label_atlas()
	return ok


func test_stress_24_books_48_tabs_and_clean_teardown() -> bool:
	ShelfBlock.reset_shared_spine_label_atlas()
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var specs: Array[Dictionary] = []
	for i: int in range(24):
		var row_idx: int = i / 4
		specs.append({
			"source_id": "stress_%02d" % i,
			"title": "Volume %02d" % i,
			"dominant_color": "#%02x%02x%02x" % [(60 + i * 7) % 255, (90 + i * 5) % 255, (120 + i * 9) % 255],
			"row": "Fileira %d" % (row_idx + 1),
			"row_index": row_idx,
		})
	var proj: ShelfProjection = _build_sample_projection("shelf:stress", "Estresse", specs)
	var shelf: ShelfBlock = ShelfBlock.new()
	shelf.configure(proj, factory)

	var tabs_batch: Dictionary = {}
	for i: int in range(24):
		tabs_batch[i] = [
			{"color": "yellow", "page_ratio": 0.2, "edge": "right"},
			{"color": "pink", "page_ratio": 0.8, "edge": "top"},
		]
	shelf.refresh_shelf_postit_tabs_batch(tabs_batch)

	var ok: bool = true
	if shelf.get_books_multimesh_instance().multimesh.instance_count != 24:
		printerr("  Esperado 24 livros no MultiMesh, obtido %d." % shelf.get_books_multimesh_instance().multimesh.instance_count)
		ok = false
	if shelf.get_postit_tabs_multimesh_instance().multimesh.instance_count != 48:
		printerr("  Esperado 48 abas no MultiMesh, obtido %d." % shelf.get_postit_tabs_multimesh_instance().multimesh.instance_count)
		ok = false

	shelf.cancel_and_free_immediately()
	if not shelf.is_queued_for_deletion():
		printerr("  cancel_and_free_immediately() não marcou nó para remoção.")
		ok = false
	shelf.free()
	factory.clear_cache()
	ShelfBlock.reset_shared_spine_label_atlas()
	return ok


func test_cascade_shared_spine_atlas_integrity() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var atlas: SpineLabelAtlas = SpineLabelAtlas.new()
	var shelves: Array[ShelfBlock] = []
	var used_ids: Dictionary = {}
	var target_styles: Array[String] = [
		ProceduralTextureBakery.COVER_STYLE_LEATHER,
		ProceduralTextureBakery.COVER_STYLE_LINEN,
		ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
	]

	for s_idx: int in range(5):
		var specs: Array[Dictionary] = []
		for style_idx: int in range(target_styles.size()):
			var chosen_id: String = ""
			for n: int in range(500):
				var candidate: String = "cas_%d_%d_%03d" % [s_idx, style_idx, n]
				if not used_ids.has(candidate) and ShelfBlock._resolve_book_cover_style(candidate) == target_styles[style_idx]:
					used_ids[candidate] = true
					chosen_id = candidate
					break
			specs.append({
				"source_id": chosen_id,
				"title": "TOMO %d%d" % [s_idx + 1, style_idx + 1],
				"dominant_color": "#4f2419" if style_idx == 0 else "#2c4666",
			})
		var proj: ShelfProjection = _build_sample_projection("shelf:cas_%d" % s_idx, "Cascata %d" % s_idx, specs)
		var sh: ShelfBlock = ShelfBlock.new()
		sh.set_spine_label_atlas(atlas)
		sh.configure(proj, factory, s_idx + 1)
		shelves.append(sh)

	var ok: bool = true
	var atlas_tex: ImageTexture = atlas.get_atlas_texture()
	var atlas_img: Image = atlas.get_atlas_image()
	if atlas.get_upload_count() != 5:
		printerr("  Cascata de 5 estantes deveria gerar 5 uploads no atlas, obtido %d." % atlas.get_upload_count())
		ok = false
	if atlas_tex == null or not (atlas_tex.has_mipmaps() or atlas_img.has_mipmaps()):
		printerr("  Textura compartilhada do SpineLabelAtlas perdeu mipmaps após cascata.")
		ok = false

	# Verifica que todas as estantes apontam para a mesma textura e preservam pixels nos tiles da 1ª e 5ª estante.
	for check_shelf_idx: int in [0, 4]:
		var sh: ShelfBlock = shelves[check_shelf_idx]
		var mat: ShaderMaterial = sh.get_books_multimesh_instance().material_override as ShaderMaterial
		if mat == null or mat.get_shader_parameter("spine_atlas") != atlas_tex or not bool(mat.get_shader_parameter("has_spine_atlas")):
			printerr("  Estante %d perdeu referência válida para SpineLabelAtlas compartilhado." % check_shelf_idx)
			ok = false
			continue
		for book_idx: int in range(sh.get_book_count()):
			var cd: Color = sh.get_book_custom_data(book_idx)
			var col: int = int(floor(cd.r))
			var row: int = int(floor(cd.g))
			var style_idx: int = int(floor(cd.b))
			var ox: int = col * SpineLabelAtlas.TILE_WIDTH
			var oy: int = row * SpineLabelAtlas.TILE_HEIGHT
			var margin_px: Color = atlas_img.get_pixel(ox + 4, oy + 128)
			if margin_px.a >= 0.05:
				printerr("  Tile (%d,%d) da estante %d livro %d não manteve margem transparente (a=%.3f)." % [col, row, check_shelf_idx, book_idx, margin_px.a])
				ok = false
			elif style_idx == 1 or style_idx == 2:
				var fillet_px: Color = atlas_img.get_pixel(ox + 32, oy + 26)
				var saw_cream: bool = false
				for ty: int in range(40, 217):
					for tx: int in range(16, 49):
						var px: Color = atlas_img.get_pixel(ox + tx, oy + ty)
						if px.a > 0.35 and px.r > 0.75 and px.g > 0.70 and px.b > 0.62:
							saw_cream = true
							break
					if saw_cream:
						break
				if not saw_cream or fillet_px.a < 0.3:
					printerr("  Tile (%d,%d) linen/matte sem tinta creme ou filete após cascata (cream=%s fillet_a=%.2f)." % [col, row, str(saw_cream), fillet_px.a])
					ok = false
			else:
				var fillet_g: Color = atlas_img.get_pixel(ox + 32, oy + 26)
				var saw_gold: bool = false
				for ty: int in range(40, 217):
					for tx: int in range(16, 49):
						var px: Color = atlas_img.get_pixel(ox + tx, oy + ty)
						if px.a > 0.35 and px.r > 0.75 and px.g > 0.62 and px.b < 0.60:
							saw_gold = true
							break
					if saw_gold:
						break
				if not saw_gold or fillet_g.a < 0.5:
					printerr("  Tile (%d,%d) leather sem texto dourado ou filete após cascata (gold=%s fillet_a=%.2f)." % [col, row, str(saw_gold), fillet_g.a])
					ok = false

	for sh: ShelfBlock in shelves:
		sh.free()
	factory.clear_cache()
	atlas.clear()
	return ok
