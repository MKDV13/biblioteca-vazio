class_name ShelfWatcher
extends Node3D

signal retreated()

const PEEK_OFFSET_X: float = 0.25
const APPEAR_DURATION_SEC: float = 0.48
const RETREAT_DURATION_SEC: float = 0.26
const MAX_LIFETIME_SEC: float = 12.0
const STARE_HOLD_SEC: float = 0.40
const STARTLE_TILT_DEG: float = 3.0
const STARTLE_DURATION_SEC: float = 0.08
const EYE_COLOR: Color = Color(0.84, 0.82, 0.76, 1.0)

static var _shared_shadow_mat: StandardMaterial3D = null
static var _shared_eye_mat: StandardMaterial3D = null
static var _shared_head_mesh: SphereMesh = null
static var _shared_shoulder_mesh: BoxMesh = null
static var _shared_eye_mesh: BoxMesh = null

var _side_sign: float = 1.0
var _hidden_x: float = 0.0
var _peek_x: float = 0.0
var _pivot_hidden_x: float = 0.0
var _pivot_peek_x: float = 0.0
var _age_sec: float = 0.0
var _retreating: bool = false
var _spotted_staring: bool = false
var _stare_remaining: float = 0.0
var _active_tween: Tween = null
var _startle_tween: Tween = null
var _base_head_rot_z: float = 0.0
var _head_pivot: Node3D = null


func configure(side_sign: float, shelf_half_width: float, shelf_depth: float, peek_y: float) -> void:
	_side_sign = -1.0 if side_sign < 0.0 else 1.0
	_hidden_x = _side_sign * (shelf_half_width - 0.16)
	_peek_x = _side_sign * (shelf_half_width + PEEK_OFFSET_X)
	_pivot_hidden_x = 0.0
	_pivot_peek_x = _side_sign * (PEEK_OFFSET_X + 0.16)
	position = Vector3(_hidden_x, peek_y, shelf_depth * 0.5 + 0.07)
	_build_silhouette()


func appear() -> void:
	_kill_tween()
	_age_sec = 0.0
	_retreating = false
	_spotted_staring = false
	_stare_remaining = 0.0
	if _head_pivot == null or not is_instance_valid(_head_pivot):
		return
	_head_pivot.position.x = _pivot_hidden_x
	_head_pivot.rotation.z = _base_head_rot_z
	if is_inside_tree():
		var tween: Tween = create_tween()
		_active_tween = tween
		tween.set_trans(Tween.TRANS_CUBIC)
		tween.set_ease(Tween.EASE_OUT)
		tween.tween_property(_head_pivot, "position:x", _pivot_peek_x, APPEAR_DURATION_SEC)
	else:
		_head_pivot.position.x = _pivot_peek_x


func notify_spotted(immediate_retreat: bool = false) -> void:
	if _retreating:
		return
	if immediate_retreat:
		retreat_and_free()
		return
	if not _spotted_staring:
		_spotted_staring = true
		_stare_remaining = STARE_HOLD_SEC
		if _head_pivot != null and is_instance_valid(_head_pivot):
			if _startle_tween != null and _startle_tween.is_valid():
				_startle_tween.kill()
			_startle_tween = null
			var startle_z: float = _base_head_rot_z + _side_sign * deg_to_rad(STARTLE_TILT_DEG)
			if is_inside_tree():
				var st_tw: Tween = create_tween()
				_startle_tween = st_tw
				st_tw.set_trans(Tween.TRANS_QUAD)
				st_tw.set_ease(Tween.EASE_OUT)
				st_tw.tween_property(_head_pivot, "rotation:z", startle_z, STARTLE_DURATION_SEC)
			else:
				_head_pivot.rotation.z = startle_z


func is_spotted_staring() -> bool:
	return _spotted_staring and not _retreating


func advance_lifetime(delta: float) -> bool:
	if _retreating:
		return false
	var safe_delta: float = maxf(delta, 0.0)
	_age_sec += safe_delta
	if _spotted_staring:
		_stare_remaining -= safe_delta
		if _stare_remaining <= 0.0:
			_spotted_staring = false
			_stare_remaining = 0.0
			retreat_and_free()
			return true
		return false
	return _age_sec >= MAX_LIFETIME_SEC


func is_retreating() -> bool:
	return _retreating


func get_peek_world_position() -> Vector3:
	if _head_pivot != null and is_instance_valid(_head_pivot):
		if _head_pivot.is_inside_tree():
			return _head_pivot.global_position
		return position + (Basis.from_euler(rotation) * _head_pivot.position)
	if is_inside_tree():
		return global_position
	return position


