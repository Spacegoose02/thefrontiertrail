class_name Room
extends RefCounted
## The inside of a building you can walk into. The front door is toward positive z,
## and the hearth, if there is one, is at the right-hand end.

const WOOD := Color(0.45, 0.33, 0.22)
const DARK_WOOD := Color(0.29, 0.20, 0.14)
const PLASTER := Color(0.77, 0.72, 0.62)
const CLOTH := Color(0.74, 0.68, 0.56)
const IRON := Color(0.15, 0.15, 0.16)
const TIN := Color(0.52, 0.53, 0.52)

var kind: String
## The building this is in. Everything here is measured from it.
var node: Node3D
## Width and depth of the floor between the walls, and its height.
var size: Vector2
var floor_y: float
## How far from the middle the porch or doorstep ends, and where its steps reach the ground.
var steps := Vector2.ZERO
## The flames and light in the hearth, hidden while the fire is out.
var fire: Array[Node3D] = []

var _kit := MeshKit.new()
var _builder: Builder
var _luck := RandomNumberGenerator.new()


func _init(builder: Builder, what: String, inside: Node3D, across: Vector2, floor_height: float) -> void:
	_builder = builder
	kind = what
	node = inside
	size = across
	floor_y = floor_height
	_luck.seed = hash(what)


func holds(at: Vector3) -> bool:
	var here := node.transform.affine_inverse() * at
	return absf(here.x) < size.x * 0.5 and absf(here.z) < size.y * 0.5 and here.y > -1.0 and here.y < 5.0


func furnish(hearth: bool) -> void:
	match kind:
		"store":
			_store()
		"tavern":
			_tavern()
		"office":
			_office()
		"court":
			_court()
		"stable":
			_stable()
		"barn":
			_barn()
		"smithy":
			_smithy()
		_:
			_home()
	if hearth:
		_hearth()
	node.add_child(_kit.node())


func set_fire(burning: bool) -> void:
	for part in fire:
		part.visible = burning


## A place on the floor, as seen by the world.
func spot(x: float, z: float) -> Vector3:
	return node.transform * Vector3(x, floor_y, z)


## Someone in the room. They face the door unless turned.
func person(x: float, z: float, look: Dictionary, turn := 0.0) -> Vector3:
	var body := People.figure(look)
	body.position = Vector3(x, floor_y, z)
	body.rotation.y = PI + turn
	node.add_child(body)
	var shape := CylinderShape3D.new()
	shape.radius = 0.28
	shape.height = 1.7
	_builder.wall(shape, node.transform * Transform3D(Basis.IDENTITY, Vector3(x, floor_y + 0.85, z)))
	return spot(x, z)


func _box(across: Vector3, x: float, y: float, z: float, color: Color, solid := false) -> void:
	_kit.box(across, Vector3(x, floor_y + y, z), color)
	if solid:
		_block(across, x, y, z)


func _block(across: Vector3, x: float, y: float, z: float) -> void:
	var shape := BoxShape3D.new()
	shape.size = across
	_builder.wall(shape, node.transform * Transform3D(Basis.IDENTITY, Vector3(x, floor_y + y, z)))


## A warm lamp hung from the ceiling.
func _lamp(x: float, z: float, y := 2.15, reach := 7.5) -> void:
	_kit.cone(0.008, 0.008, 2.75 - y, 4, Vector3(x, floor_y + (y + 2.75) * 0.5, z), IRON)
	_kit.cone(0.075, 0.075, 0.03, 8, Vector3(x, floor_y + y - 0.13, z), IRON)
	_kit.cone(0.095, 0.03, 0.06, 8, Vector3(x, floor_y + y + 0.11, z), IRON)
	_flame(Vector3(x, floor_y + y, z), Vector3(0.055, 0.09, 0.055), Color(1.0, 0.72, 0.36), 1.5)
	_light(Vector3(x, floor_y + y - 0.05, z), Color(1.0, 0.78, 0.50), 1.5, reach)


