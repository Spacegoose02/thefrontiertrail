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
## Seconds of play for an hour of daylight to go by at home.
const HOUR_SECONDS := 75.0
## Places where the journey can be saved at any moment. Elsewhere it is saved
## as you arrive, so that loading never repeats or skips part of a crossing.
const SETTLED_PLACES: Array[String] = ["salem", "clifton_forge", "valley"]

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
## Life on your own land, once you have some.
var homestead: Homestead
## The hour the sun is drawn at. It runs to catch up when a job takes hours.
var _shown_hour := 12.0
var _status_hour := 0.0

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
	menu.quitting.connect(save_if_settled)
	var kept := SaveGame.read()
	if kept.is_empty():
		start_over(1849)
	else:
		load_from(kept)
		_welcome_back()


func _welcome_back() -> void:
	screens.choose("The Frontier Trail", "The %s family\n%s\n%s" % [journey.surname, journey.date_text(), "Home" if homestead != null else world.place.title], [
		["Go on", screens.close],
		["Start a new journey", func() -> void:
			screens.choose("Start again?", "This replaces the journey you have saved.", [
				["Start a new journey", _new_land],
				["Keep the one I have", _welcome_back],
			])],
	])
	screens.on_cancel(screens.close)


func save() -> void:
	var kept := {"journey": journey.to_save(), "sites": _sites.map(func(site: HomeSite) -> Dictionary: return site.to_save())}
	if homestead != null:
		kept["home"] = homestead.to_save()
		kept["before_home"] = _before_home
	SaveGame.write(kept)


func save_if_settled() -> void:
	if SETTLED_PLACES.has(journey.place):
		save()


func load_from(kept: Dictionary) -> void:
	journey = Journey.from_save(kept["journey"])
	journey.changed.connect(_on_journey_changed)
	_sites.clear()
	for one: Dictionary in kept["sites"]:
		_sites.append(HomeSite.from_save(one))
	homestead = null
	if kept.has("home"):
		homestead = Homestead.from_save(journey, kept["home"])
		journey.home = homestead.site
		_before_home = kept["before_home"]
	enter(journey.place)


func start_over(land_seed: int) -> void:
	journey = Journey.new(land_seed)
	journey.changed.connect(_on_journey_changed)
	homestead = null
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
	world.build(Place.named(place_id, journey.land_seed, journey.river_stage), _sites, homestead)
	World.set_season(journey.day, homestead.snow if homestead != null else 0.0)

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
	if homestead != null:
		_come_home()
	_on_journey_changed()
	save()


## Parks the wagon in front of your land and starts you off beside your bed.
func _come_home() -> void:
	var place: Homeplace = world.scenery.homeplace
	place.asked.connect(_do_at_home)
	wagon.z = place.wagon_z()
	wagon.limit = INF
	wagon.follow(player.global_position, 0.0)
	place.wagon_at = world.land.by_road(wagon.z, 0.0)
	world.spots.append(Spot.new(place.wagon_at, "See to the wagon", _use_home_wagon, 4.2))
	_wake_up()


func _wake_up() -> void:
	var place: Homeplace = world.scenery.homeplace
	place.refresh()
	World.set_season(journey.day, homestead.snow)
	_shown_hour = homestead.hour
	world.set_time(journey.day, _shown_hour, homestead.weather())
	var beside := place.bedside()
	player.spawn(beside[0] + Vector3.UP * 0.1, beside[1])


func _pass_time(delta: float) -> void:
	homestead.hour = minf(homestead.hour + delta / HOUR_SECONDS, maxf(Almanac.sunset(journey.day) + 0.75, homestead.hour))
	if absf(homestead.hour - _status_hour) > 0.25:
		_on_journey_changed()
	var shown := lerpf(_shown_hour, homestead.hour, 1.0 - exp(-2.5 * delta))
	_shown_hour = shown
	world.set_time(journey.day, _shown_hour, homestead.weather())


