class_name TestProceduralMaterialFactory
extends RefCounted

const FAST_TEX_SIZE: int = 32


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_bakery_determinism_and_preset_distinction", "callable": Callable(self, "test_bakery_determinism_and_preset_distinction")},
		{"name": "test_map_quality_dimensions_variance_and_positive_normals", "callable": Callable(self, "test_map_quality_dimensions_variance_and_positive_normals")},
		{"name": "test_bakery_safe_fallbacks_and_tex_size_clamp", "callable": Callable(self, "test_bakery_safe_fallbacks_and_tex_size_clamp")},
		{"name": "test_factory_material_properties_cache_reuse_and_clear", "callable": Callable(self, "test_factory_material_properties_cache_reuse_and_clear")},
		{"name": "test_book_cover_variants_sober_palette_and_pool_cap", "callable": Callable(self, "test_book_cover_variants_sober_palette_and_pool_cap")},
		{"name": "test_async_prewarm_populates_cache_deterministically_and_cleans_up", "callable": Callable(self, "test_async_prewarm_populates_cache_deterministically_and_cleans_up")},
	]


func _maps_equal(maps_a: Dictionary, maps_b: Dictionary) -> bool:
	for key: String in ["albedo", "roughness", "normal"]:
		var img_a: Image = maps_a.get(key, null) as Image
		var img_b: Image = maps_b.get(key, null) as Image
		if img_a == null or img_b == null:
			return false
		if img_a.get_size() != img_b.get_size() or img_a.get_format() != img_b.get_format():
			return false
		if img_a.get_data() != img_b.get_data():
			return false
	return true


func _texture_has_mipmaps(tex: Texture2D) -> bool:
	if tex == null:
		return false
	if tex.has_mipmaps():
		return true
	var img: Image = tex.get_image()
	return img != null and img.has_mipmaps()


func _images_parity_ok(img_a: Image, img_b: Image, max_mean_err: float) -> bool:
	if img_a == null or img_b == null:
		return false
	if img_a.get_size() != img_b.get_size():
		return false
	if not img_a.is_compressed() and not img_b.is_compressed():
		return img_a.get_data() == img_b.get_data()
	var a: Image = img_a.duplicate() as Image
	var b: Image = img_b.duplicate() as Image
	if a.is_compressed():
		a.decompress()
	if b.is_compressed():
		b.decompress()
	if a.has_mipmaps():
		a.clear_mipmaps()
	if b.has_mipmaps():
		b.clear_mipmaps()
	if a.get_format() != Image.FORMAT_RGBA8:
		a.convert(Image.FORMAT_RGBA8)
	if b.get_format() != Image.FORMAT_RGBA8:
		b.convert(Image.FORMAT_RGBA8)
	var da: PackedByteArray = a.get_data()
	var db: PackedByteArray = b.get_data()
	if da.size() != db.size() or da.is_empty():
		return false
	var diff_sum: int = 0
	for i: int in range(da.size()):
		diff_sum += absi(int(da[i]) - int(db[i]))
	var mean_err: float = float(diff_sum) / (float(da.size()) * 255.0)
	return mean_err < max_mean_err


func _validate_map_bundle(maps: Dictionary, expected_size: int, label: String) -> bool:
	for key: String in ["albedo", "roughness", "normal"]:
		var img: Image = maps.get(key, null) as Image
		if img == null or img.is_empty():
			printerr("  [%s] Mapa '%s' nulo ou vazio." % [label, key])
			return false
		if img.get_width() != expected_size or img.get_height() != expected_size:
			printerr("  [%s] Dimensão inesperada em '%s': %s (esperado %dx%d)." % [label, key, str(img.get_size()), expected_size, expected_size])
			return false

	var albedo: Image = maps["albedo"] as Image
	var min_lum: float = 1.0
	var max_lum: float = 0.0
	for y: int in range(expected_size):
		for x: int in range(expected_size):
			var c: Color = albedo.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			min_lum = minf(min_lum, lum)
			max_lum = maxf(max_lum, lum)
	if max_lum - min_lum < 0.02:
		printerr("  [%s] Albedo chapado sem variação real (delta=%.4f)." % [label, max_lum - min_lum])
		return false

	var rough: Image = maps["roughness"] as Image
	var min_r: float = 1.0
	var max_r: float = 0.0
	for y: int in range(expected_size):
		for x: int in range(expected_size):
			var r_val: float = rough.get_pixel(x, y).r
			min_r = minf(min_r, r_val)
			max_r = maxf(max_r, r_val)
	if max_r - min_r < 0.03:
		printerr("  [%s] Roughness chapado sem variação real (delta=%.4f)." % [label, max_r - min_r])
		return false

	var normal_img: Image = maps["normal"] as Image
	for y: int in range(expected_size):
		for x: int in range(expected_size):
			var n_col: Color = normal_img.get_pixel(x, y)
			if n_col.b <= 0.5:
				printerr("  [%s] Normal inválida com canal Z/B <= 0.5 em (%d,%d): %.4f." % [label, x, y, n_col.b])
				return false

	return true


