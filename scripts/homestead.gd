class_name Homestead
extends RefCounted
## Life on your own land. One day of work stands for a week: jobs use up
## daylight, and sleeping lets the rest of the week go by. Every trouble says
## what caused it. Screens and scenes only read this and call its functions.

signal changed

const STRIPS := 6
const BUCKETS := 3
## Work that can go on in a blizzard, and work that a storm stops.
const SHELTERED: Array[String] = ["chop", "tend", "light", "smoke", "salt", "dry"]
const FIELD_WORK: Array[String] = [
	"plow", "plant", "hoe", "harvest", "garden", "dig_garden", "mulch", "ditch", "well", "fence", "windbreak", "barn", "room", "farmhouse", "fell", "hire",
]
const FOOD_PER_PERSON := 8.0
## What one person needs from the first frosts until spring, in pounds.
const WINTER_FOOD := 175.0
const WOOD_PER_JOB := 3
const WOOD_ROOM := 60
const SHOTS_PER_HUNT := 5
const YEAR_WEEKS := 52
## What you can plant in the field. The days are counted from October 1, and
## [code]good[/code] is what the harvest from poor, fair and rich soil adds up to.
const CROPS := {
	"corn": {
		"name": "corn", "from": 192, "until": 262, "weeks": 16.0, "good": [2.4, 3.6, 5.0], "unit": ["bushel", "bushels"],
		"when": "Corn goes in from the middle of April to the middle of June.", "seed": "seed_corn", "kept": "corn",
		"planted": "Four kernels to a hill, a long step between hills. The corn is in.",
	},
	"wheat": {
		"name": "wheat", "from": 350, "until": 410, "weeks": 36.0, "good": [1.6, 2.6, 3.6], "unit": ["bushel", "bushels"],
		"when": "Winter wheat goes in from the middle of September to the middle of November.", "seed": "seed_wheat", "kept": "wheat",
		"planted": "You walk the strip casting seed by the handful, then drag a branch over it.",
	},
	"pumpkins": {
		"name": "pumpkins", "from": 212, "until": 268, "weeks": 15.0, "good": [3.0, 4.6, 6.4], "unit": ["load", "loads"],
		"when": "Pumpkins go in during May and June.", "seed": "seed_pumpkin", "kept": "",
		"planted": "A few seeds to a mound, with room left for the vines to run.",
	},
}
const STRIPS_PER_BAG := 3
## How many weeks before a child is born, once one is on the way.
const WEEKS_TO_BIRTH := 38
const VISITS_TO_MARRY := 3
## Weeks to mourn before thinking of marrying again.
const MOURNING := 26
## Daylight each job takes, in hours.
const HOURS := {
	"chop": 1.5, "plow": 1.25, "plant": 1.0, "hoe": 0.75, "harvest": 1.25, "garden": 2.0, "dig_garden": 2.0,
	"hunt": 4.0, "fell": 1.0, "haul": 2.0, "rock": 0.5, "dig_stone": 1.5, "hire": 6.0, "walls": 4.0, "well": 4.0, "ditch": 4.0, "tend": 1.5, "trip": 7.0, "call": 4.0,
	"light": 0.25, "mulch": 0.5, "smoke": 1.5, "salt": 1.0, "dry": 1.5,
}
## What you can build, one stage at a time: [what the job is called, hours, logs,
## stone, what you see when it is done].
const BUILDINGS := {
	"cabin": [
		["Lay the foundation stones", 2.0, 0, 6, "Flat stones at the corners and under the long walls. It looks small, marked out on the grass."],
		["Raise the walls", 3.0, 8, 0, "You notch each log and roll it up on skids. The walls are knee high."],
		["Raise the walls higher", 3.0, 8, 0, "The walls are as high as your chest, with gaps left for a door and windows."],
		["Finish the walls", 3.0, 8, 0, "The top logs are on. It has the shape of a house now."],
		["Put on the roof", 4.0, 6, 0, "Rafters, then split shingles, a row at a time. For the first time you stand inside and see no sky."],
		["Build the chimney and hearth", 4.0, 0, 12, "Creek stone and clay, all the way up. You light the first fire, and the smoke goes where it should."],
	],
	"fence": [
		["Split rails for the fence", 3.0, 6, 0, "The first panels zigzag along one side of the field."],
		["Lay more of the fence", 3.0, 6, 0, "Two sides are done. A deer stands and considers it."],
		["Finish the fence", 3.0, 6, 0, "The last rails go on. The field is closed in."],
	],
	"barn": [
		["Set the barn posts", 3.0, 8, 6, "Eight heavy posts and the beams across them."],
		["Close in the barn", 4.0, 10, 0, "The sides go on, and it is suddenly dark and quiet inside."],
		["Roof the barn", 4.0, 8, 0, "The roof is on. There is room for the corn, and the team is out of the weather."],
	],
	"windbreak": [
		["Set a windbreak of brush", 3.0, 4, 0, "Stakes, and cedar brush woven between them, along the back of the field. The wind has to go around."],
	],
	"smokehouse": [
		["Raise the smokehouse", 3.0, 8, 4, "Four tight little walls on a stone footing, and no window."],
		["Roof the smokehouse", 2.5, 4, 2, "Poles to hang meat from, and a pit for a slow hickory fire. It smells good already."],
	],
	"cellar": [
		["Dig a root cellar", 4.0, 0, 0, "You dig back into the slope until the air is cool and does not change."],
		["Line and roof the cellar", 4.0, 5, 10, "Stone walls, a log roof, and earth over the top. Nothing in here will freeze or cook."],
	],
	"room": [
		["Lay stones for a second room", 2.0, 0, 8, "The new corners are marked out against the end of the cabin."],
		["Raise the new walls", 4.0, 14, 0, "The new logs are notched into the old ones. You cut a way through between them."],
		["Roof the new room and floor the loft", 4.0, 10, 0, "One roof covers both rooms, and there is a loft to sleep in under it."],
	],
	"farmhouse": [
		["Lay the farmhouse foundation", 5.0, 0, 24, "The stones run out past the cabin on the back side. It is going to be a big house."],
		["Raise the farmhouse frame", 5.0, 24, 0, "Neighbors come for the day, and the frame goes up around the old cabin. Its logs will stay inside the walls."],
		["Nail on the clapboards", 5.0, 16, 0, "Board by board the cabin disappears. The new windows catch the light.", "fittings"],
		["Roof it and build the porches", 5.0, 14, 6, "Two storeys, stairs, and a porch on each floor. You walk from room to room without saying much."],
	],
}
const LOGS_PER_TREE := 4
const STONE_PER_ROCK := 3
## What you can make at the workbench: name, hours, logs, stone, and what it is
## good for. Each is made once and lasts.
const CRAFTS := {
	"maul": {"name": "Maul and wedges", "hours": 1.5, "logs": 1, "stone": 0, "good": "Splits another load each time you cut firewood."},
	"sledge": {"name": "Sledge", "hours": 2.5, "logs": 3, "stone": 0, "good": "Drags home two more logs from each tree, and two more stones from each rock."},
	"hoe": {"name": "Hickory-handled hoe", "hours": 1.0, "logs": 1, "stone": 0, "good": "Hoeing goes nearly twice as fast."},
	"snares": {"name": "Rabbit snares", "hours": 1.5, "logs": 1, "stone": 0, "good": "Brings in a little meat most weeks, with no powder."},
	"rack": {"name": "Smoking rack", "hours": 2.0, "logs": 2, "stone": 4, "good": "Smokes two quarters of venison at a time, so that they keep."},
	"barrel": {"name": "Salting barrel", "hours": 2.0, "logs": 2, "stone": 0, "good": "Puts down four quarters of venison in a sack of salt. It keeps for a year."},
	"scarecrow": {"name": "Scarecrow", "hours": 1.0, "logs": 1, "stone": 0, "good": "Keeps the crows from pulling up young corn."},
	"beds": {"name": "Beds off the floor", "hours": 3.0, "logs": 4, "stone": 0, "good": "Everyone sleeps warm and gets their strength back faster."},
}
## How many times you must work at each improvement.
const FIX_JOBS := {"walls": 1, "well": 3, "ditch": 2}
const FIXES := {"walls": "shelter", "well": "water", "ditch": "dry"}
const CURES := {"flux": "laudanum", "ague": "quinine", "lung fever": ""}
const ILL_WORDS := {
	"flux": "has the flux", "ague": "has the ague, a shaking fever", "lung fever": "has lung fever",
}
const SPRING_FLOODS := Vector2i(160, 240)
const WINTER_END := 165
const SEASON_WORDS := {
	"Fall": "Fall.  The leaves are turning. Get the corn in, stack wood, and seal the walls before the cold.",
	"Winter": "Winter.  The days are short now and the ground is hard. Keep the fire fed and make the food last.",
	"Spring": "Spring.  The creek is loud and the buds are swelling. Plow when the ground dries. Corn goes in from the middle of April.",
	"Summer": "Summer.  Long days and heat. Keep the corn hoed, and be careful of the water.",
}

