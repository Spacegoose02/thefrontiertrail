class_name People
extends Node3D
## The people you meet, dressed for 1849. They face along negative z, shift their
## weight a little, and turn their heads toward you when you come near.

const SKIN := Color(0.80, 0.59, 0.46)
const BROWN_SKIN := Color(0.38, 0.24, 0.17)
const LINEN := Color(0.84, 0.80, 0.71)
const LEATHER := Color(0.17, 0.12, 0.09)
const HEAD_AT := 1.625
const NOTICES := 6.5
const GREETS := 3.6
const GREETING_TIME := 1.7
const WALK_SPEED := 1.15
## Points around the head, set closer together at the face.
const AROUND := 36
const UP := 32

var _look: Dictionary
var _head := Node3D.new()
var _time := 0.0
var _turned := 0.0
var _tilted := 0.0
var _met := false
var _greeting := 0.0
var _body := Node3D.new()
var _lids := Node3D.new()
var _skirt: Node3D
var _hips: Array[Node3D] = []
var _knees: Array[Node3D] = []
var _shoulders: Array[Node3D] = []
var _elbows: Array[Node3D] = []
var _land: Land
var _path: Array[Vector3] = []
var _next := 0
var _resting := 0.0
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
	_look = look
	add_child(_body)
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
	var head_kit := MeshKit.new()
	_make_head(head_kit)
	var head_mesh := head_kit.node()
	head_mesh.position.y = 0.10
	_head.add_child(head_mesh)
	_lids.position.y = 0.10
	_lids.visible = false
	_head.add_child(_lids)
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
	if away > NOTICES * 1.5:
		_met = false
	_greeting = maxf(_greeting - delta, 0.0)
	var greet := sin(PI * _greeting / GREETING_TIME)
	var ease_in := 1.0 - exp(-4.0 * delta)
	_turned = lerpf(_turned, turn, ease_in)
	_tilted = lerpf(_tilted, tilt, ease_in)
	_head.rotation = Vector3(_tilted - 0.16 * greet, _turned, 0.0)
	_lids.visible = fmod(_time, 4.3) < 0.13
	_body.scale.z = 1.0 + 0.012 * sin(_time * 1.6)

	var speed := 0.0
	if not _path.is_empty():
		speed = _stroll(delta, camera)
	_pace = lerpf(_pace, speed / WALK_SPEED, 1.0 - exp(-7.0 * delta))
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


func _move_limbs(greet: float) -> void:
	_step += _pace * get_process_delta_time() * WALK_SPEED * PI / 0.70
	var stride := sin(_step)
	var sway := sin(_time * 0.7) * 0.02
	_body.position.y = -0.022 * absf(stride) * _pace
	_body.rotation.z = sway * 0.4 + 0.015 * cos(_step) * _pace
	if _skirt != null:
		_skirt.rotation = Vector3(0.035 * stride, 0.05 * cos(_step), 0.03 * sin(_step * 0.5)) * _pace
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		if not _hips.is_empty():
			_hips[i].rotation.x = 0.36 * stride * side * _pace + 0.03 * _pace
			_knees[i].rotation.x = -0.75 * maxf(cos(_step) * side, 0.0) * _pace - 0.06 * _pace
		_shoulders[i].rotation = Vector3(-0.32 * stride * side * _pace + sway * side * 0.6, 0, 0)
		_elbows[i].rotation = Vector3(0.22 * _pace, 0, 0)
	var pose: String = _look.get("arms", "clasped" if _look.get("woman", false) else "down")
	if _look.get("works", false):
		# Lifts the hammer slowly and brings it down hard.
		var beat := fmod(_time * 0.75, 1.0)
		var up := smoothstep(0.0, 0.72, beat) if beat < 0.75 else 1.0 - smoothstep(0.75, 0.88, beat)
		_shoulders[1].rotation.x = lerpf(0.42, 1.55, up)
		_elbows[1].rotation.x = lerpf(0.72, 1.45, up)
	elif pose != "clasped" and greet > 0.0:
		var free := 0 if pose == "hip" else 1
		_shoulders[free].rotation.x += 0.45 * greet
		_elbows[free].rotation.x += 1.75 * greet
		_elbows[free].rotation.z += (0.25 * sin(_time * 9.0) + 0.1) * greet * (1.0 if free == 0 else -1.0)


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
		thigh.limb([Vector3(side * 0.088, 0.95, 0.0), Vector3(side * 0.10, 0.74, -0.008), knee],
			[0.098, 0.090, 0.071], legs, 12)
		_hips.append(_joint(thigh, _body, hip))
		var shin := MeshKit.new()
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
	kit.limb([Vector3(x, 0.05, 0.035), Vector3(x, 0.17, 0.018)], [0.046, 0.056], LEATHER, 10)
	kit.limb([
		Vector3(x, 0.045, 0.045), Vector3(x, 0.058, -0.03), Vector3(x, 0.046, -0.10),
		Vector3(x, 0.036, -0.155),
	], [0.040, 0.046, 0.045, 0.036], LEATHER, 10, 0.95)
	kit.box(Vector3(0.082, 0.018, 0.24), Vector3(x, 0.009, -0.058), LEATHER.darkened(0.4))