## Answers something the player wants to do on their own land.
func _do_at_home(what: String, i: int) -> void:
	match what:
		"bed":
			_go_to_bed()
			return
		"hearth":
			_see_family()
			return
		"bench":
			_use_bench()
			return
		"plant":
			var ready := homestead.crops_ready()
			if ready.size() > 1 and homestead.why_not("plant", i) == "":
				_choose_crop(ready, i)
				return
	_do_job(what, i)


func _choose_crop(ready: Array[String], i: int) -> void:
	var choices := []
	for crop in ready:
		choices.append(["Plant %s" % Homestead.CROPS[crop]["name"], func() -> void:
			homestead.crop_choice = crop
			screens.close()
			_do_job("plant", i)])
	choices.append(["Not yet", screens.close])
	screens.choose("What will you plant?", "You have seed for %s." % " and ".join(ready), choices)


func _do_job(what: String, i: int) -> void:
	var problem := homestead.why_not(what, i)
	if problem != "":
		hud.show_message(problem, 4.0)
		return
	var hours := homestead.hours_for(what, i)
	var words := homestead.work(what, i)
	if what in ["room", "farmhouse"] and homestead.is_built(what):
		_rebuild_home()
	else:
		world.scenery.homeplace.refresh()
	save()
	if what == "hunt" or Homestead.BUILDINGS.has(what):
		screens.tell("Hunting" if what == "hunt" else homestead.progress_title(what), words)
	else:
		hud.show_message("%s  (%s)" % [words, Homestead.hours_text(hours)], 5.5)


## Builds the place again around the new house, and leaves you standing outside it.
func _rebuild_home() -> void:
	enter(journey.place)
	var at: Vector3 = world.scenery.homeplace.door()
	var to: Vector3 = world.scenery.homeplace.house_middle() - at
	player.spawn(at + Vector3.UP * 0.1, atan2(-to.x, -to.z))


func _go_to_bed() -> void:
	var left := homestead.light_left()
	screens.choose("Sleep", "%s\n\nIn the morning a week will have gone by.\n\nThe fire will take %s of wood, and you have %d. There is food for %d weeks." % [
		"The light is gone." if left < 0.75 else "There are still %s of light left." % Homestead.hours_text(left),
		"1 load" if homestead.wood_need() == 1 else "%d loads" % homestead.wood_need(),
		homestead.wood, homestead.food_weeks()
	], [
		["Sleep", _sleep.bind(false)],
		["Let a month go by, only keeping warm and fed", _sleep.bind(true)],
		["Not yet", screens.close],
	])


func _sleep(month: bool) -> void:
	var first_year := homestead.weeks < Homestead.YEAR_WEEKS
	if month:
		homestead.carry_on()
	else:
		homestead.sleep()
	_wake_up()
	save()
	var words := "\n\n".join(homestead.news)
	if words == "":
		words = "A quiet month." if month else "A quiet week."
	screens.choose(journey.date_text(), words, [["Get up", _after_news.bind(first_year and homestead.weeks >= Homestead.YEAR_WEEKS)]])


## Everything else to settle before the day starts: how the year went, names
## for new children, and anyone asking to join you.
func _after_news(year_over := false) -> void:
	if year_over:
		var end := homestead.verdict()
		screens.choose(end[0], end[1], [["Go on", _after_news]])
	elif not homestead.unnamed.is_empty():
		var child: int = homestead.unnamed[0]
		screens.name_someone(journey, child, func() -> void:
			homestead.unnamed.erase(child)
			save()
			_after_news())
	elif not homestead.asking.is_empty():
		_hear_them_out()
	else:
		screens.close()


func _hear_them_out() -> void:
	var words := homestead.asking_words()
	var wedding: bool = homestead.asking["kind"] == "match"
	screens.choose(words[0], words[1], [
		["Hold the wedding" if wedding else "Take them in", func() -> void:
			var came := homestead.answer(true)
			world.scenery.homeplace.refresh()
			save()
			screens.choose(words[0], came, [["Go on", _after_news]])],
		["Not this time" if wedding else "You cannot", func() -> void:
			homestead.answer(false)
			save()
			_after_news()],
	])


