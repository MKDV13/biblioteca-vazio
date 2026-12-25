class_name TestProceduralOpticalFinish
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_lamp_light_cone_mesh_arrays_budget_normals_uv_and_fallback", "callable": Callable(self, "test_lamp_light_cone_mesh_arrays_budget_normals_uv_and_fallback")},
		{"name": "test_lamp_inner_glow_mesh_inward_normals_gradient_and_budget", "callable": Callable(self, "test_lamp_inner_glow_mesh_inward_normals_gradient_and_budget")},
		{"name": "test_contact_shadow_images_and_materials_shapes_alpha_fallback_and_cache", "callable": Callable(self, "test_contact_shadow_images_and_materials_shapes_alpha_fallback_and_cache")},
		{"name": "test_optical_materials_cone_shader_and_inner_glow_cache", "callable": Callable(self, "test_optical_materials_cone_shader_and_inner_glow_cache")},
		{"name": "test_book_cover_gold_fillets_determinism_roughness_contrast_and_prewarm", "callable": Callable(self, "test_book_cover_gold_fillets_determinism_roughness_contrast_and_prewarm")},
	]


func _validate_surface(mesh: ArrayMesh, label: String) -> Dictionary:
	if mesh == null or mesh.get_surface_count() != 1:
		printerr("  [%s] Esperado exatamente 1 superfície." % label)
		return {"ok": false}

	var arrays: Array = mesh.surface_get_arrays(0)
	var verts: Variant = arrays[Mesh.ARRAY_VERTEX]
	var normals: Variant = arrays[Mesh.ARRAY_NORMAL]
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
		"uvs": uvs as PackedVector2Array,
		"colors": colors as PackedColorArray,
		"indices": indices as PackedInt32Array,
	}


func _texture_has_mipmaps(tex: Texture2D) -> bool:
	if tex == null:
		return false
	if tex.has_mipmaps():
		return true
	var img: Image = tex.get_image()
	return img != null and img.has_mipmaps()


func _check_no_nan_and_normalized(info: Dictionary, label: String) -> bool:
	var verts: PackedVector3Array = info["verts"] as PackedVector3Array
	var normals: PackedVector3Array = info["normals"] as PackedVector3Array
	var uvs: PackedVector2Array = info["uvs"] as PackedVector2Array
	var colors: PackedColorArray = info["colors"] as PackedColorArray

	for i: int in range(verts.size()):
		var v: Vector3 = verts[i]
		var n: Vector3 = normals[i]
		var uv: Vector2 = uvs[i]
		var c: Color = colors[i]
		if is_nan(v.x) or is_nan(v.y) or is_nan(v.z) or is_inf(v.x) or is_inf(v.y) or is_inf(v.z):
			printerr("  [%s] Vértice NaN/Inf em %d." % [label, i])
			return false
		if is_nan(n.x) or is_nan(n.y) or is_nan(n.z) or is_inf(n.x) or is_inf(n.y) or is_inf(n.z):
			printerr("  [%s] Normal NaN/Inf em %d." % [label, i])
			return false
		if absf(n.length() - 1.0) > 0.05:
			printerr("  [%s] Normal não normalizada em %d: %.4f." % [label, i, n.length()])
			return false
		if is_nan(uv.x) or is_nan(uv.y) or is_inf(uv.x) or is_inf(uv.y):
			printerr("  [%s] UV NaN/Inf em %d." % [label, i])
			return false
		if is_nan(c.r) or is_nan(c.g) or is_nan(c.b) or is_nan(c.a):
			printerr("  [%s] Cor NaN em %d." % [label, i])
			return false
	return true


