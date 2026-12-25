class_name TestProceduralMeshBakery
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_desk_wood_mesh_arrays_aabb_budget_ao_and_determinism", "callable": Callable(self, "test_desk_wood_mesh_arrays_aabb_budget_ao_and_determinism")},
		{"name": "test_shelf_wood_mesh_3_and_6_boards_budget_and_ao", "callable": Callable(self, "test_shelf_wood_mesh_3_and_6_boards_budget_and_ao")},
		{"name": "test_lamp_metal_mesh_arrays_symmetry_budget_and_clamps", "callable": Callable(self, "test_lamp_metal_mesh_arrays_symmetry_budget_and_clamps")},
		{"name": "test_geometric_integrity_no_nan_normalized_normals_and_safe_fallbacks", "callable": Callable(self, "test_geometric_integrity_no_nan_normalized_normals_and_safe_fallbacks")},
		{"name": "test_material_factory_vertex_color_ao_integration", "callable": Callable(self, "test_material_factory_vertex_color_ao_integration")},
		{"name": "test_lamp_shade_winding_outward_and_inward_normals", "callable": Callable(self, "test_lamp_shade_winding_outward_and_inward_normals")},
		{"name": "test_desk_top_flat_normals_uncontaminated_by_bevels", "callable": Callable(self, "test_desk_top_flat_normals_uncontaminated_by_bevels")},
		{"name": "test_noble_wood_mipmaps_anisotropic_and_no_fake_seams", "callable": Callable(self, "test_noble_wood_mipmaps_anisotropic_and_no_fake_seams")},
	]


func _validate_required_arrays(mesh: ArrayMesh, label: String) -> Dictionary:
	if mesh == null:
		printerr("  [%s] ArrayMesh nulo." % label)
		return {"ok": false}
	if mesh.get_surface_count() != 1:
		printerr("  [%s] Esperado 1 superfície, obtido %d." % [label, mesh.get_surface_count()])
		return {"ok": false}

	var arrays: Array = mesh.surface_get_arrays(0)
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
		printerr("  [%s] ARRAY_INDEX ausente (index() não aplicado)." % label)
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


func _check_ao_range(colors: PackedColorArray, max_min: float, min_max: float, label: String) -> bool:
	var min_ao: float = 1.0
	var max_ao: float = 0.0
	for col: Color in colors:
		min_ao = minf(min_ao, col.r)
		max_ao = maxf(max_ao, col.r)
	if min_ao >= max_min or max_ao <= min_max:
		printerr("  [%s] Variação de Vertex Color AO insuficiente: min=%.3f (esperado < %.2f), max=%.3f (esperado > %.2f)." % [label, min_ao, max_min, max_ao, min_max])
		return false
	return true


func _texture_has_mipmaps(tex: Texture2D) -> bool:
	if tex == null:
		return false
	if tex.has_mipmaps():
		return true
	var img: Image = tex.get_image()
	return img != null and img.has_mipmaps()


