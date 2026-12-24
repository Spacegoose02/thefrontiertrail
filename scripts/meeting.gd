class_name Meeting
extends Node3D
## The people of one of the [Happenings], standing where you find them with
## whatever they have beside them.

## How far from the middle of the road they wait, and how much room they need.
const ASIDE := 5.8
const ROOM := 6.5
## Where each person stands: along the road, and away from it.
const PLACES: Array[Vector2] = [Vector2(0.0, 0.0), Vector2(1.5, 0.5), Vector2(-1.3, 0.1)]

var id: String
## Press the button here to talk to them.
var spot: Spot

var _land: Land
var _middle: Vector3
## 1 when the road is to their left as they look at it, and -1 when to their right.
var _side: float
var _turned: Basis


## Which side of the road is the more level, for people met beside it.
static func side_at(land: Land, fenced: bool, z: float) -> float:
	if fenced:
		return -1.0
	var steep := [0.0, 0.0]
	for i in 2:
		var side := -1.0 if i == 0 else 1.0
		for along: float in [-4.0, 0.0, 4.0]:
			steep[i] += absf(land.by_road(z + along, side * (ASIDE + 3.0)).y - land.by_road(z + along, side * 3.0).y)
			steep[i] += 100.0 * land.water_depth(land.road_x(z) + side * ASIDE, z + along)
	return -1.0 if steep[0] <= steep[1] else 1.0


## [param aside] is how far to the right of the road they are, less than 0 for
## the left. [param meet] is called with this meeting when you talk to them.
func _init(world: World, which: String, z: float, aside: float, meet: Callable) -> void:
	name = "Meeting"
	id = which
	_land = world.land
	_side = signf(aside)
	_middle = _land.by_road(z, aside)
	_turned = Basis(Vector3.UP, _land.heading(z))
	var about: Dictionary = Happenings.ALL[id]
	var looks: Array = about["look"]
	for i in looks.size():
		var body := People.figure(looks[i])
		var at := _at(PLACES[i].x, PLACES[i].y)
		var to := _land.by_road(z + 2.0, 0.0) - at
		body.stand(at, atan2(-to.x, -to.z))
		if looks[i].get("sits", false):
			body.doing = "sit"
		add_child(body)
	# Grass trodden down by waiting.
	world.mow(_middle, Vector2(4.5, 6.5), _land.heading(z), 0.75)
	match String(about.get("scene", "")):
		"wagon":
			_broken_wagon(world)
		"baskets":
			_baskets()
		"pack":
			_pack()
		"herd":
			_herd()
		"deer":
			_deer()
		"horse", "deer_horse":
			_horse(about["scene"] == "deer_horse")
		"transit":
			_transit()
		"salt":
			var kit := MeshKit.new()
			for i in 2:
				kit.of(MeshKit.CLOTH).ball(Vector3(0.24, 0.34, 0.18), _at(-0.7 - 0.4 * i, -0.2) + Vector3.UP * 0.26, Room.CLOTH, Basis(Vector3.BACK, 0.15 - 0.3 * i), 0.02)
			add_child(kit.node())
	spot = Spot.new(_middle, about["prompt"], meet.bind(self), 3.6)
	world.spots.append(spot)


## Somewhere near them on the ground: along the road, and farther from it.
func _at(along: float, back: float) -> Vector3:
	var at := _middle + _turned * Vector3(back * _side, 0.0, along)
	return _land.on_ground(at.x, at.z)


