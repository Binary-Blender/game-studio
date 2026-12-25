extends RefCounted
## A road to build across soft ground, in a straight line: how much of each metre is up to level
## and topped with gravel, where the next load goes, and the bulldozer's next push. Rubble can go
## underneath; wheels want gravel on top. Has what sim/levee.gd has, for sim/site.gd.
##
## Places on it are Vector2(s, across): metres along from the near end, and to the side.

const Defs := preload("res://sim/defs.gd")
const Ground := preload("res://sim/ground.gd")

const TOPPING := 0.2             # how far below the finished road raw rubble stops
const SLACK := 0.17              # lower than level by this still counts
const RIBBON := 9                # metres one load covers over rubble
const PROUD := 0.14               # wheels flatten anything higher than this over level
const CAP := 0.09                # metres of gravel that make it a road
const ACROSS: Array[float] = [-2.5, -1.25, 0.0, 1.25, 2.5]

var id := "road"
var a := Vector2.ZERO
var way := Vector2.UP
var side := Vector2.RIGHT
var length := 0
var half := 3.3
var height := 0.1
var bed := -0.4                   # what the chart shows as empty
var sections := PackedFloat32Array()     # the lowest point across each metre
var topped := PackedByteArray()          # 1: enough gravel on it
## The truck that has the road to itself: there's no passing on it.
var holder = null
var wait := Vector2.ZERO          # and where the next one stands meanwhile
var spare := Vector2.ZERO         # and where rubble goes once there's enough underneath
var line := Vector2.ZERO          # where trucks turn round to back in

var _ground: Ground


func setup(spec: Dictionary, ground: Ground) -> void:
	_ground = ground
	a = Vector2(spec.from[0], spec.from[1])
	var b := Vector2(spec.to[0], spec.to[1])
	length = int(round(a.distance_to(b)))
	way = (b - a).normalized()
	side = way.orthogonal()
	height = spec.height
	line = Vector2(spec.line[0], spec.line[1])
	wait = Vector2(spec.wait[0], spec.wait[1])
	spare = Vector2(spec.spare[0], spec.spare[1])
	half = float(spec.width) * 0.5
	sections.resize(length)
	topped.resize(length)


func place(s: float, across := 0.0) -> Vector2:
	return a + way * s + side * across


func spot(p: Vector2) -> Vector2:
	return Vector2((p - a).dot(way), (p - a).dot(side))


func near(p: Vector2) -> bool:
	var q := spot(p)
	return q.x > -4.0 and q.x < length + 4.0 and absf(q.y) < half + 2.5


func measure() -> void:
	for i in length:
		var low := 99.0
		var gravel := 0
		for x in ACROSS:
			var p := place(i + 0.5, x)
			low = minf(low, _ground.height(p.x, p.y))
			if _ground.grav[_ground.index(p.x, p.y)] > CAP or _ground.soft[_ground.index(p.x, p.y)] < 0.3:
				gravel += 1
		sections[i] = low
		topped[i] = 1 if gravel >= ACROSS.size() - 1 else 0


func done(i: int) -> bool:
	return sections[i] > height - SLACK and topped[i] == 1


## A set of wheels or tracks goes over, facing `yaw`.
func roll(p: Vector2, yaw: float) -> void:
	if not near(p):
		return
	var across := Defs.forward(yaw).orthogonal()
	for k in 7:
		_press(p + across * (k - 3) * 0.5)


## Tons of truck go over this place: what stands proud of the road is squeezed out.
func _press(p: Vector2) -> void:
	var q := spot(p)
	if q.x < 0.0 or q.x > length or absf(q.y) > half:
		return
	var over := _ground.height(p.x, p.y) - height - PROUD
	if over < 0.02:
		return
	var out: Vector3 = _ground.squash(_ground.index(p.x, p.y), over * 0.14)
	# Into a dip beside it if there is one, or off the edge.
	var to := place(q.x, (half + 0.9) * (1.0 if q.y >= 0.0 else -1.0))
	var low := height - 0.03
	for x in ACROSS:
		var at := place(q.x, x)
		if _ground.height(at.x, at.y) < low:
			low = _ground.height(at.x, at.y)
			to = at
	_ground.add(to.x, to.y, out, 0.6)


## Rubble there already, or better.
func based(i: int) -> bool:
	return sections[i] > height - TOPPING - SLACK


func finished() -> int:
	var n := 0
	for i in length:
		n += 1 if done(i) else 0
	return n


func share() -> float:
	return float(finished()) / length


func shaped() -> bool:
	return finished() == length


## The first metre that still wants this kind of load, or `length`.
func frontier(rubble: bool) -> int:
	for i in length:
		if not (based(i) if rubble else done(i)):
			return i
	return length


static func rough(load_: Vector3) -> bool:
	return load_.y > load_.x + load_.z