func _see_family() -> void:
	var choices := []
	var sick := false
	for who in journey.names.size():
		if homestead.ill[who] == "":
			continue
		sick = true
		var cure: String = Homestead.CURES[homestead.ill[who]]
		if cure != "" and journey.count(cure) > 0 and not homestead.dosed[who]:
			choices.append(["Give %s to %s  (you have %d)" % [cure, "yourself" if who == 0 else journey.names[who], journey.count(cure)],
				func() -> void:
					homestead.dose(who)
					save()
					_see_family()])
	if sick and homestead.why_not("tend") == "":
		choices.append(["Sit with the sick  (%s)" % Homestead.hours_text(homestead.hours_for("tend")), func() -> void:
			screens.close()
			_do_at_home("tend", 0)])
	choices.append(["Add to the family", _add_to_family])
	choices.append(["Change a name", _change_names])
	choices.append(["Done", screens.close])
	var words := homestead.people_text()
	if sick:
		words += "\n\nLaudanum eases the flux, and quinine the ague. Lung fever wants only warmth and rest."
	screens.choose("The %s family" % journey.surname, words, choices)
	screens.on_cancel(screens.close)


func _change_names() -> void:
	var choices := []
	for who in journey.names.size() + 1:
		if not journey.lost.has(who):
			choices.append([journey.surname + ", the family name" if who == journey.names.size() else journey.names[who],
				screens.name_someone.bind(journey, who, func() -> void:
					save()
					_change_names())])
	choices.append(["Done", _see_family])
	screens.choose_from("Whose name?", choices)


## Children, marriages, and why there may be room for neither.
func _add_to_family() -> void:
	var choices := []
	if not homestead.asking.is_empty():
		choices.append(["Answer about %s" % homestead.asking["name"], _hear_them_out])
	for who in journey.names.size():
		var them := "you" if who == 0 else journey.names[who]
		if homestead.can_hope(who) and not homestead.due.has(who):
			var hoping := homestead.hoping.has(who)
			var pair := journey.names[who] + " and " + journey.names[journey.married_to(who)]
			choices.append(["%s: %s" % [pair, "wait before having a child" if hoping else "hope for a child"], func() -> void:
				homestead.hope(who, not hoping)
				save()
				_add_to_family()])
		if homestead.can_court(who) and homestead.asking.is_empty():
			choices.append(["Go calling, to find %s a match  (%s)" % [them, Homestead.hours_text(homestead.hours_for("call"))], _go_calling.bind(who)])
	choices.append(["Done", _see_family])
	var words := homestead.family_text()
	if choices.size() == 1 and homestead.has_room():
		words += "\n\nNobody is of an age to marry or have a child just now. Someone may yet come to the gate."
	screens.choose("Adding to the family", words, choices)


func _go_calling(who: int) -> void:
	var problem := homestead.why_not("call", who)
	if problem != "":
		screens.choose("Go calling", problem, [["Back", _add_to_family]])
		return
	var words := homestead.work("call", who)
	world.scenery.homeplace.refresh()
	save()
	screens.choose("Go calling", words, [["Go on", _after_news]])


func _use_bench() -> void:
	var choices := []
	for what: String in Homestead.CRAFTS:
		if homestead.made.has(what):
			continue
		var craft: Dictionary = Homestead.CRAFTS[what]
		choices.append(["%s  (%s)" % [craft["name"], Homestead.cost_text(craft["logs"], craft["stone"])], _make.bind(what)])
	choices.append(["Done", screens.close])
	var words := "You have %d logs and %d stones." % [homestead.logs, homestead.stone]
	if choices.size() == 1:
		words = "You have made everything you know how to make, for now."
	screens.choose("The workbench", words, choices)


func _make(what: String) -> void:
	var craft: Dictionary = Homestead.CRAFTS[what]
	var problem := homestead.why_not_make(what)
	var choices := [["Back", _use_bench]]
	var words := "%s\n\nIt takes %s and %s." % [
		craft["good"], Homestead.cost_text(craft["logs"], craft["stone"]), Homestead.hours_text(craft["hours"])
	]
	if problem == "":
		choices.push_front(["Make it", func() -> void:
			homestead.make(what)
			world.scenery.homeplace.refresh()
			save()
			screens.close()
			hud.show_message("%s: done. %s" % [craft["name"], craft["good"]], 5.5)])
	else:
		words += "\n\n" + problem
	screens.choose(craft["name"], words, choices)


