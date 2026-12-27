class_name Fishing
extends Node3D
## Fishing from the bank. You cast, wait for the cork to go under, strike, and
## play the fish until it tires. It asks the [Land] only where the water is, how
## deep, and which way it runs, so it works on any river, wherever it lies.

signal said(words: String, seconds: float)
## Something worth saving has changed.
signal changed

## What is going on. HELD is a fish out of the water and in your hands.
enum { AWAY, READY, DRAWING, FLYING, OUT, NIBBLING, TAKEN, FIGHTING, HELD }

const NEAREST := 3.5
const FARTHEST := 15.0
const DRAW_SECONDS := 1.1
## The most line there is, in meters.
const LINE := 26.0
## Water shallower than this is as good as dry land.
const SHALLOWEST := 0.12
## How near a fish must come before you can lift it out.
const LANDING := 2.6
const STONES := 16
## A long stretch of country has more bank to look along.
const STONES_LONG := 48
## How much each fish taken thins out the water, and how much comes back in a day.
const THINS := 0.07
const RETURNS := 0.10

var player: Player
var world: World
var journey: Journey
var sounds: Sounds
var sky := "clear"
var hour := 12.0
var state := AWAY
var bait := "worms"
## The fish that is biting, on the line or in your hands.
var fish: Fish
## Where the cork is, or the fish that has taken it under.
var at := Vector3.ZERO
## How tight the line is. It parts at 1.
var strain := 0.0
## What strength the fish has left, from 1 down to 0.
var vigor := 1.0
var running := false
## Which way the fish pulls as you see it: -1 for left and 1 for right.
var way := 1.0
## How far back the pole is drawn for a cast, from 0 to 1.
var power := 0.0
## Places where fish are lying near you. They give themselves away by rising.
var lies: Array[Vector3] = []
var luck := RandomNumberGenerator.new()

var _pole: Pole
var _held := false
var _baited := false
var _until := 0.0
var _tugs := 0
var _waited := 0.0
var _wary := 0.0
var _slack := 0.0
var _parting := 0.0
var _from := Vector3.ZERO
var _to := Vector3.ZERO
var _flight := 0.0
var _flight_long := 1.0
var _rise := 3.0
var _lies_from := Vector3.INF
var _dip := 0.0
var _click := 0.0
var _splash := 0.0
var _water_near := false
var _look := 0.0
var _time := 0.0
var _stones_day := -1
var _cork := Node3D.new()
var _line := MeshInstance3D.new()
var _strand := ImmediateMesh.new()
var _body: Node3D
var _rings: Array[MeshInstance3D] = []
var _ring_ages: Array[float] = []
var _stones: Array[Spot] = []


func _init(who: Player, where: World, whose: Journey, sound: Sounds) -> void:
	name = "Fishing"
	physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player = who
	world = where
	journey = whose
	sounds = sound
	luck.randomize()


func _ready() -> void:
	var kit := MeshKit.new()
	kit.of(MeshKit.SMOOTH).ball(Vector3(0.045, 0.036, 0.045), Vector3.ZERO, Color(0.66, 0.47, 0.28))
	kit.cone(0.012, 0.006, 0.15, 8, Vector3.UP * 0.095, Color(0.93, 0.90, 0.82))
	kit.cone(0.014, 0.012, 0.045, 8, Vector3.UP * 0.155, Color(0.75, 0.16, 0.10))
	_cork.add_child(kit.node())
	_cork.visible = false
	add_child(_cork)
	var thread := StandardMaterial3D.new()
	thread.albedo_color = Color(0.80, 0.77, 0.68)
	thread.cull_mode = BaseMaterial3D.CULL_DISABLED
	_line.mesh = _strand
	_line.material_override = thread
	_line.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	_line.custom_aabb = AABB(Vector3.ONE * -500.0, Vector3.ONE * 1000.0)
	add_child(_line)
	var ripple := ShaderMaterial.new()
	ripple.shader = preload("res://shaders/ripple.gdshader")
	ripple.render_priority = 1
	for i in 6:
		var ring := MeshInstance3D.new()
		var flat := PlaneMesh.new()
		flat.size = Vector2.ONE * 2.6
		ring.mesh = flat
		ring.material_override = ripple
		ring.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		ring.visible = false
		add_child(ring)
		_rings.append(ring)
		_ring_ages.append(1.0)
	_turn_stones_back()


