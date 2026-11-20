"""Depot Seven and everything around it (Chapter 1)."""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403
import envkit as K


def envelope_emblem(x, y, z, w, h, paper=CREAM, ink=POSTAL):
    """The postal envelope mark, built from slabs (no text)."""
    box("env_paper", (w, 0.04, h), (x, y, z), flat(paper, shadow=0.8))
    flap = flat(ink, shadow=0.8)
    t = 0.06
    for sgn in (-1, 1):
        ang = math.atan2(h * 0.55, w / 2)
        L = math.hypot(w / 2, h * 0.55)
        box("env_flap", (L, 0.05, t), (x + sgn * w / 4, y - 0.01, z + h / 2 - h * 0.275),
            flap, rot=(0, -sgn * ang, 0))


def stencil_7(x, y, z, size, mat):
    """A stencilled seven: two bars."""
    box("s7a", (size * 0.6, 0.02, size * 0.14), (x, y, z + size * 0.43), mat)
    box("s7b", (size * 0.16, 0.02, size * 0.95), (x + size * 0.08, y, z - size * 0.02), mat,
        rot=(0, math.radians(-22), 0))


@asset("depot", 1024, yaw=12, pitch=6)
def _():
    wall = paint("#9a8670", grime="#6e5d4c", rust=0.12, streaks=0.3, scale=1.2, seed=1)
    tin = paint("#7d8a8c", grime="#5a6264", rust=0.3, streaks=0.25, scale=1.5, seed=2)
    trim = paint(POSTAL, grime="#2f5368", rust=0.25, scale=2, seed=3)
    roof = paint("#5c4a3c", grime="#3b2f26", rust=0.4, scale=1.5, seed=4)
    concrete = paint(CONCRETE, grime="#6b655c", rust=0.0, scale=2.5, seed=5)
    dark = flat("#141414", shadow=0.9)
    # Main hall and office annex.
    box("hall", (9.0, 5.0, 4.0), (0, 2.5, 2.0), wall, bevel=0.03)
    box("annex", (3.2, 4.0, 3.0), (-6.0, 2.2, 1.5), wall, bevel=0.03)
    corrugated("hall_sheet", 9.0, 1.6, 0, -0.04, 2.4, tin)
    box("band", (9.1, 0.12, 0.28), (0, -0.08, 2.35), trim)
    box("annex_band", (3.3, 0.12, 0.22), (-6.0, -0.1, 2.5), trim)
    # Roofs: low gable on the hall, flat on the annex, with a ragged gutter.
    prism("hall_roof", 9.6, 5.6, 1.6, (0, 2.5, 4.0), roof, overhang=0.15)
    box("annex_roof", (3.5, 4.3, 0.18), (-6.0, 2.2, 3.05), roof)
    box("gutter", (9.8, 0.18, 0.14), (0, -0.22, 3.98), tin)
    box("gutter_drop", (2.0, 0.16, 0.12), (4.2, -0.22, 3.7), tin, rot=(0, math.radians(18), 0))
    cyl("downpipe", 0.07, 3.9, (-4.35, -0.12, 1.95), tin)
    # The big roller door, half up, its bottom slats bent.
    box("door_dark", (3.6, 0.1, 2.9), (0.6, -0.02, 1.45), dark)
    for i in range(10):
        z = 2.9 - i * 0.14
        bend = math.radians(6) if i > 7 else 0
        box(f"slat{i}", (3.6, 0.08, 0.11), (0.6, -0.08, z), tin, rot=(0, bend * (1 if i % 2 else -1), 0))
    box("door_frame_l", (0.2, 0.2, 3.1), (-1.3, -0.08, 1.55), trim)
    box("door_frame_r", (0.2, 0.2, 3.1), (2.5, -0.08, 1.55), trim)
    box("door_head", (4.0, 0.22, 0.3), (0.6, -0.1, 3.15), trim)
    # Loading dock and steps.
    box("dock", (5.2, 1.4, 0.75), (0.6, -0.6, 0.375), concrete, bevel=0.02)
    for i in range(3):
        box(f"step{i}", (1.2, 0.35, 0.25 * (i + 1)), (3.9, -1.0 + i * 0.3, 0.125 * (i + 1)), concrete)
    box("bumper_l", (0.3, 0.15, 0.4), (-1.2, -1.35, 0.4), flat(SOOT))
    box("bumper_r", (0.3, 0.15, 0.4), (2.4, -1.35, 0.4), flat(SOOT))
    # Windows: high hall row, office row.
    windows(-4.2, -1.8, 3.0, 3.8, -0.06, 1, 2, broken=0.5, seed=11, w=0.9, h=0.55)
    windows(3.0, 4.3, 3.0, 3.8, -0.06, 1, 1, broken=1.0, seed=12, w=0.9, h=0.55)
    windows(-7.3, -4.7, 1.0, 2.3, -0.06, 1, 2, broken=0.4, boarded=0.4, seed=13, w=0.9, h=1.0)
    box("office_door", (0.9, 0.08, 2.0), (-3.5, -0.05, 1.0), trim)
    box("office_door_win", (0.5, 0.1, 0.5), (-3.5, -0.08, 1.5), flat(GLASS, shadow=0.85))
    # Stencilled 7 and the old lamp.
    stencil_7(-2.4, -0.07, 1.6, 0.9, flat("#e8e0cc", shadow=0.85))
    cyl("lamp_arm", 0.04, 0.6, (-1.0, -0.3, 3.6), tin, rot=(math.radians(90), 0, 0))
    box("lamp_shade", (0.4, 0.3, 0.16), (-1.0, -0.55, 3.55), trim, bevel=0.04)
    # Roof sign: postal blue board with the envelope mark, on two legs, one leg buckled.
    cyl("sign_leg_l", 0.06, 1.3, (-1.2, 1.0, 5.0), tin)
    cyl("sign_leg_r", 0.06, 1.3, (1.6, 1.0, 4.95), tin, rot=(0, math.radians(8), 0))
    box("sign_frame", (3.8, 0.16, 1.3), (0.2, 0.8, 5.85), paint(BRASS, rust=0.3, seed=7), bevel=0.04,
        rot=(0, math.radians(-3), 0))
    box("sign_board", (3.5, 0.18, 1.05), (0.2, 0.78, 5.85), trim, rot=(0, math.radians(-3), 0))
    envelope_emblem(0.2, 0.66, 5.85, 1.4, 0.75)
    # Rust streaks and moss on the gutter line.
    for x, L in [(-3.9, 1.4), (-0.9, 0.9), (2.9, 1.6), (4.1, 1.1)]:
        rust_streak(x, -0.06, 3.9, L)
    moss(-2.8, -0.15, 4.0, 0.35, seed=3)
    moss(3.2, -0.15, 4.0, 0.3, seed=4)
    moss(-6.8, -0.1, 3.1, 0.3, seed=5)
    # Post boxes by the door, parcels on the dock.
    for i, x in enumerate((-2.6, -2.1)):
        box(f"pbox{i}", (0.42, 0.42, 1.1), (x, -0.85, 0.55), trim, bevel=0.06)
        box(f"pslot{i}", (0.26, 0.05, 0.05), (x, -1.07, 0.85), dark)
        box(f"pstripe{i}", (0.43, 0.43, 0.08), (x, -0.85, 0.6), paint(BRASS, seed=8))
    rnd = random.Random(9)
    for i in range(5):
        s = rnd.uniform(0.25, 0.45)
        box(f"parcel{i}", (s, s * 0.8, s * 0.7), (1.6 + i * 0.35, -0.6 + rnd.uniform(-0.2, 0.2), 0.75 + s * 0.35),
            paint("#b78f58", grime="#8f6a3c", scale=6, seed=20 + i), bevel=0.01, rot=(0, 0, rnd.uniform(-0.4, 0.4)))
    debris(-8, 5, -1.6, -0.9, 14, seed=2, mats=[concrete, paint(RUST, seed=9), paint("#6b655c", seed=10)])


