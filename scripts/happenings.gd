class_name Happenings
extends RefCounted
## Things that happen to you: people met beside the road, troubles on the long
## days between places, and callers at your gate. Some remember what you did.
## This keeps the words and the rules. The game draws the people.

## Turned off by the tests that count days and food exactly.
static var quiet := false

const WHITE := Color(0.74, 0.72, 0.66)
const CALLERS_FROM_WEEK := 1

## where is road, leg or home. look is one person or more, and scene is what
## stands beside them.
const ALL := {
	# Beside the road.
	"kesslers": {
		"where": "road", "title": "The Kesslers", "prompt": "See what is wrong", "scene": "wagon",
		"look": [
			{"coat": Color("3f4a52"), "hat": Color("4a3a2c"), "beard": true, "hair": Color("b08a50"), "arms": "hip"},
			{"woman": true, "coat": Color("6a4a56"), "shawl": Color("4f5a48"), "hair": Color("a07c48")},
			{"coat": Color("6a6248"), "sleeves": true, "hair": Color("c09a5a"), "tall": 0.62, "head": 1.28, "sits": true},
		],
		"words": "A wagon leans over in the ditch with one wheel in pieces. A man stands looking at it with his hands on his hips, as if it might be ashamed of itself.\n\n\"Kessler,\" he says. \"From Pennsylvania. The wheel is also from Pennsylvania. It has had enough.\" The boy is sitting on a trunk. They have been here since yesterday, and four wagons have gone by.",
	},
	"stroud": {
		"where": "road", "title": "A man on foot", "prompt": "Speak to the man on foot", "scene": "",
		"look": [{"coat": Color("6b6253"), "sleeves": true, "legs": Color("4c443a"), "hat": Color("5a4c3a"), "beard": true, "hair": Color("4a3a2c")}],
		"words": "He has a blanket roll, one good boot and one that is mostly string. He takes his hat off when you stop.\n\n\"Eli Stroud, ma'am, sir. I had a place in Botetourt, and then the bank had it. There is work at the salt wells, they say.\" He does not ask for anything. He is careful not to look at the wagon.",
	},
	"nuts": {
		"where": "road", "title": "Chestnuts", "prompt": "Talk to the woman under the trees", "scene": "baskets",
		"look": [{"woman": true, "coat": Color("5a5f4a"), "hat": Color("c9bfa4"), "apron": WHITE, "hair": Color("8a857c")}],
		"words": "An old woman is under the chestnut trees with four baskets and a rake, knee deep in burrs.\n\n\"They all came down in the one night,\" she says. \"Bushels. The hogs will have them by tomorrow. I am seventy, and I have the one back. If you have an hour, you can have half.\"",
	},
	"peddler": {
		"where": "road", "title": "The peddler", "prompt": "See what the peddler has", "scene": "pack",
		"look": [{"coat": Color("47402f"), "hat": Color("2a2320"), "hat_style": "top", "vest": Color("7a4a34"), "hair": Color("2c221c")}],
		"words": "\"Needles, pins, ribbon, tin, clocks that run and clocks that have run!\" He has the pack open before you have stopped walking.\n\n\"For you, my friends, only the useful things. Quinine, eighty cents, and the doctor in Salem wants a dollar. Coffee, thirty. And this.\" He holds up a green bottle. \"Doctor Fenn's Restorative. It cures everything. I would not say so if I had not written the label myself.\"",
	},
	"drover": {
		"where": "road", "title": "The drover", "prompt": "Talk to the drover", "scene": "herd",
		"look": [{"coat": Color("6b5a40"), "hat": Color("8a7450"), "sleeves": true, "beard": true, "hair": Color("7a5a34"), "arms": "hip"}],
		"words": "Cattle are all over the road and in no hurry to be anywhere else. A drover leans on his stick in the middle of them.\n\n\"Tennessee to Lynchburg. Been at it five weeks. They'll move when they've had that grass.\n\nCome over the New River Tuesday. {river_short}\"",
	},
	"hunter": {
		"where": "road", "title": "A hunter", "prompt": "Talk to the hunter", "scene": "deer",
		"look": [{"coat": Color("6e5a3c"), "hat": Color("4a3c2a"), "beard": true, "hair": Color("5a3a22"), "legs": Color("5a4a36"), "sits": true}],
		"words": "He is sitting on a log beside a dressed buck, looking gloomy.\n\n\"Best shot I ever made, and it was my last. I'm out of powder, eleven miles from home, with more deer than I can carry.\" He looks at your wagon. \"I'd trade three quarters of him for one box.\"",
	},
	# On the long days between places.
	"stream": {
		"where": "leg", "title": "High water",
		"words": "Rain in the hills has got here before you. The branch that ought to come up to a hub is running brown over the road, and carrying fence rails.\n\nThere is a bridge at a mill, a long way round.",
	},
	"strayed": {
		"where": "leg", "title": "An empty rope", "needs": "team",
		"words": "At first light one of the team is gone. There is the stake, and the rope, and the end of the rope, chewed.\n\nThe tracks go up a hollow, and it has begun to drizzle.",
	},
	"company": {
		"where": "leg", "title": "Company at the fire",
		"words": "Another wagon has made camp at the spring. There are nine of them, all called Tolliver, and they have a pot of something and no coffee.\n\nThey make room before you have asked.",
	},
	"apples": {
		"where": "leg", "title": "Green apples",
		"words": "{son} found an orchard with nobody in it. By sundown {son} has found out why nobody was in it.\n\nHe is lying in the wagon with his knees up, telling everyone he is going to die. {spouse} does not think so, but would like to be sure.",
	},
	"inn": {
		"where": "leg", "title": "A lamp in a window",
		"words": "It comes on to blow at dusk, straight into your faces, and there is a tavern at the crossroads with a lamp in every window.\n\n\"Fifty cents for the lot of you,\" the woman calls from the door, \"and I will not ask you to smell better.\"",
	},
	# Callers at home.
	"kesslers_back": {
		"where": "home", "title": "The Kesslers", "prompt": "See who has come", "needs": "kesslers_helped",
		"look": [
			{"coat": Color("3f4a52"), "hat": Color("4a3a2c"), "beard": true, "hair": Color("b08a50"), "arms": "hip"},
			{"woman": true, "coat": Color("6a4a56"), "shawl": Color("4f5a48"), "hair": Color("a07c48")},
			{"coat": Color("6a6248"), "sleeves": true, "hair": Color("c09a5a"), "tall": 0.62, "head": 1.28},
		],
		"words": "You know the wagon before you know the faces. One wheel does not match.\n\n\"We asked at every house,\" says Mr. Kessler. \"The people who stopped, we said. Everybody knew who we meant.\" They have taken land four miles off. He already has his coat off, and his axe is out of the wagon.\n\n\"So. What is not finished?\"",
	},
	"stroud_back": {
		"where": "home", "title": "Eli Stroud", "prompt": "See who has come", "scene": "salt", "needs": "stroud_helped",
		"look": [{"coat": Color("4a5a66"), "hat": Color("5a4c3a"), "hair": Color("4a3a2c")}],
		"words": "It takes you a moment. He has shaved, and he has two boots.\n\n\"I got on at the salt wells,\" says Eli Stroud. \"They made me a foreman, if you can credit it. I was coming through.\" There is a sack of salt over each of his shoulders, and he sets them down on your side of the gate.\n\n\"That was the day I had made up my mind to stop walking. I never told you that. I thought I would.\"",
	},
	"peddler_home": {
		"where": "home", "title": "The peddler", "prompt": "See what the peddler has", "scene": "pack", "again": 20,
		"look": [{"coat": Color("47402f"), "hat": Color("2a2320"), "hat_style": "top", "vest": Color("7a4a34"), "hair": Color("2c221c")}],
		"words": "\"I said to myself, those look like people who need a clock.\" He puts the pack down on your grass and rubs his shoulders.\n\n\"No? Then quinine, eighty cents. Laudanum, forty. Coffee, thirty. I carried them up that hill, and I would so much rather not carry them down.\"",
	},
	"raising": {
		"where": "home", "title": "A neighbor", "prompt": "Talk to your neighbor", "needs": "neighbors", "again": 40,
		"look": [{"coat": Color("5d4b38"), "hat": Color("c2a668"), "hat_style": "straw", "sleeves": true, "arms": "hip", "hair": Color("6b4526")}],
		"words": "\"We are putting up my brother's barn today, if the weather holds and he has remembered to cut the pegs. There will be pie.\n\nI will not say you must. But there are only so many pairs of hands along here, and we all have roofs to raise.\"",
	},
	"sickness": {
		"where": "home", "title": "A boy, out of breath", "prompt": "Talk to the boy", "again": 40,
		"look": [{"coat": Color("6a5a48"), "sleeves": true, "hair": Color("3a2618"), "tall": 0.72, "head": 1.2}],
		"words": "He has run the whole way, and it is a minute before he can tell you.\n\n\"It's Ma. She's got the shakes, and she's hot, and she's calling me by my brother's name. Pa's away with the team.\" He looks at you, and then very hard at the ground. \"I didn't know who else.\"",
	},
	"surveyor": {
		"where": "home", "title": "A man with a brass telescope", "prompt": "Talk to the surveyor", "scene": "transit",
		"look": [{"coat": Color("3a4048"), "vest": Color("6a5a3a"), "hat": Color("2a2624"), "hair": Color("6a4a2a")}],
		"words": "\"Please do not move the little flag!\" He comes round from behind it with a pencil in his teeth.\n\n\"Forgive me. I run lines for the railroad. Which does not exist, before you ask. There are several of us walking about these hills, working out where it would go if it did.\n\nI should like to run one across your corner. The company pays two dollars for the nuisance.\"",
	},
	"preacher": {
		"where": "home", "title": "The circuit rider", "prompt": "Talk to the circuit rider", "scene": "horse", "again": 30,
		"look": [{"coat": Color("1f2024"), "hat": Color("1c1a1a"), "hair": Color("8a8580"), "vest": Color("2c2c30")}],
		"words": "\"Peace on this house. I have eleven congregations and one mule.\" He eases himself down from it a piece at a time.\n\n\"I will preach if I am asked, and marry or bury anyone who needs it. But I will be honest with you. It was the smell of cooking.\"",
	},
	"hunter_home": {
		"where": "home", "title": "A hunter", "prompt": "Talk to the hunter", "scene": "deer_horse", "again": 30,
		"look": [{"coat": Color("6e5a3c"), "hat": Color("4a3c2a"), "beard": true, "hair": Color("5a3a22"), "legs": Color("5a4a36")}],
		"words": "\"I heard you had powder.\" There is a deer across his saddle. \"I have got it backwards again. I have the meat, and nothing to get the next one with.\n\nThree quarters for a box?\"",
	},
	"shelter": {
		"where": "home", "title": "Travelers", "prompt": "Talk to the travelers", "needs": "cold", "again": 24,
		"look": [
			{"coat": Color("4f4a44"), "hat": Color("4a4036"), "hair": Color("3a2a1c"), "beard": true},
			{"woman": true, "coat": Color("5a4e5e"), "shawl": Color("6b5a4a"), "hair": Color("5a3a22")},
		],
		"words": "They have come a long way, and they left too late. The woman has a baby inside her shawl. The man has his mouth open to explain, and is too cold to do it.\n\n\"Only the barn,\" he says at last. \"Or beside the wall. Only out of the wind.\"",
	},
	"letter": {
		"where": "home", "title": "A letter from Salem", "prompt": "Take the letter", "needs": "friends",
		"look": [{"coat": Color("4c5547"), "hat": Color("6e5b40"), "vest": Color("8a6a44"), "hair": Color("3a2a1c")}],
		"words": "A wagoner has carried it in his hat. It has been to two wrong houses, and both of them have written on the back.\n\nIt is from Mr. Harlan's store, and everyone seems to have had a turn with the pen. There is a parcel, too.",
	},
}


