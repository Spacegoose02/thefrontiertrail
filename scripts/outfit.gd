class_name Outfit
extends Node3D
## Clothes on a body that bends. Whoever wears it turns its joints, and the cloth
## and the bare hands go with them. The shapes come from tools/make_clothes.py.

const BONES: Array[String] = [
	"body", "arm_left", "forearm_left", "hand_left", "arm_right", "forearm_right", "hand_right",
	"thigh_left", "shin_left", "thigh_right", "shin_right", "skirt",
]
const CARRIED: Array[int] = [-1, 0, 1, 2, 0, 4, 5, 0, 7, 0, 9, 0]
## Where a skirt hangs from.
const WAIST := Vector3(0, 1.04, 0)
const FOLDS := {
	"coat": preload("res://art/people/coat.png"), "shirt": preload("res://art/people/shirt.png"),
	"dress": preload("res://art/people/dress.png"),
}

## Turned by whoever wears it, the left one first.
var shoulders: Array[Node3D] = []
var elbows: Array[Node3D] = []
var hips: Array[Node3D] = []
var knees: Array[Node3D] = []
var skirt := Node3D.new()

var _bones := Skeleton3D.new()
var _joints: Dictionary
var _upper: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _fore: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]
var _hand: Array[Quaternion] = [Quaternion.IDENTITY, Quaternion.IDENTITY]


## Where a bone turns, given the joints that were measured.
static func place(bone: String, joints: Dictionary) -> Vector3:
	if bone == "body":
		return Vector3.ZERO
	if bone == "skirt":
		return WAIST
	var part := bone.get_slice("_", 0)
	var side := bone.get_slice("_", 1)
	return joints["%s_%s" % [{"arm": "shoulder", "forearm": "elbow", "hand": "wrist", "thigh": "hip", "shin": "knee"}[part], side]]


## [param dyes] holds ten colors, listed in tools/pack_clothes.gd. [param extras] are
## worn over the rest: apron or shawl.
func _init(what: String, dyes: PackedColorArray, extras: Array[String], bare: Material, printed := -1, print_kind := 0) -> void:
	var mesh: ArrayMesh = load("res://art/people/%s.res" % what)
	_joints = mesh.get_meta("joints")
	var skin := Skin.new()
	for i in BONES.size():
		var at := place(BONES[i], _joints)
		_bones.add_bone(BONES[i])
		skin.add_named_bind(BONES[i], Transform3D(Basis.IDENTITY, -at))
		if CARRIED[i] >= 0:
			_bones.set_bone_parent(i, CARRIED[i])
			at -= place(BONES[CARRIED[i]], _joints)
		_bones.set_bone_rest(i, Transform3D(Basis.IDENTITY, at))
	_bones.reset_bone_poses()
	add_child(_bones)
	var paint := ShaderMaterial.new()
	paint.shader = preload("res://shaders/clothes.gdshader")
	paint.set_shader_parameter("folds", FOLDS[what])
	paint.set_shader_parameter("colors", preload("res://art/textures/surfaces_color.jpg"))
	paint.set_shader_parameter("details", preload("res://art/textures/surfaces_detail.jpg"))
	paint.set_shader_parameter("dyes", dyes)
	paint.set_shader_parameter("printed", printed)
	paint.set_shader_parameter("print_kind", print_kind)
	_wear(mesh, skin, [paint, bare])
	for extra in extras:
		_wear(load("res://art/people/%s_%s.res" % [what, extra]), skin, [paint])
	for i in 2:
		var side := "left" if i == 0 else "right"
		shoulders.append(_joint(self, _joints["shoulder_" + side]))
		elbows.append(_joint(shoulders[i], _joints["elbow_" + side] - _joints["shoulder_" + side]))
		hips.append(_joint(self, _joints["hip_" + side]))
		knees.append(_joint(hips[i], _joints["knee_" + side] - _joints["hip_" + side]))
	skirt.position = WAIST
	add_child(skirt)


func _wear(mesh: ArrayMesh, skin: Skin, paints: Array) -> void:
	var body := MeshInstance3D.new()
	body.mesh = mesh
	body.skin = skin
	body.skeleton = NodePath("..")
	# Room for a raised arm.
	body.extra_cull_margin = 0.5
	for i in mesh.get_surface_count():
		body.set_surface_override_material(i, paints[i])
	_bones.add_child(body)


func _joint(parent: Node3D, at: Vector3) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	parent.add_child(joint)
	return joint


## Rests one arm with its wrist at a place, and its elbow out toward [param out].
## [param roll] turns the forearm, and [param bend] the hand at the wrist.
func rest_arm(i: int, wrist: Vector3, out: Vector3, roll := 0.0, bend := Vector3.ZERO) -> void:
	var side := "left" if i == 0 else "right"
	var a: Vector3 = _joints["shoulder_" + side]
	var b: Vector3 = _joints["elbow_" + side]
	var c: Vector3 = _joints["wrist_" + side]
	var one := a.distance_to(b)
	var two := b.distance_to(c)
	var way := wrist - a
	var far := clampf(way.length(), 0.05, one + two - 0.004)
	way = way.normalized()
	var along := (one * one - two * two + far * far) / (2.0 * far)
	var aside := (out - way * out.dot(way)).normalized() * sqrt(maxf(one * one - along * along, 0.0))
	var elbow := a + way * along + aside
	var reach := (a + way * far - elbow).normalized()
	_upper[i] = Quaternion((b - a).normalized(), (elbow - a).normalized())
	_fore[i] = Quaternion(reach, roll) * Quaternion(_upper[i] * (c - b).normalized(), reach) * _upper[i]
	_hand[i] = Quaternion.from_euler(bend)
	elbows[i].position = elbow - a


## Where a spot on a hanging forearm is while that arm rests, measured from its elbow.
func palm(i: int, spot: Vector3) -> Vector3:
	return _fore[i] * spot


## Moves the cloth to where the joints are.
func follow() -> void:
	for i in 2:
		var arm := 1 + i * 3
		_bones.set_bone_pose_rotation(arm, shoulders[i].quaternion * _upper[i])
		_bones.set_bone_pose_rotation(arm + 1, _upper[i].inverse() * elbows[i].quaternion * _fore[i])
		_bones.set_bone_pose_rotation(arm + 2, _hand[i])
		var leg := 7 + i * 2
		_bones.set_bone_pose_rotation(leg, hips[i].quaternion)
		_bones.set_bone_pose_rotation(leg + 1, knees[i].quaternion)
	_bones.set_bone_pose_rotation(11, skirt.quaternion)
