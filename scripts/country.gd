class_name Country
extends Builder
## What stands along a generated stretch of road: farms and fields, a church, a
## camp of movers, deer at the edge of the woods. [Route] shapes the land itself.

const SPACING := 84.0
## Where people from [Happenings] wait, counted from the middle.
const MEETING_Z := 54.0
## What can turn up in each sort of country, and how often.
const SIGHTS := {
	"farms": {"farm": 4, "crop": 4, "orchard": 2, "church": 2, "cattle": 3, "movers": 1, "school": 1, "spring": 1},
	"creek": {"farm": 2, "crop": 2, "mill": 3, "cattle": 2, "movers": 2, "deer": 2, "spring": 1, "ruin": 1, "outcrop": 1},
	"woods": {"cabin": 3, "deer": 3, "spring": 2, "ruin": 2, "outcrop": 2, "movers": 2, "coaling": 2},
	"river": {"farm": 3, "crop": 3, "movers": 2, "deer": 2, "church": 1, "orchard": 1, "cattle": 2, "ruin": 1, "spring": 1},
	"hills": {"cabin": 3, "outcrop": 3, "deer": 3, "farm": 1, "spring": 2, "cattle": 1, "ruin": 2, "movers": 1},
}
## How often there is something on the other side of the road as well.
const BOTH_SIDES := {"farms": 0.8, "creek": 0.55, "woods": 0.4, "river": 0.0, "hills": 0.45}
## Only one of each of these on a day's road.
const SINGLE: Array[String] = ["church", "mill", "school", "coaling"]
const COATS: Array[Color] = [Color("5d4b38"), Color("3f4a52"), Color("6a4a42"), Color("4c5547"), Color("6b6253")]

## Those who still run from you.
var deer: Array[Animal] = []

## What was built, and where: [what, the middle of it].
var sights: Array[Array] = []

var _luck := RandomNumberGenerator.new()
## Turns a place counted from the first town into one counted from where you start.
var _way := 1.0
var _z := 0.0
var _side := 1.0
var _talked := 0


func _init(into: World) -> void:
	super(into)
	name = "Country"
	var place := land.place
	_way = -1.0 if place.turned else 1.0
	_luck.seed = place.land_seed + 5
	var last := {-1.0: "", 1.0: ""}
	var used := {}
	var stops := int((place.long - 90.0) / SPACING)
	for i in range(-stops, stops + 1):
		var first := 1.0 if _luck.randf() < 0.5 else -1.0
		var both: bool = _luck.randf() < BOTH_SIDES[place.kind]
		for side: float in [first, -first]:
			_side = side
			_z = i * SPACING + _luck.randf_range(-8.0, 8.0)
			var what := _pick(place.kind, last[side], used)
			# The luck is drawn first, so that the rest of the road never shifts.
			var own := _luck.randi()
			if side != first and not both and place.river_offset == 0.0:
				continue
			if side * _way * place.river_offset > 0.0:
				continue  # Nothing is built in the river.
			if place.river_crosses and absf(_z * _way - place.river_at) < 62.0 and what != "mill":
				continue
			if not world.meetings.is_empty() and absf(_z * _way - world.meetings[0].x) < 52.0:
				continue
			last[side] = what
			used[what] = true
			var kept := _luck.state
			_luck.seed = own
			_build_sight(what)
			sights.append([what, _at(0.0, 14.0)])
			_luck.state = kept
	_mileposts()


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	if camera == null:
		return
	for one in deer:
		if one.global_position.distance_to(camera.global_position) < 120.0 or one.mood == Animal.Mood.RUNNING:
			one.live(delta, camera.global_position, 0.75, 0.0)


func _pick(kind: String, last: String, used: Dictionary) -> String:
	var among: Array[String] = []
	for what: String in SIGHTS[kind]:
		if what == last or (used.has(what) and what in SINGLE):
			continue
		for i in int(SIGHTS[kind][what]):
			among.append(what)
	return among[_luck.randi() % among.size()]


