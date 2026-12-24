extends Node3D
## Runs one journey: puts the player in each place and answers what they do there.

const CAMP_Z := -150.0
const SUMMIT_Z := -128.0
const FAR_BANK_Z := -92.0
const TOLL_WAGON := 300
const TOLL_ANIMAL := 50
## The heaviest load, compared with what the team can haul, that will not bog
## down in the ford at low and at middling water.
const FORD_LIMITS := [0.9, 0.5]
const NORTH_DAYS := 4
const NORTH_MILES := 50

var journey: Journey
var world: World
var wagon: Wagon

var _camped := false
var _watered := false
var _wagon_spot: Spot
var _team_words := ""
var _sites: Array[HomeSite] = []
## The journey as it stood just before buying land.
var _before_home := {}

@onready var player: Player = $Player
@onready var hud: Hud = $Hud
@onready var screens: Screens = $Screens
@onready var menu: PauseMenu = $PauseMenu


func _ready() -> void:
	player.edge_radius = World.WALK_RADIUS
	player.reached_edge.connect(hud.show_message.bind("The woods are too thick to go on."))
	player.reached_deep_water.connect(hud.show_message.bind("The river is too deep here."))
	menu.opened.connect(screens.set_covered.bind(true))
	menu.closed.connect(screens.set_covered.bind(false))
	start_over(1849)


func start_over(land_seed: int) -> void:
	journey = Journey.new(land_seed)
	journey.changed.connect(_on_journey_changed)
	_sites = HomeSite.in_valley(land_seed)
	enter("salem")
	screens.new_journey(journey, func() -> void:
		screens.close()
		hud.show_message("Salem, Virginia", 4.0))


## Builds a place and puts the player and the wagon at its start.
func enter(place_id: String) -> void:
	if world != null:
		remove_child(world)
		world.queue_free()
	journey.place = place_id
	_camped = false
	_watered = false
	_wagon_spot = null
	world = World.new()
	world.name = "World"
	world.used.connect(use)
	add_child(world)
	world.build(Place.named(place_id, journey.land_seed, journey.river_stage), _sites)

	# In Salem the wagon waits by the livery. On the road it starts behind you.
	var wagon_z := -52.0 if place_id == "salem" else 0.0
	if place_id != "salem":
		wagon_z = world.place.start_z + 9.0 + Wagon.PAIR_LENGTH * journey.team_pairs()
	wagon = Wagon.new(world.land, wagon_z)
	wagon.hitch(journey.team(), journey.team_pairs())
	world.add_child(wagon)
	if place_id == "alleghany":
		wagon.can_tire = true
		wagon.rolled_back.connect(_on_rolled_back)
		wagon.crashed.connect(_on_crashed)
		_wagon_spot = Spot.new(Vector3.ZERO, "", _use_wagon, 4.4)
		world.spots.append(_wagon_spot)

	if place_id == "new_river":
		wagon.limit = NewRiver.WAIT_Z
		_wagon_spot = Spot.new(Vector3.ZERO, "See to the wagon", _use_bogged_wagon, 0.0)
		world.spots.append(_wagon_spot)

	player.riding = false
	player.land = world.land
	player.spawn(world.spawn_point(), world.spawn_yaw())
	if journey.home != null:
		_come_home()
	_on_journey_changed()