func test_bakery_determinism_and_preset_distinction() -> bool:
	var desk_a: Dictionary = ProceduralTextureBakery.bake_wood_maps("desk_wood", 101, FAST_TEX_SIZE)
	var desk_b: Dictionary = ProceduralTextureBakery.bake_wood_maps("desk_wood", 101, FAST_TEX_SIZE)
	var shelf: Dictionary = ProceduralTextureBakery.bake_wood_maps("shelf_wood", 101, FAST_TEX_SIZE)
	if not _maps_equal(desk_a, desk_b):
		printerr("  bake_wood_maps não determinístico para mesma seed/preset.")
		return false
	if _maps_equal(desk_a, shelf):
		printerr("  desk_wood e shelf_wood deveriam gerar mapas distintos.")
		return false

	var col: Color = Color(0.24, 0.15, 0.10, 1.0)
	var leather_a: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("leather", col, 202, FAST_TEX_SIZE)
	var leather_b: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("leather", col, 202, FAST_TEX_SIZE)
	var linen: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("linen", col, 202, FAST_TEX_SIZE)
	var matte: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("matte_board", col, 202, FAST_TEX_SIZE)
	if not _maps_equal(leather_a, leather_b):
		printerr("  bake_book_cover_maps não determinístico para mesma seed/estilo.")
		return false
	if _maps_equal(leather_a, linen) or _maps_equal(leather_a, matte) or _maps_equal(linen, matte):
		printerr("  Estilos leather, linen e matte_board deveriam gerar mapas distintos.")
		return false

	var open_p: Dictionary = ProceduralTextureBakery.bake_paper_maps("open_page", 303, FAST_TEX_SIZE)
	var edge_p: Dictionary = ProceduralTextureBakery.bake_paper_maps("page_edges", 303, FAST_TEX_SIZE)
	if _maps_equal(open_p, edge_p):
		printerr("  open_page e page_edges deveriam gerar mapas distintos.")
		return false

	var metal_a: Dictionary = ProceduralTextureBakery.bake_brushed_metal_maps(Color(0.24, 0.20, 0.15, 1.0), 404, FAST_TEX_SIZE)
	var metal_b: Dictionary = ProceduralTextureBakery.bake_brushed_metal_maps(Color(0.24, 0.20, 0.15, 1.0), 404, FAST_TEX_SIZE)
	if not _maps_equal(metal_a, metal_b):
		printerr("  bake_brushed_metal_maps não determinístico.")
		return false

	return true


