class_name People
extends Node3D
## The people you meet, dressed for 1849. They face along negative z, shift their
## weight a little, and turn their heads toward you when you come near.

const SKIN := Color(0.72, 0.53, 0.44)
const BROWN_SKIN := Color(0.38, 0.24, 0.17)
const LINEN := Color(0.84, 0.80, 0.71)
const LEATHER := Color(0.17, 0.12, 0.09)
const HEAD_AT := 1.625
## How far a sitting person's hips come down, onto a bench.
const SIT_DROP := 0.46
const NOTICES := 6.5
const GREETS := 3.6
const GREETING_TIME := 1.7
const WALK_SPEED := 1.15
## Points around the head, set closer together at the face, that hats and beards
## are fitted to. tools/make_people.py measures them.
const AROUND := 36
const UP := 32
## The faces in art/people, and the color of each one's hands.
const MEN: Array[String] = ["man1", "man2", "man3"]
const WOMEN: Array[String] = ["woman1", "woman2"]
const TONES: Array[Color] = [
	Color("c4917a"), Color("b58873"), Color("b7876f"), Color("c08a6a"), Color("5e3d2b"), Color("693c28"),
	Color("c59a83"), Color("bd9077"), Color("b88b73"), Color("6b3f2c"),
]
## Layers of a beard or of cropped hair.
const FUR := 7

## You have just come close enough to be greeted.
signal noticed
## The end of the way given to [method go].
signal arrived

## What they are busy with while they stand: "" for nothing, or talk, sit, sweep,
## hammer, fiddle or pump.
var doing := ""
## Whom they turn to while talking to each other, or INF for nobody.
var attention := Vector3.INF
## Everyone's pace is a little different, and children run.
var speed := WALK_SPEED

var _look: Dictionary
var _head := Node3D.new()
var _time := 0.0
var _turned := 0.0
var _tilted := 0.0
var _met := false
var _greeting := 0.0
var _body := Node3D.new()
var _face_mesh := MeshInstance3D.new()
var _skirt: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _land: Land
var _path: Array[Vector3] = []
var _next := 0
var _resting := 0.0
## Somewhere to be, as points to pass. Where [member _fixed] is true the height of
## the point counts, as on floors and steps. Elsewhere they walk on the ground.
var _way: Array[Vector3] = []
var _fixed: Array[bool] = []
var _held: Array[Node3D] = []
var _sitting := 0.0
var _blocked := 0.0
var _last_beat := 0
var _pace := 0.0
var _step := 0.0
## The bare head, kept so that hair and features can follow its shape.
var _face: Array[PackedVector3Array] = []


## Looks: woman, skin, coat, vest, legs, hair, hat, hat_style (felt, top or straw),
## beard, apron, shawl, sleeves (rolled up, no coat), arms (down, clasped or hip),
## tall, head (bigger on a child), works (swings a hammer) and curly (short, tight hair).
static func figure(look: Dictionary) -> People:
	return People.new(look)


func _init(look: Dictionary) -> void:
	_look = look.duplicate()
	add_child(_body)
	_choose_face()
	var kit := MeshKit.new()
	if look.get("woman", false):
		_dress(kit)
	else:
		_suit(kit)
	_body.add_child(kit.node())
	_arms()
	_head.position.y = HEAD_AT - 0.10
	_body.add_child(_head)
	_head.scale = Vector3.ONE * float(look.get("head", 1.0))
	var skull := Node3D.new()
	skull.position.y = 0.10
	_head.add_child(skull)
	_make_head(skull)
	scale = Vector3.ONE * float(look.get("tall", 0.94 if look.get("woman", false) else 1.0))
	_time = absf(hash(str(look))) * 0.001


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	var turn := sin(_time * 0.23) * 0.22
	var tilt := 0.0
	var away := INF
	if camera != null:
		var to := to_local(camera.global_position) - Vector3.UP * HEAD_AT
		away = to.length()
		if away < NOTICES and to.z < 0.8:
			turn = clampf(atan2(-to.x, -to.z), -1.1, 1.1)
			tilt = clampf(atan2(to.y, Vector2(to.x, to.z).length()), -0.35, 0.3)
			if away < GREETS and not _met:
				_met = true
				_greeting = GREETING_TIME
				noticed.emit()
	if away > NOTICES * 1.5:
		_met = false
	if attention != Vector3.INF and away > GREETS:
		var them := to_local(attention)
		turn = clampf(atan2(-them.x, -them.z), -1.0, 1.0)
		tilt = 0.04 * sin(_time * 2.3)
	_greeting = maxf(_greeting - delta, 0.0)
	var greet := sin(PI * _greeting / GREETING_TIME)
	var ease_in := 1.0 - exp(-4.0 * delta)
	_turned = lerpf(_turned, turn, ease_in)
	_tilted = lerpf(_tilted, tilt, ease_in)
	_head.rotation = Vector3(_tilted - 0.16 * greet, _turned, 0.0)
	var blink := fmod(_time, 4.3)
	_face_mesh.set_blend_shape_value(0, clampf(minf(blink, 0.20 - blink) * 12.0, 0.0, 1.0))
	_face_mesh.set_blend_shape_value(1, 0.25 + 0.7 * greet)
	_body.scale.z = 1.0 + 0.012 * sin(_time * 1.6)

	var pace := 0.0
	if not _way.is_empty():
		pace = _walk_on(delta, camera)
	elif not _path.is_empty():
		pace = _stroll(delta, camera)
	_pace = lerpf(_pace, pace / WALK_SPEED, 1.0 - exp(-7.0 * delta))
	_sitting = lerpf(_sitting, 1.0 if doing == "sit" and _way.is_empty() and not _hips.is_empty() else 0.0, 1.0 - exp(-5.0 * delta))
	_move_limbs(greet)


