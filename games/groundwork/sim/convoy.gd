extends RefCounted
## The convoy the road is for: in from the highway, over the new road and up to the village.

const Defs := preload("res://sim/defs.gd")

const GAP := 13.0

var kinds: Array = []
var gone := 0.0                  # metres the first one has driven

var _site
var _line := PackedVector2Array()
var _far := PackedFloat32Array()
var _end := 0.0


func setup(site) -> void:
	_site = site
	kinds = site.spec.convoy.vehicles
	var curve := Curve2D.new()
	var pts: Array = site.spec.convoy.path
	for i in pts.size():
		var p := Vector2(pts[i][0], pts[i][1])
		var before := Vector2(pts[maxi(i - 1, 0)][0], pts[maxi(i - 1, 0)][1])
		var after := Vector2(pts[mini(i + 1, pts.size() - 1)][0], pts[mini(i + 1, pts.size() - 1)][1])
		var ease := (after - before).normalized() * minf(minf(p.distance_to(before) if i > 0 else 99.0, p.distance_to(after) if i < pts.size() - 1 else 99.0) * 0.4, 9.0)
		curve.add_point(p, -ease, ease)
	_line = curve.tessellate(5, 2.0)
	_far.append(0.0)
	for i in range(1, _line.size()):
		_far.append(_far[-1] + _line[i].distance_to(_line[i - 1]))
	var last := Vector2(site.spec.road.to[0], site.spec.road.to[1])
	var near := 1e9
	for i in range(1, _line.size()):
		var p := Geometry2D.get_closest_point_to_segment(last, _line[i - 1], _line[i])
		if p.distance_to(last) < near:
			near = p.distance_to(last)
			_end = _far[i - 1] + p.distance_to(_line[i - 1])
	site.clear_the_road()


func step(dt: float) -> void:
	var here := place(0)
	# Nobody on the road before the machines are off it.
	if gone + 14.0 > _start() and gone < _start() and _site.goal.blocked(_site, null):
		return
	for k in kinds.size():
		_site.goal.roll(place(k)[0], place(k)[1])
	gone += dt * (6.0 if _site.goal.near(here[0]) else 8.5)


func _start() -> float:
	return _end - _site.goal.length


func across() -> bool:
	return gone - GAP * (kinds.size() - 1) > _end + 8.0


## Where vehicle k is: [place, yaw]. Off the start of the line it's further back along it.
func place(k: int) -> Array:
	var s := gone - GAP * k
	if s <= 0.0:
		var d := (_line[1] - _line[0]).normalized()
		return [_line[0] + d * s, Defs.yaw_of(d)]
	var i := clampi(_far.bsearch(s), 1, _far.size() - 1)
	var d := (_line[i] - _line[i - 1])
	return [_line[i - 1] + d.normalized() * (s - _far[i - 1]), Defs.yaw_of(d)]
