class_name PFDirector
extends Node3D

## Central orchestrator for PhysForge's cinematic & game-juice systems.
## Drop into any Godot 4 game or film scene to get:
## - Data-driven Multi-Camera shots (PFCameraRig)
## - Live-editable Lighting moods (PFLightingRig)
## - Auto & Manual Slow-Motion (PFTimeController)
## - Pooled debris VFX (PFCinemaVFX) & Aspect Framing (PFAspectOverlay)

signal shot_changed(shot_name: String)
signal lighting_changed(preset_name: String)
signal aspect_changed(mode_name: String)

@export_group("Scene Wiring")
@export var assembly_path: NodePath
@export var world_environment_path: NodePath
@export var sun_light_path: NodePath

@export_group("Director Effects (Toggleable in Inspector)")
@export var enable_auto_slow_mo: bool = true
@export var enable_camera_shake: bool = true
@export var enable_debris_vfx: bool = true
@export_range(0.1, 2.0, 0.05) var impact_shake_scale: float = 1.0

@export_group("Custom Presets (Leave empty to use built-in defaults)")
@export var custom_shots: Array[PFCameraShot] = []
@export var custom_lighting_presets: Array[PFLightingPreset] = []

var assembly: PFContraptionAssembly = null
var camera_rig: PFCameraRig = null
var lighting_rig: PFLightingRig = null
var time_controller: PFTimeController = null
var cinema_vfx: PFCinemaVFX = null
var aspect_overlay: PFAspectOverlay = null

var _vfx_cooldown: float = 0.0


func _ready() -> void:
	add_to_group("pf_directors")
	assembly = get_node_or_null(assembly_path) as PFContraptionAssembly

	_setup_subsystems()

	if assembly != null:
		assembly.mode_changed.connect(_on_assembly_mode_changed)
		assembly.joint_snapped.connect(_on_joint_snapped)
		_on_assembly_mode_changed(assembly.is_simulating)


func _setup_subsystems() -> void:
	# 1. Camera Rig
	camera_rig = PFCameraRig.new()
	camera_rig.name = "PFCameraRig"
	if not custom_shots.is_empty():
		camera_rig.shots = custom_shots
	add_child(camera_rig)
	camera_rig.shot_changed.connect(func(_idx: int, s: PFCameraShot):
		shot_changed.emit(s.shot_name)
	)

	# 2. Lighting Rig
	lighting_rig = PFLightingRig.new()
	lighting_rig.name = "PFLightingRig"
	if not custom_lighting_presets.is_empty():
		lighting_rig.presets = custom_lighting_presets
	add_child(lighting_rig)
	if not world_environment_path.is_empty():
		var env_node := get_node_or_null(world_environment_path)
		if env_node != null:
			lighting_rig.world_environment_path = lighting_rig.get_path_to(env_node)
	if not sun_light_path.is_empty():
		var sun_node := get_node_or_null(sun_light_path)
		if sun_node != null:
			lighting_rig.sun_light_path = lighting_rig.get_path_to(sun_node)
	lighting_rig.apply_preset(0)
	lighting_rig.lighting_changed.connect(func(_idx: int, p: PFLightingPreset):
		lighting_changed.emit(p.preset_name)
	)

	# 3. Time Controller (Slow-Mo)
	time_controller = PFTimeController.new()
	time_controller.name = "PFTimeController"
	add_child(time_controller)

	# 4. Pooled Cinema VFX
	cinema_vfx = PFCinemaVFX.new()
	cinema_vfx.name = "PFCinemaVFX"
	add_child(cinema_vfx)

	# 5. Aspect Ratio Framing Overlay
	aspect_overlay = PFAspectOverlay.new()
	aspect_overlay.name = "PFAspectOverlay"
	add_child(aspect_overlay)
	aspect_overlay.aspect_mode_changed.connect(func(mode_name: String):
		aspect_changed.emit(mode_name)
	)


func _process(delta: float) -> void:
	var unscaled_delta := delta / maxf(Engine.time_scale, 0.05)
	_vfx_cooldown = maxf(0.0, _vfx_cooldown - unscaled_delta)

	if assembly != null and camera_rig != null:
		camera_rig.fallback_focus_point = assembly.global_position + Vector3(0.0, assembly.spawn_elevation, 0.0)
		var core := assembly.get_core_block()
		if is_instance_valid(core):
			camera_rig.subject_node = core


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.keycode == KEY_TAB:
			if time_controller != null:
				time_controller.set_manual_slow_mo(key_ev.pressed)
		elif key_ev.pressed:
			if key_ev.keycode == KEY_C:
				cycle_shot()
			elif key_ev.keycode == KEY_L:
				cycle_lighting()
			elif key_ev.keycode == KEY_V:
				cycle_aspect_guide()


## Public API (callable from UI, hotkeys, or AnimationPlayer movie timelines)
func cycle_shot() -> void:
	if camera_rig != null:
		camera_rig.cycle_shot()


func set_shot(index: int, force_cut: bool = false) -> void:
	if camera_rig != null:
		camera_rig.set_shot(index, force_cut)


func cycle_lighting() -> void:
	if lighting_rig != null:
		lighting_rig.cycle_preset()


func set_lighting(index: int) -> void:
	if lighting_rig != null:
		lighting_rig.apply_preset(index)


func cycle_aspect_guide() -> void:
	if aspect_overlay != null:
		aspect_overlay.cycle_aspect_mode()


func get_active_camera() -> Camera3D:
	return camera_rig.camera if camera_rig != null else null


func get_current_shot_name() -> String:
	var s := camera_rig.get_active_shot() if camera_rig != null else null
	return s.shot_name if s != null else "Default"


func get_current_lighting_name() -> String:
	var p := lighting_rig.get_active_preset() if lighting_rig != null else null
	return p.preset_name if p != null else "Default"


func get_current_aspect_name() -> String:
	return aspect_overlay.get_mode_name() if aspect_overlay != null else "16:9 Full"


## Decoupled impact notification hook (called via group "pf_directors" by bombs & walls)
func notify_impact(world_pos: Vector3, intensity: float = 0.6, trigger_slow_mo: bool = false) -> void:
	if enable_camera_shake and camera_rig != null:
		camera_rig.add_shake(clampf(intensity * impact_shake_scale, 0.0, 1.0))

	if enable_debris_vfx and cinema_vfx != null and _vfx_cooldown <= 0.0:
		cinema_vfx.spawn_debris_burst(world_pos, intensity)
		_vfx_cooldown = 0.04

	if trigger_slow_mo and enable_auto_slow_mo and time_controller != null:
		time_controller.trigger_auto_slow_mo()


func _on_joint_snapped(world_pos: Vector3) -> void:
	notify_impact(world_pos, 0.35, false)


func _on_assembly_mode_changed(simulating: bool) -> void:
	if camera_rig != null:
		camera_rig.set_free_orbit_mode(not simulating)
	if not simulating and time_controller != null:
		time_controller.reset_time()
