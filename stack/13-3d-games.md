# 13 — 3D games

Most of our games are 2D: Blender renders painted sprites and Godot draws them
([04](04-art-and-audio.md)). Some games read better in real 3D. Hard Shoulder
(`games/hard-shoulder`) is the working example. It's a top-down convoy escort where
which way the car faces is the whole game. This page is what it taught us. Copy its
patterns; read its `docs/architecture.md` for the details.

## When 3D is the better choice

Choose 3D at the pitch ([06](06-making-a-game.md)), not halfway through. It fits when:

- **Facing, height or distance is the decision.** For example, which side of the car
  takes the hit, or what's behind cover. Sprites fake this with many angles; 3D gets
  it for free.
- **The camera moves**, by following, zooming or tilting, and the world must look
  right from every view.
- **Many things move freely and collide**, like vehicles or projectiles. Pre-rendered
  frames for every heading would be huge.

Stay 2D for board, grid, menu and text games, and for anything whose charm is the
painted look. 2D is cheaper to make and to run.

## The renderer

**3D games use Forward+** (the owner, 2026-12-01, after Hard Shoulder): set
`renderer/rendering_method="forward_plus"` and put `"graphics": "3d"` in `game.json`.
2D games stay on Compatibility ([05](05-performance.md)). Measure the busiest scene on
the Iris Xe laptop at the vertical slice and record it in the design doc; if it can't
hold the budget, cut effects ("Performance habits" below) before anything else.
Hard Shoulder's comparison, which settled it:

| | Compatibility | Forward+ |
|---|---|---|
| Look | Washed out and flat: no ambient occlusion, harder shadows, dull paint | Soft shadows, ambient occlusion (SSAO), clearcoat paint, cleaner glow |
| Frame rate (Iris Xe, busy fight) | Not measured cleanly: one capture run, spoiled by first-use shader stutter | About 55 fps in a full swarm, 60 on quieter screens |

The check refuses Forward+ in a game without `"graphics": "3d"`, and in the
launcher and the template.

Forward+ settings that earned their cost (`project.godot` and the `Environment`):

- MSAA 2x plus screen-space AA, a 4096 directional shadow map with soft filtering
  (quality 3), and SSAO quality 2.
- A procedural sky for ambient and reflected light, the Filmic tone mapper, soft-light
  glow with an HDR threshold above 1 (so only lamps and fire bloom), and light fog with
  aerial perspective for depth.
- One `DirectionalLight3D` sun with shadows, and `directional_shadow_max_distance`
  kept to what the camera can see (160 m there).

## Models: one Blender script

- **Every model comes from one script**, `assets/blender/build_models.py`, which
  writes `.glb` files into `assets/models/`. Commit the script, the `.glb` files and
  their `.import` files. Rebuild everything at once (one GPU job at a time):

  ```sh
  B=/mnt/z/game-studio/tools/.blender/5.2.4/blender.exe
  flock /tmp/binary-blender-gpu.lock $B --background --python 'Z:\game-studio\games\<id>\assets\blender\build_models.py'
  ```

- **Build from primitives with a bevel and smooth shading.** Small helpers do the
  work: `box`, `cyl`, `sphere` and `wheel`, each with a bevel modifier and auto-smooth
  normals, plus `join` and `export`. Bevelled edges catch the light; that one step
  does more for the look than detail.
- **Axes.** Blender +X is the model's forward, +Y its left and Z up. Origins sit on
  the ground, and a gun's origin is at its base with the barrel along +X.
- **Name the parts Godot needs.** `armor_front` and its siblings, `wheel_*` and
  `socket_*` are found by name at runtime: plates that darken and fly off, wheels
  that spin, sockets where guns mount. Name them in Blender, never by index.
- **Blender only names materials.** Godot swaps each name for a real material built
  in code (`Look.mat(name)` in `game/look.gd`). Paint is clearcoat, steel is worn
  and metal, rust is rough. Grime comes from a seamless noise texture with world
  triplanar mapping, so there are **no texture files** and no UVs to unwrap. Add a
  new material in both places.
- The same script ran unchanged on Blender 4.2 and the pinned 5.2.4. Its output
  differed by a few bytes.

## Code shape

- **A sim with no graphics.** The rules are `RefCounted` classes stepped at a fixed
  60 ticks a second (`sim/`). The 3D view (`game/`) reads the sim, never the other
  way round. Each view keeps the last tick's position and heading, and draws the
  in-between point with `Engine.get_physics_interpolation_fraction()`. Tests, the
  bot and the balance runs use the sim headless, thousands of times faster than
  real time.