static func _luck(journey: Journey, what: String) -> RandomNumberGenerator:
	var luck := RandomNumberGenerator.new()
	luck.seed = hash([journey.land_seed, what])
	return luck


static func has_happened(journey: Journey, id: String) -> bool:
	return journey.ties.get("happened", {}).has(id)


static func _mark(journey: Journey, id: String) -> void:
	Folk._part(journey, "happened")[id] = journey.day


## Whom you meet on this stretch of road: [id, how far along it]. The same
## journey always meets the same people, and nobody twice.
static func on_road(journey: Journey) -> Array:
	if quiet or not journey.place in ["great_road", "alleghany", "country"]:
		return []
	var order := ["stroud", "nuts", "peddler", "drover", "hunter"]
	var luck := _luck(journey, "road")
	for i in range(order.size() - 1, 0, -1):
		var j := luck.randi_range(0, i)
		var kept: String = order[i]
		order[i] = order[j]
		order[j] = kept
	if journey.place == "country":
		# Two of them are left for the roads between the towns.
		var leg: int = journey.ride.get("leg", 0)
		return [] if not leg in [1, 2] or has_happened(journey, order[2 + leg]) else [[order[2 + leg], Country.MEETING_Z]]
	var here := [["kesslers", -62.0], [order[0], 14.0]] if journey.place == "great_road" else [[order[1], 52.0], [order[2], -70.0]]
	return here.filter(func(one: Array) -> bool: return not has_happened(journey, one[0]))


