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
## What each road is called at the signpost, and what you find at the end of it.
const ROADS := {
	"clifton_forge": {"salem": "South to Salem", "valley": "Southwest to the valley past the New River"},
	"valley": {"salem": "East to Salem", "clifton_forge": "Northeast to Clifton Forge"},
}
const ARRIVALS := {
	"clifton_forge": ["Clifton Forge", "The road goes down the James to where the Jackson River comes in. The hills close in, and you smell charcoal smoke before you see the forge."],
	"salem": ["Back to Salem", "You hear the courthouse bell before you see the town. The livery has kept a place for your wagon."],
	"valley": ["The valley again", "The creek is where you left it, and so are the red flags. Nobody has bought anything yet."],
}
## Seconds of play for an hour of daylight to go by at home.
const HOUR_SECONDS := 75.0
## Hours of a week at home that go on one way to a town: besides the time you
## spend riding there, and when you travel quickly.
const RIDE_HOURS := 1.5
const QUICK_HOURS := 3.0
## Seconds before a burning barn is past saving.
const BARN_BURNS := 120.0
## Hours for getting into the woods from home, and for getting back.
const WALK_TO_WOODS := 0.5
## What a night without a fire takes out of everyone, below this many degrees.
const COLD_NIGHT := 9.0
const COLD_STRAIN := 6.0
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
var outdoors: Outdoors
## Set while you are out in the woods with the rifle.
var hunt: Hunt
## The fishing to be had here, or null where there is no water.
var fishing: Fishing
## The day you last hunted from camp.
var _hunted_on := -1
var _barn_left := 0.0
var parley: Parley
var riding: Riding
## Sitting up on the wagon while it goes along.
var _on_wagon := false
var _shown_miles := 0
## Whoever has come to your gate, while they wait there.
var _caller: Meeting

@onready var player: Player = $Player
@onready var hud: Hud = $Hud
@onready var screens: Screens = $Screens
@onready var menu: PauseMenu = $PauseMenu


func _ready() -> void:
	outdoors = Outdoors.new(player, hud)
	add_child(outdoors)
	outdoors.collapsed.connect(_on_collapsed)
	outdoors.struck.connect(_on_struck)
	parley = Parley.new(screens)
	parley.wants.connect(use)
	riding = Riding.new(player, hud, outdoors.sounds)
	add_child(riding)
	riding.changed.connect(_on_journey_changed)
	player.wants_down.connect(_get_down)
	player.reached_edge.connect(_on_edge)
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


## Clears the last place away and builds another.
func _build(place_id: String, home: Homestead) -> void:
	riding.leave()
	hud.show_riding(false)
	_on_wagon = false
	if world != null:
		remove_child(world)
		world.queue_free()
	hunt = null
	wagon = null
	hud.show_rifle("")
	fishing = null
	hud.show_pole("")
	hud.set_fishing(false)
	player.crouching = false
	world = World.new()
	world.name = "World"
	world.used.connect(use)
	add_child(world)
	_caller = null
	var place := Route.country(journey.land_seed, journey.ride, journey.day) if place_id == "country" else Place.named(place_id, journey.land_seed, journey.river_stage)
	place.day = journey.day
	var met := Happenings.on_road(journey) if homestead == null and place_id == journey.place else []
	var land := Land.new(place)
	for one: Array in met:
		world.meetings.append(Vector2(one[1], Meeting.side_at(land, place.has_fence, one[1]) * Meeting.ASIDE))
	world.build(place, _sites, home)
	for i in met.size():
		_place_meeting(met[i][0], world.meetings[i])
	World.set_season(journey.day, homestead.snow if homestead != null else 0.0)
	player.riding = false
	player.land = world.land
	player.spawn(world.spawn_point(), world.spawn_yaw())
	outdoors.arrive(journey, world, homestead, home != null, _fallen_sticks())
	if Fishing.is_water_here(place):
		fishing = Fishing.new(player, world, journey, outdoors.sounds)
		fishing.said.connect(hud.show_message)
		fishing.changed.connect(func() -> void:
			_on_journey_changed()
			save_if_settled())
		world.add_child(fishing)


## Where dry wood lies in reach of the road. None in the towns, and at home
## there is the woodpile.
func _fallen_sticks() -> Array[Vector3]:
	var found: Array[Vector3] = []
	if world.place.id in ["salem", "clifton_forge"] or (homestead != null and not world.place.id in ["woods", "country"]):
		return found
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([world.place.land_seed, "sticks"])
	var from := 136.0 if world.place.long == 0.0 else world.place.long - 30.0
	for i in 14:
		var z := from - i * (21.0 if world.place.long == 0.0 else (from * 2.0 + 15.0) / 14.0) + luck.randf_range(-5.0, 5.0)
		var at := world.land.by_road(z, luck.randf_range(5.0, 11.0) * (1.0 if i % 2 == 0 else -1.0))
		if world.is_clear(at.x, at.z) and world.land.water_depth(at.x, at.z) <= 0.0 and world.land.outside(at.x, at.z) < -4.0:
			found.append(at)
	return found


