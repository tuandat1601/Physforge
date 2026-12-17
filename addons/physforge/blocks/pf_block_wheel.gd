class_name PFBlockWheel
extends PFContraptionBlock

## Motorized wheel block with tank-steering support (W/S drive, A/D steer).
## In Build Mode, shows a static preview of mount + tire.
## In Simulate Mode, spawns a separate high-friction RigidBody3D tire driven by a HingeJoint3D.

@export var max_angular_speed: float = 20.0
@export var motor_torque: float = 95.0
@export var wheel_radius: float = 0.62
@export var wheel_width: float = 0.38
@export var wheel_mass: float = 2.8

var _preview_tire: MeshInstance3D = null
var _tire_body: RigidBody3D = null
var _hinge: HingeJoint3D = null
var _spin_sign: float = -1.0
var _side_sign: float = 1.0


func _build_procedural_visual(parent: Node3D) -> void:
	# Compact mount hub (stays attached to chassis)
	var mount := MeshInstance3D.new()
	mount.name = "WheelMount"
	var mount_box := BoxMesh.new()
	mount_box.size = Vector3(0.45, 0.45, 0.45)
	mount.mesh = mount_box

	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = Color(0.38, 0.42, 0.48)
	_base_material.metallic = 0.55
	_base_material.roughness = 0.45
	mount.material_override = _base_material
	parent.add_child(mount)
	_primary_mesh = mount

	# Preview tire (hidden during simulation because the real physics tire takes over)
	_preview_tire = _create_tire_mesh()
	_preview_tire.position = Vector3(0.18, 0.0, 0.0)
	parent.add_child(_preview_tire)


func _build_collider() -> void:
	# Mount body collider is small so it never drags on the ground; the tire carries the vehicle
	var col := CollisionShape3D.new()
	col.name = "MountCollider"
	var shape := BoxShape3D.new()
	shape.size = Vector3(0.42, 0.42, 0.42)
	col.shape = shape
	add_child(col)


func _create_tire_mesh() -> MeshInstance3D:
	var tire_mesh := MeshInstance3D.new()
	tire_mesh.name = "TireMesh"
	var cyl := CylinderMesh.new()
	cyl.top_radius = wheel_radius
	cyl.bottom_radius = wheel_radius
	cyl.height = wheel_width
	cyl.radial_segments = 18
	tire_mesh.mesh = cyl
	# Align cylinder axis (local Y) with block local X axle
	tire_mesh.rotation_degrees = Vector3(0.0, 0.0, 90.0)

	var tire_mat := StandardMaterial3D.new()
	tire_mat.albedo_color = Color(0.14, 0.15, 0.18)
	tire_mat.roughness = 0.9
	tire_mesh.material_override = tire_mat

	# Visual spoke bar so wheel rotation is easy to see
	var spoke := MeshInstance3D.new()
	var spoke_box := BoxMesh.new()
	spoke_box.size = Vector3(wheel_radius * 1.55, wheel_width + 0.03, 0.14)
	spoke.mesh = spoke_box
	var spoke_mat := StandardMaterial3D.new()
	spoke_mat.albedo_color = Color(0.85, 0.65, 0.22)
	spoke_mat.metallic = 0.4
	spoke.material_override = spoke_mat
	tire_mesh.add_child(spoke)

	return tire_mesh


func on_simulation_start() -> void:
	_cleanup_tire()
	if _preview_tire != null:
		_preview_tire.visible = false

	# Determine wheel side & axle orientation relative to assembly.
	# In Godot/Jolt HingeJoint3D, positive motor velocity drives node_b forward (-Z)
	# when hinge local Z aligns with assembly +X.
	_side_sign = -1.0 if grid_pos.x < 0 else 1.0
	var axle_dot := global_basis.x.dot(Vector3.RIGHT)
	if assembly != null:
		axle_dot = global_basis.x.dot(assembly.global_basis.x)
	_spin_sign = 1.0 if axle_dot >= 0.0 else -1.0

	# Spawn dynamic wheel tire RigidBody3D in the same parent container as blocks
	_tire_body = RigidBody3D.new()
	_tire_body.name = "%s_Tire" % name
	_tire_body.mass = wheel_mass
	_tire_body.can_sleep = false
	_tire_body.continuous_cd = true

	var tire_phys := PhysicsMaterial.new()
	tire_phys.friction = 1.65
	tire_phys.bounce = 0.05
	_tire_body.physics_material_override = tire_phys

	var tire_col := CollisionShape3D.new()
	var cyl_shape := CylinderShape3D.new()
	cyl_shape.radius = wheel_radius
	cyl_shape.height = wheel_width
	tire_col.shape = cyl_shape
	tire_col.rotation_degrees = Vector3(0.0, 0.0, 90.0)
	_tire_body.add_child(tire_col)
	_tire_body.add_child(_create_tire_mesh())

	get_parent().add_child(_tire_body)
	_tire_body.global_transform = global_transform.translated_local(Vector3(0.18, 0.0, 0.0))

	# Connect mount <-> tire via HingeJoint3D (Hinge rotates around its local Z, so rotate 90° Y to match axle X)
	_hinge = HingeJoint3D.new()
	_hinge.name = "%s_AxleHinge" % name
	_hinge.exclude_nodes_from_collision = true
	_hinge.set_flag(HingeJoint3D.FLAG_USE_LIMIT, false)
	_hinge.set_flag(HingeJoint3D.FLAG_ENABLE_MOTOR, true)
	_hinge.set_param(HingeJoint3D.PARAM_MOTOR_MAX_IMPULSE, motor_torque)
	_hinge.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, 0.0)

	get_parent().add_child(_hinge)
	_hinge.global_transform = _tire_body.global_transform
	_hinge.rotate_object_local(Vector3.UP, PI * 0.5)
	_hinge.node_a = _hinge.get_path_to(self)
	_hinge.node_b = _hinge.get_path_to(_tire_body)


func on_simulation_stop() -> void:
	_cleanup_tire()
	if _preview_tire != null:
		_preview_tire.visible = true


func on_simulation_physics(_delta: float) -> void:
	if not is_instance_valid(_hinge) or not is_instance_valid(_tire_body):
		return

	var drive := Input.get_axis("pf_backward", "pf_forward")
	var steer := Input.get_axis("pf_left", "pf_right")

	# Tank steering:
	# - W (drive=+1): both sides forward (-Z)
	# - S (drive=-1): both sides reverse (+Z)
	# - D (steer=+1): left wheel forward, right wheel reverse -> turn right
	# - A (steer=-1): left wheel reverse, right wheel forward -> turn left
	var throttle := clampf(drive + steer * (-_side_sign) * 0.9, -1.0, 1.0)
	var target_vel := throttle * max_angular_speed * _spin_sign
	_hinge.set_param(HingeJoint3D.PARAM_MOTOR_TARGET_VELOCITY, target_vel)


func _cleanup_tire() -> void:
	if is_instance_valid(_hinge):
		_hinge.queue_free()
	_hinge = null
	if is_instance_valid(_tire_body):
		_tire_body.queue_free()
	_tire_body = null


func _exit_tree() -> void:
	_cleanup_tire()
