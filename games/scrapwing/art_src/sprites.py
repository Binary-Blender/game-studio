"""Renders Scrapwing's sprites into art/sprites/ and writes art/sprites/manifest.json.

    B=/mnt/z/game-studio/tools/.blender/5.2.4/blender.exe
    flock /tmp/binary-blender-gpu.lock $B -b --factory-startup \
        -P 'Z:\\game-studio\\games\\scrapwing\\art_src\\sprites.py' -- [ids...]

Every model is seen from straight above (art_src/kit.py). The player's ship faces up the
screen (+Y) and has five banking frames; enemies face down (-Y), the way they fly; guns
that turn (turret_gun, crawler_gun, hulk_cannon) point down too, and the game turns them
toward the player. The boat faces right; the game flips it. Sizes are in Blender units
(10 playfield units each).
"""

import json
import math
import os
import sys

import bpy

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
import kit  # noqa: E402
from kit import box, cylinder, mat, mirror_x, rod, slab, sphere, text  # noqa: E402

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.join(HERE, "..", "art", "sprites")

# Palette.
ORANGE = "#e0812f"
CREAM = "#efe2c4"
DARK = "#30353b"
STEEL = "#6a7078"
GUNMETAL = "#4a5058"
RUST = "#8a4b2a"
HAZARD = "#d8a530"
OLIVE = "#5d6247"


def glow(hex_colour, strength=6.0):
    return mat(hex_colour, emit=strength)


def paint(hex_colour, grime=0.35):
    return mat(hex_colour, rough=0.5, metal=0.25, grime=grime, scale=3.0)


def metal(hex_colour, grime=0.45):
    return mat(hex_colour, rough=0.45, metal=0.7, grime=grime, scale=5.0)


# --- the player's ship -------------------------------------------------------------------

def player():
    body = paint(ORANGE, 0.15)
    cream = paint(CREAM, 0.1)
    dark = metal(DARK, 0.2)
    # Fuselage: a long nose to a broad tail.
    slab(mirror_x([(0, 3.1), (0.45, 2.4), (0.62, 0.6), (0.7, -1.6), (0.5, -2.5), (0, -2.6)]), 0.0, 0.7, body, 0.12)
    slab(mirror_x([(0, 2.2), (0.3, 1.6), (0.38, -0.8), (0, -1.0)]), 0.7, 0.95, cream, 0.08)
    # Canopy.
    sphere(0.32, (0, 1.2, 0.85), mat("#7fd4ff", rough=0.08, metal=0.2, emit=0.6), scale=(1.0, 2.0, 0.7))
    # Swept wings, cream on top with orange tips and dark leading edges.
    for side in (1, -1):
        wing = [(0.55 * side, 0.6), (3.0 * side, -1.0), (3.1 * side, -1.6), (0.6 * side, -1.3)]
        if side < 0:
            wing = list(reversed(wing))
        slab(wing, 0.15, 0.45, cream, 0.08)
        tip = [(2.4 * side, -0.62), (3.0 * side, -1.0), (3.1 * side, -1.6), (2.5 * side, -1.5)]
        if side < 0:
            tip = list(reversed(tip))
        slab(tip, 0.45, 0.5, body, 0.03)
        # Wingtip guns and the engine nacelles.
        rod((2.75 * side, -1.2, 0.5), (2.75 * side, 0.4, 0.5), 0.09, dark)
        cylinder(0.34, 2.2, (1.0 * side, -1.4, 0.55), metal("#5a6068", 0.2), axis="Y")
        cylinder(0.26, 0.2, (1.0 * side, -2.55, 0.55), glow("#ffb347", 9.0), axis="Y")
        box((0.15, 1.6, 0.12), (0.35 * side, -0.4, 0.95), paint(DARK, 0.0), 0.02)
    # Tail fins.
    for side in (1, -1):
        fin = [(0.3 * side, -1.4), (1.1 * side, -2.4), (1.0 * side, -2.7), (0.35 * side, -2.4)]
        if side < 0:
            fin = list(reversed(fin))
        slab(fin, 0.7, 1.05, body, 0.04)


# --- enemies (facing down the screen, -Y) --------------------------------------------------

