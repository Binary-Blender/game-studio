# Rustline: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Window mode, text size and calm effects (volumes are kept for when sound arrives), saved to `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | The optional keyboard shortcuts (Esc, F11, Space, Z, Q, E); each duplicates an on-screen button. |
| `Saves` (`autoload/saves.gd`) | The battle in progress, written safely (see Saves). |
| `main.tscn` (`scripts/main.gd`) | Switches between the title and the battle, handles the shortcuts and demo arguments, measures `--demo-bench`. |
| `scripts/ui/title.gd` | Continue, New battle (asks before replacing one), Settings, Fullscreen, Quit, over the battlefield; `cover_mode()` makes the Arcade cover. |
| `scripts/game.gd` | A battle being played: the top bar (round, scrap, Vell's meter and Overclock, view turn and zoom, enemy speed, Undo, End turn, Menu), the info card, the forecast card, the action buttons after a move, the build card, banners, pause and end cards. Its modes: idle, move (a unit picked), act (moved), build, enemy, over. The enemy's turn runs one AI action at a time from `_process`, waiting for each animation. |
| `scripts/board.gd` | The isometric battlefield: blocks at their heights, turned in quarters (`turn_view()`), zoom and pan; buildings, code-drawn placeholder units with flags (square for you, pennant for the enemy); the lit tiles, the path and the effects (moves glide, lunges, hit flashes, damage pops, wreck smoke). `cell_at()` turns a click into a cell (unit bodies first, then the top faces front to back). |
| `scripts/rules/battle.gd` | Every rule: the map, units, buildings, scrap, turns; moving (`reach()`, `move_unit()`, `undo_move()`), fighting (`forecast()`, `attack()`), `capture()`, `build()`, `use_ability()`, `end_turn()`, how a battle ends, and saves. Appends `events` for the game to animate. |
| `scripts/rules/ai.gd` | The AI: `next_action()` picks the best thing any ready unit can do (attack value in scrap against next turn's danger, scaled by the odds), then builds, then ends; `apply()` carries an action out. It plays the enemy, and the player's side in the walkthrough test. |
| `scripts/db.gd` | Reads `data/rules.json` and `data/maps/*.json` once. |
| `scripts/ui/style.gd`, `settings_panel.gd` | The palette and widget builders (from Iron East, recoloured); the settings card. |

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
| `--demo-screen=game\|select\|forecast\|build\|pause\|settings\|over\|live` | What to show: a picked unit, the attack forecast, the build card, the menus, the end card, or the AI playing both sides in real time (for the bench). |
| `--demo-turn=N`, `--demo-zoom=Z` | Turn the view N quarters; zoom (1-3). |
| `--demo-text=large` | Large text for this run. |
| `--demo-bench=SECONDS` | Frame times, then quit. |
| (none) | The title. `--demo-screen=cover` makes the cover (record at 1280 × 720, crop the middle 480 × 720, scale to 600 × 900). |

## Tests
| File | What it proves |
|---|---|
| `tests/test_rules.gd` | Outpost is fair; moving (costs, cliffs, water, ruins, friends and enemies, undo); damage, the forecast matching the result, counters; ranged units and high ground; capturing and income; building; Overclock; turns; every way a battle ends; saves. |
| `tests/test_ai.gd` | The walkthrough: every AI action is legal, the bot beats the enemy AI within 40 rounds with its commander alive, the AI decides quickly, and an idle player loses. |
| `tests/test_screens.gd` | Played with the mouse: clicks land on the right tile at every view turn, pick-move-undo-wait, capture, build, attack with the forecast, Overclock, End turn's question, the enemy's turn, pause, save and continue, the end card, demo arguments. |
| `tests/test_saves.gd` | Save and load, the backup after damage, the damaged file kept, finished battles dropped. |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every keyboard shortcut also has an on-screen button, and no key does two things. |
