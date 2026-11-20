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
MAX_STRIP = 16000            # Godot's texture limit is 16384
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
                 margin=None):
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
    sheet = np.concatenate(strip, axis=1)
    os.makedirs(os.path.dirname(out_png), exist_ok=True)
    C.save_png(sheet, out_png)
    bpy.data.objects.remove(cam)
    for o in scene.objects:
        o.hide_render = False
    ppm = inner_h / fh                                      # pixels per metre
    frame_h = sheet.shape[0]
    return {
        "frame_w": sheet.shape[1] // frames,
        "frame_h": frame_h,
        "height": round(frame_h / ppm, 3),
        "ground_px": int(round(edge + (origin_y - y0) * ppm)),
    }


def render_character(name, anims, fps=12, yaw=30.0, pitch=8.0, height_px=512, portrait=None,
                     portrait_yaw=None, extra=None):
    """anims: [(anim name, frame count, pose(i, n)), ...]. Each pose starts from the rest pose.
    Writes <name>.png (all anims in one strip), optional <name>_portrait.png, and the manifest."""
    rest = Rest()
    seq = []
    ranges = {}
    for anim, n, fn in anims:
        ranges[anim] = [len(seq), len(seq) + n - 1]
        seq += [(fn, i, n) for i in range(n)]

    def pose(k):
        rest.restore()
        fn, i, n = seq[k]
        fn(i, n)

    if "walk" not in ranges:
        ranges["walk"] = ranges["idle"]          # stationary things: consumers can still ask for walk
    hp = 128 if QUICK else height_px
    info = render_strip(os.path.join(OUT_DIR, f"{name}.png"), hp, len(seq), pose, yaw, pitch)
    entry = {
        "file": f"res://art/characters/{name}.png",
        "height": info["height"],
        "frames": len(seq),
        "fps": fps,
        "anims": ranges,
        "frame_size": [info["frame_w"], info["frame_h"]],
        "ground_px": info["ground_px"],
    }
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
