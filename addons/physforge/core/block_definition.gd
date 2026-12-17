class_name PFBlockDefinition
extends Resource

## Data-driven definition for a PhysForge contraption block.
## Designers can create custom .tres resources or register definitions via PFBlockRegistry,
## and optionally point `custom_scene` to a Blender-exported .glb/.tscn scene.

@export var id: String = "wood_frame"
@export var display_name: String = "Wood Frame"
@export var category: String = "Structural"
@export var description: String = "Lightweight structural wooden block."

## Physics properties
@export var mass: float = 2.0
@export var friction: float = 0.7
@export var bounce: float = 0.05

## Structural joint break thresholds (lower = more fragile)
@export var break_distance: float = 0.16
@export var break_angle_rad: float = 0.32
@export var break_impulse: float = 24.0

## Visual & collider sizing (collider_shrink prevents neighbor friction/jitter)
@export var color: Color = Color(0.76, 0.56, 0.32)
@export var collider_shrink: float = 0.94

## If true, only one of this block can exist and it cannot be deleted in Build Mode
@export var is_core: bool = false

## Optional custom scene (e.g., imported Blender .glb wrapped in a Node3D)
@export var custom_scene: PackedScene = null

## Script class used to instantiate this block (subclass of PFContraptionBlock)
var block_script: Script = null
