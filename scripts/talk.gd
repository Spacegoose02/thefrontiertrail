class_name Talk
extends RefCounted
## What people say. Each entry is [name, words]. docs/history.md says which parts
## come from the record and which are guesses.

const LINES := {
	"tavern": [
		"The tavern keeper",
		"\"Two roads out, and folk ask me about both.\n\nWest is the Great Road: over Alleghany Mountain to Christiansburg, then the New River. Three or four days with a loaded wagon. There is a toll bridge at Ingles's.\n\nNorth goes by Fincastle to Clifton Forge, on the Jackson River. Longer, but they buy flour and bacon up at the ironworks, and pay better than Salem does. Either way, carry two sacks of flour for each grown person if you mean to eat until spring.\"",
	],
	"clerk": [
		"The county clerk",
		"\"Roanoke County is eleven years old, cut from Botetourt in 1838, and this is its courthouse. Land is sold and willed here. So are people. Near a third of this county is held in slavery, and I write their names in the same book as the horses.\n\nIf it is land you want, keep some money back. A good outfit will get you there, but it will not buy the ground.\"",
	],
	"hammerman": [
		"The hammerman",
		"\"Pig iron goes in the fire, and I work it under the hammer until it is bar. It takes years to learn.\n\nI do not belong to the forge. The man who owns me hires me out here by the year, and the hire money goes to him. When I make iron past my task, that is overwork, and that pay is mine. I am putting it by.\n\nYou are going looking for a place of your own. I know something about wanting that.\"",
	],
	"williamson": [
		"Mr. Williamson",
		"\"There is no town to speak of. There is my family, a few houses on both banks, the turnpike and the river through the middle. The forge people named their works Clifton.\n\nFollow the turnpike west and you come to Covington, then over the mountains to the Ohio. It is a quiet place, and I have thought so for some years. But a road and a river and iron, all in one valley? Something will come of that.\"",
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
