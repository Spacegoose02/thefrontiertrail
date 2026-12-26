class_name Beast
extends Node3D
## An ox or a horse, facing along negative z. Whoever moves it turns its four
## [member legs] back and forth, and it bends its knees, nods and swings its tail
## to match. The shapes come from tools/make_beasts.py.

## Coats, dark points, and how pale the belly is.
const HORSES: Array[Array] = [
	[Color(0.335, 0.190, 0.125), Color(0.055, 0.045, 0.042), Color(0.41, 0.265, 0.18)],
	[Color(0.435, 0.275, 0.180), Color(0.31, 0.185, 0.115), Color(0.54, 0.40, 0.285)],
	[Color(0.20, 0.13, 0.095), Color(0.045, 0.04, 0.04), Color(0.27, 0.18, 0.12)],
]
const OXEN: Array[Array] = [
	[Color(0.315, 0.175, 0.125), Color(0.17, 0.095, 0.075), Color(0.39, 0.245, 0.18)],
	[Color(0.50, 0.345, 0.225), Color(0.17, 0.12, 0.09), Color(0.68, 0.53, 0.37)],
	[Color(0.27, 0.135, 0.08), Color(0.07, 0.055, 0.05), Color(0.36, 0.21, 0.13)],
]
const BODY := 0
const NECK := 1
const CREST := 2
const HEAD := 3
const TAIL := 4
const SWITCH := 5
const LEGS := 6
## Farther than this nobody sees a knee bend.
const SEEN := 90.0

## Turned by whoever moves the animal: left front, right front, left hind, right hind.
var legs: Array[Node3D] = []
## Left alone it lowers its head to graze now and then. Not with a yoke or reins on.
var grazes := false
var horse: bool

var _bones := Skeleton3D.new()
var _joints: Array
var _before := PackedFloat32Array([0, 0, 0, 0])
var _bend := PackedFloat32Array([0, 0, 0, 0])
var _pace := 0.0
var _time := 0.0
var _down := 0.0
static var _paints := {}


func _init(is_horse: bool, shade: int) -> void:
	horse = is_horse
	_time = shade * 7.31
	var mesh: ArrayMesh = load("res://art/beasts/%s.res" % ("horse" if horse else "ox"))
	_joints = mesh.get_meta("joints")
	for joint: Array in _joints:
		var at: Vector3 = joint[2]
		var i := _bones.add_bone(joint[0])
		var carrier := int(joint[1])
		if carrier >= 0:
			_bones.set_bone_parent(i, carrier)
			at -= _joints[carrier][2]
		_bones.set_bone_rest(i, Transform3D(Basis.IDENTITY, at))
	_bones.reset_bone_poses()
	add_child(_bones)
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.skin = mesh.get_meta("skin")
	body.skeleton = NodePath("..")
	# Room for a raised leg or a swinging tail.
	body.extra_cull_margin = 0.6
	_bones.add_child(body)
	var paints := _paint(shade)
	for i in mesh.get_surface_count():
		body.set_surface_override_material(i, paints[mesh.surface_get_name(i)])
	for i in 4:
		var leg := Node3D.new()
		leg.position = _joints[LEGS + i * 3][2]
		# Opposite corners step together.
		leg.set_meta("phase", PI if i == 0 or i == 3 else 0.0)
		add_child(leg)
		legs.append(leg)
	set_meta("legs", legs)


## Puts gear on it: a saddle, bridle, blanket or harness from art/beasts.
func wear(what: String) -> void:
	var gear := MeshInstance3D.new()
	gear.mesh = load("res://art/beasts/%s_%s.res" % ["horse" if horse else "ox", what])
	gear.material_override = MeshKit.painted()
	if what != "bridle":
		add_child(gear)
		return
	# It goes where the head goes.
	var head := BoneAttachment3D.new()
	head.bone_name = "head"
	_bones.add_child(head)
	gear.position = -(_joints[HEAD][2] as Vector3)
	head.add_child(gear)


