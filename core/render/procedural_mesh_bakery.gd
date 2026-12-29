class_name ProceduralMeshBakery
extends RefCounted

const UV_WORLD_SCALE: float = 1.15
const DESK_PLANK_GAP: float = 0.003
const DESK_MIN_PLANKS: int = 4
const DESK_MAX_PLANKS: int = 8
const SHELF_MAX_BOARDS: int = 8
const LAMP_MIN_SEGMENTS: int = 10
const LAMP_MAX_SEGMENTS: int = 20

const BOOK_MAX_RIBS: int = 5
const BOOK_SPINE_SEGMENTS: int = 6
const BOOK_FORE_EDGE_SEGMENTS: int = 4
const OPEN_BOOK_MIN_SEGMENTS: int = 4
const OPEN_BOOK_MAX_SEGMENTS: int = 14
const OPEN_PAGE_ARCH_PEAK_U: float = 0.44


static func get_triangle_count(mesh: ArrayMesh) -> int:
	if mesh == null or mesh.get_surface_count() <= 0:
		return 0
	var total: int = 0
	for surf_idx: int in range(mesh.get_surface_count()):
		var arrays: Array = mesh.surface_get_arrays(surf_idx)
		if arrays.size() <= Mesh.ARRAY_INDEX:
			continue
		var indices_var: Variant = arrays[Mesh.ARRAY_INDEX]
		if indices_var is PackedInt32Array and not (indices_var as PackedInt32Array).is_empty():
			total += (indices_var as PackedInt32Array).size() / 3
		else:
			var verts_var: Variant = arrays[Mesh.ARRAY_VERTEX]
			if verts_var is PackedVector3Array:
				total += (verts_var as PackedVector3Array).size() / 3
	return total


static func build_desk_wood_mesh(
	top_size: Vector3,
	leg_height: float,
	leg_thickness: float = 0.075,
	apron_height: float = 0.085,
	plank_count: int = 6,
	seed_val: int = 501
) -> ArrayMesh:
	var safe_top_w: float = maxf(top_size.x, 0.30)
	var safe_top_h: float = maxf(top_size.y, 0.020)
	var safe_top_d: float = maxf(top_size.z, 0.25)
	var safe_leg_h: float = maxf(leg_height, 0.15)
	var safe_leg_t: float = clampf(leg_thickness, 0.025, minf(safe_top_w, safe_top_d) * 0.22)
	var safe_apron_h: float = clampf(apron_height, 0.020, safe_leg_h * 0.55)
	var safe_planks: int = clampi(plank_count, DESK_MIN_PLANKS, DESK_MAX_PLANKS)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var plank_gap: float = minf(DESK_PLANK_GAP, safe_top_d * 0.02)
	var total_gaps: float = plank_gap * float(safe_planks - 1)
	var plank_depth: float = (safe_top_d - total_gaps) / float(safe_planks)
	var plank_bevel: float = minf(0.0045, minf(safe_top_h * 0.22, plank_depth * 0.18))

	# 1. Tábuas longitudinais do tampo (face superior plana em y = leg_height + top_size.y)
	var z_cursor: float = -safe_top_d * 0.5
	for p_idx: int in range(safe_planks):
		var z_center: float = z_cursor + plank_depth * 0.5
		z_cursor += plank_depth + plank_gap

		var plank_shade: float = lerpf(0.93, 1.0, _hash_unit(p_idx, 1, seed_val))
		var top_ao: float = plank_shade
		var bottom_ao: float = 0.56 * plank_shade
		var seam_ao: float = 0.46 * plank_shade
		var is_outer_neg_z: bool = (p_idx == 0)
		var is_outer_pos_z: bool = (p_idx == safe_planks - 1)

		var ao_cfg: Dictionary = {
			"top": top_ao,
			"bottom": bottom_ao,
			"left": 0.90 * plank_shade,
			"right": 0.90 * plank_shade,
			"front": (0.92 * plank_shade) if is_outer_neg_z else seam_ao,
			"back": (0.92 * plank_shade) if is_outer_pos_z else seam_ao,
			"bevel_top": 0.88 * plank_shade,
			"bevel_bottom": 0.48 * plank_shade,
		}
		var plank_uv_off: Vector2 = _make_uv_offset(p_idx, 11, seed_val)
		_add_beveled_box(
			st,
			Vector3(0.0, safe_leg_h + safe_top_h * 0.5, z_center),
			Vector3(safe_top_w, safe_top_h, plank_depth),
			plank_bevel,
			0,
			ao_cfg,
			plank_uv_off
		)

	# 2. Sub-placa escura rebaixada fechando o fundo das frestas (evita vazamento de luz)
	var sub_h: float = minf(safe_top_h * 0.42, 0.014)
	var sub_y_center: float = safe_leg_h + sub_h * 0.5 + 0.001
	_add_simple_box(
		st,
		Vector3(0.0, sub_y_center, 0.0),
		Vector3(safe_top_w - plank_bevel * 2.5, sub_h, safe_top_d - plank_bevel * 2.5),
		0,
		0.34,
		0.38,
		Vector2(0.17, 0.29)
	)

	# 3. Quatro pés chanfrados (base em y = 0.0, topo em y = safe_leg_h)
	var inset_x: float = minf(0.075, safe_top_w * 0.12)
	var inset_z: float = minf(0.065, safe_top_d * 0.14)
	var leg_x: float = maxf(safe_top_w * 0.5 - inset_x - safe_leg_t * 0.5, safe_leg_t * 0.6)
	var leg_z: float = maxf(safe_top_d * 0.5 - inset_z - safe_leg_t * 0.5, safe_leg_t * 0.6)
	var leg_bevel: float = minf(0.005, safe_leg_t * 0.16)
	var leg_ao: Dictionary = {
		"top": 0.44,
		"bottom": 0.46,
		"left": 0.84,
		"right": 0.84,
		"front": 0.86,
		"back": 0.80,
		"bevel_top": 0.48,
		"bevel_bottom": 0.48,
	}
	var leg_positions: Array[Vector3] = [
		Vector3(-leg_x, safe_leg_h * 0.5, -leg_z),
		Vector3(leg_x, safe_leg_h * 0.5, -leg_z),
		Vector3(-leg_x, safe_leg_h * 0.5, leg_z),
		Vector3(leg_x, safe_leg_h * 0.5, leg_z),
	]
	for leg_idx: int in range(leg_positions.size()):
		_add_beveled_box(
			st,
			leg_positions[leg_idx],
			Vector3(safe_leg_t, safe_leg_h, safe_leg_t),
			leg_bevel,
			1,
			leg_ao,
			_make_uv_offset(leg_idx + 20, 19, seed_val)
		)

	# 4. Saia / travessas (apron) sob o tampo ligando os 4 pés
	var apron_thick: float = clampf(safe_leg_t * 0.38, 0.016, 0.032)
	var apron_y: float = safe_leg_h - safe_apron_h * 0.5
	var apron_bevel: float = minf(0.0035, apron_thick * 0.22)
	var apron_span_x: float = maxf(leg_x * 2.0 - safe_leg_t * 0.85, 0.05)
	var apron_span_z: float = maxf(leg_z * 2.0 - safe_leg_t * 0.85, 0.05)

	var apron_ao: Dictionary = {
		"top": 0.40,
		"bottom": 0.64,
		"left": 0.50,
		"right": 0.50,
		"front": 0.74,
		"back": 0.66,
		"bevel_top": 0.44,
		"bevel_bottom": 0.70,
	}
	_add_beveled_box(st, Vector3(0.0, apron_y, -leg_z), Vector3(apron_span_x, safe_apron_h, apron_thick), apron_bevel, 0, apron_ao, _make_uv_offset(30, 23, seed_val))
	_add_beveled_box(st, Vector3(0.0, apron_y, leg_z), Vector3(apron_span_x, safe_apron_h, apron_thick), apron_bevel, 0, apron_ao, _make_uv_offset(31, 23, seed_val))
	_add_beveled_box(st, Vector3(-leg_x, apron_y, 0.0), Vector3(apron_thick, safe_apron_h, apron_span_z), apron_bevel, 2, apron_ao, _make_uv_offset(32, 23, seed_val))
	_add_beveled_box(st, Vector3(leg_x, apron_y, 0.0), Vector3(apron_thick, safe_apron_h, apron_span_z), apron_bevel, 2, apron_ao, _make_uv_offset(33, 23, seed_val))

	return _finalize_surface(st)


static func compute_shelf_level_surface_y(
	level_index: int,
	level_count: int,
	total_height: float,
	frame_thickness: float
) -> float:
	var safe_levels: int = maxi(level_count, 1)
	var safe_h: float = maxf(total_height, 0.45)
	var safe_ft: float = clampf(frame_thickness, 0.014, safe_h * 0.20)
	var safe_idx: int = clampi(level_index, 0, safe_levels - 1)
	var usable_height: float = maxf(safe_h - safe_ft * 2.0, 0.10)
	var band_height: float = usable_height / float(safe_levels)
	return safe_ft + float(safe_idx) * band_height


static func build_shelf_wood_mesh(
	width: float,
	height: float,
	depth: float,
	shelf_y_positions: PackedFloat32Array,
	board_thickness: float = 0.032,
	side_thickness: float = 0.036,
	back_thickness: float = 0.016,
	bevel: float = 0.004,
	positions_are_top_surface: bool = true
) -> ArrayMesh:
	var safe_w: float = maxf(width, 0.35)
	var safe_h: float = maxf(height, 0.45)
	var safe_d: float = maxf(depth, 0.16)
	var safe_board_t: float = clampf(board_thickness, 0.012, safe_h * 0.12)
	var safe_side_t: float = clampf(side_thickness, 0.014, safe_w * 0.15)
	var safe_back_t: float = clampf(back_thickness, 0.008, safe_d * 0.20)
	var safe_bevel: float = clampf(bevel, 0.001, minf(safe_board_t, safe_side_t) * 0.25)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var inner_w: float = maxf(safe_w - safe_side_t * 2.0, 0.08)
	var inner_d: float = maxf(safe_d - safe_back_t, 0.08)
	var base_h: float = safe_side_t
	var top_h: float = safe_side_t
	var side_h: float = maxf(safe_h - base_h - top_h, 0.08)
	var side_center_y: float = base_h + side_h * 0.5
	var side_x: float = safe_w * 0.5 - safe_side_t * 0.5
	var shelf_seed: int = 709

	# 1. Base / rodapé (y = 0.0 .. base_h)
	var base_ao: Dictionary = {
		"top": 0.78,
		"bottom": 0.40,
		"left": 0.76,
		"right": 0.76,
		"front": 0.94,
		"back": 0.48,
		"bevel_top": 0.88,
		"bevel_bottom": 0.44,
	}
	_add_beveled_box(
		st,
		Vector3(0.0, base_h * 0.5, 0.0),
		Vector3(safe_w, base_h, safe_d),
		safe_bevel,
		0,
		base_ao,
		_make_uv_offset(0, 7, shelf_seed)
	)

	# 2. Tampo superior / cornija discreta (y = safe_h - top_h .. safe_h)
	var top_ao: Dictionary = {
		"top": 0.94,
		"bottom": 0.46,
		"left": 0.86,
		"right": 0.86,
		"front": 0.98,
		"back": 0.50,
		"bevel_top": 0.98,
		"bevel_bottom": 0.52,
	}
	_add_beveled_box(
		st,
		Vector3(0.0, safe_h - top_h * 0.5, 0.0),
		Vector3(safe_w, top_h, safe_d),
		safe_bevel,
		0,
		top_ao,
		_make_uv_offset(1, 7, shelf_seed)
	)

	# 3. Laterais esquerda e direita chanfradas
	var left_side_ao: Dictionary = {
		"top": 0.48,
		"bottom": 0.44,
		"left": 0.88,
		"right": 0.56,
		"front": 0.96,
		"back": 0.46,
		"bevel_top": 0.54,
		"bevel_bottom": 0.50,
	}
	var right_side_ao: Dictionary = {
		"top": 0.48,
		"bottom": 0.44,
		"left": 0.56,
		"right": 0.88,
		"front": 0.96,
		"back": 0.46,
		"bevel_top": 0.54,
		"bevel_bottom": 0.50,
	}
	_add_beveled_box(st, Vector3(-side_x, side_center_y, 0.0), Vector3(safe_side_t, side_h, safe_d), safe_bevel, 1, left_side_ao, _make_uv_offset(2, 13, shelf_seed))
	_add_beveled_box(st, Vector3(side_x, side_center_y, 0.0), Vector3(safe_side_t, side_h, safe_d), safe_bevel, 1, right_side_ao, _make_uv_offset(3, 13, shelf_seed))

	# 4. Fundo fechado + 2 ripas verticais sutis na face traseira interna (AO nos cantos)
	var back_z: float = safe_d * 0.5 - safe_back_t * 0.5
	_add_simple_box(
		st,
		Vector3(0.0, side_center_y, back_z),
		Vector3(inner_w, side_h, safe_back_t),
		1,
		0.42,
		0.56,
		_make_uv_offset(4, 17, shelf_seed)
	)

	var batten_w: float = minf(0.038, inner_w * 0.08)
	var batten_d: float = minf(0.008, inner_d * 0.05)
	var batten_z: float = safe_d * 0.5 - safe_back_t - batten_d * 0.5
	for b_idx: int in [-1, 1]:
		var bx: float = float(b_idx) * inner_w * 0.28
		_add_simple_box(
			st,
			Vector3(bx, side_center_y, batten_z),
			Vector3(batten_w, side_h - 0.01, batten_d),
			1,
			0.44,
			0.62,
			_make_uv_offset(5 + b_idx, 17, shelf_seed)
		)

	# 5. Prateleiras horizontais chanfradas exatamente nas alturas pedidas
	var board_count: int = mini(shelf_y_positions.size(), SHELF_MAX_BOARDS)
	var min_board_y: float = base_h + safe_board_t * 0.5 + 0.005
	var max_board_y: float = safe_h - top_h - safe_board_t * 0.5 - 0.005
	var board_z_center: float = -safe_back_t * 0.5
	var board_depth: float = maxf(inner_d - 0.006, 0.06)

	var shelf_ao: Dictionary = {
		"top": 0.80,
		"bottom": 0.44,
		"left": 0.42,
		"right": 0.42,
		"front": 0.96,
		"back": 0.40,
		"bevel_top": 0.94,
		"bevel_bottom": 0.54,
	}

	for idx: int in range(board_count):
		var raw_y: float = shelf_y_positions[idx]
		if is_nan(raw_y) or is_inf(raw_y):
			continue
		var board_center_y: float = (raw_y - safe_board_t * 0.5) if positions_are_top_surface else raw_y
		if board_center_y < min_board_y or board_center_y > max_board_y:
			continue
		_add_beveled_box(
			st,
			Vector3(0.0, board_center_y, board_z_center),
			Vector3(inner_w, safe_board_t, board_depth),
			safe_bevel,
			0,
			shelf_ao,
			_make_uv_offset(10 + idx, 29, shelf_seed)
		)

	return _finalize_surface(st)


static func build_lamp_metal_mesh(
	base_radius: float = 0.115,
	base_height: float = 0.036,
	stem_height: float = 0.34,
	shade_height: float = 0.145,
	shade_bottom_radius: float = 0.145,
	shade_top_radius: float = 0.065,
	radial_segments: int = 16
) -> ArrayMesh:
	var safe_base_r: float = maxf(base_radius, 0.04)
	var safe_base_h: float = maxf(base_height, 0.012)
	var safe_stem_h: float = maxf(stem_height, 0.08)
	var safe_shade_h: float = maxf(shade_height, 0.05)
	var safe_shade_bot_r: float = maxf(shade_bottom_radius, 0.05)
	var safe_shade_top_r: float = clampf(shade_top_radius, 0.025, safe_shade_bot_r * 0.92)
	var segs: int = clampi(radial_segments, LAMP_MIN_SEGMENTS, LAMP_MAX_SEGMENTS)

	var stem_r: float = clampf(safe_base_r * 0.14, 0.010, 0.024)
	var collar_r: float = minf(stem_r * 1.55, safe_base_r * 0.72)
	var rim_thick: float = clampf(safe_shade_bot_r * 0.045, 0.004, 0.010)

	var y0: float = 0.0
	var y_base_side: float = safe_base_h * 0.58
	var y_base_top: float = safe_base_h
	var y_collar_top: float = safe_base_h + minf(0.022, safe_stem_h * 0.14)
	var y_stem_top: float = safe_base_h + safe_stem_h
	var y_shade_bot: float = y_stem_top - safe_shade_h * 0.18
	var y_shade_top: float = y_shade_bot + safe_shade_h
	var top_bevel_h: float = minf(0.004, safe_shade_h * 0.10)
	var y_shade_outer_top: float = y_shade_top - top_bevel_h
	var y_inner_top: float = y_shade_top - maxf(rim_thick * 1.4, 0.008)

	var inner_bot_r: float = maxf(safe_shade_bot_r - rim_thick, stem_r + 0.008)
	var inner_top_r: float = maxf(safe_shade_top_r - rim_thick, stem_r + 0.004)
	var outer_mid_r: float = (safe_shade_top_r + safe_shade_bot_r) * 0.5
	var outer_mid_y: float = (y_shade_outer_top + y_shade_bot) * 0.5
	var inner_mid_r: float = (inner_top_r + inner_bot_r) * 0.5
	var inner_mid_y: float = (y_inner_top + y_shade_bot) * 0.5

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1. Base escalonada com grupos de suavização separados nas quebras de perfil
	_add_lathe_cap(st, safe_base_r, y0, segs, false, 0.48, 0.0)
	_add_lathe_strip(st, safe_base_r, y0, 0.56, 0.00, safe_base_r, y_base_side, 0.88, 0.06, segs, 1.0, 1)
	_add_lathe_strip(st, safe_base_r, y_base_side, 0.90, 0.06, safe_base_r * 0.86, y_base_top, 0.94, 0.12, segs, 1.0, 2)
	_add_lathe_strip(st, safe_base_r * 0.86, y_base_top, 0.90, 0.12, collar_r, y_base_top, 0.54, 0.18, segs, 1.0, -1)

	# 2. Colarinho e haste cilíndrica contínua até o teto interno da cúpula
	_add_lathe_strip(st, collar_r, y_base_top, 0.52, 0.18, stem_r, y_collar_top, 0.80, 0.25, segs, 1.0, 3)
	_add_lathe_strip(st, stem_r, y_collar_top, 0.74, 0.25, stem_r, y_inner_top, 0.88, 0.54, segs, 1.0, 4)

	# 3. Tampa superior da cúpula (fechada por fora, aresta viva no encontro com o cone)
	_add_lathe_cap(st, safe_shade_top_r * 0.90, y_shade_top, segs, true, 0.94, 0.58)
	_add_lathe_strip(st, safe_shade_top_r * 0.90, y_shade_top, 0.94, 0.58, safe_shade_top_r, y_shade_outer_top, 0.90, 0.62, segs, 1.0, 5)

	# 4. Parede externa da cúpula (smooth group 6 compartilhado entre metade superior e inferior, normal PARA FORA)
	_add_lathe_strip(st, safe_shade_top_r, y_shade_outer_top, 0.90, 0.62, outer_mid_r, outer_mid_y, 0.95, 0.71, segs, 1.0, 6)
	_add_lathe_strip(st, outer_mid_r, outer_mid_y, 0.95, 0.71, safe_shade_bot_r, y_shade_bot, 0.98, 0.80, segs, 1.0, 6)

	# 5. Aro inferior plano (normal -Y, hard edge -1)
	_add_lathe_strip(st, safe_shade_bot_r, y_shade_bot, 0.80, 0.80, inner_bot_r, y_shade_bot, 0.72, 0.83, segs, -1.0, -1)

	# 6. Parede interna da cúpula (smooth group 7 compartilhado, normal PARA DENTRO)
	_add_lathe_strip(st, inner_bot_r, y_shade_bot, 0.74, 0.83, inner_mid_r, inner_mid_y, 0.58, 0.90, segs, -1.0, 7)
	_add_lathe_strip(st, inner_mid_r, inner_mid_y, 0.58, 0.90, inner_top_r, y_inner_top, 0.44, 0.96, segs, -1.0, 7)

	# 7. Teto interno da cúpula (normal -Y, interior livre para o nó emissivo do bulbo)
	_add_lathe_strip(st, inner_top_r, y_inner_top, 0.42, 0.96, stem_r, y_inner_top, 0.40, 1.00, segs, -1.0, -1)

	return _finalize_surface(st)