## A trouble or a kindness on a journey of several days, or "" for a quiet one.
static func on_leg(journey: Journey) -> String:
	if quiet:
		return ""
	var luck := _luck(journey, "leg %d" % journey.day)
	var ready: Array[String] = []
	for id: String in ALL:
		if ALL[id]["where"] != "leg" or has_happened(journey, id):
			continue
		if id == "strayed" and journey.team() == "":
			continue
		if id == "apples" and (journey.lost.has(1) or journey.lost.has(3)):
			continue
		ready.append(id)
	return "" if ready.is_empty() or luck.randf() > 0.8 else ready[luck.randi() % ready.size()]


## Works out who comes to the gate this week, if anyone. Call it once a week.
static func choose_caller(journey: Journey, home: Homestead) -> void:
	journey.ties.erase("caller")
	if quiet or home.weeks < CALLERS_FROM_WEEK:
		return
	var luck := _luck(journey, "caller %d" % home.weeks)
	var since := home.weeks - int(journey.ties.get("last_caller", -9))
	if since < 2 or luck.randf() > 0.2 + 0.15 * since:
		return
	var ready: Array[String] = []
	for id: String in ALL:
		if ALL[id]["where"] == "home" and _could_come(journey, home, id):
			ready.append(id)
	if ready.is_empty():
		return
	# Those who owe you something come before strangers do.
	var who := ready[luck.randi() % ready.size()]
	for id: String in ["kesslers_back", "stroud_back"]:
		if ready.has(id):
			who = id
	journey.ties["caller"] = who
	journey.ties["last_caller"] = home.weeks


