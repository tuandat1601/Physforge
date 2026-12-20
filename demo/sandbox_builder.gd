extends Node3D

## Runtime Besiege-style builder controller for PFContraptionAssembly.
## Build: L-Click Place | Q/Mid-Click Delete | R Rotate | M Mirror | Cmd/Ctrl+Z/Y Undo/Redo | 1..9,0 Block.
## Global: R-Drag Orbit | Scroll Zoom | Space Simulate/Reset | F5/F9 Save/Load Slot.

signal selected_block_changed(block_id: String)
signal mirror_mode_changed(enabled: bool)
signal blueprint_slot_changed(slot: int)
signal status_message(text: String)

const BLUEPRINT_SAVE_PATH := "user://physforge_blueprint.json"
const MAX_BLUEPRINT_SLOTS := 5
const MAX_UNDO_STEPS := 40

@export var assembly_path: NodePath
@export var wall_path: NodePath
@export var director_path: NodePath

var assembly: PFContraptionAssembly = null
var destructible_wall: Node3D = null
var director: PFDirector = null

var placeable_ids: Array[String] = []
var selected_block_id: String = "wood_frame"
var placement_rot_y_deg: float = 0.0
var mirror_x_enabled: bool = false
var active_blueprint_slot: int = 1

var _is_orbiting: bool = false
var _ghost_root: Node3D = null
var _mirror_ghost_root: Node3D = null
var _mirror_plane_guide: MeshInstance3D = null
var _has_valid_hover: bool = false
var _hover_place_cell: Vector3i = Vector3i.ZERO
var _hover_existing_block: PFContraptionBlock = null

var _undo_stack: Array[Dictionary] = []
var _redo_stack: Array[Dictionary] = []


func _ready() -> void:
	assembly = get_node_or_null(assembly_path) as PFContraptionAssembly
	destructible_wall = get_node_or_null(wall_path)
	director = get_node_or_null(director_path) as PFDirector

	if assembly != null:
		placeable_ids = assembly.registry.get_placeable_ids()
		if not placeable_ids.is_empty():
			selected_block_id = placeable_ids[0]
		assembly.mode_changed.connect(_on_mode_changed)

	_rebuild_ghost_previews()
	_create_mirror_plane_guide()


func _create_mirror_plane_guide() -> void:
	_mirror_plane_guide = MeshInstance3D.new()
	_mirror_plane_guide.name = "MirrorAxisGuide"
	var quad := BoxMesh.new()
	quad.size = Vector3(0.06, 0.04, 14.0)
	_mirror_plane_guide.mesh = quad
	var mat := StandardMaterial3D.new()
	mat.albedo_color = Color(0.2, 0.85, 1.0, 0.78)
	mat.emission_enabled = true
	mat.emission = Color(0.2, 0.85, 1.0)
	mat.emission_energy_multiplier = 2.0
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	_mirror_plane_guide.material_override = mat
	_mirror_plane_guide.visible = false
	add_child(_mirror_plane_guide)


func _rebuild_ghost_previews() -> void:
	if is_instance_valid(_ghost_root):
		_ghost_root.queue_free()
	if is_instance_valid(_mirror_ghost_root):
		_mirror_ghost_root.queue_free()

	_ghost_root = _create_ghost_node(selected_block_id, Color(0.25, 0.95, 0.45, 0.45))
	_ghost_root.visible = false
	add_child(_ghost_root)

	_mirror_ghost_root = _create_ghost_node(selected_block_id, Color(0.25, 0.80, 1.0, 0.42))
	_mirror_ghost_root.visible = false
	add_child(_mirror_ghost_root)


func _create_ghost_node(block_id: String, tint: Color) -> Node3D:
	var root := Node3D.new()
	var mat := StandardMaterial3D.new()
	mat.albedo_color = tint
	mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED

	var created_visual := false
	if assembly != null:
		var tmp := assembly.registry.instantiate_block(block_id)
		if tmp != null:
			var visual := tmp.get_node_or_null("VisualRoot")
			if visual != null:
				tmp.remove_child(visual)
				root.add_child(visual)
				_apply_ghost_material_recursive(visual, mat)
				created_visual = true
			tmp.free()

	if not created_visual:
		var fallback := MeshInstance3D.new()
		var box := BoxMesh.new()
		box.size = Vector3.ONE * 0.98
		fallback.mesh = box
		fallback.material_override = mat
		root.add_child(fallback)

	# Forward (-Z) orientation chevron on top of the ghost preview
	var arrow := MeshInstance3D.new()
	var prism := PrismMesh.new()
	prism.size = Vector3(0.36, 0.42, 0.06)
	arrow.mesh = prism
	arrow.position = Vector3(0.0, 0.56, -0.18)
	arrow.rotation_degrees = Vector3(-90.0, 0.0, 0.0)
	var arrow_mat := StandardMaterial3D.new()
	arrow_mat.albedo_color = Color(1.0, 0.95, 0.25, 0.9)
	arrow_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	arrow_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	arrow.material_override = arrow_mat
	root.add_child(arrow)

	return root


