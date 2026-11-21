"""Chapter 3 outside and under the Drowned Mall: the dead 1960s entrance and its
flooded car park (`mall_lot`), and the service tunnels down to the sealed Vault
(`mall_tunnels`).

    $B -b --factory-startup -P "$S\\mall_lot_family.py" -- [preview] [name ...]
"""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403
import envkit as K
from mallkit import *  # noqa: F401,F403
from mathutils import Vector

CONCRETE_PALE = "#a8a294"


# --- the car park ----------------------------------------------------------------------

@asset("mall_facade", 1000, yaw=6, pitch=5, post=tidemark(0.6))
def _():
    """The mall's front: breeze-block wings, a tall glass entrance under a folded-plate
    canopy, a starburst on the fascia, and the great pylon sign broken off its legs and
    lying propped against the stumps."""
    conc = paint(CONCRETE_PALE, grime="#878172", streaks=0.3, scale=1.0, seed=1, rust_color="#6a6456")
    block = paint("#c4bca8", grime="#a39b86", streaks=0.25, scale=1.4, seed=2, rust_color="#7a7262")
    teal = paint(TEAL, grime="#3e6a68", rust=0.2, streaks=0.15, seed=3)
    chrome = paint(CHROME, grime="#7f8786", rust=0.3, seed=4)
    dark = flat("#1d2022", shadow=0.95)
    hole = flat("#2e2c28", shadow=0.95)
    # Wings: a long low box with breeze-block screens.
    box("body", (16.0, 3.0, 4.8), (0, 1.5, 2.4), conc)
    box("base", (16.0, 0.08, 0.5), (0, -0.04, 0.25), paint("#6a645a", seed=5))
    for side in (-1, 1):
        x0 = side * 3.6
        for c in range(10):
            for r in range(8):
                x = x0 + side * (0.25 + c * 0.42)
                z = 1.0 + r * 0.42
                box(f"bb{side}{c}{r}", (0.4, 0.04, 0.4), (x, -0.03, z), block)
                cyl(f"bbh{side}{c}{r}", 0.13, 0.05, (x, -0.05, z), hole, rot=(math.radians(90), 0, 0), verts=12)
        box(f"bbframe_t{side}", (4.4, 0.12, 0.1), (side * 5.75, -0.06, 4.35), conc)
        box(f"bbframe_b{side}", (4.4, 0.12, 0.1), (side * 5.75, -0.06, 0.76), conc)
    box("fascia", (16.2, 0.5, 0.8), (0, -0.1, 5.1), teal)
    box("fascia_line", (16.2, 0.04, 0.06), (0, -0.37, 4.78), chrome)
    # Fascia starbursts at each end.
    for sx in (-1, 1):
        for k in range(8):
            a = k * math.pi / 8
            box(f"fb{sx}{k}", (0.9, 0.03, 0.06), (sx * 6.2, -0.38, 5.1), flat("#d8ccb0", shadow=0.85), rot=(0, a, 0))
        C.sphere(f"fbc{sx}", 0.12, (sx * 6.2, -0.4, 5.1), flat(MUSTARD), scale=(1, 0.3, 1))
    # The entrance: a taller glass hall with chrome mullions.
    box("hall", (6.0, 2.0, 6.6), (0, -0.2, 3.3), conc)
    box("hall_glass", (5.4, 0.06, 5.2), (0, -1.22, 3.0), dark)
    for k in range(7):
        box(f"mull{k}", (0.07, 0.1, 5.2), (-2.7 + k * 0.9, -1.27, 3.0), chrome)
    for z in (2.45, 4.2):
        box(f"transom{z}", (5.4, 0.1, 0.07), (0, -1.27, z), chrome)
    for k in range(4):       # the grey sky reflected in big slanting bands
        slab(f"refl{k}", [(0, 0), (0.5 + 0.2 * (k % 2), 0), (1.6, 2.6), (1.1, 2.6)], 0.02, -1.25,
             flat("#3a4448", shadow=0.95)).location = (-2.6 + k * 1.35, 0, 2.6 - (k % 2) * 1.9)
    # The mall's emblem on the parapet: a ring and starburst, dead neon round it.
    cyl("emblem", 0.75, 0.15, (0, -1.25, 6.0), paint(TEAL, grime="#3e6a68", rust=0.2, seed=30), rot=(math.radians(90), 0, 0))
    for k in range(8):
        box(f"eray{k}", (1.2, 0.03, 0.07), (0, -1.35, 6.0), flat(MUSTARD, shadow=0.8), rot=(0, k * math.pi / 8, 0))
    C.sphere("ecore", 0.16, (0, -1.38, 6.0), flat("#d8ccb0"), scale=(1, 0.3, 1))
    neon("ering", arc(0, 6.0, 0.88, 0, math.tau, 28), NEON_PINK, -1.42)
    for k in range(6):       # glints, some panes boarded or shattered
        x = -2.25 + k * 0.9
        if k == 1:
            box("ply", (0.84, 0.05, 2.3), (x, -1.32, 1.2), paint("#8a6a48", seed=6))
            for sgn in (-1, 1):
                box(f"plyx{sgn}", (0.06, 0.04, 2.5), (x, -1.36, 1.2), paint("#6a5034", seed=7), rot=(0, sgn * 0.33, 0))
        elif k == 4:
            slab("shard", [(-0.42, 0), (0.1, 0), (-0.3, 0.9)], 0.02, -1.33, flat("#5b6a72", shadow=0.8)).location = (x, 0, 2.45)
            slab("shard2", [(0.42, 0), (0.42, 0.6), (0.05, 0)], 0.02, -1.33, flat("#5b6a72", shadow=0.8)).location = (x, 0, 2.45)
        else:
            box(f"glint{k}", (0.05, 0.02, 0.9), (x + 0.2, -1.3, 3.3), flat("#8a9496", shadow=0.9), rot=(0, 0.5, 0))
        if k in (2, 3):
            box(f"pushbar{k}", (0.5, 0.06, 0.05), (x, -1.34, 1.1), chrome)
    # Folded-plate canopy: a zigzag of tilted plates, on slim steel columns.
    for k in range(8):
        x = -3.5 + k * 1.0
        sgn = 1 if k % 2 else -1
        box(f"fold{k}", (1.06, 3.0, 0.08), (x + 0.5, -2.2, 3.85), paint("#d8d0bc", grime="#b2a990", seed=8 + k % 2),
            rot=(0, sgn * math.radians(14), 0))
    zig = [(-4.0, 3.55)]
    for k in range(8):
        zig += [(-3.5 + k * 1.0, 3.55 + (0.5 if k % 2 == 0 else 0.0) - 0.25)]
    zig += [(4.0, 3.55)]
    zig = [(-4.0, 3.45)] + [(-4.0 + k * 1.0, 3.45 + (0.55 if k % 2 else 0.0)) for k in range(9)]
    top = [(x, z + 0.22) for x, z in zig]
    slab("canopy_face", zig + top[::-1], 0.12, -3.78, paint("#d8d0bc", grime="#b2a990", streaks=0.2, seed=31))
    tube("canopy_edge", top, 0.04, chrome, y=-3.8)
    for sx in (-1, 1):
        cyl(f"col{sx}", 0.08, 3.7, (sx * 3.3, -3.4, 1.85), paint("#4c5452", rust=0.4, seed=10))
    # The pylon sign: two legs snapped off, the sign leaning against them in the water.
    legs = paint("#9a9486", grime="#7a7466", streaks=0.3, seed=11)
    for k, (lx, top) in enumerate(((6.4, 3.4), (7.6, 2.6))):
        slab(f"leg{k}", [(-0.32, 0), (0.32, 0), (0.32, top - 0.2), (0.08, top + 0.15), (-0.1, top - 0.08), (-0.32, top)],
             0.5, -3.2, legs)
        bpy.context.scene.objects[f"leg{k}"].location = (lx, 0, 0)
        box(f"legstripe{k}", (0.64, 0.03, 0.3), (lx, -3.22, 1.6), teal)
        for r in range(3):
            cyl(f"rebar{k}{r}", 0.02, 0.6, (lx - 0.15 + r * 0.15, -3.0, top + 0.2), paint(RUST, seed=12 + r),
                rot=(0, (r - 1) * 0.4, 0), verts=6)
    sign = []
    W, H = 4.2, 1.9
    outline = arc(-W / 2 + H / 2, 0, H / 2, math.pi / 2, math.pi * 1.5, 12) + arc(W / 2 - H / 2, 0, H / 2, -math.pi / 2, math.pi / 2, 12)
    sign.append(slab("sign", outline, 0.3, -0.15, paint("#d8ccb0", grime="#b5aa90", streaks=0.2, seed=13)))
    inner = arc(-W / 2 + H / 2, 0, H / 2 - 0.18, math.pi / 2, math.pi * 1.5, 12) + arc(W / 2 - H / 2, 0, H / 2 - 0.18, -math.pi / 2, math.pi / 2, 12)
    sign.append(slab("sign_in", inner, 0.03, -0.18, teal))
    for k in range(12):
        a = k * math.pi / 12
        sign.append(box(f"burst{k}", (1.3, 0.03, 0.07), (-1.0, -0.2, 0), flat(MUSTARD, shadow=0.8), rot=(0, a, 0)))
    sign.append(C.sphere("burst_c", 0.2, (-1.0, -0.22, 0), flat("#d8ccb0"), scale=(1, 0.3, 1)))
    bag = [(0.55, -0.45), (1.45, -0.45), (1.55, 0.35), (0.45, 0.35)]
    sign.append(slab("bag", bag, 0.03, -0.21, flat(CORAL, shadow=0.8)))
    tube("bag_handle", arc(1.0, 0.35, 0.22, 0, math.pi, 8), 0.035, flat(CORAL, shadow=0.8), y=-0.22)
    sign.append(bpy.context.scene.objects["bag_handle0"])
    for k in range(1, 8):
        sign.append(bpy.context.scene.objects[f"bag_handle{k}"])
    for k in range(14):      # dead bulbs round the rim
        a = k * math.tau / 14
        sign.append(C.sphere(f"sb{k}", 0.06, ((W / 2 - 0.3) * math.cos(a), -0.2, (H / 2 - 0.1) * math.sin(a)),
                             flat("#cfc7b2", shadow=0.8) if k % 4 else flat("#4a4640")))
    pivot = box("sign_pivot", (0.01, 0.01, 0.01), (0, 0, 0), None)
    pivot.hide_render = True
    for o in sign:
        C.parent(o, pivot)
    pivot.location = (4.6, -4.0, 1.0)
    pivot.rotation_euler = (math.radians(-28), math.radians(-24), 0)
    # Broken glass and a lost bulb by the sign; weeds along the wall.
    for k in range(5):
        C.sphere(f"lostbulb{k}", 0.06, (3.6 + k * 0.5, -4.4 + (k % 2) * 0.3, 0.06), flat("#cfc7b2"))
    for x in (-7.2, -4.0, 2.9, 7.4):
        grass_tuft(x, -0.15, n=8, height=0.5, seed=int(x * 10) + 90, color="#7a7a46")
    moss(-6.5, -0.1, 4.8, 0.35, seed=20)
    moss(1.8, -1.3, 6.6, 0.3, seed=21)
    for k, x in enumerate((-6.8, -4.6, -2.8, 4.2)):
        rust_streak(x, -0.12, 4.7, 1.2 + (k % 2) * 0.9, width=0.1, color="#6a6250")
    # Planters by the doors: dead shrubs.
    for sx in (-1, 1):
        box(f"planter{sx}", (1.2, 0.8, 0.6), (sx * 3.4, -1.9, 0.3), paint(TERRAZZO, grime="#857d6e", seed=22))
        for k in range(5):
            cyl(f"twig{sx}{k}", 0.015, 0.7, (sx * 3.4 - 0.4 + k * 0.2, -1.9, 0.9), paint("#5a4a3a", seed=23),
                rot=(0, (k - 2) * 0.25, 0), verts=5)


