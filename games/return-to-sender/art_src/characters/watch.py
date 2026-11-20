"""Two Ashfall Suburbs guards.

`watch_bot`: Neighborhood Watch patrol on a two-wheel balance base. Navy shell,
WATCH armband, a flashlight head whose lens is its eye, and a baton.
`sprinkler_sentinel`: a pop-up lawn sprinkler that decided intruders need
watering. Green hydrant body, brass bands, a rotating nozzle head. Stationary.
"""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, torus, tube  # noqa: E402

NAVY, NAVY_LO, CHROME, DARK, ORANGE = "#2c3e66", "#223152", "#c3c9cc", "#202326", "#ef7d2a"
L = rig.keys


def watch_bot():
    rig.begin(seed=73)
    root = pivot("root", (0, 0, 0))
    wheels = []
    for y in (-0.2, 0.2):
        w = pivot("wheel", (0, y, 0.2), root)
        cyl("tire", 0.2, 0.09, (0, y, 0.2), M("#232322"), w, rot=(math.pi / 2, 0, 0))
        cyl("rim", 0.11, 0.1, (0, y, 0.2), M(CHROME), w, rot=(math.pi / 2, 0, 0))
        box("rim_bar", (0.2, 0.105, 0.03), (0, y, 0.2), M("#4a4d4b"), w)
        wheels.append(w)
    body = pivot("body", (0, 0, 0.2), root)
    box("axle_housing", (0.18, 0.36, 0.14), (0, 0, 0.26), M(DARK), body, bevel=0.03)
    tube("stem", (0, 0, 0.3), (0, 0, 0.6), 0.05, M(CHROME), body)
    torso = box("torso", (0.4, 0.42, 0.62), (0, 0, 0.92), M(NAVY), body, bevel=0.1)
    box("chest_plate", (0.02, 0.3, 0.3), (0.2, 0, 1.0), M(NAVY_LO), body, bevel=0.01)
    rig.star("badge", (-0.06, -0.215, 0.9), 0.05, M("#c9a24f"), body)
    rig.eye_emblem("watch", (0.02, -0.217, 0.76), 0.13, M("#e8e2d6"), M(NAVY), body)
    box("armband", (0.12, 0.1, 0.07), (0.02, -0.26, 1.02), M(ORANGE), body)
    box("radio", (0.08, 0.06, 0.14), (-0.17, -0.2, 1.0), M(DARK), body, bevel=0.015)
    tube("radio_ant", (-0.17, -0.2, 1.07), (-0.17, -0.2, 1.2), 0.006, M(DARK), body)
    rig.weather(torso, body, faces=("-Y",), rust=2, base="#3a5080", scuffs=3, scale=0.7)
    head = pivot("head", (0, 0, 1.25), body)
    cyl("neck", 0.05, 0.08, (0, 0, 1.26), M(CHROME), head)
    cyl("torch_body", 0.11, 0.34, (0.03, 0, 1.4), M("#3a3d40"), head, rot=(0, math.pi / 2, 0))
    cyl("torch_head", 0.15, 0.12, (0.24, 0, 1.4), M(CHROME), head, rot=(0, math.pi / 2, 0))
    eye = sphere("lens", 0.12, (0.29, 0, 1.4), G("#fff3c0", 3.0), head, scale=(0.3, 1, 1))
    for k in range(4):
        torus("grip", 0.112, 0.01, (-0.06 + k * 0.05, 0, 1.4), M("#25282a"), head, rot=(0, math.pi / 2, 0))
    beam = cone("beam", 0.05, 0.35, 0.9, (0.75, 0, 1.4), G("#fff6d8", 1.2), head, rot=(0, -math.pi / 2, 0))
    beam.scale = (0, 0, 0)
    cap = cyl("cap", 0.08, 0.06, (-0.05, 0, 1.53), M(NAVY), head)
    arm_n = pivot("arm_n", (0.0, -0.25, 1.12), body)
    tube("upper_n", (0.0, -0.25, 1.12), (0.08, -0.27, 0.9), 0.035, M(NAVY), arm_n)
    tube("fore_n", (0.08, -0.27, 0.9), (0.22, -0.27, 0.88), 0.032, M(NAVY), arm_n)
    tube("baton", (0.22, -0.28, 0.8), (0.24, -0.28, 1.2), 0.025, M("#1a1a1a"), arm_n)
    arm_f = pivot("arm_f", (0.0, 0.25, 1.12), body)
    tube("upper_f", (0.0, 0.25, 1.12), (0.05, 0.27, 0.88), 0.035, M(NAVY), arm_f)
    box("whistle", (0.06, 0.03, 0.03), (0.07, 0.28, 0.85), M("#c9c9c0"), arm_f)

    def idle(i, n):
        t = rig.phase(i, n)
        body.rotation_euler.y = 0.04 * math.sin(t)          # balancing
        head.rotation_euler.z = 0.25 * math.sin(t)          # sweeping the street
        arm_n.rotation_euler.y = 0.05 * math.sin(t)
        eye.scale = (0.3, 1, 1) if i != 4 else (0.3, 0.7, 0.7)

    def walk(i, n):
        t = rig.phase(i, n)
        for w in wheels:
            w.rotation_euler.y = i * math.pi / 4
        body.rotation_euler.y = 0.12 + 0.02 * math.sin(2 * t)
        arm_n.rotation_euler.y = 0.15 * math.sin(t)

    def attack(i, n):
        t = i / (n - 1)
        arm_n.rotation_euler.y = L(t, [(0, 0), (0.3, 2.0), (0.6, -0.8), (1, -0.3)])
        body.rotation_euler.y = L(t, [(0, 0), (0.3, -0.12), (0.6, 0.25), (1, 0.08)])
        root.location.x = L(t, [(0, 0), (0.6, 0.3), (1, 0.12)])
        for w in wheels:
            w.rotation_euler.y = root.location.x / 0.2
        s = 1.0 if t <= 0.35 else 0.0                       # blinds you with the torch first
        beam.scale = (s, s, s)

    def hurt(i, n):
        k = 1.0 if i == 0 else 0.5
        body.rotation_euler.y = -0.3 * k
        root.location.x = -0.08 * k
        eye.scale = (0.3, 0.6, 0.6)

    def ko(i, n):
        body.rotation_euler.y = -1.1
        root.location.z = 0.0
        eye.scale = (0.1, 0.1, 0.1)
        arm_n.rotation_euler.y = 0.8

    rig.render_character("watch_bot", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                       ("hurt", 2, hurt), ("ko", 1, ko)], fps=12)


