@tool
extends EditorPlugin

## PhysForge EditorPlugin
## Registers core contraption physics nodes and Director cinema/game-juice nodes.

const ICON_PATH := "res://icon.svg"


func _enter_tree() -> void:
	var icon: Texture2D = null
	if ResourceLoader.exists(ICON_PATH):
		icon = load(ICON_PATH)

	add_custom_type(
		"PFContraptionAssembly",
		"Node3D",
		preload("res://addons/physforge/core/contraption_assembly.gd"),
		icon
	)
	add_custom_type(
		"PFContraptionBlock",
		"RigidBody3D",
		preload("res://addons/physforge/core/contraption_block.gd"),
		icon
	)
	add_custom_type(
		"PFBreakableJoint",
		"Generic6DOFJoint3D",
		preload("res://addons/physforge/core/breakable_joint.gd"),
		icon
	)
	add_custom_type(
		"PFDirector",
		"Node3D",
		preload("res://addons/physforge/director/pf_director.gd"),
		icon
	)
	add_custom_type(
		"PFCameraRig",
		"Node3D",
		preload("res://addons/physforge/director/pf_camera_rig.gd"),
		icon
	)
	add_custom_type(
		"PFLightingRig",
		"Node3D",
		preload("res://addons/physforge/director/pf_lighting_rig.gd"),
		icon
	)


func _exit_tree() -> void:
	remove_custom_type("PFContraptionAssembly")
	remove_custom_type("PFContraptionBlock")
	remove_custom_type("PFBreakableJoint")
	remove_custom_type("PFDirector")
	remove_custom_type("PFCameraRig")
	remove_custom_type("PFLightingRig")
