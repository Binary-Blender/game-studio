"""Renders a stage's ground as square slices: art/ground/<art>/slice_NN.png, slice 0 at the
start of the stage. The whole stage is built as one long Blender scene (so the slices
join seamlessly and shadows cross their edges) and the camera steps up it.

    B=<local copy of Blender 5.2.4>/blender.exe
    flock /tmp/binary-blender-gpu.lock $B -b --factory-startup \
        -P '...\\art_src\\ground.py' -- scrap_coast [first_slice last_slice]

It reads data/stages/<stage>.json for the zones and the road, so what's drawn matches
where the game puts boats, turrets and crawlers. 1 Blender unit = 10 playfield units;
the playfield is 54 units wide, and ground distance d is Blender y = d / 10.
"""

import json
import math
import os
import random
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from kit import box, cylinder, mat, rod, slab, water  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
WIDTH = 54.0


def load_stage(stage_id):
    with open(os.path.join(HERE, "..", "data", "stages", stage_id + ".json")) as f:
        return json.load(f)


def zone(stage, name):
    for z in stage["zones"]:
        if z[0] == name:
            return z[1] / 10.0, z[2] / 10.0
    raise KeyError(name)


def road_x(stage, y):
    r = stage["road"]
    d = y * 10.0
    return (r["x"] + r["amp"] * math.sin((d - r["from"]) / r["period"] * math.tau)) / 10.0


# --- Scrap Coast ---------------------------------------------------------------------------

