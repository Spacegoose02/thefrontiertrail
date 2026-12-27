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
## How far a wagon with a driver goes on ahead before it waits for you.
const DRIVES_ON := 60.0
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
## 1 when one of the lead pair has been taken out to ride.
var spare := 0:
	set(to):
		spare = to
		_show_team()
## Somebody else holds the reins, so it comes along by itself.
var driven := false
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


## Somebody else's wagon without its team, and short of a wheel if it is [param broken].
static func stranded(land: Land, broken := true) -> Node3D:
	var whole := Wagon.new(land, 0.0)
	var body := whole._body
	whole.remove_child(body)
	if broken:
		whole._wheels[1].free()
	whole.free()
	return body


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
			if kind == "horses":
				one.wear("harness")
				one.wear("bridle")
		var kit := MeshKit.new()
		kit.surface = MeshKit.WOOD
		var wood := Color(0.40, 0.30, 0.20)
		kit.box(Vector3(0.09, 0.09, PAIR_LENGTH), Vector3(0, 0.75, 0.4), wood)
		if kind == "oxen":
			# A beam cut to lie over the two necks.
			var beam: Array[Vector3] = []
			var thick: Array[float] = []
			for k in 25:
				var part := (k - 12) / 12.0
				beam.append(Vector3(part * 0.92, 1.445 + 0.035 * cos(part * PI * 3.4), -0.93))
				thick.append(0.072 - 0.018 * smoothstep(0.7, 1.0, absf(part)))
			kit.of(MeshKit.SMOOTH, 0.1).limb(beam, thick, wood, 12)
			for side: float in [-1.0, 1.0]:
				# The bow that holds each neck to the yoke.
				var bow: Array[Vector3] = []
				var thin: Array[float] = []
				for k in 17:
					var turn := PI * k / 16.0
					var low := sin(turn)
					bow.append(Vector3(side * 0.55 - cos(turn) * 0.205, 1.50 - 0.76 * pow(low, 0.55), -0.93 - 0.03 * low))
					thin.append(0.016)
				kit.limb(bow, thin, wood.lightened(0.1), 7)
		else:
			kit.of(MeshKit.WOOD).box(Vector3(1.5, 0.07, 0.07), Vector3(0, 0.75, 1.42), wood)
		pair.add_child(kit.node())
		_add_box(pair, Vector3(1.7, 1.6, 2.4), Vector3(0, 0.8, 0))
	_show_team()
	if is_inside_tree():
		_place_on_road()
		reset_physics_interpolation()


## Hides the animal you took out of the team.
func _show_team() -> void:
	for i in _pairs.size():
		_pairs[i].get_child(0).visible = spare == 0 or i < _pairs.size() - 1


func can_pull() -> bool:
	return _pairs.size() > (1 if spare > 0 else 0)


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
	if can_pull() and beside and gap > GAP and gap < CALL_DISTANCE and not held:
		target = top * clampf((gap - GAP) / 1.5, 0.25, 1.0)
	if driven:
		# It keeps to its own pace, and waits rather than run over you or lose you.
		var in_the_way := gap > -0.5 and gap < GAP and absf(leader.x - path_x(leader.z)) < 1.8
		target = top if can_pull() and not in_the_way and gap > -DRIVES_ON else 0.0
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


## Puts it somewhere else on the road at once.
func put(at_z: float) -> void:
	z = at_z
	speed = 0.0
	_place_on_road()
	reset_physics_interpolation()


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
	var blue := Color(0.23, 0.28, 0.30)
	var wood := Color(0.40, 0.31, 0.21)
	var canvas := Color(0.70, 0.65, 0.55)
	var iron := Color(0.16, 0.16, 0.17)
	var kit := MeshKit.new()
	kit.of(MeshKit.WOOD).box(Vector3(1.15, 0.12, 3.3), Vector3(0, 0.88, 0), wood)
	for side: float in [-1.0, 1.0]:
		kit.of(MeshKit.PAINTED)
		for board in 3:
			kit.box(Vector3(0.05, 0.198, 3.4), Vector3(side * 0.6, 0.99 + board * 0.205, 0), blue.darkened(0.06 * (board % 2)))
			kit.box(Vector3(1.17, 0.19, 0.05), Vector3(0, 0.99 + board * 0.205, side * 1.68), blue)
		kit.of(MeshKit.WOOD)
		for i in 5:
			kit.box(Vector3(0.04, 0.70, 0.07), Vector3(side * 0.645, 1.20, (i - 2) * 0.78), wood.darkened(0.15))
		kit.box(Vector3(0.09, 0.05, 3.5), Vector3(side * 0.61, 1.52, 0), wood)
		kit.box(Vector3(1.45, 0.14, 0.13), Vector3(0, 0.6, side * 1.15), wood)
		kit.box(Vector3(0.9, 0.16, 0.16), Vector3(0, 0.76, side * 1.15), wood.darkened(0.1))
	kit.box(Vector3(0.1, 0.1, 3.0), Vector3(0, 0.62, -2.6), wood)
	kit.box(Vector3(0.09, 0.09, 2.4), Vector3(0, 0.66, 0), wood)
	kit.box(Vector3(0.55, 0.45, 0.4), Vector3(0, 1.15, 1.95), wood)
	kit.box(Vector3(0.60, 0.04, 0.45), Vector3(0, 1.39, 1.95), wood.lightened(0.05))
	# A water barrel and a tar bucket ride outside.
	kit.cone(0.17, 0.20, 0.27, 14, Vector3(0.84, 1.02, 0.2), wood)
	kit.cone(0.20, 0.17, 0.27, 14, Vector3(0.84, 1.29, 0.2), wood)
	kit.cone(0.09, 0.10, 0.20, 10, Vector3(-0.35, 0.50, 1.55), wood.darkened(0.5))
	kit.of(MeshKit.SMOOTH, 0.3)
	for y: float in [0.98, 1.155, 1.33]:
		kit.cone(0.203 if y == 1.155 else 0.192, 0.203 if y == 1.155 else 0.192, 0.03, 14, Vector3(0.84, y, 0.2), iron)
	_canvas(kit, canvas)
	_body.add_child(kit.node())
	_add_box(_body, Vector3(1.6, 2.5, 3.9), Vector3(0, 1.3, 0))

	for front: bool in [true, false]:
		var radius := 0.52 if front else 0.66
		for side: float in [-1.0, 1.0]:
			var wheel := _wheel(radius)
			wheel.position = Vector3(side * 0.8, radius, -1.15 if front else 1.15)
			_body.add_child(wheel)
			_wheels.append(wheel)


