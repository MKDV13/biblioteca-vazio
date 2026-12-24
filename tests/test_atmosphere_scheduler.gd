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
		{"name": "test_contextual_anti_repeat_and_new_event_types", "callable": Callable(self, "test_contextual_anti_repeat_and_new_event_types")},
		{"name": "test_contextual_per_type_cooldown_enforced", "callable": Callable(self, "test_contextual_per_type_cooldown_enforced")},
		{"name": "test_contextual_eligibility_blocks_disabled_modal_muted_and_no_shelves", "callable": Callable(self, "test_contextual_eligibility_blocks_disabled_modal_muted_and_no_shelves")},
		{"name": "test_contextual_deterministic_with_same_seed", "callable": Callable(self, "test_contextual_deterministic_with_same_seed")},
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


func test_contextual_anti_repeat_and_new_event_types() -> bool:
	# Zera cooldowns por tipo para testar anti-repetição pura quando há múltiplos elegíveis
	var zero_cds: Dictionary = {
		AtmosphereScheduler.EVENT_BOOK_FALL: 0.0,
		AtmosphereScheduler.EVENT_SHELF_WATCHER: 0.0,
		AtmosphereScheduler.EVENT_LAMP_FLICKER: 0.0,
		AtmosphereScheduler.EVENT_DISTANT_SOUND: 0.0,
		AtmosphereScheduler.EVENT_BOOK_NUDGE: 0.0,
	}
	var sched: AtmosphereScheduler = AtmosphereScheduler.new(2026, 0.5, 0.6, zero_cds)
	var ctx: Dictionary = {
		"events_enabled": true,
		"sound_enabled": true,
		"modal_open": false,
		"has_shelves": true,
		"has_fall_candidates": true,
		"has_nudge_candidate": true,
	}

	var fired: Array[String] = []
	var prev: String = AtmosphereScheduler.EVENT_NONE
	for _i: int in range(60):
		var ev: String = sched.step_contextual(1.0, ctx)
		if ev == AtmosphereScheduler.EVENT_NONE:
			continue
		if ev == prev:
			printerr("  Anti-repetição violada: '%s' disparou duas vezes seguidas." % ev)
			return false
		prev = ev
		fired.append(ev)

	for expected_ev: String in AtmosphereScheduler.ALL_EVENT_TYPES:
		if not fired.has(expected_ev):
			printerr("  Evento '%s' nunca foi sorteado em 60 passos: %s" % [expected_ev, str(fired)])
			return false
	return true


func test_contextual_per_type_cooldown_enforced() -> bool:
	# Somente lamp_flicker elegível (sem estantes e sem som) com cooldown próprio de 10s
	var custom_cds: Dictionary = {
		AtmosphereScheduler.EVENT_LAMP_FLICKER: 10.0,
	}
	var sched: AtmosphereScheduler = AtmosphereScheduler.new(55, 0.5, 0.5, custom_cds)
	var ctx: Dictionary = {
		"events_enabled": true,
		"sound_enabled": false,
		"modal_open": false,
		"has_shelves": false,
		"has_fall_candidates": false,
		"has_nudge_candidate": false,
	}

	var first: String = sched.step_contextual(0.6, ctx)
	if first != AtmosphereScheduler.EVENT_LAMP_FLICKER:
		printerr("  Esperado primeiro disparo de lamp_flicker, obtido '%s'." % first)
		return false

	# Durante os próximos 9 segundos (< 10s de cooldown), não pode disparar novamente
	for sec: int in range(9):
		var mid: String = sched.step_contextual(1.0, ctx)
		if mid != AtmosphereScheduler.EVENT_NONE:
			printerr("  Cooldown por tipo violado no segundo %d: disparou '%s'." % [sec + 1, mid])
			return false

	# Após completar >= 10s, deve disparar novamente
	var second: String = sched.step_contextual(1.2, ctx)
	if second != AtmosphereScheduler.EVENT_LAMP_FLICKER:
		printerr("  Esperado novo disparo após expirar cooldown de 10s, obtido '%s'." % second)
		return false
	return true


