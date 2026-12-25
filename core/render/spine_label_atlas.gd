class_name SpineLabelAtlas
extends RefCounted

const ATLAS_WIDTH: int = 2048
const ATLAS_HEIGHT: int = 1024
const GRID_COLS: int = 32
const GRID_ROWS: int = 4
const MAX_TILES: int = GRID_COLS * GRID_ROWS
const TILE_WIDTH: int = 64
const TILE_HEIGHT: int = 256

const BADGE_NONE: int = 0
const BADGE_HAS_PROGRESS: int = 1
const BADGE_IS_FAVORITE: int = 2

const TITLE_TOP_Y: int = 40
const TITLE_BOTTOM_Y: int = 216
const TITLE_MAX_LEN_PX: int = TITLE_BOTTOM_Y - TITLE_TOP_Y + 1
const FILLET_LEFT_X: int = 10
const FILLET_RIGHT_X: int = 53
const FONT_SIZE: int = 17
const LETTER_TRACKING: int = 1
const SHADOW_OFFSET_X: int = -1
const SHADOW_OFFSET_Y: int = 1
const MAX_INK_WIDTH_PX: int = 24

const FALLBACK_TITLE: String = "Vol."

static var _shared_font: SystemFont = null
static var _shared_font_rids: Array[RID] = []
static var _font_initialized: bool = false

var _atlas_image: Image = null
var _atlas_texture: ImageTexture = null
var _dirty: bool = false
var _upload_count: int = 0

var _slot_by_key: Dictionary = {}
var _sig_by_key: Dictionary = {}
var _key_by_slot: Dictionary = {}
var _next_free_slot: int = 0
var _recycle_cursor: int = 0


func _init() -> void:
	_atlas_image = Image.create(ATLAS_WIDTH, ATLAS_HEIGHT, false, Image.FORMAT_RGBA8)
	_atlas_image.fill(Color(0.0, 0.0, 0.0, 0.0))
	_dirty = true


static func _ensure_shared_font() -> Array[RID]:
	if _font_initialized:
		return _shared_font_rids
	_font_initialized = true
	_shared_font_rids = []
	var sf: SystemFont = SystemFont.new()
	sf.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Cambria", "Times New Roman", "Serif"])
	sf.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	sf.subpixel_positioning = TextServer.SUBPIXEL_POSITIONING_DISABLED
	var raw_rids: Array[RID] = sf.get_rids()
	for rid: RID in raw_rids:
		if rid.is_valid():
			_shared_font_rids.append(rid)
	if not _shared_font_rids.is_empty():
		_shared_font = sf
	return _shared_font_rids


static func _sanitize_title(raw_title: String) -> String:
	var normalized: String = raw_title.replace("\r", " ").replace("\n", " ").replace("\t", " ")
	var parts: PackedStringArray = normalized.split(" ", false)
	if parts.is_empty():
		return ""
	return " ".join(parts).strip_edges()


func get_grid_size() -> Vector2i:
	return Vector2i(GRID_COLS, GRID_ROWS)


func get_atlas_image() -> Image:
	return _atlas_image


func is_dirty() -> bool:
	return _dirty


func get_upload_count() -> int:
	return _upload_count


func get_atlas_texture() -> ImageTexture:
	if _atlas_texture == null:
		if not _atlas_image.has_mipmaps():
			_atlas_image.generate_mipmaps(false)
		_atlas_texture = ImageTexture.create_from_image(_atlas_image)
		_dirty = false
		_upload_count += 1
	elif _dirty:
		if not _atlas_image.has_mipmaps():
			_atlas_image.generate_mipmaps(false)
		_atlas_texture.update(_atlas_image)
		_dirty = false
		_upload_count += 1
	return _atlas_texture


func clear() -> void:
	_slot_by_key.clear()
	_sig_by_key.clear()
	_key_by_slot.clear()
	_next_free_slot = 0
	_recycle_cursor = 0
	if _atlas_image.has_mipmaps():
		_atlas_image.clear_mipmaps()
	_atlas_image.fill(Color(0.0, 0.0, 0.0, 0.0))
	_dirty = (_atlas_texture != null)


