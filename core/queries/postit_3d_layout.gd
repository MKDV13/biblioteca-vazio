class_name Postit3DLayout
extends RefCounted

const ROUGHNESS: float = 0.88
const EMISSION_ENERGY: float = 0.15

const COLOR_ALBEDO: Dictionary = {
	"yellow": Color(0.96, 0.82, 0.30, 1.0),
	"pink": Color(0.92, 0.46, 0.60, 1.0),
	"blue": Color(0.44, 0.65, 0.92, 1.0),
	"green": Color(0.50, 0.80, 0.48, 1.0),
	"white": Color(0.93, 0.91, 0.85, 1.0),
}
const COLOR_EMISSION: Dictionary = {
	"yellow": Color(0.98, 0.84, 0.34, 1.0),
	"pink": Color(0.94, 0.50, 0.64, 1.0),
	"blue": Color(0.48, 0.68, 0.94, 1.0),
	"green": Color(0.54, 0.82, 0.52, 1.0),
	"white": Color(0.95, 0.93, 0.88, 1.0),
}

# Aba compartilhada (1 único BoxMesh): fina em X, comprida em Y, larga em Z.
const TAB_THICKNESS: float = 0.004
const TAB_LENGTH: float = 0.036
const TAB_WIDTH: float = 0.052
const TAB_SIZE: Vector3 = Vector3(TAB_THICKNESS, TAB_LENGTH, TAB_WIDTH)
const TAB_OVERLAP: float = 0.010
const TAB_LANE_SPACING: float = 0.062
const TAB_MICRO_STEP: float = 0.0006
const SHELF_TAB_LANES: int = 3
const DESK_TAB_LANES: int = 5
const SHELF_FRONT_TOP_MARGIN: float = 0.020

const SHELF_TOP_TAB_ROTATION: Vector3 = Vector3(0.0, 0.0, 0.0)
const SHELF_FRONT_TAB_ROTATION: Vector3 = Vector3(PI * 0.5, 0.0, 0.0)
const DESK_TAB_ROTATION: Vector3 = Vector3(0.0, 0.0, PI * 0.5)

# Nota sobre a folha aberta (1 único BoxMesh fino).
const NOTE_SIZE: Vector3 = Vector3(0.05, 0.0012, 0.05)
const NOTE_BASE_Y: float = 0.0010
const NOTE_STACK_STEP: float = 0.0016
const NOTE_EDGE_OVERHANG: float = 0.012


static func get_color_albedo(color: String) -> Color:
	return COLOR_ALBEDO[PostitQuery.normalize_color(color)] as Color


static func get_color_emission(color: String) -> Color:
	return COLOR_EMISSION[PostitQuery.normalize_color(color)] as Color


static func is_shelf_top_edge(edge: String) -> bool:
	return edge.strip_edges().to_lower() == "top"


static func compute_shelf_tab_local_rotation(edge: String) -> Vector3:
	return SHELF_TOP_TAB_ROTATION if is_shelf_top_edge(edge) else SHELF_FRONT_TAB_ROTATION


