class_name ProceduralTextureBakery
extends RefCounted

const DEFAULT_TEX_SIZE: int = 256
const FLOOR_DEFAULT_TEX_SIZE: int = 512
const DEFAULT_DUST_TEX_SIZE: int = 32
const DEFAULT_CONTACT_SHADOW_SIZE: int = 128
const MIN_CONTACT_SHADOW_SIZE: int = 32
const MAX_CONTACT_SHADOW_SIZE: int = 256
const MIN_TEX_SIZE: int = 16
const MAX_TEX_SIZE: int = 1024

const WOOD_PRESET_DESK: String = "desk_wood"
const WOOD_PRESET_SHELF: String = "shelf_wood"
const WOOD_PRESET_FLOOR: String = "floor_wood"

const COVER_STYLE_LEATHER: String = "leather"
const COVER_STYLE_LINEN: String = "linen"
const COVER_STYLE_MATTE_BOARD: String = "matte_board"

const PAPER_KIND_OPEN_PAGE: String = "open_page"
const PAPER_KIND_PAPER_PAGE: String = "paper_page"
const PAPER_KIND_PAGE_EDGES: String = "page_edges"

const CONTACT_SHADOW_SHAPE_RADIAL: String = "radial"
const CONTACT_SHADOW_SHAPE_ROUNDED_RECT: String = "rounded_rect"

const FLOOR_PLANK_ROWS: int = 8
const FLOOR_SEGMENTS_PER_ROW: int = 2
const FLOOR_ROW_SHIFTS: Array[float] = [0.06, 0.31, 0.15, 0.40, 0.22, 0.47, 0.11, 0.35]


static func clamp_tex_size(tex_size: int) -> int:
	if tex_size <= 0:
		return MIN_TEX_SIZE
	return clampi(tex_size, MIN_TEX_SIZE, MAX_TEX_SIZE)


static func clamp_contact_shadow_size(tex_size: int) -> int:
	if tex_size <= 0:
		return MIN_CONTACT_SHADOW_SIZE
	return clampi(tex_size, MIN_CONTACT_SHADOW_SIZE, MAX_CONTACT_SHADOW_SIZE)


static func normalize_contact_shadow_shape(shape: String) -> String:
	var clean: String = shape.strip_edges().to_lower()
	if clean == CONTACT_SHADOW_SHAPE_ROUNDED_RECT:
		return CONTACT_SHADOW_SHAPE_ROUNDED_RECT
	return CONTACT_SHADOW_SHAPE_RADIAL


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
	if resolved_preset == WOOD_PRESET_FLOOR:
		return _bake_floor_wood_maps(safe_size, seed_val)
	return _bake_noble_wood_maps(safe_size, resolved_preset == WOOD_PRESET_DESK, seed_val)