## Puts up the cabin, clears the old choices away and starts the player outside it.
func _come_home() -> void:
	var i := _sites.find(journey.home)
	var z := CliftonForge.HOME_Z
	var side := 1.0
	if i >= 0:
		z = world.scenery.plots[i]
		side = signf(Valley.ASIDE[i])
	world.scenery.raise_cabin(i)
	if not journey.lost.has(1):
		var cabin: Room = world.scenery.rooms.back()
		if journey.plays_woman:
			cabin.person(1.3, 0.9, {"coat": Color("56483a"), "sleeves": true, "hair": Color("5a3a22"), "beard": true}, 0.7)
		else:
			cabin.person(1.3, 0.9, {"woman": true, "coat": Color("5a6a7a"), "apron": Color("d8d0bc")}, 0.7)
	for spot: Spot in world.spots.duplicate():
		if i >= 0 or spot.prompt in ["Talk to Mr. Williamson", "Choose your road"]:
			world.spots.erase(spot)
	var door := world.land.by_road(z, side * 9.0 if i < 0 else Valley.ASIDE[i])
	world.spots.append(Spot.new(door, "Think about the year", func() -> void:
		screens.choose("Home", "This place is yours. More to do here comes in a later version.", [
			["Stay here", screens.close],
			["Go back and choose differently", _choose_again],
			["Start a new journey on new land", _new_land],
		])
		screens.on_cancel(screens.close), 9.0))
	var stand := world.land.by_road(z + 6.0, side if i < 0 else Valley.ASIDE[i] - side * 13.0)
	player.spawn(stand + Vector3.UP * 0.1, atan2(stand.x - door.x, stand.z - door.z))


func _physics_process(delta: float) -> void:
	if journey.place == "salem":
		return
	wagon.burden = float(journey.load_pounds()) / maxf(journey.can_haul(), 1.0)
	if journey.place == "valley" or journey.home != null:
		wagon.follow(player.global_position, delta)
		return
	if wagon.floating:
		_float_across(delta)
		return
	wagon.follow(player.global_position, delta)
	if journey.place == "new_river":
		_watch_the_crossing()
	if journey.place == "alleghany":
		_watch_the_climb()
	if journey.place == "great_road" and not _camped and wagon.nose_z() < CAMP_Z + 12.0:
		_camped = true
		_make_camp()


func _process(delta: float) -> void:
	world.shade(player.global_position, delta)
	var near := Spot.nearest(world.spots, player.global_position, player.yaw)
	hud.show_prompt(near.prompt if near != null and not screens.is_open else "")


func _unhandled_input(event: InputEvent) -> void:
	if screens.is_open or get_tree().paused:
		return
	if event.is_action_pressed("interact"):
		var near := Spot.nearest(world.spots, player.global_position, player.yaw)
		if near != null:
			get_viewport().set_input_as_handled()
			near.action.call()
	elif event.is_action_pressed("journal"):
		get_viewport().set_input_as_handled()
		screens.journal(journey, world.place.title, _todo())


func _watch_the_climb() -> void:
	_wagon_spot.at = world.land.by_road(wagon.z, 0.0)
	_wagon_spot.prompt = "Chock the wheels!" if wagon.rolling else "See to the wagon"
	var words := _breath_words()
	if words != _team_words:
		_team_words = words
		_on_journey_changed()
	if not _camped and wagon.nose_z() < SUMMIT_Z:
		_camped = true
		_reach_summit()


func _breath_words() -> String:
	if wagon.rolling:
		return "The wagon is rolling back!"
	if wagon.breath > 0.7:
		return "Your team is fresh"
	if wagon.breath > 0.35:
		return "Your team is breathing hard"
	return "Your team is nearly spent. Stop and let them stand"


func _use_wagon() -> void:
	if wagon.rolling:
		wagon.chock()
		hud.show_message("You jam a rock behind the wheel, and it holds.", 4.0)
		return
	screens.choose("The wagon", "%s. The wagon holds %d lb, and they can haul %d lb.\n\nStanding still rests them too, if you would rather wait." % [
		_breath_words(), journey.load_pounds(), journey.can_haul()
	], [
		["Rest the team for an hour", _rest_team],
		["Lighten the load", screens.lighten.bind(journey)],
		["Go on", screens.close],
	])


func _rest_team() -> void:
	wagon.breath = 1.0
	screens.close()
	if journey.pass_hour():
		_night_on_the_mountain("The light goes while the team is resting, so you block the wheels and sleep on the slope.")
	else:
		hud.show_message("An hour goes by. The team is fresh again.", 4.0)


