@tool
class_name PFFlipper
extends AnimatableBody3D

## High-speed pinball flipper built on AnimatableBody3D (sync_to_physics = true)
## plus an active strike Area3D that delivers crisp, punchy tip-scaled impulses
## on the upswing so heavy steel balls rocket back up the table.

signal flipper_activated()
signal flipper_released()
signal flipper_struck(body: Node3D, strike_speed: float)

enum FlipperSide {
	LEFT,
	RIGHT,
}

@export_group("Geometry & Side")
var _side: FlipperSide = FlipperSide.LEFT
@export var side: FlipperSide = FlipperSide.LEFT:
	get:
		return _side
	set(value):
		_side = value
		_schedule_rebuild()

var _arm_length: float = 1.65
@export_range(0.5, 4.0, 0.05) var arm_length: float = 1.65:
	get:
		return _arm_length
	set(value):
		_arm_length = value
		_schedule_rebuild()

var _arm_width: float = 0.28
@export_range(0.15, 0.8, 0.02) var arm_width: float = 0.28:
	get:
		return _arm_width
	set(value):
		_arm_width = value
		_schedule_rebuild()

var _arm_height: float = 0.38
@export_range(0.15, 1.0, 0.02) var arm_height: float = 0.38:
	get:
		return _arm_height
	set(value):
		_arm_height = value
		_schedule_rebuild()

var _flipper_color: Color = Color(0.95, 0.78, 0.16)
@export var flipper_color: Color = Color(0.95, 0.78, 0.16):
	get:
		return _flipper_color
	set(value):
		_flipper_color = value
		_schedule_rebuild()

@export_group("Motion & Strike Power")
@export_range(-60.0, 60.0, 1.0) var rest_angle_deg: float = -26.0
@export_range(-60.0, 60.0, 1.0) var active_angle_deg: float = 34.0
@export_range(200.0, 2200.0, 20.0) var swing_up_speed_deg: float = 1350.0
@export_range(100.0, 1400.0, 20.0) var return_speed_deg: float = 520.0
@export_range(8.0, 45.0, 0.5) var min_strike_speed: float = 20.0
@export_range(12.0, 60.0, 0.5) var max_tip_strike_speed: float = 34.0

@export_group("Input (Optional — Can Also Control via set_pressed())")
@export var input_action: String = ""
@export var fallback_keycode: Key = KEY_NONE

var _rebuild_queued: bool = false
var _current_angle_deg: float = 0.0
var _base_rotation_y: float = 0.0
var _is_pressed_override: bool = false
var _use_override: bool = false
var _was_active: bool = false
var _strike_zone: Area3D = null
var _struck_cooldowns: Dictionary = {} # instance_id -> float


func _ready() -> void:
	add_to_group("pf_flippers")
	sync_to_physics = true
	if not Engine.is_editor_hint():
		_base_rotation_y = rotation.y
		_current_angle_deg = _signed_angle(rest_angle_deg)
	_build_geometry()
	if not Engine.is_editor_hint():
		_apply_angle()


func _schedule_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_flush_rebuild")


func _flush_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		_build_geometry()


func _signed_angle(deg: float) -> float:
	return deg if _side == FlipperSide.LEFT else -deg


