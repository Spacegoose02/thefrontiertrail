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
	var post := land.by_road(SIGNPOST_Z, 6.8)
	world.spots.append(Spot.new(post, "Choose your road", world.used.emit.bind("roads"), 5.0))
	town = Town.new(self, "salem")
	town.spoken_to.connect(func(who: String) -> void: world.used.emit("talk:" + who))
	add_child(town)
