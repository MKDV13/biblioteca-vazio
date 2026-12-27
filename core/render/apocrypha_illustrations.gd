class_name ApocryphaIllustrations
extends RefCounted

# Banco procedural de ilustracoes para os 16 livros apocrifos (18 figuras tematicas).
# 100% pura CPU, sem estado estatico mutavel e thread-safe para WorkerThreadPool.
# Todas as primitivas operam diretamente no buffer RGB8 (PackedByteArray, 3 canais).

const INK_DARK: Color = Color(0.12, 0.09, 0.06, 1.0)
const INK_SEPIA: Color = Color(0.18, 0.13, 0.09, 1.0)
const INK_GRAPHITE: Color = Color(0.28, 0.25, 0.22, 1.0)
const INK_RULE: Color = Color(0.40, 0.31, 0.22, 1.0)
const INK_RUBRIC: Color = Color(0.42, 0.13, 0.09, 1.0)
const INK_OCHRE: Color = Color(0.56, 0.38, 0.12, 1.0)
const PAPER_PUNCH: Color = Color(0.81, 0.75, 0.63, 1.0)

const ALL_ILLUSTRATION_IDS: Array[String] = [
	"ring_metric_caliper",
	"concentric_galleries",
	"phantom_spine_count",
	"menger_isometric",
	"recursive_index_card",
	"lamp_extinction_curve",
	"vanishing_corridor",
	"folded_loose_sheet",
	"double_wireframe_overlap",
	"ochre_sun_watcher",
	"window_half_face",
	"stitched_perimeter_map",
	"compressed_room_waves",
	"barricaded_house_elevation",
	"transcription_counter_2010",
	"impossible_hardware_spec",
	"annex_desks_axes",
	"seat_lining_envelopes",
]

const LEGACY_ALIASES: Dictionary = {
	"menger_section": "menger_isometric",
	"concentric_rings": "concentric_galleries",
	"grid_mark": "ring_metric_caliper",
}


static func resolve_illustration_id(raw_id: String) -> String:
	var key: String = raw_id.strip_edges().to_lower()
	if key.is_empty():
		return ""
	if LEGACY_ALIASES.has(key):
		key = str(LEGACY_ALIASES[key])
	if ALL_ILLUSTRATION_IDS.has(key):
		return key
	return ""


static func get_caption_i18n_key(raw_id: String) -> String:
	var resolved: String = resolve_illustration_id(raw_id)
	if resolved.is_empty():
		return ""
	return "apocrypha.fig." + resolved


static func get_all_illustration_ids() -> Array[String]:
	var copy: Array[String] = []
	for item: String in ALL_ILLUSTRATION_IDS:
		copy.append(item)
	return copy


static func draw_illustration(
	bytes: PackedByteArray,
	width: int,
	height: int,
	raw_id: String,
	x0: int,
	y0: int,
	size_px: int
) -> bool:
	var resolved: String = resolve_illustration_id(raw_id)
	if resolved.is_empty() or width <= 0 or height <= 0 or size_px < 24:
		return false
	if bytes.size() < width * height * 3:
		return false

	match resolved:
		"ring_metric_caliper":
			_draw_ring_metric_caliper(bytes, width, height, x0, y0, size_px)
		"concentric_galleries":
			_draw_concentric_galleries(bytes, width, height, x0, y0, size_px)
		"phantom_spine_count":
			_draw_phantom_spine_count(bytes, width, height, x0, y0, size_px)
		"menger_isometric":
			_draw_menger_isometric(bytes, width, height, x0, y0, size_px)
		"recursive_index_card":
			_draw_recursive_index_card(bytes, width, height, x0, y0, size_px)
		"lamp_extinction_curve":
			_draw_lamp_extinction_curve(bytes, width, height, x0, y0, size_px)
		"vanishing_corridor":
			_draw_vanishing_corridor(bytes, width, height, x0, y0, size_px)
		"folded_loose_sheet":
			_draw_folded_loose_sheet(bytes, width, height, x0, y0, size_px)
		"double_wireframe_overlap":
			_draw_double_wireframe_overlap(bytes, width, height, x0, y0, size_px)
		"ochre_sun_watcher":
			_draw_ochre_sun_watcher(bytes, width, height, x0, y0, size_px)
		"window_half_face":
			_draw_window_half_face(bytes, width, height, x0, y0, size_px)
		"stitched_perimeter_map":
			_draw_stitched_perimeter_map(bytes, width, height, x0, y0, size_px)
		"compressed_room_waves":
			_draw_compressed_room_waves(bytes, width, height, x0, y0, size_px)
		"barricaded_house_elevation":
			_draw_barricaded_house_elevation(bytes, width, height, x0, y0, size_px)
		"transcription_counter_2010":
			_draw_transcription_counter_2010(bytes, width, height, x0, y0, size_px)
		"impossible_hardware_spec":
			_draw_impossible_hardware_spec(bytes, width, height, x0, y0, size_px)
		"annex_desks_axes":
			_draw_annex_desks_axes(bytes, width, height, x0, y0, size_px)
		"seat_lining_envelopes":
			_draw_seat_lining_envelopes(bytes, width, height, x0, y0, size_px)
		_:
			return false
	return true


# ==============================================================================
# Primitivas vetoriais, hachura e stippling (RGB8, deterministicas)
# ==============================================================================

static func _hash_int(x: int, y: int, seed_val: int) -> int:
	var h: int = (x * 374761393) ^ (y * 668265263) ^ (seed_val * 2246822519)
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	return h ^ (h >> 16)


static func _blend_pixel(
	bytes: PackedByteArray,
	width: int,
	height: int,
	x: int,
	y: int,
	ir: float,
	ig: float,
	ib: float,
	alpha: float
) -> void:
	if x < 0 or x >= width or y < 0 or y >= height or alpha <= 0.001:
		return
	var h: int = ((x * 73856093) ^ (y * 19349663)) & 31
	var eff_a: float = clampf(alpha * (0.91 + float(h) * (0.09 / 31.0)), 0.0, 1.0)
	var inv_a: float = 1.0 - eff_a
	var off: int = (y * width + x) * 3
	bytes[off] = clampi(int(round(float(bytes[off]) * inv_a + ir * eff_a)), 0, 255)
	bytes[off + 1] = clampi(int(round(float(bytes[off + 1]) * inv_a + ig * eff_a)), 0, 255)
	bytes[off + 2] = clampi(int(round(float(bytes[off + 2]) * inv_a + ib * eff_a)), 0, 255)


static func draw_line_aa(
	bytes: PackedByteArray,
	width: int,
	height: int,
	x0: float,
	y0: float,
	x1: float,
	y1: float,
	col: Color,
	alpha: float = 0.85,
	thickness: float = 1.0
) -> void:
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	var eff_thick: float = maxf(thickness, 0.5)

	if eff_thick > 1.25:
		var half_t: float = eff_thick * 0.5
		var dx: float = x1 - x0
		var dy: float = y1 - y0
		var len_sq: float = dx * dx + dy * dy
		var min_x: int = maxi(0, int(floor(minf(x0, x1) - half_t - 1.0)))
		var max_x: int = mini(width - 1, int(ceil(maxf(x0, x1) + half_t + 1.0)))
		var min_y: int = maxi(0, int(floor(minf(y0, y1) - half_t - 1.0)))
		var max_y: int = mini(height - 1, int(ceil(maxf(y0, y1) + half_t + 1.0)))
		for py: int in range(min_y, max_y + 1):
			for px: int in range(min_x, max_x + 1):
				var t: float = 0.0
				if len_sq > 0.0001:
					t = clampf(((float(px) - x0) * dx + (float(py) - y0) * dy) / len_sq, 0.0, 1.0)
				var cx: float = x0 + t * dx
				var cy: float = y0 + t * dy
				var dist: float = sqrt((float(px) - cx) * (float(px) - cx) + (float(py) - cy) * (float(py) - cy))
				var cov: float = clampf(half_t + 0.5 - dist, 0.0, 1.0)
				if cov > 0.01:
					_blend_pixel(bytes, width, height, px, py, ir, ig, ib, alpha * cov)
		return

	# Xiaolin Wu anti-aliased line
	var steep: bool = absf(y1 - y0) > absf(x1 - x0)
	var ax0: float = x0
	var ay0: float = y0
	var ax1: float = x1
	var ay1: float = y1
	if steep:
		var tmp0: float = ax0
		ax0 = ay0
		ay0 = tmp0
		var tmp1: float = ax1
		ax1 = ay1
		ay1 = tmp1
	if ax0 > ax1:
		var tx: float = ax0
		ax0 = ax1
		ax1 = tx
		var ty: float = ay0
		ay0 = ay1
		ay1 = ty

	var ddx: float = ax1 - ax0
	var ddy: float = ay1 - ay0
	var gradient: float = 1.0 if absf(ddx) < 0.0001 else (ddy / ddx)

	var xend: float = round(ax0)
	var yend: float = ay0 + gradient * (xend - ax0)
	var xgap: float = 1.0 - (ax0 + 0.5 - floor(ax0 + 0.5))
	var xpxl1: int = int(xend)
	var ypxl1: int = int(floor(yend))
	var frac1: float = yend - floor(yend)
	if steep:
		_blend_pixel(bytes, width, height, ypxl1, xpxl1, ir, ig, ib, alpha * (1.0 - frac1) * xgap)
		_blend_pixel(bytes, width, height, ypxl1 + 1, xpxl1, ir, ig, ib, alpha * frac1 * xgap)
	else:
		_blend_pixel(bytes, width, height, xpxl1, ypxl1, ir, ig, ib, alpha * (1.0 - frac1) * xgap)
		_blend_pixel(bytes, width, height, xpxl1, ypxl1 + 1, ir, ig, ib, alpha * frac1 * xgap)
	var intery: float = yend + gradient

	xend = round(ax1)
	yend = ay1 + gradient * (xend - ax1)
	xgap = ax1 + 0.5 - floor(ax1 + 0.5)
	var xpxl2: int = int(xend)
	var ypxl2: int = int(floor(yend))
	var frac2: float = yend - floor(yend)
	if steep:
		_blend_pixel(bytes, width, height, ypxl2, xpxl2, ir, ig, ib, alpha * (1.0 - frac2) * xgap)
		_blend_pixel(bytes, width, height, ypxl2 + 1, xpxl2, ir, ig, ib, alpha * frac2 * xgap)
	else:
		_blend_pixel(bytes, width, height, xpxl2, ypxl2, ir, ig, ib, alpha * (1.0 - frac2) * xgap)
		_blend_pixel(bytes, width, height, xpxl2, ypxl2 + 1, ir, ig, ib, alpha * frac2 * xgap)

	if steep:
		for x: int in range(xpxl1 + 1, xpxl2):
			var iy: int = int(floor(intery))
			var f: float = intery - float(iy)
			_blend_pixel(bytes, width, height, iy, x, ir, ig, ib, alpha * (1.0 - f))
			_blend_pixel(bytes, width, height, iy + 1, x, ir, ig, ib, alpha * f)
			intery += gradient
	else:
		for x: int in range(xpxl1 + 1, xpxl2):
			var iy: int = int(floor(intery))
			var f: float = intery - float(iy)
			_blend_pixel(bytes, width, height, x, iy, ir, ig, ib, alpha * (1.0 - f))
			_blend_pixel(bytes, width, height, x, iy + 1, ir, ig, ib, alpha * f)
			intery += gradient


