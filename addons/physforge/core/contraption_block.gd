class_name PFContraptionBlock
extends RigidBody3D

## Base class for all modular contraption blocks in PhysForge.
## Handles grid metadata, procedural fallback visuals/colliders, custom .glb visuals,
## stress tint feedback, and simulation lifecycle hooks.

signal stress_changed(block: PFContraptionBlock, stress_ratio: float)

@export var block_id: String = "wood_frame"
@export var grid_pos: Vector3i = Vector3i.ZERO
@export var grid_rot_euler_deg: Vector3 = Vector3.ZERO

var definition: PFBlockDefinition = null
var assembly: Node3D = null
var is_simulating: bool = false

var _visual_root: Node3D = null
var _primary_mesh: MeshInstance3D = null
var _base_material: StandardMaterial3D = null
var _current_stress: float = 0.0
var _fallback_control_bus: PFControlBus = null


func get_control_bus() -> PFControlBus:
	if is_instance_valid(assembly) and "control_bus" in assembly:
		var bus: PFControlBus = assembly.control_bus
		if bus != null:
			return bus
	if _fallback_control_bus == null:
		_fallback_control_bus = PFControlBus.new()
	return _fallback_control_bus


func setup_from_definition(def: PFBlockDefinition) -> void:
	definition = def
	block_id = def.id
	mass = def.mass
	can_sleep = false
	continuous_cd = true
	contact_monitor = true
	max_contacts_reported = 6

	var phys_mat := PhysicsMaterial.new()
	phys_mat.friction = def.friction
	phys_mat.bounce = def.bounce
	physics_material_override = phys_mat

	_build_geometry()


func _build_geometry() -> void:
	# Clear previously generated children if re-initializing
	for child in get_children():
		child.queue_free()

	_visual_root = Node3D.new()
	_visual_root.name = "VisualRoot"
	add_child(_visual_root)

	if definition != null and definition.custom_scene != null:
		var custom_instance := definition.custom_scene.instantiate()
		_visual_root.add_child(custom_instance)
	else:
		_build_procedural_visual(_visual_root)

	_build_collider()


func _build_procedural_visual(parent: Node3D) -> void:
	var mesh_inst := MeshInstance3D.new()
	mesh_inst.name = "BlockMesh"
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.98
	mesh_inst.mesh = box

	_base_material = StandardMaterial3D.new()
	_base_material.albedo_color = definition.color if definition != null else Color.GRAY
	_base_material.roughness = 0.72
	_base_material.metallic = 0.12
	mesh_inst.material_override = _base_material

	parent.add_child(mesh_inst)
	_primary_mesh = mesh_inst


func _build_collider() -> void:
	var col := CollisionShape3D.new()
	col.name = "BlockCollider"
	var shape := BoxShape3D.new()
	var shrink := definition.collider_shrink if definition != null else 0.94
	shape.size = Vector3.ONE * shrink
	col.shape = shape
	add_child(col)


func set_build_mode() -> void:
	is_simulating = false
	freeze = true
	freeze_mode = RigidBody3D.FREEZE_MODE_STATIC
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	set_stress_visual(0.0)
	on_simulation_stop()


func set_simulate_mode() -> void:
	is_simulating = true
	freeze = false
	linear_velocity = Vector3.ZERO
	angular_velocity = Vector3.ZERO
	on_simulation_start()


func _physics_process(delta: float) -> void:
	if is_simulating:
		on_simulation_physics(delta)


## Virtual hooks for actuator subclasses
func on_simulation_start() -> void:
	pass


func on_simulation_stop() -> void:
	pass


func on_simulation_physics(_delta: float) -> void:
	pass


## Visual feedback when a connected joint is near breaking point
func set_stress_visual(stress_ratio: float) -> void:
	_current_stress = clampf(stress_ratio, 0.0, 1.0)
	if _base_material != null and definition != null:
		var warn_color := Color(1.0, 0.2, 0.15)
		_base_material.albedo_color = definition.color.lerp(warn_color, _current_stress * 0.75)
	stress_changed.emit(self, _current_stress)


## Serialization helpers
func to_dict() -> Dictionary:
	return {
		"id": block_id,
		"pos": [grid_pos.x, grid_pos.y, grid_pos.z],
		"rot": [grid_rot_euler_deg.x, grid_rot_euler_deg.y, grid_rot_euler_deg.z],
	}