static func _bake_noble_wood_maps(
	safe_size: int,
	is_desk: bool,
	seed_val: int
) -> Dictionary:
	# Ruídos retangulares seamless comprimidos em X -> fibras e poros naturalmente alongados no eixo U sem emenda
	var macro_w: int = maxi(8, safe_size / 6)
	var fiber_w: int = maxi(8, safe_size / 4)
	var pore_w: int = maxi(10, safe_size / 3)

	var macro_noise: PackedFloat32Array = _sample_seamless_noise_rect(
		macro_w,
		safe_size,
		seed_val,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.032 if is_desk else 0.038,
		3
	)
	var fiber_noise: PackedFloat32Array = _sample_seamless_noise_rect(
		fiber_w,
		safe_size,
		seed_val + 37,
		FastNoiseLite.TYPE_PERLIN,
		0.115 if is_desk else 0.105,
		3
	)
	var pore_noise: PackedFloat32Array = _sample_seamless_noise_rect(
		pore_w,
		safe_size,
		seed_val + 89,
		FastNoiseLite.TYPE_PERLIN,
		0.24,
		2
	)

	var total_pixels: int = safe_size * safe_size
	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels * 4)
	heights.resize(total_pixels)

	# desk_wood: nogueira/mogno quente envernizado; shelf_wood: madeira escura legível sob penumbra
	var col_dark: Color = Color(0.140, 0.074, 0.042, 1.0) if is_desk else Color(0.110, 0.080, 0.058, 1.0)
	var col_mid: Color = Color(0.240, 0.134, 0.076, 1.0) if is_desk else Color(0.188, 0.142, 0.104, 1.0)
	var col_warm: Color = Color(0.320, 0.194, 0.112, 1.0) if is_desk else Color(0.250, 0.194, 0.144, 1.0)
	var col_pore: Color = Color(0.058, 0.030, 0.018, 1.0) if is_desk else Color(0.048, 0.036, 0.028, 1.0)

	var rough_satin: float = 0.35 if is_desk else 0.49
	var rough_fiber: float = 0.51 if is_desk else 0.67
	var rough_pore: float = 0.88 if is_desk else 0.81

	var ring_cycles: float = 4.0 if is_desk else 3.0
	var fine_v_freq: float = float(clampi(safe_size / 6, 10, 44))
	var inv_size: float = 1.0 / float(safe_size)

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_offset: int = y * safe_size

		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = float(x) * inv_size

			var n_macro: float = _sample_rect_x(macro_noise, macro_w, y, u)
			var n_fiber: float = _sample_rect_x(fiber_noise, fiber_w, y, u)
			var n_pore_raw: float = _sample_rect_x(pore_noise, pore_w, y, u)

			# Anéis de crescimento suaves apenas na cor (sem ondulações almofadadas no heightmap)
			var ring_raw: float = sin((v * ring_cycles + n_macro * 1.15) * TAU) * 0.5 + 0.5
			var ring_band: float = smoothstep(0.15, 0.85, ring_raw)

			# Fibras longitudinais finas de alta frequência ao longo do eixo U
			var fiber_wave: float = sin((v * fine_v_freq + n_macro * 1.55 + n_fiber * 0.55) * TAU) * 0.5 + 0.5
			var fiber_detail: float = clampf(fiber_wave * 0.52 + n_fiber * 0.48, 0.0, 1.0)

			# Micro-poros alongados escuros e foscos
			var pore_signal: float = clampf(n_pore_raw * 0.65 + (1.0 - fiber_detail) * 0.35, 0.0, 1.0)
			var pore_mask: float = smoothstep(0.68, 0.88, pore_signal)

			var grain_t: float = clampf(ring_band * 0.58 + fiber_detail * 0.42, 0.0, 1.0)
			var wood_col: Color = col_dark.lerp(col_mid, grain_t * 2.0) if grain_t < 0.5 else col_mid.lerp(col_warm, (grain_t - 0.5) * 2.0)
			var final_col: Color = wood_col.lerp(col_pore, pore_mask * 0.65)
			_write_rgba8(albedo_bytes, idx, final_col)

			# Plano de altura limpo + micro-relevo fino das fibras + cavidade dos micro-poros
			heights[idx] = clampf(0.76 + (fiber_detail - 0.5) * 0.24 - pore_mask * 0.52, 0.0, 1.0)

			var body_rough: float = lerpf(rough_satin, rough_fiber, 1.0 - grain_t * 0.75 - fiber_detail * 0.25)
			var rough_val: float = clampf(lerpf(body_rough, rough_pore, pore_mask), 0.30, 0.94)
			_write_gray_rgba8(rough_bytes, idx, rough_val)

	var normal_strength: float = 2.6 if is_desk else 2.8
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, normal_strength, true)

	return {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}


