class_name Folk
extends RefCounted
## What passes between you and the people you meet: who knows you, what they have
## told you, how well they think of you, and the news they pass on. It is all
## kept in [member Journey.ties].

const FRIEND := 2


static func _part(journey: Journey, what: String) -> Dictionary:
	if not journey.ties.has(what):
		journey.ties[what] = {}
	return journey.ties[what]


static func has_met(journey: Journey, who: String) -> bool:
	return journey.ties.get("met", {}).has(who)


static func meet(journey: Journey, who: String) -> void:
	if not has_met(journey, who):
		_part(journey, "met")[who] = journey.day


## How well someone thinks of you. Kindness and finished work add to it.
static func regard(journey: Journey, who: String) -> int:
	return int(journey.ties.get("regard", {}).get(who, 0))


static func please(journey: Journey, who: String, much := 1) -> void:
	_part(journey, "regard")[who] = regard(journey, who) + much


static func has_heard(journey: Journey, what: String) -> bool:
	return journey.ties.get("heard", {}).has(what)


static func hear(journey: Journey, what: String) -> void:
	_part(journey, "heard")[what] = true


static func flag(journey: Journey, what: String) -> bool:
	return journey.ties.get("flags", {}).has(what)


static func set_flag(journey: Journey, what: String, yes := true) -> void:
	if yes:
		_part(journey, "flags")[what] = journey.day
	else:
		_part(journey, "flags").erase(what)


## Mr. or Mrs. and your family name.
static func you(journey: Journey) -> String:
	return "%s %s" % ["Mrs." if journey.plays_woman else "Mr.", journey.surname]


static func fill(journey: Journey, words: String) -> String:
	return words.replace("{you}", you(journey)).replace("{family}", journey.surname).replace("{river}", river_words(journey))


static func river_words(journey: Journey) -> String:
	return [
		"\"Three days back. She was low and clear, and I walked the hogs over at the ford and kept my toll money.\n\nIf your wagon is not overloaded you could do the same.\"",
		"\"Three days back. Knee deep at the ford, and pulling some. A light wagon would do it. A heavy one would sit down in the middle and stay.\"",
		"\"Three days back, and I paid for the bridge, and I was glad to. She was brown and right up in the willows. Nobody was fording.\n\nShe drops if you give her a day or two.\"",
	][journey.river_stage]


## A few words as you come near.
static func greeting(journey: Journey, who: String, hour: float, sky: String) -> String:
	var luck := absi(hash([who, journey.day, int(hour * 2.0)]))
	var part := "Morning" if hour < 12.0 else ("Afternoon" if hour < 17.0 else "Evening")
	if not has_met(journey, who):
		return ["%s." % part, "How do.", "%s, stranger." % part, "You're new."][luck % 4]
	var name_now := you(journey)
	var working := Errands.nudge(journey, who)
	if working != "" and luck % 3 > 0:
		return working
	if Almanac.is_wet(sky) and luck % 2 == 0:
		return ["Wet enough for you, %s?" % name_now, "Get in out of that, %s!" % name_now][luck / 2 % 2]
	if sky in ["snow", "blizzard"] and luck % 2 == 0:
		return "Cold, %s!" % name_now
	if regard(journey, who) >= FRIEND:
		return ["There's my friend!", "%s! Good to see you." % name_now, "%s, %s!" % [part, name_now]][luck % 3]
	return ["%s, %s." % [part, name_now], "%s." % name_now, "%s to you." % part][luck % 3]


## What someone says when you start talking.
static func opening(journey: Journey, who: String) -> String:
	var about: Dictionary = Townsfolk.FOLK[who]
	if not has_met(journey, who):
		return fill(journey, about["first"])
	if who == "fry" and flag(journey, "pell_told") and not flag(journey, "fry_thanked"):
		set_flag(journey, "fry_thanked")
		please(journey, "fry")
		return "\"Somebody sent Dr. Pell to my door about my chest. I will find out who.\"\n\nShe pats your arm. \"He gave me a bottle, and I slept. Do not let on to Lavinia that I said so.\""
	if who == "willie" and has_heard(journey, "willie:hook"):
		return "\"I made another hook. Pa put it up next to the first one. He didn't say anything, but he put it up.\""
	var hellos: Array = about["hello"]
	return fill(journey, hellos[absi(hash([who, journey.day, int(journey.ties.get("talks", 0))])) % hellos.size()])


## What you can ask someone about, what is new first: [key, question, answer].
static func topics(journey: Journey, who: String) -> Array:
	var fresh := []
	var old := []
	for topic: Array in Townsfolk.FOLK[who]["topics"]:
		if topic.size() > 3:
			var needs: String = topic[3] if String(topic[3]).contains(":") else who + ":" + topic[3]
			if not has_heard(journey, needs):
				continue
		(old if has_heard(journey, who + ":" + topic[0]) else fresh).append(topic)
	return (fresh + old).slice(0, 3)


