extends CanvasLayer

## Clean HUD for the PhysForge Sandbox & Director Demo.
## Automatically hides during Godot Movie Maker recordings so exported clips stay clean.

@export var assembly_path: NodePath
@export var builder_path: NodePath
@export var director_path: NodePath

var _assembly: PFContraptionAssembly = null
var _builder: Node = null
var _director: PFDirector = null

var _mode_label: Label = null
var _stats_label: Label = null
var _status_label: Label = null
var _sim_button: Button = null
var _mirror_button: Button = null
var _slot_button: Button = null
var _cam_button: Button = null
var _light_button: Button = null
var _aspect_button: Button = null
var _slowmo_button: Button = null
var _rec_button: Button = null
var _replay_button: Button = null
var _palette_buttons: Dictionary = {}


func _ready() -> void:
	if OS.has_feature("movie"):
		visible = false
		return

	_assembly = get_node_or_null(assembly_path) as PFContraptionAssembly
	_builder = get_node_or_null(builder_path)
	_director = get_node_or_null(director_path) as PFDirector

	_build_ui()

	if _assembly != null:
		_assembly.mode_changed.connect(_on_mode_changed)
		_assembly.contraption_modified.connect(_on_stats_updated)
		_assembly.joint_count_changed.connect(_on_stats_updated)
		_on_mode_changed(_assembly.is_simulating)
		_on_stats_updated(0)

	if _builder != null:
		if _builder.has_signal("selected_block_changed"):
			_builder.selected_block_changed.connect(_on_selected_block_changed)
		if _builder.has_signal("mirror_mode_changed"):
			_builder.mirror_mode_changed.connect(_on_mirror_mode_changed)
		if _builder.has_signal("blueprint_slot_changed"):
			_builder.blueprint_slot_changed.connect(_on_blueprint_slot_changed)
		if _builder.has_signal("status_message"):
			_builder.status_message.connect(_on_status_message)

	if _director != null:
		_director.shot_changed.connect(_on_shot_changed)
		_director.lighting_changed.connect(_on_lighting_changed)
		_director.aspect_changed.connect(_on_aspect_changed)
		_director.auto_slow_mo_changed.connect(_on_auto_slow_mo_changed)
		_director.recorder_state_changed.connect(_on_recorder_state_changed)
		_on_shot_changed(_director.get_current_shot_name())
		_on_lighting_changed(_director.get_current_lighting_name())
		_on_aspect_changed(_director.get_current_aspect_name())
		_on_auto_slow_mo_changed(_director.enable_auto_slow_mo)
		_on_recorder_state_changed("IDLE", false)


