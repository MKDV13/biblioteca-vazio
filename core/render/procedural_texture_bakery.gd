class_name ProceduralTextureBakery
extends RefCounted

const DEFAULT_TEX_SIZE: int = 256
const DEFAULT_DUST_TEX_SIZE: int = 32
const MIN_TEX_SIZE: int = 16
const MAX_TEX_SIZE: int = 1024

const WOOD_PRESET_DESK: String = "desk_wood"
const WOOD_PRESET_SHELF: String = "shelf_wood"
const WOOD_PRESET_FLOOR: String = "floor_wood"

const COVER_STYLE_LEATHER: String = "leather"
const COVER_STYLE_LINEN: String = "linen"
const COVER_STYLE_MATTE_BOARD: String = "matte_board"

const PAPER_KIND_OPEN_PAGE: String = "open_page"
const PAPER_KIND_PAGE_EDGES: String = "page_edges"


static func clamp_tex_size(tex_size: int) -> int:
	if tex_size <= 0:
		return MIN_TEX_SIZE
	return clampi(tex_size, MIN_TEX_SIZE, MAX_TEX_SIZE)


static func normalize_wood_preset(preset: String) -> String:
	var clean: String = preset.strip_edges().to_lower()
	if clean == WOOD_PRESET_DESK or clean == WOOD_PRESET_FLOOR:
		return clean
	return WOOD_PRESET_SHELF


static func normalize_book_cover_style(style: String) -> String:
	var clean: String = style.strip_edges().to_lower()
	if clean == COVER_STYLE_LEATHER or clean == COVER_STYLE_LINEN:
		return clean
	return COVER_STYLE_MATTE_BOARD


static func normalize_paper_kind(kind: String) -> String:
	var clean: String = kind.strip_edges().to_lower()
	if clean == PAPER_KIND_PAGE_EDGES:
		return PAPER_KIND_PAGE_EDGES
	return PAPER_KIND_OPEN_PAGE