func _build_sight(what: String) -> void:
	match what:
		"farm":
			_farm()
		"cabin":
			_cabin()
		"crop":
			_crop(0.0, 9.0, 40.0, 24.0)
			_fence_in(0.0, 6.6, 45.0, 29.0)
		"orchard":
			_orchard()
		"church":
			_church()
		"school":
			_school()
		"mill":
			_mill()
		"cattle":
			_cattle()
		"movers":
			_movers()
		"deer":
			_deer()
		"spring":
			_spring()
		"ruin":
			_ruin()
		"outcrop":
			_outcrop()
		"coaling":
			_coaling()


## A spot [param along] the road from the middle of this sight, and
## [param aside] from the road on its own side.
func _at(along: float, aside: float) -> Vector3:
	return land.by_road((_z + along) * _way, _side * _way * aside)


func _turn(along := 0.0) -> float:
	return land.heading((_z + along) * _way)


## A house on this side of the road, [param along] from the middle of the sight.
func _house(along: float, setback: float, size: Vector2, look: Dictionary) -> void:
	house((_z + along) * _way, _side * _way, setback, size, look)


## Smoke over a chimney, so that a house can be seen to be lived in from far off.
func _chimney_smoke(along: float, back: float, high: float) -> void:
	_smoke(self, _at(along, back) + Vector3.UP * high, 0.6)


## Things from art/goods, each with its place in this sight and how far it is turned.
func _set_about(things: Array) -> void:
	for one: Array in things:
		set_out(one[0], (_z + float(one[1])) * _way, _side * _way * float(one[2]), one[3] if one.size() > 3 else 0.0)


## No two farms have the same things standing about.
func _some_of(things: Array, count: int) -> void:
	var left := things.duplicate()
	for i in count:
		_set_about([left.pop_at(_luck.randi() % left.size())])


func _dwelling() -> Dictionary:
	match _luck.randi() % 5:
		0:
			return {"wall": WHITE, "storeys": 2, "chimneys": 2, "porch": true}
		1:
			return {"wall": BRICK, "storeys": 2, "chimneys": 2}
		2:
			return {"wall": BOARD, "porch": true}
	return {"wall": LOG, "logs": true, "stack": STONE, "porch": _luck.randf() < 0.6}


func _farm() -> void:
	var look := _dwelling()
	var size := Vector2(_luck.randf_range(8.0, 11.0), _luck.randf_range(6.0, 7.5))
	_house(0.0, 13.0, size, look)
	_chimney_smoke(0.0, 13.0 + size.y * 0.5, 11.5 if look.get("storeys", 1) == 2 else 7.5)
	var red := _luck.randf() < 0.5
	_house(21.0, 17.0, Vector2(10.0, 8.0), {"wall": Color(0.47, 0.27, 0.20) if red else BOARD.darkened(0.2), "barn": true, "chimneys": 0, "rise": 3.6})
	yard((_z + 21.0) * _way, _side * _way, 27.5, 41.0, 8.0)
	for i in 2:
		_beast(18.0 + i * 6.0, 32.0 + i * 3.5, _luck.randf() < 0.4)
	_crop(-29.0, 9.0, 30.0, 20.0)
	_fence_in(-29.0, 6.6, 35.0, 25.0)
	_somebody(-9.0, 7.5)
	_set_about([["woodpile", 7.8, 16.4, PI / 2.0], ["trough", 24.4, 15.2, 0.05]])
	var things := [
		["skeps", -8.6, 18.2, 0.05], ["plow", 13.2, 14.6, 0.4], ["washtub", -8.4, 14.4, 0.1], ["kettle", 9.4, 21.0], ["block", 8.4, 13.4],
		["wheels", 17.6, 15.8], ["grindstone", 12.6, 18.6, 0.2], ["barrel", -6.3, 13.6], ["jugs", 10.8, 11.6, 0.1],
	]
	if harvest():
		_set_about([["pumpkins", -7.0, 11.0, 0.1], ["corn", 27.4, 15.4]])
	_some_of(things, 5)


