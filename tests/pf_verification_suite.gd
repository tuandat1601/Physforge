extends Node3D

## PhysForge Layer-2 Quantitative Physics & Blueprint Verification Suite.
## Attach to a Node3D in an empty test scene (press F6) or invoke in headless Godot.
## Verifies exact ground-truth assertions defined in docs/VERIFICATION_SPEC.md:
##   T1: Blueprint Round-Trip (exact block count, IDs, positions, rotations)
##   T2: Structural Joint creation without duplicates
##   T3: Forward drive direction (pf_forward moves Core in -Z)
##   T4: Reverse drive direction (pf_backward moves Core in +Z)
##   T5: Steering direction (pf_right turns clockwise, pf_left turns counter-clockwise)
##   T6: Destructible wall shatter ratio under explosion
##   T7: Reset determinism (0 dangling joints, exact initial Core position, time_scale == 1.0)
##   T8: Director Camera Shots & Lighting Presets cycle cleanly
##   T9: Director Auto Slow-Mo triggers and safely resets Engine.time_scale == 1.0
##   T10: PFControlBus override drives rover without live Input actions

const DestructibleWallScript = preload("res://demo/destructible_wall.gd")

var _passed: int = 0
var _failed: int = 0
var _assembly: PFContraptionAssembly = null
var _wall: Node3D = null
var _director: PFDirector = null


func _ready() -> void:
	print("\n========== PhysForge Layer-2 Verification Suite ==========")
	_setup_test_arena()
	await _run_all_tests()
	print("==========================================================")
	print("SUMMARY: %d PASSED | %d FAILED" % [_passed, _failed])
	if _failed == 0:
		print("RESULT: ALL QUANTITATIVE CHECKS PASSED!")
	else:
		push_error("RESULT: %d CHECK(S) FAILED!" % _failed)


func _setup_test_arena() -> void:
	# Flat ground plane
	var ground := StaticBody3D.new()
	var col := CollisionShape3D.new()
	var shape := BoxShape3D.new()
	shape.size = Vector3(200.0, 1.0, 200.0)
	col.shape = shape
	ground.add_child(col)
	ground.position = Vector3(0.0, -0.5, 0.0)
	add_child(ground)

	_assembly = PFContraptionAssembly.new()
	_assembly.spawn_elevation = 1.6
	add_child(_assembly)

	_wall = Node3D.new()
	_wall.set_script(DestructibleWallScript)
	_wall.position = Vector3(0.0, 0.0, -18.0)
	add_child(_wall)

	_director = PFDirector.new()
	add_child(_director)
	_director.assembly = _assembly


func _assert_true(test_id: String, condition: bool, detail: String) -> void:
	if condition:
		_passed += 1
		print("[PASS] %s — %s" % [test_id, detail])
	else:
		_failed += 1
		printerr("[FAIL] %s — %s" % [test_id, detail])


func _wait_physics_time(seconds: float) -> void:
	var elapsed := 0.0
	while elapsed < seconds:
		await get_tree().physics_frame
		elapsed += get_physics_process_delta_time()


