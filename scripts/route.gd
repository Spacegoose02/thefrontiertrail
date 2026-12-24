class_name Route
extends RefCounted
## The roads between the towns, and the country they run through. The towns never
## change. What lies between them is made from the journey's seed, so every new
## journey has its own country, and it stays the same for as long as that journey
## lasts, whichever way you ride through it.

const DAYS := 4
## How far each day takes you, in miles, counted from the first name in the list.
const MILES := {
	"clifton_forge salem": [12, 13, 12, 13],
	"clifton_forge valley": [14, 13, 14, 13],
	"salem valley": [12, 14, 13, 12],
}
const NAMES := {"salem": "Salem", "clifton_forge": "Clifton Forge", "valley": "the valley past the New River"}
const SHORT := {"salem": "SALEM", "clifton_forge": "CLIFTON FORGE", "valley": "NEW RIVER"}

const KINDS: Array[String] = ["farms", "creek", "woods", "river", "hills"]
## The first and last parts of the names of invented places, by sort.
const FIRST: Array[String] = ["Laurel", "Stone Coal", "Tinker's", "Buffalo", "Widow Tate's", "Sugar Tree", "Turkey", "Lick", "Deer", "Painter", "Mill", "Sinking", "Walnut", "Poor", "Crooked", "Kettle", "Preacher's", "Long"]
const LAST := {
	"farms": ["Bottom", "Fields", "Settlement"], "creek": ["Creek", "Run", "Branch"], "woods": ["Woods", "Hollow", "Thicket"],
	"river": ["Bend", "Shoals", "Landing"], "hills": ["Ridge", "Knob", "Gap"],
}


## Everywhere you can take the road to from [param from].
static func from_here(from: String) -> Array[String]:
	var found: Array[String] = []
	for one: String in NAMES:
		if one != from:
			found.append(one)
	return found


static func _key(from: String, to: String) -> String:
	return "%s %s" % ([from, to] if from < to else [to, from])


static func miles(from: String, to: String) -> int:
	var total := 0
	for day: int in MILES[_key(from, to)]:
		total += day
	return total


## A journey by road that is just setting out. With a wagon it takes [constant
## DAYS] days. Alone, on an animal's back, the whole way is one ride.
static func start(from: String, to: String, alone: bool) -> Dictionary:
	return {"from": from, "to": to, "leg": 0, "legs": 1 if alone else DAYS}


## The same day's road, met by someone going the other way.
static func turn_back(ride: Dictionary) -> Dictionary:
	return {"from": ride["to"], "to": ride["from"], "leg": int(ride["legs"]) - int(ride["leg"]), "legs": ride["legs"]}


static func _is_turned(ride: Dictionary) -> bool:
	return ride["from"] > ride["to"]


## The number of a day's road, counted the same way from both ends.
static func _part(ride: Dictionary) -> int:
	return int(ride["legs"]) - 1 - int(ride["leg"]) if _is_turned(ride) else int(ride["leg"])


static func miles_today(ride: Dictionary) -> int:
	return MILES[_key(ride["from"], ride["to"])][_part(ride)] if int(ride["legs"]) > 1 else miles(ride["from"], ride["to"])


## How far it still is from the start of today's road.
static func miles_left(ride: Dictionary) -> int:
	var left := 0
	var later := ride.duplicate()
	for leg in range(int(ride["leg"]), int(ride["legs"])):
		later["leg"] = leg
		left += miles_today(later)
	return left


## Journeys whose numbers are close together would draw much the same luck, so
## the numbers are stirred first.
static func _luck(what: Array) -> RandomNumberGenerator:
	var luck := RandomNumberGenerator.new()
	luck.seed = str(what).sha256_text().left(15).hex_to_int()
	return luck


## The country that a day's road runs through.
static func country(journey_seed: int, ride: Dictionary, day: int) -> Place:
	var key := _key(ride["from"], ride["to"])
	var part := _part(ride)
	var luck := _luck([journey_seed, key, "order"])
	# Each day looks unlike the one before.
	var order := KINDS.duplicate()
	for i in range(order.size() - 1, 0, -1):
		var j := luck.randi_range(0, i)
		var kept: String = order[i]
		order[i] = order[j]
		order[j] = kept
	luck = _luck([journey_seed, key, part, ride["legs"]])
	var place := Place.new()
	place.id = "country"
	place.kind = order[part]
	place.ride = ride.duplicate()
	place.day = day
	place.turned = _is_turned(ride)
	place.land_seed = luck.randi_range(1, 9999999)
	place.title = "%s %s, on the road to %s" % [FIRST[luck.randi() % FIRST.size()], LAST[place.kind][luck.randi() % 3], NAMES[ride["to"]]]
	place.long = 650.0
	place.start_z = place.long - 24.0
	place.road_waves = Vector4(luck.randf_range(9.0, 15.0), luck.randf_range(0.010, 0.016), luck.randf_range(3.0, 5.0), luck.randf_range(0.032, 0.045))
	var phase := luck.randf() * TAU
	var often := luck.randf_range(0.011, 0.017)
	match place.kind:
		"farms":
			place.hills = luck.randf_range(0.45, 0.65)
			place.forest_start = 66.0
			place.glades = Vector3(30.0, often, phase)
		"woods":
			place.hills = luck.randf_range(0.7, 0.95)
			place.forest_start = 16.0
			place.glades = Vector3(34.0, often, phase)
		"hills":
			place.hills = luck.randf_range(1.35, 1.75)
			place.forest_start = 52.0
			place.glades = Vector3(48.0, often, phase)
		"creek":
			place.hills = luck.randf_range(0.6, 0.85)
			place.forest_start = 56.0
			place.glades = Vector3(44.0, often, phase)
			place.river_crosses = true
			place.bridged = false
			place.river_width = luck.randf_range(9.0, 13.0)
			place.river_depth = 0.8
			place.ford_depth = 0.32
			place.river_at = luck.randf_range(-160.0, 160.0)
		"river":
			place.hills = luck.randf_range(0.5, 0.7)
			place.forest_start = 66.0
			place.glades = Vector3(36.0, often, phase)
			place.river_offset = luck.randf_range(36.0, 44.0) * (1.0 if luck.randf() < 0.5 else -1.0)
			place.river_width = luck.randf_range(17.0, 24.0)
			place.river_level = -3.2
	if place.kind == "river":
		# The rivers toward the valley run to the New, and the others to the James.
		place.waters = "new" if key.contains("valley") else "james"
	if place.turned:
		# Half a turn around the middle, which leaves the road where it was.
		place.river_offset *= -1.0
		place.river_at *= -1.0
		place.glades.z = PI - place.glades.z
	if place.river_crosses:
		var land := Land.new(place)
		place.river_level = land.lie(land.road_x(place.river_at), place.river_at) - 1.3
	return place
