class_name PFBlockExplosive
extends PFContraptionBlock

## Explosive bomb block.
## Detonates manually on `pf_explode` (E) or automatically on high-speed impact,
## applying radial physics impulse and shattering nearby PFBreakableJoint welds.

@export var blast_radius: float = 7.5
@export var blast_impulse: float = 48.0
@export var blast_joint_stress: float = 2.6
@export var impact_detonate_speed: float = 11.0

var _detonated: bool = false
var _prev_velocity: Vector3 = Vector3.ZERO
var _arm_timer: float = 0.0


func _build_procedural_visual(parent: Node3D) -> void:
	var sphere_inst := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.46
	sphere.height = 0.92
	sphere_inst.mesh = sphere

	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = definition.color if definition != null else Color(0.82, 0.16, 0.16)
	_base_material.metallic = 0.35
	_base_material.roughness = 0.35
	sphere_inst.material_override = _base_material
	parent.add_child(sphere_inst)
	_primary_mesh = sphere_inst

	# Metallic fuse cap on top
	var cap := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.14
	cyl.bottom_radius = 0.18
	cyl.height = 0.20
	cap.mesh = cyl
	cap.position = Vector3(0.0, 0.46, 0.0)
	var cap_mat := StandardMaterial3D.new()
	cap_mat.albedo_color = Color(0.22, 0.22, 0.25)
	cap_mat.metallic = 0.7
	cap.material_override = cap_mat
	parent.add_child(cap)


func on_simulation_start() -> void:
	_detonated = false
	_prev_velocity = Vector3.ZERO
	_arm_timer = 0.0
	visible = true


func on_simulation_stop() -> void:
	_detonated = false
	visible = true


func on_simulation_physics(delta: float) -> void:
	if _detonated:
		return

	_arm_timer += delta

	# Manual trigger
	if Input.is_action_just_pressed("pf_explode"):
		detonate()
		return

	# Impact trigger (after 0.5s arming delay so spawn settling doesn't blow it up)
	if _arm_timer > 0.5 and get_contact_count() > 0:
		var delta_v := (linear_velocity - _prev_velocity).length()
		if delta_v >= impact_detonate_speed:
			detonate()
			return

	_prev_velocity = linear_velocity


func detonate() -> void:
	if _detonated:
		return
	_detonated = true

	var center := global_position

	# 1. Shatter all PFBreakableJoints within blast radius (both contraption and destructible props)
	for node in get_tree().get_nodes_in_group("pf_breakable_joints"):
		if node is PFBreakableJoint and is_instance_valid(node):
			var j := node as PFBreakableJoint
			var dist := j.get_current_world_anchor().distance_to(center)
			if dist <= blast_radius:
				var falloff := 1.0 - (dist / maxf(blast_radius, 0.01))
				j.apply_blast_stress(falloff * blast_joint_stress)

	# 2. Push all RigidBody3D bodies in blast radius
	var space := get_world_3d().direct_space_state
	var query := PhysicsShapeQueryParameters3D.new()
	var sphere := SphereShape3D.new()
	sphere.radius = blast_radius
	query.shape = sphere
	query.transform = Transform3D(Basis.IDENTITY, center)
	query.collide_with_bodies = true
	query.collide_with_areas = false

	var hits := space.intersect_shape(query, 64)
	for hit in hits:
		var collider = hit.get("collider")
		if collider is RigidBody3D and collider != self and not collider.freeze:
			var rb := collider as RigidBody3D
			var offset := rb.global_position - center
			var dist := offset.length()
			if dist < 0.001:
				offset = Vector3.UP
				dist = 0.001
			var falloff := clampf(1.0 - (dist / blast_radius), 0.1, 1.0)
			var dir := (offset / dist + Vector3(0.0, 0.35, 0.0)).normalized()
			rb.apply_central_impulse(dir * blast_impulse * falloff)

	# 3. Notify any PFDirector in the scene (for camera shake, debris VFX & auto slow-mo)
	get_tree().call_group("pf_directors", "notify_impact", center, 1.0, true)

	# 4. Spawn expanding explosion flash VFX
	_spawn_explosion_vfx(center)

	# Hide and disable this bomb until Reset
	visible = false
	freeze = true
	global_position = Vector3(0.0, -500.0, 0.0)


func _spawn_explosion_vfx(world_pos: Vector3) -> void:
	var vfx := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.8
	sphere.height = 1.6
	vfx.mesh = sphere

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.55, 0.12, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.42, 0.05)
	mat.emission_energy_multiplier = 4.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vfx.material_override = mat

	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(vfx)
	vfx.global_position = world_pos

	var tween := vfx.create_tween()
	tween.set_parallel(true)
	tween.tween_property(vfx, "scale", Vector3.ONE * (blast_radius * 0.95), 0.35).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.42)
	tween.tween_property(mat, "emission_energy_multiplier", 0.0, 0.42)
	tween.chain().tween_callback(vfx.queue_free)
