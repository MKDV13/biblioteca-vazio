class_name TestProceduralAtmosphereProfile
extends RefCounted

const FAST_TEX_SIZE: int = 32


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_floor_wood_determinism_distinction_quality_and_cache", "callable": Callable(self, "test_floor_wood_determinism_distinction_quality_and_cache")},
		{"name": "test_floor_wood_default_512_mipmaps_anisotropic_and_normal_scale", "callable": Callable(self, "test_floor_wood_default_512_mipmaps_anisotropic_and_normal_scale")},
		{"name": "test_floor_wood_bevel_grooves_ao_and_normal_deviations", "callable": Callable(self, "test_floor_wood_bevel_grooves_ao_and_normal_deviations")},
		{"name": "test_dust_particle_image_falloff_and_material_cache", "callable": Callable(self, "test_dust_particle_image_falloff_and_material_cache")},
		{"name": "test_shelf_book_jitter_determinism_bounds_and_tilt_guard", "callable": Callable(self, "test_shelf_book_jitter_determinism_bounds_and_tilt_guard")},
		{"name": "test_book_thud_profile_monotonicity_and_clamps", "callable": Callable(self, "test_book_thud_profile_monotonicity_and_clamps")},
		{"name": "test_postit_foley_profile_actions_and_fallback", "callable": Callable(self, "test_postit_foley_profile_actions_and_fallback")},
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


func test_floor_wood_determinism_distinction_quality_and_cache() -> bool:
	var floor_a: Dictionary = ProceduralTextureBakery.bake_wood_maps("floor_wood", 163, FAST_TEX_SIZE)
	var floor_b: Dictionary = ProceduralTextureBakery.bake_wood_maps("floor_wood", 163, FAST_TEX_SIZE)
	var desk: Dictionary = ProceduralTextureBakery.bake_wood_maps("desk_wood", 163, FAST_TEX_SIZE)
	var shelf: Dictionary = ProceduralTextureBakery.bake_wood_maps("shelf_wood", 163, FAST_TEX_SIZE)

	if not _maps_equal(floor_a, floor_b):
		printerr("  floor_wood não foi determinístico para mesma seed.")
		return false
	if _maps_equal(floor_a, desk) or _maps_equal(floor_a, shelf):
		printerr("  floor_wood deveria gerar mapas distintos de desk_wood e shelf_wood.")
		return false

	# Verifica madeira escura, contraste real de roughness e normais válidas (Z > 0.5)
	var albedo: Image = floor_a["albedo"] as Image
	var rough: Image = floor_a["roughness"] as Image
	var normal_img: Image = floor_a["normal"] as Image
	var min_lum: float = 1.0
	var max_lum: float = 0.0
	var min_rough: float = 1.0
	var max_rough: float = 0.0
	var rough_sum: float = 0.0

	for y: int in range(FAST_TEX_SIZE):
		for x: int in range(FAST_TEX_SIZE):
			var c: Color = albedo.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			min_lum = minf(min_lum, lum)
			max_lum = maxf(max_lum, lum)
			var r_val: float = rough.get_pixel(x, y).r
			min_rough = minf(min_rough, r_val)
			max_rough = maxf(max_rough, r_val)
			rough_sum += r_val
			if normal_img.get_pixel(x, y).b <= 0.5:
				printerr("  Normal inválida em floor_wood (%d,%d)." % [x, y])
				return false

	var avg_rough: float = rough_sum / float(FAST_TEX_SIZE * FAST_TEX_SIZE)
	if max_lum - min_lum < 0.03:
		printerr("  floor_wood com albedo chapado (delta=%.4f)." % [max_lum - min_lum])
		return false
	if avg_rough < 0.50 or avg_rough > 0.92 or max_rough < 0.94 or min_rough > 0.74:
		printerr("  Roughness de floor_wood fora da faixa acetinado/fresta (min=%.3f max=%.3f avg=%.3f)." % [min_rough, max_rough, avg_rough])
		return false

	# Cache, triplanar e clear_cache() na fábrica
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var mat_1: StandardMaterial3D = factory.get_wood_material("floor_wood", FAST_TEX_SIZE)
	var mat_2: StandardMaterial3D = factory.get_wood_material("  FLOOR_WOOD ", FAST_TEX_SIZE)
	var mat_shelf: StandardMaterial3D = factory.get_wood_material("shelf_wood", FAST_TEX_SIZE)

	if mat_1 == null or mat_1 != mat_2 or mat_1 == mat_shelf:
		printerr("  Cache/distinção de floor_wood falhou na fábrica.")
		return false
	if mat_1.uv1_triplanar or mat_1.uv1_world_triplanar or mat_1.uv1_scale.x <= 1.0:
		printerr("  Material floor_wood deveria usar mapeamento planar (uv1_triplanar=false, uv1_scale.x > 1.0).")
		return false
	if mat_1.albedo_texture == null or mat_1.roughness_texture == null or mat_1.normal_texture == null:
		printerr("  Material floor_wood sem texturas PBR obrigatórias.")
		return false

	factory.clear_cache()
	if factory.get_cache_size() != 0:
		printerr("  clear_cache() não limpou floor_wood.")
		return false
	var mat_3: StandardMaterial3D = factory.get_wood_material("floor_wood", FAST_TEX_SIZE)
	if mat_3 == null or mat_3 == mat_1:
		printerr("  Após clear_cache(), floor_wood deveria recriar nova instância.")
		return false

	return true


