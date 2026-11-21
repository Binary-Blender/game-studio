"""Chapter 4, No-Man's Orchard: the apple trees that grew up in the minefield and
everything Bushel keeps among them. `apple_tree_a`, `apple_tree_b`, `apple_crate`,
`bushel_cart`, `mine`, `mine_marker`, `picnic_blanket` (flat), and the far layer
`orchard_far`.

    $B -b --factory-startup -P "$S\\orchard_family.py" -- [preview] [name ...]

The orchard is the warmest place in the game: gold-tipped leaves, red apples, straw.
"""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403
import envkit as K
from frontkit import *  # noqa: F401,F403
from mallkit import arc
from mathutils import Vector


# --- trees -------------------------------------------------------------------------------

def wobble_path(p0, direction, length, n, rnd, bend=0.18, up_pull=0.0):
    """Points along a limb that wanders a little, as old fruit wood does."""
    pts = [Vector(p0)]
    d = Vector(direction).normalized()
    step = length / n
    for i in range(n):
        d = (d + Vector((rnd.uniform(-bend, bend), rnd.uniform(-bend, bend) * 0.4, rnd.uniform(-bend, bend) + up_pull))).normalized()
        pts.append(pts[-1] + d * step)
    return pts


def limb(bs, bark, p0, direction, length, r0, r1, rnd, depth, tips, n=4, up_pull=0.0):
    pts = wobble_path(p0, direction, length, n, rnd, up_pull=up_pull)
    tube3d(bs(bark), pts, r0, r1, segs=8)
    if depth == 0:
        tips.append((pts[-1], (pts[-1] - pts[-2]).normalized()))
        return
    tips.append((pts[-1], (pts[-1] - pts[-2]).normalized()))
    kids = rnd.randint(2, 3)
    for k in range(kids):
        base_d = (pts[-1] - pts[-2]).normalized()
        side = Vector((rnd.uniform(-0.9, 0.9), rnd.uniform(-0.5, 0.5), rnd.uniform(-0.15, 0.55)))
        limb(bs, bark, pts[-1] if k == 0 else pts[-2].lerp(pts[-1], rnd.uniform(0.4, 0.9)),
             base_d + side, length * rnd.uniform(0.5, 0.72), r1, r1 * 0.55, rnd, depth - 1, tips, n=3, up_pull=up_pull)


def apple_tree(seed, lean=0.0, crown=(0.0, 2.9), crown_r=2.1, n_clusters=26, n_apples=62, scaffolds=4,
               trunk_h=1.25, trunk_r=0.23, lop=None):
    """An old open-centre apple tree: a short gnarled trunk, scaffold limbs that bend
    out and up, foliage clumps along them, and apples hanging on the near side.
    lop: (x_min, x_max) of a side left thin (a shelled limb)."""
    rnd = random.Random(seed)
    bark = paint(BARK, grime=BARK_DARK, scale=5, seed=seed, streaks=0.35, rust_color="#3a2f26")
    stem = flat("#4a3a2a", shadow=0.7)
    bs = Batches(f"tree{seed}")
    # Trunk: a twisting column with a flared, rooty foot.
    trunk = wobble_path((0, 0, -0.05), (lean, 0, 1), trunk_h, 5, rnd, bend=0.12)
    tube3d(bs(bark), trunk, trunk_r, trunk_r * 0.75)
    for k in range(5):
        a = k * math.tau / 5 + rnd.uniform(-0.3, 0.3)
        bs(bark).rod((0, 0, 0.28), (math.cos(a) * 0.5, math.sin(a) * 0.3, -0.02), trunk_r * 0.6, 0.03, segs=6)
    # Burls and a knothole on the trunk.
    for k in range(3):
        p = trunk[rnd.randint(1, 4)]
        bs(bark).ico((p.x + rnd.uniform(-0.12, 0.12), p.y - trunk_r * 0.8, p.z), trunk_r * 0.45, scale=(1, 0.6, 1.2))
    p = trunk[2]
    bs(flat("#241c16", shadow=0.9)).ico((p.x + 0.04, p.y - trunk_r * 1.05, p.z + 0.05), 0.06, scale=(0.8, 0.3, 1.3))
    tips = []
    top = trunk[-1]
    for k in range(scaffolds):
        a = (k + 0.5) / scaffolds * math.pi + rnd.uniform(-0.2, 0.2)
        d = Vector((math.cos(a) * 1.2, rnd.uniform(-0.6, 0.6), 0.9 + rnd.uniform(-0.1, 0.25)))
        limb(bs, bark, top, d, 1.45 + rnd.uniform(-0.2, 0.2), trunk_r * 0.62, trunk_r * 0.32, rnd, 2, tips, up_pull=0.04)
    leaves = leaf_mats()
    apples = apple_mats()
    # Foliage: clumps over the tips, and a few filling the crown's middle.
    cx, cz = crown
    centres = []
    for p, d in tips:
        if lop and lop[0] < p.x < lop[1] and rnd.random() < 0.7:
            continue
        centres.append((p.x + d.x * 0.15, p.y, p.z + 0.1))
    for k in range(max(0, n_clusters - len(centres))):
        a = rnd.uniform(0, math.tau)
        rr = crown_r * math.sqrt(rnd.uniform(0.1, 1.0))
        x = cx + math.cos(a) * rr
        if lop and lop[0] < x < lop[1]:
            continue
        centres.append((x, rnd.uniform(-0.6, 0.6), cz + math.sin(a) * rr * 0.55))
    for (x, y, z) in centres:
        leaf_cluster(bs, x, y, z, rnd.uniform(0.42, 0.6), rnd, leaves, fringe=16)
    # Apples: on the near face of the crown, more of them low where they hang heavy.
    placed = 0
    tries = 0
    while placed < n_apples and tries < n_apples * 20:
        tries += 1
        x, y, z = rnd.choice(centres)
        a = rnd.uniform(math.pi * 0.95, math.pi * 2.05)       # the lower half and the sides
        r = rnd.uniform(0.38, 0.55)
        ax, az = x + math.cos(a) * r, z + math.sin(a) * r * 0.75
        apple(bs, (ax, y - rnd.uniform(0.35, 0.55), az), rnd.uniform(0.078, 0.095), rnd, apples, stem,
              leaves[2] if rnd.random() < 0.5 else None)
        placed += 1
    return bs, rnd, bark, apples, stem, leaves


