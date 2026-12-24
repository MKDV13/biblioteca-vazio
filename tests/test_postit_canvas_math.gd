class_name TestPostitCanvasMath
extends RefCounted

const EPS: float = 0.0001
const NOTE: Vector2 = Vector2(50.0, 40.0)


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_roundtrip_uv_canvas_across_zoom_and_offsets", "callable": Callable(self, "test_roundtrip_uv_canvas_across_zoom_and_offsets")},
		{"name": "test_clamp_outside_borders_and_zero_size_rect_safety", "callable": Callable(self, "test_clamp_outside_borders_and_zero_size_rect_safety")},
		{"name": "test_is_point_over_content_inside_outside_and_invalid", "callable": Callable(self, "test_is_point_over_content_inside_outside_and_invalid")},
		{"name": "test_compute_note_rect_center_corners_and_edge_overhang", "callable": Callable(self, "test_compute_note_rect_center_corners_and_edge_overhang")},
	]


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= EPS


func _near_v(a: Vector2, b: Vector2) -> bool:
	return _near(a.x, b.x) and _near(a.y, b.y)


func test_roundtrip_uv_canvas_across_zoom_and_offsets() -> bool:
	var tex_size: Vector2 = Vector2(800.0, 1200.0)
	var offsets: Array[Vector2] = [Vector2.ZERO, Vector2(37.0, -12.5), Vector2(-120.0, 260.0)]
	var uvs: Array[Vector2] = [
		Vector2(0.0, 0.0),
		Vector2(0.25, 0.75),
		Vector2(0.5, 0.5),
		Vector2(0.9, 0.05),
		Vector2(1.0, 1.0),
	]
	for zoom: float in [0.5, 1.0, 2.5]:
		for offset: Vector2 in offsets:
			var rect: Rect2 = Rect2(offset, tex_size * zoom)
			for uv: Vector2 in uvs:
				var point: Vector2 = PostitCanvasMath.uv_to_canvas_point(uv, rect)
				var expected: Vector2 = offset + Vector2(uv.x * rect.size.x, uv.y * rect.size.y)
				if not _near_v(point, expected):
					printerr("  ponto inesperado zoom=%s offset=%s uv=%s -> %s" % [zoom, offset, uv, point])
					return false
				var back: Vector2 = PostitCanvasMath.canvas_point_to_uv(point, rect)
				if not _near_v(back, uv):
					printerr("  roundtrip falhou zoom=%s offset=%s uv=%s -> %s" % [zoom, offset, uv, back])
					return false
	return true


func test_clamp_outside_borders_and_zero_size_rect_safety() -> bool:
	var rect: Rect2 = Rect2(Vector2(100.0, 50.0), Vector2(400.0, 200.0))
	if not _near_v(PostitCanvasMath.canvas_point_to_uv(Vector2(-900.0, -900.0), rect), Vector2(0.0, 0.0)):
		printerr("  clamp superior-esquerdo falhou")
		return false
	if not _near_v(PostitCanvasMath.canvas_point_to_uv(Vector2(9000.0, 9000.0), rect), Vector2(1.0, 1.0)):
		printerr("  clamp inferior-direito falhou")
		return false
	if not _near_v(PostitCanvasMath.canvas_point_to_uv(Vector2(300.0, 9000.0), rect), Vector2(0.5, 1.0)):
		printerr("  clamp parcial falhou")
		return false

	var degenerate_rects: Array[Rect2] = [
		Rect2(Vector2(10.0, 10.0), Vector2.ZERO),
		Rect2(Vector2(10.0, 10.0), Vector2(0.0, 80.0)),
		Rect2(Vector2(10.0, 10.0), Vector2(80.0, 0.0)),
		Rect2(Vector2(10.0, 10.0), Vector2(-40.0, -40.0)),
	]
	for bad_rect: Rect2 in degenerate_rects:
		var uv: Vector2 = PostitCanvasMath.canvas_point_to_uv(Vector2(55.0, 77.0), bad_rect)
		if not is_finite(uv.x) or not is_finite(uv.y) or uv.x < 0.0 or uv.x > 1.0 or uv.y < 0.0 or uv.y > 1.0:
			printerr("  uv invalido para rect degenerado %s -> %s" % [bad_rect, uv])
			return false
		var point: Vector2 = PostitCanvasMath.uv_to_canvas_point(Vector2(0.7, 0.3), bad_rect)
		if not is_finite(point.x) or not is_finite(point.y):
			printerr("  ponto nao finito para rect degenerado %s" % bad_rect)
			return false
		if PostitCanvasMath.is_point_over_content(bad_rect.position, bad_rect):
			printerr("  rect degenerado nao pode aceitar pontos")
			return false

	var zero_uv: Vector2 = PostitCanvasMath.canvas_point_to_uv(Vector2(5.0, 5.0), Rect2())
	return _near_v(zero_uv, Vector2(PostitQuery.DEFAULT_POS_U, PostitQuery.DEFAULT_POS_V))