@asset("shopping_cart", 480, yaw=14, pitch=8, frames=2, margin_px=0, post=None)
def _():
    """An abandoned trolley, one caster gone so it lists: rusted wire basket, a faded
    red handle, a soggy paper bag inside and a plastic bag snagged on the handle.
    Wires are drawn without a cut edge (see the depot fence)."""
    steel = paint("#8a8e8a", grime="#6a6e6a", rust=0.45, seed=1)
    wire = [flat("#9a9d96", shadow=0.7), flat("#8a5a3a", shadow=0.7)]
    rnd = random.Random(2)
    frame, wires = [], []
    L0, L1, D0, D1, zt, zb = 0.95, 0.7, 0.56, 0.46, 1.0, 0.45   # top/bottom basket length and depth

    def rim(z, L, D, tag):
        out = []
        for sy in (-1, 1):
            out.append(cyl(f"rim{tag}{sy}", 0.014, L, (0, sy * D / 2, z), steel, rot=(0, math.radians(90), 0), verts=6))
        for sx in (-1, 1):
            out.append(cyl(f"rimx{tag}{sx}", 0.014, D, (sx * L / 2, 0, z), steel, rot=(math.radians(90), 0, 0), verts=6))
        return out
    frame += rim(zt, L0, D0, "t") + rim(zb, L1, D1, "b")
    for sx in (-1, 1):
        for sy in (-1, 1):
            a = (sx * L0 / 2, sy * D0 / 2, zt)
            b = (sx * L1 / 2, sy * D1 / 2, zb)
            mid = tuple((p + q) / 2 for p, q in zip(a, b))
            d = Vector(a) - Vector(b)
            o = cyl(f"corner{sx}{sy}", 0.016, d.length, mid, steel, verts=6)
            o.rotation_euler = Vector((0, 0, 1)).rotation_difference(d).to_euler()
            frame.append(o)
    # Wire mesh on the long sides and the front: vertical wires plus a few horizontals.
    for sy in (-1, 1):
        for k in range(17):
            t = k / 16
            xa = -L0 / 2 + L0 * t
            xb = -L1 / 2 + L1 * t
            d = Vector((xa - xb, sy * (D0 - D1) / 2, zt - zb))
            mid = ((xa + xb) / 2, sy * (D0 + D1) / 4, (zt + zb) / 2)
            o = cyl(f"wv{sy}{k}", 0.006, d.length, mid, rnd.choice(wire), verts=4)
            o.rotation_euler = Vector((0, 0, 1)).rotation_difference(d).to_euler()
            wires.append(o)
        for k in range(1, 5):
            t = k / 5
            z = zb + (zt - zb) * t
            L = L1 + (L0 - L1) * t
            D = D1 + (D0 - D1) * t
            wires.append(cyl(f"wh{sy}{k}", 0.006, L, (0, sy * D / 2, z), rnd.choice(wire), rot=(0, math.radians(90), 0), verts=4))
    for k in range(9):
        t = k / 8
        y = -D0 / 2 + D0 * t
        wires.append(cyl(f"wf{k}", 0.006, zt - zb + 0.02, (L0 / 2 - 0.12, y, (zt + zb) / 2), rnd.choice(wire),
                         rot=(0, 0.25, 0), verts=4))
    # Chassis, casters and handle.
    for sy in (-1, 1):
        frame.append(cyl(f"base{sy}", 0.018, 0.95, (0.0, sy * 0.22, 0.14), steel, rot=(0, math.radians(90), 0), verts=6))
        frame.append(cyl(f"strut{sy}", 0.016, 0.42, (-0.42, sy * 0.24, 0.32), steel, rot=(0, -0.35, 0), verts=6))
    frame.append(box("tray", (0.7, 0.42, 0.02), (0.05, 0, 0.18), steel))
    for sx, sy in ((-1, -1), (-1, 1), (1, 1)):
        frame.append(cyl(f"caster{sx}{sy}", 0.06, 0.04, (sx * 0.42, sy * 0.22, 0.06), flat("#2a2826"),
                         rot=(math.radians(90), 0, 0), verts=12))
    frame.append(cyl("caster_stub", 0.015, 0.08, (0.42, -0.22, 0.1), steel, verts=6))
    for sy in (-1, 1):
        frame.append(cyl(f"handle_arm{sy}", 0.016, 0.3, (-L0 / 2 - 0.1, sy * D0 / 2, zt + 0.04), steel, rot=(0, -1.2, 0), verts=6))
    frame.append(cyl("handle", 0.028, D0 + 0.06, (-L0 / 2 - 0.24, 0, zt + 0.1), paint("#a84a3a", grime="#7f3a2e", seed=3),
                     rot=(math.radians(90), 0, 0), verts=10))
    frame.append(box("seat_flap", (0.04, D0 * 0.8, 0.32), (-L0 / 2 + 0.05, 0, zt - 0.17), paint("#a84a3a", seed=4)))
    # Inside: a soggy paper bag; snagged on the handle: a plastic bag.
    frame.append(box("bag", (0.3, 0.2, 0.36), (0.12, 0.02, zb + 0.2), paint("#a8875a", grime="#86683f", scale=6, seed=5),
                     rot=(0, 0.08, 0.3)))
    frame.append(box("bag_top", (0.31, 0.21, 0.05), (0.12, 0.02, zb + 0.4), paint("#b8976a", seed=6), rot=(0.25, 0.08, 0.3)))
    pb = slab("plastic", [(0, 0), (0.12, 0.0), (0.2, -0.3), (0.08, -0.42), (-0.06, -0.3)], 0.02, -0.33,
              flat("#d6d2c4", shadow=0.85))
    pb.location = (-L0 / 2 - 0.25, 0, zt + 0.08)
    frame.append(pb)
    # The whole trolley lists toward its missing caster.
    pivot = box("pivot", (0.01, 0.01, 0.01), (0, 0, 0), None)
    pivot.hide_render = True
    for o in frame + wires:
        C.parent(o, pivot)
    pivot.rotation_euler = (math.radians(-4), math.radians(5), 0)

    def pose(i):
        for o in frame:
            o.hide_render = i == 1
        for o in wires:
            o.hide_render = i == 0

    def post(arr, fw, frames, px_per_m):
        solid, mesh = arr[:, :fw], arr[:, fw:2 * fw]
        m = int(min(12, max(3, round(K.EDGE_M * px_per_m))))
        edged = C.paper_edge(solid, m)
        pad = (edged.shape[0] - solid.shape[0]) // 2
        mesh = np.pad(mesh, ((pad, pad), (pad, pad), (0, 0)))
        # The wire goes in front of the bag but behind the rims: mix by coverage.
        a = edged[..., 3:4]
        out = edged.copy()
        out[..., :3] = edged[..., :3] * a + mesh[..., :3] * (1 - a)
        out[..., 3] = np.maximum(edged[..., 3], mesh[..., 3])
        return out, out.shape[1], 1

    return {"pose": pose, "post": post}


