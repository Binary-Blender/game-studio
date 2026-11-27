# Rustline: skirmish (0.5 contract)

A one-off battle against the AI on a map made from a seed, for a score. Each part is
built against this page; change it first if a part needs something different.

## Map generator (`scripts/rules/mapgen.gd`)
`static func generate(seed: int, size: String, style: String) -> Dictionary` returns a
map in the same shape as `data/maps/*.json` (tiles, heights, buildings, units,
commanders, `id` "skirmish", `name`, plus `seed`, `size`, `style`), deterministic for a
seed on every machine (its own RNG from the seed; no `randi()`).

- **Sizes:** `small` 12 × 12, `medium` 16 × 16, `large` 20 × 20.
- **Styles:**
  - `river`: a river across the middle with two or three bridges and maybe a rubble ford.
  - `ridges`: two or three ridge lines with passes and ramps, a crag or two.
  - `ruins`: a ruined town in the middle: blocks of ruins, roads, rubble.
  - `mixed`: some of each.
- **Fair:** 180-degree symmetric (cell (x, y) mirrors (w-1-x, h-1-y), owners swapped), so
  neither side has a better position; the player is side 0, bottom-left.
- **Buildings:** each side an HQ and a factory near its corner; neutral yards spread
  over the map (about 6 small, 8 medium, 10 large); a neutral factory pair in the middle
  on medium and large.
- **Starting units:** each side its commander plus three to five units (scavengers, a
  scout, a brawler), mirrored.
- **Valid:** every move class (foot, wheels, treads) can walk from its HQ to the enemy's
  HQ and to every building; no unit or building on water or an impassable tile; cliffs
  only where meant; heights 0-3. The generator retries with a derived seed until valid.
- **Fast:** under 50 ms on this machine for large.
- Commanders: `[player choice, enemy]`; the enemy is Grist unless set.

## Skirmish setup screen (`scripts/ui/skirmish.gd`)
From the title's **Skirmish**: size, style, the player's commander (any unlocked in the
campaign; Vell always), enemy difficulty (**Calm**, **Standard**, **Hard**: AI caution
0.8 / 0.6 / 0.45 and the enemy commander's rank 1 / 1 / 2), the seed (shown, a
**New map** button to roll another, and typing one is optional), a live preview of the
map (the board drawn small, non-interactive), the size's top five scores, **Start**,
**Back**. **Outpost** stays available as a classic map choice (its own top five).

## Score
On a win only: `1000 + 60 × (par rounds − rounds) + 25 × (enemy destroyed) − 40 × (units
lost) + 15 × (buildings held at the end)`, times a difficulty factor (Calm 0.6, Standard
1.0, Hard 1.5), at least 100, rounded. Par rounds: small 12, medium 16, large 20, Outpost
14. A loss scores 0 and isn't recorded.

## Scores (`Saves`)
`user://saves/skirmish.json`, written safely like the other saves:
`{"version": 1, "top": {"<size or outpost>": [{"score", "rounds", "lost", "difficulty",
"style", "seed", "commander", "date"}, ...]}}`: five per key, best first. Recording returns
the rank (1-5) or 0 if it didn't place.

## Battle and saves
`Battle.setup(map, rules, options)` with `options.skirmish = {"seed", "size", "style",
"difficulty"}` kept in `to_dict()` so a skirmish in progress continues on the same map:
the save stores the generated map's seed/size/style and regenerates it on load (maps are
deterministic), not the whole map. The AI's caution comes from the difficulty.

## End card
A skirmish win shows the score, its parts, and its place in the top five (the table, the
new entry highlighted), then **Play again** (same settings, new seed), **Same map**,
**Title**. A loss: **Try again** (same map), **New map**, **Title**.

## Tests
- `tests/test_mapgen.gd`: determinism (same seed → same map; different seeds differ),
  symmetry, validity over 200 seeds per size and style, the time limit, and the
  walkthrough bot winning at Standard on a dozen seeds of each size.
- Skirmish screen, scores and the end card in `tests/test_skirmish_screens.gd`.

## As built (0.5 notes)
- Difficulty ids are `calm`, `standard`, `hard`; Outpost is stored as size `outpost`,
  style "", seed 0, under its own top-five key.
- Outpost's cards have no Same map / New map (there's one map). Same map and Try again
  restart without the briefing; Play again and New map show it.
- New map rolls seeds 1-99999; any whole number from 1 can be typed. A tie goes below the
  existing entry. A save from before 0.5 continues as Outpost at Standard.
- The generator (`scripts/rules/mapgen.gd`, preloaded; no `class_name`): bases, a
  landmark by style (river: flank bridge pair plus sometimes a 2-wide centre bridge, a
  ford; ridges: two long or three staggered lines with passes and ramps; ruins: a town;
  mixed: a small town, flank streams, a ridge or hill), scenery (low hills, ruin and
  rubble clumps), buildings (yards 6/8/10, rarely fewer on small), roads, armies (3/4/5
  extra units by size), then half the maps flipped across the anti-diagonal. Large HQs
  sit one cell further in. Names like "Rustwater Crossing".
- **Changing the generator moves the map under every saved skirmish** (saves keep only
  the seed). tests/test_mapgen.gd pins one map's hash so a change is deliberate; bump it
  only knowing that. A skirmish save also keeps a fingerprint of its ground; if this
  version would make different ground from the seed, Continue isn't offered for it.

## 0.8: theme and enemy choice
- **Theme:** the skirmish screen offers **Frontier** (`rust`), **City** (`city`) and
  **Frost** (`frost`). The theme only sets the map's `"theme"` key after generation (the
  ground, its digest and the pinned hash don't change); the preview draws in it. Outpost
  stays rust.
- **Enemy:** **Grist**, **Sable** or **Marrow** (their abilities as in the campaign; ranks
  by difficulty as now). Default Grist. Any of the three is always available.
- Both are kept in `options.skirmish` (`"theme"`, `"enemy"`), so Continue, Same map, Play
  again and Try again keep them; a save without them is rust against Grist. Remembered on
  the screen with the other choices. Top-five entries record `"theme"` and `"enemy"`; the
  score formula doesn't change (Marrow's Cold Forge makes her the hardest; that's the
  player's choice).
- The briefing names the enemy commander and their ability.

## As built (0.8 notes)
- The theme row sits under the map preview on the right (it changes the picture above
  it) and hides for Outpost; the enemy commanders (portraits in red) and the difficulty
  are two rows on the left, with the enemy's rank and ability in one line under them and
  the difficulty's score factor at the end of its row. At 1280 × 720 the choices fit
  without scrolling, with up to four commanders on one row (buttons 132 px); with large text the last line (the enemy's ability) scrolls.
- The top-five column that showed the difficulty is now headed **Difficulty**; a row's
  tooltip adds its theme and "vs" enemy.
- The screen keeps the picked theme while Outpost is chosen (Back remembers it); an
  Outpost battle itself plays and saves rust, so after one the screen comes back on
  Frontier, as the style and seed come back from that battle's settings.
- Unknown theme or enemy ids (and missing ones in older saves and score files) read as
  rust and Grist (`DB.skirmish_theme()`, `DB.skirmish_enemy()`).
- Demo: `--demo-theme=rust|city|frost`, `--demo-enemy=grist|sable|marrow`.