func _exit_tree() -> void:
	put_away()


static func is_water_here(place: Place) -> bool:
	return place.river_crosses or place.river_offset != 0.0


func is_out() -> bool:
	return state != AWAY


## True when the player stands close enough to the water to think of fishing.
func near_water() -> bool:
	return _water_near and not _carried()


## Hands are full, on a wagon out in the water or on an animal's back.
func _carried() -> bool:
	return player.riding or player.steed != null


func _water_within(reach: float) -> bool:
	var from := player.global_position
	for ring in 4:
		for i in 12:
			var toward := Vector2.from_angle(i * TAU / 12.0) * reach * (ring + 1) / 4.0
			if world.land.water_depth(from.x + toward.x, from.z + toward.y) > 0.25:
				return true
	return false


## Takes the pole out, or puts it back.
func toggle() -> void:
	if state == HELD:
		keep()
	elif state != AWAY:
		put_away()
	elif _carried():
		said.emit("Not from up here.", 2.5)
	elif not _water_within(FARTHEST):
		said.emit("There is no water near enough to fish.", 2.5)
	elif journey.hooks_left() < 1:
		said.emit("You have no hooks left. A store sells hooks and line.", 4.0)
	else:
		_pole = Pole.new(journey.plays_woman)
		player.camera.add_child(_pole)
		state = READY
		# So that a button already held down does not start a cast.
		_held = true
		_baited = false
		_choose_bait()
		_find_lies()


func put_away() -> void:
	if state in [FIGHTING, TAKEN]:
		_lose_hook()
	state = AWAY
	fish = null
	_forget_body()
	_cork.visible = false
	_strand.clear_surfaces()
	if is_instance_valid(_pole):
		_pole.queue_free()
	_pole = null


## ---- Bait ----

func bait_left(which: String) -> int:
	if which == "dough":
		return 99 if journey.food_pounds() > 0.0 else 0
	return int(journey.bait.get(which, 0))


## Keeps to the bait in use while there is any, and otherwise takes the next.
func _choose_bait() -> void:
	for which: String in [bait] + Fish.BAITS:
		if bait_left(which) > 0:
			bait = which
			return


func next_bait() -> void:
	if not state in [READY, OUT]:
		return
	if state == OUT:
		said.emit("Bring your line in first.", 2.0)
		return
	var from := Fish.BAITS.find(bait)
	for i in range(1, Fish.BAITS.size() + 1):
		var which := Fish.BAITS[(from + i) % Fish.BAITS.size()]
		if bait_left(which) > 0:
			if which == bait:
				said.emit("You have nothing else to bait with. Look under the stones along the bank.", 3.5)
			bait = which
			_baited = false
			return
	said.emit("You have no bait. Look under the stones along the bank.", 3.5)


func _put_bait_on() -> bool:
	if _baited:
		return true
	_choose_bait()
	if bait_left(bait) < 1:
		said.emit("You have no bait. Look under the stones along the bank.", 3.5)
		return false
	if bait != "dough":
		journey.bait[bait] = bait_left(bait) - 1
	_baited = true
	return true


## Loose stones along the water with something living under them. New ones have
## come to light by the next day.
func _turn_stones_back() -> void:
	for spot in _stones:
		world.spots.erase(spot)
		(spot.get_meta("stone") as Node3D).queue_free()
	_stones.clear()
	_stones_day = journey.day
	var chance := RandomNumberGenerator.new()
	chance.seed = hash([world.place.land_seed, journey.day, "stones"])
	var long := world.place.long
	for i in 4000 if long == 0.0 else 12000:
		if _stones.size() >= (STONES if long == 0.0 else STONES_LONG):
			return
		var z := chance.randf_range(-1.0, 1.0) * (World.WALK_RADIUS if long == 0.0 else long)
		var x := chance.randf_range(-1.0, 1.0) * World.WALK_RADIUS if long == 0.0 else world.land.road_x(z) + chance.randf_range(-1.0, 1.0) * Land.ROAM
		if world.land.outside(x, z) > -5.0 or not _is_bank(x, z):
			continue
		var on := world.land.on_ground(x, z)
		if _stones.any(func(other: Spot) -> bool: return other.at.distance_to(on) < 9.0):
			continue
		if world.scenery != null and world.scenery.room_at(on + Vector3.UP * 0.5) != null:
			continue
		_add_stone(on, chance)


