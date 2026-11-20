"""Shared helpers for character scripts: pivots, detail, weathering, and the
strip renderer that writes art/characters/<name>.png + its manifest entry.

A character script:

    import rig
    from rig import M, G, box, cyl, sphere, tube, prism, pivot, attach
    rig.begin()
    ...model, keeping handles to pivots...
    rig.render_character("stamp", anims=[("idle", 4, idle), ("walk", 8, walk), ...],
                         fps=12, portrait=lambda o: o.name.startswith(("head", "torso")))

Run (from WSL):
    B=/mnt/c/dev/gs-art-characters/tools/.blender/5.2.4/blender.exe
    $B -b --factory-startup -P 'C:\\...\\art_src\\characters\\stamp.py' -- [--quick] [--out DIR]
"""
import json
import math
import os
import random
import sys
import tempfile

import bmesh
import bpy
import numpy as np
from mathutils import Vector


def _script_dir():
    if "-P" in sys.argv:
        return os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1]))
    return os.path.dirname(os.path.abspath(__file__))


HERE = _script_dir()
GAME = os.path.normpath(os.path.join(HERE, "..", ".."))
sys.path.append(os.path.normpath(os.path.join(GAME, "..", "..", "tools", "blender")))
import cutout as C  # noqa: E402

ARGS = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
QUICK = "--quick" in ARGS
OUT_DIR = ARGS[ARGS.index("--out") + 1] if "--out" in ARGS else os.path.join(GAME, "art", "characters")
PARTS_DIR = os.path.join(HERE, "manifest_parts")
MAX_STRIP = 12000            # well under Godot's 16384 texture limit
DENSITY = 210                # texels per metre: ~1.3x what a 1080p screen shows at play distance
rng = random.Random(7)

RUST = ["#8a4a2b", "#7a3f22", "#9b5a33", "#6e3a20"]


# --- scene -----------------------------------------------------------------------

def begin(seed=7):
    global rng
    rng = random.Random(seed)
    _mats.clear()
    scene = C.reset()
    try:
        scene.eevee.taa_render_samples = 16
    except AttributeError:
        pass
    return scene


_mats = {}


def M(color, bands=3, shadow=0.55):
    """Painted-card material (cached)."""
    key = ("t", color, bands, shadow)
    if key not in _mats:
        _mats[key] = C.toon(color, bands, shadow)
    return _mats[key]


def G(color, strength=4.0):
    """Glowing material: eyes, lamps, screens (cached)."""
    key = ("g", color, strength)
    if key not in _mats:
        _mats[key] = C.glow(color, strength)
    return _mats[key]


def holdout():
    if "holdout" not in _mats:
        m = bpy.data.materials.new("holdout")
        m.use_nodes = True
        nt = m.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        h = nt.nodes.new("ShaderNodeHoldout")
        nt.links.new(h.outputs[0], out.inputs[0])
        _mats["holdout"] = m
    return _mats["holdout"]


def ground_marker():
    """An invisible speck at the floor, so hovering things keep their air gap in the frame."""
    return C.box("ground_marker", (0.01, 0.01, 0.01), (0, 0, 0.005), holdout())


# --- hierarchy ---------------------------------------------------------------------

def pivot(name, loc, par=None):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    bpy.context.scene.collection.objects.link(e)
    attach(e, par)
    return e


def attach(obj, par):
    if par is None:
        return obj
    bpy.context.view_layer.update()
    obj.parent = par
    obj.matrix_parent_inverse = par.matrix_world.inverted()
    return obj


# --- shapes (all take par= to hang them on a pivot) ----------------------------------

def box(name, size, loc, mat=None, par=None, bevel=0.0, rot=(0, 0, 0)):
    return attach(C.box(name, size, loc, mat, bevel, rot), par)


def cyl(name, r, depth, loc, mat=None, par=None, rot=(0, 0, 0), verts=24, bevel=0.0):
    return attach(C.cyl(name, r, depth, loc, mat, rot, verts, bevel), par)


def sphere(name, r, loc, mat=None, par=None, scale=(1, 1, 1)):
    return attach(C.sphere(name, r, loc, mat, scale), par)


def torus(name, major, minor, loc, mat=None, par=None, rot=(0, 0, 0)):
    return attach(C.torus(name, major, minor, loc, mat, rot), par)


