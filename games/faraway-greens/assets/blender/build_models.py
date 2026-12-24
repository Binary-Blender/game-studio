"""Every Faraway Greens model, from one script (stack/13-3d-games.md).

    blender --background --factory-startup --python assets/blender/build_models.py [-- name ...]

Writes .glb files into assets/models/. Blender side: +X forward, +Y left, Z up, metres,
the ground at z = 0. Sizes of the toys match sim/toys.gd, which is what the ball hits.

Two kinds of model:
- Growing things and rocks (NATURE below) carry their colours in the vertices, with sway
  in the alpha, and are drawn in the hundreds by game/shaders/nature.gdshader.
- Built things only *name* their materials (Wood, Plaster, Red...); game/look.gd makes
  the real ones.
"""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "models"))
os.makedirs(OUT, exist_ok=True)
TAU = math.tau


# --- helpers ------------------------------------------------------------------------------

def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
    return m


def add(name, bm, material, loc=(0, 0, 0), rot=None, bevel=0.0, angle=40.0, segs=2):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    if rot:
        obj.rotation_euler = rot
    me.materials.append(mat(material))
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width, mod.segments, mod.limit_method = bevel, segs, "ANGLE"
        mod.angle_limit = math.radians(40)
        ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        obj.data = bpy.data.meshes.new_from_object(ev)
        obj.modifiers.clear()
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.set_sharp_from_angle(angle=math.radians(angle))
    return obj


def box(size, loc, material, bevel=0.06, rot=None, taper=1.0):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        k = taper if v.co.z > 0 else 1.0
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
    return add("box", bm, material, loc, rot, bevel)


def cyl(r, depth, loc, material, axis="Z", verts=24, r2=None, bevel=0.0, rot=None, caps=True):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=caps, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    turn = rot or {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    return add("cyl", bm, material, loc, turn, bevel, 50)


def ball(r, loc, material, scale=(1, 1, 1), subdiv=3, below=True):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r)
    for v in bm.verts:
        v.co = Vector((v.co.x * scale[0], v.co.y * scale[1], v.co.z * scale[2]))
        if not below and v.co.z < 0:
            v.co.z = 0
    return add("ball", bm, material, loc, None, 0, 80)


def tube(points, r, material, sides=8, r2=None):
    """A round bar through some points."""
    bm = bmesh.new()
    rings = []
    pts = [Vector(p) for p in points]
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        b = d.cross(a)
        rr = r if r2 is None else r + (r2 - r) * i / (len(pts) - 1)
        rings.append([bm.verts.new(p + (a * math.cos(k * TAU / sides) + b * math.sin(k * TAU / sides)) * rr) for k in range(sides)])
    for q, w in zip(rings[:-1], rings[1:]):
        for k in range(sides):
            bm.faces.new((q[k], q[(k + 1) % sides], w[(k + 1) % sides], w[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return add("tube", bm, material, angle=50)


def prism(outline, y0, y1, material, bevel=0.05):
    """An outline in the x-z plane, pushed from y0 to y1."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in outline]
    b = [bm.verts.new((x, y1, z)) for x, z in outline]
    bm.faces.new(a)
    bm.faces.new(b[::-1])
    for i in range(len(a)):
        j = (i + 1) % len(a)
        bm.faces.new((a[j], a[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return add("prism", bm, material, bevel=bevel)


def spin(objs, turn):
    """Turns finished parts about the model's own origin."""
    for o in objs:
        o.data.transform(turn @ o.matrix_basis)
        o.matrix_basis = Matrix()
    return objs


# --- nature: colour and sway in the vertices --------------------------------------------------

class Plant:
    def __init__(self, seed):
        self.v, self.f, self.c = [], [], []
        self.rng = random.Random(seed)

    def vert(self, p, col, sway=0.0):
        self.v.append(p)
        self.c.append((*col, sway))
        return len(self.v) - 1

    def face(self, *ids):
        self.f.append(ids)

    def done(self, angle=60):
        me = bpy.data.meshes.new("plant")
        me.from_pydata([tuple(v) for v in self.v], [], self.f)
        me.update()
        attr = me.color_attributes.new("Color", "FLOAT_COLOR", "POINT")
        for i, c in enumerate(self.c):
            attr.data[i].color = c
        me.color_attributes.active_color = attr
        me.color_attributes.render_color_index = 0
        obj = bpy.data.objects.new("plant", me)
        bpy.context.scene.collection.objects.link(obj)
        me.materials.append(mat("Nature"))
        for p in me.polygons:
            p.use_smooth = True
        me.set_sharp_from_angle(angle=math.radians(angle))
        return obj


def mix(a, b, t):
    return tuple(x + (y - x) * t for x, y in zip(a, b))


def trunk(p, pts, r0, r1, low, high, sides=6, sway=0.0):
    rings = []
    for i, q in enumerate(pts):
        t = i / (len(pts) - 1)
        r = r0 + (r1 - r0) * t
        rings.append([p.vert((q[0] + math.cos(k * TAU / sides) * r, q[1] + math.sin(k * TAU / sides) * r, q[2]), mix(low, high, t), sway * t) for k in range(sides)])
    for a, b in zip(rings[:-1], rings[1:]):
        for k in range(sides):
            p.face(a[k], a[(k + 1) % sides], b[(k + 1) % sides], b[k])


def pine(seed, height, width, layers, dark, light):
    p = Plant(seed)
    trunk(p, [(0, 0, -0.3), (0, 0, height * 0.35)], 0.34, 0.2, (0.16, 0.09, 0.05), (0.24, 0.15, 0.09))
    n = 14
    for i in range(layers):
        t = i / layers
        z = height * (0.17 + 0.74 * t)
        r = width * (1 - t) ** 0.85 + 0.12
        rise = height * 0.3 * (1 - t * 0.45)
        tip = p.vert((0, 0, min(height, z + rise)), mix(dark, light, 0.35 + 0.5 * t), 0.5 + 0.5 * t)
        spin_ = p.rng.random() * TAU
        rim, mid = [], []
        for k in range(n):
            a = spin_ + k * TAU / n
            long = (1.0 if k % 2 == 0 else 0.7) * p.rng.uniform(0.88, 1.1)
            sag = -0.16 * r if k % 2 == 0 else 0.1 * r
            rim.append(p.vert((math.cos(a) * r * long, math.sin(a) * r * long, z + sag), mix(dark, light, (0.8 if k % 2 == 0 else 0.35) + 0.2 * t), 0.25 + 0.75 * t))
            mid.append(p.vert((math.cos(a) * r * 0.45, math.sin(a) * r * 0.45, z + rise * 0.42), mix(dark, light, 0.35 + 0.25 * t), 0.3 + 0.6 * t))
        under = p.vert((0, 0, z + 0.12 * r), mix(dark, (0, 0, 0), 0.55), 0.2)
        for k in range(n):
            j = (k + 1) % n
            p.face(rim[k], rim[j], mid[j], mid[k])
            p.face(mid[k], mid[j], tip)
            p.face(rim[j], rim[k], under)
    return p.done(75)


def blob_tree(seed, height, colours, trunk_low, trunk_high):
    """A birch: a pale trunk and a few soft clumps of leaves."""
    p = Plant(seed)
    trunk(p, [(0, 0, -0.3), (0.1, 0.05, height * 0.4), (0.0, 0.1, height * 0.75)], 0.2, 0.08, trunk_low, trunk_high)
    for x, y, z, r in [(0, 0, 0.78, 1.5), (0.9, 0.3, 0.62, 1.15), (-0.8, 0.5, 0.58, 1.1), (0.1, -0.9, 0.6, 1.15), (0.1, 0.1, 0.95, 0.95)]:
        clump(p, (x, y, z * height), r, colours)
    return p.done(80)


def clump(p, at, r, colours, squash=0.85, subdiv=2):
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1)
    ids = {}
    for v in bm.verts:
        k = r * p.rng.uniform(0.86, 1.12)
        lift = v.co.z * 0.5 + 0.5
        ids[v.index] = p.vert((at[0] + v.co.x * k, at[1] + v.co.y * k, at[2] + v.co.z * k * squash), mix(colours[0], colours[1], lift * 0.8 + p.rng.uniform(0, 0.2)), 0.5)
    for f in bm.faces:
        p.face(*[ids[v.index] for v in f.verts])
    bm.free()


def palm(seed, height, lean, fronds):
    p = Plant(seed)
    pts = [(lean * (i / 7) ** 1.8, 0, -0.4 + (height + 0.4) * i / 7) for i in range(8)]
    trunk(p, pts, 0.34, 0.19, (0.33, 0.24, 0.15), (0.5, 0.4, 0.28), 7, 0.25)
    top = Vector(pts[-1])
    for k in range(4):
        a = k * TAU / 4 + 0.4
        clump(p, (top.x + math.cos(a) * 0.3, math.sin(a) * 0.3, top.z - 0.28), 0.24, ((0.2, 0.12, 0.05), (0.42, 0.27, 0.12)), 1.0, 1)
    for k in range(fronds):
        a = k * TAU / fronds + p.rng.uniform(-0.15, 0.15)
        long, up = p.rng.uniform(3.6, 4.4), p.rng.uniform(0.5, 1.15)
        d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0))
        spine, left, right = [], [], []
        for i in range(9):
            t = i / 8
            c = top + d * long * t * (1 - 0.18 * t) + Vector((0, 0, up * math.sin(t * 2.0) * 1.5 - 3.0 * t ** 2.4))
            w = 0.95 * math.sin(min(1, t * 1.15 + 0.1) * math.pi) ** 0.7 * (1.0 if i % 2 else 0.62)
            col = mix((0.2, 0.45, 0.12), (0.55, 0.8, 0.25), t * 0.75 + 0.1)
            sway = 0.25 + 0.75 * t
            spine.append(p.vert(c, mix(col, (0.55, 0.65, 0.25), 0.3), sway))
            left.append(p.vert(c + s * w - Vector((0, 0, w * 0.42)) + d * w * 0.35, col, sway))
            right.append(p.vert(c - s * w - Vector((0, 0, w * 0.42)) + d * w * 0.35, col, sway))
        for i in range(8):
            p.face(spine[i], left[i], left[i + 1], spine[i + 1])
            p.face(right[i], spine[i], spine[i + 1], right[i + 1])
    return p.done(70)


