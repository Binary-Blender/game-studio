# Hard Shoulder: design

The single source of truth for what we're making. Approved by the owner, who played
it on 2026-12-01: "the game is super fun. it captures the feel i was going for
exactly." Treat this build as the baseline: tune it, don't redesign it.

## Pitch

Design an armored car in the garage, then escort a convoy of cargo rigs down a
raider-infested desert highway. The guns aim and fire on their own; you drive,
turning the side with armor and ammo toward the swarm and keeping the battered side
away.

Third version of the car game, set by the owner on 2026-12-01:

> you design your car and drive it using Diablo like controls, but the game handles
> all the shooting automatically. then the player's job is to drive the car to put it
> in a better position to fight, like making sure the side with more ammo is facing
> the opponent, or the side where the armor has taken a lot of damage is facing away.

The owner chose: protecting a convoy, a PC game (not mobile), guns choose their own targets,
and rebuilding in Godot with Blender models for better graphics. A big open-world RPG
is a possible later step once this plays right. The earlier ARPG ("Diablo with cars")
and the rules-based version stay in `C:\Users\chris\Documents\_Dev\car-wars`. Nothing from any tabletop rulebook
is used: names, numbers and art are all original.

## Pillars

1. **Facing is the decision.** Every moment asks which side of the car faces the
   danger. Four armored sides, guns that fire only into their own side's arc.
2. **An arcade swarm.** Owner, 2026-12-01: "more like you're getting swarmed by a
   group of raiders, you're trying to avoid collisions and manuever in a chaotic
   environment. give it more of an arcade feel."
3. **Build, drive, rebuild.** The garage is where the plan is made; the road tests it.

## The one decision

Every moment asks: **which side of my car is facing the danger?**

- **Four sides.** Each side of the car (front, right, back, left) has its own armor.
  A hit lands on whichever side faces the shot. The sides are cut by the body's
  corner diagonals, so on a long car the flanks are big targets.
- **When a side is gone.** Once a side's armor is used up, hits go into the
  structure, and they can knock out the guns on that side.
- **Guns.** Each gun sits on one side and fires only into that side's arc. The guns
  choose targets, lead them and fire on their own. Ammo runs out.
- **Turning costs.** The car can't spin on the spot: the turn rate drops at speed
  (sideways grip is capped) and with weight. Swinging round to show fresh armor takes
  time you may not have.
- **The road bends.** Each haul's highway has its own straights, bends and S-bends,
  built from the haul's seed; later hauls bend tighter and more often. A station
  stays in its lane round a bend, so the car swings with the convoy, leans through the
  turn and has to run faster on the outside. The camera swings round slowly, so you
  see the road sweep across the screen before the view settles. (The owner asked for
  it on 2026-12-02, after their 9-year-old played three hauls and loved it.)
- **Driving is station keeping.** Clicking sets a spot *relative to the convoy*, so
  the car settles there and rides along. A spot behind you means easing off. The car
  never turns round while escorting. Clicking a raider sits you on its tail, which
  points your front guns at its back.

## Core loop

1. **Garage.** Choose a chassis (Kestrel hatchback, Marauder sedan, Brute pickup).
   Each has a different number of mounts per side and a weight it can carry. Fit guns
   to sides, add or strip armor per side, repair, rearm, paint. Weight slows the car
   and its turning, and you can't roll out overloaded.
2. **Haul.** Escort 1 to 3 rigs over 2.4 to 4.4 km. It's a swarm (owner, 2026-12-01:
   "more like you're getting swarmed... avoid collisions and maneuver in a chaotic
   environment... more of an arcade feel"):
   - A steady trickle tops the pack up to a cap (7 on haul 1, up to 16).
   - Surges of 5 to 12 roar up from behind, pour off the dunes, or pull out ahead.
   - Every haul has a **Longshot** rocket truck to hunt down (two from haul 4). It
     locks onto a rig with a red beam for 2.4 s, then fires a three-rocket salvo.
     Rockets hit the first thing in their path, so your car can take the salvo for the rig.
   - Hauls 4, 7, 10 and so on end with a war rig.
   - Wrecks stay on the road as obstacles. Wreck blasts hurt only raiders, so a kill in
     a pack can set off more.
   - Quick kills chain: +20% bounty per raider in the chain, up to triple.
   - About one wreck in five drops a crate (armor, ammo or repair). Crates sit still on
     the road, so grabbing one means dropping back into the pack. A Longshot drops all three.
3. **Pay.** You're paid for each rig delivered, plus bounties for every raider wrecked.
4. **Failure.** If your car or the whole convoy is destroyed, you get no pay and no
   bounties. The garage's "insurance" restores your car to how it left, so there's no
   death spiral. Then try again.

## Raiders

| Raider | What it does | How to answer it |
|---|---|---|
| Scrapper (bike) | Rides up your tail and sprays a chaingun | Mines or a rear gun, or brake hard so it overshoots into your front guns |
| Buzzard (buggy) | Side gun, pulls alongside | Show it your gun side, not your thin side |
| Lobber | Hangs back and fires rockets | Ride its tail, or keep the rigs between you |
| Hothead (bomb bike) | Closes on a rear quarter, blinks, then dashes in and explodes on contact | Kill it at range; dodge the dash. Shot near you, it still blows |
| Longshot (rocket truck) | Hangs back, locks onto a rig, fires a heavy salvo | Hunt it first, or park in the beam and take the rockets on your armor |
| Rambler (plated pickup) | Lines up beside its target, flashes its lights, then rams | Brake or speed up during the flash: the charge is aimed when it launches |
| Ironclad (war rig) | Sits beside a rig with cannons on both flanks | Go after its thinner back armor |

