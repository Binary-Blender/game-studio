"""Battle backgrounds: real 3D dioramas built from the finished cutouts.

Every piece is a standing card textured with its rendered PNG, with a shaped
shadow lying behind it; haze thickens with distance; the painted dusk sky and
the Halo hang at the back. Rendered opaque and wide, with the middle of the
floor left open for the fight. Needs the other families rendered first.
"""
import json
import math
import os
import sys

sys.path.append(os.path.dirname(os.path.abspath(__file__)))
from envkit import *  # noqa: F401,F403
import envkit as K

ART = os.path.join(K.GAME, "art", "environments")
MANIFEST = {}
for part in os.listdir(K.PARTS):
    with open(os.path.join(K.PARTS, part)) as f:
        MANIFEST.update(json.load(f))


def _card_material(name, img, haze_color, haze_near, haze_far, haze_max, dim=1.0, shadow=False, opacity=1.0,
                   method="BLENDED", tint=None, shadow_alpha=0.38):
    mat = bpy.data.materials.new(name)
    mat.use_nodes = True
    nt = mat.node_tree
    nt.nodes.clear()
    N, L = nt.nodes.new, nt.links.new
    out = N("ShaderNodeOutputMaterial")
    tex = N("ShaderNodeTexImage")
    tex.image = img
    tex.interpolation = "Linear"
    emit = N("ShaderNodeEmission")
    transparent = N("ShaderNodeBsdfTransparent")
    mix_shader = N("ShaderNodeMixShader")
    if shadow:
        col = N("ShaderNodeRGB")
        col.outputs[0].default_value = (0.05, 0.04, 0.035, 1)
        L(col.outputs[0], emit.inputs[0])
        alpha = N("ShaderNodeMath")
        alpha.operation = "MULTIPLY"
        alpha.inputs[1].default_value = shadow_alpha
        L(tex.outputs["Alpha"], alpha.inputs[0])
        L(alpha.outputs[0], mix_shader.inputs[0])
    else:
        # Haze: mix toward the horizon colour by distance from the camera.
        cam = N("ShaderNodeCameraData")
        mr = N("ShaderNodeMapRange")
        mr.inputs["From Min"].default_value = haze_near
        mr.inputs["From Max"].default_value = haze_far
        mr.inputs["To Max"].default_value = haze_max
        L(cam.outputs["View Distance"], mr.inputs["Value"])
        mix = N("ShaderNodeMix")
        mix.data_type = "RGBA"
        L(mr.outputs["Result"], mix.inputs["Factor"])
        L(tex.outputs["Color"], mix.inputs["A"])
        mix.inputs["B"].default_value = (*C.hex_rgb(haze_color), 1)
        emit.inputs[1].default_value = dim
        col_out = mix.outputs["Result"]
        if tint:
            # A colour wash over the whole card (an overcast sky from the dusk one).
            tm = N("ShaderNodeMix")
            tm.data_type = "RGBA"
            tm.inputs["Factor"].default_value = tint[1]
            L(col_out, tm.inputs["A"])
            tm.inputs["B"].default_value = (*C.hex_rgb(tint[0]), 1)
            col_out = tm.outputs["Result"]
        L(col_out, emit.inputs[0])
        if opacity < 1.0:
            op = N("ShaderNodeMath")
            op.operation = "MULTIPLY"
            op.inputs[1].default_value = opacity
            L(tex.outputs["Alpha"], op.inputs[0])
            L(op.outputs[0], mix_shader.inputs[0])
        else:
            L(tex.outputs["Alpha"], mix_shader.inputs[0])
    L(transparent.outputs[0], mix_shader.inputs[1])
    L(emit.outputs[0], mix_shader.inputs[2])
    L(mix_shader.outputs[0], out.inputs[0])
    # DITHERED draws in the opaque pass (it writes depth), so blended water lies over it.
    for attr, val in (("surface_render_method", method), ("blend_method", "BLEND" if method == "BLENDED" else "HASHED")):
        try:
            setattr(mat, attr, val)
            break
        except (AttributeError, TypeError):
            continue
    return mat


