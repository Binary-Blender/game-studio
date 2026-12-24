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

A release stays on this PC until it's put in Arcade's store. That makes it public, so
it's the owner's decision each time (they may say yes to a game's updates in general):

```sh
git push origin <id>/v<version>
npm run store -- games/<id>          # add --dry-run to see what it would do
```

`scripts/publish.mjs` uploads the package to the tag's GitHub release, downloads it back
the way a player would to prove it arrived whole, and only then points `catalog.json` at
it and pushes `main`. Every Arcade picks it up within the hour. It refuses a package that
wasn't built from the tag.

To take a bad version back, publish a fixed one with a higher number: Arcade never goes
down a version.

Still the owner's decision, made before work starts, because they involve money and
accounts: selling, other stores (Steam, itch.io), and a code signing certificate
(without one, Windows warns people about our installer).

## Arcade's releases

Arcade's version is `config/version` in `launcher/project.godot`, with an entry in
`launcher/CHANGELOG.md`. `npm run release -- launcher` builds
`builds/releases/ArcadeSetup-<version>.exe` with Inno Setup (`launcher/installer/`,
`tools\installer.ps1`) and tags `arcade/v<version>`; `npm run store -- launcher`
publishes it. For a quick local build, `tools\export.ps1 launcher -Install` still works.
It must keep reading every installed game's `game.json` ([02](02-launcher-contract.md)).