func _is_bank(x: float, z: float) -> bool:
	if world.land.water_depth(x, z) > 0.0:
		return false
	for i in 6:
		var toward := Vector2.from_angle(i * TAU / 6.0) * 2.4
		if world.land.water_depth(x + toward.x, z + toward.y) > 0.05:
			return true
	return false


func _add_stone(on: Vector3, chance: RandomNumberGenerator) -> void:
	var kit := MeshKit.new()
	kit.of(MeshKit.ROCK).ball(Vector3(chance.randf_range(0.24, 0.34), 0.11, chance.randf_range(0.20, 0.28)), Vector3.ZERO,
		MeshKit.snowy(Builder.STONE.darkened(chance.randf_range(0.0, 0.25))), Basis(Vector3.UP, chance.randf() * TAU), 0.03)
	var stone := kit.node(MeshKit.weathered())
	stone.position = on + Vector3.UP * 0.04
	add_child(stone)
	world.mow(on, Vector2(1.1, 1.1))
	var spot := Spot.new(on, "Look under the stone for bait", Callable(), 2.2)
	spot.shy = 0.6
	spot.set_meta("stone", stone)
	spot.action = _turn_over.bind(spot, chance.randf(), chance.randi_range(2, 4))
	_stones.append(spot)
	world.spots.append(spot)


func _turn_over(spot: Spot, roll: float, many: int) -> void:
	world.spots.erase(spot)
	_stones.erase(spot)
	var stone: Node3D = spot.get_meta("stone")
	stone.rotate_x(2.6)
	stone.position += Vector3(0.1, 0.05, 0.32)
	# Still there, but there is nothing more under it.
	if journey.air(hour) < 1.0:
		said.emit("The ground under it is frozen hard.", 3.0)
		return
	var what := "crayfish" if roll < 0.35 else "worms"
	if what == "crayfish":
		many = maxi(many - 1, 1)
	journey.bait[what] = int(journey.bait.get(what, 0)) + many
	said.emit("%s. You have %d %s." % [
		["", "One crayfish, backing away from you", "A pair of crayfish", "Three crayfish"][many] if what == "crayfish" else "%d fat worms" % many,
		journey.bait[what], what], 3.5)
	changed.emit()


## ---- How the fish are feeling ----

## How warm the water is. It lags behind the air.
func water_warmth() -> float:
	return maxf(lerpf(journey.air(9.0), 11.0, 0.25), 1.0)


## 0 by day, 1 at dawn and dusk, 2 at night.
func light() -> int:
	var rise := Almanac.sunrise(journey.day)
	var set := Almanac.sunset(journey.day)
	if hour < rise - 0.6 or hour > set + 0.5:
		return 2
	return 1 if hour < rise + 1.5 or hour > set - 1.75 else 0


## How many of the fish that belong here are left, from 0.15 to 1.
func plenty() -> float:
	return maxf(1.0 - THINS * _taken(), 0.15)


func _taken() -> float:
	var kept: Array = journey.fished.get(world.place.land_seed, [journey.day, 0.0])
	return maxf(float(kept[1]) - (journey.day - int(kept[0])) * RETURNS / THINS, 0.0)


## The chance in a second that something takes an interest in the bait.
func interest() -> float:
	var keen := Fish.appetite(world.place.waters, water_warmth(), light(), bait)
	var close := 0.0
	for lie in lies:
		close = maxf(close, 1.0 - smoothstep(0.8, 4.5, Vector2(lie.x - at.x, lie.z - at.z).length()))
	var rate := 0.13 * keen * lerpf(0.55, 2.3, close) * plenty()
	if sky in ["rain", "cloudy", "fog"]:
		rate *= 1.3
	elif sky in ["thunder", "blizzard"]:
		rate *= 0.6
	var bank := Vector2(player.global_position.x - at.x, player.global_position.z - at.z).length()
	# Walking about on the bank is felt through the ground.
	_wary = maxf(_wary, player.noise() * (1.0 - smoothstep(6.0, 18.0, bank)) if player.noise() > 0.2 else 0.0)
	return rate * (1.0 - 0.85 * _wary) * (1.0 + _waited / 25.0)


