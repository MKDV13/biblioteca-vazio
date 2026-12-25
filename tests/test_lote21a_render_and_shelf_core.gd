class_name TestLote21aRenderAndShelfCore
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_r8_rg8_neutral_covers_and_linen_no_moire", "callable": Callable(self, "test_r8_rg8_neutral_covers_and_linen_no_moire")},
		{"name": "test_shelf_book_lod_mesh_and_shelf_surface_alignment", "callable": Callable(self, "test_shelf_book_lod_mesh_and_shelf_surface_alignment")},
		{"name": "test_material_factory_planar_floor_mipmaps_sdf_and_multimesh", "callable": Callable(self, "test_material_factory_planar_floor_mipmaps_sdf_and_multimesh")},
		{"name": "test_spine_label_atlas_allocation_ptbr_and_lazy_upload", "callable": Callable(self, "test_spine_label_atlas_allocation_ptbr_and_lazy_upload")},
		{"name": "test_shelf_picking_aabb_obb_fallen_carried_and_closest", "callable": Callable(self, "test_shelf_picking_aabb_obb_fallen_carried_and_closest")},
		{"name": "test_shelf_query_v2_bug10_rings_postit_shelves_and_tag_counts", "callable": Callable(self, "test_shelf_query_v2_bug10_rings_postit_shelves_and_tag_counts")},
	]


func test_r8_rg8_neutral_covers_and_linen_no_moire() -> bool:
	var sz: int = 64
	var wood: Dictionary = ProceduralTextureBakery.bake_wood_maps("shelf_wood", 131, sz)
	var floor_m: Dictionary = ProceduralTextureBakery.bake_wood_maps("floor_wood", 163, sz)
	var paper: Dictionary = ProceduralTextureBakery.bake_paper_maps("page_edges", 337, sz)
	var metal: Dictionary = ProceduralTextureBakery.bake_brushed_metal_maps(Color(0.24, 0.20, 0.15, 1.0), 404, sz)
	var leather_old: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("leather", Color(0.25, 0.15, 0.10, 1.0), 202, sz)

	for pair: Array in [
		["shelf_wood", wood],
		["floor_wood", floor_m],
		["page_edges", paper],
		["metal", metal],
		["leather_old", leather_old],
	]:
		var lbl: String = str(pair[0])
		var r_img: Image = (pair[1] as Dictionary).get("roughness", null) as Image
		if r_img == null or r_img.get_format() != Image.FORMAT_R8:
			printerr("  [%s] roughness deveria ser Image.FORMAT_R8." % lbl)
			return false
		if r_img.get_data().size() != sz * sz:
			printerr("  [%s] tamanho em bytes de R8 incorreto: %d." % [lbl, r_img.get_data().size()])
			return false

	var met_img: Image = leather_old.get("metallic", null) as Image
	if met_img == null or met_img.get_format() != Image.FORMAT_R8:
		printerr("  metallic de leather deveria ser Image.FORMAT_R8.")
		return false

	# Novos mapas neutros com ORM em RG8
	for style: String in ["leather", "linen", "matte_board"]:
		var n_maps: Dictionary = ProceduralTextureBakery.bake_neutral_book_cover_style_maps(style, sz)
		var alb: Image = n_maps.get("albedo", null) as Image
		var orm: Image = n_maps.get("orm", null) as Image
		var nrm: Image = n_maps.get("normal", null) as Image
		if alb == null or orm == null or nrm == null:
			printerr("  [neutral_%s] mapa ausente." % style)
			return false
		if alb.get_format() != Image.FORMAT_RGBA8 or nrm.get_format() != Image.FORMAT_RGBA8:
			printerr("  [neutral_%s] albedo/normal devem ser RGBA8." % style)
			return false
		if orm.get_format() != Image.FORMAT_RG8 or orm.get_data().size() != sz * sz * 2:
			printerr("  [neutral_%s] orm deveria ser Image.FORMAT_RG8 (2 B/px)." % style)
			return false

		var min_lum: float = 1.0
		var max_lum: float = 0.0
		var min_r: float = 1.0
		var max_r: float = 0.0
		var max_met: float = 0.0
		for y: int in range(sz):
			for x: int in range(sz):
				var c: Color = alb.get_pixel(x, y)
				var lum: float = (c.r + c.g + c.b) / 3.0
				min_lum = minf(min_lum, lum)
				max_lum = maxf(max_lum, lum)
				var oc: Color = orm.get_pixel(x, y)
				min_r = minf(min_r, oc.r)
				max_r = maxf(max_r, oc.r)
				max_met = maxf(max_met, oc.g)
		if min_lum < 0.62 or max_lum - min_lum < 0.04:
			printerr("  [neutral_%s] albedo neutro fora da faixa (%.3f..%.3f)." % [style, min_lum, max_lum])
			return false
		if max_r - min_r < 0.05:
			printerr("  [neutral_%s] ORM roughness sem variação (%.3f..%.3f)." % [style, min_r, max_r])
			return false
		if style == "leather" and max_met < 0.20:
			printerr("  [neutral_leather] esperado canal metallic (G) > 0.20 nos filetes, obtido %.3f." % max_met)
			return false
		if style == "matte_board" and max_met > 0.01:
			printerr("  [neutral_matte_board] esperado canal metallic == 0.0, obtido %.3f." % max_met)
			return false

	# BUG-32: alinhamento de ciclo no linho (safe_size / (cell_px * 2) inteiro)
	for test_sz: int in [64, 128, 256]:
		var cell_px: int = maxi(1, test_sz / 32)
		var thread_cycles: float = float(test_sz) / float(cell_px * 2)
		if absf(thread_cycles - round(thread_cycles)) > 0.0001:
			printerr("  [BUG-32] thread_cycles desalinhado para tex_size=%d: %.4f." % [test_sz, thread_cycles])
			return false

	return true


