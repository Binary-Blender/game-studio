# 00 — Principles

The few ideas every other page follows from. When two rules pull against each
other, this page decides.

## 1. The owner sets direction; the team builds

Binary Blender has one owner, who approves each game's pitch, pillars and scope,
and anything on the ask-first list ([AGENTS.md](../AGENTS.md)). The AI team plans,
builds, tests and reports. Bring the owner a recommendation with its reason, not a
survey of options. Mention things outside the request; don't do them.

## 2. Our own IP

Original worlds, characters, names, art, music and levels. Genres, mechanics and
moods are free to borrow (a Paper-Mario-style RPG, an Iron-Giant mood); another
work's names, characters, designs, levels, music or look are not, even renamed or
"inspired by". A game's design doc names its influences by mood only.

## 3. AI at build time, plain code at play time

AI helps author the games. The games never call an AI or an online service while
they run. They're ordinary programs that do the same thing every time, with no
internet needed. Randomness is seeded and testable.

## 4. Pin everything

Every tool and package is one exact version, and every download is checked against
a checksum. "It worked yesterday" stays true unless someone changes a version on
purpose ([01](01-tech-stack.md)).

## 5. Data, not code, for content

Areas, enemies, items, dialogue and quests live in each game's `data/` as JSON.
Code is the rules; data is the content. Content can change without code changes, and
tests prove the data still fits together: every id resolves, and every quest can be
finished ([03](03-gdscript.md)).

## 6. Low-end first

The reference machine is a laptop with Intel Iris Xe graphics. Compatibility
renderer for 2D (Forward+ for 3D, [13](13-3d-games.md)), modest textures, a steady
frame rate. A game that only runs well on a
gaming PC isn't done ([05](05-performance.md)).

## 7. The player's PC is theirs

Offline by default. No accounts, telemetry, ads or phoning home. Saves stay on the
player's disk and never get lost ([11](11-player-trust.md)).

## 8. Mouse first

Every game is played with the mouse alone: point, click, drag, scroll. Keyboard
shortcuts are optional extras; a game that truly needs the keyboard is an exception
the owner approves ([03](03-gdscript.md)).

## 9. Always playable

`main` always builds, passes the check and runs from Arcade. Work lands in small
vertical slices that a player can try, not in layers that only work once they're
all finished ([06](06-making-a-game.md)).

## 10. Explicit over clever

Code is read by AI agents as much as by people. Short files, plain names, no magic.
Hand-write 100 lines before adding a dependency. Comments say *why*.

## 11. Done means checked, seen and played

`npm run check` passes, someone has looked at real frames, and the change has been
played the way a player meets it. "It should work" is not a status
([07](07-testing-and-qa.md)).

## 12. Report honestly

Say what was checked, what wasn't, and what failed, with the output. When a rule
blocks something, say so plainly and offer what *can* be done.
