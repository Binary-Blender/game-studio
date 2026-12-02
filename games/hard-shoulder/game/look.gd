extends RefCounted
## Materials, models, textures and fonts, made once and shared.
## Blender only names the materials; the real ones are built here.

static var _mats := {}
static var _scenes := {}
static var _tex := {}
static var _fonts := {}

const MODEL_DIR := "res://assets/models/"


static func font(name: String) -> Font:
	if not _fonts.has(name):
		var f := FontFile.new()
		var path := "res://assets/fonts/%s.woff2" % name
		f.data = FileAccess.get_file_as_bytes(path)
		_fonts[name] = f
	return _fonts[name]


static func noise_tex(seed_: int, freq: float, size := 512, normal := false, ramp: Gradient = null, octaves := 4) -> NoiseTexture2D:
	var key := "n%d_%f_%d_%s_%s_%d" % [seed_, freq, size, normal, ramp != null, octaves]
	if ramp == null and _tex.has(key):
		return _tex[key]
	var n := FastNoiseLite.new()
	n.seed = seed_
	n.frequency = freq
	n.fractal_octaves = octaves
	var t := NoiseTexture2D.new()
	t.width = size
	t.height = size
	t.seamless = true
	t.noise = n
	t.as_normal_map = normal
	t.bump_strength = 6.0
	if ramp != null:
		t.color_ramp = ramp
	else:
		_tex[key] = t
	return t


static func grad(cols: Array, offs: Array = []) -> Gradient:
	var g := Gradient.new()
	var o := PackedFloat32Array()
	var c := PackedColorArray()
	for i in cols.size():
		o.append(offs[i] if offs.size() > i else float(i) / float(maxi(1, cols.size() - 1)))
		c.append(cols[i])
	g.offsets = o
	g.colors = c
	return g


