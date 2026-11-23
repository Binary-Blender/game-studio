# Iron East: design

The game's single source of truth for *what* we're making. Every session reads it
before building; change it in the same commit as any change to the plan. The owner
approved the pitch, pillars and the decisions below on 2026-11-22
([stack/06](../../../stack/06-making-a-game.md)).

## Pitch
Found a railroad in a corner of the East Coast and grow it into an empire, one region at
a time. Drag track from city to city, put little trains on the lines, and keep the
investors happy. There's no clock: the danger is the money. Miss a payroll, let the
debt run away, or get caught in a market panic, and you're bankrupt.

**Feel:** a toy model railroad on a tabletop: little trains puffing between toy
towns, like Boomtown's diorama. Arcade-simple controls; a tycoon's money pressure.

## Pillars
1. **Satisfying to build.** Drag a line from city to city and watch the track lay itself
   over hills and across rivers; then watch trains start earning.
2. **Money is the pressure.** A quarterly report every 45 seconds (at normal speed). Stay
   solvent and grow profit, or the market punishes you.
3. **One railroad, a growing map.** Each new region is a reward for doing well: new
   cities, new cargo, new terrain to solve.

## Owner decisions (2026-11-22)
- **Look**: a toy model-railroad layout on a tabletop, little trains running (the
  Boomtown diorama style, Blender art).
- **Laying track**: drag from city to city; the track routes itself along the cheapest
  path (hills cost more, rivers need bridges, existing track is free to share).
- **Trains**: automatic. Put a locomotive on a line and it shuttles back and forth,
  loading whatever is waiting.
- **Time**: real time, with Pause and 1x / 2x / 3x buttons.
- **Title**: Iron East.

## Core loop
- **Minute to minute**: drag city to city to build a line (the cost shows while you
  drag); click a line to add trains; fix breakdowns with a click; watch the money.
- **Quarter to quarter**: a report card: revenue, costs, profit, and the share price.
  Raise money by selling bonds (they charge interest) or issuing shares (they dilute
  your stake); repay bonds when you're flush.
- **Region to region**: meet the region's goal (profit over the last year, and
  profitable quarters in a row) and investors fund the next region: the map opens up.
- **Bankruptcy**: a quarter that ends with the company's cash below zero and no credit
  left is bankruptcy. You go back to the moment you unlocked your current region (or
  the start), so a bad call costs minutes, not hours.

## The money
| Thing | How it works |
|---|---|
| Revenue | Each delivery pays cargo x the distance between the cities (as the crow flies) x the cargo's rate. |
| Costs (each quarter) | Every train's running cost, track upkeep per tile, bond interest. |
| Bonds | Borrow a fixed sum; pay interest each quarter; repay any time. A limit on how many. |
| Shares | Issuing one sells it at the market price (cash in, your stake diluted). |
| Share price | Moves each quarter toward what the company is worth (assets, debt, and recent profit), with a little noise. |
| Fortune (score) | Your shares x the share price. |

## Cargo
- **Passengers**: every city makes them, more in bigger cities; they ride to the other
  end of any line.
- **Goods**: made in mill towns, wanted in big cities.
- **Coal** (later): mines to ports and mills.

## Player verbs and controls
Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first").

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|
| Build a line | Press on a city, drag to another, let go | |
| Look around | Drag empty ground to pan; scroll to zoom | |
| Select a line | Click its track | |
| Add a train | Select a line, click a locomotive's button | |
| Fix a breakdown | Click the train | |
| Cancel / deselect | Right-click | Esc |
| Speed | The Pause, 1x, 2x, 3x buttons | Space, 1, 2, 3 |
| Bonds and shares | The Finance buttons | |
| Pause menu | The menu button | Esc |
| Fullscreen | The title screen's button | F11 |

## Map and progression
A stylised East Coast on a tabletop, divided into regions that open one by one:
1. **Delaware Valley** (Philadelphia, Trenton, Wilmington, Reading, Lancaster, Camden, Burlington, Dover)
2. **Chesapeake** (Baltimore, York, Havre de Grace, Annapolis, Harrisburg)
3. later: New York, New England, the Appalachians (Pittsburgh), the Carolinas.

Years pass (a quarter is 45 seconds at 1x); new locomotives arrive with the years.

## Prototype scope (0.1): "is the money pressure fun?"
- The first two regions; two locomotives; passengers and goods.
- Building lines by dragging; automatic trains; breakdowns.
- Quarterly reports, bonds, issuing shares, share price, fortune.
- Bankruptcy (back to the last region checkpoint) and unlocking the second region.
- Autosave and Continue.
- Placeholder art: Boomtown's Blender buildings for the towns, code-drawn toy trains.
  No music yet (the owner's Suno theme comes later).

## First release (1.0) scope
About six regions; coal and ports; four locomotive eras; three kinds of trouble
(breakdowns, washed-out bridges, strikes) plus market panics and booms; Blender trains
and stations; the owner's theme; local high scores (best fortune).

## Art direction
A toy train set on a table: chunky Blender towns and trains, felt-green ground, painted
blue water, hills as soft bumps, track with little sleepers, smoke puffs. Nostalgic by
mood only: none of any real tycoon game's names, look or systems, and no real railroad
company's name: the player's railroad is their own.

## Audio direction
Owner's Suno theme (brief: [music-brief.md](music-brief.md)). Effects synthesised: a whistle, track-laying clacks, a
cash-register ding for deliveries, a quarterly bell, a breakdown clank, a fanfare for a
new region, a sad horn for bankruptcy.

## Targets
- Platform: Windows 10/11, launched from Arcade. Mouse only.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the Iris Xe laptop.
- Save and settings: `%APPDATA%\BinaryBlender\IronEast\`.

## Out of scope
Rival railroads and takeovers (maybe after 1.0); laying track tile by tile; per-train
schedules; anything that needs the keyboard; online anything.

## Risks and open questions
- Is the money pressure fun, or just stressful? The prototype answers this first.
- A business sim is harder for the walkthrough bot than Boomtown: it must prove each
  region can be unlocked without bankruptcy, and anchor the tuning.
- Performance with many trains on big maps (measure with --demo-bench early).
