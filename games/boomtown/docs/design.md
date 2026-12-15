# Boomtown: design

The game's single source of truth for *what* we're making. Every session reads it
before building; change it in the same commit as any change to the plan. The owner
approved the pitch, pillars and the decisions below on 2026-11-22
([stack/06](../../../stack/06-making-a-game.md)).

## Pitch
An arcade city builder: all the fun of growing a city, none of the homework. You
get a small empty map and a few minutes. Paint homes, shops and factories with the
mouse, connect them with roads, and keep everyone happy so the town booms. Hit the
population target before the clock runs out. Every building that grows scores,
growth that keeps coming builds a combo, and trouble keeps you clicking.

**Feel:** classic city-builder nostalgia (a sunny small town, toy-like buildings,
zones that fill in), played like an arcade game: short levels, a score, stars, one
more go.

## Pillars
1. **Readable at a glance.** Every lot shows what it needs. Hovering previews what a
   click will do before you commit.
2. **Always something to do.** Something to place, something to fix, or a combo to
   keep alive. No waiting, no menus, no spreadsheets.
3. **Three-minute levels.** Short enough for a coffee break; stars and a best score
   bring you back.

## Core loop
- **Second to second:** pick a tool on the toolbar, click or drag to paint lots or
  roads. Lots cost coins; grown buildings pay coins back every second.
- **Growth:** a lot grows by itself (empty lot → stage 1 → 2 → 3) while its needs are
  met. Each stage up scores points.
- **Combo:** growth that keeps coming, with no gap longer than the combo window,
  raises the multiplier (×1 to ×5). A stalled city loses it.
- **Trouble:** fires break out on grown buildings; click them out before the timer
  burns the building back to an empty lot.
- **Level end:** reach the population target and the level ends at once, with a
  bonus for every second left. One star for finishing, two and three for high scores.
  Run out of time and it's "Time's up": try again.

## What each zone needs to grow
| Zone | Stage 1 | Stage 2 | Stage 3 |
|---|---|---|---|
| **Homes** (green) | a road that reaches the highway | + a shop nearby, and no smoke nearby (factories and power plants smoke; a park touching the home clears it) | + jobs nearby (a factory, or a stage-2 shop) |
| **Shops** (blue) | a road, and some people nearby | more people nearby | lots of people nearby |
| **Factories** (yellow) | a road | workers (people) nearby | more workers nearby |

In **power levels** (Lights On onwards) every lot also needs power, at every stage: a
power plant within 5 tiles, joined to the highway by road. Those levels pay a small
town grant (3 coins a second) so spending everything before building power can never
trap a player.

**Structures** are built whole and never grow, earn or score: the **power plant**
(smoky) and the **park**. **Water** can't be built on; a road over it is a bridge and
costs more. Bulldozing a bridge leaves water.

"Nearby" and every number (costs, radii, thresholds, points, income) live in
`data/buildings.json`, so tuning is a data change.

## What we cut
Budgets, taxes, laws, graphs, advisors, underground pipes and power lines, and saving
a city to keep for hours. Money is one coin counter.

## Player verbs and controls
Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first").

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|
| Choose a tool | Left-click it on the toolbar | |
| Build | Left-click or drag on the map | |
| Bulldoze | Right-click or right-drag (or the Bulldoze tool) | |
| Put out a fire | Left-click it (with any tool) | |
| See what something needs | Hover it | |
| Turn the map (see behind tall buildings) | The two round buttons on the toolbar | Q, E |
| Undo the last click or drag (within 5 s, refunded) | The Undo button on the toolbar | Z |
| Text size, calm effects, volumes, fullscreen | Settings (title or pause menu) | |
| Pause | The pause button | Esc |
| Fullscreen | The title screen's button | F11 |

## Progression and structure
Levels unlock in order; each teaches one idea. Level select shows stars and best score.

**First release (1.0)** as the pitch set it:
- 15 levels, on 4 kinds of map (open field, river, island, hills)
- 6 tools (homes, shops, factories, road, power plant, park)
- 3 kinds of trouble (fires, blackouts, traffic jams)
- an endless mode
- local high scores

## Status
**1.0 released 2026-11-22.** Everything below is in the game. 1.2 adds 500 Towns.

## Campaign
1. First Street: roads, homes, shops.
2. Factory Town: factories, jobs, smoke.
3. Hot Summer: fires.
4. River Bend: water and bridges.
5. Lights On: power.
6. Green Belt: parks.
7. Island Town: a small island with fires, everything together.
8. Boomtown: the finale of the first act (16 x 16, 3:30).
9. Hill Country: hills (double cost, double points).
10. Brownout: blackouts.
11. Rush Hour: traffic jams.
12. Storm Season: every trouble at once (16 x 16, 4:00).
13. Twin Rivers: two rivers, bridges to reach most of the land.
14. Mountain Pass: a valley between hills.
15. Megalopolis: three highways and everything (16 x 16, 3:30).

