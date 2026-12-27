extends Node
## Saves pictures of the game to build/screenshots, and small copies to
## build/small that GitHub prints into its log.
## Run: godot --path . --resolution 1920x1200 res://tests/screenshots.tscn -- salem
## The first word after the dashes is what to photograph, and any more pick single
## pictures by how their names begin. The places are: salem, clifton_forge, great_road, alleghany, new_river,
## valley, people, indoors, seasons, building, growing, weather, hunting, fishing,
## townsfolk, happenings, riding, country or back_country.

const FOLDER := "res://build/screenshots"
const SMALL := "res://build/small"

var _main: Node3D
var _player: Player
var _menu: PauseMenu
var _screens: Screens


func _ready() -> void:
	DirAccess.make_dir_recursive_absolute(FOLDER)
	DirAccess.make_dir_recursive_absolute(SMALL)
	SaveGame.path = "user://screenshots.save"
	SaveGame.forget()
	Happenings.quiet = true
	_main = load("res://scenes/main.tscn").instantiate()
	add_child(_main)
	get_viewport().disable_3d = true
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
		"townsfolk":
			await _townsfolk()
		"happenings":
			await _happenings()
		"indoors":
			await _indoors()
		"seasons":
			await _seasons()
		"weather":
			await _weather()
		"hunting":
			await _hunting()
		"fishing":
			await _fishing()
		"growing":
			await _growing()
		"building":
			await _building()
		"clifton_forge":
			await _clifton_forge()
		"valley":
			await _valley()
		"riding":
			await _riding()
		"country":
			await _country([0, 1])
		"back_country":
			await _country([2, 3])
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


## The people of both towns at their day, and the jobs they give you.
func _townsfolk() -> void:
	_load_wagon()
	_screens.close()
	var journey: Journey = _main.journey
	for who in ["harlan", "fry", "tuck", "ned"]:
		Folk.meet(journey, who)
	await _at_hour(11.0)
	await _near("fry", 3.2, "t01-gossip", "fry")
	await _near("rusk", 2.3, "t02-smith")
	await _near("lyle", 2.6, "t03-bench")
	await _near("patsy", 3.0, "t04-patsy")
	_main.use("talk:harlan")
	await _shoot("t05-conversation")
	_screens.close()
	for job: String in ["wood", "herbs", "stray"]:
		Errands.start(journey, job)
	Errands.advance(journey, "wood", 2)
	await _wait(0.3)
	await _from(49.0, -6.2, 0.75, "t06-woodyard")
	var chores: Chores = _main.world.scenery.town.chores
	var at := chores._bushes()[0]
	_player.spawn(_main.world.land.on_ground(at.x, at.z + 2.6), 0.0)
	await _shoot("t07-witch-hazel")
	at = chores._ox.position
	_player.spawn(_main.world.land.on_ground(at.x + 1.0, at.z + 4.0), 0.2)
	await _shoot("t08-ox")
	await _at_hour(17.8)
	await _near("ketch", 3.4, "t09-fiddler")
	_player.spawn(_main.world.scenery.room("tavern").spot(-0.6, 1.7), _main.world.scenery.room("tavern").node.rotation.y - 0.6)
	await _shoot("t10-tavern-evening")
	_main.enter("clifton_forge")
	await _at_hour(11.0)
	await _near("ned", 2.4, "t11-hammerman")
	await _near("jubal", 2.6, "t12-charcoal")
	await _near("smith", 2.6, "t13-mrs-smith")
	Errands.start(journey, "pigs")
	await _wait(0.3)
	_main.world.scenery.town.chores._pick_up()
	await _from(-6.0, -8.0, 0.9, "t14-iron")