func test_floor_wood_default_512_mipmaps_anisotropic_and_normal_scale() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var floor_default: StandardMaterial3D = factory.get_wood_material("floor_wood")
	var floor_64: StandardMaterial3D = factory.get_wood_material("floor_wood", 64)
	var shelf_default: StandardMaterial3D = factory.get_wood_material("shelf_wood")

	if floor_default == null or floor_64 == null or shelf_default == null:
		printerr("  Fábrica retornou material nulo.")
		return false

	for tex: Texture2D in [floor_default.albedo_texture, floor_default.roughness_texture, floor_default.normal_texture]:
		if tex == null:
			printerr("  Textura PBR ausente no floor_wood padrão.")
			return false
		if tex.get_width() != 512 or tex.get_height() != 512:
			printerr("  floor_wood sem tex_size explícito deveria assar em 512x512, obtido %dx%d." % [tex.get_width(), tex.get_height()])
			return false
		if not (tex.has_mipmaps() or (tex.get_image() != null and tex.get_image().has_mipmaps())):
			printerr("  Textura de floor_wood deveria ter mipmaps ativos (has_mipmaps() == true).")
			return false

	if floor_default.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
		printerr("  floor_wood deveria usar TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC.")
		return false

	if floor_default.normal_scale < 0.85 or floor_default.normal_scale > 1.15:
		printerr("  normal_scale de floor_wood fora de [0.85, 1.15]: %.3f." % floor_default.normal_scale)
		return false
	if floor_default.normal_scale <= shelf_default.normal_scale:
		printerr("  normal_scale de floor_wood (%.3f) deveria ser maior que shelf_wood (%.3f)." % [floor_default.normal_scale, shelf_default.normal_scale])
		return false
	if floor_default.uv1_scale.x <= 0.50:
		printerr("  uv1_scale de floor_wood deveria aumentar repetição para tábuas estreitas: %s." % str(floor_default.uv1_scale))
		return false

	if floor_64.albedo_texture.get_width() != 64 or floor_64.albedo_texture.get_height() != 64:
		printerr("  get_wood_material('floor_wood', 64) deveria respeitar 64x64.")
		return false
	if not (floor_64.albedo_texture.has_mipmaps() or (floor_64.albedo_texture.get_image() != null and floor_64.albedo_texture.get_image().has_mipmaps())) or not (floor_64.normal_texture.has_mipmaps() or (floor_64.normal_texture.get_image() != null and floor_64.normal_texture.get_image().has_mipmaps())):
		printerr("  floor_wood em 64x64 também deveria gerar mipmaps.")
		return false

	if shelf_default.albedo_texture.get_width() != 256 or shelf_default.albedo_texture.get_height() != 256:
		printerr("  shelf_wood sem tex_size explícito deveria manter 256x256.")
		return false

	factory.clear_cache()
	return true


