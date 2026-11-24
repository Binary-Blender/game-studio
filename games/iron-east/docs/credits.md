# Iron East: credits

Everything in Iron East is made in this repo, except the music, which is the owner's own,
made in Suno on a paid plan. The track, ground and labels are drawn in code by
`scripts/board.gd`. The trains and station houses are modelled and rendered by
`art_src/rolling_stock.py` (with `art_src/toytown.py`, Boomtown's kit) in the pinned
Blender into `art/trains/`. The town buildings are Boomtown's, modelled and
rendered by `games/boomtown/art_src/buildings.py` in the pinned Blender and copied into
`art/buildings/`. The sound effects are synthesised by `audio/src/make_audio.py` (six
recipes shared with Boomtown). The cover is a frame of the title screen
([stack/04](../../../stack/04-art-and-audio.md)).

The map is real geography and history (cities, rivers, the 1830s), which is free to use.
No real railroad company, and nothing from any existing railroad game, is in it.

| Asset | Made by | Tool and version | Date | Licence |
|---|---|---|---|---|
| `audio/music/rail_of_light.mp3`: "Rail of Light" (3:15, the theme) | The owner | Suno (version not recorded) | 2026-11-23 | Suno paid plan: the owner may use it in our games |
| `art/buildings/*.png` | Binary Blender (Boomtown's kit) | Blender 5.2.4 | 2026-11-22 | Ours |
| `art/trains/*.png` | Binary Blender (`art_src/rolling_stock.py`) | Blender 5.2.4 | 2026-11-23 | Ours |
| `audio/sfx/*.wav` | Binary Blender | Python 3.12, numpy 2.1.3 | 2026-11-22 | Ours |
| `cover.png` | Binary Blender (a title-screen frame) | Godot 4.7.2 | 2026-11-22 | Ours |
