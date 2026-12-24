class_name Riding
extends Node
## Your animals under the saddle: who can be ridden, getting up and down, and
## where a horse waits while you are on foot.

## You got up or down, or your horse is somewhere else now.
signal changed

## Places where the wagon has to keep moving, and needs a pair to pull it.
const ON_THE_ROAD: Array[String] = ["country", "great_road", "alleghany", "new_river"]
## How far behind the wagon a horse is tied.
const TIED := 3.7

var player: Player
var hud: Hud
var sounds: Sounds
var journey: Journey
var world: World
## Null when you have come without it.
var wagon: Wagon

## The horse or ox that is out of the team or off its rope, ridden or waiting.
var steed: Steed
var _tied := false
var _spot: Spot
var _was_blown := false


func _init(who: Player, shown_on: Hud, heard: Sounds) -> void:
	name = "Riding"
	player = who
	hud = shown_on
	sounds = heard


func is_up() -> bool:
	return player.steed != null


## What it is called when you talk about it.
static func word(kind: String) -> String:
	return Steed.KINDS[kind]["name"]


## Forgets the last place, just before it is cleared away. Whatever you were
## riding stays in [member Journey.mount].
func leave() -> void:
	player.steed = null
	steed = null
	_spot = null
	_tied = false
	wagon = null
	world = null


## Sets up the animals in a place that was just built, and puts you back in the
## saddle if you rode here.
func arrive(whose: Journey, where: World, with_wagon: Wagon) -> void:
	journey = whose
	world = where
	wagon = with_wagon
	if journey.mount != "" and why_not(journey.mount) == "":
		get_up(journey.mount)
	else:
		journey.mount = ""
		_tie_up()


## Your own saddle horse waits on a rope behind the wagon.
func _tie_up() -> void:
	if journey.count("saddle_horse") < 1:
		return
	_bring("saddle_horse")
	_tied = wagon != null
	if _tied:
		_stand_behind()
	else:
		var at := world.land.by_road(world.place.start_z + 3.0, 3.0)
		steed.park(at, world.spawn_yaw())
	_offer()


func _bring(kind: String) -> void:
	_put_away()
	steed = Steed.new(kind, world.land, journey.plays_woman)
	steed.stepped.connect(func(loud: float) -> void: sounds.play("hoof", loud))
	world.add_child(steed)


func _put_away() -> void:
	if steed == null:
		return
	if _spot != null:
		world.spots.erase(_spot)
		_spot = null
	if player.steed == steed:
		player.steed = null
	steed.queue_free()
	steed = null
	_tied = false


func _offer() -> void:
	_spot = Spot.new(steed.global_position, "Ride the %s" % word(steed.kind), _ride_again, 2.6)
	# People and doors beside a waiting horse are used first.
	_spot.shy = 0.6
	world.spots.append(_spot)


func _ride_again() -> void:
	get_up(steed.kind)


func _stand_behind() -> void:
	var z := wagon.z + TIED
	var at := Vector3(wagon.path_x(z) + 0.9, 0.0, z)
	steed.heading = world.land.heading(z)
	steed.speed = wagon.speed
	var ground := world.land.surface(at.x, at.z)
	if world.place.river_crosses:
		ground = maxf(ground, world.place.river_level - 1.0)
	steed.place(Vector3(at.x, ground, at.z), get_process_delta_time())


## Empty when you can ride one of these now, otherwise the reason you cannot.
func why_not(kind: String, place := journey.place) -> String:
	if journey.count(kind) < 1:
		return "You have no %s to ride." % word(kind)
	if kind != "saddle_horse" and journey.team_pairs() < 2 and journey.home == null and place in ON_THE_ROAD:
		return "They are your only pair, and it takes two to pull the wagon. The livery stable sells saddle horses."
	return ""


## The kinds you own, fastest first.
func can_ride() -> Array[String]:
	var found: Array[String] = []
	for kind: String in Steed.KINDS:
		if journey.count(kind) > 0:
			found.append(kind)
	return found


## The best animal to set out on along [param road], or "" when none can be spared.
func best(road := "country") -> String:
	if is_up() and why_not(steed.kind, road) == "":
		return steed.kind
	for kind in can_ride():
		if why_not(kind, road) == "":
			return kind
	return ""