static func build_desk_lamp_parts(
	base_radius: float = 0.135,
	base_height: float = 0.042,
	stem_height: float = 0.440,
	shade_height: float = 0.155,
	shade_bottom_radius: float = 0.185,
	shade_top_radius: float = 0.082,
	radial_segments: int = 18
) -> Dictionary:
	var safe_base_r: float = maxf(base_radius, 0.05)
	var safe_base_h: float = maxf(base_height, 0.018)
	var safe_stem_h: float = maxf(stem_height, 0.12)
	var safe_shade_h: float = maxf(shade_height, 0.06)
	var safe_shade_bot_r: float = maxf(shade_bottom_radius, 0.06)
	var safe_shade_top_r: float = clampf(shade_top_radius, 0.03, safe_shade_bot_r * 0.88)
	var segs: int = clampi(radial_segments, 12, LAMP_MAX_SEGMENTS)

	var stem_r: float = clampf(safe_base_r * 0.11, 0.011, 0.018)
	var collar_r: float = minf(stem_r * 2.2, safe_base_r * 0.42)
	var y_shade_bot: float = safe_base_h + safe_stem_h - safe_shade_h * 0.18
	var y_shade_top: float = y_shade_bot + safe_shade_h
	var y_bulb: float = y_shade_bot + safe_shade_h * 0.42
	var total_h: float = y_shade_top + 0.040

	# --- 1. LATÃO ENVELHECIDO: base 3 degraus + haste torneada + soquete/aranha + cordinha + aros + finial ---
	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)

	# 1a. Base circular escalonada em 3 degraus suaves (y = 0.0 .. safe_base_h)
	var y_s1_top: float = safe_base_h * 0.36
	var y_s1_bevel: float = safe_base_h * 0.42
	var y_s2_top: float = safe_base_h * 0.70
	var y_s2_bevel: float = safe_base_h * 0.76
	var y_neck_top: float = safe_base_h + 0.020

	var r_s1_top: float = safe_base_r * 0.96
	var r_s2: float = safe_base_r * 0.78
	var r_s2_top: float = safe_base_r * 0.68
	var r_s3: float = safe_base_r * 0.44

	_add_lathe_cap(st_brass, safe_base_r, 0.0, segs, false, 0.46, 0.0)
	_add_lathe_strip(st_brass, safe_base_r, 0.0, 0.56, 0.00, r_s1_top, y_s1_top, 0.88, 0.04, segs, 1.0, 1)
	_add_lathe_strip(st_brass, r_s1_top, y_s1_top, 0.94, 0.04, r_s2, y_s1_bevel, 0.68, 0.08, segs, 1.0, -1)
	_add_lathe_strip(st_brass, r_s2, y_s1_bevel, 0.66, 0.08, r_s2_top, y_s2_top, 0.92, 0.13, segs, 1.0, 2)
	_add_lathe_strip(st_brass, r_s2_top, y_s2_top, 0.96, 0.13, r_s3, y_s2_bevel, 0.72, 0.17, segs, 1.0, -1)
	_add_lathe_strip(st_brass, r_s3, y_s2_bevel, 0.70, 0.17, collar_r, safe_base_h, 0.96, 0.21, segs, 1.0, 3)
	_add_lathe_strip(st_brass, collar_r, safe_base_h, 0.92, 0.21, stem_r, y_neck_top, 0.78, 0.26, segs, 1.0, 4)

	# 1b. Haste vertical torneada com 2 anéis decorativos discretos (mantém orçamento enxuto)
	var stem_segs: int = 12
	var y_knop1: float = safe_base_h + safe_stem_h * 0.22
	var knop1_h: float = 0.014
	var knop1_r: float = stem_r * 1.55
	var y_knop2: float = y_shade_bot - 0.036
	var knop2_h: float = 0.012
	var knop2_r: float = stem_r * 1.62
	var y_socket_bot: float = y_shade_bot - 0.014
	var y_socket_top: float = y_shade_bot + safe_shade_h * 0.38

	var y_k1_bot: float = maxf(y_knop1 - knop1_h, y_neck_top + 0.010)
	var y_k1_top: float = y_k1_bot + knop1_h * 2.0
	var y_k2_bot: float = maxf(y_knop2 - knop2_h, y_k1_top + 0.015)
	var y_k2_top: float = minf(y_k2_bot + knop2_h * 2.0, y_socket_bot - 0.004)

	# Haste inferior
	_add_lathe_strip(st_brass, stem_r, y_neck_top, 0.74, 0.26, stem_r, y_k1_bot, 0.80, 0.34, stem_segs, 1.0, 5)
	# Anel decorativo 1 (perfil abaulado em 4 faixas)
	_add_lathe_strip(st_brass, stem_r, y_k1_bot, 0.72, 0.34, knop1_r * 0.90, y_k1_bot + knop1_h * 0.45, 0.94, 0.36, stem_segs, 1.0, 6)
	_add_lathe_strip(st_brass, knop1_r * 0.90, y_k1_bot + knop1_h * 0.45, 0.94, 0.36, knop1_r, y_k1_bot + knop1_h, 1.00, 0.38, stem_segs, 1.0, 6)
	_add_lathe_strip(st_brass, knop1_r, y_k1_bot + knop1_h, 1.00, 0.38, knop1_r * 0.90, y_k1_bot + knop1_h * 1.55, 0.92, 0.40, stem_segs, 1.0, 6)
	_add_lathe_strip(st_brass, knop1_r * 0.90, y_k1_bot + knop1_h * 1.55, 0.92, 0.40, stem_r, y_k1_top, 0.74, 0.42, stem_segs, 1.0, 6)
	# Haste intermediária
	_add_lathe_strip(st_brass, stem_r, y_k1_top, 0.78, 0.42, stem_r, y_k2_bot, 0.84, 0.56, stem_segs, 1.0, 5)
	# Anel decorativo 2 (sob o soquete)
	var k2_span: float = maxf(y_k2_top - y_k2_bot, 0.008)
	_add_lathe_strip(st_brass, stem_r, y_k2_bot, 0.72, 0.56, knop2_r * 0.90, y_k2_bot + k2_span * 0.25, 0.94, 0.58, stem_segs, 1.0, 7)
	_add_lathe_strip(st_brass, knop2_r * 0.90, y_k2_bot + k2_span * 0.25, 0.94, 0.58, knop2_r, y_k2_bot + k2_span * 0.50, 1.00, 0.60, stem_segs, 1.0, 7)
	_add_lathe_strip(st_brass, knop2_r, y_k2_bot + k2_span * 0.50, 1.00, 0.60, knop2_r * 0.90, y_k2_bot + k2_span * 0.75, 0.92, 0.62, stem_segs, 1.0, 7)
	_add_lathe_strip(st_brass, knop2_r * 0.90, y_k2_bot + k2_span * 0.75, 0.92, 0.62, stem_r, y_k2_top, 0.74, 0.64, stem_segs, 1.0, 7)
	# Trecho até o soquete
	_add_lathe_strip(st_brass, stem_r, y_k2_top, 0.76, 0.64, stem_r, y_socket_bot, 0.80, 0.66, stem_segs, 1.0, 5)

	# 1c. Soquete interno e aranha (3 hastes radiais ligando ao aro superior)
	var socket_r: float = stem_r * 1.85
	_add_lathe_strip(st_brass, stem_r, y_socket_bot, 0.68, 0.66, socket_r, y_socket_bot + 0.010, 0.86, 0.69, 12, 1.0, -1)
	_add_lathe_strip(st_brass, socket_r, y_socket_bot + 0.010, 0.86, 0.69, socket_r, y_socket_top, 0.92, 0.74, 12, 1.0, 8)
	_add_lathe_cap(st_brass, socket_r, y_socket_top, 12, true, 0.88, 0.74)

	var spider_y: float = y_shade_top - 0.010
	var spider_inner_r: float = 0.012
	var spider_outer_r: float = maxf(safe_shade_top_r - 0.004, 0.025)
	var spider_len: float = maxf(spider_outer_r - spider_inner_r, 0.015)
	var spider_mid_r: float = (spider_inner_r + spider_outer_r) * 0.5
	for arm_i: int in range(3):
		var arm_ang: float = float(arm_i) * (TAU / 3.0)
		var arm_xf: Transform3D = Transform3D(
			Basis(Vector3.UP, arm_ang),
			Vector3(cos(arm_ang) * spider_mid_r, spider_y, -sin(arm_ang) * spider_mid_r)
		)
		_add_transformed_simple_box(st_brass, arm_xf, Vector3.ZERO, Vector3(spider_len, 0.005, 0.005), 0, 0.72, 0.92)

	# 1d. Pino / cordinha de latão pendente sob a cúpula (lado frente-esquerda voltado ao leitor)
	var pull_xz: Vector2 = Vector2(-0.044, 0.052)
	var y_cord_top: float = y_shade_bot + 0.026
	var y_cord_bot: float = maxf(y_shade_bot - 0.048, 0.040)
	var y_drop_mid1: float = y_cord_bot - 0.008
	var y_drop_mid2: float = y_cord_bot - 0.015
	var y_drop_bot: float = y_cord_bot - 0.020
	_add_offset_lathe_strip(st_brass, pull_xz, 0.0022, y_cord_top, 0.78, 0.10, 0.0022, y_cord_bot, 0.88, 0.45, 6, 1.0, 9)
	_add_offset_lathe_strip(st_brass, pull_xz, 0.0022, y_cord_bot, 0.82, 0.45, 0.0068, y_drop_mid1, 0.96, 0.65, 8, 1.0, 10)
	_add_offset_lathe_strip(st_brass, pull_xz, 0.0068, y_drop_mid1, 0.96, 0.65, 0.0074, y_drop_mid2, 1.00, 0.82, 8, 1.0, 10)
	_add_offset_lathe_strip(st_brass, pull_xz, 0.0074, y_drop_mid2, 0.92, 0.82, 0.0045, y_drop_bot, 0.74, 0.95, 8, 1.0, 10)
	_add_offset_lathe_cap(st_brass, pull_xz, 0.0045, y_drop_bot, 8, false, 0.60, 0.98)

	# 1e. Aro inferior de acabamento em latão
	var bot_rim_out_r: float = safe_shade_bot_r + 0.0032
	var bot_rim_in_r: float = maxf(safe_shade_bot_r - 0.0065, stem_r + 0.02)
	var bot_rim_y0: float = y_shade_bot - 0.0035
	var bot_rim_y1: float = y_shade_bot + 0.0065
	_add_lathe_strip(st_brass, bot_rim_out_r, bot_rim_y0, 0.78, 0.76, bot_rim_out_r, bot_rim_y1, 0.98, 0.79, segs, 1.0, 11)
	_add_lathe_strip(st_brass, bot_rim_out_r, bot_rim_y1, 0.98, 0.79, bot_rim_in_r, bot_rim_y1, 0.82, 0.80, segs, 1.0, -1)
	_add_lathe_strip(st_brass, bot_rim_in_r, bot_rim_y1, 0.82, 0.80, bot_rim_in_r, bot_rim_y0, 0.66, 0.83, segs, -1.0, 11)
	_add_lathe_strip(st_brass, bot_rim_out_r, bot_rim_y0, 0.76, 0.83, bot_rim_in_r, bot_rim_y0, 0.66, 0.84, segs, -1.0, -1)

	# 1f. Aro superior, coroa e arremate (finial) de latão
	var top_rim_out_r: float = safe_shade_top_r + 0.0030
	var top_rim_y0: float = y_shade_top - 0.0060
	var top_rim_y1: float = y_shade_top + 0.0040
	var crown_y: float = y_shade_top + 0.0080
	_add_lathe_strip(st_brass, top_rim_out_r, top_rim_y0, 0.80, 0.84, top_rim_out_r, top_rim_y1, 0.98, 0.87, segs, 1.0, 12)
	_add_lathe_strip(st_brass, top_rim_out_r, top_rim_y1, 0.96, 0.87, 0.022, crown_y, 0.92, 0.90, segs, 1.0, -1)

	# Finial torneado (y_shade_top + 0.008 .. y_shade_top + 0.040)
	var f_segs: int = 10
	_add_lathe_strip(st_brass, 0.022, crown_y, 0.82, 0.90, 0.009, y_shade_top + 0.014, 0.76, 0.92, f_segs, 1.0, 13)
	_add_lathe_strip(st_brass, 0.009, y_shade_top + 0.014, 0.80, 0.92, 0.0165, y_shade_top + 0.024, 1.00, 0.95, f_segs, 1.0, 13)
	_add_lathe_strip(st_brass, 0.0165, y_shade_top + 0.024, 1.00, 0.95, 0.011, y_shade_top + 0.034, 0.90, 0.98, f_segs, 1.0, 13)
	_add_lathe_strip(st_brass, 0.011, y_shade_top + 0.034, 0.90, 0.98, 0.0035, total_h, 0.98, 1.00, f_segs, 1.0, 13)
	_add_lathe_cap(st_brass, 0.0035, total_h, f_segs, true, 0.98, 1.00)

	var brass_mesh: ArrayMesh = _finalize_surface(st_brass)
	brass_mesh.surface_set_name(0, "brass")

	# --- 2. CÚPULA EXTERNA (tecido plissado / vidro verde-biblioteca, normal PARA FORA) ---
	var y_s0: float = y_shade_bot + 0.0055
	var y_s3: float = y_shade_top - 0.0055
	var y_s1: float = lerpf(y_s0, y_s3, 1.0 / 3.0)
	var y_s2: float = lerpf(y_s0, y_s3, 2.0 / 3.0)
	var r_s0_out: float = safe_shade_bot_r
	var r_s1_out: float = lerpf(safe_shade_bot_r, safe_shade_top_r, 1.0 / 3.0) + 0.0045
	var r_s2_out: float = lerpf(safe_shade_bot_r, safe_shade_top_r, 2.0 / 3.0) + 0.0032
	var r_s3_out: float = safe_shade_top_r

	var st_outer: SurfaceTool = SurfaceTool.new()
	st_outer.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe_strip(st_outer, r_s0_out, y_s0, 0.84, 0.00, r_s1_out, y_s1, 0.98, 0.33, segs, 1.0, 1)
	_add_lathe_strip(st_outer, r_s1_out, y_s1, 0.98, 0.33, r_s2_out, y_s2, 0.96, 0.67, segs, 1.0, 1)
	_add_lathe_strip(st_outer, r_s2_out, y_s2, 0.96, 0.67, r_s3_out, y_s3, 0.86, 1.00, segs, 1.0, 1)
	var shade_outer_mesh: ArrayMesh = _finalize_surface(st_outer)
	shade_outer_mesh.surface_set_name(0, "shade_outer")

	# --- 3. FORRO INTERNO DA CÚPULA (normal PARA DENTRO, gradiente quente perto do bulbo) ---
	var shade_thick: float = 0.0050
	var r_s0_in: float = maxf(r_s0_out - shade_thick, stem_r + 0.015)
	var r_s1_in: float = maxf(r_s1_out - shade_thick, stem_r + 0.015)
	var r_s2_in: float = maxf(r_s2_out - shade_thick, stem_r + 0.012)
	var r_s3_in: float = maxf(r_s3_out - shade_thick, stem_r + 0.010)
	var c_in0: Color = Color(0.60, 0.52, 0.42, 1.0)
	var c_in1: Color = Color(0.80, 0.72, 0.58, 1.0)
	var c_in2: Color = Color(0.95, 0.88, 0.75, 1.0)
	var c_in3: Color = Color(1.00, 0.96, 0.88, 1.0)

	var st_inner: SurfaceTool = SurfaceTool.new()
	st_inner.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_colored_lathe_strip(st_inner, r_s0_in, y_s0, c_in0, 0.00, r_s1_in, y_s1, c_in1, 0.33, segs, -1.0, 1)
	_add_colored_lathe_strip(st_inner, r_s1_in, y_s1, c_in1, 0.33, r_s2_in, y_s2, c_in2, 0.67, segs, -1.0, 1)
	_add_colored_lathe_strip(st_inner, r_s2_in, y_s2, c_in2, 0.67, r_s3_in, y_s3, c_in3, 1.00, segs, -1.0, 1)
	# Refletor superior interno (normal -Y)
	_add_colored_lathe_strip(st_inner, r_s3_in, y_s3, c_in3, 0.95, 0.020, y_s3, c_in3, 1.00, segs, -1.0, -1)
	var shade_inner_mesh: ArrayMesh = _finalize_surface(st_inner)
	shade_inner_mesh.surface_set_name(0, "shade_inner")

	return {
		"brass_mesh": brass_mesh,
		"shade_outer_mesh": shade_outer_mesh,
		"shade_inner_mesh": shade_inner_mesh,
		"shade_bottom_y": y_shade_bot,
		"shade_top_y": y_shade_top,
		"bulb_y": y_bulb,
		"total_height": total_h,
	}


static func build_recent_desk_book_mesh(
	width: float = 0.206,
	length: float = 0.276,
	thickness: float = 0.036,
	rib_count: int = 3,
	with_ribbon: bool = true,
	seed_val: int = 811
) -> ArrayMesh:
	var safe_w: float = clampf(width, 0.10, 0.36)
	var safe_l: float = clampf(length, 0.14, 0.42)
	var safe_t: float = clampf(thickness, 0.018, 0.065)
	var safe_ribs: int = clampi(rib_count, 0, BOOK_MAX_RIBS)

	var hx: float = safe_w * 0.5
	var hz: float = safe_l * 0.5
	var board_t: float = clampf(safe_t * 0.105, 0.0026, 0.0046)
	var board_bevel: float = clampf(board_t * 0.22, 0.0005, 0.0010)
	var overhang: float = clampf(0.0036, 0.0025, 0.0045)
	var rib_h: float = clampf(safe_t * 0.045, 0.0010, 0.0020) if safe_ribs > 0 else 0.0
	var spine_arc_d: float = clampf(safe_t * 0.24, 0.004, 0.011)
	var hinge_w: float = clampf(safe_w * 0.028, 0.004, 0.007)

	var x_spine_apex: float = -hx + rib_h
	var x_spine_base: float = x_spine_apex + spine_arc_d
	var x_board_start: float = x_spine_base + hinge_w
	var board_w: float = maxf(hx - x_board_start, 0.03)
	var board_x_center: float = x_board_start + board_w * 0.5
	var hinge_depth: float = clampf(board_t * 0.38, 0.0008, 0.0016)
	var x_hinge_mid: float = (x_spine_base + x_board_start) * 0.5

	var jitter_u: float = (_hash_unit(0, 41, seed_val) - 0.5) * 0.06
	var jitter_v: float = (_hash_unit(1, 41, seed_val) - 0.5) * 0.06
	var top_uv_off: Vector2 = Vector2(0.50 + jitter_u, 0.50 + jitter_v)
	var bot_uv_off: Vector2 = Vector2(0.50 - jitter_u, 0.50 - jitter_v)

	# --- SUPERFÍCIE 0: CAPA SUPERIOR + CONTRACAPA INFERIOR + LOMBADA ARREDONDADA + NERVURAS ---
	var st_cover: SurfaceTool = SurfaceTool.new()
	st_cover.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_cover.set_smooth_group(-1)

	var top_board_ao: Dictionary = {
		"top": 0.96,
		"bottom": 0.44,
		"left": 0.52,
		"right": 0.92,
		"front": 0.92,
		"back": 0.92,
		"bevel_top": 0.94,
		"bevel_bottom": 0.62,
	}
	var bot_board_ao: Dictionary = {
		"top": 0.44,
		"bottom": 0.62,
		"left": 0.52,
		"right": 0.88,
		"front": 0.84,
		"back": 0.84,
		"bevel_top": 0.62,
		"bevel_bottom": 0.58,
	}
	# Contracapa inferior apoiada exatamente em y = 0.0
	_add_beveled_box(
		st_cover,
		Vector3(board_x_center, board_t * 0.5, 0.0),
		Vector3(board_w, board_t, safe_l),
		board_bevel,
		2,
		bot_board_ao,
		bot_uv_off
	)
	# Capa superior terminando exatamente em y = safe_t
	_add_beveled_box(
		st_cover,
		Vector3(board_x_center, safe_t - board_t * 0.5, 0.0),
		Vector3(board_w, board_t, safe_l),
		board_bevel,
		2,
		top_board_ao,
		top_uv_off
	)

	# Dobradiças ligando lombada às capas (face inferior sempre plana em y = 0.0)
	var c_hinge_out: Color = _gray(0.86)
	var c_hinge_in: Color = _gray(0.46)
	var y_groove: float = safe_t - hinge_depth
	var g_n1: Vector3 = Vector3(-hinge_depth, hinge_w * 0.5, 0.0).normalized()
	var g_n2: Vector3 = Vector3(hinge_depth, hinge_w * 0.5, 0.0).normalized()

	# Dobradiça superior (+Y) com sulco discreto
	_emit_quad(
		st_cover,
		Vector3(x_spine_base, safe_t, hz),
		Vector3(x_spine_base, safe_t, -hz),
		Vector3(x_hinge_mid, y_groove, -hz),
		Vector3(x_hinge_mid, y_groove, hz),
		Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(0.04, 1.0), Vector2(0.04, 0.0),
		c_hinge_out, c_hinge_out, c_hinge_in, c_hinge_in,
		g_n2, -1
	)
	_emit_quad(
		st_cover,
		Vector3(x_hinge_mid, y_groove, hz),
		Vector3(x_hinge_mid, y_groove, -hz),
		Vector3(x_board_start, safe_t, -hz),
		Vector3(x_board_start, safe_t, hz),
		Vector2(0.04, 0.0), Vector2(0.04, 1.0), Vector2(0.08, 1.0), Vector2(0.08, 0.0),
		c_hinge_in, c_hinge_in, c_hinge_out, c_hinge_out,
		g_n1, -1
	)
	# Fechamento frontal (-Z) e traseiro (+Z) da dobradiça superior
	_emit_quad(
		st_cover,
		Vector3(x_spine_base, safe_t - board_t, -hz),
		Vector3(x_board_start, safe_t - board_t, -hz),
		Vector3(x_board_start, safe_t, -hz),
		Vector3(x_spine_base, safe_t, -hz),
		Vector2(0.45, 0.45), Vector2(0.55, 0.45), Vector2(0.55, 0.55), Vector2(0.45, 0.55),
		c_hinge_in, c_hinge_in, c_hinge_out, c_hinge_out,
		Vector3(0.0, 0.0, -1.0), -1
	)
	_emit_quad(
		st_cover,
		Vector3(x_board_start, safe_t - board_t, hz),
		Vector3(x_spine_base, safe_t - board_t, hz),
		Vector3(x_spine_base, safe_t, hz),
		Vector3(x_board_start, safe_t, hz),
		Vector2(0.45, 0.45), Vector2(0.55, 0.45), Vector2(0.55, 0.55), Vector2(0.45, 0.55),
		c_hinge_in, c_hinge_in, c_hinge_out, c_hinge_out,
		Vector3(0.0, 0.0, 1.0), -1
	)

	# Dobradiça inferior (plana em y = 0.0)
	_add_simple_box(
		st_cover,
		Vector3(x_hinge_mid, board_t * 0.5, 0.0),
		Vector3(hinge_w, board_t, safe_l),
		2,
		0.48,
		0.66,
		bot_uv_off
	)

	# Lombada arredondada em -X (y de 0.0 a safe_t)
	var spine_segs: int = BOOK_SPINE_SEGMENTS
	var spine_xs: PackedFloat32Array = PackedFloat32Array()
	var spine_ys: PackedFloat32Array = PackedFloat32Array()
	var spine_us: PackedFloat32Array = PackedFloat32Array()
	spine_xs.resize(spine_segs + 1)
	spine_ys.resize(spine_segs + 1)
	spine_us.resize(spine_segs + 1)

	var hy_t: float = safe_t * 0.5
	for k: int in range(spine_segs + 1):
		var t: float = float(k) / float(spine_segs)
		var ang: float = -PI * 0.5 + t * PI
		spine_ys[k] = hy_t + sin(ang) * hy_t
		spine_xs[k] = x_spine_base - cos(ang) * spine_arc_d
		spine_us[k] = t

	var x_spine_inner: float = x_spine_base + 0.0005
	for s: int in range(spine_segs):
		var t0: float = float(s) / float(spine_segs)
		var t1: float = float(s + 1) / float(spine_segs)
		var x0: float = spine_xs[s]
		var y0: float = spine_ys[s]
		var x1: float = spine_xs[s + 1]
		var y1: float = spine_ys[s + 1]
		var am: float = -PI * 0.5 + (t0 + t1) * 0.5 * PI
		var spine_n: Vector3 = Vector3(-cos(am) * hy_t, sin(am) * spine_arc_d, 0.0).normalized()
		var c0: Color = _gray(lerpf(0.64, 0.98, sin(t0 * PI)))
		var c1: Color = _gray(lerpf(0.64, 0.98, sin(t1 * PI)))

		_emit_quad(
			st_cover,
			Vector3(x0, y0, hz),
			Vector3(x0, y0, -hz),
			Vector3(x1, y1, -hz),
			Vector3(x1, y1, hz),
			Vector2(spine_us[s], 0.0), Vector2(spine_us[s], 1.0), Vector2(spine_us[s + 1], 1.0), Vector2(spine_us[s + 1], 0.0),
			c0, c0, c1, c1,
			spine_n, 1
		)
		# Tampas -Z e +Z fechando a espessura da lombada
		var c_cap_in: Color = _gray(0.46)
		_emit_quad(
			st_cover,
			Vector3(x_spine_inner, y0, -hz),
			Vector3(x0, y0, -hz),
			Vector3(x1, y1, -hz),
			Vector3(x_spine_inner, y1, -hz),
			Vector2(0.45, t0), Vector2(0.55, t0), Vector2(0.55, t1), Vector2(0.45, t1),
			c_cap_in, c0, c1, c_cap_in,
			Vector3(0.0, 0.0, -1.0), -1
		)
		_emit_quad(
			st_cover,
			Vector3(x0, y0, hz),
			Vector3(x_spine_inner, y0, hz),
			Vector3(x_spine_inner, y1, hz),
			Vector3(x1, y1, hz),
			Vector2(0.45, t0), Vector2(0.55, t0), Vector2(0.55, t1), Vector2(0.45, t1),
			c0, c_cap_in, c_cap_in, c1,
			Vector3(0.0, 0.0, 1.0), -1
		)

	# Parede interna da lombada (fechamento estanque)
	_emit_quad(
		st_cover,
		Vector3(x_spine_inner, board_t, -hz),
		Vector3(x_spine_inner, safe_t - board_t, -hz),
		Vector3(x_spine_inner, safe_t - board_t, hz),
		Vector3(x_spine_inner, board_t, hz),
		Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.75, 0.75), Vector2(0.25, 0.75),
		_gray(0.42), _gray(0.42), _gray(0.42), _gray(0.42),
		Vector3.RIGHT, -1
	)

	# Nervuras em relevo (lift = 0 em y=0 e y=safe_t para nunca atravessar a mesa ou o livro de cima)
	if safe_ribs > 0:
		var rib_half_z: float = clampf(safe_l * 0.011, 0.0018, 0.0036)
		var rib_crest_z: float = rib_half_z * 0.45
		var usable_span_z: float = safe_l * 0.68
		var inv_safe_l: float = 1.0 / safe_l

		for r_idx: int in range(safe_ribs):
			var frac_z: float = 0.5 if safe_ribs == 1 else float(r_idx) / float(safe_ribs - 1)
			var z_rib: float = lerpf(-usable_span_z * 0.5, usable_span_z * 0.5, frac_z)
			var z0_root: float = z_rib - rib_half_z
			var z1_crest: float = z_rib - rib_crest_z
			var z2_crest: float = z_rib + rib_crest_z
			var z3_root: float = z_rib + rib_half_z

			var v0: float = clampf((z0_root + hz) * inv_safe_l, 0.0, 1.0)
			var v1: float = clampf((z1_crest + hz) * inv_safe_l, 0.0, 1.0)
			var v2: float = clampf((z2_crest + hz) * inv_safe_l, 0.0, 1.0)
			var v3: float = clampf((z3_root + hz) * inv_safe_l, 0.0, 1.0)

			for s: int in range(spine_segs):
				var t0: float = float(s) / float(spine_segs)
				var t1: float = float(s + 1) / float(spine_segs)
				var sx0: float = spine_xs[s]
				var sy0: float = spine_ys[s]
				var sx1: float = spine_xs[s + 1]
				var sy1: float = spine_ys[s + 1]
				var rx0: float = sx0 - sin(t0 * PI) * rib_h
				var rx1: float = sx1 - sin(t1 * PI) * rib_h

				var am: float = -PI * 0.5 + (t0 + t1) * 0.5 * PI
				var crest_n: Vector3 = Vector3(-cos(am) * hy_t, sin(am) * spine_arc_d, 0.0).normalized()
				var flank_neg_n: Vector3 = (crest_n + Vector3(0.0, 0.0, -0.85)).normalized()
				var flank_pos_n: Vector3 = (crest_n + Vector3(0.0, 0.0, 0.85)).normalized()
				var c_root: Color = _gray(0.68)
				var c_crest: Color = _gray(1.0)

				_emit_quad(
					st_cover,
					Vector3(sx0, sy0, z0_root), Vector3(rx0, sy0, z1_crest), Vector3(rx1, sy1, z1_crest), Vector3(sx1, sy1, z0_root),
					Vector2(t0, v0), Vector2(t0, v1), Vector2(t1, v1), Vector2(t1, v0),
					c_root, c_crest, c_crest, c_root, flank_neg_n, -1
				)
				_emit_quad(
					st_cover,
					Vector3(rx0, sy0, z1_crest), Vector3(rx0, sy0, z2_crest), Vector3(rx1, sy1, z2_crest), Vector3(rx1, sy1, z1_crest),
					Vector2(t0, v1), Vector2(t0, v2), Vector2(t1, v2), Vector2(t1, v1),
					c_crest, c_crest, c_crest, c_crest, crest_n, 2 + r_idx
				)
				_emit_quad(
					st_cover,
					Vector3(rx0, sy0, z2_crest), Vector3(sx0, sy0, z3_root), Vector3(sx1, sy1, z3_root), Vector3(rx1, sy1, z2_crest),
					Vector2(t0, v2), Vector2(t0, v3), Vector2(t1, v3), Vector2(t1, v2),
					c_crest, c_root, c_root, c_crest, flank_pos_n, -1
				)

	st_cover.generate_normals()
	st_cover.generate_tangents()
	st_cover.index()
	var mesh: ArrayMesh = st_cover.commit()
	mesh.surface_set_name(0, "cover")

	# --- SUPERFÍCIE 1: BLOCO DE PÁGINAS RECUADO (3-4 mm) SEM INTERPENETRAÇÃO ---
	var st_pages: SurfaceTool = SurfaceTool.new()
	st_pages.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_pages.set_smooth_group(-1)

	var p_y0: float = board_t + 0.0002
	var p_y1: float = safe_t - board_t - 0.0002
	var p_z0: float = -hz + overhang
	var p_z1: float = hz - overhang
	var p_x_back: float = x_spine_base + 0.0005
	var p_x_front: float = maxf(hx - overhang, p_x_back + 0.020)
	var concave_d: float = clampf(safe_t * 0.055, 0.0008, 0.0022)
	var fore_segs: int = BOOK_FORE_EDGE_SEGMENTS
	var leaf_uv_scale: float = 18.0
	var span_uv_scale: float = 4.0

	var py: PackedFloat32Array = PackedFloat32Array()
	var px_f: PackedFloat32Array = PackedFloat32Array()
	py.resize(fore_segs + 1)
	px_f.resize(fore_segs + 1)
	for k: int in range(fore_segs + 1):
		var t: float = float(k) / float(fore_segs)
		py[k] = lerpf(p_y0, p_y1, t)
		px_f[k] = p_x_front - sin(t * PI) * concave_d

	for s: int in range(fore_segs):
		var t0: float = float(s) / float(fore_segs)
		var t1: float = float(s + 1) / float(fore_segs)
		var y0: float = py[s]
		var xf0: float = px_f[s]
		var y1: float = py[s + 1]
		var xf1: float = px_f[s + 1]

		var ao0: float = lerpf(0.48, 0.98, sin(t0 * PI))
		var ao1: float = lerpf(0.48, 0.98, sin(t1 * PI))
		var ao_b0: float = ao0 * 0.68
		var ao_b1: float = ao1 * 0.68
		var v0: float = (y0 - p_y0) * leaf_uv_scale
		var v1: float = (y1 - p_y0) * leaf_uv_scale

		# Corte frontal (+X) côncavo
		var fore_n: Vector3 = Vector3(y1 - y0, -(xf1 - xf0), 0.0).normalized()
		if fore_n.x < 0.0:
			fore_n = -fore_n
		_emit_quad(
			st_pages,
			Vector3(xf0, y0, p_z0), Vector3(xf0, y0, p_z1), Vector3(xf1, y1, p_z1), Vector3(xf1, y1, p_z0),
			Vector2(p_z0 * span_uv_scale, v0), Vector2(p_z1 * span_uv_scale, v0), Vector2(p_z1 * span_uv_scale, v1), Vector2(p_z0 * span_uv_scale, v1),
			_gray(ao0 * 0.92), _gray(ao0 * 0.92), _gray(ao1 * 0.92), _gray(ao1 * 0.92),
			fore_n, 1
		)
		# Corte superior (-Z)
		_emit_quad(
			st_pages,
			Vector3(p_x_back, y0, p_z0), Vector3(xf0, y0, p_z0), Vector3(xf1, y1, p_z0), Vector3(p_x_back, y1, p_z0),
			Vector2(p_x_back * span_uv_scale, v0), Vector2(xf0 * span_uv_scale, v0), Vector2(xf1 * span_uv_scale, v1), Vector2(p_x_back * span_uv_scale, v1),
			_gray(ao_b0), _gray(ao0), _gray(ao1), _gray(ao_b1),
			Vector3(0.0, 0.0, -1.0), -1
		)
		# Corte inferior (+Z)
		_emit_quad(
			st_pages,
			Vector3(xf0, y0, p_z1), Vector3(p_x_back, y0, p_z1), Vector3(p_x_back, y1, p_z1), Vector3(xf1, y1, p_z1),
			Vector2(xf0 * span_uv_scale, v0), Vector2(p_x_back * span_uv_scale, v0), Vector2(p_x_back * span_uv_scale, v1), Vector2(xf1 * span_uv_scale, v1),
			_gray(ao0), _gray(ao_b0), _gray(ao_b1), _gray(ao1),
			Vector3(0.0, 0.0, 1.0), -1
		)

	# Fechamentos ocultos (topo sob capa, base sobre contracapa, lado lombada)
	var c_hid: Color = _gray(0.45)
	_emit_quad(
		st_pages,
		Vector3(p_x_back, p_y1, p_z0), Vector3(p_x_front, p_y1, p_z0), Vector3(p_x_front, p_y1, p_z1), Vector3(p_x_back, p_y1, p_z1),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		c_hid, c_hid, c_hid, c_hid, Vector3.UP, -1
	)
	_emit_quad(
		st_pages,
		Vector3(p_x_back, p_y0, p_z1), Vector3(p_x_front, p_y0, p_z1), Vector3(p_x_front, p_y0, p_z0), Vector3(p_x_back, p_y0, p_z0),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		c_hid, c_hid, c_hid, c_hid, Vector3.DOWN, -1
	)
	_emit_quad(
		st_pages,
		Vector3(p_x_back, p_y0, p_z0), Vector3(p_x_back, p_y1, p_z0), Vector3(p_x_back, p_y1, p_z1), Vector3(p_x_back, p_y0, p_z1),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		c_hid, c_hid, c_hid, c_hid, Vector3.LEFT, -1
	)

	st_pages.generate_normals()
	st_pages.generate_tangents()
	st_pages.index()
	st_pages.commit(mesh)
	mesh.surface_set_name(1, "page_edges")

	# --- SUPERFÍCIE 2: FITILHO MARCADOR BORDÔ saindo suavemente pela borda inferior (+Z) ---
	if with_ribbon:
		var st_rib: SurfaceTool = SurfaceTool.new()
		st_rib.begin(Mesh.PRIMITIVE_TRIANGLES)

		var rib_w: float = 0.014
		var rib_hw: float = rib_w * 0.5
		var rib_x: float = board_x_center - 0.015
		var rib_y_start: float = safe_t * 0.48
		var rib_pts: Array[Vector3] = [
			Vector3(rib_x, rib_y_start, p_z1 - 0.004),
			Vector3(rib_x, rib_y_start, hz + 0.002),
			Vector3(rib_x, rib_y_start * 0.52, hz + 0.011),
			Vector3(rib_x, 0.006, hz + 0.020),
			Vector3(rib_x, 0.0014, hz + 0.028),
			Vector3(rib_x, 0.0012, hz + 0.042),
		]
		var rib_thick: float = 0.0010
		var v_acc: float = 0.0
		for i: int in range(rib_pts.size() - 1):
			var p0: Vector3 = rib_pts[i]
			var p1: Vector3 = rib_pts[i + 1]
			var seg_len: float = p0.distance_to(p1)
			var v_next: float = v_acc + seg_len * 18.0
			var tang: Vector3 = (p1 - p0).normalized()
			var up_n: Vector3 = Vector3(0.0, tang.z, -tang.y).normalized()
			if up_n.y < 0.0:
				up_n = -up_n
			var p0_l: Vector3 = p0 + Vector3(-rib_hw, 0.0, 0.0)
			var p0_r: Vector3 = p0 + Vector3(rib_hw, 0.0, 0.0)
			var p1_l: Vector3 = p1 + Vector3(-rib_hw, 0.0, 0.0)
			var p1_r: Vector3 = p1 + Vector3(rib_hw, 0.0, 0.0)
			var p0_lb: Vector3 = Vector3(p0_l.x, maxf(p0_l.y - rib_thick, 0.0010), p0_l.z)
			var p0_rb: Vector3 = Vector3(p0_r.x, maxf(p0_r.y - rib_thick, 0.0010), p0_r.z)
			var p1_lb: Vector3 = Vector3(p1_l.x, maxf(p1_l.y - rib_thick, 0.0010), p1_l.z)
			var p1_rb: Vector3 = Vector3(p1_r.x, maxf(p1_r.y - rib_thick, 0.0010), p1_r.z)
			var c_a: Color = _gray(lerpf(0.76, 0.98, float(i) / float(rib_pts.size() - 1)))
			var c_b: Color = _gray(lerpf(0.76, 0.98, float(i + 1) / float(rib_pts.size() - 1)))

			_emit_quad(
				st_rib, p0_l, p0_r, p1_r, p1_l,
				Vector2(0.0, v_acc), Vector2(1.0, v_acc), Vector2(1.0, v_next), Vector2(0.0, v_next),
				c_a, c_a, c_b, c_b, up_n, 1
			)
			_emit_quad(
				st_rib, p0_rb, p0_lb, p1_lb, p1_rb,
				Vector2(0.0, v_acc), Vector2(1.0, v_acc), Vector2(1.0, v_next), Vector2(0.0, v_next),
				c_a * 0.72, c_a * 0.72, c_b * 0.72, c_b * 0.72, -up_n, 2
			)
			v_acc = v_next

		# Ponta chanfrada em V sutil no tampo da mesa (y >= 0.0012)
		var tip_base: Vector3 = rib_pts[rib_pts.size() - 1]
		var tip_l: Vector3 = tip_base + Vector3(-rib_hw, 0.0, 0.008)
		var tip_r: Vector3 = tip_base + Vector3(rib_hw, 0.0, 0.008)
		var tip_notch: Vector3 = tip_base + Vector3(0.0, 0.0, 0.002)
		_emit_tri(
			st_rib,
			tip_base + Vector3(-rib_hw, 0.0, 0.0),
			tip_notch,
			tip_l,
			Vector2(0.0, v_acc), Vector2(0.5, v_acc + 0.1), Vector2(0.0, v_acc + 0.25),
			_gray(0.96), _gray(0.92), _gray(0.94), Vector3.UP, 1
		)
		_emit_tri(
			st_rib,
			tip_base + Vector3(rib_hw, 0.0, 0.0),
			tip_r,
			tip_notch,
			Vector2(1.0, v_acc), Vector2(1.0, v_acc + 0.25), Vector2(0.5, v_acc + 0.1),
			_gray(0.96), _gray(0.94), _gray(0.92), Vector3.UP, 1
		)
		_emit_tri(
			st_rib,
			tip_base + Vector3(-rib_hw, 0.0, 0.0),
			tip_base + Vector3(rib_hw, 0.0, 0.0),
			tip_notch,
			Vector2(0.0, v_acc), Vector2(1.0, v_acc), Vector2(0.5, v_acc + 0.1),
			_gray(0.98), _gray(0.98), _gray(0.92), Vector3.UP, 1
		)

		st_rib.generate_normals()
		st_rib.generate_tangents()
		st_rib.index()
		st_rib.commit(mesh)
		mesh.surface_set_name(2, "ribbon")

	return mesh