## People met on the road, callers at the gate, and the family in the yard.
func _happenings() -> void:
	_load_wagon()
	Happenings.quiet = false
	_main.enter("great_road")
	Happenings.quiet = true
	_screens.close()
	var where: Vector2 = _main.world.meetings[1]
	for id: String in ["kesslers", "stroud", "nuts", "peddler", "drover", "hunter"]:
		_clear_meetings()
		_main._place_meeting(id, where)
		await _wait(0.3)
		await _from(where.x + (9.5 if id == "drover" else 4.6), where.y * (0.1 if id == "drover" else 0.45), 0.45, "h1-" + id)
	await _use_meeting("h2-hunter")
	_main.enter("valley")
	_main._settle(_main._sites[1])
	_finish(["cabin", "fence"])
	_main.homestead.weeks = 30
	_main.homestead.hearth = true
	_day_with("clear", _main.journey.day + 21)
	var place: Homeplace = _main.world.scenery.homeplace
	for id: String in ["kesslers_back", "stroud_back", "surveyor", "preacher", "hunter_home", "shelter"]:
		_main.journey.ties["caller"] = id
		_main._greet_caller()
		_main._on_journey_changed()
		await _wait(0.3)
		await _from(place.wagon_z() + 11.0, place._side * -0.6, -0.6 * place._side, "h3-" + id)
	await _yard_view(-3.0, -9.5, -3.0, 0.0, "h4-family")
	_main._talk_to_family(1)
	await _shoot("h5-talk")


func _clear_meetings() -> void:
	for one in _main.world.get_children():
		if one is Meeting:
			_main.world.spots.erase(one.spot)
			one.queue_free()


func _use_meeting(title: String) -> void:
	for one in _main.world.get_children():
		if one is Meeting and not one.is_queued_for_deletion():
			one.spot.action.call()
	await _shoot(title)
	_screens.close()


## Everyone where they belong at this hour, with a moment to settle.
func _at_hour(hour: float) -> void:
	_main.outdoors.hour = hour
	_main.world.scenery.town.hour = hour
	_main.world.scenery.town.settle()
	await _wait(1.2)


## In front of someone, looking at them.
func _near(who: String, away: float, title: String, saying := "") -> void:
	var town: Town = _main.world.scenery.town
	var body := town.person(who)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, body.rotation.y + 0.35)
	_player.spawn(body.position + ahead * away, body.rotation.y + 0.35 + PI)
	_player.pitch = -0.06
	_main.world.shade(_player.global_position, 10.0)
	_main.hud.show_message("", 0.0)
	await _wait(0.5)
	if saying != "":
		town.say(saying, Townsfolk.PAIRS["fry+poole"][1][0], 60.0)
	await _shoot(title)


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
	_main._settle(HomeSite.in_clifton_forge())
	_finish(["cabin"])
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
	await _from(-10.0, 3.0, -1.35, "13-rock-in-the-gorge")
	await _from(9.0, -3.0, 0.66, "16-furnace-yard")
	await _from(-10.0, 4.5, -0.43, "17-forge-yard")
	await _from(44.0, -5.5, 2.62, "08-williamsons")
	await _from(-40.0, -4.0, 0.40, "07-workers-cabins")
	_main.use("talk:ned")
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
	await _from(44.0, 0.5, -0.65, "26-broken-wheel")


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
	await _from(63.0, -7.0, 0.55, "29-boats")
	_main.use("toll")
	await _shoot("35-choices")
	_main._take_float()
	_screens.close()
	_main.wagon.z = 20.0
	await _shoot("36-floating")
	_main.wagon.floating = false
	_player.riding = false
	await _from(-70.0, 3.0, 0.5, "37-far-bank")
	await _from(-70.0, -2.0, 0.46, "38-tavern")
	await _from(-101.0, -5.0, 0.54, "39-smith")


