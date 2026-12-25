"""The convoy: a covered lorry and a flatbed with a generator on it. Wheels are their own object.

    blender --background --factory-startup --python assets/blender/build_convoy.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from parts import *  # noqa: F401,F403,E402


def cab_and_frame():
    p = [box((9.2, 0.9, 0.28), (-0.4, 0, 0.85), "Frame", 0.03)]
    p += [prism([(2.35, 0.75), (4.25, 0.75), (4.32, 1.5), (4.12, 2.85), (3.9, 3.0), (2.35, 3.0)], -1.2, 1.2, "HouseWhite", 0.1)]
    p += [prism([(4.2, 1.72), (4.33, 1.72), (4.15, 2.72), (4.03, 2.72)], -1.05, 1.05, "Glass", 0.01)]
    p += [prism([(3.05, 1.7), (4.0, 1.7), (3.88, 2.6), (3.05, 2.6)], s * 1.2 - 0.015, s * 1.2 + 0.015, "Glass", 0) for s in (-1, 1)]
    p += [box((0.1, 2.3, 0.4), (4.32, 0, 0.75), "PaintDark", 0.03), box((0.05, 1.7, 0.32), (4.34, 0, 1.25), "Trim", 0.01)]
    p += [box((0.05, 0.02, 0.9), (2.95, s * 1.215, 1.6), "Trim", 0, segs=1) for s in (-1, 1)]
    p += [box((0.06, 0.3, 0.17), (4.37, s * 0.88, 0.95), "Lamp", 0.01) for s in (-1, 1)] + [box((0.05, 0.25, 0.12), (-5.02, s * 0.85, 0.85), "TailLamp", 0.01) for s in (-1, 1)]
    p += [box((0.05, 0.16, 0.42), (4.0, s * 1.42, 2.1), "Trim", 0.02) for s in (-1, 1)] + [tube([(4.05, s * 1.2, 2.35), (4.0, s * 1.42, 2.3)], 0.02, "Trim", 5) for s in (-1, 1)]
    p += [box((0.3, 1.3, 0.12), (3.2, 0, 3.06), "Trim", 0.02), cyl(0.07, 0.12, (3.2, 0.45, 3.17), "Beacon", "Z", 12), cyl(0.07, 0.12, (3.2, -0.45, 3.17), "Beacon", "Z", 12)]
    p += [box((1.1, 0.5, 0.55), (0.9, s * 0.95, 0.75), "PaintDark", 0.04) for s in (-1, 1)]
    p += [cyl(0.09, 2.0, (x, 0, 0.5), "Frame") for x in (3.35, -2.4, -3.65)]
    return p


def lorry():
    p = cab_and_frame()
    p += [box((7.1, 2.45, 0.16), (-1.45, 0, 1.1), "Frame", 0.02), box((7.0, 2.42, 2.35), (-1.45, 0, 2.38), "HouseWhite", 0.05)]
    for s in (-1, 1):
        p += [box((0.05, 0.05, 2.3), (-4.8 + i * 0.84, s * 1.22, 2.38), "HouseWhite", 0, segs=1) for i in range(9)]
        p += [box((7.02, 0.02, 0.28), (-1.45, s * 1.245, 1.75), "Trim2", 0, segs=1), text("RELIEF", 0.7, (-1.4, s * 1.262, 2.62), "Trim2", 0.004, (math.pi / 2, 0, 0 if s < 0 else math.pi))]
    p += [box((0.04, 2.2, 2.2), (-4.98, 0, 2.35), "HouseWhite", 0.02), box((0.05, 0.05, 2.2), (-5.0, 0, 2.35), "Trim", 0, segs=1)]
    join("lorry", p)


def genny():
    p = cab_and_frame()
    p += [box((7.2, 2.5, 0.18), (-1.5, 0, 1.12), "Steel", 0.02), box((0.1, 2.5, 1.0), (2.05, 0, 1.65), "Steel", 0.02)]
    p += [box((5.0, 1.95, 0.25), (-1.6, 0, 1.35), "PaintDark", 0.02), box((5.0, 1.9, 1.75), (-1.6, 0, 2.3), "Paint", 0.06)]
    for s in (-1, 1):
        p += [box((0.06, 0.02, 1.0), (-3.7 + i * 0.16, s * 0.955, 2.3), "Trim", 0, segs=1) for i in range(9)]
        p += [box((0.95, 0.02, 1.3), (-1.6 + i * 1.08, s * 0.955, 2.25), "PaintDark", 0.01, segs=1) for i in range(3)]
        p += [tube([(x, s * 1.2, 1.2), (x, s * 0.98, 3.2), (x, 0, 3.22)], 0.025, "SignRed", 5) for x in (-3.4, 0.2)]
    p += [cyl(0.1, 0.5, (0.4, 0.4, 3.4), "Trim", "Z", 12), box((1.2, 1.5, 0.1), (-3.0, 0, 3.2), "Trim", 0.02), tube([(-4.4, 0, 3.0), (-4.4, 0, 3.5), (-3.9, 0, 3.5)], 0.03, "Steel", 5)]
    p += [cyl(0.42, 0.35, (-4.55, 0, 1.65), "Rubber", "X", 18, bevel=0.04)]
    join("genny", p)


def wheel():
    p = [cyl(0.5, 0.32, (0, 0, 0), "Rubber", verts=26, bevel=0.05), cyl(0.3, 0.34, (0, 0, 0), "Steel", verts=18, bevel=0.02), cyl(0.12, 0.4, (0, 0, 0), "PaintDark", verts=12, bevel=0.02)]
    p += [cyl(0.025, 0.37, (0.2 * math.cos(k * TAU / 8), 0, 0.2 * math.sin(k * TAU / 8)), "Trim", verts=6) for k in range(8)]
    join("wheel", p)


clear()
lorry()
genny()
wheel()
export("convoy")
