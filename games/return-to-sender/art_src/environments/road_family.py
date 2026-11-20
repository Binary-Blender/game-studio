"""The dead road out of Depot Seven, the broken bridge and the relay tower (Chapter 1)."""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403


def rebar(x, y, z, n, length=0.6, seed=0, spread=0.5):
    rnd = random.Random(seed)
    m = flat("#5a3a2a", shadow=0.6)
    for i in range(n):
        cyl("rebar", 0.02, length * rnd.uniform(0.6, 1.2),
            (x + rnd.uniform(-spread, spread), y + rnd.uniform(-0.1, 0.1), z + rnd.uniform(-0.1, 0.1)),
            m, rot=(rnd.uniform(-0.4, 0.4), rnd.uniform(0.6, 1.2) * rnd.choice((-1, 1)), 0), verts=8)


@asset("titan_head", 900, yaw=14, pitch=8)
def _():
    hull = paint("#7a6150", grime="#4d3f34", rust=0.45, streaks=0.4, scale=0.8, seed=1)
    plate = paint("#5f5045", grime="#3e342c", rust=0.5, scale=1.2, seed=2)
    dark = flat("#141210", shadow=0.9)
    dome = C.sphere("dome", 2.6, (0, 0.6, 1.2), hull, scale=(1.25, 1.0, 1.0))
    cut_below(dome)
    # Brow ridge and the jaw grille, the whole head tipped onto its side a little.
    brow = box("brow", (5.2, 0.9, 0.55), (0, -1.7, 2.35), plate, bevel=0.12, rot=(0, math.radians(-6), 0))
    for side in (-1, 1):
        sock = C.sphere(f"socket{side}", 0.75, (side * 1.25, -1.95, 1.6), dark, scale=(1.3, 0.5, 0.75))
    C.sphere("eye_glow", 0.28, (1.25, -2.25, 1.55), glow("#e2553c", 2.5))
    C.sphere("eye_dead", 0.28, (-1.25, -2.25, 1.6), flat("#3a2a24"))
    jaw = box("jaw", (3.2, 0.7, 0.9), (0, -1.9, 0.45), plate, bevel=0.08)
    for i in range(9):
        box(f"grille{i}", (0.1, 0.1, 0.7), (-1.3 + i * 0.32, -2.27, 0.48), dark)
    # Seams, a bent antenna, a crack, moss, a nest in the dead socket.
    box("seam", (0.12, 0.05, 3.0), (0.2, -2.0, 2.4), flat("#3e342c"), rot=(math.radians(-25), 0, 0))
    cyl("antenna", 0.07, 2.4, (2.0, 0.4, 4.0), plate, rot=(0, math.radians(40), math.radians(20)))
    C.sphere("antenna_tip", 0.14, (2.75, 0.2, 4.95), plate)
    for x, z in ((-1.8, 3.1), (0.8, 3.5), (2.6, 2.2)):
        moss(x, -1.4, z, 0.5, seed=int(x * 10))
    nest = paint("#7a5a3a", grime="#4d3a26", scale=12, seed=9)
    C.torus("nest", 0.32, 0.12, (-1.25, -2.15, 1.25), nest, rot=(math.radians(80), 0, 0))
    mound = paint("#5a4636", grime="#3e3024", scale=3, seed=3)
    for i, x in enumerate((-3.0, -1.6, 0.4, 2.2, 3.4)):
        C.sphere(f"mound{i}", 1.0, (x, -1.0 - (i % 2) * 0.6, 0.0), mound, scale=(1.4, 0.9, 0.45))
    debris(-4, 4, -3.2, -2.4, 16, seed=4)


