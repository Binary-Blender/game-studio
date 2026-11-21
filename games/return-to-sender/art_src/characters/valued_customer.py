"""Valued Customer, the Drowned Mall's host AI: a cheerful teal-and-cream
information kiosk on castors with a CRT head whose screen face never stops
smiling, white mascot gloves, a receipt curling out of its chest and a pink
balloon tied to its head.

Also builds `valued_customer_boss` (render with `-- --boss`; `render.sh
valued_customer` renders both): the host AI unleashed, a towering display stand
on escalator-tread tracks, crowned with screens, hung with price tags, the same
face grinning far too wide, a price-gun arm and a giant glove."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

TEAL, TEAL_LO, PINK, PINK_LO = "#2f8f8a", "#246f6b", "#d9587a", "#b04463"
CREAM, CREAM_LO, CHROME, DARK, GOLD = "#efe4cc", "#d3c6a8", "#c3c9cc", "#22252b", "#c9a24f"
GLOVE = "#f4f1ea"
L = rig.keys
TURN = math.radians(-35)          # heads turn toward whoever they're greeting


def arc_pts(r, thick, a0, a1, steps=10):
    """A thick arc (outer edge then inner edge), angles in degrees, in (u, v)."""
    outer = [(math.cos(math.radians(a)) * r, math.sin(math.radians(a)) * r)
             for a in [a0 + (a1 - a0) * k / steps for k in range(steps + 1)]]
    inner = [(math.cos(math.radians(a)) * (r - thick), math.sin(math.radians(a)) * (r - thick))
             for a in [a1 - (a1 - a0) * k / steps for k in range(steps + 1)]]
    return outer + inner


def circle_pts(r, n=16, sy=1.0):
    return [(math.cos(k * 2 * math.pi / n) * r, math.sin(k * 2 * math.pi / n) * r * sy) for k in range(n)]


def face(par, x, zc, s, ink, mood="happy"):
    """Screen face on a +X facing screen at height zc, scale s (1 = 0.4 m wide screen).
    Returns (eyes, mouth_closed, mouth_open) handles. Everything is left-right symmetric."""
    eyes = []
    for dy in (-0.09 * s, 0.09 * s):
        if mood == "happy":
            pts = arc_pts(0.045 * s, 0.018 * s, 20, 160)            # ^ ^ smiling eyes
            e = rig.flat("face_eye", pts, (x, dy, zc + 0.04 * s), ink, par, face="+X")
        else:
            # narrowed eyes under slanted brows: wide, flat, and a brow that dips to the middle
            e = rig.flat("face_eye", rect_pts(0.07 * s, 0.03 * s), (x, dy, zc + 0.035 * s), ink, par, face="+X")
            inward = -1 if dy < 0 else 1
            rig.flat("face_brow", [(-0.05 * s, 0.0), (0.05 * s, 0.0), (0.05 * s, 0.016 * s), (-0.05 * s, 0.016 * s)],
                     (x, dy, zc + 0.085 * s), ink, par, face="+X").rotation_euler.y = 0.45 * inward
        eyes.append(e)
    # cheeks
    for dy in (-0.15 * s, 0.15 * s):
        rig.flat("face_cheek", circle_pts(0.026 * s, sy=0.7), (x, dy, zc - 0.03 * s), M(PINK if mood == "happy" else
                                                                                       "#7a1f3a"), par, face="+X")
    span = 70 if mood == "happy" else 85
    mouth = rig.flat("face_smile", arc_pts(0.1 * s, 0.02 * s, -90 - span, -90 + span),
                     (x, 0, zc + 0.02 * s), ink, par, face="+X")
    open_pts = [(math.cos(math.radians(a)) * 0.1 * s, math.sin(math.radians(a)) * 0.1 * s - 0.0 * s)
                for a in range(-180 + (10 if mood == "happy" else 0), 1 - (10 if mood == "happy" else 0), 15)]
    mouth_open = rig.flat("face_open", open_pts, (x, 0, zc + 0.0), ink, par, face="+X")
    if mood != "happy":
        # teeth: a row of tiny cream squares across the open grin
        for k in range(5):
            rig.flat("face_tooth", rect_pts(0.022 * s, 0.022 * s), (x + 0.002, (k - 2) * 0.034 * s, zc - 0.012 * s),
                     M(CREAM), mouth_open, face="+X")
    mouth_open.scale = (0, 0, 0)
    return eyes, mouth, mouth_open


rect_pts = rig.rect_pts


def tag(name, loc, w, paper, par, string_len=0.12, face="-Y", ink=None, hang=True):
    """A price tag: pointed top with a punched hole, hung on a string (mirror-safe)."""
    h = w * 1.5
    pts = [(-w / 2, -h / 2), (w / 2, -h / 2), (w / 2, h * 0.22), (0, h / 2), (-w / 2, h * 0.22)]
    p = pivot(name, (loc[0], loc[1], loc[2] + h / 2 + string_len), par)
    rig.flat(name + "_card", pts, loc, paper, p, face)
    off = (0, -0.004, 0) if face == "-Y" else (0.004, 0, 0)
    rig.flat(name + "_hole", circle_pts(w * 0.09, 10), (loc[0] + off[0], loc[1] + off[1], loc[2] + h * 0.28), M(DARK),
             p, face)
    if ink is not None:
        rig.flat(name + "_band", rect_pts(w * 0.6, h * 0.08), (loc[0] + off[0], loc[1] + off[1], loc[2] - h * 0.05), ink,
                 p, face)
        rig.flat(name + "_band2", rect_pts(w * 0.4, h * 0.08), (loc[0] + off[0], loc[1] + off[1], loc[2] - h * 0.22),
                 ink, p, face)
    if hang:
        tube(name + "_string", (loc[0], loc[1], loc[2] + h * 0.3), (loc[0], loc[1], loc[2] + h / 2 + string_len), 0.004,
             M("#8a7a5a"), p)
    return p


def glove(name, loc, s, par, mat=None, fist=False):
    """A four-fingered white mascot glove, palm facing -Y, fingers up."""
    mat = mat or M(GLOVE)
    x, y, z = loc
    sphere(name + "_palm", 0.07 * s, (x, y, z), mat, par, scale=(1.0, 0.7, 1.05))
    torus(name + "_cuff", 0.06 * s, 0.022 * s, (x, y, z - 0.07 * s), mat, par)
    if fist:
        sphere(name + "_knuckles", 0.06 * s, (x + 0.02 * s, y, z + 0.05 * s), mat, par, scale=(1.1, 0.8, 0.7))
    else:
        for k in range(3):
            dx = (k - 1) * 0.04 * s
            tube(name + "_finger", (x + dx, y, z + 0.04 * s), (x + dx * 1.3, y, z + 0.13 * s), 0.02 * s, mat, par)
            sphere(name + "_tip", 0.021 * s, (x + dx * 1.3, y, z + 0.13 * s), mat, par)
    tube(name + "_thumb", (x - 0.05 * s, y - 0.01 * s, z), (x - 0.11 * s, y - 0.02 * s, z + 0.05 * s), 0.02 * s, mat, par)
    for k in range(3):
        box(name + "_line", (0.004 * s, 0.002, 0.05 * s), (x + (k - 1) * 0.025 * s, y - 0.05 * s, z + 0.02 * s),
            M(CREAM_LO), par)


# ---------------------------------------------------------------------------------------
# The NPC
# ---------------------------------------------------------------------------------------

def build_npc():
    rig.begin(seed=83)
    root = pivot("root", (0, 0, 0))
    body = pivot("body", (0, 0, 0), root)
    # base on castors
    cyl("base", 0.34, 0.1, (0, 0, 0.11), M(DARK), body, bevel=0.02)
    for k in range(3):
        a = math.pi / 6 + k * 2 * math.pi / 3
        sphere("castor", 0.05, (0.26 * math.cos(a), 0.26 * math.sin(a), 0.05), M("#3a3d44"), body)
        box("castor_fork", (0.03, 0.06, 0.04), (0.26 * math.cos(a), 0.26 * math.sin(a), 0.08), M(CHROME), body)
    # pedestal: teal, a pink band, a chrome kick plate
    cone("pedestal", 0.3, 0.22, 0.9, (0, 0, 0.61), M(TEAL), body, verts=32)
    cyl("kick", 0.31, 0.06, (0, 0, 0.19), M(CHROME), body)
    cyl("band", 0.27, 0.08, (0, 0, 0.58), M(PINK), body)
    cyl("band_hi", 0.255, 0.025, (0, 0, 0.83), M(CREAM), body)
    # receipt printer on the chest, a receipt curling out
    box("printer", (0.12, 0.22, 0.12), (0.22, -0.08, 0.92), M(CREAM), body, bevel=0.02, rot=(0, 0, TURN * 0.6))
    box("printer_slot", (0.02, 0.15, 0.015), (0.285, -0.12, 0.9), M(DARK), body, rot=(0, 0, TURN * 0.6))
    receipt = pivot("receipt", (0.29, -0.12, 0.89), body)
    for k in range(5):
        box("receipt", (0.012, 0.11, 0.07), (0.3 + 0.012 * k, -0.12 - 0.004 * k, 0.86 - 0.065 * k), M("#f7f2e4"),
            receipt, rot=(0, -0.15 * k, TURN * 0.6))
    rig.star("logo", (0.05, -0.265, 0.6), 0.06, M(CREAM), body)
    # neck + CRT head, turned toward the viewer
    tube("neck", (0, 0, 1.06), (0, 0, 1.2), 0.06, M(CHROME), body)
    cyl("collar", 0.14, 0.04, (0, 0, 1.06), M(PINK), body)
    head = pivot("head", (0, 0, 1.2), body)
    box("crt", (0.38, 0.56, 0.44), (-0.02, 0, 1.46), M(CREAM), head, bevel=0.07)
    box("crt_back", (0.2, 0.4, 0.3), (-0.24, 0, 1.46), M(CREAM_LO), head, bevel=0.06)
    box("bezel", (0.03, 0.5, 0.38), (0.17, 0, 1.46), M(DARK), head, bevel=0.03)
    screen = box("screen", (0.03, 0.44, 0.32), (0.18, 0, 1.46), G("#bdf3f0", 1.5), head, bevel=0.03)
    eyes, mouth, mouth_open = face(head, 0.2, 1.46, 1.0, M("#14403e"))
    for k in range(3):
        box("scanline", (0.004, 0.42, 0.006), (0.198, 0, 1.36 + k * 0.1), M("#8fd9d4"), head)
    cyl("dial", 0.03, 0.03, (0.12, -0.29, 1.34), M(PINK), head, rot=(math.pi / 2, 0, 0))
    cyl("dial2", 0.022, 0.03, (0.12, -0.29, 1.42), M(GOLD), head, rot=(math.pi / 2, 0, 0))
    head.rotation_euler.z = TURN
    # balloon on a string from the head
    bal = pivot("balloon", (-0.15, 0.1, 1.68), head)
    tube("balloon_string", (-0.15, 0.1, 1.68), (-0.28, 0.2, 2.02), 0.004, M("#8a7a5a"), bal)
    sphere("balloon", 0.12, (-0.3, 0.2, 2.13), M(PINK), bal, scale=(0.95, 0.95, 1.12))
    cone("balloon_knot", 0.02, 0.0, 0.03, (-0.29, 0.2, 2.005), M(PINK_LO), bal)
    sphere("balloon_shine", 0.025, (-0.27, 0.1, 2.2), M("#f4a3b8"), bal)

    # arms: chrome tubes, mascot gloves; the near one waves
    arms = {}
    for side, y in (("n", -0.25), ("f", 0.25)):
        sh = pivot(f"arm_{side}", (0.02, y, 0.98), body)
        sphere(f"shoulder_{side}", 0.06, (0.02, y, 0.98), M(PINK), sh)
        tube(f"upper_{side}", (0.02, y, 0.98), (0.12, y * 1.25, 0.78), 0.025, M(CHROME), sh)
        fore = pivot(f"fore_{side}", (0.12, y * 1.25, 0.78), sh)
        tube(f"forearm_{side}", (0.12, y * 1.25, 0.78), (0.3, y * 1.3, 0.8), 0.023, M(CHROME), fore)
        glove(f"glove_{side}", (0.34, y * 1.3, 0.84), 0.9, fore)
        arms[side] = (sh, fore)
    # a price tag on the far wrist: everything here has a price
    tag("wrist_tag", (0.25, 0.36, 0.66), 0.06, M(CREAM), arms["f"][1], string_len=0.05, ink=M(PINK))

    def idle(i, n):
        t = rig.phase(i, n)
        body.location.z += 0.01 * math.sin(t)
        head.rotation_euler.y = 0.03 * math.sin(t)
        bal.rotation_euler.x = 0.06 * math.sin(t)
        bal.rotation_euler.y = 0.05 * math.cos(t)
        sh, fore = arms["n"]
        sh.rotation_euler.y = -0.1 + 0.05 * math.sin(t)
        receipt.rotation_euler.y = 0.05 * math.sin(t)
        if i == 4:
            for e in eyes:
                e.scale = (1, 1, 0.2)

    def talk(i, n):
        t = rig.phase(i, n)
        idle(i % 6, 6)
        if i % 2 == 0:
            mouth.scale = (0, 0, 0)
            mouth_open.scale = (1, 1, 1)
        sh, fore = arms["n"]
        sh.rotation_euler.y = L(i / (n - 1), [(0, -0.4), (0.5, -1.2), (1, -0.6)])
        sh.rotation_euler.x = 0.2
        fore.rotation_euler.y = -0.6 + 0.3 * math.sin(2 * t)
        head.rotation_euler.y = 0.05 * math.sin(2 * t)

    rig.render_character("valued_customer", [("idle", 6, idle), ("talk", 4, talk)], fps=8,
                         portrait=rig.above(1.15, exclude=("balloon", "glove", "forearm", "upper", "wrist_tag",
                                                           "receipt", "shoulder")),
                         portrait_yaw=45)


# ---------------------------------------------------------------------------------------
# The boss
# ---------------------------------------------------------------------------------------

def build_boss():
    rig.begin(seed=89)
    root = pivot("root", (0, 0, 0))
    SCREEN_HOT = "#ff5f8c"
    BCREAM, BCREAM_LO = "#e3d4b4", "#c4b493"        # grubbier than the kiosk: it's been down here a while
    # escalator-tread tracks
    treads = []
    for y in (-0.6, 0.6):
        tr = pivot("track", (0, y, 0.3), root)
        box("track_body", (1.5, 0.34, 0.48), (0, y, 0.26), M("#3a3d44"), tr, bevel=0.2)
        box("track_cover", (1.15, 0.36, 0.11), (0, y, 0.49), M(TEAL_LO), tr, bevel=0.04)
        box("comb", (0.07, 0.38, 0.07), (0.72, y, 0.47), M("#e0b43a"), tr, bevel=0.01)
        for k in range(4):
            cyl("roller", 0.085, 0.38, (-0.52 + 0.35 * k, y, 0.2), M("#5a5f66"), tr, rot=(math.pi / 2, 0, 0))
        steps = []
        for k in range(10):
            st = box("step", (0.12, 0.37, 0.05), (-0.7 + 0.15 * k, y, 0.53), M("#a9aea6"), tr, bevel=0.006)
            box("step_groove", (0.1, 0.375, 0.012), (-0.7 + 0.15 * k, y, 0.56), M("#6e747a"), st)
            steps.append(st)
        treads.append((tr, steps))

    tower = pivot("tower", (0, 0, 0.6), root)
    # plinth with escalator handrails along it, a flood line and weed at its foot
    plinth = box("plinth", (1.2, 0.96, 0.55), (0, 0, 0.85), M(TEAL), tower, bevel=0.06)
    box("plinth_trim", (1.22, 0.98, 0.08), (0, 0, 1.1), M(PINK), tower, bevel=0.02)
    box("plinth_kick", (1.22, 0.98, 0.06), (0, 0, 0.6), M(CHROME), tower, bevel=0.02)
    box("flood_line", (1.215, 0.975, 0.1), (0, 0, 0.7), M("#3d5a4a"), tower)
    for y in (-0.5, 0.5):
        tube("handrail", (-0.56, y, 1.17), (0.56, y, 1.17), 0.04, M("#1a1b1f"), tower)
        for x in (-0.58, 0.58):
            sphere("handrail_end", 0.06, (x, y, 1.13), M("#1a1b1f"), tower)
    rig.star("plinth_star", (-0.3, -0.486, 0.9), 0.12, M(CREAM), tower)
    rig.star("plinth_star2", (0.3, -0.486, 0.9), 0.12, M(CREAM), tower)
    rig.diamond("plinth_dia", (0.0, -0.486, 0.9), 0.11, M(GOLD), tower)
    rig.weather(plinth, tower, faces=("-Y", "+X"), rust=2, scuffs=0)
    # display cabinet: a lit shop window
    cab = box("cabinet", (0.95, 0.82, 0.95), (-0.05, 0, 1.65), M(BCREAM), tower, bevel=0.06)
    box("window", (0.7, 0.02, 0.62), (-0.05, -0.415, 1.68), M("#1e3a3c"), tower, bevel=0.01)
    box("window_glow", (0.66, 0.025, 0.57), (-0.05, -0.416, 1.68), G("#9ad8cf", 0.7), tower)
    for k, (x, z, c) in enumerate([(-0.27, 1.5, PINK), (-0.05, 1.56, GOLD), (0.17, 1.48, TEAL_LO)]):
        box("goods", (0.15, 0.03, 0.22 + 0.06 * k), (x, -0.43, z), M(c), tower, bevel=0.01)
    box("window_frame", (0.74, 0.035, 0.04), (-0.05, -0.425, 1.995), M(CHROME), tower)
    box("window_frame2", (0.74, 0.035, 0.04), (-0.05, -0.425, 1.365), M(CHROME), tower)
    rig.streaks(cab, tower, "-Y", n=3, color="#8f8466", length=0.3)
    rig.weather(cab, tower, faces=("+X",), rust=2, scuffs=0)
    # dangling price tags
    tags = []
    for k, (x, y, z) in enumerate([(-0.46, -0.51, 0.86), (0.44, -0.51, 0.82), (0.32, -0.43, 1.2), (-0.4, -0.43, 1.22),
                                   (0.46, -0.1, 1.17), (0.38, -0.42, 2.0)]):
        tags.append(tag(f"ptag{k}", (x, y, z), 0.09, M(CREAM if k % 2 else "#f2d36b"), tower, string_len=0.06,
                        ink=M(PINK_LO)))

    # head: a big CRT with the face, grinning far too wide
    head = pivot("head", (0, 0, 2.12), tower)
    tube("neck", (0, 0, 2.08), (0, 0, 2.22), 0.13, M(CHROME), head)
    crt = box("crt", (0.6, 1.0, 0.78), (-0.02, 0, 2.62), M(BCREAM), head, bevel=0.1)
    box("crt_back", (0.35, 0.72, 0.55), (-0.38, 0, 2.62), M(BCREAM_LO), head, bevel=0.08)
    box("bezel", (0.04, 0.9, 0.68), (0.28, 0, 2.62), M(DARK), head, bevel=0.04)
    box("screen", (0.04, 0.82, 0.6), (0.29, 0, 2.62), G(SCREEN_HOT, 1.35), head, bevel=0.04)
    eyes, mouth, mouth_open = face(head, 0.315, 2.62, 1.95, M("#3a0b19"), mood="grin")
    for k in range(4):
        box("scanline", (0.004, 0.78, 0.01), (0.312, 0, 2.39 + k * 0.15), M("#ffa0b9"), head)
    glitch = box("glitch", (0.006, 0.7, 0.13), (0.318, 0.04, 2.72), M("#f7f2e4"), head)
    glitch.scale = (0, 0, 0)
    crack = rig.flat("crack", [(-0.3, 0.12), (-0.06, 0.0), (0.0, 0.18), (0.12, -0.06), (0.33, 0.06), (0.1, -0.14),
                               (0.0, 0.04), (-0.1, -0.1)], (0.32, 0, 2.66), M("#1a0910"), head, face="+X")
    crack.scale = (0, 0, 0)
    # marquee bulbs along the top front edge
    bulbs = []
    for k in range(7):
        y = -0.42 + 0.14 * k
        cyl("bulb_socket", 0.035, 0.04, (0.27, y, 3.0), M(GOLD), head)
        bulbs.append(sphere("bulb", 0.04, (0.27, y, 3.045), G("#fff1b0", 3.0), head))
    rig.weather(crt, head, faces=("-Y",), rust=2, scuffs=0, scale=1.4)
    # crown: one giant price tag on a hook, swinging
    tube("hook_post", (-0.1, 0, 3.0), (-0.1, 0, 3.22), 0.03, M(CHROME), head)
    crown = tag("crown", (-0.1, -0.06, 3.42), 0.34, M("#f2d36b"), head, string_len=0.0, face="-Y", ink=M(PINK_LO),
                hang=False)
    crown.location.z -= 0.05
    head.rotation_euler.z = TURN * 0.75

    # satellite screens on stalks around the head, turned to the viewer
    sats = []
    for k, (x, y, z, w, sym) in enumerate([(-0.15, -0.72, 2.4, 0.38, "star"), (-0.1, 0.95, 2.95, 0.34, "dia"),
                                           (-0.32, -0.62, 3.05, 0.3, "tag"), (0.0, 0.9, 2.4, 0.3, "star")]):
        sp = pivot(f"sat{k}", (-0.2, y * 0.35, 2.15), tower)
        tube("sat_stalk", (-0.2, y * 0.35, 2.1), (x, y, z), 0.035, M(CHROME), sp)
        box("sat_box", (w, 0.14, w * 0.78), (x, y, z), M(DARK), sp, bevel=0.03)
        box("sat_screen", (w * 0.84, 0.02, w * 0.62), (x, y - 0.065, z), G(SCREEN_HOT, 1.15), sp)
        sl = (x, y - 0.08, z)
        if sym == "star":
            rig.star("sat_sym", sl, w * 0.24, M("#fff4e0"), sp)
        elif sym == "dia":
            rig.diamond("sat_sym", sl, w * 0.42, M("#fff4e0"), sp)
        else:
            hw = w * 0.17
            rig.flat("sat_sym", [(-hw, -hw * 1.2), (hw, -hw * 1.2), (hw, hw * 0.4), (0, hw * 1.2), (-hw, hw * 0.4)], sl,
                     M("#fff4e0"), sp)
        sp.rotation_euler.z = 0.3
        sats.append(sp)

    # near arm: escalator-handrail arm with a price gun
    arm_n = pivot("arm_n", (0.15, -0.58, 1.85), tower)
    sphere("shoulder_n", 0.15, (0.15, -0.58, 1.85), M(PINK), arm_n)
    tube("upper_n", (0.15, -0.58, 1.85), (0.38, -0.72, 1.45), 0.09, M("#1a1b1f"), arm_n)
    for k in range(3):
        f = (k + 0.5) / 3
        torus("rail_ring", 0.095, 0.015, (0.15 + 0.23 * f, -0.58 - 0.14 * f, 1.85 - 0.4 * f), M(CHROME), arm_n,
              rot=(0, -0.5, 0))
    fore_n = pivot("fore_n", (0.38, -0.72, 1.45), arm_n)
    sphere("elbow_n", 0.11, (0.38, -0.72, 1.45), M(CHROME), fore_n)
    tube("forearm_n", (0.38, -0.72, 1.45), (0.68, -0.74, 1.5), 0.08, M("#1a1b1f"), fore_n)
    # the price gun: cream body, pink grip, a roll of tags, a long nozzle
    box("gun_body", (0.56, 0.24, 0.3), (0.88, -0.74, 1.6), M(CREAM), fore_n, bevel=0.07)
    box("gun_grip", (0.16, 0.18, 0.34), (0.75, -0.74, 1.4), M(PINK), fore_n, bevel=0.05, rot=(0, 0.25, 0))
    cyl("gun_roll", 0.14, 0.18, (0.82, -0.74, 1.8), M("#f2d36b"), fore_n, rot=(math.pi / 2, 0, 0))
    cyl("gun_roll_core", 0.055, 0.19, (0.82, -0.74, 1.8), M(DARK), fore_n, rot=(math.pi / 2, 0, 0))
    box("gun_nozzle", (0.22, 0.14, 0.1), (1.24, -0.74, 1.55), M("#8a8f96"), fore_n, bevel=0.02)
    box("gun_stripe", (0.4, 0.245, 0.05), (0.88, -0.74, 1.6), M(PINK_LO), fore_n)
    shots = []
    for k in range(3):
        s = tag(f"shot{k}", (1.45 + 0.24 * k, -0.74, 1.56 + 0.05 * k), 0.12, M("#f2d36b"), root, hang=False,
                ink=M(PINK_LO))
        s.scale = (0, 0, 0)
        shots.append(s)

    # far arm: a giant mascot glove
    arm_f = pivot("arm_f", (0.1, 0.58, 1.9), tower)
    sphere("shoulder_f", 0.14, (0.1, 0.58, 1.9), M(PINK), arm_f)
    tube("upper_f", (0.1, 0.58, 1.9), (0.42, 0.7, 1.58), 0.08, M(CHROME), arm_f)
    fore_f = pivot("fore_f", (0.42, 0.7, 1.58), arm_f)
    sphere("elbow_f", 0.09, (0.42, 0.7, 1.58), M(CHROME), fore_f)
    tube("forearm_f", (0.42, 0.7, 1.58), (0.66, 0.72, 1.86), 0.07, M(CHROME), fore_f)
    glove("bigglove", (0.72, 0.72, 2.0), 3.0, fore_f)

    # Special Offer flash: a starburst behind the head
    burst = pivot("burst", (-0.25, 0.35, 2.85), root)
    pts = []
    for k in range(24):
        a = math.pi / 2 + k * math.pi / 12
        rr = 0.78 if k % 2 == 0 else 0.5
        pts.append((math.cos(a) * rr, math.sin(a) * rr))
    rig.flat("burst_rays", pts, (-0.25, 0.35, 2.85), G("#ffb3c8", 1.6), burst)
    rig.flat("burst_core", circle_pts(0.4, 24), (-0.25, 0.34, 2.85), G("#fff1b0", 1.6), burst)
    burst.rotation_euler.z = math.radians(25)
    burst.scale = (0, 0, 0)

    def blink_bulbs(i):
        for k, b in enumerate(bulbs):
            b.scale = (1, 1, 1) if (i + k) % 3 else (0.4, 0.4, 0.4)

    def roll_steps(off):
        for tr, steps in treads:
            for st in steps:
                st.location.x += off

    def idle(i, n):
        t = rig.phase(i, n)
        tower.location.z += 0.03 * math.sin(t)
        head.rotation_euler.y = 0.04 * math.sin(t)
        head.rotation_euler.x = 0.03 * math.sin(t + 1)
        crown.rotation_euler.y = 0.1 * math.sin(t)
        for k, sp in enumerate(sats):
            sp.rotation_euler.y = 0.05 * math.sin(t + k)
        for k, tg in enumerate(tags):
            tg.rotation_euler.x = 0.12 * math.sin(t + k)
        arm_n.rotation_euler.y = 0.05 * math.sin(t)
        arm_f.rotation_euler.y = -0.06 * math.sin(t)
        fore_f.rotation_euler.y = 0.08 * math.sin(t + 1)
        roll_steps(0.15 * i / n)
        blink_bulbs(i)
        if i == 4:
            for e in eyes:
                e.scale = (1, 1, 0.15)

    def attack(i, n):
        # Price Check: the gun swings up, levels, and fires a volley of tags
        t = i / (n - 1)
        arm_n.rotation_euler.y = L(t, [(0, 0), (0.3, -0.45), (0.55, 0.05), (1, 0.0)])
        fore_n.rotation_euler.y = L(t, [(0, 0), (0.3, -0.25), (0.55, 0.05), (1, 0)])
        tower.rotation_euler.y = L(t, [(0, 0), (0.3, -0.06), (0.55, 0.06), (1, 0.02)])
        root.location.x = L(t, [(0, 0), (0.55, 0.15), (1, 0.05)])
        crown.rotation_euler.y = L(t, [(0, 0), (0.3, 0.2), (0.55, -0.2), (1, 0)])
        mouth.scale = (0, 0, 0)
        mouth_open.scale = (1, 1, 1)
        for k, s in enumerate(shots):
            if i >= 2 and k <= i - 2:
                s.scale = (1, 1, 1)
                s.rotation_euler.y = 0.6 * (k + 1) * (1 if k % 2 else -1)
        blink_bulbs(i)

    def hurt(i, n):
        k = 1.0 if i == 0 else 0.5
        tower.rotation_euler.y = -0.12 * k
        root.location.x = -0.12 * k
        head.rotation_euler.y = -0.18 * k
        crown.rotation_euler.y = 0.35 * k
        glitch.scale = (1, 1, 1) if i == 0 else (1, 1, 0.4)
        glitch.location.z += -0.15 * i
        for e in eyes:
            e.scale = (1, 1, 1.6)
        for kk, tg in enumerate(tags):
            tg.rotation_euler.x = 0.5 * k * (1 if kk % 2 else -1)
        for kk, sp in enumerate(sats):
            sp.rotation_euler.y = -0.15 * k * (kk % 2 * 2 - 1)

    def skill(i, n):
        # Special Offer: every screen and bulb flares, arms thrown wide, a pink flash
        t = i / (n - 1)
        up = L(t, [(0, 0), (0.5, 1), (1, 0.6)])
        arm_n.rotation_euler.y = -0.7 * up
        arm_n.rotation_euler.x = 0.3 * up
        arm_f.rotation_euler.y = -0.9 * up
        arm_f.rotation_euler.x = -0.3 * up
        tower.location.z += 0.1 * up
        head.rotation_euler.y = -0.1 * up
        crown.rotation_euler.y = -0.25 * up
        mouth.scale = (0, 0, 0)
        mouth_open.scale = (1, 1, 1)
        s = up * (1.0 if i in (1, 2) else 0.5)
        burst.scale = (s, s, s)
        burst.rotation_euler.y = 0.2 * i
        for kk, sp in enumerate(sats):
            sp.rotation_euler.y = 0.15 * up * (kk % 2 * 2 - 1)
            sp.location.z += 0.08 * up
        for b in bulbs:
            b.scale = (1.4, 1.4, 1.4)
        for kk, tg in enumerate(tags):
            tg.rotation_euler.x = 0.9 * up * (1 if kk % 2 else -1)

    def ko(i, n):
        tower.rotation_euler.y = 0.2
        tower.rotation_euler.x = 0.05
        tower.location.z -= 0.12
        tower.location.x -= 0.15
        head.rotation_euler.y = 0.45
        crown.rotation_euler.y = 0.7
        arm_n.rotation_euler.y = 0.45
        fore_n.rotation_euler.y = 0.2
        arm_f.rotation_euler.y = 0.4
        for e in eyes:
            e.scale = (0.3, 0.3, 0.3)
        crack.scale = (1, 1, 1)
        for kk, sp in enumerate(sats):
            sp.rotation_euler.y = 0.5 + 0.2 * kk
        for b in bulbs:
            b.scale = (0.4, 0.4, 0.4)

    rig.render_character("valued_customer_boss", [("idle", 6, idle), ("attack", 5, attack), ("hurt", 2, hurt),
                                                  ("skill", 4, skill), ("ko", 1, ko)],
                         fps=10, yaw=25,
                         portrait=rig.above(2.2, exclude=("sat", "upper", "shoulder", "bigglove", "forearm", "elbow",
                                                          "arm", "gun", "shot", "crown", "hook")),
                         portrait_yaw=40)


if "--boss" in rig.ARGS:
    build_boss()
elif "--npc" in rig.ARGS:
    build_npc()
else:
    build_npc()
    build_boss()