func _dress(kit: MeshKit) -> void:
	var cloth: Color = _look.get("coat", Color(0.4, 0.3, 0.3))
	for side: float in [-1.0, 1.0]:
		_boot(kit, side * 0.09)
	var skirt := MeshKit.new()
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
		var kit := MeshKit.new()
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


func _make_head(kit: MeshKit) -> void:
	var bare: Color = _look.get("skin", SKIN)
	var woman: bool = _look.get("woman", false)
	var hair: Color = _look.get("hair", Color(0.24, 0.17, 0.12))
	# No two faces are quite alike: width, length, nose and jaw.
	var luck := RandomNumberGenerator.new()
	luck.seed = hash(str(_look))
	var traits := Vector4(
		luck.randf_range(0.95, 1.06), luck.randf_range(0.96, 1.03), luck.randf_range(0.72, 1.05),
		luck.randf_range(0.93, 1.05)
	)
	for r in UP + 1:
		var row := PackedVector3Array()
		for i in AROUND:
			row.append(_sculpt(_angle(i), r, woman, traits))
		_face.append(row)
	var blush := bare.lerp(Color(0.72, 0.30, 0.24), 0.22)
	kit.skin(_face, bare, true, false, func(p: Vector3) -> Color:
		var tint := bare
		if p.z < -0.03:
			var cheek := Vector2((absf(p.x) - 0.046) / 0.020, (p.y + 0.028) / 0.018).length_squared()
			var nose := Vector2(p.x / 0.016, (p.y + 0.024) / 0.014).length_squared()
			tint = bare.lerp(blush, exp(-cheek) * 0.8 + exp(-nose) * 0.45)
		return tint)
	var thin := 0.86 if woman else 1.0
	kit.limb([Vector3(0, -0.20, 0.018), Vector3(0, -0.13, 0.016), Vector3(0, -0.06, 0.014)],
		[0.062 * thin, 0.050 * thin, 0.052 * thin], bare, 14)
	_features(kit, bare, hair, woman)
	if _look.get("beard", false):
		_grow(kit, hair, func(a: float, p: Vector3) -> float: return _beard(a, p))
	_grow(kit, hair, func(a: float, p: Vector3) -> float: return _hair(a, p, woman, _look.get("curly", false)))
	if woman and not _look.has("hat"):
		kit.ball(Vector3(0.046, 0.043, 0.036), Vector3(0, 0.012, 0.128), hair.darkened(0.06))
		kit.ball(Vector3(0.034, 0.032, 0.030), Vector3(0, 0.016, 0.146), hair)
	if _look.has("hat"):
		if woman:
			_bonnet(kit)
		else:
			_hat(kit)


static func _angle(i: int) -> float:
	var even := i * TAU / AROUND
	return even - 0.52 * sin(even)