func test_is_point_over_content_inside_outside_and_invalid() -> bool:
	var rect: Rect2 = Rect2(Vector2(100.0, 50.0), Vector2(400.0, 200.0))
	if not PostitCanvasMath.is_point_over_content(Vector2(300.0, 150.0), rect):
		printerr("  centro deveria estar sobre a pagina")
		return false
	if not PostitCanvasMath.is_point_over_content(Vector2(100.0, 50.0), rect):
		printerr("  canto superior esquerdo deveria estar sobre a pagina")
		return false
	if not PostitCanvasMath.is_point_over_content(Vector2(500.0, 250.0), rect):
		printerr("  canto inferior direito deveria estar sobre a pagina")
		return false
	var outside_points: Array[Vector2] = [
		Vector2(99.0, 150.0),
		Vector2(501.0, 150.0),
		Vector2(300.0, 49.0),
		Vector2(300.0, 251.0),
		Vector2(-10.0, -10.0),
	]
	for outside: Vector2 in outside_points:
		if PostitCanvasMath.is_point_over_content(outside, rect):
			printerr("  ponto %s deveria estar fora" % outside)
			return false
	return true


func test_compute_note_rect_center_corners_and_edge_overhang() -> bool:
	var rect: Rect2 = Rect2(Vector2(100.0, 50.0), Vector2(400.0, 300.0))
	var overhang: float = PostitCanvasMath.EDGE_OVERHANG_PX

	var center_rect: Rect2 = PostitCanvasMath.compute_note_rect(Vector2(0.5, 0.5), rect, NOTE)
	if not _near_v(center_rect.get_center(), rect.get_center()) or not _near_v(center_rect.size, NOTE):
		printerr("  nota central deveria ficar centrada: %s" % center_rect)
		return false

	var bottom_left: Rect2 = PostitCanvasMath.compute_note_rect(Vector2(0.0, 1.0), rect, NOTE)
	var expected_bl: Vector2 = Vector2(rect.position.x, rect.end.y - NOTE.y)
	if not _near_v(bottom_left.position, expected_bl):
		printerr("  canto inferior esquerdo incoerente: %s" % bottom_left)
		return false

	var top_left: Rect2 = PostitCanvasMath.compute_note_rect(Vector2(0.0, 0.0), rect, NOTE)
	if not _near_v(top_left.position, Vector2(rect.position.x, rect.position.y - overhang)):
		printerr("  aba superior deveria sobressair: %s" % top_left)
		return false

	var top_right: Rect2 = PostitCanvasMath.compute_note_rect(Vector2(1.0, 0.0), rect, NOTE)
	if not _near_v(top_right.position, Vector2(rect.end.x - NOTE.x, rect.position.y - overhang)):
		printerr("  aba superior direita incoerente: %s" % top_right)
		return false

	var right_mid: Rect2 = PostitCanvasMath.compute_note_rect(Vector2(1.0, 0.5), rect, NOTE)
	var expected_right: Vector2 = Vector2(rect.end.x - NOTE.x + overhang, rect.get_center().y - NOTE.y * 0.5)
	if not _near_v(right_mid.position, expected_right):
		printerr("  aba direita deveria sobressair: %s" % right_mid)
		return false

	var bottom_right: Rect2 = PostitCanvasMath.compute_note_rect(Vector2(0.7, 1.0), rect, NOTE)
	if bottom_right.end.y > rect.end.y + EPS or bottom_right.position.y < rect.position.y - EPS:
		printerr("  nota inferior deveria permanecer dentro da pagina: %s" % bottom_right)
		return false

	var out_uv: Rect2 = PostitCanvasMath.compute_note_rect(Vector2(-4.0, 3.0), rect, NOTE)
	if not _near_v(out_uv.position, Vector2(rect.position.x, rect.end.y - NOTE.y)):
		printerr("  uv fora do intervalo deveria ser clampado: %s" % out_uv)
		return false

	var invalid: Rect2 = PostitCanvasMath.compute_note_rect(Vector2(0.5, 0.5), Rect2(Vector2(5.0, 5.0), Vector2.ZERO), NOTE)
	return is_finite(invalid.position.x) and is_finite(invalid.position.y) and _near_v(invalid.size, NOTE)
