"""The Reclaimer: the Foundry's hunter of deserters. A gunmetal skeleton on
reverse-jointed legs, ribs open over a burning core, a car door for a shield,
a crane hook for a hand, three red eyes, and scrap orbiting it, always ready
to rebuild what you break.

Also builds `reclaimer_mk2` (render with `-- --mk2`, or `-- --mk1` for the
original; `render.sh reclaimer` renders both): the same skull, ribs, core,
shoulders and exhausts, rebuilt in the Drowned Mall on a shopping-cart chassis,
with mannequin arms, the crane hook strapped to one mannequin hand and a broken
shop sign for a shield."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, text, torus, tube  # noqa: E402

GUN, GUN_HI, DARK, YEL = "#4a4f54", "#666b70", "#24272a", "#d9a92a"   # lifted so it reads on dark backdrops
MANNEQUIN, MANNEQUIN_LO = "#e3cfb0", "#c9b291"
CHROME = "#b9c0c3"
L = rig.keys


def build(mk2=False):
    rig.begin(seed=41)
    root = pivot("root", (0, 0, 0))
    legs_ = {}

    def leg(side):
        y = -0.3 if side == "n" else 0.3
        hip = pivot(f"hip_{side}", (0, y, 1.5), root)
        sphere(f"hip_ball_{side}", 0.14, (0, y, 1.5), M(DARK), hip)
        tube(f"thigh_{side}", (0, y, 1.5), (0.36, y, 1.0), 0.1, M(GUN), hip)
        box(f"thigh_plate_{side}", (0.36, 0.05, 0.16), (0.18, y - 0.1 * (1 if y < 0 else -1), 1.27), M(GUN_HI), hip,
            bevel=0.02, rot=(0, 0.95, 0))
        knee = pivot(f"knee_{side}", (0.36, y, 1.0), hip)
        sphere(f"knee_ball_{side}", 0.11, (0.36, y, 1.0), M(YEL), knee)
        tube(f"shin_{side}", (0.36, y, 1.0), (-0.08, y, 0.38), 0.08, M(GUN), knee)
        tube(f"piston_{side}", (0.3, y, 0.9), (0.0, y, 0.45), 0.025, M("#a9aea6"), knee)
        ankle = pivot(f"ankle_{side}", (-0.08, y, 0.38), knee)
        sphere(f"ankle_ball_{side}", 0.07, (-0.08, y, 0.38), M(DARK), ankle)
        tube(f"foot_bone_{side}", (-0.08, y, 0.38), (0.05, y, 0.06), 0.06, M(GUN), ankle)
        for dy in (-0.08, 0.0, 0.08):
            rig.prism(f"toe_{side}", [(0.0, 0.08), (0.3, 0.02), (0.34, 0.0), (0.02, 0.0)], 0.05, (0.03, y + dy, 0),
                      M(YEL if dy == 0 else "#6a6e72"), ankle)
        return hip, knee, ankle

    cart = None
    wheels = []
    if not mk2:
        legs_["f"] = leg("f")
        legs_["n"] = leg("n")
    else:
        # a shopping-cart chassis, reinforced with gunmetal
        cart = pivot("cart", (0, 0, 0.2), root)
        for x in (-0.48, 0.44):
            for y in (-0.33, 0.33):
                sw = pivot("caster", (x, y, 0.2), cart)
                box("caster_fork", (0.06, 0.08, 0.12), (x, y, 0.17), M(CHROME), sw)
                w = pivot("wheel", (x, y, 0.1), sw)
                cyl("wheel_tyre", 0.1, 0.06, (x, y, 0.1), M("#2b2d30"), w, rot=(math.pi / 2, 0, 0))
                cyl("wheel_hub", 0.05, 0.065, (x, y, 0.1), M("#b8322a"), w, rot=(math.pi / 2, 0, 0))
                box("wheel_spoke", (0.012, 0.07, 0.17), (x, y, 0.1), M("#8a2620"), w)
                wheels.append(w)
        for y in (-0.33, 0.33):
            tube("cart_rail", (-0.55, y, 0.25), (0.52, y, 0.25), 0.025, M(CHROME), cart)
            tube("cart_upright", (-0.55, y, 0.25), (-0.5, y, 0.85), 0.025, M(CHROME), cart)
            tube("cart_brace", (0.5, y, 0.25), (0.3, y, 0.85), 0.022, M(CHROME), cart)
        for x in (-0.55, 0.52):
            tube("cart_cross", (x, -0.33, 0.25), (x, 0.33, 0.25), 0.025, M(CHROME), cart)
        for k in range(6):
            tube("tray_wire", (-0.5 + 0.18 * k, -0.33, 0.3), (-0.5 + 0.18 * k, 0.33, 0.3), 0.008, M(CHROME), cart)
        # the wire basket: narrow at the bottom, wide at the top
        b0, b1 = (-0.48, 0.32, 0.36, 0.85), (-0.68, 0.6, 0.42, 1.48)     # x0, x1, half width, z

        def corner(b, sx, sy):
            return (b[0] if sx < 0 else b[1], -b[2] if sy < 0 else b[2], b[3])
        for sx, sy in ((-1, -1), (1, -1), (1, 1), (-1, 1)):
            tube("basket_edge", corner(b0, sx, sy), corner(b1, sx, sy), 0.02, M(CHROME), cart)
        for b, r in ((b0, 0.02), (b1, 0.03)):
            pts = [corner(b, -1, -1), corner(b, 1, -1), corner(b, 1, 1), corner(b, -1, 1)]
            for a, c in zip(pts, pts[1:] + pts[:1]):
                tube("basket_rim", a, c, r, M(CHROME), cart)
        for f in (0.33, 0.66):
            bm = tuple(b0[k] + (b1[k] - b0[k]) * f for k in range(4))
            pts = [corner(bm, -1, -1), corner(bm, 1, -1), corner(bm, 1, 1)]
            for a, c in zip(pts, pts[1:]):
                tube("basket_wire_h", a, c, 0.009, M(CHROME), cart)
        for k in range(1, 9):
            f = k / 9
            lo = (b0[0] + (b0[1] - b0[0]) * f, -b0[2], b0[3])
            hi = (b1[0] + (b1[1] - b1[0]) * f, -b1[2], b1[3])
            tube("basket_wire_v", lo, hi, 0.009, M(CHROME), cart)
        for k in range(1, 5):
            f = k / 5
            tube("basket_wire_f", (b0[1], -b0[2] + 2 * b0[2] * f, b0[3]), (b1[1], -b1[2] + 2 * b1[2] * f, b1[3]), 0.009,
                 M(CHROME), cart)
        # the handle, its red grip, and a gunmetal post bolting the body in
        for y in (-0.38, 0.38):
            tube("handle_arm", (-0.68, y, 1.48), (-0.86, y, 1.6), 0.022, M(CHROME), cart)
        tube("handle_grip", (-0.86, -0.4, 1.6), (-0.86, 0.4, 1.6), 0.035, M("#b8322a"), cart)
        tube("cart_post", (0.0, 0, 0.3), (0.0, 0, 1.45), 0.09, M(GUN), cart)
        box("cart_post_plate", (0.5, 0.5, 0.06), (-0.02, 0, 0.85), M(DARK), cart, bevel=0.02)
        rig.hazard("bumper", (0.5, 0.08), (0.56, -0.0, 0.32), cart, n=6, face="+X")
        tube("bumper_bar", (0.58, -0.3, 0.32), (0.58, 0.3, 0.32), 0.03, M(DARK), cart)

    body = pivot("body", (0, 0, 1.55), root)
    rig.prism("chest", [(-0.48, 1.5), (0.35, 1.45), (0.56, 1.95), (0.32, 2.45), (-0.3, 2.42), (-0.58, 1.9)], 0.7,
              (0, 0, 0), M(GUN), body, bevel=0.03)
    box("pelvis", (0.5, 0.5, 0.18), (-0.02, 0, 1.5), M(DARK), body, bevel=0.04)
    core = sphere("core", 0.15, (0.06, -0.24, 1.95), G("#ff5a2a", 4.0), body)
    box("core_hole", (0.5, 0.02, 0.42), (0.04, -0.352, 1.95), M("#140c08"), body)
    for k, z in enumerate((1.78, 1.9, 2.02, 2.14)):
        box("rib", (0.56 - 0.04 * k, 0.04, 0.035), (0.04, -0.37, z), M("#8d9396"), body, bevel=0.01)
    box("sternum", (0.05, 0.05, 0.46), (0.04, -0.375, 1.95), M("#6a6e72"), body)
    for x, z, c in [(-0.4, 2.2, "#8a4a2b"), (-0.3, 1.65, "#7a3f22"), (0.35, 1.7, "#9b5a33")]:
        box("rust", (0.12, 0.004, 0.08), (x, -0.353, z), M(c), body)
    rig.gear("foundry", (-0.32, -0.356, 2.26), 0.085, M("#d8d2bc"), M(GUN), body)
    rig.hazard("hazard", (0.42, 0.07), (-0.3, -0.354, 1.6), body, n=6)
    for k in range(3):
        tube("exhaust", (-0.42 + 0.05 * k, -0.15 + 0.15 * k, 2.25), (-0.6 + 0.04 * k, -0.15 + 0.15 * k, 2.85 - 0.08 * k),
             0.045, M("#55595d"), body)
        cyl("exhaust_tip", 0.05, 0.06, (-0.6 + 0.04 * k, -0.15 + 0.15 * k, 2.86 - 0.08 * k), M(DARK), body)
    smoke = [sphere("smoke", 0.08 + 0.03 * k, (-0.62 + 0.03 * k, 0, 2.98 + 0.13 * k), M("#5b5b5b", shadow=0.8), body)
             for k in range(3)]
    box("shoulder_n", (0.36, 0.16, 0.2), (0.12, -0.38, 2.36), M(YEL), body, bevel=0.03, rot=(0.25, 0, 0))
    box("shoulder_f", (0.36, 0.16, 0.2), (0.12, 0.38, 2.36), M(YEL), body, bevel=0.03, rot=(-0.25, 0, 0))
    for k in range(4):
        box("chip", (0.05, 0.004, 0.03), (0.0 + 0.07 * k, -0.465, 2.38 - 0.02 * k), M("#2b2b2b"), body, rot=(0.25, 0, 0))
    if mk2:
        # mall patches: a teal fascia panel riveted over the old rust, a dangling price tag
        box("patch_teal", (0.2, 0.006, 0.14), (-0.38, -0.356, 1.95), M("#2f8f8a"), body)
        for x in (-0.46, -0.3):
            for z in (1.9, 2.0):
                sphere("patch_rivet", 0.012, (x, -0.362, z), M(CHROME), body)
        tube("tag_string", (0.2, -0.47, 2.33), (0.22, -0.48, 2.2), 0.004, M("#8a7a5a"), body)
        rig.flat("price_tag", [(-0.04, -0.06), (0.04, -0.06), (0.04, 0.03), (0, 0.06), (-0.04, 0.03)],
                 (0.22, -0.48, 2.15), M("#f2d36b"), body)

    head = pivot("head", (0.32, 0, 2.42), body)
    rig.prism("skull", [(0.2, 2.38), (0.72, 2.36), (0.78, 2.45), (0.4, 2.62), (0.18, 2.56)], 0.28, (0, 0, 0), M(GUN_HI),
              head, bevel=0.02)
    rig.prism("jaw", [(0.3, 2.36), (0.7, 2.34), (0.62, 2.29), (0.34, 2.3)], 0.22, (0, 0, 0), M(DARK), head)
    eyes = []
    for x, z in [(0.5, 2.47), (0.6, 2.45), (0.55, 2.52)]:
        sphere("eye_socket", 0.034, (x, -0.13, z), M("#120808"), head)
        eyes.append(sphere("eye", 0.024, (x, -0.158, z), G("#ff2a1a", 5.0), head))
    for k in range(3):
        rig.prism("spike", [(0, 0), (0.04, 0), (-0.08, 0.2 - 0.04 * k)], 0.03, (0.25 + 0.1 * k, 0, 2.55 - 0.02 * k),
                  M("#6a6e72"), head)

    if not mk2:
        # far arm: a car door for a shield (kept behind so the open ribs and core show)
        arm_n = pivot("arm_n", (0.12, 0.44, 2.22), body)
        sphere("shoulder_ball_n", 0.1, (0.12, 0.44, 2.22), M(DARK), arm_n)
        tube("upper_n", (0.12, 0.44, 2.22), (0.3, 0.52, 1.82), 0.07, M(GUN), arm_n)
        fore_n = pivot("fore_n", (0.3, 0.52, 1.82), arm_n)
        tube("forearm_n", (0.3, 0.52, 1.82), (0.6, 0.56, 1.72), 0.06, M(GUN), fore_n)
        box("door", (0.72, 0.05, 0.6), (0.72, 0.62, 1.66), M("#a2463a"), fore_n, bevel=0.02)
        box("door_window", (0.5, 0.055, 0.2), (0.7, 0.62, 1.84), M("#1f2a30"), fore_n)
        box("door_glass", (0.2, 0.06, 0.16), (0.58, 0.615, 1.84), M("#6d8a99"), fore_n, rot=(0, 0.3, 0))
        box("door_handle", (0.1, 0.03, 0.025), (0.82, 0.59, 1.68), M("#d8dcdd"), fore_n, bevel=0.008)
        box("door_dent", (0.14, 0.004, 0.09), (0.55, 0.593, 1.55), M("#7c3229"), fore_n)
        box("door_rust", (0.2, 0.004, 0.06), (0.85, 0.593, 1.43), M("#8a4a2b"), fore_n)
        # near arm: crane hook
        arm_f = pivot("arm_f", (0.12, -0.44, 2.22), body)
        sphere("shoulder_ball_f", 0.1, (0.12, -0.44, 2.22), M(DARK), arm_f)
        tube("upper_f", (0.12, -0.44, 2.22), (0.32, -0.5, 1.85), 0.07, M(GUN), arm_f)
        fore_f = pivot("fore_f", (0.32, -0.5, 1.85), arm_f)
        tube("forearm_f", (0.32, -0.5, 1.85), (0.72, -0.5, 1.72), 0.06, M(GUN), fore_f)
        cyl("pulley", 0.07, 0.06, (0.74, -0.5, 1.72), M(DARK), fore_f, rot=(math.pi / 2, 0, 0))
        rig.prism("hook", [(0.74, 1.66), (0.82, 1.6), (0.84, 1.4), (0.72, 1.3), (0.62, 1.36), (0.62, 1.44), (0.7, 1.38),
                           (0.77, 1.43), (0.75, 1.58), (0.7, 1.62)], 0.05, (0, -0.5, 0), M(YEL), fore_f)
    else:
        # far arm: a mannequin arm carrying a broken shop sign for a shield
        arm_n = pivot("arm_n", (0.12, 0.44, 2.22), body)
        sphere("shoulder_ball_n", 0.1, (0.12, 0.44, 2.22), M(DARK), arm_n)
        tube("upper_n", (0.12, 0.44, 2.22), (0.3, 0.52, 1.82), 0.075, M(MANNEQUIN), arm_n)
        fore_n = pivot("fore_n", (0.3, 0.52, 1.82), arm_n)
        sphere("elbow_n", 0.07, (0.3, 0.52, 1.82), M(MANNEQUIN_LO), fore_n)
        tube("forearm_n", (0.3, 0.52, 1.82), (0.6, 0.56, 1.72), 0.062, M(MANNEQUIN), fore_n)
        sign_pts = [(0.3, 1.36), (1.12, 1.36), (1.16, 1.5), (1.06, 1.6), (1.15, 1.72), (1.1, 1.96), (0.3, 1.96)]
        rig.prism("sign", sign_pts, 0.06, (0, 0.62, 0), M("#5a2f5c"), fore_n, bevel=0.01)
        rig.prism("sign_rim", [(0.28, 1.34), (0.33, 1.34), (0.33, 1.98), (0.28, 1.98)], 0.07, (0, 0.62, 0), M(CHROME),
                  fore_n)
        # neon on the sign: a star and two bars, unlit pink tube with one lamp still glowing
        rig.star("sign_star", (0.6, 0.585, 1.68), 0.15, M("#e88aa8"), fore_n)
        rig.star("sign_star_lit", (0.6, 0.582, 1.68), 0.07, G("#ff6f97", 2.5), fore_n)
        for z in (1.46, 1.9):
            box("sign_bar", (0.5, 0.02, 0.025), (0.72, 0.585, z), M("#e88aa8"), fore_n)
        box("sign_crack", (0.012, 0.01, 0.2), (0.98, 0.585, 1.62), M("#2a1530"), fore_n, rot=(0, 0.5, 0))
        # near arm: a mannequin arm with the crane hook strapped to its hand
        arm_f = pivot("arm_f", (0.12, -0.44, 2.22), body)
        sphere("shoulder_ball_f", 0.1, (0.12, -0.44, 2.22), M(DARK), arm_f)
        tube("upper_f", (0.12, -0.44, 2.22), (0.32, -0.5, 1.85), 0.075, M(MANNEQUIN), arm_f)
        box("joint_band_f", (0.06, 0.17, 0.17), (0.22, -0.47, 2.04), M(MANNEQUIN_LO), arm_f, rot=(0, 0.5, 0))
        fore_f = pivot("fore_f", (0.32, -0.5, 1.85), arm_f)
        sphere("elbow_f", 0.072, (0.32, -0.5, 1.85), M(MANNEQUIN_LO), fore_f)
        tube("forearm_f", (0.32, -0.5, 1.85), (0.66, -0.5, 1.74), 0.062, M(MANNEQUIN), fore_f)
        sphere("hand_f", 0.08, (0.74, -0.5, 1.72), M(MANNEQUIN), fore_f, scale=(1.3, 0.6, 1.0))
        tube("thumb_f", (0.72, -0.56, 1.74), (0.8, -0.58, 1.8), 0.022, M(MANNEQUIN), fore_f)
        for k in range(3):
            box("strap", (0.03, 0.13, 0.17), (0.66 + 0.05 * k, -0.5, 1.72), M("#3a2e26"), fore_f)
        cyl("pulley", 0.07, 0.06, (0.8, -0.5, 1.66), M(DARK), fore_f, rot=(math.pi / 2, 0, 0))
        rig.prism("hook", [(0.8, 1.6), (0.88, 1.54), (0.9, 1.34), (0.78, 1.24), (0.68, 1.3), (0.68, 1.38), (0.76, 1.32),
                           (0.83, 1.37), (0.81, 1.52), (0.76, 1.56)], 0.05, (0, -0.5, 0), M(YEL), fore_f)

    # scrap circling it, ready to rebuild what you break
    orbit = pivot("orbit", (0, 0, 1.9), root)
    scrap = []
    palette = ["#8a4a2b", "#6a6e72", "#a2463a", "#c9a24f", "#55595d"]
    for k in range(7):
        a = k * 2 * math.pi / 7
        r = 0.95 + 0.1 * (k % 2)
        p = (r * math.cos(a), r * math.sin(a), 1.75 + 0.35 * math.sin(a * 2))
        col = rig.rng.choice(palette)
        if mk2 and k in (1, 4):
            col = ["#2f8f8a", "#d9587a"][k // 4]          # mall fascia and shop-fitting scraps
        piece = box("scrap", (0.08 + 0.04 * (k % 3), 0.05, 0.06 + 0.03 * (k % 2)), p, M(col), orbit,
                    rot=(k, k * 0.7, k * 1.3))
        scrap.append((piece, p))
    if mk2:
        # a coat hanger in the orbit
        hp = (0.0, -1.0, 2.15)
        hanger = pivot("hanger", hp, orbit)
        rig.prism("hanger", [(-0.14, -0.05), (0.14, -0.05), (0.0, 0.05), (-0.12, -0.04), (0.12, -0.04), (0.0, 0.04)],
                  0.012, hp, M(CHROME), hanger)
        rig.prism("hanger_tri", [(-0.15, -0.055), (0.15, -0.055), (0.0, 0.055)], 0.01, hp, M(CHROME), hanger)
        torus("hanger_hook", 0.03, 0.008, (hp[0], hp[1], hp[2] + 0.085), M(CHROME), hanger, rot=(math.pi / 2, 0, 0))
        scrap.append((hanger, hp))

    def legs(t, swing=0.28):
        hip_f, knee_f, ankle_f = legs_["f"]
        hip_n, knee_n, ankle_n = legs_["n"]
        hip_n.rotation_euler.y = swing * math.sin(t)
        hip_f.rotation_euler.y = -swing * math.sin(t)
        kn = -0.4 * max(0.0, -math.cos(t))           # reverse joint: knees fold the other way
        kf = -0.4 * max(0.0, math.cos(t))
        knee_n.rotation_euler.y = kn
        knee_f.rotation_euler.y = kf
        ankle_n.rotation_euler.y = -(hip_n.rotation_euler.y + kn)
        ankle_f.rotation_euler.y = -(hip_f.rotation_euler.y + kf)

    def idle(i, n):
        t = rig.phase(i, n)
        body.location.z += 0.02 * math.sin(t)
        orbit.rotation_euler.z = t / 4
        head.rotation_euler.y = 0.04 * math.sin(t)
        core.scale = (1 + 0.12 * math.sin(2 * t),) * 3
        for k, s in enumerate(smoke):
            s.location.z += 0.04 * i
        if mk2 and i == 4:
            for e in eyes:
                e.scale = (1, 1, 0.2)

    def walk(i, n):
        t = rig.phase(i, n)
        if mk2:
            for w in wheels:
                w.rotation_euler.y = 2 * math.pi * i / n
            cart.rotation_euler.y = 0.02 * math.sin(2 * t)
            body.location.z -= 0.02 * abs(math.sin(2 * t))
            body.rotation_euler.y = 0.08
        else:
            legs(t)
            body.location.z -= 0.05 * abs(math.sin(t))
            body.rotation_euler.y = 0.1
        orbit.rotation_euler.z = t / 4
        arm_n.rotation_euler.y = 0.15 * math.sin(t)
        arm_f.rotation_euler.y = -0.15 * math.sin(t)

    def attack(i, n):
        # hook swipe from high to low, shield braced
        t = i / (n - 1)
        arm_f.rotation_euler.y = L(t, [(0, 0), (0.3, 1.6), (0.6, -1.0), (1, -0.4)])
        fore_f.rotation_euler.y = L(t, [(0, 0), (0.3, 0.5), (0.6, -0.4), (1, -0.1)])
        body.rotation_euler.y = L(t, [(0, 0), (0.3, -0.15), (0.6, 0.22), (1, 0.08)])
        root.location.x = L(t, [(0, 0), (0.3, -0.05), (0.6, 0.35), (1, 0.15)])
        arm_n.rotation_euler.y = L(t, [(0, 0), (0.3, 0.3), (1, 0.1)])
        orbit.rotation_euler.z = t
        if mk2:
            for w in wheels:
                w.rotation_euler.y = root.location.x / 0.1
        for e in eyes:
            e.scale = (1.4, 1.4, 1.4)

    def hurt(i, n):
        k = 1.0 if i == 0 else 0.5
        body.rotation_euler.y = -0.2 * k
        root.location.x = -0.12 * k
        head.rotation_euler.y = -0.25 * k
        core.scale = (1.4, 1.4, 1.4)
        for piece, p in scrap:
            piece.location = (p[0] * (1 + 0.25 * k), p[1] * (1 + 0.25 * k), p[2])

    def skill(i, n):
        # Reclaim: the scrap swarms in and bolts itself back on
        t = i / (n - 1)
        pull = L(t, [(0, 0), (0.6, 0.85), (1, 1)])
        for piece, p in scrap:
            piece.location = (p[0] * (1 - pull * 0.7), p[1] * (1 - pull * 0.7), p[2] + (2.0 - p[2]) * pull * 0.5)
        core.scale = (1 + pull,) * 3
        body.location.z += 0.08 * pull
        for e in eyes:
            e.scale = (1 + pull,) * 3

    def ko(i, n):
        if mk2:
            # slumps into its own trolley, which tips forward onto its bumper
            cart.rotation_euler.y = 0.12
            body.location.z -= 0.55
            body.location.x -= 0.1
            body.rotation_euler.y = 0.5
            head.rotation_euler.y = 0.6
            arm_n.rotation_euler.y = -0.5
            arm_f.rotation_euler.y = -0.2
            fore_f.rotation_euler.y = 0.6
        else:
            hip_f, knee_f, ankle_f = legs_["f"]
            hip_n, knee_n, ankle_n = legs_["n"]
            hip_n.rotation_euler.y = -0.9
            hip_f.rotation_euler.y = -0.7
            knee_n.rotation_euler.y = -1.3
            knee_f.rotation_euler.y = -1.2
            body.location.z -= 0.85
            body.rotation_euler.y = 0.45
            head.rotation_euler.y = 0.6
            arm_n.rotation_euler.y = -0.8
            arm_f.rotation_euler.y = -0.6
        core.scale = (0.4, 0.4, 0.4)
        for e in eyes:
            e.scale = (0.1, 0.1, 0.1)
        for piece, p in scrap:
            piece.location = (p[0] * 0.8, p[1] * 0.8, 0.08)

    name = "reclaimer_mk2" if mk2 else "reclaimer"
    excl = ("scrap", "smoke", "exhaust", "hook", "pulley", "door", "forearm", "upper_n", "thigh", "hip", "knee", "toe",
            "shin", "piston", "pelvis")
    if mk2:
        excl += ("sign", "strap", "hand_", "thumb", "elbow", "hanger", "cart", "basket", "handle", "price_tag",
                 "tag_string")
    rig.render_character(name, [("idle", 6, idle), ("walk", 8, walk), ("attack", 5, attack),
                                ("hurt", 2, hurt), ("skill", 4, skill), ("ko", 1, ko)],
                         fps=10, height_px=704, yaw=25,
                         portrait=rig.above(1.62, exclude=excl), portrait_yaw=30)


if "--mk2" in rig.ARGS:
    build(mk2=True)
elif "--mk1" in rig.ARGS:
    build(mk2=False)
else:
    build(mk2=False)
    build(mk2=True)
