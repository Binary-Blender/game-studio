extends RefCounted
## Materials, models and fonts, made once and shared. Blender only names a part's materials;
## what each name looks like is written here, and every part is merged into one surface that
## carries those names as numbers (game/shaders/built.gdshader), so it costs one draw.

const SHADERS := "res://game/shaders/"
const PLASTER := 0.0
const CONCRETE := 1.0
const STONE := 2.0
const FELT := 3.0
const WOOD := 4.0
const BRICK := 5.0
const BARE := -1.0

## name: [colour, surface, repeats a metre, roughness, metal, glow, grime, glass, tinted]
const MATERIALS := {
	"Paint": [Color(0.93, 0.56, 0.06), BARE, 1.0, 0.42, 0.0, 0.0, 0.55, 0.0, 0.0],
	"PaintDark": [Color(0.13, 0.135, 0.14), BARE, 1.0, 0.5, 0.1, 0.0, 0.5, 0.0, 0.0],
	"Trim": [Color(0.055, 0.057, 0.06), BARE, 1.0, 0.65, 0.0, 0.0, 0.2, 0.0, 0.0],
	"Track": [Color(0.2, 0.18, 0.165), BARE, 1.0, 0.55, 0.6, 0.0, 0.8, 0.0, 0.0],
	"Frame": [Color(0.11, 0.11, 0.115), BARE, 1.0, 0.6, 0.3, 0.0, 0.8, 0.0, 0.0],
	"Steel": [Color(0.27, 0.265, 0.26), BARE, 1.0, 0.45, 0.6, 0.0, 0.7, 0.0, 0.0],
	"Worn": [Color(0.55, 0.53, 0.5), BARE, 1.0, 0.32, 0.8, 0.0, 0.6, 0.0, 0.0],
	"Chrome": [Color(0.8, 0.81, 0.83), BARE, 1.0, 0.16, 0.95, 0.0, 0.1, 0.0, 0.0],
	"Rust": [Color(0.32, 0.16, 0.09), BARE, 1.0, 0.85, 0.2, 0.0, 0.8, 0.0, 0.0],
	"Rubber": [Color(0.055, 0.055, 0.057), BARE, 1.0, 0.88, 0.0, 0.0, 0.7, 0.0, 0.0],
	"Glass": [Color(0.035, 0.055, 0.065), BARE, 1.0, 0.07, 0.1, 0.0, 0.05, 1.0, 0.0],
	"Decal": [Color(0.06, 0.06, 0.065), BARE, 1.0, 0.5, 0.0, 0.0, 0.3, 0.0, 0.0],
	"Lamp": [Color(1.0, 0.93, 0.78), BARE, 1.0, 0.3, 0.0, 1.4, 0.0, 0.0, 0.0],
	"TailLamp": [Color(0.75, 0.05, 0.03), BARE, 1.0, 0.3, 0.0, 0.7, 0.0, 0.0, 0.0],
	"Beacon": [Color(1.0, 0.5, 0.05), BARE, 1.0, 0.3, 0.0, 1.6, 0.0, 0.0, 0.0],
	"Rail": [Color(0.75, 0.62, 0.1), BARE, 1.0, 0.5, 0.0, 0.0, 0.4, 0.0, 0.0],
	"Vest": [Color(0.95, 0.35, 0.05), BARE, 1.0, 0.8, 0.0, 0.1, 0.2, 0.0, 0.0],
	"Denim": [Color(0.12, 0.17, 0.28), BARE, 1.0, 0.9, 0.0, 0.0, 0.3, 0.0, 0.0],
	"Skin": [Color(0.55, 0.36, 0.25), BARE, 1.0, 0.7, 0.0, 0.0, 0.0, 0.0, 0.0],
	"Hat": [Color(0.92, 0.92, 0.9), BARE, 1.0, 0.4, 0.0, 0.0, 0.2, 0.0, 0.0],
	"Load": [Color(0.25, 0.18, 0.12), BARE, 1.0, 0.95, 0.0, 0.0, 0.0, 0.0, 0.0],
	"Stucco": [Color(0.8, 0.68, 0.5), PLASTER, 0.35, 0.92, 0.0, 0.0, 0.8, 0.0, 0.0],
	"StuccoBack": [Color(0.66, 0.6, 0.5), PLASTER, 0.35, 0.92, 0.0, 0.0, 1.0, 0.0, 0.0],
	"Room": [Color(1, 1, 1), PLASTER, 0.25, 0.9, 0.0, 0.0, 0.5, 0.0, 1.0],
	"Block": [Color(0.42, 0.41, 0.395), CONCRETE, 0.5, 0.95, 0.0, 0.0, 0.5, 0.0, 0.0],
	"Broken": [Color(0.4, 0.375, 0.345), STONE, 0.8, 0.97, 0.0, 0.0, 0.2, 0.0, 0.0],
	"Ceiling": [Color(0.72, 0.71, 0.68), PLASTER, 0.4, 0.95, 0.0, 0.0, 0.7, 0.0, 0.0],
	"Carpet": [Color(0.27, 0.12, 0.09), PLASTER, 0.9, 1.0, 0.0, 0.0, 0.6, 0.0, 0.0],
	"Concrete": [Color(0.45, 0.44, 0.42), CONCRETE, 0.4, 0.9, 0.0, 0.0, 0.7, 0.0, 0.0],
	"RoofFelt": [Color(0.15, 0.15, 0.155), FELT, 0.4, 0.92, 0.0, 0.0, 0.8, 0.0, 0.0],
	"Trim2": [Color(0.22, 0.42, 0.43), PLASTER, 0.5, 0.6, 0.0, 0.0, 0.7, 0.0, 0.0],
	"Rebar": [Color(0.3, 0.17, 0.11), BARE, 1.0, 0.8, 0.4, 0.0, 0.6, 0.0, 0.0],
	"Steelwork": [Color(0.27, 0.42, 0.43), BARE, 1.0, 0.55, 0.3, 0.0, 0.9, 0.0, 0.0],
	"Door": [Color(0.55, 0.17, 0.1), WOOD, 0.3, 0.6, 0.0, 0.0, 0.7, 0.0, 0.0],
	"Window": [Color(0.05, 0.07, 0.08), BARE, 1.0, 0.1, 0.1, 0.0, 0.5, 1.0, 0.0],
	"Curtain": [Color(0.7, 0.6, 0.42), BARE, 1.0, 0.95, 0.0, 0.0, 0.7, 0.0, 0.0],
	"Timber": [Color(0.42, 0.29, 0.18), WOOD, 0.5, 0.85, 0.0, 0.0, 0.5, 0.0, 0.0],
	"Sheet": [Color(0.82, 0.8, 0.75), BARE, 1.0, 0.95, 0.0, 0.0, 0.4, 0.0, 0.0],
	"Blanket": [Color(0.45, 0.15, 0.12), BARE, 1.0, 0.95, 0.0, 0.0, 0.4, 0.0, 0.0],
	"SignRed": [Color(0.72, 0.13, 0.07), BARE, 1.0, 0.45, 0.0, 0.0, 0.8, 0.0, 0.0],
	"SignCream": [Color(0.88, 0.82, 0.68), BARE, 1.0, 0.5, 0.0, 0.15, 0.8, 0.0, 0.0],
	"SignGlow": [Color(1.0, 0.8, 0.45), BARE, 1.0, 0.4, 0.0, 0.9, 0.2, 0.0, 0.0],
	"Brick": [Color(0.45, 0.25, 0.18), BRICK, 0.5, 0.92, 0.0, 0.0, 0.4, 0.0, 0.0],
	"HouseWhite": [Color(0.78, 0.77, 0.72), WOOD, 0.35, 0.8, 0.0, 0.0, 0.5, 0.0, 1.0],
	"HouseRoof": [Color(0.17, 0.16, 0.16), FELT, 0.5, 0.95, 0.0, 0.0, 0.6, 0.0, 0.0],
	"Cone": [Color(0.95, 0.27, 0.04), BARE, 1.0, 0.6, 0.0, 0.05, 0.3, 0.0, 0.0],
}