func _cabin() -> void:
	_house(0.0, 11.0, Vector2(6.5, 5.0), {"wall": LOG, "logs": true, "stack": STONE, "porch": _luck.randf() < 0.5})
	_chimney_smoke(0.0, 13.5, 6.8)
	var kit := MeshKit.new()
	# Stumps where the logs came from.
	for i in 9:
		var at := _at(_luck.randf_range(-20.0, 20.0), _luck.randf_range(20.0, 34.0))
		kit.of(MeshKit.BARK).cone(0.30, 0.24, 0.7, 10, at + Vector3.UP * 0.2, LOG.darkened(0.2))
	add_child(kit.node())
	world.keep_clear(_at(0.0, 22.0), 17.0)
	_crop(-17.0, 11.0, 14.0, 12.0)
	_somebody(-5.5, 7.0)
	_set_about([["woodpile", 5.4, 13.6, PI / 2.0], ["block", 6.2, 10.6]])
	_some_of([["sawbuck", 9.0, 12.0, 0.3], ["kettle", -5.6, 12.4], ["bucket", 3.9, 10.4], ["washtub", 9.4, 15.6, 0.1], ["coals", -4.6, 15.0, 0.4]], 3)


func _church() -> void:
	var size := Vector2(8.0, 12.0)
	_house(0.0, 14.0, size, {"wall": WHITE, "chimneys": 0, "rise": 4.2})
	# A little belfry over the door.
	var holder := Node3D.new()
	holder.position = _at(0.0, 16.0)
	holder.position.y = maxf(_at(0.0, 14.0 + size.y * 0.5).y, _at(0.0, 12.4).y)
	holder.rotation.y = _turn() - _side * _way * PI / 2.0
	add_child(holder)
	var kit := MeshKit.new()
	kit.of(MeshKit.SIDING).box(Vector3(1.9, 5.4, 1.9), Vector3(0, 6.2, 0), WHITE)
	kit.of(MeshKit.SMOOTH).box(Vector3(1.0, 1.1, 1.96), Vector3(0, 7.7, 0), GREEN)
	kit.box(Vector3(1.96, 1.1, 1.0), Vector3(0, 7.7, 0), GREEN)
	kit.of(MeshKit.BOARDS).cone(1.65, 0.03, 3.6, 4, Vector3(0, 10.7, 0), SHINGLE, Basis(Vector3.UP, PI / 4.0))
	holder.add_child(kit.node(MeshKit.weathered()))
	var stones := MeshKit.new()
	for i in 13:
		var at := _at(-14.0 - 2.4 * (i % 4), 14.0 + 3.2 * (i / 4))
		stones.of(MeshKit.ROCK).box(Vector3(0.09, _luck.randf_range(0.6, 1.0), 0.5), at + Vector3.UP * 0.25, STONE.lightened(_luck.randf() * 0.15), Basis(Vector3.UP, _turn()) * Basis(Vector3.BACK, _luck.randf_range(-0.12, 0.12)))
		world.mow(at, Vector2(1.0, 1.8), _turn(), 0.6)
	add_child(stones.node())
	world.keep_clear(_at(-18.0, 19.0), 9.0)
	_set_about([["hitch", 8.6, 11.4]])
	tie_up((_z + 8.0) * _way, _side * _way * 13.1, _luck.randi() % 6, 0.1)


func _school() -> void:
	_house(0.0, 12.0, Vector2(7.0, 6.0), {"wall": BOARD.lightened(0.05), "stack": STONE})
	_chimney_smoke(0.0, 15.0, 7.0)
	for i in 3:
		var child := {"coat": COATS[(i + _luck.randi()) % COATS.size()], "sleeves": true, "tall": 0.66 + 0.05 * i, "head": 1.24, "woman": i == 1, "hair": Color("6b4526").lightened(0.12 * i), "turn": _luck.randf_range(-1.4, 1.4)}
		person((_z - 6.0 + i * 2.6) * _way, _side * _way * (8.0 + i % 2), child)
	_set_about([["woodpile", 5.4, 14.6, PI / 2.0], ["bucket", 2.8, 11.2], ["block", 6.4, 11.4]])