enum Ground { SOD, PLOWED, PLANTED, STUBBLE }

var journey: Journey
var site: HomeSite
## Weeks lived here.
var weeks := 0
## The time of day.
var hour := 7.0
var wood := 9
var strips: Array[Dictionary] = []
## Logs ready to build with.
var logs := 0
var stone := 0
## What you have made at the workbench.
var made: Array[String] = []
## How many stages of each building are finished.
var built := {"cabin": 0, "fence": 0, "barn": 0, "room": 0, "farmhouse": 0, "windbreak": 0, "smokehouse": 0, "cellar": 0}
## Which of the trees around the yard you have cut down.
var felled: Array[int] = []
## Which of the loose rocks you have gathered.
var gathered: Array[int] = []
## Weeks since the garden was planted, or -1.
var garden := -1
var snow := 0.0
var health: Array[float] = [85.0, 85.0, 85.0, 85.0]
## What each person has, or "" when well.
var ill: Array[String] = ["", "", "", ""]
var dosed: Array[bool] = [false, false, false, false]
var tended := false
var fixes := {"walls": 0, "well": 0, "ditch": 0}
## How much game is left in the woods, from 0 to 1.
var game := 1.0
var shots: int:
	get: return journey.shots
	set(left): journey.shots = left
## Whether the fire is burning: the campfire at first, then the hearth.
var hearth := false
## Bundles of straw from the harvest.
var straw := 0
## What is on fire, or "", and how many buckets have gone on it.
var ablaze := ""
var doused := 0
## The last day lightning came down close by.
var struck_on := -1
var last_help := -99
## Strips' worth of loose seed for each crop, out of an opened bag.
var seed := {}
## What goes in the next strip you plant.
var crop_choice := "corn"
## Visits paid to find each person a match, by their place in the family.
var visits := {}
var called := false
## The women hoping for a child, and the week a child is due for each who has
## one on the way.
var hoping: Array[int] = []
var due := {}
## Children born and not yet named.
var unnamed: Array[int] = []
## Someone who would join the family if you say yes: kind (match or child),
## name, woman, age and, for a match, whom they would marry.
var asking := {}
var last_child_asked := -10
var hungry_weeks := 0
var cold_weeks := 0
## What happened in the week that just passed, and whether any of it was bad.
var news: Array[String] = []
var alarm := false


func _init(whose: Journey, where: HomeSite) -> void:
	journey = whose
	site = where
	health.fill(maxf(85.0 - journey.strain, 40.0))
	for i in STRIPS:
		strips.append({"ground": Ground.SOD, "grown": 0.0, "weeds": 0.0, "harm": 0.0})
	hour = Almanac.sunrise(journey.day)


## The land's own quality, better for any work you have done on it.
func quality(which: String) -> int:
	var better := 0
	if which == "shelter" and is_built("farmhouse"):
		return 2
	for fix: String in FIXES:
		if FIXES[fix] == which and is_fixed(fix):
			better = 1
	return mini(int(site.quality[which]) + better, 2)


func is_fixed(fix: String) -> bool:
	return int(fixes[fix]) >= int(FIX_JOBS[fix])


func is_built(what: String) -> bool:
	return int(built[what]) >= (BUILDINGS[what] as Array).size()


## The next stage of a building, or an empty list when it is finished.
func next_stage(what: String) -> Array:
	return [] if is_built(what) else BUILDINGS[what][built[what]]


## The sky right now.
func weather() -> String:
	return journey.sky(hour)


func week_weather() -> String:
	return Almanac.weather(journey.land_seed, journey.day)


func warmth() -> float:
	return Almanac.warmth(journey.land_seed, journey.day)


func light_left() -> float:
	return maxf(Almanac.sunset(journey.day) - hour, 0.0)


func powder_shots() -> int:
	return journey.powder_shots()


func food_weeks() -> int:
	return int(journey.food_pounds() / (FOOD_PER_PERSON * journey.mouths()))


## Loads of wood the fire takes in a week as cold as this one.
func wood_need() -> int:
	var cold := warmth()
	var need := 4 if cold < 3.0 else (3 if cold < 9.0 else (2 if cold < 15.0 else 1))
	if week_weather() == "blizzard":
		need += 2
	return need + 1 if quality("shelter") == 0 and cold < 9.0 else need


## Every well person over ten is a pair of hands, and more hands make each job quicker.
func hours_for(job: String, i := 0) -> float:
	var hours: float = float(next_stage(job)[1]) if BUILDINGS.has(job) else HOURS[job]
	if job == "hoe" and made.has("hoe"):
		hours *= 0.55
	if job == "plow":
		if journey.team() == "":
			hours *= 2.4
		if strips[i]["ground"] == Ground.STUBBLE:
			hours *= 0.6
	return hours * maxf(1.0 + 0.1 * (4 - hands()), 0.6)


func hands() -> int:
	var count := 0
	for who in journey.names.size():
		if not journey.lost.has(who) and ill[who] == "" and journey.age(who) >= 10:
			count += 1
	return count


## 0 for the first cabin, 1 with a second room, 2 for the farmhouse.
func house_size() -> int:
	return 2 if is_built("farmhouse") else (1 if is_built("room") else 0)


func house_word() -> String:
	return "house" if is_built("farmhouse") else ("cabin" if is_built("cabin") else "wagon")


## How many people the house has room for.
func sleeps() -> int:
	return [6, 9, 14][house_size()]


func has_room() -> bool:
	return is_built("cabin") and journey.living() + due.size() < sleeps()


## Which crop is in strip [param i].
func crop_in(i: int) -> String:
	return strips[i].get("crop", "corn")


func in_season(crop: String) -> bool:
	var at := Almanac.day_of_year(journey.day)
	var from: int = CROPS[crop]["from"]
	var until: int = CROPS[crop]["until"]
	return (at >= from and at <= until) or at + Almanac.YEAR <= until


func has_seed(crop: String) -> bool:
	var kept: String = CROPS[crop]["kept"]
	return int(seed.get(crop, 0)) > 0 or journey.count(CROPS[crop]["seed"]) > 0 or (kept != "" and journey.count(kept) > 0)