class Stage:
    def __init__(self, haze="#b98a68", near=15.0, far=160.0, haze_max=0.45):
        self.haze, self.near, self.far, self.haze_max = haze, near, far, haze_max
        # Every card is self-lit, so lights only cost time (and shadow-map memory).
        for obj in [o for o in bpy.context.scene.objects if o.type == "LIGHT"]:
            bpy.data.objects.remove(obj)
        bpy.context.scene.eevee.taa_render_samples = 16

    def card(self, name, x, y, height=None, mirror=False, dim=1.0, z=0.0, shadow=True, haze=True, scale=1.0, reflect=None,
             tint=None):
        entry = MANIFEST[name]
        img = bpy.data.images.load(os.path.join(ART, os.path.basename(entry["file"])), check_existing=True)
        w, h = img.size
        if entry.get("frames"):
            w //= entry["frames"]    # strips: show frame 0 only
        height = (height or entry["height"]) * scale
        width = height * w / h
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, z + height / 2), rotation=(math.pi / 2, 0, 0))
        obj = bpy.context.active_object
        obj.scale = (width * (-1 if mirror else 1), height, 1)
        if entry.get("frames"):
            # Crop UVs to the first frame of the strip.
            for loop in obj.data.uv_layers.active.data:
                loop.uv.x = loop.uv.x / entry["frames"]
        mat = _card_material(name, img, self.haze, self.near, self.far, self.haze_max if haze else 0.0, dim, tint=tint)
        obj.data.materials.append(mat)
        if shadow and z == 0.0 and getattr(self, "long_shadows", None):
            self._long_shadow(name, img, entry, x, y, width, height, mirror)
            shadow = False
        if reflect is None:
            reflect = getattr(self, "reflections", False)
        if reflect and z == 0.0:
            # Upside-down twin under a see-through water floor: the flood's reflection.
            bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, -height / 2), rotation=(math.pi / 2, 0, 0))
            ref = bpy.context.active_object
            ref.scale = (width * (-1 if mirror else 1), -height, 1)
            if entry.get("frames"):
                for loop in ref.data.uv_layers.active.data:
                    loop.uv.x = loop.uv.x / entry["frames"]
            ref.data.materials.append(_card_material(name + "_ref", img, self.haze, self.near, self.far,
                                                     self.haze_max if haze else 0.0, dim * 0.8, method="DITHERED"))
            shadow = False     # a shadow on water would hide the reflection
        if shadow and z == 0.0:
            # The same silhouette laid flat behind the piece: a shaped cast shadow.
            bpy.ops.mesh.primitive_plane_add(size=1, location=(x + width * 0.08, y + height * 0.3, 0.01))
            sh = bpy.context.active_object
            sh.scale = (width * (-1 if mirror else 1), height * 0.6, 1)
            sh.rotation_euler = (0, 0, 0)
            if entry.get("frames"):
                for loop in sh.data.uv_layers.active.data:
                    loop.uv.x = loop.uv.x / entry["frames"]
            # Flip V so the piece's foot meets its shadow's near edge.
            for loop in sh.data.uv_layers.active.data:
                loop.uv.y = 1.0 - loop.uv.y
            sh.data.materials.append(_card_material(name + "_sh", img, self.haze, 0, 1, 0, shadow=True))
        return obj

    def _long_shadow(self, name, img, entry, x, y, width, height, mirror):
        """A low sun's shadow: the silhouette laid flat and stretched. length > 0 reaches
        back (light from the front); length < 0 reaches toward us (the sun behind the
        scene, as in the orchard). skew leans it sideways per metre of length."""
        length, skew, alpha = self.long_shadows
        u = 1.0 / entry.get("frames", 1)
        x0, x1 = x - width / 2, x + width / 2
        L = height * length
        verts = [(x0, y, 0.012), (x1, y, 0.012), (x1 + abs(L) * skew, y + L, 0.012), (x0 + abs(L) * skew, y + L, 0.012)]
        us = (u, 0.0) if mirror else (0.0, u)
        uvs = [(us[0], 0), (us[1], 0), (us[1], 1), (us[0], 1)]
        order = [0, 1, 2, 3] if L > 0 else [0, 3, 2, 1]     # keep the face pointing up
        mesh = bpy.data.meshes.new(name + "_lsh")
        mesh.from_pydata(verts, [], [order])
        uv = mesh.uv_layers.new()
        for loop, vi in zip(uv.data, order):
            loop.uv = uvs[vi]
        obj = bpy.data.objects.new(name + "_lsh", mesh)
        bpy.context.scene.collection.objects.link(obj)
        obj.data.materials.append(_card_material(name + "_lsh", img, self.haze, 0, 1, 0, shadow=True, shadow_alpha=alpha))

    def flat(self, name, x, y, size=None, rot=0.0, dim=1.0):
        """A flat piece (crater, blanket) lying on the ground, image top away from us."""
        entry = MANIFEST[name]
        img = bpy.data.images.load(os.path.join(ART, os.path.basename(entry["file"])), check_existing=True)
        w, h = img.size
        d = size or entry["height"]
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, 0.015), rotation=(0, 0, rot))
        obj = bpy.context.active_object
        obj.scale = (d * w / h, d, 1)
        obj.data.materials.append(_card_material(name, img, self.haze, self.near, self.far, self.haze_max, dim))
        return obj

    def ground(self, name, size=260.0, dim=0.92):
        entry = MANIFEST[name]
        img = bpy.data.images.load(os.path.join(ART, os.path.basename(entry["file"])), check_existing=True)
        bpy.ops.mesh.primitive_plane_add(size=size, location=(0, size / 2 - 20, 0))
        obj = bpy.context.active_object
        reps = size / entry["height"]
        for loop in obj.data.uv_layers.active.data:
            loop.uv *= reps
        obj.data.materials.append(_card_material(name, img, self.haze, self.near, self.far, self.haze_max, dim))
        return obj

    def water(self, name="water_surface", size=260.0, dim=0.9, opacity=0.78):
        """A flooded floor: the water tile, part see-through, over the reflections."""
        entry = MANIFEST[name]
        img = bpy.data.images.load(os.path.join(ART, os.path.basename(entry["file"])), check_existing=True)
        bpy.ops.mesh.primitive_plane_add(size=size, location=(0, size / 2 - 20, 0))
        obj = bpy.context.active_object
        reps = size / entry["height"]
        for loop in obj.data.uv_layers.active.data:
            loop.uv *= reps
        obj.data.materials.append(_card_material(name, img, self.haze, self.near, self.far, self.haze_max, dim,
                                                 opacity=opacity))
        self.reflections = True
        return obj

    def skylights(self, z, ys=(-2.0, 4.0, 10.0), color="#a9b3b4", strength=1.0, width=2.2):
        """Long strips of grey roof light running across the ceiling."""
        mat = self._flat_emit("skylight", color, strength)
        frame = self._flat_emit("skylight_frame", "#2a2e2e")
        for y in ys:
            C.box("sky_strip", (90, width, 0.05), (0, y, z - 0.05), mat)
            for x in range(-44, 45, 2):
                C.box("sky_mull", (0.12, width + 0.1, 0.1), (x, y, z - 0.1), frame)

    def sky(self, dim=1.0, halo=True, sun=True, sun_x=14.0, sun_z=10.0, tint=None, halo_dim=None):
        self.card("sky_dusk", 0, 130, height=95, z=-12, dim=dim, shadow=False, haze=False, tint=tint)
        if halo:
            self.card("halo", 0, 120, height=44, z=2, dim=halo_dim or dim, shadow=False, haze=False, tint=tint)
        if sun:
            self.card("sun", sun_x, 125, height=20, z=sun_z, dim=dim, shadow=False, haze=False)

    def room(self, color="#0e0c0b"):
        """Indoors: no sky, a dark room colour behind everything."""
        bg = bpy.context.scene.world.node_tree.nodes["Background"]
        bg.inputs[0].default_value = (*C.hex_rgb(color), 1)
        bg.inputs[1].default_value = 1.0

    def _glow_plane(self, name, color, strength, alpha, gradient):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        N, L = nt.nodes.new, nt.links.new
        out = N("ShaderNodeOutputMaterial")
        coord = N("ShaderNodeTexCoord")
        grad = N("ShaderNodeTexGradient")
        grad.gradient_type = gradient
        mapping = N("ShaderNodeMapping")
        if gradient == "SPHERICAL":
            mapping.inputs["Location"].default_value = (-0.5, -0.5, 0)
            mapping.inputs["Scale"].default_value = (2, 2, 2)
        L(coord.outputs["UV"], mapping.inputs["Vector"])
        L(mapping.outputs[0], grad.inputs["Vector"])
        mul = N("ShaderNodeMath")
        mul.operation = "MULTIPLY"
        mul.inputs[1].default_value = alpha
        L(grad.outputs["Fac"], mul.inputs[0])
        emit = N("ShaderNodeEmission")
        emit.inputs[0].default_value = (*C.hex_rgb(color), 1)
        emit.inputs[1].default_value = strength
        transparent = N("ShaderNodeBsdfTransparent")
        mix = N("ShaderNodeMixShader")
        L(mul.outputs[0], mix.inputs[0])
        L(transparent.outputs[0], mix.inputs[1])
        L(emit.outputs[0], mix.inputs[2])
        L(mix.outputs[0], out.inputs[0])
        for attr, val in (("surface_render_method", "BLENDED"), ("blend_method", "BLEND")):
            try:
                setattr(mat, attr, val)
                break
            except (AttributeError, TypeError):
                continue
        return mat

    def _flat_emit(self, name, color, strength=1.0):
        mat = bpy.data.materials.new(name)
        mat.use_nodes = True
        nt = mat.node_tree
        nt.nodes.clear()
        out = nt.nodes.new("ShaderNodeOutputMaterial")
        emit = nt.nodes.new("ShaderNodeEmission")
        emit.inputs[0].default_value = (*C.hex_rgb(color), 1)
        emit.inputs[1].default_value = strength
        nt.links.new(emit.outputs[0], out.inputs[0])
        return mat

    def ceiling(self, z, color, beam_color, beams="truss", y_back=12.0):
        """Close the room overhead: a dark ceiling plane plus structure the eye can read.
        beams: "truss" (steel roof trusses running front to back) or "tiles" (acoustic grid)."""
        bpy.ops.mesh.primitive_plane_add(size=1, location=(0, y_back / 2 - 10, z))
        plane = bpy.context.active_object
        plane.scale = (90, y_back + 20, 1)
        plane.data.materials.append(self._flat_emit("ceiling", color))
        line = self._flat_emit("ceiling_line", beam_color)
        if beams == "truss":
            for x in range(-36, 37, 6):
                C.box("truss", (0.35, y_back + 20, 0.5), (x, y_back / 2 - 10, z - 0.3), line)
            for y in (-4.0, 2.0, 8.0):
                C.box("purlin", (90, 0.25, 0.25), (0, y, z - 0.6), line)
        else:
            for x in range(-40, 41, 2):
                C.box("grid_x", (0.06, y_back + 20, 0.05), (x, y_back / 2 - 10, z - 0.03), line)
            for y in range(-10, int(y_back) + 1, 2):
                C.box("grid_y", (90, 0.06, 0.05), (0, y, z - 0.03), line)

    def pool(self, x, y, radius, color="#ffbf73", strength=1.0, alpha=0.4):
        """A soft disc of lamplight on the floor."""
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, 0.02))
        obj = bpy.context.active_object
        obj.scale = (radius * 2, radius * 1.4, 1)
        obj.data.materials.append(self._glow_plane("pool", color, strength, alpha, "SPHERICAL"))

    def beam(self, x, y, z_top, width, length, tilt_deg, color="#8fa3c8", alpha=0.12):
        """A shaft of window light: a slanted quad fading toward the floor."""
        bpy.ops.mesh.primitive_plane_add(size=1, location=(x, y, z_top - length / 2),
                                         rotation=(math.pi / 2, 0, math.radians(tilt_deg)))
        obj = bpy.context.active_object
        obj.scale = (width, length, 1)
        obj.rotation_euler = (math.pi / 2, math.radians(tilt_deg), 0)
        obj.data.materials.append(self._glow_plane("beam", color, 1.0, alpha, "LINEAR"))

    def render(self, name, w=2400, h=1100, cam=(0, -15, 2.6), look=(0, 10, 3.5), lens=30):
        scene = bpy.context.scene
        scene.render.film_transparent = False
        scene.render.resolution_x, scene.render.resolution_y = int(w * K.SCALE), int(h * K.SCALE)
        scene.render.resolution_percentage = 100
        cam_data = bpy.data.cameras.new("cam")
        cam_data.lens = lens
        cam_obj = bpy.data.objects.new("cam", cam_data)
        scene.collection.objects.link(cam_obj)
        scene.camera = cam_obj
        cam_obj.location = cam
        from mathutils import Vector
        cam_obj.rotation_euler = (Vector(look) - Vector(cam)).to_track_quat("-Z", "Y").to_euler()
        path = os.path.join(K.OUT, f"{name}.png")
        scene.render.filepath = path
        scene.render.image_settings.color_mode = "RGB"
        bpy.ops.render.render(write_still=True)
        if not K.PREVIEW:
            with open(os.path.join(K.PARTS, f"{name}.json"), "w") as f:
                json.dump({name: {"file": f"res://art/environments/{name}.png", "height": 9.0, "background": True}}, f)
        print(f"RENDERED {name}", flush=True)


