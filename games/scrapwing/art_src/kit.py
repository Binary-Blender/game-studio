"""Scrapwing's Blender kit: models built from primitives and extruded outlines, seen from
straight above (an orthographic camera looking down), lit by a sun from the upper left
of the screen, rendered with Cycles onto a transparent background. Blender +Y is up the
screen, +X is right.

Scale: 1 Blender unit = 10 playfield units, and sprites render at 1.5 pixels per
playfield unit (scripts/art.gd SCALE), so 1 Blender unit = 15 pixels.

Used by art_src/sprites.py (ships, vehicles, pick-ups) and art_src/ground.py (the stage
ground). Run with Blender 5.2.4 (stack/04-art-and-audio.md).
"""

import math

import bpy
import bmesh
from mathutils import Vector

PX_PER_UNIT = 15.0
_materials = {}


def reset(samples=40):
    bpy.ops.wm.read_factory_settings(use_empty=True)
    _materials.clear()
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = samples
    scene.cycles.use_denoising = True
    scene.render.film_transparent = True
    scene.render.resolution_percentage = 100
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.view_settings.view_transform = "Standard"
    scene.view_settings.look = "None"

    world = bpy.data.worlds.new("sky")
    world.use_nodes = True
    bg = world.node_tree.nodes["Background"]
    bg.inputs["Color"].default_value = (0.62, 0.7, 0.82, 1.0)
    bg.inputs["Strength"].default_value = 0.45
    scene.world = world

    cam_data = bpy.data.cameras.new("top")
    cam_data.type = "ORTHO"
    cam = bpy.data.objects.new("top", cam_data)
    scene.collection.objects.link(cam)
    cam.location = (0, 0, 60)
    cam_data.clip_end = 200
    scene.camera = cam

    sun_data = bpy.data.lights.new("sun", "SUN")
    sun_data.energy = 3.6
    sun_data.angle = math.radians(6)
    sun = bpy.data.objects.new("sun", sun_data)
    scene.collection.objects.link(sun)
    # From the upper left of the screen, fairly high: shadows fall down and to the right.
    sun.rotation_euler = Vector((-0.55, 0.75, 1.5)).to_track_quat("Z", "Y").to_euler()


def frame(width_units, height_units, centre=(0.0, 0.0)):
    """Points the camera at a `width x height` (Blender units) rectangle, 15 px per unit."""
    scene = bpy.context.scene
    scene.render.resolution_x = round(width_units * PX_PER_UNIT)
    scene.render.resolution_y = round(height_units * PX_PER_UNIT)
    cam = scene.camera
    cam.data.ortho_scale = max(width_units, height_units)
    cam.location = (centre[0], centre[1], 60)


def render(path):
    bpy.context.scene.render.filepath = path
    bpy.ops.render.render(write_still=True)


def clear_models():
    for obj in list(bpy.data.objects):
        if obj.name not in {"top", "sun"}:
            bpy.data.objects.remove(obj, do_unlink=True)


# --- materials ---------------------------------------------------------------------------

def _linear(hex_colour):
    rgb = tuple(int(hex_colour.lstrip("#")[i:i + 2], 16) / 255 for i in (0, 2, 4))
    return tuple(c / 12.92 if c <= 0.04045 else ((c + 0.055) / 1.055) ** 2.4 for c in rgb)


def mat(hex_colour, rough=0.55, metal=0.0, emit=0.0, grime=0.0, scale=4.0, alpha=1.0):
    """A material. `grime` (0-1) darkens it in noisy patches: rust, soot, wear."""
    key = (hex_colour, rough, metal, emit, grime, scale, alpha)
    if key in _materials:
        return _materials[key]
    m = bpy.data.materials.new(hex_colour)
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    p = nodes["Principled BSDF"]
    colour = (*_linear(hex_colour), 1)
    p.inputs["Roughness"].default_value = rough
    p.inputs["Metallic"].default_value = metal
    if grime > 0:
        coords = nodes.new("ShaderNodeTexCoord")
        tex = nodes.new("ShaderNodeTexNoise")
        tex.inputs["Scale"].default_value = scale
        tex.inputs["Detail"].default_value = 6.0
        links.new(coords.outputs["Object"], tex.inputs["Vector"])
        ramp = nodes.new("ShaderNodeValToRGB")
        ramp.color_ramp.elements[0].position = 0.35
        ramp.color_ramp.elements[1].position = 0.75
        dark = tuple(c * (1.0 - 0.7 * grime) for c in colour[:3])
        ramp.color_ramp.elements[0].color = (*dark, 1)
        ramp.color_ramp.elements[1].color = colour
        links.new(tex.outputs["Fac"], ramp.inputs["Fac"])
        links.new(ramp.outputs["Color"], p.inputs["Base Color"])
    else:
        p.inputs["Base Color"].default_value = colour
    if emit > 0:
        p.inputs["Emission Color"].default_value = colour
        p.inputs["Emission Strength"].default_value = emit
    if alpha < 1.0:
        p.inputs["Alpha"].default_value = alpha
    _materials[key] = m
    return m


