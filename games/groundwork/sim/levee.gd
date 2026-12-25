extends RefCounted
## The levee: the shape it should be, how much of it is there, and where water would get past.

const Ground := preload("res://sim/ground.gd")

var id := "levee"
var z := 0.0
var height := 1.8
var top := 2.0                    # width of the crest
var wet := 1.5                    # run for each metre of rise, river side
var dry := 2.4                    # and on the land side
var x0 := 0.0
var x1 := 0.0
var sections := PackedFloat32Array()     # the crest of each metre of the gap

var _ground: Ground


func setup(spec: Dictionary, ground: Ground) -> void:
	_ground = ground
	z = spec.z
	height = spec.height
	top = spec.top
	wet = spec.wet
	dry = spec.dry
	x0 = spec.gap[0] - 2.0           # the old ends have slumped, so the job runs a little past them
	x1 = spec.gap[1] + 2.0
	sections.resize(int(x1 - x0))


## How high the levee should stand at a point.
func profile(at: Vector2) -> float:
	var d := at.y - z
	if d < 0.0:
		return clampf(height - (-d - top * 0.5) / wet, 0.0, height)
	return clampf(height - (d - top * 0.5) / dry, 0.0, height)


## The southern edge of its foot.
func toe() -> float:
	return z + top * 0.5 + height * dry


func measure() -> void:
	for i in sections.size():
		var low := 99.0
		for k: float in [0.25, 0.75]:
			var crest := 0.0
			for dz: float in [-0.75, -0.25, 0.25, 0.75, 1.25]:
				crest = maxf(crest, _ground.height(x0 + i + k, z + dz))
			low = minf(low, crest)
		sections[i] = maxf(low, 0.0)


func lowest() -> float:
	var low := 99.0
	for s in sections:
		low = minf(low, s)
	return low


## 0..1 of the earth that's needed.
func share() -> float:
	var sum := 0.0
	for s in sections:
		var k := clampf(s / height, 0.0, 1.0)
		sum += k * (0.35 + 0.65 * k)
	return sum / sections.size()


func shaped() -> bool:
	return lowest() > height - 0.17


## Would water standing this high get past? Looks for a way through, a metre at a time.
func holds(level: float) -> bool:
	var a := int(x0) - 4
	var w := int(x1) + 4 - a
	var z0 := int(z) - 6
	var h := 14
	var wetted := PackedByteArray()
	wetted.resize(w * h)
	var line := PackedInt32Array()
	for x in w:
		if _low(a + x, z0, level):
			wetted[x] = 1
			line.append(x)
	var n := 0
	while n < line.size():
		var i := line[n]
		n += 1
		var x := i % w
		var y := i / w
		if y == h - 1:
			return false
		for d: Vector2i in [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]:
			var x2 := x + d.x
			var y2 := y + d.y
			if x2 < 0 or y2 < 0 or x2 >= w or y2 >= h or wetted[y2 * w + x2]:
				continue
			if _low(a + x2, z0 + y2, level):
				wetted[y2 * w + x2] = 1
				line.append(y2 * w + x2)
	return true


func _low(x: int, y: int, level: float) -> bool:
	return _ground.height(x + 0.5, y + 0.5) < level - 0.02


## The dozer's next push: from the best heap behind the levee to where it's most needed.
## `duds`: heaps a push got nothing out of, with how much seemed to be there.
func next_pass(site, from: Vector2, duds := {}) -> Array:
	var heaps: Array = []
	var foot := toe()
	var x := x0 - 9.0
	while x <= x1 + 9.0:
		var y := foot - 3.0
		while y <= foot + 13.0:
			var extra := 0.0
			for dx: float in [-1.0, 0.0, 1.0]:
				for dy: float in [-1.0, 0.0, 1.0]:
					var p := Vector2(x + dx, y + dy)
					extra += maxf(_ground.loose(p.x, p.y) - profile(p) * _within(p.x), 0.0)
			if extra > maxf(1.1, float(duds.get(Vector2i(x, y), 0.0)) + 1.0):
				heaps.append([Vector2(x, y), extra])
			y += 2.0
		x += 2.0
	if heaps.is_empty():
		return []
	var best: Array = []
	var most := -1e9
	for i in sections.size():
		var need := height - sections[i]
		if need < 0.12:
			continue
		var to := Vector2(x0 + i + 0.5, z - top * 0.5 + 0.2)
		for h: Array in heaps:
			var at: Vector2 = h[0]
			var side := absf(at.x - to.x)
			if side > (at.y - to.y) * 1.1:
				continue
			var score: float = minf(h[1], 7.0) * 1.0 + need * need * 3.0 - side * 0.7 - from.distance_to(at) * 0.05 - (at.y - foot) * 0.08
			if site.near_machine(at, 5.5, site.dozer()):
				score -= 6.0
			if score > most:
				most = score
				best = [at, to, h[1]]
	if best.is_empty():
		return []
	# Start behind the whole heap, not in the middle of it.
	var way: Vector2 = (best[1] - best[0]).normalized()
	var a: Vector2 = best[0]
	for k in 5:
		if _ground.loose(a.x - way.x, a.y - way.y) > 0.25:
			a -= way
	return [a, best[1], Vector2i(best[0]), best[2]]


## The line the blade holds.
func blade_line(p: Vector2, _load: Vector3) -> float:
	return maxf(_ground.base[_ground.index(p.x, p.y)] + 0.04, profile(p) if p.x > x0 - 3.0 and p.x < x1 + 3.0 else 0.0)


## Is this on the gap, or just behind it?
func near(p: Vector2) -> bool:
	return p.x > x0 - 4.0 and p.x < x1 + 4.0 and p.y > z - 6.0 and p.y < toe() + 5.0


## Where a truck tips next: behind the levee, by the lowest part of it.
func tipping(site, m) -> Dictionary:
	var best := {}
	var least := 1e9
	var foot := toe()
	var x := x0 - 3.0
	while x <= x1 + 3.0:
		var need := 0.0
		var share_ := 0.0                      # so the ends of the gap count like the middle
		for i in sections.size():
			var close := maxf(0.0, 1.0 - absf(x0 + i + 0.5 - x) / 5.0)
			need += (height - sections[i]) * close
			share_ += close
		need *= 5.0 / maxf(share_, 1.5)
		for off: float in [2.5, 5.5, 8.5]:
			var at := Vector2(x, foot + off)
			var cost: float = _ground.volume(at.x, at.y, 2.2).length() * 1.1 - need * 1.6 + off * 0.5
			if site.near_machine(at, 5.0, m):
				cost += 6.0
			for o in site.trucks():
				if o != m and not o._tip.is_empty() and o._tip.at.distance_to(at) < 5.0:
					cost += 8.0
			if cost < least and site.nav.open(at + Vector2(0, 9.0), false):
				least = cost
				best = {"at": at, "yaw": -PI / 2, "line": at + Vector2(0, 11.5)}
		x += 2.0
	return best


func _within(x: float) -> float:
	return clampf(minf(x - x0, x1 - x) + 1.0, 0.0, 1.0)