func _build_ui() -> void:
	# Top-left status panel
	var top_panel := PanelContainer.new()
	top_panel.position = Vector2(16, 16)
	add_child(top_panel)

	var top_vbox := VBoxContainer.new()
	top_panel.add_child(top_vbox)

	_mode_label = Label.new()
	_mode_label.text = "MODE: BUILD"
	_mode_label.add_theme_font_size_override("font_size", 20)
	top_vbox.add_child(_mode_label)

	_stats_label = Label.new()
	_stats_label.text = "Blocks: 0 | Active Joints: 0"
	top_vbox.add_child(_stats_label)

	_status_label = Label.new()
	_status_label.text = "Press SPACE to Simulate — C: Cam | L: Light | V: 9:16 Frame | Tab: Slow-Mo"
	_status_label.modulate = Color(0.85, 0.92, 1.0)
	top_vbox.add_child(_status_label)

	# Top-right stacked toolbars (Row 1: Sim/Blueprint, Row 2: Director Cinema Controls)
	var right_vbox := VBoxContainer.new()
	right_vbox.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	right_vbox.offset_left = -820
	right_vbox.offset_top = 16
	right_vbox.offset_right = -16
	right_vbox.offset_bottom = 104
	add_child(right_vbox)

	var action_hbox := HBoxContainer.new()
	action_hbox.alignment = BoxContainer.ALIGNMENT_END
	right_vbox.add_child(action_hbox)

	_sim_button = Button.new()
	_sim_button.text = "▶ SIMULATE (Space)"
	_sim_button.pressed.connect(func():
		if _assembly != null:
			_assembly.toggle_simulation()
	)
	action_hbox.add_child(_sim_button)

	_mirror_button = Button.new()
	_mirror_button.text = "Mirror [M]: OFF"
	_mirror_button.toggle_mode = true
	_mirror_button.pressed.connect(func():
		if _builder != null and _builder.has_method("toggle_mirror_mode"):
			_builder.toggle_mirror_mode()
	)
	action_hbox.add_child(_mirror_button)

	var undo_btn := Button.new()
	undo_btn.text = "Undo"
	undo_btn.pressed.connect(func():
		if _builder != null and _builder.has_method("undo"):
			_builder.undo()
	)
	action_hbox.add_child(undo_btn)

	var starter_btn := Button.new()
	starter_btn.text = "Starter Rover"
	starter_btn.pressed.connect(func():
		if _builder != null and _builder.has_method("reset_starter_car"):
			_builder.reset_starter_car()
	)
	action_hbox.add_child(starter_btn)

	_slot_button = Button.new()
	_slot_button.text = "Slot 1"
	_slot_button.tooltip_text = "Switch blueprint save/load slot (1..5)"
	_slot_button.pressed.connect(func():
		if _builder != null and _builder.has_method("cycle_blueprint_slot"):
			_builder.cycle_blueprint_slot()
	)
	action_hbox.add_child(_slot_button)

	var save_btn := Button.new()
	save_btn.text = "Save (F5)"
	save_btn.pressed.connect(func():
		if _builder != null and _builder.has_method("save_blueprint"):
			_builder.save_blueprint()
	)
	action_hbox.add_child(save_btn)

	var load_btn := Button.new()
	load_btn.text = "Load (F9)"
	load_btn.pressed.connect(func():
		if _builder != null and _builder.has_method("load_blueprint"):
			_builder.load_blueprint()
	)
	action_hbox.add_child(load_btn)

	# Row 2: Director Controls (Camera / Lighting / Aspect)
	var director_hbox := HBoxContainer.new()
	director_hbox.alignment = BoxContainer.ALIGNMENT_END
	right_vbox.add_child(director_hbox)

	_cam_button = Button.new()
	_cam_button.text = "Cam [C]: Chase Action"
	_cam_button.pressed.connect(func():
		if _director != null:
			_director.cycle_shot()
	)
	director_hbox.add_child(_cam_button)

	_light_button = Button.new()
	_light_button.text = "Light [L]: Studio Daylight"
	_light_button.pressed.connect(func():
		if _director != null:
			_director.cycle_lighting()
	)
	director_hbox.add_child(_light_button)

	_aspect_button = Button.new()
	_aspect_button.text = "Frame [V]: 16:9 Full"
	_aspect_button.pressed.connect(func():
		if _director != null:
			_director.cycle_aspect_guide()
	)
	director_hbox.add_child(_aspect_button)

	_slowmo_button = Button.new()
	_slowmo_button.text = "Slow-Mo: AUTO"
	_slowmo_button.toggle_mode = true
	_slowmo_button.button_pressed = true
	_slowmo_button.pressed.connect(func():
		if _director != null:
			_director.toggle_auto_slow_mo()
	)
	director_hbox.add_child(_slowmo_button)

	_rec_button = Button.new()
	_rec_button.text = "Rec [F6]"
	_rec_button.pressed.connect(func():
		if _director != null:
			_director.toggle_recording()
	)
	director_hbox.add_child(_rec_button)

	_replay_button = Button.new()
	_replay_button.text = "Replay [F7]"
	_replay_button.disabled = true
	_replay_button.pressed.connect(func():
		if _director != null:
			_director.play_replay()
	)
	director_hbox.add_child(_replay_button)

	# Bottom block palette bar
	var palette_panel := PanelContainer.new()
	palette_panel.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	palette_panel.offset_left = 16
	palette_panel.offset_right = -16
	palette_panel.offset_top = -76
	palette_panel.offset_bottom = -16
	add_child(palette_panel)

	var palette_hbox := HBoxContainer.new()
	palette_hbox.alignment = BoxContainer.ALIGNMENT_CENTER
	palette_hbox.add_theme_constant_override("separation", 4)
	palette_panel.add_child(palette_hbox)

	if _assembly != null:
		var ids := _assembly.registry.get_placeable_ids()
		for i in range(ids.size()):
			var id := ids[i]
			var def := _assembly.registry.get_definition(id)
			var btn := Button.new()
			var key_label := "0" if i == 9 else str(i + 1)
			btn.text = "[%s] %s" % [key_label, def.display_name]
			btn.add_theme_font_size_override("font_size", 12)
			btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			btn.tooltip_text = def.description
			btn.toggle_mode = true
			btn.pressed.connect(func():
				if _builder != null and _builder.has_method("select_block"):
					_builder.select_block(id)
			)
			palette_hbox.add_child(btn)
			_palette_buttons[id] = btn

	if _builder != null and "selected_block_id" in _builder:
		_on_selected_block_changed(_builder.selected_block_id)

	# Bottom-wide centered controls hint
	var hint := Label.new()
	hint.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	hint.offset_left = 16
	hint.offset_top = -112
	hint.offset_right = -16
	hint.offset_bottom = -80
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.add_theme_font_size_override("font_size", 13)
	hint.text = "BUILD: L-Click Place | Q Del | R Rot | M Mirror | Cmd/Ctrl+Z Undo   ||   SIM: WASD | Shift Boost | F Fire | G Piston | J/K Hinge | X Detach | E Bomb"
	hint.modulate = Color(0.95, 0.95, 0.95, 0.88)
	add_child(hint)


