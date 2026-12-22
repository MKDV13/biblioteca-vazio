class_name TestWalkController
extends RefCounted


func get_tests() -> Array[Dictionary]:
	return [
		{"name": "test_velocity_zero_on_idle", "callable": Callable(self, "test_velocity_zero_on_idle")},
		{"name": "test_velocity_respects_yaw_and_diagonal_cap", "callable": Callable(self, "test_velocity_respects_yaw_and_diagonal_cap")},
		{"name": "test_arena_and_desk_clearance_clamp", "callable": Callable(self, "test_arena_and_desk_clearance_clamp")},
	]


func test_velocity_zero_on_idle() -> bool:
	var vel: Vector3 = WalkController.compute_horizontal_velocity(Vector2.ZERO, 0.5, 4.2)
	return vel.is_zero_approx()


func test_velocity_respects_yaw_and_diagonal_cap() -> bool:
	var diag: Vector3 = WalkController.compute_horizontal_velocity(Vector2(1.0, 1.0), 0.0, 4.0)
	if absf(diag.length() - 4.0) > 0.01:
		printerr("  Diagonal excedeu velocidade máxima: %.3f" % diag.length())
		return false

	var rotated: Vector3 = WalkController.compute_horizontal_velocity(Vector2(0.0, 1.0), PI * 0.5, 3.0)
	if not rotated.is_equal_approx(Vector3(-3.0, 0.0, 0.0)):
		printerr("  Rotação por yaw divergente: %s" % str(rotated))
		return false
	return true


func test_arena_and_desk_clearance_clamp() -> bool:
	var inside_desk: Vector3 = WalkController.clamp_position_to_arena(Vector3(0.0, 1.48, 0.2), 18.0, 1.35)
	if Vector2(inside_desk.x, inside_desk.z).length() < 1.34:
		printerr("  Não afastou do raio da mesa.")
		return false

	var outside_arena: Vector3 = WalkController.clamp_position_to_arena(Vector3(50.0, 1.48, 0.0), 18.0, 1.35)
	if absf(outside_arena.x - 18.0) > 0.01:
		printerr("  Não limitou ao raio da arena.")
		return false
	return true