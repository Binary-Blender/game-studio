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
| Headless runs that quit with music playing logged "resources still in use" (the dummy audio driver stops mixing before exit), which would fail the release smoke test. A real Windows run exited clean. | Don't start music in headless runs (Boomtown's `Audio.play_music`), and check exit logs, not just test results. |
| A settings test passed locally but failed in CI: `ConfigFile.save()` doesn't create folders, and the test folder existed here only because an earlier run had made it. | Code that saves makes its folder first; tests start from a clean slate (delete what they'll create) so a fresh machine is what's tested. |
| A second-read review of Boomtown 0.1 found seven real bugs the tests missed, including a save that one bad value could wipe and points farmable by letting buildings burn. | Rules, saves and rewards always get a review before release ([07](07-testing-and-qa.md)). |