func test_desk_wood_mesh_arrays_aabb_budget_ao_and_determinism() -> bool:
	var top_size: Vector3 = Vector3(2.2, 0.08, 1.05)
	var leg_h: float = 0.74
	var mesh_a: ArrayMesh = ProceduralMeshBakery.build_desk_wood_mesh(top_size, leg_h, 0.075, 0.085, 6, 501)
	var mesh_b: ArrayMesh = ProceduralMeshBakery.build_desk_wood_mesh(top_size, leg_h, 0.075, 0.085, 6, 501)

	var info_a: Dictionary = _validate_required_arrays(mesh_a, "desk_a")
	var info_b: Dictionary = _validate_required_arrays(mesh_b, "desk_b")
	if not bool(info_a["ok"]) or not bool(info_b["ok"]):
		return false

	var tris: int = ProceduralMeshBakery.get_triangle_count(mesh_a)
	if tris <= 0 or tris > 2200:
		printerr("  [desk] Contagem de triângulos fora do orçamento (<= 2200): %d." % tris)
		return false

	var aabb: AABB = mesh_a.get_aabb()
	var expected_top_y: float = leg_h + top_size.y
	if absf(aabb.position.y) > 0.002 or absf(aabb.end.y - expected_top_y) > 0.002:
		printerr("  [desk] AABB Y divergente: pos.y=%.4f end.y=%.4f (esperado 0..%.4f)." % [aabb.position.y, aabb.end.y, expected_top_y])
		return false
	if absf(aabb.size.x - top_size.x) > 0.004 or absf(aabb.size.z - top_size.z) > 0.004:
		printerr("  [desk] AABB X/Z divergente: %s (esperado %.2f x %.2f)." % [str(aabb.size), top_size.x, top_size.z])
		return false
	if absf(aabb.get_center().x) > 0.002 or absf(aabb.get_center().z) > 0.002:
		printerr("  [desk] Mesa não centrada em X/Z: center=%s." % str(aabb.get_center()))
		return false

	if not _check_ao_range(info_a["colors"] as PackedColorArray, 0.65, 0.90, "desk"):
		return false

	if (info_a["verts"] as PackedVector3Array) != (info_b["verts"] as PackedVector3Array):
		printerr("  [desk] build_desk_wood_mesh não foi determinístico.")
		return false
	if (info_a["colors"] as PackedColorArray) != (info_b["colors"] as PackedColorArray):
		printerr("  [desk] Vertex Color AO não foi determinístico.")
		return false

	return true


func test_shelf_wood_mesh_3_and_6_boards_budget_and_ao() -> bool:
	var boards_3: PackedFloat32Array = PackedFloat32Array([0.65, 1.25, 1.85])
	var boards_6: PackedFloat32Array = PackedFloat32Array([0.45, 0.95, 1.45, 1.95, 2.45, 2.95])

	var mesh_3: ArrayMesh = ProceduralMeshBakery.build_shelf_wood_mesh(1.9, 2.4, 0.42, boards_3)
	var mesh_6: ArrayMesh = ProceduralMeshBakery.build_shelf_wood_mesh(1.9, 3.48, 0.42, boards_6)

	var info_3: Dictionary = _validate_required_arrays(mesh_3, "shelf_3")
	var info_6: Dictionary = _validate_required_arrays(mesh_6, "shelf_6")
	if not bool(info_3["ok"]) or not bool(info_6["ok"]):
		return false

	var tris_3: int = ProceduralMeshBakery.get_triangle_count(mesh_3)
	var tris_6: int = ProceduralMeshBakery.get_triangle_count(mesh_6)
	if tris_6 <= tris_3:
		printerr("  [shelf] 6 prateleiras (%d tris) deveria ter mais triângulos que 3 (%d tris)." % [tris_6, tris_3])
		return false
	if tris_6 > 2800:
		printerr("  [shelf] Contagem de triângulos excedeu orçamento (<= 2800): %d." % tris_6)
		return false

	var aabb_6: AABB = mesh_6.get_aabb()
	if absf(aabb_6.position.y) > 0.002 or absf(aabb_6.end.y - 3.48) > 0.004:
		printerr("  [shelf_6] AABB Y divergente: %.4f..%.4f." % [aabb_6.position.y, aabb_6.end.y])
		return false
	if absf(aabb_6.size.x - 1.9) > 0.004 or absf(aabb_6.size.z - 0.42) > 0.004:
		printerr("  [shelf_6] AABB X/Z divergente: %s." % str(aabb_6.size))
		return false

	if not _check_ao_range(info_6["colors"] as PackedColorArray, 0.62, 0.90, "shelf_6"):
		return false

	return true


