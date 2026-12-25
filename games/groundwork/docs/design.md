# Groundwork: design

The game's single source of truth for *what* we're making. Every session reads it
before building; change it in the same commit as any change to the plan.

"Groundwork" is a working title.

## Pitch
Direct a small crew of big, detailed construction machines. Whatever you knock down becomes
what you build with: pull a motel to pieces, haul the rubble and finish a levee before the
river arrives.

The owner's words (2026-12-24): "a game that plays like an RTS, but you're directing a bunch
of construction vehicles and destroying stuff", "decent sized ones that allow you to see some
detail", "resource allocation, puzzle solving, mini logistics", "i'd want the vehicles to work
like they do in real life."

**Status:** the owner approved a one-site prototype on 2026-12-24. It has to answer three
questions: is giving the orders fun, does the destruction feel good, does it run smoothly on
the laptop. The owner played it ("it's cool!") and asked for a second site with a crusher on
2026-12-25. It stays off the public store until the owner says otherwise.

## Pillars
1. **Use every piece.** Nothing vanishes. Wreckage is material, and somebody has to move it.
2. **Jobs, not steps.** One click gives a machine work it keeps doing. The player thinks about
   flow: who is waiting, and for whom.
3. **Machines that behave like machines.** Trucks need room to turn and back up to tip. An
   excavator slews to load and has to stand where a truck can reach it. A blade fills what's
   low and shaves what's high.

## Core loop
Look for the machine that's waiting, fix the reason (a longer drive, no dirt left, no room),
and watch it flow again. On a site: dig out the dirt pile, bring the motel down, haul the
rubble, shape the levee.

## Player verbs and controls
| Verb | Mouse | Shortcut |
|---|---|---|
| Choose a machine | Click it, or its card | 1 to 6 |
| Order it | Hover to read what a click will do, then click | |
| A particular order | Its button, then click the place | |
| Where a truck loads | Its "Loads at the..." button, or click the excavator or crusher with the truck chosen | |
| Cancel, or let go of the machine | Right click | |
| Look round | Drag the ground, wheel, drag with the right button, or the pad of buttons | |
| Stop the clock, 1x, 2x | Buttons | Space |
| Menu | Button | Esc |

## Knocking down
Two machines can do it. The excavator pulls a building down from above and is quicker: from the
first blow, about 65 s for the motel and 75 s for the cannery. The bulldozer can't reach up, so
it takes a run at the ground floor, shoves 4 m through, and backs out from under what falls: about
75 s and 165 s. While it does, nothing is being pushed or spread, but the excavator can dig and load.

## The site: High Water
160 x 112 m. The gap is 14 m wide and the levee stands 1.8 m. The dirt pile holds about 85
cubic metres, which isn't enough; the motel leaves 130 to 220 of rubble. A drainage ditch
makes trucks from the motel go round, unless it's filled in. The river reaches the foot of the
levee at 8:00, peaks at 15:30, and the site ends at 16:00. When the levee is up the player can
call the river early. With no clock the river waits to be called.

## The site: Soft Ground
A bog, 42 m across where the road goes, between a highway and a village; firm ground to the
east, where a two-storey cannery of 473 pieces stands with a 14 m chimney. Bare earth, reeds
and pools mean soft: wheels can't go there, tracks can.

- **A road** is level and has 9 cm of gravel on it, for every metre. Rubble may go underneath,
  to 20 cm below the top. Trucks back in over what's built, one at a time, and tip at the end;
  the bulldozer spreads, and every wheel that goes over flattens it. Over rubble a truck lays its gravel in a ribbon as it rolls.
- **The crusher** stands beside the excavator, which swings each bucket to a waiting truck or
  to the hopper. 0.31 cubic metres a second. The magnet takes out the steel, which the result
  screen counts. No truck: it heaps gravel under the belt, until the heap reaches it.
- **The choice** is where each truck loads. Everything through the crusher is simple and slow.
  One truck on raw rubble for underneath is quicker, but needs more looking after.
- **The chimney** goes over away from whatever undercuts it, and breaks what it lands on.
- The convoy arrives at 16:00. When the road is done the player can send for it early. Everyone
  clears the road, three vehicles cross, and that's the win. With no clock it waits to be sent.

## Balance
Soft Ground, 2026-12-25: everything through the crusher has the road done at 12:38 to 14:20 (two
seeds); one truck on rubble at 11:07 to 12:37 (five). With no crusher there's hardly any road.

High Water:

`tests/balance.gd` plays whole sites with a player's orders. On 2026-12-24, over six seeds
each, giving every machine work and refilling idle hands held the river 12 times out of 12,
with the levee safe between 9:39 and 12:12. Forgetting the bulldozer loses. **Filling the
ditch doesn't pay yet**: it costs about as much time as it saves (safe at 11:00 to 12:12,
against 9:39 to 10:46 without).

The bulldozer as wrecker, 2026-12-25 (three seeds of each site): Soft Ground's road done at 11:20 to
11:49, about a minute sooner than with the excavator doing it; High Water safe at 9:34 to 10:18,
about half a minute sooner than the same plan without.

## Art direction
Realistic, around 2016: photographed ground and walls, low hazy afternoon sun, worn yellow
machines, close enough to see the rams move. Calm interface in near-black and safety orange.

## Audio direction
Synthesised diesel, hydraulics, crashes, tipping, reversing beepers, the river. Music from the
owner: [music-brief.md](music-brief.md).

## Targets
- Windows 10/11, launched from Arcade. Settings in `%APPDATA%\BinaryBlender\Groundwork\`.
- 60 fps at 1920x1080 on the Iris Xe laptop. Measured 2026-12-24, picture "Balanced", full screen:

| Scene | Average | 95% of frames under | Worst | Graphics |
|---|---|---|---|---|
| The motel coming down, close up | 59.8 fps | 19.0 ms | 40.1 ms | 13.5 ms |
| The whole site at work, with the interface | 60.1 fps | 17.7 ms | 19.2 ms | 12.9 ms |
| Soft Ground at work, with the interface | 60.1 fps | 17.7 ms | 19.5 ms | 14.2 ms |
| The bulldozer going through the motel, close up | 60.1 fps | 17.7 ms | 19.3 ms | 11.7 ms |
| The bulldozer going through the cannery | 60.1 fps | 18.9 ms | 21.7 ms | 12.8 ms |
| Undercutting the cannery's chimney | 60.0 fps | 19.0 ms | 33.1 ms | 12.6 ms |

Soft Ground was measured on 2026-12-25. The average meets the target; the 95% line (16.7 ms) is missed slightly.

## Out of scope for the prototype
More machines (loader, roller, high-reach), more sites, money, explosives, saves in the middle
of a site.

## Risks and open questions
- Is directing four machines enough to think about for ten minutes?
- The ditch should be a real choice (see Balance).
- Bigger buildings: the cannery is 473 pieces. Twice that hasn't been tried.
- Real contractors sell the steel. There's no money in the game yet, so it's only counted.