def scene(name):
    def wrap(fn):
        if K.wanted(name):
            C.reset()
            fn(Stage())
        return fn
    return wrap


@scene("battle_yard")
def _(s):
    s.sky()
    s.ground("ground_dirt")
    s.card("skyline_far", -10, 85, scale=0.6)
    s.card("skyline_far", 60, 90, mirror=True, scale=0.6)
    s.card("skyline_near", 8, 55, scale=0.5)
    s.card("scrap_heaps", -22, 32, scale=0.7)
    s.card("scrap_heaps", 26, 34, mirror=True, scale=0.7)
    s.card("depot", -13, 16)
    s.card("titan_head", 13, 19)
    s.card("fence", -2.5, 10)
    s.card("fence", 3.8, 10.4)
    s.card("generator", 7.5, 8)
    s.card("sign_depot", -6.5, 5)
    s.card("barrel", -9, -1.5)
    s.card("barrel", -8.3, -0.6)
    s.card("crate", -10.2, -0.2)
    s.card("tires", 9.5, -0.8)
    s.render("battle_yard")


@scene("battle_road")
def _(s):
    s.sky(sun_x=-12)
    s.ground("ground_asphalt")
    s.card("skyline_far", 10, 90, scale=0.6)
    s.card("skyline_near", -12, 58, mirror=True, scale=0.5)
    s.card("scrap_heaps", 18, 36, scale=0.7)
    s.card("bridge_broken", -5, 24)
    s.card("road_sign", -8, 7)
    s.card("wrecked_car", 9, 8)
    s.card("rubble_pile", -8.0, 1.5)
    s.card("rubble_pile", 10, -0.5, mirror=True)
    s.card("barrel", 7.8, 2.5)
    s.render("battle_road")