def tube(name, a, b, r, mat=None, par=None, verts=16):
    """A cylinder from point a to point b."""
    a, b = Vector(a), Vector(b)
    d = b - a
    obj = C.cyl(name, r, d.length, (a + b) / 2, mat, verts=verts)
    obj.rotation_euler = Vector((0, 0, 1)).rotation_difference(d.normalized()).to_euler()
    return attach(obj, par)


def cone(name, r1, r2, depth, loc, mat=None, par=None, rot=(0, 0, 0), verts=24):
    bpy.ops.mesh.primitive_cone_add(radius1=r1, radius2=r2, depth=depth, location=loc, rotation=rot, vertices=verts)
    obj = bpy.context.active_object
    obj.name = name
    if mat:
        obj.data.materials.append(mat)
    return attach(obj, par)


def prism(name, pts, depth, loc=(0, 0, 0), mat=None, par=None, bevel=0.0, plane="XZ", rot=(0, 0, 0)):
    """Extrude a 2D outline (list of (u, v)) into a slab `depth` thick.
    plane XZ: outline in the side view, thickness along Y. XY: outline seen from above."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()

    def v3(u, v, w):
        return (u, w, v) if plane == "XZ" else (u, v, w)
    front = [bm.verts.new(v3(u, v, -depth / 2)) for u, v in pts]
    back = [bm.verts.new(v3(u, v, depth / 2)) for u, v in pts]
    bm.faces.new(front)
    bm.faces.new(back[::-1])
    n = len(pts)
    for i in range(n):
        j = (i + 1) % n
        bm.faces.new((front[i], front[j], back[j], back[i]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    obj.rotation_euler = rot
    if mat:
        me.materials.append(mat)
    if bevel:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    return attach(obj, par)


def text(name, body, loc, size, mat, par=None, face="-Y", extrude=0.003):
    rot = {"-Y": (math.pi / 2, 0, 0), "+X": (math.pi / 2, 0, math.pi / 2)}[face]
    bpy.ops.object.text_add(location=loc, rotation=rot)
    t = bpy.context.active_object
    t.name = name
    t.data.body = body
    t.data.size = size
    t.data.extrude = extrude
    t.data.align_x = "CENTER"
    t.data.align_y = "CENTER"
    t.data.materials.append(mat)
    return attach(t, par)


def star(name, loc, r, mat, par=None, face="-Y"):
    pts = []
    for i in range(10):
        a = math.pi / 2 + i * math.pi / 5
        rr = r if i % 2 == 0 else r * 0.42
        pts.append((math.cos(a) * rr, math.sin(a) * rr))
    rot = (0, 0, 0) if face == "-Y" else (0, 0, math.pi / 2)
    return prism(name, pts, 0.004, loc, mat, par, rot=rot)


# --- surface detail ---------------------------------------------------------------------

def bounds(obj):
    bpy.context.view_layer.update()
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for c in obj.bound_box:
        w = obj.matrix_world @ Vector(c)
        lo = Vector(map(min, lo, w))
        hi = Vector(map(max, hi, w))
    return lo, hi


def _on_face(obj, face, u, v, size, inset=0.15):
    """Location on a face of obj's bounds; u, v in 0..1 across the face (kept off the edges)."""
    lo, hi = bounds(obj)
    u = inset + (1 - 2 * inset) * u
    v = inset + (1 - 2 * inset) * v
    if face == "-Y":
        return (lo.x + (hi.x - lo.x) * u, lo.y - 0.002, lo.z + (hi.z - lo.z) * v), (size[0], 0.004, size[1])
    if face == "+X":
        return (hi.x + 0.002, lo.y + (hi.y - lo.y) * u, lo.z + (hi.z - lo.z) * v), (0.004, size[0], size[1])
    if face == "+Z":
        return (lo.x + (hi.x - lo.x) * u, lo.y + (hi.y - lo.y) * v, hi.z + 0.002), (size[0], size[1], 0.004)
    raise ValueError(face)


def decal(obj, par, face, u, v, size, mat, name="decal"):
    loc, dims = _on_face(obj, face, u, v, size, inset=0.0)
    return box(name, dims, loc, mat, par)


