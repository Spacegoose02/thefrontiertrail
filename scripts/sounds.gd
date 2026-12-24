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
	_shots["plop"] = _once(_ring([260.0, 430.0], 0.16, 26.0, 0.5))
	_shots["splash"] = _once(_boom(0.7, 0.45, 6.0, 0.6))
	_shots["swish"] = _once(_boom(0.35, 0.25, 7.0, 0.5))
	_shots["click"] = _once(_boom(0.03, 0.9, 60.0, 0.4))
	_shots["hoof"] = _once(_boom(0.10, 0.22, 42.0, 0.9))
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


## Sounds that come from a place in the world, worked out once when first needed.
static var _waves := {}


static func wave_of(what: String) -> AudioStreamWAV:
	if not _waves.has(what):
		var samples: PackedFloat32Array
		match what:
			"anvil":
				samples = _ring([2140.0, 3370.0, 5230.0, 6810.0], 0.7, 7.0, 0.22)
			"bell":
				samples = _ring([392.0, 786.0, 942.0, 1180.0, 1571.0], 3.2, 1.3, 0.30)
			"chop":
				samples = _ring([180.0, 410.0, 730.0], 0.25, 24.0, 0.5)
			_:
				samples = _fiddle()
		_waves[what] = _wave(samples)
		if what == "fiddle":
			_waves[what].loop_mode = AudioStreamWAV.LOOP_FORWARD
			_waves[what].loop_end = samples.size()
	return _waves[what]


## Struck metal or wood: a few pitches that die away, the high ones first.
static func _ring(pitches: Array[float], seconds: float, fade: float, loud: float) -> PackedFloat32Array:
	var samples := PackedFloat32Array()
	samples.resize(int(seconds * RATE))
	for i in samples.size():
		var at := float(i) / RATE
		var sum := 0.0
		for k in pitches.size():
			sum += sin(TAU * pitches[k] * at) * exp(-at * fade * (1.0 + 0.6 * k)) / (1.0 + 0.5 * k)
		samples[i] = sum * loud * minf(at * 900.0, 1.0) * clampf((seconds - at) * 12.0, 0.0, 1.0)
	return samples


## A made-up reel in D, two parts of eight bars, for one fiddle.
static func _fiddle() -> PackedFloat32Array:
	# Steps above the low D string, an eighth note each. -1 holds the last note.
	var tune: Array[int] = [
		12, 16, 19, 16, 24, 19, 16, 19, 21, 23, 24, 21, 19, -1, 16, 14,
		12, 16, 19, 16, 24, 19, 16, 12, 14, 16, 14, 11, 7, -1, 9, 11,
		12, 16, 19, 16, 24, 19, 16, 19, 21, 23, 24, 21, 19, -1, 24, 26,
		28, 26, 24, 21, 19, 16, 14, 16, 12, -1, 12, 14, 12, -1, 19, 21,
		24, -1, 28, 24, 26, 24, 21, 19, 21, -1, 24, 21, 19, 16, 14, 12,
		24, -1, 28, 24, 26, 24, 21, 24, 26, 28, 26, 23, 19, -1, 21, 23,
		24, -1, 28, 24, 26, 24, 21, 19, 21, 24, 21, 19, 16, 19, 16, 14,
		12, 16, 19, 16, 14, 11, 7, 11, 12, -1, 12, 14, 12, -1, 7, 9,
	]
	var note := int(0.155 * RATE)
	var samples := PackedFloat32Array()
	samples.resize(note * tune.size())
	var phase := 0.0
	var pitch := 293.66
	var low := 0.0
	var since := 0
	for n in tune.size():
		if tune[n] >= 0:
			pitch = 146.83 * pow(2.0, tune[n] / 12.0)
			since = 0
		for i in note:
			var at := float(since) / RATE
			since += 1
			var shake := 1.0 + 0.0045 * sin(TAU * 5.6 * at) * clampf(at * 5.0, 0.0, 1.0)
			phase = fposmod(phase + pitch * shake / RATE, 1.0)
			# A bowed string is close to a saw wave, softened by the wooden body.
			low += ((phase * 2.0 - 1.0) - low) * 0.34
			var bow := minf(at * 28.0, 1.0) * (0.72 + 0.28 * exp(-at * 9.0))
			if i > note - 180 and (n + 1 == tune.size() or tune[n + 1] >= 0):
				bow *= 0.45 + 0.55 * (note - i) / 180.0
			samples[n * note + i] = low * bow * (0.17 if n % 4 == 0 else 0.13)
	return samples


static func _wave(samples: PackedFloat32Array) -> AudioStreamWAV:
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
