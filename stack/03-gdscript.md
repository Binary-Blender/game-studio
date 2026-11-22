# 03 — GDScript, structure and game data

## Types

- **Static types wherever the type is known.** `var speed: float = 3.0`,
  `func heal(amount: int) -> void`, typed loop variables (`for id: String in ...`).
- `:=` only when the right side already has a type. On anything untyped (a
  Dictionary lookup, `get_node()`, a Variant), write the type out:
  `var cards: Array = menu.find_children("*", "Button")`. Inference on a Variant is
  a **parse error**, and one once hung the whole check for hours ([12](12-lessons.md)).
- **`preload` constants, not `class_name`**, for scripts that use each other:
  `const Rules := preload("res://scripts/battle/rules.gd")`. A fresh checkout has no
  class cache, and the tests and Arcade run before one exists.

## Naming

| What | Convention | Example |
|---|---|---|
| Files, folders | `snake_case` | `field_enemy.gd`, `scenes/battle/` |
| Functions, variables, signals | `snake_case` | `func start_battle()`, `signal party_changed` |
| Constants | `UPPER_SNAKE` | `const SAVE_SLOTS := 3` |
| Nodes in scenes | `PascalCase` | `Hero`, `DialogueBox` |
| Autoloads | `PascalCase` | `Settings`, `Controls`, `Game`, `DB` |
| Data ids (areas, items, flags) | `snake_case` | `scrap_yard`, `oil_can`, `met_foreman` |
| Input actions | `snake_case` verbs | `move_left`, `confirm`, `open_map` |
| Private helpers | leading `_` | `func _layout()` |

## Comments

Default: none; good names say *what*. A `##` doc comment at the top of each script
says what it's for, and a comment goes wherever the *why* isn't obvious: a Godot
quirk, a design rule, the bug a guard prevents. No `TODO`s: put the work in the
design doc or do it.

## Structure

- **Autoloads hold what outlives a scene**: settings, controls, game state, the data
  database, audio. Keep them few. Every template game starts with `Settings` and
  `Controls`.
- **Input goes through actions only.** `Controls.DEFAULTS` defines every action with
  keyboard and gamepad bindings; gameplay code never checks a key or button
  directly. A test proves every action has both and none clash.
- **Rules live in one place** (for example `scripts/battle/rules.gd`, static
  functions), so screens, the AI opponent and the tests use the same maths.
- **Scenes are built from data.** An area is a JSON file; the area scene reads it.
  New content should rarely need new code.
- **Signals up, calls down.** A child tells its parent what happened with a signal;
  a parent tells a child what to do with a method call. Autoloads don't reach into
  scenes.
- Files short enough to read top to bottom (about 400 lines is the warning sign).
  Split when a file does two jobs, not before.
- The screen is designed at 1280×720 and scales (`canvas_items` stretch, `expand`
  aspect). Check 1920×1080 and a 16:10 window.

## Game data (`data/`)

- JSON, one kind of thing per file (`enemies.json`, `items.json`), or one file per
  area or chapter (`data/areas/<id>.json`).
- Ids are the contract. Anything that names another thing (an event giving an item,
  an exit leading to an area) uses its id. **A test checks every reference
  resolves**; add the check when you add a new kind of reference.
- Describe each format in the game's `docs/architecture.md`.
- Player-facing text lives in data, not code, so it can be edited (and one day
  translated) without touching scripts.

## Saves

The format rules are in [11](11-player-trust.md): versioned JSON in `user://`,
written safely, with old versions loading. Tests and demos save to their own folder,
never the player's slots.

## Errors

- Validate at the edges (data files, save files, command-line arguments) and trust
  internal calls.
- `push_warning` for content problems a designer can fix ("area X has no exit
  called Y"), and a test that fails on them.
- Never hide a failure to make a test pass.

## Randomness

Every random choice comes from a `RandomNumberGenerator` with a seed the game can
set, so a test or a bug report can replay it exactly. No bare `randi()` in rules.
