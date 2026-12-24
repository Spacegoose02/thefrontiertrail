# The Frontier Trail

A first-person frontier game set in 1849. Travel the country looking for somewhere safe to call home, then live there through the seasons.

In Salem you choose who you are, go into the shops to buy a team and supplies, and pick a road:

- **West** on the Great Road to the first night's camp, then up Alleghany Mountain, where a tired team can let the wagon roll back, and down to the New River. Pay to use the bridge, ford it, or float the wagon. In the valley beyond, look over three pieces of land and buy one.
- **North** to Clifton Forge, an ironworks on the Jackson River that pays more for flour and bacon. You can settle there too.

Both towns are full of people with names, and days of their own. They open up shop, walk to dinner, gossip in the street and sit by the tavern fire at night. Talk to them and they remember you.

- **Take on work.** Carry parcels, split logs, pump the blacksmith's bellows, lead home a stray ox, find witch hazel for the doctor, or take a letter to someone who has waited a long time for it.
- **Make friends.** They greet you by name, pass on news worth having, and come out to see you off.
- **Stop on the road.** A family with a broken wheel, a peddler, a drover with his cattle all over the road. What you do for some of them comes back to you later.
- **Stay the night.** Sleep at the tavern or in your wagon.

**Ride from town to town.** Buy a saddle horse at the livery stable, or ride one of your own oxen or draft horses. Salem, Clifton Forge and the valley never change, but the country between them is made fresh for every new journey: farms, creeks, deep woods, river bottoms and high hills. Within a journey it stays the same, whichever way you ride. Your family brings the wagon along behind, and you camp each night. Whenever you would rather skip the road, choose **Quick travel**. Once you have a home, you can ride out to a town and be back the same day.

The weather finds you on either road. At camp you can gather sticks, strike a fire and sleep warm, take the rifle into the woods for meat, or fish any river or creek you come to.

Then you live on it. Each day at home stands for a week, and each job takes some of the daylight. When you sleep, the week goes by.

- **Gather.** Fell trees for logs, pick up rocks and split firewood.
- **Craft.** Make better tools at the workbench: a maul, a sledge, a hoe, snares, a smoking rack, a salting barrel, a scarecrow and beds.
- **Build.** Raise a cabin from the foundation to the roof before the cold, then fence the field and put up a barn. Add a second room later, and then a farmhouse.
- **Farm.** Buy seed at the store, plow, and plant corn, winter wheat, pumpkins and a garden, each in its own season. Fence and hoe them, then bring them in to eat or sell.
- **Raise a family.** Give everyone the names you like. Have children, make matches and take in a child with nowhere to go, as long as the house has room. Everyone gets older, and more hands make quicker work.
- **Answer the gate.** Neighbors, travelers and old friends turn up, some to help and some to ask for it. Your own family has things to say too, and now and then a wish.
- **Mind the weather.** Thunderstorms, heavy rain, snow and blizzards roll in and pass. Rain soaks you, cold wears you down, and a fire or a roof brings you back. Lightning can fell a tree or set the barn alight.
- **Guard the crops.** Straw from the harvest holds the soil and takes the edge off a frost. A ditch turns floods, a brush windbreak stops the wind, and a scarecrow keeps off the crows.
- **Make food last.** Fresh meat turns in warm weather, and roots freeze. Smoke or salt meat and fish, dry pumpkins by the fire, and dig a root cellar.
- **Hunt.** Creep up on deer, turkeys and rabbits with a rifle that fires once and is slow to load. They hear you walking, so go slowly and stay low.
- **Fish.** Wherever there is a river or creek, look under stones for bait, cast near the rings where fish are rising, and strike when the cork goes under. Ease off when a big one runs and wind when it rests, or it breaks your line.
- **Get through winter.** Light the fire yourself, keep it fed, and nurse whoever falls sick.

The game saves when you arrive somewhere, after each job and each night, and when you choose **Save and quit**. There is one saved journey, and starting a new one replaces it. Every new journey has different land, and different land for sale.

## Try it on Windows