## Walks toward the next point of the path, and waits if you are in the way.
func _stroll(delta: float, camera: Camera3D) -> float:
	var to := _path[_next] - position
	to.y = 0.0
	if to.length() < 0.3:
		_next = (_next + 1) % _path.size()
		_resting = 2.5 + fmod(_time, 3.0)
	_resting = maxf(_resting - delta, 0.0)
	if _resting > 0.0:
		return 0.0
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-3.0 * delta))
	if camera != null:
		var you := to_local(camera.global_position)
		if you.z < 0.5 and you.z > -1.9 and absf(you.x) < 0.9:
			return 0.0
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, rotation.y)
	if ahead.dot(to.normalized()) > 0.6:
		position += ahead * WALK_SPEED * delta
		position.y = _land.height(position.x, position.z)
		return WALK_SPEED
	return 0.0


## Sets off along a way. They emit [signal arrived] at the end of it.
func go(land: Land, way: Array[Vector3], fixed: Array[bool]) -> void:
	_land = land
	_way = way.duplicate()
	_fixed = fixed.duplicate()


## True once each time a hammer comes down.
func beat_fell() -> bool:
	var beat := int(_time * 0.75 + 0.13)
	var fell := beat != _last_beat
	_last_beat = beat
	return fell and _pace < 0.1


func is_walking() -> bool:
	return not _way.is_empty()


## Stands somewhere at once, without walking there.
func stand(at: Vector3, facing: float) -> void:
	_way.clear()
	_fixed.clear()
	position = at
	rotation.y = facing


func _walk_on(delta: float, camera: Camera3D) -> float:
	var to := _way[0] - position
	var rise := to.y
	to.y = 0.0
	var left := to.length()
	if left < 0.16:
		_way.pop_front()
		_fixed.pop_front()
		if _way.is_empty():
			arrived.emit()
		return speed
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-8.0 * delta))
	if camera != null:
		var you := to_local(camera.global_position)
		if you.z < 0.4 and you.z > -1.5 and absf(you.x) < 0.6 and absf(you.y) < 2.4:
			_blocked += delta
			# Nobody waits for ever. They squeeze by.
			if _blocked < 6.0:
				return 0.0
		else:
			_blocked = maxf(_blocked - delta, 0.0)
	var step := minf(speed * delta, left)
	position += to / left * step
	if _fixed[0]:
		position.y += rise * step / left
	else:
		position.y = _land.height(position.x, position.z)
	return speed


## Puts something in their hands: broom, basket, mug, sack, letter, fiddle or
## nothing. It goes with them until they are given something else.
func hold(what: String) -> void:
	for one in _held:
		one.queue_free()
	_held.clear()
	if what == "":
		return
	var right := MeshKit.new()
	# The middle of the closed hand, measured from the elbow.
	var hand := Vector3(-0.01, -0.31, -0.10)
	match what:
		"broom":
			right.of(MeshKit.WOOD).limb([hand + Vector3(-0.10, 0.55, 0.10), hand + Vector3(0.06, -0.62, -0.30)], [0.013, 0.014], Color(0.50, 0.38, 0.24), 7)
			right.of(MeshKit.STRAW).cone(0.10, 0.03, 0.30, 12, hand + Vector3(0.075, -0.72, -0.335), Color(0.66, 0.54, 0.30), Basis(Vector3.RIGHT, 0.33))
		"basket":
			right.of(MeshKit.STRAW).cone(0.12, 0.17, 0.17, 16, hand + Vector3(0, -0.27, 0), Color(0.52, 0.38, 0.21))
			right.ring(0.155, 0.17, hand + Vector3(0, -0.19, 0), Color(0.42, 0.30, 0.17), 18)
			right.of(MeshKit.CLOTH).ball(Vector3(0.13, 0.05, 0.13), hand + Vector3(0, -0.18, 0), LINEN)
		"mug":
			right.of(MeshKit.SMOOTH, 0.5).cone(0.045, 0.04, 0.11, 14, hand + Vector3(-0.03, 0.02, -0.03), Room.TIN)
		"sack":
			right.of(MeshKit.CLOTH).ball(Vector3(0.17, 0.24, 0.14), hand + Vector3(0.03, -0.20, 0), Room.CLOTH, Basis.IDENTITY, 0.02)
		"letter":
			right.of(MeshKit.CLOTH).box(Vector3(0.012, 0.11, 0.16), hand + Vector3(-0.03, -0.02, -0.05), Color(0.86, 0.81, 0.69))
		"fiddle":
			right.of(MeshKit.WOOD).limb([hand + Vector3(-0.30, 0.02, -0.02), hand + Vector3(0.34, 0.02, 0.02)], [0.006, 0.006], Color(0.35, 0.20, 0.11), 6)
			var body := MeshKit.new()
			var tone := Color(0.40, 0.19, 0.08)
			body.of(MeshKit.SMOOTH, 0.7)
			body.ball(Vector3(0.105, 0.03, 0.10), Vector3(-0.10, 1.475, -0.17), tone)
			body.ball(Vector3(0.085, 0.03, 0.09), Vector3(-0.15, 1.475, -0.31), tone)
			body.limb([Vector3(-0.15, 1.50, -0.34), Vector3(-0.23, 1.51, -0.60)], [0.016, 0.013], Color(0.10, 0.07, 0.06), 7)
			var fiddle := body.node()
			_body.add_child(fiddle)
			_held.append(fiddle)
	var node := right.node()
	_elbows[1].add_child(node)
	_held.append(node)


