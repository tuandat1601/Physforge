extends Node3D

## Runtime Besiege-style builder controller for PFContraptionAssembly.
## Delegates camera control to PFDirector's PFCameraRig when present.
## Controls:
## - Build Mode:
##     Left Click        : Place selected block on hovered block face
##     Middle Click / Q  : Delete hovered block
##     Right Drag        : Orbit camera
##     Scroll Wheel      : Zoom
##     R                 : Rotate placement 90° around Y
##     1..6              : Select block type
## - Both Modes:
##     Space             : Toggle Build Mode <-> Simulate Mode (auto-resets on return)
##     F5 / F9           : Save / Load blueprint JSON

signal selected_block_changed(block_id: String)
signal status_message(text: String)

const BLUEPRINT_SAVE_PATH := "user://physforge_blueprint.json"

@export var assembly_path: NodePath
@export var wall_path: NodePath
@export var director_path: NodePath

var assembly: PFContraptionAssembly = null
var destructible_wall: Node3D = null
var director: PFDirector = null

var placeable_ids: Array[String] = []
var selected_block_id: String = "wood_frame"
var placement_rot_y_deg: float = 0.0

var _is_orbiting: bool = false
var _ghost_mesh: MeshInstance3D = null
var _ghost_mat: StandardMaterial3D = null
var _has_valid_hover: bool = false
var _hover_place_cell: Vector3i = Vector3i.ZERO
var _hover_existing_block: PFContraptionBlock = null


func _ready() -> void:
	assembly = get_node_or_null(assembly_path) as PFContraptionAssembly
	destructible_wall = get_node_or_null(wall_path)
	director = get_node_or_null(director_path) as PFDirector

	if assembly != null:
		placeable_ids = assembly.registry.get_placeable_ids()
		if not placeable_ids.is_empty():
			selected_block_id = placeable_ids[0]
		assembly.mode_changed.connect(_on_mode_changed)

	_create_ghost_preview()


func _create_ghost_preview() -> void:
	_ghost_mesh = MeshInstance3D.new()
	var box := BoxMesh.new()
	box.size = Vector3.ONE * 0.99
	_ghost_mesh.mesh = box

	_ghost_mat = StandardMaterial3D.new()
	_ghost_mat.albedo_color = Color(0.25, 0.95, 0.45, 0.42)
	_ghost_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_ghost_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	_ghost_mesh.material_override = _ghost_mat
	_ghost_mesh.visible = false
	add_child(_ghost_mesh)


func select_block(block_id: String) -> void:
	if block_id in placeable_ids:
		selected_block_id = block_id
		selected_block_changed.emit(selected_block_id)


func _unhandled_input(event: InputEvent) -> void:
	if assembly == null:
		return

	if event.is_action_pressed("pf_toggle_simulate"):
		assembly.toggle_simulation()
		return

	if event.is_action_pressed("pf_rotate") and not assembly.is_simulating:
		placement_rot_y_deg = fmod(placement_rot_y_deg + 90.0, 360.0)
		status_message.emit("Rotation: %d°" % int(placement_rot_y_deg))
		return

	if event is InputEventKey and event.pressed and not event.echo:
		var key_ev := event as InputEventKey
		if key_ev.keycode >= KEY_1 and key_ev.keycode <= KEY_9:
			var idx := key_ev.keycode - KEY_1
			if idx < placeable_ids.size():
				select_block(placeable_ids[idx])
		elif key_ev.keycode == KEY_Q and not assembly.is_simulating:
			_try_delete_hovered()
		elif key_ev.keycode == KEY_F5:
			save_blueprint()
		elif key_ev.keycode == KEY_F9:
			load_blueprint()

	if event is InputEventMouseButton:
		var mb := event as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_is_orbiting = mb.pressed
		elif mb.button_index == MOUSE_BUTTON_WHEEL_UP and mb.pressed:
			if director != null and director.camera_rig != null:
				director.camera_rig.free_distance = clampf(director.camera_rig.free_distance - 1.1, 4.0, 32.0)
		elif mb.button_index == MOUSE_BUTTON_WHEEL_DOWN and mb.pressed:
			if director != null and director.camera_rig != null:
				director.camera_rig.free_distance = clampf(director.camera_rig.free_distance + 1.1, 4.0, 32.0)
		elif mb.button_index == MOUSE_BUTTON_LEFT and mb.pressed and not assembly.is_simulating:
			_try_place_hovered()
		elif mb.button_index == MOUSE_BUTTON_MIDDLE and mb.pressed and not assembly.is_simulating:
			_try_delete_hovered()

	elif event is InputEventMouseMotion and _is_orbiting:
		var mm := event as InputEventMouseMotion
		if director != null and director.camera_rig != null:
			director.camera_rig.free_yaw -= mm.relative.x * 0.007
			director.camera_rig.free_pitch = clampf(director.camera_rig.free_pitch - mm.relative.y * 0.007, -1.35, -0.05)