func test_floor_wood_bevel_grooves_ao_and_normal_deviations() -> bool:
	var test_size: int = 64
	var maps: Dictionary = ProceduralTextureBakery.bake_wood_maps("floor_wood", 163, test_size)
	var albedo: Image = maps.get("albedo", null) as Image
	var rough: Image = maps.get("roughness", null) as Image
	var normal_img: Image = maps.get("normal", null) as Image
	if albedo == null or rough == null or normal_img == null:
		return false

	var min_lum: float = 1.0
	var max_lum: float = 0.0
	var min_rough: float = 1.0
	var max_rough: float = 0.0
	var max_dev_x: float = 0.0
	var max_dev_y: float = 0.0
	var bevel_pixels: int = 0
	var dark_groove_pixels: int = 0
	var matte_groove_pixels: int = 0
	var satin_body_pixels: int = 0

	for y: int in range(test_size):
		for x: int in range(test_size):
			var c: Color = albedo.get_pixel(x, y)
			var lum: float = c.r * 0.299 + c.g * 0.587 + c.b * 0.114
			min_lum = minf(min_lum, lum)
			max_lum = maxf(max_lum, lum)
			if lum < 0.02:
				dark_groove_pixels += 1

			var r_val: float = rough.get_pixel(x, y).r
			min_rough = minf(min_rough, r_val)
			max_rough = maxf(max_rough, r_val)
			if r_val >= 0.94:
				matte_groove_pixels += 1
			elif r_val <= 0.72:
				satin_body_pixels += 1

			var n_col: Color = normal_img.get_pixel(x, y)
			if n_col.b <= 0.5:
				printerr("  Normal com canal Z/B <= 0.5 em (%d,%d): %.4f." % [x, y, n_col.b])
				return false
			var dev_x: float = absf(n_col.r - 0.5)
			var dev_y: float = absf(n_col.g - 0.5)
			max_dev_x = maxf(max_dev_x, dev_x)
			max_dev_y = maxf(max_dev_y, dev_y)
			if dev_x >= 0.12 or dev_y >= 0.12:
				bevel_pixels += 1

	if dark_groove_pixels == 0 or max_lum - min_lum < 0.04:
		printerr("  Contraste de frestas escuras/AO insuficiente (dark_px=%d delta_lum=%.4f)." % [dark_groove_pixels, max_lum - min_lum])
		return false
	if matte_groove_pixels == 0 or satin_body_pixels == 0 or max_rough - min_rough < 0.25:
		printerr("  Contraste de roughness entre frestas e tábuas insuficiente (min=%.3f max=%.3f matte=%d satin=%d)." % [min_rough, max_rough, matte_groove_pixels, satin_body_pixels])
		return false
	if max_dev_x < 0.15 or max_dev_y < 0.15 or bevel_pixels < 64:
		printerr("  Chanfro no Normal Map muito fraco (dev_x=%.3f dev_y=%.3f bevel_px=%d)." % [max_dev_x, max_dev_y, bevel_pixels])
		return false

	return true


