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
const INK_RUBRIC_COLOR: Color = Color(0.36, 0.12, 0.08, 1.0)
const INK_DIAGRAM_COLOR: Color = Color(0.14, 0.10, 0.07, 1.0)
const PAPER_PUNCH_COLOR: Color = Color(0.81, 0.75, 0.63, 1.0)

const EDITORIAL_BASE_LEADING: int = 14
const EDITORIAL_PARA_GAP: int = 9

static var _paper_cache_mutex: Mutex = Mutex.new()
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
		BitmapTypography.draw_text_on_bytes(
			bytes,
			width,
			height,
			3,
			text,
			x,
			y,
			col,
			scale,
			alpha,
			max_x_exclusive,
			bold,
			0.09
		)


static func has_glyph(ch: String) -> bool:
	return BitmapTypography.has_glyph(ch)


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


static func build_render_context(book_def: Dictionary) -> Dictionary:
	var pages_var: Variant = book_def.get("pages", [])
	var pages: Array = pages_var as Array if pages_var is Array else []
	var page_count: int = maxi(pages.size(), 1)
	var cat: String = str(book_def.get("category", ""))
	var captions: Dictionary = {}
	for page_var: Variant in pages:
		if not (page_var is Dictionary):
			continue
		var raw_diag: String = str((page_var as Dictionary).get("diagram", ""))
		var resolved_diag: String = ApocryphaIllustrations.resolve_illustration_id(raw_diag)
		if resolved_diag.is_empty() or captions.has(resolved_diag):
			continue
		var cap_key: String = ApocryphaIllustrations.get_caption_i18n_key(resolved_diag)
		if not cap_key.is_empty():
			captions[resolved_diag] = Localization.t(cap_key)
	return {
		"locale": Localization.get_locale(),
		"category_label": ApocryphaCatalog.get_category_label(cat),
		"untitled": Localization.t("apocrypha.untitled"),
		"flyleaf_footer": Localization.t("apocrypha.flyleaf_footer", {"count": page_count}),
		"endleaf_colophon": Localization.t("apocrypha.endleaf_colophon", {"count": page_count}),
		"folio_template": Localization.t("apocrypha.folio_fallback"),
		"captions": captions,
	}


static func render_single_page_image(
	book_def: Dictionary,
	page_index: int,
	side: String,
	page_width: int = DEFAULT_PAGE_WIDTH,
	page_height: int = DEFAULT_PAGE_HEIGHT,
	render_ctx: Dictionary = {}
) -> Image:
	var safe_w: int = clampi(page_width, MIN_PAGE_DIM, MAX_PAGE_DIM)
	var safe_h: int = clampi(page_height, MIN_PAGE_DIM, MAX_PAGE_DIM)
	var pages_var: Variant = book_def.get("pages", [])
	var pages: Array = pages_var as Array if pages_var is Array else []
	var total_safe: int = maxi(pages.size(), 1)
	var norm_side: String = "left" if side.strip_edges().to_lower() == "left" else "right"

	if page_index == -1:
		return _render_flyleaf_page(book_def, pages.size(), safe_w, safe_h, render_ctx)
	if page_index == -2:
		return _render_endleaf_page(book_def, pages.size(), safe_w, safe_h, render_ctx)
	if page_index >= 0 and page_index < pages.size():
		var page_def: Dictionary = pages[page_index] as Dictionary if pages[page_index] is Dictionary else {}
		return _render_content_page(page_def, page_index + 1, total_safe, norm_side, safe_w, safe_h, render_ctx)
	return _render_content_page({}, 1, total_safe, norm_side, safe_w, safe_h, render_ctx)


