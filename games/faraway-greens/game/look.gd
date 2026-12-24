extends RefCounted
## Materials, models, fonts and the colours of each place, made once and shared.
## Blender only names a toy's materials; the real ones are built here.

const MODEL_DIR := "res://assets/models/"
const SHADERS := "res://game/shaders/"

## Everything that makes one place look different from another.
const THEMES := {
	"alpine": {
		"index": 0, "sun": Color(1.0, 0.9, 0.74), "sun_energy": 2.5, "ambient": 0.85,
		"sky_ground": Color(0.5, 0.58, 0.62),
		"fog": Color(0.6, 0.71, 0.82), "fog_density": 0.00034, "fog_aerial": 0.45, "fog_sun": 0.08,
		"real": true, "saturation": 1.06,
		"grass_low": Color(0.14, 0.25, 0.08), "grass_high": Color(0.28, 0.36, 0.13),
		"fairway_a": Color(0.18, 0.31, 0.09), "fairway_b": Color(0.25, 0.38, 0.12),
		"green_a": Color(0.24, 0.42, 0.14), "green_b": Color(0.29, 0.47, 0.17),
		"earth": Color(0.36, 0.3, 0.2), "rock_a": Color(0.36, 0.35, 0.335), "rock_b": Color(0.54, 0.515, 0.48), "sand_a": Color(0.85, 0.77, 0.6), "top_a": Color(0.93, 0.95, 0.99),
		"trim": Color(0.95, 0.98, 0.9), "trim_glow": 0.0, "snow_line": 105.0,
		"shallow": Color(0.36, 0.66, 0.62), "middle": Color(0.08, 0.4, 0.47), "deep": Color(0.02, 0.16, 0.27), "clear_depth": 6.0, "wave": 0.9, "mirror": 0.16,
		"tuft": Color(1.0, 1.0, 0.85), "rail": "RailWood",
	},
	"tropic": {
		"index": 1, "sun": Color(1.0, 0.96, 0.87), "sun_energy": 2.7, "ambient": 0.95,
		"sky_ground": Color(0.35, 0.62, 0.72),
		"fog": Color(0.6, 0.82, 0.92), "fog_density": 0.00042, "fog_aerial": 0.5, "fog_sun": 0.05,
		"real": true, "saturation": 1.06, "sandy": true, "far_trees": ["palm_a", "jungle"],
		"grass_low": Color(0.15, 0.27, 0.07), "grass_high": Color(0.36, 0.43, 0.14),
		"fairway_a": Color(0.17, 0.32, 0.08), "fairway_b": Color(0.24, 0.4, 0.11),
		"green_a": Color(0.24, 0.43, 0.13), "green_b": Color(0.29, 0.49, 0.16),
		"earth": Color(0.86, 0.77, 0.6), "rock_a": Color(0.3, 0.24, 0.19), "rock_b": Color(0.62, 0.53, 0.42), "sand_a": Color(0.96, 0.87, 0.67), "top_a": Color(1, 1, 1),
		"trim": Color(1.0, 1.0, 0.95), "trim_glow": 0.0, "snow_line": 900.0,
		"shallow": Color(0.4, 0.74, 0.68), "middle": Color(0.05, 0.43, 0.5), "deep": Color(0.01, 0.13, 0.25), "clear_depth": 11.0, "wave": 1.0,
		"tuft": Color(0.85, 1.05, 0.75), "rail": "RailWhite",
	},
	"desert": {
		"index": 2, "sun": Color(1.0, 0.9, 0.76), "sun_energy": 2.7, "ambient": 0.8,
		"sky_ground": Color(0.6, 0.42, 0.3),
		"fog": Color(0.84, 0.74, 0.66), "fog_density": 0.0003, "fog_aerial": 0.35, "fog_sun": 0.1,
		"real": true, "saturation": 1.05, "bare": true, "far_trees": ["shrub", "shrub"],
		"grass_low": Color(0.33, 0.4, 0.15), "grass_high": Color(0.62, 0.53, 0.26),
		"fairway_a": Color(0.19, 0.31, 0.1), "fairway_b": Color(0.26, 0.38, 0.13),
		"green_a": Color(0.25, 0.42, 0.15), "green_b": Color(0.3, 0.47, 0.17),
		"earth": Color(0.69, 0.42, 0.28), "rock_a": Color(0.56, 0.31, 0.2), "rock_b": Color(0.72, 0.47, 0.32), "sand_a": Color(0.9, 0.78, 0.58), "top_a": Color(1, 1, 1),
		"trim": Color(0.98, 0.95, 0.86), "trim_glow": 0.0, "snow_line": 900.0,
		"shallow": Color(0.5, 0.62, 0.42), "middle": Color(0.16, 0.42, 0.36), "deep": Color(0.03, 0.2, 0.2), "clear_depth": 5.0, "wave": 0.6,
		"tuft": Color(1, 1, 1), "rail": "RailWood",
	},
}

