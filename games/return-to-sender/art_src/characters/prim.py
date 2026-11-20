"""Prim, chairman of the Ashfall Homeowners' Association: tall, thin, cream
enamel and chrome, red bow tie, monocle eye, a clipboard of bylaws.

Also builds `prim_boss` (render with `-- --boss`, or render.sh prim renders
both): Prim at the controls of a cream-and-gold enforcement walker with a
gavel arm and a hedge-trimmer arm."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, torus, tube  # noqa: E402

CREAM, CREAM_LO, CHROME, RED, DARK, GOLD = "#e8e0c8", "#cfc5a8", "#c3c9cc", "#b8322a", "#24272a", "#c9a24f"
L = rig.keys


def build_prim(root, base_z=0.0, legs=True, scale=1.0):
    """Prim's upper body from the waist (z = base_z + 0.95) up; legs optional."""
    parts = {}
    if legs:
        for side, y in (("f", 0.09), ("n", -0.09)):
            hip = pivot(f"hip_{side}", (0, y, base_z + 0.95), root)
            tube(f"stilt_{side}", (0, y, base_z + 0.95), (0, y, base_z + 0.1), 0.022, M(CHROME), hip)
            sphere(f"knee_{side}", 0.03, (0, y, base_z + 0.52), M(CREAM_LO), hip)
            box(f"shoe_{side}", (0.18, 0.07, 0.06), (0.04, y, base_z + 0.04), M(DARK), hip, bevel=0.02)
            parts[f"hip_{side}"] = hip
    body = pivot("body", (0, 0, base_z + 0.95), root)
    torso = box("torso", (0.26, 0.24, 0.6), (0, 0, base_z + 1.28), M(CREAM), body, bevel=0.1)
    box("waistcoat", (0.27, 0.245, 0.22), (0, 0, base_z + 1.1), M("#6b5a3a"), body, bevel=0.06)
    for z in (1.07, 1.13, 1.19):
        sphere("button", 0.012, (0.135, 0, base_z + z), M(GOLD), body)
    rig.prism("bowtie", [(-0.07, 0.03), (0.0, 0.0), (0.07, 0.03), (0.07, -0.03), (0.0, 0.0), (-0.07, -0.03)], 0.03,
              (0.14, 0, base_z + 1.5), M(RED), body, plane="XZ", rot=(0, 0, math.pi / 2))
    sphere("knot", 0.018, (0.15, 0, base_z + 1.5), M("#8e2620"), body)
    cyl("pin", 0.02, 0.01, (0.0, -0.125, base_z + 1.38), M(GOLD), body, rot=(math.pi / 2, 0, 0))
    rig.house("hoa", (0.0, -0.127, base_z + 1.25), 0.07, M("#6b5a3a"), body)
    cyl("neck", 0.04, 0.1, (0, 0, base_z + 1.6), M(CHROME), body)
    head = pivot("head", (0, 0, base_z + 1.62), body)
    sphere("head_shell", 0.15, (0, 0, base_z + 1.8), M(CREAM), head, scale=(1, 0.9, 1.35))
    box("brow", (0.04, 0.18, 0.025), (0.13, 0, base_z + 1.88), M(CREAM_LO), head, rot=(0.15, 0, 0))
    torus("monocle", 0.04, 0.008, (0.15, -0.05, base_z + 1.83), M(GOLD), head, rot=(0, math.pi / 2, 0))
    eye_m = sphere("eye_m", 0.03, (0.145, -0.05, base_z + 1.83), G("#bff0ff", 3.0), head)
    tube("chain", (0.15, -0.09, base_z + 1.82), (0.12, -0.14, base_z + 1.62), 0.004, M(GOLD), head)
    eye_s = sphere("eye_s", 0.016, (0.147, 0.055, base_z + 1.83), M("#1b1b1b"), head)
    box("mustache", (0.02, 0.12, 0.012), (0.148, 0, base_z + 1.74), M("#6b5a3a"), head)
    cyl("hat", 0.1, 0.16, (0, 0, base_z + 2.02), M(DARK), head)
    cyl("hat_brim", 0.15, 0.015, (0, 0, base_z + 1.95), M(DARK), head)
    cyl("hat_band", 0.102, 0.03, (0, 0, base_z + 1.97), M(RED), head)
    parts.update(body=body, head=head, eye_m=eye_m)
    return parts