static func build_lamp_light_cone_mesh(
	top_radius: float = 0.145,
	bottom_radius: float = 0.52,
	height: float = 0.44,
	radial_segments: int = 24
) -> ArrayMesh:
	var safe_top_r: float = maxf(top_radius, 0.02)
	var safe_bot_r: float = maxf(bottom_radius, 0.03)
	var safe_h: float = maxf(height, 0.05)
	var segs: int = clampi(radial_segments, 12, 32)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_colored_lathe_strip(
		st,
		safe_top_r, 0.0, Color(1.0, 0.90, 0.72, 0.85), 0.0,
		safe_bot_r, -safe_h, Color(1.0, 0.82, 0.56, 0.0), 1.0,
		segs, 1.0, 1
	)
	return _finalize_surface(st, false)


static func build_lamp_inner_glow_mesh(
	top_radius: float = 0.068,
	bottom_radius: float = 0.148,
	height: float = 0.132,
	radial_segments: int = 24
) -> ArrayMesh:
	var safe_top_r: float = maxf(top_radius, 0.015)
	var safe_bot_r: float = maxf(bottom_radius, 0.025)
	var safe_h: float = maxf(height, 0.03)
	var segs: int = clampi(radial_segments, 12, 32)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_colored_lathe_strip(
		st,
		safe_bot_r, 0.0, Color(0.38, 0.34, 0.28, 1.0), 1.0,
		safe_top_r, safe_h, Color(1.0, 0.96, 0.88, 1.0), 0.0,
		segs, -1.0, 1
	)
	return _finalize_surface(st, false)


static func _add_colored_lathe_strip(
	st: SurfaceTool,
	r0: float,
	y0: float,
	c0: Color,
	v0: float,
	r1: float,
	y1: float,
	c1: Color,
	v1: float,
	segs: int,
	outward_sign: float,
	smooth_group: int
) -> void:
	var dy: float = y1 - y0
	var dr: float = r1 - r0
	var nr: float = 0.0
	var ny: float = 1.0
	if dy > 0.000001:
		nr = dy
		ny = -dr
	elif dy < -0.000001:
		nr = -dy
		ny = dr
	var inv_segs: float = 1.0 / float(segs)
	for s: int in range(segs):
		var a0: float = 0.0 if s == 0 else float(s) * TAU * inv_segs
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * TAU * inv_segs
		var am: float = (float(s) + 0.5) * TAU * inv_segs
		var u0: float = float(s) * inv_segs
		var u1: float = float(s + 1) * inv_segs
		var p00: Vector3 = Vector3(cos(a0) * r0, y0, sin(a0) * r0)
		var p10: Vector3 = Vector3(cos(a1) * r0, y0, sin(a1) * r0)
		var p11: Vector3 = Vector3(cos(a1) * r1, y1, sin(a1) * r1)
		var p01: Vector3 = Vector3(cos(a0) * r1, y1, sin(a0) * r1)
		var radial: Vector3 = Vector3(cos(am), 0.0, sin(am))
		var expected_n: Vector3 = (radial * nr + Vector3.UP * ny) * outward_sign
		if expected_n.is_zero_approx():
			expected_n = radial * outward_sign
		expected_n = expected_n.normalized()
		_emit_quad(
			st,
			p00, p10, p11, p01,
			Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1),
			c0, c0, c1, c1,
			expected_n,
			smooth_group
		)


static func build_closed_book_mesh(
	size: Vector3 = Vector3(0.045, 0.24, 0.17),
	rib_count: int = 4,
	seed_val: int = 701
) -> ArrayMesh:
	var safe_w: float = maxf(size.x, 0.012)
	var safe_h: float = maxf(size.y, 0.060)
	var safe_d: float = maxf(size.z, 0.050)
	var safe_ribs: int = clampi(rib_count, 0, BOOK_MAX_RIBS)

	var hx: float = safe_w * 0.5
	var hy: float = safe_h * 0.5
	var hz: float = safe_d * 0.5

	var overhang_y: float = clampf(0.0035, 0.001, safe_h * 0.06)
	var overhang_z: float = clampf(0.0035, 0.001, safe_d * 0.05)
	var board_t: float = clampf(safe_w * 0.11, 0.0022, minf(0.006, safe_w * 0.22))
	var board_bevel: float = clampf(board_t * 0.24, 0.0004, 0.0014)

	var rib_h: float = clampf(safe_w * 0.04, 0.0008, 0.0020) if safe_ribs > 0 else 0.0
	var spine_arc_d: float = clampf(safe_w * 0.22, 0.003, minf(0.013, safe_d * 0.12))
	var hinge_w: float = clampf(safe_d * 0.032, 0.003, 0.007)
	var hinge_depth: float = clampf(board_t * 0.45, 0.0007, 0.0022)

	var z_spine_apex: float = hz - rib_h
	var z_spine_base: float = z_spine_apex - spine_arc_d
	var z_hinge_front: float = z_spine_base - hinge_w
	var board_d: float = maxf(z_hinge_front - (-hz), 0.012)
	var board_z_center: float = -hz + board_d * 0.5

	var board_jitter_u: float = (_hash_unit(0, 31, seed_val) - 0.5) * 0.08
	var board_jitter_v: float = (_hash_unit(1, 31, seed_val) - 0.5) * 0.08
	var left_board_uv_off: Vector2 = Vector2(0.50 + board_jitter_u, 0.50 + board_jitter_v)
	var right_board_uv_off: Vector2 = Vector2(0.50 - board_jitter_u, 0.50 - board_jitter_v)

	# --- SUPERFÍCIE 0: CAPA + LOMBADA CURVA + DOBRADIÇAS + NERVURAS ---
	var st_cover: SurfaceTool = SurfaceTool.new()
	st_cover.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_cover.set_smooth_group(-1)

	# 1. Capas esquerda (-X) e direita (+X) com overhang real e chanfro fino
	var left_board_ao: Dictionary = {
		"top": 0.90,
		"bottom": 0.82,
		"left": 0.94,
		"right": 0.42,
		"front": 0.90,
		"back": 0.48,
		"bevel_top": 0.92,
		"bevel_bottom": 0.78,
	}
	var right_board_ao: Dictionary = {
		"top": 0.90,
		"bottom": 0.82,
		"left": 0.42,
		"right": 0.94,
		"front": 0.90,
		"back": 0.48,
		"bevel_top": 0.92,
		"bevel_bottom": 0.78,
	}
	_add_beveled_box(
		st_cover,
		Vector3(-hx + board_t * 0.5, 0.0, board_z_center),
		Vector3(board_t, safe_h, board_d),
		board_bevel,
		0,
		left_board_ao,
		left_board_uv_off
	)
	_add_beveled_box(
		st_cover,
		Vector3(hx - board_t * 0.5, 0.0, board_z_center),
		Vector3(board_t, safe_h, board_d),
		board_bevel,
		0,
		right_board_ao,
		right_board_uv_off
	)

	# Pré-cálculo do arco curvo da lombada e comprimento de arco cumulativo (UV.x contínuo)
	var spine_segs: int = BOOK_SPINE_SEGMENTS
	var z_spine_inner: float = z_spine_base - 0.0005
	var spine_xs: PackedFloat32Array = PackedFloat32Array()
	var spine_zs: PackedFloat32Array = PackedFloat32Array()
	var spine_arc_u: PackedFloat32Array = PackedFloat32Array()
	spine_xs.resize(spine_segs + 1)
	spine_zs.resize(spine_segs + 1)
	spine_arc_u.resize(spine_segs + 1)

	for k: int in range(spine_segs + 1):
		var t: float = float(k) / float(spine_segs)
		var angle: float = -PI * 0.5 + t * PI
		spine_xs[k] = sin(angle) * hx
		spine_zs[k] = z_spine_base + cos(angle) * spine_arc_d

	var total_arc_len: float = 0.0
	spine_arc_u[0] = 0.0
	for k: int in range(1, spine_segs + 1):
		var dx_arc: float = spine_xs[k] - spine_xs[k - 1]
		var dz_arc: float = spine_zs[k] - spine_zs[k - 1]
		total_arc_len += sqrt(dx_arc * dx_arc + dz_arc * dz_arc)
		spine_arc_u[k] = total_arc_len

	var inv_arc_len: float = 1.0 / maxf(total_arc_len, 0.0001)
	for k: int in range(spine_segs + 1):
		spine_arc_u[k] = clampf(spine_arc_u[k] * inv_arc_len, 0.0, 1.0)

	# 2. Sulcos de dobradiça (hinge groove) marcando o encontro capas <-> lombada
	var z_hinge_mid: float = (z_hinge_front + z_spine_base) * 0.5
	var c_hinge_outer: Color = _gray(0.84)
	var c_hinge_deep: Color = _gray(0.38)
	var c_hinge_cap: Color = _gray(0.56)
	var hinge_u_span: float = clampf(hinge_w / maxf(total_arc_len, 0.001), 0.03, 0.065)

	for side_sign: float in [-1.0, 1.0]:
		var x_outer: float = side_sign * hx
		var x_groove: float = side_sign * (hx - hinge_depth)
		var x_inner: float = side_sign * (hx - board_t)
		var side_n: Vector3 = Vector3(side_sign, 0.0, 0.0)
		var u_front: float = -hinge_u_span if side_sign < 0.0 else (1.0 + hinge_u_span)
		var u_mid: float = -hinge_u_span * 0.5 if side_sign < 0.0 else (1.0 + hinge_u_span * 0.5)
		var u_back: float = 0.0 if side_sign < 0.0 else 1.0

		# Parede frontal do sulco (descendo para dentro) e traseira (subindo para a lombada)
		var g_n1: Vector3 = Vector3(side_sign * hinge_w * 0.5, 0.0, hinge_depth).normalized()
		var g_n2: Vector3 = Vector3(side_sign * hinge_w * 0.5, 0.0, -hinge_depth).normalized()
		_emit_quad(
			st_cover,
			Vector3(x_outer, -hy, z_hinge_front),
			Vector3(x_outer, hy, z_hinge_front),
			Vector3(x_groove, hy, z_hinge_mid),
			Vector3(x_groove, -hy, z_hinge_mid),
			Vector2(u_front, 0.0),
			Vector2(u_front, 1.0),
			Vector2(u_mid, 1.0),
			Vector2(u_mid, 0.0),
			c_hinge_outer, c_hinge_outer, c_hinge_deep, c_hinge_deep,
			g_n1 if g_n1.dot(side_n) > 0.0 else side_n,
			-1
		)
		_emit_quad(
			st_cover,
			Vector3(x_groove, -hy, z_hinge_mid),
			Vector3(x_groove, hy, z_hinge_mid),
			Vector3(x_outer, hy, z_spine_base),
			Vector3(x_outer, -hy, z_spine_base),
			Vector2(u_mid, 0.0),
			Vector2(u_mid, 1.0),
			Vector2(u_back, 1.0),
			Vector2(u_back, 0.0),
			c_hinge_deep, c_hinge_deep, c_hinge_outer, c_hinge_outer,
			g_n2 if g_n2.dot(side_n) > 0.0 else side_n,
			-1
		)
		# Tampas superior (+Y) e inferior (-Y) fechando a zona da dobradiça
		_emit_quad(
			st_cover,
			Vector3(x_inner, hy, z_hinge_front),
			Vector3(x_outer, hy, z_hinge_front),
			Vector3(x_outer, hy, z_spine_base),
			Vector3(x_inner, hy, z_spine_base),
			Vector2(0.45, 0.45),
			Vector2(0.55, 0.45),
			Vector2(0.55, 0.55),
			Vector2(0.45, 0.55),
			c_hinge_deep, c_hinge_cap, c_hinge_cap, c_hinge_deep,
			Vector3.UP,
			-1
		)
		_emit_quad(
			st_cover,
			Vector3(x_inner, -hy, z_spine_base),
			Vector3(x_outer, -hy, z_spine_base),
			Vector3(x_outer, -hy, z_hinge_front),
			Vector3(x_inner, -hy, z_hinge_front),
			Vector2(0.45, 0.45),
			Vector2(0.55, 0.45),
			Vector2(0.55, 0.55),
			Vector2(0.45, 0.55),
			c_hinge_deep, c_hinge_cap, c_hinge_cap, c_hinge_deep,
			Vector3.DOWN,
			-1
		)

	# 3. Lombada suavemente curvada em +Z (segmentos radiais, smooth group 1)
	for s: int in range(spine_segs):
		var t0: float = float(s) / float(spine_segs)
		var t1: float = float(s + 1) / float(spine_segs)
		var x0: float = spine_xs[s]
		var z0: float = spine_zs[s]
		var x1: float = spine_xs[s + 1]
		var z1: float = spine_zs[s + 1]

		var am: float = -PI * 0.5 + (t0 + t1) * 0.5 * PI
		var spine_n: Vector3 = Vector3(sin(am) * spine_arc_d, 0.0, cos(am) * hx).normalized()
		var ao0: float = lerpf(0.62, 0.98, sin(t0 * PI))
		var ao1: float = lerpf(0.62, 0.98, sin(t1 * PI))
		var c0: Color = _gray(ao0)
		var c1: Color = _gray(ao1)

		var u0: float = spine_arc_u[s]
		var u1: float = spine_arc_u[s + 1]
		var v_bot: float = 0.0
		var v_top: float = 1.0

		_emit_quad(
			st_cover,
			Vector3(x0, -hy, z0),
			Vector3(x0, hy, z0),
			Vector3(x1, hy, z1),
			Vector3(x1, -hy, z1),
			Vector2(u0, v_bot), Vector2(u0, v_top), Vector2(u1, v_top), Vector2(u1, v_bot),
			c0, c0, c1, c1,
			spine_n,
			1
		)

		# Tampas superior (+Y) e inferior (-Y) fechando a espessura da lombada
		var c_cap_in: Color = _gray(0.46)
		var cap_u0: float = lerpf(0.25, 0.75, u0)
		var cap_u1: float = lerpf(0.25, 0.75, u1)
		_emit_quad(
			st_cover,
			Vector3(x0, hy, z_spine_inner),
			Vector3(x0, hy, z0),
			Vector3(x1, hy, z1),
			Vector3(x1, hy, z_spine_inner),
			Vector2(cap_u0, 0.46), Vector2(cap_u0, 0.54), Vector2(cap_u1, 0.54), Vector2(cap_u1, 0.46),
			c_cap_in, c0, c1, c_cap_in,
			Vector3.UP,
			-1
		)
		_emit_quad(
			st_cover,
			Vector3(x0, -hy, z0),
			Vector3(x0, -hy, z_spine_inner),
			Vector3(x1, -hy, z_spine_inner),
			Vector3(x1, -hy, z1),
			Vector2(cap_u0, 0.54), Vector2(cap_u0, 0.46), Vector2(cap_u1, 0.46), Vector2(cap_u1, 0.54),
			c0, c_cap_in, c_cap_in, c1,
			Vector3.DOWN,
			-1
		)

	# Parede interna da lombada (fechamento estanque)
	_emit_quad(
		st_cover,
		Vector3(-hx + board_t, -hy, z_spine_inner),
		Vector3(hx - board_t, -hy, z_spine_inner),
		Vector3(hx - board_t, hy, z_spine_inner),
		Vector3(-hx + board_t, hy, z_spine_inner),
		Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.75, 0.75), Vector2(0.25, 0.75),
		_gray(0.40), _gray(0.40), _gray(0.40), _gray(0.40),
		Vector3(0.0, 0.0, -1.0),
		-1
	)

	# 4. Nervuras em relevo real cruzando a lombada (0..5)
	if safe_ribs > 0:
		var rib_half_y: float = clampf(safe_h * 0.011, 0.0014, 0.0034)
		var rib_crest_y: float = rib_half_y * 0.45
		var usable_span_y: float = safe_h * 0.72
		var base_lift: float = minf(0.00025, rib_h * 0.25)
		var inv_safe_h: float = 1.0 / safe_h

		for r_idx: int in range(safe_ribs):
			var frac_y: float = 0.5 if safe_ribs == 1 else float(r_idx) / float(safe_ribs - 1)
			var y_rib: float = lerpf(-usable_span_y * 0.5, usable_span_y * 0.5, frac_y)
			var y_bot_root: float = y_rib - rib_half_y
			var y_bot_crest: float = y_rib - rib_crest_y
			var y_top_crest: float = y_rib + rib_crest_y
			var y_top_root: float = y_rib + rib_half_y

			var v_bot_root: float = clampf((y_bot_root + hy) * inv_safe_h, 0.0, 1.0)
			var v_bot_crest: float = clampf((y_bot_crest + hy) * inv_safe_h, 0.0, 1.0)
			var v_top_crest: float = clampf((y_top_crest + hy) * inv_safe_h, 0.0, 1.0)
			var v_top_root: float = clampf((y_top_root + hy) * inv_safe_h, 0.0, 1.0)

			for s: int in range(spine_segs):
				var t0: float = float(s) / float(spine_segs)
				var t1: float = float(s + 1) / float(spine_segs)
				var sx0: float = spine_xs[s]
				var sz0: float = spine_zs[s]
				var sx1: float = spine_xs[s + 1]
				var sz1: float = spine_zs[s + 1]

				var lift0: float = base_lift + sin(t0 * PI) * (rib_h - base_lift)
				var lift1: float = base_lift + sin(t1 * PI) * (rib_h - base_lift)
				var rz0: float = sz0 + lift0
				var rz1: float = sz1 + lift1

				var am: float = -PI * 0.5 + (t0 + t1) * 0.5 * PI
				var crest_n: Vector3 = Vector3(sin(am) * spine_arc_d, 0.0, cos(am) * hx).normalized()
				var top_flank_n: Vector3 = (crest_n + Vector3.UP * 0.85).normalized()
				var bot_flank_n: Vector3 = (crest_n + Vector3.DOWN * 0.85).normalized()

				var u0: float = spine_arc_u[s]
				var u1: float = spine_arc_u[s + 1]

				var c_root: Color = _gray(0.68)
				var c_crest: Color = _gray(1.0)

				# Flanco inferior da nervura
				_emit_quad(
					st_cover,
					Vector3(sx0, y_bot_root, sz0),
					Vector3(sx0, y_bot_crest, rz0),
					Vector3(sx1, y_bot_crest, rz1),
					Vector3(sx1, y_bot_root, sz1),
					Vector2(u0, v_bot_root), Vector2(u0, v_bot_crest), Vector2(u1, v_bot_crest), Vector2(u1, v_bot_root),
					c_root, c_crest, c_crest, c_root,
					bot_flank_n,
					-1
				)
				# Crista central da nervura
				_emit_quad(
					st_cover,
					Vector3(sx0, y_bot_crest, rz0),
					Vector3(sx0, y_top_crest, rz0),
					Vector3(sx1, y_top_crest, rz1),
					Vector3(sx1, y_bot_crest, rz1),
					Vector2(u0, v_bot_crest), Vector2(u0, v_top_crest), Vector2(u1, v_top_crest), Vector2(u1, v_bot_crest),
					c_crest, c_crest, c_crest, c_crest,
					crest_n,
					2 + r_idx
				)
				# Flanco superior da nervura
				_emit_quad(
					st_cover,
					Vector3(sx0, y_top_crest, rz0),
					Vector3(sx0, y_top_root, sz0),
					Vector3(sx1, y_top_root, sz1),
					Vector3(sx1, y_top_crest, rz1),
					Vector2(u0, v_top_crest), Vector2(u0, v_top_root), Vector2(u1, v_top_root), Vector2(u1, v_top_crest),
					c_crest, c_root, c_root, c_crest,
					top_flank_n,
					-1
				)

	st_cover.generate_normals()
	st_cover.generate_tangents()
	st_cover.index()
	var mesh: ArrayMesh = st_cover.commit()
	mesh.surface_set_name(0, "cover")

	# --- SUPERFÍCIE 1: BLOCO DE PÁGINAS RECUADO COM CORTE FRONTAL CÔNCAVO ---
	var st_pages: SurfaceTool = SurfaceTool.new()
	st_pages.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_pages.set_smooth_group(-1)

	var page_hx: float = maxf(hx - board_t + 0.0003, 0.002)
	var page_hy: float = maxf(hy - overhang_y, 0.010)
	var page_z_front: float = -hz + overhang_z
	var page_z_back: float = maxf(z_spine_base, page_z_front + 0.010)
	var concave_d: float = clampf(safe_w * 0.075, 0.0008, minf(0.004, (page_z_back - page_z_front) * 0.14))
	var fore_segs: int = BOOK_FORE_EDGE_SEGMENTS

	var leaf_uv_scale: float = 18.0
	var span_uv_scale: float = 4.0

	var px: PackedFloat32Array = PackedFloat32Array()
	var pz_front: PackedFloat32Array = PackedFloat32Array()
	px.resize(fore_segs + 1)
	pz_front.resize(fore_segs + 1)

	for k: int in range(fore_segs + 1):
		var t: float = float(k) / float(fore_segs)
		px[k] = lerpf(-page_hx, page_hx, t)
		pz_front[k] = page_z_front + sin(t * PI) * concave_d

	for s: int in range(fore_segs):
		var t0: float = float(s) / float(fore_segs)
		var t1: float = float(s + 1) / float(fore_segs)
		var x0: float = px[s]
		var z0: float = pz_front[s]
		var x1: float = px[s + 1]
		var z1: float = pz_front[s + 1]

		# AO escurecido junto às capas (±page_hx), claro no centro do miolo
		var ao0: float = lerpf(0.44, 0.98, sin(t0 * PI))
		var ao1: float = lerpf(0.44, 0.98, sin(t1 * PI))
		var ao_back0: float = ao0 * 0.62
		var ao_back1: float = ao1 * 0.62

		var v_leaf0: float = (x0 + page_hx) * leaf_uv_scale
		var v_leaf1: float = (x1 + page_hx) * leaf_uv_scale

		# Corte frontal (-Z) levemente côncavo: V = X (estrias verticais paralelas às capas)
		var dx: float = x1 - x0
		var dz: float = z1 - z0
		var fore_n: Vector3 = Vector3(dz, 0.0, -dx).normalized()
		if fore_n.z > 0.0:
			fore_n = -fore_n
		_emit_quad(
			st_pages,
			Vector3(x0, -page_hy, z0),
			Vector3(x0, page_hy, z0),
			Vector3(x1, page_hy, z1),
			Vector3(x1, -page_hy, z1),
			Vector2(-page_hy * span_uv_scale, v_leaf0),
			Vector2(page_hy * span_uv_scale, v_leaf0),
			Vector2(page_hy * span_uv_scale, v_leaf1),
			Vector2(-page_hy * span_uv_scale, v_leaf1),
			_gray(ao0 * 0.88), _gray(ao0 * 0.88), _gray(ao1 * 0.88), _gray(ao1 * 0.88),
			fore_n,
			1
		)

		# Corte superior (+Y): V = X (estrias paralelas às capas)
		_emit_quad(
			st_pages,
			Vector3(x0, page_hy, z0),
			Vector3(x0, page_hy, page_z_back),
			Vector3(x1, page_hy, page_z_back),
			Vector3(x1, page_hy, z1),
			Vector2(z0 * span_uv_scale, v_leaf0),
			Vector2(page_z_back * span_uv_scale, v_leaf0),
			Vector2(page_z_back * span_uv_scale, v_leaf1),
			Vector2(z1 * span_uv_scale, v_leaf1),
			_gray(ao0), _gray(ao_back0), _gray(ao_back1), _gray(ao1),
			Vector3.UP,
			-1
		)

		# Corte inferior (-Y): V = X (estrias paralelas às capas)
		_emit_quad(
			st_pages,
			Vector3(x0, -page_hy, page_z_back),
			Vector3(x0, -page_hy, z0),
			Vector3(x1, -page_hy, z1),
			Vector3(x1, -page_hy, page_z_back),
			Vector2(page_z_back * span_uv_scale, v_leaf0),
			Vector2(z0 * span_uv_scale, v_leaf0),
			Vector2(z1 * span_uv_scale, v_leaf1),
			Vector2(page_z_back * span_uv_scale, v_leaf1),
			_gray(ao_back0 * 0.88), _gray(ao0 * 0.88), _gray(ao1 * 0.88), _gray(ao_back1 * 0.88),
			Vector3.DOWN,
			-1
		)

	# Faces laterais internas (±X) e traseira (+Z) para fechar o bloco do miolo
	var c_hidden: Color = _gray(0.42)
	_emit_quad(
		st_pages,
		Vector3(-page_hx, -page_hy, page_z_back),
		Vector3(-page_hx, page_hy, page_z_back),
		Vector3(-page_hx, page_hy, page_z_front),
		Vector3(-page_hx, -page_hy, page_z_front),
		Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0),
		c_hidden, c_hidden, c_hidden, c_hidden,
		Vector3.LEFT,
		-1
	)
	_emit_quad(
		st_pages,
		Vector3(page_hx, -page_hy, page_z_front),
		Vector3(page_hx, page_hy, page_z_front),
		Vector3(page_hx, page_hy, page_z_back),
		Vector3(page_hx, -page_hy, page_z_back),
		Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0),
		c_hidden, c_hidden, c_hidden, c_hidden,
		Vector3.RIGHT,
		-1
	)
	_emit_quad(
		st_pages,
		Vector3(-page_hx, -page_hy, page_z_back),
		Vector3(page_hx, -page_hy, page_z_back),
		Vector3(page_hx, page_hy, page_z_back),
		Vector3(-page_hx, page_hy, page_z_back),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		c_hidden, c_hidden, c_hidden, c_hidden,
		Vector3(0.0, 0.0, 1.0),
		-1
	)

	st_pages.generate_normals()
	st_pages.generate_tangents()
	st_pages.index()
	st_pages.commit(mesh)
	mesh.surface_set_name(1, "page_edges")

	return mesh


