class_name Homestead
extends RefCounted
## Life on your own land. One day of work stands for a week: jobs use up
## daylight, and sleeping lets the rest of the week go by. Every trouble says
## what caused it. Screens and scenes only read this and call its functions.

signal changed

const STRIPS := 6
const FOOD_PER_PERSON := 8.0
## What one person needs from the first frosts until spring, in pounds.
const WINTER_FOOD := 175.0
const WOOD_PER_JOB := 3
const WOOD_ROOM := 60
const SHOTS_PER_BOX := 25
const SHOTS_PER_HUNT := 5
const BUSHELS := [2.4, 3.6, 5.0]
const YEAR_WEEKS := 52
const RIPE_WEEKS := 16.0
## Daylight each job takes, in hours.
const HOURS := {
	"chop": 1.5, "plow": 1.25, "plant": 1.0, "hoe": 0.75, "harvest": 1.25, "garden": 2.0, "dig_garden": 2.0,
	"hunt": 4.0, "fell": 1.0, "haul": 2.0, "rock": 0.5, "dig_stone": 1.5, "hire": 6.0, "walls": 4.0, "well": 4.0, "ditch": 4.0, "tend": 1.5, "trip": 7.0,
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
	"rack": {"name": "Smoking rack", "hours": 2.0, "logs": 2, "stone": 4, "good": "Venison no longer turns in the heat."},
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
var built := {"cabin": 0, "fence": 0, "barn": 0}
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
var shots := 0
var last_help := -99
var hungry_weeks := 0
var cold_weeks := 0
## What happened in the week that just passed, and whether any of it was bad.
var news: Array[String] = []
var alarm := false


func _init(whose: Journey, where: HomeSite) -> void:
	journey = whose
	site = where
	for i in STRIPS:
		strips.append({"ground": Ground.SOD, "grown": 0.0, "weeds": 0.0, "harm": 0.0})
	hour = Almanac.sunrise(journey.day)


## The land's own quality, better for any work you have done on it.
func quality(which: String) -> int:
	var better := 0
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


func weather() -> String:
	return Almanac.weather(journey.land_seed, journey.day)


func warmth() -> float:
	return Almanac.warmth(journey.land_seed, journey.day)


func light_left() -> float:
	return maxf(Almanac.sunset(journey.day) - hour, 0.0)


func powder_shots() -> int:
	return shots + journey.count("powder") * SHOTS_PER_BOX


func food_weeks() -> int:
	return int(journey.food_pounds() / (FOOD_PER_PERSON * journey.living()))


## Loads of wood the fire takes in a week as cold as this one.
func wood_need() -> int:
	var cold := warmth()
	var need := 4 if cold < 3.0 else (3 if cold < 9.0 else (2 if cold < 15.0 else 1))
	return need + 1 if quality("shelter") == 0 and cold < 9.0 else need


## Fewer well hands make every job slower.
func hours_for(job: String, i := 0) -> float:
	var hours: float = float(next_stage(job)[1]) if BUILDINGS.has(job) else HOURS[job]
	if job == "hoe" and made.has("hoe"):
		hours *= 0.55
	if job == "plow":
		if journey.team() == "":
			hours *= 2.4
		if strips[i]["ground"] == Ground.STUBBLE:
			hours *= 0.6
	var idle := 0
	for who in journey.names.size():
		if journey.lost.has(who) or ill[who] != "":
			idle += 1
	return hours * (1.0 + 0.1 * idle)


## What strip [param i] of the field is ready for, or "" for nothing.
func strip_job(i: int) -> String:
	match int(strips[i]["ground"]):
		Ground.SOD, Ground.STUBBLE:
			return "plow"
		Ground.PLOWED:
			return "plant"
	if strips[i]["grown"] >= 1.0 or (Almanac.season(journey.day) == "Fall" and strips[i]["grown"] > 0.3):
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
	match job:
		"plow":
			if frozen:
				return "The ground is frozen hard."
			if weather() == "storm":
				return "The ground is too wet to plow this week."
		"plant":
			if at < 192 or at > 262:
				return "Corn goes in from the middle of April to the middle of June."
		"garden":
			if at < 172 or at > 262:
				return "The garden goes in from late March to the middle of June."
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
		"cabin", "fence", "barn":
			var stage := next_stage(job)
			logs -= int(stage[2])
			stone -= int(stage[3])
			built[job] = int(built[job]) + 1
			words = stage[4]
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
			strips[i]["ground"] = Ground.PLANTED
			words = "Four kernels to a hill, a long step between hills. The corn is in."
		"hoe":
			strips[i]["weeds"] = 0.0
			words = "You chop out the weeds and pull dirt up around the stalks."
		"harvest":
			var got := bushels(i)
			journey.stock["corn"] = journey.count("corn") + got
			strips[i] = {"ground": Ground.STUBBLE, "grown": 0.0, "weeds": 0.0, "harm": 0.0}
			words = "You bring in %d %s of corn." % [got, "bushel" if got == 1 else "bushels"]
			if got <= 2:
				words += " " + _poor_crop_words()
		"garden":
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
		"tend":
			tended = true
			words = "You bring water and broth, and sit with them a while."
	journey.changed.emit()
	changed.emit()
	return words


func bushels(i: int) -> int:
	var strip := strips[i]
	var full: float = BUSHELS[quality("soil")]
	return int(round(full * minf(strip["grown"], 1.0) * (1.0 - float(strip["harm"]))))


func _poor_crop_words() -> String:
	if quality("soil") == 0:
		return "There is too much stone in this ground."
	return "The weeds and the deer took the rest."


func _hunt() -> String:
	if shots < SHOTS_PER_HUNT:
		journey.stock["powder"] = journey.count("powder") - 1
		shots += SHOTS_PER_BOX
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
	var cold := _burn_wood()
	var hunger := _eat()
	_nature(luck)
	_grow()
	_bodies(cold, hunger, luck)
	_neighbors(luck)
	journey.day += 7
	weeks += 1
	hour = Almanac.sunrise(journey.day)
	tended = false
	dosed.fill(false)
	game = minf(game + 0.05, 1.0)
	var sky := weather()
	if sky == "snow":
		snow = minf(snow + 0.6, 1.0)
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
	wood -= burned
	if burned == need or warmth() >= 12.0:
		if not is_built("cabin") and warmth() < 9.0:
			news.append("You all slept in the wagon, and the cold came through the canvas.")
			return 0.5
		return 0.0
	cold_weeks += 1
	alarm = true
	news.append("The wood ran out, and the house was cold.")
	return 1.0 - float(burned) / need


## Returns how hungry everyone was, from 0 to 1.
func _eat() -> float:
	var need := FOOD_PER_PERSON * journey.living()
	if _has_greens():
		need *= 0.7
	var had := minf(need, journey.food_pounds())
	journey.eat(need)
	if made.has("snares") and Almanac._luck(journey.land_seed, journey.day, 4).randf() < 0.6:
		journey.stock["venison"] = journey.count("venison") + 1
	if journey.count("venison") > 0 and warmth() > 14.0 and not made.has("rack"):
		var turned := ceili(journey.count("venison") * 0.5)
		journey.stock["venison"] = journey.count("venison") - turned
		news.append("In this heat, %d lb of venison turned before you could smoke it." % (turned * 25))
	if had >= need - 1.0:
		if food_weeks() < 3:
			news.append("Food is getting low. There is enough for %d more weeks." % food_weeks())
			alarm = true
		return 0.0
	hungry_weeks += 1
	alarm = true
	news.append("There was not enough to eat." if had > 0.0 else "There was nothing to eat.")
	return 1.0 - had / need


func _has_greens() -> bool:
	return garden >= 6


## Floods and bears.
func _nature(luck: RandomNumberGenerator) -> void:
	var at := Almanac.day_of_year(journey.day)
	var flood := luck.randf()
	var bear := luck.randf()
	if at >= SPRING_FLOODS.x and at < SPRING_FLOODS.y and flood < [0.17, 0.05, 0.0][quality("dry")]:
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
			", and washed out the corn" if washed > 0 else ""))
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
				shots += SHOTS_PER_BOX
			news.append("A bear came for the stores. One shot over its head sent it off.")
		else:
			var lost := journey.spoil(40.0 if is_built("barn") else 90.0)
			news.append("A bear broke in for the stores and ate %d lb. With no powder, you could only shout at it." % lost)


	if mice and not is_built("barn") and journey.count("corn") > 3 and luck.randf() < 0.25:
		journey.stock["corn"] = journey.count("corn") - 1
		news.append("Mice and damp got into a bushel of the corn. It would keep in a barn.")