func test_lamp_light_cone_mesh_arrays_budget_normals_uv_and_fallback() -> bool:
	var height: float = 0.44
	var mesh: ArrayMesh = ProceduralMeshBakery.build_lamp_light_cone_mesh(0.145, 0.52, height, 24)
	var info: Dictionary = _validate_surface(mesh, "light_cone")
	if not bool(info["ok"]) or not _check_no_nan_and_normalized(info, "light_cone"):
		return false

	var tris: int = ProceduralMeshBakery.get_triangle_count(mesh)
	if tris <= 0 or tris > 96:
		printerr("  [light_cone] Orçamento excedido (<= 96): %d." % tris)
		return false

	var aabb: AABB = mesh.get_aabb()
	if absf(aabb.end.y) > 0.002 or absf(aabb.position.y + height) > 0.002:
		printerr("  [light_cone] AABB Y esperada [-%.2f, 0.0], obtida [%.4f, %.4f]." % [height, aabb.position.y, aabb.end.y])
		return false

	var verts: PackedVector3Array = info["verts"] as PackedVector3Array
	var normals: PackedVector3Array = info["normals"] as PackedVector3Array
	var uvs: PackedVector2Array = info["uvs"] as PackedVector2Array
	var saw_uv_top: bool = false
	var saw_uv_bot: bool = false

	for i: int in range(verts.size()):
		var v: Vector3 = verts[i]
		var n: Vector3 = normals[i]
		var uv: Vector2 = uvs[i]
		if uv.y < -0.001 or uv.y > 1.001:
			printerr("  [light_cone] UV.y fora de [0, 1]: %.3f." % uv.y)
			return false
		if uv.y <= 0.01:
			saw_uv_top = true
		if uv.y >= 0.99:
			saw_uv_bot = true

		var pos_xz: Vector2 = Vector2(v.x, v.z)
		if pos_xz.length() > 0.001:
			var rad_dot: float = Vector2(n.x, n.z).dot(pos_xz.normalized())
			if rad_dot <= 0.25:
				printerr("  [light_cone] Normal não aponta radialmente para fora: dot=%.3f." % rad_dot)
				return false

	if not saw_uv_top or not saw_uv_bot:
		printerr("  [light_cone] UV.y não cobriu extremidades 0.0 e 1.0.")
		return false

	# Fallback seguro para dimensões inválidas e radial_segments extremos
	var fallback_low: ArrayMesh = ProceduralMeshBakery.build_lamp_light_cone_mesh(-1.0, 0.0, -0.5, 2)
	var fallback_high: ArrayMesh = ProceduralMeshBakery.build_lamp_light_cone_mesh(0.145, 0.52, 0.44, 128)
	var fb_l: Dictionary = _validate_surface(fallback_low, "light_cone_low")
	var fb_h: Dictionary = _validate_surface(fallback_high, "light_cone_high")
	if not bool(fb_l["ok"]) or not bool(fb_h["ok"]):
		return false
	if not _check_no_nan_and_normalized(fb_l, "light_cone_low") or not _check_no_nan_and_normalized(fb_h, "light_cone_high"):
		return false
	if ProceduralMeshBakery.get_triangle_count(fallback_high) > 96:
		printerr("  [light_cone_high] Clamp de segmentos não respeitou <= 96 triângulos.")
		return false

	return true


