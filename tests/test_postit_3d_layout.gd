class_name TestPostit3DLayout
extends RefCounted

const EPS: float = 0.00001


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_palette_covers_five_colors_and_safe_fallback", "callable": Callable(self, "test_palette_covers_five_colors_and_safe_fallback")},
		{"name": "test_shelf_tab_pos_respects_page_ratio_and_book_bounds", "callable": Callable(self, "test_shelf_tab_pos_respects_page_ratio_and_book_bounds")},
		{"name": "test_desk_page_pos_corners_center_and_stack_without_zfighting", "callable": Callable(self, "test_desk_page_pos_corners_center_and_stack_without_zfighting")},
		{"name": "test_desk_side_tab_pos_separates_left_and_right_blocks", "callable": Callable(self, "test_desk_side_tab_pos_separates_left_and_right_blocks")},
	]


func _near(a: float, b: float) -> bool:
	return absf(a - b) <= EPS


func test_palette_covers_five_colors_and_safe_fallback() -> bool:
	if PostitQuery.VALID_COLORS.size() != 5:
		printerr("  paleta base deveria ter 5 cores")
		return false

	var seen: Array[Color] = []
	for color_key: String in PostitQuery.VALID_COLORS:
		var albedo: Color = Postit3DLayout.get_color_albedo(color_key)
		var emission: Color = Postit3DLayout.get_color_emission(color_key)
		if seen.has(albedo):
			printerr("  albedo repetido para %s" % color_key)
			return false
		seen.append(albedo)
		if not _near(albedo.a, 1.0) or albedo.get_luminance() < 0.3:
			printerr("  albedo invalido/escuro demais para %s" % color_key)
			return false
		if emission.get_luminance() < 0.3 or emission.r > 1.0 or emission.g > 1.0 or emission.b > 1.0:
			printerr("  emissao invalida para %s" % color_key)
			return false

	var yellow_albedo: Color = Postit3DLayout.get_color_albedo("yellow")
	var yellow_emission: Color = Postit3DLayout.get_color_emission("yellow")
	for bad_key: String in ["", "   ", "magenta", "#ff0000"]:
		if Postit3DLayout.get_color_albedo(bad_key) != yellow_albedo:
			printerr("  fallback de albedo falhou para '%s'" % bad_key)
			return false
		if Postit3DLayout.get_color_emission(bad_key) != yellow_emission:
			printerr("  fallback de emissao falhou para '%s'" % bad_key)
			return false
	if Postit3DLayout.get_color_albedo("  PINK ") != Postit3DLayout.get_color_albedo("pink"):
		printerr("  normalizacao de caixa/espacos falhou")
		return false

	if Postit3DLayout.EMISSION_ENERGY < 0.12 or Postit3DLayout.EMISSION_ENERGY > 0.18:
		printerr("  emissao fora da faixa sutil")
		return false
	return _near(Postit3DLayout.ROUGHNESS, 0.88)