def windfalls(bs, rnd, apples, stem, xs=(-1.4, 1.6), n=7):
    """Apples fallen in the grass under the tree, and a few bites taken out by crows."""
    for k in range(n):
        x = rnd.uniform(*xs)
        y = rnd.uniform(-0.9, -0.3)
        apple(bs, (x, y, 0.06), rnd.uniform(0.06, 0.075), rnd, apples, stem)


def orchard_grass(xs, rnd, y=-0.4, n=9):
    tufts = []
    for k in range(n):
        tufts.append(rnd.uniform(*xs))
        grass_tuft(tufts[-1], y + rnd.uniform(-0.3, 0.2), n=8, height=0.38, seed=rnd.randint(0, 999),
                   color=rnd.choice(("#8f8a46", "#a2914e", "#7a7c3e")))
    # Little cream and yellow wildflowers in the grass (heads only: a stem's cut edge
    # would be fatter than the stem).
    heads = [flat("#e2d6a8", shadow=0.8), flat("#d8b44a", shadow=0.8)]
    for k in range(n + 3):
        x = rnd.choice(tufts) + rnd.uniform(-0.1, 0.1)
        C.sphere("fl_head", rnd.uniform(0.03, 0.04), (x, y - 0.3, rnd.uniform(0.12, 0.26)), rnd.choice(heads),
                 scale=(1, 0.6, 0.7))


@asset("apple_tree_a", 1000, yaw=0, pitch=4)
def _():
    """A broad, round old apple tree, heavy with fruit: gold-tipped leaves on the sun side."""
    bs, rnd, bark, apples, stem, leaves = apple_tree(41)
    windfalls(bs, rnd, apples, stem)
    bs.build()
    orchard_grass((-1.3, 1.4), rnd)


