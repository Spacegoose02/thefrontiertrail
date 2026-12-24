class_name Journey
extends RefCounted
## Everything about one trip: who is going, what they carry, and where and when they are.
## Screens and scenes only read this and call its functions, so that a second
## player can share the same journey later.

signal changed

const GOODS_PATH := "res://data/goods.json"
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
	"_opened_food", "_opened_grain",
]
const WOMEN: Array[String] = [
	"Martha", "Sarah", "Eliza", "Hannah", "Lucy", "Nancy", "Rebecca", "Catherine", "Susan", "Jane",
]
const MEN: Array[String] = [
	"John", "William", "Samuel", "James", "Henry", "Thomas", "Jacob", "Andrew", "George", "David",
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


## Steps person [param who] to the next name that nobody else in the party has.
func next_name(who: int) -> void:
	var list := WOMEN if is_woman(who) else MEN
	var at := list.find(names[who])
	for i in list.size():
		at = (at + 1) % list.size()
		if not names.has(list[at]):
			names[who] = list[at]
			break
	changed.emit()


func is_woman(who: int) -> bool:
	match who:
		0: return plays_woman
		1: return not plays_woman
		2: return true
	return false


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


## Everything that living on a site can change, so that you can go back and choose again.
func remember() -> Dictionary:
	return {
		"money": money, "stock": stock.duplicate(), "day": day, "lost": lost.duplicate(),
		"food": _opened_food, "grain": _opened_grain, "hours": hours,
	}


func go_back_to(then: Dictionary) -> void:
	money = then["money"]
	stock = then["stock"].duplicate()
	day = then["day"]
	lost.assign(then["lost"])
	_opened_food = then["food"]
	_opened_grain = then["grain"]
	hours = then["hours"]
	home = null
	changed.emit()


func food_pounds() -> float:
	var total := -_opened_food
	for entry in goods:
		if entry["kind"] == "food":
			total += float(entry["pounds"]) * count(entry["id"])
	return maxf(total, 0.0)


func food_days() -> int:
	return int(food_pounds() / (FOOD_PER_PERSON * living()))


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
	var need := FOOD_PER_PERSON * living() * days
	var had := food_pounds()
	_eat(need)
	var words := "Your party ate %d lb of food." % int(minf(need, had))
	if had < need:
		words += " It was not enough, and everyone is hungry."
	else:
		words += " You have enough for %d more days." % food_days()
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
	var kept := {"names": names.duplicate(), "lost": lost.duplicate()}
	for key in SAVED:
		kept[key] = get(key)
	return kept.duplicate(true)


static func from_save(kept: Dictionary) -> Journey:
	kept = kept.duplicate(true)
	var journey := Journey.new(kept["land_seed"])
	var empty := journey.stock
	for key in SAVED:
		journey.set(key, kept[key])
	# Goods added to the game since this was saved.
	journey.stock.merge(empty)
	journey.names.assign(kept["names"])
	journey.lost.assign(kept["lost"])
	return journey


func supplies_text() -> String:
	var lines: Array[String] = []
	for entry in goods:
		if count(entry["id"]) > 0:
			lines.append("%d  ×  %s" % [count(entry["id"]), entry["name"]])
	return "\n".join(lines) if not lines.is_empty() else "You have no supplies."
