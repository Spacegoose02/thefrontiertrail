class_name Errands
extends RefCounted
## Jobs people have for you. This keeps the rules: who offers what, how far along
## each one is, and what it pays. [Chores] puts the things to do in the world.

## again is how many days until the same job is offered again. Without it, once.
const JOBS := {
	"parcels": {
		"giver": "harlan", "again": 1, "pay": 60, "ask": "Do you have any work?",
		"offer": "\"I have three parcels and no boy. One for Dr. Pell, one for Mrs. Poole, one for Mr. Marsh at the courthouse. Sixty cents for the three, and I do not care what order.\n\nYou will have to find them. They do not hold still.\"",
		"yes": "Take the parcels", "begun": "\"Mind Pell's. It rattles.\"",
		"done": "\"All three? And nobody chased you?\" He counts it out on the counter. \"Sixty cents. Come by tomorrow. There are always parcels.\"",
	},
	"stray": {
		"giver": "tuck", "pay": 75, "ask": "Are you short of a hand?",
		"offer": "\"Short of an ox. He leaned on the rail until it gave up, and off he went west past the signpost, and he will be standing in somebody's grass with a look on his face.\n\nWalk him home and there is seventy-five cents in it. He is no trouble. He is only slow.\"",
		"yes": "Go and find the ox", "begun": "\"Past the signpost, off to one side or the other. Take hold of the rope and he will follow you.\"",
		"done": "\"There he is! Look at him. Not sorry at all.\" He puts the money in your hand and then shakes the hand. \"Patsy will want to hear about it.\"",
	},
	"bellows": {
		"giver": "rusk", "again": 1, "pay": 50, "ask": "Do you need any help?",
		"offer": "\"Bellows. The boy's too light for it.\n\nI've a wagon tire to draw. The fire wants to be orange and stay orange. Too cold and I'm hitting a rock. Too hot and I've burned it. Fifty cents if I don't have to say anything.\"",
		"yes": "Take the bellows", "begun": "\"There. By the hearth. Steady.\"",
		"done": "He turns the tire over, looks along it, and hangs it up.\n\n\"Didn't have to say anything.\" It is fifty cents. From him it is also a speech.",
	},
	"wood": {
		"giver": "crane", "again": 1, "pay": 25, "ask": "Is there anything I can do for my supper?",
		"offer": "\"There is a block round the side, and five logs, and an axe that has not been sharpened since Mr. Crane. Split them and there is twenty-five cents in it, and your bed tonight is free.\"",
		"yes": "Split the wood", "begun": "\"Round the side, by the hens. Do not let them tell you they have not been fed.\"",
		"done": "\"That will keep Dinah's oven going until Friday. Here. And the bed by the chimney is yours tonight.\"",
	},
	"herbs": {
		"giver": "pell", "pay": 0, "gives": "quinine", "ask": "Can I help you with anything, Doctor?",
		"offer": "\"You might. Witch hazel is the only thing fool enough to flower in October, and I want it while it does. Yellow, like bits of thread. It grows out at the edge of the fields.\n\nBring me bark from four bushes, and I will give you a bottle of quinine. That is a dollar, and a bargain for both of us.\"",
		"yes": "Look for witch hazel", "begun": "\"Out past the last houses, both ends of town. You will see the yellow before you see the bush.\"",
		"done": "He smells the bark, and for a moment looks ten years younger. \"Yes. That is the very thing.\" The quinine is wrapped in a page of a medical journal. \"It is a poor article. You are not missing anything.\"",
	},
	"packet": {
		"giver": "marsh", "pay": 150, "ask": "Is there any work for the county?",
		"offer": "\"If you were going north, there is. This is a survey that Mr. Williamson has wanted at Clifton Forge since August, and the mail has lost it twice.\n\nPut it in his hand and he will pay you a dollar and a half. He is good for it.\"",
		"yes": "Take the packet", "begun": "\"His own hand, if you please. Not his wife's. She will read it.\"",
	},
	"word": {
		"giver": "dinah", "pay": 0, "ask": "Is there anything I can carry north for you?",
		"offer": "She stops kneading.\n\n\"You are going up to Clifton Forge?\" She looks at the door, and at you, for longer than is comfortable. Then she takes a folded paper from under the flour crock.\n\n\"Ned Carter, at the big hammer. Harlan's wife wrote it down for me. Do not give it to anybody who says he will give it to him.\"",
		"yes": "Carry the letter", "begun": "\"Tell him I am well. Tell him I said it like that, and not the way I say it to other people.\"",
	},
	"word_back": {
		"giver": "ned", "pay": 0, "ask": "Is there anything I can carry south for you?",
		"offer": "\"To Salem?\" He sets down the tongs.\n\n\"My wife cooks at the tavern there. Dinah. If you were to tell her the count is two hundred and twelve, she will know what it means. Only her. It is not a thing to say across a room.\"",
		"yes": "Carry the message", "begun": "\"Two hundred and twelve,\" he says again, and picks up the hammer.",
	},
	"pigs": {
		"giver": "teague", "again": 1, "pay": 80, "ask": "Is there a day's work here?",
		"offer": "\"Four pigs of iron in the casting shed, that ought to be down at the hammer. A hundred pounds each. The barrow has lost its wheel.\n\nEighty cents, and I will write you down as a contractor.\"",
		"yes": "Carry the iron", "begun": "\"One at a time. Lift with your legs. I have a page for backs as well.\"",
		"done": "He goes and counts them himself, and comes back pleased. \"Four. And I have found my eleven pounds. It was the barrow wheel.\" He pays you eighty cents, and enters it.",
	},
	"basket": {
		"giver": "martha_w", "pay": 0, "gives": "blankets", "ask": "Is there anything I can do for you?",
		"offer": "\"You could walk over the bridge for me. There is a basket for old Mrs. Smith: a pie, some candles, and a jar she will say she does not need.\n\nIf I send my husband she will not open the door.\"",
		"yes": "Take the basket", "begun": "\"Over the bridge and along the path. She will be rude to you. It means she is well.\"",
	},
}
const LOGS := 5
const PIGS := 4
const BUSHES := 4