static func draw_dashed_line(
	bytes: PackedByteArray,
	width: int,
	height: int,
	x0: float,
	y0: float,
	x1: float,
	y1: float,
	col: Color,
	alpha: float = 0.78,
	dash_len: float = 5.0,
	gap_len: float = 3.0
) -> void:
	var dx: float = x1 - x0
	var dy: float = y1 - y0
	var total_len: float = sqrt(dx * dx + dy * dy)
	if total_len < 0.5:
		return
	var safe_dash: float = maxf(dash_len, 1.0)
	var safe_gap: float = maxf(gap_len, 1.0)
	var ux: float = dx / total_len
	var uy: float = dy / total_len
	var dist: float = 0.0
	while dist < total_len:
		var seg_end: float = minf(dist + safe_dash, total_len)
		draw_line_aa(
			bytes,
			width,
			height,
			x0 + ux * dist,
			y0 + uy * dist,
			x0 + ux * seg_end,
			y0 + uy * seg_end,
			col,
			alpha,
			1.0
		)
		dist += safe_dash + safe_gap


static func draw_rect_hatch(
	bytes: PackedByteArray,
	width: int,
	height: int,
	x0: int,
	y0: int,
	x1: int,
	y1: int,
	col: Color,
	alpha: float = 0.55,
	spacing: int = 5,
	angle_mode: int = 0
) -> void:
	var sx: int = maxi(mini(x0, x1), 0)
	var ex: int = mini(maxi(x0, x1), width - 1)
	var sy: int = maxi(mini(y0, y1), 0)
	var ey: int = mini(maxi(y0, y1), height - 1)
	if sx > ex or sy > ey:
		return
	var step: int = maxi(spacing, 2)
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	for y: int in range(sy, ey + 1):
		for x: int in range(sx, ex + 1):
			var hit: bool = false
			if angle_mode == 0:
				hit = ((x + y) % step) == 0
			elif angle_mode == 1:
				hit = (posmod(x - y, step)) == 0
			elif angle_mode == 2:
				hit = (((x + y) % step) == 0) or (posmod(x - y, step) == 0)
			elif angle_mode == 3:
				hit = (posmod(y, step)) == 0
			elif angle_mode == 4:
				hit = (posmod(x, step)) == 0
			if hit:
				_blend_pixel(bytes, width, height, x, y, ir, ig, ib, alpha)


static func draw_circle_stipple(
	bytes: PackedByteArray,
	width: int,
	height: int,
	cx: float,
	cy: float,
	radius: float,
	col: Color,
	alpha: float = 0.70,
	density: float = 0.35,
	radial_falloff: bool = true,
	seed: int = 101
) -> void:
	var safe_r: float = maxf(radius, 1.0)
	var r_sq: float = safe_r * safe_r
	var min_x: int = maxi(0, int(floor(cx - safe_r)))
	var max_x: int = mini(width - 1, int(ceil(cx + safe_r)))
	var min_y: int = maxi(0, int(floor(cy - safe_r)))
	var max_y: int = mini(height - 1, int(ceil(cy + safe_r)))
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	var base_d: float = clampf(density, 0.01, 1.0)
	for y: int in range(min_y, max_y + 1):
		var dy: float = float(y) - cy
		for x: int in range(min_x, max_x + 1):
			var dx: float = float(x) - cx
			var d_sq: float = dx * dx + dy * dy
			if d_sq > r_sq:
				continue
			var prob: float = base_d
			if radial_falloff:
				var norm_d: float = sqrt(d_sq) / safe_r
				prob = base_d * clampf(1.0 - norm_d * 0.85, 0.08, 1.0)
			var rv: float = float(_hash_int(x, y, seed) & 1023) / 1024.0
			if rv < prob:
				_blend_pixel(bytes, width, height, x, y, ir, ig, ib, alpha)


static func draw_poly_filled(
	bytes: PackedByteArray,
	width: int,
	height: int,
	points: PackedVector2Array,
	col: Color,
	alpha: float = 0.88
) -> void:
	var n: int = points.size()
	if n < 3 or width <= 0 or height <= 0:
		return
	var min_y_f: float = points[0].y
	var max_y_f: float = points[0].y
	for i: int in range(1, n):
		min_y_f = minf(min_y_f, points[i].y)
		max_y_f = maxf(max_y_f, points[i].y)
	var sy: int = maxi(0, int(floor(min_y_f)))
	var ey: int = mini(height - 1, int(ceil(max_y_f)))
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0

	var nodes: Array[float] = []
	for y: int in range(sy, ey + 1):
		nodes.clear()
		var scan_y: float = float(y) + 0.5
		var j: int = n - 1
		for i: int in range(n):
			var pi: Vector2 = points[i]
			var pj: Vector2 = points[j]
			if (pi.y < scan_y and pj.y >= scan_y) or (pj.y < scan_y and pi.y >= scan_y):
				var denom: float = pj.y - pi.y
				if absf(denom) > 0.0001:
					nodes.append(pi.x + (scan_y - pi.y) / denom * (pj.x - pi.x))
			j = i
		nodes.sort()
		var idx: int = 0
		while idx + 1 < nodes.size():
			var x_start: int = maxi(0, int(ceil(nodes[idx] - 0.5)))
			var x_end: int = mini(width - 1, int(floor(nodes[idx + 1] + 0.5)))
			for x: int in range(x_start, x_end + 1):
				_blend_pixel(bytes, width, height, x, y, ir, ig, ib, alpha)
			idx += 2


static func draw_stamp_frame(
	bytes: PackedByteArray,
	width: int,
	height: int,
	x0: int,
	y0: int,
	x1: int,
	y1: int,
	col: Color,
	alpha: float = 0.72,
	corner_ticks: bool = true
) -> void:
	_draw_rect_outline(bytes, width, height, x0, y0, x1, y1, col, alpha)
	if corner_ticks:
		var t: int = 5
		_draw_hline(bytes, width, height, x0 - t, x0 + 2, y0, col, alpha * 0.9)
		_draw_vline(bytes, width, height, x0, y0 - t, y0 + 2, col, alpha * 0.9)
		_draw_hline(bytes, width, height, x1 - 2, x1 + t, y0, col, alpha * 0.9)
		_draw_vline(bytes, width, height, x1, y0 - t, y0 + 2, col, alpha * 0.9)
		_draw_hline(bytes, width, height, x0 - t, x0 + 2, y1, col, alpha * 0.9)
		_draw_vline(bytes, width, height, x0, y1 - 2, y1 + t, col, alpha * 0.9)
		_draw_hline(bytes, width, height, x1 - 2, x1 + t, y1, col, alpha * 0.9)
		_draw_vline(bytes, width, height, x1, y1 - 2, y1 + t, col, alpha * 0.9)


# ==============================================================================
# Auxiliares internos
# ==============================================================================

static func _draw_hline(bytes: PackedByteArray, w: int, h: int, x0: int, x1: int, y: int, col: Color, alpha: float) -> void:
	if y < 0 or y >= h:
		return
	var sx: int = maxi(mini(x0, x1), 0)
	var ex: int = mini(maxi(x0, x1), w - 1)
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	for x: int in range(sx, ex + 1):
		_blend_pixel(bytes, w, h, x, y, ir, ig, ib, alpha)


static func _draw_vline(bytes: PackedByteArray, w: int, h: int, x: int, y0: int, y1: int, col: Color, alpha: float) -> void:
	if x < 0 or x >= w:
		return
	var sy: int = maxi(mini(y0, y1), 0)
	var ey: int = mini(maxi(y0, y1), h - 1)
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	for y: int in range(sy, ey + 1):
		_blend_pixel(bytes, w, h, x, y, ir, ig, ib, alpha)


static func _draw_rect_outline(bytes: PackedByteArray, w: int, h: int, x0: int, y0: int, x1: int, y1: int, col: Color, alpha: float) -> void:
	_draw_hline(bytes, w, h, x0, x1, y0, col, alpha)
	_draw_hline(bytes, w, h, x0, x1, y1, col, alpha)
	_draw_vline(bytes, w, h, x0, y0 + 1, y1 - 1, col, alpha)
	_draw_vline(bytes, w, h, x1, y0 + 1, y1 - 1, col, alpha)


static func _draw_filled_rect(bytes: PackedByteArray, w: int, h: int, x0: int, y0: int, x1: int, y1: int, col: Color, alpha: float) -> void:
	var sx: int = maxi(mini(x0, x1), 0)
	var ex: int = mini(maxi(x0, x1), w - 1)
	var sy: int = maxi(mini(y0, y1), 0)
	var ey: int = mini(maxi(y0, y1), h - 1)
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	for y: int in range(sy, ey + 1):
		for x: int in range(sx, ex + 1):
			_blend_pixel(bytes, w, h, x, y, ir, ig, ib, alpha)


