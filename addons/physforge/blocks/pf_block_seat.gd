class_name PFBlockSeat
extends PFContraptionBlock

## Driver Seat block with real Godot 4.4+ Ragdoll support (PhysicalBoneSimulator3D / PhysicalBone3D)
## and a lightweight procedural Crash-Test Dummy fallback when no .glb driver_scene is assigned.
## Ejects the driver into full physics ragdoll on high-G impact or manual eject_driver() call.

signal driver_ejected(world_pos: Vector3)

@export_group("Driver & Ragdoll")
## Optional rigged character scene (.glb / .tscn with Skeleton3D + PhysicalBoneSimulator3D).
@export var driver_scene: PackedScene = null
@export var driver_local_offset: Vector3 = Vector3(0.0, 0.25, 0.0)
## Sudden velocity change (m/s in one physics tick) that ejects the driver.
@export_range(4.0, 40.0, 0.5) var eject_delta_v: float = 12.5
@export var eject_upward_boost: float = 4.5
@export var eject_grace_period_sec: float = 0.6

var is_ejected: bool = false

var _driver_mount: Node3D = null
var _seated_driver: Node3D = null
var _ejected_ragdoll: Node3D = null
var _prev_velocity: Vector3 = Vector3.ZERO
var _sim_elapsed: float = 0.0


func _build_geometry() -> void:
	super._build_geometry()
	_driver_mount = Node3D.new()
	_driver_mount.name = "DriverMount"
	_driver_mount.position = driver_local_offset
	if _visual_root != null:
		_visual_root.add_child(_driver_mount)
	else:
		add_child(_driver_mount)
	_spawn_seated_driver()


func _build_procedural_visual(parent: Node3D) -> void:
	# Seat base cushion
	var base_mesh := MeshInstance3D.new()
	base_mesh.name = "SeatBase"
	var base_box := BoxMesh.new()
	base_box.size = Vector3(0.84, 0.26, 0.86)
	base_mesh.mesh = base_box
	base_mesh.position = Vector3(0.0, -0.34, 0.0)

	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = definition.color if definition != null else Color(0.18, 0.20, 0.24)
	_base_material.roughness = 0.7
	base_mesh.material_override = _base_material
	parent.add_child(base_mesh)
	_primary_mesh = base_mesh

	# Seat backrest (+Z side so driver faces -Z forward)
	var back_mesh := MeshInstance3D.new()
	back_mesh.name = "SeatBack"
	var back_box := BoxMesh.new()
	back_box.size = Vector3(0.80, 0.85, 0.20)
	back_mesh.mesh = back_box
	back_mesh.position = Vector3(0.0, 0.14, 0.34)
	back_mesh.rotation_degrees = Vector3(-10.0, 0.0, 0.0)
	back_mesh.material_override = _base_material
	parent.add_child(back_mesh)

	# Steering column & wheel (-Z front)
	var wheel_mesh := MeshInstance3D.new()
	wheel_mesh.name = "SteeringWheel"
	var torus := CylinderMesh.new()
	torus.top_radius = 0.24
	torus.bottom_radius = 0.24
	torus.height = 0.06
	wheel_mesh.mesh = torus
	wheel_mesh.position = Vector3(0.0, 0.24, -0.34)
	wheel_mesh.rotation_degrees = Vector3(55.0, 0.0, 0.0)
	var trim_mat := StandardMaterial3D.new()
	trim_mat.albedo_color = Color(0.12, 0.12, 0.14)
	trim_mat.roughness = 0.5
	wheel_mesh.material_override = trim_mat
	parent.add_child(wheel_mesh)


func _spawn_seated_driver() -> void:
	_clear_ejected_ragdoll()
	if is_instance_valid(_seated_driver):
		_seated_driver.queue_free()
		_seated_driver = null
	if _driver_mount == null:
		return

	is_ejected = false
	if driver_scene != null:
		var inst := driver_scene.instantiate()
		if inst is Node3D:
			_seated_driver = inst as Node3D
			_driver_mount.add_child(_seated_driver)
			_set_physical_skeleton_active(_seated_driver, false, Vector3.ZERO)
			return
		inst.queue_free()

	# Procedural Crash-Test Dummy fallback (zero binary assets)
	_seated_driver = _create_procedural_dummy_visual()
	_driver_mount.add_child(_seated_driver)


func on_simulation_start() -> void:
	_prev_velocity = Vector3.ZERO
	_sim_elapsed = 0.0
	if is_ejected or not is_instance_valid(_seated_driver):
		_spawn_seated_driver()


