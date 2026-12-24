class_name Journey
extends RefCounted
## Everything about one trip: who is going, what they carry, and where and when they are.
## Screens and scenes only read this and call its functions, so that a second
## player can share the same journey later.

signal changed

const GOODS_PATH := "res://data/goods.json"
const SHOTS_PER_BOX := 25
const HOOKS_PER_PACKET := 12
const START_MONEY := 20000
const WAGON_LIMIT := 2400
const FOOD_PER_PERSON := 2.5
## Daylight you can lose on the mountain before you must stop for the night.
const HOURS_TO_SPARE := 5
const GRAIN_PER_PAIR := 25.0
const MONTHS := [
	["October", 31], ["November", 30], ["December", 31], ["January", 31], ["February", 28],
	["March", 31], ["April", 30], ["May", 31], ["June", 30], ["July", 31], ["August", 31],
	["September", 30],
]
const SAVED: Array[String] = [
	"land_seed", "place", "day", "miles", "hours", "river_stage", "money", "plays_woman", "stock",
	"_opened_food", "_opened_grain", "surname",
	"mount", "ride", "heat", "wet", "sticks", "shots", "strikes", "strain", "ties",
	"hooks", "bait", "fished", "catches", "_fish_over",
]
const WOMEN: Array[String] = [
	"Martha", "Sarah", "Eliza", "Hannah", "Lucy", "Nancy", "Rebecca", "Catherine", "Susan", "Jane",
	"Mary", "Elizabeth", "Margaret", "Ann", "Julia", "Emily", "Harriet", "Amanda",
]
const MEN: Array[String] = [
	"John", "William", "Samuel", "James", "Henry", "Thomas", "Jacob", "Andrew", "George", "David",
	"Joseph", "Robert", "Charles", "Daniel", "Isaac", "Peter", "Benjamin", "Lewis",
]
const SURNAMES: Array[String] = [
	"Walker", "Harris", "Moore", "Cooper", "Turner", "Bell", "Price", "Miller", "Shaw", "Reed",
]

var land_seed := 1849
var place := "salem"
var day := 0
var miles := 0
## Hours lost today to resting and repairs.
var hours := 0
## The New River: 0 for low water, 1 for middling, 2 for high.
var river_stage := 0
var money := START_MONEY
## Your name, your spouse, a daughter and a son.
var names: Array[String] = ["Martha", "John", "Lucy", "Samuel"]
## The family name everyone shares.
var surname := "Walker"
## More about each person, in the same order as [member names]: woman, the day
## they were born, whom they are married to, and a number their looks come from.
var kin: Array[Dictionary] = [
	{"woman": true, "born": -34 * 365, "with": 1, "looks": 0}, {"woman": false, "born": -36 * 365, "with": 0, "looks": 0},
	{"woman": true, "born": -15 * 365, "with": -1, "looks": 0}, {"woman": false, "born": -13 * 365, "with": -1, "looks": 0},
]
var plays_woman := true
## Members of the party who have died, as places in [member names].
var lost: Array[int] = []
## The land you own, once you have chosen it.
var home: HomeSite
## What is in the wagon, counted in the units it is sold in.
var stock := {}
## Food eaten out of an opened sack or side, in pounds.
var _opened_food := 0.0
var _opened_grain := 0.0

## The animal you are riding, or "" on foot.
var mount := ""
## The road you are on between towns, as [Route] keeps it. Empty anywhere else.
var ride := {}

## How warm you are, from 0 to 1, and how wet.
var heat := 1.0
var wet := 0.0
## Dry sticks picked up for a fire on the trail.
var sticks := 0
## Shots left in the box of powder and lead that is open.
var shots := 0
## Fish hooks in your tin, not counting packets still unopened.
var hooks := 6
## Live bait you have found, by kind.
var bait := {}
## How far each water has been fished down, by the seed of its land: the day, and how many were taken.
var fished := {}
## Each kind of fish you have caught: how many, and the heaviest in pounds.
var catches := {}
## Parts of a pound of fish, until they add up to a whole one.
var _fish_over := 0.0
## Counts every try at lighting a fire, so that each has its own luck.
var strikes := 0
## Health the family lost on the way, to cold nights and falls.
var strain := 0.0
## Everyone you have come to know, what they told you, the jobs you took on and
## the promises you made. [Folk], [Errands] and [Wayside] keep it.
var ties := {}

var goods: Array[Dictionary] = []


