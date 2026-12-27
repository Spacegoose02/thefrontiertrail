class_name NewRiver
extends Builder
## The New River at Ingles's crossing in the fall of 1849.
##
## From the record: a covered toll bridge finished in 1843, about 600 feet long,
## and the old tavern on the far bank. The bridge is about half its real length
## here. The toll, the ford and the people are invented.

## The team waits here until you have chosen how to cross.
const WAIT_Z := 90.0
const GATE_Z := 52.0

var _bar := Node3D.new()
var _bar_shape := CollisionShape3D.new()


func _init(into: World) -> void:
	super(into)
	name = "NewRiver"
	_covered_bridge()
	_gate()
	house(72.0, -1.0, 7.0, Vector2(6.5, 5.0), {"wall": WHITE, "sign": "TOLL", "stack": STONE})
	var keeper := person(80.0, -4.4, {"coat": Color("39424e"), "hat": Color("2a221c"), "hair": Color("8a8580"), "beard": true, "arms": "hip"})
	world.spots.append(Spot.new(keeper, "Talk to the toll keeper", world.used.emit.bind("toll"), 4.0))
	house(-88.0, -1.0, 11.0, Vector2(13.0, 7.0), {
		"wall": LOG, "logs": true, "storeys": 2, "chimneys": 2, "stack": STONE, "porch": true,
		"sign": "INGLES  TAVERN",
	})
	house(-112.0, -1.0, 13.0, Vector2(8.0, 7.0), {"wall": BOARD, "barn": true, "stack": STONE, "sign": "SMITH"})
	person(-86.0, -8.0, {"woman": true, "coat": Color("6a4a3c"), "apron": WHITE, "hat": Color("d8d0bc")})
	yard(-108.0, 1.0, 9.0, 26.0, 9.0)
	_landing()
	# Open ground down to the ford on both banks.
	for z: float in [62.0, -62.0]:
		world.keep_clear(land.by_road(z, Land.FORD), 16.0)
		world.keep_clear(land.by_road(z * 1.2, Land.FORD * 0.5), 14.0)
	world.used.connect(_on_used)


func _on_used(what: String) -> void:
	if what == "open_gate":
		_bar.rotation.z = 1.25
		_bar_shape.disabled = true


## What the river, the tavern and the smith need every day.
func _landing() -> void:
	var bank := land.bridge_half()
	set_things([
		# By the bridge: boats drawn up, and boards to mend it with.
		["skiff", bank + 5.0, -12.5, 0.9], ["skiff", -bank - 5.5, -13.0, 2.2], ["lumber", 62.4, -9.4, 0.06],
		["barrel", 77.0, -8.4], ["crate", 78.0, -8.9, 0.3], ["woodpile", 66.6, -11.4, PI / 2.0], ["milestone", 98.0, 5.0],
		# The tavern.
		["hitch", -78.0, -7.4], ["trough", -73.4, -7.0, 0.04], ["woodpile", -97.4, -14.6, PI / 2.0], ["block", -97.8, -11.6],
		["jugs", -92.4, -9.6, 0.04], ["barrel", -95.4, -12.0], ["washtub", -79.6, -13.8, 0.2],
		# The smith.
		["wheels", -105.4, -11.6], ["grindstone", -117.8, -11.6, 0.2], ["coals", -118.0, -14.6, 0.3], ["plow", -118.6, -8.8, 0.3],
		["bars", -109.0, -10.2, 0.04], ["trough", -102.6, 8.0, 0.05],
	])
	for i in 2:
		tie_up(-78.7 + 1.5 * i, -9.1, i * 3, 0.12 - 0.2 * i)