static func _jobs(journey: Journey) -> Dictionary:
	return Folk._part(journey, "jobs")


static func is_on(journey: Journey, job: String) -> bool:
	return journey.ties.get("jobs", {}).has(job)


static func has_done(journey: Journey, job: String) -> bool:
	return journey.ties.get("done", {}).has(job)


## How far along a job is. What that means is different for each.
static func step(journey: Journey, job: String) -> int:
	return int(journey.ties.get("jobs", {}).get(job, {}).get("step", 0))


static func advance(journey: Journey, job: String, to: int) -> void:
	if is_on(journey, job):
		_jobs(journey)[job]["step"] = to
		journey.changed.emit()


## The step at which a job is finished and only has to be reported.
static func goal(job: String) -> int:
	return {"parcels": 3, "stray": 2, "bellows": 1, "wood": LOGS, "herbs": BUSHES, "pigs": PIGS}.get(job, 1)


static func is_ready(journey: Journey, job: String) -> bool:
	return is_on(journey, job) and JOBS[job].has("done") and step(journey, job) >= goal(job)


## The job someone would offer you now, or "".
static func offer(journey: Journey, who: String) -> String:
	for job: String in Townsfolk.FOLK[who].get("work", []):
		if is_on(journey, job):
			continue
		if has_done(journey, job) and (not JOBS[job].has("again") or journey.day - int(journey.ties["done"][job]) < int(JOBS[job]["again"])):
			continue
		if job == "word" and (not Folk.has_heard(journey, "dinah:family") or is_on(journey, "word_back")):
			continue
		if job == "word_back" and has_done(journey, "word"):
			continue
		return job
	return ""


static func start(journey: Journey, job: String) -> void:
	_jobs(journey)[job] = {"step": 0, "since": journey.day}
	if job == "parcels":
		_jobs(journey)[job]["left"] = ["pell", "poole", "marsh"]
	journey.changed.emit()