## A mill on the bank, with its wheel in the creek.
func _mill() -> void:
	if not land.place.river_crosses:
		return
	# It stands wherever the creek is, not where the luck put it.
	_z = land.place.river_at * _way
	_z = land.river_z(_at(0.0, 21.0).x) * _way + land.place.river_width * 0.5 + 6.2
	_house(0.0, 17.0, Vector2(11.0, 8.0), {"wall": BOARD.darkened(0.08), "storeys": 2, "stack": STONE, "sign": "MILL"})
	var wheel := MeshKit.new()
	var wet := Color(0.27, 0.22, 0.17)
	for i in 16:
		var turned := Basis(Vector3.RIGHT, i * TAU / 16.0)
		wheel.of(MeshKit.WOOD).box(Vector3(1.3, 0.09, 0.62), turned * Vector3(0, 2.15, 0), wet, turned * Basis(Vector3.RIGHT, PI / 2.0 - 0.35))
		for side: float in [-0.6, 0.6]:
			wheel.box(Vector3(0.09, 0.16, 0.88), turned * Vector3(side, 2.2, 0), wet.lightened(0.05), turned)
			if i % 2 == 0:
				wheel.box(Vector3(0.09, 2.2, 0.11), turned * Vector3(side, 1.1, 0), wet, turned)
	wheel.cone(0.16, 0.16, 3.4, 10, Vector3.ZERO, wet.darkened(0.2), Basis(Vector3.BACK, PI / 2.0))
	var holder := wheel.node(MeshKit.weathered())
	var at := _at(-7.6, 22.0)
	at.y = land.place.river_level + 2.0
	holder.position = at
	holder.rotation.y = _turn() + PI / 2.0
	add_child(holder)
	_somebody(4.0, 9.0)
	_set_about([
		["sacks", 3.4, 15.8, 0.1], ["barrel", 4.9, 15.9], ["barrel", -3.0, 15.8], ["barrow", 7.0, 12.6, 0.7], ["lumber", 9.6, 18.0, PI / 2.0],
		["timbers", 13.2, 18.4, PI / 2.0 + 0.1],
	])


func _cattle() -> void:
	_fence_in(0.0, 6.6, 48.0, 36.0)
	world.keep_clear(_at(0.0, 25.0), 22.0)
	for i in _luck.randi_range(5, 8):
		_beast(_luck.randf_range(-19.0, 19.0), _luck.randf_range(12.0, 38.0), false)


func _beast(along: float, aside: float, horse: bool) -> void:
	var one := Wagon.beast(horse, _luck.randi() % 9)
	one.position = _at(along, aside)
	one.rotation.y = _luck.randf() * TAU
	one.scale = Vector3.ONE * _luck.randf_range(0.86, 1.0)
	add_child(one)
	world.keep_clear(one.position, 2.5)


## Another family on the move, stopped for the day.
func _movers() -> void:
	var at := _at(-2.0, 13.0)
	world.keep_clear(_at(0.0, 13.0), 10.0)
	var body := Wagon.stranded(land, false)
	body.transform = Transform3D(Basis(Vector3.UP, _turn() + 0.5), at)
	add_child(body)
	world.mow(at, Vector2(3.0, 5.0), _turn() + 0.5)
	var fire := _at(4.0, 11.5)
	add_child(campfire(fire))
	world.mow(fire, Vector2(5.0, 5.0), 0.0, 0.7)
	for i in 2:
		_beast(-8.0 - i * 2.5, 17.0 + i * 2.0, false)
	person((_z + 6.0) * _way, _side * _way * 13.5, {"woman": true, "coat": COATS[_luck.randi() % COATS.size()], "apron": WHITE, "hat": Color("c9bfa4"), "hair": Color("6b4526")})
	_somebody(3.0, 8.5)
	_set_about([
		["crate", 7.6, 10.4, 0.3], ["bucket", 5.6, 10.0], ["barrel", 2.0, 15.6], ["sacks", 3.6, 16.0, 0.2], ["jugs", 8.4, 15.4, 0.4],
	])