func _init(new_seed: int) -> void:
	land_seed = new_seed
	var file := FileAccess.get_file_as_string(GOODS_PATH)
	var luck := RandomNumberGenerator.new()
	luck.seed = land_seed * 31 + 7
	var roll := luck.randf()
	river_stage = 0 if roll < 0.4 else (1 if roll < 0.75 else 2)
	var table: Variant = JSON.parse_string(file)
	if not table is Dictionary:
		push_error("Could not read " + GOODS_PATH)
		return
	for item: Dictionary in table["goods"]:
		goods.append(item)
		stock[item["id"]] = 0


func choose_traveler(woman: bool) -> void:
	if woman == plays_woman:
		return
	plays_woman = woman
	var spouse := names[1]
	names[1] = names[0]
	names[0] = spouse
	changed.emit()


## A name from the time that nobody else in the party has, after [param now] in the list.
func another_name(who: int, now: String) -> String:
	return spare_name(is_woman(who), now)


func spare_name(woman: bool, after := "") -> String:
	var list := WOMEN if woman else MEN
	var at := list.find(after)
	for i in list.size():
		at = (at + 1) % list.size()
		if not names.has(list[at]):
			return list[at]
	return list[at]


## Gives someone any name you like. An empty one changes nothing.
func rename(who: int, to: String) -> void:
	if to.strip_edges() != "":
		names[who] = to.strip_edges()
		changed.emit()


func rename_family(to: String) -> void:
	if to.strip_edges() != "":
		surname = to.strip_edges()
		changed.emit()


func is_woman(who: int) -> bool:
	match who:
		0: return plays_woman
		1: return not plays_woman
	return kin[who]["woman"]


func age(who: int) -> int:
	return floori((day - int(kin[who]["born"])) / 365.0)


## Whom someone is married to, or -1.
func married_to(who: int) -> int:
	return int(kin[who]["with"])


func marry(one: int, other: int) -> void:
	kin[one]["with"] = other
	kin[other]["with"] = one


## Adds someone to the family and returns their place in [member names].
func join(called: String, woman: bool, years: int, looks: int) -> int:
	names.append(called)
	kin.append({"woman": woman, "born": day - years * 365, "with": -1, "looks": looks})
	return names.size() - 1


## Takes someone who has died out of the party.
func lose(who: int) -> void:
	lost.append(who)
	var other := married_to(who)
	if other >= 0:
		kin[other]["with"] = -1
		kin[other]["widowed"] = day


func item(id: String) -> Dictionary:
	for entry in goods:
		if entry["id"] == id:
			return entry
	return {}


func sold_at(shop: String) -> Array[Dictionary]:
	var found: Array[Dictionary] = []
	for entry in goods:
		if entry["price"].has(shop):
			found.append(entry)
	return found


func count(id: String) -> int:
	return int(stock.get(id, 0))


func price(id: String, shop: String) -> int:
	return int(item(id)["price"][shop])


## Empty when you can buy one, otherwise the reason you cannot.
func why_not_buy(id: String, shop: String) -> String:
	var entry := item(id)
	if price(id, shop) > money:
		return "You cannot afford that."
	if count(id) >= int(entry["max"]):
		return "That is as many as you can use."
	if entry["kind"] == "team":
		var other := "horses" if id == "oxen" else "oxen"
		if count(other) > 0:
			return "Oxen and horses will not pull together. Sell the others back first."
	elif home == null and load_pounds() + int(entry["pounds"]) > WAGON_LIMIT:
		return "The wagon is full."
	return ""


func buy(id: String, shop: String) -> String:
	var reason := why_not_buy(id, shop)
	if reason == "":
		money -= price(id, shop)
		stock[id] = count(id) + 1
		changed.emit()
	return reason


func sell(id: String, shop: String) -> String:
	if count(id) < 1:
		return "You have none to sell."
	money += price(id, shop)
	stock[id] = count(id) - 1
	changed.emit()
	return ""


## Leaves one of something beside the road, for nothing.
func leave_behind(id: String) -> void:
	if count(id) > 0:
		stock[id] = count(id) - 1
		changed.emit()


func pay(cents: int) -> void:
	money -= cents
	changed.emit()


## Water gets into the food. Returns how many pounds were lost.
func spoil(pounds: float) -> int:
	var lost := minf(pounds, food_pounds())
	_eat(lost)
	changed.emit()
	return int(lost)


