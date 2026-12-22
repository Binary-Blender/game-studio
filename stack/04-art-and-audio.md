# 04 — Art and audio

Art and sound effects are made by scripts in the repo, so they can be changed,
re-rendered and reviewed like code. **Music comes from the owner**, who makes tracks
in Suno on a paid plan that allows using them in our games (approved 2026-11-22). AI
agents never generate images, music or voices themselves, and no other outside AI
service is used without the owner's yes ([01](01-tech-stack.md)). Assets the owner
bought with a licence that covers games are fine too. Record every outside asset in
the game's `docs/credits.md`.

## Art: Blender scripts

- Blender `5.2.4` is portable in `tools/.blender/` (`tools\setup.ps1 -Blender`).
- `tools/blender/cutout.py` is the shared helper for the house style used so far:
  models built from primitives, rendered as toon-banded "painted card" sprites with a
  cream cut edge and a drop shade, as horizontal strips of animation frames. Read
  `tools/blender/README.md`. A new game may choose a different look. Its design doc
  says which, and its helpers live in its own `art_src/`. A game in real 3D builds
  `.glb` models from one script instead of rendering sprites ([13](13-3d-games.md)).
- Each game keeps art scripts in `art_src/`, rendered PNGs in `art/`, and an
  `art/<kind>/manifest.json` giving each sprite's frames, animations, frame rates,
  frame `height` and drawn `model_height` (frames have headroom; scale by the model).
- Run Blender from a local copy of the pinned version (the network drive can hang it,
  [12](12-lessons.md)), from WSL with Windows paths:

  ```sh
  B=/mnt/z/game-studio/tools/.blender/5.2.4/blender.exe
  $B -b --factory-startup -P 'Z:\game-studio\games\<id>\art_src\<script>.py' -- <args>
  ```

Rules from experience:

- Renders wider than about **5000 px come back blank**. Split long strips.
- **One Blender render or frame recording at a time** on the laptop; two at once can
  freeze it. Agents share a lock: `flock /tmp/binary-blender-gpu.lock <command>`.
- A thin part (a wire, a stem) loses its cut edge or turns into a white stick.
- Faces read best in a 3/4 view (`yaw` about 20°); tall bosses may want 40°.
- **Look at every render** at full size, and in the game beside the existing cast,
  before calling it done.

## 2D polish in Godot

What the 2026-12-01 graphics upgrade gave Boomtown, Iron East and Rustline, on the
Compatibility renderer and at no cost to the frame rate. Copy from those games.

- **Variety is art, not code.** If the game picks a design from the cell
  (`Art.pick_for()` in Boomtown), more designs per kind just appear. Five per kind
  made a toy town read as a city.
- **A ground shader on the code-drawn ground layer**
  (`art/shaders/ground.gdshader`): value noise for grass, dirt or asphalt grain, and
  slow glints moving on anything clearly blue (water). No texture files.
- **Pin the noise to the tiles** when the map pans or zooms: pass the view's
  `origin` and half-tile size as uniforms and turn `VERTEX` into tile coordinates in
  `vertex()` (Iron East, Rustline). Noise in screen space swims as the map moves.
- **Tag what the shader may touch** when ground and sprites share one draw pass (so
  depth sorting works): draw the ground with an invisible alpha such as 0.996 and
  have the shader act only on that alpha (Rustline's `GROUND_TAG`).
- **A sky gradient** instead of a flat colour (Boomtown's `Style.sky()`).
- Keep glints sparse and soft: zoomed out, fine noise turns into speckle.

## Imports

- Painted art imports as **lossy WebP at quality 0.85** (`compress/mode=1`): set in
  each `project.godot`'s importer defaults and each `art/**/*.png.import`. It cut
  Return to Sender's art from 113 MB to 32 MB with no visible change, and the check
  enforces it. A pixel-art game needs lossless; that's a change to this page and
  `scripts/check.mjs`, with the owner's yes, before the game starts.
- Keep textures at the size they're shown (a 300 px sprite isn't rendered at 2000 px).
- Commit the `.import` and `.uid` files. Never commit `.godot/`.

## Audio

- **Music**: the owner's Suno tracks. Ask for what the game needs (the mood, tempo,
  length, and whether it loops), describing it by feel. Never name another work, artist
  or composer to imitate (originality, [00](00-principles.md)). Store tracks as
  `audio/music/<id>.mp3` (or `.ogg`), set `loop=true` in its `.import`, and match
  loudness across tracks. Prefer Suno's MP3 to its WAV: a 2:44 track is 4 MB against
  31 MB, permanently, in git and in the game; the WAV only wins for a track that must
  loop seamlessly (MP3 pads a few ms at each end).
  Add each one to `docs/credits.md`: title, made by the owner with Suno (version),
  the date, and "paid plan".
- **Sound effects**: synthesised by code. `audio/src/make_audio.py` (numpy,
  `requirements.txt`) writes WAVs, which Godot imports.
- `audio/manifest.json` maps ids (`"scrap_yard"`, `"coin"`) to files. Code plays sounds
  by id (`Audio.music("scrap_yard")`); an unknown id is skipped with a warning.
- Three buses: Master, Music, Effects. The settings screen controls each.
- Match the loudness and peak of the existing tracks. Music loops must be seamless.
  **Somebody listens**: measurements aren't ears.
- Never change an existing sound by accident: regenerate, then check that git shows
  only the files you meant to change.

## Credits

`games/<id>/docs/credits.md` lists every asset that wasn't made by this repo's
scripts: what it is, who made it, the licence, and where the proof of licence is.
Empty is fine and normal.