## In the saddle: a horse, an ox, and the wagon coming along behind.
func _riding() -> void:
	_load_wagon()
	_main.journey.buy("saddle_horse", "livery")
	_screens.close()
	_main.riding.get_up("saddle_horse")
	await _from(30.0, 0.0, 0.0, "01-riding-through-salem")
	_player.spawn(_player.position, 0.0)
	_player.pitch = -0.75
	await _shoot("02-in-the-saddle")
	_set_out("salem", "clifton_forge", 0)
	await _from(560.0, 0.0, 0.0, "03-riding-out")
	_main.riding.get_down()
	_main.wagon.put(_player.position.z + 24.0)
	await _wait(0.1)
	var horse: Vector3 = _main.riding.steed.position
	var from := horse + Vector3(-4.2, 0, -3.4)
	var to := horse - from
	_player.spawn(_main.world.land.on_ground(from.x, from.z), atan2(-to.x, -to.z))
	await _shoot("04-saddle-horse")
	_main.riding.stow()
	_main.riding.get_up("oxen")
	await _from(420.0, 0.0, 0.0, "05-riding-an-ox")
	_main.riding.stow()
	_main.wagon.put(400.0)
	_main._climb_on_wagon()
	_player.global_position = _main.wagon.seat()
	_player.reset_physics_interpolation()
	await _shoot("06-on-the-wagon")
	_main._get_off_wagon()
	_main._go("salem", 0, 0, "", "")
	_screens.close()
	_main._leave_salem()
	_main._how_to_go("clifton_forge")
	await _shoot("07-ride-or-quick-travel")


func _set_out(from: String, to: String, leg: int) -> void:
	_main.journey.ride = Route.start(from, to, false)
	_main.journey.ride["leg"] = leg
	_main.journey.mount = "saddle_horse"
	_main.enter("country")


## One of every sort of country and most of what stands in it, over several journeys.
func _country(legs: Array[int]) -> void:
	_load_wagon()
	_main.journey.buy("saddle_horse", "livery")
	_screens.close()
	var seen := {}
	for one in [1849, 1850, 1851]:
		_main.journey.land_seed = one
		for leg in legs:
			_set_out("salem", "clifton_forge", leg)
			var place: Place = _main.world.place
			for sight: Array in (_main.world.scenery as Country).sights:
				if seen.has(sight[0]):
					continue
				seen[sight[0]] = true
				# From a little way back on the road, turned toward it.
				var z: float = sight[1].z + 24.0
				var at: Vector3 = _main.world.land.by_road(z, 0.0)
				var to: Vector3 = sight[1] - at
				_player.spawn(at, atan2(-to.x, -to.z) * 0.7)
				await _shoot("%s-%s-%d" % [sight[0], place.kind, one])
				if sight[0] in ["farm", "cabin", "mill", "movers"]:
					# And from up close, for what stands about.
					at = at.lerp(sight[1], 0.45) + Vector3(0, 0, 3.0)
					to = sight[1] - at
					_player.spawn(_main.world.land.on_ground(at.x, at.z), atan2(-to.x, -to.z))
					await _shoot("near-%s" % sight[0])
			if place.river_crosses and not seen.has("ford"):
				seen["ford"] = true
				await _from(place.river_at + 24.0, 0.0, 0.0, "ford")
			if place.river_offset != 0.0 and not seen.has("river"):
				seen["river"] = true
				await _from(0.0, 0.0, -signf(place.river_offset) * 0.7, "river")


func _valley() -> void:
	_load_wagon()
	_screens.close()
	_main.enter("valley")
	await _shoot("40-valley")
	var names := ["41-bottom", "42-bench", "43-roadside"]
	for i in 3:
		var side := signf(Valley.ASIDE[i])
		await _from(_main.world.scenery.plots[i] + 17.0, Valley.ASIDE[i] - side * 13.0, -side * 0.55, names[i])
	await _from(_main.world.scenery.plots[2] - 13.0, -3.0, 0.60, "45-farmyard")
	for i in 3:
		_main.use("claim:%d" % i)
	_main.use("signs:1")
	_main.use("water:1")
	_main.use("claim:1")
	await _shoot("44-offer")
	_screens.close()