func test_lamp_inner_glow_mesh_inward_normals_gradient_and_budget() -> bool:
	var height: float = 0.132
	var mesh: ArrayMesh = ProceduralMeshBakery.build_lamp_inner_glow_mesh(0.068, 0.148, height, 24)
	var info: Dictionary = _validate_surface(mesh, "inner_glow")
	if not bool(info["ok"]) or not _check_no_nan_and_normalized(info, "inner_glow"):
		return false

	var tris: int = ProceduralMeshBakery.get_triangle_count(mesh)
	if tris <= 0 or tris > 96:
		printerr("  [inner_glow] Orçamento excedido (<= 96): %d." % tris)
		return false

	var aabb: AABB = mesh.get_aabb()
	if absf(aabb.position.y) > 0.002 or absf(aabb.end.y - height) > 0.002:
		printerr("  [inner_glow] AABB Y esperada [0.0, %.3f], obtida [%.4f, %.4f]." % [height, aabb.position.y, aabb.end.y])
		return false

	var verts: PackedVector3Array = info["verts"] as PackedVector3Array
	var normals: PackedVector3Array = info["normals"] as PackedVector3Array
	var colors: PackedColorArray = info["colors"] as PackedColorArray

	var top_lum_sum: float = 0.0
	var top_count: int = 0
	var bot_lum_sum: float = 0.0
	var bot_count: int = 0

	for i: int in range(verts.size()):
		var v: Vector3 = verts[i]
		var n: Vector3 = normals[i]
		var c: Color = colors[i]
		var pos_xz: Vector2 = Vector2(v.x, v.z)
		if pos_xz.length() > 0.001:
			var rad_dot: float = Vector2(n.x, n.z).dot(pos_xz.normalized())
			if rad_dot >= -0.25:
				printerr("  [inner_glow] Normal não aponta para dentro: dot=%.3f." % rad_dot)
				return false

		var lum: float = (c.r + c.g + c.b) / 3.0
		if v.y > height * 0.8:
			top_lum_sum += lum
			top_count += 1
		elif v.y < height * 0.2:
			bot_lum_sum += lum
			bot_count += 1

	if top_count == 0 or bot_count == 0:
		printerr("  [inner_glow] Amostras de topo/base ausentes.")
		return false
	var avg_top: float = top_lum_sum / float(top_count)
	var avg_bot: float = bot_lum_sum / float(bot_count)
	if avg_top <= avg_bot + 0.30:
		printerr("  [inner_glow] Gradiente vertical insuficiente: topo=%.3f vs aro=%.3f." % [avg_top, avg_bot])
		return false

	# Fallback seguro para parâmetros inválidos
	var fb: ArrayMesh = ProceduralMeshBakery.build_lamp_inner_glow_mesh(-0.2, 0.0, -0.1, 99)
	var fb_info: Dictionary = _validate_surface(fb, "inner_glow_fb")
	if not bool(fb_info["ok"]) or not _check_no_nan_and_normalized(fb_info, "inner_glow_fb"):
		return false
	if ProceduralMeshBakery.get_triangle_count(fb) > 96:
		printerr("  [inner_glow_fb] Clamp de segmentos excedeu 96 triângulos.")
		return false

	return true


func test_contact_shadow_images_and_materials_shapes_alpha_fallback_and_cache() -> bool:
	var test_size: int = 64
	var radial_img: Image = ProceduralTextureBakery.bake_contact_shadow_image("radial", test_size)
	var rect_img: Image = ProceduralTextureBakery.bake_contact_shadow_image("rounded_rect", test_size)
	var fallback_img: Image = ProceduralTextureBakery.bake_contact_shadow_image("forma_desconhecida", test_size)
	var clamped_img: Image = ProceduralTextureBakery.bake_contact_shadow_image("radial", 4)

	if radial_img == null or rect_img == null or fallback_img == null or clamped_img == null:
		printerr("  [contact_shadow] Imagem nula retornada.")
		return false
	if radial_img.get_format() != Image.FORMAT_RGBA8 or rect_img.get_format() != Image.FORMAT_RGBA8:
		printerr("  [contact_shadow] Formato esperado FORMAT_RGBA8.")
		return false
	if radial_img.get_width() != test_size or clamped_img.get_width() != ProceduralTextureBakery.MIN_CONTACT_SHADOW_SIZE:
		printerr("  [contact_shadow] Dimensão ou clamp incorreto.")
		return false
	if radial_img.get_data() == rect_img.get_data():
		printerr("  [contact_shadow] 'radial' e 'rounded_rect' deveriam gerar imagens distintas.")
		return false
	if radial_img.get_data() != fallback_img.get_data():
		printerr("  [contact_shadow] Shape desconhecido deveria cair exatamente em 'radial'.")
		return false

	for pair: Array in [["radial", radial_img], ["rounded_rect", rect_img]]:
		var lbl: String = str(pair[0])
		var img: Image = pair[1] as Image
		var center_a: float = img.get_pixel(test_size / 2, test_size / 2).a
		if center_a <= 0.70:
			printerr("  [%s] Centro deveria ser opaco (> 0.70), obtido %.3f." % [lbl, center_a])
			return false
		var corners: Array[Vector2i] = [
			Vector2i(0, 0),
			Vector2i(test_size - 1, 0),
			Vector2i(0, test_size - 1),
			Vector2i(test_size - 1, test_size - 1),
		]
		for pt: Vector2i in corners:
			if img.get_pixel(pt.x, pt.y).a >= 0.05:
				printerr("  [%s] Canto (%d,%d) com alpha >= 0.05." % [lbl, pt.x, pt.y])
				return false

	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var m_rad_1: StandardMaterial3D = factory.get_contact_shadow_material("radial", 0.58, 64)
	var m_rad_2: StandardMaterial3D = factory.get_contact_shadow_material("invalid_shape", 0.58, 64)
	var m_rect: StandardMaterial3D = factory.get_contact_shadow_material("rounded_rect", 0.58, 64)
	var m_rad_light: StandardMaterial3D = factory.get_contact_shadow_material("radial", 0.35, 64)

	if m_rad_1 == null or m_rad_1 != m_rad_2:
		printerr("  [contact_shadow] Cache ou fallback de shape falhou.")
		return false
	if m_rad_1 == m_rect or m_rad_1 == m_rad_light:
		printerr("  [contact_shadow] Shapes ou opacidades distintas não deveriam colidir no cache.")
		return false

	for mat: StandardMaterial3D in [m_rad_1, m_rect, m_rad_light]:
		if mat.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA:
			printerr("  [contact_shadow] transparency != TRANSPARENCY_ALPHA.")
			return false
		if mat.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
			printerr("  [contact_shadow] shading_mode != SHADING_MODE_UNSHADED.")
			return false
		if mat.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_DISABLED:
			printerr("  [contact_shadow] depth_draw_mode != DEPTH_DRAW_DISABLED.")
			return false
		if not _texture_has_mipmaps(mat.albedo_texture):
			printerr("  [contact_shadow] albedo_texture sem mipmaps ativos.")
			return false

	factory.clear_cache()
	if factory.get_cache_size() != 0:
		printerr("  [contact_shadow] clear_cache() não limpou materiais de sombra.")
		return false
	return true


