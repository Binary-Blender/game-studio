"""The machines. Every moving part is its own object with its origin at its pin, so
game/*_view.gd can turn it the way the real one turns.

    blender --background --factory-startup --python assets/blender/build_machines.py [-- name ...]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from parts import *  # noqa: F401,F403,E402


def shoe(width, pitch):
    """One track shoe: a plate with three grousers. x along the track, z out of it."""
    p = [box((pitch * 0.94, width, 0.035), (0, 0, 0), "Track", 0.008, segs=1)]
    for x in (-0.36, 0.0, 0.36):
        p.append(box((0.022, width, 0.05), (x * pitch, 0, 0.035), "Track", 0, segs=1))
    p.append(box((pitch * 0.8, 0.16, 0.05), (0, 0, -0.035), "Track", 0, segs=1))
    return join("shoe", p)


def wheel_end(x, z, r, w, y, sprocket=False):
    out = [cyl(r, w, (x, y, z), "Frame", verts=24, bevel=0.02), cyl(r * 0.45, w + 0.12, (x, y, z), "Frame", verts=16, bevel=0.02)]
    if sprocket:
        for k in range(11):
            a = k * TAU / 11
            out.append(box((0.1, 0.07, 0.1), (x + math.cos(a) * r * 1.03, y, z + math.sin(a) * r * 1.03), "Steel", 0.01, rot=(0, -a, 0), segs=1))
        out.append(cyl(r * 0.6, 0.08, (x, y + w * 0.6, z), "Paint", verts=20, bevel=0.015))
    return out


def lamp(loc, turn=0.0):
    return [box((0.09, 0.2, 0.13), loc, "Trim", 0.015, rot=(0, 0, turn)), box((0.02, 0.16, 0.09), (loc[0] + 0.045 * math.cos(turn), loc[1] + 0.045 * math.sin(turn), loc[2]), "Lamp", 0, rot=(0, 0, turn), segs=1)]


def rail(points, r=0.022, material="Rail"):
    return tube(points, r, material, 6)


def seat_and_driver(x, y, z):
    """A driver in a hard hat and an orange vest, seen through the glass."""
    s = 1.0
    p = [box((0.5, 0.5, 0.12), (x, y, z), "Trim", 0.04), box((0.12, 0.5, 0.65), (x - 0.27, y, z + 0.35), "Trim", 0.05),
         box((0.26, 0.42, 0.5), (x - 0.06, y, z + 0.36), "Vest", 0.09), box((0.45, 0.15, 0.15), (x + 0.2, y - 0.1, z + 0.12), "Denim", 0.05), box((0.45, 0.15, 0.15), (x + 0.2, y + 0.1, z + 0.12), "Denim", 0.05),
         box((0.4, 0.11, 0.11), (x + 0.16, y - 0.25, z + 0.42), "Vest", 0.05, rot=(0, 0.4, 0)), box((0.4, 0.11, 0.11), (x + 0.16, y + 0.25, z + 0.42), "Vest", 0.05, rot=(0, 0.4, 0))]
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.115)
    p.append(add("head", bm, "Skin", (x - 0.02, y, z + 0.74), angle=80))
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=2, radius=0.145)
    for v in bm.verts:
        v.co.z = max(v.co.z, -0.01)
        if v.co.x > 0.08 and v.co.z < 0.03:
            v.co.x += 0.05
    p.append(add("hat", bm, "Hat", (x - 0.02, y, z + 0.78), angle=60))
    return p


def cab(x0, x1, y0, y1, z0, z1, slope=0.18):
    """Posts, roof and glass."""
    p = [box((x1 - x0 + 0.06, y1 - y0 + 0.06, 0.1), ((x0 + x1) / 2 - 0.03, (y0 + y1) / 2, z1), "Paint", 0.04), box((x1 - x0, y1 - y0, 0.16), ((x0 + x1) / 2, (y0 + y1) / 2, z0 + 0.08), "Trim", 0.03)]
    for y in (y0 + 0.05, y1 - 0.05):
        p.append(tube([(x1 - 0.05, y, z0 + 0.1), (x1 - 0.02, y, z0 + 0.8), (x1 - slope, y, z1)], 0.05, "Trim", 6))
        p.append(tube([(x0 + 0.05, y, z0 + 0.1), (x0 + 0.05, y, z1)], 0.055, "Trim", 6))
        p.append(box((x1 - x0 - 0.1, 0.02, z1 - z0 - 0.75), ((x0 + x1) / 2 - 0.05, y, (z0 + z1) / 2 + 0.3), "Glass", 0, segs=1))
        p.append(box((x1 - x0 - 0.1, 0.045, 0.55), ((x0 + x1) / 2, y, z0 + 0.42), "Paint", 0.015))
        p.append(tube([((x0 + x1) / 2 - 0.12, y, z0 + 0.6), ((x0 + x1) / 2 - 0.12, y, z1)], 0.03, "Trim", 6))
    p.append(prism([(x1 - 0.03, z0 + 0.15), (x1, z0 + 0.8), (x1 - slope + 0.02, z1 - 0.05), (x1 - slope, z1 - 0.05), (x1 - 0.02, z0 + 0.8), (x1 - 0.05, z0 + 0.15)], y0 + 0.08, y1 - 0.08, "Glass", 0))
    p.append(box((0.02, y1 - y0 - 0.16, z1 - z0 - 0.9), (x0 + 0.05, (y0 + y1) / 2, (z0 + z1) / 2 + 0.3), "Glass", 0, segs=1))
    return p


def ram(name, r, length):
    """A hydraulic cylinder in two halves, each along +X from its own pin."""
    join(name + "_barrel", [cyl(r, length, (length / 2, 0, 0), "Paint", "X", 16, bevel=0.01), cyl(r * 1.15, 0.07, (length - 0.03, 0, 0), "Trim", "X", 16, bevel=0.01),
                            cyl(r * 1.05, r * 2.4, (0, 0, 0), "Steel", "Y", 14, bevel=0.01), tube([(0.15, 0, r * 1.25), (length * 0.85, 0, r * 1.25)], 0.018, "Trim", 6)])
    join(name + "_rod", [cyl(r * 0.55, length, (-length / 2, 0, 0), "Chrome", "X", 14), cyl(r * 1.0, r * 2.2, (0, 0, 0), "Steel", "Y", 14, bevel=0.01)])


# --- excavator ------------------------------------------------------------------------------------

def excavator():
    shoe(0.62, 0.2)
    # Undercarriage. The shoes run round a path 5.0 long and 1.0 high (game/tracks.gd).
    side = []
    y = 1.3
    side += wheel_end(-2.0, 0.5, 0.38, 0.3, y, True) + wheel_end(2.0, 0.5, 0.36, 0.3, y)
    for x in (-1.45, -0.95, -0.45, 0.05, 0.55, 1.05, 1.5):
        side.append(cyl(0.15, 0.42, (x, y, 0.2), "Frame", verts=14, bevel=0.015))
    for x in (-0.7, 0.7):
        side.append(cyl(0.1, 0.34, (x, y, 0.88), "Frame", verts=12))
    side.append(prism([(-1.65, 0.34), (1.6, 0.34), (1.75, 0.5), (1.55, 0.74), (-1.55, 0.74), (-1.75, 0.5)], y - 0.22, y + 0.22, "Frame", 0.04))
    side.append(box((1.3, 0.1, 0.12), (0.0, y + 0.3, 0.72), "Frame", 0.02))
    mid = [prism([(-0.95, 0.45), (0.95, 0.45), (0.8, 0.95), (-0.8, 0.95)], -0.8, 0.8, "Frame", 0.05), box((1.9, 2.3, 0.24), (0, 0, 0.62), "Frame", 0.05), cyl(0.78, 0.16, (0, 0, 1.03), "Steel", "Z", 32, bevel=0.01)]
    join("under", mirror(side) + mid)

    # House, turning about its own middle. Boom foot between cab and engine.
    h = [box((4.2, 2.86, 0.2), (-0.55, 0, 1.2), "Trim", 0.04)]
    h.append(prism([(-2.75, 1.25), (-3.0, 1.5), (-3.05, 2.2), (-2.85, 2.42), (-2.3, 2.45), (-2.3, 1.25)], -1.42, 1.42, "PaintDark", 0.11))       # counterweight
    h.append(box((1.95, 1.0, 1.05), (-1.35, 0.9, 1.82), "Paint", 0.06))                       # left bay, behind the cab
    h.append(box((3.3, 0.95, 0.95), (-0.68, -0.92, 1.77), "Paint", 0.06))                     # right bay, with the fuel tank
    h.append(prism([(-2.32, 1.3), (-2.32, 2.62), (-0.95, 2.62), (-0.55, 2.35), (-0.55, 1.3)], -0.48, 0.48, "Paint", 0.06))
    for i in range(6):
        h.append(box((0.05, 0.02, 0.62), (-2.1 + i * 0.16, 1.41, 1.85), "Trim", 0, segs=1))
        h.append(box((0.05, 0.02, 0.62), (-2.1 + i * 0.16, -1.405, 1.8), "Trim", 0, segs=1))
    h += [box((1.1, 0.8, 0.05), (-1.65, 0, 2.66), "Trim", 0.015), cyl(0.07, 0.55, (-1.9, -0.65, 2.55), "Trim", "Z", 12), cyl(0.075, 0.2, (-1.96, -0.65, 2.86), "Rust", "X", 12)]
    h += [box((0.55, 0.85, 0.35), (1.0, -0.92, 1.45), "PaintDark", 0.04), box((0.4, 0.7, 0.05), (1.05, -0.92, 1.66), "Trim", 0.01)]  # step box
    h += [prism([(-0.35, 1.25), (0.75, 1.25), (0.45, 2.15), (0.05, 2.15)], yy, yy + 0.08, "Paint", 0.02) for yy in (-0.4, 0.3)]      # boom brackets
    h += [rail([(-2.2, -1.32, 2.25), (-2.2, -1.32, 2.75), (0.7, -1.32, 2.75), (0.95, -1.32, 2.2)]), rail([(-0.7, -1.32, 2.25), (-0.7, -1.32, 2.75)])]
    h += [rail([(1.35, -1.25, 1.3), (1.38, -1.25, 2.3), (1.05, -1.25, 2.55)])]
    h += cab(0.0, 1.55, 0.42, 1.42, 1.3, 3.1) + seat_and_driver(0.62, 0.92, 1.75)
    h += lamp((1.5, 0.6, 3.2)) + lamp((1.5, 1.24, 3.2)) + lamp((0.95, -1.2, 2.45)) + [cyl(0.07, 0.1, (0.3, 0.92, 3.2), "Beacon", "Z", 12)]
    h.append(text("07", 0.62, (-2.02 + 0.75, -1.4, 1.75), "Decal", 0.012))
    h.append(box((3.25, 0.012, 0.1), (-0.68, -1.4, 1.38), "Decal", 0, segs=1))
    h += [rail([(1.62, 1.5, 2.3), (1.75, 1.62, 2.3), (1.75, 1.62, 2.55)]), box((0.04, 0.2, 0.32), (1.75, 1.64, 2.68), "Trim", 0.02)]
    join("house", h, (0, 0, 1.1))

    # Boom: pin to pin 5.9 m, with the usual goose-neck.
    top = [(-0.12, 0.2), (0.9, 0.95), (2.3, 1.42), (3.2, 1.35), (5.7, 0.24), (6.02, 0.16)]
    low = [(6.02, -0.16), (5.6, -0.2), (3.1, 0.66), (2.5, 0.68), (1.3, 0.3), (0.1, -0.2), (-0.16, -0.16)]
    b = [prism(top + low, -0.24, 0.24, "Paint", 0.035)]
    b += [prism([(1.9, 0.62), (2.55, 0.55), (2.65, 0.95), (2.0, 0.95)], s * 0.24, s * 0.28, "Paint", 0.01) for s in (-1, 1)]
    b += [cyl(0.17, 0.72, (0, 0, 0), "Steel", verts=16, bevel=0.015), cyl(0.15, 0.62, (5.9, 0, 0), "Steel", verts=16, bevel=0.015), cyl(0.1, 0.72, (2.25, 0, 0.72), "Steel", verts=14), cyl(0.09, 0.4, (2.55, 0, 1.62), "Steel", verts=14)]
    b += [prism([(2.3, 1.38), (2.8, 1.38), (2.65, 1.72), (2.45, 1.72)], s * 0.12 - 0.02, s * 0.12 + 0.02, "Paint", 0.01) for s in (-1, 1)]
    b += [tube([(0.3, s * 0.14, 0.58), (0.95, s * 0.14, 1.03), (2.3, s * 0.14, 1.5), (3.2, s * 0.14, 1.43), (5.5, s * 0.14, 0.4)], 0.022, "Trim", 6) for s in (-1, 1)]
    b += lamp((2.9, 0.33, 0.95), 0.0)
    join("boom", b, (0, 0, 0))

    s_ = [prism([(-1.05, 0.1), (-0.95, 0.34), (-0.1, 0.42), (0.4, 0.34), (2.9, 0.15), (3.05, 0.08), (3.05, -0.1), (2.9, -0.14), (0.3, -0.24), (-0.25, -0.2)], -0.17, 0.17, "Paint", 0.03)]
    s_ += [cyl(0.15, 0.5, (0, 0, 0), "Steel", verts=16, bevel=0.015), cyl(0.12, 0.46, (2.95, 0, 0), "Steel", verts=14, bevel=0.01), cyl(0.1, 0.42, (-0.95, 0, 0.2), "Steel", verts=14), cyl(0.08, 0.4, (0.25, 0, 0.5), "Steel", verts=12)]
    s_ += [prism([(0.0, 0.32), (0.5, 0.3), (0.35, 0.6), (0.15, 0.6)], s * 0.12 - 0.02, s * 0.12 + 0.02, "Paint", 0.01) for s in (-1, 1)]
    join("stick", s_)

    # Bucket: opening towards -Z (the machine, when the stick hangs), teeth at +X.
    w = 0.72
    back = [(-0.2, -0.12), (-0.18, 0.2), (0.1, 0.44), (0.5, 0.5), (0.95, 0.36), (1.25, 0.05), (1.38, -0.25)]
    k = [plate((back, -w, w), -0.05, "Steel")]
    sidep = [(-0.2, -0.12)] + back[1:] + [(1.05, -0.42), (0.35, -0.34)]
    k += [prism(sidep, s * w - 0.025, s * w + 0.025, "Steel", 0.01) for s in (-1, 1)]
    for i in range(5):
        yy = -w + 0.08 + i * (2 * w - 0.16) / 4
        k.append(prism([(1.3, -0.12), (1.4, -0.2), (1.62, -0.52), (1.36, -0.3)], yy - 0.055, yy + 0.055, "Worn", 0.012))
    k += [prism([(-0.14, -0.1), (0.14, -0.1), (0.4, 0.4), (0.05, 0.42), (-0.16, 0.2)], s * 0.25 - 0.03, s * 0.25 + 0.03, "Steel", 0.01) for s in (-1, 1)]
    k += [cyl(0.09, 0.62, (0, 0, 0), "Chrome", verts=14), cyl(0.08, 0.62, (0.0, 0, 0.36), "Chrome", verts=14)]
    k += [box((0.06, 0.3, 0.06), (0.7 + i * 0.2, 0, 0.5 - i * 0.12), "Worn", 0.01, segs=1) for i in range(2)]
    join("bucket", k)
    join("link", [box((0.5, 0.06, 0.12), (0.25, s * 0.3, 0), "Steel", 0.02) for s in (-1, 1)] + [cyl(0.08, 0.7, (0, 0, 0), "Chrome", verts=12), cyl(0.08, 0.7, (0.5, 0, 0), "Chrome", verts=12)])
    ram("boom_ram", 0.13, 1.75)
    ram("stick_ram", 0.13, 1.7)
    ram("bucket_ram", 0.11, 1.35)
    export("excavator")


# --- articulated dump truck ---------------------------------------------------------------------------

def tyre():
    """Chunky tread, turned about Y."""
    bm = bmesh.new()
    prof = [(0.5, -0.3), (0.72, -0.33), (0.83, -0.3), (0.87, -0.2), (0.88, 0.0), (0.87, 0.2), (0.83, 0.3), (0.72, 0.33), (0.5, 0.3)]
    n = 44
    rings = []
    for i in range(n):
        a = i * TAU / n
        ring = []
        for j, (r, y) in enumerate(prof):
            lug = 0.045 if (r > 0.8 and (i + (1 if y > 0 else 0) * 2) % 4 < 2) else 0.0
            if abs(y) < 0.05:
                lug *= 0.5
            ring.append(bm.verts.new((math.cos(a) * (r - lug), y, math.sin(a) * (r - lug))))
        rings.append(ring)
    for i in range(n):
        q, w = rings[i], rings[(i + 1) % n]
        for j in range(len(prof) - 1):
            bm.faces.new((q[j], q[j + 1], w[j + 1], w[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    p = [add("tyre", bm, "Rubber", angle=28), cyl(0.51, 0.46, (0, 0, 0), "PaintDark", verts=24, bevel=0.03), cyl(0.33, 0.56, (0, 0, 0), "PaintDark", verts=20, bevel=0.03), cyl(0.16, 0.68, (0, 0, 0), "Trim", verts=14, bevel=0.02)]
    for k in range(10):
        a = k * TAU / 10
        p += [cyl(0.03, 0.5, (math.cos(a) * 0.42, 0, math.sin(a) * 0.42), "Steel", verts=6)]
    return join("wheel", p)


def truck():
    tyre()
    f = [box((3.3, 0.9, 0.34), (1.75, 0, 0.95), "Frame", 0.04)]
    f.append(prism([(1.7, 1.05), (3.35, 1.05), (3.55, 1.25), (3.5, 1.85), (3.2, 2.05), (1.7, 2.25)], -0.72, 0.72, "Paint", 0.07))     # hood
    f += [box((0.05, 1.1, 0.07), (3.55, 0, 1.3 + i * 0.11), "Trim", 0.01, segs=1) for i in range(5)]
    f += [box((0.3, 2.5, 0.35), (3.55, 0, 0.92), "PaintDark", 0.05)]
    f += [box((1.75, 0.55, 0.09), (1.35, s * 1.12, 1.92), "Paint", 0.03) for s in (-1, 1)]                                                 # wings
    f += [box((0.5, 0.55, 0.09), (2.4, s * 1.12, 1.72), "Paint", 0.03, rot=(0, 0.7, 0)) for s in (-1, 1)]
    f += cab(0.25, 1.75, -0.8, 0.8, 1.75, 3.25, 0.22) + seat_and_driver(0.95, 0.1, 2.15)
    f += [box((0.12, 1.5, 1.1), (0.02, 0, 2.3), "Trim", 0.03), cyl(0.09, 1.5, (0.1, -0.98, 2.4), "Trim", "Z", 12, bevel=0.01), cyl(0.085, 0.25, (0.02, -0.98, 3.2), "Rust", "X", 12)]
    for s in (-1, 1):
        f += lamp((3.7, s * 0.95, 0.95)) + lamp((1.65, s * 0.6, 3.36))
        f += [rail([(1.8, s * 0.95, 2.6), (1.95, s * 1.25, 2.65), (1.95, s * 1.25, 2.35)]), box((0.05, 0.2, 0.42), (1.96, s * 1.27, 2.4), "Trim", 0.02)]
        f += [rail([(2.75, s * 1.25, 1.0), (2.75, s * 1.3, 1.9), (1.8, s * 1.3, 2.75)])]
        f += [box((0.3, 0.3, 0.05), (2.9, s * 1.15, 0.5 + i * 0.35), "Trim", 0.01) for i in range(2)]
    f += [cyl(0.08, 0.1, (0.6, 0.5, 3.36), "Beacon", "Z", 12), cyl(0.1, 1.9, (1.3, 0, 0.88), "Frame")]
    f += [cyl(0.3, 0.5, (0.05, 0, 0.95), "Steel", "Z", 18, bevel=0.03)]
    join("front", f)
    r = [box((5.4, 0.22, 0.36), (-2.95, s * 0.42, 1.02), "Frame", 0.03) for s in (-1, 1)]
    r += [box((0.9, 0.8, 0.4), (-0.35, 0, 0.98), "Frame", 0.05), cyl(0.12, 1.9, (-2.6, 0, 0.88), "Frame"), cyl(0.12, 1.9, (-4.35, 0, 0.88), "Frame"), box((2.4, 0.28, 0.3), (-3.47, 0.95, 0.9), "Frame", 0.04), box((2.4, 0.28, 0.3), (-3.47, -0.95, 0.9), "Frame", 0.04)]
    r += [cyl(0.14, 1.3, (-5.0, 0, 1.18), "Steel", bevel=0.01), box((0.1, 1.6, 0.3), (-5.6, 0, 0.95), "PaintDark", 0.02)]
    for s in (-1, 1):
        r.append(box((0.03, 0.2, 0.12), (-5.66, s * 0.62, 0.95), "TailLamp", 0, segs=1))
    join("rear", r)
    # Body: a tapered hopper, its floor sloping up to the tail.
    b = []
    t = 0.07
    prof = [(-0.75, 1.3), (-0.6, 2.75), (-5.2, 2.72), (-6.35, 2.55), (-5.0, 1.32)]
    for s in (-1, 1):
        bm = bmesh.new()
        lo, hi = 1.12, 1.42
        def yy(z):
            return s * (lo + (hi - lo) * (z - 1.3) / 1.45)
        a = [bm.verts.new((x, yy(z), z)) for x, z in prof]
        c = [bm.verts.new((x, yy(z) + s * t, z)) for x, z in prof]
        bm.faces.new(a)
        bm.faces.new(c[::-1])
        for i in range(len(a)):
            j = (i + 1) % len(a)
            bm.faces.new((a[j], a[i], c[i], c[j]))
        bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
        b.append(add("side", bm, "Paint", bevel=0.012))
        for x in (-1.6, -2.7, -3.8, -4.8):
            b.append(box((0.13, 0.1, 1.25), (x, yy(2.0) + s * 0.1, 2.0), "Paint", 0.02, rot=(-s * 0.2, 0, 0)))
        b.append(tube([(-0.55, yy(2.75) + s * 0.05, 2.76), (-5.2, yy(2.72) + s * 0.05, 2.74), (-6.35, yy(2.55) + s * 0.05, 2.56)], 0.07, "Paint", 8))
    b.append(plate(([(-0.72, 1.3), (-5.0, 1.32), (-6.38, 2.55)], -1.3, 1.3), 0.08, "Worn"))
    b.append(plate(([(-0.72, 1.3), (-0.55, 2.78), (0.15, 3.05)], -1.42, 1.42), 0.07, "Paint"))
    b += [box((3.9, 0.16, 0.16), (-2.9, s * 0.42, 1.22), "Frame", 0.02) for s in (-1, 1)]
    b.append(text("12", 0.6, (-3.25, -1.45, 2.05), "Decal", 0.012, (math.pi / 2 - 0.2, 0, 0)))
    join("body", b, (-5.0, 0, 1.18))
    # What it's carrying: a heap the shape of the hopper, raised as it fills.
    bm = bmesh.new()
    nx, ny = 22, 14
    g = [[None] * (ny + 1) for _ in range(nx + 1)]
    for i in range(nx + 1):
        for j in range(ny + 1):
            u, v = i / nx, j / ny * 2 - 1
            x = -0.75 - u * 5.0
            peak = math.exp(-((u - 0.42) / 0.36) ** 2 * 1.4) * (1 - abs(v) ** 2.2)
            z = 0.75 * peak + 0.11 * noise.noise(Vector((x * 1.7, v * 2.4, 3.0))) * (1 - abs(v) ** 6)
            g[i][j] = bm.verts.new((x + 5.0, v * (1.24 if u < 0.85 else 1.24), z))
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f_.normal.z for f_ in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    add("heap", bm, "Load", angle=60)
    ram("tip_ram", 0.1, 1.5)
    export("truck")


# --- bulldozer --------------------------------------------------------------------------------------------

def dozer():
    shoe(0.6, 0.2)
    side = []
    y = 1.05
    side += wheel_end(-1.45, 0.62, 0.46, 0.26, y, True) + wheel_end(1.45, 0.5, 0.36, 0.26, y)
    for x in (-0.95, -0.55, -0.15, 0.25, 0.65, 1.02):
        side.append(cyl(0.14, 0.38, (x, y, 0.2), "Frame", verts=14, bevel=0.015))
    side.append(prism([(-1.1, 0.34), (1.3, 0.34), (1.45, 0.5), (1.1, 0.72), (-0.9, 0.78), (-1.2, 0.6)], y - 0.2, y + 0.2, "Frame", 0.04))
    side.append(box((2.7, 0.62, 0.06), (-0.1, y, 1.2), "Paint", 0.02))
    b = [prism([(-1.75, 0.55), (1.6, 0.5), (1.75, 0.8), (1.75, 1.75), (1.55, 1.95), (0.35, 2.05), (0.35, 1.4), (-1.75, 1.35)], -0.6, 0.6, "Paint", 0.06)]
    b += [box((0.04, 0.95, 0.06), (1.76, 0, 0.9 + i * 0.12), "Trim", 0.01, segs=1) for i in range(7)]
    b += [box((0.05, 0.012, 0.5), (0.65 + i * 0.13, s * 0.605, 1.5), "Trim", 0, segs=1) for i in range(5) for s in (-1, 1)]
    b += [cyl(0.075, 0.7, (1.0, 0.3, 2.35), "Trim", "Z", 12), cyl(0.08, 0.2, (0.95, 0.3, 2.74), "Rust", "X", 12), cyl(0.13, 0.4, (0.75, -0.3, 2.2), "Trim", "Z", 14, bevel=0.02)]
    b += [box((0.75, 1.9, 0.75), (-1.45, 0, 1.65), "Paint", 0.07)]                                   # tank
    b += cab(-1.1, 0.42, -0.78, 0.78, 1.4, 2.95, 0.12) + seat_and_driver(-0.4, 0, 1.85)
    b += [tube([(-1.15, s * 0.95, 1.3), (-1.1, s * 0.92, 3.1), (0.1, s * 0.92, 3.1)], 0.07, "Paint", 8) for s in (-1, 1)] + [box((1.45, 2.0, 0.1), (-0.5, 0, 3.15), "Paint", 0.04)]
    b += lamp((0.35, 0.55, 3.08)) + lamp((0.35, -0.55, 3.08)) + [cyl(0.07, 0.1, (-0.9, 0, 3.25), "Beacon", "Z", 12)]
    b += [text("03", 0.5, (-1.45, -0.965, 1.65), "Decal", 0.012)]
    # Ripper
    b += [box((0.6, 0.25, 0.3), (-2.0, 0, 0.95), "PaintDark", 0.04), box((0.25, 1.5, 0.25), (-2.3, 0, 0.85), "PaintDark", 0.04)]
    b += [prism([(-2.4, 1.05), (-2.18, 1.05), (-2.2, 0.55), (-2.05, 0.28), (-2.3, 0.45), (-2.42, 0.7)], yy - 0.05, yy + 0.05, "Worn", 0.01) for yy in (-0.6, 0, 0.6)]
    join("body", mirror(side) + b)
    # Blade and push arms, turning about the trunnions on the track frames.
    ox, oz = -0.2, 0.55
    w = 1.95
    curve = [(2.62, 0.02), (2.45, 0.3), (2.4, 0.65), (2.47, 1.0), (2.62, 1.3)]
    k = [plate((curve, -w * 0.72, w * 0.72), 0.06, "Paint")]
    for s in (-1, 1):                                       # the wings, angled in
        wing = plate((curve, 0, 0.62), 0.06, "Paint")
        wing.data.transform(Matrix.Translation(Vector((2.5, s * w * 0.72 - (0.62 if s < 0 else 0) * 0, 0))) @ Matrix.Rotation(-s * 0.38, 4, "Z") @ Matrix.Translation(Vector((-2.5, -0.62 if s < 0 else 0, 0))))
        k.append(wing)
        tip = box((0.12, 0.62, 0.2), (2.68, s * (w * 0.72 + 0.29), 0.08), "Worn", 0.01, rot=(0, 0, -s * 0.38))
        k.append(tip)
        k += [box((2.6, 0.2, 0.24), (1.05, s * 1.5, 0.55), "PaintDark", 0.04), box((0.35, 0.45, 0.24), (2.25, s * 1.38, 0.5), "PaintDark", 0.03), cyl(0.12, 0.3, (ox, s * 1.5, oz), "Steel", bevel=0.01)]
        k += [tube([(1.1, s * 1.5, 0.7), (2.35, s * 1.3, 1.05)], 0.06, "Steel", 8)]
    k += [box((0.08, w * 1.44, 0.2), (2.63, 0, 0.08), "Worn", 0.01), box((0.1, w * 1.3, 0.14), (2.36, 0, 0.95), "PaintDark", 0.02), box((0.1, w * 1.3, 0.14), (2.38, 0, 0.35), "PaintDark", 0.02)]
    join("blade", k, (ox, 0, oz))
    ram("lift_ram", 0.075, 0.95)
    # The soil riding in front of the blade.
    bm = bmesh.new()
    nx, ny = 12, 22
    g = [[None] * (ny + 1) for _ in range(nx + 1)]
    for i in range(nx + 1):
        for j in range(ny + 1):
            u, v = i / nx, j / ny * 2 - 1
            z = (1 - u) ** 1.25 * (1 - abs(v) ** 5) * 1.05 * (1 + 0.22 * noise.noise(Vector((u * 5, v * 6, 1.0))))
            g[i][j] = bm.verts.new((u * 1.9 * (1 - 0.35 * v * v), v * 1.95, z))
    for i in range(nx):
        for j in range(ny):
            bm.faces.new((g[i][j], g[i + 1][j], g[i + 1][j + 1], g[i][j + 1]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    if sum(f_.normal.z for f_ in bm.faces) < 0:
        bmesh.ops.reverse_faces(bm, faces=bm.faces)
    add("berm", bm, "Load", angle=60)
    export("dozer")


# --- jaw crusher -------------------------------------------------------------------------------------------

def slab_between(a, b, w, thick, material, y=0.0, bevel=0.0):
    """A box from one point in the x-z plane to another."""
    d = Vector((b[0] - a[0], 0, b[1] - a[1]))
    return box((d.length, w, thick), ((a[0] + b[0]) / 2, y, (a[1] + b[1]) / 2), material, bevel, rot=(0, -math.atan2(d.z, d.x), 0), segs=1)


def crusher():
    shoe(0.5, 0.2)
    side = []
    y = 1.2
    side += wheel_end(-2.3, 0.5, 0.38, 0.28, y, True) + wheel_end(2.3, 0.5, 0.36, 0.28, y)
    for i in range(8):
        side.append(cyl(0.15, 0.4, (-1.75 + i * 0.5, y, 0.2), "Frame", verts=14, bevel=0.015))
    side.append(prism([(-1.95, 0.34), (1.95, 0.34), (2.05, 0.5), (1.85, 0.76), (-1.85, 0.76), (-2.05, 0.5)], y - 0.2, y + 0.2, "Frame", 0.04))
    side.append(box((8.6, 0.24, 0.42), (-0.7, 0.85, 1.28), "PaintDark", 0.03))                      # main beams
    # Hopper: flared sides, ribbed, with the wings folded up.
    for a, b, c in ((-6.0, -2.75, 0), ):
        side.append(prism([(a, 2.25), (b, 2.05), (b, 3.0), (a, 3.0)], 1.0, 1.07, "Paint", 0.01))
        side.append(box((b - a + 0.1, 0.07, 0.85), ((a + b) / 2, 1.3, 3.3), "Paint", 0.01, rot=(-0.62, 0, 0)))
        side.append(tube([(a - 0.05, 1.56, 3.65), (b + 0.05, 1.56, 3.65)], 0.06, "Paint", 8))
        side += [box((0.1, 0.1, 1.5), (a + 0.35 + i * 0.85, 1.22, 2.75), "Paint", 0.01, rot=(-0.34, 0, 0), segs=1) for i in range(4)]
    side += [box((0.16, 0.16, 1.0), (-5.6, 0.8, 1.75), "PaintDark", 0.02), box((0.16, 0.16, 0.9), (-3.3, 0.8, 1.75), "PaintDark", 0.02)]
    # Jaw box
    side.append(prism([(-2.6, 1.5), (-0.35, 1.5), (-0.35, 2.6), (-0.95, 3.45), (-2.6, 3.45)], 0.72, 0.84, "Paint", 0.02))
    side += [box((0.12, 0.1, 1.7), (x, 0.88, 2.45), "Paint", 0.02) for x in (-2.35, -1.95, -0.6)]
    side += [box((1.9, 0.1, 0.12), (-1.5, 0.88, z), "Paint", 0.02) for z in (1.75, 3.25)]
    # Walkway and rail along the engine
    side += [box((3.7, 0.55, 0.05), (1.8, 1.28, 1.62), "Steel", 0.01), rail([(0.1, 1.52, 1.62), (0.1, 1.52, 2.6), (3.6, 1.52, 2.6), (3.6, 1.52, 1.62)]), rail([(0.1, 1.52, 2.1), (3.6, 1.52, 2.1)]), rail([(1.85, 1.52, 1.62), (1.85, 1.52, 2.6)])]
    side += [box((0.05, 0.4, 0.04), (3.68, 1.28, 0.45 + i * 0.3), "Steel", 0, segs=1) for i in range(4)]
    side += [box((0.05, 0.04, 1.35), (3.68, y_, 1.0), "Rail", 0, segs=1) for y_ in (1.08, 1.48)]
    b = [box((3.1, 1.95, 0.3), (-4.4, 0, 2.0), "Steel", 0.03)]                                              # feeder pan
    b += [box((0.07, 2.0, 1.0), (-6.02, 0, 2.6), "Paint", 0.01), box((0.07, 2.65, 0.8), (-6.2, 0, 3.32), "Paint", 0.01, rot=(0, -0.45, 0)), tube([(-6.38, -1.5, 3.66), (-6.38, 1.5, 3.66)], 0.06, "Paint", 8)]
    b += [box((0.08, 1.45, 1.9), (-2.55, 0, 2.5), "Worn", 0.02, rot=(0, 0.12, 0)), box((0.45, 1.44, 1.7), (-1.0, 0, 2.55), "Steel", 0.04, rot=(0, -0.3, 0)), cyl(0.18, 2.3, (-0.95, 0, 2.95), "Steel", verts=18, bevel=0.02)]
    b += [prism([(0.05, 1.5), (3.35, 1.5), (3.35, 2.75), (3.1, 2.95), (0.05, 2.95)], -0.98, 0.98, "Paint", 0.06)]        # engine house
    for s in (-1, 1):
        b += [box((0.05, 0.02, 0.8), (0.55 + i * 0.16, s * 0.985, 2.25), "Trim", 0, segs=1) for i in range(8)]
        b += [box((0.95, 0.02, 0.95), (2.65, s * 0.985, 2.2), "PaintDark", 0.01, segs=1)]
    b += [box((1.0, 1.4, 0.06), (0.8, 0, 2.98), "Trim", 0.01), cyl(0.085, 0.65, (2.6, 0.5, 3.2), "Trim", "Z", 12), cyl(0.09, 0.22, (2.53, 0.5, 3.58), "Rust", "X", 12), cyl(0.07, 0.1, (3.1, -0.6, 3.02), "Beacon", "Z", 12)]
    b += lamp((3.4, 0.8, 2.6)) + lamp((3.4, -0.8, 2.6))
    b += [box((0.5, 0.3, 0.7), (3.45, -1.25, 2.0), "PaintDark", 0.03), box((0.3, 0.02, 0.22), (3.45, -1.41, 2.15), "Window", 0, segs=1), box((0.08, 0.05, 0.08), (3.35, -1.42, 1.85), "SignRed", 0.01)]      # controls
    b.append(text("21", 0.62, (2.65, -1.005, 2.2), "Hat", 0.01))
    # The belt: from under the jaw, up and out over the front.
    lo, hi = (-1.5, 0.92), (8.05, 3.3)
    b += [slab_between(lo, hi, 0.86, 0.05, "Rubber")]
    for s in (-1, 1):
        up = Vector((-(hi[1] - lo[1]), hi[0] - lo[0])).normalized()
        for off, w in ((0.14, 0.09), (-0.34, 0.07)):
            b.append(slab_between((lo[0] + up.x * off, lo[1] + up.y * off), (hi[0] + up.x * off, hi[1] + up.y * off), 0.06, w, "Paint" if off > 0 else "PaintDark", s * 0.49))
        for i in range(12):
            t, u = i / 12, (i + 1) / 12
            p, q = [(lo[0] + (hi[0] - lo[0]) * k + up.x * o, lo[1] + (hi[1] - lo[1]) * k + up.y * o) for k, o in (((t, 0.14), (u, -0.34)) if i % 2 else ((t, -0.34), (u, 0.14)))]
            b.append(slab_between(p, q, 0.04, 0.05, "PaintDark", s * 0.49))
        b.append(tube([(4.1, s * 0.6, 1.35), (6.0, s * 0.52, 2.5)], 0.055, "Steel", 6))
    b += [cyl(0.2, 1.0, (8.08, 0, 3.2), "Steel", verts=18, bevel=0.02), cyl(0.17, 1.0, (-1.5, 0, 0.85), "Steel", verts=18)]
    b += [cyl(0.05, 0.95, (lo[0] + (hi[0] - lo[0]) * k / 9, 0, lo[1] + (hi[1] - lo[1]) * k / 9 - 0.36), "Steel", verts=8) for k in range(1, 9)]
    b += [box((0.55, 1.05, 0.5), (8.25, 0, 3.55), "Paint", 0.04, rot=(0, 0.25, 0)), box((0.04, 0.95, 0.55), (8.55, 0, 3.05), "Rubber", 0, segs=1)]
    # The magnet, hung across the belt, throwing the steel out to the left.
    b += [box((0.95, 2.3, 0.3), (4.35, 0.35, 3.0), "PaintDark", 0.05), box((0.75, 2.55, 0.42), (4.35, 0.35, 3.0), "Rubber", 0.18), cyl(0.16, 1.0, (4.35, 1.5, 3.0), "Steel", "X", 14), cyl(0.16, 1.0, (4.35, -0.8, 3.0), "Steel", "X", 14)]
    b += [tube([(x, s * 0.95, 1.5), (x, s * 0.95, 3.55), (x, 0, 3.55)], 0.055, "Paint", 6) for x in (3.8, 4.9) for s in (-1, 1)] + [tube([(3.8, 0, 3.55), (4.9, 0, 3.55)], 0.055, "Paint", 6)]
    b += [box((0.9, 0.9, 0.05), (4.35, 2.0, 2.45), "Steel", 0.01, rot=(-0.85, 0, 0))]
    join("body", mirror(side) + b)
    # Flywheels, one each side of the jaw, turning about their own middle.
    w = [cyl(0.78, 0.2, (0, 0, 0), "PaintDark", verts=32, bevel=0.03), cyl(0.62, 0.24, (0, 0, 0), "Paint", verts=28, bevel=0.01), cyl(0.16, 0.42, (0, 0, 0), "Steel", verts=14, bevel=0.02)]
    w += [box((0.4, 0.27, 0.13), (0.4 * math.cos(a), 0, 0.4 * math.sin(a)), "PaintDark", 0.02, rot=(0, -a, 0), segs=1) for a in (0, TAU / 3, 2 * TAU / 3)]
    w.append(box((0.3, 0.3, 0.34), (-0.5, 0, 0.0), "Worn", 0.03, segs=1))
    join("flywheel", w)
    # A stone, for the belt.
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.1)
    for v in bm.verts:
        v.co *= 0.75 + 0.6 * abs(noise.noise(v.co * 9.0))
    add("stone", bm, "Broken", angle=20)
    export("crusher")


ALL = {"excavator": excavator, "truck": truck, "dozer": dozer, "crusher": crusher}
clear()
for n, f in ALL.items():
    if not wanted() or n in wanted():
        f()