func _move_limbs(greet: float) -> void:
	_step += _pace * get_process_delta_time() * WALK_SPEED * PI / 0.70
	var stride := sin(_step)
	var sway := sin(_time * 0.7) * 0.02
	_body.position.y = -0.022 * absf(stride) * _pace - SIT_DROP * _sitting
	_body.rotation = Vector3(0, 0, sway * 0.4 + 0.015 * cos(_step) * _pace)
	if _skirt != null:
		_skirt.rotation = Vector3(0.035 * stride, 0.05 * cos(_step), 0.03 * sin(_step * 0.5)) * _pace
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		if not _hips.is_empty():
			_hips[i].rotation.x = 0.36 * stride * side * _pace + 0.03 * _pace
			_knees[i].rotation.x = -0.75 * maxf(cos(_step) * side, 0.0) * _pace - 0.06 * _pace
			_hips[i].rotation.x += 1.42 * _sitting
			_knees[i].rotation.x -= 1.36 * _sitting
		_shoulders[i].rotation = Vector3(-0.32 * stride * side * _pace + sway * side * 0.6, 0, 0)
		_elbows[i].rotation = Vector3(0.22 * _pace, 0, 0)
	var pose: String = _look.get("arms", "clasped" if _look.get("woman", false) else "down")
	if _look.get("works", false):
		# Lifts the hammer slowly and brings it down hard.
		var beat := fmod(_time * 0.75, 1.0)
		var up := smoothstep(0.0, 0.72, beat) if beat < 0.75 else 1.0 - smoothstep(0.75, 0.88, beat)
		_shoulders[1].rotation.x = lerpf(0.42, 1.55, up)
		_elbows[1].rotation.x = lerpf(0.72, 1.45, up)
	elif _pace < 0.3 and doing != "" and doing != "sit":
		_gesture()
	elif pose != "clasped" and greet > 0.0:
		var free := 0 if pose == "hip" else 1
		_shoulders[free].rotation.x += 0.45 * greet
		_elbows[free].rotation.x += 1.75 * greet
		_elbows[free].rotation.z += (0.25 * sin(_time * 9.0) + 0.1) * greet * (1.0 if free == 0 else -1.0)


## The arms, for whatever they are doing where they stand.
func _gesture() -> void:
	var swing := sin(_time * 2.6)
	match doing:
		"talk":
			var much := 0.5 + 0.5 * sin(_time * 0.9)
			_shoulders[1].rotation.x += 0.30 * much
			_elbows[1].rotation.x += (0.95 + 0.25 * sin(_time * 3.1)) * much
		"sweep":
			_shoulders[0].rotation = Vector3(0.50, 0, 0.30 + 0.10 * swing)
			_elbows[0].rotation.x = 1.0
			_shoulders[1].rotation = Vector3(0.42 + 0.16 * swing, 0, -0.12)
			_elbows[1].rotation.x = 0.55
			_body.rotation.y = 0.12 * swing
		"hammer":
			var beat := fmod(_time * 0.75, 1.0)
			var up := smoothstep(0.0, 0.72, beat) if beat < 0.75 else 1.0 - smoothstep(0.75, 0.88, beat)
			_shoulders[1].rotation.x = lerpf(0.42, 1.55, up)
			_elbows[1].rotation.x = lerpf(0.72, 1.45, up)
		"pump":
			for i in 2:
				_shoulders[i].rotation.x = 0.95 + 0.35 * swing
				_elbows[i].rotation.x = 0.55 - 0.2 * swing
		"fiddle":
			var bow := sin(_time * 7.5) * (0.7 + 0.3 * sin(_time * 1.1))
			_shoulders[0].rotation = Vector3(1.05, 0.25, 0.0)
			_elbows[0].rotation.x = 0.85
			_shoulders[1].rotation = Vector3(0.95, 0, 0.42 + 0.10 * bow)
			_elbows[1].rotation = Vector3(1.05, 0.35 * bow, 0)
			_head.rotation.z = 0.12


## Sets someone walking from point to point, around and around.
func stroll(land: Land, path: Array[Vector3]) -> void:
	_land = land
	_path = path
	position = path[0]
	_next = 1


## A part that turns around [param at], which is measured in the standing body.
func _joint(kit: MeshKit, parent: Node3D, at: Vector3, parent_at := Vector3.ZERO) -> Node3D:
	var joint := Node3D.new()
	joint.position = at - parent_at
	var part := kit.node()
	part.position = -at
	joint.add_child(part)
	parent.add_child(joint)
	return joint


