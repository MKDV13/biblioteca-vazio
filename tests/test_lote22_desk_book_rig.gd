class_name TestLote22DeskBookRig
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_bug08_articulated_cover_never_penetrates_desk", "callable": Callable(self, "test_bug08_articulated_cover_never_penetrates_desk")},
		{"name": "test_bug17_sdf_shadow_horizontal_landing_and_opt13_mesh_cache", "callable": Callable(self, "test_bug17_sdf_shadow_horizontal_landing_and_opt13_mesh_cache")},
		{"name": "test_feat03_proportional_stacks_ribbon_and_feat04_turning_leaf", "callable": Callable(self, "test_feat03_proportional_stacks_ribbon_and_feat04_turning_leaf")},
		{"name": "test_bug16_postit_curve_alignment_and_no_tab_ratio_corruption", "callable": Callable(self, "test_bug16_postit_curve_alignment_and_no_tab_ratio_corruption")},
		{"name": "test_feat15_open_book_analytical_picking", "callable": Callable(self, "test_feat15_open_book_analytical_picking")},
		{"name": "test_feat16_recent_books_stack_opt11_opt14_and_compass_ring", "callable": Callable(self, "test_feat16_recent_books_stack_opt11_opt14_and_compass_ring")},
	]


func _collect_static_bodies(node: Node, out: Array[StaticBody3D]) -> void:
	if node is StaticBody3D:
		out.append(node as StaticBody3D)
	for child: Node in node.get_children():
		_collect_static_bodies(child, out)


func _compute_front_cover_max_local_y(rig: DeskBookRig) -> float:
	var book_root: Node3D = rig.get_node_or_null("DeskBookRoot") as Node3D
	var pivot: Node3D = rig.get_node_or_null("DeskBookRoot/FrontCoverPivot") as Node3D
	var cover: MeshInstance3D = rig.get_node_or_null("DeskBookRoot/FrontCoverPivot/FrontCover") as MeshInstance3D
	if book_root == null or pivot == null or cover == null or cover.mesh == null:
		return -INF
	var xf: Transform3D = book_root.transform * pivot.transform * cover.transform
	var max_y: float = -INF
	var arrays: Array = cover.mesh.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	for v: Vector3 in verts:
		var tv: Vector3 = xf * v
		if tv.y > max_y:
			max_y = tv.y
	return max_y


