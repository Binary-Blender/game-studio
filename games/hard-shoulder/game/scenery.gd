extends Node3D
## Streams roadside props in and out around the camera. Each 20 m cell of road is
## seeded by its index, so the same stretch of road always looks the same. Props are
## placed in road coordinates (s along, d across) and follow the bends.
## The drivable band (|d| < 26) only gets low scrub that cars roll over.

const Look := preload("res://game/look.gd")
const Road := preload("res://sim/road.gd")

const CELL := 20.0
const AHEAD := 260.0
const BEHIND := 140.0

var seed := 1
var road: Road
var cells := {}   # index -> Array[Node3D]
var _pool := {}   # model name -> Array[Node3D]
var weeds: Array = []   # rolling tumbleweeds {node, s, d, vs, vd}


## A new haul: a new road, so every cell is rebuilt.
func reset(r: Road, seed_: int) -> void:
	for k in cells:
		for n in cells[k]:
			_release(n)
	cells.clear()
	road = r
	seed = seed_


func update(cam_s: float, dt: float) -> void:
	if road == null:
		return
	var lo := int(floor((cam_s - BEHIND) / CELL))
	var hi := int(floor((cam_s + AHEAD) / CELL))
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
		w["s"] += float(w["vs"]) * dt
		w["d"] += float(w["vd"]) * dt
		if float(w["s"]) < cam_s - BEHIND or absf(float(w["d"])) > 80.0:
			w["s"] = cam_s + AHEAD * randf_range(0.3, 0.9)
			w["d"] = -60.0 if float(w["vd"]) > 0.0 else 60.0
		var p := road.to_world(w["s"], w["d"])
		var vel2 := road.rel(w["s"], Vector2(w["vs"], w["vd"]))
		var vel := Vector3(vel2.x, 0.0, vel2.y)
		n.rotate(Vector3(vel.z, 0, -vel.x).normalized(), vel.length() * dt / 0.5)
		n.position = Vector3(p.x, 0.5 + absf(sin(float(w["d"]) * 0.7)) * 0.4, p.y)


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


## x along the road, z across it (the road's s and d); rot is relative to the road.
func _place(out: Array, name: String, x: float, z: float, rot: float, sc := 1.0) -> Node3D:
	var n := _take(name)
	var p := road.to_world(x, z)
	n.position = Vector3(p.x, 0.0, p.y)
	n.rotation = Vector3(0, rot - road.angle(x), 0)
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


func add_weeds(n: int, cam_s: float) -> void:
	for k in n:
		var w := Look.model("tumbleweed")
		add_child(w)
		weeds.append({"node": w, "s": cam_s + randf_range(-50, 200), "d": randf_range(-60, 60),
			"vs": randf_range(-1.0, 1.0), "vd": randf_range(2.0, 4.0) * (1.0 if randf() < 0.7 else -1.0)})
