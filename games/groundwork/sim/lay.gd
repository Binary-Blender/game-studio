extends RefCounted
## The lie of the land before anyone touches it, on the site and beyond it: how high, what's on
## top and how soft. Each kind of country has its own (lay_river.gd, lay_bog.gd).

const Defs := preload("res://sim/defs.gd")

var spec := {}

var _noise := FastNoiseLite.new()
var _roads: Array = []


func setup(spec_: Dictionary) -> void:
	spec = spec_
	_noise.seed = 7
	_noise.frequency = 0.03
	for road: Dictionary in spec.roads:
		var pts := PackedVector2Array()
		for q: Array in road.path:
			pts.append(Vector2(q[0], q[1]))
		_roads.append([pts, float(road.width) * 0.5, Defs.SURFACES[road.kind]])


## Anywhere, on the site or off it: Vector2(height, surface).
func lie(_x: float, _z: float) -> Vector2:
	return Vector2.ZERO


## How badly wheels sink, 0..1.
func soft(_x: float, _z: float) -> float:
	return 0.0


## The country outside the fence, `away` metres from it: the same, and hills.
func beyond(x: float, z: float, _away: float) -> Vector2:
	return lie(x, z)


func wobble(x: float, z: float) -> float:
	return _noise.get_noise_2d(x, z)


## Roads and yards: [surface, how flat they make the ground 0..1].
func paving(x: float, z: float, wob: float, kind: int) -> Array:
	var paved := 0.0
	for road: Array in _roads:
		var off := 1e9
		var pts: PackedVector2Array = road[0]
		for k in pts.size() - 1:
			off = minf(off, Geometry2D.get_closest_point_to_segment(Vector2(x, z), pts[k], pts[k + 1]).distance_to(Vector2(x, z)))
		if off < road[1] + wob * (1.2 if road[2] == Defs.GRAVEL else 0.0):
			kind = road[2] if kind != Defs.ASPHALT else kind
		paved = maxf(paved, clampf(road[1] + 1.5 - off, 0.0, 1.5) / 1.5)
	for yard: Dictionary in spec.yards:
		var q: Array = yard.rect
		var off := maxf(maxf(q[0] - x, x - q[0] - q[2]), maxf(q[1] - z, z - q[1] - q[3]))
		if off < 0.0:
			kind = Defs.SURFACES[yard.kind]
		paved = maxf(paved, clampf(1.5 - off, 0.0, 1.5) / 1.5)
	return [kind, paved]
