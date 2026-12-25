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
the laptop. It stays off the public store until the owner says otherwise.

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
| Choose a machine | Click it, or its card | 1 to 4 |
| Order it | Hover to read what a click will do, then click | |
| A particular order | Its button, then click the place | |
| Cancel, or let go of the machine | Right click | |
| Look round | Drag the ground, wheel, drag with the right button, or the pad of buttons | |
| Stop the clock, 1x, 2x | Buttons | Space |
| Menu | Button | Esc |

## The site: High Water
160 x 112 m. The gap is 14 m wide and the levee stands 1.8 m. The dirt pile holds about 85
cubic metres, which isn't enough; the motel leaves 130 to 220 of rubble. A drainage ditch
makes trucks from the motel go round, unless it's filled in. The river reaches the foot of the
levee at 8:00, peaks at 15:30, and the site ends at 16:00. When the levee is up the player can
call the river early. With no clock the river waits to be called.

## Balance
`tests/balance.gd` plays whole sites with a player's orders. On 2026-12-24, over six seeds
each, giving every machine work and refilling idle hands held the river 12 times out of 12,
with the levee safe between 9:39 and 12:12. Forgetting the bulldozer loses. **Filling the
ditch doesn't pay yet**: it costs about as much time as it saves (safe at 11:00 to 12:12,
against 9:39 to 10:46 without).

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

The average meets the target; the 95% line (16.7 ms) is missed slightly.

## Out of scope for the prototype
More machines (crusher, loader, roller, high-reach), more sites, money, explosives, saves in
the middle of a site.

## Risks and open questions
- Is directing four machines enough to think about for ten minutes?
- The ditch should be a real choice (see Balance).
- Bigger buildings: the motel is 443 pieces. Twice that hasn't been tried.
