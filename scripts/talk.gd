class_name Talk
extends RefCounted
## What is said on the road and at places you look over. Each entry is [name,
## words]. What townsfolk say is in [Townsfolk]. docs/history.md says which parts
## come from the record and which are guesses.

## Evenings at the tavern in Salem, one after another.
const NIGHTS: Array[String] = [
	"Supper is ham, beans and Dinah's bread. Silas Ketch plays until the candles are short, and somebody's boots keep time overhead long after you have gone up.",
	"There are six at the long table, and one of them has been to Texas. By the pie he has been to Mexico as well. You sleep in a real bed, and wake not knowing where you are.",
	"Old Mr. Lyle tells the barge story. Two drovers who have not heard it ask questions, and he tells it again. The bed is short, and the quilt is long.",
	"A family comes in late and wet, with a baby. Everyone moves down the bench without being asked. In the morning they have already gone.",
	"Mrs. Crane beats three men at checkers and bars the door on a fourth. You hear rain in the night, or dream it, and it does not matter which, because there is a roof.",
]

## What people beside the road between towns have to say.
const WAYSIDE: Array[String] = [
	"\"You will know when you are getting close to {to}. The road gets worse and the people get curious.\"",
	"\"That is a good way of traveling, up there. I have done the other kind. I have done it in these boots.\"",
	"\"{to}? {miles} miles from here, more or less. My brother says less. My brother has never walked it.\"",
	"\"Let your animal blow when it wants to. A fast hour and a dead stop is no quicker than a trot, and harder on everyone.\"",
	"\"There was a deer in my corn this morning. We looked at each other. I believe he thought it was his corn.\"",
	"\"If you see a gray mule with one ear, she is mine, and I do not want her back.\"",
	"\"We came through here in thirty-one to look for something better. We are still looking. You can see it all from the porch.\"",
	"\"Rain by Thursday. My knee says so, and it was right about the bank.\"",
	"\"Folks go by every day now, all going to {to} or coming away from it. I never saw one that could tell me which was right.\"",
	"\"Keep on past the fields, and do not mind the dog. There has not been a dog for years, but people like to be told.\"",
]

const LINES := {
	"roadside_spring": [
		"A spring",
		"It comes out from under a rock and is cold enough to hurt your teeth. Everybody drinks, and then the animals do, and then everybody stands about for a minute as if there were nowhere to be.",
	],
	"ruin": [
		"An old chimney",
		"There was a house around it once. Lilacs are growing where the door must have been, and somebody has scratched a height on the stone for every year from 1809 to 1817.\n\nThe last mark is about as high as your chest.",
	],
	"teamster": [
		"A teamster",
		"\"First time up Alleghany? Then hear me. Watch your team, not the view. When they blow hard, stop, and let them stand till they are fresh.\n\nPush a spent team and the wagon will take them back down with it. If that happens, run for a wheel and get a rock behind it.\n\nThere is a spring half way up. A light wagon hardly needs it. A heavy one needs everything.\"",
	],
	"path": [
		"The river path",
		"The path keeps close to the water and hardly rises or falls. Steep ridges stand over it on both sides, and it bends with the river until the hills close it from sight.\n\nIt is a foot wide in places. There is room beside it for something larger.",
	],
	"farmer": [
		"A farmer",
		"\"Three pieces for sale along here, and every one has something to say for it. Do not go by looks.\n\nTaste the water, put a spade in the ground, and look about for what the creek and the bears have left. Water that stands will make you sick by August. A line of sticks in the trees means the creek has been there, and will be again.\n\nWhatever you choose, you have a winter to eat through first.\"",
	],
	"flat": [
		"The river flat",
		"Good level ground between the hill and the Jackson River, with room for a great deal more than corn.\n\nIt is quiet now. You can hear the forge hammer down the valley, and nothing else.",
	],
}