func _build_geometry() -> void:
	for child_name in ["_PFFlipperMesh", "_PFFlipperPivotCap", "_PFFlipperCollider", "_PFStrikeZone"]:
		var old := get_node_or_null(child_name)
		if old != null:
			old.queue_free()

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = 0.45
	phys_mat.friction = 0.12
	physics_material_override = phys_mat

	var dir_sign := 1.0 if _side == FlipperSide.LEFT else -1.0
	var center_offset := Vector3(dir_sign * (_arm_length * 0.5), 0.0, 0.0)

	# Collider (scale stays Vector3.ONE)
	var col := CollisionShape3D.new()
	col.name = "_PFFlipperCollider"
	var box_shape := BoxShape3D.new()
	box_shape.size = Vector3(_arm_length, _arm_height, _arm_width)
	col.shape = box_shape
	col.position = center_offset
	add_child(col)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = _flipper_color
	mat.roughness = 0.25
	mat.metallic = 0.25

	# Arm mesh
	var arm_mesh := MeshInstance3D.new()
	arm_mesh.name = "_PFFlipperMesh"
	var bm := BoxMesh.new()
	bm.size = Vector3(_arm_length, _arm_height, _arm_width)
	bm.material = mat
	arm_mesh.mesh = bm
	arm_mesh.position = center_offset
	add_child(arm_mesh)

	# Pivot cylinder cap
	var cap := MeshInstance3D.new()
	cap.name = "_PFFlipperPivotCap"
	var cm := CylinderMesh.new()
	cm.top_radius = _arm_width * 0.65
	cm.bottom_radius = _arm_width * 0.65
	cm.height = _arm_height * 1.06
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.18, 0.20, 0.24)
	cap_mat.metallic = 0.75
	cap_mat.roughness = 0.25
	cm.material = cap_mat
	cap.mesh = cm
	add_child(cap)

	# Strike sensor along the top (-Z) striking face of the flipper
	_strike_zone = Area3D.new()
	_strike_zone.name = "_PFStrikeZone"
	_strike_zone.monitoring = not Engine.is_editor_hint()
	_strike_zone.monitorable = false
	var zcol := CollisionShape3D.new()
	var zbox := BoxShape3D.new()
	zbox.size = Vector3(_arm_length + 0.16, _arm_height * 1.35, _arm_width + 0.34)
	zcol.shape = zbox
	zcol.position = center_offset + Vector3(0.0, 0.0, -0.10)
	_strike_zone.add_child(zcol)
	add_child(_strike_zone)


func set_pressed(active: bool) -> void:
	_use_override = true
	_is_pressed_override = active


func clear_pressed_override() -> void:
	_use_override = false


func _read_active_input() -> bool:
	if _use_override:
		return _is_pressed_override
	if not input_action.is_empty() and InputMap.has_action(input_action):
		if Input.is_action_pressed(input_action):
			return true
	if fallback_keycode != KEY_NONE:
		return Input.is_physical_key_pressed(fallback_keycode)
	return false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if not _struck_cooldowns.is_empty():
		var expired: Array = []
		for key_id in _struck_cooldowns:
			var rem: float = _struck_cooldowns[key_id] - delta
			if rem <= 0.0:
				expired.append(key_id)
			else:
				_struck_cooldowns[key_id] = rem
		for key_id in expired:
			_struck_cooldowns.erase(key_id)

	var active := _read_active_input()
	if active != _was_active:
		_was_active = active
		if active:
			flipper_activated.emit()
		else:
			flipper_released.emit()

	var target := _signed_angle(active_angle_deg if active else rest_angle_deg)
	var speed := swing_up_speed_deg if active else return_speed_deg
	var prev_angle := _current_angle_deg
	_current_angle_deg = move_toward(_current_angle_deg, target, speed * delta)
	var is_swinging_up := active and absf(_current_angle_deg - prev_angle) > 0.15

	_apply_angle()

	if is_swinging_up:
		_apply_upswing_strike()


func _apply_upswing_strike() -> void:
	if _strike_zone == null:
		return
	var strike_dir := (-global_basis.z).normalized()
	for body in _strike_zone.get_overlapping_bodies():
		if not (body is RigidBody3D):
			continue
		var rb := body as RigidBody3D
		if rb.freeze:
			continue
		var id_key := rb.get_instance_id()
		if _struck_cooldowns.has(id_key):
			continue
		_struck_cooldowns[id_key] = 0.12

		# Scale strike power from pivot (0.0) to tip (1.0) just like a real pinball bat
		var local_p := to_local(rb.global_position)
		var lever_ratio := clampf(absf(local_p.x) / maxf(_arm_length, 0.1), 0.2, 1.0)
		var target_speed := lerpf(min_strike_speed, max_tip_strike_speed, lever_ratio)

		rb.sleeping = false
		var cur_along := rb.linear_velocity.dot(strike_dir)
		var needed_dv := maxf(0.0, target_speed - cur_along)
		if needed_dv > 0.1:
			rb.apply_central_impulse(strike_dir * (needed_dv * rb.mass))
			flipper_struck.emit(rb, target_speed)


func _apply_angle() -> void:
	rotation.y = _base_rotation_y + deg_to_rad(_current_angle_deg)
