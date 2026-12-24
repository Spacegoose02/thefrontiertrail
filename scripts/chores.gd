class_name Chores
extends Node3D
## The jobs you have taken on, as things in the world: an ox to find, logs to
## split, a fire to keep hot, iron to carry. [Errands] keeps the rules.

signal said(words: String, seconds: float)

const BLOCK := Vector2(51.6, -9.8)
const SHED := Vector2(-8.4, -10.8)
const HAMMER := Vector2(-19.6, 13.6)
const OX_SPEED := 2.3
## How hot the fire can be and still be right, and how long it has to stay so.
const HEAT := Vector2(0.55, 0.85)
const HOLD_SECONDS := 12.0

var _town: Town
var _builder: Builder
var _land: Land
var _journey: Journey
var _spots: Array[Spot] = []
var _drawn := ""
var _luck := RandomNumberGenerator.new()
## The ox, once it is following you.
var _ox: Node3D
var _step := 0.0
var _heat := 0.2
var _held := 0.0
var _bellows: Spot
var _swings := 0
var _carrying := false
var _wait := 0.0


func _init(town: Town, builder: Builder, journey: Journey) -> void:
	name = "Chores"
	_town = town
	_builder = builder
	_land = builder.land
	_journey = journey


func _exit_tree() -> void:
	var player := _player()
	if player != null:
		player.carry(null)


func _player() -> Player:
	return get_viewport().get_camera_3d().get_parent() as Player if is_inside_tree() and get_viewport().get_camera_3d() != null else null


func _spot(at: Vector3, words: String, does: Callable, reach := 2.8) -> Spot:
	var spot := Spot.new(at, words, does, reach)
	_spots.append(spot)
	_builder.world.spots.append(spot)
	return spot


## Which jobs are on, and how far along. When it changes, everything is put out again.
func _now() -> String:
	var words := str(_carrying)
	for job: String in ["stray", "bellows", "wood", "herbs", "pigs"]:
		if Errands.is_on(_journey, job):
			words += "%s%d" % [job, Errands.step(_journey, job)]
	return words


func _process(delta: float) -> void:
	_wait = maxf(_wait - delta, 0.0)
	if _now() != _drawn:
		refresh()
	if _bellows != null:
		_tend_fire(delta)
	if _ox != null and Errands.step(_journey, "stray") == 1:
		_lead_ox(delta)


func refresh() -> void:
	_drawn = _now()
	for spot in _spots:
		_builder.world.spots.erase(spot)
	_spots.clear()
	_bellows = null
	for child in get_children():
		if child != _ox:
			child.queue_free()
	if _town.id == "salem":
		_put_out_wood()
		if Errands.is_on(_journey, "stray") or _ox != null:
			_put_out_ox()
		if Errands.is_on(_journey, "herbs"):
			_put_out_bushes()
		if Errands.is_on(_journey, "bellows") and Errands.step(_journey, "bellows") == 0:
			var room := _builder.room("smithy")
			_bellows = _spot(room.spot(2.9, -0.7), "Pump the bellows", _pump, 2.0)
			_heat = 0.2
	elif Errands.is_on(_journey, "pigs"):
		_put_out_iron()


## The block, with an axe in it, whether or not you have been asked to use it.
func _put_out_wood() -> void:
	var at := _land.by_road(BLOCK.x, BLOCK.y)
	var kit := MeshKit.new()
	kit.of(MeshKit.BARK).cone(0.24, 0.26, 0.46, 14, Vector3(0, 0.2, 0), Builder.LOG)
	var on := Errands.is_on(_journey, "wood")
	var split := Errands.step(_journey, "wood") if on else 0
	if on and split < Errands.LOGS:
		kit.cone(0.10, 0.10, 0.42, 12, Vector3(0, 0.64, 0), Builder.LOG.lightened(0.06))
		_spot(at, "Swing the axe", _swing, 2.6).shy = -0.6
	else:
		var lean := Basis(Vector3.BACK, 0.9)
		kit.of(MeshKit.WOOD).limb([Vector3(0.02, 0.47, 0), Vector3(-0.42, 0.98, 0)], [0.016, 0.019], Color(0.52, 0.39, 0.24), 8)
		kit.of(MeshKit.SMOOTH, 0.5).box(Vector3(0.20, 0.10, 0.03), Vector3(0.0, 0.47, 0), Color(0.24, 0.24, 0.25), lean)
	kit.of(MeshKit.BARK)
	for i in Errands.LOGS - split - 1 if on else 0:
		kit.cone(0.10, 0.10, 0.44, 12, Vector3(0.9 + 0.22 * (i % 2), 0.10 + 0.19 * (i / 2), -0.15), Builder.LOG, Basis(Vector3.RIGHT, PI / 2.0))
	kit.of(MeshKit.WOOD)
	for i in 6 + split * 4:
		var row := i % 8
		kit.box(Vector3(0.12, 0.09, 0.42), Vector3(-1.5 + row * 0.135, 0.06 + 0.10 * (i / 8), 0.5), Builder.BOARD.lightened(0.05 * (i % 3)), Basis(Vector3.BACK, 0.35 * (i % 3)))
	var node := kit.node()
	node.position = at
	add_child(node)
	_builder.world.mow(at, Vector2(3.6, 2.4))