## One home on the creek bottom through a year.
func _seasons() -> void:
	_load_wagon()
	_main.enter("valley")
	_main._settle(_main._sites[0])
	var home: Homestead = _main.homestead
	home.wood = 34
	home.hearth = true
	_finish(["cabin"])
	# Title, day of the first year, hour, snow, how far the corn is, and the ground.
	for shot: Array in [
		["80-fall", 25, 10.0, 0.0, 0.0, Homestead.Ground.SOD], ["81-late-fall", 52, 15.5, 0.0, 0.0, Homestead.Ground.SOD],
		["82-winter", 95, 11.0, 1.0, 0.0, Homestead.Ground.SOD], ["83-spring", 197, 9.0, 0.0, 0.0, Homestead.Ground.PLOWED],
		["84-early-summer", 256, 8.0, 0.0, 0.25, Homestead.Ground.PLANTED], ["85-summer", 300, 13.0, 0.0, 0.8, Homestead.Ground.PLANTED],
		["86-harvest", 345, 16.5, 0.0, 1.0, Homestead.Ground.PLANTED],
	]:
		home.journey.day = shot[1]
		home.snow = shot[3]
		home.garden = 10 if shot[1] > 250 else -1
		for i in Homestead.STRIPS:
			home.strips[i] = {"ground": shot[5], "grown": shot[4], "weeds": 0.5 if i == 1 and shot[1] == 256 else 0.0, "harm": 0.0}
		if shot[1] == 345:
			home.strips[0] = {"ground": Homestead.Ground.STUBBLE, "grown": 0.0, "weeds": 0.0, "harm": 0.0}
			_finish(["fence", "barn"])
		home.hour = shot[2]
		_main._wake_up()
		await _home_view(shot[0])
		if shot[0] == "82-winter":
			await _yard_view(12.0, -9.0, 17.0, 3.0, "87-winter-field")
			home.hour = 20.0
			_main._wake_up()
			await _home_view("88-winter-night")
		elif shot[0] == "85-summer":
			await _yard_view(9.0, 1.0, 16.0, 4.0, "89-in-the-corn")


## The cabin going up, the yard, and the screens at home.
func _building() -> void:
	_load_wagon()
	_main.enter("valley")
	_main._settle(_main._sites[0])
	await _shoot("70-your-own-ground")
	_screens.close()
	await _shoot("71-first-morning")
	var home: Homestead = _main.homestead
	home.hearth = true
	home.logs = 14
	home.stone = 12
	for stage in [1, 3, 5]:
		home.built["cabin"] = stage
		_main.world.scenery.homeplace.refresh()
		await _yard_view(-7.0, -12.0, 0.0, 2.0, "72-cabin-%d" % stage)
	home.made.assign(["sledge", "rack"])
	home.journey.stock["venison"] = 5
	_finish(["cabin"])
	await _yard_view(-13.0, -7.0, -7.0, 2.0, "73-workbench")
	_main._use_bench()
	await _shoot("74-bench")
	_main._make("beds")
	await _shoot("75-make")
	_main._go_to_store()
	await _shoot("76-store")
	home.ill[2] = "flux"
	home.journey.stock["laudanum"] = 1
	_main._see_family()
	await _shoot("77-family")
	home.built["barn"] = 2
	_finish(["fence"])
	await _yard_view(20.0, -12.0, 29.0, 2.0, "78-barn")
	_finish(["barn"])
	await _yard_view(20.0, -12.0, 29.0, 2.0, "79-barn-done")
	_main._go_to_bed()
	await _shoot("79-sleep")
	_screens.close()
	_main.start_over(1849)
	_load_wagon()
	_main.enter("clifton_forge")
	_main._settle(HomeSite.in_clifton_forge())
	_finish(["cabin", "fence", "barn"])
	await _yard_view(-6.0, -14.0, 8.0, 3.0, "79-clifton-forge-home")