@asset("barrel", 384, yaw=15, pitch=10)
def _():
    m = paint("#8f3f27", grime="#5e2a1b", rust=0.5, streaks=0.5, scale=3, seed=1)
    cyl("barrel", 0.3, 0.9, (0, 0, 0.45), m, verts=32)
    for z in (0.22, 0.68):
        C.torus("hoop", 0.305, 0.025, (0, 0, z), paint("#6b2d1b", rust=0.4, seed=2))
    cyl("lid", 0.29, 0.03, (0, 0, 0.91), paint("#6b2d1b", rust=0.6, seed=3))
    box("hazard", (0.16, 0.02, 0.16), (0, -0.305, 0.45), flat(BRASS), rot=(0, math.radians(45), 0))


@asset("crate", 384, yaw=18, pitch=10)
def _():
    wood = paint("#9b7a52", grime="#6e5537", rust=0.0, scale=4, seed=1)
    dark = paint("#6e5537", seed=2)
    box("crate", (0.9, 0.9, 0.8), (0, 0, 0.4), wood, bevel=0.02)
    for x in (-0.38, 0.38):
        box("post", (0.12, 0.92, 0.82), (x, 0, 0.4), dark)
    box("brace", (1.05, 0.04, 0.12), (0, -0.46, 0.4), dark, rot=(0, math.radians(38), 0))
    stencil_7(0.0, -0.47, 0.35, 0.35, flat("#2a2420"))


