extends RefCounted
## Ways across the site, on a grid of one-metre cells: one map for wheels and one for tracks.
## Tracks climb rubble and banks that wheels can't; nobody drives through a standing wall or
## deep water. Only the part that changed is worked out again.

const Defs := preload("res://sim/defs.gd")
const Ground := preload("res://sim/ground.gd")

const W := 160
const H := 112
const CLEAR := 2                 # cells a machine keeps from anything solid

var wheels := AStarGrid2D.new()
var tracks := AStarGrid2D.new()
var water := -99.0
var shore := 0.0                 # land south of this is dry however high the river stands: the levee

var _ground: Ground
var _solid: Array = [PackedByteArray(), PackedByteArray()]
var _rough := PackedFloat32Array()
var _walls := PackedByteArray()


func setup(ground: Ground) -> void:
	_ground = ground
	for g: AStarGrid2D in [wheels, tracks]:
		g.region = Rect2i(0, 0, W, H)
		g.cell_size = Vector2.ONE
		g.offset = Vector2(0.5, 0.5)
		g.diagonal_mode = AStarGrid2D.DIAGONAL_MODE_ONLY_IF_NO_OBSTACLES
		g.default_compute_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.default_estimate_heuristic = AStarGrid2D.HEURISTIC_OCTILE
		g.update()
	for k in 2:
		_solid[k].resize(W * H)
	_rough.resize(W * H)
	_walls.resize(W * H)


func walls(footprints: Array) -> void:
	_walls.fill(0)
	for f: Array in footprints:
		var c: Vector2 = f[0]
		var r: Vector2 = f[1]
		for z in range(maxi(int(c.y - r.y), 0), mini(int(c.y + r.y), H - 1) + 1):
			for x in range(maxi(int(c.x - r.x), 0), mini(int(c.x + r.x), W - 1) + 1):
				_walls[z * W + x] = 1


## Works out again the part of the map under these ground cells.
func refresh(cells: Rect2i) -> void:
	var x0 := maxi(cells.position.x / 2 - 1, 0)
	var z0 := maxi(cells.position.y / 2 - 1, 0)
	var x1 := mini(cells.end.x / 2 + 1, W - 1)
	var z1 := mini(cells.end.y / 2 + 1, H - 1)
	for z in range(z0, z1 + 1):
		for x in range(x0, x1 + 1):
			var here := _ground.height(x + 0.5, z + 0.5)
			var dx := absf(_ground.height(x + 1.4, z + 0.5) - _ground.height(x - 0.4, z + 0.5))
			var dz := absf(_ground.height(x + 0.5, z + 1.4) - _ground.height(x + 0.5, z - 0.4))
			var step := maxf(dx, dz)
			var i := z * W + x
			var stop := _walls[i] == 1 or _wet(z + 0.5, here) or x < 1 or z < 1 or x > W - 2 or z > H - 2
			var g := _ground.index(x + 0.5, z + 0.5)
			var loose := _ground.rub[g] * 2.0 + _ground.dirt[g]
			var sink := _ground.sinks(g)
			_solid[0][i] = 1 if stop or step > 0.62 or sink > 0.75 else 0
			_solid[1][i] = 1 if stop or step > 1.55 else 0
			var road: int = _ground.kind[g]
			_rough[i] = (0.0 if road == Defs.ASPHALT else (0.15 if road == Defs.GRAVEL or road == Defs.CONCRETE else 0.45)) + step * 2.0 + minf(loose, 1.5) + sink * 3.0
			if _ground.grav[g] > 0.08 and _ground.grav[g] > _ground.rub[g]:
				_rough[i] = 0.05 + step * 2.0
	for z in range(maxi(z0 - CLEAR, 0), mini(z1 + CLEAR, H - 1) + 1):
		for x in range(maxi(x0 - CLEAR, 0), mini(x1 + CLEAR, W - 1) + 1):
			var near := [0.0, 0.0]
			for dz in range(-CLEAR, CLEAR + 1):
				for dx in range(-CLEAR, CLEAR + 1):
					var x2 := x + dx
					var z2 := z + dz
					if x2 < 0 or z2 < 0 or x2 >= W or z2 >= H:
						continue
					var far := dx * dx + dz * dz
					for k in 2:
						if _solid[k][z2 * W + x2]:
							near[k] = maxf(near[k], 3.0 if far <= 2 else 1.0)
			var id := Vector2i(x, z)
			var r := _rough[z * W + x]
			wheels.set_point_solid(id, near[0] > 2.0)
			wheels.set_point_weight_scale(id, 1.0 + r * 1.4 + near[0] * 1.5)
			tracks.set_point_solid(id, near[1] > 2.0)
			tracks.set_point_weight_scale(id, 1.0 + r * 0.35 + near[1])


