extends Node
## Plays the game with a pretend controller and checks that it responds.
## Run: godot --headless --path . res://tests/smoke_test.tscn -- towns
## The last word picks a part: towns, life, road, ride, home, year, weather or fishing. Without one, all run.

var _failures := 0


func _ready() -> void:
	# Never touches a real saved journey.
	SaveGame.path = "user://smoke_test.save"
	SaveGame.forget()
	# Callers and chance meetings are only for the part that is about them.
	Happenings.quiet = true
	var main: Node3D = load("res://scenes/main.tscn").instantiate()
	add_child(main)
	var menu: PauseMenu = main.get_node("PauseMenu")
	# This scene keeps running while paused, so the game under it must not inherit that.
	main.process_mode = Node.PROCESS_MODE_PAUSABLE
	menu.close()
	await _wait(0.5)
	var parts := OS.get_cmdline_user_args()
	if parts.is_empty():
		parts = ["towns", "life", "road", "ride", "home", "year", "weather", "fishing"]
	if parts.has("towns"):
		await _play_salem(main)
		_check_routes(main)
		await _visit_clifton_forge(main)
		_check_journey_rules()
	if parts.has("life"):
		await _work_in_salem(main)
		await _work_in_clifton_forge(main)
		await _sleep_in_town(main)
		Happenings.quiet = false
		await _meet_on_the_road(main)
		_check_happenings()
		await _callers_and_family(main)
		Happenings.quiet = true
	if parts.has("road"):
		_outfit(main)
		await _try_controls(main)
		await _lead_to_camp(main)
		await _climb_mountain(main)
		await _cross_river(main)
	if parts.has("ride"):
		_check_country()
		_outfit(main)
		await _learn_to_ride(main)
		await _ride_to_clifton_forge(main)
		await _ride_from_home(main)
	if parts.has("home"):
		_outfit(main)
		main.enter("valley")
		await _wait(0.3)
		await _find_home(main)
		await _settle_in_clifton_forge(main)
		var same := Land.new(Place.named("great_road", 1849))
		var again := Land.new(Place.named("great_road", 1849))
		var other := Land.new(Place.named("great_road", 1850))
		_check(same.height(40.0, 90.0) == again.height(40.0, 90.0), "same seed, same land")
		_check(other.height(40.0, 90.0) != same.height(40.0, 90.0), "new seed, new land")

	if parts.has("year"):
		_outfit(main)
		await _live_a_year(main)
		await _load_it_again(main)
		_check_almanac()
		_check_many_lands()

	if parts.has("weather"):
		_outfit(main)
		await _light_fires(main)
		await _hunt(main)
		await _weather_storms(main)
		_check_cold()

	if parts.has("fishing"):
		_outfit(main)
		_check_fish()
		await _fish(main)
		await _find_fishing_everywhere(main)
		_check_fish_as_food()

	SaveGame.forget()
	print("SMOKE TEST: ", "all passed" if _failures == 0 else "%d failed" % _failures)
	get_tree().quit(1 if _failures > 0 else 0)


## A new journey that is ready to leave Salem.
func _outfit(main: Node3D) -> void:
	main.start_over(1849)
	main.get_node("Screens").close()
	main.journey.buy("oxen", "livery")
	main.journey.buy("flour", "store")