## Lets an hour go by. Returns true when that used up the daylight.
func pass_hour() -> bool:
	hours += 1
	changed.emit()
	return hours >= HOURS_TO_SPARE


## Mends a broken wheel. Returns what it cost, in plain words.
func mend_wheel() -> String:
	if count("wheel") > 0:
		leave_behind("wheel")
		return "You fit the spare wheel and lose an hour."
	return "You have no spare. It takes two days to cut and fit new spokes.\n\n" + travel(2, 0)


func team() -> String:
	if count("oxen") > 0:
		return "oxen"
	return "horses" if count("horses") > 0 else ""


func team_pairs() -> int:
	return count(team()) if team() != "" else 0


func load_pounds() -> int:
	var total := 0
	for entry in goods:
		total += int(entry["pounds"]) * count(entry["id"])
	return total


func can_haul() -> int:
	if team() == "":
		return 0
	return mini(WAGON_LIMIT, int(item(team())["hauls"]) * team_pairs())


func living() -> int:
	return names.size() - lost.size()


## How many full portions of food the family eats. Small children eat less.
func mouths() -> float:
	var total := 0.0
	for who in names.size():
		if not lost.has(who):
			var years := age(who)
			total += 0.0 if years < 1 else (0.5 if years < 6 else (0.75 if years < 11 else 1.0))
	return maxf(total, 1.0)


func powder_shots() -> int:
	return shots + count("powder") * SHOTS_PER_BOX


## Loads the rifle, opening a new box when the last is empty.
func take_shot() -> bool:
	if powder_shots() < 1:
		return false
	if shots < 1:
		stock["powder"] = count("powder") - 1
		shots += SHOTS_PER_BOX
	shots -= 1
	return true


func hooks_left() -> int:
	return hooks + count("hooks") * HOOKS_PER_PACKET


## A hook goes off with a fish, and a new packet is opened when it was the last.
func lose_hook() -> void:
	if hooks < 1 and count("hooks") > 0:
		stock["hooks"] = count("hooks") - 1
		hooks += HOOKS_PER_PACKET
	hooks = maxi(hooks - 1, 0)
	changed.emit()


func add_fish(pounds: float) -> void:
	_fish_over += pounds
	stock["fish"] = count("fish") + int(_fish_over)
	_fish_over -= int(_fish_over)
	changed.emit()


## Writes down a catch. Returns true when it beats an earlier one of its kind.
func note_catch(id: String, pounds: float) -> bool:
	var kept: Array = catches.get(id, [0, 0.0])
	catches[id] = [int(kept[0]) + 1, maxf(float(kept[1]), pounds)]
	return int(kept[0]) > 0 and pounds > float(kept[1])


## The fish you have caught, for the journal. Empty when there are none.
func catches_text() -> String:
	var lines: Array[String] = []
	for id: String in catches:
		lines.append("%s %d, best %s" % [String(Fish.named(id)["name"]).capitalize(), catches[id][0], Fish.new(id, catches[id][1]).weight_text()])
	return "" if lines.is_empty() else "Fish caught:  " + ";  ".join(lines)


## Fresh fish does not wait. What is left after some days turns, sooner in warm
## weather. Returns the pounds lost.
func spoil_fish(days: int, warm: float) -> int:
	var part := 1.0 if warm > 10.0 or days > 3 and warm > 3.0 else (0.5 if warm > 3.0 else 0.1)
	var gone := ceili(count("fish") * part) if count("fish") > 0 else 0
	stock["fish"] = count("fish") - gone
	return gone


## Small game goes straight into the pot, on top of what is counted in stores.
func add_loose_food(pounds: float) -> void:
	_opened_food -= pounds
	changed.emit()


## The sky at some hour today. At home a day stands for a week. On the way
## every day has its own weather, and you set out under a clear sky.
func sky(hour: float) -> String:
	if home != null:
		return Almanac.sky(land_seed, day, hour)
	return "clear" if day == 0 else Almanac.sky(land_seed + day * 977, day, hour)


## How warm the air is, in degrees Celsius.
func air(hour: float) -> float:
	return Almanac.air(land_seed if home != null else land_seed + day * 977, day, hour)


func party_text() -> String:
	var here: Array[String] = []
	for who in names.size():
		if not lost.has(who):
			here.append(names[who])
	return ", ".join(here)


## Sells one pair of animals to a neighbor, to help pay for land.
func trade_team() -> void:
	if team_pairs() > 0:
		money += 4000 if team() == "oxen" else 11000
		stock[team()] = team_pairs() - 1
		changed.emit()


