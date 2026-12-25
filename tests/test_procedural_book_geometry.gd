class_name TestProceduralBookGeometry
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_closed_book_mesh_surfaces_arrays_budget_overhang_ao_and_winding", "callable": Callable(self, "test_closed_book_mesh_surfaces_arrays_budget_overhang_ao_and_winding")},
		{"name": "test_open_book_block_mesh_arch_uv_ao_and_budget", "callable": Callable(self, "test_open_book_block_mesh_arch_uv_ao_and_budget")},
		{"name": "test_open_book_cover_mesh_arrays_symmetry_budget_and_ao", "callable": Callable(self, "test_open_book_cover_mesh_arrays_symmetry_budget_and_ao")},
		{"name": "test_book_geometry_integrity_no_nan_normalized_normals_and_fallbacks", "callable": Callable(self, "test_book_geometry_integrity_no_nan_normalized_normals_and_fallbacks")},
		{"name": "test_book_pbr_materials_vertex_ao_mipmaps_anisotropic_and_normal_scale", "callable": Callable(self, "test_book_pbr_materials_vertex_ao_mipmaps_anisotropic_and_normal_scale")},
	]


func _validate_surface(mesh: ArrayMesh, surf_idx: int, label: String) -> Dictionary:
	if mesh == null or surf_idx < 0 or surf_idx >= mesh.get_surface_count():
		printerr("  [%s] Superfície %d ausente." % [label, surf_idx])
		return {"ok": false}

	var arrays: Array = mesh.surface_get_arrays(surf_idx)
	var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
	var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
	var tangents: Variant = arrays[Mesh.ARRAY_TANGENT]
	var uvs: Variant = arrays[Mesh.ARRAY_TEX_UV]
	var colors: Variant = arrays[Mesh.ARRAY_COLOR]
	var indices: Variant = arrays[Mesh.ARRAY_INDEX]

	if not (verts is PackedVector3Array) or (verts as PackedVector3Array).is_empty():
		printerr("  [%s] ARRAY_VERTEX ausente ou vazio." % label)
		return {"ok": false}
	var v_count: int = (verts as PackedVector3Array).size()
	if not (normals is PackedVector3Array) or (normals as PackedVector3Array).size() != v_count:
		printerr("  [%s] ARRAY_NORMAL ausente ou tamanho divergente." % label)
		return {"ok": false}
	if not (tangents is PackedFloat32Array) or (tangents as PackedFloat32Array).size() != v_count * 4:
		printerr("  [%s] ARRAY_TANGENT ausente ou tamanho divergente." % label)
		return {"ok": false}
	if not (uvs is PackedVector2Array) or (uvs as PackedVector2Array).size() != v_count:
		printerr("  [%s] ARRAY_TEX_UV ausente ou tamanho divergente." % label)
		return {"ok": false}
	if not (colors is PackedColorArray) or (colors as PackedColorArray).size() != v_count:
		printerr("  [%s] ARRAY_COLOR ausente ou tamanho divergente." % label)
		return {"ok": false}
	if not (indices is PackedInt32Array) or (indices as PackedInt32Array).is_empty():
		printerr("  [%s] ARRAY_INDEX ausente." % label)
		return {"ok": false}

	return {
		"ok": true,
		"verts": verts as PackedVector3Array,
		"normals": normals as PackedVector3Array,
		"tangents": tangents as PackedFloat32Array,
		"uvs": uvs as PackedVector2Array,
		"colors": colors as PackedColorArray,
		"indices": indices as PackedInt32Array,
	}


func _compute_verts_aabb(verts: PackedVector3Array) -> AABB:
	var min_v: Vector3 = verts[0]
	var max_v: Vector3 = verts[0]
	for v: Vector3 in verts:
		min_v.x = minf(min_v.x, v.x)
		min_v.y = minf(min_v.y, v.y)
		min_v.z = minf(min_v.z, v.z)
		max_v.x = maxf(max_v.x, v.x)
		max_v.y = maxf(max_v.y, v.y)
		max_v.z = maxf(max_v.z, v.z)
	return AABB(min_v, max_v - min_v)


