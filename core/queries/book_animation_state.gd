class_name BookAnimationState
extends RefCounted

enum State {
	IDLE,
	PICKING_UP,
	CARRYING,
	DEPOSITING,
	OPENING,
	OPEN_ON_DESK,
	TURNING_PAGE,
	CLOSING,
	READER_2D,
}

var state: State = State.IDLE
var shelf_id: String = ""
var source_id: String = ""
var item_index: int = -1
var pending_item_index: int = -1
var item_count: int = 0
var turn_direction: int = 0


func is_idle() -> bool:
	return state == State.IDLE


func has_active_book() -> bool:
	return state != State.IDLE


func is_animating() -> bool:
	return (
		state == State.PICKING_UP
		or state == State.DEPOSITING
		or state == State.OPENING
		or state == State.TURNING_PAGE
		or state == State.CLOSING
	)


func is_open_on_desk() -> bool:
	return state == State.OPEN_ON_DESK or state == State.TURNING_PAGE


func can_turn_prev() -> bool:
	return state == State.OPEN_ON_DESK and item_index > 0 and item_count > 1


func can_turn_next() -> bool:
	return state == State.OPEN_ON_DESK and item_index >= 0 and item_index < item_count - 1


func begin_pickup(
	p_shelf_id: String,
	p_source_id: String,
	p_item_index: int,
	p_item_count: int
) -> bool:
	if p_shelf_id.strip_edges().is_empty() or p_item_index < 0 or p_item_count <= 0 or p_item_index >= p_item_count:
		return false
	if state != State.IDLE and state != State.CARRYING:
		return false

	shelf_id = p_shelf_id
	source_id = p_source_id
	item_index = p_item_index
	pending_item_index = p_item_index
	item_count = p_item_count
	turn_direction = 0
	state = State.PICKING_UP
	return true


func finish_pickup() -> bool:
	if state != State.PICKING_UP:
		return false
	state = State.CARRYING
	return true


func begin_deposit() -> bool:
	if state != State.CARRYING:
		return false
	state = State.DEPOSITING
	return true


func finish_deposit_and_open() -> bool:
	if state != State.DEPOSITING:
		return false
	state = State.OPENING
	return true


func finish_opening() -> bool:
	if state != State.OPENING:
		return false
	state = State.OPEN_ON_DESK
	return true


func begin_turn_page(delta: int) -> bool:
	if state != State.OPEN_ON_DESK or delta == 0 or item_count <= 1:
		return false
	var step: int = 1 if delta > 0 else -1
	var next_index: int = item_index + step
	if next_index < 0 or next_index >= item_count:
		return false
	pending_item_index = next_index
	turn_direction = step
	state = State.TURNING_PAGE
	return true


func finish_turn_page() -> bool:
	if state != State.TURNING_PAGE:
		return false
	item_index = pending_item_index
	turn_direction = 0
	state = State.OPEN_ON_DESK
	return true


func enter_reader_2d() -> bool:
	if (
		state != State.CARRYING
		and state != State.DEPOSITING
		and state != State.OPENING
		and state != State.OPEN_ON_DESK
		and state != State.TURNING_PAGE
	):
		return false
	if state == State.TURNING_PAGE and pending_item_index >= 0 and pending_item_index < item_count:
		item_index = pending_item_index
	turn_direction = 0
	state = State.READER_2D
	return true


func begin_closing() -> bool:
	if (
		state != State.OPEN_ON_DESK
		and state != State.TURNING_PAGE
		and state != State.OPENING
		and state != State.READER_2D
	):
		return false
	turn_direction = 0
	state = State.CLOSING
	return true


func finish_closing() -> bool:
	if state != State.CLOSING:
		return false
	_reset_fields()
	return true


func cancel_to_idle() -> Dictionary:
	var snapshot: Dictionary = {
		"had_book": has_active_book(),
		"previous_state": state,
		"shelf_id": shelf_id,
		"source_id": source_id,
		"item_index": item_index,
	}
	_reset_fields()
	return snapshot


func _reset_fields() -> void:
	state = State.IDLE
	shelf_id = ""
	source_id = ""
	item_index = -1
	pending_item_index = -1
	item_count = 0
	turn_direction = 0