func _apply_ghost_material_recursive(node: Node, mat: Material) -> void:
	if node is MeshInstance3D:
		(node as MeshInstance3D).material_override = mat
	for child in node.get_children():
		_apply_ghost_material_recursive(child, mat)


func select_block(block_id: String) -> void:
	if block_id in placeable_ids:
		selected_block_id = block_id
		_rebuild_ghost_previews()
		selected_block_changed.emit(selected_block_id)


func toggle_mirror_mode() -> void:
	mirror_x_enabled = not mirror_x_enabled
	_update_mirror_guide_visibility()
	mirror_mode_changed.emit(mirror_x_enabled)
	status_message.emit("Mirror X Symmetry: %s (hover left/right of center)" % ("ON" if mirror_x_enabled else "OFF"))


func _update_mirror_guide_visibility() -> void:
	if not is_instance_valid(_mirror_plane_guide) or assembly == null:
		return
	_mirror_plane_guide.visible = mirror_x_enabled and not assembly.is_simulating
	_mirror_plane_guide.global_position = assembly.global_position + Vector3(0.0, 0.06, 0.0)


func undo() -> void:
	if assembly == null or assembly.is_simulating or _undo_stack.is_empty():
		return
	_redo_stack.append(assembly.to_blueprint())
	var prev_bp: Dictionary = _undo_stack.pop_back()
	assembly.from_blueprint(prev_bp)
	status_message.emit("Undo (%d left)" % _undo_stack.size())


func redo() -> void:
	if assembly == null or assembly.is_simulating or _redo_stack.is_empty():
		return
	_undo_stack.append(assembly.to_blueprint())
	var next_bp: Dictionary = _redo_stack.pop_back()
	assembly.from_blueprint(next_bp)
	status_message.emit("Redo (%d left)" % _redo_stack.size())


func _push_undo_snapshot() -> void:
	if assembly == null:
		return
	_undo_stack.append(assembly.to_blueprint())
	if _undo_stack.size() > MAX_UNDO_STEPS:
		_undo_stack.pop_front()
	_redo_stack.clear()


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
		if key_ev.is_command_or_control_pressed() and not assembly.is_simulating:
			if key_ev.keycode == KEY_Z:
				if key_ev.shift_pressed:
					redo()
				else:
					undo()
				return
			elif key_ev.keycode == KEY_Y:
				redo()
				return

		if key_ev.keycode >= KEY_1 and key_ev.keycode <= KEY_9:
			var idx := key_ev.keycode - KEY_1
			if idx < placeable_ids.size():
				select_block(placeable_ids[idx])
		elif key_ev.keycode == KEY_0:
			if placeable_ids.size() >= 10:
				select_block(placeable_ids[9])
		elif key_ev.keycode == KEY_M and not assembly.is_simulating:
			toggle_mirror_mode()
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
		if is_instance_valid(_ghost_root):
			_ghost_root.visible = false
		if is_instance_valid(_mirror_ghost_root):
			_mirror_ghost_root.visible = false
	else:
		_update_build_hover()


func _update_build_hover() -> void:
	_has_valid_hover = false
	_hover_existing_block = null
	if is_instance_valid(_ghost_root):
		_ghost_root.visible = false
	if is_instance_valid(_mirror_ghost_root):
		_mirror_ghost_root.visible = false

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
			_ghost_root.visible = true
			_ghost_root.global_position = assembly.to_global(assembly.grid_to_local(candidate_cell))
			_ghost_root.rotation_degrees = Vector3(0.0, placement_rot_y_deg, 0.0)

			if mirror_x_enabled and candidate_cell.x != 0:
				var mirror_cell := Vector3i(-candidate_cell.x, candidate_cell.y, candidate_cell.z)
				if not assembly.has_block_at(mirror_cell):
					_mirror_ghost_root.visible = true
					_mirror_ghost_root.global_position = assembly.to_global(assembly.grid_to_local(mirror_cell))
					_mirror_ghost_root.rotation_degrees = Vector3(0.0, _get_mirrored_rot_y(selected_block_id, placement_rot_y_deg), 0.0)