func _flame(at: Vector3, across: Vector3, color: Color, strength: float) -> void:
	var glow := StandardMaterial3D.new()
	glow.albedo_color = color
	glow.emission_enabled = true
	glow.emission = color
	glow.emission_energy_multiplier = strength
	var fire := MeshKit.new()
	fire.ball(across, at, color)
	var lit := fire.node(glow)
	lit.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	node.add_child(lit)


func _light(at: Vector3, color: Color, energy: float, reach: float) -> void:
	var light := OmniLight3D.new()
	light.position = at
	light.light_color = color
	light.light_energy = energy
	light.omni_range = reach
	light.omni_attenuation = 1.1
	node.add_child(light)


func _hearth(z := 0.0) -> void:
	var before := node.get_child_count()
	var x := size.x * 0.5
	var stone := Color(0.42, 0.39, 0.36)
	_kit.surface = MeshKit.RUBBLE
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.55, 1.35, 0.35), x - 0.27, 0.67, z + side * 0.78, stone.lightened(0.04 * side))
	_box(Vector3(0.55, 1.4, 1.95), x - 0.27, 2.02, z, stone)
	_box(Vector3(0.08, 1.35, 1.25), x - 0.05, 0.67, z, Color(0.07, 0.06, 0.05))
	_kit.of(MeshKit.HEWN)
	_box(Vector3(0.72, 0.12, 2.15), x - 0.34, 1.42, z, DARK_WOOD)
	_kit.of(MeshKit.ROCK)
	_box(Vector3(0.95, 0.05, 1.95), x - 0.47, 0.025, z, stone.darkened(0.2))
	_kit.of(MeshKit.BARK)
	_block(Vector3(0.6, 2.7, 1.95), x - 0.28, 1.35, z)
	for i in 3:
		_kit.cone(0.06, 0.055, 0.85, 7, Vector3(x - 0.30 + 0.09 * (i - 1), floor_y + 0.12 + 0.10 * (i % 2), z),
			Color(0.16, 0.11, 0.08), Basis(Vector3.UP, 0.25 * (i - 1)) * Basis(Vector3.RIGHT, PI / 2.0))
	_kit.of(MeshKit.GUESS)
	node.add_child(Flames.embers(Vector3(0.25, 0.05, 0.7), Vector3(x - 0.32, floor_y + 0.09, z), _luck))
	var flames := Flames.new(0.62, 2.4, 6.5).light_from(Vector3(-0.55, 0.55, 0.0))
	flames.position = Vector3(x - 0.30, floor_y + 0.10, z)
	node.add_child(flames)
	fire.assign(node.get_children().slice(before))
	# A kettle on a crane.
	_kit.cone(0.012, 0.012, 0.42, 5, Vector3(x - 0.42, floor_y + 1.12, z), IRON)
	_kit.ball(Vector3(0.15, 0.13, 0.15), Vector3(x - 0.42, floor_y + 0.84, z), IRON)


func _table(x: float, z: float, long: float, wide: float, tall := 0.76) -> void:
	_box(Vector3(long, 0.05, wide), x, tall, z, WOOD)
	_box(Vector3(long - 0.2, 0.09, wide - 0.2), x, tall - 0.07, z, WOOD.darkened(0.2))
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.07, tall, 0.07), x + sx * (long * 0.5 - 0.12), tall * 0.5, z + sz * (wide * 0.5 - 0.1), WOOD.darkened(0.25))
	_block(Vector3(long, tall, wide), x, tall * 0.5, z)


func _bench(x: float, z: float, long: float, turned := false) -> void:
	var across := Vector3(0.30, 0.05, long) if turned else Vector3(long, 0.05, 0.30)
	_box(across, x, 0.45, z, WOOD.lightened(0.05))
	for side: float in [-1.0, 1.0]:
		var out := side * (long * 0.5 - 0.18)
		_box(Vector3(0.26, 0.44, 0.05) if turned else Vector3(0.05, 0.44, 0.26),
			x + (0.0 if turned else out), 0.22, z + (out if turned else 0.0), WOOD.darkened(0.2))
	_block(Vector3(across.x, 0.5, across.z), x, 0.25, z)


