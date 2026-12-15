# Binary Blender game studio

Original games for Windows, the launcher that holds them, and the stack we build
them on. Everything is [Godot](https://godotengine.org) 4 on the Compatibility
renderer, tuned for ordinary laptops (the reference machine has Intel Iris Xe
graphics).

| Folder | What it is |
|---|---|
| `launcher/` | **Arcade**: a shelf of covers, Play, play time. |
| `games/` | One Godot project per game. |
| `templates/godot-game/` | The starter for every new game. |
| `tools/`, `scripts/` | Install the pinned tools, check everything, build, release. |
| `stack/` | How we build: the rules every agent follows ([start here](stack/00-principles.md)). |

**New to making games with AI? [Start here](START-HERE.md).** AI agents: read [AGENTS.md](AGENTS.md) first.

## Getting set up (Windows + WSL)

```sh
# PowerShell, once: Godot + Windows export templates + Blender, all pinned and checksum-checked
tools\setup.cmd -All

# WSL, once: Node 22.23.1 and the Linux Godot the checks use
nvm install && npm ci && node scripts/setup-linux.mjs
```

## Everyday

| What | Command |
|---|---|
| Check everything still works | `npm run check` (WSL) |
| Run Arcade from source | `Arcade.cmd` |
| Open a game in the editor | `Editor.cmd games\<id>` |
| Start a new game | `tools\new-game.ps1 -Id <id> -Title "<Title>"` |
| Build and install a game into Arcade | `tools\export.ps1 games\<id> -Install` |
| Make a versioned release | `npm run release -- games/<id> --install` (WSL) |
| Rebuild and install Arcade | `tools\export.ps1 launcher -Install` |
| Remove a game from Arcade | `tools\uninstall.ps1 -Id <id>` (saves are kept) |

## History

Return to Sender, the studio's first game (a cut-paper robot RPG), moved to
Harry's World in November 2026. Its full history is in this repo up to commit
`1d0bd4a`.