def water(hex_colour, scale=1.5, bump=0.35):
    """Water seen from high up: a dark tint, small wave bumps and a soft sheen."""
    key = ("water", hex_colour, scale, bump)
    if key in _materials:
        return _materials[key]
    m = bpy.data.materials.new("water")
    m.use_nodes = True
    nodes, links = m.node_tree.nodes, m.node_tree.links
    p = nodes["Principled BSDF"]
    p.inputs["Base Color"].default_value = (*_linear(hex_colour), 1)
    p.inputs["Roughness"].default_value = 0.22
    p.inputs["Metallic"].default_value = 0.1
    coords = nodes.new("ShaderNodeTexCoord")
    wave = nodes.new("ShaderNodeTexNoise")
    wave.inputs["Scale"].default_value = scale
    wave.inputs["Detail"].default_value = 8.0
    links.new(coords.outputs["Object"], wave.inputs["Vector"])
    b = nodes.new("ShaderNodeBump")
    b.inputs["Strength"].default_value = bump
    links.new(wave.outputs["Fac"], b.inputs["Height"])
    links.new(b.outputs["Normal"], p.inputs["Normal"])
    _materials[key] = m
    return m


# --- shapes ------------------------------------------------------------------------------

def _object(name, verts, faces, material, bevel=0.0, smooth=False):
    mesh = bpy.data.meshes.new(name)
    mesh.from_pydata(verts, [], faces)
    mesh.update()
    obj = bpy.data.objects.new(name, mesh)
    bpy.context.scene.collection.objects.link(obj)
    obj.data.materials.append(material)
    if bevel > 0:
        mod = obj.modifiers.new("bevel", "BEVEL")
        mod.width = bevel
        mod.segments = 2
        mod.limit_method = "ANGLE"
    if smooth:
        for poly in obj.data.polygons:
            poly.use_smooth = True
    return obj


def box(size, at, material, bevel=0.04, name="box", rot=0.0):
    """A box `size` (x, y, z) with its base centre at `at`, turned `rot` radians about Z."""
    sx, sy, sz = size[0] / 2, size[1] / 2, size[2]
    corners = [(-sx, -sy), (sx, -sy), (sx, sy), (-sx, sy)]
    c, s = math.cos(rot), math.sin(rot)
    x, y, z = at
    v = [(x + px * c - py * s, y + px * s + py * c, z) for px, py in corners]
    v += [(px, py, z + sz) for px, py, _ in v]
    f = [(0, 3, 2, 1), (4, 5, 6, 7), (0, 1, 5, 4), (1, 2, 6, 5), (2, 3, 7, 6), (3, 0, 4, 7)]
    return _object(name, v, f, material, bevel)


def slab(outline, z0, z1, material, bevel=0.05, name="slab"):
    """An outline (a list of (x, y), either winding) extruded from z0 to z1: wings,
    hulls, piers. Bevelled so the top edges catch the light."""
    area = sum(outline[i][0] * outline[(i + 1) % len(outline)][1] - outline[(i + 1) % len(outline)][0] * outline[i][1] for i in range(len(outline)))
    if area < 0:
        outline = list(reversed(outline))   # counter-clockwise, so the top faces up
    n = len(outline)
    v = [(x, y, z0) for x, y in outline] + [(x, y, z1) for x, y in outline]
    f = [tuple(range(n - 1, -1, -1)), tuple(range(n, 2 * n))]
    f += [(i, (i + 1) % n, n + (i + 1) % n, n + i) for i in range(n)]
    return _object(name, v, f, material, bevel)


def mirror_x(points):
    """A right half outline (from the nose round to the tail, x >= 0) made whole."""
    right = list(points)
    left = [(-x, y) for x, y in reversed(right) if x != 0]
    return right + left


def cylinder(radius, height, at, material, segments=24, name="cyl", axis="Z"):
    """A cylinder; axis Z stands up, X or Y lies along that axis (centred on `at`)."""
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=height, vertices=segments, location=at)
    obj = bpy.context.active_object
    obj.name = name
    if axis == "Z":
        obj.location.z += height / 2
    elif axis == "X":
        obj.rotation_euler = (0, math.pi / 2, 0)
    else:
        obj.rotation_euler = (math.pi / 2, 0, 0)
    obj.data.materials.append(material)
    if axis != "Z":
        bpy.ops.object.shade_smooth()   # a standing disc stays flat-shaded: seen from above, smooth turns it into a ball
    return obj


def sphere(radius, at, material, name="ball", scale=(1, 1, 1)):
    bpy.ops.mesh.primitive_uv_sphere_add(radius=radius, location=at, segments=24, ring_count=12)
    obj = bpy.context.active_object
    obj.name = name
    obj.scale = scale
    obj.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return obj


def rod(a, b, radius, material, name="rod", segments=12):
    a, b = Vector(a), Vector(b)
    d = b - a
    bpy.ops.mesh.primitive_cylinder_add(radius=radius, depth=d.length, location=(a + b) / 2, vertices=segments)
    obj = bpy.context.active_object
    obj.name = name
    obj.rotation_euler = d.to_track_quat("Z", "Y").to_euler()
    obj.data.materials.append(material)
    bpy.ops.object.shade_smooth()
    return obj


def text(chars, at, size, material, depth=0.08, name="text"):
    bpy.ops.object.text_add(location=at)
    obj = bpy.context.active_object
    obj.name = name
    obj.data.body = chars
    obj.data.size = size
    obj.data.extrude = depth
    obj.data.align_x = "CENTER"
    obj.data.align_y = "CENTER"
    obj.data.materials.append(material)
    return obj


def group(name="root"):
    """Parents every loose model object to one empty, so the model can roll or turn."""
    root = bpy.data.objects.new(name, None)
    bpy.context.scene.collection.objects.link(root)
    for obj in bpy.data.objects:
        if obj.name not in {"top", "sun", name} and obj.parent is None:
            obj.parent = root
    return root