def build_npc():
    rig.begin(seed=67)
    root = pivot("root", (0, 0, 0))
    p = build_prim(root)
    body, head = p["body"], p["head"]
    arm_n = pivot("arm_n", (0.0, -0.15, 1.5), body)
    tube("upper_n", (0.0, -0.15, 1.5), (0.06, -0.17, 1.25), 0.025, M(CREAM), arm_n)
    tube("fore_n", (0.06, -0.17, 1.25), (0.2, -0.17, 1.28), 0.022, M(CREAM), arm_n)
    board = pivot("board", (0.22, -0.18, 1.3), arm_n)
    box("clipboard", (0.03, 0.2, 0.28), (0.24, -0.2, 1.36), M("#8a5a34"), board, bevel=0.008, rot=(0, -0.25, 0))
    box("paper", (0.032, 0.17, 0.22), (0.24, -0.205, 1.35), M("#f3efe2"), board, rot=(0, -0.25, 0))
    for k in range(5):
        box("line", (0.034, 0.12, 0.006), (0.24, -0.208, 1.42 - k * 0.035), M("#555555"), board, rot=(0, -0.25, 0))
    box("clip", (0.035, 0.08, 0.03), (0.22, -0.2, 1.5), M(CHROME), board, rot=(0, -0.25, 0))
    arm_f = pivot("arm_f", (0.0, 0.15, 1.5), body)
    tube("upper_f", (0.0, 0.15, 1.5), (0.08, 0.17, 1.28), 0.025, M(CREAM), arm_f)
    tube("fore_f", (0.08, 0.17, 1.28), (0.2, 0.17, 1.38), 0.022, M(CREAM), arm_f)
    pen = tube("pen", (0.2, 0.15, 1.36), (0.26, 0.12, 1.44), 0.008, M("#2c3e66"), arm_f)

    def idle(i, n):
        t = rig.phase(i, n)
        arm_f.rotation_euler.y = -0.2 * (i % 2)          # taps the pen on the clipboard
        head.rotation_euler.y = 0.04 * math.sin(t)
        body.rotation_euler.y = -0.02
        body.location.z += 0.006 * math.sin(t)
        if i == 4:
            p["eye_m"].scale = (1, 1, 0.2)

    def walk(i, n):
        t = rig.phase(i, n)
        p["hip_n"].rotation_euler.y = 0.3 * math.sin(t)
        p["hip_f"].rotation_euler.y = -0.3 * math.sin(t)
        body.location.z += 0.015 * abs(math.sin(t))
        head.rotation_euler.y = -0.06                      # nose in the air

    def talk(i, n):
        idle(i, n)
        arm_f.rotation_euler.y = -0.8 + 0.25 * (i % 2)     # wagging the pen
        head.rotation_euler.y = -0.08 + 0.05 * (i % 2)

    rig.render_character("prim", [("idle", 6, idle), ("walk", 8, walk), ("talk", 4, talk)], fps=10,
                         portrait=rig.above(1.15, exclude=("clipboard", "paper", "line", "clip", "fore_", "upper_",
                                                           "pen")), portrait_yaw=40)