## The crops you could plant today.
func crops_ready() -> Array[String]:
	var ready: Array[String] = []
	for crop: String in CROPS:
		if in_season(crop) and has_seed(crop):
			ready.append(crop)
	return ready


## Takes a strip's worth of seed: loose first, then a new bag, then a bushel
## of your own from the last harvest.
func _take_seed(crop: String) -> void:
	if int(seed.get(crop, 0)) <= 0:
		var bag: String = CROPS[crop]["seed"]
		var from: String = bag if journey.count(bag) > 0 else CROPS[crop]["kept"]
		journey.stock[from] = journey.count(from) - 1
		seed[crop] = STRIPS_PER_BAG
	seed[crop] = int(seed[crop]) - 1


## What strip [param i] of the field is ready for, or "" for nothing.
func strip_job(i: int) -> String:
	match int(strips[i]["ground"]):
		Ground.SOD, Ground.STUBBLE:
			return "plow"
		Ground.PLOWED:
			return "plant"
	if strips[i]["grown"] >= 1.0 or (crop_in(i) != "wheat" and Almanac.season(journey.day) == "Fall" and strips[i]["grown"] > 0.3):
		return "harvest"
	return "hoe" if strips[i]["weeds"] > 0.2 else ""


func garden_job() -> String:
	if garden < 0:
		return "garden"
	return "dig_garden" if garden >= 18 or Almanac.season(journey.day) == "Fall" else ""


## Empty when the job can be done now, otherwise the reason it cannot.
func why_not(job: String, i := 0) -> String:
	var at := Almanac.day_of_year(journey.day)
	var frozen := Almanac.season(journey.day) == "Winter" and (snow > 0.2 or warmth() < 3.0)
	var now := weather()
	if now == "blizzard" and not SHELTERED.has(job):
		return "You cannot see your own hands in this. Stay by the fire until it blows out."
	if now in ["thunder", "downpour"] and FIELD_WORK.has(job):
		return "Lightning is close. Stay out of the open until it passes." if now == "thunder" else "It is coming down too hard, and the ground is soup. Wait for it to ease."
	match job:
		"plow":
			if frozen:
				return "The ground is frozen hard."
		"light":
			if hearth:
				return "The fire is burning."
			if wood < 1:
				return "There is no wood to burn. Split some."
		"mulch":
			if straw < 1:
				return "You have no straw. It comes from a harvested strip."
		"smoke":
			if not made.has("rack") and not is_built("smokehouse"):
				return "That takes a smoking rack or a smokehouse."
			if journey.count("venison") + journey.count("fish") < 1:
				return "You have no fresh meat or fish to smoke."
			if wood < 1:
				return "There is no wood for the smoke."
		"salt":
			if not made.has("barrel"):
				return "That takes a salting barrel, from the workbench."
			if journey.count("venison") + journey.count("fish") < 1:
				return "You have no fresh meat or fish to salt."
			if journey.count("salt") < 1:
				return "You have no salt. The store sells it."
		"dry":
			if journey.count("pumpkins") < 2 and journey.count("potatoes") < 1:
				return "You have no pumpkins or potatoes to slice and dry."
			if not hearth:
				return "Light the fire first."
		"plant":
			if crops_ready().is_empty():
				for crop: String in CROPS:
					if in_season(crop):
						return "You have no %s seed. The country store sells it." % ("pumpkin" if crop == "pumpkins" else crop)
				return CROPS["wheat" if at > 262 or at < 20 else "corn"]["when"]
		"garden":
			if at < 172 or at > 262:
				return "The garden goes in from late March to the middle of June."
			if journey.count("seed_garden") < 1:
				return "You have no garden seed. The country store sells it."
		"chop":
			if wood >= WOOD_ROOM:
				return "The woodpile is as high as you can stack it."
		"hunt":
			if powder_shots() < SHOTS_PER_HUNT:
				return "You have no powder left."
		"well", "ditch":
			if frozen:
				return "The ground is frozen hard."
		"tend":
			if tended:
				return "You have already sat with them today."
		"call":
			if called:
				return "You have already been calling this week."
			if snow > 0.75:
				return "The snow is too deep for the road this week."
		"trip":
			if snow > 0.75:
				return "The snow is too deep for the road this week."
	if FIX_JOBS.has(job) and is_fixed(job) or BUILDINGS.has(job) and is_built(job):
		return "That work is done."
	if job == "walls" and not is_built("cabin"):
		return "Finish the cabin first."
	if BUILDINGS.has(job):
		var short := _short_of(next_stage(job)[2], next_stage(job)[3])
		if short != "":
			return short
		if next_stage(job).size() > 5 and journey.count(next_stage(job)[5]) < 1:
			return "That takes nails and window glass. The country store sells them."
	if job in ["room", "farmhouse"] and not is_built("cabin" if job == "room" else "room"):
		return "Finish what you have started first."
	if job in ["windbreak", "smokehouse", "cellar"] and not is_built("cabin"):
		return "Finish the cabin first."
	if job in ["room", "farmhouse", "cellar"] and built[job] == 0 and frozen:
		return "The ground is frozen hard."
	if job == "well" and stone < 5:
		return _short_of(0, 5)
	if job == "cabin" and built["cabin"] == 0 and frozen:
		return "The ground is frozen hard."
	var hours := hours_for(job, i)
	if hours > light_left() + 0.25:
		return "It is too dark to work. Time for bed." if light_left() < 0.75 else "That takes %s, and there is not enough light left." % hours_text(hours)
	return ""


func _short_of(needs_logs: int, needs_stone: int) -> String:
	if logs < needs_logs:
		return "That takes %d logs, and you have %d. Fell a tree." % [needs_logs, logs]
	if stone < needs_stone:
		return "That takes %d stones, and you have %d. Gather some rocks." % [needs_stone, stone]
	return ""


## Empty when something can be made now, otherwise the reason it cannot.
func why_not_make(what: String) -> String:
	var craft: Dictionary = CRAFTS[what]
	if made.has(what):
		return "You have made that already."
	var short := _short_of(craft["logs"], craft["stone"])
	if short != "":
		return short
	if float(craft["hours"]) > light_left() + 0.25:
		return "That takes %s, and there is not enough light left." % hours_text(craft["hours"])
	return ""


func make(what: String) -> void:
	var craft: Dictionary = CRAFTS[what]
	logs -= int(craft["logs"])
	stone -= int(craft["stone"])
	hour += float(craft["hours"])
	made.append(what)
	journey.changed.emit()
	changed.emit()


