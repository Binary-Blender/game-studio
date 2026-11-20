"""Environment kit for Return to Sender: weathered painted-card materials,
silhouette slabs, windows, moss and debris, plus a render wrapper that crops
the sprite to its art and records the world height for the manifest.

Run a family script from WSL:
    B=/mnt/c/dev/gs-art-environments/tools/.blender/5.2.4/blender.exe
    $B -b --factory-startup -P 'C:\\...\\art_src\\environments\\depot_family.py' -- [preview] [name ...]

`preview` renders at 40% into builds/env_preview/ (fast iteration); names limit
which assets render. Each asset writes builds/manifest_parts/<name>.json;
merge_manifest.py folds those into art/environments/manifest.json.
"""
import json
import math
import os
import random
import sys

import bpy
import bmesh
import numpy as np

HERE = os.path.dirname(os.path.abspath(__file__))
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
REPO = os.path.normpath(os.path.join(GAME, "..", ".."))
sys.path.append(os.path.join(REPO, "tools", "blender"))
import cutout as C  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
PREVIEW = "preview" in ARGS
ONLY = [a for a in ARGS if a != "preview"]
SCALE = 0.4 if PREVIEW else 1.0
OUT = os.path.join(REPO, "builds", "env_preview") if PREVIEW else os.path.join(GAME, "art", "environments")
PARTS = os.path.join(REPO, "builds", "manifest_parts")
os.makedirs(OUT, exist_ok=True)
os.makedirs(PARTS, exist_ok=True)

# Palette: rust, ash, dusty orange and faded pastels.
RUST = "#7a3f22"
RUST_LIGHT = "#a65a32"
ASH = "#6f6a64"
SOOT = "#2a2622"
CONCRETE = "#8d877d"
POSTAL = "#3f6f8c"
BRASS = "#c9a24f"
MOSS = "#5d7a3a"
GLASS = "#1c2226"
CREAM = "#e6dcc4"


def wanted(name):
    return not ONLY or name in ONLY


# --- materials ------------------------------------------------------------------

_mats = {}


