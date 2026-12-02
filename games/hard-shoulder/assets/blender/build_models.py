"""Blender 4.2 generator for every Hard Shoulder model.

Run:  blender --background --python assets/blender/build_models.py
Writes .glb files into assets/models/.

Conventions (Blender side): +X is forward, +Y is left, Z is up, metres, ground at z=0.
Godot receives +X forward, +Y up, +Z to the right.

Material names matter: Godot swaps each one for its own tuned material
(Paint, Trim, Chrome, Glass, Rubber, Rim, Light, Tail, Plate, Rust, Cloth, Skin,
Canvas, Rock, Bark, Wood, Metal, Sign, SignB, Concrete, Leaf, Sand).
Named objects matter too: armor_front/right/back/left are the four plates,
wheel_* spin, socket_* give the gun height, muzzle marks a gun's barrel tip.
"""
import math
import os
import random
import bpy
import bmesh
from mathutils import Vector

HERE = os.path.dirname(os.path.abspath(__file__))
OUT = os.path.normpath(os.path.join(HERE, "..", "models"))
os.makedirs(OUT, exist_ok=True)

COLORS = {
    "Paint": (0.5, 0.5, 0.5), "Trim": (0.05, 0.05, 0.055), "Chrome": (0.8, 0.8, 0.82),
    "Glass": (0.05, 0.08, 0.1), "Rubber": (0.03, 0.03, 0.03), "Rim": (0.35, 0.35, 0.37),
    "Light": (1.0, 0.95, 0.8), "Tail": (0.8, 0.05, 0.03), "Plate": (0.22, 0.23, 0.24),
    "Rust": (0.35, 0.16, 0.07), "Cloth": (0.12, 0.1, 0.08), "Skin": (0.6, 0.42, 0.3),
    "Canvas": (0.75, 0.72, 0.64), "Rock": (0.55, 0.42, 0.32), "Bark": (0.25, 0.2, 0.16),
    "Wood": (0.45, 0.33, 0.22), "Metal": (0.4, 0.4, 0.42), "Sign": (0.8, 0.7, 0.3),
    "SignB": (0.1, 0.35, 0.2), "Concrete": (0.6, 0.58, 0.55), "Leaf": (0.35, 0.4, 0.2),
    "Sand": (0.7, 0.55, 0.4),
}


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
        m.use_nodes = True
        bsdf = m.node_tree.nodes.get("Principled BSDF")
        c = COLORS.get(name, (0.5, 0.5, 0.5))
        bsdf.inputs["Base Color"].default_value = (*c, 1.0)
    return m


def reset():
    bpy.ops.wm.read_factory_settings(use_empty=True)


def finish(obj, bevel=0.0, segs=2, smooth=True, angle=40.0):
    if bevel > 0.0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width = bevel
        mod.segments = segs
        mod.limit_method = "ANGLE"
        mod.angle_limit = math.radians(50)
        mod.harden_normals = False
        dg = bpy.context.evaluated_depsgraph_get()
        ev = obj.evaluated_get(dg)
        me = bpy.data.meshes.new_from_object(ev)
        obj.modifiers.clear()
        old = obj.data
        obj.data = me
        bpy.data.meshes.remove(old)
    me = obj.data
    for p in me.polygons:
        p.use_smooth = smooth
    if smooth:
        try:
            me.set_sharp_from_angle(angle=math.radians(angle))
        except Exception:
            pass
    return obj


def link(obj):
    bpy.context.scene.collection.objects.link(obj)
    return obj


def box(name, size, loc, material, bevel=0.04, taper=(1.0, 1.0), shift=(0.0, 0.0), segs=2, rot=None):
    """A box; taper scales the top face, shift slides it (for windscreens and wedges)."""
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        v.co.x *= size[0]
        v.co.y *= size[1]
        v.co.z *= size[2]
        if v.co.z > 0:
            v.co.x = v.co.x * taper[0] + shift[0]
            v.co.y = v.co.y * taper[1] + shift[1]
    bm.to_mesh(me)
    bm.free()
    obj = link(bpy.data.objects.new(name, me))
    obj.location = loc
    if rot:
        obj.rotation_euler = rot
    me.materials.append(mat(material))
    return finish(obj, bevel, segs)


def cyl(name, r, depth, loc, material, axis="Y", verts=20, bevel=0.0, r2=None):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, cap_tris=False, segments=verts,
                          radius1=r, radius2=r if r2 is None else r2, depth=depth)
    bm.to_mesh(me)
    bm.free()
    obj = link(bpy.data.objects.new(name, me))
    obj.location = loc
    if axis == "Y":
        obj.rotation_euler = (math.pi / 2, 0, 0)
    elif axis == "X":
        obj.rotation_euler = (0, math.pi / 2, 0)
    me.materials.append(mat(material))
    return finish(obj, bevel, 2, True, 50.0)


def sphere(name, r, loc, material, scale=(1, 1, 1), subdiv=2):
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=subdiv, radius=r)
    bm.to_mesh(me)
    bm.free()
    obj = link(bpy.data.objects.new(name, me))
    obj.location = loc
    obj.scale = scale
    me.materials.append(mat(material))
    return finish(obj, 0.0, 1, True, 80.0)


def empty(name, loc):
    e = bpy.data.objects.new(name, None)
    e.location = loc
    link(e)
    return e


def apply_xform(objs):
    bpy.context.view_layer.update()
    for o in objs:
        if o.type != "MESH":
            continue
        mw = o.matrix_world.copy()
        o.data.transform(mw)
        o.matrix_world.identity()


def join(name, objs):
    """Bake transforms and merge meshes into one object (keeps material slots)."""
    objs = [o for o in objs if o is not None]
    apply_xform(objs)
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.name = name
    o.data.name = name
    return o


