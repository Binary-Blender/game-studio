"""Inside Depot Seven (the `depot_dark` preset): a back wall that tiles side by
side, a flickering pendant lamp, pillars, mail sacks and the pigeonhole rack."""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403

TILE = 12.0   # metres of wall per tile; everything repeats on this period


@asset("interior_back_wall", 1000, yaw=0, pitch=0, crop_x_m=TILE)
def _():
    """Brick below, corrugated sheet above, steel columns on a 6 m grid (the tile
    edge cuts a column in half, so two tiles side by side make it whole again),
    high windows letting in cold light. Built a little wider than one tile and
    cropped to it (a 3-tile-wide render came back blank at full size on this GPU)."""
    bricks = brick("#7d4636", "#5e554b", scale=5.5, seed=1)
    tin = paint("#6c7678", grime="#525a5c", rust=0.25, streaks=0.15, scale=1.2, seed=2)
    steel = paint("#4f5a57", grime="#3a4341", rust=0.35, scale=2, seed=3)
    trim = paint(POSTAL, grime="#365d74", rust=0.25, seed=4)
    pipe = paint("#5c6f6a", rust=0.4, seed=5)
    width = TILE + 2.0
    box("brick", (width, 0.3, 1.8), (0, 0.15, 0.9), bricks)
    box("cap", (width, 0.4, 0.12), (0, 0.1, 1.86), paint("#8d877d", seed=6))
    corrugated("sheet", width, 4.2, 0, 0.05, 1.9, tin, pitch=0.2)
    box("stripe", (width, 0.06, 0.22), (0, 0.02, 2.4), trim)
    for k in range(-1, 2):
        x = k * 6.0
        box(f"col{k}", (0.42, 0.4, 6.1), (x, -0.15, 3.05), steel)
        box(f"col_flange{k}", (0.5, 0.1, 6.1), (x, -0.37, 3.05), steel)
        for z in (0.6, 1.6, 2.6, 3.6, 4.6, 5.6):
            C.sphere(f"rivet{k}{z}", 0.03, (x - 0.18, -0.43, z), flat("#8c9290"))
            C.sphere(f"rivet{k}{z}b", 0.03, (x + 0.18, -0.43, z), flat("#8c9290"))
    # Two high windows per 6 m bay (so the pattern wraps at the 12 m tile edge),
    # cold moonlight through dirty glass; some panes gone.
    for wx in (-4.4, -1.6, 1.6, 4.4):
        windows(wx - 1.0, wx + 1.0, 4.4, 5.5, 0.0, 1, 2, broken=0.4, boarded=0.1, seed=int(wx * 10) + 50,
                w=0.85, h=0.95, lit=0.6, lit_color="#7d93b8", lit_strength=1.0, frame=flat("#3a4341"))
    box("beam", (width, 0.5, 0.35), (0, -0.2, 6.0), steel)
    for z in (3.3, 3.45):
        cyl(f"pipe{z}", 0.07, width, (0, -0.3, z), pipe, rot=(0, math.radians(90), 0))
    for k in range(-2, 2):
        box(f"clamp{k}", (0.08, 0.2, 0.3), (k * 6.0 + 3.0, -0.3, 3.38), steel)
    # Per bay: a fuse box, a fire bucket and a stencilled bay number (one bar per bay).
    for k in range(-1, 1):
        x = k * 6.0
        box(f"fuse{k}", (0.6, 0.15, 0.8), (x + 3.0, -0.1, 2.9), paint("#7a7f60", rust=0.4, seed=k + 9), bevel=0.02)
        box(f"bucket{k}", (0.3, 0.3, 0.32), (x + 1.2, -0.25, 1.2), paint("#b0574a", rust=0.4, seed=k + 20), bevel=0.04)
        box(f"hook{k}", (0.04, 0.1, 0.12), (x + 1.2, -0.12, 1.42), steel)
    for x, L in [(-4.2, 1.6), (-1.0, 1.1), (2.7, 1.9), (5.2, 1.0)]:
        for k in (-1, 0, 1):
            rust_streak(x + k * TILE, 0.0, 5.9, L, color="#5a4a3a")