static func render_book_spread_images(
	book_def: Dictionary,
	page_index: int,
	page_width: int = DEFAULT_PAGE_WIDTH,
	page_height: int = DEFAULT_PAGE_HEIGHT,
	render_ctx: Dictionary = {}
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
		left_img = _render_flyleaf_page(book_def, pages.size(), safe_w, safe_h, render_ctx)
	else:
		var left_def: Dictionary = (
			pages[left_idx] as Dictionary if (left_idx < pages.size() and pages[left_idx] is Dictionary) else {}
		)
		left_img = _render_content_page(left_def, left_idx + 1, total_safe, "left", safe_w, safe_h, render_ctx)

	var right_img: Image = null
	var right_idx: int = int(spread["right_index"])
	if bool(spread["is_endleaf"]):
		right_img = _render_endleaf_page(book_def, pages.size(), safe_w, safe_h, render_ctx)
	elif right_idx >= 0 and right_idx < pages.size():
		var right_def: Dictionary = pages[right_idx] as Dictionary if pages[right_idx] is Dictionary else {}
		right_img = _render_content_page(right_def, right_idx + 1, total_safe, "right", safe_w, safe_h, render_ctx)
	else:
		right_img = _render_content_page({}, 1, total_safe, "right", safe_w, safe_h, render_ctx)

	return {
		"left": left_img,
		"right": right_img,
	}


static func _get_base_paper_rgb8(
	width: int,
	height: int,
	side: String = "right"
) -> PackedByteArray:
	var norm_side: String = side.strip_edges().to_lower()
	if norm_side != "left" and norm_side != "right":
		norm_side = "right"
	var key: String = "%dx%d|%s" % [width, height, norm_side]
	_paper_cache_mutex.lock()
	if _paper_cache.has(key):
		var cached: PackedByteArray = (_paper_cache[key] as PackedByteArray).duplicate()
		_paper_cache_mutex.unlock()
		return cached
	_paper_cache_mutex.unlock()

	var base_rgba: Image = ProceduralPageComposer.build_paper_base_image(
		width,
		height,
		APOCRYPHA_PAPER_SEED,
		""
	)
	if base_rgba.get_format() != Image.FORMAT_RGB8:
		base_rgba.convert(Image.FORMAT_RGB8)
	var bytes: PackedByteArray = base_rgba.get_data()
	# Envelhecimento sutil (levemente mais escuro/quente que folhas comuns)
	for i: int in range(0, bytes.size(), 3):
		bytes[i] = clampi(int(round(float(bytes[i]) * 0.96)), 0, 255)
		bytes[i + 1] = clampi(int(round(float(bytes[i + 1]) * 0.94)), 0, 255)
		bytes[i + 2] = clampi(int(round(float(bytes[i + 2]) * 0.90)), 0, 255)
	ProceduralPageComposer.apply_gutter_shadow_to_bytes(bytes, width, height, 3, norm_side, 1.08)

	_paper_cache_mutex.lock()
	if _paper_cache.size() >= 12 and not _paper_cache.has(key):
		_paper_cache.clear()
	_paper_cache[key] = bytes
	var copy: PackedByteArray = bytes.duplicate()
	_paper_cache_mutex.unlock()
	return copy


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
	height: int,
	render_ctx: Dictionary = {}
) -> Image:
	var canvas: _RgbCanvas = _RgbCanvas.new(width, height, _get_base_paper_rgb8(width, height, "left"))
	var outer_m: int = maxi(14, roundi(float(width) * 0.11))
	var gutter_m: int = maxi(18, roundi(float(width) * 0.16))
	var top_m: int = maxi(18, roundi(float(height) * 0.09))
	var bottom_m: int = maxi(18, roundi(float(height) * 0.10))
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
	var seal_y: int = y0 + roundi(float(y1 - y0) * 0.14)
	canvas.draw_circle_outline(cx, seal_y, 18, INK_MUTED_COLOR, 0.72)
	var seal_w: int = BitmapTypography.measure_text_width("Ø", 2)
	canvas.draw_text("Ø", cx - (seal_w >> 1), seal_y - 8, INK_HEADING_COLOR, 2, 0.94, inner_right, false)

	var cat: String = str(book_def.get("category", ""))
	var raw_cat_label: String = (
		str(render_ctx["category_label"])
		if render_ctx.has("category_label")
		else ApocryphaCatalog.get_category_label(cat)
	)
	var cat_label: String = BitmapTypography.to_display_upper(raw_cat_label)
	if not cat_label.is_empty():
		var cl_trunc: String = BitmapTypography.truncate_text(cat_label, inner_w, 1)
		var cl_w: int = BitmapTypography.measure_text_width(cl_trunc, 1)
		canvas.draw_text(cl_trunc, cx - (cl_w >> 1), seal_y + 28, INK_MUTED_COLOR, 1, 0.85, inner_right, false)

	# Titulo em caixa alta editorial
	var fallback_untitled: String = (
		str(render_ctx["untitled"])
		if render_ctx.has("untitled")
		else Localization.t("apocrypha.untitled")
	)
	var raw_title: String = str(book_def.get("title", fallback_untitled))
	var clean_title: String = BitmapTypography.to_display_upper(raw_title)
	var t_scale: int = 2 if inner_w >= 190 else 1
	var t_line_step: int = (BitmapTypography.GLYPH_HEIGHT + 3) * t_scale
	var t_lines: PackedStringArray = BitmapTypography.wrap_text_lines(clean_title, inner_w, t_scale)
	var cursor_y: int = y0 + roundi(float(y1 - y0) * 0.34)
	var max_t_lines: int = mini(t_lines.size(), 4)
	for i: int in range(max_t_lines):
		var line: String = t_lines[i]
		var lw: int = BitmapTypography.measure_text_width(line, t_scale)
		var lx: int = clampi(cx - (lw >> 1), inner_left, maxi(inner_left, inner_right - lw))
		canvas.draw_text(line, lx, cursor_y, INK_HEADING_COLOR, t_scale, 0.94, inner_right, false)
		cursor_y += t_line_step

	var orn_y: int = cursor_y + 12
	var span: int = maxi(24, int(round(float(inner_w) * 0.30)))
	canvas.draw_hline(cx - span, cx - 8, orn_y, INK_RULE_COLOR, 0.72)
	canvas.draw_hline(cx + 8, cx + span, orn_y, INK_RULE_COLOR, 0.72)
	canvas.draw_diamond(cx, orn_y, 4, INK_MUTED_COLOR, 0.82)

	# Subtitulo em caixa mista editorial
	var sub_raw: String = str(book_def.get("subtitle", "")).strip_edges()
	var sub_y: int = orn_y + 16
	if not sub_raw.is_empty():
		var s_lines: PackedStringArray = BitmapTypography.wrap_text_lines(sub_raw, inner_w, 1)
		for i: int in range(mini(s_lines.size(), 3)):
			var s_line: String = s_lines[i]
			var sw: int = BitmapTypography.measure_text_width(s_line, 1)
			canvas.draw_text(s_line, cx - (sw >> 1), sub_y, INK_MUTED_COLOR, 1, 0.86, inner_right, false)
			sub_y += BitmapTypography.DEFAULT_LINE_STEP_Y

	var series_label: String = str(book_def.get("series_label", "")).strip_edges()
	if not series_label.is_empty():
		var order: int = int(book_def.get("series_order", 0))
		var s_tag: String = BitmapTypography.to_display_upper(
			"%s · VOL. %d" % [series_label, order] if order > 0 else series_label
		)
		var st_trunc: String = BitmapTypography.truncate_text(s_tag, inner_w, 1)
		var stw: int = BitmapTypography.measure_text_width(st_trunc, 1)
		canvas.draw_text(st_trunc, cx - (stw >> 1), y1 - 44, INK_MUTED_COLOR, 1, 0.84, inner_right, false)

	var footer_raw: String = (
		str(render_ctx["flyleaf_footer"])
		if render_ctx.has("flyleaf_footer")
		else Localization.t("apocrypha.flyleaf_footer", {"count": maxi(page_count, 1)})
	)
	var footer: String = BitmapTypography.truncate_text(footer_raw, inner_w, 1)
	var fw: int = BitmapTypography.measure_text_width(footer, 1)
	var fx: int = clampi(cx - (fw >> 1), inner_left, maxi(inner_left, inner_right - fw))
	canvas.draw_text(footer, fx, y1 - 24, INK_MUTED_COLOR, 1, 0.82, inner_right, false)
	return canvas.to_image()