def weather(obj, par, faces=("-Y", "+X"), rust=4, scuffs=3, base=None, scale=1.0, inset=0.18):
    """Rust spots and paint scuffs on the visible faces."""
    for face in faces:
        for _ in range(rust):
            w = rng.uniform(0.03, 0.10) * scale
            h = rng.uniform(0.02, 0.07) * scale
            loc, dims = _on_face(obj, face, rng.random(), rng.random() * 0.6, (w, h), inset)
            box("rust", dims, loc, M(rng.choice(RUST)), par)
        if base:
            for _ in range(scuffs):
                w = rng.uniform(0.04, 0.12) * scale
                h = rng.uniform(0.01, 0.03) * scale
                loc, dims = _on_face(obj, face, rng.random(), rng.random(), (w, h), inset)
                box("scuff", dims, loc, M(base), par)


def streaks(obj, par, face="-Y", n=3, color="#6e3a20", length=0.25, scale=1.0):
    """Rust runs dripping down from the top of a face."""
    lo, hi = bounds(obj)
    for _ in range(n):
        u = rng.uniform(0.15, 0.85)
        ln = rng.uniform(0.4, 1.0) * length
        w = 0.012 * scale
        if face == "-Y":
            loc = (lo.x + (hi.x - lo.x) * u, lo.y - 0.002, hi.z - (hi.z - lo.z) * 0.12 - ln / 2)
            dims = (w, 0.004, ln)
        else:
            loc = (hi.x + 0.002, lo.y + (hi.y - lo.y) * u, hi.z - (hi.z - lo.z) * 0.12 - ln / 2)
            dims = (0.004, w, ln)
        box("streak", dims, loc, M(color), par)


def rivets(obj, par, face="-Y", nu=4, nv=2, r=0.012, color="#c9c2b0", inset=0.08):
    for i in range(nu):
        for j in range(nv):
            u = i / max(1, nu - 1)
            v = j / max(1, nv - 1)
            loc, _ = _on_face(obj, face, u, v, (0, 0), inset)
            sphere("rivet", r, loc, M(color), par)


def seams(obj, par, face="-Y", us=(), vs=(), color="#1c1f1e", w=0.008):
    """Panel lines: vertical at fractions us, horizontal at fractions vs."""
    lo, hi = bounds(obj)
    for u in us:
        if face == "-Y":
            box("seam", (w, 0.004, (hi.z - lo.z) * 0.9), (lo.x + (hi.x - lo.x) * u, lo.y - 0.002, (lo.z + hi.z) / 2), M(color), par)
        else:
            box("seam", (0.004, w, (hi.z - lo.z) * 0.9), (hi.x + 0.002, lo.y + (hi.y - lo.y) * u, (lo.z + hi.z) / 2), M(color), par)
    for v in vs:
        if face == "-Y":
            box("seam", ((hi.x - lo.x) * 0.92, 0.004, w), ((lo.x + hi.x) / 2, lo.y - 0.002, lo.z + (hi.z - lo.z) * v), M(color), par)
        else:
            box("seam", (0.004, (hi.y - lo.y) * 0.92, w), (hi.x + 0.002, (lo.y + hi.y) / 2, lo.z + (hi.z - lo.z) * v), M(color), par)


def hazard(name, size, loc, par=None, n=8, face="-Y"):
    """Yellow and black stripes."""
    sx, sz = size
    base = box(name, (sx, 0.006, sz) if face == "-Y" else (0.006, sx, sz), loc, M("#d9a92a"), par)
    for i in range(n):
        u = (i + 0.5) / n - 0.5
        if face == "-Y":
            box(name + "_s", (sx / n * 0.45, 0.008, sz * 1.0), (loc[0] + u * sx, loc[1] - 0.002, loc[2]), M("#1c1b17"), par,
                rot=(0, math.radians(35), 0))
        else:
            box(name + "_s", (0.008, sx / n * 0.45, sz), (loc[0] + 0.002, loc[1] + u * sx, loc[2]), M("#1c1b17"), par,
                rot=(math.radians(-35), 0, 0))
    return base


# --- animation helpers ---------------------------------------------------------------------

def phase(i, n):
    """0..2pi around a cycle of n frames."""
    return 2 * math.pi * i / n


def ease(t):
    return t * t * (3 - 2 * t)


def keys(t, points):
    """Piecewise-smooth interpolation through (time, value) points, t in 0..1."""
    for (t0, v0), (t1, v1) in zip(points, points[1:]):
        if t <= t1:
            k = 0 if t1 == t0 else ease((t - t0) / (t1 - t0))
            if isinstance(v0, (tuple, list)):
                return tuple(a + (b - a) * k for a, b in zip(v0, v1))
            return v0 + (v1 - v0) * k
    return points[-1][1]


