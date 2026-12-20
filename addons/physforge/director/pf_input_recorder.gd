class_name PFInputRecorder
extends Node

## Deterministic Physics-Tick Input Recorder & Replayer for PFControlBus.
## Records live player actions as compact delta-compressed keyframes, then replays
## them through PFControlBus.apply_snapshot() so you can re-shoot the exact same
## stunt from multiple camera angles, lighting presets, or 9:16/16:9 Movie Maker takes.

signal mode_changed(mode_name: String)
signal replay_finished

enum Mode {
	IDLE,
	RECORDING,
	REPLAYING,
}

@export var auto_stop_replay_on_end: bool = true

var mode: Mode = Mode.IDLE
var _bus: PFControlBus = null
var _events: Array[Dictionary] = []
var _total_ticks: int = 0
var _current_tick: int = 0
var _playback_cursor: int = 0
var _last_continuous_state: Dictionary = {}
var _active_replay_state: Dictionary = {}


func start_recording(bus: PFControlBus) -> void:
	if bus == null:
		return
	_bus = bus
	_bus.set_override_enabled(false)
	_events.clear()
	_total_ticks = 0
	_current_tick = 0
	_last_continuous_state.clear()
	mode = Mode.RECORDING
	mode_changed.emit(get_mode_name())


func start_replay(bus: PFControlBus) -> bool:
	if bus == null or _events.is_empty():
		return false
	_bus = bus
	_bus.reset_override_state()
	_bus.set_override_enabled(true)
	_current_tick = 0
	_playback_cursor = 0
	_active_replay_state = {
		"drive": 0.0,
		"steer": 0.0,
		"thrust": false,
		"piston": false,
		"hinge": 0.0,
	}
	mode = Mode.REPLAYING
	mode_changed.emit(get_mode_name())
	return true


func stop() -> void:
	if mode == Mode.RECORDING:
		_total_ticks = maxi(_total_ticks, _current_tick)
	if _bus != null:
		_bus.set_override_enabled(false)
	if mode != Mode.IDLE:
		mode = Mode.IDLE
		mode_changed.emit(get_mode_name())


func has_recording() -> bool:
	return not _events.is_empty() or _total_ticks > 0


func get_event_count() -> int:
	return _events.size()


func get_duration_sec() -> float:
	var tps := float(maxi(Engine.physics_ticks_per_second, 1))
	return float(_total_ticks) / tps


func get_mode_name() -> String:
	match mode:
		Mode.RECORDING:
			return "REC"
		Mode.REPLAYING:
			return "REPLAY"
		_:
			return "IDLE"


func _physics_process(_delta: float) -> void:
	if _bus == null:
		return

	if mode == Mode.RECORDING:
		_record_tick()
	elif mode == Mode.REPLAYING:
		_replay_tick()


func _record_tick() -> void:
	var snap := _bus.capture_live_snapshot()
	var has_trigger := (
		bool(snap.get("detach", false))
		or bool(snap.get("explode", false))
		or bool(snap.get("fire", false))
	)

	var continuous_changed := (
		_last_continuous_state.is_empty()
		or not is_equal_approx(float(snap.get("drive", 0.0)), float(_last_continuous_state.get("drive", 0.0)))
		or not is_equal_approx(float(snap.get("steer", 0.0)), float(_last_continuous_state.get("steer", 0.0)))
		or bool(snap.get("thrust", false)) != bool(_last_continuous_state.get("thrust", false))
		or bool(snap.get("piston", false)) != bool(_last_continuous_state.get("piston", false))
		or not is_equal_approx(float(snap.get("hinge", 0.0)), float(_last_continuous_state.get("hinge", 0.0)))
	)

	if continuous_changed or has_trigger:
		var entry := {
			"t": _current_tick,
			"d": snappedf(float(snap.get("drive", 0.0)), 0.01),
			"s": snappedf(float(snap.get("steer", 0.0)), 0.01),
			"th": bool(snap.get("thrust", false)),
			"p": bool(snap.get("piston", false)),
			"h": snappedf(float(snap.get("hinge", 0.0)), 0.01),
		}
		if bool(snap.get("detach", false)):
			entry["dt"] = true
		if bool(snap.get("explode", false)):
			entry["ex"] = true
		if bool(snap.get("fire", false)):
			entry["fi"] = true
		_events.append(entry)
		_last_continuous_state = {
			"drive": float(snap.get("drive", 0.0)),
			"steer": float(snap.get("steer", 0.0)),
			"thrust": bool(snap.get("thrust", false)),
			"piston": bool(snap.get("piston", false)),
			"hinge": float(snap.get("hinge", 0.0)),
		}

	_current_tick += 1
	_total_ticks = _current_tick


func _replay_tick() -> void:
	var fire_detach := false
	var fire_explode := false
	var fire_cannon := false

	while _playback_cursor < _events.size():
		var ev: Dictionary = _events[_playback_cursor]
		var ev_tick := int(ev.get("t", 0))
		if ev_tick > _current_tick:
			break
		_active_replay_state["drive"] = float(ev.get("d", 0.0))
		_active_replay_state["steer"] = float(ev.get("s", 0.0))
		_active_replay_state["thrust"] = bool(ev.get("th", false))
		_active_replay_state["piston"] = bool(ev.get("p", false))
		_active_replay_state["hinge"] = float(ev.get("h", 0.0))
		if bool(ev.get("dt", false)):
			fire_detach = true
		if bool(ev.get("ex", false)):
			fire_explode = true
		if bool(ev.get("fi", false)):
			fire_cannon = true
		_playback_cursor += 1

	var snap := {
		"drive": _active_replay_state.get("drive", 0.0),
		"steer": _active_replay_state.get("steer", 0.0),
		"thrust": _active_replay_state.get("thrust", false),
		"piston": _active_replay_state.get("piston", false),
		"hinge": _active_replay_state.get("hinge", 0.0),
		"detach": fire_detach,
		"explode": fire_explode,
		"fire": fire_cannon,
	}
	_bus.apply_snapshot(snap)
	_current_tick += 1

	if auto_stop_replay_on_end and _current_tick > _total_ticks and _playback_cursor >= _events.size():
		stop()
		replay_finished.emit()


func to_dict() -> Dictionary:
	return {
		"version": 1,
		"ticks_per_second": Engine.physics_ticks_per_second,
		"total_ticks": _total_ticks,
		"events": _events.duplicate(true),
	}


func from_dict(data: Dictionary) -> bool:
	if not data.has("events") or not (data["events"] is Array):
		return false
	stop()
	_events.clear()
	for item in data["events"]:
		if item is Dictionary:
			_events.append(item.duplicate(true))
	_total_ticks = int(data.get("total_ticks", 0))
	if _total_ticks <= 0 and not _events.is_empty():
		_total_ticks = int(_events[_events.size() - 1].get("t", 0)) + 1
	return true


func save_to_file(path: String) -> bool:
	var file := FileAccess.open(path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(to_dict(), "\t"))
	return true


func load_from_file(path: String) -> bool:
	if not FileAccess.file_exists(path):
		return false
	var text := FileAccess.get_file_as_string(path)
	var parsed = JSON.parse_string(text)
	if parsed is Dictionary:
		return from_dict(parsed)
	return false