func test_map_quality_dimensions_variance_and_positive_normals() -> bool:
	var test_size: int = 48
	var bundles: Array[Dictionary] = [
		{"label": "desk_wood", "maps": ProceduralTextureBakery.bake_wood_maps("desk_wood", 101, test_size)},
		{"label": "shelf_wood", "maps": ProceduralTextureBakery.bake_wood_maps("shelf_wood", 131, test_size)},
		{"label": "leather", "maps": ProceduralTextureBakery.bake_book_cover_maps("leather", Color(0.25, 0.15, 0.10, 1.0), 202, test_size)},
		{"label": "linen", "maps": ProceduralTextureBakery.bake_book_cover_maps("linen", Color(0.14, 0.21, 0.24, 1.0), 215, test_size)},
		{"label": "matte_board", "maps": ProceduralTextureBakery.bake_book_cover_maps("matte_board", Color(0.20, 0.19, 0.17, 1.0), 229, test_size)},
		{"label": "open_page", "maps": ProceduralTextureBakery.bake_paper_maps("open_page", 303, test_size)},
		{"label": "page_edges", "maps": ProceduralTextureBakery.bake_paper_maps("page_edges", 337, test_size)},
		{"label": "brushed_metal", "maps": ProceduralTextureBakery.bake_brushed_metal_maps(Color(0.24, 0.20, 0.15, 1.0), 404, test_size)},
	]

	for entry: Dictionary in bundles:
		if not _validate_map_bundle(entry["maps"] as Dictionary, test_size, str(entry["label"])):
			return false
	return true


func test_bakery_safe_fallbacks_and_tex_size_clamp() -> bool:
	var shelf_ref: Dictionary = ProceduralTextureBakery.bake_wood_maps("shelf_wood", 101, FAST_TEX_SIZE)
	var wood_unknown: Dictionary = ProceduralTextureBakery.bake_wood_maps("madeira_alienigena", 101, FAST_TEX_SIZE)
	if not _maps_equal(shelf_ref, wood_unknown):
		printerr("  Preset desconhecido de madeira deveria cair em shelf_wood.")
		return false

	var base_col: Color = Color(0.22, 0.16, 0.14, 1.0)
	var matte_ref: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("matte_board", base_col, 202, FAST_TEX_SIZE)
	var cover_unknown: Dictionary = ProceduralTextureBakery.bake_book_cover_maps("estilo_invalido", base_col, 202, FAST_TEX_SIZE)
	if not _maps_equal(matte_ref, cover_unknown):
		printerr("  Estilo desconhecido de capa deveria cair em matte_board.")
		return false

	var open_ref: Dictionary = ProceduralTextureBakery.bake_paper_maps("open_page", 303, FAST_TEX_SIZE)
	var paper_unknown: Dictionary = ProceduralTextureBakery.bake_paper_maps("pergaminho_fake", 303, FAST_TEX_SIZE)
	if not _maps_equal(open_ref, paper_unknown):
		printerr("  Tipo desconhecido de papel deveria cair em open_page.")
		return false

	# tex_size inválido (<= 0 ou menor que MIN_TEX_SIZE) deve clampar para MIN_TEX_SIZE com segurança
	var clamped_zero: Dictionary = ProceduralTextureBakery.bake_wood_maps("desk_wood", 101, 0)
	var clamped_neg: Dictionary = ProceduralTextureBakery.bake_paper_maps("open_page", 303, -8)
	var clamped_small: Dictionary = ProceduralTextureBakery.bake_brushed_metal_maps(Color(0.24, 0.20, 0.15, 1.0), 404, 4)

	if not _validate_map_bundle(clamped_zero, ProceduralTextureBakery.MIN_TEX_SIZE, "clamp_zero"):
		return false
	if not _validate_map_bundle(clamped_neg, ProceduralTextureBakery.MIN_TEX_SIZE, "clamp_neg"):
		return false
	if not _validate_map_bundle(clamped_small, ProceduralTextureBakery.MIN_TEX_SIZE, "clamp_small"):
		return false

	return true