class Rest:
    """Remembers every object's rest transform so each pose starts clean."""

    def __init__(self):
        self.saved = {o.name: (o.location.copy(), o.rotation_euler.copy(), o.scale.copy())
                      for o in bpy.context.scene.objects}

    def restore(self):
        for o in bpy.context.scene.objects:
            if o.name in self.saved:
                loc, rot, sc = self.saved[o.name]
                o.location, o.rotation_euler, o.scale = loc.copy(), rot.copy(), sc.copy()


# --- rendering ------------------------------------------------------------------------------

def _visible_meshes(only=None):
    objs = [o for o in bpy.context.scene.objects if o.type in ("MESH", "FONT") and not o.hide_render]
    return [o for o in objs if only is None or only(o)]


def _world_bounds(objs):
    lo = Vector((1e9,) * 3)
    hi = Vector((-1e9,) * 3)
    for o in objs:
        for c in o.bound_box:
            w = o.matrix_world @ Vector(c)
            lo = Vector(map(min, lo, w))
            hi = Vector(map(max, hi, w))
    return lo, hi


def render_strip(out_png, height_px, frames, pose, yaw=30.0, pitch=8.0, pad=0.05, square=False, only=None,
                 margin=None, density=None):
    """Render frames as one strip with a shared framing. Feet sit on the bottom edge (no
    bottom padding). Returns info for the manifest."""
    scene = bpy.context.scene
    pose(0)
    bpy.context.view_layer.update()      # matrix_world must match the pose before filtering
    for o in scene.objects:
        if only is not None and o.type in ("MESH", "FONT"):
            o.hide_render = not only(o)
    objs = _visible_meshes()
    if os.environ.get("RIG_DEBUG") and only is not None:
        print("PORTRAIT", sorted(o.name for o in objs))
    # camera
    cam_data = bpy.data.cameras.new("cam")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("cam", cam_data)
    scene.collection.objects.link(cam)
    scene.camera = cam
    yr, pr = math.radians(yaw), math.radians(pitch)
    direction = Vector((math.sin(yr) * math.cos(pr), -math.cos(yr) * math.cos(pr), math.sin(pr)))
    cam.location = direction * 30
    cam.rotation_euler = (-direction).to_track_quat("-Z", "Y").to_euler()
    bpy.context.view_layer.update()
    inv = cam.matrix_world.inverted()
    xmin = ymin = 1e9
    xmax = ymax = -1e9
    for i in range(frames):
        pose(i)
        bpy.context.view_layer.update()
        for o in objs:
            for c in o.bound_box:
                p = inv @ (o.matrix_world @ Vector(c))
                xmin, xmax = min(xmin, p.x), max(xmax, p.x)
                ymin, ymax = min(ymin, p.y), max(ymax, p.y)
    origin_y = (inv @ Vector((0, 0, 0))).y
    w, h = xmax - xmin, ymax - ymin
    if square:
        s = max(w, h) * (1 + 2 * pad)
        cx, cy = (xmin + xmax) / 2, (ymin + ymax) / 2
        x0, x1, y0, y1 = cx - s / 2, cx + s / 2, cy - s / 2, cy + s / 2
    else:
        x0, x1 = xmin - w * pad, xmax + w * pad
        y0, y1 = ymin, ymax + h * pad
    fw, fh = x1 - x0, y1 - y0
    if density and not square:
        height_px = max(96, int(round(density * fh)))
    margin = margin if margin is not None else max(2, height_px // 70)
    edge = margin * 2 + 4            # cutout.paper_edge pads this much on every side
    inner_h = height_px - 2 * edge if square else height_px
    px_w = max(8, int(round(inner_h * fw / fh)))
    if not square and frames * (px_w + 2 * edge) > MAX_STRIP:
        scale = MAX_STRIP / (frames * (px_w + 2 * edge))
        inner_h = int(inner_h * scale)
        px_w = max(8, int(round(inner_h * fw / fh)))
    cam.location = cam.matrix_world @ Vector(((x0 + x1) / 2, (y0 + y1) / 2, 0))
    cam_data.ortho_scale = max(fw, fh)
    scene.render.resolution_x, scene.render.resolution_y = px_w, inner_h
    scene.render.resolution_percentage = 100

    tmpdir = tempfile.mkdtemp(prefix="rts_")
    tmp = os.path.join(tmpdir, "f.png")
    strip = []
    for i in range(frames):
        pose(i)
        scene.render.filepath = tmp
        bpy.ops.render.render(write_still=True)
        img = bpy.data.images.load(tmp, check_existing=False)
        arr = np.array(img.pixels[:], dtype=np.float32).reshape(inner_h, px_w, 4)[::-1]
        bpy.data.images.remove(img)
        strip.append(C.paper_edge(arr, margin))
    os.remove(tmp)
    os.rmdir(tmpdir)
    ppm = inner_h / fh                                      # pixels per metre
    full_h = strip[0].shape[0]
    ground_row = full_h - (edge + (origin_y - y0) * ppm)    # ground line, rows from the top
    if not square:
        # Crop every frame to the union of what any frame painted: same alignment, no dead space.
        alpha = np.max(np.stack([f[..., 3] for f in strip]), axis=0) > 0.02
        rows, cols = np.where(alpha.any(axis=1))[0], np.where(alpha.any(axis=0))[0]
        r0, r1 = max(0, rows[0] - 1), min(full_h, rows[-1] + 2)
        c0, c1 = max(0, cols[0] - 1), min(strip[0].shape[1], cols[-1] + 2)
        strip = [f[r0:r1, c0:c1] for f in strip]
        ground_row -= r0
    first = np.where((strip[0][..., 3] > 0.5).any(axis=1))[0]
    model_h = (ground_row - first[0]) / ppm if len(first) else 0.0
    sheet = np.concatenate(strip, axis=1)
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    C.save_png(sheet, out_png)
    bpy.data.objects.remove(cam)
    for o in scene.objects:
        o.hide_render = False
    frame_h = sheet.shape[0]
    return {
        "frame_w": sheet.shape[1] // frames,
        "frame_h": frame_h,
        "height": round(frame_h / ppm, 3),
        "ground_px": int(round(frame_h - ground_row)),     # negative = the ground is below the frame (hovering)
        "model_height": round(model_h, 3),
    }


def render_character(name, anims, fps=12, yaw=30.0, pitch=8.0, height_px=512, portrait=None,
                     portrait_yaw=None, extra=None, anim_fps=None, density=DENSITY):
    """anims: [(anim name, frame count, pose(i, n)), ...]. Each pose starts from the rest pose.
    Writes <name>.png (all anims in one strip), optional <name>_portrait.png, and the manifest."""
    rest = Rest()
    seq = []
    ranges = {}
    for anim, n, fn in anims:
        ranges[anim] = [len(seq), len(seq) + n - 1]
        seq += [(fn, i, n) for i in range(n)]

    root = bpy.data.objects.get("root")

    def pose(k):
        rest.restore()
        fn, i, n = seq[k]
        fn(i, n)
        if root is not None:
            # The battle code slides fighters itself; keep only a hint of travel in the sprite.
            root.location.x *= 0.3

    if "walk" not in ranges:
        ranges["walk"] = ranges["idle"]          # stationary things: consumers can still ask for walk
    hp = 128 if QUICK else height_px
    info = render_strip(os.path.join(OUT_DIR, f"{name}.png"), hp, len(seq), pose, yaw, pitch,
                        density=density * (0.25 if QUICK else 1.0))
    entry = {
        "file": f"res://art/characters/{name}.png",
        "height": info["height"],
        "frames": len(seq),
        "fps": fps,
        "anims": ranges,
        "frame_size": [info["frame_w"], info["frame_h"]],
        "ground_px": info["ground_px"],
        "model_height": info["model_height"],
    }
    entry["anim_fps"] = anim_fps or {"idle": 6, "talk": 8}
    if extra:
        entry.update(extra)
    parts = {name: entry}
    if portrait:
        pinfo = render_strip(os.path.join(OUT_DIR, f"{name}_portrait.png"), 64 if QUICK else 256, 1,
                             lambda k: (rest.restore(), anims[0][2](0, anims[0][1])),
                             portrait_yaw if portrait_yaw is not None else yaw + 10, 4.0, pad=0.04,
                             square=True, only=portrait)
        parts[f"{name}_portrait"] = {"file": f"res://art/characters/{name}_portrait.png", "height": 1.0,
                                     "frames": 1, "frame_size": [pinfo["frame_w"], pinfo["frame_h"]]}
    rest.restore()
    if not QUICK:
        os.makedirs(PARTS_DIR, exist_ok=True)
        with open(os.path.join(PARTS_DIR, f"{name}.json"), "w") as f:
            json.dump(parts, f, indent=1)
        merge_manifest()
    print(f"RENDERED {name}: {len(seq)} frames, {info['frame_w']}x{info['frame_h']}, {info['height']} m")


def merge_manifest():
    manifest = {}
    for fn in sorted(os.listdir(PARTS_DIR)):
        if fn.endswith(".json"):
            with open(os.path.join(PARTS_DIR, fn)) as f:
                manifest.update(json.load(f))
    with open(os.path.join(GAME, "art", "characters", "manifest.json"), "w") as f:
        json.dump(manifest, f, indent=1, sort_keys=True)


def above(z, exclude=()):
    """Portrait filter: parts whose centre is higher than z metres (head and shoulders)."""
    def pick(o):
        if any(o.name.startswith(e) for e in exclude):
            return False
        c = sum((Vector(v) for v in o.bound_box), Vector()) / 8
        return (o.matrix_world @ c).z > z
    return pick


# --- mirror-safe emblems -----------------------------------------------------------------
# Sprites are mirrored in-game when they face left, so no lettering: every emblem here is
# left-right symmetric about its centre and reads the same either way.

def flat(name, pts, loc, mat, par=None, face="-Y", depth=0.005):
    """A thin flat shape on a face; pts are (u, v) around the centre (u = across, v = up)."""
    rot = (0, 0, 0) if face == "-Y" else (0, 0, math.pi / 2)
    return prism(name, pts, depth, loc, mat, par, rot=rot)


def _offset(loc, face, du, dv, dn=0.0):
    x, y, z = loc
    if face == "-Y":
        return (x + du, y - dn, z + dv)
    return (x + dn, y + du, z + dv)


def rect_pts(w, h):
    return [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h / 2), (-w / 2, h / 2)]


