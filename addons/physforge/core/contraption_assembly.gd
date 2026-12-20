class_name PFContraptionAssembly
extends Node3D

## Manages a modular Besiege-style contraption:
## - Build Mode: grid-snapped block placement/removal with zero physics jitter.
## - Simulate Mode: spawns PFBreakableJoint welds between adjacent blocks & activates physics.
## - Reset & Blueprints: instant reset to pre-simulation blueprint + JSON save/load.

signal mode_changed(is_simulating: bool)
signal contraption_modified(block_count: int)
signal joint_count_changed(joint_count: int)
signal joint_snapped(world_pos: Vector3)

const NEIGHBOR_DIRS: Array[Vector3i] = [
	Vector3i.RIGHT,
	Vector3i.LEFT,
	Vector3i.UP,
	Vector3i.DOWN,
	Vector3i.BACK,
	Vector3i.FORWARD,
]

@export var grid_size: float = 1.0
@export var spawn_elevation: float = 2.0

var registry: PFBlockRegistry = PFBlockRegistry.new()
var control_bus: PFControlBus = PFControlBus.new()
var is_simulating: bool = false

## Grid cell (Vector3i) -> PFContraptionBlock
var _blocks: Dictionary = {}
var _joints: Array[PFBreakableJoint] = []
var _saved_blueprint: Dictionary = {}

var _blocks_container: Node3D = null
var _joints_container: Node3D = null
var _forward_guide: Node3D = null


func _ready() -> void:
	_ensure_containers()
	_ensure_forward_guide()
	if _blocks.is_empty():
		build_starter_car()


func _ensure_containers() -> void:
	if _blocks_container == null:
		_blocks_container = Node3D.new()
		_blocks_container.name = "Blocks"
		add_child(_blocks_container)
	if _joints_container == null:
		_joints_container = Node3D.new()
		_joints_container.name = "Joints"
		add_child(_joints_container)


func _ensure_forward_guide() -> void:
	if _forward_guide != null:
		return
	_forward_guide = Node3D.new()
	_forward_guide.name = "ForwardGuide"
	add_child(_forward_guide)

	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.25, 0.9, 1.0, 0.65)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.8, 1.0)
	mat.emission_energy_multiplier = 1.5
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA

	# Floor arrow shaft pointing toward -Z (Front)
	var shaft := MeshInstance3D.new()
	var shaft_box := BoxMesh.new()
	shaft_box.size = Vector3(0.32, 0.04, 2.2)
	shaft.mesh = shaft_box
	shaft.position = Vector3(0.0, 0.04, -3.6)
	shaft.material_override = mat
	_forward_guide.add_child(shaft)

	# Arrow head pointing toward -Z
	var head := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(1.15, 1.15, 0.06)
	head.mesh = prism
	head.position = Vector3(0.0, 0.05, -5.2)
	head.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	head.material_override = mat
	_forward_guide.add_child(head)


func grid_to_local(cell: Vector3i) -> Vector3:
	return Vector3(cell.x, cell.y, cell.z) * grid_size + Vector3(0.0, spawn_elevation, 0.0)


func local_to_grid(local_pos: Vector3) -> Vector3i:
	var shifted := (local_pos - Vector3(0.0, spawn_elevation, 0.0)) / grid_size
	return Vector3i(roundi(shifted.x), roundi(shifted.y), roundi(shifted.z))


func has_block_at(cell: Vector3i) -> bool:
	return _blocks.has(cell)


func get_block_at(cell: Vector3i) -> PFContraptionBlock:
	return _blocks.get(cell, null)


func get_core_block() -> PFContraptionBlock:
	for block: PFContraptionBlock in _blocks.values():
		if block.definition != null and block.definition.is_core:
			return block
	return null


func get_block_count() -> int:
	return _blocks.size()


func get_active_joint_count() -> int:
	var count := 0
	for j in _joints:
		if is_instance_valid(j):
			count += 1
	return count