static func _bake_floor_wood_maps(safe_size: int, seed_val: int) -> Dictionary:
	var primary_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.022,
		4
	)
	var fine_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val + 41,
		FastNoiseLite.TYPE_PERLIN,
		0.095,
		3
	)

	var total_planks: int = FLOOR_PLANK_ROWS * FLOOR_SEGMENTS_PER_ROW
	var p_tone: PackedFloat32Array = PackedFloat32Array()
	var p_warm: PackedFloat32Array = PackedFloat32Array()
	var p_phase_x: PackedInt32Array = PackedInt32Array()
	var p_phase_y: PackedInt32Array = PackedInt32Array()
	var p_height_off: PackedFloat32Array = PackedFloat32Array()
	var p_rough_off: PackedFloat32Array = PackedFloat32Array()
	var p_ring_scale: PackedFloat32Array = PackedFloat32Array()

	p_tone.resize(total_planks)
	p_warm.resize(total_planks)
	p_phase_x.resize(total_planks)
	p_phase_y.resize(total_planks)
	p_height_off.resize(total_planks)
	p_rough_off.resize(total_planks)
	p_ring_scale.resize(total_planks)

	for pid: int in range(total_planks):
		p_tone[pid] = lerpf(0.74, 1.26, _plank_hash_unit(pid, 1, seed_val))
		p_warm[pid] = lerpf(-0.014, 0.014, _plank_hash_unit(pid, 2, seed_val))
		p_phase_x[pid] = int(_plank_hash_unit(pid, 3, seed_val) * float(safe_size)) % safe_size
		p_phase_y[pid] = int(_plank_hash_unit(pid, 4, seed_val) * float(safe_size)) % safe_size
		p_height_off[pid] = lerpf(-0.045, 0.045, _plank_hash_unit(pid, 5, seed_val))
		p_rough_off[pid] = lerpf(-0.065, 0.065, _plank_hash_unit(pid, 6, seed_val))
		p_ring_scale[pid] = lerpf(0.85, 1.22, _plank_hash_unit(pid, 7, seed_val))

	var total_pixels: int = safe_size * safe_size
	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels * 4)
	heights.resize(total_pixels)

	var plank_px_y: float = float(safe_size) / float(FLOOR_PLANK_ROWS)
	var plank_px_x: float = float(safe_size) / float(FLOOR_SEGMENTS_PER_ROW)
	var groove_y: float = minf(0.145, maxf(0.028, 0.55 / plank_px_y))
	var bevel_y: float = minf(0.30, maxf(0.13, 1.15 / plank_px_y))
	var ao_y: float = minf(0.36, maxf(0.22, 1.40 / plank_px_y))

	var groove_x: float = minf(0.045, maxf(0.008, 0.55 / plank_px_x))
	var bevel_x: float = minf(0.095, maxf(0.040, 1.15 / plank_px_x))
	var ao_x: float = minf(0.125, maxf(0.070, 1.40 / plank_px_x))

	var inv_size: float = 1.0 / float(safe_size)
	var size_f: float = float(safe_size)
	var rows_f: float = float(FLOOR_PLANK_ROWS)
	var segs_f: float = float(FLOOR_SEGMENTS_PER_ROW)

	# Nogueira / carvalho envelhecido escuro (sem cores saturadas)
	var dark_r: float = 0.040
	var dark_g: float = 0.028
	var dark_b: float = 0.020
	var light_r: float = 0.118
	var light_g: float = 0.084
	var light_b: float = 0.056
	var groove_r: float = 0.007
	var groove_g: float = 0.005
	var groove_b: float = 0.004

	for y: int in range(safe_size):
		var v: float = (float(y) + 0.5) * inv_size
		var row_coord: float = v * rows_f
		var row_floor: float = floor(row_coord)
		var row_idx: int = int(row_floor) % FLOOR_PLANK_ROWS
		var row_local: float = row_coord - row_floor
		var dist_y: float = minf(row_local, 1.0 - row_local)
		var row_shift: float = FLOOR_ROW_SHIFTS[row_idx]

		var profile_y: float = smoothstep(groove_y, bevel_y, dist_y)
		var groove_mask_y: float = 1.0 - smoothstep(groove_y * 0.70, groove_y * 1.35, dist_y)
		var ao_mask_y: float = 1.0 - smoothstep(groove_y, ao_y, dist_y)

		var row_y_px: int = int(row_local * size_f * 0.5)
		var row_base_id: int = row_idx * FLOOR_SEGMENTS_PER_ROW
		var row_offset: int = y * safe_size

		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = (float(x) + 0.5) * inv_size
			var seg_coord: float = fposmod(u + row_shift, 1.0) * segs_f
			var seg_floor: float = floor(seg_coord)
			var seg_idx: int = int(seg_floor) % FLOOR_SEGMENTS_PER_ROW
			var seg_local: float = seg_coord - seg_floor
			var dist_x: float = minf(seg_local, 1.0 - seg_local)

			var profile_x: float = smoothstep(groove_x, bevel_x, dist_x)
			var groove_mask_x: float = 1.0 - smoothstep(groove_x * 0.70, groove_x * 1.35, dist_x)
			var ao_mask_x: float = 1.0 - smoothstep(groove_x, ao_x, dist_x)

			var pid: int = row_base_id + seg_idx

			# Amostragem local por tábua: tileável em X/Y e interrompida nas emendas
			var nx: int = (int(seg_local * size_f * 0.5) + p_phase_x[pid]) % safe_size
			var ny: int = (row_y_px + p_phase_y[pid]) % safe_size
			var ny_row: int = ny * safe_size
			var n_big: float = primary_noise[ny_row + nx]
			var n_fine: float = fine_noise[ny_row + nx]
			var streak_x: int = (int(seg_local * size_f * 0.18) + p_phase_x[pid]) % safe_size
			var streak_sample: float = fine_noise[ny_row + streak_x]

			var ring_wave: float = sin((row_local * 2.4 * p_ring_scale[pid] + n_big * 1.65 + streak_sample * 0.28) * TAU) * 0.5 + 0.5
			var fiber: float = sin((row_local * 11.0 + seg_local * 1.2 + n_fine * 2.0) * TAU) * 0.5 + 0.5
			var grain: float = clampf(ring_wave * 0.58 + streak_sample * 0.26 + fiber * 0.16, 0.0, 1.0)

			var bevel_profile: float = profile_y * profile_x
			var groove_mask: float = maxf(groove_mask_y, groove_mask_x)
			var ao_mask: float = maxf(ao_mask_y, ao_mask_x)

			var plank_surface: float = clampf(
				0.80 + p_height_off[pid] + (grain - 0.5) * 0.13 + (n_fine - 0.5) * 0.05,
				0.55,
				0.98
			)
			heights[idx] = clampf(lerpf(0.02, plank_surface, bevel_profile), 0.0, 1.0)

			var tone: float = p_tone[pid]
			var warm: float = p_warm[pid]
			var r: float = clampf(lerpf(dark_r, light_r, grain) * tone + warm, 0.0, 1.0)
			var g: float = clampf(lerpf(dark_g, light_g, grain) * tone + warm * 0.55, 0.0, 1.0)
			var b: float = clampf(lerpf(dark_b, light_b, grain) * tone - warm * 0.25, 0.0, 1.0)

			var ao_factor: float = 1.0 - ao_mask * 0.52
			var g_mix: float = groove_mask * 0.92
			r = lerpf(r * ao_factor, groove_r, g_mix)
			g = lerpf(g * ao_factor, groove_g, g_mix)
			b = lerpf(b * ao_factor, groove_b, g_mix)

			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(round(r * 255.0)), 0, 255)
			albedo_bytes[off + 1] = clampi(int(round(g * 255.0)), 0, 255)
			albedo_bytes[off + 2] = clampi(int(round(b * 255.0)), 0, 255)
			albedo_bytes[off + 3] = 255

			var pore: float = (1.0 - grain) * 0.65 + (1.0 - n_fine) * 0.35
			var body_rough: float = clampf(lerpf(0.50, 0.70, pore) + p_rough_off[pid], 0.48, 0.74)
			var rough_val: float = clampf(
				lerpf(body_rough, 0.98, clampf(ao_mask * 0.42 + groove_mask * 0.96, 0.0, 1.0)),
				0.48,
				0.99
			)
			var rough_byte: int = clampi(int(round(rough_val * 255.0)), 0, 255)
			rough_bytes[off] = rough_byte
			rough_bytes[off + 1] = rough_byte
			rough_bytes[off + 2] = rough_byte
			rough_bytes[off + 3] = 255

	var normal_strength: float = 4.2 + (size_f / 256.0) * 1.8
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, normal_strength, true)

	return {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}


