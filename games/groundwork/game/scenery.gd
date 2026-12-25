extends Node3D
## What the levee is for: a small town behind the site, the woods round it and over the river,
## and the odds and ends of a working site. None of it moves, so it's drawn in batches.

const Look := preload("res://game/look.gd")

## Tree sheets (art_src of Faraway Greens): [row, height, picture heights low and high, reach, tints, size]
const TREES := {
	"broad": [4, 4.53, Vector2(7.643, 7.643), 2.6, Color(0.5, 0.62, 0.36), Color(0.85, 0.75, 0.42), 1.9],
	"dark": [4, 4.53, Vector2(7.643, 7.643), 2.6, Color(0.36, 0.48, 0.28), Color(0.56, 0.6, 0.34), 2.1],
	"pine": [0, 8.74, Vector2(9.549, 9.748), 2.8, Color(0.62, 0.78, 0.55), Color(0.85, 0.88, 0.6), 1.35],
}
const PAINTS := [Color(0.95, 0.95, 0.92), Color(0.62, 0.72, 0.78), Color(0.88, 0.8, 0.62), Color(0.66, 0.74, 0.62), Color(0.78, 0.5, 0.42), Color(0.75, 0.74, 0.72)]

var site
var _rng := RandomNumberGenerator.new()
var _things := {}                # model -> [[Transform3D, Color], ...]
var _trees := {}                 # kind -> [Transform3D, ...]


func setup(site_) -> void:
	site = site_
	_rng.seed = 21
	_town()
	_woods()
	_bits()
	for model: String in _things:
		_batch(model, _things[model])
	for kind: String in _trees:
		_wood(kind, _trees[kind])
	_wires()


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, site.lie(x, z).x, z)


func _put(model: String, at: Vector3, yaw: float, tint := Color.WHITE, size := 1.0) -> void:
	if not _things.has(model):
		_things[model] = []
	_things[model].append([Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at), tint])


func _tree(kind: String, x: float, z: float, size := 1.0) -> void:
	if not _trees.has(kind):
		_trees[kind] = []
	var s: float = TREES[kind][6] * size * _rng.randf_range(0.75, 1.25)
	_trees[kind].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), _at(x, z) - Vector3(0, 0.15, 0)))


func _town() -> void:
	for row in 3:
		var z := 121.0 + row * 38.0
		var x := -75.0 + row * 9.0
		while x < 245.0:
			var which := "house_a" if _rng.randf() < 0.55 else "house_b"
			var dx := _rng.randf_range(-2.0, 2.0)
			var dz := _rng.randf_range(-1.5, 2.5)
			# The front doors look at the road, which is north of the first row.
			_put(which, _at(x + dx, z + dz), PI, PAINTS[_rng.randi() % PAINTS.size()])
			if _rng.randf() < 0.5:
				_put("pickup", _at(x + dx - 8.0, z + dz - 6.0), PI * 0.5 + _rng.randf_range(-0.1, 0.1), PAINTS[_rng.randi() % PAINTS.size()])
			for k in 3:
				_tree("broad", x + _rng.randf_range(-11, 11), z + 13.0 + _rng.randf_range(-3, 5), 0.85)
			if _rng.randf() < 0.6:
				_tree("broad", x + 11.5, z - _rng.randf_range(4, 9), 0.7)
			x += _rng.randf_range(20.0, 27.0)
	_put("tower", _at(28, 188), 0.0)


func _woods() -> void:
	# Over the river.
	for k in 520:
		var x := _rng.randf_range(-330, 470)
		var z := -58.0 - absf(_rng.randfn(0, 45)) + 6.0 * sin(x * 0.03)
		_tree("pine" if _rng.randf() < 0.3 else "dark", x, z)
	# Either side of the site, thicker away from the road.
	for k in 330:
		var left := _rng.randf() < 0.5
		var off := 8.0 + absf(_rng.randfn(0, 70))
		var x := -off if left else 160.0 + off
		var z := _rng.randf_range(40, 230)
		if absf(z - 92.0) < 9.0 or (z > 104.0 and z < 205.0 and x > -90.0 and x < 255.0):
			continue
		_tree("broad" if _rng.randf() < 0.6 else ("pine" if _rng.randf() < 0.4 else "dark"), x, z)
	for k in 260:
		_tree("dark", _rng.randf_range(-300, 440), 215.0 + absf(_rng.randfn(0, 60)))
	# A few on the site's own edges, out of everyone's way.
	for p: Array in [[3, 60], [5, 78], [8, 47], [157, 47], [156, 72], [154, 82], [146, 44], [12, 106], [152, 108], [92, 110], [104, 109], [30, 110]]:
		_tree("broad", p[0], p[1], 0.8)


