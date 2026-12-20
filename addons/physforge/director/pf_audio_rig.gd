class_name PFAudioRig
extends Node3D

## Pooled 3D Cinema Audio Rig with automatic Slow-Motion pitch scaling.
## Ships with zero binary audio assets by synthesizing crisp procedural WAV
## fallback sounds in memory (explosion boom, heavy impact thud, joint snap).
## You can override any sound by assigning your own .wav/.ogg AudioStream in Inspector.

@export var enabled: bool = true
@export_range(-40.0, 6.0, 0.5) var master_volume_db: float = -4.0
@export_range(0.0, 1.0, 0.05) var slow_mo_pitch_follow: float = 0.85
@export_range(4, 16, 1) var pool_size: int = 8

@export_group("Custom Audio Overrides (Optional)")
@export var custom_explosion_sfx: AudioStream = null
@export var custom_impact_sfx: AudioStream = null
@export var custom_snap_sfx: AudioStream = null
@export var custom_cannon_sfx: AudioStream = null
@export var custom_thruster_sfx: AudioStream = null

var _players: Array[AudioStreamPlayer3D] = []
var _base_pitches: Array[float] = []
var _cursor: int = 0
var _thruster_player: AudioStreamPlayer3D = null
var _thruster_keepalive: float = 0.0

var _synth_explosion: AudioStreamWAV = null
var _synth_impact: AudioStreamWAV = null
var _synth_snap: AudioStreamWAV = null
var _synth_cannon: AudioStreamWAV = null
var _synth_thruster: AudioStreamWAV = null
var _cooldown: float = 0.0


func _ready() -> void:
	_build_procedural_streams()
	_build_pool()


func _build_pool() -> void:
	_players.clear()
	_base_pitches.clear()
	for i in range(pool_size):
		var p := AudioStreamPlayer3D.new()
		p.name = "CinemaSFX_%d" % i
		p.max_distance = 120.0
		p.unit_size = 10.0
		p.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
		add_child(p)
		_players.append(p)
		_base_pitches.append(1.0)

	_thruster_player = AudioStreamPlayer3D.new()
	_thruster_player.name = "ThrusterLoopSFX"
	_thruster_player.max_distance = 90.0
	_thruster_player.unit_size = 8.0
	_thruster_player.attenuation_model = AudioStreamPlayer3D.ATTENUATION_INVERSE_DISTANCE
	add_child(_thruster_player)


func _process(delta: float) -> void:
	var unscaled_delta := delta / maxf(Engine.time_scale, 0.05)
	_cooldown = maxf(0.0, _cooldown - unscaled_delta)

	var time_pitch := lerpf(1.0, clampf(Engine.time_scale, 0.25, 1.0), slow_mo_pitch_follow)
	for i in range(_players.size()):
		var p := _players[i]
		if p.playing:
			p.pitch_scale = clampf(_base_pitches[i] * time_pitch, 0.18, 2.5)

	if _thruster_player != null:
		if _thruster_keepalive > 0.0:
			_thruster_keepalive = maxf(0.0, _thruster_keepalive - unscaled_delta)
			if _thruster_player.playing:
				_thruster_player.pitch_scale = clampf(1.0 * time_pitch, 0.22, 2.0)
			if _thruster_keepalive <= 0.0 and _thruster_player.playing:
				_thruster_player.stop()


func play_impact(world_pos: Vector3, intensity: float = 0.6, is_explosion: bool = false) -> void:
	if not enabled or _players.is_empty():
		return
	if not is_explosion and _cooldown > 0.0:
		return
	if not is_explosion:
		_cooldown = 0.045

	var stream: AudioStream = null
	var vol_offset := 0.0
	var base_pitch := randf_range(0.90, 1.10)

	if is_explosion or intensity >= 0.85:
		stream = custom_explosion_sfx if custom_explosion_sfx != null else _synth_explosion
		vol_offset = 2.0
		base_pitch = randf_range(0.84, 1.02)
	elif intensity <= 0.42:
		stream = custom_snap_sfx if custom_snap_sfx != null else _synth_snap
		vol_offset = -5.0
		base_pitch = randf_range(0.95, 1.20)
	else:
		stream = custom_impact_sfx if custom_impact_sfx != null else _synth_impact
		vol_offset = lerpf(-6.0, 0.0, clampf(intensity, 0.0, 1.0))

	if stream == null:
		return

	var idx := _cursor
	_cursor = (_cursor + 1) % _players.size()
	var p := _players[idx]
	p.stop()
	p.global_position = world_pos
	p.stream = stream
	p.volume_db = master_volume_db + vol_offset
	_base_pitches[idx] = base_pitch
	var time_pitch := lerpf(1.0, clampf(Engine.time_scale, 0.25, 1.0), slow_mo_pitch_follow)
	p.pitch_scale = clampf(base_pitch * time_pitch, 0.18, 2.5)
	p.play()


