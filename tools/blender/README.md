# Blender art pipeline

Models are Python scripts; Blender renders them headless into **cut-paper
sprites**: transparent PNG strips with toon-banded "painted card" shading, a
cream cut edge and a drop shade. No hand-painting, no image generators, and any
sprite can be re-rendered after a tweak.

```sh
# from WSL (Windows paths for Blender's arguments)
B=/mnt/c/dev/game-studio/tools/.blender/5.2.4/blender.exe
$B -b --factory-startup -P 'C:\dev\game-studio\tools\blender\example_robot.py' -- 'C:\dev\game-studio\builds\robot.png'
```

`tools\setup.ps1 -Blender` installs the pinned Blender (`tools/blender-version.txt`)
into `tools/.blender/`.

## `cutout.py`

- `reset()`: empty scene, Eevee, transparent film, key + rim light.
- Materials: `toon("#hex", bands=3, shadow=0.55)` (flat colour in hard light bands),
  `glow("#hex", strength)` (eyes, lamps, screens).
- Primitives (metres, Z up, standing on Z=0, **facing +X**): `box`, `cyl`, `sphere`,
  `torus`, plus `parent(child, par)`. Use full `bpy` for anything more: curves,
  booleans, modifiers, armatures.
- `render_sprite(out_png, height_px, frames=1, pose=fn, yaw=20, pitch=8)`: one
  framing for every frame (so strips don't jitter), `pose(i)` sets frame i. Writes a
  horizontal strip. Returns the frame size.

## Conventions

- Characters: 512 px tall frames (bosses up to 768), 3/4 view (`yaw` about 20).
  Walk cycles 8 frames; battle anims: idle 2 to 4, attack 4 to 6, hurt 2.
- Environment pieces: flat front view (`yaw=0, pitch=0`) reads best for
  buildings and backdrops; props can take a slight yaw.
- `transform_apply` bakes position too unless told otherwise; `cutout.box` already
  passes `location=False`.
- Keep a source script per asset under `art_src/`, and the rendered PNG plus a
  `manifest.json` entry under `art/`. Commit both; rendered PNGs are the build input.
