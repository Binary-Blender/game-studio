"""Iron East's trains and stations: each locomotive, the coach and the goods wagon
rendered from eight headings, and the station house from four sides, into art/trains/,
plus art/trains/manifest.json for scripts/board.gd.

    B=/mnt/c/dev/game-studio/tools/.blender/5.2.4/blender.exe
    flock /tmp/binary-blender-gpu.lock $B -b --factory-startup \\
      -P 'C:\\dev\\game-studio\\games\\iron-east\\art_src\\rolling_stock.py' [-- names...]

With names, only those are rendered (the manifest keeps the others).

Same camera and light as Boomtown's buildings (toytown.py), at twice the scale: a tile
is 256 px wide here, and the board scales the sprites to its tiles. A vehicle faces
Blender +X, centred on the origin, wheels on z = 0. Heading k (0-7) is the board
direction at k x 45 degrees from board +x toward board +y (board (x, y) is Blender
(x, -y)), so the model turns -k x 45 degrees. The goods wagon's deck height is recorded
so the board can stack its crates on it; each locomotive records where its smoke leaves
the stack.
"""

import json
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import bpy  # noqa: E402
import toytown as T  # noqa: E402
from toytown import box, gable, mat, marker, sphere  # noqa: E402

T.HALF_TILE_PX = 128
T.PX_PER_UNIT = 2 * T.HALF_TILE_PX / math.sqrt(2)
T.CANVAS = (192, 192)
T.ANCHOR = (96, 124)

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "art", "trains")
HEADINGS = 8

IRON = "#2b2d31"
BRASS = "#d8b04a"
WHEEL = "#3a3a3e"
GLASS = "#6f9cc7"
ROOF = "#4a4440"
COACH = "#e2c25a"     # Style.COACH
WAGON = "#8a5a3a"     # Style.WAGON
LENGTH = 0.40
WIDTH = 0.17
DECK = 0.075          # the goods wagon's floor, where crates stand


def bar(radius, length, at, material, axis="x", name="bar"):
    """A cylinder lying along x (a boiler) or y (an axle and its wheels)."""
    rot = (0, math.pi / 2, 0) if axis == "x" else (math.pi / 2, 0, 0)
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=length, location=at, rotation=rot, vertices=20)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return obj


def upright(radius, height, at, material, top_radius=None, name="stack"):
    """A standing cylinder or cone (a smokestack, a vertical boiler)."""
    bpy.ops.mesh.primitive_cone_add(radius1=radius, radius2=top_radius if top_radius is not None else radius,
                                    depth=height, location=(at[0], at[1], at[2] + height / 2), vertices=20)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return obj


def wheels(xs, radius=0.04):
    for x in xs:
        for y in (-WIDTH / 2, WIDTH / 2):
            bar(radius, 0.018, (x, y, radius), mat(WHEEL, 0.5), axis="y", name="wheel")
            bar(radius * 0.35, 0.022, (x, y, radius), mat(BRASS, 0.3), axis="y", name="hub")


def cab(x, colour, length=0.11, height=0.13):
    box((length, WIDTH, height), (x, 0, 0.07), mat(colour))
    for y in (-WIDTH / 2 - 0.004, WIDTH / 2 + 0.004):
        box((length * 0.5, 0.01, height * 0.35), (x, y, 0.07 + height * 0.5), mat(GLASS, 0.15), bevel=0.002, name="win")
    box((length + 0.03, WIDTH + 0.03, 0.018), (x, 0, 0.07 + height), mat(ROOF))


