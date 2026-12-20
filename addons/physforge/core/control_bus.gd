class_name PFControlBus
extends RefCounted

## Decoupled input channel for PhysForge contraptions.
## By default (override_active == false), blocks read live player Input actions.
## When override_active == true, blocks read scripted/replayed/test commands instead,
## enabling Director Timelines, Replay Recording, AI pilots, and deterministic tests.

var override_active: bool = false

var _drive: float = 0.0
var _steer: float = 0.0
var _thrust: bool = false
var _piston: bool = false
var _hinge: float = 0.0

var _detach_queued: bool = false
var _detach_active_frame: int = -1
var _explode_queued: bool = false
var _explode_active_frame: int = -1
var _fire_queued: bool = false
var _fire_active_frame: int = -1


func set_override_enabled(enabled: bool) -> void:
	override_active = enabled
	if not enabled:
		reset_override_state()


func reset_override_state() -> void:
	_drive = 0.0
	_steer = 0.0
	_thrust = false
	_piston = false
	_hinge = 0.0
	_detach_queued = false
	_detach_active_frame = -1
	_explode_queued = false
	_explode_active_frame = -1
	_fire_queued = false
	_fire_active_frame = -1


func set_axes(drive_val: float, steer_val: float, thrust_val: bool = false) -> void:
	_drive = clampf(drive_val, -1.0, 1.0)
	_steer = clampf(steer_val, -1.0, 1.0)
	_thrust = thrust_val


func set_mechanism_axes(piston_val: bool, hinge_val: float) -> void:
	_piston = piston_val
	_hinge = clampf(hinge_val, -1.0, 1.0)


func trigger_detach() -> void:
	_detach_queued = true


func trigger_explode() -> void:
	_explode_queued = true


func trigger_fire() -> void:
	_fire_queued = true


func get_drive() -> float:
	if override_active:
		return _drive
	return Input.get_axis("pf_backward", "pf_forward")


func get_steer() -> float:
	if override_active:
		return _steer
	return Input.get_axis("pf_left", "pf_right")


func is_thrusting() -> bool:
	if override_active:
		return _thrust
	return Input.is_action_pressed("pf_thrust")


func is_piston_active() -> bool:
	if override_active:
		return _piston
	return Input.is_action_pressed("pf_piston")


func get_hinge_axis() -> float:
	if override_active:
		return _hinge
	return Input.get_axis("pf_hinge_neg", "pf_hinge_pos")


func is_detach_triggered() -> bool:
	if not override_active:
		return Input.is_action_just_pressed("pf_detach")
	var cur_frame := Engine.get_physics_frames()
	if _detach_queued:
		_detach_queued = false
		_detach_active_frame = cur_frame
	return _detach_active_frame == cur_frame


func is_explode_triggered() -> bool:
	if not override_active:
		return Input.is_action_just_pressed("pf_explode")
	var cur_frame := Engine.get_physics_frames()
	if _explode_queued:
		_explode_queued = false
		_explode_active_frame = cur_frame
	return _explode_active_frame == cur_frame


func is_fire_triggered() -> bool:
	if not override_active:
		return Input.is_action_just_pressed("pf_fire")
	var cur_frame := Engine.get_physics_frames()
	if _fire_queued:
		_fire_queued = false
		_fire_active_frame = cur_frame
	return _fire_active_frame == cur_frame


## Snapshot helpers for Replay / Director Timeline recording
func capture_live_snapshot() -> Dictionary:
	return {
		"drive": Input.get_axis("pf_backward", "pf_forward"),
		"steer": Input.get_axis("pf_left", "pf_right"),
		"thrust": Input.is_action_pressed("pf_thrust"),
		"piston": Input.is_action_pressed("pf_piston"),
		"hinge": Input.get_axis("pf_hinge_neg", "pf_hinge_pos"),
		"detach": Input.is_action_just_pressed("pf_detach"),
		"explode": Input.is_action_just_pressed("pf_explode"),
		"fire": Input.is_action_just_pressed("pf_fire"),
	}


func apply_snapshot(snap: Dictionary) -> void:
	override_active = true
	set_axes(
		float(snap.get("drive", 0.0)),
		float(snap.get("steer", 0.0)),
		bool(snap.get("thrust", false))
	)
	set_mechanism_axes(
		bool(snap.get("piston", false)),
		float(snap.get("hinge", 0.0))
	)
	if bool(snap.get("detach", false)):
		trigger_detach()
	if bool(snap.get("explode", false)):
		trigger_explode()
	if bool(snap.get("fire", false)):
		trigger_fire()
