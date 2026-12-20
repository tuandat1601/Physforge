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
signal auto_slow_mo_changed(enabled: bool)
signal recorder_state_changed(state_name: String, has_recording: bool)

@export_group("Scene Wiring")
@export var assembly_path: NodePath
@export var world_environment_path: NodePath
@export var sun_light_path: NodePath

@export_group("Director Effects (Toggleable in Inspector)")
@export var enable_auto_slow_mo: bool = true
@export_range(0.0, 1.0, 0.05) var auto_slow_mo_min_intensity: float = 0.65
@export var enable_camera_shake: bool = true
@export var enable_debris_vfx: bool = true
@export var enable_cinema_audio: bool = true
@export_range(0.1, 2.0, 0.05) var impact_shake_scale: float = 1.0

@export_group("Custom Presets (Leave empty to use built-in defaults)")
@export var custom_shots: Array[PFCameraShot] = []
@export var custom_lighting_presets: Array[PFLightingPreset] = []

@export_group("Replay & Movie Maker")
@export var replay_file_path: String = "user://physforge_replay.json"
@export var auto_save_replay: bool = true
@export var auto_replay_in_movie_maker: bool = true

var assembly: PFContraptionAssembly = null
var camera_rig: PFCameraRig = null
var lighting_rig: PFLightingRig = null
var time_controller: PFTimeController = null
var cinema_vfx: PFCinemaVFX = null
var aspect_overlay: PFAspectOverlay = null
var audio_rig: PFAudioRig = null
var input_recorder: PFInputRecorder = null

var _vfx_cooldown: float = 0.0
var _pending_replay_start: bool = false
var _pending_record_start: bool = false


func _ready() -> void:
	add_to_group("pf_directors")
	assembly = get_node_or_null(assembly_path) as PFContraptionAssembly

	_setup_subsystems()

	if assembly != null:
		assembly.mode_changed.connect(_on_assembly_mode_changed)
		assembly.joint_snapped.connect(_on_joint_snapped)
		_on_assembly_mode_changed(assembly.is_simulating)

	if input_recorder != null and not replay_file_path.is_empty():
		if input_recorder.load_from_file(replay_file_path):
			recorder_state_changed.emit(input_recorder.get_mode_name(), true)
			if OS.has_feature("movie") and auto_replay_in_movie_maker:
				call_deferred("play_replay")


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

	# 6. Pooled Cinema Audio Rig (Auto Slow-Mo Pitch)
	audio_rig = PFAudioRig.new()
	audio_rig.name = "PFAudioRig"
	audio_rig.enabled = enable_cinema_audio
	add_child(audio_rig)

	# 7. Deterministic Input Recorder & Replayer
	input_recorder = PFInputRecorder.new()
	input_recorder.name = "PFInputRecorder"
	add_child(input_recorder)
	input_recorder.mode_changed.connect(func(mode_name: String):
		recorder_state_changed.emit(mode_name, input_recorder.has_recording())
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
			elif key_ev.keycode == KEY_F6:
				toggle_recording()
			elif key_ev.keycode == KEY_F7:
				play_replay()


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


func toggle_auto_slow_mo() -> void:
	enable_auto_slow_mo = not enable_auto_slow_mo
	if not enable_auto_slow_mo and time_controller != null:
		time_controller.reset_time()
	auto_slow_mo_changed.emit(enable_auto_slow_mo)


func toggle_recording() -> void:
	if input_recorder == null or assembly == null:
		return
	if input_recorder.mode == PFInputRecorder.Mode.RECORDING:
		input_recorder.stop()
		_maybe_save_replay()
		if assembly.is_simulating:
			assembly.stop_simulation_and_reset()
		return

	input_recorder.stop()
	_pending_record_start = true
	_pending_replay_start = false
	_restart_simulation_cleanly()


func play_replay() -> void:
	if input_recorder == null or assembly == null or not input_recorder.has_recording():
		return
	input_recorder.stop()
	_pending_replay_start = true
	_pending_record_start = false
	_restart_simulation_cleanly()


func _restart_simulation_cleanly() -> void:
	if assembly == null:
		return
	if assembly.is_simulating:
		assembly.stop_simulation_and_reset()
	_rebuild_destructible_props()
	# Defer start_simulation by one frame so queued-free old blocks/bricks are purged
	# before Jolt activates physics for the fresh instances (prevents ghost collisions).
	assembly.call_deferred("start_simulation")


func _maybe_save_replay() -> void:
	if auto_save_replay and input_recorder != null and input_recorder.has_recording() and not replay_file_path.is_empty():
		input_recorder.save_to_file(replay_file_path)


func _rebuild_destructible_props() -> void:
	if is_inside_tree():
		get_tree().call_group("pf_destructible_props", "rebuild")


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

	if enable_cinema_audio and audio_rig != null:
		audio_rig.enabled = enable_cinema_audio
		audio_rig.play_impact(world_pos, intensity, trigger_slow_mo and intensity >= 0.85)

	if trigger_slow_mo and enable_auto_slow_mo and intensity >= auto_slow_mo_min_intensity and time_controller != null:
		time_controller.trigger_auto_slow_mo()


func notify_cannon_fire(world_pos: Vector3) -> void:
	if enable_camera_shake and camera_rig != null:
		camera_rig.add_shake(clampf(0.32 * impact_shake_scale, 0.0, 1.0))
	if enable_cinema_audio and audio_rig != null:
		audio_rig.enabled = enable_cinema_audio
		audio_rig.play_cannon(world_pos)


func notify_thruster_active(world_pos: Vector3, active: bool) -> void:
	if audio_rig != null:
		audio_rig.enabled = enable_cinema_audio
		audio_rig.update_thruster(world_pos, active)


func _on_joint_snapped(world_pos: Vector3) -> void:
	notify_impact(world_pos, 0.35, false)


func _on_assembly_mode_changed(simulating: bool) -> void:
	if camera_rig != null:
		camera_rig.set_free_orbit_mode(not simulating)
	if simulating:
		if _pending_record_start and input_recorder != null and assembly != null:
			_pending_record_start = false
			input_recorder.start_recording(assembly.control_bus)
		elif _pending_replay_start and input_recorder != null and assembly != null:
			_pending_replay_start = false
			input_recorder.start_replay(assembly.control_bus)
	else:
		_pending_record_start = false
		_pending_replay_start = false
		if input_recorder != null:
			var was_recording := input_recorder.mode == PFInputRecorder.Mode.RECORDING
			input_recorder.stop()
			if was_recording:
				_maybe_save_replay()
		if audio_rig != null:
			audio_rig.stop_continuous_sfx()
		if time_controller != null:
			time_controller.reset_time()
