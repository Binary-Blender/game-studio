# Boomtown: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## The split

**Rules** (`scripts/city/city.gd`) know nothing about the screen. **The board**
(`scripts/board.gd`) draws a city and turns the mouse into `city.click()`. **The
screens** (`scripts/game.gd`, `scripts/ui/title.gd`) connect them and explain things.
So tests and the walkthrough bot play the real rules without a window.

## Scenes, scripts and autoloads
| Name | What it owns |
|---|---|
| `main.tscn` (`scripts/main.gd`) | Switches between the title and a level; the Esc/F11 shortcuts; demo arguments. |
| `scripts/ui/title.gd` | Title and level select: the bot-built town behind, a card per level (stars, best, locked), Fullscreen, Quit. `cover_mode()` makes the Arcade cover. |
| `scripts/game.gd` | One level: intro card, HUD, toolbar, hover info line, pause, results (records progress). |
| `scripts/art.gd` | The building sprites from `art/buildings/manifest.json`: which design and side each lot shows. |
| `scripts/board.gd` | Isometric drawing (building sprites, or code-drawn blocks without art; ground, roads, smoke, flames, see-through buildings in front of the hovered tile), turning the view (`turns`, `to_view`/`from_view`: the city never changes, only how it's laid out), mouse input (fires are clicked by their flames), drag painting, score popups, hover outline and radius tint, preview cache. |
| `scripts/city/city.gd` | Every rule: placing, bulldozing, roads reaching the highway, what each zone needs, growth on a fixed 0.25 s tick, coins, score, combo, fires, win/lose, stars, previews. |
| `scripts/city/bot.gd` | The walkthrough bot: a simple street-grid plan built as coins allow, fires put out after 1.5 s. |
| `scripts/db.gd` | Loads `data/*.json` once. |
| `scripts/ui/style.gd` | Palette, fonts (Bahnschrift), theme, label/button/panel/star builders. |
| `Settings` (`autoload/settings.gd`) | Window mode and the master, music and effects volumes (driving the buses in `default_bus_layout.tres`), saved to `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | The optional keyboard shortcuts (Esc, F11, Q/E to turn); each duplicates an on-screen button. |
| `Audio` (`autoload/audio.gd`) | Plays sounds by id from `audio/manifest.json` on the Effects bus (a pool of 12 players, a minimum gap per sound) and the music on the Music bus; music isn't started in headless runs. |
| `scripts/ui/settings_panel.gd` | The Settings card (master/music/effects sliders, fullscreen), from the title and the pause menu. |
| `Progress` (`autoload/progress.gd`) | Best score and stars per level, in `user://saves/progress.json` (safe write, `.bak`). |

## Data
- `data/buildings.json`: `tools` (name, kind, cost, hint), `zones` (population, income
  and points per stage, as 4-entry arrays from empty lot to stage 3), and `rules`
  (growth time, radii, shop/factory thresholds, combo window/step/max, fire points,
  time bonus). Every gameplay number lives here.
- `data/levels.json`: `levels`, in order: id, name, blurb, size `[w, h]`, entries (highway
  tiles on the edge; the bot builds from the first), time, target population, starting
  coins, tools, stars `[two, three]` score thresholds, fires (`first`, `every`, `burn`
  seconds, or null).

## Art
- `art_src/toytown.py` is the Blender kit: a 2:1 isometric orthographic camera matched
  to the board (one tile = a 128 x 64 px diamond centred on the anchor (112, 300) of a
  224 x 336 canvas; board cell (x, y) is Blender (x, -y)), a screen-fixed sun, a shadow
  catcher, and box/gable/cylinder/window helpers.
- `art_src/buildings.py` models five designs per zone and stage (four power plants and
  four parks) and renders each from
  four sides to `art/buildings/<zone>_<stage>_<design>_<side>.png`, plus `manifest.json`
  (per side: the drawn top, in px above the anchor, and chimney points for smoke).
  `-- names` re-renders just those. All 53 take about 12 minutes on the laptop; hold
  the GPU lock. Turn a tilted part with `tilt(obj, angles, pivot)`, not
  `rotation_euler`, which turns it about the tile centre. A smoky type's designs need
  `smoke` markers; homes, shops and parks don't smoke.
- `art/shaders/ground.gdshader` textures the board's ground layer (noise on grass and
  asphalt, moving light on anything clearly blue: water); `sky.gdshader` is the
  gradient behind it (`Style.sky()`). Neither uses texture files.