def locomotive(colour, kind):
    """kind: grasshopper (a small upright boiler), pioneer (a light engine), american
    (the 4-4-0: big flared stack and a cowcatcher) or ten_wheeler (longer and heavier)."""
    box((LENGTH * 0.95, WIDTH * 0.8, 0.035), (0, 0, 0.045), mat(IRON))
    if kind == "grasshopper":
        wheels((-0.1, 0.1), 0.05)
        upright(0.065, 0.2, (0.03, 0, 0.08), mat(colour))
        box((0.08, WIDTH * 0.9, 0.05), (-0.12, 0, 0.08), mat(colour))   # the footplate's tender box
        upright(0.03, 0.08, (0.03, 0, 0.28), mat(IRON), 0.04)
        sphere(0.03, (0.03, 0, 0.29), mat(BRASS, 0.3))
        marker("smoke", (0.03, 0, 0.37))
        return
    boiler_r = {"pioneer": 0.052, "american": 0.06, "ten_wheeler": 0.066}[kind]
    xs = {"pioneer": (-0.12, 0.0, 0.12), "american": (-0.13, -0.03, 0.09, 0.15), "ten_wheeler": (-0.14, -0.06, 0.02, 0.1, 0.16)}[kind]
    wheels(xs, 0.038 if kind != "pioneer" else 0.042)
    boiler_z = 0.08 + boiler_r
    bar(boiler_r, 0.25, (0.05, 0, boiler_z), mat(colour), name="boiler")
    bar(boiler_r * 1.04, 0.012, (0.0, 0, boiler_z), mat(BRASS, 0.3), name="band")
    bar(boiler_r * 1.04, 0.012, (0.1, 0, boiler_z), mat(BRASS, 0.3), name="band")
    sphere(0.028, (0.03, 0, boiler_z + boiler_r), mat(BRASS, 0.3), name="dome")
    stack_x = 0.15
    if kind == "american":
        upright(0.022, 0.05, (stack_x, 0, boiler_z + boiler_r * 0.6), mat(IRON))
        upright(0.024, 0.05, (stack_x, 0, boiler_z + boiler_r * 0.6 + 0.05), mat(IRON), 0.05)   # the balloon stack
        top = boiler_z + boiler_r * 0.6 + 0.1
        box((0.05, WIDTH * 0.85, 0.04), (LENGTH / 2 + 0.01, 0, 0.012), mat("#b03a2e"), name="cowcatcher")
    else:
        upright(0.022, 0.08, (stack_x, 0, boiler_z + boiler_r * 0.6), mat(IRON), 0.03)
        top = boiler_z + boiler_r * 0.6 + 0.08
    marker("smoke", (stack_x, 0, top))
    sphere(0.015, (LENGTH / 2 - 0.01, 0, boiler_z + 0.02), mat("#fff1b0", 0.3, emit=1.5), name="lamp")
    cab(-0.13, colour, 0.12 if kind != "ten_wheeler" else 0.13, 0.15)


def coach():
    box((LENGTH * 0.95, WIDTH * 0.8, 0.03), (0, 0, 0.045), mat(IRON))
    wheels((-0.13, 0.13))
    box((LENGTH * 0.92, WIDTH, 0.12), (0, 0, 0.07), mat(COACH))
    for y in (-WIDTH / 2 - 0.004, WIDTH / 2 + 0.004):
        for i in range(4):
            x = -0.14 + i * 0.095
            box((0.05, 0.01, 0.045), (x, y, 0.12), mat(GLASS, 0.15), bevel=0.002, name="win")
    box((LENGTH * 0.96, WIDTH + 0.02, 0.02), (0, 0, 0.19), mat(ROOF))
    box((LENGTH * 0.7, WIDTH * 0.5, 0.02), (0, 0, 0.21), mat(ROOF))   # the clerestory


def goods_wagon():
    box((LENGTH * 0.95, WIDTH * 0.8, 0.03), (0, 0, 0.045), mat(IRON))
    wheels((-0.13, 0.13))
    box((LENGTH * 0.92, WIDTH, 0.012), (0, 0, DECK - 0.012), mat(WAGON))
    t = 0.012
    for (sx, sy, x, y) in ((LENGTH * 0.92, t, 0, -WIDTH / 2 + t / 2), (LENGTH * 0.92, t, 0, WIDTH / 2 - t / 2),
                           (t, WIDTH, -LENGTH * 0.46 + t / 2, 0), (t, WIDTH, LENGTH * 0.46 - t / 2, 0)):
        box((sx, sy, 0.035), (x, y, DECK), mat(WAGON), bevel=0.003, name="side")