## One level slice of a body. [param open] leaves a gap at the front, in radians.
static func _slice(
	y: float, wide: float, deep: float, forward := 0.0, open := 0.0, sides := 24,
	folds := 0.0, square := 0.0
) -> PackedVector3Array:
	var row := PackedVector3Array()
	for i in sides:
		var angle := i * TAU / sides
		if open > 0.0:
			angle = lerpf(open, TAU - open, float(i) / (sides - 1))
		var out := 1.0 + folds * cos(angle * 13.0)
		# Shoulders and hips are a little squarer than an ellipse.
		out *= 1.0 + square * absf(sin(angle * 2.0)) * 0.5
		row.append(Vector3(sin(angle) * wide * out, y, -cos(angle) * deep * out - forward))
	return row


func _suit(kit: MeshKit) -> void:
	var coat: Color = _look.get("coat", Color(0.27, 0.27, 0.32))
	var legs: Color = _look.get("legs", Color(0.31, 0.26, 0.21))
	var vest: Color = _look.get("vest", coat.lightened(0.14))
	var rolled: bool = _look.get("sleeves", false)
	for side: float in [-1.0, 1.0]:
		var knee := Vector3(side * 0.108, 0.49, -0.014)
		var hip := Vector3(side * 0.092, 0.92, 0.0)
		var thigh := MeshKit.new()
		thigh.surface = MeshKit.CLOTH
		thigh.limb([Vector3(side * 0.088, 0.95, 0.0), Vector3(side * 0.10, 0.74, -0.008), knee],
			[0.098, 0.090, 0.071], legs, 12)
		_hips.append(_joint(thigh, _body, hip))
		var shin := MeshKit.new()
		shin.surface = MeshKit.CLOTH
		shin.limb([knee + Vector3.UP * 0.02, Vector3(side * 0.112, 0.28, 0.006), Vector3(side * 0.114, 0.115, 0.012)],
			[0.070, 0.067, 0.068], legs, 12)
		_boot(shin, side * 0.114)
		_knees.append(_joint(shin, _hips.back(), knee, hip))
	# Shirt and waistcoat.
	kit.skin([
		_slice(0.90, 0.0, 0.0), _slice(0.90, 0.150, 0.110), _slice(0.98, 0.166, 0.118),
	], legs)
	kit.skin([
		_slice(0.955, 0.168, 0.121, 0.0), _slice(1.08, 0.166, 0.122, 0.002),
		_slice(1.22, 0.186, 0.132, 0.006), _slice(1.34, 0.192, 0.122, 0.002, 0.0, 24, 0.0, 0.10),
		_slice(1.415, 0.165, 0.095, -0.004), _slice(1.455, 0.085, 0.072, -0.008),
		_slice(1.475, 0.058, 0.060, -0.008),
	], LINEN if rolled else vest)
	# The white shirt front, collar and necktie.
	kit.skin([
		_slice(1.29, 0.0, 0.0, 0.130), _slice(1.36, 0.030, 0.012, 0.112),
		_slice(1.455, 0.052, 0.020, 0.062), _slice(1.47, 0.0, 0.0, 0.055),
	], LINEN)
	kit.skin([_slice(1.44, 0.076, 0.074, -0.004), _slice(1.492, 0.069, 0.069, -0.004, 0.0, 24)], LINEN, true, true)
	var tie: Color = _look.get("tie", Color(0.16, 0.12, 0.13))
	for side: float in [-1.0, 1.0]:
		kit.limb([Vector3(0, 1.447, -0.090), Vector3(side * 0.042, 1.440, -0.092)], [0.009, 0.020], tie, 8, 0.6)
	if rolled:
		for side: float in [-1.0, 1.0]:
			kit.limb([
				Vector3(side * 0.095, 0.99, -0.112), Vector3(side * 0.10, 1.22, -0.127),
				Vector3(side * 0.10, 1.31, -0.121), Vector3(side * 0.10, 1.39, -0.103),
				Vector3(side * 0.096, 1.452, -0.045), Vector3(side * 0.095, 1.458, 0.03),
				Vector3(side * 0.088, 1.36, 0.122), Vector3(side * 0.06, 0.99, 0.124),
			], [0.013, 0.013, 0.013, 0.013, 0.013, 0.013, 0.013, 0.013], LEATHER.lightened(0.12), 6, 0.5)
	else:
		for i in 4:
			kit.ball(Vector3(0.008, 0.008, 0.005), Vector3(0, 1.04 + i * 0.065, -0.127 - 0.004 * mini(i, 2)), Color(0.62, 0.52, 0.32))
		_coat(kit, coat)
	if _look.has("apron"):
		_apron(kit, 0.185, 0.137, 0.50, 1.30)


