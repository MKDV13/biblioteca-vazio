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

const NEUTRAL_SEED_LEATHER: int = 202
const NEUTRAL_SEED_LINEN: int = 221
const NEUTRAL_SEED_MATTE_BOARD: int = 240

const BINDING_GRAIN_DEFAULT_TEX_SIZE: int = 256
const BINDING_GRAIN_MAX_TEX_SIZE: int = 256
const SEED_BINDING_MICRO_LINEN: int = 271
const SEED_BINDING_MICRO_LEATHER: int = 283
const SEED_BINDING_MICRO_MATTE_BOARD: int = 293

const PAPER_KIND_OPEN_PAGE: String = "open_page"
const PAPER_KIND_PAPER_PAGE: String = "paper_page"
const PAPER_KIND_PAGE_EDGES: String = "page_edges"

const CONTACT_SHADOW_SHAPE_RADIAL: String = "radial"
const CONTACT_SHADOW_SHAPE_ROUNDED_RECT: String = "rounded_rect"

const FLOOR_PLANK_ROWS: int = 8
const FLOOR_SEGMENTS_PER_ROW: int = 2
const FLOOR_ROW_SHIFTS: Array[float] = [0.06, 0.31, 0.15, 0.40, 0.22, 0.47, 0.11, 0.35]

static var _taygeta_wall_texture_cache: Dictionary = {}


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


