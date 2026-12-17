# Banners of Brindle — Architecture

Self-contained Godot 4.7.2-stable project using the **GL Compatibility** renderer (`2D`), zero `class_name` declarations, strict static typing, and zero network or external-process calls.

## Module Layout

| File | Responsibility |
| :--- | :--- |
| `scripts/catalog.gd` | 4 Noble Houses (colors/tints), 7 Kettle Creek rival generals, and 4 skill tiers (`SKILL_NOVICE..SKILL_MASTER`). |
| `scripts/engine.gd` | Pure, immutable-style game state & deterministic Voronoi archipelago generator (seed `20261110`, 26 territories, 6 regions, 5 sea routes). Handles 2–4 player setup, Muster/Attack/March rules, elimination skipping, and 12-season victory resolution. |
| `scripts/ai.gd` | 4-tier multiplayer AI (`choose`, `simulate`) supporting 2–4 seats with region-completion evaluation, bonus-breaking, leader dogpiling, defense, and front-line marching. |
| `scripts/lobby.gd` | Table-size selector (`2 / 3 / 4 Players`), rival seat pickers, ledger stats, rules brief, and mouse-first `Fullscreen` / `Quit Game` buttons. |
| `scripts/battle_screen.gd` | Full-screen interactive Voronoi map canvas (`Control._draw` + `Geometry2D.is_point_in_polygon`), coastal shadows, last-battle arrow, House standings rail, dice readout, Campaign Chronicle, AI turn coroutine, and victory overlay. |
| `scripts/main.gd` | Root coordinator switching between Lobby and BattleScreen, handling `toggle_fullscreen` / `back`, and supporting `--demo=battle` for automated GPU frame capture. |
| `autoload/progress.gd` | Persists wins, losses, and wins-by-player-count to `user://progress.cfg`. |
| `autoload/sfx.gd` | Procedural 16-bit PCM tabletop SFX (`click`, `muster`, `clash`, `capture`, `cancel`, `trophy`), muted in headless mode. |