func _find_lies() -> void:
	lies.clear()
	_lies_from = player.global_position
	var from := player.global_position
	for i in 160:
		if lies.size() >= 5:
			return
		var toward := Vector2.from_angle(luck.randf() * TAU) * luck.randf_range(NEAREST + 1.0, FARTHEST + 1.5)
		var spot := Vector3(from.x + toward.x, world.place.river_level, from.z + toward.y)
		if world.land.water_depth(spot.x, spot.z) > 0.3 and not lies.any(func(other: Vector3) -> bool: return other.distance_to(spot) < 3.0):
			lies.append(spot)


## ---- Playing it out ----

func _process(delta: float) -> void:
	_look -= delta
	if _look <= 0.0:
		_look = 0.4
		_water_near = _water_within(6.0)
		if _stones_day != journey.day:
			_turn_stones_back()
	live(minf(delta, 0.1), Input.is_action_pressed("shoot"), Input.is_action_just_pressed("aim"))
	_draw()


func _unhandled_input(event: InputEvent) -> void:
	if get_tree().paused:
		return
	if event.is_action_pressed("fish"):
		get_viewport().set_input_as_handled()
		toggle()
	elif event.is_action_pressed("bait") and state != AWAY:
		get_viewport().set_input_as_handled()
		next_bait()
	elif event.is_action_pressed("interact") and state == HELD:
		get_viewport().set_input_as_handled()
		keep()


## Lets some seconds go by. [param pulling] is whether the reel button is held.
func live(delta: float, pulling: bool, letting_go := false) -> void:
	_time += delta
	for i in _rings.size():
		_ring_ages[i] = minf(_ring_ages[i] + delta / 1.9, 1.0)
	if state == AWAY:
		return
	if _carried() or (state in [READY, OUT] and _far_from_water(delta)):
		put_away()
		return
	var pressed := pulling and not _held
	_held = pulling
	_wary = move_toward(_wary, 0.0, delta * 0.12)
	_let_them_rise(delta)
	match state:
		READY:
			strain = move_toward(strain, 0.0, delta * 3.0)
			if pressed and _put_bait_on():
				state = DRAWING
				power = 0.0
		DRAWING:
			power = minf(power + delta / DRAW_SECONDS, 1.0)
			if not pulling:
				_cast()
		FLYING:
			_fly(delta)
		OUT:
			_wait_for_bite(delta, pulling)
		NIBBLING:
			_nibble(delta, pressed)
		TAKEN:
			_dip = 1.0
			_until -= delta
			_drift(delta)
			if pressed:
				_hook()
			elif _until <= 0.0:
				_baited = false
				fish = null
				state = OUT
				said.emit("Gone, and your bait with it. Strike as soon as the cork goes under.", 3.5)
		FIGHTING:
			_fight(delta, pulling)
		HELD:
			if letting_go:
				let_go()


func _far_from_water(delta: float) -> bool:
	_until -= delta if state == READY else 0.0
	if state != READY or _until > 0.0:
		return state == OUT and _away() > LINE
	_until = 1.0
	if player.global_position.distance_to(_lies_from) > 9.0:
		_find_lies()
	return not _water_within(FARTHEST + 6.0)


func _away() -> float:
	return Vector2(at.x - player.global_position.x, at.z - player.global_position.z).length()


func _let_them_rise(delta: float) -> void:
	_rise -= delta
	if _rise > 0.0 or lies.is_empty():
		return
	_rise = luck.randf_range(3.0, 7.0) / maxf(plenty(), 0.3)
	if Fish.appetite(world.place.waters, water_warmth(), light(), "worms") < 0.1:
		return
	var lie: Vector3 = lies[luck.randi() % lies.size()]
	ripple(lie, 0.9)
	sounds.play("plop", 0.16)


func _cast() -> void:
	var toward := Vector3.FORWARD.rotated(Vector3.UP, player.yaw)
	var reach := lerpf(NEAREST, FARTHEST, power)
	_from = _pole.tip()
	_to = player.global_position + toward * reach + toward.cross(Vector3.UP) * luck.randf_range(-0.25, 0.25) * power
	if world.land.water_depth(_to.x, _to.z) < 0.2:
		# A creek is narrow, so a near miss still finds the water.
		for i in 12:
			var other := _to + toward * (0.25 * (i / 2 + 1) * (1.0 if i % 2 == 0 else -1.0)) * 2.0
			if world.land.water_depth(other.x, other.z) >= 0.2:
				_to = other
				break
	var wet := world.land.water_depth(_to.x, _to.z) >= SHALLOWEST
	_to.y = world.place.river_level if wet else world.land.height(_to.x, _to.z)
	_flight = 0.0
	_flight_long = 0.45 + reach * 0.045
	state = FLYING
	_cork.visible = true
	sounds.play("swish", 0.35)