func _coat(kit: MeshKit, coat: Color) -> void:
	kit.skin([
		_slice(0.62, 0.240, 0.195, -0.012, 0.42, 26, 0.02), _slice(0.80, 0.214, 0.158, -0.008, 0.36, 26, 0.015),
		_slice(0.97, 0.190, 0.142, -0.002, 0.30, 26), _slice(1.08, 0.182, 0.138, 0.0, 0.28, 26),
		_slice(1.22, 0.202, 0.149, 0.004, 0.34, 26), _slice(1.34, 0.209, 0.139, 0.0, 0.46, 26, 0.0, 0.10),
		_slice(1.418, 0.182, 0.111, -0.006, 0.50, 26), _slice(1.468, 0.094, 0.086, -0.008, 0.5, 26),
	], coat, false, true)
	# Turned-down collar and lapels.
	var dark := coat.darkened(0.22)
	kit.skin([
		_slice(1.425, 0.115, 0.104, -0.010, 0.62, 22), _slice(1.472, 0.098, 0.092, -0.010, 0.55, 22),
		_slice(1.492, 0.082, 0.082, -0.010, 0.5, 22),
	], dark, false, true)
	for side: float in [-1.0, 1.0]:
		var rows: Array[PackedVector3Array] = [
			PackedVector3Array([Vector3(side * 0.050, 1.10, -0.146), Vector3(side * 0.062, 1.10, -0.144)]),
			PackedVector3Array([Vector3(side * 0.060, 1.24, -0.160), Vector3(side * 0.118, 1.27, -0.142)]),
			PackedVector3Array([Vector3(side * 0.066, 1.35, -0.140), Vector3(side * 0.135, 1.36, -0.118)]),
			PackedVector3Array([Vector3(side * 0.056, 1.445, -0.094), Vector3(side * 0.095, 1.44, -0.080)]),
		]
		kit.skin(rows, dark, false, true)


func _boot(kit: MeshKit, x: float) -> void:
	kit.of(MeshKit.SMOOTH, 0.25)
	kit.limb([Vector3(x, 0.05, 0.035), Vector3(x, 0.17, 0.018)], [0.046, 0.056], LEATHER, 10)
	kit.limb([
		Vector3(x, 0.045, 0.045), Vector3(x, 0.058, -0.03), Vector3(x, 0.046, -0.10),
		Vector3(x, 0.036, -0.155),
	], [0.040, 0.046, 0.045, 0.036], LEATHER, 10, 0.95)
	kit.box(Vector3(0.082, 0.018, 0.24), Vector3(x, 0.009, -0.058), LEATHER.darkened(0.4))
	kit.of(MeshKit.CLOTH)


func _dress(kit: MeshKit) -> void:
	var cloth: Color = _look.get("coat", Color(0.4, 0.3, 0.3))
	for side: float in [-1.0, 1.0]:
		_boot(kit, side * 0.09)
	var skirt := MeshKit.new()
	skirt.surface = MeshKit.CLOTH
	skirt.skin([
		_slice(0.03, 0.435, 0.415, -0.03, 0.0, 78, 0.045), _slice(0.30, 0.375, 0.350, -0.025, 0.0, 78, 0.042),
		_slice(0.60, 0.305, 0.275, -0.018, 0.0, 78, 0.036), _slice(0.86, 0.232, 0.200, -0.010, 0.0, 78, 0.028),
		_slice(0.99, 0.178, 0.150, -0.004, 0.0, 78, 0.018), _slice(1.045, 0.128, 0.104, 0.0, 0.0, 78),
	], cloth, true, true)
	if _look.has("apron"):
		_apron(skirt, 0.0, 0.0, 0.16, 1.05)
	_skirt = _joint(skirt, _body, Vector3(0, 1.04, 0))
	kit.skin([
		_slice(1.035, 0.131, 0.107), _slice(1.12, 0.140, 0.112, 0.004), _slice(1.22, 0.160, 0.130, 0.014),
		_slice(1.29, 0.166, 0.128, 0.014), _slice(1.36, 0.168, 0.104, 0.002, 0.0, 24, 0.0, 0.08),
		_slice(1.42, 0.138, 0.085, -0.004), _slice(1.458, 0.072, 0.066, -0.008),
		_slice(1.475, 0.052, 0.054, -0.008),
	], cloth.lightened(0.03))
	kit.skin([_slice(1.03, 0.134, 0.110), _slice(1.06, 0.133, 0.109)], cloth.darkened(0.25))
	# A white collar with a pin.
	kit.skin([
		_slice(1.415, 0.122, 0.104, -0.004, 0.0, 24, 0.03), _slice(1.462, 0.076, 0.072, -0.007),
		_slice(1.488, 0.060, 0.061, -0.007),
	], LINEN, true, true)
	kit.ball(Vector3(0.010, 0.010, 0.006), Vector3(0, 1.452, -0.078), Color(0.68, 0.54, 0.28))
	if _look.has("shawl"):
		var shawl: Color = _look["shawl"]
		kit.skin([
			_slice(1.05, 0.262, 0.185, -0.02, 0.55, 40, 0.03), _slice(1.18, 0.252, 0.175, -0.01, 0.38, 40, 0.02),
			_slice(1.32, 0.226, 0.152, 0.0, 0.26, 40, 0.01), _slice(1.42, 0.160, 0.116, -0.008, 0.30, 40),
			_slice(1.465, 0.092, 0.090, -0.014, 0.5, 40),
		], shawl, false, true)


