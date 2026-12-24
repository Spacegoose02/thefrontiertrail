class_name Salem
extends Builder
## Salem in October 1849, compressed into one street.
##
## From the record: Williams's brick store of 1845, the 1841 courthouse, the
## taverns, stables and smiths that served the Great Road, and the academy that
## moved here in 1847. The layout, the looks of most buildings and the people
## are invented. Sources are listed in docs/history.md.

const SIGNPOST_Z := -78.0


func _init(into: World) -> void:
	super(into)
	name = "Salem"
	_right_side()
	_left_side()
	_townspeople()
	signpost(land.by_road(SIGNPOST_Z, 6.8), -0.4, [
		["Christiansburg, New River", -1.0], ["Fincastle, Clifton Forge", 1.0],
	])


func _right_side() -> void:
	house(56.0, 1.0, 9.0, Vector2(9.0, 7.0), {"wall": WHITE, "storeys": 2, "chimneys": 2})
	house(38.0, 1.0, 8.5, Vector2(12.0, 9.0), {
		"wall": BRICK, "storeys": 2, "porch": true, "chimneys": 2, "sign": "WILLIAMS  STORE",
	})
	house(17.0, 1.0, 9.0, Vector2(7.0, 6.0), {"wall": BOARD, "sign": "PHYSICIAN", "shutters": Color("5b3a2c")})
	house(-3.0, 1.0, 12.0, Vector2(13.0, 11.0), {
		"wall": BRICK, "storeys": 2, "chimneys": 0, "columns": true,
	})
	house(-27.0, 1.0, 9.0, Vector2(8.0, 6.5), {"wall": LOG, "logs": true, "stack": STONE})
	house(-49.0, 1.0, 10.0, Vector2(9.0, 7.0), {"wall": Color(0.66, 0.60, 0.48), "chimneys": 2})


func _left_side() -> void:
	house(60.0, -1.0, 9.5, Vector2(7.5, 6.0), {"wall": LOG, "logs": true, "stack": STONE})
	house(40.0, -1.0, 9.0, Vector2(15.0, 8.0), {
		"wall": WHITE, "storeys": 2, "porch": true, "chimneys": 2, "sign": "TAVERN",
		"shutters": Color("6b2f25"),
	})
	house(18.0, -1.0, 10.0, Vector2(9.0, 7.0), {"wall": BRICK, "storeys": 2, "chimneys": 2})
	house(-4.0, -1.0, 9.0, Vector2(8.0, 7.0), {
		"wall": BOARD.darkened(0.15), "barn": true, "sign": "BLACKSMITH", "stack": STONE,
	})
	house(-28.0, -1.0, 10.0, Vector2(13.0, 11.0), {
		"wall": Color(0.47, 0.27, 0.20), "barn": true, "chimneys": 0, "storeys": 2, "rise": 4.4,
		"sign": "LIVERY  STABLE",
	})
	yard(-46.0, -1.0, 9.0, 24.0, 8.0)
	for i in 3:
		var beast: Node3D = Wagon.beast(i != 1, i)
		beast.position = land.by_road(-50.0 + i * 4.0, -14.0 - i * 2.5)
		beast.rotation.y = 0.7 + i * 1.7
		add_child(beast)
	house(-68.0, -1.0, 11.0, Vector2(8.0, 6.0), {"wall": BOARD})


func _townspeople() -> void:
	var keeper := person(38.0, 7.2, {"coat": Color("3a3f4a"), "apron": WHITE})
	world.spots.append(Spot.new(keeper, "Trade at the store", world.used.emit.bind("store")))
	var doctor := person(17.0, 7.4, {"coat": Color("1f2226"), "hat": Color("1b1a1a"), "hair": Color("8a8580")})
	world.spots.append(Spot.new(doctor, "See the physician", world.used.emit.bind("doctor")))
	var ostler := person(-28.0, -8.2, {"coat": Color("6a4a2e"), "hat": Color("8c7650")})
	world.spots.append(Spot.new(ostler, "Trade at the livery stable", world.used.emit.bind("livery")))
	var tavern := person(42.0, -7.2, {"woman": true, "coat": Color("5c3340"), "apron": WHITE})
	world.spots.append(Spot.new(tavern, "Talk to the tavern keeper", world.used.emit.bind("tavern")))
	var clerk := person(-3.0, 8.4, {"coat": Color("2b3038"), "hat": Color("1b1a1a")})
	world.spots.append(Spot.new(clerk, "Talk to the county clerk", world.used.emit.bind("clerk")))
	person(26.0, -7.8, {"woman": true, "coat": Color("3f5566"), "hat": Color("d8d0bc"), "turn": 0.8})
	person(25.0, -7.2, {"woman": true, "coat": Color("7a6a3c"), "hat": Color("c9bfa6"), "turn": -1.4})
	person(-6.0, -7.6, {"coat": Color("5a4a3a"), "apron": Color("3d2c20")})
	var post := land.by_road(SIGNPOST_Z, 6.8)
	world.spots.append(Spot.new(post, "Choose your road", world.used.emit.bind("roads"), 5.0))