def rock(seed, colours, squash=0.75, rough=0.35, subdiv=2, angle=28):
    p = Plant(seed)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=1)
    # Slice flat faces off a ball: that's what makes it read as stone.
    cuts = []
    for _ in range(9):
        n = Vector((p.rng.gauss(0, 1), p.rng.gauss(0, 1), p.rng.gauss(0.2, 0.8))).normalized()
        cuts.append((n, p.rng.uniform(1 - rough, 0.95)))
    for v in bm.verts:
        for n, d in cuts:
            over = v.co.dot(n) - d
            if over > 0:
                v.co -= n * over
        v.co.z = v.co.z * squash + 0.18
    for v in bm.verts:
        p.vert(v.co, mix(colours[0], colours[1], min(1, max(0, v.co.z * 0.7 + 0.35 + p.rng.uniform(-0.1, 0.1)))))
    for f in bm.faces:
        p.face(*[v.index for v in f.verts])
    bm.free()
    return p.done(angle)


def tuft(seed, blades, height, low, high):
    p = Plant(seed)
    for k in range(blades):
        a = k * TAU / blades + p.rng.uniform(-0.4, 0.4)
        d, s = Vector((math.cos(a), math.sin(a), 0)), Vector((-math.sin(a), math.cos(a), 0)) * 0.05
        h = height * p.rng.uniform(0.65, 1.1)
        out = p.rng.uniform(0.12, 0.34)
        at = d * p.rng.uniform(0.02, 0.16)
        a0, a1 = p.vert(at - s, low, 0), p.vert(at + s, low, 0)
        b0, b1 = p.vert(at + d * out * 0.4 - s * 0.8 + Vector((0, 0, h * 0.6)), mix(low, high, 0.6), 0.45), p.vert(at + d * out * 0.4 + s * 0.8 + Vector((0, 0, h * 0.6)), mix(low, high, 0.6), 0.45)
        tip = p.vert(at + d * out + Vector((0, 0, h)), high, 1.0)
        p.face(a0, a1, b1, b0)
        p.face(b0, b1, tip)
    return p.done(180)


def flowers(seed):
    p = Plant(seed)
    for k in range(5):
        a = p.rng.random() * TAU
        r = p.rng.uniform(0.05, 0.42)
        x, y, h = math.cos(a) * r, math.sin(a) * r, p.rng.uniform(0.26, 0.5)
        g0, g1 = (0.12, 0.26, 0.06), (0.25, 0.45, 0.12)
        p.face(p.vert((x - 0.025, y, 0), g0), p.vert((x + 0.025, y, 0), g0), p.vert((x, y, h), g1, 0.8))
        # White petals: the shader tints each clump its own colour (alpha stays under 1).
        mid = p.vert((x, y, h + 0.03), (0.98, 0.78, 0.18), 0.8)
        rim = [p.vert((x + math.cos(i * TAU / 6) * 0.11, y + math.sin(i * TAU / 6) * 0.11, h + (0.05 if i % 2 else 0.0)), (1, 1, 1), 0.8) for i in range(6)]
        for i in range(6):
            p.face(mid, rim[i], rim[(i + 1) % 6])
    return p.done(180)


