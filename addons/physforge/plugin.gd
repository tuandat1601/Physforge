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
		"PFAntiStuck",
		"Node",
		preload("res://addons/physforge/core/pf_anti_stuck.gd"),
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
	add_custom_type(
		"PFTimeController",
		"Node",
		preload("res://addons/physforge/director/pf_time_controller.gd"),
		icon
	)
	add_custom_type(
		"PFAudioRig",
		"Node3D",
		preload("res://addons/physforge/director/pf_audio_rig.gd"),
		icon
	)
	add_custom_type(
		"PFInputRecorder",
		"Node",
		preload("res://addons/physforge/director/pf_input_recorder.gd"),
		icon
	)
	add_custom_type(
		"PFSceneryWall",
		"Node3D",
		preload("res://addons/physforge/scenery/pf_scenery_wall.gd"),
		icon
	)
	add_custom_type(
		"PFSceneryWatchtower",
		"Node3D",
		preload("res://addons/physforge/scenery/pf_scenery_watchtower.gd"),
		icon
	)
	add_custom_type(
		"PFSceneryBarrel",
		"Node3D",
		preload("res://addons/physforge/scenery/pf_scenery_barrel.gd"),
		icon
	)
	add_custom_type(
		"PFKineticBall",
		"RigidBody3D",
		preload("res://addons/physforge/kinetic/pf_kinetic_ball.gd"),
		icon
	)
	add_custom_type(
		"PFTrackRail",
		"Path3D",
		preload("res://addons/physforge/kinetic/pf_track_rail.gd"),
		icon
	)
	add_custom_type(
		"PFBumper",
		"StaticBody3D",
		preload("res://addons/physforge/kinetic/pf_bumper.gd"),
		icon
	)
	add_custom_type(
		"PFFlipper",
		"AnimatableBody3D",
		preload("res://addons/physforge/kinetic/pf_flipper.gd"),
		icon
	)
	add_custom_type(
		"PFPlunger",
		"AnimatableBody3D",
		preload("res://addons/physforge/kinetic/pf_plunger.gd"),
		icon
	)


func _exit_tree() -> void:
	remove_custom_type("PFContraptionAssembly")
	remove_custom_type("PFContraptionBlock")
	remove_custom_type("PFBreakableJoint")
	remove_custom_type("PFAntiStuck")
	remove_custom_type("PFDirector")
	remove_custom_type("PFCameraRig")
	remove_custom_type("PFLightingRig")
	remove_custom_type("PFTimeController")
	remove_custom_type("PFAudioRig")
	remove_custom_type("PFInputRecorder")
	remove_custom_type("PFSceneryWall")
	remove_custom_type("PFSceneryWatchtower")
	remove_custom_type("PFSceneryBarrel")
	remove_custom_type("PFKineticBall")
	remove_custom_type("PFTrackRail")
	remove_custom_type("PFBumper")
	remove_custom_type("PFFlipper")
	remove_custom_type("PFPlunger")