def scrap_coast(stage):
    rnd = random.Random(5)
    length = stage["ground"]["slices"] * stage["ground"]["slice"] / 10.0
    sea = water("#2c3a3f", scale=1.2, bump=0.4)
    sand = mat("#857c6a", rough=0.9, grime=0.45, scale=0.35)
    wet = mat("#5c574c", rough=0.35, grime=0.3, scale=0.5)
    dirt = mat("#6e6a5f", rough=0.92, grime=0.5, scale=0.3)
    concrete = mat("#7f7b73", rough=0.85, grime=0.45, scale=0.4)
    asphalt = mat("#38393b", rough=0.8, grime=0.35, scale=0.6)
    rust = mat("#7a4528", rough=0.75, metal=0.4, grime=0.7, scale=0.8)
    rust2 = mat("#5e4636", rough=0.8, metal=0.3, grime=0.6, scale=0.9)
    hull_grey = mat("#5a5f62", rough=0.7, metal=0.4, grime=0.75, scale=0.7)
    oil = mat("#141516", rough=0.12, metal=0.2)
    foam = mat("#c9cdc8", rough=0.9)
    yellow = mat("#b8952e", rough=0.6)
    white = mat("#c8c6bf", rough=0.7)
    dark = mat("#2b2d30", rough=0.7, metal=0.5)

    # The sea under everything.
    slab([(-2, -2), (WIDTH + 2, -2), (WIDTH + 2, length + 2), (-2, length + 2)], -0.2, 0.0, sea, 0.0)

    surf0, surf1 = zone(stage, "surf")
    docks0, docks1 = zone(stage, "docks")

    def shore(x):
        return surf0 + 12 + 5 * math.sin(x * 0.21) + 2.5 * math.sin(x * 0.57 + 1.3)

    # The land: from the shore up to the docks, its sea edge ragged.
    edge = [(x, shore(x)) for x in [i * 1.5 for i in range(37)]]
    land = edge + [(WIDTH + 2, docks0), (-2, docks0)]
    land[0] = (-2, shore(0))
    land[-3] = (WIDTH + 2, shore(WIDTH))
    slab(land, 0.0, 0.35, sand, 0.15)
    wet_band = edge + [(WIDTH + 2, shore(WIDTH) + 3.5)] + [(x, shore(x) + 3.0 + 1.2 * math.sin(x * 0.9)) for x in reversed([i * 1.5 for i in range(37)])]
    slab(wet_band, 0.0, 0.37, wet, 0.0)
    # Surf: broken lines of foam just off the shore.
    for row in range(4):
        x = -1.0
        while x < WIDTH:
            seg = rnd.uniform(2.0, 6.0)
            y = shore(x) - 1.2 - row * 1.8 + rnd.uniform(-0.3, 0.3)
            if rnd.random() < 0.75:
                box((seg, 0.35 - row * 0.06, 0.05), (x + seg / 2, y, 0.0), foam, 0.0, rot=rnd.uniform(-0.08, 0.08))
            x += seg + rnd.uniform(0.5, 2.5)

    # Out at sea: a few floating hulks, buoys, an oil slick.
    for _ in range(9):
        x, y = rnd.uniform(4, 50), rnd.uniform(20, surf0 - 6)
        hull(x, y, rnd.uniform(5, 9), rnd.uniform(1.4, 2.2), rnd.uniform(0, math.pi), rnd, hull_grey, rust, dark, z0=-0.1, height=0.7)
    for _ in range(18):
        x, y = rnd.uniform(2, 52), rnd.uniform(5, surf0)
        cylinder(0.35, 0.5, (x, y, -0.1), mat("#b8452e", rough=0.6), segments=12)
    for _ in range(6):
        blob(rnd.uniform(4, 50), rnd.uniform(10, surf0 - 4), rnd.uniform(2, 5), 0.01, oil, rnd)

    # The breaker's beach: hulks on the sand, debris, oil.
    beach0, beach1 = zone(stage, "beach")
    for _ in range(15):
        x, y = rnd.uniform(3, 51), rnd.uniform(beach0 + 2, beach1)
        hull(x, y, rnd.uniform(9, 22), rnd.uniform(2.6, 5.0), rnd.uniform(0, math.pi), rnd, rnd.choice([hull_grey, rust2]), rust, dark)
    for _ in range(160):
        x, y = rnd.uniform(1, 53), rnd.uniform(shore(27) + 3, beach1 + 6)
        s = rnd.uniform(0.3, 1.2)
        box((s, s * rnd.uniform(0.5, 2.0), s * 0.5), (x, y, 0.35), rnd.choice([rust, rust2, hull_grey, dark]), 0.02, rot=rnd.uniform(0, math.pi))
    for _ in range(10):
        blob(rnd.uniform(4, 50), rnd.uniform(beach0, beach1), rnd.uniform(1.5, 3.5), 0.36, oil, rnd)
    for _ in range(5):
        x, y = rnd.uniform(5, 49), rnd.uniform(beach0, beach1)
        a = rnd.uniform(0, math.pi)
        rod((x, y, 0.6), (x + 9 * math.cos(a), y + 9 * math.sin(a), 0.6), 0.35, rust)

    # The flats: puddles of sea water left on the sand, pipes, a fallen crane.
    flats0, flats1 = zone(stage, "flats")
    for _ in range(22):
        blob(rnd.uniform(2, 52), rnd.uniform(flats0 - 4, flats1), rnd.uniform(1.5, 5.0), 0.36, water("#36464a", scale=2.0, bump=0.2), rnd)
    for _ in range(4):
        x, y = rnd.uniform(5, 49), rnd.uniform(flats0, flats1)
        a = rnd.uniform(0, math.pi)
        rod((x, y, 0.7), (x + 14 * math.cos(a), y + 14 * math.sin(a), 0.7), 0.5, rust2)
    lattice(14, flats0 + 30, 26, rust, rnd)

    # The coast road: dirt ground, the road with its lines, containers and fences.
    road0, road1 = zone(stage, "road")
    slab([(-2, road0 - 4), (WIDTH + 2, road0 - 4), (WIDTH + 2, docks0), (-2, docks0)], 0.0, 0.38, dirt, 0.1)
    r = stage["road"]
    y0, y1 = r["from"] / 10.0, r["to"] / 10.0
    half = r["width"] / 20.0
    step = 1.0
    ys = [y0 + i * step for i in range(int((y1 - y0) / step) + 1)]
    left = [(road_x(stage, y) - half, y) for y in ys]
    right = [(road_x(stage, y) + half, y) for y in reversed(ys)]
    slab(left + right, 0.0, 0.42, asphalt, 0.0)
    for i, y in enumerate(ys[:-1]):
        x0, x1 = road_x(stage, y), road_x(stage, y + step)
        ang = math.atan2(step, x1 - x0) - math.pi / 2
        if i % 3 == 0:
            box((0.18, 1.6, 0.02), ((x0 + x1) / 2, y + step / 2, 0.42), yellow, 0.0, rot=ang)
        for side in (-1, 1):
            box((0.12, step + 0.05, 0.02), ((x0 + x1) / 2 + side * (half - 0.35), y + step / 2, 0.42), white, 0.0, rot=ang)
    placed = []
    for _ in range(46):
        y = rnd.uniform(road0, road1)
        side = rnd.choice([-1, 1])
        x = road_x(stage, y) + side * rnd.uniform(half + 3, half + 16)
        if not 1 < x < 53 or any(math.hypot(x - px, y - py) < 8.5 for px, py in placed):
            continue
        placed.append((x, y))
        containers(x, y, rnd.randint(1, 3), rnd.choice([0, math.pi / 2]) + rnd.uniform(-0.1, 0.1), 0.38, rnd)
    for side in (-1, 1):
        fy = road0
        while fy < road1:
            x = road_x(stage, fy) + side * (half + 1.5)
            rod((x, fy, 0.38), (x, fy, 1.4), 0.08, dark, segments=6)
            fy += 3.0
    for _ in range(6):
        y = rnd.uniform(road0 + 10, road1 - 10)
        side = rnd.choice([-1, 1])
        x = road_x(stage, y) + side * rnd.uniform(half + 18, half + 24)
        if 4 < x < 50 and not any(math.hypot(x - px, y - py) < 11 for px, py in placed):
            placed.append((x, y))
            warehouse(x, y, rnd.uniform(8, 12), rnd.uniform(6, 9), rnd, rnd.random() < 0.5)

    # The docks: concrete quays and piers with water between, cranes, containers.
    basin0, basin1 = zone(stage, "basin")
    slab([(-2, docks0), (WIDTH + 2, docks0), (WIDTH + 2, docks0 + 25), (-2, docks0 + 25)], 0.0, 0.7, concrete, 0.1)
    pier_top = basin0
    for x0 in (0.0, 16.0, 32.0, 46.0):
        slab([(x0, docks0 + 24), (x0 + 8, docks0 + 24), (x0 + 8, pier_top), (x0, pier_top)], 0.0, 0.7, concrete, 0.1)
    slab([(-2, basin0), (5, basin0), (5, basin1 + 4), (-2, basin1 + 4)], 0.0, 0.7, concrete, 0.1)
    slab([(49, basin0), (WIDTH + 2, basin0), (WIDTH + 2, basin1 + 4), (49, basin1 + 4)], 0.0, 0.7, concrete, 0.1)
    for y in range(int(docks0) + 2, int(docks0 + 25), 4):
        box((WIDTH + 4, 0.06, 0.02), (WIDTH / 2, y, 0.7), mat("#5f5c56", rough=0.9), 0.0)
    # Container rows on the quay, in a grid so they never cross.
    for row in range(3):
        for col in range(7):
            if rnd.random() < 0.7:
                containers(3.5 + col * 7.6, docks0 + 4 + row * 7.0, rnd.randint(1, 3), 0.0, 0.7, rnd, height=1.3 * rnd.randint(1, 2))
    for x in (4.0, 20.0, 36.0, 50.0):
        gantry(x, docks0 + 40, rust, dark, yellow)
    for x0 in (0.0, 16.0, 32.0, 46.0):
        for y in range(int(docks0 + 26), int(pier_top), 5):
            for bx in (x0 + 0.5, x0 + 7.5):
                cylinder(0.25, 0.4, (bx, y, 0.7), dark, segments=10)
    for _ in range(10):
        blob(rnd.uniform(8, 46), rnd.uniform(basin0 + 4, basin1), rnd.uniform(1.0, 3.5), 0.01, oil, rnd)
    for _ in range(8):
        x, y = rnd.uniform(8, 46), rnd.uniform(basin0 + 4, basin1)
        box((rnd.uniform(0.6, 2.0), rnd.uniform(0.4, 1.2), 0.3), (x, y, -0.05), rnd.choice([rust, rust2, hull_grey]), 0.02, rot=rnd.uniform(0, math.pi))