def wheel(name, x, y, r, w, rim_mat="Rim"):
    """A tyre with a rim, its origin at the hub so it can spin in Godot."""
    t = cyl(name + "_t", r, w, (0, 0, 0), "Rubber", verts=22, bevel=r * 0.18)
    h = cyl(name + "_h", r * 0.58, w * 1.04, (0, 0, 0), rim_mat, verts=14, bevel=0.01)
    o = join(name, [t, h])
    o.location = (x, y, r)
    return o


def export(name):
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True,
                              export_apply=True, export_materials="EXPORT")
    print("wrote", path)


def plates(L, W, z0, z1, hood=0.9, deck=0.8, front_h=None, side_len=None):
    """The four armor plates. They sit proud of the body so they read from above."""
    out = []
    side_len = side_len or L * 0.62
    fz = (z0 + z1) / 2
    fh = (z1 - z0) if front_h is None else front_h
    f = [box("pf1", (0.12, W * 0.86, fh), (L / 2 + 0.02, 0, fz), "Plate", 0.03),
         box("pf2", (hood, W * 0.78, 0.05), (L / 2 - hood / 2 - 0.05, 0, z1 + 0.02), "Plate", 0.02)]
    for i in range(3):
        f.append(cyl("bolt", 0.03, 0.02, (L / 2 - 0.12 - i * hood * 0.4, W * 0.33, z1 + 0.055), "Chrome", "Z", 6))
        f.append(cyl("bolt", 0.03, 0.02, (L / 2 - 0.12 - i * hood * 0.4, -W * 0.33, z1 + 0.055), "Chrome", "Z", 6))
    out.append(join("armor_front", f))
    b = [box("pb1", (0.12, W * 0.86, fh), (-L / 2 - 0.02, 0, fz), "Plate", 0.03),
         box("pb2", (deck, W * 0.74, 0.05), (-L / 2 + deck / 2 + 0.05, 0, z1 + 0.02), "Plate", 0.02)]
    out.append(join("armor_back", b))
    for nm, s in (("armor_left", 1), ("armor_right", -1)):
        p = [box(nm + "a", (side_len, 0.1, (z1 - z0) * 0.8), (0, s * (W / 2 + 0.04), fz), "Plate", 0.03)]
        for i in range(4):
            x = -side_len / 2 + side_len * (i + 0.5) / 4
            p.append(cyl("rivet", 0.035, 0.03, (x, s * (W / 2 + 0.1), fz + 0.1), "Chrome", "Y", 6))
            p.append(cyl("rivet", 0.035, 0.03, (x, s * (W / 2 + 0.1), fz - 0.1), "Chrome", "Y", 6))
        out.append(join(nm, p))
    return out


def sockets(L, W, z):
    empty("socket_front", (L * 0.42, 0, z))
    empty("socket_back", (-L * 0.42, 0, z))
    empty("socket_left", (0, W * 0.45, z))
    empty("socket_right", (0, -W * 0.45, z))


def lights(L, W, z, front=True, back=True):
    out = []
    if front:
        for s in (1, -1):
            out.append(box("hl", (0.06, 0.28, 0.12), (L / 2 + 0.01, s * W * 0.34, z), "Light", 0.02))
    if back:
        for s in (1, -1):
            out.append(box("tl", (0.06, 0.3, 0.1), (-L / 2 - 0.01, s * W * 0.36, z), "Tail", 0.02))
    return out


# ---------------------------------------------------------------- player chassis

def build_kestrel():
    reset()
    L, W = 4.2, 1.9
    parts = [
        box("lower", (L, W - 0.04, 0.5), (0, 0, 0.52), "Paint", 0.14, (0.97, 0.95)),
        box("cab", (2.1, W - 0.3, 0.5), (-0.45, 0, 1.0), "Glass", 0.08, (0.68, 0.86), (-0.12, 0)),
        box("roof", (1.45, W - 0.5, 0.07), (-0.6, 0, 1.25), "Paint", 0.05),
        box("fb", (0.18, W - 0.1, 0.22), (L / 2 - 0.02, 0, 0.36), "Trim", 0.06),
        box("rb", (0.18, W - 0.1, 0.22), (-L / 2 + 0.02, 0, 0.36), "Trim", 0.06),
        box("sill", (L * 0.7, W + 0.02, 0.1), (0, 0, 0.3), "Trim", 0.04),
        box("spoiler", (0.25, W - 0.3, 0.05), (-1.62, 0, 1.12), "Trim", 0.02),
    ] + lights(L, W, 0.62)
    body = join("body", parts)
    for nm, x, y in (("wheel_fl", 1.3, 0.84), ("wheel_fr", 1.3, -0.84), ("wheel_rl", -1.3, 0.84), ("wheel_rr", -1.3, -0.84)):
        wheel(nm, x, y, 0.34, 0.26)
    plates(L, W, 0.35, 0.78, hood=0.95, deck=0.4)
    sockets(L, W, 1.3)
    export("kestrel")


def build_marauder():
    reset()
    L, W = 4.8, 2.0
    parts = [
        box("lower", (L, W - 0.04, 0.48), (0, 0, 0.5), "Paint", 0.12, (0.98, 0.96)),
        box("cab", (2.0, W - 0.3, 0.46), (-0.35, 0, 0.96), "Glass", 0.08, (0.66, 0.86), (-0.08, 0)),
        box("roof", (1.3, W - 0.52, 0.07), (-0.45, 0, 1.19), "Paint", 0.05),
        box("scoop", (0.7, 0.5, 0.14), (1.35, 0, 0.78), "Trim", 0.05, (0.8, 0.8)),
        box("fb", (0.16, W - 0.06, 0.2), (L / 2 - 0.02, 0, 0.34), "Chrome", 0.06),
        box("rb", (0.16, W - 0.06, 0.2), (-L / 2 + 0.02, 0, 0.34), "Chrome", 0.06),
        box("stripe", (L * 0.98, 0.32, 0.02), (0, 0, 0.75), "Trim", 0.005),
        box("sill", (L * 0.7, W + 0.02, 0.1), (0, 0, 0.28), "Trim", 0.04),
    ] + lights(L, W, 0.58)
    for s in (1, -1):
        parts.append(cyl("exh", 0.06, 0.5, (-L / 2 + 0.1, s * 0.55, 0.3), "Chrome", "X", 10))
    join("body", parts)
    for nm, x, y in (("wheel_fl", 1.5, 0.88), ("wheel_fr", 1.5, -0.88), ("wheel_rl", -1.45, 0.88), ("wheel_rr", -1.45, -0.88)):
        wheel(nm, x, y, 0.37, 0.3)
    plates(L, W, 0.33, 0.74, hood=1.3, deck=0.9)
    sockets(L, W, 1.25)
    export("marauder")