@asset("tires", 384, yaw=10, pitch=14)
def _():
    rubber = paint("#262523", grime="#1b1a19", scale=5, seed=1, shadow=0.45)
    hub = paint("#5a5e5c", rust=0.6, seed=2)
    for i, (x, z, tilt) in enumerate([(0, 0.13, 0), (0.05, 0.4, 0.08), (-0.04, 0.67, -0.1)]):
        C.torus(f"tire{i}", 0.36, 0.13, (x, 0, z), rubber, rot=(tilt, 0, 0))
    cyl("rim", 0.22, 0.12, (0.05, 0, 0.4), hub)
    C.torus("loose", 0.33, 0.12, (0.75, -0.1, 0.33), rubber, rot=(math.radians(90), math.radians(10), 0))


@asset("sign_depot", 512, yaw=10, pitch=4)
def _():
    pole = paint("#6d706b", rust=0.5, streaks=0.4, seed=1)
    cyl("post", 0.06, 2.0, (0, 0, 1.0), pole)
    box("board", (1.3, 0.08, 0.85), (0, -0.07, 1.85), paint(POSTAL, rust=0.3, seed=2), bevel=0.03,
        rot=(0, math.radians(-6), 0))
    box("rim", (1.4, 0.06, 0.95), (0, -0.03, 1.85), paint(BRASS, rust=0.2, seed=3), rot=(0, math.radians(-6), 0))
    envelope_emblem(0, -0.13, 1.85, 0.75, 0.45)
    for x, z in ((0.5, 2.15), (-0.45, 1.55)):
        cyl("bolt", 0.04, 0.05, (x, -0.13, z), flat(SOOT), rot=(math.radians(90), 0, 0))
    box("flyer", (0.3, 0.02, 0.4), (0.05, -0.09, 0.9), paint("#d9cfb8", grime="#a99c80", scale=8, seed=4),
        rot=(0, math.radians(4), 0))


