# Boomtown: changelog

What players get in each release, newest first. `npm run release` refuses a version
that has no entry here ([stack/10](../../stack/10-release.md)).

## 1.2.1

- Homes zones are pink now, so empty home lots stand out from the grass. All zone
  lots are drawn a little stronger.

## 1.2.0

500 Towns: a ladder of 500 generated towns that get harder as you climb.
- Each town has its own name and map: a river, two rivers, a lake, a coast or open
  fields, with more hills higher up.
- Build a town to move up one; beat par to skip ahead, up to five towns at once. The
  results card shows how far you moved and what the next jump would have taken.
- Fires arrive at town 4, blackouts at 30 and traffic jams at 60, and they come more
  often the higher you go. Starting coins fall, and skipping ahead gets harder near the top.
- Run out of time and you replay the same town: you never move back down.
- Opens with a star on Boomtown, beside Endless on the title screen.
- Saves from 1.0 and 1.1 load unchanged and start the ladder at town 1.

## 1.1.0

The town looks like a real city.
- Five building designs per zone and stage instead of two: cottages, bungalows with a
  car in the drive, row houses, brick walk-ups with water towers, terraced blocks, diners,
  bakeries, filling stations, cinemas, market halls, art-deco, glass and round towers,
  grain silos, sawtooth works, refineries and a clean modern plant. Power plants add coal
  and gas; parks add a playground and a fountain plaza.
- A sky that fades to haze at the horizon; grass and roads have texture, and light moves
  on the water.
- Saves from 1.0 load unchanged.
- `--bench` (exported exe on the Iris Xe laptop, fullscreen): level 10 after 15 minutes
  of bot play, live: 16.67 ms average (60 fps), 95th percentile 17.49 ms, board draw
  0.92 ms, first screen 1.4 s, video memory 106 MB (58 MB in 1.0).

## 1.0.0

Boomtown 1.0: the first finished Binary Blender game. The same game as 0.8.1, signed off
by the owner after playing it from Arcade (2026-11-22), which completes the 1.0
checklist below.
- 15 levels and the Endless mode; homes, shops, factories, roads, power plants and
  parks; water, bridges and hills; fires, blackouts and traffic jams; combos, stars
  and dated top-five high scores; undo, two text sizes and calm effects; the owner's
  theme, "Building a City", and 20 synthesised sounds; 18 Blender-rendered buildings
  plus power plants and parks, each from four sides.
- From here on, saves keep loading in every 1.x release (stack/10-release.md).

## 0.8.1

- No changes to play. `--demo-bench` says "n/a" for memory in a release build (Godot
  only measures it in debug builds).

**The 1.0 checklist** (stack/10), measured on the Iris Xe laptop with the installed exe,
fullscreen:
- [x] Everything in the design's scope exists: 15 levels, 4 map styles, 6 tools, 3
  troubles, Endless, local high scores.
- [x] The walkthrough plays every level start to finish (and Endless on five maps).
- [x] Budgets: 60 fps with 0-1 dropped frames in 900 on the busiest maps; first screen
  in 1.2-1.6 s (budget 5 s); RAM 353 MB, peak 431 MB (budget 1.5 GB); video memory
  ~60 MB (budget 1 GB); install 110 MB (aim 500 MB).
- [x] The trust and accessibility baseline (stack/11): offline, saves written safely
  and backed up, mouse only with keyboard shortcuts as extras, undo, text size with
  an 18 px floor, calm effects, never colour alone, pause anywhere.
- [x] A save from the previous release loads (version 1 saves upgrade, tested).
- [x] docs/credits.md is complete: the owner's theme; everything else made in this repo.
- [x] The owner plays it through from Arcade and says yes (2026-11-22).

## 0.8.0

The accessibility pass, and the release candidate for 1.0.
- **Undo** (the button on the toolbar, or Z): takes back your last click or drag
  within 5 seconds, with every coin refunded. A misclick that changes nothing doesn't
  cost you the undo. It's refused once something changes there (a lot grows or
  catches fire) or once anything has grown thanks to it (a road that joined a lot, a
  park that cleared its smoke), so it can't be used to farm. An accidental bulldoze
  comes back exactly as it was, with no points.