func _broken_wagon(world: World) -> void:
	var at := _at(-3.4, 1.4)
	var body := Wagon.stranded(_land)
	body.transform = Transform3D(Basis(Vector3.UP, _land.heading(at.z) + 0.25 * _side) * Basis(Vector3.BACK, 0.13), at + Vector3.DOWN * 0.12)
	add_child(body)
	world.mow(at, Vector2(3.0, 5.0), _land.heading(at.z))
	# What is left of the wheel, and the trunk the boy sits on.
	var kit := MeshKit.new()
	var red := Color(0.38, 0.17, 0.12)
	var by := _at(0.2, 1.5)
	kit.of(MeshKit.WOOD).box(Vector3(0.5, 0.3, 0.8), _at(PLACES[2].x, PLACES[2].y + 0.06) + Vector3.UP * 0.13, Color(0.34, 0.23, 0.14), _turned)
	for i in 5:
		var turn := i * 1.3
		kit.of(MeshKit.WOOD).cone(0.024, 0.017, 0.5, 6, by + Vector3(cos(turn) * 0.3, 0.05 + 0.02 * i, sin(turn) * 0.3), red.lightened(0.05), Basis(Vector3.UP, turn * 1.7) * Basis(Vector3.RIGHT, 1.45))
	for i in 7:
		var turn := i * 0.27
		kit.box(Vector3(0.055, 0.075, 0.17), by + Vector3(cos(turn) * 0.6, 0.05, sin(turn) * 0.6), red, Basis(Vector3.UP, -turn))
	add_child(kit.node())


func _baskets() -> void:
	var kit := MeshKit.new()
	var straw := Color(0.52, 0.38, 0.21)
	for i in 4:
		var at := _at(-1.0 - 0.62 * (i % 2), -0.2 + 0.7 * (i / 2))
		kit.of(MeshKit.STRAW).cone(0.19, 0.27, 0.34, 18, at + Vector3.UP * 0.16, straw.darkened(0.05 * i))
		kit.ring(0.25, 0.285, at + Vector3.UP * 0.33, straw.darkened(0.2), 20)
		for n in 34 if i != 3 else 0:
			var out := 0.235 * sqrt((n + 0.5) / 34.0)
			kit.of(MeshKit.SMOOTH, 0.5).ball(Vector3(0.026, 0.02, 0.026), at + Vector3(cos(n * 2.4) * out, 0.355 - out * 0.12, sin(n * 2.4) * out), Color(0.26, 0.12, 0.06).lightened(0.05 * (n % 3)))
	# Burrs all over the ground.
	for n in 70:
		var out := 0.5 + 2.6 * sqrt(n / 70.0)
		var at := _at(cos(n * 2.4) * out, 0.8 + sin(n * 2.4) * out)
		kit.of(MeshKit.STRAW).ball(Vector3(0.045, 0.035, 0.045), at + Vector3.UP * 0.02, Color(0.50, 0.42, 0.20).darkened(0.08 * (n % 4)), Basis(Vector3.UP, n), 0.012)
	kit.of(MeshKit.WOOD).limb([_at(0.7, 0.5) + Vector3.UP * 0.04, _at(2.2, 0.9) + Vector3.UP * 0.05], [0.016, 0.018], Color(0.52, 0.39, 0.24), 7)
	add_child(kit.node())


func _pack() -> void:
	var kit := MeshKit.new()
	var at := _at(-0.9, -0.5)
	kit.of(MeshKit.WOOD).box(Vector3(0.75, 0.42, 0.5), at + Vector3.UP * 0.2, Color(0.30, 0.20, 0.12), _turned)
	kit.box(Vector3(0.75, 0.5, 0.05), at + _turned * Vector3(0, 0.62, 0.27), Color(0.33, 0.22, 0.13), _turned * Basis(Vector3.RIGHT, 0.2))
	kit.of(MeshKit.CLOTH)
	var cloths := [Color("7a2f34"), Color("3f5a74"), Color("b08a3a"), Color("5c6a45")]
	for i in 4:
		kit.box(Vector3(0.14, 0.05 + 0.02 * (i % 2), 0.38), at + _turned * Vector3(-0.27 + 0.18 * i, 0.44, 0), cloths[i], _turned)
	kit.of(MeshKit.SMOOTH, 0.7)
	for i in 5:
		# Tinware hung on the lid, and bottles in front.
		kit.cone(0.05, 0.05, 0.09, 14, at + _turned * Vector3(-0.28 + 0.14 * i, 0.66, 0.2), Room.TIN)
		kit.cone(0.028, 0.026, 0.13, 10, at + _turned * Vector3(-0.28 + 0.14 * i, 0.50, -0.2), Color(0.16, 0.30, 0.18))
	add_child(kit.node())


