class_name PFLightingPreset
extends Resource

## Data-driven lighting & color grading mood preset.
## Editable directly in the Godot Inspector or generated from reference video lighting analysis.

@export_group("Identity")
@export var preset_name: String = "Studio Daylight"

@export_group("Sun / Key Light")
@export var sun_rotation_deg: Vector3 = Vector3(-42.0, -35.0, 0.0)
@export var sun_color: Color = Color(1.0, 0.96, 0.90)
@export_range(0.0, 5.0, 0.05) var sun_energy: float = 1.25

@export_group("Sky & Ambient")
@export var sky_top_color: Color = Color(0.24, 0.48, 0.78)
@export var sky_horizon_color: Color = Color(0.72, 0.82, 0.92)
@export var ground_bottom_color: Color = Color(0.20, 0.22, 0.24)
@export var ground_horizon_color: Color = Color(0.55, 0.60, 0.65)
@export_range(0.0, 3.0, 0.05) var ambient_energy: float = 1.0

@export_group("Fog & Atmosphere")
@export var fog_enabled: bool = false
@export var fog_color: Color = Color(0.68, 0.75, 0.84)
@export_range(0.0, 0.08, 0.001) var fog_density: float = 0.008

@export_group("Tonemap & Cinema Look")
@export var glow_enabled: bool = true
@export_range(0.0, 2.0, 0.05) var glow_intensity: float = 0.55
@export_range(0.5, 2.5, 0.05) var exposure: float = 1.05
@export_range(0.5, 1.8, 0.02) var contrast: float = 1.06
@export_range(0.4, 1.8, 0.02) var saturation: float = 1.08
