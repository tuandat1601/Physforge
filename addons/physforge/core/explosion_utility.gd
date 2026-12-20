class_name PFExplosionUtility
extends RefCounted

## Shared explosion helper used by bombs, barrels, missiles, and future explosive blocks.
## Handles breakable joint stress, barrel chain reactions, radial RigidBody3D impulse,
## director impact notification, and shared-mesh explosion flash VFX.

static var _shared_flash_mesh: SphereMesh = null


static func trigger_explosion(
	caller: Node3D,
	center: Vector3,
	radius: float,
	impulse: float,
	joint_stress: float,
	ignore_body: RigidBody3D = null,
	impact_intensity: float = 1.0,
	trigger_slow_mo: bool = true
) -> void:
	var tree := caller.get_tree()
	if tree == null:
		return

	# 1. Shatter PFBreakableJoints within blast radius
	for node in tree.get_nodes_in_group("pf_breakable_joints"):
		if node is PFBreakableJoint and is_instance_valid(node):
			var j := node as PFBreakableJoint
			var dist := j.get_current_world_anchor().distance_to(center)
			if dist <= radius:
				var falloff := 1.0 - (dist / maxf(radius, 0.01))
				j.apply_blast_stress(falloff * joint_stress)

	# 2. Trigger chain-reaction explosive barrels
	for node in tree.get_nodes_in_group("pf_explosive_barrels"):
		if node != caller and is_instance_valid(node) and node.has_method("get_world_center") and node.has_method("trigger_chain_detonation"):
			var b_pos: Vector3 = node.get_world_center()
			if b_pos.distance_to(center) <= radius * 0.95:
				node.trigger_chain_detonation()

	# 3. Apply radial impulse to nearby dynamic RigidBody3D nodes
	var world := caller.get_world_3d()
	if world != null:
		var space := world.direct_space_state
		var query := PhysicsShapeQueryParameters3D.new()
		var sphere := SphereShape3D.new()
		sphere.radius = radius
		query.shape = sphere
		query.transform = Transform3D(Basis.IDENTITY, center)
		query.collide_with_bodies = true
		query.collide_with_areas = false

		for hit in space.intersect_shape(query, 64):
			var collider = hit.get("collider")
			if collider is RigidBody3D and collider != ignore_body and not collider.freeze:
				var rb := collider as RigidBody3D
				var offset := rb.global_position - center
				var dist := offset.length()
				if dist < 0.001:
					offset = Vector3.UP
					dist = 0.001
				var falloff := clampf(1.0 - (dist / maxf(radius, 0.01)), 0.1, 1.0)
				var dir := (offset / dist + Vector3(0.0, 0.35, 0.0)).normalized()
				rb.apply_central_impulse(dir * impulse * falloff)

	# 4. Notify PFDirector (camera shake, debris VFX, optional auto slow-mo)
	tree.call_group("pf_directors", "notify_impact", center, impact_intensity, trigger_slow_mo)

	# 5. Spawn expanding fireball VFX using a shared SphereMesh
	_spawn_flash_vfx(tree, center, radius)


static func _spawn_flash_vfx(tree: SceneTree, world_pos: Vector3, radius: float) -> void:
	if _shared_flash_mesh == null:
		_shared_flash_mesh = SphereMesh.new()
		_shared_flash_mesh.radius = 0.75
		_shared_flash_mesh.height = 1.5

	var vfx := MeshInstance3D.new()
	vfx.mesh = _shared_flash_mesh

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.52, 0.12, 0.9)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.40, 0.05)
	mat.emission_energy_multiplier = 4.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	vfx.material_override = mat

	var host: Node = tree.current_scene
	if host == null:
		host = tree.root
	host.add_child(vfx)
	vfx.global_position = world_pos

	var tween := vfx.create_tween()
	tween.set_parallel(true)
	tween.tween_property(vfx, "scale", Vector3.ONE * (radius * 0.9), 0.34).set_trans(Tween.TRANS_EXPO).set_ease(Tween.EASE_OUT)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.40)
	tween.tween_property(mat, "emission_energy_multiplier", 0.0, 0.40)
	tween.chain().tween_callback(vfx.queue_free)
