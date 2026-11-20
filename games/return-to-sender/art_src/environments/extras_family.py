"""Props the story asked for: a stranded cable car, a crossing signal, a ledger."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403


@asset("cable_car", 700, yaw=14, pitch=6)
def _():
    shell = paint("#b0574a", grime="#7a3d33", rust=0.5, streaks=0.4, scale=1.6, seed=1)
    cream = paint("#d9cfb5", grime="#a8997c", rust=0.3, seed=2)
    dark = flat(GLASS, shadow=0.85)
    steel = paint("#6d706b", rust=0.5, seed=3)
    box("cabin", (2.6, 1.8, 1.9), (0, 0, 1.35), shell, bevel=0.25)
    box("belt", (2.62, 1.82, 0.35), (0, 0, 1.05), cream, bevel=0.1)
    box("roof", (2.2, 1.5, 0.25), (0, 0, 2.35), cream, bevel=0.1)
    windows(-1.0, 1.0, 1.55, 2.0, -0.92, 1, 3, glass=dark, frame=cream, broken=0.6, seed=4, w=0.5, h=0.4)
    box("door", (0.6, 0.05, 1.1), (0.95, -0.92, 1.0), paint("#8f4538", rust=0.4, seed=5))
    # Hanger arm and the grip on a sagging cable, cut off at both ends.
    cyl("hanger", 0.07, 1.6, (0, 0, 3.2), steel)
    box("grip", (0.5, 0.3, 0.3), (0, 0, 4.0), steel, bevel=0.05)
    cyl("cable", 0.035, 9.0, (0, 0, 4.1), flat("#2a2826"), rot=(0, math.radians(84), 0), verts=6)
    rust_streak(-0.7, -0.93, 1.9, 0.9)
    rust_streak(0.4, -0.93, 1.85, 0.6)
    moss(-0.4, -0.2, 2.5, 0.35, seed=6)


@asset("walk_signal", 512, yaw=12, pitch=4)
def _():
    pole = paint("#6b6f5a", rust=0.5, streaks=0.5, seed=1)
    housing = paint("#c9a23a", grime="#8f7228", rust=0.35, seed=2)
    cyl("pole", 0.07, 2.6, (0, 0, 1.3), pole)
    cyl("base", 0.16, 0.2, (0, 0, 0.1), pole)
    box("box", (0.42, 0.32, 0.8), (0, -0.12, 2.25), housing, bevel=0.04)
    for z, lit, col in ((2.45, False, "#5a2a1a"), (2.05, True, "#e8e0cc")):
        box("visor", (0.36, 0.14, 0.05), (0, -0.33, z + 0.17), housing)
        box("lens", (0.3, 0.05, 0.3), (0, -0.29, z), glow("#e8e0cc", 1.6) if lit else flat(col, shadow=0.8))
    # The walking figure on the lit lens, in slabs (no text).
    fig = flat("#3a3a36", shadow=0.9)
    C.sphere("head", 0.03, (0, -0.33, 2.15), fig)
    box("torso", (0.04, 0.02, 0.1), (0, -0.33, 2.07), fig)
    box("leg_a", (0.03, 0.02, 0.1), (-0.025, -0.33, 1.98), fig, rot=(0, 0.4, 0))
    box("leg_b", (0.03, 0.02, 0.1), (0.025, -0.33, 1.98), fig, rot=(0, -0.4, 0))
    box("button", (0.14, 0.1, 0.2), (0, -0.08, 1.15), housing, bevel=0.02)
    C.sphere("button_dot", 0.035, (0, -0.14, 1.15), flat("#3a3a36"))


@asset("ledger", 420, yaw=18, pitch=14)
def _():
    """A small slanted lectern with an open ledger on it, about desk height."""
    wood = paint("#7a5a3e", grime="#523b28", rust=0.0, scale=4, seed=1)
    paper = paint("#e2d8be", grime="#b8a988", scale=9, seed=2)
    ink = flat("#3a3a3a", shadow=0.9)
    cover = paint("#6b2d24", grime="#4a1f19", scale=5, seed=3)
    box("post", (0.12, 0.12, 0.9), (0, 0.05, 0.45), wood)
    box("foot", (0.5, 0.4, 0.06), (0, 0.05, 0.03), wood, bevel=0.01)
    # The slanted top and the open book, built flat then tipped toward the viewer.
    pivot = box("pivot", (0.01, 0.01, 0.01), (0, 0, 0), None)
    pivot.hide_render = True
    parts = [box("top", (0.6, 0.45, 0.04), (0, 0, 0), wood, bevel=0.01),
             box("lip", (0.6, 0.04, 0.07), (0, -0.23, 0.04), wood),
             box("cover", (0.52, 0.38, 0.025), (0, 0, 0.032), cover)]
    for sx in (-1, 1):
        parts.append(box(f"page{sx}", (0.23, 0.34, 0.02), (sx * 0.12, 0, 0.05), paper, rot=(0, sx * math.radians(-4), 0)))
        for k in range(8):
            parts.append(box(f"line{sx}{k}", (0.17 - (k % 3) * 0.03, 0.006, 0.004),
                             (sx * 0.12, 0.13 - k * 0.036, 0.063), ink))
    parts.append(box("ribbon", (0.02, 0.12, 0.005), (0.0, -0.2, 0.06), flat("#9a3f24")))
    for part in parts:
        C.parent(part, pivot)
    pivot.location = (0, 0, 0.95)
    pivot.rotation_euler = (math.radians(28), 0, 0)
    cyl("pencil", 0.01, 0.2, (0.2, -0.27, 0.9), flat(BRASS), rot=(0, math.radians(90), math.radians(10)), verts=6)