static func _plank_hash_unit(plank_id: int, salt: int, seed_val: int) -> float:
	var h: int = (2166136261 ^ (plank_id * 374761393) ^ (salt * 668265263) ^ (seed_val * 1274126177)) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	h = (h ^ (h >> 16)) & 0x7FFFFFFF
	return float(posmod(h, 100000)) / 99999.0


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


static func bake_contact_shadow_image(
	shape: String = CONTACT_SHADOW_SHAPE_RADIAL,
	tex_size: int = DEFAULT_CONTACT_SHADOW_SIZE
) -> Image:
	var safe_size: int = clamp_contact_shadow_size(tex_size)
	var resolved_shape: String = normalize_contact_shadow_shape(shape)
	var is_rect: bool = resolved_shape == CONTACT_SHADOW_SHAPE_ROUNDED_RECT
	var total_pixels: int = safe_size * safe_size
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(total_pixels * 4)

	# RGB preto-quente profundo (~0.03, 0.02, 0.015)
	var r_byte: int = 8
	var g_byte: int = 5
	var b_byte: int = 4
	var half: float = maxf(float(safe_size - 1) * 0.5, 0.5)

	for y: int in range(safe_size):
		var dy: float = (float(y) - half) / half
		var row_offset: int = y * safe_size
		for x: int in range(safe_size):
			var dx: float = (float(x) - half) / half
			var alpha: float = 0.0

			if is_rect:
				# SDF de retângulo com cantos arredondados zerando antes das bordas (zero recorte quadrado)
				var qx: float = absf(dx) - 0.38
				var qy: float = absf(dy) - 0.38
				var out_len: float = sqrt(maxf(qx, 0.0) * maxf(qx, 0.0) + maxf(qy, 0.0) * maxf(qy, 0.0))
				var sdf: float = out_len + minf(maxf(qx, qy), 0.0) - 0.14
				if sdf <= 0.0:
					alpha = lerpf(0.98, 0.84, smoothstep(-0.36, 0.0, sdf))
				else:
					var t_out: float = clampf(sdf / 0.36, 0.0, 1.0)
					var falloff: float = 1.0 - smoothstep(0.0, 1.0, t_out)
					alpha = 0.84 * pow(falloff, 1.8)
			else:
				var dist: float = sqrt(dx * dx + dy * dy)
				var env: float = 1.0 - smoothstep(0.45, 0.94, dist)
				alpha = clampf(exp(-dist * dist * 2.5) * env, 0.0, 1.0)

			var off: int = (row_offset + x) * 4
			bytes[off] = r_byte
			bytes[off + 1] = g_byte
			bytes[off + 2] = b_byte
			bytes[off + 3] = clampi(int(round(clampf(alpha, 0.0, 1.0) * 255.0)), 0, 255)

	return Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, bytes)