func test_bug08_articulated_cover_never_penetrates_desk() -> bool:
	var legacy_cover: ArrayMesh = ProceduralMeshBakery.build_open_book_cover_mesh(0.21, 0.28, 0.008, 0.024, 0.007)
	var back_spine: ArrayMesh = ProceduralMeshBakery.build_open_book_back_and_spine_mesh(0.21, 0.28, 0.005, 0.016, 0.007)
	var front_cover: ArrayMesh = ProceduralMeshBakery.build_open_book_front_cover_mesh(0.21, 0.28, 0.005, 0.007)

	if legacy_cover == null or back_spine == null or front_cover == null:
		printerr("  Meshes da capa articulada retornaram nulo.")
		return false
	if back_spine.get_aabb().position.y < -0.0005 or back_spine.get_aabb().position.x < -0.02:
		printerr("  back_and_spine deveria apoiar em y>=0 no lado direito/centro: %s" % str(back_spine.get_aabb()))
		return false
	var front_aabb: AABB = front_cover.get_aabb()
	if front_aabb.position.y < -0.0005 or absf(front_aabb.end.x) > 0.0005 or absf(front_aabb.position.x + 0.217) > 0.001:
		printerr("  front_cover deveria estender de -0.217 a 0.0 com y>=0: %s" % str(front_aabb))
		return false

	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig._ready()
	rig.set_open_static(12)

	var ok: bool = true
	var samples: Array[float] = [0.0, 0.25, 0.5, 0.75, 1.0]
	for t: float in samples:
		rig.set_cover_open_progress(t)
		var min_y: float = rig.get_front_cover_min_local_y()
		if min_y < -0.002:
			printerr("  [BUG-08] Capa frontal penetrou o tampo em t=%.2f: min_y=%.5f" % [t, min_y])
			ok = false
		if is_equal_approx(t, 0.5):
			var max_y: float = _compute_front_cover_max_local_y(rig)
			if max_y <= 0.20:
				printerr("  [BUG-08] Arco em t=0.5 não passou por cima do livro: max_y=%.4f" % max_y)
				ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_bug17_sdf_shadow_horizontal_landing_and_opt13_mesh_cache() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig.position = Vector3(0.04, 0.82, 0.05)
	rig.rotation = Vector3(0.0, deg_to_rad(-5.0), 0.0)
	rig._ready()

	var ok: bool = true
	var shadow: MeshInstance3D = rig.get_node_or_null("ContactShadow") as MeshInstance3D
	if shadow == null or not (shadow.material_override is ShaderMaterial):
		printerr("  [BUG-17] ContactShadow deveria usar ShaderMaterial SDF.")
		ok = false
	elif shadow.cast_shadow != GeometryInstance3D.SHADOW_CASTING_SETTING_OFF:
		printerr("  [BUG-17] ContactShadow deveria ter cast_shadow OFF.")
		ok = false
	else:
		var shadow_mat: ShaderMaterial = shadow.material_override as ShaderMaterial
		if shadow_mat.shader == null or not shadow_mat.shader.code.contains("sdf"):
			printerr("  [BUG-17] Shader de ContactShadow não é SDF.")
			ok = false

	# Orientação horizontal deitada (eixo local +X da espessura deve apontar para cima +Y)
	rig.set_book_dimensions(Vector3(0.06, 0.34, 0.24), 4)
	var closed_xf: Transform3D = rig.get_desk_closed_global_transform()
	if closed_xf.basis.x.normalized().dot(Vector3.UP) < 0.99:
		printerr("  [BUG-17] Livro fechado deveria estar deitado (basis.x -> +Y), obtido %s" % str(closed_xf.basis.x))
		ok = false
	if absf(closed_xf.basis.y.y) > 0.02 or absf(closed_xf.basis.z.y) > 0.02:
		printerr("  [BUG-17] Eixos Y/Z do livro fechado deveriam estar horizontais.")
		ok = false
	if closed_xf.origin.y <= rig.position.y + 0.01:
		printerr("  [BUG-17] Livro fechado afundado no tampo: y=%.4f vs mesa=%.4f" % [closed_xf.origin.y, rig.position.y])
		ok = false

	# Guard fora da SceneTree: métodos de animação não devem falhar
	rig.play_open_cover()
	rig.play_page_turn(1)
	rig.play_close_cover()
	rig.play_deposit_arc(closed_xf, 10, Callable())

	# OPT-13: chamadas repetidas com mesmos parâmetros não incrementam rebuild_count
	rig.set_book_dimensions(Vector3(0.105, 0.36, 0.28), 4)
	rig.set_page_count(10)
	rig.set_open_static(10)
	var count_baseline: int = rig.get_mesh_rebuild_count()
	rig.set_page_count(10)
	rig.set_open_static(10)
	rig.set_page_count(10)
	var count_after_repeat: int = rig.get_mesh_rebuild_count()
	if count_after_repeat != count_baseline:
		printerr("  [OPT-13] Rebuilds redundantes detectados: %d -> %d" % [count_baseline, count_after_repeat])
		ok = false

	rig.set_book_dimensions(Vector3(0.145, 0.39, 0.30), 4)
	if rig.get_mesh_rebuild_count() <= count_baseline:
		printerr("  [OPT-13] Mudar dimensões reais deveria atualizar a malha.")
		ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_feat03_proportional_stacks_ribbon_and_feat04_turning_leaf() -> bool:
	var leaf_mesh: ArrayMesh = ProceduralMeshBakery.build_turning_leaf_mesh(0.21, 0.28, 8)
	var leaf_tris: int = ProceduralMeshBakery.get_triangle_count(leaf_mesh)
	if leaf_mesh == null or leaf_tris < 16 or leaf_tris > 32:
		printerr("  [FEAT-04] TurningLeaf fora da faixa 16..32 tris: %d" % leaf_tris)
		return false
	var leaf_aabb: AABB = leaf_mesh.get_aabb()
	if absf(leaf_aabb.position.x) > 0.0005 or absf(leaf_aabb.end.x - 0.21) > 0.001:
		printerr("  [FEAT-04] TurningLeaf deveria ocupar x=[0, 0.21], obtido %s" % str(leaf_aabb))
		return false

	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig._ready()
	rig.set_open_static(40)

	var ok: bool = true
	rig.set_reading_progress(0, 100)
	var left_start: float = rig.get_left_pages_thickness()
	var right_start: float = rig.get_right_pages_thickness()
	var ribbon_start: Vector3 = rig.get_bookmark_ribbon_local_position()
	var ratio_start: float = left_start / (left_start + right_start)
	if absf(ratio_start - 0.18) > 0.015:
		printerr("  [FEAT-03] Progresso 0/100 esperado ~18%% à esquerda, obtido %.3f" % ratio_start)
		ok = false

	rig.set_reading_progress(99, 100)
	var left_end: float = rig.get_left_pages_thickness()
	var right_end: float = rig.get_right_pages_thickness()
	var ribbon_end: Vector3 = rig.get_bookmark_ribbon_local_position()
	var ratio_end: float = left_end / (left_end + right_end)
	if absf(ratio_end - 0.82) > 0.015:
		printerr("  [FEAT-03] Progresso 99/100 esperado ~82%% à esquerda, obtido %.3f" % ratio_end)
		ok = false
	if ribbon_start.distance_to(ribbon_end) < 0.05:
		printerr("  [FEAT-03] Fita marca-página deveria se mover entre início e fim: %s vs %s" % [str(ribbon_start), str(ribbon_end)])
		ok = false

	var leaf_node: MeshInstance3D = rig.get_node_or_null("DeskBookRoot/PageFlipPivot/TurningLeaf") as MeshInstance3D
	if leaf_node == null or not (leaf_node.mesh is ArrayMesh):
		printerr("  [FEAT-04] TurningLeaf deveria usar ArrayMesh procedural.")
		ok = false
	elif not (leaf_node.material_override is ShaderMaterial):
		printerr("  [FEAT-04] TurningLeaf deveria usar ShaderMaterial.")
		ok = false
	else:
		var leaf_mat: ShaderMaterial = leaf_node.material_override as ShaderMaterial
		if not leaf_mat.shader.code.contains("turn_progress") or not leaf_mat.shader.code.contains("arch_amplitude"):
			printerr("  [FEAT-04] Uniforms turn_progress/arch_amplitude ausentes no shader.")
			ok = false
		var tp_val: Variant = leaf_mat.get_shader_parameter("turn_progress")
		if not (tp_val is float):
			printerr("  [FEAT-04] Parametro turn_progress inválido.")
			ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_bug16_postit_curve_alignment_and_no_tab_ratio_corruption() -> bool:
	var arch_h: float = 0.010
	var page_w: float = 0.28
	var eps: float = 0.0005

	# Compara derivada analítica com diferenças finitas
	for u: float in [0.05, 0.20, 0.44, 0.65, 0.85, 0.98]:
		var analytic: float = ProceduralMeshBakery.sample_open_page_arch_slope(u, arch_h, page_w)
		var y_p: float = ProceduralMeshBakery.sample_open_page_arch_y(u + eps, arch_h)
		var y_m: float = ProceduralMeshBakery.sample_open_page_arch_y(u - eps, arch_h)
		var numeric: float = (y_p - y_m) / (2.0 * eps * page_w)
		if absf(analytic - numeric) > 0.008:
			printerr("  [BUG-16] Slope analítico divergente em u=%.2f: %.5f vs %.5f" % [u, analytic, numeric])
			return false

	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig._ready()
	rig.set_open_static(20)

	# Múltiplas left_tabs sem page_index para exercitar fallback min_ratio/max_ratio sem mutação in-place
	var projection: Dictionary = {
		"left_tabs": [
			{"id": "lt_a", "color": "yellow", "page_ratio": 0.20, "page_index": -1},
			{"id": "lt_b", "color": "pink", "page_ratio": 0.50, "page_index": -1},
			{"id": "lt_c", "color": "blue", "page_ratio": 0.80, "page_index": -1},
		],
		"right_tabs": [
			{"id": "rt_a", "color": "green", "page_ratio": 0.25, "page_index": 8},
		],
		"current_page_postits": [
			{"id": "n_0", "color": "yellow", "u": 0.12, "v": 0.5, "edge": "none"},
			{"id": "n_1", "color": "pink", "u": 0.90, "v": 0.4, "edge": "right"},
		],
	}
	rig.set_desk_postits(projection)

	var ok: bool = true
	var left_holder: Node3D = rig.get_node_or_null("DeskBookRoot/LeftPagesBlock/LeftPostitTabs") as Node3D
	if left_holder == null or left_holder.get_child_count() != 3:
		printerr("  [BUG-16] Esperadas 3 abas esquerdas.")
		ok = false
	else:
		var y_a: float = (left_holder.get_child(0) as Node3D).position.y
		var y_b: float = (left_holder.get_child(1) as Node3D).position.y
		var y_c: float = (left_holder.get_child(2) as Node3D).position.y
		if not (y_a < y_b and y_b < y_c):
			printerr("  [BUG-16] Mutação in-place corrompeu ordem das abas esquerdas: %.4f, %.4f, %.4f" % [y_a, y_b, y_c])
			ok = false

	var right_pages: Node3D = rig.get_node_or_null("DeskBookRoot/RightPagesBlock") as Node3D
	var note_0: MeshInstance3D = right_pages.get_node_or_null("PostitNote_00") as MeshInstance3D if right_pages != null else null
	var note_1: MeshInstance3D = right_pages.get_node_or_null("PostitNote_01") as MeshInstance3D if right_pages != null else null
	if note_0 == null or note_1 == null:
		printerr("  [BUG-16] PostitNotes não foram criadas.")
		ok = false
	else:
		var expected_slope_0: float = ProceduralMeshBakery.sample_open_page_arch_slope(0.12, arch_h, rig._book_page_width)
		var expected_rot_0: float = atan2(expected_slope_0, 1.0)
		if absf(note_0.rotation.z - expected_rot_0) > 0.002 or absf(note_0.rotation.z) < 0.01:
			printerr("  [BUG-16] PostitNote_00 rotação Z inesperada: %.4f vs %.4f" % [note_0.rotation.z, expected_rot_0])
			ok = false
		var page_surf_0: float = rig.get_right_pages_thickness() + ProceduralMeshBakery.sample_open_page_arch_y(0.12, arch_h)
		if note_0.position.y <= page_surf_0 + 0.002:
			printerr("  [BUG-16] PostitNote_00 sem folga de altura acima da página curvada.")
			ok = false
		# Nota na borda direita: u=0.90 + overhang 0.012
		var u_shifted: float = clampf(note_1.position.x / rig._book_page_width, 0.0, 1.0)
		var expected_slope_1: float = ProceduralMeshBakery.sample_open_page_arch_slope(u_shifted, arch_h, rig._book_page_width)
		var expected_rot_1: float = atan2(expected_slope_1, 1.0)
		if absf(note_1.rotation.z - expected_rot_1) > 0.002:
			printerr("  [BUG-16] PostitNote_01 não usou page_u pós-offset para inclinação.")
			ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_feat15_open_book_analytical_picking() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var rig: DeskBookRig = DeskBookRig.new()
	rig.set_material_factory(factory)
	rig.position = Vector3(0.15, 0.82, -0.08)
	rig.rotation = Vector3(0.0, deg_to_rad(18.0), 0.0)
	rig._ready()

	# Livro oculto deve dar miss
	rig.set_book_visible(false)
	var hidden_hit: Dictionary = rig.pick_open_book_world(Vector3(0.15, 2.0, -0.08), Vector3.DOWN)
	if bool(hidden_hit.get("hit", false)):
		printerr("  [FEAT-15] Livro oculto não deveria receber hit.")
		rig.free()
		factory.clear_cache()
		return false

	rig.set_open_static(20)
	rig.set_desk_postits({
		"current_page_index": 5,
		"total_pages": 20,
		"left_tabs": [],
		"right_tabs": [
			{"id": "anc_tab_9", "color": "blue", "page_index": 9, "page_ratio": 0.45},
		],
		"current_page_postits": [],
	})

	var ok: bool = true
	var down_dir: Vector3 = Vector3.DOWN
	var rig_xf: Transform3D = rig.transform

	var left_origin: Vector3 = rig_xf * Vector3(-0.14, 1.2, 0.0)
	var left_hit: Dictionary = rig.pick_open_book_world(left_origin, down_dir)
	if not bool(left_hit.get("hit", false)) or str(left_hit.get("zone", "")) != "left_page":
		printerr("  [FEAT-15] Esperado 'left_page', obtido %s" % str(left_hit))
		ok = false

	var center_origin: Vector3 = rig_xf * Vector3(0.0, 1.2, 0.0)
	var center_hit: Dictionary = rig.pick_open_book_world(center_origin, down_dir)
	if not bool(center_hit.get("hit", false)) or str(center_hit.get("zone", "")) != "center":
		printerr("  [FEAT-15] Esperado 'center', obtido %s" % str(center_hit))
		ok = false

	var right_origin: Vector3 = rig_xf * Vector3(0.14, 1.2, 0.0)
	var right_hit: Dictionary = rig.pick_open_book_world(right_origin, down_dir)
	if not bool(right_hit.get("hit", false)) or str(right_hit.get("zone", "")) != "right_page":
		printerr("  [FEAT-15] Esperado 'right_page', obtido %s" % str(right_hit))
		ok = false

	var tab_entries: Array[Dictionary] = rig.get_postit_tab_pick_entries()
	if tab_entries.size() != 1:
		printerr("  [FEAT-15] Esperada 1 entrada de aba clicável.")
		ok = false
	else:
		var tab_center_local: Vector3 = tab_entries[0]["center"] as Vector3
		var tab_origin: Vector3 = rig_xf * (tab_center_local + Vector3(0.0, 0.8, 0.0))
		var tab_hit: Dictionary = rig.pick_open_book_world(tab_origin, down_dir)
		if (
			not bool(tab_hit.get("hit", false))
			or str(tab_hit.get("zone", "")) != "postit_tab"
			or int(tab_hit.get("page_index", -1)) != 9
			or str(tab_hit.get("anchor_id", "")) != "anc_tab_9"
			or str(tab_hit.get("side", "")) != "right"
		):
			printerr("  [FEAT-15] Hit em aba de post-it divergente: %s" % str(tab_hit))
			ok = false

	var miss_origin: Vector3 = rig_xf * Vector3(1.5, 1.2, 1.5)
	var miss_hit: Dictionary = rig.pick_open_book_world(miss_origin, down_dir)
	if bool(miss_hit.get("hit", false)):
		printerr("  [FEAT-15] Raio fora do livro deveria dar miss: %s" % str(miss_hit))
		ok = false

	rig.free()
	factory.clear_cache()
	return ok