def build_brute():
    reset()
    L, W = 5.3, 2.2
    parts = [
        box("lower", (L, W - 0.04, 0.6), (0, 0, 0.72), "Paint", 0.1, (0.99, 0.97)),
        box("cab", (1.8, W - 0.2, 0.62), (0.55, 0, 1.33), "Glass", 0.08, (0.72, 0.9), (-0.1, 0)),
        box("roof", (1.25, W - 0.36, 0.08), (0.45, 0, 1.66), "Paint", 0.05),
        box("bed", (2.1, W - 0.28, 0.06), (-1.45, 0, 1.03), "Trim", 0.01),
        box("grille", (0.12, W - 0.5, 0.36), (L / 2 + 0.01, 0, 0.8), "Chrome", 0.03),
        box("fb", (0.22, W + 0.04, 0.26), (L / 2 + 0.05, 0, 0.45), "Trim", 0.07),
        box("rb", (0.22, W + 0.04, 0.26), (-L / 2 - 0.05, 0, 0.45), "Trim", 0.07),
        box("rollbar", (0.12, W - 0.2, 0.08), (-0.45, 0, 1.6), "Chrome", 0.03),
        box("flare_l", (L * 0.86, 0.12, 0.2), (0, W / 2 + 0.02, 0.62), "Trim", 0.04),
        box("flare_r", (L * 0.86, 0.12, 0.2), (0, -W / 2 - 0.02, 0.62), "Trim", 0.04),
    ] + lights(L, W, 0.82)
    for s in (1, -1):
        parts.append(box("bedwall", (2.1, 0.08, 0.3), (-1.45, s * (W / 2 - 0.18), 1.18), "Paint", 0.02))
        parts.append(box("rbpost", (0.1, 0.1, 0.55), (-0.45, s * (W / 2 - 0.2), 1.35), "Chrome", 0.02))
        parts.append(cyl("lamp", 0.09, 0.1, (0.9, s * 0.45, 1.75), "Light", "X", 10))
    join("body", parts)
    for nm, x, y in (("wheel_fl", 1.7, 0.95), ("wheel_fr", 1.7, -0.95), ("wheel_rl", -1.65, 0.95), ("wheel_rr", -1.65, -0.95)):
        wheel(nm, x, y, 0.46, 0.36)
    plates(L, W, 0.45, 1.0, hood=1.2, deck=0.5)
    sockets(L, W, 1.75)
    export("brute")


# ---------------------------------------------------------------- the convoy rig

def build_rig():
    reset()
    L = 16.5
    W = 2.6
    cab_x = L / 2 - 1.6
    parts = [
        box("cab", (2.6, W - 0.1, 2.1), (cab_x, 0, 1.75), "Paint", 0.14, (0.92, 0.95)),
        box("wind", (0.12, W - 0.4, 0.8), (cab_x + 1.25, 0, 2.15), "Glass", 0.03, (1.0, 1.0), (-0.12, 0)),
        box("sleeper", (1.3, W - 0.2, 2.4), (cab_x - 1.9, 0, 1.95), "Paint", 0.12, (0.9, 0.95)),
        box("visor", (0.4, W - 0.2, 0.08), (cab_x + 1.2, 0, 2.85), "Trim", 0.02),
        box("grille", (0.12, W - 0.6, 1.0), (cab_x + 1.32, 0, 1.25), "Chrome", 0.03),
        box("bump", (0.3, W + 0.05, 0.35), (cab_x + 1.38, 0, 0.6), "Chrome", 0.08),
        box("chassis", (L - 0.5, 1.2, 0.3), (0, 0, 0.75), "Trim", 0.03),
        box("trailer", (10.6, W, 2.7), (-2.6, 0, 2.45), "Canvas", 0.08),
        box("trim_top", (10.6, W + 0.04, 0.12), (-2.6, 0, 3.8), "Metal", 0.03),
        box("stripe_l", (10.0, 0.04, 0.35), (-2.6, W / 2 + 0.01, 1.7), "Paint", 0.01),
        box("stripe_r", (10.0, 0.04, 0.35), (-2.6, -W / 2 - 0.01, 1.7), "Paint", 0.01),
        box("door", (0.06, W - 0.2, 2.5), (-7.92, 0, 2.4), "Metal", 0.02),
    ]
    for s in (1, -1):
        parts.append(cyl("stack", 0.13, 2.0, (cab_x - 1.2, s * 1.05, 3.0), "Chrome", "Z", 12))
        parts.append(cyl("tank", 0.42, 1.4, (cab_x - 1.4, s * 1.05, 0.95), "Chrome", "X", 16))
        parts.append(box("hl", (0.06, 0.3, 0.18), (cab_x + 1.34, s * 0.95, 1.05), "Light", 0.02))
        parts.append(box("tl", (0.06, 0.3, 0.14), (-7.95, s * 1.1, 1.2), "Tail", 0.02))
        parts.append(box("mirror", (0.08, 0.35, 0.4), (cab_x + 0.9, s * 1.5, 2.3), "Trim", 0.03))
    join("body", parts)
    wx = [cab_x + 0.6, cab_x - 2.0, cab_x - 3.3, -6.0, -7.3]
    for i, x in enumerate(wx):
        for s, side in ((1, "l"), (-1, "r")):
            wheel("wheel_%d%s" % (i, side), x, s * 1.05, 0.55, 0.45)
    plates(L, W, 0.6, 1.4, hood=0.6, deck=0.4, side_len=12.0)
    export("rig")


