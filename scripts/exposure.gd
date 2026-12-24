class_name Exposure
extends RefCounted
## How the weather gets to you. Rain and snow soak in, wind and wet draw the
## heat out, and a fire or a roof gives it back.

const COLD := 0.5
const FREEZING := 0.25
## Seconds out in it until you are soaked through.
const SOAKS := {"rain": 110.0, "downpour": 45.0, "thunder": 60.0, "snow": 260.0, "blizzard": 110.0}


## Lets some seconds go by. [param air] is in degrees Celsius, and
## [param fire] is how much of a fire's warmth reaches you, from 0 to 1.
static func step(journey: Journey, seconds: float, air: float, sky: String, roof: bool, fire: float, busy: bool) -> void:
	if not roof and SOAKS.has(sky):
		journey.wet += seconds / float(SOAKS[sky])
	else:
		journey.wet -= seconds / lerpf(260.0, 45.0, fire)
	journey.wet = clampf(journey.wet, 0.0, 1.0)
	var felt := feels_like(journey, air, sky, roof, fire, busy)
	if felt < 6.0:
		journey.heat -= seconds * (6.0 - felt) / 3000.0
	else:
		journey.heat += seconds * minf(felt - 6.0, 20.0) / 700.0
	journey.heat = clampf(journey.heat, 0.0, 1.0)


static func feels_like(journey: Journey, air: float, sky: String, roof: bool, fire: float, busy: bool) -> float:
	var felt := air + 24.0 * fire + (4.0 if busy else 0.0) - 10.0 * journey.wet
	if roof:
		return maxf(felt + 5.0, 3.0)
	return felt - float({"blizzard": 9.0, "thunder": 4.0, "downpour": 3.0, "snow": 2.0}.get(sky, 0.0))


## A few words for the corner of the screen, or "" when there is nothing to say.
static func words(journey: Journey) -> String:
	var wet := "soaked" if journey.wet > 0.7 else ("wet" if journey.wet > 0.3 else "")
	var cold := "freezing" if journey.heat < FREEZING else ("cold" if journey.heat < COLD else "")
	if wet == "" and cold == "":
		return ""
	return "You are %s" % (" and ".join([wet, cold].filter(func(one: String) -> bool: return one != "")))
