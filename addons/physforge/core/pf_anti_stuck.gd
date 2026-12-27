class_name PFAntiStuck
extends Node

## Universal 3-tier progressive anti-stuck watchdog component.
## Attach as a child of any RigidBody3D or CharacterBody3D (player, NPC, vehicle core, or ball).
## Checks movement on a lightweight timer (skips when sleeping/frozen/disabled):
##   Tier 1 (NUDGE):         Gentle escape impulse + slight upward lift.
##   Tier 2 (PHASE_THROUGH): Briefly masks out dynamic obstacles to slip free of wedges.
##   Tier 3 (RELOCATE):      Restores the last verified safe transform & emits stuck_critical.

signal stuck_detected(tier: int, body: Node3D)
signal stuck_recovered(tier: int, body: Node3D)
signal stuck_critical(body: Node3D)

@export_group("Monitoring")
@export var monitoring_enabled: bool = true
@export_range(0.1, 2.0, 0.05) var check_interval_sec: float = 0.30
@export_range(0.02, 1.0, 0.02) var min_move_distance: float = 0.14
@export_range(0.5, 10.0, 0.25) var nudge_delay_sec: float = 1.5
@export_range(1.0, 12.0, 0.25) var phase_delay_sec: float = 2.7
@export_range(1.5, 15.0, 0.25) var relocate_delay_sec: float = 4.2

@export_group("Recovery Tuning")
@export_range(1.0, 30.0, 0.5) var nudge_speed: float = 6.5
@export_range(0.05, 1.0, 0.05) var nudge_lift_y: float = 0.22
@export_range(0.1, 1.0, 0.05) var phase_duration_sec: float = 0.25
@export var phase_keep_mask: int = PFCollisionLayers.WORLD
@export var auto_relocate_on_tier3: bool = true

var _target_body: PhysicsBody3D = null
var _check_timer: float = 0.0
var _stuck_time: float = 0.0
var _current_tier: int = 0
var _last_check_pos: Vector3 = Vector3.ZERO
var _last_safe_transform: Transform3D = Transform3D.IDENTITY
var _has_safe_transform: bool = false

var _is_phasing: bool = false
var _phase_timer: float = 0.0
var _saved_collision_mask: int = 1


func _ready() -> void:
	_target_body = get_parent() as PhysicsBody3D
	if _target_body != null:
		_last_check_pos = _target_body.global_position
		_last_safe_transform = _target_body.global_transform
		_has_safe_transform = true


func set_monitoring_enabled(enabled: bool) -> void:
	monitoring_enabled = enabled
	if not enabled:
		reset_watchdog()


func reset_watchdog() -> void:
	_stuck_time = 0.0
	_current_tier = 0
	_check_timer = 0.0
	if is_instance_valid(_target_body):
		_last_check_pos = _target_body.global_position
	_end_phase_through()


func mark_safe_point(xform: Transform3D) -> void:
	_last_safe_transform = xform
	_has_safe_transform = true


func _physics_process(delta: float) -> void:
	if not is_instance_valid(_target_body):
		return

	if _is_phasing:
		_phase_timer -= delta
		if _phase_timer <= 0.0:
			_end_phase_through()

	if not monitoring_enabled:
		return

	if _target_body is RigidBody3D:
		var rb := _target_body as RigidBody3D
		if rb.freeze or rb.sleeping:
			_stuck_time = 0.0
			_current_tier = 0
			return

	_check_timer += delta
	if _check_timer < check_interval_sec:
		return

	var step_dt := _check_timer
	_check_timer = 0.0

	var cur_pos := _target_body.global_position
	var moved := cur_pos.distance_to(_last_check_pos)
	_last_check_pos = cur_pos

	if moved >= min_move_distance:
		if _current_tier > 0:
			stuck_recovered.emit(_current_tier, _target_body)
		_stuck_time = 0.0
		_current_tier = 0
		_last_safe_transform = _target_body.global_transform
		_has_safe_transform = true
		return

	_stuck_time += step_dt

	if _stuck_time >= relocate_delay_sec and _current_tier < 3:
		_current_tier = 3
		stuck_detected.emit(3, _target_body)
		_perform_tier3_relocate()
	elif _stuck_time >= phase_delay_sec and _current_tier < 2:
		_current_tier = 2
		stuck_detected.emit(2, _target_body)
		_perform_tier2_phase()
	elif _stuck_time >= nudge_delay_sec and _current_tier < 1:
		_current_tier = 1
		stuck_detected.emit(1, _target_body)
		_perform_tier1_nudge()


func _perform_tier1_nudge() -> void:
	var escape_dir := _pick_escape_direction()
	if _target_body is RigidBody3D:
		var rb := _target_body as RigidBody3D
		rb.sleeping = false
		rb.global_position.y += nudge_lift_y
		rb.apply_central_impulse(escape_dir * (nudge_speed * rb.mass))
	elif _target_body is CharacterBody3D:
		var cb := _target_body as CharacterBody3D
		cb.global_position += escape_dir * 0.35 + Vector3(0.0, nudge_lift_y, 0.0)
		cb.velocity = escape_dir * nudge_speed


func _perform_tier2_phase() -> void:
	if not _is_phasing:
		_saved_collision_mask = _target_body.collision_mask
		_target_body.collision_mask = phase_keep_mask
		_is_phasing = true
	_phase_timer = phase_duration_sec
	_perform_tier1_nudge()


func _end_phase_through() -> void:
	if _is_phasing and is_instance_valid(_target_body):
		_target_body.collision_mask = _saved_collision_mask
	_is_phasing = false
	_phase_timer = 0.0


func _perform_tier3_relocate() -> void:
	_end_phase_through()
	stuck_critical.emit(_target_body)
	if auto_relocate_on_tier3 and _has_safe_transform:
		if _target_body is RigidBody3D:
			var rb := _target_body as RigidBody3D
			rb.linear_velocity = Vector3.ZERO
			rb.angular_velocity = Vector3.ZERO
			rb.sleeping = false
		elif _target_body is CharacterBody3D:
			(_target_body as CharacterBody3D).velocity = Vector3.ZERO
		_target_body.global_transform = _last_safe_transform
	_stuck_time = 0.0
	_current_tier = 0
	_last_check_pos = _target_body.global_position


func _pick_escape_direction() -> Vector3:
	if _target_body is CharacterBody3D:
		var cb := _target_body as CharacterBody3D
		if cb.get_slide_collision_count() > 0:
			var n := cb.get_slide_collision(0).get_normal()
			var flat := Vector3(n.x, 0.15, n.z)
			if flat.length_squared() > 0.01:
				return flat.normalized()
	var angle := randf() * TAU
	return Vector3(cos(angle), 0.25, sin(angle)).normalized()


func _exit_tree() -> void:
	_end_phase_through()