static func _render_endleaf_page(
	_book_def: Dictionary,
	page_count: int,
	width: int,
	height: int,
	render_ctx: Dictionary = {}
) -> Image:
	var canvas: _RgbCanvas = _RgbCanvas.new(width, height, _get_base_paper_rgb8(width, height, "right"))
	var gutter_m: int = maxi(18, roundi(float(width) * 0.16))
	var outer_m: int = maxi(14, roundi(float(width) * 0.11))
	var top_m: int = maxi(18, roundi(float(height) * 0.09))
	var bottom_m: int = maxi(18, roundi(float(height) * 0.10))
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
	var emblem_w: int = BitmapTypography.measure_text_width("Ø", 2)
	canvas.draw_text("Ø", cx - (emblem_w >> 1), emblem_y - 8, INK_MUTED_COLOR, 2, 0.78, inner_right, false)

	var orn_y: int = emblem_y + 32
	var span: int = maxi(20, int(round(float(inner_w) * 0.24)))
	canvas.draw_hline(cx - span, cx - 8, orn_y, INK_RULE_COLOR, 0.55)
	canvas.draw_hline(cx + 8, cx + span, orn_y, INK_RULE_COLOR, 0.55)
	canvas.draw_diamond(cx, orn_y, 3, INK_MUTED_COLOR, 0.68)

	var colophon: String = (
		str(render_ctx["endleaf_colophon"])
		if render_ctx.has("endleaf_colophon")
		else Localization.t("apocrypha.endleaf_colophon", {"count": maxi(page_count, 1)})
	)
	var col_trunc: String = BitmapTypography.truncate_text(colophon, inner_w, 1)
	var col_w: int = BitmapTypography.measure_text_width(col_trunc, 1)
	var col_x: int = clampi(cx - (col_w >> 1), inner_left, maxi(inner_left, inner_right - col_w))
	canvas.draw_text(col_trunc, col_x, y1 - 30, INK_MUTED_COLOR, 1, 0.80, inner_right, false)
	return canvas.to_image()