## Names, seed, crops, the house growing, and a big family.
func _growing() -> void:
	_main.start_over(1849)
	await _shoot("90-who-you-are")
	_screens.name_someone(_main.journey, 2, _screens.close)
	await _shoot("91-write-a-name")
	_load_wagon()
	_main.enter("valley")
	_main._settle(_main._sites[1])
	var home: Homestead = _main.homestead
	var journey: Journey = _main.journey
	home.hearth = true
	_finish(["cabin", "fence", "barn"])
	journey.money = 9000
	_main._in_store()
	await _shoot("92-store")
	_screens.trade(journey, "farm", "The country store", "\"Good seed, all of it. And I will take what you grow.\"")
	await _shoot("93-seed")
	_screens.close()
	journey.day = 8 + 365
	home.hour = 10.0
	for stage in 2:
		home.built["room"] = stage + 1
		_main._wake_up()
		await _yard_view(-_side() * 16.0, -11.0, -_side() * 4.0, 2.0, "94-room-%d" % (stage + 1))
	home.built["room"] = 3
	_main._rebuild_home()
	await _yard_view(-_side() * 16.0, -11.0, -_side() * 3.0, 2.0, "94-room-3")
	for stage in 3:
		home.built["farmhouse"] = stage + 1
		_main._wake_up()
		await _yard_view(-_side() * 16.0, -11.0, -_side() * 3.0, 2.0, "95-farmhouse-%d" % (stage + 1))
	home.built["farmhouse"] = 4
	for one: Array in [["Daniel", false, 21], ["Mary", true, 7], ["Isaac", false, 3], ["Ann", true, 0], ["Peter", false, 11]]:
		home._join(one[0], one[1], one[2], one[2] * 7 + 3)
	journey.marry(2, 4)
	home.logs = 20
	home.wood = 48
	_main._rebuild_home()
	journey.day = 262 + 365
	for i in Homestead.STRIPS:
		home.strips[i] = {"ground": Homestead.Ground.PLANTED, "crop": ["corn", "wheat", "pumpkins"][i / 2], "grown": [0.5, 1.0, 0.95][i / 2], "weeds": 0.0, "harm": 0.0}
	for i in 40:
		if home.weather() == "clear":
			break
		journey.day += 1
	_main._wake_up()
	await _yard_view(-_side() * 14.0, -13.0, -_side() * 1.0, 2.0, "96-farmhouse")
	await _yard_view(9.0, -7.0, 17.0, 5.0, "97-crops")
	await _yard_view(26.0, -5.0, 18.0, 5.0, "97-wheat-and-pumpkins")
	_main._see_family()
	await _shoot("98-family")
	home.hope(0, true)
	home.asking = {"kind": "child", "name": "Lewis", "woman": false, "age": 5, "looks": 3}
	_main._add_to_family()
	await _shoot("98-add-to-family")
	_main._hear_them_out()
	await _shoot("98-child")
	_main._change_names()
	await _shoot("98-names")
	_screens.close()
	journey.day = 100 + 365
	_main._wake_up()
	var room: Room = _main.world.scenery.homeplace._own_room()
	_player.spawn(room.spot(-3.0, 2.2), room.node.rotation.y - 0.75)
	await _shoot("99-inside")
	_player.spawn(room.spot(3.0, -2.9), room.node.rotation.y + 2.6)
	await _shoot("99-inside-stairs")


func _side() -> float:
	return _main.world.scenery.homeplace._side


func _finish(what: Array) -> void:
	for one: String in what:
		_main.homestead.built[one] = Homestead.BUILDINGS[one].size()
	_main.world.scenery.homeplace.refresh()
	_screens.close()


## The cabin and field from across the road.
func _home_view(title: String) -> void:
	await _yard_view(-13.0, -15.0, 6.0, 2.0, title)


