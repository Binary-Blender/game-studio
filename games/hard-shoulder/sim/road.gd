extends RefCounted
## The highway's centre line: straights and bends, built from the haul's seed so the
## same haul always has the same road. Distance along the road is `s` (the convoy's
## anchor_x is an `s`); `d` is the sideways offset, positive to the right of travel.
## Sampled every STEP metres; everything between samples is interpolated.

const Road := preload("res://sim/road.gd")

const STEP := 2.0
const BEFORE := 400.0      # road behind the start line
const AFTER := 600.0       # and past the finish
const START_STRAIGHT := 150.0
const MAX_HEADING := 1.2   # never swings more than about 70 degrees off the start line

var s0 := -BEFORE
var pts := PackedVector2Array()
var ang := PackedFloat32Array()   # heading at each sample, unwrapped
var curv := PackedFloat32Array()  # 1 / radius, signed: positive bends right


## A straight road, for tests that want one.
static func straight(length: float) -> Road:
	var r := Road.new()
	r._build([[length + BEFORE + AFTER, 0.0]])
	return r


static func make(index: int, seed_: int, length: float) -> Road:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_ * 2654435 + index * 97
	# Later hauls bend tighter and more often.
	var min_r := maxf(115.0, 160.0 - 6.0 * float(index - 1))
	var pieces: Array = [[BEFORE + START_STRAIGHT, 0.0]]   # both multiples of STEP
	var s := START_STRAIGHT
	var heading := 0.0
	while s < length + AFTER:
		var run := snappedf(rng.randf_range(90.0, 300.0) * (1.0 if index < 3 else 0.75), STEP)
		pieces.append([run, 0.0])
		s += run
		var bends := 2 if rng.randf() < 0.4 else 1   # an S-bend now and then
		var dir := 1.0 if rng.randf() < 0.5 else -1.0
		if heading > 0.45:
			dir = -1.0
		elif heading < -0.45:
			dir = 1.0
		for b in bends:
			var turn := rng.randf_range(0.35, 1.05)
			turn = minf(turn, MAX_HEADING - dir * heading)
			if turn < 0.15:
				dir = -dir
				turn = rng.randf_range(0.35, 0.8)
			var radius := rng.randf_range(min_r, min_r + 120.0)
			# Whole samples only, so the heading the generator tracks is the one built.
			var arc := maxf(STEP, floorf(turn * radius / STEP) * STEP)
			pieces.append([arc, dir / radius])
			heading += dir * arc / radius
			s += arc
			dir = -dir
	var r := Road.new()
	r._build(pieces)
	return r


func _build(pieces: Array) -> void:
	var p := Vector2(s0, 0.0)
	var h := 0.0
	pts.append(p)
	ang.append(h)
	curv.append(0.0)
	var carry := 0.0
	for pc in pieces:
		var left: float = float(pc[0]) + carry
		var k: float = pc[1]
		while left >= STEP:
			var mid := h + k * STEP * 0.5
			h += k * STEP
			p += Vector2.from_angle(mid) * STEP
			pts.append(p)
			ang.append(h)
			curv.append(k)
			left -= STEP
		carry = left


func end_s() -> float:
	return s0 + float(pts.size() - 1) * STEP


func _idx(s: float) -> Array:
	var f := clampf((s - s0) / STEP, 0.0, float(pts.size() - 1) - 0.0001)
	var i := int(f)
	return [i, f - float(i)]


func point(s: float) -> Vector2:
	var a := _idx(s)
	var i: int = a[0]
	return pts[i].lerp(pts[i + 1], a[1])


func angle(s: float) -> float:
	var a := _idx(s)
	var i: int = a[0]
	return lerpf(ang[i], ang[i + 1], a[1])


func curvature(s: float) -> float:
	return curv[int(_idx(s)[0]) + 1]


func tangent(s: float) -> Vector2:
	return Vector2.from_angle(angle(s))


## To the right of travel (sim +y on the straight start).
func normal(s: float) -> Vector2:
	var t := tangent(s)
	return Vector2(-t.y, t.x)


func to_world(s: float, d: float) -> Vector2:
	return point(s) + normal(s) * d


## An offset in the road's frame at s (x along the road, y across it), turned into the world.
func rel(s: float, off: Vector2) -> Vector2:
	return off.rotated(angle(s))


## World point to (s, d). hint: a nearby s, such as last tick's; the search walks from there.
func to_road(p: Vector2, hint: float) -> Vector2:
	var n := pts.size()
	var i := clampi(int(round((hint - s0) / STEP)), 0, n - 1)
	var best := p.distance_squared_to(pts[i])
	# Walk in big strides first when the hint is far off, then single samples.
	for stride: int in [16, 1]:
		var moved := true
		while moved:
			moved = false
			for di: int in [stride, -stride]:
				var j := i + di
				if j < 0 or j >= n:
					continue
				var dj := p.distance_squared_to(pts[j])
				if dj < best:
					best = dj
					i = j
					moved = true
					break
	# Project onto the segment either side of the nearest sample.
	var s := s0 + float(i) * STEP
	var bd := best
	for j: int in [i - 1, i]:
		if j < 0 or j + 1 >= n:
			continue
		var a := pts[j]
		var seg := pts[j + 1] - a
		var t := clampf((p - a).dot(seg) / seg.length_squared(), 0.0, 1.0)
		var q := a + seg * t
		var dq := p.distance_squared_to(q)
		if dq <= bd:
			bd = dq
			s = s0 + (float(j) + t) * STEP
	# The normals between samples are interpolated, so nudge s until p sits square on one.
	for k in 3:
		s += (p - point(s)).dot(tangent(s)) * 0.9
	return Vector2(s, (p - point(s)).dot(normal(s)))


## The sharpest point of the first bend at or after from_s, for tests and screenshots.
func next_bend(from_s: float) -> float:
	var a := _idx(from_s)
	var i: int = a[0]
	while i < curv.size() and curv[i] == 0.0:
		i += 1
	var best := i
	while i < curv.size() and curv[i] != 0.0:
		if absf(curv[i]) > absf(curv[best]):
			best = i
		i += 1
	return s0 + float(mini(best, curv.size() - 1)) * STEP