- `scripts/art.gd` picks a lot's design and facing from its cell (stable), and the side
  from `(map turn + facing) % 4`. `board.building_height()` (the sprite's top, scaled)
  places badges and flames and sizes the fire hit-box. `board.occludes()` decides
  which buildings fade while a tile behind them is hovered. Missing art falls back to
  the code-drawn blocks.

## Performance
- The ground layer is batched: every tile's diamonds go into one
  `canvas_item_add_triangle_array` call and road markings, waves and railings into
  two `draw_multiline_colors` calls (drawing tile by tile was ~1,000 calls, 8 ms on
  16 x 16). Badges redraw only when `_badge_signature()` (which lots show which need)
  changes, and their text is a cached `TextLine`. `Art.warm()` loads every building
  texture when a level starts.
- The city caches `missing()` per lot and the power/smoke/park reach maps, rebuilt when
  `version` changes; `preview()` drops the cache around its temporary change.
- The board draws in cached `Layer` children, bottom to top: `ground` (redrawn when
  `city.layout_version` changes: building or bulldozing, or the map turns), `hover`
  (the radius tint), `buildings` (when `city.version` or the hovered tile changes),
  `badges` (when `city.version` changes), `effects` (smoke, flames, fire timers, the
  hover outline, popups: every frame). Godot keeps a layer's drawing until it's
  redrawn, so an unchanged layer costs nothing.
- `--demo-bench=SECONDS` prints the average and 95th-percentile frame time, dropped
  frames (over 20 ms with vsync on) and the board's draw time, then quits.
  `--demo-screen=live` keeps the bot building in real time, for benchmarking play.
- Quitting goes through `Audio.quit_game()`, which stops the music first (quitting
  mid-song otherwise logs a leaked playback at exit).

## Sound
- `audio/src/make_audio.py` (numpy, pinned) synthesises `audio/sfx/*.wav` from recipes
  with fixed seeds: a rerun is byte-identical. It prints each sound's peak and RMS.
- `audio/manifest.json`: `sounds` (id → file, `volume_db` trim, `min_gap_ms`) and
  `music` (id → file). The theme's looping is set in its `.mp3.import`.
- `Game.sound_for(event)` maps city events to `[id, pitch]`; growth pops climb with the
  combo and stage. The level also plays combo-up, the countdown ticks, errors and turns.
- Buses: Master, Music, Effects (`default_bus_layout.tres`).

## Terrain, structures and power
- A level's optional `terrain` (rows of `.` grass, `~` water, `=` highway over water)
  sets tile `type` and the persistent `water` flag. `cost_of()` prices a road on water
  as `bridge_cost`; bulldozing it restores `"water"`.
- `STRUCTURES` (`power`, `park`) are placed at level 1, never grow, earn or score, and
  can't burn. `SMOKY` (factory at stage 1+, power) drives `smoky_near()`; `by_park()`
  cancels smoke for a home a park touches.
- With `"power": true`, `missing()` returns "power" (after "road") unless `powered()`:
  a road-connected plant within `power_radius`. `grant` adds coins per second in
  `income_per_second()`.
- The bot builds a main street from every highway, cross streets (no water), bridges
  only toward land, sites plants to cover all lots while smoking the fewest homes
  (each placed just before the lots it serves), and parks beside smoky homes.

## Hills and trouble
- Terrain `^` sets `tile.hill`: `cost_of()` multiplies by `hill_cost_factor`, `_grow()`
  multiplies points by `hill_points_factor`. Bulldozing keeps the hill.
- Trouble is scheduled like fires from level data (`fires`, `blackouts`, `jams`), each
  with its own `_next_*` time; a trouble that finds no target waits a second.
  `tile.broken` (> 0: seconds a plant has been out) removes the plant from the power
  map in `_refresh_cache()`. `tile.jam` (> 0: seconds left) marks cells within
  `jam_radius` as `_jammed`, giving the "traffic" need. Every change bumps `version`.
- `click()` checks trouble first (fire, broken plant, jam) whatever the tool. The bot's
  `act()` fixes trouble after its reaction delay.
- The board draws hills in the batched ground, and sparks, cars and `_trouble_badge()`
  in the effects layer; `cell_at()` counts a broken plant's sparks as the plant.

## Endless mode and high scores
- The endless mode is the index one past the last level. `scripts/city/mapgen.gd`
  builds its level from `levels.json` `endless` plus a seed: a river from the west
  edge to the east, two or three hills, a highway on each bank (always on land).
- `city.gd`: `endless: true` skips the target; each `milestone` of population adds
  `extra_time` (the `milestone` event); `_gap()` shrinks trouble gaps to
  `min_gap_factor` over `escalate_seconds`; time running out sets state `"ended"`.
- `Progress` save version 2: each level has `top` (five `{score, stars, date}`, best
  first); a version-1 save loads with its best as the only entry. `record()` sets
  `last_rank`, which the results card's table highlights. `unlocked()` opens Endless
  with a star on its `unlock_after` level.

## 500 Towns
- The index two past the last level. `scripts/city/towns.gd` builds town N from
  `levels.json` `towns`: every `[first, last]` pair is slid by `difficulty(N)` (0 at town
  1, 1 at the last); `kind_for()` picks the land (river, twin, lake, coast, dry) from the
  seed, `name_for()` gives a unique name (29 starts x 23 ends, both prime), and
  `trouble_for()` adds each trouble from its `from` town. `mapgen.town_land()` draws the
  map, with the highways on different banks wherever there are banks.
- The target and par come from `data/towns.json` (`[seed, target, par]` per town),
  made by `data/make_towns.gd` (about 5 minutes): `Towns.par_for()` has the bot play the
  whole clock, takes its population at `par_fraction` of it (rounded down to 10) as the
  target and the moment it got there as par, so the bot always wins with
  `time - par` to spare. A seed where that's under `min_target` is skipped.
  `tests/test_towns.gd` replays a spread of towns and fails if any no longer matches,
  so **rerun the maker after changing the rules, the towns settings, mapgen or the bot**.
- `Towns.jump()`: towns moved up on a win, by the clock as shown (whole seconds) against
  `par x jumps[i][0] x jump_tighten`; the bot, at par, always gets 1.
- Generated levels (endless and towns) say `generated: true`, which makes the bot put its
  first power plant near the highway.
- `Progress` save version 3 adds `towns: {town, highest, built, done}`; `record_town()`
  moves up, never past the last town; an older save starts at town 1. The game screen
  records a won town instead of a level score (towns keep no top-five table).

## Undo and accessibility
- `city.begin_stroke()` (the board calls it on every press) starts a stroke; `click()`
  records each tile's before and after; `undo()` restores the befores and refunds, but
  only within `undo_seconds` and while each tile is as the stroke left it.
- `City.setup()` deep-copies its level and rules, so nothing can change shared data.
- `Settings.text_scale` (1.0 or 1.25) and `Settings.calm`. `Style.px()` puts an 18 px
  floor and the text scale on every label, button, badge and popup. A text-size change
  rebuilds the title (`main.show_title`) or the level's HUD (`game.rebuild_ui()`, which
  keeps the city, tool, turn and card).

