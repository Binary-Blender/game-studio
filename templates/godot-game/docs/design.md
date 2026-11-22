# __TITLE__: design

The game's single source of truth for *what* we're making. Every session reads it
before building; change it in the same commit as any change to the plan. The owner
approves the pitch, pillars and scope before production starts
([stack/06](../../../stack/06-making-a-game.md)).

## Pitch
One or two sentences: who you play, what you do, why it's worth an evening.

## Pillars
Three at most. Every feature must serve one; a feature that serves none is cut.
1.
2.
3.

## Core loop
What the player does minute to minute, and what that earns them hour to hour.

## Player verbs and controls
Mouse only ([stack/03](../../../stack/03-gdscript.md), "Input: mouse first"). A game that
needs the keyboard says so here, with the owner's approval and the date.

| Verb | Mouse | Keyboard shortcut (optional) |
|---|---|---|

## Progression and structure
Chapters, levels or runs; what unlocks what; roughly how long it takes.

## Content scope (first release)
Counts, not adjectives: areas, enemies, items, minutes of music, lines of dialogue.

## Art direction
The look in a paragraph, the palette, the camera, the references *by mood only*
(stack/00: originality).

## Audio direction
Music, effects, voice (none unless approved).

## Targets
- Platform: Windows 10/11, launched from Arcade.
- Performance: the budgets in [stack/05](../../../stack/05-performance.md), on the Iris Xe laptop.
- Save and settings: `%APPDATA%\BinaryBlender\__EXE_NAME__\`.

## Out of scope
Ideas we've decided not to build (so nobody adds them by accident).

## Risks and open questions
What could sink it, and what we don't know yet.