**The ready-made game.** Open the [Actions page](https://github.com/Spacegoose02/thefrontiertrail/actions/workflows/build.yml), click the newest run with a green tick, and download **TheFrontierTrail-Windows** under Artifacts. You need to be signed in to GitHub. Unzip it and run `TheFrontierTrail.exe`. Windows may warn that the publisher is unknown, because the game is not signed.

**In the editor.**

1. Download [Godot 4.8](https://godotengine.org/download/windows/), the standard version, not .NET. It is one file with nothing to install.
2. On this repository's page choose **Code**, then **Download ZIP**, and unzip it.
3. Open Godot, choose **Import**, pick `project.godot` in the unzipped folder, and press F5 to play.

On a Steam Deck, use the **TheFrontierTrail-Linux-SteamDeck** download. In Desktop Mode, mark the file as executable, then add it to Steam as a non-Steam game.

## Graphics

The game picks a level the first time it runs. Change it under **Graphics** in the pause menu.

| Level | For | What changes |
| --- | --- | --- |
| Handheld | Steam Deck and built-in graphics | Thinner grass, whole trees only close by, simpler shadows, and a picture sharpened up from a smaller size |
| Balanced | Most computers | Soft shading in corners, fuller grass and longer shadows |
| Best | A graphics card | The thickest grass, drifting clouds, light that bounces, and the smoothest edges |

## Controls

| Action | Controller | Keyboard and mouse |
| --- | --- | --- |
| Walk | Left stick | WASD or arrow keys |
| Look | Right stick | Mouse |
| Run | Click the left stick | Hold Shift |
| Jump | A | Space |
| Get up on an animal | X beside it, or at the wagon | E |
| Ride, and run | The same as walking and running | The same |
| Get down | B | C |
| Use, talk, trade | X | E |
| Lay a fire | D-pad down | F |
| Crouch | B | C |
| Aim the rifle | Left trigger | Right mouse button |
| Fire the rifle | Right trigger | Left mouse button |
| Take out the fishing pole, or put it away | D-pad up | R |
| Change bait | D-pad right | Q |
| Cast: hold, then let go. Strike and wind in | Right trigger | Left mouse button |
| Let a caught fish go | Left trigger | Right mouse button |
| Journal | Y | Tab |
| Pause and settings | Menu | Esc |
| Show frame rate | View | F3 |

## Where things are

| Path | What it does |
| --- | --- |
| `scripts/land.gd` | The shape of the ground, from one seed |
| `scripts/world.gd` | Builds a stretch of land: ground, grass, road and river |
| `scripts/woods.gd` | Every tree, near and far |
| `scripts/air.gd` | Sky, sun, moon, clouds, rain, snow and lightning |
| `scripts/flames.gd` | Fire, embers and smoke |
| `scripts/mesh_kit.gd` | Builds shapes and covers them in wood, brick, stone, cloth and so on |
| `scripts/place.gd` | The settings for each place |
| `scripts/salem.gd`, `scripts/clifton_forge.gd`, `scripts/alleghany.gd`, `scripts/new_river.gd`, `scripts/valley.gd` | What stands in each place, made with `scripts/builder.gd` |
| `scripts/people.gd` | Everyone you meet: faces, clothes and how they move |
| `scripts/townsfolk.gd` | Who lives in each town: their looks, their day, and what they talk about |
| `scripts/town.gd`, `scripts/critter.gd` | Moves the people about by the hour, with their talk, the bell, the hens and the dog |
| `scripts/folk.gd`, `scripts/parley.gd` | What people know and think of you, and the conversations |
| `scripts/errands.gd`, `scripts/chores.gd` | The jobs you can take on: the rules, and the things to do |
| `scripts/happenings.gd`, `scripts/meeting.gd` | What happens on the road and who comes to the gate |
| `scripts/kinfolk.gd` | What your family says and wishes for |
| `scripts/route.gd` | The roads between the towns, and what sort of country each day runs through |
| `scripts/country.gd` | What stands beside those roads: farms, fields, mills, churches, deer |
| `scripts/steed.gd`, `scripts/riding.gd` | Animals you can ride, and getting up and down |
| `scripts/room.gd` | The insides of the buildings you can enter |
| `scripts/home_site.gd` | What a piece of land is like |
| `scripts/homestead.gd` | Every rule of living at home: jobs, crafting, building, crops, winter, health |
| `scripts/homeplace.gd` | Draws the homestead and offers the jobs on it |
| `scripts/crops.gd` | The shapes of the corn, wheat, pumpkins and garden plants |
| `scripts/almanac.gd` | The seasons: daylight, warmth, weather and how the land looks |
| `scripts/outdoors.gd` | The sky over you, cold and wet, storms and fires near you |
| `scripts/exposure.gd` | How fast weather chills and soaks you |
| `scripts/camping.gd` | Fires you lay and light, and dry sticks |
| `scripts/hunt.gd`, `scripts/animal.gd`, `scripts/rifle.gd` | Hunting in the woods: the animals, how they notice you, and the rifle |
| `scripts/fishing.gd`, `scripts/fish.gd`, `scripts/pole.gd` | Fishing: the cast, the bite and the fight, what each fish looks like, and the pole |
| `data/fish.json` | Every fish: where it lives, when it feeds, what it takes and how hard it pulls |
| `scripts/sounds.gd` | Every sound, made from noise when the game starts |
| `scripts/save_game.gd` | Saves and loads the journey |
| `scripts/main.gd` | Runs the journey and answers what the player does |
| `scripts/journey.gd` | Money, supplies, party and date |
| `scripts/wagon.gd` | The wagon and its team |
| `scripts/screens.gd`, `scripts/talk.gd` | Shop, talk and travel screens, and what people say |
| `data/goods.json` | Everything for sale, with where each price comes from |
| `docs/history.md` | What is real and what is invented |
| `scripts/player.gd` | Walking and looking |
| `scripts/settings.gd`, `scripts/pause_menu.gd`, `scripts/hud.gd` | Settings, menu and on-screen text |
| `shaders/` | How the ground, grass, trees, sky, water, skin and buildings are drawn |
| `art/` | Pictures and shapes. `art/CREDITS.md` says where each came from |
| `tools/` | The scripts that made what is in `art/`. You do not need them to play or build |
| `tests/` | An automatic play test with a pretend controller, a screenshot tool, and `balance.gd`, which lives a year on 100 pieces of land to check the odds |

To see different land, reach the first camp and choose **Start a new journey on new land**.

GitHub tests every push and builds the Windows and Linux versions.
