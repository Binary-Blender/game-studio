"""Story requests, round 2: the HOA clubhouse building, a dry fountain and a
notice board. (creek_water is a tile, painted in paint2d.py.)"""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403

WHITE_PAINT = "#d9d2c0"


@asset("clubhouse", 1000, yaw=8, pitch=6)
def _():
    """Prim's clubhouse: the grandest building on the street and it knows it.
    Brick base, white portico with columns, green awnings, a cupola with a
    weather vane, a sign board with its letters still on (as shapes)."""
    bricks = brick("#8a5444", "#6e655a", scale=5.0, seed=1)
    siding = paint("#d6cdb6", grime="#b5aa90", streaks=0.06, scale=1.0, seed=2, rust_color="#8a7f6a")
    trim = paint(WHITE_PAINT, grime="#b2a68a", seed=3)
    roof = paint("#4f5e52", grime="#3e4a40", rust=0.1, scale=1.4, seed=4, rust_color="#3a4436")
    awning = paint("#5f7a5a", grime="#46593f", rust=0.15, seed=5)
    box("base", (14.0, 8.0, 1.0), (0, 0, 0.5), bricks)
    box("walls", (13.6, 7.6, 3.6), (0, 0, 2.8), siding, bevel=0.02)
    for k in range(int(3.6 / 0.24)):
        box(f"clap{k}", (13.6, 0.02, 0.025), (0, -3.81, 1.1 + k * 0.24), flat("#c4b99e", shadow=0.7))
    box("cornice", (14.2, 8.2, 0.3), (0, 0, 4.7), trim)
    # Hipped roof: a squat pyramid, and a cupola with a weather vane on the ridge.
    bpy.ops.mesh.primitive_cone_add(radius1=8.6, radius2=2.0, depth=2.2, vertices=4, location=(0, 0, 5.95),
                                    rotation=(0, 0, math.radians(45)))
    hip = bpy.context.active_object
    hip.scale = (1.0, 0.62, 1.0)
    hip.data.materials.append(roof)
    box("cupola", (1.4, 1.4, 1.3), (0, 0, 7.6), trim)
    for sx in (-1, 1):
        box(f"louvre{sx}", (0.5, 0.05, 0.8), (sx * 0.35, -0.72, 7.6), flat("#3a3f3c"))
    bpy.ops.mesh.primitive_cone_add(radius1=1.0, radius2=0.0, depth=0.9, vertices=4, location=(0, 0, 8.7),
                                    rotation=(0, 0, math.radians(45)))
    bpy.context.active_object.data.materials.append(roof)
    cyl("vane_rod", 0.025, 1.0, (0, 0, 9.6), paint(BRASS, rust=0.3, seed=6))
    slab("vane", [(-0.5, 0), (0.3, 0), (0.5, 0.12), (0.3, 0.24), (-0.5, 0.24), (-0.35, 0.12)], 0.02, -0.01,
         paint(BRASS, rust=0.4, seed=7)).location = (0, 0, 9.85)
    # Portico: steps, four columns, a pediment.
    for i in range(4):
        box(f"step{i}", (5.0 - i * 0.3, 0.45, 0.25 * (i + 1)), (0, -4.9 + i * 0.4, 0.125 * (i + 1)), paint("#9a948a", seed=8))
    box("porch", (5.0, 2.0, 1.0), (0, -4.6, 0.5), paint("#9a948a", seed=8))
    for x in (-2.1, -0.7, 0.7, 2.1):
        cyl(f"column{x}", 0.18, 3.6, (x, -5.3, 2.8), trim, verts=16)
        box(f"cap{x}", (0.5, 0.5, 0.15), (x, -5.3, 4.65), trim)
    box("entablature", (5.4, 1.2, 0.4), (0, -5.0, 4.9), trim)
    slab("pediment", [(-2.8, 0), (2.8, 0), (0, 1.2)], 1.2, -5.6, trim).location = (0, 0, 5.1)
    C.sphere("oculus", 0.28, (0, -5.62, 5.55), flat("#3a3f3c"), scale=(1, 0.2, 1))
    box("doors", (1.6, 0.08, 2.4), (0, -3.85, 2.2), paint("#4f5e52", seed=9))
    box("door_split", (0.04, 0.1, 2.4), (0, -3.9, 2.2), flat("#2a2a2a"))
    for x in (-0.25, 0.25):
        C.sphere(f"knob{x}", 0.05, (x, -3.92, 2.1), flat(BRASS))
    # Windows with green awnings either side; the sign board over the portico.
    for x in (-5.0, -3.4, 3.4, 5.0):
        windows(x - 0.6, x + 0.6, 2.0, 3.6, -3.82, 1, 1, frame=trim, broken=0.25, boarded=0.1, seed=int(x * 10) + 3,
                w=1.0, h=1.4)
        box(f"awning{x}", (1.4, 0.9, 0.08), (x, -4.2, 3.9), awning, rot=(math.radians(-25), 0, 0))
        for k in range(4):
            box(f"stripe{x}{k}", (0.12, 0.92, 0.09), (x - 0.5 + k * 0.33, -4.2, 3.91), flat(WHITE_PAINT, shadow=0.8),
                rot=(math.radians(-25), 0, 0))
    box("sign", (3.2, 0.15, 0.55), (0, -5.65, 5.95), paint("#e6dcc4", grime="#c4b99c", seed=10), bevel=0.03)
    for k in range(8):
        box(f"letter{k}", (0.22, 0.03, 0.3), (-1.2 + k * 0.34, -5.74, 5.95), flat("#4f5e52", shadow=0.8))
    # Clipped hedges flanking the steps, still trimmed square: someone kept at it.
    hedge = paint("#4f6640", grime="#3e5232", scale=6, seed=11)
    for x in (-3.6, 3.6):
        box(f"topiary{x}", (1.4, 1.0, 1.1), (x, -5.0, 0.55), hedge, bevel=0.15)
    cyl("flagpole", 0.06, 7.5, (6.6, -5.0, 3.75), flat("#9aa3a3"))
    box("pennant", (0.9, 0.02, 0.5), (7.05, -5.0, 7.1), paint("#5f7a5a", seed=12))
    moss(-6.0, -3.9, 4.75, 0.4, seed=13)