## From one place around the cabin toward another, both as Homeplace counts them.
func _yard_view(along: float, back: float, to_along: float, to_back: float, title: String) -> void:
	var place: Homeplace = _main.world.scenery.homeplace
	var from := place._at(along, back)
	var to := place._at(to_along, to_back) - from
	_player.spawn(from, atan2(-to.x, -to.z))
	await _shoot(title)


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
	var only := Array(OS.get_cmdline_user_args().slice(1))
	if not only.is_empty() and not only.any(func(start: String) -> bool: return title.begins_with(start)):
		return
	# Drawing the land is slow without a graphics card, so it is only drawn here,
	# and at full size only once everything has settled.
	var view := get_viewport()
	var sharpness := view.scaling_3d_scale
	view.scaling_3d_scale = 0.25
	view.disable_3d = false
	for i in 2:
		await RenderingServer.frame_post_draw
	view.scaling_3d_scale = sharpness
	await RenderingServer.frame_post_draw
	view.disable_3d = true
	var picture := get_viewport().get_texture().get_image()
	picture.save_png("%s/%s.png" % [FOLDER, title])
	picture.resize(800, 500, Image.INTERPOLATE_LANCZOS)
	picture.convert(Image.FORMAT_RGB8)
	picture.save_jpg("%s/%s.jpg" % [SMALL, title], 0.62)
	print("Saved ", title)


## Storms, fires, food put by, and what guards the field.
func _weather() -> void:
	_load_wagon()
	_screens.close()
	_main.enter("great_road")
	_main.wagon.z = -100.0
	_main._camped = true
	_main.outdoors.hour = 17.9
	var journey: Journey = _main.journey
	journey.day = 9
	journey.sticks = 9
	var at: Vector3 = _main.world.land.by_road(-104.0, 4.0)
	_light(at)
	await _from(-99.0, 2.6, -0.25, "a1-camp-fire")
	_main._make_camp()
	await _shoot("a2-camp")
	_screens.close()
	journey.heat = 0.15
	journey.wet = 0.9
	await _from(-70.0, 1.0, 0.2, "a3-cold")
	journey.heat = 1.0
	journey.wet = 0.0

	_main.start_over(1849)
	_load_wagon()
	_main.enter("valley")
	_main._settle(_main._sites[0])
	_screens.close()
	var home: Homestead = _main.homestead
	journey = _main.journey
	await _home_view("a4-unlit")
	home.hearth = true
	home.made.assign(["rack", "barrel", "scarecrow", "sledge"])
	home.wood = 30
	journey.stock["cured"] = 6
	journey.stock["venison"] = 3
	journey.stock["pumpkins"] = 4
	_finish(["cabin", "fence", "barn", "windbreak", "smokehouse", "cellar"])
	for i in Homestead.STRIPS:
		home.strips[i] = {"ground": Homestead.Ground.PLANTED, "crop": "corn", "grown": 0.12, "weeds": 0.0, "harm": 0.0, "mulched": i > 1}
	for shot: Array in [["a5-thunder", "thunder", 260], ["a6-downpour", "downpour", 200], ["a7-blizzard", "blizzard", 70]]:
		_day_with(shot[1], shot[2])
		if shot[1] == "blizzard":
			home.snow = 1.0
		_main._wake_up()
		_main._on_journey_changed()
		_main.hud.show_message("", 0.0)
		await _wait(1.5)
		await _home_view(shot[0])
		if shot[1] == "thunder":
			_main.world.lightning()
			await _home_view("a5-lightning")
			home.ablaze = "barn"
			_main.world.scenery.homeplace.refresh()
			await _yard_view(20.0, -12.0, 29.0, 2.0, "a8-barn-fire")
			home.ablaze = ""
	home.snow = 0.0
	_day_with("clear", 240)
	home.hour = 10.0
	_main._wake_up()
	_main._on_journey_changed()
	await _yard_view(12.0, -5.0, 17.0, 6.0, "a9-field-guarded")
	await _yard_view(2.0, 13.0, 9.0, 6.0, "b1-smokehouse-back")
	await _yard_view(9.5, 1.6, 8.3, 7.2, "b2-smokehouse")
	await _yard_view(-14.0, 4.0, -9.6, 8.0, "b3-cellar")
	_main._put_food_by()
	await _shoot("b4-put-food-by")
	_screens.close()
	home.hearth = false
	_main._wake_up()
	await _inside(_main.world.scenery.homeplace._own_room(), "b5-cold-hearth")