func _swing() -> void:
	if _wait > 0.0:
		return
	_wait = 0.55
	_town.play("chop", _land.by_road(BLOCK.x, BLOCK.y) + Vector3.UP * 0.6)
	_swings += 1
	if _swings % 2 == 1:
		said.emit("The axe bites and sticks. Once more.", 1.5)
		return
	var done := Errands.step(_journey, "wood") + 1
	Errands.advance(_journey, "wood", done)
	said.emit("That is the last of it. Go and tell Mrs. Crane." if done >= Errands.LOGS else "It falls in two.", 3.0)


## Where the ox has wandered to. It is different on every new journey.
func _ox_start() -> Vector3:
	_luck.seed = hash([_journey.land_seed, "stray"])
	return _land.by_road(_luck.randf_range(-128.0, -108.0), _luck.randf_range(18.0, 38.0) * (1.0 if _luck.randf() < 0.5 else -1.0))


func _put_out_ox() -> void:
	if _ox == null:
		_ox = Wagon.beast(false, 1)
		add_child(_ox)
		_ox.position = _ox_start()
		_ox.rotation.y = 1.1
		# Loaded half way home, he has gone back to his grass.
		if Errands.step(_journey, "stray") == 1:
			_journey.ties["jobs"]["stray"]["step"] = 0
			_drawn = _now()
	if Errands.is_on(_journey, "stray") and Errands.step(_journey, "stray") == 0:
		_spot(_ox.position, "Take hold of the rope", func() -> void:
			Errands.advance(_journey, "stray", 1)
			said.emit("He sighs, and comes along. Lead him back to the livery.", 5.0), 3.4)


func _lead_ox(delta: float) -> void:
	var player := _player()
	if player == null:
		return
	var to := (player.global_position - _ox.position) * Vector3(1, 0, 1)
	var pace := 0.0
	if to.length() > 2.7:
		pace = clampf((to.length() - 2.5) * 1.4, 0.4, OX_SPEED)
		_ox.rotation.y = lerp_angle(_ox.rotation.y, atan2(-to.x, -to.z), 1.0 - exp(-3.0 * delta))
		_ox.position += Vector3.FORWARD.rotated(Vector3.UP, _ox.rotation.y) * pace * delta
		_ox.position.y = _land.height(_ox.position.x, _ox.position.z)
	_step += pace * delta * 2.6
	for leg: Node3D in _ox.get_meta("legs"):
		leg.rotation.x = sin(_step + float(leg.get_meta("phase"))) * 0.36 * minf(pace, 1.0)
	var yard := _land.by_road(-33.0, -7.5)
	if _ox.position.distance_to(yard) < 8.0:
		Errands.advance(_journey, "stray", 2)
		said.emit("The ox walks into the yard as if it had been his own idea.", 5.0)


## Four bushes in flower, away from the houses.
func _bushes() -> Array[Vector3]:
	_luck.seed = hash([_journey.land_seed, "bushes"])
	var found: Array[Vector3] = []
	for one: Vector2 in [Vector2(92.0, 24.0), Vector2(78.0, -32.0), Vector2(-88.0, 26.0), Vector2(-96.0, -24.0)]:
		found.append(_land.by_road(one.x + _luck.randf_range(-7.0, 7.0), one.y * _luck.randf_range(0.9, 1.35)))
	return found


