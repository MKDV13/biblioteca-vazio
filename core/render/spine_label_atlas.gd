class_name SpineLabelAtlas
extends RefCounted

const ATLAS_WIDTH: int = 1024
const ATLAS_HEIGHT: int = 1024
const GRID_COLS: int = 32
const GRID_ROWS: int = 8
const MAX_TILES: int = GRID_COLS * GRID_ROWS
const TILE_WIDTH: int = 32
const TILE_HEIGHT: int = 128

const BADGE_NONE: int = 0
const BADGE_HAS_PROGRESS: int = 1
const BADGE_IS_FAVORITE: int = 2

const LABEL_TOP_Y: int = 18
const LABEL_BOTTOM_Y: int = 109
const LABEL_LEFT_X: int = 4
const LABEL_RIGHT_X: int = 27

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
		_atlas_texture = ImageTexture.create_from_image(_atlas_image)
		_dirty = false
		_upload_count += 1
	elif _dirty:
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
	var norm_title: String = ProceduralPageComposer.normalize_text_for_bitmap(title.strip_edges())
	var sig: String = "%s|%s|%d" % [norm_title, resolved_style, badge_flags]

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

	var tile_img: Image = _render_tile(norm_title, resolved_style, badge_flags)
	var col: int = slot % GRID_COLS
	var row: int = slot / GRID_COLS
	var dst: Vector2i = Vector2i(col * TILE_WIDTH, row * TILE_HEIGHT)
	_atlas_image.blit_rect(tile_img, Rect2i(0, 0, TILE_WIDTH, TILE_HEIGHT), dst)
	_dirty = true
	return Vector2i(col, row)


func _render_tile(norm_title: String, resolved_style: String, badge_flags: int) -> Image:
	var bytes: PackedByteArray = PackedByteArray()
	bytes.resize(TILE_WIDTH * TILE_HEIGHT * 4)

	var is_leather: bool = resolved_style == ProceduralTextureBakery.COVER_STYLE_LEATHER
	var text_r: int = 235
	var text_g: int = 199
	var text_b: int = 107
	var text_a: int = 245

	if is_leather:
		# Gravação dourada sobre fundo transparente com filetes duplos no topo e base
		var gold_r: int = 224
		var gold_g: int = 186
		var gold_b: int = 96
		var gold_a: int = 230
		for line_y: int in [14, 17, 110, 113]:
			_draw_hline(bytes, 4, 27, line_y, gold_r, gold_g, gold_b, gold_a)
	else:
		# Etiqueta clássica marfim com filete fino interno
		_fill_rect(bytes, LABEL_LEFT_X, LABEL_TOP_Y, LABEL_RIGHT_X, LABEL_BOTTOM_Y, 238, 229, 206, 245)
		_draw_rect_outline(bytes, LABEL_LEFT_X + 1, LABEL_TOP_Y + 1, LABEL_RIGHT_X - 1, LABEL_BOTTOM_Y - 1, 96, 78, 56, 225)
		text_r = 36
		text_g = 26
		text_b = 18
		text_a = 245

	# Micro-indicadores no topo do tile
	if (badge_flags & BADGE_HAS_PROGRESS) != 0:
		_fill_rect(bytes, 6, 5, 14, 9, 232, 168, 58, 250)
	if (badge_flags & BADGE_IS_FAVORITE) != 0:
		_fill_rect(bytes, 18, 5, 25, 9, 214, 72, 68, 250)

	# Título vertical centralizado (rotacionado 90° lendo de cima para baixo)
	var display_title: String = norm_title
	if display_title.is_empty():
		display_title = "VOL"

	var inner_top: int = LABEL_TOP_Y + 5
	var inner_bot: int = LABEL_BOTTOM_Y - 5
	var avail_h: int = inner_bot - inner_top + 1
	var scale: int = 2 if display_title.length() <= 6 else 1
	var glyph_step_y: int = ProceduralPageComposer.GLYPH_STEP_X * scale
	var glyph_adv_h: int = ProceduralPageComposer.GLYPH_W * scale
	var max_chars: int = maxi(1, int(floor(float(avail_h + scale) / float(glyph_step_y))))

	if display_title.length() > max_chars:
		if max_chars <= 3:
			display_title = display_title.substr(0, max_chars)
		else:
			display_title = display_title.substr(0, max_chars - 1) + "."

	var total_text_h: int = maxi(0, (display_title.length() - 1) * glyph_step_y + glyph_adv_h)
	var start_y: int = inner_top + maxi(0, (avail_h - total_text_h) >> 1)
	var glyph_w_px: int = ProceduralPageComposer.GLYPH_H * scale
	var base_x: int = (TILE_WIDTH - glyph_w_px) >> 1

	var cursor_y: int = start_y
	for i: int in range(display_title.length()):
		var ch: String = display_title.substr(i, 1)
		var glyph_rows: Array = ProceduralPageComposer.GLYPH_5X7.get(ch, ProceduralPageComposer.GLYPH_5X7["."]) as Array
		if ch != " ":
			for gy: int in range(ProceduralPageComposer.GLYPH_H):
				var row_bits: int = int(glyph_rows[gy])
				if row_bits == 0:
					continue
				var px_off: int = base_x + (ProceduralPageComposer.GLYPH_H - 1 - gy) * scale
				for gx: int in range(ProceduralPageComposer.GLYPH_W):
					if (row_bits & (1 << (4 - gx))) == 0:
						continue
					var py_off: int = cursor_y + gx * scale
					for sy: int in range(scale):
						var py: int = py_off + sy
						if py < 0 or py >= TILE_HEIGHT:
							continue
						for sx: int in range(scale):
							var px: int = px_off + sx
							if px < 0 or px >= TILE_WIDTH:
								continue
							var off: int = (py * TILE_WIDTH + px) * 4
							bytes[off] = text_r
							bytes[off + 1] = text_g
							bytes[off + 2] = text_b
							bytes[off + 3] = text_a
		cursor_y += glyph_step_y

	return Image.create_from_data(TILE_WIDTH, TILE_HEIGHT, false, Image.FORMAT_RGBA8, bytes)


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


static func _draw_vline(
	bytes: PackedByteArray,
	x: int,
	y0: int,
	y1: int,
	r: int,
	g: int,
	b: int,
	a: int
) -> void:
	if x < 0 or x >= TILE_WIDTH:
		return
	var sy: int = maxi(y0, 0)
	var ey: int = mini(y1, TILE_HEIGHT - 1)
	for y: int in range(sy, ey + 1):
		var off: int = (y * TILE_WIDTH + x) * 4
		bytes[off] = r
		bytes[off + 1] = g
		bytes[off + 2] = b
		bytes[off + 3] = a


static func _draw_rect_outline(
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
	_draw_hline(bytes, x0, x1, y0, r, g, b, a)
	_draw_hline(bytes, x0, x1, y1, r, g, b, a)
	_draw_vline(bytes, x0, y0 + 1, y1 - 1, r, g, b, a)
	_draw_vline(bytes, x1, y0 + 1, y1 - 1, r, g, b, a)
