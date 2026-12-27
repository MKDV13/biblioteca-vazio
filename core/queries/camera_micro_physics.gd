class_name CameraMicroPhysics
extends RefCounted
## Pure micro-physics module for subtle headbob, breathing, hand sway, and footsteps.
## When enabled == false, visual offsets/roll/hand sway damp cleanly to zero to avoid
## motion sickness, while footstep cadence continues silently during grounded walking
## so footstep audio cues can remain natural.

const MIN_INTENSITY: float = 0.0
const MAX_INTENSITY: float = 1.5
const DEFAULT_INTENSITY: float = 1.0
const MAX_CAMERA_ROLL_RAD: float = 0.012
const WALK_SPEED_THRESHOLD: float = 0.12
const STEP_RATE_HZ: float = 1.9
const BREATH_FREQ_HZ: float = 0.24
const BREATH_AMP_X: float = 0.0008
const BREATH_AMP_Y: float = 0.0032
const BOB_AMP_X: float = 0.014
const BOB_AMP_Y: float = 0.022
const BOB_AMP_Z: float = 0.004
const CAM_DAMP_SPEED: float = 11.0
const ROLL_DAMP_SPEED: float = 10.0
const HAND_DAMP_SPEED: float = 9.0
const ZOOM_ATTENUATION_AT_MAX: float = 0.18

var _enabled: bool = true
var _intensity: float = DEFAULT_INTENSITY
var _camera_offset: Vector3 = Vector3.ZERO
var _camera_roll_rad: float = 0.0
var _hand_sway_offset: Vector3 = Vector3.ZERO
var _half_stride_progress: float = 0.0
var _step_parity: int = 0
var _step_fired_in_half: bool = false
var _step_index: int = 0
var _breath_phase: float = 0.0
var _step_result: Dictionary = {
	"camera_offset": Vector3.ZERO,
	"camera_roll_rad": 0.0,
	"hand_sway_offset": Vector3.ZERO,
	"footstep_triggered": false,
	"step_index": 0,
}


func set_enabled(value: bool) -> void:
	_enabled = value


func is_enabled() -> bool:
	return _enabled


func set_intensity(value: float) -> void:
	if is_nan(value) or is_inf(value):
		return
	_intensity = clampf(value, MIN_INTENSITY, MAX_INTENSITY)


func get_intensity() -> float:
	return _intensity


func reset() -> void:
	_camera_offset = Vector3.ZERO
	_camera_roll_rad = 0.0
	_hand_sway_offset = Vector3.ZERO
	_half_stride_progress = 0.0
	_step_parity = 0
	_step_fired_in_half = false
	_step_index = 0
	_breath_phase = 0.0
	_step_result["camera_offset"] = Vector3.ZERO
	_step_result["camera_roll_rad"] = 0.0
	_step_result["hand_sway_offset"] = Vector3.ZERO
	_step_result["footstep_triggered"] = false
	_step_result["step_index"] = 0


