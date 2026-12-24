# Faraway Greens: design

The game's single source of truth for *what* we're making. Change it in the same commit
as any change to the plan ([stack/06](../../../stack/06-making-a-game.md)).

The owner asked for this game on 2026-12-23: a golf game in our 3D stack with classic
"simple and addicting" mechanics and beautiful, interesting courses, "maybe something like
oversized mini golf", in places such as a mountain range, the moon and ocean islands. The
title, and everything below that goes past that request, is the team's proposal until the
owner has played 0.1.

## Pitch
Mini golf blown up to the size of a landscape. Drive off a mountain ledge, roll through a
windmill the size of a house, get fired between islands by an old cannon, and
play through a stone arch in a red-rock canyon.

## Pillars
1. **Three clicks, one more try.** Point at a spot, then click for power and click for
   accuracy. Anyone gets it in one hole; nobody hits every one perfectly.
2. **Somewhere you'd like to be.** Every hole has a view worth stopping for, on a laptop
   with no graphics card.
3. **One big toy per hole.** Each hole is built round one thing you remember it by.

## Core loop
Fly over the hole, pick a spot, read the wind and the slope, swing, watch it go. Hole out,
see your score against par, next hole. Three holes make a course (about ten minutes); a
better card, a birdie or an ace is the reason to go again.

## Player verbs and controls
Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first").

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|
| Aim | Move the pointer over the ground: the marker and the arc follow it | |
| Swing | Click to start the bar climbing, click at the marker for power, click as it falls to the line for accuracy (putts: no accuracy click) | Space |
| Cancel a swing | Right click, or the Cancel button, before the power is set | |
| Look around | Drag with the right button, or the turn buttons | |
| Change club | The club buttons (the game picks one for you) | |
| See the whole hole | The Overview button | Tab |
| Take a shot back | The Mulligan button | |
| Pause | The Menu button | Esc |

## The swing bar
One upright bar beside the ball (the owner's choice, 2026-12-24; 0.1.1 had two bars lying
down). It climbs from the line near its foot; the white marker on it is the power that lands
on your spot. Once the power is set it falls again, and the third click is judged by how
close it is to the line: above is early (the ball goes left), below is late (right), the
gold is dead straight. Miss it altogether and it's the worst late click. The club comes
down with the bar, so the line is also the moment it meets the ball. Short shots fall
slower. A putt only climbs.

## Rules
- **Clubs**: driver, iron, wedge, putter. The game picks the club that suits the spot you
  point at; picking one yourself sticks until the next shot.
- **The arc is honest about height, but not about wind.** The marker shows where the ball
  first lands in still air. Wind and the roll after landing are yours to judge.
- **The lie matters**: rough takes 15% off, stone and planks 10%, sand 35% (the wedge
  loses less).
- **Water, or a ball lost far from the hole**: one penalty stroke, play again from where you were.
- **Gold rings** hang on the brave line of each hole. Fly through one for a **mulligan**: take
  back your last shot, stroke and all. A round starts with one. A ring pays once a round.
- **Ten strokes is the most a hole can cost**, so one bad hole never ruins an evening. A finished
  hole stays finished: no mulligan after the last stroke.

## Progression and structure
All courses are open from the start. Each keeps its best card and best score per hole.
Medals per course: bronze for finishing, silver for par, gold for three under.

## Content scope (0.2)
| Course | Holes | The toys |
|---|---|---|
| Cloudpine Pass (mountains, morning) | First Light (3), The Miller's Gate (4), Gorge Hop (5) | The ledge drive, the windmill, the plank bridge |
| Coral Chain (islands, noon) | Sandbar Stroll (3), Old Thunder (4), Drumline (5) | The sandbar, the cannon, the three floating drums |
| Ember Canyon (red-rock desert) | The Window (3), Runaway Cart (4), Devil's Dance (5) | The stone arch, the mine cart and the ramp, the dust devil |

Ember Canyon replaced Silver Sea, the Moon course of 0.1, on 2026-12-24: the owner wanted
another beautiful natural place instead.

About 20 sound effects, one ambience per course. Music: the owner's Suno tracks, when they
make them ([music-brief.md](music-brief.md)).

## Art direction
Realistic, sunlit places with giant toys in them, aiming at the look of a 2016 console golf game:
deep natural greens, photographed skies and ground, scanned plants, and a golfer who swings with
the bar. Greens are always the brightest thing in view, so the eye finds the target.
Mood references only: postcard alps, a tropical brochure, red-rock desert at noon.

## Audio direction
Wooden knocks, soft turf, a bright little fanfare for a good hole. Wind, surf or a low hum
under each course.

## Targets
- Platform: Windows 10/11, launched from Arcade.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the Iris Xe laptop.
- Save and settings: `%APPDATA%\BinaryBlender\FarawayGreens\`.

## Out of scope for 0.1
A golfer character, multiplayer, unlockable gear, a course editor, more than nine holes.

## Risks and open questions
- Is the three-click swing the feel the owner had in mind, or would they rather pull back and
  let go? The playtest decides; the rules don't care which.
- Forward+ landscapes on an Iris Xe: settled. On 2026-12-23 the Balanced picture held the
  screen's 60 fps on holes 1 and 3 of every course at 1920 x 1080 on the owner's laptop
  (average 16.6 ms, 95% of frames under 17.8 ms with vsync on). Fast and Best are there
  for weaker and stronger machines.
