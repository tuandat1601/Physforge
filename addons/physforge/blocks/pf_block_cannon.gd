class_name PFBlockCannon
extends PFContraptionBlock

## Heavy siege cannon block. Fires a high-velocity iron cannonball along local -Z
## on `pf_fire` (F), applying real physical recoil to the contraption.

@export var muzzle_speed: float = 40.0
@export var projectile_mass: float = 4.5
@export var recoil_impulse: float = 28.0
@export var fire_cooldown_sec: float = 0.75
@export var max_active_projectiles: int = 12
@export var projectile_lifetime_sec: float = 8.0

var _cooldown: float = 0.0
var _projectiles: Array[Dictionary] = []
var _shared_ball_mesh: SphereMesh = null
var _shared_ball_mat: StandardMaterial3D = null
var _shared_ball_shape: SphereShape3D = null


func _build_procedural_visual(parent: Node3D) -> void:
	# Compact carriage base
	var base := MeshInstance3D.new()
	var base_box := BoxMesh.new()
	base_box.size = Vector3(0.76, 0.36, 0.86)
	base.mesh = base_box
	base.position = Vector3(0.0, -0.26, 0.0)
	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = Color(0.42, 0.28, 0.16)
	_base_material.roughness = 0.82
	base.material_override = _base_material
	parent.add_child(base)
	_primary_mesh = base

	# Cast-iron barrel pointing toward -Z
	var barrel := MeshInstance3D.new()
	var cyl := CylinderMesh.new()
	cyl.top_radius = 0.22
	cyl.bottom_radius = 0.30
	cyl.height = 1.25
	barrel.mesh = cyl
	barrel.position = Vector3(0.0, 0.10, -0.22)
	barrel.rotation_degrees = Vector3(90.0, 0.0, 0.0)
	var iron_mat := StandardMaterial3D.new()
	iron_mat.albedo_color = Color(0.18, 0.20, 0.23)
	iron_mat.metallic = 0.78
	iron_mat.roughness = 0.35
	barrel.material_override = iron_mat
	parent.add_child(barrel)


func on_simulation_start() -> void:
	_cooldown = 0.0
	_cleanup_projectiles()


func on_simulation_stop() -> void:
	_cleanup_projectiles()


func on_simulation_physics(delta: float) -> void:
	_cooldown = maxf(0.0, _cooldown - delta)
	_tick_projectiles(delta)
	if _cooldown <= 0.0 and get_control_bus().is_fire_triggered():
		fire()


func _tick_projectiles(delta: float) -> void:
	if _projectiles.is_empty():
		return
	var alive: Array[Dictionary] = []
	for entry in _projectiles:
		var body: RigidBody3D = entry.get("body")
		var ttl: float = float(entry.get("ttl", 0.0)) - delta
		if not is_instance_valid(body):
			continue
		if ttl <= 0.0 or body.global_position.y < -50.0:
			body.queue_free()
		else:
			entry["ttl"] = ttl
			alive.append(entry)
	_projectiles = alive


func _ensure_ball_resources() -> void:
	if _shared_ball_mesh == null:
		_shared_ball_mesh = SphereMesh.new()
		_shared_ball_mesh.radius = 0.24
		_shared_ball_mesh.height = 0.48
	if _shared_ball_mat == null:
		_shared_ball_mat = StandardMaterial3D.new()
		_shared_ball_mat.albedo_color = Color(0.14, 0.15, 0.18)
		_shared_ball_mat.metallic = 0.85
		_shared_ball_mat.roughness = 0.28
	if _shared_ball_shape == null:
		_shared_ball_shape = SphereShape3D.new()
		_shared_ball_shape.radius = 0.24


func fire() -> void:
	_cooldown = fire_cooldown_sec
	_ensure_ball_resources()

	# Cap active projectiles to prevent unbounded physics accumulation
	while _projectiles.size() >= max_active_projectiles:
		var oldest: Dictionary = _projectiles.pop_front()
		var old_body: RigidBody3D = oldest.get("body")
		if is_instance_valid(old_body):
			old_body.queue_free()

	var forward_dir := -global_basis.z
	var muzzle_pos := global_position + forward_dir * 1.15 + global_basis.y * 0.10

	var ball := RigidBody3D.new()
	ball.name = "%s_Ball_%d" % [name, _projectiles.size()]
	ball.mass = projectile_mass
	ball.continuous_cd = true
	ball.can_sleep = true

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = _shared_ball_mesh
	mesh_inst.material_override = _shared_ball_mat
	ball.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	col.shape = _shared_ball_shape
	ball.add_child(col)

	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(ball)
	ball.global_position = muzzle_pos
	ball.linear_velocity = linear_velocity + forward_dir * muzzle_speed
	_projectiles.append({"body": ball, "ttl": projectile_lifetime_sec})

	# Recoil kick back along +Z
	apply_central_impulse(-forward_dir * recoil_impulse)
	get_tree().call_group("pf_directors", "notify_cannon_fire", muzzle_pos)
	_spawn_muzzle_flash(muzzle_pos)


func _spawn_muzzle_flash(world_pos: Vector3) -> void:
	var flash := MeshInstance3D.new()
	var sphere := SphereMesh.new()
	sphere.radius = 0.36
	sphere.height = 0.72
	flash.mesh = sphere

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(1.0, 0.72, 0.25, 0.92)
	mat.emission_enabled = true
	mat.emission = Color(1.0, 0.55, 0.12)
	mat.emission_energy_multiplier = 3.6
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	flash.material_override = mat

	var host: Node = get_tree().current_scene
	if host == null:
		host = get_tree().root
	host.add_child(flash)
	flash.global_position = world_pos

	var tween := flash.create_tween()
	tween.set_parallel(true)
	tween.tween_property(flash, "scale", Vector3.ONE * 2.4, 0.14)
	tween.tween_property(mat, "albedo_color:a", 0.0, 0.16)
	tween.chain().tween_callback(flash.queue_free)


func _cleanup_projectiles() -> void:
	for entry in _projectiles:
		var body: RigidBody3D = entry.get("body")
		if is_instance_valid(body):
			body.queue_free()
	_projectiles.clear()


func _exit_tree() -> void:
	_cleanup_projectiles()
