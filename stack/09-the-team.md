# 09 — The team (working with parallel agents)

Return to Sender was built by a lead and six agents working at once. It worked, and
it taught us where parallel work goes wrong. This page is the playbook.

## When to go parallel

Only when there are several independent pieces of real work: a new chapter's story,
its enemies, its art and its UI, for example. One agent doing one thing well beats
four agents waiting on each other. Three to six agents is the useful range on one
laptop. The owner says how much parallel work (and so how much usage) a job is worth.

## Roles

| Role | Owns |
|---|---|
| **Lead** (the session the owner talks to) | The plan, the contract, briefing, merging, running the ladder on `main`, reporting to the owner. Writes little game code. |
| **Systems** | Rules, saves, autoloads, battle or physics code. |
| **World and content** | Areas, encounters, quests: mostly `data/`. |
| **Story** | Dialogue, events, the story bible in `docs/story/`. |
| **Art** | Blender scripts in `art_src/`, renders in `art/`, manifests. |
| **UI and audio** | Menus, HUD, settings, sound and music. |
| **QA** | The walkthrough, recorded frames, bug reports with repro steps, reviews. |

Combine roles freely for small jobs; never split one file between two agents.

## The contract

Before anyone starts, the lead writes `docs/contract.md` (in the game) for the
milestone. Agents build against it and change it only through the lead.

- Who owns which files and folders. **One owner per file.**
- The ids, signals, function names and data fields that cross between roles.
- What "done" means for each piece, and the demo argument that shows it.

## Worktrees

Each agent gets its own worktree and branch, so nothing collides on disk:

```sh
git worktree add ../gs-<role> -b <role> main      # from /mnt/c/dev/game-studio
# agent works in /mnt/c/dev/gs-<role>, commits on its branch
git worktree remove ../gs-<role> && git branch -d <role>   # after the merge
```

Worktrees each need their own `.godot` import (the first test run does it).

## Briefing an agent

An agent knows only what its brief says. Every brief has:

1. The goal, in one or two sentences, and why it matters to the game.
2. Its role, its worktree and branch, and the files it owns (from the contract).
3. What to read first: `AGENTS.md`, this stack's relevant pages, the game's `docs/`.
4. What done looks like: tests, recorded frames to look at, docs to update.
5. The rules that bite: commit after each milestone, `npm run check` before every
   commit, the GPU lock, no files outside its list, report honestly.

## Rules for agents

- **Commit after every milestone**, not at the end. Agents can stop without warning;
  uncommitted work is lost. The lead checks a quiet worktree's `git status`.
- **The GPU lock**: Blender renders and frame recordings run under
  `flock /tmp/binary-blender-gpu.lock ...`, one at a time.
- **Tests and demos write to their own save folders.**
- Need something outside your files? Ask the lead; don't edit it.

## Merging

The lead merges one branch at a time into `main`, runs `npm run check` **on the
merged result**, records frames of the combined game, then pushes. A conflict goes
back to the file's owner, or the lead resolves it and tells them. After the last
merge: the walkthrough, a full Arcade playthrough of the new content, and a review
([07](07-testing-and-qa.md)).

## Reporting to the owner

Short and concrete: what's playable now, how to see it ("open Arcade, Rust Belt,
Continue"), what was checked, what wasn't, what's left, and any decision the owner
needs to make, with a recommendation.