static func bake_wood_maps(
	preset: String,
	seed_val: int = 101,
	tex_size: int = DEFAULT_TEX_SIZE
) -> Dictionary:
	var safe_size: int = clamp_tex_size(tex_size)
	var resolved_preset: String = normalize_wood_preset(preset)
	var is_desk: bool = resolved_preset == WOOD_PRESET_DESK
	var is_floor: bool = resolved_preset == WOOD_PRESET_FLOOR

	var primary_freq: float = 0.018 if is_desk else (0.020 if is_floor else 0.024)
	var primary_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		primary_freq,
		4
	)
	var fine_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val + 37,
		FastNoiseLite.TYPE_PERLIN,
		0.085,
		3
	)

	var total_pixels: int = safe_size * safe_size
	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels * 4)
	heights.resize(total_pixels)

	var col_light: Color = Color(0.135, 0.112, 0.095, 1.0)
	var col_dark: Color = Color(0.068, 0.056, 0.048, 1.0)
	var rough_polish: float = 0.72
	var rough_pore: float = 0.94
	var plank_count: float = 2.0
	var ring_freq: float = 5.0
	var seam_width: float = 0.028

	if is_desk:
		col_light = Color(0.27, 0.175, 0.112, 1.0)
		col_dark = Color(0.145, 0.085, 0.052, 1.0)
		rough_polish = 0.36
		rough_pore = 0.74
		plank_count = 3.0
		ring_freq = 6.0
	elif is_floor:
		col_light = Color(0.095, 0.078, 0.062, 1.0)
		col_dark = Color(0.042, 0.035, 0.029, 1.0)
		rough_polish = 0.80
		rough_pore = 0.97
		plank_count = 4.0
		ring_freq = 4.0
		seam_width = 0.042

	var inv_size: float = 1.0 / float(safe_size)

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var plank_coord: float = v * plank_count
		var plank_idx: int = int(floor(plank_coord))
		var plank_local: float = plank_coord - float(plank_idx)
		var seam_dist: float = minf(plank_local, 1.0 - plank_local)
		var seam_mask: float = 1.0 - smoothstep(0.0, seam_width, seam_dist)
		var plank_tint: float = 0.94 + float((plank_idx * 17 + seed_val) % 7) * 0.02
		var cross_joint_u: float = fposmod(float(plank_idx) * 0.37 + float(seed_val % 11) * 0.07, 1.0)
		var row_offset: int = y * safe_size

		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = float(x) * inv_size
			var n_big: float = primary_noise[idx]
			var n_fine: float = fine_noise[idx]

			var combined_seam: float = seam_mask
			if is_floor:
				var du: float = absf(u - cross_joint_u)
				du = minf(du, 1.0 - du)
				var cross_mask: float = 1.0 - smoothstep(0.0, 0.018, du)
				combined_seam = maxf(combined_seam, cross_mask * 0.85)

			# Veios alongados na horizontal + anéis periódicos sem costura em Y
			var streak_x: int = (x / 4 + plank_idx * 11) % safe_size
			var streak_sample: float = fine_noise[row_offset + streak_x]
			var ring_wave: float = sin((v * ring_freq + n_big * 1.45 + streak_sample * 0.22) * TAU) * 0.5 + 0.5
			var fiber: float = sin((v * 24.0 + u * 2.0 + n_fine * 1.8) * TAU) * 0.5 + 0.5
			var grain: float = clampf(ring_wave * 0.62 + streak_sample * 0.24 + fiber * 0.14, 0.0, 1.0)

			var seam_depth: float = 0.72 if is_floor else 0.55
			var height_val: float = clampf(grain * 0.78 + n_fine * 0.22 - combined_seam * seam_depth, 0.0, 1.0)
			heights[idx] = height_val

			var base_col: Color = col_dark.lerp(col_light, grain)
			var seam_darken: float = 0.58 if is_floor else 0.42
			var shade: float = plank_tint * (1.0 - combined_seam * seam_darken)
			var final_col: Color = Color(
				clampf(base_col.r * shade, 0.0, 1.0),
				clampf(base_col.g * shade, 0.0, 1.0),
				clampf(base_col.b * shade, 0.0, 1.0),
				1.0
			)
			_write_rgba8(albedo_bytes, idx, final_col)

			var pore_factor: float = clampf((1.0 - grain) * 0.65 + (1.0 - n_fine) * 0.35 + combined_seam * 0.35, 0.0, 1.0)
			var rough_val: float = clampf(lerpf(rough_polish, rough_pore, pore_factor), 0.15, 0.98)
			_write_gray_rgba8(rough_bytes, idx, rough_val)

	var normal_strength: float = 2.2 if is_desk else (2.8 if is_floor else 2.5)
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, normal_strength, true)

	return {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}


static func bake_dust_particle_image(tex_size: int = DEFAULT_DUST_TEX_SIZE) -> Image:
	var safe_size: int = clamp_tex_size(tex_size)
	var total_pixels: int = safe_size * safe_size
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(total_pixels * 4)

	var half: float = maxf(float(safe_size - 1) * 0.5, 0.5)
	for y: int in range(safe_size):
		var dy: float = (float(y) - half) / half
		var row_offset: int = y * safe_size
		for x: int in range(safe_size):
			var dx: float = (float(x) - half) / half
			var dist: float = sqrt(dx * dx + dy * dy)
			var falloff: float = 1.0 - smoothstep(0.0, 1.0, dist)
			var alpha: float = clampf(falloff * falloff, 0.0, 1.0)
			var clamped_dist: float = clampf(dist, 0.0, 1.0)

			var off: int = (row_offset + x) * 4
			bytes[off] = 255
			bytes[off + 1] = clampi(int(round((0.97 - 0.07 * clamped_dist) * 255.0)), 0, 255)
			bytes[off + 2] = clampi(int(round((0.88 - 0.12 * clamped_dist) * 255.0)), 0, 255)
			bytes[off + 3] = clampi(int(round(alpha * 255.0)), 0, 255)

	return Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, bytes)


