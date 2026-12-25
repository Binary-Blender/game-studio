extends Node3D
## What stands round a site: houses, woods, poles and the odds and ends of a working site. None of
## it moves, so it's drawn in batches. scenery_river.gd and scenery_bog.gd say what goes where.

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
	_place()
	for model: String in _things:
		_batch(model, _things[model])
	for kind: String in _trees:
		_wood(kind, _trees[kind])


## Each country puts its own things out.
func _place() -> void:
	pass


## Every frame.
func refresh() -> void:
	pass


func _at(x: float, z: float) -> Vector3:
	return Vector3(x, site.lay.lie(x, z).x if Rect2(0, 0, 160, 112).has_point(Vector2(x, z)) else site.lay.beyond(x, z, maxf(maxf(-x, x - 160.0), maxf(-z, z - 112.0))).x, z)


func _put(model: String, at: Vector3, yaw: float, tint := Color.WHITE, size := 1.0) -> void:
	if not _things.has(model):
		_things[model] = []
	_things[model].append([Transform3D(Basis(Vector3.UP, yaw).scaled(Vector3.ONE * size), at), tint])


func _tree(kind: String, x: float, z: float, size := 1.0) -> void:
	if not _trees.has(kind):
		_trees[kind] = []
	var s: float = TREES[kind][6] * size * _rng.randf_range(0.75, 1.25)
	_trees[kind].append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3.ONE * s), _at(x, z) - Vector3(0, 0.15, 0)))


## Lines between poles along the road at z, sagging.
func _wires(from_x: float, z: float, many: int) -> void:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_LINES)
	for k in many - 1:
		for y: float in [-1.15, -0.45, 0.45, 1.15]:
			var a := _at(from_x + k * 27.0, z) + Vector3(0, 8.7, y)
			var b := _at(from_x + 27.0 + k * 27.0, z) + Vector3(0, 8.7, y)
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