@asset("apple_tree_b", 1000, yaw=0, pitch=4)
def _():
    """An older tree, leaning, its trunk split by a shell long ago: one limb lopped to a
    stump, another propped on a forked crutch pole, a rusted helmet on a broken stub."""
    bs, rnd, bark, apples, stem, leaves = apple_tree(77, lean=0.28, crown=(0.5, 2.8), crown_r=1.9, n_clusters=22,
                                                     n_apples=52, scaffolds=4, trunk_h=1.4, trunk_r=0.26,
                                                     lop=(-2.5, -0.6))
    # Crutch pole under the right-hand limb.
    pole = paint("#7a6a52", grime="#5a4c3a", scale=6, seed=5)
    cyl("crutch", 0.045, 2.0, (1.75, -0.1, 1.0), pole, rot=(0, math.radians(-8), 0), verts=8)
    cyl("crutch_fork_a", 0.03, 0.4, (1.95, -0.1, 2.08), pole, rot=(0, math.radians(30), 0), verts=6)
    cyl("crutch_fork_b", 0.03, 0.4, (1.72, -0.1, 2.1), pole, rot=(0, math.radians(-25), 0), verts=6)
    C.torus("crutch_tie", 0.06, 0.012, (1.84, -0.1, 1.92), flat("#a89a6a"), rot=(math.radians(90), 0, 0))
    # An old helmet at the foot of the tree, upturned and used as an apple bowl.
    helm = paint(OLIVE, grime=OLIVE_DARK, rust=0.5, seed=6, rust_color="#7a3f22")
    h = C.sphere("helmet", 0.2, (-0.75, -0.75, 0.21), helm, scale=(1.15, 1.0, 0.95))
    cut = box("helmet_cut", (1, 1, 1), (-0.75, -0.75, 0.71), None)
    cut.hide_render = True
    mod = h.modifiers.new("cut", "BOOLEAN")
    mod.operation, mod.object = "DIFFERENCE", cut
    C.torus("helmet_rim", 0.225, 0.018, (-0.75, -0.75, 0.21), paint(OLIVE_DARK, rust=0.4, seed=7, rust_color="#7a3f22"))
    bpy.data.objects["helmet_rim"].scale = (1.15, 1.0, 1.0)
    for k, (dx, dy, dz) in enumerate(((-0.08, -0.05, 0.25), (0.09, -0.02, 0.24), (0.0, -0.1, 0.27), (0.02, 0.06, 0.29))):
        apple(bs, (-0.75 + dx, -0.75 + dy, dz), 0.075, rnd, apples, stem)
    windfalls(bs, rnd, apples, stem, xs=(-0.8, 2.0), n=6)
    bs.build()
    orchard_grass((-1.0, 2.0), rnd)


# --- props -------------------------------------------------------------------------------

@asset("apple_crate", 400, yaw=16, pitch=16)
def _():
    """A slatted picking crate heaped with apples, handholds cut in the ends, an apple
    stencilled on the side."""
    wood = paint(WOOD, grime=WOOD_DARK, scale=4, seed=1)
    dark = paint(WOOD_DARK, seed=2)
    rnd = random.Random(3)
    W, D, H = 0.66, 0.44, 0.34
    box("floor", (W, D, 0.03), (0, 0, 0.03), dark)
    box("inside", (W - 0.04, D - 0.04, H - 0.04), (0, 0, H / 2), flat("#2e241a", shadow=0.9))
    for k in range(3):                           # side slats with gaps
        z = 0.06 + k * 0.11
        for sy in (-1, 1):
            box(f"slat{sy}{k}", (W, 0.018, 0.085), (0, sy * D / 2, z + 0.04), wood, bevel=0.004)
        for sx in (-1, 1):
            box(f"end{sx}{k}", (0.018, D, 0.085), (sx * W / 2, 0, z + 0.04), wood, bevel=0.004)
    for sx in (-1, 1):
        for sy in (-1, 1):
            box(f"corner{sx}{sy}", (0.045, 0.045, H), (sx * (W / 2 - 0.02), sy * (D / 2 - 0.02), H / 2), dark)
        box(f"hand{sx}", (0.03, 0.14, 0.035), (sx * W / 2, 0, H - 0.07), flat("#1e1712", shadow=0.9))
    # Stencilled apple on the near side.
    ink = flat("#3a2c20", shadow=0.85)
    slab("stencil_apple", arc(0, 0, 0.055, 0, math.tau, 18), 0.004, -D / 2 - 0.012, ink).location = (0.12, 0, 0.17)
    slab("stencil_leaf", [(0, 0), (0.035, 0.03), (0.01, 0.05)], 0.004, -D / 2 - 0.012, ink).location = (0.125, 0, 0.225)
    bs = Batches("crate_apples")
    mats = apple_mats()
    stem = flat("#4a3a2a", shadow=0.7)
    for i in range(5):
        for j in range(3):
            for layer in range(2):
                x = -W / 2 + 0.09 + i * 0.12 + rnd.uniform(-0.02, 0.02) + layer * 0.05
                y = -D / 2 + 0.09 + j * 0.12 + rnd.uniform(-0.02, 0.02) + layer * 0.04
                if layer and (i == 4 or j == 2):
                    continue
                z = H - 0.03 + layer * 0.08 - abs(x) * 0.15
                apple(bs, (x, y, z), rnd.uniform(0.055, 0.065), rnd, mats, stem)
    apple(bs, (0.42, -0.2, 0.06), 0.06, rnd, mats, stem)
    bs.build()


def spoked_wheel(name, x, y, zc, r, mat, hub_mat, spokes=12):
    C.torus(f"{name}_rim", r, 0.045, (x, y, zc), mat, rot=(math.radians(90), 0, 0))
    C.torus(f"{name}_tyre", r + 0.03, 0.025, (x, y - 0.005, zc), flat("#3a3530", shadow=0.7), rot=(math.radians(90), 0, 0))
    b = Batch(f"{name}_spokes", mat)
    for k in range(spokes):
        a = k * math.tau / spokes
        b.rod((x, y, zc), (x + math.cos(a) * r, y, zc + math.sin(a) * r), 0.018, 0.014, segs=6)
    b.build()
    cyl(f"{name}_hub", 0.08, 0.14, (x, y, zc), hub_mat, rot=(math.radians(90), 0, 0))