func test_dust_particle_image_falloff_and_material_cache() -> bool:
	var dust_img: Image = ProceduralTextureBakery.bake_dust_particle_image(32)
	if dust_img == null or dust_img.is_empty():
		printerr("  bake_dust_particle_image retornou imagem vazia.")
		return false
	if dust_img.get_width() != 32 or dust_img.get_height() != 32 or dust_img.get_format() != Image.FORMAT_RGBA8:
		printerr("  Dimensão ou formato inesperado na partícula de poeira.")
		return false

	var center_alpha: float = dust_img.get_pixel(16, 16).a
	if center_alpha < 0.85:
		printerr("  Centro da partícula deveria ter alpha alto, obtido %.3f." % center_alpha)
		return false

	var border_samples: Array[Vector2i] = [
		Vector2i(0, 0),
		Vector2i(31, 0),
		Vector2i(0, 31),
		Vector2i(31, 31),
		Vector2i(16, 0),
		Vector2i(16, 31),
		Vector2i(0, 16),
		Vector2i(31, 16),
	]
	for pt: Vector2i in border_samples:
		var a: float = dust_img.get_pixel(pt.x, pt.y).a
		if a > 0.01:
			printerr("  Borda/canto (%d,%d) com alpha residual %.4f (risco de recorte quadrado)." % [pt.x, pt.y, a])
			return false

	# Clamp seguro para tex_size inválido
	var clamped_img: Image = ProceduralTextureBakery.bake_dust_particle_image(-4)
	if clamped_img == null or clamped_img.get_width() != ProceduralTextureBakery.MIN_TEX_SIZE:
		printerr("  Clamp de tex_size falhou em bake_dust_particle_image.")
		return false

	# Material cacheado e limpo por clear_cache()
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var m1: StandardMaterial3D = factory.get_dust_particle_material(32)
	var m2: StandardMaterial3D = factory.get_dust_particle_material(32)
	if m1 == null or m1 != m2:
		printerr("  get_dust_particle_material não reutilizou cache.")
		return false
	if m1.albedo_texture == null:
		printerr("  Material de poeira sem albedo_texture.")
		return false
	if m1.transparency != BaseMaterial3D.TRANSPARENCY_ALPHA or m1.shading_mode != BaseMaterial3D.SHADING_MODE_UNSHADED:
		printerr("  Material de poeira sem transparência alfa ou unshaded.")
		return false
	if m1.billboard_mode != BaseMaterial3D.BILLBOARD_PARTICLES or m1.depth_draw_mode != BaseMaterial3D.DEPTH_DRAW_DISABLED:
		printerr("  Material de poeira sem billboard_particles ou depth_draw_disabled.")
		return false
	if m1.albedo_color.a <= 0.0 or m1.albedo_color.a > 0.45:
		printerr("  Alpha sutil do material de poeira fora da faixa esperada: %.3f." % m1.albedo_color.a)
		return false

	factory.clear_cache()
	if factory.get_cache_size() != 0:
		printerr("  clear_cache() não limpou material de poeira.")
		return false
	var m3: StandardMaterial3D = factory.get_dust_particle_material(32)
	if m3 == null or m3 == m1:
		printerr("  Após clear_cache(), material de poeira deveria ser recriado.")
		return false

	return true


func test_shelf_book_jitter_determinism_bounds_and_tilt_guard() -> bool:
	var min_depth: float = 1.0
	var max_depth: float = -1.0
	var min_height: float = 2.0
	var max_height: float = 0.0
	var min_tilt: float = 10.0
	var max_tilt: float = -10.0

	for i: int in range(60):
		var key: String = "src_book_jitter_%03d" % i
		var no_tilt_a: Dictionary = ProceduralAtmosphereProfile.compute_shelf_book_jitter(key, false)
		var no_tilt_b: Dictionary = ProceduralAtmosphereProfile.compute_shelf_book_jitter(key, false)
		var with_tilt: Dictionary = ProceduralAtmosphereProfile.compute_shelf_book_jitter(key, true)

		if no_tilt_a != no_tilt_b:
			printerr("  compute_shelf_book_jitter não determinístico para '%s'." % key)
			return false

		var d: float = float(no_tilt_a.get("depth_offset", 99.0))
		var h: float = float(no_tilt_a.get("height_scale", 0.0))
		var t_off: float = float(no_tilt_a.get("tilt_deg", 99.0))
		var t_on: float = float(with_tilt.get("tilt_deg", 99.0))

		if d < -0.012001 or d > 0.012001:
			printerr("  depth_offset fora de [-0.012, +0.012]: %.5f" % d)
			return false
		if h < 0.949999 or h > 1.050001:
			printerr("  height_scale fora de [0.95, 1.05]: %.5f" % h)
			return false
		if not is_equal_approx(t_off, 0.0):
			printerr("  tilt_deg deveria ser 0.0 quando allow_tilt == false, obtido %.4f." % t_off)
			return false
		if t_on < -2.2001 or t_on > 2.2001:
			printerr("  tilt_deg fora de [-2.2, +2.2]: %.4f" % t_on)
			return false
		if not is_equal_approx(d, float(with_tilt.get("depth_offset", 0.0))) or not is_equal_approx(h, float(with_tilt.get("height_scale", 0.0))):
			printerr("  allow_tilt não deveria alterar depth_offset nem height_scale.")
			return false

		min_depth = minf(min_depth, d)
		max_depth = maxf(max_depth, d)
		min_height = minf(min_height, h)
		max_height = maxf(max_height, h)
		min_tilt = minf(min_tilt, t_on)
		max_tilt = maxf(max_tilt, t_on)

	if max_depth - min_depth < 0.012 or max_height - min_height < 0.05 or max_tilt - min_tilt < 2.0:
		printerr("  Distribuição de jitter muito estreita.")
		return false

	return true


