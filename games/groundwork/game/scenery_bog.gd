extends "res://game/scenery.gd"
## Soft Ground: reeds and pools in the valley bottom, the village up on its terrace, woods on the
## hills either side. The reeds go as the ground under them is driven on or covered.

const CLUMPS := 2600
const CHECKED := 90              # clumps looked at each frame

var _reeds: MultiMesh
var _stand: Array[Transform3D] = []
var _gone := PackedByteArray()
var _next := 0


func _place() -> void:
	_village()
	_woods()
	_bits()
	_wires(-52.0, 101.5, 11)
	_grow()


func _village() -> void:
	_put("clinic", _at(82, -34), 0.0)
	_put("church", _at(28, -50), 0.0, Color(0.95, 0.94, 0.9))
	var homes := [[44, -30, 0.3], [102, -46, -0.15], [48, -66, 0.1], [80, -68, -0.1], [10, -34, 0.25], [122, -36, -0.3], [106, -74, 0.0], [24, -80, 0.15], [-10, -52, 0.4], [142, -56, -0.35]]
	for i in homes.size():
		var h: Array = homes[i]
		_put("house_a" if i % 3 else "house_b", _at(h[0], h[1]), h[2], PAINTS[(i * 5 + 2) % PAINTS.size()])
		for k in 2:
			_tree("broad", h[0] + _rng.randf_range(-13, 13), h[1] - _rng.randf_range(9, 14), 0.8)
	_put("pickup", _at(70, -30), 1.3, PAINTS[4])
	_put("pickup", _at(96, -27), 0.2, PAINTS[1])


func _woods() -> void:
	for k in 560:                              # up the far side of the valley
		var x := _rng.randf_range(-330, 490)
		var z := -98.0 - absf(_rng.randfn(0, 62))
		_tree("pine" if _rng.randf() < 0.55 else "dark", x, z)
	for k in 340:                              # either end, thin near the water
		var off := 14.0 + absf(_rng.randfn(0, 80))
		var x := -off if _rng.randf() < 0.5 else 160.0 + off
		var z := _rng.randf_range(-90, 210)
		if absf(z - 94.0) < 11.0 or site.lay.bog(x, z) > 0.2:
			continue
		_tree("broad" if _rng.randf() < 0.4 else "dark", x, z)
	for k in 320:                              # behind the highway
		_tree("broad" if _rng.randf() < 0.5 else "dark", _rng.randf_range(-260, 420), 118.0 + absf(_rng.randfn(0, 55)))
	for p: Array in [[4, 14], [16, 8], [30, 12], [92, 10], [110, 16], [128, 9], [146, 14], [156, 22], [152, 84], [156, 74], [8, 104], [34, 108], [148, 107]]:
		_tree("broad" if p[1] < 90 else "dark", p[0], p[1], 0.8)


func _bits() -> void:
	for k in 11:
		_put("pole", _at(-52.0 + k * 27.0, 101.5), 0.0)
	for x: float in [-4.6, 4.6]:
		for k in 3:
			_put("cone", _at(58.0 + x, 80.5 + k * 2.6), _rng.randf())
	_put("sign", _at(50.5, 89.0), 0.0)
	_put("sign", _at(65.5, 33.5), PI)
	for f: Dictionary in site.spec.get("fixed", []):
		_put(f.model, _at(f.at[0], f.at[1]), deg_to_rad(f.yaw), PAINTS[int(f.get("tint", 0))])


# --- reeds -------------------------------------------------------------------------------------------

func _grow() -> void:
	var tries := 0
	while _stand.size() < CLUMPS and tries < 30000:
		tries += 1
		var x := _rng.randf_range(2, 158)
		var z := _rng.randf_range(20, 92)
		var wet: float = site.lay.bog(x, z)
		# Thickest round the edges of the pools, and in drifts.
		var h: float = site.ground.height(x, z)
		var drift: float = site.lay.wobble(x * 2.3 + 31.0, z * 2.3)
		if wet < 0.3 or h < -0.46 or drift < _rng.randf_range(-0.45, 0.35):
			continue
		var s := _rng.randf_range(0.65, 1.25) * (0.75 + 0.25 * wet)
		_stand.append(Transform3D(Basis(Vector3.UP, _rng.randf() * TAU).scaled(Vector3(s, s * _rng.randf_range(0.8, 1.2), s)), Vector3(x, h - 0.05, z)))
	_gone.resize(_stand.size())
	_reeds = MultiMesh.new()
	_reeds.transform_format = MultiMesh.TRANSFORM_3D
	_reeds.mesh = _clump()
	_reeds.instance_count = _stand.size()
	for i in _stand.size():
		_reeds.set_instance_transform(i, _stand[i])
	var n := MultiMeshInstance3D.new()
	n.multimesh = _reeds
	n.custom_aabb = AABB(Vector3(0, -2, 15), Vector3(160, 5, 80))
	n.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(n)


## A dozen blades and a few brown heads.
func _clump() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var r := RandomNumberGenerator.new()
	r.seed = 8
	for k in 13:
		var foot := Vector3(r.randfn(0, 0.2), 0, r.randfn(0, 0.2))
		var tall := r.randf_range(0.8, 1.6)
		var lean := Vector3(r.randfn(0, 0.22), tall, r.randfn(0, 0.22))
		var wide := Vector3(1, 0, 0).rotated(Vector3.UP, r.randf() * PI) * 0.025
		var low := Color(0.2, 0.22, 0.09)
		var high := Color(0.55, 0.5, 0.26) if k % 3 else Color(0.42, 0.47, 0.2)
		for v: Array in [[foot - wide, low], [foot + wide, low], [foot + lean, high]]:
			st.set_color(v[1])
			st.set_normal(Vector3(0, 1, 0))
			st.add_vertex(v[0])
		if k % 5 == 0:
			var top := foot + lean * 0.94
			var thick := wide * 1.3
			for v: Vector3 in [top - thick, top + thick, top + Vector3(0, 0.24, 0) + thick, top - thick, top + Vector3(0, 0.24, 0) + thick, top + Vector3(0, 0.24, 0) - thick]:
				st.set_color(Color(0.2, 0.11, 0.06))
				st.set_normal(Vector3(0, 1, 0))
				st.add_vertex(v)
	var mesh := st.commit()
	var look := StandardMaterial3D.new()
	look.vertex_color_use_as_albedo = true
	look.vertex_color_is_srgb = true
	look.cull_mode = BaseMaterial3D.CULL_DISABLED
	look.roughness = 0.9
	mesh.surface_set_material(0, look)
	return mesh


func refresh() -> void:
	if _stand.is_empty():
		return
	for k in CHECKED:
		_next = (_next + 1) % _stand.size()
		if _gone[_next]:
			continue
		var at := _stand[_next].origin
		var flat: bool = site.ground.loose(at.x, at.z) > 0.08
		if not flat:
			for m in site.machines:
				flat = flat or m.pos.distance_squared_to(Vector2(at.x, at.z)) < 5.0
		if flat:
			_gone[_next] = 1
			_reeds.set_instance_transform(_next, Transform3D(Basis.from_scale(Vector3.ZERO), at))