func test_shelf_tab_pos_respects_page_ratio_and_book_bounds() -> bool:
	var sizes: Array[Vector3] = [
		Vector3(0.105, 0.36, 0.28),
		Vector3(0.032, 0.32, 0.28),
		Vector3(0.205, 0.40, 0.28),
	]
	var half_t: float = Postit3DLayout.TAB_THICKNESS * 0.5

	for book_size: Vector3 in sizes:
		var half_w: float = book_size.x * 0.5
		var half_h: float = book_size.y * 0.5
		var half_d: float = book_size.z * 0.5

		for edge: String in ["top", "right", "none"]:
			var start_pos: Vector3 = Postit3DLayout.compute_shelf_tab_local_pos(book_size, 0.0, edge, 0)
			var mid_pos: Vector3 = Postit3DLayout.compute_shelf_tab_local_pos(book_size, 0.5, edge, 0)
			var end_pos: Vector3 = Postit3DLayout.compute_shelf_tab_local_pos(book_size, 1.0, edge, 0)

			if not _near(start_pos.x, -half_w + half_t) or not _near(end_pos.x, half_w - half_t):
				printerr("  extremos de page_ratio fora do miolo (edge=%s, w=%.3f)" % [edge, book_size.x])
				return false
			if not _near(mid_pos.x, 0.0):
				printerr("  meio do miolo deveria cair em x=0 (edge=%s)" % edge)
				return false
			if not (start_pos.x < mid_pos.x and mid_pos.x < end_pos.x):
				printerr("  page_ratio nao e monotono (edge=%s)" % edge)
				return false

			var clamped_low: Vector3 = Postit3DLayout.compute_shelf_tab_local_pos(book_size, -3.0, edge, 0)
			var clamped_high: Vector3 = Postit3DLayout.compute_shelf_tab_local_pos(book_size, 9.0, edge, 0)
			if clamped_low != start_pos or clamped_high != end_pos:
				printerr("  page_ratio fora de [0,1] deveria ser limitado")
				return false

			var seen_positions: Array[Vector3] = []
			for tab_idx: int in range(PostitQuery.DEFAULT_MAX_SHELF_TABS):
				for ratio: float in [0.0, 0.5, 1.0]:
					var pos: Vector3 = Postit3DLayout.compute_shelf_tab_local_pos(book_size, ratio, edge, tab_idx)
					if pos.x - half_t < -half_w - EPS or pos.x + half_t > half_w + EPS:
						printerr("  aba estoura a espessura do livro (edge=%s idx=%d)" % [edge, tab_idx])
						return false
					if edge == "top":
						if pos.z - Postit3DLayout.TAB_WIDTH * 0.5 < -half_d - EPS or pos.z + Postit3DLayout.TAB_WIDTH * 0.5 > half_d + EPS:
							printerr("  aba superior estoura a profundidade")
							return false
						if pos.y <= half_h:
							printerr("  aba superior nao sobressai do topo")
							return false
						if pos.y - Postit3DLayout.TAB_LENGTH * 0.5 > half_h:
							printerr("  aba superior desprendida do livro")
							return false
					else:
						if pos.y - Postit3DLayout.TAB_WIDTH * 0.5 < -half_h - EPS or pos.y + Postit3DLayout.TAB_WIDTH * 0.5 > half_h + EPS:
							printerr("  aba frontal estoura a altura")
							return false
						if pos.z >= -half_d:
							printerr("  aba frontal nao sobressai da frente")
							return false
						if pos.z + Postit3DLayout.TAB_LENGTH * 0.5 < -half_d:
							printerr("  aba frontal desprendida do livro")
							return false
					if ratio == 0.5:
						if seen_positions.has(pos):
							printerr("  abas na mesma pagina colidem (edge=%s idx=%d)" % [edge, tab_idx])
							return false
						seen_positions.append(pos)

	var top_rot: Vector3 = Postit3DLayout.compute_shelf_tab_local_rotation("top")
	var front_rot: Vector3 = Postit3DLayout.compute_shelf_tab_local_rotation("right")
	return top_rot == Vector3.ZERO and front_rot != Vector3.ZERO


func test_desk_page_pos_corners_center_and_stack_without_zfighting() -> bool:
	var page_size: Vector2 = Vector2(0.256, 0.346)
	var half_x: float = page_size.x * 0.5
	var half_z: float = page_size.y * 0.5

	var top_left: Vector3 = Postit3DLayout.compute_desk_page_local_pos(page_size, 0.0, 0.0, 0)
	var bottom_right: Vector3 = Postit3DLayout.compute_desk_page_local_pos(page_size, 1.0, 1.0, 0)
	var center: Vector3 = Postit3DLayout.compute_desk_page_local_pos(page_size, 0.5, 0.5, 0)
	if not _near(top_left.x, -half_x) or not _near(top_left.z, -half_z):
		printerr("  canto (0,0) incorreto: %s" % str(top_left))
		return false
	if not _near(bottom_right.x, half_x) or not _near(bottom_right.z, half_z):
		printerr("  canto (1,1) incorreto: %s" % str(bottom_right))
		return false
	if not _near(center.x, 0.0) or not _near(center.z, 0.0):
		printerr("  centro incorreto: %s" % str(center))
		return false

	var outside: Vector3 = Postit3DLayout.compute_desk_page_local_pos(page_size, 4.0, -2.0, 0)
	var clamped_corner: Vector3 = Postit3DLayout.compute_desk_page_local_pos(page_size, 1.0, 0.0, 0)
	if outside != clamped_corner:
		printerr("  (u,v) fora de [0,1] deveria ser limitado")
		return false

	if Postit3DLayout.NOTE_BASE_Y < Postit3DLayout.NOTE_SIZE.y * 0.5:
		printerr("  nota base enterrada na folha")
		return false
	if Postit3DLayout.NOTE_STACK_STEP < Postit3DLayout.NOTE_SIZE.y:
		printerr("  passo de empilhamento menor que a espessura da nota")
		return false

	var previous_y: float = -1.0
	for stack_idx: int in range(6):
		var stacked: Vector3 = Postit3DLayout.compute_desk_page_local_pos(page_size, 0.5, 0.5, stack_idx)
		if not _near(stacked.x, 0.0) or not _near(stacked.z, 0.0):
			printerr("  stack_index nao deve alterar X/Z")
			return false
		if stacked.y <= previous_y:
			printerr("  stack_index %d nao elevou Y" % stack_idx)
			return false
		if previous_y >= 0.0 and stacked.y - previous_y < Postit3DLayout.NOTE_SIZE.y - EPS:
			printerr("  notas empilhadas se interpenetram")
			return false
		previous_y = stacked.y

	var top_offset: Vector3 = Postit3DLayout.compute_desk_note_edge_offset("top")
	var right_offset: Vector3 = Postit3DLayout.compute_desk_note_edge_offset("right")
	var none_offset: Vector3 = Postit3DLayout.compute_desk_note_edge_offset("none")
	return top_offset.z < 0.0 and right_offset.x > 0.0 and none_offset == Vector3.ZERO