static func normalize_binding_micro_style(style: String) -> String:
	var clean: String = style.strip_edges().to_lower()
	if clean == COVER_STYLE_LEATHER or clean == COVER_STYLE_MATTE_BOARD:
		return clean
	return COVER_STYLE_LINEN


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
	rough_bytes.resize(total_pixels)
	heights.resize(total_pixels)

	# desk_wood: nogueira/mogno quente envernizado; shelf_wood: madeira escura legível sob penumbra
	var dark_r: float = 0.140 if is_desk else 0.110
	var dark_g: float = 0.074 if is_desk else 0.080
	var dark_b: float = 0.042 if is_desk else 0.058
	var mid_r: float = 0.240 if is_desk else 0.188
	var mid_g: float = 0.134 if is_desk else 0.142
	var mid_b: float = 0.076 if is_desk else 0.104
	var warm_r: float = 0.320 if is_desk else 0.250
	var warm_g: float = 0.194 if is_desk else 0.194
	var warm_b: float = 0.112 if is_desk else 0.144
	var pore_r: float = 0.058 if is_desk else 0.048
	var pore_g: float = 0.030 if is_desk else 0.036
	var pore_b: float = 0.018 if is_desk else 0.028

	var rough_satin: float = 0.35 if is_desk else 0.49
	var rough_fiber: float = 0.51 if is_desk else 0.67
	var rough_pore: float = 0.88 if is_desk else 0.81

	var ring_cycles: float = 4.0 if is_desk else 3.0
	var fine_v_freq: float = float(clampi(safe_size / 6, 10, 44))
	var inv_size: float = 1.0 / float(safe_size)

	# Tabelas 1D pré-computadas para amostragem horizontal seamless (OPT-09)
	var macro_x0_lut: PackedInt32Array = PackedInt32Array()
	var macro_x1_lut: PackedInt32Array = PackedInt32Array()
	var macro_frac_lut: PackedFloat32Array = PackedFloat32Array()
	var fiber_x0_lut: PackedInt32Array = PackedInt32Array()
	var fiber_x1_lut: PackedInt32Array = PackedInt32Array()
	var fiber_frac_lut: PackedFloat32Array = PackedFloat32Array()
	var pore_x0_lut: PackedInt32Array = PackedInt32Array()
	var pore_x1_lut: PackedInt32Array = PackedInt32Array()
	var pore_frac_lut: PackedFloat32Array = PackedFloat32Array()
	macro_x0_lut.resize(safe_size)
	macro_x1_lut.resize(safe_size)
	macro_frac_lut.resize(safe_size)
	fiber_x0_lut.resize(safe_size)
	fiber_x1_lut.resize(safe_size)
	fiber_frac_lut.resize(safe_size)
	pore_x0_lut.resize(safe_size)
	pore_x1_lut.resize(safe_size)
	pore_frac_lut.resize(safe_size)

	var macro_wf: float = float(macro_w)
	var fiber_wf: float = float(fiber_w)
	var pore_wf: float = float(pore_w)
	for x: int in range(safe_size):
		var u_lut: float = float(x) * inv_size
		var fm: float = u_lut * macro_wf
		var m_fl: float = floor(fm)
		var mx0: int = int(m_fl) % macro_w
		macro_x0_lut[x] = mx0
		macro_x1_lut[x] = (mx0 + 1) % macro_w
		macro_frac_lut[x] = fm - m_fl

		var ff: float = u_lut * fiber_wf
		var f_fl: float = floor(ff)
		var fx0: int = int(f_fl) % fiber_w
		fiber_x0_lut[x] = fx0
		fiber_x1_lut[x] = (fx0 + 1) % fiber_w
		fiber_frac_lut[x] = ff - f_fl

		var fp: float = u_lut * pore_wf
		var p_fl: float = floor(fp)
		var px0: int = int(p_fl) % pore_w
		pore_x0_lut[x] = px0
		pore_x1_lut[x] = (px0 + 1) % pore_w
		pore_frac_lut[x] = fp - p_fl

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_offset: int = y * safe_size
		var macro_row: int = y * macro_w
		var fiber_row: int = y * fiber_w
		var pore_row: int = y * pore_w

		for x: int in range(safe_size):
			var idx: int = row_offset + x

			var m0: float = macro_noise[macro_row + macro_x0_lut[x]]
			var n_macro: float = m0 + (macro_noise[macro_row + macro_x1_lut[x]] - m0) * macro_frac_lut[x]

			var f0: float = fiber_noise[fiber_row + fiber_x0_lut[x]]
			var n_fiber: float = f0 + (fiber_noise[fiber_row + fiber_x1_lut[x]] - f0) * fiber_frac_lut[x]

			var p0: float = pore_noise[pore_row + pore_x0_lut[x]]
			var n_pore_raw: float = p0 + (pore_noise[pore_row + pore_x1_lut[x]] - p0) * pore_frac_lut[x]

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
			var wr: float = 0.0
			var wg: float = 0.0
			var wb: float = 0.0
			if grain_t < 0.5:
				var gt: float = grain_t * 2.0
				wr = dark_r + (mid_r - dark_r) * gt
				wg = dark_g + (mid_g - dark_g) * gt
				wb = dark_b + (mid_b - dark_b) * gt
			else:
				var gt: float = (grain_t - 0.5) * 2.0
				wr = mid_r + (warm_r - mid_r) * gt
				wg = mid_g + (warm_g - mid_g) * gt
				wb = mid_b + (warm_b - mid_b) * gt

			var pm: float = pore_mask * 0.65
			var r_val: float = wr + (pore_r - wr) * pm
			var g_val: float = wg + (pore_g - wg) * pm
			var b_val: float = wb + (pore_b - wb) * pm

			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(r_val * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 1] = clampi(int(g_val * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 2] = clampi(int(b_val * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 3] = 255

			# Plano de altura limpo + micro-relevo fino das fibras + cavidade dos micro-poros
			heights[idx] = clampf(0.76 + (fiber_detail - 0.5) * 0.24 - pore_mask * 0.52, 0.0, 1.0)

			var body_rough: float = rough_satin + (rough_fiber - rough_satin) * (1.0 - grain_t * 0.75 - fiber_detail * 0.25)
			var rough_val: float = clampf(body_rough + (rough_pore - body_rough) * pore_mask, 0.30, 0.94)
			rough_bytes[idx] = clampi(int(rough_val * 255.0 + 0.5), 0, 255)

	var normal_strength: float = 2.6 if is_desk else 2.8
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes)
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
	rough_bytes.resize(total_pixels)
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
			rough_bytes[idx] = clampi(int(round(rough_val * 255.0)), 0, 255)

	var normal_strength: float = 4.2 + (size_f / 256.0) * 1.8
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes)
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
	rough_bytes.resize(total_pixels)
	heights.resize(total_pixels)
	if has_gold_fillets:
		metallic_bytes.resize(total_pixels)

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
	var cell_px: int = maxi(2, safe_size / 64)
	var thread_cycles: float = float(safe_size) / float(cell_px * 2)
	var base_r: float = base_color.r
	var base_g: float = base_color.g
	var base_b: float = base_color.b
	var aged_gold_r: float = 0.78
	var aged_gold_g: float = 0.62
	var aged_gold_b: float = 0.30

	for y: int in range(safe_size):
		var v: float = (float(y) + 0.5) * inv_size
		var row_offset: int = y * safe_size
		var cell_y: int = y / cell_px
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
				var body_rough: float = 0.86 + (0.56 - 0.86) * clampf(pebble * 0.72 + wear * 0.28, 0.0, 1.0)
				rough_val = clampf(body_rough + (0.90 - body_rough) * (crease * 0.75), 0.50, 0.94)
			elif is_linen:
				# Trama entrelaçada horizontal (trama) + vertical (urdidura) alinhada ao cell_px (BUG-32)
				var warp_profile: float = sin((u * thread_cycles + n_macro * 0.18) * TAU) * 0.5 + 0.5
				var weft_profile: float = sin((v * thread_cycles + n_macro * 0.18) * TAU) * 0.5 + 0.5
				var warp_ridge: float = smoothstep(0.12, 0.88, warp_profile)
				var weft_ridge: float = smoothstep(0.12, 0.88, weft_profile)
				var over_warp: bool = ((x / cell_px) + cell_y) % 2 == 0
				var strand_top: float = warp_ridge if over_warp else weft_ridge
				var strand_under: float = weft_ridge if over_warp else warp_ridge
				var weave: float = strand_top * 0.72 + strand_under * 0.18 + (warp_ridge * weft_ridge) * 0.10
				height_val = clampf(weave * 0.78 + n_micro * 0.14 + n_macro * 0.08, 0.0, 1.0)
				shade_mul = 0.80 + weave * 0.28 + (n_macro - 0.5) * 0.10
				rough_val = clampf(0.96 + (0.74 - 0.96) * (weave * 0.74 + n_macro * 0.26), 0.72, 0.98)
			else:
				# Papelão/cartonagem envelhecida com fibras curtas e manchas sutis
				var fiber_a: float = sin((u * 16.0 + v * 5.0 + n_det * 2.4) * TAU) * 0.5 + 0.5
				var fiber_b: float = sin((u * 6.0 - v * 14.0 + n_micro * 2.1) * TAU) * 0.5 + 0.5
				var fibers: float = fiber_a * 0.55 + fiber_b * 0.45
				height_val = clampf(n_det * 0.44 + fibers * 0.34 + n_micro * 0.22, 0.0, 1.0)
				var age_patch: float = (n_macro - 0.5) * 0.16
				shade_mul = 0.84 + height_val * 0.24 + age_patch
				rough_val = clampf(0.97 + (0.78 - 0.97) * (height_val * 0.68 + n_macro * 0.32), 0.76, 0.98)

			var fr: float = clampf(base_r * shade_mul, 0.0, 1.0)
			var fg: float = clampf(base_g * shade_mul, 0.0, 1.0)
			var fb: float = clampf(base_b * shade_mul, 0.0, 1.0)

			if has_gold_fillets:
				var fillet_mask: float = _sample_gold_fillet_mask(u, v, safe_size, is_leather, seed_val)
				if fillet_mask > 0.001:
					var patina: float = 0.88 + (1.05 - 0.88) * (n_macro * 0.7 + n_micro * 0.3)
					var gold_r: float = clampf(aged_gold_r * patina, 0.0, 1.0)
					var gold_g: float = clampf(aged_gold_g * patina, 0.0, 1.0)
					var gold_b: float = clampf(aged_gold_b * patina, 0.0, 1.0)
					var gm: float = fillet_mask * 0.72
					fr = fr + (gold_r - fr) * gm
					fg = fg + (gold_g - fg) * gm
					fb = fb + (gold_b - fb) * gm
					var gold_rough: float = 0.22 + (0.28 - 0.22) * (1.0 - n_macro)
					rough_val = rough_val + (gold_rough - rough_val) * fillet_mask
					# Micro-relevo gravado (debossing sutil) ao longo dos filetes
					height_val = clampf(height_val - fillet_mask * 0.16, 0.0, 1.0)
				var metal_val: float = clampf(fillet_mask * 0.28, 0.0, 0.32)
				metallic_bytes[idx] = clampi(int(metal_val * 255.0 + 0.5), 0, 255)

			heights[idx] = height_val
			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(fr * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 1] = clampi(int(fg * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 2] = clampi(int(fb * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 3] = 255
			rough_bytes[idx] = clampi(int(rough_val * 255.0 + 0.5), 0, 255)

	var normal_strength: float = 2.1 if is_leather else (1.9 if is_linen else 1.4)
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, normal_strength, true)

	var result: Dictionary = {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}
	if has_gold_fillets:
		result["metallic"] = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, metallic_bytes)
	return result


