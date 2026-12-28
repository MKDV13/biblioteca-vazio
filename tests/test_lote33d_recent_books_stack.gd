class_name TestLote33dRecentBooksStack
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_binding_micro_texture_maps_quality_and_budget", "callable": Callable(self, "test_binding_micro_texture_maps_quality_and_budget")},
		{"name": "test_binding_micro_texture_cache_and_bound_cover_materials", "callable": Callable(self, "test_binding_micro_texture_cache_and_bound_cover_materials")},
		{"name": "test_recent_books_stack_identity_fallback_deduplication_and_limit", "callable": Callable(self, "test_recent_books_stack_identity_fallback_deduplication_and_limit")},
		{"name": "test_recent_books_scene_pick_and_clear_teardown", "callable": Callable(self, "test_recent_books_scene_pick_and_clear_teardown")},
	]


func _channel_range(image: Image, channel: int) -> Vector2:
	var min_value: float = INF
	var max_value: float = -INF
	for y: int in range(image.get_height()):
		for x: int in range(image.get_width()):
			var pixel: Color = image.get_pixel(x, y)
			var value: float = pixel.r if channel == 0 else (pixel.g if channel == 1 else pixel.b)
			min_value = minf(min_value, value)
			max_value = maxf(max_value, value)
	return Vector2(min_value, max_value)


func _valid_color_channels(color: Color) -> bool:
	for channel: float in [color.r, color.g, color.b, color.a]:
		if is_nan(channel) or is_inf(channel):
			return false
	return color.r >= 0.08 and color.r <= 0.85 \
		and color.g >= 0.08 and color.g <= 0.85 \
		and color.b >= 0.08 and color.b <= 0.85 \
		and is_equal_approx(color.a, 1.0)


func test_binding_micro_texture_maps_quality_and_budget() -> bool:
	var expected_styles: Array[String] = [
		ProceduralTextureBakery.COVER_STYLE_LINEN,
		ProceduralTextureBakery.COVER_STYLE_LEATHER,
		ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD,
	]
	if ProceduralTextureBakery.normalize_binding_micro_style("linen") != ProceduralTextureBakery.COVER_STYLE_LINEN \
		or ProceduralTextureBakery.normalize_binding_micro_style("leather") != ProceduralTextureBakery.COVER_STYLE_LEATHER \
		or ProceduralTextureBakery.normalize_binding_micro_style("matte_board") != ProceduralTextureBakery.COVER_STYLE_MATTE_BOARD \
		or ProceduralTextureBakery.normalize_binding_micro_style("invalid_style") != ProceduralTextureBakery.COVER_STYLE_LINEN \
		or ProceduralTextureBakery.normalize_binding_micro_style("") != ProceduralTextureBakery.COVER_STYLE_LINEN:
		printerr("  [33D] normalize_binding_micro_style não resolveu estilos ou fallback.")
		return false

	var requested_size: int = ProceduralTextureBakery.BINDING_GRAIN_MAX_TEX_SIZE + 128
	for style: String in expected_styles:
		var maps: Dictionary = ProceduralTextureBakery.bake_binding_micro_texture_maps(style, -1, requested_size)
		var albedo: Image = maps.get("albedo", null) as Image
		var roughness: Image = maps.get("roughness", null) as Image
		var normal: Image = maps.get("normal", null) as Image
		if albedo == null or roughness == null or normal == null:
			printerr("  [33D/%s] Um ou mais mapas de microtextura estão ausentes." % style)
			return false

		var max_size: int = ProceduralTextureBakery.BINDING_GRAIN_MAX_TEX_SIZE
		for map_entry: Array in [["albedo", albedo], ["roughness", roughness], ["normal", normal]]:
			var map_name: String = str(map_entry[0])
			var image: Image = map_entry[1] as Image
			if image.get_width() != max_size or image.get_height() != max_size:
				printerr("  [33D/%s] %s excedeu o teto de %dx%d: %dx%d." % [
					style, map_name, max_size, max_size, image.get_width(), image.get_height(),
				])
				return false
			if image.is_compressed():
				printerr("  [33D/%s] %s foi comprimido." % [style, map_name])
				return false
			if not image.has_mipmaps():
				printerr("  [33D/%s] %s não possui mipmaps." % [style, map_name])
				return false

		if albedo.get_format() != Image.FORMAT_RGBA8:
			printerr("  [33D/%s] Albedo deveria ser FORMAT_RGBA8." % style)
			return false
		if roughness.get_format() != Image.FORMAT_R8:
			printerr("  [33D/%s] Roughness deveria ser FORMAT_R8." % style)
			return false
		if normal.get_format() != Image.FORMAT_RGBA8:
			printerr("  [33D/%s] Normal deveria ser FORMAT_RGBA8." % style)
			return false

		var albedo_range: Vector2 = _channel_range(albedo, 0)
		var roughness_range: Vector2 = _channel_range(roughness, 0)
		var normal_r_range: Vector2 = _channel_range(normal, 0)
		var normal_g_range: Vector2 = _channel_range(normal, 1)
		var normal_b_range: Vector2 = _channel_range(normal, 2)
		if albedo_range.y - albedo_range.x < 0.01:
			printerr("  [33D/%s] Albedo sem variação real de pixels." % style)
			return false
		if roughness_range.y - roughness_range.x < 0.01:
			printerr("  [33D/%s] Roughness sem variação real de pixels." % style)
			return false
		if maxf(
			normal_r_range.y - normal_r_range.x,
			maxf(normal_g_range.y - normal_g_range.x, normal_b_range.y - normal_b_range.x)
		) < 0.01:
			printerr("  [33D/%s] Mapa normal sem variação real de pixels." % style)
			return false
	return true