Raiders react about half a second late (they act on where they last saw you), so
sharp braking and swerving work against them.

## Player verbs and controls

Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first"). There
are no keyboard shortcuts.

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|
| Take up a position beside the convoy | Left-click the road (hold to keep steering at the cursor) | none |
| Ride a raider's tail | Left-click the raider | none |
| Inspect a raider | Hover it: what it is, who it's after, its armor per side | none |
| Zoom | Mouse wheel | none |
| Pause, sound | Buttons, top right | none |
| Fit guns, armor, paint, repair | Garage panels and buttons | none |

## Progression and structure

Hauls in order, each a little longer and fiercer; a war rig ends hauls 4, 7, 10 and
so on. Pay and bounties buy guns, armor, chassis and repairs. A failed haul pays
nothing, and "insurance" restores the car to how it left, so there's no death spiral.
The bot reaches haul 5 or 6 in a career; there's no last haul.

## Content scope (first release)

- 3 chassis (Kestrel, Marauder, Brute), 5 guns, 7 raider types, the cargo rig and the
  war rig, about 20 roadside props, all from one Blender script.
- Every sound synthesised in code; no music yet.

## Art direction

- **Engine.** Godot 4.7, Forward+ renderer.
- **Lighting.** Golden-hour sun with soft shadows, sky light, ambient occlusion (SSAO),
  bloom on lights and fire, light haze.
- **Models.** Every vehicle and prop is generated by a Blender script with bevelled,
  smooth-shaded parts. Blender only names the materials; `look.gd` builds the real ones
  (clearcoat paint with triplanar grime, worn steel plates, rust and so on).
- **Ground.** One shader draws the desert, the gravel shoulders and the worn
  four-lane road with its markings. A plane under everything is desert only; the road
  is a ribbon laid along the bends whose edges are plain desert, so there's no seam.
- **Damage you can see.** Armor plates on each side darken as they're chewed up and
  fly off when they're gone. Guns get knocked off. Smoke appears at half structure and
  fire at a quarter, and wrecks burn and leave scorch marks.
- **Performance.** On Intel Iris Xe graphics it runs at 45–60 fps in a fight, and at
  55 with a dozen raiders, a rocket truck and crates on screen. Wiping a whole pack in
  one frame dips hard; only the first three blasts in a frame get full effects.

## Audio direction

Short synthesised effects (guns, blasts, lock-on warnings, pickups), made at start-up
in `game/sfx.gd`. No voice. Music, if any, would be one of the owner's own tracks.

## Balance

The bot uses only mouse orders, grabs nearby crates and shops between hauls. After the
swarm rework (2026-12-01) it delivers haul 1 with the starter car on 5 of 5 seeds,
wrecking 60 to 80 raiders each time. In 3 careers it reached hauls 5, 5 and 6, with
retries. It's a crude player: it doesn't plan its purchases well, and a person reads
the road better but reacts slower. The dials, all in `haul.gd`:

- `trickle_every` and `cap`: how thick the steady pack is.
- `budget`: surge size.
- `scale`: raider toughness per haul.
- `pay`.

And in `defs.gd`:

- Each raider's `dmg_mul` and `bounty`.
- Hothead `bomb`.
- Structure and load per chassis.

And in `sim.gd`: `CRATE_CHANCE` and `CHAIN_WINDOW`.

## Targets

- Platform: Windows 10/11, launched from Arcade.
- **Renderer: Forward+** (`game.json` `"graphics": "3d"`). The owner chose it for
  this game on 2026-12-01, and the same day made Forward+ the studio's renderer for
  every 3D game ([stack/13](../../../stack/13-3d-games.md)). Its look depends on Forward+ soft
  shadows and ambient occlusion. A Compatibility test render came out washed out
  and flat.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the
  Iris Xe laptop, except the frame rate: the owner chose Forward+ (2026-12-01) knowing
  it holds about 55 fps rather than 60 in a full swarm. Measured with the real-GPU
  capture: 45-60 fps in a fight, about 55 with a dozen raiders, a rocket truck and
  crates on screen. Wiping a whole pack in one frame dips. There's no `--bench`
  argument yet.
- Save: `%APPDATA%\BinaryBlender\HardShoulder\saves\career.json`.
- Rating: teen; vehicles blow up, no people shown, no blood.

## Out of scope

- Keyboard controls (unless the owner asks).
- Anything from a tabletop rulebook: names, numbers and art are all original.

## Risks and open questions

- A possible later step the owner named: a big open-world RPG built on this, "once
  we get the game working how we want it". The road now curves; it would also need to
  branch.
- Settings (volume sliders, fullscreen, text size, reduced flashes) from
  [stack/11](../../../stack/11-player-trust.md) aren't built yet: only a sound toggle.
