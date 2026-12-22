# Scrapwing: design

The game's single source of truth for *what* we're making. Every session reads it
before building; change it in the same commit as any change to the plan. The owner
approved the pitch, pillars, scope and name on 2026-12-16 ("i like the Scrapwing pitch
(including the name)... go ahead and build it").

## Pitch
The war ended decades ago, but nobody switched off the factories. Deep in the valley,
automated foundries still build war machines and send them out to a war that no longer
exists. You fly a rebuilt gunship up the valley to shut them down.

A vertical shooter in the PS1-era mould: detailed ground scrolling under you, weapons
powered up by collecting colours, bombs that clear the screen, and a huge boss at the
end of every stage.

## Pillars
1. **The ground is part of the fight.** Tanks, turrets, boats and factory roofs scroll
   past under you and can be destroyed, while aircraft attack at your height. Two kinds
   of target, always.
2. **Tense but readable.** Moderate bullets, never "bullet hell". Every enemy bullet is
   bright, outlined and easy to see against the darker ground. A death should feel like
   your mistake.
3. **Powering up feels great.** Every pick-up visibly strengthens your fire, and losing
   a life costs some of that power, so staying alive matters.

## Core loop
Fly up a stage, destroying things; collect weapon pick-ups and medals; beat the boss;
see the score tally; on to the next stage. Across runs: a higher score, a harder
difficulty, fewer continues.

## Player verbs and controls
Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first").

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|
| Fly | Move the mouse: the ship follows with a slight lag and a top speed, so it moves smoothly and can't teleport | |
| Fire | Automatic | |
| Bomb | Left click | |
| Pause | Right click, or the Pause button beside the playfield | Esc |
| Fullscreen | Settings | F11 |

While playing, the pointer is confined to the window and hidden (the ship is the
cursor); it's released whenever the game pauses.

## Weapons and pick-ups
- **Main weapon, by colour** (8 levels each; the same colour levels up, another colour
  switches and keeps the level):
  - Red **Scatter**: a wide fan of shots, for crowds.
  - Blue **Lance**: a narrow beam that pierces everything in its column and hits hard.
  - Green **Arc**: lightning that jumps from the nearest enemy to its neighbours.
- **Weapon pick-up**: dropped by carrier craft. It drifts down slowly and changes colour
  every 1.6 seconds, so you choose when to take it.
- **Sub-weapon** (4 levels; only one carried, the other's pick-up switches):
  - **Homing darts**: seek aircraft.
  - **Ground-busters**: drop on ground targets ahead.
- **Bombs**: carry up to 6, start each life with 3. A bomb clears every enemy bullet,
  damages everything on screen for 1.5 seconds, and you can't be hit meanwhile.
- **Medals**: dropped by ground targets. Each one is worth more than the last (100,
  200, 500, 1,000, 2,000, 3,000 ... up to 10,000); one that scrolls away unclaimed
  drops the value back to 100.
- **Extra lives** at 200,000 and 500,000 points, then every 500,000.

## Lives, continues and difficulty
- 3 lives. A bullet that reaches the ship's body costs a life; one that clips a wingtip
  bursts on the hull with a spark (nothing passes through the ship). A hit costs a life, 2 main-weapon levels and 1 sub-weapon level; you return
  at once with 2 seconds of safety and 3 bombs.
- Each stage has two checkpoints: halfway, and the boss. Game over offers a continue
  (unlimited) from the last checkpoint, with 3 lives and the score reset to zero.
- Three difficulties: **Easy** (slower bullets, fewer enemies fire), **Normal**, **Hard**
  (faster bullets, more fire).
- A local high-score table (top 10, with the difficulty and the stage reached).

## Progression and structure
8 stages of about 4 to 5 minutes, so a full run is about 35 to 40 minutes. Stage 1 is
open from the start; reaching a stage unlocks practice of it from the title.

| # | Stage | Ground |
|---|---|---|
| 1 | Scrap Coast | a grey sea, a breaker's beach of hulks, the coast road |
| 2 | Rust Valley | rail lines and freight yards up a dry river |
| 3 | The Dam | a reservoir, the dam wall, the spillway |
| 4 | Foundry Row | roofs, chimneys and slag pools |
| 5 | Magrail Canyon | a canyon with a maglev line |
| 6 | Overcast | above the clouds, convoys of airships |
| 7 | Assembly Halls | the factory floors themselves |
| 8 | The Forge | the core |

## Content scope (1.0)
- 8 stages, each a JSON wave timeline (`data/stages/`) over a sequence of ground
  sections; the stage runs at a fixed scroll speed.
- About 24 enemy types (`data/enemies.json`), 4 mid-bosses, 8 bosses with parts that
  can be shot off.
- 3 main weapons x 8 levels, 2 sub-weapons x 4 levels.
- 6 of the owner's Suno tracks: title, three stage tracks shared across the stages,
  boss, ending.
- About 15 synthesised effects.

## Milestones
- **0.1: Stage 1** (this milestone). Scrap Coast with its mid-boss and boss; all three
  main weapons, both sub-weapons, bombs, medals, extra lives, continues; real art and
  sound; title, settings, pause, results and high scores. The question it answers: does
  mouse control feel good?
- **0.2 onwards**: two stages per milestone, then polish (0.9) and 1.0.

## Art direction
Gritty and robotic: rusted foundries, rail yards, a dam, a scrap sea. Everything is
rendered from Blender scripts (`art_src/`), seen from straight above with light from
the upper left, the PS1-era pre-rendered look. Ships and vehicles are toned metal with
hazard stripes and glowing vents; the player's ship is warm orange and cream so it
never hides in the scenery. The ground is muted and slightly darkened so the bright
enemy bullets (pink-red cores, white rims, a dark outline) always read. Aircraft cast
a soft shadow on the ground below them. The vertical playfield sits in the middle of the
16:9 screen; the side panels show score, lives, bombs and weapon levels over artwork.
Influences by mood only: late-90s arcade vertical shooters.

## Audio direction
The owner's Suno tracks: "Title Theme" on the title, "Stage Track 01-03" for the stages
(1 and 4 share track 1, 2 and 5 track 2, 3, 6 and 7 track 3; 8 TBD), "Boss Theme" for
every boss, "End Theme" after the last boss. Effects synthesised in
`audio/src/make_audio.py`: shots, hits, small and big explosions, pick-ups, medal
chime, bomb, a warning siren for the boss, the player's death, an extra life. No voice.

## Targets
- Platform: Windows 10/11, launched from Arcade.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the Iris
  Xe laptop: 60 fps with a few hundred bullets on screen.
- Save and settings: `%APPDATA%\BinaryBlender\Scrapwing\`.

## Out of scope
Two players, online scores, replays, a bullet-hell difficulty, keyboard or gamepad
flying (mouse is the control), name entry for scores (needs the keyboard).

## Risks and open questions
- **Mouse feel** is the biggest risk; 0.1 exists to test it. The follow lag and top
  speed are single numbers in `data/tuning.json`.
- **Bullets against detailed ground**: outlined bullets and a muted ground.
- **Boss art volume**: big sprites with parts that rotate and break.
- **Difficulty tuning** needs the owner's play. Bots only prove a stage can be finished
  and that no pattern is impossible to dodge, not that it's fun.
