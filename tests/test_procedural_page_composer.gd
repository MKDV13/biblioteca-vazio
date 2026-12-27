class_name TestProceduralPageComposer
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_paper_base_dimensions_clamp_determinism_and_warm_tone", "callable": Callable(self, "test_paper_base_dimensions_clamp_determinism_and_warm_tone")},
		{"name": "test_compose_image_page_multiplicative_blend_margins_and_null_fallback", "callable": Callable(self, "test_compose_image_page_multiplicative_blend_margins_and_null_fallback")},
		{"name": "test_compose_text_page_ptbr_accents_determinism_and_mirrored_margins", "callable": Callable(self, "test_compose_text_page_ptbr_accents_determinism_and_mirrored_margins")},
		{"name": "test_compose_flyleaf_page_frame_centered_title_page_count_and_empty_fallback", "callable": Callable(self, "test_compose_flyleaf_page_frame_centered_title_page_count_and_empty_fallback")},
		{"name": "test_factory_create_live_page_material_inheritance_mipmaps_and_fallback", "callable": Callable(self, "test_factory_create_live_page_material_inheritance_mipmaps_and_fallback")},
		{"name": "test_headless_composition_performance_budget", "callable": Callable(self, "test_headless_composition_performance_budget")},
	]


func _pixel_diff(a: Color, b: Color) -> float:
	return absf(a.r - b.r) + absf(a.g - b.g) + absf(a.b - b.b)


func _lum(c: Color) -> float:
	return c.r * 0.299 + c.g * 0.587 + c.b * 0.114


func _texture_has_mipmaps(tex: Texture2D) -> bool:
	if tex == null:
		return false
	if tex.has_mipmaps():
		return true
	var img: Image = tex.get_image()
	return img != null and img.has_mipmaps()


func test_paper_base_dimensions_clamp_determinism_and_warm_tone() -> bool:
	var base_a: Image = ProceduralPageComposer.build_paper_base_image()
	var base_b: Image = ProceduralPageComposer.build_paper_base_image()
	var base_other: Image = ProceduralPageComposer.build_paper_base_image(
		ProceduralPageComposer.DEFAULT_PAGE_WIDTH,
		ProceduralPageComposer.DEFAULT_PAGE_HEIGHT,
		777
	)

	if base_a == null or base_b == null or base_other == null:
		printerr("  [paper_base] Imagem nula retornada.")
		return false
	if base_a.get_width() != 288 or base_a.get_height() != 384:
		printerr("  [paper_base] Dimensão padrão inesperada: %s." % str(base_a.get_size()))
		return false
	if base_a.get_format() != Image.FORMAT_RGBA8:
		printerr("  [paper_base] Formato esperado FORMAT_RGBA8.")
		return false
	if base_a.get_data() != base_b.get_data():
		printerr("  [paper_base] Saída não determinística para mesma seed.")
		return false
	if base_a.get_data() == base_other.get_data():
		printerr("  [paper_base] Seeds distintas geraram imagem idêntica.")
		return false

	var clamp_lo: Image = ProceduralPageComposer.build_paper_base_image(0, -10)
	var clamp_mix: Image = ProceduralPageComposer.build_paper_base_image(64, 999)
	if clamp_lo.get_width() != 128 or clamp_lo.get_height() != 128:
		printerr("  [paper_base] Clamp inferior falhou: %s." % str(clamp_lo.get_size()))
		return false
	if clamp_mix.get_width() != 128 or clamp_mix.get_height() != 512:
		printerr("  [paper_base] Clamp misto falhou: %s." % str(clamp_mix.get_size()))
		return false

	var w: int = base_a.get_width()
	var h: int = base_a.get_height()
	var sum_r: float = 0.0
	var sum_g: float = 0.0
	var sum_b: float = 0.0
	var min_lum: float = 1.0
	var max_lum: float = 0.0
	var sample_count: int = 0
	var center_lum_sum: float = 0.0
	var center_count: int = 0
	var edge_lum_sum: float = 0.0
	var edge_count: int = 0

	for y: int in range(0, h, 4):
		for x: int in range(0, w, 4):
			var c: Color = base_a.get_pixel(x, y)
			var l: float = _lum(c)
			sum_r += c.r
			sum_g += c.g
			sum_b += c.b
			min_lum = minf(min_lum, l)
			max_lum = maxf(max_lum, l)
			sample_count += 1
			if x >= w / 4 and x <= (w * 3) / 4 and y >= h / 4 and y <= (h * 3) / 4:
				center_lum_sum += l
				center_count += 1
			elif x < 12 or x >= w - 12 or y < 12 or y >= h - 12:
				edge_lum_sum += l
				edge_count += 1

	var avg_r: float = sum_r / float(sample_count)
	var avg_g: float = sum_g / float(sample_count)
	var avg_b: float = sum_b / float(sample_count)
	var avg_lum: float = (avg_r * 0.299 + avg_g * 0.587 + avg_b * 0.114)
	if not (avg_r > avg_g and avg_g > avg_b):
		printerr("  [paper_base] Tom não é creme quente (avg=%.3f, %.3f, %.3f)." % [avg_r, avg_g, avg_b])
		return false
	if avg_lum < 0.65 or avg_lum > 0.88:
		printerr("  [paper_base] Luminância média fora de [0.65, 0.88]: %.3f." % avg_lum)
		return false
	if max_lum - min_lum < 0.015:
		printerr("  [paper_base] Variação orgânica insuficiente (delta=%.4f)." % (max_lum - min_lum))
		return false

	var avg_center: float = center_lum_sum / float(center_count)
	var avg_edge: float = edge_lum_sum / float(edge_count)
	if avg_edge >= avg_center or avg_edge < 0.50:
		printerr("  [paper_base] Escurecimento de borda inválido (centro=%.3f borda=%.3f)." % [avg_center, avg_edge])
		return false

	return true