func test_lamp_metal_mesh_arrays_symmetry_budget_and_clamps() -> bool:
	var lamp: ArrayMesh = ProceduralMeshBakery.build_lamp_metal_mesh(0.115, 0.036, 0.34, 0.145, 0.145, 0.065, 16)
	var info: Dictionary = _validate_required_arrays(lamp, "lamp")
	if not bool(info["ok"]):
		return false

	var tris: int = ProceduralMeshBakery.get_triangle_count(lamp)
	if tris <= 0 or tris > 1400:
		printerr("  [lamp] Contagem de triângulos fora do orçamento (<= 1400): %d." % tris)
		return false

	var aabb: AABB = lamp.get_aabb()
	if absf(aabb.position.y) > 0.002:
		printerr("  [lamp] Base não apoiada em y = 0.0: %.4f." % aabb.position.y)
		return false
	if absf(aabb.get_center().x) > 0.004 or absf(aabb.get_center().z) > 0.004:
		printerr("  [lamp] Simetria em X/Z violada: center=%s." % str(aabb.get_center()))
		return false
	if not _check_ao_range(info["colors"] as PackedColorArray, 0.65, 0.90, "lamp"):
		return false

	# Clamp seguro para radial_segments extremos
	var lamp_low: ArrayMesh = ProceduralMeshBakery.build_lamp_metal_mesh(0.115, 0.036, 0.34, 0.145, 0.145, 0.065, 2)
	var lamp_high: ArrayMesh = ProceduralMeshBakery.build_lamp_metal_mesh(0.115, 0.036, 0.34, 0.145, 0.145, 0.065, 99)
	if not bool(_validate_required_arrays(lamp_low, "lamp_low")["ok"]):
		return false
	if not bool(_validate_required_arrays(lamp_high, "lamp_high")["ok"]):
		return false
	if ProceduralMeshBakery.get_triangle_count(lamp_high) > 1400:
		printerr("  [lamp_high] Clamp de radial_segments não conteve orçamento de triângulos.")
		return false

	return true


func test_geometric_integrity_no_nan_normalized_normals_and_safe_fallbacks() -> bool:
	var meshes: Array[ArrayMesh] = [
		ProceduralMeshBakery.build_desk_wood_mesh(Vector3(-1.0, 0.0, -2.0), -0.5, -0.1, 0.0, 99, 7),
		ProceduralMeshBakery.build_shelf_wood_mesh(-2.0, 0.0, -1.0, PackedFloat32Array(), -0.1, 0.0, 0.0, 2.0),
		ProceduralMeshBakery.build_lamp_metal_mesh(-0.5, 0.0, -1.0, 0.0, -0.2, 5.0, -10),
	]

	for m_idx: int in range(meshes.size()):
		var info: Dictionary = _validate_required_arrays(meshes[m_idx], "fallback_%d" % m_idx)
		if not bool(info["ok"]):
			return false

		var verts: PackedVector3Array = info["verts"] as PackedVector3Array
		var normals: PackedVector3Array = info["normals"] as PackedVector3Array
		for i: int in range(verts.size()):
			var v: Vector3 = verts[i]
			var n: Vector3 = normals[i]
			if is_nan(v.x) or is_nan(v.y) or is_nan(v.z) or is_inf(v.x) or is_inf(v.y) or is_inf(v.z):
				printerr("  [fallback_%d] Vértice NaN/Inf encontrado." % m_idx)
				return false
			if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or is_inf(n.x) or is_inf(n.y) or is_inf(n.z):
				printerr("  [fallback_%d] Normal NaN/Inf encontrada." % m_idx)
				return false
			var n_len: float = n.length()
			if absf(n_len - 1.0) > 0.05:
				printerr("  [fallback_%d] Normal não normalizada (len=%.4f)." % [m_idx, n_len])
				return false

	return true