func retreat_and_free() -> void:
	if _retreating:
		return
	_spotted_staring = false
	_stare_remaining = 0.0
	_retreating = true
	_kill_tween()
	retreated.emit()
	if is_inside_tree():
		if _head_pivot != null and is_instance_valid(_head_pivot):
			var tween: Tween = create_tween()
			_active_tween = tween
			tween.set_trans(Tween.TRANS_CUBIC)
			tween.set_ease(Tween.EASE_IN)
			tween.tween_property(_head_pivot, "position:x", _pivot_hidden_x, RETREAT_DURATION_SEC)
			tween.tween_callback(queue_free)
		else:
			queue_free()
	else:
		if _head_pivot != null and is_instance_valid(_head_pivot):
			_head_pivot.position.x = _pivot_hidden_x
		queue_free()


func cancel_immediately() -> void:
	_spotted_staring = false
	_stare_remaining = 0.0
	_retreating = true
	_kill_tween()
	queue_free()


func _kill_tween() -> void:
	if _active_tween != null and _active_tween.is_valid():
		_active_tween.kill()
	_active_tween = null
	if _startle_tween != null and _startle_tween.is_valid():
		_startle_tween.kill()
	_startle_tween = null


static func _ensure_shared_resources() -> void:
	if _shared_shadow_mat == null:
		_shared_shadow_mat = StandardMaterial3D.new()
		_shared_shadow_mat.albedo_color = Color(0.025, 0.025, 0.03, 1.0)
		_shared_shadow_mat.roughness = 0.98
	if _shared_eye_mat == null:
		_shared_eye_mat = StandardMaterial3D.new()
		_shared_eye_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		_shared_eye_mat.albedo_color = EYE_COLOR
	if _shared_head_mesh == null:
		_shared_head_mesh = SphereMesh.new()
		_shared_head_mesh.radius = 0.13
		_shared_head_mesh.height = 0.30
		_shared_head_mesh.radial_segments = 14
		_shared_head_mesh.rings = 8
	if _shared_shoulder_mesh == null:
		_shared_shoulder_mesh = BoxMesh.new()
		_shared_shoulder_mesh.size = Vector3(0.24, 0.34, 0.08)
	if _shared_eye_mesh == null:
		_shared_eye_mesh = BoxMesh.new()
		_shared_eye_mesh.size = Vector3(0.028, 0.012, 0.01)


func _build_silhouette() -> void:
	if _head_pivot != null and is_instance_valid(_head_pivot):
		var prev_parent: Node = _head_pivot.get_parent()
		if prev_parent != null:
			prev_parent.remove_child(_head_pivot)
		_head_pivot.free()
		_head_pivot = null

	_ensure_shared_resources()

	_head_pivot = Node3D.new()
	_head_pivot.name = "SilhouetteHead"
	_head_pivot.position = Vector3(_pivot_hidden_x, 0.0, 0.0)
	# Leve inclinação curiosa para fora da borda da estante
	_base_head_rot_z = -_side_sign * deg_to_rad(10.0)
	_head_pivot.rotation = Vector3(0.0, 0.0, _base_head_rot_z)
	add_child(_head_pivot)

	# Cabeça oval discreta (sem luz dinâmica)
	var head_node: MeshInstance3D = MeshInstance3D.new()
	head_node.name = "HeadMesh"
	head_node.mesh = _shared_head_mesh
	head_node.material_override = _shared_shadow_mat
	head_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	head_node.scale = Vector3(0.86, 1.08, 0.55)
	_head_pivot.add_child(head_node)

	# Pescoço/ombro sombrio fino
	var shoulder_node: MeshInstance3D = MeshInstance3D.new()
	shoulder_node.name = "ShoulderMesh"
	shoulder_node.mesh = _shared_shoulder_mesh
	shoulder_node.material_override = _shared_shadow_mat
	shoulder_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	shoulder_node.position = Vector3(-_side_sign * 0.04, -0.26, 0.01)
	_head_pivot.add_child(shoulder_node)

	# Dois olhos pálidos mínimos virados para -Z (frente da estante)
	for eye_side: float in [-1.0, 1.0]:
		var eye_node: MeshInstance3D = MeshInstance3D.new()
		eye_node.name = "Eye_%s" % ("L" if eye_side < 0.0 else "R")
		eye_node.mesh = _shared_eye_mesh
		eye_node.material_override = _shared_eye_mat
		eye_node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		eye_node.position = Vector3(eye_side * 0.042, 0.018, -0.072)
		_head_pivot.add_child(eye_node)