func _orchard() -> void:
	var kind := 1 if _luck.randf() < 0.5 else 2
	for row in 4:
		for i in 6:
			var at := _at(-20.0 + i * 8.0, 13.0 + row * 7.5)
			world.planted.append([kind, at.x, at.z, _luck.randf_range(0.30, 0.38)])
	world.keep_clear(_at(-10.0, 24.0), 18.0)
	world.keep_clear(_at(10.0, 24.0), 18.0)
	_fence_in(0.0, 6.6, 50.0, 34.0)


## Deer feeding where the trees begin. They will not wait for you.
func _deer() -> void:
	for i in _luck.randi_range(3, 5):
		var at := _at(_luck.randf_range(-12.0, 12.0), _luck.randf_range(24.0, 38.0))
		var one := Animal.new("deer", land, _luck.randi())
		one.position = at
		deer.append(one)
		add_child(one)


## Cold water beside the road, to drink and to rest an animal at.
func _spring() -> void:
	var at := _at(0.0, 7.0)
	var kit := MeshKit.new()
	for i in 9:
		var turn := i * TAU / 9.0
		kit.of(MeshKit.ROCK).ball(Vector3(0.42, 0.30, 0.36) * _luck.randf_range(0.8, 1.2), at + Vector3(cos(turn), 0.06, sin(turn)) * 1.05, STONE.darkened(0.06 * (i % 3)), Basis(Vector3.UP, turn), 0.05)
	kit.of(MeshKit.SMOOTH, 0.9).cone(0.95, 0.95, 0.06, 18, at + Vector3.UP * 0.12, Color(0.10, 0.15, 0.15))
	add_child(kit.node())
	world.mow(at, Vector2(3.4, 3.4))
	world.keep_clear(at, 5.0)
	world.spots.append(Spot.new(at, "Drink, and water your animals", world.used.emit.bind("roadside_spring"), 4.2))
	# Others have spent the night here.
	_set_about([["camp", 6.4, 11.0, 0.3], ["bucket", 1.7, 7.4]])


## A chimney standing by itself, where a house was.
func _ruin() -> void:
	var at := _at(0.0, 15.0)
	var turned := Basis(Vector3.UP, _turn())
	var kit := MeshKit.new()
	kit.of(MeshKit.RUBBLE).box(Vector3(1.6, 2.6, 1.1), at + Vector3.UP * 1.0, STONE.darkened(0.12), turned)
	kit.box(Vector3(0.9, 3.4, 0.8), at + Vector3.UP * 3.6, STONE.darkened(0.16), turned)
	for i in 16:
		var stone := at + turned * Vector3(-3.0 if i < 8 else 3.0, 0, -1.0 + 0.75 * (i % 8))
		kit.of(MeshKit.ROCK).ball(Vector3(0.36, 0.24, 0.36), land.on_ground(stone.x, stone.z) + Vector3.UP * 0.05, STONE.darkened(_luck.randf() * 0.2), Basis(Vector3.UP, i), 0.06)
	for i in 3:
		kit.of(MeshKit.WOOD).box(Vector3(0.24, 0.24, 4.4 - i), at + turned * Vector3(-1.5 + i * 1.3, 0.25, 2.6), Color(0.09, 0.08, 0.075), turned * Basis(Vector3.UP, 0.5 * i))
	add_child(kit.node(MeshKit.weathered()))
	var shape := BoxShape3D.new()
	shape.size = Vector3(1.6, 5.0, 1.1)
	wall(shape, Transform3D(turned, at + Vector3.UP * 2.0))
	world.keep_clear(at, 9.0)
	world.spots.append(Spot.new(at, "Look at the old chimney", world.used.emit.bind("ruin"), 5.0))