static func _std(albedo: Color, rough: float, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = albedo
	m.roughness = rough
	m.metallic = metal
	return m


static func _grimed(m: StandardMaterial3D, seed_: int, strength := 0.35, scale := 0.6) -> StandardMaterial3D:
	m.albedo_texture = noise_tex(seed_, 0.02, 256, false,
		grad([Color(1, 1, 1), Color(1, 0.97, 0.92), Color(0.85 - strength * 0.3, 0.75 - strength * 0.3, 0.6 - strength * 0.3)], [0.0, 0.55, 1.0]))
	m.uv1_triplanar = true
	m.uv1_world_triplanar = true
	m.uv1_scale = Vector3.ONE * scale
	return m


static func mat(name: String) -> Material:
	if _mats.has(name):
		return _mats[name]
	var m: StandardMaterial3D
	match name:
		"Paint":
			m = _grimed(_std(Color(0.5, 0.5, 0.5), 0.36, 0.35), 3, 0.4)
			m.clearcoat_enabled = true
			m.clearcoat = 0.5
			m.clearcoat_roughness = 0.2
		"Trim":
			m = _std(Color(0.06, 0.06, 0.065), 0.55, 0.3)
		"Chrome":
			m = _std(Color(0.85, 0.85, 0.88), 0.12, 1.0)
		"Glass":
			m = _std(Color(0.04, 0.06, 0.08), 0.05, 0.6)
			m.metallic_specular = 1.0
		"Rubber":
			m = _std(Color(0.035, 0.035, 0.035), 0.92)
		"Rim":
			m = _std(Color(0.55, 0.55, 0.57), 0.3, 0.8)
		"Light":
			m = _std(Color(1, 0.95, 0.85), 0.2)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.9, 0.7)
			m.emission_energy_multiplier = 4.0
		"Tail":
			m = _std(Color(0.7, 0.05, 0.03), 0.3)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.1, 0.05)
			m.emission_energy_multiplier = 1.6
		"Bomb":
			m = _grimed(_std(Color(0.78, 0.16, 0.06), 0.45, 0.15), 41, 0.5)
		"Beacon":
			m = _std(Color(1.0, 0.5, 0.1), 0.3)
			m.emission_enabled = true
			m.emission = Color(1.0, 0.45, 0.05)
			m.emission_energy_multiplier = 5.0
		"Plate":
			m = _grimed(_std(Color(0.36, 0.37, 0.38), 0.42, 0.8), 5, 0.6, 0.8)
			m.normal_enabled = true
			m.normal_texture = noise_tex(9, 0.06, 256, true)
			m.normal_scale = 0.35
		"Rust":
			m = _std(Color(1, 1, 1), 0.85, 0.35)
			m.albedo_texture = noise_tex(21, 0.035, 256, false,
				grad([Color(0.22, 0.1, 0.05), Color(0.45, 0.22, 0.09), Color(0.3, 0.28, 0.26), Color(0.5, 0.3, 0.15)]))
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.7
			m.normal_enabled = true
			m.normal_texture = noise_tex(22, 0.08, 256, true)
			m.normal_scale = 0.5
		"Cloth":
			m = _std(Color(0.16, 0.13, 0.1), 0.95)
		"Skin":
			m = _std(Color(0.6, 0.42, 0.3), 0.7)
		"Canvas":
			m = _grimed(_std(Color(0.86, 0.83, 0.76), 0.75, 0.1), 31, 0.25, 0.12)
		"Rock":
			m = _std(Color(1, 1, 1), 0.95)
			m.albedo_texture = noise_tex(41, 0.05, 256, false,
				grad([Color(0.42, 0.3, 0.22), Color(0.62, 0.47, 0.35), Color(0.55, 0.42, 0.33), Color(0.72, 0.58, 0.45)]))
			m.uv1_triplanar = true
			m.uv1_world_triplanar = true
			m.uv1_scale = Vector3.ONE * 0.4
			m.normal_enabled = true
			m.normal_texture = noise_tex(42, 0.05, 256, true)
			m.normal_scale = 0.8
		"Bark":
			m = _std(Color(0.3, 0.25, 0.2), 0.95)
		"Wood":
			m = _grimed(_std(Color(0.48, 0.36, 0.25), 0.9), 51, 0.6, 0.5)
		"Metal":
			m = _grimed(_std(Color(0.5, 0.5, 0.52), 0.5, 0.7), 61, 0.5)
		"Sign":
			m = _grimed(_std(Color(0.85, 0.66, 0.25), 0.7), 71, 0.7, 0.3)
		"SignB":
			m = _grimed(_std(Color(0.12, 0.36, 0.22), 0.7), 72, 0.5, 0.4)
		"Concrete":
			m = _grimed(_std(Color(0.7, 0.67, 0.62), 0.9), 81, 0.8, 0.3)
		"Leaf":
			m = _std(Color(0.42, 0.46, 0.24), 0.85)
		"Sand":
			m = _std(Color(0.72, 0.57, 0.42), 0.95)
		_:
			m = _std(Color(0.5, 0.5, 0.5), 0.7)
	m.resource_name = name
	_mats[name] = m
	return m


## A model with its materials swapped for ours. paint: colour for the Paint material.
static func model(name: String, paint := Color(-1, 0, 0)) -> Node3D:
	if not _scenes.has(name):
		_scenes[name] = load(MODEL_DIR + name + ".glb")
	var inst: Node3D = (_scenes[name] as PackedScene).instantiate()
	var painted: StandardMaterial3D = null
	if paint.r >= 0.0:
		painted = (mat("Paint") as StandardMaterial3D).duplicate()
		painted.albedo_color = paint
	for mi in meshes(inst):
		var mesh := mi.mesh
		for i in mesh.get_surface_count():
			var src := mesh.surface_get_material(i)
			var nm := src.resource_name if src != null else ""
			nm = nm.get_slice(".", 0)
			if nm == "Paint" and painted != null:
				mi.set_surface_override_material(i, painted)
			else:
				mi.set_surface_override_material(i, mat(nm))
	return inst