static func _could_come(journey: Journey, home: Homestead, id: String) -> bool:
	if has_happened(journey, id) and (not ALL[id].has("again") or journey.day - int(journey.ties["happened"][id]) < int(ALL[id]["again"]) * 7):
		return false
	match String(ALL[id].get("needs", "")):
		"neighbors":
			return home.quality("neighbors") > 0 and home.snow < 0.3
		"cold":
			return home.warmth() < 4.0 and home.is_built("cabin")
		"friends":
			return journey.ties.get("regard", {}).size() >= 2 and home.weeks >= 6
		"":
			return true
	return Folk.flag(journey, ALL[id]["needs"])


## True for someone you can buy more than one thing from.
static func sells(id: String) -> bool:
	return id in ["peddler", "peddler_home"]


static func words(journey: Journey, id: String) -> String:
	var river: String = ["She's low. You could ford it with your boots off.", "She's knee deep and pulling.", "She's high. Bridge, or sit and wait."][journey.river_stage]
	return Folk.fill(journey, ALL[id]["words"]).replace("{river_short}", river).replace("{son}", journey.names[3]).replace("{spouse}", journey.names[1])


## What you can do: [button, what to do]. What to do returns what came of it.
## [param home] is null on the road.
static func choices(journey: Journey, id: String, home: Homestead = null) -> Array:
	var able := []
	var no := "Wish them well and go on"
	match id:
		"kesslers":
			if journey.count("wheel") > 0:
				able.append(["Give them your spare wheel", func() -> String:
					journey.stock["wheel"] = journey.count("wheel") - 1
					Folk.set_flag(journey, "kesslers_helped")
					return "He looks at the wheel, and at you, and at the mountain you have still to cross.\n\n\"You will need this.\" You say that you know. He does not say anything else for a while, and when he does it is in German, to his wife, and she kisses you on both cheeks.\n\nThe boy waves until the road bends."])
			able.append(["Help him cut new spokes  (3 hours)", func() -> String:
				_spend(journey, home, 3.0)
				Folk.set_flag(journey, "kesslers_helped")
				return "You hold and he shaves, and then he holds. The children teach each other to whistle. It is not a handsome wheel, but it goes round.\n\n\"Kessler,\" he says again at the end, shaking your hand hard. \"You will remember? We will remember.\""])
		"stroud":
			if journey.count("bacon") > 0:
				able.append(["Give him a side of bacon", func() -> String:
					journey.stock["bacon"] = journey.count("bacon") - 1
					Folk.set_flag(journey, "stroud_helped")
					return "He holds it in both hands, the way you would hold something that was asleep.\n\n\"I will cut wood for it,\" he says. \"I will carry something.\" There is nothing to carry. He walks with you for a mile anyway, on the outside, where the mud is."])
			if journey.food_pounds() >= 30.0:
				able.append(["Sit him down and feed him", func() -> String:
					journey.eat(8.0)
					_spend(journey, home, 1.0)
					Folk.set_flag(journey, "stroud_helped")
					return "He eats slowly, with great care, and stops before he is full. He tells the children how to find north by the moss, which is wrong, and how to whittle a whistle, which is not.\n\nWhen he goes on, he has the rest of the loaf inside his coat."])
			no = "Tell him you have nothing to spare"
		"nuts":
			able.append(["Give her an hour", func() -> String:
				_spend(journey, home, 1.0)
				journey.add_loose_food(25.0)
				return "You rake, and the children stamp the burrs open and yell when they prick. She talks the whole time, about a husband who may have been two husbands.\n\nYour half comes to twenty-five pounds. That night they split and hiss in the coals, and everybody burns their fingers."])
		"peddler", "peddler_home":
			for deal: Array in [["quinine", 80], ["laudanum", 40], ["coffee", 30]]:
				if journey.money >= int(deal[1]):
					able.append(["Buy %s  (%s)" % [deal[0], Journey.dollars(deal[1])], func() -> String:
						journey.stock[deal[0]] = journey.count(deal[0]) + 1
						journey.pay(deal[1])
						return "He wraps it as if it were china. \"You have a good eye. I have been saying so.\""])
			if id == "peddler" and journey.money >= 50:
				able.append(["Buy Doctor Fenn's Restorative  ($0.50)", func() -> String:
					journey.pay(50)
					return "%s takes the first spoonful, and has to sit down.\n\nIt turns out to be mostly whiskey, with something in it that was once a pepper. It does not cure anything. Nobody complains of anything for two days, though, for fear of being given more." % ["You" if journey.lost.has(1) else journey.names[1]]])
			no = "Nothing today"
		"drover":
			able.append(["Help him turn them off the road", func() -> String:
				_spend(journey, home, 1.0)
				journey.pay(-40)
				return "You shout, and %s waves an apron, and the cattle consider the matter and go. One of them stands on your foot on the way.\n\n\"Forty cents, and fair,\" says the drover. \"I've hired worse and paid more.\"" % ("somebody" if journey.lost.has(1) else journey.names[1])])
			no = "Wait for them to move"
		"hunter", "hunter_home":
			if journey.count("powder") > 0:
				able.append(["Trade him a box of powder", func() -> String:
					journey.stock["powder"] = journey.count("powder") - 1
					journey.stock["venison"] = journey.count("venison") + 3
					return "He loads before he does anything else, and only then looks happy. Between you, you lift seventy-five pounds of venison over the tailgate." if id == "hunter" else "He loads before he does anything else, and only then looks happy. You carry seventy-five pounds of venison up to the house."])
			no = "Keep your powder"
		"stream":
			able.append(["Go round by the mill  (1 day)", func() -> String:
				return "The miller's wife sells you nothing, and tells you everything. You come back to the road a day later, dry.\n\n" + journey.travel(1, 0)])
			no = "Chance it"
		"strayed":
			able.append(["Go after it  (1 day)", func() -> String:
				return "You find it in a laurel thicket at the head of the hollow, stuck fast, and too proud to call out. It takes until dark to back it down.\n\n" + journey.travel(1, 0)])
			no = "Hitch up what you have, and hope"
		"company":
			if journey.count("coffee") > 0:
				able.append(["Bring out the coffee", func() -> String:
					journey.stock["coffee"] = journey.count("coffee") - 1
					journey.strain = maxf(journey.strain - 8.0, 0.0)
					return "Somebody cries out loud at the smell of it. There is stew, and a song with thirty verses, and a very small Tolliver goes to sleep on your lap without asking.\n\nEveryone is better for it in the morning."])
			no = "Eat with them, and turn in"
		"apples":
			if journey.count("laudanum") > 0:
				able.append(["A few drops of laudanum", func() -> String:
					journey.stock["laudanum"] = journey.count("laudanum") - 1
					return "He sleeps for eleven hours, and wakes up asking what there is to eat."])
			able.append(["Rest a day", func() -> String:
				return "He lies in the shade and is read to, and by evening is well enough to be scolded.\n\n" + journey.travel(1, 0)])
			no = "He will live. Go on"
		"inn":
			if journey.money >= 50:
				able.append(["Take the beds  ($0.50)", func() -> String:
					journey.pay(50)
					journey.strain = maxf(journey.strain - 8.0, 0.0)
					return "There are feather beds, and a clock that strikes in the night to tell you how much longer you have. The wind goes round and round the house and cannot get in."])
			no = "Camp in the lee of the barn"
		"kesslers_back":
			able.append(["Put them to work", func() -> String:
				home.logs += 20
				home.stone += 14
				home.wood = mini(home.wood + 12, Homestead.WOOD_ROOM)
				return "He fells and you trim, and Mrs. Kessler and the boy carry stone. By dark there are twenty logs in the yard, and fourteen good stones, and a stack of split wood you do not remember anyone stopping to make.\n\nThey will not stay the night. \"Four miles,\" says Mr. Kessler. \"That is nothing. That is next door.\""])
			able.append(["\"Nothing. Come in and sit down.\"", func() -> String:
				_cheer(journey, home, 8.0)
				journey.stock["cured"] = journey.count("cured") + 2
				return "He is almost disappointed. But he sits, and there is a ham he has been hiding behind the wagon seat, and the talk goes on until the fire is down to red.\n\nIt is the first time you have had company in your own house. Everyone goes to bed late and happy, and he leaves the rest of the ham."])
			no = ""
		"stroud_back":
			able.append(["Ask him in to eat", func() -> String:
				journey.stock["salt"] = journey.count("salt") + 2
				journey.eat(4.0)
				_cheer(journey, home, 5.0)
				return "He eats the way he did before, slowly and with great care, only this time he takes a second plate.\n\nThe salt is fifty pounds of the best. \"It is what I have,\" he says. \"It is a good thing to have, though, isn't it? Everybody needs it.\""])
			no = ""
		"raising":
			if home.light_left() >= 5.0:
				able.append(["Go and help  (5 hours)", func() -> String:
					_spend(journey, home, 5.0)
					home.logs += 10
					Folk.set_flag(journey, "good_neighbor")
					_cheer(journey, home, 3.0)
					return "Twenty people on two ropes, and somebody calling the time, and the whole side of a barn goes up into the sky and stops there.\n\nThere is pie. On the way home there are ten logs on the neighbor's sledge that he says were left over. They were not left over."])
			no = "Say you cannot spare the day"
		"sickness":
			for cure: String in ["quinine", "laudanum"]:
				if journey.count(cure) > 0:
					able.append(["Go, with your %s  (2 hours)" % cure, func() -> String:
						journey.stock[cure] = journey.count(cure) - 1
						_spend(journey, home, 2.0)
						Folk.set_flag(journey, "good_neighbor")
						journey.stock["potatoes"] = journey.count("potatoes") + 2
						return "You sit with her until the shaking stops. She opens her eyes and calls the boy by his right name, and he goes outside for a while.\n\nThe next day there are two bushels of potatoes at your gate, and no note."])
					break
			able.append(["Go and do what you can  (4 hours)", func() -> String:
				_spend(journey, home, 4.0)
				Folk.set_flag(journey, "good_neighbor")
				journey.stock["corn"] = journey.count("corn") + 1
				return "Water, and cloths, and more water. There is not much to it but staying. Toward evening the fever breaks by itself, as they sometimes do.\n\nThe father walks over with a bushel of corn when he is home, and stands turning his hat round."])
			no = "Say you dare not bring it home to your own"
		"surveyor":
			able.append(["Let him run his line  ($2.00)", func() -> String:
				journey.pay(-200)
				return "He goes across your corner with a chain and a boy, calling out numbers, and gives you two silver dollars.\n\n\"Twenty years,\" he says, looking down the little row of flags to where they go out of sight. \"Perhaps ten. You will hear it before you see it.\" Then he pulls up the flags, and there is only grass."])
			able.append(["Ask him not to", func() -> String:
				return "He takes it very well. \"I thought you might say so. I would, if it were mine.\"\n\nHe looks through the telescope one more time before he folds it, at nothing in particular, only the light on the hill."])
			no = ""
		"preacher":
			if journey.food_pounds() >= 20.0:
				able.append(["Set another place", func() -> String:
					journey.eat(6.0)
					_cheer(journey, home, 6.0)
					return "He says a short grace and eats a long dinner. Afterward he reads aloud, very well, and asks for nothing, and sings one hymn from the saddle, going away.\n\nIt has been a better week than most."])
			no = "Tell him there is little to share"
		"shelter":
			able.append(["Bring them in to the fire", func() -> String:
				journey.eat(14.0)
				home.wood = maxi(home.wood - 1, 0)
				_cheer(journey, home, 5.0)
				Folk.set_flag(journey, "good_neighbor")
				journey.stock["blankets"] = journey.count("blankets") + 1
				return "The baby is a girl, eight weeks old, born in a wagon in the rain. She looks at your fire as if somebody had made it for her.\n\nThey stay three days. When they have gone, you find a quilt folded on the end of the bed, with a wedding date sewn in one corner. You would have run after them, but they knew that, and left before it was light."])
			able.append(["Let them have the lee of the barn" if home.is_built("barn") else "Let them camp by the wall", func() -> String:
				return "You see their fire from the window, and in the morning you see where it was."])
			no = ""
		"letter":
			able.append(["Read it aloud", func() -> String:
				journey.stock["coffee"] = journey.count("coffee") + 1
				journey.stock["seed_garden"] = journey.count("seed_garden") + 1
				_cheer(journey, home, 4.0)
				return _letter(journey)])
			no = ""
	if no != "":
		able.append([no, func() -> String: return _turned_down(journey, id, home)])
	for one: Array in able:
		var then: Callable = one[1]
		one[1] = func() -> String:
			_mark(journey, id)
			journey.ties.erase("caller")
			var came: String = then.call()
			journey.changed.emit()
			return came
	return able


