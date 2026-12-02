# Rustline: design

The game's single source of truth for *what* we're making. Every session reads it
before building; change it in the same commit as any change to the plan. The owner
approved the pitch, pillars and scope below on 2026-11-24, with no changes, and chose
the title ([stack/06](../../../stack/06-making-a-game.md)).

## Pitch
The war is over and the armies have left. Their robots haven't. Command a ragtag
company of salvaged war machines against rival machine warlords across a ruined,
rust-coloured frontier: claim salvage yards for scrap, build new units at captured
factories, and outthink an enemy that plays by the same rules.

**Feel:** a miniature wargame on a tabletop: chunky Blender robots on an isometric
battlefield of craters, ruins and ridges. Grittier than Boomtown and Iron East, but just
as readable at a glance: quick turns, big clear targets.

## Owner decisions (2026-11-24)
- **Genre:** turn-based tactics on a grid, the middle path between a squad wargame (unit
  types in a counter web, capturing buildings for income, building units at factories,
  short readable missions) and a character tactics game (a few named commanders, each
  with one special ability, who carry over through the campaign and grow).
- **Setting:** sci-fi, robots: salvaged war machines after a war.
- **Modes:** both a handcrafted campaign and skirmishes on generated maps.
- **Title:** Rustline.

## Pillars
1. **Every move is readable.** Hover a target and the game shows exactly what will
   happen: the damage, the counter-attack, the high-ground bonus. No hidden dice to
   blame: combat is deterministic.
2. **Ground matters.** Height gives range and defence, ruins give cover, bridges and
   chokepoints are worth fighting over. The isometric board is part of the strategy.
3. **Your company, your story.** A few named commanders, each with one special ability,
   carry over through the campaign and grow. Losing one hurts.

## Core loop
- **Your turn:** click a unit, and the tiles it can reach light up; click one to move
  there; then click a target in range (the forecast shows the damage both ways), or
  Wait. A unit on an enemy or neutral building can Capture it instead. Units move in any
  order; End turn when done.
- **Factories:** click a factory you own to build a unit there with scrap (it can act
  next turn).
- **Income:** at the start of each of your turns, every building you own pays scrap.
- **The enemy's turn:** the same rules, played by the AI, quickly (with a speed setting).
- **Win:** destroy every enemy unit, or capture the enemy's headquarters. **Lose:** your
  commander is destroyed, or your headquarters is captured.
- **Between missions (campaign):** commanders gain ranks; pick the next battle.

## Rules
- **Units** have 10 hit points (shown as a number on the unit). Damage scales with the
  attacker's health: a unit at 5 hit points hits half as hard.
- **Damage** = base damage (attacker against defender, a table in `data/units.json`)
  × attacker's health / 10 × (1 − defence), rounded to whole hit points. Defence comes
  from the tile (ruins, rubble, buildings) and from height (standing higher than the
  attacker). The forecast shows the exact result.
- **Counter-attack:** a defender that survives and can reach the attacker hits back,
  at its reduced health. Ranged units never counter, and can't be countered.
- **Ranged units** can't move and fire in the same turn. Standing on high ground adds
  1 to their range.
- **Height:** tiles are at level 0-3. Climbing a level costs an extra move point; units
  can't climb more than one level at a step.
- **Capture:** infantry-type units capture buildings over two turns (a building has 20
  capture points; a unit takes as many as its hit points). Leaving or being destroyed
  resets the capture.
- **Commanders** are units on the board, tougher than most, each with one ability that
  charges as their side deals and takes damage, used with a click when the meter is
  full.

## Player verbs and controls
Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first").

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|
| Select a unit | Left-click it | |
| Move | Left-click a lit tile | |
| Attack | Left-click a target (hover shows the forecast) | |
| Wait, Capture, Ability | Buttons by the unit | |
| Undo a move | Undo button (before the unit acts) | Z |
| Cancel / deselect | Right-click, or click empty ground | Esc |
| Build | Click your factory, then a unit | |
| End turn | End turn button | Space |
| Pan, zoom | Drag empty ground; wheel; + and − buttons | |
| Rotate the view | Rotate button (quarter turns) | Q / E |
| Pause, settings | Menu button | Esc |

## Units (all 8 since 0.3)
A counter web, not a ladder: each unit has a job and a natural prey.

