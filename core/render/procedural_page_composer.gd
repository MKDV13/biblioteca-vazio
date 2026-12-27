class_name ProceduralPageComposer
extends RefCounted

const DEFAULT_PAGE_WIDTH: int = 288
const DEFAULT_PAGE_HEIGHT: int = 384
const MIN_PAGE_DIM: int = 128
const MAX_PAGE_DIM: int = 512
const MAX_IMAGE_PAGE_DIM: int = 768
const DEFAULT_PDF_IMAGE_PAGE_WIDTH: int = 512
const DEFAULT_PDF_IMAGE_PAGE_HEIGHT: int = 680
const DEFAULT_PAPER_SEED: int = 404

const GLYPH_W: int = 5
const GLYPH_H: int = 7
const GLYPH_STEP_X: int = 6
const LINE_STEP_Y: int = 10

const PAPER_IVORY_R: float = 0.86
const PAPER_IVORY_G: float = 0.81
const PAPER_IVORY_B: float = 0.70
const PAPER_WARM_R: float = 0.75
const PAPER_WARM_G: float = 0.68
const PAPER_WARM_B: float = 0.56

const INK_BODY_COLOR: Color = Color(0.08, 0.06, 0.045, 1.0)
const INK_HEADING_COLOR: Color = Color(0.05, 0.035, 0.025, 1.0)
const INK_MUTED_COLOR: Color = Color(0.22, 0.17, 0.12, 1.0)
const INK_RULE_COLOR: Color = Color(0.34, 0.27, 0.19, 1.0)
const IMAGE_INK_STRENGTH: float = 0.94
const INV_255: float = 1.0 / 255.0

const GLYPH_5X7: Dictionary = {
	" ": [0, 0, 0, 0, 0, 0, 0],
	"A": [14, 17, 17, 31, 17, 17, 17],
	"B": [30, 17, 17, 30, 17, 17, 30],
	"C": [14, 17, 16, 16, 16, 17, 14],
	"D": [28, 18, 17, 17, 17, 18, 28],
	"E": [31, 16, 16, 30, 16, 16, 31],
	"F": [31, 16, 16, 30, 16, 16, 16],
	"G": [14, 17, 16, 23, 17, 17, 14],
	"H": [17, 17, 17, 31, 17, 17, 17],
	"I": [14, 4, 4, 4, 4, 4, 14],
	"J": [7, 2, 2, 2, 18, 18, 12],
	"K": [17, 18, 20, 24, 20, 18, 17],
	"L": [16, 16, 16, 16, 16, 16, 31],
	"M": [17, 27, 21, 21, 17, 17, 17],
	"N": [17, 25, 21, 19, 17, 17, 17],
	"O": [14, 17, 17, 17, 17, 17, 14],
	"P": [30, 17, 17, 30, 16, 16, 16],
	"Q": [14, 17, 17, 17, 21, 18, 13],
	"R": [30, 17, 17, 30, 20, 18, 17],
	"S": [15, 16, 16, 14, 1, 1, 30],
	"T": [31, 4, 4, 4, 4, 4, 4],
	"U": [17, 17, 17, 17, 17, 17, 14],
	"V": [17, 17, 17, 17, 17, 10, 4],
	"W": [17, 17, 17, 21, 21, 27, 17],
	"X": [17, 17, 10, 4, 10, 17, 17],
	"Y": [17, 17, 10, 4, 4, 4, 4],
	"Z": [31, 1, 2, 4, 8, 16, 31],
	"0": [14, 17, 19, 21, 25, 17, 14],
	"1": [4, 12, 4, 4, 4, 4, 14],
	"2": [14, 17, 1, 6, 8, 16, 31],
	"3": [30, 1, 1, 14, 1, 1, 30],
	"4": [2, 6, 10, 18, 31, 2, 2],
	"5": [31, 16, 30, 1, 1, 17, 14],
	"6": [14, 16, 16, 30, 17, 17, 14],
	"7": [31, 1, 2, 4, 8, 8, 8],
	"8": [14, 17, 17, 14, 17, 17, 14],
	"9": [14, 17, 17, 15, 1, 1, 14],
	"-": [0, 0, 0, 14, 0, 0, 0],
	".": [0, 0, 0, 0, 0, 12, 12],
	",": [0, 0, 0, 0, 4, 4, 8],
	":": [0, 4, 4, 0, 4, 4, 0],
	"/": [1, 2, 2, 4, 8, 8, 16],
	"#": [10, 10, 31, 10, 31, 10, 10],
	"(": [2, 4, 8, 8, 8, 4, 2],
	")": [8, 4, 2, 2, 2, 4, 8],
	"!": [4, 4, 4, 4, 4, 0, 4],
	"?": [14, 17, 1, 2, 4, 0, 4],
	"'": [4, 4, 8, 0, 0, 0, 0],
	"\"": [10, 10, 10, 0, 0, 0, 0],
	"*": [0, 10, 4, 31, 4, 10, 0],
	"+": [0, 4, 4, 31, 4, 4, 0],
	"_": [0, 0, 0, 0, 0, 0, 31],
	";": [0, 4, 4, 0, 4, 4, 8],
	"[": [14, 8, 8, 8, 8, 8, 14],
	"]": [14, 2, 2, 2, 2, 2, 14],
	"=": [0, 0, 31, 0, 31, 0, 0],
}

