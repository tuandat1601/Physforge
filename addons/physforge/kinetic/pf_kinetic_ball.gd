@tool
class_name PFKineticBall
extends RigidBody3D

## High-speed physics ball/marble with Continuous Collision Detection (CCD)
## tuned for pinball rails, tubes, bumpers, and fast flippers on Jolt Physics.
## Annotated with @tool so the ball mesh & radius preview live in the 3D Editor.

enum BallPreset {
	STEEL_PINBALL,
	RUBBER_BOUNCY,
	HEAVY_BOWLING,
	CUSTOM,
}

@export_group("Ball Preset & Dimensions")
var _preset: BallPreset = BallPreset.STEEL_PINBALL
@export var preset: BallPreset = BallPreset.STEEL_PINBALL:
	get:
		return _preset
	set(value):
		_preset = value
		_schedule_rebuild()

var _radius: float = 0.22
@export_range(0.05, 1.5, 0.01) var radius: float = 0.22:
	get:
		return _radius
	set(value):
		_radius = value
		_schedule_rebuild()

@export_group("Custom Physics (Used When Preset = CUSTOM)")
@export_range(0.05, 50.0, 0.05) var custom_mass: float = 2.0
@export_range(0.2, 6.0, 0.1) var custom_gravity_scale: float = 3.2
@export_range(0.0, 1.0, 0.02) var custom_bounce: float = 0.45
@export_range(0.0, 1.0, 0.02) var custom_friction: float = 0.08
@export_range(0.0, 2.0, 0.005) var custom_linear_damp: float = 0.005
@export_range(0.0, 2.0, 0.005) var custom_angular_damp: float = 0.01

@export_group("Appearance")
@export var override_color: bool = false
@export var custom_color: Color = Color(0.85, 0.88, 0.94)

var _rebuild_queued: bool = false
var _mesh_instance: MeshInstance3D = null
var _collision_shape: CollisionShape3D = null


func _ready() -> void:
	add_to_group("pf_kinetic_balls")
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 4
	can_sleep = true
	_apply_preset_and_build()


func _schedule_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_flush_rebuild")


func _flush_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		_apply_preset_and_build()


func _apply_preset_and_build() -> void:
	var ball_mass := custom_mass
	var ball_bounce := custom_bounce
	var ball_friction := custom_friction
	var lin_damp := custom_linear_damp
	var ang_damp := custom_angular_damp
	var grav_scale := custom_gravity_scale
	var col := custom_color
	var metallic := 0.2
	var roughness := 0.35

	match _preset:
		BallPreset.STEEL_PINBALL:
			# Tuned for ~13m arcade table scale so gravity feels crisp, heavy, and snappy
			ball_mass = 2.5
			ball_bounce = 0.36
			ball_friction = 0.05
			lin_damp = 0.004
			ang_damp = 0.008
			grav_scale = 3.5
			col = Color(0.88, 0.92, 0.98)
			metallic = 0.95
			roughness = 0.10
		BallPreset.RUBBER_BOUNCY:
			ball_mass = 0.85
			ball_bounce = 0.90
			ball_friction = 0.28
			lin_damp = 0.01
			ang_damp = 0.02
			grav_scale = 2.6
			col = Color(0.95, 0.28, 0.22)
			metallic = 0.05
			roughness = 0.42
		BallPreset.HEAVY_BOWLING:
			ball_mass = 6.5
			ball_bounce = 0.22
			ball_friction = 0.10
			lin_damp = 0.004
			ang_damp = 0.01
			grav_scale = 3.8
			col = Color(0.14, 0.18, 0.26)
			metallic = 0.35
			roughness = 0.20

	if override_color:
		col = custom_color

	mass = ball_mass
	gravity_scale = grav_scale
	linear_damp = lin_damp
	angular_damp = ang_damp

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = ball_bounce
	phys_mat.friction = ball_friction
	physics_material_override = phys_mat

	# Build Collider (keep CollisionShape3D scale = Vector3.ONE per Jolt gotcha)
	_collision_shape = get_node_or_null("_PFBallCollider") as CollisionShape3D
	if _collision_shape == null:
		_collision_shape = CollisionShape3D.new()
		_collision_shape.name = "_PFBallCollider"
		add_child(_collision_shape)
	var sphere_shape := SphereShape3D.new()
	sphere_shape.radius = _radius
	_collision_shape.shape = sphere_shape

	# Build Visual Mesh
	_mesh_instance = get_node_or_null("_PFBallMesh") as MeshInstance3D
	if _mesh_instance == null:
		_mesh_instance = MeshInstance3D.new()
		_mesh_instance.name = "_PFBallMesh"
		add_child(_mesh_instance)
	var sphere_mesh := SphereMesh.new()
	sphere_mesh.radius = _radius
	sphere_mesh.height = _radius * 2.0
	sphere_mesh.radial_segments = 24
	sphere_mesh.rings = 16
	var mat := StandardMaterial3D.new()
	mat.albedo_color = col
	mat.metallic = metallic
	mat.roughness = roughness
	sphere_mesh.material = mat
	_mesh_instance.mesh = sphere_mesh


func reset_to_transform(target_transform: Transform3D) -> void:
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	sleeping = false
	global_transform = target_transform


func launch(impulse: Vector3) -> void:
	sleeping = false
	apply_central_impulse(impulse)