## Builds a place and puts the player and the wagon at its start.
func enter(place_id: String, keep := true) -> void:
	journey.place = place_id
	if place_id != "country":
		journey.ride = {}
	if Route.NAMES.has(place_id):
		_been()[place_id] = true
	_camped = false
	_watered = false
	_wagon_spot = null
	_build(place_id, homestead if at_home() else null)
	outdoors.hour = 10.0
	if homestead != null and not at_home():
		_visit()
		if keep:
			save()
		return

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

	if place_id in ["country", "great_road"]:
		_wagon_spot = Spot.new(wagon.global_position, "See to the wagon", _use_trail_wagon, 4.4)
		_wagon_spot.shy = 0.8
		world.spots.append(_wagon_spot)
	if place_id == "country":
		wagon.driven = true
		wagon.limit = -(world.place.long - 6.0)

	if homestead != null:
		_come_home()
	elif place_id in Outdoors.TOWNS or place_id == "valley":
		_wagon_spot = Spot.new(wagon.global_position, "See to the wagon", _use_town_wagon, 4.0)
		_wagon_spot.shy = 1.5
		world.spots.append(_wagon_spot)
	if homestead != null:
		journey.mount = ""
	riding.arrive(journey, world, wagon)
	_meet_town()
	_on_journey_changed()
	if keep:
		save()


func at_home() -> bool:
	return homestead != null and journey.place == homestead.site.where()


## Everywhere you have lived in or visited.
func _been() -> Dictionary:
	return Folk._part(journey, "been")


## Away from your own land for the day, on horseback and without the wagon.
func _visit() -> void:
	World.set_season(journey.day, homestead.snow)
	_shown_hour = homestead.hour
	world.set_time(journey.day, _shown_hour, homestead.weather())
	riding.arrive(journey, world, null)
	_meet_town()
	_on_journey_changed()


func _meet_town() -> void:
	parley.journey = journey
	parley.town = world.scenery.town if world.scenery != null else null
	if parley.town != null:
		parley.town.begin(journey, outdoors.now())
		parley.town.chores.said.connect(hud.show_message)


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
	_greet_caller()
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
		"light":
			_light_fire()
			return
		"keep":
			_put_food_by()
			return
		"bucket":
			world.scenery.homeplace.bucket = true
			world.scenery.homeplace.refresh()
			hud.show_message("The bucket is full. Run!")
			return
		"douse":
			_throw_water()
			return
		"bed":
			_go_to_bed()
			return
		"hearth":
			_see_family()
			return
		"bench":
			_use_bench()
			return
		"talk":
			_talk_to_family(i)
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
	outdoors.work(hours)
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
	riding.stow()
	var first_year := homestead.weeks < Homestead.YEAR_WEEKS
	if month:
		homestead.carry_on()
	else:
		homestead.sleep()
	Happenings.choose_caller(journey, homestead)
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
	if homestead.hearth:
		choices.insert(choices.size() - 3, ["Sit by the fire for an hour", _sit_by_fire])
	# Left out while someone is sick, when the screen is already full.
	if homestead.is_built("cabin") and not sick:
		choices.insert(choices.size() - 1, ["Put food by for the winter", _put_food_by])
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
	choices.append(["Take the rifle into the woods", _go_hunting])
	choices.append(["Hunt all day, and hear how it went  (%s)" % Homestead.hours_text(homestead.hours_for("hunt")), _from_wagon.bind("hunt")])
	choices.append(["Go to the store  (%s)" % Homestead.hours_text(homestead.hours_for("trip")), _go_to_store])
	if homestead.quality("neighbors") > 0:
		choices.append(["Work a day for a neighbor, for corn", _from_wagon.bind("hire")])
	choices.append(["Ride out, to a town or around the place", _think_of_riding])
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
			screens.trade(journey, "country", "The country store", "\"Venison and fish I will buy. The rest came a long way.\"", _in_store)],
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
	if journey.place == "salem" or hunt != null:
		return
	if journey.place == "country":
		_watch_the_ride(delta)
		return
	if wagon == null:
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
		_watch_barn(delta)
	if hunt != null:
		hunt.sky = outdoors.sky
		hud.show_rifle(hunt.rifle.ready_words())
	if parley.town != null and world.scenery != null and world.scenery.town == parley.town:
		parley.town.set_hour(outdoors.now(), outdoors.sky)
	if homestead == null and parley.town != null and (outdoors.hour > 17.4) != (_status_hour > 17.4):
		_status_hour = outdoors.hour
		_on_journey_changed()
	if homestead == null and journey.place in ["clifton_forge", "country", "great_road", "valley"] and hunt == null:
		_wagon_spot.at = world.land.by_road(wagon.z, 0.0)
	world.shade(player.global_position, delta)
	var near := Spot.nearest(world.spots, player.global_position, player.yaw)
	if fishing != null:
		_show_fishing(near)
	else:
		hud.show_prompt(near.prompt if near != null and not screens.is_open else "")


func _show_fishing(near: Spot) -> void:
	fishing.sky = outdoors.sky
	fishing.hour = outdoors.now()
	var fighting := fishing.state == Fishing.FIGHTING
	hud.set_fishing(fishing.is_out())
	hud.show_pole("" if fishing.state == Fishing.TAKEN else fishing.words(), fishing.strain if fighting else -1.0)
	if screens.is_open:
		hud.show_prompt("")
	elif fishing.state == Fishing.HELD:
		hud.show_prompt("Keep it          %s   Let it go" % hud.button("aim"))
	elif fighting or fishing.state == Fishing.TAKEN:
		hud.show_prompt(fishing.words(), "")
	elif near != null:
		hud.show_prompt(near.prompt)
	elif not fishing.is_out() and fishing.near_water():
		hud.show_prompt("Fish here", "fish")
	else:
		hud.show_prompt("")


