# Boomtown: changelog

What players get in each release, newest first. `npm run release` refuses a version
that has no entry here ([stack/10](../../stack/10-release.md)).

## 0.4.0

- **Real buildings**: every zone and stage is now a Blender-rendered toy building, two
  designs each, from cottages, corner shops and sawtooth workshops up to apartment
  blocks, glass office towers and silo plants. Each is rendered from all four sides,
  so turning the map shows the other faces. Factories puff smoke from their real
  chimneys.
- **See-through buildings**: a building standing in front of the tile under the mouse
  fades out, so you can always see (and click) what you're pointing at.
- A new cover for Arcade, made from the new town.

## 0.3.0

- **Music**: "Building a City", the owner's theme, plays from the title through every
  level and loops.
- **Sound effects** for everything: a pop for each building that grows (it climbs in
  pitch as the combo builds), a sparkle when the multiplier goes up and a fall when
  it's lost, toks and thuds for lots and roads, a crunch for the bulldozer, a fire
  alarm, the hiss of a fire put out, a collapse when one burns down, a tick through
  the last ten seconds, a fanfare for winning, a falling phrase for time's up, a bell
  per star, a swoosh when the map turns, button clicks, and a dull blip when a click
  can't happen.
- **Settings** (title screen and pause menu): master, music and sound-effects volume,
  and fullscreen.

## 0.2.0

- **Turn the map**: the two round buttons at the right of the toolbar turn the town a
  quarter turn either way (Q and E are shortcuts), so you can see and reach the tiles
  hidden behind tall buildings. Owner's playtest request.
- Unchanged gameplay; walkthrough bot results are the same as 0.1.0.

## 0.1.0

The first playable prototype: is it catchy?

- Three levels: **First Street** (roads, homes and shops), **Factory Town** (jobs and
  smoke) and **Hot Summer** (fires). Each unlocks the next.
- Paint homes, shops and factories with the mouse, join them to the highway with
  roads, and watch them grow through three stages. Right-click bulldozes.
- Every lot shows what it needs, and hovering tells you what a click would do.
- Score, combos up to ×5, a time bonus, one to three stars, and your best score per
  level, saved.
- Placeholder art drawn in code, and no sound yet.
- Walkthrough bot (fast clicker, simple plan): wins each level with 77–83 s left,
  scoring 23,355 / 24,235 / 27,010. Two stars need about 10% more, three about 35% more.
- `--bench` not measured yet (the placeholder art is a few hundred polygons).
