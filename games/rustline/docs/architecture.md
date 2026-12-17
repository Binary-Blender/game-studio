# Rustline: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Window mode, the three volumes (each drives its audio bus), text size and calm effects, saved to `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | The optional keyboard shortcuts (Esc, F11, Space, Z, Q, E); each duplicates an on-screen button. |
| `Saves` (`autoload/saves.gd`) | The battle in progress (with its mission id) the campaign progress and the skirmish top fives (`skirmish_score()`, `record_skirmish()` returning the place; entries keep their theme and enemy, rust and Grist for older ones), each written safely (see Saves); `record_win()` grades a won mission and returns what changed (grade, new best, unlocks, rank). |
| `Audio` (`autoload/audio.gd`) | Plays sounds by id (`Audio.play(id)`, see Sound) on the Effects bus from a pool of 12 players, and music (`Audio.play_music(id)`) on the Music bus. Closing the window quits through `quit_game()`, which stops every sound first. |
| `main.tscn` (`scripts/main.gd`) | Switches between the title, the campaign screen, the skirmish screen, the Field guide (`show_guide(tab)`) and a battle (`start_skirmish()`: the generated map in its theme (Outpost always rust), the commander and the chosen enemy commander and their ranks, the AI's caution from the difficulty) (`start_mission()` builds the battle options: commander, ranks, mission), handles the end card's Next mission / Try again / Campaign, the shortcuts and demo arguments, measures `--demo-bench`; the window can't shrink below 1024 × 576. |
| `scripts/ui/title.gd` | Continue (names the mission), Campaign (its tooltip names the acts from the data), Skirmish (opens the skirmish screen), Field guide beside Settings (one row), Fullscreen, Quit, over the battlefield; `cover_mode()` makes the Arcade cover. |
| `scripts/ui/guide.gd` | The Field guide: a page list (How to win, Units, Terrain, Buildings, Commanders) and a page that scrolls with the wheel; Back/Close or Esc (it takes Esc itself) emits `closed`. All from the data: each unit's strong and weak lines from the damage table (`strong_against()`: hits of `STRONG_MIN` (4) or more, else "Not built to fight"; `weak_against()`, `cant_hit()`, `safe_from()`, `unit_lines()`), terrain swatches in the battle's palette (`palette`) with the structure sprites, incomes, who joins in which act (`join_acts()`, from the campaign's unlocks) and each warlord's act (`enemy_acts()`, from the missions' maps). From the title it's a page of its own (main's `show_guide()`); from the pause card an overlay (`standalone = false`). |
| `scripts/ui/campaign.gd` | The campaign screen: the act (with `progress_text()`: the act's number, wins and S grades), its missions as cards (locked, open, won with grade and rounds), the picked mission's briefing and S target, the commander or a choice of the unlocked ones (portrait, rank stars, ability), Start (asks before replacing a battle), Back. |
| `scripts/ui/skirmish.gd` | The skirmish screen (docs/skirmish.md): map size or Outpost, style, seed (New map, or typed), commander (Vell and the campaign's unlocked ones), enemy commander (Grist, Sable, Marrow), difficulty, a small preview of the map with its theme (Frontier, City, Frost; not for Outpost) under it, that map's top five, Start (asks before replacing a battle), Back. |
| `scripts/game.gd` | A battle being played: the top bar (left, may clip: round and whose turn, scrap, the commander, rank stars, the ability button with its meter as a strip; pinned right: view turn and zoom, the enemy-speed arrows (one steady, two fast; drawn), End turn (reads "N unmoved: end?" before ending with units unmoved, "Enemy moving…" on their turn), Menu; `_fit_top_bar()` drops "· Your turn", then the stars, if the left part wouldn't fit), disabled buttons say why in their tooltips (the ability's charge or what's in the way, a unit's missing scrap), a new text size from the pause card's Settings rebuilds the HUD (`rebuild_hud()`, the battle kept), the info card, the forecast card, the action buttons after a move, the build card, banners, pause and end cards (the pause card's Field guide opens the guide over the battle with `open_guide()`, hiding the card, which still holds the battle, until `close_guide()`; a mission's briefing shows its title and story; its end card the grade, unlocks and ranks; a skirmish's briefing names the enemy commander and their ability, its end card the score, its parts and the top five; `saved_map()` rebuilds a skirmish's map from its seed in its theme on Continue; `skirmish_settings()` reads an older save as rust against Grist). Capture / Wait / Undo move (Undo move carries the Z shortcut) sit right of the info card, or above it if there's no room. Its modes: idle, move (a unit picked), act (moved), build, enemy, over. The enemy's turn runs one AI action at a time from `_process`, waiting for each animation. |
| `scripts/board.gd` | The isometric battlefield: code-drawn blocks at their heights (with dirt, scrub and rock layers; each top is drawn with an invisible alpha tag, `GROUND_TAG` or `WATER_TAG`, which `art/shaders/ground.gdshader` looks for to add grain or moving light, pinned to the tiles by `origin` and `half`, leaving sprites in the same pass untouched), turned in quarters (`turn_view()`), zoom and pan; the Blender buildings, ruins and robots (see Art) with flags (square for you, pennant for the enemy) and the HQ star; each commander drawn as its own model (`unit_sprite()`); a faint shield over a side under Bulwark; robots face their last move or attack (`facing`, `facing_of()`), else the enemy's HQ. The lit tiles, the path and the effects (moves glide, lunges, muzzle flashes, artillery shells that land before the hit, sparks, damage pops, wreck smoke). `cell_at()` turns a click into a cell (unit bodies first, then the top faces front to back). Map themes (`_use_theme()` once per draw: `_city`, `_frost`): city pavement, asphalt and canals; frost snow, packed-snow roads with ruts, black water with an ice rim and floes, rock cliffs with icicles; on frost maps a light snowfall over the board (clipped to its outline; `snowing()`: off with calm effects, about 0.1 ms a frame). The hover outline and path take the theme's `mark` colour (dark on snow). |
| `scripts/art.gd` | Reads `art/units/manifest.json` and `art/structures/manifest.json`; `unit(type, side, heading)` and `structure(kind, turn, pick)` return a sprite, `unit_icon()` a robot cropped for the build card and portraits, `unit_type()` the commander's own sprite id (or {} without art, and the board draws code shapes); `warm()` loads every texture at startup. |
| `scripts/rules/battle.gd` | Every rule: `setup(map, rules, options)` (options: commanders, ranks, mission, skirmish {seed, size, style, difficulty}; a map may set `buildable` and `starting_scrap`), the map, units, buildings, scrap, turns; moving (`reach()`, `move_unit()`, `undo_move()`), fighting (`forecast()`, `attack()`, exact under Bulwark), `capture()`, `build()` from `buildable()`, the commanders' abilities (`ability()` scaled by rank, `use_ability()`: overclock, patchwork, barrage, bulwark), `end_turn()`, how a battle ends, and saves (version 2; 0.3 saves still load). Appends `events` for the game to animate. |
| `scripts/rules/ai.gd` | The AI: `next_action()` / time-sliced `think()` picks the best thing any ready unit can do (attack value in scrap against next turn's danger as a share of the unit's health, scaled by the odds including banked scrap; ground units measure distance by walkable paths, guns seek cells they can fire from next turn, menders seek hurt friends, nobody parks on its own factory), uses its commander's ability when it pays (Overclock with three units ready, Patchwork after heavy damage, Barrage on three targets or a hurt commander, Bulwark when many units are threatened), then builds (units scored by what they'd destroy before falling against the enemy's army, varied, saving up for a much better unit), then ends; `apply()` carries an action out. It plays the enemy, and the player's side in the walkthrough test. Its `_reach_cells()` mirrors `Battle.reach()` on precomputed grids (7× faster), and test_ai checks they agree: change both together. |
| `scripts/rules/mapgen.gd` | `generate(seed, size, style)`: a skirmish map from a seed (docs/skirmish.md): deterministic, 180-degree symmetric, every move class can reach every building, retried on a derived seed until valid; under 10 ms for a large map. Preloaded (no `class_name`). |
| `scripts/db.gd` | Reads `data/rules.json`, `data/maps/*.json` and `data/campaign.json` once; `missions()`, `mission()`, `next_mission()`, `commander()`. Also the skirmish settings: `DIFFICULTY`, `SKIRMISH_PAR`, `SKIRMISH_THEMES` and `THEME_NAMES`, `SKIRMISH_ENEMIES`, `skirmish_map()` (with a theme: only the map's `theme` key, never its ground), `skirmish_theme()`/`skirmish_enemy()` (rust and Grist for anything unknown). |
| `scripts/ui/style.gd`, `settings_panel.gd` | The palette and widget builders (from Iron East, recoloured; a button press clicks); the settings card (Master, Music and Effects volume, fullscreen, text size, calm effects). |

## Data
- `data/rules.json`: `units` (id, name, cost, move, class foot/wheels/treads, range
  [min, max], captures, ranged, commander, about), `buildable`, `damage[attacker][defender]`
  (hit points off a full-health target on open ground), `terrain` (by map character: name,
  cost per class, 0 = can't enter; defence; building kind), `income` per building kind,
  `commanders` (name, ability, ability_name, charge, amount, per_rank, radius for Barrage, about), and the numbers: hp 10, max_defence,
  height_defence, capture_points, starting_scrap.
- `data/campaign.json`: acts of missions (docs/campaign.md): each mission's map, title,
  briefing, commander (or null for a choice), par and unlocks; the last mission's
  `epilogue` shows on its end card (titled Campaign complete on the first win).
- `data/maps/src/make_missions.py` writes m01-m05 from grids and checks every move class
  can reach the enemy's headquarters; its `main(missions)` is shared (theme, commanders,
  `reach_also`), and `make_act_two.py` (m06-m10) and `make_act_three.py` (m11-m15) use it;
  `playtest.gd -- m02 [all]` and `watch.gd -- m03 [rounds] [map] [commander] [bot caution]`
  (run with `godot --headless --path . -s res://data/maps/src/<tool>.gd`) tune them.
- `data/maps/<id>.json`: `tiles` (one character a cell), `heights` (a digit a cell, 0-3),
  `buildings` ([x, y] and owner: 0 you, 1 enemy, -1 nobody), `units` (type, side, cell),
  `commanders` (the two sides'), and optionally `theme` (`rust`, `city`, `frost`; the board's
  ground palette from `Style.theme_colours()`, docs/campaign.md), `buildable`,
  `starting_scrap`. Outpost is 180-degree symmetric (a test checks). `watch.gd` plays a
  mission at its enemy rank.

## Art
Blender scripts in `art_src/` ([stack/04](../../../stack/04-art-and-audio.md)), run with
the pinned Blender under the GPU lock:
- `kit.py`: the camera (true 2:1 isometric, matching the board), light, shadow catcher,
  materials and shapes, adapted from Iron East's `toytown.py`. A tile is 256 px wide.
- `robots.py` → `art/units/<type>_<side>_<heading>.png`: the nine robots in each side's
  colours (Vell's crest and Grist's horns differ; each commander, Sable and Marrow included, has
  its own model; Marrow's is bigger, a hunched siege engine, still on one tile), with rust and bolts, from four
  headings (k × 90° from board +x toward +y). The board draws them at `UNIT_SCALE`.
- `structures.py` → `art/structures/<kind>_<design>_<turn>.png`: the headquarters,
  factory, two salvage yards and three ruins, plus the city's `ruins_city` (four block
  shells) and `yard_city` (two car lots), and the frost's `ruins_frost` (four snow-heaped
  war-machine wrecks) and `yard_frost` (a crane over a scrap stack, a heap of crushed
  hulks), in neutral colours from four sides, with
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
- **Music:** the owner's Suno tracks, in the manifest's `music`: `theme` ("Dust and
  Gears", title, settings and briefing screens) and `battle` ("Piston Pulse", battles).
  Each `.import` sets `loop=true`; the battle loop's `loop_offset=4.66` skips its quiet
  two-bar intro on every repeat. Trailing silence trimmed (no re-encode); `volume_db`
  (-0.5 and -1.5) matches their loudness to Iron East's theme. An unknown track id
  returns false and warns once.

## Saves
`user://saves/battle.json` (`%APPDATA%\BinaryBlender\Rustline\saves\`): `{"version": 1,
"battle": Battle.to_dict() or null}`, saved at the start of each of your turns and on
leaving. Written to `.tmp` and renamed; the previous copy is kept as `.bak` and loaded if
the main file is damaged; a damaged file is renamed `.damaged-<time>`, never deleted. A
finished battle is dropped. Its `ground` fingerprint (`Battle.map_digest`) must match the
map as this version has it (a mission's file, a skirmish remade from its seed), else
Continue isn't offered. A save names its map and mission; units and building states
load onto it; the battle's own part is version 2 (commanders, ranks, buildable, Bulwark)
and a 0.3 save still loads. `user://saves/campaign.json` holds the campaign progress
(docs/campaign.md) and `user://saves/skirmish.json` the skirmish top fives
(docs/skirmish.md), written the same safe way. A skirmish battle saves its seed, size,
style, difficulty, theme and enemy, not its map, which is rebuilt on Continue.

## Demo arguments
| Argument | What it shows |
|---|---|
| `--demo-play=ROUNDS` | A new battle with the AI playing both sides that many rounds first. |
| `--demo-screen=game\|select\|forecast\|build\|pause\|briefing\|settings\|over\|live` | What to show: a picked unit, the attack forecast, the build card, the menus, the briefing, the end card, or the AI playing both sides in real time (for the bench). |
| `--demo-screen=campaign\|lost`, `--demo-mission=ID`, `--demo-won=N` | The campaign screen; a mission's battle; the first N missions won (demo saves only). |
| `--demo-screen=skirmish`, `--demo-size=small\|medium\|large\|outpost`, `--demo-style=S`, `--demo-seed=N`, `--demo-difficulty=calm\|standard\|hard`, `--demo-theme=rust\|city\|frost`, `--demo-enemy=grist\|sable\|marrow` | The skirmish screen; with `--demo-play`, that skirmish's battle (its top five gets sample scores). |
| `--demo-screen=guide`, `--demo-tab=win\|units\|terrain\|buildings\|commanders` | The Field guide from the title at that page; with `--demo-play`, over the battle's pause card. |
| `--demo-turn=N`, `--demo-zoom=Z` | Turn the view N quarters; zoom (1-3). |
| `--demo-text=large` | Large text for this run. |
| `--demo-bench=SECONDS` | Frame times, then quit. |
| (none) | The title. `--demo-screen=cover` makes the cover: the two sides facing off at the western bridge (record at 1280 × 720, crop the middle 480 × 720, scale to 600 × 900). |

## Tests
| File | What it proves |
|---|---|
| `tests/test_rules.gd` | Small hand-made maps for the later units: flyers (any tile at cost 1, no cover, who can hit them), siege range, menders (who, when, how much), the forecast matching attack() for every pairing, saves with every type; each ability at ranks 1-3 (Barrage never kills, Bulwark until the next turn with an exact forecast), rank-scaled charge, setup options, map buildable and starting scrap, 0.3 saves. Outpost is fair; moving (costs, cliffs, water, ruins, friends and enemies, undo); damage, the forecast matching the result, counters; ranged units and high ground; capturing and income; building; Overclock; turns; every way a battle ends; saves. |
| `tests/test_campaign.gd` | campaign.json and every mission map are well formed; the walkthrough bot wins every mission within 40 rounds (m03 with each commander; act two's choice missions with Vell, Mira and Okon, act three's with Brann too, at rank 1); each act's enemy, theme, leaders and enemy ranks (only the finales above 1); the epilogue only on the last mission. |
| `tests/test_mapgen.gd` | Generated maps: determinism, symmetry, validity over many seeds of every size and style, speed, and the walkthrough bot winning most of a dozen seeds per size (36 games on worker threads, ~80 s); one map is pinned by hash. |
| `tests/test_ai.gd` | The walkthrough at three caution settings (Vell at rank 2 against Grist at rank 1, since Scrap Rush makes the mirror a coin flip) (bot vs enemy AI): every AI action is legal, the bot wins within 40 rounds with its commander alive; both sides build a mixed army (three or more kinds, two of the later four, no kind over two in three), lancers/flyers/siege walkers attack, menders mend; the AI decides quickly; each side uses its ability; each ability is used in a suitable set-up and held otherwise; an idle player loses. |
| `tests/test_art.gd` | Every robot, commander and structure sprite exists from every side; facing (rest, moving, attacking); shells keep the board busy and wrecks wait for them; picking and the turn horns play their sounds; each theme's palette has every board colour and stays readable (city, frost); city and frost scenery and sprites; Marrow's sprites; snowfall on a frost map, none with calm effects. |
| `tests/test_screens.gd` | Played with the mouse: clicks land on the right tile at every view turn, pick-move-undo-wait, capture, build (a greyed unit says what it needs), attack with the forecast (two of a kind: yours and theirs), Overclock, End turn's question, the enemy's turn (said in words), pause, save and continue, the end card, demo arguments; the top bar at its longest (rank 3, round 12, 450 scrap, Overclock on, the end question) fits 1280 px at both text sizes with Menu whole, a text size changed from the pause card rebuilds the HUD at once, and the move buttons stay clear of the info card. |
| `tests/test_guide.gd` | The Field guide: every unit, terrain, building and commander on its page; strong and weak lines checked against the damage table (strong from `STRONG_MIN`; light hitters not built to fight); who joins in which act; every page fits 1280 × 720 at both text sizes and the wheel scrolls; the title's route (Back, Esc) and the pause card's (the battle unchanged and still paused, the pause card back on close). |
| `tests/test_campaign_screens.gd` | Title → campaign → a mission → briefing → win → end card → next mission, locked missions, the commander choice (on a small fixture campaign). |
| `tests/test_skirmish_screens.gd` | Title → skirmish screen → choices → Start → briefing → Continue → win with score and top five → Same map (identical) / Play again; a loss; Outpost; remembered choices; a 0.4 save. The theme and enemy reaching the battle (map theme, enemy commander, briefing) and surviving the save, Continue, Same map, Play again, Try again and New map; Outpost staying rust; a 0.7 save as rust against Grist; entries recording them. |
| `tests/test_saves.gd` | Save and load, the backup after damage, the damaged file kept, finished battles dropped; campaign progress (best grades, unlocks, ranks after every two first wins, damaged files).; the skirmish score formula and top fives (order, ties, places, damaged files, theme and enemy kept; older entries rust against Grist); a skirmish's ground digest the same in every theme. |
| `tests/test_audio.gd` | Every manifest id has its file and loads, no stray files, the buses exist, min gaps, unknown ids and the missing theme are skipped, the volume sliders drive the buses and save. |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every keyboard shortcut also has an on-screen button, and no key does two things. |
