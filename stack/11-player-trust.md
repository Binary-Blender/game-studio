# 11 — Player trust: privacy, saves and accessibility

The player's PC is theirs ([00](00-principles.md)). These are the promises every
Binary Blender game keeps.

## Offline by default

- Games make **no network connections**: no accounts, telemetry, analytics, crash
  upload, update checks, ads or AI calls. Games also never run other programs.
- `npm run check` enforces both. It fails any game script that uses Godot's
  networking classes or `OS.execute`/`shell_open`/`create_process`...
- An exception needs the owner's yes, **before** the work starts, recorded in the
  game's `game.json`:

  ```json
  "permissions": { "network": "Optional online leaderboard; approved by the owner 2027-03-02" }
  ```

  The game must still work fully offline, the feature is off until the player turns
  it on, and the design doc explains exactly what's sent.
- **Arcade is the exception**, approved by the owner on 2026-12-24: it fetches the
  catalog, covers and downloads from this repo on GitHub, and sends nothing about the
  player ([02](02-launcher-contract.md), "The store"). Games stay offline.
- Logs stay on the player's PC (`%APPDATA%\BinaryBlender\<Exe>\logs`) and hold no
  personal information.

## Saves never get lost

- Plain JSON in `user://saves/`, with `"version": N`. Loading fills in a default for
  every missing field, and **a test loads a save from each earlier version**.
- **Write safely**: write `slot_1.json.tmp`, then rename it over `slot_1.json`, so a
  crash or a killed process never leaves half a save. Keep the previous save as
  `slot_1.json.bak`, and load it if the main one won't parse.
- Save as you go (at checkpoints, on area change, after a fight), not only at quit:
  Arcade's Stop button kills the process.
- Uninstalling keeps saves ([02](02-launcher-contract.md)).
- Tests and demos never write to the player's slots ([07](07-testing-and-qa.md)).

## Accessibility baseline

Every game, from its vertical slice on:

- **Mouse, fully** ([03](03-gdscript.md), "Input: mouse first"). Every keyboard
  shortcut duplicates a button, and the template's `test_controls.gd` proves it.
- **Forgiving clicks**: big targets, hover previews, no double-clicks, and an undo or
  a cancel for anything that costs the player something.
- **Pause anywhere** with an on-screen button (Esc as its shortcut); pausing stops
  the clock.
- **Readable text**: at least 18 px at 1280×720, a text-size option, high contrast
  on dialogue.
- **Never colour alone**: shape, icon or text as well.
- **Settings**: master, music and effects volume; fullscreen; screen shake off;
  flashes reduced.
- **No strobing**: nothing flashes more than three times a second.
- **Subtitles** for any spoken line (we have no voice yet; text-first).

## Content

- Our own IP only ([00](00-principles.md)); every outside asset licensed and listed in
  `docs/credits.md`.
- No real people's names, likenesses or personal details.
- Gritty is fine; gratuitous isn't. The design doc states the intended rating (for
  example "teen: robot violence, no blood") and the content stays inside it.
