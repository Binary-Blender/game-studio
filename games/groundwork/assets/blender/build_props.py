"""What stands round the site: houses, the site office, poles, cones and barriers.

    blender --background --factory-startup --python assets/blender/build_props.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from parts import *  # noqa: F401,F403,E402


def gable(x0, x1, y0, y1, z0, rise, over=0.45, name="HouseRoof"):
    """A pitched roof, its ridge along X, and the two gable ends under it."""
    ym = (y0 + y1) / 2
    half = (y1 - y0) / 2
    p = []
    for s in (-1, 1):
        a = (ym + s * (half + over), z0 - over * rise / half)
        o = [(ym, z0 + rise + 0.14), (ym, z0 + rise), a, (a[0], a[1] + 0.14)]
        bm = bmesh.new()
        q = [bm.verts.new((x0 - over, y, z)) for y, z in o]
        r = [bm.verts.new((x1 + over, y, z)) for y, z in o]
        bm.faces.new(q)
        bm.faces.new(r[::-1])
        for i in range(4):
            j = (i + 1) % 4
            bm.faces.new((q[j], q[i], r[i], r[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        p.append(add("roof", bm, name))
    for x in (x0, x1):
        bm = bmesh.new()
        v = [bm.verts.new((x + d, y, z)) for d in (-0.06, 0.06) for y, z in ((y0, z0), (y1, z0), (ym, z0 + rise))]
        for f in ((0, 1, 2), (5, 4, 3), (0, 3, 4, 1), (1, 4, 5, 2), (2, 5, 3, 0)):
            bm.faces.new([v[i] for i in f])
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        p.append(add("gable", bm, "HouseWhite"))
    return p


def window(x, y, z, w=1.1, h=1.3, side=0):
    """side 0: in a wall facing -Y or +Y; 1: facing X."""
    s = (w, 0.1, h) if side == 0 else (0.1, w, h)
    f = (w + 0.2, 0.08, h + 0.2) if side == 0 else (0.08, w + 0.2, h + 0.2)
    return [box(f, (x, y, z), "Sheet", 0, segs=1), box(s, (x, y, z), "Window", 0, segs=1)]


def house_a():
    p = [box((11, 8, 3.0), (0, 0, 1.75), "HouseWhite", 0), box((11.2, 8.2, 0.5), (0, 0, 0.2), "Block", 0)]
    p += gable(-5.5, 5.5, -4, 4, 3.25, 2.5)
    for s in (-1, 1):
        for x in (-3.8, 3.6):
            p += window(x, s * 4.0, 1.95)
    p += window(0.9, 4.0, 1.95) + window(5.5, 0.6, 1.95, side=1) + window(-5.5, -1.0, 1.95, side=1) + window(5.5, 0, 4.5, 0.8, 0.9, 1)
    p += [box((1.0, 0.1, 2.1), (-0.4, -4.02, 1.4), "Door", 0.01)]
    # Porch
    p += [box((5.0, 2.2, 0.35), (-0.2, -5.0, 0.3), "Timber", 0.02), box((5.4, 2.5, 0.12), (-0.2, -5.1, 2.9), "HouseRoof", 0.01, rot=(0.1, 0, 0))]
    p += [box((0.14, 0.14, 2.5), (x, -6.0, 1.65), "Sheet", 0.01) for x in (-2.6, -0.2, 2.2)]
    p += [box((1.6, 0.8, 0.2), (-0.2, -6.4, 0.1), "Block", 0.01), box((0.8, 0.8, 2.2), (2.8, 1.2, 5.6), "Brick", 0.02)]
    join("house_a", p)


def house_b():
    p = [box((9, 7.5, 5.6), (0, 0, 3.0), "HouseWhite", 0), box((9.2, 7.7, 0.4), (0, 0, 0.15), "Block", 0)]
    p += gable(-4.5, 4.5, -3.75, 3.75, 5.8, 2.6)
    for z in (1.8, 4.5):
        for x in (-2.9, 0.0, 2.9):
            if not (z < 2 and x == 0.0):
                p += window(x, -3.75, z)
            p += window(x, 3.75, z)
        p += window(4.5, 1.0, z, side=1) + window(-4.5, -1.0, z, side=1)
    p += [box((1.05, 0.1, 2.1), (0, -3.78, 1.3), "Door", 0.01), box((2.0, 1.6, 0.12), (0, -4.5, 2.75), "HouseRoof", 0.01), box((2.0, 1.4, 0.3), (0, -4.4, 0.15), "Block", 0.01)]
    p += [box((0.12, 0.12, 2.5), (x, -5.1, 1.5), "Sheet", 0.01) for x in (-0.9, 0.9)]
    # Garage
    p += [box((5.2, 6.4, 2.7), (7.0, 0.4, 1.35), "HouseWhite", 0), box((3.4, 0.08, 2.1), (7.0, -2.82, 1.1), "Sheet", 0.01)]
    p += gable(4.5, 9.6, -2.8, 3.6, 2.7, 1.6)
    p += [box((0.8, 0.8, 2.6), (-3.2, 1.0, 8.0), "Brick", 0.02)]
    join("house_b", p)


def office():
    """A site office: a steel cabin on blocks, with steps."""
    p = [box((7.2, 2.7, 2.6), (0, 0, 1.75), "Sheet", 0.05), box((7.3, 2.8, 0.18), (0, 0, 3.1), "Steelwork", 0.03), box((7.3, 2.8, 0.2), (0, 0, 0.5), "Steelwork", 0.03)]
    p += [box((0.4, 0.6, 0.4), (x, y, 0.2), "Block", 0.02) for x in (-3.1, 0, 3.1) for y in (-0.9, 0.9)]
    p += window(-1.9, -1.35, 2.0, 1.5, 1.0) + window(2.2, -1.35, 2.0, 1.5, 1.0) + window(0, 1.35, 2.0, 1.5, 1.0)
    p += [box((0.95, 0.08, 2.0), (0.3, -1.37, 1.65), "Steelwork", 0.01), box((1.2, 1.0, 0.1), (0.3, -1.9, 0.6), "Steel", 0.01), box((1.2, 0.35, 0.1), (0.3, -2.5, 0.3), "Steel", 0.01)]
    p += [box((0.9, 0.5, 0.6), (-2.8, 1.6, 1.7), "Steel", 0.03)]
    p += [text("SITE OFFICE", 0.36, (0.2, -1.37, 2.87), "Decal", 0.01)]
    join("office", p)


def pickup():
    p = [prism([(-2.6, 0.55), (2.55, 0.55), (2.65, 0.85), (2.55, 1.1), (1.0, 1.18), (0.45, 1.8), (-0.9, 1.82), (-1.0, 1.2), (-2.6, 1.15)], -0.92, 0.92, "HouseWhite", 0.07)]
    p += [prism([(0.98, 1.2), (0.5, 1.74), (-0.82, 1.76), (-0.86, 1.22)], -0.94, 0.94, "Glass", 0.01), box((1.5, 1.6, 0.06), (-1.8, 0, 1.18), "Trim", 0.01)]
    p += [box((0.12, 1.9, 0.22), (x, 0, 0.62), "Trim", 0.03) for x in (-2.65, 2.65)]
    for x in (-1.65, 1.65):
        for s in (-1, 1):
            p += [cyl(0.39, 0.27, (x, s * 0.82, 0.39), "Rubber", verts=20, bevel=0.03), cyl(0.22, 0.29, (x, s * 0.82, 0.39), "Steel", verts=14, bevel=0.01)]
    p += lamps(2.62) + [cyl(0.06, 0.1, (-0.2, 0, 1.88), "Beacon", "Z", 12)]
    join("pickup", p)


def lamps(x):
    return [box((0.06, 0.32, 0.16), (x, s * 0.7, 0.9), "Lamp", 0.01) for s in (-1, 1)] + [box((0.06, 0.16, 0.3), (-x, s * 0.82, 0.95), "TailLamp", 0.01) for s in (-1, 1)]


def small():
    join("cone", [cyl(0.05, 0.62, (0, 0, 0.38), "Cone", "Z", 16, 0.19), cyl(0.125, 0.12, (0, 0, 0.42), "Sheet", "Z", 16, 0.155), box((0.44, 0.44, 0.06), (0, 0, 0.03), "Trim", 0.015)])
    b = [prism([(-0.3, 0), (0.3, 0), (0.28, 0.2), (0.1, 0.42), (0.08, 0.85), (-0.08, 0.85), (-0.1, 0.42), (-0.28, 0.2)], -1.45, 1.45, "Concrete", 0.02)]
    join("barrier", b)
    p = [cyl(0.15, 9.4, (0, 0, 4.4), "Timber", "Z", 10, 0.19), box((0.12, 2.6, 0.14), (0, 0, 8.5), "Timber", 0.01), box((0.12, 2.0, 0.14), (0, 0, 7.7), "Timber", 0.01)]
    p += [cyl(0.05, 0.16, (0, y, 8.65), "Trim2", "Z", 8) for y in (-1.15, -0.45, 0.45, 1.15)] + [cyl(0.2, 0.7, (0.32, 0, 7.0), "Steel", "Z", 12, bevel=0.03)]
    join("pole", p)
    p = [cyl(0.05, 2.1, (0, s * 0.75, 1.0), "Steelwork", "Z", 8) for s in (-1, 1)] + [box((0.05, 2.1, 1.1), (0.05, 0, 1.55), "Cone", 0.01), box((0.06, 1.9, 0.9), (0.06, 0, 1.55), "PaintDark", 0.01)]
    p += [text("ROAD CLOSED", 0.27, (0.1, 0, 1.75), "SignGlow", 0.005, (math.pi / 2, 0, math.pi / 2)), text("FLOOD WATER", 0.27, (0.1, 0, 1.38), "SignGlow", 0.005, (math.pi / 2, 0, math.pi / 2))]
    join("sign", p)
    # A water tower, for the skyline.
    p = [cyl(3.4, 4.2, (0, 0, 21), "SignCream", "Z", 28, bevel=0.5), cyl(0.3, 1.6, (0, 0, 23.8), "SignCream", "Z", 28, 3.3), cyl(0.5, 19, (0, 0, 9.5), "Steelwork", "Z", 10)]
    for k in range(6):
        a = k * TAU / 6
        p.append(tube([(math.cos(a) * 4.0, math.sin(a) * 4.0, 0), (math.cos(a) * 3.0, math.sin(a) * 3.0, 19.2)], 0.14, "Steelwork", 6))
    for z in (7.0, 13.5):
        r = 4.0 - z / 19.2
        p += [tube([(math.cos(k * TAU / 6) * r, math.sin(k * TAU / 6) * r, z), (math.cos((k + 1) * TAU / 6) * r, math.sin((k + 1) * TAU / 6) * r, z)], 0.07, "Steelwork", 5) for k in range(6)]
    p += [tube([(math.cos(k * TAU / 24) * 3.9, math.sin(k * TAU / 24) * 3.9, 19.6) for k in range(25)], 0.06, "Steelwork", 5)]
    join("tower", p)


def village():
    """What the road is for: a clinic, and a church on the hill."""
    p = [box((17, 9, 3.4), (0, 0, 1.9), "HouseWhite", 0), box((17.4, 9.4, 0.4), (0, 0, 0.15), "Block", 0), box((17.8, 9.8, 0.35), (0, 0, 3.75), "HouseRoof", 0.03)]
    for x in (-6.8, -4.4, 4.4, 6.8):
        p += window(x, -4.5, 2.0, 1.7, 1.4) + window(x, 4.5, 2.0, 1.7, 1.4)
    p += [box((3.6, 0.1, 2.5), (0, -4.52, 1.5), "Window", 0, segs=1), box((0.08, 0.14, 2.5), (0, -4.52, 1.5), "Sheet", 0, segs=1), box((5.0, 2.6, 0.25), (0, -5.6, 3.15), "Trim2", 0.03)]
    p += [box((0.16, 0.16, 3.0), (x, -6.7, 1.5), "Sheet", 0.01) for x in (-2.2, 2.2)] + [box((5.2, 0.2, 0.9), (0, -4.7, 4.3), "Trim2", 0.02), text("CLINIC", 0.75, (0, -4.82, 4.3), "SignGlow", 0.01)]
    p += [box((2.0, 1.4, 1.1), (5.5, 1.5, 4.4), "Steel", 0.04), box((1.2, 1.2, 0.9), (-5.0, 1.0, 4.3), "Steel", 0.04)]
    join("clinic", p)
    p = [box((13, 7, 5.0), (0, 0, 2.5), "HouseWhite", 0)] + gable(-6.5, 6.5, -3.5, 3.5, 5.0, 3.6)
    for x in (-4.4, -1.6, 1.2, 4.0):
        p += window(x, -3.5, 2.7, 0.9, 2.6) + window(x, 3.5, 2.7, 0.9, 2.6)
    p += [box((3.4, 3.4, 9.0), (-7.4, 0, 4.5), "HouseWhite", 0), box((3.8, 3.8, 0.3), (-7.4, 0, 9.1), "Sheet", 0.02), cyl(1.6, 1.7, (-7.4, 0, 10.0), "HouseWhite", "Z", 8), cyl(2.0, 6.0, (-7.4, 0, 13.8), "HouseRoof", "Z", 8, 0.04)]
    p += [box((0.1, 1.5, 2.6), (-9.1, 0, 1.4), "Door", 0.01)] + window(-9.1, 0, 6.6, 0.9, 1.7, 1) + window(-7.4, -1.7, 6.6, 0.9, 1.7)
    join("church", p)


def scrap():
    """Bent bars off the crusher's magnet."""
    r = random.Random(6)
    p = []
    for k in range(34):
        a, h = r.uniform(0, TAU), r.uniform(0.02, 0.5)
        d = Vector((math.cos(a), math.sin(a), r.uniform(-0.2, 0.35)))
        q = Vector((r.gauss(0, 0.35), r.gauss(0, 0.35), h))
        n = r.uniform(0.4, 0.95)
        bend = Vector((r.gauss(0, 0.2), r.gauss(0, 0.2), r.uniform(0, 0.3)))
        pts = [q - d * n, q - d * n * 0.2 + bend, q + d * n * 0.5 + bend * 0.7, q + d * n]
        for v in pts:
            v.z = max(v.z, 0.02)
        p.append(tube([tuple(v) for v in pts], 0.016, "Rust" if k % 3 else "Rebar", 4))
    join("scrap", p)


clear()
house_a()
house_b()
office()
pickup()
small()
village()
scrap()
export("props")
