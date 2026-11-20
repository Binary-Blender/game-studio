"""Two mowers from the same factory. `lawnbot_npc`: a friendly green lawn bot in a
sun hat with a daisy. `lawn_bot`: a red one that never stopped mowing, blade out.

    render.sh mowers        # renders both
"""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, torus, tube  # noqa: E402


def mower(paint, paint_lo, friendly):
    rig.begin(seed=59 if friendly else 61)
    root = pivot("root", (0, 0, 0))
    wheels = []
    for x, r in ((-0.32, 0.2), (0.34, 0.11)):
        for y in (-0.3, 0.3):
            w = pivot("wheel", (x, y, r), root)
            cyl("tire", r, 0.12, (x, y, r), M("#232322"), w, rot=(math.pi / 2, 0, 0))
            cyl("rim", r * 0.55, 0.13, (x, y, r), M("#d0d4d6" if friendly else "#8d9396"), w, rot=(math.pi / 2, 0, 0))
            box("rim_bar", (r * 0.9, 0.135, 0.03), (x, y, r), M("#4a4d4b"), w)
            wheels.append(w)
    body = pivot("body", (0, 0, 0.2), root)
    deck = box("deck", (0.95, 0.55, 0.18), (0, 0, 0.27), M(paint), body, bevel=0.06)
    box("skirt", (0.9, 0.58, 0.05), (0, 0, 0.17), M(paint_lo), body, bevel=0.02)
    hood = sphere("hood", 0.28, (0.2, 0, 0.42), M(paint), body, scale=(1.1, 0.85, 0.6))
    box("engine", (0.3, 0.38, 0.22), (-0.15, 0, 0.47), M(paint_lo), body, bevel=0.05)
    cyl("stack", 0.03, 0.18, (-0.22, 0.12, 0.66), M("#3a3a38"), body)
    puff = sphere("puff", 0.06, (-0.24, 0.12, 0.8), M("#a9a59c", shadow=0.8), body)
    rig.weather(deck, body, faces=("-Y",), rust=3 if friendly else 5, base=paint, scuffs=0,
                scale=0.6)
    eyes, lids = [], []
    for y in (-0.12, 0.12):
        cyl("lamp_rim", 0.065, 0.04, (0.48, y, 0.45), M("#d0d4d6"), body, rot=(0, math.pi / 2 - 0.3, 0))
        eyes.append(sphere("eye", 0.05, (0.49, y, 0.46), G("#ffe2a0" if friendly else "#ff3a2a", 3.0), body,
                           scale=(0.5, 1, 1)))
        lid = pivot("lid", (0.5, y, 0.5), body)
        tilt = 0.0 if friendly else (0.45 if y < 0 else -0.45)       # angry brows on the red one
        box("brow", (0.04, 0.12, 0.03), (0.51, y, 0.52 if friendly else 0.51), M(paint_lo), lid, rot=(tilt, 0, 0))
        lids.append(lid)
    grille = box("grille", (0.03, 0.22, 0.06), (0.52, 0, 0.32), M("#2a2a28"), body, bevel=0.01)
    extra = {}
    if friendly:
        box("smile_l", (0.035, 0.08, 0.015), (0.535, -0.05, 0.33), M("#d0d4d6"), body, rot=(-0.4, 0, 0))
        box("smile_r", (0.035, 0.08, 0.015), (0.535, 0.05, 0.33), M("#d0d4d6"), body, rot=(0.4, 0, 0))
        hat = pivot("hat", (0.05, 0, 0.6), body)
        cyl("brim", 0.3, 0.025, (0.05, 0, 0.62), M("#e0c070"), hat)
        sphere("crown", 0.15, (0.05, 0, 0.66), M("#e0c070"), hat, scale=(1, 1, 0.7))
        cyl("hat_band", 0.152, 0.04, (0.05, 0, 0.67), M("#c8423a"), hat)
        for k in range(6):
            a = k * math.pi / 3
            sphere("petal", 0.022, (0.12 + 0.03 * math.cos(a), -0.15, 0.72 + 0.03 * math.sin(a)), M(
                "#f6f3ea", shadow=0.8), hat, scale=(1, 0.4, 1))
        sphere("daisy", 0.018, (0.12, -0.16, 0.72), M("#f2c94c"), hat)
        sphere("bag", 0.2, (-0.55, 0, 0.42), M("#b4a77a"), body, scale=(0.8, 1, 0.9))
        rig.daisy("logo", (-0.05, -0.279, 0.27), 0.05, M("#f3efe2"), M("#f2c94c"), body)
        extra["hat"] = hat
    else:
        blade_arm = pivot("blade_arm", (0.45, 0, 0.2), body)
        tube("boom", (0.4, 0, 0.24), (0.72, 0, 0.12), 0.035, M("#3a3a38"), blade_arm)
        tilt = pivot("blade_tilt", (0.78, 0, 0.1), blade_arm)
        blade = pivot("blade", (0.78, 0, 0.1), tilt)
        cyl("blade_disc", 0.2, 0.02, (0.78, 0, 0.1), M("#c9cdd0"), blade, verts=32)
        for k in range(10):
            a = k * 2 * math.pi / 10
            rig.prism("tooth", [(0, 0), (0.06, 0.0), (0.0, 0.05)], 0.02, (0.78 + 0.2 * math.cos(a), 0.2 * math.sin(a), 0.1),
                      M("#9aa0a3"), blade, plane="XY", rot=(0, 0, a))
        cyl("hub", 0.05, 0.05, (0.78, 0, 0.12), M("#b8322a"), blade)
        rig.hazard("stripe", (0.6, 0.05), (0.0, -0.278, 0.28), body, n=6)
        for k in range(5):
            sphere("clipping", 0.02, (0.3 + 0.1 * k, -0.2 + 0.1 * k, 0.5 + 0.05 * (k % 2)), M("#6fa043"), body,
                   scale=(1.5, 0.5, 0.5))
        extra["blade"] = blade
        tilt.rotation_euler.x = 0.85          # tipped toward the camera so it reads as a saw
        extra["blade_arm"] = blade_arm
    return root, body, wheels, eyes, lids, puff, extra