const CHAR_NORMALIZE_MAP: Dictionary = {
	"á": "A", "à": "A", "â": "A", "ã": "A", "ä": "A", "å": "A",
	"Á": "A", "À": "A", "Â": "A", "Ã": "A", "Ä": "A", "Å": "A",
	"é": "E", "è": "E", "ê": "E", "ë": "E",
	"É": "E", "È": "E", "Ê": "E", "Ë": "E",
	"í": "I", "ì": "I", "î": "I", "ï": "I",
	"Í": "I", "Ì": "I", "Î": "I", "Ï": "I",
	"ó": "O", "ò": "O", "ô": "O", "õ": "O", "ö": "O",
	"Ó": "O", "Ò": "O", "Ô": "O", "Õ": "O", "Ö": "O",
	"ú": "U", "ù": "U", "û": "U", "ü": "U",
	"Ú": "U", "Ù": "U", "Û": "U", "Ü": "U",
	"ç": "C", "Ç": "C",
	"ñ": "N", "Ñ": "N",
	"ý": "Y", "ÿ": "Y", "Ý": "Y",
	"\u2014": "-", "\u2013": "-", "\u2212": "-",
	"\u201c": "\"", "\u201d": "\"", "«": "\"", "»": "\"",
	"\u2018": "'", "\u2019": "'",
	"•": "*", "…": "...",
	"\u00a0": " ", "\t": " ",
	"º": "O", "ª": "A",
}


class _PageCanvas extends RefCounted:
	var width: int = 0
	var height: int = 0
	var bytes: PackedByteArray = PackedByteArray()

	func _init(p_width: int, p_height: int, p_bytes: PackedByteArray) -> void:
		width = p_width
		height = p_height
		bytes = p_bytes

	func to_image() -> Image:
		return Image.create_from_data(width, height, false, Image.FORMAT_RGBA8, bytes)

	func blend_ink_pixel(
		x: int,
		y: int,
		ink_r: float,
		ink_g: float,
		ink_b: float,
		alpha: float
	) -> void:
		if x < 0 or x >= width or y < 0 or y >= height:
			return
		var h: int = ((x * 73856093) ^ (y * 19349663)) & 31
		var eff_a: float = clampf(alpha * (0.95 + float(h) * (0.05 / 31.0)), 0.0, 1.0)
		if eff_a <= 0.0:
			return
		var inv_a: float = 1.0 - eff_a
		var off: int = (y * width + x) * 4
		bytes[off] = clampi(int(round(float(bytes[off]) * inv_a + ink_r * eff_a)), 0, 255)
		bytes[off + 1] = clampi(int(round(float(bytes[off + 1]) * inv_a + ink_g * eff_a)), 0, 255)
		bytes[off + 2] = clampi(int(round(float(bytes[off + 2]) * inv_a + ink_b * eff_a)), 0, 255)
		bytes[off + 3] = 255

	func draw_hline(x0: int, x1: int, y: int, col: Color, alpha: float = 0.65) -> void:
		if y < 0 or y >= height:
			return
		var sx: int = maxi(mini(x0, x1), 0)
		var ex: int = mini(maxi(x0, x1), width - 1)
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		for x: int in range(sx, ex + 1):
			blend_ink_pixel(x, y, ir, ig, ib, alpha)

	func draw_vline(x: int, y0: int, y1: int, col: Color, alpha: float = 0.65) -> void:
		if x < 0 or x >= width:
			return
		var sy: int = maxi(mini(y0, y1), 0)
		var ey: int = mini(maxi(y0, y1), height - 1)
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		for y: int in range(sy, ey + 1):
			blend_ink_pixel(x, y, ir, ig, ib, alpha)

	func draw_rect_outline(x0: int, y0: int, x1: int, y1: int, col: Color, alpha: float = 0.65) -> void:
		draw_hline(x0, x1, y0, col, alpha)
		draw_hline(x0, x1, y1, col, alpha)
		draw_vline(x0, y0 + 1, y1 - 1, col, alpha)
		draw_vline(x1, y0 + 1, y1 - 1, col, alpha)

	func draw_filled_rect(x0: int, y0: int, x1: int, y1: int, col: Color, alpha: float = 0.90) -> void:
		var sx: int = maxi(mini(x0, x1), 0)
		var ex: int = mini(maxi(x0, x1), width - 1)
		var sy: int = maxi(mini(y0, y1), 0)
		var ey: int = mini(maxi(y0, y1), height - 1)
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		for y: int in range(sy, ey + 1):
			for x: int in range(sx, ex + 1):
				blend_ink_pixel(x, y, ir, ig, ib, alpha)

	func draw_diamond(cx: int, cy: int, radius: int, col: Color, alpha: float = 0.78) -> void:
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		var safe_r: int = maxi(radius, 1)
		for dy: int in range(-safe_r, safe_r + 1):
			var ady: int = absi(dy)
			for dx: int in range(-safe_r, safe_r + 1):
				if absi(dx) + ady <= safe_r:
					var pix_a: float = alpha * 0.55 if (dx == 0 and dy == 0) else alpha
					blend_ink_pixel(cx + dx, cy + dy, ir, ig, ib, pix_a)

	func draw_text(
		text: String,
		x: int,
		y: int,
		col: Color,
		scale: int = 1,
		alpha: float = 0.92,
		max_x_exclusive: int = -1,
		bold: bool = false
	) -> void:
		if text.is_empty():
			return
		var safe_scale: int = maxi(scale, 1)
		var x_limit: int = width if max_x_exclusive <= 0 else mini(max_x_exclusive, width)
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		var step_x: int = GLYPH_STEP_X * safe_scale
		var bold_alpha: float = alpha * 0.36
		var cursor_x: int = x

		for i: int in range(text.length()):
			if cursor_x >= x_limit:
				break
			var ch: String = text.substr(i, 1)
			var glyph_rows: Array = GLYPH_5X7.get(ch, GLYPH_5X7["."]) as Array
			if ch != " ":
				for gy: int in range(GLYPH_H):
					var row_bits: int = int(glyph_rows[gy])
					if row_bits == 0:
						continue
					var base_py: int = y + gy * safe_scale
					for gx: int in range(GLYPH_W):
						if (row_bits & (1 << (4 - gx))) == 0:
							continue
						var base_px: int = cursor_x + gx * safe_scale
						for sy: int in range(safe_scale):
							var py: int = base_py + sy
							if py < 0 or py >= height:
								continue
							for sx: int in range(safe_scale):
								var px: int = base_px + sx
								if px >= 0 and px < x_limit:
									blend_ink_pixel(px, py, ir, ig, ib, alpha)
									if bold and (px + 1) < x_limit:
										blend_ink_pixel(px + 1, py, ir, ig, ib, bold_alpha)
			cursor_x += step_x