static func bake_book_cover_maps(
	style: String,
	base_color: Color,
	seed_val: int = 202,
	tex_size: int = DEFAULT_TEX_SIZE
) -> Dictionary:
	var safe_size: int = clamp_tex_size(tex_size)
	var resolved_style: String = normalize_book_cover_style(style)
	var total_pixels: int = safe_size * safe_size

	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels * 4)
	heights.resize(total_pixels)

	var macro_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.032,
		3
	)
	var detail_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val + 53,
		FastNoiseLite.TYPE_CELLULAR if resolved_style == COVER_STYLE_LEATHER else FastNoiseLite.TYPE_PERLIN,
		0.14 if resolved_style == COVER_STYLE_LEATHER else 0.11,
		1 if resolved_style == COVER_STYLE_LEATHER else 3
	)

	var inv_size: float = 1.0 / float(safe_size)
	var thread_cycles: float = float(maxi(8, safe_size / 8))

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_offset: int = y * safe_size
		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = float(x) * inv_size
			var n_macro: float = macro_noise[idx]
			var n_det: float = detail_noise[idx]

			var height_val: float = 0.5
			var shade_mul: float = 1.0
			var rough_val: float = 0.85

			if resolved_style == COVER_STYLE_LEATHER:
				# Granulado celular de couro com leve polimento nos cumes e desgaste suave
				var pebble: float = clampf(1.0 - n_det, 0.0, 1.0)
				height_val = clampf(pebble * 0.72 + n_macro * 0.28, 0.0, 1.0)
				var wear: float = smoothstep(0.60, 0.92, n_macro)
				shade_mul = 0.80 + height_val * 0.30 + wear * 0.08
				rough_val = clampf(lerpf(0.84, 0.46, pebble * 0.7 + wear * 0.3), 0.35, 0.94)
			elif resolved_style == COVER_STYLE_LINEN:
				# Trama cruzada fina de tecido encadernado
				var warp: float = sin(u * thread_cycles * TAU) * 0.5 + 0.5
				var weft: float = sin(v * thread_cycles * TAU) * 0.5 + 0.5
				var checker: float = 1.0 if ((x / 2 + y / 2) % 2 == 0) else 0.0
				var weave: float = lerpf(warp, weft, checker) * 0.65 + (warp * weft) * 0.35
				height_val = clampf(weave * 0.72 + n_det * 0.18 + n_macro * 0.10, 0.0, 1.0)
				shade_mul = 0.84 + height_val * 0.26
				rough_val = clampf(lerpf(0.95, 0.74, height_val * 0.65 + n_macro * 0.35), 0.65, 0.98)
			else:
				# Papelão / cartonagem fosca com fibra leve
				var fiber_streak: float = sin((u * 14.0 + v * 6.0 + n_det * 2.2) * TAU) * 0.5 + 0.5
				height_val = clampf(n_det * 0.55 + n_macro * 0.30 + fiber_streak * 0.15, 0.0, 1.0)
				shade_mul = 0.86 + height_val * 0.22
				rough_val = clampf(lerpf(0.96, 0.80, height_val), 0.75, 0.98)

			heights[idx] = height_val
			var final_col: Color = Color(
				clampf(base_color.r * shade_mul, 0.0, 1.0),
				clampf(base_color.g * shade_mul, 0.0, 1.0),
				clampf(base_color.b * shade_mul, 0.0, 1.0),
				1.0
			)
			_write_rgba8(albedo_bytes, idx, final_col)
			_write_gray_rgba8(rough_bytes, idx, rough_val)

	var normal_strength: float = 2.6 if resolved_style == COVER_STYLE_LEATHER else (2.1 if resolved_style == COVER_STYLE_LINEN else 1.4)
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, normal_strength, true)

	return {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}