def cactus(seed):
    """A saguaro: ribbed columns, the arms leaving low and turning up."""
    p = Plant(seed)
    ribs = 11
    dark, light = (0.07, 0.13, 0.05), (0.27, 0.36, 0.15)

    def column(pts, radii):
        rows = []
        for i, c in enumerate(pts):
            d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
            a = d.cross(Vector((0.13, 1, 0.02))).normalized()
            b = d.cross(a)
            row = []
            for k in range(ribs * 2):
                t = k * math.pi / ribs
                out = radii[i] * (1.0 if k % 2 else 0.8)
                row.append(p.vert(c + (a * math.cos(t) + b * math.sin(t)) * out, mix(dark, light, (0.85 if k % 2 else 0.05) + p.rng.uniform(-0.1, 0.1)), 0))
            rows.append(row)
        for q, w in zip(rows[:-1], rows[1:]):
            for k in range(ribs * 2):
                j = (k + 1) % (ribs * 2)
                p.face(q[k], q[j], w[j], w[k])
        tip = p.vert(pts[-1] + d * radii[-1] * 0.5, light, 0)
        for k in range(ribs * 2):
            p.face(rows[-1][k], rows[-1][(k + 1) % (ribs * 2)], tip)

    column([Vector((0.05 * math.sin(z), 0, z)) for z in (-0.4, 0.6, 2.0, 3.6, 5.0, 5.7, 6.0, 6.15)], (0.36, 0.38, 0.44, 0.45, 0.4, 0.32, 0.2, 0.08))
    for way, low, long, tall in ((0.3, 2.3, 1.15, 2.4), (3.3, 3.0, 1.0, 1.5), (1.9, 2.7, 0.9, 1.1)):
        d = Vector((math.cos(way), math.sin(way), 0))
        up = Vector((0, 0, 1))
        base = up * low
        pts = [base + d * 0.25, base + d * long * 0.65 + up * 0.02, base + d * long * 0.95 + up * 0.22, base + d * long * 1.05 + up * 0.6, base + d * long * 1.05 + up * (0.6 + tall * 0.6), base + d * long * 1.05 + up * (0.6 + tall * 0.9), base + d * long * 1.05 + up * (0.6 + tall)]
        column(pts, (0.2, 0.25, 0.27, 0.28, 0.29, 0.2, 0.08))
    return p.done(75)


NATURE = {
    "pine_a": lambda: pine(1, 8.6, 2.1, 6, (0.035, 0.11, 0.05), (0.2, 0.36, 0.13)),
    "pine_b": lambda: pine(5, 6.6, 1.9, 5, (0.045, 0.13, 0.045), (0.27, 0.42, 0.14)),
    "birch": lambda: blob_tree(3, 6.6, ((0.28, 0.26, 0.04), (0.82, 0.66, 0.14)), (0.55, 0.52, 0.46), (0.85, 0.83, 0.78)),
    "bush": lambda: (lambda p: ([clump(p, a, r, ((0.05, 0.17, 0.05), (0.3, 0.5, 0.14)), 0.8, 2) for a, r in (((0, 0, 0.45), 0.8), ((0.6, 0.2, 0.3), 0.55), ((-0.5, 0.35, 0.35), 0.6))], p.done(80))[1])(Plant(8)),
    "palm_a": lambda: palm(2, 7.4, 1.9, 10),
    "palm_b": lambda: palm(9, 5.8, 0.7, 9),
    "rock_a": lambda: rock(4, ((0.2, 0.19, 0.18), (0.52, 0.5, 0.46))),
    "rock_b": lambda: rock(6, ((0.24, 0.2, 0.16), (0.62, 0.55, 0.45)), 0.9),
    "cactus": lambda: cactus(6),
    "tuft": lambda: tuft(3, 7, 0.62, (0.1, 0.2, 0.05), (0.5, 0.66, 0.24)),
    "flowers": lambda: flowers(4),
}


# --- the toys (sizes from sim/toys.gd) ----------------------------------------------------------

def windmill():
    gate = 2.7
    for s in (-1, 1):
        y = s * (gate + 1.45)
        box((9.2, 2.9, 5.2), (0, y, 2.6), "Stone", 0.18)
        for x in (-4.65, 4.65):
            box((0.5, 3.2, 0.5), (x, y, 5.0), "StoneDark", 0.08)
            box((0.45, 0.5, 5.0), (x, s * (gate + 0.2), 2.5), "WoodDark", 0.06)
    for x in (-4.65, 4.65):
        box((0.5, 6.2, 0.6), (x, 0, 5.25), "WoodDark", 0.08)
    box((9.6, 9.2, 0.7), (0, 0, 5.5), "WoodDark", 0.1)
    cyl(5.0, 9.4, (0, 0, 10.4), "Plaster", verts=8, r2=3.7, bevel=0.12, rot=(0, 0, math.pi / 8))
    for z, r in ((6.3, 5.02), (14.9, 3.95)):
        cyl(r, 0.5, (0, 0, z), "WoodDark", verts=8, bevel=0.08, rot=(0, 0, math.pi / 8))
    cyl(4.5, 4.0, (0, 0, 17.0), "Roof", verts=8, r2=0.5, bevel=0.1, rot=(0, 0, math.pi / 8))
    ball(0.5, (0, 0, 19.2), "Brass", subdiv=2)
    # Windows and a little gallery.
    for a in range(8):
        t = a * TAU / 8
        if a in (0, 2, 4, 6):
            for z in (8.6, 12.6):
                r = 4.62 - (z - 5.7) * 0.138
                if a == 4 and z < 12:
                    continue
                w = spin([box((0.25, 1.2, 1.7), (r, 0, z), "WoodDark", 0.05), box((0.28, 0.85, 1.3), (r + 0.03, 0, z), "Window", 0.03)], Matrix.Rotation(t, 4, "Z"))
    cyl(5.9, 0.25, (0, 0, 6.8), "Wood", verts=24, bevel=0.05)
    for k in range(16):
        t = (k + 0.5) * TAU / 16
        cyl(0.09, 1.1, (math.cos(t) * 5.7, math.sin(t) * 5.7, 7.4), "WoodDark", verts=6)
    tube([(math.cos(k * TAU / 32) * 5.7, math.sin(k * TAU / 32) * 5.7, 7.95) for k in range(33)], 0.09, "WoodDark", 6)
    cyl(0.4, 4.0, (-4.6, 0, 10.2), "WoodDark", "X")


def mill_sails():
    cyl(0.75, 0.9, (0, 0, 0), "Brass", "X", bevel=0.1)
    for k in range(4):
        parts = [box((0.28, 0.34, 9.4), (0, 0, 4.8), "WoodDark", 0.04)]
        parts.append(box((0.1, 1.6, 7.6), (0.06, 0.9, 5.6), "Canvas" if k % 2 else "CanvasRed", 0.02))
        for z in range(7):
            parts.append(box((0.16, 2.0, 0.12), (-0.02, 0.75, 1.9 + z * 1.25), "Wood", 0.02))
        parts.append(box((0.16, 0.12, 7.7), (-0.02, 1.7, 5.6), "Wood", 0.02))
        spin(parts, Matrix.Rotation(k * math.pi / 2, 4, "X"))


def bridge():
    length = 62.0
    n = 76
    rng = random.Random(5)
    for i in range(n):
        x = -length / 2 + (i + 0.5) * length / n
        box((length / n - 0.07, 8.4, 0.3), (x, 0, -0.1 + rng.uniform(-0.015, 0.015)), "Wood" if rng.random() < 0.72 else "WoodDark", 0.03)
    for s in (-1, 1):
        box((length, 0.5, 0.8), (0, s * 3.4, -0.65), "WoodDark", 0.05)
        for i in range(17):
            box((0.34, 0.34, 1.6), (-length / 2 + i * length / 16, s * 4.3, 0.55), "WoodDark", 0.05)
        for z in (0.55, 1.2):
            box((length, 0.14, 0.2), (0, s * 4.3, z), "Wood", 0.03)
    for x in (-19, -6.5, 6.5, 19):   # trestles down to the river
        deep = 34 if abs(x) < 10 else 26
        for s in (-1, 1):
            tube([(x, s * 3.0, -0.8), (x, s * 5.6, -deep)], 0.36, "WoodDark", 8)
        for k in range(4):
            z = -3.5 - k * 6.5
            w = 3.1 + 2.6 * (-z / deep)
            box((0.3, w * 2, 0.35), (x, 0, z), "Wood", 0.04)
            tube([(x + 0.2, -w, z), (x + 0.2, w + 0.4, z - 6.0)], 0.13, "Wood", 6)