func _chair(x: float, z: float, turn: float) -> void:
	var turned := Basis(Vector3.UP, turn)
	var at := Vector3(x, floor_y, z)
	_kit.box(Vector3(0.42, 0.045, 0.40), at + Vector3(0, 0.45, 0), WOOD, turned)
	for sx: float in [-1.0, 1.0]:
		_kit.box(Vector3(0.04, 0.45, 0.04), at + turned * Vector3(sx * 0.18, 0.225, -0.17), DARK_WOOD, turned)
		_kit.box(Vector3(0.04, 1.0, 0.04), at + turned * Vector3(sx * 0.18, 0.5, 0.18), DARK_WOOD, turned)
	for y: float in [0.62, 0.78, 0.94]:
		_kit.box(Vector3(0.38, 0.06, 0.025), at + turned * Vector3(0, y, 0.18), WOOD, turned)
	_block(Vector3(0.42, 0.9, 0.42), x, 0.45, z)


func _barrel(x: float, z: float, big := 1.0) -> void:
	var at := Vector3(x, floor_y, z)
	var tone := WOOD.lightened(_luck.randf() * 0.08)
	_kit.cone(0.24 * big, 0.29 * big, 0.42 * big, 20, at + Vector3.UP * 0.21 * big, tone)
	_kit.cone(0.29 * big, 0.24 * big, 0.42 * big, 20, at + Vector3.UP * 0.63 * big, tone)
	for y: float in [0.12, 0.33, 0.51, 0.72]:
		var out := lerpf(0.294, 0.262, absf(y - 0.42) / 0.3)
		_kit.cone(out * big, out * big, 0.035, 20, at + Vector3.UP * y * big, IRON.lightened(0.1))
	_block(Vector3(0.52, 0.84, 0.52) * big, x, 0.42 * big, z)


func _sack(x: float, y: float, z: float, turn := 0.0) -> void:
	var at := Vector3(x, floor_y + y, z)
	_kit.of(MeshKit.CLOTH).ball(Vector3(0.30, 0.15, 0.20), at + Vector3.UP * 0.14, CLOTH.darkened(_luck.randf() * 0.12), Basis(Vector3.UP, turn), 0.03)
	_kit.of(MeshKit.GUESS)


## Shelves against the back wall, filled with small things.
func _shelves(x: float, long: float, goods: String, z := INF) -> void:
	if z == INF:
		z = -size.y * 0.5 + 0.27
	_box(Vector3(long, 2.3, 0.03), x, 1.15, z - 0.17, DARK_WOOD)
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.05, 2.3, 0.36), x + side * long * 0.5, 1.15, z, DARK_WOOD)
	_block(Vector3(long, 2.3, 0.4), x, 1.15, z)
	for shelf in 5:
		var y := 0.12 + shelf * 0.46
		_box(Vector3(long, 0.035, 0.36), x, y, z, WOOD)
		var at := x - long * 0.5 + 0.16
		while at < x + long * 0.5 - 0.42:
			at += _thing(at, y + 0.018, z, goods) + 0.025


## Puts one thing on a shelf and returns how wide it is.
func _thing(x: float, y: float, z: float, goods: String) -> float:
	var at := Vector3(x, floor_y + y, z)
	var pick := _luck.randf()
	if goods == "books" or (goods == "store" and pick < 0.12):
		var covers: Array[Color] = [Color("5b2a22"), Color("3a3f2c"), Color("6a4a2a"), Color("2b3340")]
		var tall := _luck.randf_range(0.22, 0.32)
		_kit.box(Vector3(0.055, tall, 0.20), at + Vector3(0.03, tall * 0.5, 0), covers[_luck.randi() % 4])
		return 0.035
	if goods == "bottles" or pick < 0.42:
		var glass: Array[Color] = [Color("35513b"), Color("5a3a1c"), Color("8a9aa0"), Color("2f4660")]
		var tone: Color = glass[_luck.randi() % 4]
		_kit.of(MeshKit.SMOOTH, 0.9).cone(0.045, 0.045, 0.16, 12, at + Vector3(0.05, 0.08, 0), tone)
		_kit.cone(0.045, 0.018, 0.03, 12, at + Vector3(0.05, 0.175, 0), tone)
		_kit.cone(0.018, 0.016, 0.06, 10, at + Vector3(0.05, 0.215, 0), tone.lightened(0.1))
		_kit.of(MeshKit.GUESS)
		return 0.10
	if pick < 0.62:
		var bolts: Array[Color] = [Color("7a3b34"), Color("40566b"), Color("8a7a48"), Color("5d6b4c"), Color("b9ab8c")]
		_kit.of(MeshKit.CLOTH)
		for i in 3:
			_kit.box(Vector3(0.36, 0.075, 0.24), at + Vector3(0.18, 0.04 + i * 0.08, 0), bolts[_luck.randi() % 5])
		_kit.of(MeshKit.GUESS)
		return 0.36
	if pick < 0.82:
		_kit.cone(0.085, 0.075, 0.20, 10, at + Vector3(0.09, 0.10, 0), Color("a08a68"))
		_kit.cone(0.06, 0.06, 0.03, 10, at + Vector3(0.09, 0.215, 0), Color("5a4030"))
		return 0.18
	_kit.box(Vector3(0.24, 0.17, 0.22), at + Vector3(0.12, 0.085, 0), WOOD.lightened(0.12))
	return 0.24