func test_feat16_recent_books_stack_opt11_opt14_and_compass_ring() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var stack: DeskRecentBooksStack = DeskRecentBooksStack.new()
	stack.set_material_factory(factory)
	stack.position = Vector3(-0.62, 0.82, -0.04)
	stack._ready()

	var ok: bool = true
	var entries: Array[Dictionary] = [
		{"source_id": "rec_0", "title": "Base", "book_key": "k0", "page_count": 30, "dominant_color": "#6a3a2c"},
		{"source_id": "rec_1", "title": "Meio", "book_key": "k1", "page_count": 16, "dominant_color": "#2f4e6b"},
		{"source_id": "rec_2", "title": "Topo", "book_key": "k2", "page_count": 8, "dominant_color": "#3d5e42"},
		{"source_id": "rec_3", "title": "Extra 1", "book_key": "k3", "page_count": 4, "dominant_color": "#555555"},
		{"source_id": "rec_4", "title": "Extra 2", "book_key": "k4", "page_count": 4, "dominant_color": "#444444"},
	]
	stack.configure_recent_books(entries)
	if stack.get_book_count() != DeskRecentBooksStack.MAX_RECENT_BOOKS:
		printerr("  [FEAT-16] Pilha deveria limitar em 3 livros, obtido %d." % stack.get_book_count())
		ok = false

	var bodies: Array[StaticBody3D] = []
	_collect_static_bodies(stack, bodies)
	if not bodies.is_empty():
		printerr("  [FEAT-16] DeskRecentBooksStack não deve criar StaticBody3D.")
		ok = false

	var stack_shadow: MeshInstance3D = stack.get_node_or_null("StackContactShadow") as MeshInstance3D
	if stack_shadow == null or not (stack_shadow.material_override is ShaderMaterial):
		printerr("  [FEAT-16] StackContactShadow deveria usar ShaderMaterial SDF.")
		ok = false

	# Picking lateral individual em cada nível (base=0, meio=1, topo=2)
	for expected_idx: int in [0, 1, 2]:
		var center_world: Vector3 = stack.get_book_world_center(expected_idx)
		var side_origin: Vector3 = center_world + Vector3(0.8, 0.0, 0.0)
		var hit: Dictionary = stack.pick_book_world(side_origin, Vector3.LEFT)
		if (
			not bool(hit.get("hit", false))
			or int(hit.get("index", -1)) != expected_idx
			or str(hit.get("source_id", "")) != ("rec_%d" % expected_idx)
		):
			printerr("  [FEAT-16] Picking falhou no nível %d: %s" % [expected_idx, str(hit)])
			ok = false

	stack.clear_stack()
	if stack.get_book_count() != 0:
		printerr("  [FEAT-16] clear_stack() não zerou a contagem.")
		ok = false

	# OPT-11: material GPU de poeira sem vertex COLOR e com uniforms Lissajous/turbulência
	var dust_mat: ShaderMaterial = factory.get_gpu_dust_multimesh_material()
	if dust_mat == null or dust_mat.shader == null:
		printerr("  [OPT-11] get_gpu_dust_multimesh_material retornou nulo.")
		ok = false
	else:
		var dcode: String = dust_mat.shader.code
		if dcode.contains("COLOR") or not dcode.contains("INSTANCE_CUSTOM") or not dcode.contains("turbulence_impulse") or not dcode.contains("flicker_multiplier"):
			printerr("  [OPT-11] Shader de poeira GPU inválido.")
			ok = false

	# OPT-14: get_wood_material('desk_wood') continua StandardMaterial3D + faux bounce herda mapas
	var desk_std: StandardMaterial3D = factory.get_wood_material("desk_wood", 32)
	var bounce_mat: ShaderMaterial = factory.get_faux_bounce_material(desk_std, Vector3(0.64, 0.84, -0.14), 0.16)
	if not (desk_std is StandardMaterial3D) or bounce_mat == null:
		printerr("  [OPT-14] Contrato de get_wood_material/get_faux_bounce_material violado.")
		ok = false
	else:
		if not bounce_mat.shader.code.contains("vec3(1.0, 0.59, 0.24)") or not bounce_mat.shader.code.contains("lamp_flicker"):
			printerr("  [OPT-14] Termo de rebatimento quente ausente no shader faux bounce.")
			ok = false
		if not bool(bounce_mat.get_shader_parameter("has_albedo_texture")):
			printerr("  [OPT-14] faux bounce não herdou albedo_texture de desk_wood.")
			ok = false

	# FEAT-09: anel de latão no piso (128..160 tris, y >= 0, sem NaN)
	var ring_mesh: ArrayMesh = ProceduralMeshBakery.build_floor_compass_ring_mesh(1.65, 1.71, 0.003, 48)
	var ring_tris: int = ProceduralMeshBakery.get_triangle_count(ring_mesh)
	if ring_mesh == null or ring_tris < 128 or ring_tris > 160:
		printerr("  [FEAT-09] build_floor_compass_ring_mesh fora da faixa 128..160 tris: %d" % ring_tris)
		ok = false
	elif ring_mesh.get_aabb().position.y < -0.0001:
		printerr("  [FEAT-09] Anel possui vértices abaixo de y=0: %s" % str(ring_mesh.get_aabb()))
		ok = false

	stack.free()
	factory.clear_cache()
	return ok