func get_up(kind: String) -> void:
	var problem := why_not(kind)
	if problem != "":
		hud.show_message(problem, 5.0)
		return
	if steed == null or steed.kind != kind:
		_bring(kind)
		steed.heading = player.yaw
		steed.global_position = player.global_position
	elif _spot != null:
		world.spots.erase(_spot)
		_spot = null
		player.global_position = steed.global_position + Vector3.UP * 0.05
		player.yaw = steed.heading
		player.reset_physics_interpolation()
	_tied = false
	steed.take_rider()
	player.crouching = false
	player.carry(null)
	player.steed = steed
	journey.mount = kind
	_spare()
	hud.show_riding(true)
	changed.emit()


## Down on the ground beside it, on whichever side there is room.
func get_down() -> void:
	if not is_up():
		return
	var body := player.steed
	var at := body.global_position
	var to := _beside(at, body.heading)
	if to == Vector3.INF:
		hud.show_message("There is no room to get down here.")
		return
	player.steed = null
	journey.mount = ""
	body.park(at, body.heading)
	var yaw := player.yaw
	player.spawn(to, yaw)
	hud.show_riding(false)
	_offer()
	changed.emit()


func _beside(at: Vector3, heading: float) -> Vector3:
	var shape := CapsuleShape3D.new()
	shape.radius = 0.3
	shape.height = 1.6
	var ask := PhysicsShapeQueryParameters3D.new()
	ask.shape = shape
	ask.exclude = [player.get_rid()]
	var space := world.get_world_3d().direct_space_state
	for way: Vector3 in [Vector3(-1.05, 0, 0), Vector3(1.05, 0, 0), Vector3(-1.0, 0, 1.0), Vector3(1.0, 0, 1.0), Vector3(0, 0, 2.1), Vector3(0, 0, -2.4)]:
		var to := at + way.rotated(Vector3.UP, heading)
		# On a bridge the ground is far below, so feet go at the horse's level.
		to.y = maxf(world.land.height(to.x, to.z), at.y - 0.6) + 0.12
		if world.land.water_depth(to.x, to.z) > Player.WADING_DEPTH and at.y < world.place.river_level + 0.9:
			continue
		ask.transform = Transform3D(Basis.IDENTITY, to + Vector3.UP * 1.05)
		if space.intersect_shape(ask, 1).is_empty():
			return to
	return Vector3.INF


## Back on foot with everything where it belongs: the ox in its team, and the
## saddle horse on its rope.
func stow() -> void:
	if journey == null:
		return
	var was_up := is_up()
	journey.mount = ""
	if world == null:
		return
	_put_away()
	_spare()
	_tie_up()
	if was_up:
		hud.show_riding(false)
	changed.emit()


## True when the one you are riding, or left standing, belongs to the team.
func has_one_of_team() -> bool:
	return steed != null and steed.kind != "saddle_horse"


func _spare() -> void:
	if wagon != null:
		wagon.spare = 1 if has_one_of_team() else 0


## Buying and selling can change what there is to ride.
func check() -> void:
	if journey == null or world == null:
		return
	if steed != null and journey.count(steed.kind) < 1:
		stow()
	elif steed == null and journey.count("saddle_horse") > 0:
		_tie_up()
	_spare()


## What the wagon's menu offers: [words, what to do]. [param close] shuts it.
func choices(close: Callable) -> Array:
	var found := []
	if has_one_of_team():
		found.append(["Put the %s back with the team" % word(steed.kind), func() -> void:
			close.call()
			stow()])
	for kind in can_ride():
		if kind != "saddle_horse" and not (steed != null and steed.kind == kind):
			found.append(["Ride one of the %s" % kind, func() -> void:
				close.call()
				get_up(kind)])
	return found


func _process(_delta: float) -> void:
	if world == null or steed == null:
		return
	if _tied and wagon != null:
		_stand_behind()
		steed.step(_delta)
	if _spot != null:
		_spot.at = steed.global_position
	if is_up() and steed.blown != _was_blown:
		_was_blown = steed.blown
		if steed.blown:
			hud.show_message("Your %s is blown. Let it go easy for a while." % word(steed.kind), 4.0)
