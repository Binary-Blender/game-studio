"""Scanned trees (Poly Haven, CC0: docs/credits.md) made light enough to play among.

  blender --background --disable-autoexec --python art_src/make_trees.py -- <downloads> <work folder> [name...] [--mesh]

--mesh skips the pictures.

For each tree: pictures of the full model from eight sides at two heights (what you see from
further off), and a light mesh for close up. art_src/pack_trees.py then packs the pictures.
"""
import json
import math
import os
import sys

import bpy
from mathutils import Matrix, Vector

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
import palms

SRC, WORK = sys.argv[sys.argv.index("--") + 1:][:2]
ONLY = [a for a in sys.argv[sys.argv.index("--") + 3:] if a != "--mesh"]
MODELS = os.path.join(os.path.dirname(os.path.abspath(__file__)), "..", "assets", "models")
TILE = (384, 480)
SIDES, RISES = 8, (8.0, 42.0)
# name: [file, full object, light object, triangles to keep, scale]
TREES = {
    "fir_a": ["fir_sapling_medium", "fir_sapling_medium_a_LOD0", "fir_sapling_medium_a_LOD2", 5200, 0.98],
    "fir_b": ["fir_sapling_medium", "fir_sapling_medium_b_LOD0", "fir_sapling_medium_b_LOD2", 3800, 0.84],
    "leafy": ["tree_small_02", "tree_small_02_LOD0", None, 0, 1.45],
    "quiver_a": ["quiver_tree_01", "quiver_tree_01_LOD0", "quiver_tree_01_LOD3", 6500, 2.6],
    "quiver_b": ["quiver_tree_02", "quiver_tree_02_LOD0", "quiver_tree_02_LOD3", 4500, 2.9],
    "shrub": ["searsia_lucida", "searsia_lucida_a_LOD0", None, 0, 1.0],
    "bush": ["didelta_spinosa", "didelta_spinosa_large_LOD0", None, 0, 0.8],
}
PALMS = {"palm_a": [11, 7.6, 1.7, 26], "palm_b": [29, 6.4, 0.7, 23]}      # seed, height, lean, fronds


def glow_material(old, mode):
    """The same surface, but shining its plain colour (or which way it faces) at the camera."""
    m = bpy.data.materials.new(old.name + "_" + mode)
    m.use_nodes = True
    n, l = m.node_tree.nodes, m.node_tree.links
    n.clear()
    out, mix = n.new("ShaderNodeOutputMaterial"), n.new("ShaderNodeMixShader")
    clear, glow = n.new("ShaderNodeBsdfTransparent"), n.new("ShaderNodeEmission")
    images = [x.image for x in old.node_tree.nodes if x.type == "TEX_IMAGE" and x.image]
    pick = lambda *keys: next((i for i in images if any(k in i.name.lower() for k in keys)), None)
    colour, alpha = pick("diff"), pick("alpha")
    if alpha:
        a = n.new("ShaderNodeTexImage")
        a.image = alpha
        alpha.colorspace_settings.name = "Non-Color"
        l.new(a.outputs["Color"], mix.inputs[0])
    else:
        mix.inputs[0].default_value = 1.0
    if mode == "colour":
        c, ao, times = n.new("ShaderNodeTexImage"), n.new("ShaderNodeAmbientOcclusion"), n.new("ShaderNodeVectorMath")
        c.image = colour
        ao.inputs["Distance"].default_value = 1.4
        ao.samples = 8
        times.operation = "MULTIPLY"
        lift = n.new("ShaderNodeMath")                 # never fully black inside
        lift.operation = "MULTIPLY_ADD"
        lift.inputs[1].default_value, lift.inputs[2].default_value = 0.8, 0.2
        l.new(ao.outputs["AO"], lift.inputs[0])
        l.new(c.outputs["Color"], times.inputs[0])
        l.new(lift.outputs[0], times.inputs[1])
        l.new(times.outputs[0], glow.inputs["Color"])
    else:
        g, times, plus = n.new("ShaderNodeNewGeometry"), n.new("ShaderNodeVectorTransform"), n.new("ShaderNodeVectorMath")
        times.vector_type, times.convert_from, times.convert_to = "NORMAL", "WORLD", "CAMERA"
        plus.operation = "MULTIPLY_ADD"
        plus.inputs[1].default_value, plus.inputs[2].default_value = (0.5, 0.5, -0.5), (0.5, 0.5, 0.5)
        l.new(g.outputs["Normal"], times.inputs[0])
        l.new(times.outputs[0], plus.inputs[0])
        l.new(plus.outputs[0], glow.inputs["Color"])
    l.new(clear.outputs[0], mix.inputs[1])
    l.new(glow.outputs[0], mix.inputs[2])
    l.new(mix.outputs[0], out.inputs[0])
    return m


