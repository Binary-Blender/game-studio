# __TITLE__: architecture

How the game is built: read before changing code. Keep it short and true; update it
in the same commit as the code it describes ([stack/03](../../../stack/03-gdscript.md)).

## Scenes and autoloads
| Name | What it owns |
|---|---|
| `Settings` (`autoload/settings.gd`) | Window mode and volume, saved to `user://settings.cfg`. |
| `Controls` (`autoload/controls.gd`) | Every input action and its default keys and buttons. |
| `main.tscn` (`scripts/main.gd`) | The placeholder scene. Replace it. |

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
| `tests/test_main.gd` | The scene loads, the hero moves and stays on screen, demo arguments work. |
| `tests/test_settings.gd` | Settings save, load, clamp and fall back. |
| `tests/test_controls.gd` | Every action has keyboard and gamepad bindings, and none clash. |
