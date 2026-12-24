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
		"inside": "store",
	})
	house(17.0, 1.0, 9.0, Vector2(7.0, 6.0), {"wall": BOARD, "sign": "PHYSICIAN", "shutters": Color("5b3a2c"), "inside": "office"})
	house(-3.0, 1.0, 12.0, Vector2(13.0, 11.0), {
		"wall": BRICK, "storeys": 2, "chimneys": 0, "columns": true, "inside": "court",
	})
	house(-27.0, 1.0, 9.0, Vector2(8.0, 6.5), {"wall": LOG, "logs": true, "stack": STONE})
	house(-49.0, 1.0, 10.0, Vector2(9.0, 7.0), {"wall": Color(0.66, 0.60, 0.48), "chimneys": 2})


func _left_side() -> void:
	house(60.0, -1.0, 9.5, Vector2(7.5, 6.0), {"wall": LOG, "logs": true, "stack": STONE})
	house(40.0, -1.0, 9.0, Vector2(15.0, 8.0), {
		"wall": WHITE, "storeys": 2, "porch": true, "chimneys": 2, "sign": "TAVERN",
		"shutters": Color("6b2f25"), "inside": "tavern",
	})
	house(18.0, -1.0, 10.0, Vector2(9.0, 7.0), {"wall": BRICK, "storeys": 2, "chimneys": 2})
	house(-4.0, -1.0, 9.0, Vector2(8.0, 7.0), {
		"wall": BOARD.darkened(0.15), "barn": true, "sign": "BLACKSMITH", "stack": STONE, "inside": "smithy",
	})
	house(-28.0, -1.0, 10.0, Vector2(13.0, 11.0), {
		"wall": Color(0.47, 0.27, 0.20), "barn": true, "chimneys": 0, "storeys": 2, "rise": 4.4,
		"sign": "LIVERY  STABLE", "inside": "stable",
	})
	yard(-46.0, -1.0, 9.0, 24.0, 8.0)
	for i in 3:
		var beast: Node3D = Wagon.beast(i != 1, i)
		beast.position = land.by_road(-50.0 + i * 4.0, -14.0 - i * 2.5)
		beast.rotation.y = 0.7 + i * 1.7
		add_child(beast)
	house(-68.0, -1.0, 11.0, Vector2(8.0, 6.0), {"wall": BOARD})


func _townspeople() -> void:
	var store := room("store")
	var keeper := store.person(-0.7, -store.size.y * 0.5 + 1.0, {
		"coat": Color("3a3f4a"), "vest": Color("6a3f36"), "apron": WHITE, "sleeves": true, "hair": Color("5a3a22"),
	})
	_offer_use(keeper, "Trade at the store", "store")
	store.person(1.9, -0.6, {"woman": true, "coat": Color("4f6272"), "hat": Color("d8d0bc"), "shawl": Color("7a4a44")}, 2.6)
	var office := room("office")
	var doctor := office.person(0.75, -office.size.y * 0.5 + 0.95, {
		"coat": Color("1f2226"), "vest": Color("4a4a42"), "hair": Color("8a8580"), "beard": true, "eyes": Color("4a5a66"),
	})
	_offer_use(doctor, "See the physician", "doctor")
	var stable := room("stable")
	var ostler := stable.person(0.6, 0.6, {
		"coat": Color("6a4a2e"), "hat": Color("8c7650"), "legs": Color("4a4238"), "arms": "hip", "beard": true,
		"hair": Color("7a4a26"),
	})
	_offer_use(ostler, "Trade at the livery stable", "livery")
	var tavern := room("tavern")
	var hostess := tavern.person(-tavern.size.x * 0.5 + 2.6, -tavern.size.y * 0.5 + 0.95, {
		"woman": true, "coat": Color("5c3340"), "apron": WHITE, "hair": Color("6a3a20"),
	})
	_offer_use(hostess, "Talk to the tavern keeper", "tavern")
	tavern.person(0.9, 0.4, {"coat": Color("4a5240"), "hat": Color("4c4034"), "beard": true, "hair": Color("2c221c")}, 2.0)
	tavern.person(-0.1, 0.2, {"coat": Color("5f4c3c"), "vest": Color("8a7a48"), "hair": Color("a5793f"), "arms": "hip"}, -1.9)
	var court := room("court")
	var clerk := court.person(-1.6, -court.size.y * 0.5 + 2.55, {
		"coat": Color("2b3038"), "vest": Color("7a7460"), "hair": Color("3a2c22"),
	})
	_offer_use(clerk, "Talk to the county clerk", "clerk")
	var smithy := room("smithy")
	smithy.person(0.6, -smithy.size.y * 0.5 + 0.95, {
		"sleeves": true, "coat": Color("5a4a3a"), "apron": Color("4a3323"), "hair": Color("1c1613"), "beard": true, "tall": 1.04, "works": true,
	})
	person(27.0, -5.6, {"woman": true, "coat": Color("3f5566"), "hat": Color("d8d0bc"), "turn": 0.9})
	person(25.7, -5.2, {"woman": true, "coat": Color("7a6a3c"), "shawl": Color("6b3a34"), "hair": Color("8a5a30"), "turn": -1.5})
	person(5.6, 5.4, {
		"coat": Color("2e2a33"), "hat": Color("1b1a1a"), "hat_style": "top", "vest": Color("7d6a3c"), "arms": "hip",
		"hair": Color("5a4a3c"), "turn": 0.4,
	})
	walker([Vector2(52.0, 4.6), Vector2(20.0, 4.8), Vector2(-24.0, 4.6), Vector2(20.0, 4.8)], {
		"woman": true, "coat": Color("6d5a76"), "hat": Color("d2c4a4"), "apron": WHITE,
	})
	walker([Vector2(4.0, -4.6), Vector2(-40.0, -4.8), Vector2(-18.0, -4.6), Vector2(48.0, -4.4)], {
		"coat": Color("4c5547"), "hat": Color("6e5b40"), "vest": Color("8a6a44"), "hair": Color("3a2a1c"),
	})
	var post := land.by_road(SIGNPOST_Z, 6.8)
	world.spots.append(Spot.new(post, "Choose your road", world.used.emit.bind("roads"), 5.0))


func _offer_use(at: Vector3, words: String, what: String) -> void:
	world.spots.append(Spot.new(at, words, world.used.emit.bind(what)))
