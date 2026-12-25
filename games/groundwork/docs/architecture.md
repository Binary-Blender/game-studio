# Groundwork: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## Two halves
`sim/` is the whole site without a picture: plain objects, 30 ticks a second, seeded. `game/`
shows it and turns clicks into the same orders the bot gives. The only thing that flows back
is `site.landed()`: falling pieces are physics bodies, and where they come to rest becomes
rubble. Without a picture (`site.physical` off) the sim drops them itself.

| `sim/` | What it owns |
|---|---|
| `site.gd` | One site: orders, the river or the convoy, events, where trucks wait and tip. `close()` when done. |
| `ground.gd` | Dirt, rubble and gravel by the half metre, and where it's soft: add, take, slump, grade. Nothing is created or lost. |
| `lay.gd`, `lay_river.gd`, `lay_bog.gd` | The bare land of each kind of site, inside and out. |
| `building.gd` | Pieces holding each other up. Doors, windows and furniture carry nothing. A chimney goes over whole. |
| `nav.gd` | Ways across for wheels and for tracks, worked out again 4 m at a time. |
| `machine.gd`, `excavator.gd`, `truck.gd`, `dozer.gd`, `crusher.gd` | Driving, and each machine's job. |
| `levee.gd`, `roadway.gd` | What the crew is building (`site.goal`): the shape wanted, how much is there, where to tip, the next push. |
| `convoy.gd` | The vehicles the road is for. |
| `bot.gd` | Plays with a player's orders. |

| `game/` | What it owns |
|---|---|
| `main.gd` | Title, site, result; mouse and keys. |
| `play.gd`, `world.gd` | The clock, and everything you see of a site. |
| `orders.gd` | What a click would do, and doing it; marks on the ground. |
| `hud.gd`, `levee_chart.gd`, `road_chart.gd`, `menus.gd`, `ui.gd` | The screen. |
| `land.gd`, `pieces.gd`, `fx.gd` | Ground and water, the building, dust. |
| `scenery.gd`, `scenery_river.gd`, `scenery_bog.gd` | Houses, woods and reeds. |
| `convoy_view.gd` | The convoy, and the crusher's scrap. |
| `machine_view.gd` and one for each machine | Models, joints, engine sound. |

Autoloads: `Settings`, `Controls`, `Audio`.

## Data
- `data/sites/*.json`: sizes in metres, clock in seconds, what to build (`levee` or `road`), heaps,
  buildings, crew.
- `data/motel.json`, `data/cannery.json`: a building's pieces and which touch which, written by
  `assets/blender/build_motel.py` and `build_cannery.py` (both on `panels.py`).

## Saves
Only settings (`user://settings.cfg`).

## Demo arguments
`--bench=SECONDS`, `--shots=DIR` (`--name`, `--many`, `--every`), `--costs=1`; with
`--site=high_water|soft_ground`, `--job=wreck|ram|stack|busy|none`, `--road=1`, `--convoy=METRES`, `--skip=SECONDS`, `--at=x,z,away,turned,tilt`, `--picture=0..2`,
`--hud=1|title`, `--play=keen|canny|lazy --speed=N` (a whole site), `--menu=how|settings|briefing|result`, `--choose=N`, `--mouse=x,y`.

## Tests
| File | What it proves |
|---|---|
| `test_ground.gd` | Nothing is lost, heaps slump, buckets fill, blades cut and fill. |
| `test_building.gd` | It stands alone, falls where its support goes, and can all come down. |
| `test_machines.gd` | One order is a whole job; trucks can't turn on the spot; the ditch matters. |
| `test_crusher.gd` | Rubble in, gravel out, nothing lost; what counts as a road; chimneys; the convoy. |
| `test_soft_ground.gd` | The whole of it: good play gets the convoy over, no crusher doesn't. |
| `test_walkthrough.gd` | High Water: good play holds, a forgotten bulldozer loses, no-clock works. |
| `test_main.gd`, `test_controls.gd`, `test_settings.gd` | Real clicks, every shortcut has a button, settings are safe. |
| `balance.gd` | Not a test: how each style of play turns out. |
