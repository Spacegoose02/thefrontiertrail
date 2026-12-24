class_name Almanac
extends RefCounted
## The turning year: day length, warmth, weather and how the land looks. All of
## it follows from the date and the land's seed, so everyone sharing a journey
## sees the same sky. Day 0 is October 1.

const YEAR := 365
const WINTER := 61
const SPRING := 151
const SUMMER := 243
const LATE_FALL := 335

## How the land looks on some days of the year, with every day between blended:
## day, leaves on the trees, how far they have turned, spring freshness, green
## in the grass, and how dead the grass is.
const LOOKS := [
	[0, 1.0, 1.0, 0.0, 0.0, 0.0],
	[28, 0.8, 1.0, 0.0, 0.0, 0.2],
	[46, 0.25, 1.0, 0.0, 0.0, 0.7],
	[62, 0.0, 1.0, 0.0, 0.0, 1.0],
	[100, 0.0, 0.0, 1.0, 0.0, 1.0],
	[172, 0.0, 0.0, 1.0, 0.15, 0.8],
	[196, 0.4, 0.0, 1.0, 0.7, 0.1],
	[216, 0.95, 0.0, 0.8, 1.0, 0.0],
	[246, 1.0, 0.0, 0.15, 1.0, 0.0],
	[318, 1.0, 0.0, 0.0, 0.75, 0.0],
	[347, 1.0, 0.3, 0.0, 0.35, 0.0],
	[365, 1.0, 1.0, 0.0, 0.0, 0.0],
]
const WEATHER_WORDS := {
	"clear": "Clear", "cloudy": "Cloudy", "fog": "Fog", "rain": "Rain", "snow": "Snow",
	"thunder": "Thunderstorm", "downpour": "Heavy rain", "blizzard": "Blizzard",
}


static func day_of_year(day: int) -> int:
	return posmod(day, YEAR)


static func season(day: int) -> String:
	var at := day_of_year(day)
	if at < WINTER or at >= LATE_FALL:
		return "Fall"
	if at < SPRING:
		return "Winter"
	return "Spring" if at < SUMMER else "Summer"


## Hours between sunrise and sunset in the Virginia mountains.
static func light_hours(day: int) -> float:
	return 12.15 + 2.55 * cos(TAU * (day_of_year(day) - 263) / YEAR)


static func sunrise(day: int) -> float:
	return 12.0 - light_hours(day) * 0.5


static func sunset(day: int) -> float:
	return 12.0 + light_hours(day) * 0.5


## How high the sun stands at noon, in degrees, about 37 degrees north.
static func noon_height(day: int) -> float:
	return 53.0 + 23.4 * cos(TAU * (day_of_year(day) - 263) / YEAR)


## The usual warmth of a week, in degrees Celsius, with some luck in it.
static func warmth(land_seed: int, day: int) -> float:
	var usual := 11.0 - 12.0 * cos(TAU * (day_of_year(day) - 108) / YEAR)
	return usual + _luck(land_seed, day, 1).randf_range(-4.5, 4.5)


## What a week's weather is like as a whole. [method sky] says what it does
## through the day you play.
static func weather(land_seed: int, day: int) -> String:
	var luck := _luck(land_seed, day, 2)
	var roll := luck.randf()
	var worse := luck.randf()
	var at := day_of_year(day)
	var warm := warmth(land_seed, day)
	if warm < 3.0:
		if roll < 0.5:
			return "blizzard" if worse < 0.35 and warm < 1.5 else "snow"
		return "cloudy" if roll < 0.7 else "clear"
	if roll < (0.18 if at >= SUMMER else 0.12) and at >= SPRING and at < LATE_FALL:
		return "thunder"
	if roll < (0.42 if at >= SPRING and at < SUMMER else 0.30):
		return "downpour" if worse < 0.35 else "rain"
	if roll < 0.55:
		return "cloudy"
	return "fog" if roll > 0.92 and at < WINTER else "clear"


## The sky at one hour. Storms build, break and pass.
static func sky(land_seed: int, day: int, hour: float) -> String:
	var week := weather(land_seed, day)
	var luck := _luck(land_seed, day, 8)
	match week:
		"thunder":
			var start := 12.0 + 3.0 * luck.randf()
			var end := start + 1.8 + 1.5 * luck.randf()
			if hour < start - 1.5:
				return "clear"
			if hour < start:
				return "cloudy"
			return "thunder" if hour < end else ("rain" if hour < end + 1.0 else "cloudy")
		"downpour":
			var start := 8.0 + 4.0 * luck.randf()
			return "downpour" if hour >= start and hour < start + 4.0 + 3.0 * luck.randf() else "rain"
		"blizzard":
			var start := 9.0 + 3.0 * luck.randf()
			return "blizzard" if hour >= start else "snow"
	return week


## The air in degrees Celsius at one hour of the day.
static func air(land_seed: int, day: int, hour: float) -> float:
	var warm := warmth(land_seed, day) + 4.0 * sin((hour - 9.0) / 24.0 * TAU)
	return warm + float({"thunder": -4.0, "downpour": -3.0, "rain": -1.5, "blizzard": -7.0}.get(sky(land_seed, day, hour), 0.0))


static func is_wet(now: String) -> bool:
	return now in ["rain", "downpour", "thunder"]


## Leaves, autumn, fresh, green and dead, each from 0 to 1.
static func look(day: int) -> Dictionary:
	var at := day_of_year(day)
	var i := 1
	while int(LOOKS[i][0]) < at:
		i += 1
	var from: Array = LOOKS[i - 1]
	var to: Array = LOOKS[i]
	var part := inverse_lerp(from[0], to[0], at)
	return {
		"leaves": lerpf(from[1], to[1], part), "autumn": lerpf(from[2], to[2], part),
		"fresh": lerpf(from[3], to[3], part), "green": lerpf(from[4], to[4], part),
		"dead": lerpf(from[5], to[5], part),
	}


## One draw of luck for each week and purpose. It never depends on what was
## asked before, so a saved game carries on exactly as it would have.
static func _luck(land_seed: int, day: int, purpose: int) -> RandomNumberGenerator:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([land_seed, floori(day / 7.0), purpose])
	return luck