## Does a job and returns what came of it. Check [method why_not] first.
func work(job: String, i := 0) -> String:
	hour += hours_for(job, i)
	var words := ""
	match job:
		"cabin", "fence", "barn", "room", "farmhouse", "windbreak", "smokehouse", "cellar":
			var stage := next_stage(job)
			logs -= int(stage[2])
			stone -= int(stage[3])
			if stage.size() > 5:
				journey.stock[stage[5]] = journey.count(stage[5]) - 1
			built[job] = int(built[job]) + 1
			words = stage[4]
			if job == "cabin" and is_built("cabin"):
				hearth = true
		"light":
			hearth = true
			wood -= 1
			words = "The kindling catches, and the fire draws."
		"mulch":
			straw -= 1
			strips[i]["mulched"] = true
			words = "You spread straw between the rows. It holds the soil, and it takes the edge off a frost."
		"smoke", "salt":
			var room := 4 if job == "salt" else (8 if is_built("smokehouse") else 2)
			var fresh := mini(journey.count("venison"), room)
			# Fish go in wherever the meat leaves room.
			var fish := mini(journey.count("fish"), (room - fresh) * 25)
			journey.stock["fish"] = journey.count("fish") - fish
			journey.stock["cured_fish"] = journey.count("cured_fish") + fish
			journey.stock["venison"] = journey.count("venison") - fresh
			journey.stock["cured"] = journey.count("cured") + fresh
			if job == "salt":
				journey.stock["salt"] = journey.count("salt") - 1
			else:
				wood -= 1
			var what := " and ".join((["%d lb of meat" % (fresh * 25)] if fresh > 0 else []) + (["%d lb of fish" % fish] if fish > 0 else []))
			words = "%s %s %s, and it will keep." % [what, "are" if fresh > 0 and fish > 0 else "is", "down in salt" if job == "salt" else "hung in the smoke"]
		"dry":
			var pumpkins := mini(journey.count("pumpkins"), 4)
			var potatoes := mini(journey.count("potatoes"), 1) if pumpkins < 2 else 0
			journey.stock["pumpkins"] = journey.count("pumpkins") - (pumpkins if potatoes == 0 else 0)
			journey.stock["potatoes"] = journey.count("potatoes") - potatoes
			var strings := 2 if potatoes > 0 else pumpkins
			journey.stock["dried"] = journey.count("dried") + strings
			words = "Sliced thin and strung by the fire. There are %d lb of it, and it will keep." % (strings * 20)
		"fell":
			felled.append(i)
			logs += LOGS_PER_TREE + (2 if made.has("sledge") else 0)
			words = "It leans, cracks and comes down. You trim it and drag it home. You have %d logs." % logs
		"haul":
			logs += LOGS_PER_TREE + (2 if made.has("sledge") else 0)
			words = "You cut a tree back in the woods and drag the logs home. You have %d." % logs
		"rock", "dig_stone":
			if job == "rock":
				gathered.append(i)
			stone += STONE_PER_ROCK * (1 if job == "rock" else 2) + (2 if made.has("sledge") else 0)
			words = "You pry it loose and carry it home in pieces. You have %d stones." % stone
		"hire":
			journey.stock["corn"] = journey.count("corn") + 1
			words = "You work the day for a neighbor, and come home with a bushel of corn for it."
		"chop":
			var split := WOOD_PER_JOB + (1 if made.has("maul") else 0)
			wood = mini(wood + split, WOOD_ROOM)
			words = "You split and stack %d loads of wood. The pile holds %d." % [split, wood]
		"plow":
			strips[i] = {"ground": Ground.PLOWED, "grown": 0.0, "weeds": 0.0, "harm": 0.0}
			words = "The team leans in, and the sod tears and turns under." if journey.team() != "" else "You turn the sod by hand, a spadeful at a time."
		"plant":
			var ready := crops_ready()
			var crop: String = crop_choice if ready.has(crop_choice) else ready[0]
			_take_seed(crop)
			strips[i]["ground"] = Ground.PLANTED
			strips[i]["crop"] = crop
			words = CROPS[crop]["planted"]
		"hoe":
			strips[i]["weeds"] = 0.0
			words = "You chop out the weeds and pull dirt up around the stalks."
		"harvest":
			var got := bushels(i)
			var crop := crop_in(i)
			journey.stock[crop] = journey.count(crop) + got
			if crop == "pumpkins":
				seed[crop] = int(seed.get(crop, 0)) + STRIPS_PER_BAG
			strips[i] = {"ground": Ground.STUBBLE, "grown": 0.0, "weeds": 0.0, "harm": 0.0}
			if crop != "pumpkins":
				straw += 2
			words = "You bring in %d %s of %s." % [got, CROPS[crop]["unit"][0 if got == 1 else 1], CROPS[crop]["name"]]
			if got <= 2:
				words += " " + _poor_crop_words()
		"garden":
			journey.stock["seed_garden"] = journey.count("seed_garden") - 1
			garden = 0
			words = "Beans, cabbages and potatoes go in by the fence. Greens will come in six weeks or so."
		"dig_garden":
			var full := garden >= 14
			garden = -1
			var dug := 4 if full else 1
			journey.stock["potatoes"] = journey.count("potatoes") + dug
			words = "You dig the last of the garden: %d %s of potatoes." % [dug, "bushel" if dug == 1 else "bushels"]
		"hunt":
			words = _hunt()
		"walls", "well", "ditch":
			words = _improve(job)
		"call":
			words = _pay_calls(i)
		"tend":
			tended = true
			words = "You bring water and broth, and sit with them a while."
	journey.changed.emit()
	changed.emit()
	return words


func bushels(i: int) -> int:
	var strip := strips[i]
	var full: float = CROPS[crop_in(i)]["good"][quality("soil")]
	return int(round(full * minf(strip["grown"], 1.0) * (1.0 - float(strip["harm"]))))


func _poor_crop_words() -> String:
	if quality("soil") == 0:
		return "There is too much stone in this ground."
	return "Weeds, weather and hungry animals took the rest."


func _hunt() -> String:
	if shots < SHOTS_PER_HUNT:
		journey.stock["powder"] = journey.count("powder") - 1
		shots += Journey.SHOTS_PER_BOX
	shots -= SHOTS_PER_HUNT
	var roll := Almanac._luck(journey.land_seed, journey.day, 100 + int(hour * 4.0)).randf()
	var chance := game * (0.8 if snow > 0.2 else 0.65)
	game = maxf(game - 0.12, 0.1)
	if roll < chance:
		journey.stock["venison"] = journey.count("venison") + 3
		return "Tracks lead you to a deer at the edge of the woods. You carry home three quarters of venison.\n\nYou have %d shots left." % powder_shots()
	if roll < chance + 0.25:
		journey.stock["venison"] = journey.count("venison") + 1
		return "No deer, but enough squirrels and turkey to be worth the walk.\n\nYou have %d shots left." % powder_shots()
	return "%s\n\nYou have %d shots left." % [
		"You have hunted these woods hard, and there is little left in them." if game < 0.45 else "You see a white tail going away, and nothing else all day.",
		powder_shots(),
	]


func _improve(fix: String) -> String:
	if fix == "well":
		stone -= 5
	fixes[fix] = int(fixes[fix]) + 1
	if not is_fixed(fix):
		return "A good start. It needs about %d more hours." % int(HOURS[fix] * (int(FIX_JOBS[fix]) - int(fixes[fix])))
	return {
		"walls": "You press clay and moss into every gap between the logs. The candle stops flickering.",
		"well": "The well is dug and lined with stone. The water comes up cold and clear.",
		"ditch": "The ditch runs the length of the field. High water has somewhere else to go now.",
	}[fix]


## Gives medicine to someone. Returns what came of it.
func dose(who: int) -> String:
	var cure: String = CURES[ill[who]]
	if cure == "" or journey.count(cure) < 1 or dosed[who]:
		return ""
	journey.stock[cure] = journey.count(cure) - 1
	dosed[who] = true
	journey.changed.emit()
	return "%s takes the %s and sleeps." % [journey.names[who], cure]


## Ends the day. The rest of the week goes by, and [member news] tells of it.
func sleep() -> void:
	news.clear()
	alarm = false
	var season := Almanac.season(journey.day)
	var luck := Almanac._luck(journey.land_seed, journey.day, 3)
	if ablaze != "":
		burn_down()
	var cold := _burn_wood()
	var hunger := _eat()
	_nature(luck)
	_grow()
	_bodies(cold, hunger, luck)
	_neighbors(luck)
	journey.day += 7
	weeks += 1
	called = false
	_family_grows()
	hour = Almanac.sunrise(journey.day)
	tended = false
	dosed.fill(false)
	game = minf(game + 0.05, 1.0)
	journey.heat = 1.0
	journey.wet = 0.0
	var sky := week_weather()
	if sky == "snow" or sky == "blizzard":
		snow = minf(snow + (0.6 if sky == "snow" else 1.0), 1.0)
	elif warmth() > 2.0:
		snow = maxf(snow - (0.4 if warmth() < 6.0 else 1.0), 0.0)
	if Almanac.season(journey.day) != season:
		news.push_front(SEASON_WORDS[Almanac.season(journey.day)])
		alarm = true
	journey.changed.emit()
	changed.emit()


