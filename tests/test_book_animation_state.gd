class_name TestBookAnimationState
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_full_lifecycle_pickup_deposit_open_turn_close", "callable": Callable(self, "test_full_lifecycle_pickup_deposit_open_turn_close")},
		{"name": "test_page_turn_bounds_and_guard", "callable": Callable(self, "test_page_turn_bounds_and_guard")},
		{"name": "test_enter_reader_2d_commits_pending_turn", "callable": Callable(self, "test_enter_reader_2d_commits_pending_turn")},
		{"name": "test_cancel_mid_animation_resets_cleanly", "callable": Callable(self, "test_cancel_mid_animation_resets_cleanly")},
		{"name": "test_invalid_transitions_rejected", "callable": Callable(self, "test_invalid_transitions_rejected")},
	]


func test_full_lifecycle_pickup_deposit_open_turn_close() -> bool:
	var fsm: BookAnimationState = BookAnimationState.new()
	if not fsm.is_idle() or fsm.has_active_book():
		printerr("  Estado inicial deveria ser IDLE.")
		return false

	if not fsm.begin_pickup("source:src_1", "src_1", 1, 3):
		printerr("  begin_pickup falhou.")
		return false
	if fsm.state != BookAnimationState.State.PICKING_UP or not fsm.is_animating():
		printerr("  Esperado PICKING_UP.")
		return false

	if not fsm.finish_pickup() or fsm.state != BookAnimationState.State.CARRYING:
		printerr("  finish_pickup deveria transicionar para CARRYING.")
		return false

	if not fsm.begin_deposit() or fsm.state != BookAnimationState.State.DEPOSITING:
		printerr("  begin_deposit deveria transicionar para DEPOSITING.")
		return false

	if not fsm.finish_deposit_and_open() or fsm.state != BookAnimationState.State.OPENING:
		printerr("  finish_deposit_and_open deveria transicionar para OPENING.")
		return false

	if not fsm.finish_opening() or fsm.state != BookAnimationState.State.OPEN_ON_DESK:
		printerr("  finish_opening deveria transicionar para OPEN_ON_DESK.")
		return false

	if not fsm.begin_turn_page(1) or fsm.state != BookAnimationState.State.TURNING_PAGE or fsm.turn_direction != 1:
		printerr("  begin_turn_page(+1) falhou.")
		return false

	if not fsm.finish_turn_page() or fsm.item_index != 2 or fsm.state != BookAnimationState.State.OPEN_ON_DESK:
		printerr("  finish_turn_page falhou (item_index=%d)." % fsm.item_index)
		return false

	if not fsm.begin_closing() or fsm.state != BookAnimationState.State.CLOSING:
		printerr("  begin_closing falhou.")
		return false

	if not fsm.finish_closing() or not fsm.is_idle() or fsm.item_index != -1:
		printerr("  finish_closing deveria retornar a IDLE limpo.")
		return false

	return true


func test_page_turn_bounds_and_guard() -> bool:
	var fsm: BookAnimationState = BookAnimationState.new()
	fsm.begin_pickup("tag:mecha", "src_1", 0, 2)
	fsm.finish_pickup()
	fsm.begin_deposit()
	fsm.finish_deposit_and_open()
	fsm.finish_opening()

	if fsm.can_turn_prev() or fsm.begin_turn_page(-1):
		printerr("  Não deveria permitir voltar antes do índice 0.")
		return false
	if not fsm.can_turn_next():
		printerr("  Deveria permitir avançar de 0 para 1.")
		return false

	if not fsm.begin_turn_page(1):
		return false
	# Enquanto folheia, segundo pedido deve ser bloqueado
	if fsm.begin_turn_page(1):
		printerr("  Não deveria permitir folhear durante TURNING_PAGE.")
		return false
	fsm.finish_turn_page()

	if fsm.can_turn_next() or fsm.begin_turn_page(1):
		printerr("  Não deveria permitir avançar além do último índice.")
		return false
	if not fsm.can_turn_prev() or not fsm.begin_turn_page(-1):
		printerr("  Deveria permitir voltar do índice 1 para 0.")
		return false
	fsm.finish_turn_page()
	if fsm.item_index != 0:
		printerr("  Esperado item_index == 0, obtido %d." % fsm.item_index)
		return false
	return true


func test_enter_reader_2d_commits_pending_turn() -> bool:
	var fsm: BookAnimationState = BookAnimationState.new()
	fsm.begin_pickup("source:src_1", "src_1", 0, 3)
	fsm.finish_pickup()
	fsm.begin_deposit()
	fsm.finish_deposit_and_open()
	fsm.finish_opening()
	fsm.begin_turn_page(1)

	if not fsm.enter_reader_2d():
		printerr("  enter_reader_2d deveria ser aceito durante TURNING_PAGE.")
		return false
	if fsm.state != BookAnimationState.State.READER_2D or fsm.item_index != 1:
		printerr("  Esperado READER_2D no item_index=1, obtido state=%d idx=%d." % [fsm.state, fsm.item_index])
		return false
	return true


func test_cancel_mid_animation_resets_cleanly() -> bool:
	var fsm: BookAnimationState = BookAnimationState.new()
	fsm.begin_pickup("source:src_pdf", "src_pdf", 2, 4)
	var snapshot: Dictionary = fsm.cancel_to_idle()

	if not bool(snapshot.get("had_book", false)):
		printerr("  Snapshot de cancelamento deveria indicar had_book == true.")
		return false
	if int(snapshot.get("previous_state", -1)) != BookAnimationState.State.PICKING_UP:
		printerr("  previous_state divergente no snapshot.")
		return false
	if int(snapshot.get("item_index", -1)) != 2:
		printerr("  item_index divergente no snapshot.")
		return false
	if not fsm.is_idle() or fsm.has_active_book() or fsm.is_animating():
		printerr("  FSM deveria estar limpa em IDLE após cancel_to_idle.")
		return false
	return true


func test_invalid_transitions_rejected() -> bool:
	var fsm: BookAnimationState = BookAnimationState.new()
	if fsm.begin_pickup("", "src_1", 0, 1):
		printerr("  shelf_id vazio deveria ser rejeitado.")
		return false
	if fsm.begin_pickup("source:s", "src_1", 3, 2):
		printerr("  item_index fora do intervalo deveria ser rejeitado.")
		return false
	if fsm.begin_deposit() or fsm.finish_pickup() or fsm.enter_reader_2d() or fsm.begin_closing():
		printerr("  Transições a partir de IDLE deveriam ser rejeitadas.")
		return false
	return true