func test_compose_image_page_multiplicative_blend_margins_and_null_fallback() -> bool:
	var base_paper: Image = ProceduralPageComposer.build_paper_base_image()
	var right_paper: Image = ProceduralPageComposer.build_paper_base_image(
		ProceduralPageComposer.DEFAULT_PAGE_WIDTH,
		ProceduralPageComposer.DEFAULT_PAGE_HEIGHT,
		ProceduralPageComposer.DEFAULT_PAPER_SEED,
		"right"
	)
	var base_snapshot: PackedByteArray = base_paper.get_data()

	var src: Image = Image.create(120, 160, false, Image.FORMAT_RGBA8)
	src.fill(Color(1.0, 1.0, 1.0, 1.0))
	for y: int in range(70, 90):
		for x: int in range(15, 105):
			src.set_pixel(x, y, Color(0.0, 0.0, 0.0, 1.0))
	var src_snapshot: PackedByteArray = src.get_data()

	var composed: Image = ProceduralPageComposer.compose_image_page(
		src,
		"Prancha I",
		"12",
		"right",
		base_paper
	)
	if composed == null or composed.get_width() != 288 or composed.get_height() != 384:
		printerr("  [image_page] Dimensão inválida após composição.")
		return false

	if base_paper.get_data() != base_snapshot or src.get_data() != src_snapshot:
		printerr("  [image_page] base_paper ou source_image foram mutados.")
		return false

	# Ponto de fundo branco da fonte (parte superior da área útil da imagem)
	var white_pt: Color = composed.get_pixel(151, 100)
	var paper_pt: Color = right_paper.get_pixel(151, 100)
	if white_pt.r >= 0.93 or not (white_pt.r > white_pt.g and white_pt.g > white_pt.b):
		printerr("  [image_page] Fundo branco virou branco puro artificial: %s." % str(white_pt))
		return false
	if _pixel_diff(white_pt, paper_pt) > 0.02:
		printerr("  [image_page] Fundo branco não preservou tom do papel (diff=%.4f)." % _pixel_diff(white_pt, paper_pt))
		return false

	# Ponto da faixa preta central
	var ink_pt: Color = composed.get_pixel(151, 192)
	var ink_lum: float = _lum(ink_pt)
	var paper_lum: float = _lum(white_pt)
	if ink_lum >= 0.25 or (paper_lum - ink_lum) <= 0.45:
		printerr("  [image_page] Traço preto sem contraste suficiente (ink=%.3f paper=%.3f)." % [ink_lum, paper_lum])
		return false

	# Margens externas devem permanecer idênticas ao papel base com gutter shadow
	for y: int in range(0, 384, 8):
		for x: int in range(0, 30, 5):
			if _pixel_diff(composed.get_pixel(x, y), right_paper.get_pixel(x, y)) > 0.004:
				printerr("  [image_page] Gutter esquerdo alterado em (%d,%d)." % [x, y])
				return false
		for x: int in range(272, 288, 4):
			if _pixel_diff(composed.get_pixel(x, y), right_paper.get_pixel(x, y)) > 0.004:
				printerr("  [image_page] Margem direita alterada em (%d,%d)." % [x, y])
				return false

	# Fallbacks seguros: source_image null e Image vazia
	var fb_null: Image = ProceduralPageComposer.compose_image_page(null, "Fallback Null", "3", "left", base_paper)
	var fb_empty: Image = ProceduralPageComposer.compose_image_page(Image.new(), "Fallback Vazio", "4", "right", base_paper)
	for fb: Image in [fb_null, fb_empty]:
		if fb == null or fb.get_width() != 288 or fb.get_height() != 384:
			printerr("  [image_page] Fallback seguro retornou imagem inválida.")
			return false
		if fb.get_data() == base_snapshot:
			printerr("  [image_page] Fallback seguro deveria renderizar cabeçalho/resumo.")
			return false

	return true


