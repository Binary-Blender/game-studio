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
| `scripts/game.gd` | The railroad being played: the top bar (cash, date and quarter bar, score, Info and Tools to show or hide the sidebar and the bottom bar, speed, Menu); the sidebar at the right with three tabs (`set_tab()`): Status (the next region's goal, the cash after the bills, the share price and your stake, the events now and next (`event_text()`, `forecast_text()`), the goods' key), Goals (goals with their reward, perks with Take, the major lines still to join) and Books (the last report and recent quarters); hidden (`toggle_side()`, `right_width()`) the map takes the full width and Info lights up for a perk or a cash warning. The bottom bar (the Buy train buttons, always in view unless a town is picked; the selected town's trade, its lines as buttons that pick them, and New industry with its row of goods; Longer hauls, Borrow/Repay/Sell share); hidden (`toggle_bar()`, `bottom_height()`; hiding it lets go of a picked line or town) it still shows while a line or town is picked, and notices float over the map (`_update_toast()`). Report cards, banners (queued, after the report), pause, bankruptcy. Turns world events into sounds (`sound_for()`), popups and saves. |
| `scripts/board.gd` | Isometric drawing in cached layers (ground, textured by `art/shaders/ground.gdshader`, which gets the view's `origin` and `half` so its noise stays pinned to the tiles; track, towns, cargo (crates on platforms), labels (name, trade, passengers); trains with their loads and the drag preview every frame, batched into one triangle array), the view (`zoom`, `pan`, `frame_open_cities()`), and mouse input: drag city to city, click a station (its town's trade), click track or a train (its line, even next to a town: only the station itself picks the town), click a broken train, drag empty ground to pan, scroll to zoom. A left release is caught in `_input`, so letting go over a panel still ends a drag. |
| `scripts/rail/world.gd` | Every rule (below). Money in $1,000s; time in fixed 0.1 s ticks. |
| `scripts/rail/routing.gd` | A* over the grid (8 directions, a binary heap, integer keys); steps along existing track cost a small fee; other cities' stations are blocked. |
| `scripts/rail/bot.gd` | The walkthrough bot: fixes breakdowns after 2 s; keeps cash for the bills (borrowing if it must); adds a train where crates or passengers pile up, builds the line whose trade pays best for its cost (from a shortlist of 6 routed pairs), starts an industry with a buyer on the network, buys engines as the network grows; repays bonds when flush. `naive` joins the nearest towns regardless of trade (the 0.1 way to play), to prove that choice matters. |
| `scripts/art.gd`, `art/buildings/` | Boomtown's Blender buildings (homes, brick shops, mills), placed around each station. |
| `scripts/rolling_stock.gd`, `art/trains/`, `art_src/rolling_stock.py` | The Blender trains (each locomotive, the coach, the goods wagon, at eight headings; `heading()` picks one from the track's direction) and the station house (four sides, at a corner of the town's tile with no track). The board reads them once into `_stock` and draws every car as a sprite, back to front by a native sort; without the art it draws the code trains. Re-render with Blender: see the script's header. |
| `scripts/db.gd` | Loads `data/*.json` once. |
| `scripts/ui/style.gd`, `settings_panel.gd` | Palette, fonts, theme, builders; the Settings card (volumes, fullscreen, text size, calm effects). From Boomtown. |
| `Settings`, `Controls`, `Audio` (`autoload/`) | As in Boomtown. `Audio` refuses new sounds once quitting and lets go of every sound when it leaves the tree. |
| `Saves` (`autoload/saves.gd`) | The railroad, its checkpoint and the best fortunes (below). |

## Data
- `data/map.json`: `size`, `terrain` (one string per row: `.` land, `~` water, `^`
  hills), `cities` (id, name, cell `[x, y]`, size 1-3, `makes` and `wants` (goods ids),
  region), `regions` (name, rect `[x, y, w, h]`, the `goal` that opens the *next* region
  (`quarter_profit` for `quarters` in a row), the `investment` cash it brings, intro text).
- `data/rules.json`: every number: start, `quarter_seconds`, track cost per terrain (and
  `shared`, per tile of track already laid), upkeep, `line_fee`, passenger fares, city
  passengers, stocks and refills by size, `goods` (id, name, colour), crate pay
  (`base` + `per_tile` x distance, per line ridden), `engines` (range in lines, cost),
  `industry` (cost, stock, refill), locomotives (year, cost, speed, passengers, crates,
  running cost per quarter), bonds (size, yearly interest, limit, extra per region),
  shares, the market, breakdowns.

## Rules worth knowing
- **Fares** go by the distance between the two cities as the crow flies, not the track's
  length: a winding route costs time, not extra money.
- **A line** joins exactly two cities and never runs through a third's station. Its cost
  is new track, `shared` per tile over track already laid, and the `line_fee`.
- **Goods**: each city's `stock` per good it makes starts full and refills by `refill` a
  quarter. When a train loads, crates go aboard if their best way on starts with its
  line: first crates waiting to change trains, then fresh ones, best-paying first.
  `best_route(from, good, seen, hops)` is a breadth-first search over lines that have
  trains, never into a city in `seen`, not through a city that wants the good (it must
  stop there), within the engines' range: the destination is the city that wants it
  farthest (crow-flies) from where it was made, by the fewest lines. Answers are cached
  until `network_version` changes (lines, trains, regions, a load; not breakdowns).
  A delivered crate pays `crate_value()`: base x lines ridden + per_tile x the crow-flies
  distance from where it was made, so a detour earns only the base (pay per line's own
  length let crates loop for 4.5x the money; the review found it). Otherwise it waits in
  the city's `waiting` list. Revenue is split: `freight` and passengers, with `crates_delivered`.
- **Routes** are cached until track is laid or a region opens (`world._route()`).
- **Trains** shuttle between their line's two cities: load (passengers for the other end;
  crates whose best way on is this line), run, unload (passengers pay; crates are
  delivered or wait to change trains), turn around.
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
- **Goals**: `quarter_profit` or more of `running_profit()` (profit less bonuses) in each
  of the last `quarters` quarters, counting only quarters since the current region
  opened (`goal_from`).