static func meshes(n: Node) -> Array[MeshInstance3D]:
	var out: Array[MeshInstance3D] = []
	if n is MeshInstance3D:
		out.append(n)
	for c in n.get_children():
		out.append_array(meshes(c))
	return out


static func find(n: Node, prefix: String) -> Array[Node3D]:
	var out: Array[Node3D] = []
	if n is Node3D and n.name.begins_with(prefix):
		out.append(n)
	for c in n.get_children():
		out.append_array(find(c, prefix))
	return out


# ---------------------------------------------------------------- particle sprites

static func sprite(kind: String) -> Texture2D:
	if _tex.has("sprite_" + kind):
		return _tex["sprite_" + kind]
	var s := 64
	var img := Image.create(s, s, false, Image.FORMAT_RGBA8)
	var nz := FastNoiseLite.new()
	nz.seed = kind.hash()
	nz.frequency = 0.08
	nz.fractal_octaves = 3
	for y in s:
		for x in s:
			var u := (float(x) + 0.5) / float(s) * 2.0 - 1.0
			var v := (float(y) + 0.5) / float(s) * 2.0 - 1.0
			var r := sqrt(u * u + v * v)
			var a := 0.0
			match kind:
				"soft":
					a = clampf(1.0 - r, 0.0, 1.0)
					a = a * a
				"smoke":
					var n := nz.get_noise_2d(float(x), float(y)) * 0.5 + 0.5
					a = clampf(1.0 - r, 0.0, 1.0)
					a = clampf(a * a * (0.55 + 0.9 * n) * 1.3, 0.0, 1.0)
				"flash":
					var star := maxf(clampf(1.0 - absf(u) * 6.0, 0.0, 1.0) * clampf(1.0 - absf(v), 0.0, 1.0),
						clampf(1.0 - absf(v) * 6.0, 0.0, 1.0) * clampf(1.0 - absf(u), 0.0, 1.0))
					a = clampf(maxf(star, (1.0 - r * 1.4)), 0.0, 1.0)
				"spark":
					a = clampf(1.0 - absf(u) * 4.0, 0.0, 1.0) * clampf(1.0 - absf(v) * 1.1, 0.0, 1.0)
				"ring":
					a = clampf(1.0 - absf(r - 0.85) * 10.0, 0.0, 1.0)
				"scorch":
					var ang2 := atan2(v, u)
					var edge := 0.75 + 0.12 * sin(ang2 * 7.0) + 0.08 * sin(ang2 * 13.0 + 2.0)
					a = clampf((edge - r) / 0.4, 0.0, 1.0) * 0.85
			img.set_pixel(x, y, Color(1, 1, 1, a))
	img.generate_mipmaps()
	var t := ImageTexture.create_from_image(img)
	_tex["sprite_" + kind] = t
	return t


## Unshaded, vertex-coloured billboard material for particles.
static func particle_mat(kind: String, additive := false, billboard := true) -> StandardMaterial3D:
	var key := "pm_%s_%s_%s" % [kind, additive, billboard]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if additive else BaseMaterial3D.BLEND_MODE_MIX
	m.vertex_color_use_as_albedo = true
	m.albedo_texture = sprite(kind)
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	m.depth_draw_mode = BaseMaterial3D.DEPTH_DRAW_DISABLED
	if billboard:
		m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		m.billboard_keep_scale = true
	_mats[key] = m
	return m


static func glow_mat(c: Color, energy := 3.0) -> StandardMaterial3D:
	var key := "glow_%s_%f" % [c.to_html(), energy]
	if _mats.has(key):
		return _mats[key]
	var m := StandardMaterial3D.new()
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.albedo_color = c
	m.emission_enabled = true
	m.emission = c
	m.emission_energy_multiplier = energy
	_mats[key] = m
	return m