@asset("lamp_post_lot", 900, yaw=8, pitch=4, post=tidemark(0.5))
def _():
    """A car-park lamp: a tall tapered pole with twin shoebox heads, a torn banner, a
    zone disc with a star (the lot was zoned by pictures), and a crow."""
    steel = paint("#6b6f6a", grime="#555954", rust=0.45, streaks=0.4, seed=1)
    conc = paint(CONCRETE_PALE, grime="#878172", streaks=0.3, seed=2)
    box("pedestal", (0.6, 0.6, 0.75), (0, 0, 0.375), conc, bevel=0.03)
    box("bumper_band", (0.62, 0.62, 0.15), (0, 0, 0.55), paint("#c9a23a", grime="#9a7a2e", rust=0.3, seed=3))
    bpy.ops.mesh.primitive_cone_add(radius1=0.12, radius2=0.07, depth=7.2, vertices=16, location=(0, 0, 0.75 + 3.6))
    bpy.context.active_object.data.materials.append(steel)
    box("crossarm", (2.4, 0.1, 0.1), (0, 0, 7.85), steel)
    for sx in (-1, 1):
        box(f"brace{sx}", (0.06, 0.06, 0.9), (sx * 0.5, 0, 7.5), steel, rot=(0, sx * 0.9, 0))
        box(f"head{sx}", (0.8, 0.45, 0.3), (sx * 1.1, 0, 7.75), paint("#5a5e5a", rust=0.35, seed=4 + sx), bevel=0.03)
        box(f"lens{sx}", (0.66, 0.36, 0.04), (sx * 1.1, 0, 7.58), flat("#8a8678", shadow=0.85))
    C.sphere("cap", 0.09, (0, 0, 7.98), steel)
    # Banner on two arms, torn at the bottom corner.
    for z in (4.0, 5.6):
        box(f"barm{z}", (0.7, 0.05, 0.05), (0.38, 0, z), steel)
    banner = [(0.12, 5.6), (0.72, 5.6), (0.72, 4.35), (0.55, 4.15), (0.45, 4.3), (0.12, 4.0)]
    slab("banner", banner, 0.02, -0.03, paint(TEAL, grime="#3e6a68", streaks=0.3, seed=6))
    slab("banner_star", star_pts(0.42, 5.05, 0.2), 0.02, -0.06, flat("#e0d4b6", shadow=0.85))
    for k in range(3):
        box(f"bstripe{k}", (0.6, 0.02, 0.04), (0.42, -0.06, 4.6 - k * 0.09), flat(CORAL, shadow=0.8))
    # Zone disc: a big star on mustard, so you could find your car again.
    cyl("zone", 0.32, 0.04, (0, -0.16, 2.9), paint(MUSTARD, grime="#a5843f", rust=0.2, seed=7), rot=(math.radians(90), 0, 0))
    slab("zone_star", star_pts(0, 2.9, 0.22), 0.02, -0.2, flat("#2e3a3a", shadow=0.85))
    box("zone_clamp", (0.3, 0.06, 0.06), (0, -0.1, 3.25), steel)
    # A crow on the arm, keeping an eye out.
    crow = flat("#22201e", shadow=0.85)
    C.sphere("crow_body", 0.1, (-0.85, 0, 8.02), crow, scale=(1.4, 0.8, 0.9))
    C.sphere("crow_head", 0.06, (-0.73, 0, 8.11), crow)
    slab("crow_beak", [(0, 0), (0.07, -0.015), (0, -0.03)], 0.02, -0.01, flat("#4a4640")).location = (-0.68, 0, 8.12)
    slab("crow_tail", [(0, 0), (-0.16, 0.05), (-0.16, -0.03)], 0.02, -0.01, crow).location = (-0.98, 0, 8.0)
    rust_streak(0.06, -0.1, 3.8, 2.4, width=0.05, color="#6a3a24")
    grass_tuft(0.32, -0.3, n=7, height=0.4, seed=8, color="#7a7a46")