@asset("bushel_cart", 900, yaw=14, pitch=8)
def _():
    """Bushel's apple cart: a deep wooden bed on two tall spoked wheels, a striped canvas
    awning on poles, baskets heaped with apples, a hanging balance scale, a chalkboard with
    an apple drawn on it, and a bunch of dried flowers. Handles to the left."""
    wood = paint(WOOD, grime=WOOD_DARK, scale=3, seed=1, streaks=0.2, rust_color="#5a4430")
    dark = paint(WOOD_DARK, grime="#5a4430", scale=3, seed=2)
    iron = paint("#4f4f4a", rust=0.45, seed=3)
    rnd = random.Random(9)
    L, D, z0, z1 = 2.2, 1.1, 0.75, 1.3
    box("bed", (L, D, 0.08), (0, 0, z0), dark)
    for k in range(4):                           # plank sides
        z = z0 + 0.08 + k * 0.13
        box(f"side_n{k}", (L, 0.04, 0.12), (0, -D / 2, z + 0.06), wood, bevel=0.006)
        box(f"side_f{k}", (L, 0.04, 0.12), (0, D / 2, z + 0.06), wood, bevel=0.006)
        for sx in (-1, 1):
            box(f"side_e{sx}{k}", (0.04, D, 0.12), (sx * L / 2, 0, z + 0.06), wood, bevel=0.006)
    for x in (-L / 2 + 0.05, -0.3, 0.4, L / 2 - 0.05):
        box(f"stake{x}", (0.07, 0.06, 0.65), (x, -D / 2 - 0.03, z0 + 0.3), dark)
    # Iron straps and corner plates.
    for x in (-0.65, 0.75):
        box(f"strap{x}", (0.05, 0.02, 0.55), (x, -D / 2 - 0.035, z0 + 0.3), iron)
    # Axle and wheels (middle of the bed).
    cyl("axle", 0.04, D + 0.5, (0.15, 0, 0.6), iron, rot=(math.radians(90), 0, 0))
    spoked_wheel("wheel_n", 0.15, -D / 2 - 0.2, 0.6, 0.58, wood, iron)
    spoked_wheel("wheel_f", 0.15, D / 2 + 0.2, 0.6, 0.58, dark, iron)
    # Shafts to the left and a prop leg so it stands level.
    for sy in (-1, 1):
        cyl(f"shaft{sy}", 0.035, 1.6, (-L / 2 - 0.7, sy * 0.4, z0 + 0.05), dark, rot=(0, math.radians(84), 0))
    box("crossbar", (0.06, 0.9, 0.06), (-L / 2 - 1.45, 0, z0 + 0.13), dark)
    cyl("prop", 0.03, 0.85, (-L / 2 - 0.25, -0.4, z0 * 0.5), dark)
    # Awning: four poles and a red and cream striped canvas, sagging, with a scalloped edge.
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl(f"pole{sx}{sy}", 0.025, 1.5 - sy * 0.15, (sx * (L / 2 - 0.08), sy * (D / 2 - 0.05), z0 + 0.8 - sy * 0.07), dark, verts=8)
    stripes = [paint(CANVAS_RED, grime="#8a3a30", scale=4, seed=4, streaks=0.25, rust_color="#7a5a40"),
               paint(CANVAS_CREAM, grime="#b8aa88", scale=4, seed=5, streaks=0.25, rust_color="#9a8a68")]
    n = 9
    top = z0 + 1.55
    for k in range(n):
        x = -L / 2 - 0.12 + (L + 0.24) * (k + 0.5) / n
        sag = 0.06 * math.sin((k + 0.5) / n * math.pi)
        box(f"canvas{k}", ((L + 0.24) / n + 0.002, D + 0.4, 0.03), (x, 0, top - sag), stripes[k % 2],
            rot=(math.radians(24), 0, 0))
        slab(f"scallop{k}", arc(0, 0, (L + 0.24) / n / 2, math.pi, math.tau, 8), 0.02, -0.71,
             stripes[k % 2]).location = (x, 0, top - sag - 0.31)
    # Baskets of apples in the bed.
    straw = paint(STRAW, grime="#8a7646", scale=8, seed=6)
    weave = flat("#7d6a40", shadow=0.7)
    bs = Batches("cart_apples")
    mats = apple_mats()
    stem = flat("#4a3a2a", shadow=0.7)
    for bx in (-0.6, 0.15, 0.82):
        cyl(f"basket{bx}", 0.3, 0.32, (bx, -0.05, z1 - 0.02), straw, verts=20)
        for z in (z1 - 0.12, z1 + 0.0, z1 + 0.1):
            C.torus(f"weave{bx}{z}", 0.305, 0.012, (bx, -0.05, z), weave)
        for i in range(16):
            a = rnd.uniform(0, math.tau)
            rr = 0.24 * math.sqrt(rnd.uniform(0, 1))
            apple(bs, (bx + math.cos(a) * rr, -0.05 + math.sin(a) * rr - 0.04, z1 + 0.17 + (0.24 - rr) * 0.45),
                  rnd.uniform(0.06, 0.07), rnd, mats, stem, leaf_mats()[2] if i % 5 == 0 else None)
    for i in range(3):                           # a couple loose at the front
        apple(bs, (-0.95 + i * 0.12, -D / 2 + 0.12, z1 - 0.05), 0.065, rnd, mats, stem)
    bs.build()
    # Hanging balance scale from the front-right pole.
    cyl("scale_arm", 0.012, 0.5, (L / 2 - 0.3, -D / 2 - 0.08, 2.0), iron, rot=(0, math.radians(90), 0), verts=6)
    for sx in (-1, 1):
        x = L / 2 - 0.3 + sx * 0.22
        cyl(f"scale_chain{sx}", 0.005, 0.32, (x, -D / 2 - 0.08, 1.83), iron, verts=4)
        cyl(f"scale_pan{sx}", 0.1, 0.03, (x, -D / 2 - 0.08, 1.66), paint("#a0884a", rust=0.3, seed=7), verts=16)
    apple(bs2 := Batches("scale_apple"), (L / 2 - 0.08, -D / 2 - 0.08, 1.73), 0.06, rnd, mats, stem)
    bs2.build()
    # Chalkboard hung on the near side: an apple drawn in chalk, and tally marks.
    box("board", (0.62, 0.03, 0.42), (-0.25, -D / 2 - 0.1, z0 + 0.34), flat("#2a2e2a", shadow=0.85))
    box("board_frame", (0.68, 0.025, 0.48), (-0.25, -D / 2 - 0.085, z0 + 0.34), dark)
    chalk = flat("#d8d6c8", shadow=0.9)
    for k in range(10):
        a0 = k * math.tau / 10
        box(f"chalk_apple{k}", (0.03, 0.01, 0.012), (-0.37 + math.cos(a0) * 0.08, -D / 2 - 0.118, z0 + 0.32 + math.sin(a0) * 0.08),
            chalk, rot=(0, -a0 - math.pi / 2, 0))
    box("chalk_stem", (0.01, 0.01, 0.05), (-0.37, -D / 2 - 0.118, z0 + 0.43), chalk, rot=(0, 0.3, 0))
    for k in range(4):
        box(f"tally{k}", (0.012, 0.01, 0.12), (-0.18 + k * 0.035, -D / 2 - 0.118, z0 + 0.34), chalk)
    box("tally_x", (0.17, 0.01, 0.012), (-0.13, -D / 2 - 0.118, z0 + 0.34), chalk, rot=(0, 0.6, 0))
    # A bunch of dried flowers tied to the back-left pole.
    for k in range(6):
        cyl(f"flower_stem{k}", 0.006, 0.4, (-L / 2 + 0.02, -D / 2 + 0.0, 1.85 + k * 0.01), flat("#7a7440"),
            rot=(0, math.radians(-30 + k * 12), 0), verts=4)
        a = math.radians(-30 + k * 12)
        C.sphere(f"flower{k}", 0.035, (-L / 2 + 0.02 + math.sin(a) * 0.2, -D / 2 - 0.01, 1.85 + math.cos(a) * 0.2),
                 flat(("#d8b44a", "#c27a5a", "#e2d6a8")[k % 3], shadow=0.8))


