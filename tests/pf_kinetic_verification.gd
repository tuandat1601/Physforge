extends SceneTree

## Headless quantitative verification suite for PhysForge Kinetic module:
## Run: Godot --headless --path . --script tests/pf_kinetic_verification.gd

const DEMO_SCENE_PATH := "res://demo/pinball_demo.tscn"

var _demo: Node3D = null
var _table: Node3D = null
var _ball: PFKineticBall = null
var _plunger: PFPlunger = null
var _left_flipper: PFFlipper = null
var _passed: int = 0
var _failed: int = 0


func _initialize() -> void:
	call_deferred("_run_all_tests")


func _step_physics(frames: int) -> void:
	for _i in range(frames):
		await physics_frame


func _assert_test(test_name: String, ok: bool, detail: String) -> void:
	if ok:
		_passed += 1
		print("[PASS] %s — %s" % [test_name, detail])
	else:
		_failed += 1
		printerr("[FAIL] %s — %s" % [test_name, detail])


func _run_all_tests() -> void:
	print("=== PhysForge Kinetic Physics Verification ===")
	var packed := load(DEMO_SCENE_PATH) as PackedScene
	_demo = packed.instantiate() as Node3D
	root.add_child(_demo)
	await _step_physics(5)

	_table = _demo.get_node("PinballTable") as Node3D
	_ball = _demo.get_node("Pinball") as PFKineticBall
	_plunger = _table.get_node("BallPlunger") as PFPlunger
	_left_flipper = _table.get_node("LeftFlipper") as PFFlipper

	await _test_plunger_launch()
	await _test_wireform_rail()
	await _test_glass_tube()
	await _test_pop_bumper()
	await _test_flipper_strike()
	await _test_anti_stuck_watchdog()

	print("=== Summary: %d PASSED, %d FAILED ===" % [_passed, _failed])
	quit(0 if _failed == 0 else 1)


func _test_plunger_launch() -> void:
	_demo.call("_spawn_ball_at", Vector3(3.37, 0.24, 4.70))
	await _step_physics(15)

	# Hold plunger for 60 ticks (~1.0s) to fully charge, then release
	_plunger.set_pulling(true)
	await _step_physics(60)
	var charge := _plunger.get_charge_ratio()
	_plunger.set_pulling(false)

	var peak_speed := 0.0
	var min_z := 999.0
	var min_x_in_playfield := 999.0
	for _i in range(120):
		await physics_frame
		var spd := _ball.linear_velocity.length()
		peak_speed = maxf(peak_speed, spd)
		var loc := _table.to_local(_ball.global_position)
		min_z = minf(min_z, loc.z)
		if loc.z < -2.0:
			min_x_in_playfield = minf(min_x_in_playfield, loc.x)

	var ok := charge > 0.85 and peak_speed >= 16.0 and min_z <= -4.5 and min_x_in_playfield < 2.4
	_assert_test(
		"Plunger Launch Steel Ball",
		ok,
		"charge=%.2f, peak_speed=%.1f m/s, min_z=%.2f, entered_x=%.2f" % [charge, peak_speed, min_z, min_x_in_playfield]
	)


func _test_wireform_rail() -> void:
	_demo.call("_spawn_ball_at", Vector3(1.50, 2.58, -4.90))
	var max_z := -999.0
	var reached_exit := false
	var fell_early := false
	for _i in range(180):
		await physics_frame
		var loc := _table.to_local(_ball.global_position)
		max_z = maxf(max_z, loc.z)
		if loc.z >= 2.5:
			reached_exit = true
		if (not reached_exit) and loc.z < 2.2 and loc.y < 0.45:
			fell_early = true

	var ok := (not fell_early) and max_z >= 2.6
	_assert_test(
		"Wireform Stainless Rail Roll",
		ok,
		"max_z=%.2f, fell_early=%s" % [max_z, str(fell_early)]
	)


func _test_glass_tube() -> void:
	_demo.call("_spawn_ball_at", Vector3(-1.85, 2.85, -4.75))
	var max_z := -999.0
	var escaped_early := false
	for _i in range(180):
		await physics_frame
		var loc := _table.to_local(_ball.global_position)
		max_z = maxf(max_z, loc.z)
		if loc.z < 2.0 and loc.y < 0.35:
			escaped_early = true

	var ok := (not escaped_early) and max_z >= 2.4
	_assert_test(
		"Translucent Glass Tube Roll",
		ok,
		"max_z=%.2f, escaped_early=%s" % [max_z, str(escaped_early)]
	)


func _test_pop_bumper() -> void:
	var bumper := _table.get_node("PopBumper_1") as PFBumper
	var hit_state := {"count": 0}
	bumper.bumper_hit.connect(func(_b, _p, _d): hit_state["count"] += 1)

	# Roll ball directly into PopBumper_1 at (-0.65, 0.30, -3.55)
	_demo.call("_spawn_ball_at", Vector3(-0.65, 0.24, -2.55))
	await _step_physics(2)
	var push_dir := (_table.global_basis * Vector3(0.0, 0.0, -1.0)).normalized()
	_ball.launch(push_dir * 7.5)

	var max_exit_spd := 0.0
	for _i in range(45):
		await physics_frame
		if hit_state["count"] > 0:
			max_exit_spd = maxf(max_exit_spd, _ball.linear_velocity.length())

	var hits: int = int(hit_state["count"])
	var ok: bool = hits >= 1 and max_exit_spd >= 10.0
	_assert_test(
		"Active Pop Bumper Kick",
		ok,
		"hits=%d, max_exit_speed=%.1f m/s" % [hits, max_exit_spd]
	)


func _test_flipper_strike() -> void:
	_left_flipper.set_pressed(false)
	await _step_physics(15)
	# Place ball right in front of the left flipper arm
	_demo.call("_spawn_ball_at", Vector3(-0.85, 0.24, 4.55))
	await _step_physics(8)

	_left_flipper.set_pressed(true)
	var peak_up_vel := 0.0
	for _i in range(25):
		await physics_frame
		var local_v := _table.global_basis.inverse() * _ball.linear_velocity
		peak_up_vel = maxf(peak_up_vel, -local_v.z)
	_left_flipper.set_pressed(false)

	var ok := peak_up_vel >= 6.0
	_assert_test(
		"Left Flipper Strike Up-Table",
		ok,
		"peak_up_table_speed=%.1f m/s" % peak_up_vel
	)


func _test_anti_stuck_watchdog() -> void:
	var test_body := CharacterBody3D.new()
	test_body.name = "StuckTestNPC"
	test_body.position = Vector3(10.0, 2.0, 0.0)
	root.add_child(test_body)

	var watchdog := PFAntiStuck.new()
	watchdog.check_interval_sec = 0.10
	watchdog.nudge_delay_sec = 0.25
	watchdog.phase_delay_sec = 0.50
	watchdog.relocate_delay_sec = 0.80
	test_body.add_child(watchdog)

	var tiers_hit: Array[int] = []
	watchdog.stuck_detected.connect(func(tier: int, _b: Node3D): tiers_hit.append(tier))

	# Keep NPC frozen at the same spot for ~0.4s -> Tier 1 NUDGE must fire and move it
	await _step_physics(24)
	var moved_dist := test_body.position.distance_to(Vector3(10.0, 2.0, 0.0))
	test_body.queue_free()

	var ok := tiers_hit.has(1) and moved_dist > 0.1
	_assert_test(
		"PFAntiStuck Tier-1 Nudge Recovery",
		ok,
		"tiers_triggered=%s, escape_dist=%.2fm" % [str(tiers_hit), moved_dist]
	)