func test_optical_materials_cone_shader_and_inner_glow_cache() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var cone_1: ShaderMaterial = factory.get_lamp_light_cone_material()
	var cone_2: ShaderMaterial = factory.get_lamp_light_cone_material()

	if cone_1 == null or cone_1 != cone_2:
		printerr("  [optical_mat] get_lamp_light_cone_material não retornou ShaderMaterial cacheado.")
		return false
	if cone_1.shader == null or cone_1.shader.code.strip_edges().is_empty():
		printerr("  [optical_mat] Shader do cone de luz vazio.")
		return false
	if not cone_1.shader.code.contains("cone_intensity") or not cone_1.shader.code.contains("flicker_multiplier"):
		printerr("  [optical_mat] Uniforms cone_intensity / flicker_multiplier ausentes no shader.")
		return false

	var init_intensity: Variant = cone_1.get_shader_parameter("cone_intensity")
	var init_flicker: Variant = cone_1.get_shader_parameter("flicker_multiplier")
	if not (init_intensity is float) or float(init_intensity) <= 0.0 or float(init_intensity) > 0.5:
		printerr("  [optical_mat] Uniform cone_intensity inválido: %s." % str(init_intensity))
		return false
	if not (init_flicker is float) or not is_equal_approx(float(init_flicker), 1.0):
		printerr("  [optical_mat] Uniform flicker_multiplier esperado 1.0, obtido %s." % str(init_flicker))
		return false

	var glow_1: StandardMaterial3D = factory.get_lamp_inner_glow_material()
	var glow_2: StandardMaterial3D = factory.get_lamp_inner_glow_material()
	if glow_1 == null or glow_1 != glow_2:
		printerr("  [optical_mat] get_lamp_inner_glow_material não reutilizou cache.")
		return false
	if not glow_1.vertex_color_use_as_albedo or not glow_1.emission_enabled or glow_1.cull_mode != BaseMaterial3D.CULL_BACK:
		printerr("  [optical_mat] Propriedades de inner_glow inválidas.")
		return false

	factory.clear_cache()
	if factory.get_cache_size() != 0:
		printerr("  [optical_mat] clear_cache() não zerou o cache.")
		return false
	var cone_3: ShaderMaterial = factory.get_lamp_light_cone_material()
	var glow_3: StandardMaterial3D = factory.get_lamp_inner_glow_material()
	if cone_3 == cone_1 or glow_3 == glow_1:
		printerr("  [optical_mat] Após clear_cache(), deveria recriar instâncias novas.")
		return false
	factory.clear_cache()
	return true