func _fly(delta: float) -> void:
	_flight += delta / _flight_long
	at = _from.lerp(_to, minf(_flight, 1.0)) + Vector3.UP * sin(minf(_flight, 1.0) * PI) * (1.0 + _from.distance_to(_to) * 0.09)
	if _flight < 1.0:
		return
	at = _to
	if world.land.water_depth(at.x, at.z) < SHALLOWEST:
		said.emit("That came down on dry land. Turn toward the water, and hold longer to throw farther.", 4.0)
		_bring_in()
		return
	state = OUT
	_waited = 0.0
	_dip = 0.7
	ripple(at, 0.8)
	sounds.play("plop", 0.5)
	# A cork dropped right on top of a fish frightens it.
	for lie in lies:
		if Vector2(lie.x - at.x, lie.z - at.z).length() < 0.7:
			_wary = maxf(_wary, 0.5)


func _bring_in() -> void:
	state = READY
	_until = 0.0
	fish = null
	_forget_body()
	_cork.visible = false


## The current carries the cork until the line comes tight.
func _drift(delta: float) -> void:
	var next := at + world.land.current(at.x, at.z) * delta * (0.32 if world.place.river_depth < 1.0 else 0.20)
	if world.land.water_depth(next.x, next.z) > SHALLOWEST and Vector2(next.x - player.global_position.x, next.z - player.global_position.z).length() < maxf(_from.distance_to(_to) + 3.0, 6.0):
		at = next


## Moves the line toward you, and brings it in when it reaches the bank.
func _wind_in(delta: float, speed: float) -> bool:
	var toward := (player.global_position - at) * Vector3(1, 0, 1)
	var next := at + toward.normalized() * speed * delta
	_wind(delta, speed)
	if toward.length() < 2.0 or world.land.water_depth(next.x, next.z) < SHALLOWEST:
		return true
	at = Vector3(next.x, world.place.river_level, next.z)
	return false


func _wind(delta: float, speed: float) -> void:
	_pole.wound += delta * speed * 0.9
	_click -= delta * speed
	if _click <= 0.0:
		_click = 0.16
		sounds.play("click", 0.12)


func _wait_for_bite(delta: float, pulling: bool) -> void:
	_waited += delta
	_dip = move_toward(_dip, 0.0, delta * 2.5)
	strain = move_toward(strain, 0.12 if pulling else 0.0, delta)
	if pulling:
		_wary = maxf(_wary, 0.4)
		if _wind_in(delta, 2.2):
			_bring_in()
		return
	_drift(delta)
	if not _baited:
		return
	if luck.randf() < interest() * delta:
		fish = Fish.biting(luck, world.place.waters, water_warmth(), light(), bait, world.land.water_depth(at.x, at.z))
		if fish != null:
			state = NIBBLING
			_tugs = luck.randi_range(0, 3)
			_until = luck.randf_range(0.3, 0.9)
			_dip = 0.4


func _nibble(delta: float, pressed: bool) -> void:
	_until -= delta
	_drift(delta)
	_dip = move_toward(_dip, 0.0, delta * 2.2)
	if pressed:
		fish = null
		state = OUT
		_waited = 0.0
		_wary = maxf(_wary, 0.7)
		said.emit("Too soon. It was only tasting. Wait until the cork goes right under.", 3.5)
	elif _until <= 0.0:
		if _tugs > 0:
			_tugs -= 1
			_until = luck.randf_range(0.45, 1.3)
			_dip = luck.randf_range(0.35, 0.6)
			ripple(at, 0.45)
			_shake(0.15, 0.0, 0.08)
		else:
			state = TAKEN
			_until = float(fish.kind["window"]) + 0.25
			ripple(at, 1.0)
			sounds.play("plop", 0.8)
			_shake(0.5, 0.4, 0.25)


