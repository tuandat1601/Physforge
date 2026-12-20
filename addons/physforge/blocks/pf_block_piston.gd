class_name PFBlockPiston
extends PFContraptionBlock

## Hydraulic piston actuator. Extends a heavy ram head along local -Z while holding
## `pf_piston` (G) and retracts when released. Uses a Generic6DOFJoint3D linear motor.

@export var stroke_length: float = 1.65
@export var extend_speed: float = 6.5
@export var piston_force: float = 140.0
@export var ram_mass: float = 2.6

var _preview_ram: Node3D = null
var _ram_body: RigidBody3D = null
var _slider_joint: Generic6DOFJoint3D = null


func _build_procedural_visual(parent: Node3D) -> void:
	# Hydraulic housing cylinder
	var housing := MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3(0.76, 0.76, 0.86)
	housing.mesh = box
	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = Color(0.28, 0.52, 0.68)
	_base_material.metallic = 0.5
	_base_material.roughness = 0.42
	housing.material_override = _base_material
	parent.add_child(housing)
	_primary_mesh = housing

	_preview_ram = _create_ram_visual()
	_preview_ram.position = Vector3(0.0, 0.0, -0.58)
	parent.add_child(_preview_ram)


func _build_collider() -> void:
	var col := CollisionShape3D.new()
	col.name = "HousingCollider"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.74, 0.74, 0.82)
	col.shape = shape
	add_child(col)


func _create_ram_visual() -> Node3D:
	var root := Node3D.new()
	var rod := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.16
	cyl.bottom_radius = 0.16
	cyl.height = 0.65
	rod.mesh = cyl
	rod.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	rod.position = Vector3(0.0, 0.0, 0.25)
	var steel_mat := StandardMaterial3D.new()
	steel_mat.albedo_color = Color(0.78, 0.80, 0.84)
	steel_mat.metallic = 0.82
	steel_mat.roughness = 0.25
	rod.material_override = steel_mat
	root.add_child(rod)

	var head := MeshInstance3D.new()
	var pad := BoxMesh.new()
	pad.size = Vector3(0.86, 0.86, 0.26)
	head.mesh = pad
	var pad_mat := StandardMaterial3D.new()
	pad_mat.albedo_color = Color(0.92, 0.62, 0.14)
	pad_mat.metallic = 0.35
	pad_mat.roughness = 0.48
	head.material_override = pad_mat
	root.add_child(head)
	return root


func on_simulation_start() -> void:
	_cleanup_ram()
	if _preview_ram != null:
		_preview_ram.visible = false

	_ram_body = RigidBody3D.new()
	_ram_body.name = "%s_RamHead" % name
	_ram_body.mass = ram_mass
	_ram_body.can_sleep = false
	_ram_body.continuous_cd = true

	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.82, 0.82, 0.26)
	col.shape = shape
	_ram_body.add_child(col)
	_ram_body.add_child(_create_ram_visual())

	get_parent().add_child(_ram_body)
	_ram_body.global_transform = global_transform.translated_local(Vector3(0.0, 0.0, -0.58))

	_slider_joint = Generic6DOFJoint3D.new()
	_slider_joint.name = "%s_PistonJoint" % name
	_slider_joint.exclude_nodes_from_collision = true

	# Lock X & Y translation and all 3 angular axes; allow Z sliding [-stroke_length, 0]
	_slider_joint.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	_slider_joint.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	_slider_joint.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	_slider_joint.set_param_x(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	_slider_joint.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, 0.0)
	_slider_joint.set_param_y(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	_slider_joint.set_flag_x(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	_slider_joint.set_flag_y(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	_slider_joint.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_ANGULAR_LIMIT, true)
	_slider_joint.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	_slider_joint.set_param_x(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	_slider_joint.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	_slider_joint.set_param_y(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)
	_slider_joint.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_LOWER_LIMIT, 0.0)
	_slider_joint.set_param_z(Generic6DOFJoint3D.PARAM_ANGULAR_UPPER_LIMIT, 0.0)

	_slider_joint.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_LIMIT, true)
	_slider_joint.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_LOWER_LIMIT, -stroke_length)
	_slider_joint.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_UPPER_LIMIT, 0.0)
	_slider_joint.set_flag_z(Generic6DOFJoint3D.FLAG_ENABLE_LINEAR_MOTOR, true)
	_slider_joint.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_MOTOR_FORCE_LIMIT, piston_force)
	_slider_joint.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_MOTOR_TARGET_VELOCITY, 0.0)

	get_parent().add_child(_slider_joint)
	_slider_joint.global_transform = _ram_body.global_transform
	_slider_joint.node_a = _slider_joint.get_path_to(self)
	_slider_joint.node_b = _slider_joint.get_path_to(_ram_body)


func on_simulation_stop() -> void:
	_cleanup_ram()
	if _preview_ram != null:
		_preview_ram.visible = true


func on_simulation_physics(_delta: float) -> void:
	if not is_instance_valid(_slider_joint):
		return
	var active := get_control_bus().is_piston_active()
	var target_vel := -extend_speed if active else extend_speed
	_slider_joint.set_param_z(Generic6DOFJoint3D.PARAM_LINEAR_MOTOR_TARGET_VELOCITY, target_vel)


func _cleanup_ram() -> void:
	if is_instance_valid(_slider_joint):
		_slider_joint.queue_free()
	_slider_joint = null
	if is_instance_valid(_ram_body):
		_ram_body.queue_free()
	_ram_body = null


func _exit_tree() -> void:
	_cleanup_ram()