def paint(base, grime=None, rust=0.0, streaks=0.0, scale=2.5, seed=0, bands=3, shadow=0.55, rust_color=RUST):
    """Painted card with weathering, lit in hard toon bands.
    rust: 0..1 coverage of rust patches. streaks: 0..1 strength of vertical run-off."""
    key = (base, grime, rust, streaks, scale, seed, bands, shadow, rust_color)
    if key in _mats:
        return _mats[key]
    mat = bpy.data.materials.new(f"paint_{base}_{len(_mats)}")
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    N, L = nt.nodes.new, nt.links.new
    out = N("ShaderNodeOutputMaterial")
    diffuse = N("ShaderNodeBsdfDiffuse")
    to_rgb = N("ShaderNodeShaderToRGB")
    ramp = N("ShaderNodeValToRGB")
    ramp.color_ramp.interpolation = "CONSTANT"
    els = ramp.color_ramp.elements
    steps = [shadow + (1 - shadow) * i / (bands - 1) for i in range(bands)]
    els[0].position, els[0].color = 0.0, (steps[0],) * 3 + (1,)
    els[1].position, els[1].color = 0.55, (steps[-1],) * 3 + (1,)
    for i in range(1, bands - 1):
        e = els.new(0.08 + 0.4 * i / (bands - 1))
        e.color = (steps[i],) * 3 + (1,)
    L(diffuse.outputs[0], to_rgb.inputs[0])
    L(to_rgb.outputs[0], ramp.inputs[0])

    coord = N("ShaderNodeTexCoord")
    mapping = N("ShaderNodeMapping")
    mapping.inputs["Location"].default_value = (seed * 7.1, seed * 3.3, seed * 1.7)
    L(coord.outputs["Object"], mapping.inputs["Vector"])

    color = N("ShaderNodeRGB")
    color.outputs[0].default_value = (*C.hex_rgb(base), 1)
    col = color.outputs[0]
    # Grime: big soft blotches of a dirtier tone.
    g = C.hex_rgb(grime) if grime else tuple(c * 0.8 for c in C.hex_rgb(base))
    noise = N("ShaderNodeTexNoise")
    noise.inputs["Scale"].default_value = scale
    noise.inputs["Detail"].default_value = 6
    L(mapping.outputs[0], noise.inputs["Vector"])
    gr = N("ShaderNodeValToRGB")
    gr.color_ramp.elements[0].position, gr.color_ramp.elements[1].position = 0.45, 0.62
    L(noise.outputs["Fac"], gr.inputs[0])
    mix = N("ShaderNodeMix")
    mix.data_type = "RGBA"
    L(gr.outputs[0], mix.inputs["Factor"])
    L(col, mix.inputs["A"])
    mix.inputs["B"].default_value = (*g, 1)
    col = mix.outputs["Result"]
    if streaks > 0:
        # Vertical run-off: noise stretched along Z.
        smap = N("ShaderNodeMapping")
        smap.inputs["Scale"].default_value = (scale * 9, scale * 9, scale * 0.35)
        smap.inputs["Location"].default_value = (seed, seed * 2, 0)
        L(coord.outputs["Object"], smap.inputs["Vector"])
        sn = N("ShaderNodeTexNoise")
        sn.inputs["Scale"].default_value = 1.0
        sn.inputs["Detail"].default_value = 2
        L(smap.outputs[0], sn.inputs["Vector"])
        sr = N("ShaderNodeValToRGB")
        sr.color_ramp.elements[0].position = 0.62 - 0.12 * streaks
        sr.color_ramp.elements[1].position = 0.66 - 0.12 * streaks
        L(sn.outputs["Fac"], sr.inputs[0])
        smix = N("ShaderNodeMix")
        smix.data_type = "RGBA"
        L(sr.outputs[0], smix.inputs["Factor"])
        L(col, smix.inputs["A"])
        smix.inputs["B"].default_value = (*C.hex_rgb(rust_color), 1)
        col = smix.outputs["Result"]
    if rust > 0:
        rn = N("ShaderNodeTexNoise")
        rn.inputs["Scale"].default_value = scale * 2.2
        rn.inputs["Detail"].default_value = 8
        rn.inputs["Roughness"].default_value = 0.7
        L(mapping.outputs[0], rn.inputs["Vector"])
        rr = N("ShaderNodeValToRGB")
        rr.color_ramp.interpolation = "CONSTANT"
        rr.color_ramp.elements[0].position = 0.0
        rr.color_ramp.elements[0].color = (0, 0, 0, 1)
        rr.color_ramp.elements[1].position = 0.68 - 0.25 * rust
        rr.color_ramp.elements[1].color = (1, 1, 1, 1)
        L(rn.outputs["Fac"], rr.inputs[0])
        rmix = N("ShaderNodeMix")
        rmix.data_type = "RGBA"
        L(rr.outputs[0], rmix.inputs["Factor"])
        L(col, rmix.inputs["A"])
        rmix.inputs["B"].default_value = (*C.hex_rgb(rust_color), 1)
        col = rmix.outputs["Result"]

    mult = N("ShaderNodeMix")
    mult.data_type = "RGBA"
    mult.blend_type = "MULTIPLY"
    mult.inputs["Factor"].default_value = 1.0
    L(col, mult.inputs["A"])
    L(ramp.outputs[0], mult.inputs["B"])
    emit = N("ShaderNodeEmission")
    L(mult.outputs["Result"], emit.inputs[0])
    L(emit.outputs[0], out.inputs[0])
    _mats[key] = mat
    return mat


def brick(base="#8a4a3a", mortar="#6e655a", scale=6.0, shadow=0.55, seed=0):
    """Brickwork in painted-card tones, lit in toon bands. scale: bricks per metre (roughly)."""
    key = ("brick", base, mortar, scale, shadow, seed)
    if key in _mats:
        return _mats[key]
    mat = paint(base, rust=0.0, seed=seed, shadow=shadow).copy()
    nt = mat.node_tree
    N, L = nt.nodes.new, nt.links.new
    mix = next(n for n in nt.nodes if n.bl_idname == "ShaderNodeMix" and n.blend_type == "MULTIPLY")
    coord = N("ShaderNodeTexCoord")
    mapping = N("ShaderNodeMapping")
    mapping.inputs["Rotation"].default_value = (math.radians(90), 0, 0)   # bricks on the X-Z wall plane
    L(coord.outputs["Object"], mapping.inputs["Vector"])
    bt = N("ShaderNodeTexBrick")
    bt.inputs["Scale"].default_value = scale
    bt.inputs["Mortar Size"].default_value = 0.025
    bt.inputs["Color1"].default_value = (*C.hex_rgb(base), 1)
    bt.inputs["Color2"].default_value = (*[c * 0.82 for c in C.hex_rgb(base)], 1)
    bt.inputs["Mortar"].default_value = (*C.hex_rgb(mortar), 1)
    L(mapping.outputs[0], bt.inputs["Vector"])
    L(bt.outputs["Color"], mix.inputs["A"])
    _mats[key] = mat
    return mat


