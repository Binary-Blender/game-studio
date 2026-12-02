extends Node3D
## Streams roadside props in and out around the camera. Each 20 m cell is seeded by
## its index, so the same stretch of road always looks the same.
## The drivable band (|z| < 26) only gets low scrub that cars roll over.

const Look := preload("res://game/look.gd")

const CELL := 20.0
const AHEAD := 260.0
const BEHIND := 140.0

var seed := 1
var cells := {}   # index -> Array[Node3D]
var _pool := {}   # model name -> Array[Node3D]
var weeds: Array = []   # rolling tumbleweeds {node, vel}


func update(cam_x: float, dt: float) -> void:
	var lo := int(floor((cam_x - BEHIND) / CELL))
	var hi := int(floor((cam_x + AHEAD) / CELL))
	for k in cells.keys():
		if k < lo or k > hi:
			for n in cells[k]:
				_release(n)
			cells.erase(k)
	for i in range(lo, hi + 1):
		if not cells.has(i):
			cells[i] = _build(i)
	for w in weeds:
		var n: Node3D = w["node"]
		var vel: Vector3 = w["vel"]
		n.position += vel * dt
		n.rotate_object_local(Vector3(vel.z, 0, -vel.x).normalized(), vel.length() * dt / 0.5)
		n.position.y = 0.5 + absf(sin(n.position.z * 0.7)) * 0.4
		if n.position.x < cam_x - BEHIND or absf(n.position.z) > 80.0:
			n.position = Vector3(cam_x + AHEAD * randf_range(0.3, 0.9), 0.5, -60.0 if vel.z > 0.0 else 60.0)


func _take(name: String) -> Node3D:
	var arr: Array = _pool.get(name, [])
	if arr.size() > 0:
		var n: Node3D = arr.pop_back()
		n.visible = true
		return n
	var m := Look.model(name)
	m.set_meta("model", name)
	add_child(m)
	return m


func _release(n: Node3D) -> void:
	n.visible = false
	var name: String = n.get_meta("model")
	if not _pool.has(name):
		_pool[name] = []
	_pool[name].append(n)


func _place(out: Array, name: String, x: float, z: float, rot: float, sc := 1.0) -> Node3D:
	var n := _take(name)
	n.position = Vector3(x, 0.0, z)
	n.rotation = Vector3(0, rot, 0)
	n.scale = Vector3.ONE * sc
	out.append(n)
	return n


func _build(i: int) -> Array:
	var out: Array = []
	var r := RandomNumberGenerator.new()
	r.seed = hash(Vector2i(i, seed))
	var x0 := float(i) * CELL
	# Power line along the north side.
	if i % 2 == 0:
		_place(out, "power_pole", x0, -29.0, PI / 2.0 + r.randf_range(-0.04, 0.04))
	for side: float in [-1.0, 1.0]:
		# Scrub in the drivable band: low enough to drive over.
		for k in r.randi_range(1, 3):
			_place(out, "yucca", x0 + r.randf() * CELL, side * r.randf_range(11.5, 25.0), r.randf() * TAU, r.randf_range(0.18, 0.3))
		# Rocks and plants past the edge of the drivable desert.
		for k in r.randi_range(0, 3):
			var nm := "rock_a" if r.randf() < 0.55 else ("rock_b" if r.randf() < 0.75 else "rock_c")
			_place(out, nm, x0 + r.randf() * CELL, side * r.randf_range(29.0, 95.0), r.randf() * TAU, r.randf_range(0.6, 1.5))
		for k in r.randi_range(0, 2):
			_place(out, "yucca", x0 + r.randf() * CELL, side * r.randf_range(28.0, 80.0), r.randf() * TAU, r.randf_range(0.7, 1.3))
		if r.randf() < 0.22:
			_place(out, "dead_tree", x0 + r.randf() * CELL, side * r.randf_range(30.0, 70.0), r.randf() * TAU, r.randf_range(0.8, 1.3))
		if r.randf() < 0.05:
			_place(out, "billboard", x0 + 10.0, side * 34.0, PI / 2.0, 1.0)
		if r.randf() < 0.07:
			var hx := x0 + r.randf() * CELL
			var hz := side * r.randf_range(29.0, 44.0)
			_place(out, "hulk", hx, hz, r.randf() * TAU, 1.0)
			for k in r.randi_range(1, 3):
				_place(out, "barrel" if r.randf() < 0.6 else "tyres", hx + r.randf_range(-4, 4), hz + r.randf_range(-4, 4), r.randf() * TAU, 1.0)
		if r.randf() < 0.035:
			_place(out, "shack", x0 + r.randf() * CELL, side * r.randf_range(36.0, 55.0), r.randf_range(-0.3, 0.3) + (0.0 if side > 0 else PI), 1.0)
	if r.randf() < 0.012:
		_place(out, "gas_station", x0 + 10.0, -48.0, 0.0, 1.0)
	if i % 25 == 3:
		_place(out, "road_sign", x0, 27.5, -PI / 2.0, 1.0)
	return out


func add_weeds(n: int, cam_x: float) -> void:
	for k in n:
		var w := Look.model("tumbleweed")
		add_child(w)
		w.position = Vector3(cam_x + randf_range(-50, 200), 0.5, randf_range(-60, 60))
		weeds.append({"node": w, "vel": Vector3(randf_range(-1.0, 1.0), 0, randf_range(2.0, 4.0) * (1.0 if randf() < 0.7 else -1.0))})