def station():
    """A small station house with a canopy over the platform side and a chimney."""
    box((0.3, 0.22, 0.015), (0, 0, 0), mat("#b9a58a"), bevel=0.004, name="platform")
    box((0.2, 0.13, 0.14), (0.0, 0.03, 0.015), mat("#e8d9b5"))
    for x in (-0.05, 0.05):
        box((0.035, 0.01, 0.05), (x, -0.036, 0.07), mat(GLASS, 0.15), bevel=0.002, name="win")
    box((0.035, 0.01, 0.08), (0.0, -0.036, 0.015), mat("#7a4b2e"), bevel=0.002, name="door")
    gable((0.24, 0.17, 0.07), (0.0, 0.03, 0.155), mat("#9c3d2c"), along_x=True)
    box((0.26, 0.08, 0.012), (0.0, -0.075, 0.12), mat(ROOF), name="canopy")
    for x in (-0.11, 0.11):
        box((0.012, 0.012, 0.105), (x, -0.105, 0.015), mat(IRON), bevel=0.002, name="post")
    box((0.03, 0.03, 0.07), (0.06, 0.06, 0.2), mat("#b4583f"), bevel=0.003, name="chimney")
    box((0.09, 0.008, 0.025), (0.0, -0.11, 0.13), mat("#f3ead2"), bevel=0.002, name="sign")


VEHICLES = {
    "grasshopper": lambda: locomotive("#3f8f4a", "grasshopper"),
    "pioneer": lambda: locomotive("#c8453a", "pioneer"),
    "american": lambda: locomotive("#2f5f9e", "american"),
    "ten_wheeler": lambda: locomotive("#2a8c8c", "ten_wheeler"),
    "coach": coach,
    "wagon": goods_wagon,
}


def render_headings(name):
    """Renders the current model at the eight headings: <name>_0.png .. <name>_7.png."""
    root = T._group()
    entry = {"files": [], "smoke": []}
    for k in range(HEADINGS):
        root.rotation_euler = (0, 0, -math.pi / 4 * k)
        bpy.context.view_layer.update()
        path = os.path.join(OUT, f"{name}_{k}.png")
        bpy.context.scene.render.filepath = path
        bpy.ops.render.render(write_still=True)
        entry["files"].append(os.path.basename(path))
        smoke = [o for o in bpy.data.objects if o.name.startswith("smoke")]
        entry["smoke"].append(list(T._pixel(smoke[0].matrix_world.translation)) if smoke else None)
    return entry


def main():
    os.makedirs(OUT, exist_ok=True)
    argv = sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
    manifest_path = os.path.join(OUT, "manifest.json")
    manifest = json.load(open(manifest_path)) if os.path.exists(manifest_path) else {}
    manifest.update({
        "_comment": "Made by art_src/rolling_stock.py. canvas/anchor/half_tile_px place each sprite on the board (the anchor is the point under the vehicle's centre, on the rails). vehicles[id].files[k] faces heading k (k x 45 degrees from board +x toward board +y); smoke[k] is where a locomotive's smoke leaves its stack (px from the anchor). deck_z: the goods wagon's floor height in tile units. station.files: the station house from four sides.",
        "canvas": list(T.CANVAS), "anchor": list(T.ANCHOR), "half_tile_px": T.HALF_TILE_PX, "deck_z": DECK})
    vehicles = manifest.setdefault("vehicles", {})
    for name, build in VEHICLES.items():
        if argv and name not in argv:
            continue
        T.reset()
        build()
        vehicles[name] = render_headings(name)
    if not argv or "station" in argv:
        T.reset()
        station()
        entry = T.render_turns("station", OUT)
        manifest["station"] = {"files": entry["files"]}
    with open(manifest_path, "w") as f:
        json.dump(manifest, f, indent=1)


main()
