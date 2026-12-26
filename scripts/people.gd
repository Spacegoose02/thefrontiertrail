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
## The middle of the closed hand, measured from the elbow.
const HAND := Vector3(-0.01, -0.32, -0.09)
const NOTICES := 6.5
const GREETS := 3.6
const GREETING_TIME := 1.7
const WALK_SPEED := 1.15
## The faces in art/people.
const MEN: Array[String] = ["man1", "man2", "man3"]
const WOMEN: Array[String] = ["woman1", "woman2"]
const IRISES: Array[Color] = [Color("4a2c17"), Color("6b7f8f"), Color("5a6a4a"), Color("7a5230"), Color("56718a")]
## How close you must be to see every lock of hair.
const NEAR_HAIR := 7.0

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
var _outfit: Outfit
var _eyes: ShaderMaterial
var _hands: ShaderMaterial
var _gaze := Vector2.ZERO
## How far the lids hang over the eyes at rest.
var _lids := 0.0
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


## Looks: woman, skin, coat, vest, legs, hair, hat, hat_style (felt, top or straw),
## beard, apron, shawl, sleeves (rolled up, no coat), arms (down, clasped or hip),
## tall, head (bigger on a child), works (swings a hammer) and curly (short, tight hair).
static func figure(look: Dictionary) -> People:
	return People.new(look)


func _init(look: Dictionary) -> void:
	_look = look.duplicate()
	add_child(_body)
	_choose_face()
	_dress()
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
	if away < NOTICES * 1.5:
		# The eyes go ahead of the head, and never quite rest.
		var look := Vector2(turn - _turned, tilt - _tilted)
		if away < NOTICES:
			var eye := _head.to_local(camera.global_position) - Vector3.UP * 0.10
			look = Vector2(atan2(eye.x, -eye.z), atan2(eye.y, Vector2(eye.x, eye.z).length()))
		var dart := Vector2(sin(floorf(_time * 1.3) * 7.1), sin(floorf(_time * 1.1) * 5.3)) * 0.035
		_gaze = _gaze.lerp((look + dart).clamp(Vector2(-0.42, -0.25), Vector2(0.42, 0.22)), 1.0 - exp(-16.0 * delta))
		_eyes.set_shader_parameter("gaze", _gaze)
	var blink := fmod(_time, 4.3)
	_face_mesh.set_blend_shape_value(0, clampf(minf(blink, 0.20 - blink) * 12.0, _lids, 1.0))
	_face_mesh.set_blend_shape_value(1, 0.7 * greet)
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
	var hand := _outfit.palm(1, HAND)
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
	if _hips.is_empty():
		_outfit.skirt.rotation = Vector3(0.035 * stride, 0.05 * cos(_step), 0.03 * sin(_step * 0.5)) * _pace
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
	_outfit.follow()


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


## Dresses them in a coat, in shirtsleeves or in a dress, and puts their arms at rest.
func _dress() -> void:
	var woman: bool = _look.get("woman", false)
	var rolled: bool = _look.get("sleeves", false)
	var pick := absi(hash(str(_look)))
	var coat: Color = _look.get("coat", Color(0.4, 0.3, 0.3) if woman else Color(0.27, 0.27, 0.32))
	var main := coat
	var extras: Array[String] = []
	if woman and _look.has("shawl"):
		extras.append("shawl")
	if (woman or rolled) and _look.has("apron"):
		extras.append("apron")
	var printed := -1
	var kind := 0
	if woman:
		# Calico with sprigs on it, for some.
		printed = 0 if pick % 5 < 3 else -1
		kind = 1
	elif rolled:
		# Bleached linen, or a work shirt dyed at home.
		main = [LINEN, LINEN.lerp(coat, 0.35), LINEN.lerp(Color(0.32, 0.38, 0.48), 0.55)][pick % 3]
		printed = 0 if pick % 3 == 2 else -1
	else:
		printed = 2 if pick % 3 == 0 else -1
	var dyes := PackedColorArray([
		main, _look.get("vest", coat.lightened(0.14)), _look.get("legs", Color(0.31, 0.26, 0.21)), LINEN,
		_look.get("tie", Color(0.16, 0.12, 0.13)), LEATHER, Color(0.62, 0.52, 0.32), LEATHER.lightened(0.12),
		_look.get("apron", LINEN), _look.get("shawl", LINEN),
	])
	_outfit = Outfit.new("dress" if woman else ("shirt" if rolled else "coat"), dyes, extras, _bare(), printed, kind)
	_body.add_child(_outfit)
	_shoulders = _outfit.shoulders
	_elbows = _outfit.elbows
	if not woman:
		_hips = _outfit.hips
		_knees = _outfit.knees
	var pose: String = _look.get("arms", "clasped" if woman else "down")
	if pose == "clasped":
		_outfit.rest_arm(0, Vector3(-0.075, 1.045, -0.215), Vector3(-1.0, -0.4, 0.5), 0.5)
		_outfit.rest_arm(1, Vector3(0.080, 1.030, -0.200), Vector3(1.0, -0.4, 0.5), -0.5)
	elif woman:
		# Clear of the skirt.
		for i in 2:
			var side := -1.0 if i == 0 else 1.0
			_outfit.rest_arm(i, Vector3(side * 0.300, 0.955, -0.10), Vector3(side, 0.0, 0.3))
	elif pose == "hip":
		_outfit.rest_arm(1, Vector3(0.205, 1.015, -0.030), Vector3(1.0, 0.0, 0.35), -0.4, Vector3(0, 0, -0.5))
	if _look.get("works", false):
		# A hammer held across the palm.
		var kit := MeshKit.new()
		kit.of(MeshKit.WOOD).limb([HAND + Vector3(0, 0, 0.12), HAND + Vector3(0, 0, -0.24)], [0.014, 0.014], Color(0.42, 0.30, 0.19), 7)
		kit.of(MeshKit.SMOOTH, 0.3).box(Vector3(0.055, 0.15, 0.055), HAND + Vector3(0, 0, -0.24), Color(0.17, 0.17, 0.18))
		_elbows[1].add_child(kit.node())