func allocate_tile(
	book_key: String,
	title: String,
	style: String = ProceduralTextureBakery.COVER_STYLE_LEATHER,
	badge_flags: int = BADGE_NONE
) -> Vector2i:
	var clean_key: String = book_key.strip_edges()
	var resolved_style: String = ProceduralTextureBakery.normalize_book_cover_style(style)
	var clean_title: String = _sanitize_title(title)
	var sig: String = "%s|%s|%d" % [clean_title, resolved_style, badge_flags]

	var slot: int = -1
	if _slot_by_key.has(clean_key):
		slot = int(_slot_by_key[clean_key])
		if str(_sig_by_key.get(clean_key, "")) == sig:
			return Vector2i(slot % GRID_COLS, slot / GRID_COLS)
	else:
		if _next_free_slot < MAX_TILES:
			slot = _next_free_slot
			_next_free_slot += 1
		else:
			slot = _recycle_cursor
			_recycle_cursor = (_recycle_cursor + 1) % MAX_TILES
			if _key_by_slot.has(slot):
				var evicted_key: String = str(_key_by_slot[slot])
				_slot_by_key.erase(evicted_key)
				_sig_by_key.erase(evicted_key)
		_slot_by_key[clean_key] = slot
		_key_by_slot[slot] = clean_key

	_sig_by_key[clean_key] = sig

	var tile_img: Image = _render_tile(clean_title, resolved_style, badge_flags)
	var col: int = slot % GRID_COLS
	var row: int = slot / GRID_COLS
	var dst: Vector2i = Vector2i(col * TILE_WIDTH, row * TILE_HEIGHT)
	if _atlas_image.has_mipmaps():
		_atlas_image.clear_mipmaps()
	_atlas_image.blit_rect(tile_img, Rect2i(0, 0, TILE_WIDTH, TILE_HEIGHT), dst)
	_dirty = true
	return Vector2i(col, row)


func _render_tile(clean_title: String, resolved_style: String, badge_flags: int) -> Image:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(TILE_WIDTH * TILE_HEIGHT * 4)

	var is_leather: bool = resolved_style == ProceduralTextureBakery.COVER_STYLE_LEATHER

	var text_r: int = 232 if is_leather else 228
	var text_g: int = 200 if is_leather else 218
	var text_b: int = 126 if is_leather else 196
	var text_a: int = 225 if is_leather else 215

	var shadow_r: int = 14
	var shadow_g: int = 9 if is_leather else 10
	var shadow_b: int = 5 if is_leather else 7
	var shadow_a: int = 115 if is_leather else 130

	# Filetes minimalistas (fundo 100% transparente em todos os 3 estilos)
	if is_leather:
		for line_y: int in [22, 26, 229, 233]:
			_draw_hline(bytes, FILLET_LEFT_X, FILLET_RIGHT_X, line_y, 216, 184, 112, 185)
	else:
		for line_y: int in [26, 229]:
			_draw_hline(bytes, FILLET_LEFT_X, FILLET_RIGHT_X, line_y, 215, 202, 178, 120)

	# Badges discretos (4x3 px) próximos ao topo
	if (badge_flags & BADGE_HAS_PROGRESS) != 0:
		_fill_rect(bytes, 24, 11, 27, 13, 224, 172, 78, 210)
	if (badge_flags & BADGE_IS_FAVORITE) != 0:
		_fill_rect(bytes, 36, 11, 39, 13, 204, 84, 76, 210)

	var display_title: String = clean_title if not clean_title.is_empty() else FALLBACK_TITLE
	var rendered_with_font: bool = _render_title_system_font(
		bytes,
		display_title,
		text_r, text_g, text_b, text_a,
		shadow_r, shadow_g, shadow_b, shadow_a
	)
	if not rendered_with_font:
		_render_title_bitmap_fallback(
			bytes,
			display_title,
			text_r, text_g, text_b, text_a,
			shadow_r, shadow_g, shadow_b, shadow_a
		)

	return Image.create_from_data(TILE_WIDTH, TILE_HEIGHT, false, Image.FORMAT_RGBA8, bytes)


