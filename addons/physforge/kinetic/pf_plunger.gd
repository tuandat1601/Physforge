@tool
class_name PFPlunger
extends AnimatableBody3D

## Spring-loaded pinball ball launcher.
## Combines smooth kinematic pullback visuals with a deterministic Area3D launch zone
## so heavy steel balls launch reliably at exact velocity scaled by pull charge.

signal plunger_launched(charge_ratio: float, launch_speed: float)

@export_group("Geometry & Motion")
var _head_size: Vector3 = Vector3(0.46, 0.42, 0.26)
@export var head_size: Vector3 = Vector3(0.46, 0.42, 0.26):
	get:
		return _head_size
	set(value):
		_head_size = value
		_schedule_rebuild()

@export_range(0.4, 2.5, 0.05) var max_pull_distance: float = 1.15
@export_range(0.5, 6.0, 0.1) var pull_speed: float = 1.35
@export_range(10.0, 60.0, 1.0) var release_speed: float = 28.0

var _head_color: Color = Color(0.90, 0.24, 0.18)
@export var head_color: Color = Color(0.90, 0.24, 0.18):
	get:
		return _head_color
	set(value):
		_head_color = value
		_schedule_rebuild()

@export_group("Launch Impulse Tuning")
@export_range(4.0, 40.0, 0.5) var min_launch_speed: float = 14.0
@export_range(12.0, 65.0, 0.5) var max_launch_speed: float = 38.0
@export_range(0.4, 3.0, 0.05) var launch_zone_length: float = 1.65

@export_group("Input (Optional — Can Also Control via set_pulling())")
@export var input_action: String = ""
@export var fallback_keycode: Key = KEY_SPACE

var _rebuild_queued: bool = false
var _rest_local_pos: Vector3 = Vector3.ZERO
var _pull_offset: float = 0.0
var _use_override: bool = false
var _pulling_override: bool = false
var _was_pulling: bool = false
var _rod_mesh: MeshInstance3D = null
var _launch_zone: Area3D = null
var _head_collider: CollisionShape3D = null
var _head_mat: StandardMaterial3D = null
var _post_launch_grace: float = 0.0


func _ready() -> void:
	add_to_group("pf_plungers")
	sync_to_physics = true
	_rest_local_pos = position
	_build_geometry()


func _schedule_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_flush_rebuild")


func _flush_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		_build_geometry()


func _build_geometry() -> void:
	for child_name in ["_PFPlungerCollider", "_PFPlungerHead", "_PFPlungerRod", "_PFLaunchZone"]:
		var old := get_node_or_null(child_name)
		if old != null:
			old.queue_free()

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = 0.10
	phys_mat.friction = 0.08
	physics_material_override = phys_mat

	_head_collider = CollisionShape3D.new()
	_head_collider.name = "_PFPlungerCollider"
	var box := BoxShape3D.new()
	box.size = _head_size
	_head_collider.shape = box
	add_child(_head_collider)

	var head := MeshInstance3D.new()
	head.name = "_PFPlungerHead"
	var hm := BoxMesh.new()
	hm.size = _head_size
	_head_mat = StandardMaterial3D.new()
	_head_mat.albedo_color = _head_color
	_head_mat.roughness = 0.28
	_head_mat.metallic = 0.25
	_head_mat.emission_enabled = true
	_head_mat.emission = Color(1.0, 0.55, 0.12)
	_head_mat.emission_energy_multiplier = 0.0
	hm.material = _head_mat
	head.mesh = hm
	add_child(head)

	_rod_mesh = MeshInstance3D.new()
	_rod_mesh.name = "_PFPlungerRod"
	var rm := CylinderMesh.new()
	rm.top_radius = 0.065
	rm.bottom_radius = 0.065
	rm.height = 1.4
	var rmat := StandardMaterial3D.new()
	rmat.albedo_color = Color(0.78, 0.82, 0.88)
	rmat.metallic = 0.85
	rmat.roughness = 0.20
	rm.material = rmat
	_rod_mesh.mesh = rm
	_rod_mesh.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	_rod_mesh.position = Vector3(0.0, 0.0, 0.78)
	add_child(_rod_mesh)

	_launch_zone = Area3D.new()
	_launch_zone.name = "_PFLaunchZone"
	_launch_zone.monitoring = not Engine.is_editor_hint()
	_launch_zone.monitorable = false
	var zone_col := CollisionShape3D.new()
	var zone_box := BoxShape3D.new()
	zone_box.size = Vector3(_head_size.x * 1.35, _head_size.y * 1.6, launch_zone_length)
	zone_col.shape = zone_box
	zone_col.position = Vector3(0.0, 0.0, -(_head_size.z * 0.5 + launch_zone_length * 0.45))
	_launch_zone.add_child(zone_col)
	add_child(_launch_zone)


func set_pulling(active: bool) -> void:
	_use_override = true
	_pulling_override = active


func clear_pulling_override() -> void:
	_use_override = false


func get_charge_ratio() -> float:
	return clampf(_pull_offset / maxf(max_pull_distance, 0.01), 0.0, 1.0)


func _read_pulling_input() -> bool:
	if _use_override:
		return _pulling_override
	if not input_action.is_empty() and InputMap.has_action(input_action):
		if Input.is_action_pressed(input_action):
			return true
	if fallback_keycode != KEY_NONE:
		return Input.is_physical_key_pressed(fallback_keycode)
	return false


func _physics_process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if _post_launch_grace > 0.0:
		_post_launch_grace = maxf(0.0, _post_launch_grace - delta)
		if _post_launch_grace <= 0.0 and _head_collider != null:
			_head_collider.disabled = false

	var pulling := _read_pulling_input()
	var charge := get_charge_ratio()

	if _was_pulling and not pulling and charge > 0.05:
		var speed := lerpf(min_launch_speed, max_launch_speed, charge)
		if _head_collider != null:
			_head_collider.disabled = true
			_post_launch_grace = 0.18
		_fire_bodies_in_zone(speed)
		plunger_launched.emit(charge, speed)
	_was_pulling = pulling

	if pulling:
		_pull_offset = minf(max_pull_distance, _pull_offset + pull_speed * delta)
	else:
		_pull_offset = maxf(0.0, _pull_offset - release_speed * delta)

	position = _rest_local_pos + basis.z * _pull_offset

	if _head_mat != null:
		_head_mat.emission_energy_multiplier = get_charge_ratio() * 1.4


func _fire_bodies_in_zone(launch_speed: float) -> void:
	if _launch_zone == null:
		return
	var launch_dir := (-global_basis.z).normalized()
	for body in _launch_zone.get_overlapping_bodies():
		if body is RigidBody3D:
			var rb := body as RigidBody3D
			if rb.freeze:
				continue
			rb.sleeping = false
			var cur_along := rb.linear_velocity.dot(launch_dir)
			var delta_v := maxf(0.0, launch_speed - cur_along)
			rb.apply_central_impulse(launch_dir * (delta_v * rb.mass))
