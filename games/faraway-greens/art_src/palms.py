"""Coconut palms, grown leaflet by leaflet: nobody has scanned one and given it away. Used by
make_trees.py, which photographs them and saves the mesh like any scanned tree."""

import math
import os
import random

import bpy
import numpy as np
from mathutils import Matrix, Vector

TEXTURES = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "textures")
UP = Vector((0, 0, 1))


def picture(name, rgb):
    """rgb: rows from the bottom up, 0..1 as seen (sRGB)."""
    h, w, _ = rgb.shape
    img = bpy.data.images.new(name + "_diff", w, h)
    img.pixels = np.concatenate([rgb, np.ones((h, w, 1))], -1).astype(np.float32).ravel()
    img.filepath_raw = os.path.join(TEXTURES, name + ".webp")
    img.file_format = "WEBP"
    img.save()
    return img


def skins():
    rng = np.random.default_rng(4)
    # A leaflet: eight of them side by side, base at the bottom, fresh green to dry straw.
    leaf = np.zeros((256, 256, 3))
    tones = [(66, 92, 34), (78, 104, 38), (58, 84, 34), (88, 110, 44), (72, 98, 36), (104, 116, 50), (138, 122, 66), (128, 98, 58)]
    v = np.linspace(0, 1, 256)[:, None]
    for i, tone in enumerate(tones):
        u = np.abs(np.linspace(-1, 1, 32))[None]
        streak = np.repeat(rng.normal(1, 0.05, (1, 32)), 256, 0)
        light = streak * (0.86 + 0.14 * u) * (1.0 + 0.16 * v) + 0.3 * np.exp(-(u / 0.1) ** 2)
        col = np.array(tone) / 255 * light[..., None]
        dry = np.clip((v - 0.86) / 0.14, 0, 1)[..., None] * 0.6
        leaf[:, i * 32:(i + 1) * 32] = col * (1 - dry) + np.array((0.55, 0.44, 0.26)) * dry
    # Bark: grey-brown, with the rings where old fronds fell.
    Y, X = np.mgrid[0:256, 0:256] / 256.0
    wob = 0.012 * np.sin(X * 2 * np.pi * 2 + 1) + 0.008 * np.sin(X * 2 * np.pi * 5)
    ring = ((Y + wob) * 6) % 1
    grain = rng.normal(0, 1, (256, 256))
    for _ in range(2):
        grain = (grain + np.roll(grain, 1, 0) + np.roll(grain, -1, 0) + np.roll(grain, 2, 0)) / 2.2
    tone = 0.5 + 0.13 * ring - 0.24 * np.exp(-(ring / 0.09) ** 2) + 0.05 * grain
    bark = tone[..., None] * np.array((1.0, 0.89, 0.75))
    return picture("palm_leaf", np.clip(leaf, 0, 1)), picture("palm_bark", np.clip(bark, 0, 1))


def material(name, image):
    m = bpy.data.materials.new(name)
    m.use_nodes = True
    node = m.node_tree.nodes.new("ShaderNodeTexImage")
    node.image = image
    return m