def flat(hexc, shadow=0.55, bands=3):
    return paint(hexc, grime=hexc, shadow=shadow, bands=bands)


def glow(hexc, strength=3.0):
    return C.glow(hexc, strength)


# --- geometry ------------------------------------------------------------------------

def box(name, size, loc, mat, bevel=0.0, rot=(0, 0, 0)):
    return C.box(name, size, loc, mat, bevel=bevel, rot=rot)


def cyl(name, r, depth, loc, mat, rot=(0, 0, 0), verts=24):
    return C.cyl(name, r, depth, loc, mat, rot=rot, verts=verts)


def slab(name, pts, depth, y, mat, bevel=0.0):
    """A flat piece cut from a 2D outline (x, z) and extruded `depth` along +Y,
    front face at y. Concave outlines are fine."""
    mesh = bpy.data.meshes.new(name)
    bm = bmesh.new()
    verts = [bm.verts.new((x, y, z)) for x, z in pts]
    face = bm.faces.new(verts)
    ext = bmesh.ops.extrude_face_region(bm, geom=[face])
    moved = [v for v in ext["geom"] if isinstance(v, bmesh.types.BMVert)]
    bmesh.ops.translate(bm, verts=moved, vec=(0, depth, 0))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
    return obj


def corrugated(name, width, height, x, y, z0, mat, pitch=0.16, amp=0.035, rot_z=0.0):
    """Corrugated sheet facing -Y: a zigzag strip, so toon bands draw the ribs."""
    n = max(2, int(width / pitch * 2)) + 1
    verts, faces = [], []
    for i in range(n):
        xx = -width / 2 + i * width / (n - 1)
        yy = amp if i % 2 else 0.0
        verts += [(xx, yy, 0.0), (xx, yy, height)]
    for i in range(n - 1):
        a = 2 * i
        faces.append((a, a + 2, a + 3, a + 1))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    obj.location = (x, y, z0)
    obj.rotation_euler = (0, 0, rot_z)
    return obj


def prism(name, width, depth, height, loc, mat, overhang=0.0):
    """Gable roof: triangle profile in X-Z, run along Y."""
    x0, x1 = -width / 2 - overhang, width / 2 + overhang
    obj = slab(name, [(x0, 0), (x1, 0), (0, height)], depth + 2 * overhang, -depth / 2 - overhang, mat)
    obj.location = loc
    return obj


def windows(x0, x1, z0, z1, y, rows, cols, glass=None, frame=None, broken=0.3, boarded=0.15,
            w=0.6, h=0.8, seed=0, lit=0.0, lit_color="#ffcf7a", lit_strength=2.5):
    """A grid of windows on a wall whose front face is at y (facing -Y)."""
    rnd = random.Random(seed)
    glass = glass or flat(GLASS, shadow=0.85)
    frame = frame or flat(CREAM)
    board = paint("#8a6a48", rust=0.0, scale=6, seed=seed)
    for r in range(rows):
        for c in range(cols):
            cx = x0 + (x1 - x0) * (c + 0.5) / cols
            cz = z0 + (z1 - z0) * (r + 0.5) / rows
            box(f"wf{r}{c}", (w + 0.1, 0.06, h + 0.1), (cx, y - 0.02, cz), frame)
            gm = glow(lit_color, lit_strength) if rnd.random() < lit else glass
            box(f"wg{r}{c}", (w, 0.08, h), (cx, y - 0.04, cz), gm)
            roll = rnd.random()
            if roll < boarded:
                for k in range(2):
                    box(f"wb{r}{c}{k}", (w + 0.15, 0.04, 0.14), (cx, y - 0.1, cz + (k - 0.5) * h * 0.45),
                        board, rot=(0, rnd.uniform(-0.25, 0.25), 0))
            elif roll < boarded + broken:
                # A jagged shard of glass left in the frame, catching light.
                s = slab(f"ws{r}{c}", [(-w / 2, -h / 2), (w * rnd.uniform(-0.1, 0.4), -h / 2),
                                         (-w / 2 + w * 0.2, h * rnd.uniform(-0.1, 0.4))],
                         0.02, y - 0.1, flat("#5b6a72", shadow=0.8))
                s.location = (cx, 0, cz)