func test_shelf_book_lod_mesh_and_shelf_surface_alignment() -> bool:
	var target_size: Vector3 = Vector3(0.036, 0.24, 0.175)
	var lod: ArrayMesh = ProceduralMeshBakery.build_shelf_book_lod_mesh(target_size)
	if lod == null or lod.get_surface_count() != 1:
		printerr("  LOD de estante deveria ter exatamente 1 superfície.")
		return false

	var tris: int = ProceduralMeshBakery.get_triangle_count(lod)
	if tris <= 0 or tris > 120:
		printerr("  LOD de estante fora do orçamento (<= 120 tris): %d." % tris)
		return false

	var aabb: AABB = lod.get_aabb()
	if absf(aabb.size.x - target_size.x) > 0.002 or absf(aabb.size.y - target_size.y) > 0.002 or absf(aabb.size.z - target_size.z) > 0.002:
		printerr("  AABB do LOD divergente: %s." % str(aabb.size))
		return false

	var arrays: Array = lod.surface_get_arrays(0)
	var verts: PackedVector3Array = arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var norms: PackedVector3Array = arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array
	var colors: PackedColorArray = arrays[Mesh.ARRAY_COLOR] as PackedColorArray
	var uvs: PackedVector2Array = arrays[Mesh.ARRAY_TEX_UV] as PackedVector2Array
	var uv2_var: Variant = arrays[Mesh.ARRAY_TEX_UV2]
	if not (uv2_var is PackedVector2Array) or (uv2_var as PackedVector2Array).size() != verts.size():
		printerr("  [GL3.3] LOD de estante deveria expor ARRAY_TEX_UV2 com AO e máscara de superfície.")
		return false
	var uv2s: PackedVector2Array = uv2_var as PackedVector2Array

	var cover_verts: int = 0
	var page_verts: int = 0
	var spine_verts: int = 0
	var bad_spine_mask: int = 0
	var bad_uv2_mask: int = 0
	var min_ao: float = 1.0
	var max_ao: float = 0.0
	var saw_top_v0: bool = false
	var saw_bot_v1: bool = false

	for i: int in range(verts.size()):
		var v: Vector3 = verts[i]
		var n: Vector3 = norms[i]
		var c: Color = colors[i]
		var uv: Vector2 = uvs[i]
		var uv2: Vector2 = uv2s[i]
		var expected_mask: float = 2.0 if c.g > 0.5 else (1.0 if c.b > 0.5 else 0.0)
		if absf(uv2.x - c.r) > 0.005 or absf(uv2.y - expected_mask) > 0.005:
			bad_uv2_mask += 1
		min_ao = minf(min_ao, c.r)
		max_ao = maxf(max_ao, c.r)
		if c.g > 0.5:
			page_verts += 1
			if c.b > 0.5:
				bad_spine_mask += 1
		else:
			cover_verts += 1
			if c.b > 0.5:
				spine_verts += 1
				# Lombada deve apontar para +Z e não vazar para capas laterais (±X plano)
				if v.z <= 0.05 or n.z <= 0.05:
					bad_spine_mask += 1
				if absf(uv.y) < 0.01 and v.y > 0.0:
					saw_top_v0 = true
				if absf(uv.y - 1.0) < 0.01 and v.y < 0.0:
					saw_bot_v1 = true

	if cover_verts == 0 or page_verts == 0 or spine_verts == 0 or bad_spine_mask > 0 or bad_uv2_mask > 0:
		printerr("  Máscaras COLOR/UV2 inválidas (cover=%d page=%d spine=%d bad=%d bad_uv2=%d)." % [cover_verts, page_verts, spine_verts, bad_spine_mask, bad_uv2_mask])
		return false
	if min_ao >= 0.60 or max_ao <= 0.90:
		printerr("  AO insuficiente no LOD: %.3f..%.3f." % [min_ao, max_ao])
		return false
	if not saw_top_v0 or not saw_bot_v1:
		printerr("  Orientação UV.y da lombada incorreta (top_v0=%s bot_v1=%s)." % [str(saw_top_v0), str(saw_bot_v1)])
		return false

	# Hero book continua com 2 superfícies intactas
	var hero: ArrayMesh = ProceduralMeshBakery.build_closed_book_mesh(Vector3(0.045, 0.24, 0.17), 4, 701)
	if hero == null or hero.get_surface_count() != 2:
		printerr("  build_closed_book_mesh perdeu o contrato de 2 superfícies.")
		return false

	# BUG-09: alinhamento exato (<= 0.0005 m) entre base/prateleiras e compute_shelf_level_surface_y
	var total_h: float = 2.4
	var frame_t: float = 0.06
	var board_t: float = 0.045
	var levels: int = 3
	var board_tops: PackedFloat32Array = PackedFloat32Array()
	for lv: int in range(1, levels):
		board_tops.append(ProceduralMeshBakery.compute_shelf_level_surface_y(lv, levels, total_h, frame_t))

	var shelf_mesh: ArrayMesh = ProceduralMeshBakery.build_shelf_wood_mesh(
		1.9, total_h, 0.42, board_tops, board_t, frame_t, 0.03, 0.004
	)
	var s_arrays: Array = shelf_mesh.surface_get_arrays(0)
	var s_verts: PackedVector3Array = s_arrays[Mesh.ARRAY_VERTEX] as PackedVector3Array
	var s_norms: PackedVector3Array = s_arrays[Mesh.ARRAY_NORMAL] as PackedVector3Array

	for lv: int in range(levels):
		var expected_y: float = ProceduralMeshBakery.compute_shelf_level_surface_y(lv, levels, total_h, frame_t)
		var matched: bool = false
		for i: int in range(s_verts.size()):
			if s_norms[i].y > 0.99 and absf(s_verts[i].y - expected_y) <= 0.0005:
				matched = true
				break
		if not matched:
			printerr("  [BUG-09] Face superior da prateleira level=%d não alinhou em y=%.5f (±0.0005 m)." % [lv, expected_y])
			return false

	return true


