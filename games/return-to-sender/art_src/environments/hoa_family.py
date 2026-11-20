"""The HOA clubhouse (Chapter 2 boss stage): Chairman Prim's function room.
Mint paint over wood panelling, venetian blinds, rows of identical chairs,
a stage with faded curtains, a trophy case of meaningless awards."""
import math
import os
import random
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403

TILE = 8.0
MINT = "#a9c2b5"
WOOD = "#7a5a3e"
CURTAIN = "#8f3f3a"


@asset("clubhouse_wall", 1000, yaw=0, pitch=0, crop_x_m=TILE)
def _():
    paint_m = paint(MINT, grime="#94ad9f", streaks=0.06, scale=0.8, seed=1, rust_color="#7d8f84")
    panel = paint(WOOD, grime="#5e4530", scale=3, seed=2)
    trim = paint("#e0d6bc", grime="#b2a68a", seed=3)
    width = TILE * 3
    box("wall", (width, 0.2, 4.6), (0, 0.1, 2.3), paint_m)
    box("wainscot", (width, 0.12, 1.3), (0, -0.02, 0.65), panel)
    for k in range(int(width / 0.4)):
        box(f"groove{k}", (0.025, 0.02, 1.25), (-width / 2 + k * 0.4, -0.09, 0.65), flat("#4f3a28", shadow=0.8))
    box("chair_rail", (width, 0.16, 0.1), (0, -0.06, 1.33), trim)
    box("crown", (width, 0.25, 0.22), (0, -0.05, 4.5), trim)
    for k in range(-4, 5):
        x = k * TILE / 2
        # Window with venetian blinds, every half tile; one blind hangs crooked.
        box(f"wf{k}", (1.7, 0.08, 1.9), (x, -0.04, 2.65), trim)
        box(f"wg{k}", (1.5, 0.06, 1.7), (x, -0.06, 2.65), glow("#d9c49a", 0.9))
        tilt = math.radians(9) if k % 3 == 0 else 0
        for b in range(14):
            box(f"blind{k}_{b}", (1.48, 0.03, 0.07), (x, -0.1, 3.42 - b * 0.105 - (abs(tilt) * b * 0.04)),
                paint("#e6dcc4", grime="#c4b99c", scale=6, seed=b), rot=(0, tilt * (b / 14), 0))
        box(f"sill{k}", (1.9, 0.2, 0.08), (x, -0.12, 1.66), trim)
    for k in range(-2, 3):
        x = k * TILE + TILE / 4
        # The rules board: rows of identical notices pinned in a perfect grid.
        box(f"board{k}", (1.4, 0.06, 1.0), (x, -0.1, 2.7), paint("#6b5440", scale=5, seed=10 + k))
        for r in range(3):
            for c in range(4):
                box(f"rule{k}{r}{c}", (0.26, 0.02, 0.24), (x - 0.48 + c * 0.32, -0.14, 3.0 - r * 0.3),
                    flat("#e2d8be", shadow=0.85))
                box(f"tick{k}{r}{c}", (0.05, 0.02, 0.05), (x - 0.56 + c * 0.32, -0.15, 3.07 - r * 0.3), flat("#9a3f24"))
        # A framed portrait shape of Prim: a tall oval on a dark ground.
        x2 = k * TILE - TILE / 4
        box(f"frame{k}", (0.8, 0.06, 1.05), (x2, -0.1, 2.8), paint(BRASS, rust=0.2, seed=20 + k), bevel=0.02)
        box(f"canvas{k}", (0.66, 0.06, 0.9), (x2, -0.13, 2.8), flat("#3a3f3c"))
        C.sphere(f"sitter{k}", 0.22, (x2, -0.17, 2.85), flat("#9aa3a3"), scale=(0.8, 0.1, 1.2))
    box("skirting", (width, 0.14, 0.14), (0, -0.1, 0.07), panel)