static var _built := {}
static var _meshes := {}
static var _fonts := {}


## Bold for figures and headings, medium for reading.
static func font(bold := true) -> Font:
	return _font("barlow-condensed-700" if bold else "barlow-condensed-500")


static func title_font() -> Font:
	return _font("oswald-600")


static func _font(name: String) -> Font:
	if not _fonts.has(name):
		_fonts[name] = load("res://assets/fonts/%s.woff2" % name)
	return _fonts[name]


static func texture(name: String) -> Texture:
	return load("res://assets/textures/%s.webp" % name)


static func shader(name: String, params := {}) -> ShaderMaterial:
	var m := ShaderMaterial.new()
	m.shader = load(SHADERS + name + ".gdshader")
	for key: String in params:
		m.set_shader_parameter(key, params[key])
	return m


static func number(name: String) -> int:
	return MATERIALS.keys().find(name)


## The one material everything built wears. `muddy`: how far up the mud has splashed.
static func built(muddy := 0.0) -> ShaderMaterial:
	if not _built.has(muddy):
		var params: Array[Vector4] = []
		var extra: Array[Vector4] = []
		for name: String in MATERIALS:
			var k: Array = MATERIALS[name]
			params.append(Vector4(k[1], k[2], k[3], k[4]))
			extra.append(Vector4(k[5], k[6], k[7], k[8]))
		while params.size() < 48:
			params.append(Vector4.ZERO)
			extra.append(Vector4.ZERO)
		_built[muddy] = shader("built", {"built_colour": texture("built_colour"), "built_shape": texture("built_shape"), "noise_map": texture("noise"), "params": params, "extra": extra, "muddy": muddy})
	return _built[muddy]


