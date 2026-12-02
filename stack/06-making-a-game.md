# 06 — Making a game

From idea to 1.0, in stages the owner can see and steer. Each stage ends with
something playable from Arcade.

## 1. Pitch (owner approval)

One page in the game's `docs/design.md` (or a message before the folder exists): the
pitch, three pillars, the core loop, the look by mood, 2D or 3D ([13](13-3d-games.md)),
the rough size, and the risks.
The owner approves, changes or kills it. **Nothing gets built before that yes.**

## 2. Start the project

```powershell
tools\new-game.ps1 -Id rust-belt -Title "Rust Belt" -Tagline "Salvage a city that forgot you."
```

`games/rust-belt/` is a working Godot project made from `templates/godot-game/`:

- a placeholder scene, played with the mouse
- the `Settings` and `Controls` autoloads
- demo arguments
- tests
- the Windows export preset
- `CHANGELOG.md`
- `docs/design.md` and `docs/architecture.md`

It passes `npm run check` straight away. Keep it that way at every commit.

The id is permanent ([02](02-launcher-contract.md)), so choose it with the title.

## 3. Design document

Fill in every section of `docs/design.md`: pillars, core loop, verbs and controls,
progression, **content scope as counts**, art and audio direction, targets, out of
scope, risks. It's the source of truth. Change it in the same commit as any change to
the plan, and get the owner's yes for changes to the pitch, pillars or scope.

## 4. Vertical slice (0.1–0.3)

One small piece of the game at final quality:

- the core loop working
- one area with real art and sound
- the menus a player needs (title, settings, pause, save/load)
- the `--bench` measured against the budgets ([05](05-performance.md))

It answers "is this fun, and can we make it look like this?" The owner plays it from
Arcade and decides: continue, change course, or stop.

## 5. Production milestones (0.x)

Plan the rest as milestones of one to two weeks. Each one:

- has a short goal list in `docs/design.md` ("Milestone 3: the second district, two
  new enemies, the shop")
- lands as small vertical commits, always playable
- ends with a release (`npm run release`, [10](10-release.md)), installed in Arcade
  and played by the owner
- updates the walkthrough test to reach the new content

## 6. Content complete, then polish (0.9)

Everything in the scope list exists. Then only fixes, tuning, performance, and
accessibility passes ([11](11-player-trust.md)): no new features. A full playthrough
by the owner, and by the walkthrough test, with no blockers.

## 7. 1.0

The release checklist in [10](10-release.md), and the owner's yes.

## Building each step

1. **Data first**: what new kinds of things are there (`data/*.json`), and what are
   their ids?
2. **Rules** in one place, with tests ([03](03-gdscript.md)).
3. **Art and sound** ([04](04-art-and-audio.md)), or placeholders that clearly look
   like placeholders.
4. **Demo arguments** so the new screen can be recorded directly.
5. **The ladder**: check, frames, play ([07](07-testing-and-qa.md)).
6. **Commit** ([08](08-git-and-commits.md)), and update `docs/` if they no longer match.

## Sizing advice

Finish small games. A tight four-hour game that ships teaches the studio more than a
forty-hour one that doesn't. Cut scope before cutting quality, and say so in the
design doc's "Out of scope".
