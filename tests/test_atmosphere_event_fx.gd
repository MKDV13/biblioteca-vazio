class_name TestAtmosphereEventFx
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_sample_lamp_flicker_bounds_determinism_and_dips", "callable": Callable(self, "test_sample_lamp_flicker_bounds_determinism_and_dips")},
		{"name": "test_sample_lamp_flicker_edges_and_invalid_duration", "callable": Callable(self, "test_sample_lamp_flicker_edges_and_invalid_duration")},
		{"name": "test_pick_out_of_view_book_filters_cone_and_excluded", "callable": Callable(self, "test_pick_out_of_view_book_filters_cone_and_excluded")},
		{"name": "test_pick_out_of_view_book_empty_and_deterministic_rng", "callable": Callable(self, "test_pick_out_of_view_book_empty_and_deterministic_rng")},
		{"name": "test_pick_distant_sound_cue_ranges_and_determinism", "callable": Callable(self, "test_pick_distant_sound_cue_ranges_and_determinism")},
	]


func test_sample_lamp_flicker_bounds_determinism_and_dips() -> bool:
	var seeds: Array[int] = [1, 42, 777, 1337, 9999]
	var durations: Array[float] = [0.6, 1.0, 1.4]

	for seed_val: int in seeds:
		for duration: float in durations:
			var dip_count: int = 0
			var in_dip: bool = false
			var min_seen: float = 1.0

			for step_idx: int in range(1, 200):
				var elapsed: float = duration * float(step_idx) / 200.0
				var sample_a: float = AtmosphereEventFx.sample_lamp_flicker(elapsed, duration, seed_val)
				var sample_b: float = AtmosphereEventFx.sample_lamp_flicker(elapsed, duration, seed_val)

				if not is_equal_approx(sample_a, sample_b):
					printerr("  sample_lamp_flicker não determinístico em seed=%d t=%.3f" % [seed_val, elapsed])
					return false
				if sample_a < AtmosphereEventFx.FLICKER_MIN_FACTOR - 0.0001 or sample_a > AtmosphereEventFx.FLICKER_MAX_FACTOR + 0.0001:
					printerr("  Fator fora de [0.35, 1.0]: %.4f (seed=%d)" % [sample_a, seed_val])
					return false

				if sample_a < min_seen:
					min_seen = sample_a
				if not in_dip and sample_a < 0.75:
					in_dip = true
					dip_count += 1
				elif in_dip and sample_a > 0.78:
					in_dip = false

			if min_seen >= 0.75:
				printerr("  Nenhuma queda abaixo de 0.75 para seed=%d dur=%.2f (min=%.3f)" % [seed_val, duration, min_seen])
				return false
			if dip_count < 2:
				printerr("  Esperado >= 2 quedas curtas perceptíveis para seed=%d dur=%.2f, obtido %d." % [seed_val, duration, dip_count])
				return false

	return true


func test_sample_lamp_flicker_edges_and_invalid_duration() -> bool:
	if not is_equal_approx(AtmosphereEventFx.sample_lamp_flicker(0.0, 1.0, 42), 1.0):
		printerr("  elapsed == 0.0 deveria retornar exatamente 1.0.")
		return false
	if not is_equal_approx(AtmosphereEventFx.sample_lamp_flicker(-0.2, 1.0, 42), 1.0):
		printerr("  elapsed < 0.0 deveria retornar exatamente 1.0.")
		return false
	if not is_equal_approx(AtmosphereEventFx.sample_lamp_flicker(1.0, 1.0, 42), 1.0):
		printerr("  elapsed == duration deveria retornar exatamente 1.0.")
		return false
	if not is_equal_approx(AtmosphereEventFx.sample_lamp_flicker(1.8, 1.0, 42), 1.0):
		printerr("  elapsed > duration deveria retornar exatamente 1.0.")
		return false
	if not is_equal_approx(AtmosphereEventFx.sample_lamp_flicker(0.3, 0.0, 42), 1.0):
		printerr("  duration <= 0.0 deveria retornar exatamente 1.0.")
		return false
	return true


func test_pick_out_of_view_book_filters_cone_and_excluded() -> bool:
	var cam_pos: Vector3 = Vector3(0.0, 1.5, 0.0)
	var cam_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)

	var candidates: Array[Dictionary] = [
		{"key": "front_center", "world_pos": Vector3(0.0, 1.5, -5.0), "shelf_index": 0, "book_index": 0},
		{"key": "front_slight", "world_pos": Vector3(1.5, 1.5, -4.0), "shelf_index": 0, "book_index": 1},
		{"key": "desk_excluded", "world_pos": Vector3(0.0, 1.5, 4.0), "shelf_index": 1, "book_index": 0},
		{"key": "side_left_valid", "world_pos": Vector3(-5.0, 1.5, 0.0), "shelf_index": 2, "book_index": 3},
		{"key": "behind_valid", "world_pos": Vector3(1.0, 1.5, 6.0), "shelf_index": 3, "book_index": 1},
	]

	var rng: RandomNumberGenerator = RandomNumberGenerator.new()
	rng.seed = 404
	var saw_side: bool = false
	var saw_behind: bool = false

	for _i: int in range(30):
		var picked: Dictionary = AtmosphereEventFx.pick_out_of_view_book(
			candidates,
			cam_pos,
			cam_fwd,
			"desk_excluded",
			0.25,
			rng
		)
		if picked.is_empty():
			printerr("  Esperado candidato válido fora do cone.")
			return false
		var key: String = str(picked.get("key", ""))
		if key == "front_center" or key == "front_slight":
			printerr("  Selecionou livro dentro do cone frontal da câmera: %s" % key)
			return false
		if key == "desk_excluded":
			printerr("  Selecionou livro explicitamente excluído (desk_excluded).")
			return false
		if key == "side_left_valid":
			saw_side = true
		elif key == "behind_valid":
			saw_behind = true

	if not saw_side or not saw_behind:
		printerr("  Esperado alternar entre candidatos laterais e traseiros válidos.")
		return false
	return true


