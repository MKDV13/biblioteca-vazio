class_name ApocryphaPageRenderer
extends RefCounted

const DEFAULT_PAGE_WIDTH: int = 384
const DEFAULT_PAGE_HEIGHT: int = 512
const MIN_PAGE_DIM: int = 128
const MAX_PAGE_DIM: int = 512
const APOCRYPHA_PAPER_SEED: int = 907

const GLYPH_W: int = ProceduralPageComposer.GLYPH_W
const GLYPH_H: int = ProceduralPageComposer.GLYPH_H
const GLYPH_STEP_X: int = ProceduralPageComposer.GLYPH_STEP_X
const LINE_STEP_Y: int = ProceduralPageComposer.LINE_STEP_Y

const GLYPH_NULL_SIGN: Array = [15, 19, 21, 21, 21, 25, 30]
const GLYPH_MIDDLE_DOT: Array = [0, 0, 0, 12, 12, 0, 0]
const GLYPH_TILDE: Array = [0, 0, 8, 21, 2, 0, 0]
const GLYPH_CARET: Array = [4, 10, 17, 0, 0, 0, 0]

const EXTRA_GLYPHS_5X7: Dictionary = {
	"Ø": GLYPH_NULL_SIGN,
	"·": GLYPH_MIDDLE_DOT,
	"~": GLYPH_TILDE,
	"^": GLYPH_CARET,
	"¡": [4, 0, 4, 4, 4, 4, 4],
	"¿": [4, 0, 4, 8, 16, 17, 14],
	"%": [25, 26, 2, 4, 8, 11, 19],
	"Б": [31, 16, 16, 30, 17, 17, 30],
	"Г": [31, 16, 16, 16, 16, 16, 16],
	"Д": [14, 10, 10, 10, 10, 31, 17],
	"Ё": [10, 0, 31, 16, 30, 16, 31],
	"Ж": [21, 21, 14, 4, 14, 21, 21],
	"З": [14, 17, 1, 6, 1, 17, 14],
	"И": [17, 17, 19, 21, 25, 17, 17],
	"Й": [10, 4, 17, 19, 21, 25, 17],
	"Л": [7, 9, 9, 9, 9, 9, 17],
	"П": [31, 17, 17, 17, 17, 17, 17],
	"У": [17, 17, 17, 15, 1, 17, 14],
	"Ф": [4, 14, 21, 21, 21, 14, 4],
	"Ц": [18, 18, 18, 18, 18, 31, 1],
	"Ч": [17, 17, 17, 15, 1, 1, 1],
	"Ш": [21, 21, 21, 21, 21, 21, 31],
	"Щ": [21, 21, 21, 21, 21, 31, 1],
	"Ъ": [24, 8, 8, 14, 9, 9, 14],
	"Ы": [17, 17, 17, 29, 21, 21, 29],
	"Ь": [16, 16, 16, 30, 17, 17, 30],
	"Э": [14, 17, 1, 15, 1, 17, 14],
	"Ю": [18, 21, 21, 29, 21, 21, 18],
	"Я": [15, 17, 17, 15, 5, 9, 17],
	"Є": [14, 17, 16, 30, 16, 17, 14],
	"Ї": [10, 0, 14, 4, 4, 4, 14],
	"Ґ": [1, 31, 16, 16, 16, 16, 16],
}