## Finds a week with this weather, and the hour it is at its worst.
func _day_with(what: String, from: int) -> void:
	var journey: Journey = _main.journey
	for year in 40:
		for week in range(-3, 4):
			var day := from + year * 365 + week * 7
			if Almanac.weather(journey.land_seed, day) != what:
				continue
			for quarter in range(36, 68):
				if Almanac.sky(journey.land_seed, day, quarter * 0.25) == what:
					journey.day = day
					_main.homestead.hour = quarter * 0.25 + 0.5
					return


func _light(at: Vector3) -> void:
	var camping: Camping = _main.outdoors.camping
	camping.lay(at)
	while not camping.any_lit():
		camping._strike(camping.fires[0])


## The woods, the rifle, and each animal up close.
func _hunting() -> void:
	_load_wagon()
	_screens.close()
	_main.journey.stock["powder"] = 2
	_main.enter("great_road")
	_main.wagon.z = -100.0
	_main._camped = true
	_main.journey.day = 9
	_main.outdoors.hour = 10.0
	_main._go_hunting()
	_main.outdoors.hour = 11.0
	await _shoot("c1-woods")
	var hunt: Hunt = _main.hunt
	var land: Land = _main.world.land
	hunt.set_physics_process(false)
	var number := 2
	for one: Array in [["deer", 1, 4.5], ["deer", 0, 4.5], ["turkey", 1, 2.4], ["rabbit", 1, 1.5]]:
		var animal: Animal = null
		for other_luck in 60:
			animal = Animal.new(one[0], land, other_luck)
			if animal.buck == (one[1] == 1) or one[0] != "deer":
				break
			animal.free()
		var from := land.by_road(90.0, 0.0)
		animal.position = land.on_ground(from.x, from.z - float(one[2]))
		hunt.add_child(animal)
		animal.rotation.y = PI * 0.6
		_player.spawn(from + Vector3.UP * 0.1, 0.0)
		_player.crouching = true
		_player.pitch = -0.12
		for i in 60:
			animal._move_limbs(0.05, 0.0)
		hunt.rifle.visible = false
		_main.hud.show_message("", 0.0)
		await _wait(0.8)
		await _shoot("c%d-%s" % [number, one[0]])
		if number == 2:
			animal.mood = Animal.Mood.ALERT
			hunt.rifle.visible = true
			for i in 60:
				animal._move_limbs(0.05, 0.0)
			animal.position.z -= 14.0
			animal.position = land.on_ground(animal.position.x, animal.position.z)
			await _shoot("c6-from-the-hip")
			Input.action_press("aim")
			await _wait(1.2)
			await _shoot("c7-aiming")
			hunt.rifle.pull()
			await _wait(0.12)
			await _shoot("c8-shot")
			Input.action_release("aim")
			animal._go_down()
			await _wait(1.5)
			animal.position = land.on_ground(from.x - 0.5, from.z - 4.5)
			await _shoot("c9-down")
		animal.free()
		number += 1