def gnat():
    hull = paint("#7b8087", 0.5)
    dark = metal(DARK)
    slab(mirror_x([(0, -1.4), (0.45, -0.9), (0.5, 0.8), (0, 1.1)]), 0, 0.55, hull, 0.08)
    for side in (1, -1):
        wing = [(0.4 * side, 0.1), (1.6 * side, -0.9), (1.55 * side, -0.5), (0.45 * side, 0.6)]
        if side > 0:
            wing = list(reversed(wing))
        slab(wing, 0.1, 0.3, paint(HAZARD, 0.4), 0.05)
        cylinder(0.2, 0.9, (0.55 * side, 0.6, 0.3), dark, axis="Y")
    sphere(0.22, (0, -0.85, 0.5), glow("#ff3b30", 8.0))


def kite():
    hull = paint("#565c63", 0.5)
    slab(mirror_x([(0, -1.8), (1.7, 0.9), (1.4, 1.2), (0, 0.7)]), 0, 0.35, hull, 0.06)
    slab(mirror_x([(0, -1.2), (0.35, -0.3), (0.3, 0.8), (0, 0.9)]), 0.35, 0.7, paint("#8e949b", 0.3), 0.06)
    for side in (1, -1):
        slab([(1.25 * side, 0.6), (1.55 * side, 0.95), (1.4 * side, 1.15), (1.1 * side, 0.85)], 0.35, 0.4, paint(HAZARD, 0.2), 0.02)
        cylinder(0.16, 0.3, (0.5 * side, 0.95, 0.25), glow("#ff8a3d", 6.0), axis="Y")
    sphere(0.2, (0, -0.9, 0.62), glow("#ff3b30", 8.0))


def hornet():
    hull = paint(OLIVE, 0.55)
    dark = metal(DARK)
    slab(mirror_x([(0, -2.6), (1.0, -2.0), (1.4, 0.5), (1.0, 2.2), (0, 2.5)]), 0, 1.0, hull, 0.15)
    slab(mirror_x([(0, -1.6), (0.6, -1.2), (0.7, 1.2), (0, 1.5)]), 1.0, 1.3, paint("#80866a", 0.3), 0.08)
    for side in (1, -1):
        # Engine pods with spinning rotors (a blurred disc).
        cylinder(0.75, 1.0, (2.3 * side, 0.2, 0.3), dark)
        cylinder(1.6, 0.04, (2.3 * side, 0.2, 1.36), mat("#b9bec4", rough=0.6, alpha=0.28), segments=32)
        for k in range(3):
            a = k * math.pi / 3 + 0.4
            rod((2.3 * side - 1.5 * math.cos(a), 0.2 - 1.5 * math.sin(a), 1.38), (2.3 * side + 1.5 * math.cos(a), 0.2 + 1.5 * math.sin(a), 1.38), 0.08, mat("#3a3f45", rough=0.6, alpha=0.5))
        rod((0.9 * side, 0.2, 0.7), (1.8 * side, 0.2, 0.7), 0.2, dark)
        box((0.5, 0.5, 0.25), (2.3 * side, 0.2, 1.38), paint(HAZARD, 0.2), 0.04)
    # The chin gun: three barrels pointing down the screen.
    for dx in (-0.25, 0, 0.25):
        rod((dx, -2.2, 0.6), (dx, -3.3, 0.6), 0.1, dark)
    sphere(0.25, (0, -1.9, 1.2), glow("#ff3b30", 7.0))


def carrier():
    hull = paint("#6b6f73", 0.5)
    slab(mirror_x([(0, -4.4), (1.3, -3.8), (1.6, 3.4), (1.0, 4.4), (0, 4.5)]), 0, 1.0, hull, 0.15)
    # The cargo: a crate strapped on top, glowing at the seams (the power-up inside).
    box((2.0, 2.6, 0.9), (0, 0.3, 1.0), paint("#c9c2b0", 0.4), 0.1)
    for y in (-0.6, 0.3, 1.2):
        box((2.1, 0.18, 0.95), (0, y, 1.0), paint(HAZARD, 0.2), 0.03)
    box((0.3, 2.7, 0.05), (0, 0.3, 1.92), glow("#ffe9a6", 3.0), 0.0)
    for side in (1, -1):
        for y in (-2.4, 2.6):
            cylinder(0.55, 1.6, (2.1 * side, y, 0.5), metal(GUNMETAL), axis="Y")
            cylinder(0.4, 0.15, (2.1 * side, y + 0.85, 0.5), glow("#ffb347", 7.0), axis="Y")
            rod((1.4 * side, y, 0.6), (1.8 * side, y, 0.6), 0.15, metal(DARK))
    sphere(0.3, (0, -3.8, 0.95), glow("#ff3b30", 6.0))


