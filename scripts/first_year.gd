class_name FirstYear
extends RefCounted
## Plays out the first year on a piece of land, from what the land is like and
## what the wagon still holds. Every hardship says what caused it.

const WINTER_FOOD := 175.0
const FOOD_PER_BOX := 120.0
const WINTER_PRICE := 4

## One paragraph for each season.
var seasons: Array[String] = []
var verdict := ""
var words := ""
## How hard the year was. 0 is easy, and 4 or more means you cannot stay.
var hardship := 0
## Who died, as a place in the party. -1 for nobody.
var died := -1


func _init(journey: Journey, site: HomeSite, luck_seed: int) -> void:
	var luck := RandomNumberGenerator.new()
	luck.seed = luck_seed
	_winter(journey, site)
	var flooded := _spring(site, luck)
	_summer(journey, site, luck)
	_fall(journey, site, flooded)
	_help(site)
	if hardship >= 4 and luck.randf() < 0.45:
		died = _pick(journey, luck)
	_judge(journey)


func _winter(journey: Journey, site: HomeSite) -> void:
	var line := "You raise a cabin before the hard frost."
	var need := WINTER_FOOD * journey.living()
	var food := journey.food_pounds()
	if site.quality["quiet"] == 0:
		if journey.count("powder") > 0:
			line += " A bear comes for the stores in December, and a shot sends it off."
		else:
			line += " A bear breaks in for the stores in December. With no powder, you can only shout at it."
			food = maxf(food - 200.0, 0.0)
	if food < need and journey.count("powder") > 0:
		var hunted := minf(journey.count("powder") * FOOD_PER_BOX, need - food)
		food += hunted
		line += " Hunting brings in %d lb of meat." % int(hunted)
	if food < need:
		var bought := minf(need - food, float(journey.money) / WINTER_PRICE)
		if bought >= 1.0:
			food += bought
			journey.pay(int(bought) * WINTER_PRICE)
			line += " You buy %d lb of corn at winter prices." % int(bought)
	if food < need * 0.6:
		hardship += 3
		line += " It is not nearly enough. By February everyone is starving."
	elif food < need - 1.0:
		hardship += 1
		line += " Food runs short, and you all go to bed hungry."
	else:
		line += " There is enough to eat."
	if site.quality["shelter"] == 0:
		if journey.count("blankets") >= 2:
			line += " The wind finds every crack, but there are blankets for it."
		else:
			hardship += 1
			line += " The wind finds every crack, and there are too few blankets."
	seasons.append("Winter.  " + line)


func _spring(site: HomeSite, luck: RandomNumberGenerator) -> bool:
	var dry: int = site.quality["dry"]
	if dry == 0 or (dry == 1 and luck.randf() < 0.25):
		hardship += 2
		seasons.append("Spring.  The creek comes up in the night and through the door. It takes the seed corn with it.")
		return true
	seasons.append("Spring.  The rains come and go. The ground drains, and you get the corn in.")
	return false


func _summer(journey: Journey, site: HomeSite, luck: RandomNumberGenerator) -> void:
	var water: int = site.quality["water"]
	if water == 0 or (water == 1 and luck.randf() < 0.3):
		var line := "The water turns bad in the heat, and the flux goes through the house."
		if journey.count("laudanum") > 0:
			hardship += 1
			line += " The laudanum eases it, and slowly it passes."
		else:
			hardship += 2
			line += " You have no medicine for it."
		seasons.append("Summer.  " + line)
	else:
		seasons.append("Summer.  The water stays sweet, and nobody falls sick.")


func _fall(journey: Journey, site: HomeSite, flooded: bool) -> void:
	var soil: int = site.quality["soil"]
	if flooded:
		soil -= 1
	if journey.team() == "":
		soil -= 1
	var line: String
	if soil >= 2:
		line = "The corn stands higher than your head. There will be some to sell."
		hardship = maxi(hardship - 1, 0)
	elif soil == 1:
		line = "The harvest is fair. It will see you through."
	else:
		hardship += 2
		line = "The harvest is thin, and it will not last until spring."
		if journey.team() == "":
			line += " Without a team, you broke the ground by hand."
		elif not flooded:
			line += " Too much of the field is stone."
		else:
			line += " It went in late, after the flood."
	seasons.append("Fall.  " + line)


func _help(site: HomeSite) -> void:
	if hardship == 0:
		return
	if site.quality["neighbors"] == 2:
		hardship -= 1
		seasons.append("When things were at their worst, your neighbors came with food and stayed to work.")
	elif site.quality["neighbors"] == 0 and hardship >= 3:
		hardship += 1
		seasons.append("There was nobody near enough to ask for help.")


## Children and the spouse only, so that the player carries on.
func _pick(journey: Journey, luck: RandomNumberGenerator) -> int:
	var left: Array[int] = []
	for who in range(1, journey.names.size()):
		if not journey.lost.has(who):
			left.append(who)
	return left[luck.randi() % left.size()] if not left.is_empty() else -1


func _judge(journey: Journey) -> void:
	if hardship <= 1:
		verdict = "A safe home"
		words = "You have been here a full year. This place is yours, and it is safe."
	elif hardship <= 3:
		verdict = "A hard home, but yours"
		words = "You have lasted a full year. It was not easy, and you know now what this place is."
	else:
		verdict = "Not the safe place you hoped for"
		words = "You lasted the year, but another one like it would finish you. It is time to look for somewhere better."
	if died >= 0:
		words = "%s did not live to see the fall. " % journey.names[died] + words