func test_material_factory_vertex_color_ao_integration() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var desk_mat: StandardMaterial3D = factory.get_wood_material("desk_wood", 32)
	var shelf_mat: StandardMaterial3D = factory.get_wood_material("shelf_wood", 32)
	var lamp_mat: StandardMaterial3D = factory.get_lamp_metal_material(32)
	var floor_mat: StandardMaterial3D = factory.get_wood_material("floor_wood", 32)

	for mat: StandardMaterial3D in [desk_mat, shelf_mat, lamp_mat]:
		if mat == null or not mat.vertex_color_use_as_albedo or mat.vertex_color_is_srgb or not mat.normal_enabled:
			printerr("  Material de malha procedural sem vertex_color_use_as_albedo linear ou normal_enabled.")
			return false

	if floor_mat == null or floor_mat.vertex_color_use_as_albedo:
		printerr("  floor_wood não deveria ativar vertex_color_use_as_albedo.")
		return false

	factory.clear_cache()
	return true


func test_lamp_shade_winding_outward_and_inward_normals() -> bool:
	var base_h: float = 0.036
	var stem_h: float = 0.34
	var shade_h: float = 0.145
	var shade_bot_r: float = 0.145
	var shade_top_r: float = 0.065
	var rim_thick: float = clampf(shade_bot_r * 0.045, 0.004, 0.010)

	var lamp: ArrayMesh = ProceduralMeshBakery.build_lamp_metal_mesh(
		0.115, base_h, stem_h, shade_h, shade_bot_r, shade_top_r, 16
	)
	var info: Dictionary = _validate_required_arrays(lamp, "lamp_winding")
	if not bool(info["ok"]):
		return false

	var verts: PackedVector3Array = info["verts"] as PackedVector3Array
	var normals: PackedVector3Array = info["normals"] as PackedVector3Array
	var indices: PackedInt32Array = info["indices"] as PackedInt32Array

	var y_shade_bot: float = base_h + stem_h - shade_h * 0.18
	var y_shade_top: float = y_shade_bot + shade_h
	var band_min_y: float = y_shade_bot + 0.008
	var band_max_y: float = y_shade_top - 0.012

	var outer_total: int = 0
	var outer_ok: int = 0
	var inner_total: int = 0
	var inner_ok: int = 0

	for t_idx: int in range(0, indices.size(), 3):
		var i0: int = indices[t_idx]
		var i1: int = indices[t_idx + 1]
		var i2: int = indices[t_idx + 2]
		var v0: Vector3 = verts[i0]
		var v1: Vector3 = verts[i1]
		var v2: Vector3 = verts[i2]

		var centroid: Vector3 = (v0 + v1 + v2) / 3.0
		if centroid.y < band_min_y or centroid.y > band_max_y:
			continue

		var pos_xz: Vector2 = Vector2(centroid.x, centroid.z)
		var r_xz: float = pos_xz.length()
		if r_xz < 0.035:
			continue

		# Raio teórico médio entre parede externa e parede interna na altura do centroide
		var h_frac: float = clampf((centroid.y - y_shade_bot) / shade_h, 0.0, 1.0)
		var outer_r_at_y: float = lerpf(shade_bot_r, shade_top_r, h_frac)
		var mid_r_at_y: float = outer_r_at_y - rim_thick * 0.5

		# Normal geométrica pelo winding CW do Godot 4 + normal média dos vértices
		var face_n: Vector3 = (v2 - v0).cross(v1 - v0).normalized()
		var avg_v_n: Vector3 = (normals[i0] + normals[i1] + normals[i2]).normalized()
		var dir_xz: Vector2 = pos_xz / r_xz
		var face_dot: float = Vector2(face_n.x, face_n.z).dot(dir_xz)
		var vert_dot: float = Vector2(avg_v_n.x, avg_v_n.z).dot(dir_xz)

		if r_xz > mid_r_at_y:
			outer_total += 1
			if face_dot > 0.25 and vert_dot > 0.25:
				outer_ok += 1
		else:
			inner_total += 1
			if face_dot < -0.25 and vert_dot < -0.25:
				inner_ok += 1

	if outer_total < 32 or inner_total < 32:
		printerr("  [lamp_winding] Amostra insuficiente na cúpula (outer=%d, inner=%d)." % [outer_total, inner_total])
		return false
	if outer_ok != outer_total:
		printerr("  [lamp_winding] Parede externa da cúpula com winding/normal invertido (%d/%d ok)." % [outer_ok, outer_total])
		return false
	if inner_ok != inner_total:
		printerr("  [lamp_winding] Parede interna da cúpula com winding/normal invertido (%d/%d ok)." % [inner_ok, inner_total])
		return false

	return true