# ---------------------------------------------------------------- raiders

def rider(x, z, helmet="Paint"):
    return [
        box("torso", (0.35, 0.42, 0.55), (x, 0, z + 0.3), "Cloth", 0.12, (0.8, 0.9), (0.05, 0)),
        sphere("helmet", 0.17, (x + 0.08, 0, z + 0.68), helmet),
        box("arms", (0.5, 0.6, 0.12), (x + 0.3, 0, z + 0.45), "Cloth", 0.05),
    ]


def build_bike():
    reset()
    parts = [
        box("tank", (0.7, 0.32, 0.25), (0.25, 0, 0.75), "Paint", 0.1, (0.8, 0.8)),
        box("frame", (1.4, 0.18, 0.2), (0, 0, 0.55), "Trim", 0.05),
        box("seat", (0.55, 0.3, 0.1), (-0.35, 0, 0.82), "Cloth", 0.04),
        box("fork", (0.5, 0.1, 0.08), (0.75, 0, 0.72), "Chrome", 0.02, rot=(0, math.radians(30), 0)),
        box("bars", (0.08, 0.75, 0.06), (0.6, 0, 1.0), "Chrome", 0.02),
        cyl("pipe", 0.06, 0.8, (-0.4, -0.22, 0.4), "Chrome", "X", 8),
        box("hl", (0.05, 0.16, 0.12), (0.92, 0, 0.85), "Light", 0.03),
        box("tl", (0.05, 0.12, 0.06), (-0.95, 0, 0.78), "Tail", 0.02),
    ] + rider(-0.2, 0.8)
    join("body", parts)
    wheel("wheel_f", 0.78, 0, 0.33, 0.14)
    wheel("wheel_r", -0.75, 0, 0.33, 0.18)
    for nm, x in (("armor_front", 0.95), ("armor_back", -0.95)):
        join(nm, [box(nm + "p", (0.06, 0.42, 0.3), (x, 0, 0.6), "Plate", 0.02)])
    for nm, s in (("armor_left", 1), ("armor_right", -1)):
        join(nm, [box(nm + "p", (0.6, 0.05, 0.25), (0.1, s * 0.22, 0.5), "Plate", 0.02)])
    sockets(2.2, 0.9, 1.05)
    export("raider_bike")


def build_hothead():
    """Suicide bike: a scrappy frame with two drums of explosive strapped behind the rider."""
    reset()
    parts = [
        box("tank", (0.6, 0.3, 0.22), (0.3, 0, 0.72), "Rust", 0.08, (0.8, 0.8)),
        box("frame", (1.4, 0.18, 0.2), (0, 0, 0.55), "Trim", 0.05),
        box("fork", (0.5, 0.1, 0.08), (0.75, 0, 0.72), "Chrome", 0.02, rot=(0, math.radians(30), 0)),
        box("bars", (0.08, 0.8, 0.06), (0.6, 0, 1.0), "Chrome", 0.02),
        box("hl", (0.05, 0.16, 0.12), (0.92, 0, 0.85), "Light", 0.03),
        cyl("drum_l", 0.2, 0.55, (-0.6, 0.24, 0.78), "Bomb", "X", 14, bevel=0.02),
        cyl("drum_r", 0.2, 0.55, (-0.6, -0.24, 0.78), "Bomb", "X", 14, bevel=0.02),
        box("strap", (0.08, 0.7, 0.44), (-0.6, 0, 0.78), "Cloth", 0.02),
        cyl("wire", 0.025, 0.7, (-0.25, 0, 0.98), "Trim", "X", 6),
    ] + rider(-0.05, 0.8, "Bomb")
    join("body", parts)
    join("beacon", [box("beaconp", (0.12, 0.12, 0.1), (-0.6, 0, 1.03), "Beacon", 0.03)])
    wheel("wheel_f", 0.78, 0, 0.33, 0.14)
    wheel("wheel_r", -0.75, 0, 0.33, 0.18)
    for nm, x in (("armor_front", 0.95), ("armor_back", -0.95)):
        join(nm, [box(nm + "p", (0.06, 0.4, 0.28), (x, 0, 0.6), "Plate", 0.02)])
    for nm, s in (("armor_left", 1), ("armor_right", -1)):
        join(nm, [box(nm + "p", (0.5, 0.05, 0.22), (0.2, s * 0.2, 0.5), "Plate", 0.02)])
    sockets(2.2, 0.9, 1.05)
    export("raider_hothead")


def buggy_frame(L, W, gun_top=False):
    parts = [
        box("tub", (L * 0.75, W * 0.7, 0.4), (0, 0, 0.55), "Paint", 0.1, (0.92, 0.92)),
        box("nose", (0.8, W * 0.6, 0.25), (L * 0.38, 0, 0.5), "Paint", 0.08, (0.7, 0.9)),
        box("engine", (0.7, W * 0.5, 0.35), (-L * 0.38, 0, 0.75), "Metal", 0.05),
        box("seat", (0.5, 0.5, 0.35), (-0.15, 0.25, 0.85), "Cloth", 0.05),
    ] + rider(-0.15, 0.7, "Rust")
    # roll cage
    for s in (1, -1):
        parts.append(box("cage", (1.5, 0.07, 0.07), (-0.1, s * W * 0.33, 1.6), "Trim", 0.02))
        parts.append(box("post", (0.07, 0.07, 1.0), (0.6, s * W * 0.33, 1.15), "Trim", 0.02, rot=(0, math.radians(-20), 0)))
        parts.append(box("post", (0.07, 0.07, 1.0), (-0.8, s * W * 0.33, 1.15), "Trim", 0.02))
    parts.append(box("cross", (0.07, W * 0.66, 0.07), (-0.8, 0, 1.62), "Trim", 0.02))
    for s in (1, -1):
        parts.append(box("hl", (0.05, 0.14, 0.1), (L * 0.42 + 0.35, s * 0.35, 0.55), "Light", 0.02))
    return parts


