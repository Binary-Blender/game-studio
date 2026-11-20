"""Wide backdrop strips: the dead city, the near industrial belt, the scrap
heaps and the far suburb. Flat front views with soft, low-contrast banding so
they sit back in the haze."""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403
from cutout import parent


def quads(name, rects, y, mat):
    """Many front-facing rectangles (x0, z0, x1, z1) as one mesh: windows en masse."""
    verts, faces = [], []
    for x0, z0, x1, z1 in rects:
        i = len(verts)
        verts += [(x0, y, z0), (x1, y, z0), (x1, y, z1), (x0, y, z1)]
        faces.append((i, i + 1, i + 2, i + 3))
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(mat)
    return obj


def broken_top(x0, x1, top, rnd, bite=0.25):
    """An outline for a building with a ragged, bombed-out roofline."""
    w = x1 - x0
    pts = [(x0, 0), (x1, 0), (x1, top - rnd.uniform(0, bite) * w)]
    for i in range(rnd.randint(3, 6), 0, -1):
        pts.append((x0 + w * i / 7, top - rnd.uniform(0.0, bite * 1.6) * w))
    pts.append((x0, top - rnd.uniform(0, bite) * w))
    return pts


def city(width, seed, colors, window, tall, wide, y=0.0, lit=0.0):
    rnd = random.Random(seed)
    mats = [paint(c, grime=c, scale=0.6, seed=i, bands=2, shadow=0.8) for i, c in enumerate(colors)]
    win_rects, lit_rects = [], []
    x = -width / 2
    while x < width / 2:
        w = rnd.uniform(*wide)
        h = rnd.uniform(*tall)
        mat = rnd.choice(mats)
        d = rnd.uniform(0.0, 3.0)
        kind = rnd.random()
        if kind < 0.5:
            slab("bldg", broken_top(x, x + w, h, rnd), 1.0, y + d, mat)
        else:
            slab("bldg", [(x, 0), (x + w, 0), (x + w, h), (x, h)], 1.0, y + d, mat)
            if rnd.random() < 0.4:
                cyl("mast", w * 0.02 + 0.08, h * 0.25, (x + w * rnd.uniform(0.3, 0.7), y + d + 0.5, h * 1.12), mat, verts=6)
            if rnd.random() < 0.25:
                C.sphere("dome", w * 0.3, (x + w / 2, y + d + 0.5, h), mat, scale=(1, 0.4, 0.6))
        # Windows in a grid, plenty missing.
        ww, wh = max(0.35, w / 14), 0.7
        for wz in [1.5 + k * 2.2 for k in range(int((h - 2.5) / 2.2))]:
            for wx in [x + 0.6 + k * ww * 2 for k in range(int((w - 1.0) / (ww * 2)))]:
                if rnd.random() < 0.6:
                    (lit_rects if rnd.random() < lit else win_rects).append((wx, wz, wx + ww, wz + wh))
        x += w + rnd.uniform(-0.5, 1.5)
    quads("windows", win_rects, y - 0.02, flat(window, shadow=0.95, bands=2))
    if lit_rects:
        quads("lit", lit_rects, y - 0.02, glow("#ffcf7a", 1.5))


@asset("skyline_far", 820, yaw=0, pitch=0)
def _():
    # A paler row behind first: aerial perspective, and no gaps to the sky.
    city(92, 12, ["#7a838c", "#737d87"], "#68717b", tall=(12, 24), wide=(5, 12), y=6.0)
    city(90, 11, ["#5d6772", "#56606b", "#646d77"], "#47505a", tall=(9, 30), wide=(4, 10))
    # One tower snapped in half and leaning on its neighbour.
    rnd = random.Random(5)
    slab("lean", broken_top(0, 5, 22, rnd), 1.0, 1.5, paint("#5a6470", scale=0.6, bands=2, shadow=0.8)).rotation_euler = (0, math.radians(-14), 0)


