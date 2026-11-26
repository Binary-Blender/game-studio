# Rustline: the campaign (0.4 contract)

The shared plan for 0.4: commanders with their own abilities and ranks, the campaign's
data, its screens and its saves, and act one's five missions. Each part is built against
this page; change the page first if a part needs something different.

## Commanders (`data/rules.json` "commanders")
Each has `name`, `ability` (the effect id), `ability_name` (what the player sees),
`charge` (meter points to fill, earned as now: damage dealt and taken), `about`.

| id | Side | Ability id | Ability name | Charge | Effect at rank 1 (each rank above 1) |
|---|---|---|---|---|---|
| `vell` | player | `overclock` | Overclock | 20 | Units that haven't moved get +2 move this turn (+1) |
| `mira` | player (joins after mission 2) | `patchwork` | Patchwork | 18 | Every one of your units mends 3 hp now, up to full (+1) |
| `okon` | player (act two) | `barrage` | Barrage | 24 | Every enemy within 3 tiles of Okon takes 2 damage; never below 1 hp (+1 damage) |
| `brann` | player (act three) | `bulwark` | Bulwark | 20 | Your units take 30% less damage until your next turn starts (+5%) |
| `grist` | enemy, act one | `overclock` | Scrap Rush | 22 | as Overclock |

Ranks are 1-3. A higher rank also needs 15% less charge per rank above 1: charge × (1 −
0.15 × (rank − 1)), rounded (Vell 20/17/14). Barrage hits only enemies above 1 hp, within
3 steps; its damage charges only the side that takes it, and Bulwark softens it. Bulwark
cuts all damage the side takes, counters included.
The forecast shows Bulwark's reduction. The AI uses every ability sensibly (Patchwork
when the side has lost a lot of health; Barrage when it would hurt three or more units or
finish a hurt commander... never kill; Bulwark when many of its units are threatened).

## Battle options
`Battle.setup(map_data, rules_data, options := {})`. `options` (all optional):
- `commanders`: [player id, enemy id], overriding the map's.
- `ranks`: [player rank, enemy rank], default [1, 1].
- `mission`: the mission id (kept in the save, for Continue and the end card).

A map may add:
- `buildable`: the unit types its factories may build (else `rules.buildable`).
- `starting_scrap`: [player, enemy] (else `rules.starting_scrap` for both).

All of these are saved by `to_dict()` and restored by `from_dict()`; a save without them
(0.3) loads as before.

## Commander sprites
The unit type stays `commander`; the board draws `art/units/commander_<id>_<side>_<k>.png`
when it exists, else today's `commander_<side>_<k>`. `Art.unit_icon("commander_<id>", 0)`
is the commander's portrait on the campaign screen.

## `data/campaign.json`
```json
{
  "start_commanders": ["vell"],
  "acts": [
    {"id": "act1", "title": "The Rust Frontier", "about": "one line",
     "missions": [
       {"id": "m01", "map": "m01", "title": "Salvage Rights",
        "briefing": "two to four short sentences: the situation and the goal",
        "commander": "vell",
        "par": {"rounds": 12, "lost": 4},
        "unlocks": ["mira"]}
     ]}
  ]
}
```
- `commander`: the player's commander for this mission, or `null` to let the player
  choose among those unlocked.
- `unlocks`: commanders who join once this mission is won.
- The enemy commander, units and buildings come from the map.
- Missions unlock in order; any won mission can be replayed.

## Grades
Won within par rounds and losing no more than par units: **S**. Within par + 4 rounds:
**A**. Any other win: **B**. The best grade per mission is kept.

## Campaign progress (`Saves`)
`user://saves/campaign.json` (written like the battle save: `.tmp`, `.bak`, damaged kept):
```json
{"version": 1,
 "won": {"m01": {"grade": "A", "rounds": 14, "lost": 3}},
 "unlocked": ["vell", "mira"],
 "ranks": {"vell": 2},
 "wins_with": {"vell": 3}}
```
A commander gains a rank after every two missions won with it, up to rank 3; only a
mission's first win counts, so replays can't farm ranks. `unlocked` lists only those who
joined (the starting commanders come from `start_commanders`). The enemy's rank is the
act's `enemy_rank`, else 1. "New best" shows when a replay beats the earlier grade; at the
same grade, fewer rounds (then fewer losses) quietly replaces the record.

## Screens
- **Title:** Continue (a battle in progress, as now), **Campaign**, **Skirmish** (its own screen
  since 0.5, docs/skirmish.md), Settings, Fullscreen, Quit.
- **Campaign:** the act's title and line; its missions in order as cards (locked, open,
  or won with the best grade and rounds); picking an open or won mission shows its title
  and briefing, the commander (or a choice of the unlocked ones, with portraits, rank and
  ability), and **Start**. Back to the title.
- **Battle:** the briefing card shows the mission's title and briefing above the goals.
- **End card:** a won mission shows the grade (and "New best" when it is), anything
  unlocked or a rank gained, and **Next mission** (if there is one) and **Campaign**. A
  lost one offers **Try again** and **Campaign**. (Skirmish has its own end card, docs/skirmish.md.)

## Act one: The Rust Frontier
Vell's salvage crew pushes into Grist's raider country. Each mission adds units to the
factory list, so the army grows as the player learns it.

| # | Title | Map idea | Buildable | Notes |
|---|---|---|---|---|
| m01 | Salvage Rights | small (about 10 × 10), flat, a few yards; Grist's scouts | scavenger, scout | Learn to move, capture and fight. |
| m02 | The Kessel Crossing | a river with one bridge and a ford of rubble; enemy artillery | + brawler, artillery | Unlocks Mira. |
| m03 | Mira's Workshop | ruins and a walled town; hold out, then break out | + lancer, mender | Commander choice (Vell or Mira). |
| m04 | The Ridge Line | high ridges and cliffs; enemy flyers | + flyer, siege | Height matters. |
| m05 | Grist's Yard | Grist's fortified base, two factories each | all | Act one's finale. |

Every mission must be winnable by the walkthrough bot within 40 rounds, with its
commander alive (tests/test_campaign.gd; m03 with each commander the player could pick).
Par rounds are the bot's plus a little; par losses about half the bot's, since it spends
units freely. Bot-against-AI results swing on one unit, so re-run the playtest after any
AI change.