def sprinkler():
    rig.begin(seed=79)
    root = pivot("root", (0, 0, 0))
    sphere("turf", 0.32, (0, 0, 0.0), M("#5a8a3a"), root, scale=(1, 1, 0.25))
    for k in range(8):
        a = k * math.pi / 4
        cone("blade", 0.02, 0.0, 0.1, (0.26 * math.cos(a), 0.26 * math.sin(a), 0.07), M("#7fae4a"), root, verts=5)
    body = cyl("hydrant", 0.17, 0.6, (0, 0, 0.36), M("#3f7d4a"), root, verts=28, bevel=0.02)
    for z in (0.12, 0.6):
        torus("brass_band", 0.175, 0.025, (0, 0, z), M("#c9a24f"), root)
    for y in (-0.19, 0.19):
        cyl("valve", 0.06, 0.08, (0, y, 0.42), M("#c9a24f"), root, rot=(math.pi / 2, 0, 0))
    rig.drop("brand", (0, -0.174, 0.3), 0.09, M("#e8e2d6"), root)
    rig.box("rust", (0.06, 0.004, 0.08), (0.06, -0.168, 0.2), M("#8a4a2b"), root)
    stem = pivot("stem", (0, 0, 0.66), root)
    cyl("riser", 0.06, 0.3, (0, 0, 0.8), M("#c3c9cc"), stem)
    head = pivot("head", (0, 0, 0.95), stem)
    sphere("dome", 0.13, (0, 0, 1.0), M("#c9a24f"), head, scale=(1, 1, 0.75))
    cyl("nozzle", 0.035, 0.18, (0.16, 0, 1.03), M("#c9a24f"), head, rot=(0, math.pi / 2 - 0.4, 0))
    eye = sphere("eye", 0.04, (0.11, -0.06, 1.05), G("#6ad0ff", 3.5), head)
    jets = []
    for k in range(9):
        x = 0.25 + k * 0.12
        z = 1.08 + 0.32 * math.sin(k / 8 * math.pi) - 0.02 * k
        jets.append(sphere("jet", 0.035 - 0.002 * k, (x, 0, z), G("#a8e6ff", 2.0), head))
    for j in jets:
        j.scale = (0, 0, 0)

    def idle(i, n):
        head.rotation_euler.z = -0.5 + i * 0.2
        if i == 4:
            eye.scale = (1, 1, 0.2)
        stem.location.z += 0.02 * (i % 2)

    def attack(i, n):
        stem.location.z += [0.0, 0.08, 0.1, 0.1, 0.04][i]
        show = [0, 3, 9, 9, 5][i]
        for k, j in enumerate(jets):
            s = 1.0 if k < show else 0.0
            j.scale = (s, s, s)
        eye.scale = (1.3, 1.3, 1.3)

    def hurt(i, n):
        k = 1.0 if i == 0 else 0.5
        head.rotation_euler.y = -0.4 * k
        stem.rotation_euler.y = -0.2 * k
        eye.scale = (1, 1, 0.3)

    def ko(i, n):
        stem.location.z -= 0.28
        head.rotation_euler.y = 0.9
        eye.scale = (0.1, 0.1, 0.1)

    rig.render_character("sprinkler_sentinel", [("idle", 6, idle), ("attack", 5, attack), ("hurt", 2, hurt),
                                                ("ko", 1, ko)], fps=10, height_px=448)


watch_bot()
sprinkler()