const PTBR_CHAR_NORMALIZE_MAP: Dictionary = {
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
	"ý": "Y", "ÿ": "Y", "Ý": "Y", "Ÿ": "Y",
	"ß": "SS", "ẞ": "SS",
	"œ": "OE", "Œ": "OE", "æ": "AE", "Æ": "AE",
	"ł": "L", "Ł": "L",
	"ą": "A", "Ą": "A",
	"ć": "C", "Ć": "C",
	"ę": "E", "Ę": "E",
	"ń": "N", "Ń": "N",
	"ś": "S", "Ś": "S",
	"ź": "Z", "Ź": "Z", "ż": "Z", "Ż": "Z",
	"ğ": "G", "Ğ": "G",
	"ş": "S", "Ş": "S",
	"ı": "I", "İ": "I",
	"ª": "A", "º": "O",
	"Ø": "Ø", "ø": "Ø",
	"·": "·", "•": "·",
	"¿": "¿", "¡": "¡",
	"\u2014": "-", "\u2013": "-", "\u2212": "-",
	"\u201c": "\"", "\u201d": "\"", "\u201e": "\"", "«": "\"", "»": "\"",
	"\u2018": "'", "\u2019": "'", "\u201a": "'", "\u2039": "'", "\u203a": "'", "\u02bc": "'",
	"…": "...",
	"\u00a0": " ", "\u202f": " ", "\t": " ",
	"№": "#", "×": "X",
	# Cirilico homoglifo (ru/uk -> latino maiusculo identico)
	"а": "A", "А": "A",
	"в": "B", "В": "B",
	"е": "E", "Е": "E",
	"к": "K", "К": "K",
	"м": "M", "М": "M",
	"н": "H", "Н": "H",
	"о": "O", "О": "O",
	"р": "P", "Р": "P",
	"с": "C", "С": "C",
	"т": "T", "Т": "T",
	"х": "X", "Х": "X",
	"і": "I", "І": "I",
	# Cirilico proprio (ru/uk -> glifo 5x7 dedicado em EXTRA_GLYPHS_5X7)
	"б": "Б", "Б": "Б",
	"г": "Г", "Г": "Г",
	"д": "Д", "Д": "Д",
	"ё": "Ё", "Ё": "Ё",
	"ж": "Ж", "Ж": "Ж",
	"з": "З", "З": "З",
	"и": "И", "И": "И",
	"й": "Й", "Й": "Й",
	"л": "Л", "Л": "Л",
	"п": "П", "П": "П",
	"у": "У", "У": "У",
	"ф": "Ф", "Ф": "Ф",
	"ц": "Ц", "Ц": "Ц",
	"ч": "Ч", "Ч": "Ч",
	"ш": "Ш", "Ш": "Ш",
	"щ": "Щ", "Щ": "Щ",
	"ъ": "Ъ", "Ъ": "Ъ",
	"ы": "Ы", "Ы": "Ы",
	"ь": "Ь", "Ь": "Ь",
	"э": "Э", "Э": "Э",
	"ю": "Ю", "Ю": "Ю",
	"я": "Я", "Я": "Я",
	"є": "Є", "Є": "Є",
	"ї": "Ї", "Ї": "Ї",
	"ґ": "Ґ", "Ґ": "Ґ",
}

const INK_HEADING_COLOR: Color = Color(0.11, 0.08, 0.05, 1.0)
const INK_BODY_COLOR: Color = Color(0.17, 0.13, 0.09, 1.0)
const INK_MUTED_COLOR: Color = Color(0.30, 0.23, 0.17, 1.0)
const INK_RULE_COLOR: Color = Color(0.40, 0.31, 0.22, 1.0)
const INK_DIAGRAM_COLOR: Color = Color(0.14, 0.10, 0.07, 1.0)
const PAPER_PUNCH_COLOR: Color = Color(0.81, 0.75, 0.63, 1.0)

static var _paper_cache: Dictionary = {}


