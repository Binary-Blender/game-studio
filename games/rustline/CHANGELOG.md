# Rustline: changelog

What players get in each release, newest first. `npm run release` refuses a version
that has no entry here ([stack/10](../../stack/10-release.md)).

## 0.2.0

The robots arrive, and the battlefield gets its sound.
- **Modelled robots**: scavengers with scrap packs and grabbing claws, scout buggies,
  heavy brawlers with big fists, tracked artillery, and the two commanders (Vell with a
  crest and shoulder cannon, Grist with horns and a cleaver). Worn team paint, rust and
  glowing eyes. They turn to face where they move and whom they fight.
- **Modelled buildings**: the command bunker, the salvage works with its stack and crane,
  scrap-heaped salvage yards and broken ruins, each seen from all four sides as you turn
  the view. Flags and the headquarters' gold star show who holds what.
- **Effects**: muzzle flashes, sparks, and artillery shells that arc across the map and
  land before their target blows up. The ground has pebbles, cracks, scrub and rock
  layers in the cliffs.
- **Sound**: servo footsteps, buggy engines and grinding treads; cannon hits, artillery
  whistles and explosions; capture ratchets and chimes, scrap clinks when your income
  comes in, the factory building, Overclock powering up, a horn for each side's turn, and
  victory and defeat. Volume sliders for master, music and effects are in Settings.
  Music comes later (the owner's).
- **A new Arcade cover**: the two sides facing off at the river.

## 0.1.1

From the first playtest: what you're fighting for is now clear.
- **A briefing opens each new battle**: defeat Grist's raiders by destroying Grist,
  capturing their headquarters, or destroying every enemy machine; you lose if Vell
  falls, your headquarters is taken, or your army is gone. It also explains the Outpost
  (the battlefield's name), the flags, and scrap.
- **Menu repeats how to win**, so you can check at any time.
- **Headquarters carry a gold star**, like the commanders: the star marks what wins or
  loses the battle.
- **Pointing at Grist or their headquarters** says that destroying or capturing it wins
  (Grist used to be described as "your commander").

## 0.1.0

The first playable battle, to answer "is it fun?" (placeholder art, no sound yet).
- **Outpost**: a 14 × 14 battlefield split by a river with two bridges, ridges with ruins
  on top, and eight salvage yards to fight over. You start bottom-left, Grist's machines
  top-right.
- **Four units and a commander**: scavengers (cheap, they capture), scouts (fast, they
  hunt artillery), brawlers (the front line), artillery (2-3 tiles, one more from high
  ground, but not after moving), and Vell, your commander, who captures too. If Vell
  falls, the battle is lost; fell Grist, take their headquarters or destroy every
  machine to win.
- **Every move is readable**: click a unit and its reach lights blue and its targets red;
  hover a target and the forecast says exactly what the attack will do, and what comes
  back. No dice.
- **Ground matters**: cover from rubble, ruins and buildings; height adds cover against
  attacks from below, and climbing costs a move.
- **Scrap**: every building you hold pays 10 a turn; build at your factory.
- **Overclock**: Vell's meter fills as your units fight; full, it gives every unit 2 more
  moves for a turn.
- **Forgiving clicks**: undo a move until the unit acts; End turn asks once while units
  haven't moved; right-click steps back.
- The enemy's turn plays itself, one move at a time (calm or fast).
- Turn the view a quarter at a time, zoom and pan. Saves at the start of each of your
  turns; Continue from the title.