func _texture_has_mipmaps(tex: Texture2D) -> bool:
	if tex == null:
		return false
	if tex.has_mipmaps():
		return true
	var img: Image = tex.get_image()
	return img != null and img.has_mipmaps()


func _check_surface_no_nan(info: Dictionary, label: String) -> bool:
	var verts: PackedVector3Array = info["verts"] as PackedVector3Array
	var normals: PackedVector3Array = info["normals"] as PackedVector3Array
	var tangents: PackedFloat32Array = info["tangents"] as PackedFloat32Array
	var uvs: PackedVector2Array = info["uvs"] as PackedVector2Array
	var colors: PackedColorArray = info["colors"] as PackedColorArray

	for i: int in range(verts.size()):
		var v: Vector3 = verts[i]
		var n: Vector3 = normals[i]
		var uv: Vector2 = uvs[i]
		var c: Color = colors[i]
		if is_nan(v.x) or is_nan(v.y) or is_nan(v.z) or is_inf(v.x) or is_inf(v.y) or is_inf(v.z):
			printerr("  [%s] Vértice NaN/Inf no índice %d." % [label, i])
			return false
		if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or is_inf(n.x) or is_inf(n.y) or is_inf(n.z):
			printerr("  [%s] Normal NaN/Inf no índice %d." % [label, i])
			return false
		if absf(n.length() - 1.0) > 0.05:
			printerr("  [%s] Normal não normalizada no índice %d: len=%.4f." % [label, i, n.length()])
			return false
		if is_nan(uv.x) or is_nan(uv.y) or is_inf(uv.x) or is_inf(uv.y):
			printerr("  [%s] UV NaN/Inf no índice %d." % [label, i])
			return false
		if is_nan(c.r) or is_nan(c.g) or is_nan(c.b) or is_nan(c.a):
			printerr("  [%s] Cor NaN no índice %d." % [label, i])
			return false

	for t_i: int in range(tangents.size()):
		var tv: float = tangents[t_i]
		if is_nan(tv) or is_inf(tv):
			printerr("  [%s] Tangente NaN/Inf no índice %d." % [label, t_i])
			return false

	return true