static func bake_book_cover_maps(
	style: String,
	base_color: Color,
	seed_val: int = 202,
	tex_size: int = DEFAULT_TEX_SIZE
) -> Dictionary:
	var safe_size: int = clamp_tex_size(tex_size)
	var resolved_style: String = normalize_book_cover_style(style)
	var is_leather: bool = resolved_style == COVER_STYLE_LEATHER
	var is_linen: bool = resolved_style == COVER_STYLE_LINEN
	var has_gold_fillets: bool = is_leather or (is_linen and posmod(seed_val, 2) == 0)
	var total_pixels: int = safe_size * safe_size

	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var metallic_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels * 4)
	heights.resize(total_pixels)
	if has_gold_fillets:
		metallic_bytes.resize(total_pixels * 4)

	var macro_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.032,
		3
	)
	var detail_noise: PackedFloat32Array = _sample_seamless_noise_rect(
		safe_size,
		safe_size,
		seed_val + 53,
		FastNoiseLite.TYPE_CELLULAR if is_leather else FastNoiseLite.TYPE_PERLIN,
		0.175 if is_leather else 0.125,
		1 if is_leather else 3,
		FastNoiseLite.RETURN_DISTANCE2_SUB
	)
	var micro_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val + 109,
		FastNoiseLite.TYPE_PERLIN,
		0.22,
		2
	)

	var inv_size: float = 1.0 / float(safe_size)
	var thread_cycles: float = float(clampi(safe_size / 4, 8, 56))
	var cell_px: int = maxi(1, safe_size / 32)
	var aged_gold: Color = Color(0.36, 0.28, 0.14, 1.0)

	for y: int in range(safe_size):
		var v: float = (float(y) + 0.5) * inv_size
		var row_offset: int = y * safe_size
		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = (float(x) + 0.5) * inv_size
			var n_macro: float = macro_noise[idx]
			var n_det: float = detail_noise[idx]
			var n_micro: float = micro_noise[idx]

			var height_val: float = 0.5
			var shade_mul: float = 1.0
			var rough_val: float = 0.85

			if is_leather:
				# RETURN_DISTANCE2_SUB: 0 nos vincos/poros entre células, alto no centro polido dos grãos
				var pebble: float = smoothstep(0.06, 0.72, n_det)
				var crease: float = 1.0 - smoothstep(0.0, 0.24, n_det)
				var wear: float = smoothstep(0.56, 0.90, n_macro)
				height_val = clampf(pebble * 0.74 + n_micro * 0.14 + n_macro * 0.12 - crease * 0.22, 0.0, 1.0)
				shade_mul = 0.76 + pebble * 0.26 + wear * 0.12 - crease * 0.14
				var body_rough: float = lerpf(0.84, 0.42, clampf(pebble * 0.72 + wear * 0.28, 0.0, 1.0))
				rough_val = clampf(lerpf(body_rough, 0.90, crease * 0.75), 0.36, 0.94)
			elif is_linen:
				# Trama entrelaçada horizontal (trama) + vertical (urdidura) com variação orgânica por fio
				var warp_profile: float = sin((u * thread_cycles + n_macro * 0.18) * TAU) * 0.5 + 0.5
				var weft_profile: float = sin((v * thread_cycles + n_macro * 0.18) * TAU) * 0.5 + 0.5
				var warp_ridge: float = smoothstep(0.12, 0.88, warp_profile)
				var weft_ridge: float = smoothstep(0.12, 0.88, weft_profile)
				var over_warp: bool = ((x / cell_px) + (y / cell_px)) % 2 == 0
				var strand_top: float = warp_ridge if over_warp else weft_ridge
				var strand_under: float = weft_ridge if over_warp else warp_ridge
				var weave: float = strand_top * 0.72 + strand_under * 0.18 + (warp_ridge * weft_ridge) * 0.10
				height_val = clampf(weave * 0.78 + n_micro * 0.14 + n_macro * 0.08, 0.0, 1.0)
				shade_mul = 0.80 + weave * 0.28 + (n_macro - 0.5) * 0.10
				rough_val = clampf(lerpf(0.96, 0.70, weave * 0.74 + n_macro * 0.26), 0.66, 0.98)
			else:
				# Papelão/cartonagem envelhecida com fibras curtas e manchas sutis
				var fiber_a: float = sin((u * 16.0 + v * 5.0 + n_det * 2.4) * TAU) * 0.5 + 0.5
				var fiber_b: float = sin((u * 6.0 - v * 14.0 + n_micro * 2.1) * TAU) * 0.5 + 0.5
				var fibers: float = fiber_a * 0.55 + fiber_b * 0.45
				height_val = clampf(n_det * 0.44 + fibers * 0.34 + n_micro * 0.22, 0.0, 1.0)
				var age_patch: float = (n_macro - 0.5) * 0.16
				shade_mul = 0.84 + height_val * 0.24 + age_patch
				rough_val = clampf(lerpf(0.97, 0.78, height_val * 0.68 + n_macro * 0.32), 0.76, 0.98)

			var final_col: Color = Color(
				clampf(base_color.r * shade_mul, 0.0, 1.0),
				clampf(base_color.g * shade_mul, 0.0, 1.0),
				clampf(base_color.b * shade_mul, 0.0, 1.0),
				1.0
			)

			if has_gold_fillets:
				var fillet_mask: float = _sample_gold_fillet_mask(u, v, safe_size, is_leather, seed_val)
				if fillet_mask > 0.001:
					var patina: float = lerpf(0.86, 1.04, n_macro * 0.7 + n_micro * 0.3)
					var gold_col: Color = Color(
						clampf(aged_gold.r * patina, 0.0, 1.0),
						clampf(aged_gold.g * patina, 0.0, 1.0),
						clampf(aged_gold.b * patina, 0.0, 1.0),
						1.0
					)
					final_col = final_col.lerp(gold_col, fillet_mask * 0.34)
					var gold_rough: float = lerpf(0.26, 0.34, 1.0 - n_macro)
					rough_val = lerpf(rough_val, gold_rough, fillet_mask)
					# Micro-relevo gravado (debossing sutil) ao longo dos filetes
					height_val = clampf(height_val - fillet_mask * 0.14, 0.0, 1.0)
				var metal_val: float = clampf(fillet_mask * 0.56, 0.0, 0.56)
				_write_gray_rgba8(metallic_bytes, idx, metal_val)

			heights[idx] = height_val
			_write_rgba8(albedo_bytes, idx, final_col)
			_write_gray_rgba8(rough_bytes, idx, rough_val)

	var normal_strength: float = 3.0 if is_leather else (2.6 if is_linen else 1.7)
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, normal_strength, true)

	var result: Dictionary = {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}
	if has_gold_fillets:
		result["metallic"] = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, metallic_bytes)
	return result


