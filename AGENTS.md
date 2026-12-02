# AGENTS.md: Binary Blender game studio

## This repo

Binary Blender makes original Godot games for Windows, played from its own launcher,
**Arcade**. The owner is a solo developer with decades of ERP and .NET experience:
explain in plain words, recommend rather than survey, and mention (don't do) things
outside what was asked. The building is done by AI agents, often several at once
([stack/09](stack/09-the-team.md)).

| Folder | What it is |
|---|---|
| `launcher/` | **Arcade**: a shelf of game covers, Play, play time. Reads each game's `game.json`. |
| `games/<id>/` | One Godot project per game. Read its `docs/` (design, architecture) before changing it. |
| `templates/godot-game/` | The starter every new game is made from (`tools\new-game.ps1`). |
| `tools/` | PowerShell: setup, editor, check, export, install, new game. `versions.json` pins every tool. `blender/` is the art helper. |
| `scripts/` | Node: `check.mjs` (the gate), `release.mjs`, `setup-linux.mjs` (WSL and CI). |
| `stack/` | How we build: fourteen short pages (map below). |

The repo lives at `Z:\game-studio`, the shared drive `\\office-desktop\_Dev` (WSL:
`/mnt/z/game-studio`, mounted through /etc/fstab). Keep it on a Windows drive: Windows Godot
works badly with projects inside WSL's file system.

<!-- studio:begin -->
## How we build

### Non-negotiables

1. **The owner approves direction.** A game's pitch, pillars and scope, and anything
   on the ask-first list below. Bring a recommendation with its reason.
2. **Our own IP only.** Borrow genres, mechanics and moods; never another work's
   names, characters, designs, levels, music or look, even renamed.
3. **Offline and respectful by default.** No network, telemetry, accounts or ads in
   games; saves never get lost. Exceptions only with the owner's yes recorded in
   `game.json`. ([stack/11](stack/11-player-trust.md))
4. **Pin every dependency exactly.** Tools in `tools/versions.json` with checksums,
   npm exact and locked, Python `==`, Actions `@vX.Y.Z`. Never `^`, `~`, ranges or
   `latest`. ([stack/01](stack/01-tech-stack.md))
5. **`npm run check` passes before every commit**, and on the merged result after
   every merge. Never weaken or skip a test to get green.
6. **See it, then play it.** Record real frames and look at them; play the change
   from Arcade. Headless tests can't see the screen. ([stack/07](stack/07-testing-and-qa.md))
7. **Mouse first.** Every game is played 100% with the mouse; keyboard shortcuts
   are optional extras that each duplicate an on-screen button. A game that needs
   the keyboard is an owner-approved exception. ([stack/03](stack/03-gdscript.md))
8. **Static types in GDScript.** Never `:=` on an untyped value. `preload` constants,
   not `class_name`. ([stack/03](stack/03-gdscript.md))
9. **Low-end first.** 2D games use the Compatibility renderer; 3D games use Forward+
   (`"graphics": "3d"` in `game.json`). Either way the budgets hold on an Iris Xe laptop.
   ([stack/05](stack/05-performance.md))
10. **Keep the launcher contract.** `game.json`, the exe and the save folder follow
   [stack/02](stack/02-launcher-contract.md); installed games keep working.
11. **Write like the code around you.** Comments explain *why*. No speculative
    abstractions, no new dependencies or addons without the owner's yes.
12. **Secrets never enter the repo**, a commit, a log or a chat.
13. **Report honestly.** What was checked, what wasn't, what failed, with the output.

### Ask the owner first

- starting a new game (the pitch), or changing a game's pillars or scope
- spending money, or signing up for any service, store or account
- publishing or distributing anything beyond this PC's Arcade (stores, websites, uploads)
- network features, telemetry, or running other programs from a game
- a game that needs the keyboard (the mouse-first exception)
- using any outside AI service for game content (images, music, voices); the owner's
  own Suno tracks are already approved for music ([stack/04](stack/04-art-and-audio.md))
- adding a dependency, addon or new tool, or changing a pinned version
- deleting a repo or branch others use, rewriting history, or force-pushing

A yes covers that action, not the next one.

### Everyday commands

From WSL (`/mnt/z/game-studio`) unless marked PowerShell:

```sh
npm run check                         # THE gate: rules + every project's import and tests
npm run check:rules                   # just the repo rules (seconds)
node scripts/setup-linux.mjs          # the pinned Linux Godot that npm run check uses in WSL
npm run release -- games/<id> --install   # versioned build, smoke test, zip, tag (stack/10)

# PowerShell, or from WSL: powershell.exe -NoProfile -ExecutionPolicy Bypass -File 'Z:\game-studio\tools\<x>.ps1' ...
tools\setup.ps1 -All                  # pinned Godot + Windows templates + Blender (checksums checked)
Arcade.cmd                            # Arcade from source: installed games + games\ from source
tools\godot.ps1 games\<id> [-Run]     # open in the editor, or play from source
tools\new-game.ps1 -Id <id> -Title "<Title>" -Tagline "<one line>"
tools\export.ps1 games\<id> -Install  # Windows build -> builds\<id>\ and Arcade's library
tools\export.ps1 launcher -Install    # rebuild and install Arcade itself
tools\uninstall.ps1 -Id <id>          # remove a game from Arcade (saves are kept)
```

Record frames to look at (one GPU job at a time):

```sh
G=/mnt/z/game-studio/tools/.engine/4.7.2-stable/Godot_v4.7.2-stable_win64_console.exe
flock /tmp/binary-blender-gpu.lock $G --path 'Z:\game-studio\games\<id>' \
  --write-movie 'Z:\game-studio\builds\shots\<name>\f.png' --fixed-fps 30 --quit-after 120 -- <demo args>
```

Long jobs: wait on a file or an exit code, never `until ! pgrep -f "x"` (it matches
itself and never ends).

### Commits

Solo: straight to `main`. Parallel agents: worktree branches the lead merges
([stack/09](stack/09-the-team.md)). Stage only your files (`git add <file>`, never
`-A`), on a green check. Never amend or force-push. After pushing, confirm
`git ls-remote origin main` matches `git rev-parse HEAD`.

```
A haiku that names
the work in three concrete lines,
not abstractions.

What changed and why, in two to six sentences or bullets: what a player
will notice, and the files, ids or names someone would search for later.

Co-Authored-By: <the model> <its noreply address>
```

### Before you say it's done

- [ ] `npm run check` passes (and you read the summary)
- [ ] You looked at recorded frames of what changed
- [ ] You played it from Arcade (exported), or said you didn't
- [ ] Rule, save, reward or launcher changes had a second read ([stack/07](stack/07-testing-and-qa.md))
- [ ] New rules have tests; a fixed bug has a test that would have caught it
- [ ] The game's `docs/` and `CHANGELOG.md` match what it does
- [ ] Only your files are committed; pushed and verified
- [ ] Your report says what was verified, what wasn't, and what's left

### Where to look (`stack/`)

| Page | Read it when |
|---|---|
| [00 Principles](stack/00-principles.md) | Always, once. It settles arguments. |
| [01 Tech stack and pins](stack/01-tech-stack.md) | Adding or changing any tool or package. |
| [02 Arcade and the launcher contract](stack/02-launcher-contract.md) | Touching `game.json`, exports, installs, save folders or the launcher. |
| [03 GDScript, structure and data](stack/03-gdscript.md) | Writing code or data. |
| [04 Art and audio](stack/04-art-and-audio.md) | Making sprites, backgrounds, music or sounds. |
| [05 Performance](stack/05-performance.md) | Anything that draws a lot, loads a lot, or runs every frame. |
| [06 Making a game](stack/06-making-a-game.md) | Starting a game or planning a milestone. |
| [07 Testing and QA](stack/07-testing-and-qa.md) | Every change: the ladder, frames, the walkthrough, reviews. |
| [08 Git and commits](stack/08-git-and-commits.md) | Committing, pushing, tags, secrets. |
| [09 The team](stack/09-the-team.md) | Running or joining parallel agents. |
| [10 Versions and releases](stack/10-release.md) | Bumping a version or making a release. |
| [11 Player trust](stack/11-player-trust.md) | Saves, settings, accessibility, anything that could leave the PC. |
| [12 Lessons](stack/12-lessons.md) | Before "simplifying" a rule away. |
| [13 3D games](stack/13-3d-games.md) | Pitching or building a game in real 3D: when it fits, the renderer choice, Blender models, code shape. |
<!-- studio:end -->