## Lets up to four weeks pass doing only what keeps you alive. Stops when
## something needs you.
func carry_on() -> void:
	var told: Array[String] = []
	for i in 4:
		if not hearth and why_not("light") == "":
			work("light")
		while wood < wood_need() * 2 and why_not("chop") == "":
			work("chop")
		if food_weeks() < 6 and why_not("hunt") == "":
			work("hunt")
		if ill.any(func(what: String) -> bool: return what != "") and why_not("tend") == "":
			work("tend")
		sleep()
		told.append_array(news)
		if alarm or weeks == YEAR_WEEKS:
			break
	news = told


## Returns how cold the house was, from 0 to 1.
func _burn_wood() -> float:
	var need := wood_need()
	var burned := mini(need, wood)
	if not hearth:
		if warmth() >= 12.0:
			return 0.0
		cold_weeks += 1
		alarm = true
		news.append("Nobody lit the fire, and it was a cold week.")
		return 0.7 if warmth() < 5.0 else 0.4
	wood -= burned
	if week_weather() == "blizzard" and Almanac._luck(journey.land_seed, journey.day, 9).randf() < 0.4:
		hearth = false
		news.append("The blizzard howled for days, and at the end of it wind came down the chimney and put out the fire." if is_built("cabin")
			else "The blizzard buried the fire.")
		alarm = true
	if burned == need or warmth() >= 12.0:
		if not is_built("cabin") and warmth() < 9.0:
			news.append("You all slept in the wagon, and the cold came through the canvas.")
			return 0.5
		return 0.0
	hearth = false
	cold_weeks += 1
	alarm = true
	news.append("The wood ran out, and the house was cold.")
	return 1.0 - float(burned) / need


## Returns how hungry everyone was, from 0 to 1.
func _eat() -> float:
	var need := FOOD_PER_PERSON * journey.mouths()
	if _has_greens():
		need *= 0.7
	var had := minf(need, journey.food_pounds())
	journey.eat(need)
	if made.has("snares") and Almanac._luck(journey.land_seed, journey.day, 4).randf() < 0.6:
		journey.stock["venison"] = journey.count("venison") + 1
	_spoil_stores()
	if had >= need - 1.0:
		if food_weeks() < 3:
			news.append("Food is getting low. There is enough for %d more weeks." % food_weeks())
			alarm = true
		return 0.0
	hungry_weeks += 1
	alarm = true
	news.append("There was not enough to eat." if had > 0.0 else "There was nothing to eat.")
	return 1.0 - had / need


## What is badly kept goes bad: fresh meat in the heat, and roots in the frost.
func _spoil_stores() -> void:
	var at := Almanac.day_of_year(journey.day)
	var cellar := is_built("cellar")
	if journey.spoil_fish(7, warmth()) > 0:
		news.append("The fresh fish did not last the week. Smoked or salted, it would have kept.")
	if warmth() > 10.0 and _lose_some("venison", 0.5) > 0:
		news.append("Fresh meat turned in the warm weather. Smoked or salted, it would have kept.")
	if warmth() < 0.0 and not cellar and _lose_some("potatoes", 0.25) > 0:
		news.append("Some of the potatoes froze and went black. A root cellar would save the rest.")
	if at > 60 and at < 330 and _lose_some("pumpkins", 0.05 if cellar else 0.25) > 0 and not cellar:
		news.append("Some of the pumpkins have gone soft. Dry them, or dig a root cellar.")


## What is in store, and what will not last.
func keeping_text() -> String:
	var lines: Array[String] = ["You have food for %d weeks." % food_weeks()]
	if journey.count("venison") > 0:
		lines.append("%d lb of fresh meat. %s" % [journey.count("venison") * 25, "It will turn in this warmth." if warmth() > 10.0 else "The cold is keeping it, for now."])
	if journey.count("cured") > 0:
		lines.append("%d lb of meat smoked or salted. It keeps." % (journey.count("cured") * 25))
	if journey.count("fish") > 0:
		lines.append("%d lb of fresh fish. It will not last the week." % journey.count("fish"))
	if journey.count("cured_fish") > 0:
		lines.append("%d lb of fish smoked or salted. It keeps." % journey.count("cured_fish"))
	if journey.count("dried") > 0:
		lines.append("%d lb dried. It keeps." % (journey.count("dried") * 20))
	for what: String in ["potatoes", "pumpkins"]:
		if journey.count(what) > 0:
			lines.append("%s for the winter. %s" % [what.capitalize(), "Safe in the root cellar." if is_built("cellar") else "Frost will get into them without a root cellar."])
	return "\n".join(lines)


func _lose_some(what: String, part: float) -> int:
	var lost := roundi(journey.count(what) * part + 0.2)
	journey.stock[what] = journey.count(what) - mini(lost, journey.count(what))
	return lost


func _has_greens() -> bool:
	return garden >= 6


## Floods and bears.
func _nature(luck: RandomNumberGenerator) -> void:
	var at := Almanac.day_of_year(journey.day)
	var flood := luck.randf()
	var bear := luck.randf()
	var risk: float = [0.17, 0.05, 0.0][quality("dry")] if at >= SPRING_FLOODS.x and at < SPRING_FLOODS.y else 0.0
	if week_weather() == "downpour":
		risk = maxf(risk, [0.15, 0.04, 0.0][quality("dry")])
	if flood < risk:
		alarm = true
		wood = int(wood * 0.4)
		journey.spoil(journey.food_pounds() * (0.08 if is_built("barn") else 0.2))
		var washed := 0
		for strip in strips:
			if strip["ground"] == Ground.PLANTED:
				strip["ground"] = Ground.PLOWED
				strip["grown"] = 0.0
				washed += 1
		news.append("The creek came up in the night and through the yard. It took wood and food%s." % (
			", and washed out the field" if washed > 0 else ""))
		if not is_fixed("ditch"):
			news.append("A ditch above the field would turn the next one.")
	var awake := at < 75 or at >= 172
	var mice := at < 200
	if awake and bear < [0.06, 0.02, 0.0][quality("quiet")]:
		alarm = true
		if powder_shots() > 0:
			shots -= 1
			if shots < 0:
				journey.stock["powder"] = journey.count("powder") - 1
				shots += Journey.SHOTS_PER_BOX
			news.append("A bear came for the stores. One shot over its head sent it off.")
		else:
			var lost := journey.spoil(40.0 if is_built("barn") else 90.0)
			news.append("A bear broke in for the stores and ate %d lb. With no powder, you could only shout at it." % lost)

	if mice and not is_built("barn") and journey.count("corn") > 3 and luck.randf() < 0.25:
		journey.stock["corn"] = journey.count("corn") - 1
		news.append("Mice and damp got into a bushel of the corn. It would keep in a barn.")