## What happens when you say no, or take the chance. "" means nothing worth telling.
static func _turned_down(journey: Journey, id: String, home: Homestead) -> String:
	var luck := _luck(journey, "chance " + id)
	match id:
		"stream":
			if luck.randf() < 0.45:
				return "It holds the wagon up, and then it changes its mind. You get across, wet to the neck, and a sack goes down the river turning over and over. %d lb of food is lost." % journey.spoil(60.0)
			return "The water comes in over the tailgate, and everybody lifts their feet, and then you are up the other side, and laughing far too loudly."
		"strayed":
			if luck.randf() < 0.5:
				return "You are harnessing the others when it walks back into camp by itself, soaked, and stands in its usual place."
			journey.stock[journey.team()] = maxi(journey.team_pairs() - 1, 1)
			return "It does not come back. One of a pair is not much use alone, and you sell it at the next farm for less than it was worth." if journey.team_pairs() > 1 else "A farm boy leads it up the road to you at noon, and will not take anything for it but a ride."
		"company":
			journey.strain = maxf(journey.strain - 3.0, 0.0)
			return "The stew is squirrel, and it is good. They are going to an uncle in Kentucky who does not know it yet."
		"apples":
			journey.strain += 3.0
			return "The road finds every stone there is, and so does he. By the next evening he is only quiet. He does not look at an apple again until Christmas."
		"inn":
			journey.strain += 3.0
			return "The barn keeps off some of the wind. Nobody sleeps much."
		"stroud":
			return "\"No, I can see that,\" he says, and puts his hat back on. \"Good luck to you.\"\n\nHe means it. That is the part you go on thinking about."
		"kesslers":
			return "\"Ja,\" says Mr. Kessler. \"Good luck also to you.\" The boy on the trunk watches you all the way to the bend."
		"drover":
			_spend(journey, home, 1.0)
			return "It takes them an hour. You learn a good deal about grass."
		"sickness":
			return "He nods as if that was what he had expected, and starts to run again, the other way."
		"raising":
			return "\"Well. Another time,\" he says. You can hear the hammering from here, all day."
		"preacher":
			return "\"Then I shall pray for more, and for both of us,\" he says, quite cheerfully, and climbs back up onto the mule."
	return ""


