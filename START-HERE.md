# Start here: making a game with AI

For anyone who has watched someone build a game with AI and wants to try it.
The method is two stages: **find the fun with one agent, then build it out with
many.** A rough prototype costs about an hour. A swarm of agents costs far more,
so it comes after you know the game is worth it.

## Your first hour: one agent, one idea

You need:

- **Godot 4**, free and open source, from [godotengine.org](https://godotengine.org).
  The starter is made for 4.7 (the studio pins 4.7.2), so use 4.7 or newer.
- **An AI coding agent** that can edit files and run commands: Claude Code, Codex,
  Cursor, or anything that reads `AGENTS.md`.
- **This repo**, or just its starter: [`templates/godot-game/`](templates/godot-game/).

Then:

1. **Copy the starter.** Copy `templates/godot-game/` to a folder of its own. Open
   its `project.godot` in Godot and press Play: a placeholder scene, played with
   the mouse. Its name shows as `__TITLE__` for now; your agent fills that in next.
2. **Start one agent in that folder.**
3. **Give it one idea, small.** For example:

   > Let's make a small game prototype in this Godot project. The idea: *(one
   > sentence)*. First, replace the `__TITLE__`, `__TAGLINE__` and `__EXE_NAME__`
   > placeholders with a working title. Then build the smallest version I can
   > play with the mouse: coloured
   > shapes for art, no menus, no sound. Put the folder under git and commit
   > when it runs, tell me how to play it, and stop there. I'll play it and tell
   > you what to change.

4. **Play it, then change one thing.** Each round: play, say what felt wrong,
   ask for one change, play again. Commit every version that works, so a bad
   change is one step back.
5. **Keep it or drop it.** After about an hour you'll know. If it's fun, go on.
   If it isn't, try the next idea. It cost you an hour.

## When it's fun: write it down

- **The design.** Ask the agent to fill in `docs/design.md` from what you've
  built: the pitch in a sentence, three pillars, the core loop, and what's out of
  scope.
- **The fun, as a check.** A test that plays the core loop, and a few notes on
  how it should feel. From here on, every change has to pass it.

This is the step most people skip, and it's the one that makes the next stage
work. A swarm with nothing to check against drifts. A swarm with a playable
reference and a test can't wander far.

## Then scale up: many agents, with a checker

Now the studio stack earns its keep. Read [`AGENTS.md`](AGENTS.md), then:

- [stack/06 Making a game](stack/06-making-a-game.md): pitch, vertical slice,
  milestones, 1.0.
- [stack/09 The team](stack/09-the-team.md): a lead you talk to, roles, one owner
  per file, a written contract for each milestone, and merging.
- [stack/07 Testing and QA](stack/07-testing-and-qa.md): the check that must pass
  before every merge, recorded frames, a walkthrough test.

The rules that keep a swarm from falling apart:

- **Git from the start.** One branch per agent; the lead merges. Agents working
  on different copies of a game is the most common way this goes wrong.
- **A check before every merge.** The game builds, its tests pass, and it still
  plays like the prototype.
- **Only independent work in parallel.** Story, art, enemies and menus at once,
  yes. Four agents on one system, no.
- **A budget.** Decide how much usage the job is worth before you start.

## Three rules for your own games

- **Make your own world.** Borrow genres, mechanics and moods freely. Never
  another game's names, characters, art, music or levels, even renamed.
- **AI at build time, plain code at play time.** The finished game doesn't call
  an AI while it runs. It does the same thing every time, offline.
- **Play every change yourself.** Tests catch broken rules; only playing catches
  a game that stopped being fun.

The full setup for the studio (pinned tools, the Arcade launcher, releases) is in
the [README](README.md). You don't need any of it for your first hour.
