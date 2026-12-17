# Rustline: changelog

What players get in each release, newest first. `npm run release` refuses a version
that has no entry here ([stack/10](../../stack/10-release.md)).

## 1.2.0

- Music: "Dust and Gears" plays on the title screen and "Piston Pulse" through every
  battle, both made by the owner in Suno. The battle loop skips its quiet intro when it
  repeats, so the pulse never drops out. Turn it down or off under Settings, Music.
- Saves from 1.0 and 1.1 load unchanged.

## 1.1.0

- The ground has grain (dirt, concrete or snow, by the map) and slow light moves across
  the water; both pan, zoom and turn with the board (the studio's graphics upgrade,
  2026-12-01). Robots, buildings and ruins are unchanged.
- Saves from 1.0 load unchanged.
- `--bench` (exported exe on the Iris Xe laptop, fullscreen, mission 12 with the AI
  playing both sides, live): 16.67 ms average (60 fps), 95th percentile 17.13 ms,
  first screen 2.6 s, video memory 110 MB.

## 1.0.0

Rustline 1.0: the same game as 0.9.1, signed off by the owner after playing it from
Arcade (2026-11-30: "i like it... let's ship it"), which completes the 1.0 checklist
below.
- A turn-based tactics game of salvaged war robots on an isometric board with height:
  eight machines and their commanders in a counter web, capture and scrap, factories,
  an exact forecast, undo.
- The campaign: fifteen missions in three acts (the Rust Frontier, the Hollow City, the
  Frozen Scrapyard) against Grist, Sable and Marrow; Vell, Mira, Okon and Brann join,
  each with an ability and three ranks; grades and replays; an epilogue.
- Skirmish: generated maps from a seed in three sizes and four styles, three looks,
  three enemy warlords and three difficulties, with dated top-five scores.
- A Field guide, large text, calm effects, and shapes as well as colours throughout.
- From here on, saves and campaign progress keep loading in every 1.x release
  (stack/10-release.md).

**The 1.0 checklist** (stack/10), measured on this PC with the installed exe, fullscreen:
- [x] The design's scope exists: 15 missions in 3 terrain sets, 8 machines, 4 commanders
  (and 3 enemy warlords), skirmish with 3 sizes, about 20 effects. Music is the one gap:
  the owner's Suno tracks come in a 1.x update, now under "Out of scope" in
  docs/design.md.
- [x] The walkthrough bot wins every campaign mission within 40 rounds with every leader
  the player could have, and most generated skirmish maps of every size.
- [x] Budgets: 60 fps in the busiest scenes (Marrow's Heart, 20 × 20, the AI playing both
  sides: average 16.67 ms, 95th percentile 17.5 ms, 3 of 1199 frames over 20 ms; a large
  frost skirmish: 17.5 ms, 6 of 899); first screen in 1.2 s; RAM 666 MB (budget 1.5 GB);
  video memory 113 MB (budget 1 GB); install 110 MB.
- [x] The trust and accessibility baseline (stack/11): offline, saves written safely
  with a backup and damaged files kept, mouse only with keyboard shortcuts as extras,
  every attack forecast before it's made, undo, pause anywhere, text size and calm
  effects, never colour alone (flags, reticles, turn text); audited in 0.9.
- [x] A save from the previous release loads: battle saves from 0.3 on and campaign and
  skirmish files continue (tested), with the ground fingerprint refusing a map that
  changed.
- [x] docs/credits.md is complete: everything is made in this repo.
- [x] The owner played it from Arcade and said yes (2026-11-30).

## 0.9.1