func test_closed_book_mesh_surfaces_arrays_budget_overhang_ao_and_winding() -> bool:
	var target_size: Vector3 = Vector3(0.045, 0.24, 0.17)
	var mesh_a: ArrayMesh = ProceduralMeshBakery.build_closed_book_mesh(target_size, 4, 701)
	var mesh_b: ArrayMesh = ProceduralMeshBakery.build_closed_book_mesh(target_size, 4, 701)

	if mesh_a == null or mesh_a.get_surface_count() != 2:
		printerr("  [closed_book] Esperado 2 superfícies, obtido %d." % (mesh_a.get_surface_count() if mesh_a != null else -1))
		return false

	var cover_info: Dictionary = _validate_surface(mesh_a, 0, "closed_cover")
	var pages_info: Dictionary = _validate_surface(mesh_a, 1, "closed_pages")
	var cover_info_b: Dictionary = _validate_surface(mesh_b, 0, "closed_cover_b")
	if not bool(cover_info["ok"]) or not bool(pages_info["ok"]) or not bool(cover_info_b["ok"]):
		return false

	# Determinismo
	if (cover_info["verts"] as PackedVector3Array) != (cover_info_b["verts"] as PackedVector3Array):
		printerr("  [closed_book] build_closed_book_mesh não foi determinístico.")
		return false

	# Orçamento <= 480 triângulos
	var tris: int = ProceduralMeshBakery.get_triangle_count(mesh_a)
	if tris <= 0 or tris > 480:
		printerr("  [closed_book] Orçamento de triângulos excedido (<= 480): %d." % tris)
		return false

	# AABB coerente com size e centrada
	var total_aabb: AABB = mesh_a.get_aabb()
	if absf(total_aabb.size.x - target_size.x) > 0.002 or absf(total_aabb.size.y - target_size.y) > 0.002 or absf(total_aabb.size.z - target_size.z) > 0.002:
		printerr("  [closed_book] AABB divergente de %s: obtido %s." % [str(target_size), str(total_aabb.size)])
		return false
	if total_aabb.get_center().length() > 0.002:
		printerr("  [closed_book] Livro não centrado na origem: center=%s." % str(total_aabb.get_center()))
		return false

	# Overhang real: capa (surf 0) maior que miolo (surf 1) em Y e projetando-se além em -Z
	var cover_aabb: AABB = _compute_verts_aabb(cover_info["verts"] as PackedVector3Array)
	var pages_aabb: AABB = _compute_verts_aabb(pages_info["verts"] as PackedVector3Array)
	if cover_aabb.size.y <= pages_aabb.size.y + 0.003:
		printerr("  [closed_book] Overhang vertical ausente: cover_h=%.4f vs pages_h=%.4f." % [cover_aabb.size.y, pages_aabb.size.y])
		return false
	if cover_aabb.position.z >= pages_aabb.position.z - 0.002:
		printerr("  [closed_book] Overhang frontal (-Z) ausente: cover_z=%.4f vs pages_z=%.4f." % [cover_aabb.position.z, pages_aabb.position.z])
		return false

	# Variação real de AO em ambas as superfícies
	for pair: Array in [["closed_cover", cover_info], ["closed_pages", pages_info]]:
		var cols: PackedColorArray = (pair[1] as Dictionary)["colors"] as PackedColorArray
		var min_ao: float = 1.0
		var max_ao: float = 0.0
		for c: Color in cols:
			min_ao = minf(min_ao, c.r)
			max_ao = maxf(max_ao, c.r)
		if min_ao >= 0.60 or max_ao <= 0.90:
			printerr("  [%s] AO insuficiente: min=%.3f max=%.3f." % [str(pair[0]), min_ao, max_ao])
			return false

	# Winding CW voltado para fora: lombada (+Z), capas laterais (±X) e corte frontal das páginas (-Z)
	var c_verts: PackedVector3Array = cover_info["verts"] as PackedVector3Array
	var c_norms: PackedVector3Array = cover_info["normals"] as PackedVector3Array
	var c_idxs: PackedInt32Array = cover_info["indices"] as PackedInt32Array
	var hx: float = target_size.x * 0.5
	var hy: float = target_size.y * 0.5
	var spine_checked: int = 0
	var spine_ok: int = 0
	var side_checked: int = 0
	var side_ok: int = 0

	for t_i: int in range(0, c_idxs.size(), 3):
		var i0: int = c_idxs[t_i]
		var i1: int = c_idxs[t_i + 1]
		var i2: int = c_idxs[t_i + 2]
		var v0: Vector3 = c_verts[i0]
		var v1: Vector3 = c_verts[i1]
		var v2: Vector3 = c_verts[i2]
		var centroid: Vector3 = (v0 + v1 + v2) / 3.0
		var face_n: Vector3 = (v2 - v0).cross(v1 - v0).normalized()
		var avg_vn: Vector3 = (c_norms[i0] + c_norms[i1] + c_norms[i2]).normalized()

		# Lombada voltada para +Z
		if centroid.z > pages_aabb.end.z + 0.001 and absf(centroid.y) < hy - 0.002 and absf(face_n.y) < 0.7:
			spine_checked += 1
			if face_n.z > 0.15 and avg_vn.z > 0.15:
				spine_ok += 1

		# Faces externas das capas em ±X
		if absf(centroid.x) > hx - 0.0005 and absf(face_n.x) > 0.9:
			side_checked += 1
			var sgn: float = 1.0 if centroid.x > 0.0 else -1.0
			if face_n.x * sgn > 0.9 and avg_vn.x * sgn > 0.9:
				side_ok += 1

	if spine_checked < 8 or spine_ok != spine_checked:
		printerr("  [closed_book] Lombada com winding/normal invertido (%d/%d ok)." % [spine_ok, spine_checked])
		return false
	if side_checked < 4 or side_ok != side_checked:
		printerr("  [closed_book] Capas laterais com winding/normal invertido (%d/%d ok)." % [side_ok, side_checked])
		return false

	# Corte frontal de páginas (-Z) apontando para -Z
	var p_verts: PackedVector3Array = pages_info["verts"] as PackedVector3Array
	var p_norms: PackedVector3Array = pages_info["normals"] as PackedVector3Array
	var p_idxs: PackedInt32Array = pages_info["indices"] as PackedInt32Array
	var fore_checked: int = 0
	var fore_ok: int = 0
	for t_i: int in range(0, p_idxs.size(), 3):
		var i0: int = p_idxs[t_i]
		var i1: int = p_idxs[t_i + 1]
		var i2: int = p_idxs[t_i + 2]
		var v0: Vector3 = p_verts[i0]
		var v1: Vector3 = p_verts[i1]
		var v2: Vector3 = p_verts[i2]
		var centroid: Vector3 = (v0 + v1 + v2) / 3.0
		var face_n: Vector3 = (v2 - v0).cross(v1 - v0).normalized()
		var avg_vn: Vector3 = (p_norms[i0] + p_norms[i1] + p_norms[i2]).normalized()
		if centroid.z < pages_aabb.position.z + 0.005 and absf(face_n.y) < 0.5 and absf(face_n.x) < 0.8:
			fore_checked += 1
			if face_n.z < -0.5 and avg_vn.z < -0.5:
				fore_ok += 1

	if fore_checked < 4 or fore_ok != fore_checked:
		printerr("  [closed_book] Corte frontal (-Z) das páginas com winding invertido (%d/%d ok)." % [fore_ok, fore_checked])
		return false

	return true