static func _sample_gold_fillet_mask(
	u: float,
	v: float,
	tex_size: int,
	is_leather: bool,
	seed_val: int
) -> float:
	var inv_size: float = 1.0 / float(tex_size)
	var line_half: float = maxf(0.0045, 1.15 * inv_size)
	var inner_half: float = maxf(0.0038, 1.0 * inv_size)
	var band_a: float = 0.075 + float(posmod(seed_val, 5) - 2) * 0.005
	var band_b: float = 1.0 - band_a
	var sub_off: float = 0.024
	var side_margin: float = 0.085

	var dv_top: float = absf(v - band_a)
	var dv_bot: float = absf(v - band_b)
	var h_main: float = maxf(
		1.0 - smoothstep(line_half * 0.45, line_half, dv_top),
		1.0 - smoothstep(line_half * 0.45, line_half, dv_bot)
	)

	if not is_leather:
		var thin_half: float = maxf(0.0040, 1.05 * inv_size)
		var h_linen: float = maxf(
			1.0 - smoothstep(thin_half * 0.45, thin_half, dv_top),
			1.0 - smoothstep(thin_half * 0.45, thin_half, dv_bot)
		)
		return clampf(h_linen, 0.0, 1.0)

	var dv_top_sub: float = absf(v - (band_a + sub_off))
	var dv_bot_sub: float = absf(v - (band_b - sub_off))
	var h_sub: float = maxf(
		1.0 - smoothstep(inner_half * 0.45, inner_half, dv_top_sub),
		1.0 - smoothstep(inner_half * 0.45, inner_half, dv_bot_sub)
	)

	var in_v_frame: float = 1.0 if (v >= band_a - line_half and v <= band_b + line_half) else 0.0
	var in_u_frame: float = 1.0 if (u >= side_margin - inner_half and u <= 1.0 - side_margin + inner_half) else 0.0

	var du_left: float = absf(u - side_margin)
	var du_right: float = absf(u - (1.0 - side_margin))
	var v_rule: float = maxf(
		1.0 - smoothstep(inner_half * 0.45, inner_half, du_left),
		1.0 - smoothstep(inner_half * 0.45, inner_half, du_right)
	) * in_v_frame

	return clampf(maxf(h_main, maxf(h_sub * 0.85 * in_u_frame, v_rule * 0.80)), 0.0, 1.0)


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
		0.032,
		3
	)
	var grain_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		seed_val + 71,
		FastNoiseLite.TYPE_PERLIN,
		0.16,
		3
	)

	var paper_ivory: Color = Color(0.86, 0.81, 0.70, 1.0)
	var paper_warm: Color = Color(0.75, 0.68, 0.56, 1.0)
	var edge_light: Color = Color(0.82, 0.76, 0.62, 1.0)
	var edge_crevice: Color = Color(0.46, 0.40, 0.30, 1.0)

	var inv_size: float = 1.0 / float(safe_size)
	var leaf_stripes: float = float(clampi(safe_size / 3, 14, 64))
	var sig_count: float = 7.0

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_offset: int = y * safe_size
		var row_leaf_jitter: float = macro_noise[row_offset] * 0.18

		var sig_coord: float = v * sig_count
		var sig_idx: int = int(floor(sig_coord))
		var sig_local: float = sig_coord - floor(sig_coord)
		var sig_dist: float = minf(sig_local, 1.0 - sig_local)
		var sig_groove: float = 1.0 - smoothstep(0.0, 0.14, sig_dist)
		var sig_tint: float = 0.93 + float((sig_idx * 13 + seed_val) % 5) * 0.03

		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = float(x) * inv_size
			var n_macro: float = macro_noise[idx]
			var n_grain: float = grain_noise[idx]

			if is_edges:
				# Estrias densas de folhas agrupadas em cadernos (signatures) com micro-sombras reais
				var stripe_primary: float = sin((v * leaf_stripes + row_leaf_jitter) * TAU) * 0.5 + 0.5
				var stripe_secondary: float = sin((v * leaf_stripes * 2.0 + n_macro * 0.35) * TAU) * 0.5 + 0.5
				var leaf_h: float = clampf(stripe_primary * 0.60 + stripe_secondary * 0.22 + n_grain * 0.18, 0.0, 1.0)
				var height_val: float = clampf(leaf_h * (1.0 - sig_groove * 0.58), 0.0, 1.0)
				heights[idx] = height_val

				var base_edge: Color = edge_crevice.lerp(edge_light, clampf(height_val * 0.85 + n_macro * 0.15, 0.0, 1.0))
				var col: Color = Color(
					clampf(base_edge.r * sig_tint * (1.0 - sig_groove * 0.32), 0.0, 1.0),
					clampf(base_edge.g * sig_tint * (1.0 - sig_groove * 0.34), 0.0, 1.0),
					clampf(base_edge.b * sig_tint * (1.0 - sig_groove * 0.36), 0.0, 1.0),
					1.0
				)
				_write_rgba8(albedo_bytes, idx, col)
				var rough_val: float = clampf(lerpf(0.96, 0.78, leaf_h) + sig_groove * 0.08, 0.74, 0.99)
				_write_gray_rgba8(rough_bytes, idx, rough_val)
			else:
				# Papel algodão quente/marfim de grão fino sem ruído exagerado
				var edge_dist: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
				var border_age: float = 1.0 - smoothstep(0.0, 0.14, edge_dist)
				var cotton_grain: float = clampf(n_grain * 0.62 + n_macro * 0.38, 0.0, 1.0)
				var stain: float = clampf(border_age * 0.58 + (1.0 - n_macro) * 0.24 + (1.0 - n_grain) * 0.18, 0.0, 1.0)
				heights[idx] = clampf(0.50 + (cotton_grain - 0.5) * 0.55, 0.0, 1.0)

				var col: Color = paper_ivory.lerp(paper_warm, stain * 0.56)
				_write_rgba8(albedo_bytes, idx, col)
				var rough_val: float = clampf(lerpf(0.80, 0.96, 0.42 + (1.0 - cotton_grain) * 0.38 + border_age * 0.20), 0.76, 0.98)
				_write_gray_rgba8(rough_bytes, idx, rough_val)

	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, 2.8 if is_edges else 1.25, is_edges)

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
	return _sample_seamless_noise_rect(
		size,
		size,
		seed_val,
		noise_type,
		frequency,
		octaves,
		FastNoiseLite.RETURN_DISTANCE
	)