@scene("battle_tower")
def _(s):
    s.haze = "#6f6878"
    s.sky(dim=0.62, sun=False)
    s.ground("ground_dirt", dim=0.7)
    s.card("skyline_far", 0, 90, dim=0.7, scale=0.6)
    s.card("scrap_heaps", -18, 34, dim=0.75, scale=0.7)
    s.card("scrap_heaps", 24, 36, mirror=True, dim=0.75, scale=0.7)
    s.card("relay_tower", 7, 26, dim=0.85, scale=0.8)
    s.card("cable_car", -9, 20, z=7.5, dim=0.8)
    s.card("generator", -7, 6, dim=0.85)
    s.card("fence", -3, 11, dim=0.8)
    s.card("crate", -9.5, 0.5, dim=0.85)
    s.card("crate", 9.5, 0, dim=0.85)
    s.render("battle_tower")


@scene("battle_suburb")
def _(s):
    s.haze = "#b4a08a"
    s.sky(sun_x=16)
    s.ground("ground_lawn")
    s.card("suburb_far", 0, 70, scale=0.7)
    s.card("suburb_far", 75, 75, mirror=True, scale=0.7)
    s.card("house_b", -14, 18)
    s.card("school", 12, 24)
    s.card("house_a", 0, 26, mirror=True)
    s.card("tree_dead", -5, 13)
    s.card("picket_fence", -2, 9)
    s.card("picket_fence", 4.5, 9.3)
    s.card("street_lamp", 7.5, 7)
    s.card("mailbox", -8.5, 2)
    s.card("hedge", 8.2, 1.5)
    s.card("lawn_patch", -8.5, 0.5)
    s.render("battle_suburb")