static func bake_paper_maps(
	kind: String,
	seed_val: int = 303,
	tex_size: int = DEFAULT_TEX_SIZE
) -> Dictionary:
	var safe_size: int = clamp_tex_size(tex_size)
	var resolved_kind: String = normalize_paper_kind(kind)
	var is_edges: bool = resolved_kind == PAPER_KIND_PAGE_EDGES
	var total_pixels: int = safe_size * safe_size

	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels * 4)
	heights.resize(total_pixels)

	var macro_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.035,
		3
	)
	var grain_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val + 71,
		FastNoiseLite.TYPE_PERLIN,
		0.14,
		3
	)

	var paper_warm: Color = Color(0.84, 0.78, 0.65, 1.0)
	var paper_aged: Color = Color(0.67, 0.59, 0.45, 1.0)
	var edge_light: Color = Color(0.80, 0.74, 0.60, 1.0)
	var edge_crevice: Color = Color(0.50, 0.44, 0.34, 1.0)

	var inv_size: float = 1.0 / float(safe_size)
	var leaf_stripes: float = float(maxi(12, safe_size / 4))

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_offset: int = y * safe_size
		var row_leaf_jitter: float = macro_noise[row_offset] * 0.25

		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = float(x) * inv_size
			var n_macro: float = macro_noise[idx]
			var n_grain: float = grain_noise[idx]

			if is_edges:
				# Micro-estrias horizontais simulando corte de folhas empilhadas
				var stripe_primary: float = sin((v * leaf_stripes + row_leaf_jitter) * TAU) * 0.5 + 0.5
				var stripe_secondary: float = sin((v * leaf_stripes * 2.0 + n_macro * 0.4) * TAU) * 0.5 + 0.5
				var height_val: float = clampf(stripe_primary * 0.62 + stripe_secondary * 0.20 + n_grain * 0.18, 0.0, 1.0)
				heights[idx] = height_val

				var col: Color = edge_crevice.lerp(edge_light, clampf(height_val * 0.85 + n_macro * 0.15, 0.0, 1.0))
				_write_rgba8(albedo_bytes, idx, col)
				var rough_val: float = clampf(lerpf(0.96, 0.76, height_val), 0.70, 0.98)
				_write_gray_rgba8(rough_bytes, idx, rough_val)
			else:
				# Papel quente com grão sutil e borda levemente envelhecida
				var edge_dist: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
				var border_age: float = 1.0 - smoothstep(0.0, 0.16, edge_dist)
				var stain: float = clampf(border_age * 0.65 + (1.0 - n_macro) * 0.25 + (1.0 - n_grain) * 0.10, 0.0, 1.0)
				var height_val: float = clampf(n_grain * 0.68 + n_macro * 0.32, 0.0, 1.0)
				heights[idx] = height_val

				var col: Color = paper_warm.lerp(paper_aged, stain * 0.72)
				_write_rgba8(albedo_bytes, idx, col)
				var rough_val: float = clampf(lerpf(0.80, 0.96, 0.45 + (1.0 - n_grain) * 0.35 + border_age * 0.20), 0.74, 0.98)
				_write_gray_rgba8(rough_bytes, idx, rough_val)

	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, 2.3 if is_edges else 1.2, is_edges)

	return {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}


static func bake_brushed_metal_maps(
	base_color: Color,
	seed_val: int = 404,
	tex_size: int = DEFAULT_TEX_SIZE
) -> Dictionary:
	var safe_size: int = clamp_tex_size(tex_size)
	var total_pixels: int = safe_size * safe_size

	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels * 4)
	heights.resize(total_pixels)

	var base_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val,
		FastNoiseLite.TYPE_PERLIN,
		0.075,
		3
	)
	var fine_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val + 97,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.18,
		2
	)

	var inv_size: float = 1.0 / float(safe_size)
	var brush_lines: float = float(maxi(14, safe_size / 3))

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_offset: int = y * safe_size
		var row_band: float = sin((v * brush_lines + base_noise[row_offset] * 0.3) * TAU) * 0.5 + 0.5

		for x: int in range(safe_size):
			var idx: int = row_offset + x
			# Amostragem comprimida em X produz riscos horizontais direcionais contínuos
			var stretched_x: int = (x / 6) % safe_size
			var streak: float = base_noise[row_offset + stretched_x]
			var micro: float = fine_noise[idx]

			var brush: float = clampf(streak * 0.55 + row_band * 0.30 + micro * 0.15, 0.0, 1.0)
			heights[idx] = brush

			var shade: float = 0.84 + brush * 0.30
			var col: Color = Color(
				clampf(base_color.r * shade, 0.0, 1.0),
				clampf(base_color.g * shade, 0.0, 1.0),
				clampf(base_color.b * shade, 0.0, 1.0),
				1.0
			)
			_write_rgba8(albedo_bytes, idx, col)

			var rough_val: float = clampf(lerpf(0.24, 0.54, 1.0 - brush * 0.72 + (1.0 - micro) * 0.28), 0.18, 0.65)
			_write_gray_rgba8(rough_bytes, idx, rough_val)

	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, 1.6, true)

	return {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}


