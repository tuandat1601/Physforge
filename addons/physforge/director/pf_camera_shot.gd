class_name PFCameraShot
extends Resource

## Data-driven camera shot definition.
## Fully editable in the Godot Inspector or created from video-reference analysis.

enum ShotMode {
	FREE_ORBIT,     ## User orbits around target (Build Mode / free inspection)
	FOLLOW_CHASE,   ## Smoothly chases behind the contraption (-Z forward)
	STATIC_TRACK,   ## Fixed tripod position that pans/tilts to track the subject
	MOUNTED_POV,    ## Mounted directly on the contraption Core (action cam)
	ORBIT_HERO,     ## Slow cinematic hero orbit around target
}

enum TransitionMode {
	CUT,    ## Instant cinematic cut
	BLEND,  ## Smooth camera glide from previous shot
}

@export_group("Identity")
@export var shot_name: String = "Follow Chase"
@export var mode: ShotMode = ShotMode.FOLLOW_CHASE

@export_group("Lens & Framing")
@export_range(20.0, 110.0, 0.5) var fov: float = 62.0
@export var local_offset: Vector3 = Vector3(0.0, 4.2, 9.5)
@export var look_at_offset: Vector3 = Vector3(0.0, 1.0, -2.0)
@export var fixed_world_position: Vector3 = Vector3(7.5, 2.2, -13.5)

@export_group("Motion & Feel")
@export_range(0.5, 20.0, 0.5) var follow_smooth: float = 6.5
@export_range(0.5, 25.0, 0.5) var look_smooth: float = 10.0
@export_range(-2.0, 2.0, 0.05) var orbit_speed_rad: float = 0.28
@export_range(0.0, 1.0, 0.02) var handheld_intensity: float = 0.08
@export_range(0.0, 2.0, 0.05) var shake_multiplier: float = 1.0

@export_group("Depth of Field (Bokeh)")
@export var dof_enabled: bool = false
@export_range(2.0, 80.0, 0.5) var dof_far_distance: float = 28.0
@export_range(0.0, 0.25, 0.005) var dof_blur_amount: float = 0.04

@export_group("Transition")
@export var transition_mode: TransitionMode = TransitionMode.BLEND
@export_range(0.05, 3.0, 0.05) var blend_duration_sec: float = 0.45