- **Coordinates.** The sim works on the ground plane. Godot maps sim `(x, y)` to
  `(x, 0, y)` and heading `h` to `rotation.y = -h`. Write this down on day one;
  mixing it up costs hours.
- **A track that bends gets its own coordinates.** Keep the centre line as samples
  every couple of metres, with `s` (distance along) and `d` (offset across), and
  convert both ways (Hard Shoulder's `sim/road.gd`). Every "ahead of", "behind" and
  "beside" goes through it. Hard Shoulder started on a straight road with x meaning
  "down the road" everywhere, and adding bends meant finding every one of those.
  If bends are even a maybe, start with road coordinates.
- **Mouse-first picking.** Cast a ray from the camera to the ground plane
  (`ground_point()`). Hover meets the ray at body height (1 m up) and takes the unit
  whose footprint is nearest, within 1.4 m of slack (`raider_at()`). That's forgiving
  and needs no physics bodies. `screen_of()` goes the other way,
  so tests can click a world position. Orders are relative ("this spot beside the
  convoy"), so a click stays meaningful while everything moves.
- **The ground is one shader.** A big desert plane follows the camera in 8 m steps,
  and the road is a flat ribbon mesh laid along the centre line, with UV set to
  `(s, d)`. Both use `ground.gdshader`: the plane sets `desert_only`, and the ribbon
  draws shoulders, asphalt, markings and cracks from `d`. Its outer edge is plain
  desert, so the two meet with no seam. It has no tiles and no texture files.
- **Scenery streams in cells.** The road is cut into 20 m cells of `s`, each seeded by its
  index (so the same stretch always looks the same), and nodes come from a pool as
  cells enter and leave view (`game/scenery.gd`).
- **One `WorldEnvironment`.** A second scene, such as a garage, uses its own camera
  environment and hides the world. Never add a second `WorldEnvironment`.
- **UI stays 2D**, built in code over the 3D view. `Label3D` is fine for short
  in-world tags such as crate names and floating bounty numbers.

## Performance habits for 3D

On top of [05](05-performance.md):

- **Budget effects per frame.** Hard Shoulder gives only the first three explosions
  in a frame the full treatment of smoke, debris and a light. The rest get a flash.
  Wiping a whole pack at once took it from 17 fps to 13 before the budget.
- **Pool what's made often**: effects, scenery props, crates. Free whole cells, not
  single nodes.
- **No shadows from flat or fleeting things**: the ground, decals, beams, muzzle
  flashes and smoke (`cast_shadow = SHADOW_CASTING_SETTING_OFF`).
- **Few dynamic lights**, and short-lived ones from a small pool.
- **Measure on the real GPU** in the busiest scene. A shot's fps right after a new
  effect first appears is low while its shader compiles, so read a few in a row.

## Seeing and testing it

- **Real-GPU frames.** Either `--write-movie` ([07](07-testing-and-qa.md)) or a
  capture script: a `SceneTree` script that builds a scene, waits, saves
  `root.get_texture().get_image()` and prints the fps. Hard Shoulder's
  `tests/capture.gd` walks every screen this way, into
  `builds/shots/<id>/`. Not headless: headless Godot has no GPU.
- **A bot that plays with the mouse's orders only.** It clicks a spot or a target,
  never sets positions, so it proves the game can be played and won. It also gives
  the balance numbers, such as how far a career gets and where the damage comes from.
- **The cover is a real frame.** `tests/cover.gd` sets up a fight at 600×900, hides
  the HUD and letters the title on top. Lay out lettering in the stretched design
  space (1600 wide there), not in window pixels.

## Gotchas we hit

- **Windows Godot run from WSL needs `< /dev/null`.** After a script error its
  debugger waits on stdin, and the run hangs until the timeout.
- **Check that the first import got the models.** On the share, a fresh `--import`
  once left out the `.glb` scenes, and the next run's models were null. If models
  load as null, run the import again before you debug anything else.
- **Inference on a Variant is a parse error** ([03](03-gdscript.md)). It hides in
  3D code that reads fields of untyped loop variables (`for v in sim.vehicles`).
  Type the loop: `for v: Vehicle in ...`.
- **Fonts as data.** A `FontFile` loaded from `.woff2` bytes (`Look.font()`) works in
  the exe with no import fuss. Keep the OFL licence beside it and in `docs/credits.md`.