static func build_shelf_book_lod_mesh(
	book_size: Vector3 = Vector3(0.036, 0.24, 0.175)
) -> ArrayMesh:
	var safe_w: float = maxf(book_size.x, 0.012)
	var safe_h: float = maxf(book_size.y, 0.060)
	var safe_d: float = maxf(book_size.z, 0.050)

	var hx: float = safe_w * 0.5
	var hy: float = safe_h * 0.5
	var hz: float = safe_d * 0.5

	var overhang_y: float = clampf(0.0035, 0.001, safe_h * 0.06)
	var overhang_z: float = clampf(0.0035, 0.001, safe_d * 0.05)
	var board_t: float = clampf(safe_w * 0.11, 0.0022, minf(0.006, safe_w * 0.22))

	var spine_arc_d: float = clampf(safe_w * 0.22, 0.003, minf(0.013, safe_d * 0.12))
	var hinge_w: float = clampf(safe_d * 0.032, 0.003, 0.007)
	var hinge_depth: float = clampf(board_t * 0.45, 0.0007, 0.0022)

	var z_spine_apex: float = hz
	var z_spine_base: float = z_spine_apex - spine_arc_d
	var z_hinge_front: float = maxf(z_spine_base - hinge_w, -hz + 0.010)
	var z_spine_inner: float = z_spine_base - 0.0005

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	# Codificação COLOR:
	# R = AO assado (0.38..0.98)
	# G = 0.0 (capa/lombada) | 1.0 (miolo page_edges)
	# B = 1.0 (face externa da lombada para SpineLabelAtlas) | 0.0 (demais faces)
	var c_cov_outer: Color = Color(0.94, 0.0, 0.0, 1.0)
	var c_cov_front: Color = Color(0.88, 0.0, 0.0, 1.0)
	var c_cov_top: Color = Color(0.90, 0.0, 0.0, 1.0)
	var c_cov_bot: Color = Color(0.76, 0.0, 0.0, 1.0)
	var c_cov_in: Color = Color(0.44, 0.0, 0.0, 1.0)

	# 1. Duas capas laterais simples (5 quads visíveis cada = 20 tris; sem face traseira oclusa)
	for side_sign: float in [-1.0, 1.0]:
		var x_out: float = side_sign * hx
		var x_in: float = side_sign * (hx - board_t)
		var out_n: Vector3 = Vector3(side_sign, 0.0, 0.0)
		var in_n: Vector3 = Vector3(-side_sign, 0.0, 0.0)

		# Face externa (±X)
		_emit_quad(
			st,
			Vector3(x_out, -hy, -hz), Vector3(x_out, hy, -hz),
			Vector3(x_out, hy, z_hinge_front), Vector3(x_out, -hy, z_hinge_front),
			Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0),
			c_cov_outer, c_cov_outer, c_cov_outer, c_cov_outer,
			out_n, -1, true
		)
		# Face interna visível no overhang
		_emit_quad(
			st,
			Vector3(x_in, -hy, z_hinge_front), Vector3(x_in, hy, z_hinge_front),
			Vector3(x_in, hy, -hz), Vector3(x_in, -hy, -hz),
			Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(1.0, 1.0), Vector2(1.0, 0.0),
			c_cov_in, c_cov_in, c_cov_in, c_cov_in,
			in_n, -1, true
		)
		# Borda frontal (-Z)
		_emit_quad(
			st,
			Vector3(x_in, -hy, -hz), Vector3(x_out, -hy, -hz),
			Vector3(x_out, hy, -hz), Vector3(x_in, hy, -hz),
			Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 1.0), Vector2(0.0, 1.0),
			c_cov_front, c_cov_front, c_cov_front, c_cov_front,
			Vector3(0.0, 0.0, -1.0), -1, true
		)
		# Borda superior (+Y)
		_emit_quad(
			st,
			Vector3(x_in, hy, -hz), Vector3(x_out, hy, -hz),
			Vector3(x_out, hy, z_hinge_front), Vector3(x_in, hy, z_hinge_front),
			Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 1.0), Vector2(0.0, 1.0),
			c_cov_top, c_cov_top, c_cov_top, c_cov_top,
			Vector3.UP, -1, true
		)
		# Borda inferior (-Y)
		_emit_quad(
			st,
			Vector3(x_in, -hy, z_hinge_front), Vector3(x_out, -hy, z_hinge_front),
			Vector3(x_out, -hy, -hz), Vector3(x_in, -hy, -hz),
			Vector2(0.0, 0.0), Vector2(0.1, 0.0), Vector2(0.1, 1.0), Vector2(0.0, 1.0),
			c_cov_bot, c_cov_bot, c_cov_bot, c_cov_bot,
			Vector3.DOWN, -1, true
		)

	# 2. Sulcos de dobradiça (1 quad lateral + tampas topo/fundo cada = 12 tris)
	var c_hinge_deep: Color = Color(0.42, 0.0, 0.0, 1.0)
	var c_hinge_edge: Color = Color(0.76, 0.0, 0.0, 1.0)
	for side_sign: float in [-1.0, 1.0]:
		var x_outer: float = side_sign * hx
		var x_groove: float = side_sign * (hx - hinge_depth)
		var x_inner: float = side_sign * (hx - board_t)
		var side_n: Vector3 = Vector3(side_sign, 0.0, 0.0)

		_emit_quad(
			st,
			Vector3(x_groove, -hy, z_hinge_front), Vector3(x_groove, hy, z_hinge_front),
			Vector3(x_outer, hy, z_spine_base), Vector3(x_outer, -hy, z_spine_base),
			Vector2(0.0, 0.0), Vector2(0.0, 1.0), Vector2(0.1, 1.0), Vector2(0.1, 0.0),
			c_hinge_deep, c_hinge_deep, c_hinge_edge, c_hinge_edge,
			side_n, -1, true
		)
		_emit_quad(
			st,
			Vector3(x_inner, hy, z_hinge_front), Vector3(x_outer, hy, z_hinge_front),
			Vector3(x_outer, hy, z_spine_base), Vector3(x_inner, hy, z_spine_base),
			Vector2(0.45, 0.45), Vector2(0.55, 0.45), Vector2(0.55, 0.55), Vector2(0.45, 0.55),
			c_hinge_deep, c_hinge_edge, c_hinge_edge, c_hinge_deep,
			Vector3.UP, -1, true
		)
		_emit_quad(
			st,
			Vector3(x_inner, -hy, z_spine_base), Vector3(x_outer, -hy, z_spine_base),
			Vector3(x_outer, -hy, z_hinge_front), Vector3(x_inner, -hy, z_hinge_front),
			Vector2(0.45, 0.45), Vector2(0.55, 0.45), Vector2(0.55, 0.55), Vector2(0.45, 0.55),
			c_hinge_deep, c_hinge_edge, c_hinge_edge, c_hinge_deep,
			Vector3.DOWN, -1, true
		)

	# 3. Lombada curva em +Z (6 segmentos: 12 tris externos com COLOR.b=1.0 + 24 tris de tampas com COLOR.b=0.0)
	var spine_segs: int = BOOK_SPINE_SEGMENTS
	var spine_xs: PackedFloat32Array = PackedFloat32Array()
	var spine_zs: PackedFloat32Array = PackedFloat32Array()
	var spine_arc_u: PackedFloat32Array = PackedFloat32Array()
	spine_xs.resize(spine_segs + 1)
	spine_zs.resize(spine_segs + 1)
	spine_arc_u.resize(spine_segs + 1)

	for k: int in range(spine_segs + 1):
		var t: float = float(k) / float(spine_segs)
		var angle: float = -PI * 0.5 + t * PI
		spine_xs[k] = sin(angle) * hx
		spine_zs[k] = z_spine_base + cos(angle) * spine_arc_d

	var total_arc_len: float = 0.0
	spine_arc_u[0] = 0.0
	for k: int in range(1, spine_segs + 1):
		var dx_arc: float = spine_xs[k] - spine_xs[k - 1]
		var dz_arc: float = spine_zs[k] - spine_zs[k - 1]
		total_arc_len += sqrt(dx_arc * dx_arc + dz_arc * dz_arc)
		spine_arc_u[k] = total_arc_len

	var inv_arc_len: float = 1.0 / maxf(total_arc_len, 0.0001)
	for k: int in range(spine_segs + 1):
		spine_arc_u[k] = clampf(spine_arc_u[k] * inv_arc_len, 0.0, 1.0)

	var c_cap_in: Color = Color(0.46, 0.0, 0.0, 1.0)
	for s: int in range(spine_segs):
		var t0: float = float(s) / float(spine_segs)
		var t1: float = float(s + 1) / float(spine_segs)
		var x0: float = spine_xs[s]
		var z0: float = spine_zs[s]
		var x1: float = spine_xs[s + 1]
		var z1: float = spine_zs[s + 1]

		var am: float = -PI * 0.5 + (t0 + t1) * 0.5 * PI
		var spine_n: Vector3 = Vector3(sin(am) * spine_arc_d, 0.0, cos(am) * hx).normalized()
		var ao0: float = lerpf(0.62, 0.98, sin(t0 * PI))
		var ao1: float = lerpf(0.62, 0.98, sin(t1 * PI))
		var c0_spine: Color = Color(ao0, 0.0, 1.0, 1.0)
		var c1_spine: Color = Color(ao1, 0.0, 1.0, 1.0)
		var c0_cap: Color = Color(ao0, 0.0, 0.0, 1.0)
		var c1_cap: Color = Color(ao1, 0.0, 0.0, 1.0)

		var u0: float = spine_arc_u[s]
		var u1: float = spine_arc_u[s + 1]

		# UV.y = 0.0 no topo (+hy) e 1.0 na base (-hy) para orientação vertical do SpineLabelAtlas
		_emit_quad(
			st,
			Vector3(x0, -hy, z0), Vector3(x0, hy, z0),
			Vector3(x1, hy, z1), Vector3(x1, -hy, z1),
			Vector2(u0, 1.0), Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0),
			c0_spine, c0_spine, c1_spine, c1_spine,
			spine_n, 1, true
		)

		var cap_u0: float = lerpf(0.25, 0.75, u0)
		var cap_u1: float = lerpf(0.25, 0.75, u1)
		_emit_quad(
			st,
			Vector3(x0, hy, z_spine_inner), Vector3(x0, hy, z0),
			Vector3(x1, hy, z1), Vector3(x1, hy, z_spine_inner),
			Vector2(cap_u0, 0.46), Vector2(cap_u0, 0.54), Vector2(cap_u1, 0.54), Vector2(cap_u1, 0.46),
			c_cap_in, c0_cap, c1_cap, c_cap_in,
			Vector3.UP, -1, true
		)
		_emit_quad(
			st,
			Vector3(x0, -hy, z0), Vector3(x0, -hy, z_spine_inner),
			Vector3(x1, -hy, z_spine_inner), Vector3(x1, -hy, z1),
			Vector2(cap_u0, 0.54), Vector2(cap_u0, 0.46), Vector2(cap_u1, 0.46), Vector2(cap_u1, 0.54),
			c0_cap, c_cap_in, c_cap_in, c1_cap,
			Vector3.DOWN, -1, true
		)

	# 4. Bloco de páginas — apenas as 3 faces visíveis (COLOR.g = 1.0, COLOR.b = 0.0, 24 tris)
	var page_hx: float = maxf(hx - board_t + 0.0003, 0.002)
	var page_hy: float = maxf(hy - overhang_y, 0.010)
	var page_z_front: float = -hz + overhang_z
	var page_z_back: float = maxf(z_spine_base, page_z_front + 0.010)
	var concave_d: float = clampf(safe_w * 0.075, 0.0008, minf(0.004, (page_z_back - page_z_front) * 0.14))
	var fore_segs: int = BOOK_FORE_EDGE_SEGMENTS
	var leaf_uv_scale: float = 18.0
	var span_uv_scale: float = 4.0

	var px: PackedFloat32Array = PackedFloat32Array()
	var pz_front: PackedFloat32Array = PackedFloat32Array()
	px.resize(fore_segs + 1)
	pz_front.resize(fore_segs + 1)
	for k: int in range(fore_segs + 1):
		var t: float = float(k) / float(fore_segs)
		px[k] = lerpf(-page_hx, page_hx, t)
		pz_front[k] = page_z_front + sin(t * PI) * concave_d

	for s: int in range(fore_segs):
		var t0: float = float(s) / float(fore_segs)
		var t1: float = float(s + 1) / float(fore_segs)
		var x0: float = px[s]
		var z0: float = pz_front[s]
		var x1: float = px[s + 1]
		var z1: float = pz_front[s + 1]

		var ao0: float = lerpf(0.44, 0.98, sin(t0 * PI))
		var ao1: float = lerpf(0.44, 0.98, sin(t1 * PI))
		var c_p0: Color = Color(ao0, 1.0, 0.0, 1.0)
		var c_p1: Color = Color(ao1, 1.0, 0.0, 1.0)
		var c_pf0: Color = Color(ao0 * 0.88, 1.0, 0.0, 1.0)
		var c_pf1: Color = Color(ao1 * 0.88, 1.0, 0.0, 1.0)
		var c_pb0: Color = Color(ao0 * 0.62, 1.0, 0.0, 1.0)
		var c_pb1: Color = Color(ao1 * 0.62, 1.0, 0.0, 1.0)
		var c_pbd0: Color = Color(ao0 * 0.5456, 1.0, 0.0, 1.0)
		var c_pbd1: Color = Color(ao1 * 0.5456, 1.0, 0.0, 1.0)

		var v_leaf0: float = (x0 + page_hx) * leaf_uv_scale
		var v_leaf1: float = (x1 + page_hx) * leaf_uv_scale
		var dx: float = x1 - x0
		var dz: float = z1 - z0
		var fore_n: Vector3 = Vector3(dz, 0.0, -dx).normalized()
		if fore_n.z > 0.0:
			fore_n = -fore_n

		_emit_quad(
			st,
			Vector3(x0, -page_hy, z0), Vector3(x0, page_hy, z0),
			Vector3(x1, page_hy, z1), Vector3(x1, -page_hy, z1),
			Vector2(-page_hy * span_uv_scale, v_leaf0), Vector2(page_hy * span_uv_scale, v_leaf0),
			Vector2(page_hy * span_uv_scale, v_leaf1), Vector2(-page_hy * span_uv_scale, v_leaf1),
			c_pf0, c_pf0, c_pf1, c_pf1,
			fore_n, 2, true
		)
		_emit_quad(
			st,
			Vector3(x0, page_hy, z0), Vector3(x0, page_hy, page_z_back),
			Vector3(x1, page_hy, page_z_back), Vector3(x1, page_hy, z1),
			Vector2(z0 * span_uv_scale, v_leaf0), Vector2(page_z_back * span_uv_scale, v_leaf0),
			Vector2(page_z_back * span_uv_scale, v_leaf1), Vector2(z1 * span_uv_scale, v_leaf1),
			c_p0, c_pb0, c_pb1, c_p1,
			Vector3.UP, -1, true
		)
		_emit_quad(
			st,
			Vector3(x0, -page_hy, page_z_back), Vector3(x0, -page_hy, z0),
			Vector3(x1, -page_hy, z1), Vector3(x1, -page_hy, page_z_back),
			Vector2(page_z_back * span_uv_scale, v_leaf0), Vector2(z0 * span_uv_scale, v_leaf0),
			Vector2(z1 * span_uv_scale, v_leaf1), Vector2(page_z_back * span_uv_scale, v_leaf1),
			c_pbd0, c_pf0, c_pf1, c_pbd1,
			Vector3.DOWN, -1, true
		)

	var mesh: ArrayMesh = _finalize_surface(st)
	mesh.surface_set_name(0, "shelf_book_lod")
	return mesh


static func sample_open_page_arch_y(
	u_from_gutter: float,
	arch_height: float = 0.010
) -> float:
	var u: float = clampf(u_from_gutter, 0.0, 1.0)
	var h: float = maxf(arch_height, 0.0)
	if u <= 0.0 or h <= 0.0:
		return 0.0

	var k: float = 0.0
	if u <= OPEN_PAGE_ARCH_PEAK_U:
		var t: float = u / OPEN_PAGE_ARCH_PEAK_U
		k = 1.0 - pow(1.0 - t, 2.2)
	else:
		var t: float = smoothstep(OPEN_PAGE_ARCH_PEAK_U, 1.0, u)
		k = lerpf(1.0, 0.35, t)
	return h * k


static func sample_open_page_arch_slope(
	u: float,
	arch_height: float = 0.010,
	page_width: float = 0.21
) -> float:
	var clamped_u: float = clampf(u, 0.0, 1.0)
	var h: float = maxf(arch_height, 0.0)
	var safe_w: float = maxf(page_width, 0.04)
	if h <= 0.0:
		return 0.0
	if clamped_u <= OPEN_PAGE_ARCH_PEAK_U:
		var t: float = clamped_u / OPEN_PAGE_ARCH_PEAK_U
		var dk_du: float = (2.2 / OPEN_PAGE_ARCH_PEAK_U) * pow(maxf(1.0 - t, 0.0), 1.2)
		return (h / safe_w) * dk_du
	var span: float = 1.0 - OPEN_PAGE_ARCH_PEAK_U
	var s: float = clampf((clamped_u - OPEN_PAGE_ARCH_PEAK_U) / span, 0.0, 1.0)
	var dk_du: float = -0.65 * (6.0 * s * (1.0 - s)) / span
	return (h / safe_w) * dk_du


