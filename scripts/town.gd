class_name Town
extends Node3D
## The people of a town as you see them: it walks each one through their day,
## lets them greet you and talk to each other, and keeps the animals and the
## jobs you have taken on. Who they are is in [Townsfolk].

## Someone wants the conversation with this person to open.
signal spoken_to(id: String)

## How far from the middle of the road people walk. They keep to the right.
const LANES := {"salem": 4.75, "clifton_forge": 3.9}
## A person moves on to the next of their places after about this many seconds.
const LINGER := 26.0
const HEARING := 13.0
const LINE_SECONDS := 3.6
## A jump in the time of day longer than this puts people where they belong.
const JUMP := 0.4

var journey: Journey
var id: String
var hour := 10.0
var sky := "clear"
## Things to carry, find and do for the jobs you have taken on.
var chores: Chores

var _builder: Builder
var _land: Land
var _people := {}
var _spots := {}
var _speech := {}
## For each person: where they are now, where in their list of places, the list
## itself, and how long before they move on.
var _state := {}
var _solid := {}
var _critters: Array[Critter] = []
var _voices := {}
var _pair_wait := 6.0
var _luck := RandomNumberGenerator.new()
var _bell_hour := -1
var _since_said := 9.0


func _init(builder: Builder, which: String) -> void:
	name = "Town"
	_builder = builder
	_land = builder.land
	id = which
	_luck.seed = hash(which)
	for who in Townsfolk.in_town(which):
		_add_person(who)
	if which == "salem":
		_add_bench()
		for i in 5:
			_add_critter("hen", _land.by_road(52.5 + (i % 3) * 0.9, -7.6 - 0.8 * (i % 2)), 2.6, i)
	else:
		for i in 4:
			_add_critter("hen", _land.by_road(52.2 + i * 0.7, -7.4 - 0.8 * (i % 2)), 2.2, i)
	settle()


func _add_person(who: String) -> void:
	var about: Dictionary = Townsfolk.FOLK[who]
	var body := People.figure(about["look"])
	body.speed = about.get("pace", 1.25)
	add_child(body)
	_people[who] = body
	_state[who] = {"at": "", "list": [], "i": 0, "wait": _luck.randf() * LINGER, "to": ""}
	body.arrived.connect(_on_arrived.bind(who))
	body.noticed.connect(_on_noticed.bind(who))
	var spot := Spot.new(Vector3.ZERO, "", spoken_to.emit.bind(who), 3.1)
	_spots[who] = spot
	_builder.world.spots.append(spot)
	var words := Label3D.new()
	words.font_size = 40
	words.outline_size = 12
	words.pixel_size = 0.00115
	words.fixed_size = true
	words.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	words.modulate = Color(1.0, 0.97, 0.90)
	words.outline_modulate = Color(0.10, 0.07, 0.04, 0.85)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.width = 520.0
	words.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	words.position.y = 1.98
	words.visible = false
	body.add_child(words)
	_speech[who] = {"label": words, "left": 0.0}
	# You cannot walk through someone who is standing still.
	var solid := StaticBody3D.new()
	var shape := CylinderShape3D.new()
	shape.radius = 0.27
	shape.height = 1.7
	var holder := CollisionShape3D.new()
	holder.shape = shape
	holder.position.y = 0.85
	solid.add_child(holder)
	add_child(solid)
	_solid[who] = holder
	if about.get("dog", false):
		_add_critter("dog", Vector3.ZERO, 0.0, 0).leader = body


func _add_critter(kind: String, at: Vector3, room: float, luck: int) -> Critter:
	var one := Critter.new(kind, _land, at, room, luck)
	add_child(one)
	_critters.append(one)
	return one


## The bench outside the tavern.
func _add_bench() -> void:
	var kit := MeshKit.new()
	var at := _land.by_road(46.0, -6.35)
	var turned := Basis(Vector3.UP, _land.heading(46.0) - PI / 2.0)
	kit.of(MeshKit.WOOD).box(Vector3(2.1, 0.06, 0.36), Vector3(0, 0.45, 0), Room.WOOD.lightened(0.06))
	kit.box(Vector3(2.1, 0.22, 0.04), Vector3(0, 0.78, 0.19), Room.WOOD)
	for x: float in [-0.9, 0.9]:
		kit.box(Vector3(0.07, 0.46, 0.32), Vector3(x, 0.2, 0), Room.WOOD.darkened(0.2))
		kit.box(Vector3(0.06, 0.55, 0.05), Vector3(x, 0.68, 0.215), Room.WOOD.darkened(0.2))
	var node := kit.node()
	node.transform = Transform3D(turned, at)
	add_child(node)
	_builder.world.mow(at, Vector2(1.4, 2.8))