class _RgbCanvas extends RefCounted:
	var width: int = 0
	var height: int = 0
	var bytes: PackedByteArray = PackedByteArray()

	func _init(p_width: int, p_height: int, p_bytes: PackedByteArray) -> void:
		width = p_width
		height = p_height
		bytes = p_bytes

	func to_image() -> Image:
		return Image.create_from_data(width, height, false, Image.FORMAT_RGB8, bytes)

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
		var eff_a: float = clampf(alpha * (0.90 + float(h) * (0.10 / 31.0)), 0.0, 1.0)
		if eff_a <= 0.0:
			return
		var inv_a: float = 1.0 - eff_a
		var off: int = (y * width + x) * 3
		bytes[off] = clampi(int(round(float(bytes[off]) * inv_a + ink_r * eff_a)), 0, 255)
		bytes[off + 1] = clampi(int(round(float(bytes[off + 1]) * inv_a + ink_g * eff_a)), 0, 255)
		bytes[off + 2] = clampi(int(round(float(bytes[off + 2]) * inv_a + ink_b * eff_a)), 0, 255)

	func draw_hline(x0: int, x1: int, y: int, col: Color, alpha: float = 0.72) -> void:
		if y < 0 or y >= height:
			return
		var sx: int = maxi(mini(x0, x1), 0)
		var ex: int = mini(maxi(x0, x1), width - 1)
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		for x: int in range(sx, ex + 1):
			blend_ink_pixel(x, y, ir, ig, ib, alpha)

	func draw_vline(x: int, y0: int, y1: int, col: Color, alpha: float = 0.72) -> void:
		if x < 0 or x >= width:
			return
		var sy: int = maxi(mini(y0, y1), 0)
		var ey: int = mini(maxi(y0, y1), height - 1)
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		for y: int in range(sy, ey + 1):
			blend_ink_pixel(x, y, ir, ig, ib, alpha)

	func draw_line(x0: int, y0: int, x1: int, y1: int, col: Color, alpha: float = 0.72) -> void:
		var dx: int = absi(x1 - x0)
		var dy: int = -absi(y1 - y0)
		var sx: int = 1 if x0 < x1 else -1
		var sy: int = 1 if y0 < y1 else -1
		var err: int = dx + dy
		var cx: int = x0
		var cy: int = y0
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		while true:
			blend_ink_pixel(cx, cy, ir, ig, ib, alpha)
			if cx == x1 and cy == y1:
				break
			var e2: int = 2 * err
			if e2 >= dy:
				err += dy
				cx += sx
			if e2 <= dx:
				err += dx
				cy += sy

	func draw_rect_outline(x0: int, y0: int, x1: int, y1: int, col: Color, alpha: float = 0.75) -> void:
		draw_hline(x0, x1, y0, col, alpha)
		draw_hline(x0, x1, y1, col, alpha)
		draw_vline(x0, y0 + 1, y1 - 1, col, alpha)
		draw_vline(x1, y0 + 1, y1 - 1, col, alpha)

	func draw_filled_rect(x0: int, y0: int, x1: int, y1: int, col: Color, alpha: float = 0.92) -> void:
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

	func draw_circle_outline(cx: int, cy: int, radius: int, col: Color, alpha: float = 0.80) -> void:
		var safe_r: int = maxi(radius, 1)
		var x: int = safe_r
		var y: int = 0
		var d: int = 1 - safe_r
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		while x >= y:
			blend_ink_pixel(cx + x, cy + y, ir, ig, ib, alpha)
			blend_ink_pixel(cx + y, cy + x, ir, ig, ib, alpha)
			blend_ink_pixel(cx - y, cy + x, ir, ig, ib, alpha)
			blend_ink_pixel(cx - x, cy + y, ir, ig, ib, alpha)
			blend_ink_pixel(cx - x, cy - y, ir, ig, ib, alpha)
			blend_ink_pixel(cx - y, cy - x, ir, ig, ib, alpha)
			blend_ink_pixel(cx + y, cy - x, ir, ig, ib, alpha)
			blend_ink_pixel(cx + x, cy - y, ir, ig, ib, alpha)
			y += 1
			if d < 0:
				d += 2 * y + 1
			else:
				x -= 1
				d += 2 * (y - x) + 1

	func draw_diamond(cx: int, cy: int, radius: int, col: Color, alpha: float = 0.82) -> void:
		var safe_r: int = maxi(radius, 1)
		var ir: float = col.r * 255.0
		var ig: float = col.g * 255.0
		var ib: float = col.b * 255.0
		for dy: int in range(-safe_r, safe_r + 1):
			var ady: int = absi(dy)
			for dx: int in range(-safe_r, safe_r + 1):
				if absi(dx) + ady <= safe_r:
					blend_ink_pixel(cx + dx, cy + dy, ir, ig, ib, alpha)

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
			var glyph_rows: Array
			if EXTRA_GLYPHS_5X7.has(ch):
				glyph_rows = EXTRA_GLYPHS_5X7[ch] as Array
			else:
				glyph_rows = ProceduralPageComposer.GLYPH_5X7.get(ch, ProceduralPageComposer.GLYPH_5X7["."]) as Array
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


static func has_glyph(ch: String) -> bool:
	if ch.is_empty():
		return false
	if ch == " ":
		return true
	if EXTRA_GLYPHS_5X7.has(ch) or ProceduralPageComposer.GLYPH_5X7.has(ch):
		return true
	var norm: String = normalize_text_for_apocrypha(ch)
	if norm.is_empty():
		return false
	for i: int in range(norm.length()):
		var nc: String = norm.substr(i, 1)
		if nc == " ":
			continue
		if not EXTRA_GLYPHS_5X7.has(nc) and not ProceduralPageComposer.GLYPH_5X7.has(nc):
			return false
	return true


static func resolve_spread_page_indices(page_index: int, total_pages: int) -> Dictionary:
	if total_pages <= 0:
		return {
			"left_index": -1,
			"right_index": -1,
			"is_flyleaf": true,
			"is_endleaf": false,
		}
	var safe_index: int = clampi(page_index, 0, total_pages - 1)
	if safe_index <= 0:
		return {
			"left_index": -1,
			"right_index": 0,
			"is_flyleaf": true,
			"is_endleaf": false,
		}
	var left_index: int = safe_index if (safe_index % 2 == 1) else (safe_index - 1)
	var right_candidate: int = left_index + 1
	if right_candidate < total_pages:
		return {
			"left_index": left_index,
			"right_index": right_candidate,
			"is_flyleaf": false,
			"is_endleaf": false,
		}
	return {
		"left_index": left_index,
		"right_index": -1,
		"is_flyleaf": false,
		"is_endleaf": true,
	}