func test_book_cover_gold_fillets_determinism_roughness_contrast_and_prewarm() -> bool:
	var test_size: int = 64
	var base_col: Color = Color(0.25, 0.145, 0.095, 1.0)
	var maps_a: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("leather", base_col, 202, test_size)
	var maps_b: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("leather", base_col, 202, test_size)

	for key: String in ["albedo", "roughness", "normal", "metallic"]:
		var img_a: Image = maps_a.get(key, null) as Image
		var img_b: Image = maps_b.get(key, null) as Image
		if img_a == null or img_b == null or img_a.get_data() != img_b.get_data():
			printerr("  [gold_fillet] Mapa '%s' ausente ou não determinístico em leather." % key)
			return false

	# Verifica contraste de baixa rugosidade nos filetes dourados vs mediana do couro
	var rough_img: Image = maps_a["roughness"] as Image
	var metal_img: Image = maps_a["metallic"] as Image
	var normal_img: Image = maps_a["normal"] as Image
	var rough_samples: Array[float] = []
	var fillet_low_rough_count: int = 0
	var metal_high_count: int = 0
	var metal_zero_count: int = 0

	for y: int in range(test_size):
		for x: int in range(test_size):
			var rv: float = rough_img.get_pixel(x, y).r
			var mv: float = metal_img.get_pixel(x, y).r
			var nv: Color = normal_img.get_pixel(x, y)
			if nv.b <= 0.5:
				printerr("  [gold_fillet] Normal inválida em (%d,%d): b=%.3f." % [x, y, nv.b])
				return false
			rough_samples.append(rv)
			if rv < 0.32:
				fillet_low_rough_count += 1
			if mv >= 0.24:
				metal_high_count += 1
			elif mv <= 0.02:
				metal_zero_count += 1

	rough_samples.sort()
	var median_r: float = rough_samples[rough_samples.size() / 2]
	var min_r: float = rough_samples[0]
	if fillet_low_rough_count < 32 or min_r > median_r - 0.22:
		printerr("  [gold_fillet] Contraste de roughness nos filetes insuficiente (med=%.3f min=%.3f low_px=%d)." % [median_r, min_r, fillet_low_rough_count])
		return false
	if metal_high_count < 32 or metal_zero_count < (test_size * test_size) / 2:
		printerr("  [gold_fillet] Máscara metálica fora do esperado (high=%d zero=%d)." % [metal_high_count, metal_zero_count])
		return false

	# Compatibilidade completa com prewarm assíncrono via WorkerThreadPool
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	factory.start_prewarm_library_assets(64, 64, 64)
	var deadline_ms: int = Time.get_ticks_msec() + 10000
	var ready: bool = false
	while Time.get_ticks_msec() < deadline_ms:
		ready = factory.poll_prewarm_step(2)
		if ready:
			break
		OS.delay_msec(2)

	if not ready or not factory.is_prewarm_ready():
		printerr("  [gold_fillet] Prewarm assíncrono não concluiu dentro do timeout.")
		factory.shutdown_prewarm()
		return false

	# Localiza uma chave determinística de capa "leather" e valida metallic_texture + mipmaps + normal_scale
	var leather_key: String = ""
	for i: int in range(60):
		var probe: String = "gold_leather_probe_%02d" % i
		if str(ProceduralMaterialFactory.resolve_book_cover_variant(probe)["style"]) == ProceduralTextureBakery.COVER_STYLE_LEATHER:
			leather_key = probe
			break
	if leather_key.is_empty():
		factory.clear_cache()
		return false

	var leather_mat: StandardMaterial3D = factory.get_book_cover_material(leather_key, 64)
	if leather_mat == null or leather_mat.metallic_texture == null:
		printerr("  [gold_fillet] Capa leather pré-aquecida sem metallic_texture.")
		factory.clear_cache()
		return false
	if not _texture_has_mipmaps(leather_mat.metallic_texture):
		printerr("  [gold_fillet] metallic_texture sem mipmaps após prewarm.")
		factory.clear_cache()
		return false
	if leather_mat.normal_scale < 0.25 or leather_mat.normal_scale > 0.541:
		printerr("  [gold_fillet] normal_scale estourou trava float32: %.4f." % leather_mat.normal_scale)
		factory.clear_cache()
		return false

	factory.shutdown_prewarm()
	factory.clear_cache()
	return true