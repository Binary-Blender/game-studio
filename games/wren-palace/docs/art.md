# The Wren Palace: art

## Scene plates
Every place-and-moment has one painted plate, `art/scenes/<id>.jpg` (1344 x 768), made
ahead of time with the studio's Flux generator (the owner's choice for this game, 2026-11-30;
other games keep to Blender, [stack/04](../../../stack/04-art-and-audio.md)). Nothing is
generated while playing, and the game makes no network connections.

1. **Prompts** live in `art_src/scenes.json`: one per plate, each ending with the shared
   style ("painterly digital illustration, oil paint texture, muted palette of deep
   indigo, slate blue, amber lamplight and pale gold..."). Now plates say *abandoned at
   night* and *moonlight*; Then plates say the season and the warm light. Name the room's
   key objects (the clock, the staircase) in both of its prompts, in the same places, so
   the two read as one room.
2. **Candidates:** `python3 art_src/dream.py [count] [id ...]` writes
   `builds/art/wren-palace/<id>_<n>.png` (three each by default), skipping ones that
   exist. It needs the admin key in `DREAM_KEY` (read from `K:\DREAM_ADMIN_KEY.txt`
   through PowerShell; never print or commit it). About 10 s a plate.
3. **Choosing:** look at the candidates side by side, write the chosen number in
   `art_src/picks.json`, and run `python3 art_src/pick.py`, which writes the JPEGs and
   the Arcade `cover.png` (the cover plate, 600 x 900, with the title in Georgia Bold).

What to reject: people or faces (the text tells of people), legible or garbled lettering
in a prominent place, signatures, skulls and horror props, robins instead of wrens on
the title, and plates that contradict the text (a whole stair in a room where it's
fallen).

## Everything else
Drawn in code (`scripts/ui/`): the page, the map, the compass, the drift meter, the
cards. The type is the Windows serif, Georgia, loaded as a system font, not shipped.
