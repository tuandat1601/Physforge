extends Node3D

## Builds a destructible medieval stone wall using PFBreakableJoint mortar welds
## PLUS impact-triggered shattering so ramming the wall blows bricks apart cleanly
## instead of tipping the whole wall over as one rigid slab.

@export var columns: int = 8
@export var rows: int = 5
@export var brick_size: Vector3 = Vector3(1.35, 0.88, 0.85)
@export var brick_mass: float = 2.0
@export var shatter_impact_speed: float = 3.6
@export var shatter_crack_radius: float = 2.4

var _bricks: Array[RigidBody3D] = []
var _joints: Array[PFBreakableJoint] = []
var _prev_velocities: Dictionary = {}
var _elapsed: float = 0.0


func _ready() -> void:
	rebuild_wall()


func rebuild_wall() -> void:
	_elapsed = 0.0
	_prev_velocities.clear()

	for j in _joints:
		if is_instance_valid(j):
			j.queue_free()
	_joints.clear()

	for b in _bricks:
		if is_instance_valid(b):
			b.queue_free()
	_bricks.clear()

	var grid: Array = []
	var stone_mat := StandardMaterial3D.new()
	stone_mat.albedo_color = Color(0.64, 0.61, 0.56)
	stone_mat.roughness = 0.92

	var dark_stone_mat := StandardMaterial3D.new()
	dark_stone_mat.albedo_color = Color(0.50, 0.48, 0.44)
	dark_stone_mat.roughness = 0.95

	var start_x := -((columns - 1) * brick_size.x) * 0.5

	for r in range(rows):
		var row_arr: Array = []
		var stagger := (brick_size.x * 0.35) if (r % 2 == 1) else 0.0
		for c in range(columns):
			var brick := RigidBody3D.new()
			brick.name = "Brick_%d_%d" % [r, c]
			brick.mass = brick_mass
			brick.can_sleep = true
			brick.contact_monitor = true
			brick.max_contacts_reported = 4

			var mesh_inst := MeshInstance3D.new()
			var box_mesh := BoxMesh.new()
			box_mesh.size = brick_size * 0.96
			mesh_inst.mesh = box_mesh
			mesh_inst.material_override = stone_mat if ((r + c) % 2 == 0) else dark_stone_mat
			brick.add_child(mesh_inst)

			var col := CollisionShape3D.new()
			var box_shape := BoxShape3D.new()
			box_shape.size = brick_size * 0.94
			col.shape = box_shape
			brick.add_child(col)

			add_child(brick)
			brick.position = Vector3(
				start_x + c * brick_size.x + stagger,
				brick_size.y * 0.5 + r * brick_size.y,
				0.0
			)
			_bricks.append(brick)
			_prev_velocities[brick] = Vector3.ZERO
			row_arr.append(brick)
		grid.append(row_arr)

	# Connect adjacent bricks with brittle mortar joints
	for r in range(rows):
		for c in range(columns):
			var cur: RigidBody3D = grid[r][c]
			if c + 1 < columns:
				_weld_bricks(cur, grid[r][c + 1])
			if r + 1 < rows:
				_weld_bricks(cur, grid[r + 1][c])


func _physics_process(delta: float) -> void:
	_elapsed += delta
	if _elapsed < 0.45:
		return

	# Check each brick for high-speed impacts (e.g. rammed by rover or falling hard)
	for brick in _bricks:
		if not is_instance_valid(brick) or brick.sleeping:
			continue

		var prev_v: Vector3 = _prev_velocities.get(brick, Vector3.ZERO)
		var cur_v := brick.linear_velocity
		_prev_velocities[brick] = cur_v

		if brick.get_contact_count() == 0:
			continue

		var impact_dv := (cur_v - prev_v).length()
		var hit_by_fast_contraption := false
		for body in brick.get_colliding_bodies():
			if body is PFContraptionBlock or body is RigidBody3D:
				if body is RigidBody3D and not _bricks.has(body):
					var rel_speed := ((body as RigidBody3D).linear_velocity - cur_v).length()
					if rel_speed >= shatter_impact_speed:
						hit_by_fast_contraption = true
						break

		if hit_by_fast_contraption or impact_dv >= shatter_impact_speed:
			_shatter_around(brick.global_position, shatter_crack_radius)


func _shatter_around(world_pos: Vector3, radius: float) -> void:
	var broke_any := false
	for j in _joints:
		if not is_instance_valid(j):
			continue
		if j.get_current_world_anchor().distance_to(world_pos) <= radius:
			j.break_joint()
			broke_any = true
	if broke_any:
		get_tree().call_group("pf_directors", "notify_impact", world_pos, 0.72, true)


func _weld_bricks(a: RigidBody3D, b: RigidBody3D) -> void:
	var j := PFBreakableJoint.new()
	j.break_distance = 0.06
	j.break_angle_rad = 0.12
	j.break_impulse = 5.5
	j.grace_period_sec = 0.45
	add_child(j)
	j.connect_bodies(a, b, (a.global_position + b.global_position) * 0.5)
	_joints.append(j)