## A cloth hung from the waist, following whatever is under it.
func _apron(kit: MeshKit, wide: float, deep: float, bottom: float, top: float) -> void:
	var cloth: Color = _look["apron"]
	var rows: Array[PackedVector3Array] = []
	for i in 8:
		var y := lerpf(bottom, top, i / 7.0)
		var row := PackedVector3Array()
		var x := wide + 0.02
		var z := deep + 0.018 + maxf(0.95 - y, 0.0) * 0.05
		var reach := 0.95 if y < 1.05 else 0.62
		if wide == 0.0:
			# The spread of the skirt.
			var down := clampf((1.045 - y) / 1.0, 0.0, 1.0)
			x = lerpf(0.142, 0.462, pow(down, 0.62))
			z = lerpf(0.120, 0.420, pow(down, 0.62))
			reach = 0.80
		for k in 15:
			var angle := lerpf(-reach, reach, k / 14.0)
			var fold := 1.0 + 0.012 * cos(angle * 16.0) * clampf(1.05 - y, 0.0, 1.0)
			row.append(Vector3(sin(angle) * x * fold, y, -cos(angle) * z * fold))
		rows.append(row)
	kit.skin(rows, cloth, false, true)
	var waist := wide + 0.024 if wide > 0.0 else 0.142
	var belly := deep + 0.024 if wide > 0.0 else 0.120
	kit.skin([_slice(1.028, waist, belly), _slice(1.060, waist, belly)], cloth.darkened(0.08))


func _arms() -> void:
	var woman: bool = _look.get("woman", false)
	var rolled: bool = _look.get("sleeves", false)
	var bare: Color = _look.get("skin", SKIN)
	var cloth: Color = _look.get("coat", Color(0.27, 0.27, 0.32))
	if rolled:
		cloth = LINEN
	var pose: String = _look.get("arms", "clasped" if woman else "down")
	var wide := 0.158 if woman else 0.192
	var thick := 0.86 if woman else 1.0
	for side: float in [-1.0, 1.0]:
		var shoulder := Vector3(side * wide, 1.372, 0.004)
		var elbow := Vector3(side * (wide + 0.075), 1.105, 0.045)
		var wrist := Vector3(side * (wide + 0.070), 0.865, -0.035)
		var reach := Vector3(-side * 0.10, -1.0, -0.16)
		if pose == "clasped":
			elbow = Vector3(side * (wide + 0.085), 1.12, 0.02)
			wrist = Vector3(side * 0.072, 1.035, -0.205)
			reach = Vector3(-side * 0.9, -0.28, -0.12)
		elif pose == "hip" and side > 0.0:
			elbow = Vector3(side * (wide + 0.185), 1.145, 0.06)
			wrist = Vector3(side * (wide + 0.035), 0.995, -0.035)
			reach = Vector3(-side * 0.55, -0.45, -0.75)
		var end := wrist
		var upper := MeshKit.new()
		upper.surface = MeshKit.CLOTH
		var kit := MeshKit.new()
		kit.surface = MeshKit.CLOTH
		if rolled:
			end = elbow.lerp(wrist, 0.22)
			kit.limb([elbow, elbow.lerp(wrist, 0.45), wrist], [0.042, 0.041, 0.028], bare, 10)
			kit.limb([elbow, end], [0.060, 0.056], cloth.darkened(0.06), 12)
		var wrapped := 1.12 if _look.has("shawl") else 1.0
		upper.limb([
			shoulder + Vector3(-side * 0.035, 0.012, 0), shoulder + Vector3(side * 0.012, -0.055, 0.004),
			shoulder.lerp(elbow, 0.6), elbow,
		], [0.066 * thick * wrapped, 0.068 * thick * wrapped, 0.060 * thick * wrapped, 0.055 * thick * wrapped],
			_look.get("shawl", cloth), 12)
		if not rolled:
			kit.limb([elbow, elbow.lerp(end, 0.5), end], [0.055 * thick, 0.050 * thick, 0.045 * thick], cloth, 12)
		if not rolled:
			kit.limb([wrist, wrist + (wrist - elbow).normalized() * 0.016], [0.040 * thick, 0.036 * thick], LINEN, 10)
		kit.of(MeshKit.SMOOTH)
		_hand(kit, wrist + (wrist - elbow).normalized() * 0.018, reach.normalized(), side, bare, thick)
		if side > 0.0 and _look.get("works", false):
			# A hammer held across the palm.
			var grip := wrist + reach.normalized() * 0.09
			kit.limb([grip + Vector3(0, 0, 0.12), grip + Vector3(0, 0, -0.24)], [0.014, 0.014], Color(0.42, 0.30, 0.19), 7)
			kit.box(Vector3(0.055, 0.15, 0.055), grip + Vector3(0, 0, -0.24), Color(0.17, 0.17, 0.18))
		_shoulders.append(_joint(upper, _body, shoulder))
		_elbows.append(_joint(kit, _shoulders.back(), elbow, shoulder))


func _hand(kit: MeshKit, wrist: Vector3, reach: Vector3, side: float, bare: Color, size: float) -> void:
	# The palm faces the body, so the hand is thin from side to side.
	var across := Vector3.FORWARD - reach * Vector3.FORWARD.dot(reach)
	across = across.normalized() if across.length() > 0.3 else Vector3.UP
	var inward := reach.cross(across) * side
	var knuckles := wrist + reach * 0.078 * size
	kit.limb([wrist, wrist + reach * 0.03, knuckles], [0.025 * size, 0.032 * size, 0.030 * size], bare, 10, 0.95)
	for i in 4:
		var beside := across * (0.024 - i * 0.0155) * size
		var long: float = [0.066, 0.074, 0.069, 0.054][i] * size
		var root := knuckles + beside
		kit.limb([
			root, root + reach * long * 0.5 + inward * 0.004, root + reach * long + inward * 0.020,
		], [0.0098 * size, 0.0092 * size, 0.0072 * size], bare, 7)
	var thumb := wrist + reach * 0.026 + across * 0.026 * size
	kit.limb([thumb, thumb + reach * 0.03 + across * 0.014, thumb + reach * 0.058 + across * 0.014 + inward * 0.01],
		[0.013 * size, 0.011 * size, 0.008 * size], bare, 7)