static func build_open_book_block_mesh(
	page_width: float = 0.21,
	page_depth: float = 0.28,
	block_thickness: float = 0.022,
	is_right_side: bool = true,
	arch_height: float = 0.010,
	segments: int = 8
) -> ArrayMesh:
	var safe_w: float = maxf(page_width, 0.04)
	var safe_d: float = maxf(page_depth, 0.05)
	var safe_t: float = maxf(block_thickness, 0.004)
	var safe_arch: float = clampf(arch_height, 0.0, 0.06)
	var segs: int = clampi(segments, OPEN_BOOK_MIN_SEGMENTS, OPEN_BOOK_MAX_SEGMENTS)

	var dir_x: float = 1.0 if is_right_side else -1.0
	var hz: float = safe_d * 0.5

	var xs: PackedFloat32Array = PackedFloat32Array()
	var ys: PackedFloat32Array = PackedFloat32Array()
	var us: PackedFloat32Array = PackedFloat32Array()
	xs.resize(segs + 1)
	ys.resize(segs + 1)
	us.resize(segs + 1)

	for k: int in range(segs + 1):
		var u: float = float(k) / float(segs)
		us[k] = u
		xs[k] = dir_x * u * safe_w
		ys[k] = safe_t + sample_open_page_arch_y(u, safe_arch)

	# --- SUPERFÍCIE 0: FACE SUPERIOR DA PÁGINA (UV [0, 1] x [0, 1] + AO NO GUTTER) ---
	var st_top: SurfaceTool = SurfaceTool.new()
	st_top.begin(Mesh.PRIMITIVE_TRIANGLES)

	for s: int in range(segs):
		var u0: float = us[s]
		var u1: float = us[s + 1]
		var x0: float = xs[s]
		var x1: float = xs[s + 1]
		var y0: float = ys[s]
		var y1: float = ys[s + 1]

		var uv_x0: float = u0 if is_right_side else (1.0 - u0)
		var uv_x1: float = u1 if is_right_side else (1.0 - u1)

		var ao0: float = lerpf(0.38, 1.0, smoothstep(0.0, 0.30, u0))
		var ao1: float = lerpf(0.38, 1.0, smoothstep(0.0, 0.30, u1))
		var c0: Color = _gray(ao0)
		var c1: Color = _gray(ao1)

		var dx: float = x1 - x0
		var dy: float = y1 - y0
		var exp_n: Vector3 = Vector3(-dy * dir_x, absf(dx), 0.0).normalized()
		if exp_n.y < 0.0:
			exp_n = -exp_n

		_emit_quad(
			st_top,
			Vector3(x0, y0, -hz),
			Vector3(x1, y1, -hz),
			Vector3(x1, y1, hz),
			Vector3(x0, y0, hz),
			Vector2(uv_x0, 0.0), Vector2(uv_x1, 0.0), Vector2(uv_x1, 1.0), Vector2(uv_x0, 1.0),
			c0, c1, c1, c0,
			exp_n,
			1
		)

	st_top.generate_normals()
	st_top.generate_tangents()
	st_top.index()
	var mesh: ArrayMesh = st_top.commit()
	mesh.surface_set_name(0, "page_top")

	# --- SUPERFÍCIE 1: LATERAIS DO MAÇO DE PÁGINAS (PAGE EDGES) ---
	var st_edges: SurfaceTool = SurfaceTool.new()
	st_edges.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_edges.set_smooth_group(-1)

	var leaf_uv_y_scale: float = 16.0
	var edge_uv_u_scale: float = 3.8

	for s: int in range(segs):
		var u0: float = us[s]
		var u1: float = us[s + 1]
		var x0: float = xs[s]
		var x1: float = xs[s + 1]
		var y0: float = ys[s]
		var y1: float = ys[s + 1]

		var g0: float = lerpf(0.42, 0.96, smoothstep(0.0, 0.25, u0))
		var g1: float = lerpf(0.42, 0.96, smoothstep(0.0, 0.25, u1))
		var c_top0: Color = _gray(g0)
		var c_top1: Color = _gray(g1)
		var c_bot0: Color = _gray(g0 * 0.56)
		var c_bot1: Color = _gray(g1 * 0.56)

		var eu0: float = u0 * safe_w * edge_uv_u_scale
		var eu1: float = u1 * safe_w * edge_uv_u_scale
		var ev0: float = y0 * leaf_uv_y_scale
		var ev1: float = y1 * leaf_uv_y_scale

		# Borda superior em -Z (normal -Z)
		_emit_quad(
			st_edges,
			Vector3(x0, 0.0, -hz),
			Vector3(x0, y0, -hz),
			Vector3(x1, y1, -hz),
			Vector3(x1, 0.0, -hz),
			Vector2(eu0, 0.0), Vector2(eu0, ev0), Vector2(eu1, ev1), Vector2(eu1, 0.0),
			c_bot0, c_top0, c_top1, c_bot1,
			Vector3(0.0, 0.0, -1.0),
			-1
		)
		# Borda inferior em +Z (normal +Z)
		_emit_quad(
			st_edges,
			Vector3(x1, 0.0, hz),
			Vector3(x1, y1, hz),
			Vector3(x0, y0, hz),
			Vector3(x0, 0.0, hz),
			Vector2(eu1, 0.0), Vector2(eu1, ev1), Vector2(eu0, ev0), Vector2(eu0, 0.0),
			c_bot1, c_top1, c_top0, c_bot0,
			Vector3(0.0, 0.0, 1.0),
			-1
		)

	# Corte frontal externo (u = 1.0)
	var x_outer: float = xs[segs]
	var y_outer: float = ys[segs]
	var ev_outer: float = y_outer * leaf_uv_y_scale
	var outer_u_span: float = safe_d * edge_uv_u_scale
	_emit_quad(
		st_edges,
		Vector3(x_outer, 0.0, -hz),
		Vector3(x_outer, y_outer, -hz),
		Vector3(x_outer, y_outer, hz),
		Vector3(x_outer, 0.0, hz),
		Vector2(0.0, 0.0), Vector2(0.0, ev_outer), Vector2(outer_u_span, ev_outer), Vector2(outer_u_span, 0.0),
		_gray(0.56), _gray(0.96), _gray(0.96), _gray(0.56),
		Vector3(dir_x, 0.0, 0.0),
		-1
	)

	# Parede do gutter (u = 0.0)
	var y_gutter: float = ys[0]
	var ev_gutter: float = y_gutter * leaf_uv_y_scale
	_emit_quad(
		st_edges,
		Vector3(0.0, 0.0, hz),
		Vector3(0.0, y_gutter, hz),
		Vector3(0.0, y_gutter, -hz),
		Vector3(0.0, 0.0, -hz),
		Vector2(0.0, 0.0), Vector2(0.0, ev_gutter), Vector2(outer_u_span, ev_gutter), Vector2(outer_u_span, 0.0),
		_gray(0.38), _gray(0.44), _gray(0.44), _gray(0.38),
		Vector3(-dir_x, 0.0, 0.0),
		-1
	)

	# Base plana inferior (y = 0.0)
	_emit_quad(
		st_edges,
		Vector3(0.0, 0.0, -hz),
		Vector3(x_outer, 0.0, -hz),
		Vector3(x_outer, 0.0, hz),
		Vector3(0.0, 0.0, hz),
		Vector2(0.0, 0.0), Vector2(1.0, 0.0), Vector2(1.0, 1.0), Vector2(0.0, 1.0),
		_gray(0.42), _gray(0.50), _gray(0.50), _gray(0.42),
		Vector3.DOWN,
		-1
	)

	st_edges.generate_normals()
	st_edges.generate_tangents()
	st_edges.index()
	st_edges.commit(mesh)
	mesh.surface_set_name(1, "page_edges")

	return mesh


static func build_open_book_cover_mesh(
	page_width: float = 0.21,
	page_depth: float = 0.28,
	cover_thickness: float = 0.008,
	spine_gap: float = 0.024,
	overhang: float = 0.007
) -> ArrayMesh:
	var safe_w: float = maxf(page_width, 0.04)
	var safe_d: float = maxf(page_depth, 0.05)
	var safe_t: float = clampf(cover_thickness, 0.003, 0.025)
	var safe_gap: float = clampf(spine_gap, 0.008, safe_w * 0.5)
	var safe_over: float = clampf(overhang, 0.002, 0.030)

	var total_d: float = safe_d + safe_over * 2.0
	var board_w: float = safe_w + safe_over
	var board_bevel: float = clampf(safe_t * 0.24, 0.0006, 0.0022)
	var board_center_x: float = safe_gap * 0.5 + board_w * 0.5
	var spine_t: float = maxf(safe_t * 0.68, 0.002)
	var spine_bevel: float = clampf(spine_t * 0.22, 0.0005, 0.0016)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	# 1. Capa dura esquerda (-X)
	var left_ao: Dictionary = {
		"top": 0.92,
		"bottom": 0.46,
		"left": 0.94,
		"right": 0.48,
		"front": 0.92,
		"back": 0.92,
		"bevel_top": 0.96,
		"bevel_bottom": 0.52,
	}
	_add_beveled_box(
		st,
		Vector3(-board_center_x, safe_t * 0.5, 0.0),
		Vector3(board_w, safe_t, total_d),
		board_bevel,
		2,
		left_ao,
		Vector2(0.0, 0.0)
	)

	# 2. Capa dura direita (+X)
	var right_ao: Dictionary = {
		"top": 0.92,
		"bottom": 0.46,
		"left": 0.48,
		"right": 0.94,
		"front": 0.92,
		"back": 0.92,
		"bevel_top": 0.96,
		"bevel_bottom": 0.52,
	}
	_add_beveled_box(
		st,
		Vector3(board_center_x, safe_t * 0.5, 0.0),
		Vector3(board_w, safe_t, total_d),
		board_bevel,
		2,
		right_ao,
		Vector2(0.41, 0.23)
	)

	# 3. Lombada central rebaixada ligando as duas capas (AO escuro na calha da lombada)
	var spine_ao: Dictionary = {
		"top": 0.40,
		"bottom": 0.44,
		"left": 0.42,
		"right": 0.42,
		"front": 0.68,
		"back": 0.68,
		"bevel_top": 0.46,
		"bevel_bottom": 0.48,
	}
	_add_beveled_box(
		st,
		Vector3(0.0, spine_t * 0.5, 0.0),
		Vector3(safe_gap + board_bevel * 1.5, spine_t, total_d - 0.002),
		spine_bevel,
		2,
		spine_ao,
		Vector2(0.19, 0.07)
	)

	return _finalize_surface(st)


static func build_open_book_back_and_spine_mesh(
	page_width: float = 0.21,
	page_depth: float = 0.28,
	cover_thickness: float = 0.005,
	spine_thickness: float = 0.016,
	overhang: float = 0.007
) -> ArrayMesh:
	var safe_w: float = maxf(page_width, 0.04)
	var safe_d: float = maxf(page_depth, 0.05)
	var safe_t: float = clampf(cover_thickness, 0.003, 0.025)
	var safe_spine: float = clampf(spine_thickness, 0.008, safe_w * 0.5)
	var safe_over: float = clampf(overhang, 0.002, 0.030)

	var total_d: float = safe_d + safe_over * 2.0
	var board_w: float = safe_w + safe_over
	var board_bevel: float = clampf(safe_t * 0.24, 0.0006, 0.0022)
	var board_center_x: float = safe_spine * 0.5 + board_w * 0.5
	var spine_t: float = maxf(safe_t * 0.68, 0.002)
	var spine_bevel: float = clampf(spine_t * 0.22, 0.0005, 0.0016)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	# 1. Capa dura direita (+X) apoiada em y >= 0
	var right_ao: Dictionary = {
		"top": 0.92,
		"bottom": 0.46,
		"left": 0.48,
		"right": 0.94,
		"front": 0.92,
		"back": 0.92,
		"bevel_top": 0.96,
		"bevel_bottom": 0.52,
	}
	_add_beveled_box(
		st,
		Vector3(board_center_x, safe_t * 0.5, 0.0),
		Vector3(board_w, safe_t, total_d),
		board_bevel,
		2,
		right_ao,
		Vector2(0.41, 0.23)
	)

	# 2. Lombada central apoiada sobre o tampo (AO escuro na calha)
	var spine_ao: Dictionary = {
		"top": 0.40,
		"bottom": 0.44,
		"left": 0.42,
		"right": 0.42,
		"front": 0.68,
		"back": 0.68,
		"bevel_top": 0.46,
		"bevel_bottom": 0.48,
	}
	_add_beveled_box(
		st,
		Vector3(0.0, spine_t * 0.5, 0.0),
		Vector3(safe_spine + board_bevel * 1.5, spine_t, total_d - 0.002),
		spine_bevel,
		2,
		spine_ao,
		Vector2(0.19, 0.07)
	)

	var mesh: ArrayMesh = _finalize_surface(st)
	mesh.surface_set_name(0, "back_and_spine")
	return mesh


static func build_open_book_front_cover_mesh(
	page_width: float = 0.21,
	page_depth: float = 0.28,
	cover_thickness: float = 0.005,
	overhang: float = 0.007
) -> ArrayMesh:
	var safe_w: float = maxf(page_width, 0.04)
	var safe_d: float = maxf(page_depth, 0.05)
	var safe_t: float = clampf(cover_thickness, 0.003, 0.025)
	var safe_over: float = clampf(overhang, 0.002, 0.030)

	var total_d: float = safe_d + safe_over * 2.0
	var board_w: float = safe_w + safe_over
	var board_bevel: float = clampf(safe_t * 0.24, 0.0006, 0.0022)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	# Folha da capa frontal a partir da dobradiça x=0.0 até -(page_width + overhang)
	var left_ao: Dictionary = {
		"top": 0.92,
		"bottom": 0.46,
		"left": 0.94,
		"right": 0.48,
		"front": 0.92,
		"back": 0.92,
		"bevel_top": 0.96,
		"bevel_bottom": 0.52,
	}
	_add_beveled_box(
		st,
		Vector3(-board_w * 0.5, safe_t * 0.5, 0.0),
		Vector3(board_w, safe_t, total_d),
		board_bevel,
		2,
		left_ao,
		Vector2(0.0, 0.0)
	)

	var mesh: ArrayMesh = _finalize_surface(st)
	mesh.surface_set_name(0, "front_cover")
	return mesh


static func build_turning_leaf_mesh(
	page_width: float = 0.21,
	page_depth: float = 0.28,
	segments: int = 8
) -> ArrayMesh:
	var safe_w: float = maxf(page_width, 0.04)
	var safe_d: float = maxf(page_depth, 0.05)
	var segs: int = clampi(segments, 4, 16)
	var hz: float = safe_d * 0.5

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)

	for s: int in range(segs):
		var u0: float = float(s) / float(segs)
		var u1: float = float(s + 1) / float(segs)
		var x0: float = u0 * safe_w
		var x1: float = u1 * safe_w
		_emit_quad(
			st,
			Vector3(x0, 0.0, -hz),
			Vector3(x1, 0.0, -hz),
			Vector3(x1, 0.0, hz),
			Vector3(x0, 0.0, hz),
			Vector2(u0, 0.0),
			Vector2(u1, 0.0),
			Vector2(u1, 1.0),
			Vector2(u0, 1.0),
			Color.WHITE,
			Color.WHITE,
			Color.WHITE,
			Color.WHITE,
			Vector3.UP,
			1
		)

	var mesh: ArrayMesh = _finalize_surface(st)
	mesh.surface_set_name(0, "turning_leaf")
	return mesh


static func build_floor_compass_ring_mesh(
	inner_radius: float = 1.65,
	outer_radius: float = 1.71,
	thickness: float = 0.003,
	segments: int = 48
) -> ArrayMesh:
	var safe_inner: float = maxf(inner_radius, 0.15)
	var safe_outer: float = maxf(outer_radius, safe_inner + 0.01)
	var safe_thick: float = clampf(thickness, 0.001, 0.03)
	var segs: int = clampi(segments, 16, 64)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var c_in: Color = _gray(0.76)
	var c_out: Color = _gray(0.88)
	var inv_segs: float = 1.0 / float(segs)

	# 1. Anel circular plano em y = safe_thick
	for s: int in range(segs):
		var a0: float = 0.0 if s == 0 else float(s) * TAU * inv_segs
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * TAU * inv_segs
		var p_in0: Vector3 = Vector3(cos(a0) * safe_inner, safe_thick, sin(a0) * safe_inner)
		var p_out0: Vector3 = Vector3(cos(a0) * safe_outer, safe_thick, sin(a0) * safe_outer)
		var p_out1: Vector3 = Vector3(cos(a1) * safe_outer, safe_thick, sin(a1) * safe_outer)
		var p_in1: Vector3 = Vector3(cos(a1) * safe_inner, safe_thick, sin(a1) * safe_inner)
		_emit_quad(
			st,
			p_in0, p_out0, p_out1, p_in1,
			Vector2(p_in0.x * 1.5, p_in0.z * 1.5),
			Vector2(p_out0.x * 1.5, p_out0.z * 1.5),
			Vector2(p_out1.x * 1.5, p_out1.z * 1.5),
			Vector2(p_in1.x * 1.5, p_in1.z * 1.5),
			c_in, c_out, c_out, c_in,
			Vector3.UP,
			-1
		)

	# 2. Quatro marcações cardeais discretas (prismas pentagonais com ponta para fora)
	var y_top: float = safe_thick * 1.45
	var r_start: float = safe_inner - 0.025
	var r_mid: float = safe_outer + 0.018
	var r_tip: float = safe_outer + 0.048
	var half_w: float = clampf((safe_outer - safe_inner) * 0.34, 0.012, 0.032)
	var c_mark_top: Color = _gray(0.98)
	var c_mark_side_top: Color = _gray(0.88)
	var c_mark_side_bot: Color = _gray(0.68)

	for m_idx: int in range(4):
		var ang: float = float(m_idx) * PI * 0.5
		var rad: Vector3 = Vector3(cos(ang), 0.0, sin(ang))
		var tan: Vector3 = Vector3(-sin(ang), 0.0, cos(ang))

		var b0: Vector3 = rad * r_start - tan * half_w
		var b1: Vector3 = rad * r_start + tan * half_w
		var b2: Vector3 = rad * r_mid + tan * half_w
		var b3: Vector3 = rad * r_tip
		var b4: Vector3 = rad * r_mid - tan * half_w

		var t0: Vector3 = Vector3(b0.x, y_top, b0.z)
		var t1: Vector3 = Vector3(b1.x, y_top, b1.z)
		var t2: Vector3 = Vector3(b2.x, y_top, b2.z)
		var t3: Vector3 = Vector3(b3.x, y_top, b3.z)
		var t4: Vector3 = Vector3(b4.x, y_top, b4.z)

		# Face superior (corpo + ponta)
		_emit_quad(
			st,
			t0, t1, t2, t4,
			Vector2(t0.x * 1.5, t0.z * 1.5),
			Vector2(t1.x * 1.5, t1.z * 1.5),
			Vector2(t2.x * 1.5, t2.z * 1.5),
			Vector2(t4.x * 1.5, t4.z * 1.5),
			c_mark_top, c_mark_top, c_mark_top, c_mark_top,
			Vector3.UP,
			-1
		)
		_emit_tri(
			st,
			t4, t2, t3,
			Vector2(t4.x * 1.5, t4.z * 1.5),
			Vector2(t2.x * 1.5, t2.z * 1.5),
			Vector2(t3.x * 1.5, t3.z * 1.5),
			c_mark_top, c_mark_top, c_mark_top,
			Vector3.UP,
			-1
		)

		# 5 paredes laterais apoiadas em y = 0.0
		var ring_bot: Array[Vector3] = [b0, b1, b2, b3, b4]
		var ring_top: Array[Vector3] = [t0, t1, t2, t3, t4]
		var poly_center: Vector3 = (b0 + b1 + b2 + b3 + b4) * 0.2
		for e_idx: int in range(5):
			var next_idx: int = (e_idx + 1) % 5
			var eb0: Vector3 = ring_bot[e_idx]
			var eb1: Vector3 = ring_bot[next_idx]
			var et1: Vector3 = ring_top[next_idx]
			var et0: Vector3 = ring_top[e_idx]
			var edge_vec: Vector3 = eb1 - eb0
			var edge_len: float = maxf(edge_vec.length(), 0.001)
			var out_n: Vector3 = Vector3(edge_vec.z, 0.0, -edge_vec.x).normalized()
			var mid_pt: Vector3 = (eb0 + eb1) * 0.5
			if out_n.dot(mid_pt - poly_center) < 0.0:
				out_n = -out_n
			_emit_quad(
				st,
				eb0, eb1, et1, et0,
				Vector2(0.0, 0.0),
				Vector2(edge_len * 2.0, 0.0),
				Vector2(edge_len * 2.0, y_top * 2.0),
				Vector2(0.0, y_top * 2.0),
				c_mark_side_bot, c_mark_side_bot, c_mark_side_top, c_mark_side_top,
				out_n,
				-1
			)

	var mesh: ArrayMesh = _finalize_surface(st)
	mesh.surface_set_name(0, "floor_compass_ring")
	return mesh


static func build_desk_lectern_mesh(
	width: float = 0.44,
	depth: float = 0.28,
	board_height: float = 0.28,
	tilt_deg: float = 26.0
) -> Dictionary:
	var safe_w: float = maxf(width, 0.22)
	var safe_d: float = maxf(depth, 0.16)
	var safe_bh: float = maxf(board_height, 0.16)
	var tilt_rad: float = deg_to_rad(clampf(tilt_deg, 15.0, 65.0))
	var base_h: float = 0.018
	var board_t: float = 0.014
	var pivot: Vector3 = Vector3(0.0, base_h, safe_d * 0.5 - 0.022)
	var board_basis: Basis = Basis(Vector3.RIGHT, tilt_rad)
	var board_xf: Transform3D = Transform3D(board_basis, pivot)

	# --- MADEIRA NOBRE (base chanfrada + placa inclinada + travessa + escoras) ---
	var st_wood: SurfaceTool = SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_wood.set_smooth_group(-1)

	var base_ao: Dictionary = {
		"top": 0.90,
		"bottom": 0.42,
		"left": 0.84,
		"right": 0.84,
		"front": 0.88,
		"back": 0.72,
		"bevel_top": 0.88,
		"bevel_bottom": 0.46,
	}
	_add_beveled_box(
		st_wood,
		Vector3(0.0, base_h * 0.5, 0.0),
		Vector3(safe_w, base_h, safe_d),
		0.003,
		0,
		base_ao,
		Vector2(0.05, 0.11)
	)

	var board_ao: Dictionary = {
		"top": 0.96,
		"bottom": 0.54,
		"left": 0.84,
		"right": 0.84,
		"front": 0.80,
		"back": 0.82,
		"bevel_top": 0.94,
		"bevel_bottom": 0.58,
	}
	_add_transformed_beveled_box(
		st_wood,
		board_xf,
		Vector3(0.0, board_t * 0.5, -safe_bh * 0.5),
		Vector3(safe_w, board_t, safe_bh),
		0.0028,
		0,
		board_ao,
		Vector2(0.23, 0.37)
	)

	# Travessa horizontal traseira apoiada na base
	var bar_h: float = 0.012
	var bar_d: float = 0.022
	var bar_z: float = -safe_d * 0.36
	var bar_y: float = base_h + bar_h * 0.5
	_add_simple_box(
		st_wood,
		Vector3(0.0, bar_y, bar_z),
		Vector3(safe_w * 0.76, bar_h, bar_d),
		0,
		0.48,
		0.76,
		Vector2(0.13, 0.41)
	)

	# Duas escoras traseiras ligando a travessa ao verso da placa a 62% da altura
	var attach_local: Vector3 = Vector3(0.0, 0.0, -safe_bh * 0.62)
	var attach_pos: Vector3 = board_xf * attach_local
	var foot_pos: Vector3 = Vector3(0.0, base_h + bar_h * 0.8, bar_z)
	var strut_vec: Vector3 = attach_pos - foot_pos
	var strut_len: float = maxf(strut_vec.length(), 0.04)
	var strut_mid_yz: Vector3 = (foot_pos + attach_pos) * 0.5
	var strut_y_axis: Vector3 = strut_vec / strut_len
	var strut_z_axis: Vector3 = Vector3.RIGHT.cross(strut_y_axis).normalized()
	var strut_basis: Basis = Basis(Vector3.RIGHT, strut_y_axis, strut_z_axis)
	var strut_size: Vector3 = Vector3(0.020, strut_len, 0.016)
	for side_sign: float in [-1.0, 1.0]:
		var strut_x: float = side_sign * safe_w * 0.30
		var strut_xf: Transform3D = Transform3D(
			strut_basis,
			Vector3(strut_x, strut_mid_yz.y, strut_mid_yz.z)
		)
		_add_transformed_simple_box(
			st_wood,
			strut_xf,
			Vector3.ZERO,
			strut_size,
			1,
			0.50,
			0.78,
			Vector2(0.31 + side_sign * 0.07, 0.19)
		)

	var wood_mesh: ArrayMesh = _finalize_surface(st_wood)
	wood_mesh.surface_set_name(0, "lectern_wood")

	# --- LATÃO (friso/batente inferior + 2 grampos externos baixos) ---
	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_brass.set_smooth_group(-1)

	var lip_h: float = board_t + 0.009
	var lip_y_min: float = 0.004
	var lip_size: Vector3 = Vector3(safe_w - 0.008, lip_h, 0.010)
	var lip_center_local: Vector3 = Vector3(0.0, lip_y_min + lip_h * 0.5, 0.004)
	var lip_ao: Dictionary = {
		"top": 0.98,
		"bottom": 0.64,
		"left": 0.88,
		"right": 0.88,
		"front": 0.96,
		"back": 0.82,
		"bevel_top": 0.96,
		"bevel_bottom": 0.68,
	}
	_add_transformed_beveled_box(
		st_brass,
		board_xf,
		lip_center_local,
		lip_size,
		0.0018,
		0,
		lip_ao,
		Vector2(0.0, 0.0)
	)

	# Dois grampos externos baixos sobre o batente (sem invadir o rodapé das páginas)
	var cleat_y_top: float = lip_y_min + lip_h
	for side_sign: float in [-1.0, 1.0]:
		var rx: float = side_sign * safe_w * 0.42
		_add_transformed_simple_box(
			st_brass,
			board_xf,
			Vector3(rx, cleat_y_top + 0.001, 0.004),
			Vector3(0.016, 0.006, 0.008),
			1,
			0.78,
			0.96,
			Vector2(0.11, 0.23)
		)
		_add_transformed_simple_box(
			st_brass,
			board_xf,
			Vector3(rx, cleat_y_top + 0.0025, 0.000),
			Vector3(0.014, 0.004, 0.010),
			2,
			0.82,
			0.98,
			Vector2(0.29, 0.17)
		)

	var brass_mesh: ArrayMesh = _finalize_surface(st_brass)
	brass_mesh.surface_set_name(0, "lectern_brass")

	return {
		"wood_mesh": wood_mesh,
		"brass_mesh": brass_mesh,
	}


static func build_desk_mode_switch_mesh(
	base_width: float = 0.095,
	base_depth: float = 0.064,
	base_height: float = 0.018,
	lever_height: float = 0.042
) -> Dictionary:
	var safe_w: float = maxf(base_width, 0.06)
	var safe_d: float = maxf(base_depth, 0.04)
	var safe_bh: float = maxf(base_height, 0.012)
	var safe_lh: float = maxf(lever_height, 0.024)
	var plate_h: float = 0.004
	var plate_w: float = safe_w * 0.78
	var plate_d: float = safe_d * 0.72
	var segs: int = 10

	# 1. Base pequena chanfrada de madeira (y = 0.0 .. safe_bh)
	var st_wood: SurfaceTool = SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_wood.set_smooth_group(-1)
	var base_ao: Dictionary = {
		"top": 0.92,
		"bottom": 0.42,
		"left": 0.84,
		"right": 0.84,
		"front": 0.88,
		"back": 0.76,
		"bevel_top": 0.90,
		"bevel_bottom": 0.48,
	}
	_add_beveled_box(
		st_wood,
		Vector3(0.0, safe_bh * 0.5, 0.0),
		Vector3(safe_w, safe_bh, safe_d),
		0.0028,
		0,
		base_ao,
		Vector2(0.07, 0.13)
	)
	var base_wood_mesh: ArrayMesh = _finalize_surface(st_wood)
	base_wood_mesh.surface_set_name(0, "switch_base_wood")

	# 2. Plaquinha de latão + colarinho central + 2 pinos indicadores laterais (Texto / Imagem)
	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_brass.set_smooth_group(-1)
	var plate_ao: Dictionary = {
		"top": 0.98,
		"bottom": 0.62,
		"left": 0.88,
		"right": 0.88,
		"front": 0.92,
		"back": 0.84,
		"bevel_top": 0.95,
		"bevel_bottom": 0.65,
	}
	_add_beveled_box(
		st_brass,
		Vector3(0.0, safe_bh + plate_h * 0.5, 0.0),
		Vector3(plate_w, plate_h, plate_d),
		0.0012,
		0,
		plate_ao,
		Vector2(0.0, 0.0)
	)

	var collar_y0: float = safe_bh + plate_h
	var collar_y1: float = collar_y0 + 0.007
	_add_lathe_strip(st_brass, 0.011, collar_y0, 0.84, 0.10, 0.0085, collar_y1, 0.96, 0.35, segs, 1.0, 1)
	_add_lathe_cap(st_brass, 0.0085, collar_y1, segs, true, 0.94, 0.40)

	# 2 pinos marcadores laterais (esquerda = Texto, direita = Imagem)
	for side_sign: float in [-1.0, 1.0]:
		var px: float = side_sign * plate_w * 0.36
		_add_simple_box(
			st_brass,
			Vector3(px, collar_y0 + 0.0022, 0.0),
			Vector3(0.0045, 0.0044, 0.010),
			1,
			0.78,
			0.96,
			Vector2(0.19 + side_sign * 0.05, 0.27)
		)

	var base_brass_mesh: ArrayMesh = _finalize_surface(st_brass)
	base_brass_mesh.surface_set_name(0, "switch_base_brass")

	# 3. Alavanca basculante centrada no pivô (0, 0, 0), crescendo em +Y (0 .. safe_lh)
	var st_lever: SurfaceTool = SurfaceTool.new()
	st_lever.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_lever.set_smooth_group(-1)
	var stem_top_y: float = safe_lh * 0.72
	var knob_mid_y: float = safe_lh * 0.86
	_add_lathe_cap(st_lever, 0.0042, 0.0, segs, false, 0.70, 0.0)
	_add_lathe_strip(st_lever, 0.0042, 0.0, 0.76, 0.0, 0.0032, stem_top_y, 0.92, 0.65, segs, 1.0, 1)
	_add_lathe_strip(st_lever, 0.0032, stem_top_y, 0.90, 0.65, 0.0076, knob_mid_y, 0.98, 0.84, segs, 1.0, 2)
	_add_lathe_strip(st_lever, 0.0076, knob_mid_y, 0.98, 0.84, 0.0046, safe_lh, 0.96, 0.96, segs, 1.0, 2)
	_add_lathe_cap(st_lever, 0.0046, safe_lh, segs, true, 0.98, 1.0)
	var lever_mesh: ArrayMesh = _finalize_surface(st_lever)
	lever_mesh.surface_set_name(0, "switch_lever")

	return {
		"base_wood_mesh": base_wood_mesh,
		"base_brass_mesh": base_brass_mesh,
		"lever_mesh": lever_mesh,
		"lever_pivot_local": Vector3(0.0, collar_y0 + 0.002, 0.0),
	}