func _night_on_the_mountain(words: String) -> void:
	wagon.breath = 1.0
	screens.tell("A night on the mountain", "%s\n\n%s\n\nIt is %s." % [
		words, journey.travel(1, 0), journey.date_text()
	])


func _water_team() -> void:
	if _watered:
		hud.show_message("They have drunk all they want.")
	elif absf(wagon.nose_z() - Alleghany.SPRING_Z) > 14.0:
		hud.show_message("Cold, clean water. Bring the team up to it.", 4.0)
	else:
		_watered = true
		wagon.breath = 1.0
		hud.show_message("The team drinks, and lifts its heads again.", 4.0)


func _on_rolled_back() -> void:
	hud.show_message("The team is spent! Run to the wagon and chock a wheel!", 6.0)


func _on_crashed() -> void:
	var mended := journey.mend_wheel()
	wagon.breath = 1.0
	screens.tell("A broken wheel", "The wagon runs back into the bank and a wheel goes to pieces. Your team was spent, and you did not reach it in time.\n\n%s" % mended)
	if mended.contains("spare wheel") and journey.pass_hour():
		_night_on_the_mountain("You fit the spare wheel, and by then the light has gone.")


func _toll() -> int:
	return TOLL_WAGON + TOLL_ANIMAL * 2 * journey.team_pairs()


func _choose_crossing() -> void:
	if wagon.limit == -INF:
		screens.tell("The toll keeper", "\"You have made your choice. Good luck to you.\"")
		return
	var water: String = [
		"The river is low. You can see stones all the way over at the ford.",
		"The river is middling, about knee deep at the ford. A heavy wagon would bog.",
		"The river is high and brown. Nobody is fording today.",
	][journey.river_stage]
	var choices := []
	if journey.money >= _toll():
		choices.append(["Pay %s and use the bridge" % Journey.dollars(_toll()), _take_bridge])
	if journey.river_stage < 2:
		choices.append(["Ford the river, for nothing", _take_ford])
	choices.append(["Seal the wagon and float it  (1 day)", _take_float])
	if journey.river_stage > 0:
		choices.append(["Wait a day for the water to drop", _wait_for_river])
	choices.append(["Think it over", screens.close])
	screens.choose("The New River", "%s\n\nThe toll is %s and you have %s. The wagon holds %d lb, and your team can haul %d lb." % [
		water, Journey.dollars(_toll()), Journey.dollars(journey.money),
		journey.load_pounds(), journey.can_haul()
	], choices)


func _take_bridge() -> void:
	journey.pay(_toll())
	wagon.limit = -INF
	world.used.emit("open_gate")
	screens.close()
	hud.show_message("The bar goes up. Lead the wagon across.", 5.0)


func _take_ford() -> void:
	wagon.limit = -INF
	wagon.lane = Land.FORD
	screens.close()
	hud.show_message("Lead the wagon to the broken water, down to the right.", 6.0)


func _take_float() -> void:
	var happened := journey.travel(1, 0)
	wagon.limit = -INF
	wagon.lane = Land.FORD
	wagon.floating = true
	player.riding = true
	var lost := 0
	if journey.river_stage == 2 and float(journey.load_pounds()) > journey.can_haul() * 0.5:
		lost = journey.spoil(150.0)
	var words := "You spend the day packing the seams with tallow and rag. %s\n\nThen the team swims and the wagon floats behind it." % happened
	if lost > 0:
		words += "\n\nShe rides low in fast water. Some comes over the side, and %d lb of food is ruined." % lost
	screens.choose("Floating the wagon", words, [["Push off", screens.close]])


func _wait_for_river() -> void:
	var happened := journey.travel(1, 0)
	journey.river_stage -= 1
	enter("new_river")
	screens.tell("A day by the river", "%s\n\nThe water has dropped. It is %s." % [
		happened, journey.date_text()
	])