def turret_base():
    concrete = mat("#7d7a72", rough=0.85, grime=0.5, scale=2.0)
    ring = [(2.2 * math.cos(a), 2.2 * math.sin(a)) for a in [i * math.tau / 8 + math.pi / 8 for i in range(8)]]
    slab(ring, 0, 0.5, concrete, 0.12)
    cylinder(1.5, 0.3, (0, 0, 0.5), metal(GUNMETAL))
    for a in range(8):
        ang = a * math.tau / 8
        cylinder(0.12, 0.15, (1.85 * math.cos(ang), 1.85 * math.sin(ang), 0.5), metal(STEEL, 0.2), segments=8)
    for side in (1, -1):
        box((0.5, 3.2, 0.06), (1.7 * side, 0, 0.5), paint(HAZARD, 0.3), 0.0, rot=0)


def turret_gun():
    housing = paint("#7a6a52", 0.5)
    slab([(1.1 * math.cos(a), 1.1 * math.sin(a)) for a in [i * math.tau / 10 for i in range(10)]], 0.8, 1.6, housing, 0.12)
    for dx in (-0.32, 0.32):
        rod((dx, -0.6, 1.2), (dx, -2.6, 1.2), 0.17, metal(DARK, 0.2))
        cylinder(0.22, 0.3, (dx, -2.55, 1.2), metal(DARK, 0.2), axis="Y")
    box((0.8, 0.6, 0.15), (0, 0.4, 1.6), metal(GUNMETAL), 0.04)
    sphere(0.15, (0, 0.2, 1.75), glow("#ff3b30", 6.0))


def crawler():
    hull = paint(RUST, 0.6)
    tread = metal("#2a2c2f", 0.3)
    for side in (1, -1):
        box((0.8, 4.2, 0.7), (1.35 * side, 0, 0), tread, 0.12)
        for k in range(9):
            box((0.85, 0.12, 0.05), (1.35 * side, -1.9 + k * 0.48, 0.7), metal("#4a4d52", 0.1), 0.0)
    slab(mirror_x([(0, -2.1), (1.0, -1.8), (1.0, 1.9), (0, 2.0)]), 0.3, 1.1, hull, 0.12)
    box((1.6, 0.6, 0.2), (0, 1.5, 1.1), paint(HAZARD, 0.3), 0.04)


def crawler_gun():
    cylinder(0.9, 0.5, (0, 0, 1.1), paint("#9a5a34", 0.5))
    rod((0, -0.5, 1.4), (0, -2.4, 1.4), 0.16, metal(DARK, 0.2))
    box((0.5, 0.4, 0.2), (0.2, 0.3, 1.6), metal(GUNMETAL), 0.04)


def boat():
    # Faces right (+X).
    hull = paint("#5a6670", 0.5)
    slab([(3.6, 0), (2.6, 1.2), (-3.0, 1.2), (-3.4, 0.8), (-3.4, -0.8), (-3.0, -1.2), (2.6, -1.2)], 0, 0.6, hull, 0.12)
    box((2.0, 1.6, 0.8), (-0.8, 0, 0.6), paint("#c9c2b0", 0.4), 0.08)
    box((1.4, 1.1, 0.5), (-0.8, 0, 1.4), paint("#a8a294", 0.3), 0.06)
    cylinder(0.5, 0.4, (1.6, 0, 0.6), metal(GUNMETAL))
    rod((1.6, 0, 0.9), (3.2, 0, 0.9), 0.12, metal(DARK, 0.2))
    rod((-0.8, 0, 1.9), (-0.8, 0, 2.6), 0.06, metal(STEEL))
    sphere(0.14, (-0.8, 0, 2.6), glow("#ff3b30", 8.0))
    box((0.3, 2.42, 0.08), (-2.6, 0, 0.6), paint(HAZARD, 0.2), 0.0)