static func bake_neutral_book_cover_style_maps(
	style: String,
	tex_size: int = DEFAULT_TEX_SIZE
) -> Dictionary:
	var safe_size: int = clamp_tex_size(tex_size)
	var resolved_style: String = normalize_book_cover_style(style)
	var is_leather: bool = resolved_style == COVER_STYLE_LEATHER
	var is_linen: bool = resolved_style == COVER_STYLE_LINEN
	var seed_val: int = NEUTRAL_SEED_LEATHER if is_leather else (NEUTRAL_SEED_LINEN if is_linen else NEUTRAL_SEED_MATTE_BOARD)
	var total_pixels: int = safe_size * safe_size

	var albedo_bytes: PackedByteArray = PackedByteArray()
	var orm_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	orm_bytes.resize(total_pixels * 2)
	heights.resize(total_pixels)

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
	var cell_px: int = maxi(2, safe_size / 64)
	var thread_cycles: float = float(safe_size) / float(cell_px * 2)

	for y: int in range(safe_size):
		var v: float = (float(y) + 0.5) * inv_size
		var row_offset: int = y * safe_size
		var cell_y: int = y / cell_px
		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = (float(x) + 0.5) * inv_size
			var n_macro: float = macro_noise[idx]
			var n_det: float = detail_noise[idx]
			var n_micro: float = micro_noise[idx]

			var height_val: float = 0.5
			var lum_val: float = 0.88
			var rough_val: float = 0.85
			var metal_val: float = 0.0

			if is_leather:
				var pebble: float = smoothstep(0.06, 0.72, n_det)
				var crease: float = 1.0 - smoothstep(0.0, 0.24, n_det)
				var wear: float = smoothstep(0.56, 0.90, n_macro)
				height_val = clampf(pebble * 0.74 + n_micro * 0.14 + n_macro * 0.12 - crease * 0.22, 0.0, 1.0)
				lum_val = clampf(0.74 + pebble * 0.20 + wear * 0.08 - crease * 0.10, 0.68, 1.0)
				var body_rough: float = 0.86 + (0.56 - 0.86) * clampf(pebble * 0.72 + wear * 0.28, 0.0, 1.0)
				rough_val = clampf(body_rough + (0.90 - body_rough) * (crease * 0.75), 0.50, 0.94)
			elif is_linen:
				var warp_profile: float = sin((u * thread_cycles + n_macro * 0.18) * TAU) * 0.5 + 0.5
				var weft_profile: float = sin((v * thread_cycles + n_macro * 0.18) * TAU) * 0.5 + 0.5
				var warp_ridge: float = smoothstep(0.12, 0.88, warp_profile)
				var weft_ridge: float = smoothstep(0.12, 0.88, weft_profile)
				var over_warp: bool = ((x / cell_px) + cell_y) % 2 == 0
				var strand_top: float = warp_ridge if over_warp else weft_ridge
				var strand_under: float = weft_ridge if over_warp else warp_ridge
				var weave: float = strand_top * 0.72 + strand_under * 0.18 + (warp_ridge * weft_ridge) * 0.10
				height_val = clampf(weave * 0.78 + n_micro * 0.14 + n_macro * 0.08, 0.0, 1.0)
				lum_val = clampf(0.76 + weave * 0.22 + (n_macro - 0.5) * 0.06, 0.70, 1.0)
				rough_val = clampf(0.96 + (0.74 - 0.96) * (weave * 0.74 + n_macro * 0.26), 0.72, 0.98)
			else:
				var fiber_a: float = sin((u * 16.0 + v * 5.0 + n_det * 2.4) * TAU) * 0.5 + 0.5
				var fiber_b: float = sin((u * 6.0 - v * 14.0 + n_micro * 2.1) * TAU) * 0.5 + 0.5
				var fibers: float = fiber_a * 0.55 + fiber_b * 0.45
				height_val = clampf(n_det * 0.44 + fibers * 0.34 + n_micro * 0.22, 0.0, 1.0)
				lum_val = clampf(0.78 + height_val * 0.18 + (n_macro - 0.5) * 0.10, 0.72, 1.0)
				rough_val = clampf(0.97 + (0.78 - 0.97) * (height_val * 0.68 + n_macro * 0.32), 0.76, 0.98)

			# Tom neutro grayscale/creme sutil pronto para tintura por INSTANCE_COLOR
			var fr: float = clampf(lum_val, 0.0, 1.0)
			var fg: float = clampf(lum_val * 0.985, 0.0, 1.0)
			var fb: float = clampf(lum_val * 0.96, 0.0, 1.0)

			if is_leather:
				var fillet_mask: float = _sample_gold_fillet_mask(u, v, safe_size, true, seed_val)
				if fillet_mask > 0.001:
					var gm: float = fillet_mask * 0.75
					fr = fr + (0.96 - fr) * gm
					fg = fg + (0.90 - fg) * gm
					fb = fb + (0.78 - fb) * gm
					var gold_rough: float = 0.22 + (0.28 - 0.22) * (1.0 - n_macro)
					rough_val = rough_val + (gold_rough - rough_val) * fillet_mask
					metal_val = clampf(fillet_mask * 0.28, 0.0, 0.32)
					height_val = clampf(height_val - fillet_mask * 0.16, 0.0, 1.0)

			heights[idx] = height_val
			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(fr * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 1] = clampi(int(fg * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 2] = clampi(int(fb * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 3] = 255

			var orm_off: int = idx * 2
			orm_bytes[orm_off] = clampi(int(rough_val * 255.0 + 0.5), 0, 255)
			orm_bytes[orm_off + 1] = clampi(int(metal_val * 255.0 + 0.5), 0, 255)

	var normal_strength: float = 2.1 if is_leather else (1.9 if is_linen else 1.4)
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var orm_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RG8, orm_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, normal_strength, true)

	return {
		"albedo": albedo_img,
		"orm": orm_img,
		"normal": normal_img,
	}


static func bake_binding_micro_texture_maps(
	style: String = COVER_STYLE_LINEN,
	seed_val: int = -1,
	tex_size: int = BINDING_GRAIN_DEFAULT_TEX_SIZE
) -> Dictionary:
	var safe_size: int = clampi(clamp_tex_size(tex_size), MIN_TEX_SIZE, BINDING_GRAIN_MAX_TEX_SIZE)
	var resolved_style: String = normalize_binding_micro_style(style)
	var is_leather: bool = resolved_style == COVER_STYLE_LEATHER
	var is_linen: bool = resolved_style == COVER_STYLE_LINEN
	var resolved_seed: int = seed_val
	if resolved_seed < 0:
		resolved_seed = (
			SEED_BINDING_MICRO_LEATHER
			if is_leather
			else (SEED_BINDING_MICRO_LINEN if is_linen else SEED_BINDING_MICRO_MATTE_BOARD)
		)

	var total_pixels: int = safe_size * safe_size
	var albedo_bytes: PackedByteArray = PackedByteArray()
	var rough_bytes: PackedByteArray = PackedByteArray()
	var heights: PackedFloat32Array = PackedFloat32Array()
	albedo_bytes.resize(total_pixels * 4)
	rough_bytes.resize(total_pixels)
	heights.resize(total_pixels)

	var macro_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		resolved_seed,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.042,
		2
	)
	var detail_noise: PackedFloat32Array = _sample_seamless_noise_rect(
		safe_size,
		safe_size,
		resolved_seed + 59,
		FastNoiseLite.TYPE_CELLULAR if is_leather else FastNoiseLite.TYPE_PERLIN,
		0.26 if is_leather else 0.19,
		1 if is_leather else 3,
		FastNoiseLite.RETURN_DISTANCE2_SUB
	)
	var micro_noise: PackedFloat32Array = _sample_seamless_noise(
		safe_size,
		resolved_seed + 113,
		FastNoiseLite.TYPE_PERLIN,
		0.34,
		2
	)

	var inv_size: float = 1.0 / float(safe_size)
	var cell_px: int = maxi(2, safe_size / 64)
	var thread_cycles: float = float(safe_size) / float(cell_px * 2)

	for y: int in range(safe_size):
		var v: float = (float(y) + 0.5) * inv_size
		var row_offset: int = y * safe_size
		var cell_y: int = y / cell_px
		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = (float(x) + 0.5) * inv_size
			var n_macro: float = macro_noise[idx]
			var n_det: float = detail_noise[idx]
			var n_micro: float = micro_noise[idx]

			var height_val: float = 0.5
			var lum_val: float = 0.90
			var rough_val: float = 0.88
			var fr: float = 0.90
			var fg: float = 0.89
			var fb: float = 0.88

			if is_leather:
				var pebble: float = smoothstep(0.08, 0.70, n_det)
				var crease: float = 1.0 - smoothstep(0.0, 0.22, n_det)
				var sheen: float = smoothstep(0.55, 0.90, n_macro)
				height_val = clampf(pebble * 0.68 + n_micro * 0.20 + n_macro * 0.12 - crease * 0.20, 0.0, 1.0)
				lum_val = clampf(0.82 + pebble * 0.14 + sheen * 0.06 - crease * 0.08, 0.74, 1.0)
				fr = lum_val
				fg = lum_val * 0.990
				fb = lum_val * 0.974
				var body_rough: float = 0.86 + (0.58 - 0.86) * clampf(pebble * 0.68 + sheen * 0.32, 0.0, 1.0)
				rough_val = clampf(body_rough + (0.92 - body_rough) * (crease * 0.70), 0.56, 0.94)
			elif is_linen:
				var warp_profile: float = sin((u * thread_cycles + (n_micro - 0.5) * 0.16) * TAU) * 0.5 + 0.5
				var weft_profile: float = sin((v * thread_cycles + (n_micro - 0.5) * 0.16) * TAU) * 0.5 + 0.5
				var warp_ridge: float = smoothstep(0.14, 0.86, warp_profile)
				var weft_ridge: float = smoothstep(0.14, 0.86, weft_profile)
				var over_warp: bool = ((x / cell_px) + cell_y) % 2 == 0
				var strand_top: float = warp_ridge if over_warp else weft_ridge
				var strand_under: float = weft_ridge if over_warp else warp_ridge
				var weave: float = strand_top * 0.70 + strand_under * 0.20 + (warp_ridge * weft_ridge) * 0.10
				height_val = clampf(weave * 0.68 + n_micro * 0.22 + n_macro * 0.10, 0.0, 1.0)
				lum_val = clampf(0.84 + weave * 0.14 + (n_macro - 0.5) * 0.04, 0.78, 1.0)
				fr = lum_val
				fg = lum_val * 0.992
				fb = lum_val * 0.978
				rough_val = clampf(0.94 + (0.76 - 0.94) * (weave * 0.70 + n_macro * 0.30), 0.74, 0.96)
			else:
				var fiber_a: float = sin((u * 26.0 + v * 7.0 + n_det * 2.2) * TAU) * 0.5 + 0.5
				var fiber_b: float = sin((u * 8.0 - v * 24.0 + n_micro * 2.0) * TAU) * 0.5 + 0.5
				var fibers: float = fiber_a * 0.54 + fiber_b * 0.46
				height_val = clampf(n_det * 0.42 + fibers * 0.32 + n_micro * 0.26, 0.0, 1.0)
				lum_val = clampf(0.85 + height_val * 0.12 + (n_macro - 0.5) * 0.05, 0.78, 1.0)
				fr = lum_val
				fg = lum_val * 0.992
				fb = lum_val * 0.978
				rough_val = clampf(0.96 + (0.80 - 0.96) * (height_val * 0.65 + n_macro * 0.35), 0.78, 0.98)

			heights[idx] = height_val
			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(fr * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 1] = clampi(int(fg * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 2] = clampi(int(fb * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 3] = 255
			rough_bytes[idx] = clampi(int(rough_val * 255.0 + 0.5), 0, 255)

	var normal_strength: float = 1.55 if is_leather else (1.35 if is_linen else 1.15)
	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes)
	var normal_img: Image = height_to_normal_image(heights, safe_size, safe_size, normal_strength, true)
	albedo_img.generate_mipmaps(false)
	rough_img.generate_mipmaps(false)
	normal_img.generate_mipmaps(true)

	return {
		"albedo": albedo_img,
		"roughness": rough_img,
		"normal": normal_img,
	}


static func _sample_gold_fillet_mask(
	u: float,
	v: float,
	tex_size: int,
	is_leather: bool,
	seed_val: int
) -> float:
	var inv_size: float = 1.0 / float(tex_size)
	var line_half: float = maxf(0.0085, 1.9 * inv_size)
	var inner_half: float = maxf(0.0060, 1.4 * inv_size)
	var band_a: float = 0.115 + float(posmod(seed_val, 5) - 2) * 0.006
	var band_b: float = 1.0 - band_a
	var sub_off: float = 0.032
	var side_margin: float = 0.085

	var dv_top: float = absf(v - band_a)
	var dv_bot: float = absf(v - band_b)
	var h_main: float = maxf(
		1.0 - smoothstep(line_half * 0.45, line_half, dv_top),
		1.0 - smoothstep(line_half * 0.45, line_half, dv_bot)
	)

	if not is_leather:
		var thin_half: float = maxf(0.0070, 1.6 * inv_size)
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
	rough_bytes.resize(total_pixels)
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

	var ivory_r: float = 0.86
	var ivory_g: float = 0.81
	var ivory_b: float = 0.70
	var warm_r: float = 0.75
	var warm_g: float = 0.68
	var warm_b: float = 0.56
	var edge_light_r: float = 0.82
	var edge_light_g: float = 0.76
	var edge_light_b: float = 0.62
	var edge_crev_r: float = 0.46
	var edge_crev_g: float = 0.40
	var edge_crev_b: float = 0.30

	var inv_size: float = 1.0 / float(safe_size)
	var leaf_stripes: float = float(clampi(safe_size / 3, 14, 64))
	var sig_count: float = 7.0

	for y: int in range(safe_size):
		var v: float = float(y) * inv_size
		var row_offset: int = y * safe_size
		var row_leaf_jitter: float = macro_noise[row_offset] * 0.18

		var sig_coord: float = v * sig_count
		var sig_floor: float = floor(sig_coord)
		var sig_idx: int = int(sig_floor)
		var sig_local: float = sig_coord - sig_floor
		var sig_dist: float = minf(sig_local, 1.0 - sig_local)
		var sig_groove: float = 1.0 - smoothstep(0.0, 0.14, sig_dist)
		var sig_tint: float = 0.93 + float((sig_idx * 13 + seed_val) % 5) * 0.03
		var sig_mul_r: float = sig_tint * (1.0 - sig_groove * 0.32)
		var sig_mul_g: float = sig_tint * (1.0 - sig_groove * 0.34)
		var sig_mul_b: float = sig_tint * (1.0 - sig_groove * 0.36)

		for x: int in range(safe_size):
			var idx: int = row_offset + x
			var u: float = float(x) * inv_size
			var n_macro: float = macro_noise[idx]
			var n_grain: float = grain_noise[idx]
			var off: int = idx * 4

			if is_edges:
				# Estrias densas de folhas agrupadas em cadernos (signatures) com micro-sombras reais
				var stripe_primary: float = sin((v * leaf_stripes + row_leaf_jitter) * TAU) * 0.5 + 0.5
				var stripe_secondary: float = sin((v * leaf_stripes * 2.0 + n_macro * 0.35) * TAU) * 0.5 + 0.5
				var leaf_h: float = clampf(stripe_primary * 0.60 + stripe_secondary * 0.22 + n_grain * 0.18, 0.0, 1.0)
				var height_val: float = clampf(leaf_h * (1.0 - sig_groove * 0.58), 0.0, 1.0)
				heights[idx] = height_val

				var et: float = clampf(height_val * 0.85 + n_macro * 0.15, 0.0, 1.0)
				var er: float = clampf((edge_crev_r + (edge_light_r - edge_crev_r) * et) * sig_mul_r, 0.0, 1.0)
				var eg: float = clampf((edge_crev_g + (edge_light_g - edge_crev_g) * et) * sig_mul_g, 0.0, 1.0)
				var eb: float = clampf((edge_crev_b + (edge_light_b - edge_crev_b) * et) * sig_mul_b, 0.0, 1.0)
				albedo_bytes[off] = clampi(int(er * 255.0 + 0.5), 0, 255)
				albedo_bytes[off + 1] = clampi(int(eg * 255.0 + 0.5), 0, 255)
				albedo_bytes[off + 2] = clampi(int(eb * 255.0 + 0.5), 0, 255)
				albedo_bytes[off + 3] = 255
				var rough_val: float = clampf(0.96 + (0.78 - 0.96) * leaf_h + sig_groove * 0.08, 0.74, 0.99)
				rough_bytes[idx] = clampi(int(rough_val * 255.0 + 0.5), 0, 255)
			else:
				# Papel algodão quente/marfim de grão fino sem ruído exagerado
				var edge_dist: float = minf(minf(u, 1.0 - u), minf(v, 1.0 - v))
				var border_age: float = 1.0 - smoothstep(0.0, 0.14, edge_dist)
				var cotton_grain: float = clampf(n_grain * 0.62 + n_macro * 0.38, 0.0, 1.0)
				var stain: float = clampf(border_age * 0.58 + (1.0 - n_macro) * 0.24 + (1.0 - n_grain) * 0.18, 0.0, 1.0)
				heights[idx] = clampf(0.50 + (cotton_grain - 0.5) * 0.55, 0.0, 1.0)

				var st_t: float = stain * 0.56
				var pr: float = ivory_r + (warm_r - ivory_r) * st_t
				var pg: float = ivory_g + (warm_g - ivory_g) * st_t
				var pb: float = ivory_b + (warm_b - ivory_b) * st_t
				albedo_bytes[off] = clampi(int(pr * 255.0 + 0.5), 0, 255)
				albedo_bytes[off + 1] = clampi(int(pg * 255.0 + 0.5), 0, 255)
				albedo_bytes[off + 2] = clampi(int(pb * 255.0 + 0.5), 0, 255)
				albedo_bytes[off + 3] = 255
				var rough_val: float = clampf(0.80 + (0.96 - 0.80) * (0.42 + (1.0 - cotton_grain) * 0.38 + border_age * 0.20), 0.76, 0.98)
				rough_bytes[idx] = clampi(int(rough_val * 255.0 + 0.5), 0, 255)

	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes)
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
	rough_bytes.resize(total_pixels)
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
	var base_r: float = base_color.r
	var base_g: float = base_color.g
	var base_b: float = base_color.b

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
			var off: int = idx * 4
			albedo_bytes[off] = clampi(int(clampf(base_r * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 1] = clampi(int(clampf(base_g * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 2] = clampi(int(clampf(base_b * shade, 0.0, 1.0) * 255.0 + 0.5), 0, 255)
			albedo_bytes[off + 3] = 255

			var rough_val: float = clampf(0.24 + (0.54 - 0.24) * (1.0 - brush * 0.72 + (1.0 - micro) * 0.28), 0.18, 0.65)
			rough_bytes[idx] = clampi(int(rough_val * 255.0 + 0.5), 0, 255)

	var albedo_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGBA8, albedo_bytes)
	var rough_img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_R8, rough_bytes)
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

			var nx: float = -dx * safe_strength
			var ny: float = -dy * safe_strength
			var inv: float = 1.0 / sqrt(nx * nx + ny * ny + 1.0)
			var ux: float = nx * inv
			var uy: float = ny * inv
			var uz: float = inv
			if uz < 0.15:
				var rinv: float = 1.0 / sqrt(ux * ux + uy * uy + 0.0225)
				ux *= rinv
				uy *= rinv
				uz = 0.15 * rinv

			var off: int = (row_y + x) * 4
			normal_bytes[off] = clampi(int((ux * 0.5 + 0.5) * 255.0 + 0.5), 0, 255)
			normal_bytes[off + 1] = clampi(int((uy * 0.5 + 0.5) * 255.0 + 0.5), 0, 255)
			normal_bytes[off + 2] = clampi(int((uz * 0.5 + 0.5) * 255.0 + 0.5), 135, 255)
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


static func create_taygeta_bookshelf_wall_image(
	tex_size: int = 512,
	seed_value: int = 42
) -> Image:
	var safe_size: int = clamp_tex_size(tex_size)
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(safe_size * safe_size * 3)

	var palette: Array[Color] = [
		Color(0.24, 0.16, 0.11, 1.0), # couro marrom
		Color(0.26, 0.11, 0.12, 1.0), # vinho escuro
		Color(0.13, 0.19, 0.13, 1.0), # verde-musgo apagado
		Color(0.12, 0.17, 0.23, 1.0), # azul-ardósia escuro
		Color(0.30, 0.23, 0.13, 1.0), # ocre velho
		Color(0.28, 0.22, 0.17, 1.0), # sépia
		Color(0.18, 0.12, 0.09, 1.0), # mogno escuro
		Color(0.21, 0.13, 0.18, 1.0), # ameixa fosca
		Color(0.12, 0.18, 0.18, 1.0), # petróleo escuro
		Color(0.25, 0.22, 0.19, 1.0), # linho envelhecido
	]

	var trim_u: float = 0.032
	var top_beam_v: float = 0.075
	var base_board_v: float = 0.955
	var shelf_count: int = 5
	var shelf_span_v: float = base_board_v - top_beam_v
	var row_h_v: float = shelf_span_v / float(shelf_count)
	var shelf_board_start_lv: float = 0.845
	var usable_inner_u: float = 1.0 - trim_u * 2.0

	# Pré-computa as 5 fileiras de lombadas (18..24 livros por fileira) com LUT 1D por coluna X.
	var row_book_idx_luts: Array[PackedInt32Array] = []
	var row_book_u_luts: Array[PackedFloat32Array] = []
	var row_book_colors: Array[Array] = []
	var row_book_heights: Array[PackedFloat32Array] = []
	var row_book_band_flags: Array[PackedInt32Array] = []
	var row_book_band_colors: Array[Array] = []

	for row: int in range(shelf_count):
		var rng: RandomNumberGenerator = RandomNumberGenerator.new()
		rng.seed = seed_value ^ (0x7A47 + row * 997)
		var book_count: int = rng.randi_range(18, 24)
		var weights: PackedFloat32Array = PackedFloat32Array()
		var weight_sum: float = 0.0
		var colors: Array[Color] = []
		var heights: PackedFloat32Array = PackedFloat32Array()
		var band_flags: PackedInt32Array = PackedInt32Array()
		var band_colors: Array[Color] = []

		for _b: int in range(book_count):
			var w: float = rng.randf_range(0.72, 1.48)
			weights.append(w)
			weight_sum += w
			var base_col: Color = palette[rng.randi_range(0, palette.size() - 1)]
			var col: Color = Color(
				clampf(base_col.r + rng.randf_range(-0.025, 0.025), 0.09, 0.34),
				clampf(base_col.g + rng.randf_range(-0.025, 0.025), 0.09, 0.34),
				clampf(base_col.b + rng.randf_range(-0.025, 0.025), 0.09, 0.34),
				1.0
			)
			colors.append(col)
			heights.append(rng.randf_range(0.58, 0.82))
			var b_flag: int = 0
			if rng.randf() < 0.55:
				b_flag = 1 if rng.randf() < 0.5 else 2
			band_flags.append(b_flag)
			band_colors.append(Color(
				clampf(col.r * 0.55 + 0.16, 0.16, 0.36),
				clampf(col.g * 0.55 + 0.13, 0.14, 0.32),
				clampf(col.b * 0.55 + 0.08, 0.09, 0.24),
				1.0
			))

		var u_starts: PackedFloat32Array = PackedFloat32Array()
		var u_ends: PackedFloat32Array = PackedFloat32Array()
		var u_cursor: float = trim_u
		for b: int in range(book_count):
			var span: float = (weights[b] / maxf(weight_sum, 0.0001)) * usable_inner_u
			u_starts.append(u_cursor)
			u_cursor += span
			u_ends.append(u_cursor if b < book_count - 1 else (1.0 - trim_u))

		var idx_lut: PackedInt32Array = PackedInt32Array()
		var u_lut: PackedFloat32Array = PackedFloat32Array()
		idx_lut.resize(safe_size)
		u_lut.resize(safe_size)
		var cur_b: int = 0
		for x: int in range(safe_size):
			var u: float = (float(x) + 0.5) / float(safe_size)
			if u < trim_u or u > 1.0 - trim_u:
				idx_lut[x] = -1
				u_lut[x] = 0.0
				continue
			while cur_b < book_count - 1 and u > u_ends[cur_b]:
				cur_b += 1
			var s_u: float = u_starts[cur_b]
			var e_u: float = u_ends[cur_b]
			idx_lut[x] = cur_b
			u_lut[x] = clampf((u - s_u) / maxf(e_u - s_u, 0.0001), 0.0, 1.0)

		row_book_idx_luts.append(idx_lut)
		row_book_u_luts.append(u_lut)
		row_book_colors.append(colors)
		row_book_heights.append(heights)
		row_book_band_flags.append(band_flags)
		row_book_band_colors.append(band_colors)

	var inv_size: float = 1.0 / float(safe_size)
	for y: int in range(safe_size):
		var v: float = (float(y) + 0.5) * inv_size
		var top_shadow: float = lerpf(0.46, 1.0, smoothstep(0.0, 0.26, v))
		var bot_shadow: float = lerpf(0.84, 1.0, smoothstep(0.0, 0.08, 1.0 - v))
		var vert_shade: float = top_shadow * bot_shadow
		var row_pixel_off: int = y * safe_size

		var is_top_beam: bool = v < top_beam_v
		var is_base_board: bool = v > base_board_v
		var row_idx: int = 0
		var local_v: float = 0.0
		if not is_top_beam and not is_base_board:
			var rf: float = (v - top_beam_v) / row_h_v
			row_idx = clampi(int(floor(rf)), 0, shelf_count - 1)
			local_v = clampf(rf - float(row_idx), 0.0, 1.0)

		var idx_lut: PackedInt32Array = row_book_idx_luts[row_idx]
		var u_lut: PackedFloat32Array = row_book_u_luts[row_idx]
		var colors: Array = row_book_colors[row_idx]
		var heights: PackedFloat32Array = row_book_heights[row_idx]
		var band_flags: PackedInt32Array = row_book_band_flags[row_idx]
		var band_colors: Array = row_book_band_colors[row_idx]

		for x: int in range(safe_size):
			var u: float = (float(x) + 0.5) * inv_size
			var edge_dist: float = minf(u, 1.0 - u)
			var r_val: float = 0.042
			var g_val: float = 0.032
			var b_val: float = 0.025
			var grain: float = (_plank_hash_unit(x * 7 + y * 31, 19, seed_value) - 0.5) * 0.022
			var wood_wave: float = sin((u * 4.0) * TAU + float(y) * 0.035) * 0.005

			if edge_dist < trim_u:
				# Moldura lateral simétrica seamless (borda externa x=0 casa com x=safe_size-1)
				var t_norm: float = edge_dist / trim_u
				var bevel: float = lerpf(0.82, 1.18, smoothstep(0.60, 0.92, t_norm)) * (1.0 - smoothstep(0.92, 1.0, t_norm) * 0.34)
				r_val = (0.085 + wood_wave) * bevel
				g_val = (0.062 + wood_wave * 0.7) * bevel
				b_val = (0.044 + wood_wave * 0.5) * bevel
			elif is_top_beam:
				var bt: float = v / top_beam_v
				var beam_shade: float = lerpf(0.68, 1.08, smoothstep(0.55, 0.95, bt))
				if bt > 0.88:
					beam_shade *= 0.62
				r_val = (0.075 + wood_wave) * beam_shade
				g_val = (0.055 + wood_wave * 0.7) * beam_shade
				b_val = (0.040 + wood_wave * 0.5) * beam_shade
			elif is_base_board:
				var ft: float = (v - base_board_v) / (1.0 - base_board_v)
				var foot_shade: float = lerpf(1.12, 0.62, smoothstep(0.0, 0.85, ft))
				r_val = (0.075 + wood_wave) * foot_shade
				g_val = (0.055 + wood_wave * 0.7) * foot_shade
				b_val = (0.040 + wood_wave * 0.5) * foot_shade
			elif local_v >= shelf_board_start_lv:
				# Tábua grossa da prateleira
				var st: float = (local_v - shelf_board_start_lv) / (1.0 - shelf_board_start_lv)
				if st < 0.22:
					r_val = 0.135
					g_val = 0.102
					b_val = 0.072
				elif st < 0.80:
					r_val = 0.090 + wood_wave
					g_val = 0.066 + wood_wave * 0.7
					b_val = 0.046 + wood_wave * 0.5
				else:
					r_val = 0.048
					g_val = 0.035
					b_val = 0.025
			else:
				var cavity_v: float = local_v / shelf_board_start_lv
				var under_shelf_ao: float = lerpf(0.42, 1.0, smoothstep(0.0, 0.13 / shelf_board_start_lv, cavity_v))
				var book_idx: int = idx_lut[x]
				if book_idx >= 0:
					var bh: float = heights[book_idx]
					var book_top_cv: float = 1.0 - bh
					if cavity_v >= book_top_cv:
						var u_book: float = u_lut[x]
						var book_v: float = clampf((cavity_v - book_top_cv) / maxf(bh, 0.001), 0.0, 1.0)
						var col: Color = colors[book_idx] as Color
						var cyl_dist: float = absf(u_book - 0.5) * 2.0
						var cyl_shade: float = lerpf(1.06, 0.55, smoothstep(0.45, 1.0, cyl_dist))
						# Vinco escuro bem na borda entre lombadas vizinhas
						if u_book < 0.06 or u_book > 0.94:
							cyl_shade *= 0.62
						var book_top_shade: float = lerpf(0.76, 1.02, smoothstep(0.0, 0.08, book_v))
						var book_bot_shade: float = lerpf(1.0, 0.78, smoothstep(0.90, 1.0, book_v))
						r_val = col.r * cyl_shade * book_top_shade * book_bot_shade
						g_val = col.g * cyl_shade * book_top_shade * book_bot_shade
						b_val = col.b * cyl_shade * book_top_shade * book_bot_shade

						var b_flag: int = band_flags[book_idx]
						if b_flag > 0:
							var hit_band: bool = absf(book_v - 0.18) < 0.022 or absf(book_v - 0.78) < 0.022
							if b_flag == 2:
								hit_band = hit_band or absf(book_v - 0.26) < 0.018
							if hit_band and u_book > 0.10 and u_book < 0.90:
								var bcol: Color = band_colors[book_idx] as Color
								r_val = bcol.r * cyl_shade
								g_val = bcol.g * cyl_shade
								b_val = bcol.b * cyl_shade
					else:
						# Fundo de madeira escura acima do livro
						r_val = 0.042
						g_val = 0.032
						b_val = 0.025
				r_val *= under_shelf_ao
				g_val *= under_shelf_ao
				b_val *= under_shelf_ao

			var grain_mul: float = 1.0 + grain * 3.5
			r_val = clampf(r_val * grain_mul * vert_shade, 0.0, 1.0)
			g_val = clampf(g_val * grain_mul * vert_shade, 0.0, 1.0)
			b_val = clampf(b_val * grain_mul * vert_shade, 0.0, 1.0)

			var off: int = (row_pixel_off + x) * 3
			bytes[off] = clampi(int(round(r_val * 255.0)), 0, 255)
			bytes[off + 1] = clampi(int(round(g_val * 255.0)), 0, 255)
			bytes[off + 2] = clampi(int(round(b_val * 255.0)), 0, 255)

	var img: Image = Image.create_from_data(safe_size, safe_size, false, Image.FORMAT_RGB8, bytes)
	img.generate_mipmaps()
	return img


static func create_taygeta_bookshelf_wall_texture(
	tex_size: int = 512,
	seed_value: int = 42
) -> ImageTexture:
	var safe_size: int = clamp_tex_size(tex_size)
	var cache_key: String = "%d:%d" % [safe_size, seed_value]
	if _taygeta_wall_texture_cache.has(cache_key):
		var cached: ImageTexture = _taygeta_wall_texture_cache[cache_key] as ImageTexture
		if cached != null:
			return cached
	var img: Image = create_taygeta_bookshelf_wall_image(safe_size, seed_value)
	var tex: ImageTexture = ImageTexture.create_from_image(img)
	_taygeta_wall_texture_cache[cache_key] = tex
	return tex