func _on_mode_changed(simulating: bool) -> void:
	if _mode_label != null:
		_mode_label.text = "MODE: SIMULATE" if simulating else "MODE: BUILD"
		_mode_label.modulate = Color(0.35, 1.0, 0.5) if simulating else Color(1.0, 0.82, 0.35)
	if _sim_button != null:
		_sim_button.text = "■ RESET TO BUILD (Space)" if simulating else "▶ SIMULATE (Space)"


func _on_stats_updated(_unused: int) -> void:
	if _assembly == null or _stats_label == null:
		return
	_stats_label.text = "Blocks: %d | Active Joints: %d" % [
		_assembly.get_block_count(),
		_assembly.get_active_joint_count(),
	]


func _on_selected_block_changed(block_id: String) -> void:
	for id: String in _palette_buttons.keys():
		var btn: Button = _palette_buttons[id]
		btn.button_pressed = (id == block_id)


func _on_mirror_mode_changed(enabled: bool) -> void:
	if _mirror_button != null:
		_mirror_button.button_pressed = enabled
		_mirror_button.text = "Mirror [M]: ON" if enabled else "Mirror [M]: OFF"


func _on_blueprint_slot_changed(slot: int) -> void:
	if _slot_button != null:
		_slot_button.text = "Slot %d" % slot


func _on_status_message(text: String) -> void:
	if _status_label != null:
		_status_label.text = text


func _on_shot_changed(shot_name: String) -> void:
	if _cam_button != null:
		_cam_button.text = "Cam [C]: %s" % shot_name


func _on_lighting_changed(preset_name: String) -> void:
	if _light_button != null:
		_light_button.text = "Light [L]: %s" % preset_name


func _on_aspect_changed(mode_name: String) -> void:
	if _aspect_button != null:
		_aspect_button.text = "Frame [V]: %s" % mode_name


func _on_auto_slow_mo_changed(enabled: bool) -> void:
	if _slowmo_button != null:
		_slowmo_button.button_pressed = enabled
		_slowmo_button.text = "Slow-Mo: AUTO" if enabled else "Slow-Mo: MANUAL (Tab)"


func _on_recorder_state_changed(state_name: String, has_recording: bool) -> void:
	if _rec_button != null:
		if state_name == "REC":
			_rec_button.text = "■ STOP REC [F6]"
			_rec_button.modulate = Color(1.0, 0.35, 0.35)
		else:
			_rec_button.text = "● Rec [F6]"
			_rec_button.modulate = Color.WHITE
	if _replay_button != null:
		_replay_button.disabled = not has_recording
		_replay_button.text = "▶ PLAYING [F7]" if state_name == "REPLAY" else "▶ Replay [F7]"
