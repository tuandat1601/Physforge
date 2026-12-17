class_name PFBlockRegistry
extends RefCounted

## Central registry of all available contraption block types.
## Ships with 7 built-in Besiege-style blocks and supports registering custom blocks.

const BlockCoreScript = preload("res://addons/physforge/blocks/pf_block_core.gd")
const BlockFrameScript = preload("res://addons/physforge/blocks/pf_block_frame.gd")
const BlockWheelScript = preload("res://addons/physforge/blocks/pf_block_wheel.gd")
const BlockThrusterScript = preload("res://addons/physforge/blocks/pf_block_thruster.gd")
const BlockDecouplerScript = preload("res://addons/physforge/blocks/pf_block_decoupler.gd")
const BlockExplosiveScript = preload("res://addons/physforge/blocks/pf_block_explosive.gd")

var _definitions: Dictionary = {}
var _order: Array[String] = []


func _init() -> void:
	_register_defaults()


func _register_defaults() -> void:
	# 1. Command Core
	var core := PFBlockDefinition.new()
	core.id = "core"
	core.display_name = "Command Core"
	core.category = "Core"
	core.description = "Central heart of the contraption. Indestructible and camera anchor."
	core.mass = 4.0
	core.break_distance = 0.35
	core.break_angle_rad = 0.55
	core.break_impulse = 60.0
	core.color = Color(0.22, 0.52, 0.92)
	core.is_core = true
	core.block_script = BlockCoreScript
	register_block(core)

	# 2. Wood Frame
	var wood := PFBlockDefinition.new()
	wood.id = "wood_frame"
	wood.display_name = "Wood Frame"
	wood.category = "Structural"
	wood.description = "Lightweight timber block for building chassis and frames."
	wood.mass = 1.6
	wood.break_distance = 0.16
	wood.break_angle_rad = 0.30
	wood.break_impulse = 22.0
	wood.color = Color(0.76, 0.54, 0.30)
	wood.block_script = BlockFrameScript
	register_block(wood)

	# 3. Heavy Iron Block
	var iron := PFBlockDefinition.new()
	iron.id = "iron_block"
	iron.display_name = "Iron Ballast"
	iron.category = "Structural"
	iron.description = "Heavy reinforced metal block for battering rams and counterweight."
	iron.mass = 6.0
	iron.break_distance = 0.24
	iron.break_angle_rad = 0.42
	iron.break_impulse = 45.0
	iron.color = Color(0.35, 0.39, 0.45)
	iron.block_script = BlockFrameScript
	register_block(iron)

	# 4. Motorized Wheel
	var wheel := PFBlockDefinition.new()
	wheel.id = "motor_wheel"
	wheel.display_name = "Motor Wheel"
	wheel.category = "Locomotion"
	wheel.description = "Powered wheel (W/S drive, A/D tank steer)."
	wheel.mass = 2.2
	wheel.break_distance = 0.22
	wheel.break_angle_rad = 0.40
	wheel.break_impulse = 34.0
	wheel.color = Color(0.20, 0.22, 0.26)
	wheel.block_script = BlockWheelScript
	register_block(wheel)

	# 5. Rocket Thruster
	var thruster := PFBlockDefinition.new()
	thruster.id = "thruster"
	thruster.display_name = "Thruster"
	thruster.category = "Propulsion"
	thruster.description = "Directional booster jet (Hold Shift to fire)."
	thruster.mass = 1.5
	thruster.break_distance = 0.18
	thruster.break_angle_rad = 0.32
	thruster.break_impulse = 26.0
	thruster.color = Color(0.90, 0.42, 0.12)
	thruster.block_script = BlockThrusterScript
	register_block(thruster)

	# 6. Decoupler
	var decoupler := PFBlockDefinition.new()
	decoupler.id = "decoupler"
	decoupler.display_name = "Decoupler"
	decoupler.category = "Mechanical"
	decoupler.description = "Releases all connected joints on command (Press X)."
	decoupler.mass = 1.4
	decoupler.break_distance = 0.18
	decoupler.break_angle_rad = 0.32
	decoupler.break_impulse = 25.0
	decoupler.color = Color(0.88, 0.78, 0.18)
	decoupler.block_script = BlockDecouplerScript
	register_block(decoupler)

	# 7. Explosive Bomb
	var bomb := PFBlockDefinition.new()
	bomb.id = "explosive"
	bomb.display_name = "Bomb"
	bomb.category = "Weapon"
	bomb.description = "Explodes on heavy impact or manual trigger (Press E)."
	bomb.mass = 2.5
	bomb.break_distance = 0.16
	bomb.break_angle_rad = 0.30
	bomb.break_impulse = 20.0
	bomb.color = Color(0.82, 0.16, 0.16)
	bomb.block_script = BlockExplosiveScript
	register_block(bomb)


func register_block(definition: PFBlockDefinition) -> void:
	if not _definitions.has(definition.id):
		_order.append(definition.id)
	_definitions[definition.id] = definition


func get_definition(id: String) -> PFBlockDefinition:
	return _definitions.get(id, null)


func get_placeable_ids() -> Array[String]:
	var result: Array[String] = []
	for id in _order:
		var def: PFBlockDefinition = _definitions[id]
		if not def.is_core:
			result.append(id)
	return result


func get_all_ids() -> Array[String]:
	return _order.duplicate()


func instantiate_block(id: String) -> PFContraptionBlock:
	var def := get_definition(id)
	if def == null:
		push_error("PFBlockRegistry: Unknown block id '%s'" % id)
		return null

	var block: PFContraptionBlock
	if def.block_script != null:
		block = def.block_script.new()
	else:
		block = PFContraptionBlock.new()

	block.setup_from_definition(def)
	return block