static func render_book_spread_images(
	book_def: Dictionary,
	page_index: int,
	page_width: int = DEFAULT_PAGE_WIDTH,
	page_height: int = DEFAULT_PAGE_HEIGHT
) -> Dictionary:
	var safe_w: int = clampi(page_width, MIN_PAGE_DIM, MAX_PAGE_DIM)
	var safe_h: int = clampi(page_height, MIN_PAGE_DIM, MAX_PAGE_DIM)
	var pages_var: Variant = book_def.get("pages", [])
	var pages: Array = pages_var as Array if pages_var is Array else []
	var total_safe: int = maxi(pages.size(), 1)
	var spread: Dictionary = resolve_spread_page_indices(page_index, pages.size())

	var left_img: Image = null
	var left_idx: int = int(spread["left_index"])
	if bool(spread["is_flyleaf"]) or left_idx < 0:
		left_img = _render_flyleaf_page(book_def, pages.size(), safe_w, safe_h)
	else:
		var left_def: Dictionary = (
			pages[left_idx] as Dictionary if (left_idx < pages.size() and pages[left_idx] is Dictionary) else {}
		)
		left_img = _render_content_page(left_def, left_idx + 1, total_safe, "left", safe_w, safe_h)

	var right_img: Image = null
	var right_idx: int = int(spread["right_index"])
	if bool(spread["is_endleaf"]):
		right_img = _render_endleaf_page(book_def, pages.size(), safe_w, safe_h)
	elif right_idx >= 0 and right_idx < pages.size():
		var right_def: Dictionary = pages[right_idx] as Dictionary if pages[right_idx] is Dictionary else {}
		right_img = _render_content_page(right_def, right_idx + 1, total_safe, "right", safe_w, safe_h)
	else:
		right_img = _render_content_page({}, 1, total_safe, "right", safe_w, safe_h)

	return {
		"left": left_img,
		"right": right_img,
	}


static func _get_base_paper_rgb8(width: int, height: int) -> PackedByteArray:
	var key: String = "%dx%d" % [width, height]
	if _paper_cache.has(key):
		return (_paper_cache[key] as PackedByteArray).duplicate()

	var base_rgba: Image = ProceduralPageComposer.build_paper_base_image(width, height, APOCRYPHA_PAPER_SEED)
	if base_rgba.get_format() != Image.FORMAT_RGB8:
		base_rgba.convert(Image.FORMAT_RGB8)
	var bytes: PackedByteArray = base_rgba.get_data()
	# Envelhecimento sutil (levemente mais escuro/quente que folhas comuns)
	for i: int in range(0, bytes.size(), 3):
		bytes[i] = clampi(int(round(float(bytes[i]) * 0.96)), 0, 255)
		bytes[i + 1] = clampi(int(round(float(bytes[i + 1]) * 0.94)), 0, 255)
		bytes[i + 2] = clampi(int(round(float(bytes[i + 2]) * 0.90)), 0, 255)
	_paper_cache[key] = bytes
	return bytes.duplicate()


static func normalize_text_for_apocrypha(text: String) -> String:
	if text.is_empty():
		return ""
	var out: String = ""
	for i: int in range(text.length()):
		var ch: String = text.substr(i, 1)
		if PTBR_CHAR_NORMALIZE_MAP.has(ch):
			out += str(PTBR_CHAR_NORMALIZE_MAP[ch])
		else:
			out += ProceduralPageComposer.normalize_text_for_bitmap(ch)
	return out


static func _normalize_text(text: String) -> String:
	return normalize_text_for_apocrypha(text)