# --- the minefield -----------------------------------------------------------------------

@asset("mine", 256, yaw=10, pitch=26)
def _():
    """A pressure mine half sunk in the turf: olive steel disc, the paint gone to rust at
    the rim, a pale pressure plate and its little fuse cap, a ring of thrown-up earth."""
    steel = paint("#727350", grime=OLIVE, rust=0.35, scale=14, seed=1, rust_color="#8a4a26")
    cyl("body", 0.16, 0.07, (0, 0, 0.035), steel, verts=32)
    C.torus("rim", 0.155, 0.014, (0, 0, 0.07), paint("#6e6e52", rust=0.5, seed=2, rust_color="#8a4a26"))
    cyl("plate", 0.085, 0.025, (0, 0, 0.08), paint("#b0aa80", grime="#8a866a", rust=0.15, scale=14, seed=3))
    cyl("fuse", 0.025, 0.04, (0, 0, 0.1), paint("#b8a060", rust=0.3, seed=4), verts=12)
    for k in range(6):
        a = k * math.tau / 6
        C.sphere(f"bolt{k}", 0.012, (math.cos(a) * 0.12, math.sin(a) * 0.12, 0.072), flat("#3a3a2c"))
    earth = [paint(MUD, grime=MUD_DARK, scale=10, seed=5), paint("#6a5a44", grime=MUD, scale=10, seed=6)]
    grass = flat("#7d7c40", shadow=0.7)
    rnd = random.Random(7)
    bs = Batches("mine_earth")
    for k in range(18):
        a = k * math.tau / 18 + rnd.uniform(-0.1, 0.1)
        r = 0.19 + rnd.uniform(-0.01, 0.03)
        bs(rnd.choice(earth)).ico((math.cos(a) * r, math.sin(a) * r, 0.02), 0.06, scale=(1.3, 1.0, 0.6),
                                  rot=(0, 0, a), subdiv=1)
    for k in range(7):
        a = rnd.uniform(math.pi * 1.1, math.pi * 1.9)
        x, y = math.cos(a) * 0.24, math.sin(a) * 0.24
        for j in range(3):
            bs(grass, smooth=False).rod((x, y, 0), (x + rnd.uniform(-0.03, 0.03), y, rnd.uniform(0.05, 0.09)), 0.006, 0.0, segs=3)
    bs.build()
    cut_below(bpy.data.objects["body"], 0.0)