static func load_mat() -> ShaderMaterial:
	if not _built.has("load"):
		_built["load"] = shader("load", {"ground_colour": texture("ground_colour"), "ground_shape": texture("ground_shape")})
	return _built["load"]


## Every part in a model file, merged: {name: ArrayMesh}.
static func parts(file: String) -> Dictionary:
	if not _meshes.has(file):
		var out := {}
		var scene: Node = load("res://assets/models/%s.glb" % file).instantiate()
		for n: Node in scene.find_children("*", "MeshInstance3D", true, false):
			out[String(n.name)] = merged((n as MeshInstance3D).mesh)
		scene.free()
		_meshes[file] = out
	return _meshes[file]


static func merged(mesh: Mesh) -> ArrayMesh:
	var v := PackedVector3Array()
	var n := PackedVector3Array()
	var uv := PackedVector2Array()
	var id := PackedVector2Array()
	var col := PackedColorArray()
	var index := PackedInt32Array()
	for s in mesh.get_surface_count():
		var a := mesh.surface_get_arrays(s)
		var from := v.size()
		var many: int = a[Mesh.ARRAY_VERTEX].size()
		v.append_array(a[Mesh.ARRAY_VERTEX])
		n.append_array(a[Mesh.ARRAY_NORMAL])
		if a[Mesh.ARRAY_TEX_UV] != null:
			uv.append_array(a[Mesh.ARRAY_TEX_UV])
		else:
			for i in many:                 # no map of its own: laid on from the side it faces
				var p: Vector3 = v[from + i]
				var f: Vector3 = n[from + i].abs()
				uv.append(Vector2(p.x, p.z) if f.y > 0.7 else (Vector2(p.z, p.y) if f.x > f.z else Vector2(p.x, p.y)))
		var mat := mesh.surface_get_material(s)
		var which := number(mat.resource_name) if mat != null else -1
		if which < 0:
			which = number("Concrete")
		var ids := PackedVector2Array()
		ids.resize(many)
		ids.fill(Vector2(which, 0))
		id.append_array(ids)
		var cols := PackedColorArray()
		cols.resize(many)
		cols.fill((MATERIALS.values()[which][0] as Color).srgb_to_linear())
		col.append_array(cols)
		for i: int in a[Mesh.ARRAY_INDEX]:
			index.append(i + from)
	var arrays := []
	arrays.resize(Mesh.ARRAY_MAX)
	arrays[Mesh.ARRAY_VERTEX] = v
	arrays[Mesh.ARRAY_NORMAL] = n
	arrays[Mesh.ARRAY_TEX_UV] = uv
	arrays[Mesh.ARRAY_TEX_UV2] = id
	arrays[Mesh.ARRAY_COLOR] = col
	arrays[Mesh.ARRAY_INDEX] = index
	var out := ArrayMesh.new()
	out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
	return out


## A lump of broken wall for the rubble: a few cracked blocks and a bent bar.
static func rubble_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 11
	for k in 5:
		var size := Vector3(rng.randf_range(0.16, 0.42), rng.randf_range(0.08, 0.22), rng.randf_range(0.14, 0.34))
		var turn := Basis.from_euler(Vector3(rng.randf_range(-0.7, 0.7), rng.randf() * TAU, rng.randf_range(-0.7, 0.7)))
		var at := Vector3(rng.randf_range(-0.42, 0.42), rng.randf_range(-0.02, 0.14), rng.randf_range(-0.42, 0.42))
		var name: String = ["Broken", "Stucco", "Broken", "Block", "Broken"][k]
		var c: Array[Vector3] = []
		for i in 8:
			var corner := Vector3(1 if i & 1 else -1, 1 if i & 2 else -1, 1 if i & 4 else -1) * size * rng.randf_range(0.35, 0.62)
			c.append(at + turn * corner)
		for f: Array in [[0, 2, 3, 1], [4, 5, 7, 6], [0, 1, 5, 4], [2, 6, 7, 3], [0, 4, 6, 2], [1, 3, 7, 5]]:
			_quad(st, c[f[0]], c[f[1]], c[f[2]], c[f[3]], name)
	return st.commit()


static func _quad(st: SurfaceTool, a: Vector3, b: Vector3, c: Vector3, d: Vector3, name: String) -> void:
	var n := (c - a).cross(b - a).normalized()
	var uv := [Vector2(0, 0), Vector2(0.4, 0), Vector2(0.4, 0.4), Vector2(0, 0.4)]
	var p := [a, b, c, d]
	for i: int in [0, 1, 2, 0, 2, 3]:
		st.set_normal(n)
		st.set_uv(uv[i] + Vector2(a.x, a.z))
		st.set_uv2(Vector2(number(name), 0))
		st.set_color((MATERIALS[name][0] as Color).srgb_to_linear())
		st.add_vertex(p[i])