@asset("hanging_lamp", 512, yaw=10, pitch=6, frames=2, fps=3, anims={"idle": [0, 1]},
       extra={"hang": True, "y_suggested": 2.2})
def _():
    """Enamel pendant on a long flex. Frame 1 is the flicker (bulb dim)."""
    shade_out = paint("#3f5a4a", grime="#2c4034", rust=0.3, seed=1)
    shade_in = flat("#e6dcc4", shadow=0.85)
    cyl("flex", 0.012, 1.4, (0, 0, 1.15), flat("#1d1d1b"), verts=6)
    cyl("cap", 0.05, 0.12, (0, 0, 0.42), paint(BRASS, rust=0.3, seed=2))
    bpy.ops.mesh.primitive_cone_add(radius1=0.36, radius2=0.07, depth=0.26, location=(0, 0, 0.28), vertices=32)
    shade = bpy.context.active_object
    shade.data.materials.append(shade_out)
    bpy.ops.mesh.primitive_cone_add(radius1=0.34, radius2=0.06, depth=0.24, location=(0, 0, 0.27), vertices=32)
    inner = bpy.context.active_object
    inner.data.materials.append(shade_in)
    inner.scale = (1, 1, 0.98)
    C.torus("rim", 0.36, 0.015, (0, 0, 0.15), paint(BRASS, seed=3))
    bulb_on = C.sphere("bulb_on", 0.09, (0, 0, 0.12), glow("#ffd9a0", 6.0))
    halo = C.sphere("halo_on", 0.18, (0, 0, 0.1), glow("#ffbf73", 1.2), scale=(1.6, 1.0, 0.6))
    bulb_off = C.sphere("bulb_off", 0.09, (0, 0, 0.12), flat("#8a7a5a"))
    bulb_off.hide_render = True

    def pose(i):
        bulb_on.hide_render = halo.hide_render = i == 1
        bulb_off.hide_render = i == 0
    return {"pose": pose}


@asset("interior_pillar", 900, yaw=12, pitch=4)
def _():
    steel = paint("#4f5a57", grime="#3a4341", rust=0.4, streaks=0.3, scale=2, seed=1)
    box("web", (0.12, 0.4, 5.6), (0, 0, 2.8), steel)
    for y in (-0.22, 0.22):
        box("flange", (0.45, 0.06, 5.6), (0, y, 2.8), steel)
    box("base", (0.8, 0.8, 0.12), (0, 0, 0.06), paint("#3a4341", rust=0.5, seed=2))
    for sx in (-1, 1):
        for sy in (-1, 1):
            cyl("bolt", 0.04, 0.08, (sx * 0.3, sy * 0.3, 0.14), flat("#8c9290"), verts=6)
    hazard_band(-0.23, 0.23, 0.3, 1.0, -0.26, stripe=0.12)
    box("notice", (0.3, 0.02, 0.4), (0, -0.27, 1.7), paint("#ddd2b8", grime="#b3a585", scale=8, seed=3),
        rot=(0, math.radians(5), 0))
    box("ext", (0.18, 0.18, 0.5), (0.0, -0.4, 1.1), paint("#b0574a", rust=0.3, seed=4), bevel=0.06)
    rust_streak(0.1, -0.26, 5.4, 2.0, color="#6a3a24")