func _grow() -> void:
	var warm := warmth()
	var at := Almanac.day_of_year(journey.day)
	var eaten := false
	for i in STRIPS:
		var strip := strips[i]
		if strip["ground"] != Ground.PLANTED:
			continue
		if at > 22 and at < 190:
			strip["harm"] = minf(float(strip["harm"]) + 0.12, 1.0)
			if strip["harm"] >= 1.0:
				strip["ground"] = Ground.STUBBLE
			continue
		strip["grown"] = minf(float(strip["grown"]) + (1.0 if warm > 11.0 else 0.6) / RIPE_WEEKS, 1.0)
		if strip["grown"] > 0.25 and not is_built("fence"):
			strip["harm"] = minf(float(strip["harm"]) + 0.035, 0.75)
			eaten = true
		if strip["grown"] < 0.8:
			if strip["weeds"] >= 0.45:
				strip["harm"] = minf(float(strip["harm"]) + 0.07, 0.75)
			strip["weeds"] = minf(float(strip["weeds"]) + 0.16, 1.0)
	if eaten and weeks % 3 == 0:
		news.append("Deer have been in the corn. A fence would keep them out.")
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
		health[who] += -12.0 * chill - 15.0 * hunger + (well if chill == 0.0 and hunger == 0.0 else 0.0)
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
		journey.lost.append(one)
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