def envelope(name, loc, w, paper, ink, par=None, face="-Y"):
    h = w * 0.65
    flat(name, rect_pts(w, h), loc, paper, par, face)
    t = w * 0.06
    flap = [(-w / 2, h / 2), (-w / 2 + t, h / 2), (0, -h * 0.08 + t), (w / 2 - t, h / 2), (w / 2, h / 2),
            (0, -h * 0.08)]
    flat(name + "_flap", flap, _offset(loc, face, 0, 0, 0.002), ink, par, face)


def chevrons(name, loc, w, n, mat, par=None, face="-Y", gap=None):
    """Rank chevrons, point up."""
    t = w * 0.16
    gap = gap or t * 1.8
    for k in range(n):
        pts = [(-w / 2, 0), (0, w * 0.35), (w / 2, 0), (w / 2, -t), (0, w * 0.35 - t), (-w / 2, -t)]
        flat(name, pts, _offset(loc, face, 0, -k * gap), mat, par, face)


def gear(name, loc, r, mat, hub, par=None, face="-Y", teeth=8):
    pts = []
    for k in range(teeth * 2):
        a = math.pi / 2 + k * math.pi / teeth
        rr = r if k % 2 == 0 else r * 0.78
        for da in (-0.18, 0.18):
            pts.append((math.cos(a + da * math.pi / teeth) * rr, math.sin(a + da * math.pi / teeth) * rr))
    flat(name, pts, loc, mat, par, face)
    flat(name + "_hub", [(math.cos(k * math.pi / 8) * r * 0.32, math.sin(k * math.pi / 8) * r * 0.32) for k in range(16)],
         _offset(loc, face, 0, 0, 0.002), hub, par, face)