func _render_title_system_font(
	bytes: PackedByteArray,
	display_title: String,
	text_r: int,
	text_g: int,
	text_b: int,
	text_a: int,
	shadow_r: int,
	shadow_g: int,
	shadow_b: int,
	shadow_a: int
) -> bool:
	var rids: Array[RID] = _ensure_shared_font()
	if rids.is_empty():
		return false
	var ts: TextServer = TextServerManager.get_primary_interface()
	if ts == null:
		return false

	var primary_rid: RID = rids[0]
	var size_vec: Vector2i = Vector2i(FONT_SIZE, 0)
	var ellipsis_str: String = "…" if _find_glyph_rid(ts, rids, "…".unicode_at(0))["gidx"] != 0 else "..."
	var fitted_title: String = _truncate_title_for_font(ts, rids, display_title, ellipsis_str, TITLE_MAX_LEN_PX)
	if fitted_title.is_empty():
		return false

	# Passo 1: consultar métricas e uv_rect de todos os glifos ANTES de extrair texturas
	var glyph_runs: Array[Dictionary] = []
	var pen_x: int = 2
	var max_pen_x: int = 2
	var used_tex_keys: Dictionary = {}
	var count: int = fitted_title.length()

	for i: int in range(count):
		var cp: int = fitted_title.unicode_at(i)
		var resolved: Dictionary = _find_glyph_rid(ts, rids, cp)
		var rid: RID = resolved["rid"] as RID
		var gidx: int = int(resolved["gidx"])
		var adv_x: int = roundi(ts.font_get_glyph_advance(rid, FONT_SIZE, gidx).x)
		var gsz: Vector2 = ts.font_get_glyph_size(rid, size_vec, gidx)
		var goff: Vector2 = ts.font_get_glyph_offset(rid, size_vec, gidx)
		var tidx: int = ts.font_get_glyph_texture_idx(rid, size_vec, gidx)
		var uv: Rect2 = ts.font_get_glyph_uv_rect(rid, size_vec, gidx)

		if tidx >= 0 and gsz.x > 0.0 and gsz.y > 0.0:
			var tkey: String = "%d:%d" % [rid.get_id(), tidx]
			if not used_tex_keys.has(tkey):
				used_tex_keys[tkey] = {"rid": rid, "tidx": tidx}
			glyph_runs.append({
				"tkey": tkey,
				"pen_x": pen_x,
				"gsz": gsz,
				"goff": goff,
				"uv": uv,
			})
		pen_x += adv_x
		if i < count - 1:
			pen_x += LETTER_TRACKING
		max_pen_x = maxi(max_pen_x, pen_x)

	if glyph_runs.is_empty():
		return false

	# Passo 2: snapshot das imagens de atlas de glifos do TextServer
	var tex_cache: Dictionary = {}
	for tkey: String in used_tex_keys.keys():
		var info: Dictionary = used_tex_keys[tkey] as Dictionary
		var t_rid: RID = info["rid"] as RID
		var t_idx: int = int(info["tidx"])
		var t_img: Image = ts.font_get_texture_image(t_rid, size_vec, t_idx)
		if t_img == null or t_img.is_empty():
			continue
		tex_cache[tkey] = {
			"w": t_img.get_width(),
			"h": t_img.get_height(),
			"fmt": t_img.get_format(),
			"data": t_img.get_data(),
			"img": t_img,
		}

	if tex_cache.is_empty():
		return false

	var ascent: float = ts.font_get_ascent(primary_rid, FONT_SIZE)
	var descent: float = ts.font_get_descent(primary_rid, FONT_SIZE)
	var buf_w: int = clampi(max_pen_x + 6, 1, TITLE_MAX_LEN_PX + 8)
	var buf_h: int = clampi(int(ceil(ascent + descent)) + 6, 16, 30)
	var baseline_y: int = int(ceil(ascent)) + 2

	var cov_buf: PackedByteArray = PackedByteArray()
	cov_buf.resize(buf_w * buf_h)

	var min_bx: int = buf_w
	var max_bx: int = -1
	var min_by: int = buf_h
	var max_by: int = -1

	for run: Dictionary in glyph_runs:
		var tkey: String = str(run["tkey"])
		if not tex_cache.has(tkey):
			continue
		var tex: Dictionary = tex_cache[tkey] as Dictionary
		var tw: int = int(tex["w"])
		var th: int = int(tex["h"])
		var tfmt: int = int(tex["fmt"])
		var tdata: PackedByteArray = tex["data"] as PackedByteArray
		var timg: Image = tex["img"] as Image

		var gsz: Vector2 = run["gsz"] as Vector2
		var goff: Vector2 = run["goff"] as Vector2
		var uv: Rect2 = run["uv"] as Rect2
		var g_pen_x: int = int(run["pen_x"])

		var is_normalized: bool = (
			uv.position.x + uv.size.x <= 1.001
			and uv.position.y + uv.size.y <= 1.001
			and (gsz.x > 2.0 or gsz.y > 2.0)
		)
		var src_x0: int = int(floor(uv.position.x * float(tw) if is_normalized else uv.position.x))
		var src_y0: int = int(floor(uv.position.y * float(th) if is_normalized else uv.position.y))
		var src_w: int = int(round(uv.size.x * float(tw) if is_normalized else uv.size.x))
		var src_h: int = int(round(uv.size.y * float(th) if is_normalized else uv.size.y))
		if src_w <= 0 or src_h <= 0:
			continue

		var dst_x0: int = g_pen_x + roundi(goff.x)
		var dst_y0: int = baseline_y + roundi(goff.y)

		for gy: int in range(src_h):
			var sy: int = src_y0 + gy
			var by: int = dst_y0 + gy
			if sy < 0 or sy >= th or by < 0 or by >= buf_h:
				continue
			for gx: int in range(src_w):
				var sx: int = src_x0 + gx
				var bx: int = dst_x0 + gx
				if sx < 0 or sx >= tw or bx < 0 or bx >= buf_w:
					continue
				var alpha_byte: int = _sample_glyph_alpha(tdata, timg, tw, tfmt, sx, sy)
				if alpha_byte <= 0:
					continue
				var boff: int = by * buf_w + bx
				if alpha_byte > cov_buf[boff]:
					cov_buf[boff] = alpha_byte
				if bx < min_bx:
					min_bx = bx
				if bx > max_bx:
					max_bx = bx
				if by < min_by:
					min_by = by
				if by > max_by:
					max_by = by

	if max_bx < min_bx or max_by < min_by:
		return false

	# Limita a altura útil (largura na lombada) sem distorcer, mantendo faixa central elegante
	var raw_ink_h: int = max_by - min_by + 1
	var eff_min_by: int = min_by
	var eff_max_by: int = max_by
	if raw_ink_h > MAX_INK_WIDTH_PX:
		var excess: int = raw_ink_h - MAX_INK_WIDTH_PX
		eff_min_by = min_by + (excess >> 1)
		eff_max_by = eff_min_by + MAX_INK_WIDTH_PX - 1

	var ink_len: int = max_bx - min_bx + 1
	var ink_h: int = eff_max_by - eff_min_by + 1
	var base_x: int = (TILE_WIDTH - ink_h) >> 1
	var start_y: int = TITLE_TOP_Y + maxi(0, (TITLE_MAX_LEN_PX - ink_len) >> 1)

	# Rotação 90° sentido horário (leitura natural de cima para baixo)
	# Passe A: micro-sombra de baixo-relevo
	for by: int in range(eff_min_by, eff_max_by + 1):
		var tx: int = base_x + (eff_max_by - by) + SHADOW_OFFSET_X
		if tx < 0 or tx >= TILE_WIDTH:
			continue
		var row_off: int = by * buf_w
		for bx: int in range(min_bx, max_bx + 1):
			var cov: int = cov_buf[row_off + bx]
			if cov <= 0:
				continue
			var ty: int = start_y + (bx - min_bx) + SHADOW_OFFSET_Y
			if ty < 0 or ty >= TILE_HEIGHT:
				continue
			var eff_a: int = (shadow_a * cov + 127) / 255
			_blend_pixel(bytes, tx, ty, shadow_r, shadow_g, shadow_b, eff_a)

	# Passe B: tinta / douração principal
	for by: int in range(eff_min_by, eff_max_by + 1):
		var tx: int = base_x + (eff_max_by - by)
		if tx < 0 or tx >= TILE_WIDTH:
			continue
		var row_off: int = by * buf_w
		for bx: int in range(min_bx, max_bx + 1):
			var cov: int = cov_buf[row_off + bx]
			if cov <= 0:
				continue
			var ty: int = start_y + (bx - min_bx)
			if ty < 0 or ty >= TILE_HEIGHT:
				continue
			var eff_a: int = (text_a * cov + 127) / 255
			_blend_pixel(bytes, tx, ty, text_r, text_g, text_b, eff_a)

	return true