def build_buggy():
    reset()
    L, W = 3.8, 1.9
    join("body", buggy_frame(L, W))
    for nm, x, y in (("wheel_fl", 1.3, 0.85), ("wheel_fr", 1.3, -0.85), ("wheel_rl", -1.25, 0.85), ("wheel_rr", -1.25, -0.85)):
        wheel(nm, x, y, 0.44, 0.38, "Rust")
    plates(L, W, 0.4, 0.75, hood=0.6, deck=0.3, side_len=1.6)
    sockets(L, W, 1.7)
    export("raider_buggy")


def build_lobber():
    reset()
    L, W = 4.0, 2.0
    parts = buggy_frame(L, W)
    parts.append(box("rack", (1.1, 1.1, 0.12), (0.2, 0, 1.68), "Rust", 0.03))
    join("body", parts)
    for nm, x, y in (("wheel_fl", 1.35, 0.9), ("wheel_fr", 1.35, -0.9), ("wheel_rl", -1.3, 0.9), ("wheel_rr", -1.3, -0.9)):
        wheel(nm, x, y, 0.45, 0.38, "Rust")
    plates(L, W, 0.4, 0.75, hood=0.6, deck=0.3, side_len=1.6)
    sockets(L, W, 1.75)
    export("raider_lobber")


def build_rambler():
    reset()
    L, W = 5.0, 2.2
    parts = [
        box("lower", (L, W - 0.05, 0.6), (0, 0, 0.72), "Paint", 0.08, (0.98, 0.97)),
        box("cab", (1.7, W - 0.25, 0.6), (0.2, 0, 1.3), "Glass", 0.06, (0.75, 0.9), (-0.1, 0)),
        box("roof", (1.2, W - 0.4, 0.08), (0.1, 0, 1.62), "Rust", 0.04),
        box("slats", (0.1, W - 0.5, 0.45), (0.95, 0, 1.33), "Rust", 0.02, (1.0, 1.0), (-0.12, 0)),
        box("bed", (1.9, W - 0.3, 0.05), (-1.45, 0, 1.03), "Rust", 0.01),
        box("rb", (0.2, W, 0.25), (-L / 2, 0, 0.45), "Rust", 0.05),
    ]
    for s in (1, -1):
        parts.append(box("tl", (0.05, 0.25, 0.1), (-L / 2 - 0.1, s * 0.75, 0.8), "Tail", 0.02))
    join("body", parts)
    for nm, x, y in (("wheel_fl", 1.6, 0.95), ("wheel_fr", 1.6, -0.95), ("wheel_rl", -1.6, 0.95), ("wheel_rr", -1.6, -0.95)):
        wheel(nm, x, y, 0.48, 0.38, "Rust")
    # The ram: a heavy wedge with spikes; it is the front armor.
    ram = [box("ram", (0.5, W + 0.3, 0.75), (L / 2 + 0.2, 0, 0.65), "Plate", 0.05, (0.5, 1.0), (-0.12, 0))]
    for i in range(5):
        y = -W / 2 + (i + 0.5) * W / 5
        ram.append(cyl("spike", 0.09, 0.45, (L / 2 + 0.55, y, 0.55), "Chrome", "X", 8, r2=0.0))
    join("armor_front", ram)
    join("armor_back", [box("pb", (0.1, W * 0.8, 0.35), (-L / 2 - 0.12, 0, 0.75), "Plate", 0.03)])
    for nm, s in (("armor_left", 1), ("armor_right", -1)):
        join(nm, [box(nm + "a", (3.2, 0.1, 0.4), (0, s * (W / 2 + 0.04), 0.75), "Plate", 0.03)])
    sockets(L, W, 1.7)
    export("raider_rambler")


def build_longshot():
    """Rocket truck: a six-wheel flatbed with a big launcher rack on the bed."""
    reset()
    L, W = 6.2, 2.4
    parts = [
        box("chassis", (L, W - 0.3, 0.35), (0, 0, 0.7), "Trim", 0.05),
        box("cab", (1.8, W - 0.1, 1.0), (L / 2 - 1.0, 0, 1.35), "Paint", 0.1, (0.85, 0.95)),
        box("glass", (0.06, W - 0.4, 0.4), (L / 2 - 0.08, 0, 1.55), "Glass", 0.02),
        box("grille", (0.12, W - 0.5, 0.45), (L / 2 + 0.02, 0, 0.95), "Rust", 0.03),
        box("bed", (3.9, W - 0.05, 0.12), (-0.9, 0, 0.95), "Rust", 0.03),
        box("tank", (0.6, 0.5, 0.5), (L / 2 - 2.2, 0.85, 1.25), "Metal", 0.08),
        box("crate", (0.7, 0.7, 0.5), (-2.4, -0.6, 1.25), "Wood", 0.04),
        box("crate2", (0.7, 0.7, 0.5), (-2.4, 0.6, 1.25), "Wood", 0.04),
    ] + lights(L, W, 0.9)
    join("body", parts)
    for nm, x, y in (("wheel_fl", 2.1, 1.05), ("wheel_fr", 2.1, -1.05), ("wheel_ml", -1.0, 1.05),
                     ("wheel_mr", -1.0, -1.05), ("wheel_rl", -2.3, 1.05), ("wheel_rr", -2.3, -1.05)):
        wheel(nm, x, y, 0.55, 0.42, "Rust")
    plates(L, W, 0.6, 1.1, hood=0.7, deck=0.5, side_len=4.6)
    empty("socket_front", (-0.9, 0, 1.05))
    empty("socket_back", (-L * 0.45, 0, 1.2))
    empty("socket_left", (0, W * 0.45, 1.3))
    empty("socket_right", (0, -W * 0.45, 1.3))
    export("raider_longshot")


