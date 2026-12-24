extends Node
## Saves pictures of the game to build/screenshots, and small copies to
## build/small that GitHub prints into its log.
## Run: godot --path . --resolution 1920x1200 res://tests/screenshots.tscn -- salem
## The last word is the place to photograph: salem, clifton_forge, great_road, alleghany, new_river,
## valley, people or indoors.

const FOLDER := "res://build/screenshots"
const SMALL := "res://build/small"

var _main: Node3D
var _player: Player
var _menu: PauseMenu
var _screens: Screens


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.make_dir_recursive_absolute(SMALL)
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)
	_main.process_mode = Node.PROCESS_MODE_PAUSABLE
	_player = _main.get_node("Player")
	_menu = _main.get_node("PauseMenu")
	_screens = _main.get_node("Screens")
	_menu.close()
	match OS.get_cmdline_user_args()[0]:
		"salem":
			await _salem()
		"people":
			await _people()
		"indoors":
			await _indoors()
		"clifton_forge":
			await _clifton_forge()
		"valley":
			await _valley()
		"new_river":
			await _new_river()
		"alleghany":
			await _alleghany()
		_:
			await _great_road()
	get_tree().quit()


func _salem() -> void:
	await _shoot("01-new-journey")
	_screens.close()
	await _shoot("02-salem-street")
	await _from(46.0, 0.0, -0.75, "03-store")
	await _from(6.0, -3.0, -0.95, "04-courthouse")
	await _from(-17.0, 3.0, 0.9, "05-livery")
	_load_wagon()
	await _from(-44.0, 4.5, 0.35, "06-wagon")
	await _from(-70.0, 1.0, -0.45, "07-signpost")
	_main.use("store")
	await _shoot("08-trade")


## Portraits, out on the grass in front of the road.
func _people() -> void:
	_screens.close()
	_main.enter("great_road")
	var land: Land = _main.world.land
	var looks := [
		{"coat": Color("3a3f4a"), "vest": Color("6a3f36"), "hair": Color("5a3a22")},
		{"woman": true, "coat": Color("5c3340"), "apron": Builder.WHITE, "hair": Color("6a3a20")},
		{"coat": Color("6a4a2e"), "hat": Color("8c7650"), "beard": true, "hair": Color("7a4a26"), "arms": "hip"},
		{"woman": true, "coat": Color("3f5566"), "hat": Color("d8d0bc"), "shawl": Color("7a4a44")},
		{"skin": People.BROWN_SKIN, "sleeves": true, "coat": Color("8a7a60"), "apron": Color("4a3323"), "hair": Color("15110f"), "curly": true},
		{"coat": Color("2e2a33"), "hat": Color("1b1a1a"), "hat_style": "top", "vest": Color("7d6a3c"), "hair": Color("8a8580")},
	]
	for i in looks.size():
		var body := People.figure(looks[i])
		body.position = land.by_road(60.0, -9.0 + i * 0.95)
		body.rotation.y = PI
		_main.world.add_child(body)
	_main.world.mow(land.by_road(60.0, -6.6), Vector2(9.0, 6.0))
	await _from(63.2, -6.6, 0.0, "50-people")
	for i in looks.size():
		_player.spawn(land.by_road(60.85, -9.0 + i * 0.95 + 0.25), 0.29)
		await _shoot("5%d-face" % (i + 1))
	_player.spawn(land.by_road(58.0, -6.6), PI)
	await _shoot("57-behind")
	var walking := People.figure(looks[0])
	walking.stroll(land, [land.by_road(72.0, -2.0), land.by_road(40.0, -2.0)])
	_main.world.add_child(walking)
	_player.spawn(land.by_road(68.5, -4.6), -PI / 2.0)
	for i in 60:
		walking._process(0.05)
	await _shoot("58-walking")


func _indoors() -> void:
	_load_wagon()
	_screens.close()
	var number := 60
	for room: Room in _main.world.scenery.rooms:
		await _inside(room, "%d-%s" % [number, room.kind])
		number += 1
	await _from(46.0, 0.0, -0.75, "66-store-front")
	_main.enter("clifton_forge")
	await _inside(_main.world.scenery.rooms[0], "67-williamson")
	_main._settle(HomeSite.in_clifton_forge(), 9)
	_screens.close()
	await _inside(_main.world.scenery.rooms[1], "68-your-cabin")


## From just inside the door, looking toward the back.
func _inside(room: Room, title: String) -> void:
	_player.spawn(room.spot(0.35, room.size.y * 0.5 - 0.8), room.node.rotation.y)
	_main.world.shade(_player.global_position, 10.0)
	await _shoot(title)