func test_open_book_block_mesh_arch_uv_ao_and_budget() -> bool:
	var arch_h: float = 0.010
	if not is_equal_approx(ProceduralMeshBakery.sample_open_page_arch_y(0.0, arch_h), 0.0):
		printerr("  [open_arch] u=0.0 deveria retornar exatamente 0.0.")
		return false

	var peak_y: float = 0.0
	var peak_u: float = 0.0
	for k: int in range(41):
		var u: float = float(k) / 40.0
		var y_val: float = ProceduralMeshBakery.sample_open_page_arch_y(u, arch_h)
		if y_val > peak_y:
			peak_y = y_val
			peak_u = u
	var edge_y: float = ProceduralMeshBakery.sample_open_page_arch_y(1.0, arch_h)
	if peak_u < 0.35 or peak_u > 0.55 or absf(peak_y - arch_h) > 0.001:
		printerr("  [open_arch] Pico fora da faixa esperada: peak_u=%.3f peak_y=%.5f." % [peak_u, peak_y])
		return false
	if absf(edge_y - arch_h * 0.35) > 0.001:
		printerr("  [open_arch] Borda externa u=1.0 deveria acomodar em ~0.35*arch_height, obtido %.5f." % edge_y)
		return false

	var page_w: float = 0.21
	var page_d: float = 0.28
	var block_t: float = 0.022

	for is_right: bool in [true, false]:
		var side_lbl: String = "open_right" if is_right else "open_left"
		var mesh: ArrayMesh = ProceduralMeshBakery.build_open_book_block_mesh(page_w, page_d, block_t, is_right, arch_h, 8)
		if mesh == null or mesh.get_surface_count() != 2:
			printerr("  [%s] Esperado 2 superfícies." % side_lbl)
			return false

		var tris: int = ProceduralMeshBakery.get_triangle_count(mesh)
		if tris <= 0 or tris > 280:
			printerr("  [%s] Orçamento de triângulos excedido (<= 280): %d." % [side_lbl, tris])
			return false

		var top_info: Dictionary = _validate_surface(mesh, 0, side_lbl + "_top")
		var edge_info: Dictionary = _validate_surface(mesh, 1, side_lbl + "_edges")
		if not bool(top_info["ok"]) or not bool(edge_info["ok"]):
			return false

		var aabb: AABB = mesh.get_aabb()
		if absf(aabb.position.y) > 0.0005:
			printerr("  [%s] Base inferior deveria ficar em y=0.0, obtido %.4f." % [side_lbl, aabb.position.y])
			return false
		if absf(aabb.size.z - page_d) > 0.001 or absf(aabb.get_center().z) > 0.001:
			printerr("  [%s] Profundidade/centro Z divergente: %s." % [side_lbl, str(aabb)])
			return false
		if is_right:
			if absf(aabb.position.x) > 0.0005 or absf(aabb.end.x - page_w) > 0.001:
				printerr("  [%s] Lado direito deveria ocupar x=[0, %.2f], obtido [%.4f, %.4f]." % [side_lbl, page_w, aabb.position.x, aabb.end.x])
				return false
		else:
			if absf(aabb.end.x) > 0.0005 or absf(aabb.position.x + page_w) > 0.001:
				printerr("  [%s] Lado esquerdo deveria ocupar x=[-%.2f, 0], obtido [%.4f, %.4f]." % [side_lbl, page_w, aabb.position.x, aabb.end.x])
				return false

		var t_verts: PackedVector3Array = top_info["verts"] as PackedVector3Array
		var t_norms: PackedVector3Array = top_info["normals"] as PackedVector3Array
		var t_uvs: PackedVector2Array = top_info["uvs"] as PackedVector2Array
		var t_cols: PackedColorArray = top_info["colors"] as PackedColorArray

		var gutter_max_ao: float = 0.0
		var body_min_ao: float = 1.0
		var gutter_count: int = 0
		var body_count: int = 0

		for i: int in range(t_verts.size()):
			var v: Vector3 = t_verts[i]
			var u_gutter: float = absf(v.x) / page_w
			var expected_y: float = block_t + ProceduralMeshBakery.sample_open_page_arch_y(u_gutter, arch_h)
			if absf(v.y - expected_y) > 0.0005:
				printerr("  [%s] Vértice do topo fora da curva do arco em u=%.2f: y=%.5f vs %.5f." % [side_lbl, u_gutter, v.y, expected_y])
				return false
			if t_norms[i].y < 0.85:
				printerr("  [%s] Normal do topo não aponta para cima: %s." % [side_lbl, str(t_norms[i])])
				return false
			var uv: Vector2 = t_uvs[i]
			if uv.x < -0.001 or uv.x > 1.001 or uv.y < -0.001 or uv.y > 1.001:
				printerr("  [%s] UV fora de [0, 1]: %s." % [side_lbl, str(uv)])
				return false
			if u_gutter < 0.02:
				gutter_count += 1
				gutter_max_ao = maxf(gutter_max_ao, t_cols[i].r)
			elif u_gutter > 0.40:
				body_count += 1
				body_min_ao = minf(body_min_ao, t_cols[i].r)

		if gutter_count == 0 or body_count == 0:
			printerr("  [%s] Amostras de gutter/corpo ausentes." % side_lbl)
			return false
		if gutter_max_ao >= 0.55 or body_min_ao <= 0.90:
			printerr("  [%s] AO no gutter/corpo fora da faixa: gutter=%.3f (<0.55), body=%.3f (>0.90)." % [side_lbl, gutter_max_ao, body_min_ao])
			return false

	return true