@asset("fence", 640, yaw=0, pitch=0, frames=2, margin_px=0)
def _():
    """Rusty chain-link. The posts and rails get the paper cut edge; the wire
    mesh is drawn without one (a cut edge would fill every diamond), behind them.
    Rendered as two frames sharing one camera, then merged by post()."""
    pole = paint("#6d706b", rust=0.5, streaks=0.4, seed=1)
    wire_m = [flat("#8a5a3a", shadow=0.7), flat("#9a9d96", shadow=0.7), flat("#7a4a2e", shadow=0.7)]
    x0, x1, z0, z1, d = -2.0, 2.0, 0.08, 1.88, 0.11
    frame = []
    for x in (x0, 0.0, x1):
        frame.append(cyl("pole", 0.05, 2.0, (x, 0, 1.0), pole))
    frame.append(cyl("rail", 0.035, 4.0, (0, 0, 1.95), pole, rot=(0, math.radians(90), 0)))
    frame.append(cyl("rail_low", 0.03, 4.0, (0, 0, 0.1), pole, rot=(0, math.radians(90), 0)))
    for x in (x0, x1):
        frame.append(box("arm", (0.04, 0.04, 0.35), (x, 0, 2.1), pole, rot=(0, math.radians(-30 if x < 0 else 30), 0)))
    wires = []
    hole_c, hole_r = (1.05, 0.55), 0.38     # torn low in the right panel
    rnd = random.Random(5)
    for sgn in (1, -1):
        c = x0 - (z1 - z0) - d
        while c < x1 + (z1 - z0) + d:
            zs = sorted([z0, z1] + [z0 + (xx - c) * sgn for xx in (x0, x1)])
            pts = [(c + sgn * (z - z0), z) for z in zs
                   if x0 - 1e-6 <= c + sgn * (z - z0) <= x1 + 1e-6 and z0 - 1e-6 <= z <= z1 + 1e-6]
            if len(pts) >= 2:
                (ax, az), (bx, bz) = pts[0], pts[-1]
                # Split each wire into short runs so the torn hole and rust vary along it.
                n = max(1, int(math.hypot(bx - ax, bz - az) / 0.18))
                for k in range(n):
                    t0, t1 = k / n, (k + 1) / n
                    px0, pz0 = ax + (bx - ax) * t0, az + (bz - az) * t0
                    px1, pz1 = ax + (bx - ax) * t1, az + (bz - az) * t1
                    mx, mz = (px0 + px1) / 2, (pz0 + pz1) / 2
                    if math.hypot(mx - hole_c[0], mz - hole_c[1]) < hole_r:
                        continue
                    L = math.hypot(px1 - px0, pz1 - pz0)
                    wires.append(box("w", (L, 0.01, 0.014), (mx, 0.02, mz), rnd.choice(wire_m),
                                     rot=(0, -math.atan2(pz1 - pz0, px1 - px0), 0)))
            c += d
    for i in range(30):
        wires.append(box("barb", (0.07, 0.01, 0.012), (-2 + i * 0.136, 0.0, 2.2 + 0.035 * math.sin(i * 1.7)),
                         wire_m[1], rot=(0, i * 1.3, 0)))
    for i in range(29):
        wires.append(box("barb_line", (0.14, 0.008, 0.008), (-1.93 + i * 0.136, 0.0, 2.2), wire_m[1]))

    def pose(i):
        for o in frame:
            o.hide_render = i == 1
        for o in wires:
            o.hide_render = i == 0

    def post(arr, fw, frames, px_per_m):
        # Frame 0 gets a proper cut edge; frame 1 (the wires) sits behind it as is.
        posts, mesh = arr[:, :fw], arr[:, fw:2 * fw]
        m = int(min(12, max(3, round(K.EDGE_M * px_per_m))))
        edged = C.paper_edge(posts, m)
        pad = (edged.shape[0] - posts.shape[0]) // 2
        mesh = np.pad(mesh, ((pad, pad), (pad, pad), (0, 0)))
        a = edged[..., 3:4]
        out = edged.copy()
        out[..., :3] = edged[..., :3] * a + mesh[..., :3] * (1 - a)
        out[..., 3] = np.maximum(edged[..., 3], mesh[..., 3])
        return out, out.shape[1], 1

    return {"pose": pose, "post": post}