static func clamp_page_dim(dim: int) -> int:
	return clampi(dim, MIN_PAGE_DIM, MAX_PAGE_DIM)


static func clamp_image_page_dim(dim: int) -> int:
	return clampi(dim, MIN_PAGE_DIM, MAX_IMAGE_PAGE_DIM)


static func normalize_text_for_bitmap(text: String) -> String:
	if text.is_empty():
		return ""
	var out: String = ""
	for i: int in range(text.length()):
		var ch: String = text.substr(i, 1)
		if CHAR_NORMALIZE_MAP.has(ch):
			out += str(CHAR_NORMALIZE_MAP[ch])
		else:
			out += ch.to_upper()
	return out


static func build_paper_base_image(
	width: int = DEFAULT_PAGE_WIDTH,
	height: int = DEFAULT_PAGE_HEIGHT,
	seed_val: int = DEFAULT_PAPER_SEED
) -> Image:
	var safe_w: int = clamp_page_dim(width)
	var safe_h: int = clamp_page_dim(height)
	var total_pixels: int = safe_w * safe_h

	var macro_vals: PackedFloat32Array = _sample_noise_grid(
		safe_w,
		safe_h,
		seed_val,
		FastNoiseLite.TYPE_SIMPLEX_SMOOTH,
		0.024,
		3
	)
	var grain_vals: PackedFloat32Array = _sample_noise_grid(
		safe_w,
		safe_h,
		seed_val + 71,
		FastNoiseLite.TYPE_PERLIN,
		0.15,
		3
	)

	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(total_pixels * 4)

	var inv_w: float = 1.0 / float(maxi(safe_w - 1, 1))
	var inv_h: float = 1.0 / float(maxi(safe_h - 1, 1))

	for y: int in range(safe_h):
		var v: float = float(y) * inv_h
		var dist_v: float = minf(v, 1.0 - v)
		var row_off: int = y * safe_w
		for x: int in range(safe_w):
			var u: float = float(x) * inv_w
			var idx: int = row_off + x
			var n_macro: float = macro_vals[idx]
			var n_grain: float = grain_vals[idx]

			var edge_dist: float = minf(minf(u, 1.0 - u), dist_v)
			var border_age: float = (1.0 - smoothstep(0.0, 0.14, edge_dist)) * (0.80 + n_macro * 0.28)
			var stain: float = clampf(border_age * 0.56 + (1.0 - n_macro) * 0.24 + (1.0 - n_grain) * 0.18, 0.0, 1.0)
			var mix_t: float = stain * 0.58

			var r: float = lerpf(PAPER_IVORY_R, PAPER_WARM_R, mix_t)
			var g: float = lerpf(PAPER_IVORY_G, PAPER_WARM_G, mix_t)
			var b: float = lerpf(PAPER_IVORY_B, PAPER_WARM_B, mix_t)

			var off: int = idx * 4
			bytes[off] = clampi(int(round(r * 255.0)), 0, 255)
			bytes[off + 1] = clampi(int(round(g * 255.0)), 0, 255)
			bytes[off + 2] = clampi(int(round(b * 255.0)), 0, 255)
			bytes[off + 3] = 255

	return Image.create_from_data(safe_w, safe_h, false, Image.FORMAT_RGBA8, bytes)