@asset("road_sign", 640, yaw=10, pitch=4)
def _():
    pole = paint("#6d706b", rust=0.5, streaks=0.5, seed=1)
    board = paint("#3e6b4f", grime="#2b4a37", rust=0.35, scale=2, seed=2)
    white = flat("#e8e0cc", shadow=0.8)
    cyl("pole_l", 0.07, 2.6, (-0.7, 0, 1.3), pole)
    cyl("pole_r", 0.07, 2.2, (0.75, 0, 1.1), pole, rot=(0, math.radians(14), 0))
    sign = box("board", (2.2, 0.08, 1.1), (0.05, -0.1, 2.25), board, bevel=0.04, rot=(0, math.radians(-9), 0))
    box("border", (2.3, 0.06, 1.2), (0.05, -0.07, 2.25), white, rot=(0, math.radians(-9), 0))
    # An arrow and a shield shape instead of words.
    slab("arrow", [(-0.55, -0.06), (0.15, -0.06), (0.15, -0.22), (0.5, 0.05), (0.15, 0.32), (0.15, 0.16), (-0.55, 0.16)],
         0.03, -0.2, white).location = (0.15, 0, 2.15)
    slab("shield", [(-0.18, 0.2), (0.18, 0.2), (0.18, -0.05), (0.0, -0.22), (-0.18, -0.05)], 0.03, -0.2,
         flat("#3a5a8c")).location = (-0.62, 0, 2.38)
    for i in range(5):
        C.sphere(f"hole{i}", 0.035, (-0.4 + i * 0.27, -0.2, 2.0 + (i % 2) * 0.35), flat(SOOT))


@asset("wrecked_car", 600, yaw=16, pitch=8)
def _():
    paintc = paint("#7fa6a0", grime="#56746f", rust=0.4, streaks=0.2, scale=1.8, seed=1)
    chrome = paint("#a9aea8", rust=0.4, seed=2)
    dark = flat("#151718", shadow=0.85)
    box("body", (4.4, 1.8, 0.8), (0, 0, 0.75), paintc, bevel=0.3)
    box("cabin", (2.3, 1.6, 0.75), (-0.2, 0, 1.45), paintc, bevel=0.3)
    box("win_side", (1.9, 1.62, 0.5), (-0.2, 0, 1.5), dark, bevel=0.15)
    box("pillar", (0.12, 1.66, 0.55), (-0.2, 0, 1.5), paintc)
    box("bumper_f", (0.2, 1.9, 0.22), (2.25, 0, 0.45), chrome, bevel=0.06)
    box("bumper_r", (0.2, 1.9, 0.22), (-2.25, 0, 0.45), chrome, bevel=0.06)
    box("fin", (0.9, 0.12, 0.35), (-1.8, -0.85, 1.15), paintc, bevel=0.06, rot=(0, math.radians(-12), 0))
    C.sphere("lamp", 0.16, (2.2, -0.6, 0.85), flat("#c9c2a0"))
    for x in (-1.4, 1.4):
        C.torus(f"arch{x}", 0.42, 0.07, (x, -0.9, 0.42), dark, rot=(math.radians(90), 0, 0))
        box(f"block{x}", (0.4, 0.4, 0.35), (x, -0.5, 0.17), paint(CONCRETE, seed=3))
    box("hood_up", (1.3, 1.6, 0.06), (1.5, 0, 1.45), paintc, rot=(0, math.radians(-38), 0))
    moss(0.2, -0.3, 1.85, 0.35, seed=5)
    for i, x in enumerate((-2.0, -0.4, 0.9, 2.3)):
        grass_tuft(x, -1.0, n=9, height=0.55, seed=6 + i)