- **Text size** (Settings): normal or large. Nothing is ever smaller than 18 px, and
  large makes everything a quarter bigger, including the badges and score pops on the
  map.
- **Calm effects** (Settings): no pulsing fire glow, warning badges or flickering sparks.
- A road that doesn't reach the highway now shows an X as well as its red tint, so
  colour isn't the only clue.
- The title's Fullscreen, Settings and Quit buttons moved to the top right, clear of
  the level grid.

## 0.7.0

The whole 1.0 plan is now in the game.
- **The last three levels**, so the campaign is fifteen: **Twin Rivers** (two rivers,
  three banks, one highway), **Mountain Pass** (a valley between the hills) and
  **Megalopolis** (three highways, a river, hills and every trouble).
- **Endless mode** (unlocks with a star on Boomtown): a new map every run, made from a
  seed, with a river, hills and a highway on each bank. Every 500 people adds a minute
  to the clock, trouble comes faster the longer you last, and the run ends when the
  clock runs out. The HUD shows how close the next bonus minute is.
- **High scores**: every level (and Endless) keeps its top five, dated, on this PC. The
  results card shows them with your new entry highlighted. Your existing bests carry
  over.
- The level select fits all sixteen on one screen. Winning Megalopolis offers a
  button straight into Endless.
- Saves: a save file that can't be read is set aside as `.damaged` instead of being
  replaced, and a best score always agrees with the top-scores table.
- Walkthrough bot: wins levels 13-15 with 80-90 s left; in Endless it earns three or
  four bonus minutes on each of five test maps. Megalopolis and Endless hold 60 fps on the Iris Xe (1 dropped frame in 900).

## 0.6.0

- **Four new levels**, so the campaign is twelve:
  - **Hill Country**: hills. Everything costs double up there, and everything scores
    double.
  - **Brownout**: blackouts. A power plant breaks down and its lots stop growing until
    you click it to repair it (+40).
  - **Rush Hour**: traffic jams. Cars pile up on a road and every lot within 2 tiles
    stalls until you click the jam (+30). Ignored jams clear on their own after 8
    seconds, but you lose the growth time and maybe the combo.
  - **Storm Season**: fires, blackouts and jams at once, on a river with hills on both
    banks, in 4:00.
- Hills are lighter green with a contour mark, and the preview says "double cost,
  double points". A broken plant crackles with sparks under a pulsing "!" badge. A jam
  is a queue of little cars under a countdown ring, with "Traffic!" on the lots it
  stalls.
- New sounds: a power-down whine, a ratchet-and-chime repair, two car horns for a
  jam, and an engine revving away when you clear one.
- Walkthrough bot: wins levels 9-12 with 71-85 s left; levels 1-8 unchanged. Storm
  Season holds 60 fps on the Iris Xe with the bot building live (1 dropped frame in 900).

## 0.5.1

- **No more hitches on the big map**: the 16 x 16 finale dropped 11-13 frames in 15
  seconds of busy play. Now it drops 1-2 in 900 frames. `--demo-bench` on the Iris Xe,
  Boomtown with the bot building live: 16.65 ms average, board 1.8 ms.
  - Every building texture loads when the level starts (a first-time load mid-game
    cost a 30 ms frame).
  - The ground draws in a handful of batched calls instead of ~1,000 (8 ms down to
    well under 1 ms whenever something is built).
  - The city caches each lot's needs and where power, smoke and parks reach, once per
    change; a tick decides all its growth first and applies it after.
  - Need badges redraw only when a badge actually changes, and their text is laid out
    once.

## 0.5.0

- **Five new levels**, each teaching one new idea:
  - **River Bend**: water. Roads cross it as bridges (40 coins a tile).
  - **Lights On**: power. From here on, lots need a power plant nearby, joined to a
    road. Plants are smoky, like factories.
  - **Green Belt**: parks. A home touching a park doesn't mind smoke.
  - **Island Town**: one highway bridge to a small island, with fires and a 2:30 clock.
  - **Boomtown**: the finale. A 16 x 16 map with a river, two highways, power, parks
    and fires, in 3:30.