@scene("battle_depot")
def _(s):
    """Inside Depot Seven at night: lamplight pools, cold window light, the sorting floor."""
    s.haze, s.near, s.far, s.haze_max = "#171310", 10.0, 45.0, 0.55
    s.room("#0e0c0b")
    s.ceiling(6.4, "#120f0d", "#2a2420", beams="truss", y_back=10.0)
    s.ground("ground_concrete", dim=0.62)
    for x in (-24, -12, 0, 12, 24):
        s.card("interior_back_wall", x, 10, dim=0.62, shadow=False)
    for x in (-9.5, 9.5):
        s.card("interior_pillar", x, 7, dim=0.7)
    s.card("pigeonhole_rack", -4.6, 8.4, dim=0.75)
    s.card("shelf", 4.4, 8.3, dim=0.75)
    s.card("sorting_machine", -10.5, 4.2, dim=0.72)
    s.card("mail_sacks", 8.2, 3.0, dim=0.78)
    s.card("mail_sacks", -9.0, 0.6, mirror=True, dim=0.78)
    s.card("crate", 10.3, 0.2, dim=0.75)
    for x in (-6.0, 0.0, 6.0):
        s.card("hanging_lamp", x, 4.5, z=3.9, height=2.5, shadow=False, haze=False)
        s.pool(x, 4.0, 3.2, strength=1.0, alpha=0.32)
    for x in (-7.5, 2.0, 7.0):
        s.beam(x, 8.8, 5.6, 1.4, 6.5, 22, alpha=0.1)
    s.render("battle_depot", cam=(0, -15, 2.6), look=(0, 10, 3.0))