func step(
	delta: float,
	planar_speed: float,
	max_speed: float,
	grounded: bool = true,
	yaw_delta: float = 0.0,
	zoom_level: float = 0.0
) -> Dictionary:
	if is_nan(delta) or is_inf(delta) or delta <= 0.0:
		_step_result["camera_offset"] = _camera_offset
		_step_result["camera_roll_rad"] = _camera_roll_rad
		_step_result["hand_sway_offset"] = _hand_sway_offset
		_step_result["footstep_triggered"] = false
		_step_result["step_index"] = _step_index
		return _step_result

	var safe_delta: float = delta
	var safe_speed: float = 0.0
	if not is_nan(planar_speed) and not is_inf(planar_speed):
		safe_speed = maxf(planar_speed, 0.0)
	var safe_max_speed: float = 0.0
	if not is_nan(max_speed) and not is_inf(max_speed):
		safe_max_speed = maxf(max_speed, 0.0)
	var safe_yaw_delta: float = 0.0
	if not is_nan(yaw_delta) and not is_inf(yaw_delta):
		safe_yaw_delta = yaw_delta

	var speed_ratio: float = (
		clampf(safe_speed / safe_max_speed, 0.0, 1.0)
		if safe_max_speed > 0.0001
		else 0.0
	)
	var walking: bool = grounded and speed_ratio >= WALK_SPEED_THRESHOLD
	var footstep_triggered: bool = false

	# Footstep cadence runs independently of visual sway so disabling visual micro-physics
	# converges camera/hand offsets to zero while keeping grounded step events silent & natural.
	if walking:
		_half_stride_progress += safe_delta * STEP_RATE_HZ * speed_ratio
		if _half_stride_progress >= 0.5 and not _step_fired_in_half:
			_step_fired_in_half = true
			footstep_triggered = true
			_step_index += 1
		while _half_stride_progress >= 1.0:
			_half_stride_progress -= 1.0
			_step_parity = 1 - _step_parity
			_step_fired_in_half = false
			if _half_stride_progress >= 0.5 and not _step_fired_in_half:
				_step_fired_in_half = true
				footstep_triggered = true
				_step_index += 1

	var stride_phase: float = (_half_stride_progress + float(_step_parity)) * PI
	var walk_weight: float = speed_ratio if grounded else 0.0
	var yaw_vel: float = clampf(safe_yaw_delta / safe_delta, -6.0, 6.0)

	var target_cam_offset: Vector3 = Vector3.ZERO
	var target_roll: float = 0.0
	var target_hand_sway: Vector3 = Vector3.ZERO

	var safe_zoom: float = 0.0
	if not is_nan(zoom_level) and not is_inf(zoom_level):
		safe_zoom = clampf(zoom_level, 0.0, 1.0)
	var zoom_attenuation: float = lerpf(1.0, ZOOM_ATTENUATION_AT_MAX, safe_zoom)
	var cam_intensity: float = _intensity * zoom_attenuation

	if _enabled and _intensity > 0.0:
		_breath_phase = fposmod(_breath_phase + safe_delta * TAU * BREATH_FREQ_HZ, TAU)
		target_cam_offset = Vector3(
			(cos(stride_phase) * BOB_AMP_X * walk_weight + sin(_breath_phase * 0.5) * BREATH_AMP_X) * cam_intensity,
			(cos(2.0 * stride_phase) * 0.5 * BOB_AMP_Y * walk_weight + sin(_breath_phase) * BREATH_AMP_Y) * cam_intensity,
			(-absf(sin(stride_phase)) * BOB_AMP_Z * walk_weight) * cam_intensity
		)
		target_roll = clampf(
			(-yaw_vel * 0.0022 - cos(stride_phase) * 0.0035 * walk_weight) * cam_intensity,
			-MAX_CAMERA_ROLL_RAD,
			MAX_CAMERA_ROLL_RAD
		)
		target_hand_sway = Vector3(
			clampf((-yaw_vel * 0.0085 - cos(stride_phase) * 0.010 * walk_weight) * _intensity, -0.035, 0.035),
			clampf((sin(2.0 * stride_phase) * 0.009 * walk_weight) * _intensity, -0.025, 0.025),
			clampf((absf(yaw_vel) * 0.002 - 0.006 * walk_weight) * _intensity, -0.020, 0.020)
		)

	var cam_alpha: float = 1.0 - exp(-CAM_DAMP_SPEED * safe_delta)
	var roll_alpha: float = 1.0 - exp(-ROLL_DAMP_SPEED * safe_delta)
	var hand_alpha: float = 1.0 - exp(-HAND_DAMP_SPEED * safe_delta)

	_camera_offset = _camera_offset.lerp(target_cam_offset, cam_alpha)
	_camera_roll_rad = clampf(
		lerpf(_camera_roll_rad, target_roll, roll_alpha),
		-MAX_CAMERA_ROLL_RAD,
		MAX_CAMERA_ROLL_RAD
	)
	_hand_sway_offset = _hand_sway_offset.lerp(target_hand_sway, hand_alpha)

	if not _enabled or _intensity <= 0.0:
		if _camera_offset.length() < 0.00005:
			_camera_offset = Vector3.ZERO
		if absf(_camera_roll_rad) < 0.00002:
			_camera_roll_rad = 0.0
		if _hand_sway_offset.length() < 0.00005:
			_hand_sway_offset = Vector3.ZERO

	_step_result["camera_offset"] = _camera_offset
	_step_result["camera_roll_rad"] = _camera_roll_rad
	_step_result["hand_sway_offset"] = _hand_sway_offset
	_step_result["footstep_triggered"] = footstep_triggered
	_step_result["step_index"] = _step_index
	return _step_result