func food_pounds() -> float:
	var total := -_opened_food
	for entry in goods:
		if entry["kind"] == "food":
			total += float(entry["pounds"]) * count(entry["id"])
	return maxf(total, 0.0)


func food_days() -> int:
	return int(food_pounds() / (FOOD_PER_PERSON * mouths()))


## What stops you leaving town, if anything.
func why_not_leave() -> String:
	if team() == "":
		return "You have nothing to pull the wagon. The livery stable sells oxen and horses."
	if load_pounds() > can_haul():
		return "Your team can haul %d lb, and the wagon holds %d lb. Buy more animals or sell something back." % [
			can_haul(), load_pounds()
		]
	if food_days() < 5:
		return "You have food for %d days. Do not leave with less than five days' worth. The store sells flour and bacon." % food_days()
	return ""


## Lets days pass on the road. Returns what happened, in plain words.
func travel(days: int, distance: int) -> String:
	day += days
	hours = 0
	miles += distance
	var need := FOOD_PER_PERSON * mouths() * days
	var had := food_pounds()
	_eat(need)
	var words := "Your party ate %d lb of food." % int(minf(need, had))
	if had < need:
		words += " It was not enough, and everyone is hungry."
	else:
		words += " You have enough for %d more days." % food_days()
	if spoil_fish(days, air(12.0)) > 0:
		words += "\nThe fish you did not eat has turned, and you throw it out."
	if team() == "horses":
		words += "\n" + _feed_horses(GRAIN_PER_PAIR * team_pairs() * days)
	changed.emit()
	return words


func eat(pounds: float) -> void:
	_eat(pounds)
	changed.emit()


func _eat(pounds: float) -> void:
	_opened_food += pounds
	# It all goes down together, whichever there is most of first.
	while _opened_food > 0.0:
		var most := {}
		for entry in goods:
			if entry["kind"] != "food" or count(entry["id"]) == 0:
				continue
			# Fresh fish is eaten while it is fresh.
			if entry["id"] == "fish":
				most = entry
				break
			if most.is_empty() or _pounds_of(entry) > _pounds_of(most):
				most = entry
		if most.is_empty():
			_opened_food = 0.0
			return
		if _opened_food < float(most["pounds"]):
			return
		_opened_food -= float(most["pounds"])
		stock[most["id"]] = count(most["id"]) - 1


func _pounds_of(entry: Dictionary) -> float:
	return float(entry["pounds"]) * count(entry["id"])


func _feed_horses(pounds: float) -> String:
	var had := count("grain") * 50.0 - _opened_grain
	_opened_grain += pounds
	while _opened_grain >= 50.0 and count("grain") > 0:
		_opened_grain -= 50.0
		stock["grain"] = count("grain") - 1
	if count("grain") == 0:
		_opened_grain = 0.0
	if had < pounds:
		return "The horses ran short of grain and are losing strength."
	return "The horses ate %d lb of grain." % int(pounds)


func date_text() -> String:
	var left := day
	var year := 1849
	var month := 0
	while left >= int(MONTHS[month][1]):
		left -= int(MONTHS[month][1])
		month = (month + 1) % MONTHS.size()
		if month == 3:
			year += 1
	return "%s %d, %d" % [MONTHS[month][0], left + 1, year]


static func dollars(cents: int) -> String:
	return "$%d.%02d" % [cents / 100, cents % 100]


func to_save() -> Dictionary:
	var kept := {"names": names.duplicate(), "lost": lost.duplicate(), "kin": kin.duplicate(true)}
	for key in SAVED:
		kept[key] = get(key)
	return kept.duplicate(true)


static func from_save(kept: Dictionary) -> Journey:
	kept = kept.duplicate(true)
	var journey := Journey.new(kept["land_seed"])
	var empty := journey.stock
	for key in SAVED:
		if kept.has(key):
			journey.set(key, kept[key])
	# Goods added to the game since this was saved.
	journey.stock.merge(empty)
	journey.names.assign(kept["names"])
	journey.lost.assign(kept["lost"])
	if kept.has("kin"):
		journey.kin.assign(kept["kin"])
	return journey


func supplies_text() -> String:
	var lines: Array[String] = []
	for entry in goods:
		if count(entry["id"]) > 0:
			lines.append("%d  ×  %s" % [count(entry["id"]), entry["name"]])
	return "\n".join(lines) if not lines.is_empty() else "You have no supplies."
