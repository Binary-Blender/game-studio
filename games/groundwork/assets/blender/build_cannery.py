"""The cannery, already in pieces (panels.py): two floors of concrete frame with brick between, a
saw-tooth roof, a loading dock, and a brick chimney standing beside it.

    blender --background --factory-startup --python assets/blender/build_cannery.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from panels import *  # noqa: F401,F403,E402

BAY, DEEP, ROOMS = 4.0, 8.0, 5
WALL, SLAB, FLOOR = 0.24, 0.22, 3.2
CLEAR = FLOOR - SLAB
COL = 0.36
H = COL / 2

# --- walls: brick between the columns, round big factory windows and the dock doors ----------------

WIN = (0.75, 0.95, 3.25, 2.55)
DOCK = (0.55, 0.0, 3.45, 2.6)
front_in = lambda u, v, d: (u, d - 0.02, v)                 # noqa: E731
back_in = lambda u, v, d: (u, DEEP - d + 0.02, v)           # noqa: E731


def round_hole(o):
    out = [(H, 0, o[0], CLEAR), (o[2], 0, BAY - H, CLEAR), (o[0], o[3], o[2], CLEAR)]
    return out + ([(o[0], 0, o[2], o[1])] if o[1] > 0 else [])


panel("front", round_hole(WIN), WALL, front_in, ("Brick", "Room", "Concrete"), 1.5)
panel("dock", round_hole(DOCK), WALL, front_in, ("Brick", "Room", "Concrete"), 1.5)
panel("back", round_hole(WIN), WALL, back_in, ("Brick", "Room", "Concrete"), 1.5)
panel("side", [(H, 0, DEEP / 2 - H, CLEAR), (DEEP / 2 + H, 0, DEEP - H, CLEAR)], WALL, lambda u, v, d: (d - WALL / 2, u, v), ("Brick", "Brick", "Concrete"), 1.5)
panel("slab", [(0, -0.1, BAY, DEEP + 0.1)], SLAB, lambda u, v, d: (u, v, d), ("Ceiling", "Concrete", "Concrete"), 1.75)
panel("roof", [(0, -0.1, BAY, DEEP + 0.1)], SLAB, lambda u, v, d: (u, v, d), ("Ceiling", "RoofFelt", "Concrete"), 1.75)
panel("beam", [(H, CLEAR - 0.36, DEEP / 2 - H, CLEAR), (DEEP / 2 + H, CLEAR - 0.36, DEEP - H, CLEAR)], 0.28, lambda u, v, d: (d - 0.14, u, v), ("Concrete", "Concrete", "Concrete"), 1.7)
panel("parapet", [(0, 0, BAY, 0.7)], 0.2, lambda u, v, d: (u, d - 0.1, v), ("Brick", "Brick", "Concrete"), 2.0)
panel("base", [(-0.5, -2.4, BAY + 0.5, DEEP + 0.5)], 0.12, lambda u, v, d: (u, v, d - 0.12), ("Concrete", "Concrete", "Concrete"), 9.0, False)
for n, y in enumerate((0, DEEP / 2, DEEP)):
    single("column%d" % n, [box((COL, COL, CLEAR), (0, y, CLEAR / 2), "Concrete", 0.02, segs=1)], COL * COL * CLEAR)


def factory_window(name, y, seed):
    """Steel glazing bars and small panes, some of them long gone."""
    r = random.Random(seed)
    x0, z0, x1, z1 = WIN
    w, h, nx, nz = x1 - x0, z1 - z0, 5, 4
    p = [box((w, 0.06, 0.05), ((x0 + x1) / 2, y, z0 + h * i / nz), "Steelwork", 0, segs=1) for i in range(nz + 1)]
    p += [box((0.045, 0.06, h), (x0 + w * i / nx, y, (z0 + z1) / 2), "Steelwork", 0, segs=1) for i in range(nx + 1)]
    for i in range(nx):
        for j in range(nz):
            if r.random() < 0.74:
                p.append(box((w / nx - 0.05, 0.012, h / nz - 0.05), (x0 + w * (i + 0.5) / nx, y, z0 + h * (j + 0.5) / nz), "Window", 0, segs=1))
    p.append(box((w + 0.2, 0.34, 0.09), ((x0 + x1) / 2, y - 0.02, z0 - 0.03), "Concrete", 0.01, segs=1))
    single(name, p, 0.08)


factory_window("window_a", 0.1, 1)
factory_window("window_b", 0.1, 5)
factory_window("window_c", DEEP - 0.1, 9)
gx, gw = (DOCK[0] + DOCK[2]) / 2, DOCK[2] - DOCK[0]
single("shutter", [box((gw, 0.05, 0.13), (gx, 0.12, 0.12 + i * 0.145), "Steel" if i % 5 else "Rust", 0.02, segs=1) for i in range(17)] + [box((gw + 0.1, 0.3, 0.32), (gx, 0.2, 2.62), "Steelwork", 0.03)], 0.12)
single("canopy", [box((BAY - 0.1, 1.9, 0.09), (BAY / 2, -1.0, 2.86), "Steelwork", 0.01, rot=(0.07, 0, 0)), box((0.09, 1.9, 0.16), (0.3, -1.0, 2.78), "Steelwork", 0, rot=(0.07, 0, 0), segs=1), box((0.09, 1.9, 0.16), (BAY - 0.3, -1.0, 2.78), "Steelwork", 0, rot=(0.07, 0, 0), segs=1)]
       + [tube([(x, -1.8, 2.8), (x, -0.05, 3.9)], 0.025, "Steelwork", 5) for x in (0.3, BAY - 0.3)], 0.07)

# --- the saw-tooth roof: a sloping sheet and an upright row of glass to each bay ---------------------

RISE = 1.55
for half, (y0, y1) in enumerate(((0.1, DEEP / 2), (DEEP / 2, DEEP - 0.1))):
    ym, w = (y0 + y1) / 2, y1 - y0
    slope = math.atan2(RISE, BAY - 0.2)
    p = [box((math.hypot(BAY - 0.2, RISE) + 0.15, w, 0.07), (BAY / 2 + 0.05, ym, RISE / 2 + 0.05), "RoofFelt", 0, rot=(0, -slope, 0), segs=1)]
    p += [box((0.06, w, 0.08), (BAY - 0.12, ym, z), "Steelwork", 0, segs=1) for z in (0.06, RISE * 0.5, RISE)]
    p += [box((0.06, 0.06, RISE), (BAY - 0.12, y0 + w * i / 4, RISE / 2), "Steelwork", 0, segs=1) for i in range(5)]
    p += [box((0.02, w / 4 - 0.08, RISE * 0.5 - 0.1), (BAY - 0.11, y0 + w * (i + 0.5) / 4, RISE * (0.25 + 0.5 * j)), "Window", 0, segs=1) for i in range(4) for j in range(2) if (i * 3 + j + half) % 5]
    if half == 0:
        p.append(prism([(0.2, 0.02), (BAY - 0.12, 0.02), (BAY - 0.12, RISE)], y0, y0 + 0.08, "Brick", 0))
    else:
        p.append(prism([(0.2, 0.02), (BAY - 0.12, 0.02), (BAY - 0.12, RISE)], y1 - 0.08, y1, "Brick", 0))
    single("saw%d" % half, p, 0.35)

for i, word in enumerate(("VALLEY", "CANNING", "CO.")):
    single("board%d" % i, [box((BAY - 0.02, 0.1, 1.0), (BAY / 2, -0.2, 0.62), "SignCream", 0.01), box((BAY - 0.02, 0.12, 0.07), (BAY / 2, -0.2, 1.14), "Trim2", 0, segs=1), box((BAY - 0.02, 0.12, 0.07), (BAY / 2, -0.2, 0.1), "Trim2", 0, segs=1),
                              text(word, 0.86, (BAY / 2, -0.26, 0.62), "Trim2", 0.012)] + [box((0.08, 0.3, 0.08), (x, -0.08, 0.4), "Steelwork", 0, segs=1) for x in (0.5, BAY - 0.5)], 0.12)

# --- what was left inside ---------------------------------------------------------------------------------

single("vat", [cyl(0.85, 1.7, (1.9, 2.4, 1.15), "Steel", "Z", 20, bevel=0.03), cyl(0.9, 0.07, (1.9, 2.4, 2.0), "Rust", "Z", 20), cyl(0.12, 1.0, (1.9, 2.4, 2.4), "Steel", "Z", 10)]
       + [box((0.1, 0.1, 0.4), (1.9 + 0.65 * math.cos(a), 2.4 + 0.65 * math.sin(a), 0.2), "Steelwork", 0, segs=1) for a in (0.8, 2.4, 3.9, 5.5)], 0.3)
single("line", [box((3.4, 0.7, 0.08), (2.0, 5.6, 0.95), "Rubber", 0.02), box((3.5, 0.06, 0.18), (2.0, 5.22, 0.93), "Steelwork", 0, segs=1), box((3.5, 0.06, 0.18), (2.0, 5.98, 0.93), "Steelwork", 0, segs=1)]
       + [box((0.08, 0.7, 0.9), (x, 5.6, 0.45), "Steelwork", 0, segs=1) for x in (0.5, 2.0, 3.5)] + [cyl(0.07, 0.16, (0.7 + i * 0.32, 5.45 + 0.3 * (i % 2), 1.07), "Chrome", "Z", 8) for i in range(9)], 0.2)
single("crates", [box((0.9, 0.7, 0.55), (x, y, z), "Timber", 0.02, rot=(0, 0, a)) for x, y, z, a in ((2.6, 2.2, 0.28, 0.1), (1.6, 2.0, 0.28, -0.15), (2.1, 2.1, 0.83, 0.3), (2.7, 3.1, 0.28, 0.0), (2.65, 2.9, 0.83, -0.2))], 0.4)
single("tank", [cyl(0.8, 1.9, (2.0, 4.0, 1.75), "Rust", "Z", 18, bevel=0.04), cyl(0.84, 0.3, (2.0, 4.0, 2.8), "Rust", "Z", 18, 0.1)] + [tube([(2.0 + x, 4.0 + y, 0), (2.0 + x * 0.8, 4.0 + y * 0.8, 0.9)], 0.05, "Steelwork", 5) for x in (-0.6, 0.6) for y in (-0.6, 0.6)], 0.25)

# --- the chimney: rings of brick, each in three ------------------------------------------------------------

RINGS, RING = 15, 0.92


def chimney():
    top = RINGS * RING
    for k in range(RINGS):
        z0, z1 = k * RING, (k + 1) * RING
        lip = 0.12 if k == RINGS - 1 else (0.18 if k == 0 else 0.0)
        for part in range(3):
            bm = bmesh.new()
            uv = bm.loops.layers.uv.new("UVMap")
            n = 7
            start = (part + 0.5 * (k % 2)) * TAU / 3
            rows = {}
            for j, z in enumerate((z0, z1)):
                r1 = 1.12 - 0.34 * z / top + lip
                r0 = r1 - 0.3 - lip * 0.5
                rows[j] = [[bm.verts.new((math.cos(start + i * TAU / 3 / n) * r, math.sin(start + i * TAU / 3 / n) * r, z)) for r in (r0, r1)] for i in range(n + 1)]
            mats = ["Brick", "Broken", "PaintDark"]
            def quad(a, b, c, d, m, uvs):
                f = bm.faces.new((a, b, c, d))
                f.material_index = m
                for lp, q in zip(f.loops, uvs):
                    lp[uv].uv = q
            for i in range(n):
                u0, u1 = (start + i * TAU / 3 / n) * 1.0, (start + (i + 1) * TAU / 3 / n) * 1.0
                a, b, c, d = rows[0][i], rows[0][i + 1], rows[1][i], rows[1][i + 1]
                quad(a[1], b[1], d[1], c[1], 0, ((u0, z0), (u1, z0), (u1, z1), (u0, z1)))
                quad(b[0], a[0], c[0], d[0], 2, ((u1, z0), (u0, z0), (u0, z1), (u1, z1)))
                quad(c[1], d[1], d[0], c[0], 1, ((u0, 0), (u1, 0), (u1, 0.3), (u0, 0.3)))
                quad(a[0], b[0], b[1], a[1], 1, ((u0, 0), (u1, 0), (u1, 0.3), (u0, 0.3)))
            quad(rows[0][0][0], rows[0][0][1], rows[1][0][1], rows[1][0][0], 1, ((0, z0), (0.3, z0), (0.3, z1), (0, z1)))
            quad(rows[0][n][1], rows[0][n][0], rows[1][n][0], rows[1][n][1], 1, ((0, z0), (0.3, z0), (0.3, z1), (0, z1)))
            bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
            me = bpy.data.meshes.new("ring")
            bm.to_mesh(me)
            bm.free()
            for m in mats:
                me.materials.append(mat(m))
            o = bpy.data.objects.new("ring", me)
            bpy.context.scene.collection.objects.link(o)
            o.data.set_sharp_from_angle(angle=math.radians(30))
            rm = 1.0 - 0.34 * z0 / top
            single("ring%d_%d" % (k, part), [o], TAU / 3 * rm * 0.3 * RING)


chimney()

# --- put it together ----------------------------------------------------------------------------------------

left = -BAY * ROOMS / 2
for r in range(ROOMS):
    x = left + r * BAY
    put("base", x, 0, "base", 0, True)
    for f in range(2):
        z = f * FLOOR
        dock = f == 0 and r in (1, 3)
        put("dock" if dock else "front", x, z, "wall", 1, f == 0)
        put("back", x, z, "wall", 1, f == 0)
        put("shutter" if dock else ("window_a" if (r + f) % 2 else "window_b"), x, z, "fit")
        put("window_c", x, z, "fit")
        for c in range(3):
            put("column%d" % c, x, z, "wall", 0, f == 0)
        put("beam", x, z, "slab")
        if r == 0:
            put("side", x, z, "wall", 1, f == 0)
    put("slab", x, CLEAR, "slab")
    put("roof", x, FLOOR + CLEAR, "slab")
    put("saw0", x, FLOOR * 2, "loose")
    put("saw1", x, FLOOR * 2, "loose")
    if r in (1, 3):
        put("canopy", x, 0, "fit")
    if r in (1, 2, 3):
        put("parapet", x, FLOOR * 2, "fit")
        put("board%d" % (r - 1), x, FLOOR * 2, "fit")
    put(("vat", "line", "vat", "line", "crates")[r], x, 0, "loose", 0, True)
    put(("crates", "tank", "line", "crates", "tank")[r], x, FLOOR, "loose")
end = left + ROOMS * BAY
for f in range(2):
    put("side", end, f * FLOOR, "wall", 1, f == 0)
    put("beam", end, f * FLOOR, "slab")
    for c in range(3):
        put("column%d" % c, end, f * FLOOR, "wall", 0, f == 0)
for k in range(RINGS):
    for part in range(3):
        put("ring%d_%d" % (k, part), end + 4.6, 0, "stack", 0, k == 0, y=5.0)
write("cannery", [BAY * ROOMS, FLOOR * 2 + 1.7, DEEP])
