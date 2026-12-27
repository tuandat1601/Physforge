extends Node3D

## Playable Pinball & Kinetic Track Demo controller.
## All 3D table geometry, PFTrackRail paths, PFBumper, PFFlipper, PFPlunger,
## and PFKineticBall nodes live directly inside pinball_demo.tscn for full 3D Editor editing!

@onready var _table_root: Node3D = $PinballTable
@onready var _ball: PFKineticBall = $Pinball
@onready var _plunger: PFPlunger = $PinballTable/BallPlunger
@onready var _left_flipper: PFFlipper = $PinballTable/LeftFlipper
@onready var _right_flipper: PFFlipper = $PinballTable/RightFlipper
@onready var _camera: Camera3D = $PinballCamera

var _hud_label: Label = null
var _charge_bar: ProgressBar = null

var _score: int = 0
var _follow_ball_cam: bool = false
var _spawn_plunger_local := Vector3(3.37, 0.24, 4.70)
var _spawn_wireform_local := Vector3(1.50, 2.58, -4.90)
var _spawn_tube_local := Vector3(-1.85, 2.85, -4.75)


func _ready() -> void:
	_connect_bumpers()
	_build_hud()
	_apply_overview_camera()


func _connect_bumpers() -> void:
	if _table_root == null:
		return
	for child in _table_root.get_children():
		if child is PFBumper:
			var b := child as PFBumper
			var pts := 100
			if b.bumper_mode == PFBumper.BumperMode.ACTIVE_SLINGSHOT:
				pts = 50
			elif b.bumper_mode == PFBumper.BumperMode.PASSIVE_RUBBER_PAD:
				pts = 25
			if not b.bumper_hit.is_connected(_on_bumper_hit):
				b.bumper_hit.connect(_on_bumper_hit.bind(pts))


func _spawn_ball_at(local_pos: Vector3) -> void:
	if _ball == null or _table_root == null:
		return
	var world_pos := _table_root.to_global(local_pos)
	_ball.reset_to_transform(Transform3D(Basis.IDENTITY, world_pos))


func _build_hud() -> void:
	var canvas := CanvasLayer.new()
	canvas.name = "DemoHUD"
	add_child(canvas)

	var panel := PanelContainer.new()
	panel.position = Vector2(16, 16)
	canvas.add_child(panel)

	var vbox := VBoxContainer.new()
	panel.add_child(vbox)

	_hud_label = Label.new()
	_hud_label.add_theme_font_size_override("font_size", 15)
	vbox.add_child(_hud_label)

	_charge_bar = ProgressBar.new()
	_charge_bar.min_value = 0.0
	_charge_bar.max_value = 100.0
	_charge_bar.custom_minimum_size = Vector2(280, 18)
	vbox.add_child(_charge_bar)

	_refresh_hud()


func _apply_overview_camera() -> void:
	if _camera == null:
		return
	_camera.global_position = Vector3(0.0, 11.4, 10.8)
	_camera.look_at(Vector3(0.0, 0.0, 0.5), Vector3.UP)


func _on_bumper_hit(_body: Node3D, _pos: Vector3, _dir: Vector3, pts: int) -> void:
	_score += pts
	_refresh_hud()


func _refresh_hud() -> void:
	if _hud_label == null:
		return
	var cam_txt := "Follow Ball" if _follow_ball_cam else "Pinball Overview"
	var spd := _ball.linear_velocity.length() if is_instance_valid(_ball) else 0.0
	_hud_label.text = (
		"PhysForge Kinetic / Pinball Demo  |  Score: %d  |  Speed: %.1f m/s  |  Cam: %s\n" % [_score, spd, cam_txt]
		+ "[Space] Hold & Release Plunger   [A / Left] Left Flipper   [D / Right] Right Flipper\n"
		+ "[1] Drop on Wireform Rail   [2] Drop in Glass Tube   [R] Reset   [C] Toggle Camera"
	)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and not event.echo:
		var kev := event as InputEventKey
		match kev.keycode:
			KEY_R:
				_spawn_ball_at(_spawn_plunger_local)
			KEY_1:
				_spawn_ball_at(_spawn_wireform_local)
			KEY_2:
				_spawn_ball_at(_spawn_tube_local)
			KEY_C:
				_follow_ball_cam = not _follow_ball_cam
				if not _follow_ball_cam:
					_apply_overview_camera()
				_refresh_hud()


func _process(delta: float) -> void:
	if _left_flipper != null:
		var l_active := Input.is_physical_key_pressed(KEY_A) or Input.is_physical_key_pressed(KEY_LEFT)
		_left_flipper.set_pressed(l_active)
	if _right_flipper != null:
		var r_active := Input.is_physical_key_pressed(KEY_D) or Input.is_physical_key_pressed(KEY_RIGHT)
		_right_flipper.set_pressed(r_active)

	if _charge_bar != null and _plunger != null:
		_charge_bar.value = _plunger.get_charge_ratio() * 100.0

	if is_instance_valid(_ball) and _table_root != null:
		_refresh_hud()
		var local_ball := _table_root.to_local(_ball.global_position)
		if local_ball.z > 6.45 or local_ball.y < -3.0:
			_spawn_ball_at(_spawn_plunger_local)

		if _follow_ball_cam and _camera != null:
			var target_pos := _ball.global_position + Vector3(0.0, 4.4, 4.8)
			_camera.global_position = _camera.global_position.lerp(target_pos, clampf(delta * 6.0, 0.0, 1.0))
			var look_dir := (_ball.global_position - _camera.global_position).normalized()
			var up_vec := Vector3.FORWARD if absf(look_dir.dot(Vector3.UP)) > 0.99 else Vector3.UP
			_camera.look_at(_ball.global_position, up_vec)