func _unhandled_input(event: InputEvent) -> void:
	if screens.is_open or get_tree().paused:
		return
	if event.is_action_pressed("interact"):
		var near := Spot.nearest(world.spots, player.global_position, player.yaw)
		if near != null:
			get_viewport().set_input_as_handled()
			near.action.call()
	elif event.is_action_pressed("lay_fire"):
		get_viewport().set_input_as_handled()
		outdoors.lay_fire()
	elif event.is_action_pressed("journal"):
		get_viewport().set_input_as_handled()
		screens.journal(journey, world.place.title, "\n".join([_todo()] + Errands.hints(journey)), "\n\n".join(["" if homestead == null else homestead.stores_text() + "\n\n" + homestead.people_text(), journey.catches_text()].filter(func(part: String) -> bool: return part != "")),
			["Quick travel the rest of the way", _quick_the_rest] if journey.place == "country" and not _camped and hunt == null else [])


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
	] + riding.choices(screens.close) + [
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
	riding.stow()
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
		_pitch_camp("Go on and look for land")
	)


func _go_to_valley(night := "") -> void:
	_go("valley", 1, 14, "Looking for land",
		"A side road leads into a valley with a creek down the middle. Red flags mark three pieces of land for sale.", night)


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
	screens.choose("Your own ground", "The deed is signed. It is %s, and all you have here is a wagon, a ring of stones for a fire, and an axe.\n\nLight the fire first. Then fell trees and gather stone, and raise a cabin before the hard cold. Each job takes some of the daylight. When you sleep, a week goes by." % journey.date_text(), [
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
		_pitch_camp("Go on to the New River")
	)
	_wagon_spot.reach = 0.0


func _go_down(night := "") -> void:
	_go("new_river", 1, 15, "Down to the New River",
		"The far side of the mountain is gentler. You pass through Christiansburg by noon, and by evening you can hear the river.", night)


func _go_up() -> void:
	screens.close()
	enter("alleghany")
	hud.show_message("Lead the wagon up. Watch your team, and let them rest.", 6.0)


func _place_meeting(id: String, where: Vector2) -> Meeting:
	var meeting := Meeting.new(world, id, where.x, where.y, func(who: Meeting) -> void: _meet(id, _done_meeting.bind(who)))
	world.add_child(meeting)
	return meeting


## Something that happens to you, and what you do about it. [param then] is
## called once it is over.
func _meet(id: String, then: Callable) -> void:
	var title: String = Happenings.ALL[id]["title"]
	var choices := []
	for one: Array in Happenings.choices(journey, id, homestead):
		choices.append([one[0], func() -> void: _came_of(id, one[1], then)])
	screens.choose(title, Happenings.words(journey, id), choices)
	# Nothing is decided by stepping back, unless the days on the road are waiting.
	if Happenings.ALL[id]["where"] != "leg":
		screens.on_cancel(screens.close)


func _came_of(id: String, does: Callable, then: Callable) -> void:
	var hours := journey.hours
	var hour := outdoors.now()
	var words: String = does.call()
	if homestead != null:
		outdoors.work(maxf(homestead.hour - hour, 0.0))
	elif Happenings.ALL[id]["where"] == "road":
		outdoors.hour += maxi(journey.hours - hours, 0)
	if words == "":
		then.call()
		return
	var choices := [["Go on", then]]
	if Happenings.sells(id):
		choices.push_front(["See what else there is", _meet.bind(id, then)])
	screens.choose(Happenings.ALL[id]["title"], words, choices)


## They stay where they are, but there is no more to say.
func _done_meeting(meeting: Meeting) -> void:
	world.spots.erase(meeting.spot)
	if meeting == _caller:
		_caller.queue_free()
		_caller = null
		world.scenery.homeplace.refresh()
		save()
	screens.close()
	_on_journey_changed()


## Puts this week's caller at the gate, and takes away last week's.
func _greet_caller() -> void:
	if _caller != null:
		world.spots.erase(_caller.spot)
		_caller.queue_free()
		_caller = null
	var who: String = journey.ties.get("caller", "")
	if who != "":
		var place: Homeplace = world.scenery.homeplace
		_caller = _place_meeting(who, Vector2(place.wagon_z() + 7.0, place._side * 2.4))


func _talk_to_family(who: int) -> void:
	var words := Kinfolk.words(journey, homestead, who)
	var wish := Kinfolk.wish(journey, homestead, who)
	var choices := []
	if not wish.is_empty():
		words += "\n\n" + String(wish["ask"])
		choices.append([wish["button"], func() -> void:
			var hour := homestead.hour
			var came := Kinfolk.grant(journey, homestead, who, wish)
			outdoors.work(homestead.hour - hour)
			world.scenery.homeplace.refresh()
			save()
			screens.choose(journey.names[who], came, [["Go on", screens.close]])])
	choices.append(["Get back to work", screens.close])
	screens.choose(journey.names[who], words, choices)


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
		"lot":
			var lot := HomeSite.in_clifton_forge()
			_offer(lot, _settle.bind(lot))
		"bed":
			_take_bed()
		"farmer":
			parley.farmer()
		"toll":
			_choose_crossing()
		"open_gate":
			pass
		"spring":
			_water_team()
		"forge_roads":
			_leave_forge()
		"valley_roads":
			_leave_valley()
		"roadside_spring":
			if riding.steed != null:
				riding.steed.wind = 1.0
			journey.heat = maxf(journey.heat, 0.3)
			screens.tell(Talk.LINES[what][0], Talk.LINES[what][1])
		_:
			if what.contains(":"):
				var parts := what.split(":")
				var i := int(parts[1])
				if parts[0] == "talk":
					parley.open(parts[1])
				elif parts[0] == "wayside":
					var words := Talk.WAYSIDE[i % Talk.WAYSIDE.size()].replace("{to}", Route.NAMES[journey.ride["to"]]).replace("{miles}", str(_miles_left()))
					screens.tell("Beside the road", words[0] + words[1].to_upper() + words.substr(2))
				elif parts[0] == "claim":
					_offer(_sites[i], _settle.bind(_sites[i]))
				else:
					_look_over(parts[0], i)
				return
			screens.tell(Talk.LINES[what][0], Talk.LINES[what][1])


## Your wagon while it stands in a town.
func _use_town_wagon() -> void:
	screens.choose("The wagon", "%s\n\nThe wagon holds %d lb, and your team can haul %d lb." % [
		journey.supplies_text(), journey.load_pounds(), journey.can_haul()
	], [
		["Sleep in the wagon until morning", _night_in_town.bind(false)],
		["Lighten the load", screens.lighten.bind(journey)],
	] + riding.choices(screens.close) + [
		["Done", screens.close],
	])


func _take_bed() -> void:
	if homestead != null:
		screens.tell("Mrs. Crane", "\"You have a bed of your own to go to.\"")
		return
	if Folk.flag(journey, "free_bed"):
		Folk.set_flag(journey, "free_bed", false)
	elif journey.money < Parley.BED_PRICE:
		screens.tell("Mrs. Crane", "\"Then it will have to be your wagon tonight. I would split wood for me, if I were you.\"")
		return
	else:
		journey.pay(Parley.BED_PRICE)
	_night_in_town(true)


## The rest of today goes by, and it is morning. Supper comes with a bed.
func _night_in_town(bed: bool) -> void:
	var words := Talk.NIGHTS[journey.day % Talk.NIGHTS.size()] if bed else "You sleep under the canvas, with the town going quiet around you a window at a time."
	if bed:
		journey.day += 1
		journey.hours = 0
		journey.strain = maxf(journey.strain - COLD_STRAIN, 0.0)
	else:
		words += "\n\n" + journey.travel(1, 0)
	outdoors.hour = 7.6
	World.set_season(journey.day)
	world.set_time(journey.day, outdoors.hour, journey.sky(outdoors.hour))
	if parley.town != null:
		parley.town.hour = outdoors.hour
		parley.town.settle()
	journey.changed.emit()
	save()
	screens.choose(journey.date_text(), words, [["Get up", screens.close]])


func _leave_salem() -> void:
	if homestead != null:
		_ride_from_here()
		return
	var problem := journey.why_not_leave()
	if problem != "":
		screens.choose("Not ready yet", problem, [["Back to town", screens.close]])
		return
	var choices := [
		["West on the Great Road, toward the New River", _wave_goodbye.bind(_go_west)],
		["North to Clifton Forge  (%d days)" % Route.DAYS, _how_to_go.bind("clifton_forge")],
	]
	if _been().has("valley"):
		choices.append(["Back to the valley past the New River  (%d days)" % Route.DAYS, _how_to_go.bind("valley")])
	choices.append(["Stay a while longer", screens.close])
	screens.choose("The roads out of Salem", "Food for %d days, and %s in hand." % [journey.food_days(), Journey.dollars(journey.money)], choices)


func _leave_forge() -> void:
	if homestead != null:
		_ride_from_here()
		return
	_roads_back("The turnpike at Clifton Forge", "The road west to Covington and the Ohio River is not in the game yet.")


func _leave_valley() -> void:
	if homestead != null:
		_ride_from_here()
		return
	_roads_back("The road back east", "Salem and Clifton Forge are both a few days behind you, and the land here will wait.")


func _roads_back(title: String, words: String) -> void:
	# Being short of food must not strand you, so only the team and load matter here.
	if journey.load_pounds() > journey.can_haul():
		screens.choose("Not ready yet", journey.why_not_leave(), [["Go back", screens.close]])
		return
	var choices := []
	for to in Route.from_here(journey.place):
		if to != "valley" or _been().has("valley"):
			choices.append(["%s  (%d days)" % [ROADS[journey.place][to], Route.DAYS], _how_to_go.bind(to)])
	choices.append(["Stay a while longer", screens.close])
	screens.choose(title, "%s\n\nFood for %d days, and %s in hand." % [words, journey.food_days(), Journey.dollars(journey.money)], choices)


## The same road can be ridden or skipped.
func _how_to_go(to: String) -> void:
	var by := riding.best()
	var how := "Your family brings the wagon along behind." if by != "" else "You can sit up on the wagon, or walk."
	var setting_out := _set_out.bind(to)
	var quick := _go.bind(to, Route.DAYS, Route.miles(journey.place, to), ARRIVALS[to][0], ARRIVALS[to][1])
	if journey.place == "salem":
		setting_out = _wave_goodbye.bind(setting_out)
		quick = _wave_goodbye.bind(quick)
	screens.choose("The road to %s" % Route.NAMES[to], "It is %d miles, and %d days with a wagon. %s\n\nNobody has mapped the country in between. It is different on every new journey." % [
		Route.miles(journey.place, to), Route.DAYS, how
	], [
		["Take the road yourself%s" % ("" if by == "" else ", on your %s" % Riding.word(by)), setting_out],
		["Quick travel  (%d days go by)" % Route.DAYS, quick],
		["Think again", screens.close],
	])


## Sets out through the country between two towns.
func _set_out(to: String) -> void:
	var by := riding.best()
	screens.close()
	journey.ride = Route.start(journey.place, to, homestead != null)
	journey.mount = by
	enter("country")
	hud.show_message("%s. %s" % [world.place.title, "The road is yours." if homestead != null else "The wagon will follow."], 7.0)


func _miles_left() -> int:
	var gone := clampf((world.place.start_z - player.global_position.z) / (world.place.start_z + world.place.long), 0.0, 1.0)
	return maxi(roundi(Route.miles_left(journey.ride) - gone * Route.miles_today(journey.ride)), 1)


## Keeps the wagon coming, and sees when you get to the end of the day's road.
func _watch_the_ride(delta: float) -> void:
	if wagon != null and not _camped:
		wagon.burden = float(journey.load_pounds()) / maxf(journey.can_haul(), 1.0)
		wagon.follow(player.global_position, delta)
		if _on_wagon:
			player.global_position = wagon.seat()
	if _camped or screens.is_open:
		return
	if _miles_left() != _shown_miles:
		_shown_miles = _miles_left()
		_on_journey_changed()
	if player.global_position.z < -(world.place.long - 22.0) or (_on_wagon and wagon.nose_z() <= wagon.limit + 0.5):
		_end_of_the_day()


func _end_of_the_day() -> void:
	var ride := journey.ride
	var to: String = ride["to"]
	if homestead != null:
		homestead.hour += RIDE_HOURS
		_reach_by_road(to)
		return
	var last: bool = int(ride["leg"]) == int(ride["legs"]) - 1
	var happened := journey.travel(1, Route.miles_today(ride))
	if last:
		_arrive(to, ARRIVALS[to][0], ARRIVALS[to][1], happened)
		return
	_camped = true
	_get_off_wagon()
	# The wagon has caught up by the time the fire would be lit.
	wagon.put(-(world.place.long - 40.0))
	var choices := _pitch_camp("Go on in the morning")
	choices.insert(1, ["Quick travel the rest of the way  (%s)" % _days_text(int(ride["legs"]) - int(ride["leg"]) - 1), _quick_the_rest])
	screens.choose("Camp, %d miles from %s" % [Route.miles_left(ride) - Route.miles_today(ride), Route.NAMES[to]],
		"The sun gets down among the trees, and the wagon comes up with everyone asking what there is to eat.\n\n%s\n\nIt is %s." % [happened, journey.date_text()], choices)


static func _days_text(days: int) -> String:
	return "1 day" if days == 1 else "%d days" % days


## Skips what is left of the road you are on.
func _quick_the_rest() -> void:
	var ride := journey.ride
	var to: String = ride["to"]
	if homestead != null:
		homestead.hour += QUICK_HOURS
		_reach_by_road(to)
		return
	var miles := Route.miles_left(ride)
	var days := int(ride["legs"]) - int(ride["leg"])
	if _camped:
		days -= 1
		miles -= Route.miles_today(ride)
	_go(to, days, miles, ARRIVALS[to][0], ARRIVALS[to][1], _night_words() if _camped else "")


## The way you came is open too.
func _on_edge() -> void:
	var at := player.global_position
	var on_road := absf(at.x - world.land.road_x(at.z)) < 14.0 * world.place.road_spread
	if on_road and hunt == null and not screens.is_open:
		if journey.place == "country" and at.z > 0.0:
			_think_of_turning_back()
			return
		if journey.place == "country":
			hud.show_message("It is time to camp. The road goes on in the morning.")
			return
		if Route.NAMES.has(journey.place):
			_step_back()
			use({"salem": "roads", "clifton_forge": "forge_roads", "valley": "valley_roads"}[journey.place])
			return
	hud.show_message("The woods are too thick to go on.")


## A step in from the edge, so that closing the screen does not open it again.
func _step_back() -> void:
	var at := player.global_position - world.land.outward(player.global_position.x, player.global_position.z) * 5.0
	player.global_position = world.land.on_ground(at.x, at.z) + Vector3.UP * 0.1
	player.velocity = Vector3.ZERO
	if player.steed != null:
		player.steed.speed = 0.0
	player.reset_physics_interpolation()


func _think_of_turning_back() -> void:
	_step_back()
	var from: String = journey.ride["from"]
	screens.choose("Turn back?", "This is the way you came, back toward %s." % ("home" if homestead != null and from == homestead.site.where() else Route.NAMES[from]), [
		["Go on to %s" % Route.NAMES[journey.ride["to"]], screens.close],
		["Turn back", _turn_back],
	])
	screens.on_cancel(screens.close)


func _turn_back() -> void:
	screens.close()
	var from: String = journey.ride["from"]
	if int(journey.ride["leg"]) == 0:
		if homestead != null:
			_reach_by_road(from)
		else:
			enter(from)
			hud.show_message(world.place.title, 4.0)
		return
	journey.ride = Route.turn_back(journey.ride)
	enter("country")
	hud.show_message(world.place.title, 5.0)


func _get_down() -> void:
	if _on_wagon:
		_get_off_wagon()
	else:
		riding.get_down()


func _climb_on_wagon() -> void:
	screens.close()
	riding.stow()
	_on_wagon = true
	player.riding = true
	hud.show_riding(true)
	player.yaw = world.land.heading(wagon.z)
	player.pitch = 0.0
	hud.show_message("You climb up beside the driver.", 3.0)


func _get_off_wagon() -> void:
	if not _on_wagon:
		return
	_on_wagon = false
	player.riding = false
	hud.show_riding(false)
	var yaw := player.yaw
	player.spawn(world.land.on_ground(wagon.path_x(wagon.z - 1.0) - 2.4, wagon.z - 1.0) + Vector3.UP * 0.2, yaw)


## The wagon while it is out on a road.
func _use_trail_wagon() -> void:
	var choices := []
	if journey.place == "country" and wagon.can_pull():
		choices.append(["Climb up and ride on the wagon", _climb_on_wagon])
	choices.append_array(riding.choices(screens.close))
	choices.append(["Lighten the load", screens.lighten.bind(journey)])
	choices.append(["Go on", screens.close])
	screens.choose("The wagon", "%s\n\nThe wagon holds %d lb, and your team can haul %d lb." % [
		journey.supplies_text(), journey.load_pounds(), journey.can_haul()
	], choices)


## Out from your own land for the day, or back to it from a town.
func _ride_from_here() -> void:
	var home := homestead.site.where()
	var choices := []
	if journey.place != home:
		choices.append(["Ride home", _set_out.bind(home)])
		choices.append(["Quick travel home", _quick_visit.bind(home)])
	for to in Route.from_here(journey.place):
		if to != home:
			choices.append(["Ride to %s" % Route.NAMES[to], _ride_out.bind(to)])
			choices.append(["Quick travel to %s" % Route.NAMES[to], _quick_out.bind(to)])
	choices.append(["Stay here", screens.close])
	screens.choose("Which way?", "%s There %s %s of light left." % [
		"Nobody has mapped the country between the towns, but you are getting to know it.",
		"is" if homestead.light_left() < 1.5 else "are", Homestead.hours_text(homestead.light_left())
	], choices)


func _think_of_riding() -> void:
	var around := riding.choices(screens.close)
	if around.is_empty():
		_ride_from_here()
		return
	screens.choose("Ride out", "A town is most of a day there and back.", [["To a town", _ride_from_here]] + around + [["Not now", screens.close]])


## Empty when there is time and a way to leave home for a town today.
func _why_not_ride_out() -> String:
	if riding.best() == "" and riding.can_ride().is_empty():
		return "You have nothing to ride. The country store and the livery stable in Salem sell saddle horses."
	if homestead.snow > 0.75:
		return "The snow is too deep for the road this week."
	if homestead.weather() == "blizzard":
		return "Nobody could find the road in this."
	if homestead.light_left() < QUICK_HOURS:
		return "It is too late in the day to set out."
	return ""


func _ride_out(to: String) -> void:
	var problem := _why_not_ride_out()
	if problem != "":
		screens.choose("Not today", problem, [["Stay here", screens.close]])
	else:
		_set_out(to)


func _quick_out(to: String) -> void:
	var problem := _why_not_ride_out()
	if problem != "":
		screens.choose("Not today", problem, [["Stay here", screens.close]])
	else:
		_quick_visit(to)


func _quick_visit(to: String) -> void:
	homestead.hour += QUICK_HOURS
	journey.mount = riding.best()
	_reach_by_road(to)


## Arrives in a town, or at your own gate, still in the saddle.
func _reach_by_road(to: String) -> void:
	screens.close()
	var mount := journey.mount
	enter(to)
	if at_home():
		var place: Homeplace = world.scenery.homeplace
		var gate: Vector3 = world.land.on_ground(place.wagon_at.x - place._side * 1.2, place.wagon_at.z + 9.0)
		player.spawn(gate + Vector3.UP * 0.1, world.land.heading(gate.z))
		if mount != "":
			riding.get_up(mount)
		save()
	hud.show_message("Home." if at_home() else world.place.title, 4.0)


## Friends come out to see you off, if you have made any, and then the road begins.
func _wave_goodbye(go_on: Callable) -> void:
	var words := Folk.send_off(journey)
	if words == "":
		go_on.call()
	else:
		screens.choose("Leaving Salem", words, [["Wave, and go on", go_on]])


func _go_west() -> void:
	screens.close()
	if journey.mount != "":
		journey.mount = riding.best()
	enter("great_road")
	hud.show_message("Lead the wagon west. Keep to the road and it will follow.", 6.0)


## Lets days pass on the road, then builds the next place behind the screen.
func _go(to: String, days: int, distance: int, title: String, words: String, night := "") -> void:
	var happened := journey.travel(days, distance)
	if night != "":
		words = night + "\n\n" + words
	var trouble := Happenings.on_leg(journey)
	if trouble == "":
		_arrive(to, title, words, happened)
	else:
		_meet(trouble, _arrive.bind(to, title, words, happened))


func _arrive(to: String, title: String, words: String, happened: String) -> void:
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
		"The afternoon is going, so you pull off the road and unhitch. Twelve miles today. Alleghany Mountain is a dark line ahead.\n\n%s\n\nIt is %s." % [
			happened, journey.date_text()
		],
		_pitch_camp("Go on to Alleghany Mountain")
	)