- **New tools**: Power (120 coins, powers lots within 5 tiles) and Park (30 coins).
- **The town grant**: power levels pay 3 coins a second whatever happens (River Bend,
  where bridges are dear, pays 2), so a city that spent everything at the wrong moment
  can always recover.
- Bridges show their cost as you build them, even mid-drag, and a bridge that doesn't
  reach the highway is tinted red like any road to nowhere. Hovering with Power shows
  both what it powers and where its smoke reaches.
- **Blender art** for the power plants (a brick station and cooling towers that steam)
  and the parks (trees and paths, or a pond with a fountain). Water and bridges are
  drawn on the board.
- **Level select** is now a grid that holds the whole campaign.
- Levels 1-3 play exactly as before.
- Walkthrough bot (fast clicker, simple plan): wins every level with 74-84 s left.
  New-level scores: 19,765 / 21,915 / 28,135 / 13,820 / 31,965. Two stars need about
  10% more, three about 35% more.

## 0.4.1

- **Smooth on the reference laptop**: a busy town ran at 40-47 fps on the Iris Xe after
  the new art; it now holds 60 fps. The board draws in cached layers (ground, hover,
  buildings, badges, effects), and only the layers that changed redraw.
  `--demo-bench` on the Iris Xe (i7-1185G7), windowed 1280x720:
  - Hot Summer, busy town, frozen: 16.65 ms average, 0 dropped frames, board 1.2 ms (was 22.5 ms, board 14.3 ms)
  - Hot Summer, bot building live: 16.65 ms average, 0 dropped in 1,200 frames, board 0.75 ms
  - Factory Town, bot building live: 16.65 ms average, board 0.47 ms
- Quitting (Quit, Esc on the title, closing the window) stops the music cleanly first,
  so no errors at exit.

## 0.4.0

- **Real buildings**: every zone and stage is now a Blender-rendered toy building, two
  designs each, from cottages, corner shops and sawtooth workshops up to apartment
  blocks, glass office towers and silo plants. Each is rendered from all four sides,
  so turning the map shows the other faces. Factories puff smoke from their real
  chimneys.
- **See-through buildings**: a building standing in front of the tile under the mouse
  fades out, so you can always see (and click) what you're pointing at.
- A new cover for Arcade, made from the new town.

## 0.3.0

- **Music**: "Building a City", the owner's theme, plays from the title through every
  level and loops.
- **Sound effects** for everything: a pop for each building that grows (it climbs in
  pitch as the combo builds), a sparkle when the multiplier goes up and a fall when
  it's lost, toks and thuds for lots and roads, a crunch for the bulldozer, a fire
  alarm, the hiss of a fire put out, a collapse when one burns down, a tick through
  the last ten seconds, a fanfare for winning, a falling phrase for time's up, a bell
  per star, a swoosh when the map turns, button clicks, and a dull blip when a click
  can't happen.
- **Settings** (title screen and pause menu): master, music and sound-effects volume,
  and fullscreen.

## 0.2.0

- **Turn the map**: the two round buttons at the right of the toolbar turn the town a
  quarter turn either way (Q and E are shortcuts), so you can see and reach the tiles
  hidden behind tall buildings. Owner's playtest request.
- Unchanged gameplay; walkthrough bot results are the same as 0.1.0.

## 0.1.0

The first playable prototype: is it catchy?

- Three levels: **First Street** (roads, homes and shops), **Factory Town** (jobs and
  smoke) and **Hot Summer** (fires). Each unlocks the next.
- Paint homes, shops and factories with the mouse, join them to the highway with
  roads, and watch them grow through three stages. Right-click bulldozes.
- Every lot shows what it needs, and hovering tells you what a click would do.
- Score, combos up to ×5, a time bonus, one to three stars, and your best score per
  level, saved.
- Placeholder art drawn in code, and no sound yet.
- Walkthrough bot (fast clicker, simple plan): wins each level with 77–83 s left,
  scoring 23,355 / 24,235 / 27,010. Two stars need about 10% more, three about 35% more.
- `--bench` not measured yet (the placeholder art is a few hundred polygons).
