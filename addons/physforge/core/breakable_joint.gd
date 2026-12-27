class_name PFBreakableJoint
extends Generic6DOFJoint3D

## Structural joint connecting two RigidBody3D blocks that breaks under excess strain or blast stress.
## Works consistently on both Jolt Physics and GodotPhysics3D by monitoring anchor separation,
## relative twist angle, and impact impulses.

signal joint_broken(joint: PFBreakableJoint, break_position: Vector3)

@export var break_distance: float = 0.16
@export var break_angle_rad: float = 0.30
@export var break_impulse: float = 22.0
@export var grace_period_sec: float = 0.25

var body_a_ref: RigidBody3D = null
var body_b_ref: RigidBody3D = null

var _local_anchor_a: Vector3 = Vector3.ZERO
var _local_anchor_b: Vector3 = Vector3.ZERO
var _initial_rel_quat: Quaternion = Quaternion.IDENTITY
var _accumulated_blast_stress: float = 0.0
var _elapsed: float = 0.0
var _is_broken: bool = false
var _was_strained: bool = false


func _ready() -> void:
	add_to_group("pf_breakable_joints")


func connect_bodies(a: RigidBody3D, b: RigidBody3D, world_anchor: Vector3) -> void:
	body_a_ref = a
	body_b_ref = b
	global_position = world_anchor

	# Lock all 6 degrees of freedom for a rigid structural weld
	configure_rigid()

	exclude_nodes_from_collision = true
	node_a = get_path_to(a)
	node_b = get_path_to(b)

	_local_anchor_a = a.to_local(world_anchor)
	_local_anchor_b = b.to_local(world_anchor)
	var rel_basis := a.global_basis.inverse() * b.global_basis
	_initial_rel_quat = rel_basis.get_rotation_quaternion().normalized()
	_elapsed = 0.0
	_accumulated_blast_stress = 0.0
	_is_broken = false


func configure_rigid() -> void:
	set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)

	set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)


func _physics_process(delta: float) -> void:
	if _is_broken:
		return

	if not is_instance_valid(body_a_ref) or not is_instance_valid(body_b_ref):
		queue_free()
		return

	if body_a_ref.freeze or body_b_ref.freeze:
		return

	if body_a_ref.sleeping and body_b_ref.sleeping:
		return

	# Skip expensive math while both connected bodies are asleep and unstressed
	if body_a_ref.sleeping and body_b_ref.sleeping and _accumulated_blast_stress <= 0.0:
		if _was_strained:
			_clear_strain_visuals()
		return

	_elapsed += delta
	if _elapsed < grace_period_sec:
		return

	var anchor_a_world := body_a_ref.to_global(_local_anchor_a)
	var anchor_b_world := body_b_ref.to_global(_local_anchor_b)
	var pos_error := anchor_a_world.distance_to(anchor_b_world)

	var current_rel_quat := (body_a_ref.global_basis.inverse() * body_b_ref.global_basis).get_rotation_quaternion().normalized()
	var rot_error := _initial_rel_quat.angle_to(current_rel_quat)

	var rel_vel := (body_a_ref.linear_velocity - body_b_ref.linear_velocity).length()

	var pos_ratio := pos_error / maxf(break_distance, 0.01)
	var rot_ratio := rot_error / maxf(break_angle_rad, 0.01)
	var vel_ratio := rel_vel / maxf(break_impulse, 1.0)
	var stress_ratio := maxf(maxf(pos_ratio, rot_ratio), vel_ratio) + _accumulated_blast_stress

	# Decay temporary blast stress slightly if it didn't break immediately
	_accumulated_blast_stress = maxf(0.0, _accumulated_blast_stress - delta * 2.5)

	# Visual feedback on PFContraptionBlock if strained (and cleanly reset when strain subsides)
	if stress_ratio > 0.35:
		_was_strained = true
		if body_a_ref is PFContraptionBlock:
			(body_a_ref as PFContraptionBlock).set_stress_visual(stress_ratio)
		if body_b_ref is PFContraptionBlock:
			(body_b_ref as PFContraptionBlock).set_stress_visual(stress_ratio)
	elif _was_strained:
		_clear_strain_visuals()

	if stress_ratio >= 1.0:
		break_joint()


func _clear_strain_visuals() -> void:
	_was_strained = false
	if is_instance_valid(body_a_ref) and body_a_ref is PFContraptionBlock:
		(body_a_ref as PFContraptionBlock).set_stress_visual(0.0)
	if is_instance_valid(body_b_ref) and body_b_ref is PFContraptionBlock:
		(body_b_ref as PFContraptionBlock).set_stress_visual(0.0)


func get_current_world_anchor() -> Vector3:
	if is_instance_valid(body_a_ref):
		return body_a_ref.to_global(_local_anchor_a)
	return global_position


func apply_blast_stress(amount: float) -> void:
	_accumulated_blast_stress += amount
	if _accumulated_blast_stress >= 1.0 and not _is_broken:
		break_joint()


func break_joint() -> void:
	if _is_broken:
		return
	_is_broken = true

	var break_pos := global_position
	if is_instance_valid(body_a_ref):
		break_pos = body_a_ref.to_global(_local_anchor_a)
		if body_a_ref is PFContraptionBlock:
			(body_a_ref as PFContraptionBlock).set_stress_visual(0.0)
	if is_instance_valid(body_b_ref) and body_b_ref is PFContraptionBlock:
		(body_b_ref as PFContraptionBlock).set_stress_visual(0.0)

	joint_broken.emit(self, break_pos)
	queue_free()