static func finish(journey: Journey, job: String) -> void:
	_jobs(journey).erase(job)
	Folk._part(journey, "done")[job] = journey.day
	var about: Dictionary = JOBS[job]
	Folk.please(journey, about["giver"])
	if about.has("gives"):
		journey.stock[about["gives"]] = journey.count(about["gives"]) + 1
	journey.money += int(about["pay"])
	journey.changed.emit()


## What you can give or tell someone because of a job: [button, what to do]. What
## to do returns the words that follow.
static func hand_ins(journey: Journey, who: String) -> Array:
	var found := []
	for job: String in journey.ties.get("jobs", {}):
		if JOBS[job]["giver"] == who and is_ready(journey, job):
			found.append(["\"It is done.\"", func() -> String:
				finish(journey, job)
				if job == "wood":
					Folk.set_flag(journey, "free_bed")
				return JOBS[job]["done"]])
	if is_on(journey, "parcels") and _jobs(journey)["parcels"]["left"].has(who):
		found.append(["Hand over the parcel from the store", func() -> String:
			_jobs(journey)["parcels"]["left"].erase(who)
			advance(journey, "parcels", step(journey, "parcels") + 1)
			return {
				"pell": "He shakes it by his ear and hears glass. \"Unbroken. You have no idea how rare that is. Thank you.\"",
				"poole": "\"Buttons,\" she says, before anyone can ask. \"Only buttons.\" She puts the parcel at the very bottom of the basket.",
				"marsh": "\"Sealing wax. Now the county can go on.\" He writes you a receipt, and then a receipt for the receipt.",
			}[who]])
	if who == "williamson" and is_on(journey, "packet"):
		found.append(["Give him the packet from Mr. Marsh", func() -> String:
			finish(journey, "packet")
			Folk.please(journey, "williamson")
			return "He unrolls it on the table and weights the corners with whatever is near. For a while he forgets you are there.\n\n\"There. That is the flat, and the line of the river. I have been saying where that corner is for thirty years, and here it is.\" He counts out a dollar and a half."])
	if who == "ned" and is_on(journey, "word"):
		found.append(["Give him the letter from Dinah", func() -> String:
			finish(journey, "word")
			Folk.please(journey, "ned", 2)
			journey.stock["wheel"] = journey.count("wheel") + 1
			start(journey, "word_back")
			return "He wipes his hands twice before he takes it, and reads it slowly, moving his lips. Then he reads it again.\n\n\"She is well,\" he says. \"She says she is well, and she has put it the way that means it.\"\n\nHe goes to the back of the shed and rolls out a wheel, with a new tire on it. \"I made that on my own time. You will need it on the mountain. If you go back by Salem, tell her two hundred and twelve. She will know.\""])
	if who == "dinah" and is_on(journey, "word_back"):
		found.append(["Tell her: two hundred and twelve", func() -> String:
			finish(journey, "word_back")
			Folk.please(journey, "dinah", 2)
			journey.add_loose_food(15.0)
			return "She holds on to the edge of the table.\n\n\"Dollars,\" she says, very low. \"He had a hundred and sixty at Easter.\" She does a sum you can watch her doing. \"Three more years. If the man does not move the figure. If nobody gets sick.\"\n\nThen she wraps up bread and a whole ham end, and will not hear a word about it."])
	if who == "smith" and is_on(journey, "basket"):
		found.append(["Give her the basket", func() -> String:
			finish(journey, "basket")
			Folk.please(journey, "smith")
			return "\"I do not need that,\" she says of the jar, and puts it on the shelf with six others.\n\nShe eats a piece of the pie standing up. Then she takes a wool blanket off the back of a chair. \"My mother wove that. You have children in a wagon, and I have more blankets than winters. Do not thank me. It is only sense.\""])
	if who == "pell" and Folk.has_heard(journey, "poole:agnes") and not Folk.flag(journey, "pell_told"):
		found.append(["Mention Mrs. Fry's cough", func() -> String:
			Folk.set_flag(journey, "pell_told")
			Folk.please(journey, "poole")
			return "\"She told me it was dust.\" He is already looking for his bag. \"I shall happen to be passing. I shall happen to be passing with a bottle.\n\nDid Mrs. Poole send you? No. Do not tell me. I should have to pretend I did not know.\""])
	if Folk.flag(journey, "paper"):
		if who == "marsh" and not Folk.flag(journey, "paper_known"):
			found.append(["Show him the deed Mr. Vance sold you", func() -> String:
				Folk.set_flag(journey, "paper_known")
				return "He looks at it for about as long as it takes to breathe in.\n\n\"The seal is a coat button. The second witness has been dead since the spring. And this plat is the churchyard at Fincastle, upside down.\"\n\nHe hands it back very gently. \"Go and tell him that the clerk would like to enter this in the book, under his full name, today. Use those words.\""])
		if who == "vance" and Folk.flag(journey, "paper_known"):
			found.append(["\"The clerk would like to enter this today.\"", func() -> String:
				Folk.set_flag(journey, "paper", false)
				Folk.set_flag(journey, "vance_paid")
				Folk.please(journey, "marsh")
				journey.pay(-1500)
				return "Nothing in his face moves except the color.\n\n\"What a very diligent man he is,\" says Mr. Vance. He has fifteen dollars out before you have finished folding the paper. \"A misunderstanding between gentlemen. Between friends! I wonder if we might not trouble Mr. Marsh.\"\n\nHe takes the deed back. You notice that he does not tear it up."])
		if who == "farmer":
			found.append(["Show him the deed Mr. Vance sold you", func() -> String:
				Folk.set_flag(journey, "paper", false)
				return "He holds it at arm's length, and then closer, and then he takes off his hat.\n\n\"I am sorry. You are the fourth. There is a family over the ridge named Pruitt that came with one just like it, and wintered in their wagon.\"\n\nHe gives it back. It is good heavy paper, and it will start a fire."])
	return found