static func compose_pdf_image_page(
	source_image: Image,
	page_number: int,
	total_pages: int,
	side: String = "right",
	base_paper: Image = null,
	width: int = DEFAULT_PDF_IMAGE_PAGE_WIDTH,
	height: int = DEFAULT_PDF_IMAGE_PAGE_HEIGHT
) -> Image:
	var page_label: String = ""
	if page_number > 0 and total_pages > 0:
		page_label = "%d / %d" % [maxi(page_number, 1), maxi(total_pages, 1)]
	return compose_image_page(source_image, "", page_label, side, base_paper, width, height)


static func compose_image_page(
	source_image: Image,
	title: String = "",
	page_label: String = "",
	side: String = "right",
	base_paper: Image = null,
	width: int = DEFAULT_PAGE_WIDTH,
	height: int = DEFAULT_PAGE_HEIGHT
) -> Image:
	var safe_w: int = clamp_image_page_dim(width)
	var safe_h: int = clamp_image_page_dim(height)

	if source_image == null or source_image.is_empty() or source_image.get_width() <= 0 or source_image.get_height() <= 0:
		return compose_text_page(title, "", page_label, side, PackedStringArray(), base_paper, clamp_page_dim(safe_w), clamp_page_dim(safe_h))

	var canvas: _PageCanvas = _create_canvas_from_paper(base_paper, safe_w, safe_h)
	var layout: Dictionary = _compute_layout(safe_w, safe_h, side)
	var is_left: bool = bool(layout["is_left"])
	var content_x: int = int(layout["content_x"])
	var content_w: int = int(layout["content_w"])
	var content_x_end: int = int(layout["content_x_end"])
	var header_y: int = int(layout["header_y"])
	var header_rule_y: int = int(layout["header_rule_y"])
	var body_y: int = int(layout["body_y"])
	var footer_y: int = int(layout["footer_y"])
	var body_bottom: int = int(layout["body_bottom"])
	var max_chars: int = maxi(4, int(floor(float(content_w + 1) / float(GLYPH_STEP_X))))

	var clean_title: String = normalize_text_for_bitmap(title.strip_edges())
	var has_title: bool = not clean_title.is_empty()
	if has_title:
		var trunc_title: String = _truncate_text(clean_title, max_chars)
		var title_w: int = _measure_text_px(trunc_title, 1)
		var title_x: int = content_x if is_left else (content_x_end - title_w)
		canvas.draw_text(trunc_title, title_x, header_y, INK_MUTED_COLOR, 1, 0.84, content_x_end, false)
		canvas.draw_hline(content_x, content_x_end - 1, header_rule_y, INK_RULE_COLOR, 0.55)

	var clean_label: String = normalize_text_for_bitmap(page_label.strip_edges())
	if not clean_label.is_empty():
		var trunc_label: String = _truncate_text(clean_label, max_chars)
		var label_w: int = _measure_text_px(trunc_label, 1)
		var label_x: int = content_x if is_left else (content_x_end - label_w)
		canvas.draw_text(trunc_label, label_x, footer_y, INK_MUTED_COLOR, 1, 0.82, content_x_end, false)

	var area_y: int = body_y if has_title else (int(layout["margin_top"]) + 4)
	var area_h: int = maxi(16, body_bottom - area_y)

	var src_copy: Image = source_image.duplicate() as Image
	if src_copy.is_compressed():
		src_copy.decompress()
	if src_copy.has_mipmaps():
		src_copy.clear_mipmaps()
	if src_copy.get_format() != Image.FORMAT_RGBA8:
		src_copy.convert(Image.FORMAT_RGBA8)

	var src_w: int = maxi(src_copy.get_width(), 1)
	var src_h: int = maxi(src_copy.get_height(), 1)
	var scale_fit: float = minf(float(content_w) / float(src_w), float(area_h) / float(src_h))
	var dst_w: int = clampi(int(round(float(src_w) * scale_fit)), 1, content_w)
	var dst_h: int = clampi(int(round(float(src_h) * scale_fit)), 1, area_h)
	if src_w != dst_w or src_h != dst_h:
		src_copy.resize(dst_w, dst_h, Image.INTERPOLATE_LANCZOS)

	var dst_x0: int = content_x + ((content_w - dst_w) >> 1)
	var dst_y0: int = area_y + ((area_h - dst_h) >> 1)
	var src_bytes: PackedByteArray = src_copy.get_data()

	for sy: int in range(dst_h):
		var dy: int = dst_y0 + sy
		if dy < 0 or dy >= safe_h:
			continue
		var s_row_off: int = sy * dst_w
		var d_row_off: int = dy * safe_w
		for sx: int in range(dst_w):
			var dx: int = dst_x0 + sx
			if dx < 0 or dx >= safe_w:
				continue
			var s_off: int = (s_row_off + sx) * 4
			var sa: int = src_bytes[s_off + 3]
			if sa == 0:
				continue
			var sr: int = src_bytes[s_off]
			var sg: int = src_bytes[s_off + 1]
			var sb: int = src_bytes[s_off + 2]
			if sr == 255 and sg == 255 and sb == 255:
				continue

			var eff_strength: float = IMAGE_INK_STRENGTH * (float(sa) * INV_255)
			var one_minus: float = 1.0 - eff_strength
			var mul_r: float = one_minus + (float(sr) * INV_255) * eff_strength
			var mul_g: float = one_minus + (float(sg) * INV_255) * eff_strength
			var mul_b: float = one_minus + (float(sb) * INV_255) * eff_strength

			var d_off: int = (d_row_off + dx) * 4
			canvas.bytes[d_off] = clampi(int(float(canvas.bytes[d_off]) * mul_r + 0.5), 0, 255)
			canvas.bytes[d_off + 1] = clampi(int(float(canvas.bytes[d_off + 1]) * mul_g + 0.5), 0, 255)
			canvas.bytes[d_off + 2] = clampi(int(float(canvas.bytes[d_off + 2]) * mul_b + 0.5), 0, 255)
			canvas.bytes[d_off + 3] = 255

	return canvas.to_image()