func _hook() -> void:
	state = FIGHTING
	_baited = false
	vigor = 1.0
	strain = 0.35
	_slack = 0.0
	_parting = 0.0
	running = false
	_until = 0.35
	way = 1.0 if luck.randf() < 0.5 else -1.0
	_body = fish.figure()
	add_child(_body)
	ripple(at, 1.2)
	sounds.play("splash", 0.5)
	said.emit(["It is on! Wind it in.", "It is on, and it is strong. Give it line when it runs.", "That is a big one! Do not let it break you."][0 if fish.strength() < 0.32 else (1 if fish.strength() < 0.7 else 2)], 3.0)


## How well the pole is held against the run, from -1 for with it to 1 for against.
func leaning() -> float:
	var toward := at - player.global_position
	var off := wrapf(player.yaw - atan2(-toward.x, -toward.z), -PI, PI)
	return clampf(off * way / 0.4, -1.0, 1.0)


func _fight(delta: float, pulling: bool) -> void:
	var strong := fish.strength()
	var against := leaning()
	var away := _away()
	_until -= delta
	if _until <= 0.0:
		running = not running and vigor > 0.0
		if running:
			way = 1.0 if luck.randf() < 0.5 else -1.0
			_until = luck.randf_range(0.8, 1.9) + 0.7 * strong * vigor
			_splash = 0.0
		else:
			_until = luck.randf_range(1.0, 2.0) + (1.0 - vigor)
	var toward := ((at - player.global_position) * Vector3(1, 0, 1)).normalized()
	var across := toward.cross(Vector3.UP) * way
	var move := Vector3.ZERO
	var goal := 0.0
	if running:
		var speed := (0.7 + 1.5 * strong) * (0.45 + 0.55 * vigor)
		move = (across * 0.85 + toward * (0.1 if pulling else 0.75)) * speed
		goal = (0.72 + 0.60 * strong if pulling else 0.28 + 0.24 * strong) - 0.24 * against
		if away > LINE:
			move -= toward * maxf(move.dot(toward), 0.0)
			goal += 0.4
		vigor -= delta * (0.10 + 0.28 * strain * (1.0 + 0.7 * maxf(against, 0.0))) / (0.25 + 3.0 * strong)
		_splash -= delta
		if _splash <= 0.0:
			_splash = luck.randf_range(0.45, 0.9)
			ripple(at, 0.7 + 0.5 * strong)
			sounds.play("splash", 0.18 + 0.3 * strong)
	else:
		goal = 0.34 + 0.24 * strong if pulling else 0.04
		vigor -= delta * (0.03 + 0.06 * strain) / (0.25 + 3.0 * strong)
	vigor = maxf(vigor, 0.0)
	if pulling:
		var speed := (2.0 - 0.75 * strong) * (0.2 if running else 1.0)
		move -= toward * speed
		_wind(delta, speed)
	strain = move_toward(strain, goal, delta * (1.1 if goal > strain else 1.6))
	if strain > 0.8:
		_shake(0.25, 0.25 * strain, 0.08)

	var next := at + move * delta
	if world.land.water_depth(next.x, next.z) >= SHALLOWEST:
		at = Vector3(next.x, world.place.river_level, next.z)
	elif running:
		way = -way
	var beached := world.land.water_depth(at.x - toward.x * 0.5, at.z - toward.z * 0.5) < SHALLOWEST
	if away < LANDING or beached and pulling and not running:
		if vigor < 0.3 or strong < 0.2:
			_land()
			return
		if not running:
			# It sees you, and it is not finished.
			running = true
			_until = 1.0 + strong
			_splash = 0.0

	# The line gives you a moment before it parts.
	_parting = _parting + delta if strain >= 0.97 else 0.0
	_slack = _slack + delta if strain < 0.1 else 0.0
	if _parting > 0.35 or away > LINE + 5.0:
		_lose("The line parts with a crack, and your hook goes with it. Let go when it runs hard.")
		_lose_hook()
	elif _slack > 1.9:
		_lose("The line went slack, and it shook the hook out. Keep it tight between runs.")


func _lose(words: String) -> void:
	sounds.play("snap" if strain > 0.9 else "splash", 0.5)
	ripple(at, 1.3)
	_wary = 0.8
	strain = 0.0
	_bring_in()
	said.emit(words, 4.5)


func _lose_hook() -> void:
	journey.lose_hook()
	changed.emit()
	if journey.hooks_left() < 1 and state != AWAY:
		put_away()
		said.emit("That was your last hook. A store sells hooks and line.", 5.0)