## The later places: what each changes about the theme it grew from (a course file's "look").
const LOOKS := {
	"lake": {
		"sun": Color(1.0, 0.92, 0.78), "sun_energy": 2.6, "fog": Color(0.66, 0.76, 0.86), "fog_density": 0.0003,
		"grass_low": Color(0.24, 0.27, 0.08), "grass_high": Color(0.48, 0.38, 0.15), "earth": Color(0.84, 0.88, 0.94), "earth_layer": 4.0,
		"rock_a": Color(0.33, 0.33, 0.335), "rock_b": Color(0.55, 0.54, 0.52), "far_trees": ["larch_a", "pine_a"],
		"shallow": Color(0.42, 0.74, 0.72), "middle": Color(0.08, 0.5, 0.56), "deep": Color(0.02, 0.27, 0.38), "clear_depth": 5.0, "wave": 0.4, "mirror": 0.5,
	},
	"sky": {
		"sun": Color(1.0, 0.68, 0.42), "sun_energy": 3.0, "ambient": 0.8, "sky_ground": Color(0.75, 0.58, 0.56),
		"fog": Color(0.93, 0.7, 0.6), "fog_density": 0.00036, "fog_aerial": 0.3, "fog_sun": 0.16,
		"grass_low": Color(0.19, 0.27, 0.09), "grass_high": Color(0.4, 0.38, 0.16), "earth": Color(0.86, 0.87, 0.92), "earth_layer": 4.0,
		"rock_a": Color(0.34, 0.32, 0.32), "rock_b": Color(0.55, 0.5, 0.47), "far_trees": ["pine_b", "larch_b"],
		"cloud_lit": Color(1.0, 0.83, 0.68), "cloud_dim": Color(0.6, 0.5, 0.58),
	},
	"karst": {
		"sun": Color(1.0, 0.95, 0.84), "fog": Color(0.68, 0.84, 0.86), "fog_density": 0.00062, "fog_aerial": 0.4,
		"rock_a": Color(0.36, 0.34, 0.3), "rock_b": Color(0.7, 0.66, 0.58), "far_trees": ["jungle", "jungle"],
		"grass_low": Color(0.12, 0.25, 0.06), "grass_high": Color(0.3, 0.4, 0.12),
		"shallow": Color(0.46, 0.76, 0.6), "middle": Color(0.05, 0.43, 0.36), "deep": Color(0.01, 0.17, 0.17), "clear_depth": 9.0, "wave": 0.6,
	},
	"fire": {
		"sun": Color(1.0, 0.72, 0.53), "sun_energy": 2.5, "ambient": 1.7, "exposure": 1.6, "sky_ground": Color(0.3, 0.24, 0.32),
		"fog": Color(0.55, 0.38, 0.4), "fog_density": 0.00036, "fog_aerial": 0.3, "fog_sun": 0.2,
		"grass_low": Color(0.17, 0.33, 0.09), "grass_high": Color(0.34, 0.44, 0.16), "earth": Color(0.23, 0.205, 0.2), "sand_a": Color(0.5, 0.44, 0.4),
		"rock_a": Color(0.18, 0.16, 0.16), "rock_b": Color(0.34, 0.28, 0.26), "far_trees": ["jungle", "palm_a"], "hot": 1.0,
		"shallow": Color(0.2, 0.42, 0.45), "middle": Color(0.05, 0.24, 0.3), "deep": Color(0.015, 0.08, 0.14), "clear_depth": 7.0,
	},
	"falls": {
		"sun": Color(1.0, 0.94, 0.82), "sun_energy": 2.8, "fog": Color(0.8, 0.74, 0.7),
		"grass_low": Color(0.2, 0.36, 0.1), "grass_high": Color(0.52, 0.48, 0.22),
		"shallow": Color(0.55, 0.86, 0.8), "middle": Color(0.08, 0.62, 0.67), "deep": Color(0.02, 0.36, 0.5), "clear_depth": 3.2, "wave": 0.5, "mirror": 0.4,
	},
	"dunes": {
		"sun": Color(1.0, 0.7, 0.44), "sun_energy": 3.0, "ambient": 0.75, "sky_ground": Color(0.7, 0.48, 0.34),
		"fog": Color(0.93, 0.71, 0.54), "fog_density": 0.00042, "fog_aerial": 0.35, "fog_sun": 0.2,
		"earth": Color(0.8, 0.53, 0.31), "sand_a": Color(0.96, 0.84, 0.66), "grass_low": Color(0.28, 0.36, 0.13), "grass_high": Color(0.6, 0.5, 0.26), "ripple": 1.0,
	},
}