func _render_title_bitmap_fallback(
	bytes: PackedByteArray,
	display_title: String,
	text_r: int,
	text_g: int,
	text_b: int,
	text_a: int,
	shadow_r: int,
	shadow_g: int,
	shadow_b: int,
	shadow_a: int
) -> void:
	var norm: String = ProceduralPageComposer.normalize_text_for_bitmap(display_title)
	if norm.is_empty():
		norm = "VOL"
	var step_y: int = ProceduralPageComposer.GLYPH_STEP_X
	var glyph_w: int = ProceduralPageComposer.GLYPH_W
	var glyph_h: int = ProceduralPageComposer.GLYPH_H
	var max_chars: int = maxi(1, int(floor(float(TITLE_MAX_LEN_PX - glyph_w) / float(step_y))) + 1)

	if norm.length() > max_chars:
		if max_chars <= 3:
			norm = norm.substr(0, max_chars)
		else:
			var trimmed: String = norm.substr(0, max_chars - 3).strip_edges()
			norm = (trimmed if not trimmed.is_empty() else norm.substr(0, max_chars - 3)) + "..."

	var total_h: int = maxi(0, (norm.length() - 1) * step_y + glyph_w)
	var start_y: int = TITLE_TOP_Y + maxi(0, (TITLE_MAX_LEN_PX - total_h) >> 1)
	var base_x: int = (TILE_WIDTH - glyph_h) >> 1

	# Passe A: micro-sombra
	var cursor_y: int = start_y
	for i: int in range(norm.length()):
		var ch: String = norm.substr(i, 1)
		var glyph_rows: Array = ProceduralPageComposer.GLYPH_5X7.get(ch, ProceduralPageComposer.GLYPH_5X7["."]) as Array
		if ch != " ":
			for gy: int in range(glyph_h):
				var row_bits: int = int(glyph_rows[gy])
				if row_bits == 0:
					continue
				var tx: int = base_x + (glyph_h - 1 - gy) + SHADOW_OFFSET_X
				for gx: int in range(glyph_w):
					if (row_bits & (1 << (4 - gx))) == 0:
						continue
					var ty: int = cursor_y + gx + SHADOW_OFFSET_Y
					_blend_pixel(bytes, tx, ty, shadow_r, shadow_g, shadow_b, shadow_a)
		cursor_y += step_y

	# Passe B: tinta principal
	cursor_y = start_y
	for i: int in range(norm.length()):
		var ch: String = norm.substr(i, 1)
		var glyph_rows: Array = ProceduralPageComposer.GLYPH_5X7.get(ch, ProceduralPageComposer.GLYPH_5X7["."]) as Array
		if ch != " ":
			for gy: int in range(glyph_h):
				var row_bits: int = int(glyph_rows[gy])
				if row_bits == 0:
					continue
				var tx: int = base_x + (glyph_h - 1 - gy)
				for gx: int in range(glyph_w):
					if (row_bits & (1 << (4 - gx))) == 0:
						continue
					var ty: int = cursor_y + gx
					_blend_pixel(bytes, tx, ty, text_r, text_g, text_b, text_a)
		cursor_y += step_y