static func compose_text_page(
	title: String,
	body_text: String,
	page_label: String = "",
	side: String = "right",
	tags: PackedStringArray = PackedStringArray(),
	base_paper: Image = null,
	width: int = DEFAULT_PAGE_WIDTH,
	height: int = DEFAULT_PAGE_HEIGHT
) -> Image:
	var safe_w: int = clamp_page_dim(width)
	var safe_h: int = clamp_page_dim(height)
	var canvas: _PageCanvas = _create_canvas_from_paper(base_paper, safe_w, safe_h)
	var layout: Dictionary = _compute_layout(safe_w, safe_h, side)
	var is_left: bool = bool(layout["is_left"])
	var content_x: int = int(layout["content_x"])
	var content_w: int = int(layout["content_w"])
	var content_x_end: int = int(layout["content_x_end"])
	var header_y: int = int(layout["header_y"])
	var header_rule_y: int = int(layout["header_rule_y"])
	var body_y: int = int(layout["body_y"])
	var footer_y: int = int(layout["footer_y"])
	var body_bottom: int = int(layout["body_bottom"])
	var max_chars: int = maxi(4, int(floor(float(content_w + 1) / float(GLYPH_STEP_X))))

	var clean_title: String = normalize_text_for_bitmap(title.strip_edges())
	if not clean_title.is_empty():
		var trunc_title: String = _truncate_text(clean_title, max_chars)
		canvas.draw_text(trunc_title, content_x, header_y, INK_HEADING_COLOR, 1, 0.98, content_x_end, true)
	canvas.draw_hline(content_x, content_x_end - 1, header_rule_y, INK_RULE_COLOR, 0.62)

	var clean_tags: PackedStringArray = _normalize_tags(tags)
	var cursor_y: int = body_y
	var clean_body: String = body_text.replace("\r\n", "\n").replace("\r", "\n")
	var tags_drawn_in_empty_state: bool = false

	if clean_body.strip_edges().is_empty():
		tags_drawn_in_empty_state = true
		var summary_lines: PackedStringArray = PackedStringArray()
		if not clean_title.is_empty():
			summary_lines.append_array(_wrap_text_lines(clean_title, max_chars))
			summary_lines.append("")
		if not clean_tags.is_empty():
			summary_lines.append("TAGS:")
			summary_lines.append_array(_wrap_text_lines(" ".join(clean_tags), max_chars))
		else:
			var clean_ref: String = normalize_text_for_bitmap(page_label.strip_edges())
			if not clean_ref.is_empty():
				summary_lines.append("REF: " + clean_ref)
			summary_lines.append("PAGINA SEM TEXTO")

		for line: String in summary_lines:
			if cursor_y + GLYPH_H > body_bottom:
				break
			if line.is_empty():
				cursor_y += 5
				continue
			canvas.draw_text(line, content_x, cursor_y, INK_MUTED_COLOR, 1, 0.86, content_x_end, false)
			cursor_y += LINE_STEP_Y
	else:
		var raw_lines: PackedStringArray = clean_body.split("\n", true)
		var bullet_indent: int = 8
		var bullet_max_chars: int = maxi(4, int(floor(float(content_w - bullet_indent + 1) / float(GLYPH_STEP_X))))
		for raw_line: String in raw_lines:
			if cursor_y + GLYPH_H > body_bottom:
				break
			var trimmed: String = raw_line.strip_edges()
			if trimmed.is_empty():
				cursor_y += 5
				continue

			if trimmed.begins_with("#"):
				var heading_raw: String = trimmed.trim_prefix("#")
				while heading_raw.begins_with("#"):
					heading_raw = heading_raw.trim_prefix("#")
				var heading_text: String = normalize_text_for_bitmap(heading_raw.strip_edges())
				if heading_text.is_empty():
					continue
				if cursor_y > body_y:
					cursor_y += 3
				var h_lines: PackedStringArray = _wrap_text_lines(heading_text, max_chars)
				for h_line: String in h_lines:
					if cursor_y + GLYPH_H > body_bottom:
						break
					canvas.draw_text(h_line, content_x, cursor_y, INK_HEADING_COLOR, 1, 0.98, content_x_end, true)
					cursor_y += LINE_STEP_Y
				if cursor_y <= body_bottom:
					canvas.draw_hline(content_x, content_x_end - 1, cursor_y - 2, INK_RULE_COLOR, 0.42)
					cursor_y += 3
			elif trimmed.begins_with("- ") or trimmed.begins_with("* ") or trimmed.begins_with("• "):
				var item_text: String = normalize_text_for_bitmap(trimmed.substr(2).strip_edges())
				var b_lines: PackedStringArray = _wrap_text_lines(item_text, bullet_max_chars)
				if b_lines.is_empty():
					continue
				canvas.draw_filled_rect(content_x + 2, cursor_y + 2, content_x + 3, cursor_y + 3, INK_HEADING_COLOR, 0.94)
				for b_line: String in b_lines:
					if cursor_y + GLYPH_H > body_bottom:
						break
					canvas.draw_text(b_line, content_x + bullet_indent, cursor_y, INK_BODY_COLOR, 1, 0.96, content_x_end, false)
					cursor_y += LINE_STEP_Y
			else:
				var para_text: String = normalize_text_for_bitmap(trimmed)
				var p_lines: PackedStringArray = _wrap_text_lines(para_text, max_chars)
				for p_line: String in p_lines:
					if cursor_y + GLYPH_H > body_bottom:
						break
					canvas.draw_text(p_line, content_x, cursor_y, INK_BODY_COLOR, 1, 0.96, content_x_end, false)
					cursor_y += LINE_STEP_Y

	if not tags_drawn_in_empty_state and not clean_tags.is_empty() and (cursor_y + GLYPH_H + 8 <= body_bottom):
		var tags_line: String = _truncate_text(" ".join(clean_tags), max_chars)
		var tags_y: int = body_bottom - GLYPH_H
		canvas.draw_text(tags_line, content_x, tags_y, INK_MUTED_COLOR, 1, 0.72, content_x_end, false)

	var clean_label: String = normalize_text_for_bitmap(page_label.strip_edges())
	if not clean_label.is_empty():
		var trunc_label: String = _truncate_text(clean_label, max_chars)
		var label_w: int = _measure_text_px(trunc_label, 1)
		var label_x: int = content_x if is_left else (content_x_end - label_w)
		canvas.draw_text(trunc_label, label_x, footer_y, INK_MUTED_COLOR, 1, 0.84, content_x_end, false)

	return canvas.to_image()


