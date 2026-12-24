# The Frontier Trail

A first-person frontier game set in 1849. Travel the country looking for somewhere safe to call home.

This is Milestone 0: a field in the Virginia hills that you can walk around with a controller.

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
| Pause and settings | Menu | Esc |
| Show frame rate | View | F3 |

## Where things are

| Path | What it does |
| --- | --- |
| `scripts/land.gd` | The shape of the ground, from one seed |
| `scripts/world.gd` | Builds the field: woods, grass, road, fence, sky |
| `scripts/player.gd` | Walking and looking |
| `scripts/settings.gd`, `scripts/pause_menu.gd`, `scripts/hud.gd` | Settings, menu and on-screen text |
| `shaders/` | Ground, grass, tree and sky looks |
| `tests/` | An automatic play test with a pretend controller, and a screenshot tool |

To see different land, open `scenes/main.tscn`, select **World**, and change **Land Seed**.

GitHub tests every push and builds the Windows and Linux versions.
