# Faraway Greens: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## The three layers
1. **`sim/`** is the golf, with no graphics: the ball, clubs, courses, toys and round.
   The bot and the tests run exactly the code the player does.
2. **`game/`** shows it and turns clicks into calls on it.
3. **`art_src/`** bakes the land ahead of time (numpy), so the game loads a course in well
   under a tenth of a second and the graphics chip only reads finished maps.

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Window, volumes, picture quality, text size, calm effects; `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | The optional shortcuts (Esc, F11, Space, Tab); each duplicates an on-screen button. |
| `Records` (`autoload/records.gd`) | Best cards, best holes, aces; `user://records.json`. |
| `Audio` (`autoload/audio.gd`) | Sounds, each place's ambience, music when there is some; `audio/manifest.json`. |
| `game/main.tscn` (`main.gd`) | The one scene: which course and which screen is up. Knows no golf. |

| `sim/` | |
|---|---|
| `defs.gd` | Every number worth tuning: clubs, kinds of ground, ball and cup sizes. |
| `course.gd` | A course's holes and land: `height`, `normal`, `ground`, `solids_near`, `route`. |
| `ball.gd` | One ball, 120 ticks a second. What happens to it goes into `events`. |
| `toys.gd` | The windmill, bridge, cannon, ramp, lighthouse, stone arch, mine cart, drum, boost strip and dust devil: solid boxes and zones. The models are built to the same sizes. |
| `swing.gd` | Power to speed, and back again: the marker, the arc and the bot's aim. |
| `round.gd` | Strokes, penalties, mulligans, rings, the card, medals. |
| `bot.gd` | Plays by trying shots in its head. For tests, benches and balance. |

| `game/` | |
|---|---|
| `play.gd` | One hole being played: aim, power, accuracy, watch, penalty, over. |
| `course_view.gd` | Builds a course's land, water, plants, rails, toys, sky and lights. |
| `camera_rig.gd`, `marks.gd`, `fx.gd` | The camera; arc, marker and slope dots; particles and the ball's trail. |
| `hud.gd`, `menus.gd`, `ui.gd` | What's over the picture; the screens; how buttons look. |
| `look.gd`, `shaders/` | Each place's colours, and the materials. |
| `demo.gd` | Demo arguments, below. |

## Data
- `data/courses/<id>.json`: by hand. Tee, cup, fairway `pads` (a path of x, z, height, width),
  green, sand, wind, ring and `features` (the toys) for each hole; gravity, sun, water and
  scenery for the course.
- `data/courses/<id>.terrain`: **generated** from it by `art_src/make_courses.py [id...]`, about
  15 s a course. Heights, normals, baked shade, turf outlines, rails, plants and what's
  solid. After editing a course's json, bake it and commit both.
- `data/noise.bin`: from `art_src/make_noise.py`; the one noise texture every shader shares.
- `assets/textures/land_*.webp`: from `art_src/make_textures.py <folder>`: the photographed
  ground as two stacks of six layers (colour, and shape). The folder holds the downloads named
  in [credits.md](credits.md), each unpacked in its own folder.
- `assets/textures/tree_*.webp`, `fir_*.webp`, `assets/models/fir_*.glb`: scanned trees, from
  `art_src/make_trees.py` (Blender) and then `art_src/pack_trees.py`.
- `assets/textures/desert_*.webp`, `quiver_*.webp`, `assets/models/quiver_*.glb`: the desert's
  scanned plants, by the same two scripts.
- `assets/scenery/<id>_*.webp`, `data/courses/<id>.scenery`: from `art_src/make_scenery.py <id>`
  (a minute and a half), for a realistic course. Bake it after the course itself.
- `assets/textures/tropic_*.webp`, `assets/models/palm_*.glb`: the islands' plants, the same way;
  `art_src/palms.py` grows the palms.
- `assets/scenery/<id>_sky.webp`: from `art_src/make_skies.py <folder of .hdr files>`.
- `assets/textures/prop_*.webp`: wood, stone, plaster, tiles, thatch and rust for buildings and
  toys, from `art_src/make_props.py`. `SURFACES` in `look.gd` says which material wears which.
