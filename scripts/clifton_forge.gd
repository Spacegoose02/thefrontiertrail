class_name CliftonForge
extends Builder
## The ironworks on the Jackson River in October 1849, before the railroad.
##
## From the record: the furnace of 1846 with its base 34 feet square, the forge
## in the gorge, the rock in the gorge, the turnpike, and the Williamson family's
## settlement upriver on the flat where the town and rail yard came later. The
## two sat about two miles apart, and are brought together here. The buildings'
## looks and the people are invented. Sources are listed in docs/history.md.

const SIGNPOST_Z := -92.0
const BRIDGE_Z := 26.0
const HOME_Z := 12.0

var _wheel := Node3D.new()
var _hammer := Node3D.new()
var _time := 0.0


func _init(into: World, home: Homestead = null) -> void:
	super(into)
	name = "CliftonForge"
	_rocks()
	_settlement()
	_furnace(-8.0, -19.0)
	_forge(-22.0, 16.5)
	_work()
	_people(home == null)
	if home != null:
		homeplace = Homeplace.new(self, home, HOME_Z, 1.0, 9.0, 18.0, -18.0)
		add_child(homeplace)
	signpost(land.by_road(SIGNPOST_Z, -5.0), 0.4, [
		["Covington, Ohio River", 1.0], ["Fincastle, Salem", -1.0],
	])
	world.spots.append(Spot.new(
		land.by_road(SIGNPOST_Z, -5.0), "Choose your road", world.used.emit.bind("forge_roads"), 5.0
	))


func _process(delta: float) -> void:
	_time += delta
	_wheel.rotation.x += delta * 0.8
	# The hammer is lifted slowly by the wheel's cams, then falls.
	var beat := fmod(_time * 0.7, 1.0)
	_hammer.rotation.x = -0.32 * (beat / 0.85 if beat < 0.85 else (1.0 - beat) / 0.15)


## Pale, broken sandstone standing out of the woods across the river: one tall fin
## that climbs the ridge, and a cliff in pieces along the slope on either side.
## tools/make_crags.py carved them to fit this land.
func _rocks() -> void:
	for which: String in ["fin", "north_cliff", "south_cliff"]:
		var rock := MeshInstance3D.new()
		rock.mesh = load("res://art/rocks/%s.res" % which)
		rock.material_override = MeshKit.painted()
		add_child(rock)
		if which == "fin":
			wall(rock.mesh.create_trimesh_shape(), Transform3D.IDENTITY)
	_make_room(-4.0, -74.0, 24.0, 88.0)
	_make_room(122.0, 0.0, 58.0, 74.0)
	_make_room(-86.0, -180.0, 72.0, 60.0)


## Trees crowd in close to a rock, but do not hide it from the road. These are the
## same places along the road and distances from the water as in tools/pack_crags.gd.
func _make_room(from_z: float, to_z: float, from_water: float, to_water: float) -> void:
	for i in 25:
		var aside := land.place.river_offset + place_half() + lerpf(from_water, to_water, i / 24.0)
		world.keep_clear(land.by_road(lerpf(from_z, to_z, i / 24.0), aside - 4.0), 5.5)


func place_half() -> float:
	return land.place.river_width * 0.5


func place_level() -> float:
	return land.place.river_level


func _settlement() -> void:
	house(62.0, -1.0, 8.0, Vector2(10.0, 7.0), {
		"wall": LOG, "logs": true, "storeys": 2, "chimneys": 2, "stack": STONE, "porch": true,
		"sign": "WILLIAMSON", "inside": "home",
	})
	house(40.0, -1.0, 9.0, Vector2(7.0, 5.5), {"wall": LOG, "logs": true, "stack": STONE})
	house(46.0, 1.0, 7.5, Vector2(7.0, 5.0), {"wall": BOARD, "stack": STONE})
	# Across the river, on the level ground under the ridge.
	var over := land.place.river_offset + place_half() + 8.5
	house(58.0, 1.0, over, Vector2(8.0, 5.5), {"wall": LOG, "logs": true, "stack": STONE})
	house(38.0, 1.0, over, Vector2(9.0, 5.5), {
		"wall": WHITE, "storeys": 2, "chimneys": 2, "stack": STONE,
	})
	house(10.0, 1.0, over, Vector2(6.5, 5.0), {"wall": BOARD, "stack": STONE})
	bridge(BRIDGE_Z)
	yard(24.0, -1.0, 8.0, 22.0, 7.0)
	for i in 2:
		house(-48.0 - i * 13.0, -1.0, 9.0, Vector2(5.5, 4.5), {"wall": LOG, "logs": true, "stack": STONE})