func _on_journey_changed() -> void:
	if wagon != null:
		wagon.hitch(journey.team(), journey.team_pairs())
	riding.check()
	if homestead != null:
		_status_hour = homestead.hour
		hud.show_status("%s\n%s\n%s\n%s" % [
			"%s.  %s" % [journey.date_text(), Almanac.WEATHER_WORDS[homestead.weather()]],
			homestead.light_text(), homestead.stores_text() if at_home() or hunt != null else Journey.dollars(journey.money), "\n".join((["Someone is at the gate"] if _caller != null and hunt == null else []) + [homestead.todo() if at_home() else _todo()] + Errands.hints(journey))
		])
		return
	hud.show_status("%s\n%s\n%s" % [
		journey.date_text(), Journey.dollars(journey.money), "\n".join([_todo()] + Errands.hints(journey))
	])


func _todo() -> String:
	if hunt != null:
		if hunt.left_lying():
			return "Dress what you brought down"
		return "Go slowly, stay low, and look for deer. The track leads back"
	if homestead != null and not at_home():
		if homestead.light_left() < 2.0:
			return "The light is going. Ride home"
		if journey.place != "country":
			return "Look around the town. The signpost is the way home"
	elif homestead != null:
		return homestead.todo()
	match journey.place:
		"country":
			if _camped:
				return "Go to the wagon to break camp"
			var ride := journey.ride
			return "%s, about %d miles on%s" % [Route.NAMES[ride["to"]].left(1).to_upper() + Route.NAMES[ride["to"]].substr(1), _miles_left(),
				"" if int(ride["legs"]) == 1 else ".  Day %d of %d" % [int(ride["leg"]) + 1, int(ride["legs"])]]
		"salem", "clifton_forge" when outdoors.hour > 17.4:
			return "The day is over. Sleep at the tavern or in your wagon" if journey.place == "salem" else "The day is over. Sleep in your wagon"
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