func _get_mirrored_rot_y(block_id: String, rot_y: float) -> float:
	if block_id == "motor_wheel":
		return fposmod(180.0 - rot_y, 360.0)
	return fposmod(-rot_y, 360.0)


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
	_push_undo_snapshot()
	var placed := assembly.place_block(selected_block_id, _hover_place_cell, Vector3(0.0, placement_rot_y_deg, 0.0))
	var placed_mirror := false
	if placed != null and mirror_x_enabled and _hover_place_cell.x != 0:
		var mirror_cell := Vector3i(-_hover_place_cell.x, _hover_place_cell.y, _hover_place_cell.z)
		if not assembly.has_block_at(mirror_cell):
			var mirror_rot := Vector3(0.0, _get_mirrored_rot_y(selected_block_id, placement_rot_y_deg), 0.0)
			placed_mirror = assembly.place_block(selected_block_id, mirror_cell, mirror_rot) != null
	if placed != null:
		if placed_mirror:
			status_message.emit("Placed %s + Mirror at %s" % [selected_block_id, str(_hover_place_cell)])
		else:
			status_message.emit("Placed %s at %s" % [selected_block_id, str(_hover_place_cell)])


func _try_delete_hovered() -> void:
	if _hover_existing_block == null:
		return
	var cell := _hover_existing_block.grid_pos
	if _hover_existing_block.definition != null and _hover_existing_block.definition.is_core:
		return
	_push_undo_snapshot()
	var removed := assembly.remove_block(cell)
	if removed and mirror_x_enabled and cell.x != 0:
		assembly.remove_block(Vector3i(-cell.x, cell.y, cell.z))
	if removed:
		status_message.emit("Removed block at %s" % str(cell))


func _on_mode_changed(simulating: bool) -> void:
	_update_mirror_guide_visibility()
	if not simulating:
		get_tree().call_group("pf_destructible_props", "rebuild")
		if destructible_wall != null and destructible_wall.has_method("rebuild_wall"):
			destructible_wall.rebuild_wall()
	status_message.emit("SIMULATE — WASD Drive | Shift Thrust | F Cannon | G Piston | J/K Hinge | E Bomb | C Cam" if simulating else "BUILD — L-Click Place | Q Delete | R Rotate | M Mirror | Cmd/Ctrl+Z Undo | Space Simulate")


func get_blueprint_path() -> String:
	return "user://physforge_blueprint_slot_%d.json" % active_blueprint_slot


func cycle_blueprint_slot() -> void:
	active_blueprint_slot = (active_blueprint_slot % MAX_BLUEPRINT_SLOTS) + 1
	blueprint_slot_changed.emit(active_blueprint_slot)
	status_message.emit("Active Blueprint Slot: %d (F5 Save / F9 Load)" % active_blueprint_slot)


func save_blueprint() -> void:
	if assembly == null:
		return
	var path := get_blueprint_path()
	var err := assembly.save_blueprint_file(path)
	if err == OK:
		status_message.emit("Saved Slot %d blueprint (%s)" % [active_blueprint_slot, path])
	else:
		status_message.emit("Failed to save Slot %d (err=%d)" % [active_blueprint_slot, err])


func load_blueprint() -> void:
	if assembly == null:
		return
	if not assembly.is_simulating:
		_push_undo_snapshot()
	var path := get_blueprint_path()
	if not FileAccess.file_exists(path) and active_blueprint_slot == 1 and FileAccess.file_exists(BLUEPRINT_SAVE_PATH):
		path = BLUEPRINT_SAVE_PATH
	var err := assembly.load_blueprint_file(path)
	if err == OK:
		status_message.emit("Loaded Slot %d blueprint (%s)" % [active_blueprint_slot, path])
	else:
		status_message.emit("Slot %d is empty (press F5 to save)" % active_blueprint_slot)


func reset_starter_car() -> void:
	if assembly == null:
		return
	if not assembly.is_simulating:
		_push_undo_snapshot()
	assembly.build_starter_car()
	get_tree().call_group("pf_destructible_props", "rebuild")
	if destructible_wall != null and destructible_wall.has_method("rebuild_wall"):
		destructible_wall.rebuild_wall()
	status_message.emit("Loaded Starter Siege Rover")
