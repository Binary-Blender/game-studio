# Rustline: the campaign (0.4 contract, act two in 0.6, act three in 0.7)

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
- **Campaign:** the act's title and line (and, since 0.8, "Act 2 of 3" and the act's
  wins and S grades at the right); its missions in order as cards (locked, open,
  or won with the best grade and rounds); picking an open or won mission shows its title
  and briefing, the commander (or a choice of the unlocked ones, with portraits, rank and
  ability), and **Start**. Back to the title.
- **Battle:** the briefing card shows the mission's title and briefing above the goals.
- **End card:** a won mission shows the grade (and "New best" when it is), anything
  unlocked or a rank gained, "Act complete" with the next act's title and line after an
  act's last mission (0.8; not after the campaign's last, which has its epilogue), and **Next mission** (if there is one) and **Campaign**. A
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

## Act two: The Hollow City (0.6)
Grist's maps lead to the ruined city of Halden, held by **Sable**, a cold, patient
warlord who fortifies everything she takes. Okon, an artillery chief whose crew Sable
scattered, joins after mission 7.

- **Theme:** a map may set `"theme": "rust"` (default, act one), `"city"` (act two) or
  `"frost"` (act three, later). The board draws the ground in the theme's palette (city:
  cracked concrete and asphalt greys with rust stains; streets as dark asphalt with
  faded lines; water dark and oily) and may draw theme-specific scenery; rules don't
  change with the theme. The campaign screen's backdrop is the mission's own map, so it
  follows the theme. Skirmish maps stay `rust` (a skirmish theme choice can come later).
  As built: `Style.theme_colours(name)` gives each theme's ground palette (an unknown
  name falls back to rust), the board's `theme()` reads the map's key, and city maps draw
  ruins as `ruins_city` (four ruined block shells) and yards as `yard_city` (car lots)
  where that art exists (`Art.has_structure`).
- **Sable** (`rules.json` commanders): `"sable"`, enemy, ability `bulwark`, ability name
  **Iron Veil**, charge 22; her own model (tall, armoured, a long coat of plates, a
  visor slit, a heavy rifle; no horns, unlike Grist); in both colours like the others.
- **Act entry** in `data/campaign.json`: `{"id": "act2", "title": "The Hollow City",
  "about": ..., "enemy_rank": 1, "missions": [m06..m10]}`; act two unlocks when m05 is won
  (the existing order rule). m07 `unlocks: ["okon"]`. Commander choices from m08 on
  (null); m06 and m07 are Vell's.
- **Buildable:** everything from m06 (the army is complete); variety comes from the maps.

| # | Title | Map idea | Notes |
|---|---|---|---|
| m06 | The Outer Wards | the city's edge: broken blocks, a few long avenues | Sable's scouts and lancers; learn street fighting. |
| m07 | Okon's Battery | Okon's crew pinned in a plaza; reach and hold it | Defend, then counter. Unlocks Okon. |
| m08 | The Flooded Underpass | a sunken road through canals, bridges, raised blocks | Flyers matter. |
| m09 | Signal Tower | a high block in the centre with a tower; take the heights | Height and siege. |
| m10 | Sable's Citadel | her fortified district: walls, two factories, gun nests | Act two's finale; Sable has Iron Veil at rank 2. |

m10 may set the enemy's rank per mission with an optional mission field
`"enemy_rank": 2` (overrides the act's).

### Act two as built (0.6 notes)
Pars (rounds / lost): m06 22 / 6, m07 12 / 4, m08 20 / 10, m09 22 / 10, m10 22 / 10.
The maps are written by `data/maps/src/make_act_two.py` (sharing `make_missions.py`'s
`main()`); test_campaign plays m06-m07 with Vell and m08-m10 with Vell, Mira and Okon at
rank 1, against the mission's enemy rank. What balancing taught:
- **Equal economies stall.** Matching factories and yards ran to 40 rounds with no
  winner. What works (as act one does quietly): Sable starts with 0 scrap, has fewer yards
  in reach, and in m08 and m09 one factory to the player's two.
- **The bot parks on its own factories at chokepoints**, so the player's factories sit
  off the main routes.
- **Okon is the weakest leader**: the AI keeps commanders back, so Barrage (3 tiles)
  rarely fires, and Barrage damage also fills Sable's meter. Mira is the strongest (m09 in
  10 rounds).
- **Iron Veil fires most enemy turns** in a long fight (both sides charge from every
  exchange). A candidate for tuning once the owner has played act two.