# --- the tunnels -------------------------------------------------------------------------

def stencil_digit(ch, x, z, h, y, mat):
    """Stencil numerals from bars with the stencil gaps left in: '1' and '2' only."""
    w = h * 0.55
    t = h * 0.15
    if ch == "1":
        box("s1_stem", (t, 0.03, h * 0.85), (x, y, z - h * 0.075), mat)
        box("s1_flag", (w * 0.4, 0.03, t), (x - w * 0.22, y, z + h * 0.32), mat, rot=(0, -0.6, 0))
        box("s1_foot", (w * 0.7, 0.03, t), (x, y, z - h / 2 + t / 2), mat)
    elif ch == "2":
        box("s2_top", (w * 0.75, 0.03, t), (x - w * 0.05, y, z + h / 2 - t / 2), mat)
        box("s2_right", (t, 0.03, h * 0.32), (x + w / 2 - t / 2, y, z + h * 0.22), mat)
        box("s2_diag", (t, 0.03, h * 0.62), (x, y, z - h * 0.13), mat, rot=(0, math.radians(42), 0))
        box("s2_foot", (w, 0.03, t), (x, y, z - h / 2 + t / 2), mat)


@asset("vault_door", 1000, yaw=0, pitch=3, frames=2, fps=1.5, anims={"idle": [0, 1]})
def _():
    """The way down to the Vaults, sealed from below: a round blast door in a hazard-
    striped collar, twelve locking dogs, welded shut round the rim, a stencilled 12
    (the parcel's return address) and an amber lamp that still turns over (2 frames).
    About 4.3 m tall, to fit the `mall_tunnels` ceiling."""
    conc = paint("#7d7a72", grime="#5f5c55", streaks=0.4, scale=1.0, seed=1, rust_color="#4a4640")
    steel = paint("#55605c", grime="#424b48", rust=0.35, streaks=0.3, scale=1.5, seed=2)
    steel_d = paint("#47504d", grime="#38403d", rust=0.4, scale=2, seed=3)
    yellow = flat("#c9a23a", shadow=0.7)
    black = flat("#1d1c18", shadow=0.8)
    CZ, R = 3.0, 2.4
    # The tunnel wall, poured in lifts: formwork seams, tie holes, damp.
    box("wall", (8.0, 0.6, 6.6), (0, 0.3, 3.3), conc)
    for z in (1.2, 2.4, 3.6, 4.8, 6.0):
        box(f"lift{z}", (8.0, 0.02, 0.03), (0, -0.01, z), flat("#5f5c55", shadow=0.8))
        for k in range(8):
            cyl(f"tie{z}{k}", 0.03, 0.02, (-3.5 + k * 1.0, -0.02, z - 0.6), flat("#4a4640"), rot=(math.radians(90), 0, 0), verts=8)
    # Collar: a thick ring with a band of hazard stripes.
    cyl("collar", R + 0.6, 0.5, (0, -0.25, CZ), steel_d, rot=(math.radians(90), 0, 0), verts=64)
    n = 28
    for k in range(n):
        a0, a1 = k * math.tau / n, (k + 1) * math.tau / n
        pts = [((R + 0.22) * math.cos(a0), (R + 0.22) * math.sin(a0)), ((R + 0.52) * math.cos(a0), (R + 0.52) * math.sin(a0)),
               ((R + 0.52) * math.cos(a1), (R + 0.52) * math.sin(a1)), ((R + 0.22) * math.cos(a1), (R + 0.22) * math.sin(a1))]
        pts = [(x, z + CZ) for x, z in pts]
        slab(f"hz{k}", pts, 0.02, -0.52, yellow if k % 2 else black)
    # The door itself: a heavy disc, proud of the collar, with rings and ribs.
    cyl("door", R, 0.45, (0, -0.6, CZ), steel, rot=(math.radians(90), 0, 0), verts=64)
    C.torus("weld", R + 0.02, 0.045, (0, -0.72, CZ), flat("#b9b6aa", shadow=0.75), rot=(math.radians(90), 0, 0))
    for r in (2.0, 1.35):
        C.torus(f"ring{r}", r, 0.06, (0, -0.83, CZ), steel_d, rot=(math.radians(90), 0, 0))
    for k in range(8):
        a = k * math.tau / 8 + math.pi / 8
        box(f"rib{k}", (0.16, 0.1, 1.4), ((0.7 + 0.7) * math.cos(a), -0.86, CZ + 1.4 * math.sin(a)), steel_d,
            rot=(0, -(a - math.pi / 2), 0))
    # Twelve locking dogs bridging door and collar.
    for k in range(12):
        a = k * math.tau / 12
        box(f"dog{k}", (0.32, 0.3, 0.55), ((R - 0.05) * math.cos(a), -0.85, CZ + (R - 0.05) * math.sin(a)), steel_d,
            rot=(0, -(a - math.pi / 2), 0), bevel=0.03)
        C.sphere(f"dogbolt{k}", 0.06, ((R + 0.05) * math.cos(a), -1.01, CZ + (R + 0.05) * math.sin(a)), flat("#8c9290"))
    # Hub and handwheel.
    cyl("hub", 0.5, 0.3, (0, -0.95, CZ), steel_d, rot=(math.radians(90), 0, 0), verts=32)
    C.torus("wheel", 0.9, 0.08, (0, -1.15, CZ), paint("#7a3f22", rust=0.4, seed=4), rot=(math.radians(90), 0, 0))
    for k in range(3):
        a = k * math.tau / 3 + 0.3
        box(f"spoke{k}", (0.1, 0.1, 0.9), (0.45 * math.cos(a), -1.12, CZ + 0.45 * math.sin(a)), steel_d,
            rot=(0, -(a - math.pi / 2), 0))
        C.sphere(f"knob{k}", 0.1, (0.9 * math.cos(a + math.pi / 3), -1.2, CZ + 0.9 * math.sin(a + math.pi / 3)),
                 paint("#7a3f22", seed=5))
    cyl("hub_cap", 0.22, 0.2, (0, -1.1, CZ), flat("#8c9290", shadow=0.75), rot=(math.radians(90), 0, 0), verts=24)
    # The stencilled 12, paint flaking.
    paintm = paint("#ddd6c2", grime="#a8a290", scale=6, seed=6)
    stencil_digit("1", -0.42, CZ + 1.65, 0.62, -0.84, paintm)
    stencil_digit("2", 0.3, CZ + 1.65, 0.62, -0.84, paintm)
    # Hinge: two great knuckles on the right.
    for z in (CZ - 1.3, CZ + 1.3):
        cyl(f"knuckle{z}", 0.24, 0.7, (R + 0.75, -0.75, z), steel_d, verts=24)
        box(f"hinge_arm{z}", (1.0, 0.25, 0.4), (R + 0.3, -0.8, z), steel_d, bevel=0.02)
    cyl("pin", 0.08, 3.4, (R + 0.75, -0.75, CZ), flat("#8c9290"), verts=12)
    # Pipes into the collar, the sill, the amber lamp in its cage.
    pipe = paint("#5c6f6a", rust=0.45, seed=7)
    for z, r in ((5.95, 0.1), (6.2, 0.07)):
        cyl(f"pipe{z}", r, 8.0, (0, -0.15, z), pipe, rot=(0, math.radians(90), 0))
    cyl("conduit", 0.05, 2.0, (-3.2, -0.12, 4.9), pipe)
    box("conduit_box", (0.4, 0.15, 0.5), (-3.2, -0.15, 3.7), steel, bevel=0.02)
    box("sill", (6.0, 1.2, 0.15), (0, -0.6, 0.075), steel_d)
    hazard_band(-3.0, 3.0, 0.02, 0.15, -1.22, stripe=0.25)
    cyl("lamp_base", 0.18, 0.15, (0, -0.3, 6.0), steel_d, rot=(math.radians(90), 0, 0))
    lamp_on = C.sphere("lamp_on", 0.2, (0, -0.48, 6.0), glow("#ffb347", 4.0), scale=(1, 1, 1.15))
    lamp_halo = C.sphere("lamp_halo", 0.5, (0, -0.4, 6.0), glow("#ff9a3a", 0.6), scale=(1.2, 0.5, 0.9))
    lamp_off = C.sphere("lamp_off", 0.2, (0, -0.48, 6.0), flat("#8a5a2a"), scale=(1, 1, 1.15))
    lamp_off.hide_render = True
    for k in range(4):
        a = k * math.pi / 4
        C.torus(f"cage{k}", 0.22, 0.012, (0, -0.48, 6.0), flat("#2a2826"), rot=(0, a, math.radians(90)))
    # Damp and rust running down from the pipes; sandbags heaped at the left.
    for x, L in [(-2.6, 2.2), (-1.2, 1.2), (1.6, 1.8), (3.4, 2.6)]:
        rust_streak(x, -0.02, 5.85, L, width=0.12, color="#5a4a3a")
    rnd = random.Random(8)
    sand = [paint(c, grime="#7a6e58", scale=5, seed=i) for i, c in enumerate(("#a8987a", "#9a8c70", "#8f8468"))]
    for i, (x, z) in enumerate(((-3.4, 0.2), (-2.8, 0.2), (-3.1, 0.52), (-3.7, 0.52))):
        C.sphere(f"sandbag{i}", 0.3, (x, -0.9, z), rnd.choice(sand), scale=(1.15, 0.8, 0.55))

    # Built at blast-door scale, then shrunk to stand under the tunnels' 4.4 m ceiling.
    scale_all(0.64)

    def pose(i):
        lamp_on.hide_render = lamp_halo.hide_render = i == 1
        lamp_off.hide_render = i == 0
    return {"pose": pose}