func test_desk_side_tab_pos_separates_left_and_right_blocks() -> bool:
	var block_size: Vector3 = Vector3(0.256, 0.034, 0.346)
	var half_x: float = block_size.x * 0.5
	var half_y: float = block_size.y * 0.5
	var half_z: float = block_size.z * 0.5
	var half_t: float = Postit3DLayout.TAB_THICKNESS * 0.5

	for ratio: float in [0.0, 0.25, 0.5, 1.0]:
		var left_pos: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, ratio, "left", 0)
		var right_pos: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, ratio, "right", 0)
		if left_pos.x >= -half_x or right_pos.x <= half_x - Postit3DLayout.TAB_OVERLAP:
			printerr("  abas nao saem dos lados corretos (ratio=%.2f)" % ratio)
			return false
		if not _near(left_pos.x, -right_pos.x):
			printerr("  lados nao sao simetricos")
			return false
		if left_pos.x - Postit3DLayout.TAB_LENGTH * 0.5 >= -half_x or right_pos.x + Postit3DLayout.TAB_LENGTH * 0.5 <= half_x:
			printerr("  aba nao sobressai do bloco")
			return false

	var left_first: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, 0.0, "left", 0)
	var left_last: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, 1.0, "left", 0)
	var right_first: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, 0.0, "right", 0)
	var right_last: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, 1.0, "right", 0)
	if not (left_first.y < left_last.y and right_first.y > right_last.y):
		printerr("  ordem vertical das pilhas incorreta")
		return false
	for pos: Vector3 in [left_first, left_last, right_first, right_last]:
		if pos.y - half_t < -half_y - EPS or pos.y + half_t > half_y + EPS:
			printerr("  aba lateral estoura a espessura do bloco")
			return false

	for side: String in ["left", "right"]:
		var seen_lanes: Array[float] = []
		for tab_idx: int in range(Postit3DLayout.DESK_TAB_LANES):
			var lane_pos: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, 0.5, side, tab_idx)
			if absf(lane_pos.z) + Postit3DLayout.TAB_WIDTH * 0.5 > half_z + EPS:
				printerr("  aba lateral estoura o comprimento do bloco")
				return false
			for known_z: float in seen_lanes:
				if _near(known_z, lane_pos.z):
					printerr("  pistas laterais repetidas (%s)" % side)
					return false
			seen_lanes.append(lane_pos.z)

		var repeated_a: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, 0.5, side, 0)
		var repeated_b: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, 0.5, side, Postit3DLayout.DESK_TAB_LANES)
		if _near(repeated_a.y, repeated_b.y):
			printerr("  abas na mesma pista/pagina precisam de micro-offset (%s)" % side)
			return false

	var fallback_pos: Vector3 = Postit3DLayout.compute_desk_side_tab_local_pos(block_size, 0.5, "unknown", 0)
	return fallback_pos.x > 0.0
