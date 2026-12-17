class_name PFTimeController
extends Node

## Controls cinematic Slow-Motion (both Auto Slow-Mo on explosions/shatters and Manual Slow-Mo).
## Always guarantees Engine.time_scale resets safely to 1.0 on reset_time() and _exit_tree().

signal slow_mo_state_changed(is_active: bool, current_scale: float)

@export_range(0.08, 0.75, 0.02) var manual_slow_mo_scale: float = 0.25
@export_range(0.08, 0.60, 0.02) var auto_slow_mo_scale: float = 0.22
@export_range(0.2, 3.0, 0.1) var auto_slow_mo_duration_sec: float = 1.05
@export_range(1.0, 15.0, 0.5) var recovery_speed: float = 5.5

var _manual_active: bool = false
var _auto_remaining_sec: float = 0.0
var _auto_target_scale: float = 0.22
var _was_active: bool = false


func trigger_auto_slow_mo(scale_override: float = -1.0, duration_override: float = -1.0) -> void:
	_auto_target_scale = scale_override if scale_override > 0.0 else auto_slow_mo_scale
	var dur := duration_override if duration_override > 0.0 else auto_slow_mo_duration_sec
	_auto_remaining_sec = maxf(_auto_remaining_sec, dur)
	Engine.time_scale = minf(Engine.time_scale, _auto_target_scale)


func set_manual_slow_mo(active: bool) -> void:
	_manual_active = active


func reset_time() -> void:
	_manual_active = false
	_auto_remaining_sec = 0.0
	Engine.time_scale = 1.0
	if _was_active:
		_was_active = false
		slow_mo_state_changed.emit(false, 1.0)


func _process(delta: float) -> void:
	var unscaled_delta := delta / maxf(Engine.time_scale, 0.05)

	if _auto_remaining_sec > 0.0:
		_auto_remaining_sec = maxf(0.0, _auto_remaining_sec - unscaled_delta)

	var target_scale := 1.0
	if _manual_active:
		target_scale = minf(target_scale, manual_slow_mo_scale)
	if _auto_remaining_sec > 0.0:
		target_scale = minf(target_scale, _auto_target_scale)

	var next_scale := lerpf(Engine.time_scale, target_scale, clampf(unscaled_delta * recovery_speed, 0.0, 1.0))
	if absf(next_scale - 1.0) < 0.01 and target_scale >= 0.99:
		next_scale = 1.0
	Engine.time_scale = clampf(next_scale, 0.05, 1.0)

	var is_active := Engine.time_scale < 0.95
	if is_active != _was_active:
		_was_active = is_active
		slow_mo_state_changed.emit(is_active, Engine.time_scale)


func _exit_tree() -> void:
	Engine.time_scale = 1.0
