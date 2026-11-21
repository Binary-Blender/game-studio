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
| `interior_family.py` | Inside the depot (`depot_dark`): `interior_back_wall` (tiles every 12 m), `hanging_lamp` (2-frame flicker, hang it with the piece's `"y"`), `interior_pillar`, `mail_sacks`, `pigeonhole_rack` |
| `hoa_family.py` | Prim's clubhouse: `clubhouse_wall` (tiles every 8 m), `stage_curtain`, `folding_chairs`, `trophy_case` |
| `mallkit.py` | Chapter 3 shared bits: mall palette, `tidemark()` post (darkens below the flood's high-water line and draws a silty tide line), `tube()` bent tubes, dead `neon()`, `shutter()`, `scallops()`, dark shop `interior()`, `display_window()`, `scale_all()` |
| `mall_family.py` | Chapter 3 inside the mall: `mall_back_wall` (tiles every 8 m, 7.2 m tall to match the `mall_flooded` ceiling), `mall_fountain`, `escalator`, `planter`, `food_counter`, `kiosk`, `store_front_a/b/c`, `mannequin_display`, `clothing_rack`, `cinema_marquee`, `food_table` (extra) |
| `mall_lot_family.py` | Chapter 3 outside and under: `mall_facade`, `shopping_cart` (wire drawn without a cut edge), `lamp_post_lot`, `vault_door` (2-frame amber lamp; 4.3 m to fit the `mall_tunnels` ceiling), `dig_mound`, `tunnel_back_wall` (tiles every 8 m, 4.4 m tall; world's `mall_tunnels` asks for it) |
| `frontkit.py` | Chapter 4 shared bits: orchard and front-line palette, `Batch`/`Batches` (hundreds of leaves, apples or sandbags as one mesh per material, far faster than one object each), `tube3d()`, `leaf_cluster()`, `apple()`, `sandbag()`/`sandbag_wall()`, `concertina()`/`strand()` barbed wire, `mesh_behind()` (wire without a cut edge), `flat_kw()` (top-down render for flat pieces), `periodic()` + `clip_x()` (tiling walls) |
| `orchard_family.py` | Chapter 4 orchard: `apple_tree_a`, `apple_tree_b`, `apple_crate`, `bushel_cart`, `mine`, `mine_marker`, `picnic_blanket` (flat), and the far layer `orchard_far` |
| `front_family.py` | Chapter 4 front line: `sandbags`, `barbed_wire` (wire without a cut edge), `trench_wall` (tiles every 8 m), `burnt_tank`, `watchtower`, `crater` (flat), `fire_control_bunker`, `bunker_back_wall` (tiles every 8 m, 4.0 m to match the `bunker` ceiling), and the far layer `front_far` |
| `paint2d.py` | numpy, no Blender: `sky_dusk`, `halo`, `sun`, and seamless `ground_dirt`, `ground_asphalt`, `ground_lawn`, `ground_concrete`, `ground_linoleum`, `creek_water`, and Chapter 3's `ground_mall_tile` (terrazzo) and `water_surface` (flat floodwater), Chapter 4's `ground_orchard_tile` and `ground_mud_tile` (`python3 paint2d.py [preview] [grounds] [sky] [concrete] [linoleum] [creek] [mall] [orchard]`) |
| `battle_family.py` | `battle_yard`, `battle_road`, `battle_tower`, `battle_suburb`, `battle_depot`, `battle_hoa`, `battle_mall`, `battle_foodcourt`, `battle_mall_boss`, `battle_orchard`, `battle_trench`, `battle_fire_control`: opaque 2400x1100 dioramas built from the rendered pieces (run last). `Stage.water()` lays a part see-through flood floor and gives every card an upside-down reflection under it; `Stage.long_shadows` stretches the cast shadows for a low sun; `Stage.flat()` lays a flat piece; `tint=` washes a card (the overcast sky) |
| `merge_manifest.py` | Folds each render's entry into `art/environments/manifest.json` |
| `contact_sheet.py` | Review sheet of rendered PNGs |

## Render

```sh
B=/mnt/c/dev/game-studio/tools/.blender/5.2.4/blender.exe      # or your worktree's junction
S='C:\dev\game-studio\games\return-to-sender\art_src\environments'
$B -b --factory-startup -P "$S\depot_family.py" -- preview depot barrel   # 40% size into builds/env_preview/
$B -b --factory-startup -P "$S\depot_family.py"                           # full size into art/environments/
# On the shared machine wrap every run: flock /tmp/claude-1000/gpu.lock <command>
python3 paint2d.py && python3 merge_manifest.py
```

Order for a full rebuild: the families and `paint2d.py`, then `battle_family.py`
(it reads the rendered pieces), then `merge_manifest.py`.

## Look rules (learned in the game)

- **One card thickness.** The cut edge is 2.5 cm in the world (`EDGE_M`), whatever the
  image size, so a building's outline matches a character's. A fixed pixel margin gave
  the depot a 10 cm cream halo.
- **Scenery sits a step below the cast.** Every piece is graded to 85% saturation and
  92% value (`GRADE_SAT`, `GRADE_VAL`), so the characters stay the most saturated thing
  on screen. Keep floors where fighters stand low in contrast.
- **No see-through glass.** A cutout can't show what's behind glass: build cabinets and
  doors as frames, with a pale glint stroke.
- **Fine mesh is drawn without a cut edge** (the fence's `post()`), or the edge fills it.
- **The flood line.** Every Drowned Mall piece that stands in the water wears the same
  tide line (`mallkit.tidemark`, 0.9 m indoors, lower outside), so pieces from different
  scripts read as one flooded place, wet or dry.
- **Fit the room.** Interior walls are as tall as their preset's ceiling (`ceiling_y` in
  `scripts/world/backdrops.gd`): world tiles the wall art at that height, so a taller
  wall would be shrunk and stop matching the pieces in front of it.
- **Tiling walls** are built a little wider than one period and cropped (`crop_x_m`).
  Don't render them three periods wide: full-size renders over about 5,000 px came back
  blank on this GPU. Chapter 4's walls build three periods with `periodic()` (each
  period its own objects, so the painted noise repeats too) and `clip_x()` trims the
  scene to 10 m before the render.
- **Flat pieces** (`crater`, `picnic_blanket`) are rendered from straight above with
  `flat_kw()`: the image top is the far side, `height` is the depth in metres, and the
  cut edge is sized from that depth.
- **Thin stems get no cut edge, or no stem.** A 2.5 cm cream edge round a 1 cm stalk
  turns it into a white matchstick: the orchard's wildflowers are heads in the grass.

## Manifest notes

- `height` is the whole image in metres, with the piece's base on the bottom
  edge (the cut edge adds a few centimetres). Backdrops are at true scale
  (`skyline_far` is about 31 m tall); place them far back or scale them down.
- `frames`/`fps`/`anims` mark 2-frame strips (`generator`, `relay_tower`,
  `street_lamp`): show one frame's width and step `uv1_scale.x = 1/frames`.
- `"tile": <metres>`: a seamless ground texture, one tile covering that many metres
  (the world reads the number; `height` says the same).
- `"flat": true` (`creek_water`): lies flat on the ground like the ground tiles.
- Grounds are lit about 1.4x brighter in the noon presets than painted, so they are
  painted dark.
- `"sky": true`: unshaded, no fog, alpha-blended (`sky_dusk` is opaque).
- `"background": true`: a full-screen battle backdrop, not a standing piece.
- `"hang": true` (`hanging_lamp`): hang it from the ceiling with the piece's `"y"`
  (`y_suggested` is about right for the depot).