## Skin with no picture of its own, on hands and necks.
func _bare() -> ShaderMaterial:
	if _hands == null:
		_hands = ShaderMaterial.new()
		_hands.shader = preload("res://shaders/skin.gdshader")
		_hands.set_shader_parameter("plain", true)
		_hands.set_shader_parameter("tone", _look["skin"])
	return _hands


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
	# Women and children were shaped with their eyes wider open.
	if not who.begins_with("man"):
		_lids = 0.22
	_look["face"] = who
	_face_mesh.mesh = load("res://art/people/%s.res" % who)
	_look["skin"] = _face_mesh.mesh.get_meta("skin")


func _make_head(skull: Node3D) -> void:
	var woman: bool = _look.get("woman", false)
	var hair: Color = _look.get("hair", Color(0.24, 0.17, 0.12))
	var bearded: bool = _look.get("beard", false)
	var luck := absi(hash(str(_look)))
	var skin := ShaderMaterial.new()
	skin.shader = preload("res://shaders/skin.gdshader")
	skin.set_shader_parameter("skin", load("res://art/people/%s_skin.jpg" % _look["face"]))
	skin.set_shader_parameter("shape", load("res://art/people/%s_relief.png" % _look["face"]))
	skin.set_shader_parameter("tone", _look["skin"])
	skin.set_shader_parameter("hair", hair)
	skin.set_shader_parameter("rooted", 0.92)
	# Some shaved this morning, and some did not.
	skin.set_shader_parameter("stubble", 0.7 if bearded else [0.25, 0.5, 0.85][luck % 3])
	_eyes = ShaderMaterial.new()
	_eyes.shader = preload("res://shaders/eye.gdshader")
	_eyes.set_shader_parameter("iris", IRISES[0] if (_look["skin"] as Color).v < 0.6 else IRISES[luck % IRISES.size()])
	_face_mesh.set_surface_override_material(0, skin)
	_face_mesh.set_surface_override_material(1, _eyes)
	_face_mesh.set_surface_override_material(2, _locks("eyebrow001" if woman else "eyebrow010", hair.darkened(0.3) * 3.0))
	_face_mesh.set_surface_override_material(3, _locks("eyelashes01", Color(0.10, 0.07, 0.05) * 3.0))
	skull.add_child(_face_mesh)

	var hat: bool = _look.has("hat")
	# A hat covers the crown, and a bonnet all but the front.
	var hidden := Vector4(0, 1, 0, 10)
	if hat:
		hidden = Vector4(0, 0.35, 0.94, 0.012) if woman else Vector4(0, 1, 0, 0.066)
	_comb(skull, "hair", hair, hidden)
	if bearded:
		_comb(skull, "beard", hair.lightened(0.06), Vector4(0, 1, 0, 10))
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


## Puts on hair or a beard: all of it from close by, and a lighter one from farther off.
func _comb(skull: Node3D, what: String, color: Color, hidden: Vector4) -> void:
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/locks.gdshader")
	paint.set_shader_parameter("locks", preload("res://art/people/locks.png"))
	paint.set_shader_parameter("color", color)
	paint.set_shader_parameter("hidden", hidden)
	var near: Mesh = load("res://art/people/%s_%s.res" % [_look["face"], what])
	for i in 2:
		var locks := MeshInstance3D.new()
		locks.mesh = near if i == 0 else near.get_meta("far") as Mesh
		locks.material_override = paint
		if i == 0:
			locks.visibility_range_end = NEAR_HAIR
		else:
			locks.visibility_range_begin = NEAR_HAIR
		skull.add_child(locks)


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