- m07's hold is short: the bot usually breaks out and kills Sable by round 8-9.

## Act three: The Frozen Scrapyard (0.7)
Sable's dispatches were addressed north, to the Boneyard: a frozen plain of dead war
machines where **Marrow**, an ancient siege engine that rebuilds itself from the fallen,
sends parts and orders to every warlord on the frontier. **Brann**, a shield-wall captain
who has held the last pass against Marrow for years, joins after mission 12.

- **Theme `"frost"`:** snow and blue-grey ice over frozen earth (ground), packed-snow
  tracks with tyre ruts for roads, black open water with ice floes and a white rim at
  its edges, icy scrap for rubble, rock faces with ice on the cliffs. Ruins draw as
  `ruins_frost` (snow-heaped wrecks of dead war machines: a toppled walker, a tank hulk,
  a giant hand, a gun barrel; four designs) and yards as `yard_frost` (a scrapyard under
  snow: a crane over a stack, and a pile of crushed hulks; two designs). Buildings stay
  shared. Light snowfall drifts over the board (none with calm effects), costing no more
  than a millisecond a frame. Rules don't change.
- **Marrow** (`rules.json` commanders): `"marrow"`, enemy, ability `patchwork`, ability
  name **Cold Forge**, charge 24, about "Every one of Marrow's machines mends 3 hp now (one
  more per rank above 1)."; her own model, bigger than the other commanders but on the
  same tile: a hunched, gaunt siege engine built of mismatched salvaged plates, a furnace
  glow through the ribs, a frost-rimed hood and one long claw arm; in both colours.
- **Act entry:** `{"id": "act3", "title": "The Frozen Scrapyard", "about": ...,
  "enemy_rank": 1, "missions": [m11..m15]}`. m11 and m12 are Vell's; m12 `unlocks:
  ["brann"]`; m13-m15 let the player choose (null). m15 sets `"enemy_rank": 2`.
- **Buildable:** everything.
- **Epilogue:** the campaign's last mission may carry `"epilogue"`: two to four short
  sentences, shown on its end card under the grade, with "Campaign complete" as the
  card's title the first time it is won.

| # | Title | Map idea | Notes |
|---|---|---|---|
| m11 | The White Road | a frozen plain, a long road north, a river with thin crossings | Marrow's scouts and flyers; learn the snow. |
| m12 | Brann's Gate | a mountain pass and its walled gate, high ground on both sides | Relieve Brann's garrison, then break the siege. Unlocks Brann. |
| m13 | The Boneyard | fields of wrecked machines in narrow lanes | Close fighting; lancers and brawlers. |
| m14 | The Cold Furnace | a foundry on a raised plateau above an icy lake | Take the heights; siege and artillery. |
| m15 | Marrow's Heart | Marrow's den: walls of wrecks, two factories, gun nests | The campaign's finale; Marrow has Cold Forge at rank 2. |

Every mission winnable by the walkthrough bot within 40 rounds, with the leaders it
could have (as act two).

### Act three as built (0.7 notes)
Pars (rounds / lost): m11 18 / 8, m12 16 / 6, m13 20 / 6, m14 22 / 8, m15 16 / 6. The maps
are written by `data/maps/src/make_act_three.py` (sharing `make_missions.py`'s `main()`);
test_campaign plays m11-m12 with Vell and m13-m15 with Vell, Mira, Okon and Brann at rank
1, against the mission's enemy rank, and checks each act's theme, enemy, leaders and enemy
rank, and that only the last mission has an epilogue. What balancing taught:
- **Cold Forge is the strongest enemy ability.** Played by the AI it fires almost every
  turn in a long fight, and the bot trades badly against a side that mends: on act two's
  maps Marrow beats the bot where Sable loses. Charge barely matters (24, 30 and 36
  played the same); the mend does. So Marrow starts with 0 scrap and few yards, has no
  factory in m11 and m13, and the player starts rich (m14 150 scrap with a gun and a
  siege walker, m15 300 with two siege walkers). The mend amount or the AI's patching
  threshold is the lever if it needs tuning.
- Results are all or nothing: the bot either snowballs (m15 usually ends by round 9) or
  stalls, so tune at all three settings (m14 with Vell stalls at bot 0.35 / enemy 0.70).
- Rivers and walled corners stall; m11 has two bridges and a ford. In m12 frozen streams
  cut the mountains at the gate, or Marrow walks around it.
- The player's headquarters sits off the enemy's approach road (m15's is in the corner).
