extends Node3D
## Runs one journey: puts the player in each place and answers what they do there.

const CAMP_Z := -150.0
const SUMMIT_Z := -128.0
const NORTH_DAYS := 4
const NORTH_MILES := 50

var journey: Journey
var world: World
var wagon: Wagon

var _camped := false
var _watered := false
var _wagon_spot: Spot
var _team_words := ""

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
	world.build(Place.named(place_id, journey.land_seed))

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

	player.land = world.land
	player.spawn(world.spawn_point(), world.spawn_yaw())
	_on_journey_changed()


func _physics_process(delta: float) -> void:
	if journey.place == "salem":
		return
	wagon.burden = float(journey.load_pounds()) / maxf(journey.can_haul(), 1.0)
	wagon.follow(player.global_position, delta)
	if journey.place == "alleghany":
		_watch_the_climb()
	if journey.place == "great_road" and not _camped and wagon.nose_z() < CAMP_Z + 12.0:
		_camped = true
		_make_camp()


func _process(_delta: float) -> void:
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


func _reach_summit() -> void:
	var happened := journey.travel(1, 10)
	screens.choose(
		"The top of Alleghany Mountain",
		"The road levels, and the team stands and blows. Behind you is the valley you came from. Ahead the land rolls away west toward Christiansburg.\n\nYou camp where you are. %s\n\nIt is %s. This is as far as the road goes in this version. The New River comes next." % [
			happened, journey.date_text()
		],
		[
			["Look around", screens.close],
			["Start a new journey on new land", func() -> void: start_over(randi_range(1850, 999999))],
		]
	)
	screens.on_cancel(screens.close)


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
		"spring":
			_water_team()
		"forge_roads":
			_leave_forge()
		_:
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
			return "Go and look around" if _camped else _breath_words()
		"clifton_forge":
			return "Look around the ironworks, then find the signpost"
	return "Go to the wagon to break camp" if _camped else "Lead the wagon west"
