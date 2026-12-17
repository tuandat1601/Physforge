class_name PFCinemaVFX
extends Node3D

## Object-pooled debris & dust burst VFX for joint breaks and impacts.
## Pre-allocates GPUParticles3D emitters so shattering dozens of bricks stays smooth at 60fps.

@export_range(4, 32, 1) var pool_size: int = 14
@export var debris_color: Color = Color(0.68, 0.62, 0.54)

var _pool: Array[GPUParticles3D] = []
var _cursor: int = 0


func _ready() -> void:
	_build_pool()


func _build_pool() -> void:
	var mat := ParticleProcessMaterial.new()
	mat.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	mat.emission_sphere_radius = 0.45
	mat.direction = Vector3(0.0, 1.0, 0.0)
	mat.spread = 115.0
	mat.initial_velocity_min = 3.0
	mat.initial_velocity_max = 9.5
	mat.gravity = Vector3(0.0, -14.0, 0.0)
	mat.scale_min = 0.08
	mat.scale_max = 0.24
	mat.angular_velocity_min = -180.0
	mat.angular_velocity_max = 180.0

	var chip_mesh := BoxMesh.new()
	chip_mesh.size = Vector3(0.6, 0.45, 0.6)
	var mesh_mat := StandardMaterial3D.new()
	mesh_mat.albedo_color = debris_color
	mesh_mat.roughness = 0.9
	chip_mesh.material = mesh_mat

	for i in range(pool_size):
		var emitter := GPUParticles3D.new()
		emitter.name = "DebrisEmitter_%d" % i
		emitter.one_shot = true
		emitter.explosiveness = 0.92
		emitter.amount = 18
		emitter.lifetime = 0.85
		emitter.emitting = false
		emitter.process_material = mat
		emitter.draw_pass_1 = chip_mesh
		add_child(emitter)
		_pool.append(emitter)


func spawn_debris_burst(world_pos: Vector3, intensity: float = 1.0) -> void:
	if _pool.is_empty():
		return
	var emitter := _pool[_cursor]
	_cursor = (_cursor + 1) % _pool.size()

	emitter.global_position = world_pos
	emitter.amount = clampi(int(14.0 * intensity), 8, 36)
	emitter.restart()
	emitter.emitting = true