Clearer captures (from the owner's playtest: a half-taken salvage yard looked won).
- After a Capture that doesn't finish, a note says the building isn't yours yet, how
  many points are left, and to capture again next turn with the same unit.
- A building's card says who is capturing it and how many of its points are left.
- The capture bar fills up in the capturing side's colour as the capture goes on.

## 0.9.0

Polish and accessibility.
- **Field guide**, from the title or the pause menu: how to win, every machine (what
  it's strong and weak against, worked out from the damage table), the ground, the
  buildings and the commanders. Opening it mid-battle keeps the battle paused.
- **Easier to read**: attackable targets get white corner brackets (not only red), the
  selected tile has a dark edge on snow, hit-point numbers are bigger and follow the
  text size, and tooltips wrap in a proper card instead of running off the screen.
- **Calm effects** now also leave out the fireball when a machine is wrecked.
- **A tidier top bar** that always fits, even with large text: the round says whose turn
  it is, the ability button carries its charge as a strip, rank shows as stars, the
  enemy speed is an arrow button, and Menu never slides off the screen. (The top-bar
  Undo is gone; Undo move does the same.)
- Greyed-out buttons say why ("Charging: 13 of 20", "Need 15 more scrap"); End turn reads
  "Enemy moving…" during their turn and "3 unmoved: end?" before ending early.
- Changing the text size mid-battle applies at once; Capture, Wait and Undo move no
  longer overlap the hint card; the window can't shrink below 1024 × 576.
- The forecast says "Your Brawler hits their Brawler" when both are the same machine.
- Esc closes Settings instead of quitting the game from the title.
- Wider scrollbars; long mission names on campaign cards end in "…" rather than
  pushing the grade off the card.

## 0.8.0

Skirmish variety and campaign polish.
- **Skirmish themes**: fight on the Frontier, in the City or in the Frost; the map is
  the same for a seed, only the look changes.
- **Choose your enemy** in skirmish: Grist (Scrap Rush), Sable (Iron Veil) or Marrow
  (Cold Forge). The briefing names their ability; the top five remembers both choices.
- **Act complete**: finishing an act says so on the end card, with a look at the next.
- The campaign screen shows which act you're in and how many of its missions you've won
  (and how many at grade S).
- Snow now falls only over the battlefield, and the flakes show against the snow.

## 0.7.0

Act three: The Frozen Scrapyard, and the campaign's end.
- **Five new missions** in the frozen north: The White Road, Brann's Gate, The
  Boneyard, The Cold Furnace and Marrow's Heart. Act three opens once Sable's Citadel
  is won.
- **Marrow**, the warlord behind Grist and Sable: a hunched siege engine with a furnace
  for a heart. Her **Cold Forge** mends her whole army, so finish what you start.
- **Brann joins** after Brann's Gate, with his Bulwark; from The Boneyard on you can
  lead with any of your four commanders.
- **The snow**: snowfields and ice, packed-snow tracks with tyre ruts, black water
  rimmed with ice, wrecks of dead war machines and snowed-in scrapyards, and light
  snowfall (none with calm effects).
- Winning the last mission completes the campaign, with an epilogue.

## 0.6.0

Act two: The Hollow City.
- **Five new missions** in the ruined city of Halden: The Outer Wards, Okon's Battery,
  The Flooded Underpass, Signal Tower and Sable's Citadel. Act two opens once Grist's
  Yard is won.
- **Sable**, a new enemy warlord with her own armoured model. Her **Iron Veil** shields
  her army (like Bulwark), and in her citadel she fights at rank 2.
- **Okon joins** after Okon's Battery, with his Barrage; from The Flooded Underpass on
  you choose who leads.
- **The city**: cracked concrete and asphalt streets with faded lane marks, oily canals,
  ruined city blocks and abandoned car lots for salvage yards.

## 0.5.0

Skirmish: endless battles on new maps, for a score.
- **Skirmish screen**: pick a map size (small, medium, large) and style (river, ridges,
  ruins or mixed), or the classic Outpost; your commander (Vell, or anyone the campaign
  has unlocked, at their campaign rank); and the enemy: Calm, Standard or Hard. Every map
  is made from a seed: roll a new one or type one in to share it. A preview shows the map
  before you start.
- **Fair maps**: each one mirrored so neither side has the better ground, with roads
  between the bases, yards to fight over, and a middle factory pair on bigger maps.
- **Scores**: a win scores for speed, enemy machines destroyed, your losses and the
  buildings you hold, times the difficulty; each map size keeps a dated top five.
  Then Play again, Same map, or Try again after a loss.
- A skirmish in progress continues from the title like any battle.
- The enemy-speed button now reads Steady / Fast enemy.

## 0.4.0

The campaign begins: act one, The Rust Frontier, and four commanders.
- **Campaign**: five missions in order, each with its own map and story: Salvage Rights,
  The Kessel Crossing, Mira's Workshop, The Ridge Line and Grist's Yard. Each opens the
  factory to more machines as you go. Win a mission for a grade (S, A or B, against its
  par for rounds and losses) and replay any you've won for a better one.
- **Commanders**, each with a modelled robot and an ability that charges in battle:
  Vell's **Overclock** (more moves), Mira's **Patchwork** (mends every unit), Okon's
  **Barrage** (hurts every enemy near him, never finishing one) and Brann's **Bulwark**
  (your units take less damage until your next turn, shown as a faint shield). Mira joins
  after the second mission; Okon and Brann come in later acts. Commanders gain ranks as
  they win (stronger abilities that charge faster).
- **Grist** now fights back with **Scrap Rush**.
- **The title** offers Continue, Campaign and Skirmish (the Outpost battle).
- Missions end with the grade, who joined and any rank gained, then Next mission.

## 0.3.0

The full army: four new machines, and a smarter enemy to use them.
- **Lancer** (35): infantry with a shaped-charge lance. Breaks brawlers and siege walkers,
  captures, and is the flak that brings down flyers.
- **Flyer** (60): a gun drone that flies over water, ruins and cliffs and hunts artillery.
  It gets no cover, and only lancers, flyers and commanders can hit it.
- **Mender** (40): a repair drone that mends 2 hit points on each of your units beside it
  at the start of your turn. It can't attack.
- **Siege walker** (100): a huge gun on four legs that fires 3-5 tiles (one more from high
  ground), but not after moving, and is helpless up close.
- **The build card** shows all eight machines in two columns, each with its picture.
- **Outpost** has two more factories, one on each side of the river, so holding the middle
  lets you build faster.
- **The enemy** builds a mixed army that answers yours, keeps its guns where they can
  fire, goes round by the bridges, pulls hurt units back, guards its headquarters and
  presses home when it's ahead. Battles are shorter and more decisive.
- The info card says what a unit can't attack, and the forecast when a target is in the air.
- New sounds: the flyer's rotors and the mender's repairs.
- A battle saved in 0.2 still loads; if either side had taken one of the two middle salvage
  yards, it's now a factory.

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