func test_open_book_cover_mesh_arrays_symmetry_budget_and_ao() -> bool:
	var cover: ArrayMesh = ProceduralMeshBakery.build_open_book_cover_mesh(0.21, 0.28, 0.008, 0.024, 0.007)
	if cover == null or cover.get_surface_count() != 1:
		printerr("  [open_cover] Esperado exatamente 1 superfície.")
		return false

	var info: Dictionary = _validate_surface(cover, 0, "open_cover")
	if not bool(info["ok"]):
		return false

	var tris: int = ProceduralMeshBakery.get_triangle_count(cover)
	if tris <= 0 or tris > 260:
		printerr("  [open_cover] Orçamento de triângulos excedido (<= 260): %d." % tris)
		return false

	var aabb: AABB = cover.get_aabb()
	if absf(aabb.position.y) > 0.0005:
		printerr("  [open_cover] Base deveria apoiar em y=0.0, obtido %.4f." % aabb.position.y)
		return false
	if absf(aabb.get_center().x) > 0.002 or absf(aabb.get_center().z) > 0.002:
		printerr("  [open_cover] Simetria em X/Z violada: center=%s." % str(aabb.get_center()))
		return false

	var verts: PackedVector3Array = info["verts"] as PackedVector3Array
	var cols: PackedColorArray = info["colors"] as PackedColorArray
	var spine_min_ao: float = 1.0
	var outer_max_ao: float = 0.0
	for i: int in range(verts.size()):
		if absf(verts[i].x) <= 0.015:
			spine_min_ao = minf(spine_min_ao, cols[i].r)
		elif absf(verts[i].x) >= 0.08:
			outer_max_ao = maxf(outer_max_ao, cols[i].r)

	if spine_min_ao >= 0.55 or outer_max_ao <= 0.90:
		printerr("  [open_cover] AO da lombada/capa insuficiente: spine=%.3f (<0.55), outer=%.3f (>0.90)." % [spine_min_ao, outer_max_ao])
		return false

	return true