static func _find_glyph_rid(ts: TextServer, rids: Array[RID], codepoint: int) -> Dictionary:
	for rid: RID in rids:
		var gidx: int = ts.font_get_glyph_index(rid, FONT_SIZE, codepoint, 0)
		if gidx != 0:
			return {"rid": rid, "gidx": gidx}
	var fallback_rid: RID = rids[0]
	return {
		"rid": fallback_rid,
		"gidx": ts.font_get_glyph_index(fallback_rid, FONT_SIZE, codepoint, 0),
	}


static func _measure_font_text_width(ts: TextServer, rids: Array[RID], text: String) -> int:
	var n: int = text.length()
	if n == 0:
		return 0
	var width_px: int = 0
	for i: int in range(n):
		var resolved: Dictionary = _find_glyph_rid(ts, rids, text.unicode_at(i))
		var rid: RID = resolved["rid"] as RID
		var gidx: int = int(resolved["gidx"])
		width_px += roundi(ts.font_get_glyph_advance(rid, FONT_SIZE, gidx).x)
		if i < n - 1:
			width_px += LETTER_TRACKING
	return width_px


static func _truncate_title_for_font(
	ts: TextServer,
	rids: Array[RID],
	title: String,
	ellipsis_str: String,
	max_width_px: int
) -> String:
	if _measure_font_text_width(ts, rids, title) <= max_width_px:
		return title
	var base: String = title
	while base.length() > 1:
		base = base.substr(0, base.length() - 1).strip_edges(false, true)
		if base.is_empty():
			break
		var candidate: String = base + ellipsis_str
		if _measure_font_text_width(ts, rids, candidate) <= max_width_px:
			return candidate
	return ellipsis_str if _measure_font_text_width(ts, rids, ellipsis_str) <= max_width_px else title.substr(0, 1)