func open(p: Vector2, on_tracks: bool) -> bool:
	var g := tracks if on_tracks else wheels
	var id := Vector2i(int(p.x), int(p.y))
	return g.is_in_boundsv(id) and not g.is_point_solid(id)


## Could tracks force their way over this, however steep? Not through a wall or deep water.
func passable(p: Vector2) -> bool:
	if p.x < 3.0 or p.y < 3.0 or p.x > W - 3.0 or p.y > H - 3.0:
		return false
	return _walls[int(p.y) * W + int(p.x)] == 0 and not _wet(p.y, _ground.height(p.x, p.y))


func _wet(z: float, height: float) -> bool:
	return z < shore and height < water - 0.25


func rough(p: Vector2) -> float:
	return _rough[clampi(int(p.y), 0, H - 1) * W + clampi(int(p.x), 0, W - 1)]


## The nearest place a machine could stand, or INF if there's none within r.
func nearest(p: Vector2, on_tracks: bool, r := 14) -> Vector2:
	if open(p, on_tracks):
		return p
	var best := Vector2.INF
	var least := 1e9
	var c := Vector2i(int(p.x), int(p.y))
	for ring in range(1, r + 1):
		for dz in range(-ring, ring + 1):
			for dx in range(-ring, ring + 1):
				if maxi(absi(dx), absi(dz)) != ring:
					continue
				var q := Vector2(c.x + dx + 0.5, c.y + dz + 0.5)
				if open(q, on_tracks) and q.distance_to(p) < least:
					least = q.distance_to(p)
					best = q
		if best != Vector2.INF:
			return best
	return best


## A drivable line from a to b (both moved to open ground if need be), or empty. `round`: the
## machines standing in the way, as [place, radius]; they're only there for this one search.
func way(a: Vector2, b: Vector2, on_tracks: bool, round: Array = []) -> PackedVector2Array:
	var g := tracks if on_tracks else wheels
	var shut: Array[Vector2i] = []
	for o: Array in round:
		var c: Vector2 = o[0]
		var r: float = o[1]
		for z in range(int(c.y - r), int(c.y + r) + 1):
			for x in range(int(c.x - r), int(c.x + r) + 1):
				var q := Vector2(x + 0.5, z + 0.5)
				var id := Vector2i(x, z)
				if q.distance_to(c) < r and q.distance_to(a) > 2.0 and q.distance_to(b) > 1.5 and g.is_in_boundsv(id) and not g.is_point_solid(id):
					g.set_point_solid(id, true)
					shut.append(id)
	var out := _way(a, b, g, on_tracks)
	for id: Vector2i in shut:
		g.set_point_solid(id, false)
	return out


func _way(a: Vector2, b: Vector2, g: AStarGrid2D, on_tracks: bool) -> PackedVector2Array:
	var from := nearest(a, on_tracks)
	var to := nearest(b, on_tracks)
	if from == Vector2.INF or to == Vector2.INF:
		return PackedVector2Array()
	var raw := g.get_point_path(Vector2i(int(from.x), int(from.y)), Vector2i(int(to.x), int(to.y)))
	if raw.is_empty():
		return raw
	# Cut the corners the grid put in, where the straight line is as good.
	var out := PackedVector2Array([raw[0]])
	var i := 0
	while i < raw.size() - 1:
		var j := mini(i + 14, raw.size() - 1)
		while j > i + 1 and not _clear(raw[i], raw[j], g):
			j -= 1
		out.append(raw[j])
		i = j
	out[-1] = to
	return out


func _clear(a: Vector2, b: Vector2, g: AStarGrid2D) -> bool:
	var n := int(a.distance_to(b) * 1.5) + 1
	var most := maxf(g.get_point_weight_scale(Vector2i(int(a.x), int(a.y))), g.get_point_weight_scale(Vector2i(int(b.x), int(b.y)))) + 0.25
	for k in range(1, n):
		var p := a.lerp(b, float(k) / n)
		var id := Vector2i(int(p.x), int(p.y))
		if g.is_point_solid(id) or g.get_point_weight_scale(id) > most:
			return false
	return true


func length(path: PackedVector2Array) -> float:
	var d := 0.0
	for i in range(1, path.size()):
		d += path[i].distance_to(path[i - 1])
	return d
