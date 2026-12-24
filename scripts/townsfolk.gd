class_name Townsfolk
extends RefCounted
## Who lives in each town, where they are at each hour, and what they talk about.
## All of them are invented. docs/history.md says what their stories rest on.

const WHITE := Color(0.74, 0.72, 0.66)

## Somewhere a person can be. Indoors: room, at (across and back from the middle
## of the floor) and way, the points to pass on the way in from the door.
## Outdoors: road (along it, aside), with lift where they stand on a raised floor.
## home is a house nobody can enter: they go in at its door and are out of sight.
## Any place can say which way they turn, what they are doing and holding.
const PLACES := {
	"salem": {
		"counter": {"room": "store", "at": Vector2(-0.7, -3.3), "way": [Vector2(2.4, 1.2), Vector2(3.1, -1.6), Vector2(3.1, -3.2)]},
		"scales": {"room": "store", "at": Vector2(-2.3, -3.3), "way": [Vector2(2.4, 1.2), Vector2(3.1, -1.6), Vector2(3.1, -3.2)]},
		"shelves": {"room": "store", "at": Vector2(1.5, -3.35), "way": [Vector2(2.4, 1.2), Vector2(3.1, -1.6), Vector2(3.1, -3.2)], "turn": PI},
		"store_floor": {"room": "store", "at": Vector2(1.7, -0.9), "way": [Vector2(1.0, 2.4)], "turn": 2.6},
		"store_floor_2": {"room": "store", "at": Vector2(0.2, -0.7), "way": [Vector2(0.4, 2.4)], "turn": 2.2},
		"desk": {"room": "office", "at": Vector2(0.8, -1.85), "way": [Vector2(0.8, 0.5)]},
		"sickbed": {"room": "office", "at": Vector2(-1.55, 0.9), "way": [], "turn": -PI / 2.0},
		"stable": {"room": "stable", "at": Vector2(0.6, 0.6), "way": [Vector2(0.4, 3.0)]},
		"stall": {"room": "stable", "at": Vector2(1.55, -1.4), "way": [Vector2(0.4, 3.0), Vector2(1.4, 0.6)], "turn": PI, "doing": "pump"},
		"bar": {"room": "tavern", "at": Vector2(-4.7, -2.8), "way": [Vector2(-1.6, 0.4), Vector2(-2.3, -2.55)]},
		"bar_end": {"room": "tavern", "at": Vector2(-3.5, -2.8), "way": [Vector2(-1.6, 0.4), Vector2(-2.3, -2.55)]},
		"bar_front": {"room": "tavern", "at": Vector2(-4.2, -1.2), "way": [Vector2(-1.2, 0.6)], "turn": PI, "holding": "mug"},
		"bar_front_2": {"room": "tavern", "at": Vector2(-5.3, -1.1), "way": [Vector2(-1.2, 0.6)], "turn": PI + 0.3, "holding": "mug"},
		"hearthside": {"room": "tavern", "at": Vector2(5.8, 0.1), "way": [Vector2(0.9, 0.3)], "turn": PI / 2.0},
		"seat_1": {"room": "tavern", "at": Vector2(2.1, -2.50), "way": [Vector2(0.8, 0.0), Vector2(0.9, -2.50)], "doing": "sit"},
		"seat_2": {"room": "tavern", "at": Vector2(2.3, -1.30), "way": [Vector2(0.9, 0.2), Vector2(1.2, -1.1)], "turn": PI, "doing": "sit"},
		"seat_3": {"room": "tavern", "at": Vector2(-3.4, 1.60), "way": [Vector2(-1.2, 0.8)], "doing": "sit"},
		"fiddler": {"room": "tavern", "at": Vector2(5.2, -0.4), "way": [Vector2(0.9, 0.3)], "turn": -0.9, "doing": "fiddle", "holding": "fiddle"},
		"tavern_floor": {"room": "tavern", "at": Vector2(0.4, 0.9), "way": [], "turn": 1.0},
		"tavern_floor_2": {"room": "tavern", "at": Vector2(1.5, 0.7), "way": [], "turn": -1.6},
		"court": {"room": "court", "at": Vector2(-1.6, -2.78), "way": [Vector2(0.0, 2.4), Vector2(0.0, -1.2), Vector2(0.0, -2.78)]},
		"court_books": {"room": "court", "at": Vector2(-4.6, -4.2), "way": [Vector2(0.0, 2.4), Vector2(0.0, -1.2), Vector2(-3.0, -1.0), Vector2(-3.6, -4.0)], "turn": PI},
		"court_rail": {"room": "court", "at": Vector2(0.55, -0.6), "way": [Vector2(0.0, 2.4)], "turn": PI + 0.5},
		"anvil": {"room": "smithy", "at": Vector2(0.6, -2.35), "way": [Vector2(-0.4, 0.4), Vector2(-0.45, -2.2)], "doing": "hammer"},
		"bellows": {"room": "smithy", "at": Vector2(2.2, -0.6), "way": [Vector2(0.6, 0.6)], "turn": PI / 2.0, "doing": "pump"},
		"smithy_front": {"road": Vector2(-1.4, -6.6), "turn": 0.5},
		"bench": {"road": Vector2(46.2, -6.15), "doing": "sit"},
		"beside_bench": {"road": Vector2(44.2, -5.8), "turn": -0.6},
		"woodyard": {"road": Vector2(50.8, -8.6), "turn": -0.9, "doing": "sweep", "holding": "broom"},
		"tavern_step": {"road": Vector2(37.2, -6.2), "turn": 0.3, "doing": "sweep", "holding": "broom"},
		"street_a": {"road": Vector2(27.0, -5.6), "turn": 0.9, "doing": "talk"},
		"street_b": {"road": Vector2(25.7, -5.2), "turn": -1.5, "doing": "talk"},
		"court_front": {"road": Vector2(5.6, 5.4), "turn": 0.4},
		"store_front": {"road": Vector2(33.6, 5.4), "turn": -0.5},
		"wagon_yard": {"road": Vector2(-38.0, -7.0), "turn": PI * 0.8},
		"signpost": {"road": Vector2(-72.0, 5.4), "turn": 0.3},
		"play_1": {"road": Vector2(8.0, -5.2)}, "play_2": {"road": Vector2(-16.0, -5.0)}, "play_3": {"road": Vector2(24.0, 4.6)},
		"play_4": {"road": Vector2(-30.0, 5.0)}, "play_5": {"road": Vector2(48.0, 4.4)},
		"home_poole": {"home": Vector2(56.0, 8.5)}, "home_rusk": {"home": Vector2(-27.0, 8.5)}, "home_marsh": {"home": Vector2(-49.0, 9.5)},
		"home_fry": {"home": Vector2(60.0, -9.0)}, "home_pell": {"home": Vector2(18.0, -9.5)}, "home_tuck": {"home": Vector2(-68.0, -10.5)},
	},
	"clifton_forge": {
		"scale_house": {"road": Vector2(-4.0, -5.2), "holding": "letter"},
		"furnace_shed": {"road": Vector2(-8.6, -11.4), "turn": PI},
		"trip_hammer": {"road": Vector2(-23.0, 15.2), "base": Vector2(-22.0, 16.5), "lift": 0.17, "turn": PI * 0.75, "doing": "hammer"},
		"forge_edge": {"road": Vector2(-15.5, 9.6)},
		"water": {"road": Vector2(-31.0, 13.0), "turn": PI},
		"charcoal": {"road": Vector2(-26.0, -8.0), "turn": 0.6, "doing": "pump"},
		"charcoal_2": {"road": Vector2(-14.5, -9.6), "turn": 2.6, "holding": "sack"},
		"parlor": {"room": "home", "at": Vector2(1.9, -1.2), "way": [Vector2(0.3, 1.0)]},
		"parlor_2": {"room": "home", "at": Vector2(2.9, 0.9), "way": [Vector2(0.5, 1.0)], "turn": 1.0},
		"williamson_gate": {"road": Vector2(54.0, -4.9), "turn": 0.4},
		"wash_yard": {"road": Vector2(53.6, -9.0), "turn": 0.9, "doing": "pump"},
		"turnpike_a": {"road": Vector2(30.0, -5.2), "turn": 0.7, "doing": "talk"},
		"turnpike_b": {"road": Vector2(28.8, -4.8), "turn": -1.4, "doing": "talk"},
		"hitching": {"road": Vector2(18.0, -6.6), "turn": PI * 0.9},
		"play_1": {"road": Vector2(48.0, -4.6)}, "play_2": {"road": Vector2(22.0, -4.4)}, "play_3": {"road": Vector2(36.0, 5.0)}, "play_4": {"road": Vector2(4.0, -4.6)},
		"far_path": {"road": Vector2(33.0, 51.5), "turn": 0.5}, "far_garden": {"road": Vector2(50.0, 51.0), "turn": -0.5, "doing": "sweep", "holding": "broom"},
		"home_byrd": {"home": Vector2(40.0, -8.5)}, "home_teague": {"home": Vector2(46.0, 7.0)}, "home_hands": {"home": Vector2(-48.0, -8.5)},
		"home_hands_2": {"home": Vector2(-61.0, -8.5)}, "home_smith": {"home": Vector2(58.0, 53.0)},
	},
}

