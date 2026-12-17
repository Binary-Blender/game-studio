# RPG Night — Architecture

Self-contained Godot 4.7.2-stable project using the **GL Compatibility** renderer (`2D`), zero `class_name` declarations, static typing, and zero network or external-process calls.

## Module Layout

| File | Responsibility |
| :--- | :--- |
| `scripts/catalog.gd` | Data-driven catalog of the 3 rulebooks/modules, classes, enemies, bosses, AI party companions, and GM/NPC lookup table (`NPCS`). |
| `scripts/engine.gd` | Shared pure-ish turn-based roguelike engine (`MAP_W=21`, `MAP_H=15`): procedural room-and-corridor generation, FOV, modular `d20`/`2d6`/`d100` resolution, pluggable system clocks (`torch`/`alert`/`sanity`), AI allies/enemies, traps, loot, leveling, and banter events. |
| `scripts/lobby.gd` | Full-screen GM/rulebook & class picker showing GM portraits (`assets/portraits/`), print status pills, campaign clear ledger, and mouse-first `Fullscreen` / `Quit Game` buttons. |
| `scripts/table_screen.gd` | Full-screen tactical battle table with GM Screen, hero sheet, party roster, interactive `Control._draw` battle mat (`TILE_SZ=32`), skill/potion/search bar, live dice tray, and Table Talk & Combat Log. |
| `scripts/main.gd` | Root coordinator switching between Lobby and TableScreen, handling `toggle_fullscreen` / `back`, and supporting `--demo=lobby|bramble|chrome|saltmarsh` for GPU frame capture. |
| `autoload/progress.gd` | Persists per-module `clears`, `runs`, and `best_gold` to `user://progress.cfg`. |
| `autoload/sfx.gd` | Procedural 16-bit PCM tabletop SFX (`click`, `confirm`, `cancel`, `trophy`), muted in headless mode. |