func _counter(x: float, z: float, long: float) -> void:
	_box(Vector3(long, 0.95, 0.5), x, 0.475, z, DARK_WOOD.lightened(0.05), true)
	_box(Vector3(long + 0.12, 0.06, 0.64), x, 0.98, z, WOOD.lightened(0.06))
	var panels := int(long / 0.8)
	for i in panels:
		_box(Vector3(long / panels - 0.14, 0.62, 0.02), x + (i + 0.5) * long / panels - long * 0.5, 0.48, z + 0.255, WOOD.darkened(0.12))


func _mug(x: float, y: float, z: float) -> void:
	_kit.of(MeshKit.SMOOTH, 0.5).cone(0.045, 0.04, 0.11, 14, Vector3(x, floor_y + y + 0.055, z), TIN)
	_kit.of(MeshKit.GUESS)


func _store() -> void:
	var back := -size.y * 0.5
	var long := minf(size.x - 4.2, 6.4)
	_shelves(-0.7, long + 0.6, "store")
	_counter(-0.7, back + 1.75, long)
	# Scales, a ledger and a jar on the counter.
	var top := floor_y + 1.01
	var z := back + 1.75
	_kit.cone(0.07, 0.05, 0.04, 8, Vector3(-2.4, top + 0.02, z), IRON)
	_kit.cone(0.012, 0.012, 0.34, 6, Vector3(-2.4, top + 0.19, z), IRON)
	_kit.box(Vector3(0.46, 0.018, 0.018), Vector3(-2.4, top + 0.35, z), IRON)
	for side: float in [-1.0, 1.0]:
		_kit.cone(0.05, 0.09, 0.03, 10, Vector3(-2.4 + side * 0.21, top + 0.14, z), Color(0.62, 0.48, 0.24))
		_kit.cone(0.004, 0.004, 0.2, 4, Vector3(-2.4 + side * 0.21, top + 0.25, z), IRON)
	_kit.box(Vector3(0.42, 0.03, 0.28), Vector3(-0.1, top + 0.015, z), Color(0.80, 0.75, 0.62), Basis(Vector3.UP, 0.15))
	_kit.cone(0.09, 0.09, 0.22, 10, Vector3(1.4, top + 0.11, z), Color("9aa6a0"))
	var left := -size.x * 0.5
	for i in 4:
		_barrel(left + 0.45, back + 1.3 + i * 0.72)
	for i in 6:
		_sack(left + 1.05 + 0.1 * (i % 2), 0.02 + 0.24 * (i / 3), size.y * 0.5 - 1.7 + 0.42 * (i % 3), PI / 2.0)
	_block(Vector3(0.7, 0.6, 1.5), left + 1.1, 0.3, size.y * 0.5 - 1.3)
	_barrel(size.x * 0.5 - 2.0, back + 2.0, 0.8)
	_table(size.x * 0.5 - 2.6, size.y * 0.5 - 1.2, 1.3, 0.75)
	for i in 5:
		_kit.box(Vector3(0.44, 0.07, 0.3), Vector3(size.x * 0.5 - 2.8, floor_y + 0.82 + i * 0.07, size.y * 0.5 - 1.2),
			[Color("6d3a32"), Color("8c8468"), Color("44586a")][i % 3])
	_lamp(-0.7, back + 2.9)
	_lamp(left + 2.0, size.y * 0.5 - 1.6)


