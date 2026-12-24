class_name Wagon
extends Node3D
## The family wagon and its team. On the road it follows you, keeping to the ruts.

## The team is spent and the wagon has started to roll back down.
signal rolled_back
## Nobody stopped it, and it has hit something.
signal crashed

const OX_SPEED := 2.2
const HORSE_SPEED := 3.1
const FRONT_TO_TEAM := 3.9
const PAIR_LENGTH := 2.9
## How close the lead animals come before they wait for you.
const GAP := 2.6
const CALL_DISTANCE := 45.0
const ROLL_SPEED := 3.2
const ROLL_LIMIT := 32.0
## How much breath the team gets back in each second of standing.
const RECOVERY := 0.04

## Where the wagon is along the road. It moves toward negative z.
var z := 0.0
var speed := 0.0
var animal := ""
## The team's breath, from 1 when fresh to 0 when spent. Only used on a mountain.
var breath := 1.0
var can_tire := false
## What the wagon weighs compared with what the team can haul.
var burden := 0.0
var rolling := false
## Leaves the road by this many meters to use the ford.
var lane := 0.0
## The front of the team will not pass this point along the road.
var limit := -INF
var floating := false
## Bogged down, or held for some other reason.
var held := false

var _land: Land
var _body := AnimatableBody3D.new()
var _wheels: Array[Node3D] = []
var _pairs: Array[Node3D] = []
var _legs: Array[Node3D] = []
var _stride := 0.0
var _rolled := 0.0


func _init(land: Land, at_z: float) -> void:
	_land = land
	z = at_z
	_body.sync_to_physics = false
	add_child(_body)
	_build_wagon()


func _ready() -> void:
	_place_on_road()
	reset_physics_interpolation()


## Hitches the animals you own. Safe to call again whenever that changes.
func hitch(kind: String, pairs: int) -> void:
	if kind == animal and pairs == _pairs.size():
		return
	animal = kind
	for pair in _pairs:
		pair.queue_free()
	_pairs.clear()
	_legs.clear()
	for i in pairs:
		var pair := AnimatableBody3D.new()
		pair.sync_to_physics = false
		add_child(pair)
		_pairs.append(pair)
		for side: float in [-1.0, 1.0]:
			var one := beast(kind == "horses", i * 2 + int(side > 0.0))
			one.position.x = side * 0.55
			pair.add_child(one)
			_legs.append_array(one.get_meta("legs"))
		var kit := MeshKit.new()
		var wood := Color(0.40, 0.30, 0.20)
		kit.box(Vector3(0.09, 0.09, PAIR_LENGTH), Vector3(0, 0.75, 0.4), wood)
		if kind == "oxen":
			kit.box(Vector3(1.75, 0.15, 0.17), Vector3(0, 1.42, -0.72), wood)
		pair.add_child(kit.node())
		_add_box(pair, Vector3(1.7, 1.6, 2.4), Vector3(0, 0.8, 0))
	if is_inside_tree():
		_place_on_road()
		reset_physics_interpolation()


## The front of the whole outfit.
func nose_z() -> float:
	return z - FRONT_TO_TEAM - maxf(_pairs.size() - 1, 0) * PAIR_LENGTH - 1.4


## Follows someone walking ahead along the road.
func follow(leader: Vector3, delta: float) -> void:
	if rolling:
		_roll_back(delta)
		return
	var gap := nose_z() - leader.z
	var beside := absf(leader.x - path_x(leader.z)) < 25.0
	var top := HORSE_SPEED if animal == "horses" else OX_SPEED
	var target := 0.0
	if not _pairs.is_empty() and beside and gap > GAP and gap < CALL_DISTANCE and not held:
		target = top * clampf((gap - GAP) / 1.5, 0.25, 1.0)
	if nose_z() <= limit:
		target = 0.0
		speed = 0.0
	if can_tire:
		target *= 1.0 - 0.4 * minf(burden, 1.0)
	speed = move_toward(speed, target, delta * 1.6)
	if speed < 0.01:
		breath = minf(breath + RECOVERY * delta, 1.0)
		return
	if can_tire:
		breath -= speed * delta * (0.002 + 0.016 * pow(burden, 1.5))
		if breath <= 0.0:
			breath = 0.0
			speed = 0.0
			rolling = true
			_rolled = 0.0
			rolled_back.emit()
			return
	_advance(speed * delta)


