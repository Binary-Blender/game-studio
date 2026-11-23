# Iron East: credits

Everything in Iron East is made in this repo. The track, trains, ground and labels are
drawn in code by `scripts/board.gd`. The town buildings are Boomtown's, modelled and
rendered by `games/boomtown/art_src/buildings.py` in the pinned Blender and copied into
`art/buildings/`. The sound effects are synthesised by `audio/src/make_audio.py` (six
recipes shared with Boomtown). The cover is a frame of the title screen. No music yet:
the owner's Suno theme comes later ([stack/04](../../../stack/04-art-and-audio.md)).

The map is real geography and history (cities, rivers, the 1830s), which is free to use.
No real railroad company, and nothing from any existing railroad game, is in it.

| Asset | Made by | Tool and version | Date | Licence |
|---|---|---|---|---|
| `art/buildings/*.png` | Binary Blender (Boomtown's kit) | Blender 5.2.4 | 2026-11-22 | Ours |
| `audio/sfx/*.wav` | Binary Blender | Python 3.12, numpy 2.1.3 | 2026-11-22 | Ours |
| `cover.png` | Binary Blender (a title-screen frame) | Godot 4.7.2 | 2026-11-22 | Ours |
