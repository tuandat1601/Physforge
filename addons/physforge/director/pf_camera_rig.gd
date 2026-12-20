class_name PFCameraRig
extends Node3D

## Single-Camera cinematic rig driven by PFCameraShot presets.
## Supports instant CUT or smooth BLEND between shots, handheld micro-drift,
## impact trauma camera shake, and optional Depth of Field.

signal shot_changed(index: int, shot: PFCameraShot)

@export var shots: Array[PFCameraShot] = []
@export var active_shot_index: int = 0
@export_range(0.5, 6.0, 0.1) var shake_decay_rate: float = 2.4
@export_range(0.05, 1.5, 0.05) var max_shake_offset: float = 0.42
@export_range(0.5, 8.0, 0.25) var max_shake_roll_deg: float = 3.2

var camera: Camera3D = null
var subject_node: Node3D = null
var fallback_focus_point: Vector3 = Vector3(0.0, 2.0, 0.0)

# Free orbit controls (used when current shot mode is FREE_ORBIT)
var free_yaw: float = 0.28
var free_pitch: float = -0.34
var free_distance: float = 11.5

var _trauma: float = 0.0
var _noise_time: float = 0.0
var _orbit_angle: float = 0.35
var _current_pos: Vector3 = Vector3(0.0, 6.0, 10.0)
var _current_look: Vector3 = Vector3(0.0, 2.0, 0.0)
var _current_fov: float = 62.0
var _blend_elapsed: float = 1.0
var _blend_duration: float = 0.0
var _blend_start_pos: Vector3 = Vector3.ZERO
var _blend_start_look: Vector3 = Vector3.ZERO
var _blend_start_fov: float = 62.0
var _cam_attributes: CameraAttributesPractical = null


func _ready() -> void:
	_ensure_camera()
	if shots.is_empty():
		shots = create_default_shots()
	set_shot(clampi(active_shot_index, 0, shots.size() - 1), true)


func _ensure_camera() -> void:
	if camera != null:
		return
	for child in get_children():
		if child is Camera3D:
			camera = child as Camera3D
			break
	if camera == null:
		camera = Camera3D.new()
		camera.name = "DirectorCamera3D"
		add_child(camera)

	_cam_attributes = CameraAttributesPractical.new()
	camera.attributes = _cam_attributes
	camera.current = true


static func create_default_shots() -> Array[PFCameraShot]:
	var list: Array[PFCameraShot] = []

	# 0. Chase Action Cam
	var chase := PFCameraShot.new()
	chase.shot_name = "Chase Action"
	chase.mode = PFCameraShot.ShotMode.FOLLOW_CHASE
	chase.fov = 64.0
	chase.local_offset = Vector3(0.0, 4.2, 9.2)
	chase.look_at_offset = Vector3(0.0, 0.8, -2.5)
	chase.follow_smooth = 6.5
	chase.handheld_intensity = 0.08
	list.append(chase)

	# 1. Low-Angle Wall Impact Tripod (dramatic cinema shot)
	var low_wall := PFCameraShot.new()
	low_wall.shot_name = "Low Wall Impact"
	low_wall.mode = PFCameraShot.ShotMode.STATIC_TRACK
	low_wall.fov = 44.0
	low_wall.fixed_world_position = Vector3(6.8, 1.8, -13.5)
	low_wall.look_at_offset = Vector3(0.0, 1.2, 0.0)
	low_wall.handheld_intensity = 0.14
	low_wall.dof_enabled = true
	low_wall.dof_far_distance = 32.0
	low_wall.dof_blur_amount = 0.045
	low_wall.transition_mode = PFCameraShot.TransitionMode.CUT
	list.append(low_wall)

	# 2. Mounted Hood POV (first-person ramming cam)
	var pov := PFCameraShot.new()
	pov.shot_name = "Rover Hood POV"
	pov.mode = PFCameraShot.ShotMode.MOUNTED_POV
	pov.fov = 76.0
	pov.local_offset = Vector3(0.0, 1.55, 0.8)
	pov.look_at_offset = Vector3(0.0, 0.6, -12.0)
	pov.handheld_intensity = 0.18
	pov.shake_multiplier = 1.35
	pov.transition_mode = PFCameraShot.TransitionMode.CUT
	list.append(pov)

	# 3. Hero Orbit (showcase contraption / aftermath)
	var orbit := PFCameraShot.new()
	orbit.shot_name = "Hero Orbit"
	orbit.mode = PFCameraShot.ShotMode.ORBIT_HERO
	orbit.fov = 50.0
	orbit.local_offset = Vector3(0.0, 5.2, 13.5)
	orbit.look_at_offset = Vector3(0.0, 1.4, 0.0)
	orbit.orbit_speed_rad = 0.32
	orbit.handheld_intensity = 0.04
	orbit.dof_enabled = true
	orbit.dof_far_distance = 35.0
	orbit.dof_blur_amount = 0.035
	orbit.transition_mode = PFCameraShot.TransitionMode.BLEND
	orbit.blend_duration_sec = 0.6
	list.append(orbit)

	return list