## One point of a bare head, measured from between the ears.
static func _sculpt(a: float, r: int, woman: bool, traits: Vector4) -> Vector3:
	var t := float(r) / UP
	# Rows are closer together from the chin to the brow.
	var polar := PI * (t + 0.055 * sin(TAU * t))
	var level := sin(polar)
	var d := Vector3(sin(a) * level, -cos(polar), -cos(a) * level)
	var p := Vector3(d.x * 0.079 * traits.x, d.y * 0.124 * traits.y, d.z * 0.095)
	var front := clampf(-d.z, 0.0, 1.0)
	var low := clampf(-d.y, 0.0, 1.0)
	# The skull is widest behind the temples and the jaw narrows to the chin.
	p.x *= 1.0 + 0.07 * clampf(d.z + 0.3, 0.0, 1.0) * clampf(d.y + 0.4, 0.0, 1.0)
	p.x *= lerpf(1.0, (0.80 if woman else 0.92) * traits.w, pow(low, 1.6))
	if d.z > 0.0:
		p.z *= lerpf(1.10, 0.50, smoothstep(0.0, 0.9, low))
	else:
		p.z *= lerpf(0.97, 1.10, smoothstep(0.35, 0.95, low))
	if front > 0.0:
		var x := absf(p.x)
		var brow := exp(-pow((p.y - 0.028) / 0.012, 2.0)) * smoothstep(0.060, 0.030, x)
		p.z -= brow * (0.002 if woman else 0.005) * front
		var socket := Vector2((x - 0.031) / 0.017, (p.y - 0.010) / 0.012).length_squared()
		p.z += exp(-socket) * 0.0095 * front
		var cheek := Vector2((x - 0.044) / 0.022, (p.y + 0.020) / 0.020).length_squared()
		p.z -= exp(-cheek) * 0.004 * front
		var chin := Vector2(x / 0.022, (p.y + 0.104) / 0.018).length_squared()
		p.z -= exp(-chin) * (0.006 if woman else 0.010) * front
		var lips := Vector2(x / 0.024, (p.y + 0.063) / 0.011).length_squared()
		p.z -= exp(-lips) * 0.0055 * front
		# A nose that rises from the brow and ends at a rounded tip.
		var down := smoothstep(0.026, -0.024, p.y) * smoothstep(-0.043, -0.031, p.y)
		var width := lerpf(0.0075, 0.0135, smoothstep(0.02, -0.026, p.y))
		p.z -= exp(-pow(x / width, 2.0)) * (0.006 + 0.019 * down * traits.z) * smoothstep(-0.044, -0.03, p.y) * smoothstep(0.05, 0.02, p.y) * (0.88 if woman else 1.05)
	return p


## How far forward the face reaches at a point, as a z position.
func _surface(x: float, y: float) -> float:
	var best := INF
	var z := 0.0
	for row in _face:
		for p in row:
			if p.z > 0.0:
				continue
			var away := Vector2(p.x - x, p.y - y).length_squared()
			if away < best:
				best = away
				z = p.z
	return z


func _features(kit: MeshKit, bare: Color, hair: Color, woman: bool) -> void:
	var lip := bare.lerp(Color(0.60, 0.22, 0.20), 0.42 if woman else 0.25)
	var iris: Color = _look.get("eyes", Color(0.22, 0.14, 0.09))
	var closed := MeshKit.new()
	for side: float in [-1.0, 1.0]:
		var eye := Vector3(side * 0.031, 0.008, 0.0)
		eye.z = _surface(eye.x, eye.y) + 0.0075
		kit.ball(Vector3(0.0145, 0.0115, 0.0115), eye, Color(0.88, 0.86, 0.81))
		kit.ball(Vector3(0.0074, 0.0076, 0.0035), eye + Vector3(-side * 0.0006, -0.0004, -0.0098), iris)
		kit.ball(Vector3(0.0034, 0.0036, 0.0025), eye + Vector3(-side * 0.0006, -0.0004, -0.0116), Color(0.03, 0.02, 0.02))
		kit.ball(Vector3(0.0162, 0.0100, 0.0128), eye + Vector3(0, 0.0058, 0.0002), bare.darkened(0.08))
		kit.ball(Vector3(0.0155, 0.0070, 0.0112), eye + Vector3(0, -0.0108, 0.0012), bare.darkened(0.04))
		closed.ball(Vector3(0.0160, 0.0125, 0.0142), eye + Vector3(0, -0.0005, -0.0002), bare.darkened(0.08))
		var brow: Array[Vector3] = []
		for spot: Vector2 in [Vector2(0.014, 0.0290 if woman else 0.0265), Vector2(0.032, 0.0315), Vector2(0.050, 0.0245)]:
			brow.append(Vector3(side * spot.x, spot.y, _surface(side * spot.x, spot.y) - 0.0006))
		var bold := 0.7 if woman else 1.0
		kit.limb(brow, [0.0040 * bold, 0.0044 * bold, 0.0020 * bold], hair.darkened(0.1), 6)
		var ear := Basis(Vector3.UP, side * 0.35) * Basis(Vector3.RIGHT, -0.12)
		kit.ball(Vector3(0.010, 0.030, 0.019), Vector3(side * (0.081 if woman else 0.087), -0.004, 0.012), bare.lerp(Color(0.72, 0.30, 0.24), 0.10), ear)
		kit.ball(Vector3(0.0045, 0.0035, 0.004), Vector3(side * 0.0075, -0.0365, _surface(0.0, -0.034) + 0.012), bare.darkened(0.35))
	_lids.add_child(closed.node())
	var mouth: Array[Vector3] = []
	var upper: Array[Vector3] = []
	var lower: Array[Vector3] = []
	for i in 7:
		var x := lerpf(-0.024, 0.024, i / 6.0)
		var curve := pow(absf(x) / 0.024, 2.0) * 0.0035
		var z := _surface(x, -0.062)
		mouth.append(Vector3(x, -0.0635 + curve, z - 0.0012))
		upper.append(Vector3(x * 0.92, -0.0598 + curve * 0.7, z + 0.0006))
		lower.append(Vector3(x * 0.80, -0.0684 + curve * 0.5, z + 0.0008))
	kit.limb(upper, [0.0010, 0.0028, 0.0036, 0.0032, 0.0036, 0.0028, 0.0010], lip, 6)
	kit.limb(lower, [0.0012, 0.0034, 0.0046, 0.0050, 0.0046, 0.0034, 0.0012], lip, 6)
	kit.limb(mouth, [0.0008, 0.0014, 0.0016, 0.0016, 0.0016, 0.0014, 0.0008], bare.lerp(Color(0.22, 0.06, 0.06), 0.72), 5)


