class_name PFBlockHinge
extends PFContraptionBlock

## Motorized servo hinge arm (catapult / flipper / smashing arm).
## Press J / K (`pf_hinge_pos` / `pf_hinge_neg`) to swing the heavy lever arm up and down.

@export var arm_length: float = 2.4
@export var arm_mass: float = 3.2
@export var swing_speed_rad: float = 8.5
@export var motor_torque: float = 150.0

var _preview_arm: Node3D = null
var _arm_body: RigidBody3D = null
var _servo_hinge: HingeJoint3D = null


func _build_procedural_visual(parent: Node3D) -> void:
	var base := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.74, 0.62, 0.74)
	base.mesh = box
	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = Color(0.45, 0.36, 0.62)
	_base_material.metallic = 0.45
	_base_material.roughness = 0.45
	base.material_override = _base_material
	parent.add_child(base)
	_primary_mesh = base

	_preview_arm = _create_arm_visual()
	_preview_arm.position = Vector3(0.0, 0.35, -arm_length * 0.5)
	parent.add_child(_preview_arm)


func _build_collider() -> void:
	var col := CollisionShape3D.new()
	col.name = "HingeBaseCollider"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.70, 0.58, 0.70)
	col.shape = shape
	add_child(col)


func _create_arm_visual() -> Node3D:
	var root := Node3D.new()
	var beam := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.32, 0.24, arm_length)
	beam.mesh = box
	var wood_mat := StandardMaterial3D.new()
	wood_mat.albedo_color = Color(0.72, 0.52, 0.26)
	wood_mat.roughness = 0.75
	beam.material_override = wood_mat
	root.add_child(beam)

	# Heavy striker head at the tip (-Z end)
	var tip := MeshInstance3D.new()
	var tip_box := BoxMesh.new()
	tip_box.size = Vector3(0.72, 0.48, 0.48)
	tip.mesh = tip_box
	tip.position = Vector3(0.0, 0.0, -arm_length * 0.5)
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.28, 0.30, 0.35)
	iron_mat.metallic = 0.7
	iron_mat.roughness = 0.38
	tip.material_override = iron_mat
	root.add_child(tip)
	return root


func on_simulation_start() -> void:
	_cleanup_arm()
	if _preview_arm != null:
		_preview_arm.visible = false

	_arm_body = RigidBody3D.new()
	_arm_body.name = "%s_ServoArm" % name
	_arm_body.mass = arm_mass
	_arm_body.can_sleep = false
	_arm_body.continuous_cd = true

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.42, 0.32, arm_length)
	col.shape = shape
	_arm_body.add_child(col)
	_arm_body.add_child(_create_arm_visual())

	get_parent().add_child(_arm_body)
	_arm_body.global_transform = global_transform.translated_local(Vector3(0.0, 0.35, -arm_length * 0.5))

	# Hinge axis aligned with local +X (rotate hinge +90° around Y)
	_servo_hinge = HingeJoint3D.new()
	_servo_hinge.name = "%s_ServoHinge" % name
	_servo_hinge.exclude_nodes_from_collision = true
	_servo_hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, true)
	_servo_hinge.set_param(HingeJoint3D.PARAM_LIMIT_LOWER, deg_to_rad(-75.0))
	_servo_hinge.set_param(HingeJoint3D.PARAM_LIMIT_UPPER, deg_to_rad(115.0))
	_servo_hinge.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, true)
	_servo_hinge.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, motor_torque)
	_servo_hinge.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, 0.0)

	get_parent().add_child(_servo_hinge)
	_servo_hinge.global_transform = global_transform.translated_local(Vector3(0.0, 0.35, 0.0))
	_servo_hinge.rotate_object_local(Vector3.UP, PI * 0.5)
	_servo_hinge.node_a = _servo_hinge.get_path_to(self)
	_servo_hinge.node_b = _servo_hinge.get_path_to(_arm_body)


func on_simulation_stop() -> void:
	_cleanup_arm()
	if _preview_arm != null:
		_preview_arm.visible = true


func on_simulation_physics(_delta: float) -> void:
	if not is_instance_valid(_servo_hinge):
		return
	var axis := get_control_bus().get_hinge_axis()
	_servo_hinge.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, axis * swing_speed_rad)


func _cleanup_arm() -> void:
	if is_instance_valid(_servo_hinge):
		_servo_hinge.queue_free()
	_servo_hinge = null
	if is_instance_valid(_arm_body):
		_arm_body.queue_free()
	_arm_body = null


func _exit_tree() -> void:
	_cleanup_arm()