func _outcrop() -> void:
	var kit := MeshKit.new()
	var shape := SphereShape3D.new()
	shape.radius = 1.0
	for i in 11:
		var at := _at(_luck.randf_range(-11.0, 11.0), _luck.randf_range(12.0, 24.0))
		var size := _luck.randf_range(1.0, 3.1)
		var turned := Basis(Vector3.UP, _luck.randf() * TAU) * Basis(Vector3.RIGHT, _luck.randf_range(-0.3, 0.3))
		kit.of(MeshKit.ROCK).ball(Vector3(size, size * 0.72, size * 0.8), at, MeshKit.snowy(Color(0.40, 0.385, 0.35).darkened(_luck.randf() * 0.2)), turned, 0.24)
		wall(shape, Transform3D(turned.scaled(Vector3.ONE * size * 0.8), at))
	add_child(kit.node())
	world.keep_clear(_at(0.0, 18.0), 11.0)


## A mound of wood burning slowly under earth, to make charcoal for the forges.
func _coaling() -> void:
	var at := _at(0.0, 16.0)
	var kit := MeshKit.new()
	kit.of(MeshKit.EARTH).cone(4.2, 1.2, 2.5, 26, at + Vector3.UP * 1.0, Color(0.13, 0.105, 0.085))
	kit.ball(Vector3(1.25, 0.5, 1.25), at + Vector3.UP * 2.2, Color(0.11, 0.09, 0.075), Basis.IDENTITY, 0.05)
	add_child(kit.node())
	var shape := CylinderShape3D.new()
	shape.radius = 3.6
	shape.height = 3.0
	wall(shape, Transform3D(Basis.IDENTITY, at + Vector3.UP))
	_smoke(self, at + Vector3.UP * 2.6, 1.3)
	world.mow(at, Vector2(13.0, 13.0))
	world.keep_clear(at, 12.0)
	_somebody(-5.0, 9.0)
	_set_about([
		["woodpile", 8.0, 14.0, 0.2], ["woodpile", 8.6, 16.4, 0.1], ["coals", 4.4, 10.6, 0.3], ["coals", 6.6, 11.2, 1.0], ["barrow", 2.0, 9.4, 0.5],
	])


## What grows here now: corn, then shocks, then stubble, and corn again in spring.
func _crop(along: float, near: float, wide: float, deep: float) -> void:
	world.keep_clear(_at(along, near + deep * 0.5), maxf(wide, deep) * 0.5 + 3.0)
	world.mow(_at(along, near + deep * 0.5), Vector2(deep, wide), _turn(along))
	var at_day := Almanac.day_of_year(land.place.day)
	var kit := MeshKit.new()
	var soil := Homeplace.SOIL.lightened(0.10)
	var straw := Color(0.66, 0.54, 0.30)
	var rows := int(deep / 1.5)
	# The rows follow the lie of the ground, in short pieces.
	var parts := int(wide / 3.0)
	for row in rows:
		var aside := near + (row + 0.5) * deep / rows
		for part in parts:
			var from := _at(along - wide * 0.5 + part * 3.0, aside)
			var to := _at(along - wide * 0.5 + (part + 1) * 3.0, aside)
			var facing := Basis.looking_at(to - from, Vector3.UP)
			kit.of(MeshKit.EARTH).box(Vector3(1.15, 0.22, from.distance_to(to) + 0.1), (from + to) * 0.5 - Vector3.UP * 0.03, MeshKit.snowy(soil.darkened(0.05 * ((row + part) % 3))), facing)
	var stands: Array[Transform3D] = []
	if at_day < 61:
		for i in int(wide * deep / 46.0):
			var at := _at(along + _luck.randf_range(-0.46, 0.46) * wide, near + _luck.randf_range(0.06, 0.94) * deep)
			kit.of(MeshKit.STRAW).cone(0.72, 0.14, 1.9, 11, at + Vector3.UP * 0.92, MeshKit.snowy(straw.darkened(_luck.randf() * 0.12)))
			kit.cone(0.15, 0.40, 0.45, 11, at + Vector3.UP * 2.0, MeshKit.snowy(straw.lightened(0.06)))
	elif at_day >= 225:
		var high := lerpf(0.25, 1.0, smoothstep(225.0, 300.0, at_day))
		for row in rows:
			for i in int(wide / 1.1):
				var at := _at(along - wide * 0.5 + (i + _luck.randf()) * 1.1, near + (row + 0.5) * deep / rows)
				stands.append(Transform3D(Basis(Vector3.UP, _luck.randf() * TAU).scaled(Vector3.ONE * high * _luck.randf_range(0.85, 1.1)), at + Vector3.UP * 0.08))
	add_child(kit.node(MeshKit.weathered()))
	if stands.is_empty():
		return
	var group := MultiMesh.new()
	group.transform_format = MultiMesh.TRANSFORM_3D
	group.mesh = Crops.corn(at_day >= 340)
	group.instance_count = stands.size()
	for i in stands.size():
		group.set_instance_transform(i, stands[i])
	var node := MultiMeshInstance3D.new()
	node.multimesh = group
	node.visibility_range_end = 260.0
	add_child(node)