## What to do next for each job you have on, a few words each.
static func hints(journey: Journey) -> Array[String]:
	var lines: Array[String] = []
	for job: String in journey.ties.get("jobs", {}):
		var here: bool = Townsfolk.FOLK[JOBS[job]["giver"]]["town"] == journey.place
		var at := step(journey, job)
		if is_ready(journey, job):
			if here:
				lines.append("Go back to %s and say it is done" % Townsfolk.FOLK[JOBS[job]["giver"]]["name"])
			continue
		match job:
			"parcels":
				if here:
					var names: Array[String] = []
					for who: String in _jobs(journey)[job]["left"]:
						names.append(Townsfolk.FOLK[who]["name"])
					lines.append("Parcels for %s" % ", ".join(names))
			"stray":
				if here:
					lines.append("Find Mr. Tuck's ox, west past the signpost" if at == 0 else "Lead the ox back to the livery")
			"bellows":
				if here:
					lines.append("Work the bellows for Mr. Rusk")
			"wood":
				if here:
					lines.append("Split wood beside the tavern  (%d of %d)" % [at, LOGS])
			"herbs":
				if here:
					lines.append("Find witch hazel at the edge of the fields  (%d of %d)" % [at, BUSHES])
			"pigs":
				if here:
					lines.append("Carry iron from the furnace shed to the hammer  (%d of %d)" % [at, PIGS])
			"packet":
				lines.append("A packet for Mr. Williamson" + (" at Clifton Forge" if here else ""))
			"word":
				lines.append("A letter for Ned Carter" + (" at Clifton Forge" if here else ""))
			"word_back":
				lines.append("A message for Dinah" + (" in Salem" if here else ""))
			"basket":
				if here:
					lines.append("A basket for Mrs. Smith, across the bridge")
	return lines


## What someone calls out about the job you are doing for them.
static func nudge(journey: Journey, who: String) -> String:
	for job: String in journey.ties.get("jobs", {}):
		if JOBS[job]["giver"] == who and not is_ready(journey, job):
			return {
				"parcels": "Still carrying those?", "stray": "Any sign of him?", "bellows": "Fire's getting cold.",
				"wood": "That wood won't split itself!", "herbs": "Yellow, like bits of thread.", "pigs": "How many is that?",
				"basket": "Did she open the door?",
			}.get(job, "")
	if who in journey.ties.get("jobs", {}).get("parcels", {}).get("left", []):
		return "Is that for me?"
	return ""
