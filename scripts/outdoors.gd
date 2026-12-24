class_name Outdoors
extends Node
## The weather as it reaches you: the sky over the place you are in, how cold
## and wet you get, the fires near you, and lightning.

## You cannot go on any longer in the cold.
signal collapsed
## Lightning came down close to your house.
signal struck

const TOWNS: Array[String] = ["salem", "clifton_forge"]
const STORM_SETTLES := 14.0
## Rough seconds in the weather for each hour of outdoor work.
const WORK_SECONDS := 13.0

var player: Player
var hud: Hud
var sounds := Sounds.new()
var journey: Journey
var world: World
var homestead: Homestead
## The fires you have laid here.
var camping: Camping
## The time of day away from home. At home it is kept by the homestead.
var hour := 10.0
var sky := "clear"
## Standing under a roof.
var indoors := false

var _to_flash := 0.0
var _storm_seconds := 0.0
var _was_cold := 1.0
var _was_wet := 0.0
var _luck := RandomNumberGenerator.new()


func _init(who: Player, shown_on: Hud) -> void:
	name = "Outdoors"
	player = who
	hud = shown_on
	add_child(sounds)


## Starts watching over a place that was just built. [param sticks] is where
## dry wood has fallen, and [param own_land] is true at home.
func arrive(whose: Journey, where: World, home: Homestead, own_land: bool, sticks: Array[Vector3]) -> void:
	journey = whose
	world = where
	homestead = home
	camping = Camping.new(journey, world, homestead if own_land else null)
	camping.sounds = sounds
	camping.said.connect(func(words: String) -> void: hud.show_message(words, 4.5))
	camping.changed.connect(func() -> void: journey.changed.emit())
	world.add_child(camping)
	camping.scatter_sticks(sticks)
	_was_cold = 1.0
	_storm_seconds = 0.0
	_look_up()


func now() -> float:
	return homestead.hour if homestead != null else hour


func _look_up() -> void:
	sky = journey.sky(now())
	camping.sky = sky


## Puts a fire on the ground a step ahead of the player.
func lay_fire() -> void:
	if indoors:
		hud.show_message("Not in here.")
		return
	var ahead := player.global_position + Vector3.FORWARD.rotated(Vector3.UP, player.yaw) * 1.5
	camping.lay(world.land.on_ground(ahead.x, ahead.z))


func _process(delta: float) -> void:
	if world == null:
		return
	if homestead == null:
		hour = minf(hour + delta / 75.0, maxf(Almanac.sunset(journey.day) + 0.6, hour))
		world.set_time(journey.day, hour, sky)
	_look_up()
	indoors = world.scenery != null and world.scenery.room_at(player.global_position) != null
	var fire := warmth()
	sounds.set_around(sky, indoors, fire)
	_feel(delta, fire)
	_watch_storm(delta)


## How much of a fire's warmth reaches you, from 0 to 1.
func warmth() -> float:
	var most := camping.warmth_at(player.global_position)
	if camping.home != null and homestead.hearth:
		var place: Homeplace = world.scenery.homeplace
		most = maxf(most, 0.9 if place.in_house(player.global_position) else Camping.glow(place.fire_at(), player.global_position))
	return most


func _feel(delta: float, fire: float) -> void:
	if camping.home == null and TOWNS.has(world.place.id):
		hud.show_cold("", 0.0)
		return
	var pace := Vector2(player.velocity.x, player.velocity.z).length()
	Exposure.step(journey, delta, journey.air(now()), sky, indoors, fire, pace > 1.0)
	hud.show_cold(Exposure.words(journey), clampf((Exposure.COLD - journey.heat) / Exposure.COLD, 0.0, 1.0))
	if journey.heat <= 0.0:
		journey.heat = 0.6
		collapsed.emit()
	elif journey.heat < Exposure.FREEZING and _was_cold >= Exposure.FREEZING:
		hud.show_message("Your hands have stopped answering. Get to a fire now.", 6.0)
	elif journey.heat < Exposure.COLD and _was_cold >= Exposure.COLD:
		hud.show_message("The cold is getting into you. Find a fire or a roof%s." % (", or lay a fire (%s)" % hud.button("lay_fire") if camping.has_fuel() else ""), 6.0)
	elif journey.wet > 0.7 and _was_wet <= 0.7:
		hud.show_message("You are wet through. Wet clothes draw the heat out of you.", 5.0)
	_was_cold = journey.heat
	_was_wet = journey.wet


## Hours of work out in the weather, all at once. It never finishes you.
func work(hours: float) -> void:
	if indoors:
		return
	Exposure.step(journey, hours * WORK_SECONDS, journey.air(now()), journey.sky(now()), false, warmth() * 0.5, true)
	journey.heat = maxf(journey.heat, 0.12)


func _watch_storm(delta: float) -> void:
	if sky != "thunder":
		_storm_seconds = 0.0
		_to_flash = 3.0
		return
	_storm_seconds += delta
	_to_flash -= delta
	if _to_flash > 0.0:
		return
	_to_flash = _luck.randf_range(6.0, 22.0)
	if camping.home != null and homestead.struck_on != journey.day and _storm_seconds > STORM_SETTLES:
		bolt(0.1)
		struck.emit()
	else:
		bolt(_luck.randf_range(0.5, 4.0))


## Lightning so many kilometers off, and its thunder after it.
func bolt(kilometers: float) -> void:
	world.lightning()
	sounds.thunder(kilometers)