## A long boarded tunnel on stone piers. Its length runs along local x.
func _covered_bridge() -> void:
	var node := Node3D.new()
	node.position = Vector3(land.road_x(0.0), land.place.river_level + Land.DECK, 0)
	node.rotation.y = land.heading(0.0) + PI / 2.0
	add_child(node)
	var long := land.bridge_half() * 2.0
	var wide := 5.6
	var tall := 4.3
	var weathered := Color(0.47, 0.36, 0.28)
	var kit := MeshKit.new()
	var planks := int(long / 0.9)
	for i in planks:
		var x := (i + 0.5) * long / planks - long * 0.5
		kit.box(Vector3(0.86, 0.14, wide), Vector3(x, -0.07, 0), BOARD.darkened(0.06 * (i * 7 % 4)))
	for side: float in [-1.0, 1.0]:
		var z := side * wide * 0.5
		kit.box(Vector3(long, 0.5, 0.3), Vector3(0, -0.35, z), BOARD.darkened(0.3))
		kit.box(Vector3(long, 0.25, 0.25), Vector3(0, tall, z), BOARD.darkened(0.2))
		# Boards stop short of the eaves, which lets light in along both sides.
		var boards := int(long / 1.5)
		for i in boards:
			var x := (i + 0.5) * long / boards - long * 0.5
			var tone := weathered.darkened(0.05 * (i * 5 % 4))
			kit.box(Vector3(1.48, 2.9, 0.08), Vector3(x, 1.3, z + side * 0.1), tone)
		var bays := int(long / 4.6)
		for i in bays + 1:
			var x := lerpf(-long * 0.5 + 0.2, long * 0.5 - 0.2, float(i) / bays)
			kit.box(Vector3(0.24, tall, 0.24), Vector3(x, tall * 0.5, z - side * 0.1), BOARD)
			if i < bays:
				var step := (long - 0.4) / bays
				var lean := atan2(tall, step) * (1.0 if i % 2 == 0 else -1.0)
				kit.box(
					Vector3(Vector2(tall, step).length(), 0.2, 0.12),
					Vector3(x + step * 0.5, tall * 0.5, z - side * 0.12), BOARD.lightened(0.05),
					Basis(Vector3.BACK, lean)
				)
		var wall := BoxShape3D.new()
		wall.size = Vector3(long, tall, 0.4)
		wall(wall, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, tall * 0.5, z)))
	_gable_roof(kit, Vector3(long, tall + 0.1, wide + 0.2), 1.9, weathered, SHINGLE)
	# Stone piers, and an abutment at each end.
	for i in 5:
		var x := lerpf(-long * 0.5 + 2.5, long * 0.5 - 2.5, i / 4.0)
		kit.box(Vector3(3.4 if i % 4 else 5.0, 6.4, wide + 1.2), Vector3(x, -3.8, 0), STONE.darkened(0.04 * (i % 2)))
	node.add_child(kit.node())
	var portal := Node3D.new()
	portal.position = Vector3(-long * 0.5, 0, 0)
	portal.rotation.y = -PI / 2.0
	node.add_child(portal)
	sign_board(portal, "INGLES  BRIDGE", Vector3(0, tall + 0.65, 0.25))
	var deck := BoxShape3D.new()
	deck.size = Vector3(long, 0.6, wide)
	wall(deck, node.transform * Transform3D(Basis.IDENTITY, Vector3(0, -0.3, 0)))


## A bar across the road that lifts once the toll is paid.
func _gate() -> void:
	var at := land.by_road(GATE_Z, -2.9)
	_bar.position = at + Vector3.UP * 1.1
	add_child(_bar)
	var bar := MeshKit.new()
	for i in 6:
		var tone := WHITE if i % 2 == 0 else Color(0.55, 0.22, 0.17)
		bar.box(Vector3(1.0, 0.16, 0.12), Vector3(0.5 + i, 0, 0), tone)
	_bar.add_child(bar.node())
	var posts := MeshKit.new()
	for x: float in [0.0, 5.9]:
		posts.box(Vector3(0.26, 1.7, 0.26), at + Vector3(x, 0.5, 0.15), BOARD)
	add_child(posts.node())
	var shape := BoxShape3D.new()
	shape.size = Vector3(7.5, 3.0, 0.3)
	_bar_shape.shape = shape
	_bar_shape.position = at + Vector3(2.9, 1.0, 0)
	_solid.add_child(_bar_shape)