func get_active_shot() -> PFCameraShot:
	if shots.is_empty():
		return null
	return shots[clampi(active_shot_index, 0, shots.size() - 1)]


func set_shot(index: int, force_cut: bool = false) -> void:
	if shots.is_empty():
		return
	active_shot_index = posmod(index, shots.size())
	var shot := shots[active_shot_index]

	if force_cut or shot.transition_mode == PFCameraShot.TransitionMode.CUT:
		_blend_duration = 0.0
		_blend_elapsed = 1.0
	else:
		_blend_start_pos = _current_pos
		_blend_start_look = _current_look
		_blend_start_fov = _current_fov
		_blend_duration = maxf(shot.blend_duration_sec, 0.05)
		_blend_elapsed = 0.0

	_apply_dof(shot)
	shot_changed.emit(active_shot_index, shot)


func cycle_shot() -> void:
	set_shot(active_shot_index + 1)


func add_shake(trauma_amount: float) -> void:
	_trauma = clampf(_trauma + trauma_amount, 0.0, 1.0)


func set_free_orbit_mode(enabled: bool) -> void:
	# Allows Build Mode to take over smoothly without losing the selected Simulate shot
	_is_free_override = enabled


var _is_free_override: bool = false


func _apply_dof(shot: PFCameraShot) -> void:
	if _cam_attributes == null or shot == null:
		return
	_cam_attributes.dof_blur_far_enabled = shot.dof_enabled
	_cam_attributes.dof_blur_far_distance = shot.dof_far_distance
	_cam_attributes.dof_blur_amount = shot.dof_blur_amount