func test_material_factory_planar_floor_mipmaps_sdf_and_multimesh() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()

	# OPT-04: floor_wood planar
	var floor_mat: StandardMaterial3D = factory.get_wood_material("floor_wood", 32)
	if floor_mat.uv1_triplanar or floor_mat.uv1_world_triplanar:
		printerr("  [OPT-04] floor_wood ainda está com triplanar ligado.")
		factory.clear_cache()
		return false
	if not is_equal_approx(floor_mat.uv1_scale.x, 140.0 * 0.76):
		printerr("  [OPT-04] uv1_scale planar inesperado: %s." % str(floor_mat.uv1_scale))
		factory.clear_cache()
		return false

	# BUG-29: lamp_metal com mipmaps e filtro anisotrópico
	var lamp_mat: StandardMaterial3D = factory.get_lamp_metal_material(32)
	if lamp_mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
		printerr("  [BUG-29] lamp_metal sem filtro anisotrópico com mipmaps.")
		factory.clear_cache()
		return false
	if not (lamp_mat.albedo_texture.has_mipmaps() or lamp_mat.albedo_texture.get_image().has_mipmaps()):
		printerr("  [BUG-29] lamp_metal sem mipmaps na albedo_texture.")
		factory.clear_cache()
		return false

	# OPT-11 + BUG-31: cone cull_back + render_priority
	var cone_mat: ShaderMaterial = factory.get_lamp_light_cone_material()
	if not cone_mat.shader.code.contains("cull_back") or cone_mat.shader.code.contains("cull_disabled"):
		printerr("  [OPT-11] shader do cone deveria usar cull_back.")
		factory.clear_cache()
		return false
	if not cone_mat.shader.code.contains("varying float v_vert_fade"):
		printerr("  [OPT-11] shader do cone deveria mover fade vertical para vertex().")
		factory.clear_cache()
		return false
	if cone_mat.render_priority != 1:
		printerr("  [BUG-31] cone render_priority esperado 1, obtido %d." % cone_mat.render_priority)
		factory.clear_cache()
		return false

	var dust_mat: StandardMaterial3D = factory.get_dust_particle_material(32)
	if dust_mat.render_priority != 1:
		printerr("  [BUG-31] poeira render_priority esperado 1, obtido %d." % dust_mat.render_priority)
		factory.clear_cache()
		return false

	var shadow_tex_mat: StandardMaterial3D = factory.get_contact_shadow_material("radial", 0.54, 32)
	if shadow_tex_mat.render_priority != -1:
		printerr("  [BUG-31] sombra de contato textura render_priority esperado -1.")
		factory.clear_cache()
		return false

	# OPT-10: sombra SDF analítica
	var sdf_1: ShaderMaterial = factory.get_contact_shadow_sdf_material("rounded_rect", 0.54)
	var sdf_2: ShaderMaterial = factory.get_contact_shadow_sdf_material("rounded_rect", 0.54)
	var sdf_rad: ShaderMaterial = factory.get_contact_shadow_sdf_material("radial", 0.42)
	if sdf_1 == null or sdf_1 != sdf_2 or sdf_1 == sdf_rad:
		printerr("  [OPT-10] cache de get_contact_shadow_sdf_material falhou.")
		factory.clear_cache()
		return false
	if sdf_1.render_priority != -1 or not sdf_1.shader.code.contains("depth_draw_never"):
		printerr("  [OPT-10] propriedades do shader SDF incorretas.")
		factory.clear_cache()
		return false

	# OPT-02 + FEAT-01: MultiMesh materiais + pack_shelf_book_custom_data
	var atlas: SpineLabelAtlas = SpineLabelAtlas.new()
	atlas.allocate_tile("k1", "Sonhos", "leather", SpineLabelAtlas.BADGE_HAS_PROGRESS)
	var mm_books_no_atlas: ShaderMaterial = factory.get_shelf_books_multimesh_material(null, 32)
	var mm_books: ShaderMaterial = factory.get_shelf_books_multimesh_material(atlas.get_atlas_texture(), 32)
	var mm_books_2: ShaderMaterial = factory.get_shelf_books_multimesh_material(atlas.get_atlas_texture(), 32)
	if mm_books == null or mm_books != mm_books_no_atlas or mm_books != mm_books_2:
		printerr("  [OPT-02] cache de get_shelf_books_multimesh_material falhou.")
		factory.clear_cache()
		return false
	if not bool(mm_books.get_shader_parameter("has_spine_atlas")) or mm_books.get_shader_parameter("spine_atlas") != atlas.get_atlas_texture():
		printerr("  cache hit de get_shelf_books_multimesh_material não atualizou spine_atlas/has_spine_atlas.")
		factory.clear_cache()
		return false
	if not mm_books.shader.code.contains("filter_linear_mipmap") or not mm_books.shader.code.contains("0.022"):
		printerr("  shader MultiMesh deveria usar filter_linear_mipmap e micro-emissão 0.022 no rótulo.")
		factory.clear_cache()
		return false
	if mm_books.get_shader_parameter("atlas_grid_size") != Vector2(32.0, 4.0):
		printerr("  atlas_grid_size esperado (32, 4), obtido %s." % str(mm_books.get_shader_parameter("atlas_grid_size")))
		factory.clear_cache()
		return false
	if not mm_books.shader.code.contains("UV2.x") or not mm_books.shader.code.contains("UV2.y") or mm_books.shader.code.contains("COLOR."):
		printerr("  [GL3.3] shader MultiMesh deve ler AO e máscaras de UV2 (COLOR chega zerado em OpenGL 3.3 MultiMesh).")
		factory.clear_cache()
		return false

	var neutral_l1: StandardMaterial3D = factory.get_neutral_book_cover_material("leather", 32)
	var neutral_l2: StandardMaterial3D = factory.get_neutral_book_cover_material("leather", 32)
	if neutral_l1 == null or neutral_l1 != neutral_l2:
		printerr("  cache de get_neutral_book_cover_material falhou.")
		factory.clear_cache()
		return false
	if neutral_l1.albedo_texture == null or neutral_l1.roughness_texture == null or neutral_l1.normal_texture == null or neutral_l1.metallic_texture == null:
		printerr("  get_neutral_book_cover_material('leather') sem texturas PBR obrigatórias.")
		factory.clear_cache()
		return false
	if not (neutral_l1.albedo_texture.has_mipmaps() or neutral_l1.albedo_texture.get_image().has_mipmaps()):
		printerr("  get_neutral_book_cover_material('leather') sem mipmaps na albedo_texture.")
		factory.clear_cache()
		return false
	var alb_arr: Variant = mm_books.get_shader_parameter("albedo_array")
	var orm_arr: Variant = mm_books.get_shader_parameter("orm_array")
	var nrm_arr: Variant = mm_books.get_shader_parameter("normal_array")
	if not (alb_arr is Texture2DArray) or not (orm_arr is Texture2DArray) or not (nrm_arr is Texture2DArray):
		printerr("  [OPT-02] Texture2DArray ausente no shader MultiMesh de livros.")
		factory.clear_cache()
		return false
	if (alb_arr as Texture2DArray).get_layers() != 4 or (orm_arr as Texture2DArray).get_layers() != 4 or (nrm_arr as Texture2DArray).get_layers() != 4:
		printerr("  [OPT-02] Texture2DArray deveria ter exatamente 4 camadas.")
		factory.clear_cache()
		return false

	var packed: Color = ProceduralMaterialFactory.pack_shelf_book_custom_data(19, 5, 2, 0.75, Color(0.42, 0.25, 0.18, 1.0))
	if int(floor(packed.r)) != 19 or int(floor(packed.g)) != 5 or int(floor(packed.b)) != 2:
		printerr("  pack_shelf_book_custom_data corrompeu inteiros: %s." % str(packed))
		factory.clear_cache()
		return false
	if absf(fposmod(packed.r, 1.0) - 0.42) > 0.002 or absf(packed.a - 0.75) > 0.002:
		printerr("  pack_shelf_book_custom_data corrompeu tint/highlight: %s." % str(packed))
		factory.clear_cache()
		return false

	var mm_tabs: ShaderMaterial = factory.get_postit_tabs_multimesh_material()
	if mm_tabs == null or not mm_tabs.shader.code.contains("0.15") or not mm_tabs.shader.code.contains("0.88"):
		printerr("  [OPT-02] shader de post-its MultiMesh inválido.")
		factory.clear_cache()
		return false

	factory.clear_cache()
	if factory.get_cache_size() != 0:
		printerr("  clear_cache() não limpou novos materiais.")
		return false
	return true


