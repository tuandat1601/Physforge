@tool
class_name PFBumper
extends StaticBody3D

## Elastic rubber pad, active pinball pop bumper (mushroom), or slingshot kicker.
## Supports both passive high-restitution rubber bounce and active impulse kicking
## with visual squash-flash feedback (never scaling CollisionShape3D).

signal bumper_hit(body: Node3D, impact_pos: Vector3, kick_dir: Vector3)

enum BumperMode {
	ACTIVE_POP_BUMPER,
	ACTIVE_SLINGSHOT,
	PASSIVE_RUBBER_PAD,
}

enum ShapeKind {
	CYLINDER,
	BOX_WALL,
}

var _bumper_mode: BumperMode = BumperMode.ACTIVE_POP_BUMPER
@export var bumper_mode: BumperMode = BumperMode.ACTIVE_POP_BUMPER:
	get:
		return _bumper_mode
	set(value):
		_bumper_mode = value
		_schedule_rebuild()

var _shape_kind: ShapeKind = ShapeKind.CYLINDER
@export var shape_kind: ShapeKind = ShapeKind.CYLINDER:
	get:
		return _shape_kind
	set(value):
		_shape_kind = value
		_schedule_rebuild()

var _radius: float = 0.55
@export_range(0.15, 3.0, 0.05) var radius: float = 0.55:
	get:
		return _radius
	set(value):
		_radius = value
		_schedule_rebuild()

var _height: float = 0.50
@export_range(0.15, 3.0, 0.05) var height: float = 0.50:
	get:
		return _height
	set(value):
		_height = value
		_schedule_rebuild()

var _box_size: Vector3 = Vector3(1.8, 0.45, 0.28)
@export var box_size: Vector3 = Vector3(1.8, 0.45, 0.28):
	get:
		return _box_size
	set(value):
		_box_size = value
		_schedule_rebuild()

@export_group("Elasticity & Kicker Impulse")
@export_range(0.0, 1.0, 0.02) var rubber_bounce: float = 0.90
@export_range(0.0, 1.0, 0.02) var rubber_friction: float = 0.06
@export_range(0.0, 60.0, 0.5) var kick_impulse: float = 12.0
@export_range(0.0, 40.0, 0.5) var min_exit_speed: float = 11.0
@export_range(0.01, 0.5, 0.01) var cooldown_sec: float = 0.07

@export_group("Appearance & Director")
@export var base_color: Color = Color(0.92, 0.16, 0.18)
@export var flash_color: Color = Color(1.0, 0.88, 0.25)
@export var trigger_director_impact: bool = false
@export_range(0.0, 1.0, 0.05) var director_impact_strength: float = 0.30

var _rebuild_queued: bool = false
var _visual_root: Node3D = null
var _visual_mat: StandardMaterial3D = null
var _body_collider: CollisionShape3D = null
var _sensor_area: Area3D = null
var _sensor_collider: CollisionShape3D = null
var _cooldowns: Dictionary = {} # instance_id -> float
var _flash_energy: float = 0.0


func _ready() -> void:
	add_to_group("pf_bumpers")
	_rebuild_bumper()


func _schedule_rebuild() -> void:
	if not is_inside_tree() or _rebuild_queued:
		return
	_rebuild_queued = true
	call_deferred("_flush_rebuild")


func _flush_rebuild() -> void:
	_rebuild_queued = false
	if is_inside_tree():
		_rebuild_bumper()