## Picks one of the faces to suit the look, always the same one for each person.
func _choose_face() -> void:
	var woman: bool = _look.get("woman", false)
	var skin: Color = _look.get("skin", SKIN)
	var hair: Color = _look.get("hair", Color(0.24, 0.17, 0.12))
	var pick := absi(hash(str(_look)))
	var grey := hair.s < 0.22 and hair.v > 0.4
	var who := ""
	if float(_look.get("head", 1.0)) > 1.04:
		who = "girl" if woman else "boy"
	elif skin.v < 0.6:
		who = "woman4" if woman else ("man6" if grey or pick % 2 else "man5")
	elif woman:
		who = "woman3" if grey else WOMEN[pick % WOMEN.size()]
	else:
		who = "man4" if grey else MEN[pick % MEN.size()]
	_look["face"] = who
	_face_mesh.mesh = load("res://art/people/%s.res" % who)
	_look["skin"] = TONES[int(_face_mesh.mesh.get_meta("skin"))]


func _make_head(skull: Node3D) -> void:
	var woman: bool = _look.get("woman", false)
	var hair: Color = _look.get("hair", Color(0.24, 0.17, 0.12))
	var points: PackedVector3Array = _face_mesh.mesh.get_meta("around")
	for r in UP + 1:
		_face.append(points.slice(r * AROUND, (r + 1) * AROUND))
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/skin.gdshader")
	skin.set_shader_parameter("skins", preload("res://art/people/skins.jpg"))
	skin.set_shader_parameter("layer", float(_face_mesh.mesh.get_meta("skin")))
	var eyes := StandardMaterial3D.new()
	eyes.albedo_texture = preload("res://art/people/eyes.png")
	eyes.albedo_color = Color(0.86, 0.86, 0.86)
	eyes.roughness = 0.2
	_face_mesh.set_surface_override_material(0, skin)
	_face_mesh.set_surface_override_material(1, eyes)
	_face_mesh.set_surface_override_material(2, _locks("eyebrow001" if woman else "eyebrow010", hair.darkened(0.3) * 3.0))
	_face_mesh.set_surface_override_material(3, _locks("eyelashes01", Color(0.10, 0.07, 0.05) * 3.0))
	skull.add_child(_face_mesh)

	# The rest of the neck, down inside the collar.
	var neck := MeshKit.new()
	var thin := 0.86 if woman else 1.0
	neck.limb([Vector3(0, -0.23, 0.022), Vector3(0, -0.115, 0.022)], [0.060 * thin, 0.050 * thin], _look["skin"], 16)
	skull.add_child(neck.node())

	var hat: bool = _look.has("hat")
	var path := "res://art/people/%s_hair.res" % _look["face"]
	if ResourceLoader.exists(path):
		var locks := MeshInstance3D.new()
		locks.mesh = load(path)
		var paint := _locks(String(locks.mesh.get_meta("picture")).get_basename(), hair)
		if hat:
			# A hat covers the crown, and a bonnet all but the front.
			paint.set_shader_parameter("hidden", Vector4(0, 0.35, 0.94, 0.012) if woman else Vector4(0, 1, 0, 0.060))
		locks.material_override = paint
		skull.add_child(locks)
	else:
		_grow(skull, hair, true, func(a: float, p: Vector3) -> float: return _hair(a, p, hat))
	if _look.get("beard", false):
		_grow(skull, hair, _look.get("curly", false), func(a: float, p: Vector3) -> float: return _beard(a, p))
	if hat:
		var kit := MeshKit.new()
		kit.surface = MeshKit.CLOTH
		if woman:
			_bonnet(kit)
		else:
			_hat(kit)
		skull.add_child(kit.node())


static func _locks(picture: String, color: Color) -> ShaderMaterial:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/hair.gdshader")
	paint.set_shader_parameter("locks", load("res://art/people/%s.png" % picture))
	paint.set_shader_parameter("color", color)
	return paint


static func _angle(i: int) -> float:
	var even := i * TAU / AROUND
	return even - 0.52 * sin(even)


## Covers part of the head with short hair. [param thickness] gives its depth at an
## angle and place, and wherever that is negative it stays hidden under the skin.
func _grow(skull: Node3D, hair: Color, curly: bool, thickness: Callable) -> void:
	var kit := MeshKit.new()
	for layer in FUR:
		var part := (layer + 0.5) / FUR
		var rows: Array[PackedVector3Array] = []
		for r in _face.size():
			var row := PackedVector3Array()
			for i in AROUND:
				var p := _face[r][i]
				var angle := _angle(i)
				var deep := float(thickness.call(angle if angle <= PI else TAU - angle, p))
				row.append(p + p.normalized() * (deep * part if deep > 0.0 else deep))
			rows.append(row)
		kit.skin(rows, Color(hair, part))
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/fur.gdshader")
	paint.set_shader_parameter("curl", 1.0 if curly else 0.0)
	paint.set_shader_parameter("fine", 700.0 if curly else 1000.0)
	skull.add_child(kit.node(paint))


