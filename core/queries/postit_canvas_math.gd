class_name PostitCanvasMath
extends RefCounted

const EDGE_OVERHANG_PX: float = 6.0


static func _has_valid_area(content_rect: Rect2) -> bool:
	return content_rect.size.x > 0.0 and content_rect.size.y > 0.0


static func canvas_point_to_uv(point: Vector2, content_rect: Rect2) -> Vector2:
	var u: float = PostitQuery.DEFAULT_POS_U
	var v: float = PostitQuery.DEFAULT_POS_V
	if content_rect.size.x > 0.0:
		u = (point.x - content_rect.position.x) / content_rect.size.x
	if content_rect.size.y > 0.0:
		v = (point.y - content_rect.position.y) / content_rect.size.y
	return PostitQuery.clamp_pos(u, v)


static func uv_to_canvas_point(uv: Vector2, content_rect: Rect2) -> Vector2:
	var clamped: Vector2 = PostitQuery.clamp_pos(uv.x, uv.y)
	var safe_size: Vector2 = Vector2(
		maxf(content_rect.size.x, 0.0),
		maxf(content_rect.size.y, 0.0)
	)
	return content_rect.position + clamped * safe_size


static func is_point_over_content(point: Vector2, content_rect: Rect2) -> bool:
	if not _has_valid_area(content_rect):
		return false
	var end_point: Vector2 = content_rect.end
	return (
		point.x >= content_rect.position.x
		and point.x <= end_point.x
		and point.y >= content_rect.position.y
		and point.y <= end_point.y
	)


static func compute_note_rect(uv: Vector2, content_rect: Rect2, note_size: Vector2) -> Rect2:
	var safe_note: Vector2 = Vector2(maxf(note_size.x, 0.0), maxf(note_size.y, 0.0))
	if not _has_valid_area(content_rect):
		return Rect2(content_rect.position, safe_note)

	var clamped_uv: Vector2 = PostitQuery.clamp_pos(uv.x, uv.y)
	var center: Vector2 = uv_to_canvas_point(clamped_uv, content_rect)
	var top_left: Vector2 = center - safe_note * 0.5
	var max_pos: Vector2 = content_rect.end - safe_note
	top_left.x = clampf(top_left.x, content_rect.position.x, maxf(max_pos.x, content_rect.position.x))
	top_left.y = clampf(top_left.y, content_rect.position.y, maxf(max_pos.y, content_rect.position.y))

	var edge: String = PostitQuery.infer_edge(clamped_uv.x, clamped_uv.y)
	if edge == "top":
		top_left.y = content_rect.position.y - EDGE_OVERHANG_PX
	elif edge == "right":
		top_left.x = content_rect.end.x - safe_note.x + EDGE_OVERHANG_PX

	return Rect2(top_left, safe_note)
