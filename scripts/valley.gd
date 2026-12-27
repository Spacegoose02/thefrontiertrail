class_name Valley
extends Builder
## A generated valley past the New River with three pieces of land to look over.

## Where each site can lie along the road. The seed decides which goes where.
const PLOTS := [62.0, 0.0, -66.0]
## How far each kind of site lies from the road: bottom, bench, roadside.
const ASIDE := [19.0, -36.0, -17.0]
const SPAN := 8.0
## The way back east, behind you as you arrive.
const SIGNPOST_Z := 136.0

var sites: Array[HomeSite] = []
var plots := PLOTS.duplicate()


func _init(into: World, found: Array[HomeSite], home: Homestead = null) -> void:
	super(into)
	name = "Valley"
	sites = found
	var luck := RandomNumberGenerator.new()
	luck.seed = land.place.land_seed
	for i in range(plots.size() - 1, 0, -1):
		var j := luck.randi_range(0, i)
		var kept: float = plots[i]
		plots[i] = plots[j]
		plots[j] = kept
	for i in sites.size():
		if home == null:
			_site(i)
	var near: float = plots[2]
	house(near - 24.0, -1.0, 9.0, Vector2(8.0, 6.0), {"wall": LOG, "logs": true, "stack": STONE, "porch": true})
	_farmyard(near - 24.0)
	var farmer := person(near - 21.0, -6.0, {"coat": Color("5d4b38"), "hat": Color("c2a668"), "hat_style": "straw", "sleeves": true, "arms": "hip"})
	world.spots.append(Spot.new(farmer, "Talk to the farmer", world.used.emit.bind("farmer")))
	var post := land.by_road(SIGNPOST_Z, 5.6)
	signpost(post, -0.4, [["Salem", 1.0], ["Clifton Forge", -1.0]])
	world.spots.append(Spot.new(post, "Choose your road", world.used.emit.bind("valley_roads"), 4.4))
	if home != null:
		var i := 0
		while i < sites.size() - 1 and sites[i].title != home.site.title:
			i += 1
		var side := signf(ASIDE[i])
		homeplace = Homeplace.new(self, home, plots[i], side, absf(ASIDE[i]) - 2.5, 11.0, 29.5)
		add_child(homeplace)


## What the farmer works with, on either side of the house at [param z].
func _farmyard(z: float) -> void:
	set_things([
		["plow", z - 6.4, -8.2, 0.3], ["skeps", z - 7.0, -14.2, 0.05], ["kettle", z - 6.6, -11.2], ["woodpile", z + 5.6, -11.8, PI / 2.0],
		["block", z + 6.2, -8.8], ["washtub", z + 7.4, -14.6, 0.2], ["barrel", z - 4.7, -9.6],
	])
	if harvest():
		set_things([["pumpkins", z - 1.6, -6.4, 0.1], ["corn", z + 4.6, -7.4]])


func middle(i: int) -> Vector3:
	return land.by_road(plots[i], ASIDE[i])


## Stakes at the corners, and three things to look at.
func _site(i: int) -> void:
	var at := middle(i)
	world.keep_clear(at, SPAN + 6.0)
	var kit := MeshKit.new()
	for x: float in [-SPAN, SPAN]:
		for z: float in [-SPAN, SPAN]:
			var corner := land.on_ground(at.x + x, at.z + z)
			kit.box(Vector3(0.12, 3.2, 0.12), corner + Vector3.UP * 1.2, BOARD)
			kit.box(Vector3(0.95, 0.6, 0.04), corner + Vector3(0.5, 2.45, 0), Color(0.72, 0.20, 0.14))
	_for_sale(i)
	var soil := land.on_ground(at.x - 3.5, at.z + 3.5)
	kit.ball(Vector3(1.3, 0.34, 1.0), soil, Color(0.24, 0.16, 0.10), Basis.IDENTITY, 0.05)
	kit.box(Vector3(0.05, 1.1, 0.05), soil + Vector3(0.5, 0.6, 0), BOARD, Basis(Vector3.BACK, 0.2))
	world.mow(soil, Vector2(3.4, 3.0))
	var water := land.on_ground(at.x + 4.5, at.z - 4.0)
	for part in 6:
		var angle := part * TAU / 6.0
		kit.ball(
			Vector3(0.38, 0.27, 0.34), water + Vector3(cos(angle), 0.06, sin(angle)) * 0.85,
			STONE.darkened(0.06 * (part % 3)), Basis(Vector3.UP, angle), 0.05
		)
	kit.cone(0.75, 0.75, 0.06, 10, water + Vector3.UP * 0.08, Color(0.17, 0.27, 0.29))
	world.mow(water, Vector2(3.6, 3.6))
	var trunk := land.on_ground(at.x - 4.0, at.z - 5.0)
	kit.cone(0.3, 0.24, 3.4, 7, trunk + Vector3.UP * 0.25, LOG, Basis(Vector3.BACK, PI / 2.0))
	world.mow(trunk, Vector2(4.6, 2.4))
	add_child(kit.node())
	for spot: Array in [
		[soil, "Dig into the soil", "soil"], [water, "Taste the water", "water"],
		[trunk, "Look around for signs", "signs"], [at, sites[i].title, "claim"],
	]:
		world.spots.append(Spot.new(
			spot[0], spot[1], world.used.emit.bind("%s:%d" % [spot[2], i]), 2.7
		))


## A board at the edge of the road, so each piece can be seen from far off.
func _for_sale(i: int) -> void:
	var side := signf(ASIDE[i])
	var post := Node3D.new()
	post.position = land.by_road(plots[i], side * 6.5)
	post.rotation.y = -side * 0.75
	add_child(post)
	var kit := MeshKit.new()
	for x: float in [-1.0, 1.0]:
		kit.box(Vector3(0.12, 2.4, 0.12), Vector3(x, 0.9, -0.08), BOARD)
	post.add_child(kit.node())
	sign_board(post, "LAND FOR SALE", Vector3(0, 1.85, 0))
	world.mow(post.position, Vector2(3.0, 2.0))
