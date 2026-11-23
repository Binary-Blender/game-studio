# 10 — Versions and releases

## Version numbers

`MAJOR.MINOR.PATCH`, in `game.json`, `project.godot` (`config/version`) and the
export preset (`application/file_version`, `application/product_version`). The check
fails if they disagree, so bump all three in one commit.

| Part | Bump it when | Saves |
|---|---|---|
| `0.x` | Before 1.0: each milestone is a minor (0.3 → 0.4); fixes between are patches. | May break between 0.x versions; say so in the changelog. |
| PATCH | Fixes and tuning; nothing new. | Old saves load. |
| MINOR | New content or features. | Old saves load. |
| MAJOR | Avoid. Only when old saves truly can't load, with the owner's yes. | Say so, loudly. |

Every version gets a `## <version>` entry at the top of the game's `CHANGELOG.md`
first: what a player will notice, plus the `--bench` numbers. The release refuses a
version without one.

## Making a release

From WSL, on a clean, pushed `main`:

```sh
npm run release -- games/<id> --install
```

`scripts/release.mjs` refuses unless:

- the tree is clean
- `HEAD` equals `origin/main`
- the changelog has the version
- the tag doesn't exist yet
- the full `npm run check` passes

Then it:

1. exports with the pinned Windows Godot (`tools\export.ps1`)
2. **runs the exported exe headless for 300 frames**, and fails on any error (this
   catches files the export left out)
3. writes `build-info.json` (id, version, commit, Godot version, time) beside the exe
4. zips the build to `builds/releases/<id>-<version>-win64.zip` with a `.sha256`
5. tags `<id>/v<version>` locally
6. with `--install`, installs it into Arcade on this PC: it refuses while the game is
   running, and checks every installed file against the build. If it refused (the game
   was open), `npm run release -- games/<id> --install-only` installs that same build
   later, once it has checked the build is the tagged version

Then play it from Arcade (the ladder's step 3, [07](07-testing-and-qa.md)), and share
the tag: `git push origin <id>/v<version>`.

## 1.0 checklist

- [ ] Every section of `docs/design.md`'s scope exists; "Out of scope" is honest.
- [ ] The walkthrough test plays start to finish.
- [ ] `--bench` meets the budgets on the laptop ([05](05-performance.md)).
- [ ] The trust and accessibility baseline ([11](11-player-trust.md)) holds.
- [ ] A save from the previous release loads.
- [ ] `docs/credits.md` is complete; nothing in the game is someone else's IP.
- [ ] The owner has played it through from Arcade and said yes.

## Getting it to players

Today, a release is a zip that installs into Arcade on the owner's PCs: copy it to
another PC and unzip it into `%LOCALAPPDATA%\BinaryBlender\Library\` (the zip's top
folder is the id). To roll back, unzip the previous release over it.

Anything beyond that is the owner's decision, made before work starts:

- selling or publishing (Steam, itch.io, a website)
- code signing certificates
- installers
- store pages

Those decisions involve money, accounts and outward-facing actions.

## Arcade's releases

Arcade's version is `config/version` in `launcher/project.godot`; note changes in
the commit message. Install it on this PC with `tools\export.ps1 launcher -Install`.
It must keep reading every installed game's `game.json` ([02](02-launcher-contract.md)).