@asset("mail_sacks", 600, yaw=14, pitch=12)
def _():
    rnd = random.Random(4)
    canvas = [paint(c, grime="#7a6e58", scale=5, seed=i) for i, c in enumerate(("#a8987a", "#9a8c70", "#b3a588", "#8f8468"))]
    stripe = flat("#3f6f8c", shadow=0.7)
    spots = [(-0.7, 0.0, 0.32), (-0.05, 0.1, 0.36), (0.6, -0.05, 0.33), (-0.35, 0.05, 0.85), (0.3, 0.1, 0.82),
             (0.0, 0.2, 1.25), (1.05, -0.2, 0.28)]
    for i, (x, y, z) in enumerate(spots):
        r = rnd.uniform(0.34, 0.42)
        sack = C.sphere(f"sack{i}", r, (x, y, z), rnd.choice(canvas),
                        scale=(rnd.uniform(1.25, 1.45), 0.85, rnd.uniform(0.7, 0.85)))
        sack.rotation_euler = (0, rnd.uniform(-0.6, 0.6), rnd.uniform(-0.4, 0.4))
        C.torus(f"band{i}", r * 0.98, 0.03, (x, y - 0.02, z - r * 0.3), stripe, rot=(0, rnd.uniform(-0.3, 0.3), 0))
        # Gathered neck and drawstring tag.
        bpy.ops.mesh.primitive_cone_add(radius1=0.18, radius2=0.05, depth=0.32, vertices=10,
                                        location=(x + 0.12, y - 0.05, z + r * 0.75),
                                        rotation=(0, rnd.uniform(0.3, 0.9), 0))
        bpy.context.active_object.data.materials.append(rnd.choice(canvas))
        box(f"tag{i}", (0.08, 0.02, 0.1), (x + 0.12, y - 0.3, z + r * 0.75), flat(BRASS))
    # One spilled: letters on the floor.
    for k in range(9):
        box(f"letter{k}", (0.22, 0.15, 0.01), (1.3 + rnd.uniform(-0.4, 0.4), rnd.uniform(-0.6, -0.2), 0.01 + k * 0.004),
            paint(rnd.choice(("#e2d8be", "#d9cfb5", "#c9bfa5")), scale=9, seed=30 + k), rot=(0, 0, rnd.uniform(0, 3)))


@asset("pigeonhole_rack", 800, yaw=12, pitch=6)
def _():
    wood = paint("#7a5a3e", grime="#523b28", scale=4, seed=1)
    dark = flat("#1a1410", shadow=0.9)
    rnd = random.Random(2)
    W, H, cols, rows = 2.4, 1.5, 8, 6
    z0 = 0.7
    box("carcass", (W, 0.5, H), (0, 0.1, z0 + H / 2), wood, bevel=0.01)
    box("top", (W + 0.1, 0.6, 0.06), (0, 0.1, z0 + H + 0.03), wood)
    cw, ch = W / cols, H / rows
    for r in range(rows):
        for c in range(cols):
            x = -W / 2 + cw * (c + 0.5)
            z = z0 + ch * (r + 0.5)
            box(f"hole{r}{c}", (cw - 0.04, 0.05, ch - 0.04), (x, -0.16, z), dark)
            box(f"plate{r}{c}", (0.1, 0.02, 0.025), (x, -0.17, z - ch / 2 + 0.035), flat(BRASS, shadow=0.8))
            roll = rnd.random()
            if roll < 0.45:
                # Letters still waiting in their slot, a few poking out.
                for k in range(rnd.randint(1, 3)):
                    box(f"l{r}{c}{k}", (cw * 0.7, 0.02, ch * rnd.uniform(0.4, 0.7)),
                        (x + rnd.uniform(-0.03, 0.03), -0.2 - k * 0.02, z - ch * 0.12),
                        paint(rnd.choice(("#e2d8be", "#d9cfb5", "#cdbf9c")), scale=9, seed=r * 10 + c + k),
                        rot=(0, rnd.uniform(-0.15, 0.15), 0))
            elif roll < 0.52:
                box(f"p{r}{c}", (cw * 0.75, 0.15, ch * 0.6), (x, -0.22, z - ch * 0.15),
                    paint("#b78f58", grime="#8f6a3c", scale=6, seed=r * 7 + c), bevel=0.005)
    for x in (-W / 2 + 0.1, W / 2 - 0.1):
        box("leg", (0.1, 0.1, z0), (x, -0.05, z0 / 2), wood)
    box("shelf", (W, 0.5, 0.05), (0, 0.1, 0.25), wood)
    # A tray of sorted mail on the work shelf, and a dead desk lamp.
    box("tray", (0.6, 0.35, 0.08), (-0.6, -0.1, 0.32), paint("#5c6f6a", seed=3))
    cyl("lamp_stem", 0.015, 0.35, (0.9, -0.05, z0 + H + 0.2), flat("#3a3a36"))
    bpy.ops.mesh.primitive_cone_add(radius1=0.12, radius2=0.04, depth=0.12, location=(0.98, -0.05, z0 + H + 0.38),
                                    rotation=(0, math.radians(-120), 0))
    bpy.context.active_object.data.materials.append(paint("#3f5a4a", seed=4))