static func _render_flyleaf_page(
	book_def: Dictionary,
	page_count: int,
	width: int,
	height: int
) -> Image:
	var canvas: _RgbCanvas = _RgbCanvas.new(width, height, _get_base_paper_rgb8(width, height))
	var outer_m: int = maxi(14, roundi(float(width) * 0.08))
	var gutter_m: int = maxi(18, roundi(float(width) * 0.13))
	var top_m: int = maxi(18, roundi(float(height) * 0.06))
	var bottom_m: int = maxi(18, roundi(float(height) * 0.06))
	var x0: int = outer_m
	var x1: int = width - gutter_m - 1
	var y0: int = top_m
	var y1: int = height - bottom_m - 1
	var cx: int = (x0 + x1) >> 1
	var inner_left: int = x0 + 14
	var inner_right: int = x1 - 13
	var inner_w: int = maxi(24, inner_right - inner_left)

	canvas.draw_rect_outline(x0, y0, x1, y1, INK_RULE_COLOR, 0.78)
	canvas.draw_rect_outline(x0 + 5, y0 + 5, x1 - 5, y1 - 5, INK_RULE_COLOR, 0.52)

	# Selo Ø no topo
	var seal_y: int = roundi(float(height) * 0.17)
	canvas.draw_circle_outline(cx, seal_y, 18, INK_MUTED_COLOR, 0.72)
	var seal_w: int = _measure_text_px("Ø", 2)
	canvas.draw_text("Ø", cx - (seal_w >> 1), seal_y - 7, INK_HEADING_COLOR, 2, 0.94, inner_right, false)

	var cat: String = str(book_def.get("category", ""))
	var cat_label: String = _normalize_text(ApocryphaCatalog.get_category_label(cat))
	if not cat_label.is_empty():
		var cl_max: int = maxi(6, int(floor(float(inner_w) / float(GLYPH_STEP_X))))
		var cl_trunc: String = _truncate_text(cat_label, cl_max)
		var cl_w: int = _measure_text_px(cl_trunc, 1)
		canvas.draw_text(cl_trunc, cx - (cl_w >> 1), seal_y + 28, INK_MUTED_COLOR, 1, 0.85, inner_right, false)

	# Título
	var raw_title: String = str(book_def.get("title", Localization.t("apocrypha.untitled")))
	var clean_title: String = _normalize_text(raw_title)
	var t_scale: int = 2 if inner_w >= 180 else 1
	var t_step_x: int = GLYPH_STEP_X * t_scale
	var t_line_step: int = (GLYPH_H + 4) * t_scale
	var t_max_chars: int = maxi(4, int(floor(float(inner_w) / float(t_step_x))))
	var t_lines: PackedStringArray = _wrap_text(clean_title, t_max_chars)
	var cursor_y: int = roundi(float(height) * 0.34)
	var max_t_lines: int = mini(t_lines.size(), 4)
	for i: int in range(max_t_lines):
		var line: String = t_lines[i]
		var lw: int = _measure_text_px(line, t_scale)
		var lx: int = clampi(cx - (lw >> 1), inner_left, maxi(inner_left, inner_right - lw))
		canvas.draw_text(line, lx, cursor_y, INK_HEADING_COLOR, t_scale, 0.94, inner_right, false)
		cursor_y += t_line_step

	var orn_y: int = cursor_y + 12
	var span: int = maxi(24, int(round(float(inner_w) * 0.30)))
	canvas.draw_hline(cx - span, cx - 8, orn_y, INK_RULE_COLOR, 0.72)
	canvas.draw_hline(cx + 8, cx + span, orn_y, INK_RULE_COLOR, 0.72)
	canvas.draw_diamond(cx, orn_y, 4, INK_MUTED_COLOR, 0.82)

	var sub_raw: String = str(book_def.get("subtitle", "")).strip_edges()
	var sub_y: int = orn_y + 16
	var s_max_chars: int = maxi(6, int(floor(float(inner_w) / float(GLYPH_STEP_X))))
	if not sub_raw.is_empty():
		var s_lines: PackedStringArray = _wrap_text(_normalize_text(sub_raw), s_max_chars)
		for i: int in range(mini(s_lines.size(), 3)):
			var s_line: String = s_lines[i]
			var sw: int = _measure_text_px(s_line, 1)
			canvas.draw_text(s_line, cx - (sw >> 1), sub_y, INK_MUTED_COLOR, 1, 0.86, inner_right, false)
			sub_y += LINE_STEP_Y

	var series_label: String = str(book_def.get("series_label", "")).strip_edges()
	if not series_label.is_empty():
		var order: int = int(book_def.get("series_order", 0))
		var s_tag: String = _normalize_text(
			"%s · VOL. %d" % [series_label, order] if order > 0 else series_label
		)
		var st_trunc: String = _truncate_text(s_tag, s_max_chars)
		var stw: int = _measure_text_px(st_trunc, 1)
		canvas.draw_text(st_trunc, cx - (stw >> 1), y1 - 44, INK_MUTED_COLOR, 1, 0.84, inner_right, false)

	var footer_raw: String = _normalize_text(Localization.t("apocrypha.flyleaf_footer", {"count": maxi(page_count, 1)}))
	var footer: String = _truncate_text(footer_raw, s_max_chars)
	var fw: int = _measure_text_px(footer, 1)
	var fx: int = clampi(cx - (fw >> 1), inner_left, maxi(inner_left, inner_right - fw))
	canvas.draw_text(footer, fx, y1 - 24, INK_MUTED_COLOR, 1, 0.82, inner_right, false)
	return canvas.to_image()