func test_compose_text_page_ptbr_accents_determinism_and_mirrored_margins() -> bool:
	var norm_sample: String = ProceduralPageComposer.normalize_text_for_bitmap("Lesões — Documentação")
	if norm_sample != "LESOES - DOCUMENTACAO":
		printerr("  [text_page] Normalização PT-BR incorreta: '%s'." % norm_sample)
		return false
	var norm_full: String = ProceduralPageComposer.normalize_text_for_bitmap("áàâãéêíóôõúüç")
	if norm_full != "AAAAEEIOOOUUC":
		printerr("  [text_page] Normalização completa de acentos falhou: '%s'." % norm_full)
		return false

	var base_paper: Image = ProceduralPageComposer.build_paper_base_image()
	var right_paper: Image = ProceduralPageComposer.build_paper_base_image(
		ProceduralPageComposer.DEFAULT_PAGE_WIDTH,
		ProceduralPageComposer.DEFAULT_PAGE_HEIGHT,
		ProceduralPageComposer.DEFAULT_PAPER_SEED,
		"right"
	)
	var left_paper: Image = ProceduralPageComposer.build_paper_base_image(
		ProceduralPageComposer.DEFAULT_PAGE_WIDTH,
		ProceduralPageComposer.DEFAULT_PAGE_HEIGHT,
		ProceduralPageComposer.DEFAULT_PAPER_SEED,
		"left"
	)
	var body_a: String = "# Capítulo 1\nLesões — Documentação detalhada para leitura em caderno.\n\n- Primeiro ponto importante\n* Segundo apontamento sobre sonhos"
	var body_b: String = "# Capítulo 2\nOutro registro completamente distinto para validar contraste."
	var tags: PackedStringArray = PackedStringArray(["sonho", "arquivo"])

	var page_a1: Image = ProceduralPageComposer.compose_text_page("Lesões — Documentação", body_a, "42", "right", tags, base_paper)
	var page_a2: Image = ProceduralPageComposer.compose_text_page("Lesões — Documentação", body_a, "42", "right", tags, base_paper)
	var page_b: Image = ProceduralPageComposer.compose_text_page("Lesões — Documentação", body_b, "42", "right", tags, base_paper)
	var page_left: Image = ProceduralPageComposer.compose_text_page("Lesões — Documentação", body_a, "42", "left", tags, base_paper)
	var page_empty: Image = ProceduralPageComposer.compose_text_page("Resumo", "", "9", "right", tags, base_paper)

	if page_a1.get_data() != page_a2.get_data():
		printerr("  [text_page] Composição de texto não determinística.")
		return false
	if page_a1.get_data() == page_b.get_data():
		printerr("  [text_page] Textos distintos geraram imagens idênticas.")
		return false
	if page_empty.get_data() == right_paper.get_data():
		printerr("  [text_page] body_text vazio com tags deveria renderizar resumo.")
		return false

	var w: int = page_a1.get_width()
	var h: int = page_a1.get_height()
	var right_min_x: int = w
	var right_max_x: int = -1
	var left_min_x: int = w
	var left_max_x: int = -1
	var right_footer_sum_x: int = 0
	var right_footer_cnt: int = 0
	var left_footer_sum_x: int = 0
	var left_footer_cnt: int = 0
	var footer_y_start: int = h - 44

	for y: int in range(h):
		for x: int in range(w):
			var rp_col: Color = right_paper.get_pixel(x, y)
			var lp_col: Color = left_paper.get_pixel(x, y)
			if _pixel_diff(page_a1.get_pixel(x, y), rp_col) > 0.04:
				right_min_x = mini(right_min_x, x)
				right_max_x = maxi(right_max_x, x)
				if y >= footer_y_start:
					right_footer_sum_x += x
					right_footer_cnt += 1
			if _pixel_diff(page_left.get_pixel(x, y), lp_col) > 0.04:
				left_min_x = mini(left_min_x, x)
				left_max_x = maxi(left_max_x, x)
				if y >= footer_y_start:
					left_footer_sum_x += x
					left_footer_cnt += 1

	if right_max_x < 0 or left_max_x < 0 or right_footer_cnt == 0 or left_footer_cnt == 0:
		printerr("  [text_page] Tinta insuficiente detectada na comparação de margens/rodapé.")
		return false

	var right_left_margin: int = right_min_x
	var right_right_margin: int = (w - 1) - right_max_x
	var left_left_margin: int = left_min_x
	var left_right_margin: int = (w - 1) - left_max_x

	if right_left_margin <= right_right_margin:
		printerr("  [text_page] Página 'right' deveria ter margem esquerda (gutter) > direita (%d vs %d)." % [right_left_margin, right_right_margin])
		return false
	if left_right_margin <= left_left_margin:
		printerr("  [text_page] Página 'left' deveria ter margem direita (gutter) > esquerda (%d vs %d)." % [left_right_margin, left_left_margin])
		return false
	if absi(left_min_x - (w - 1 - right_max_x)) > 2 or absi((w - 1 - left_max_x) - right_min_x) > 2:
		printerr("  [text_page] Margens não espelhadas entre 'left' [%d..%d] e 'right' [%d..%d]." % [left_min_x, left_max_x, right_min_x, right_max_x])
		return false

	# Fólio editorial centralizado na área útil de cada lado
	var right_footer_avg: float = float(right_footer_sum_x) / float(right_footer_cnt)
	var left_footer_avg: float = float(left_footer_sum_x) / float(left_footer_cnt)
	var right_center: float = float(46 + (w - 32)) * 0.5
	var left_center: float = float(32 + (w - 46)) * 0.5
	if absf(right_footer_avg - right_center) > 18.0:
		printerr("  [text_page] Fólio de 'right' deveria estar centralizado (avg_x=%.1f vs centro=%.1f)." % [right_footer_avg, right_center])
		return false
	if absf(left_footer_avg - left_center) > 18.0:
		printerr("  [text_page] Fólio de 'left' deveria estar centralizado (avg_x=%.1f vs centro=%.1f)." % [left_footer_avg, left_center])
		return false

	return true