func _float_across(delta: float) -> void:
	wagon.drift(delta)
	player.global_position = wagon.seat()
	if wagon.z < -world.place.river_width * 0.5 - 14.0:
		wagon.floating = false
		player.riding = false
		player.spawn(
			world.land.on_ground(wagon.path_x(wagon.z) - 2.6, wagon.z) + Vector3.UP * 0.2, player.yaw
		)
		hud.show_message("You are across. Lead the wagon back up to the road.", 5.0)


func _bogs_down() -> bool:
	if journey.river_stage > 1 or absf(wagon.z) > 12.0 or wagon.lane == 0.0:
		return false
	return wagon.burden > FORD_LIMITS[journey.river_stage]


func _watch_the_crossing() -> void:
	var bogged := _bogs_down()
	if bogged and not wagon.held:
		hud.show_message("The wheels sink into the bed. The load is too heavy!", 5.0)
	wagon.held = bogged
	_wagon_spot.at = Vector3(wagon.path_x(wagon.z), 0.0, wagon.z)
	_wagon_spot.reach = 4.6 if bogged else 0.0
	if not _camped and wagon.nose_z() < FAR_BANK_Z:
		_camped = true
		_reach_far_bank()


func _use_bogged_wagon() -> void:
	screens.choose("Stuck in the ford", "The wagon holds %d lb. Get it down to %d lb and the team can pull it free." % [
		journey.load_pounds(), int(journey.can_haul() * FORD_LIMITS[journey.river_stage])
	], [
		["Throw out part of the load", screens.lighten.bind(journey)],
		["Carry the load over by hand  (1 day, and some food gets wet)", _carry_over],
		["Think it over", screens.close],
	])


func _carry_over() -> void:
	var happened := journey.travel(1, 0)
	var lost := journey.spoil(50.0)
	# The empty wagon comes out easily, past the soft part of the bed.
	wagon.z = -13.0
	screens.tell("Carrying it over", "Trip after trip, sack after sack, with the river pulling at your knees. %d lb of food gets wet and is ruined. %s" % [
		lost, happened
	])


func _reach_far_bank() -> void:
	var happened := journey.travel(1, 2)
	screens.choose(
		"Across the New River",
		"You camp near the old Ingles tavern, on the far side of the river. The country opens out ahead, and people here talk about land.\n\n%s\n\nIt is %s, and you have %s." % [
			happened, journey.date_text(), Journey.dollars(journey.money)
		],
		[
			["Go on and look for land", _go_to_valley],
			["Look around first", screens.close],
		]
	)
	world.spots.append(Spot.new(
		world.land.by_road(wagon.z, 0.0), "Break camp and go on", _go_to_valley, 4.4
	))


func _go_to_valley() -> void:
	_go("valley", 1, 14, "Looking for land",
		"A side road leads into a valley with a creek down the middle. Red flags mark three pieces of land for sale.")


## Looking a site over takes an hour each time you learn something new.
func _look_over(what: String, i: int) -> void:
	var site := _sites[i]
	var at: Array = {
		"soil": ["soil"], "water": ["water"], "signs": ["dry", "shelter", "neighbors", "quiet"],
	}[what]
	var is_new := not site.known.has(at[0])
	var found := site.look(at)
	if is_new and journey.pass_hour():
		found += "\n\nThe light goes, and you camp for the night. " + journey.travel(1, 0)
	screens.tell(site.title, found)


func _offer(site: HomeSite, buy: Callable) -> void:
	var choices := []
	if journey.money >= site.price:
		choices.append(["Buy it for %s and build here" % Journey.dollars(site.price), buy])
	if journey.team_pairs() > 0 and journey.money < site.price:
		choices.append(["Trade a pair of %s toward it" % journey.team(), func() -> void:
			journey.trade_team()
			_offer(site, buy)])
	choices.append(["Not yet", screens.close])
	screens.choose(site.title, "%s\n\nThe price is %s, and you have %s. You have %d lb of food, and four people need about %d lb to last the winter." % [
		site.notes(), Journey.dollars(site.price), Journey.dollars(journey.money),
		int(journey.food_pounds()), int(FirstYear.WINTER_FOOD * 4)
	], choices)