func on_simulation_stop() -> void:
	_prev_velocity = Vector3.ZERO
	_sim_elapsed = 0.0
	_spawn_seated_driver()


func on_simulation_physics(delta: float) -> void:
	_sim_elapsed += delta
	if is_ejected:
		return

	var dv := (linear_velocity - _prev_velocity).length()
	_prev_velocity = linear_velocity

	if _sim_elapsed >= eject_grace_period_sec and dv >= eject_delta_v:
		var launch_vel := _prev_velocity + global_basis.y * eject_upward_boost - global_basis.z * 2.5
		eject_driver(launch_vel)


func eject_driver(launch_velocity: Vector3 = Vector3.ZERO) -> void:
	if is_ejected:
		return
	is_ejected = true

	var host := _get_ragdoll_host()
	var spawn_xform := _driver_mount.global_transform if is_instance_valid(_driver_mount) else global_transform
	var final_vel := launch_velocity
	if final_vel.is_zero_approx():
		final_vel = linear_velocity + Vector3.UP * eject_upward_boost

	if driver_scene != null and is_instance_valid(_seated_driver) and host != null:
		# Detach rigged .glb character from seat and activate Godot PhysicalBoneSimulator3D
		var xform := _seated_driver.global_transform
		_seated_driver.get_parent().remove_child(_seated_driver)
		host.add_child(_seated_driver)
		_seated_driver.global_transform = xform
		_ejected_ragdoll = _seated_driver
		_seated_driver = null
		_set_physical_skeleton_active(_ejected_ragdoll, true, final_vel)
	else:
		# Hide static dummy and spawn articulated multi-body procedural ragdoll
		if is_instance_valid(_seated_driver):
			_seated_driver.visible = false
		if host != null:
			_ejected_ragdoll = _spawn_procedural_ragdoll(host, spawn_xform, final_vel)

	driver_ejected.emit(spawn_xform.origin)
	if is_inside_tree():
		get_tree().call_group("pf_directors", "notify_impact", spawn_xform.origin, 0.55, false)


func _set_physical_skeleton_active(root: Node, active: bool, initial_velocity: Vector3) -> void:
	var stack: Array[Node] = [root]
	while not stack.is_empty():
		var cur: Node = stack.pop_back()
		if cur is PhysicalBoneSimulator3D:
			var sim := cur as PhysicalBoneSimulator3D
			sim.active = active
			if active:
				sim.physical_bones_start_simulation()
			else:
				sim.physical_bones_stop_simulation()
		elif cur is Skeleton3D:
			var skel := cur as Skeleton3D
			if not active and skel.has_method("physical_bones_stop_simulation"):
				skel.physical_bones_stop_simulation()
		elif cur is PhysicalBone3D and active:
			var pb := cur as PhysicalBone3D
			pb.linear_velocity = initial_velocity
			pb.angular_velocity = Vector3(randf_range(-4.0, 4.0), randf_range(-3.0, 3.0), randf_range(-4.0, 4.0))

		for child in cur.get_children():
			stack.append(child)


func _create_procedural_dummy_visual() -> Node3D:
	var root := Node3D.new()
	root.name = "ProceduralDummy"

	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = Color(0.95, 0.72, 0.14)
	suit_mat.roughness = 0.55

	var helmet_mat := StandardMaterial3D.new()
	helmet_mat.albedo_color = Color(0.92, 0.94, 0.98)
	helmet_mat.roughness = 0.25
	helmet_mat.metallic = 0.15

	var visor_mat := StandardMaterial3D.new()
	visor_mat.albedo_color = Color(0.08, 0.12, 0.18)
	visor_mat.roughness = 0.1
	visor_mat.metallic = 0.6

	var torso := MeshInstance3D.new()
	var torso_mesh := CapsuleMesh.new()
	torso_mesh.radius = 0.20
	torso_mesh.height = 0.54
	torso.mesh = torso_mesh
	torso.position = Vector3(0.0, 0.08, 0.06)
	torso.material_override = suit_mat
	root.add_child(torso)

	var head := MeshInstance3D.new()
	var head_mesh := SphereMesh.new()
	head_mesh.radius = 0.18
	head_mesh.height = 0.36
	head.mesh = head_mesh
	head.position = Vector3(0.0, 0.48, 0.04)
	head.material_override = helmet_mat
	root.add_child(head)

	var visor := MeshInstance3D.new()
	var visor_box := BoxMesh.new()
	visor_box.size = Vector3(0.24, 0.11, 0.10)
	visor.mesh = visor_box
	visor.position = Vector3(0.0, 0.49, -0.11)
	visor.material_override = visor_mat
	root.add_child(visor)

	for side in [-1.0, 1.0]:
		var arm := MeshInstance3D.new()
		var arm_mesh := CapsuleMesh.new()
		arm_mesh.radius = 0.065
		arm_mesh.height = 0.42
		arm.mesh = arm_mesh
		arm.position = Vector3(side * 0.22, 0.12, -0.14)
		arm.rotation_degrees = Vector3(72.0, 0.0, side * 12.0)
		arm.material_override = suit_mat
		root.add_child(arm)

	return root