## Drifts across the river without anyone leading it.
func drift(delta: float) -> void:
	speed = move_toward(speed, 2.4, delta)
	_advance(speed * delta)


## The wagon's line: the road, or the way down to the ford and back.
func path_x(at_z: float) -> float:
	var out := smoothstep(-84.0, -60.0, -at_z) * (1.0 - smoothstep(60.0, 84.0, -at_z))
	return _land.road_x(at_z) + lane * out


func seat() -> Vector3:
	return _body.global_transform * Vector3(0.0, 1.15, -1.9)


## Stops a wagon that is rolling back.
func chock() -> void:
	rolling = false
	speed = 0.0
	breath = maxf(breath, 0.2)


func _roll_back(delta: float) -> void:
	speed = move_toward(speed, -ROLL_SPEED, delta * 0.9)
	_rolled -= speed * delta
	_advance(speed * delta)
	if _rolled > ROLL_LIMIT or z > World.WALK_RADIUS - 6.0:
		chock()
		crashed.emit()


func _advance(distance: float) -> void:
	z -= distance
	_stride += distance
	_place_on_road()
	for wheel in _wheels:
		wheel.rotation.x = -_stride / float(wheel.get_meta("radius"))
	for i in _legs.size():
		_legs[i].rotation.x = sin(_stride * 3.2 + float(_legs[i].get_meta("phase"))) * 0.42


func _place_on_road() -> void:
	_stand(_body, z, 1.1, 0.5)
	for i in _pairs.size():
		_stand(_pairs[i], z - FRONT_TO_TEAM - i * PAIR_LENGTH, 0.8, 0.95)


## [param sinks] is how deep it sits in the water when floating.
func _stand(node: Node3D, at_z: float, reach: float, sinks: float) -> void:
	var back := _footing(at_z + reach, sinks)
	var front := _footing(at_z - reach, sinks)
	node.transform = Transform3D(Basis.looking_at(front - back, Vector3.UP), (front + back) * 0.5)


func _footing(at_z: float, sinks: float) -> Vector3:
	var x := path_x(at_z)
	var y := _land.surface(x, at_z)
	if floating:
		y = maxf(y, _land.place.river_level - sinks)
	return Vector3(x, y, at_z)


func _build_wagon() -> void:
	var blue := Color(0.27, 0.36, 0.42)
	var wood := Color(0.44, 0.33, 0.22)
	var canvas := Color(0.86, 0.81, 0.70)
	var kit := MeshKit.new()
	kit.box(Vector3(1.15, 0.12, 3.3), Vector3(0, 0.88, 0), wood)
	for side: float in [-1.0, 1.0]:
		kit.box(Vector3(0.07, 0.62, 3.4), Vector3(side * 0.6, 1.2, 0), blue)
		kit.box(Vector3(1.25, 0.62, 0.07), Vector3(0, 1.2, side * 1.68), blue)
		kit.box(Vector3(1.45, 0.13, 0.13), Vector3(0, 0.6, side * 1.15), wood)
	kit.box(Vector3(0.1, 0.1, 3.0), Vector3(0, 0.62, -2.6), wood)
	kit.box(Vector3(0.55, 0.45, 0.4), Vector3(0, 1.15, 1.95), wood)
	var parts := 9
	for i in parts:
		var angle := PI * (i + 0.5) / parts
		var at := Vector3(cos(angle) * 0.70, 1.62 + sin(angle) * 0.98, 0)
		var turned := Basis(Vector3.BACK, angle - PI / 2.0)
		var shade := canvas.darkened(0.06 * (i % 2))
		kit.box(Vector3(0.40, 0.045, 3.75), at, shade, turned)
	kit.box(Vector3(1.2, 1.35, 0.03), Vector3(0, 1.85, 1.55), canvas.darkened(0.45))
	_body.add_child(kit.node())
	_add_box(_body, Vector3(1.6, 2.5, 3.9), Vector3(0, 1.3, 0))

	for front: bool in [true, false]:
		var radius := 0.52 if front else 0.66
		for side: float in [-1.0, 1.0]:
			var wheel := _wheel(radius)
			wheel.position = Vector3(side * 0.8, radius, -1.15 if front else 1.15)
			_body.add_child(wheel)
			_wheels.append(wheel)