## Making camp puts a spot at the wagon and gives the choices for tonight.
func _pitch_camp(going_on: String) -> Array:
	outdoors.hour = maxf(outdoors.hour, 15.5)
	if _wagon_spot != null:
		_wagon_spot.reach = 0.0
	world.spots.append(Spot.new(world.land.by_road(wagon.z, 0.0), "Break camp and go on", _break_camp, 4.4))
	var choices := [[going_on, _break_camp]]
	if _hunted_on != journey.day:
		choices.append(["Hunt in the woods near camp", _go_hunting])
	choices.append(["Walk around camp first", screens.close])
	return choices


## The night goes by, warm or cold, and then the road goes on.
func _break_camp() -> void:
	var words := _night_words()
	match journey.place:
		"great_road":
			_go_up()
			if words != "":
				hud.show_message(words, 7.0)
		"alleghany":
			_go_down(words)
		"new_river":
			_go_to_valley(words)
		"country":
			# Something happens on one of the nights, and not on every one.
			var trouble := Happenings.on_leg(journey) if int(journey.ride["leg"]) == 1 else ""
			if trouble == "":
				_go_on_in_the_morning(words)
			else:
				_meet(trouble, _go_on_in_the_morning.bind(words))


func _go_on_in_the_morning(words: String) -> void:
	screens.close()
	journey.ride["leg"] = int(journey.ride["leg"]) + 1
	enter("country")
	hud.show_message(words if words != "" else world.place.title, 6.0)