L = rig.keys


def anims(root, body, wheels, eyes, lids, puff, extra, friendly):
    def idle(i, n):
        t = rig.phase(i, n)
        body.location.z += 0.01 * math.sin(4 * t if not friendly else t)
        puff.location.z += 0.04 * i
        if "blade" in extra:
            extra["blade"].rotation_euler.z = i * 0.9
        if friendly and i == 3:
            for e in eyes:
                e.scale = (0.5, 1, 0.2)

    def walk(i, n):
        t = rig.phase(i, n)
        for w in wheels:
            w.rotation_euler.y = i * math.pi / 4
        body.location.z += 0.012 * abs(math.sin(2 * t))
        body.rotation_euler.y = 0.04 if not friendly else 0.0
        puff.location.x -= 0.03 * i
        puff.location.z += 0.03 * i
        if "blade" in extra:
            extra["blade"].rotation_euler.z = i * 0.9

    def talk(i, n):
        idle(i, n)
        body.location.z += 0.02 * (i % 2)
        extra["hat"].rotation_euler.y = -0.12 * (i % 2)

    def attack(i, n):
        t = i / (n - 1)
        root.location.x = L(t, [(0, 0), (0.3, -0.1), (0.6, 0.4), (1, 0.15)])
        body.rotation_euler.y = L(t, [(0, 0), (0.3, -0.12), (0.6, 0.15), (1, 0.03)])
        extra["blade_arm"].rotation_euler.y = L(t, [(0, 0), (0.3, -0.3), (0.6, 0.25), (1, 0)])
        extra["blade"].rotation_euler.z = i * 1.3
        for w in wheels:
            w.rotation_euler.y = root.location.x / 0.2

    def hurt(i, n):
        k = 1.0 if i == 0 else 0.5
        body.rotation_euler.y = -0.2 * k
        root.location.x = -0.08 * k
        for e in eyes:
            e.scale = (0.5, 1, 0.3)

    def ko(i, n):
        body.rotation_euler.x = 0.5
        body.location.z -= 0.08
        for e in eyes:
            e.scale = (0.1, 0.1, 0.1)
        extra["blade_arm"].rotation_euler.y = 0.5

    if friendly:
        return [("idle", 6, idle), ("walk", 8, walk), ("talk", 2, talk)]
    return [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack), ("hurt", 2, hurt), ("ko", 1, ko)]


parts = mower("#5aa04a", "#47843a", True)
rig.render_character("lawnbot_npc", anims(*parts, True), fps=10,
                     portrait=lambda o: o.name not in ("tire", "rim", "rim_bar", "skirt", "bag", "ground_marker"),
                     portrait_yaw=45)
parts = mower("#b8322a", "#8e2620", False)
rig.render_character("lawn_bot", anims(*parts, False), fps=12)
