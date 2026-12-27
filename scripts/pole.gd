class_name Pole
extends Node3D
## The fishing pole in your hands: a long cane that bends, with a small wooden
## winch to hold the line. [Fishing] moves it and draws the line from its tip.

const PARTS := 9
const LONG := 2.9
const HELD := Vector3(0.18, -0.235, -0.50)
## Where the elbows are, seen from the eye, and the middle of the winch, along the pole.
const ELBOWS: Array[Vector3] = [Vector3(-0.27, -0.50, -0.30), Vector3(0.34, -0.42, -0.22)]
const WINCH := Vector3(0, -0.040, -0.10)
const KNOB := Vector3(-0.054, -0.042, 0)

## How far it is bent, from 0 to 1, and which way, from -1 for left to 1.
var bend := 0.0
var side := 0.0
## How far it is drawn back over the shoulder, from 0 to 1.
var back := 0.0
## How far it is raised to hold up a catch, from 0 to 1.
var raised := 0.0
## Turns of the winch.
var wound := 0.0
var left: Hand
var right: Hand

var _joints: Array[Node3D] = []
var _tip := Node3D.new()
var _crank := Node3D.new()
var _time := 0.0


func _init(woman := false) -> void:
	left = Hand.new("pinch", woman).unshadowed()
	right = Hand.new("rod", woman).unshadowed()


func _ready() -> void:
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	position = HELD
	var cane := Color(0.62, 0.48, 0.27)
	var under: Node3D = self
	for i in PARTS:
		var joint := Node3D.new()
		var step := LONG / PARTS
		joint.position = Vector3(0, 0, -step if i > 0 else 0.0)
		under.add_child(joint)
		var kit := MeshKit.new()
		var thick := lerpf(0.015, 0.0035, float(i) / PARTS)
		kit.of(MeshKit.SMOOTH, 0.35).cone(thick, lerpf(0.015, 0.0035, float(i + 1) / PARTS), step * 1.01, 8, Vector3(0, 0, -step * 0.5), cane.darkened(0.05 * (i % 2)), Basis(Vector3.RIGHT, -PI / 2.0))
		# The rings where the cane once had leaves.
		kit.cone(thick * 1.22, thick * 1.22, 0.012, 8, Vector3(0, 0, -step), cane.darkened(0.3), Basis(Vector3.RIGHT, -PI / 2.0))
		_show(kit, joint)
		_joints.append(joint)
		under = joint
	_tip.position = Vector3(0, 0, -LONG / PARTS)
	under.add_child(_tip)
	var grip := MeshKit.new()
	grip.of(MeshKit.SMOOTH, 0.35).cone(0.017, 0.015, 0.42, 8, Vector3(0, 0, 0.21), cane, Basis(Vector3.RIGHT, -PI / 2.0))
	grip.of(MeshKit.WOOD, 0.2).cone(0.030, 0.030, 0.045, 14, Vector3(0, -0.040, -0.10), Color(0.38, 0.25, 0.15), Basis(Vector3.BACK, PI / 2.0))
	for end: float in [-1.0, 1.0]:
		grip.cone(0.040, 0.040, 0.006, 16, Vector3(end * 0.026, -0.040, -0.10), Color(0.30, 0.19, 0.11), Basis(Vector3.BACK, PI / 2.0))
	_show(grip, self)
	var crank := MeshKit.new()
	crank.of(MeshKit.SMOOTH, 0.4).box(Vector3(0.004, 0.056, 0.009), Vector3(-0.033, -0.020, 0), Color(0.24, 0.23, 0.24))
	crank.of(MeshKit.WOOD, 0.3).cone(0.0050, 0.0058, 0.032, 10, KNOB, Color(0.45, 0.31, 0.18), Basis(Vector3.BACK, PI / 2.0))
	_crank.position = WINCH
	_show(crank, _crank)
	add_child(_crank)
	right.position = Vector3(0, 0, 0.045)
	left.basis = Basis.from_euler(Vector3(-0.25, -0.45, 0.35))
	add_child(right)
	add_child(left)
	_pose()


func _show(kit: MeshKit, on: Node3D) -> void:
	var node := kit.node()
	node.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	on.add_child(node)


func _process(delta: float) -> void:
	_time += delta
	_pose()


func _pose() -> void:
	rotation = Vector3(0.44 + 0.85 * back + 0.30 * raised + 0.10 * bend + 0.006 * sin(_time * 1.3), 0.06 - 0.22 * side * bend, 0.0)
	position = HELD + Vector3(0, 0.05 * back, 0.08 * back)
	_crank.rotation.x = -wound * TAU
	left.position = WINCH + _crank.basis * KNOB
	var from_eye := transform.affine_inverse()
	left.reach(from_eye * ELBOWS[0])
	right.reach(from_eye * ELBOWS[1])
	for i in _joints.size():
		# The thin end bends the most.
		var give := bend * 2.6 * pow((i + 0.5) / PARTS, 0.9) / PARTS
		_joints[i].rotation = Vector3(-give + (0.02 * back), give * side * 0.7, 0.0)


func tip() -> Vector3:
	return _tip.global_position
