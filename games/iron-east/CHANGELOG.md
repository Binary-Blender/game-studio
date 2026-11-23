# Iron East: changelog

What players get in each release, newest first. `npm run release` refuses a version
that has no entry here ([stack/10](../../stack/10-release.md)).

## 0.1.1

From the first playtest: a railroad went bankrupt while the fortune still read $97,000,
with no warning on the way.
- Bankruptcy makes your shares worthless (Fortune $0). Your best fortune is still your
  score, and the bankruptcy card says so.
- The goal panel shows the cash you'll have after this quarter's bills: grey when fine,
  gold when the bank will have to lend, red when it can't. The game warns the moment it
  turns red.
- Dragging a new line warns before you let go if building it would leave too little for
  the bills.

## 0.1.0

The first playable prototype, made to answer one question: is the money pressure fun?
- A toy tabletop map of the Delaware Valley (8 cities) and the Chesapeake (5 more,
  under a dust sheet until you earn them). Rivers need bridges; hills cost more.
- Drag from city to city to lay track: it routes itself the cheapest way, sharing track
  you've already laid, and shows the cost as you drag.
- Two locomotives (the Pioneer arrives in 1836); trains run by themselves, carrying
  passengers, and goods from mill towns to markets. Fares go by distance.
- A quarterly report every 45 seconds; bonds (interest for the time you hold them) and
  shares (cash now, a smaller stake); a share price that follows your profits; your
  fortune is the score.
- Breakdowns to click and fix. Bankruptcy when cash and credit run out, with Try again
  from when your region opened.
- Pause and 1x / 2x / 3x; autosave and Continue; best fortunes; text size and calm
  effects; 13 synthesised sounds. Mouse only (Space and 1-3 are optional shortcuts).

**Bench** (Iris Xe laptop, fullscreen, from source): title 60 fps, 0 dropped in 360
frames, first screen 1.7 s; a busy two-region railroad at 3x, 60 fps, 0 dropped in 900,
board draw 3.2 ms; memory ~40 MB, video memory ~50 MB.

Known: a debug run ended abruptly with `--quit-after` during busy play sometimes logs
"resources still in use" (not seen through the game's own quit).