func _night_words() -> String:
	var cold := journey.air(3.0) < COLD_NIGHT or Almanac.is_wet(journey.sky(22.0))
	var words := ""
	if outdoors.camping.any_lit():
		journey.strain = maxf(journey.strain - COLD_STRAIN * 0.5, 0.0)
		words = "Everyone slept warm around the fire." if cold else ""
	elif cold:
		journey.strain += COLD_STRAIN
		words = "Nobody lit a fire, and it was a cold night. Everyone is the worse for it."
	journey.heat = 1.0
	journey.wet = 0.0
	return words


## Out into the woods with the rifle, from home or from camp.
func _go_hunting() -> void:
	screens.close()
	if journey.powder_shots() < 1:
		hud.show_message("You have no powder left.", 4.0)
		return
	if homestead != null:
		if homestead.weather() == "blizzard":
			hud.show_message(homestead.why_not("hunt"), 5.0)
			return
		if homestead.light_left() < 1.5:
			hud.show_message("It is too late in the day to go far.", 4.0)
			return
		homestead.hour += WALK_TO_WOODS
	riding.stow()
	var from := 0.0 if homestead != null else wagon.z
	_hunted_on = journey.day
	_build("woods", null)
	var deer: float = homestead.game if homestead != null else 0.8
	hunt = Hunt.new(player, world, journey, outdoors.sounds, deer, homestead.snow if homestead != null else 0.0)
	hunt.said.connect(func(words: String) -> void: hud.show_message(words, 4.0))
	hunt.got.connect(_on_meat)
	world.add_child(hunt)
	world.spots.append(Spot.new(world.land.by_road(world.place.start_z + 5.0, 0.0), "Go home" if homestead != null else "Go back to camp", _end_hunt.bind(from), 3.6))
	_on_journey_changed()
	hud.show_message("They hear you walking and smell you close. Go slowly, and stay low.", 6.0)


