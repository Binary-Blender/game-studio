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
see your score against par, next hole. Nine holes make a course (about half an hour), in three
lands of three, ending at sunset; a better card, a birdie or an ace is the reason to go again.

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
slower. A putt only climbs, except on Hard and Nightmare, where it falls to the line too.

## Difficulty
The owner found 0.3.0 "excellent" but "a bit easy", "perfect for a beginner", and asked on
2026-12-24 for it to stay as Easy with Normal, Hard and Nightmare above it: a "faster bar, ball
travels farther when bouncing / rolling, stuff like that". So **Easy is frozen**: tune the others.

| | Easy | Normal | Hard | Nightmare |
|---|---|---|---|---|
| Bar to full, and back | 1.25 s, 1.1 s | 1.0, 0.88 | 0.8, 0.7 | 0.64, 0.56 |
| The gold either side of the line | widest | | | about half |
| Worst miss | 6 degrees | 8 | 10 | 13 |
| A full drive's run after landing | about 40 m | 50 | 55 | 60 |
| Green speed (how hard it slows a putt) | 100% | 92% | 84% | 76% |
| Wind | as the hole says | x1.3 | x1.6 | x2 |
| Aiming arc | all | all | half | none |
| Power marker on the bar, slope dots | yes | yes | yes | no |
| Accuracy click on putts | no | no | yes | yes |
| Mulligans to start with | 1 | 1 | 0 | 0 |

The courses, clubs, par, penalties, gold rings and medals are the same at every level. Greens
firm up only a little, because an island green still has to hold a full drive: at every level a
sweep of aim and power finds plenty of tee shots that stay dry. Drumline and The High Road are
strings of small landing places, so their fairways hold as greens do (`"holds"` in the json). Each level keeps its own best
cards and holes; scores from before there were levels are Easy's. It's chosen on the title
screen, remembered, and fixed for the round.

## Rules
- **Clubs**: driver, iron, wedge, putter. The game picks the club that suits the spot you
  point at; picking one yourself sticks until the next shot.
- **The arc is honest about height, but not about wind.** The marker shows where the ball
  first lands in still air. Wind and the roll after landing are yours to judge.
- **The lie matters**: rough takes 15% off, stone and planks 10%, sand 35% (the wedge
  loses less).
- **Water, cloud, lava, or a ball lost far from the hole**: one penalty stroke, play again from where you were.
- **Gold rings** hang on the brave line of each hole. Fly through one for a **mulligan**: take
  back your last shot, stroke and all. A round starts with one. A ring pays once a round.
- **Ten strokes is the most a hole can cost**, so one bad hole never ruins an evening. A finished
  hole stays finished: no mulligan after the last stroke.

## Progression and structure
All courses are open from the start. Each keeps its best card and best score per hole.
Medals per course: bronze for finishing, silver for par, gold for five under. A round can also
start at hole 4 or 7, straight into a later land; that plays for hole records, not a medal.

Up to 0.2 a course was its first three holes. Those cards can't be compared with nine, so 0.3.0
puts them by in the save and starts the best cards afresh; the best score on each hole stays.

## Content scope (0.3)
The owner asked for nine holes a course on 2026-12-24, with "some amazing scenery that shows off"
the realistic terrain. Every land is a par 3, a par 4 and a par 5: par 36 a course.

| Course | Land | Holes | The toys |
|---|---|---|---|
| Cloudpine Pass | The pass, morning | 1 First Light, 2 The Miller's Gate, 3 Gorge Hop | The ledge drive, the windmill, the plank bridge |
| | Mirror Lake: golden larches, first snow, a glacier | 4 Mirror Lake, 5 Icefall, 6 The Luge | The island green, the ice arch, the half-pipe and the long bridge |
| | Above the Clouds: crags in a sea of cloud, sunset | 7 Stepping Out, 8 Avalanche Gun, 9 Cloud Nine | The leap, the cannon, the cable car |
| Coral Chain | The islands, noon | 1 Sandbar Stroll, 2 Old Thunder, 3 Drumline | The sandbar, the cannon, the three floating drums |
| | The Thousand Pillars: limestone towers in a green bay | 4 The Keyhole, 5 Temple Gate, 6 The High Road | The arch, the temple gate, the bridge between tower tops |
| | Fire Island: a volcano at dusk | 7 Black Sand, 8 Old Faithful Enough, 9 Into the Crater | The lava, the geyser, the crater that gathers the ball |
| Ember Canyon | The red rock, noon | 1 The Window, 2 Runaway Cart, 3 Devil's Dance | The stone arch, the mine cart and the ramp, the dust devil |
| | Blue Falls: turquoise pools in a canyon | 4 The Plunge, 5 Travertine, 6 The Narrows | The waterfall, the terraces, the slot and its cart |
| | Sea of Sand: dunes at sunset, balloons overhead | 7 Crescent, 8 The Old Bones, 9 The Last Voyage | The dune, the ribcage, the broken ship |

Ember Canyon replaced Silver Sea, the Moon course of 0.1, on 2026-12-24: the owner wanted
another beautiful natural place instead.

About 25 sound effects, six ambiences. Music: the owner's Suno tracks, when they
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
A golfer character (added in 0.2.0), multiplayer, unlockable gear, a course editor, more than nine
holes (27 since 0.3.0).

## Risks and open questions
- Is the three-click swing the feel the owner had in mind, or would they rather pull back and
  let go? The playtest decides; the rules don't care which.
- Forward+ landscapes on an Iris Xe: settled. On 2026-12-23 the Balanced picture held the
  screen's 60 fps on holes 1 and 3 of every course at 1920 x 1080 on the owner's laptop
  (average 16.6 ms, 95% of frames under 17.8 ms with vsync on). Fast and Best are there
  for weaker and stronger machines.