@asset("dig_mound", 500, yaw=10, pitch=14)
def _():
    """Silt and rubble heaped where something is buried: dark soil, chunks of terrazzo
    and mosaic, a root, and a brass corner catching the light."""
    rnd = random.Random(1)
    soil = [paint(c, grime="#3a2e22", scale=5, seed=i) for i, c in enumerate(("#5a4a38", "#665440", "#4e4032"))]
    for i, (x, y, z, r) in enumerate(((0, 0, 0.0, 0.6), (-0.45, 0.1, 0.0, 0.45), (0.5, 0.05, 0.0, 0.42),
                                       (0.1, -0.2, 0.15, 0.4), (-0.2, 0.2, 0.25, 0.38), (0.75, -0.15, 0.0, 0.28))):
        C.sphere(f"heap{i}", r, (x, y, z), rnd.choice(soil), scale=(1.3, 0.9, 0.7))
    cut_below(bpy.context.scene.objects["heap0"])
    for i in range(1, 6):
        cut_below(bpy.context.scene.objects[f"heap{i}"])
    stone = paint(TERRAZZO, grime="#857d6e", seed=10)
    for i in range(7):
        s = rnd.uniform(0.1, 0.22)
        box(f"chunk{i}", (s * 1.5, s, s * 0.5), (rnd.uniform(-0.8, 0.9), rnd.uniform(-0.45, -0.1), rnd.uniform(0.05, 0.45)),
            stone if i % 3 else paint(rnd.choice((TEAL, CORAL, MUSTARD)), seed=11 + i),
            rot=(rnd.uniform(-0.5, 0.5), rnd.uniform(-0.5, 0.5), rnd.uniform(0, 3)))
    tube("root", [(-0.7, 0.2), (-0.5, 0.35), (-0.3, 0.32), (-0.15, 0.45)], 0.025, paint("#6a5034", seed=12), y=-0.35)
    # The tell: a brass corner and a glint.
    box("cache", (0.28, 0.2, 0.2), (0.28, -0.42, 0.42), paint(BRASS, rust=0.35, seed=13), rot=(0.3, -0.4, 0.5), bevel=0.02)
    slab("glint", star_pts(0, 0, 0.11, inner=0.25, points=4), 0.02, -0.6, glow("#fff0c8", 1.4)).location = (0.42, 0, 0.6)
    for i in range(8):
        C.sphere(f"pebble{i}", rnd.uniform(0.03, 0.06), (rnd.uniform(-1.0, 1.1), rnd.uniform(-0.6, -0.3), 0.02),
                 rnd.choice(soil), scale=(1.3, 1, 0.6))


