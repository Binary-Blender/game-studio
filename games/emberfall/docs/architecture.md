# Emberfall Miniatures — Architecture

## Structure

- `game.json` — Arcade manifest (`"graphics": "3d"`, `"shelf": "kettle-creek"`, `"cover": "cover.svg"`).
- `autoload/progress.gd` — Local save persistence (`%APPDATA%\BinaryBlender\EmberfallMiniatures\progress.cfg`) for skirmish wins/losses, Store Cups won, and custom warband lists.
- `autoload/sfx.gd` — Procedural 16-bit PCM sound synthesizer for clicks, shots, clashes, and victory fanfare (zero external assets).
- `scripts/catalog.gd` — Pure data catalog: 4 warbands, 28 kits, 5 scenarios, 5 rival generals, 3 tournament rounds, and 100-point army validation.
- `scripts/engine.gd` — Pure headless tactical skirmish engine (15×9 grid, reachability pathfinding, LOS raycasting, dice-bucket combat, cover/aura modifiers, melee strike-back, round-end Ember Shard scoring, Mend/Raise regeneration).
- `scripts/ai.gd` — 4-tier AI General (`Novice` → `Town Master`) scoring expected wounds, counter-attack risk, kill/leader bounties, shard holding/contesting, cover, exposure danger, and activation urgency.
- `scripts/table_3d.gd` — Isolated Forward+ 3D tabletop scene (`Node3D`) rendered inside a `SubViewport` with procedural terrain pieces, multi-model squads, pulsing Ember Shard `OmniLight3D`s, orbit/zoom camera, 3D ground-plane raycasting, tactical overlays, and clash tracer beams.
- `scripts/lobby.gd` — Skirmish/Sandbox setup, Saturday Store Cup bracket view, and live 100-point Army Builder.
- `scripts/battle_screen.gd` — Full-3D battle HUD, live 3D Terrain Builder palette, Unit Inspector, Dice Tray, and Battle Chronicle.
- `scripts/main.gd` — Root screen switcher + `--demo=lobby|tournament|terrain|battle` capture flags.

## Tests

- `tests/test_emberfall.gd` — Validates all 28 kits, all 8 faction presets, all 3 tournament lists, all 5 scenarios, combat/LOS/cover rules, Progress saves, and a mirrored Master-vs-Novice & Master-vs-Casual AI skill-ladder benchmark.
- `tests/test_main.gd` — Instantiates `main.tscn`, verifies lobby/battle transitions and 3D terrain painting cleanly without errors.
