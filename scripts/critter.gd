class_name Critter
extends Node3D
## The small animals of a town: hens that scratch about a yard, and a dog that
## runs after whoever it belongs to.

var leader: People

var _kind: String
var _land: Land
var _home: Vector3
var _room: float
var _to: Vector3
var _wait := 0.0
var _time := 0.0
var _pace := 0.0
var _head := Node3D.new()
var _legs: Array[Node3D] = []
var _tail: Node3D
var _luck := RandomNumberGenerator.new()


func _init(kind: String, land: Land, home: Vector3, room: float, luck: int) -> void:
	_kind = kind
	_land = land
	_home = home
	_room = room
	_to = home
	position = home
	_luck.seed = luck + 11
	_time = _luck.randf() * 9.0
	rotation.y = _luck.randf() * TAU
	if kind == "hen":
		_make_hen([Color("7a4526"), Color("b9ab92"), Color("2e2622"), Color("8f5a30"), Color("6d6256")][luck % 5])
	else:
		_make_dog()


func _hinge(at: Vector3, kit: MeshKit) -> Node3D:
	var joint := Node3D.new()
	joint.position = at
	joint.add_child(kit.node())
	add_child(joint)
	return joint


func _make_hen(coat: Color) -> void:
	var kit := MeshKit.new()
	kit.of(MeshKit.SMOOTH).body([
		Vector3(0, 0.30, 0.17), Vector3(0, 0.27, 0.12), Vector3(0, 0.225, 0.04), Vector3(0, 0.23, -0.06), Vector3(0, 0.28, -0.12),
	], [Vector2(0.01, 0.03), Vector2(0.045, 0.06), Vector2(0.085, 0.09), Vector2(0.075, 0.085), Vector2(0.035, 0.05)], coat, 12)
	for i in 4:
		kit.limb([Vector3((i - 1.5) * 0.012, 0.28, 0.12), Vector3((i - 1.5) * 0.022, 0.37, 0.20 + 0.01 * i)], [0.026, 0.010], coat.darkened(0.25), 6, 0.4)
	for side: float in [-1.0, 1.0]:
		kit.ball(Vector3(0.018, 0.055, 0.09), Vector3(side * 0.082, 0.24, 0.02), coat.darkened(0.12))
	add_child(kit.node())
	var head := MeshKit.new()
	head.of(MeshKit.SMOOTH).limb([Vector3(0, -0.02, 0.0), Vector3(0, 0.07, -0.035), Vector3(0, 0.115, -0.05)], [0.040, 0.026, 0.024], coat.lightened(0.06), 9)
	head.ball(Vector3(0.022, 0.024, 0.030), Vector3(0, 0.125, -0.06), coat.lightened(0.06))
	head.cone(0.010, 0.001, 0.032, 6, Vector3(0, 0.12, -0.10), Color("b08a3c"), Basis(Vector3.RIGHT, -PI / 2.0))
	head.box(Vector3(0.006, 0.026, 0.040), Vector3(0, 0.155, -0.058), Color("a02a20"))
	head.ball(Vector3(0.006, 0.014, 0.008), Vector3(0, 0.095, -0.085), Color("a02a20"))
	_head = _hinge(Vector3(0, 0.28, -0.11), head)
	for side: float in [-1.0, 1.0]:
		var leg := MeshKit.new()
		leg.of(MeshKit.SMOOTH).limb([Vector3.ZERO, Vector3(0, -0.155, 0.01)], [0.012, 0.007], Color("b08a3c"), 6)
		for toe: float in [-0.5, 0.0, 0.5]:
			leg.limb([Vector3(0, -0.158, 0.01), Vector3(toe * 0.05, -0.160, -0.045)], [0.006, 0.004], Color("b08a3c"), 5)
		_legs.append(_hinge(Vector3(side * 0.035, 0.165, 0.0), leg))