func test_binding_micro_texture_cache_and_bound_cover_materials() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	factory.clear_cache()
	var textures: Dictionary = factory.get_binding_micro_textures(ProceduralTextureBakery.COVER_STYLE_LINEN, 64)
	var albedo_tex: ImageTexture = textures.get("albedo", null) as ImageTexture
	var roughness_tex: ImageTexture = textures.get("roughness", null) as ImageTexture
	var normal_tex: ImageTexture = textures.get("normal", null) as ImageTexture
	if albedo_tex == null or roughness_tex == null or normal_tex == null:
		printerr("  [33D] Cache de microtextura não retornou todas as ImageTexture.")
		factory.clear_cache()
		return false
	var initial_cache_size: int = factory.get_binding_micro_texture_cache_size()
	if initial_cache_size != 1:
		printerr("  [33D] Uma única solicitação deveria criar uma entrada de microtextura, obtido %d." % initial_cache_size)
		factory.clear_cache()
		return false

	var material_a: StandardMaterial3D = factory.get_bound_cover_material(Color(0.20, 0.10, 0.08), "linen", 64)
	var material_b: StandardMaterial3D = factory.get_bound_cover_material(Color(0.08, 0.22, 0.16), "linen", 64)
	var recent_material: StandardMaterial3D = factory.get_recent_book_cover_material(
		"recent_33d",
		"#37624D",
		64,
		"linen"
	)
	if material_a == null or material_b == null or recent_material == null:
		printerr("  [33D] Uma chamada de material de capa retornou null.")
		factory.clear_cache()
		return false
	if factory.get_binding_micro_texture_cache_size() != initial_cache_size:
		printerr("  [33D] Pedidos da mesma textura por capas diferentes aumentaram o cache.")
		factory.clear_cache()
		return false

	for material: StandardMaterial3D in [material_a, material_b, recent_material]:
		if material.albedo_texture != albedo_tex \
			or material.roughness_texture != roughness_tex \
			or material.normal_texture != normal_tex:
			printerr("  [33D] Materiais não reutilizam as mesmas instâncias de microtextura.")
			factory.clear_cache()
			return false
		if not is_equal_approx(material.metallic, 0.0):
			printerr("  [33D] Capa encadernada deveria ter metallic == 0.0.")
			factory.clear_cache()
			return false
		if material.normal_scale < 0.0 or material.normal_scale > 0.5 \
			or material.metallic_specular < 0.0 or material.metallic_specular > 0.35:
			printerr("  [33D] normal_scale/metallic_specular fora dos limites contidos.")
			factory.clear_cache()
			return false
		if material.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
			printerr("  [33D] Material de capa sem filtro anisotrópico com mipmaps.")
			factory.clear_cache()
			return false
	if not (albedo_tex.has_mipmaps() or albedo_tex.get_image().has_mipmaps()) \
		or not (roughness_tex.has_mipmaps() or roughness_tex.get_image().has_mipmaps()) \
		or not (normal_tex.has_mipmaps() or normal_tex.get_image().has_mipmaps()):
		printerr("  [33D] ImageTexture de capa deveria preservar os mipmaps.")
		factory.clear_cache()
		return false

	var extreme_colors: Array[Color] = [
		Color.BLACK,
		Color.WHITE,
		Color(1.0, 0.0, 0.0, 1.0),
		Color(0.0, 1.0, 1.0, 1.0),
		Color(0.92, 0.12, 0.76, 1.0),
	]
	for raw_color: Color in extreme_colors:
		var calibrated: Color = ProceduralMaterialFactory.calibrate_cover_tint(raw_color)
		if not _valid_color_channels(calibrated):
			printerr("  [33D] calibrate_cover_tint produziu cor inválida para %s: %s." % [str(raw_color), str(calibrated)])
			factory.clear_cache()
			return false

	factory.clear_cache()
	if factory.get_binding_micro_texture_cache_size() != 0:
		printerr("  [33D] clear_cache não limpou o cache de microtexturas.")
		return false
	var rebuilt_material: StandardMaterial3D = factory.get_bound_cover_material(Color(0.20, 0.10, 0.08), "linen", 64)
	if rebuilt_material == null or rebuilt_material == material_a \
		or factory.get_binding_micro_texture_cache_size() != 1:
		printerr("  [33D] Chamada após clear_cache não reconstruiu material e textura.")
		factory.clear_cache()
		return false
	factory.clear_cache()
	return true