static func _sample_seamless_noise_rect(
	width: int,
	height: int,
	seed_val: int,
	noise_type: FastNoiseLite.NoiseType,
	frequency: float,
	octaves: int,
	cellular_return: FastNoiseLite.CellularReturnType = FastNoiseLite.RETURN_DISTANCE
) -> PackedFloat32Array:
	var safe_w: int = maxi(width, 2)
	var safe_h: int = maxi(height, 2)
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
		noise.cellular_return_type = cellular_return

	var total_pixels: int = safe_w * safe_h
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(total_pixels)

	var seamless_img: Image = noise.get_seamless_image(safe_w, safe_h, false, false, 0.12, true)
	if seamless_img != null and seamless_img.get_width() == safe_w and seamless_img.get_height() == safe_h:
		var raw: PackedByteArray = seamless_img.get_data()
		if raw.size() == total_pixels:
			for i: int in range(total_pixels):
				out[i] = float(raw[i]) / 255.0
			return out

	for y: int in range(safe_h):
		var row_off: int = y * safe_w
		for x: int in range(safe_w):
			out[row_off + x] = clampf(noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5, 0.0, 1.0)
	return out


static func _sample_rect_x(
	noise: PackedFloat32Array,
	width: int,
	y: int,
	u: float
) -> float:
	var fx: float = fposmod(u, 1.0) * float(width)
	var x0: int = int(floor(fx)) % width
	var x1: int = (x0 + 1) % width
	var frac: float = fx - floor(fx)
	var row_off: int = y * width
	return lerpf(noise[row_off + x0], noise[row_off + x1], frac)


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