- `assets/models/golfer.glb`: from `art_src/make_golfer.py` (Blender with the MPFB add-on), and its
  textures from `art_src/pack_golfer.py`.
- The other `assets/models/*.glb`: from `assets/blender/build_models.py` (add names to build only those).
- `audio/sfx/*.wav`: from `audio/src/make_audio.py`.

## Frame budget
An Iris Xe at 1920 x 1080 and the Balanced picture: 0.8 render scale (FSR), FXAA, no SSAO,
no glow. What we learnt, in milliseconds a frame: MSAA costs 5, SSAO 2, glow
2.5, and a `discard` in the land shader cost 3. The baked shade means the land casts no
real-time shadows. `tests/probe.gd` measures each part.

## The golfer
`golfer.gd` holds three swings (drive, iron, putt) as 61 poses each: 0 is the address, 20 the top,
40 the ball, 60 the finish. `play.gd` says how far along the swing is, so the arms rise with the
bar and the club meets the ball as the bar meets the line. The poses are worked out by
`make_golfer.py`, not motion capture. The golfer is only a picture of the swing: the sim never
asks where the club is. They turn see-through when the mouse aims behind them.

## The realistic look
A theme in `look.gd` with `"real": true` gets all of this; all three have it. The sim doesn't
know: heights, lies and what the ball hits are the same.
- **Range:** `make_scenery.py` raises the backdrop while streams wear it down (`erode.py`), then
  paints it by height, slope and water: woods, meadow, scree, crags, snow. `far_land.gdshader`
  only shows the painting.
- **Ground:** `land_real.gdshader` lays photographed layers where the near maps say: lushness,
  bare earth and litter, rock, and shade under trees. Small gullies are in the lighting only.
- **Trees:** past 36 m a tree is a picture of the full scan that turns to face you, from eight
  sides and two heights (`far_tree.gdshader`); closer, a fir is a light mesh (`tree.gdshader`).
  Every shadow is the picture's. 7000 more stand on the slopes beyond the square.
- **Sky:** a photograph (`sky.gdshader`), turned so its sun is behind the game's own. It lights
  the shadows and shows in the water.
- **Grass:** clumps that follow the camera (`grass.gdshader`, `plants.gd`).

## Saves
`user://records.json`, version 1: `{"version", "aces", "courses": {id: {"best", "card",
"holes", "rounds"}}}`. Written to `.tmp`, the old file kept as `.bak`, then renamed. A
broken file falls back to the `.bak`, then to nothing. Values out of range are dropped.

## Demo arguments
After `--`. None of them touch the player's records or settings.

| Argument | What it does |
|---|---|
| `--demo-course=<id> --demo-hole=<1..3>` | Start there, no fly-over. |
| `--demo-bot` | With a course: the bot plays, through the real swing. |
| `--demo-shots=<folder>` | Pictures of every hole (or the ones named), then quit. |
| `--demo-screens=<folder>` | Pictures of every menu, then quit; `--large-text` for large text. |
| `--bench=<seconds>` | The bot plays; print frame times. `--shots=<folder>` films it. |
| `--picture=<0..2>` | Fast, Balanced or Best; with it, `--screen=full` or `--screen=window`. |

## Tests
| File | What it proves |
|---|---|
| `test_course.gd` | Cups on greens, tees mown and dry, fairways clear, every ring within a shot. |
| `test_ball.gd` | Putts drop, the marker tells the truth, misses go the right way, every toy works. |
| `test_round.gd` | Penalties, mulligans, rings, the ten-stroke limit, medals. |
| `test_walkthrough.gd` | The bot finishes all nine holes (`BOT_COURSE=<id>` for one course). |
| `test_play.gd` | The real scene from title to card, with pauses at awkward moments. |
| `test_records.gd`, `test_settings.gd` | Saves survive restarts, crashes and nonsense. |
| `test_controls.gd` | Every shortcut has an on-screen button. |

Dev tools beside them, not part of the check: `balance.gd` (the bot's scores), `rings.gd`,
`probe.gd`, `pictures.gd` (the course cards and `cover.png`).
