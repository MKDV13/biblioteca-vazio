class_name ShelfWatcher
extends Node3D

signal retreated()

const PEEK_OFFSET_X: float = 0.25
const APPEAR_DURATION_SEC: float = 0.48
const RETREAT_DURATION_SEC: float = 0.26
const MAX_LIFETIME_SEC: float = 5.5

var _side_sign: float = 1.0
var _hidden_x: float = 0.0
var _peek_x: float = 0.0
var _age_sec: float = 0.0
var _retreating: bool = false
var _active_tween: Tween = null
var _head_pivot: Node3D = null


func configure(side_sign: float, shelf_half_width: float, shelf_depth: float, peek_y: float) -> void:
	_side_sign = -1.0 if side_sign < 0.0 else 1.0
	_hidden_x = _side_sign * (shelf_half_width - 0.16)
	_peek_x = _side_sign * (shelf_half_width + PEEK_OFFSET_X)
	position = Vector3(_hidden_x, peek_y, shelf_depth * 0.5 + 0.07)
	_build_silhouette()


func appear() -> void:
	_kill_tween()
	_age_sec = 0.0
	_retreating = false
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_OUT)
	tween.tween_property(self, "position:x", _peek_x, APPEAR_DURATION_SEC)


func advance_lifetime(delta: float) -> bool:
	if _retreating:
		return false
	_age_sec += delta
	return _age_sec >= MAX_LIFETIME_SEC


func is_retreating() -> bool:
	return _retreating


func get_peek_world_position() -> Vector3:
	if _head_pivot != null and is_instance_valid(_head_pivot):
		return _head_pivot.global_position
	return global_position


func retreat_and_free() -> void:
	if _retreating:
		return
	_retreating = true
	_kill_tween()
	retreated.emit()
	var tween: Tween = create_tween()
	_active_tween = tween
	tween.set_trans(Tween.TRANS_CUBIC)
	tween.set_ease(Tween.EASE_IN)
	tween.tween_property(self, "position:x", _hidden_x, RETREAT_DURATION_SEC)
	tween.tween_callback(queue_free)


func cancel_immediately() -> void:
	_retreating = true
	_kill_tween()
	queue_free()


func _kill_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null


func _build_silhouette() -> void:
	_head_pivot = Node3D.new()
	_head_pivot.name = "SilhouetteHead"
	# Leve inclinação curiosa para fora da borda da estante
	_head_pivot.rotation = Vector3(0.0, 0.0, -_side_sign * deg_to_rad(10.0))
	add_child(_head_pivot)

	var shadow_mat: StandardMaterial3D = StandardMaterial3D.new()
	shadow_mat.albedo_color = Color(0.025, 0.025, 0.03, 1.0)
	shadow_mat.roughness = 0.98

	var eye_mat: StandardMaterial3D = StandardMaterial3D.new()
	eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	eye_mat.albedo_color = Color(0.56, 0.55, 0.50, 1.0)

	# Cabeça oval discreta (sem luz dinâmica)
	var head_node: MeshInstance3D = MeshInstance3D.new()
	head_node.name = "HeadMesh"
	var head_mesh: SphereMesh = SphereMesh.new()
	head_mesh.radius = 0.13
	head_mesh.height = 0.30
	head_mesh.radial_segments = 14
	head_mesh.rings = 8
	head_node.mesh = head_mesh
	head_node.material_override = shadow_mat
	head_node.scale = Vector3(0.86, 1.08, 0.55)
	_head_pivot.add_child(head_node)

	# Pescoço/ombro sombrio fino
	var shoulder_node: MeshInstance3D = MeshInstance3D.new()
	shoulder_node.name = "ShoulderMesh"
	var shoulder_mesh: BoxMesh = BoxMesh.new()
	shoulder_mesh.size = Vector3(0.24, 0.34, 0.08)
	shoulder_node.mesh = shoulder_mesh
	shoulder_node.material_override = shadow_mat
	shoulder_node.position = Vector3(-_side_sign * 0.04, -0.26, 0.01)
	_head_pivot.add_child(shoulder_node)

	# Dois olhos pálidos mínimos virados para -Z (frente da estante)
	for eye_side: float in [-1.0, 1.0]:
		var eye_node: MeshInstance3D = MeshInstance3D.new()
		eye_node.name = "Eye_%s" % ("L" if eye_side < 0.0 else "R")
		var eye_mesh: BoxMesh = BoxMesh.new()
		eye_mesh.size = Vector3(0.028, 0.012, 0.01)
		eye_node.mesh = eye_mesh
		eye_node.material_override = eye_mat
		eye_node.position = Vector3(eye_side * 0.042, 0.018, -0.072)
		_head_pivot.add_child(eye_node)