func test_compose_flyleaf_page_frame_centered_title_page_count_and_empty_fallback() -> bool:
	var base_paper: Image = ProceduralPageComposer.build_paper_base_image()
	var left_paper: Image = ProceduralPageComposer.build_paper_base_image(
		ProceduralPageComposer.DEFAULT_PAGE_WIDTH,
		ProceduralPageComposer.DEFAULT_PAGE_HEIGHT,
		ProceduralPageComposer.DEFAULT_PAPER_SEED,
		"left"
	)
	var fly_24: Image = ProceduralPageComposer.compose_flyleaf_page(
		"Caderno de Sonhos",
		"Registros Noturnos",
		24,
		base_paper
	)
	var fly_0: Image = ProceduralPageComposer.compose_flyleaf_page(
		"Caderno de Sonhos",
		"Registros Noturnos",
		0,
		base_paper
	)
	var fly_empty: Image = ProceduralPageComposer.compose_flyleaf_page("", "", 0, base_paper)

	for img: Image in [fly_24, fly_0, fly_empty]:
		if img == null or img.get_width() != 288 or img.get_height() != 384:
			printerr("  [flyleaf] Dimensão inválida retornada.")
			return false

	var w: int = 288
	var h: int = 384
	# Bordas extremas da folha devem permanecer sem tinta de moldura (preservando gutter shadow)
	for x: int in [0, w - 1]:
		for y: int in range(0, h, 16):
			if _pixel_diff(fly_24.get_pixel(x, y), left_paper.get_pixel(x, y)) > 0.004:
				printerr("  [flyleaf] Borda externa suja em (%d,%d)." % [x, y])
				return false

	# Verifica moldura dupla nos 4 lados (layout editorial 'left': x0=32, x1=241, y0=35, y1=345)
	var top_hits: int = 0
	var bot_hits: int = 0
	var left_hits: int = 0
	var right_hits: int = 0
	for x: int in range(32, 242, 8):
		if _pixel_diff(fly_24.get_pixel(x, 35), left_paper.get_pixel(x, 35)) > 0.05:
			top_hits += 1
		if _pixel_diff(fly_24.get_pixel(x, 345), left_paper.get_pixel(x, 345)) > 0.05:
			bot_hits += 1
	for y: int in range(35, 346, 8):
		if _pixel_diff(fly_24.get_pixel(32, y), left_paper.get_pixel(32, y)) > 0.05:
			left_hits += 1
		if _pixel_diff(fly_24.get_pixel(241, y), left_paper.get_pixel(241, y)) > 0.05:
			right_hits += 1

	if top_hits < 15 or bot_hits < 15 or left_hits < 20 or right_hits < 20:
		printerr("  [flyleaf] Moldura incompleta (top=%d bot=%d left=%d right=%d)." % [top_hits, bot_hits, left_hits, right_hits])
		return false

	# Título/ornamento centralizado na faixa central (y=90..210)
	var center_ink: int = 0
	var empty_center_ink: int = 0
	for y: int in range(90, 210):
		for x: int in range(48, 226):
			if _pixel_diff(fly_24.get_pixel(x, y), left_paper.get_pixel(x, y)) > 0.05:
				center_ink += 1
			if _pixel_diff(fly_empty.get_pixel(x, y), left_paper.get_pixel(x, y)) > 0.05:
				empty_center_ink += 1
	if center_ink < 180 or empty_center_ink < 100:
		printerr("  [flyleaf] Tinta insuficiente na área central (normal=%d fallback=%d)." % [center_ink, empty_center_ink])
		return false

	# Diferença na faixa inferior entre page_count=24 e page_count=0
	var footer_diff_pixels: int = 0
	for y: int in range(310, 340):
		for x: int in range(48, 226):
			if _pixel_diff(fly_24.get_pixel(x, y), fly_0.get_pixel(x, y)) > 0.05:
				footer_diff_pixels += 1
	if footer_diff_pixels < 20:
		printerr("  [flyleaf] Contagem de páginas '24 pág.' ausente na faixa inferior (%d px)." % footer_diff_pixels)
		return false

	return true