def depot():
    concrete = mat("#77746c", rough=0.85, grime=0.5, scale=2.0)
    slab([(-2.6, -2.2), (2.6, -2.2), (2.6, 2.2), (-2.6, 2.2)], 0, 0.25, concrete, 0.08)
    for y in (-1.0, 1.0):
        tank = cylinder(0.85, 4.0, (0, y, 1.1), paint("#c4b89a", 0.5), axis="X")
        for x in (-1.5, 0, 1.5):
            cylinder(0.9, 0.12, (x, y, 1.1), metal(GUNMETAL, 0.3), axis="X")
    rod((-2.2, -1.0, 0.5), (-2.2, 1.0, 0.5), 0.12, metal(RUST))
    box((0.4, 4.0, 0.06), (2.3, 0, 0.25), paint(HAZARD, 0.3), 0.0)
    text("!", (2.3, 0, 0.32), 0.9, paint(DARK, 0.0), 0.02)


# --- the mid-boss and the boss ------------------------------------------------------------

def shrike():
    hull = paint("#5e6358", 0.6)
    plate = paint("#7d826f", 0.4)
    dark = metal(DARK)
    # A broad flying wing, nose down the screen.
    slab(mirror_x([(0, -6.5), (2.2, -5.0), (11.5, 0.5), (11.0, 2.0), (6.0, 2.4), (3.5, 4.5), (0, 4.8)]), 0, 1.0, hull, 0.2)
    slab(mirror_x([(0, -5.0), (1.8, -3.8), (2.4, 2.5), (0, 3.6)]), 1.0, 1.8, plate, 0.15)
    for side in (1, -1):
        for x in (4.5, 8.0):
            cylinder(0.9, 2.6, (x * side, 1.4, 0.9), dark, axis="Y")
            cylinder(0.65, 0.2, (x * side, 2.75, 0.9), glow("#ffb347", 8.0), axis="Y")
        box((2.6, 0.35, 0.08), (7.5 * side, -1.2, 1.0), paint(HAZARD, 0.2), 0.0, rot=0.55 * side)
        sphere(0.25, (10.8 * side, 1.0, 1.0), glow("#ff3b30", 8.0))
    # The belly turret (it fires the aimed fans) and the ring guns.
    cylinder(1.3, 0.7, (0, -3.0, 1.8), metal(GUNMETAL))
    for dx in (-0.5, 0, 0.5):
        rod((dx, -3.5, 2.2), (dx, -5.4, 2.2), 0.14, dark)
    cylinder(1.0, 0.4, (0, 1.2, 1.8), metal(STEEL))
    sphere(0.45, (0, 1.2, 2.2), glow("#ff3b30", 7.0))


def hulkbreaker():
    """The body; its claws and cannons are separate sprites (they break off)."""
    hull = paint("#55524c", 0.7)
    deck = paint("#7a7468", 0.5)
    dark = metal(DARK)
    rust = paint(RUST, 0.7)
    slab(mirror_x([(0, -9.0), (5.5, -7.5), (10.5, -3.0), (11.5, 2.5), (8.5, 7.5), (0, 9.0)]), 0, 1.5, hull, 0.3)
    slab(mirror_x([(0, -7.0), (4.5, -6.0), (8.5, -2.0), (9.0, 2.0), (6.5, 6.0), (0, 7.2)]), 1.5, 2.2, deck, 0.2)
    # Rusted plating and hazard bands.
    for k, (x, y) in enumerate([(-6, 3), (5, 4), (-3, -5), (6.5, -1.5)]):
        box((2.6, 1.8, 0.08), (x, y, 2.2), rust, 0.03, rot=0.3 * k)
    for side in (1, -1):
        box((0.5, 5.0, 0.1), (10.2 * side, 0, 1.5), paint(HAZARD, 0.3), 0.0, rot=0.18 * side)
        # Smokestacks at the back.
        cylinder(0.8, 2.2, (3.2 * side, 5.2, 2.2), paint("#3f3c38", 0.6))
        cylinder(0.55, 0.05, (3.2 * side, 5.2, 4.42), mat("#141210", rough=0.9))
        # Shoulder sockets for the claws.
        cylinder(1.4, 0.6, (11.0 * side, -4.4, 1.2), dark)
    # The core: an armoured eye in the middle.
    cylinder(2.6, 0.6, (0, -1.0, 2.2), metal(GUNMETAL, 0.3), segments=32)
    sphere(1.5, (0, -1.0, 2.8), glow("#ff3b30", 9.0), scale=(1, 1, 0.6))
    for a in range(6):
        ang = a * math.tau / 6
        box((0.5, 1.2, 0.5), (2.2 * math.cos(ang), -1.0 + 2.2 * math.sin(ang), 2.8), dark, 0.06, rot=ang)
    # Cannon mounts (the cannons are parts) and the bow ram.
    for side in (1, -1):
        cylinder(1.5, 0.3, (7.2 * side, 4.6, 2.2), dark)
    slab(mirror_x([(0, -9.6), (2.4, -8.4), (2.0, -7.6), (0, -8.2)]), 0.4, 1.4, metal(STEEL, 0.3), 0.08)