## What a week of weather, and crows, do to the crops. Each harm names what
## would have helped.
func _harm_crops() -> void:
	var sky := week_weather()
	var at := Almanac.day_of_year(journey.day)
	var frost := (at < 25 or at > 340 or (at > 190 and at < 222)) and warmth() < 9.0
	var told := {}
	for i in STRIPS:
		var strip := strips[i]
		if strip["ground"] != Ground.PLANTED:
			continue
		var wheat := crop_in(i) == "wheat"
		var mulched: bool = strip.get("mulched", false)
		var grown: float = strip["grown"]
		var harm := 0.0
		if sky == "downpour":
			harm += (0.05 if mulched else 0.12) * (0.5 if is_fixed("ditch") else 1.0)
			if not mulched:
				told["rain"] = "Hard rain washed soil out from around the crop. Straw mulch and a ditch would hold it."
		if sky in ["thunder", "blizzard"] and (wheat or grown > 0.4):
			harm += 0.02 if is_built("windbreak") else 0.09
			if not is_built("windbreak"):
				told["wind"] = "The wind laid some of the crop flat. A windbreak would shelter it."
		if frost and not wheat and grown < 0.95:
			harm += 0.05 if mulched else 0.2
			if not mulched:
				told["frost"] = "Frost nipped the field. Straw over the rows would keep it off."
		if crop_in(i) == "corn" and grown < 0.2 and not made.has("scarecrow"):
			harm += 0.05
			told["crows"] = "Crows are pulling up the young corn. A scarecrow would keep them wary."
		strip["harm"] = minf(float(strip["harm"]) + harm, 0.85)
	for why: String in told:
		news.append(told[why])


## Lightning comes down close by. Returns what it hit: "tree", "barn" or "".
func strike() -> String:
	struck_on = journey.day
	var luck := Almanac._luck(journey.land_seed, journey.day, 10)
	var roll := luck.randf()
	if is_built("barn") and roll < 0.2:
		ablaze = "barn"
		doused = 0
		changed.emit()
		return "barn"
	if roll > 0.6:
		return ""
	for i in 24:
		if not felled.has(i):
			felled.append(i)
			logs += LOGS_PER_TREE
			changed.emit()
			return "tree"
	return ""


## A bucket of water goes on. Returns true when the fire is out.
func douse() -> bool:
	doused += 1
	if doused >= BUCKETS:
		ablaze = ""
	changed.emit()
	return ablaze == ""


func burn_down() -> void:
	ablaze = ""
	built["barn"] = 0
	for what: String in ["corn", "wheat"]:
		journey.stock[what] = journey.count(what) / 2
	news.append("The barn burned to the ground, and half the grain went with it.")
	alarm = true
	journey.changed.emit()
	changed.emit()


## You were found half frozen. The day is over, and you are the worse for it.
func collapse() -> void:
	health[0] = maxf(health[0] - 25.0, 10.0)
	if ill[0] == "" and Almanac._luck(journey.land_seed, journey.day, 11).randf() < 0.5:
		ill[0] = "lung fever"
	hour = maxf(hour, Almanac.sunset(journey.day))
	journey.heat = 0.6
	journey.wet = 0.0
	changed.emit()


func _grow() -> void:
	_harm_crops()
	var warm := warmth()
	var at := Almanac.day_of_year(journey.day)
	var eaten := false
	for i in STRIPS:
		var strip := strips[i]
		if strip["ground"] != Ground.PLANTED:
			continue
		var wheat := crop_in(i) == "wheat"
		if not wheat and at > 22 and at < 190:
			strip["harm"] = minf(float(strip["harm"]) + 0.12, 1.0)
			if strip["harm"] >= 1.0:
				strip["ground"] = Ground.STUBBLE
			continue
		strip["grown"] = minf(float(strip["grown"]) + (1.0 if warm > 11.0 or wheat else 0.6) / float(CROPS[crop_in(i)]["weeks"]), 1.0)
		if strip["grown"] > 0.25 and not is_built("fence"):
			strip["harm"] = minf(float(strip["harm"]) + (0.015 if wheat else 0.035), 0.75)
			eaten = true
		if strip["grown"] < 0.8 and not wheat:
			if strip["weeds"] >= 0.45:
				strip["harm"] = minf(float(strip["harm"]) + 0.07, 0.75)
			strip["weeds"] = minf(float(strip["weeds"]) + (0.16 if crop_in(i) == "corn" else 0.07) * (0.5 if strip.get("mulched", false) else 1.0), 1.0)
	if eaten and weeks % 3 == 0:
		news.append("Deer have been in the field. A fence would keep them out.")
	if garden >= 0:
		garden += 1
		if at > 30 and at < 170:
			garden = -1
			news.append("Hard frost killed what was left of the garden.")
		elif garden == 6:
			news.append("The first greens are up. Everyone eats better for it.")


func _bodies(cold: float, hunger: float, luck: RandomNumberGenerator) -> void:
	var at := Almanac.day_of_year(journey.day)
	var hot := at >= 250 and at < 350
	var chill := cold * (0.6 if journey.count("blankets") >= 2 else 1.0)
	if at < WINTER_END and at > 40 and quality("shelter") == 0 and journey.count("blankets") < 2:
		chill = maxf(chill, 0.35)
	for who in journey.names.size():
		if journey.lost.has(who):
			continue
		var well := 4.0 + (2.0 if made.has("beds") else 0.0) + (2.0 if _has_greens() else 0.0)
		health[who] += -12.0 * chill - (15.0 if journey.age(who) > 0 else 0.0) * hunger + (well if chill == 0.0 and hunger == 0.0 else 0.0)
		if ill[who] != "":
			health[who] -= (7.0 if dosed[who] else 18.0) + well - (5.0 if tended else 0.0)
			if luck.randf() < 0.3 + (0.4 if dosed[who] else 0.0) + (0.2 if tended else 0.0):
				news.append("%s is over the %s." % [journey.names[who], ill[who]])
				ill[who] = ""
			else:
				alarm = true
		health[who] = clampf(health[who], 0.0, 100.0)
	# Only one new illness in a week, so there is time to answer it.
	var flux: float = [0.22, 0.07, 0.005][quality("water")] if hot else 0.0
	var ague: float = [0.09, 0.02, 0.0][int(site.quality["dry"])] if hot else 0.0
	var lungs := (0.015 + 0.25 * chill) if at > 50 and at < WINTER_END else 0.0
	var who := luck.randi_range(0, journey.names.size() - 1)
	var roll := luck.randf()
	if not journey.lost.has(who) and ill[who] == "":
		if roll < flux:
			_sicken(who, "flux", "The water turned bad in the heat." if quality("water") == 0 else "Bad water, most likely.")
		elif roll < flux + ague:
			_sicken(who, "ague", "It comes with the bad air off the wet ground, people say.")
		elif roll < flux + ague + lungs:
			_sicken(who, "lung fever", "The house has been too cold." if chill > 0.0 else "It is going around.")
	for one in journey.names.size():
		if journey.lost.has(one) or health[one] > 0.0:
			continue
		if one == 0:
			health[0] = 4.0
			news.append("You can hardly stand. Another week like this would finish you.")
			continue
		var cause := "hunger"
		if ill[one] != "":
			cause = "the " + ill[one]
		elif cold > hunger:
			cause = "the cold"
		journey.lose(one)
		hoping.erase(one)
		due.erase(one)
		visits.erase(one)
		if int(asking.get("with", -1)) == one:
			asking = {}
		ill[one] = ""
		news.append("%s died of %s. You bury %s on the rise behind the house." % [
			journey.names[one], cause, "her" if journey.is_woman(one) else "him"
		])
		alarm = true


func _sicken(who: int, what: String, why: String) -> void:
	ill[who] = what
	alarm = true
	news.append("%s %s. %s" % ["You" if who == 0 else journey.names[who], _have(who, ILL_WORDS[what]), why])


func _have(who: int, words: String) -> String:
	return words.replace("has", "have") if who == 0 else words