static func height_to_normal_image(
	heights: PackedFloat32Array,
	width: int,
	height: int,
	strength: float = 1.8,
	wrap: bool = true
) -> Image:
	var safe_w: int = maxi(width, 1)
	var safe_h: int = maxi(height, 1)
	var total_pixels: int = safe_w * safe_h
	var normal_bytes: PackedByteArray = PackedByteArray()
	normal_bytes.resize(total_pixels * 4)

	if heights.size() < total_pixels:
		for i: int in range(total_pixels):
			var off: int = i * 4
			normal_bytes[off] = 128
			normal_bytes[off + 1] = 128
			normal_bytes[off + 2] = 255
			normal_bytes[off + 3] = 255
		return Image.create_from_data(safe_w, safe_h, false, Image.FORMAT_RGBA8, normal_bytes)

	var safe_strength: float = maxf(strength, 0.0)
	for y: int in range(safe_h):
		var ym: int = (y - 1 + safe_h) % safe_h if wrap else maxi(y - 1, 0)
		var yp: int = (y + 1) % safe_h if wrap else mini(y + 1, safe_h - 1)
		var row_y: int = y * safe_w
		var row_ym: int = ym * safe_w
		var row_yp: int = yp * safe_w

		for x: int in range(safe_w):
			var xm: int = (x - 1 + safe_w) % safe_w if wrap else maxi(x - 1, 0)
			var xp: int = (x + 1) % safe_w if wrap else mini(x + 1, safe_w - 1)

			var dx: float = (heights[row_y + xp] - heights[row_y + xm]) * 0.5
			var dy: float = (heights[row_yp + x] - heights[row_ym + x]) * 0.5

			var n: Vector3 = Vector3(-dx * safe_strength, -dy * safe_strength, 1.0).normalized()
			if n.z < 0.15:
				n.z = 0.15
				n = n.normalized()

			var off: int = (row_y + x) * 4
			normal_bytes[off] = clampi(int(round((n.x * 0.5 + 0.5) * 255.0)), 0, 255)
			normal_bytes[off + 1] = clampi(int(round((n.y * 0.5 + 0.5) * 255.0)), 0, 255)
			normal_bytes[off + 2] = clampi(int(round((n.z * 0.5 + 0.5) * 255.0)), 135, 255)
			normal_bytes[off + 3] = 255

	return Image.create_from_data(safe_w, safe_h, false, Image.FORMAT_RGBA8, normal_bytes)


static func _sample_seamless_noise(
	size: int,
	seed_val: int,
	noise_type: FastNoiseLite.NoiseType,
	frequency: float,
	octaves: int
) -> PackedFloat32Array:
	var noise: FastNoiseLite = FastNoiseLite.new()
	noise.seed = seed_val
	noise.noise_type = noise_type
	noise.frequency = frequency
	if octaves > 1:
		noise.fractal_type = FastNoiseLite.FRACTAL_FBM
		noise.fractal_octaves = octaves
	else:
		noise.fractal_type = FastNoiseLite.FRACTAL_NONE
	if noise_type == FastNoiseLite.TYPE_CELLULAR:
		noise.cellular_return_type = FastNoiseLite.RETURN_DISTANCE

	var total_pixels: int = size * size
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(total_pixels)

	var seamless_img: Image = noise.get_seamless_image(size, size, false, false, 0.12, true)
	if seamless_img != null and seamless_img.get_width() == size and seamless_img.get_height() == size:
		var raw: PackedByteArray = seamless_img.get_data()
		if raw.size() == total_pixels:
			for i: int in range(total_pixels):
				out[i] = float(raw[i]) / 255.0
			return out

	for y: int in range(size):
		var row_off: int = y * size
		for x: int in range(size):
			out[row_off + x] = clampf(noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5, 0.0, 1.0)
	return out


static func _write_rgba8(bytes: PackedByteArray, pixel_index: int, color: Color) -> void:
	var off: int = pixel_index * 4
	bytes[off] = clampi(int(round(color.r * 255.0)), 0, 255)
	bytes[off + 1] = clampi(int(round(color.g * 255.0)), 0, 255)
	bytes[off + 2] = clampi(int(round(color.b * 255.0)), 0, 255)
	bytes[off + 3] = 255


static func _write_gray_rgba8(bytes: PackedByteArray, pixel_index: int, gray: float) -> void:
	var byte_val: int = clampi(int(round(gray * 255.0)), 0, 255)
	var off: int = pixel_index * 4
	bytes[off] = byte_val
	bytes[off + 1] = byte_val
	bytes[off + 2] = byte_val
	bytes[off + 3] = 255