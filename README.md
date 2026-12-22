# PRISM BREAK

**[Play it in your browser](https://sahar227.github.io/prism-break/)** (keyboard and mouse needed)

A fast first-person roguelike. The Achromat bleached the city; shoot the color back in.

Double-click `play.bat`, or open the folder in Godot 4.8 and press F5.

**In the browser:** double-click `play_web.bat` (needs Python), or upload the contents of `web/` to any static host. It needs a keyboard and mouse; Chrome and Edge load fastest.

## A run
Fourteen rooms, one life. It starts gentle and accelerates: by the last third, a hero without a solid build is outmatched. Start with one of three upgrades only your hero can get. Clear a room, pick an upgrade, choose the next gate. Shards are spent in markets during the run. Light is kept between runs and buys heroes and permanent perks in the Studio.

What changes from run to run:
- **Rooms** are generated from five floor shapes with random structures. A fight can be waves, survival, hold the ring, or break the reactors, and may carry a twist such as low gravity or giants for extra shards.
- **Bosses:** three of five mini bosses (Rampart, Null Wyrm, Brood Queen, Whirligig, The Understudy) wait in rooms that move around, behind unnamed gates. The last room holds the Achromat or the Eclipse.
- **Enemies:** the five special types (wisp, lancer, lobber, warden, roller) join in a random order.
- **Fusions:** own both pieces of a pair and they fuse into something stronger. Cards show the recipe; the pause menu lists the ones in reach.
- **Mystery rooms** offer pacts (strong, with a cost) or odd deals.
- **Guns** other than your own are rare: a lucky find, or an expensive market stall. HALO and SUNSPRAY belong to no hero.

| Hero | Gun | Passive | Ultimate |
|---|---|---|---|
| NOVA | Pixie | Three dashes, kills refill them | Overdrive |
| BRICK | Boombox | Plate blocks a hit, harder kicks | Earthshaker |
| VESPER (60 Light) | Prism Lance | Stronger in the air | Still Life, freezes time |
| POP (120 Light) | Gumball | Wider blasts, cluster gumballs | Gumball Rain |

## Controls
WASD move, Space jump (twice), Shift dash, Ctrl slide / slam in the air, E grapple or buy, F kick and parry, R reload, Q ultimate, left and right mouse fire, 1-6 or wheel swap guns, Esc pause. In the browser, slide / slam is C, because Ctrl+W would close the tab.

## Tests
- `sh tools/compile.sh` parses every script.
- `godot --headless --path . -- --keys` plays through menus and movement with real input events.
- `sh tools/check.sh --bot --god --hero=0 --depth=1 --until=4 --speed=4` runs the autopilot.
- Extra autopilot flags: `--room=TYPE` (also a mini boss id such as `brood`), `--obj=waves|survive|hold|reactor`, `--twist=ID`, `--final=achromat|eclipse`. IDs are in `scripts/run.gd`. `--nobuild` skips every upgrade, to check that late rooms demand one. The difficulty curve is the block of small functions starting at `foe_hp` in `scripts/run.gd`.
- `--tour=DIR`, `--rooms=DIR` and `--cast=DIR` photograph the menus, generated rooms, and newer enemies.
- `sh tools/shoot.sh DEPTH EVERY LIMIT OUTDIR` does the same in a window and saves screenshots.

## Browser build
- `sh tools/web_build.sh` exports to `web/`, then records the shaders it uses into `web/shaders.json` (needs Node with Playwright). The loading page (`tools/web_shell.html`) compiles those side by side before the game starts. Rebuild this way after changing any shader or material; a stale list still works but loads slower.
- `python tools/web_audio.py` recompresses the music for the browser. Run it after `tools/make_audio.py`.
- `python tools/web_serve.py` serves `web/` at http://localhost:8060. On localhost only, `?args=--bot,--god,--depth=4` passes test flags.
- Browser-only behaviour is behind `G.web`. Preview it on the desktop with `--rendering-method gl_compatibility -- --web`.
- The live page is served from the `gh-pages` branch, which holds the contents of `web/`.