func test_spine_label_atlas_allocation_ptbr_and_lazy_upload() -> bool:
	var atlas: SpineLabelAtlas = SpineLabelAtlas.new()
	if atlas.get_grid_size() != Vector2i(32, 4):
		printerr("  Grid esperado 32x4, obtido %s." % str(atlas.get_grid_size()))
		return false

	var img: Image = atlas.get_atlas_image()
	if img == null or img.get_width() != 2048 or img.get_height() != 1024 or img.get_format() != Image.FORMAT_RGBA8:
		printerr("  Atlas deve ser 2048x1024 FORMAT_RGBA8.")
		return false

	var tile_a: Vector2i = atlas.allocate_tile("book_a", "Documentação de Sonhos", "leather", SpineLabelAtlas.BADGE_HAS_PROGRESS | SpineLabelAtlas.BADGE_IS_FAVORITE)
	var tile_b: Vector2i = atlas.allocate_tile("book_b", "Índice Geral", "linen", SpineLabelAtlas.BADGE_NONE)
	if tile_a == tile_b:
		printerr("  Chaves distintas receberam o mesmo tile.")
		return false

	var tex_1: ImageTexture = atlas.get_atlas_texture()
	if tex_1 == null or atlas.is_dirty() or atlas.get_upload_count() != 1:
		printerr("  Upload inicial lazy falhou (dirty=%s uploads=%d)." % [str(atlas.is_dirty()), atlas.get_upload_count()])
		return false
	if not (tex_1.has_mipmaps() or atlas.get_atlas_image().has_mipmaps()):
		printerr("  SpineLabelAtlas deveria gerar mipmaps antes de subir ImageTexture.")
		return false

	# Realocar com mesma assinatura não suja nem reenvia GPU
	var tile_a_again: Vector2i = atlas.allocate_tile("book_a", "Documentação de Sonhos", "leather", SpineLabelAtlas.BADGE_HAS_PROGRESS | SpineLabelAtlas.BADGE_IS_FAVORITE)
	var tex_2: ImageTexture = atlas.get_atlas_texture()
	if tile_a_again != tile_a or tex_2 != tex_1 or atlas.get_upload_count() != 1:
		printerr("  Cache determinístico do atlas não evitou re-upload.")
		return false

	# Verifica fundo transparente nas margens, filetes minimalistas e tipografia centralizada nos dois estilos
	var ox_a: int = tile_a.x * SpineLabelAtlas.TILE_WIDTH
	var oy_a: int = tile_a.y * SpineLabelAtlas.TILE_HEIGHT
	var ox_b: int = tile_b.x * SpineLabelAtlas.TILE_WIDTH
	var oy_b: int = tile_b.y * SpineLabelAtlas.TILE_HEIGHT

	for y: int in range(SpineLabelAtlas.TITLE_TOP_Y, SpineLabelAtlas.TITLE_BOTTOM_Y + 1):
		for mx: int in range(2, 8):
			if img.get_pixel(ox_a + mx, oy_a + y).a > 0.01 or img.get_pixel(ox_a + (SpineLabelAtlas.TILE_WIDTH - 1 - mx), oy_a + y).a > 0.01:
				printerr("  Tile leather não manteve margens laterais transparentes (x=%d y=%d)." % [mx, y])
				return false
			if img.get_pixel(ox_b + mx, oy_b + y).a > 0.01 or img.get_pixel(ox_b + (SpineLabelAtlas.TILE_WIDTH - 1 - mx), oy_b + y).a > 0.01:
				printerr("  Tile linen não manteve margens laterais transparentes (x=%d y=%d)." % [mx, y])
				return false

	for fy: int in [22, 26, 229, 233]:
		var px_f: Color = img.get_pixel(ox_a + 32, oy_a + fy)
		if px_f.a < 0.5 or px_f.r < 0.70 or px_f.g < 0.60:
			printerr("  Tile leather sem filete dourado em y=%d (%s)." % [fy, str(px_f)])
			return false
	for fy_b: int in [26, 229]:
		var px_fb: Color = img.get_pixel(ox_b + 32, oy_b + fy_b)
		if px_fb.a < 0.3 or px_fb.r < 0.70:
			printerr("  Tile linen sem linha creme sutil em y=%d (%s)." % [fy_b, str(px_fb)])
			return false
	if img.get_pixel(ox_b + 32, oy_b + 22).a > 0.01:
		printerr("  Tile linen não deveria ter filete duplo em y=22.")
		return false

	var gold_pixels_a: int = 0
	var cream_pixels_b: int = 0
	var min_ink_x_a: int = SpineLabelAtlas.TILE_WIDTH
	var max_ink_x_a: int = -1
	var min_ink_x_b: int = SpineLabelAtlas.TILE_WIDTH
	var max_ink_x_b: int = -1

	for y: int in range(SpineLabelAtlas.TITLE_TOP_Y, SpineLabelAtlas.TITLE_BOTTOM_Y + 1):
		for x: int in range(SpineLabelAtlas.TILE_WIDTH):
			var ca: Color = img.get_pixel(ox_a + x, oy_a + y)
			if ca.a > 0.35 and ca.r > 0.75 and ca.g > 0.62 and ca.b < 0.60:
				gold_pixels_a += 1
				min_ink_x_a = mini(min_ink_x_a, x)
				max_ink_x_a = maxi(max_ink_x_a, x)
			var cb: Color = img.get_pixel(ox_b + x, oy_b + y)
			if cb.a > 0.35 and cb.r > 0.75 and cb.g > 0.70 and cb.b > 0.62:
				cream_pixels_b += 1
				min_ink_x_b = mini(min_ink_x_b, x)
				max_ink_x_b = maxi(max_ink_x_b, x)

	var ink_span_x_a: int = (max_ink_x_a - min_ink_x_a + 1) if max_ink_x_a >= min_ink_x_a else 0
	var ink_span_x_b: int = (max_ink_x_b - min_ink_x_b + 1) if max_ink_x_b >= min_ink_x_b else 0
	if gold_pixels_a < 40 or ink_span_x_a < 6 or ink_span_x_a > 26:
		printerr("  Tile de couro com tipografia fora da faixa (gold=%d span_x=%d)." % [gold_pixels_a, ink_span_x_a])
		return false
	if cream_pixels_b < 40 or ink_span_x_b < 6 or ink_span_x_b > 26:
		printerr("  Tile de linho com tipografia fora da faixa (cream=%d span_x=%d)." % [cream_pixels_b, ink_span_x_b])
		return false

	# Alterar acentos PT-BR na assinatura deve marcar dirty = true
	atlas.allocate_tile("book_a", "Documentacao de Sonhos", "leather", SpineLabelAtlas.BADGE_HAS_PROGRESS | SpineLabelAtlas.BADGE_IS_FAVORITE)
	if not atlas.is_dirty():
		printerr("  Alterar acentuação PT-BR deveria marcar dirty = true.")
		return false
	atlas.get_atlas_texture()
	if atlas.get_upload_count() != 2:
		printerr("  Esperado upload_count == 2 após alteração, obtido %d." % atlas.get_upload_count())
		return false

	# Teste de reciclagem acima de 128 slots
	for i: int in range(132):
		atlas.allocate_tile("rec_%d" % i, "Livro %d" % i, "matte_board", 0)
	var overflow_tile: Vector2i = atlas.allocate_tile("rec_overflow", "Extra", "linen", 0)
	if overflow_tile.x < 0 or overflow_tile.x >= 32 or overflow_tile.y < 0 or overflow_tile.y >= 4:
		printerr("  Reciclagem gerou coordenadas fora da grade: %s." % str(overflow_tile))
		return false

	atlas.clear()
	return true


