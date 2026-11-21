"""Chapter 3, the Drowned Mall: the interior shell, the atrium and food court, and
the department-store gallery. 1960s retail grandeur gone grey: terrazzo, mosaic
pilasters, chrome rails, dead neon in shapes (never letters), and a tide line on
everything at knee height where the flood stood for years.

    $B -b --factory-startup -P "$S\\mall_family.py" -- [preview] [name ...]
"""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403
from mathutils import Vector

from mallkit import *  # noqa: F401,F403


# --- the interior shell --------------------------------------------------------------

@asset("mall_back_wall", 1100, yaw=0, pitch=0, crop_x_m=TILE, post=tidemark())
def _():
    """Two storeys and a roof light, 7.2 m to match the `mall_flooded` ceiling: clad
    ground floor with mosaic pilasters, the mezzanine's terracotta fascia and chrome
    balustrade, shuttered upper shops, then a band of grimy skylights under a steel
    truss. Pilasters every 4 m; built 10 m wide and cropped to the 8 m tile, so the
    edge pilasters halve and rejoin (and it still joins when tiles alternate mirrored)."""
    width = TILE + 2.0
    clad = paint(CLAD, grime="#8f8774", streaks=0.12, scale=1.2, seed=1, rust_color="#6e6656")
    grout = flat("#77705f", shadow=0.8)
    steel = paint("#4c5452", grime="#3a403f", rust=0.3, scale=2, seed=2)
    chrome = paint(CHROME, grime="#7f8786", rust=0.15, seed=3)
    upper = paint(MINT, grime="#76927f", streaks=0.15, scale=1.0, seed=4, rust_color="#5d6e60")
    fascia = paint(TERRACOTTA, grime="#7f4634", streaks=0.1, seed=5)
    # Ground floor.
    box("clad", (width, 0.3, 3.6), (0, 0.15, 1.8), clad)
    tiles_grid(-width / 2, width / 2, 0.2, 3.6, -0.01, 1.0, 0.68, grout)
    box("skirt", (width, 0.08, 0.2), (0, -0.04, 0.1), paint("#5e574c", seed=6))
    # Mezzanine fascia with a chrome line and round dead downlights along its face.
    box("fascia", (width, 0.9, 0.5), (0, -0.45, 3.85), fascia)
    box("fascia_line", (width, 0.02, 0.05), (0, -0.91, 3.68), chrome)
    box("fascia_cap", (width, 0.95, 0.05), (0, -0.45, 4.12), chrome)
    for k in range(-5, 5):
        cyl(f"dl{k}", 0.08, 0.03, (k + 0.5, -0.92, 3.88), flat("#d8d0bc", shadow=0.85), rot=(math.radians(90), 0, 0))
    # Upper storey: shops with their shutters down, behind the balustrade.
    box("upper", (width, 0.3, 1.85), (0, 0.15, 4.95), upper)
    tin = paint("#7d8481", grime="#5e6562", rust=0.3, streaks=0.2, seed=7)
    for k, bx in enumerate((-2.0, 2.0)):
        box(f"recess{k}", (2.9, 0.06, 1.3), (bx, -0.02, 4.8), flat("#2a2826"))
        shutter(bx - 1.4, bx + 1.4, 5.3, 4.2, -0.06, tin, seed=10 + k)
        box(f"ufascia{k}", (3.0, 0.12, 0.26), (bx, -0.08, 5.62), paint((CORAL, TEAL)[k], rust=0.15, seed=12 + k))
    # Balustrade: chrome rail on posts with thin balusters.
    rail_y = -0.75
    cyl("rail", 0.05, width, (0, rail_y, 4.88), chrome, rot=(0, math.radians(90), 0))
    box("midrail", (width, 0.04, 0.04), (0, rail_y, 4.45), chrome)
    x = -width / 2
    while x <= width / 2:
        post = abs(x % 1.0) < 1e-3 or abs((x % 1.0) - 1.0) < 1e-3
        box(f"bal{x:.2f}", (0.05 if post else 0.022, 0.04, 0.74), (x, rail_y, 4.5), chrome)
        x = round(x + 0.2, 3)
    # Pilasters: mosaic stripes on the ground floor, plain above.
    for px in (-4.0, 0.0, 4.0):
        box(f"pil{px}", (0.7, 0.3, 6.9), (px, -0.15, 3.45), clad)
        mosaic_stripes(px, 0.25, 3.55, -0.31)
        box(f"pilcap{px}", (0.8, 0.36, 0.1), (px, -0.15, 0.2), paint("#5e574c", seed=8))
    # Skylight band: a frame of grimy panes under a Warren truss, light the colour of rain.
    box("sky_frame", (width, 0.2, 1.15), (0, 0.1, 6.42), steel)
    lit = glow("#aab4b5", 1.0)
    grey = glow("#7f8a8b", 1.0)
    dead = flat("#272b2b", shadow=0.9)
    smear = flat("#4c4b40", shadow=0.85)
    for k in range(-5, 5):
        cx = k + 0.5
        rnd = random.Random(int(round((cx % TILE) * 10)) + 3)
        roll = rnd.random()
        mat = lit if roll < 0.55 else grey if roll < 0.88 else dead
        box(f"pane{k}", (0.86, 0.06, 0.95), (cx, -0.02, 6.42), mat)
        for s_ in range(rnd.randint(1, 3)):
            L = rnd.uniform(0.2, 0.75)
            box(f"smear{k}{s_}", (rnd.uniform(0.04, 0.12), 0.02, L), (cx + rnd.uniform(-0.35, 0.35), -0.06, 6.88 - L / 2), smear)
        if mat is dead:
            for v in range(3):     # vines through the broken pane
                L = rnd.uniform(0.6, 1.5)
                box(f"vine{k}{v}", (0.04, 0.03, L), (cx - 0.25 + v * 0.22, -0.12, 6.85 - L / 2), paint(MOSS, seed=20 + v))
                C.sphere(f"leafy{k}{v}", 0.09, (cx - 0.25 + v * 0.22, -0.14, 6.85 - L), paint(MOSS, seed=30 + v),
                         scale=(1, 0.4, 1.3))
    for k in range(-5, 6):
        box(f"mull{k}", (0.07, 0.1, 1.1), (k, -0.06, 6.42), steel)
    box("truss_top", (width, 0.18, 0.16), (0, -0.3, 6.98), steel)
    box("truss_bot", (width, 0.18, 0.14), (0, -0.3, 5.9), steel)
    for k in range(-5, 5):
        ang = math.atan2(1.0, 1.08) * (1 if k % 2 == 0 else -1)
        box(f"diag{k}", (0.1, 0.12, 1.47), (k + 0.5, -0.32, 6.44), steel, rot=(0, ang, 0))
    box("roof_beam", (width, 0.4, 0.16), (0, -0.1, 7.1), steel)
    # Ground-floor furniture, once per tile, on the centre pilaster: world tiles this wall
    # mirrored every other time, and only the centre maps onto itself (off-centre things
    # came out in pairs 4 m apart). The mall directory, a clock hung from the fascia.
    box("dir_frame", (1.3, 0.1, 1.7), (0.0, -0.36, 1.95), chrome, bevel=0.02)
    box("dir_board", (1.14, 0.06, 1.52), (0.0, -0.4, 1.95), flat("#d6ccb2", shadow=0.85))
    rnd = random.Random(9)
    for i in range(9):
        w, h = rnd.uniform(0.18, 0.34), rnd.uniform(0.18, 0.3)
        box(f"plan{i}", (w, 0.02, h), (-0.36 + (i % 3) * 0.36, -0.44, 2.4 - (i // 3) * 0.4),
            flat(rnd.choice((CORAL, TEAL, MUSTARD, "#8fae9f", "#9a7fa0")), shadow=0.8))
    C.sphere("you_are_here", 0.06, (0.2, -0.46, 1.65), flat("#b8432f"), scale=(1, 0.4, 1))
    cz, cx = 3.1, 0.0
    box("clock_hanger", (0.05, 0.05, 0.25), (cx, -0.95, 3.48), chrome)
    C.torus("clock_rim", 0.3, 0.04, (cx, -0.95, cz), chrome, rot=(math.radians(90), 0, 0))
    cyl("clock_face", 0.29, 0.06, (cx, -0.95, cz), flat("#dcd2ba", shadow=0.85), rot=(math.radians(90), 0, 0))
    for t in range(12):
        a = t * math.tau / 12
        box(f"tick{t}", (0.025, 0.02, 0.06), (cx + 0.23 * math.sin(a), -0.99, cz + 0.23 * math.cos(a)), flat(DARK),
            rot=(0, a, 0))
    box("hand_h", (0.03, 0.02, 0.15), (cx, -1.0, cz + 0.07), flat(DARK))
    box("hand_m", (0.025, 0.02, 0.22), (cx, -1.01, cz - 0.1), flat(DARK))
    # Stains: run-off under the fascia, moss at the water line.
    for xs, L in [(-3.1, 1.6), (-0.7, 2.2), (1.1, 1.2), (3.2, 1.9)]:
        for k in (-1, 0, 1):
            rust_streak(xs + k * TILE, -0.02, 3.58, L, width=0.1, color="#6a6250")
    for xs in (-2.9, 0.9, 3.0):
        moss(xs, -0.05, 0.05, 0.25, seed=int(xs * 10) + 40)


# --- the atrium ----------------------------------------------------------------------

@asset("mall_fountain", 800, yaw=8, pitch=16)
def _():
    """The atrium's wishing fountain: a wide basin with a mosaic band, three stacked
    bowls and a space-age starburst on top. The pumps died; the water is the flood's."""
    stone = paint(TERRAZZO, grime="#857d6e", streaks=0.25, scale=2, seed=1, rust_color="#5f6a58")
    chrome = paint(CHROME, grime="#7f8786", rust=0.2, seed=2)
    water = paint("#3a4a42", grime="#2c3a34", scale=3, seed=3)
    R = 2.4
    cyl("basin", R, 0.75, (0, 0, 0.375), stone, verts=48)
    # Mosaic band round the basin: alternating tiles, one missing here and there.
    cols = (TEAL, "#d8ccb0", CORAL, "#d8ccb0", MUSTARD, "#d8ccb0")
    rnd = random.Random(4)
    n = 56
    for i in range(n):
        a = i * math.tau / n
        if rnd.random() < 0.08:
            continue
        box(f"mos{i}", (R * math.tau / n * 0.86, 0.04, 0.22), (R * 1.005 * math.cos(a), R * 1.005 * math.sin(a), 0.42),
            paint(cols[i % len(cols)], scale=8, seed=i % 6), rot=(0, 0, a + math.pi / 2))
    C.torus("lip", R, 0.1, (0, 0, 0.78), stone)
    cyl("water", R - 0.06, 0.03, (0, 0, 0.77), water, verts=48)
    for i in range(26):     # coins under the surface and on the lip
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.6, R - 0.3)
        cyl(f"coin{i}", 0.06, 0.012, (r * math.cos(a), r * math.sin(a), 0.79), flat(BRASS if i % 3 else "#a8aeae", shadow=0.75),
            verts=10)
    for i in range(5):
        a = rnd.uniform(math.pi * 1.1, math.pi * 1.9)
        cyl(f"lipcoin{i}", 0.06, 0.012, (R * math.cos(a), R * math.sin(a), 0.89), flat(BRASS, shadow=0.75), verts=10)
    for i in range(10):     # ripple rings and floating leaves
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.5, R - 0.4)
        C.torus(f"ripple{i}", rnd.uniform(0.12, 0.25), 0.01, (r * math.cos(a), r * math.sin(a), 0.795), flat("#7c8a80", shadow=0.8))
    # The column and three bowls.
    glaze = paint("#7fa39a", grime="#5f7f76", streaks=0.3, scale=2, seed=5, rust_color="#4f6a58")
    cyl("column", 0.3, 3.0, (0, 0, 2.1), stone, verts=20)
    for k in range(4):
        box(f"flute{k}", (0.06, 0.02, 2.4), (0.3 * math.cos(-1.2 - k * 0.25), 0.3 * math.sin(-1.2 - k * 0.25), 2.2), glaze,
            rot=(0, 0, -1.2 - k * 0.25 + math.pi / 2))
    for z, r in ((1.35, 1.5), (2.35, 1.05), (3.2, 0.65)):
        bpy.ops.mesh.primitive_cone_add(radius1=0.25, radius2=r, depth=0.5, vertices=36, location=(0, 0, z - 0.09))
        bpy.context.active_object.data.materials.append(glaze)
        C.torus(f"bowl_lip{z}", r, 0.07, (0, 0, z + 0.16), stone)
        cyl(f"bowl_water{z}", r - 0.05, 0.02, (0, 0, z + 0.17), water, verts=36)
        for k in range(10):     # green run-off where the overflow used to spill
            a = k * math.tau / 10 + z
            L = rnd.uniform(0.15, 0.45)
            box(f"drip{z}{k}", (0.04, 0.02, L), (r * 0.9 * math.cos(a), r * 0.9 * math.sin(a), z - L / 2 + 0.1),
                flat("#5d6e52", shadow=0.8), rot=(0, 0, a + math.pi / 2))
    # Starburst: a chrome ball with rods and little balls, the mall's 1962 idea of the future.
    BZ = 4.05
    C.sphere("burst", 0.24, (0, 0, BZ), chrome)
    cyl("burst_stem", 0.06, 0.8, (0, 0, 3.65), chrome)
    for i in range(16):
        a = i * math.tau / 16
        tilt = 0.5 * math.sin(i * 1.7)
        L = 0.95 if i % 2 else 0.65
        d = (math.cos(a) * math.cos(tilt), math.sin(a) * math.cos(tilt) * 0.4, math.sin(tilt) + math.sin(a) * 0.9)
        nd = math.sqrt(sum(c * c for c in d))
        d = tuple(c / nd for c in d)
        end = (d[0] * L, d[1] * L, BZ + d[2] * L)
        mid = (end[0] / 2, end[1] / 2, (BZ + end[2]) / 2)
        rod = cyl(f"rod{i}", 0.018, L, mid, chrome, verts=6)
        rod.rotation_euler = Vector((0, 0, 1)).rotation_difference(Vector(d)).to_euler()
        C.sphere(f"tip{i}", 0.08 if i % 2 else 0.06, end, flat(BRASS) if i % 2 else chrome)
    moss(-1.6, -1.7, 0.75, 0.3, seed=7)
    moss(1.9, -1.2, 0.75, 0.22, seed=8)