static func _sample_glyph_alpha(
	tdata: PackedByteArray,
	timg: Image,
	tw: int,
	tfmt: int,
	sx: int,
	sy: int
) -> int:
	var idx: int = sy * tw + sx
	if tfmt == Image.FORMAT_LA8:
		var off: int = idx * 2 + 1
		if off < tdata.size():
			return tdata[off]
	elif tfmt == Image.FORMAT_L8 or tfmt == Image.FORMAT_R8:
		if idx < tdata.size():
			return tdata[idx]
	elif tfmt == Image.FORMAT_RGBA8:
		var off_rgba: int = idx * 4 + 3
		if off_rgba < tdata.size():
			return tdata[off_rgba]
	return clampi(roundi(timg.get_pixel(sx, sy).a * 255.0), 0, 255)


static func _blend_pixel(
	bytes: PackedByteArray,
	x: int,
	y: int,
	src_r: int,
	src_g: int,
	src_b: int,
	src_a: int
) -> void:
	if src_a <= 0 or x < 0 or x >= TILE_WIDTH or y < 0 or y >= TILE_HEIGHT:
		return
	var off: int = (y * TILE_WIDTH + x) * 4
	var dst_a: int = bytes[off + 3]
	if dst_a == 0:
		bytes[off] = src_r
		bytes[off + 1] = src_g
		bytes[off + 2] = src_b
		bytes[off + 3] = src_a
		return
	var sa: float = float(src_a) / 255.0
	var da: float = float(dst_a) / 255.0
	var out_a: float = sa + da * (1.0 - sa)
	if out_a <= 0.0001:
		return
	var inv_out_a: float = 1.0 / out_a
	bytes[off] = clampi(roundi((float(src_r) * sa + float(bytes[off]) * da * (1.0 - sa)) * inv_out_a), 0, 255)
	bytes[off + 1] = clampi(roundi((float(src_g) * sa + float(bytes[off + 1]) * da * (1.0 - sa)) * inv_out_a), 0, 255)
	bytes[off + 2] = clampi(roundi((float(src_b) * sa + float(bytes[off + 2]) * da * (1.0 - sa)) * inv_out_a), 0, 255)
	bytes[off + 3] = clampi(roundi(out_a * 255.0), 0, 255)


static func _fill_rect(
	bytes: PackedByteArray,
	x0: int,
	y0: int,
	x1: int,
	y1: int,
	r: int,
	g: int,
	b: int,
	a: int
) -> void:
	var sx: int = maxi(x0, 0)
	var ex: int = mini(x1, TILE_WIDTH - 1)
	var sy: int = maxi(y0, 0)
	var ey: int = mini(y1, TILE_HEIGHT - 1)
	for y: int in range(sy, ey + 1):
		var row_off: int = y * TILE_WIDTH
		for x: int in range(sx, ex + 1):
			var off: int = (row_off + x) * 4
			bytes[off] = r
			bytes[off + 1] = g
			bytes[off + 2] = b
			bytes[off + 3] = a


static func _draw_hline(
	bytes: PackedByteArray,
	x0: int,
	x1: int,
	y: int,
	r: int,
	g: int,
	b: int,
	a: int
) -> void:
	if y < 0 or y >= TILE_HEIGHT:
		return
	var sx: int = maxi(x0, 0)
	var ex: int = mini(x1, TILE_WIDTH - 1)
	var row_off: int = y * TILE_WIDTH
	for x: int in range(sx, ex + 1):
		var off: int = (row_off + x) * 4
		bytes[off] = r
		bytes[off + 1] = g
		bytes[off + 2] = b
		bytes[off + 3] = a
