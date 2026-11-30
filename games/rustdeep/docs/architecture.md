# Rustdeep: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## The big idea
The fight is a **simulation** in plain GDScript objects (`scripts/sim/`), stepped on a
fixed tick (30 a second), that knows nothing of nodes, drawing or input. The **view**
(`scripts/view/`) reads it every frame; the **game** (`scripts/game.gd`) turns clicks
into orders on it. So the tests run whole fights headless in a fraction of a second,
pause is exact, and the frame rate never changes the outcome.

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Window mode and volume, saved to `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | The optional keyboard shortcuts (Esc, F11, Space, 1-3); each duplicates an on-screen button. |
| `main.tscn` (`scripts/main.gd`) | Starts a fight, restarts it, quits; demo arguments; `--demo-bench`. |

## Scripts
| File | What it does |
|---|---|
| `scripts/data.gd` | Loads `data/*.json` once (static). |
| `scripts/sim/unit.gd` | One robot's state: side, stats, cooldowns, stance, control, order, target, goal, `doing` (its reason). |
| `scripts/sim/sim.gd` | The fight: units, waves, the tick (timers, think, move, attack), steering round pillars, damage and repair, player orders, events for the view. |
| `scripts/sim/crew_ai.gd` | The crew's AI (abilities, then stance and role) and `obey()` for the robot the player drives. |
| `scripts/sim/enemy_ai.gd` | Enemies: taunt, sticky targets, melee charge, ranged keep-away. |
| `scripts/sim/abilities.gd` | What each ability does and why it can't be used; shared by the player and the AI. |
| `scripts/game.gd` | One fight: builds sim, world, overlay and HUD; the fixed-tick loop; clicks to orders; aiming; pause. |
| `scripts/view/world.gd` | The 3D room and models, the isometric orthographic camera that follows the crew, floor picking. |
| `scripts/view/models.gd` | Placeholder robot models (primitives), materials, walk and flash. |
| `scripts/view/overlay.gd` | 2D over the 3D: health bars, numbers, tracers, pulses, aim preview, hover card. |
| `scripts/ui/hud.gd` | Crew cards (control, stance, abilities), the crew-wide stance row, Pause, zoom, Menu, end card. |

## Data
| File | Holds |
|---|---|
| `data/chassis.json` | Crew chassis: stats, attack, two ability ids, `role` (tank, ranged, support) for the AI. |
| `data/enemies.json` | Enemy types: stats, attack, `keep` (a ranged enemy's distance). |
| `data/abilities.json` | Abilities: `target` (self, ally, point), cooldown and their numbers. |
| `data/rooms.json` | Rooms: size, pillars, crew start, spawn points, waves. |

## Saves
None yet (0.4: a run saves at each lift).

## Demo arguments
See the top of `scripts/main.gd`: seed, time, control, stance, aim, mouse, paused,
menu, zoom, cover, bench.

## Tests
| File | What it proves |
|---|---|
| `tests/test_fights.gd` | The crew wins on its own on Defensive and Aggressive from six seeds, mostly with nobody wrecked; Hold holds and Follow follows. |
| `tests/test_main.gd` | Clicks: take control, move, attack, hand back, one driven at a time, pause stops the fight but not orders, stances, abilities and aiming, demo arguments. |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every keyboard shortcut also has an on-screen button, and no key does two things. |