## What the furnace and the forge use up and turn out, and what stands about the houses.
func _work() -> void:
	set_things([
		# At the furnace: ore and charcoal go in, and pig iron comes out.
		["ore", 1.6, -15.4], ["barrow", 2.4, -12.2, 0.5], ["pigs", -0.6, -9.2, 0.06], ["pigs", 2.2, -8.9, PI / 2.0 + 0.1],
		["barrel", -12.7, -7.0], ["crate", -13.0, -8.3, 0.2], ["crate", -13.0, -9.4, -0.1], ["lumber", -39.0, -9.4, 0.1],
		["coals", -16.9, -11.0, 0.3], ["coals", -28.0, -9.8, -0.2], ["barrow", -23.4, -10.0, 2.6],
		# At the forge: bars drawn out under the hammer, and a stone to grind them on.
		["bars", -26.4, 10.4, 0.05], ["grindstone", -19.2, 10.8, 0.1], ["barrel", -17.6, 11.5], ["coals", -28.8, 11.6, 1.2],
		["pigs", -12.4, 12.2, 0.4], ["pigs", -13.0, 10.2, 0.1], ["crate", -30.4, 9.6, 0.3], ["wheels", -36.5, 9.6],
		# The Williamsons'.
		["washtub", 53.4, -10.7], ["kettle", 50.4, -10.4], ["woodpile", 69.6, -11.6, PI / 2.0], ["block", 70.0, -8.8],
		["hitch", 14.0, -7.0], ["trough", 9.6, -6.8, 0.05],
		# The other houses, and the cabins of the men who work here.
		["sawbuck", 34.0, -11.0, 0.3], ["barrel", 35.8, -9.4], ["woodpile", 45.4, -11.8, PI / 2.0], ["barrel", 51.0, 7.9],
		["block", 52.0, 9.4], ["woodpile", -53.6, -11.6, PI / 2.0], ["sawbuck", -55.2, -8.4, 0.15], ["bucket", -45.2, -8.6],
		["kettle", -42.4, -10.2], ["milestone", -87.6, -5.2], ["timbers", -76.0, -10.0, 0.08],
	])
	for i in 2:
		tie_up(13.3 + 1.5 * i, -8.7, 1 + i * 2, 0.14 - 0.2 * i)


## A stone stack with a casting shed in front, fed from a bridge at the top.
func _furnace(z: float, aside: float) -> void:
	var at := land.by_road(z, aside)
	var node := Node3D.new()
	node.position = at
	node.rotation.y = land.heading(z) + PI / 2.0
	add_child(node)
	world.keep_clear(at, 15.0)
	var kit := MeshKit.new()
	var base := 10.4
	var tall := 10.5
	var courses := 9
	kit.surface = MeshKit.RUBBLE
	for i in courses:
		var wide := lerpf(base, base * 0.68, float(i) / (courses - 1))
		var tone := STONE.lightened(0.05 * ((i * 2) % 3)).darkened(0.05)
		kit.box(Vector3(wide, tall / courses + 0.02, wide), Vector3(0, (i + 0.5) * tall / courses, 0), tone)
	kit.box(Vector3(base + 0.16, 3.0, base + 0.16), Vector3(0, -1.2, 0), STONE)
	var face := base * 0.5
	kit.of(MeshKit.SMOOTH).box(Vector3(3.2, 3.4, 0.3), Vector3(0, 1.7, face), Color(0.09, 0.07, 0.06))
	kit.of(MeshKit.ROCK).box(Vector3(4.2, 0.5, 0.5), Vector3(0, 3.6, face), STONE.lightened(0.12))
	kit.of(MeshKit.HEWN).box(Vector3(2.6, 0.3, 9.0), Vector3(0, tall - 0.1, -face - 3.0), BOARD)
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(0.25, tall + 3.0, 0.25), Vector3(s, tall * 0.5 - 1.5, -face - 6.5), BOARD)
	# Casting shed: a roof on posts, open to the road.
	for x: float in [-3.6, 3.6]:
		for out: float in [0.6, 4.0, 7.4]:
			kit.box(Vector3(0.28, 4.6, 0.28), Vector3(x, 1.7, face + out), BOARD)
	node.add_child(kit.node())
	var roof := MeshKit.new()
	_gable_roof(roof, Vector3(8.4, 0, 8.0), 1.7, BOARD, SHINGLE)
	var roof_node := roof.node()
	roof_node.position = Vector3(0, 4.0, face + 4.0)
	node.add_child(roof_node)
	_glow(node, Vector3(0, 0.9, face + 0.35), Vector3(1.5, 1.3, 0.2), 5.0)
	_smoke(node, Vector3(0, tall + 0.6, 0), 1.5)
	var shape := BoxShape3D.new()
	shape.size = Vector3(base, tall, base)
	wall(shape, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, tall * 0.5, 0)))