def drop(name, loc, h, mat, par=None, face="-Y"):
    """A teardrop, point up."""
    r = h * 0.3
    pts = [(0, h / 2)] + [(math.cos(a) * r, -h / 2 + r + math.sin(a) * r)
                          for a in [math.radians(d) for d in range(30, -211, -20)]]
    flat(name, pts, loc, mat, par, face)


def eye_emblem(name, loc, w, white, pupil, par=None, face="-Y"):
    """An almond eye with a round pupil."""
    us = [w / 2 * (k / 8) for k in range(-8, 9)]
    top = [(u, w * 0.26 * (1 - (2 * u / w) ** 2)) for u in us]
    bottom = [(u, -w * 0.26 * (1 - (2 * u / w) ** 2)) for u in reversed(us[1:-1])]
    flat(name, top + bottom, loc, white, par, face)
    flat(name + "_pupil", [(math.cos(k * math.pi / 8) * w * 0.13, math.sin(k * math.pi / 8) * w * 0.13) for k in range(16)],
         _offset(loc, face, 0, 0, 0.002), pupil, par, face)


def house(name, loc, w, mat, par=None, face="-Y"):
    h = w * 0.9
    flat(name, [(-w * 0.4, -h / 2), (w * 0.4, -h / 2), (w * 0.4, h * 0.05), (w / 2, h * 0.05), (0, h / 2),
                (-w / 2, h * 0.05), (-w * 0.4, h * 0.05)], loc, mat, par, face)


