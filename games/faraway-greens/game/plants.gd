extends RefCounted
## The standing grass of the realistic look, built in code.

static var _made := {}


static func mesh(kind: String) -> ArrayMesh:
	if not _made.has(kind):
		match kind:
			"clump": _made[kind] = _clump(7)
	return _made.get(kind)


class Builder:
	var verts := PackedVector3Array()
	var normals := PackedVector3Array()
	var uvs := PackedVector2Array()
	var colours := PackedColorArray()
	var index := PackedInt32Array()

	func vert(p: Vector3, n: Vector3, uv: Vector2, c: Color) -> int:
		verts.append(p)
		normals.append(n.normalized())
		uvs.append(uv)
		colours.append(c)
		return verts.size() - 1

	func quad(a: int, b: int, c: int, d: int) -> void:
		index.append_array([a, b, c, a, c, d])

	func done() -> ArrayMesh:
		var arrays := []
		arrays.resize(Mesh.ARRAY_MAX)
		arrays[Mesh.ARRAY_VERTEX] = verts
		arrays[Mesh.ARRAY_NORMAL] = normals
		arrays[Mesh.ARRAY_TEX_UV] = uvs
		arrays[Mesh.ARRAY_COLOR] = colours
		arrays[Mesh.ARRAY_INDEX] = index
		var out := ArrayMesh.new()
		out.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arrays)
		return out


## A few blades of grass, one tall unit high. grass.gdshader gives them width: each corner
## sits on the blade's middle, with the way to push it as its normal and how far in uv.x.
static func _clump(blades: int) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = 12
	var b := Builder.new()
	for k in blades:
		var a := k * TAU / blades + rng.randf_range(-0.5, 0.5)
		var out := Vector3(cos(a), 0, sin(a))
		var side := Vector3(-sin(a), 0, cos(a)).rotated(Vector3.UP, rng.randf_range(-0.7, 0.7))
		var foot := out * rng.randf_range(0.03, 0.3)
		var tall := rng.randf_range(0.55, 1.1)
		var bend := rng.randf_range(0.05, 0.3)
		var ids := []
		for v: float in [0.0, 0.5]:
			var at := foot + out * bend * v * v + Vector3.UP * tall * v
			ids.append(b.vert(at, side, Vector2(-1, v), Color.WHITE))
			ids.append(b.vert(at, side, Vector2(1, v), Color.WHITE))
		var tip := b.vert(foot + out * bend + Vector3.UP * tall, side, Vector2(0, 1), Color.WHITE)
		b.quad(ids[0], ids[1], ids[3], ids[2])
		b.index.append_array([ids[2], ids[3], tip])
	return b.done()