func _tavern() -> void:
	var back := -size.y * 0.5
	var left := -size.x * 0.5
	_shelves(left + 2.6, 3.2, "bottles")
	_counter(left + 2.6, back + 1.7, 3.6)
	for i in 5:
		_mug(left + 1.4 + i * 0.5, 1.01, back + 1.65 + 0.08 * (i % 2))
	for i in 2:
		_barrel(left + 5.2 + i * 0.66, back + 0.42, 1.05)
	for place: Vector2 in [Vector2(2.6, back + 1.9), Vector2(3.4, size.y * 0.5 - 1.7), Vector2(-3.8, size.y * 0.5 - 1.6)]:
		_table(place.x, place.y, 1.9, 0.8)
		for side: float in [-1.0, 1.0]:
			_bench(place.x, place.y + side * 0.68, 1.7)
		for i in 3:
			_mug(place.x - 0.6 + i * 0.55, 0.79, place.y + 0.18 * (i % 2 * 2 - 1))
		_kit.cone(0.13, 0.15, 0.03, 12, Vector3(place.x + 0.2, floor_y + 0.80, place.y), TIN)
		_lamp(place.x, place.y, 2.1, 6.0)
	_lamp(left + 2.6, back + 2.0, 2.2, 6.0)


func _office() -> void:
	var back := -size.y * 0.5
	var left := -size.x * 0.5
	_shelves(-1.1, 2.6, "bottles")
	_table(-0.6, back + 1.55, 1.7, 0.75)
	_kit.box(Vector3(0.36, 0.02, 0.26), Vector3(-0.3, floor_y + 0.80, back + 1.6), Color(0.82, 0.78, 0.66), Basis(Vector3.UP, 0.2))
	_kit.cone(0.055, 0.075, 0.09, 9, Vector3(-1.1, floor_y + 0.83, back + 1.5), Color("c9c2b0"))
	_kit.cone(0.016, 0.022, 0.16, 6, Vector3(-1.08, floor_y + 0.90, back + 1.5), Color("c9c2b0"), Basis(Vector3.BACK, -0.4))
	# The doctor's bag.
	_kit.box(Vector3(0.34, 0.2, 0.18), Vector3(0.04, floor_y + 0.89, back + 1.45), Color("2a1d16"))
	_bed(left + 0.55, 0.9)
	_chair(1.6, back + 1.1, 0.4)
	_lamp(-0.4, back + 1.9)


## A narrow bed along the left or right wall.
func _bed(x: float, z: float, quilt := Color("6b4a48")) -> void:
	_box(Vector3(0.95, 0.10, 1.95), x, 0.36, z, DARK_WOOD)
	_kit.of(MeshKit.CLOTH)
	_box(Vector3(0.88, 0.16, 1.85), x, 0.48, z, CLOTH)
	_box(Vector3(0.93, 0.14, 1.25), x, 0.52, z + 0.28, quilt)
	for i in 3:
		_box(Vector3(0.950, 0.160, 0.10), x, 0.520, z - 0.12 + i * 0.4, quilt.lightened(0.25))
	_kit.ball(Vector3(0.32, 0.09, 0.19), Vector3(x, floor_y + 0.60, z - 0.68), Color("b8b2a2"))
	_kit.of(MeshKit.GUESS)
	for sx: float in [-1.0, 1.0]:
		for sz: float in [-1.0, 1.0]:
			_box(Vector3(0.07, 0.95 if sz < 0.0 else 0.7, 0.07), x + sx * 0.46, 0.47 if sz < 0.0 else 0.35, z + sz * 0.97, DARK_WOOD)
	_box(Vector3(0.9, 0.35, 0.04), x, 0.74, z - 0.97, DARK_WOOD)
	_block(Vector3(0.98, 0.6, 2.0), x, 0.3, z)