def cannon():
    cyl(3.7, 0.5, (0, 0, 0.12), "StoneDark", verts=32, bevel=0.1)
    cyl(2.6, 0.2, (0, 0, 0.42), "Trim", verts=32)
    for k in range(12):
        a = k * TAU / 12
        ball(0.2, (math.cos(a) * 3.2, math.sin(a) * 3.2, 0.42), "Brass", subdiv=1)
    for s in (-1, 1):
        prism([(-2.4, 0.4), (2.6, 0.4), (1.6, 2.2), (0.9, 4.4), (-0.9, 4.4), (-1.5, 2.4)], s * 1.9 - 0.25, s * 1.9 + 0.25, "Red", 0.08)
        cyl(0.55, 0.3, (0, s * 2.25, 4.0), "Brass", "Y", bevel=0.06)
        for x in (-1.7, 1.9):
            cyl(0.85, 0.35, (x, s * 2.4, 0.95), "WoodDark", "Y", bevel=0.06)
            cyl(0.3, 0.45, (x, s * 2.45, 0.95), "Brass", "Y")


def cannon_barrel():
    cyl(1.5, 7.4, (1.6, 0, 0), "Iron", "X", 28, 1.15, 0.05)
    cyl(1.5, 1.4, (-2.6, 0, 0), "Iron", "X", 28, 1.5, 0.3)
    ball(0.5, (-3.6, 0, 0), "Brass", subdiv=2)
    cyl(1.38, 0.7, (5.3, 0, 0), "Brass", "X", 28, 1.38, 0.12)
    for x in (-1.6, 1.0, 3.2):
        cyl(1.62 - (x + 2) * 0.05, 0.35, (x, 0, 0), "Brass", "X", 28, None, 0.08)
    cyl(1.0, 0.1, (5.68, 0, 0), "Trim", "X", 24)


def drum():
    cyl(6.2, 4.0, (0, 0, 0.1), "Red", verts=48, r2=6.2, bevel=0.15)
    for z in (-1.0, 0.3, 1.7):
        cyl(6.35, 0.35, (0, 0, z), "Brass", verts=48, bevel=0.1)
    cyl(6.0, 0.25, (0, 0, 2.08), "Skin", verts=48, bevel=0.06)
    cyl(3.2, 0.06, (0, 0, 2.21), "SkinMark", verts=48)
    cyl(2.5, 0.07, (0, 0, 2.22), "Skin", verts=48)
    for k in range(16):
        a, b, c = k * TAU / 16, (k + 0.5) * TAU / 16, (k + 1) * TAU / 16
        tube([(math.cos(a) * 6.4, math.sin(a) * 6.4, 1.6), (math.cos(b) * 6.4, math.sin(b) * 6.4, -0.9), (math.cos(c) * 6.4, math.sin(c) * 6.4, 1.6)], 0.07, "Canvas", 6)


def lighthouse():
    cyl(4.6, 2.0, (0, 0, 0.6), "StoneDark", verts=32, bevel=0.2, r2=4.0)
    n = 6
    for i in range(n):
        r0, r1 = 3.1 - i * 0.2, 3.1 - (i + 1) * 0.2
        cyl(r0, 3.0, (0, 0, 3.0 + i * 3.0), "Red" if i % 2 else "Plaster", verts=36, r2=r1)
    cyl(2.9, 0.4, (0, 0, 19.6), "StoneDark", verts=36, bevel=0.1)
    for k in range(14):
        a = k * TAU / 14
        cyl(0.06, 1.1, (math.cos(a) * 2.7, math.sin(a) * 2.7, 20.3), "Iron", verts=6)
    tube([(math.cos(k * TAU / 28) * 2.7, math.sin(k * TAU / 28) * 2.7, 20.85) for k in range(29)], 0.07, "Iron", 6)
    cyl(1.4, 2.4, (0, 0, 21.0), "Lamp", verts=16)
    for k in range(8):
        a = k * TAU / 8
        cyl(0.08, 2.4, (math.cos(a) * 1.5, math.sin(a) * 1.5, 21.0), "Iron", verts=6)
    cyl(2.0, 1.6, (0, 0, 23.0), "Red", verts=32, r2=0.15, bevel=0.05)
    ball(0.25, (0, 0, 24.0), "Brass", subdiv=2)
    box((0.4, 1.5, 2.6), (3.0, 0, 2.8), "WoodDark", 0.1)
    for z in (8, 14):
        box((0.4, 0.8, 1.3), (2.95 - (z - 1.5) * 0.066, 0, z), "Window", 0.08)


def ramp():
    n, rise, long = 26, 3.6, 13.0
    tilt = -math.atan2(rise, long)
    for i in range(n):
        x = -long / 2 + (i + 0.5) * long / n
        z = rise * (i + 0.5) / n
        box((long / n * 0.92, 8.6, 0.3), (x, 0, z - 0.14), "Wood" if i % 2 else "WoodDark", 0.03, (0, tilt, 0))
    for s in (-1, 1):
        prism([(-long / 2, -0.8), (long / 2, -0.8), (long / 2, rise + 0.05), (-long / 2, 0.05)], s * 4.5 - 0.15, s * 4.5 + 0.15, "Iron", 0.04)
        tube([(-long / 2, s * 4.5, 0.25), (long / 2, s * 4.5, rise + 0.25)], 0.16, "Red", 8)
    box((0.3, 8.8, rise + 0.8), (long / 2 - 0.2, 0, rise / 2 - 0.45), "Iron", 0.05)


def boost():
    box((9.0, 5.2, 0.12), (0, 0, 0.02), "WoodDark", 0.04)
    for k in range(3):
        x = -2.9 + k * 2.6
        prism([(x, 0.09), (x + 1.0, 0.09), (x + 1.0, 0.13), (x, 0.13)], -0.01, 0.01, "Paint", 0)
        for s in (-1, 1):
            bm = bmesh.new()
            pts = [(x + 1.6, 0), (x + 2.5, 0), (x + 0.9, s * 2.1), (x, s * 2.1)]
            vs = [bm.verts.new((a, b, 0.11)) for a, b in (pts if s > 0 else pts[::-1])]
            bm.faces.new(vs)
            add("chevron", bm, "Paint")


# --- scenery -------------------------------------------------------------------------------------

def chalet():
    box((9, 7, 3.0), (0, 0, 1.0), "Stone", 0.12)
    box((8.6, 6.8, 3.0), (0, 0, 4.0), "Wood", 0.08)
    prism([(-4.4, 5.4), (4.4, 5.4), (0, 9.2)], -3.4, 3.4, "Wood", 0.05)
    for s in (-1, 1):
        a = math.atan2(3.8, 4.4)
        box((7.6, 9.4, 0.35), (s * 2.7, 0, 7.35), "Roof", 0.08, (0, s * a, 0))
        box((7.4, 9.2, 0.25), (s * 2.7 + s * 0.12, 0, 7.6), "Snow", 0.1, (0, s * a, 0))
    for x in (-2.4, 2.4):
        for s in (-1, 1):
            box((1.4, 0.2, 1.4), (x, s * 3.45, 4.2), "WindowLit", 0.05)
            box((1.8, 0.5, 0.35), (x, s * 3.65, 3.3), "FlowerBox", 0.08)
    box((1.4, 0.2, 2.4), (0, -3.55, 1.4), "WoodDark", 0.05)
    box((9.4, 1.5, 0.2), (0, -4.0, 2.7), "WoodDark", 0.04)
    box((9.4, 0.12, 0.9), (0, -4.7, 3.2), "Wood", 0.03)
    box((1.1, 1.1, 2.6), (-2.3, 1.4, 8.9), "StoneDark", 0.08)