func _process(delta: float) -> void:
	if camera == null:
		return

	# Use unscaled real-time delta so camera movement & shake stay silky during Slow-Mo
	var unscaled_delta := delta / maxf(Engine.time_scale, 0.05)
	_noise_time += unscaled_delta
	_trauma = maxf(0.0, _trauma - shake_decay_rate * unscaled_delta)

	var desired_pos := _current_pos
	var desired_look := _current_look
	var desired_fov := 65.0
	var handheld := 0.0
	var shake_mult := 1.0

	if _is_free_override:
		var orbit_offset := Vector3(
			cos(free_pitch) * sin(free_yaw),
			-sin(free_pitch),
			cos(free_pitch) * cos(free_yaw)
		) * free_distance
		desired_look = fallback_focus_point
		desired_pos = desired_look + orbit_offset
		desired_fov = 65.0
		_current_pos = desired_pos
		_current_look = desired_look
		_current_fov = desired_fov
	else:
		var shot := get_active_shot()
		if shot == null:
			return
		desired_fov = shot.fov
		handheld = shot.handheld_intensity
		shake_mult = shot.shake_multiplier

		var anchor_pos := fallback_focus_point
		var anchor_basis := Basis.IDENTITY
		if is_instance_valid(subject_node):
			anchor_pos = subject_node.global_position
			anchor_basis = subject_node.global_basis

		match shot.mode:
			PFCameraShot.ShotMode.FREE_ORBIT:
				var off := Vector3(
					cos(free_pitch) * sin(free_yaw),
					-sin(free_pitch),
					cos(free_pitch) * cos(free_yaw)
				) * free_distance
				desired_look = anchor_pos
				desired_pos = anchor_pos + off
			PFCameraShot.ShotMode.FOLLOW_CHASE:
				# Flatten yaw from subject so rolling/flipping doesn't make the camera nauseating
				var flat_fwd := -anchor_basis.z
				flat_fwd.y = 0.0
				if flat_fwd.length_squared() < 0.001:
					flat_fwd = Vector3.FORWARD
				flat_fwd = flat_fwd.normalized()
				var flat_right := flat_fwd.cross(Vector3.UP).normalized()
				desired_pos = anchor_pos + flat_right * shot.local_offset.x + Vector3.UP * shot.local_offset.y - flat_fwd * shot.local_offset.z
				desired_look = anchor_pos + flat_right * shot.look_at_offset.x + Vector3.UP * shot.look_at_offset.y - flat_fwd * shot.look_at_offset.z
			PFCameraShot.ShotMode.STATIC_TRACK:
				desired_pos = shot.fixed_world_position
				desired_look = anchor_pos + shot.look_at_offset
			PFCameraShot.ShotMode.MOUNTED_POV:
				desired_pos = anchor_pos + anchor_basis * shot.local_offset
				desired_look = anchor_pos + anchor_basis * shot.look_at_offset
			PFCameraShot.ShotMode.ORBIT_HERO:
				_orbit_angle += shot.orbit_speed_rad * unscaled_delta
				var radius := maxf(shot.local_offset.z, 3.0)
				desired_pos = anchor_pos + Vector3(sin(_orbit_angle) * radius, shot.local_offset.y, cos(_orbit_angle) * radius)
				desired_look = anchor_pos + shot.look_at_offset

		if _blend_duration > 0.0 and _blend_elapsed < _blend_duration:
			_blend_elapsed = minf(_blend_elapsed + unscaled_delta, _blend_duration)
			var t := _blend_elapsed / _blend_duration
			var smooth_t := t * t * (3.0 - 2.0 * t)
			_current_pos = _blend_start_pos.lerp(desired_pos, smooth_t)
			_current_look = _blend_start_look.lerp(desired_look, smooth_t)
			_current_fov = lerpf(_blend_start_fov, desired_fov, smooth_t)
		elif shot.mode == PFCameraShot.ShotMode.MOUNTED_POV or shot.mode == PFCameraShot.ShotMode.STATIC_TRACK:
			_current_pos = desired_pos
			_current_look = _current_look.lerp(desired_look, clampf(unscaled_delta * shot.look_smooth, 0.0, 1.0))
			_current_fov = lerpf(_current_fov, desired_fov, clampf(unscaled_delta * 8.0, 0.0, 1.0))
		else:
			_current_pos = _current_pos.lerp(desired_pos, clampf(unscaled_delta * shot.follow_smooth, 0.0, 1.0))
			_current_look = _current_look.lerp(desired_look, clampf(unscaled_delta * shot.look_smooth, 0.0, 1.0))
			_current_fov = lerpf(_current_fov, desired_fov, clampf(unscaled_delta * 6.0, 0.0, 1.0))

	# Procedural handheld micro-drift + impact trauma shake (strictly separated)
	var shake_power := _trauma * _trauma * shake_mult
	var handheld_offset := Vector3(
		sin(_noise_time * 1.7) * 0.14,
		cos(_noise_time * 1.3) * 0.10,
		sin(_noise_time * 1.1) * 0.08
	) * handheld
	var shake_offset := Vector3(
		sin(_noise_time * 23.0) * max_shake_offset,
		cos(_noise_time * 29.0) * max_shake_offset,
		0.0
	) * shake_power

	var final_pos := _current_pos + handheld_offset + shake_offset
	if final_pos.distance_squared_to(_current_look) < 0.01:
		final_pos += Vector3(0.0, 0.5, 1.0)

	camera.global_position = final_pos
	var look_dir := (_current_look - final_pos).normalized()
	var up_vec := Vector3.FORWARD if absf(look_dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
	camera.look_at(_current_look, up_vec)
	if shake_power > 0.001:
		var roll_rad := deg_to_rad(sin(_noise_time * 31.0) * max_shake_roll_deg * shake_power)
		camera.rotate_object_local(Vector3.BACK, roll_rad)
	camera.fov = _current_fov