func _make_dog() -> void:
	var coat := Color("8a6238")
	var white := Color("cbbfa8")
	var paint := func(at: Vector3) -> Color: return coat.lerp(white, smoothstep(0.36, 0.30, at.y))
	var kit := MeshKit.new()
	kit.of(MeshKit.SMOOTH).body([
		Vector3(0, 0.42, 0.30), Vector3(0, 0.41, 0.24), Vector3(0, 0.40, 0.08), Vector3(0, 0.385, -0.10), Vector3(0, 0.40, -0.22), Vector3(0, 0.44, -0.28),
	], [Vector2(0.03, 0.04), Vector2(0.07, 0.08), Vector2(0.075, 0.085), Vector2(0.095, 0.115), Vector2(0.085, 0.10), Vector2(0.05, 0.07)], coat, 14, paint)
	add_child(kit.node())
	var head := MeshKit.new()
	head.of(MeshKit.SMOOTH).limb([Vector3(0, -0.04, 0.05), Vector3(0, 0.08, -0.05)], [0.070, 0.055], coat, 11)
	head.ball(Vector3(0.062, 0.060, 0.075), Vector3(0, 0.12, -0.09), coat)
	head.limb([Vector3(0, 0.105, -0.13), Vector3(0, 0.090, -0.215)], [0.040, 0.026], white, 10)
	head.of(MeshKit.SMOOTH, 0.8).ball(Vector3(0.014, 0.011, 0.012), Vector3(0, 0.105, -0.238), Color("0e0b0a"))
	for side: float in [-1.0, 1.0]:
		head.ball(Vector3(0.008, 0.010, 0.006), Vector3(side * 0.032, 0.138, -0.150), Color("120c08"))
		head.of(MeshKit.SMOOTH).limb([Vector3(side * 0.045, 0.165, -0.075), Vector3(side * 0.075, 0.150, -0.085), Vector3(side * 0.085, 0.085, -0.095)], [0.016, 0.026, 0.010], coat.darkened(0.35), 7, 0.4)
		head.of(MeshKit.SMOOTH, 0.8)
	_head = _hinge(Vector3(0, 0.47, -0.25), head)
	for i in 4:
		var front := i < 2
		var leg := MeshKit.new()
		leg.of(MeshKit.SMOOTH).limb([
			Vector3(0, 0.03, 0), Vector3(0, -0.13, 0.0 if front else -0.03), Vector3(0, -0.24, 0.0 if front else 0.035), Vector3(0, -0.345, 0.0),
		], [0.045 if front else 0.055, 0.032, 0.021, 0.019], coat, 9)
		leg.ball(Vector3(0.024, 0.016, 0.034), Vector3(0, -0.350, -0.012), white)
		_legs.append(_hinge(Vector3(-0.055 if i % 2 == 0 else 0.055, 0.365, -0.18 if front else 0.21), leg))
	var tail := MeshKit.new()
	tail.of(MeshKit.SMOOTH).limb([Vector3.ZERO, Vector3(0, 0.08, 0.10), Vector3(0, 0.20, 0.13)], [0.022, 0.018, 0.007], coat, 7)
	_tail = _hinge(Vector3(0, 0.44, 0.29), tail)


## Moves it along. [param you] scares hens that you walk into.
func live(delta: float, you: Vector3) -> void:
	_time += delta
	var fast := 0.5
	if leader != null:
		visible = leader.visible
		var beside := leader.position + Vector3(0.7, 0, 0.9).rotated(Vector3.UP, leader.rotation.y)
		if position.distance_to(beside) > 14.0:
			position = beside
		if beside.distance_to(_to) > 0.9:
			_to = beside
		fast = clampf(position.distance_to(_to) * 1.6, 0.8, 4.2)
	elif Vector2(you.x - position.x, you.z - position.z).length() < 1.5:
		var away := (position - you) * Vector3(1, 0, 1)
		_to = position + away.normalized() * 1.8
		_wait = 0.0
		fast = 2.4
	elif _wait <= 0.0 and position.distance_to(_to) < 0.25:
		_wait = _luck.randf_range(2.0, 7.0)
		var angle := _luck.randf() * TAU
		_to = _home + Vector3(cos(angle), 0, sin(angle)) * _room * sqrt(_luck.randf())
	_wait -= delta
	var to := (_to - position) * Vector3(1, 0, 1)
	var going := 0.0
	if to.length() > 0.2 and _wait <= 0.0:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-8.0 * delta))
		position += to.normalized() * minf(fast * delta, to.length())
		going = fast
	position.y = _land.height(position.x, position.z)
	_pace = lerpf(_pace, going, 1.0 - exp(-9.0 * delta))
	var stride := sin(_time * (15.0 if _kind == "hen" else 6.0 + 2.0 * _pace))
	for i in _legs.size():
		var turn := 1.0 if i in [0, 3] else -1.0
		_legs[i].rotation.x = stride * turn * minf(_pace * 0.55, 0.65)
	if _kind == "hen":
		var peck := 1.0 if _pace < 0.1 and fmod(_time * 0.6, 3.0) < 1.6 else 0.0
		var tap := 0.5 + 0.5 * sin(_time * 8.0)
		_head.rotation.x = lerp_angle(_head.rotation.x, -peck * (1.5 + 0.35 * tap), 1.0 - exp(-14.0 * delta))
		_head.position.z = -0.11 + 0.018 * stride * minf(_pace, 1.0)
	else:
		_head.rotation = Vector3(0.08 * sin(_time * 5.0), 0.4 * sin(_time * 0.7) * (1.0 - minf(_pace, 1.0)), 0)
		_tail.rotation.z = 0.55 * sin(_time * 13.0)