@asset("bridge_broken", 900, yaw=8, pitch=6)
def _():
    concrete = paint(CONCRETE, grime="#6b655c", rust=0.15, streaks=0.4, scale=1.0, seed=1, rust_color="#5f574c")
    rail = paint("#8c9290", rust=0.5, seed=2)
    asphalt = paint("#3a3836", seed=3)
    # Deck: whole on the left, snapped and sagging on the right.
    slab("deck_a", [(-7, 4.0), (1.2, 4.0), (1.6, 3.6), (1.1, 3.3), (1.4, 2.9), (-7, 2.9)], 2.4, -1.2, concrete)
    box("asphalt", (8.2, 2.4, 0.08), (-2.9, 0, 4.04), asphalt)
    slab("deck_b", [(2.2, 2.1), (3.0, 2.6), (2.7, 3.0), (3.3, 3.3), (8.0, 1.4), (8.0, 0.4)], 2.4, -1.2, concrete)
    for x in (-5.5, -1.0):
        box(f"pier{x}", (1.0, 1.4, 2.9), (x, 0, 1.45), concrete, bevel=0.05)
        box(f"cap{x}", (1.6, 2.2, 0.35), (x, 0, 2.75), concrete)
    box("pier_broken", (1.0, 1.4, 1.6), (5.6, 0, 0.8), concrete, rot=(0, math.radians(6), 0))
    for i in range(12):
        x = -6.8 + i * 0.7
        if x < 1.0:
            box(f"post{i}", (0.08, 0.08, 0.6), (x, -1.15, 4.3), rail)
    box("rail_top", (7.9, 0.1, 0.12), (-2.9, -1.15, 4.55), rail)
    box("rail_bent", (1.8, 0.1, 0.12), (1.6, -1.15, 4.1), rail, rot=(0, math.radians(35), 0))
    rebar(1.4, -0.8, 3.2, 9, seed=7, spread=0.3)
    rebar(2.6, -0.8, 2.7, 7, seed=8, spread=0.3)
    for x, L in [(-6.2, 1.8), (-3.4, 2.2), (-0.6, 1.6)]:
        rust_streak(x, -1.22, 3.9, L, color="#6b5d4e")
    moss(-6.5, -1.3, 2.95, 0.5, seed=9)
    debris(2, 8, -1.6, -0.6, 18, seed=10)


@asset("rubble_pile", 512, yaw=12, pitch=12)
def _():
    rnd = random.Random(4)
    mats = [paint(CONCRETE, grime="#6b655c", scale=3, seed=i) for i in range(3)] + [paint("#8f4a32", scale=5, seed=9)]
    for i in range(16):
        s = rnd.uniform(0.25, 0.6) * (1.2 if i < 5 else 0.8)
        x = rnd.uniform(-0.9, 0.9)
        h = max(0.0, 0.9 - abs(x)) * 0.9
        box(f"chunk{i}", (s * 1.4, s, s * 0.8), (x, rnd.uniform(-0.3, 0.3), h * rnd.uniform(0.4, 1.0) + s * 0.3),
            rnd.choice(mats), bevel=0.02, rot=(rnd.uniform(-0.5, 0.5), rnd.uniform(-0.6, 0.6), rnd.uniform(0, 3)))
    rebar(0, -0.2, 1.0, 6, length=0.9, seed=5, spread=0.6)
    box("beam", (2.2, 0.25, 0.25), (0.1, -0.35, 0.7), paint("#6d706b", rust=0.6, seed=6), rot=(0, math.radians(-20), 0.2))


@asset("gate_slot", 640, yaw=8, pitch=4)
def _():
    steel = paint("#6c7a7c", grime="#4a5557", rust=0.4, streaks=0.5, scale=1.5, seed=1)
    frame = paint("#4a5036", grime="#33372a", rust=0.3, seed=2)
    dark = flat("#0f0f0f", shadow=0.95)
    hazard = flat("#c9a23a")
    for x in (-1.9, 1.9):
        box(f"post{x}", (0.35, 0.35, 2.7), (x, 0, 1.35), frame, bevel=0.03)
    box("lintel", (4.2, 0.4, 0.3), (0, 0, 2.7), frame)
    box("leaf", (3.4, 0.15, 2.3), (0, 0, 1.35), steel, bevel=0.02)
    for i in range(5):
        box(f"rib{i}", (0.1, 0.2, 2.3), (-1.4 + i * 0.7, -0.06, 1.35), frame)
    # The slot: just tall enough for something folded flat.
    box("slot", (1.4, 0.2, 0.18), (0.4, -0.04, 0.32), dark)
    box("slot_lip", (1.5, 0.22, 0.05), (0.4, -0.06, 0.43), paint(BRASS, rust=0.3, seed=3))
    hazard_band(-1.7, 1.7, 2.05, 2.4, -0.09)
    box("chain", (0.5, 0.05, 0.06), (-0.05, -0.12, 1.3), flat("#8c9290"))
    box("padlock", (0.16, 0.08, 0.2), (0.2, -0.14, 1.2), paint(BRASS, seed=4), bevel=0.03)