func test_book_thud_profile_monotonicity_and_clamps() -> bool:
	var thin: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_profile(0.62)
	var medium: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_profile(1.25)
	var thick: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_profile(1.85)

	if not (float(thin["base_freq_hz"]) > float(medium["base_freq_hz"]) and float(medium["base_freq_hz"]) > float(thick["base_freq_hz"])):
		printerr("  base_freq_hz deveria diminuir conforme o livro engrossa.")
		return false
	if not (float(thin["decay_sec"]) < float(medium["decay_sec"]) and float(medium["decay_sec"]) < float(thick["decay_sec"])):
		printerr("  decay_sec deveria aumentar conforme o livro engrossa.")
		return false
	if not (float(thin["lowpass_hz"]) > float(medium["lowpass_hz"]) and float(medium["lowpass_hz"]) > float(thick["lowpass_hz"])):
		printerr("  lowpass_hz deveria fechar (diminuir) conforme o livro engrossa.")
		return false
	if not (float(thin["gain_scale"]) < float(medium["gain_scale"]) and float(medium["gain_scale"]) < float(thick["gain_scale"])):
		printerr("  gain_scale deveria aumentar conforme o livro engrossa.")
		return false

	# Clamps para valores extremos e negativos
	var neg: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_profile(-5.0)
	var at_min: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_profile(ProceduralAtmosphereProfile.THUD_MIN_THICKNESS)
	var huge: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_profile(99.0)
	var at_max: Dictionary = ProceduralAtmosphereProfile.compute_book_thud_profile(ProceduralAtmosphereProfile.THUD_MAX_THICKNESS)

	if neg != at_min or huge != at_max:
		printerr("  Clamp de thickness_factor falhou em compute_book_thud_profile.")
		return false
	if float(huge["gain_scale"]) > 1.0 or float(neg["gain_scale"]) <= 0.0:
		printerr("  gain_scale fora de headroom seguro (0..1].")
		return false

	return true


func test_postit_foley_profile_actions_and_fallback() -> bool:
	var attach: Dictionary = ProceduralAtmosphereProfile.compute_postit_foley_profile("attach")
	var detach: Dictionary = ProceduralAtmosphereProfile.compute_postit_foley_profile("  DETACH ")
	var fallback_invalid: Dictionary = ProceduralAtmosphereProfile.compute_postit_foley_profile("acao_desconhecida")
	var fallback_empty: Dictionary = ProceduralAtmosphereProfile.compute_postit_foley_profile("")

	if attach == detach:
		printerr("  Perfis de 'attach' e 'detach' deveriam ser distintos.")
		return false
	if fallback_invalid != attach or fallback_empty != attach:
		printerr("  Ação inválida ou vazia deveria cair em fallback 'attach'.")
		return false

	for profile: Dictionary in [attach, detach]:
		for key: String in ["duration_sec", "band_center_hz", "gain_scale", "pitch_sweep"]:
			if not profile.has(key):
				printerr("  Campo obrigatório ausente no foley de post-it: %s" % key)
				return false
		var dur: float = float(profile["duration_sec"])
		if dur < 0.05 or dur > 0.14:
			printerr("  duration_sec fora da faixa curta [0.05, 0.14]: %.3f" % dur)
			return false
		var gain: float = float(profile["gain_scale"])
		if gain <= 0.0 or gain > 1.0:
			printerr("  gain_scale fora de (0, 1]: %.3f" % gain)
			return false

	return true