@asset("fountain", 700, yaw=10, pitch=14)
def _():
    """A dry suburban fountain: two cracked tiers, leaves in the basin, a bird
    bath's worth of rainwater left in the top bowl."""
    stone = paint("#a59f92", grime="#857f72", rust=0.1, streaks=0.3, scale=2, seed=1, rust_color="#6d675c")
    dark = flat("#4f4a42", shadow=0.8)
    cyl("basin_wall", 1.6, 0.6, (0, 0, 0.3), stone, verts=40)
    cyl("basin_floor", 1.45, 0.62, (0, 0, 0.33), paint("#6f6a5e", grime="#57534a", scale=4, seed=2), verts=40)
    C.torus("basin_lip", 1.55, 0.09, (0, 0, 0.62), stone)
    cyl("pedestal", 0.22, 1.3, (0, 0, 1.15), stone, verts=16)
    C.torus("collar", 0.26, 0.06, (0, 0, 1.0), stone)
    bpy.ops.mesh.primitive_cone_add(radius1=0.18, radius2=0.75, depth=0.35, vertices=32, location=(0, 0, 1.95))
    bpy.context.active_object.data.materials.append(stone)
    C.torus("bowl_lip", 0.74, 0.05, (0, 0, 2.12), stone)
    cyl("puddle", 0.62, 0.02, (0, 0, 2.1), paint("#4f5e5a", grime="#3a4644", scale=6, seed=3), verts=32)
    cyl("finial", 0.08, 0.5, (0, 0, 2.4), stone, verts=12)
    C.sphere("finial_ball", 0.14, (0, 0, 2.72), stone)
    # Crack down the front of the basin wall, and dead leaves.
    slab("crack", [(-0.02, 0.0), (0.06, 0.25), (-0.03, 0.4), (0.05, 0.58), (0.0, 0.58), (-0.08, 0.4), (0.0, 0.25), (-0.06, 0.0)],
         0.02, -1.62, dark).location = (0.4, 0, 0.02)
    rnd = random.Random(4)
    leaf = [paint(c, scale=8, seed=i) for i, c in enumerate(("#8a5a32", "#a5733e", "#6f4a2a"))]
    for i in range(18):
        a, r = rnd.uniform(0, math.tau), rnd.uniform(0.2, 1.35)
        box(f"leaf{i}", (0.12, 0.08, 0.01), (math.cos(a) * r, math.sin(a) * r, 0.66), rnd.choice(leaf),
            rot=(0, 0, rnd.uniform(0, 3)))
    grass_tuft(-1.3, -1.1, n=8, height=0.4, seed=5, color="#8a7f52")
    grass_tuft(1.4, -0.9, n=7, height=0.35, seed=6, color="#8a7f52")


@asset("notice_board", 560, yaw=12, pitch=6)
def _():
    """A cork board on two legs under a little roof, papered with notices."""
    wood = paint("#6b5440", grime="#4f3d2e", scale=4, seed=1)
    cork = paint("#a87e52", grime="#8a6640", scale=10, seed=2)
    for x in (-0.85, 0.85):
        box(f"leg{x}", (0.1, 0.1, 2.1), (x, 0, 1.05), wood)
    box("frame", (1.9, 0.1, 1.2), (0, -0.02, 1.45), wood, bevel=0.02)
    box("cork", (1.7, 0.1, 1.0), (0, -0.05, 1.45), cork)
    box("roof", (2.2, 0.45, 0.08), (0, -0.05, 2.2), paint("#4f5e52", rust=0.2, seed=3), rot=(math.radians(-14), 0, 0))
    rnd = random.Random(4)
    papers = ["#e2d8be", "#d9cfb5", "#e6c9a8", "#c9d6c4", "#e6dca0"]
    for i in range(11):
        w, h = rnd.uniform(0.22, 0.38), rnd.uniform(0.26, 0.42)
        x, z = rnd.uniform(-0.65, 0.65), rnd.uniform(1.1, 1.8)
        box(f"note{i}", (w, 0.02, h), (x, -0.11 - i * 0.002, z), paint(rnd.choice(papers), scale=9, seed=10 + i),
            rot=(0, rnd.uniform(-0.18, 0.18), 0))
        for k in range(rnd.randint(2, 4)):
            box(f"txt{i}{k}", (w * rnd.uniform(0.4, 0.75), 0.01, 0.018), (x, -0.13 - i * 0.002, z + h / 2 - 0.07 - k * 0.05),
                flat("#4a4640", shadow=0.85), rot=(0, rnd.uniform(-0.18, 0.18), 0))
        C.sphere(f"pin{i}", 0.018, (x, -0.14 - i * 0.002, z + h / 2 - 0.03), flat(rnd.choice(("#b8432f", "#3f6f8c", BRASS))))
    # One notice has slipped and hangs by a corner.
    box("loose", (0.3, 0.02, 0.36), (0.55, -0.16, 1.02), paint("#e2d8be", scale=9, seed=30), rot=(0, math.radians(35), 0))
    grass_tuft(-0.85, -0.1, n=6, height=0.35, seed=7, color="#8a7f52")