@asset("mine_marker", 420, yaw=10, pitch=6)
def _():
    """The scan's warning: a little red flag on a bent wire stake, pushed into a few stones."""
    wire = paint("#8a8a80", rust=0.3, seed=1, rust_color="#7a4a2a")
    b = Batch("stake", wire)
    pts = [Vector((0, 0, -0.02)), Vector((0.005, 0, 0.3)), Vector((0.0, 0, 0.55)), Vector((0.012, 0, 0.72))]
    tube3d(b, pts, 0.009, 0.007, segs=6)
    b.rod((0.012, 0, 0.72), (0.04, 0, 0.75), 0.006, 0.006, segs=6)     # the bent-over top
    b.build()
    red = paint(FLAG_RED, grime="#a0302a", scale=10, seed=2, shadow=0.6)
    # A small pennant with a ripple: three strips stepping in depth.
    pts = [(0.0, 0.7), (0.28, 0.6), (0.0, 0.48)]
    rip = Batch("flag", red, smooth=False)
    n = 6
    for k in range(n):
        t0, t1 = k / n, (k + 1) / n
        x0, x1 = 0.012 + 0.27 * t0, 0.012 + 0.27 * t1
        h0, h1 = 0.11 * (1 - t0), 0.11 * (1 - t1)
        y0, y1 = 0.025 * math.sin(t0 * math.pi * 1.6), 0.025 * math.sin(t1 * math.pi * 1.6)
        zc0, zc1 = 0.6 - 0.02 * t0, 0.6 - 0.02 * t1
        vs = [rip.bm.verts.new(v) for v in ((x0, y0, zc0 - h0), (x1, y1, zc1 - h1), (x1, y1, zc1 + h1), (x0, y0, zc0 + h0))]
        rip.bm.faces.new(vs)
    rip.build()
    box("flag_band", (0.012, 0.03, 0.22), (0.014, 0, 0.6), flat("#e8dcc0", shadow=0.8))
    stones = [paint("#8a8478", grime="#6a655c", scale=10, seed=3), paint("#6f6a60", scale=10, seed=4)]
    rnd = random.Random(5)
    for k in range(5):
        a = k * math.tau / 5 + rnd.uniform(-0.3, 0.3)
        C.sphere(f"stone{k}", rnd.uniform(0.03, 0.045), (math.cos(a) * 0.05, math.sin(a) * 0.04, 0.015),
                 rnd.choice(stones), scale=(1.3, 1.0, 0.7))


# --- flat -------------------------------------------------------------------------------