func _wheel(radius: float) -> Node3D:
	var red := Color(0.50, 0.24, 0.17)
	var kit := MeshKit.new()
	kit.ring(radius - 0.09, radius, Vector3.ZERO, red, 18)
	for i in 5:
		kit.box(
			Vector3(0.045, (radius - 0.05) * 2.0, 0.06), Vector3.ZERO, red.lightened(0.08),
			Basis(Vector3.RIGHT, i * PI / 5.0)
		)
	kit.cone(0.1, 0.1, 0.24, 8, Vector3.ZERO, red.darkened(0.3), Basis(Vector3.BACK, PI / 2.0))
	var wheel := kit.node()
	wheel.set_meta("radius", radius)
	return wheel


## An ox or a horse, facing along negative z. Its legs are listed in its metadata.
static func beast(horse: bool, shade: int) -> Node3D:
	var coats: Array[Color] = [Color(0.45, 0.25, 0.15), Color(0.52, 0.33, 0.20), Color(0.36, 0.22, 0.15)]
	var coat: Color = coats[shade % coats.size()]
	var dark := coat.darkened(0.45)
	var kit := MeshKit.new()
	var back := 1.22 if horse else 1.08
	kit.ball(Vector3(0.33, 0.37, 0.92), Vector3(0, back, 0.05), coat, Basis.IDENTITY, 0.03)
	kit.ball(Vector3(0.35, 0.42, 0.42), Vector3(0, back + 0.03, -0.55), coat)
	kit.ball(Vector3(0.34, 0.39, 0.42), Vector3(0, back + 0.02, 0.62), coat)
	if horse:
		kit.cone(0.25, 0.14, 0.95, 8, Vector3(0, back + 0.48, -1.0), coat, Basis(Vector3.RIGHT, -0.65))
		kit.box(Vector3(0.06, 0.95, 0.16), Vector3(0, back + 0.62, -0.88), dark, Basis(Vector3.RIGHT, -0.65))
		kit.ball(Vector3(0.12, 0.15, 0.34), Vector3(0, back + 0.84, -1.42), coat, Basis(Vector3.RIGHT, -0.55))
		for side: float in [-1.0, 1.0]:
			kit.cone(0.045, 0.0, 0.17, 5, Vector3(side * 0.07, back + 1.10, -1.24), coat)
	else:
		kit.cone(0.29, 0.20, 0.6, 8, Vector3(0, back + 0.1, -0.98), coat, Basis(Vector3.RIGHT, -1.25))
		kit.ball(Vector3(0.17, 0.2, 0.33), Vector3(0, back + 0.12, -1.38), coat, Basis(Vector3.RIGHT, -0.5))
		kit.ball(Vector3(0.12, 0.11, 0.1), Vector3(0, back - 0.05, -1.62), Color(0.72, 0.60, 0.50))
		for side: float in [-1.0, 1.0]:
			kit.cone(
				0.045, 0.012, 0.42, 6, Vector3(side * 0.30, back + 0.36, -1.32), Color(0.83, 0.78, 0.66),
				Basis(Vector3.BACK, -side * 0.9)
			)
			kit.ball(Vector3(0.11, 0.045, 0.06), Vector3(side * 0.24, back + 0.17, -1.22), dark)
	kit.cone(0.05, 0.03, 0.8, 5, Vector3(0, back - 0.15, 1.02), dark, Basis(Vector3.RIGHT, -0.12))
	var animal_node := Node3D.new()
	animal_node.add_child(kit.node())
	var legs: Array[Node3D] = []
	for i in 4:
		var side := -1.0 if i % 2 == 0 else 1.0
		var front := i < 2
		var leg := MeshKit.new()
		var length := back - 0.12
		leg.cone(0.065, 0.12, length, 6, Vector3(0, -length * 0.5, 0), coat)
		leg.cone(0.085, 0.075, 0.12, 6, Vector3(0, -length + 0.02, 0), dark)
		var node := leg.node()
		node.position = Vector3(side * 0.19, length, -0.62 if front else 0.68)
		node.set_meta("phase", PI if (i == 0 or i == 3) else 0.0)
		animal_node.add_child(node)
		legs.append(node)
	animal_node.set_meta("legs", legs)
	return animal_node


func _add_box(body: Node3D, size: Vector3, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.position = at
	body.add_child(holder)