## Starts the day here with this journey.
func begin(whose: Journey, now: float) -> void:
	journey = whose
	hour = now
	chores = Chores.new(self, _builder, journey)
	add_child(chores)
	settle()


## Everyone is at once where they belong at this hour.
func settle() -> void:
	for who: String in _people:
		var state: Dictionary = _state[who]
		state["list"] = Townsfolk.places_at(who, hour)
		state["i"] = 0
		_put(who, state["list"][0])


## Tells the town what time it is. After hours have gone by at once, those you
## are not looking at are already where they belong.
func set_hour(now: float, weather: String) -> void:
	sky = weather
	var jumped := absf(now - hour) > JUMP
	hour = now
	if not jumped:
		return
	var camera := get_viewport().get_camera_3d() if is_inside_tree() else null
	for who: String in _people:
		var body: People = _people[who]
		if camera != null and body.visible and camera.global_position.distance_to(body.position) < 45.0 and camera.is_position_in_frustum(body.position + Vector3.UP):
			continue
		_state[who]["list"] = Townsfolk.places_at(who, hour)
		_state[who]["i"] = 0
		_put(who, _state[who]["list"][0])


func person(who: String) -> People:
	return _people.get(who)


func spot(who: String) -> Spot:
	return _spots.get(who)


## The name of the place someone is at, or "" on the way between two.
func where(who: String) -> String:
	return _state[who]["at"]


## Whether someone is at their counter, or wherever it is that they trade.
func at_work(who: String) -> bool:
	var about: Dictionary = Townsfolk.FOLK[who]
	if about.get("trade_room", "") == "":
		return true
	var place := _place(_state[who]["at"])
	return place.get("room", "") == about["trade_room"]


func _place(what: String) -> Dictionary:
	return Townsfolk.PLACES[id].get(what, {})


## Where a place is, and which way someone there is turned: [position, angle].
func _stand(what: String) -> Array:
	var place := _place(what)
	var turn: float = place.get("turn", 0.0)
	if place.has("room"):
		var room := _builder.room(place["room"])
		var at: Vector2 = place["at"]
		return [room.spot(at.x, at.y), room.node.rotation.y + PI + turn]
	var road: Vector2 = place.get("road", place.get("home", Vector2.ZERO))
	var here := _land.by_road(road.x, road.y)
	if place.has("lift"):
		var base: Vector2 = place["base"]
		here.y = _land.by_road(base.x, base.y).y + float(place["lift"])
	return [here, signf(road.y) * PI / 2.0 + turn]


func _put(who: String, what: String) -> void:
	var stand := _stand(what)
	var body: People = _people[who]
	body.stand(stand[0], stand[1])
	_state[who]["at"] = what
	_state[who]["to"] = what
	_settle_in(who)


func _settle_in(who: String) -> void:
	var place := _place(_state[who]["at"])
	var body: People = _people[who]
	body.doing = place.get("doing", "")
	# A hammer is already in the smith's hand.
	if body.doing == "hammer" and Townsfolk.FOLK[who]["look"].get("works", false):
		body.doing = ""
	body.hold(place.get("holding", Townsfolk.FOLK[who].get("holding", "")))
	body.visible = not place.has("home")
	_state[who]["wait"] = LINGER * _luck.randf_range(0.6, 1.5)


func _on_arrived(who: String) -> void:
	var what: String = _state[who]["to"]
	_state[who]["at"] = what
	_settle_in(who)


## Points to pass between the street and a place, starting from the street:
## each is [position, whether its height is a floor's].
func _way_in(what: String) -> Array:
	var place := _place(what)
	var at: Vector3 = _stand(what)[0]
	if not place.has("room"):
		return [[at, place.has("lift")]]
	var room := _builder.room(place["room"])
	var points := []
	var foot := room.node.transform * Vector3(0, 0, room.steps.y + 0.15)
	points.append([_land.on_ground(foot.x, foot.z), false])
	points.append([room.spot(0, room.steps.x - 0.1), true])
	points.append([room.spot(0, room.size.y * 0.5 - 0.5), true])
	for pass_by: Vector2 in place["way"]:
		points.append([room.spot(pass_by.x, pass_by.y), true])
	points.append([at, true])
	return points