static func _draw_circle_aa(bytes: PackedByteArray, w: int, h: int, cx: float, cy: float, radius: float, col: Color, alpha: float = 0.85, thickness: float = 1.0) -> void:
	var safe_r: float = maxf(radius, 1.0)
	var half_t: float = maxf(thickness, 0.7) * 0.5
	var min_x: int = maxi(0, int(floor(cx - safe_r - half_t - 1.0)))
	var max_x: int = mini(w - 1, int(ceil(cx + safe_r + half_t + 1.0)))
	var min_y: int = maxi(0, int(floor(cy - safe_r - half_t - 1.0)))
	var max_y: int = mini(h - 1, int(ceil(cy + safe_r + half_t + 1.0)))
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	for y: int in range(min_y, max_y + 1):
		var dy: float = float(y) - cy
		for x: int in range(min_x, max_x + 1):
			var dx: float = float(x) - cx
			var dist: float = absf(sqrt(dx * dx + dy * dy) - safe_r)
			var cov: float = clampf(half_t + 0.5 - dist, 0.0, 1.0)
			if cov > 0.01:
				_blend_pixel(bytes, w, h, x, y, ir, ig, ib, alpha * cov)


static func _draw_circle_filled(bytes: PackedByteArray, w: int, h: int, cx: float, cy: float, radius: float, col: Color, alpha: float = 0.88) -> void:
	var safe_r: float = maxf(radius, 0.8)
	var min_x: int = maxi(0, int(floor(cx - safe_r - 1.0)))
	var max_x: int = mini(w - 1, int(ceil(cx + safe_r + 1.0)))
	var min_y: int = maxi(0, int(floor(cy - safe_r - 1.0)))
	var max_y: int = mini(h - 1, int(ceil(cy + safe_r + 1.0)))
	var ir: float = col.r * 255.0
	var ig: float = col.g * 255.0
	var ib: float = col.b * 255.0
	for y: int in range(min_y, max_y + 1):
		var dy: float = float(y) - cy
		for x: int in range(min_x, max_x + 1):
			var dx: float = float(x) - cx
			var cov: float = clampf(safe_r + 0.5 - sqrt(dx * dx + dy * dy), 0.0, 1.0)
			if cov > 0.01:
				_blend_pixel(bytes, w, h, x, y, ir, ig, ib, alpha * cov)


static func _draw_arc_aa(
	bytes: PackedByteArray,
	w: int,
	h: int,
	cx: float,
	cy: float,
	radius: float,
	start_rad: float,
	end_rad: float,
	col: Color,
	alpha: float = 0.85,
	thickness: float = 1.0,
	steps: int = 20
) -> void:
	var n: int = maxi(steps, 4)
	var prev_x: float = cx + cos(start_rad) * radius
	var prev_y: float = cy + sin(start_rad) * radius
	for i: int in range(1, n + 1):
		var t: float = float(i) / float(n)
		var ang: float = lerpf(start_rad, end_rad, t)
		var nx: float = cx + cos(ang) * radius
		var ny: float = cy + sin(ang) * radius
		draw_line_aa(bytes, w, h, prev_x, prev_y, nx, ny, col, alpha, thickness)
		prev_x = nx
		prev_y = ny


static func _draw_poly_outline(bytes: PackedByteArray, w: int, h: int, points: PackedVector2Array, col: Color, alpha: float = 0.88, thickness: float = 1.0) -> void:
	var n: int = points.size()
	if n < 2:
		return
	for i: int in range(n):
		var a: Vector2 = points[i]
		var b: Vector2 = points[(i + 1) % n]
		draw_line_aa(bytes, w, h, a.x, a.y, b.x, b.y, col, alpha, thickness)


static func _draw_micro_text(bytes: PackedByteArray, w: int, h: int, text: String, x: int, y: int, col: Color, alpha: float = 0.90) -> void:
	BitmapTypography.draw_text_on_bytes(bytes, w, h, 3, text, x, y, col, 1, alpha, -1, false, 0.06)


static func _iso_quad(ox: float, oy: float, p0: Vector2, p1: Vector2, p2: Vector2, p3: Vector2) -> PackedVector2Array:
	return PackedVector2Array([
		Vector2(ox + p0.x, oy + p0.y),
		Vector2(ox + p1.x, oy + p1.y),
		Vector2(ox + p2.x, oy + p2.y),
		Vector2(ox + p3.x, oy + p3.y),
	])


# ==============================================================================
# 18 Ilustracoes Tematicas (mapeadas aos 16 livros apocrifos)
# ==============================================================================

# 1. apoc_ledger_01: anel graduado + compasso + segmento +1 tracejado
static func _draw_ring_metric_caliper(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)
	var cx: float = float(x0) + float(s) * 0.48
	var cy: float = float(y0) + float(s) * 0.54
	var r_out: float = float(s) * 0.34
	var r_in: float = float(s) * 0.25

	draw_rect_hatch(b, w, h, x0 + 6, y0 + int(float(s) * 0.80), x1 - 6, y1 - 6, INK_RULE, 0.22, 6, 3)
	_draw_circle_aa(b, w, h, cx, cy, r_out, INK_DARK, 0.90, 1.4)
	_draw_circle_aa(b, w, h, cx, cy, r_in, INK_SEPIA, 0.82, 1.0)
	_draw_circle_aa(b, w, h, cx, cy, r_in * 0.35, INK_RULE, 0.55, 1.0)

	# 24 graduacoes radiais
	for i: int in range(24):
		var ang: float = float(i) * (TAU / 24.0)
		var tick_in: float = r_in if (i % 3 == 0) else (r_out - 4.0)
		draw_line_aa(
			b, w, h,
			cx + cos(ang) * tick_in, cy + sin(ang) * tick_in,
			cx + cos(ang) * r_out, cy + sin(ang) * r_out,
			INK_DARK if (i % 3 == 0) else INK_GRAPHITE,
			0.82,
			1.2 if (i % 6 == 0) else 0.9
		)

	# Segmento +1 tracejado em rubrica (desvio do perimetro)
	_draw_arc_aa(b, w, h, cx, cy, r_out + 6.0, -0.75, -0.10, INK_RUBRIC, 0.92, 1.3, 12)
	draw_dashed_line(b, w, h, cx, cy, cx + cos(-0.42) * (r_out + 8.0), cy + sin(-0.42) * (r_out + 8.0), INK_RUBRIC, 0.88, 4.0, 2.5)
	_draw_micro_text(b, w, h, "+1", int(cx + r_out * 0.72), int(cy - r_out * 0.78), INK_RUBRIC, 0.95)

	# Compasso / calibre articulado sobreposto
	var hinge_x: float = cx - float(s) * 0.14
	var hinge_y: float = float(y0) + float(s) * 0.16
	var leg_l_x: float = cx - r_out * 0.78
	var leg_l_y: float = cy + r_out * 0.30
	var leg_r_x: float = cx + r_out * 0.42
	var leg_r_y: float = cy + r_out * 0.62
	draw_line_aa(b, w, h, hinge_x, hinge_y, leg_l_x, leg_l_y, INK_DARK, 0.94, 2.0)
	draw_line_aa(b, w, h, hinge_x, hinge_y, leg_r_x, leg_r_y, INK_DARK, 0.94, 2.0)
	draw_line_aa(b, w, h, hinge_x, hinge_y - 6.0, hinge_x, hinge_y, INK_DARK, 0.92, 2.2)
	_draw_circle_filled(b, w, h, hinge_x, hinge_y, 3.2, INK_DARK, 0.96)
	_draw_circle_filled(b, w, h, hinge_x, hinge_y, 1.2, PAPER_PUNCH, 0.90)
	_draw_arc_aa(b, w, h, hinge_x, hinge_y, float(s) * 0.22, 1.05, 1.88, INK_GRAPHITE, 0.80, 1.0, 12)


# 2. apoc_ledger_02: planta + corte de aneis de Taygeta com poco hachurado
static func _draw_concentric_galleries(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.58)
	var cx: float = float(x0) + float(s) * 0.50
	var plan_cy: float = float(y0) + float(s) * 0.34
	var radii: Array[float] = [0.28, 0.21, 0.14, 0.075]
	for i: int in range(radii.size()):
		_draw_circle_aa(b, w, h, cx, plan_cy, float(s) * radii[i], INK_DARK, 0.92 - float(i) * 0.06, 1.3 if i == 0 else 1.0)

	# Poco central hachurado/escuro
	_draw_circle_filled(b, w, h, cx, plan_cy, float(s) * 0.07, INK_DARK, 0.92)
	for i: int in range(8):
		var ang: float = float(i) * (TAU / 8.0)
		draw_line_aa(
			b, w, h,
			cx + cos(ang) * float(s) * 0.075, plan_cy + sin(ang) * float(s) * 0.075,
			cx + cos(ang) * float(s) * 0.28, plan_cy + sin(ang) * float(s) * 0.28,
			INK_SEPIA,
			0.68,
			1.0
		)

	# Linha divisoria de corte
	var div_y: int = y0 + int(float(s) * 0.65)
	draw_dashed_line(b, w, h, x0 + 6, div_y, x1 - 6, div_y, INK_RULE, 0.65, 4.0, 3.0)

	# Corte vertical das galerias superiores com fosso hachurado
	var sec_top: int = div_y + 5
	var sec_bot: int = y1 - 8
	var well_half: int = maxi(8, int(float(s) * 0.10))
	var icx: int = int(cx)
	_draw_filled_rect(b, w, h, icx - well_half, sec_top, icx + well_half, sec_bot, INK_DARK, 0.85)
	draw_rect_hatch(b, w, h, icx - well_half, sec_top, icx + well_half, sec_bot, PAPER_PUNCH, 0.40, 4, 2)

	var tier_count: int = 3
	var tier_h: int = maxi(6, int(float(sec_bot - sec_top) / float(tier_count)))
	for t: int in range(tier_count):
		var ty: int = sec_top + t * tier_h
		var inset: int = 10 + t * 8
		_draw_filled_rect(b, w, h, x0 + inset, ty, icx - well_half - 2, ty + 4, INK_SEPIA, 0.88)
		_draw_filled_rect(b, w, h, icx + well_half + 2, ty, x1 - inset, ty + 4, INK_SEPIA, 0.88)
		draw_rect_hatch(b, w, h, x0 + inset, ty + 5, icx - well_half - 2, ty + tier_h - 1, INK_GRAPHITE, 0.45, 4, 4)
		draw_rect_hatch(b, w, h, icx + well_half + 2, ty + 5, x1 - inset, ty + tier_h - 1, INK_GRAPHITE, 0.45, 4, 4)
	_draw_hline(b, w, h, x0 + 8, x1 - 8, sec_bot, INK_DARK, 0.90)