static func build_taygeta_pillar_mesh(
	radius: float = 0.24,
	height: float = 12.0
) -> Dictionary:
	var safe_r: float = maxf(radius, 0.10)
	var safe_h: float = maxf(height, 2.5)
	var segs: int = 8

	var plinth_h: float = minf(0.38, safe_h * 0.10)
	var cap_h: float = minf(0.42, safe_h * 0.10)
	var plinth_r: float = safe_r * 1.38
	var shaft_bot_r: float = safe_r
	var shaft_top_r: float = safe_r * 0.88
	var cap_r: float = safe_r * 1.34

	# Madeira: plinto + transição + fuste octogonal + capitel + topo (88 tris)
	var st_wood: SurfaceTool = SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	_add_lathe_strip(st_wood, plinth_r, 0.0, 0.44, 0.0, plinth_r, plinth_h * 0.72, 0.72, 0.08, segs, 1.0, -1)
	_add_lathe_strip(st_wood, plinth_r, plinth_h * 0.72, 0.78, 0.08, shaft_bot_r, plinth_h, 0.62, 0.12, segs, 1.0, -1)
	_add_lathe_strip(st_wood, shaft_bot_r, plinth_h, 0.76, 0.12, shaft_top_r, safe_h - cap_h, 0.90, 0.86, segs, 1.0, -1)
	_add_lathe_strip(st_wood, shaft_top_r, safe_h - cap_h, 0.66, 0.86, cap_r, safe_h - cap_h * 0.35, 0.92, 0.94, segs, 1.0, -1)
	_add_lathe_strip(st_wood, cap_r, safe_h - cap_h * 0.35, 0.94, 0.94, cap_r, safe_h, 0.96, 1.0, segs, 1.0, -1)
	_add_lathe_cap(st_wood, cap_r, safe_h, segs, true, 0.88, 0.95)
	var wood_mesh: ArrayMesh = _finalize_surface(st_wood)
	wood_mesh.surface_set_name(0, "taygeta_pillar_wood")

	# Latão: 3 colares chanfrados (96 tris -> total 184 tris <= 220)
	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	var collar_ys: Array[float] = [
		plinth_h + 0.06,
		minf(3.65, safe_h * 0.45),
		safe_h - cap_h - 0.06,
	]
	for c_idx: int in range(collar_ys.size()):
		var cy: float = collar_ys[c_idx]
		var frac: float = clampf((cy - plinth_h) / maxf(safe_h - plinth_h - cap_h, 0.1), 0.0, 1.0)
		var local_r: float = lerpf(shaft_bot_r, shaft_top_r, frac)
		var outer_r: float = local_r + maxf(safe_r * 0.18, 0.032)
		var half_h: float = 0.055
		_add_lathe_strip(st_brass, local_r, cy - half_h, 0.68, 0.0, outer_r, cy, 0.96, 0.5, segs, 1.0, -1)
		_add_lathe_strip(st_brass, outer_r, cy, 0.98, 0.5, local_r, cy + half_h, 0.72, 1.0, segs, 1.0, -1)
	var brass_mesh: ArrayMesh = _finalize_surface(st_brass)
	brass_mesh.surface_set_name(0, "taygeta_pillar_brass")

	return {
		"wood_mesh": wood_mesh,
		"brass_mesh": brass_mesh,
	}


static func build_taygeta_gallery_arc_mesh(
	radius: float = 8.4,
	arc_rad: float = 0.52,
	deck_depth: float = 1.15,
	rail_height: float = 0.92
) -> Dictionary:
	var safe_r: float = maxf(radius, 2.0)
	var safe_arc: float = clampf(arc_rad, 0.12, PI * 0.5)
	var safe_depth: float = clampf(deck_depth, 0.55, 2.5)
	var safe_rail_h: float = clampf(rail_height, 0.45, 1.5)
	var arc_segs: int = 4

	var r_in: float = safe_r - safe_depth * 0.5
	var r_out: float = safe_r + safe_depth * 0.5
	var y_top: float = 0.0
	var y_bot: float = -0.14
	var y_lip: float = -0.24
	var r_lip: float = minf(r_in + 0.14, r_out - 0.10)

	# Madeira: deck arqueado com moldura inferior frontal (56 tris)
	var st_wood: SurfaceTool = SurfaceTool.new()
	st_wood.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_wood.set_smooth_group(-1)
	var c_top: Color = _gray(0.90)
	var c_bot: Color = _gray(0.46)
	var c_inner: Color = _gray(0.84)
	var c_outer: Color = _gray(0.58)
	var c_cap: Color = _gray(0.68)

	for s: int in range(arc_segs):
		var t0: float = float(s) / float(arc_segs)
		var t1: float = float(s + 1) / float(arc_segs)
		var a0: float = lerpf(-safe_arc * 0.5, safe_arc * 0.5, t0)
		var a1: float = lerpf(-safe_arc * 0.5, safe_arc * 0.5, t1)
		var am: float = (a0 + a1) * 0.5
		var n_in: Vector3 = Vector3(-sin(am), 0.0, cos(am)).normalized()
		var n_out: Vector3 = -n_in

		var p_in_t0: Vector3 = Vector3(sin(a0) * r_in, y_top, -cos(a0) * r_in)
		var p_in_t1: Vector3 = Vector3(sin(a1) * r_in, y_top, -cos(a1) * r_in)
		var p_out_t0: Vector3 = Vector3(sin(a0) * r_out, y_top, -cos(a0) * r_out)
		var p_out_t1: Vector3 = Vector3(sin(a1) * r_out, y_top, -cos(a1) * r_out)

		var p_in_l0: Vector3 = Vector3(sin(a0) * r_in, y_lip, -cos(a0) * r_in)
		var p_in_l1: Vector3 = Vector3(sin(a1) * r_in, y_lip, -cos(a1) * r_in)
		var p_lip_l0: Vector3 = Vector3(sin(a0) * r_lip, y_lip, -cos(a0) * r_lip)
		var p_lip_l1: Vector3 = Vector3(sin(a1) * r_lip, y_lip, -cos(a1) * r_lip)
		var p_out_b0: Vector3 = Vector3(sin(a0) * r_out, y_bot, -cos(a0) * r_out)
		var p_out_b1: Vector3 = Vector3(sin(a1) * r_out, y_bot, -cos(a1) * r_out)

		_emit_quad(st_wood, p_in_t0, p_out_t0, p_out_t1, p_in_t1, Vector2(t0 * 2.0, 0.0), Vector2(t0 * 2.0, 1.0), Vector2(t1 * 2.0, 1.0), Vector2(t1 * 2.0, 0.0), c_top, c_top, c_top, c_top, Vector3.UP, -1)
		_emit_quad(st_wood, p_lip_l0, p_lip_l1, p_out_b1, p_out_b0, Vector2(t0 * 2.0, 0.0), Vector2(t1 * 2.0, 0.0), Vector2(t1 * 2.0, 1.0), Vector2(t0 * 2.0, 1.0), c_bot, c_bot, c_bot, c_bot, Vector3.DOWN, -1)
		_emit_quad(st_wood, p_in_l0, p_in_l1, p_in_t1, p_in_t0, Vector2(t0 * 2.0, 0.0), Vector2(t1 * 2.0, 0.0), Vector2(t1 * 2.0, 0.35), Vector2(t0 * 2.0, 0.35), c_bot, c_bot, c_inner, c_inner, n_in, -1)
		_emit_quad(st_wood, p_out_b0, p_out_t0, p_out_t1, p_out_b1, Vector2(t0 * 2.0, 0.0), Vector2(t0 * 2.0, 0.25), Vector2(t1 * 2.0, 0.25), Vector2(t1 * 2.0, 0.0), c_outer, c_outer, c_outer, c_outer, n_out, -1)
		_emit_quad(st_wood, p_in_l0, p_lip_l0, p_lip_l1, p_in_l1, Vector2(t0 * 2.0, 0.0), Vector2(t0 * 2.0, 0.2), Vector2(t1 * 2.0, 0.2), Vector2(t1 * 2.0, 0.0), c_bot, c_bot, c_bot, c_bot, Vector3.DOWN, -1)
		var p_lip_b0: Vector3 = Vector3(sin(a0) * r_lip, y_bot, -cos(a0) * r_lip)
		var p_lip_b1: Vector3 = Vector3(sin(a1) * r_lip, y_bot, -cos(a1) * r_lip)
		_emit_quad(st_wood, p_lip_l0, p_lip_b0, p_lip_b1, p_lip_l1, Vector2(t0 * 2.0, 0.0), Vector2(t0 * 2.0, 0.15), Vector2(t1 * 2.0, 0.15), Vector2(t1 * 2.0, 0.0), c_bot, c_bot, c_bot, c_bot, n_out, -1)

	for end_sign: float in [-1.0, 1.0]:
		var ea: float = end_sign * safe_arc * 0.5
		var tan_n: Vector3 = Vector3(cos(ea) * end_sign, 0.0, sin(ea) * end_sign).normalized()
		var ei_t: Vector3 = Vector3(sin(ea) * r_in, y_top, -cos(ea) * r_in)
		var eo_t: Vector3 = Vector3(sin(ea) * r_out, y_top, -cos(ea) * r_out)
		var eo_b: Vector3 = Vector3(sin(ea) * r_out, y_bot, -cos(ea) * r_out)
		var ei_l: Vector3 = Vector3(sin(ea) * r_in, y_lip, -cos(ea) * r_in)
		_emit_quad(st_wood, ei_l, ei_t, eo_t, eo_b, Vector2(0.0, 0.0), Vector2(0.0, 0.3), Vector2(1.0, 0.3), Vector2(1.0, 0.0), c_cap, c_cap, c_cap, c_cap, tan_n, -1)

	var wood_mesh: ArrayMesh = _finalize_surface(st_wood)
	wood_mesh.surface_set_name(0, "taygeta_gallery_wood")

	# Latão: corrimão superior + travessa intermediária + 3 balaústres verticais (100 tris -> total 156 <= 240)
	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_brass.set_smooth_group(-1)
	var rail_r: float = r_in + 0.055
	var c_brass_hi: Color = _gray(0.95)
	var c_brass_lo: Color = _gray(0.70)

	var rail_specs: Array[Dictionary] = [
		{"y": safe_rail_h, "hw": 0.026, "hh": 0.022},
		{"y": safe_rail_h * 0.48, "hw": 0.015, "hh": 0.014},
	]
	for spec: Dictionary in rail_specs:
		var ry: float = float(spec["y"])
		var hw: float = float(spec["hw"])
		var hh: float = float(spec["hh"])
		for s: int in range(arc_segs):
			var t0: float = float(s) / float(arc_segs)
			var t1: float = float(s + 1) / float(arc_segs)
			var a0: float = lerpf(-safe_arc * 0.5, safe_arc * 0.5, t0)
			var a1: float = lerpf(-safe_arc * 0.5, safe_arc * 0.5, t1)
			var am: float = (a0 + a1) * 0.5
			var n_in: Vector3 = Vector3(-sin(am), 0.0, cos(am)).normalized()
			var n_out: Vector3 = -n_in

			var ri: float = rail_r - hw
			var ro: float = rail_r + hw
			var y0: float = ry - hh
			var y1: float = ry + hh
			var i00: Vector3 = Vector3(sin(a0) * ri, y0, -cos(a0) * ri)
			var i10: Vector3 = Vector3(sin(a1) * ri, y0, -cos(a1) * ri)
			var i11: Vector3 = Vector3(sin(a1) * ri, y1, -cos(a1) * ri)
			var i01: Vector3 = Vector3(sin(a0) * ri, y1, -cos(a0) * ri)
			var o00: Vector3 = Vector3(sin(a0) * ro, y0, -cos(a0) * ro)
			var o10: Vector3 = Vector3(sin(a1) * ro, y0, -cos(a1) * ro)
			var o11: Vector3 = Vector3(sin(a1) * ro, y1, -cos(a1) * ro)
			var o01: Vector3 = Vector3(sin(a0) * ro, y1, -cos(a0) * ro)

			_emit_quad(st_brass, i01, o01, o11, i11, Vector2(t0, 0.0), Vector2(t0, 0.2), Vector2(t1, 0.2), Vector2(t1, 0.0), c_brass_hi, c_brass_hi, c_brass_hi, c_brass_hi, Vector3.UP, -1)
			_emit_quad(st_brass, o00, i00, i10, o10, Vector2(t0, 0.0), Vector2(t0, 0.2), Vector2(t1, 0.2), Vector2(t1, 0.0), c_brass_lo, c_brass_lo, c_brass_lo, c_brass_lo, Vector3.DOWN, -1)
			_emit_quad(st_brass, i00, i10, i11, i01, Vector2(t0, 0.0), Vector2(t1, 0.0), Vector2(t1, 0.2), Vector2(t0, 0.2), c_brass_lo, c_brass_lo, c_brass_hi, c_brass_hi, n_in, -1)
			_emit_quad(st_brass, o10, o00, o01, o11, Vector2(t0, 0.0), Vector2(t1, 0.0), Vector2(t1, 0.2), Vector2(t0, 0.2), c_brass_lo, c_brass_lo, c_brass_hi, c_brass_hi, n_out, -1)

	for b_frac: float in [-0.36, 0.0, 0.36]:
		var ba: float = safe_arc * b_frac
		var bp: Vector3 = Vector3(sin(ba) * rail_r, safe_rail_h * 0.5, -cos(ba) * rail_r)
		var b_basis: Basis = Basis(Vector3.UP, -ba)
		_add_transformed_simple_box(
			st_brass,
			Transform3D(b_basis, bp),
			Vector3.ZERO,
			Vector3(0.028, safe_rail_h, 0.028),
			1,
			0.70,
			0.94,
			Vector2(0.1, 0.2)
		)

	var brass_mesh: ArrayMesh = _finalize_surface(st_brass)
	brass_mesh.surface_set_name(0, "taygeta_gallery_brass")

	return {
		"wood_mesh": wood_mesh,
		"brass_mesh": brass_mesh,
	}


static func build_taygeta_monolith_bay_mesh(
	width: float = 2.15,
	height: float = 3.55,
	depth: float = 0.44,
	shelf_levels: int = 6
) -> ArrayMesh:
	var safe_w: float = maxf(width, 0.60)
	var safe_h: float = maxf(height, 1.20)
	var safe_d: float = maxf(depth, 0.22)
	var levels: int = clampi(shelf_levels, 2, 8)
	var frame_t: float = 0.055
	var back_t: float = 0.032
	var inner_w: float = maxf(safe_w - frame_t * 2.0, 0.20)
	var inner_h: float = maxf(safe_h - frame_t * 2.0, 0.50)
	var inner_d: float = maxf(safe_d - back_t, 0.10)
	var side_x: float = safe_w * 0.5 - frame_t * 0.5
	var side_y: float = frame_t + inner_h * 0.5

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	# Base, cornija superior, laterais, painel traseiro (+Z) e friso superior (72 tris)
	_add_simple_box(st, Vector3(0.0, frame_t * 0.5, 0.0), Vector3(safe_w, frame_t, safe_d), 0, 0.46, 0.78, Vector2(0.0, 0.0))
	_add_simple_box(st, Vector3(0.0, safe_h - frame_t * 0.5, -0.015), Vector3(safe_w + 0.06, frame_t, safe_d + 0.03), 0, 0.52, 0.90, Vector2(0.11, 0.17))
	_add_simple_box(st, Vector3(-side_x, side_y, 0.0), Vector3(frame_t, inner_h, safe_d), 1, 0.48, 0.84, Vector2(0.23, 0.05))
	_add_simple_box(st, Vector3(side_x, side_y, 0.0), Vector3(frame_t, inner_h, safe_d), 1, 0.48, 0.84, Vector2(0.37, 0.09))
	_add_simple_box(st, Vector3(0.0, side_y, safe_d * 0.5 - back_t * 0.5), Vector3(inner_w, inner_h, back_t), 1, 0.36, 0.54, Vector2(0.07, 0.31))
	_add_simple_box(st, Vector3(0.0, safe_h - frame_t - 0.045, -safe_d * 0.5 + 0.02), Vector3(inner_w, 0.09, 0.04), 0, 0.56, 0.86, Vector2(0.19, 0.43))

	# Prateleiras internas (12 tris cada; para 6 níveis = 60 tris -> total 132 <= 260)
	var band_h: float = inner_h / float(levels)
	var board_t: float = 0.036
	for lv: int in range(1, levels):
		var by: float = frame_t + float(lv) * band_h - board_t * 0.5
		_add_simple_box(st, Vector3(0.0, by, -back_t * 0.5), Vector3(inner_w, board_t, inner_d), 0, 0.44, 0.80, Vector2(0.05 * float(lv), 0.13 * float(lv)))

	var mesh: ArrayMesh = _finalize_surface(st)
	mesh.surface_set_name(0, "taygeta_monolith_bay")
	return mesh


static func build_concentric_brass_ring_mesh(
	radius: float = 5.2,
	band_width: float = 0.055,
	segments: int = 48
) -> ArrayMesh:
	var safe_r: float = maxf(radius, 0.25)
	var safe_bw: float = clampf(band_width, 0.012, 0.40)
	var segs: int = clampi(segments, 16, 96)
	var r_in: float = maxf(safe_r - safe_bw * 0.5, 0.05)
	var r_out: float = safe_r + safe_bw * 0.5
	var y_pos: float = 0.003

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)
	var c_in: Color = _gray(0.80)
	var c_out: Color = _gray(0.94)
	var inv_segs: float = 1.0 / float(segs)

	for s: int in range(segs):
		var a0: float = 0.0 if s == 0 else float(s) * TAU * inv_segs
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * TAU * inv_segs
		var p_in0: Vector3 = Vector3(cos(a0) * r_in, y_pos, sin(a0) * r_in)
		var p_out0: Vector3 = Vector3(cos(a0) * r_out, y_pos, sin(a0) * r_out)
		var p_out1: Vector3 = Vector3(cos(a1) * r_out, y_pos, sin(a1) * r_out)
		var p_in1: Vector3 = Vector3(cos(a1) * r_in, y_pos, sin(a1) * r_in)
		_emit_quad(
			st,
			p_in0, p_out0, p_out1, p_in1,
			Vector2(p_in0.x * 0.5, p_in0.z * 0.5),
			Vector2(p_out0.x * 0.5, p_out0.z * 0.5),
			Vector2(p_out1.x * 0.5, p_out1.z * 0.5),
			Vector2(p_in1.x * 0.5, p_in1.z * 0.5),
			c_in, c_out, c_out, c_in,
			Vector3.UP,
			-1
		)

	var mesh: ArrayMesh = _finalize_surface(st)
	mesh.surface_set_name(0, "concentric_brass_ring")
	return mesh


static func build_taygeta_bookshelf_drum_mesh(
	radius: float,
	floor_height: float,
	floor_count: int,
	segments: int = 24,
	start_floor: int = 0
) -> ArrayMesh:
	var safe_r: float = maxf(radius, 2.0)
	var safe_fh: float = maxf(floor_height, 1.5)
	var safe_floors: int = clampi(floor_count, 1, 20)
	var safe_start: int = clampi(start_floor, 0, safe_floors)
	var segs: int = clampi(segments, 8, 48)
	if safe_start >= safe_floors:
		return ArrayMesh.new()

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var c_bot: Color = _gray(0.92)
	var c_top: Color = _gray(0.64)
	var inv_segs: float = 1.0 / float(segs)

	for f: int in range(safe_start, safe_floors):
		var y0: float = float(f) * safe_fh
		var y1: float = float(f + 1) * safe_fh
		var v_bot: float = float(safe_floors - f)
		var v_top: float = float(safe_floors - f - 1)
		for s: int in range(segs):
			var a0: float = float(s) * inv_segs * TAU
			var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * inv_segs * TAU
			var am: float = (float(s) + 0.5) * inv_segs * TAU
			var n_in: Vector3 = Vector3(-sin(am), 0.0, cos(am)).normalized()

			var p00: Vector3 = Vector3(sin(a0) * safe_r, y0, -cos(a0) * safe_r)
			var p10: Vector3 = Vector3(sin(a1) * safe_r, y0, -cos(a1) * safe_r)
			var p11: Vector3 = Vector3(sin(a1) * safe_r, y1, -cos(a1) * safe_r)
			var p01: Vector3 = Vector3(sin(a0) * safe_r, y1, -cos(a0) * safe_r)

			var u0: float = float(s)
			var u1: float = float(s + 1)
			_emit_quad(
				st,
				p00, p10, p11, p01,
				Vector2(u0, v_bot), Vector2(u1, v_bot), Vector2(u1, v_top), Vector2(u0, v_top),
				c_bot, c_bot, c_top, c_top,
				n_in,
				-1
			)

	var mesh: ArrayMesh = _finalize_surface(st, false)
	mesh.surface_set_name(0, "taygeta_bookshelf_drum")
	return mesh


static func build_taygeta_stone_shell_mesh(
	radius: float,
	floor_height: float,
	floor_count: int,
	segments: int = 24,
	deck_depth: float = 1.05,
	open_ground_floor: bool = false
) -> ArrayMesh:
	var safe_r: float = maxf(radius, 2.5)
	var safe_fh: float = maxf(floor_height, 1.5)
	var safe_floors: int = clampi(floor_count, 1, 20)
	var segs: int = clampi(segments, 8, 48)
	var safe_depth: float = clampf(deck_depth, 0.45, safe_r * 0.35)

	var total_h: float = float(safe_floors) * safe_fh
	var r_inner: float = safe_r - safe_depth
	var r_outer: float = safe_r - 0.01
	var slab_thick: float = 0.24
	var inv_segs: float = 1.0 / float(segs)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var c_fascia_bot: Color = _gray(0.86)
	var c_fascia_top: Color = _gray(1.00)
	var c_soffit_in: Color = _gray(0.24)
	var c_soffit_out: Color = _gray(0.14)
	var c_top_in: Color = _gray(0.76)
	var c_top_out: Color = _gray(0.56)
	var c_cornice_bot: Color = _gray(0.72)
	var c_cornice_top: Color = _gray(0.88)
	var c_cornice_soffit_in: Color = _gray(0.18)
	var c_cornice_soffit_out: Color = _gray(0.10)
	var c_cap_dark: Color = _gray(0.02)

	# 1. Anéis de laje de varanda nos andares superiores (lv = 1 .. safe_floors - 1)
	for lv: int in range(1, safe_floors):
		var fy: float = float(lv) * safe_fh
		var fy_bot: float = fy - slab_thick
		var fy_top: float = fy
		if open_ground_floor and lv == 1:
			fy_bot = maxf(fy - slab_thick, 3.55)
			fy_top = fy_bot + slab_thick
		for s: int in range(segs):
			var a0: float = float(s) * inv_segs * TAU
			var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * inv_segs * TAU
			var am: float = (float(s) + 0.5) * inv_segs * TAU
			var n_in: Vector3 = Vector3(-sin(am), 0.0, cos(am)).normalized()
			var u0: float = float(s)
			var u1: float = float(s + 1)

			var i_b0: Vector3 = Vector3(sin(a0) * r_inner, fy_bot, -cos(a0) * r_inner)
			var i_b1: Vector3 = Vector3(sin(a1) * r_inner, fy_bot, -cos(a1) * r_inner)
			var i_t1: Vector3 = Vector3(sin(a1) * r_inner, fy_top, -cos(a1) * r_inner)
			var i_t0: Vector3 = Vector3(sin(a0) * r_inner, fy_top, -cos(a0) * r_inner)

			var o_b0: Vector3 = Vector3(sin(a0) * r_outer, fy_bot, -cos(a0) * r_outer)
			var o_b1: Vector3 = Vector3(sin(a1) * r_outer, fy_bot, -cos(a1) * r_outer)
			var o_t1: Vector3 = Vector3(sin(a1) * r_outer, fy_top, -cos(a1) * r_outer)
			var o_t0: Vector3 = Vector3(sin(a0) * r_outer, fy_top, -cos(a0) * r_outer)

			# Faixa frontal vertical
			_emit_quad(
				st,
				i_b0, i_b1, i_t1, i_t0,
				Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.25), Vector2(u0, 0.25),
				c_fascia_bot, c_fascia_bot, c_fascia_top, c_fascia_top,
				n_in,
				-1
			)
			# Intradorso escuro
			_emit_quad(
				st,
				i_b0, o_b0, o_b1, i_b1,
				Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0),
				c_soffit_in, c_soffit_out, c_soffit_out, c_soffit_in,
				Vector3.DOWN,
				-1
			)
			# Topo da passarela
			_emit_quad(
				st,
				i_t0, i_t1, o_t1, o_t0,
				Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 1.0), Vector2(u0, 1.0),
				c_top_in, c_top_in, c_top_out, c_top_out,
				Vector3.UP,
				-1
			)

	# 2. Anel de cornija no topo (y = total_h)
	var top_bot_y: float = total_h - slab_thick
	for s: int in range(segs):
		var a0: float = float(s) * inv_segs * TAU
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * inv_segs * TAU
		var am: float = (float(s) + 0.5) * inv_segs * TAU
		var n_in: Vector3 = Vector3(-sin(am), 0.0, cos(am)).normalized()
		var u0: float = float(s)
		var u1: float = float(s + 1)

		var i_b0: Vector3 = Vector3(sin(a0) * r_inner, top_bot_y, -cos(a0) * r_inner)
		var i_b1: Vector3 = Vector3(sin(a1) * r_inner, top_bot_y, -cos(a1) * r_inner)
		var i_t1: Vector3 = Vector3(sin(a1) * r_inner, total_h, -cos(a1) * r_inner)
		var i_t0: Vector3 = Vector3(sin(a0) * r_inner, total_h, -cos(a0) * r_inner)
		var o_b0: Vector3 = Vector3(sin(a0) * r_outer, top_bot_y, -cos(a0) * r_outer)
		var o_b1: Vector3 = Vector3(sin(a1) * r_outer, top_bot_y, -cos(a1) * r_outer)

		_emit_quad(
			st,
			i_b0, i_b1, i_t1, i_t0,
			Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.25), Vector2(u0, 0.25),
			c_cornice_bot, c_cornice_bot, c_cornice_top, c_cornice_top,
			n_in,
			-1
		)
		_emit_quad(
			st,
			i_b0, o_b0, o_b1, i_b1,
			Vector2(u0, 0.0), Vector2(u0, 1.0), Vector2(u1, 1.0), Vector2(u1, 0.0),
			c_cornice_soffit_in, c_cornice_soffit_out, c_cornice_soffit_out, c_cornice_soffit_in,
			Vector3.DOWN,
			-1
		)

	# 3. Tampa circular escura de fechamento no topo (sela 100% o poço negro)
	var cap_center: Vector3 = Vector3(0.0, total_h, 0.0)
	var inv_diam: float = 0.5 / safe_r
	for s: int in range(segs):
		var a0: float = float(s) * inv_segs * TAU
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * inv_segs * TAU
		var p0: Vector3 = Vector3(sin(a0) * safe_r, total_h, -cos(a0) * safe_r)
		var p1: Vector3 = Vector3(sin(a1) * safe_r, total_h, -cos(a1) * safe_r)
		var uv0: Vector2 = Vector2(p0.x * inv_diam + 0.5, p0.z * inv_diam + 0.5)
		var uv1: Vector2 = Vector2(p1.x * inv_diam + 0.5, p1.z * inv_diam + 0.5)
		_emit_tri(st, cap_center, p0, p1, Vector2(0.5, 0.5), uv0, uv1, c_cap_dark, c_cap_dark, c_cap_dark, Vector3.DOWN, -1)

	# 4. Pilastras clássicas verticais entre os vãos (fuste + plinto + capitéis nos andares inferiores)
	var r_back: float = safe_r + 0.01
	var cap_levels: int = mini(safe_floors, 4)
	for k: int in range(segs):
		var ak: float = float(k) * inv_segs * TAU
		var rad: Vector3 = Vector3(sin(ak), 0.0, -cos(ak))
		var tang: Vector3 = Vector3(cos(ak), 0.0, sin(ak))
		var n_in: Vector3 = -rad
		var u_base: float = float(k)

		# Fuste contínuo
		_emit_taygeta_pilaster_segment(st, rad, tang, n_in, 0.0, total_h, safe_r - 0.22, r_back, 0.13, 0.88, 0.62, false, 0.0, u_base)
		# Plinto na base
		_emit_taygeta_pilaster_segment(st, rad, tang, n_in, 0.0, 0.36, safe_r - 0.26, r_back, 0.165, 0.90, 0.66, true, 0.94, u_base)
		# Capitéis sob as lajes nos primeiros andares (legíveis na penumbra)
		for lv: int in range(1, cap_levels + 1):
			var cy_top: float = float(lv) * safe_fh - slab_thick
			if open_ground_floor and lv == 1:
				cy_top = maxf(cy_top, 3.55)
			var cy_bot: float = maxf(cy_top - 0.22, 0.36)
			_emit_taygeta_pilaster_segment(st, rad, tang, n_in, cy_bot, cy_top, safe_r - 0.275, r_back, 0.175, 0.94, 0.68, false, 0.0, u_base)

	var mesh: ArrayMesh = _finalize_surface(st, false)
	mesh.surface_set_name(0, "taygeta_stone_shell")
	return mesh