func test_book_geometry_integrity_no_nan_normalized_normals_and_fallbacks() -> bool:
	var cases: Array[Dictionary] = [
		{"label": "closed_zero_ribs", "mesh": ProceduralMeshBakery.build_closed_book_mesh(Vector3(0.045, 0.24, 0.17), 0, 11), "surfs": 2, "cap": 480},
		{"label": "closed_neg_dims", "mesh": ProceduralMeshBakery.build_closed_book_mesh(Vector3(-1.0, 0.0, -0.5), 99, 22), "surfs": 2, "cap": 480},
		{"label": "open_block_neg", "mesh": ProceduralMeshBakery.build_open_book_block_mesh(-0.5, 0.0, -0.1, true, -2.0, 100), "surfs": 2, "cap": 280},
		{"label": "open_block_zero_arch", "mesh": ProceduralMeshBakery.build_open_book_block_mesh(0.20, 0.25, 0.02, false, 0.0, 1), "surfs": 2, "cap": 280},
		{"label": "open_cover_neg", "mesh": ProceduralMeshBakery.build_open_book_cover_mesh(-1.0, -1.0, 0.0, -0.1, -0.2), "surfs": 1, "cap": 260},
	]

	for entry: Dictionary in cases:
		var lbl: String = str(entry["label"])
		var m: ArrayMesh = entry["mesh"] as ArrayMesh
		var expected_surfs: int = int(entry["surfs"])
		var cap: int = int(entry["cap"])

		if m == null or m.get_surface_count() != expected_surfs:
			printerr("  [%s] Superfícies divergentes." % lbl)
			return false
		var tris: int = ProceduralMeshBakery.get_triangle_count(m)
		if tris <= 0 or tris > cap:
			printerr("  [%s] Orçamento excedido no fallback: %d > %d." % [lbl, tris, cap])
			return false
		for s_idx: int in range(expected_surfs):
			var info: Dictionary = _validate_surface(m, s_idx, "%s_s%d" % [lbl, s_idx])
			if not bool(info["ok"]) or not _check_surface_no_nan(info, "%s_s%d" % [lbl, s_idx]):
				return false

	return true