func _clifton_forge() -> void:
	_load_wagon()
	_screens.close()
	_main.enter("clifton_forge")
	await _shoot("09-clifton-forge")
	await _from(34.0, 9.0, -1.2, "10-river-flat")
	var bridge: Vector3 = _main.world.land.by_road(CliftonForge.BRIDGE_Z, 36.0)
	bridge.y = _main.world.place.river_level + 1.8
	_player.spawn(bridge, 0.1)
	await _shoot("18-from-the-bridge")
	await _from(70.0, 50.0, 0.1, "19-river-path")
	await _from(12.0, 2.0, 0.55, "11-furnace")
	await _from(-4.0, 4.0, -0.75, "12-forge")
	await _from(-10.0, 3.0, -1.35, "13-rainbow-rock")
	_main.use("hammerman")
	await _shoot("14-hammerman")


func _great_road() -> void:
	_load_wagon()
	_screens.close()
	_main.enter("great_road")
	await _from(52.0, 3.5, 3.35, "15-wagon-on-the-road")
	await _from(10.0, 3.5, -0.35, "16-great-road")
	_menu.open()
	await _shoot("17-pause")


func _alleghany() -> void:
	_load_wagon()
	_screens.close()
	_main.enter("alleghany")
	await _shoot("20-mountain-start")
	await _from(100.0, 0.5, -0.5, "21-teamster")
	await _from(Alleghany.SPRING_Z + 8.0, 0.0, -0.6, "22-spring")
	await _from(-50.0, -1.0, 1.3, "23-overlook")
	await _from(112.0, 1.5, 3.1, "24-looking-down")
	await _from(-134.0, 0.0, 1.2, "25-summit")


func _new_river() -> void:
	_load_wagon()
	_screens.close()
	_main.journey.river_stage = 1
	_main.enter("new_river")
	await _shoot("30-new-river")
	await _from(82.0, 0.0, 0.35, "31-toll-house")
	await _from(62.0, 1.0, 0.0, "32-bridge-mouth")
	await _from(56.0, 36.0, 0.45, "33-ford-and-bridge")
	_player.spawn(Vector3(_main.world.land.road_x(20.0), 0.35, 20.0), 0.0)
	await _shoot("34-inside-the-bridge")
	_main.use("toll")
	await _shoot("35-choices")
	_main._take_float()
	_screens.close()
	_main.wagon.z = 20.0
	await _shoot("36-floating")
	_main.wagon.floating = false
	_player.riding = false
	await _from(-70.0, 3.0, 0.5, "37-far-bank")


func _valley() -> void:
	_load_wagon()
	_screens.close()
	_main.enter("valley")
	await _shoot("40-valley")
	var names := ["41-bottom", "42-bench", "43-roadside"]
	for i in 3:
		var side := signf(Valley.ASIDE[i])
		await _from(_main.world.scenery.plots[i] + 17.0, Valley.ASIDE[i] - side * 13.0, -side * 0.55, names[i])
	for i in 3:
		_main.use("claim:%d" % i)
	_main.use("signs:1")
	_main.use("water:1")
	_main.use("claim:1")
	await _shoot("44-offer")
	_main._settle(_main._sites[1], 1)
	await _shoot("45-first-year")
	_screens.close()
	await _shoot("46-home")
	_main.start_over(1849)
	_load_wagon()
	_main.enter("clifton_forge")
	_main._settle(HomeSite.in_clifton_forge(), 9)
	_screens.close()
	await _shoot("47-clifton-forge-home")


func _load_wagon() -> void:
	for i in 2:
		_main.journey.buy("oxen", "livery")
	for i in 5:
		_main.journey.buy("flour", "store")


## Takes a picture from a point beside the road, turned [param yaw] from west.
func _from(z: float, aside: float, yaw: float, title: String) -> void:
	_player.spawn(_main.world.land.by_road(z, aside), yaw)
	await _shoot(title)


func _shoot(title: String) -> void:
	for i in 3:
		await RenderingServer.frame_post_draw
	var picture := get_viewport().get_texture().get_image()
	picture.save_png("%s/%s.png" % [FOLDER, title])
	picture.resize(800, 500, Image.INTERPOLATE_LANCZOS)
	picture.convert(Image.FORMAT_RGB8)
	picture.save_jpg("%s/%s.jpg" % [SMALL, title], 0.62)
	print("Saved ", title)
