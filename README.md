# The Frontier Trail

A first-person frontier game set in 1849. Travel the country looking for somewhere safe to call home.

This version starts the first playable trip. In Salem you choose who you are, go into the shops to buy a team and supplies, and pick a road:

- **West** on the Great Road to the first night's camp, then up Alleghany Mountain, where a tired team can let the wagon roll back, and down to the New River. Pay to use the bridge, ford it, or float the wagon. In the valley beyond, look over three pieces of land, buy one, and see how your first year goes.
- **North** to Clifton Forge, an ironworks on the Jackson River that pays more for flour and bacon. You can settle there too.

That completes the first playable trip. Every new journey has different land, and different land for sale.

## Try it on Windows

**The ready-made game.** Open the [Actions page](https://github.com/Spacegoose02/thefrontiertrail/actions/workflows/build.yml), click the newest run with a green tick, and download **TheFrontierTrail-Windows** under Artifacts. You need to be signed in to GitHub. Unzip it and run `TheFrontierTrail.exe`. Windows may warn that the publisher is unknown, because the game is not signed.

**In the editor.**

1. Download [Godot 4.8](https://godotengine.org/download/windows/), the standard version, not .NET. It is one file with nothing to install.
2. On this repository's page choose **Code**, then **Download ZIP**, and unzip it.
3. Open Godot, choose **Import**, pick `project.godot` in the unzipped folder, and press F5 to play.

On a Steam Deck, use the **TheFrontierTrail-Linux-SteamDeck** download. In Desktop Mode, mark the file as executable, then add it to Steam as a non-Steam game.

## Controls

| Action | Controller | Keyboard and mouse |
| --- | --- | --- |
| Walk | Left stick | WASD or arrow keys |
| Look | Right stick | Mouse |
| Run | Click the left stick | Hold Shift |
| Jump | A | Space |
| Use, talk, trade | X | E |
| Journal | Y | Tab |
| Pause and settings | Menu | Esc |
| Show frame rate | View | F3 |

## Where things are

| Path | What it does |
| --- | --- |
| `scripts/land.gd` | The shape of the ground, from one seed |
| `scripts/world.gd` | Builds a stretch of land: woods, grass, road, river, sky |
| `scripts/place.gd` | The settings for each place |
| `scripts/salem.gd`, `scripts/clifton_forge.gd`, `scripts/alleghany.gd`, `scripts/new_river.gd`, `scripts/valley.gd` | What stands in each place, made with `scripts/builder.gd` |
| `scripts/people.gd` | Everyone you meet: faces, clothes and how they move |
| `scripts/room.gd` | The insides of the buildings you can enter |
| `scripts/home_site.gd`, `scripts/first_year.gd` | What land is like, and how a year on it goes |
| `scripts/main.gd` | Runs the journey and answers what the player does |
| `scripts/journey.gd` | Money, supplies, party and date |
| `scripts/wagon.gd` | The wagon and its team |
| `scripts/screens.gd`, `scripts/talk.gd` | Shop, talk and travel screens, and what people say |
| `data/goods.json` | Everything for sale, with where each price comes from |
| `docs/history.md` | What is real and what is invented |
| `scripts/player.gd` | Walking and looking |
| `scripts/settings.gd`, `scripts/pause_menu.gd`, `scripts/hud.gd` | Settings, menu and on-screen text |
| `shaders/` | Ground, grass, tree and sky looks |
| `tests/` | An automatic play test with a pretend controller, and a screenshot tool |

To see different land, reach the first camp and choose **Start a new journey on new land**.

GitHub tests every push and builds the Windows and Linux versions.
