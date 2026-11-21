"""Line soldier: a generic trench bot, years in the same hole. A boxy body with a
field-radio pack, a flat pot helmet over round goggle eyes, a breather snout with
a hose, puttee-wrapped legs, and a carbine slung on its back.

Two paints from one model: `line_soldier` is the Line (olive, a cream disc mark)
and `line_soldier_other` is the Other Line (slate blue, brick trim, a cream
diamond mark). Render one with `-- --line` or `-- --other`; no flag renders both."""
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(sys.argv[sys.argv.index("-P") + 1])))
import rig  # noqa: E402
from rig import G, M, box, cone, cyl, pivot, sphere, torus, tube  # noqa: E402

L = rig.keys
SIDES = {
    "line": dict(name="line_soldier", paint="#6b6a3e", hi="#7c7a49", lo="#53522f", trim="#8a7a4a",
                 eye="#ffb347", mark="disc", seed=404),
    "other": dict(name="line_soldier_other", paint="#4f6378", hi="#5f758b", lo="#3c4c5d", trim="#a8503a",
                  eye="#9fe3ff", mark="diamond", seed=405),
}
IRON, DARK, CREAM, STEEL, WRAP, STOCK = "#33363a", "#1e2022", "#ddd5b8", "#8d8f84", "#8a7e62", "#6e4d33"