func test_book_pbr_materials_vertex_ao_mipmaps_anisotropic_and_normal_scale() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var mats_to_check: Array[Array] = [
		["page_edges", factory.get_paper_material("page_edges", 64)],
		["paper_page", factory.get_paper_material("paper_page", 64)],
	]

	# Garante cobertura dos 3 estilos de capa (leather, linen, matte_board)
	var seen_styles: Dictionary = {}
	for i: int in range(40):
		var key: String = "src_book_pbr_%02d" % i
		var variant: Dictionary = ProceduralMaterialFactory.resolve_book_cover_variant(key)
		var style: String = str(variant["style"])
		if not seen_styles.has(style):
			seen_styles[style] = true
			mats_to_check.append(["book_cover_" + style, factory.get_book_cover_material(key, 64)])
		if seen_styles.size() >= 3:
			break

	if seen_styles.size() < 3:
		printerr("  [book_pbr] Não foi possível amostrar os 3 estilos de capa.")
		return false

	# paper_page e open_page compartilham o mesmo preset de papel
	var open_page_mat: StandardMaterial3D = factory.get_paper_material("open_page", 64)
	if open_page_mat != (mats_to_check[1][1] as StandardMaterial3D):
		printerr("  [book_pbr] 'paper_page' e 'open_page' deveriam resolver para o mesmo material cacheado.")
		return false

	for pair: Array in mats_to_check:
		var lbl: String = str(pair[0])
		var mat: StandardMaterial3D = pair[1] as StandardMaterial3D
		if mat == null:
			printerr("  [%s] Material nulo." % lbl)
			return false
		if not mat.vertex_color_use_as_albedo or mat.vertex_color_is_srgb:
			printerr("  [%s] Deveria ter vertex_color_use_as_albedo = true e vertex_color_is_srgb = false." % lbl)
			return false
		if mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
			printerr("  [%s] Deveria usar TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC." % lbl)
			return false
		if not mat.normal_enabled or mat.normal_scale < 0.25 or mat.normal_scale > 0.541:
			printerr("  [%s] normal_scale fora de [0.25, 0.54]: %.4f." % [lbl, mat.normal_scale])
			return false
		for tex: Texture2D in [mat.albedo_texture, mat.roughness_texture, mat.normal_texture]:
			if not _texture_has_mipmaps(tex):
				printerr("  [%s] Textura PBR sem mipmaps ativos." % lbl)
				return false

	# Valida leitura real de estrias/cadernos em page_edges
	var edge_maps: Dictionary = ProceduralTextureBakery.bake_paper_maps("page_edges", 337, 64)
	var edge_albedo: Image = edge_maps["albedo"] as Image
	var edge_normal: Image = edge_maps["normal"] as Image
	var min_lum: float = 1.0
	var max_lum: float = 0.0
	var max_ny_dev: float = 0.0
	for y: int in range(64):
		for x: int in range(64):
			var c: Color = edge_albedo.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			min_lum = minf(min_lum, lum)
			max_lum = maxf(max_lum, lum)
			var n: Color = edge_normal.get_pixel(x, y)
			if n.b <= 0.5:
				printerr("  [page_edges] Normal com canal Z <= 0.5 em (%d,%d)." % [x, y])
				return false
			max_ny_dev = maxf(max_ny_dev, absf(n.g - 0.5))

	if max_lum - min_lum < 0.18 or max_ny_dev < 0.15:
		printerr("  [page_edges] Estrias/cadernos com contraste insuficiente (d_lum=%.3f, ny_dev=%.3f)." % [max_lum - min_lum, max_ny_dev])
		return false

	factory.clear_cache()
	return true