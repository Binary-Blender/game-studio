# Binary Blender game studio

Our games, the launcher that holds them, and the stack we build them on.
Everything is [Godot](https://godotengine.org) 4, on Windows, tuned to run well
on ordinary laptops (the reference machine is an Intel Iris Xe).

| Folder | What it is |
|---|---|
| `launcher/` | **Arcade**, our Steam-style launcher: a shelf of covers, Play, play time |
| `games/return-to-sender/` | **Return to Sender**, our first game: a cut-paper robot RPG ([concept](docs/return-to-sender/concept.md)) |
| `tools/` | Setup, editor, check and export scripts (PowerShell) |
| `docs/` | Design docs |

## Start

```powershell
tools\setup.cmd -Templates      # once: Godot 4.7.2 + Windows export templates into tools\.engine
Arcade.cmd                      # run the launcher from source; it lists every game in games\
Editor.cmd games\return-to-sender   # open a game in the Godot editor
```

The engine lives inside the repo (`tools\.engine\<version>`, gitignored) in
Godot's self-contained mode, so its settings and templates stay there too.
Nothing goes into AppData, and changing the version in
`tools\godot-version.txt` then re-running setup upgrades every project together.

## Everyday

```powershell
tools\check.ps1                                  # import every project headless + run its tests
tools\export.ps1 games\return-to-sender -Install # Windows build -> builds\ and the Arcade library
tools\export.ps1 launcher -Install               # Arcade.exe + Start menu and desktop shortcuts
tools\godot.ps1 games\return-to-sender -Run      # play without the editor
```

## How the Arcade finds games

Each game folder has a `game.json` (id, title, tagline, description, version,
cover, exe, accent colour). Arcade shows one card per id, built from:

- **Installed** builds in `%LOCALAPPDATA%\BinaryBlender\Library\<id>\`, which
  `export.ps1 -Install` puts there: the exe, `game.json` and the cover.
- **Source** projects in `games\<id>\`, when Arcade knows where the repo is
  (it's running from the repo, or `arcade.cfg` beside the installed
  `Arcade.exe` says so). These run on the pinned Godot binary, so you can play
  today's code without exporting.

Play time and last-played are kept per game in
`%APPDATA%\BinaryBlender\Arcade\stats.cfg`.

## Rendering budget

All projects use the **Compatibility** renderer (OpenGL 3.3): it runs on
integrated graphics and older GPUs where Forward+ struggles. Return to Sender's
first scene renders in about 5 ms of GPU time per 720p frame on the Iris Xe.
Keep it that way: 2x MSAA, one shadowed directional light, CPU particles,
2048 shadow map.

## Roadmap

1. ~~Stack: pinned engine, scripts, Arcade, first playable scene~~
2. Return to Sender combat prototype: one fight with timed presses, Charge and Heat
3. Party that follows you; field abilities (Stamp's flat-pack, Howie's smash)
4. Art pipeline: generated art -> transparent PNG -> cut-paper edge -> `art/`
5. Arcade updates: pull new builds from GitHub Releases
6. Vertical slice: Chapter 1, about an hour, ready to show