| Unit | Role | Strong against | Weak against |
|---|---|---|---|
| Scavenger | Cheap infantry; captures | Nothing much; holds ground | Scouts |
| Scout | Fast buggy; flanks | Artillery, scavengers | Brawlers |
| Brawler | Heavy walker; front line | Scouts, scavengers | Artillery, lancers |
| Artillery | Ranged (2-3, +1 from high ground) | Brawlers, everything slow | Scouts |
| Lancer | Anti-armour infantry; captures | Brawlers | Scouts, scavengers |
| Flyer | Drone; ignores terrain, no cover; only lancers, flyers and commanders can hit it | Artillery, siege walkers | Lancers (flak) |
| Mender | Repair drone; mends 2 hp on each unit beside it at your turn's start; can't attack | — | Everything |
| Siege walker | Long-range artillery (3-5) | Slow units | Everything up close |

## Commanders (1.0: 4 of yours, 3 enemy warlords)
Each is a unit on the board with one ability. In the campaign they gain ranks (more
health, a stronger ability). A destroyed commander loses the mission.
- **Vell** (0.1): *Overclock*: every unit gets 2 more move points this turn.
- **Mira**: *Patchwork* (mends every unit); **Okon**: *Barrage* (hurts every enemy near
  him); **Brann**: *Bulwark* (less damage until your next turn). The enemy warlords
  Grist (*Scrap Rush*), Sable (*Iron Veil*) and Marrow (*Cold Forge*) lead acts one to
  three and are skirmish foes (docs/campaign.md).

## Progression and structure
- **Campaign:** about 15 handcrafted missions in three acts (one per terrain set), each
  10-20 minutes. Commanders join over the campaign and carry their ranks forward.
  Missions unlock in order; any won mission can be replayed for a better grade.
- **Skirmish:** a generated map from a seed (size and terrain chosen by the player),
  against the AI, with a score (fewer turns, fewer losses) and dated top-five scores, as
  in Boomtown's Endless mode.

## Content scope (first release)
- 8 unit types plus the commanders; 4 commanders of yours and 3 enemy warlords.
- 15 campaign missions in 3 terrain sets (rust desert, ruined city, frozen scrapyard).
- Skirmish map generator, 3 sizes.
- Buildings: headquarters, factory, salvage yard.
- Terrain: open ground, road, rubble, ruins, ridges (height 0-3), water, bridges.
- About 20 synthesised effects. (Music, the owner's Suno theme and battle loop, comes
  in a 1.x update: see Out of scope.)

## Milestones
- **0.1 (vertical slice):** one map (about 14x14), 4 unit types (scavenger, scout,
  brawler, artillery), one commander (Vell), factories and salvage yards, capture, the
  enemy AI, the forecast, undo, the walkthrough bot. Code-drawn placeholder units.
  Answers "is it fun?"
- **0.2:** Blender robots and terrain; sound.
- **0.3:** the remaining four units (lancer, flyer, mender, siege walker), modelled.
- **0.4-0.5:** the other commanders, the campaign's structure and its first act.
- **0.6-0.8:** acts two and three, skirmish.
- **0.9:** polish, accessibility pass.

## Art direction
Since 1.1 (2026-12-01, the studio's graphics upgrade) a shader gives the ground grain
and moves slow light across the water. A miniature wargame table: chunky Blender robots at about a tile's size, rendered from
the four headings a unit can move along (a grid has no diagonals, so eight would never
show); worn team paint with rust patches; isometric terrain blocks with visible height
steps; a rust, ochre and slate palette with your units in teal and the enemy in red-orange
(always also told apart by shape: a team flag on each unit). Effects in code: a lunge,
muzzle flashes, sparks, smoke, a damage number. Inspired by miniature wargames and
tactics games by mood only: none of any existing game's names, units or look (stack/00).

## Audio direction
The owner's Suno theme (a brief in `docs/music-brief.md` when we get there). Effects
synthesised: servo whirs for moves, cannon thumps, artillery whistles, a capture chime,
scrap clinks for income, a power-up for abilities. No voice.

## Targets
- Platform: Windows 10/11, launched from Arcade. Mouse only.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the Iris Xe laptop.
- Save and settings: `%APPDATA%\BinaryBlender\Rustline\`. A mission saves at the start
  of each of your turns.

## Out of scope
Fog of war (it fights pillar 1; maybe later); multiplayer or online anything; random
hit chances; real-time anything; animated robot skeletons (lunges and effects instead);
anything that needs the keyboard. Music is not in 1.0: the owner's Suno tracks
(docs/music-brief.md) can be added in a 1.x update without changing the game.

## Risks and open questions
- **The enemy AI** must feel smart without cheating; the walkthrough bot plays every
  mission to prove each can be won.
- **Balance** across the counter web.
- **Height on an isometric board** must stay readable (rotation helps; the forecast says
  when height counts).
- **Mission content** is the bulk of the work.
- Open: what happens to a destroyed commander in the campaign beyond losing the mission.
