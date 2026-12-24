class_name Camping
extends Node3D
## Fires you light yourself, and the dry sticks to light them with. One of
## these is made for each place.

signal said(words: String)
## Something changed that should be saved or shown.
signal changed

const REACH := 5.5
const STICKS_TO_LAY := 3
## Seconds one load of wood or armful of sticks burns in dry weather.
const BURNS := 210.0
const LONGEST := 640.0
## How often a strike of the flint catches.
const CATCHES := {"clear": 0.5, "cloudy": 0.5, "fog": 0.4, "snow": 0.34, "rain": 0.25, "thunder": 0.14, "downpour": 0.12, "blizzard": 0.14}
## How much faster the weather burns or beats a fire down.
const EATS := {"rain": 1.6, "snow": 1.2, "thunder": 2.6, "downpour": 3.5, "blizzard": 2.6}


class Fire:
	var at: Vector3
	var left := 0.0
	var wood: Node3D
	var flames: Node3D
	var spot: Spot


var journey: Journey
var world: World
## Set while you are on your own land, where the woodpile feeds the fires.
var home: Homestead
var fires: Array[Fire] = []
var sky := "clear"
var sounds: Sounds

var _bundles := {}


func _init(whose: Journey, where: World, homestead: Homestead) -> void:
	name = "Camping"
	journey = whose
	world = where
	home = homestead


## Leaves bundles of fallen sticks around, each time in the same places.
func scatter_sticks(spots: Array[Vector3]) -> void:
	for at in spots:
		var kit := MeshKit.new()
		for i in 7:
			var turned := Basis(Vector3.UP, i * 0.9 + at.x) * Basis(Vector3.RIGHT, PI / 2.0 + 0.08 * (i % 3 - 1))
			kit.cone(0.022, 0.012, 0.75 + 0.1 * (i % 3), 5, Vector3(0.05 * (i % 3), 0.05 + 0.03 * i, 0.04 * i - 0.1), MeshKit.snowy(Color(0.36, 0.28, 0.21).lightened(0.06 * (i % 2))), turned)
		var node := kit.node(MeshKit.weathered())
		node.position = at
		add_child(node)
		world.mow(at, Vector2(1.4, 1.4))
		var spot := Spot.new(at, "Gather dry sticks", _gather.bind(at), 2.4)
		world.spots.append(spot)
		_bundles[at] = [node, spot]


func _gather(at: Vector3) -> void:
	world.spots.erase(_bundles[at][1])
	_bundles[at][0].queue_free()
	_bundles.erase(at)
	journey.sticks += 3
	changed.emit()
	said.emit("You gather an armful of dry sticks. You have %d." % journey.sticks)


func has_fuel() -> bool:
	return home.wood > 0 if home != null else journey.sticks >= STICKS_TO_LAY


func _use_fuel() -> void:
	if home != null:
		home.wood -= 1
	else:
		journey.sticks -= STICKS_TO_LAY
	changed.emit()


## Lays a fire on the ground at [param at], ready to light.
func lay(at: Vector3) -> void:
	for fire in fires:
		if fire.at.distance_to(at) < 3.0:
			said.emit("There is a fire laid here already.")
			return
	if world.land.water_depth(at.x, at.z) > 0.0:
		said.emit("Not in the water.")
		return
	if not has_fuel():
		said.emit("You have no wood for a fire. Split some at the block." if home != null
			else "A fire takes %d dry sticks, and you have %d. Look for fallen branches." % [STICKS_TO_LAY, journey.sticks])
		return
	_use_fuel()
	var fire := Fire.new()
	fire.at = at
	var kit := MeshKit.new()
	for i in 8:
		kit.ball(Vector3(0.16, 0.13, 0.16), Vector3(cos(i * 0.785) * 0.5, 0.06, sin(i * 0.785) * 0.5), Builder.STONE.darkened(0.05 * (i % 3)))
	for i in 5:
		kit.cone(0.045, 0.035, 0.8, 6, Vector3.UP * (0.12 + 0.03 * i), Color(0.30, 0.22, 0.16), Basis(Vector3.UP, i * 1.25) * Basis(Vector3.RIGHT, 1.3))
	fire.wood = kit.node(MeshKit.weathered())
	fire.wood.position = at
	add_child(fire.wood)
	world.mow(at, Vector2(2.2, 2.2))
	fire.spot = Spot.new(at, "Strike the flint", _strike.bind(fire), 2.6)
	world.spots.append(fire.spot)
	fires.append(fire)
	said.emit("You lay a fire. Now strike a spark.")


## One strike of the flint. Whether it catches depends on the weather.
func strike_catches() -> bool:
	journey.strikes += 1
	if sounds != null:
		sounds.play("strike", 0.5)
	return Almanac._luck(journey.land_seed, journey.day, 300 + journey.strikes).randf() < float(CATCHES.get(sky, 0.4))


func no_spark_words() -> String:
	if sky in ["downpour", "thunder", "rain"]:
		return "Sparks, and then the rain finds them. Try again."
	if sky == "blizzard":
		return "The wind takes the spark. Try again."
	return "Sparks, but the tinder does not catch. Try again."


func _strike(fire: Fire) -> void:
	if not strike_catches():
		said.emit(no_spark_words())
		return
	fire.left = BURNS
	fire.flames = Builder.campfire(fire.at)
	add_child(fire.flames)
	fire.spot.prompt = "Put more wood on"
	fire.spot.action = feed.bind(fire)
	said.emit("It catches. Keep close to it and get warm.")
	changed.emit()


func feed(fire: Fire) -> void:
	if fire.left > LONGEST - BURNS:
		said.emit("It is burning high already.")
	elif not has_fuel():
		said.emit("You have nothing left to burn." if home != null else "You need %d sticks, and you have %d." % [STICKS_TO_LAY, journey.sticks])
	else:
		_use_fuel()
		fire.left += BURNS
		said.emit("The fire climbs.")


func _process(delta: float) -> void:
	for fire in fires.duplicate():
		if fire.left <= 0.0:
			continue
		fire.left -= delta * float(EATS.get(sky, 1.0))
		if fire.left <= 0.0:
			_burn_out(fire)


func _burn_out(fire: Fire) -> void:
	fire.flames.queue_free()
	fire.wood.queue_free()
	world.spots.erase(fire.spot)
	fires.erase(fire)
	if sounds != null and Almanac.is_wet(sky):
		sounds.play("hiss", 0.4)
	said.emit("The rain puts your fire out." if Almanac.is_wet(sky) else "Your fire burns down to ashes.")
	changed.emit()


func any_lit() -> bool:
	return fires.any(func(fire: Fire) -> bool: return fire.left > 0.0)


## How much warmth reaches [param from], from 0 to 1.
func warmth_at(from: Vector3) -> float:
	var most := 0.0
	for fire in fires:
		if fire.left > 0.0:
			most = maxf(most, glow(fire.at, from))
	return most


static func glow(fire: Vector3, from: Vector3) -> float:
	return smoothstep(REACH, 1.8, Vector2(fire.x - from.x, fire.z - from.z).length())