@asset("escalator", 900, yaw=10, pitch=6, post=tidemark())
def _():
    """A stopped escalator rising to the right. The near glass balustrade is gone,
    leaving its stanchions and a sagging handrail, so the treads show."""
    steel = paint("#5d6462", grime="#464c4a", rust=0.3, scale=2, seed=1)
    clad = paint(CLAD, grime="#8f8774", streaks=0.2, scale=1.2, seed=2, rust_color="#6e6656")
    tread = paint("#4a4e4c", grime="#3a3e3c", rust=0.2, seed=3)
    comb = flat("#c9a23a", shadow=0.75)
    rubber = flat("#2a2826", shadow=0.8)
    chrome = paint(CHROME, grime="#7f8786", rust=0.2, seed=4)
    rise, run = 4.0, 6.9
    x0 = -run / 2
    ang = math.atan2(rise, run)
    steps = 20
    # Truss body under the steps: a slanted band from the lower pit to the upper landing.
    th = 0.9
    slab("truss", [(x0 - 1.4, 0.0), (x0 + 0.3, 0.0), (x0 + run + 0.3, rise - th), (x0 + run + 1.6, rise - th),
                   (x0 + run + 1.6, rise), (x0 + run, rise), (x0, 0.0)], 1.2, -0.6, clad)
    for k in range(9):      # clad seams down the side, spanning the truss band
        t = (k + 1) / 10
        sx = x0 + 0.3 + run * t
        zu, zt = (rise - th) * t, rise * (sx - x0) / run
        box(f"seam{k}", (0.03, 0.02, zt - zu), (sx, -0.61, (zu + zt) / 2), flat("#77705f"))
    box("chrome_trim", (math.hypot(rise, run) * 0.9, 0.03, 0.06), (x0 + run * 0.5, -0.62, rise * 0.5 - 0.14), chrome,
        rot=(0, -ang, 0))
    # Treads: sawtooth steps with yellow comb edges.
    for i in range(steps):
        t = i / steps
        sx = x0 + 0.15 + run * t
        sz = rise * t + 0.1
        box(f"step{i}", (run / steps + 0.02, 1.05, 0.06), (sx + run / steps / 2, 0.0, sz + rise / steps), tread)
        box(f"riser{i}", (0.04, 1.05, rise / steps), (sx, 0.0, sz + rise / steps / 2), tread)
        box(f"comb{i}", (0.05, 1.06, 0.03), (sx + run / steps - 0.02, -0.0, sz + rise / steps + 0.03), comb)
    box("land_lo", (1.4, 1.1, 0.1), (x0 - 0.65, 0.0, 0.1), steel)
    box("land_hi", (1.5, 1.1, 0.1), (x0 + run + 0.85, 0.0, rise + 0.1), steel)
    box("comb_lo", (0.08, 1.1, 0.03), (x0 + 0.05, -0.0, 0.17), comb)
    box("comb_hi", (0.08, 1.1, 0.03), (x0 + run + 0.12, -0.0, rise + 0.17), comb)
    # Far balustrade: a solid panel with its handrail.
    far = [(x0 - 0.9, 0.15), (x0 + 0.2, 0.15), (x0 + run + 0.2, rise + 0.15), (x0 + run + 1.2, rise + 0.15),
           (x0 + run + 1.2, rise + 1.05), (x0 + run, rise + 1.05), (x0, 1.05), (x0 - 0.9, 1.05)]
    slab("far_panel", far, 0.06, 0.55, paint("#8a8f8c", grime="#6f7471", seed=5))
    rail = [(x0 - 1.0, 0.9), (x0 - 1.0, 1.1)] + [(x0, 1.1), (x0 + run, rise + 1.1), (x0 + run + 1.25, rise + 1.1),
                                                (x0 + run + 1.25, rise + 0.9)]
    tube("far_rail", rail, 0.06, rubber, y=0.52)
    # Near side: stanchions and a handrail sagging off its last bracket.
    for i in range(1, 6):
        t = i / 6
        px, pz = x0 + run * t, rise * t + 0.15
        box(f"stanchion{i}", (0.05, 0.05, 0.9 if i < 5 else 0.55), (px, -0.55, pz + (0.45 if i < 5 else 0.27)), chrome)
        if i % 2:
            slab(f"shard{i}", [(0, 0), (0.18, 0), (0.05, 0.42)], 0.02, -0.57, flat("#5b6a72", shadow=0.8)).location = (px + 0.03, 0, pz)
    near = [(x0 - 1.0, 1.1), (x0, 1.1)] + [(x0 + run * t, rise * t + 1.1) for t in (0.2, 0.4, 0.6, 0.75)]
    near += [(x0 + run * 0.84, rise * 0.84 + 0.75), (x0 + run * 0.9, rise * 0.9 + 0.2), (x0 + run * 0.93, rise * 0.93 - 0.5)]
    tube("near_rail", near, 0.06, rubber, y=-0.55)
    box("newel_lo", (0.4, 0.4, 1.1), (x0 - 0.95, -0.4, 0.55), clad)
    # The mezzanine edge it lands on, and a support column under the top end.
    box("mezz", (1.2, 1.6, 0.55), (x0 + run + 1.9, 0.0, rise - 0.15), paint(TERRACOTTA, grime="#7f4634", seed=6))
    box("mezz_chrome", (1.2, 0.02, 0.05), (x0 + run + 1.9, -0.81, rise - 0.33), chrome)
    cyl("support", 0.22, rise - th, (x0 + run - 0.6, 0.0, (rise - th) / 2), clad, verts=16)