func _try_controls(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var menu: PauseMenu = main.get_node("PauseMenu")
	main.enter("great_road")
	await _wait(1.0)

	_check(player.is_on_floor(), "player stands on the ground")
	_check(absf(player.position.y - _ground(main, player)) < 0.3, "feet are at ground height")

	var start := player.position
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(1.5)
	var walked := _flat_distance(start, player.position)
	_check(walked > 2.5 and walked < 4.5, "left stick walks (%.1f m)" % walked)
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	_check((player.position - start).normalized().dot(ahead) > 0.9, "forward is where you look")

	start = player.position
	_button(JOY_BUTTON_LEFT_STICK, true)
	await _wait(0.1)
	_button(JOY_BUTTON_LEFT_STICK, false)
	await _wait(1.4)
	var ran := _flat_distance(start, player.position)
	_check(ran > walked * 1.5, "clicking the left stick runs (%.1f m)" % ran)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(0.8)
	_check(player.velocity.length() < 0.2, "letting go stops")

	var yaw := player.yaw
	_stick(JOY_AXIS_RIGHT_X, 1.0)
	await _wait(0.4)
	_stick(JOY_AXIS_RIGHT_X, 0.0)
	_check(wrapf(player.yaw - yaw, -PI, PI) < -0.5, "right stick turns right")
	_stick(JOY_AXIS_RIGHT_Y, -1.0)
	await _wait(0.3)
	_stick(JOY_AXIS_RIGHT_Y, 0.0)
	_check(player.pitch > 0.2, "right stick looks up")

	var ground := player.position.y
	_button(JOY_BUTTON_A, true)
	await _wait(0.3)
	_button(JOY_BUTTON_A, false)
	_check(player.position.y > ground + 0.4, "A jumps")
	await _wait(1.0)
	_check(player.is_on_floor(), "player lands again")

	_button(JOY_BUTTON_START, true)
	await _wait(0.1)
	_button(JOY_BUTTON_START, false)
	_check(menu.visible and get_tree().paused, "Menu pauses")
	var first := get_viewport().gui_get_focus_owner()
	_button(JOY_BUTTON_DPAD_DOWN, true)
	await _wait(0.1)
	_button(JOY_BUTTON_DPAD_DOWN, false)
	var second := get_viewport().gui_get_focus_owner()
	_check(first != null and second != null and first != second, "D-pad moves through the menu")
	_button(JOY_BUTTON_DPAD_UP, true)
	await _wait(0.1)
	_button(JOY_BUTTON_DPAD_UP, false)
	_button(JOY_BUTTON_A, true)
	await _wait(0.1)
	_button(JOY_BUTTON_A, false)
	await _wait(0.1)
	_check(not menu.visible and not get_tree().paused, "A on the first button resumes")

	# Walk straight out from the middle until the woods stop you.
	for direction in 4:
		var facing := direction * PI / 2.0
		var out := Vector3.FORWARD.rotated(Vector3.UP, facing) * (World.WALK_RADIUS - 1.0)
		player.spawn(main.world.land.on_ground(out.x, out.z) + Vector3.UP * 0.3, facing)
		_stick(JOY_AXIS_LEFT_Y, -1.0)
		await _wait(1.5)
		_stick(JOY_AXIS_LEFT_Y, 0.0)
		var away := Vector2(player.position.x, player.position.z).length()
		var above := player.position.y - _ground(main, player)
		_check(away < World.WALK_RADIUS + 0.5 and above > -0.3, "edge %d holds (%.1f m)" % [direction, away])


## Goes from the first screen to being ready to leave, using only the controller.
func _play_salem(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	_check(screens.is_open and get_tree().paused, "the traveler screen opens first")
	await _press(JOY_BUTTON_A)
	_check(not journey.plays_woman and journey.names[0] == "John", "A switches to playing a man")
	# Names, first with the controller and then with the keyboard.
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	for i in 4:
		screens._show_name(screens._written.left(-1))
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_DPAD_RIGHT)
	await _press(JOY_BUTTON_A)
	screens._writing.call()
	_check(journey.names[0] == "Ab", "letters are picked with the controller (%s)" % journey.names[0])
	for i in 4:
		await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	for i in journey.surname.length():
		await _key(KEY_BACKSPACE, 0)
	for letter in "Eads é":
		await _key(KEY_NONE, letter.unicode_at(0))
	await _key(KEY_ENTER, 0)
	_check(journey.surname == "Eads é", "the family name is typed (%s)" % journey.surname)
	journey.rename(0, "John")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(not screens.is_open and not get_tree().paused, "Begin starts the game")
	_check(player.is_on_floor() or player.velocity.y <= 0.0, "player stands in Salem")
	_check(journey.why_not_leave() != "", "cannot leave without a team")

	await _walk_indoors(main)
	await _talk(main, "tuck")
	_check(screens.is_open and Folk.has_met(journey, "tuck"), "X talks to Mr. Tuck")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	_check(journey.count("oxen") == 2 and journey.money == 10000, "A buys oxen")
	await _press(JOY_BUTTON_DPAD_LEFT)
	await _press(JOY_BUTTON_A)
	_check(journey.count("oxen") == 1 and journey.money == 15000, "D-pad left, then A, sells one back")
	await _press(JOY_BUTTON_START)
	_check(main.get_node("PauseMenu").visible and not screens.visible, "Menu pauses over the shop")
	await _press(JOY_BUTTON_B)
	_check(screens.visible and get_tree().paused, "B goes back to the shop")
	await _press(JOY_BUTTON_B)
	_check(not screens.is_open and not get_tree().paused, "B leaves the shop")

	await _talk(main, "harlan")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	_check(journey.food_pounds() == 200.0, "A buys flour")
	await _press(JOY_BUTTON_B)
	for who in Townsfolk.in_town("salem"):
		await _talk(main, who)
		_check(screens.is_open and Folk.has_met(journey, who), "you can talk to %s" % Townsfolk.FOLK[who]["name"])
		await _press(JOY_BUTTON_B)
	await _press(JOY_BUTTON_Y)
	_check(screens.is_open, "Y opens the journal")
	await _press(JOY_BUTTON_B)
	_check(journey.why_not_leave() == "", "ready to leave")


## Walks from the road through the front door of every open building.
func _walk_indoors(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var land: Land = main.world.land
	Engine.time_scale = 3.0
	for room: Room in main.world.scenery.rooms:
		var start := room.node.transform * Vector3(0, 0, room.size.y * 0.5 + 5.0)
		player.spawn(land.on_ground(start.x, start.z) + Vector3.UP * 0.1, room.node.rotation.y)
		_stick(JOY_AXIS_LEFT_Y, -1.0)
		for i in 60:
			await _wait(0.1)
			var here := room.node.transform.affine_inverse() * player.position
			if here.z < room.size.y * 0.5 - 0.9:
				break
		_stick(JOY_AXIS_LEFT_Y, 0.0)
		await _wait(0.5)
		var above := player.position.y - room.spot(0, 0).y
		_check(room.holds(player.position) and absf(above) < 0.15,
			"you can walk into the %s in %s (%.2f m off the floor)" % [room.kind, main.world.place.title, above])
	Engine.time_scale = 1.0


## Nobody's way through the day may lead through a wall or a counter.
func _check_routes(main: Node3D) -> void:
	var town: Town = main.world.scenery.town
	var space: PhysicsDirectSpaceState3D = main.world.get_world_3d().direct_space_state
	var walls: RID = main.world.scenery._solid.get_rid()
	var bad: Array[String] = []
	var tried := {}
	for who in Townsfolk.in_town(town.id):
		var stops: Array = []
		for slot: Array in Townsfolk.FOLK[who]["day"]:
			stops.append_array(slot[1] + ([slot[1][0]] if slot[1].size() > 1 else []))
		for i in stops.size() - 1:
			if stops[i] == stops[i + 1] or tried.has([stops[i], stops[i + 1]]):
				continue
			tried[[stops[i], stops[i + 1]]] = true
			var from: Vector3 = town._stand(stops[i])[0]
			for point: Array in town.route(stops[i], stops[i + 1]):
				var to: Vector3 = point[0]
				for up: float in [0.62, 1.3]:
					var ray := PhysicsRayQueryParameters3D.create(from + Vector3.UP * up, to + Vector3.UP * up)
					var hit := space.intersect_ray(ray)
					if not hit.is_empty() and hit["rid"] == walls:
						bad.append("%s to %s near %s" % [stops[i], stops[i + 1], hit["position"].snapped(Vector3.ONE * 0.1)])
				from = to
	_check(bad.is_empty() and tried.size() > 20, "every way through %s is clear (%d ways) %s" % [town.id, tried.size(), "\n        ".join(bad)])


func _visit_clifton_forge(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	await _use(main, "Choose your road")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	await _wait(0.5)
	_check(journey.place == "clifton_forge" and journey.day == 4, "the north road reaches Clifton Forge")
	_check(journey.food_pounds() == 160.0, "four days of food are eaten")
	await _press(JOY_BUTTON_A)
	_check_routes(main)
	await _walk_indoors(main)
	for who in Townsfolk.in_town("clifton_forge"):
		await _talk(main, who)
		_check(screens.is_open and Folk.has_met(journey, who), "you can talk to %s" % Townsfolk.FOLK[who]["name"])
		await _press(JOY_BUTTON_B)
	await _use(main, "Look over the river flat")
	_check(screens.is_open, "Look over the river flat")
	await _press(JOY_BUTTON_B)
	var money := journey.money
	await _talk(main, "teague")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_DPAD_LEFT)
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_B)
	_check(journey.money == money + 300, "the ironworks pays more for flour")

	var land: Land = main.world.land
	var bank := land.river_x(20.0) - land.place.river_width * 0.5 - 5.0
	player.spawn(land.on_ground(bank, 20.0) + Vector3.UP * 0.2, -PI / 2.0)
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(6.0)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	var depth := land.water_depth(player.position.x, player.position.z)
	_check(depth > 0.1 and depth < 1.0, "you can wade in but not across (%.1f m deep)" % depth)

	var bridge_z := CliftonForge.BRIDGE_Z
	var facing := land.heading(bridge_z) - PI / 2.0
	var near_end := land.by_road(bridge_z, land.place.river_offset)
	near_end -= Vector3.FORWARD.rotated(Vector3.UP, facing) * 17.5
	player.spawn(land.on_ground(near_end.x, near_end.z) + Vector3.UP * 0.3, facing)
	Engine.time_scale = 3.0
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(14.0)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	Engine.time_scale = 1.0
	var over := player.position.x - land.river_x(player.position.z)
	_check(over > land.place.river_width * 0.5 + 3.0, "the bridge takes you across (%.1f m past the middle)" % over)
	await _use(main, "Look along the river path")
	_check(screens.is_open, "the river path is on the far bank")
	await _press(JOY_BUTTON_B)

	await _use(main, "Choose your road")
	await _pick(main, "South to Salem")
	await _pick(main, "Quick travel")
	await _wait(0.5)
	await _press(JOY_BUTTON_A)
	_check(journey.place == "salem" and journey.day == 8, "the road south goes back to Salem")


## The same journey always has the same country, whichever end you come from.
func _check_country() -> void:
	var there := Route.start("salem", "clifton_forge", false)
	var back := Route.start("clifton_forge", "salem", false)
	var kinds := {}
	for leg in Route.DAYS:
		there["leg"] = leg
		back["leg"] = Route.DAYS - 1 - leg
		var one := Route.country(1849, there, 0)
		var other := Route.country(1849, back, 0)
		kinds[one.kind] = true
		var land := Land.new(one)
		var turned := Land.new(other)
		var worst := 0.0
		for i in 60:
			var x := -75.0 + i * 2.5
			var z := -600.0 + i * 21.0
			worst = maxf(worst, absf(land.height(x, z) - turned.height(-x, -z)))
			worst = maxf(worst, absf(land.forest_edge(z) - turned.forest_edge(-z)))
		_check(worst < 0.01, "%s is the same from both ends (%.4f m)" % [one.kind, worst])
		_check(Route.miles_today(there) == Route.miles_today(back), "and as long")
		for z in range(-640, 641, 20):
			var deep := land.water_depth(land.road_x(z), z)
			if deep > 0.6:
				_check(false, "the road is under %.1f m of water at %d in %s" % [deep, z, one.kind])
	_check(kinds.size() == Route.DAYS, "every day's road is a different sort of country")
	there["leg"] = 0
	_check(Route.miles_left(there) == 50, "50 miles to Clifton Forge")
	var same := Land.new(Route.country(1849, there, 0))
	var new := Land.new(Route.country(1850, there, 0))
	_check(absf(same.height(10.0, 40.0) - new.height(10.0, 40.0)) > 0.001, "a new journey has new country")


func _learn_to_ride(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var journey: Journey = main.journey
	var riding: Riding = main.riding
	_check(journey.buy("saddle_horse", "livery") == "" and journey.buy("saddle_horse", "livery") != "", "the livery sells one saddle horse")
	await _wait(0.2)
	await _use(main, "Ride the horse")
	_check(riding.is_up() and player.steed.kind == "saddle_horse", "X gets you up on the horse")
	await _wait(0.5)
	_check(player.camera.global_position.y - player.global_position.y > 2.2, "you sit higher than you stand")
	player.spawn(main.world.land.by_road(60.0, 0.0) + Vector3.UP * 0.1, 0.0)
	var start := player.position
	_stick(JOY_AXIS_LEFT_Y, -0.55)
	await _wait(2.0)
	var walked := player.steed.speed
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(2.0)
	var trotted := player.steed.speed
	await _press(JOY_BUTTON_LEFT_STICK)
	await _wait(2.5)
	_check(walked > 1.0 and trotted > walked + 1.5 and player.steed.speed > trotted + 3.0, "it walks, trots and runs (%.1f, %.1f, %.1f)" % [walked, trotted, player.steed.speed])
	await _press(JOY_BUTTON_A)
	await _wait(0.2)
	_check(player.position.y > _ground(main, player) + 0.6, "A jumps the horse")
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	await _wait(2.5)
	_check(player.steed.speed < 0.1 and _flat_distance(start, player.position) > 20.0, "it stops when you let go")
	var facing: float = player.steed.heading
	player.yaw = wrapf(facing + 1.4, -PI, PI)
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(1.6)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	_check(absf(wrapf(player.steed.heading - facing - 1.4, -PI, PI)) < 0.3, "it turns to go where you look")
	player.steed.wind = 0.01
	player.steed.breathe(true, 2.0)
	_check(player.steed.blown, "it cannot run for ever")
	await _press(JOY_BUTTON_B)
	await _wait(0.4)
	_check(not riding.is_up() and riding.steed != null and player.is_on_floor(), "B gets you down beside it")
	_check(player.position.distance_to(riding.steed.position) < 3.0, "and it waits for you")
	await _use(main, "See to the wagon")
	await _pick(main, "Ride one of the oxen")
	_check(riding.is_up() and player.steed.kind == "oxen" and not main.wagon.can_pull(), "you can ride an ox, and then the wagon has no pair")
	await _use(main, "See to the wagon")
	await _pick(main, "Put the ox back")
	_check(not riding.is_up() and main.wagon.can_pull() and riding.steed.kind == "saddle_horse", "the ox goes back to the team")


func _ride_to_clifton_forge(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	# Riding out along the street opens the same choice as the signpost.
	player.spawn(main.world.land.by_road(-(World.WALK_RADIUS - 2.0), 0.0) + Vector3.UP * 0.1, 0.0)
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(1.2)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	_check(screens.is_open and _reading(main).contains("Salem"), "the end of the street is a way out")
	await _pick(main, "North to Clifton Forge")
	await _pick(main, "Take the road yourself")
	await _wait(0.5)
	var day := journey.day
	_check(journey.place == "country" and main.riding.is_up() and player.is_on_floor(), "you ride out into the country")
	var wagon: Wagon = main.wagon
	var began := wagon.z
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	Engine.time_scale = 4.0
	await _wait(12.0)
	_check(began - wagon.z > 10.0, "the wagon follows by itself (%.0f m)" % (began - wagon.z))
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	Engine.time_scale = 1.0
	await _use(main, "See to the wagon")
	await _pick(main, "Climb up and ride")
	began = wagon.z
	await _wait(3.0)
	_check(player.riding and began - wagon.z > 2.0 and player.position.distance_to(wagon.seat()) < 0.5, "you can sit up on the wagon")
	await _press(JOY_BUTTON_B)
	await _wait(0.4)
	_check(not player.riding and player.is_on_floor(), "and climb down")

	# Every day's road can be ridden from one end to the other.
	for leg in Route.DAYS:
		await _ride_the_road(main)
		if leg == Route.DAYS - 1:
			break
		_check(screens.is_open and journey.day == day + leg + 1 and _reading(main).contains("Camp"), "day %d ends in camp" % (leg + 1))
		if leg == 0:
			await _press(JOY_BUTTON_B)
			main._go_hunting()
			if main.hunt != null:
				main._end_hunt(wagon.z)
			_check(main._camped and main.wagon.nose_z() < -500.0, "camp is still there after a hunt")
			main.riding.get_up("saddle_horse")
			await _use(main, "Break camp and go on")
		else:
			await _press(JOY_BUTTON_A)
		_check(journey.ride["leg"] == leg + 1 and journey.place == "country", "the road goes on")
	_check(journey.place == "clifton_forge" and journey.day == day + 4, "the fourth day ends in Clifton Forge")
	await _press(JOY_BUTTON_A)
	_check(main.riding.is_up(), "still in the saddle")

	await _use(main, "Choose your road")
	await _pick(main, "South to Salem")
	await _pick(main, "Take the road yourself")
	main.save()
	var title: String = main.world.place.title
	main.load_from(SaveGame.read())
	await _wait(0.3)
	journey = main.journey
	_check(main.world.place.title == title and main.riding.is_up(), "a ride is saved where it began: " + title)
	_check(not screens.is_open, "nothing is in the way")
	player.spawn(main.world.land.by_road(main.world.place.long - 1.0, 0.0) + Vector3.UP * 0.1, PI)
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(1.0)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	await _pick(main, "Turn back")
	_check(journey.place == "clifton_forge", "you can turn back")
	main._set_out("salem")
	await _press(JOY_BUTTON_Y)
	await _pick(main, "Quick travel")
	if not _reading(main).contains("Salem"):
		screens.close()
	_check(journey.place == "salem", "the journal skips the rest of the road")
	screens.close()
	_check(not main._been().has("valley"), "you have not been to the valley")


## Trots and runs along the road by itself, steering by looking ahead.
func _ride_the_road(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var land: Land = main.world.land
	if not main.riding.is_up():
		main.riding.get_up("saddle_horse")
	# From in front of the wagon, where a day begins.
	player.spawn(land.by_road(minf(player.position.z, main.wagon.nose_z() - 5.0), 0.0) + Vector3.UP * 0.1, 0.0)
	Engine.time_scale = 5.0
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	var stuck := 0
	var last := player.position.z
	var lowest := 0.0
	for i in 700:
		if screens.is_open:
			break
		var to := land.by_road(player.position.z - 9.0, 0.0) - player.position
		player.yaw = atan2(-to.x, -to.z)
		if i % 20 == 0:
			_button(JOY_BUTTON_LEFT_STICK, true)
		elif i % 20 == 2:
			_button(JOY_BUTTON_LEFT_STICK, false)
		await _wait(0.25)
		stuck = stuck + 1 if last - player.position.z < 0.1 and not screens.is_open else 0
		last = player.position.z
		lowest = minf(lowest, player.position.y - land.height(player.position.x, player.position.z))
		if stuck > 12:
			break
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	Engine.time_scale = 1.0
	_check(stuck <= 12 and lowest > -0.6, "%s can be ridden all the way (%.2f m)" % [main.world.place.kind if screens.is_open else "stuck at %.0f:" % last, lowest])


## Visits a town from a home of your own, and gets back the same day.
func _ride_from_home(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	main.start_over(1849)
	screens.close()
	var journey: Journey = main.journey
	journey.buy("oxen", "livery")
	journey.buy("flour", "store")
	main.enter("valley")
	screens.close()
	main._settle(main._sites[1])
	await _pick(main, "Get to work")
	var home: Homestead = main.homestead
	home.hour = Almanac.sunrise(journey.day)
	_check(not main.riding.is_up() and main.at_home(), "at home on foot")
	await _use(main, "See to the wagon")
	await _pick(main, "Ride out")
	await _pick(main, "To a town")
	await _pick(main, "Ride to Salem")
	await _wait(0.4)
	_check(journey.place == "country" and player.steed.kind == "oxen" and main.wagon == null, "an ox will do to ride to Salem")
	var hour := home.hour
	player.spawn(main.world.land.by_road(-(main.world.place.long - 30.0), 0.0) + Vector3.UP * 0.1, 0.0)
	_stick(JOY_AXIS_LEFT_Y, -1.0)
	await _wait(5.0)
	_stick(JOY_AXIS_LEFT_Y, 0.0)
	_check(journey.place == "salem" and home.hour > hour + 1.4 and journey.home != null, "you reach Salem the same day")
	await _talk(main, "tuck")
	_check(screens.is_open, "and can talk to people there")
	screens.close()
	journey.money += 6000
	journey.buy("saddle_horse", "livery")
	main.save()
	main.load_from(SaveGame.read())
	await _wait(0.3)
	journey = main.journey
	home = main.homestead
	_check(journey.place == "salem" and home != null and not main.at_home(), "a visit is saved")
	await _use(main, "Choose your road")
	await _pick(main, "Quick travel home")
	await _wait(0.4)
	_check(main.at_home() and main.riding.is_up() and player.is_on_floor(), "you ride in at your own gate")
	await _press(JOY_BUTTON_B)
	await _wait(0.3)
	_check(not main.riding.is_up(), "and get down")
	await _use(main, "See to the wagon")
	_check(screens.is_open, "everything is where you left it")
	screens.close()
	main._sleep(false)
	await _pick(main, "Get up")
	home.hour = Almanac.sunset(journey.day)
	main._ride_from_here()
	await _pick(main, "Quick travel to Clifton Forge")
	_check(main.at_home() and _reading(main).contains("too late"), "nobody sets out in the dark")
	screens.close()


func _lead_to_camp(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	main.enter("great_road")
	await _wait(0.5)
	var wagon: Wagon = main.wagon
	var land: Land = main.world.land
	var start := wagon.z
	var miles: int = main.journey.miles
	# Walks ahead of the team the way a player would, a few meters at a time.
	Engine.time_scale = 4.0
	for i in 400:
		if screens.is_open:
			break
		var z := maxf(wagon.nose_z() - 6.0, -160.0)
		player.spawn(land.by_road(z, 0.0) + Vector3.UP * 0.1, 0.0)
		await _wait(0.5)
	Engine.time_scale = 1.0
	_check(start - wagon.z > 150.0, "the wagon follows you (%.0f m)" % (start - wagon.z))
	_check(screens.is_open and main.journey.miles == miles + 12, "the day ends at camp")
	await _press(JOY_BUTTON_B)
	_check(not screens.is_open, "you can walk around camp")
	await _use(main, "Break camp and go on")
	_check(main.journey.place == "alleghany", "breaking camp goes on to the mountain")


## Climbs once with care, then again without any, to see both ends of it.
func _climb_mountain(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	var land: Land = main.world.land
	var wagon: Wagon = main.wagon
	_check(land.height(land.road_x(-120.0), -120.0) > land.height(land.road_x(120.0), 120.0) + 20.0, "the road climbs")
	await _use(main, "Talk to the teamster")
	_check(screens.is_open, "the teamster gives advice")
	await _press(JOY_BUTTON_B)

	while journey.load_pounds() < journey.can_haul() * 0.5:
		journey.stock["flour"] += 1
	var stops := 0
	Engine.time_scale = 4.0
	var resting := false
	for i in 500:
		if screens.is_open or wagon.rolling:
			break
		if not resting and wagon.breath < 0.3:
			resting = true
			stops += 1
		elif wagon.breath > 0.95:
			resting = false
		var z := maxf(wagon.nose_z() - (1.0 if resting else 6.0), -160.0)
		player.spawn(land.by_road(z, 0.0) + Vector3.UP * 0.1, 0.0)
		await _wait(0.5)
	Engine.time_scale = 1.0
	_check(screens.is_open and stops >= 1 and stops <= 4, "resting gets you to the top (%d stops)" % stops)
	await _press(JOY_BUTTON_B)

	journey.stock["wheel"] = 1
	while journey.load_pounds() < journey.can_haul():
		journey.stock["flour"] += 1
	main.enter("alleghany")
	await _wait(0.3)
	await _push_until_rolling(main)
	_check(main.wagon.rolling, "a heavy wagon rolls back if you never rest")
	await _press(JOY_BUTTON_X)
	_check(not main.wagon.rolling, "X chocks the wheels")
	await _press(JOY_BUTTON_X)
	_check(screens.is_open, "X at the wagon offers a rest")
	await _press(JOY_BUTTON_A)
	_check(main.wagon.breath > 0.9 and journey.hours == 1, "resting takes an hour")

	await _push_until_rolling(main)
	player.spawn(main.world.land.by_road(-140.0, 0.0) + Vector3.UP * 0.1, 0.0)
	Engine.time_scale = 4.0
	await _wait(18.0)
	Engine.time_scale = 1.0
	_check(screens.is_open and journey.count("wheel") == 0, "a runaway breaks a wheel and uses the spare")
	await _press(JOY_BUTTON_A)
	var day := journey.day
	_check(journey.mend_wheel().contains("no spare") and journey.day == day + 2, "no spare costs two days")


## Crosses by each way in turn, and checks what each one costs.
func _cross_river(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	journey.money = 5000
	journey.stock["flour"] = 2
	journey.stock["bacon"] = 0

	journey.river_stage = 0
	main._go_down()
	_check(journey.place == "new_river", "the road goes down to the river")
	await _press(JOY_BUTTON_A)
	await _wait(0.3)
	await _lead_wagon(main, 88.0)
	_check(main.wagon.nose_z() > 85.0, "the team waits for you to choose")
	await _use(main, "Talk to the toll keeper")
	await _press(JOY_BUTTON_A)
	_check(journey.money == 5000 - 300 - 100 * journey.team_pairs(), "the bridge takes a toll")
	await _lead_wagon(main, -100.0)
	_check(screens.is_open and main._camped, "the bridge takes the wagon over")
	await _press(JOY_BUTTON_A)

	journey.river_stage = 1
	journey.stock["flour"] = 8
	main.enter("new_river")
	await _wait(0.3)
	var money := journey.money
	main._take_ford()
	await _lead_wagon(main, -100.0)
	_check(main.wagon.held, "a heavy wagon bogs down in the ford")
	player.spawn(
		main.world.land.on_ground(main.wagon.path_x(main.wagon.z) - 2.4, main.wagon.z) + Vector3.UP * 0.1,
		-PI / 2.0
	)
	await _wait(0.2)
	await _press(JOY_BUTTON_X)
	_check(screens.is_open, "X at the wagon offers ways out")
	screens.close()
	while journey.load_pounds() > journey.can_haul() * 0.5:
		var before := journey.load_pounds()
		journey.leave_behind("flour")
		journey.leave_behind("wheel")
		if journey.load_pounds() == before:
			break
	await _lead_wagon(main, -100.0)
	_check(screens.is_open and journey.money == money, "a lighter wagon fords the river for nothing")
	await _press(JOY_BUTTON_A)

	journey.river_stage = 2
	journey.stock["flour"] = 8
	main.enter("new_river")
	await _wait(0.3)
	var food := journey.food_pounds()
	main._take_float()
	await _press(JOY_BUTTON_A)
	Engine.time_scale = 4.0
	for i in 200:
		if not main.wagon.floating:
			break
		await _wait(0.5)
	await _wait(1.0)
	Engine.time_scale = 1.0
	_check(not main.wagon.floating and not player.riding, "the wagon floats across")
	_check(player.is_on_floor() and player.position.z < -40.0, "you stand on the far bank")
	_check(journey.food_pounds() < food - 100.0, "fast water ruins some food")
	await _lead_wagon(main, -100.0)
	_check(screens.is_open, "the floated wagon gets back to the road")
	await _press(JOY_BUTTON_A)
	_check(journey.place == "valley", "the road goes on to the valley")
	await _press(JOY_BUTTON_A)


## Looks over a site, buys it, and goes back to choose again.
func _find_home(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	var site: HomeSite = main._sites[1]
	for prompt: String in ["Dig into the soil", "Taste the water", "Look around for signs"]:
		await _use(main, prompt)
		_check(screens.is_open, prompt)
		await _press(JOY_BUTTON_B)
	_check(main._sites[2].known.size() == 6, "looking a site over tells you all about it")
	journey.money = 0
	await _use(main, site.title)
	_check(screens.is_open, "the site can be chosen")
	await _press(JOY_BUTTON_A)
	_check(journey.money > 0 and screens.is_open, "with no money, a pair of animals goes toward it")
	await _press(JOY_BUTTON_A)
	await _wait(0.4)
	_check(journey.home == site and main.homestead != null, "buying it makes it yours (%s)" % journey.date_text())
	await _press(JOY_BUTTON_A)
	_check(not screens.is_open and player.is_on_floor(), "you start work beside the wagon")
	main._choose_again()
	await _wait(0.4)
	journey = main.journey
	_check(journey.home == null and main.homestead == null, "you can go back and choose again")


func _settle_in_clifton_forge(main: Node3D) -> void:
	var screens: Screens = main.get_node("Screens")
	main.start_over(1849)
	main.enter("clifton_forge")
	screens.close()
	await _wait(0.3)
	await _talk(main, "williamson")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	await _wait(0.4)
	_check(main.journey.home != null and main.journey.money <= 14500, "you can settle in Clifton Forge")
	await _press(JOY_BUTTON_A)
	_check(not screens.is_open, "you can walk around Clifton Forge as a neighbor")
	_check(not _reachable(main, "Fell this tree").is_empty(), "there are trees to fell in Clifton Forge")
	await _finish_cabin(main)
	await _walk_indoors(main)


## Gathers, builds, crafts, farms and sleeps through the seasons with the
## controller, on the creek bottom.
func _live_a_year(main: Node3D) -> void:
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	for i in 5:
		journey.buy("flour", "store")
	journey.buy("powder", "store")
	main.enter("valley")
	main._settle(main._sites[0])
	await _wait(0.3)
	await _press(JOY_BUTTON_A)
	var home: Homestead = main.homestead
	await _use(main, "Fell this tree")
	_check(home.logs == 4 and home.felled.size() == 1, "X fells a tree for logs")
	await _use(main, "Gather stone")
	_check(home.stone == 3, "X gathers stone")
	_check(home.hour > Almanac.sunrise(journey.day) + 1.4, "work takes daylight")
	home.hour = Almanac.sunset(journey.day)
	var before := home.logs
	await _use(main, "Fell this tree")
	_check(home.logs == before, "no work after dark")
	await _use(main, "See to the wagon")
	await _press(JOY_BUTTON_A)
	_check(screens.is_open, "you can sleep in the wagon")
	var day := journey.day
	await _press(JOY_BUTTON_A)
	_check(journey.day == day + 7 and home.weeks == 1, "a week goes by")
	await _press(JOY_BUTTON_A)

	await _finish_cabin(main)
	await _walk_indoors(main)
	home.logs = 4
	await _use(main, "Make something at the bench")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	_check(home.made.has("maul") and not screens.is_open, "the bench makes a maul")
	var wood := home.wood
	await _use(main, "Split firewood")
	_check(home.wood == wood + 4, "the maul splits more wood")
	home.hour = Almanac.sunrise(journey.day)
	await _use(main, "Sleep")
	_check(screens.is_open, "X at the bed")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(home.weeks >= 2, "a month can go by at once (%d weeks here)" % home.weeks)
	await _press(JOY_BUTTON_A)

	# On to planting time.
	while Almanac.day_of_year(journey.day) < 200:
		Balance.live_a_day(home)
	main._wake_up()
	for i in Homestead.STRIPS:
		home.strips[i] = {"ground": Homestead.Ground.SOD, "grown": 0.0, "weeds": 0.0, "harm": 0.0}
	home.hour = Almanac.sunrise(journey.day)
	main.world.scenery.homeplace.refresh()
	journey.stock["corn"] = 0
	journey.stock["seed_corn"] = 0
	home.seed.clear()
	home.strips[0]["ground"] = Homestead.Ground.PLOWED
	_check(home.why_not("plant").contains("seed"), "nothing is planted without seed")
	home.strips[0]["ground"] = Homestead.Ground.SOD
	_check(journey.buy("seed_corn", "farm") == "", "the store sells seed corn")
	if home.why_not("plow") == "":
		await _use(main, "Plow this strip")
	else:
		home.strips[Homestead.STRIPS - 1]["ground"] = Homestead.Ground.PLOWED
		main.world.scenery.homeplace.refresh()
	_check(home.strips.any(func(s: Dictionary) -> bool: return s["ground"] == Homestead.Ground.PLOWED), "X plows a strip")
	await _use(main, "Plant this strip")
	_check(home.strips.any(func(s: Dictionary) -> bool: return s["ground"] == Homestead.Ground.PLANTED), "X plants it")
	_check(journey.count("seed_corn") == 0 and home.seed["corn"] == 2, "a bag of seed plants three strips")
	for strip in home.strips:
		if strip["ground"] == Homestead.Ground.PLANTED:
			strip["grown"] = 1.0
	main.world.scenery.homeplace.refresh()
	var corn := journey.count("corn")
	await _use(main, "Harvest the corn")
	_check(journey.count("corn") > corn, "X brings in the corn")
	for what: String in ["fence", "barn"]:
		while not home.is_built(what):
			home.logs = 20
			home.stone = 20
			home.hour = Almanac.sunrise(journey.day)
			var title: String = home.next_stage(what)[0]
			await _use(main, title)
			_check(screens.is_open, title)
			await _press(JOY_BUTTON_A)
	await _walk_indoors(main)
	journey.lost.clear()
	home.ill[2] = "flux"
	journey.stock["laudanum"] = 1
	main.world.scenery.homeplace.refresh()
	await _use(main, "See to the family")
	await _press(JOY_BUTTON_A)
	_check(home.dosed[2] and journey.count("laudanum") == 0, "medicine is given at the hearth")
	screens.close()
	home.hour = Almanac.sunrise(journey.day)
	await _use(main, "See to the wagon")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(screens.is_open, "the wagon goes to the store")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	journey.stock["corn"] = 3
	var money := journey.money
	for i in journey.sold_at("farm").size():
		if journey.sold_at("farm")[i]["id"] == "corn":
			for down in i:
				await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_DPAD_LEFT)
	await _press(JOY_BUTTON_A)
	_check(journey.money == money + 50, "corn sells at the store")
	await _press(JOY_BUTTON_B)
	await _press(JOY_BUTTON_B)
	_check(not screens.is_open, "B goes home from the store")
	await _grow_house_and_family(main)


## Builds on to the cabin until it is a farmhouse, and fills it.
func _grow_house_and_family(main: Node3D) -> void:
	var screens: Screens = main.get_node("Screens")
	var home: Homestead = main.homestead
	var journey: Journey = main.journey
	home.ill.fill("")
	for what: String in ["room", "farmhouse"]:
		while not home.is_built(what):
			home.logs = 24
			home.stone = 24
			home.hour = Almanac.sunrise(journey.day)
			if home.next_stage(what).size() > 5:
				_check(home.why_not(what).contains("glass"), "a farmhouse needs glass from the store")
				journey.stock["fittings"] = 1
			var title: String = home.next_stage(what)[0]
			await _use(main, title)
			_check(screens.is_open, title)
			await _press(JOY_BUTTON_A)
		await _walk_indoors(main)
		for prompt: String in ["Sleep", "See to the family", "Split firewood", "Make something at the bench"]:
			_check(main.world.spots.any(func(s: Spot) -> bool: return s.prompt == prompt), "still there: %s" % prompt)
	_check(home.sleeps() == 14 and home.quality("shelter") == 2, "the farmhouse is big and warm")

	var mother := 0 if journey.plays_woman else 1
	home.hope(mother, true)
	var before := journey.names.size()
	for week in 200:
		if not home.unnamed.is_empty():
			break
		home.asking = {}
		home.wood = 60
		journey.stock["flour"] = 20
		home.health.fill(90.0)
		home.ill.fill("")
		home.sleep()
	_check(journey.names.size() == before + 1 and journey.age(before) == 0, "a child is born")
	main._wake_up()
	main._after_news()
	_check(screens.is_open and screens._writing.is_valid(), "you are asked for the baby's name")
	for i in 20:
		await _key(KEY_BACKSPACE, 0)
	for letter in "Wren":
		await _key(KEY_NONE, letter.unicode_at(0))
	await _key(KEY_ENTER, 0)
	_check(journey.names[before] == "Wren" and not screens.is_open, "the baby is called Wren")
	_check(journey.mouths() < journey.living(), "a baby eats no bread")

	journey.kin[2]["born"] = journey.day - 19 * 365
	for i in 3:
		_check(home.why_not("call") == "" or home.snow > 0.7, "you can go calling")
		home.hour = Almanac.sunrise(journey.day)
		home.work("call", 2)
		_check(home.why_not("call") != "", "once a week is enough")
		home.called = false
	_check(home.asking.get("kind", "") == "match", "three calls make a match")
	main._after_news()
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	var last := journey.names.size() - 1
	_check(journey.married_to(2) == last and journey.married_to(last) == 2, "%s marries %s" % [journey.names[2], journey.names[last]])
	_check(home.health.size() == journey.names.size() and home.ill.size() == journey.names.size(), "everyone is looked after")
	journey.day += 10 * 365
	_check(journey.age(before) == 10, "children grow up")
	journey.day -= 10 * 365
	home.asking = {"kind": "child", "name": "Ann", "woman": true, "age": 6, "looks": 3}
	home.answer(true)
	_check(journey.names[-1] == "Ann" and journey.age(journey.names.size() - 1) == 6, "a child with nowhere to go comes to stay")
	journey.lose(last)
	_check(journey.married_to(2) == -1 and not home.can_court(2), "a widow mourns first")
	main.world.scenery.homeplace.refresh()
	screens.close()

	# Winter wheat goes in one fall and comes in the next summer.
	journey.day = 365 * 6 + 355
	home.strips[0] = {"ground": Homestead.Ground.PLOWED, "grown": 0.0, "weeds": 0.0, "harm": 0.0}
	journey.stock["seed_wheat"] = 1
	home.crop_choice = "wheat"
	home.hour = Almanac.sunrise(journey.day)
	_check(home.why_not("plant") == "", "wheat is sown in fall")
	home.work("plant", 0)
	var weeks := 0
	while home.strip_job(0) != "harvest" and weeks < 60:
		home._grow()
		journey.day += 7
		weeks += 1
	var at := Almanac.day_of_year(journey.day)
	_check(at > 225 and at < 300, "wheat is ripe by early summer (day %d)" % at)
	home.work("harvest", 0)
	_check(journey.count("wheat") >= 1, "wheat comes in")


## Builds the cabin stage by stage, handing over the logs and stone.
func _finish_cabin(main: Node3D) -> void:
	var screens: Screens = main.get_node("Screens")
	var home: Homestead = main.homestead
	while not home.is_built("cabin"):
		home.logs = maxi(home.logs, 8)
		home.stone = maxi(home.stone, 12)
		home.hour = Almanac.sunrise(home.journey.day)
		var title: String = home.next_stage("cabin")[0]
		var stage: int = home.built["cabin"]
		await _use(main, title)
		_check(home.built["cabin"] == stage + 1 and screens.is_open, title)
		await _press(JOY_BUTTON_A)


## What is saved must come back the same.
func _load_it_again(main: Node3D) -> void:
	main.save()
	var journey: Dictionary = main.journey.to_save()
	var home: Dictionary = main.homestead.to_save()
	main.start_over(1850)
	var kept := SaveGame.read()
	_check(kept["journey"]["land_seed"] == 1850, "a new journey replaces the save")
	SaveGame.write({"journey": journey, "home": home, "sites": [], "before_home": main.journey.to_save()})
	main.load_from(SaveGame.read())
	await _wait(0.3)
	_check(main.journey.to_save() == journey, "the journey comes back as it was")
	_check(main.homestead.to_save() == home, "so does the homestead")
	_check(main.world.scenery.homeplace != null, "you are home again")
	var old := home.duplicate(true)
	for key: String in ["seed", "crop_choice", "visits", "called", "hoping", "due", "unnamed", "asking", "last_child_asked"]:
		old.erase(key)
	for key: String in ["hearth", "straw", "ablaze", "doused", "struck_on"]:
		old.erase(key)
	for key: String in ["windbreak", "smokehouse", "cellar"]:
		old["built"].erase(key)
	old["built"].erase("room")
	old["built"].erase("farmhouse")
	var older := journey.duplicate(true)
	for key: String in ["surname", "heat", "wet", "sticks", "shots", "strikes", "strain"]:
		older.erase(key)
	older.erase("kin")
	older["names"] = ["Martha", "John", "Lucy", "Samuel"]
	older["lost"] = []
	for key: String in ["health", "ill", "dosed"]:
		old[key] = old[key].slice(0, 4)
	var kept_on := Homestead.from_save(Journey.from_save(older), old)
	kept_on.sleep()
	_check(kept_on.has_seed("corn") and kept_on.journey.surname != "", "a journey saved by the last version still loads")
	var one := Homestead.from_save(Journey.from_save(journey), home)
	var two := Homestead.from_save(Journey.from_save(journey), home)
	for i in 12:
		one.sleep()
		two.sleep()
	_check(one.to_save() == two.to_save(), "a loaded game goes on just as it would have")
	var file := FileAccess.open(SaveGame.path, FileAccess.WRITE)
	file.store_string("not a save")
	file.close()
	_check(SaveGame.read().is_empty(), "a damaged save is ignored")


func _check_almanac() -> void:
	_check(Almanac.season(0) == "Fall" and Almanac.season(70) == "Winter" and Almanac.season(200) == "Spring"
		and Almanac.season(280) == "Summer" and Almanac.season(365) == "Fall", "the seasons turn")
	_check(Almanac.light_hours(81) < 10.0 and Almanac.light_hours(263) > 14.0, "winter days are short")
	var snowy := 0
	for land_seed in 100:
		for week in range(9, 22):
			if Almanac.weather(land_seed, week * 7) in ["snow", "blizzard"]:
				snowy += 1
				break
	_check(snowy >= 90, "nearly every winter has snow (%d of 100)" % snowy)
	var hot := 0
	for land_seed in 100:
		hot += int(Almanac.weather(land_seed, 280) == "snow")
	_check(hot == 0, "it never snows in July")


## Lives on every site of many lands, once with care and once without.
func _check_many_lands() -> void:
	var ready := Balance.live_everywhere(true)
	var poor := Balance.live_everywhere(false)
	print("        with care %s\n        without %s" % [ready, poor])
	_check(ready["best"].min() >= Balance.LANDS / 12, "each kind of site is sometimes the best one")
	_check(ready["safe"].min() >= Balance.LANDS * 0.8, "good work sees you through the year")
	_check(poor["safe"].max() < Balance.LANDS * 0.6, "a poor outfit and no care make it much harder")


## Gathers sticks at camp, lights a fire with the flint, and gets warm.
func _light_fires(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	main.enter("great_road")
	await _wait(0.3)
	main.wagon.z = -140.0
	main._camped = true
	main._make_camp()
	await _press(JOY_BUTTON_B)
	await _use(main, "Gather dry sticks")
	_check(journey.sticks == 3, "X gathers dry sticks")
	await _press(JOY_BUTTON_DPAD_DOWN)
	var camping: Camping = main.outdoors.camping
	_check(camping.fires.size() == 1 and journey.sticks == 0, "D-pad down lays a fire")
	for i in 60:
		if camping.any_lit():
			break
		await _press(JOY_BUTTON_X)
	_check(camping.any_lit(), "the flint lights it (%d strikes)" % journey.strikes)
	journey.heat = 0.4
	journey.wet = 0.5
	Engine.time_scale = 8.0
	await _wait(40.0)
	_check(journey.heat > 0.8 and journey.wet < 0.2, "the fire warms and dries you")
	Engine.time_scale = 1.0
	journey.strain = 6.0
	await _use(main, "Break camp and go on")
	_check(journey.place == "alleghany" and journey.strain == 3.0, "a night by the fire does everyone good")
	main._make_camp()
	screens.close()
	journey.day = 80
	main._break_camp()
	_check(journey.strain > 8.0, "a cold night with no fire does harm")
	screens.close()
	camping = main.outdoors.camping
	journey.sticks = 3
	camping.lay(player.position)
	while not camping.any_lit():
		camping._strike(camping.fires[0])
	camping.sky = "downpour"
	camping.fires[0].left = 1.0
	camping._process(0.5)
	_check(not camping.any_lit(), "heavy rain puts a fire out")


## Goes into the woods from camp, creeps up on a deer and brings it down.
func _hunt(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	main.enter("great_road")
	await _wait(0.3)
	main.wagon.z = -140.0
	main._camped = true
	journey.stock["powder"] = 1
	journey.shots = 0
	main._make_camp()
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	await _wait(0.5)
	var hunt: Hunt = main.hunt
	_check(hunt != null and not screens.is_open, "you can hunt from camp")
	var deer := hunt.animals.filter(func(one: Animal) -> bool: return one.kind == "deer")
	_check(deer.size() >= 2, "there are deer about (%d)" % deer.size())
	await _press(JOY_BUTTON_B)
	_check(player.crouching, "B crouches")
	var slow := player.noise()
	_check(slow < 0.05, "a still hunter makes no noise")
	var one: Animal = deer[0]
	var twin: Animal = deer[1]
	twin.global_position = player.position + Vector3(0, 0, 9)
	for i in 200:
		twin.live(0.05, player.position, 1.0, 0.0)
	_check(twin.mood == Animal.Mood.RUNNING, "a deer runs from noise close by")
	# Stand it side on, twenty meters off, with nothing between.
	var at := _open_ground(main, 20.0)
	player.spawn(at + Vector3.UP * 0.1, 0.0)
	for other in hunt.animals:
		if other != one:
			other.process_mode = Node.PROCESS_MODE_DISABLED
	one.global_position = main.world.land.on_ground(at.x, at.z - 20.0)
	one.rotation.y = PI / 2.0
	one._turn_to = PI / 2.0
	one.mood = Animal.Mood.GRAZING
	one._until = 99.0
	_stick(JOY_AXIS_TRIGGER_LEFT, 1.0)
	await _wait(0.6)
	_check(hunt.rifle.aim > 0.95, "the left trigger aims")
	var chest := one.global_position + Vector3.UP * 0.95 - one.global_basis.z * 0.2
	# Holds the sights on it, sway and all.
	for i in 40:
		var out := -hunt.rifle._body.global_basis.z
		var want := (chest - player.camera.global_position).normalized()
		player.yaw += atan2(-want.x, -want.z) - atan2(-out.x, -out.z)
		player.pitch += asin(want.y) - asin(out.y)
		await _wait(0.02)
	_stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(0.05)
	_stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	_stick(JOY_AXIS_TRIGGER_LEFT, 0.0)
	_check(journey.powder_shots() == 24 and hunt.rifle.loading > 6.0, "a shot uses powder, and loading is slow")
	for i in 40:
		if one.mood == Animal.Mood.DOWN:
			break
		await _wait(0.2)
	_check(one.mood == Animal.Mood.DOWN, "a true shot brings it down")
	await _use(main, "Dress the deer")
	_check(journey.count("venison") >= 3, "dressing it gives venison")
	await _use(main, "Go back to camp")
	await _wait(0.3)
	_check(main.hunt == null and journey.place == "great_road" and main.wagon.z == -140.0, "you walk back to camp")
	_check(not _reachable(main, "Break camp and go on").is_empty(), "and can go on from there")


## A place with clear ground for [param ahead] meters toward negative z.
func _open_ground(main: Node3D, ahead: float) -> Vector3:
	var land: Land = main.world.land
	var space: PhysicsDirectSpaceState3D = main.world.get_world_3d().direct_space_state
	for x in range(-60, 60, 3):
		for z in range(-40, 80, 5):
			var from := land.on_ground(x, z) + Vector3.UP
			var to := land.on_ground(x, z - ahead) + Vector3.UP
			if space.intersect_ray(PhysicsRayQueryParameters3D.create(from, to)).is_empty():
				return from - Vector3.UP
	return Vector3.ZERO


## A storm at home, the crops and food it can spoil, and what protects them.
## Stands the player on the bank nearest the start, looking at the water.
func _to_the_bank(main: Node3D) -> bool:
	var land: Land = main.world.land
	var player: Player = main.get_node("Player")
	for out in range(4, 236, 2):
		for i in 96:
			var at := Vector2.from_angle(i * TAU / 48.0) * out
			# Looking outward first, and then back toward the middle.
			var toward := at.normalized() * (1.0 if i < 48 else -1.0)
			var ahead := at + toward * 2.8
			if land.water_depth(at.x, at.y) <= 0.0 and land.water_depth(ahead.x, ahead.y) > 0.25 and land.outside(at.x, at.y) < -5.0:
				player.spawn(land.on_ground(at.x, at.y) + Vector3.UP * 0.1, atan2(-toward.x, -toward.y))
				return true
	return false


## Plays a fish as someone who has got the knack of it, or by only ever hauling.
func _play_fish(main: Node3D, skilled := true) -> float:
	var fishing: Fishing = main.fishing
	var player: Player = main.get_node("Player")
	var seconds := 0.0
	while fishing.state == Fishing.FIGHTING and seconds < 240.0:
		if skilled:
			var toward := fishing.at - player.global_position
			player.yaw = atan2(-toward.x, -toward.z) + 0.4 * fishing.way
		fishing.live(0.05, not skilled or (not fishing.running and fishing.strain < 0.85))
		seconds += 0.05
	return seconds


func _wait_for_cork(main: Node3D, state: int) -> float:
	var seconds := 0.0
	while main.fishing.state != state and seconds < 400.0:
		main.fishing.live(0.05, false)
		seconds += 0.05
	return seconds


func _fish(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var journey: Journey = main.journey
	main.enter("clifton_forge")
	await _wait(0.3)
	var fishing: Fishing = main.fishing
	fishing.luck.seed = 5
	_check(_to_the_bank(main), "there is a bank to stand on")
	await _wait(0.6)
	_check(fishing.near_water(), "the game sees that you are by the water")
	var stones := _reachable(main, "Look under the stone for bait")
	_check(stones.size() >= 8, "there are stones to look under (%d)" % stones.size())
	for spot in stones:
		spot.action.call()
	var bait := int(journey.bait.get("worms", 0)) + int(journey.bait.get("crayfish", 0))
	_check(bait >= stones.size(), "there is bait under them (%d)" % bait)
	await _press(JOY_BUTTON_DPAD_UP)
	_check(fishing.state == Fishing.READY, "D-pad up takes out the pole")
	var before := fishing.bait
	await _press(JOY_BUTTON_DPAD_RIGHT)
	_check(fishing.bait != before, "D-pad right changes the bait")
	fishing.bait = "worms"
	var worms := int(journey.bait["worms"])
	_stick(JOY_AXIS_TRIGGER_RIGHT, 1.0)
	await _wait(0.5)
	_check(fishing.state == Fishing.DRAWING and fishing.power > 0.2, "holding the trigger draws the pole back")
	_stick(JOY_AXIS_TRIGGER_RIGHT, 0.0)
	await _wait(1.6)
	_check(fishing.state in [Fishing.OUT, Fishing.NIBBLING], "letting go casts into the water")
	_check(int(journey.bait["worms"]) == worms - 1, "a cast uses bait")
	fishing.set_process(false)

	# Striking too soon, too late and in time.
	_wait_for_cork(main, Fishing.NIBBLING)
	fishing.live(0.05, true)
	_check(fishing.state == Fishing.OUT, "striking at a nibble scares it off")
	_wait_for_cork(main, Fishing.TAKEN)
	for i in 60:
		fishing.live(0.05, false)
	_check(fishing.state == Fishing.OUT and fishing.words().contains("bare"), "waiting too long loses the bait")
	_cast_again(main)
	_wait_for_cork(main, Fishing.TAKEN)
	fishing.live(0.05, true)
	_check(fishing.state == Fishing.FIGHTING, "striking in time hooks it")
	fishing.fish = Fish.new("fallfish", 1.6)
	_play_fish(main)
	_check(fishing.state == Fishing.HELD, "you can land it")
	fishing.set_process(true)
	await _press(JOY_BUTTON_X)
	_check(fishing.state == Fishing.READY and journey.count("fish") == 1, "X keeps it")
	_check(journey.catches.size() == 1 and journey.catches_text().contains("Fallfish"), "the journal remembers it")
	fishing.set_process(false)

	# Rough handling, over many fish.
	var landed := {true: 0, false: 0}
	var longest := 0.0
	var waits := 0.0
	var hooks := 0
	for skilled: bool in [true, false]:
		for i in 30:
			journey.hooks = 9
			journey.bait["worms"] = 9
			journey.fished.clear()
			_cast_again(main)
			waits += _wait_for_cork(main, Fishing.TAKEN) / 60.0
			fishing.live(0.05, true)
			fishing.fish = Fish.new("channel_catfish", 1.0 + i * 0.4)
			longest = maxf(longest, _play_fish(main, skilled))
			if fishing.state == Fishing.HELD:
				landed[skilled] += 1
				fishing.let_go()
			elif not skilled:
				hooks += 9 - journey.hooks
	_check(landed[true] >= 24, "a patient hand lands most fish (%d of 30)" % landed[true])
	_check(landed[false] <= 15 and hooks > 5, "only hauling breaks the line on big ones (%d of 30 landed, %d hooks lost)" % [landed[false], hooks])
	_check(longest > 10.0 and longest < 120.0, "a big fish takes a while (%.0f seconds)" % longest)
	_check(waits > 4.0 and waits < 40.0, "bites come often enough (%.0f seconds apart)" % waits)

	# The water fills up again, given time.
	for i in 8:
		fishing._thin_out(1.0)
	var thin := fishing.plenty()
	journey.day += 5
	_check(thin < 0.5 and fishing.plenty() > thin + 0.3, "fished out water comes back (%.2f to %.2f)" % [thin, fishing.plenty()])
	journey.day -= 5
	journey.hooks = 1
	journey.stock["hooks"] = 0
	fishing.state = Fishing.FIGHTING
	fishing.fish = Fish.new("eel", 1.0)
	fishing._lose("")
	fishing._lose_hook()
	_check(fishing.state == Fishing.AWAY and journey.hooks_left() == 0, "without hooks the pole goes away")
	fishing.set_process(true)


func _cast_again(main: Node3D) -> void:
	var fishing: Fishing = main.fishing
	_to_the_bank(main)
	fishing._bring_in()
	fishing._baited = false
	for i in 3:
		fishing.live(0.05, false)
	for i in 9:
		fishing.live(0.05, true)
	for i in 30:
		fishing.live(0.05, false)


## Every place with water can be fished, and the pole stays away elsewhere.
func _find_fishing_everywhere(main: Node3D) -> void:
	var kinds := {}
	for seed_now in range(1849, 1860):
		for leg in Route.DAYS:
			var ride := Route.start("salem", "clifton_forge", false)
			ride["leg"] = leg
			var kind := Route.country(seed_now, ride, 0).kind
			if kind in ["creek", "river"] and not kinds.has(kind):
				kinds[kind] = [seed_now, ride]
	for place: String in ["valley", "new_river", "creek", "river"]:
		if kinds.has(place):
			main.journey.land_seed = kinds[place][0]
			main.journey.ride = kinds[place][1]
			main.enter("country")
			main.riding.stow()
			_check(not _reachable(main, "Look under the stone for bait").is_empty(), "a generated %s has bait beside it" % place)
		else:
			main.enter(place)
		await _wait(0.3)
		main.journey.hooks = 6
		_check(_to_the_bank(main), "%s has a bank" % place)
		main.fishing.toggle()
		_check(main.fishing.state == Fishing.READY and main.fishing.lies.size() >= 3, "%s has fish lying in it (%d)" % [place, main.fishing.lies.size()])
		main.fishing.set_process(false)
		main.fishing.fish = null
		var landed := 0
		for i in 12:
			main.journey.hooks = 9
			_cast_again(main)
			main.fishing._baited = true
			_wait_for_cork(main, Fishing.TAKEN)
			main.fishing.live(0.05, true)
			_play_fish(main)
			if main.fishing.state == Fishing.HELD:
				landed += 1
				main.fishing.let_go()
		_check(landed >= 9, "%s gives up its fish (%d of 12)" % [place, landed])
		main.get_node("Player").riding = true
		main.fishing.live(0.05, false)
		_check(main.fishing.state == Fishing.AWAY, "the pole goes away when you ride")
		main.get_node("Player").riding = false
	main.fishing.set_process(true)
	main.fishing.toggle()
	main.journey.stock["saddle_horse"] = 1
	main.riding.get_up("saddle_horse")
	await _wait(0.2)
	_check(main.riding.is_up() and main.fishing.state == Fishing.AWAY and not main.fishing.near_water(), "the pole goes away in the saddle")
	await _press(JOY_BUTTON_DPAD_UP)
	_check(main.fishing.state == Fishing.AWAY, "you cannot fish from the saddle")
	main.enter("great_road")
	await _wait(0.2)
	_check(main.fishing == null, "there is no fishing where there is no water")


func _check_fish() -> void:
	for waters: String in ["creek", "james", "new"]:
		for warm: float in [2.0, 8.0, 14.0, 24.0]:
			_check(Fish.appetite(waters, warm, 0, "worms") > 0.03, "something bites in %s water at %d degrees" % [waters, warm])
	var luck := RandomNumberGenerator.new()
	luck.seed = 1
	var most := 0.0
	var total := 0.0
	for i in 400:
		var one := Fish.biting(luck, "new", 18.0, 2, "crayfish", 2.0)
		most = maxf(most, one.pounds)
		total += one.pounds / 400.0
	_check(most > 20.0 and total < 9.0, "the river holds a few giants (%.0f lb, usually %.1f)" % [most, total])
	for one in Fish.all():
		var figure := Fish.new(one["id"], 1.0).figure()
		var long := (figure.get_child(0) as MeshInstance3D).mesh.get_aabb().size.z / 0.254
		_check(absf(long - float(one["inches"])) < float(one["inches"]) * 0.15, "a %s is drawn to size (%.1f of %.1f inches)" % [one["name"], long, one["inches"]])
		figure.free()


func _check_fish_as_food() -> void:
	var journey := Journey.new(1849)
	journey.add_fish(0.6)
	journey.add_fish(0.6)
	_check(journey.count("fish") == 1, "small fish add up")
	journey.add_fish(30.0)
	journey.stock["flour"] = 2
	journey.travel(1, 0)
	_check(journey.count("flour") == 2 and journey.count("fish") < 22, "fresh fish is eaten first, and does not keep")
	journey.hooks = 0
	journey.stock["hooks"] = 1
	journey.lose_hook()
	_check(journey.hooks == 11 and journey.count("hooks") == 0, "a new packet of hooks is opened")
	journey.bait = {"worms": 3}
	var again := Journey.from_save(journey.to_save())
	_check(again.hooks == 11 and again.bait["worms"] == 3, "hooks and bait are saved")
	var home := Homestead.new(journey, HomeSite.in_valley(1849)[0])
	journey.stock["fish"] = 40
	journey.stock["salt"] = 1
	journey.stock["venison"] = 3
	home.made.append("barrel")
	home.work("salt")
	_check(journey.count("cured") == 3 and journey.count("cured_fish") == 25 and journey.count("fish") == 15, "salt keeps fish along with meat")
	home.sleep()
	_check(journey.count("fish") == 0 and journey.count("cured_fish") + journey.count("cured") > 0, "fresh fish is gone in a week")


func _weather_storms(main: Node3D) -> void:
	var screens: Screens = main.get_node("Screens")
	_outfit(main)
	var journey: Journey = main.journey
	main.enter("valley")
	main._settle(main._sites[0])
	await _wait(0.3)
	await _press(JOY_BUTTON_A)
	var home: Homestead = main.homestead
	_check(not home.hearth, "nothing is lit when you arrive")
	for i in 40:
		if home.hearth:
			break
		await _use(main, "Light the fire")
	_check(home.hearth and home.wood == 8, "you light your own campfire")
	await _finish_cabin(main)
	for what: String in ["barn", "windbreak", "smokehouse", "cellar"]:
		while not home.is_built(what):
			home.logs = 20
			home.stone = 20
			home.hour = Almanac.sunrise(journey.day)
			var title: String = home.next_stage(what)[0]
			await _use(main, title)
			_check(screens.is_open, title)
			await _press(JOY_BUTTON_A)
	home.hour = Almanac.sunrise(journey.day)
	journey.stock["venison"] = 8
	journey.stock["salt"] = 1
	home.made.append("barrel")
	main.world.scenery.homeplace.refresh()
	await _use(main, "Put food by")
	await _press(JOY_BUTTON_DPAD_DOWN)
	await _press(JOY_BUTTON_A)
	_check(journey.count("cured") == 4 and journey.count("salt") == 0, "salt keeps four quarters")
	await _press(JOY_BUTTON_A)
	await _press(JOY_BUTTON_A)
	_check(journey.count("cured") == 8 and journey.count("venison") == 0, "smoke keeps the rest")
	screens.close()

	# Straw and shelter, against the same bad weeks.
	var harmed: Array[float] = []
	for guarded: bool in [false, true]:
		home.built["windbreak"] = 1 if guarded else 0
		home.fixes["ditch"] = 2 if guarded else 0
		home.strips[0] = {"ground": Homestead.Ground.PLANTED, "crop": "corn", "grown": 0.5, "weeds": 0.0, "harm": 0.0, "mulched": guarded}
		var day := journey.day
		for week in range(28, 48):
			journey.day = week * 7
			home._harm_crops()
		journey.day = day
		harmed.append(home.strips[0]["harm"])
	_check(harmed[1] < harmed[0] * 0.6, "straw, a ditch and a windbreak save the crop (%.2f, not %.2f)" % [harmed[1], harmed[0]])
	home.strips[0]["mulched"] = false
	home.straw = 1
	home.strips[0]["harm"] = 0.0
	home.strips[0]["grown"] = 0.2
	home.hour = Almanac.sunrise(journey.day)
	main.world.scenery.homeplace.refresh()
	await _use(main, "Spread straw over this strip")
	_check(home.strips[0]["mulched"] and home.straw == 0, "X spreads straw")

	journey.day = _day_of(journey, "thunder")
	var stormy := 12.0
	while journey.sky(stormy) != "thunder":
		stormy += 0.25
	home.hour = stormy
	_check(home.why_not("fence").contains("Lightning"), "no field work under lightning")
	main.outdoors._storm_seconds = 99.0
	main.outdoors._to_flash = 0.0
	await _wait(0.2)
	_check(home.struck_on == journey.day, "lightning strikes close by")
	home.ablaze = "barn"
	home.doused = 0
	main.world.scenery.homeplace.refresh()
	for i in Homestead.BUCKETS:
		await _use(main, "Fill the bucket")
		await _use(main, "Throw the water on the fire")
	_check(home.ablaze == "" and home.is_built("barn"), "three buckets save the barn")
	home.ablaze = "barn"
	main._barn_left = 0.05
	await _wait(0.6)
	_check(not home.is_built("barn") and screens.is_open, "a barn left to burn is lost")
	screens.close()

	journey.day = _day_of(journey, "blizzard")
	home.hour = Almanac.sunrise(journey.day)
	_check(home.weather() == "snow", "a blizzard starts as snow")
	home.hour = 14.0
	_check(home.weather() == "blizzard" and home.why_not("fell").contains("Stay by the fire") and home.why_not("chop") == "", "it keeps you by the house")
	main.get_node("Player").spawn(main.world.land.by_road(40.0, 0.0) + Vector3.UP * 0.1, 0.0)
	journey.heat = 0.002
	journey.wet = 1.0
	await _wait(1.0)
	_check(screens.is_open and home.health[0] < 85.0 and journey.lost.is_empty(), "the cold can fell you, and not kill you")
	screens.close()


## The first week with this weather, from the second year on.
func _day_of(journey: Journey, what: String) -> int:
	for week in range(54, 400):
		if Almanac.weather(journey.land_seed, week * 7) == what:
			return week * 7
	return 0


## How long it takes to freeze and to warm up again.
func _check_cold() -> void:
	var soaked := Journey.new(1)
	soaked.wet = 1.0
	_check(_seconds_to(soaked, 0.0, -6.0, "blizzard", false, 0.0) in range(50, 200), "soaked in a blizzard you have a minute or two")
	var dry := Journey.new(1)
	_check(_seconds_to(dry, 0.0, -2.0, "clear", false, 0.0) > 240, "dry and moving, a cold day lasts much longer")
	dry.heat = 0.1
	_check(_seconds_to(dry, 0.9, -2.0, "clear", false, 1.0) < 90, "a fire soon warms you")
	dry.heat = 1.0
	_check(_seconds_to(dry, 0.0, 22.0, "downpour", false, 0.0) >= 2000, "summer rain never freezes you")


func _seconds_to(who: Journey, goal: float, air: float, sky: String, roof: bool, fire: float) -> int:
	var up := goal > who.heat
	for second in 2000:
		if (who.heat >= goal) if up else (who.heat <= goal):
			return second
		Exposure.step(who, 1.0, air, sky, roof, fire, fire == 0.0)
	return 2000


## Every spot with these words.
func _reachable(main: Node3D, prompt: String) -> Array[Spot]:
	return main.world.spots.filter(func(spot: Spot) -> bool: return spot.prompt == prompt)


## Walks ahead of the wagon until it reaches [param goal], stops, or a screen opens.
func _lead_wagon(main: Node3D, goal: float) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	var land: Land = main.world.land
	var wagon: Wagon = main.wagon
	Engine.time_scale = 4.0
	var still := 0
	for i in 400:
		if screens.is_open or wagon.nose_z() < goal or still > 12:
			break
		var from := wagon.z
		var z := maxf(wagon.nose_z() - 6.0, -150.0)
		var x := wagon.path_x(z)
		player.spawn(Vector3(x, land.surface(x, z) + 0.1, z), 0.0)
		await _wait(0.5)
		still = still + 1 if absf(from - wagon.z) < 0.05 else 0
	Engine.time_scale = 1.0


## Walks on without resting, and ends up beside the wagon once it rolls.
func _push_until_rolling(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var land: Land = main.world.land
	var wagon: Wagon = main.wagon
	Engine.time_scale = 4.0
	for i in 200:
		if wagon.rolling:
			break
		player.spawn(land.by_road(wagon.nose_z() - 6.0, 0.0) + Vector3.UP * 0.1, 0.0)
		await _wait(0.5)
	Engine.time_scale = 1.0
	player.spawn(land.by_road(wagon.z, 2.4) + Vector3.UP * 0.1, PI / 2.0)
	await _wait(0.1)


## Presses the button on the open screen that starts with these words.
func _pick(main: Node3D, words: String) -> void:
	for button: Button in main.get_node("Screens").find_children("*", "Button", true, false):
		if button.text.begins_with(words) and not button.is_queued_for_deletion():
			button.pressed.emit()
			await _wait(0.05)
			return
	_check(false, "a button for: %s, on: %s" % [words, _reading(main).left(120)])


## Everything written on the open screen.
func _reading(main: Node3D) -> String:
	var words := ""
	for label: Label in main.get_node("Screens").find_children("*", "Label", true, false):
		words += label.text + "\n"
	return words


## Asks someone for work and takes it.
func _take_job(main: Node3D, who: String, job: String) -> void:
	await _talk(main, who)
	await _pick(main, Errands.JOBS[job]["ask"])
	await _pick(main, Errands.JOBS[job]["yes"])
	await _pick(main, "Get to it")
	_check(Errands.is_on(main.journey, job), "took the job: " + job)


## Says a job is done, and checks the pay.
func _report(main: Node3D, who: String, job: String) -> void:
	var before: int = main.journey.money
	await _talk(main, who)
	await _pick(main, "\"It is done.\"")
	_check(Errands.has_done(main.journey, job) and main.journey.money == before + int(Errands.JOBS[job]["pay"]), "paid for: " + job)
	main.get_node("Screens").close()


func _set_town_hour(main: Node3D, hour: float) -> void:
	main.outdoors.hour = hour
	main.world.scenery.town.hour = hour
	main.world.scenery.town.settle()
	await _wait(0.1)


func _work_in_salem(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	_outfit(main)
	await _wait(0.3)
	var journey: Journey = main.journey

	await _take_job(main, "harlan", "parcels")
	for who: String in ["pell", "poole", "marsh"]:
		await _talk(main, who)
		await _pick(main, "Hand over the parcel")
		screens.close()
	await _report(main, "harlan", "parcels")
	_check(Errands.offer(journey, "harlan") == "", "no more parcels until tomorrow")

	await _take_job(main, "crane", "wood")
	for i in Errands.LOGS * 2:
		await _use(main, "Swing the axe")
		await _wait(0.6)
	_check(Errands.is_ready(journey, "wood"), "five logs are split")
	await _report(main, "crane", "wood")
	_check(Folk.flag(journey, "free_bed"), "the bed is free tonight")

	await _take_job(main, "rusk", "bellows")
	var chores: Chores = main.world.scenery.town.chores
	await _wait(0.1)
	player.spawn(chores._bellows.at + Vector3(0, 0.1, 0.5), 0.0)
	for i in 400:
		if Errands.is_ready(journey, "bellows"):
			break
		if chores._heat < 0.65:
			chores._pump()
		await _wait(0.05)
	await _report(main, "rusk", "bellows")

	await _take_job(main, "pell", "herbs")
	for i in Errands.BUSHES:
		await _use(main, "Cut some witch hazel")
	await _report(main, "pell", "herbs")
	_check(journey.count("quinine") == 1, "the doctor gives a bottle of quinine")

	await _take_job(main, "tuck", "stray")
	await _use(main, "Take hold of the rope")
	_check(Errands.step(journey, "stray") == 1, "the ox follows")
	Engine.time_scale = 4.0
	for i in 300:
		if Errands.is_ready(journey, "stray"):
			break
		var ox: Vector3 = chores._ox.position
		var ahead := ox.move_toward(main.world.land.by_road(-33.0, -7.5), 5.0)
		player.spawn(main.world.land.on_ground(ahead.x, ahead.z) + Vector3.UP * 0.1, 0.0)
		await _wait(0.3)
	Engine.time_scale = 1.0
	await _report(main, "tuck", "stray")

	await _take_job(main, "marsh", "packet")
	await _talk(main, "dinah")
	await _pick(main, "Do you have family here?")
	screens.close()
	await _take_job(main, "dinah", "word")

	# The man with the deeds, and the clerk who knows him.
	journey.money = 5000
	Folk.hear(journey, "vance:offer")
	await _talk(main, "vance")
	await _pick(main, "Buy the forty acres")
	screens.close()
	_check(journey.money == 3500 and Folk.flag(journey, "paper"), "the deed costs fifteen dollars")
	await _talk(main, "marsh")
	await _pick(main, "Show him the deed")
	screens.close()
	await _talk(main, "vance")
	await _pick(main, "\"The clerk would like")
	screens.close()
	_check(journey.money == 5000 and not Folk.flag(journey, "paper"), "and he gives it back")


func _work_in_clifton_forge(main: Node3D) -> void:
	var screens: Screens = main.get_node("Screens")
	var journey: Journey = main.journey
	_check(Folk.send_off(journey) != "" and Folk.send_off(journey) == "", "friends see you off, once")
	main.enter("clifton_forge")
	await _wait(0.3)
	await _talk(main, "williamson")
	await _pick(main, "Give him the packet")
	screens.close()
	await _talk(main, "ned")
	await _pick(main, "Give him the letter")
	screens.close()
	_check(journey.count("wheel") > 0 and Errands.is_on(journey, "word_back"), "Ned gives you a wheel and a message")
	await _take_job(main, "martha_w", "basket")
	await _talk(main, "smith")
	await _pick(main, "Give her the basket")
	screens.close()
	_check(Errands.has_done(journey, "basket"), "Mrs. Smith takes the basket")
	await _take_job(main, "teague", "pigs")
	for i in Errands.PIGS:
		await _use(main, "Pick up a pig of iron")
		_check(main.get_node("Player").laden > 0.0, "a bar is heavy")
		await _use(main, "Set the iron down")
	await _report(main, "teague", "pigs")


## Saved and loaded, then a bed at the tavern and a night in the wagon.
func _sleep_in_town(main: Node3D) -> void:
	var screens: Screens = main.get_node("Screens")
	main.enter("salem")
	var ties: Dictionary = main.journey.ties.duplicate(true)
	main.load_from(SaveGame.read())
	await _wait(0.2)
	var journey: Journey = main.journey
	_check(journey.ties == ties and not ties.is_empty(), "what people know of you is saved")
	await _talk(main, "dinah")
	await _pick(main, "Tell her")
	screens.close()
	_check(Errands.has_done(journey, "word_back"), "Dinah has her message")
	await _set_town_hour(main, 19.5)
	var day: int = journey.day
	var money: int = journey.money
	await _talk(main, "crane")
	await _pick(main, "A bed for the night")
	_check(journey.day == day + 1 and journey.money == money, "the free bed is free")
	await _pick(main, "Get up")
	_check(absf(main.outdoors.hour - 7.6) < 0.1, "you wake in the morning")
	await _use(main, "See to the wagon")
	await _pick(main, "Sleep in the wagon")
	await _pick(main, "Get up")
	_check(journey.day == day + 2, "and you can sleep in the wagon")
	var old := journey.to_save()
	old.erase("ties")
	_check(Journey.from_save(old).ties.is_empty(), "journeys saved before there were people still load")


func _meet_on_the_road(main: Node3D) -> void:
	var player: Player = main.get_node("Player")
	var screens: Screens = main.get_node("Screens")
	for place: String in ["great_road", "alleghany"]:
		_outfit(main)
		main.enter(place)
		await _wait(0.3)
		var met := Happenings.on_road(main.journey)
		_check(met.size() == 2, "two meetings on " + place)
		for one: Array in met:
			var spot: Spot = _reachable(main, Happenings.ALL[one[0]]["prompt"])[0]
			var z: float = one[1]
			_check(main.world.land.water_depth(spot.at.x, spot.at.z) <= 0.0 and absf(spot.at.x - main.world.land.road_x(z)) > 4.0, "%s stands beside the road" % one[0])
			await _use(main, spot.prompt)
			_check(screens.is_open and _reading(main).contains(Happenings.ALL[one[0]]["title"]), "you can talk to " + one[0])
			await _press(JOY_BUTTON_B)
			_check(not screens.is_open and not Happenings.has_happened(main.journey, one[0]), "and step back to think")
			await _use(main, spot.prompt)
			await _press(JOY_BUTTON_A)
			await _pick(main, "Go on" if one[0] != "peddler" else "See what else")
			screens.close()
			_check(Happenings.has_happened(main.journey, one[0]), "and it is done")
	_outfit(main)
	for leg in [1, 2]:
		main.journey.ride = Route.start("salem", "clifton_forge", false)
		main.journey.ride["leg"] = leg
		main.enter("country")
		await _wait(0.3)
		var met := Happenings.on_road(main.journey)
		_check(met.size() == 1, "someone waits beside the country road")
		await _use(main, Happenings.ALL[met[0][0]]["prompt"])
		_check(_reading(main).contains(Happenings.ALL[met[0][0]]["title"]), "you can talk to " + met[0][0])
		screens.close()
	# Every trouble on the long days ends with you arriving.
	for id: String in Happenings.ALL:
		if Happenings.ALL[id]["where"] == "leg":
			var done := [false]
			main._meet(id, func() -> void: done[0] = true)
			await _press(JOY_BUTTON_A)
			if not done[0]:
				await _pick(main, "Go on")
			_check(done[0], "the road goes on after: " + id)
	screens.close()
	var days: int = main.journey.day
	main._go("clifton_forge", 4, 50, "North", "Words.")
	for i in 4:
		if screens.is_open:
			await _press(JOY_BUTTON_A)
	_check(main.world.place.id == "clifton_forge" and main.journey.day >= days + 4, "a journey of days arrives")


## Every choice in every happening can be made, and leaves sensible numbers.
func _check_happenings() -> void:
	var tried := 0
	for id: String in Happenings.ALL:
		for rich: bool in [true, false]:
			for i in 9:
				var journey := Journey.new(40 + i)
				var home: Homestead = null
				if Happenings.ALL[id]["where"] == "home":
					journey.place = "valley"
					home = Homestead.new(journey, HomeSite.in_valley(1849)[1])
				if rich:
					journey.buy("oxen", "livery")
					for what: String in ["flour", "bacon", "coffee", "quinine", "laudanum", "powder", "wheel"]:
						journey.stock[what] = 3
				else:
					journey.money = 0
				var able := Happenings.choices(journey, id, home)
				if i >= able.size():
					break
				var words: String = able[i][1].call()
				tried += 1
				var bad := words.contains("{") or words.contains("%") or Happenings.words(journey, id).contains("{") or journey.money < 0
				for what: String in journey.stock:
					bad = bad or journey.count(what) < 0
				if bad or not Happenings.has_happened(journey, id):
					_check(false, "%s, choice %d: %s" % [id, i, words])
	_check(tried > 60, "%d choices tried" % tried)


func _callers_and_family(main: Node3D) -> void:
	var screens: Screens = main.get_node("Screens")
	_outfit(main)
	main.enter("valley")
	screens.close()
	main._settle(main._sites[1])
	screens.close()
	await _wait(0.3)
	var journey: Journey = main.journey
	var home: Homestead = main.homestead
	var came := {}
	var luck_home := Homestead.new(journey, home.site)
	Folk.set_flag(journey, "kesslers_helped")
	for week in 40:
		luck_home.weeks = week
		Happenings.choose_caller(journey, luck_home)
		if journey.ties.has("caller"):
			came[week] = journey.ties["caller"]
	_check(came.size() >= 8 and came.size() <= 20 and came.values()[0] == "kesslers_back", "%d callers in 40 weeks, friends first" % came.size())
	for id: String in ["kesslers_back", "peddler_home", "surveyor"]:
		journey.ties["caller"] = id
		main._wake_up()
		main._on_journey_changed()
		var logs := home.logs
		await _use(main, Happenings.ALL[id]["prompt"])
		_check(screens.is_open, "caller at the gate: " + id)
		await _press(JOY_BUTTON_A)
		if screens.is_open:
			await _pick(main, "Go on")
		_check(main._caller == null and not screens.is_open and _reachable(main, Happenings.ALL[id]["prompt"]).is_empty(), "and then they go")
		if id == "kesslers_back":
			_check(home.logs == logs + 20, "Mr. Kessler leaves twenty logs")
	for who in range(1, journey.names.size()):
		main._do_at_home("talk", who)
		_check(screens.is_open and _reading(main).contains("\""), "%s has something to say" % journey.names[who])
		screens.close()
	var wished := false
	for week in 60:
		home.weeks = week
		for who in range(1, journey.names.size()):
			var wish := Kinfolk.wish(journey, home, who)
			if not wish.is_empty() and not wished:
				wished = true
				_check(Kinfolk.grant(journey, home, who, wish) != "" and Kinfolk.wish(journey, home, who).is_empty(), "a wish can be granted, and is not asked again at once")
	_check(wished, "now and then someone wishes for something")
	home.weeks = 1
	main.save()
	main.load_from(SaveGame.read())
	_check(Happenings.has_happened(main.journey, "surveyor"), "who has called is saved")


## The sums behind the screens, without playing them.
func _check_journey_rules() -> void:
	var journey := Journey.new(1)
	_check(journey.buy("oxen", "livery") == "" and journey.buy("horses", "livery") != "", "teams do not mix")
	for i in 9:
		journey.buy("flour", "store")
	_check(journey.why_not_leave().contains("haul"), "an overloaded wagon cannot leave")
	journey = Journey.new(1)
	journey.buy("horses", "livery")
	journey.buy("flour", "store")
	_check(journey.travel(20, 1).contains("hungry"), "running out of food is reported")
	_check(journey.food_pounds() == 0.0, "food never goes below nothing")
	_check(journey.travel(1, 1).contains("horses ran short"), "horses need grain")
	journey.day = 92
	_check(journey.date_text() == "January 1, 1850", "the year turns (%s)" % journey.date_text())


## Stands in front of someone in the town and presses X.
func _talk(main: Node3D, who: String) -> void:
	var player: Player = main.get_node("Player")
	var town: Town = main.world.scenery.town
	var body := town.person(who)
	if not body.visible:
		_check(false, "%s is about" % who)
		return
	var ahead := Vector3.FORWARD.rotated(Vector3.UP, body.rotation.y)
	player.spawn(body.position + ahead * 1.1 + Vector3.UP * 0.1, body.rotation.y + PI)
	await _wait(0.15)
	await _press(JOY_BUTTON_X)


## Stands in front of a spot and presses X.
func _use(main: Node3D, prompt: String) -> void:
	var player: Player = main.get_node("Player")
	var found: Spot = null
	for spot: Spot in main.world.spots:
		if spot.prompt == prompt:
			found = spot
	_check(found != null, "found: " + prompt)
	if found == null:
		return
	var land: Land = main.world.land
	var inward := signf(land.road_x(found.at.z) - found.at.x)
	var from := land.on_ground(found.at.x + inward * 1.8, found.at.z)
	# Indoors the floor is higher than the ground.
	var scenery: Builder = main.world.scenery
	if scenery != null and scenery.room_at(found.at) != null:
		from.y = found.at.y
	player.spawn(from + Vector3.UP * 0.1, inward * PI / 2.0)
	await _wait(0.15)
	await _press(JOY_BUTTON_X)


func _press(button: JoyButton) -> void:
	_button(button, true)
	await _wait(0.06)
	_button(button, false)
	await _wait(0.06)


func _key(code: Key, unicode: int) -> void:
	for down: bool in [true, false]:
		var event := InputEventKey.new()
		event.keycode = code
		event.unicode = unicode
		event.pressed = down
		Input.parse_input_event(event)
		await _wait(0.03)


func _check(ok: bool, what: String) -> void:
	print("  ok    " if ok else "  FAIL  ", what)
	if not ok:
		_failures += 1


func _ground(main: Node3D, player: Player) -> float:
	return main.world.land.height(player.position.x, player.position.z)


func _flat_distance(a: Vector3, b: Vector3) -> float:
	return Vector2(a.x, a.z).distance_to(Vector2(b.x, b.z))


func _wait(seconds: float) -> void:
	await get_tree().create_timer(seconds).timeout


func _stick(axis: JoyAxis, value: float) -> void:
	var event := InputEventJoypadMotion.new()
	event.axis = axis
	event.axis_value = value
	Input.parse_input_event(event)


func _button(button: JoyButton, pressed: bool) -> void:
	var event := InputEventJoypadButton.new()
	event.button_index = button
	event.pressed = pressed
	Input.parse_input_event(event)