- **Opportunities**: `opportunities` holds cards {id, kind, city, good, need, have,
  reward}, dealt by `_make_card()` with their town and good chosen then (setup deals
  "variety", a bounty, an order and a perk; each quarter's close adds one while fewer
  than `max`). Goal cards are claimed by `_check_network_goals()` (after a line is built:
  bounties, and `map.major_lines` via `joined()`) and `_delivered()` (orders, every good;
  it also returns a hotel's pay). Claims pay `_bonus()`: cash, revenue and `bonuses`.
  `take_card()` gives a perk, one per quarter (`perk_quarter`): `perks.land_grant` and
  `perks.engineers` cut `plan_line()`'s cost (from the flat and water parts `_route()`
  keeps) and are used up by the next line that saves something; a boom adds crates past
  the cap (refilling waits until the stock is back under it); investors call
  `build_industry(..., free)`; hotels go in `perks.hotels`.
- **Events**: `event` (this quarter) and `next_event` (the forecast), each {kind, good,
  city}. `_end_quarter()` closes the books with the old event still in force, then
  `_turn_event()` makes the forecast current (a panic cuts the price then) and
  `_draw_event()` draws the next by weight from `rules.events`, never the same kind twice
  running. A flood (`_wash_out()`) sets `washed` (the rebuild bill) on the busiest line
  with bridges (`bridges()`): its trains stand in `_move()`, routes skip it, and
  `rebuild_line()` (the board's badge, `washout_at()`) pays and clears it.
  `effect(key, good, city)` is the multiplier the rules apply: `speed` in
  `_move()`, `breakdowns` to the gap after a breakdown, `interest`, `running` (the
  trains' part of the running costs), `pay` in `_unload()`, `refill` in `refill()`,
  `passengers` in `_step()`. The board snows on the ground layer in a winter
  (`set_winter()`).
- **Repairs**: each breakdown draws its bill (whole thousands in `breakdowns.fix_cost`'s
  range) into the train's `fix_cost`; `repair_bill()` keeps a loaded one in range.
- **Share price** moves 40% of the way toward (cash − debt + half the assets + 3 × the
  year's profit) per share, with ±5% noise, never below the floor.

## Saves
`user://saves/railroad.json` (`%APPDATA%\BinaryBlender\IronEast\saves\`), version 1
(the file; the railroad inside is version 2: cities as `{passengers, industry, stock,
waiting}`, trains with `crates`, `engine`; a version-1 railroad from 0.1 still loads, with
full stocks and empty trains). Floats are written at full precision, so a loaded railroad
carries on exactly. The railroad also keeps its cards, perks, goods delivered, major
lines done and `perk_quarter` (a 0.2 save gets a fresh row), and `event` / `next_event`
(a 0.3 save, or an event naming something this version lacks, loads as calm), and each
line's `washed` bill (missing before 0.9: sound). Saves record the map's `layout`; one
made on an older layout has its line paths moved by `layout_shift()` (the map's
`layout_shifts`) as it loads, since 0.10's map grew west. Inside: `railroad` (the world's `to_dict()`), `checkpoint` (taken when a railroad starts and when a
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
| `--demo-screen=industry` | With `--demo-select=N`: town N picked, its New industry choices showing. |
| `--demo-screen=hidden\|cards\|books` | The sidebar and bottom bar hidden; or the sidebar on its Goals or Books tab. |
| `--demo-screen=flood` | Spring floods: the busiest bridge washed out, its line picked. |
| `--demo-zoom=N` | Zoom to N (1 to 5), centred on Philadelphia, to look at the art up close. |
| `--demo-screen=event` | A hard winter, with a coal boom forecast (snow, banner, forecast). |
| `--demo-select=N`, `--demo-speed=N`, `--demo-text=large` | Select line N; speed 0-3; large text. |
| `--demo-bench=SECONDS` | Frame times, board draw time (each layer's share), the rules' time (average and worst frame), first-screen time, memory; then quit. |

`tests/tune.gd` (not a test) prints the bot's railroad quarter by quarter, for tuning:
`godot --headless --path games/iron-east -s res://tests/tune.gd -- [quarters] [seed] [naive]`.

## Tests
| File | What it proves |
|---|---|
| `test_rules.gd` | Routing and costs (station fee, shared-track fee, never through a third city), refusals, goods (only where wanted, changing trains, engine range, first buyer stops it, no doubling back, stocks refilling, industries), pay, the books (interest by time held, repairs), bonds, shares, the price, breakdowns, bankruptcy, regions and goals, saving/loading (identical carry-on, damaged saves), the real map. |
| `test_walkthrough.gd` | The bot opens every region without bankruptcy on 5 seeds, the second region in 3-8 quarters; joining the nearest towns regardless of trade never opens it; a reckless railroad goes bankrupt. |
| `test_saves.gd` | Save and load, checkpoint, fortunes once per railroad, bankrupt saves load as the checkpoint, damage falls back to `.bak` and is set aside. |
| `test_screens.gd` | The title (Continue, New asks first), the goods key, dragging to build, selecting, a town's trade and a new industry, engines, freight on the report, buying, money buttons, reports, autosave, fixing a train (a broken one wins the click), speed, pause, text-size rebuild, bankruptcy and try again, Continue. |
| `test_audio.gd`, `test_settings.gd`, `test_controls.gd` | Sounds and buses; settings; every shortcut has a button. |