func _bits() -> void:
	for f: Dictionary in site.spec.get("fixed", []):
		_put(f.model, _at(f.at[0], f.at[1]), deg_to_rad(f.yaw), PAINTS[int(f.get("tint", 0))])
	for x: float in [-3.5, -1.2, 1.2, 3.5]:
		_put("cone", _at(152.0 + x * 0.4, 92.0 + x), _rng.randf())
		_put("cone", _at(8.0 + x * 0.4, 92.0 + x), _rng.randf())
	_put("sign", _at(155.0, 88.0), 0.0)
	_put("sign", _at(5.0, 96.0), PI)
	for k in 7:
		_put("barrier", _at(63.0 + k * 3.4, 101.0), PI * 0.5)
	for k in 11:
		_put("pole", _at(-52.0 + k * 27.0, 98.5), 0.0)


## Lines between the poles, sagging.
func _wires() -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for k in 10:
		for y: float in [-1.15, -0.45, 0.45, 1.15]:
			var a := _at(-52.0 + k * 27.0, 98.5) + Vector3(0, 8.7, y)
			var b := _at(-25.0 + k * 27.0, 98.5) + Vector3(0, 8.7, y)
			for i in 8:
				for t: float in [i / 8.0, (i + 1) / 8.0]:
					st.add_vertex(a.lerp(b, t) - Vector3(0, 0.75 * 4.0 * t * (1.0 - t), 0))
	var m := MeshInstance3D.new()
	m.mesh = st.commit()
	var dark := StandardMaterial3D.new()
	dark.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	dark.albedo_color = Color(0.06, 0.06, 0.065)
	m.material_override = dark
	m.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(m)


func _batch(model: String, all: Array) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.use_custom_data = true
	mm.mesh = Look.parts("props")[model]
	mm.instance_count = all.size()
	for i in all.size():
		mm.set_instance_transform(i, all[i][0])
		mm.set_instance_custom_data(i, (all[i][1] as Color).srgb_to_linear())
	var n := MultiMeshInstance3D.new()
	n.multimesh = mm
	n.material_override = Look.built()
	add_child(n)


## Pictures of trees that turn to face you, in patches so the ones off screen cost nothing.
func _wood(kind: String, all: Array) -> void:
	var t: Array = TREES[kind]
	var look := {"colour_sheet": Look.texture("tree_colour"), "facing_sheet": Look.texture("tree_facing"), "row": float(t[0]), "height": t[1], "frame": t[2], "reach": t[3], "tint_a": t[4], "tint_b": t[5]}
	var m := Look.shader("far_tree", look)
	var shade := Look.shader("far_tree", look)
	shade.set_shader_parameter("shadow_only", true)
	var groups := {}
	for x: Transform3D in all:
		var key := Vector2i(floori(x.origin.x / 90.0), floori(x.origin.z / 90.0))
		if not groups.has(key):
			groups[key] = []
		groups[key].append(x)
	for key: Vector2i in groups:
		var mm := MultiMesh.new()
		mm.transform_format = MultiMesh.TRANSFORM_3D
		mm.mesh = QuadMesh.new()
		mm.instance_count = groups[key].size()
		var box := AABB(groups[key][0].origin, Vector3.ZERO)
		for i in groups[key].size():
			mm.set_instance_transform(i, groups[key][i])
			box = box.expand(groups[key][i].origin)
		var near := key.x >= -1 and key.x <= 1 and key.y >= 0 and key.y <= 1
		for casts: bool in ([false, true] if near else [false]):
			var n := MultiMeshInstance3D.new()
			n.multimesh = mm
			n.material_override = shade if casts else m
			n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_SHADOWS_ONLY if casts else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			n.custom_aabb = box.grow(14.0)
			add_child(n)
