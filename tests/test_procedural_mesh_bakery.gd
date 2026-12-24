class_name TestProceduralMeshBakery
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_desk_wood_mesh_arrays_aabb_budget_ao_and_determinism", "callable": Callable(self, "test_desk_wood_mesh_arrays_aabb_budget_ao_and_determinism")},
		{"name": "test_shelf_wood_mesh_3_and_6_boards_budget_and_ao", "callable": Callable(self, "test_shelf_wood_mesh_3_and_6_boards_budget_and_ao")},
		{"name": "test_lamp_metal_mesh_arrays_symmetry_budget_and_clamps", "callable": Callable(self, "test_lamp_metal_mesh_arrays_symmetry_budget_and_clamps")},
		{"name": "test_geometric_integrity_no_nan_normalized_normals_and_safe_fallbacks", "callable": Callable(self, "test_geometric_integrity_no_nan_normalized_normals_and_safe_fallbacks")},
		{"name": "test_material_factory_vertex_color_ao_integration", "callable": Callable(self, "test_material_factory_vertex_color_ao_integration")},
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