func _recent_entry(source_id: String, timestamp: int, title: String = "") -> Dictionary:
	return {
		"source_id": source_id,
		"title": title if not title.is_empty() else source_id,
		"book_key": "book_%s" % source_id,
		"page_count": 12,
		"dominant_color": "#42617A",
		"cover_style": ProceduralTextureBakery.COVER_STYLE_LINEN,
		"last_opened_at": timestamp,
	}


func test_recent_books_stack_identity_fallback_deduplication_and_limit() -> bool:
	var identity_a: Dictionary = LibraryVoidScene.resolve_recent_book_cover_identity(
		"book_33d_identity",
		"#6A3224",
		"leather"
	)
	var identity_b: Dictionary = LibraryVoidScene.resolve_recent_book_cover_identity(
		"book_33d_identity",
		"#6A3224",
		"leather"
	)
	if str(identity_a.get("style", "")) != ProceduralTextureBakery.COVER_STYLE_LEATHER \
		or identity_a.get("style") != identity_b.get("style") \
		or identity_a.get("color") != identity_b.get("color"):
		printerr("  [33D] Identidade de capa não é consistente e determinística.")
		return false

	var empty_entries: Array[Dictionary] = LibraryVoidScene.resolve_recent_books_stack_entries([])
	if empty_entries.size() != LibraryVoidScene.RECENT_BOOK_MIN_VISIBLE_VOLUMES:
		printerr("  [33D] Histórico vazio deveria completar exatamente %d volumes." % LibraryVoidScene.RECENT_BOOK_MIN_VISIBLE_VOLUMES)
		return false
	for fallback: Dictionary in empty_entries:
		if not bool(fallback.get("is_fallback", false)):
			printerr("  [33D] Volume de histórico vazio deveria estar marcado como fallback.")
			return false

	var partial_entries: Array[Dictionary] = LibraryVoidScene.resolve_recent_books_stack_entries([
		_recent_entry("partial_real", 100, "Livro real"),
	])
	if partial_entries.size() != LibraryVoidScene.RECENT_BOOK_MIN_VISIBLE_VOLUMES \
		or not bool(partial_entries[0].get("is_fallback", false)) \
		or bool(partial_entries[1].get("is_fallback", true)) \
		or str(partial_entries[1].get("source_id", "")) != "partial_real":
		printerr("  [33D] Histórico parcial deveria ter fallback na base e livro real no topo.")
		return false

	var deduped_entries: Array[Dictionary] = LibraryVoidScene.resolve_recent_books_stack_entries([
		_recent_entry("book_a", 10, "A antigo"),
		_recent_entry("book_b", 30, "B"),
		_recent_entry("book_a", 50, "A recente"),
		_recent_entry("book_c", 40, "C"),
	])
	var deduped_ids: Array[String] = []
	var deduped_a_title: String = ""
	for entry: Dictionary in deduped_entries:
		var source_id: String = str(entry.get("source_id", ""))
		if deduped_ids.has(source_id):
			printerr("  [33D] Livro duplicado permaneceu na pilha: %s." % source_id)
			return false
		deduped_ids.append(source_id)
		if source_id == "book_a":
			deduped_a_title = str(entry.get("title", ""))
	if deduped_ids != ["book_b", "book_c", "book_a"] or deduped_a_title != "A recente":
		printerr("  [33D] Deduplicação não preservou última ocorrência e ordem base→topo: %s." % str(deduped_ids))
		return false

	var six_recent: Array[Dictionary] = []
	for index: int in range(1, 7):
		six_recent.append(_recent_entry("recent_%d" % index, index * 10))
	var limited_entries: Array[Dictionary] = LibraryVoidScene.resolve_recent_books_stack_entries(six_recent)
	if limited_entries.size() != LibraryVoidScene.RECENT_BOOK_MAX_VISIBLE_VOLUMES:
		printerr("  [33D] Histórico grande deveria limitar a %d volumes." % LibraryVoidScene.RECENT_BOOK_MAX_VISIBLE_VOLUMES)
		return false
	var limited_ids: Array[String] = []
	for entry: Dictionary in limited_entries:
		if bool(entry.get("is_fallback", true)):
			printerr("  [33D] Pilha com histórico acima do mínimo não deveria conter fallback.")
			return false
		limited_ids.append(str(entry.get("source_id", "")))
	if limited_ids != ["recent_3", "recent_4", "recent_5", "recent_6"]:
		printerr("  [33D] Limite não preservou os quatro livros mais recentes com o mais novo no topo: %s." % str(limited_ids))
		return false
	return true