@asset("stage_curtain", 1000, yaw=0, pitch=4)
def _():
    velvet = paint(CURTAIN, grime="#6b2e2a", streaks=0.0, scale=2, seed=1)
    velvet_dark = flat("#5e2624", shadow=0.7)
    trim = paint(BRASS, rust=0.3, seed=2)
    wood = paint(WOOD, grime="#5e4530", scale=3, seed=3)
    # Stage platform and front.
    box("stage", (8.0, 2.5, 0.9), (0, 0.6, 0.45), wood, bevel=0.02)
    for k in range(16):
        box(f"plank{k}", (0.02, 0.02, 0.86), (-4 + k * 0.5, -0.66, 0.45), flat("#4f3a28", shadow=0.8))
    for i in range(4):
        box(f"step{i}", (1.2, 0.35, 0.22 * (i + 1)), (4.5, -0.2 + i * 0.35, 0.11 * (i + 1)), wood)
    # Proscenium and curtains: folds as a row of half-cylinders, drawn back to the sides.
    box("arch_top", (8.6, 0.4, 0.9), (0, 0.4, 5.0), velvet)
    for k in range(18):
        x = -4.0 + k * 0.47
        C.cyl(f"valance{k}", 0.24, 0.9, (x, 0.18, 4.55), velvet if k % 2 else velvet_dark)
    for side in (-1, 1):
        for k in range(7):
            x = side * (3.2 + k * 0.22)
            cyl(f"fold{side}{k}", 0.16, 4.1, (x, 0.3, 2.95), velvet if k % 2 else velvet_dark, verts=10)
        cyl(f"tie{side}", 0.05, 0.9, (side * 3.8, 0.1, 2.2), trim, rot=(0, math.radians(90), 0))
    box("backdrop", (6.2, 0.1, 4.0), (0, 1.6, 2.9), flat("#3a2a28", shadow=0.85))
    # Bunting across the top, and the lectern with the gavel.
    for k in range(13):
        slab(f"flag{k}", [(-0.15, 0), (0.15, 0), (0, -0.3)], 0.02, -0.05,
             flat(("#c9a23a", "#e6dcc4", "#5f8a9a")[k % 3])).location = (-3.0 + k * 0.5, 0, 4.3 - 0.12 * math.sin(k / 12 * math.pi))
    box("lectern", (0.7, 0.5, 1.15), (-1.6, 0.0, 1.47), wood, bevel=0.02)
    box("lectern_top", (0.8, 0.6, 0.06), (-1.6, -0.05, 2.08), wood, rot=(math.radians(15), 0, 0))
    cyl("gavel_head", 0.06, 0.22, (-1.45, -0.15, 2.18), paint("#4f3a28", seed=4), rot=(0, math.radians(90), 0))
    cyl("gavel_handle", 0.018, 0.3, (-1.6, -0.2, 2.14), paint("#6b5440", seed=5), rot=(0, math.radians(90), math.radians(40)))
    box("mic_stand", (0.03, 0.03, 0.4), (-1.75, -0.2, 2.3), flat("#3a3a36"))
    C.sphere("mic", 0.05, (-1.75, -0.22, 2.52), flat("#5a5e5c"))