def build_warrig():
    reset()
    L, W = 11.0, 2.8
    parts = [
        box("cab", (2.6, W - 0.1, 1.9), (L / 2 - 1.5, 0, 1.6), "Rust", 0.1, (0.9, 0.95)),
        box("slits", (0.1, W - 0.6, 0.25), (L / 2 - 0.2, 0, 2.1), "Glass", 0.02),
        box("chassis", (L - 0.4, 1.4, 0.35), (0, 0, 0.75), "Trim", 0.03),
        box("hull", (7.6, W, 2.2), (-1.6, 0, 2.0), "Paint", 0.1, (0.92, 0.9)),
        box("deck", (3.0, 1.6, 0.4), (-2.6, 0, 3.25), "Rust", 0.06, (0.9, 0.9)),
    ]
    for s in (1, -1):
        parts.append(cyl("stack", 0.16, 1.8, (L / 2 - 2.9, s * 1.1, 3.0), "Rust", "Z", 10))
        parts.append(box("sponson", (1.4, 0.6, 0.7), (-1.6, s * (W / 2 + 0.2), 2.0), "Rust", 0.06))
        parts.append(box("hl", (0.06, 0.3, 0.16), (L / 2 - 0.2, s * 1.0, 1.0), "Light", 0.02))
    join("body", parts)
    wx = [L / 2 - 1.3, -1.2, -2.6, -4.0]
    for i, x in enumerate(wx):
        for s, side in ((1, "l"), (-1, "r")):
            wheel("wheel_%d%s" % (i, side), x, s * 1.15, 0.6, 0.5, "Rust")
    ram = [box("ramp", (0.5, W + 0.2, 1.2), (L / 2 + 0.1, 0, 0.9), "Plate", 0.05, (0.6, 1.0), (-0.15, 0))]
    for i in range(6):
        y = -W / 2 + (i + 0.5) * W / 6
        ram.append(cyl("spike", 0.1, 0.5, (L / 2 + 0.5, y, 0.7), "Chrome", "X", 8, r2=0.0))
    join("armor_front", ram)
    join("armor_back", [box("pb", (0.15, W * 0.9, 1.6), (-L / 2 + 0.05, 0, 1.9), "Plate", 0.04)])
    for nm, s in (("armor_left", 1), ("armor_right", -1)):
        p = [box(nm + "a", (7.0, 0.12, 1.2), (-1.6, s * (W / 2 + 0.05), 1.7), "Plate", 0.04)]
        for i in range(6):
            p.append(cyl("rivet", 0.05, 0.04, (-4.6 + i * 1.2, s * (W / 2 + 0.12), 2.1), "Chrome", "Y", 6))
        join(nm, p)
    sockets(L, W, 2.6)
    export("warrig")


# ---------------------------------------------------------------- guns (origin at the base, barrel along +X)

def gun_common(parts, muzzle_x, muzzle_z):
    join("gun", parts)
    empty("muzzle", (muzzle_x, 0, muzzle_z))


def build_guns():
    reset()
    gun_common([
        cyl("base", 0.2, 0.12, (0, 0, 0.06), "Trim", "Z", 14),
        box("body", (0.5, 0.26, 0.2), (0.05, 0, 0.22), "Metal", 0.04),
        cyl("b1", 0.035, 0.7, (0.6, 0.06, 0.25), "Trim", "X", 8),
        cyl("b2", 0.035, 0.7, (0.6, -0.06, 0.25), "Trim", "X", 8),
        box("ammo", (0.22, 0.12, 0.16), (-0.08, 0.2, 0.2), "SignB", 0.02),
    ], 0.95, 0.25)
    export("gun_mg")

    reset()
    gun_common([
        cyl("base", 0.28, 0.14, (0, 0, 0.07), "Trim", "Z", 16),
        box("body", (0.7, 0.4, 0.3), (0, 0, 0.3), "Metal", 0.06, (0.85, 0.85)),
        cyl("barrel", 0.07, 1.2, (0.9, 0, 0.32), "Trim", "X", 12),
        cyl("brake", 0.1, 0.16, (1.48, 0, 0.32), "Metal", "X", 12),
    ], 1.58, 0.32)
    export("gun_cannon")

    reset()
    parts = [cyl("base", 0.22, 0.12, (0, 0, 0.06), "Trim", "Z", 14),
             box("pod", (0.75, 0.5, 0.4), (0.1, 0, 0.38), "SignB", 0.04)]
    for i in range(3):
        for j in range(2):
            parts.append(cyl("tube", 0.07, 0.06, (0.48, -0.15 + i * 0.15, 0.3 + j * 0.16), "Trim", "X", 10))
            parts.append(cyl("tip", 0.045, 0.06, (0.5, -0.15 + i * 0.15, 0.3 + j * 0.16), "Tail", "X", 8))
    gun_common(parts, 0.55, 0.38)
    export("gun_rocket")

    reset()
    parts = [cyl("base", 0.5, 0.2, (0, 0, 0.1), "Trim", "Z", 18),
             box("cradle", (0.6, 0.5, 0.4), (-0.2, 0, 0.35), "Metal", 0.05),
             box("rack", (2.0, 1.3, 0.75), (0.2, 0, 1.25), "Sign", 0.06)]
    for i in range(4):
        for j in range(2):
            y = -0.45 + i * 0.3
            z = 1.1 + j * 0.3
            parts.append(cyl("tube", 0.12, 0.1, (1.2, y, z), "Trim", "X", 12))
            parts.append(cyl("tip", 0.08, 0.1, (1.24, y, z), "Tail", "X", 10))
    gun_common(parts, 1.3, 1.15)
    export("gun_launcher")

    reset()
    gun_common([
        cyl("base", 0.2, 0.12, (0, 0, 0.06), "Trim", "Z", 14),
        cyl("tank", 0.14, 0.55, (-0.1, 0.12, 0.25), "Tail", "X", 12),
        cyl("tank2", 0.14, 0.55, (-0.1, -0.12, 0.25), "Tail", "X", 12),
        cyl("nozzle", 0.05, 0.6, (0.45, 0, 0.3), "Metal", "X", 10, r2=0.07),
        cyl("pilot", 0.025, 0.08, (0.76, 0, 0.36), "Light", "X", 6),
    ], 0.8, 0.3)
    export("gun_flamer")

    reset()
    gun_common([
        box("hopper", (0.5, 0.6, 0.35), (0, 0, 0.2), "Plate", 0.04, (0.8, 0.9)),
        box("chute", (0.3, 0.3, 0.12), (-0.3, 0, 0.1), "Trim", 0.02),
        box("stripe", (0.52, 0.61, 0.06), (0, 0, 0.3), "Sign", 0.01),
    ], -0.45, 0.1)
    export("gun_mines")

    reset()
    parts = [cyl("disc", 0.32, 0.12, (0, 0, 0.06), "Trim", "Z", 16, bevel=0.02),
             cyl("cap", 0.12, 0.06, (0, 0, 0.14), "Tail", "Z", 10)]
    join("mine", parts)
    export("mine")

    reset()
    parts = [cyl("rocket", 0.06, 0.6, (0, 0, 0), "Metal", "X", 10),
             cyl("nose", 0.06, 0.15, (0.37, 0, 0), "Tail", "X", 10, r2=0.0)]
    for i in range(4):
        a = i * math.pi / 2
        parts.append(box("fin", (0.15, 0.02, 0.12), (-0.25, math.cos(a) * 0.07, math.sin(a) * 0.07), "Trim", 0.0, rot=(a, 0, 0)))
    join("body", parts)
    export("rocket")


