# Rustdeep: design

> **Shelved (2026-11-30).** The owner played the 0.1 prototype: "it's what I imagined,
but it just doesn't play out like i thought it would" — too confusing to steer three
robots in real time. Uninstalled from Arcade; the code stays here for reference.

The game's single source of truth for *what* we're making. Every session reads it
before building; change it in the same commit as any change to the plan. The owner
approved the idea on 2026-11-30 ("our best idea yet") and chose three crew, an
isometric view, and rebuilding fallen crew at a cost ([stack/06](../../../stack/06-making-a-game.md)).
"Rustdeep" is a working title until the owner confirms it.

## Pitch
Under the rusted frontier lies the Deep: the buried war-factories that built every
robot on the surface, still running in the dark. Lead a salvage crew of three robots
down through it, floor by floor, in real time. Your crew fights on its own, each robot
in its own way; set each one's stance, or click its portrait and take it over yourself.
Bring back what you can. Every run goes deeper.

**Feel:** watching a squad you trust handle a fight, then stepping in at the moment it
matters. Gritty robot sci-fi, the same world as Rustline, under the ground.

## Owner decisions (2026-11-30)
- **Genre:** real-time roguelike RPG with a party. Party members act on their own (a
  life-sim's free will), and the player can take direct control of any one of them
  (an action RPG's click to move and attack). Stances steer the ones you don't control.
- **Party size:** three. Easier to read and control, and lighter on the computer.
- **Camera:** isometric.
- **A destroyed crew member** is rebuilt at a cost, not lost for the run.

## Pillars
1. **A crew that thinks for itself.** Left alone, the crew fights sensibly: the tank
   holds the line, the gunner keeps its distance, the mender keeps everyone running.
   Stances and personality traits shape how. Watching them should be a pleasure.
2. **Step in when it matters.** Click a portrait and that robot is yours: move, attack
   and use abilities directly while the others carry on. Pause at any moment and still
   give orders. All with the mouse.
3. **Every run is a salvage story.** Generated floors, scrap and parts to find, fallen
   crew to rebuild, and personalities that grow attached to each other. No two runs
   alike; each one unlocks something for the next.

## Core loop
- **In a room (seconds):** enemies wake; the crew engages by its stances. You watch,
  change a stance, pause to aim an ability, or take over one robot to do something the
  AI wouldn't (kite a brute, grab the loot, finish the sniper).
- **On a floor (minutes):** a handful of connected rooms. Clear them for scrap and
  parts, pick which way to go (a guarded cache, a repair bay, a shortcut), then take
  the lift down.
- **At the lift (between floors):** spend scrap on fitting parts, repairs, and
  **rebuilding** any crew member destroyed on that floor (the cost rises with each
  rebuild in a run). If all three are destroyed at once, the run ends.
- **A run (30-45 minutes):** three depths of four floors, a boss at the bottom of each.
- **Between runs:** salvage brought home unlocks new chassis, traits and starting
  parts.

## Rules (first draft, tuned in the prototype)
- **Real time on a fixed tick.** The simulation steps 30 times a second, apart from the
  drawing, so it is the same at any frame rate, pauses exactly, and runs headless in
  tests much faster than real time.
- **Robots** have hit points, armour (flat damage taken off each hit), a move speed, a
  basic attack (melee or ranged) and two abilities on cooldowns. Abilities are what the
  player most often steps in for.
- **Stances**, set per robot under its portrait, or for all three at once:
  - **Aggressive:** seek out enemies and attack, the weakest in reach first.
  - **Defensive (the default):** stay near the crew, attack what threatens it, guard
    the most hurt ally.
  - **Hold:** stay put and fight from there (chokepoints, ambushes).
  - **Follow:** stick to the robot you control and only fight back.
  The AI uses abilities too, when sensible (mend the hurt, taunt when an ally is
  swarmed).
- **Taking control:** click a portrait (or the robot). That robot follows your clicks;
  the other two keep their stances. Click the portrait again to hand it back.
- **Traits (the life-sim part):** each robot has one or two, which colour its AI:
  *Reckless* chases wounded enemies off its stance, *Cautious* backs off sooner,
  *Protective* drops what it's doing to guard a hurt ally, *Scavenger* grabs loot
  mid-fight, and so on. Hover shows them, and a robot's choices say why ("Reckless:
  chasing").
- **Bonds:** two robots who clear floors together build a bond (a small bonus fighting
  side by side). A rebuilt robot keeps its bonds and traits.
- **Destroyed:** a robot at 0 hit points becomes a wreck where it fell, rebuilt at the
  next lift for scrap. If all three are wrecks, the run is over.

## Player verbs and controls
Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first").

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|
| Take control of a robot | Left-click its portrait (or the robot) | 1, 2, 3 |
| Hand it back to its AI | Left-click its portrait again | same key |
| Move the controlled robot | Left-click (or hold) on the floor | |
| Attack | Left-click an enemy | |
| Use an ability | Left-click its button, then a target if it needs one | Q, W |
| Cancel aiming | Right-click, or click the ability again | Esc |
| Set a stance | Stance buttons under each portrait; a crew-wide row | |
| Pause (orders still work) | Pause button | Space |
| Zoom | Wheel; + and − buttons | |
| Menu, settings | Menu button | Esc |

The camera follows the controlled robot, or the crew's centre when none is.

## Progression and structure
- **Runs:** three depths (the Foundry, the Flooded Works, the Core) of four floors each,
  a boss on the fourth. A floor is generated from handmade room pieces and a seed.
- **The crew:** at the start of a run, pick three robots from the chassis you've
  unlocked; their traits are rolled. Parts found during the run improve them.
- **Unlocks:** salvage banked at the end of a run (won or lost) unlocks chassis, traits
  and starting parts. A short first run teaches the controls.

## Content scope (first release)
- 6 chassis (3 from the start: Bulwark the tank, Gunner the ranged fighter, Mender the
  repair drone; then Sapper, Lancer, Spotter), each with 2 abilities.
- 12 traits; bonds.
- 12 enemy types and 3 bosses across 3 depths.
- About 40 parts (weapon, plating and module slots).
- 3 depths x 4 floors, built from about 30 handmade room pieces.
- Unlocks between runs, a run summary, a dated top five of the deepest runs.
- About 25 synthesised effects. Music: the owner's Suno tracks (a title theme and one
  per depth), added when ready.

## Milestones
- **0.1 (prototype, the deciding question):** one room, three placeholder robots
  (Bulwark, Gunner, Mender), two enemy types (a melee crawler and a ranged spitter) in
  waves, stances, taking control, pause, abilities. A headless test that the crew clears
  the room on its own. It answers: is it fun to watch your crew fight, and to step in?
- **0.2:** Blender robots and room art; a generated floor of rooms; sound.
- **0.3:** the run: floors, the lift, scrap, rebuilding, parts.
- **0.4:** traits and bonds; the title screen and settings; save and resume.
- **0.5-0.7:** depths two and three, bosses, the other chassis and enemies.
- **0.8:** unlocks between runs, run summary, top five.
- **0.9:** polish, accessibility, performance.

## Art direction
Real 3D seen through an isometric camera (orthographic, at a fixed angle), drawn with
the Compatibility renderer: low-poly Blender robots, chunky and readable at a glance.
3D gives facing and motion for free, instead of eight-direction sprite sheets. Robots
animate by moving their parts in code (legs step, turrets turn, recoil, sparks), not
by skeletons. Dark industrial rooms lit by warm work lamps and furnace glow; your crew
in teal, enemies in red-orange, each also told apart by shape and by a ring under it.
Walls between the camera and the crew fade out. Inspired by action RPGs and squad
games by mood only: none of any existing game's names, characters or look (stack/00).

## Audio direction
Synthesised effects: servo steps, gunfire, sparks, the mender's hum, the lift's clank,
ability cues. The owner's Suno music when ready. No voice.

## Targets
- Platform: Windows 10/11, launched from Arcade. Mouse only.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the Iris
  Xe laptop: at most about 24 enemies awake at once, blob shadows, few lights.
- Save and settings: `%APPDATA%\BinaryBlender\Rustdeep\`. A run saves at each lift.

## Out of scope
Multiplayer; keyboard movement (WASD); a full rule editor for the AI (stances and
traits instead); random item stats by the hundred; inventory juggling; voice;
skeletal animation; anything that needs the keyboard.

## Risks and open questions
- **Companion AI quality** is make-or-break (pillar 1), so it's built and tested first.
- **Performance** of real-time 3D on the Iris Xe: measured from the prototype on.
- **Readability in a busy fight:** rings, damage numbers, and pause.
- **Art volume:** 6 chassis, 15 enemies and the room pieces, made by script in Blender.
- Open: the title; how long a first run should be.