@scene("battle_hoa")
def _(s):
    """Chairman Prim's clubhouse: the meeting room as a stage, chairs in rows."""
    s.haze, s.near, s.far, s.haze_max = "#3a2e26", 12.0, 50.0, 0.35
    s.room("#1c1714")
    s.ceiling(4.75, "#3a3530", "#2a2622", beams="tiles", y_back=11.0)
    s.ground("ground_linoleum", dim=0.72)
    for x in (-16, -8, 0, 8, 16):
        s.card("clubhouse_wall", x, 11, dim=0.85, shadow=False)
    s.card("stage_curtain", 0, 9.0, dim=0.9)
    s.card("trophy_case", -7.5, 8.0, dim=0.85)
    s.card("trophy_case", 7.8, 8.0, mirror=True, dim=0.85)
    s.card("folding_chairs", -7.0, 2.0, dim=0.9)
    s.card("folding_chairs", 7.0, 2.4, mirror=True, dim=0.9)
    for x in (-5.0, 5.0):
        s.card("hanging_lamp", x, 5.0, z=2.85, shadow=False, haze=False)
        s.pool(x, 4.5, 3.0, strength=1.0, alpha=0.25)
    for x in (-9.0, -3.0, 3.5, 9.5):
        s.beam(x, 10.6, 3.6, 1.5, 4.8, -18, color="#e8c890", alpha=0.1)
    s.render("battle_hoa", cam=(0, -15, 2.6), look=(0, 10, 3.0))


# --- Chapter 3: the Drowned Mall -----------------------------------------------------------

@scene("battle_mall")
def _(s):
    """The flooded shopping gallery: shop fronts under grey roof light, the floor a
    sheet of still water holding their reflections."""
    s.haze, s.near, s.far, s.haze_max = "#4d5653", 12.0, 48.0, 0.4
    s.room("#161a19")
    s.ceiling(8.4, "#1f2423", "#2e3433", beams="truss", y_back=12.5)
    s.skylights(8.3, ys=(-3.0, 3.5, 10.0))
    s.water(dim=0.85)
    for x in (-24, -16, -8, 0, 8, 16, 24):
        s.card("mall_back_wall", x, 12.6, dim=0.78, shadow=False)
    s.card("store_front_a", -11.5, 11.4, dim=0.84)
    s.card("store_front_b", 0.0, 11.6, dim=0.84)
    s.card("store_front_c", 11.0, 11.4, dim=0.84)
    s.card("planter", -5.6, 10.0, dim=0.86)
    s.card("planter", 5.4, 10.2, mirror=True, dim=0.86)
    s.card("mannequin_display", -9.4, 5.0, dim=0.9)
    s.card("clothing_rack", -6.9, 0.2, dim=0.9)
    s.card("kiosk", 8.9, 4.4, mirror=True, dim=0.9)
    s.card("shopping_cart", 6.8, -1.2, mirror=True, dim=0.92)
    for x in (-8.0, -1.5, 5.0, 11.0):
        s.beam(x, 9.0, 8.2, 2.0, 8.5, 14, color="#b6c2c6", alpha=0.09)
    s.render("battle_mall", cam=(0, -15, 2.6), look=(0, 10, 3.4))