static func _spend(journey: Journey, home: Homestead, hours: float) -> void:
	if home != null:
		home.hour += hours
	else:
		journey.hours += int(hours)


## Everyone's spirits, and with them their health.
static func _cheer(journey: Journey, home: Homestead, much: float) -> void:
	for who in home.health.size():
		if not journey.lost.has(who):
			home.health[who] = minf(home.health[who] + much, 100.0)


## Everyone you were good to in Salem has a line in it.
static func _letter(journey: Journey) -> String:
	var lines: Array[String] = []
	for one: Array in [
		["harlan", "\"Trade is slow. The hat is still on the nail. T. Harlan.\""],
		["dinah", "\"Dinah says to tell you two hundred and thirty, and that you will know. H. Crane, writing for her.\"" if Errands.has_done(journey, "word_back") else "\"Dinah says are you eating. H. Crane, writing for her.\""],
		["ned", ""],
		["tuck", "\"The ox is well and has learned nothing. A. Tuck.\" Under it, much larger: \"BUTTON HAD PUPPYS. HE IS A GIRL. Patsy.\""],
		["pell", "\"Boil the water. Pell.\""],
		["marsh", "\"I have had only four letters this month about Mr. Vance. E. Marsh.\""],
		["rusk", "There is no message from Mr. Rusk, but there is a small iron hook in the parcel, very slightly crooked."],
		["fry", "\"My chest is much better and I still do not know who it was. A. Fry.\""],
		["crane", "\"Your bed is let to a man who snores. We would sooner have you. H. Crane.\""],
	]:
		if Folk.regard(journey, one[0]) > 0 and one[1] != "" and lines.size() < 5:
			lines.append(one[1])
	if lines.is_empty():
		lines.append("\"We talk of you. Write, and say if you are well.\"")
	return "\n\n".join(lines) + "\n\nIn the parcel are five pounds of coffee and a packet of garden seed."