def hut():
    for x in (-2.6, 2.6):
        for y in (-2.6, 2.6):
            cyl(0.18, 4.4, (x, y, 1.2), "WoodDark", verts=8)
    box((6.4, 6.4, 0.3), (0, 0, 0.9), "Wood", 0.05)
    box((4.6, 4.6, 2.4), (0, 0, 2.2), "Wood", 0.05)
    box((0.2, 1.3, 1.9), (2.35, 0, 2.0), "WoodDark", 0.03)
    for i, (r, z) in enumerate(((5.0, 3.5), (3.9, 4.5), (2.6, 5.6))):
        cyl(r, 1.5, (0, 0, z + 0.4), "Thatch", verts=12, r2=r * 0.55, bevel=0.06, rot=(0, 0, i * 0.3))


def sailboat():
    bm = bmesh.new()
    rings = []
    for i in range(9):
        t = i / 8
        x = -3.6 + 7.6 * t
        w = 1.3 * math.sin(min(1, 0.35 + t * 0.95) * math.pi) ** 0.6 if t < 1 else 0.03
        k = -0.7 + 0.5 * t ** 3
        rings.append([bm.verts.new(c) for c in ((x, -w, 0.75 + 0.4 * t * t), (x, -w * 0.75, -0.1), (x, 0, k), (x, w * 0.75, -0.1), (x, w, 0.75 + 0.4 * t * t))])
    for a, b in zip(rings[:-1], rings[1:]):
        for i in range(4):
            bm.faces.new((a[i], a[i + 1], b[i + 1], b[i]))
        bm.faces.new((a[4], a[0], b[0], b[4]))
    bm.faces.new(rings[0])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    add("hull", bm, "White", angle=35)
    box((2.2, 1.3, 0.6), (-0.6, 0, 1.2), "Wood", 0.12)
    cyl(0.08, 8.6, (0.7, 0, 5.0), "Wood", verts=8)
    for pts, m in (([(0.55, 1.6), (-3.2, 1.7), (0.55, 8.9)], "Canvas"), ([(0.9, 1.5), (3.8, 1.3), (0.9, 7.6)], "CanvasRed")):
        bm = bmesh.new()
        n = 7
        grid = {}
        a, b, c = [Vector((x, 0, z)) for x, z in pts]
        for i in range(n + 1):
            for j in range(n + 1 - i):
                u, v = i / n, j / n
                q = a + (b - a) * u + (c - a) * v
                q.y = 0.9 * math.sin(math.pi * u) * (1 - v)
                grid[i, j] = bm.verts.new(q)
        for i in range(n):
            for j in range(n - i):
                bm.faces.new((grid[i, j], grid[i + 1, j], grid[i, j + 1]))
                if i + j < n - 1:
                    bm.faces.new((grid[i + 1, j], grid[i + 1, j + 1], grid[i, j + 1]))
        add("sail", bm, m, angle=180)


def flag():
    cyl(0.07, 7.6, (0, 0, 3.8), "White", verts=10)
    ball(0.16, (0, 0, 7.65), "Brass", subdiv=2)