@scene("battle_foodcourt")
def _(s):
    """The food court on its raised terrazzo island, above the worst of the flood:
    dead stalls in a row, tables left mid-meal, a kiosk cart."""
    s.haze, s.near, s.far, s.haze_max = "#4f544e", 12.0, 48.0, 0.38
    s.room("#171a18")
    s.ceiling(8.4, "#1f2423", "#2e3433", beams="tiles", y_back=12.5)
    s.skylights(8.3, ys=(1.0, 9.0), width=3.0)
    s.ground("ground_mall_tile", dim=0.8)
    for x in (-24, -16, -8, 0, 8, 16, 24):
        s.card("mall_back_wall", x, 12.6, dim=0.78, shadow=False)
    for k, x in enumerate((-11.0, -5.2, 0.6, 6.4, 12.2)):
        s.card("food_counter", x, 10.6, mirror=k % 2 == 1, dim=0.86)
    s.card("planter", -2.2, 7.0, dim=0.88)
    s.card("food_table", -8.0, 5.8, dim=0.9)
    s.card("food_table", 6.8, 6.4, mirror=True, dim=0.9)
    s.card("food_table", -10.6, 1.4, dim=0.92)
    s.card("kiosk", 10.0, 2.0, mirror=True, dim=0.9)
    s.card("shopping_cart", -6.4, -0.6, dim=0.92)
    for x in (-6.0, 2.0, 9.0):
        s.beam(x, 9.0, 8.2, 2.6, 8.5, -12, color="#b6c2c6", alpha=0.08)
    s.render("battle_foodcourt", cam=(0, -15, 2.6), look=(0, 10, 3.4))


@scene("battle_mall_boss")
def _(s):
    """The grand atrium, where Valued Customer makes its stand: the wishing fountain,
    escalators climbing either side to the dark mezzanine, and the mall's neon woken
    for the show, pink and teal pools of it on the water."""
    s.haze, s.near, s.far, s.haze_max = "#3e3a46", 12.0, 50.0, 0.42
    s.room("#141218")
    s.ceiling(9.2, "#1a1820", "#2c2a33", beams="truss", y_back=13.0)
    s.skylights(9.1, ys=(5.0,), width=4.0, color="#9ea8ac", strength=0.85)
    s.water(dim=0.8, opacity=0.74)
    for x in (-24, -16, -8, 0, 8, 16, 24):
        s.card("mall_back_wall", x, 13.4, dim=0.7, shadow=False)
    s.card("cinema_marquee", 0.0, 12.2, dim=0.8)
    s.card("escalator", -9.5, 9.5, mirror=True, dim=0.82)
    s.card("escalator", 9.5, 9.5, dim=0.82)
    s.card("mall_fountain", 0.0, 7.6, dim=0.88)
    s.card("mannequin_display", -10.2, 4.6, dim=0.88)
    s.card("mannequin_display", 10.4, 4.8, mirror=True, dim=0.88)
    s.card("planter", -6.6, 5.6, dim=0.86)
    s.card("planter", 6.8, 5.8, mirror=True, dim=0.86)
    s.card("clothing_rack", 9.8, -0.4, mirror=True, dim=0.9)
    s.card("shopping_cart", -9.6, -0.2, dim=0.9)
    for x, c in ((-7.0, "#d06a9a"), (0.0, "#5ec4c0"), (7.0, "#d06a9a")):
        s.pool(x, 3.0, 3.6, color=c, strength=1.0, alpha=0.22)
    for x, c, t in ((-5.0, "#d06a9a", 16), (5.0, "#5ec4c0", -16)):
        s.beam(x, 6.0, 9.0, 1.6, 9.5, t, color=c, alpha=0.1)
    s.beam(0.0, 7.0, 9.0, 3.5, 9.5, 0, color="#b6c2c6", alpha=0.1)
    s.render("battle_mall_boss", cam=(0, -15, 2.6), look=(0, 10, 3.6))


# --- Chapter 4: No-Man's Orchard -----------------------------------------------------------