static func compose_flyleaf_page(
	book_title: String,
	subtitle: String = "",
	page_count: int = 0,
	base_paper: Image = null,
	width: int = DEFAULT_PAGE_WIDTH,
	height: int = DEFAULT_PAGE_HEIGHT
) -> Image:
	var safe_w: int = clamp_page_dim(width)
	var safe_h: int = clamp_page_dim(height)
	var canvas: _PageCanvas = _create_canvas_from_paper(base_paper, safe_w, safe_h)
	var layout: Dictionary = _compute_layout(safe_w, safe_h, "left")

	var frame_x0: int = int(layout["content_x"])
	var frame_x1: int = int(layout["content_x_end"]) - 1
	var frame_y0: int = int(layout["margin_top"])
	var frame_y1: int = safe_h - int(layout["margin_bottom"]) - 1

	canvas.draw_rect_outline(frame_x0, frame_y0, frame_x1, frame_y1, INK_RULE_COLOR, 0.72)
	canvas.draw_rect_outline(frame_x0 + 4, frame_y0 + 4, frame_x1 - 4, frame_y1 - 4, INK_RULE_COLOR, 0.50)

	# Pequenos ornamentos de canto (2x2) dentro da moldura dupla
	canvas.draw_filled_rect(frame_x0 + 4, frame_y0 + 4, frame_x0 + 5, frame_y0 + 5, INK_MUTED_COLOR, 0.78)
	canvas.draw_filled_rect(frame_x1 - 5, frame_y0 + 4, frame_x1 - 4, frame_y0 + 5, INK_MUTED_COLOR, 0.78)
	canvas.draw_filled_rect(frame_x0 + 4, frame_y1 - 5, frame_x0 + 5, frame_y1 - 4, INK_MUTED_COLOR, 0.78)
	canvas.draw_filled_rect(frame_x1 - 5, frame_y1 - 5, frame_x1 - 4, frame_y1 - 4, INK_MUTED_COLOR, 0.78)

	var center_x: int = (frame_x0 + frame_x1) >> 1
	var inner_left: int = frame_x0 + 12
	var inner_right_excl: int = frame_x1 - 11
	var inner_w: int = maxi(16, inner_right_excl - inner_left)

	var raw_title: String = book_title.strip_edges()
	var clean_title: String = normalize_text_for_bitmap(raw_title if not raw_title.is_empty() else "VOLUME SEM TITULO")
	var title_scale: int = 2 if inner_w >= 144 else 1
	var title_step_x: int = GLYPH_STEP_X * title_scale
	var title_line_step: int = (GLYPH_H + 3) * title_scale
	var title_max_chars: int = maxi(4, int(floor(float(inner_w + title_scale) / float(title_step_x))))
	var title_lines: PackedStringArray = _clamp_lines(_wrap_text_lines(clean_title, title_max_chars), 4, title_max_chars)

	var cursor_y: int = roundi(float(safe_h) * 0.28)
	for line: String in title_lines:
		var line_w: int = _measure_text_px(line, title_scale)
		var line_x: int = clampi(center_x - (line_w >> 1), inner_left, maxi(inner_left, inner_right_excl - line_w))
		canvas.draw_text(line, line_x, cursor_y, INK_HEADING_COLOR, title_scale, 0.94, inner_right_excl, false)
		cursor_y += title_line_step

	var orn_y: int = cursor_y + 12
	var half_span: int = maxi(18, int(round(float(inner_w) * 0.275)))
	canvas.draw_hline(center_x - half_span, center_x - 8, orn_y, INK_RULE_COLOR, 0.65)
	canvas.draw_hline(center_x + 8, center_x + half_span, orn_y, INK_RULE_COLOR, 0.65)
	canvas.draw_diamond(center_x, orn_y, 4, INK_MUTED_COLOR, 0.80)

	var clean_subtitle: String = normalize_text_for_bitmap(subtitle.strip_edges())
	if not clean_subtitle.is_empty():
		var sub_max_chars: int = maxi(4, int(floor(float(inner_w + 1) / float(GLYPH_STEP_X))))
		var sub_lines: PackedStringArray = _clamp_lines(_wrap_text_lines(clean_subtitle, sub_max_chars), 3, sub_max_chars)
		var sub_y: int = orn_y + 14
		for s_line: String in sub_lines:
			if sub_y + GLYPH_H > frame_y1 - 32:
				break
			var sw: int = _measure_text_px(s_line, 1)
			var sx: int = clampi(center_x - (sw >> 1), inner_left, maxi(inner_left, inner_right_excl - sw))
			canvas.draw_text(s_line, sx, sub_y, INK_MUTED_COLOR, 1, 0.86, inner_right_excl, false)
			sub_y += LINE_STEP_Y

	if page_count > 0:
		var count_text: String = "%d PAG." % page_count
		var cw: int = _measure_text_px(count_text, 1)
		var cx: int = clampi(center_x - (cw >> 1), inner_left, maxi(inner_left, inner_right_excl - cw))
		var cy: int = frame_y1 - 22
		canvas.draw_text(count_text, cx, cy, INK_MUTED_COLOR, 1, 0.85, inner_right_excl, false)

	return canvas.to_image()