def hulk_claw():
    """The right claw (the game mirrors it for the left), pincers pointing down."""
    arm = paint("#6a655c", 0.6)
    dark = metal(DARK)
    rod((-3.0, 3.2, 1.0), (0.2, 0.4, 1.0), 0.75, arm)
    sphere(0.9, (-3.0, 3.2, 1.0), dark)
    sphere(0.8, (0.2, 0.4, 1.0), dark)
    slab([(-0.9, 0.6), (1.4, 0.6), (1.6, -1.8), (-1.1, -1.8)], 0.4, 1.6, paint("#7d7568", 0.5), 0.15)
    for side in (1, -1):
        slab([(0.4 * side, -1.6), (1.3 * side, -2.0), (0.9 * side, -4.0), (0.25 * side, -3.2)][::(-1 if side < 0 else 1)], 0.6, 1.3, metal(STEEL, 0.4), 0.08)
    box((2.4, 0.3, 0.1), (0.25, -0.2, 1.6), paint(HAZARD, 0.3), 0.0)
    for dx in (-0.35, 0.35):
        rod((dx, -1.0, 1.7), (dx, -2.6, 1.7), 0.12, dark)


def hulk_cannon():
    cylinder(1.6, 0.6, (0, 0, 2.2), paint("#6d6a62", 0.5))
    box((1.6, 1.4, 0.6), (0, 0.2, 2.8), paint("#5b5852", 0.5), 0.12)
    for dx in (-0.45, 0.45):
        rod((dx, -0.4, 3.1), (dx, -2.9, 3.1), 0.2, metal(DARK, 0.2))
    sphere(0.18, (0, 0.6, 3.45), glow("#ff3b30", 6.0))


# --- pick-ups ------------------------------------------------------------------------------

def _canister(letter=None, colour="#f2f2f2"):
    body = mat(colour, rough=0.35, metal=0.3)
    cylinder(0.9, 2.0, (0, 0, 0.9), body, axis="Y")
    for y in (-0.8, 0.8):
        cylinder(0.95, 0.3, (0, y, 0.9), metal("#9aa0a6", 0.1), axis="Y")
    if letter:
        text(letter, (0, 0, 1.85), 1.2, paint(DARK, 0.0), 0.05)
    else:
        box((0.25, 1.2, 0.1), (0, 0, 1.78), glow("#ffffff", 4.0), 0.0)


def pickup():
    _canister()


def pickup_darts():
    _canister("H", "#ffd27a")


def pickup_busters():
    _canister("G", "#ffd27a")


def pickup_bomb():
    body = paint("#3a3f45", 0.2)
    sphere(1.0, (0, 0, 1.0), body)
    box((0.4, 0.4, 0.5), (0, 0.9, 1.4), metal(STEEL, 0.1), 0.05)
    box((2.0, 0.3, 0.05), (0, -0.1, 1.95), paint(HAZARD, 0.0), 0.0)
    text("B", (0, -0.1, 2.0), 0.9, paint(CREAM, 0.0), 0.04)