static func _emit_taygeta_pilaster_segment(
	st: SurfaceTool,
	rad: Vector3,
	tang: Vector3,
	n_in: Vector3,
	y0: float,
	y1: float,
	r_front: float,
	r_back: float,
	half_w: float,
	ao_front: float,
	ao_side: float,
	has_top: bool,
	ao_top: float,
	u_base: float
) -> void:
	var c_f: Color = _gray(ao_front)
	var c_s: Color = _gray(ao_side)
	var fl0: Vector3 = rad * r_front - tang * half_w + Vector3(0.0, y0, 0.0)
	var fr0: Vector3 = rad * r_front + tang * half_w + Vector3(0.0, y0, 0.0)
	var fr1: Vector3 = rad * r_front + tang * half_w + Vector3(0.0, y1, 0.0)
	var fl1: Vector3 = rad * r_front - tang * half_w + Vector3(0.0, y1, 0.0)
	var bl0: Vector3 = rad * r_back - tang * half_w + Vector3(0.0, y0, 0.0)
	var br0: Vector3 = rad * r_back + tang * half_w + Vector3(0.0, y0, 0.0)
	var br1: Vector3 = rad * r_back + tang * half_w + Vector3(0.0, y1, 0.0)
	var bl1: Vector3 = rad * r_back - tang * half_w + Vector3(0.0, y1, 0.0)

	var v0: float = y0 * 0.25
	var v1: float = y1 * 0.25
	var uw: float = maxf(half_w * 2.0, 0.08)
	var ud: float = maxf(r_back - r_front, 0.08)

	_emit_quad(st, fl0, fr0, fr1, fl1, Vector2(u_base, v0), Vector2(u_base + uw, v0), Vector2(u_base + uw, v1), Vector2(u_base, v1), c_f, c_f, c_f, c_f, n_in, -1)
	_emit_quad(st, bl0, fl0, fl1, bl1, Vector2(u_base, v0), Vector2(u_base + ud, v0), Vector2(u_base + ud, v1), Vector2(u_base, v1), c_s, c_s, c_s, c_s, -tang, -1)
	_emit_quad(st, fr0, br0, br1, fr1, Vector2(u_base, v0), Vector2(u_base + ud, v0), Vector2(u_base + ud, v1), Vector2(u_base, v1), c_s, c_s, c_s, c_s, tang, -1)
	if has_top:
		var c_t: Color = _gray(ao_top)
		_emit_quad(st, fl1, fr1, br1, bl1, Vector2(u_base, 0.0), Vector2(u_base + uw, 0.0), Vector2(u_base + uw, ud), Vector2(u_base, ud), c_t, c_t, c_t, c_t, Vector3.UP, -1)


static func build_taygeta_balustrade_ring_mesh(
	inner_radius: float,
	segments: int = 24,
	rail_height: float = 0.94,
	balusters_per_bay: int = 3
) -> ArrayMesh:
	var safe_r: float = maxf(inner_radius, 2.0)
	var segs: int = clampi(segments, 8, 48)
	var safe_h: float = clampf(rail_height, 0.45, 1.50)
	var safe_bpb: int = clampi(balusters_per_bay, 1, 4)

	var r_rail: float = safe_r + 0.05
	var hr_in: float = r_rail - 0.038
	var hr_out: float = r_rail + 0.038
	var hr_bot: float = safe_h - 0.065
	var hr_top: float = safe_h
	var br_r: float = r_rail - 0.025
	var bal_r: float = r_rail - 0.015
	var bal_hw: float = 0.017
	var inv_segs: float = 1.0 / float(segs)

	var st: SurfaceTool = SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	st.set_smooth_group(-1)

	var c_hr_in_b: Color = _gray(0.96)
	var c_hr_in_t: Color = _gray(1.00)
	var c_hr_top: Color = _gray(0.92)
	var c_hr_bot: Color = _gray(0.48)
	var c_low_b: Color = _gray(0.72)
	var c_low_t: Color = _gray(0.84)
	var c_post_apex: Color = _gray(0.96)
	var c_post_side: Color = _gray(0.74)
	var c_bal_b: Color = _gray(0.68)
	var c_bal_t: Color = _gray(0.86)

	for s: int in range(segs):
		var a0: float = float(s) * inv_segs * TAU
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * inv_segs * TAU
		var am: float = (float(s) + 0.5) * inv_segs * TAU
		var n_in: Vector3 = Vector3(-sin(am), 0.0, cos(am)).normalized()
		var u0: float = float(s)
		var u1: float = float(s + 1)

		# 1. Corrimão superior contínuo (interna + topo + inferior)
		var hi_b0: Vector3 = Vector3(sin(a0) * hr_in, hr_bot, -cos(a0) * hr_in)
		var hi_b1: Vector3 = Vector3(sin(a1) * hr_in, hr_bot, -cos(a1) * hr_in)
		var hi_t1: Vector3 = Vector3(sin(a1) * hr_in, hr_top, -cos(a1) * hr_in)
		var hi_t0: Vector3 = Vector3(sin(a0) * hr_in, hr_top, -cos(a0) * hr_in)
		var ho_b0: Vector3 = Vector3(sin(a0) * hr_out, hr_bot, -cos(a0) * hr_out)
		var ho_b1: Vector3 = Vector3(sin(a1) * hr_out, hr_bot, -cos(a1) * hr_out)
		var ho_t1: Vector3 = Vector3(sin(a1) * hr_out, hr_top, -cos(a1) * hr_out)
		var ho_t0: Vector3 = Vector3(sin(a0) * hr_out, hr_top, -cos(a0) * hr_out)

		_emit_quad(st, hi_b0, hi_b1, hi_t1, hi_t0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.2), Vector2(u0, 0.2), c_hr_in_b, c_hr_in_b, c_hr_in_t, c_hr_in_t, n_in, -1)
		_emit_quad(st, hi_t0, hi_t1, ho_t1, ho_t0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.2), Vector2(u0, 0.2), c_hr_top, c_hr_top, c_hr_top, c_hr_top, Vector3.UP, -1)
		_emit_quad(st, hi_b0, ho_b0, ho_b1, hi_b1, Vector2(u0, 0.0), Vector2(u0, 0.2), Vector2(u1, 0.2), Vector2(u1, 0.0), c_hr_bot, c_hr_bot, c_hr_bot, c_hr_bot, Vector3.DOWN, -1)

		# 2. Barra inferior contínua (face interna)
		var lb0: Vector3 = Vector3(sin(a0) * br_r, 0.0, -cos(a0) * br_r)
		var lb1: Vector3 = Vector3(sin(a1) * br_r, 0.0, -cos(a1) * br_r)
		var lt1: Vector3 = Vector3(sin(a1) * br_r, 0.075, -cos(a1) * br_r)
		var lt0: Vector3 = Vector3(sin(a0) * br_r, 0.075, -cos(a0) * br_r)
		_emit_quad(st, lb0, lb1, lt1, lt0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.15), Vector2(u0, 0.15), c_low_b, c_low_b, c_low_t, c_low_t, n_in, -1)

		# 3. Poste principal alinhado à pilastra (perfil em V voltado ao interior)
		var rad_p: Vector3 = Vector3(sin(a0), 0.0, -cos(a0))
		var tan_p: Vector3 = Vector3(cos(a0), 0.0, sin(a0))
		var p_top: float = safe_h + 0.03
		var apex_b: Vector3 = rad_p * (r_rail - 0.055)
		var apex_t: Vector3 = apex_b + Vector3(0.0, p_top, 0.0)
		var sh_l_b: Vector3 = rad_p * (r_rail + 0.015) - tan_p * 0.048
		var sh_l_t: Vector3 = sh_l_b + Vector3(0.0, p_top, 0.0)
		var sh_r_b: Vector3 = rad_p * (r_rail + 0.015) + tan_p * 0.048
		var sh_r_t: Vector3 = sh_r_b + Vector3(0.0, p_top, 0.0)
		var n_pl: Vector3 = (-rad_p - tan_p * 0.65).normalized()
		var n_pr: Vector3 = (-rad_p + tan_p * 0.65).normalized()

		_emit_quad(st, sh_l_b, apex_b, apex_t, sh_l_t, Vector2(u0, 0.0), Vector2(u0 + 0.1, 0.0), Vector2(u0 + 0.1, 1.0), Vector2(u0, 1.0), c_post_side, c_post_apex, c_post_apex, c_post_side, n_pl, -1)
		_emit_quad(st, apex_b, sh_r_b, sh_r_t, apex_t, Vector2(u0, 0.0), Vector2(u0 + 0.1, 0.0), Vector2(u0 + 0.1, 1.0), Vector2(u0, 1.0), c_post_apex, c_post_side, c_post_side, c_post_apex, n_pr, -1)

		# 4. Balaústres finos opacos dentro do vão
		var a1_unwrapped: float = (float(s) + 1.0) * inv_segs * TAU
		for b: int in range(safe_bpb):
			var frac: float = float(b + 1) / float(safe_bpb + 1)
			var ba: float = lerpf(a0, a1_unwrapped, frac)
			var brad: Vector3 = Vector3(sin(ba), 0.0, -cos(ba))
			var btan: Vector3 = Vector3(cos(ba), 0.0, sin(ba))
			var bn: Vector3 = -brad
			var bc: Vector3 = brad * bal_r
			var bb0: Vector3 = bc - btan * bal_hw + Vector3(0.0, 0.070, 0.0)
			var bb1: Vector3 = bc + btan * bal_hw + Vector3(0.0, 0.070, 0.0)
			var bt1: Vector3 = bc + btan * bal_hw + Vector3(0.0, hr_bot + 0.005, 0.0)
			var bt0: Vector3 = bc - btan * bal_hw + Vector3(0.0, hr_bot + 0.005, 0.0)
			var bu: float = u0 + frac
			_emit_quad(st, bb0, bb1, bt1, bt0, Vector2(bu, 0.0), Vector2(bu + 0.08, 0.0), Vector2(bu + 0.08, 0.85), Vector2(bu, 0.85), c_bal_b, c_bal_b, c_bal_t, c_bal_t, bn, -1)

	var mesh: ArrayMesh = _finalize_surface(st, false)
	mesh.surface_set_name(0, "taygeta_balustrade_ring")
	return mesh


static func build_taygeta_central_dais_mesh(
	inner_radius: float = 1.95,
	outer_radius: float = 2.35
) -> Dictionary:
	var safe_inner: float = maxf(inner_radius, 0.80)
	var safe_outer: float = maxf(outer_radius, safe_inner + 0.15)
	var y_step1: float = 0.006
	var y_step2: float = 0.012
	var segs: int = 36
	var brass_segs: int = 32
	var inv_segs: float = 1.0 / float(segs)

	var st_stone: SurfaceTool = SurfaceTool.new()
	st_stone.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_stone.set_smooth_group(-1)

	var center_top: Vector3 = Vector3(0.0, y_step2, 0.0)
	var c_top_center: Color = _gray(0.94)
	var c_top_edge: Color = _gray(0.86)
	var c_riser2_b: Color = _gray(0.56)
	var c_riser2_t: Color = _gray(0.82)
	var c_tread1_in: Color = _gray(0.64)
	var c_tread1_out: Color = _gray(0.84)
	var c_riser1_b: Color = _gray(0.46)
	var c_riser1_t: Color = _gray(0.78)

	for s: int in range(segs):
		var a0: float = float(s) * inv_segs * TAU
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * inv_segs * TAU
		var am: float = (float(s) + 0.5) * inv_segs * TAU
		var n_out: Vector3 = Vector3(sin(am), 0.0, -cos(am)).normalized()
		var u0: float = float(s)
		var u1: float = float(s + 1)

		var in_t0: Vector3 = Vector3(sin(a0) * safe_inner, y_step2, -cos(a0) * safe_inner)
		var in_t1: Vector3 = Vector3(sin(a1) * safe_inner, y_step2, -cos(a1) * safe_inner)
		var in_m0: Vector3 = Vector3(sin(a0) * safe_inner, y_step1, -cos(a0) * safe_inner)
		var in_m1: Vector3 = Vector3(sin(a1) * safe_inner, y_step1, -cos(a1) * safe_inner)

		var out_m0: Vector3 = Vector3(sin(a0) * safe_outer, y_step1, -cos(a0) * safe_outer)
		var out_m1: Vector3 = Vector3(sin(a1) * safe_outer, y_step1, -cos(a1) * safe_outer)
		var out_b0: Vector3 = Vector3(sin(a0) * safe_outer, 0.0, -cos(a0) * safe_outer)
		var out_b1: Vector3 = Vector3(sin(a1) * safe_outer, 0.0, -cos(a1) * safe_outer)

		# Disco superior
		_emit_tri(
			st_stone,
			center_top, in_t0, in_t1,
			Vector2.ZERO,
			Vector2(in_t0.x * 0.45, in_t0.z * 0.45),
			Vector2(in_t1.x * 0.45, in_t1.z * 0.45),
			c_top_center, c_top_edge, c_top_edge,
			Vector3.UP,
			-1
		)
		# Espelho do degrau 2
		_emit_quad(st_stone, in_m0, in_m1, in_t1, in_t0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.1), Vector2(u0, 0.1), c_riser2_b, c_riser2_b, c_riser2_t, c_riser2_t, n_out, -1)
		# Piso do degrau 1
		_emit_quad(
			st_stone,
			in_m0, out_m0, out_m1, in_m1,
			Vector2(in_m0.x * 0.45, in_m0.z * 0.45),
			Vector2(out_m0.x * 0.45, out_m0.z * 0.45),
			Vector2(out_m1.x * 0.45, out_m1.z * 0.45),
			Vector2(in_m1.x * 0.45, in_m1.z * 0.45),
			c_tread1_in, c_tread1_out, c_tread1_out, c_tread1_in,
			Vector3.UP,
			-1
		)
		# Espelho do degrau 1
		_emit_quad(st_stone, out_b0, out_b1, out_m1, out_m0, Vector2(u0, 0.0), Vector2(u1, 0.0), Vector2(u1, 0.1), Vector2(u0, 0.1), c_riser1_b, c_riser1_b, c_riser1_t, c_riser1_t, n_out, -1)

	var stone_mesh: ArrayMesh = _finalize_surface(st_stone, false)
	stone_mesh.surface_set_name(0, "taygeta_central_dais_stone")

	# Filete fino de latão no contorno da plataforma superior
	var st_brass: SurfaceTool = SurfaceTool.new()
	st_brass.begin(Mesh.PRIMITIVE_TRIANGLES)
	st_brass.set_smooth_group(-1)
	var b_in: float = maxf(safe_inner - 0.075, 0.20)
	var b_out: float = maxf(safe_inner - 0.025, b_in + 0.02)
	var b_y: float = 0.0132
	var inv_b_segs: float = 1.0 / float(brass_segs)
	var c_b_in: Color = _gray(0.82)
	var c_b_out: Color = _gray(0.96)

	for s: int in range(brass_segs):
		var a0: float = float(s) * inv_b_segs * TAU
		var a1: float = 0.0 if (s + 1) == brass_segs else float(s + 1) * inv_b_segs * TAU
		var p_in0: Vector3 = Vector3(sin(a0) * b_in, b_y, -cos(a0) * b_in)
		var p_out0: Vector3 = Vector3(sin(a0) * b_out, b_y, -cos(a0) * b_out)
		var p_out1: Vector3 = Vector3(sin(a1) * b_out, b_y, -cos(a1) * b_out)
		var p_in1: Vector3 = Vector3(sin(a1) * b_in, b_y, -cos(a1) * b_in)
		_emit_quad(
			st_brass,
			p_in0, p_out0, p_out1, p_in1,
			Vector2(p_in0.x * 0.5, p_in0.z * 0.5),
			Vector2(p_out0.x * 0.5, p_out0.z * 0.5),
			Vector2(p_out1.x * 0.5, p_out1.z * 0.5),
			Vector2(p_in1.x * 0.5, p_in1.z * 0.5),
			c_b_in, c_b_out, c_b_out, c_b_in,
			Vector3.UP,
			-1
		)

	var brass_mesh: ArrayMesh = _finalize_surface(st_brass)
	brass_mesh.surface_set_name(0, "taygeta_central_dais_brass")

	return {
		"stone_mesh": stone_mesh,
		"brass_mesh": brass_mesh,
	}


static func _finalize_surface(st: SurfaceTool, generate_tangents: bool = true) -> ArrayMesh:
	st.generate_normals()
	if generate_tangents:
		st.generate_tangents()
	st.index()
	return st.commit()


static func _add_lathe_strip(
	st: SurfaceTool,
	r0: float,
	y0: float,
	ao0: float,
	v0: float,
	r1: float,
	y1: float,
	ao1: float,
	v1: float,
	segs: int,
	outward_sign: float,
	smooth_group: int
) -> void:
	var c0: Color = Color(ao0, ao0, ao0, 1.0)
	var c1: Color = Color(ao1, ao1, ao1, 1.0)
	var dy: float = y1 - y0
	var dr: float = r1 - r0
	var nr: float = 0.0
	var ny: float = 1.0

	# Normal sempre consistente independentemente do sentido vertical do perfil (subindo ou descendo)
	if dy > 0.000001:
		nr = dy
		ny = -dr
	elif dy < -0.000001:
		nr = -dy
		ny = dr
	else:
		nr = 0.0
		ny = 1.0

	var inv_segs: float = 1.0 / float(segs)
	for s: int in range(segs):
		var a0: float = 0.0 if s == 0 else float(s) * TAU * inv_segs
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * TAU * inv_segs
		var am: float = (float(s) + 0.5) * TAU * inv_segs
		var u0: float = float(s) * inv_segs
		var u1: float = float(s + 1) * inv_segs

		var p00: Vector3 = Vector3(cos(a0) * r0, y0, sin(a0) * r0)
		var p10: Vector3 = Vector3(cos(a1) * r0, y0, sin(a1) * r0)
		var p11: Vector3 = Vector3(cos(a1) * r1, y1, sin(a1) * r1)
		var p01: Vector3 = Vector3(cos(a0) * r1, y1, sin(a0) * r1)

		var radial: Vector3 = Vector3(cos(am), 0.0, sin(am))
		var expected_n: Vector3 = (radial * nr + Vector3.UP * ny) * outward_sign
		if expected_n.is_zero_approx():
			expected_n = radial * outward_sign
		expected_n = expected_n.normalized()

		_emit_quad(
			st,
			p00, p10, p11, p01,
			Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1),
			c0, c0, c1, c1,
			expected_n,
			smooth_group
		)


static func _add_lathe_cap(
	st: SurfaceTool,
	radius: float,
	y_pos: float,
	segs: int,
	face_up: bool,
	ao_val: float,
	uv_v: float
) -> void:
	var center: Vector3 = Vector3(0.0, y_pos, 0.0)
	var col: Color = Color(ao_val, ao_val, ao_val, 1.0)
	var expected_n: Vector3 = Vector3.UP if face_up else Vector3.DOWN
	var inv_segs: float = 1.0 / float(segs)

	for s: int in range(segs):
		var a0: float = 0.0 if s == 0 else float(s) * TAU * inv_segs
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * TAU * inv_segs
		var p0: Vector3 = Vector3(cos(a0) * radius, y_pos, sin(a0) * radius)
		var p1: Vector3 = Vector3(cos(a1) * radius, y_pos, sin(a1) * radius)
		var uv_c: Vector2 = Vector2(0.5, uv_v)
		var uv_0: Vector2 = Vector2(0.5 + cos(a0) * 0.45, uv_v + sin(a0) * 0.45)
		var uv_1: Vector2 = Vector2(0.5 + cos(a1) * 0.45, uv_v + sin(a1) * 0.45)
		_emit_tri(st, center, p0, p1, uv_c, uv_0, uv_1, col, col, col, expected_n, -1)


static func _add_offset_lathe_strip(
	st: SurfaceTool,
	center_xz: Vector2,
	r0: float,
	y0: float,
	ao0: float,
	v0: float,
	r1: float,
	y1: float,
	ao1: float,
	v1: float,
	segs: int,
	outward_sign: float,
	smooth_group: int
) -> void:
	var c0: Color = Color(ao0, ao0, ao0, 1.0)
	var c1: Color = Color(ao1, ao1, ao1, 1.0)
	var dy: float = y1 - y0
	var dr: float = r1 - r0
	var nr: float = 0.0
	var ny: float = 1.0
	if dy > 0.000001:
		nr = dy
		ny = -dr
	elif dy < -0.000001:
		nr = -dy
		ny = dr
	else:
		nr = 0.0
		ny = 1.0

	var inv_segs: float = 1.0 / float(segs)
	for s: int in range(segs):
		var a0: float = 0.0 if s == 0 else float(s) * TAU * inv_segs
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * TAU * inv_segs
		var am: float = (float(s) + 0.5) * TAU * inv_segs
		var u0: float = float(s) * inv_segs
		var u1: float = float(s + 1) * inv_segs

		var p00: Vector3 = Vector3(center_xz.x + cos(a0) * r0, y0, center_xz.y + sin(a0) * r0)
		var p10: Vector3 = Vector3(center_xz.x + cos(a1) * r0, y0, center_xz.y + sin(a1) * r0)
		var p11: Vector3 = Vector3(center_xz.x + cos(a1) * r1, y1, center_xz.y + sin(a1) * r1)
		var p01: Vector3 = Vector3(center_xz.x + cos(a0) * r1, y1, center_xz.y + sin(a0) * r1)

		var radial: Vector3 = Vector3(cos(am), 0.0, sin(am))
		var expected_n: Vector3 = (radial * nr + Vector3.UP * ny) * outward_sign
		if expected_n.is_zero_approx():
			expected_n = radial * outward_sign
		expected_n = expected_n.normalized()

		_emit_quad(
			st,
			p00, p10, p11, p01,
			Vector2(u0, v0), Vector2(u1, v0), Vector2(u1, v1), Vector2(u0, v1),
			c0, c0, c1, c1,
			expected_n,
			smooth_group
		)


static func _add_offset_lathe_cap(
	st: SurfaceTool,
	center_xz: Vector2,
	radius: float,
	y_pos: float,
	segs: int,
	face_up: bool,
	ao_val: float,
	uv_v: float
) -> void:
	var center: Vector3 = Vector3(center_xz.x, y_pos, center_xz.y)
	var col: Color = Color(ao_val, ao_val, ao_val, 1.0)
	var expected_n: Vector3 = Vector3.UP if face_up else Vector3.DOWN
	var inv_segs: float = 1.0 / float(segs)

	for s: int in range(segs):
		var a0: float = 0.0 if s == 0 else float(s) * TAU * inv_segs
		var a1: float = 0.0 if (s + 1) == segs else float(s + 1) * TAU * inv_segs
		var p0: Vector3 = Vector3(center_xz.x + cos(a0) * radius, y_pos, center_xz.y + sin(a0) * radius)
		var p1: Vector3 = Vector3(center_xz.x + cos(a1) * radius, y_pos, center_xz.y + sin(a1) * radius)
		var uv_c: Vector2 = Vector2(0.5, uv_v)
		var uv_0: Vector2 = Vector2(0.5 + cos(a0) * 0.45, uv_v + sin(a0) * 0.45)
		var uv_1: Vector2 = Vector2(0.5 + cos(a1) * 0.45, uv_v + sin(a1) * 0.45)
		_emit_tri(st, center, p0, p1, uv_c, uv_0, uv_1, col, col, col, expected_n, -1)