def grow(name, seed, height, lean, fronds):
    leaf, bark = skins()
    rng = random.Random(seed)
    verts, faces, uvs, mats = [], [], [], []

    def face(points, uv, mat):
        n = len(verts)
        verts.extend(points)
        faces.append(tuple(range(n, n + len(points))))
        uvs.extend(uv)
        mats.append(mat)

    # The trunk: swollen at the foot, leaning, then straightening towards the light.
    rings, sides = 15, 10
    def middle(t):
        return Vector((lean * (1 - (1 - t) ** 2.0) * t ** 0.6, 0.12 * lean * math.sin(t * 3.0), -0.5 + (height + 0.5) * t))
    def ring(i):
        t = i / rings
        r = 0.17 + 0.09 * (1 - t) + 0.2 * math.exp(-t * 14)
        return [middle(t) + Vector((math.cos(k * math.tau / sides), math.sin(k * math.tau / sides), 0)) * r for k in range(sides)]
    loops = [ring(i) for i in range(rings + 1)]
    for i in range(rings):
        for k in range(sides):
            j = (k + 1) % sides
            face([loops[i][k], loops[i][j], loops[i + 1][j], loops[i + 1][k]],
                 [(k / sides, i * 0.24), ((k + 1) / sides, i * 0.24), ((k + 1) / sides, (i + 1) * 0.24), (k / sides, (i + 1) * 0.24)], 1)
    top = middle(1.0)
    # Coconuts.
    for k in range(6):
        a = k * 1.05 + rng.uniform(-0.2, 0.2)
        at = top + Vector((math.cos(a) * 0.32, math.sin(a) * 0.32, -0.3 + rng.uniform(-0.12, 0.08)))
        pts = [at + Vector((math.cos(q) * math.cos(p), math.sin(q) * math.cos(p), math.sin(p) * 1.2)) * 0.17 for p in (-1.2, 0.0, 1.2) for q in [w * math.tau / 6 for w in range(6)]]
        for r in range(2):
            for q in range(6):
                w = (q + 1) % 6
                face([pts[r * 6 + q], pts[r * 6 + w], pts[r * 6 + 6 + w], pts[r * 6 + 6 + q]], [(0.8, 0.1), (0.85, 0.1), (0.85, 0.2), (0.8, 0.2)], 0)
    # Fronds: young ones stand up in the middle, old ones hang below, the oldest dry.
    for f in range(fronds):
        age = (f + 0.5) / fronds
        a = f * 2.39996 + rng.uniform(-0.15, 0.15)
        long = rng.uniform(3.5, 4.2) * (0.8 + 0.2 * min(1, age * 3))
        rise = math.radians(80 - 105 * age ** 0.85 + rng.uniform(-6, 6))
        droop = 0.75 + 0.55 * rng.random() + 0.35 * age
        out = Vector((math.cos(a), math.sin(a), 0))
        twist = rng.uniform(-0.35, 0.35)
        steps, at, spine = 24, top + Vector((0, 0, -0.05)) + out * 0.1, []
        for i in range(steps + 1):
            t = i / steps
            angle = rise - droop * 1.35 * t ** 1.5
            way = out * math.cos(angle) + UP * math.sin(angle)
            spine.append((at.copy(), way))
            at = at + way * (long / steps)
        dry = age > 0.93
        for i in range(0, steps, 3):                 # the stalk
            (p, w), (q, v) = spine[i], spine[min(steps, i + 3)]
            side = w.cross(UP).normalized()
            r0, r1 = 0.05 * (1 - i / steps) + 0.01, 0.05 * (1 - min(steps, i + 3) / steps) + 0.01
            c = 6.5 / 8 if dry else 5.5 / 8
            face([p - side * r0, p + side * r0, q + side * r1, q - side * r1], [(c - 0.02, 0.2), (c + 0.02, 0.2), (c + 0.02, 0.6), (c - 0.02, 0.6)], 0)
        for i in range(3, steps + 1):
            t = i / steps
            p, w = spine[i]
            side = w.cross(UP).normalized()
            over = side.cross(w)
            side = side * math.cos(twist * t) + over * math.sin(twist * t)
            reach = 1.05 * (math.sin(min(1.0, 0.16 + t * 0.95) * math.pi) ** 0.6 * 0.9 + 0.12)
            for s in (-1, 1):
                along = 0.45 + 0.75 * t + rng.uniform(-0.08, 0.08)
                d = (side * s * math.cos(along) + w * math.sin(along) + over * rng.uniform(0.12, 0.34)).normalized()
                size = reach * rng.uniform(0.86, 1.1)
                wide = w * (0.052 + 0.012 * rng.random())
                sag = Vector((0, 0, -size * (0.16 + 0.22 * age + 0.1 * rng.random())))
                mid, tip = p + d * size * 0.5 + sag * 0.2, p + d * size * 0.95 + sag
                k = rng.choice((6, 7)) if dry else rng.choice((0, 1, 2, 3, 4) if age < 0.7 else (1, 3, 4, 5))
                u0, u1, um = k / 8 + 0.008, (k + 1) / 8 - 0.008, (k + 0.5) / 8
                face([p - wide * 0.6, p + wide * 0.6, mid + wide, mid - wide], [(u0, 0.02), (u1, 0.02), (u1, 0.5), (u0, 0.5)], 0)
                face([mid - wide, mid + wide, tip], [(u0, 0.5), (u1, 0.5), (um, 0.98)], 0)
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata([tuple(v) for v in verts], [], faces)
    mesh.uv_layers.new(name="UVMap").data.foreach_set("uv", [x for uv in uvs for x in uv])
    mesh.polygons.foreach_set("material_index", mats)
    mesh.materials.append(material(name + "_leaf", leaf))
    mesh.materials.append(material(name + "_trunk", bark))
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    # Weld the trunk so it's round, and leave the leaflets alone.
    import bmesh
    bm = bmesh.new()
    bm.from_mesh(mesh)
    trunk = {v for f in bm.faces if f.material_index == 1 for v in f.verts}
    bmesh.ops.remove_doubles(bm, verts=list(trunk), dist=0.0005)
    for f in bm.faces:
        f.smooth = f.material_index == 1
    bm.to_mesh(mesh)
    bm.free()
    return obj
