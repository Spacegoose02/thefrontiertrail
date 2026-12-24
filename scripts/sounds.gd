class_name Sounds
extends Node
## Every sound in the game, worked out from noise when the game starts, so
## there are no sound files.

const RATE := 22050

var _loops := {}
var _wanted := {"rain": 0.0, "wind": 0.0, "fire": 0.0}
var _shots := {}
var _luck := RandomNumberGenerator.new()


func _ready() -> void:
	_luck.seed = 4
	_loops["rain"] = _loop(_noise(2.0, 0.55, 0.0, 0.35))
	_loops["wind"] = _loop(_noise(4.0, 0.035, 0.6, 2.6))
	_loops["fire"] = _loop(_crackle(3.0))
	_shots["thunder"] = _once(_boom(4.5, 0.02, 1.1, 3.2))
	_shots["crack"] = _once(_boom(3.0, 0.16, 1.6, 1.6))
	_shots["rifle"] = _once(_boom(1.6, 0.3, 5.0, 1.8))
	_shots["snap"] = _once(_boom(0.12, 0.8, 40.0, 0.4))
	_shots["strike"] = _once(_boom(0.2, 0.9, 22.0, 0.3))
	_shots["hiss"] = _once(_boom(1.2, 0.7, 3.0, 0.3))


## Sets how loud the weather and the nearest fire should be, from 0 to 1.
func set_around(sky: String, indoors: bool, fire: float) -> void:
	var muffled := 0.35 if indoors else 1.0
	_wanted["rain"] = float({"rain": 0.35, "thunder": 0.7, "downpour": 0.9}.get(sky, 0.0)) * muffled
	_wanted["wind"] = float({"blizzard": 1.0, "thunder": 0.45, "snow": 0.2, "downpour": 0.25}.get(sky, 0.06)) * muffled
	_wanted["fire"] = fire * 0.6


func _process(delta: float) -> void:
	for kind: String in _loops:
		var player: AudioStreamPlayer = _loops[kind]
		var now := move_toward(db_to_linear(player.volume_db), _wanted[kind], delta * 0.6)
		player.volume_db = linear_to_db(maxf(now, 0.0001))
		if now > 0.001 and not player.playing:
			player.play()
		elif now <= 0.001 and player.playing:
			player.stop()


func play(what: String, loud := 1.0) -> void:
	var player: AudioStreamPlayer = _shots[what]
	player.volume_db = linear_to_db(loud)
	player.pitch_scale = _luck.randf_range(0.92, 1.08)
	player.play()


## Thunder comes after the flash, later and softer the farther off it is.
func thunder(kilometers: float) -> void:
	await get_tree().create_timer(kilometers * 2.9, false).timeout
	play("crack" if kilometers < 0.4 else "thunder", clampf(1.1 - kilometers * 0.2, 0.25, 1.0))


func _once(samples: PackedFloat32Array) -> AudioStreamPlayer:
	var player := AudioStreamPlayer.new()
	player.stream = _wave(samples)
	add_child(player)
	return player


func _loop(samples: PackedFloat32Array) -> AudioStreamPlayer:
	var player := _once(samples)
	var wave: AudioStreamWAV = player.stream
	wave.loop_mode = AudioStreamWAV.LOOP_FORWARD
	wave.loop_end = samples.size()
	player.volume_db = -80.0
	return player


func _wave(samples: PackedFloat32Array) -> AudioStreamWAV:
	var bytes := PackedByteArray()
	bytes.resize(samples.size() * 2)
	for i in samples.size():
		bytes.encode_s16(i * 2, int(clampf(samples[i], -1.0, 1.0) * 32000.0))
	var wave := AudioStreamWAV.new()
	wave.format = AudioStreamWAV.FORMAT_16_BITS
	wave.mix_rate = RATE
	wave.data = bytes
	return wave


## Steady noise. A small [param bright] keeps only the low part, and
## [param swell] makes it rise and fall. The ends are blended to loop cleanly.
func _noise(seconds: float, bright: float, swell: float, loud: float) -> PackedFloat32Array:
	var size := int(seconds * RATE)
	var blend := RATE / 4
	var raw := PackedFloat32Array()
	raw.resize(size + blend)
	var low := 0.0
	for i in raw.size():
		low += (_luck.randf_range(-1.0, 1.0) - low) * bright
		raw[i] = low * loud * (1.0 - swell * 0.5 + swell * 0.5 * sin(TAU * i / size))
	for i in blend:
		raw[i] = lerpf(raw[size + i], raw[i], float(i) / blend)
	raw.resize(size)
	return raw


func _crackle(seconds: float) -> PackedFloat32Array:
	var samples := _noise(seconds, 0.06, 0.2, 0.5)
	for pop in 40:
		var at := _luck.randi_range(0, samples.size() - 500)
		var loud := _luck.randf_range(0.1, 0.5)
		for i in 400:
			samples[at + i] += _luck.randf_range(-1.0, 1.0) * loud * exp(-i / 60.0)
	return samples


## A burst that dies away, getting duller as it goes.
func _boom(seconds: float, bright: float, fade: float, loud: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	var low := 0.0
	for i in samples.size():
		var at := float(i) / RATE
		low += (_luck.randf_range(-1.0, 1.0) - low) * maxf(bright * exp(-at * fade), 0.012)
		var end := clampf((seconds - at) * 4.0, 0.0, 1.0)
		samples[i] = low * loud * exp(-at * fade * 0.6) * end * minf(at * 400.0, 1.0) * (1.0 + 0.5 * sin(at * 9.0))
	return samples