func _rebuild_bumper() -> void:
	for child_name in ["_PFVisualRoot", "_PFBodyCollider", "_PFSensorArea"]:
		var old := get_node_or_null(child_name)
		if old != null:
			old.queue_free()

	var phys_mat := PhysicsMaterial.new()
	phys_mat.bounce = rubber_bounce
	phys_mat.friction = rubber_friction
	physics_material_override = phys_mat

	_visual_root = Node3D.new()
	_visual_root.name = "_PFVisualRoot"
	add_child(_visual_root)

	_visual_mat = StandardMaterial3D.new()
	_visual_mat.albedo_color = base_color
	_visual_mat.roughness = 0.32
	_visual_mat.metallic = 0.18
	_visual_mat.emission_enabled = true
	_visual_mat.emission = flash_color
	_visual_mat.emission_energy_multiplier = 0.0

	_body_collider = CollisionShape3D.new()
	_body_collider.name = "_PFBodyCollider"
	add_child(_body_collider)

	_sensor_area = Area3D.new()
	_sensor_area.name = "_PFSensorArea"
	_sensor_area.monitoring = not Engine.is_editor_hint()
	_sensor_area.monitorable = false
	add_child(_sensor_area)

	_sensor_collider = CollisionShape3D.new()
	_sensor_collider.name = "SensorCollider"
	_sensor_area.add_child(_sensor_collider)

	var pad := 0.045
	if _shape_kind == ShapeKind.CYLINDER:
		var cyl_col := CylinderShape3D.new()
		cyl_col.radius = _radius
		cyl_col.height = _height
		_body_collider.shape = cyl_col

		var cyl_sen := CylinderShape3D.new()
		cyl_sen.radius = _radius + pad
		cyl_sen.height = _height + pad
		_sensor_collider.shape = cyl_sen

		# Main rubber ring body
		var body_mesh := MeshInstance3D.new()
		var cyl := CylinderMesh.new()
		cyl.top_radius = _radius
		cyl.bottom_radius = _radius * 0.92
		cyl.height = _height
		cyl.radial_segments = 24
		cyl.material = _visual_mat
		body_mesh.mesh = cyl
		_visual_root.add_child(body_mesh)

		# Mushroom cap for Pop Bumper
		if _bumper_mode == BumperMode.ACTIVE_POP_BUMPER:
			var cap := MeshInstance3D.new()
			var cap_mesh := CylinderMesh.new()
			cap_mesh.top_radius = _radius * 1.15
			cap_mesh.bottom_radius = _radius * 1.05
			cap_mesh.height = _height * 0.28
			cap_mesh.radial_segments = 24
			var cap_mat := StandardMaterial3D.new()
			cap_mat.albedo_color = Color(0.98, 0.96, 0.90)
			cap_mat.roughness = 0.25
			cap_mesh.material = cap_mat
			cap.mesh = cap_mesh
			cap.position.y = _height * 0.52
			_visual_root.add_child(cap)
	else:
		var box_col := BoxShape3D.new()
		box_col.size = _box_size
		_body_collider.shape = box_col

		var box_sen := BoxShape3D.new()
		box_sen.size = _box_size + Vector3(pad * 2.0, pad * 2.0, pad * 2.0)
		_sensor_collider.shape = box_sen

		var mesh_inst := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = _box_size
		box.material = _visual_mat
		mesh_inst.mesh = box
		_visual_root.add_child(mesh_inst)

	if not Engine.is_editor_hint():
		_sensor_area.body_entered.connect(_on_sensor_body_entered)


func _process(delta: float) -> void:
	if Engine.is_editor_hint():
		return

	if not _cooldowns.is_empty():
		var expired: Array = []
		for id_key in _cooldowns:
			var rem: float = _cooldowns[id_key] - delta
			if rem <= 0.0:
				expired.append(id_key)
			else:
				_cooldowns[id_key] = rem
		for id_key in expired:
			_cooldowns.erase(id_key)

	if _flash_energy > 0.001:
		_flash_energy = maxf(0.0, _flash_energy - delta * 6.5)
		if _visual_mat != null:
			_visual_mat.emission_energy_multiplier = _flash_energy * 2.2
		if is_instance_valid(_visual_root):
			var s := 1.0 + _flash_energy * 0.14
			_visual_root.scale = Vector3(s, 1.0 - _flash_energy * 0.08, s)
	elif is_instance_valid(_visual_root) and _visual_root.scale != Vector3.ONE:
		_visual_root.scale = Vector3.ONE


func _on_sensor_body_entered(body: Node3D) -> void:
	if not (body is RigidBody3D):
		return
	var rb := body as RigidBody3D
	if rb.freeze:
		return

	var id_key := rb.get_instance_id()
	if _cooldowns.has(id_key):
		return
	_cooldowns[id_key] = cooldown_sec

	var kick_dir := _compute_kick_direction(rb)
	_flash_energy = 1.0

	if _bumper_mode != BumperMode.PASSIVE_RUBBER_PAD:
		rb.sleeping = false
		# Cancel inward velocity along kick_dir then apply crisp outward kick
		var speed_along := rb.linear_velocity.dot(kick_dir)
		if speed_along < min_exit_speed:
			var needed_dv := (min_exit_speed - speed_along)
			rb.apply_central_impulse(kick_dir * (needed_dv * rb.mass + kick_impulse * 0.35))
		else:
			rb.apply_central_impulse(kick_dir * kick_impulse)

	bumper_hit.emit(rb, rb.global_position, kick_dir)

	if trigger_director_impact:
		get_tree().call_group("pf_directors", "notify_impact", rb.global_position, director_impact_strength, false)


func _compute_kick_direction(rb: RigidBody3D) -> Vector3:
	var local_pos := to_local(rb.global_position)
	var local_dir := Vector3.ZERO
	if _shape_kind == ShapeKind.CYLINDER:
		local_dir = Vector3(local_pos.x, 0.0, local_pos.z)
		if local_dir.length_squared() < 1e-5:
			local_dir = Vector3.BACK
	else:
		# Push out along dominant face normal (local Z for walls/slingshots)
		if absf(local_pos.z) / maxf(_box_size.z, 0.01) >= absf(local_pos.x) / maxf(_box_size.x, 0.01):
			local_dir = Vector3(0.0, 0.0, 1.0 if local_pos.z >= 0.0 else -1.0)
		else:
			local_dir = Vector3(1.0 if local_pos.x >= 0.0 else -1.0, 0.0, 0.0)
	return (global_basis * local_dir.normalized()).normalized()