func test_recent_books_scene_pick_and_clear_teardown() -> bool:
	var orphan_count_before: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	var scene: LibraryVoidScene = LibraryVoidScene.new()
	var stack_root: Node3D = Node3D.new()
	var book_node: MeshInstance3D = MeshInstance3D.new()
	scene.add_child(stack_root)
	scene._recent_books_craft_root = stack_root
	stack_root.add_child(book_node)
	scene._recent_books_craft_nodes.append(book_node)

	var miss: Dictionary = scene._pick_recent_book_world(Vector3.ZERO, Vector3.FORWARD)
	if bool(miss.get("hit", true)):
		printerr("  [33D] Picking deveria falhar quando não há entradas na pilha.")
		scene.free()
		return false
	scene._clear_recent_books_craft(true)
	var cleared: bool = not is_instance_valid(book_node) and stack_root.get_child_count() == 0
	scene.free()
	if not cleared:
		printerr("  [33D] _clear_recent_books_craft(true) não liberou os nós da pilha.")
		return false

	var orphan_count_after: int = int(Performance.get_monitor(Performance.OBJECT_ORPHAN_NODE_COUNT))
	if orphan_count_after > orphan_count_before:
		printerr("  [33D] Teardown deixou nós órfãos: %d -> %d." % [orphan_count_before, orphan_count_after])
		return false
	return true