func _land() -> void:
	state = HELD
	strain = 0.0
	running = false
	sounds.play("splash", 0.6)
	ripple(at, 1.2)
	_cork.visible = false
	_shake(0.4, 0.4, 0.3)
	_forget_body()
	_body = fish.figure()
	_body.physics_interpolation_mode = Node.PHYSICS_INTERPOLATION_MODE_OFF
	player.camera.add_child(_body)
	var best := journey.note_catch(String(fish.kind["id"]), fish.pounds)
	said.emit("%s.%s\n%s" % [fish.text(), "  Your best yet." if best else "", fish.kind["words"]], 60.0)


## Puts the fish in your hands in with the food.
func keep() -> void:
	if state != HELD:
		return
	_thin_out(1.0)
	journey.add_fish(fish.pounds)
	said.emit("Supper. You have %d lb of fresh fish." % journey.count("fish") if journey.count("fish") > 0 else "It is small, but it will do for the pan.", 3.0)
	_bring_in()
	changed.emit()


func let_go() -> void:
	if state != HELD:
		return
	_thin_out(0.2)
	ripple(at, 1.1)
	sounds.play("splash", 0.3)
	said.emit("It hangs in the water a moment, and then it is gone.", 3.0)
	_bring_in()
	changed.emit()


func _thin_out(much: float) -> void:
	journey.fished[world.place.land_seed] = [journey.day, _taken() + much]


## ---- What you see ----

## What the corner of the screen says about it all.
func words() -> String:
	var left := "Dough" if bait == "dough" else "%s %d" % [bait.capitalize(), bait_left(bait) + (1 if _baited else 0)]
	if not _baited and bait_left(bait) < 1:
		left = "No bait"
	match state:
		AWAY:
			return ""
		OUT, NIBBLING:
			return "Your hook is bare. Wind it in" if not _baited else "%s     Watch the cork" % bait.capitalize()
		TAKEN:
			return "Strike!"
		FIGHTING:
			if running:
				return "It runs to the %s! Ease off, and lean %s" % ["right" if way > 0.0 else "left", "left" if way > 0.0 else "right"]
			return "It is tiring. Wind!" if vigor > 0.0 else "It is spent. Wind it in"
		HELD:
			return ""
	return "%s     Hooks %d" % [left, journey.hooks_left()]


func _shake(weak: float, strong: float, seconds: float) -> void:
	for pad in Input.get_connected_joypads():
		Input.start_joy_vibration(pad, weak, strong, seconds)


func ripple(where: Vector3, strong: float) -> void:
	var oldest := 0
	for i in _ring_ages.size():
		if _ring_ages[i] > _ring_ages[oldest]:
			oldest = i
	_ring_ages[oldest] = 0.0
	_rings[oldest].global_position = Vector3(where.x, world.place.river_level + 0.025, where.z)
	_rings[oldest].scale = Vector3.ONE * lerpf(0.6, 1.2, minf(strong, 1.0))
	_rings[oldest].set_instance_shader_parameter("strong", strong)


func _forget_body() -> void:
	if is_instance_valid(_body):
		_body.queue_free()
	_body = null