static func _render_endleaf_page(
	_book_def: Dictionary,
	page_count: int,
	width: int,
	height: int
) -> Image:
	var canvas: _RgbCanvas = _RgbCanvas.new(width, height, _get_base_paper_rgb8(width, height))
	var gutter_m: int = maxi(16, roundi(float(width) * 0.13))
	var outer_m: int = maxi(12, roundi(float(width) * 0.08))
	var top_m: int = maxi(18, roundi(float(height) * 0.06))
	var bottom_m: int = maxi(18, roundi(float(height) * 0.06))
	var x0: int = gutter_m
	var x1: int = width - outer_m - 1
	var y0: int = top_m
	var y1: int = height - bottom_m - 1
	var cx: int = (x0 + x1) >> 1
	var inner_left: int = x0 + 14
	var inner_right: int = x1 - 13
	var inner_w: int = maxi(24, inner_right - inner_left)

	canvas.draw_rect_outline(x0, y0, x1, y1, INK_RULE_COLOR, 0.65)
	canvas.draw_rect_outline(x0 + 5, y0 + 5, x1 - 5, y1 - 5, INK_RULE_COLOR, 0.40)

	var emblem_y: int = roundi(float(height) * 0.44)
	canvas.draw_circle_outline(cx, emblem_y, 18, INK_MUTED_COLOR, 0.58)
	var emblem_w: int = _measure_text_px("Ø", 2)
	canvas.draw_text("Ø", cx - (emblem_w >> 1), emblem_y - 7, INK_MUTED_COLOR, 2, 0.78, inner_right, false)

	var orn_y: int = emblem_y + 32
	var span: int = maxi(20, int(round(float(inner_w) * 0.24)))
	canvas.draw_hline(cx - span, cx - 8, orn_y, INK_RULE_COLOR, 0.55)
	canvas.draw_hline(cx + 8, cx + span, orn_y, INK_RULE_COLOR, 0.55)
	canvas.draw_diamond(cx, orn_y, 3, INK_MUTED_COLOR, 0.68)

	var colophon: String = _normalize_text(Localization.t("apocrypha.endleaf_colophon", {"count": maxi(page_count, 1)}))
	var max_chars: int = maxi(6, int(floor(float(inner_w) / float(GLYPH_STEP_X))))
	var col_trunc: String = _truncate_text(colophon, max_chars)
	var col_w: int = _measure_text_px(col_trunc, 1)
	var col_x: int = clampi(cx - (col_w >> 1), inner_left, maxi(inner_left, inner_right - col_w))
	canvas.draw_text(col_trunc, col_x, y1 - 32, INK_MUTED_COLOR, 1, 0.80, inner_right, false)
	return canvas.to_image()