static func _compute_layout(width: int, height: int, side: String) -> Dictionary:
	var is_left: bool = side.strip_edges().to_lower() == "left"
	var gutter_margin: int = maxi(10, roundi(float(width) * 0.13))
	var outer_margin: int = maxi(6, roundi(float(width) * 0.08))
	var margin_left: int = outer_margin if is_left else gutter_margin
	var margin_right: int = gutter_margin if is_left else outer_margin
	var margin_top: int = maxi(12, roundi(float(height) * 0.06))
	var margin_bottom: int = maxi(12, roundi(float(height) * 0.06))

	var content_x: int = margin_left
	var content_w: int = maxi(16, width - margin_left - margin_right)
	var content_x_end: int = content_x + content_w
	var header_y: int = margin_top
	var header_rule_y: int = header_y + GLYPH_H + 4
	var body_y: int = header_rule_y + 8
	var footer_y: int = height - margin_bottom - GLYPH_H
	var body_bottom: int = footer_y - 8

	return {
		"is_left": is_left,
		"margin_left": margin_left,
		"margin_right": margin_right,
		"margin_top": margin_top,
		"margin_bottom": margin_bottom,
		"content_x": content_x,
		"content_w": content_w,
		"content_x_end": content_x_end,
		"header_y": header_y,
		"header_rule_y": header_rule_y,
		"body_y": body_y,
		"footer_y": footer_y,
		"body_bottom": body_bottom,
	}