## Covers part of the head. [param thickness] gives the depth of hair at an angle
## and place, and wherever it is negative the hair stays hidden under the skin.
func _grow(kit: MeshKit, hair: Color, thickness: Callable) -> void:
	var rows: Array[PackedVector3Array] = []
	for r in _face.size():
		var row := PackedVector3Array()
		for i in AROUND:
			var p := _face[r][i]
			var angle := _angle(i)
			row.append(p + p.normalized() * float(thickness.call(angle if angle <= PI else TAU - angle, p)))
		rows.append(row)
	kit.skin(rows, hair, true, false, func(p: Vector3) -> Color:
		return hair.lightened(0.07 * sin(p.x * 260.0 + p.y * 40.0) * sin(p.z * 190.0) + 0.05))


## [param a] runs from 0 at the nose to half a turn at the back.
static func _hair(a: float, p: Vector3, woman: bool, curly: bool) -> float:
	var line: float
	if a < 0.95:
		line = lerpf(0.080, 0.058, a / 0.95)
	elif a < 1.35:
		line = lerpf(0.058, -0.030, (a - 0.95) / 0.4)
	else:
		line = lerpf(-0.030 if woman else -0.022, -0.088, clampf((a - 1.35) / 0.9, 0.0, 1.0))
	if woman:
		line -= 0.022 * smoothstep(0.5, 1.2, a)
	var deep := 0.019 if woman else lerpf(0.007, 0.013, smoothstep(-0.01, 0.06, p.y))
	if curly:
		deep = lerpf(0.005, 0.012, smoothstep(-0.03, 0.07, p.y))
		deep += 0.0016 * sin(a * 23.0) * sin(p.y * 260.0)
	else:
		deep += 0.0022 * sin(a * 14.0 + p.y * 60.0)
		deep += 0.007 * smoothstep(0.05, 0.12, p.y)
	if not woman:
		if not curly:
			# Combed over from a parting on one side.
			deep += 0.007 * smoothstep(-0.045, 0.02, p.x) * smoothstep(0.055, 0.09, p.y) * smoothstep(1.7, 0.6, a)
		# Cut clear of the ears.
		var ear := Vector2((p.z - 0.010) / 0.026, (p.y + 0.006) / 0.034).length()
		if a > 0.9 and a < 2.3:
			deep = lerpf(-0.012, deep, smoothstep(0.8, 1.15, ear))
	if woman:
		# Parted in the middle and drawn back over the ears.
		deep -= 0.011 * exp(-pow(p.x / 0.006, 2.0)) * smoothstep(0.04, 0.08, p.y)
		deep += 0.008 * exp(-pow((a - 1.45) / 0.35, 2.0)) * smoothstep(-0.06, -0.01, p.y)
	return lerpf(-0.012, deep, smoothstep(-0.007, 0.008, p.y - line))


static func _beard(a: float, p: Vector3) -> float:
	var line := lerpf(-0.045, -0.020, smoothstep(0.15, 0.9, a))
	line = lerpf(line, 0.030, smoothstep(1.0, 1.35, a))
	var covered := smoothstep(0.006, -0.006, p.y - line) * smoothstep(1.85, 1.6, a)
	var mouth := Vector2(p.x / 0.025, (p.y + 0.0635) / 0.0085).length()
	if p.z < 0.0:
		covered *= smoothstep(0.85, 1.25, mouth)
	var deep := 0.007 + 0.016 * smoothstep(-0.06, -0.11, p.y) + 0.0018 * sin(a * 17.0 + p.y * 90.0)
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