# ---------------------------------------------------------------- roadside

def rock(name, seed, size):
    reset()
    random.seed(seed)
    me = bpy.data.meshes.new(name)
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=3, radius=1.0)
    for v in bm.verts:
        n = v.co.normalized()
        k = 1.0 + 0.18 * math.sin(n.x * 3.1 + seed) * math.cos(n.y * 2.7 + seed * 2) + random.uniform(-0.06, 0.06)
        v.co = v.co * k
        v.co.z *= 0.6
        if v.co.z < -0.2:
            v.co.z = -0.2
    bm.to_mesh(me)
    bm.free()
    o = link(bpy.data.objects.new(name, me))
    o.scale = size
    me.materials.append(mat("Rock"))
    finish(o, 0.0, 1, True, 30.0)
    export(name)


def build_props():
    rock("rock_a", 1, (1.6, 1.2, 1.2))
    rock("rock_b", 2, (2.6, 1.9, 1.5))
    rock("rock_c", 3, (4.5, 3.2, 2.4))

    reset()
    random.seed(7)
    parts = [cyl("trunk", 0.22, 3.0, (0, 0, 1.5), "Bark", "Z", 8, r2=0.12)]

    def branch(x, y, z, ang, tilt, length, r, depth):
        dx = math.cos(ang) * math.sin(tilt) * length
        dy = math.sin(ang) * math.sin(tilt) * length
        dz = math.cos(tilt) * length
        c = cyl("br", r, length, (x + dx / 2, y + dy / 2, z + dz / 2), "Bark", "Z", 6, r2=r * 0.6)
        c.rotation_euler = (0, tilt, ang)
        parts.append(c)
        if depth > 0:
            for k in range(2):
                branch(x + dx, y + dy, z + dz, ang + random.uniform(-1.2, 1.2), tilt + random.uniform(-0.2, 0.4), length * 0.65, r * 0.6, depth - 1)

    for k in range(3):
        branch(0, 0, 2.2 + k * 0.4, k * 2.1 + 0.3, 0.7, 1.4, 0.1, 2)
    join("tree", parts)
    export("dead_tree")

    reset()
    parts = [cyl("pole", 0.13, 9.0, (0, 0, 4.5), "Wood", "Z", 8, r2=0.1),
             box("arm", (0.14, 2.2, 0.14), (0, 0, 8.3), "Wood", 0.02)]
    for y in (-0.9, -0.3, 0.3, 0.9):
        parts.append(cyl("ins", 0.06, 0.2, (0, y, 8.48), "Glass", "Z", 8))
    join("pole", parts)
    export("power_pole")

    reset()
    parts = [box("post1", (0.25, 0.25, 6.0), (0, 2.6, 3.0), "Metal", 0.03),
             box("post2", (0.25, 0.25, 6.0), (0, -2.6, 3.0), "Metal", 0.03),
             box("board", (0.25, 7.6, 3.2), (0, 0, 5.6), "Sign", 0.05),
             box("frame", (0.3, 7.9, 0.15), (0, 0, 7.25), "Rust", 0.03),
             box("walk", (0.8, 7.6, 0.08), (0.4, 0, 3.95), "Metal", 0.02)]
    join("board", parts)
    export("billboard")

    reset()
    L, W = 4.4, 1.9
    parts = [
        box("lower", (L, W, 0.5), (0, 0, 0.42), "Rust", 0.12, (0.96, 0.94)),
        box("cab", (2.0, W - 0.3, 0.42), (-0.3, 0, 0.82), "Rust", 0.08, (0.7, 0.85), (-0.1, 0)),
        box("dent", (0.9, 0.6, 0.2), (1.4, 0.4, 0.7), "Trim", 0.05),
    ]
    for x, y in ((1.35, 0.8), (-1.35, -0.8), (-1.35, 0.8)):
        parts.append(cyl("tyre", 0.33, 0.24, (x, y, 0.2), "Rubber", "Y", 14))
    join("hulk", parts)
    export("hulk")

    reset()
    parts = [cyl("drum", 0.3, 0.9, (0, 0, 0.45), "Rust", "Z", 16, bevel=0.02)]
    for z in (0.25, 0.65):
        parts.append(cyl("rib", 0.31, 0.04, (0, 0, z), "Trim", "Z", 16))
    join("barrel", parts)
    export("barrel")

    reset()
    parts = []
    for i in range(4):
        me = bpy.data.meshes.new("tyre")
        bm = bmesh.new()
        bmesh.ops.create_cone(bm, cap_ends=True, segments=16, radius1=0.42, radius2=0.42, depth=0.24)
        bm.to_mesh(me)
        bm.free()
        o = link(bpy.data.objects.new("tyre", me))
        o.location = (random.uniform(-0.05, 0.05), random.uniform(-0.05, 0.05), 0.12 + i * 0.24)
        me.materials.append(mat("Rubber"))
        finish(o, 0.08, 2)
        parts.append(o)
    join("tyres", parts)
    export("tyres")

    reset()
    parts = [box("walls", (5.0, 4.0, 2.6), (0, 0, 1.3), "Wood", 0.04),
             box("roof", (5.6, 4.6, 0.12), (0, 0, 2.75), "Rust", 0.02, rot=(math.radians(6), 0, 0)),
             box("door", (0.05, 0.9, 1.9), (2.51, 0.6, 0.95), "Trim", 0.01),
             box("win", (0.05, 1.0, 0.7), (2.51, -1.0, 1.5), "Glass", 0.01),
             box("tank", (1.0, 1.0, 1.2), (-1.4, 2.5, 0.6), "Metal", 0.05)]
    join("shack", parts)
    export("shack")

    reset()
    parts = []
    for i in range(4):
        parts.append(box("pillar", (0.35, 0.35, 4.6), ((-1) ** i * 4.0, (1 if i < 2 else -1) * 3.0, 2.3), "Concrete", 0.03))
    parts += [box("canopy", (10.0, 7.5, 0.6), (0, 0, 4.9), "Sign", 0.08),
              box("canopy_b", (10.1, 7.6, 0.18), (0, 0, 4.55), "SignB", 0.02),
              box("island", (6.0, 1.2, 0.2), (0, 0, 0.1), "Concrete", 0.04),
              box("pump1", (0.6, 0.5, 1.5), (-1.6, 0, 0.95), "Tail", 0.06),
              box("pump2", (0.6, 0.5, 1.5), (1.6, 0, 0.95), "Tail", 0.06),
              box("shop", (8.0, 6.0, 3.6), (0, 9.5, 1.8), "Concrete", 0.05),
              box("shopwin", (6.0, 0.05, 1.6), (0, 6.48, 1.6), "Glass", 0.01),
              box("shoproof", (8.4, 6.4, 0.25), (0, 9.5, 3.7), "Trim", 0.03),
              box("pylon", (0.5, 0.5, 9.0), (6.5, -4.0, 4.5), "Metal", 0.03),
              box("pylon_sign", (0.4, 3.2, 2.4), (6.5, -4.0, 8.0), "Sign", 0.06)]
    join("station", parts)
    export("gas_station")

    reset()
    parts = [cyl("trunk", 0.18, 1.6, (0, 0, 0.8), "Bark", "Z", 8, r2=0.14)]
    random.seed(11)
    for k in range(3):
        x, y = random.uniform(-0.3, 0.3), random.uniform(-0.3, 0.3)
        parts.append(cyl("arm", 0.12, 1.0, (x, y, 1.9), "Bark", "Z", 8, r2=0.1))
        for j in range(10):
            a = j * 0.63 + k
            leaf = cyl("leaf", 0.06, 0.8, (x + math.cos(a) * 0.25, y + math.sin(a) * 0.25, 2.55), "Leaf", "Z", 4, r2=0.0)
            leaf.rotation_euler = (math.cos(a) * 0.7, math.sin(a) * -0.7, 0)
            parts.append(leaf)
    join("yucca", parts)
    export("yucca")

    reset()
    parts = [box("post", (0.12, 0.12, 3.0), (0, 0, 1.5), "Metal", 0.02),
             box("plate", (0.08, 2.6, 1.3), (0, 0, 3.0), "SignB", 0.04),
             box("trim", (0.09, 2.5, 1.2), (0.01, 0, 3.0), "Canvas", 0.0)]
    join("sign", parts)
    export("road_sign")

    reset()
    parts = [box("rail", (8.0, 0.08, 0.32), (0, 0, 0.6), "Metal", 0.03)]
    for x in (-3.5, -1.2, 1.2, 3.5):
        parts.append(box("post", (0.12, 0.12, 0.75), (x, -0.1, 0.37), "Trim", 0.02))
    join("rail", parts)
    export("guardrail")

    reset()
    parts = [box("tumble", (0.1, 0.1, 0.1), (0, 0, 0.0), "Bark", 0.0)]
    me = bpy.data.meshes.new("tumbleweed")
    bm = bmesh.new()
    bmesh.ops.create_icosphere(bm, subdivisions=1, radius=0.5)
    bm.to_mesh(me)
    bm.free()
    o = link(bpy.data.objects.new("tumbleweed", me))
    o.location = (0, 0, 0.5)
    w = o.modifiers.new("w", "WIREFRAME")
    w.thickness = 0.04
    me.materials.append(mat("Bark"))
    finish(o, 0.0)
    dg = bpy.context.evaluated_depsgraph_get()
    ev = o.evaluated_get(dg)
    nm = bpy.data.meshes.new_from_object(ev)
    o.modifiers.clear()
    o.data = nm
    join("weed", [parts[0], o])
    export("tumbleweed")


if __name__ == "__main__":
    build_kestrel()
    build_marauder()
    build_brute()
    build_rig()
    build_bike()
    build_hothead()
    build_buggy()
    build_lobber()
    build_rambler()
    build_warrig()
    build_longshot()
    build_guns()
    build_props()
    print("ALL MODELS BUILT")