static func _create_canvas_from_paper(base_paper: Image, safe_w: int, safe_h: int) -> _PageCanvas:
	var paper_img: Image = null
	if base_paper == null or base_paper.is_empty():
		paper_img = build_paper_base_image(mini(safe_w, MAX_PAGE_DIM), mini(safe_h, MAX_PAGE_DIM))
	else:
		paper_img = base_paper.duplicate() as Image
		if paper_img.is_compressed():
			paper_img.decompress()
		if paper_img.has_mipmaps():
			paper_img.clear_mipmaps()
		if paper_img.get_format() != Image.FORMAT_RGBA8:
			paper_img.convert(Image.FORMAT_RGBA8)
		if paper_img.get_width() != safe_w or paper_img.get_height() != safe_h:
			paper_img.resize(safe_w, safe_h, Image.INTERPOLATE_BILINEAR)
	return _PageCanvas.new(safe_w, safe_h, paper_img.get_data())


static func _sample_noise_grid(
	width: int,
	height: int,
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

	var total_pixels: int = width * height
	var out: PackedFloat32Array = PackedFloat32Array()
	out.resize(total_pixels)

	var noise_img: Image = noise.get_image(width, height, false, false, true)
	if noise_img != null and noise_img.get_width() == width and noise_img.get_height() == height:
		var raw: PackedByteArray = noise_img.get_data()
		if raw.size() == total_pixels:
			for i: int in range(total_pixels):
				out[i] = float(raw[i]) * INV_255
			return out

	for y: int in range(height):
		var row_off: int = y * width
		for x: int in range(width):
			out[row_off + x] = clampf(noise.get_noise_2d(float(x), float(y)) * 0.5 + 0.5, 0.0, 1.0)
	return out


static func _measure_text_px(text: String, scale: int) -> int:
	if text.is_empty():
		return 0
	var safe_scale: int = maxi(scale, 1)
	return (text.length() * GLYPH_STEP_X - 1) * safe_scale


static func _truncate_text(text: String, max_chars: int) -> String:
	var safe_max: int = maxi(max_chars, 1)
	if text.length() <= safe_max:
		return text
	if safe_max <= 3:
		return text.substr(0, safe_max)
	return text.substr(0, safe_max - 3) + "..."


static func _wrap_text_lines(text: String, max_chars: int) -> PackedStringArray:
	var safe_max: int = maxi(max_chars, 1)
	var lines: PackedStringArray = PackedStringArray()
	var words: PackedStringArray = text.split(" ", false)
	var current: String = ""

	for raw_word: String in words:
		var word: String = raw_word
		while word.length() > safe_max:
			if not current.is_empty():
				lines.append(current)
				current = ""
			lines.append(word.substr(0, safe_max))
			word = word.substr(safe_max)

		if current.is_empty():
			current = word
		elif current.length() + 1 + word.length() <= safe_max:
			current += " " + word
		else:
			lines.append(current)
			current = word

	if not current.is_empty():
		lines.append(current)
	return lines


static func _clamp_lines(lines: PackedStringArray, max_lines: int, max_chars: int) -> PackedStringArray:
	var safe_limit: int = maxi(max_lines, 1)
	if lines.size() <= safe_limit:
		return lines
	var out: PackedStringArray = PackedStringArray()
	for i: int in range(safe_limit - 1):
		out.append(lines[i])
	var last_line: String = lines[safe_limit - 1]
	if last_line.length() + 3 <= max_chars:
		out.append(last_line + "...")
	else:
		out.append(_truncate_text(last_line, max_chars))
	return out


static func _normalize_tags(tags: PackedStringArray) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	for raw_tag: String in tags:
		var trimmed: String = raw_tag.strip_edges()
		if trimmed.is_empty():
			continue
		var norm: String = normalize_text_for_bitmap(trimmed.trim_prefix("#"))
		if norm.is_empty():
			continue
		out.append("#" + norm)
	return out
