class_name Kinfolk
extends RefCounted
## What your own family says when you stop to talk at home. It depends on who
## they are, how they are, the season, and what has been happening.


static func words(journey: Journey, home: Homestead, who: int) -> String:
	var years := journey.age(who)
	var lines: Array[String] = []
	# What matters most is said first.
	if home.health[who] < 45.0:
		return "\"I'm all right. I'm only tired. Don't look at me like that.\""
	if home.food_weeks() < 2:
		return "\"I counted what's in the barrel.\" A pause. \"I counted it twice.\"" if years >= 12 else "\"Is there any more?\" And then, quickly, \"I'm not very hungry.\""
	if not journey.lost.is_empty() and home.weeks % 5 == 0:
		return "\"I went up to the rise this morning. I put some %s there. I didn't stay long.\"" % ("cedar" if Almanac.season(journey.day) == "Winter" else "flowers")
	for ill in journey.names.size():
		if home.ill[ill] != "" and ill != who:
			return "\"%s looks a little better, don't you think? I think so.\"" % ("You" if ill == 0 else journey.names[ill])
	if not home.hearth and home.warmth() < 10.0:
		return "\"The fire's out,\" says %s, not very loudly, with both hands up their sleeves." % journey.names[who]
	var season := Almanac.season(journey.day)
	if years < 6:
		lines = ["\"I have a stick,\" you are told. It is a good stick.", "\"Up,\" says %s." % journey.names[who], "\"There's a bug, and it's mine.\""]
	elif years < 13:
		lines = [
			"\"If you put your ear on the ground you can hear the creek. I did it for an hour.\"",
			"\"I'm going to build a house too, when I'm big. Over there. So I can wave.\"",
			{"Winter": "\"I saw tracks all round the house. Something came right up to the window.\"", "Spring": "\"I found a nest with four eggs in it. I'm not telling where.\"", "Summer": "\"Can I sleep outside? Please? I'd come in if there was a bear.\"", "Fall": "\"I can carry more wood than that. Watch.\""}[season],
		]
	elif years < 18:
		lines = [
			"\"Do you ever think about Salem?\" says %s. \"I do. And then I look up, and I've stopped.\"" % journey.names[who],
			"\"I'm not a child, you know. You could let me do the plowing.\"" if not journey.is_woman(who) else "\"I could shoot as well as anybody, if anybody ever let me try.\"",
			{"Winter": "\"It's so quiet with the snow. I keep thinking somebody's about to say something.\"", "Spring": "\"Everything's coming up at once. Even the things we didn't plant.\"", "Summer": "\"I've hoed that row so many times it knows my name.\"", "Fall": "\"Look at that hill. Nobody in Salem has a hill like that.\""}[season],
		]
	else:
		lines = [
			"\"I was thinking about the day we left,\" says %s. \"I had made up my mind not to like it here.\"" % journey.names[who],
			"\"You're wearing yourself out. It will still be there tomorrow. All of it. That's the trouble with it.\"",
			{"Winter": "\"Sit down a minute. There's nothing out there that won't keep until it thaws.\"", "Spring": "\"Smell that? That's our dirt. I never owned any dirt before.\"", "Summer": "\"We should have put the house nearer the creek,\" says %s, who chose where the house went." % journey.names[who], "Fall": "\"If the winter's no worse than last time I shan't mind it. Don't tell anyone I said so.\"" if home.weeks > 40 else "\"I want that chimney drawing before the first snow, and I want you off that roof before dark.\""}[season],
		]
		if journey.married_to(who) >= 0 and home.due.has(who):
			lines = ["\"It kicked,\" says %s. \"There. Give me your hand.\"" % journey.names[who]]
	if Folk.flag(journey, "good_neighbor") and years >= 10:
		lines.append("\"They were talking about you at the store,\" says %s. \"It was good. I pretended not to listen.\"" % journey.names[who])
	if home.is_built("farmhouse") and years >= 13:
		lines.append("\"I still go to the wrong door in the dark. Imagine having enough doors for that.\"")
	return lines[absi(hash([journey.land_seed, home.weeks, who])) % lines.size()]


## Something someone would like, now and then: what they ask, the button, and
## what giving it needs. Empty when they want nothing.
static func wish(journey: Journey, home: Homestead, who: int) -> Dictionary:
	if journey.ties.get("wishes", {}).get(who, -99) > home.weeks - 9 or home.ill[who] != "":
		return {}
	var years := journey.age(who)
	var pick := absi(hash([journey.land_seed, "wish", home.weeks / 3, who])) % 4
	if years >= 6 and years < 13 and pick < 2:
		return {"ask": "\"Will you tell the one about the bear and the minister? You do the voices.\"", "button": "Tell the story  (1 hour)", "hours": 1.0,
			"then": "You do the voices. Everyone within hearing stops working, and pretends not to have."}
	if years >= 12 and years < 18 and pick < 2 and home.powder_shots() > 5:
		return {"ask": "\"Teach me to shoot. Properly. Not just hold it.\"", "button": "Set up a mark  (1 hour, 3 shots)", "hours": 1.0, "shots": 3,
			"then": "The first shot goes over the hill, and the second into the hill. The third takes the bark off the post, and there is no living with %s all week." % journey.names[who]}
	if years >= 18 and pick == 0 and journey.count("coffee") > 0:
		return {"ask": "\"Do you know what I would give for a cup of coffee, and nobody talking?\"", "button": "Make the coffee  (half an hour)", "hours": 0.5, "coffee": 1,
			"then": "You sit on the step with a cup each and look at what you have done, and at what you have not. Nobody talks. It is the best half hour of the month."}
	if years >= 18 and pick == 1 and home.light_left() > 1.0:
		return {"ask": "\"Walk up the hill with me. I want to see it from there.\"", "button": "Walk up the hill  (1 hour)", "hours": 1.0,
			"then": "From the top it is very small: a roof, a square of field, a line of smoke. \"There,\" says %s. \"That's us.\"" % journey.names[who]}
	return {}


## Gives someone what they wished for. Returns what came of it.
static func grant(journey: Journey, home: Homestead, who: int, what: Dictionary) -> String:
	Folk._part(journey, "wishes")[who] = home.weeks
	home.hour += float(what["hours"])
	for i in int(what.get("shots", 0)):
		journey.take_shot()
	if what.has("coffee"):
		journey.stock["coffee"] = journey.count("coffee") - 1
	Happenings._cheer(journey, home, 3.0)
	home.health[who] = minf(home.health[who] + 5.0, 100.0)
	journey.changed.emit()
	return what["then"]