func _court() -> void:
	var back := -size.y * 0.5
	# The judge's bench on its platform, and the clerk's table in front of it.
	_box(Vector3(5.0, 0.35, 1.9), 0.0, 0.17, back + 0.95, WOOD.darkened(0.15), true)
	_box(Vector3(3.0, 1.05, 0.6), 0.0, 0.87, back + 1.45, DARK_WOOD, true)
	_box(Vector3(3.2, 0.06, 0.75), 0.0, 1.42, back + 1.45, WOOD)
	_box(Vector3(0.8, 1.9, 0.10), 0.0, 1.3, back + 0.12, DARK_WOOD)
	_table(-1.6, back + 3.3, 2.0, 0.85)
	for i in 3:
		_kit.box(Vector3(0.34, 0.06, 0.26), Vector3(-2.2, floor_y + 0.82 + 0.06 * i, back + 3.3), Color("5b2a22").lightened(0.05 * i), Basis(Vector3.UP, 0.12 * i))
	_kit.box(Vector3(0.62, 0.035, 0.42), Vector3(-1.3, floor_y + 0.80, back + 3.3), Color(0.83, 0.79, 0.67))
	_shelves(-size.x * 0.5 + 1.5, 2.2, "books")
	_shelves(size.x * 0.5 - 1.5, 2.2, "books")
	# A rail, then seats for the public.
	for side: float in [-1.0, 1.0]:
		var x := side * (size.x * 0.25 + 0.45)
		var long := size.x * 0.5 - 1.3
		_box(Vector3(long, 0.07, 0.10), x, 0.92, 0.6, DARK_WOOD)
		for i in 9:
			_box(Vector3(0.05, 0.9, 0.05), x + (i / 8.0 - 0.5) * (long - 0.1), 0.45, 0.6, WOOD)
		_block(Vector3(long, 1.0, 0.12), x, 0.5, 0.6)
		for row in 3:
			_bench(x, 1.6 + row * 1.05, long - 0.4)
	_lamp(-1.6, back + 3.4, 2.15, 8.0)
	_lamp(2.6, 1.8, 2.15, 8.0)


func _stable() -> void:
	var back := -size.y * 0.5
	var stalls := 4
	for i in stalls + 1:
		var x := lerpf(-size.x * 0.5 + 0.1, size.x * 0.5 - 0.1, float(i) / stalls)
		for y: float in [0.35, 0.75, 1.15]:
			_box(Vector3(0.06, 0.28, 3.4), x, y, back + 1.7, WOOD.darkened(0.05 * i))
		_box(Vector3(0.16, 2.6, 0.16), x, 1.3, back + 3.45, DARK_WOOD)
		_block(Vector3(0.16, 1.5, 3.5), x, 0.75, back + 1.75)
	for i in stalls:
		var x := lerpf(-size.x * 0.5, size.x * 0.5, (i + 0.5) / stalls)
		_box(Vector3(1.7, 0.4, 0.45), x, 0.75, back + 0.28, WOOD)
		_straw(x, back + 1.8, 1.2)
		if i == 2:
			continue
		var beast: Node3D = Wagon.beast(i != 1, i)
		beast.position = Vector3(x, floor_y, back + 1.75)
		# Tails toward the door, except one that has turned to look.
		beast.rotation.y = PI if i == 1 else 0.0
		node.add_child(beast)
		_block(Vector3(0.8, 1.6, 2.4), x, 0.8, back + 1.75)
	for i in 7:
		var x := size.x * 0.5 - 0.75 - 0.95 * (i % 2)
		_kit.of(MeshKit.STRAW).box(Vector3(0.9, 0.45, 0.6), Vector3(x, floor_y + 0.23 + 0.46 * (i / 4), size.y * 0.5 - 0.6 - 0.65 * (i / 2 % 2)), Color("9a834a").darkened(0.05 * (i % 3)))
	_kit.of(MeshKit.GUESS)
	_block(Vector3(1.95, 1.0, 1.4), size.x * 0.5 - 1.2, 0.5, size.y * 0.5 - 0.9)
	_barrel(-size.x * 0.5 + 0.5, size.y * 0.5 - 0.6)
	_barrel(-size.x * 0.5 + 1.2, size.y * 0.5 - 0.5, 0.8)
	# Collars and rope on the wall.
	for i in 3:
		_kit.ring(0.16, 0.24, Vector3(-size.x * 0.5 + 0.10, floor_y + 1.65, 0.6 + i * 0.75), Color("3a271a"), 12)
	_lamp(-2.4, back + 4.6, 2.2, 9.0)
	_lamp(3.0, back + 4.6, 2.2, 9.0)