static func _parse_paragraphs(body_raw: String) -> PackedStringArray:
	var out: PackedStringArray = PackedStringArray()
	var normalized: String = body_raw.replace("\r\n", "\n").replace("\r", "\n")
	var raw_lines: PackedStringArray = normalized.split("\n", true)
	var buf: PackedStringArray = PackedStringArray()
	for line: String in raw_lines:
		var trimmed: String = line.strip_edges()
		if trimmed.is_empty():
			if not buf.is_empty():
				var joined: String = " ".join(buf).strip_edges()
				if not joined.is_empty():
					out.append(joined)
				buf.clear()
		else:
			buf.append(trimmed)
	if not buf.is_empty():
		var joined_end: String = " ".join(buf).strip_edges()
		if not joined_end.is_empty():
			out.append(joined_end)
	return out


static func _draw_editorial_drop_cap(
	canvas: _RgbCanvas,
	ch: String,
	x: int,
	y: int,
	scale: int
) -> Dictionary:
	var up_ch: String = BitmapTypography.to_display_upper(ch)
	if up_ch.length() > 1:
		up_ch = up_ch.substr(0, 1)
	var gw: int = BitmapTypography.get_glyph_width(up_ch, scale)
	var pad_x: int = 4
	var pad_y: int = 3
	var box_w: int = gw + pad_x * 2
	var box_h: int = 7 * scale + pad_y * 2
	canvas.draw_rect_outline(x, y, x + box_w - 1, y + box_h - 1, INK_RULE_COLOR, 0.56)
	canvas.draw_filled_rect(x + 1, y + 1, x + 2, y + 2, INK_RUBRIC_COLOR, 0.60)
	canvas.draw_filled_rect(x + box_w - 3, y + box_h - 3, x + box_w - 2, y + box_h - 2, INK_RUBRIC_COLOR, 0.60)
	canvas.draw_text(up_ch, x + pad_x, y + pad_y - 1 * scale, INK_RUBRIC_COLOR, scale, 0.96, x + box_w, true)
	return {"w": box_w, "h": box_h}


static func _draw_closing_ornament(
	canvas: _RgbCanvas,
	cx: int,
	y: int,
	content_w: int
) -> void:
	var half_span: int = maxi(18, roundi(float(content_w) * 0.17))
	canvas.draw_hline(cx - half_span, cx - 12, y, INK_RULE_COLOR, 0.48)
	canvas.draw_hline(cx + 12, cx + half_span, y, INK_RULE_COLOR, 0.48)
	canvas.draw_diamond(cx, y, 3, INK_MUTED_COLOR, 0.72)
	var star_w: int = BitmapTypography.measure_text_width("*", 1)
	canvas.draw_text("*", cx - 9 - (star_w >> 1), y - 4, INK_MUTED_COLOR, 1, 0.62, -1, false)
	canvas.draw_text("*", cx + 9 - (star_w >> 1), y - 4, INK_MUTED_COLOR, 1, 0.62, -1, false)