## A cast, a fight and a catch, and every kind of fish side by side.
func _fishing() -> void:
	_load_wagon()
	_screens.close()
	_main.enter("clifton_forge")
	_main.journey.bait = {"worms": 7, "crayfish": 2}
	var land: Land = _main.world.land
	var z := 52.0
	var bank: float = land.river_x(z) - _main.world.place.river_width * 0.5 - 4.5
	_player.spawn(land.on_ground(bank, z) + Vector3.UP * 0.1, -PI / 2.0)
	_player.pitch = -0.16
	await _wait(0.6)
	await _shoot("d1-by-the-water")
	var fishing: Fishing = _main.fishing
	fishing.luck.seed = 3
	fishing.toggle()
	_player.yaw = -1.25
	await _wait(0.4)
	fishing.set_process(false)
	fishing.live(0.05, false)
	for i in 14:
		fishing.live(0.05, true)
		await _still(fishing)
	await _shoot("d2-drawn-back")
	for i in 30:
		fishing.live(0.05, false)
		await _still(fishing)
	await _shoot("d3-watching-the-cork")
	fishing.fish = Fish.new("fallfish", 2.1)
	fishing.state = Fishing.TAKEN
	fishing._until = 9.0
	fishing.ripple(fishing.at, 1.0)
	for i in 8:
		fishing.live(0.05, false)
		await _still(fishing)
	await _shoot("d4-strike")
	fishing.live(0.05, true)
	fishing.at = land.on_ground(bank + 7.0, z - 2.5)
	fishing.at.y = _main.world.place.river_level
	fishing.running = true
	fishing._until = 9.0
	fishing.way = 1.0
	fishing.vigor = 0.6
	fishing.strain = 0.7
	for i in 12:
		fishing.live(0.03, true)
		fishing.vigor = 0.6
		await _still(fishing)
	await _shoot("d5-playing-it")
	fishing._land()
	for i in 20:
		await _still(fishing)
	await _shoot("d6-landed")
	fishing.let_go()
	fishing.put_away()
	_main.hud.show_message("", 0.0)
	_main.enter("new_river")
	_player.spawn(land.on_ground(0, 0), 0.0)
	var at: Vector3 = _main.world.land.by_road(48.0, 30.0)
	_player.spawn(at + Vector3.UP * 0.1, 0.0)
	_player.pitch = -0.1
	fishing = _main.fishing
	fishing.toggle()
	await _wait(0.3)
	fishing.set_process(false)
	fishing.fish = Fish.new("flathead_catfish", 27.0)
	fishing._land()
	for i in 20:
		await _still(fishing)
	await _shoot("d7-flathead")
	fishing.let_go()
	fishing.put_away()
	_main.hud.show_message("", 0.0)
	var row: Array[Node3D] = []
	for one in Fish.all():
		var i := row.size()
		var figure := Fish.new(one["id"], 1.0).figure()
		_player.camera.add_child(figure)
		figure.rotation.y = PI / 2.0
		figure.position = Vector3(-0.42 + 0.42 * (i % 3), 0.20 - 0.17 * (i / 3), -0.85)
		if one["form"] == "eel":
			figure.scale = Vector3.ONE * 0.6
		row.append(figure)
	await _shoot("d8-every-fish")
	for figure in row:
		figure.free()
	_main.enter("valley")
	z = 20.0
	bank = _main.world.land.river_x(z) - 4.5
	_player.spawn(_main.world.land.on_ground(bank, z) + Vector3.UP * 0.1, -0.9)
	_player.pitch = -0.2
	fishing = _main.fishing
	fishing.toggle()
	await _wait(0.3)
	await _shoot("e1-creek")
	fishing.put_away()
	for leg in Route.DAYS:
		var ride := Route.start("salem", "clifton_forge", false)
		ride["leg"] = leg
		var kind: String = Route.country(_main.journey.land_seed, ride, 0).kind
		if not kind in ["river", "creek"]:
			continue
		_main.journey.ride = ride
		_main.enter("country")
		_main.riding.stow()
		var there: Land = _main.world.land
		var where: Place = _main.world.place
		if kind == "river":
			var side := signf(where.river_offset)
			_player.spawn(there.on_ground(there.river_x(z) - side * (where.river_width * 0.5 + 4.0), z) + Vector3.UP * 0.1, -side * 1.2)
		else:
			var beyond := there.road_x(where.river_at) + 16.0
			_player.spawn(there.on_ground(beyond, there.river_z(beyond) + where.river_width * 0.5 + 2.0) + Vector3.UP * 0.1, -0.4)
		_player.pitch = -0.2
		_main.fishing.toggle()
		await _wait(0.4)
		await _shoot("e2-country-" + kind)
		_main.fishing.put_away()
	_main.use("store")
	await _shoot("d9-store")
	_screens.trade(_main.journey, "country", "The country store", "\"Venison and fish I will buy. The rest came a long way.\"")
	await _shoot("d10-country-store")


func _still(fishing: Fishing) -> void:
	await get_tree().process_frame
	fishing._draw()


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout
