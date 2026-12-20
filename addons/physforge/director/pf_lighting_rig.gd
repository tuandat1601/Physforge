@tool
class_name PFLightingRig
extends Node3D

## Manages scene WorldEnvironment and Key DirectionalLight3D via PFLightingPreset resources.
## Annotated with @tool so designers can preview presets live in the Godot Editor Inspector!

signal lighting_changed(index: int, preset: PFLightingPreset)

@export var world_environment_path: NodePath
@export var sun_light_path: NodePath
@export var presets: Array[PFLightingPreset] = []
var _active_preset_index: int = 0
@export var active_preset_index: int = 0:
	get:
		return _active_preset_index
	set(value):
		_active_preset_index = value
		if is_inside_tree():
			apply_preset(_active_preset_index)

var _world_env: WorldEnvironment = null
var _sun_light: DirectionalLight3D = null


func _ready() -> void:
	_resolve_nodes()
	if presets.is_empty():
		presets = create_default_presets()
	apply_preset(clampi(active_preset_index, 0, presets.size() - 1))


func _resolve_nodes() -> void:
	if not world_environment_path.is_empty():
		_world_env = get_node_or_null(world_environment_path) as WorldEnvironment
	if not sun_light_path.is_empty():
		_sun_light = get_node_or_null(sun_light_path) as DirectionalLight3D


static func create_default_presets() -> Array[PFLightingPreset]:
	var list: Array[PFLightingPreset] = []

	# 0. Studio Daylight (clean, clear for building & daytime physics)
	var day := PFLightingPreset.new()
	day.preset_name = "Studio Daylight"
	day.sun_rotation_deg = Vector3(-42.0, -32.0, 0.0)
	day.sun_color = Color(1.0, 0.97, 0.92)
	day.sun_energy = 1.3
	day.sky_top_color = Color(0.24, 0.48, 0.78)
	day.sky_horizon_color = Color(0.72, 0.82, 0.92)
	day.fog_enabled = false
	day.exposure = 1.05
	list.append(day)

	# 1. Golden Hour (warm cinematic sunset, long dramatic shadows)
	var golden := PFLightingPreset.new()
	golden.preset_name = "Golden Hour"
	golden.sun_rotation_deg = Vector3(-16.0, -52.0, 0.0)
	golden.sun_color = Color(1.0, 0.68, 0.36)
	golden.sun_energy = 1.85
	golden.sky_top_color = Color(0.18, 0.24, 0.44)
	golden.sky_horizon_color = Color(0.95, 0.56, 0.30)
	golden.ground_horizon_color = Color(0.55, 0.38, 0.26)
	golden.ambient_energy = 0.85
	golden.fog_enabled = true
	golden.fog_color = Color(0.88, 0.62, 0.42)
	golden.fog_density = 0.007
	golden.glow_intensity = 0.75
	golden.contrast = 1.12
	golden.saturation = 1.16
	list.append(golden)

	# 2. Dramatic Siege (moody overcast, thick battle haze, explosions pop)
	var siege := PFLightingPreset.new()
	siege.preset_name = "Dramatic Siege"
	siege.sun_rotation_deg = Vector3(-28.0, 25.0, 0.0)
	siege.sun_color = Color(0.76, 0.82, 0.92)
	siege.sun_energy = 0.85
	siege.sky_top_color = Color(0.14, 0.17, 0.22)
	siege.sky_horizon_color = Color(0.38, 0.42, 0.48)
	siege.ground_bottom_color = Color(0.10, 0.11, 0.13)
	siege.ground_horizon_color = Color(0.28, 0.30, 0.34)
	siege.ambient_energy = 0.7
	siege.fog_enabled = true
	siege.fog_color = Color(0.36, 0.40, 0.46)
	siege.fog_density = 0.015
	siege.glow_intensity = 0.95
	siege.exposure = 1.0
	siege.contrast = 1.18
	siege.saturation = 0.88
	list.append(siege)

	# 3. Night Action (high-contrast moonlight so headlights & flames shine)
	var night := PFLightingPreset.new()
	night.preset_name = "Night Action"
	night.sun_rotation_deg = Vector3(-35.0, 145.0, 0.0)
	night.sun_color = Color(0.45, 0.60, 0.95)
	night.sun_energy = 0.45
	night.sky_top_color = Color(0.03, 0.05, 0.11)
	night.sky_horizon_color = Color(0.09, 0.14, 0.24)
	night.ground_bottom_color = Color(0.02, 0.03, 0.05)
	night.ground_horizon_color = Color(0.06, 0.08, 0.14)
	night.ambient_energy = 0.4
	night.fog_enabled = true
	night.fog_color = Color(0.07, 0.10, 0.18)
	night.fog_density = 0.012
	night.glow_intensity = 1.2
	night.exposure = 1.05
	night.contrast = 1.22
	night.saturation = 1.12
	list.append(night)

	return list


func get_active_preset() -> PFLightingPreset:
	if presets.is_empty():
		return null
	return presets[clampi(active_preset_index, 0, presets.size() - 1)]


func apply_preset(index: int) -> void:
	_resolve_nodes()
	if presets.is_empty():
		return

	_active_preset_index = posmod(index, presets.size())
	var p := presets[_active_preset_index]

	if _sun_light != null:
		_sun_light.rotation_degrees = p.sun_rotation_deg
		_sun_light.light_color = p.sun_color
		_sun_light.light_energy = p.sun_energy

	if _world_env != null and _world_env.environment != null:
		var env := _world_env.environment
		env.tonemap_mode = Environment.TONE_MAPPER_ACES
		env.tonemap_exposure = p.exposure
		env.ambient_light_energy = p.ambient_energy
		env.fog_enabled = p.fog_enabled
		env.fog_light_color = p.fog_color
		env.fog_density = p.fog_density
		env.glow_enabled = p.glow_enabled
		env.glow_intensity = p.glow_intensity
		env.adjustment_enabled = true
		env.adjustment_contrast = p.contrast
		env.adjustment_saturation = p.saturation

		if env.sky != null and env.sky.sky_material is ProceduralSkyMaterial:
			var sky_mat := env.sky.sky_material as ProceduralSkyMaterial
			sky_mat.sky_top_color = p.sky_top_color
			sky_mat.sky_horizon_color = p.sky_horizon_color
			sky_mat.ground_bottom_color = p.ground_bottom_color
			sky_mat.ground_horizon_color = p.ground_horizon_color

	lighting_changed.emit(_active_preset_index, p)


func cycle_preset() -> void:
	apply_preset(active_preset_index + 1)