func test_shelf_picking_aabb_obb_fallen_carried_and_closest() -> bool:
	var t_aabb: float = ShelfPicking.intersect_ray_aabb(
		Vector3(0.0, 0.0, -2.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(-0.1, -0.2, -0.1),
		Vector3(0.1, 0.2, 0.1)
	)
	if absf(t_aabb - 1.9) > 0.001:
		printerr("  AABB hit esperado 1.9, obtido %.4f." % t_aabb)
		return false

	var miss: float = ShelfPicking.intersect_ray_aabb(
		Vector3(5.0, 0.0, -2.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3(-0.1, -0.2, -0.1),
		Vector3(0.1, 0.2, 0.1)
	)
	if miss >= 0.0:
		printerr("  AABB deveria ter dado miss (-1.0), obtido %.4f." % miss)
		return false

	# OBB rotacionado 45 graus em Z (eixo local +Y gira para (-0.707, +0.707, 0))
	var obb_basis: Basis = Basis.from_euler(Vector3(0.0, 0.0, deg_to_rad(45.0)))
	var obb_hit_pt: Vector3 = obb_basis * Vector3(0.0, 0.25, 0.0)
	var t_obb: float = ShelfPicking.intersect_ray_obb(
		Vector3(obb_hit_pt.x, obb_hit_pt.y, -1.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3.ZERO,
		obb_basis,
		Vector3(0.05, 0.40, 0.10)
	)
	if absf(t_obb - 0.9) > 0.001:
		printerr("  OBB inclinado deveria acertar no ponto girado (t=0.9), obtido %.4f." % t_obb)
		return false
	var t_obb_miss: float = ShelfPicking.intersect_ray_obb(
		Vector3(0.0, 0.25, -1.0),
		Vector3(0.0, 0.0, 1.0),
		Vector3.ZERO,
		obb_basis,
		Vector3(0.05, 0.40, 0.10)
	)
	if t_obb_miss >= 0.0:
		printerr("  OBB inclinado deveria dar miss fora da faixa girada, obtido %.4f." % t_obb_miss)
		return false

	var entries: Array[Dictionary] = [
		{
			"item_index": 0,
			"size": Vector3(0.08, 0.30, 0.20),
			"base_pos": Vector3(0.0, 0.5, 0.0),
			"carried": true,
		},
		{
			"item_index": 1,
			"size": Vector3(0.08, 0.30, 0.20),
			"base_pos": Vector3(0.0, 0.5, 0.4),
			"carried": false,
		},
		{
			"item_index": 2,
			"size": Vector3(0.08, 0.30, 0.20),
			"base_pos": Vector3(0.0, 0.5, 0.05),
			"carried": false,
		},
		{
			"item_index": 3,
			"size": Vector3(0.08, 0.30, 0.20),
			"base_pos": Vector3(0.8, 0.5, 0.0),
			"fallen": true,
			"fallen_pos": Vector3(0.0, 0.04, -0.5),
			"fallen_rot": Vector3(0.0, 0.0, PI * 0.5),
			"carried": false,
		},
	]

	# Deve ignorar 0 (carried) e retornar 2 (mais próximo que 1)
	var pick_front: Dictionary = ShelfPicking.pick_book_in_local_space(
		Vector3(0.0, 0.5, -2.0),
		Vector3(0.0, 0.0, 1.0),
		entries
	)
	if not bool(pick_front.get("hit", false)) or int(pick_front.get("item_index", -1)) != 2:
		printerr("  Esperado acerto no item 2 (mais próximo, ignorando carried 0), obtido %s." % str(pick_front))
		return false

	# Deve acertar livro caído 3 no chão
	var pick_fallen: Dictionary = ShelfPicking.pick_book_in_local_space(
		Vector3(0.0, 0.04, -2.0),
		Vector3(0.0, 0.0, 1.0),
		entries
	)
	if not bool(pick_fallen.get("hit", false)) or int(pick_fallen.get("item_index", -1)) != 3:
		printerr("  Esperado acerto no livro caído 3, obtido %s." % str(pick_fallen))
		return false

	return true


func test_shelf_query_v2_bug10_rings_postit_shelves_and_tag_counts() -> bool:
	var sources: Array[SourceRecord] = []
	var anchors: Array[AnchorRecord] = []
	for i: int in range(30):
		var sid: String = "src_s%02d" % i
		sources.append(SourceRecord.new(sid, "Fonte %02d" % i, "pdf_doc", 2026, "", "user://f_%02d.pdf" % i, 2, "page"))
		anchors.append(AnchorRecord.new("anc_%02d_p1" % i, sid, "page:1", "Página 1", "", "", ["comum", "g_%d" % (i % 3)], {}))
		anchors.append(AnchorRecord.new("anc_%02d_p2" % i, sid, "page:2", "Página 2", "", "", ["comum"], {}))

	# Post-its em src_s00 (pink na page:2 com tag exclusiva) e src_s01 (blue na page:1)
	anchors.append(AnchorRecord.new("pi_0", "src_s00", "page:2", "Post-it Rosa", "", "Nota rosa", ["g_0", "so_postit"], {"kind": "postit", "postit_color": "pink", "postit_pos": [0.5, 0.5], "postit_edge": "none"}))
	anchors.append(AnchorRecord.new("pi_1", "src_s01", "page:1", "Post-it Azul", "", "Nota azul", ["azul"], {"kind": "postit", "postit_color": "blue", "postit_pos": [0.9, 0.3], "postit_edge": "right"}))
	var snap: CatalogSnapshot = CatalogSnapshot.new("1.0.0", "lote21a-test", "", sources, anchors)

	# BUG-10: build_all_shelves exclui post-its de items, mas preserva postit_count no grupo
	if ShelfQuery.count_total_shelves(snap, "by_source") != 30:
		printerr("  count_total_shelves esperado 30.")
		return false
	var sector_0: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 24, 0, 24)
	var sector_1: Array[ShelfProjection] = ShelfQuery.build_all_shelves(snap, "by_source", 24, 1, 24)
	if sector_0.size() != 24 or sector_1.size() != 6:
		printerr("  Paginação por setor incorreta: s0=%d s1=%d." % [sector_0.size(), sector_1.size()])
		return false
	if sector_0[0].items.size() != 2:
		printerr("  [BUG-10] post-it vazou em ShelfProjection.items (size=%d, esperado 2)." % sector_0[0].items.size())
		return false
	var g0: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(sector_0[0])
	if g0.size() != 1 or g0[0].postit_count != 1 or g0[0].page_count != 2:
		printerr("  [BUG-10] grupo src_s00 deveria ter page_count=2 e postit_count=1.")
		return false

	# BUG-10 caso misto: tag 'g_0' casa page:1 (normal) E page:2 (post-it) em src_s00
	var g0_proj: ShelfProjection = ShelfQuery.build_shelf_by_tag(snap, "g_0")
	var g0_groups: Array[ShelfBookGroup] = ShelfBookGroup.group_projection_items(g0_proj)
	var found_mixed: ShelfBookGroup = null
	for grp: ShelfBookGroup in g0_groups:
		if grp.source_id == "src_s00":
			found_mixed = grp
			break
	if found_mixed == null or found_mixed.items.size() != 2:
		printerr("  [BUG-10] caso misto falhou: src_s00 deveria preservar page:1 e page:2 (obtido %d)." % (found_mixed.items.size() if found_mixed != null else -1))
		return false

	# FEAT-09 + gancho Taygeta: anéis concêntricos > 12 estantes
	var descs: Array[Dictionary] = ShelfQuery.compute_deterministic_slot_descriptors(28, 42, 4.6)
	if descs.size() != 28:
		printerr("  compute_deterministic_slot_descriptors deveria gerar 28 slots.")
		return false
	var seen_rings: Dictionary = {}
	for d: Dictionary in descs:
		if not d.has("ring_index") or not d.has("elevation_y") or not d.has("scale_tier"):
			printerr("  Slot descriptor sem campos Taygeta (ring_index/elevation_y/scale_tier).")
			return false
		seen_rings[int(d["ring_index"])] = true
		if not is_equal_approx(float(d["elevation_y"]), 0.0) or int(d["scale_tier"]) != 0:
			printerr("  Valores padrão de elevation_y/scale_tier incorretos.")
			return false
	if seen_rings.size() < 3:
		printerr("  28 estantes deveriam distribuir em >= 3 anéis concêntricos, obtido %d." % seen_rings.size())
		return false

	# FEAT-18: estantes de post-its
	var pink_shelf: ShelfProjection = ShelfQuery.build_shelf_by_postit_color(snap, "PINK")
	if pink_shelf.items.size() != 1 or pink_shelf.items[0].source_id != "src_s00":
		printerr("  build_shelf_by_postit_color('PINK') divergente.")
		return false
	var annotated: Array[ShelfProjection] = ShelfQuery.build_annotated_shelves(snap, 24)
	if annotated.size() != 2:
		printerr("  build_annotated_shelves esperado 2 estantes anotadas, obtido %d." % annotated.size())
		return false

	# FEAT-20: contagem de tags ordenada
	var tag_counts: Array[Dictionary] = ShelfQuery.list_tags_with_counts(snap)
	if tag_counts.is_empty() or str(tag_counts[0].get("tag", "")) != "#comum" or int(tag_counts[0].get("count", 0)) != 60:
		printerr("  list_tags_with_counts divergente: %s." % str(tag_counts.slice(0, 3)))
		return false

	return true