func _on_meat(kind: String, pounds: int) -> void:
	var words := "A %s for the pot. That is %d lb of meat." % [kind, pounds]
	if kind == "deer":
		journey.stock["venison"] = journey.count("venison") + pounds / 25
		if homestead != null:
			homestead.game = maxf(homestead.game - 0.1, 0.1)
			homestead.hour += 1.0
		words = "You dress it out and tie up the quarters. That is %d lb of venison." % pounds
	else:
		journey.add_loose_food(pounds)
	journey.changed.emit()
	hud.show_message(words, 5.0)


## Back to where the wagon stands. [param camp_z] is where that is on the road.
func _end_hunt(camp_z: float) -> void:
	if homestead != null:
		homestead.hour += WALK_TO_WOODS
		enter(journey.place)
		var gate: Vector3 = world.land.on_ground(world.scenery.homeplace.wagon_at.x + world.scenery.homeplace._side * 3.0, wagon.z + 3.0)
		player.spawn(gate + Vector3.UP * 0.1, PI)
		return
	var hour := outdoors.hour
	# The way as far as this camp was saved on arriving, so nothing is saved now.
	enter(journey.place, false)
	outdoors.hour = hour
	_camped = true
	wagon.put(camp_z)
	if journey.place == "new_river":
		wagon.limit = -INF
		wagon.lane = 0.0
	if _wagon_spot != null:
		_wagon_spot.reach = 0.0
	player.spawn(world.land.by_road(camp_z, 3.0) + Vector3.UP * 0.1, PI / 2.0)
	wagon.follow(player.global_position, 0.0)
	_pitch_camp("")
	_on_journey_changed()