def arch():
    """A natural arch. The middle line and thickness are sim/toys.gd's arch_at and arch_thick."""
    from mathutils import noise
    reach, top, deep = 23.0, 38.0, 4.6
    n, sides = 72, 36
    bm = bmesh.new()
    rings = []
    for i in range(-6, n + 7):
        t = min(1.0, max(0.0, i / n))
        sink = max(0, -i, i - n) * 2.0
        def mid(t):
            return Vector((0, -math.cos(t * math.pi) * reach, max(0.0, math.sin(t * math.pi)) ** 0.8 * top))
        c = mid(t)
        d = (mid(min(1, t + 0.01)) - mid(max(0, t - 0.01))).normalized() if 0 < i < n else Vector((0, 0, 1 if i <= 0 else -1))
        c.z -= sink
        thick = 6.4 + (4.2 - 6.4) * math.sin(t * math.pi) + sink * 0.12
        across = d.cross(Vector((1, 0, 0))).normalized()
        ring = []
        for k in range(sides):
            a = k * TAU / sides
            ca, sa = math.cos(a), math.sin(a)
            boxy = 1 / (abs(ca) ** 3.2 + abs(sa) ** 3.2) ** (1 / 3.2)
            v = c + Vector((1, 0, 0)) * ca * boxy * (deep + 0.4 + sink * 0.1) + across * sa * boxy * thick
            q = v * 0.11
            push = noise.fractal(q, 1.0, 2.1, 5) * 1.0 + 0.45 * math.sin(v.z * 1.15 + noise.noise(q) * 2) * abs(d.z)
            ring.append(bm.verts.new(v + (v - c).normalized() * push))
        rings.append(ring)
    for q, w in zip(rings[:-1], rings[1:]):
        for k in range(sides):
            bm.faces.new((q[k], q[(k + 1) % sides], w[(k + 1) % sides], w[k]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    add("arch", bm, "Stone", angle=50)


def cart():
    """A runaway ore cart, as big as a van."""
    prism([(-2.7, 1.5), (2.7, 1.5), (3.3, 3.4), (-3.3, 3.4)], -1.75, 1.75, "Rust", 0.12)
    for x, z in ((0, 1.6), (0, 3.35)):
        box((5.6 if z < 2 else 6.8, 3.9, 0.28), (x, 0, z), "Iron", 0.05)
    for x in (-1.6, 0, 1.6):
        for s in (-1, 1):
            box((0.24, 0.16, 1.9), (x, s * 1.85, 2.45), "Iron", 0.04)
    box((5.4, 1.6, 0.5), (0, 0, 1.15), "WoodDark", 0.08)
    for x in (-1.7, 1.7):
        cyl(0.12, 3.6, (x, 0, 0.85), "Iron", "Y", 8)
        for s in (-1, 1):
            cyl(0.85, 0.3, (x, s * 1.62, 0.85), "Iron", "Y", 24, None, 0.06)
            cyl(0.3, 0.42, (x, s * 1.62, 0.85), "Rust", "Y", 12, None, 0.04)
    rng = random.Random(4)
    for _ in range(26):
        r = rng.uniform(0.45, 0.8)
        ball(r, (rng.uniform(-2.5, 2.5), rng.uniform(-1.2, 1.2), 3.35 + rng.uniform(-0.1, 0.35)), "StoneDark" if rng.random() < 0.7 else "Brass", (1, 0.9, 0.8), 1)


def track():
    """The cart's rails, lying across the fairway (along Y)."""
    for k in range(-13, 14):
        box((4.4, 0.7, 0.26), (0, k * 1.15, 0.04), "WoodDark", 0.05, (0, 0, 0.02 * ((k * 7) % 5 - 2)))
    for s in (-1, 1):
        box((0.2, 32.0, 0.22), (s * 1.62, 0, 0.26), "Rust", 0.04)
    for s in (-1, 1):
        box((4.6, 0.7, 1.7), (0, s * 16.0, 0.75), "Wood", 0.1)
        box((4.8, 0.2, 0.4), (0, s * 15.6, 1.2), "Paint", 0.04)


def adobe():
    box((9.0, 7.0, 4.6), (0, 0, 1.6), "Adobe", 0.45)
    box((5.2, 5.0, 3.6), (-1.4, 0.4, 5.0), "Adobe", 0.4)
    box((8.0, 6.0, 0.3), (0, 0, 3.7), "WoodDark", 0.05)
    for x in (-3.4, -1.7, 0, 1.7, 3.4):
        cyl(0.17, 8.4, (x, 0, 3.15), "WoodDark", "Y", 8)
    for x in (-3.2, -1.4, 0.4):
        cyl(0.15, 6.2, (x, 0.4, 6.2), "WoodDark", "Y", 8)
    box((1.5, 0.3, 2.7), (1.6, -3.5, 1.2), "WoodDark", 0.05)
    for x in (-2.4, 3.6):
        box((1.1, 0.3, 1.1), (x, -3.48, 2.1), "WindowLit", 0.05)
        box((1.4, 0.34, 0.2), (x, -3.5, 1.45), "WoodDark", 0.03)
    box((0.3, 1.1, 1.0), (1.25, 0.4, 5.2), "WindowLit", 0.05)
    for k in range(9):
        box((0.12, 0.7, 0.1), (3.0, -4.0, 0.2 + k * 0.45), "Wood", 0.02)
    for s in (-0.35, 0.35):
        tube([(3.0, -4.0 + s, -0.2), (3.0, -3.7 + s, 4.6)], 0.07, "Wood", 6)


def windpump():
    """A farm windpump on its lattice tower, with a tank."""
    top = 11.0
    legs = [(sx * 1.9, sy * 1.9) for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1))]
    for x, y in legs:
        tube([(x, y, -0.4), (x * 0.12, y * 0.12, top)], 0.1, "Iron", 6)
    for k in range(4):
        z0, z1 = k * 2.6, (k + 1) * 2.6
        a, b = 1 - 0.88 * z0 / top, 1 - 0.88 * z1 / top
        for i in range(4):
            p, q = legs[i], legs[(i + 1) % 4]
            tube([(p[0] * a, p[1] * a, z0), (q[0] * b, q[1] * b, z1)], 0.05, "Iron", 5)
            tube([(p[0] * b, p[1] * b, z1), (q[0] * b, q[1] * b, z1)], 0.05, "Iron", 5)
    cyl(0.3, 1.2, (0.3, 0, top + 0.2), "Rust", "X", 12)
    for k in range(18):
        a = k * TAU / 18
        box((0.05, 0.42, 1.7), (1.0, math.cos(a) * 1.6, top + 0.2 + math.sin(a) * 1.6), "White", 0.01, (a - math.pi / 2, 0, 0))
    for r in (0.8, 2.3):
        tube([(1.0, math.cos(i * TAU / 32) * r, top + 0.2 + math.sin(i * TAU / 32) * r) for i in range(33)], 0.05, "Iron", 5)
    tube([(0, 0, top + 0.2), (-2.6, 0, top + 0.2)], 0.07, "Iron", 6)
    box((1.6, 0.06, 1.3), (-3.1, 0, top + 0.3), "Red", 0.02)
    cyl(2.4, 1.6, (4.6, 0, 0.6), "Rust", verts=28, bevel=0.06)
    cyl(2.2, 0.1, (4.6, 0, 1.38), "Glass", verts=28)


def gate():
    """A temple gateway the jungle has half forgotten. The doorway is sim/toys.gd's GATE_HALF."""
    rng = random.Random(8)
    for s in (-1, 1):
        y = s * 7.2
        box((6.6, 6.6, 1.6), (0, y, 0.2), "Stone", 0.12)
        box((5.8, 5.8, 7.0), (0, y, -3.6), "Stone", 0.12)      # down to the slope beside the fairway
        for k in range(5):
            wide = 5.2 - 0.12 * k
            box((wide, wide, 1.86), (rng.uniform(-0.05, 0.05), y + rng.uniform(-0.05, 0.05), 1.9 + k * 1.86), "Stone", 0.1, (0, 0, rng.uniform(-0.015, 0.015)))
        for x in (-1, 1):                                     # half-columns front and back
            for dy in (-1.55, 1.55):
                cyl(0.42, 9.0, (x * 2.62, y + dy, 5.4), "Stone", verts=14, bevel=0.03)
        box((6.0, 6.0, 0.7), (0, y, 11.2), "Stone", 0.1)
        for k in range(4):                                    # a stepped tower on each pier
            w = 4.9 - k * 1.05
            box((w, w, 1.25), (0, y, 12.1 + 0.9 + k * 1.25), "Stone", 0.12, (0, 0, rng.uniform(-0.02, 0.02)))
        ball(0.75, (0, y, 18.4), "Stone", (1, 1, 1.25), 2)
    box((5.4, 13.0, 1.7), (0, 0, 10.9), "Stone", 0.12)
    box((6.0, 9.4, 0.6), (0, 0, 12.0), "Stone", 0.1)
    for k in range(3):
        box((4.6 - k * 0.9, 7.8 - k * 2.2, 1.2), (0, 0, 12.9 + k * 1.2), "Stone", 0.12)
    for x in (-1, 1):                                         # a worn face over each side of the door
        ball(1.7, (x * 2.3, 0, 13.6), "Stone", (0.55, 1.0, 1.15), 3)
        ball(0.32, (x * 3.15, 0, 13.4), "Stone", (1, 0.7, 1.3), 2)
        for dy in (-0.6, 0.6):
            ball(0.24, (x * 3.05, dy, 13.95), "StoneDark", (0.6, 1.4, 0.6), 2)
        box((0.4, 1.3, 0.26), (x * 3.0, 0, 12.75), "StoneDark", 0.05)
    for _ in range(9):                                        # what has fallen off it
        s = rng.choice((-1, 1))
        box((rng.uniform(0.8, 1.9), rng.uniform(0.8, 1.7), rng.uniform(0.6, 1.1)), (rng.uniform(-6, 6), s * rng.uniform(10.5, 13.5), 0.2), "Stone", 0.12, (rng.uniform(-0.3, 0.3), rng.uniform(-0.3, 0.3), rng.uniform(0, 3)))


RIBS, RIB_GAP, RIB_WIDE, RIB_TALL = 6, 6.2, 7.6, 11.0        # as in sim/toys.gd