func test_desk_top_flat_normals_uncontaminated_by_bevels() -> bool:
	var top_size: Vector3 = Vector3(2.2, 0.08, 1.05)
	var leg_h: float = 0.74
	var expected_top_y: float = leg_h + top_size.y
	var mesh: ArrayMesh = ProceduralMeshBakery.build_desk_wood_mesh(top_size, leg_h, 0.075, 0.085, 6, 501)
	var info: Dictionary = _validate_required_arrays(mesh, "desk_flat")
	if not bool(info["ok"]):
		return false

	var verts: PackedVector3Array = info["verts"] as PackedVector3Array
	var normals: PackedVector3Array = info["normals"] as PackedVector3Array
	var indices: PackedInt32Array = info["indices"] as PackedInt32Array

	var flat_top_tris: int = 0
	var bevel_top_tris: int = 0

	for t_idx: int in range(0, indices.size(), 3):
		var i0: int = indices[t_idx]
		var i1: int = indices[t_idx + 1]
		var i2: int = indices[t_idx + 2]
		var v0: Vector3 = verts[i0]
		var v1: Vector3 = verts[i1]
		var v2: Vector3 = verts[i2]

		var on_top_0: bool = absf(v0.y - expected_top_y) < 0.0006
		var on_top_1: bool = absf(v1.y - expected_top_y) < 0.0006
		var on_top_2: bool = absf(v2.y - expected_top_y) < 0.0006

		if on_top_0 and on_top_1 and on_top_2:
			flat_top_tris += 1
			for vi: int in [i0, i1, i2]:
				if normals[vi].y <= 0.99:
					printerr("  [desk_flat] Normal do topo útil contaminada pelo chanfro: %s." % str(normals[vi]))
					return false
		elif on_top_0 or on_top_1 or on_top_2:
			bevel_top_tris += 1
			var avg_ny: float = (normals[i0].y + normals[i1].y + normals[i2].y) / 3.0
			if avg_ny < 0.45 or avg_ny > 0.90:
				printerr("  [desk_flat] Chanfro superior com normal fora da faixa esperada: avg_ny=%.3f." % avg_ny)
				return false

	if flat_top_tris < 12:
		printerr("  [desk_flat] Esperado >= 12 triângulos planos no topo de 6 tábuas, obtido %d." % flat_top_tris)
		return false
	if bevel_top_tris < 24:
		printerr("  [desk_flat] Esperado >= 24 triângulos de chanfro tocando o topo, obtido %d." % bevel_top_tris)
		return false

	return true