def build_boss():
    rig.begin(seed=71)
    root = pivot("root", (0, 0, 0))
    legs = {}
    for side, y in (("f", 0.42), ("n", -0.42)):
        hip = pivot(f"mhip_{side}", (0, y, 1.35), root)
        tube(f"mthigh_{side}", (0, y, 1.35), (0.1, y, 0.75), 0.12, M(CREAM), hip)
        sphere(f"mknee_{side}", 0.14, (0.1, y, 0.75), M(GOLD), hip)
        knee = pivot(f"mkneep_{side}", (0.1, y, 0.75), hip)
        tube(f"mshin_{side}", (0.1, y, 0.75), (0.0, y, 0.15), 0.1, M(CREAM_LO), knee)
        foot = pivot(f"mfoot_{side}", (0.0, y, 0.12), knee)
        box(f"mfoot_box_{side}", (0.5, 0.3, 0.14), (0.06, y, 0.07), M(DARK), foot, bevel=0.04)
        legs[side] = (hip, knee, foot)
    frame = pivot("frame", (0, 0, 1.4), root)
    hull = box("hull", (1.1, 1.0, 0.7), (0, 0, 1.7), M(CREAM), frame, bevel=0.12)
    box("trim", (1.12, 1.02, 0.08), (0, 0, 1.45), M(GOLD), frame, bevel=0.02)
    rig.house("crest", (0.0, -0.507, 1.74), 0.3, M(RED), frame)
    rig.house("crest_in", (0.0, -0.51, 1.72), 0.18, M(CREAM), frame)
    rig.bars("sect", (0.0, -0.507, 1.53), 5, 0.07, M("#6b5a3a"), frame)
    rig.rivets(hull, frame, "-Y", nu=5, nv=2, r=0.015, color=GOLD, inset=0.06)
    for y in (-0.38, 0.38):
        sphere("lamp", 0.07, (0.56, y, 1.9), G("#fff1b0", 3.0), frame)
        cyl("lamp_rim", 0.085, 0.04, (0.55, y, 1.9), M(GOLD), frame, rot=(0, math.pi / 2, 0))
    box("lawn_flag_pole", (0.02, 0.02, 0.6), (-0.5, 0.3, 2.3), M(CHROME), frame)
    box("lawn_flag", (0.25, 0.01, 0.15), (-0.38, 0.3, 2.52), M("#5aa04a"), frame)
    # Prim rides in a glass-fronted seat on top
    seat = pivot("seat", (0, 0, 2.05), frame)
    box("seat_back", (0.12, 0.5, 0.5), (-0.25, 0, 2.3), M(RED), seat, bevel=0.05)
    p = build_prim(seat, base_z=1.15, legs=False)
    torus("dome_ring", 0.38, 0.03, (0.0, 0, 2.1), M(GOLD), seat)
    # gavel arm (near) and hedge trimmer arm (far)
    arm_n = pivot("arm_n", (0.1, -0.58, 1.85), frame)
    sphere("mshoulder_n", 0.14, (0.1, -0.58, 1.85), M(GOLD), arm_n)
    tube("marm_n", (0.1, -0.58, 1.85), (0.45, -0.66, 1.45), 0.08, M(CREAM_LO), arm_n)
    tube("handle", (0.45, -0.66, 1.45), (0.95, -0.66, 1.9), 0.05, M("#8a5a34"), arm_n)
    cyl("gavel_head", 0.17, 0.5, (0.98, -0.66, 1.93), M("#6b4226"), arm_n, rot=(math.pi / 2, 0, 0))
    for dy in (-0.18, 0.18):
        cyl("gavel_band", 0.175, 0.05, (0.98, -0.66 + dy, 1.93), M(GOLD), arm_n, rot=(math.pi / 2, 0, 0))
    arm_f = pivot("arm_f", (0.1, 0.58, 1.85), frame)
    tube("marm_f", (0.1, 0.58, 1.85), (0.5, 0.62, 1.55), 0.08, M(CREAM_LO), arm_f)
    box("trimmer_motor", (0.25, 0.18, 0.18), (0.6, 0.62, 1.55), M(RED), arm_f, bevel=0.03)
    box("trimmer_bar", (0.9, 0.04, 0.1), (1.15, 0.62, 1.52), M("#c9cdd0"), arm_f, bevel=0.01)
    for k in range(10):
        rig.prism("trimmer_tooth", [(0, 0), (0.05, 0), (0.025, 0.06)], 0.035, (0.75 + 0.09 * k, 0.62, 1.57), M("#8d9396"),
                  arm_f)
        rig.prism("trimmer_tooth", [(0, 0), (0.05, 0), (0.025, -0.06)], 0.035, (0.75 + 0.09 * k, 0.62, 1.47), M("#8d9396"),
                  arm_f)
    shock = sphere("shock", 0.3, (1.1, -0.66, 0.2), G("#fff1b0", 4.0), root, scale=(2.2, 1.2, 0.25))
    shock.scale = (0, 0, 0)

    def mlegs(t, swing=0.25):
        for side, sgn in (("n", 1), ("f", -1)):
            hip, knee, foot = legs[side]
            hip.rotation_euler.y = sgn * swing * math.sin(t)
            k = 0.5 * max(0.0, -sgn * math.cos(t))
            knee.rotation_euler.y = k
            foot.rotation_euler.y = -(hip.rotation_euler.y + k)

    def idle(i, n):
        t = rig.phase(i, n)
        frame.location.z += 0.02 * math.sin(t)
        p["head"].rotation_euler.y = 0.05 * math.sin(t)
        arm_n.rotation_euler.y = 0.05 * math.sin(t)
        if i == 4:
            p["eye_m"].scale = (1, 1, 0.2)

    def walk(i, n):
        t = rig.phase(i, n)
        mlegs(t)
        frame.location.z -= 0.05 * abs(math.sin(t))
        arm_n.rotation_euler.y = 0.1 * math.sin(t)
        arm_f.rotation_euler.y = -0.1 * math.sin(t)

    def attack(i, n):
        # Gavel: the motion is carried.
        t = i / (n - 1)
        arm_n.rotation_euler.y = L(t, [(0, 0), (0.3, 1.3), (0.6, -0.75), (1, -0.4)])
        frame.rotation_euler.y = L(t, [(0, 0), (0.3, -0.1), (0.6, 0.15), (1, 0.05)])
        root.location.x = L(t, [(0, 0), (0.6, 0.25), (1, 0.12)])
        s = 1.0 if 0.55 <= t <= 0.8 else 0.0
        shock.scale = (s, s, s)

    def hurt(i, n):
        k = 1.0 if i == 0 else 0.5
        frame.rotation_euler.y = -0.15 * k
        root.location.x = -0.12 * k
        p["head"].rotation_euler.y = -0.3 * k
        p["eye_m"].scale = (1.5, 1.5, 1.5)

    def skill(i, n):
        # Hedge trimming: the trimmer sweeps across at knee height
        t = i / (n - 1)
        arm_f.rotation_euler.y = L(t, [(0, 0), (0.4, 0.5), (1, -0.25)])
        arm_f.rotation_euler.z = L(t, [(0, 0), (0.4, 0.6), (1, -0.5)])
        frame.rotation_euler.z = L(t, [(0, 0), (0.4, 0.15), (1, -0.15)])

    def ko(i, n):
        for side in ("n", "f"):
            hip, knee, foot = legs[side]
            hip.rotation_euler.y = -0.8
            knee.rotation_euler.y = 1.4
            foot.rotation_euler.y = -0.6
        frame.location.z -= 0.6
        frame.rotation_euler.y = 0.2
        arm_n.rotation_euler.y = -0.9
        arm_f.rotation_euler.y = -0.7
        p["head"].rotation_euler.y = 0.4
        p["eye_m"].scale = (0.2, 0.2, 0.2)

    rig.render_character("prim_boss", [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                       ("hurt", 2, hurt), ("skill", 4, skill), ("ko", 1, ko)],
                         fps=10, height_px=704, yaw=25,
                         portrait=rig.above(2.15, exclude=("lawn_flag", "gavel", "handle", "mshoulder", "marm",
                                                           "trimmer", "lamp")), portrait_yaw=35)


if "--boss" in rig.ARGS:
    build_boss()
elif "--npc" in rig.ARGS:
    build_npc()
else:
    build_npc()
    build_boss()