@scene("battle_orchard")
def _(s):
    """The orchard in the last gold hour: the sun going down into the hills behind rows
    of laden trees, long shadows reaching back across the grass, red flags in the
    minefield, Bushel's crates under the near trees."""
    s.haze, s.near, s.far, s.haze_max = "#c99a5e", 12.0, 120.0, 0.55
    s.long_shadows = (-1.7, 0.35, 0.55)        # the low sun is behind the trees: shadows reach for us
    s.sky(sun_x=-9.0, sun_z=1.0, halo_dim=0.6, tint=("#e8a860", 0.22))
    s.ground("ground_orchard_tile", dim=0.95)
    s.card("orchard_far", -8, 78, scale=0.85, shadow=False)
    s.card("orchard_far", 34, 82, mirror=True, scale=0.85, shadow=False)
    # Rows of trees receding, alternating kinds, the middle kept low and open.
    for row, (y, xs, sc) in enumerate(((40, range(-36, 40, 9), 0.95), (29, range(-31, 34, 8), 1.0),
                                       (20, (-25, -17, -9, 9, 17, 25), 1.0))):
        for k, x in enumerate(xs):
            name = "apple_tree_a" if (k + row) % 2 == 0 else "apple_tree_b"
            s.card(name, x + (row % 2) * 2.0, y + (k % 2) * 0.8, mirror=(k + row) % 3 == 0, scale=sc)
    s.card("apple_tree_b", -12.5, 8.5, mirror=True)
    s.card("apple_tree_a", 13.0, 9.5)
    s.card("bushel_cart", -9.5, 3.5)
    s.card("apple_crate", -6.2, 1.8)
    s.card("apple_crate", -5.5, 2.6, mirror=True)
    s.card("apple_crate", 9.2, 0.4)
    for x, y in ((4.5, 11.0), (7.0, 13.5), (-3.5, 14.0), (1.5, 16.5)):
        s.card("mine_marker", x, y)
    s.card("mine", 8.6, 3.6)
    s.card("mine_marker", 8.75, 3.7)
    s.render("battle_orchard")


@scene("battle_trench")
def _(s):
    """Down in the Line's trench under an overcast sky: the revetted wall with its sandbag
    parapet and wire, the watchtower and the blasted horizon showing over the top, grey
    smoke, sandbags and ammunition crates at the sides of a muddy floor."""
    s.haze, s.near, s.far, s.haze_max = "#8a8780", 12.0, 90.0, 0.5
    s.sky(sun=False, tint=("#8e8c86", 0.75), dim=0.95, halo_dim=0.5)
    s.ground("ground_mud_tile", dim=0.9)
    s.card("front_far", -6, 60, scale=0.9, shadow=False)
    s.card("front_far", 30, 64, mirror=True, scale=0.9, shadow=False)
    s.card("watchtower", 11.0, 22.0)
    s.card("burnt_tank", -14.0, 26.0, mirror=True)
    for x in (-24, -16, -8, 0, 8, 16, 24):
        s.card("trench_wall", x, 9.0, shadow=False)
    for x in (-13.0, -4.0, 6.0, 14.5):
        s.card("barbed_wire", x, 9.6, z=2.7)
    s.card("sandbags", -11.0, 5.0)
    s.card("sandbags", 11.5, 4.5, mirror=True)
    s.card("crate", -9.6, 0.4)
    s.card("crate", -10.4, 1.2, mirror=True)
    s.card("barrel", 9.4, 0.8)
    s.card("barbed_wire", 10.6, 6.5, mirror=True)
    s.render("battle_trench", cam=(0, -15, 2.6), look=(0, 10, 3.2))


@scene("battle_fire_control")
def _(s):
    """Inside Fire Control: a low concrete room, the CRT bank and the plotting board
    glowing green along the back wall, red alert lamps, sandbagged corners. The middle
    stays clear: the boss's plotting-table face fills it."""
    s.haze, s.near, s.far, s.haze_max = "#0f1a13", 10.0, 40.0, 0.45
    s.room("#0a0d0b")
    s.ceiling(4.0, "#262824", "#363933", beams="tiles", y_back=7.5)
    s.ground("ground_concrete", dim=0.62)
    for x in (-24, -16, -8, 0, 8, 16, 24):
        s.card("bunker_back_wall", x, 7.6, dim=0.78, shadow=False)
    s.card("sandbags", -10.0, 4.6, dim=0.78)
    s.card("sandbags", 10.4, 4.2, mirror=True, dim=0.78)
    s.card("crate", -9.6, 0.6, dim=0.8)
    s.card("barrel", 9.6, 0.9, dim=0.8)
    for x in (-10.0, -2.0, 6.0, 14.0):
        s.pool(x, 6.4, 3.0, color="#6ef090", strength=1.0, alpha=0.12)
    for x in (-8.0, 0.0, 8.0):
        s.pool(x, 6.8, 1.8, color="#ff5236", strength=1.0, alpha=0.1)
    for x in (-5.5, 5.5):
        s.card("hanging_lamp", x, 4.0, z=2.25, height=1.7, shadow=False, haze=False, dim=0.85)
        s.pool(x, 3.6, 2.6, color="#ffbd70", strength=1.0, alpha=0.12)
    s.render("battle_fire_control", cam=(0, -15, 2.0), look=(0, 10, 2.3))