static func _render_content_page(
	page_def: Dictionary,
	page_number: int,
	total_pages: int,
	side: String,
	width: int,
	height: int,
	render_ctx: Dictionary = {}
) -> Image:
	var norm_side: String = "left" if side.strip_edges().to_lower() == "left" else "right"
	var canvas: _RgbCanvas = _RgbCanvas.new(width, height, _get_base_paper_rgb8(width, height, norm_side))
	var is_left: bool = norm_side == "left"
	var gutter_m: int = maxi(18, roundi(float(width) * 0.16))
	var outer_m: int = maxi(14, roundi(float(width) * 0.11))
	var margin_left: int = outer_m if is_left else gutter_m
	var margin_right: int = gutter_m if is_left else outer_m
	var margin_top: int = maxi(18, roundi(float(height) * 0.09))
	var margin_bottom: int = maxi(18, roundi(float(height) * 0.10))

	var content_x: int = margin_left
	var content_w: int = maxi(32, width - margin_left - margin_right)
	var content_x_end: int = content_x + content_w
	var content_cx: int = content_x + (content_w >> 1)
	var header_y: int = margin_top
	var header_rule_y: int = header_y + BitmapTypography.GLYPH_HEIGHT + 4
	var body_y: int = header_rule_y + 14
	var footer_y: int = mini(height - margin_bottom, height - BitmapTypography.GLYPH_HEIGHT - 6)
	var footnote_y: int = footer_y - 18
	var glyph_h: int = BitmapTypography.GLYPH_HEIGHT

	# Cabecalho corrente / titulo de capitulo em caixa alta + filete fino
	var folio_fallback: String = (
		str(render_ctx["folio_template"]).replace("{num}", str(page_number))
		if render_ctx.has("folio_template")
		else Localization.t("apocrypha.folio_fallback", {"num": page_number})
	)
	var raw_heading: String = str(page_def.get("heading", folio_fallback))
	var heading: String = BitmapTypography.to_display_upper(raw_heading)
	if not heading.is_empty():
		var h_trunc: String = BitmapTypography.truncate_text(heading, content_w, 1)
		canvas.draw_text(h_trunc, content_x, header_y, INK_HEADING_COLOR, 1, 0.94, content_x_end, true)
	canvas.draw_hline(content_x, content_x_end - 1, header_rule_y, INK_RULE_COLOR, 0.68)

	var raw_diagram: String = str(page_def.get("diagram", "")).strip_edges().to_lower()
	var diagram: String = ApocryphaIllustrations.resolve_illustration_id(raw_diagram)
	var body_bottom: int = (footnote_y - 178) if not diagram.is_empty() else (footnote_y - 16)
	var body_raw: String = str(page_def.get("body", ""))
	var paragraphs: PackedStringArray = _parse_paragraphs(body_raw)
	var cursor_y: int = body_y

	var leading: int = EDITORIAL_BASE_LEADING
	var para_gap: int = EDITORIAL_PARA_GAP
	var indent_px: int = clampi(roundi(float(content_w) * 0.046), 12, 14)

	# Pre-calculo de respiro vertical para paginas curtas sem diagrama
	var use_drop_cap: bool = false
	var drop_scale: int = 2
	var dc_first_ch: String = ""
	var dc_rest_p0: String = ""
	var dc_box_w: int = 0
	var dc_box_h: int = 0
	var dc_gap: int = 7

	if not paragraphs.is_empty():
		var p0: String = paragraphs[0]
		var first_ch: String = p0.substr(0, 1)
		if p0.length() >= 4 and BitmapTypography.is_letter(first_ch):
			use_drop_cap = true
			dc_first_ch = first_ch
			dc_rest_p0 = p0.substr(1).strip_edges(true, false)
			drop_scale = 3 if (content_w >= 220 and diagram.is_empty()) else 2
			var up_dc: String = BitmapTypography.to_display_upper(first_ch)
			if up_dc.length() > 1:
				up_dc = up_dc.substr(0, 1)
			dc_box_w = BitmapTypography.get_glyph_width(up_dc, drop_scale) + 8
			dc_box_h = 7 * drop_scale + 6

		# Estima altura total em espacamento base para decidir respiro
		var avail_h: int = maxi(40, body_bottom - body_y)
		var est_lines: int = 0
		for pi: int in range(paragraphs.size()):
			if pi == 0 and use_drop_cap:
				var wrap_w: int = maxi(24, content_w - dc_box_w - dc_gap)
				var dc_lines_needed: int = maxi(2, int(ceil(float(dc_box_h + 2) / float(leading))))
				var w_arr: Array[int] = []
				for _k: int in range(dc_lines_needed):
					w_arr.append(wrap_w)
				est_lines += maxi(dc_lines_needed, BitmapTypography.wrap_text_lines_varied(dc_rest_p0, w_arr, content_w, 1).size())
			else:
				var ind: int = indent_px if pi > 0 else 0
				var w_arr2: Array[int] = []
				if ind > 0:
					w_arr2.append(maxi(24, content_w - ind))
				est_lines += BitmapTypography.wrap_text_lines_varied(paragraphs[pi], w_arr2, content_w, 1).size()
		var est_h: int = est_lines * leading + maxi(0, paragraphs.size() - 1) * para_gap

		if diagram.is_empty():
			var fill_ratio: float = float(est_h) / float(avail_h)
			if fill_ratio < 0.58:
				var boost: float = clampf((0.58 - fill_ratio) / 0.30, 0.0, 1.0)
				leading = EDITORIAL_BASE_LEADING + roundi(lerpf(1.0, 4.0, boost))
				para_gap = EDITORIAL_PARA_GAP + roundi(lerpf(2.0, 5.0, boost))
				cursor_y += mini(14, roundi(lerpf(4.0, 14.0, boost)))

		var had_overflow: bool = false
		for pi: int in range(paragraphs.size()):
			if cursor_y + glyph_h > body_bottom:
				had_overflow = true
				break
			if pi > 0:
				cursor_y += para_gap
			if cursor_y + glyph_h > body_bottom:
				had_overflow = true
				break

			if pi == 0 and use_drop_cap and (cursor_y + dc_box_h <= body_bottom + 4):
				var dc_info: Dictionary = _draw_editorial_drop_cap(canvas, dc_first_ch, content_x, cursor_y + 1, drop_scale)
				var actual_w: int = int(dc_info["w"])
				var actual_h: int = int(dc_info["h"])
				var text_x: int = content_x + actual_w + dc_gap
				var wrap_w: int = maxi(24, content_w - actual_w - dc_gap)
				var dc_lines_count: int = maxi(2, int(ceil(float(actual_h + 2) / float(leading))))
				var dc_widths: Array[int] = []
				for _k: int in range(dc_lines_count):
					dc_widths.append(wrap_w)
				var wrapped_p0: PackedStringArray = BitmapTypography.wrap_text_lines_varied(dc_rest_p0, dc_widths, content_w, 1)
				for li: int in range(wrapped_p0.size()):
					if cursor_y + glyph_h > body_bottom:
						had_overflow = true
						break
					var lx: int = text_x if li < dc_lines_count else content_x
					canvas.draw_text(wrapped_p0[li], lx, cursor_y, INK_BODY_COLOR, 1, 0.94, content_x_end, false)
					cursor_y += leading
				if wrapped_p0.size() < dc_lines_count:
					cursor_y += (dc_lines_count - wrapped_p0.size()) * leading
			else:
				var ind: int = indent_px if pi > 0 else 0
				var widths: Array[int] = []
				if ind > 0:
					widths.append(maxi(24, content_w - ind))
				var wrapped: PackedStringArray = BitmapTypography.wrap_text_lines_varied(paragraphs[pi], widths, content_w, 1)
				for li: int in range(wrapped.size()):
					if cursor_y + glyph_h > body_bottom:
						had_overflow = true
						break
					var lx: int = (content_x + ind) if (li == 0 and ind > 0) else content_x
					canvas.draw_text(wrapped[li], lx, cursor_y, INK_BODY_COLOR, 1, 0.94, content_x_end, false)
					cursor_y += leading

		# Ornamento tipografico discreto no encerramento de paginas curtas sem diagrama
		if diagram.is_empty() and not had_overflow and (body_bottom - cursor_y) >= 34:
			var orn_y: int = cursor_y + mini(28, maxi(18, (body_bottom - cursor_y) >> 2))
			if orn_y + 10 < body_bottom:
				_draw_closing_ornament(canvas, content_cx, orn_y, content_w)

	if not diagram.is_empty():
		var max_diag_bottom: int = footnote_y - 24
		var avail_diag_h: int = maxi(54, max_diag_bottom - (cursor_y + 10))
		var box_size: int = mini(136, mini(content_w - 16, avail_diag_h))
		var diag_x: int = content_x + ((content_w - box_size) >> 1)
		var diag_min_y: int = cursor_y + 10
		var diag_max_y: int = maxi(diag_min_y, max_diag_bottom - box_size)
		var diag_y: int = clampi(footnote_y - box_size - 26, diag_min_y, diag_max_y)
		_draw_diagram(canvas, diagram, diag_x, diag_y, box_size, content_x, content_x_end, render_ctx)

	var footnote: String = str(page_def.get("footnote", "")).strip_edges()
	var override_fn: String = str(render_ctx.get("dissonance_footnote", "")).strip_edges()
	if not override_fn.is_empty():
		var target_fn_page: int = int(render_ctx.get("dissonance_footnote_page_number", 1))
		if page_number == target_fn_page:
			footnote = override_fn
	if not footnote.is_empty():
		canvas.draw_hline(content_x, content_x_end - 1, footnote_y - 6, INK_RULE_COLOR, 0.45)
		var fn_trunc: String = BitmapTypography.truncate_text(footnote, content_w, 1)
		canvas.draw_text(fn_trunc, content_x, footnote_y, INK_MUTED_COLOR, 1, 0.84, content_x_end, false)

	var page_label: String = "Ø · %d / %d" % [page_number, maxi(total_pages, 1)]
	var lw: int = BitmapTypography.measure_text_width(page_label, 1)
	var lx: int = content_x + ((content_w - lw) >> 1)
	canvas.draw_text(page_label, lx, footer_y, INK_MUTED_COLOR, 1, 0.86, content_x_end, false)
	return canvas.to_image()


