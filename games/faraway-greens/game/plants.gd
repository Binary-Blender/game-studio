extends RefCounted
## Trees and grass for the realistic look, built in code: a trunk, and cards that wear the
## painted branches in assets/textures/leaves.webp. The sizes match the solids the ball hits.

const FIR := Rect2(0.008, 0.008, 0.484, 0.984)      # the branch, stem at the bottom
const SPRAY := Rect2(0.508, 0.008, 0.484, 0.484)    # birch leaves

static var _made := {}


static func mesh(kind: String) -> ArrayMesh:
	if not _made.has(kind):
		match kind:
			"pine_a": _made[kind] = _fir(1, 8.6, 2.3, 11)
			"pine_b": _made[kind] = _fir(5, 6.6, 2.05, 9)
			"birch": _made[kind] = _birch(3, 6.6)
			"pine_a_far": _made[kind] = _fir(1, 8.6, 2.3, 5, true)
			"pine_b_far": _made[kind] = _fir(5, 6.6, 2.05, 4, true)
			"birch_far": _made[kind] = _birch(3, 6.6, 15)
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


static func _trunk(b: Builder, height: float, low: float, high: float, lean := Vector3.ZERO) -> void:
	var rows := []
	for i in 4:
		var t := i / 3.0
		var row := []
		for k in 6:
			var out := Vector3(cos(k * TAU / 6), 0, sin(k * TAU / 6))
			var at := Vector3(0, -0.3 + (height + 0.3) * t, 0) + lean * t * t
			row.append(b.vert(at + out * lerpf(low, high, t), out, Vector2.ZERO, Color(0.55 + 0.3 * t, 1.0, 0.0, 0.3 * t)))
		rows.append(row)
	for i in 3:
		for k in 6:
			b.quad(rows[i][k], rows[i + 1][k], rows[i + 1][(k + 1) % 6], rows[i][(k + 1) % 6])


static func _fir(seed_: int, height: float, width: float, rings: int, far := false) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := Builder.new()
	if not far:
		_trunk(b, height * 0.93, height * 0.026, 0.03)
	for i in rings:
		var t := (i + 0.15) / rings
		var y := height * lerpf(0.13, 0.95, pow(t, 0.92))
		var reach := width * pow(1.0 - t, 0.78) + 0.22
		var count := 7 if t < 0.55 else 6 if t < 0.8 else 4
		if far:
			count = 5 if t < 0.7 else 3
		var turn := rng.randf() * TAU
		for k in count:
			var a := turn + (k + rng.randf_range(-0.22, 0.22)) * TAU / count
			var out := Vector3(cos(a), 0, sin(a))
			var side := Vector3(-sin(a), 0, cos(a))
			var long := reach * rng.randf_range(0.85, 1.12)
			var wide := long * (0.62 if far else 0.36) + 0.12
			var rise := lerpf(-0.12, 0.75, t * t) + rng.randf_range(-0.08, 0.08)     # low boughs droop, the top reaches up
			var roll := rng.randf_range(-0.55, 0.55) * (1.5 if far else 1.0)
			var across := (side * cos(roll) + Vector3.UP * sin(roll)) * wide
			var foot := Vector3(0, y + rng.randf_range(-0.12, 0.12), 0)
			var rows := []
			var bends := 1 if far else 2
			for j in bends + 1:
				var u := j / float(bends)
				var at := foot + out * long * u + Vector3.UP * long * (rise * u - 0.3 * u * u)
				# Lit like the rounded tree it belongs to, not like a flat card.
				var n := out * 0.75 + Vector3.UP * (0.55 + 0.3 * u)
				var shade := lerpf(0.18, 1.0, pow(u, 0.8)) * lerpf(0.78, 1.0, t)
				var v := FIR.end.y - FIR.size.y * u
				rows.append([
					b.vert(at - across, n - side * 0.35, Vector2(FIR.position.x, v), Color(shade, 0, 0, u * 0.6 + t * 0.6)),
					b.vert(at + across, n + side * 0.35, Vector2(FIR.end.x, v), Color(shade, 0, 0, u * 0.6 + t * 0.6)),
				])
			for j in bends:
				b.quad(rows[j][0], rows[j][1], rows[j + 1][1], rows[j + 1][0])
	# The leader: two upright cards crossed.
	for k in 2:
		var side := Vector3(cos(k * PI / 2), 0, sin(k * PI / 2)) * 0.3
		var low := Vector3(0, height * 0.84, 0)
		var high := Vector3(0, height * 1.02, 0)
		b.quad(
			b.vert(low - side, Vector3(0, 1, 0) - side, Vector2(FIR.position.x, FIR.end.y), Color(0.7, 0, 0, 1)),
			b.vert(low + side, Vector3(0, 1, 0) + side, FIR.end, Color(0.7, 0, 0, 1)),
			b.vert(high + side, Vector3(0, 1, 0) + side, Vector2(FIR.end.x, FIR.position.y), Color(1, 0, 0, 1)),
			b.vert(high - side, Vector3(0, 1, 0) - side, FIR.position, Color(1, 0, 0, 1)))
	return b.done()


static func _birch(seed_: int, height: float, sprays := 46) -> ArrayMesh:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_
	var b := Builder.new()
	_trunk(b, height * 0.86, 0.15, 0.035, Vector3(0.25, 0, 0.12))
	var heart := Vector3(0.12, height * 0.68, 0.06)
	var size := Vector3(1.55, height * 0.33, 1.55)
	for i in sprays:
		# Spread evenly over an egg, a little inside its skin.
		var y := 1.0 - 2.0 * (i + 0.5) / sprays
		var a := i * 2.39996 + rng.randf_range(-0.2, 0.2)
		var out := Vector3(cos(a) * sqrt(1.0 - y * y), y, sin(a) * sqrt(1.0 - y * y))
		var depth := rng.randf_range(0.5, 0.98)
		var at := heart + out * size * depth
		var half := rng.randf_range(0.52, 0.8) * sqrt(46.0 / sprays)
		var face := (out + Vector3(rng.randf_range(-0.6, 0.6), rng.randf_range(-0.3, 0.7), rng.randf_range(-0.6, 0.6))).normalized()
		var x := face.cross(Vector3.UP if absf(face.y) < 0.9 else Vector3.RIGHT).normalized().rotated(face, rng.randf() * TAU)
		var z := face.cross(x)
		var ids := []
		for c: Vector2 in [Vector2(-1, -1), Vector2(1, -1), Vector2(1, 1), Vector2(-1, 1)]:
			var p := at + (x * c.x + z * c.y) * half
			var n := (p - heart) / size + Vector3.UP * 0.25
			var shade := lerpf(0.4, 1.0, smoothstep(0.35, 1.0, depth)) * lerpf(0.72, 1.0, clampf(out.y * 0.5 + 0.6, 0.0, 1.0))
			ids.append(b.vert(p, n, SPRAY.position + SPRAY.size * (c * 0.5 + Vector2(0.5, 0.5)), Color(shade, 0, 0, 0.8)))
		b.quad(ids[0], ids[1], ids[2], ids[3])
	return b.done()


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