@asset("relay_tower", 1100, yaw=10, pitch=6, frames=2, fps=1.5, anims={"idle": [0, 1]})
def _():
    steel = paint("#8a5a3e", grime="#5e3c2a", rust=0.5, scale=2, seed=1)
    white = paint("#d9d2c0", grime="#a49a86", rust=0.3, seed=2)
    H, base, top = 12.0, 1.6, 0.45
    levels = 8
    # Four tapering legs with alternating red/white sections, X bracing every level.
    for sx in (-1, 1):
        for sy in (-1, 1):
            for k in range(levels):
                z0, z1 = H * k / levels, H * (k + 1) / levels
                w0 = base + (top - base) * k / levels
                w1 = base + (top - base) * (k + 1) / levels
                p0 = (sx * w0, sy * w0, z0)
                p1 = (sx * w1, sy * w1, z1)
                mid = tuple((a + b) / 2 for a, b in zip(p0, p1))
                L = math.dist(p0, p1)
                tilt = math.atan2(w0 - w1, z1 - z0)
                cyl("leg", 0.07, L, mid, white if k % 2 else steel, rot=(-sy * tilt, sx * tilt, 0), verts=8)
    for k in range(levels):
        z0, z1 = H * k / levels, H * (k + 1) / levels
        w0 = base + (top - base) * k / levels
        w1 = base + (top - base) * (k + 1) / levels
        wm = (w0 + w1) / 2
        L = math.hypot(2 * wm, z1 - z0)
        ang = math.atan2(z1 - z0, 2 * wm)
        for sgn in (-1, 1):
            box("brace", (L, 0.05, 0.05), (0, -wm, (z0 + z1) / 2), steel, rot=(0, sgn * ang, 0))
        box("ring", (2 * w1, 0.06, 0.06), (0, -w1, z1), steel)
    # Platform, dishes, a cabin at the foot.
    box("platform", (2.4, 2.4, 0.1), (0, 0, H * 0.62), steel)
    for s in (-1, 1):
        box("rail", (2.4, 0.04, 0.5), (0, s * 1.2, H * 0.62 + 0.3), steel)
    dish = paint("#cfc8b6", grime="#9c9482", rust=0.2, seed=3)
    C.sphere("dish1", 0.75, (0.9, -0.7, H * 0.72), dish, scale=(0.35, 1.0, 1.0)).rotation_euler = (0, 0, math.radians(-30))
    C.sphere("dish2", 0.55, (-0.6, -0.5, H * 0.45), dish, scale=(0.35, 1.0, 1.0)).rotation_euler = (0, 0, math.radians(200))
    cyl("mast", 0.06, 2.2, (0, 0, H + 1.1), white)
    lamp_on = C.sphere("lamp_on", 0.2, (0, 0, H + 2.25), glow("#ff4a2a", 5.0))
    halo = C.sphere("lamp_halo", 0.42, (0, 0.05, H + 2.25), glow("#ff7a4a", 1.2))
    lamp_off = C.sphere("lamp_off", 0.2, (0, 0, H + 2.25), flat("#5a1a12"))
    lamp_off.hide_render = True
    cabin = paint("#9a8670", grime="#6e5d4c", rust=0.2, streaks=0.4, seed=4)
    box("cabin", (2.2, 1.8, 2.0), (2.3, 0.4, 1.0), cabin, bevel=0.03)
    box("cabin_roof", (2.5, 2.1, 0.15), (2.3, 0.4, 2.05), paint("#5c4a3c", rust=0.4, seed=5))
    box("cabin_door", (0.7, 0.06, 1.5), (2.6, -0.52, 0.75), paint(POSTAL, rust=0.3, seed=6))
    windows(1.6, 2.1, 1.1, 1.7, -0.5, 1, 1, broken=1.0, seed=7, w=0.4, h=0.4)
    cyl("cable", 0.03, 5.5, (1.3, -0.2, 4.0), flat("#1d1d1b"), rot=(0, math.radians(-14), 0), verts=6)

    def pose(i):
        lamp_on.hide_render = i == 1
        halo.hide_render = i == 1
        lamp_off.hide_render = i == 0
    return {"pose": pose}