## How far along the road a point is, and on which side.
func _by_road(at: Vector3) -> Vector2:
	return Vector2(at.z, at.x - _land.road_x(at.z))


func _send(who: String, to: String) -> void:
	var from: String = _state[who]["at"]
	if from == to or from == "":
		return
	var points := route(from, to)
	var way: Array[Vector3] = []
	var fixed: Array[bool] = []
	for point: Array in points:
		way.append(point[0])
		fixed.append(point[1])
	var body: People = _people[who]
	body.visible = true
	body.doing = ""
	if _place(from).get("holding", "") in ["broom", "fiddle", "mug"]:
		body.hold(Townsfolk.FOLK[who].get("holding", ""))
	_state[who]["at"] = ""
	_state[who]["to"] = to
	body.go(_land, way, fixed)


## Every point to pass on the way from one place to another.
func route(from: String, to: String) -> Array:
	var out := _way_in(from)
	var into := _way_in(to)
	if _place(from).has("room") and _place(from)["room"] == _place(to).get("room", ""):
		# Within one room, back only as far as where the two ways part.
		var shared := 0
		while shared < mini(out.size(), into.size()) - 1 and out[shared][0].is_equal_approx(into[shared][0]):
			shared += 1
		var back := out.slice(shared, out.size() - 1)
		back.reverse()
		if back.is_empty() and shared == into.size() - 1:
			return [into[-1]]
		return back + [out[shared - 1]] + into.slice(shared)
	out.reverse()
	out.pop_front()
	var start := _by_road(out[-1][0] if not out.is_empty() else _stand(from)[0])
	var end := _by_road(into[0][0])
	var street := []
	if absf(start.x - end.x) > 3.0 or signf(start.y) != signf(end.y):
		var far: bool = absf(start.y) > 30.0
		var lane: float = float(LANES[id]) + (0.45 if end.x < start.x else -0.25)
		var aside := start.y if far else signf(start.y) * lane
		var steps := maxi(int(absf(start.x - end.x) / 7.0), 1)
		for i in steps + 1:
			var part := float(i) / steps
			var across := lerpf(start.y, end.y, part) if far else aside
			street.append([_land.by_road(lerpf(start.x, end.x, part), across), false])
		if not far and signf(start.y) != signf(end.y):
			street.append([_land.by_road(end.x, -aside), false])
	return out + street + into


func _process(delta: float) -> void:
	var camera := get_viewport().get_camera_3d()
	var ear := camera.global_position if camera != null else Vector3.INF
	_since_said += delta
	for who: String in _people:
		_live(who, delta, ear)
	for critter in _critters:
		critter.live(delta, ear)
	_pair_wait -= delta
	if _pair_wait <= 0.0:
		_pair_wait = 5.0
		_start_chat(ear)
	_ring_bell()
	_make_sounds(ear)


func _live(who: String, delta: float, ear: Vector3) -> void:
	var state: Dictionary = _state[who]
	var body: People = _people[who]
	var about: Dictionary = Townsfolk.FOLK[who]
	var spot_here: Spot = _spots[who]
	var speech: Dictionary = _speech[who]
	if speech["left"] > 0.0:
		speech["left"] = float(speech["left"]) - delta
		(speech["label"] as Label3D).visible = ear.distance_to(body.position) < HEARING
		if speech["left"] <= 0.0:
			(speech["label"] as Label3D).visible = false
			body.attention = Vector3.INF
	spot_here.at = body.position
	spot_here.reach = 3.1 if body.visible else 0.0
	(_solid[who] as CollisionShape3D).disabled = body.is_walking() or not body.visible
	(_solid[who].get_parent() as Node3D).position = body.position
	if journey != null:
		spot_here.prompt = "Talk to %s" % Townsfolk.called(who, Folk.has_met(journey, who))
	if body.is_walking():
		return
	# Nobody walks off while you are standing with them.
	if ear.distance_to(body.position + Vector3.UP * 1.6) < 3.2 and state["at"] in state["list"]:
		return
	var list := Townsfolk.places_at(who, hour)
	if list != state["list"]:
		state["list"] = list
		state["i"] = 0
		_send(who, list[0])
		return
	state["wait"] = float(state["wait"]) - delta * (2.5 if about.has("pace") else 1.0)
	if state["wait"] <= 0.0:
		state["wait"] = LINGER
		if list.size() > 1 and speech["left"] <= 0.0:
			state["i"] = (int(state["i"]) + 1) % list.size()
			_send(who, list[state["i"]])
		elif Townsfolk.MUTTERS.has(who) and _since_said > 7.0 and ear.distance_to(body.position) < HEARING:
			var lines: Array = Townsfolk.MUTTERS[who]
			say(who, lines[_luck.randi() % lines.size()])


