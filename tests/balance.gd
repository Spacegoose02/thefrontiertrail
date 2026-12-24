class_name Balance
extends RefCounted
## Lives a year on every site of many lands, the way a sensible player would,
## and counts how it went. Used by the smoke test.

const LANDS := 100


## Returns lists with one number for each kind of site: how often it was the
## best one, how often nobody died or went hungry, and how many people died.
static func live_everywhere(careful: bool) -> Dictionary:
	var best := [0, 0, 0]
	var safe := [0, 0, 0]
	var deaths := [0, 0, 0]
	var corn := [0, 0, 0]
	var hungry := [0, 0, 0]
	for land_seed in LANDS:
		var scores: Array[float] = []
		var sites := HomeSite.in_valley(land_seed)
		for i in 3:
			var journey := Journey.new(land_seed)
			journey.buy("oxen", "livery")
			var list := ["flour", "flour", "flour", "flour", "blankets", "blankets", "powder", "powder", "seed_corn", "seed_corn", "seed_garden"]
			for id: String in list if careful else ["flour", "seed_corn", "seed_corn"]:
				journey.buy(id, "store")
			if careful:
				journey.buy("laudanum", "doctor")
				journey.buy("quinine", "doctor")
			else:
				journey.money = 500
			journey.pay(sites[i].price)
			journey.day = 12
			journey.home = sites[i]
			var home := Homestead.new(journey, sites[i])
			for week in Homestead.YEAR_WEEKS:
				live_a_day(home, careful)
			var fed := home.hungry_weeks == 0 and journey.lost.is_empty()
			safe[i] += int(fed)
			deaths[i] += journey.lost.size()
			hungry[i] += home.hungry_weeks
			corn[i] += journey.count("corn")
			scores.append(home.health.reduce(func(a: float, b: float) -> float: return a + b)
				- journey.lost.size() * 200.0 - home.hungry_weeks * 10.0 + minf(journey.count("corn"), 30.0) + journey.money * 0.004)
		for i in 3:
			best[i] += int(scores[i] == scores.max())
	return {"best": best, "safe": safe, "deaths": deaths, "corn": corn, "hungry": hungry}


## Does the day's jobs in a sensible order until the light goes, then sleeps.
static func live_a_day(home: Homestead, careful := true) -> void:
	var journey := home.journey
	_try(home, "light")
	for who in 4:
		if home.ill[who] != "" and careful:
			home.dose(who)
	if home.ill.any(func(what: String) -> bool: return what != ""):
		_try(home, "tend")
	while home.wood < home.wood_need() and _try(home, "chop"):
		pass
	if home.food_weeks() < 5:
		if not _try(home, "hunt") and journey.money > 300 and _try(home, "trip"):
			while home.food_weeks() < 12 and journey.buy("corn", "farm") == "":
				pass
	if home.food_weeks() < 4 and home.quality("neighbors") > 0:
		_try(home, "hire")
	while not home.is_built("cabin") and _build(home, "cabin"):
		pass
	for i in Homestead.STRIPS:
		var job := home.strip_job(i)
		if job != "" and (careful or job != "hoe"):
			_try(home, job, i)
	if home.garden_job() != "" and careful:
		_try(home, home.garden_job())
	if careful:
		_try(home, "walls")
		if home.weeks > 20 and not home.made.has("scarecrow") and _logs(home, 1) and home.why_not_make("scarecrow") == "":
			home.make("scarecrow")
		if journey.count("venison") > 1 and home.warmth() > 6.0:
			if not home.made.has("rack") and _logs(home, 2) and home.stone >= 4 and home.why_not_make("rack") == "":
				home.make("rack")
			_try(home, "smoke")
		if home.site.quality["dry"] < 2 and home.weeks > 14:
			_try(home, "ditch")
		if home.site.quality["water"] < 2 and home.weeks > 20:
			_try(home, "well" if home.stone >= 5 else "dig_stone")
		if home.weeks > 24:
			while not home.is_built("fence") and _build(home, "fence"):
				pass
			while home.is_built("fence") and not home.is_built("barn") and _build(home, "barn"):
				pass
	while home.wood < (40 if careful else 6) and _try(home, "chop"):
		pass
	home.sleep()


static func _logs(home: Homestead, needed: int) -> bool:
	return home.logs >= needed or _try(home, "haul")


static func _build(home: Homestead, what: String) -> bool:
	while home.logs < int(home.next_stage(what)[2]):
		if not _try(home, "haul"):
			return false
	while home.stone < int(home.next_stage(what)[3]):
		if not _try(home, "dig_stone"):
			return false
	return _try(home, what)


static func _try(home: Homestead, job: String, i := 0) -> bool:
	# Nobody uses every hour the way this does, so it knocks off early.
	if home.why_not(job, i) != "" or home.light_left() < Almanac.light_hours(home.journey.day) * 0.35:
		return false
	home.work(job, i)
	return true
