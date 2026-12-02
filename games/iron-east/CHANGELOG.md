# Iron East: changelog

What players get in each release, newest first. `npm run release` refuses a version
that has no entry here ([stack/10](../../stack/10-release.md)).

## 1.1.0

- The ground has a soft felt texture and slow light moves across the water; both pan
  and zoom with the map (the studio's graphics upgrade, 2026-12-01).
- Saves from 1.0 load unchanged.
- `--bench` (exported exe on the Iris Xe laptop, fullscreen, after 10 minutes of bot
  play, live): 16.65 ms average (60 fps), 95th percentile 17.39 ms, board draw
  1.57 ms, first screen 3.3 s, video memory 69 MB.

## 1.0.0

Iron East 1.0: the same game as 0.12.1, signed off by the owner after playing it from
Arcade (2026-11-24), which completes the 1.0 checklist below.
- Six regions and 39 towns along the East Coast, from the Delaware Valley to the
  Carolinas; five goods carried as crates, with transfers between lines and longer
  hauls; opportunity cards and major lines; events announced a quarter ahead
  (winter, bank panics, strikes, demand, plenty, fairs, spring floods); breakdowns and
  washed-out bridges; four locomotives from the Grasshopper to the Ten-Wheeler, built
  in Blender with their coaches, wagons and station houses; dated top-five scores; the
  owner's theme, "Rail of Light".
- From here on, saves keep loading in every 1.x release (stack/10-release.md).

**The 1.0 checklist** (stack/10), measured on the Iris Xe laptop with the installed exe,
fullscreen:
- [x] The design's scope exists: six regions, coal, four locomotives, breakdowns,
  washed-out bridges and strikes, panics and booms, Blender trains and stations, the
  owner's theme, local high scores. Ports were dropped from 1.0 by the owner
  (2026-11-24: the game has the right amount of complexity); they're under "Out of
  scope" as a possible later update.
- [x] The walkthrough bot plays 36 quarters and opens every region without going
  bankrupt (and the naive bot shows that choosing towns for their trade matters).
- [x] Budgets: 60 fps from the first quarter through mid-game, at 1x and 3x (95th
  percentile 17.1 ms, 1-5 dropped frames in 600); first screen in 0.9 s; RAM at most
  531 MB in a late game (budget 1.5 GB); video memory 69 MB (budget 1 GB); install
  111 MB. The one miss: a very late game (all six regions, about 300 trains) at 3x
  runs at 59 fps with a 95th percentile of 21 ms (about 6% of frames over 20 ms). The
  owner accepted that figure for 1.0 (2026-11-24); at 1x it's smooth.
- [x] The trust and accessibility baseline (stack/11): offline, saves written safely
  and backed up, mouse only with keyboard shortcuts as extras, every cost previewed
  before a drag is let go (let go off a town to cancel), pause anywhere, text size and
  calm effects, never colour alone. The towns' labels shrink with the map when zoomed
  out, below 18 px: the owner's choice (0.7.2), so they keep their size against the
  map; zoomed in they're full size.
- [x] A save from the previous release loads: saves from 0.2 onward upgrade (tested),
  including old track shifting when the map grew west, and the owner's own railroad.
- [x] docs/credits.md is complete: the owner's theme; everything else made in this repo.
- [x] The owner played it from Arcade and said yes (2026-11-24).

## 0.12.1

- The Cards tab is now called **Goals**.
- **Tools hides the bottom bar every time**: with a line or town picked, it used to stay
  up while the map jumped. Now it lets go of the pick and hides.
- **A broken train's gold "!" badge can be clicked to fix it**, so a train hidden behind
  a town's label can still be repaired.

## 0.12.0

Blender trains and stations.
- **Every train is now a little Blender model**: the Grasshopper's upright boiler, the
  Pioneer, the American with its balloon stack and cowcatcher, the long Ten-Wheeler,
  each in its colour, with a yellow coach and an open goods wagon (its crates stacked
  on the deck). They turn with the track, eight ways.
- **Each town has a station house** by its platform, with a canopy and a chimney.
- **Faster late games**: with hundreds of trains on the map, a frame takes a quarter of
  the drawing time it did (57 frames a second at 3x with 280 trains on this laptop,
  where it managed 25). Off-screen trains aren't drawn, the towns' labels refresh four
  times a second, and smoke is left off when zoomed far out.
- You can zoom in further (5x), to see the trains up close.

## 0.11.0

The sixth region: the Carolinas.
- **The Carolinas** open once the Appalachians' goal is met ($180,000 a quarter, three
  in a row), with $300,000 from Charleston's merchants: Raleigh, Charlotte,
  Greensboro, Fayetteville, New Bern and Charleston, down the coast south of Virginia.
  Charlotte spins cloth, Greensboro digs coal and iron, and Charleston wants
  everything.
