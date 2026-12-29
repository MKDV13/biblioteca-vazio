class_name WalkController
extends RefCounted

const DEFAULT_MOVE_SPEED: float = 4.2
const DEFAULT_ARENA_RADIUS: float = 18.0
const DEFAULT_DESK_CLEARANCE_RADIUS: float = 1.35
const DEFAULT_ACCEL_RATE: float = 14.0
const DEFAULT_DECEL_RATE: float = 16.0
const STOP_SPEED_EPSILON: float = 0.01


static func smooth_horizontal_velocity(
	current_velocity: Vector3,
	target_velocity: Vector3,
	delta: float,
	accel_rate: float = DEFAULT_ACCEL_RATE,
	decel_rate: float = DEFAULT_DECEL_RATE
) -> Vector3:
	if is_nan(delta) or is_inf(delta) or delta <= 0.0:
		return current_velocity
	var cur_flat: Vector2 = Vector2(current_velocity.x, current_velocity.z)
	var tgt_flat: Vector2 = Vector2(target_velocity.x, target_velocity.z)
	var accelerating: bool = tgt_flat.length_squared() > 0.0001
	var rate: float = maxf(accel_rate if accelerating else decel_rate, 0.01)
	var alpha: float = 1.0 - exp(-rate * delta)
	var next_flat: Vector2 = cur_flat.lerp(tgt_flat, alpha)
	if not accelerating and next_flat.length() <= STOP_SPEED_EPSILON:
		return Vector3.ZERO
	return Vector3(next_flat.x, 0.0, next_flat.y)


static func compute_horizontal_velocity(
	move_input: Vector2,
	camera_yaw: float,
	speed: float = DEFAULT_MOVE_SPEED
) -> Vector3:
	if move_input.length_squared() <= 0.0001:
		return Vector3.ZERO

	var clamped_input: Vector2 = move_input.limit_length(1.0)
	var forward: Vector3 = Vector3(-sin(camera_yaw), 0.0, -cos(camera_yaw))
	var right: Vector3 = Vector3(cos(camera_yaw), 0.0, -sin(camera_yaw))
	var direction: Vector3 = (forward * clamped_input.y + right * clamped_input.x)
	if direction.length_squared() <= 0.0001:
		return Vector3.ZERO

	return direction.normalized() * maxf(speed, 0.0)


static func gate_move_input(raw_input: Vector2, blocked: bool, latched: bool) -> Vector2:
	if blocked or latched:
		return Vector2.ZERO
	return raw_input


static func next_latch(raw_input: Vector2, blocked: bool, latched: bool) -> bool:
	if blocked:
		return true
	if latched and raw_input.length_squared() <= 0.0001:
		return false
	return latched


static func clamp_position_to_arena(
	pos: Vector3,
	arena_radius: float = DEFAULT_ARENA_RADIUS,
	desk_clearance_radius: float = DEFAULT_DESK_CLEARANCE_RADIUS
) -> Vector3:
	var out: Vector3 = pos
	var flat: Vector2 = Vector2(out.x, out.z)
	var dist: float = flat.length()

	if dist > arena_radius and dist > 0.0001:
		var limited: Vector2 = flat.normalized() * arena_radius
		out.x = limited.x
		out.z = limited.y
		flat = limited
		dist = arena_radius

	if dist < desk_clearance_radius:
		if dist <= 0.0001:
			out.x = 0.0
			out.z = desk_clearance_radius
		else:
			var pushed: Vector2 = flat.normalized() * desk_clearance_radius
			out.x = pushed.x
			out.z = pushed.y

	return out