@asset("planter", 700, yaw=10, pitch=10, post=tidemark(0.5))
def _():
    """A raised mosaic planter, the palm in it half dead and half thriving on flood
    water and skylight; ivy spilling over the front."""
    clad = paint("#8f8a7c", grime="#77705f", streaks=0.2, seed=1)
    box("planter", (2.2, 1.1, 0.75), (0, 0, 0.375), clad)
    for i, c in enumerate((TEAL, "#d8ccb0", MUSTARD, "#d8ccb0", CORAL, "#d8ccb0", TEAL, "#d8ccb0", MUSTARD, "#d8ccb0", CORAL)):
        box(f"mos{i}", (0.18, 0.02, 0.4), (-1.0 + i * 0.2, -0.56, 0.4), paint(c, scale=9, seed=i))
    box("cap", (2.35, 1.25, 0.1), (0, 0, 0.8), paint(TERRAZZO, grime="#857d6e", seed=2))
    box("soil", (2.0, 0.9, 0.05), (0, 0, 0.84), paint("#3e3428", seed=3))
    trunk = paint("#7a6a52", grime="#5a4c3a", scale=6, seed=4)
    rnd = random.Random(5)
    z, x = 0.85, 0.15
    for k in range(9):
        cyl(f"trunk{k}", 0.13 - k * 0.006, 0.3, (x, 0.0, z + 0.15), trunk, verts=10)
        C.torus(f"ring{k}", 0.125 - k * 0.006, 0.02, (x, 0.0, z + 0.02), flat("#5a4c3a"))
        z += 0.27
        x += 0.02 + k * 0.004
    green = [paint(c, grime="#46602c", scale=6, seed=i) for i, c in enumerate(("#5d7a3a", "#6b8a44", "#4f6a34"))]
    brown = paint("#8a6a3a", grime="#6a5030", seed=9)
    top = (x, z + 0.05)
    for i, (phi, L, droop) in enumerate(((165, 1.5, 0.9), (140, 1.4, 0.6), (115, 1.2, 0.3), (92, 1.0, 0.15), (68, 1.2, 0.3),
                                         (40, 1.4, 0.6), (15, 1.5, 0.9), (-35, 1.1, 0.2), (-140, 1.0, 0.2),
                                         (-60, 1.2, 0.1))):
        mat = brown if i >= 7 else rnd.choice(green)
        y = -0.05 - 0.02 * (i % 4) if i < 7 else 0.08
        p = math.radians(phi)
        pts = [(top[0] + L * t * math.cos(p), top[1] + L * t * math.sin(p) - droop * t * t) for t in np.linspace(0, 1, 8)]
        tube(f"rib{i}", pts, 0.022, mat, y=y)
        for j, (px, pz) in enumerate(pts[1:]):
            ln = 0.42 * (1 - j / 8) + 0.08
            for side in (-1, 1):
                leaf = slab(f"lf{i}{j}{side}", [(-0.035, 0), (0.035, 0), (0.0, -ln)], 0.01, y - 0.01, mat)
                leaf.location = (px, 0, pz)
                leaf.rotation_euler = (0, side * 0.35 + (0.25 if math.cos(p) > 0 else -0.25), 0)
    # Ferns and ivy.
    for i in range(6):
        C.sphere(f"fern{i}", rnd.uniform(0.22, 0.32), (-0.85 + i * 0.33, rnd.uniform(-0.3, 0.2), 0.95), rnd.choice(green),
                 scale=(1.3, 0.8, 0.8))
    for i in range(7):
        L = rnd.uniform(0.3, 0.75)
        xx = -0.95 + i * 0.3 + rnd.uniform(-0.05, 0.05)
        box(f"ivy{i}", (0.03, 0.02, L), (xx, -0.62, 0.85 - L / 2), green[0])
        for j in range(int(L / 0.12)):
            C.sphere(f"ivyleaf{i}{j}", 0.05, (xx + (0.04 if j % 2 else -0.04), -0.64, 0.82 - j * 0.12), rnd.choice(green),
                     scale=(1, 0.4, 0.8))
    for i in range(6):
        box(f"leaflitter{i}", (0.12, 0.08, 0.01), (rnd.uniform(-1.4, 1.4), rnd.uniform(-1.0, -0.6), 0.005), brown,
            rot=(0, 0, rnd.uniform(0, 3)))


# --- the food court ------------------------------------------------------------------

