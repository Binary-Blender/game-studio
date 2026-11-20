"""Stray drone: an old news-camera quadcopter still filming nothing. One rotor
blade is gone, a cable dangles, the red recording light never turns off."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cyl, pivot, sphere, text, torus, tube  # noqa: E402

rig.begin(seed=23)
GREY, DARK = "#9aa0a3", "#2a2e31"
root = pivot("root", (0, 0, 0))
rig.ground_marker()
core = pivot("core", (0, 0, 0.9), root)

housing = box("housing", (0.36, 0.28, 0.22), (0, 0, 0.9), M(GREY), core, bevel=0.035)
box("top_plate", (0.3, 0.24, 0.04), (-0.02, 0, 1.03), M("#7d8487"), core, bevel=0.012)
rig.eye_emblem("logo", (-0.03, -0.143, 0.93), 0.1, M("#e8e2d6"), M("#b8432f"), core)
rig.weather(housing, core, faces=("-Y",), rust=2, base="#b4babc", scuffs=3, scale=0.6)
cyl("lens_barrel", 0.095, 0.16, (0.22, 0, 0.88), M(DARK), core, rot=(0, math.pi / 2, 0))
torus("lens_ring", 0.095, 0.014, (0.3, 0, 0.88), M("#5d6468"), core, rot=(0, math.pi / 2, 0))
sphere("lens_glass", 0.07, (0.29, 0, 0.88), M("#2f4a5c", shadow=0.4), core, scale=(0.5, 1, 1))
sphere("lens_glint", 0.018, (0.32, -0.03, 0.91), G("#cfe8ff", 2.0), core)
rec = sphere("rec", 0.018, (0.14, -0.145, 0.99), G("#ff2a1a", 4.0), core)
flash = sphere("flash", 0.18, (0.36, 0, 0.88), G("#fff6d8", 5.0), core)
flash.scale = (0, 0, 0)
tube("cable", (-0.1, 0.02, 0.8), (-0.14, 0.03, 0.6), 0.01, M("#1b1b1b"), core)
tube("cable2", (-0.14, 0.03, 0.6), (-0.08, 0.03, 0.5), 0.01, M("#1b1b1b"), core)
box("plug", (0.03, 0.03, 0.05), (-0.07, 0.03, 0.47), M("#c9a24f"), core)
tube("whip", (-0.12, 0.08, 1.04), (-0.2, 0.1, 1.24), 0.006, M("#b9c0c3"), core)
for k in range(2):
    box("skid", (0.32, 0.02, 0.02), (0, -0.1 + 0.2 * k, 0.74), M(DARK), core)
    tube("skid_leg", (0.06, -0.1 + 0.2 * k, 0.79), (0.04, -0.1 + 0.2 * k, 0.74), 0.01, M(DARK), core)

rotors = []
for k, (x, y) in enumerate([(0.3, -0.3), (0.3, 0.3), (-0.3, -0.3), (-0.3, 0.3)]):
    tube("arm", (x * 0.35, y * 0.35, 0.96), (x, y, 1.0), 0.018, M("#6d7376"), core)
    cyl("motor", 0.035, 0.06, (x, y, 1.02), M(DARK), core)
    rp = pivot("rotor", (x, y, 1.06), core)
    cyl("hubcap", 0.02, 0.02, (x, y, 1.06), M("#b8432f"), rp)
    blades = 1 if k == 2 else 2                   # one rotor lost a blade
    for b in range(blades):
        box("blade", (0.3, 0.035, 0.008), (x, y, 1.06), M("#d8d8d2"), rp, rot=(0.12, 0, b * math.pi))
    rotors.append(rp)

L = rig.keys


def spin(i):
    for k, rp in enumerate(rotors):
        rp.rotation_euler.z = (0.7 + 0.25 * k) * i


def idle(i, n):
    t = rig.phase(i, n)
    spin(i)
    core.location.z += 0.04 * math.sin(t)
    core.rotation_euler.x = 0.04 * math.sin(t + 1)
    rec.scale = (1, 1, 1) if i % 2 == 0 else (0.5, 0.5, 0.5)


def walk(i, n):
    t = rig.phase(i, n)
    spin(i)
    core.location.z += 0.03 * math.sin(2 * t)
    core.rotation_euler.y = 0.22
    rec.scale = (1, 1, 1) if i % 2 == 0 else (0.5, 0.5, 0.5)


def attack(i, n):
    t = i / (n - 1)
    spin(i)
    root.location.x = L(t, [(0, 0), (0.3, -0.08), (0.6, 0.3), (1, 0.1)])
    core.location.z += L(t, [(0, 0), (0.3, 0.1), (0.6, -0.18), (1, -0.05)])
    core.rotation_euler.y = L(t, [(0, 0), (0.3, -0.2), (0.6, 0.45), (1, 0.1)])
    s = 1.0 if 0.5 <= t <= 0.8 else 0.0
    flash.scale = (s, s, s)


def hurt(i, n):
    spin(i)
    k = 1.0 if i == 0 else 0.5
    core.rotation_euler.y = -0.35 * k
    core.rotation_euler.x = 0.3 * k
    root.location.x = -0.1 * k


def ko(i, n):
    core.location.z -= 0.62
    core.rotation_euler.x = 0.5
    core.rotation_euler.y = 0.3
    rec.scale = (0, 0, 0)
    rotors[2].rotation_euler.x = 0.6


rig.render_character("stray_drone", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                      ("hurt", 2, hurt), ("ko", 1, ko)], fps=14, height_px=384)