# 3. apoc_ledger_03: fileira de lombadas numeradas com volume +1 tracejado/deslocado
static func _draw_phantom_spine_count(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	var shelf_y: int = y0 + int(float(s) * 0.78)
	_draw_filled_rect(b, w, h, x0 + 8, shelf_y, x1 - 8, shelf_y + 7, INK_DARK, 0.90)
	draw_rect_hatch(b, w, h, x0 + 8, shelf_y + 8, x1 - 8, y1 - 7, INK_RULE, 0.35, 4, 0)

	var heights: Array[float] = [0.46, 0.52, 0.44, 0.54, 0.48, 0.50, 0.45]
	var widths: Array[int] = [11, 12, 10, 13, 11, 12, 11]
	var bx: int = x0 + 13
	for i: int in range(heights.size()):
		var bw: int = widths[i]
		var bh: int = int(float(s) * heights[i])
		var by0: int = shelf_y - bh
		var shade_col: Color = INK_DARK if (i % 2 == 0) else INK_SEPIA
		_draw_filled_rect(b, w, h, bx, by0, bx + bw - 1, shelf_y - 1, shade_col, 0.86)
		_draw_rect_outline(b, w, h, bx, by0, bx + bw - 1, shelf_y - 1, INK_DARK, 0.94)
		# Nervuras da lombada
		_draw_hline(b, w, h, bx + 1, bx + bw - 2, by0 + 8, PAPER_PUNCH, 0.60)
		_draw_hline(b, w, h, bx + 1, bx + bw - 2, shelf_y - 10, PAPER_PUNCH, 0.60)
		if i < 6:
			_draw_micro_text(b, w, h, str(i + 1), bx + 3, by0 + 14, PAPER_PUNCH, 0.88)
		else:
			_draw_micro_text(b, w, h, "7", bx + 3, by0 + 14, PAPER_PUNCH, 0.88)
		bx += bw + 2

	# Volume fantasma +1 deslocado e tracejado
	var px0: float = float(bx + 3)
	var pw: float = 12.0
	var ph: float = float(s) * 0.50
	var py0: float = float(shelf_y) - ph - 12.0
	draw_dashed_line(b, w, h, px0, py0, px0 + pw, py0, INK_RUBRIC, 0.92, 4.0, 2.5)
	draw_dashed_line(b, w, h, px0 + pw, py0, px0 + pw, py0 + ph, INK_RUBRIC, 0.92, 4.0, 2.5)
	draw_dashed_line(b, w, h, px0 + pw, py0 + ph, px0, py0 + ph, INK_RUBRIC, 0.92, 4.0, 2.5)
	draw_dashed_line(b, w, h, px0, py0 + ph, px0, py0, INK_RUBRIC, 0.92, 4.0, 2.5)
	draw_rect_hatch(b, w, h, int(px0 + 2.0), int(py0 + 2.0), int(px0 + pw - 2.0), int(py0 + ph - 2.0), INK_RUBRIC, 0.25, 4, 0)
	_draw_micro_text(b, w, h, "+1", int(px0 - 1.0), int(py0 - 12.0), INK_RUBRIC, 0.96)
	draw_line_aa(b, w, h, px0 + pw * 0.5, py0 + ph + 2.0, px0 + pw * 0.5, float(shelf_y - 2), INK_RUBRIC, 0.78, 1.0)


# 4. apoc_curio_menger: cubo de Menger isometrico hachurado + inset de secao
static func _draw_menger_isometric(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.58)

	var cx: float = float(x0) + float(s) * 0.44
	var cy: float = float(y0) + float(s) * 0.48
	var edge: float = float(s) * 0.34
	var dx: float = edge * 0.866
	var dy: float = edge * 0.50

	var p_center: Vector2 = Vector2(cx, cy)
	var p_top: Vector2 = Vector2(cx, cy - edge)
	var p_tr: Vector2 = Vector2(cx + dx, cy - dy)
	var p_tl: Vector2 = Vector2(cx - dx, cy - dy)
	var p_br: Vector2 = Vector2(cx + dx, cy + dy)
	var p_bl: Vector2 = Vector2(cx - dx, cy + dy)
	var p_bot: Vector2 = Vector2(cx, cy + edge)

	# 3 faces principais solidas (garante alta densidade de tinta para auditoria luma)
	var face_top: PackedVector2Array = PackedVector2Array([p_top, p_tr, p_center, p_tl])
	var face_left: PackedVector2Array = PackedVector2Array([p_tl, p_center, p_bot, p_bl])
	var face_right: PackedVector2Array = PackedVector2Array([p_center, p_tr, p_br, p_bot])

	draw_poly_filled(b, w, h, face_top, INK_SEPIA, 0.82)
	draw_poly_filled(b, w, h, face_left, INK_DARK, 0.90)
	draw_poly_filled(b, w, h, face_right, INK_DARK, 0.96)

	# Perfura buracos recursivos nivel 2 em cada face isometrica
	_punch_iso_menger_face(b, w, h, p_top, p_tr - p_top, p_tl - p_top, 2)
	_punch_iso_menger_face(b, w, h, p_tl, p_center - p_tl, p_bl - p_tl, 2)
	_punch_iso_menger_face(b, w, h, p_center, p_tr - p_center, p_bot - p_center, 2)

	# Arestas e hachura externa de apoio
	_draw_poly_outline(b, w, h, face_top, INK_DARK, 0.95, 1.2)
	_draw_poly_outline(b, w, h, face_left, INK_DARK, 0.95, 1.2)
	_draw_poly_outline(b, w, h, face_right, INK_DARK, 0.95, 1.2)
	draw_rect_hatch(b, w, h, x0 + 6, y1 - 14, x0 + int(float(s) * 0.62), y1 - 5, INK_RULE, 0.30, 4, 0)

	# Inset de secao transversal ortogonal nivel 3 (canto inferior direito)
	var inset_size: int = 36
	var ix0: int = x1 - inset_size - 4
	var iy0: int = y1 - inset_size - 4
	_draw_filled_rect(b, w, h, ix0 - 2, iy0 - 2, ix0 + inset_size + 1, iy0 + inset_size + 1, PAPER_PUNCH, 0.96)
	_draw_filled_rect(b, w, h, ix0, iy0, ix0 + inset_size - 1, iy0 + inset_size - 1, INK_DARK, 0.95)
	_punch_ortho_menger(b, w, h, ix0, iy0, inset_size, 2)
	_draw_rect_outline(b, w, h, ix0 - 2, iy0 - 2, ix0 + inset_size + 1, iy0 + inset_size + 1, INK_RULE, 0.85)


static func _punch_iso_menger_face(
	b: PackedByteArray,
	w: int,
	h: int,
	origin: Vector2,
	u_vec: Vector2,
	v_vec: Vector2,
	depth: int
) -> void:
	if depth <= 0:
		return
	var u3: Vector2 = u_vec / 3.0
	var v3: Vector2 = v_vec / 3.0
	var ho: Vector2 = origin + u3 + v3
	var hole: PackedVector2Array = PackedVector2Array([
		ho,
		ho + u3,
		ho + u3 + v3,
		ho + v3,
	])
	draw_poly_filled(b, w, h, hole, PAPER_PUNCH, 0.96)
	_draw_poly_outline(b, w, h, hole, INK_DARK, 0.60, 0.8)
	if depth == 1:
		return
	for gy: int in range(3):
		for gx: int in range(3):
			if gx == 1 and gy == 1:
				continue
			_punch_iso_menger_face(b, w, h, origin + u3 * float(gx) + v3 * float(gy), u3, v3, depth - 1)


static func _punch_ortho_menger(b: PackedByteArray, w: int, h: int, x: int, y: int, sz: int, depth: int) -> void:
	if depth <= 0 or sz < 3:
		return
	var third: int = int(sz / 3)
	if third <= 0:
		return
	_draw_filled_rect(b, w, h, x + third, y + third, x + third * 2 - 1, y + third * 2 - 1, PAPER_PUNCH, 0.96)
	if depth == 1:
		return
	for gy: int in range(3):
		for gx: int in range(3):
			if gx == 1 and gy == 1:
				continue
			_punch_ortho_menger(b, w, h, x + gx * third, y + gy * third, third, depth - 1)


# 5. apoc_curio_borges: ficha catalografica com moldura recursiva Droste e celula Ø
static func _draw_recursive_index_card(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	var cx0: int = x0 + 8
	var cy0: int = y0 + 14
	var cx1: int = x1 - 8
	var cy1: int = y1 - 12
	_draw_filled_rect(b, w, h, cx0 + 3, cy0 + 3, cx1 + 3, cy1 + 3, INK_GRAPHITE, 0.25)
	_draw_filled_rect(b, w, h, cx0, cy0, cx1, cy1, PAPER_PUNCH, 0.90)
	_draw_rect_outline(b, w, h, cx0, cy0, cx1, cy1, INK_DARK, 0.92)

	# Cabecalho pautado da ficha
	var hdr_y: int = cy0 + 16
	_draw_hline(b, w, h, cx0 + 3, cx1 - 3, hdr_y, INK_RUBRIC, 0.85)
	_draw_hline(b, w, h, cx0 + 3, cx1 - 3, hdr_y + 2, INK_RUBRIC, 0.45)
	for ry: int in range(hdr_y + 12, cy1 - 16, 11):
		_draw_hline(b, w, h, cx0 + 5, cx1 - 5, ry, INK_RULE, 0.35)

	# Molduras recursivas Droste
	var rx0: int = cx0 + 12
	var ry0: int = hdr_y + 8
	var rx1: int = cx1 - 12
	var ry1: int = cy1 - 22
	for depth: int in range(4):
		_draw_rect_outline(b, w, h, rx0, ry0, rx1, ry1, INK_DARK, 0.92 - float(depth) * 0.14)
		_draw_hline(b, w, h, rx0, rx1, ry0 + 6, INK_RULE, 0.65)
		rx0 += 9
		ry0 += 7
		rx1 -= 9
		ry1 -= 6

	# Celula central Ø em rubrica
	_draw_filled_rect(b, w, h, rx0 + 1, ry0 + 1, rx1 - 1, ry1 - 1, INK_RUBRIC, 0.82)
	var mid_x: int = (rx0 + rx1) >> 1
	var mid_y: int = (ry0 + ry1) >> 1
	_draw_micro_text(b, w, h, "Ø", mid_x - 2, mid_y - 4, PAPER_PUNCH, 0.98)

	# Furo padrao de ficha catalografica na base
	var hole_cx: float = float(cx0 + cx1) * 0.5
	var hole_cy: float = float(cy1 - 9)
	_draw_circle_filled(b, w, h, hole_cx, hole_cy, 4.5, INK_DARK, 0.82)
	_draw_circle_aa(b, w, h, hole_cx, hole_cy, 4.5, INK_RULE, 0.90, 1.0)


# 6. apoc_event_blackout: silhueta de abajur + cone em stippling + curva de extincao
static func _draw_lamp_extinction_curve(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	# Silhueta do abajur na metade esquerda
	var lcx: float = float(x0) + float(s) * 0.28
	var base_y: int = y0 + int(float(s) * 0.56)
	var shade_y: int = y0 + int(float(s) * 0.22)
	var shade_poly: PackedVector2Array = PackedVector2Array([
		Vector2(lcx - 12.0, float(shade_y)),
		Vector2(lcx + 12.0, float(shade_y)),
		Vector2(lcx + 21.0, float(shade_y + 18)),
		Vector2(lcx - 21.0, float(shade_y + 18)),
	])
	# Cone luminoso em stippling
	draw_circle_stipple(b, w, h, lcx, float(shade_y + 34), 26.0, INK_OCHRE, 0.72, 0.34, true, 601)
	draw_poly_filled(b, w, h, shade_poly, INK_DARK, 0.92)
	_draw_filled_rect(b, w, h, int(lcx) - 2, shade_y + 18, int(lcx) + 2, base_y - 4, INK_DARK, 0.92)
	_draw_filled_rect(b, w, h, int(lcx) - 13, base_y - 4, int(lcx) + 13, base_y, INK_DARK, 0.94)

	# Eixos do grafico de queda do filamento
	var gx0: float = float(x0) + float(s) * 0.14
	var gx1: float = float(x1 - 10)
	var gy_top: float = float(y0) + float(s) * 0.62
	var gy_bot: float = float(y1 - 12)
	draw_rect_hatch(b, w, h, int(gx0), int(gy_top), int(gx1), int(gy_bot), INK_RULE, 0.16, 6, 3)
	draw_line_aa(b, w, h, gx0, gy_bot, gx1, gy_bot, INK_DARK, 0.90, 1.2)
	draw_line_aa(b, w, h, gx0, gy_top, gx0, gy_bot, INK_DARK, 0.90, 1.2)

	# Curva exponencial de extincao
	var steps: int = 24
	var px: float = gx0
	var py: float = gy_top + 3.0
	for i: int in range(1, steps + 1):
		var t: float = float(i) / float(steps)
		var nx: float = lerpf(gx0, gx1 - 2.0, t)
		var val: float = exp(-t * 4.2) if t < 0.72 else 0.0
		var ny: float = lerpf(gy_bot, gy_top + 3.0, val)
		draw_line_aa(b, w, h, px, py, nx, ny, INK_RUBRIC, 0.94, 1.6)
		px = nx
		py = ny

	# Linha de corte tracejada
	var cut_x: float = lerpf(gx0, gx1 - 2.0, 0.72)
	draw_dashed_line(b, w, h, cut_x, gy_top, cut_x, gy_bot, INK_GRAPHITE, 0.78, 3.0, 2.5)
	_draw_micro_text(b, w, h, "0", int(cut_x - 2.0), int(gy_top - 10.0), INK_RUBRIC, 0.92)


# 7. apoc_event_menger_gate: corredor infinito em 1 ponto de fuga com porticos e hachura
static func _draw_vanishing_corridor(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.58)

	# Hachura pesada nas paredes laterais, teto e piso
	draw_rect_hatch(b, w, h, x0 + 2, y0 + 2, x1 - 2, y1 - 2, INK_GRAPHITE, 0.42, 4, 2)

	var vx: float = float(x0) + float(s) * 0.50
	var vy: float = float(y0) + float(s) * 0.48
	# 4 linhas de fuga dos cantos
	draw_line_aa(b, w, h, float(x0), float(y0), vx, vy, INK_DARK, 0.88, 1.1)
	draw_line_aa(b, w, h, float(x1), float(y0), vx, vy, INK_DARK, 0.88, 1.1)
	draw_line_aa(b, w, h, float(x0), float(y1), vx, vy, INK_DARK, 0.88, 1.1)
	draw_line_aa(b, w, h, float(x1), float(y1), vx, vy, INK_DARK, 0.88, 1.1)

	# 6 porticos arquitetonicos aninhados convergindo ao infinito
	var scales: Array[float] = [0.88, 0.70, 0.53, 0.39, 0.27, 0.17]
	for i: int in range(scales.size()):
		var sc: float = scales[i]
		var pw: int = int(float(s) * sc * 0.5)
		var ph: int = int(float(s) * sc * 0.48)
		var px0: int = int(vx) - pw
		var py0: int = int(vy) - ph
		var px1: int = int(vx) + pw
		var py1: int = int(vy) + ph
		var col: Color = INK_DARK if (i % 2 == 0) else INK_SEPIA
		_draw_rect_outline(b, w, h, px0, py0, px1, py1, col, 0.94)
		_draw_rect_outline(b, w, h, px0 + 1, py0 + 1, px1 - 1, py1 - 1, col, 0.58)
		if i == 0:
			# Piso central levemente mais claro para profundidade
			var floor_poly: PackedVector2Array = PackedVector2Array([
				Vector2(float(px0), float(py1)),
				Vector2(float(px1), float(py1)),
				Vector2(vx + 8.0, vy + 8.0),
				Vector2(vx - 8.0, vy + 8.0),
			])
			draw_poly_filled(b, w, h, floor_poly, PAPER_PUNCH, 0.38)

	# Nucleo escuro no ponto de fuga
	_draw_filled_rect(b, w, h, int(vx) - 10, int(vy) - 10, int(vx) + 10, int(vy) + 10, INK_DARK, 0.96)
	_draw_circle_aa(b, w, h, vx, vy, 6.0, INK_RUBRIC, 0.55, 0.9)


# 8. apoc_misc_margin: folha dobrada com vinco tracejado, selo Ø e tracos em grafite
static func _draw_folded_loose_sheet(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.52)

	var p0: Vector2 = Vector2(float(x0) + float(s) * 0.16, float(y0) + float(s) * 0.14)
	var p1: Vector2 = Vector2(float(x0) + float(s) * 0.72, float(y0) + float(s) * 0.10)
	var p_fold: Vector2 = Vector2(float(x0) + float(s) * 0.86, float(y0) + float(s) * 0.28)
	var p2: Vector2 = Vector2(float(x0) + float(s) * 0.84, float(y0) + float(s) * 0.86)
	var p3: Vector2 = Vector2(float(x0) + float(s) * 0.22, float(y0) + float(s) * 0.90)

	# Sombra projetada da folha solta
	var shadow_poly: PackedVector2Array = PackedVector2Array([
		p0 + Vector2(4.0, 5.0),
		p1 + Vector2(4.0, 5.0),
		p_fold + Vector2(4.0, 5.0),
		p2 + Vector2(4.0, 5.0),
		p3 + Vector2(4.0, 5.0),
	])
	draw_poly_filled(b, w, h, shadow_poly, INK_GRAPHITE, 0.28)

	var sheet: PackedVector2Array = PackedVector2Array([p0, p1, p_fold, p2, p3])
	draw_poly_filled(b, w, h, sheet, PAPER_PUNCH, 0.95)
	_draw_poly_outline(b, w, h, sheet, INK_DARK, 0.90, 1.2)

	# Dobra triangular no canto superior direito hachurada
	var flap: PackedVector2Array = PackedVector2Array([
		p1,
		Vector2(p1.x - 2.0, p_fold.y + 1.0),
		p_fold,
	])
	draw_poly_filled(b, w, h, flap, INK_RULE, 0.42)
	_draw_poly_outline(b, w, h, flap, INK_DARK, 0.86, 1.0)

	# Vinco horizontal tracejado no meio da folha
	draw_dashed_line(
		b, w, h,
		(p0.x + p3.x) * 0.5 + 2.0, (p0.y + p3.y) * 0.5,
		(p_fold.x + p2.x) * 0.5 - 2.0, (p_fold.y + p2.y) * 0.5,
		INK_GRAPHITE, 0.82, 5.0, 3.0
	)

	# Linhas curtas de conferencia a lapis grafite
	var lx: float = p0.x + 12.0
	for i: int in range(4):
		var ly: float = p0.y + 20.0 + float(i) * 9.0
		var end_x: float = lx + float(26 + (i % 2) * 18)
		draw_line_aa(b, w, h, lx, ly, end_x, ly - 1.5, INK_GRAPHITE, 0.72, 1.0)

	# Selo Ø em rubrica + duas marcas de dobra no canto inferior direito
	var sx: float = p3.x + float(s) * 0.42
	var sy: float = p2.y - 22.0
	_draw_circle_aa(b, w, h, sx, sy, 12.0, INK_RUBRIC, 0.88, 1.3)
	_draw_micro_text(b, w, h, "Ø", int(sx - 2.0), int(sy - 4.0), INK_RUBRIC, 0.94)
	draw_line_aa(b, w, h, p2.x - 14.0, p2.y - 6.0, p2.x - 6.0, p2.y - 12.0, INK_DARK, 0.85, 1.1)
	draw_line_aa(b, w, h, p2.x - 10.0, p2.y - 3.0, p2.x - 3.0, p2.y - 9.0, INK_DARK, 0.85, 1.1)


# 9. apoc_dream_dissociation (p2): formas deslocadas em contorno duplo
static func _draw_double_wireframe_overlap(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	var ox: float = float(x0) + float(s) * 0.14
	var oy: float = float(y0) + float(s) * 0.20
	var bw: float = float(s) * 0.50
	var bh: float = float(s) * 0.44
	var shift_x: float = float(s) * 0.18
	var shift_y: float = float(s) * 0.14

	# Zona de intersecao hachurada
	draw_rect_hatch(
		b, w, h,
		int(ox + shift_x), int(oy + shift_y),
		int(ox + bw), int(oy + bh),
		INK_RUBRIC, 0.34, 4, 2
	)

	# Wireframe original (cubo/mesa solido)
	var a0: Vector2 = Vector2(ox, oy)
	var a1: Vector2 = Vector2(ox + bw, oy)
	var a2: Vector2 = Vector2(ox + bw, oy + bh)
	var a3: Vector2 = Vector2(ox, oy + bh)
	_draw_poly_outline(b, w, h, PackedVector2Array([a0, a1, a2, a3]), INK_DARK, 0.94, 1.4)
	draw_line_aa(b, w, h, a0.x, a0.y, a2.x, a2.y, INK_SEPIA, 0.55, 0.9)
	draw_line_aa(b, w, h, a1.x, a1.y, a3.x, a3.y, INK_SEPIA, 0.55, 0.9)

	# Wireframe duplicado deslocado (tracejado em rubrica)
	var b0: Vector2 = a0 + Vector2(shift_x, shift_y)
	var b1: Vector2 = a1 + Vector2(shift_x, shift_y)
	var b2: Vector2 = a2 + Vector2(shift_x, shift_y)
	var b3: Vector2 = a3 + Vector2(shift_x, shift_y)
	draw_dashed_line(b, w, h, b0.x, b0.y, b1.x, b1.y, INK_RUBRIC, 0.92, 5.0, 3.0)
	draw_dashed_line(b, w, h, b1.x, b1.y, b2.x, b2.y, INK_RUBRIC, 0.92, 5.0, 3.0)
	draw_dashed_line(b, w, h, b2.x, b2.y, b3.x, b3.y, INK_RUBRIC, 0.92, 5.0, 3.0)
	draw_dashed_line(b, w, h, b3.x, b3.y, b0.x, b0.y, INK_RUBRIC, 0.92, 5.0, 3.0)

	# Conexoes entre versoes temporais
	draw_dashed_line(b, w, h, a0.x, a0.y, b0.x, b0.y, INK_GRAPHITE, 0.72, 3.0, 2.0)
	draw_dashed_line(b, w, h, a1.x, a1.y, b1.x, b1.y, INK_GRAPHITE, 0.72, 3.0, 2.0)
	draw_dashed_line(b, w, h, a2.x, a2.y, b2.x, b2.y, INK_GRAPHITE, 0.72, 3.0, 2.0)
	draw_dashed_line(b, w, h, a3.x, a3.y, b3.x, b3.y, INK_GRAPHITE, 0.72, 3.0, 2.0)
	_draw_circle_aa(b, w, h, (a0.x + a2.x) * 0.5, (a0.y + a2.y) * 0.5, float(s) * 0.14, INK_DARK, 0.85, 1.1)
	_draw_circle_aa(b, w, h, (b0.x + b2.x) * 0.5, (b0.y + b2.y) * 0.5, float(s) * 0.14, INK_RUBRIC, 0.85, 1.1)


# 10. apoc_dream_dissociation (p6): olho/observador voltado a sol radiante em hachura/stippling
static func _draw_ochre_sun_watcher(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	# Cortinas laterais hachuradas
	draw_rect_hatch(b, w, h, x0 + 2, y0 + 2, x0 + 18, y1 - 2, INK_SEPIA, 0.44, 4, 4)
	draw_rect_hatch(b, w, h, x1 - 18, y0 + 2, x1 - 2, y1 - 2, INK_SEPIA, 0.44, 4, 4)

	var cx: float = float(x0) + float(s) * 0.50
	var sun_y: float = float(y0) + float(s) * 0.34
	var sun_r: float = float(s) * 0.18
	draw_circle_stipple(b, w, h, cx, sun_y, sun_r * 1.9, INK_OCHRE, 0.72, 0.38, true, 709)
	_draw_circle_filled(b, w, h, cx, sun_y, sun_r, INK_OCHRE, 0.88)
	_draw_circle_aa(b, w, h, cx, sun_y, sun_r, INK_DARK, 0.78, 1.1)

	for i: int in range(16):
		var ang: float = float(i) * (TAU / 16.0)
		var r_end: float = sun_r + (18.0 if (i % 2 == 0) else 10.0)
		draw_line_aa(
			b, w, h,
			cx + cos(ang) * (sun_r + 3.0), sun_y + sin(ang) * (sun_r + 3.0),
			cx + cos(ang) * r_end, sun_y + sin(ang) * r_end,
			INK_OCHRE if (i % 2 == 0) else INK_DARK,
			0.84,
			1.1
		)

	# Olho / observador estilizado voltado ao sol
	var eye_y: float = float(y0) + float(s) * 0.75
	var eye_rx: float = float(s) * 0.25
	var eye_ry: float = float(s) * 0.13
	_draw_arc_aa(b, w, h, cx, eye_y + eye_ry * 0.65, eye_rx, PI * 1.16, PI * 1.84, INK_DARK, 0.94, 1.6, 18)
	_draw_arc_aa(b, w, h, cx, eye_y - eye_ry * 0.65, eye_rx, PI * 0.16, PI * 0.84, INK_DARK, 0.94, 1.6, 18)
	_draw_circle_aa(b, w, h, cx, eye_y, eye_ry * 0.65, INK_DARK, 0.92, 1.2)
	_draw_circle_filled(b, w, h, cx, eye_y - 1.5, eye_ry * 0.30, INK_DARK, 0.96)
	_draw_circle_filled(b, w, h, cx + 2.0, eye_y - 3.0, 1.6, PAPER_PUNCH, 0.94)
	# Feixes de observacao ligando o olho ao sol
	draw_dashed_line(b, w, h, cx - 10.0, eye_y - 8.0, cx - sun_r * 0.6, sun_y + sun_r * 0.7, INK_RULE, 0.62, 3.0, 3.0)
	draw_dashed_line(b, w, h, cx + 10.0, eye_y - 8.0, cx + sun_r * 0.6, sun_y + sun_r * 0.7, INK_RULE, 0.62, 3.0, 3.0)


# 11. apoc_dream_window_double: esquadria de janela sobre breu em hachura cruzada com meia silhueta
static func _draw_window_half_face(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	var wx0: int = x0 + 18
	var wy0: int = y0 + 14
	var wx1: int = x1 - 18
	var wy1: int = y1 - 18
	# Breu externo denso em hachura cruzada
	_draw_filled_rect(b, w, h, wx0, wy0, wx1, wy1, INK_DARK, 0.78)
	draw_rect_hatch(b, w, h, wx0, wy0, wx1, wy1, INK_GRAPHITE, 0.68, 4, 2)

	# Meia silhueta de rosto espiando pela aresta direita da esquadria
	var face_poly: PackedVector2Array = PackedVector2Array([
		Vector2(float(wx1), float(wy0 + 22)),
		Vector2(float(wx1 - 18), float(wy0 + 26)),
		Vector2(float(wx1 - 26), float(wy0 + 40)),
		Vector2(float(wx1 - 22), float(wy0 + 52)),
		Vector2(float(wx1 - 30), float(wy0 + 62)),
		Vector2(float(wx1 - 22), float(wy0 + 70)),
		Vector2(float(wx1 - 24), float(wy0 + 80)),
		Vector2(float(wx1 - 14), float(wy0 + 92)),
		Vector2(float(wx1), float(wy0 + 94)),
	])
	draw_poly_filled(b, w, h, face_poly, PAPER_PUNCH, 0.76)
	_draw_poly_outline(b, w, h, face_poly, INK_DARK, 0.94, 1.3)
	# Olho na meia face
	_draw_circle_filled(b, w, h, float(wx1 - 13), float(wy0 + 49), 3.4, INK_DARK, 0.96)
	_draw_circle_filled(b, w, h, float(wx1 - 14), float(wy0 + 48), 1.1, PAPER_PUNCH, 0.95)

	# Esquadria de madeira de 4 vidros + peitoril
	var mx: int = (wx0 + wx1) >> 1
	var my: int = (wy0 + wy1) >> 1
	_draw_filled_rect(b, w, h, mx - 2, wy0, mx + 2, wy1, INK_DARK, 0.94)
	_draw_filled_rect(b, w, h, wx0, my - 2, wx1, my + 2, INK_DARK, 0.94)
	_draw_rect_outline(b, w, h, wx0 - 3, wy0 - 3, wx1 + 3, wy1 + 3, INK_DARK, 0.96)
	_draw_rect_outline(b, w, h, wx0, wy0, wx1, wy1, PAPER_PUNCH, 0.35)
	_draw_filled_rect(b, w, h, wx0 - 8, wy1 + 3, wx1 + 8, wy1 + 9, INK_SEPIA, 0.92)


# 12. apoc_dream_false_lucidity (p1): dois terrenos unidos por linha de sutura
static func _draw_stitched_perimeter_map(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.58)

	var mid_x: int = (x0 + x1) >> 1
	# Terreno esquerdo: lote urbano / muro e planta da casa
	draw_rect_hatch(b, w, h, x0 + 6, y0 + 8, mid_x - 3, y1 - 8, INK_SEPIA, 0.34, 6, 4)
	_draw_filled_rect(b, w, h, x0 + 18, y0 + 28, mid_x - 16, y0 + 62, INK_DARK, 0.72)
	_draw_rect_outline(b, w, h, x0 + 14, y0 + 20, mid_x - 10, y1 - 24, INK_DARK, 0.88)
	_draw_hline(b, w, h, x0 + 14, mid_x - 10, y0 + 84, INK_DARK, 0.88)

	# Terreno direito: campo aberto com curvas de nivel
	for r: int in range(1, 5):
		_draw_arc_aa(b, w, h, float(x1 - 12), float(y0 + 24), float(r * 18), PI * 0.48, PI * 1.12, INK_GRAPHITE, 0.65, 1.0, 14)
	for r: int in range(1, 4):
		_draw_arc_aa(b, w, h, float(mid_x + 28), float(y1 - 12), float(r * 14), PI * 1.1, PI * 1.95, INK_GRAPHITE, 0.58, 1.0, 14)

	# Linha de sutura em zigue-zague + pontos transversais em rubrica
	draw_dashed_line(b, w, h, float(mid_x), float(y0 + 4), float(mid_x), float(y1 - 4), INK_RUBRIC, 0.94, 5.0, 2.5)
	for sy: int in range(y0 + 14, y1 - 10, 12):
		draw_line_aa(b, w, h, float(mid_x - 7), float(sy - 3), float(mid_x + 7), float(sy + 3), INK_RUBRIC, 0.92, 1.4)
		_draw_circle_filled(b, w, h, float(mid_x - 7), float(sy - 3), 1.6, INK_DARK, 0.88)
		_draw_circle_filled(b, w, h, float(mid_x + 7), float(sy + 3), 1.6, INK_DARK, 0.88)


# 13. apoc_dream_false_lucidity (p5): quarto estreitando em perspectiva + ondas acusticas
static func _draw_compressed_room_waves(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	var cx: float = float(x0) + float(s) * 0.50
	var cy: float = float(y0) + float(s) * 0.50
	var ix0: int = int(cx) - 20
	var iy0: int = int(cy) - 16
	var ix1: int = int(cx) + 20
	var iy1: int = int(cy) + 16

	# Paredes comprimidas com hachura lateral
	draw_rect_hatch(b, w, h, x0 + 2, y0 + 2, ix0 - 2, y1 - 2, INK_GRAPHITE, 0.30, 5, 0)
	draw_rect_hatch(b, w, h, ix1 + 2, y0 + 2, x1 - 2, y1 - 2, INK_GRAPHITE, 0.30, 5, 1)

	draw_line_aa(b, w, h, float(x0), float(y0), float(ix0), float(iy0), INK_DARK, 0.92, 1.3)
	draw_line_aa(b, w, h, float(x1), float(y0), float(ix1), float(iy0), INK_DARK, 0.92, 1.3)
	draw_line_aa(b, w, h, float(x0), float(y1), float(ix0), float(iy1), INK_DARK, 0.92, 1.3)
	draw_line_aa(b, w, h, float(x1), float(y1), float(ix1), float(iy1), INK_DARK, 0.92, 1.3)
	_draw_rect_outline(b, w, h, ix0, iy0, ix1, iy1, INK_DARK, 0.94)

	# 4 setas apontando para o centro (compressao)
	draw_line_aa(b, w, h, float(x0 + 10), cy, float(ix0 - 6), cy, INK_RUBRIC, 0.92, 1.4)
	draw_line_aa(b, w, h, float(ix0 - 11), cy - 4.0, float(ix0 - 6), cy, INK_RUBRIC, 0.92, 1.3)
	draw_line_aa(b, w, h, float(ix0 - 11), cy + 4.0, float(ix0 - 6), cy, INK_RUBRIC, 0.92, 1.3)

	draw_line_aa(b, w, h, float(x1 - 10), cy, float(ix1 + 6), cy, INK_RUBRIC, 0.92, 1.4)
	draw_line_aa(b, w, h, float(ix1 + 11), cy - 4.0, float(ix1 + 6), cy, INK_RUBRIC, 0.92, 1.3)
	draw_line_aa(b, w, h, float(ix1 + 11), cy + 4.0, float(ix1 + 6), cy, INK_RUBRIC, 0.92, 1.3)

	# Ondas acusticas do canal de voz central
	_draw_circle_filled(b, w, h, cx, cy, 4.0, INK_DARK, 0.95)
	for r: int in range(1, 5):
		var rad: float = 7.0 + float(r) * 7.5
		_draw_arc_aa(b, w, h, cx, cy, rad, -0.78, 0.78, INK_SEPIA, 0.85 - float(r) * 0.12, 1.1, 12)
		_draw_arc_aa(b, w, h, cx, cy, rad, PI - 0.78, PI + 0.78, INK_SEPIA, 0.85 - float(r) * 0.12, 1.1, 12)


# 14. apoc_dream_barricaded_house: fachada com tabuas cruzadas e horizonte hachurado
static func _draw_barricaded_house_elevation(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	var horizon_y: int = y0 + int(float(s) * 0.76)
	# Ceu nublado hachurado
	draw_rect_hatch(b, w, h, x0 + 3, y0 + 4, x1 - 3, horizon_y, INK_GRAPHITE, 0.24, 5, 3)

	var hx0: int = x0 + 22
	var hx1: int = x1 - 22
	var hy_top: int = y0 + int(float(s) * 0.36)
	var roof_peak_y: int = y0 + 14
	var mid_x: int = (hx0 + hx1) >> 1

	# Telhado inclinado
	var roof_poly: PackedVector2Array = PackedVector2Array([
		Vector2(float(hx0 - 8), float(hy_top)),
		Vector2(float(mid_x), float(roof_peak_y)),
		Vector2(float(hx1 + 8), float(hy_top)),
	])
	draw_poly_filled(b, w, h, roof_poly, INK_DARK, 0.88)
	_draw_poly_outline(b, w, h, roof_poly, INK_DARK, 0.96, 1.3)

	# Corpo da fachada
	_draw_filled_rect(b, w, h, hx0, hy_top, hx1, horizon_y, PAPER_PUNCH, 0.92)
	_draw_rect_outline(b, w, h, hx0, hy_top, hx1, horizon_y, INK_DARK, 0.94)

	# Porta central barricada com tabuas cruzadas
	var dx0: int = mid_x - 12
	var dx1: int = mid_x + 12
	var dy0: int = horizon_y - 34
	_draw_filled_rect(b, w, h, dx0, dy0, dx1, horizon_y, INK_DARK, 0.86)
	draw_line_aa(b, w, h, float(dx0 - 4), float(dy0 + 4), float(dx1 + 4), float(horizon_y - 4), INK_SEPIA, 0.96, 4.0)
	draw_line_aa(b, w, h, float(dx1 + 4), float(dy0 + 4), float(dx0 - 4), float(horizon_y - 4), INK_SEPIA, 0.96, 4.0)
	draw_line_aa(b, w, h, float(dx0 - 5), float((dy0 + horizon_y) >> 1), float(dx1 + 5), float((dy0 + horizon_y) >> 1), INK_OCHRE, 0.92, 3.0)

	# Duas janelas laterais barricadas
	var win_xs: Array[int] = [hx0 + 9, hx1 - 24]
	for wx: int in win_xs:
		_draw_filled_rect(b, w, h, wx, hy_top + 12, wx + 15, hy_top + 30, INK_DARK, 0.82)
		draw_line_aa(b, w, h, float(wx - 2), float(hy_top + 14), float(wx + 17), float(hy_top + 28), INK_SEPIA, 0.94, 2.8)
		draw_line_aa(b, w, h, float(wx + 17), float(hy_top + 14), float(wx - 2), float(hy_top + 28), INK_SEPIA, 0.94, 2.8)

	# Escada encostada na lateral direita ate o telhado
	draw_line_aa(b, w, h, float(hx1 + 4), float(hy_top - 4), float(hx1 + 14), float(horizon_y), INK_DARK, 0.92, 1.3)
	draw_line_aa(b, w, h, float(hx1 + 11), float(hy_top - 4), float(hx1 + 21), float(horizon_y), INK_DARK, 0.92, 1.3)
	for step_i: int in range(6):
		var t: float = float(step_i + 1) / 7.0
		var ry: float = lerpf(float(hy_top - 4), float(horizon_y), t)
		var rx: float = lerpf(float(hx1 + 4), float(hx1 + 14), t)
		draw_line_aa(b, w, h, rx, ry, rx + 7.0, ry, INK_DARK, 0.90, 1.1)

	# Solo hachurado
	_draw_hline(b, w, h, x0 + 4, x1 - 4, horizon_y, INK_DARK, 0.95)
	draw_rect_hatch(b, w, h, x0 + 4, horizon_y + 2, x1 - 4, y1 - 4, INK_SEPIA, 0.42, 4, 0)


# 15. apoc_dream_transcription_mansion: balcao em perspectiva, pilhas de livretos e carimbo 2010
static func _draw_transcription_counter_2010(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	var top_y: float = float(y0) + float(s) * 0.52
	var front_y: float = float(y0) + float(s) * 0.64
	var bot_y: float = float(y1 - 10)

	# Tampo do balcao em perspectiva
	var top_poly: PackedVector2Array = PackedVector2Array([
		Vector2(float(x0 + 18), top_y),
		Vector2(float(x1 - 18), top_y),
		Vector2(float(x1 - 6), front_y),
		Vector2(float(x0 + 6), front_y),
	])
	draw_poly_filled(b, w, h, top_poly, PAPER_PUNCH, 0.92)
	_draw_poly_outline(b, w, h, top_poly, INK_DARK, 0.94, 1.3)

	# Frente do balcao hachurada
	_draw_filled_rect(b, w, h, x0 + 6, int(front_y), x1 - 6, int(bot_y), INK_SEPIA, 0.80)
	draw_rect_hatch(b, w, h, x0 + 10, int(front_y) + 4, x1 - 10, int(bot_y) - 4, PAPER_PUNCH, 0.32, 6, 4)
	_draw_rect_outline(b, w, h, x0 + 6, int(front_y), x1 - 6, int(bot_y), INK_DARK, 0.95)

	# Pilha de 3 livretos a esquerda
	for i: int in range(3):
		var ly: int = int(top_y) - 4 - i * 6
		_draw_filled_rect(b, w, h, x0 + 18, ly - 5, x0 + 46, ly, INK_DARK, 0.86 - float(i) * 0.12)
		_draw_rect_outline(b, w, h, x0 + 18, ly - 5, x0 + 46, ly, PAPER_PUNCH, 0.40)

	# Livro de assinaturas aberto a direita
	var bx: int = x0 + int(float(s) * 0.56)
	var by: int = int(top_y) - 6
	_draw_filled_rect(b, w, h, bx, by, bx + 42, by + 12, PAPER_PUNCH, 0.96)
	_draw_rect_outline(b, w, h, bx, by, bx + 42, by + 12, INK_DARK, 0.90)
	_draw_vline(b, w, h, bx + 21, by, by + 12, INK_DARK, 0.88)

	# Carimbo inclinado 2010 em rubrica no topo
	var sx0: int = x0 + int(float(s) * 0.36)
	var sy0: int = y0 + 14
	var stamp: PackedVector2Array = PackedVector2Array([
		Vector2(float(sx0), float(sy0 + 8)),
		Vector2(float(sx0 + 48), float(sy0)),
		Vector2(float(sx0 + 52), float(sy0 + 22)),
		Vector2(float(sx0 + 4), float(sy0 + 30)),
	])
	draw_poly_filled(b, w, h, stamp, PAPER_PUNCH, 0.86)
	_draw_poly_outline(b, w, h, stamp, INK_RUBRIC, 0.94, 1.5)
	_draw_micro_text(b, w, h, "2010", sx0 + 14, sy0 + 10, INK_RUBRIC, 0.96)


# 16. apoc_dream_sealed_depot: modulo de memoria + disco 3" + forma de onda 3000 MHZ
static func _draw_impossible_hardware_spec(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	# Modulo de memoria RAM no topo
	var mx0: int = x0 + 10
	var my0: int = y0 + 14
	var mx1: int = x1 - 10
	var my1: int = y0 + 46
	_draw_filled_rect(b, w, h, mx0, my0, mx1, my1, INK_SEPIA, 0.84)
	_draw_rect_outline(b, w, h, mx0, my0, mx1, my1, INK_DARK, 0.95)
	# 6 chips internos
	var chip_w: int = maxi(8, int(float(mx1 - mx0 - 20) / 6.0) - 2)
	for i: int in range(6):
		var cx: int = mx0 + 8 + i * (chip_w + 3)
		_draw_filled_rect(b, w, h, cx, my0 + 6, cx + chip_w, my1 - 10, INK_DARK, 0.96)
	# Pinos dourados/ocre na base do modulo
	for px: int in range(mx0 + 6, mx1 - 5, 4):
		_draw_vline(b, w, h, px, my1 - 5, my1 + 3, INK_OCHRE, 0.92)

	# Prato de disco 3" embaixo a esquerda
	var dcx: float = float(x0) + float(s) * 0.28
	var dcy: float = float(y0) + float(s) * 0.72
	var dr: float = float(s) * 0.19
	_draw_circle_aa(b, w, h, dcx, dcy, dr, INK_DARK, 0.92, 1.4)
	_draw_circle_aa(b, w, h, dcx, dcy, dr * 0.72, INK_GRAPHITE, 0.70, 0.9)
	_draw_circle_filled(b, w, h, dcx, dcy, dr * 0.26, INK_DARK, 0.90)
	_draw_circle_filled(b, w, h, dcx, dcy, dr * 0.11, PAPER_PUNCH, 0.92)
	# Braco atuador
	draw_line_aa(b, w, h, dcx + dr * 0.88, dcy + dr * 0.78, dcx + dr * 0.18, dcy + dr * 0.14, INK_RUBRIC, 0.92, 1.8)

	# Forma de onda de alta frequencia embaixo a direita + 3000 MHZ
	var ox0: int = x0 + int(float(s) * 0.54)
	var oy0: int = y0 + int(float(s) * 0.56)
	var ox1: int = x1 - 8
	var oy1: int = y1 - 24
	_draw_rect_outline(b, w, h, ox0, oy0, ox1, oy1, INK_RULE, 0.75)
	var wave_mid: float = float(oy0 + oy1) * 0.5
	var amp: float = float(oy1 - oy0) * 0.34
	var prev_x: float = float(ox0 + 2)
	var prev_y: float = wave_mid
	var samples: int = 28
	for i: int in range(1, samples + 1):
		var t: float = float(i) / float(samples)
		var nx: float = lerpf(float(ox0 + 2), float(ox1 - 2), t)
		var ny: float = wave_mid + sin(t * TAU * 4.5) * amp
		draw_line_aa(b, w, h, prev_x, prev_y, nx, ny, INK_RUBRIC, 0.92, 1.1)
		prev_x = nx
		prev_y = ny
	_draw_micro_text(b, w, h, "3000 MHZ", ox0 + 4, oy1 + 6, INK_DARK, 0.94)


# 17. apoc_dream_oppressive_annex: grade 6x3 de carteiras com celula circulada + eixos interrompidos
static func _draw_annex_desks_axes(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	# Grade de 6 fileiras x 3 colunas de carteiras
	var rows: int = 6
	var cols: int = 3
	var desk_w: int = 16
	var desk_h: int = 11
	var gap_x: int = 6
	var gap_y: int = 7
	var start_x: int = x0 + 10
	var start_y: int = y0 + 16
	for r: int in range(rows):
		for c: int in range(cols):
			var dx: int = start_x + c * (desk_w + gap_x)
			var dy: int = start_y + r * (desk_h + gap_y)
			_draw_filled_rect(b, w, h, dx, dy, dx + desk_w - 1, dy + desk_h - 1, INK_GRAPHITE, 0.25)
			_draw_rect_outline(b, w, h, dx, dy, dx + desk_w - 1, dy + desk_h - 1, INK_DARK, 0.88)
			# Dois cadernos sobre cada carteira
			_draw_filled_rect(b, w, h, dx + 2, dy + 2, dx + 8, dy + 8, PAPER_PUNCH, 0.85)
			_draw_filled_rect(b, w, h, dx + 10, dy + 3, dx + 13, dy + 7, INK_SEPIA, 0.72)
			# Circula coluna 1, linha 2 (indice 0, 1)
			if c == 0 and r == 1:
				_draw_circle_aa(b, w, h, float(dx) + float(desk_w) * 0.5, float(dy) + float(desk_h) * 0.5, 11.5, INK_RUBRIC, 0.94, 1.5)

	# Eixos perpendiculares inacabados a direita
	var ax_cx: float = float(x0) + float(s) * 0.76
	var ax_cy: float = float(y0) + float(s) * 0.54
	draw_line_aa(b, w, h, ax_cx - 22.0, ax_cy, ax_cx + 22.0, ax_cy, INK_DARK, 0.92, 1.3)
	draw_line_aa(b, w, h, ax_cx, ax_cy - 34.0, ax_cx, ax_cy + 26.0, INK_DARK, 0.92, 1.3)
	# Quebra/interrupcao tracejada
	draw_dashed_line(b, w, h, ax_cx, ax_cy + 26.0, ax_cx, ax_cy + 40.0, INK_RUBRIC, 0.88, 3.0, 2.5)
	draw_dashed_line(b, w, h, ax_cx + 2.0, ax_cy - 2.0, ax_cx + 20.0, ax_cy - 26.0, INK_RUBRIC, 0.88, 3.0, 3.0)
	_draw_micro_text(b, w, h, "666", int(ax_cx - 8.0), y0 + 14, INK_RUBRIC, 0.95)


# 18. apoc_dream_two_envelopes: corte lateral de assento com dois envelopes no forro + stippling
static func _draw_seat_lining_envelopes(b: PackedByteArray, w: int, h: int, x0: int, y0: int, s: int) -> void:
	var x1: int = x0 + s - 1
	var y1: int = y0 + s - 1
	draw_stamp_frame(b, w, h, x0, y0, x1, y1, INK_RULE, 0.56)

	# Encosto do assento estofado
	_draw_filled_rect(b, w, h, x0 + 16, y0 + 18, x0 + 36, y0 + 76, INK_DARK, 0.86)
	# Almofada / assento em corte
	_draw_filled_rect(b, w, h, x0 + 16, y0 + 54, x1 - 18, y0 + 76, INK_SEPIA, 0.84)
	# Cavidade do forro inferior hachurada
	var cav_x0: int = x0 + 24
	var cav_y0: int = y0 + 76
	var cav_x1: int = x1 - 24
	var cav_y1: int = y0 + 104
	_draw_filled_rect(b, w, h, cav_x0, cav_y0, cav_x1, cav_y1, INK_DARK, 0.78)
	draw_rect_hatch(b, w, h, cav_x0, cav_y0, cav_x1, cav_y1, INK_GRAPHITE, 0.45, 4, 2)

	# Pes do movel
	_draw_filled_rect(b, w, h, x0 + 18, y0 + 76, x0 + 24, y1 - 12, INK_DARK, 0.92)
	_draw_filled_rect(b, w, h, x1 - 24, y0 + 76, x1 - 18, y1 - 12, INK_DARK, 0.92)

	# 2o envelope selado preso por fitas no topo escuro do forro
	var e2x: int = x0 + 42
	var e2y: int = cav_y0 + 3
	_draw_filled_rect(b, w, h, e2x, e2y, e2x + 30, e2y + 13, PAPER_PUNCH, 0.94)
	_draw_rect_outline(b, w, h, e2x, e2y, e2x + 30, e2y + 13, INK_DARK, 0.90)
	draw_line_aa(b, w, h, float(e2x), float(e2y), float(e2x + 15), float(e2y + 7), INK_DARK, 0.80, 0.9)
	draw_line_aa(b, w, h, float(e2x + 30), float(e2y), float(e2x + 15), float(e2y + 7), INK_DARK, 0.80, 0.9)
	# Fitas adesivas em rubrica
	_draw_filled_rect(b, w, h, e2x + 2, e2y - 2, e2x + 6, e2y + 14, INK_RUBRIC, 0.88)
	_draw_filled_rect(b, w, h, e2x + 24, e2y - 2, e2x + 28, e2y + 14, INK_RUBRIC, 0.88)

	# Tecido rasgado e 1o envelope caido abaixo com stippling de pedras
	draw_dashed_line(b, w, h, float(cav_x0 + 4), float(cav_y1 + 2), float(cav_x1 - 4), float(cav_y1 + 2), INK_SEPIA, 0.88, 5.0, 3.0)
	var e1x: int = x0 + 52
	var e1y: int = cav_y1 + 7
	_draw_filled_rect(b, w, h, e1x, e1y, e1x + 28, e1y + 12, PAPER_PUNCH, 0.95)
	_draw_rect_outline(b, w, h, e1x, e1y, e1x + 28, e1y + 12, INK_DARK, 0.92)
	draw_line_aa(b, w, h, float(e1x), float(e1y), float(e1x + 14), float(e1y + 6), INK_DARK, 0.82, 0.9)
	draw_line_aa(b, w, h, float(e1x + 28), float(e1y), float(e1x + 14), float(e1y + 6), INK_DARK, 0.82, 0.9)
	draw_circle_stipple(b, w, h, float(e1x - 10), float(e1y + 6), 11.0, INK_GRAPHITE, 0.78, 0.42, true, 811)