## Where a truck tips next: {at, yaw, line, road}. It backs in along the road from its near end.
func tipping(site, truck) -> Dictionary:
	var f := frontier(rough(truck.load_))
	var s := minf(f + 1.0, length - 0.5)
	# Over rubble it can drive on ahead, and lay the gravel in a ribbon on the way back.
	if not rough(truck.load_):
		var n := 0
		while f + n < length and n < RIBBON and based(f + n) and not done(f + n):
			n += 1
		if n > 3:
			return {"at": place(f + n - 0.5), "yaw": Defs.yaw_of(-way), "line": line, "road": true, "s": f + n - 0.5, "spread": float(n)}
	# Not on top of a heap that's still waiting for the blade.
	while s > 2.0:
		var p := place(s)
		if _over(p, false) < 2.5:
			break
		s -= 1.5
	return {"at": place(s), "yaw": Defs.yaw_of(-way), "line": line, "road": true, "s": s}


## Is somebody's machine on the road between these two places along it?
func blocked(site, but, from := -3.0, to := 999.0) -> bool:
	for m in site.machines:
		if m == but:
			continue
		for d: Array in m.discs():
			var q := spot(d[0])
			if q.x > from and q.x < minf(to, length + 6.0) and absf(q.y) < half + 1.4:
				return true
	return false


## Should a machine at p get out of the way of the truck that's backing in?
func make_way(p: Vector2) -> bool:
	return holder != null and not holder.leaving() and spot(holder.pos).x > spot(p).x - 24.0


## Where the bulldozer waits while a truck has the road.
func aside(from: Vector2) -> Vector2:
	var q := spot(from)
	return place(clampf(q.x - 1.0, 2.0, length - 2.0), (half + 4.2) * (1.0 if q.y >= 0.0 else -1.0))


## The line the blade holds: the road's level, or lower for rubble; bare ground anywhere else.
func blade_line(p: Vector2, load_: Vector3) -> float:
	var under: float = _ground.base[_ground.index(p.x, p.y)] + 0.04
	var q := spot(p)
	if absf(q.y) > half + 0.3 or q.x < 0.0 or q.x > length + 0.5:
		return under
	# Rubble stops short of the top, but never at the cost of gravel that's already down.
	var i := _ground.index(p.x, p.y)
	var finished := _ground.grav[i] > CAP and _ground.height(p.x, p.y) > height - TOPPING * 0.5
	return maxf(under, height - (TOPPING if rough(load_) and not finished else 0.0))


## Loose material standing over where it should, within a metre and a half (cubic metres).
func _over(p: Vector2, wide := true) -> float:
	var out := 0.0
	var most := 1.0 if wide else 2.0
	var x := -most
	while x <= most:
		var z := -most
		while z <= most:
			var at := p + Vector2(x, z)
			var q := spot(at)
			var i := _ground.index(at.x, at.y)
			var loose := _ground.dirt[i] + _ground.rub[i] + _ground.grav[i]
			if loose > 0.03:
				if absf(q.y) < half + 0.3 and q.x > 0.0 and q.x < length + 0.5:
					var line := height - (TOPPING if _ground.rub[i] > _ground.grav[i] else 0.0)
					loose = minf(loose, maxf(_ground.base[i] + loose - line, 0.0))
				out += loose
			z += 1.0
		x += 1.0
	return out


## The bulldozer's next push, or [] if there's nothing worth pushing: [from, to, heap, how much].
func next_pass(site, from: Vector2, duds := {}) -> Array:
	var heaps: Array = []
	var s := -3.0
	while s < length + 3.0:
		for x: float in [-4.6, -2.8, -1.4, 0.0, 1.4, 2.8, 4.6]:
			var p := place(s, x)
			var extra := _over(p)
			if extra > maxf(0.9, float(duds.get(Vector2i(p), 0.0)) + 0.5):
				var i := _ground.index(p.x, p.y)
				heaps.append([p, extra, _ground.rub[i] > _ground.grav[i], Vector2(s, x)])
		s += 1.5
	if heaps.is_empty():
		return []
	var best: Array = []
	var most := -1e9
	for i in length:
		if done(i):
			continue
		for x: float in [-1.7, 0.0, 1.7]:
			var low := 99.0
			for dx: float in [-0.9, 0.0, 0.9]:
				var p := place(i + 0.5, x + dx)
				low = minf(low, _ground.height(p.x, p.y))
			for h: Array in heaps:
				var need: float = height - (TOPPING if h[2] else 0.0) - low
				if need < 0.07:
					if h[2] or topped[i] == 1:
						continue
					need = 0.07
				var q: Vector2 = h[3]
				var ahead := i + 0.5 - q.x
				var off := absf(x - q.y)
				if Vector2(ahead, off).length() < 1.2:
					continue
				var score: float = minf(h[1], 6.0) * 0.8 + minf(need, 0.5) * 9.0 - absf(ahead) * 0.45 - off * 0.35 - from.distance_to(h[0]) * 0.04 - float(duds.get(i, 0.0)) * 1.2
				if ahead < 0.0:
					score -= 2.5
				if site.near_machine(h[0], 5.0, site.dozer()):
					score -= 6.0
				if score > most:
					most = score
					best = [h[0], place(i + 1.2, x), h[1]]
	if best.is_empty():
		return []
	var dir: Vector2 = (best[1] - best[0]).normalized()
	var start: Vector2 = best[0]
	for k in 4:
		if _over(start - dir, true) > 0.5:
			start -= dir
	return [start, best[1], Vector2i(best[0]), best[2]]