func test_factory_material_properties_cache_reuse_and_clear() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()

	var desk_1: StandardMaterial3D = factory.get_wood_material("desk_wood", FAST_TEX_SIZE)
	var desk_2: StandardMaterial3D = factory.get_wood_material("desk_wood", FAST_TEX_SIZE)
	var shelf_1: StandardMaterial3D = factory.get_wood_material("shelf_wood", FAST_TEX_SIZE)
	var shelf_fallback: StandardMaterial3D = factory.get_wood_material("nao_existe", FAST_TEX_SIZE)
	var paper_1: StandardMaterial3D = factory.get_paper_material("open_page", FAST_TEX_SIZE)
	var paper_2: StandardMaterial3D = factory.get_paper_material("open_page", FAST_TEX_SIZE)
	var metal_1: StandardMaterial3D = factory.get_lamp_metal_material(FAST_TEX_SIZE)
	var metal_2: StandardMaterial3D = factory.get_lamp_metal_material(FAST_TEX_SIZE)

	if desk_1 != desk_2 or shelf_1 != shelf_fallback or paper_1 != paper_2 or metal_1 != metal_2:
		printerr("  Cache da fábrica não reutilizou instâncias idênticas de StandardMaterial3D.")
		return false
	if desk_1 == shelf_1:
		printerr("  desk_wood e shelf_wood não deveriam compartilhar a mesma instância.")
		return false

	for mat: StandardMaterial3D in [desk_1, shelf_1, paper_1, metal_1]:
		if mat == null or mat.albedo_texture == null or mat.roughness_texture == null or mat.normal_texture == null:
			printerr("  StandardMaterial3D sem uma das texturas PBR obrigatórias.")
			return false
		if not mat.normal_enabled:
			printerr("  normal_enabled deveria estar true.")
			return false
		if mat.normal_scale < 0.25 or mat.normal_scale > 0.55:
			printerr("  normal_scale fora da faixa sutil [0.25, 0.55]: %.3f" % mat.normal_scale)
			return false
		if mat.roughness_texture_channel != BaseMaterial3D.TEXTURE_CHANNEL_RED:
			printerr("  roughness_texture_channel inesperado.")
			return false

	if factory.get_cache_size() != 4:
		printerr("  Esperado 4 entradas em cache, obtido %d." % factory.get_cache_size())
		return false

	factory.clear_cache()
	if factory.get_cache_size() != 0:
		printerr("  clear_cache() não zerou o cache.")
		return false

	var desk_after_clear: StandardMaterial3D = factory.get_wood_material("desk_wood", FAST_TEX_SIZE)
	if desk_after_clear == desk_1 or desk_after_clear == null:
		printerr("  Após clear_cache(), deveria recriar nova instância válida.")
		return false

	return true


func test_book_cover_variants_sober_palette_and_pool_cap() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var distinct_materials: Dictionary = {}
	var valid_styles: Array[String] = [
		ProceduralTextureBakery.COVER_STYLE_LEATHER,
		ProceduralTextureBakery.COVER_STYLE_LINEN,
		ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
	]

	for i: int in range(50):
		var book_key: String = "src_book_volume_%03d" % i
		var var_a: Dictionary = ProceduralMaterialFactory.resolve_book_cover_variant(book_key)
		var var_b: Dictionary = ProceduralMaterialFactory.resolve_book_cover_variant(book_key)

		if int(var_a["variant_index"]) != int(var_b["variant_index"]) or str(var_a["style"]) != str(var_b["style"]):
			printerr("  resolve_book_cover_variant não determinístico para '%s'." % book_key)
			return false

		var v_idx: int = int(var_a["variant_index"])
		if v_idx < 0 or v_idx >= ProceduralMaterialFactory.BOOK_VARIANT_COUNT:
			printerr("  variant_index fora de 0..7: %d" % v_idx)
			return false
		if not valid_styles.has(str(var_a["style"])):
			printerr("  Estilo inválido na variante: '%s'" % str(var_a["style"]))
			return false

		var col: Color = var_a["base_color"] as Color
		if col.v > 0.45 or col.s > 0.72:
			printerr("  Cor fora da paleta sóbria de biblioteca escura (s=%.2f v=%.2f)." % [col.s, col.v])
			return false

		var mat: StandardMaterial3D = factory.get_book_cover_material(book_key, FAST_TEX_SIZE)
		if mat == null or mat.albedo_texture == null or mat.roughness_texture == null or mat.normal_texture == null:
			printerr("  Material de capa inválido para '%s'." % book_key)
			return false
		distinct_materials[mat.get_instance_id()] = true

	if distinct_materials.size() > ProceduralMaterialFactory.BOOK_VARIANT_COUNT:
		printerr("  Pool de capas excedeu o limite de 8 materiais distintos: %d." % distinct_materials.size())
		return false
	if distinct_materials.size() < 4:
		printerr("  Distribuição de hash muito concentrada para 50 livros: apenas %d variantes." % distinct_materials.size())
		return false

	factory.clear_cache()
	if factory.get_cache_size() != 0:
		printerr("  clear_cache() não limpou pool de capas.")
		return false

	return true


