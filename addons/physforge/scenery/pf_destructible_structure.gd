class_name PFDestructibleStructure
extends Node3D

## Reusable base class for destructible scenery prefabs (walls, watchtowers, bridges).
## Combines brittle PFBreakableJoint welds with direct impact shattering so fast hits
## blow pieces apart cleanly instead of tipping whole slabs over.
## Optimized for scale: O(1) piece lookup, shared BoxMesh/BoxShape3D resources, and joint pruning.

@export var shatter_impact_speed: float = 3.8
@export var shatter_crack_radius: float = 2.5
@export var grace_period_sec: float = 0.45
@export var default_break_distance: float = 0.06
@export var default_break_angle_rad: float = 0.12
@export var default_break_impulse: float = 5.5
@export var auto_convert_debris_layer: bool = true
@export_range(0.5, 10.0, 0.25) var debris_delay_sec: float = 2.0

var _pieces: Array[RigidBody3D] = []
var _piece_lookup: Dictionary = {}
var _joints: Array[PFBreakableJoint] = []
var _prev_velocities: Dictionary = {}
var _debris_timers: Dictionary = {} # RigidBody3D -> float
var _mesh_cache: Dictionary = {}
var _shape_cache: Dictionary = {}
var _elapsed: float = 0.0


func _ready() -> void:
	add_to_group("pf_destructible_props")
	rebuild()


func rebuild() -> void:
	_elapsed = 0.0
	_clear_pieces()
	_build_structure()


func _build_structure() -> void:
	pass


func _clear_pieces() -> void:
	_prev_velocities.clear()
	_piece_lookup.clear()
	_debris_timers.clear()
	for j in _joints:
		if is_instance_valid(j):
			j.queue_free()
	_joints.clear()

	for p in _pieces:
		if is_instance_valid(p):
			p.collision_layer = 0
			p.collision_mask = 0
			p.freeze = true
			p.queue_free()
	_pieces.clear()


func _get_shared_box_mesh(size: Vector3) -> BoxMesh:
	var key := size.snapped(Vector3(0.01, 0.01, 0.01))
	if not _mesh_cache.has(key):
		var m := BoxMesh.new()
		m.size = size * 0.96
		_mesh_cache[key] = m
	return _mesh_cache[key] as BoxMesh


func _get_shared_box_shape(size: Vector3) -> BoxShape3D:
	var key := size.snapped(Vector3(0.01, 0.01, 0.01))
	if not _shape_cache.has(key):
		var s := BoxShape3D.new()
		s.size = size * 0.94
		_shape_cache[key] = s
	return _shape_cache[key] as BoxShape3D


func _create_box_piece(
	piece_name: String,
	local_pos: Vector3,
	size: Vector3,
	piece_mass: float,
	mat: Material
) -> RigidBody3D:
	var body := RigidBody3D.new()
	body.name = piece_name
	body.mass = piece_mass
	body.can_sleep = true
	body.contact_monitor = true
	body.max_contacts_reported = 4

	var mesh_inst := MeshInstance3D.new()
	mesh_inst.mesh = _get_shared_box_mesh(size)
	mesh_inst.material_override = mat
	body.add_child(mesh_inst)

	var col := CollisionShape3D.new()
	col.shape = _get_shared_box_shape(size)
	body.add_child(col)

	add_child(body)
	body.position = local_pos
	_pieces.append(body)
	_piece_lookup[body] = true
	_prev_velocities[body] = Vector3.ZERO
	return body


func _weld_pieces(
	a: RigidBody3D,
	b: RigidBody3D,
	break_dist: float = -1.0,
	break_angle: float = -1.0,
	break_imp: float = -1.0
) -> PFBreakableJoint:
	var j := PFBreakableJoint.new()
	j.break_distance = break_dist if break_dist > 0.0 else default_break_distance
	j.break_angle_rad = break_angle if break_angle > 0.0 else default_break_angle_rad
	j.break_impulse = break_imp if break_imp > 0.0 else default_break_impulse
	j.grace_period_sec = grace_period_sec
	add_child(j)
	j.connect_bodies(a, b, (a.global_position + b.global_position) * 0.5)
	_joints.append(j)
	return j


func _physics_process(delta: float) -> void:
	if not _debris_timers.is_empty():
		var ready_debris: Array = []
		for piece_key in _debris_timers:
			if not is_instance_valid(piece_key):
				ready_debris.append(piece_key)
				continue
			var rem: float = float(_debris_timers[piece_key]) - delta
			if rem <= 0.0:
				PFCollisionLayers.apply_debris_layers(piece_key as CollisionObject3D)
				ready_debris.append(piece_key)
			else:
				_debris_timers[piece_key] = rem
		for piece_key in ready_debris:
			_debris_timers.erase(piece_key)

	if _joints.is_empty():
		return

	_elapsed += delta
	if _elapsed < grace_period_sec:
		return

	for piece in _pieces:
		if not is_instance_valid(piece) or piece.sleeping:
			continue

		var prev_v: Vector3 = _prev_velocities.get(piece, Vector3.ZERO)
		var cur_v := piece.linear_velocity
		_prev_velocities[piece] = cur_v

		if piece.get_contact_count() == 0:
			continue

		var impact_dv := (cur_v - prev_v).length()
		var hit_by_fast_body := false
		for body in piece.get_colliding_bodies():
			if body is RigidBody3D and not _piece_lookup.has(body):
				var rel_speed := ((body as RigidBody3D).linear_velocity - cur_v).length()
				if rel_speed >= shatter_impact_speed:
					hit_by_fast_body = true
					break

		if hit_by_fast_body or impact_dv >= shatter_impact_speed:
			shatter_around(piece.global_position, shatter_crack_radius)


func shatter_around(world_pos: Vector3, radius: float) -> void:
	var broke_any := false
	var surviving: Array[PFBreakableJoint] = []
	for j in _joints:
		if not is_instance_valid(j):
			continue
		if j.get_current_world_anchor().distance_to(world_pos) <= radius:
			j.break_joint()
			broke_any = true
		else:
			surviving.append(j)
	_joints = surviving

	if broke_any:
		if auto_convert_debris_layer:
			for piece in _pieces:
				if is_instance_valid(piece) and not _debris_timers.has(piece):
					if piece.global_position.distance_to(world_pos) <= radius * 1.25:
						_debris_timers[piece] = debris_delay_sec
		get_tree().call_group("pf_directors", "notify_impact", world_pos, 0.72, true)
