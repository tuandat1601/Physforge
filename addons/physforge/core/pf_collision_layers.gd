class_name PFCollisionLayers
extends RefCounted

## Standardized PhysForge 6-layer collision bitmask convention
## to prevent cross-category wedging (e.g. shattered debris jamming under wheels,
## or floor NPCs snagging on overhead tracks/tubes).

const WORLD: int = 1 << 0              # Layer 1: Static terrain, floors, cabinet walls
const CONTRAPTION_PLAYER: int = 1 << 1 # Layer 2: Player bodies, vehicles, primary balls
const NPC_RAGDOLL: int = 1 << 2        # Layer 3: NPCs, critters, driver ragdolls
const DEBRIS: int = 1 << 3             # Layer 4: Shattered masonry/bricks after breaking
const TRACK: int = 1 << 4              # Layer 5: Overhead wireform rails, chutes, closed tubes
const SENSORS: int = 1 << 5            # Layer 6: Area3D triggers (bumpers, launchers, flow zones)


static func apply_debris_layers(body: CollisionObject3D) -> void:
	## Moves broken debris to DEBRIS layer colliding only with WORLD and other DEBRIS,
	## so vehicles, players, and NPCs never wedge on rubble piles.
	if not is_instance_valid(body):
		return
	body.collision_layer = DEBRIS
	body.collision_mask = WORLD | DEBRIS