## Puts words over someone's head for a few seconds.
func say(who: String, words: String, seconds := LINE_SECONDS) -> void:
	var speech: Dictionary = _speech[who]
	var label: Label3D = speech["label"]
	label.text = words
	label.visible = true
	speech["left"] = seconds
	_since_said = 0.0


func _on_noticed(who: String) -> void:
	if journey == null or _since_said < 2.5 or float(_speech[who]["left"]) > 0.0:
		return
	say(who, Folk.greeting(journey, who, hour, sky), 3.0)


## Two people who stand together have something to say to each other.
func _start_chat(ear: Vector3) -> void:
	if _since_said < 6.0:
		return
	for pair: String in Townsfolk.PAIRS:
		var two := pair.split("+")
		if not _people.has(two[0]) or not _people.has(two[1]):
			continue
		var one: People = _people[two[0]]
		var other: People = _people[two[1]]
		if one.is_walking() or other.is_walking() or not one.visible or not other.visible:
			continue
		if one.position.distance_to(other.position) > 4.2 or ear.distance_to(one.position) > HEARING or _luck.randf() < 0.35:
			continue
		var lines: Array = Townsfolk.PAIRS[pair]
		_converse(two, lines[_luck.randi() % lines.size()])
		_pair_wait = 26.0
		return


func _converse(two: PackedStringArray, lines: Array) -> void:
	for i in lines.size():
		var who := two[i % 2]
		var body: People = _people[who]
		var other: People = _people[two[(i + 1) % 2]]
		if body.is_walking() or other.is_walking():
			return
		body.attention = other.position + Vector3.UP * 1.6
		other.attention = body.position + Vector3.UP * 1.6
		say(who, lines[i])
		await get_tree().create_timer(LINE_SECONDS - 0.3, false).timeout
		if not is_inside_tree():
			return


## The courthouse bell counts the hours at eight, noon and five.
func _ring_bell() -> void:
	var now := int(hour)
	if now == _bell_hour:
		return
	var first := _bell_hour < 0
	_bell_hour = now
	if id == "salem" and not first and now in [8, 12, 17]:
		var bell := _voice("bell", _land.by_road(-3.0, 14.0) + Vector3.UP * 8.0, 70.0)
		for i in (now - 1) % 12 + 1:
			bell.play()
			await get_tree().create_timer(1.7, false).timeout
			if not is_inside_tree():
				return


## A sound that comes from somewhere in the town.
func _voice(what: String, at: Vector3, reach := 34.0) -> AudioStreamPlayer3D:
	if not _voices.has(what):
		var player := AudioStreamPlayer3D.new()
		player.stream = Sounds.wave_of(what)
		player.max_distance = reach
		player.unit_size = reach * 0.14
		add_child(player)
		_voices[what] = player
	_voices[what].position = at
	return _voices[what]


func play(what: String, at: Vector3) -> void:
	_voice(what, at).play()


func _make_sounds(ear: Vector3) -> void:
	for who: String in ["rusk", "ned"]:
		if not _people.has(who):
			continue
		var body: People = _people[who]
		var working: bool = _state[who]["at"] in ["anvil", "trip_hammer"]
		if working and body.beat_fell() and ear.distance_to(body.position) < 40.0:
			play("anvil", body.position + Vector3.UP)
	if _people.has("ketch"):
		var ketch: People = _people["ketch"]
		var playing: bool = _state["ketch"]["at"] == "fiddler"
		if playing and ear.distance_to(ketch.position) < 40.0:
			var fiddle := _voice("fiddle", ketch.position + Vector3.UP * 1.4)
			if not fiddle.playing:
				fiddle.play()
		elif _voices.has("fiddle"):
			_voices["fiddle"].stop()