## Children, and people who ask to join you. It draws its own luck.
func _family_grows() -> void:
	var luck := Almanac._luck(journey.land_seed, journey.day, 5)
	for who: int in due.keys():
		if weeks < int(due[who]):
			continue
		due.erase(who)
		hoping.erase(who)
		var girl := luck.randf() < 0.5
		var child := _join(journey.spare_name(girl), girl, 0, luck.randi() % 1000 + 1)
		unnamed.append(child)
		health[who] = maxf(health[who] - 15.0, 20.0)
		news.append("%s had a baby %s in the night. Both are resting." % ["You" if who == 0 else journey.names[who], "girl" if girl else "boy"])
		alarm = true
	for who in hoping:
		var chance := luck.randf()
		if due.has(who) or not can_hope(who) or health[who] < 50.0 or chance > 0.22:
			continue
		due[who] = weeks + WEEKS_TO_BIRTH
		news.append("%s expecting a child. It should come in about nine months." % ("You are" if who == 0 else journey.names[who] + " is"))
		alarm = true
	var roll := luck.randf()
	if asking.is_empty() and weeks >= 8 and weeks - last_child_asked >= 30 and has_room() and roll < 0.1:
		last_child_asked = weeks
		var girl := luck.randf() < 0.5
		asking = {"kind": "child", "name": journey.spare_name(girl), "woman": girl, "age": luck.randi_range(4, 12), "looks": luck.randi() % 1000 + 1}
		alarm = true


func _join(called: String, woman: bool, years: int, looks: int) -> int:
	health.append(85.0)
	ill.append("")
	dosed.append(false)
	return journey.join(called, woman, years, looks)


## Whether a woman could have a child: married, of an age for it, and with room.
func can_hope(who: int) -> bool:
	return (not journey.lost.has(who) and journey.is_woman(who) and journey.married_to(who) >= 0
		and journey.age(who) >= 18 and journey.age(who) < 45 and has_room())


func hope(who: int, yes: bool) -> void:
	hoping.erase(who)
	if yes:
		hoping.append(who)
	changed.emit()


## Whether someone is free to marry.
func can_court(who: int) -> bool:
	return (not journey.lost.has(who) and journey.married_to(who) < 0 and journey.age(who) >= 18
		and journey.day - int(journey.kin[who].get("widowed", -9999)) >= MOURNING * 7 and has_room())


func _pay_calls(who: int) -> String:
	called = true
	visits[who] = int(visits.get(who, 0)) + 1
	var them := "you" if who == 0 else journey.names[who]
	if int(visits[who]) < VISITS_TO_MARRY:
		return [
			"There is a supper and some fiddle music at a neighbor's. %s danced twice with the same person." % ("You" if who == 0 else them),
			"A long walk home from the meeting house, and it was not the shortest way.",
		][int(visits[who]) - 1]
	visits.erase(who)
	var luck := Almanac._luck(journey.land_seed, journey.day, 6 + who)
	var woman := not journey.is_woman(who)
	asking = {
		"kind": "match", "name": journey.spare_name(woman, Journey.WOMEN[luck.randi() % 18] if woman else Journey.MEN[luck.randi() % 18]), "woman": woman,
		"age": maxi(journey.age(who) + luck.randi_range(-3, 3), 18), "with": who, "looks": luck.randi() % 1000 + 1,
	}
	return "%s and %s have come to an understanding." % [asking["name"], them]


## What the person who would join you has to say: [title, words].
func asking_words() -> Array[String]:
	if asking["kind"] == "match":
		var who: int = asking["with"]
		return ["A wedding", "%s, who is %d, would marry %s and come to live here." % [
			asking["name"], asking["age"], "you" if who == 0 else journey.names[who]]]
	return ["A child with nowhere to go", "A neighbor stops at the gate with a %s of %d. Cholera took %s parents on the road. %s is called %s.\n\nWill you take %s in?" % [
		"girl" if asking["woman"] else "boy", asking["age"], "her" if asking["woman"] else "his",
		"She" if asking["woman"] else "He", asking["name"], "her" if asking["woman"] else "him"]]


## Answers whoever is asking. Returns what came of it.
func answer(yes: bool) -> String:
	var who := asking
	asking = {}
	if not yes:
		return ""
	var new := _join(who["name"], who["woman"], who["age"], who["looks"])
	var words := "%s puts a small bundle down by the hearth. There is one more at the table now." % who["name"]
	if who["kind"] == "match":
		journey.marry(who["with"], new)
		words = "They are married at home, with the neighbors for witnesses. %s is one of the family now." % who["name"]
	journey.changed.emit()
	changed.emit()
	return words


## How the family stands, for the screen about adding to it.
func family_text() -> String:
	var lines: Array[String] = ["The %s sleeps %d, and there are %d of you." % [house_word(), sleeps(), journey.living()]]
	if not is_built("cabin"):
		lines = ["Finish the cabin before you think of adding to the family."]
	elif not has_room():
		lines.append("There is no room for anyone else. Build on to the %s first." % house_word())
	for who: int in due:
		lines.append("%s expecting a child in about %d weeks." % ["You are" if who == 0 else journey.names[who] + " is", maxi(int(due[who]) - weeks, 1)])
	for who in hoping:
		if not due.has(who):
			lines.append("%s hoping for a child." % ("You are" if who == 0 else journey.names[who] + " is"))
	for who: int in visits:
		lines.append("%s been out calling %d of %d times." % ["You have" if who == 0 else journey.names[who] + " has", visits[who], VISITS_TO_MARRY])
	return "\n".join(lines)


func _neighbors(luck: RandomNumberGenerator) -> void:
	var near := quality("neighbors")
	var worst := 100.0
	for who in journey.names.size():
		if not journey.lost.has(who):
			worst = minf(worst, health[who])
	var in_need := food_weeks() < 1 or worst < 45.0
	if not in_need or near == 0 or weeks - last_help < (5 if near == 2 else 9) or luck.randf() > 0.7:
		return
	last_help = weeks
	journey.stock["corn"] = journey.count("corn") + near
	wood += 4 * near
	news.append("Your neighbors heard you were in trouble. They brought corn and stayed to cut wood.")


## Everyone in the house, and how they are. A big family lists the well together.
func people_text() -> String:
	var lines: Array[String] = []
	var fine: Array[String] = []
	for who in journey.names.size():
		if journey.lost.has(who):
			continue
		var called := "%s, %s" % ["You" if who == 0 else journey.names[who], "a baby" if journey.age(who) < 1 else str(journey.age(who))]
		var words := "well"
		if health[who] < 30.0:
			words = "very weak"
		elif health[who] < 60.0:
			words = "thin and tired"
		if ill[who] != "":
			words = "%s, and %s" % [ILL_WORDS[ill[who]].trim_prefix("has "), words] if health[who] < 60.0 else ILL_WORDS[ill[who]].trim_prefix("has ")
		if words == "well" and journey.living() > 5:
			fine.append(called)
		else:
			lines.append("%s:  %s" % [called, words])
	if not fine.is_empty():
		lines.append("Well:  %s" % ";  ".join(fine))
	return "\n".join(lines)