@asset("food_counter", 900, yaw=8, pitch=6, post=tidemark())
def _():
    """A food-court stall: diner counter with stools, a menu board of picture panels
    (burger, soda, cone, fries; prices as bars), a striped canopy and a dead neon cup.
    The left bay's shutter is half down."""
    W = 5.0
    cream = paint("#d8ccb0", grime="#b5aa90", streaks=0.15, seed=1)
    red = paint("#a84a3a", grime="#7f3a2e", rust=0.1, seed=2)
    chrome = paint(CHROME, grime="#7f8786", rust=0.2, seed=3)
    back = paint("#8fae9f", grime="#76927f", streaks=0.15, seed=4)
    # Back wall of the stall and the side piers.
    box("back", (W, 0.2, 3.3), (0, 1.2, 1.65), back)
    tiles_grid(-W / 2, W / 2, 1.05, 2.2, 1.09, 0.25, 0.25, flat("#77907f", shadow=0.8))
    for sx in (-1, 1):
        box(f"pier{sx}", (0.35, 1.5, 3.6), (sx * (W / 2 + 0.1), 0.45, 1.8), cream)
        mosaic_stripes(sx * (W / 2 + 0.1), 0.2, 3.3, -0.31, width=0.34, colors=(CORAL, "#d8ccb0", CORAL))
    # Menu board: four picture panels, each with a row of price bars underneath.
    MZ = 2.15 - 2.82     # menu board offset (icons below were laid out at 2.82)
    box("menu", (W - 0.4, 0.08, 0.95), (0, 1.05, 2.72 + MZ), flat("#2e2c28", shadow=0.85))
    panel = flat("#e2d6b8", shadow=0.85)
    for i in range(4):
        px = -1.65 + i * 1.1
        box(f"mp{i}", (0.95, 0.04, 0.6), (px, 0.99, 2.82 + MZ), panel)
        for b in range(2):
            box(f"price{i}{b}", (0.32 - b * 0.1, 0.03, 0.06), (px - 0.25 + b * 0.5, 0.98, 2.4 + MZ), flat("#d8ccb0", shadow=0.8))
    y = 0.95
    # burger
    C.sphere("bun_top", 0.18, (-1.65, y, 2.9 + MZ), flat("#c48a4a"), scale=(1.4, 0.2, 0.6))
    box("patty", (0.46, 0.03, 0.08), (-1.65, y, 2.8 + MZ), flat("#6a3a24"))
    box("lettuce", (0.48, 0.03, 0.04), (-1.65, y - 0.005, 2.85 + MZ), flat("#7a9a44"))
    box("bun_bot", (0.44, 0.03, 0.08), (-1.65, y, 2.71 + MZ), flat("#c48a4a"))
    # soda cup with straw
    slab("cup", [(-0.14, 0.0), (0.14, 0.0), (0.18, 0.42), (-0.18, 0.42)], 0.03, y - 0.02, flat("#b8432f")).location = (-0.55, 0, 2.6 + MZ)
    box("cupband", (0.33, 0.03, 0.06), (-0.55, y - 0.03, 2.82 + MZ), flat("#e6dcc4"))
    box("straw", (0.03, 0.03, 0.22), (-0.5, y - 0.02, 3.08 + MZ), flat("#e6dcc4"), rot=(0, 0.3, 0))
    # ice-cream cone
    slab("cone", [(-0.12, 0.3), (0.12, 0.3), (0.0, 0.0)], 0.03, y - 0.02, flat("#c9a24f")).location = (0.55, 0, 2.58 + MZ)
    C.sphere("scoop", 0.13, (0.55, y - 0.02, 2.97 + MZ), flat("#d3a3ae"), scale=(1, 0.2, 0.9))
    # fries
    slab("fries_box", [(-0.15, 0.0), (0.15, 0.0), (0.2, 0.26), (-0.2, 0.26)], 0.03, y - 0.02, flat("#b8432f")).location = (1.65, 0, 2.62 + MZ)
    for k in range(6):
        box(f"fry{k}", (0.035, 0.03, 0.2), (1.53 + k * 0.05, y - 0.01, 2.95 + MZ), flat("#dcc078"), rot=(0, (k - 2.5) * 0.08, 0))
    # Canopy: striped awning boxes, scalloped edge, with the dead neon cup on the fascia.
    box("fascia", (W + 0.6, 0.4, 0.55), (0, -0.05, 3.55), cream)
    for k in range(12):
        box(f"awn{k}", (W / 12 + 0.01, 0.95, 0.06), (-W / 2 + W * (k + 0.5) / 12, -0.6, 3.12), red if k % 2 else cream,
            rot=(math.radians(18), 0, 0))
    scallops(-W / 2, W / 2, 12, 2.98, -1.08, (cream, red), r=W / 24 * 0.95)
    cup = [(-0.22, 0.0), (0.22, 0.0), (0.3, 0.45), (-0.3, 0.45)]
    neon("ncup", [(x, 3.35 + z) for x, z in cup], NEON_PINK, -0.3, closed=True)
    neon("nstraw", [(0.1, 3.8), (0.22, 4.05), (0.38, 4.05)], NEON_PINK, -0.3)
    for sx in (-1, 1):
        neon(f"nstar{sx}", star_pts(sx * 1.4, 3.6, 0.18), NEON_GOLD, -0.3, closed=True)
    # Left bay shutter, half down over the menu.
    shutter(-W / 2 + 0.05, -0.6, 2.75, 2.0, 0.85, paint("#7d8481", rust=0.35, seed=8), seed=1)
    # Counter: cream front with a red stripe, chrome edge, terrazzo top.
    box("counter", (W - 0.3, 0.7, 1.05), (0, 0.0, 0.525), cream)
    box("stripe", (W - 0.3, 0.02, 0.16), (0, -0.36, 0.72), red)
    box("kick", (W - 0.3, 0.02, 0.15), (0, -0.36, 0.08), flat("#3a3632"))
    box("top", (W - 0.1, 0.85, 0.07), (0, -0.02, 1.08), paint(TERRAZZO, grime="#857d6e", seed=9))
    box("edge", (W - 0.1, 0.03, 0.05), (0, -0.45, 1.06), chrome)
    # On the counter: register, napkin box, a tray and a soda tower.
    box("reg", (0.5, 0.4, 0.22), (1.6, 0.0, 1.22), paint("#6c706c", rust=0.2, seed=10))
    box("reg_keys", (0.4, 0.3, 0.12), (1.6, -0.08, 1.36), paint("#8a8e8a", seed=11), rot=(math.radians(-25), 0, 0))
    box("reg_drawer", (0.46, 0.03, 0.08), (1.6, -0.21, 1.15), flat("#4a4c4a"))
    box("napkin", (0.2, 0.15, 0.2), (0.6, -0.1, 1.22), chrome)
    box("tray", (0.5, 0.35, 0.03), (-0.3, -0.15, 1.13), flat("#a84a3a"))
    cyl("tray_cup", 0.05, 0.16, (-0.4, -0.15, 1.22), flat("#e6dcc4"), verts=10)
    box("tower", (0.55, 0.35, 0.65), (-1.6, 0.05, 1.45), chrome, bevel=0.03)
    for k in range(3):
        box(f"tap{k}", (0.06, 0.1, 0.12), (-1.8 + k * 0.2, -0.17, 1.32), flat("#2a2826"))
    # Stools: chrome posts with red seats, one fallen over.
    for i, sx in enumerate((-1.8, -0.6, 0.6, 1.8)):
        if i == 2:
            cyl("fallen_seat", 0.2, 0.1, (sx + 0.3, -0.9, 0.2), red, rot=(math.radians(80), 0, 0.3))
            cyl("fallen_post", 0.04, 0.7, (sx - 0.05, -0.85, 0.1), chrome, rot=(0, math.radians(80), 0.3))
            continue
        cyl(f"stool_post{i}", 0.04, 0.72, (sx, -0.8, 0.36), chrome, verts=10)
        cyl(f"stool_base{i}", 0.2, 0.04, (sx, -0.8, 0.02), chrome)
        cyl(f"stool_seat{i}", 0.21, 0.1, (sx, -0.8, 0.76), red)
        C.torus(f"stool_ring{i}", 0.2, 0.02, (sx, -0.8, 0.71), chrome)