## Everyone. day lists [from this hour, the places they go between then].
## name is what you call them, and role what you see before you know it.
## A topic is [what it is called, your question, their answer], and may end with
## the topic that has to come first, one of their own or "someone:theirs".
const FOLK := {
	"harlan": {
		"town": "salem", "name": "Mr. Harlan", "role": "the storekeeper", "trade": "store", "trade_room": "store", "trade_word": "Trade at the store",
		"look": {"coat": Color("3a3f4a"), "vest": Color("6a3f36"), "apron": WHITE, "sleeves": true, "hair": Color("5a3a22")},
		"day": [[0.0, ["home_poole"]], [7.0, ["counter", "scales", "shelves"]], [17.4, ["seat_1"]]],
		"first": "\"Tobias Harlan. It says Williams over the door because Mr. Williams owns it, and I only stand behind the counter for ten hours a day.\n\nYou have the look of somebody with a wagon to fill.\"",
		"hello": ["\"{you}. What are we short of?\"", "\"Back again, {you}. Mind the flour sacks.\"", "\"Morning or evening, I lose track in here. What will it be, {you}?\""],
		"topics": [
			["outfit", "What do people forget to buy?", "\"Salt. Every one of them. They buy powder for the deer and nothing to keep the deer with.\n\nAnd a spare wheel. Alleghany Mountain breaks one wagon in ten, and there is no wheelwright on it.\""],
			["leaving", "Have you never wanted to go yourself?", "\"I sell to those that go. In nine years I have had four letters back. Two were happy.\n\nMy brother Will went out in forty-three. He was going to write when he found the place. I expect he is still looking.\""],
			["will", "Tell me about your brother.", "\"Will could not pass a hill without wanting to see over it. Our mother said he was born with one boot on.\n\nIf you ever meet a William Harlan with a scar through his eyebrow, tell him the hat he left is still on the nail.\"", "leaving"],
		],
		"work": ["parcels"],
	},
	"pell": {
		"town": "salem", "name": "Dr. Pell", "role": "the physician", "trade": "doctor", "trade_room": "office", "trade_word": "Buy medicine",
		"look": {"coat": Color("1f2226"), "vest": Color("4a4a42"), "hair": Color("8a8580"), "beard": true},
		"day": [[0.0, ["home_pell"]], [7.5, ["desk", "sickbed"]], [12.5, ["street_b", "court_front"]], [13.6, ["desk", "sickbed"]], [17.3, ["seat_3"]]],
		"first": "\"Josiah Pell. I set bones, draw teeth, and tell people to boil their water. They thank me for the first two.\"",
		"hello": ["\"{you}. Nobody ill, I hope?\"", "\"You look sound enough, {you}. Sit if you like.\"", "\"Come in out of the air, {you}.\""],
		"topics": [
			["cholera", "Is there cholera on the roads?", "\"There has been all year. Richmond had it, and the river towns out west have it worse. It takes a strong man between breakfast and supper.\n\nI do not know what carries it. I only notice that the families who drink from a clean spring bury fewer.\""],
			["quinine", "What should I carry with me?", "\"Quinine for the ague, if you settle by still water. Laudanum for the flux, a few drops and no more.\n\nFor lung fever I have nothing in a bottle. Keep them warm, and keep them in bed. That is all any of us know.\""],
			["wife", "You keep a woman's bonnet on that hook.", "\"My wife's. It was a fever, six years ago this month. I had every book on it, and I read them all that week.\n\nIt keeps me humble, that bonnet.\"", "cholera"],
		],
		"work": ["herbs"],
	},
	"tuck": {
		"town": "salem", "name": "Mr. Tuck", "role": "the liveryman", "trade": "livery", "trade_room": "stable", "trade_word": "Trade at the livery stable",
		"look": {"coat": Color("6a4a2e"), "hat": Color("8c7650"), "legs": Color("4a4238"), "arms": "hip", "beard": true, "hair": Color("7a4a26")},
		"day": [[0.0, ["home_tuck"]], [6.5, ["stable", "stall"]], [12.0, ["wagon_yard", "stable", "stall"]], [17.8, ["home_tuck"]]],
		"first": "\"Amos Tuck. If it has four legs I have fed it, and if it has bad manners I have been bitten by it.\n\nOxen or horses, tell me true what you mean to haul and I will tell you true what will haul it.\"",
		"hello": ["\"{you}! Come to see your animals, or me? The animals are better company.\"", "\"Watch the gray, {you}. She is in a mood.\"", "\"Still here, {you}? The grass is not getting any longer.\""],
		"topics": [
			["oxen", "Oxen or horses?", "\"Oxen, if you are asking what I would do. They eat grass and they do not hurry, and nobody will steal one.\n\nHorses get you there sooner and want a sack of grain every other day. Come up short of grain on the road and you will be the one pulling.\""],
			["patsy", "Is that your girl I see running about?", "\"Patsy. Eleven, and has not walked anywhere since she learned to run. Her mother died when she was small, so the stable raised her.\n\nShe can back a four-horse team. I could not do that at twenty.\""],
			["railroad", "What will you do when the railroad comes?", "\"If it comes. They have the charter for it, Lynchburg to the Tennessee line. Men with chains and flags have been through already.\n\nMr. Vance says it will make us rich. I notice nobody has said what it will make a man who rents out horses.\"", "oxen"],
		],
		"work": ["stray"],
	},
	"crane": {
		"town": "salem", "name": "Mrs. Crane", "role": "the tavern keeper", "bed": true,
		"look": {"woman": true, "coat": Color("5c3340"), "apron": WHITE, "hair": Color("6a3a20")},
		"day": [[0.0, ["bar", "bar_end"]], [10.8, ["bar", "bar_end", "tavern_step"]], [12.0, ["bar", "bar_end"]]],
		"first": "\"Hester Crane. The house is mine, whatever you may hear, and I have run it alone since Mr. Crane walked out to look at a horse.\n\nTwo roads out of here, and folk ask me about both. So go on, ask.\"",
		"hello": ["\"There you are, {you}. Sit down before somebody else does.\"", "\"{you}. Hungry, or only curious?\"", "\"Mind the step, {you}. It has had two drovers this week.\""],
		"topics": [
			["west", "What is the road west like?", "\"The Great Road. Over Alleghany Mountain to Christiansburg, then the New River. Three or four days with a loaded wagon.\n\nThere is a toll bridge at Ingles's. Some would rather drown than pay it, and now and then one does.\""],
			["north", "What is up north?", "\"Clifton Forge, by way of Fincastle, on the Jackson River. Four days. They make iron and grow nothing, so they pay well for flour and bacon.\n\nEither way, carry two sacks of flour for each grown person if you mean to eat until spring.\""],
			["crane", "What became of Mr. Crane?", "\"The horse was in Kentucky, it turned out. So was a Miss Dabney.\n\nHe wrote once to ask if he had left his good razor. I told him yes. I shave the pig with it.\"", "west"],
		],
		"work": ["wood"],
	},
	"dinah": {
		"town": "salem", "name": "Dinah", "role": "the cook",
		"look": {"woman": true, "skin": Color(0.38, 0.24, 0.17), "coat": Color("4d5a63"), "apron": Color("cfc6b0"), "hat": Color("b9a88a"), "hair": Color("15110f")},
		"day": [[0.0, ["hearthside"]], [9.8, ["hearthside", "woodyard"]], [11.4, ["hearthside"]], [14.5, ["hearthside", "woodyard"]], [16.4, ["hearthside", "tavern_floor"]]],
		"first": "\"They call me Dinah. I cook here. Mrs. Crane hires me by the year from the man who owns me, out toward Big Lick.\n\nIf the bread is good, that was me. If it is burnt, I was made to talk to somebody.\"\n\nShe says it lightly, and does not look up to see how you take it.",
		"hello": ["\"{you}. There is a heel of bread there, if you are quick.\"", "She nods to you and goes on kneading. \"{you}.\"", "\"You are still among us, {you}. Good.\""],
		"topics": [
			["bread", "It is good bread.", "\"It is my grandmother's. She baked for a house on the James with eleven chimneys, and never once sat down in it.\n\nYou keep the sponge warm by the bricks overnight. That is the whole secret, and I have told you for nothing.\""],
			["family", "Do you have family here?", "She looks at the door before she answers.\n\n\"My husband is Ned Carter. He is a hammerman, hired to the ironworks at Clifton Forge. Fifty miles. He gets leave at Christmas, if they give it.\n\nIt is a marriage. It is only that the law does not write it down.\""],
			["free", "What would you do, if you could choose?", "\"If.\" She turns that over like something at market.\n\n\"A stove of my own, and a door with the bolt on my side. Ned is putting by his overwork money. He has a figure in his head. The man who owns him has another one, and it keeps moving.\"", "family"],
		],
		"work": ["word"],
	},
	"marsh": {
		"town": "salem", "name": "Mr. Marsh", "role": "the county clerk",
		"look": {"coat": Color("2b3038"), "vest": Color("7a7460"), "hair": Color("3a2c22")},
		"day": [[0.0, ["home_marsh"]], [8.0, ["court", "court_books"]], [12.0, ["court_front"]], [12.8, ["court", "court_books", "court_rail"]], [17.2, ["home_marsh"]]],
		"first": "\"Edwin Marsh, clerk of the county. Roanoke is eleven years old, cut from Botetourt in 1838, and every acre of it goes through this book.\n\nIf it is land you want, keep some money back. A good outfit will get you there, but it will not buy the ground.\"",
		"hello": ["\"{you}. Is it a deed, a will or a complaint?\"", "\"One moment, {you}. There. Ink waits for nobody.\"", "\"Good day, {you}. You are not on fire, so sit.\""],
		"topics": [
			["book", "What do you write in that book?", "\"Land, sold and willed. People, too. Near a third of this county is held in slavery, and I write their names in the same book as the horses.\n\nI used to tell myself that a clerk only copies.\" He squares the pages. \"I have a fair hand, so they keep me on.\""],
			["deeds", "How do I know a deed is good?", "\"It has a plat that matches the ground, two witnesses, and a seal. And the seller can take you there and walk you round it.\n\nIf a man will sell you land he cannot show you, he is not selling land.\""],
			["vance", "What do you make of Mr. Vance?", "He lowers his voice. \"I have recorded eleven deeds for that gentleman, and had nine letters from people who could not find the property.\n\nI cannot say more than that. I would like very much for you to notice how much I have said.\"", "deeds"],
		],
		"work": ["packet"],
	},
	"rusk": {
		"town": "salem", "name": "Mr. Rusk", "role": "the blacksmith",
		"look": {"sleeves": true, "coat": Color("5a4a3a"), "apron": Color("4a3323"), "hair": Color("1c1613"), "beard": true, "tall": 1.04, "works": true},
		"day": [[0.0, ["home_rusk"]], [6.8, ["anvil", "bellows", "anvil"]], [12.2, ["smithy_front"]], [12.9, ["anvil", "bellows", "anvil"]], [17.6, ["home_rusk"]]],
		"first": "\"Rusk.\" He finishes the heat before he says anything else.\n\n\"Gideon. If it is shoes, a day. If it is a tire, two. If it is talk, stand where the sparks don't go.\"",
		"hello": ["\"{you}.\" He nods at the fire. \"It is hot. That's my news.\"", "\"Stand there, {you}. No. There.\"", "\"{you}. Wheels holding?\""],
		"topics": [
			["tires", "How do I look after my wheels?", "\"Dry weather shrinks the wood, and the iron goes slack. Soak them. Stand the wagon in a creek overnight and the wheel swells up tight.\n\nA loose tire on a mountain is how people come to need me, and I am not on the mountain.\""],
			["willie", "Is the boy yours?", "\"Willie. He is nine. Wants to go for a soldier because old Lyle tells him stories.\n\nI gave him a hammer. He made a hook.\" There is a crooked iron hook on the wall, all by itself, where nothing is hung on it. \"That's it there.\""],
			["iron", "Where does your iron come from?", "\"Clifton Forge. Best bar in the valley. There is a hammerman up there named Carter who draws it so true I hardly have to touch it.\n\nHe puts a little cross stroke by the end. I look for it.\"", "tires"],
		],
		"work": ["bellows"],
	},
	"fry": {
		"town": "salem", "name": "Mrs. Fry", "role": "a woman in a shawl",
		"look": {"woman": true, "coat": Color("4f6272"), "hat": Color("d8d0bc"), "shawl": Color("7a4a44"), "hair": Color("7a736a")},
		"day": [[0.0, ["home_fry"]], [9.0, ["store_floor", "store_front"]], [10.6, ["street_a"]], [12.8, ["home_fry"]], [14.0, ["store_floor", "street_a"]], [16.8, ["home_fry"]]],
		"first": "\"You will be the {family} family, with the wagon. I am Agnes Fry. I had it from Harlan before you had your team unhitched.\n\nI do not gossip. I keep people informed.\"",
		"hello": ["\"{you}! Now, you did not hear this from me.\"", "\"I was just speaking of you, {you}. Kindly, I promise.\"", "\"{you}, you have caught me on my busy day.\""],
		"topics": [
			["poole", "Who is that you are always talking to?", "\"Lavinia Poole. We have been friends for thirty years, and we have not agreed once.\n\nShe thinks the railroad will bring cholera, and I think it will bring curtains.\""],
			["everyone", "Tell me who is who here.", "\"Rusk the smith is soft as butter, and will brain anyone who says it. Dr. Pell has not laughed since his wife passed. Old Enoch Lyle was at Craney Island in the war of 1812, or near it, or heard it.\n\nAnd do not buy anything from Cornelius Vance that you cannot carry away with you.\""],
			["sons", "Do you have children?", "\"Three boys, all gone west. Missouri, Texas, and one I am not sure of.\n\nI set their places on Sundays. It is foolish, and Lavinia tells me so, and then she comes and sits in one so it will not be empty.\"", "poole"],
		],
	},
	"poole": {
		"town": "salem", "name": "Mrs. Poole", "role": "a woman with a covered basket",
		"look": {"woman": true, "coat": Color("7a6a3c"), "shawl": Color("6b3a34"), "hair": Color("8a5a30")},
		"holding": "basket",
		"day": [[0.0, ["home_poole"]], [9.5, ["play_3", "court_front"]], [10.6, ["street_b"]], [12.4, ["store_floor_2"]], [14.0, ["street_b", "store_floor_2"]], [16.9, ["home_poole"]]],
		"first": "\"Lavinia Poole. If you have been talking to Agnes Fry, half of it is not so, and I would not care to say which half.\"",
		"hello": ["\"Good day to you, {you}. What did Agnes tell you?\"", "\"{you}. You are looking thin. Is there nobody cooking in that wagon?\"", "\"Oh, {you}. I had you gone by now.\""],
		"topics": [
			["railroad", "You do not care for the railroad?", "\"Steam and strangers. My cousin rode one at Petersburg and came home with a cinder in her eye and an opinion about oysters.\n\nThis is a good quiet town. People should want less.\""],
			["home", "What would you look for in a home?", "\"Neighbors. Good soil will feed you, but it will not sit up with you when a child has the croup.\n\nFind a place with a chimney smoking somewhere in sight. The rest you can build.\""],
			["agnes", "You are fond of Mrs. Fry.", "\"I am nothing of the kind.\" She moves the basket to her other arm.\n\n\"She has a bad chest in winter, and she will not see Pell about it. If you were to mention it to him, I would not know how he heard.\"", "home"],
		],
	},
	"vance": {
		"town": "salem", "name": "Mr. Vance", "role": "a man in a tall hat",
		"look": {"coat": Color("2e2a33"), "hat": Color("1b1a1a"), "hat_style": "top", "vest": Color("7d6a3c"), "arms": "hip", "hair": Color("5a4a3c")},
		"day": [[0.0, ["bar_front"]], [9.0, ["court_front", "store_front"]], [12.0, ["bar_front"]], [13.5, ["court_front", "wagon_yard", "signpost"]], [16.5, ["bar_front"]]],
		"first": "\"Cornelius Vance, land and railroad scrip. And you, if I may say so, are a person with a wagon and no address.\n\nI meet a good many. I like to think I have helped some of them.\"",
		"hello": ["\"{you}! The very person.\"", "\"Ah, {you}. Have you given any thought to your future?\"", "\"You are looking prosperous, {you}. Let us see if we can improve on it.\""],
		"topics": [
			["offer", "What are you selling?", "\"Forty acres past the New River. Black soil, sweet water, and a view. I have the deed here in my coat, signed and sealed.\n\nThe owner has gone to California in a hurry, as they all have, and will take fifteen dollars. Fifteen! You will pay ten times that to anyone who makes you look at it first.\""],
			["gold", "Have you not gone to California yourself?", "\"My dear friend, there is no money in digging. There is money in people who are about to dig.\n\nThey need land to come back to, and a man to hold the paper.\""],
		],
	},
	"lyle": {
		"town": "salem", "name": "Mr. Lyle", "role": "an old man on the bench",
		"look": {"coat": Color("4a5240"), "hat": Color("4c4034"), "beard": true, "hair": Color("9a938a")},
		"day": [[0.0, ["seat_2"]], [8.5, ["bench"]], [12.6, ["seat_2"]], [14.0, ["bench"]], [16.8, ["seat_2"]]],
		"first": "\"Sit, sit. Enoch Lyle. I was at Craney Island in the year thirteen, when the British came in on barges and we sent them off again.\n\nI have been sitting down more or less ever since. I earned it.\"",
		"hello": ["\"{you}. Did I tell you about Craney Island?\"", "\"Best seat in Salem, {you}. The whole world goes by, and most of it owes me money.\"", "\"There you are. I had begun to think you had gone and found it, whatever it is.\""],
		"topics": [
			["island", "Tell me about Craney Island.", "\"Fog, and then no fog, and there they were. I was twenty. I loaded for a sailor with one ear, and I remember thinking his hands were very steady, and that mine should be.\n\nNobody ever asks what I was thinking. They ask how many I shot. I shot a barge.\""],
			["road", "You must have seen a lot of wagons go by.", "\"I have watched them go down this street for forty years. They all sit up very straight, going out.\n\nIf you want my advice, the ones that did well were not the strong ones or the rich ones. They were the ones that stopped to help somebody. It comes back round. The road is not as long as it looks.\""],
			["home", "Did you never want to go?", "\"Once. I got as far as the top of Alleghany, looked at it all laid out in front of me, and thought: well, that is very fine. And I was home by Thursday.\n\nThat is worth knowing about yourself. Took me a wagon and four days to find it out.\"", "road"],
		],
	},
	"ketch": {
		"town": "salem", "name": "Silas Ketch", "role": "a drover with a fiddle case",
		"look": {"coat": Color("5f4c3c"), "vest": Color("8a7a48"), "hair": Color("a5793f"), "arms": "hip"},
		"day": [[0.0, ["seat_1"]], [9.0, ["tavern_floor_2"]], [11.0, ["wagon_yard", "stable"]], [14.5, ["tavern_floor_2", "beside_bench"]], [16.6, ["fiddler"]]],
		"first": "\"Silas Ketch. I walk hogs to Lynchburg and I walk home again. The hogs only do the one way.\n\nEvenings I play for my supper. Mrs. Crane says it is a fair trade, so I must be underpaid.\"",
		"hello": ["\"{you}! Got any requests? I know nine tunes, and one of them well.\"", "\"Evening, morning, whichever it is, {you}.\"", "\"Feet up, {you}. That is my whole philosophy.\""],
		"topics": [
			["river", "Have you come over the New River lately?", "{river}"],
			["hogs", "How do you walk a hog to Lynchburg?", "\"You do not. You walk behind it and agree with it. Eight miles is a good day. A turkey is worse, a turkey will go to bed in a tree at four o'clock, and there is your whole day.\n\nI once lost three hundred turkeys to one covered bridge. They thought it was night.\""],
			["tune", "Where did you learn the fiddle?", "\"From a man named Jubal, up at the ironworks. He burns charcoal, and there is nothing to do by a charcoal pit for ten days but stay awake.\n\nHe plays it better than I do. I have the fiddle, is all.\"", "hogs"],
		],
	},
	"patsy": {
		"town": "salem", "name": "Patsy", "role": "a girl in a hurry", "pace": 2.5, "dog": true,
		"look": {"woman": true, "coat": Color("8a5a4a"), "hair": Color("7a4a26"), "tall": 0.76, "head": 1.18, "arms": "down"},
		"day": [[0.0, ["home_tuck"]], [7.5, ["play_2", "wagon_yard", "play_4", "play_1"]], [12.5, ["stable"]], [13.0, ["play_1", "play_3", "play_5", "play_2", "smithy_front"]], [17.0, ["home_tuck"]]],
		"first": "\"I'm Patsy Tuck, and this is Button. He's a good dog. He bit the preacher, but only the one time.\n\nIs that your wagon? Can I see in it?\"",
		"hello": ["\"Button remembers you, {you}!\"", "\"I can't stop. I'm being chased.\" Nobody is chasing her.", "\"{you}! Did you see where Willie went?\""],
		"topics": [
			["button", "Is Button a good dog?", "\"He's the best one. He can find anything. He found a whole ham.\n\nIt wasn't lost, though. That was the trouble.\""],
			["west", "Would you like to go west?", "\"I'd go today. I can drive four horses, and I'm not scared of anything but geese.\n\nPa would be lonesome, though. He talks to the horses, and they don't say much.\""],
		],
	},
	"willie": {
		"town": "salem", "name": "Willie", "role": "a boy with a stick", "pace": 2.2,
		"look": {"coat": Color("6a6248"), "sleeves": true, "hair": Color("1c1613"), "tall": 0.70, "head": 1.22},
		"day": [[0.0, ["home_rusk"]], [8.0, ["beside_bench"]], [10.4, ["play_1", "play_4", "smithy_front"]], [13.4, ["play_4", "play_1", "play_3"]], [15.2, ["beside_bench"]], [17.0, ["home_rusk"]]],
		"first": "\"Halt! Who goes there?\"\n\nHe lowers the stick. \"You have to say friend. It's all right. I'm Willie. I'm nine.\"",
		"hello": ["\"Halt! Oh. It's you.\"", "\"Mr. Lyle says I hold my musket better than he did.\"", "\"Patsy cheats. She has a dog.\""],
		"topics": [
			["soldier", "Friend.", "\"Pass, friend.\n\nMr. Lyle says there's not going to be any more wars, because everybody's going to be too busy. I hope he's wrong.\""],
			["hook", "I saw the hook you made.", "He goes red to the ears.\n\n\"Pa put it up on the wall? By itself?\" He thinks about it. \"It's crooked. I could make a better one now.\"", "rusk:willie"],
		],
	},
	"teague": {
		"town": "clifton_forge", "name": "Mr. Teague", "role": "the ironworks clerk", "trade": "forge", "trade_room": "", "trade_word": "Trade with the ironworks",
		"look": {"coat": Color("2f3a33"), "hat": Color("2a221c"), "beard": true, "arms": "hip"},
		"day": [[0.0, ["scale_house"]], [11.5, ["scale_house", "furnace_shed"]], [13.0, ["scale_house"]], [15.5, ["scale_house", "furnace_shed"]], [16.4, ["scale_house"]]],
		"first": "\"Abner Teague. I keep the books for the ironworks: iron out, flour in, and never enough of either.\n\nWe feed a good many hands and grow nothing. I buy flour and bacon at mountain prices.\"",
		"hello": ["\"{you}. Have you brought me anything to eat?\"", "\"Mind the cinders, {you}. What can I weigh for you?\"", "\"{you}. I am eleven pounds out, and I cannot find them.\""],
		"topics": [
			["furnace", "How does the furnace work?", "\"Ore, limestone and charcoal in at the top, day and night, and iron out at the bottom twice a day. She was built in forty-six. Thirty-four feet square at the foot.\n\nShe eats an acre of woods a day. You will have noticed the hills.\""],
			["hands", "Who does the work here?", "\"Some hired for wages. Most hired from their owners, by the year. I enter what is paid, and to whom.\" He shuts the ledger. \"It is not always the man who did the work.\n\nThere is a page for overwork, though. What they make past the task is theirs. I am careful with that page.\""],
			["dogs", "What are those bars stacked in the shed?", "\"Pig iron. They run it into channels in the sand, one long and a row of short ones off it, and somebody thought it looked like a sow with her litter.\n\nThen it goes to the hammer. A pig is a hundred pounds and has nowhere to hold it.\"", "furnace"],
		],
		"work": ["pigs"],
	},
	"ned": {
		"town": "clifton_forge", "name": "Ned Carter", "role": "the hammerman",
		"look": {"skin": Color(0.38, 0.24, 0.17), "coat": Color("b7a98c"), "apron": Color("4a3323"), "sleeves": true, "curly": true, "hair": Color("15110f")},
		"day": [[0.0, ["home_hands"]], [6.5, ["trip_hammer"]], [9.8, ["trip_hammer", "forge_edge", "water"]], [12.2, ["forge_edge"]], [13.0, ["trip_hammer", "water", "trip_hammer"]], [17.8, ["home_hands"]]],
		"first": "\"Ned Carter. Pig iron goes in the fire, and I work it under the hammer until it is bar. It takes years to learn, and about a minute to spoil.\n\nI do not belong to the forge. The man who owns me hires me out here by the year, and the hire money goes to him.\"",
		"hello": ["\"{you}.\" He wipes his hands. \"Still looking?\"", "\"You are just in time, {you}. I needed a reason to stand up straight.\"", "\"{you}. Come round this side. It spits.\""],
		"topics": [
			["overwork", "Is none of it yours?", "\"When I make iron past my task, that is overwork, and that pay is mine. Teague writes it down, and he writes it straight.\n\nI am putting it by. I know the figure I need. I say it to myself with the hammer. It keeps good time.\""],
			["mark", "I hear you put a mark on your iron.", "He is quiet, and then he nearly smiles. \"Who told you that? Rusk?\n\nA man likes to know that somebody can tell. They sell the iron with the company's name on it. The cross stroke is so there is one thing in the book that is right.\"", "rusk:iron"],
			["place", "What would you want, in a place of your own?", "\"Water on it. A south wall. A door she could shut.\n\nYou are going looking for that, and you may find it. I do not say that hard. I would like somebody to. Look at it well when you do.\"", "overwork"],
		],
		"work": ["word_back"],
	},
	"jubal": {
		"town": "clifton_forge", "name": "Jubal", "role": "the charcoal burner",
		"look": {"skin": Color(0.38, 0.24, 0.17), "coat": Color("8a7a60"), "sleeves": true, "curly": true, "hair": Color("6e6a64"), "hat": Color("5a4a34")},
		"day": [[0.0, ["home_hands_2"]], [6.0, ["charcoal", "charcoal_2"]], [12.2, ["charcoal"]], [13.0, ["charcoal", "charcoal_2"]], [18.0, ["home_hands_2"]]],
		"first": "\"Jubal. Charcoal. You can tell by looking.\n\nThey do not own me, before you wonder. I have my paper. I carry it every day, and every day somebody asks to see it.\"",
		"hello": ["\"{you}. Stand upwind.\"", "\"Slow fire today, {you}. Slow is good.\"", "\"{you}. You did not bring a fiddle, did you?\""],
		"topics": [
			["pit", "How do you make charcoal?", "\"Stack your wood in a ring, thirty cords, and cover it with leaves and dirt. Light it down the middle. Then for ten days you let it want to burn, and you do not let it.\n\nYou sleep on a one-legged stool. If you doze, you fall over. That is what it is for.\""],
			["paper", "How did you come by your paper?", "\"My mother bought me. Eleven years of washing. I was twenty-six, and she counted it out in half dimes.\n\nThe law says a freed man should leave Virginia inside a year. The county has to give me leave to stay in the place I was born. So I am very quiet, and very useful, and I burn good coal.\""],
			["fiddle", "Silas Ketch says you taught him the fiddle.", "\"Is that what he calls it? Taught.\" He laughs until he coughs.\n\n\"Tell him the left hand is for the notes. The right hand is for the people. He has been playing to his left hand for six years.\"", "ketch:tune"],
		],
	},
	"williamson": {
		"town": "clifton_forge", "name": "Mr. Williamson", "role": "a gray-bearded man", "land": true,
		"look": {"coat": Color("54412f"), "vest": Color("6f6a4c"), "hair": Color("9a938a"), "beard": true},
		"day": [[0.0, ["parlor"]], [13.0, ["parlor", "williamson_gate"]], [15.0, ["parlor"]]],
		"first": "\"Williamson. There is no town to speak of. There is my family, a few houses on both banks, the turnpike and the river through the middle.\n\nIt is a quiet place, and I have thought so for some years. But a road and a river and iron, all in one valley? Something will come of that.\"",
		"hello": ["\"{you}. Come in. The fire is free.\"", "\"Good day, {you}. How do you like our hills?\"", "\"{you}. I was just looking at the river. It is a habit.\""],
		"topics": [
			["west", "Where does the turnpike go?", "\"Covington, and then over the mountains to the Ohio. Two weeks with a good team. I went once, to see it.\n\nIt was a very large river. I came home and looked at mine, and I had no complaint.\""],
			["rock", "What is that pale rock across the water?", "\"The Lord bent it, or something did. It stands up out of the woods like the ribs of a boat.\n\nMy father used to tell the weather by it. When you cannot see the top, it is raining. When you can see the top, it is going to.\""],
			["settle", "Is this a good place to live?", "\"The bottom land is rich, the winters are long, and the forge makes a noise. You get so you cannot sleep without it.\n\nI will not sell to everybody. I would sell to somebody who meant to stay.\"", "west"],
		],
	},
	"martha_w": {
		"town": "clifton_forge", "name": "Mrs. Williamson", "role": "a woman in a green dress",
		"look": {"woman": true, "coat": Color("4a5a4c"), "apron": WHITE, "hair": Color("7a736a")},
		"day": [[0.0, ["parlor_2"]], [9.5, ["parlor_2", "wash_yard"]], [12.0, ["parlor_2"]], [13.8, ["turnpike_a"]], [15.4, ["parlor_2", "wash_yard"]], [17.0, ["parlor_2"]]],
		"first": "\"You have come up from Salem with children in that wagon? Sit. No, sit. You will take something hot.\n\nI am Mrs. Williamson. Forgive the state of the floor. There is a forge down the road.\"",
		"hello": ["\"{you}! Have you eaten?\"", "\"Wipe your feet, {you}, and then tell me everything.\"", "\"How are the children, {you}?\""],
		"topics": [
			["smith", "Who lives across the river?", "\"Old Mrs. Smith. Her people and ours have been on this river since before there was a road to it. She is eighty-one, and she will not move in with anyone.\n\nShe says the bridge is too far to walk for company she does not care for. That is meant for my husband.\""],
			["women", "Are there many women here?", "\"Seven, if you count both banks. We sew on Thursdays. You would think seven women could not find much to say, and you would be wrong.\n\nIf you settled on the flat, there would be eight.\""],
		],
		"work": ["basket"],
	},
	"byrd": {
		"town": "clifton_forge", "name": "Caleb Byrd", "role": "a wagoner",
		"look": {"coat": Color("5a4636"), "hat": Color("7a6544"), "sleeves": true, "beard": true, "hair": Color("6b4526")},
		"day": [[0.0, ["home_byrd"]], [7.0, ["hitching", "turnpike_b", "play_2"]], [13.6, ["turnpike_b"]], [15.4, ["hitching", "turnpike_b"]], [17.8, ["home_byrd"]]],
		"first": "\"Caleb Byrd. I haul bar iron to Buchanan and flour back. If you came up by Fincastle, you have been in my ruts.\"",
		"hello": ["\"{you}. How is she rolling?\"", "\"Road's dry, {you}. Enjoy it.\"", "\"Still here, {you}? I have been to Buchanan and back.\""],
		"topics": [
			["road", "What is the road like in winter?", "\"There isn't one. There is mud with ice on it, and then there is ice with mud on it.\n\nIf you are going to be somewhere for the winter, be there by the first of December, with your wood cut.\""],
			["load", "How do you get a heavy load up a mountain?", "\"Stop before they are tired, not after. Any fool can rest a team that has quit.\n\nAnd if she starts to roll, forget the team. Go for the wheel, with a rock. I have seen a man go for the bridles. I helped carry him.\""],
		],
	},
	"smith": {
		"town": "clifton_forge", "name": "Mrs. Smith", "role": "a very old woman", "far": true,
		"look": {"woman": true, "coat": Color("4c5f56"), "hat": Color("d8d0bc"), "hair": Color("a8a49c"), "shawl": Color("4a4452"), "tall": 0.88},
		"day": [[0.0, ["home_smith"]], [8.5, ["far_garden", "far_path"]], [12.4, ["home_smith"]], [13.6, ["far_path", "far_garden"]], [16.9, ["home_smith"]]],
		"first": "\"Did Williamson send you? No? Then you may stay.\n\nI am Mrs. Smith. I was born in that house, and I will be carried out of it, and I am in no hurry.\"",
		"hello": ["\"You again, {you}. Good. Hold this.\"", "\"{you}. Speak up. The river is talking.\"", "\"I saw you on the bridge, {you}. You walk like somebody with time.\""],
		"topics": [
			["old", "What was it like here when you were young?", "\"Dark. You cannot think how dark. Trees you could not get your arms around, all the way down to the water, and the wolves up on that ridge of a night.\n\nI have not heard a wolf in thirty years. I thought I should be glad.\""],
			["path", "Where does the river path go?", "\"Down, by the water, the way everything does. My father said you could put a road there with hardly a hill in it. He said it in seventeen-ninety.\n\nA young man with a brass telescope came and told me the same thing last spring, as if he had thought of it.\""],
			["flat", "Would you want neighbors on the flat?", "\"It depends who. I have had floods over there that were better company than some.\n\nYou have a decent way of standing still. You might do.\"", "old"],
		],
	},
	"tom": {
		"town": "clifton_forge", "name": "Tom", "role": "a boy covered in soot", "pace": 2.2,
		"look": {"coat": Color("5b5648"), "sleeves": true, "hair": Color("9a6a38"), "tall": 0.74, "head": 1.18},
		"day": [[0.0, ["parlor_2"]], [8.0, ["play_1", "play_2", "play_4"]], [12.0, ["wash_yard"]], [13.0, ["play_2", "play_3", "play_1", "play_4"]], [17.0, ["williamson_gate"]]],
		"first": "\"I'm Tom Williamson. I'm not allowed past the furnace, so don't say you saw me.\n\nWant to know what a trip hammer weighs? Five hundred pounds. I asked.\"",
		"hello": ["\"You didn't see me, {you}.\"", "\"{you}! Come and look at the wheel!\"", "\"Grandmother says I'm to wash. I did wash. This is after.\""],
		"topics": [
			["hammer", "What will you be when you are grown?", "\"A hammerman, like Ned. He let me hold the tongs. He says I have the arms of a chicken, but that chickens grow.\n\nGrandfather says it's not a thing for me to be. He wouldn't say why.\""],
			["wheel", "How does the wheel turn the hammer?", "\"The river pushes the wheel, and the wheel has got pegs on, and the pegs push the hammer's tail down, and then it slips off and BANG.\n\nIf you stand on the bridge you feel it in your feet before you hear it.\""],
		],
	},
}