def moss(x, y, z, size=0.4, seed=0, color=MOSS):
    rnd = random.Random(seed)
    mat = paint(color, grime="#46602c", scale=8, seed=seed)
    for i in range(5):
        C.sphere(f"moss{seed}_{i}", size * rnd.uniform(0.4, 0.8),
                 (x + rnd.uniform(-size, size), y, z + rnd.uniform(-0.1, 0.1) * size),
                 mat, scale=(1.4, 0.6, 0.45))


def debris(x0, x1, y0, y1, n, seed=0, mats=None):
    rnd = random.Random(seed)
    mats = mats or [paint(CONCRETE, rust=0.1, seed=seed), paint(RUST, seed=seed + 1), paint(SOOT)]
    for i in range(n):
        s = rnd.uniform(0.08, 0.3)
        box(f"deb{seed}_{i}", (s * rnd.uniform(0.8, 2), s, s * rnd.uniform(0.5, 1)),
            (rnd.uniform(x0, x1), rnd.uniform(y0, y1), s * 0.3),
            rnd.choice(mats), rot=(rnd.uniform(-0.3, 0.3), rnd.uniform(-0.3, 0.3), rnd.uniform(0, 3)))


def grass_tuft(x, y, z=0.0, n=7, height=0.45, seed=0, color="#8a8a4a"):
    """Dry grass: a fan of thin blades."""
    rnd = random.Random(seed)
    mat = paint(color, grime="#5f6034", scale=10, seed=seed)
    for i in range(n):
        h = height * rnd.uniform(0.5, 1.0)
        bpy.ops.mesh.primitive_cone_add(radius1=0.03, radius2=0.0, depth=h, vertices=4,
                                        location=(x + rnd.uniform(-0.12, 0.12), y + rnd.uniform(-0.05, 0.05), z + h / 2),
                                        rotation=(rnd.uniform(-0.15, 0.15), rnd.uniform(-0.5, 0.5), 0))
        bpy.context.active_object.data.materials.append(mat)


def hazard_band(x0, x1, z0, z1, y, stripe=0.25):
    """Yellow and black diagonal stripes clipped to a band (front face at y)."""
    box("hz_base", (x1 - x0, 0.03, z1 - z0), ((x0 + x1) / 2, y, (z0 + z1) / 2), flat("#c9a23a", shadow=0.7))
    black = flat("#1d1c18", shadow=0.8)
    h = z1 - z0
    x = x0 - h
    while x < x1:
        pts = [(x, z0), (x + stripe, z0), (x + stripe + h, z1), (x + h, z1)]
        pts = [(min(max(px, x0), x1), pz) for px, pz in pts]
        if pts[1][0] - pts[0][0] > 0.01 or pts[2][0] - pts[3][0] > 0.01:
            slab("hz", pts, 0.02, y - 0.03, black)
        x += stripe * 2


def cut_below(obj, z=0.0):
    """Hide what's under the ground: a boolean cut with a hidden box."""
    cutter = box("cutter", (60, 60, 30), (0, 0, z - 15), None)
    cutter.hide_render = True
    mod = obj.modifiers.new("cut", "BOOLEAN")
    mod.operation = "DIFFERENCE"
    mod.object = cutter
    return obj


def rust_streak(x, y, ztop, length, width=0.08, color=RUST, alpha_shadow=0.7):
    box("streak", (width, 0.02, length), (x, y - 0.01, ztop - length / 2), flat(color, shadow=alpha_shadow))


# --- rendering ------------------------------------------------------------------------

# Seen in the game: a fixed pixel margin gave big pieces a 10 cm cream halo next to
# the characters' 2 cm. Real card has one thickness, so the edge is set in metres.
EDGE_M = 0.025
# And the scenery sat at the same brightness and saturation as the cast. Grade it
# down a touch so characters stay the most saturated thing on screen.
GRADE_SAT = 0.85
GRADE_VAL = 0.92