## A zigzag rail fence around a field, with a gap at the road.
func _fence_in(along: float, near: float, wide: float, deep: float) -> void:
	var corners: Array[Vector2] = [
		Vector2(along - wide * 0.5, near), Vector2(along + wide * 0.5, near), Vector2(along + wide * 0.5, near + deep),
		Vector2(along - wide * 0.5, near + deep), Vector2(along - wide * 0.5, near),
	]
	var panels: Array[PackedVector3Array] = []
	for side in 4:
		var long := corners[side].distance_to(corners[side + 1])
		var count := maxi(roundi(long / 2.7), 1)
		var out := (corners[side + 1] - corners[side]).normalized().orthogonal() * 0.45
		var ends: Array[Vector3] = []
		for i in count + 1:
			var at := corners[side].lerp(corners[side + 1], float(i) / count) + (out if i % 2 == 1 else -out)
			ends.append(_at(at.x, at.y))
		for i in count:
			if side == 0 and i in [count / 2, count / 2 + 1]:
				continue
			panels.append(PackedVector3Array([ends[i], ends[i + 1]]))
	world.stack_rails(panels)


## Someone near the road to talk to.
func _somebody(along: float, aside: float) -> void:
	var woman := _luck.randf() < 0.35
	var look := {"coat": COATS[_luck.randi() % COATS.size()], "hair": [Color("3a2a1c"), Color("6b4526"), Color("8a857c")][_luck.randi() % 3], "arms": ["", "hip"][_luck.randi() % 2]}
	if woman:
		look.merge({"woman": true, "apron": WHITE, "hat": Color("c9bfa4")})
	else:
		look.merge({"hat": Color("c2a668"), "hat_style": "straw", "sleeves": true, "beard": _luck.randf() < 0.5})
	if look["arms"] == "":
		look.erase("arms")
	var at := person((_z + along) * _way, _side * _way * aside, look)
	world.keep_clear(at, 3.0)
	world.spots.append(Spot.new(at, "Pass the time of day", world.used.emit.bind("wayside:%d" % (_talked + land.place.land_seed % 100)), 3.6))
	_talked += 1


## Boards at each end that say how far it is.
func _mileposts() -> void:
	var ride := land.place.ride
	var left := Route.miles_left(ride)
	var all := Route.miles(ride["from"], ride["to"])
	signpost(land.by_road(land.place.start_z - 15.0, 5.6), -0.4, [
		["%s  %d" % [Route.SHORT[ride["to"]], left], -1.0], ["%s  %d" % [Route.SHORT[ride["from"]], maxi(all - left, 0)], 1.0],
	])