## One strike of the flint at the fire you live by.
func _light_fire() -> void:
	var problem := homestead.why_not("light")
	if problem != "":
		hud.show_message(problem, 4.0)
		return
	var camping := outdoors.camping
	if not camping.strike_catches() and not homestead.is_built("cabin"):
		hud.show_message(camping.no_spark_words(), 2.5)
		return
	hud.show_message(homestead.work("light"), 4.0)
	world.scenery.homeplace.refresh()
	save()


func _sit_by_fire() -> void:
	screens.close()
	homestead.hour += 1.0
	journey.heat = 1.0
	journey.wet = 0.0
	world.scenery.homeplace.refresh()
	_on_journey_changed()
	hud.show_message("An hour goes by. You are warm and dry.", 4.0)


## Smoking, salting and drying, with the reason beside any that cannot be done.
func _put_food_by() -> void:
	var choices := []
	var cannot: Array[String] = []
	for one: Array in [["smoke", "Smoke meat or fish"], ["salt", "Salt down meat or fish"], ["dry", "Slice and dry pumpkins or potatoes"]]:
		var problem := homestead.why_not(one[0])
		if problem == "":
			choices.append(["%s  (%s)" % [one[1], Homestead.hours_text(homestead.hours_for(one[0]))], func() -> void:
				var words := homestead.work(one[0])
				world.scenery.homeplace.refresh()
				save()
				screens.choose("Putting food by", words, [["Go on", _put_food_by]])])
		else:
			cannot.append("%s: %s" % [one[1], problem])
	choices.append(["Done", screens.close])
	var words := homestead.keeping_text()
	if not cannot.is_empty():
		words += "\n\n" + "\n".join(cannot)
	screens.choose("Putting food by", words, choices)


func _on_struck() -> void:
	match homestead.strike():
		"tree":
			world.scenery.homeplace.refresh()
			hud.show_message("Lightning splits a tree in the yard! There are logs in it, once your ears stop ringing.", 6.0)
		"barn":
			_barn_left = BARN_BURNS
			world.scenery.homeplace.refresh()
			hud.show_message("Lightning hits the barn, and it is on fire! Fill the bucket at the well!", 8.0)
	_on_journey_changed()


func _watch_barn(delta: float) -> void:
	if homestead.ablaze == "" or not at_home() or hunt != null:
		return
	if _barn_left <= 0.0:
		_barn_left = BARN_BURNS
	_barn_left -= delta
	if _barn_left <= 0.0:
		_lose_barn()


func _throw_water() -> void:
	var place: Homeplace = world.scenery.homeplace
	place.bucket = false
	var out := homestead.douse()
	place.refresh()
	outdoors.sounds.play("hiss", 0.7)
	hud.show_message("The fire is out. The roof is scorched, and it is still a barn." if out else "It hisses and shrinks back. More!", 5.0)
	if out:
		save()


## The barn is gone, so the place is built again around you without it.
func _lose_barn() -> void:
	homestead.burn_down()
	var at := player.global_position
	var yaw := player.yaw
	enter(journey.place)
	player.spawn(at, yaw)
	screens.tell("The barn", homestead.news[-1])


func _on_collapsed() -> void:
	if homestead != null:
		homestead.collapse()
		journey.mount = ""
		riding.stow()
		if hunt != null or not at_home():
			enter(homestead.site.where())
		else:
			_wake_up()
		homestead.hour = maxf(homestead.hour, Almanac.sunset(journey.day))
		save()
		screens.choose("Half frozen", "You remember sitting down in it. After that there are hands, and blankets, and somebody saying your name.\n\nThe day is over, and you are the worse for it.", [["Rest", screens.close]])
		return
	journey.strain += 15.0
	journey.heat = 0.6
	journey.wet = 0.0
	var happened := journey.travel(1, 0)
	if hunt != null:
		(world.spots.filter(func(spot: Spot) -> bool: return spot.prompt == "Go back to camp")[0] as Spot).action.call()
	screens.choose("Half frozen", "Your family finds you sitting in it, and gets you under every blanket there is. You lose a day.\n\n%s" % happened, [["Go on", screens.close]])