static func _add_simple_box(
	st: SurfaceTool,
	center: Vector3,
	size: Vector3,
	grain_axis: int,
	ao_dark: float,
	ao_light: float,
	uv_offset: Vector2 = Vector2.ZERO
) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var x0: float = center.x - hx
	var x1: float = center.x + hx
	var y0: float = center.y - hy
	var y1: float = center.y + hy
	var z0: float = center.z - hz
	var z1: float = center.z + hz

	var cd: Color = Color(ao_dark, ao_dark, ao_dark, 1.0)
	var cl: Color = Color(ao_light, ao_light, ao_light, 1.0)

	_emit_projected_quad(st, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP, grain_axis, uv_offset, cl, cl, cl, cl)
	_emit_projected_quad(st, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3.DOWN, grain_axis, uv_offset, cd, cd, cd, cd)
	_emit_projected_quad(st, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(0.0, 0.0, -1.0), grain_axis, uv_offset, cd, cl, cl, cd)
	_emit_projected_quad(st, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(0.0, 0.0, 1.0), grain_axis, uv_offset, cd, cd, cd, cd)
	_emit_projected_quad(st, Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3.LEFT, grain_axis, uv_offset, cd, cl, cl, cd)
	_emit_projected_quad(st, Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3.RIGHT, grain_axis, uv_offset, cd, cl, cl, cd)


static func _add_beveled_box(
	st: SurfaceTool,
	center: Vector3,
	size: Vector3,
	bevel: float,
	grain_axis: int,
	ao: Dictionary,
	uv_offset: Vector2 = Vector2.ZERO
) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var b: float = clampf(bevel, 0.0005, minf(minf(hx, hy), hz) * 0.45)

	var ox0: float = center.x - hx
	var ox1: float = center.x + hx
	var oy0: float = center.y - hy
	var oy1: float = center.y + hy
	var oz0: float = center.z - hz
	var oz1: float = center.z + hz

	var ix0: float = ox0 + b
	var ix1: float = ox1 - b
	var iy0: float = oy0 + b
	var iy1: float = oy1 - b
	var iz0: float = oz0 + b
	var iz1: float = oz1 - b

	var c_top: Color = _gray(float(ao.get("top", 0.95)))
	var c_bot: Color = _gray(float(ao.get("bottom", 0.55)))
	var c_left: Color = _gray(float(ao.get("left", 0.85)))
	var c_right: Color = _gray(float(ao.get("right", 0.85)))
	var c_front: Color = _gray(float(ao.get("front", 0.92)))
	var c_back: Color = _gray(float(ao.get("back", 0.60)))
	var c_bt: Color = _gray(float(ao.get("bevel_top", 0.88)))
	var c_bb: Color = _gray(float(ao.get("bevel_bottom", 0.50)))

	# 24 vértices das 6 faces centrais recuadas pelo chanfro
	var t00: Vector3 = Vector3(ix0, oy1, iz0)
	var t10: Vector3 = Vector3(ix1, oy1, iz0)
	var t11: Vector3 = Vector3(ix1, oy1, iz1)
	var t01: Vector3 = Vector3(ix0, oy1, iz1)

	var b00: Vector3 = Vector3(ix0, oy0, iz0)
	var b10: Vector3 = Vector3(ix1, oy0, iz0)
	var b11: Vector3 = Vector3(ix1, oy0, iz1)
	var b01: Vector3 = Vector3(ix0, oy0, iz1)

	var f00: Vector3 = Vector3(ix0, iy0, oz0)
	var f10: Vector3 = Vector3(ix1, iy0, oz0)
	var f11: Vector3 = Vector3(ix1, iy1, oz0)
	var f01: Vector3 = Vector3(ix0, iy1, oz0)

	var k00: Vector3 = Vector3(ix0, iy0, oz1)
	var k10: Vector3 = Vector3(ix1, iy0, oz1)
	var k11: Vector3 = Vector3(ix1, iy1, oz1)
	var k01: Vector3 = Vector3(ix0, iy1, oz1)

	var l00: Vector3 = Vector3(ox0, iy0, iz0)
	var l01: Vector3 = Vector3(ox0, iy0, iz1)
	var l11: Vector3 = Vector3(ox0, iy1, iz1)
	var l10: Vector3 = Vector3(ox0, iy1, iz0)

	var r00: Vector3 = Vector3(ox1, iy0, iz0)
	var r01: Vector3 = Vector3(ox1, iy0, iz1)
	var r11: Vector3 = Vector3(ox1, iy1, iz1)
	var r10: Vector3 = Vector3(ox1, iy1, iz0)

	# 1. As 6 faces planas principais (12 triângulos, hard edges -1)
	_emit_projected_quad(st, t00, t10, t11, t01, Vector3.UP, grain_axis, uv_offset, c_top, c_top, c_top, c_top)
	_emit_projected_quad(st, b01, b11, b10, b00, Vector3.DOWN, grain_axis, uv_offset, c_bot, c_bot, c_bot, c_bot)
	_emit_projected_quad(st, f00, f01, f11, f10, Vector3(0.0, 0.0, -1.0), grain_axis, uv_offset, c_front, c_front, c_front, c_front)
	_emit_projected_quad(st, k10, k11, k01, k00, Vector3(0.0, 0.0, 1.0), grain_axis, uv_offset, c_back, c_back, c_back, c_back)
	_emit_projected_quad(st, l01, l11, l10, l00, Vector3.LEFT, grain_axis, uv_offset, c_left, c_left, c_left, c_left)
	_emit_projected_quad(st, r00, r10, r11, r01, Vector3.RIGHT, grain_axis, uv_offset, c_right, c_right, c_right, c_right)

	# 2. As 12 arestas chanfradas (24 triângulos, hard edges -1)
	_emit_projected_quad(st, t00, t10, f11, f01, Vector3(0.0, 1.0, -1.0).normalized(), grain_axis, uv_offset, c_bt, c_bt, c_front, c_front)
	_emit_projected_quad(st, t11, t01, k01, k11, Vector3(0.0, 1.0, 1.0).normalized(), grain_axis, uv_offset, c_bt, c_bt, c_back, c_back)
	_emit_projected_quad(st, t01, t00, l10, l11, Vector3(-1.0, 1.0, 0.0).normalized(), grain_axis, uv_offset, c_bt, c_bt, c_left, c_left)
	_emit_projected_quad(st, t10, t11, r11, r10, Vector3(1.0, 1.0, 0.0).normalized(), grain_axis, uv_offset, c_bt, c_bt, c_right, c_right)

	_emit_projected_quad(st, b10, b00, f00, f10, Vector3(0.0, -1.0, -1.0).normalized(), grain_axis, uv_offset, c_bb, c_bb, c_front, c_front)
	_emit_projected_quad(st, b01, b11, k10, k00, Vector3(0.0, -1.0, 1.0).normalized(), grain_axis, uv_offset, c_bb, c_bb, c_back, c_back)
	_emit_projected_quad(st, b00, b01, l01, l00, Vector3(-1.0, -1.0, 0.0).normalized(), grain_axis, uv_offset, c_bb, c_bb, c_left, c_left)
	_emit_projected_quad(st, b11, b10, r00, r01, Vector3(1.0, -1.0, 0.0).normalized(), grain_axis, uv_offset, c_bb, c_bb, c_right, c_right)

	_emit_projected_quad(st, f00, f01, l10, l00, Vector3(-1.0, 0.0, -1.0).normalized(), grain_axis, uv_offset, c_front, c_front, c_left, c_left)
	_emit_projected_quad(st, f10, f11, r10, r00, Vector3(1.0, 0.0, -1.0).normalized(), grain_axis, uv_offset, c_front, c_front, c_right, c_right)
	_emit_projected_quad(st, k00, k01, l11, l01, Vector3(-1.0, 0.0, 1.0).normalized(), grain_axis, uv_offset, c_back, c_back, c_left, c_left)
	_emit_projected_quad(st, k10, k11, r11, r01, Vector3(1.0, 0.0, 1.0).normalized(), grain_axis, uv_offset, c_back, c_back, c_right, c_right)

	# 3. Os 8 cantos chanfrados (8 triângulos, hard edges -1)
	_emit_projected_tri(st, t00, f01, l10, Vector3(-1.0, 1.0, -1.0).normalized(), grain_axis, uv_offset, c_bt, c_front, c_left)
	_emit_projected_tri(st, t10, r10, f11, Vector3(1.0, 1.0, -1.0).normalized(), grain_axis, uv_offset, c_bt, c_right, c_front)
	_emit_projected_tri(st, t11, k11, r11, Vector3(1.0, 1.0, 1.0).normalized(), grain_axis, uv_offset, c_bt, c_back, c_right)
	_emit_projected_tri(st, t01, l11, k01, Vector3(-1.0, 1.0, 1.0).normalized(), grain_axis, uv_offset, c_bt, c_left, c_back)

	_emit_projected_tri(st, b00, l00, f00, Vector3(-1.0, -1.0, -1.0).normalized(), grain_axis, uv_offset, c_bb, c_left, c_front)
	_emit_projected_tri(st, b10, f10, r00, Vector3(1.0, -1.0, -1.0).normalized(), grain_axis, uv_offset, c_bb, c_front, c_right)
	_emit_projected_tri(st, b11, r01, k10, Vector3(1.0, -1.0, 1.0).normalized(), grain_axis, uv_offset, c_bb, c_right, c_back)
	_emit_projected_tri(st, b01, k00, l01, Vector3(-1.0, -1.0, 1.0).normalized(), grain_axis, uv_offset, c_bb, c_back, c_left)


static func _add_transformed_simple_box(
	st: SurfaceTool,
	xform: Transform3D,
	center: Vector3,
	size: Vector3,
	grain_axis: int,
	ao_dark: float,
	ao_light: float,
	uv_offset: Vector2 = Vector2.ZERO
) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var x0: float = center.x - hx
	var x1: float = center.x + hx
	var y0: float = center.y - hy
	var y1: float = center.y + hy
	var z0: float = center.z - hz
	var z1: float = center.z + hz

	var cd: Color = Color(ao_dark, ao_dark, ao_dark, 1.0)
	var cl: Color = Color(ao_light, ao_light, ao_light, 1.0)

	_emit_transformed_projected_quad(st, xform, Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3.UP, grain_axis, uv_offset, cl, cl, cl, cl)
	_emit_transformed_projected_quad(st, xform, Vector3(x0, y0, z1), Vector3(x1, y0, z1), Vector3(x1, y0, z0), Vector3(x0, y0, z0), Vector3.DOWN, grain_axis, uv_offset, cd, cd, cd, cd)
	_emit_transformed_projected_quad(st, xform, Vector3(x0, y0, z0), Vector3(x0, y1, z0), Vector3(x1, y1, z0), Vector3(x1, y0, z0), Vector3(0.0, 0.0, -1.0), grain_axis, uv_offset, cd, cl, cl, cd)
	_emit_transformed_projected_quad(st, xform, Vector3(x1, y0, z1), Vector3(x1, y1, z1), Vector3(x0, y1, z1), Vector3(x0, y0, z1), Vector3(0.0, 0.0, 1.0), grain_axis, uv_offset, cd, cd, cd, cd)
	_emit_transformed_projected_quad(st, xform, Vector3(x0, y0, z1), Vector3(x0, y1, z1), Vector3(x0, y1, z0), Vector3(x0, y0, z0), Vector3.LEFT, grain_axis, uv_offset, cd, cl, cl, cd)
	_emit_transformed_projected_quad(st, xform, Vector3(x1, y0, z0), Vector3(x1, y1, z0), Vector3(x1, y1, z1), Vector3(x1, y0, z1), Vector3.RIGHT, grain_axis, uv_offset, cd, cl, cl, cd)


static func _add_transformed_beveled_box(
	st: SurfaceTool,
	xform: Transform3D,
	center: Vector3,
	size: Vector3,
	bevel: float,
	grain_axis: int,
	ao: Dictionary,
	uv_offset: Vector2 = Vector2.ZERO
) -> void:
	var hx: float = size.x * 0.5
	var hy: float = size.y * 0.5
	var hz: float = size.z * 0.5
	var b: float = clampf(bevel, 0.0005, minf(minf(hx, hy), hz) * 0.45)

	var ox0: float = center.x - hx
	var ox1: float = center.x + hx
	var oy0: float = center.y - hy
	var oy1: float = center.y + hy
	var oz0: float = center.z - hz
	var oz1: float = center.z + hz

	var ix0: float = ox0 + b
	var ix1: float = ox1 - b
	var iy0: float = oy0 + b
	var iy1: float = oy1 - b
	var iz0: float = oz0 + b
	var iz1: float = oz1 - b

	var c_top: Color = _gray(float(ao.get("top", 0.95)))
	var c_bot: Color = _gray(float(ao.get("bottom", 0.55)))
	var c_left: Color = _gray(float(ao.get("left", 0.85)))
	var c_right: Color = _gray(float(ao.get("right", 0.85)))
	var c_front: Color = _gray(float(ao.get("front", 0.92)))
	var c_back: Color = _gray(float(ao.get("back", 0.60)))
	var c_bt: Color = _gray(float(ao.get("bevel_top", 0.88)))
	var c_bb: Color = _gray(float(ao.get("bevel_bottom", 0.50)))

	var t00: Vector3 = Vector3(ix0, oy1, iz0)
	var t10: Vector3 = Vector3(ix1, oy1, iz0)
	var t11: Vector3 = Vector3(ix1, oy1, iz1)
	var t01: Vector3 = Vector3(ix0, oy1, iz1)

	var b00: Vector3 = Vector3(ix0, oy0, iz0)
	var b10: Vector3 = Vector3(ix1, oy0, iz0)
	var b11: Vector3 = Vector3(ix1, oy0, iz1)
	var b01: Vector3 = Vector3(ix0, oy0, iz1)

	var f00: Vector3 = Vector3(ix0, iy0, oz0)
	var f10: Vector3 = Vector3(ix1, iy0, oz0)
	var f11: Vector3 = Vector3(ix1, iy1, oz0)
	var f01: Vector3 = Vector3(ix0, iy1, oz0)

	var k00: Vector3 = Vector3(ix0, iy0, oz1)
	var k10: Vector3 = Vector3(ix1, iy0, oz1)
	var k11: Vector3 = Vector3(ix1, iy1, oz1)
	var k01: Vector3 = Vector3(ix0, iy1, oz1)

	var l00: Vector3 = Vector3(ox0, iy0, iz0)
	var l01: Vector3 = Vector3(ox0, iy0, iz1)
	var l11: Vector3 = Vector3(ox0, iy1, iz1)
	var l10: Vector3 = Vector3(ox0, iy1, iz0)

	var r00: Vector3 = Vector3(ox1, iy0, iz0)
	var r01: Vector3 = Vector3(ox1, iy0, iz1)
	var r11: Vector3 = Vector3(ox1, iy1, iz1)
	var r10: Vector3 = Vector3(ox1, iy1, iz0)

	_emit_transformed_projected_quad(st, xform, t00, t10, t11, t01, Vector3.UP, grain_axis, uv_offset, c_top, c_top, c_top, c_top)
	_emit_transformed_projected_quad(st, xform, b01, b11, b10, b00, Vector3.DOWN, grain_axis, uv_offset, c_bot, c_bot, c_bot, c_bot)
	_emit_transformed_projected_quad(st, xform, f00, f01, f11, f10, Vector3(0.0, 0.0, -1.0), grain_axis, uv_offset, c_front, c_front, c_front, c_front)
	_emit_transformed_projected_quad(st, xform, k10, k11, k01, k00, Vector3(0.0, 0.0, 1.0), grain_axis, uv_offset, c_back, c_back, c_back, c_back)
	_emit_transformed_projected_quad(st, xform, l01, l11, l10, l00, Vector3.LEFT, grain_axis, uv_offset, c_left, c_left, c_left, c_left)
	_emit_transformed_projected_quad(st, xform, r00, r10, r11, r01, Vector3.RIGHT, grain_axis, uv_offset, c_right, c_right, c_right, c_right)

	_emit_transformed_projected_quad(st, xform, t00, t10, f11, f01, Vector3(0.0, 1.0, -1.0).normalized(), grain_axis, uv_offset, c_bt, c_bt, c_front, c_front)
	_emit_transformed_projected_quad(st, xform, t11, t01, k01, k11, Vector3(0.0, 1.0, 1.0).normalized(), grain_axis, uv_offset, c_bt, c_bt, c_back, c_back)
	_emit_transformed_projected_quad(st, xform, t01, t00, l10, l11, Vector3(-1.0, 1.0, 0.0).normalized(), grain_axis, uv_offset, c_bt, c_bt, c_left, c_left)
	_emit_transformed_projected_quad(st, xform, t10, t11, r11, r10, Vector3(1.0, 1.0, 0.0).normalized(), grain_axis, uv_offset, c_bt, c_bt, c_right, c_right)

	_emit_transformed_projected_quad(st, xform, b10, b00, f00, f10, Vector3(0.0, -1.0, -1.0).normalized(), grain_axis, uv_offset, c_bb, c_bb, c_front, c_front)
	_emit_transformed_projected_quad(st, xform, b01, b11, k10, k00, Vector3(0.0, -1.0, 1.0).normalized(), grain_axis, uv_offset, c_bb, c_bb, c_back, c_back)
	_emit_transformed_projected_quad(st, xform, b00, b01, l01, l00, Vector3(-1.0, -1.0, 0.0).normalized(), grain_axis, uv_offset, c_bb, c_bb, c_left, c_left)
	_emit_transformed_projected_quad(st, xform, b11, b10, r00, r01, Vector3(1.0, -1.0, 0.0).normalized(), grain_axis, uv_offset, c_bb, c_bb, c_right, c_right)

	_emit_transformed_projected_quad(st, xform, f00, f01, l10, l00, Vector3(-1.0, 0.0, -1.0).normalized(), grain_axis, uv_offset, c_front, c_front, c_left, c_left)
	_emit_transformed_projected_quad(st, xform, f10, f11, r10, r00, Vector3(1.0, 0.0, -1.0).normalized(), grain_axis, uv_offset, c_front, c_front, c_right, c_right)
	_emit_transformed_projected_quad(st, xform, k00, k01, l11, l01, Vector3(-1.0, 0.0, 1.0).normalized(), grain_axis, uv_offset, c_back, c_back, c_left, c_left)
	_emit_transformed_projected_quad(st, xform, k10, k11, r11, r01, Vector3(1.0, 0.0, 1.0).normalized(), grain_axis, uv_offset, c_back, c_back, c_right, c_right)

	_emit_transformed_projected_tri(st, xform, t00, f01, l10, Vector3(-1.0, 1.0, -1.0).normalized(), grain_axis, uv_offset, c_bt, c_front, c_left)
	_emit_transformed_projected_tri(st, xform, t10, r10, f11, Vector3(1.0, 1.0, -1.0).normalized(), grain_axis, uv_offset, c_bt, c_right, c_front)
	_emit_transformed_projected_tri(st, xform, t11, k11, r11, Vector3(1.0, 1.0, 1.0).normalized(), grain_axis, uv_offset, c_bt, c_back, c_right)
	_emit_transformed_projected_tri(st, xform, t01, l11, k01, Vector3(-1.0, 1.0, 1.0).normalized(), grain_axis, uv_offset, c_bt, c_left, c_back)

	_emit_transformed_projected_tri(st, xform, b00, l00, f00, Vector3(-1.0, -1.0, -1.0).normalized(), grain_axis, uv_offset, c_bb, c_left, c_front)
	_emit_transformed_projected_tri(st, xform, b10, f10, r00, Vector3(1.0, -1.0, -1.0).normalized(), grain_axis, uv_offset, c_bb, c_front, c_right)
	_emit_transformed_projected_tri(st, xform, b11, r01, k10, Vector3(1.0, -1.0, 1.0).normalized(), grain_axis, uv_offset, c_bb, c_right, c_back)
	_emit_transformed_projected_tri(st, xform, b01, k00, l01, Vector3(-1.0, -1.0, 1.0).normalized(), grain_axis, uv_offset, c_bb, c_back, c_left)


static func _emit_transformed_projected_quad(
	st: SurfaceTool,
	xform: Transform3D,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	v3: Vector3,
	local_normal: Vector3,
	grain_axis: int,
	uv_offset: Vector2,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color
) -> void:
	var expected_normal: Vector3 = (xform.basis * local_normal).normalized()
	_emit_quad(
		st,
		xform * v0,
		xform * v1,
		xform * v2,
		xform * v3,
		_project_uv(v0, local_normal, grain_axis, uv_offset),
		_project_uv(v1, local_normal, grain_axis, uv_offset),
		_project_uv(v2, local_normal, grain_axis, uv_offset),
		_project_uv(v3, local_normal, grain_axis, uv_offset),
		c0, c1, c2, c3,
		expected_normal,
		-1
	)


static func _emit_transformed_projected_tri(
	st: SurfaceTool,
	xform: Transform3D,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	local_normal: Vector3,
	grain_axis: int,
	uv_offset: Vector2,
	c0: Color,
	c1: Color,
	c2: Color
) -> void:
	var expected_normal: Vector3 = (xform.basis * local_normal).normalized()
	_emit_tri(
		st,
		xform * v0,
		xform * v1,
		xform * v2,
		_project_uv(v0, local_normal, grain_axis, uv_offset),
		_project_uv(v1, local_normal, grain_axis, uv_offset),
		_project_uv(v2, local_normal, grain_axis, uv_offset),
		c0, c1, c2,
		expected_normal,
		-1
	)


static func _project_uv(
	pos: Vector3,
	normal: Vector3,
	grain_axis: int,
	uv_offset: Vector2 = Vector2.ZERO
) -> Vector2:
	var ax: float = absf(normal.x)
	var ay: float = absf(normal.y)
	var az: float = absf(normal.z)
	var uv: Vector2 = Vector2.ZERO

	if ay >= ax and ay >= az:
		uv = Vector2(pos.z, pos.x) if grain_axis == 2 else Vector2(pos.x, pos.z)
	elif az >= ax and az >= ay:
		uv = Vector2(pos.y, pos.x) if grain_axis == 1 else Vector2(pos.x, pos.y)
	else:
		uv = Vector2(pos.y, pos.z) if grain_axis == 1 else Vector2(pos.z, pos.y)

	return uv * UV_WORLD_SCALE + uv_offset


static func _emit_projected_quad(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	v3: Vector3,
	expected_normal: Vector3,
	grain_axis: int,
	uv_offset: Vector2,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color
) -> void:
	_emit_quad(
		st,
		v0, v1, v2, v3,
		_project_uv(v0, expected_normal, grain_axis, uv_offset),
		_project_uv(v1, expected_normal, grain_axis, uv_offset),
		_project_uv(v2, expected_normal, grain_axis, uv_offset),
		_project_uv(v3, expected_normal, grain_axis, uv_offset),
		c0, c1, c2, c3,
		expected_normal,
		-1
	)


static func _emit_projected_tri(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	expected_normal: Vector3,
	grain_axis: int,
	uv_offset: Vector2,
	c0: Color,
	c1: Color,
	c2: Color
) -> void:
	_emit_tri(
		st,
		v0, v1, v2,
		_project_uv(v0, expected_normal, grain_axis, uv_offset),
		_project_uv(v1, expected_normal, grain_axis, uv_offset),
		_project_uv(v2, expected_normal, grain_axis, uv_offset),
		c0, c1, c2,
		expected_normal,
		-1
	)


static func _emit_quad(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	v3: Vector3,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	uv3: Vector2,
	c0: Color,
	c1: Color,
	c2: Color,
	c3: Color,
	expected_normal: Vector3,
	smooth_group: int = -1,
	encode_uv2_from_color: bool = false
) -> void:
	# Godot 4 usa winding horário (CW) para front-face: normal = (v2 - v0).cross(v1 - v0)
	var tri_n: Vector3 = (v2 - v0).cross(v1 - v0)
	if tri_n.dot(expected_normal) >= 0.0:
		_push_vert(st, v0, uv0, c0, smooth_group, encode_uv2_from_color)
		_push_vert(st, v1, uv1, c1, smooth_group, encode_uv2_from_color)
		_push_vert(st, v2, uv2, c2, smooth_group, encode_uv2_from_color)

		_push_vert(st, v0, uv0, c0, smooth_group, encode_uv2_from_color)
		_push_vert(st, v2, uv2, c2, smooth_group, encode_uv2_from_color)
		_push_vert(st, v3, uv3, c3, smooth_group, encode_uv2_from_color)
	else:
		_push_vert(st, v0, uv0, c0, smooth_group, encode_uv2_from_color)
		_push_vert(st, v3, uv3, c3, smooth_group, encode_uv2_from_color)
		_push_vert(st, v2, uv2, c2, smooth_group, encode_uv2_from_color)

		_push_vert(st, v0, uv0, c0, smooth_group, encode_uv2_from_color)
		_push_vert(st, v2, uv2, c2, smooth_group, encode_uv2_from_color)
		_push_vert(st, v1, uv1, c1, smooth_group, encode_uv2_from_color)


static func _emit_tri(
	st: SurfaceTool,
	v0: Vector3,
	v1: Vector3,
	v2: Vector3,
	uv0: Vector2,
	uv1: Vector2,
	uv2: Vector2,
	c0: Color,
	c1: Color,
	c2: Color,
	expected_normal: Vector3,
	smooth_group: int = -1
) -> void:
	var tri_n: Vector3 = (v2 - v0).cross(v1 - v0)
	if tri_n.dot(expected_normal) >= 0.0:
		_push_vert(st, v0, uv0, c0, smooth_group)
		_push_vert(st, v1, uv1, c1, smooth_group)
		_push_vert(st, v2, uv2, c2, smooth_group)
	else:
		_push_vert(st, v0, uv0, c0, smooth_group)
		_push_vert(st, v2, uv2, c2, smooth_group)
		_push_vert(st, v1, uv1, c1, smooth_group)


static func _push_vert(
	st: SurfaceTool,
	pos: Vector3,
	uv: Vector2,
	col: Color,
	smooth_group: int,
	encode_uv2_from_color: bool = false
) -> void:
	st.set_smooth_group(smooth_group)
	st.set_color(col)
	st.set_uv(uv)
	if encode_uv2_from_color:
		var mask_id: float = 2.0 if col.g > 0.5 else (1.0 if col.b > 0.5 else 0.0)
		st.set_uv2(Vector2(col.r, mask_id))
	st.add_vertex(pos)


static func _make_uv_offset(index: int, salt: int, seed_val: int) -> Vector2:
	return Vector2(
		_hash_unit(index, salt, seed_val) * 3.7,
		_hash_unit(index, salt + 5, seed_val) * 3.7
	)


static func _gray(v: float) -> Color:
	var g: float = clampf(v, 0.0, 1.0)
	return Color(g, g, g, 1.0)


static func _hash_unit(index: int, salt: int, seed_val: int) -> float:
	var h: int = (2166136261 ^ (index * 374761393) ^ (salt * 668265263) ^ (seed_val * 1274126177)) & 0x7FFFFFFF
	h = ((h ^ (h >> 13)) * 1274126177) & 0x7FFFFFFF
	h = (h ^ (h >> 16)) & 0x7FFFFFFF
	return float(posmod(h, 100000)) / 99999.0