@asset("tunnel_back_wall", 900, yaw=0, pitch=0, crop_x_m=8.0, post=tidemark(0.45, k=0.82))
def _():
    """The service tunnels' back wall, 4.4 m to match the `mall_tunnels` ceiling:
    poured concrete between ribbed steel frames every 4 m, a cable tray and two pipes,
    caged lamps, stencilled bay numbers and an exit pictogram. Tiles every 8 m."""
    width = 10.0
    conc = paint("#6f6c64", grime="#55524b", streaks=0.4, scale=1.0, seed=1, rust_color="#47443e")
    steel = paint("#4a524f", grime="#3a403e", rust=0.4, scale=2, seed=2)
    pipe_a = paint("#4f5a55", rust=0.45, seed=3)
    pipe_b = paint("#6a4a36", rust=0.5, seed=4)
    box("wall", (width, 0.4, 4.4), (0, 0.2, 2.2), conc)
    for z in (1.1, 2.2, 3.3):
        box(f"lift{z}", (width, 0.02, 0.03), (0, -0.01, z), flat("#4f4c46", shadow=0.8))
    box("kerb", (width, 0.3, 0.25), (0, -0.1, 0.125), paint("#5a5750", seed=5))
    hazard_band(-width / 2, width / 2, 0.25, 0.4, -0.02, stripe=0.3)
    for fx in (-4.0, 0.0, 4.0):
        box(f"rib{fx}", (0.4, 0.3, 4.4), (fx, -0.15, 2.2), steel)
        box(f"flange{fx}", (0.55, 0.08, 4.4), (fx, -0.32, 2.2), steel)
        for z in (0.5, 1.5, 2.5, 3.5):
            for sx in (-1, 1):
                C.sphere(f"rivet{fx}{z}{sx}", 0.03, (fx + sx * 0.2, -0.37, z), flat("#8c9290"))
    # Cable tray and pipes running the length of the tunnel.
    box("tray", (width, 0.35, 0.06), (0, -0.4, 3.7), steel)
    for k in range(5):
        cyl(f"cable{k}", 0.03, width, (0, -0.3 - k * 0.05, 3.76), flat(("#2a2826", "#3a3a32", "#5a3a2a")[k % 3]),
            rot=(0, math.radians(90), 0), verts=6)
    cyl("pipe_a", 0.12, width, (0, -0.45, 3.2), pipe_a, rot=(0, math.radians(90), 0))
    cyl("pipe_b", 0.08, width, (0, -0.4, 2.9), pipe_b, rot=(0, math.radians(90), 0))
    for k in range(-2, 3):
        box(f"pclamp{k}", (0.1, 0.3, 0.5), (k * 2.0 + 1.0, -0.4, 3.05), steel)
    # Per 4 m bay: a caged lamp (dead), a stencilled bay number, a junction box; once per
    # tile, an exit pictogram (an arrow and a running figure, no words).
    for k, bx in enumerate((-2.0, 2.0)):
        cyl(f"lamp_base{k}", 0.12, 0.1, (bx, -0.05, 2.5), steel, rot=(math.radians(90), 0, 0))
        C.sphere(f"lamp{k}", 0.13, (bx, -0.18, 2.5), flat("#8a7a5a"), scale=(1, 1, 1.15))
        for j in range(3):
            C.torus(f"cage{k}{j}", 0.15, 0.01, (bx, -0.18, 2.5), flat("#2a2826"), rot=(0, j * math.pi / 3, math.radians(90)))
        box(f"jbox{k}", (0.45, 0.15, 0.55), (bx + 1.0, -0.08, 1.6), steel, bevel=0.02)
    paintm = paint("#cfc8b2", grime="#a8a290", scale=6, seed=6)
    for fx in (-4.0, 0.0, 4.0):
        box(f"plate{fx}", (0.4, 0.02, 0.5), (fx, -0.37, 1.7), flat("#c9a23a", shadow=0.75))
        box(f"plate_bar{fx}", (0.06, 0.02, 0.36), (fx, -0.385, 1.7), flat(DARK, shadow=0.8))
    box("exit", (0.9, 0.05, 0.45), (-2.0, -0.04, 1.6), flat("#3f7a4a", shadow=0.8))
    slab("exit_arrow", [(0, 0.12), (0.15, 0), (0, -0.12), (0, -0.05), (-0.18, -0.05), (-0.18, 0.05), (0, 0.05)], 0.02, -0.08,
         flat("#d8e0cc", shadow=0.85)).location = (-1.75, 0, 1.6)
    C.sphere("exit_head", 0.045, (-2.25, -0.08, 1.75), flat("#d8e0cc"), scale=(1, 0.4, 1))
    slab("exit_body", [(-0.03, 0.08), (0.05, 0.08), (0.12, -0.04), (0.04, -0.02), (0.02, -0.15), (-0.06, -0.15),
                       (-0.02, -0.02), (-0.12, 0.0)], 0.02, -0.08, flat("#d8e0cc", shadow=0.85)).location = (-2.25, 0, 1.6)
    for xs, L in [(-3.3, 2.0), (-1.2, 1.4), (1.4, 2.6), (3.1, 1.6)]:
        for k in (-1, 0, 1):
            rust_streak(xs + k * 8.0, -0.02, 3.1, L, width=0.12, color="#4e4436")