## [param a] runs from 0 at the nose to half a turn at the back.
static func _hair(a: float, p: Vector3, hat: bool) -> float:
	var line: float
	if a < 0.95:
		line = lerpf(0.078, 0.058, a / 0.95)
	elif a < 1.35:
		line = lerpf(0.058, -0.022, (a - 0.95) / 0.4)
	else:
		line = lerpf(-0.022, -0.080, clampf((a - 1.35) / 0.9, 0.0, 1.0))
	var deep := lerpf(0.008, 0.020, smoothstep(-0.03, 0.07, p.y))
	if hat and p.y > 0.045:
		deep = minf(deep, 0.005)
	# Cut clear of the ears.
	var ear := Vector2((p.z - 0.010) / 0.028, (p.y + 0.004) / 0.036).length()
	if a > 0.9 and a < 2.3:
		deep = lerpf(-0.012, deep, smoothstep(0.85, 1.15, ear))
	return lerpf(-0.012, deep, smoothstep(-0.007, 0.008, p.y - line))


static func _beard(a: float, p: Vector3) -> float:
	var line := lerpf(-0.045, -0.020, smoothstep(0.15, 0.9, a))
	line = lerpf(line, 0.030, smoothstep(1.0, 1.35, a))
	var covered := smoothstep(0.006, -0.006, p.y - line) * smoothstep(1.85, 1.6, a)
	var mouth := Vector2(p.x / 0.025, (p.y + 0.0635) / 0.0085).length()
	if p.z < 0.0:
		covered *= smoothstep(0.85, 1.25, mouth)
	covered *= smoothstep(-0.155, -0.125, p.y)
	var deep := 0.007 + 0.022 * smoothstep(-0.05, -0.10, p.y)
	return lerpf(-0.012, deep, covered)


## One slice of a hat, turned up a little at the sides.
static func _brim(y: float, wide: float, deep: float, curl := 0.0) -> PackedVector3Array:
	var row := PackedVector3Array()
	for i in 28:
		var a := i * TAU / 28.0
		var lift := curl * (pow(absf(sin(a)), 2.0) - 0.35 * pow(absf(cos(a)), 2.0))
		row.append(Vector3(sin(a) * wide, y + lift, -cos(a) * deep + 0.004))
	return row


func _hat(kit: MeshKit) -> void:
	var felt: Color = _look["hat"]
	var style: String = _look.get("hat_style", "felt")
	var y := 0.062
	if style == "top":
		kit.skin([
			_brim(y, 0.086, 0.104), _brim(y - 0.002, 0.128, 0.150, 0.014), _brim(y + 0.006, 0.130, 0.152, 0.014),
			_brim(y + 0.008, 0.091, 0.109), _brim(y + 0.08, 0.088, 0.105), _brim(y + 0.175, 0.095, 0.112),
			_brim(y + 0.182, 0.092, 0.109), _brim(y + 0.183, 0.0, 0.0),
		], felt)
	else:
		var wide := 0.20 if style == "straw" else 0.178
		kit.skin([
			_brim(y, 0.086, 0.104), _brim(y - 0.004, wide, wide + 0.018, 0.024),
			_brim(y + 0.004, wide + 0.002, wide + 0.020, 0.024), _brim(y + 0.010, 0.093, 0.111),
			_brim(y + 0.060, 0.090, 0.108), _brim(y + 0.105, 0.080, 0.097, -0.008),
			_brim(y + 0.122, 0.064, 0.080, -0.012), _brim(y + 0.110, 0.026, 0.050, -0.006),
			_brim(y + 0.106, 0.0, 0.0),
		], felt)
	var band := felt.darkened(0.45)
	kit.skin([_brim(y + 0.010, 0.0945, 0.1125), _brim(y + 0.034, 0.0935, 0.1115)], band)


func _bonnet(kit: MeshKit) -> void:
	var cloth: Color = _look["hat"]
	var rows: Array[PackedVector3Array] = []
	# From the back of the head to the brim that frames the face.
	for part: Array in [
		[0.128, 0.0, 0.01], [0.122, 0.055, 0.01], [0.085, 0.100, 0.006], [0.030, 0.113, 0.004],
		[-0.030, 0.114, 0.006], [-0.075, 0.124, 0.012], [-0.112, 0.142, 0.022],
	]:
		var row := PackedVector3Array()
		for i in 33:
			var a := lerpf(-2.45, 2.45, i / 32.0)
			var round_out: float = part[1]
			row.append(Vector3(-sin(a) * round_out * 0.94, cos(a) * round_out * 1.08 + part[2], part[0]))
		rows.append(row)
	kit.skin(rows, cloth, false, true)
	var trim := cloth.darkened(0.35)
	for side: float in [-1.0, 1.0]:
		kit.limb([
			Vector3(side * 0.082, -0.075, -0.045), Vector3(side * 0.055, -0.118, -0.058),
			Vector3(side * 0.008, -0.138, -0.072),
		], [0.010, 0.009, 0.009], trim, 6, 0.4)
		kit.limb([Vector3(0, -0.138, -0.076), Vector3(side * 0.034, -0.132, -0.082)], [0.007, 0.017], trim, 7, 0.5)
		kit.limb([Vector3(0, -0.140, -0.076), Vector3(side * 0.018, -0.215, -0.098)], [0.007, 0.012], trim, 6, 0.4)