func test_factory_create_live_page_material_inheritance_mipmaps_and_fallback() -> bool:
	var factory: ProceduralMaterialFactory = ProceduralMaterialFactory.new()
	var base_mat: StandardMaterial3D = factory.get_paper_material("open_page", 64)
	var page_img: Image = ProceduralPageComposer.compose_text_page(
		"Nota de Teste",
		"Conteúdo vivo sobre papel procedural.",
		"1",
		"right"
	)
	var had_mipmaps_before: bool = page_img.has_mipmaps()

	var live_mat: StandardMaterial3D = factory.create_live_page_material(page_img, 64)
	if live_mat == null or live_mat == base_mat:
		printerr("  [live_mat] Esperada nova instância de StandardMaterial3D distinta de base_mat.")
		factory.clear_cache()
		return false
	if not live_mat.vertex_color_use_as_albedo or live_mat.vertex_color_is_srgb:
		printerr("  [live_mat] Flags vertex_color_use_as_albedo/is_srgb incorretas.")
		factory.clear_cache()
		return false
	if live_mat.normal_texture == null or live_mat.normal_texture != base_mat.normal_texture:
		printerr("  [live_mat] normal_texture não herdada de open_page.")
		factory.clear_cache()
		return false
	if live_mat.roughness_texture == null or live_mat.roughness_texture != base_mat.roughness_texture:
		printerr("  [live_mat] roughness_texture não herdada de open_page.")
		factory.clear_cache()
		return false
	if not is_equal_approx(live_mat.normal_scale, base_mat.normal_scale) or not is_equal_approx(live_mat.roughness, base_mat.roughness):
		printerr("  [live_mat] normal_scale ou roughness divergentes de base_mat.")
		factory.clear_cache()
		return false
	if live_mat.texture_filter != BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC:
		printerr("  [live_mat] Filtro anisotrópico com mipmaps ausente.")
		factory.clear_cache()
		return false
	if live_mat.albedo_color != Color.WHITE:
		printerr("  [live_mat] albedo_color deveria ser Color.WHITE.")
		factory.clear_cache()
		return false
	if live_mat.albedo_texture == null or live_mat.albedo_texture.get_width() != 288 or live_mat.albedo_texture.get_height() != 384:
		printerr("  [live_mat] albedo_texture inválida ou dimensão divergente.")
		factory.clear_cache()
		return false
	if not _texture_has_mipmaps(live_mat.albedo_texture):
		printerr("  [live_mat] albedo_texture sem mipmaps ativos.")
		factory.clear_cache()
		return false
	if page_img.has_mipmaps() != had_mipmaps_before:
		printerr("  [live_mat] create_live_page_material mutou a Image recebida.")
		factory.clear_cache()
		return false

	# Fallbacks seguros
	var fb_null: StandardMaterial3D = factory.create_live_page_material(null, 64)
	var fb_empty: StandardMaterial3D = factory.create_live_page_material(Image.new(), 64)
	if fb_null != base_mat or fb_empty != base_mat:
		printerr("  [live_mat] Fallback null/vazio deveria retornar base_mat.")
		factory.clear_cache()
		return false

	factory.clear_cache()
	return true