## What needs doing now, in a few words for the corner of the screen.
func todo() -> String:
	for who in journey.names.size():
		if ill[who] != "":
			return "%s sick. See to them at the hearth" % ("You are" if who == 0 else journey.names[who] + " is")
	if ablaze != "":
		return "The barn is on fire! Fill the bucket at the well"
	if not hearth and wood > 0:
		return "The fire is out. Light it"
	if weather() == "blizzard":
		return "A blizzard. Stay close to the fire"
	if light_left() < 0.75:
		return "The light is going. Sleep in the %s" % house_word()
	if not is_built("cabin"):
		var stage := next_stage("cabin")
		if logs < int(stage[2]):
			return "Fell trees for the cabin. You have %d logs of %d" % [logs, stage[2]]
		if stone < int(stage[3]):
			return "Gather rocks for the cabin. You have %d stones of %d" % [stone, stage[3]]
		return "%s" % stage[0]
	if food_weeks() < 3:
		return "Food is low. Hunt, or go to the store"
	if wood < wood_need():
		return "Not enough wood for this week. Split some"
	var plowed := 0
	var at := Almanac.day_of_year(journey.day)
	for i in STRIPS:
		var job := strip_job(i)
		if job == "harvest" and strips[i]["grown"] >= 1.0:
			return "The %s ripe. Bring %s in" % (["pumpkins are", "them"] if crop_in(i) == "pumpkins" else [CROPS[crop_in(i)]["name"] + " is", "it"])
		if job == "hoe" and strips[i]["weeds"] >= 0.45:
			return "The %s hoeing" % ("pumpkins need" if crop_in(i) == "pumpkins" else "corn needs")
		if strips[i]["ground"] == Ground.PLOWED:
			plowed += 1
	if plowed > 0 and not crops_ready().is_empty():
		return "Plant the field"
	if at >= 165 and at <= 255:
		if not has_seed("corn") and not has_seed("pumpkins"):
			return "You have nothing to plant. Buy seed at the store"
		if strips.any(func(s: Dictionary) -> bool: return strip_is_bare(s)):
			return "Plow the field for planting"
	if garden < 0 and at >= 172 and at <= 262 and journey.count("seed_garden") > 0:
		return "Plant the garden"
	if not is_fixed("walls") and quality("shelter") < 2 and (at < 100 or at > 330):
		return "Seal the cabin walls against the wind"
	if at > 210 and not is_built("fence"):
		return "Fence the field against the deer"
	if journey.count("venison") > 1 and warmth() > 8.0:
		return "Smoke or salt the meat before it turns"
	if journey.count("fish") > 9 and (made.has("rack") or made.has("barrel") or is_built("smokehouse")):
		return "Smoke or salt the fish before it turns"
	if journey.count("potatoes") + journey.count("pumpkins") > 2 and at < 60 and not is_built("cellar"):
		return "Dig a root cellar before the hard frosts"
	if at > 243 and not is_built("barn"):
		return "Build a barn before the harvest"
	if (at < 90 or at > 335) and wood < 36:
		return "Stack wood for the winter. You have %d loads" % wood
	if not has_room():
		return "The %s is full. Build on to it" % house_word()
	return "Your time is your own"


func strip_is_bare(strip: Dictionary) -> bool:
	return strip["ground"] == Ground.SOD or strip["ground"] == Ground.STUBBLE


## How the first year went, once it is over: [title, words].
func verdict() -> Array[String]:
	var words := "You have lived here a full year, through every season. This place is yours."
	var title := "A home"
	if not journey.lost.is_empty():
		title = "A home, at a price"
		var gone: Array[String] = []
		for who in journey.lost:
			gone.append(journey.names[who])
		words += " %s did not live to see it." % " and ".join(gone)
	elif hungry_weeks + cold_weeks == 0:
		title = "A safe home"
		words += " Nobody went hungry and nobody went cold."
	if hungry_weeks > 0:
		words += " There were %d hungry weeks." % hungry_weeks if hungry_weeks > 1 else " There was one hungry week."
	if cold_weeks > 0:
		words += " The fire went out in %d of them." % cold_weeks if cold_weeks > 1 else " The fire went out in one of them."
	words += "\n\nThe seasons go on from here, and so can you."
	return [title, words]


func light_text() -> String:
	var left := light_left()
	if left < 0.25:
		return "Night"
	var words := hours_text(left)
	return "%s of light left" % (words[0].to_upper() + words.substr(1))


func stores_text() -> String:
	return "Food %d weeks    Firewood %d    Logs %d    Stone %d" % [food_weeks(), wood, logs, stone]


## Heads the words shown after a stage of building.
func progress_title(what: String) -> String:
	var name: String = {"cabin": "The cabin", "fence": "The fence", "barn": "The barn", "room": "The second room", "farmhouse": "The farmhouse",
		"windbreak": "The windbreak", "smokehouse": "The smokehouse", "cellar": "The root cellar"}[what]
	return name + (" is finished" if is_built(what) else "")


static func cost_text(needs_logs: int, needs_stone: int) -> String:
	var words := "%d log%s" % [needs_logs, "" if needs_logs == 1 else "s"]
	return words if needs_stone == 0 else words + " and %d stones" % needs_stone


static func hours_text(hours: float) -> String:
	var whole := int(hours)
	var half := hours - whole >= 0.25
	if hours - whole >= 0.75:
		whole += 1
		half = false
	if whole == 0:
		return "half an hour"
	if half:
		return "%d and a half hours" % whole
	return "an hour" if whole == 1 else "%d hours" % whole


func to_save() -> Dictionary:
	return {
		"site": site.to_save(), "weeks": weeks, "hour": hour, "wood": wood, "logs": logs, "stone": stone, "made": made.duplicate(),
		"gathered": gathered.duplicate(), "built": built.duplicate(),
		"felled": felled.duplicate(), "strips": strips.duplicate(true),
		"garden": garden, "snow": snow, "health": health.duplicate(), "ill": ill.duplicate(),
		"dosed": dosed.duplicate(), "tended": tended, "fixes": fixes.duplicate(), "game": game, "shots": shots,
		"last_help": last_help, "hungry_weeks": hungry_weeks, "cold_weeks": cold_weeks,
		"seed": seed.duplicate(), "crop_choice": crop_choice, "visits": visits.duplicate(), "called": called,
		"hoping": hoping.duplicate(), "due": due.duplicate(), "unnamed": unnamed.duplicate(), "asking": asking.duplicate(),
		"last_child_asked": last_child_asked, "hearth": hearth, "straw": straw, "ablaze": ablaze, "doused": doused, "struck_on": struck_on,
	}


static func from_save(whose: Journey, kept: Dictionary) -> Homestead:
	kept = kept.duplicate(true)
	var home := Homestead.new(whose, HomeSite.from_save(kept["site"]))
	for key: String in ["weeks", "hour", "wood", "logs", "stone", "built", "garden", "snow", "tended", "fixes", "game", "shots",
			"last_help", "hungry_weeks", "cold_weeks"]:
		home.set(key, kept[key])
	for what: String in BUILDINGS:
		if not home.built.has(what):
			home.built[what] = 0
	home.hearth = kept.get("hearth", true)
	home.straw = kept.get("straw", 0)
	home.ablaze = kept.get("ablaze", "")
	home.doused = kept.get("doused", 0)
	home.struck_on = kept.get("struck_on", -1)
	if kept.has("seed"):
		for key: String in ["seed", "crop_choice", "visits", "called", "due", "asking", "last_child_asked"]:
			home.set(key, kept[key])
		home.hoping.assign(kept["hoping"])
		home.unnamed.assign(kept["unnamed"])
	else:
		# Saved before seed had to be bought, so there is a little to start with.
		home.seed = {"corn": STRIPS}
		whose.stock["seed_garden"] = 1
	home.made.assign(kept["made"])
	home.gathered.assign(kept["gathered"])
	home.felled.assign(kept["felled"])
	home.strips.assign(kept["strips"])
	home.health.assign(kept["health"])
	home.ill.assign(kept["ill"])
	home.dosed.assign(kept["dosed"])
	return home