static func theme_of(spec: Dictionary) -> Dictionary:
	var out: Dictionary = THEMES[spec.theme].duplicate()
	out.merge(LOOKS.get(spec.get("look", ""), {}), true)
	return out


## name: [colour, roughness, metal, grime 0..1] for the plain ones.
const PLAIN := {
	"Wood": [Color(0.5, 0.32, 0.17), 0.8, 0.0, 0.7], "WoodDark": [Color(0.25, 0.15, 0.09), 0.8, 0.0, 0.6],
	"Stone": [Color(0.6, 0.57, 0.52), 0.9, 0.0, 0.8], "StoneDark": [Color(0.36, 0.35, 0.34), 0.9, 0.0, 0.7],
	"Plaster": [Color(0.95, 0.92, 0.85), 0.8, 0.0, 0.3], "Roof": [Color(0.58, 0.17, 0.1), 0.75, 0.0, 0.7],
	"Thatch": [Color(0.72, 0.56, 0.3), 0.95, 0.0, 0.9], "Snow": [Color(0.95, 0.97, 1.0), 0.6, 0.0, 0.0],
	"Bone": [Color(0.86, 0.79, 0.66), 0.85, 0.0, 0.6], "Sinter": [Color(0.78, 0.72, 0.62), 0.8, 0.0, 0.7], "Spring": [Color(0.12, 0.5, 0.55), 0.08, 0.0, 0.0],
	"CanvasBlue": [Color(0.13, 0.36, 0.62), 0.85, 0.0, 0.2], "CanvasGreen": [Color(0.16, 0.47, 0.36), 0.85, 0.0, 0.2],
	"Canvas": [Color(0.96, 0.93, 0.85), 0.85, 0.0, 0.2], "CanvasRed": [Color(0.86, 0.2, 0.13), 0.85, 0.0, 0.2],
	"Red": [Color(0.8, 0.12, 0.08), 0.4, 0.0, 0.3], "White": [Color(0.93, 0.94, 0.95), 0.4, 0.0, 0.15],
	"Brass": [Color(0.95, 0.7, 0.28), 0.28, 0.9, 0.2], "Iron": [Color(0.24, 0.25, 0.28), 0.45, 0.7, 0.4],
	"Trim": [Color(0.05, 0.05, 0.06), 0.6, 0.0, 0.0],
	"Skin": [Color(0.95, 0.88, 0.7), 0.7, 0.0, 0.3], "SkinMark": [Color(0.85, 0.25, 0.15), 0.7, 0.0, 0.2],
	"Rubber": [Color(0.07, 0.07, 0.075), 0.9, 0.0, 0.0], "Glass": [Color(0.05, 0.12, 0.18), 0.08, 0.5, 0.0],
	"Window": [Color(0.2, 0.3, 0.38), 0.15, 0.3, 0.0],
	"FlowerBox": [Color(0.85, 0.2, 0.3), 0.9, 0.0, 0.8],
	"RailWood": [Color(0.66, 0.43, 0.22), 0.7, 0.0, 0.5], "RailWhite": [Color(0.98, 0.97, 0.93), 0.5, 0.0, 0.1],
	"Paint": [Color(0.96, 0.72, 0.15), 0.6, 0.0, 0.3], "Adobe": [Color(0.77, 0.55, 0.38), 0.95, 0.0, 0.6], "Rust": [Color(0.42, 0.22, 0.13), 0.8, 0.4, 0.8],
}
## Which photographed surface a material wears (art_src/make_props.py), and how many repeats a
## metre. The buildings are oversized, so the planks and blocks are too.
const SURFACES := {
	"Wood": ["wood", 0.22], "WoodDark": ["wood", 0.22], "RailWood": ["wood", 0.4], "RailWhite": ["wood", 0.4],
	"Stone": ["stone", 0.2], "StoneDark": ["stone", 0.2], "Plaster": ["plaster", 0.12], "Adobe": ["plaster", 0.12],
	"Roof": ["tiles", 0.16], "Thatch": ["thatch", 0.25], "Rust": ["rust", 0.25], "Iron": ["rust", 0.3], "White": ["plaster", 0.1], "Bone": ["plaster", 0.3], "Sinter": ["plaster", 0.25],
}
const GLOWING := {
	"Lamp": [Color(1.0, 0.9, 0.6), 2.4], "WindowLit": [Color(1.0, 0.78, 0.4), 1.3], "TailLamp": [Color(1.0, 0.15, 0.08), 2.2],
}