def diamond(name, loc, w, mat, par=None, face="-Y"):
    flat(name, [(0, -w / 2), (w / 2, 0), (0, w / 2), (-w / 2, 0)], loc, mat, par, face)


def warning(name, loc, w, fill, ink, par=None, face="-Y"):
    """Triangle with an exclamation mark."""
    h = w * 0.87
    flat(name, [(-w / 2, -h / 3), (w / 2, -h / 3), (0, h * 2 / 3)], loc, fill, par, face)
    flat(name + "_bar", rect_pts(w * 0.09, h * 0.36), _offset(loc, face, 0, h * 0.12, 0.002), ink, par, face)
    flat(name + "_dot", rect_pts(w * 0.09, w * 0.09), _offset(loc, face, 0, -h * 0.19, 0.002), ink, par, face)


def daisy(name, loc, r, petal, core, par=None, face="-Y"):
    for k in range(8):
        a = math.pi / 2 + k * math.pi / 4
        c = (math.cos(a) * r * 0.62, math.sin(a) * r * 0.62)
        flat(name, [(c[0] + math.cos(b) * r * 0.32, c[1] + math.sin(b) * r * 0.32) for b in
                    [j * math.pi / 6 for j in range(12)]], loc, petal, par, face)
    flat(name + "_core", [(math.cos(b) * r * 0.32, math.sin(b) * r * 0.32) for b in [j * math.pi / 8 for j in range(16)]],
         _offset(loc, face, 0, 0, 0.002), core, par, face)


def bars(name, loc, n, h, mat, par=None, face="-Y", w=None):
    """Tally bars, e.g. III."""
    w = w or h * 0.16
    gap = w * 2.2
    for k in range(n):
        flat(name, rect_pts(w, h), _offset(loc, face, (k - (n - 1) / 2) * gap, 0), mat, par, face)


def target(name, loc, r, ring, bg, par=None, face="-Y"):
    circ = lambda rr: [(math.cos(k * math.pi / 12) * rr, math.sin(k * math.pi / 12) * rr) for k in range(24)]
    flat(name, circ(r), loc, ring, par, face)
    flat(name + "_in", circ(r * 0.72), _offset(loc, face, 0, 0, 0.002), bg, par, face)
    flat(name + "_c", circ(r * 0.42), _offset(loc, face, 0, 0, 0.004), ring, par, face)
    flat(name + "_d", circ(r * 0.16), _offset(loc, face, 0, 0, 0.006), bg, par, face)
    flat(name + "_h", rect_pts(r * 2.3, r * 0.1), _offset(loc, face, 0, 0, 0.008), ring, par, face)
    flat(name + "_v", rect_pts(r * 0.1, r * 2.3), _offset(loc, face, 0, 0, 0.008), ring, par, face)


def waves(name, loc, w, mat, par=None, face="-Y"):
    """((•)) radio waves."""
    flat(name + "_dot", [(math.cos(k * math.pi / 8) * w * 0.08, math.sin(k * math.pi / 8) * w * 0.08) for k in range(16)],
         loc, mat, par, face)
    for rr in (0.22, 0.4):
        for s in (-1, 1):
            arc = [(s * math.cos(a) * w * rr, math.sin(a) * w * rr) for a in [math.radians(d) for d in range(-50, 51, 10)]]
            inner = [(s * math.cos(a) * w * (rr - 0.07), math.sin(a) * w * (rr - 0.07)) for a in
                     [math.radians(d) for d in range(50, -51, -10)]]
            flat(name, arc + inner, loc, mat, par, face)


def oval(name, loc, w, h, mat, par=None, face="-Y"):
    flat(name, [(math.cos(k * math.pi / 12) * w / 2, math.sin(k * math.pi / 12) * h / 2) for k in range(24)], loc, mat,
         par, face)