func test_headless_composition_performance_budget() -> bool:
	var base_paper: Image = ProceduralPageComposer.build_paper_base_image()
	var rich_text: String = "# Capítulo IV — Biblioteca\n\nEste registro reúne anotações sobre sonhos, símbolos e documentos antigos escaneados em alta legibilidade.\n\n- Primeira observação sobre a margem\n- Segunda nota com acentuação: documentação, síntese, coração\n* Terceiro item encerrando a página com folga adequada.\n\nParágrafo adicional para testar custo de word-wrap e desenho de glifos 5x7."
	var tags: PackedStringArray = PackedStringArray(["sonho", "caderno", "indice"])

	var src_img: Image = Image.create(240, 320, false, Image.FORMAT_RGBA8)
	src_img.fill(Color(1.0, 1.0, 1.0, 1.0))
	for y: int in range(40, 280, 16):
		for x: int in range(20, 220):
			src_img.set_pixel(x, y, Color(0.12, 0.10, 0.08, 1.0))
			src_img.set_pixel(x, y + 1, Color(0.12, 0.10, 0.08, 1.0))

	var t0: int = Time.get_ticks_usec()
	var text_page: Image = ProceduralPageComposer.compose_text_page("Documentação", rich_text, "18", "right", tags, base_paper)
	var text_ms: float = float(Time.get_ticks_usec() - t0) / 1000.0

	var t1: int = Time.get_ticks_usec()
	var image_page: Image = ProceduralPageComposer.compose_image_page(src_img, "Prancha IV", "19", "left", base_paper)
	var image_ms: float = float(Time.get_ticks_usec() - t1) / 1000.0

	if text_page == null or text_page.get_width() != 288 or text_page.get_height() != 384:
		printerr("  [perf] text_page inválida.")
		return false
	if image_page == null or image_page.get_width() != 288 or image_page.get_height() != 384:
		printerr("  [perf] image_page inválida.")
		return false

	print("    [perf] compose_text_page=%.2f ms | compose_image_page=%.2f ms" % [text_ms, image_ms])
	if text_ms >= 250.0 or image_ms >= 250.0:
		printerr("  [perf] Orçamento excedido (< 250 ms): text=%.2f ms | image=%.2f ms." % [text_ms, image_ms])
		return false

	return true