def _edge_px(height_px, pose, frames):
    meshes = [o for o in bpy.context.scene.objects if o.type == "MESH" and not o.hide_render]
    top, bottom = -1e9, 1e9
    for i in range(frames):
        if pose:
            pose(i)
        bpy.context.view_layer.update()
        lo, hi = C._bounds(meshes)
        top, bottom = max(top, hi.z), min(bottom, lo.z)
    if pose:
        pose(0)
    px_per_m = height_px / max(0.1, (top - bottom) * 1.12)
    return int(min(12, max(3, round(EDGE_M * px_per_m))))


def grade(arr):
    """Pull saturation and value down a little (alpha untouched)."""
    rgb = arr[..., :3]
    lum = (rgb * np.array([0.299, 0.587, 0.114], np.float32)).sum(axis=-1, keepdims=True)
    arr[..., :3] = np.clip((lum + (rgb - lum) * GRADE_SAT) * GRADE_VAL, 0, 1)
    return arr

def render(name, height_px, yaw=8.0, pitch=5.0, frames=1, pose=None, anims=None, fps=None, extra=None,
           margin_px=None, post=None, crop_x_m=None):
    """Render the current scene as `name`: crop to the art (base at the bottom
    edge), save, and record the manifest entry (height in metres).
    margin_px: cut-edge width (None = cutout's default; 0 = none).
    post(arr, fw, frames, px_per_m) -> (arr, fw, frames): rework the raw strip.
    crop_x_m: keep only the middle this-many metres (pieces that tile side by side)."""
    # A private folder per asset: cutout writes a fixed-name temp frame next to its output,
    # so two Blender processes rendering into one folder would trip over each other.
    tmp_dir = os.path.join(REPO, "builds", "env_tmp", name)
    os.makedirs(tmp_dir, exist_ok=True)
    tmp = os.path.join(tmp_dir, f"_{name}_raw.png")
    hp = max(64, int(height_px * SCALE))
    if margin_px is None:
        margin_px = _edge_px(hp, pose, frames)
    fw, fh = C.render_sprite(tmp, height_px=hp, frames=frames,
                             pose=pose, yaw=yaw, pitch=pitch, margin_px=margin_px)
    scene = bpy.context.scene
    px_per_m = max(scene.render.resolution_x, scene.render.resolution_y) / scene.camera.data.ortho_scale
    img = bpy.data.images.load(tmp, check_existing=False)
    w, h = img.size
    arr = np.array(img.pixels[:], dtype=np.float32).reshape(h, w, 4)[::-1]
    bpy.data.images.remove(img)
    os.remove(tmp)
    arr = grade(arr)
    if post:
        arr, fw, frames = post(arr, fw, frames, px_per_m)
        h, w = arr.shape[:2]
    # One crop box shared by every frame so strips stay aligned.
    alpha = arr[..., 3].reshape(h, frames, fw).max(axis=1) > 0.02
    rows = np.where(alpha.any(axis=1))[0]
    cols = np.where(alpha.any(axis=0))[0]
    r0, r1, c0, c1 = rows[0], rows[-1] + 1, max(0, cols[0] - 1), min(fw, cols[-1] + 2)
    if crop_x_m:
        keep = int(round(crop_x_m * px_per_m))
        mid = (c0 + c1) // 2
        c0, c1 = max(0, mid - keep // 2), min(fw, mid - keep // 2 + keep)
    out = np.concatenate([arr[r0:r1, i * fw + c0:i * fw + c1] for i in range(frames)], axis=1)
    path = os.path.join(OUT, f"{name}.png")
    C.save_png(out, path)
    entry = {"file": f"res://art/environments/{name}.png", "height": round((r1 - r0) / px_per_m, 3)}
    if frames > 1:
        entry["frames"] = frames
        entry["fps"] = fps or 4
        entry["anims"] = anims or {"idle": [0, frames - 1]}
    if extra:
        entry.update(extra)
    if not PREVIEW:
        with open(os.path.join(PARTS, f"{name}.json"), "w") as f:
            json.dump({name: entry}, f)
    print(f"RENDERED {name} {out.shape[1]}x{out.shape[0]} height={entry['height']}m", flush=True)
    return entry


def asset(name, height_px, **kw):
    """Decorator: @asset("barrel", 512) def _(): ...model... — resets, builds, renders."""
    def wrap(fn):
        if wanted(name):
            C.reset()
            _mats.clear()
            more = fn() or {}
            render(name, height_px, **{**kw, **more})
        return fn
    return wrap