static func _render_content_page(
	page_def: Dictionary,
	page_number: int,
	total_pages: int,
	side: String,
	width: int,
	height: int
) -> Image:
	var canvas: _RgbCanvas = _RgbCanvas.new(width, height, _get_base_paper_rgb8(width, height))
	var is_left: bool = side.strip_edges().to_lower() == "left"
	var gutter_m: int = maxi(16, roundi(float(width) * 0.13))
	var outer_m: int = maxi(12, roundi(float(width) * 0.08))
	var margin_left: int = outer_m if is_left else gutter_m
	var margin_right: int = gutter_m if is_left else outer_m
	var margin_top: int = maxi(16, roundi(float(height) * 0.06))
	var margin_bottom: int = maxi(16, roundi(float(height) * 0.06))

	var content_x: int = margin_left
	var content_w: int = maxi(32, width - margin_left - margin_right)
	var content_x_end: int = content_x + content_w
	var header_y: int = margin_top
	var header_rule_y: int = header_y + GLYPH_H + 5
	var body_y: int = header_rule_y + 10
	var footer_y: int = height - margin_bottom - GLYPH_H
	var footnote_y: int = footer_y - 16
	var max_chars: int = maxi(6, int(floor(float(content_w + 1) / float(GLYPH_STEP_X))))

	var heading: String = _normalize_text(str(page_def.get("heading", "FOLIO %d" % page_number)))
	if not heading.is_empty():
		canvas.draw_text(_truncate_text(heading, max_chars), content_x, header_y, INK_HEADING_COLOR, 1, 0.94, content_x_end, true)
	canvas.draw_hline(content_x, content_x_end - 1, header_rule_y, INK_RULE_COLOR, 0.68)

	var diagram: String = str(page_def.get("diagram", "")).strip_edges().to_lower()
	var body_bottom: int = (footnote_y - 178) if not diagram.is_empty() else (footnote_y - 12)
	var body_raw: String = str(page_def.get("body", "")).replace("\r\n", "\n").replace("\r", "\n")
	var cursor_y: int = body_y

	if not body_raw.strip_edges().is_empty():
		var paragraphs: PackedStringArray = body_raw.split("\n", true)
		for para: String in paragraphs:
			if cursor_y + GLYPH_H > body_bottom:
				break
			var trimmed: String = para.strip_edges()
			if trimmed.is_empty():
				cursor_y += 6
				continue
			var wrapped: PackedStringArray = _wrap_text(_normalize_text(trimmed), max_chars)
			for w_line: String in wrapped:
				if cursor_y + GLYPH_H > body_bottom:
					break
				canvas.draw_text(w_line, content_x, cursor_y, INK_BODY_COLOR, 1, 0.92, content_x_end, false)
				cursor_y += LINE_STEP_Y + 2

	if not diagram.is_empty():
		var max_diag_bottom: int = footnote_y - 24
		var avail_diag_h: int = maxi(54, max_diag_bottom - (cursor_y + 10))
		var box_size: int = mini(135, mini(content_w - 16, avail_diag_h))
		# Para Esponja de Menger nivel 3 nitida, ajusta para multiplo de 27 quando couber
		if diagram == "menger_section":
			if box_size >= 135:
				box_size = 135
			elif box_size >= 108:
				box_size = 108
			elif box_size >= 81:
				box_size = 81
			elif box_size >= 54:
				box_size = 54
		var diag_x: int = content_x + ((content_w - box_size) >> 1)
		var diag_min_y: int = cursor_y + 10
		var diag_max_y: int = maxi(diag_min_y, max_diag_bottom - box_size)
		var diag_y: int = clampi(footnote_y - box_size - 26, diag_min_y, diag_max_y)
		_draw_diagram(canvas, diagram, diag_x, diag_y, box_size, content_x, content_x_end)

	var footnote: String = _normalize_text(str(page_def.get("footnote", "")).strip_edges())
	if not footnote.is_empty():
		canvas.draw_hline(content_x, content_x_end - 1, footnote_y - 6, INK_RULE_COLOR, 0.45)
		canvas.draw_text(_truncate_text(footnote, max_chars), content_x, footnote_y, INK_MUTED_COLOR, 1, 0.84, content_x_end, false)

	var page_label: String = _normalize_text("Ø · %d / %d" % [page_number, maxi(total_pages, 1)])
	var lw: int = _measure_text_px(page_label, 1)
	var lx: int = content_x if is_left else (content_x_end - lw)
	canvas.draw_text(page_label, lx, footer_y, INK_MUTED_COLOR, 1, 0.86, content_x_end, false)
	return canvas.to_image()


static func _draw_diagram(
	canvas: _RgbCanvas,
	diagram: String,
	x0: int,
	y0: int,
	size_px: int,
	content_x: int,
	content_x_end: int
) -> void:
	var caption: String = ""
	if diagram == "menger_section":
		_draw_menger_section(canvas, x0, y0, size_px, 3)
		caption = "FIG. M-3 : ESPONJA DE MENGER"
	elif diagram == "concentric_rings":
		_draw_concentric_rings(canvas, x0, y0, size_px)
		caption = "FIG. T-0 : PLANTA CONCENTRICA"
	elif diagram == "grid_mark":
		_draw_grid_mark(canvas, x0, y0, size_px)
		caption = "FIG. G-1 : INDICE DESLOCADO"
	else:
		return

	if not caption.is_empty():
		var cx: int = x0 + (size_px >> 1)
		var cw: int = _measure_text_px(caption, 1)
		var lx: int = clampi(cx - (cw >> 1), content_x, maxi(content_x, content_x_end - cw))
		canvas.draw_text(caption, lx, y0 + size_px + 8, INK_MUTED_COLOR, 1, 0.85, content_x_end, false)


static func _draw_menger_section(
	canvas: _RgbCanvas,
	x0: int,
	y0: int,
	size_px: int,
	depth: int
) -> void:
	var safe_size: int = maxi(size_px, 27)
	var x1: int = x0 + safe_size - 1
	var y1: int = y0 + safe_size - 1
	canvas.draw_filled_rect(x0, y0, x1, y1, INK_DIAGRAM_COLOR, 0.90)
	_punch_menger_holes(canvas, x0, y0, safe_size, maxi(depth, 1))
	canvas.draw_rect_outline(x0 - 2, y0 - 2, x1 + 2, y1 + 2, INK_RULE_COLOR, 0.65)
	# Marcas de cota nos cantos
	canvas.draw_hline(x0 - 6, x0 - 2, y0, INK_MUTED_COLOR, 0.65)
	canvas.draw_hline(x1 + 2, x1 + 6, y0, INK_MUTED_COLOR, 0.65)
	canvas.draw_hline(x0 - 6, x0 - 2, y1, INK_MUTED_COLOR, 0.65)
	canvas.draw_hline(x1 + 2, x1 + 6, y1, INK_MUTED_COLOR, 0.65)