func test_pick_out_of_view_book_empty_and_deterministic_rng() -> bool:
	var cam_pos: Vector3 = Vector3(0.0, 1.5, 0.0)
	var cam_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)

	# Todos à frente ou excluídos -> retorna {}
	var only_blocked: Array[Dictionary] = [
		{"key": "ahead", "world_pos": Vector3(0.0, 1.5, -3.0)},
		{"key": "held", "world_pos": Vector3(0.0, 1.5, 3.0)},
	]
	var empty_res: Dictionary = AtmosphereEventFx.pick_out_of_view_book(
		only_blocked,
		cam_pos,
		cam_fwd,
		"held",
		0.25,
		null
	)
	if not empty_res.is_empty():
		printerr("  Esperado {} quando não há candidatos elegíveis, obtido %s." % str(empty_res))
		return false

	# Lista vazia -> {}
	var empty_list: Array[Dictionary] = []
	if not AtmosphereEventFx.pick_out_of_view_book(empty_list, cam_pos, cam_fwd, "", 0.25, null).is_empty():
		printerr("  Lista vazia deveria retornar {}.")
		return false

	# Determinismo com mesma seed de RNG
	var valid_pool: Array[Dictionary] = [
		{"key": "b1", "world_pos": Vector3(-4.0, 1.5, 1.0)},
		{"key": "b2", "world_pos": Vector3(4.0, 1.5, 1.0)},
		{"key": "b3", "world_pos": Vector3(0.0, 1.5, 5.0)},
	]
	var rng_a: RandomNumberGenerator = RandomNumberGenerator.new()
	var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_a.seed = 808
	rng_b.seed = 808

	for _i: int in range(15):
		var pa: Dictionary = AtmosphereEventFx.pick_out_of_view_book(valid_pool, cam_pos, cam_fwd, "", 0.25, rng_a)
		var pb: Dictionary = AtmosphereEventFx.pick_out_of_view_book(valid_pool, cam_pos, cam_fwd, "", 0.25, rng_b)
		if str(pa.get("key", "")) != str(pb.get("key", "")):
			printerr("  Seleção de book_nudge não foi determinística com mesma seed.")
			return false

	return true


func test_pick_distant_sound_cue_ranges_and_determinism() -> bool:
	var rng_a: RandomNumberGenerator = RandomNumberGenerator.new()
	var rng_b: RandomNumberGenerator = RandomNumberGenerator.new()
	rng_a.seed = 2027
	rng_b.seed = 2027

	var saw_rustle: bool = false
	var saw_steps: bool = false

	for _i: int in range(40):
		var cue_a: Dictionary = AtmosphereEventFx.pick_distant_sound_cue(rng_a)
		var cue_b: Dictionary = AtmosphereEventFx.pick_distant_sound_cue(rng_b)
		if cue_a != cue_b:
			printerr("  pick_distant_sound_cue não foi determinístico: %s != %s" % [str(cue_a), str(cue_b)])
			return false

		var subtype: String = str(cue_a.get("subtype", ""))
		var pan: float = float(cue_a.get("pan", 99.0))
		var vol: float = float(cue_a.get("volume_scale", -1.0))
		var steps: int = int(cue_a.get("step_count", -1))

		if not AtmosphereEventFx.VALID_SOUND_SUBTYPES.has(subtype):
			printerr("  Subtipo de som inválido: '%s'" % subtype)
			return false
		if pan < -AtmosphereEventFx.SOUND_PAN_LIMIT - 0.0001 or pan > AtmosphereEventFx.SOUND_PAN_LIMIT + 0.0001:
			printerr("  pan fora de [-0.85, 0.85]: %.3f" % pan)
			return false
		if vol < AtmosphereEventFx.SOUND_VOLUME_MIN - 0.0001 or vol > AtmosphereEventFx.SOUND_VOLUME_MAX + 0.0001:
			printerr("  volume_scale fora de [0.25, 0.55]: %.3f" % vol)
			return false

		if subtype == AtmosphereEventFx.SOUND_SUBTYPE_DISTANT_STEPS:
			saw_steps = true
			if steps < AtmosphereEventFx.DISTANT_STEPS_MIN_COUNT or steps > AtmosphereEventFx.DISTANT_STEPS_MAX_COUNT:
				printerr("  step_count inválido para distant_steps: %d" % steps)
				return false
		elif subtype == AtmosphereEventFx.SOUND_SUBTYPE_PAGE_RUSTLE:
			saw_rustle = true
			if steps != 0:
				printerr("  step_count esperado 0 para page_rustle, obtido %d." % steps)
				return false

	if not saw_rustle or not saw_steps:
		printerr("  Esperado sortear ambos os subtipos de distant_sound em 40 amostras.")
		return false
	return true