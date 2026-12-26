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
	_street()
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
		var beast: Beast = Wagon.beast(i != 1, i)
		beast.position = land.by_road(-50.0 + i * 4.0, -14.0 - i * 2.5)
		beast.rotation.y = 0.7 + i * 1.7
		beast.grazes = true
		add_child(beast)
	house(-68.0, -1.0, 11.0, Vector2(8.0, 6.0), {"wall": BOARD})


## What stands about between the houses. It keeps clear of the doors, of the way
## people walk along the road, and of where they stop to talk.
func _street() -> void:
	# On the porch of the store.
	var boards := land.by_road(38.0, 8.0).y + 0.29
	for one: Array in [
		["barrel", 43.4, 7.8], ["barrel", 42.7, 7.9], ["sacks", 41.2, 7.9], ["crate", 34.9, 7.95], ["apples", 33.9, 7.85],
		["barrel", 32.8, 7.9],
	]:
		set_out(one[0], one[1], one[2], fmod(one[1] * 7.3, 0.4) - 0.2, boards)
	set_out("crate", 34.85, 7.98, 0.16, boards + 0.482)
	# The tavern: a rail for its guests, and wood for its hearths.
	set_out("hitch", 34.0, -6.15)
	set_out("woodpile", 51.6, -11.8)
	set_out("block", 53.4, -9.6, 0.8)
	# Rain barrels.
	set_out("barrel", 13.0, -10.4)
	set_out("barrel", 51.3, 9.6)
	# Horses wait beside the smithy.
	set_out("hitch", -14.6, -8.4)
	set_out("trough", -18.7, -7.6, 0.08)
	for i in 2:
		var horse := Beast.new(true, i * 2)
		horse.position = land.by_road(-13.9 - i * 1.5, -10.1)
		horse.rotation.y = land.heading(-14.6) - PI / 2.0 + 0.10 - 0.22 * i
		horse.wear("saddle")
		horse.wear("bridle")
		add_child(horse)
		var shape := BoxShape3D.new()
		shape.size = Vector3(0.7, 1.7, 2.3)
		wall(shape, horse.transform * Transform3D(Basis.IDENTITY, Vector3(0, 0.85, 0)))
	set_out("barrow", 1.6, -9.6, 1.1)
	set_out("bucket", -8.5, -8.5)
	set_out("barrel", -9.0, -9.6)
	set_out("sacks", -22.4, -9.2, 0.1)
	set_out("bucket", -20.4, -8.2)
	set_out("woodpile", -32.0, 12.4, PI / 2.0)
	set_out("block", -34.2, 11.0)


func _townspeople() -> void:
	var post := land.by_road(SIGNPOST_Z, 6.8)
	world.spots.append(Spot.new(post, "Choose your road", world.used.emit.bind("roads"), 5.0))
	town = Town.new(self, "salem")
	town.spoken_to.connect(func(who: String) -> void: world.used.emit("talk:" + who))
	add_child(town)