static func _draw_diagram(
	canvas: _RgbCanvas,
	diagram: String,
	x0: int,
	y0: int,
	size_px: int,
	content_x: int,
	content_x_end: int,
	render_ctx: Dictionary = {}
) -> void:
	var resolved: String = ApocryphaIllustrations.resolve_illustration_id(diagram)
	if resolved.is_empty():
		return
	var drawn: bool = ApocryphaIllustrations.draw_illustration(
		canvas.bytes,
		canvas.width,
		canvas.height,
		resolved,
		x0,
		y0,
		size_px
	)
	if not drawn:
		return

	var caption: String = ""
	var ctx_captions_var: Variant = render_ctx.get("captions", null)
	if ctx_captions_var is Dictionary:
		var ctx_captions: Dictionary = ctx_captions_var as Dictionary
		if ctx_captions.has(resolved):
			caption = str(ctx_captions[resolved]).strip_edges()
	if caption.is_empty():
		var cap_key: String = ApocryphaIllustrations.get_caption_i18n_key(resolved)
		if not cap_key.is_empty():
			caption = Localization.t(cap_key).strip_edges()

	if not caption.is_empty():
		var cx: int = x0 + (size_px >> 1)
		var max_cap_w: int = maxi(24, content_x_end - content_x)
		var upper_cap: String = BitmapTypography.truncate_text(
			BitmapTypography.to_display_upper(caption),
			max_cap_w,
			1
		)
		var cw: int = BitmapTypography.measure_text_width(upper_cap, 1)
		var lx: int = clampi(cx - (cw >> 1), content_x, maxi(content_x, content_x_end - cw))
		canvas.draw_text(upper_cap, lx, y0 + size_px + 6, INK_MUTED_COLOR, 1, 0.86, content_x_end, false)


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