func _use_home_wagon() -> void:
	var choices := []
	if not homestead.is_built("cabin"):
		choices.append(["Sleep in the wagon", _go_to_bed])
		choices.append(["See to the family", _see_family])
	choices.append(["Go hunting  (%s)" % Homestead.hours_text(homestead.hours_for("hunt")), _from_wagon.bind("hunt")])
	choices.append(["Go to the store  (%s)" % Homestead.hours_text(homestead.hours_for("trip")), _go_to_store])
	if homestead.quality("neighbors") > 0:
		choices.append(["Work a day for a neighbor, for corn", _from_wagon.bind("hire")])
	choices.append(["Leave this place", _think_of_leaving])
	choices.append(["Done", screens.close])
	screens.choose("The wagon", "%s\n\nYou have %s, and powder for %d shots." % [
		journey.supplies_text(), Journey.dollars(journey.money), homestead.powder_shots()
	], choices)


func _from_wagon(job: String) -> void:
	screens.close()
	_do_at_home(job, 0)


func _go_to_store() -> void:
	screens.close()
	var problem := homestead.why_not("trip")
	if problem != "":
		hud.show_message(problem, 4.0)
		return
	homestead.work("trip")
	world.scenery.homeplace.refresh()
	save()
	_in_store()


func _in_store() -> void:
	screens.choose("The country store", "You have %s." % Journey.dollars(journey.money), [
		["Food and supplies", func() -> void:
			screens.trade(journey, "country", "The country store", "\"Venison I will buy. The rest came a long way.\"", _in_store)],
		["Seed, nails, and selling your crops", func() -> void:
			screens.trade(journey, "farm", "The country store", "\"Good seed, all of it. And I will take what you grow.\"", _in_store)],
		["Go home", func() -> void:
			save()
			screens.close()],
	])


func _think_of_leaving() -> void:
	screens.choose("Leave this place?", "You can go back to the day before you chose it, or begin again somewhere new.\n\nPacking up and moving on with what you have comes in a later version.", [
		["Stay", screens.close],
		["Go back and choose differently", _choose_again],
		["Start a new journey on new land", _new_land],
	])
	screens.on_cancel(screens.close)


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
	if homestead != null:
		_pass_time(delta)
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
		screens.journal(journey, world.place.title, _todo(), "" if homestead == null else homestead.stores_text() + "\n\n" + homestead.people_text())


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
		int(journey.food_pounds()), int(Homestead.WINTER_FOOD * 4)
	], choices)


func _settle(site: HomeSite) -> void:
	_before_home = journey.to_save()
	journey.pay(site.price)
	journey.day += 3
	journey.hours = 0
	journey.home = site
	homestead = Homestead.new(journey, site)
	enter(journey.place)
	screens.choose("Your own ground", "The deed is signed. It is %s, and all you have here is a wagon, a campfire and an axe.\n\nFell trees and gather stone, and raise a cabin before the hard cold. Each job takes some of the daylight. When you sleep, a week goes by." % journey.date_text(), [
		["Get to work", func() -> void:
			screens.close()
			hud.show_message(homestead.todo(), 6.0)],
	])


func _choose_again() -> void:
	journey = Journey.from_save(_before_home)
	journey.changed.connect(_on_journey_changed)
	homestead = null
	enter(journey.place)
	screens.close()
	hud.show_message("The day before you chose.", 4.0)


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
					_offer(lot, _settle.bind(lot))],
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
					_offer(_sites[i], _settle.bind(_sites[i]))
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
	if homestead != null:
		_status_hour = homestead.hour
		hud.show_status("%s\n%s\n%s\n%s" % [
			"%s.  %s" % [journey.date_text(), Almanac.WEATHER_WORDS[homestead.weather()]],
			homestead.light_text(), homestead.stores_text(), homestead.todo()
		])
		return
	hud.show_status("%s\n%s\n%s" % [
		journey.date_text(), Journey.dollars(journey.money), _todo()
	])


func _todo() -> String:
	if homestead != null:
		return homestead.todo()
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