func place_block(block_id: String, cell: Vector3i, rot_euler_deg: Vector3 = Vector3.ZERO) -> PFContraptionBlock:
	if is_simulating:
		return null
	if _blocks.has(cell):
		return null

	_ensure_containers()
	var block := registry.instantiate_block(block_id)
	if block == null:
		return null

	block.assembly = self
	block.grid_pos = cell
	block.grid_rot_euler_deg = rot_euler_deg
	block.name = "%s_%d_%d_%d" % [block_id, cell.x, cell.y, cell.z]

	_blocks_container.add_child(block)
	block.position = grid_to_local(cell)
	block.rotation_degrees = rot_euler_deg
	block.set_build_mode()

	_blocks[cell] = block
	contraption_modified.emit(_blocks.size())
	return block


func remove_block(cell: Vector3i) -> bool:
	if is_simulating:
		return false
	if not _blocks.has(cell):
		return false

	var block: PFContraptionBlock = _blocks[cell]
	if block.definition != null and block.definition.is_core:
		return false

	_blocks.erase(cell)
	block.collision_layer = 0
	block.collision_mask = 0
	block.freeze = true
	block.queue_free()
	contraption_modified.emit(_blocks.size())
	return true


func clear_all() -> void:
	_clear_joints()
	for block: PFContraptionBlock in _blocks.values():
		if is_instance_valid(block):
			block.collision_layer = 0
			block.collision_mask = 0
			block.freeze = true
			block.queue_free()
	_blocks.clear()
	contraption_modified.emit(0)


func start_simulation() -> void:
	if is_simulating or _blocks.is_empty():
		return

	# Snapshot current build so Reset restores it cleanly
	_saved_blueprint = to_blueprint()
	is_simulating = true

	# 1. Build breakable structural joints between orthogonal neighbors
	_clear_joints()
	var visited_pairs: Dictionary = {}

	for cell: Vector3i in _blocks.keys():
		var block_a: PFContraptionBlock = _blocks[cell]
		for dir in NEIGHBOR_DIRS:
			var neighbor_cell := cell + dir
			if not _blocks.has(neighbor_cell):
				continue

			var key := _pair_key(cell, neighbor_cell)
			if visited_pairs.has(key):
				continue
			visited_pairs[key] = true

			var block_b: PFContraptionBlock = _blocks[neighbor_cell]
			_create_structural_joint(block_a, block_b)

	# 2. Unfreeze all blocks and start actuators
	for block: PFContraptionBlock in _blocks.values():
		block.set_simulate_mode()

	if _forward_guide != null:
		_forward_guide.visible = false

	mode_changed.emit(true)
	joint_count_changed.emit(_joints.size())


func stop_simulation_and_reset() -> void:
	if not is_simulating:
		return
	is_simulating = false
	Engine.time_scale = 1.0
	_clear_joints()

	if not _saved_blueprint.is_empty():
		from_blueprint(_saved_blueprint)

	if _forward_guide != null:
		_forward_guide.visible = true

	mode_changed.emit(false)
	joint_count_changed.emit(0)


func _exit_tree() -> void:
	Engine.time_scale = 1.0


func toggle_simulation() -> void:
	if is_simulating:
		stop_simulation_and_reset()
	else:
		start_simulation()


func detach_joints_for_block(target_block: PFContraptionBlock) -> int:
	var detached := 0
	for joint in _joints:
		if not is_instance_valid(joint):
			continue
		if joint.body_a_ref == target_block or joint.body_b_ref == target_block:
			joint.break_joint()
			detached += 1
	return detached


func apply_explosion_to_joints(world_center: Vector3, radius: float, strength: float) -> void:
	for joint in _joints:
		if not is_instance_valid(joint):
			continue
		var dist := joint.get_current_world_anchor().distance_to(world_center)
		if dist <= radius:
			var falloff := 1.0 - (dist / maxf(radius, 0.01))
			joint.apply_blast_stress(falloff * strength)