func _spawn_procedural_ragdoll(host: Node, spawn_xform: Transform3D, launch_vel: Vector3) -> Node3D:
	var ragdoll_root := Node3D.new()
	ragdoll_root.name = "EjectedDummyRagdoll"
	host.add_child(ragdoll_root)

	var suit_mat := StandardMaterial3D.new()
	suit_mat.albedo_color = Color(0.95, 0.72, 0.14)
	var helmet_mat := StandardMaterial3D.new()
	helmet_mat.albedo_color = Color(0.92, 0.94, 0.98)

	var torso := _make_ragdoll_part(ragdoll_root, "Torso", 1.2, 0.19, 0.52, suit_mat, spawn_xform.translated_local(Vector3(0.0, 0.08, 0.06)), launch_vel)
	var head := _make_ragdoll_part(ragdoll_root, "Head", 0.5, 0.17, 0.34, helmet_mat, spawn_xform.translated_local(Vector3(0.0, 0.48, 0.04)), launch_vel)
	_link_ragdoll_parts(ragdoll_root, torso, head, spawn_xform * Vector3(0.0, 0.30, 0.05))

	for side in [-1.0, 1.0]:
		var arm_xf := spawn_xform.translated_local(Vector3(side * 0.26, 0.14, -0.05))
		var arm := _make_ragdoll_part(ragdoll_root, "Arm_%d" % int(side), 0.35, 0.065, 0.40, suit_mat, arm_xf, launch_vel)
		_link_ragdoll_parts(ragdoll_root, torso, arm, spawn_xform * Vector3(side * 0.20, 0.22, 0.02))

	return ragdoll_root


func _make_ragdoll_part(
	parent: Node3D,
	part_name: String,
	part_mass: float,
	radius: float,
	height: float,
	mat: StandardMaterial3D,
	xform: Transform3D,
	vel: Vector3
) -> RigidBody3D:
	var rb := RigidBody3D.new()
	rb.name = part_name
	rb.mass = part_mass
	rb.continuous_cd = true
	rb.linear_velocity = vel
	rb.angular_velocity = Vector3(randf_range(-5.0, 5.0), randf_range(-4.0, 4.0), randf_range(-5.0, 5.0))

	var mi := MeshInstance3D.new()
	var cap := CapsuleMesh.new()
	cap.radius = radius
	cap.height = height
	mi.mesh = cap
	mi.material_override = mat
	rb.add_child(mi)

	var col := CollisionShape3D.new()
	var shape := CapsuleShape3D.new()
	shape.radius = radius * 0.94
	shape.height = height * 0.94
	col.shape = shape
	rb.add_child(col)

	parent.add_child(rb)
	rb.global_transform = xform
	return rb


func _link_ragdoll_parts(parent: Node3D, body_a: RigidBody3D, body_b: RigidBody3D, anchor: Vector3) -> void:
	var joint := ConeTwistJoint3D.new()
	joint.exclude_nodes_from_collision = true
	joint.set_param(ConeTwistJoint3D.PARAM_SWING_SPAN, deg_to_rad(55.0))
	joint.set_param(ConeTwistJoint3D.PARAM_TWIST_SPAN, deg_to_rad(35.0))
	parent.add_child(joint)
	joint.global_position = anchor
	joint.node_a = joint.get_path_to(body_a)
	joint.node_b = joint.get_path_to(body_b)


func _get_ragdoll_host() -> Node:
	if is_inside_tree() and get_tree().current_scene != null:
		return get_tree().current_scene
	if is_instance_valid(assembly) and assembly.get_parent() != null:
		return assembly.get_parent()
	return get_parent()


func _clear_ejected_ragdoll() -> void:
	if is_instance_valid(_ejected_ragdoll):
		_ejected_ragdoll.queue_free()
	_ejected_ragdoll = null


func _exit_tree() -> void:
	_clear_ejected_ragdoll()
