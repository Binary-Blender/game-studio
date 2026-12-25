"""Shared helpers for build_machines.py, build_motel.py and build_props.py (stack/13-3d-games.md).
Blender side: +X forward, +Y left, Z up, metres. Models only *name* their materials;
game/look.gd makes the real ones."""
import math
import os
import random
import sys

import bmesh
import bpy
from mathutils import Matrix, Vector, noise

HERE = os.path.dirname(os.path.abspath(__file__))
ROOT = os.path.normpath(os.path.join(HERE, "..", ".."))
OUT = os.path.join(ROOT, "assets", "models")
TAU = math.tau


def clear():
    for o in list(bpy.data.objects):
        bpy.data.objects.remove(o, do_unlink=True)
    for m in list(bpy.data.meshes):
        bpy.data.meshes.remove(m)


def mat(name):
    m = bpy.data.materials.get(name)
    if m is None:
        m = bpy.data.materials.new(name)
    return m


def add(name, bm, material, loc=(0, 0, 0), rot=None, bevel=0.0, angle=40.0, segs=2):
    me = bpy.data.meshes.new(name)
    bm.normal_update()
    bm.to_mesh(me)
    bm.free()
    obj = bpy.data.objects.new(name, me)
    bpy.context.scene.collection.objects.link(obj)
    obj.location = loc
    if rot:
        obj.rotation_euler = rot
    me.materials.append(mat(material))
    if bevel > 0:
        mod = obj.modifiers.new("Bevel", "BEVEL")
        mod.width, mod.segments, mod.limit_method = bevel, segs, "ANGLE"
        mod.angle_limit = math.radians(35)
        ev = obj.evaluated_get(bpy.context.evaluated_depsgraph_get())
        obj.data = bpy.data.meshes.new_from_object(ev)
        obj.modifiers.clear()
    for p in obj.data.polygons:
        p.use_smooth = True
    obj.data.set_sharp_from_angle(angle=math.radians(angle))
    return obj


def box(size, loc, material, bevel=0.03, rot=None, taper=1.0, segs=2):
    bm = bmesh.new()
    bmesh.ops.create_cube(bm, size=1.0)
    for v in bm.verts:
        k = taper if v.co.z > 0 else 1.0
        v.co = Vector((v.co.x * size[0] * k, v.co.y * size[1] * k, v.co.z * size[2]))
    return add("box", bm, material, loc, rot, bevel, segs=segs)


def cyl(r, depth, loc, material, axis="Y", verts=20, r2=None, bevel=0.0, rot=None):
    bm = bmesh.new()
    bmesh.ops.create_cone(bm, cap_ends=True, segments=verts, radius1=r, radius2=r if r2 is None else r2, depth=depth)
    turn = rot or {"X": (0, math.pi / 2, 0), "Y": (math.pi / 2, 0, 0), "Z": (0, 0, 0)}[axis]
    return add("cyl", bm, material, loc, turn, bevel, 50)


def tube(points, r, material, sides=8):
    bm = bmesh.new()
    rings = []
    pts = [Vector(p) for p in points]
    for i, p in enumerate(pts):
        d = (pts[min(i + 1, len(pts) - 1)] - pts[max(i - 1, 0)]).normalized()
        a = d.cross(Vector((0, 0, 1)) if abs(d.z) < 0.9 else Vector((1, 0, 0))).normalized()
        b = d.cross(a)
        rings.append([bm.verts.new(p + (a * math.cos(k * TAU / sides) + b * math.sin(k * TAU / sides)) * r) for k in range(sides)])
    for q, w in zip(rings[:-1], rings[1:]):
        for k in range(sides):
            bm.faces.new((q[k], q[(k + 1) % sides], w[(k + 1) % sides], w[k]))
    bm.faces.new(rings[0][::-1])
    bm.faces.new(rings[-1])
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return add("tube", bm, material, angle=50)


def prism(outline, y0, y1, material, bevel=0.03, taper=None):
    """An outline in the x-z plane, pushed from y0 to y1."""
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in outline]
    b = [bm.verts.new((x, y1, z)) for x, z in outline]
    bm.faces.new(a)
    bm.faces.new(b[::-1])
    for i in range(len(a)):
        j = (i + 1) % len(a)
        bm.faces.new((a[j], a[i], b[i], b[j]))
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return add("prism", bm, material, bevel=bevel)