@asset("kiosk", 700, yaw=10, pitch=8, post=tidemark(0.6))
def _():
    """A peddler-cart kiosk: spoked wheels, a drawer cabinet, a spinner of sunglasses
    and a striped canopy with a bunch of balloons gone soft."""
    wood = paint("#7a5a3e", grime="#5e4530", scale=3, seed=1)
    teal = paint(TEAL, grime="#3e6a68", rust=0.15, seed=2)
    cream = paint("#d8ccb0", grime="#b5aa90", seed=3)
    brass = paint(BRASS, rust=0.3, seed=4)
    box("cabinet", (2.0, 0.9, 0.85), (0, 0, 0.75), teal, bevel=0.02)
    for r in range(2):
        for c in range(4):
            box(f"drawer{r}{c}", (0.42, 0.03, 0.3), (-0.72 + c * 0.48, -0.46, 0.95 - r * 0.38), cream)
            box(f"knob{r}{c}", (0.06, 0.03, 0.04), (-0.72 + c * 0.48, -0.48, 0.95 - r * 0.38), brass)
    box("top", (2.2, 1.05, 0.08), (0, 0, 1.22), wood)
    for sx in (-1, 1):   # spoked cart wheels
        C.torus(f"wheel{sx}", 0.36, 0.04, (sx * 0.75, -0.52, 0.36), paint("#3a3632", seed=5), rot=(math.radians(90), 0, 0))
        cyl(f"hub{sx}", 0.07, 0.08, (sx * 0.75, -0.52, 0.36), brass, rot=(math.radians(90), 0, 0))
        for k in range(8):
            a = k * math.pi / 8
            box(f"spoke{sx}{k}", (0.025, 0.02, 0.68), (sx * 0.75, -0.53, 0.36), wood, rot=(0, a, 0))
    cyl("handle", 0.03, 0.8, (-1.35, 0.0, 0.95), brass, rot=(0, math.radians(70), 0))
    # Sunglasses spinner and a tray of trinkets.
    cyl("spin_pole", 0.025, 1.0, (0.5, 0.0, 1.75), brass)
    for r in range(4):
        box(f"spin{r}", (0.42, 0.04, 0.03), (0.5, -0.05, 1.45 + r * 0.22), brass)
        for c in range(3):
            for e in (-0.035, 0.035):
                cyl(f"lens{r}{c}{e}", 0.03, 0.02, (0.37 + c * 0.13 + e, -0.09, 1.38 + r * 0.22), flat("#2a2c2e", shadow=0.9),
                    rot=(math.radians(90), 0, 0), verts=10)
    box("tray", (0.8, 0.5, 0.1), (-0.45, -0.05, 1.31), wood)
    rnd = random.Random(6)
    for k in range(8):
        C.sphere(f"trinket{k}", 0.05, (-0.75 + (k % 4) * 0.2, -0.15 + (k // 4) * 0.18, 1.39),
                 flat(rnd.choice((CORAL, TEAL, MUSTARD, "#9a7fa0", "#d8ccb0"))))
    # Canopy on four posts: striped, scalloped.
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl(f"post{sx}{sy}", 0.03, 1.3, (sx * 0.98, sy * 0.42, 1.9), brass, verts=8)
    red = paint("#a84a3a", grime="#7f3a2e", seed=7)
    for k in range(8):
        box(f"can{k}", (0.29, 1.2, 0.05), (-1.015 + k * 0.29, 0.0, 2.62), red if k % 2 else cream, rot=(math.radians(8), 0, 0))
    scallops(-1.16, 1.16, 8, 2.55, -0.62, (cream, red), r=0.14)
    bpy.ops.mesh.primitive_cone_add(radius1=0.25, radius2=0.0, depth=0.3, vertices=4, location=(0, 0, 2.82))
    bpy.context.active_object.data.materials.append(red)
    C.sphere("finial", 0.05, (0, 0, 3.0), brass)
    # Balloons that lost their helium: hanging low and wrinkled on their strings.
    for k, (bx, bz, c) in enumerate(((0.95, 2.1, CORAL), (1.1, 1.9, MUSTARD), (0.85, 1.75, TEAL))):
        box(f"string{k}", (0.008, 0.008, 2.5 - bz), (bx, -0.45, (2.55 + bz) / 2), flat("#d8ccb0"))
        C.sphere(f"balloon{k}", 0.15, (bx, -0.45, bz - 0.1), paint(c, scale=6, seed=10 + k), scale=(0.9, 0.9, 0.75))


# --- the department store and gallery ------------------------------------------------

def shop_body(W, H, facade, open_w, open_top, kick="#4f4a42"):
    """Piers and header round a central opening; facade front face at y = 0."""
    side = (W - open_w) / 2
    for sx in (-1, 1):
        box(f"pier{sx}", (side, 0.4, H), (sx * (open_w / 2 + side / 2), 0.2, H / 2), facade)
        box(f"kick{sx}", (side, 0.04, 0.35), (sx * (open_w / 2 + side / 2), -0.02, 0.175), paint(kick, seed=3))
    box("header", (open_w, 0.4, H - open_top), (0, 0.2, (H + open_top) / 2), facade)
    box("sill", (open_w + 0.1, 0.5, 0.05), (0, 0.2, 0.025), paint(kick, seed=4))


@asset("store_front_a", 900, yaw=6, pitch=5, post=tidemark())
def _():
    """A dress boutique: coral with a cream arch, a dead neon dress on a hanger, the
    shutter stuck halfway, hat stands in the windows."""
    W, H = 6.0, 4.0
    coral = paint(CORAL, grime="#a06e60", streaks=0.2, scale=1.2, seed=1, rust_color="#7a5048")
    cream = paint("#d8ccb0", grime="#b5aa90", streaks=0.15, seed=2)
    brass = paint(BRASS, rust=0.3, seed=3)
    shop_body(W, H, coral, 3.2, 2.9)
    # Arched parapet: an ellipse of cream with a coral inner band.
    slab("arch", arc(0, H - 0.05, 3.0, 0, math.pi, 32, rz=1.15), 0.3, -0.12, cream)
    slab("arch_in", arc(0, H - 0.05, 2.6, 0, math.pi, 32, rz=0.9), 0.05, -0.16, coral)
    for k in range(9):   # sunburst rays inside the arch
        a = math.pi * (k + 0.5) / 9
        ray = slab(f"ray{k}", [(-0.09, 0), (0.09, 0.0), (0.0, 0.8)], 0.02, -0.19, flat("#e2d6b8", shadow=0.85))
        ray.location = (0, 0, H - 0.05)
        ray.rotation_euler = (0, -(a - math.pi / 2), 0)
    box("cornice", (W + 0.2, 0.5, 0.12), (0, 0.0, H - 0.04), cream)
    # Dead neon: a dress on a hanger, two sparkles.
    hook = arc(0, 4.65, 0.08, -math.pi / 2, math.pi, 8)
    neon("hook", hook, NEON_PINK, -0.24)
    dress = [(0, 4.57), (-0.3, 4.4), (-0.18, 4.25), (-0.45, 3.95), (0.45, 3.95), (0.18, 4.25), (0.3, 4.4)]
    neon("dress", dress, NEON_PINK, -0.24, closed=True)
    for sx in (-1, 1):
        neon(f"spark{sx}", star_pts(sx * 1.35, 4.35, 0.17, inner=0.3, points=4), NEON_GOLD, -0.24, closed=True)
    # Opening: dark racks inside, the shutter jammed half up.
    interior(-1.6, 1.6, 0.05, 2.9, 0.0, seed=1, kind="racks")
    shutter(-1.6, 1.6, 2.9, 1.5, -0.04, paint("#a59a90", rust=0.35, streaks=0.2, seed=5), seed=1)
    for sx in (-1, 1):
        display_window(sx * 2.3, 1.05, 0.55, 2.6, cream, seed=sx + 5)
        cyl(f"hatpole{sx}", 0.02, 0.8, (sx * 2.3, -0.12, 1.0), brass)
        cyl(f"hatbrim{sx}", 0.28, 0.03, (sx * 2.3, -0.12, 1.42), flat("#6a4a5a"))
        C.sphere(f"hatcrown{sx}", 0.17, (sx * 2.3, -0.12, 1.48), flat("#6a4a5a"), scale=(1, 1, 0.8))
        box(f"hatband{sx}", (0.36, 0.02, 0.05), (sx * 2.3, -0.3, 1.47), flat("#c9a23a"))
        for k in range(3):   # pilaster flutes
            box(f"flute{sx}{k}", (0.05, 0.02, H - 0.5), (sx * (W / 2 - 0.15 - k * 0.12), -0.01, (H - 0.1) / 2 + 0.2), cream)
    for sx in (-1, 1):   # brass sconces
        cyl(f"sconce{sx}", 0.07, 0.25, (sx * 1.85, -0.1, 3.3), brass)
        bpy.ops.mesh.primitive_cone_add(radius1=0.06, radius2=0.14, depth=0.18, location=(sx * 1.85, -0.12, 3.5))
        bpy.context.active_object.data.materials.append(flat("#e2d6b8", shadow=0.85))


@asset("store_front_b", 900, yaw=6, pitch=5, post=tidemark())
def _():
    """An electronics shop: streamline teal with chrome speed lines, a capsule sign with
    a dead neon lightning bolt and television, a fin of dead bulbs, and the shutter
    hanging crooked over walls of dark screens."""
    W, H = 6.4, 3.8
    teal = paint(TEAL, grime="#3e6a68", streaks=0.2, scale=1.2, seed=1, rust_color="#3a4a44")
    cream = paint("#d8ccb0", grime="#b5aa90", streaks=0.15, seed=2)
    chrome = paint(CHROME, grime="#7f8786", rust=0.2, seed=3)
    shop_body(W, H, teal, 3.6, 2.8)
    for k in range(3):       # speed lines wrapping the piers
        z = 1.2 + k * 0.22
        for sx in (-1, 1):
            box(f"speed{sx}{k}", (1.4 - k * 0.3, 0.03, 0.07), (sx * (W / 2 - 0.7 + k * 0.15), -0.02, z), chrome)
    # Capsule sign band with rounded ends.
    cap = arc(-2.4, 3.65, 0.55, math.pi / 2, math.pi * 1.5, 12) + arc(2.4, 3.65, 0.55, -math.pi / 2, math.pi / 2, 12)
    slab("capsule", cap, 0.3, -0.25, cream)
    slab("capsule_band", [(x * 1.0, z) for x, z in arc(-2.4, 3.65, 0.42, math.pi / 2, math.pi * 1.5, 12)
                          + arc(2.4, 3.65, 0.42, -math.pi / 2, math.pi / 2, 12)], 0.03, -0.28, flat("#3a4a48", shadow=0.85))
    bolt = [(-0.15, 4.0), (0.12, 4.0), (-0.02, 3.72), (0.18, 3.72), (-0.2, 3.28), (-0.05, 3.6), (-0.25, 3.6)]
    neon("bolt", [(x - 1.2, z) for x, z in bolt], NEON_GOLD, -0.33, closed=True)
    tv = arc(0.6, 3.6, 0.32, -0.6, 0.6, 4) + arc(0.25, 3.6, 0.32, 0.6, math.pi - 0.6, 4)[1:]
    tv = [(0.95, 3.35), (0.95, 3.85), (0.25, 3.85), (0.25, 3.35)]
    neon("tv", tv, NEON_TEAL, -0.33, closed=True)
    neon("ant1", [(0.5, 3.85), (0.38, 4.08)], NEON_TEAL, -0.33)
    neon("ant2", [(0.7, 3.85), (0.82, 4.08)], NEON_TEAL, -0.33)
    neon("screen", arc(0.6, 3.6, 0.13, 0, math.tau, 10), NEON_TEAL, -0.33)
    for k in range(3):
        neon(f"wave{k}", arc(1.6 + k * 0.25, 3.62, 0.12 + k * 0.08, -0.7, 0.7, 6), NEON_PINK, -0.33)
    # A fin of dead bulbs standing up off the right end.
    slab("fin", [(0, 0), (0.6, 0), (0.6, 2.0), (0.3, 2.4), (0, 2.0)], 0.2, -0.25, paint(CORAL, grime="#a06e60", rust=0.15, seed=6)).location = (2.6, 0, 3.3)
    for k in range(6):
        C.sphere(f"bulb{k}", 0.07, (2.9, -0.3, 3.55 + k * 0.32), flat("#d8d0bc", shadow=0.8) if k != 4 else flat("#4a4640"))
    # Inside: walls of dark screens; the shutter hangs crooked, one end lower.
    interior(-1.8, 1.8, 0.05, 2.8, 0.0, seed=2, kind="screens")
    shutter(-1.8, 1.8, 2.8, 1.25, -0.04, paint("#8a9290", rust=0.4, streaks=0.2, seed=7), tilt=0.06, seed=2)
    # Windows: a console television on the left, a radio on the right.
    display_window(-2.45, 1.0, 0.6, 2.4, chrome, seed=8)
    box("tv_set", (0.75, 0.3, 0.6), (-2.45, -0.15, 1.0), paint("#7a5a3e", grime="#5e4530", seed=9), bevel=0.04)
    box("tv_screen", (0.5, 0.05, 0.4), (-2.5, -0.32, 1.02), flat("#3a403e", shadow=0.9))
    box("tv_glint", (0.04, 0.02, 0.2), (-2.4, -0.35, 1.08), flat("#8a9290", shadow=0.9), rot=(0, 0.5, 0))
    for k in range(4):
        box(f"tv_leg{k}", (0.03, 0.03, 0.3), (-2.75 + k * 0.2, -0.15, 0.55), flat("#2a2826"))
    display_window(2.45, 1.0, 0.6, 2.4, chrome, seed=10)
    box("radio", (0.7, 0.25, 0.42), (2.45, -0.15, 1.3), paint(MUSTARD, grime="#a5843f", seed=11), bevel=0.06)
    cyl("radio_grille", 0.14, 0.03, (2.3, -0.29, 1.3), flat("#5a4a32"), rot=(math.radians(90), 0, 0))
    cyl("radio_dial", 0.07, 0.03, (2.62, -0.29, 1.3), flat("#e2d6b8"), rot=(math.radians(90), 0, 0))


@asset("store_front_c", 900, yaw=6, pitch=5, post=tidemark())
def _():
    """A sweet and toy shop: mustard with candy-striped pilasters, toy-block parapet,
    a torn striped awning, dead neon lollipop and balloon, a gumball machine out front
    and a teddy bear still sitting in the window."""
    W, H = 5.6, 3.6
    mustard = paint(MUSTARD, grime="#a5843f", streaks=0.2, scale=1.2, seed=1, rust_color="#7a5a32")
    cream = paint("#d8ccb0", grime="#b5aa90", streaks=0.15, seed=2)
    red = paint("#a84a3a", grime="#7f3a2e", rust=0.1, seed=3)
    tealm = paint(TEAL, grime="#3e6a68", seed=4)
    shop_body(W, H, mustard, 3.0, 2.75)
    for sx in (-1, 1):       # candy stripes on the outer pilasters
        for k in range(9):
            box(f"candy{sx}{k}", (0.35, 0.03, 0.18), (sx * (W / 2 - 0.18), -0.02, 0.5 + k * 0.36), red,
                rot=(0, 0.5 * sx, 0))
    # Toy-block parapet: three blocks with circles on, and bunting between them.
    for k, (bx, bw, bh, m) in enumerate(((-1.8, 1.1, 0.9, red), (0.0, 1.5, 1.3, tealm), (1.8, 1.1, 0.75, cream))):
        box(f"block{k}", (bw, 0.4, bh), (bx, 0.0, H + bh / 2), m, bevel=0.04)
        cyl(f"dot{k}", bw * 0.25, 0.03, (bx, -0.21, H + bh / 2), flat("#e2d6b8" if m is not cream else "#a84a3a", shadow=0.8),
            rot=(math.radians(90), 0, 0))
    for k in range(10):
        x = -2.6 + k * 0.55
        slab(f"flag{k}", [(-0.15, 0), (0.15, 0), (0, -0.28)], 0.02, -0.3,
             flat((CORAL, MUSTARD, NEON_TEAL)[k % 3])).location = (x, 0, H + 0.05 - 0.1 * math.sin(k / 9 * math.pi))
    # Dead neon: a lollipop swirl on the tall block, a balloon on the left.
    spiral = [(0.0 + 0.04 * t * math.cos(t), H + 0.75 + 0.04 * t * math.sin(t)) for t in np.linspace(0.0, 4.2 * math.pi, 40)]
    neon("swirl", spiral, NEON_PINK, -0.28)
    neon("stick", [(0.0, H + 0.2), (0.0, H + 0.2 + 0.03)], NEON_PINK, -0.28)
    neon("balloon", arc(-1.8, H + 0.55, 0.2, 0, math.tau, 14, rz=0.26), NEON_TEAL, -0.28)
    neon("bstring", [(-1.8, H + 0.29), (-1.75, H + 0.18), (-1.85, H + 0.1)], NEON_TEAL, -0.28)
    # Striped awning over the opening, one panel torn and hanging.
    for k in range(10):
        x = -1.5 + (k + 0.5) * 0.3
        if k == 7:
            box(f"aw{k}", (0.3, 0.05, 0.9), (x, -0.5, 2.45), red if k % 2 else cream, rot=(0.2, 0.2, 0))
            continue
        box(f"aw{k}", (0.31, 0.9, 0.05), (x, -0.45, 3.05), red if k % 2 else cream, rot=(math.radians(20), 0, 0))
    scallops(-1.5, 0.6, 7, 2.88, -0.92, (cream, red), r=0.14)
    scallops(0.9, 1.5, 2, 2.88, -0.92, (cream, red), r=0.14)
    # Opening: jars on shelves, shutter half up.
    interior(-1.45, 1.45, 0.05, 2.75, 0.0, seed=3, kind="shelves")
    shutter(-1.45, 1.45, 2.75, 1.6, -0.04, paint("#a59a90", rust=0.35, seed=5), seed=3)
    # Window: a teddy bear, a little damp; and a stack of blocks.
    display_window(-2.15, 0.9, 0.6, 2.3, cream, seed=6)
    bear = paint("#8a6a48", grime="#6a5034", scale=6, seed=7)
    C.sphere("bear_body", 0.22, (-2.2, -0.15, 0.95), bear, scale=(1, 0.8, 1.15))
    C.sphere("bear_head", 0.16, (-2.2, -0.18, 1.32), bear)
    for sx in (-1, 1):
        C.sphere(f"bear_ear{sx}", 0.06, (-2.2 + sx * 0.12, -0.18, 1.45), bear)
        C.sphere(f"bear_leg{sx}", 0.08, (-2.2 + sx * 0.12, -0.3, 0.76), bear, scale=(1, 1.4, 0.8))
    C.sphere("bear_snout", 0.06, (-2.2, -0.32, 1.28), flat("#c4a882"))
    for sx in (-1, 1):
        C.sphere(f"bear_eye{sx}", 0.02, (-2.2 + sx * 0.06, -0.33, 1.36), flat(DARK))
    display_window(2.15, 0.9, 0.6, 2.3, cream, seed=9)
    for k, (bx, bz, c) in enumerate(((2.0, 0.8, CORAL), (2.3, 0.8, TEAL), (2.15, 1.07, MUSTARD))):
        box(f"tblock{k}", (0.26, 0.26, 0.26), (bx, -0.2, bz), paint(c, seed=12 + k), bevel=0.02, rot=(0, 0, 0.2 * k))
    # Gumball machine out front (its globe is painted, not glass).
    cyl("gb_base", 0.2, 0.6, (2.0, -0.85, 0.3), red, verts=16)
    cyl("gb_neck", 0.15, 0.12, (2.0, -0.85, 0.66), paint(CHROME, seed=8), verts=16)
    C.sphere("gb_globe", 0.28, (2.0, -0.85, 0.98), flat("#d8d6c8", shadow=0.85))
    rnd = random.Random(9)
    for k in range(14):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.0, 0.2)
        C.sphere(f"gum{k}", 0.045, (2.0 + r * math.cos(a), -1.1, 0.98 + r * math.sin(a) * 0.9),
                 flat(rnd.choice(("#b8432f", "#3f6f8c", "#c9a23a", "#5d7a3a", "#d3a3ae"))))
    C.sphere("gb_cap", 0.08, (2.0, -0.85, 1.28), red)


def mannequin(x, y, outfit=None, arm=(0.15, -0.15), skin=None, rot_z=0.0, lying=False):
    """A faceless display mannequin on its stand rod. Returns the parts' pivot."""
    skin = skin or paint("#d9cfbd", grime="#b9ae98", scale=4, seed=int(x * 10) % 7)
    parts = []
    P = parts.append
    for sx in (-1, 1):
        P(cyl("leg", 0.06, 0.85, (sx * 0.1, 0, 0.45), skin, rot=(0, sx * 0.05, 0), verts=12))
    P(C.sphere("hips", 0.17, (0, 0, 0.92), skin, scale=(1.2, 0.8, 0.7)))
    P(C.sphere("torso", 0.2, (0, 0, 1.22), skin, scale=(1.1, 0.75, 1.4)))
    P(cyl("neck", 0.045, 0.15, (0, 0, 1.55), skin, verts=10))
    P(C.sphere("head", 0.12, (0, 0, 1.72), skin, scale=(0.85, 0.9, 1.15)))
    for sx, a in zip((-1, 1), arm):
        if a is None:
            continue
        # a: radians the arm swings out and up from hanging straight down.
        d = (sx * math.sin(a), -math.cos(a))
        P(cyl("arm", 0.04, 0.6, (sx * 0.24 + d[0] * 0.3, 0, 1.42 + d[1] * 0.3), skin,
              rot=(0, math.atan2(d[0], d[1]), 0), verts=10))
        P(C.sphere("hand", 0.05, (sx * 0.24 + d[0] * 0.62, 0, 1.42 + d[1] * 0.62), skin))
    if outfit == "dress":
        bpy.ops.mesh.primitive_cone_add(radius1=0.42, radius2=0.2, depth=0.95, vertices=24, location=(0, 0, 0.95))
        o = bpy.context.active_object
        o.data.materials.append(paint(CORAL, grime="#a06e60", streaks=0.2, scale=3, seed=21))
        P(o)
        P(box("belt", (0.42, 0.32, 0.05), (0, 0, 1.12), flat(MUSTARD)))
    elif outfit == "suit":
        P(box("jacket", (0.48, 0.34, 0.6), (0, 0, 1.18), paint(TEAL, grime="#3e6a68", scale=3, seed=22), bevel=0.06))
        P(box("lapel", (0.08, 0.02, 0.3), (0, -0.18, 1.3), flat("#d8ccb0")))
        P(cyl("brim", 0.2, 0.025, (0, 0, 1.82), flat("#4a3a32")))
        P(cyl("crown", 0.12, 0.16, (0, 0, 1.9), flat("#4a3a32")))
        P(box("hatband", (0.25, 0.25, 0.03), (0, 0, 1.85), flat("#a84a3a")))
    rodm = paint(CHROME, rust=0.3, seed=23)
    P(cyl("rod", 0.015, 0.4, (0.1, 0, 0.2), rodm, verts=6))
    pivot = box("pivot", (0.01, 0.01, 0.01), (0, 0, 0), None)
    pivot.hide_render = True
    for p in parts:
        C.parent(p, pivot)
    pivot.location = (x, y, 0)
    pivot.rotation_euler = (0, 0, rot_z)
    if lying:
        pivot.rotation_euler = (0, math.radians(-90), rot_z)
    return pivot


@asset("mannequin_display", 800, yaw=10, pitch=10, post=tidemark(0.55))
def _():
    """A round display plinth with a sunburst screen: a mannequin in a coral dress, one
    in a teal suit and hat waving at nobody, and one toppled with an arm off."""
    plinth = paint("#7a3a3a", grime="#5a2c2c", scale=4, seed=1)
    chrome = paint(CHROME, grime="#7f8786", rust=0.2, seed=2)
    cyl("plinth", 1.4, 0.38, (0, 0, 0.19), paint(TERRAZZO, grime="#857d6e", seed=3), verts=40)
    cyl("carpet", 1.32, 0.04, (0, 0, 0.39), plinth, verts=40)
    C.torus("band", 1.4, 0.03, (0, 0, 0.3), chrome)
    screen = slab("screen", arc(0, 0, 1.4, 0.1, math.pi - 0.1, 24, rz=1.0) + [(-1.35, -1.4), (1.35, -1.4)], 0.08, 0.0,
                  paint(MINT, grime="#76927f", streaks=0.2, seed=4))
    screen.location = (0, 0.95, 2.0)
    for k in range(11):
        a = math.pi * (k + 0.5) / 11
        r = slab(f"ray{k}", [(-0.07, 0), (0.07, 0), (0.0, 1.15)], 0.02, -0.02, flat("#e2d6b8", shadow=0.85))
        r.location = (0, 0.95, 2.05)
        r.rotation_euler = (0, -(a - math.pi / 2), 0)
    C.sphere("sun", 0.25, (0, 0.92, 2.05), flat(MUSTARD), scale=(1, 0.2, 1))
    m1 = mannequin(-0.6, -0.1, outfit="dress", arm=(0.25, 0.35))
    m1.location.z = 0.41
    m2 = mannequin(0.55, 0.15, outfit="suit", arm=(0.2, 2.4))
    m2.location.z = 0.41
    m3 = mannequin(0.0, -0.75, arm=(None, 0.1), rot_z=0.15, lying=True)
    m3.location = (0.95, -0.75, 0.6)
    skin = paint("#d9cfbd", grime="#b9ae98", scale=4, seed=5)
    cyl("lost_arm", 0.04, 0.62, (-1.2, -1.45, 0.05), skin, rot=(0, math.radians(90), 0.4), verts=10)
    C.sphere("lost_hand", 0.05, (-0.9, -1.55, 0.05), skin)


@asset("clothing_rack", 600, yaw=10, pitch=8, post=tidemark(0.5))
def _():
    """A chrome clothes rail on casters, still half full: shirts and dresses hung face
    out in faded colours, price tags, a sale star on top, one dress slipped off onto
    the floor."""
    chrome = paint(CHROME, grime="#7f8786", rust=0.3, seed=1)
    for sx in (-1, 1):
        cyl(f"upright{sx}", 0.025, 1.5, (sx * 0.85, 0.1, 0.8), chrome, verts=10)
        box(f"foot{sx}", (0.06, 0.6, 0.05), (sx * 0.85, 0.1, 0.08), chrome)
        for sy in (-1, 1):
            cyl(f"caster{sx}{sy}", 0.05, 0.04, (sx * 0.85, 0.1 + sy * 0.27, 0.05), flat("#2a2826"), rot=(0, math.radians(90), 0))
    cyl("rail", 0.022, 1.8, (0, 0.1, 1.5), chrome, rot=(0, math.radians(90), 0), verts=10)
    cyl("topper_pole", 0.015, 0.25, (0.0, 0.1, 1.63), chrome, verts=6)
    slab("topper", star_pts(0, 0, 0.17), 0.02, 0.08, flat(MUSTARD)).location = (0, 0, 1.88)
    rnd = random.Random(2)
    cols = ("#b07a6e", "#6f8f8a", "#c4a86a", "#8a7fa0", "#a8a090", "#7a8fa8", "#b8836a")
    for i, x in enumerate((-0.62, -0.38, -0.12, 0.12, 0.36, 0.6)):
        y = 0.1 - 0.05 * (i % 2) - i * 0.012
        mat = paint(rnd.choice(cols), grime="#7a7464", streaks=0.3, scale=4, seed=i)
        if i in (1, 4):
            pts = [(-0.11, 0), (0.11, 0), (0.3, -1.0), (-0.3, -1.0)]
        else:
            pts = [(-0.13, 0), (0.13, 0), (0.26, -0.06), (0.36, -0.32), (0.24, -0.38), (0.21, -0.78), (-0.21, -0.78),
                   (-0.24, -0.38), (-0.36, -0.32), (-0.26, -0.06)]
        g = slab(f"garment{i}", pts, 0.03, y, mat)
        g.location = (x, 0, 1.43)
        g.rotation_euler = (0, rnd.uniform(-0.06, 0.06), 0)
        tube(f"hanger{i}", [(x - 0.16, 1.43), (x, 1.5), (x + 0.16, 1.43)], 0.008, chrome, y=y - 0.01)
        tube(f"hook{i}", arc(x, 1.53, 0.035, -math.pi / 2, math.pi, 6), 0.007, chrome, y=0.1)
        if i % 2 == 0:
            box(f"collar{i}", (0.12, 0.02, 0.06), (x, y - 0.025, 1.4), flat("#d8ccb0", shadow=0.85))
            box(f"tag{i}", (0.06, 0.01, 0.08), (x + 0.12, y - 0.03, 1.3), flat("#d8ccb0", shadow=0.85))
    fallen = slab("fallen", [(-0.12, 0), (0.12, 0), (0.32, -0.9), (-0.32, -0.9)], 0.03, 0.0,
                  paint("#b07a6e", grime="#7a5a50", scale=4, seed=40))
    fallen.location = (0.5, -0.35, 0.03)
    fallen.rotation_euler = (math.radians(-90), 0, 0.5)
    tube("fallen_hanger", [(-0.18, 0.02), (0.0, 0.06), (0.18, 0.02)], 0.008, chrome, y=-0.45)


@asset("cinema_marquee", 1000, yaw=6, pitch=5, post=tidemark())
def _():
    """The mall cinema: a maroon and gold front, a big marquee ringed with bulbs (a few
    still glowing), picture posters, a round ticket booth and a fallen velvet rope.
    The letter board shows pictures, not words: a rocket, a heart, a comet."""
    W, H = 8.0, 5.2
    maroon = paint("#7a3a3e", grime="#5a2c2e", streaks=0.2, scale=1.2, seed=1, rust_color="#4a2a2a")
    gold = paint("#c9a23a", grime="#9a7a2e", rust=0.2, seed=2)
    cream = paint("#e0d4b6", grime="#bfb294", streaks=0.1, seed=3)
    dark = flat("#1d1a18", shadow=0.95)
    box("wall", (W, 0.4, H), (0, 0.2, H / 2), maroon)
    for k in range(13):      # deco fluting on the upper wall
        box(f"flute{k}", (0.12, 0.05, 1.3), (-3.6 + k * 0.6, -0.02, 4.75), paint("#8a4448", seed=4))
    box("cornice", (W + 0.2, 0.5, 0.18), (0, 0.0, H + 0.09), gold)
    for k in range(5):       # stepped deco crown
        w = 2.6 - k * 0.5
        box(f"crown{k}", (w, 0.4, 0.22), (0, 0.0, H + 0.29 + k * 0.22), maroon if k % 2 else gold)
    # Doors under the marquee, with brass push bars.
    for k in range(3):
        x = -2.0 + k * 2.0
        box(f"door{k}", (1.6, 0.05, 2.3), (x, -0.02, 1.15), dark)
        box(f"doorframe{k}", (1.7, 0.04, 0.08), (x, -0.03, 2.32), gold)
        box(f"split{k}", (0.04, 0.06, 2.3), (x, -0.04, 1.15), gold)
        for sx in (-1, 1):
            box(f"bar{k}{sx}", (0.5, 0.05, 0.05), (x + sx * 0.4, -0.08, 1.1), gold)
            box(f"glint{k}{sx}", (0.04, 0.02, 0.6), (x + sx * 0.4 + 0.2, -0.06, 1.7), flat("#5a5650", shadow=0.9), rot=(0, 0.5, 0))
    # Marquee: a deep box out from the wall, its face a letter board of pictures.
    box("marquee", (7.2, 1.8, 1.2), (0, -0.9, 3.15), maroon, bevel=0.03)
    box("board", (6.4, 0.04, 0.85), (0, -1.82, 3.15), cream)
    for k, (x, z) in enumerate(((-2.2, 3.15), (0.0, 3.15), (2.2, 3.15))):
        box(f"slot{k}", (1.6, 0.02, 0.7), (x, -1.85, z), flat("#d2c6a8", shadow=0.85))
    pic = flat("#2a2624", shadow=0.85)
    slab("rocket", [(0, 0.32), (0.1, 0.12), (0.1, -0.15), (0.2, -0.28), (-0.2, -0.28), (-0.1, -0.15), (-0.1, 0.12)], 0.02, -1.88,
         pic).location = (-2.2, 0, 3.15)
    slab("planet", arc(0, 0, 0.12, 0, math.tau, 14), 0.02, -1.88, pic).location = (-1.7, 0, 3.3)
    heart = [(0.0, -0.25)] + arc(-0.12, 0.05, 0.13, math.pi + 0.7, 0, 10) + arc(0.12, 0.05, 0.13, math.pi, -0.7, 10)
    slab("heart", heart, 0.02, -1.88, flat("#8a3a3a", shadow=0.85)).location = (0.0, 0, 3.12)
    slab("comet", star_pts(0, 0, 0.18), 0.02, -1.88, pic).location = (2.45, 0, 3.25)
    for k in range(3):
        box(f"tail{k}", (0.5 - k * 0.1, 0.02, 0.04), (2.05 - k * 0.05, -1.88, 3.3 - k * 0.08), pic, rot=(0, 0.25, 0))
    # Bulbs round the marquee's face; a few still glow.
    rnd = random.Random(5)
    lit = glow("#ffd9a0", 2.2)
    deadb = flat("#cfc7b2", shadow=0.8)
    for row_z in (2.62, 3.68):
        for k in range(26):
            x = -3.4 + k * 6.8 / 25
            C.sphere(f"bulb{row_z}{k}", 0.055, (x, -1.83, row_z), lit if rnd.random() < 0.12 else deadb)
    box("marq_trim_top", (7.3, 1.85, 0.08), (0, -0.9, 3.78), gold)
    box("marq_trim_bot", (7.3, 1.85, 0.08), (0, -0.9, 2.52), gold)
    # The blade sign: a tall fin with discs where its letters would be, and a dead neon star.
    fin = paint(CORAL, grime="#a06e60", rust=0.15, seed=6)
    slab("blade", [(-0.45, 0), (0.45, 0), (0.45, 2.4), (0.0, 2.9), (-0.45, 2.4)], 0.25, -0.6, fin).location = (0, 0, 3.8)
    for k in range(4):
        cyl(f"disc{k}", 0.24, 0.04, (0, -0.62, 4.25 + k * 0.52), cream, rot=(math.radians(90), 0, 0))
    for sx in (-1, 1):
        for k in range(9):
            C.sphere(f"chase{sx}{k}", 0.05, (sx * 0.38, -0.63, 3.95 + k * 0.28), lit if (k == 3 and sx > 0) else deadb)
    neon("star", star_pts(0, 6.25, 0.3), NEON_GOLD, -0.68, closed=True)
    # Posters either side of the doors.
    for sx, col, kind in ((-1, "#3f5a7a", "rocket"), (1, "#7a3f5a", "heart")):
        x = sx * 3.45
        box(f"pframe{sx}", (0.9, 0.08, 1.4), (x, -0.04, 1.45), gold, bevel=0.02)
        box(f"poster{sx}", (0.72, 0.05, 1.2), (x, -0.08, 1.45), flat(col, shadow=0.85))
        C.sphere(f"pmoon{sx}", 0.18, (x + 0.12, -0.11, 1.75), flat("#d8ccb0"), scale=(1, 0.1, 1))
        if kind == "rocket":
            slab("prk", [(0, 0.35), (0.09, 0.15), (0.09, -0.15), (0.18, -0.28), (-0.18, -0.28), (-0.09, -0.15), (-0.09, 0.15)],
                 0.02, -0.12, flat("#e0d4b6")).location = (x - 0.1, 0, 1.3)
        else:
            slab("pht", heart, 0.02, -0.12, flat("#e0d4b6")).location = (x - 0.05, 0, 1.25)
        box(f"pbar{sx}", (0.5, 0.02, 0.06), (x, -0.12, 0.98), flat("#e0d4b6"))
    # Round-fronted ticket booth.
    cyl("booth", 0.75, 2.0, (0, -1.3, 1.0), cream, verts=24)
    box("booth_win", (1.0, 0.1, 0.6), (0, -2.0, 1.55), dark)
    box("booth_glint", (0.04, 0.02, 0.35), (0.25, -2.07, 1.6), flat("#8a8680", shadow=0.9), rot=(0, 0.5, 0))
    box("booth_sill", (1.1, 0.25, 0.05), (0, -2.0, 1.22), gold)
    cyl("booth_band", 0.77, 0.15, (0, -1.3, 0.6), maroon, verts=24)
    bpy.ops.mesh.primitive_uv_sphere_add(radius=0.8, location=(0, -1.3, 2.0))
    dome = bpy.context.active_object
    dome.scale = (1, 1, 0.45)
    dome.data.materials.append(gold)
    C.sphere("booth_ball", 0.08, (0, -1.3, 2.42), gold)
    # Velvet rope: two brass posts standing, one fallen, the rope in the water.
    for k, x in enumerate((-2.6, -1.4)):
        cyl(f"rp{k}", 0.04, 0.9, (x, -2.2, 0.45), gold, verts=10)
        C.sphere(f"rpb{k}", 0.07, (x, -2.2, 0.92), gold)
        cyl(f"rpbase{k}", 0.16, 0.05, (x, -2.2, 0.025), gold)
    tube("rope", [(-2.6, 0.85), (-2.3, 0.62), (-2.0, 0.57), (-1.7, 0.62), (-1.4, 0.85)], 0.035, flat("#8a2a2e"), y=-2.2)
    cyl("rp_fallen", 0.04, 0.9, (1.6, -2.3, 0.06), gold, rot=(0, math.radians(90), 0.3), verts=10)
    tube("rope2", [(1.15, 0.05), (1.5, 0.03), (1.9, 0.05)], 0.035, flat("#8a2a2e"), y=-2.4)


@asset("food_table", 600, yaw=10, pitch=10, post=tidemark(0.5))
def _():
    """A food-court table under a striped umbrella, two moulded chairs pushed back;
    a cup and a tray left behind. (Extra: furnishes battle_foodcourt and areas.)"""
    chrome = paint(CHROME, grime="#7f8786", rust=0.3, seed=1)
    top = paint("#d8ccb0", grime="#b5aa90", seed=2)
    cyl("table_top", 0.5, 0.05, (0, 0, 0.74), top, verts=32)
    C.torus("table_edge", 0.5, 0.02, (0, 0, 0.74), chrome)
    cyl("table_post", 0.04, 0.72, (0, 0, 0.37), chrome, verts=10)
    cyl("table_foot", 0.3, 0.04, (0, 0, 0.02), chrome, verts=24)
    cyl("umb_pole", 0.025, 1.6, (0, 0, 1.5), chrome, verts=8)
    red = paint("#a84a3a", grime="#7f3a2e", seed=3)
    n = 8
    for k in range(n):
        a0, a1 = k * math.tau / n, (k + 1) * math.tau / n
        pts = [(0.0, 0.0, 2.3), (1.1 * math.cos(a0), 1.1 * math.sin(a0), 1.95), (1.1 * math.cos(a1), 1.1 * math.sin(a1), 1.95)]
        mesh = bpy.data.meshes.new(f"umb{k}")
        mesh.from_pydata(pts, [], [(0, 1, 2)])
        obj = bpy.data.objects.new(f"umb{k}", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.data.materials.append(red if k % 2 else top)
    rnd = random.Random(4)
    for k in range(n):
        a = (k + 0.5) * math.tau / n
        C.sphere(f"umb_tip{k}", 0.03, (1.1 * math.cos(a - math.pi / n), 1.1 * math.sin(a - math.pi / n), 1.95), chrome)
    chair = paint(MUSTARD, grime="#a5843f", rust=0.1, seed=5)

    def seat(x, y, rz, tipped=False):
        parts = [box("seat", (0.42, 0.42, 0.05), (0, 0, 0.45), chair, bevel=0.02),
                 box("back", (0.42, 0.05, 0.4), (0, 0.2, 0.72), chair, bevel=0.02)]
        for sx in (-1, 1):
            for sy in (-1, 1):
                parts.append(cyl("leg", 0.015, 0.45, (sx * 0.18, sy * 0.18, 0.22), chrome, verts=6))
        pivot = box("pivot", (0.01, 0.01, 0.01), (0, 0, 0), None)
        pivot.hide_render = True
        for p in parts:
            C.parent(p, pivot)
        pivot.location = (x, y, 0)
        pivot.rotation_euler = (math.radians(-75) if tipped else 0, 0, rz)
        if tipped:
            pivot.location.z = 0.2
    seat(-0.75, -0.05, -0.3)
    seat(0.8, 0.2, math.pi / 2 + 0.5)
    box("tray", (0.4, 0.3, 0.02), (-0.15, -0.1, 0.78), red, rot=(0, 0, 0.2))
    cyl("cup", 0.045, 0.15, (0.2, -0.15, 0.84), flat("#e6dcc4"), verts=12)
    box("cupband", (0.095, 0.095, 0.03), (0.2, -0.15, 0.86), flat("#b8432f"))