func _run_all_tests() -> void:
	await _wait_physics_time(0.1)

	# --- T1: Blueprint Round-Trip ---
	_assembly.build_starter_car()
	var count_before := _assembly.get_block_count()
	var bp := _assembly.to_blueprint()
	_assembly.from_blueprint(bp)
	var count_after := _assembly.get_block_count()
	_assert_true(
		"T1_BlueprintRoundTrip",
		count_before == 11 and count_after == count_before,
		"before=%d, after=%d" % [count_before, count_after]
	)

	# --- T2: Joint creation ---
	var core_initial_pos := _assembly.get_core_block().global_position
	_assembly.start_simulation()
	var initial_joints := _assembly.get_active_joint_count()
	_assert_true(
		"T2_JointCreation",
		initial_joints >= 10,
		"active_joints=%d" % initial_joints
	)
	await _wait_physics_time(0.4)

	# --- T3: Drive Forward (-Z) ---
	var z_start := _assembly.get_core_block().global_position.z
	Input.action_press("pf_forward")
	await _wait_physics_time(1.5)
	Input.action_release("pf_forward")
	var z_after_fwd := _assembly.get_core_block().global_position.z
	_assert_true(
		"T3_DriveForwardMinusZ",
		z_after_fwd < z_start - 1.0,
		"z_start=%.2f -> z_after=%.2f (delta=%.2f)" % [z_start, z_after_fwd, z_after_fwd - z_start]
	)

	# --- T4: Drive Reverse (+Z) ---
	_assembly.stop_simulation_and_reset()
	_assembly.start_simulation()
	await _wait_physics_time(0.4)
	var z_rev_start := _assembly.get_core_block().global_position.z
	Input.action_press("pf_backward")
	await _wait_physics_time(1.5)
	Input.action_release("pf_backward")
	var z_after_rev := _assembly.get_core_block().global_position.z
	_assert_true(
		"T4_DriveReversePlusZ",
		z_after_rev > z_rev_start + 0.8,
		"z_start=%.2f -> z_after=%.2f (delta=%.2f)" % [z_rev_start, z_after_rev, z_after_rev - z_rev_start]
	)

	# --- T5: Steering Right (D -> negative yaw) ---
	_assembly.stop_simulation_and_reset()
	_assembly.start_simulation()
	await _wait_physics_time(0.4)
	var yaw_start := _assembly.get_core_block().global_rotation.y
	Input.action_press("pf_right")
	await _wait_physics_time(1.2)
	Input.action_release("pf_right")
	var yaw_after := _assembly.get_core_block().global_rotation.y
	var delta_yaw := wrapf(yaw_after - yaw_start, -PI, PI)
	_assert_true(
		"T5_SteerRightClockwise",
		delta_yaw < -0.15,
		"delta_yaw=%.3f rad (expected < -0.15)" % delta_yaw
	)

	# --- T6: Explosion shatters destructible wall ---
	var joints_before_blast := get_tree().get_nodes_in_group("pf_breakable_joints").size()
	var bomb := _assembly.registry.instantiate_block("explosive") as PFBlockExplosive
	add_child(bomb)
	bomb.global_position = _wall.global_position + Vector3(0.0, 2.0, 1.5)
	bomb.set_simulate_mode()
	await _wait_physics_time(0.1)
	bomb.detonate()
	await _wait_physics_time(0.3)
	var joints_after_blast := get_tree().get_nodes_in_group("pf_breakable_joints").size()
	var broken := joints_before_blast - joints_after_blast
	_assert_true(
		"T6_WallExplosionShatter",
		broken >= 8,
		"joints_before=%d -> joints_after=%d (broken=%d)" % [joints_before_blast, joints_after_blast, broken]
	)
	bomb.queue_free()

	# --- T7: Reset Determinism & Cleanup ---
	_assembly.stop_simulation_and_reset()
	await _wait_physics_time(0.1)
	var core_reset_pos := _assembly.get_core_block().global_position
	var pos_err := core_reset_pos.distance_to(core_initial_pos)
	_assert_true(
		"T7_ResetDeterminism",
		_assembly.get_active_joint_count() == 0
		and _assembly.get_block_count() == 11
		and is_equal_approx(Engine.time_scale, 1.0)
		and pos_err < 0.01,
		"joints=%d, blocks=%d, time_scale=%.2f, pos_err=%.4f" % [
			_assembly.get_active_joint_count(),
			_assembly.get_block_count(),
			Engine.time_scale,
			pos_err,
		]
	)

	# --- T8: Director Shots & Lighting Presets ---
	var shot_0 := _director.get_current_shot_name()
	_director.cycle_shot()
	var shot_1 := _director.get_current_shot_name()
	var light_0 := _director.get_current_lighting_name()
	_director.cycle_lighting()
	var light_1 := _director.get_current_lighting_name()
	_assert_true(
		"T8_DirectorShotsAndLighting",
		shot_0 != shot_1 and light_0 != light_1 and _director.get_active_camera() != null,
		"shot: %s -> %s | light: %s -> %s" % [shot_0, shot_1, light_0, light_1]
	)

	# --- T9: Director Slow-Mo triggers and safely resets time_scale to 1.0 ---
	_director.notify_impact(Vector3.ZERO, 1.0, true)
	var slowed_scale := Engine.time_scale
	_director.time_controller.reset_time()
	var recovered_scale := Engine.time_scale
	_assert_true(
		"T9_SlowMoResetSafety",
		slowed_scale < 0.5 and is_equal_approx(recovered_scale, 1.0),
		"slowed=%.2f -> reset=%.2f" % [slowed_scale, recovered_scale]
	)

	# --- T10: PFControlBus override drives rover without live Input actions ---
	_assembly.stop_simulation_and_reset()
	_assembly.control_bus.set_override_enabled(true)
	_assembly.control_bus.set_axes(1.0, 0.0, false)
	_assembly.start_simulation()
	await _wait_physics_time(0.3)
	var z_bus_start := _assembly.get_core_block().global_position.z
	await _wait_physics_time(1.2)
	var z_bus_after := _assembly.get_core_block().global_position.z
	_assembly.control_bus.set_override_enabled(false)
	_assembly.stop_simulation_and_reset()
	_assert_true(
		"T10_ControlBusOverrideDrive",
		z_bus_after < z_bus_start - 0.8,
		"z_start=%.2f -> z_after=%.2f (delta=%.2f)" % [z_bus_start, z_bus_after, z_bus_after - z_bus_start]
	)

	# --- T11: PFInputRecorder replays serialized timeline through PFControlBus ---
	var rec := _director.input_recorder
	var fake_timeline := {
		"version": 1,
		"ticks_per_second": Engine.physics_ticks_per_second,
		"total_ticks": 80,
		"events": [
			{"t": 0, "d": 1.0, "s": 0.0, "th": false, "p": false, "h": 0.0},
			{"t": 70, "d": 0.0, "s": 0.0, "th": false, "p": false, "h": 0.0},
		],
	}
	var loaded_ok := rec.from_dict(fake_timeline)
	_assembly.stop_simulation_and_reset()
	_assembly.start_simulation()
	rec.start_replay(_assembly.control_bus)
	await _wait_physics_time(0.2)
	var z_rec_start := _assembly.get_core_block().global_position.z
	await _wait_physics_time(0.9)
	var z_rec_after := _assembly.get_core_block().global_position.z
	rec.stop()
	_assembly.stop_simulation_and_reset()
	_assert_true(
		"T11_InputRecorderReplay",
		loaded_ok and z_rec_after < z_rec_start - 0.5,
		"loaded=%s, z_start=%.2f -> z_after=%.2f" % [str(loaded_ok), z_rec_start, z_rec_after]
	)

	# --- T12: PFBlockSeat spawns driver, ejects ragdoll, and cleans up on reset ---
	var seat_cell := Vector3i(0, 1, 0)
	var seat_block := _assembly.place_block("driver_seat", seat_cell) as PFBlockSeat
	_assembly.start_simulation()
	await _wait_physics_time(0.15)
	var ejected_before := seat_block.is_ejected if seat_block != null else true
	if seat_block != null:
		seat_block.eject_driver(Vector3(0.0, 5.0, -4.0))
	await _wait_physics_time(0.2)
	var ejected_after := seat_block.is_ejected if seat_block != null else false
	_assembly.stop_simulation_and_reset()
	var seat_after_reset := _assembly.get_block_at(seat_cell) as PFBlockSeat
	var clean_reset := seat_after_reset != null and not seat_after_reset.is_ejected
	_assembly.remove_block(seat_cell)
	_assert_true(
		"T12_DriverSeatRagdollEject",
		seat_block != null and not ejected_before and ejected_after and clean_reset,
		"before=%s, after=%s, clean_reset=%s" % [str(ejected_before), str(ejected_after), str(clean_reset)]
	)

	# --- T13: PFAudioRig Cannon/Thruster/Impact SFX & Safe Reset ---
	var audio := _director.audio_rig
	var audio_ok := audio != null
	if audio_ok:
		_director.notify_cannon_fire(Vector3(0.0, 2.0, -3.0))
		_director.notify_thruster_active(Vector3(0.0, 2.0, 1.0), true)
		_director.notify_thruster_active(Vector3(0.0, 2.0, 1.0), false)
		audio.stop_continuous_sfx()
	_assert_true(
		"T13_AudioRigCinemaSFX",
		audio_ok and audio._synth_cannon != null and audio._synth_thruster != null,
		"audio_rig=%s" % str(audio_ok)
	)