func _draw() -> void:
	for i in _rings.size():
		_rings[i].visible = _ring_ages[i] < 1.0
		_rings[i].set_instance_shader_parameter("age", _ring_ages[i])
	_strand.clear_surfaces()
	if not is_instance_valid(_pole):
		return
	var delta := get_process_delta_time()
	_pole.back = lerpf(_pole.back, power if state == DRAWING else 0.0, 1.0 - exp(-(9.0 if state == DRAWING else 16.0) * delta))
	_pole.raised = lerpf(_pole.raised, 1.0 if state == HELD else 0.0, 1.0 - exp(-6.0 * delta))
	var pull := strain
	if state == HELD:
		pull = clampf(0.15 + fish.pounds * 0.03, 0.15, 0.7)
	elif state == TAKEN:
		pull = 0.25
	_pole.bend = lerpf(_pole.bend, pull, 1.0 - exp(-10.0 * delta))
	_pole.side = lerpf(_pole.side, clampf(-leaning() * way, -1.0, 1.0) if state == FIGHTING else 0.0, 1.0 - exp(-5.0 * delta))
	var tip := _pole.tip()
	# Drawn a little larger far off, so that it can still be watched.
	_cork.scale = Vector3.ONE * clampf(_cork.global_position.distance_to(player.camera.global_position) / 4.5, 1.0, 3.5)
	match state:
		READY, DRAWING:
			var hang := tip + Vector3.DOWN * 0.75 + Vector3(sin(_time * 1.7), 0, cos(_time * 1.3)) * 0.03
			_cork.visible = true
			_cork.global_position = hang
			_cork.rotation = Vector3.ZERO
			_cork.scale = Vector3.ONE
			_draw_line(tip, hang + Vector3.UP * 0.1, 0.0)
		FLYING:
			_cork.global_position = at
			_draw_line(tip, at, 0.5)
		OUT, NIBBLING, TAKEN:
			var bob := 0.012 * sin(_time * 2.3) - _cork.scale.y * (0.13 * _dip + (0.12 if state == TAKEN else 0.0))
			_cork.global_position = at + Vector3.UP * (0.01 + bob)
			_cork.rotation = Vector3(0.12 * sin(_time * 1.6) + 0.5 * _dip, 0, 0.10 * cos(_time * 1.9))
			_draw_line(tip, _cork.global_position + Vector3.UP * 0.06, 0.05 if state == TAKEN else 0.55)
		FIGHTING:
			_cork.visible = false
			var deep := lerpf(0.06, 0.22, vigor) + 0.03 * sin(_time * 3.0)
			_body.global_position = at + Vector3.DOWN * minf(deep, world.land.water_depth(at.x, at.z) * 0.7)
			var toward := (player.global_position - at) * Vector3(1, 0, 1)
			var facing := toward.normalized()
			if running:
				facing = (toward.normalized().cross(Vector3.UP) * -way - facing * 0.3).normalized()
			var turn := atan2(-facing.x, -facing.z) + 0.35 * sin(_time * (14.0 if running else 6.0)) * (0.3 + vigor)
			_body.rotation = Vector3(0.0, lerp_angle(_body.rotation.y, turn, 1.0 - exp(-8.0 * delta)), 1.1 * (1.0 - vigor) * sin(_time * 2.0) * 0.4)
			_draw_line(tip, at, 0.4 * (1.0 - smoothstep(0.05, 0.4, strain)))
		HELD:
			_hold_up(tip)


## The catch hangs from the line in front of you, nose up, and turns a little.
func _hold_up(tip: Vector3) -> void:
	var long := fish.inches() * 0.0254
	var eye := player.camera.global_transform
	var off := clampf(long * 1.55, 0.62, 1.5)
	var nose := Vector3(-0.05, minf(long * 0.5, off * 0.42) + off * 0.10, -off)
	var flap := sin(_time * 17.0) * 0.16 * maxf(sin(_time * 1.9), 0.0)
	var hang := Basis(Vector3.UP, PI * 0.5 - 0.35 + 0.22 * sin(_time * 0.8)) * Basis(Vector3.RIGHT, PI / 2.0) * Basis(Vector3.UP, flap)
	_body.transform = Transform3D(hang, nose - hang * Vector3(0, 0, -long * 0.5))
	_draw_line(tip, eye * nose, 0.0)


## A line from the tip of the pole. [param sag] is how loosely it hangs.
func _draw_line(from: Vector3, to: Vector3, sag: float) -> void:
	var eye := player.camera.global_position
	var parts := 14 if sag > 0.0 else 1
	var low := sag * from.distance_to(to) * 0.16
	_strand.surface_begin(Mesh.PRIMITIVE_TRIANGLE_STRIP)
	for i in parts + 1:
		var part := float(i) / parts
		var point := from.lerp(to, part) + Vector3.DOWN * low * 4.0 * part * (1.0 - part)
		if point.y < world.place.river_level + 0.015 and to.y > world.place.river_level - 0.2 and state in [OUT, NIBBLING, TAKEN]:
			point.y = world.place.river_level + 0.015
		var look := point - eye
		# Never thinner than about a dot on the screen, however far off it is.
		var wide := look.cross(to - from).normalized() * maxf(look.length() * 0.00075, 0.0006)
		_strand.surface_set_normal(Vector3.UP)
		_strand.surface_add_vertex(point - wide)
		_strand.surface_set_normal(Vector3.UP)
		_strand.surface_add_vertex(point + wide)
	_strand.surface_end()