def plate(points, thick, material, bevel=0.012):
    """A bent sheet: a polyline in x-z with thickness, given as (points, y0, y1)."""
    pts, y0, y1 = points
    n = len(pts)
    normals = []
    for i in range(n):
        d = Vector((pts[min(i + 1, n - 1)][0] - pts[max(i - 1, 0)][0], pts[min(i + 1, n - 1)][1] - pts[max(i - 1, 0)][1])).normalized()
        normals.append((-d.y, d.x))
    outline = [(p[0], p[1]) for p in pts] + [(p[0] + m[0] * thick, p[1] + m[1] * thick) for p, m in list(zip(pts, normals))[::-1]]
    bm = bmesh.new()
    a = [bm.verts.new((x, y0, z)) for x, z in outline]
    b = [bm.verts.new((x, y1, z)) for x, z in outline]
    m = len(outline)
    for i in range(m):
        j = (i + 1) % m
        bm.faces.new((a[j], a[i], b[i], b[j]))
    for i in range(n - 1):
        for side, flip in ((a, False), (b, True)):
            q = [side[i], side[i + 1], side[m - 2 - i], side[m - 1 - i]]
            bm.faces.new(q[::-1] if flip else q)
    bmesh.ops.recalc_face_normals(bm, faces=bm.faces)
    return add("plate", bm, material, bevel=bevel, angle=35)


def text(words, size, loc, material, depth=0.01, turn=(math.pi / 2, 0, 0)):
    cu = bpy.data.curves.new("text", "FONT")
    cu.body, cu.size, cu.extrude, cu.align_x, cu.align_y = words, size, depth, "CENTER", "CENTER"
    cu.resolution_u = 2
    o = bpy.data.objects.new("text", cu)
    bpy.context.scene.collection.objects.link(o)
    o.rotation_euler, o.location = turn, loc
    bpy.context.view_layer.update()
    me = bpy.data.meshes.new_from_object(o)
    me.transform(o.matrix_world)
    bpy.data.objects.remove(o)
    obj = bpy.data.objects.new("text", me)
    bpy.context.scene.collection.objects.link(obj)
    me.materials.clear()
    me.materials.append(mat(material))
    return obj


def mirror(objs):
    """Copies across the machine's middle (y -> -y)."""
    out = []
    for o in objs:
        me = o.data.copy()
        me.transform(Matrix.Scale(-1, 4, (0, 1, 0)) @ o.matrix_basis)
        me.flip_normals()
        c = bpy.data.objects.new(o.name + "_m", me)
        bpy.context.scene.collection.objects.link(c)
        out.append(c)
    return objs + out


def join(name, objs, origin=(0, 0, 0)):
    """One object from many, its origin moved to `origin`."""
    bpy.context.view_layer.update()
    for o in objs:
        o.data.transform(o.matrix_basis)
        o.matrix_basis = Matrix()
    bpy.ops.object.select_all(action="DESELECT")
    for o in objs:
        o.select_set(True)
    bpy.context.view_layer.objects.active = objs[0]
    if len(objs) > 1:
        bpy.ops.object.join()
    o = bpy.context.view_layer.objects.active
    o.data.transform(Matrix.Translation(-Vector(origin)))
    o.name = name
    o.data.name = name
    o.location = origin
    return o


def export(name):
    os.makedirs(OUT, exist_ok=True)
    path = os.path.join(OUT, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, export_format="GLB", export_yup=True, export_apply=True,
                              export_animations=False, export_materials="EXPORT", export_image_format="NONE", export_texcoords=True)
    tris = sum(len(p.vertices) - 2 for o in bpy.data.objects if o.type == "MESH" for p in o.data.polygons)
    print("MADE %s: %d objects, %d triangles, %.0f KB" % (name, len(bpy.data.objects), tris, os.path.getsize(path) / 1024))
    clear()


def wanted():
    return sys.argv[sys.argv.index("--") + 1:] if "--" in sys.argv else []