**Endless** (unlocks with a star on Boomtown): a new seeded map each run; every 500
people adds a minute; trouble speeds up; the run ends when the clock does.

**500 Towns** (1.2, unlocks with a star on Boomtown; the owner asked for "Populous-style"
progression, where how well you did decides how far you advance): a ladder of 500
generated towns, harder the higher you climb. Each town has a name (Dunham Harbour,
Oakwood Flats), a 16 x 16 map of one of five kinds (a river, two rivers, a lake, a coast
or dry land), a population target and a three-minute clock.
- **Par** is when the walkthrough bot reached the target. Build the town and you move up
  one; beat par and you skip ahead: finish in 70% of par to skip five, 78% for four, 86%
  for three, 94% for two. The results card says how far you moved and what the next jump
  would have taken.
- **Up the ladder**: par leaves less spare time (the target is what the bot built by
  half the clock at town 1, 85% at town 500); fires start at town 4, blackouts at 30,
  traffic jams at 60, all coming more often higher up; fewer starting coins; more hills;
  and the skip thresholds tighten by a fifth, so a strong player skips five towns at a
  time early on and two or three near the top. Everyone slows down where the ladder
  starts to bite.
- **No punishment**: run out of time and you try the same town again (same map, same
  trouble). The ladder never moves down.
- The first five towns with a new trouble say what it is and how to fix it.
- Every number is in `data/levels.json` `towns`; the targets and pars are made by the bot
  (`data/make_towns.gd`), so every town is winnable by construction.

**High scores**: each level's top five (score, stars, date) are kept on this PC and
shown on the results card.

## Trouble
All trouble is fixed by clicking it, with any tool, and pays a reward:
- **Fire** (from Hot Summer): a grown building burns; ignored, it burns back to an
  empty lot (it never pays for the same stage twice).
- **Blackout** (from Brownout): a power plant breaks; its lots stop growing until it's
  repaired. It never fixes itself.
- **Traffic jam** (from Rush Hour): lots within 2 tiles of a jammed road stall; it
  clears itself after a few seconds, but stalled growth can cost the combo.

## Prototype scope (0.1, the vertical slice's first step)
It answers one question: "is it catchy?"
- one open-field map style
- the tools: homes, shops, factories, road, bulldoze
- fires
- 3 levels: First Street (homes, shops, roads), Factory Town (factories and smoke),
  Hot Summer (fires)
- score, combo, stars, best score saved

Sound and music arrived in 0.3. Blender-rendered buildings arrived in 0.4: two designs
per zone and stage, from four sides. 1.1 (2026-12-01) made the town look like a real
city: five designs per zone and stage and four each of power plants and parks (the owner:
"put some variety in the building designs in Boomtown so it looks more like a real
city"), a sky that fades to haze at the horizon, and grass, asphalt and water textured
by a shader.

## Art direction
A sunny toy-town diorama, isometric: chunky bevelled toy buildings rendered in Blender
(`art_src/`), lit from the upper left, with soft contact shadows; the ground, roads and
effects drawn in code, with a noise shader for grass and asphalt texture and light
moving on the water. A street mixes cottages, bungalows, row houses and brick walk-ups,
diners and filling stations, cinemas and market halls, glass, round and art-deco towers;
power plants are coal, gas and cooling towers, all smoky as the rules say. Green, blue and yellow zone colours, cream walls,
red roofs, grey roads. Buildings visibly grow taller and fuller with each stage, and
score pops float up from the buildings. Nostalgic for classic city builders by mood
only: none of SimCity's names, its demand bars, advisors, monster disaster or look.

## Audio direction
Music: "Building a City", the owner's sunny toy-town theme (Suno), looping from the
title through the levels. Effects: bright, bouncy and synthesised
(`audio/src/make_audio.py`). A growth "pop" climbs in pitch with the combo and the
stage, and there are toks, thuds and crunches for building, a fire alarm, a level-complete
fanfare and a bell per star. Every sound is quieter than the music's peaks and
rate-limited, so a booming town sounds busy, not noisy.

## Targets
- Platform: Windows 10/11, launched from Arcade.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the Iris Xe laptop.
- Save and settings: `%APPDATA%\BinaryBlender\Boomtown\`.

## Out of scope
Free-form sandbox play with no clock (endless mode is still scored); multiplayer;
online leaderboards; anything that needs the keyboard.

## Risks and open questions
- Is growth readable enough that players understand *why* a lot isn't growing? (The
  need badges and hover preview are the answer to test.)
- Tuning: three minutes must feel tight but fair. The walkthrough bot proves each
  level can be won, and its score anchors the star thresholds.
- Combo design: does it reward good play, or just big cities?