func test_async_prewarm_populates_cache_deterministically_and_cleans_up() -> bool:
	var prewarm_size: int = 64
	var expected_total: int = 1 + ProceduralMaterialFactory.BOOK_VARIANT_COUNT + 2

	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	if factory.is_prewarm_ready() or not is_equal_approx(factory.get_prewarm_progress(), 0.0):
		printerr("  Estado inicial de prewarm inválido.")
		return false

	factory.start_prewarm_library_assets(prewarm_size, prewarm_size, prewarm_size)
	# Idempotência enquanto em execução
	factory.start_prewarm_library_assets(prewarm_size, prewarm_size, prewarm_size)

	var deadline_ms: int = Time.get_ticks_msec() + 10000
	var done: bool = false
	while Time.get_ticks_msec() < deadline_ms:
		var prog: float = factory.get_prewarm_progress()
		if prog < 0.0 or prog > 1.0:
			printerr("  get_prewarm_progress() fora de [0, 1]: %.3f" % prog)
			factory.shutdown_prewarm()
			return false
		done = factory.poll_prewarm_step(2)
		if done:
			break
		OS.delay_msec(2)

	if not done or not factory.is_prewarm_ready() or not is_equal_approx(factory.get_prewarm_progress(), 1.0):
		printerr("  Prewarm não concluiu dentro do timeout (done=%s ready=%s prog=%.3f)." % [str(done), str(factory.is_prewarm_ready()), factory.get_prewarm_progress()])
		factory.shutdown_prewarm()
		return false

	if factory.get_cache_size() != expected_total:
		printerr("  Esperado %d materiais no cache após prewarm, obtido %d." % [expected_total, factory.get_cache_size()])
		factory.clear_cache()
		return false

	# Idempotência após conclusão
	factory.start_prewarm_library_assets(prewarm_size, prewarm_size, prewarm_size)
	if not factory.is_prewarm_ready() or not factory.poll_prewarm_step(1) or factory.get_cache_size() != expected_total:
		printerr("  Chamada repetida após conclusão quebrou idempotência do prewarm.")
		factory.clear_cache()
		return false

	# Verifica reúso exato no cache (zero novas entradas) e propriedades PBR/mipmaps
	var shelf_mat: StandardMaterial3D = factory.get_wood_material("shelf_wood", prewarm_size)
	var shelf_mat_2: StandardMaterial3D = factory.get_wood_material("shelf_wood", prewarm_size)
	var edges_mat: StandardMaterial3D = factory.get_paper_material("page_edges", prewarm_size)
	var page_mat: StandardMaterial3D = factory.get_paper_material("paper_page", prewarm_size)
	var open_mat: StandardMaterial3D = factory.get_paper_material("open_page", prewarm_size)

	if shelf_mat == null or shelf_mat != shelf_mat_2 or edges_mat == null or page_mat == null or page_mat != open_mat:
		printerr("  Getters não reutilizaram materiais pré-aquecidos de madeira/papel.")
		factory.clear_cache()
		return false

	var cover_keys_by_slot: Dictionary = {}
	for i: int in range(200):
		var key: String = "prewarm_cover_probe_%03d" % i
		var v_idx: int = int(ProceduralMaterialFactory.resolve_book_cover_variant(key)["variant_index"])
		if not cover_keys_by_slot.has(v_idx):
			cover_keys_by_slot[v_idx] = key
		if cover_keys_by_slot.size() >= ProceduralMaterialFactory.BOOK_VARIANT_COUNT:
			break

	if cover_keys_by_slot.size() < ProceduralMaterialFactory.BOOK_VARIANT_COUNT:
		printerr("  Não foi possível localizar chaves para todos os %d slots de capa." % ProceduralMaterialFactory.BOOK_VARIANT_COUNT)
		factory.clear_cache()
		return false

	var mats_to_validate: Array[StandardMaterial3D] = [shelf_mat, edges_mat, page_mat]
	for slot_idx: int in range(ProceduralMaterialFactory.BOOK_VARIANT_COUNT):
		var key: String = str(cover_keys_by_slot[slot_idx])
		var cover_1: StandardMaterial3D = factory.get_book_cover_material(key, prewarm_size)
		var cover_2: StandardMaterial3D = factory.get_book_cover_material(key, prewarm_size)
		if cover_1 == null or cover_1 != cover_2:
			printerr("  Capa pré-aquecida inválida ou não reutilizada no slot %d." % slot_idx)
			factory.clear_cache()
			return false
		mats_to_validate.append(cover_1)

	if factory.get_cache_size() != expected_total:
		printerr("  Getters criaram novas entradas além do cache pré-aquecido (%d != %d)." % [factory.get_cache_size(), expected_total])
		factory.clear_cache()
		return false

	for mat: StandardMaterial3D in mats_to_validate:
		if not mat.vertex_color_use_as_albedo or mat.vertex_color_is_srgb:
			printerr("  Material pré-aquecido sem vertex_color_use_as_albedo linear.")
			factory.clear_cache()
			return false
		if mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
			printerr("  Material pré-aquecido sem filtro anisotrópico com mipmaps.")
			factory.clear_cache()
			return false
		if not mat.normal_enabled or mat.normal_scale < 0.25 or mat.normal_scale > 0.541:
			printerr("  Material pré-aquecido com normal_scale fora de [0.25, 0.54]: %.4f" % mat.normal_scale)
			factory.clear_cache()
			return false
		for tex: Texture2D in [mat.albedo_texture, mat.roughness_texture, mat.normal_texture]:
			if tex == null or tex.get_width() != prewarm_size or tex.get_height() != prewarm_size:
				printerr("  Dimensão de textura pré-aquecida divergente de %d." % prewarm_size)
				factory.clear_cache()
				return false
			if not _texture_has_mipmaps(tex):
				printerr("  Textura pré-aquecida sem mipmaps ativos.")
				factory.clear_cache()
				return false

	# Paridade determinística entre material pré-aquecido assincronamente e síncrono (aceitando S3TC em albedo/normal)
	var sync_factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var sync_shelf: StandardMaterial3D = sync_factory.get_wood_material("shelf_wood", prewarm_size)
	var sync_edges: StandardMaterial3D = sync_factory.get_paper_material("page_edges", prewarm_size)
	var shelf_img_a: Image = shelf_mat.albedo_texture.get_image()
	var shelf_img_b: Image = sync_shelf.albedo_texture.get_image()
	var shelf_rough_a: Image = shelf_mat.roughness_texture.get_image()
	var shelf_rough_b: Image = sync_shelf.roughness_texture.get_image()
	var edges_img_a: Image = edges_mat.normal_texture.get_image()
	var edges_img_b: Image = sync_edges.normal_texture.get_image()
	sync_factory.clear_cache()

	if not _images_parity_ok(shelf_img_a, shelf_img_b, 0.04):
		printerr("  Albedo de shelf_wood pré-aquecido divergiu do bake síncrono.")
		factory.clear_cache()
		return false
	if shelf_rough_a == null or shelf_rough_b == null or shelf_rough_a.get_data() != shelf_rough_b.get_data():
		printerr("  Roughness R8 de shelf_wood pré-aquecido divergiu do bake síncrono.")
		factory.clear_cache()
		return false
	if not _images_parity_ok(edges_img_a, edges_img_b, 0.04):
		printerr("  Normal de page_edges pré-aquecido divergiu do bake síncrono.")
		factory.clear_cache()
		return false

	# Limpeza via shutdown_prewarm() + clear_cache() e cancelamento seguro em voo
	factory.shutdown_prewarm()
	factory.clear_cache()
	if factory.get_cache_size() != 0 or factory.is_prewarm_ready() or not is_equal_approx(factory.get_prewarm_progress(), 0.0):
		printerr("  shutdown_prewarm() + clear_cache() não resetaram o estado corretamente.")
		return false

	factory.start_prewarm_library_assets(prewarm_size, prewarm_size, prewarm_size)
	factory.shutdown_prewarm()
	if factory.is_prewarm_ready():
		printerr("  shutdown_prewarm() imediato deveria cancelar e manter is_prewarm_ready() == false.")
		return false

	return true