## Cattle on both sides of the road, heads every way.
func _herd() -> void:
	for i in 9:
		var one := Wagon.beast(false, i)
		# Those on the road stand along it, so that a wagon can get by.
		var back: float = [-3.0, 2.9, -8.9, 1.9, -3.1, -9.1, 3.6, -2.9, 2.6][i]
		one.position = _at(-9.0 + 2.4 * i, back)
		one.rotation.y = _turned.get_euler().y + 0.12 * (i % 3) + PI * (i % 2) if back < 0.0 else i * 2.3
		one.scale = Vector3.ONE * (0.86 + 0.05 * (i % 3))
		add_child(one)


func _deer() -> void:
	var deer := Animal.new("deer", _land, 3)
	deer.position = _at(-1.7, 0.2)
	deer.lie_dead()
	add_child(deer)
	var kit := MeshKit.new()
	kit.of(MeshKit.BARK).cone(0.24, 0.21, 2.6, 14, _at(0.2, 0.36) + Vector3.UP * 0.20, Builder.LOG, _turned * Basis(Vector3.RIGHT, PI / 2.0))
	add_child(kit.node())


## Someone's horse or mule, waiting behind them, with a deer across it or not.
func _horse(laden: bool) -> void:
	var one := Wagon.beast(true, 2)
	one.position = _at(-1.9, 0.9)
	one.rotation.y = _turned.get_euler().y + 0.5
	add_child(one)
	var kit := MeshKit.new()
	kit.of(MeshKit.SMOOTH, 0.3).ball(Vector3(0.27, 0.07, 0.30), Vector3(0, 1.50, 0.02), Color(0.22, 0.13, 0.08))
	if laden:
		var hide := Color(0.42, 0.29, 0.19)
		kit.of(MeshKit.SMOOTH).body([Vector3(-0.62, 1.12, 0.12), Vector3(-0.32, 1.52, 0.12), Vector3(0, 1.66, 0.12), Vector3(0.32, 1.52, 0.12), Vector3(0.60, 1.10, 0.12)],
			[Vector2(0.10, 0.10), Vector2(0.17, 0.15), Vector2(0.18, 0.15), Vector2(0.17, 0.15), Vector2(0.11, 0.11)], hide)
		for side: float in [-1.0, 1.0]:
			for z: float in [0.03, 0.2]:
				kit.limb([Vector3(side * 0.60, 1.14, z), Vector3(side * 0.64, 0.85, z), Vector3(side * 0.60, 0.55, z)], [0.04, 0.025, 0.018], hide.darkened(0.1), 7)
	one.add_child(kit.node())


## A telescope on three legs, and the little flags of a line.
func _transit() -> void:
	var kit := MeshKit.new()
	var at := _at(-0.9, -0.4)
	for i in 3:
		var out := Vector3(cos(i * TAU / 3.0), 0, sin(i * TAU / 3.0))
		kit.of(MeshKit.WOOD).limb([at + out * 0.52, at + out * 0.06 + Vector3.UP * 1.25], [0.018, 0.022], Color(0.46, 0.30, 0.16), 7)
	kit.of(MeshKit.SMOOTH, 0.8)
	var brass := Color(0.62, 0.45, 0.17)
	kit.cone(0.10, 0.10, 0.05, 20, at + Vector3.UP * 1.28, brass)
	kit.cone(0.02, 0.02, 0.14, 10, at + Vector3.UP * 1.36, brass)
	kit.cone(0.032, 0.024, 0.42, 16, at + Vector3.UP * 1.45, brass, _turned * Basis(Vector3.RIGHT, PI / 2.0 - 0.05))
	for i in 5:
		var flag := _at(-3.0 - 2.6 * i, 0.4 + 1.5 * i)
		kit.of(MeshKit.WOOD).cone(0.012, 0.012, 0.9, 6, flag + Vector3.UP * 0.42, Color(0.6, 0.5, 0.35))
		kit.of(MeshKit.CLOTH).box(Vector3(0.24, 0.15, 0.01), flag + _turned * Vector3(0.12, 0.78, 0), Color(0.86, 0.83, 0.74), _turned * Basis(Vector3.UP, 0.4))
	add_child(kit.node())
