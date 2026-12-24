class_name Parley
extends RefCounted
## Conversations with the people of a town: what they say, and what you can
## answer, ask, buy and offer.

## Does something the game has to do, such as opening a shop.
signal wants(what: String)

const PAPER_PRICE := 1500
const BED_PRICE := 25

var journey: Journey
var town: Town

var _screens: Screens


func _init(screens: Screens) -> void:
	_screens = screens


func open(who: String) -> void:
	var words := Folk.opening(journey, who)
	Folk.meet(journey, who)
	_say(who, words)


func _say(who: String, words: String) -> void:
	var about: Dictionary = Townsfolk.FOLK[who]
	var choices := []
	for one: Array in Errands.hand_ins(journey, who):
		choices.append([one[0], func() -> void: _say(who, one[1].call())])
	if about.has("trade"):
		if town.at_work(who):
			choices.append([about["trade_word"], wants.emit.bind(about["trade"])])
		else:
			words += "\n\n\"If it is business, find me at work in the morning.\""
	if about.get("bed", false):
		choices.append(["A bed for the night  (%s)" % ("paid for in firewood" if Folk.flag(journey, "free_bed") else Journey.dollars(BED_PRICE)), wants.emit.bind("bed")])
	if about.get("land", false) and journey.home == null:
		choices.append(["Ask about land here", wants.emit.bind("lot")])
	if who == "vance" and Folk.has_heard(journey, "vance:offer") and not Folk.flag(journey, "paper") and not Folk.flag(journey, "vance_paid") and journey.money >= PAPER_PRICE and journey.home == null:
		choices.append(["Buy the forty acres  (%s)" % Journey.dollars(PAPER_PRICE), _buy_paper])
	var job := Errands.offer(journey, who)
	if job != "":
		choices.append([Errands.JOBS[job]["ask"], _offer.bind(who, job)])
	for topic: Array in Folk.topics(journey, who):
		choices.append([topic[1], func() -> void:
			Folk.hear(journey, who + ":" + topic[0])
			_say(who, Folk.fill(journey, topic[2]))])
	if not about.has("pace"):
		choices.append(["What is the news?", func() -> void: _say(who, Folk.news(journey, who, town.hour))])
	choices.append(["Goodbye", _screens.close])
	_screens.choose(about["name"], words, choices)


func _offer(who: String, job: String) -> void:
	var about: Dictionary = Errands.JOBS[job]
	_screens.choose(Townsfolk.FOLK[who]["name"], about["offer"], [
		[about["yes"], func() -> void:
			Errands.start(journey, job)
			_screens.choose(Townsfolk.FOLK[who]["name"], about["begun"], [["Get to it", _screens.close]])],
		["Not today", _say.bind(who, "\"Another time, then.\"")],
	])


func _buy_paper() -> void:
	journey.pay(PAPER_PRICE)
	Folk.set_flag(journey, "paper")
	_say("vance", "\"You will never regret it.\" The paper is thick, and the seal is very red. \"Ask anyone past the New River for the Dabney tract. Anyone at all.\"\n\nHe shakes your hand with both of his, and remembers that he is expected somewhere.")


## The farmer in the valley, who has seen papers like yours before.
func farmer() -> void:
	var words: Array = Talk.LINES["farmer"]
	var choices := []
	for one: Array in Errands.hand_ins(journey, "farmer"):
		choices.append([one[0], func() -> void: _screens.tell(words[0], one[1].call())])
	choices.append(["Goodbye", _screens.close])
	_screens.choose(words[0], words[1], choices)
