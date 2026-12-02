# 05 — Performance

Low-end first ([00](00-principles.md)). Measure on the reference machine, not by
feel, and before content piles up, not after.

## The reference machine

The owner's dev laptop: Intel i7-1185G7, **Intel Iris Xe** integrated graphics,
16 GB RAM, Windows 11. If it runs well there, it runs well on most PCs.

## Budgets

| What | Budget |
|---|---|
| Frame rate | 60 fps at 1920×1080 fullscreen: 95% of frames under 16.7 ms in the busiest scene |
| Cold start (exe to first interactive screen) | under 5 s |
| Area or level load | under 2 s |
| Memory | under 1.5 GB RAM, under 1 GB video memory |
| Install size (the exe) | under 1 GB; aim for under 500 MB |

A game that misses a budget doesn't release until it's fixed, or until the owner
accepts a new budget for that game in its design doc.

## Measuring

- **`--bench`**: once a game has real content, it gets a demo argument that runs its
  busiest scene for a fixed time and prints the average and 95th-percentile frame
  time, from `Performance.get_monitor(Performance.TIME_PROCESS)` and a per-frame
  `Time.get_ticks_usec()` delta. Run it from the exported exe in fullscreen, on the
  laptop, plugged in:

  ```sh
  /mnt/z/game-studio/builds/<id>/<Exe>.exe -- --bench=30
  ```

  Put the numbers in the release notes ([10](10-release.md)).
  Boomtown's version is the model: `--demo-bench=SECONDS` after a `--demo-level` (with
  `--demo-screen=live` to keep the bot playing) prints average and 95th-percentile frame
  time, dropped frames (over 20 ms with vsync), and the board's draw time.
- **Memory** of an exported (release) exe: Godot's own monitor reads 0 there, so ask
  Windows while it runs, e.g. `$p = Start-Process <exe> -PassThru; Start-Sleep 12;
  $p.Refresh(); $p.WorkingSet64 / 1MB` (Boomtown 0.8: 353 MB busy, peak 431 MB).
- **Quick look**: `--print-fps` on any run prints the frame rate every second.
- **Inside Godot**: the editor's Debugger → Monitors (draw calls, objects, video
  memory), and the profiler for script time.

## Habits that keep it fast

- Compatibility renderer only (the check enforces it). No Forward+ features.
  The one way round it is the owner's yes, before the work, recorded in the game's
  `game.json` as `"exceptions": {"renderer": "<why, who approved, when>"}`, with the
  measured frame rate on the laptop in the design doc. The check then lets that game
  use Forward+. The budgets above still apply, unless its design doc records a
  different one the owner accepted. Today only Hard Shoulder
  has one (owner, 2026-12-01: its look depends on Forward+ shadows and ambient
  occlusion, and it holds about 55 fps in a full swarm). 3D habits: [13](13-3d-games.md).
- Few dynamic lights; bake or fake shadows (a drop-shadow sprite costs nothing).
- Textures at display size, lossy imports ([04](04-art-and-audio.md)), atlases for
  many small sprites.
- Watch draw calls: hundreds are fine, thousands aren't. Batch with `MultiMesh` or
  `CanvasGroup` when the same thing repeats.
- No allocation churn in `_process`: reuse arrays and dictionaries, and don't build
  strings every frame.
- Turn off `_process` and physics on nodes that aren't doing anything.
- Load big things before they're needed (`ResourceLoader.load_threaded_request`)
  behind a fade, not on the frame the player walks through the door.
- VSync on, by default (`window/vsync/vsync_mode=1` in the template).
