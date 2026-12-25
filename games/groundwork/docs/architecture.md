# Groundwork: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Window mode and volume, saved to `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | The optional keyboard shortcuts (Esc, F11); each duplicates an on-screen button. |
| `main.tscn` (`scripts/main.gd`) | The placeholder scene: click to move, Fullscreen and Quit buttons. Replace it. |

## Data
Each `data/*.json` file: what it holds, its fields, and which ids it refers to.

## Saves
Format, version, where it lives, how old versions load.

## Demo arguments
| Argument | What it shows |
|---|---|
| `--demo-at=x,y` | The hero at a position. |

## Tests
| File | What it proves |
|---|---|
| `tests/test_main.gd` | The scene loads, a click moves the hero and it stays on screen, demo arguments work. |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every keyboard shortcut also has an on-screen button, and no key does two things. |