static var _mats := {}
static var _scenes := {}
static var _fonts := {}
static var _tex := {}


## Bold for figures and headings, medium for reading.
static func font(bold := true) -> Font:
	var name := "barlow-condensed-700" if bold else "barlow-condensed-500"
	if not _fonts.has(name):
		# load(), never the file's own bytes: an exported game only holds the imported font.
		_fonts[name] = load("res://assets/fonts/%s.woff2" % name)
	return _fonts[name]


static func title_font() -> Font:
	if not _fonts.has("title"):
		_fonts["title"] = load("res://assets/fonts/oswald-600.woff2")
	return _fonts["title"]


## The noise every shader shares (art_src/make_noise.py).
static func noise() -> Texture2D:
	if not _tex.has("noise"):
		var raw := FileAccess.get_file_as_bytes("res://data/noise.bin").decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
		var img := Image.create_from_data(512, 512, false, Image.FORMAT_RGBA8, raw)
		img.generate_mipmaps()
		_tex["noise"] = ImageTexture.create_from_image(img)
	return _tex["noise"]


## The photographed ground: colour (true) or shape, one layer for each kind.
static func ground(colour: bool) -> TextureLayered:
	return load("res://assets/textures/%s.webp" % ("land_colour" if colour else "land_shape"))


static func texture(name: String) -> Texture2D:
	return load("res://assets/textures/%s.webp" % name)


## The painted maps of one course (art_src/make_scenery.py).
const SAND_LAYER := 3.0           # in ground.gdshaderinc

static func scenery(id: String, part: String) -> Texture2D:
	return load("res://assets/scenery/%s_%s.webp" % [id, part])


static func shader(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + name + ".gdshader")
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


static func _grime(amount: float) -> Texture2D:
	var key := "grime%.1f" % amount
	if not _tex.has(key):
		var n := FastNoiseLite.new()
		n.seed = 5
		n.frequency = 0.03
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
		var low := 1.0 - amount * 0.45
		g.colors = PackedColorArray([Color(low, low, low), Color(1.0 - amount * 0.12, 1.0 - amount * 0.13, 1.0 - amount * 0.15), Color.WHITE])
		var t := NoiseTexture2D.new()
		t.width = 256
		t.height = 256
		t.seamless = true
		t.noise = n
		t.color_ramp = g
		_tex[key] = t
	return _tex[key]