@asset("skyline_near", 700, yaw=0, pitch=0)
def _():
    city(80, 23, ["#4a4440", "#524a44", "#433d39"], "#2f2b28", tall=(4, 13), wide=(5, 14))
    m = paint("#4a4440", scale=0.8, bands=2, shadow=0.75, seed=3)
    # Smokestacks, a water tower and a gas holder: the industrial belt.
    for x, h in ((-22, 22), (-19, 19), (14, 24)):
        cyl("stack", 0.9, h, (x, -1.0, h / 2), m, verts=12)
        cyl("stack_lip", 1.05, 0.5, (x, -1.0, h), paint("#3a3532", bands=2, shadow=0.75), verts=12)
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl("wt_leg", 0.15, 10, (30 + sx * 1.4, -1 + sy * 1.4, 5), m, verts=6)
    cyl("wt_tank", 2.6, 3.2, (30, -1, 11.2), m, verts=16)
    C.sphere("wt_cap", 2.6, (30, -1, 12.8), m, scale=(1, 1, 0.35))
    cyl("gas_holder", 6.5, 9, (-34, 0, 4.5), paint("#524a44", scale=0.8, bands=2, shadow=0.75, seed=4), verts=24)


@asset("scrap_heaps", 640, yaw=0, pitch=2)
def _():
    rnd = random.Random(7)
    mats = [paint(c, grime="#2c2622", rust=0.3, scale=1.5, seed=i, bands=2, shadow=0.7)
            for i, c in enumerate(("#3b332d", "#45392f", "#4d3c30"))]
    width = 70
    x = -width / 2
    while x < width / 2:
        hw, hh = rnd.uniform(3, 6), rnd.uniform(2.5, 6.5)
        pts = [(x - hw, 0)]
        for i in range(1, 9):
            px = x - hw + 2 * hw * i / 9
            pts.append((px, max(0.2, hh * math.sin(math.pi * i / 9) + rnd.uniform(-0.6, 0.6))))
        pts.append((x + hw, 0))
        slab("heap", pts, 2.0, rnd.uniform(0, 2), rnd.choice(mats))
        # Junk poking out of the heap: girders, a car door, tyres, a robot arm.
        for k in range(4):
            px = x + rnd.uniform(-hw * 0.7, hw * 0.7)
            pz = hh * 0.6 * rnd.uniform(0.4, 1.0)
            choice = rnd.random()
            if choice < 0.4:
                box("girder", (rnd.uniform(1.5, 3.5), 0.3, 0.3), (px, -0.2, pz), rnd.choice(mats),
                    rot=(0, rnd.uniform(-0.9, 0.9), 0))
            elif choice < 0.65:
                C.torus("tyre", 0.5, 0.18, (px, -0.2, pz), paint("#262523", bands=2, shadow=0.7),
                        rot=(math.radians(90), rnd.uniform(-0.6, 0.6), 0))
            elif choice < 0.85:
                box("panel", (1.2, 0.1, 0.9), (px, -0.2, pz), paint(rnd.choice(("#6f8a8a", "#8a6a52", "#7a7f60")),
                                                                    rust=0.5, bands=2, shadow=0.7, seed=k),
                    rot=(0, rnd.uniform(-0.8, 0.8), 0))
            else:
                cyl("arm", 0.18, 2.4, (px, -0.2, pz + 0.8), rnd.choice(mats), rot=(0, rnd.uniform(-0.7, 0.7), 0), verts=8)
                C.sphere("claw", 0.35, (px, -0.2, pz + 2.0), rnd.choice(mats))
        x += hw * rnd.uniform(1.0, 1.6)
    # A crane with its jib dropped, and two pylons that lean.
    m = paint("#3b332d", bands=2, shadow=0.7)
    box("crane_mast", (0.5, 0.5, 11), (-12, 0.5, 5.5), m)
    box("crane_jib", (9, 0.4, 0.4), (-8.2, 0.5, 10.2), m, rot=(0, math.radians(-12), 0))
    cyl("crane_line", 0.03, 4, (-4.3, 0.5, 7.4), m, verts=4)
    for px, lean in ((10, 7), (24, -9)):
        pylon = slab("pylon", [(-1.5, 0), (-0.3, 13), (0.3, 13), (1.5, 0), (0.9, 0), (0, 10), (-0.9, 0)], 0.3, 1.0, m)
        for z, w in ((12.0, 3.2), (9.5, 2.4)):
            parent(box("arm", (w, 0.2, 0.25), (0, 1.0, z), m), pylon)
        pylon.location = (px, 0, 0)
        pylon.rotation_euler = (0, math.radians(lean), 0)