def build(side):
    P = SIDES[side]
    rig.begin(seed=P["seed"])
    PAINT, HI, LO, TRIM = P["paint"], P["hi"], P["lo"], P["trim"]
    root = pivot("root", (0, 0, 0))
    HIP = 0.78

    legs = {}
    for s, y in (("f", 0.12), ("n", -0.12)):
        hip = pivot(f"hip_{s}", (0, y, HIP), root)
        tube(f"thigh_{s}", (0, y, HIP), (0.03, y, 0.44), 0.06, M(LO), hip)
        knee = pivot(f"knee_{s}", (0.03, y, 0.44), hip)
        sphere(f"knee_{s}", 0.06, (0.03, y, 0.44), M(IRON), knee)
        tube(f"shin_{s}", (0.03, y, 0.44), (0.0, y, 0.1), 0.055, M(WRAP), knee)
        for k in range(4):
            torus(f"puttee_{s}", 0.057, 0.008, (0.024 - 0.006 * k, y, 0.38 - 0.075 * k), M("#6f654c"), knee,
                  rot=(0, 0.25, 0))
        box(f"boot_{s}", (0.22, 0.12, 0.09), (0.04, y, 0.045), M(DARK), knee, bevel=0.025)
        legs[s] = (hip, knee)

    body = pivot("body", (0, 0, HIP), root)
    torso = box("torso", (0.34, 0.36, 0.5), (0.0, 0, HIP + 0.3), M(PAINT), body, bevel=0.06)
    box("chest_plate", (0.06, 0.3, 0.26), (0.17, 0, HIP + 0.38), M(HI), body, bevel=0.02)
    box("belt", (0.36, 0.38, 0.06), (0.0, 0, HIP + 0.08), M(IRON), body, bevel=0.015)
    for x in (0.08, -0.06):
        box("pouch", (0.09, 0.05, 0.08), (x, -0.2, HIP + 0.08), M(TRIM), body, bevel=0.012)
    rig.weather(torso, body, faces=("-Y",), rust=3, base=HI, scuffs=3, scale=0.7, inset=0.12)
    # field radio on the back, aerial whipping up
    pack = pivot("pack", (-0.2, 0, HIP + 0.3), body)
    box("radio", (0.16, 0.3, 0.36), (-0.25, 0, HIP + 0.34), M(LO), pack, bevel=0.03)
    cyl("radio_dial", 0.03, 0.02, (-0.25, -0.155, HIP + 0.42), M(CREAM), pack, rot=(math.pi / 2, 0, 0))
    box("radio_grille", (0.08, 0.01, 0.06), (-0.25, -0.155, HIP + 0.28), M(DARK), pack)
    aerial = pivot("aerial", (-0.28, 0.08, HIP + 0.52), pack)
    tube("aerial", (-0.28, 0.08, HIP + 0.52), (-0.36, 0.08, HIP + 1.2), 0.007, M(STEEL), aerial)
    sphere("aerial_tip", 0.014, (-0.36, 0.08, HIP + 1.2), M(TRIM), aerial)
    # carbine slung diagonally across the back
    tube("carbine", (-0.16, 0.2, HIP + 0.05), (-0.1, 0.2, HIP + 0.78), 0.018, M(IRON), body)
    box("carbine_stock", (0.06, 0.04, 0.2), (-0.17, 0.2, HIP + 0.08), M(STOCK), body, rot=(0, 0.08, 0))
    tube("sling", (0.17, -0.12, HIP + 0.52), (-0.1, -0.18, HIP + 0.1), 0.012, M("#5a4a30"), body)

    # head: pot helmet, goggles, breather snout
    cyl("neck", 0.06, 0.08, (0.02, 0, HIP + 0.58), M(IRON), body)
    head = pivot("head", (0.02, 0, HIP + 0.58), body)
    box("head_box", (0.24, 0.24, 0.2), (0.04, 0, HIP + 0.72), M(HI), head, bevel=0.05)
    cyl("helmet", 0.2, 0.08, (0.03, 0, HIP + 0.86), M(LO), head, rot=(0, -0.06, 0))
    cyl("helmet_brim", 0.24, 0.02, (0.03, 0, HIP + 0.82), M(LO), head, rot=(0, -0.06, 0))
    box("helmet_band", (0.005, 0.2, 0.02), (0.235, 0, HIP + 0.86), M(TRIM), head)
    eyes = []
    for y in (-0.06, 0.06):
        cyl("goggle", 0.048, 0.04, (0.16, y, HIP + 0.75), M(IRON), head, rot=(0, math.pi / 2, 0))
        eyes.append(cyl("eye", 0.034, 0.03, (0.175, y, HIP + 0.75), G(P["eye"], 2.6), head, rot=(0, math.pi / 2, 0)))
    box("goggle_strap", (0.2, 0.25, 0.025), (0.04, 0, HIP + 0.75), M(DARK), head)
    snout = pivot("snout", (0.16, 0, HIP + 0.66), head)
    cyl("snout", 0.05, 0.08, (0.2, 0, HIP + 0.65), M(DARK), snout, rot=(0, math.pi / 2 + 0.3, 0))
    cyl("snout_filter", 0.055, 0.03, (0.245, 0, HIP + 0.635), M(STEEL), snout, rot=(0, math.pi / 2 + 0.3, 0))
    tube("hose", (0.18, -0.05, HIP + 0.62), (0.08, -0.16, HIP + 0.5), 0.018, M("#3d4a3a"), head)

    arms = {}
    for s, y in (("f", 0.22), ("n", -0.22)):
        sh = pivot(f"arm_{s}", (0.0, y, HIP + 0.48), body)
        sphere(f"shoulder_{s}", 0.065, (0.0, y, HIP + 0.48), M(LO), sh)
        tube(f"upper_{s}", (0.0, y, HIP + 0.48), (0.02, y * 1.05, HIP + 0.24), 0.042, M(PAINT), sh)
        fore = pivot(f"fore_{s}", (0.02, y * 1.05, HIP + 0.24), sh)
        tube(f"forearm_{s}", (0.02, y * 1.05, HIP + 0.24), (0.1, y * 1.05, HIP + 0.04), 0.04, M(LO), fore)
        sphere(f"hand_{s}", 0.05, (0.11, y * 1.05, HIP + 0.02), M(IRON), fore)
        arms[s] = (sh, fore)
    box("mark_plate", (0.1, 0.012, 0.1), (0.01, -0.268, HIP + 0.38), M(LO), arms["n"][0], bevel=0.01)
    if P["mark"] == "disc":
        rig.oval("mark", (0.01, -0.276, HIP + 0.38), 0.065, 0.065, M(CREAM), arms["n"][0])
    else:
        rig.diamond("mark", (0.01, -0.276, HIP + 0.38), 0.075, M(CREAM), arms["n"][0])
    mug = box("mug", (0.07, 0.07, 0.09), (0.17, -0.25, HIP + 0.04), M(STEEL), arms["n"][1], bevel=0.01)
    mug.scale = (0, 0, 0)

    def idle(i, n):
        # shifting from foot to foot, a sip of something, a look over the parapet
        t = rig.phase(i, n)
        body.location.z += 0.01 * math.sin(2 * t)
        body.rotation_euler.x = 0.025 * math.sin(t)
        head.rotation_euler.z = [0.0, 0.0, 0.15, 0.2, 0.1, 0.0][i]
        mug.scale = (1, 1, 1)
        arms["n"][0].rotation_euler.y = -0.35 - 0.2 * max(0.0, math.sin(t))
        arms["n"][1].rotation_euler.y = -0.9 - 0.4 * max(0.0, math.sin(t))
        aerial.rotation_euler.y = 0.06 * math.sin(t)
        if i == 4:
            for e in eyes:
                e.scale = (1, 1, 0.2)

    def walk(i, n):
        t = rig.phase(i, n)
        for s, sgn in (("n", 1), ("f", -1)):
            hip, knee = legs[s]
            hip.rotation_euler.y = -0.42 * sgn * math.sin(t)
            knee.rotation_euler.y = 0.55 * max(0.0, sgn * math.cos(t))
            arms[s][0].rotation_euler.y = 0.35 * sgn * math.sin(t)
        body.location.z += 0.025 * abs(math.cos(t))
        body.rotation_euler.y = 0.06
        aerial.rotation_euler.y = 0.12 * math.sin(2 * t)

    def talk(i, n):
        t = rig.phase(i, n)
        arms["n"][0].rotation_euler.y = -0.5 - 0.1 * math.sin(2 * t)
        arms["n"][1].rotation_euler.y = -0.5
        head.rotation_euler.y = 0.05 * math.sin(2 * t)
        snout.rotation_euler.y = 0.08 if i % 2 else 0.0
        body.location.z += 0.008 * abs(math.sin(2 * t))

    rig.render_character(P["name"], [("idle", 6, idle), ("walk", 8, walk), ("talk", 4, talk)], fps=10)


if "--line" in rig.ARGS:
    build("line")
elif "--other" in rig.ARGS:
    build("other")
else:
    build("line")
    build("other")