## Something worth passing on. What it says about the world is true.
static func news(journey: Journey, who: String, hour: float) -> String:
	var lines: Array[String] = []
	var tomorrow := _weather_ahead(journey)
	if tomorrow != "":
		lines.append(tomorrow)
	if journey.place == "salem":
		lines.append("\"A man came over from Christiansburg. He says the New River is %s.\"" % ["low, and you can ford it", "middling. Knee deep, and pulling", "up in the willows, and nobody is fording"][journey.river_stage])
		if journey.team() == "":
			lines.append("\"I hear you have a wagon and nothing to pull it. Go and see Tuck, before he sells the good ones.\"")
		elif journey.load_pounds() > journey.can_haul():
			lines.append("\"They are laying bets on whether your wagon gets past the livery, loaded like that. I would lighten it.\"")
		elif journey.food_days() < 20:
			lines.append("\"Harlan says you have hardly bought flour. The road is hungry work. Think again.\"")
		if journey.count("wheel") == 0:
			lines.append("\"A family came back down off Alleghany on Monday with three wheels. Three. I would carry a spare.\"")
		if not Errands.has_done(journey, "stray") and who != "tuck":
			lines.append("\"One of Tuck's oxen has got out again. He is offering money to anyone who will walk that far for it.\"")
		if who not in ["vance", "marsh"] and not flag(journey, "paper"):
			lines.append("\"Mr. Vance is selling land again. Somebody ought to ask him to point to it.\"")
		if has_met(journey, "dinah") and who != "dinah":
			lines.append("\"The bread at the tavern is the best between here and Lynchburg. That is Dinah's doing, and Mrs. Crane knows it.\"")
	else:
		lines.append("\"They are paying well for venison up here. Nobody has time to hunt.\"")
		lines.append("\"The furnace has been in blast since March. When she goes out for the winter you will not know what is wrong. It is the quiet.\"")
		if who != "williamson":
			lines.append("\"Williamson might sell the flat, to the right people. He has turned down two already. One of them spat.\"")
	if Errands.has_done(journey, "stray") and who != "tuck":
		lines.append("\"I heard you walked Tuck's ox home. He has told everybody. He never tells anybody anything.\"")
	if Errands.has_done(journey, "word") and who not in ["dinah", "ned"]:
		lines.append("\"Somebody has been carrying letters for the tavern cook.\" A look. \"I think well of whoever it is. That is all I will say.\"")
	if flag(journey, "vance_paid"):
		lines.append("\"Cornelius Vance gave a person their money back. In the street. I never thought I would live to see it.\"")
	var count := int(journey.ties.get("talks", 0))
	journey.ties["talks"] = count + 1
	return lines[absi(hash([who, journey.day]) + count) % lines.size()]


static func _weather_ahead(journey: Journey) -> String:
	if journey.home != null:
		return ""
	var next := Almanac.weather(journey.land_seed + (journey.day + 1) * 977, journey.day + 1)
	return {
		"rain": "\"My knee says rain tomorrow, and my knee is never wrong.\"",
		"downpour": "\"There is a big rain coming. Look at the leaves, all showing their backs. I would not start out tomorrow.\"",
		"snow": "\"Smell that? Snow by tomorrow.\"",
		"blizzard": "\"Bad snow coming. The birds have all gone down into the hedges. Stay under a roof tomorrow.\"",
		"clear": "\"It should be fair tomorrow. Red sky last night.\"",
	}.get(next, "")


## Friends in Salem see you off, once. Returns what they say and give, or "".
static func send_off(journey: Journey) -> String:
	if flag(journey, "sent_off"):
		return ""
	var lines: Array[String] = []
	if regard(journey, "crane") + regard(journey, "dinah") > 0:
		journey.add_loose_food(12.0)
		lines.append("Dinah comes out with a cloth full of bread, still warm. \"That is twelve pounds of not having to cook.\"")
	if regard(journey, "harlan") > 0:
		journey.stock["salt"] = journey.count("salt") + 1
		lines.append("Mr. Harlan puts a sack of salt over the tailgate. \"Everybody forgets it.\"")
	if regard(journey, "pell") > 0:
		journey.stock["laudanum"] = journey.count("laudanum") + 1
		lines.append("Dr. Pell hands up a small brown bottle. \"I hope you bring it back full.\"")
	if regard(journey, "tuck") > 0:
		lines.append("Patsy runs beside the wheel as far as the signpost, with Button ahead of her, and stands there waving until you cannot see her.")
	if lines.is_empty():
		return ""
	set_flag(journey, "sent_off")
	return "\n\n".join(lines)