def ribs():
    """The ribs of something that walked here before there was sand."""
    rng = random.Random(3)
    def at(k, t):
        grow = 1 - 0.09 * abs(k - 2)
        return Vector(((k - (RIBS - 1) / 2) * RIB_GAP, -math.cos(t * math.pi) * RIB_WIDE * grow, max(0.0, math.sin(t * math.pi)) ** 0.75 * RIB_TALL * grow - 0.4))
    for k in range(RIBS):
        for side in (0, 1):
            pts = []
            for i in range(19):
                t = 0.5 * i / 18
                p = at(k, t if side == 0 else 1 - t)
                p.x += 0.9 * math.sin(t * math.pi) - 0.45
                pts.append(p)
            pts[0].z -= 1.2
            end = 17 if (k, side) != (4, 1) else 9            # one of them has snapped
            tube(pts[:end + 2], 0.34, "Bone", 10, 0.62 if end > 10 else 0.5)
    for k in range(-1, RIBS * 2 + 3):                         # the backbone along the top
        x = (k / 2 - (RIBS - 1) / 2) * RIB_GAP
        drop = 0.09 * RIB_TALL * abs(k / 2 - 2) + (0.35 * max(0, k - RIBS * 2 + 1) ** 1.5)
        z = RIB_TALL - 0.4 - drop
        cyl(0.8, 2.1, (x, 0, z), "Bone", "X", 12, 0.72, 0.18)
        box((0.5, 0.3, 1.9), (x - 0.3, 0, z + 1.1), "Bone", 0.12, (0, -0.4, 0), 0.6)
        for s in (-1, 1):
            box((0.55, 1.5, 0.35), (x, s * 1.0, z + 0.25), "Bone", 0.1, (s * 0.35, 0, 0))


def skull():
    """The rest of it, half buried."""
    ball(3.6, (0, 0, 2.2), "Bone", (1.25, 0.85, 0.8), 4)
    ball(2.5, (4.6, 0, 1.2), "Bone", (1.7, 0.72, 0.62), 4)
    for s in (-1, 1):
        ball(1.05, (1.9, s * 2.35, 3.1), "Trim", (1.1, 0.75, 1.0), 3)
        ball(0.36, (8.0, s * 0.65, 2.0), "Trim", (1.2, 0.8, 0.8), 2)
        tube([(0.4, s * 2.4, 4.6), (-1.8, s * 3.6, 6.6), (-4.6, s * 3.9, 7.4), (-7.2, s * 3.2, 7.0)], 0.75, "Bone", 12, 0.12)
        for k in range(7):
            tube([(3.0 + k * 0.8, s * (1.75 - k * 0.08), 0.9), (3.1 + k * 0.8, s * (1.8 - k * 0.08), -0.5)], 0.24, "Bone", 7, 0.06)
    tube([(5.2, 0, 2.4), (5.7, 0, 4.2), (5.2, 0, 5.8)], 0.7, "Bone", 12, 0.08)


