# Environment art sources

Every environment piece in `art/environments/` is built from a script here and
can be re-rendered at any time. Nothing is hand-painted.

| Script | Makes |
|---|---|
| `envkit.py` | Shared kit: weathered toon `paint()` (grime, rust patches, vertical run-off), `slab()` silhouettes, `corrugated()`, `windows()`, `moss()`, `debris()`, `grass_tuft()`, `hazard_band()`, and `render()` (crops to the art, base on the bottom edge, records the height in metres) |
| `depot_family.py` | Chapter 1 depot: `depot`, `depot_interior_wall`, `shelf`, `sorting_machine`, `barrel`, `crate`, `tires`, `sign_depot`, `fence`, `generator` (2-frame lamp) |
| `road_family.py` | Chapter 1 road: `titan_head`, `road_sign`, `wrecked_car`, `bridge_broken`, `rubble_pile`, `gate_slot`, `relay_tower` (2-frame beacon) |
| `extras_family.py` | Story requests: `cable_car`, `walk_signal`, `ledger` |
| `backdrop_family.py` | Wide far layers: `skyline_far`, `skyline_near`, `scrap_heaps`, `suburb_far` |
| `suburb_family.py` | Chapter 2: `house_a/b/c`, `picket_fence`, `mailbox`, `lawn_patch`, `tree_dead`, `school`, `playground`, `community_center`, `hedge`, `street_lamp` (2-frame flicker) |
| `paint2d.py` | numpy, no Blender: `sky_dusk`, `halo`, `sun`, and seamless `ground_dirt`, `ground_asphalt`, `ground_lawn` |
| `battle_family.py` | `battle_yard`, `battle_road`, `battle_tower`, `battle_suburb`: opaque 2400x1100 dioramas built from the rendered pieces (run last) |
| `merge_manifest.py` | Folds each render's entry into `art/environments/manifest.json` |
| `contact_sheet.py` | Review sheet of rendered PNGs |

## Render

```sh
B=/mnt/c/dev/game-studio/tools/.blender/5.2.4/blender.exe      # or your worktree's junction
S='C:\dev\game-studio\games\return-to-sender\art_src\environments'
$B -b --factory-startup -P "$S\depot_family.py" -- preview depot barrel   # 40% size into builds/env_preview/
$B -b --factory-startup -P "$S\depot_family.py"                           # full size into art/environments/
python3 paint2d.py && python3 merge_manifest.py
```

Order for a full rebuild: the families and `paint2d.py`, then `battle_family.py`
(it reads the rendered pieces), then `merge_manifest.py`.

## Manifest notes

- `height` is the whole image in metres, with the piece's base on the bottom
  edge (the cut edge adds a few centimetres). Backdrops are at true scale
  (`skyline_far` is about 31 m tall); place them far back or scale them down.
- `frames`/`fps`/`anims` mark 2-frame strips (`generator`, `relay_tower`,
  `street_lamp`): show one frame's width and step `uv1_scale.x = 1/frames`.
- `"tile": true`: a seamless ground texture; `height` is metres per tile.
- `"sky": true`: unshaded, no fog, alpha-blended (`sky_dusk` is opaque).
- `"background": true`: a full-screen battle backdrop, not a standing piece.