func _process(_delta: float) -> void:
	if assembly == null:
		return

	if assembly.is_simulating:
		_ghost_mesh.visible = false
	else:
		_update_build_hover()


func _update_build_hover() -> void:
	_has_valid_hover = false
	_hover_existing_block = null
	_ghost_mesh.visible = false

	var cam: Camera3D = director.get_active_camera() if director != null else get_viewport().get_camera_3d()
	if cam == null:
		return

	var mouse_pos := get_viewport().get_mouse_position()
	var ray_origin := cam.project_ray_origin(mouse_pos)
	var ray_dir := cam.project_ray_normal(mouse_pos)

	var space := get_world_3d().direct_space_state
	var query := PhysicsRayQueryParameters3D.create(ray_origin, ray_origin + ray_dir * 80.0)
	var hit := space.intersect_ray(query)
	if hit.is_empty():
		return

	var collider = hit.get("collider")
	if collider is PFContraptionBlock:
		var block := collider as PFContraptionBlock
		_hover_existing_block = block
		var normal: Vector3 = hit.get("normal", Vector3.UP)
		var local_normal := assembly.global_basis.inverse() * normal
		var step := _dominant_axis(local_normal)
		var candidate_cell := block.grid_pos + step

		if not assembly.has_block_at(candidate_cell):
			_has_valid_hover = true
			_hover_place_cell = candidate_cell
			_ghost_mesh.visible = true
			_ghost_mesh.global_position = assembly.to_global(assembly.grid_to_local(candidate_cell))
			_ghost_mesh.rotation_degrees = Vector3(0.0, placement_rot_y_deg, 0.0)


func _dominant_axis(v: Vector3) -> Vector3i:
	var ax := absf(v.x)
	var ay := absf(v.y)
	var az := absf(v.z)
	if ax >= ay and ax >= az:
		return Vector3i(1 if v.x > 0.0 else -1, 0, 0)
	if ay >= ax and ay >= az:
		return Vector3i(0, 1 if v.y > 0.0 else -1, 0)
	return Vector3i(0, 0, 1 if v.z > 0.0 else -1)


func _try_place_hovered() -> void:
	if not _has_valid_hover:
		return
	var placed := assembly.place_block(selected_block_id, _hover_place_cell, Vector3(0.0, placement_rot_y_deg, 0.0))
	if placed != null:
		status_message.emit("Placed %s at %s" % [selected_block_id, str(_hover_place_cell)])


func _try_delete_hovered() -> void:
	if _hover_existing_block == null:
		return
	var cell := _hover_existing_block.grid_pos
	if assembly.remove_block(cell):
		status_message.emit("Removed block at %s" % str(cell))


func _on_mode_changed(simulating: bool) -> void:
	if not simulating and destructible_wall != null and destructible_wall.has_method("rebuild_wall"):
		destructible_wall.rebuild_wall()
	status_message.emit("SIMULATE — WASD Drive | Shift Thrust | E Bomb | C Cam | L Light | Tab Slow-Mo" if simulating else "BUILD — Click block face to attach | Space to Simulate")


func save_blueprint() -> void:
	if assembly == null:
		return
	var err := assembly.save_blueprint_file(BLUEPRINT_SAVE_PATH)
	if err == OK:
		status_message.emit("Saved blueprint to %s" % BLUEPRINT_SAVE_PATH)
	else:
		status_message.emit("Failed to save blueprint (err=%d)" % err)


func load_blueprint() -> void:
	if assembly == null:
		return
	var err := assembly.load_blueprint_file(BLUEPRINT_SAVE_PATH)
	if err == OK:
		status_message.emit("Loaded blueprint from %s" % BLUEPRINT_SAVE_PATH)
	else:
		status_message.emit("No saved blueprint found yet (press F5 to save)")


func reset_starter_car() -> void:
	if assembly == null:
		return
	assembly.build_starter_car()
	if destructible_wall != null and destructible_wall.has_method("rebuild_wall"):
		destructible_wall.rebuild_wall()
	status_message.emit("Loaded Starter Siege Rover")