@asset("depot_interior_wall", 900, yaw=0, pitch=2)
def _():
    wall = paint("#8a8f86", grime="#73776f", rust=0.12, streaks=0.15, scale=0.7, seed=21)
    tin = paint("#7d8a8c", grime="#5a6264", rust=0.25, streaks=0.2, scale=1.5, seed=22)
    trim = paint(POSTAL, grime="#365d74", rust=0.2, seed=23)
    dark = flat("#1a1a1a", shadow=0.9)
    corrugated("wall", 11.0, 4.6, 0, 0.0, 0.0, wall)
    box("wainscot", (11.0, 0.08, 1.1), (0, -0.06, 0.55), trim)
    box("rail", (11.0, 0.12, 0.12), (0, -0.1, 1.12), paint(BRASS, rust=0.3, seed=24))
    for i, x in enumerate((-3.0, 0.0, 3.0)):
        box(f"beam{i}", (0.25, 0.25, 4.6), (x * 1.6, -0.15, 2.3), tin)
    # High windows: dusty light comes through the broken panes.
    windows(-4.8, 4.8, 3.6, 4.3, -0.05, 1, 6, broken=0.5, boarded=0.15, seed=25, w=1.0, h=0.55, lit=0.35,
            lit_color="#f2c98a")
    # The stopped clock.
    cyl("clock", 0.45, 0.08, (2.2, -0.12, 2.9), flat(CREAM, shadow=0.8), rot=(math.radians(90), 0, 0))
    C.torus("clock_rim", 0.45, 0.05, (2.2, -0.16, 2.9), paint(BRASS, seed=26), rot=(math.radians(90), 0, 0))
    box("hand_h", (0.04, 0.02, 0.26), (2.2, -0.18, 2.99), dark)
    box("hand_m", (0.36, 0.02, 0.03), (2.34, -0.19, 2.9), dark, rot=(0, math.radians(-20), 0))
    # Notice board with curled notices, and pipes.
    box("board", (1.8, 0.06, 1.1), (-2.6, -0.1, 2.3), paint("#8a6a48", scale=5, seed=27))
    rnd = random.Random(3)
    for i in range(6):
        box(f"note{i}", (0.32, 0.02, 0.4), (-3.2 + (i % 3) * 0.55, -0.15, 2.55 - (i // 3) * 0.5),
            paint("#ddd2b8", grime="#b3a585", scale=9, seed=30 + i), rot=(0, rnd.uniform(-0.2, 0.2), 0))
    for z in (3.3, 3.42):
        cyl("pipe", 0.06, 11.0, (0, -0.25, z), paint("#5c6f6a", rust=0.4, seed=28), rot=(0, math.radians(90), 0))
    cyl("pipe_down", 0.06, 3.3, (4.6, -0.25, 1.65), paint("#5c6f6a", rust=0.4, seed=28))
    for x, L in [(-4.0, 1.3), (-1.0, 0.8), (3.6, 1.5)]:
        rust_streak(x, -0.07, 3.5, L)


@asset("shelf", 640, yaw=10, pitch=6)
def _():
    steel = paint("#5c6f6a", grime="#3e4b47", rust=0.3, seed=41)
    w, d, h = 2.4, 0.6, 2.3
    for x in (-w / 2, w / 2):
        for y in (-d / 2, d / 2):
            box("upright", (0.06, 0.06, h), (x, y, h / 2), steel)
    rnd = random.Random(42)
    for k, z in enumerate((0.15, 0.85, 1.55, 2.25)):
        box(f"deck{k}", (w + 0.06, d + 0.06, 0.05), (0, 0, z), steel)
        if z > 2.2:
            continue
        x = -w / 2 + 0.1
        while x < w / 2 - 0.25:
            pw = rnd.uniform(0.22, 0.5)
            ph = rnd.uniform(0.2, 0.55)
            if rnd.random() < 0.82:
                col = rnd.choice(["#b78f58", "#a8844f", "#c29a62", "#d8c9a6"])
                box("parcel", (pw, d * rnd.uniform(0.6, 0.9), ph), (x + pw / 2, 0, z + 0.025 + ph / 2),
                    paint(col, grime="#8f6a3c", scale=6, seed=rnd.randint(0, 99)), bevel=0.01,
                    rot=(0, 0, rnd.uniform(-0.15, 0.15)))
                box("twine", (0.02, d * 0.92, ph + 0.01), (x + pw / 2, 0, z + 0.025 + ph / 2), flat("#6b4a2a"))
            x += pw + 0.04
    # One parcel alone on the top deck, a label and a red stamp: the last one.
    box("last", (0.42, 0.32, 0.3), (0.3, 0, 2.43), paint("#c29a62", grime="#8f6a3c", scale=6, seed=7), bevel=0.01)
    box("last_twine", (0.43, 0.02, 0.31), (0.3, -0.12, 2.43), flat("#6b4a2a"))
    box("last_label", (0.16, 0.02, 0.1), (0.4, -0.17, 2.47), flat(CREAM, shadow=0.85))
    box("last_stamp", (0.07, 0.02, 0.07), (0.17, -0.17, 2.5), flat("#b8432f"))


@asset("sorting_machine", 640, yaw=14, pitch=8)
def _():
    body = paint("#5c6f6a", grime="#3e4b47", rust=0.35, streaks=0.4, seed=51)
    belt = flat("#262523", shadow=0.6)
    trim = paint(BRASS, rust=0.3, seed=52)
    box("frame", (3.2, 0.9, 0.9), (0, 0, 0.45), body, bevel=0.03)
    box("belt", (3.3, 0.7, 0.08), (0, 0, 0.94), belt)
    for i in range(12):
        cyl(f"roller{i}", 0.05, 0.75, (-1.6 + i * 0.29, -0.0, 0.9), flat("#8c9290"), rot=(math.radians(90), 0, 0))
    # The hopper and chute on the left, a reader arch in the middle.
    C.cyl("hopper", 0.7, 0.9, (-1.7, 0, 1.6), body, verts=4)
    box("chute", (0.6, 0.6, 0.6), (-1.5, 0, 1.05), body, rot=(0, math.radians(-30), 0))
    box("arch_l", (0.12, 0.9, 1.0), (0.3, 0, 1.4), trim)
    box("arch_r", (0.12, 0.9, 1.0), (1.1, 0, 1.4), trim)
    box("arch_top", (0.95, 0.95, 0.25), (0.7, 0, 1.95), body, bevel=0.03)
    C.sphere("reader", 0.07, (0.7, -0.48, 1.95), glow("#5ad6a0", 2.0))
    box("panel", (0.6, 0.05, 0.35), (1.2, -0.47, 0.55), flat("#2c2f2d"))
    for i, c in enumerate(("#e2553c", "#c9a24f", "#5ad6a0")):
        C.sphere(f"btn{i}", 0.035, (1.02 + i * 0.12, -0.5, 0.6), flat(c))
    rnd = random.Random(53)
    for i in range(4):
        s = rnd.uniform(0.2, 0.35)
        box(f"p{i}", (s, s * 0.8, s * 0.6), (-1.0 + i * 0.6 + rnd.uniform(-0.1, 0.1), 0, 0.98 + s * 0.3),
            paint("#b78f58", grime="#8f6a3c", scale=6, seed=60 + i), bevel=0.01)


@asset("generator", 384, yaw=16, pitch=10, frames=2, fps=2, anims={"idle": [0, 1]})
def _():
    body = paint("#a58a3a", grime="#6f5d27", rust=0.45, streaks=0.5, scale=3, seed=1)
    dark = paint("#2c2a26", rust=0.2, seed=2)
    box("skid", (1.6, 0.8, 0.12), (0, 0, 0.06), dark)
    box("body", (1.4, 0.7, 0.85), (0, 0, 0.55), body, bevel=0.05)
    for i in range(6):
        box(f"vent{i}", (0.5, 0.02, 0.04), (-0.35, -0.36, 0.4 + i * 0.08), dark)
    cyl("exhaust", 0.06, 0.5, (0.45, 0.1, 1.15), dark)
    box("panel", (0.35, 0.03, 0.3), (0.35, -0.36, 0.62), flat("#3a3a36"))
    lamp = C.sphere("lamp", 0.05, (0.42, -0.39, 0.7), glow("#ff5a3a", 3.0))
    C.sphere("lamp_off", 0.05, (0.42, -0.39, 0.7), flat("#4a1a12")).hide_render = True
    cables = flat("#1d1d1b")
    box("cable", (0.9, 0.05, 0.05), (-0.95, -0.2, 0.05), cables, rot=(0, 0, 0.3))

    def pose(i):
        lamp.hide_render = i == 1
        bpy.data.objects["lamp_off"].hide_render = i == 0
    return {"pose": pose}