@asset("picnic_blanket", 900, **flat_kw(900, 1.9))
def _():
    """The ceasefire picnic, from above: a red gingham blanket with a corner folded back,
    a wicker basket, apples, a stone cider jug, two tin mugs, an oil can (they are robots),
    and the white flag folded on the corner."""
    W, D = 2.4, 1.7
    nx, ny = 16, 11
    cream = paint("#ddd0b2", grime="#c2b494", scale=6, seed=1)
    mid = paint("#c0675a", grime="#a85a4e", scale=6, seed=2)
    deep = paint("#9a3a30", grime="#86322a", scale=6, seed=3)
    rnd = random.Random(4)
    import bmesh as _bm
    bm = _bm.new()
    vid = {}
    for j in range(ny + 1):
        for i in range(nx + 1):
            x = -W / 2 + W * i / nx
            y = -D / 2 + D * j / ny
            z = 0.02 * math.sin(i * 1.3 + j * 0.7) + 0.015 * math.sin(j * 2.1) + rnd.uniform(-0.004, 0.004)
            if i in (0, nx) or j in (0, ny):
                x += rnd.uniform(-0.02, 0.02)
                y += rnd.uniform(-0.02, 0.02)
            vid[i, j] = bm.verts.new((x, y, z + 0.03))
    for j in range(ny):
        for i in range(nx):
            f = bm.faces.new((vid[i, j], vid[i + 1, j], vid[i + 1, j + 1], vid[i, j + 1]))
            f.material_index = (i % 2) + (j % 2)
    # The far-right corner folded back: cut it off along a diagonal, lay the flap over.
    F = 0.5
    p1, p2 = Vector((W / 2, D / 2 - F, 0)), Vector((W / 2 - F, D / 2, 0))
    _bm.ops.bisect_plane(bm, geom=bm.verts[:] + bm.edges[:] + bm.faces[:], plane_co=p1,
                         plane_no=Vector((1, 1, 0)).normalized(), clear_outer=True)
    mesh = bpy.data.meshes.new("blanket")
    bm.to_mesh(mesh)
    bm.free()
    obj = bpy.data.objects.new("blanket", mesh)
    bpy.context.scene.collection.objects.link(obj)
    for m in (cream, mid, deep):
        obj.data.materials.append(m)
    p3 = Vector((W / 2 - F, D / 2 - F, 0))
    fm = bpy.data.meshes.new("fold")
    fm.from_pydata([(p.x, p.y, 0.075) for p in (p1, p2, p3)], [], [(0, 1, 2)])
    fold = bpy.data.objects.new("fold", fm)
    bpy.context.scene.collection.objects.link(fold)
    fold.data.materials.append(paint("#cdbfa0", grime="#b4a688", scale=6, seed=5))
    # Basket: an oval of wicker with a weave and a handle arc.
    straw = paint(STRAW, grime="#8a7646", scale=8, seed=6)
    C.sphere("basket", 0.34, (-0.55, 0.25, 0.12), straw, scale=(1.25, 0.85, 0.35))
    for k in range(5):
        C.torus(f"basket_weave{k}", 0.38 - k * 0.07, 0.01, (-0.55, 0.25, 0.25), flat("#7d6a40", shadow=0.7))
        bpy.data.objects[f"basket_weave{k}"].scale = (1.25, 0.85, 1)
    C.torus("basket_handle", 0.3, 0.025, (-0.55, 0.25, 0.32), paint("#8a7646", seed=7), rot=(0, 0, 0))
    bpy.data.objects["basket_handle"].scale = (1.0, 0.12, 1)
    bs = Batches("picnic")
    mats = apple_mats()
    stem = flat("#4a3a2a", shadow=0.7)
    for k in range(6):
        apple(bs, (-0.55 + rnd.uniform(-0.22, 0.22), 0.25 + rnd.uniform(-0.12, 0.12), 0.32), 0.07, rnd, mats, stem)
    for (x, y) in ((0.15, -0.35), (0.35, -0.22), (-0.1, -0.5), (0.62, 0.35)):
        apple(bs, (x, y, 0.09), 0.072, rnd, mats, stem, leaf_mats()[1])
    bs.build()
    # Cider jug, two mugs, an oil can.
    cyl("jug", 0.12, 0.3, (0.3, 0.3, 0.18), paint("#b8a888", grime="#9a8a6a", scale=6, seed=8))
    cyl("jug_neck", 0.05, 0.08, (0.3, 0.3, 0.36), paint("#8a6a48", seed=9))
    for k, (x, y) in enumerate(((0.65, -0.25), (0.85, -0.05))):
        cyl(f"mug{k}", 0.06, 0.1, (x, y, 0.1), paint("#9aa0a0", rust=0.2, seed=10 + k))
        cyl(f"mug_in{k}", 0.048, 0.02, (x, y, 0.15), flat("#4a3a2a", shadow=0.8))
    cyl("oilcan", 0.09, 0.18, (-0.85, -0.45, 0.12), paint("#a8482a", rust=0.3, seed=12))
    cyl("oilcan_spout", 0.015, 0.25, (-0.72, -0.4, 0.22), paint("#c9a24f", seed=13), rot=(0, math.radians(80), 0.3))
    # The white flag, folded small on the near-left corner, its stick beside it.
    box("flag_folded", (0.32, 0.22, 0.04), (-0.95, -0.62, 0.07), paint("#e6e0cc", grime="#c8c0a8", scale=8, seed=14),
        rot=(0, 0, 0.15))
    cyl("flag_stick", 0.015, 0.9, (-0.45, -0.72, 0.06), paint("#8a7652", seed=15), rot=(0, math.radians(90), 0.08))