func _settle(site: HomeSite, i: int) -> void:
	_before_home = journey.remember()
	journey.pay(site.price)
	var year := FirstYear.new(journey, site, journey.land_seed * 5 + i)
	if year.died >= 0:
		journey.lost.append(year.died)
	journey.home = site
	journey.day += 365
	journey.hours = 0
	enter(journey.place)
	_show_year(year)


func _show_year(year: FirstYear) -> void:
	screens.choose("Your first year", "\n\n".join(year.seasons), [
		["Go on", func() -> void:
			screens.choose(year.verdict, "%s\n\nIt is %s." % [year.words, journey.date_text()], [
				["Walk around your land", func() -> void:
					screens.close()
					hud.show_message("Home", 4.0)],
				["Go back and choose differently", _choose_again],
				["Start a new journey on new land", _new_land],
			])
			screens.on_cancel(screens.close)],
	])


func _choose_again() -> void:
	journey.go_back_to(_before_home)
	enter(journey.place)
	screens.close()
	hud.show_message("A year ago, before you chose.", 4.0)


func _new_land() -> void:
	start_over(randi_range(1850, 999999))


func _reach_summit() -> void:
	var happened := journey.travel(1, 10)
	screens.choose(
		"The top of Alleghany Mountain",
		"The road levels, and the team stands and blows. Behind you is the valley you came from. Ahead the land rolls away west toward Christiansburg.\n\nYou camp where you are. %s\n\nIt is %s." % [
			happened, journey.date_text()
		],
		[
			["Go on to the New River", _go_down],
			["Look around first", screens.close],
		]
	)
	world.spots.append(Spot.new(
		world.land.by_road(wagon.z, 0.0), "Break camp and go on", _go_down, 4.4
	))
	_wagon_spot.reach = 0.0


func _go_down() -> void:
	_go("new_river", 1, 15, "Down to the New River",
		"The far side of the mountain is gentler. You pass through Christiansburg by noon, and by evening you can hear the river.")


func _go_up() -> void:
	screens.close()
	enter("alleghany")
	hud.show_message("Lead the wagon up. Watch your team, and let them rest.", 6.0)


## Answers the player using something in the world.
func use(what: String) -> void:
	match what:
		"store":
			screens.trade(journey, "store", "Williams's store",
				"\"Flour, bacon, coffee, powder. What you save here buys land later.\"")
		"livery":
			screens.trade(journey, "livery", "Livery stable",
				"\"Oxen are slow, but they live on grass. Horses are quicker and want grain.\"")
		"doctor":
			screens.trade(journey, "doctor", "Physician",
				"\"I can sell you what helps. Boil your water, and you may not need me.\"")
		"forge":
			screens.trade(journey, "forge", "Clifton Forge ironworks",
				"\"We feed a good many hands and grow nothing. I buy flour and bacon at mountain prices.\"")
		"roads":
			_leave_salem()
		"williamson":
			screens.choose(Talk.LINES[what][0], Talk.LINES[what][1], [
				["Ask about land here", func() -> void:
					var lot := HomeSite.in_clifton_forge()
					_offer(lot, _settle.bind(lot, 9))],
				["Goodbye", screens.close],
			])
		"toll":
			_choose_crossing()
		"open_gate":
			pass
		"spring":
			_water_team()
		"forge_roads":
			_leave_forge()
		_:
			if what.contains(":"):
				var parts := what.split(":")
				var i := int(parts[1])
				if parts[0] == "claim":
					_offer(_sites[i], _settle.bind(_sites[i], i))
				else:
					_look_over(parts[0], i)
				return
			screens.tell(Talk.LINES[what][0], Talk.LINES[what][1])