func test_noble_wood_mipmaps_anisotropic_and_no_fake_seams() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var desk_mat: StandardMaterial3D = factory.get_wood_material("desk_wood")
	var shelf_mat: StandardMaterial3D = factory.get_wood_material("shelf_wood")

	if desk_mat == null or shelf_mat == null:
		printerr("  [noble_wood] Materiais desk_wood/shelf_wood nulos.")
		return false

	if desk_mat.albedo_texture.get_width() != 512 or desk_mat.albedo_texture.get_height() != 512:
		printerr("  [noble_wood] desk_wood default deveria assar em 512x512, obtido %dx%d." % [desk_mat.albedo_texture.get_width(), desk_mat.albedo_texture.get_height()])
		return false
	if shelf_mat.albedo_texture.get_width() != 256 or shelf_mat.albedo_texture.get_height() != 256:
		printerr("  [noble_wood] shelf_wood default deveria manter 256x256, obtido %dx%d." % [shelf_mat.albedo_texture.get_width(), shelf_mat.albedo_texture.get_height()])
		return false

	for pair: Array in [["desk_wood", desk_mat], ["shelf_wood", shelf_mat]]:
		var label: String = str(pair[0])
		var mat: StandardMaterial3D = pair[1] as StandardMaterial3D
		if mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
			printerr("  [%s] Deveria usar TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC." % label)
			return false
		for tex: Texture2D in [mat.albedo_texture, mat.roughness_texture, mat.normal_texture]:
			if not _texture_has_mipmaps(tex):
				printerr("  [%s] Textura PBR sem mipmaps ativos." % label)
				return false

	# Verifica ausência de faixas escuras de fresta falsa 2D em desk_wood e leitura real de shelf_wood
	var test_size: int = 64
	var desk_maps: Dictionary = ProceduralTextureBakery.bake_wood_maps("desk_wood", 101, test_size)
	var desk_albedo: Image = desk_maps["albedo"] as Image
	var desk_rough: Image = desk_maps["roughness"] as Image

	var row_lums: PackedFloat32Array = PackedFloat32Array()
	row_lums.resize(test_size)
	var col_lums: PackedFloat32Array = PackedFloat32Array()
	col_lums.resize(test_size)
	var total_lum: float = 0.0
	var min_r: float = 1.0
	var max_r: float = 0.0

	for y: int in range(test_size):
		var row_sum: float = 0.0
		for x: int in range(test_size):
			var c: Color = desk_albedo.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			row_sum += lum
			col_lums[x] += lum
			total_lum += lum
			var rv: float = desk_rough.get_pixel(x, y).r
			min_r = minf(min_r, rv)
			max_r = maxf(max_r, rv)
		row_lums[y] = row_sum / float(test_size)

	var avg_lum: float = total_lum / float(test_size * test_size)
	for i: int in range(test_size):
		col_lums[i] /= float(test_size)
		if row_lums[i] < avg_lum * 0.55:
			printerr("  [desk_wood] Detectada faixa horizontal escura (possível junta falsa 2D) na linha %d: %.4f vs avg %.4f." % [i, row_lums[i], avg_lum])
			return false
		if col_lums[i] < avg_lum * 0.55:
			printerr("  [desk_wood] Detectada faixa vertical escura (possível junta falsa 2D) na coluna %d: %.4f vs avg %.4f." % [i, col_lums[i], avg_lum])
			return false
	if max_r - min_r < 0.25:
		printerr("  [desk_wood] Contraste de roughness entre corpo acetinado e micro-poros insuficiente: %.3f..%.3f." % [min_r, max_r])
		return false

	var shelf_maps: Dictionary = ProceduralTextureBakery.bake_wood_maps("shelf_wood", 131, test_size)
	var shelf_albedo: Image = shelf_maps["albedo"] as Image
	var shelf_rough: Image = shelf_maps["roughness"] as Image
	var shelf_lum_sum: float = 0.0
	var s_min_r: float = 1.0
	var s_max_r: float = 0.0
	for y: int in range(test_size):
		for x: int in range(test_size):
			var sc: Color = shelf_albedo.get_pixel(x, y)
			shelf_lum_sum += sc.r * 0.299 + sc.g * 0.587 + sc.b * 0.114
			var srv: float = shelf_rough.get_pixel(x, y).r
			s_min_r = minf(s_min_r, srv)
			s_max_r = maxf(s_max_r, srv)
	var shelf_avg_lum: float = shelf_lum_sum / float(test_size * test_size)
	if shelf_avg_lum < 0.08 or s_max_r - s_min_r < 0.15:
		printerr("  [shelf_wood] Leitura ou contraste insuficiente na penumbra (avg_lum=%.3f, rough=%.3f..%.3f)." % [shelf_avg_lum, s_min_r, s_max_r])
		return false

	factory.clear_cache()
	return true