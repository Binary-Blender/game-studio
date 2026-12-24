extends RefCounted
## One course: the holes (data/courses/<id>.json) and the land they lie in
## (<id>.terrain, baked by art_src/make_courses.py). Answers what the ball asks: how
## high is the ground here, which way does it face, what is it made of?

const Defs := preload("res://sim/defs.gd")
const Toys := preload("res://sim/toys.gd")

const DIR := "res://data/courses/"
const ORDER := ["cloudpine", "coral", "silver"]
const SOLID_CELL := 8.0

var id := ""
var spec := {}
var holes: Array = []
var gravity := 9.8
var carry := 1.0
var has_water := false
var water := -1000.0

var half := 320
var n := 641
var heights := PackedFloat32Array()
var edges := PackedByteArray()      # RGBA: fairway, green, sand outlines, wear
var sdf_range := 12.0
var header := {}
var _raw := PackedByteArray()
var _data_at := 0

## Trees and rocks: [x, y, z, trunk or rock radius, crown radius, height] by grid cell.
var _solids := {}


static func names() -> Array:
	return ORDER


static func read_spec(course_id: String) -> Dictionary:
	var data: Variant = JSON.parse_string(FileAccess.get_file_as_string(DIR + course_id + ".json"))
	return data if data is Dictionary else {}


static func load_course(course_id: String) -> RefCounted:
	var c := new()
	c.id = course_id
	c.spec = read_spec(course_id)
	c.holes = c.spec.holes
	c.gravity = float(c.spec.gravity)
	c.carry = float(c.spec.carry)
	c.has_water = c.spec.has("water")
	if c.has_water:
		c.water = float(c.spec.water)
	c._read_land(DIR + course_id + ".terrain")
	return c


func _read_land(path: String) -> void:
	_raw = FileAccess.get_file_as_bytes(path).decompress_dynamic(-1, FileAccess.COMPRESSION_GZIP)
	var head := _raw.decode_u32(0)
	header = JSON.parse_string(_raw.slice(4, 4 + head).get_string_from_utf8())
	_data_at = 4 + head
	half = int(header.half)
	n = half * 2 + 1
	sdf_range = float(header.sdf_range)
	heights = section("height").to_float32_array()
	edges = section("edges")
	var s := section("solids").to_float32_array()
	for i in range(0, s.size(), 6):
		var item := PackedFloat32Array([s[i], s[i + 1], s[i + 2], s[i + 3], s[i + 4], s[i + 5]])
		var key := Vector2i(floori(s[i] / SOLID_CELL), floori(s[i + 2] / SOLID_CELL))
		if not _solids.has(key):
			_solids[key] = []
		_solids[key].append(item)


## A named block of the .terrain file (the view reads its textures this way too).
func section(name: String) -> PackedByteArray:
	var at: Array = header.sections[name]
	return _raw.slice(_data_at + int(at[0]), _data_at + int(at[0]) + int(at[1]))


## The view has its textures; let go of the file's bytes.
func done_reading() -> void:
	_raw = PackedByteArray()


func inside(x: float, z: float, margin := 4.0) -> bool:
	return absf(x) < half - margin and absf(z) < half - margin


func height(x: float, z: float) -> float:
	var fx := clampf(x + half, 0.0, n - 1.001)
	var fz := clampf(z + half, 0.0, n - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var i := iz * n + ix
	return lerpf(lerpf(heights[i], heights[i + 1], fx), lerpf(heights[i + n], heights[i + n + 1], fx), fz)


func normal(x: float, z: float) -> Vector3:
	return Vector3(height(x - 0.6, z) - height(x + 0.6, z), 1.2, height(x, z - 0.6) - height(x, z + 0.6)).normalized()


## Metres to the edge of a kind of turf (0 fairway, 1 green, 2 sand); negative inside.
func edge(which: int, x: float, z: float) -> float:
	var fx := clampf(x + half, 0.0, n - 1.001)
	var fz := clampf(z + half, 0.0, n - 1.001)
	var ix := int(fx)
	var iz := int(fz)
	fx -= ix
	fz -= iz
	var i := (iz * n + ix) * 4 + which
	var v := lerpf(lerpf(edges[i], edges[i + 4], fx), lerpf(edges[i + n * 4], edges[i + n * 4 + 4], fx), fz)
	return (127.5 - v) / 127.5 * sdf_range


func ground(x: float, z: float) -> int:
	if edge(1, x, z) < 0.0:
		return Defs.GREEN
	if edge(2, x, z) < 0.0:
		return Defs.SAND
	if edge(0, x, z) < 0.0:
		return Defs.FAIRWAY
	# Beaches play as sand. The Moon's dust plays as rough.
	if has_water and spec.theme == "tropic" and height(x, z) < water + 1.7:
		return Defs.SAND
	if normal(x, z).y < 0.72:
		return Defs.STONE
	return Defs.ROUGH


func is_wet(x: float, z: float) -> bool:
	return has_water and height(x, z) < water - 0.15


func on_ground(x: float, z: float, up := 0.0) -> Vector3:
	return Vector3(x, height(x, z) + up, z)


func solids_near(x: float, z: float) -> Array:
	return _solids.get(Vector2i(floori(x / SOLID_CELL), floori(z / SOLID_CELL)), [])


func solid_count() -> int:
	var total := 0
	for key: Vector2i in _solids:
		total += _solids[key].size()
	return total


func tee(hole: int) -> Vector3:
	var t: Array = holes[hole].tee
	return on_ground(t[0], t[1], Defs.BALL_R)


func cup(hole: int) -> Vector3:
	var c: Array = holes[hole].cup
	return on_ground(c[0], c[1])


func rails(hole: int) -> Array:
	return header.rails[hole]


func toys(hole: int) -> Array:
	return Toys.build(self, holes[hole].features)


## The way down the hole: tee, the middle of each fairway piece, green. For the opening
## fly-over, the bot, and which way to face.
func route(hole: int) -> PackedVector3Array:
	var h: Dictionary = holes[hole]
	var out := PackedVector3Array([tee(hole)])
	for p: Dictionary in h.pads:
		for node: Array in p.path:
			out.append(on_ground(node[0], node[1]))
	out.append(cup(hole))
	return out


func distance_to_play(x: float, z: float, hole: int) -> float:
	var here := Vector2(x, z)
	var best := 1e9
	var r := route(hole)
	for i in r.size() - 1:
		var q := Geometry2D.get_closest_point_to_segment(here, Vector2(r[i].x, r[i].z), Vector2(r[i + 1].x, r[i + 1].z))
		best = minf(best, q.distance_to(here))
	return best