## Your own barn: hay, a corn crib and room for the team.
func _barn() -> void:
	var back := -size.y * 0.5
	var right := size.x * 0.5
	for y: float in [0.35, 0.8, 1.25]:
		_box(Vector3(2.4, 0.3, 0.06), right - 1.2, y, back + 2.2, WOOD)
	for i in 12:
		_kit.cone(0.045, 0.012, 0.24, 6, Vector3(right - 2.1 + 0.17 * i, floor_y + 0.9 + 0.05 * (i % 3), back + 1.5),
			Color("c9a23f"), Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.BACK, 0.5 * (i % 4)))
	_box(Vector3(2.3, 0.85, 1.9), right - 1.2, 0.42, back + 1.1, Color("b8923a"), true)
	for i in 7:
		_kit.of(MeshKit.STRAW).box(Vector3(0.9, 0.45, 0.6), Vector3(-right + 0.7 + 0.95 * (i % 2), floor_y + 0.23 + 0.46 * (i / 4), back + 0.5 + 0.65 * (i / 2 % 2)),
			Color("9a834a").darkened(0.05 * (i % 3)))
	_kit.of(MeshKit.GUESS)
	_block(Vector3(1.95, 1.0, 1.4), -right + 1.2, 0.5, back + 0.8)
	_barrel(-right + 0.5, size.y * 0.5 - 0.6)
	_straw(0.0, 0.0, 1.8)
	_lamp(0.0, 0.4, 2.2, 8.0)


func _straw(x: float, z: float, wide: float) -> void:
	_kit.of(MeshKit.STRAW).cone(wide * 0.75, wide * 0.6, 0.05, 18, Vector3(x, floor_y + 0.025, z), Color("8f7844"))
	_kit.of(MeshKit.GUESS)


func _smithy() -> void:
	var back := -size.y * 0.5
	var right := size.x * 0.5
	var stone := Color(0.46, 0.39, 0.33)
	_kit.surface = MeshKit.RUBBLE
	_box(Vector3(1.5, 0.85, 1.3), right - 0.75, 0.42, back + 1.2, stone, true)
	_box(Vector3(0.35, 1.3, 1.3), right - 0.17, 1.4, back + 1.2, stone.darkened(0.25))
	_box(Vector3(1.54, 0.5, 1.36), right - 0.77, 2.05, back + 1.2, stone.lightened(0.05))
	_box(Vector3(1.0, 0.5, 0.9), right - 0.5, 2.5, back + 1.2, stone)
	_kit.surface = MeshKit.GUESS
	for side: float in [-1.0, 1.0]:
		_box(Vector3(0.12, 1.0, 0.12), right - 1.4, 1.33, back + 1.2 + side * 0.58, IRON)
	node.add_child(Flames.embers(Vector3(0.8, 0.12, 0.7), Vector3(right - 0.8, floor_y + 0.88, back + 1.2), _luck))
	var fire := Flames.new(0.5, 3.0, 7.5).light_from(Vector3(-0.6, 0.4, 0.2))
	fire.position = Vector3(right - 0.8, floor_y + 0.88, back + 1.2)
	node.add_child(fire)
	# Bellows, anvil and trough.
	_kit.box(Vector3(0.7, 0.10, 1.0), Vector3(right - 0.7, floor_y + 1.05, back + 2.6), WOOD, Basis(Vector3.RIGHT, 0.12))
	_kit.box(Vector3(0.62, 0.26, 0.9), Vector3(right - 0.7, floor_y + 0.88, back + 2.6), Color("3a271a"), Basis(Vector3.RIGHT, 0.06))
	for side: float in [-1.0, 1.0]:
		for end: float in [-1.0, 1.0]:
			_box(Vector3(0.09, 0.8, 0.09), right - 0.7 + side * 0.28, 0.4, back + 2.6 + end * 0.38, DARK_WOOD)
	_block(Vector3(0.8, 1.1, 1.1), right - 0.7, 0.55, back + 2.6)
	_kit.cone(0.24, 0.21, 0.52, 9, Vector3(0.6, floor_y + 0.26, back + 1.7), DARK_WOOD)
	_kit.box(Vector3(0.30, 0.10, 0.18), Vector3(0.6, floor_y + 0.57, back + 1.7), IRON)
	_kit.box(Vector3(0.44, 0.13, 0.17), Vector3(0.6, floor_y + 0.72, back + 1.7), IRON.lightened(0.05))
	_kit.cone(0.075, 0.01, 0.24, 8, Vector3(0.26, floor_y + 0.73, back + 1.7), IRON.lightened(0.05), Basis(Vector3.BACK, PI / 2.0))
	_block(Vector3(0.7, 0.8, 0.45), 0.6, 0.4, back + 1.7)
	_table(-size.x * 0.5 + 0.5, back + 2.4, 0.8, 2.2, 0.85)
	for i in 6:
		_box(Vector3(0.025, 0.42 + 0.05 * (i % 3), 0.05), -size.x * 0.5 + 0.08, 1.65, back + 1.5 + i * 0.32, IRON)
	for i in 4:
		_kit.ring(0.40, 0.46, Vector3(-size.x * 0.5 + 0.14 + 0.07 * i, floor_y + 0.46, size.y * 0.5 - 0.9), WOOD.darkened(0.3), 16)
	_barrel(-0.6, back + 0.45)