## Rules worth knowing
- A lot grows one stage every `growth_seconds` while `missing()` returns "", and loses
  progress at half speed while it doesn't. Needs: see the table in `docs/design.md`.
- "Nearby" is a square radius. Roads count only if they connect to a highway tile
  (`road_connected`); unconnected roads are tinted red.
- Combo: each growth within `combo_window` of the last extends the chain; the
  multiplier is `1 + (chain - 1) / combo_step`, capped at `combo_max`.
- Fires pick a random grown building (seeded RNG); a fire that finds nothing waits a
  second. Clicking a fire with any tool puts it out.
- Winning ends the level at once and adds `time_bonus_per_second` × seconds left.

## Saves
`user://saves/progress.json`: `{"version": 3, "levels": {id: {"stars", "best", "top"}},
"towns": {"town", "highest", "built", "done"}}`.
Written to `.tmp`, the old file kept as `.bak`, then renamed into place; a damaged file
falls back to the `.bak`. Tests use `user://test_saves/`, demo runs `user://demo_saves/`.

## Demo arguments
| Argument | What it shows |
|---|---|
| `--demo-level=N` | Level N (1-based), on a fixed seed; one past the last is Endless, two past is 500 Towns |
| `--demo-town=N` | With 500 Towns, town N (default 1) |
| `--demo-play=SECONDS` | The bot plays that long first, instantly |
| `--demo-screen=game\|intro\|pause\|settings\|results` | Which screen to hold on (default: game) |
| `--demo-tool=shop` | Selects a tool |
| `--demo-hover=X,Y` | Hovers a cell: outline, radius tint and the info line |
| `--demo-turns=N` | The map turned N quarter turns |
| `--demo-screen=live` | The bot keeps building in real time |
| `--demo-bench=SECONDS` | Measures frame times, prints them, quits |
| `--demo-screen=cover` (no level) | The logo over the town, for `cover.png` |

## Tests
| File | What it proves |
|---|---|
| `tests/test_rules.gd` | Each rule on small hand-built cities: placing, roads, homes, smoke, shops, factories, previews, combos, fires (seeded), the clock, stars. |
| `tests/test_data.gd` | The data files fit together (tools exist, highways on the edge, stars ascend). |
| `tests/test_walkthrough.gd` | The bot wins every level with time to spare, and scores below two stars (prints its scores for tuning). |
| `tests/test_screens.gd` | Title cards and unlocking, building with real mouse events, drag painting (and across the HUD), clicking fires by their flames, turning the map (picking at all four turns, buttons, Q), hover info, Esc pause, results saving. |
| `tests/test_towns.gd` | 500 Towns: a row, seed and name per town, the same number makes the same town, the ladder gets harder, the jump rule (by the shown clock, tightening), saves (old, clamped, damaged), playing a town through the screens, and the bot replaying a spread of towns to the table's exact target and par. |
| `tests/test_progress.gd` | Saves round-trip, backups rescue a damaged file, values are clamped, levels unlock in order. |
| `tests/test_audio.gd` | Every sound exists and is used, buses and volume settings, rate limiting, event-to-sound mapping, a live level's sounds, the theme loops, the Settings panel (on a test file). |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every keyboard shortcut also has an on-screen button, and no key does two things. |