def hull(stations, material):
    """Lofts a ship's side through [(y, half beam, keel z, deck z)]."""
    bm = bmesh.new()
    rings = []
    for y, w, keel, deck in stations:
        ring = []
        for i in range(13):
            a = -1 + 2 * i / 12
            side = math.copysign(abs(a) ** 0.55, a)
            z = keel + (deck - keel) * abs(a) ** 2.6
            ring.append(bm.verts.new((side * w, y, z)))
        rings.append(ring)
    for q, r in zip(rings[:-1], rings[1:]):
        for i in range(12):
            bm.faces.new((q[i], q[i + 1], r[i + 1], r[i]))
        bm.faces.new((q[12], q[0], r[0], r[12]))              # the deck
    bm.faces.new(rings[0])
    bm.faces.new(rings[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return add("hull", bm, material, angle=35)


def wreck():
    """A coaster that ran out of sea, broken in two. The break is sim/toys.gd's WRECK_GAP."""
    rng = random.Random(11)
    # The bow, to the left (+Y), nose up; the stern, to the right, sunk and leaning.
    bow = [(7.0, 5.3, -1.4, 8.6), (12, 5.3, -1.3, 8.7), (18, 5.1, -1.0, 9.1), (24, 4.3, -0.5, 9.9), (29, 2.8, 0.4, 10.9), (33, 0.7, 2.2, 12.0), (34.6, 0.12, 5.0, 12.4)]
    hull(bow, "Rust")
    stern = [(-7.0, 5.3, -1.4, 8.2), (-13, 5.3, -1.4, 8.1), (-20, 5.2, -1.3, 8.1), (-27, 4.7, -0.6, 8.5), (-32, 3.7, 1.6, 9.0), (-34, 2.6, 4.2, 9.3)]
    hull(stern, "Rust")
    for s, y0, z in ((1, 7.0, 8.6), (-1, 7.0, 8.2)):          # the torn edge: frames, decks and plating
        for x in (-4.4, -2.2, 0, 2.2, 4.4):
            tube([(x, s * (y0 + 0.5), 0.2), (x * 1.04, s * (y0 - rng.uniform(0.1, 0.9)), 4), (x, s * (y0 + 0.3), z)], 0.13, "Iron", 6)
        for h in (2.6, 5.4):
            box((9.4, rng.uniform(0.8, 1.6), 0.16), (0, s * (y0 - 0.1), h), "Iron", 0.03, (rng.uniform(-0.12, 0.12), 0.04, 0))
        for _ in range(8):
            box((rng.uniform(0.7, 1.7), 0.14, rng.uniform(0.8, 2.0)), (rng.uniform(-4.6, 4.6), s * (y0 - 0.15), rng.uniform(1, 8)), "Rust", 0.02, (rng.uniform(-0.5, 0.5), rng.uniform(-0.4, 0.4), rng.uniform(-0.3, 0.3)))
        box((9.2, 0.2, 9.0), (0, s * (y0 + 1.4), 3.6), "Trim", 0.02)
    for s in (-1, 1):                                          # rails and a rubbing strake
        for z, r in ((9.7, 0.05), (9.2, 0.04)):
            tube([(s * w * 0.97, y, d + z - 8.6) for y, w, _, d in bow[:-1]], r, "Iron", 5)
        tube([(s * (w + 0.06), y, d - 1.5) for y, w, _, d in bow[:-1]], 0.16, "Iron", 6)
        tube([(s * (w + 0.06), y, d - 1.5) for y, w, _, d in stern], 0.16, "Iron", 6)
    box((7.6, 8.4, 3.0), (0, -21, 9.6), "White", 0.12)       # the bridge house and its funnel
    box((6.4, 6.0, 2.7), (0, -21.5, 12.3), "White", 0.12)
    box((7.4, 3.2, 0.3), (0, -19.6, 13.8), "Rust", 0.05)
    for x in (-2.3, -0.8, 0.8, 2.3):
        box((1.0, 0.2, 1.1), (x, -18.45, 12.5), "Trim", 0.03)
        ball(0.36, (x, -16.75, 9.8), "Trim", (1, 0.3, 1), 2)
    cyl(1.35, 5.0, (0, -26, 12.0), "Red", verts=20, r2=1.2, bevel=0.08, rot=(0.08, 0.1, 0))
    cyl(1.38, 0.9, (0.18, -26.1, 13.6), "White", verts=20, rot=(0.08, 0.1, 0))
    tube([(0, 21, 9), (0.5, 21.4, 16), (1.4, 22, 21)], 0.26, "Iron", 8, 0.12)
    tube([(0.3, 21.2, 13), (-3.0, 15, 17.5)], 0.14, "Iron", 6, 0.08)
    tube([(1.4, 22, 21), (0, 33, 12)], 0.03, "Iron", 4)
    box((3.6, 5.0, 0.9), (0, 14, 9.0), "Iron", 0.08)
    for s in (-1, 1):
        ball(0.5, (s * 2.45, 29.5, 8.6), "Trim", (0.4, 1, 1), 2)
        tube([(s * 2.6, 29.6, 8.4), (s * 3.0, 29.7, 6.6)], 0.16, "Iron", 6)


def gondola():
    """A cable car's cabin. The origin is the middle of the cabin; the cable is 9 m above it."""
    box((3.6, 5.2, 1.7), (0, 0, -1.15), "Red", 0.22)
    box((3.4, 5.0, 1.7), (0, 0, 0.45), "Glass", 0.12)
    box((3.8, 5.4, 0.5), (0, 0, 1.55), "Red", 0.18)
    for x in (-1.7, 1.7):
        for y in (-2.5, -0.85, 0.85, 2.5):
            box((0.16, 0.16, 1.8), (x, y, 0.45), "White", 0.03)
    box((3.7, 5.3, 0.22), (0, 0, -0.35), "White", 0.05)
    tube([(0, 0, 1.6), (0, 0, 4.0), (0.9, 0, 6.6), (0.9, 0, 8.7)], 0.15, "Iron", 8)
    box((0.5, 3.2, 0.4), (0.4, 0, 8.8), "Iron", 0.06)
    for y in (-1.2, -0.4, 0.4, 1.2):
        cyl(0.3, 0.2, (0, y, 9.0), "Iron", "X", 14)


def pylon():
    """What holds the cable up: it passes over the origin, 11.7 m up."""
    for sx in (-1, 1):
        for sy in (-1, 1):
            tube([(4.6 + sx * 1.5, sy * 1.5, -7.0), (4.0 + sx * 0.35, sy * 0.35, 13.2)], 0.17, "Iron", 6)
    for k in range(7):
        z0, z1 = -6 + k * 2.7, -6 + (k + 1) * 2.7
        a, b = 1.5 - 1.15 * (z0 + 7) / 20, 1.5 - 1.15 * (z1 + 7) / 20
        for s in (-1, 1):
            tube([(4.4 + a, s * a, z0), (4.4 - b, s * b, z1)], 0.07, "Iron", 5)
            tube([(4.4 + s * a, a, z0), (4.4 + s * b, -b, z1)], 0.07, "Iron", 5)
    box((5.4, 0.7, 0.6), (1.9, 0, 13.0), "Iron", 0.08)
    for y in (-0.8, 0, 0.8):
        cyl(0.36, 0.25, (0, y, 11.4), "Iron", "X", 14)
    box((0.3, 2.4, 0.4), (0, 0, 12.1), "Iron", 0.05)
    ball(0.28, (4.0, 0, 13.6), "TailLamp", subdiv=2)


def geyser():
    """A vent in a skirt of pale mineral crust, built up a rim at a time."""
    from mathutils import noise
    bm = bmesh.new()
    rings = []
    for r, z in ((8.5, -0.5), (7.4, 0.02), (6.2, 0.1), (5.2, 0.12), (4.6, 0.24), (4.2, 0.26), (3.7, 0.05), (3.0, -0.35), (2.0, -0.9), (0.9, -1.5)):
        ring = []
        for k in range(40):
            a = k * TAU / 40
            w = 1 + 0.09 * noise.noise(Vector((math.cos(a) * 1.7, math.sin(a) * 1.7, r * 0.35))) * (1 if r > 3.8 else 0.4)
            ring.append(bm.verts.new((math.cos(a) * r * w, math.sin(a) * r * w, z + 0.05 * noise.noise(Vector((math.cos(a) * r, math.sin(a) * r, 0))))))
        rings.append(ring)
    for q, w in zip(rings[:-1], rings[1:]):
        for k in range(40):
            bm.faces.new((q[k], q[(k + 1) % 40], w[(k + 1) % 40], w[k]))
    bm.faces.new(rings[-1][::-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    add("geyser", bm, "Sinter", angle=60)
    cyl(2.1, 0.05, (0, 0, -0.75), "Spring", verts=30)


def balloon(colours=("CanvasRed", "Canvas")):
    """A hot-air balloon, twenty metres tall. The origin is the basket's floor."""
    gores, rows = 24, 16
    profile = []
    for i in range(rows + 1):
        t = i / rows
        a = t * math.pi * 0.93
        r = 8.6 * math.sin(a) ** 0.86 * (1.0 if t < 0.55 else 1 - 0.42 * ((t - 0.55) / 0.45) ** 1.5) if 0 < t else 0.05
        profile.append((max(0.05, r), 13.4 + 8.4 * math.cos(a) - (1.6 * max(0, t - 0.6) ** 1.2 * 4)))
    for c, name in enumerate(colours):
        bm = bmesh.new()
        for g in range(gores):
            if (g // 2) % len(colours) != c:
                continue
            strips = []
            for k in range(4):
                a = (g + k / 3) * TAU / gores
                swell = 1 + 0.03 * math.sin(k / 3 * math.pi)
                strips.append([bm.verts.new((math.cos(a) * r * swell, math.sin(a) * r * swell, z)) for r, z in profile])
            for p, q in zip(strips[:-1], strips[1:]):
                for i in range(rows):
                    bm.faces.new((p[i], q[i], q[i + 1], p[i + 1]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        add("gore", bm, name, angle=60)
    low_r, low_z = profile[-1]
    for k in range(8):
        a = k * TAU / 8
        tube([(math.cos(a) * low_r, math.sin(a) * low_r, low_z), (math.cos(a) * 0.95, math.sin(a) * 0.95, 1.5)], 0.03, "Iron", 4)
    box((1.9, 1.9, 1.4), (0, 0, 0.7), "Thatch", 0.18)
    box((2.05, 2.05, 0.2), (0, 0, 1.45), "WoodDark", 0.08)
    cyl(0.25, 0.7, (0, 0, 2.7), "Brass", verts=10)


def balloon_b():
    balloon(("Paint", "CanvasBlue"))


def balloon_c():
    balloon(("Canvas", "CanvasGreen", "Paint"))


BUILT = {f.__name__: f for f in (windmill, mill_sails, bridge, cannon, cannon_barrel, drum, lighthouse, cart, track, arch, ramp, boost,
                                 chalet, hut, sailboat, adobe, windpump, flag,
                                 gate, ribs, skull, wreck, gondola, pylon, geyser, balloon, balloon_b, balloon_c)}


def export(name):
    objs = [o for o in bpy.context.scene.objects if o.type == "MESH"]
    for o in objs:
        o.data.transform(o.matrix_basis)
        o.matrix_basis = Matrix()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    obj = bpy.context.view_layer.objects.active
    obj.name = name
    obj.data.name = name
    bpy.ops.export_scene.gltf(filepath=os.path.join(OUT, name + ".glb"), export_format="GLB", use_selection=True,
                              export_yup=True, export_apply=True, export_animations=False, export_texcoords=False,
                              export_vertex_color="ACTIVE", export_all_vertex_colors=False, export_materials="EXPORT")
    print("MODEL %-14s %6d triangles" % (name, sum(len(p.vertices) - 2 for p in obj.data.polygons)))


only = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
for name, make in {**NATURE, **BUILT}.items():
    if only and name not in only:
        continue
    bpy.ops.wm.read_factory_settings(use_empty=True)
    make()
    export(name)
