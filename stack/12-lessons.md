# 12 — Lessons (why things are the way they are)

Each rule elsewhere in `stack/` came from something that actually happened, mostly
while building Return to Sender (now at Harry's World). Read this before
"simplifying" a rule away.

| What happened | The rule now |
|---|---|
| A test file used `var x := <untyped value>`. It parsed on its branch, failed to parse on `main`, and the test runner waited forever: the check hung for hours. | Explicit types on untyped values ([03](03-gdscript.md)). The runner fails a file that won't load and has a 15-minute watchdog; `scripts/check.mjs` has a 30-minute backstop. Run the check on the merged result ([09](09-the-team.md)). |
| Agents stopped mid-task with hours of uncommitted work. | Commit after every milestone; the lead checks quiet worktrees ([09](09-the-team.md)). |
| Two Blender renders at once froze the laptop. | One GPU job at a time, enforced with `flock` ([04](04-art-and-audio.md)). |
| Eleven `until ! pgrep -f "x"` wait loops never ended: pgrep found the loop's own command line. | Wait on files or exit codes; `pgrep -f "[x]"` if you must ([07](07-testing-and-qa.md)). |
| A test left a save in the player's Continue slot. | Tests and demos save to their own folders; launcher tests use their own settings ([07](07-testing-and-qa.md)). |
| The opening dialogue was drawn under a fade, so the first screen looked black. | Draw order is tested, and every change is seen in recorded frames, not just tested headless. |
| Players couldn't tell whose turn it was. A playtest found it, not the tests. | The owner plays every milestone ([07](07-testing-and-qa.md)). |
| Characters looked too small because sprite frames have empty headroom. | Manifests record `model_height`; games scale by the drawn model ([04](04-art-and-audio.md)). |
| An enemy could steal a quest item, blocking the story forever. | Quest items can't be stolen, sold or used up; the walkthrough plays the whole game. Ask "can this block the story?" ([07](07-testing-and-qa.md)). |
| Fleeing a fight kept stolen loot, so loot could be farmed. A review found it. | Rewards only on a win; a second read for rule changes. Ask "can a player repeat this?" |
| Renders wider than ~5000 px came back blank. | Keep strips under 5000 px. |
| Lossless art made a 230 MB build. | Lossy WebP imports (113 → 32 MB), enforced by the check ([04](04-art-and-audio.md)). |
| "Whatever version is installed" made builds drift between machines. | Every tool pinned with a checksum ([01](01-tech-stack.md)). |
| When the pins moved into `tools/versions.json`, Arcade still found the repo (and its Godot) by `tools/godot-version.txt`, which no longer existed, so it would have stopped listing source games. | The launcher contract is a page ([02](02-launcher-contract.md)), and Arcade's tests check repo detection against `tools/versions.json`. |
| Robocopy turned `node_modules/.bin` links into plain files when a repo moved drives. | Never copy `node_modules`; run `npm ci` in the new place. |
| Quitting with music playing logged "resources still in use": always in headless runs (the dummy audio driver stops mixing first), and in 2 of 3 real Windows runs too. One clean run had looked like proof it was headless-only. | Don't start music headless, and quit through one function that stops all sound and waits a moment (Boomtown's `Audio.quit_game()`). Repeat a flaky check before believing it. |
| Blender-rendered art took a busy Boomtown town from smooth to 40-47 fps on the Iris Xe: the board redrew 196 tiles, 150 sprites and 40 text badges every frame. | Draw in cached layers that redraw only when their inputs change; measure with `--bench` on the laptop after any art or drawing change ([05](05-performance.md)). |
| Even cached, the 16 x 16 finale hitched about once a second. Profiling slow frames (not guessing) found three causes: textures loading on first use (30 ms), ~1,000 separate ground draw calls whenever anything was built (8 ms), and badge text laid out on every redraw. My first guess, the rules tick, was 0.2 ms. | Profile the slow frames themselves. Preload textures at level start; batch many small shapes into one triangle array; cache laid-out text. On this CPU each GDScript draw call costs 5-30 µs. |
| A settings test passed locally but failed in CI: `ConfigFile.save()` doesn't create folders, and the test folder existed here only because an earlier run had made it. | Code that saves makes its folder first; tests start from a clean slate (delete what they'll create) so a fresh machine is what's tested. |
| A test set one Boomtown city's growth time to speed itself up, and every later level in the run went fast: `City.setup()` shared the game's rules dictionary by reference. | Objects copy the data they're given (`duplicate(true)`); nothing mutates shared data. A whole batch of tests going wrong at once is a sign of leaked state. |
| An undo with a full refund let a player keep what a park or road "bought" (a neighbour's growth) and get the coins back. The review found it; the tests had only checked the stroke's own tiles. | Any take-back must ask what else it enabled: Boomtown re-checks every lot that grew since, as if the stroke had never happened. |
| A release "installed" Boomtown while a copy of the game held its exe open: the old exe stayed, game.json and the cover were deleted, Arcade lost the game, and later benchmarks quietly measured the old build. | `npm run release` refuses to install while the game runs, and checks every installed file against the build. Check what you're measuring (build-info.json) before trusting a number. |
| A second-read review of Boomtown 0.1 found seven real bugs the tests missed, including a save that one bad value could wipe and points farmable by letting buildings burn. | Rules, saves and rewards always get a review before release ([07](07-testing-and-qa.md)). |
