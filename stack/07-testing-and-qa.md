# 07 — Testing and QA

Done means checked the way a player meets it. Report what was checked, what wasn't,
and anything that failed, with the output.

## The ladder

1. **`npm run check`**: the one gate (`scripts/check.mjs`), about a minute per project
   plus each game's own tests.
   - **Repo rules** (seconds; `npm run check:rules` runs only these): exact pins, doc
     links, no secrets, offline by default, and every project's shape (the manifest,
     versions agreeing, docs, changelog).
   - **Every Godot project** (`launcher`, `games/*`, `templates/*`): import, then
     `tests/run_tests.tscn`. Any `SCRIPT ERROR` or parse error fails the run.
2. **See it**: record real frames on the real renderer and look at them (below).
   Headless tests can't see the screen.
3. **Play it from Arcade**: export and install (`tools\export.ps1 games\<id> -Install`),
   start it from Arcade, and play the change and what's around it. The exported game
   differs from source (files left out of the export, release-only code paths), and
   the exe is what players get.
4. **The owner plays it**, at each milestone and for anything they asked for. Their
   notes become fixes, and the important fixes become tests.

The same `npm run check` runs in GitHub Actions on every push to `main`
(`.github/workflows/check.yml`). A red CI run is fixed before anything else lands.

## Game tests

- `tests/run_tests.tscn` runs every `tests/test_*.gd` inside the real game, with its
  autoloads. A test file `extends RefCounted`, has `func run(t) -> void` (it may
  await), and calls `t.check(ok, "what should be true")`. The runner has a
  15-minute watchdog, and a file that won't load fails instead of hanging.
- **Test rules, not pixels**: damage maths, a door that needs a key, a shop that
  won't sell quest items, every data id resolving, saves loading across versions.
- **The walkthrough.** Every game grows a `tests/test_walkthrough.gd` that plays the
  whole game as a player would (moving, talking, fighting, saving, loading) and
  checks progress along the way. When the content changes, the walkthrough changes
  in the same commit. It's the test that catches "the quest can't be finished
  anymore".
- **Every bug gets a test** that fails before the fix and passes after.
- **Isolation**: tests and demo runs never touch the player's saves or settings.
  They save to their own folder (`user://test_saves/`, a test settings path), and
  clean up after themselves.
- Never weaken or skip a test to get green. If a test is wrong, fix it in its own
  commit and say why.

## Seeing it: recorded frames

Godot records its own screen to PNGs, with the real Compatibility renderer:

```sh
G=/mnt/c/dev/game-studio/tools/.engine/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe
flock /tmp/binary-blender-gpu.lock $G --path 'C:\dev\game-studio\games\<id>' \
  --write-movie 'C:\dev\game-studio\builds\shots\<name>\f.png' --fixed-fps 30 --quit-after 120 \
  [res://scenes/...tscn] -- <demo args>
```

Every game has demo arguments that jump straight to a state (the template's
`--demo-at=x,y`; a real game adds `--demo-area <id>`, `--battle-demo <encounter>`,
`--ui-demo pause`...). Look at the frames, not just their count: is anything cut off,
overlapping, unreadable, too dark, in the wrong order? Check 1280×720 and 1920×1080.

## Review

A change that touches rules, saves, rewards or the launcher gets a **second read**
before it's called done: another agent reviews the diff for bugs, without being told
what to conclude. Ask the questions that found real bugs before: *can a player repeat
this to farm it? can this block the story forever? what happens on an old save?*

## Waiting on long jobs

Wait on a file or an exit code. Never write `until ! pgrep -f "something"`: pgrep
matches the loop's own command line, so it never ends ([12](12-lessons.md)). If you
need pgrep, use `pgrep -f "[s]omething"`.

## When something fails

Say so plainly, with the error. Don't describe a fix as working until it has passed
the ladder.