@asset("suburb_far", 640, yaw=0, pitch=3)
def _():
    rnd = random.Random(31)
    # A grey tree line behind the houses ties the strip together.
    tl = [(-41, 0)]
    for i in range(83):
        tl.append((-41 + i, 3.2 + 1.2 * abs(math.sin(i * 0.9)) + rnd.uniform(0, 0.8)))
    tl.append((41, 0))
    slab("treeline", tl, 1.0, 9.0, paint("#7d7f78", grime="#6c6e68", scale=0.6, bands=2, shadow=0.85))
    pastels = ["#a89f94", "#9fa6a0", "#a6a08f", "#a8988f", "#99a0a6"]
    roofs = ["#6f655c", "#665e58", "#5f5a55"]
    width = 80
    x = -width / 2
    while x < width / 2:
        w = rnd.uniform(4, 7)
        h = rnd.uniform(2.6, 3.4)
        d = rnd.uniform(0, 6)
        m = paint(rnd.choice(pastels), scale=0.8, seed=int(x), bands=2, shadow=0.8)
        slab("house", [(x, 0), (x + w, 0), (x + w, h), (x, h)], 1.0, d, m)
        rh = rnd.uniform(1.4, 2.2)
        slab("roof", [(x - 0.4, h), (x + w + 0.4, h), (x + w / 2, h + rh)], 1.0, d - 0.05,
             paint(rnd.choice(roofs), scale=0.8, bands=2, shadow=0.8, seed=int(x) + 1))
        if rnd.random() < 0.5:
            box("chimney", (0.5, 0.5, 1.2), (x + w * 0.7, d + 0.5, h + rh * 0.6), m)
        for k in range(2):
            box("win", (0.7, 0.05, 0.8), (x + w * (0.3 + 0.4 * k), d - 0.03, h * 0.55), flat("#4f5459", bands=2, shadow=0.9))
        if rnd.random() < 0.6:
            # A dead tree: trunk and a few bare limbs.
            tm = paint("#5a524a", bands=2, shadow=0.8)
            tx = x + w + 0.6
            cyl("trunk", 0.18, 5, (tx, d - 0.5, 2.5), tm, verts=6)
            for k in range(4):
                cyl("limb", 0.07, 2.2, (tx + rnd.uniform(-0.6, 0.6), d - 0.5, 3.6 + k * 0.4), tm,
                    rot=(0, rnd.uniform(-0.9, 0.9), 0), verts=5)
        x += w + rnd.uniform(1.5, 3.5)
    # The water tower and the church steeple that every 1950s town had.
    m = paint("#9fa6a0", bands=2, shadow=0.8, seed=99)
    for sx in (-1, 1):
        cyl("leg", 0.12, 9, (18 + sx * 1.2, 6, 4.5), m, verts=6)
    C.sphere("tank", 2.2, (18, 6, 10.5), m, scale=(1, 1, 0.8))
    slab("steeple", [(-1.2, 0), (1.2, 0), (1.2, 7), (0, 11), (-1.2, 7)], 1.0, 5, paint("#b0a898", bands=2, shadow=0.8)
         ).location = (-20, 0, 0)