func _home() -> void:
	var back := -size.y * 0.5
	var left := -size.x * 0.5
	_bed(left + 0.55, back + 1.05)
	if size.x > 8.0:
		_bed(left + 0.55, size.y * 0.5 - 1.15, Color("40566b"))
	if size.y > 6.0:
		_bed(left + 0.55, 0.0, Color("5b6b48"))
		_stairs(1.5, size.y * 0.5 - 0.5)
	_table(0.4, back + 1.15, 1.6, 0.8)
	_bench(0.4, back + 1.85, 1.4)
	_chair(-0.75, back + 1.0, -1.4)
	for i in 4:
		_kit.cone(0.10, 0.12, 0.025, 11, Vector3(-0.15 + 0.36 * i, floor_y + 0.80, back + 1.02 + 0.25 * (i % 2)), TIN)
	_shelves(size.x * 0.5 - 1.55, 1.5, "store")
	_kit.of(MeshKit.CLOTH).cone(0.95, 0.95, 0.018, 28, Vector3(size.x * 0.5 - 1.9, floor_y + 0.01, 0.25), Color("7a4038"))
	_kit.cone(0.70, 0.70, 0.022, 28, Vector3(size.x * 0.5 - 1.9, floor_y + 0.013, 0.25), Color("b9a67c"))
	_kit.cone(0.42, 0.42, 0.026, 28, Vector3(size.x * 0.5 - 1.9, floor_y + 0.016, 0.25), Color("44586a"))
	_kit.of(MeshKit.GUESS)
	_barrel(left + 1.45, back + 0.4, 0.75)
	_lamp(0.0, back + 1.5, 2.15, 6.0)


## Stairs along the front wall, climbing to the right.
func _stairs(x: float, z: float) -> void:
	for i in 9:
		var tall := (i + 1) * 0.29
		_box(Vector3(0.27, 0.05, 0.85), x + i * 0.25, tall, z, WOOD)
		_box(Vector3(0.04, 0.27, 0.85), x - 0.12 + i * 0.25, tall - 0.15, z, WOOD.darkened(0.2))
	_kit.box(Vector3(3.45, 0.22, 0.05), Vector3(x + 1.0, floor_y + 1.4, z - 0.44), DARK_WOOD, Basis(Vector3.BACK, 0.86))
	_block(Vector3(2.4, 2.4, 0.9), x + 1.0, 1.2, z)