func _put_out_bushes() -> void:
	var picked: Array = _journey.ties["jobs"]["herbs"].get_or_add("picked", [])
	var places := _bushes()
	var bark := Color(0.36, 0.31, 0.26)
	for i in places.size():
		var luck := RandomNumberGenerator.new()
		luck.seed = i + 5
		var kit := MeshKit.new()
		for k in 15:
			var out := Vector3(cos(k * 2.4), 0, sin(k * 2.4)) * luck.randf_range(0.45, 1.05)
			var top := out + Vector3.UP * luck.randf_range(1.3, 2.3)
			var mid := out * 0.35 + Vector3.UP * top.y * 0.5
			kit.of(MeshKit.BARK).limb([out * 0.06, mid, top], [0.026, 0.018, 0.006], bark, 6)
			kit.of(MeshKit.SMOOTH)
			for n in 11:
				var along := luck.randf_range(0.25, 1.0)
				var at := (out * 0.06).lerp(mid, along * 2.0) if along < 0.5 else mid.lerp(top, along * 2.0 - 1.0)
				at += Vector3(luck.randf_range(-0.05, 0.05), luck.randf_range(-0.03, 0.05), luck.randf_range(-0.05, 0.05))
				# Each flower is a few crooked yellow threads.
				for thread in 4:
					var way := Vector3(luck.randf_range(-1, 1), luck.randf_range(-0.6, 1), luck.randf_range(-1, 1)).normalized()
					kit.limb([at, at + way * 0.035, at + way * 0.055 + Vector3.UP * 0.012], [0.005, 0.005, 0.003], Color("e3b52c"), 4)
		var node := kit.node()
		node.position = places[i]
		add_child(node)
		_builder.world.mow(places[i], Vector2(1.6, 1.6))
		if not picked.has(i):
			_spot(places[i], "Cut some witch hazel", func() -> void:
				picked.append(i)
				Errands.advance(_journey, "herbs", picked.size())
				said.emit("That is all four. Dr. Pell will be pleased." if picked.size() >= Errands.BUSHES else "The bark peels away clean, and smells sharp and sweet.", 4.0), 2.8)


func _pump() -> void:
	if _town.where("rusk") not in ["anvil", "bellows"]:
		said.emit("Mr. Rusk is not here. No use heating iron for nobody.", 3.0)
		return
	_heat = minf(_heat + 0.13, 1.1)


## The fire cools all the time. Kept right for long enough, the tire is drawn.
func _tend_fire(delta: float) -> void:
	_heat = maxf(_heat - delta * 0.17, 0.0)
	var right := _heat >= HEAT.x and _heat <= HEAT.y
	if right:
		_held += delta
	elif _heat > HEAT.y:
		_held = maxf(_held - delta, 0.0)
	var word := "too cold" if _heat < HEAT.x else ("too hot" if _heat > HEAT.y else "just right")
	_bellows.prompt = "Pump the bellows    The fire is %s    Tire %d%%" % [word, int(minf(_held / HOLD_SECONDS, 1.0) * 100.0)]
	if _held >= HOLD_SECONDS:
		_held = 0.0
		Errands.advance(_journey, "bellows", 1)
		said.emit("Mr. Rusk holds up the tire, turns it, and grunts.", 4.0)


func _bar() -> MeshKit:
	var kit := MeshKit.new()
	kit.of(MeshKit.ROCK).limb([Vector3(-0.38, 0, 0), Vector3(-0.30, 0.01, 0), Vector3(0.30, 0.01, 0), Vector3(0.38, 0, 0)], [0.04, 0.062, 0.062, 0.04], Color(0.20, 0.19, 0.19), 9, 0.8)
	return kit


func _put_out_iron() -> void:
	var moved := Errands.step(_journey, "pigs")
	var left := Errands.PIGS - moved - int(_carrying)
	for stack: Array in [[SHED, left], [HAMMER, moved]]:
		var spot: Vector2 = stack[0]
		for i: int in stack[1]:
			var bar := _bar().node()
			bar.position = _land.by_road(spot.x, spot.y) + Vector3(0.16 * (i % 2), 0.07 + 0.11 * (i / 2), 0.15 * (i % 2))
			add_child(bar)
	if _carrying:
		_spot(_land.by_road(HAMMER.x, HAMMER.y), "Set the iron down", _set_down, 3.2)
	elif left > 0:
		_spot(_land.by_road(SHED.x, SHED.y), "Pick up a pig of iron", _pick_up)


func _pick_up() -> void:
	_carrying = true
	_player().carry(_bar().node(), 0.55)
	said.emit("A hundred pounds. The hammer is over by the river.", 4.0)


func _set_down() -> void:
	_carrying = false
	_player().carry(null)
	_town.play("anvil", _land.by_road(HAMMER.x, HAMMER.y))
	var moved := Errands.step(_journey, "pigs") + 1
	Errands.advance(_journey, "pigs", moved)
	said.emit("That is all of it. Go and tell Mr. Teague." if moved >= Errands.PIGS else "%d of %d." % [moved, Errands.PIGS], 3.5)
