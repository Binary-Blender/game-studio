# 02 — Arcade and the launcher contract

Every Binary Blender game is a Windows program that Arcade (`launcher/`) finds,
shows and starts. This page is the contract between them. Change it only together
with `launcher/library.gd`, its tests and every game, in one commit, and keep games
that are already installed working.

## Where things live on a PC

| What | Where |
|---|---|
| Arcade itself | `%LOCALAPPDATA%\BinaryBlender\Arcade\Arcade.exe` (+ `arcade.cfg`: where the repo is) |
| Installed games | `%LOCALAPPDATA%\BinaryBlender\Library\<id>\` : `<Exe>.exe`, `game.json`, the cover, `build-info.json` |
| A game's saves, settings and logs | `%APPDATA%\BinaryBlender\<Exe>\` (Godot's `user://`) |
| Arcade's settings and play times | `%APPDATA%\BinaryBlender\Arcade\` (`settings.cfg`, `stats.cfg`) |
| Arcade's downloads, covers and last catalog | `%APPDATA%\BinaryBlender\Arcade\store\` |

Installing replaces the Library folder; uninstalling (`tools\uninstall.ps1 -Id <id>`)
deletes it. Neither touches `%APPDATA%`: **saves outlive installs**.

## `game.json`

Beside the exe (installed) and at the root of `games/<id>/` (source). The check
enforces every rule here.

| Field | Rule |
|---|---|
| `id` | Lowercase words joined by dashes; equals the folder name. **Never changes** after the first release: installs, tags and stats key off it. |
| `title` | Shown on the card. |
| `tagline` | One line under the title. |
| `description` | A short paragraph for the details panel. |
| `developer` | `"Binary Blender"`. |
| `version` | `MAJOR.MINOR.PATCH`; equal to `config/version` in `project.godot` and `file_version`/`product_version` in the export preset ([10](10-release.md)). |
| `cover` | A file beside `game.json`: PNG or SVG, portrait 2:3 (600×900 is plenty). |
| `exe` | `PascalCase.exe`, matching the save folder (`config/custom_user_dir_name="BinaryBlender/<Exe>"`). |
| `accent` | `#rrggbb`: the colour of the card's placeholder and highlights. |
| `graphics` | Optional: `"3d"` for a game in real 3D, which uses the Forward+ renderer ([13](13-3d-games.md)). Absent means 2D and Compatibility. |
| `permissions` | Optional, normally absent. `{"network": "..."}` or `{"processes": "..."}`, each with why, who approved and when ([11](11-player-trust.md)). |

Arcade ignores a manifest it can't parse, and an id it doesn't like, rather than
crashing, so one broken game never hides the others.

## The exe

- One file: `binary_format/embed_pck=true`, x86_64, Compatibility renderer (Forward+
  for a `"graphics": "3d"` game, [05](05-performance.md)).
- `tests/*` is excluded from the export; `*.json` is included (Godot doesn't treat
  data JSON as a resource and would leave it out).
- It starts with no arguments. Arcade passes none today. Demo arguments
  ([07](07-testing-and-qa.md)) come after `--` and are ignored when unknown.
- It quits cleanly when the player chooses Quit, so Arcade sees the process end and
  records play time. Arcade's Stop button kills the process, so saves are written
  as they happen, never only at quit ([11](11-player-trust.md)).

## Playing from source

Run from the repo (`Arcade.cmd`), or installed with `arcade.cfg` pointing at the repo,
Arcade also lists `games/*/game.json` and starts them with the pinned Godot
(`--path games/<id>`). It imports a fresh checkout first. An installed copy and a
source copy of the same id share one card, with "Play" and "Play from source".

## Arcade's own rules

- Arcade may start and stop programs (that's its job).
- Arcade is the one thing we ship that goes online, and only for the store below. It
  sends plain requests to GitHub with nothing about the player in them. Everything
  already installed works with no internet.
- It reads only `game.json`, the cover and the process exit. Games never write
  anything for Arcade, and Arcade never reads a game's saves.
- Its tests (`launcher/tests/`) use their own settings and library folders, never
  the PC's real ones.
- Version: `config/version` in `launcher/project.godot`. Install with
  `tools\export.ps1 launcher -Install`.

## The store

The owner asked for this on 2026-12-24: Arcade installs games and keeps them, and
itself, up to date from this repo.

- **`catalog.json`**, at the root of `main`, is the list of what's on offer. Every
  Arcade out there reads it, at start and once an hour. `scripts/publish.mjs` writes
  it ([10](10-release.md)); nobody edits it by hand. A change that an older Arcade
  can't read needs a new `format` number, and a plan for the Arcades already installed.
- **Downloads** are the repo's GitHub releases, one per tag. Arcade refuses any address
  outside this repo, and any file whose size or SHA-256 isn't the catalog's.
- **Installing** unpacks beside the old copy and swaps the folders at the end, so a
  crash, a full disk or a bad download never costs a game that worked. It never
  replaces a newer version with an older one, and never touches saves.
- **Updates** install by themselves unless the player turns that off. A game that's
  being played updates after it closes.
- **Arcade's own update** is its installer, run silently, after the player presses
  "Restart to update Arcade".
- **Trying it safely**: `Arcade.exe -- --profile=<folder>` keeps everything in that
  folder, and `--store=http://127.0.0.1:<port>/catalog.json` reads a catalog from
  this PC.