## A long open shed by the water, with a hearth, a trip hammer and a wheel.
func _forge(z: float, aside: float) -> void:
	var at := land.by_road(z, aside)
	var node := Node3D.new()
	node.position = at
	node.rotation.y = land.heading(z)
	add_child(node)
	world.keep_clear(at, 13.0)
	var kit := MeshKit.new()
	kit.of(MeshKit.RUBBLE).box(Vector3(8.0, 2.4, 14.0), Vector3(0, -1.05, 0), STONE)
	kit.of(MeshKit.HEWN)
	for x: float in [-3.8, 3.8]:
		for along: float in [-6.7, -2.3, 2.3, 6.7]:
			kit.box(Vector3(0.3, 3.6, 0.3), Vector3(x, 1.8, along), BOARD)
	kit.of(MeshKit.BOARDS).box(Vector3(0.2, 3.4, 14.0), Vector3(3.9, 1.8, 0), BOARD.darkened(0.15))
	kit.of(MeshKit.RUBBLE).box(Vector3(2.6, 1.0, 2.6), Vector3(1.9, 0.6, 4.2), STONE)
	kit.box(Vector3(1.8, 7.2, 1.8), Vector3(2.4, 4.4, 4.2), STONE.darkened(0.08))
	kit.of(MeshKit.GUESS).box(Vector3(0.8, 0.8, 0.8), Vector3(0.4, 0.5, -1.0), Color(0.20, 0.20, 0.21))
	for s: float in [-1.0, 1.0]:
		kit.box(Vector3(0.3, 1.9, 0.3), Vector3(0.4 + s * 0.5, 1.0, -4.0), BOARD.darkened(0.2))
	node.add_child(kit.node())
	var roof := MeshKit.new()
	_gable_roof(roof, Vector3(14.0, 0, 8.0), 2.3, BOARD, SHINGLE)
	var roof_node := roof.node()
	roof_node.position.y = 3.6
	roof_node.rotation.y = PI / 2.0
	node.add_child(roof_node)

	var helve := MeshKit.new()
	helve.box(Vector3(0.24, 0.24, 3.6), Vector3(0, 0, 1.3), BOARD)
	helve.box(Vector3(0.5, 0.8, 0.5), Vector3(0, -0.15, 3.0), Color(0.17, 0.17, 0.18))
	_hammer.position = Vector3(0.4, 1.45, -4.0)
	_hammer.add_child(helve.node())
	node.add_child(_hammer)

	var wheel := MeshKit.new()
	wheel.ring(2.0, 2.2, Vector3(-0.5, 0, 0), BOARD, 20)
	wheel.ring(2.0, 2.2, Vector3(0.5, 0, 0), BOARD, 20)
	for i in 14:
		var turned := Basis(Vector3.RIGHT, i * TAU / 14.0)
		wheel.box(Vector3(1.0, 0.06, 0.55), turned * Vector3(0, 0, 1.95), BOARD.lightened(0.1), turned)
	for i in 4:
		wheel.box(Vector3(0.16, 4.2, 0.16), Vector3.ZERO, BOARD.darkened(0.2), Basis(Vector3.RIGHT, i * PI / 4.0))
	wheel.cone(0.16, 0.16, 5.0, 8, Vector3(-1.6, 0, 0), BOARD, Basis(Vector3.BACK, PI / 2.0))
	_wheel.add_child(wheel.node())
	_wheel.position = Vector3(9.6, place_level() + 1.55 - at.y, -2.0)
	node.add_child(_wheel)

	_glow(node, Vector3(1.2, 1.25, 4.2), Vector3(1.3, 0.35, 1.3), 6.0)
	_smoke(node, Vector3(2.4, 8.2, 4.2), 0.8)
	for box: Array in [
		[Vector3(0.4, 3.0, 14.0), Vector3(3.9, 1.6, 0)], [Vector3(2.6, 2.4, 2.6), Vector3(2.1, 1.2, 4.2)],
		[Vector3(8.0, 2.4, 14.0), Vector3(0, -1.05, 0)],
	]:
		var shape := BoxShape3D.new()
		shape.size = box[0]
		wall(shape, node.transform * Transform3D(Basis.IDENTITY, box[1]))


func _glow(holder: Node3D, at: Vector3, size: Vector3, reach: float) -> void:
	var fire := StandardMaterial3D.new()
	fire.albedo_color = Color(1.0, 0.45, 0.12)
	fire.emission_enabled = true
	fire.emission = Color(1.0, 0.38, 0.08)
	fire.emission_energy_multiplier = 2.5
	var coals := MeshInstance3D.new()
	var shape := BoxMesh.new()
	shape.size = size
	coals.mesh = shape
	coals.material_override = fire
	coals.position = at
	holder.add_child(coals)
	var light := OmniLight3D.new()
	light.position = at + Vector3(0, 0.6, 0.5)
	light.light_color = Color(1.0, 0.55, 0.25)
	light.light_energy = 2.5
	light.omni_range = reach
	holder.add_child(light)


func _people(for_sale: bool) -> void:
	town = Town.new(self, "clifton_forge")
	town.spoken_to.connect(func(who: String) -> void: world.used.emit("talk:" + who))
	add_child(town)
	var flat := land.by_road(34.0, 12.0)
	world.keep_clear(flat, 13.0)
	if for_sale:
		world.spots.append(Spot.new(flat, "Look over the river flat", world.used.emit.bind("flat"), 6.0))
	# Room for a cabin of your own.
	world.keep_clear(land.by_road(HOME_Z, 12.0), 8.0)
	var path := land.by_road(14.0, land.place.river_offset + place_half() + 5.0)
	world.spots.append(Spot.new(path, "Look along the river path", world.used.emit.bind("path"), 5.0))
