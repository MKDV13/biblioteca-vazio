class_name TestAtmosphereScheduler
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_disabled_or_modal_never_fires", "callable": Callable(self, "test_disabled_or_modal_never_fires")},
		{"name": "test_no_shelves_never_fires", "callable": Callable(self, "test_no_shelves_never_fires")},
		{"name": "test_cooldown_and_deterministic_event_selection", "callable": Callable(self, "test_cooldown_and_deterministic_event_selection")},
		{"name": "test_without_fall_candidates_only_watcher_fires", "callable": Callable(self, "test_without_fall_candidates_only_watcher_fires")},
		{"name": "test_lamp_flicker_stays_within_safe_bounds", "callable": Callable(self, "test_lamp_flicker_stays_within_safe_bounds")},
		{"name": "test_camera_cone_detection", "callable": Callable(self, "test_camera_cone_detection")},
	]


func test_disabled_or_modal_never_fires() -> bool:
	var sched: AtmosphereScheduler = AtmosphereScheduler.new(42, 1.0, 2.0)
	sched.set_enabled(false)
	for _i: int in range(10):
		var ev_disabled: String = sched.step(1.0, 2, true, false)
		if ev_disabled != AtmosphereScheduler.EVENT_NONE:
			printerr("  Agendador disparou com enabled == false: %s" % ev_disabled)
			return false

	sched.set_enabled(true)
	for _i: int in range(10):
		var ev_modal: String = sched.step(1.0, 2, true, true)
		if ev_modal != AtmosphereScheduler.EVENT_NONE:
			printerr("  Agendador disparou com modal_open == true: %s" % ev_modal)
			return false
	return true


func test_no_shelves_never_fires() -> bool:
	var sched: AtmosphereScheduler = AtmosphereScheduler.new(99, 0.5, 1.0)
	for _i: int in range(10):
		var ev: String = sched.step(1.0, 0, false, false)
		if ev != AtmosphereScheduler.EVENT_NONE:
			printerr("  Agendador disparou sem estantes ativas: %s" % ev)
			return false
	return true


func test_cooldown_and_deterministic_event_selection() -> bool:
	var sched_a: AtmosphereScheduler = AtmosphereScheduler.new(777, 2.0, 3.0)
	var sched_b: AtmosphereScheduler = AtmosphereScheduler.new(777, 2.0, 3.0)

	# Antes do intervalo mínimo (2.0s), não deve disparar
	if sched_a.step(1.5, 3, true, false) != AtmosphereScheduler.EVENT_NONE:
		printerr("  Disparou antes do cooldown mínimo.")
		return false
	if sched_b.step(1.5, 3, true, false) != AtmosphereScheduler.EVENT_NONE:
		return false

	var events_a: Array[String] = []
	var events_b: Array[String] = []
	for _i: int in range(24):
		var ea: String = sched_a.step(1.0, 3, true, false)
		var eb: String = sched_b.step(1.0, 3, true, false)
		if ea != AtmosphereScheduler.EVENT_NONE:
			events_a.append(ea)
		if eb != AtmosphereScheduler.EVENT_NONE:
			events_b.append(eb)

	if events_a.is_empty():
		printerr("  Nenhum evento disparado após vários passos.")
		return false
	if events_a != events_b:
		printerr("  Sequência não foi determinística: %s != %s" % [str(events_a), str(events_b)])
		return false
	if not events_a.has(AtmosphereScheduler.EVENT_BOOK_FALL) or not events_a.has(AtmosphereScheduler.EVENT_SHELF_WATCHER):
		printerr("  Esperado ambos os tipos de evento na amostra: %s" % str(events_a))
		return false
	return true


func test_without_fall_candidates_only_watcher_fires() -> bool:
	var sched: AtmosphereScheduler = AtmosphereScheduler.new(123, 0.5, 0.8)
	var fired_count: int = 0
	for _i: int in range(20):
		var ev: String = sched.step(1.0, 2, false, false)
		if ev == AtmosphereScheduler.EVENT_BOOK_FALL:
			printerr("  Disparou book_fall sem candidatos elegíveis.")
			return false
		if ev == AtmosphereScheduler.EVENT_SHELF_WATCHER:
			fired_count += 1
	if fired_count <= 0:
		printerr("  Esperado ao menos 1 evento shelf_watcher.")
		return false
	return true


func test_lamp_flicker_stays_within_safe_bounds() -> bool:
	var base: float = 2.6
	var min_bound: float = maxf(base - AtmosphereScheduler.FLICKER_MAX_DROP, AtmosphereScheduler.FLICKER_MIN_FLOOR)
	var max_bound: float = base + AtmosphereScheduler.FLICKER_MAX_BOOST

	for step_idx: int in range(200):
		var t: float = float(step_idx) * 0.13
		var energy: float = AtmosphereScheduler.compute_lamp_flicker(t, base)
		if energy < min_bound - 0.0001 or energy > max_bound + 0.0001:
			printerr("  Energia fora do limite seguro em t=%.2f: %.3f" % [t, energy])
			return false
	return true


func test_camera_cone_detection() -> bool:
	var cam_pos: Vector3 = Vector3(0.0, 1.5, 0.0)
	var cam_fwd: Vector3 = Vector3(0.0, 0.0, -1.0)

	var directly_ahead: Vector3 = Vector3(0.2, 1.5, -6.0)
	if not AtmosphereScheduler.is_point_in_camera_cone(cam_pos, cam_fwd, directly_ahead, 28.0, 26.0):
		printerr("  Deveria detectar ponto à frente dentro do cone.")
		return false

	var far_side: Vector3 = Vector3(6.0, 1.5, -1.0)
	if AtmosphereScheduler.is_point_in_camera_cone(cam_pos, cam_fwd, far_side, 28.0, 26.0):
		printerr("  Não deveria detectar ponto fora do cone lateral.")
		return false

	var behind: Vector3 = Vector3(0.0, 1.5, 5.0)
	if AtmosphereScheduler.is_point_in_camera_cone(cam_pos, cam_fwd, behind, 28.0, 26.0):
		printerr("  Não deveria detectar ponto atrás da câmera.")
		return false

	var too_far: Vector3 = Vector3(0.0, 1.5, -40.0)
	if AtmosphereScheduler.is_point_in_camera_cone(cam_pos, cam_fwd, too_far, 28.0, 26.0):
		printerr("  Não deveria detectar ponto além da distância máxima.")
		return false

	return true