def pictures(name, obj):
    scene = bpy.context.scene
    scene.render.engine = "CYCLES"
    scene.cycles.device = "CPU"
    scene.cycles.samples = 16
    scene.cycles.use_denoising = False
    scene.cycles.transparent_max_bounces = 64
    scene.cycles.max_bounces = 0
    scene.render.film_transparent = True
    scene.render.resolution_percentage = 100
    scene.render.resolution_x, scene.render.resolution_y = TILE
    scene.render.image_settings.file_format = "PNG"
    scene.render.image_settings.color_mode = "RGBA"
    scene.render.image_settings.color_depth = "8"
    for other in bpy.data.objects:
        other.hide_render = other is not obj
    obj.hide_render = False
    obj.hide_viewport = False
    obj.location = (0, 0, 0)
    box = [Vector(c) for c in obj.bound_box]
    height = max(c.z for c in box)
    radius = max(max(abs(c.x), abs(c.y)) for c in box) * 1.02
    cam = bpy.data.objects.new("eye", bpy.data.cameras.new("eye"))
    scene.collection.objects.link(cam)
    scene.camera = cam
    cam.data.type = "ORTHO"
    old = list(obj.data.materials)
    info = {"height": height, "radius": radius, "frames": []}
    for r, rise in enumerate(RISES):
        p = math.radians(rise)
        tall = max(height * math.cos(p) + 2 * radius * math.sin(p) * 0.8, 2 * radius * TILE[1] / TILE[0]) * 1.03
        cam.data.ortho_scale = tall                    # Blender measures the longer side
        info["frames"].append(tall)
        for mode in ("colour", "facing"):
            for i, m in enumerate(old):
                obj.data.materials[i] = glow_material(m, mode)
            scene.view_settings.view_transform = "Standard" if mode == "colour" else "Raw"
            for s in range(SIDES):
                a = s * math.tau / SIDES
                way = Vector((math.cos(a) * math.cos(p), math.sin(a) * math.cos(p), math.sin(p)))
                cam.location = Vector((0, 0, height / 2)) + way * 60
                cam.rotation_euler = way.to_track_quat("Z", "Y").to_euler()
                scene.render.filepath = os.path.join(WORK, f"{name}_{mode}_{r}_{s}.png")
                bpy.ops.render.render(write_still=True)
    with open(os.path.join(WORK, name + ".json"), "w") as f:
        json.dump(info, f)


