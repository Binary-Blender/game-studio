# Iron East: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## The split

**Rules** (`scripts/rail/world.gd`, with `routing.gd`) know nothing about the screen.
**The board** (`scripts/board.gd`) draws a world and turns the mouse into
`build_line()`, `click_train()` and line selection. **The screens** (`scripts/game.gd`,
`scripts/ui/title.gd`) connect them and explain things. So tests and the walkthrough bot
play the real rules without a window.

## Scenes, scripts and autoloads
| Name | What it owns |
|---|---|
| `main.tscn` (`scripts/main.gd`) | Switches between the title and the railroad; the shortcuts (Esc, F11, Space, 1-3); demo arguments; `--demo-bench`. Saves the railroad if the window is closed mid-game. |
| `scripts/ui/title.gd` | Continue, New railroad (asks before replacing one), Settings, Fullscreen, Quit, the best fortunes; a bot-built railroad running behind. `cover_mode()` makes the Arcade cover. |
| `scripts/game.gd` | The railroad being played: HUD (cash, date and quarter bar, share price, fortune, speed), the next region's goal, the bottom bar (the selected line, locomotives, Borrow/Repay/Sell share), report cards, banners, pause, bankruptcy. Turns world events into sounds (`sound_for()`), popups and saves. |
| `scripts/board.gd` | Isometric drawing in cached layers (ground, track, towns, labels; trains and the drag preview every frame), the view (`zoom`, `pan`, `frame_open_cities()`), and mouse input: drag city to city, click track, click a broken train, drag empty ground to pan, scroll to zoom. A left release is caught in `_input`, so letting go over a panel still ends a drag. |
| `scripts/rail/world.gd` | Every rule (below). Money in $1,000s; time in fixed 0.1 s ticks. |
| `scripts/rail/routing.gd` | A* over the grid (8 directions, a binary heap, integer keys); steps along existing track are free. |
| `scripts/rail/bot.gd` | The walkthrough bot: fixes breakdowns after 2 s; keeps cash for the bills (borrowing if it must); builds the best-value line from a shortlist of 6 routed pairs, or adds a train where passengers pile up; repays bonds when flush. |
| `scripts/art.gd`, `art/buildings/` | Boomtown's Blender buildings (homes, brick shops, mills), placed around each station. |
| `scripts/db.gd` | Loads `data/*.json` once. |
| `scripts/ui/style.gd`, `settings_panel.gd` | Palette, fonts, theme, builders; the Settings card (volumes, fullscreen, text size, calm effects). From Boomtown. |
| `Settings`, `Controls`, `Audio` (`autoload/`) | As in Boomtown. `Audio` refuses new sounds once quitting and lets go of every sound when it leaves the tree. |
| `Saves` (`autoload/saves.gd`) | The railroad, its checkpoint and the best fortunes (below). |

## Data
- `data/map.json`: `size`, `terrain` (one string per row: `.` land, `~` water, `^`
  hills), `cities` (id, name, cell `[x, y]`, size 1-3, `mill` makes goods, `market`
  wants them, region), `regions` (name, rect `[x, y, w, h]`, the `goal` that opens the
  *next* region, the `investment` cash it brings, intro text).
- `data/rules.json`: every number: start, `quarter_seconds`, track cost per terrain,
  upkeep, fares, city production and caps, locomotives (year, cost, speed, capacity,
  running cost per quarter), bonds (size, yearly interest, limit, extra per region),
  shares, the market, breakdowns.

## Rules worth knowing
- **Fares** go by the distance between the two cities as the crow flies, not the track's
  length: a winding route costs time, not extra money.
- **Routes** are cached until track is laid or a region opens (`world._route()`).
- **Trains** shuttle between their line's two cities: load (passengers for the other end;
  goods only from a mill to a market), run, unload for pay, turn around.
- **The books** close every `quarter_seconds`: running costs and track upkeep, bond
  interest for the time each bond was held (`interest_owed`), and repairs (already
  paid when made, but on the books). Then the share price moves, the peak fortune is
  noted, and the region goal is checked.
- **Bankruptcy**: cash below zero at the close; the bank first lends bonds while it can.
  The shares are then worthless (price 0); the peak fortune stays the score.
- **The outlook** (`cash_at_close()`, `outlook(spend)`): today's cash, plus fares for the
  rest of the quarter at last quarter's pace, minus the bills still due. "ok", "borrow"
  (the bank would cover it) or "danger" (bankruptcy). The goal panel shows it, the game
  warns when it turns to danger, and a drag warns before laying track that would cause it.
- **Goals** count only quarters since the current region opened (`goal_from`).
- **Share price** moves 40% of the way toward (cash − debt + half the assets + 6 × the
  year's profit) per share, with ±5% noise, never below the floor.

## Saves
`user://saves/railroad.json` (`%APPDATA%\BinaryBlender\IronEast\saves\`), version 1:
`railroad` (the world's `to_dict()`), `checkpoint` (taken when a railroad starts and when a
region opens), `top` (best fortunes). Written as `.tmp`, renamed into place, the previous
kept as `.bak`; a damaged main file is set aside as `.damaged-<time>`.
- The railroad autosaves every quarter, on leaving to the title, and when the window closes.
- A bankrupt railroad is never kept to continue: saving or loading one puts the checkpoint
  in its place. Try again (or Continue) starts from there.
- Each railroad has a `run_id` that survives checkpoints, so the best fortunes list it once,
  at its peak, updated on every save.
- `World.valid_save()` refuses a malformed railroad (then the `.bak` loads); `from_dict()`
  drops lines whose path is off the map or broken, and trains of unknown engines.
- The RNG state is stored as text: JSON numbers would lose its low bits.

## Demo arguments
| Argument | What it shows |
|---|---|
| (none) | The title. `--demo-screen=cover` makes the cover (record at 1280 × 720, crop the middle 480 × 720, scale to 600 × 900). |
| `--demo-play=SECONDS` | A railroad after the bot has played that long (0: a fresh one). Saves go to `demo_saves`. |
| `--demo-screen=pause\|settings\|report\|bankrupt\|live` | That card; `live` keeps the bot playing in real time. |
| `--demo-select=N`, `--demo-speed=N`, `--demo-text=large` | Select line N; speed 0-3; large text. |
| `--demo-bench=SECONDS` | Frame times, board draw time, first-screen time, memory; then quit. |

`tests/tune.gd` (not a test) prints the bot's railroad quarter by quarter, for tuning:
`godot --headless --path games/iron-east -s res://tests/tune.gd -- [quarters] [seed]`.

## Tests
| File | What it proves |
|---|---|
| `test_rules.gd` | Routing and costs, shared track, refusals, trains carrying goods only mill → market, pay, the books (interest by time held, repairs), bonds, shares, the price, breakdowns, bankruptcy, regions and goals, saving/loading (identical carry-on, damaged saves), the real map. |
| `test_walkthrough.gd` | The bot opens every region without bankruptcy on 5 seeds, the second region in 3-8 quarters; a reckless railroad goes bankrupt. |
| `test_saves.gd` | Save and load, checkpoint, fortunes once per railroad, bankrupt saves load as the checkpoint, damage falls back to `.bak` and is set aside. |
| `test_screens.gd` | The title (Continue, New asks first), dragging to build, selecting, buying, money buttons, reports, autosave, fixing a train (a broken one wins the click), speed, pause, text-size rebuild, bankruptcy and try again, Continue. |
| `test_audio.gd`, `test_settings.gd`, `test_controls.gd` | Sounds and buses; settings; every shortcut has a button. |
