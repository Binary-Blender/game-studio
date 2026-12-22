# Scrapwing: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## The shape
The rules and the picture are separate. `scripts/sim/world.gd` is one stage as plain
rules (no nodes, no drawing, no sound), stepped at a fixed 60 per second and seeded, so
the same inputs always play out the same way. Anything the screen should show or play
once goes on `world.events`; `scripts/game.gd` takes them each step, passing effects to
`scripts/field.gd`, sounds and music to `Audio`, and opening the cards. The bot
(`scripts/sim/bot.gd`) flies the same world through the same `step(aim)` a player's
mouse does, which is how the tests play whole stages.

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Window mode, master/music/effects volume, mouse speed, text size, calm effects; `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | The optional keyboard shortcuts (Esc, F11); each duplicates an on-screen button. |
| `Records` (`autoload/records.gd`) | The high-score table (top 10), the furthest stage reached, the last difficulty; `user://records.json`, written via a temp file with a `.bak` kept. |
| `Audio` (`autoload/audio.gd`) | Sounds by id from `audio/manifest.json` on the Effects bus (a pool of 16 voices, a minimum gap per sound) and the music on the Music bus. Made from Rustline's. |
| `main.tscn` (`scripts/main.gd`) | Switches between the title and a stage; Esc and F11; demo arguments; `--bench`. |
| `scripts/ui/title.gd` | The title over Stage 1 flying itself (a `game.gd` in attract mode, the bot at the controls, silent); difficulty, Fly, High scores, Settings, Fullscreen, Quit. |
| `scripts/game.gd` | A stage on screen: the playfield centred and scaled to the window height, the side panels, the pointer captured while flying (relative movement moves the aim point; the ship chases it), pause (right click, Esc, the Pause button, losing focus), the continue and results cards. |
| `scripts/field.gd` | Draws a world in layers: ground slices, cloud shadows (`art/shaders/clouds.gdshader`), ground units, shadows, aircraft and shots, additive effects, enemy bullets on top. Bullet and glow textures are made in code. |
| `scripts/art.gd` | Loads the sprites in `art/sprites/manifest.json` (rendered at 1.5x) and the ground slices. |

## Data
- `data/tuning.json`: every number: the ship's speed and follow, lives, bombs, the
  weapons' tables by level, difficulty, fairness limits, medal values, extra lives.
- `data/enemies.json`: each enemy's hp, size, score, movement (`straight`, `swoop`,
  `sine`, `hover`, `ground`, `boss`) and its volleys (`aimed`, `fan_down`, `ring`,
  `burst`; `phase` for bosses), its drop, and a boss's breakable `parts`.
- `data/stages/<id>.json`: made by `data/src/<id>.py` (edit that and rerun): the
  scroll speed, when the boss comes, checkpoints, the ground zones and road (the
  Blender ground script reads these too), and the wave timeline (`t`, `enemy`, `x`,
  `count`, `gap`, `dx`, and overrides of the enemy's params or drop).

## Art
`art_src/kit.py` (camera straight down, sun from the upper left, Cycles), with
`art_src/sprites.py` for every sprite and `art_src/ground.py` for a stage's ground,
built as one long scene and rendered as 540-unit square slices so they join. 1 Blender
unit = 10 playfield units = 15 pixels. Run Blender from a local copy: started from the
network drive it hung on 2026-12-22 (see stack/12).

## Saves
`records.json`: `{version: 1, scores: [{score, difficulty, stage, cleared, date}],
reached, difficulty}`. Unknown or out-of-range values are clamped on load; a broken
file falls back to `.bak`, then to an empty table.

## Demo arguments
| Argument | What it shows |
|---|---|
| `--demo-play=SECONDS` | Stage 1 after the bot has flown that long (unhittable). |
| `--demo-screen=game\|pause\|over\|results\|live\|scores\|settings\|cover` | That screen; `live` keeps the bot flying. |
| `--demo-weapon=…`, `--demo-level=N`, `--demo-sub=…`, `--demo-difficulty=…` | The ship's loadout and the difficulty. |
| `--demo-text=large` | Large text, this run only. |
| `--demo-bench=SECONDS` | Measures frame times, prints them, quits. |

## Tests
| File | What it proves |
|---|---|
| `tests/test_world.gd` | The rules: steering, weapons and pick-ups, sub-weapons, bombs, medals, extra lives, hits, game over and continue, difficulty, fairness, the stage data. |
| `tests/test_stage.gd` | The walkthrough: an unhittable bot clears Stage 1 and beats the boss; mortal bots on each difficulty report how far they get (NOTE lines). |
| `tests/test_screens.gd` | Title, Fly, the ship following the aim, bomb and pause clicks, the pause card and Settings, game over and continue, results, high scores. |
| `tests/test_records.gd` | The high-score table: order, size, restart, broken files, clamping. |
| `tests/test_audio.gd` | Every sound and track loads, the volumes drive the buses, the Settings sliders. |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every keyboard shortcut also has an on-screen button, and no key does two things. |