# --- far layer ---------------------------------------------------------------------------

@asset("orchard_far", 640, yaw=0, pitch=0)
def _():
    """Far layer: the orchard rolling away over low hills, row on row of round trees in
    the gold haze, a farmhouse roof and a windpump. Soft, low contrast, to sit back."""
    rnd = random.Random(12)
    W = 44.0
    hill = [paint(c, grime=g, scale=0.4, seed=i) for i, (c, g) in
            enumerate((("#9c9060", "#8c8256"), ("#8e8a58", "#807c4e"), ("#aa9758", "#9a874e")))]
    crowns = [paint(c, grime=g, scale=0.8, seed=10 + i, shadow=0.6) for i, (c, g) in
              enumerate((("#6a7446", "#5c663e"), ("#7e8048", "#6e7040"), ("#9a8e4e", "#8a7e46")))]
    trunk = flat("#4f4538", shadow=0.7)
    dots = flat("#a0503a", shadow=0.8)
    ridge = {}
    for row, (zb, amp, y, mat) in enumerate(((3.2, 1.6, 6.0, hill[1]), (1.6, 1.1, 3.0, hill[0]), (0.0, 0.6, 0.0, hill[2]))):
        ph = rnd.uniform(0, 6)
        pts = [(-W / 2, -0.5)]
        xs = [(-W / 2 + W * i / 80) for i in range(81)]
        tops = [zb + amp * (0.6 * math.sin(x / 7 + ph) + 0.4 * math.sin(x / 3.1 + ph * 2)) for x in xs]
        pts += list(zip(xs, tops)) + [(W / 2, -0.5)]
        ridge[row] = lambda x, xs=xs, tops=tops: tops[min(80, max(0, int((x + W / 2) / W * 80)))]
        slab(f"hill{row}", pts, 0.2, y, mat)
        # Trees along the ridge in rows: lollipops of crown on a short trunk.
        b_c = Batches(f"row{row}")
        step = 1.6 - row * 0.25
        x = -W / 2 + rnd.uniform(0, step)
        while x < W / 2:
            i = int((x + W / 2) / W * 80)
            zt = tops[min(80, max(0, i))] - 0.15
            s = 0.9 - row * 0.1 + rnd.uniform(-0.1, 0.1)
            s = 1.0 / (1 + (2 - row) * 0.35) * (1.0 + rnd.uniform(-0.1, 0.1))
            b_c(trunk, smooth=False).rod((x, y - 0.3, zt), (x, y - 0.3, zt + 0.7 * s), 0.07 * s, 0.05 * s, segs=5)
            b_c(rnd.choice(crowns)).ico((x, y - 0.4, zt + 1.05 * s), 0.6 * s, scale=(1.2, 0.6, 0.85), subdiv=2)
            if row == 2:
                for k in range(3):
                    b_c(dots).ico((x + rnd.uniform(-0.4, 0.4) * s, y - 0.78, zt + (0.9 + rnd.uniform(-0.2, 0.15)) * s),
                                  0.05, subdiv=1)
            x += step * rnd.uniform(0.85, 1.15)
        b_c.build()
    # A farmhouse roof and a windpump on the far hill.
    roof = paint("#7a5a46", grime="#6a4e3c", scale=1, seed=30)
    wall = paint("#b8aa88", grime="#9a8e70", scale=1, seed=31)
    fz = min(ridge[0](11.0), ridge[0](13.0)) - 0.3
    box("farm", (3.0, 1.0, 1.6), (12.0, 6.8, fz + 0.8), wall)
    prism("farm_roof", 3.4, 1.0, 1.0, (12.0, 6.8, fz + 1.6), roof, overhang=0.1)
    box("farm_door", (0.5, 0.05, 0.9), (11.5, 6.28, fz + 0.45), flat("#4a3a2e", shadow=0.8))
    tower = flat("#5a5448", shadow=0.7)
    for sx in (-1, 1):
        cyl(f"pump_leg{sx}", 0.04, 4.5, (-14.0 + sx * 0.35, 6.5, ridge[0](-14.0) + 1.9), tower, rot=(0, sx * math.radians(-4), 0), verts=6)
    pz = ridge[0](-14.0) + 4.3
    for k in range(12):
        a = k * math.tau / 12
        box(f"pump_blade{k}", (0.6, 0.02, 0.12), (-14.0 + math.cos(a) * 0.4, 6.3, pz + math.sin(a) * 0.4), tower, rot=(0, -a, 0))