func test_contextual_eligibility_blocks_disabled_modal_muted_and_no_shelves() -> bool:
	var zero_cds: Dictionary = {
		AtmosphereScheduler.EVENT_BOOK_FALL: 0.0,
		AtmosphereScheduler.EVENT_SHELF_WATCHER: 0.0,
		AtmosphereScheduler.EVENT_LAMP_FLICKER: 0.0,
		AtmosphereScheduler.EVENT_DISTANT_SOUND: 0.0,
		AtmosphereScheduler.EVENT_BOOK_NUDGE: 0.0,
	}
	var sched: AtmosphereScheduler = AtmosphereScheduler.new(314, 0.2, 0.3, zero_cds)

	# 1. events_enabled == false bloqueia tudo
	var ctx_disabled: Dictionary = {
		"events_enabled": false,
		"sound_enabled": true,
		"modal_open": false,
		"has_shelves": true,
		"has_fall_candidates": true,
		"has_nudge_candidate": true,
	}
	for _i: int in range(10):
		if sched.step_contextual(1.0, ctx_disabled) != AtmosphereScheduler.EVENT_NONE:
			printerr("  Disparou com context.events_enabled == false.")
			return false

	# 2. modal_open == true bloqueia tudo
	var ctx_modal: Dictionary = {
		"events_enabled": true,
		"sound_enabled": true,
		"modal_open": true,
		"has_shelves": true,
		"has_fall_candidates": true,
		"has_nudge_candidate": true,
	}
	for _i: int in range(10):
		if sched.step_contextual(1.0, ctx_modal) != AtmosphereScheduler.EVENT_NONE:
			printerr("  Disparou com context.modal_open == true.")
			return false

	# 3. sound_enabled == false nunca sorteia distant_sound
	var ctx_muted: Dictionary = {
		"events_enabled": true,
		"sound_enabled": false,
		"modal_open": false,
		"has_shelves": true,
		"has_fall_candidates": true,
		"has_nudge_candidate": true,
	}
	for _i: int in range(30):
		var ev_muted: String = sched.step_contextual(1.0, ctx_muted)
		if ev_muted == AtmosphereScheduler.EVENT_DISTANT_SOUND:
			printerr("  Sorteou distant_sound com sound_enabled == false.")
			return false

	# 4. Sem candidato de nudge (ou sem estantes) nunca sorteia book_nudge
	var ctx_no_nudge: Dictionary = {
		"events_enabled": true,
		"sound_enabled": true,
		"modal_open": false,
		"has_shelves": true,
		"has_fall_candidates": false,
		"has_nudge_candidate": false,
	}
	for _i: int in range(30):
		var ev_no_nudge: String = sched.step_contextual(1.0, ctx_no_nudge)
		if ev_no_nudge == AtmosphereScheduler.EVENT_BOOK_NUDGE or ev_no_nudge == AtmosphereScheduler.EVENT_BOOK_FALL:
			printerr("  Sorteou '%s' sem candidato elegível." % ev_no_nudge)
			return false

	var ctx_no_shelves: Dictionary = {
		"events_enabled": true,
		"sound_enabled": true,
		"modal_open": false,
		"has_shelves": false,
		"has_fall_candidates": true,
		"has_nudge_candidate": true,
	}
	for _i: int in range(20):
		var ev_no_shelf: String = sched.step_contextual(1.0, ctx_no_shelves)
		if (
			ev_no_shelf == AtmosphereScheduler.EVENT_BOOK_NUDGE
			or ev_no_shelf == AtmosphereScheduler.EVENT_BOOK_FALL
			or ev_no_shelf == AtmosphereScheduler.EVENT_SHELF_WATCHER
		):
			printerr("  Sorteou evento de estante '%s' com has_shelves == false." % ev_no_shelf)
			return false

	return true


func test_contextual_deterministic_with_same_seed() -> bool:
	var sched_a: AtmosphereScheduler = AtmosphereScheduler.new(909, 1.0, 2.0)
	var sched_b: AtmosphereScheduler = AtmosphereScheduler.new(909, 1.0, 2.0)
	var ctx: Dictionary = {
		"events_enabled": true,
		"sound_enabled": true,
		"modal_open": false,
		"has_shelves": true,
		"has_fall_candidates": true,
		"has_nudge_candidate": true,
	}

	var seq_a: Array[String] = []
	var seq_b: Array[String] = []
	for _i: int in range(80):
		var ea: String = sched_a.step_contextual(1.5, ctx)
		var eb: String = sched_b.step_contextual(1.5, ctx)
		if ea != AtmosphereScheduler.EVENT_NONE:
			seq_a.append(ea)
		if eb != AtmosphereScheduler.EVENT_NONE:
			seq_b.append(eb)

	if seq_a.size() < 3:
		printerr("  Poucos eventos gerados na verificação de determinismo: %s" % str(seq_a))
		return false
	if seq_a != seq_b:
		printerr("  Sequências contextuais divergentes com mesma seed: %s != %s" % [str(seq_a), str(seq_b)])
		return false
	return true