@asset("folding_chairs", 640, yaw=16, pitch=10)
def _():
    """Two short rows of identical folding chairs, precisely aligned; one fallen."""
    seat_m = paint("#8c9290", rust=0.35, seed=1)
    leg_m = paint("#6d706b", rust=0.4, seed=2)

    def chair(x, y, fallen=False):
        parts = []
        parts.append(box("seat", (0.42, 0.42, 0.04), (x, y, 0.46), seat_m))
        parts.append(box("back", (0.42, 0.03, 0.32), (x, y + 0.2, 0.8), seat_m))
        for sx in (-0.19, 0.19):
            parts.append(box("fleg", (0.025, 0.025, 0.5), (sx + x, y - 0.17, 0.24), leg_m, rot=(math.radians(-8), 0, 0)))
            parts.append(box("bleg", (0.025, 0.025, 0.95), (sx + x, y + 0.2, 0.47), leg_m, rot=(math.radians(8), 0, 0)))
        if fallen:
            pivot = box("pivot", (0.01, 0.01, 0.01), (x, y, 0), None)
            pivot.hide_render = True
            for p in parts:
                C.parent(p, pivot)
            pivot.rotation_euler = (math.radians(-80), 0, math.radians(25))
            pivot.location.z = 0.22
    for row, y in enumerate((0.0, 0.8)):
        for c in range(5):
            chair(-1.6 + c * 0.6 + row * 0.1, y, fallen=(row == 0 and c == 3))
    box("clipboard", (0.25, 0.32, 0.02), (-1.0, 0.0, 0.49), paint("#8a6a48", seed=3), rot=(0, 0, 0.3))


@asset("trophy_case", 700, yaw=12, pitch=6)
def _():
    wood = paint(WOOD, grime="#5e4530", scale=3, seed=1)
    glass = flat("#3a4448", shadow=0.85)
    gold = paint("#c9a23a", grime="#8f7228", rust=0.15, seed=2)
    # A hollow carcass: a solid box would bury the trophies inside it.
    box("back", (1.8, 0.06, 2.0), (0, 0.27, 1.0), paint("#5e4530", scale=4, seed=6))
    for x in (-0.87, 0.87):
        box(f"side{x}", (0.06, 0.5, 2.0), (x, 0.05, 1.0), wood)
    box("top", (1.86, 0.56, 0.08), (0, 0.05, 1.98), wood, bevel=0.01)
    box("plinth", (1.86, 0.56, 0.32), (0, 0.05, 0.16), wood, bevel=0.01)
    rnd = random.Random(3)
    for r, z in enumerate((0.55, 1.1, 1.6)):
        box(f"shelf{r}", (1.6, 0.4, 0.04), (0, -0.05, z - 0.12), paint("#e6dcc4", seed=4 + r))
        for c in range(4):
            x = -0.6 + c * 0.4
            kind = rnd.random()
            if kind < 0.5:   # cup
                cyl(f"base{r}{c}", 0.06, 0.06, (x, -0.1, z - 0.07), flat("#3a2a20"))
                cyl(f"stem{r}{c}", 0.015, 0.12, (x, -0.1, z + 0.02), gold)
                C.sphere(f"cup{r}{c}", 0.07, (x, -0.1, z + 0.13), gold, scale=(1, 1, 1.1))
            elif kind < 0.8:   # plaque
                box(f"plaque{r}{c}", (0.2, 0.04, 0.26), (x, -0.12, z + 0.04), wood)
                box(f"plate{r}{c}", (0.14, 0.02, 0.06), (x, -0.15, z + 0.02), gold)
            else:   # ribbon rosette
                C.sphere(f"rosette{r}{c}", 0.07, (x, -0.13, z + 0.06), flat("#3a5a8c"), scale=(1, 0.3, 1))
                box(f"tails{r}{c}", (0.06, 0.02, 0.14), (x, -0.13, z - 0.04), flat("#3a5a8c"))
    # Glass can't be seen through on a paper cutout, so the doors are just frames,
    # with a pale glint where the glass would catch the light.
    for x in (-0.45, 0.45):
        for zz in (0.37, 1.93):
            box(f"door_rail{x}{zz}", (0.86, 0.05, 0.05), (x, -0.25, zz), wood)
        for xx in (x - 0.42, x + 0.42):
            box(f"door_stile{x}{xx}", (0.05, 0.05, 1.6), (xx, -0.25, 1.15), wood)
        box(f"glint{x}", (0.05, 0.02, 0.5), (x + 0.25, -0.27, 1.6), flat("#d9e2e4", shadow=0.9), rot=(0, 0.5, 0))
    box("handle", (0.03, 0.04, 0.12), (0.02, -0.28, 1.15), gold)