## Two people standing together. The first line is the first one's, and so on by turns.
const PAIRS := {
	"fry+poole": [
		["They say the bridge toll has gone up again.", "Then people should stay home.", "Lavinia, people cannot stay home. Where would we get the news?"],
		["Did you see what Mr. Vance paid for that hat?", "I saw what somebody paid for it.", "Lavinia!"],
		["Your boy wrote yet?", "It is a long way to Texas.", "It is no farther for a letter than for a boy."],
		["I smell rain.", "You smelled rain on Tuesday.", "And on Thursday it rained."],
		["Hester Crane has taken on another boarder.", "The one with the fiddle?", "The very one. She says it is for the music."],
	],
	"lyle+willie": [
		["So there I was, up to my knees.", "Last time it was your waist.", "The tide was coming in, boy."],
		["Shoulder arms. No. Your other shoulder.", "Which one did you use?", "Whichever was drier."],
		["Were you scared?", "I was twenty. I was too stupid to be scared.", "I'm not scared.", "You are nine. You will grow into it."],
	],
	"lyle+ketch": [
		["Play the slow one.", "It's not slow. I just don't know it well.", "Then play it badly, but slow."],
		["How many hogs this time?", "Sixty went. Fifty-eight arrived.", "And two had better sense."],
	],
	"harlan+lyle": [
		["You owe for tobacco, Enoch.", "I was at Craney Island.", "You owe for it since Craney Island."],
	],
	"martha_w+byrd": [
		["Bring me blue thread from Buchanan.", "You had blue thread last month.", "And now I have a blue curtain."],
		["What is the road like?", "Long.", "I asked what it was like, not what it was."],
	],
	"pell+poole": [
		["You might look in on Agnes, Doctor.", "Is she ill?", "She says not. That is why."],
	],
	"vance+marsh": [
		["A fine morning for the property business, Marsh.", "I have had another letter, Mr. Vance.", "Have you? Well. The mails are very quick now."],
	],
}