## Cloth stretched over seven hickory bows, sagging a little between them and
## drawn in around the opening at each end.
func _canvas(kit: MeshKit, canvas: Color) -> void:
	var rows: Array[PackedVector3Array] = []
	var steps := 42
	for i in steps + 1:
		var part := float(i) / steps
		var row := PackedVector3Array()
		var sag := absf(sin(part * PI * 6.0)) * 0.035
		var end := absf(part - 0.5) * 2.0
		var lean := (part - 0.5) * 2.0
		for k in 15:
			var angle := PI * k / 14.0
			var out := 0.72 - sag
			var high := 1.02 - sag
			# The ends flare, so rain drips clear of the box.
			var z := lean * (1.72 + 0.26 * sin(angle) * smoothstep(0.8, 1.0, end))
			var wrinkle := 0.010 * sin(k * 5.0 + i * 1.7) * sin(i * 0.9)
			row.append(Vector3(cos(angle) * (out + wrinkle), 1.47 + pow(sin(angle), 0.8) * (high + wrinkle), z))
		rows.append(row)
	kit.of(MeshKit.CLOTH).skin(rows, canvas, false, true)
	kit.of(MeshKit.WOOD)
	for bow in 7:
		var points: Array[Vector3] = []
		var sizes: Array[float] = []
		for k in 9:
			var angle := PI * k / 8.0
			points.append(Vector3(cos(angle) * 0.69, 1.45 + pow(sin(angle), 0.8) * 0.99, (bow - 3) * 0.57))
			sizes.append(0.018)
		kit.limb(points, sizes, Color(0.45, 0.35, 0.24), 5)
	# The back is drawn shut with a cord, but for a gap at the top.
	kit.of(MeshKit.CLOTH)
	for side: float in [-1.0, 1.0]:
		var half: Array[PackedVector3Array] = []
		for i in 9:
			var high := i / 8.0
			var row := PackedVector3Array()
			for k in 7:
				var part := k / 6.0
				var edge := sqrt(maxf(1.0 - high * high, 0.0)) * 0.69
				var fold := 0.03 * sin(part * 16.0) * (1.0 - high * 0.5)
				row.append(Vector3(side * lerpf(0.02 + 0.10 * high, maxf(edge, 0.02), part), 1.46 + high * 0.97, 1.66 + fold))
			half.append(row)
		kit.skin(half, canvas.darkened(0.12), false, true)


func _wheel(radius: float) -> Node3D:
	var red := Color(0.38, 0.17, 0.12)
	var kit := MeshKit.new()
	var parts := 32
	kit.of(MeshKit.SMOOTH)
	for i in parts:
		var turned := Basis(Vector3.RIGHT, i * TAU / parts)
		var long := TAU * (radius - 0.045) / parts + 0.012
		kit.box(Vector3(0.055, 0.075, long), turned * Vector3(0, radius - 0.055, 0), red, turned)
	for i in 12 if radius < 0.6 else 14:
		var turned := Basis(Vector3.RIGHT, i * TAU / (12.0 if radius < 0.6 else 14.0))
		kit.cone(0.024, 0.017, radius - 0.14, 6, turned * Vector3(0, radius * 0.5, 0), red.lightened(0.05), turned)
	kit.cone(0.085, 0.085, 0.24, 14, Vector3.ZERO, red.darkened(0.25), Basis(Vector3.BACK, PI / 2.0))
	kit.of(MeshKit.SMOOTH, 0.35)
	for i in parts:
		var turned := Basis(Vector3.RIGHT, i * TAU / parts)
		kit.box(Vector3(0.05, 0.014, TAU * radius / parts + 0.004), turned * Vector3(0, radius - 0.008, 0), Color(0.20, 0.18, 0.17), turned)
	kit.cone(0.05, 0.05, 0.30, 10, Vector3.ZERO, Color(0.15, 0.14, 0.14), Basis(Vector3.BACK, PI / 2.0))
	var wheel := kit.node()
	wheel.set_meta("radius", radius)
	return wheel


## An ox or a horse, facing along negative z. Its legs are listed in its metadata.
static func beast(horse: bool, shade: int) -> Beast:
	return Beast.new(horse, shade)


func _add_box(body: Node3D, size: Vector3, at: Vector3) -> void:
	var shape := BoxShape3D.new()
	shape.size = size
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.position = at
	body.add_child(holder)