# --- pieces ----------------------------------------------------------------------------------

def hull(x, y, length, beam, angle, rnd, plating, rust, dark, z0=0.3, height=None):
    """A ship's hull being broken up: a pointed bow, a square stern, a deck with hatches,
    sometimes snapped in two."""
    height = height if height is not None else rnd.uniform(1.2, 2.6)
    c, s = math.cos(angle), math.sin(angle)

    def place(points, dx=0.0):
        return [(x + (px + dx) * c - py * s, y + (px + dx) * s + py * c) for px, py in points]

    half = length / 2
    snap = rnd.random() < 0.35
    parts = [(-half, half)] if not snap else [(-half, -0.6), (0.6, half)]
    for a, b in parts:
        pts = []
        if b >= half:
            pts += [(b - beam * 0.9, beam / 2), (b, 0), (b - beam * 0.9, -beam / 2)]
        else:
            pts += [(b, beam / 2 * 0.9), (b, -beam / 2 * 0.9)]
        pts += [(a, -beam / 2), (a, beam / 2)]
        slab(place(pts), z0, z0 + height, plating, 0.12)
    for k in range(rnd.randint(1, 4)):
        px = rnd.uniform(-half * 0.6, half * 0.5)
        size = (rnd.uniform(1.0, 2.5), beam * rnd.uniform(0.3, 0.6), rnd.uniform(0.2, 0.9))
        box(size, (x + px * c, y + px * s, z0 + height), rnd.choice([rust, dark]), 0.05, rot=angle)
    if rnd.random() < 0.5:
        px = -half * 0.6
        box((beam * 0.5, beam * 0.6, 1.6), (x + px * c, y + px * s, z0 + height), plating, 0.06, rot=angle)