def medal():
    gold = mat("#e8b84a", rough=0.25, metal=0.9)
    teeth = 12
    outline = []
    for i in range(teeth * 2):
        a = i * math.pi / teeth
        r = 1.15 if i % 2 == 0 else 0.95
        outline.append((r * math.cos(a), r * math.sin(a)))
    slab(outline, 0, 0.3, gold, 0.06)
    cylinder(0.6, 0.12, (0, 0, 0.3), mat("#ffd86b", rough=0.2, metal=0.9))
    cylinder(0.25, 0.14, (0, 0, 0.42), mat("#fff2c0", rough=0.2, metal=0.6, emit=1.5))


# --- rendering --------------------------------------------------------------------------------

# id: (builder, width, height in Blender units, frames)
SPRITES = {
    "player": (player, 7.4, 7.0, 5),
    "gnat": (gnat, 4.0, 3.6, 1),
    "kite": (kite, 4.2, 4.6, 1),
    "hornet": (hornet, 9.2, 7.6, 1),
    "carrier": (carrier, 6.6, 10.0, 1),
    "turret_base": (turret_base, 5.0, 5.0, 1),
    "turret_gun": (turret_gun, 5.6, 5.6, 1),
    "crawler": (crawler, 4.0, 4.8, 1),
    "crawler_gun": (crawler_gun, 5.2, 5.2, 1),
    "boat": (boat, 7.8, 3.2, 1),
    "depot": (depot, 5.8, 5.0, 1),
    "shrike": (shrike, 24.0, 13.4, 1),
    "hulkbreaker": (hulkbreaker, 26.0, 20.4, 1),
    "hulk_claw": (hulk_claw, 9.0, 9.0, 1),
    "hulk_cannon": (hulk_cannon, 6.4, 6.4, 1),
    "pickup": (pickup, 3.0, 3.0, 1),
    "pickup_darts": (pickup_darts, 3.0, 3.0, 1),
    "pickup_busters": (pickup_busters, 3.0, 3.0, 1),
    "pickup_bomb": (pickup_bomb, 3.0, 3.0, 1),
    "medal": (medal, 2.6, 2.6, 1),
}


def _join(paths, out):
    """Puts frames side by side in one strip."""
    images = [bpy.data.images.load(p) for p in paths]
    w, h = images[0].size
    strip = bpy.data.images.new("strip", w * len(images), h, alpha=True)
    import numpy as np
    canvas = np.zeros((h, w * len(images), 4), dtype=np.float32)
    for i, img in enumerate(images):
        px = np.empty(w * h * 4, dtype=np.float32)
        img.pixels.foreach_get(px)
        canvas[:, i * w:(i + 1) * w, :] = px.reshape(h, w, 4)
    strip.pixels.foreach_set(canvas.ravel())
    strip.filepath_raw = out
    strip.file_format = "PNG"
    strip.save()
    for p in paths:
        os.remove(p)


def build(sprite_id):
    builder, w, h, frames = SPRITES[sprite_id]
    kit.reset(samples=48)
    builder()
    root = kit.group()
    kit.frame(w, h)
    out = os.path.join(OUT, sprite_id + ".png")
    if frames == 1:
        kit.render(out)
        return
    paths = []
    for i in range(frames):
        # Banking: roll from left (-) to right (+); a ship banks into its turn.
        lean = (i / (frames - 1)) * 2 - 1
        root.rotation_euler = (0, math.radians(42 * lean), 0)
        path = os.path.join(OUT, f"{sprite_id}_{i}.png")
        kit.render(path)
        paths.append(path)
    _join(paths, out)


if __name__ == "__main__":
    os.makedirs(OUT, exist_ok=True)
    args = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    for sid in (args or list(SPRITES)):
        build(sid)
    manifest = {
        "_comment": "Made by art_src/sprites.py. Rendered at 1.5 px per playfield unit (scripts/art.gd); frames side by side.",
        "sprites": {sid: {"file": sid + ".png", "frames": frames} for sid, (_, _, _, frames) in SPRITES.items()},
    }
    with open(os.path.join(OUT, "manifest.json"), "w", newline="\n") as f:
        f.write(json.dumps(manifest, indent=2) + "\n")