static func mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m := StandardMaterial3D.new()
	if GLOWING.has(name):
		m.albedo_color = GLOWING[name][0]
		m.emission_enabled = true
		m.emission = GLOWING[name][0]
		m.emission_energy_multiplier = GLOWING[name][1]
		m.roughness = 0.4
	else:
		if not PLAIN.has(name):
			push_warning("No material called %s in look.gd" % name)
		var p: Array = PLAIN.get(name, [Color(1, 0, 1), 0.8, 0.0, 0.0])
		m.albedo_color = p[0]
		m.roughness = p[1]
		m.metallic = p[2]
		if SURFACES.has(name):
			var kind: String = SURFACES[name][0]
			m.albedo_color = Color(p[0].r * 1.6, p[0].g * 1.6, p[0].b * 1.6)     # the photographs average 0.6
			m.albedo_texture = texture("prop_" + kind)
			m.normal_enabled = true
			m.normal_texture = texture("prop_%s_facing" % kind)
			m.normal_scale = 1.2
			m.uv1_triplanar = true
			m.uv1_scale = Vector3.ONE * float(SURFACES[name][1])
			m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
		elif p[3] > 0.0:
			m.albedo_texture = _grime(p[3])
			m.uv1_triplanar = true
			m.uv1_scale = Vector3(0.35, 0.35, 0.35) if not name.begins_with("Wood") else Vector3(0.9, 0.12, 0.9)
		if name.begins_with("Canvas") or name in ["WhiteTwoSided", "Paint"]:
			m.cull_mode = BaseMaterial3D.CULL_DISABLED
			m.backlight_enabled = name != "WhiteTwoSided"
			m.backlight = Color(0.35, 0.33, 0.3)
		if name in ["Red", "White"]:
			m.clearcoat_enabled = true
			m.clearcoat = 0.4
			m.clearcoat_roughness = 0.25
	_mats[name] = m
	return m


static func mesh(name: String) -> Mesh:
	if not _scenes.has(name):
		var scene: Node = (load(MODEL_DIR + name + ".glb") as PackedScene).instantiate()
		var found: Array[Node] = scene.find_children("*", "MeshInstance3D", true, false)
		_scenes[name] = (found[0] as MeshInstance3D).mesh
		scene.free()
	return _scenes[name]


## A toy or a building, with its named materials swapped for ours.
static func model(name: String) -> MeshInstance3D:
	var inst := MeshInstance3D.new()
	inst.name = name.to_pascal_case()
	inst.mesh = mesh(name)
	for i in inst.mesh.get_surface_count():
		var src := inst.mesh.surface_get_material(i)
		inst.set_surface_override_material(i, mat(src.resource_name.get_slice(".", 0) if src != null else ""))
	return inst


## A round soft dot for particles.
static func dot() -> Texture2D:
	if not _tex.has("dot"):
		var g := Gradient.new()
		g.offsets = PackedFloat32Array([0.0, 0.35, 1.0])
		g.colors = PackedColorArray([Color(1, 1, 1, 1), Color(1, 1, 1, 0.75), Color(1, 1, 1, 0)])
		var t := GradientTexture2D.new()
		t.width = 48
		t.height = 48
		t.gradient = g
		t.fill = GradientTexture2D.FILL_RADIAL
		t.fill_from = Vector2(0.5, 0.5)
		t.fill_to = Vector2(1.0, 0.5)
		_tex["dot"] = t
	return _tex["dot"]


static func particle_mat(additive: bool) -> StandardMaterial3D:
	var key := "particle%s" % additive
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
		m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
		m.vertex_color_use_as_albedo = true
		m.albedo_texture = dot()
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
		m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
		_mats[key] = m
	return _mats[key]