def containers(x, y, count, angle, z, rnd, height=1.3):
    """A row of shipping containers side by side, each 2.4 x 6, turned together."""
    c, s = math.cos(angle), math.sin(angle)
    for k in range(count):
        colour = rnd.choice(["#7b3a2c", "#2f5d63", "#8a7333", "#4c5a3d", "#5a5f66"])
        off = (k - (count - 1) / 2) * 2.5
        box((2.4, 6.0, height), (x + off * c, y + off * s, z), mat(colour, rough=0.6, metal=0.15, grime=0.55, scale=1.2), 0.06, rot=angle)


def blob(x, y, r, z, material, rnd):
    pts = []
    n = 14
    for i in range(n):
        a = i * math.tau / n
        rr = r * rnd.uniform(0.65, 1.15)
        pts.append((x + rr * math.cos(a), y + rr * 0.7 * math.sin(a)))
    slab(pts, z - 0.01, z, material, 0.0)


def lattice(x, y, length, material, rnd):
    """A fallen crane boom: two rails with cross-bracing."""
    a = rnd.uniform(0, math.pi)
    c, s = math.cos(a), math.sin(a)
    for side in (-0.8, 0.8):
        rod((x - side * s, y + side * c, 0.9), (x + length * c - side * s, y + length * s + side * c, 0.9), 0.15, material, segments=6)
    for k in range(int(length / 2)):
        p = k * 2.0
        rod((x + p * c + 0.8 * s, y + p * s - 0.8 * c, 0.9), (x + (p + 2) * c - 0.8 * s, y + (p + 2) * s + 0.8 * c, 0.9), 0.08, material, segments=6)


def warehouse(x, y, w, d, rnd, rusty):
    roof = mat("#7a7e80" if not rusty else "#7b5a44", rough=0.7, grime=0.6, scale=0.6)
    box((w, d, 2.4), (x, y, 0.38), roof, 0.08)
    for k in range(int(w / 1.2)):
        box((0.1, d - 0.4, 0.05), (x - w / 2 + 0.6 + k * 1.2, y, 2.78), mat("#9a9d9e" if not rusty else "#946d52", rough=0.6), 0.0)
    if rnd.random() < 0.5:
        box((1.4, 1.4, 0.6), (x + w * 0.25, y - d * 0.2, 2.78), mat("#5a5e62", rough=0.6, metal=0.1), 0.04)


def gantry(x, y, rust, dark, yellow):
    """A dockside gantry crane: legs, a long boom over the water, a cab."""
    for dx in (-2.5, 2.5):
        for dy in (-3.0, 3.0):
            rod((x + dx, y + dy, 0.7), (x + dx, y + dy, 7.0), 0.25, rust, segments=8)
    box((6.0, 1.0, 0.8), (x, y - 3.0, 7.0), yellow, 0.05)
    box((6.0, 1.0, 0.8), (x, y + 3.0, 7.0), yellow, 0.05)
    box((1.2, 22.0, 0.7), (x, y + 6.0, 7.8), yellow, 0.05)
    box((1.8, 2.2, 1.2), (x, y - 1.0, 8.5), dark, 0.05)


STAGES = {"scrap_coast": scrap_coast}


if __name__ == "__main__":
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    stage_id = args[0] if args else "scrap_coast"
    stage = load_stage(stage_id)
    count = stage["ground"]["slices"]
    first = int(args[1]) if len(args) > 1 else 0
    last = int(args[2]) if len(args) > 2 else count - 1
    out = os.path.join(HERE, "..", "art", "ground", stage["ground"]["art"])
    os.makedirs(out, exist_ok=True)
    kit.reset(samples=28)
    STAGES[stage_id](stage)
    size = stage["ground"]["slice"] / 10.0
    for i in range(first, last + 1):
        kit.frame(WIDTH, size, centre=(WIDTH / 2, size * i + size / 2))
        kit.render(os.path.join(out, "slice_%02d.png" % i))