func play_cannon(world_pos: Vector3) -> void:
	if not enabled or _players.is_empty():
		return
	var stream: AudioStream = custom_cannon_sfx if custom_cannon_sfx != null else _synth_cannon
	if stream == null:
		return

	var idx := _cursor
	_cursor = (_cursor + 1) % _players.size()
	var p := _players[idx]
	p.stop()
	p.global_position = world_pos
	p.stream = stream
	p.volume_db = master_volume_db + 1.0
	var base_pitch := randf_range(0.92, 1.08)
	_base_pitches[idx] = base_pitch
	var time_pitch := lerpf(1.0, clampf(Engine.time_scale, 0.25, 1.0), slow_mo_pitch_follow)
	p.pitch_scale = clampf(base_pitch * time_pitch, 0.18, 2.5)
	p.play()


func update_thruster(world_pos: Vector3, active: bool) -> void:
	if _thruster_player == null:
		return
	if not enabled or not active:
		if not active:
			_thruster_keepalive = 0.0
			if _thruster_player.playing:
				_thruster_player.stop()
		return

	_thruster_keepalive = 0.12
	_thruster_player.global_position = world_pos
	_thruster_player.volume_db = master_volume_db - 6.0
	if not _thruster_player.playing:
		var stream: AudioStream = custom_thruster_sfx if custom_thruster_sfx != null else _synth_thruster
		if stream != null:
			_thruster_player.stream = stream
			_thruster_player.play()


func stop_continuous_sfx() -> void:
	_thruster_keepalive = 0.0
	if _thruster_player != null and _thruster_player.playing:
		_thruster_player.stop()


func _build_procedural_streams() -> void:
	_synth_explosion = _generate_wav(0.65, 22050, func(t: float, _dur: float, rng: RandomNumberGenerator) -> float:
		var env := exp(-t * 4.8)
		var sub := sin(TAU * lerpf(92.0, 26.0, clampf(t * 2.5, 0.0, 1.0)) * t) * exp(-t * 3.8)
		var noise := rng.randf_range(-1.0, 1.0) * env
		return clampf((sub * 0.65 + noise * 0.55) * 0.9, -1.0, 1.0)
	)

	_synth_impact = _generate_wav(0.22, 22050, func(t: float, _dur: float, rng: RandomNumberGenerator) -> float:
		var env := exp(-t * 18.0)
		var thud := sin(TAU * lerpf(145.0, 48.0, clampf(t * 8.0, 0.0, 1.0)) * t)
		var grit := rng.randf_range(-1.0, 1.0) * exp(-t * 28.0)
		return clampf((thud * 0.72 + grit * 0.35) * env, -1.0, 1.0)
	)

	_synth_snap = _generate_wav(0.11, 22050, func(t: float, _dur: float, rng: RandomNumberGenerator) -> float:
		var env := exp(-t * 36.0)
		var crack := sin(TAU * 420.0 * t) * 0.4 + rng.randf_range(-1.0, 1.0) * 0.65
		return clampf(crack * env, -1.0, 1.0)
	)

	_synth_cannon = _generate_wav(0.36, 22050, func(t: float, _dur: float, rng: RandomNumberGenerator) -> float:
		var punch := sin(TAU * lerpf(190.0, 42.0, clampf(t * 7.5, 0.0, 1.0)) * t) * exp(-t * 9.0)
		var blast := rng.randf_range(-1.0, 1.0) * exp(-t * 14.0)
		return clampf((punch * 0.78 + blast * 0.52), -1.0, 1.0)
	)

	_synth_thruster = _generate_wav(0.55, 22050, func(t: float, _dur: float, rng: RandomNumberGenerator) -> float:
		var hum := sin(TAU * 78.0 * t) * 0.22 + sin(TAU * 156.0 * t) * 0.12
		var jet := rng.randf_range(-1.0, 1.0) * 0.42
		return clampf((hum + jet) * 0.85, -1.0, 1.0)
	)
	_synth_thruster.loop_mode = AudioStreamWAV.LOOP_FORWARD
	_synth_thruster.loop_begin = 0
	_synth_thruster.loop_end = int(_synth_thruster.data.size() / 2.0)


func _generate_wav(duration_sec: float, mix_rate: int, sample_fn: Callable) -> AudioStreamWAV:
	var sample_count := maxi(1, int(duration_sec * float(mix_rate)))
	var data := PackedByteArray()
	data.resize(sample_count * 2)

	var rng := RandomNumberGenerator.new()
	rng.seed = 421337

	for i in range(sample_count):
		var t := float(i) / float(mix_rate)
		var s: float = clampf(float(sample_fn.call(t, duration_sec, rng)), -1.0, 1.0)
		var pcm := int(roundf(s * 32767.0))
		data.encode_s16(i * 2, pcm)

	var wav := AudioStreamWAV.new()
	wav.format = AudioStreamWAV.FORMAT_16_BITS
	wav.mix_rate = mix_rate
	wav.stereo = false
	wav.data = data
	return wav
