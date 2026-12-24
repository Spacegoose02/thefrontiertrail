class_name HomeSite
extends RefCounted
## A piece of land you could settle on. Every quality runs from 0 (bad) to 2
## (good). The player never sees the numbers, only what there is to find.

const QUALITIES := ["water", "soil", "dry", "shelter", "neighbors", "quiet"]

## What each quality looks like when you go and check, from bad to good.
const SIGNS := {
	"water": [
		"The water stands still and smells of leaves.",
		"The water is clear enough, though cattle have been in it.",
		"Cold water comes straight out of the rock.",
	],
	"soil": [
		"The spade strikes stone a few inches down.",
		"Red clay under a thin dark layer. It would take work.",
		"Black soil, as deep as the spade will go.",
	],
	"dry": [
		"Dead grass and sticks hang in the branches, as high as your chest. Water put them there.",
		"There is an old line of driftwood at the low end.",
		"No flood has ever reached this ground.",
	],
	"shelter": [
		"The trees all lean one way. The wind never lets up here.",
		"A few old oaks break the wind.",
		"The hill stands between you and the north wind.",
	],
	"neighbors": [
		"You see no smoke in any direction.",
		"There is one thread of smoke, a long way off.",
		"There is a house close by, and someone waves.",
	],
	"quiet": [
		"Claw marks run down a beech, higher than you can reach. They are fresh.",
		"There are old bear droppings, full of seeds.",
		"There are deer tracks and squirrels, and nothing to worry you.",
	],
}

const CLIFTON_LOT := "A lot at Clifton Forge"

var title := ""
var price := 0
var quality := {}
## The qualities the player has gone and looked at.
var known: Array[String] = []


## The three sites in the valley. The same land always has the same three.
static func in_valley(land_seed: int) -> Array[HomeSite]:
	var luck := RandomNumberGenerator.new()
	luck.seed = land_seed * 17 + 3
	var bottom := _make("The creek bottom", luck.randi_range(45, 65) * 100, {
		"water": luck.randi_range(0, 1), "soil": 2, "dry": luck.randi_range(0, 2),
		"shelter": luck.randi_range(1, 2), "neighbors": luck.randi_range(0, 1),
		"quiet": luck.randi_range(0, 2),
	})
	var bench := _make("The spring bench", luck.randi_range(15, 30) * 100, {
		"water": 2, "soil": luck.randi_range(0, 1), "dry": 2,
		"shelter": luck.randi_range(0, 2), "neighbors": luck.randi_range(0, 1),
		"quiet": luck.randi_range(0, 1),
	})
	var roadside := _make("The land by the road", luck.randi_range(35, 55) * 100, {
		"water": luck.randi_range(0, 1), "soil": luck.randi_range(0, 2),
		"dry": luck.randi_range(1, 2), "shelter": luck.randi_range(0, 1), "neighbors": 2,
		"quiet": 2,
	})
	return [bottom, bench, roadside]


static func in_clifton_forge() -> HomeSite:
	var site := _make(CLIFTON_LOT, 5500, {
		"water": 1, "soil": 1, "dry": 1, "shelter": 2, "neighbors": 2, "quiet": 2,
	})
	site.known.assign(QUALITIES)
	return site


## The name of the place this land is in.
func where() -> String:
	return "clifton_forge" if title == CLIFTON_LOT else "valley"


static func _make(words: String, cents: int, qualities: Dictionary) -> HomeSite:
	var site := HomeSite.new()
	site.title = words
	site.price = cents
	site.quality = qualities
	return site


## Looks into some qualities and returns what there is to see.
func look(at: Array) -> String:
	var lines: Array[String] = []
	for which: String in at:
		if not known.has(which):
			known.append(which)
		lines.append(sign_of(which))
	return "\n\n".join(lines)


func sign_of(which: String) -> String:
	return SIGNS[which][quality[which]]


## Everything found out so far.
func notes() -> String:
	if known.is_empty():
		return "You have not looked it over yet."
	var lines: Array[String] = []
	for which: String in QUALITIES:
		if known.has(which):
			lines.append("•  " + sign_of(which))
	if known.size() < QUALITIES.size():
		lines.append("•  There is more to look at here.")
	return "\n".join(lines)


func to_save() -> Dictionary:
	return {"title": title, "price": price, "quality": quality.duplicate(), "known": known.duplicate()}


static func from_save(kept: Dictionary) -> HomeSite:
	var site := _make(kept["title"], kept["price"], kept["quality"])
	site.known.assign(kept["known"])
	return site
