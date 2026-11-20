# AGENTS.md: Binary Blender game studio

Godot 4.7.2 games for Windows, the Arcade launcher, and their tooling. Read
`README.md` for the layout. The owner is a solo developer with decades of ERP
and .NET experience: explain in plain words, recommend rather than survey, and
mention (don't do) things outside what was asked.

## Commands (PowerShell, from the repo root)

| What | Command |
|---|---|
| Install engine + templates | `tools\setup.cmd -Templates` |
| Check everything (run before every commit) | `tools\check.ps1` |
| Open in editor / play | `tools\godot.ps1 games\<id>` / `... -Run` |
| Export (+ install into Arcade) | `tools\export.ps1 games\<id> [-Install]` |

From WSL, call the console binary with Windows paths:
`/mnt/c/dev/game-studio/tools/.engine/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe --headless --path 'C:\dev\game-studio\games\<id>' ...`
Keep the repo on the Windows drive; Godot on Windows works badly with projects inside WSL.

## Rules

- **Low-end first.** Compatibility renderer only. Test on integrated graphics. A
  feature that needs Forward+ needs the owner's yes.
- **One engine version for everything**, pinned in `tools/godot-version.txt`.
  Upgrading means: bump it, `setup.cmd -Templates`, open each project, `check.ps1`.
- **`preload` constants, not `class_name`**, for scripts that use each other.
  A fresh checkout has no class cache until the editor scans it, and the
  launcher and tests run before that happens.
- **Static typing in GDScript** wherever the type is known; `:=` only when the
  right side has a type (not a Dictionary lookup).
- **Every game has `tests/run_tests.gd`** (a SceneTree script that exits non-zero on
  failure) and a `game.json`. `check.ps1` runs them all.
- **Commit the `.import` and `.uid` files**; never `.godot/`, `tools/.engine/`, `builds/`.
- **See it before calling it done.** Headless tests don't show you the screen. Record
  frames on the real renderer and look at them:
  `... --path <game> --write-movie C:\dev\game-studio\builds\shots\f.png --fixed-fps 30 --quit-after 300 -- --demo`
  (`--demo` makes Return to Sender play itself).
- **Originality.** Genres, mechanics and moods are free to borrow; other games'
  and films' names, characters, art, music and levels are not. The concept doc
  says where Return to Sender's lines are.
- **Secrets** never go in the repo. The GitHub token lives in `K:\git_all_orgs.txt`.

## Return to Sender specifics

- Every visible thing is a cut-paper piece: `scripts/cutout.gd` makes a standing
  quad from an SVG/PNG. Face things the other way with `Cutout.set_mirrored`,
  never a negative scale (that turns the card's back to the light and it goes dark).
- Art is SVG for now (`art/`). Import defaults in `project.godot` render SVGs at 2x
  with mipmaps, lossless. The cut-paper edge (cream margin + drop shade) is part of
  each piece of art.
- The yard is built in `scripts/main.gd` while the layout is in flux; move it into
  scenes once the art settles.

## Commits

Straight to `main`, staging only your files. The house format is a haiku that
names the work, then two to six sentences on what changed and why, then the
`Co-Authored-By:` trailer. Push, then check `git ls-remote origin main` matches
`git rev-parse HEAD`.
