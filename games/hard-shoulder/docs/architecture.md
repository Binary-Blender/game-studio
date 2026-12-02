# Hard Shoulder: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## The split

- **`sim/` knows nothing about Godot nodes.** RefCounted classes stepped at a fixed
  60 ticks a second; the view interpolates between ticks. The tests and the bot run
  it with no graphics.
- **`game/` draws it and turns the mouse into orders.**
- Scripts reach each other through `preload` constants, never `class_name`
  ([stack/03](../../../stack/03-gdscript.md)).

| File | What it owns |
|---|---|
| `sim/sim.gd` | One haul: vehicles, projectiles, mines, crates, kill chains, the spawn director, events for the view. |
| `sim/defs.gd` | Every number: chassis, guns, raiders, the convoy rig, prices. |
| `sim/vehicle.gd` | A car, bike or truck and its four armored sides and mounts. |
| `sim/driver.gd` | Turns "be at this point" into steering. The mouse and every raider drive through it. |
| `sim/brains.gd` | Raider behaviour (Tail, Bomber, Siege, Ram and the rest). |
| `sim/haul.gd` | A route, its rigs, the trickle and the surge waves. |
| `sim/road.gd` | The highway's centre line: straights and bends from the haul's seed. World point to road coordinates and back. |
| `sim/career.gd` | Money, the car design, damage carried between hauls, the save. |
| `sim/bot.gd` | Plays using only mouse orders. Used by the tests and the title screen's attract mode. |
| `game/main.gd` (`main.tscn`) | Screens and flow: title (with a live fight behind it), garage, haul, results. Mouse input. |
| `game/world_view.gd` | The 3D highway (the road ribbon), camera, picking, crates, lock beams. |
| `game/vehicle_view.gd`, `fx.gd`, `scenery.gd`, `ground.gdshader` | Vehicles, effects, streamed roadside props, the one ground shader. |
| `game/hud.gd`, `car_diagram.gd`, `garage.gd`, `ui.gd` | Everything on screen, built in code. |
| `game/sfx.gd` | Every sound, synthesised at start-up. No audio files. |
| `game/look.gd` | Materials, models, sprites, fonts. |

## Conventions

- **Coordinates.** The sim works in the world plane; heading 0 is +x, the road's
  direction at the start line. Godot maps sim `(x, y)` to `(x, 0, y)`, and heading `h`
  to `rotation.y = -h`. Models face +X.
- **Road coordinates.** `s` is distance along the road and `d` the offset across it,
  positive to the right of travel (`Road.to_world(s, d)`, `Road.to_road(p, hint)`).
  The convoy's `anchor_x` is an `s`, and every vehicle carries its `rs` and `rd`,
  refreshed each tick. Anything meant "along the road" goes through the road: stations
  (`Sim.at(ahead, across)`), raider offsets (`Brain.near`), the bot's orders
  (`Sim.shift`), scenery cells, the off-road and edge-of-desert checks. Never add a
  bare `Vector2(x, 0)` to mean "ahead"; on a bend it points into the desert.
- **Models** come from `assets/blender/build_models.py` (works with the studio's pinned
  Blender, 5.2.4). Blender +X is forward, +Y is left, Z is up. Objects named
  `armor_front/right/back/left`, `wheel_*` and `socket_*` are found by name in Godot.
  Blender only names materials; `Look.mat(name)` builds the real ones, so add a new
  material in both places. Rebuild:

  ```sh
  B=/mnt/z/game-studio/tools/.blender/5.2.4/blender.exe
  flock /tmp/binary-blender-gpu.lock $B --background --python 'Z:\game-studio\games\hard-shoulder\assets\blender\build_models.py'
  ```

- **UI is built in code.** `Ui.place()` pins panels. Full-screen roots need
  `set_anchors_and_offsets_preset(PRESET_FULL_RECT)`.
- **One WorldEnvironment.** The garage uses its own camera environment and hides the
  highway world.

## Recipes

- **New gun:** add it to `Defs.WEAPONS` and `WEAPON_ORDER`, `CarDiagram.WEAPON_TAG`, a
  `gun_<id>` model (origin at the base, barrel along +X), and a sound in `main.gd` if
  it has a new `kind`.
- **New raider:** add it to `Defs.RAIDERS` with a model and a brain in `brains.gd`, then
  to the wave pool in `Haul.make`.
- **New chassis:** add it to `Defs.CHASSIS` and `CHASSIS_ORDER`, and a builder in
  `build_models.py` with four plates and four sockets.

## Saves

`user://saves/career.json` (`%APPDATA%\BinaryBlender\HardShoulder\saves\`), from
`Career.to_dict()` with `"v": 1`. Written as `.tmp` then renamed, the previous save
kept as `.bak`; loading falls back to the `.tmp` and then the `.bak`. Missing fields
load as the starter car's values. The game saves after every garage purchase and
every haul. Tests set `Career.save_path` to their own file.

## Tests and tools

| File | What it proves or does |
|---|---|
| `tests/test_sim.gd` | Armor sides, damage, the road builder (bends, no seams, world to road and back), station keeping on straights and round a bend, gun arcs, guns knocked out, the save round trip, safe saves, and the bot delivering haul 1 through the swarm on 4 of 5 seeds. |
| `tests/test_screens.gd` | Every screen opens and a real click sets a station. |
| `tests/balance.gd` | The bot plays careers haul by haul and reports where the damage came from. |
| `tests/swarm.gd` | Haul 1 on five seeds: pack size, kills, damage by source. |
| `tests/capture.gd` | Real-GPU screenshots of every screen into `builds/shots/hard-shoulder/`. |

```sh
npm run check                      # from the repo root: runs test_*.gd for every project
games/hard-shoulder/run-tests.sh balance 900
games/hard-shoulder/run-tests.sh swarm 250
games/hard-shoulder/capture.sh     # opens a window briefly
```