func _leave_salem() -> void:
	var problem := journey.why_not_leave()
	if problem != "":
		screens.choose("Not ready yet", problem, [["Back to town", screens.close]])
		return
	screens.choose(
		"Two roads out of Salem",
		"Food for %d days, and %s in hand." % [journey.food_days(), Journey.dollars(journey.money)],
		[
			["West on the Great Road, toward the New River", _go_west],
			["North to Clifton Forge  (%d days)" % NORTH_DAYS, _go.bind(
				"clifton_forge", NORTH_DAYS, NORTH_MILES, "North by Fincastle",
				"The road follows the valley past Fincastle, then goes down the James to where the Jackson River comes in. The hills close in, and you smell charcoal smoke before you see the forge."
			)],
			["Stay a while longer", screens.close],
		]
	)


func _leave_forge() -> void:
	var problem := journey.why_not_leave()
	# Being short of food must not strand you, so only the team and load matter here.
	if journey.load_pounds() > journey.can_haul():
		screens.choose("Not ready yet", problem, [["Go back", screens.close]])
		return
	screens.choose(
		"The turnpike at Clifton Forge",
		"The road west to Covington and the Ohio River is not in the game yet.\n\nFood for %d days, and %s in hand." % [
			journey.food_days(), Journey.dollars(journey.money)
		],
		[
			["South to Salem  (%d days)" % NORTH_DAYS, _go.bind(
				"salem", NORTH_DAYS, NORTH_MILES, "Back to Salem",
				"The same hills look different going the other way. The livery has kept a place for your wagon."
			)],
			["Stay a while longer", screens.close],
		]
	)


func _go_west() -> void:
	screens.close()
	enter("great_road")
	hud.show_message("Lead the wagon west. Keep to the road and it will follow.", 6.0)


## Lets days pass on the road, then builds the next place behind the screen.
func _go(to: String, days: int, distance: int, title: String, words: String) -> void:
	var happened := journey.travel(days, distance)
	enter(to)
	screens.choose(title, "%s\n\n%s\n\nIt is %s." % [words, happened, journey.date_text()], [
		["Go on", func() -> void:
			screens.close()
			hud.show_message(world.place.title, 4.0)],
	])


func _make_camp() -> void:
	var happened := journey.travel(1, 12)
	screens.choose(
		"First camp",
		"The light is going, so you pull off the road and unhitch. Twelve miles today. Alleghany Mountain is a dark line ahead.\n\n%s\n\nIt is %s." % [
			happened, journey.date_text()
		],
		[
			["Go on to Alleghany Mountain", _go_up],
			["Walk around camp first", screens.close],
		]
	)
	world.spots.append(Spot.new(
		world.land.by_road(wagon.z, 0.0), "Break camp and go on", _go_up, 4.4
	))


func _on_journey_changed() -> void:
	wagon.hitch(journey.team(), journey.team_pairs())
	hud.show_status("%s\n%s\n%s" % [
		journey.date_text(), Journey.dollars(journey.money), _todo()
	])


func _todo() -> String:
	if journey.home != null:
		return "Home"
	match journey.place:
		"salem":
			if journey.team() == "":
				return "Buy a team at the livery stable"
			if journey.food_days() < 5:
				return "Buy food at the store"
			if journey.load_pounds() > journey.can_haul():
				return "The load is too heavy for your team"
			return "Choose a road at the signpost, past the livery"
		"alleghany":
			return "Go to the wagon to break camp" if _camped else _breath_words()
		"valley":
			return "Look over the land with red flags, then choose"
		"new_river":
			if _camped:
				return "Go and look around"
			return "Talk to the toll keeper" if wagon.limit > -INF else "Get the wagon across"
		"clifton_forge":
			return "Look around the ironworks, then find the signpost"
	return "Go to the wagon to break camp" if _camped else "Lead the wagon west"