- **Two new major lines**: Charleston to New York (+$250,000) and Charlotte to
  Pittsburgh (+$180,000).
- Saves from 0.10 load as they were (the map grew south, so nothing moves).

## 0.10.0

A fifth region: the Appalachians.
- **The Appalachians** open once Virginia's goal is met ($150,000 a quarter, three in a
  row), with $250,000 from Pittsburgh's ironmasters: eight towns in the mountains to
  the west (Pittsburgh, Altoona, Johnstown, Wheeling, Cumberland, Hagerstown,
  Winchester, Staunton). Coal and iron country; the ridges make track dear, and
  Pittsburgh sits where the rivers meet.
- **Two new major lines**: Pittsburgh to Philadelphia (+$150,000) and Wheeling to
  Baltimore (+$120,000).
- The map grew to the west, so a saved railroad's track moves over with it as it
  loads: saves from 0.9 and before load as they were.
- You can zoom in a little further (the map is bigger).

## 0.9.0

A new kind of trouble: spring floods.
- **Spring floods** come in the forecast like any event. When they arrive, your
  busiest line across water (the one with the most trains) loses its bridge: churning
  water where the bridge was, and its trains stop where they are.
- **Click the gold badge on the bridge** to rebuild it ($3,000 a bridge tile, at least
  $8,000; it counts toward the quarter's repairs). Picking the line says so too.
- Crates don't plan routes over a washed-out line until it's rebuilt.
- The gold badges (broken trains, washed-out bridges) and money popups now draw above
  the towns' labels, so a label never hides one.
- Saves from 0.8 load as they were.

## 0.8.0

A fourth region and a fourth locomotive.
- **Virginia** opens once New York's goal is met ($120,000 a quarter, three in a row):
  Washington, Fredericksburg, Richmond, Petersburg, Norfolk, and Salisbury down the
  Delmarva shore, with $200,000 to build them. Washington sits across the Potomac
  from the rest, and Norfolk across the James.
- **Two new major lines**: Washington to New York (+$200,000) and Richmond to
  Philadelphia (+$120,000).
- **The Ten-Wheeler** (1845): four crates, 90 passengers, the fastest yet.
- The American now comes in 1840 (was 1842), so it arrives in a normal game.
- Saves from 0.7 load as they were, with Virginia waiting behind its goal.

## 0.7.2

Town labels that keep to their towns.
- The goods sit on a small second row under the town's name.
- Labels now shrink with the map as you zoom out, keeping the size they have zoomed in
  against the towns around them, instead of staying the same size on screen and
  covering the map. (Zoomed out, they may be smaller than the usual 18 px text floor:
  zoom in to read them.)

## 0.7.1

Smaller town labels, so they block less of the map.
- Each town's label is one row instead of three: its name, a filled crate and count for
  each good it makes, an outline for each good it wants, and a figure with the
  passengers waiting (gold when crowded). Point at a town and "wants" is spelled out.
- Wanted goods' outlines have a light rim, so coal shows on the dark label.
- The Status tab's goods key explains the label.

## 0.7.0

A third region and a third locomotive.
- **New York** opens once Chesapeake's goal is met: six towns across New Jersey to the
  Hudson (New York, Newark, Paterson, Morristown, New Brunswick, Long Branch), with
  $150,000 from New York's bankers. New York itself is across the river, so its line
  needs a bridge.
- **Two new major lines**: Philadelphia to New York (+$100,000) and Baltimore to New York
  (+$150,000).
- **The American** (1842): three crates, 70 passengers, the fastest yet. The bottom bar
  offers two locomotives at a time, the newest built and the next to come, so it doesn't
  get crowded.
- Saves from 0.6 load as they were, with New York waiting behind its goal.

## 0.6.0

A cleaner screen: everything but the map tucks away.
- **A sidebar with tabs** at the right replaces the panel at the top left and the cards'
  column:
  - **Status**: the next region's goal, the cash after this quarter's bills, the share
    price and your stake, this quarter's and next quarter's events (with what they do),
    and the goods' colours.
  - **Cards**: goals, perks to take and the major lines. The tab counts the cards and
    turns gold when a perk can be taken.
  - **Books**: the last quarter's report and the profit of recent quarters.
- **Info** (top bar) shows or hides the sidebar; hidden, the map takes the whole width,
  and Info lights up for a perk ("Info: perk!") or a cash warning ("Info: cash!").
- **Tools** (top bar) shows or hides the bottom bar. Hidden, it still comes up while a
  line or town is picked (that's when its buttons matter), and messages float over the
  map instead.
- The share price moved from the top bar into the Status tab, so the top bar fits at
  every text size.
- Banners wait for the quarter's report card to close, so they never cover it.


## 0.5.0

Music, and a tidier screen.
- **The theme, "Rail of Light"** (the owner's own, made in Suno), plays on a loop from
  the title on. The Music slider in Settings sets its volume.
- **The panel at the top left is compact**: four short lines and the goods' key. The goal
  and how close you are, the cash after this quarter's bills, and this quarter's and next
  quarter's events by name (hover for what they do; the banner and report card say too).
  It's solid now, so the map doesn't show through it.
- **The cards' column can be hidden**: click "Opportunities" at the top right and the map
  takes the whole width. Hidden, the header still counts the cards and lights up when a
  perk can be taken or a new card arrives. Click it again to bring them back.
- Cards are a line shorter (the reward sits beside the title), and the major lines panel
  lists only the ones still to join.


## 0.4.0

Events, announced a quarter ahead, so you can get ready.
- **Every quarter has an event**, and you always know the next one: the panel at the top
  left says this quarter's and next quarter's, the report card says what's coming, and a
  banner marks the start.
- **Calm** about a quarter of the time. Otherwise:
  - **Hard winter**: trains run 20% slower and break down twice as often (and there's
    snow on the ground).
  - **Bank panic**: the share price falls 20% as it starts, and bond interest doubles
    (repay your bonds first).
  - **Firemen's strike**: trains cost 25% more to run (keep some cash by).
  - **A good in demand** (say, coal): its crates pay double.
  - **Plenty** of one good: towns refill it twice as fast.
  - **A fair** in one town: passengers turn up there three times as fast.
- The same event never comes twice running, and the first comes in the third quarter.
- Saves from 0.3 load, calm, with calm forecast.
- Banners now sit clear of the goal panel, wait their turn instead of replacing each
  other, and an event's banner waits for the report card to close.
- The bond and locomotive tooltips show a panic's interest and a strike's running cost.
- A second-read review found a winter's extra breakdowns partly landing in the next
  quarter, and banners covering the report card or each other; all fixed and tested.

**Bench** (Iris Xe, fullscreen, from source): busy railroad at 3x, 60 fps, 2 dropped in 901,
board draw 4.8 ms.


## 0.3.0

Opportunities, borrowed from a favourite board game's operations cards (mechanics only).
- **A column of cards** down the right of the map, up to four, a new one each quarter
  while there's room.
- **Goals** pay when you meet them: a **bounty** for the first line into a town, an
  **order** (deliver four crates of a good to a town), and **delivering every good**.
- **Perks** are free, one a quarter (click Take): a **land grant** (your next line's
  track on open land is free), **engineers** (its bridges half price), a **boom** (extra
  crates in a town), **investors** (a free new industry), a **hotel** (+$1,000 for every
  crate delivered to its town, for good).
- **Major lines**: join Trenton to Dover or Reading to Camden through your own lines for
  $40,000; in the Chesapeake, Philadelphia to Baltimore ($80,000) and Harrisburg to
  Annapolis ($60,000).
- Bonuses show on the report card. They count as revenue, but not toward opening the
  next region: that still takes a steady $60,000 profit a quarter.
- Dragging a line shows when a perk lowers its cost.
- Saves from 0.2 load, with a fresh row of cards (no bounty for a town already served;
  major lines already joined count as done).
- A second-read review found five reward problems before release, all fixed and tested:
  free bounties on loading a 0.2 save, a boom's crates lost on saving, hotel pay counting
  toward the goal, bonuses inflating the score through the share price, and investor
  cards repeating a town.

**Bench** (Iris Xe, fullscreen, from source): busy railroad at 3x, 60 fps, 1 dropped in 901,
board draw 2.8 ms; title 0 dropped, first screen 1.5 s.

## 0.2.6

- **Breakdowns hurt more**: each repair bill is a random $1,000 to $5,000 (it was always
  $1,000). The breakdown message says what this one will cost.
- **Towns refill faster** (a small town makes 1.5 crates a quarter, a mid-size 2, a big
  one 3; it was 1, 1.5 and 2). Once the first stocks ran out, a well-run Delaware Valley
  railroad used to earn less than the goal and could never catch up; now it can.
- The walkthrough bot turns to longer hauls and new industries before yet more lines as
  stocks run down.

## 0.2.5

- The score starts at **0**: it's what your shares have gained since the railroad began
  (it used to start at 60,000, their starting value). Best scores show the same way.

## 0.2.4

- "Fortune" is now **Score**, shown without a dollar sign (it was never money to
  spend): in the top bar, on the bankruptcy card, and as **Best scores** on the title.

## 0.2.3

- The **Pioneer** (from 1836) carries 2 crates a stop; the Grasshopper still carries 1.

## 0.2.2

- **Click a town to get at its lines**: a panel lists them ("To Reading, 2 trains"; lines
  with no trains in gold). Pick one and its Buy buttons are ready.
- **Towns last longer**: a train takes one crate per stop (it was three, and the
  Pioneer five), so a town's stock pays out over many trips instead of a few.

## 0.2.1

From the playtest of 0.2: "I couldn't build trains."
- The range upgrade was called "Engines", which read as buying locomotives: it's now
  **Longer hauls**, and its tooltip starts "Not a train".
- The **Buy Grasshopper / Buy Pioneer** buttons are always in view (except while a town's
  trade is showing). With no line picked, they say to click a line's track first.
- Clicking track picks its line even right next to a town; only a click on the station
  itself picks the town. (In 0.2 a click near a town took the town, so the only way to
  pick a line was the middle of its track.)
- A picked town's hint says how to buy trains for its lines.

## 0.2.0

From the playtest: too easy, and it didn't matter which towns you connected. Now it does.
- **Five goods**: coal, iron, grain, cloth and fish, as little coloured crates on the
  platforms and in the wagons. Each town makes some and wants others; its label shows
  what it has to ship and outlines what it wants. A key to the colours is under the goal.
- **Crates ride your network** to a town that wants them, changing trains where lines
  meet. They pay for the distance from where they were made, plus a little for each line
  they ride. They stop at the first town that wants them.
- **Better engines** (the Engines button) let crates ride more lines: 1 at first, up to 4.
- **Towns run dry**: a town's first stock of crates pays well once, then it makes a few a
  quarter. Growth means reaching new towns, longer routes and new industries.
- **New industry**: click a town, then New industry, and pick a good for it to make.
- **Passengers stay** as steady income, so a line with no freight still about pays its way.
- **The goal is steadier**: $60,000 profit a quarter, three quarters in a row, to open
  the Chesapeake. One lucky quarter can't do it.
- Lines cost a station fee, and running over your own track costs a little per tile, so
  no line is free. A line never runs through a third town.
- The report card splits freight (and crates delivered) from passengers.
- Saves from 0.1.x still load (with full stocks and empty trains).

**Bench** (Iris Xe laptop, fullscreen, from source): a busy two-region railroad of about
forty trains at 3x, 60 fps, 0 dropped in 901, board draw 3.4 ms (trains are now drawn in
one batch), rules 0.2 ms a frame (worst 3.6 ms); the title 60 fps, 0 dropped, first
screen 1.6 s.

A second-read review found that crates could loop through extra lines for about 4.5x the
pay (each line paid its own length). Now pay is by the distance from where a crate was
made, plus a little per line, and a crate takes the fewest lines to its buyer.

## 0.1.1

From the first playtest: a railroad went bankrupt while the fortune still read $97,000,
with no warning on the way.
- Bankruptcy makes your shares worthless (Fortune $0). Your best fortune is still your
  score, and the bankruptcy card says so.
- The goal panel shows the cash you'll have after this quarter's bills: grey when fine,
  gold when the bank will have to lend, red when it can't. The game warns the moment it
  turns red.
- Dragging a new line warns before you let go if building it would leave too little for
  the bills.

## 0.1.0

The first playable prototype, made to answer one question: is the money pressure fun?
- A toy tabletop map of the Delaware Valley (8 cities) and the Chesapeake (5 more,
  under a dust sheet until you earn them). Rivers need bridges; hills cost more.
- Drag from city to city to lay track: it routes itself the cheapest way, sharing track
  you've already laid, and shows the cost as you drag.
- Two locomotives (the Pioneer arrives in 1836); trains run by themselves, carrying
  passengers, and goods from mill towns to markets. Fares go by distance.
- A quarterly report every 45 seconds; bonds (interest for the time you hold them) and
  shares (cash now, a smaller stake); a share price that follows your profits; your
  fortune is the score.
- Breakdowns to click and fix. Bankruptcy when cash and credit run out, with Try again
  from when your region opened.
- Pause and 1x / 2x / 3x; autosave and Continue; best fortunes; text size and calm
  effects; 13 synthesised sounds. Mouse only (Space and 1-3 are optional shortcuts).

**Bench** (Iris Xe laptop, fullscreen, from source): title 60 fps, 0 dropped in 360
frames, first screen 1.7 s; a busy two-region railroad at 3x, 60 fps, 0 dropped in 900,
board draw 3.2 ms; memory ~40 MB, video memory ~50 MB.

Known: a debug run ended abruptly with `--quit-after` during busy play sometimes logs
"resources still in use" (not seen through the game's own quit).
