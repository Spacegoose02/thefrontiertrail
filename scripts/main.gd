extends Node3D
## Runs one journey: puts the player in each place and answers what they do there.

const CAMP_Z := -150.0
const NORTH_DAYS := 4
const NORTH_MILES := 50

var journey: Journey
var world: World
var wagon: Wagon

var _camped := false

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

	player.land = world.land
	player.spawn(world.spawn_point(), world.spawn_yaw())
	_on_journey_changed()


func _physics_process(delta: float) -> void:
	if journey.place == "salem":
		return
	wagon.follow(player.global_position, delta)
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
		"The light is going, so you pull off the road and unhitch. Twelve miles today. Alleghany Mountain is a dark line ahead.\n\n%s\n\nIt is %s. This is as far as the road goes in this version. The mountain comes next." % [
			happened, journey.date_text()
		],
		[
			["Walk around camp", screens.close],
			["Start a new journey on new land", func() -> void: start_over(randi_range(1850, 999999))],
		]
	)
	screens.on_cancel(screens.close)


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
		"clifton_forge":
			return "Look around the ironworks, then find the signpost"
	return "Camp for the night" if _camped else "Lead the wagon west"