def light_mesh(name, obj, keep, scale):
    if obj.name not in bpy.context.view_layer.objects:     # some come in a switched-off collection
        bpy.context.scene.collection.objects.link(obj)
    bpy.ops.object.select_all(action="DESELECT")
    obj.hide_viewport = False
    obj.hide_set(False)
    bpy.context.view_layer.objects.active = obj
    obj.select_set(True)
    obj.location = (0, 0, 0)
    tri = obj.modifiers.new("tri", "TRIANGULATE")
    bpy.ops.object.modifier_apply(modifier=tri.name)
    have = len(obj.data.polygons)
    if have > keep:
        d = obj.modifiers.new("less", "DECIMATE")
        d.ratio = keep / have
        bpy.ops.object.modifier_apply(modifier=d.name)
    obj.data.transform(Matrix.Scale(scale, 4))
    # Which part is which, and how deep inside the tree each corner is, in the vertex colour:
    # red = light that gets there, green = bark, alpha = how much it sways.
    if obj.data.color_attributes:
        for c in list(obj.data.color_attributes):
            obj.data.color_attributes.remove(c)
    col = obj.data.color_attributes.new("Col", "FLOAT_COLOR", "CORNER")
    top = max(v.co.z for v in obj.data.vertices)
    wide = max(math.hypot(v.co.x, v.co.y) for v in obj.data.vertices)
    for poly in obj.data.polygons:
        bark = not any(k in obj.data.materials[poly.material_index].name for k in ("twig", "leaf"))
        for li in poly.loop_indices:
            v = obj.data.vertices[obj.data.loops[li].vertex_index].co
            t = v.z / top
            out = math.hypot(v.x, v.y) / max(0.25, wide * (1.05 - t))
            low = 0.3 if name.startswith("fir") else 0.8        # needles shade a trunk; a bare one is lit
            shade = min(1.0, low + 0.75 * min(1.0, out) ** 1.2) * (0.75 + 0.25 * t)
            col.data[li].color = (shade, 1.0 if bark else 0.0, 0.0, min(0.98, out * 0.5 + t * 0.4))
    obj.data.color_attributes.active_color = col
    print("LIGHT", name, len(obj.data.polygons), "triangles from", have, "height", round(top, 2), "reach", round(wide, 2))
    path = os.path.join(MODELS, name + ".glb")
    bpy.ops.export_scene.gltf(filepath=path, use_selection=True, export_materials="EXPORT", export_image_format="NONE", export_texcoords=True, export_vertex_color="ACTIVE", export_tangents=False, export_yup=True)


def fuller(obj, turn, size):
    """A tree grown in a wood is thin: add the same tree again, turned and a little smaller."""
    again = obj.copy()
    again.data = obj.data.copy()
    again.data.transform(Matrix.Rotation(turn, 4, "Z") @ Matrix.Diagonal((size * 1.04, size * 1.04, size, 1)))
    bpy.context.scene.collection.objects.link(again)
    bpy.ops.object.select_all(action="DESELECT")
    for o in (again, obj):
        o.hide_viewport = False
        o.hide_set(False)
        o.location = (0, 0, 0)
        o.select_set(True)
    bpy.context.view_layer.objects.active = obj
    bpy.ops.object.join()


def texture_map(obj):
    """The firs keep their texture coordinates as a plain attribute, which neither the renderer
    nor the exporter reads (every twig comes out a solid card). Make it a real UV map."""
    data = obj.data
    if data.uv_layers:
        return
    old = data.attributes["UVMap"]
    flat = [0.0] * (len(old.data) * 3)
    old.data.foreach_get("vector", flat)
    data.attributes.remove(old)
    uv = [x for i, x in enumerate(flat) if i % 3 < 2]
    data.uv_layers.new(name="UVMap").data.foreach_set("uv", uv)


for name, how in PALMS.items():
    if not ONLY or name in ONLY:
        bpy.ops.wm.read_factory_settings(use_empty=True)
        palm = palms.grow(name, *how)
        if "--mesh" not in sys.argv:
            pictures(name, palm)
        light_mesh(name, palm, 99999, 1.0)


for name, (file, full, light, keep, scale) in TREES.items():
    if ONLY and name not in ONLY:
        continue
    bpy.ops.wm.open_mainfile(filepath=os.path.join(SRC, file, file + ".blend"), use_scripts=False)
    for o in (full, light):
        if o:
            texture_map(bpy.data.objects[o])
    if name == "bush":                                   # stands off to one side of its own origin
        data = bpy.data.objects[full].data
        box = [Vector(c) for c in bpy.data.objects[full].bound_box]
        middle = sum(box, Vector()) / 8
        data.transform(Matrix.Translation((-middle.x, -middle.y, -min(c.z for c in box))))
        data.update()
        bpy.context.view_layer.update()
    if light and name.startswith("fir"):
        for o in (full, light):
            fuller(bpy.data.objects[o], 1.9, 0.9)
    if "--mesh" not in sys.argv:
        pictures(name, bpy.data.objects[full])
    if light:
        light_mesh(name, bpy.data.objects[light], keep, scale)