static func compute_shelf_tab_local_pos(
	book_size: Vector3,
	page_ratio: float,
	edge: String,
	tab_index: int
) -> Vector3:
	var ratio: float = clampf(page_ratio, 0.0, 1.0)
	var safe_index: int = maxi(tab_index, 0)
	var lane: int = safe_index % SHELF_TAB_LANES
	var repeat: int = floori(float(safe_index) / float(SHELF_TAB_LANES))

	var half_w: float = book_size.x * 0.5
	var half_h: float = book_size.y * 0.5
	var half_d: float = book_size.z * 0.5
	var half_t: float = TAB_THICKNESS * 0.5

	var min_x: float = -half_w + half_t
	var max_x: float = half_w - half_t
	if min_x > max_x:
		min_x = 0.0
		max_x = 0.0
	var micro_dir: float = 1.0 if ratio < 0.5 else -1.0
	var pos_x: float = clampf(
		lerpf(min_x, max_x, ratio) + micro_dir * float(repeat) * TAB_MICRO_STEP,
		min_x,
		max_x
	)

	if is_shelf_top_edge(edge):
		var lane_z: float = _lane_offset(lane) * TAB_LANE_SPACING
		var max_z: float = maxf(half_d - TAB_WIDTH * 0.5, 0.0)
		return Vector3(
			pos_x,
			half_h + TAB_LENGTH * 0.5 - TAB_OVERLAP,
			clampf(lane_z, -max_z, max_z)
		)

	var front_y: float = half_h - SHELF_FRONT_TOP_MARGIN - TAB_WIDTH * 0.5 - float(lane) * TAB_LANE_SPACING
	var min_y: float = -half_h + TAB_WIDTH * 0.5
	var max_y: float = maxf(half_h - TAB_WIDTH * 0.5, min_y)
	return Vector3(
		pos_x,
		clampf(front_y, min_y, max_y),
		-half_d - TAB_LENGTH * 0.5 + TAB_OVERLAP
	)


static func compute_desk_page_local_pos(
	page_size: Vector2,
	u: float,
	v: float,
	stack_index: int
) -> Vector3:
	var clamped: Vector2 = PostitQuery.clamp_pos(u, v)
	return Vector3(
		(clamped.x - 0.5) * page_size.x,
		NOTE_BASE_Y + float(maxi(stack_index, 0)) * NOTE_STACK_STEP,
		(clamped.y - 0.5) * page_size.y
	)


static func compute_desk_note_edge_offset(edge: String) -> Vector3:
	var clean: String = edge.strip_edges().to_lower()
	if clean == "top":
		return Vector3(0.0, 0.0, -NOTE_EDGE_OVERHANG)
	if clean == "right":
		return Vector3(NOTE_EDGE_OVERHANG, 0.0, 0.0)
	return Vector3.ZERO


static func compute_desk_side_tab_local_pos(
	block_size: Vector3,
	page_ratio: float,
	side: String,
	tab_index: int
) -> Vector3:
	var ratio: float = clampf(page_ratio, 0.0, 1.0)
	var safe_index: int = maxi(tab_index, 0)
	var lane: int = safe_index % DESK_TAB_LANES
	var repeat: int = floori(float(safe_index) / float(DESK_TAB_LANES))
	var is_left: bool = side.strip_edges().to_lower() == "left"

	var half_x: float = block_size.x * 0.5
	var half_y: float = block_size.y * 0.5
	var half_z: float = block_size.z * 0.5
	var half_t: float = TAB_THICKNESS * 0.5

	var bottom_y: float = -half_y + half_t
	var top_y: float = maxf(half_y - half_t, bottom_y)
	# Pilha esquerda: páginas antigas embaixo. Pilha direita: páginas seguintes mais fundas.
	var stack_ratio: float = ratio if is_left else 1.0 - ratio
	var micro_dir: float = 1.0 if stack_ratio < 0.5 else -1.0
	var pos_y: float = clampf(
		lerpf(bottom_y, top_y, stack_ratio) + micro_dir * float(repeat) * TAB_MICRO_STEP,
		bottom_y,
		top_y
	)

	var reach_x: float = half_x + TAB_LENGTH * 0.5 - TAB_OVERLAP
	var max_z: float = maxf(half_z - TAB_WIDTH * 0.5, 0.0)
	var lane_z: float = clampf(_lane_offset(lane) * TAB_LANE_SPACING, -max_z, max_z)
	return Vector3(-reach_x if is_left else reach_x, pos_y, lane_z)


# Ordem das pistas: 0, +1, -1, +2, -2 ... (centro primeiro, depois alternando).
static func _lane_offset(lane: int) -> float:
	if lane <= 0:
		return 0.0
	var step: int = floori(float(lane + 1) / 2.0)
	return float(step) if lane % 2 == 1 else -float(step)
