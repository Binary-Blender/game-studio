# 01 — Tech stack and pins

## The rule: one exact version of everything

No `^`, `~`, ranges, `latest` or "whatever's installed". Every tool comes from a
pinned download with a checksum, and every package is locked. A version change is a
deliberate edit that shows up in `git diff`. `npm run check` fails if a pin goes
loose (`scripts/check.mjs`, "Pins").

## The pins

| What | Version | Pinned in | Installed by |
|---|---|---|---|
| Godot (engine, editor, runtime) | `4.7.2-stable` | `tools/versions.json` (+ SHA-512 of each download) | `tools\setup.ps1` (Windows), `node scripts/setup-linux.mjs` (WSL, CI) |
| Godot export templates (Windows x86_64) | `4.7.2-stable` | `tools/versions.json` (+ SHA-512) | `tools\setup.ps1 -Templates` |
| Blender (art scripts) | `5.2.4` | `tools/versions.json` (+ SHA-256) | `tools\setup.ps1 -Blender` |
| Inno Setup (Arcade's installer) | `7.1.1` | `tools/versions.json` (+ SHA-256) | `tools\setup.ps1 -Installer` |
| Node.js (the check, releases) | `22.23.1` | `tools/versions.json`, `.nvmrc`, `package.json` `engines` | nvm (`nvm install` reads `.nvmrc`) |
| npm packages | none | `package.json` + `package-lock.json` | `npm ci` |
| Python (audio and release scripts) | `3.12.3` | `tools/versions.json` | the system's (WSL Ubuntu 24.04) |
| numpy (audio synthesis) | `2.1.3` | `requirements.txt` | `pip install -r requirements.txt` (in `.venv`) |
| GitHub Actions | `actions/checkout@v4.2.2`, `actions/setup-node@v4.4.0`, `actions/cache@v4.2.3` | `.github/workflows/check.yml` | GitHub |

The engine, templates and Blender are self-contained under `tools/` (an empty
`._sc_` file next to Godot keeps its settings there, not in AppData), so two repos
on one PC never share or fight over an editor.

`.npmrc` keeps `save-exact=true` and `engine-strict=true`: `npm install <pkg>` saves
an exact version, and the wrong Node refuses to run. There are no npm packages today.
Adding one needs the owner's yes.

## Changing a version

Only when a specific fix or feature needs it:

1. Change the version in `tools/versions.json` (or `package.json`, `requirements.txt`)
   with the new checksum from the publisher's own checksum file (Godot's
   `SHA512-SUMS.txt`, Blender's `.sha256`).
2. Update the table above.
3. Install it (`tools\setup.ps1 -All`, `node scripts/setup-linux.mjs`), run
   `npm run check`, export every game, and play each one from Arcade.
4. A Godot change also means re-importing every project and updating
   `config/features` in each `project.godot` (the check tells you which).

One commit for all of it.

## Why GDScript (and not C#)

The owner knows .NET well, so this deserves a reason. Godot's C# needs a pinned .NET
SDK, a separate "mono" build of the engine, and a build step before every run and
test. GDScript is built in, loads instantly in headless tests, and is what most Godot
examples use. One language keeps every agent able to read every file. Switching a
game to C# is an owner decision, made before the game starts.

## What we deliberately leave out

| Left out | Why |
|---|---|
| Godot addons, asset-store plugins, GDExtensions | Godot covers it. Every addon is code nobody here wrote and one more version to pin. |
| Online services in games (accounts, leaderboards, analytics, crash upload, ads, AI) | The player's PC is theirs ([11](11-player-trust.md)); games work offline. |
| AI image, music or voice generators used by agents | Art is Blender scripts and sound effects are code ([04](04-art-and-audio.md)). Music is the owner's own Suno tracks (paid plan). The Dream Machine is for comics, not games. |
| Forward+ for 2D games, the Mobile renderer | Low-end first ([05](05-performance.md)). Forward+ is for 3D games only ([13](13-3d-games.md)). |
| Installers, launchers other than Arcade, DRM | Arcade is the storefront, with its own installer ([10](10-release.md)). |