## The same coats are shared by every animal that has them.
func _paint(shade: int) -> Dictionary:
	var key := "%s%d" % [horse, shade % 9]
	if _paints.has(key):
		return _paints[key]
	var coat: Array = (HORSES if horse else OXEN)[shade % 3]
	var hide := ShaderMaterial.new()
	hide.shader = preload("res://shaders/hide.gdshader")
	hide.set_shader_parameter("shape", preload("res://art/beasts/horse.png") if horse else preload("res://art/beasts/ox.png"))
	hide.set_shader_parameter("coat", preload("res://art/beasts/coat.png"))
	hide.set_shader_parameter("color", coat[0])
	hide.set_shader_parameter("points", coat[1])
	hide.set_shader_parameter("pale", coat[2])
	hide.set_shader_parameter("pied", 0.0 if horse else [0.0, 0.26, 0.16][shade % 3])
	hide.set_shader_parameter("luck", float(shade % 9))
	var eyes := StandardMaterial3D.new()
	eyes.albedo_color = Color(0.030, 0.018, 0.012)
	eyes.roughness = 0.16
	eyes.metallic_specular = 0.45
	var hair := ShaderMaterial.new()
	hair.shader = preload("res://shaders/hair.gdshader")
	hair.set_shader_parameter("locks", preload("res://art/beasts/locks.png"))
	hair.set_shader_parameter("color", (coat[1] as Color).lightened(0.10) if horse else (coat[0] as Color).darkened(0.15))
	_paints[key] = {"skin": hide, "horns": hide, "eyes": eyes, "hair": hair}
	return _paints[key]


func _process(delta: float) -> void:
	_time += delta
	var camera := get_viewport().get_camera_3d()
	if camera == null or not is_visible_in_tree() or camera.global_position.distance_to(global_position) > SEEN:
		return
	var ease_in := 1.0 - exp(-14.0 * delta)
	var moving := 0.0
	for i in 4:
		var turn := legs[i].rotation.x
		var rate := (turn - _before[i]) / maxf(delta, 0.001)
		_before[i] = turn
		moving = maxf(moving, absf(rate))
		# A leg folds while it swings forward, and is straight while it bears weight.
		_bend[i] = lerpf(_bend[i], clampf(rate * 0.42, 0.0, 1.15), ease_in)
		var bend := _bend[i]
		var upper := LEGS + i * 3
		_turn(upper, turn + (0.0 if i < 2 else bend * 0.30))
		_turn(upper + 1, -bend if i < 2 else -bend * 0.85)
		_turn(upper + 2, -bend * 0.75 + maxf(-turn, 0.0) * 0.35)
	_pace = lerpf(_pace, minf(moving, 1.5), 1.0 - exp(-3.0 * delta))
	var still := 1.0 - clampf(_pace * 2.0, 0.0, 1.0)
	var graze := smoothstep(0.1, 0.5, sin(_time * 0.11)) * still if grazes else 0.0
	_down = lerpf(_down, graze, 1.0 - exp(-1.2 * delta))
	var breath := sin(_time * 1.3) * 0.008 * still
	var nod := sin(_time * 0.6) * 0.015 * still + legs[0].rotation.x * 0.10
	var look := sin(_time * 0.31) * sin(_time * 0.17) * 0.16 * still * (1.0 if grazes else 0.25)
	var reach := 1.0 if horse else 0.72
	_bones.set_bone_pose_rotation(NECK, Quaternion.from_euler(Vector3(nod + breath - _down * 0.95 * reach, look, 0)))
	_bones.set_bone_pose_rotation(CREST, Quaternion.from_euler(Vector3(nod * 0.5 - _down * 0.55 * reach, look, 0)))
	_bones.set_bone_pose_rotation(HEAD, Quaternion.from_euler(Vector3(-nod + _down * (0.55 * reach + 0.04 * sin(_time * 5.0)), look, 0)))
	var swish := maxf(sin(_time * 0.7), 0.0) ** 3.0 * sin(_time * 4.2)
	_bones.set_bone_pose_rotation(TAIL, Quaternion.from_euler(Vector3(-0.10 * _pace, 0, 0.16 * swish)))
	_bones.set_bone_pose_rotation(SWITCH, Quaternion.from_euler(Vector3(-0.12 * _pace, 0, 0.42 * sin(_time * 4.2 - 0.9) * maxf(sin(_time * 0.7), 0.0) ** 3.0 + 0.05 * legs[2].rotation.x)))


func _turn(bone: int, angle: float) -> void:
	_bones.set_bone_pose_rotation(bone, Quaternion(Vector3.RIGHT, angle))
