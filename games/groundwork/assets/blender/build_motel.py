"""The motel, already in pieces (panels.py).

    blender --background --factory-startup --python assets/blender/build_motel.py
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from panels import *  # noqa: F401,F403,E402

BAY, DEEP, ROOMS = 3.6, 6.0, 5
WALL, SLAB, FLOOR = 0.2, 0.2, 2.8       # wall and slab thickness; floor to floor
CLEAR = FLOOR - SLAB
WALK = 1.6

# --- the panels. Blender axes: x along the front, y into the building, z up. Origins: a bay's left
# front corner at floor level.

DOOR, WIN = (0.35, 0.0, 1.25, 2.1), (1.65, 0.75, 3.15, 2.05)
panel("front", [(0, 0, DOOR[0], CLEAR), (DOOR[0], DOOR[3], DOOR[2], CLEAR), (DOOR[2], 0, WIN[0], CLEAR), (WIN[0], 0, WIN[2], WIN[1]), (WIN[0], WIN[3], WIN[2], CLEAR), (WIN[2], 0, BAY, CLEAR)],
      WALL, lambda u, v, d: (u, d, v), ("Stucco", "Room", "Stucco"), 1.4)
BW = (1.4, 1.2, 2.2, 1.9)
panel("back", [(0, 0, BW[0], CLEAR), (BW[0], 0, BW[2], BW[1]), (BW[0], BW[3], BW[2], CLEAR), (BW[2], 0, BAY, CLEAR)], WALL, lambda u, v, d: (u, DEEP - d, v), ("StuccoBack", "Room", "Stucco"), 1.35)
panel("party", [(WALL, 0, DEEP - WALL, CLEAR)], WALL, lambda u, v, d: (d - WALL / 2, u, v), ("Room", "Room", "Block"), 1.35)
panel("side", [(WALL, 0, DEEP - WALL, CLEAR)], WALL, lambda u, v, d: (d - WALL / 2, u, v), ("Stucco", "Room", "Block"), 1.35)
panel("slab", [(0, 0, BAY, DEEP)], SLAB, lambda u, v, d: (u, v, d), ("Ceiling", "Carpet", "Concrete"), 1.5)
panel("roof", [(0, 0, BAY, DEEP)], SLAB, lambda u, v, d: (u, v, d), ("Ceiling", "RoofFelt", "Concrete"), 1.5)
panel("walk", [(0, -WALK, BAY, 0)], SLAB * 0.9, lambda u, v, d: (u, v, d + SLAB * 0.1), ("Concrete", "Concrete", "Trim2"), 1.6)
panel("eave", [(0, -WALK, BAY, 0)], SLAB * 0.9, lambda u, v, d: (u, v, d + SLAB * 0.1), ("Concrete", "RoofFelt", "Trim2"), 1.6)
panel("parapet", [(0, 0, BAY, 0.45)], 0.18, lambda u, v, d: (u, -WALK + d, v), ("Trim2", "Stucco", "Trim2"), 1.8)
panel("parapet_back", [(0, 0, BAY, 0.45)], 0.18, lambda u, v, d: (u, DEEP - d, v), ("StuccoBack", "Stucco", "Trim2"), 1.8)
panel("base", [(-0.3, -WALK - 0.2, BAY + 0.3, DEEP + 0.3)], 0.12, lambda u, v, d: (u, v, d - 0.12), ("Concrete", "Concrete", "Concrete"), 9.0, False)

single("post", [cyl(0.06, CLEAR, (0, -WALK + 0.12, CLEAR / 2), "Steelwork", "Z", 10), box((0.22, 0.22, 0.03), (0, -WALK + 0.12, 0.015), "Steelwork", 0, segs=1)], 0.02)
bars_ = [box((BAY, 0.05, 0.05), (BAY / 2, -WALK + 0.1, 1.02), "Steelwork", 0, segs=1), box((BAY, 0.04, 0.04), (BAY / 2, -WALK + 0.1, 0.12), "Steelwork", 0, segs=1)]
bars_ += [box((0.022, 0.022, 0.9), (0.12 + i * 0.16, -WALK + 0.1, 0.57), "Steelwork", 0, segs=1) for i in range(22)]
single("railing", bars_, 0.02)
single("door", [box((0.88, 0.05, 2.06), (0.8, 0.08, 1.04), "Door", 0.01), box((0.62, 0.02, 0.75), (0.8, 0.05, 1.45), "Door", 0.02), box((0.62, 0.02, 0.65), (0.8, 0.05, 0.55), "Door", 0.02),
                cyl(0.035, 0.08, (1.13, 0.03, 1.02), "Chrome"), box((0.16, 0.02, 0.1), (0.8, 0.045, 1.92), "Chrome", 0, segs=1)], 0.1)
gw = WIN[2] - WIN[0]
gx, gz = (WIN[0] + WIN[2]) / 2, (WIN[1] + WIN[3]) / 2
single("window", [box((gw, 0.06, 0.06), (gx, 0.08, WIN[1] + 0.03), "Trim", 0), box((gw, 0.06, 0.06), (gx, 0.08, WIN[3] - 0.03), "Trim", 0), box((0.06, 0.06, 1.3), (WIN[0] + 0.03, 0.08, gz), "Trim", 0), box((0.06, 0.06, 1.3), (WIN[2] - 0.03, 0.08, gz), "Trim", 0),
                  box((0.05, 0.05, 1.3), (gx, 0.08, gz), "Trim", 0), box((gw - 0.1, 0.015, 1.2), (gx, 0.08, gz), "Window", 0, segs=1),
                  box((0.4, 0.03, 1.2), (WIN[0] + 0.24, 0.15, gz), "Curtain", 0, segs=1), box((0.4, 0.03, 1.2), (WIN[2] - 0.24, 0.15, gz), "Curtain", 0, segs=1),
                  box((1.05, 0.42, 0.42), (gx, -0.05, WIN[1] - 0.28), "Trim", 0.03), box((0.95, 0.02, 0.34), (gx, -0.262, WIN[1] - 0.28), "Track", 0, segs=1)], 0.12)
single("back_window", [box((0.8, 0.05, 0.7), (1.8, DEEP - 0.1, 1.55), "Window", 0, segs=1), box((0.05, 0.08, 0.7), (1.8, DEEP - 0.1, 1.55), "Trim", 0, segs=1), box((0.86, 0.1, 0.05), (1.8, DEEP - 0.08, 1.2), "Trim", 0, segs=1)], 0.02)
single("bed", [box((1.5, 2.0, 0.28), (2.3, 3.6, 0.2), "Timber", 0.03), box((1.46, 1.95, 0.22), (2.3, 3.6, 0.44), "Sheet", 0.07), box((1.5, 1.2, 0.08), (2.3, 3.25, 0.55), "Blanket", 0.04), box((0.55, 0.35, 0.14), (1.95, 4.35, 0.62), "Sheet", 0.06), box((0.55, 0.35, 0.14), (2.65, 4.35, 0.62), "Sheet", 0.06),
               box((1.6, 0.08, 0.95), (2.3, 4.64, 0.5), "Timber", 0.03)], 0.35)
single("dresser", [box((0.45, 1.3, 0.75), (0.4, 2.7, 0.38), "Timber", 0.02), box((0.1, 0.9, 0.52), (0.35, 2.7, 1.06), "Trim", 0.02), box((0.02, 0.82, 0.44), (0.405, 2.7, 1.06), "Window", 0, segs=1), box((0.4, 0.4, 0.5), (3.15, 4.4, 0.26), "Timber", 0.02), cyl(0.13, 0.22, (3.15, 4.4, 0.8), "Sheet", "Z", 12, r2=0.08), cyl(0.03, 0.2, (3.15, 4.4, 0.6), "Timber", "Z", 8)], 0.2)
single("aircon", [box((0.9, 0.9, 0.75), (1.8, 3.4, 0.42), "Trim2", 0.03), cyl(0.33, 0.04, (1.8, 3.4, 0.81), "Trim", "Z", 20), box((1.0, 1.0, 0.06), (1.8, 3.4, 0.03), "Trim", 0)], 0.2)
# A concrete stair at the end of the walkway.
n = 14
steps = [(0, 0)]
for i in range(n):
    steps += [(i * 0.27, (i + 1) * FLOOR / n), ((i + 1) * 0.27, (i + 1) * FLOOR / n)]
steps += [(n * 0.27, FLOOR - 0.3), (0.3, 0)]
for i in range(3):                                         # three flights-worth, so it breaks up
    a, b = i * n * 0.27 / 3, (i + 1) * n * 0.27 / 3
    flat = clip([tuple(p) for p in [(a, a / (n * 0.27) * FLOOR - 0.28), (b, b / (n * 0.27) * FLOOR - 0.28), (b, b / (n * 0.27) * FLOOR), (a, a / (n * 0.27) * FLOOR)]], 0, -1, 0)
    objs = [prism([(-n * 0.27 + p[0], p[1]) for p in flat], -WALK + 0.1, -0.15, "Concrete", 0)]
    for s in range(round(i * n / 3), round((i + 1) * n / 3)):
        objs.append(box((0.27, WALK - 0.25, FLOOR / n), (-n * 0.27 + (s + 0.5) * 0.27, -WALK / 2 - 0.025, (s + 0.5) * FLOOR / n), "Concrete", 0, segs=1))
    objs.append(tube([(-n * 0.27 + a, -WALK + 0.12, a / (n * 0.27) * FLOOR + 0.95), (-n * 0.27 + b, -WALK + 0.12, b / (n * 0.27) * FLOOR + 0.95)], 0.028, "Steelwork", 6))
    objs += [tube([(-n * 0.27 + x, -WALK + 0.12, x / (n * 0.27) * FLOOR), (-n * 0.27 + x, -WALK + 0.12, x / (n * 0.27) * FLOOR + 0.95)], 0.015, "Steelwork", 5) for x in (a + 0.1, (a + b) / 2, b - 0.1)]
    single("stair_%d" % i, objs, 0.55)
# The sign by the road.
single("sign_pole", [cyl(0.13, 5.6, (0, 0, 2.8), "Steelwork", "Z", 14), box((0.7, 0.7, 0.25), (0, 0, 0.12), "Concrete", 0.03)], 0.15)
face = [box((3.4, 0.45, 1.25), (0, 0, 6.1), "SignRed", 0.06), box((2.3, 0.4, 0.62), (0.3, 0, 5.1), "SignCream", 0.05)]
for s, turn in ((-1, 0.0), (1, math.pi)):
    face += [text("RIVERSIDE", 0.3, (0, s * 0.24, 6.48), "SignCream", 0.02, (math.pi / 2, 0, turn)), text("MOTEL", 0.72, (0, s * 0.24, 5.97), "SignGlow", 0.02, (math.pi / 2, 0, turn)), text("NO VACANCY", 0.27, (0.3, s * 0.215, 5.1), "SignRed", 0.02, (math.pi / 2, 0, turn))]
single("sign_face", face, 0.5)

# --- put it together ----------------------------------------------------------------------------------------

left = -BAY * ROOMS / 2
for r in range(ROOMS):
    x = left + r * BAY
    put("base", x, 0, "base", 0, True)
    for f in range(2):
        z = f * FLOOR
        room = f * ROOMS + r
        put("front", x, z, "wall", room, f == 0)
        put("back", x, z, "wall", room, f == 0)
        put("side" if r == 0 else "party", x, z, "wall", room, f == 0)
        put("door", x, z, "fit", room)
        put("window", x, z, "fit", room)
        put("back_window", x, z, "fit", room)
        put("bed", x, z, "loose", room)
        put("dresser", x, z, "loose", room)
        put("post", x, z, "steel", 0, f == 0)
    put("slab", x, CLEAR, "slab", ROOMS + r)
    put("roof", x, FLOOR + CLEAR, "slab", ROOMS + r)
    put("walk", x, CLEAR, "slab")
    put("eave", x, FLOOR + CLEAR, "slab")
    put("railing", x, FLOOR, "fit")
    put("parapet", x, FLOOR * 2, "fit")
    put("parapet_back", x, FLOOR * 2, "fit")
    if r in (1, 3):
        put("aircon", x, FLOOR * 2, "loose")
end = left + ROOMS * BAY
for f in range(2):
    put("side", end, f * FLOOR, "wall", f * ROOMS + ROOMS - 1, f == 0)
    put("post", end, f * FLOOR, "steel", 0, f == 0)
for i in range(3):
    put("stair_%d" % i, left, 0, "slab", 0, i == 0)
sign = [{"m": meshes.index(n_), "p": [round(modules[n_][0][1].x, 4), round(modules[n_][0][1].z, 4), 0.0], "s": [round(modules[n_][0][2].x, 3), round(modules[n_][0][2].z, 3), round(modules[n_][0][2].y, 3)],
         "v": modules[n_][0][3], "k": "steel" if n_ == "sign_pole" else "fit", "c": 0, "g": n_ == "sign_pole", "n": [1 if n_ == "sign_pole" else 0]} for n_ in ("sign_pole", "sign_face")]
write("motel", [BAY * ROOMS, FLOOR * 2 + 0.45, DEEP + WALK], sign)
