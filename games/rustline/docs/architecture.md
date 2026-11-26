# Rustline: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Window mode, the three volumes (each drives its audio bus), text size and calm effects, saved to `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | The optional keyboard shortcuts (Esc, F11, Space, Z, Q, E); each duplicates an on-screen button. |
| `Saves` (`autoload/saves.gd`) | The battle in progress, written safely (see Saves). |
| `Audio` (`autoload/audio.gd`) | Plays sounds by id (`Audio.play(id)`, see Sound) on the Effects bus from a pool of 12 players, and music (`Audio.play_music(id)`) on the Music bus. Closing the window quits through `quit_game()`, which stops every sound first. |
| `main.tscn` (`scripts/main.gd`) | Switches between the title and the battle, handles the shortcuts and demo arguments, measures `--demo-bench`. |
| `scripts/ui/title.gd` | Continue, New battle (asks before replacing one), Settings, Fullscreen, Quit, over the battlefield; `cover_mode()` makes the Arcade cover. |
| `scripts/game.gd` | A battle being played: the top bar (round, scrap, Vell's meter and Overclock, view turn and zoom, enemy speed, Undo, End turn, Menu), the info card, the forecast card, the action buttons after a move, the build card, banners, pause and end cards. Its modes: idle, move (a unit picked), act (moved), build, enemy, over. The enemy's turn runs one AI action at a time from `_process`, waiting for each animation. |
| `scripts/board.gd` | The isometric battlefield: code-drawn blocks at their heights (with dirt, scrub and rock layers), turned in quarters (`turn_view()`), zoom and pan; the Blender buildings, ruins and robots (see Art) with flags (square for you, pennant for the enemy) and the HQ star; robots face their last move or attack (`facing`, `facing_of()`), else the enemy's HQ. The lit tiles, the path and the effects (moves glide, lunges, muzzle flashes, artillery shells that land before the hit, sparks, damage pops, wreck smoke). `cell_at()` turns a click into a cell (unit bodies first, then the top faces front to back). |
| `scripts/art.gd` | Reads `art/units/manifest.json` and `art/structures/manifest.json`; `unit(type, side, heading)` and `structure(kind, turn, pick)` return a sprite, `unit_icon()` a robot cropped for the build card (or {} without art, and the board draws code shapes); `warm()` loads every texture at startup. |
| `scripts/rules/battle.gd` | Every rule: the map, units, buildings, scrap, turns; moving (`reach()`, `move_unit()`, `undo_move()`), fighting (`forecast()`, `attack()`), `capture()`, `build()`, `use_ability()`, `end_turn()`, how a battle ends, and saves. Appends `events` for the game to animate. |
| `scripts/rules/ai.gd` | The AI: `next_action()` / time-sliced `think()` picks the best thing any ready unit can do (attack value in scrap against next turn's danger as a share of the unit's health, scaled by the odds including banked scrap; ground units measure distance by walkable paths, guns seek cells they can fire from next turn, menders seek hurt friends, nobody parks on its own factory), then builds (units scored by what they'd destroy before falling against the enemy's army, varied, saving up for a much better unit), then ends; `apply()` carries an action out. It plays the enemy, and the player's side in the walkthrough test. |
| `scripts/db.gd` | Reads `data/rules.json` and `data/maps/*.json` once. |
| `scripts/ui/style.gd`, `settings_panel.gd` | The palette and widget builders (from Iron East, recoloured; a button press clicks); the settings card (Master, Music and Effects volume, fullscreen, text size, calm effects). |

## Data
- `data/rules.json`: `units` (id, name, cost, move, class foot/wheels/treads, range
  [min, max], captures, ranged, commander, about), `buildable`, `damage[attacker][defender]`
  (hit points off a full-health target on open ground), `terrain` (by map character: name,
  cost per class, 0 = can't enter; defence; building kind), `income` per building kind,
  `commanders` (name, ability, charge, bonus_move), and the numbers: hp 10, max_defence,
  height_defence, capture_points, starting_scrap.
- `data/maps/<id>.json`: `tiles` (one character a cell), `heights` (a digit a cell, 0-3),
  `buildings` ([x, y] and owner: 0 you, 1 enemy, -1 nobody), `units` (type, side, cell),
  `commanders` (the two sides'). Outpost is 180-degree symmetric (a test checks).

## Art
Blender scripts in `art_src/` ([stack/04](../../../stack/04-art-and-audio.md)), run with
the pinned Blender under the GPU lock:
- `kit.py`: the camera (true 2:1 isometric, matching the board), light, shadow catcher,
  materials and shapes, adapted from Iron East's `toytown.py`. A tile is 256 px wide.
- `robots.py` → `art/units/<type>_<side>_<heading>.png`: the nine robots in each side's
  colours (Vell's crest and Grist's horns differ), with rust and bolts, from four
  headings (k × 90° from board +x toward +y). The board draws them at `UNIT_SCALE`.
- `structures.py` → `art/structures/<kind>_<design>_<turn>.png`: the headquarters,
  factory, two salvage yards and three ruins, in neutral colours from four sides, with
  `flag` and `star` points for the board to draw the owner on.
Each folder's `manifest.json` gives the canvas, anchor and tile scale. Re-render after a
model change, look at every sprite, then `--import` (Linux Godot headless).

## Sound
Played from `game.gd`'s `sound()` as battle events arrive (moves by class, hits or
artillery, wrecks, captures, builds, Overclock, the turn horns and income, win or lose).
From Iron East's ([stack/04](../../../stack/04-art-and-audio.md)). `audio/manifest.json`
maps ids to files under `audio/` with a `volume_db` trim and a `min_gap_ms` (a sound
played again sooner is skipped, so the enemy's turn doesn't pile up). An unknown id is
skipped with a warning, once. Buses (`default_bus_layout.tres`): Master, Music, Effects.
- **Effects** are synthesised by `audio/src/make_audio.py` (numpy, pinned in the repo's
  `requirements.txt`; fixed seeds, so a rerun is byte-identical) into `audio/sfx/*.wav`:
  `click`, `error`, `select`, `move_foot`, `move_wheels`, `move_treads`, `move_air`,
  `hit`, `artillery`, `wreck`, `capture_tick`, `captured`, `income`, `build`, `ability`,
  `repair`, `your_turn`, `enemy_turn`, `win`, `lose`. Change a recipe, rerun, and check
  that git shows only the files you meant to change.
- **Music:** none yet (`docs/music-brief.md` asks the owner for a title theme and a battle
  loop). `Audio.play_music("theme")` returns false and warns once until a track is in
  the manifest's `music`.

## Saves
`user://saves/battle.json` (`%APPDATA%\BinaryBlender\Rustline\saves\`): `{"version": 1,
"battle": Battle.to_dict() or null}`, saved at the start of each of your turns and on
leaving. Written to `.tmp` and renamed; the previous copy is kept as `.bak` and loaded if
the main file is damaged; a damaged file is renamed `.damaged-<time>`, never deleted. A
finished battle is dropped. A save names its map; units and building states load onto it.

## Demo arguments
| Argument | What it shows |
|---|---|
| `--demo-play=ROUNDS` | A new battle with the AI playing both sides that many rounds first. |
| `--demo-screen=game\|select\|forecast\|build\|pause\|briefing\|settings\|over\|live` | What to show: a picked unit, the attack forecast, the build card, the menus, the briefing, the end card, or the AI playing both sides in real time (for the bench). |
| `--demo-turn=N`, `--demo-zoom=Z` | Turn the view N quarters; zoom (1-3). |
| `--demo-text=large` | Large text for this run. |
| `--demo-bench=SECONDS` | Frame times, then quit. |
| (none) | The title. `--demo-screen=cover` makes the cover: the two sides facing off at the western bridge (record at 1280 × 720, crop the middle 480 × 720, scale to 600 × 900). |

## Tests
| File | What it proves |
|---|---|
| `tests/test_rules.gd` | Small hand-made maps for the later units: flyers (any tile at cost 1, no cover, who can hit them), siege range, menders (who, when, how much), the forecast matching attack() for every pairing, saves with every type. Outpost is fair; moving (costs, cliffs, water, ruins, friends and enemies, undo); damage, the forecast matching the result, counters; ranged units and high ground; capturing and income; building; Overclock; turns; every way a battle ends; saves. |
| `tests/test_ai.gd` | The walkthrough at three caution settings (bot vs enemy AI): every AI action is legal, the bot wins within 40 rounds with its commander alive; both sides build a mixed army (three or more kinds, two of the later four, no kind over two in three), lancers/flyers/siege walkers attack, menders mend; the AI decides quickly; an idle player loses. |
| `tests/test_art.gd` | Every robot and structure sprite exists from every side; facing (rest, moving, attacking); shells keep the board busy and wrecks wait for them; picking and the turn horns play their sounds. |
| `tests/test_screens.gd` | Played with the mouse: clicks land on the right tile at every view turn, pick-move-undo-wait, capture, build, attack with the forecast, Overclock, End turn's question, the enemy's turn, pause, save and continue, the end card, demo arguments. |
| `tests/test_saves.gd` | Save and load, the backup after damage, the damaged file kept, finished battles dropped. |
| `tests/test_audio.gd` | Every manifest id has its file and loads, no stray files, the buses exist, min gaps, unknown ids and the missing theme are skipped, the volume sliders drive the buses and save. |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every keyboard shortcut also has an on-screen button, and no key does two things. |