static func _punch_menger_holes(
	canvas: _RgbCanvas,
	x: int,
	y: int,
	size_px: int,
	depth: int
) -> void:
	if depth <= 0 or size_px < 3:
		return
	var third: int = int(size_px / 3)
	if third <= 0:
		return
	var hx0: int = x + third
	var hy0: int = y + third
	var hx1: int = hx0 + third - 1
	var hy1: int = hy0 + third - 1
	canvas.draw_filled_rect(hx0, hy0, hx1, hy1, PAPER_PUNCH_COLOR, 0.96)
	canvas.draw_rect_outline(hx0, hy0, hx1, hy1, INK_RULE_COLOR, 0.45)

	if depth == 1:
		return
	for gy: int in range(3):
		for gx: int in range(3):
			if gx == 1 and gy == 1:
				continue
			_punch_menger_holes(canvas, x + gx * third, y + gy * third, third, depth - 1)


static func _draw_concentric_rings(
	canvas: _RgbCanvas,
	x0: int,
	y0: int,
	size_px: int
) -> void:
	var half: int = size_px >> 1
	var cx: int = x0 + half
	var cy: int = y0 + half
	canvas.draw_rect_outline(x0, y0, x0 + size_px - 1, y0 + size_px - 1, INK_RULE_COLOR, 0.50)
	var radii: Array[float] = [0.46, 0.35, 0.24, 0.13]
	for i: int in range(radii.size()):
		var r: int = maxi(4, roundi(float(size_px) * radii[i]))
		canvas.draw_circle_outline(cx, cy, r, INK_DIAGRAM_COLOR, 0.88 - float(i) * 0.08)
	var outer_r: float = float(size_px) * 0.46
	for s: int in range(8):
		var ang: float = float(s) * (TAU / 8.0)
		var ex: int = cx + roundi(cos(ang) * outer_r)
		var ey: int = cy + roundi(sin(ang) * outer_r)
		canvas.draw_line(cx, cy, ex, ey, INK_RULE_COLOR, 0.52)
	canvas.draw_diamond(cx, cy, 4, INK_HEADING_COLOR, 0.95)


static func _draw_grid_mark(
	canvas: _RgbCanvas,
	x0: int,
	y0: int,
	size_px: int
) -> void:
	var cells: int = 6
	var step: int = maxi(6, int(size_px / cells))
	var grid_px: int = step * cells
	var gx0: int = x0 + ((size_px - grid_px) >> 1)
	var gy0: int = y0 + ((size_px - grid_px) >> 1)
	var gx1: int = gx0 + grid_px
	var gy1: int = gy0 + grid_px

	for i: int in range(cells + 1):
		var px: int = gx0 + i * step
		var py: int = gy0 + i * step
		canvas.draw_vline(px, gy0, gy1, INK_RULE_COLOR, 0.65)
		canvas.draw_hline(gx0, gx1, py, INK_RULE_COLOR, 0.65)

	# Celula deslocada / marcada (representando +1 entrada)
	var mx0: int = gx0 + 4 * step + 3
	var my0: int = gy0 + 2 * step + 3
	var mx1: int = gx0 + 5 * step - 3
	var my1: int = gy0 + 3 * step - 3
	canvas.draw_filled_rect(mx0, my0, mx1, my1, INK_DIAGRAM_COLOR, 0.88)
	canvas.draw_line(gx0, gy0, mx0, my0, INK_MUTED_COLOR, 0.60)
	canvas.draw_rect_outline(gx0 + step + 2, gy0 + 4 * step + 2, gx0 + 2 * step - 2, gy0 + 5 * step - 2, INK_HEADING_COLOR, 0.88)
	canvas.draw_line(gx0 + step + 2, gy0 + 4 * step + 2, gx0 + 2 * step - 2, gy0 + 5 * step - 2, INK_HEADING_COLOR, 0.72)
	canvas.draw_line(gx0 + 2 * step - 2, gy0 + 4 * step + 2, gx0 + step + 2, gy0 + 5 * step - 2, INK_HEADING_COLOR, 0.72)


static func _measure_text_px(text: String, scale: int) -> int:
	if text.is_empty():
		return 0
	return (text.length() * GLYPH_STEP_X - 1) * maxi(scale, 1)


static func _truncate_text(text: String, max_chars: int) -> String:
	var safe_max: int = maxi(max_chars, 1)
	if text.length() <= safe_max:
		return text
	if safe_max <= 3:
		return text.substr(0, safe_max)
	return text.substr(0, safe_max - 3) + "..."


static func _wrap_text(text: String, max_chars: int) -> PackedStringArray:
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