## Said to nobody in particular, by whoever is at work there.
const MUTTERS := {
	"harlan": ["Forty, forty-one. Where is forty-two?", "Who has been in the crackers?"],
	"rusk": ["Not yet. Not yet. Now.", "Hold still, blast you."],
	"tuck": ["Easy, girl. Easy.", "You ate yesterday. You cannot be hungry again."],
	"crane": ["Boots! Boots off the bench!", "Who is paying for this one?"],
	"ketch": ["That one is called Two Hogs Short.", "Any more? I know nine."],
	"patsy": ["Button! Drop it!", "Come ON, Button!"],
	"willie": ["Bang!", "Halt!"],
	"tom": ["Bang. Bang. Bang.", "I'm not past the furnace. I'm beside it."],
	"jubal": ["Slow, now. Slow.", "Don't you catch. Don't you dare."],
	"ned": ["Ninety-one. Ninety-two.", "Again."],
	"smith": ["Get along, crow.", "There used to be a pear tree here."],
	"teague": ["Eleven pounds. Eleven.", "Carry the four."],
}


static func in_town(town: String) -> Array[String]:
	var here: Array[String] = []
	for id: String in FOLK:
		if FOLK[id]["town"] == town:
			here.append(id)
	return here


## Where someone goes at this hour of the day.
static func places_at(id: String, hour: float) -> Array:
	var where: Array = []
	for slot: Array in FOLK[id]["day"]:
		if hour >= float(slot[0]):
			where = slot[1]
	return where


## What to call someone, before and after you have met.
static func called(id: String, met: bool) -> String:
	return FOLK[id]["name"] if met else FOLK[id]["role"]
