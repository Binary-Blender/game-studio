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
  path (hills cost more, rivers need bridges, running over your own track costs only a
  small fee per tile, and a line never runs through a third town's station). Every line
  pays a station fee.
- **Trains**: automatic. Put a locomotive on a line and it shuttles back and forth,
  loading whatever is waiting.
- **Time**: real time, with Pause and 1x / 2x / 3x buttons.
- **Title**: Iron East.

## Owner decisions (2026-11-22, after the first playtest)
The first prototype was too easy and "it didn't matter which towns I connected": every
town made passengers, fares went only by distance, and once trains ran there was
nothing left to decide. The owner asked to borrow ideas from a favourite train board
game (mechanics only, never its names or art). Agreed, in this order:
- **0.2: goods with a destination, networks, towns running dry.** Five goods (coal,
  iron, grain, cloth, fish). Each town makes some and wants others. A crate rides the
  network to a town that wants it, changing trains where lines meet, as far as the
  engines' range allows; every line it rides pays. Stocks run down and refill slowly.
  A town can be given a new industry. **Passengers stay** as the steady income that
  never runs out, so no line is ever dead.
- **0.3: a row of opportunities** (built 2026-11-23). Up to four cards down the right of
  the map, a new one each quarter while there's room. **Goals** pay when met: a bounty
  for the first line into a town, an order (deliver four crates of a good to a town),
  and delivering every good. **Perks** are taken with a click, one a quarter: a land
  grant (the next line's open-land track is free), engineers (its bridges half price), a
  boom (extra crates in a town, beyond a full stock), investors (a free new industry), a
  hotel (a bonus for every crate delivered to its town). **Major lines** pay once for
  joining two far-apart towns through your own lines. Bonuses (hotels' pay too) count as
  revenue and cash, but not toward a region's goal (that needs a steady business), and
  the share price values them only as the cash they brought, not as earnings.
- **0.4: events** shown a quarter ahead (built 2026-11-23). Each quarter has an event,
  announced the quarter before (the goal panel says this quarter's and next quarter's;
  the report card says what's next). Calm about a quarter of the time; otherwise a **hard
  winter** (trains 20% slower, breakdowns twice as often, snow on the ground), a **bank
  panic** (the share price falls 20% as it starts, bond interest doubles), a **firemen's
  strike** (trains cost 25% more to run), one good **in demand** (its crates pay double),
  **plenty** of one good (towns refill it twice as fast) or a **fair** in one town
  (passengers turn up three times as fast) or **spring floods** (0.9: your busiest line
  across water loses its bridge; its trains stop until you click the bridge's badge and
  pay to rebuild it, a few thousand a bridge). Never the same event twice running; the first one comes
  in the third quarter. The forecast lets you get ready: save cash before a strike or a
  winter, repay bonds before a panic, lay track and trains toward a good in demand.

## Core loop
- **Minute to minute**: read the towns' trade (the crates under each name: what it
  makes, and the outlines of what it wants); drag from a town to one that wants its goods
  (the cost shows while you drag); click a line to add trains; click a town to start a
  new industry there; buy better engines once lines meet; fix breakdowns with a click;
  watch the money.
- **Quarter to quarter**: a report card: freight, passengers, costs, profit, and the
  share price. The first stock of a town's goods pays well once; after that it's what
  the town makes each quarter, so growth means reaching new towns, new industries and
  longer routes.
  Raise money by selling bonds (they charge interest) or issuing shares (they dilute
  your stake); repay bonds when you're flush.
- **Region to region**: meet the region's goal (a profit of at least a set amount a
  quarter, three quarters in a row, so a one-off windfall can't do it) and investors
  fund the next region: the map opens up.
- **Bankruptcy**: a quarter that ends with the company's cash below zero and no credit
  left is bankruptcy. You go back to the moment you unlocked your current region (or
  the start), so a bad call costs minutes, not hours.

## The money
| Thing | How it works |
|---|---|
| Freight | A crate pays, when it reaches a town that wants it, a base amount for every line it rode plus a rate x the distance as the crow flies from where it was made. |
| Passengers | Pay by the distance of the one line they ride. |
| Costs (each quarter) | Every train's running cost, track upkeep per tile, bond interest, repairs (each breakdown's bill is drawn at random, $1,000 to $5,000). |
| Spending | Track (and the station fee), locomotives, engine upgrades (how many lines a crate may ride), new industries. |
| Bonds | Borrow a fixed sum; pay interest each quarter; repay any time. A limit on how many. |
| Shares | Issuing one sells it at the market price (cash in, your stake diluted). |
| Share price | Moves each quarter toward what the company is worth (assets, debt, and recent profit), with a little noise. |
| Score | What your shares have gained since the start (shares x the share price, less their starting value), from 0, shown as plain points (no dollar sign: it isn't money to spend). Your best is kept on the title screen. |

## Cargo
- **Passengers**: every city makes them, more in bigger cities; they ride to the other
  end of any line. Steady, modest money: a line with nothing else just about covers its
  running costs.
- **Goods**: coal, iron, grain, cloth and fish, as coloured crates. Each town makes one
  or two (a stock that starts full and refills slowly, more in bigger towns) and wants
  one to three, never what it makes. A crate goes to the town that wants it farthest away
  within the engines' range (1 line at first, up to 4), by the fewest lines, changing
  trains at junctions; it stops at the first town on its way that wants it, and never
  doubles back.
- **New industry**: once per town, pay to have it make a good it doesn't make or want.
- In each region, every good made there has a buyer there.

## Events
Each quarter's event is drawn when the quarter before it starts, so it's always known a
quarter ahead (rules.json `events`: calm's weight and each kind's weight and numbers). A
good in demand (`boom`) names a good made and wanted in the open regions, plenty a good made there, a fair
a town of middling size or bigger.

## Player verbs and controls
Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first").

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|
| Build a line | Press on a city, drag to another, let go | |
| Look around | Drag empty ground to pan; scroll to zoom | |
| Select a line | Click its track | |
| See a town's trade; new industry | Click the town; the New industry button, then a good | |
| Longer hauls (crates ride more lines) | The Longer hauls button | |
| Add a train | Click a line's track (even next to a town), or click a town and pick one of its lines; then a Buy button (always in view) | |
| Fix a breakdown | Click the train | |
| Cancel / deselect | Right-click | Esc |
| Speed | The Pause, 1x, 2x, 3x buttons | Space, 1, 2, 3 |
| Bonds and shares | The Finance buttons | |
| Sidebar (Status, Goals, Books) | Its tabs; the Info button shows or hides it | |
| Bottom bar | The Tools button shows or hides it (it still shows while a line or town is picked) | |
| Pause menu | The menu button | Esc |
| Fullscreen | The title screen's button | F11 |

## Map and progression
A stylised East Coast on a tabletop, divided into regions that open one by one:
1. **Delaware Valley** (Philadelphia, Trenton, Wilmington, Reading, Lancaster, Camden, Burlington, Dover)
2. **Chesapeake** (Baltimore, York, Havre de Grace, Annapolis, Harrisburg)
3. **New York** (New York, Newark, Paterson, Morristown, New Brunswick, Long Branch),
   east across New Jersey; New York itself stands across the Hudson (a bridge). Opens
   with $150,000 (0.7).
4. **Virginia** (Washington, Fredericksburg, Richmond, Petersburg, Norfolk, and
   Salisbury down the Delmarva shore), south across the Potomac. Opens with $200,000
   (0.8).
5. **The Appalachians** (Pittsburgh, Altoona, Johnstown, Wheeling, Cumberland,
   Hagerstown, Winchester, Staunton), the mountains to the west: coal and iron, ridges
   that make track dear, the Ohio at Pittsburgh. Opens with $250,000 (0.10).
6. **The Carolinas** (Raleigh, Charlotte, Greensboro, Fayetteville, New Bern,
   Charleston), south of Virginia down the coast. Opens with $300,000 (0.11).
7. later, perhaps: New England.

Locomotives: the Grasshopper (1830), the Pioneer (1836), the American (1840, 0.7) and
the Ten-Wheeler (1845, 0.8).
The bottom bar offers two: the newest built and the next to come.

Years pass (a quarter is 45 seconds at 1x); new locomotives arrive with the years.

## Prototype scope (0.1): "is the money pressure fun?"
- The first two regions; two locomotives; passengers and goods.
- Building lines by dragging; automatic trains; breakdowns.
- Quarterly reports, bonds, issuing shares, share price, score.
- Bankruptcy (back to the last region checkpoint) and unlocking the second region.
- Autosave and Continue.
- Placeholder art: Boomtown's Blender buildings for the towns, code-drawn toy trains
  (Blender trains and station houses from 0.12).
  The owner's Suno theme, "Rail of Light" (0.5).

## First release (1.0) scope
About six regions; coal; four locomotive eras; three kinds of trouble
(breakdowns, washed-out bridges, strikes) plus market panics and booms; Blender trains
and stations; the owner's theme; local high scores (best score).

## Art direction
A toy train set on a table: chunky Blender towns and trains, felt-green ground, painted
blue water, hills as soft bumps, track with little sleepers, smoke puffs. Since 1.1
(2026-12-01, the studio's graphics upgrade) a shader gives the felt a soft texture and
moves slow light across the water, pinned to the map so it pans and zooms with it. Nostalgic by
mood only: none of any real tycoon game's names, look or systems, and no real railroad
company's name: the player's railroad is their own.

## Audio direction
Owner's Suno theme (brief: [music-brief.md](music-brief.md)). Effects synthesised: a whistle, track-laying clacks, a
cash-register ding for deliveries, a quarterly bell, a breakdown clank, a fanfare for a
new region, a sad horn for bankruptcy.

## Targets
- Platform: Windows 10/11, launched from Arcade. Mouse only.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the Iris Xe laptop. Accepted by the owner for 1.0: a very late game (about 300 trains) at 3x may hitch on about 6% of frames.
- Save and settings: `%APPDATA%\BinaryBlender\IronEast\`.

## Out of scope
Rival railroads and takeovers, and ports as a mechanic (both maybe after 1.0; the owner dropped ports from 1.0 on 2026-11-24 to keep the game simple); laying track tile by tile; per-train
schedules; anything that needs the keyboard; online anything.

## Risks and open questions
- Is the money pressure fun, or just stressful? The prototype answers this first.
- A business sim is harder for the walkthrough bot than Boomtown: it must prove each
  region can be unlocked without bankruptcy, and anchor the tuning.
- Performance with many trains on big maps (measure with --demo-bench early).