## Everyone in the house, and how they are.
func people_text() -> String:
	var lines: Array[String] = []
	for who in journey.names.size():
		if journey.lost.has(who):
			continue
		var words := "well"
		if health[who] < 30.0:
			words = "very weak"
		elif health[who] < 60.0:
			words = "thin and tired"
		if ill[who] != "":
			words = "%s, and %s" % [ILL_WORDS[ill[who]].trim_prefix("has "), words] if health[who] < 60.0 else ILL_WORDS[ill[who]].trim_prefix("has ")
		lines.append("%s:  %s" % ["You" if who == 0 else journey.names[who], words])
	return "\n".join(lines)


## What needs doing now, in a few words for the corner of the screen.
func todo() -> String:
	for who in journey.names.size():
		if ill[who] != "":
			return "%s sick. See to them at the hearth" % ("You are" if who == 0 else journey.names[who] + " is")
	if light_left() < 0.75:
		return "The light is going. Sleep in the %s" % ("cabin" if is_built("cabin") else "wagon")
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
			return "The corn is ripe. Bring it in"
		if job == "hoe" and strips[i]["weeds"] >= 0.45:
			return "The corn needs hoeing"
		if strips[i]["ground"] == Ground.PLOWED:
			plowed += 1
	if at >= 192 and at <= 262 and plowed > 0:
		return "Plant the corn"
	if at >= 165 and at <= 255 and strips.any(func(s: Dictionary) -> bool: return strip_is_bare(s)):
		return "Plow the field for corn"
	if garden < 0 and at >= 172 and at <= 262:
		return "Plant the garden"
	if not is_fixed("walls") and site.quality["shelter"] < 2 and (at < 100 or at > 330):
		return "Seal the cabin walls against the wind"
	if at > 210 and not is_built("fence"):
		return "Fence the field against the deer"
	if at > 243 and not is_built("barn"):
		return "Build a barn before the harvest"
	if (at < 90 or at > 335) and wood < 36:
		return "Stack wood for the winter. You have %d loads" % wood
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
	var name: String = {"cabin": "The cabin", "fence": "The fence", "barn": "The barn"}[what]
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
	}


static func from_save(whose: Journey, kept: Dictionary) -> Homestead:
	kept = kept.duplicate(true)
	var home := Homestead.new(whose, HomeSite.from_save(kept["site"]))
	for key: String in ["weeks", "hour", "wood", "logs", "stone", "built", "garden", "snow", "tended", "fixes", "game", "shots",
			"last_help", "hungry_weeks", "cold_weeks"]:
		home.set(key, kept[key])
	home.made.assign(kept["made"])
	home.gathered.assign(kept["gathered"])
	home.felled.assign(kept["felled"])
	home.strips.assign(kept["strips"])
	home.health.assign(kept["health"])
	home.ill.assign(kept["ill"])
	home.dosed.assign(kept["dosed"])
	return home