func _create_structural_joint(a: PFContraptionBlock, b: PFContraptionBlock) -> void:
	var joint := PFBreakableJoint.new()
	joint.name = "Joint_%s__%s" % [a.name, b.name]

	# Use the weaker block's durability thresholds
	var def_a := a.definition
	var def_b := b.definition
	if def_a != null and def_b != null:
		joint.break_distance = minf(def_a.break_distance, def_b.break_distance)
		joint.break_angle_rad = minf(def_a.break_angle_rad, def_b.break_angle_rad)
		joint.break_impulse = minf(def_a.break_impulse, def_b.break_impulse)

	_joints_container.add_child(joint)
	var mid_world := (a.global_position + b.global_position) * 0.5
	joint.connect_bodies(a, b, mid_world)
	joint.joint_broken.connect(_on_joint_broken)
	_joints.append(joint)


func _on_joint_broken(_joint: PFBreakableJoint, break_pos: Vector3) -> void:
	joint_snapped.emit(break_pos)
	call_deferred("_emit_joint_count")


func _emit_joint_count() -> void:
	joint_count_changed.emit(get_active_joint_count())


func _clear_joints() -> void:
	for j in _joints:
		if is_instance_valid(j):
			j.queue_free()
	_joints.clear()


func _pair_key(a: Vector3i, b: Vector3i) -> String:
	if a < b:
		return "%s|%s" % [str(a), str(b)]
	return "%s|%s" % [str(b), str(a)]


## Blueprint serialization (JSON-ready)
func to_blueprint() -> Dictionary:
	var block_list: Array = []
	for block: PFContraptionBlock in _blocks.values():
		if is_instance_valid(block):
			block_list.append(block.to_dict())
	return {
		"version": 1,
		"grid_size": grid_size,
		"blocks": block_list,
	}


func from_blueprint(data: Dictionary) -> void:
	if is_simulating:
		is_simulating = false
	clear_all()

	var block_list: Array = data.get("blocks", [])
	for item in block_list:
		var id: String = item.get("id", "wood_frame")
		var p: Array = item.get("pos", [0, 0, 0])
		var r: Array = item.get("rot", [0, 0, 0])
		var cell := Vector3i(int(p[0]), int(p[1]), int(p[2]))
		var rot := Vector3(float(r[0]), float(r[1]), float(r[2]))
		place_block(id, cell, rot)


func save_blueprint_file(path: String) -> Error:
	var bp := _saved_blueprint if is_simulating and not _saved_blueprint.is_empty() else to_blueprint()
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return FileAccess.get_open_error()
	file.store_string(JSON.stringify(bp, "\t"))
	file.close()
	return OK


func load_blueprint_file(path: String) -> Error:
	if not FileAccess.file_exists(path):
		return ERR_FILE_NOT_FOUND
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return FileAccess.get_open_error()
	var parsed = JSON.parse_string(file.get_as_text())
	file.close()
	if typeof(parsed) != TYPE_DICTIONARY:
		return ERR_PARSE_ERROR
	if is_simulating:
		is_simulating = false
		_clear_joints()
		mode_changed.emit(false)
	from_blueprint(parsed)
	return OK


## Built-in starter Besiege-style siege rover so users can press Space and drive immediately!
func build_starter_car() -> void:
	if is_simulating:
		is_simulating = false
		_clear_joints()
		mode_changed.emit(false)
	clear_all()

	# Spine (forward is -Z)
	place_block("core", Vector3i(0, 0, 0))
	place_block("wood_frame", Vector3i(0, 0, -1))
	place_block("wood_frame", Vector3i(0, 0, 1))
	place_block("iron_block", Vector3i(0, 0, -2))

	# Front explosive battering ram on a decoupler
	place_block("decoupler", Vector3i(0, 1, -2))
	place_block("explosive", Vector3i(0, 1, -3))

	# Rear rocket booster (facing -Z to push forward)
	place_block("thruster", Vector3i(0, 1, 1), Vector3(0, 0, 0))

	# 4 Motorized Wheels (Left side at x=-1, Right side at x=+1)
	# Wheel axle faces local +X, so left wheels rotate 180° around Y to mirror cleanly
	place_block("motor_wheel", Vector3i(-1, 0, -1), Vector3(0, 180, 0))
	place_block("motor_wheel", Vector3i(1, 0, -1), Vector3(0, 0, 0))
	place_block("motor_wheel", Vector3i(-1, 0, 1), Vector3(0, 180, 0))
	place_block("motor_wheel", Vector3i(1, 0, 1), Vector3(0, 0, 0))
