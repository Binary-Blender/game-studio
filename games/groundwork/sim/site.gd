extends RefCounted
## One job site: the land, the buildings, the crew, the levee and the river. The player's
## orders come in here (order_*), step() moves everything on by a tick, and the view reads the
## result. No graphics, so tests and the bot run it far faster than real time.

const Building := preload("res://sim/building.gd")
const Defs := preload("res://sim/defs.gd")
const Dozer := preload("res://sim/dozer.gd")
const Excavator := preload("res://sim/excavator.gd")
const Ground := preload("res://sim/ground.gd")
const Levee := preload("res://sim/levee.gd")
const Machine := preload("res://sim/machine.gd")
const Nav := preload("res://sim/nav.gd")
const Truck := preload("res://sim/truck.gd")

const KINDS := {"excavator": Excavator, "truck": Truck, "dozer": Dozer}

var spec := {}
var ground := Ground.new()
var nav := Nav.new()
var levee := Levee.new()
var buildings: Array = []
var machines: Array = []
var time := 0.0
var river := -1.5
## False: the river never rises, and the site takes as long as it takes.
var timed := true
var over := false
var held := false                 # the levee held
var breach := Vector2.INF
var flood := 0.0                  # seconds since it broke
## Things that happened, for the view and the sounds: [what, machine index or -1, Vector3]
var events: Array = []
## The view may let real physics drop the pieces; then it says where each one landed.
var physical := false
var rng := RandomNumberGenerator.new()

var _falling: Array = []          # [building, piece, seconds left]
var _slow := 0.0
var _noise := FastNoiseLite.new()
var _roads: Array = []
var _told := {}


func setup(spec_: Dictionary, timed_ := true, seed_ := 1) -> void:
	spec = spec_
	timed = timed_
	rng.seed = seed_
	levee.setup(spec.levee, ground)
	_noise.seed = 7
	_noise.frequency = 0.03
	for road: Dictionary in spec.roads:
		var pts := PackedVector2Array()
		for q: Array in road.path:
			pts.append(Vector2(q[0], q[1]))
		_roads.append([pts, float(road.width) * 0.5, Defs.SURFACES[road.kind]])
	_shape()
	var motel: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/motel.json"))
	_place("Motel", motel.meshes, motel.pieces, spec.motel)
	_place("Sign", motel.meshes, motel.sign, spec.sign)
	var many := {}
	for c: Dictionary in spec.crew:
		many[c.kind] = int(many.get(c.kind, 0)) + 1
	var seen := {}
	for c: Dictionary in spec.crew:
		var m: Machine = KINDS[c.kind].new()
		seen[c.kind] = int(seen.get(c.kind, 0)) + 1
		var title: String = Defs.MACHINES[c.kind].name
		if many[c.kind] > 1:
			title += " %d" % seen[c.kind]
		m.setup(self, machines.size(), c.kind, title, Vector2(c.at[0], c.at[1]), deg_to_rad(c.yaw))
		machines.append(m)
	river = _river_at(0.0)
	nav.setup(ground)
	nav.water = river
	nav.shore = levee.z
	_walls()
	nav.refresh(Rect2i(0, 0, Ground.NX, Ground.NZ))
	ground.changed.clear()
	ground.route_changed.clear()
	levee.measure()


func _place(name: String, meshes: Array, pieces: Array, s: Dictionary) -> void:
	var b := Building.new()
	b.setup(name, meshes, pieces, Vector2(s.at[0], s.at[1]), deg_to_rad(s.yaw), 0.12 if name == "Motel" else 0.0)
	buildings.append(b)


## The land before anyone touches it.
func _shape() -> void:
	var p: Dictionary = spec.pit
	for iz in Ground.NZ:
		var z := (iz + 0.5) * Ground.CELL
		for ix in Ground.NX:
			var x := (ix + 0.5) * Ground.CELL
			var i := iz * Ground.NX + ix
			var lie_ := lie(x, z)
			var h := lie_.x
			ground.base[i] = h
			ground.kind[i] = int(lie_.y)
			# The dirt bank: a cut into good soil, with a heap already standing on it.
			var wob := _noise.get_noise_2d(x, z)
			var e := Vector2((x - p.at[0]) / (p.size[0] * 0.5), (z - p.at[1]) / (p.size[1] * 0.5)).length() + wob * 0.25
			if e < 1.0:
				var k := 1.0 - smoothstep(0.62, 1.0, e)
				ground.base[i] = h - float(p.depth) * k
				ground.dirt[i] = float(p.depth) * k + float(p.heap) * (1.0 - smoothstep(0.1, 0.85, e)) * (1.0 + wob * 0.8)
				ground.kind[i] = Defs.SOIL
			elif e < 1.35:
				ground.kind[i] = Defs.SOIL


## The lie of the land anywhere, on the site or beyond it: Vector2(height, surface).
func lie(x: float, z: float) -> Vector2:
	var l: Dictionary = spec.levee
	var r: Dictionary = spec.river
	var d: Dictionary = spec.ditch
	var roads := _roads
	var wob := _noise.get_noise_2d(x, z)
	var h := wob * 0.16
	var kind := Defs.GRASS if wob > -0.3 or z < 26.0 else Defs.SOIL
	if x > 60.0 and x < 97.0 and z > 34.0 and z < 62.0 + wob * 12.0:
		kind = Defs.SOIL
	var paved := 0.0
	for road: Array in roads:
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
	h *= 1.0 - paved
	# The river, its bank, and the old levee with the hole in it.
	var bank := float(r.bank) + wob * 3.0
	if z < bank + 3.0:
		h = lerpf(float(r.bed), h, smoothstep(bank - 11.0, bank + 3.0, z))
		if z < bank + 1.0:
			kind = Defs.SOIL
	var up := levee.profile(Vector2(x, z + wob * 0.6))
	var out := maxf(float(l.gap[0]) - x, x - float(l.gap[1]))
	up *= smoothstep(-0.6, 2.4, out + wob * 1.2)
	if up > 0.02 and up > h:
		h = up + wob * 0.05
		kind = Defs.GRASS if out > 3.0 else Defs.SOIL
	# A drainage ditch, too steep for wheels.
	var across := absf(x - float(d.x) - wob * 1.0)
	if z > float(d.from) - 3.0 and z < float(d.to) + 3.0:
		var ends := smoothstep(float(d.from) - 3.0, float(d.from), z) * (1.0 - smoothstep(float(d.to), float(d.to) + 3.0, z))
		var cut := (1.0 - smoothstep(float(d.width) * 0.18, float(d.width) * 0.5, across)) * float(d.depth) * ends
		h -= cut
		if cut > 0.3:
			kind = Defs.SOIL
	return Vector2(h, kind)


## Lets go of everyone: the site and its machines know each other, so neither would ever be
## freed otherwise. Call when done with it.
func close() -> void:
	for m: Machine in machines:
		m.order({})
		m.site = null
	machines.clear()


# --- who's who ----------------------------------------------------------------------------------------

func digger() -> Excavator:
	for m: Machine in machines:
		if m is Excavator:
			return m
	return null


func dozer() -> Dozer:
	for m: Machine in machines:
		if m is Dozer:
			return m
	return null


func trucks() -> Array:
	return machines.filter(func(m: Machine) -> bool: return m is Truck)


func tell(what: String, m = null, at := Vector3.ZERO) -> void:
	events.append([what, m.index if m != null else -1, at])


# --- the player's orders ----------------------------------------------------------------------------------

func order_dig(at: Vector2) -> void:
	digger().order({"do": "dig", "at": at, "r": 9.0})


func order_wreck(building: int, from: Vector2) -> void:
	digger().order({"do": "wreck", "building": building, "from": from})


func order_haul(m: Truck, to) -> void:
	m._tip = {}
	m.order({"do": "haul", "to": to})


func order_levee() -> void:
	dozer().order({"do": "levee"})


func order_push(from: Vector2, to: Vector2) -> void:
	if from.distance_to(to) > 3.0:
		dozer().order({"do": "push", "from": from, "to": to})


func order_move(m: Machine, at: Vector2) -> void:
	m.order({"do": "move", "at": at})


func order_stop(m: Machine) -> void:
	m.order({})


# --- what the machines ask --------------------------------------------------------------------------------

## How fast the ground lets a machine go, 0..1 (a road is a little better than 1).
func going(p: Vector2, on_tracks: bool) -> float:
	var r := nav.rough(p)
	return clampf(1.05 - r * (0.1 if on_tracks else 0.3), 0.35, 1.05)


## How fast it may go without running into anyone: `way` 1 forwards, -1 back.
func room_ahead(m: Machine, way: float) -> float:
	var f := m.forward() * way
	var most := 99.0
	for o: Machine in machines:
		if o == m:
			continue
		var d := o.pos - m.pos
		if o is Truck:
			d = o.pos - o.forward() * 2.5 - m.pos
		var near: float = (float(m.spec.radius) + float(o.spec.radius))
		var along := d.dot(f)
		var side := absf(d.dot(f.orthogonal()))
		if along <= 0.0 or along > near + 9.0 or side > near * 0.62:
			continue
		most = minf(most, maxf(along - near - 0.5, 0.0) * 1.4)
	return most


## The machines that aren't going anywhere, for someone finding a way round: [place, radius].
func standing_about(but: Machine) -> Array:
	var out: Array = []
	for m: Machine in machines:
		if m != but and absf(m.speed) < 0.3:
			out.append([m.pos, float(m.spec.radius) + 0.6])
			if m is Truck:
				out.append([m.bed(), 3.0])
	return out


func near_machine(p: Vector2, r: float, but) -> bool:
	for m: Machine in machines:
		if m != but and (m.pos.distance_to(p) < r or (m is Truck and m.bed().distance_to(p) < r)):
			return true
	return false


## The nearest loose heap to dig inside a job's circle.
func nearest_heap(at: Vector2, r: float, from: Vector2, but: Machine = null) -> Vector2:
	var best := Vector2.INF
	var least := 1e9
	for dx in range(-int(r), int(r) + 1):
		for dz in range(-int(r), int(r) + 1):
			var p := at + Vector2(dx, dz)
			if p.distance_to(at) > r or not Ground.inside(p.x, p.y, 2.0):
				continue
			var deep := ground.loose(p.x, p.y)
			if deep > 0.3 and not near_machine(p, 3.4, but):
				var cost: float = p.distance_to(from) - minf(deep, 1.5) * 4.0
				if cost < least:
					least = cost
					best = p
	return best


## Somewhere for an empty truck to wait its turn.
func waiting_place(m: Truck, d: Excavator) -> Vector2:
	var work: Vector2 = d.job.get("at", d.pos) if d.job.get("do", "") == "dig" else d.pos
	var best := Vector2.INF
	var least := 1e9
	for k in 16:
		var p: Vector2 = work + Vector2.RIGHT.rotated(k * TAU / 16.0) * 18.0
		if not nav.open(p, false) or near_machine(p, 8.0, m):
			continue
		var parked: Array = spec.get("fixed", [])
		if parked.any(func(f: Dictionary) -> bool: return p.distance_to(Vector2(f.at[0], f.at[1])) < 9.0):
			continue
		var cost: float = p.distance_to(m.pos) + absf(p.y - 88.0) * 0.1
		if cost < least:
			least = cost
			best = p
	return best


## Where a truck should tip: {at: the heap, yaw: facing away from it, line: where to start
## backing from}.
func tipping_place(m: Truck, to) -> Dictionary:
	var best := {}
	var least := 1e9
	if to is String:                     # behind the levee, by the lowest part of it
		var foot := levee.toe()
		var x := levee.x0 - 3.0
		while x <= levee.x1 + 3.0:
			var need := 0.0
			var share := 0.0                      # so the ends of the gap count like the middle
			for i in levee.sections.size():
				var near := maxf(0.0, 1.0 - absf(levee.x0 + i + 0.5 - x) / 5.0)
				need += (levee.height - levee.sections[i]) * near
				share += near
			need *= 5.0 / maxf(share, 1.5)
			for off: float in [2.5, 5.5, 8.5]:
				var at := Vector2(x, foot + off)
				var cost: float = ground.volume(at.x, at.y, 2.2).length() * 1.1 - need * 1.6 + off * 0.5
				if near_machine(at, 5.0, m):
					cost += 6.0
				for o: Truck in trucks():
					if o != m and not o._tip.is_empty() and o._tip.at.distance_to(at) < 5.0:
						cost += 8.0
				if cost < least and nav.open(at + Vector2(0, 9.0), false):
					least = cost
					best = {"at": at, "yaw": -PI / 2, "line": at + Vector2(0, 11.5)}
			x += 2.0
		return best
	var p: Vector2 = to
	for ring in 4:
		for k in (1 if ring == 0 else 10):
			var at := p + Vector2.RIGHT.rotated(k * TAU / 10.0) * ring * 2.2
			for a in 8:
				var out := Vector2.RIGHT.rotated(a * TAU / 8.0)
				if not nav.open(at + out * 6.5, false) or not nav.open(at + out * 9.0, false) or not nav.open(at + out * 12.0, false):
					continue
				var cost: float = ring * 2.0 + ground.loose(at.x, at.y) * 4.0 + (at + out * 11.0).distance_to(m.pos) * 0.12
				if cost < least:
					least = cost
					best = {"at": at, "yaw": Defs.yaw_of(out), "line": at + out * 11.5}
	return best


## The line the blade holds at a point: the lie of the land, or the levee's own shape.
func blade_line(p: Vector2, job: Dictionary, a: Vector2, b: Vector2) -> float:
	if job.do == "levee":
		return maxf(ground.base[ground.index(p.x, p.y)] + 0.04, levee.profile(p) if p.x > levee.x0 - 3.0 and p.x < levee.x1 + 3.0 else 0.0)
	var t := clampf((p - a).dot(b - a) / a.distance_squared_to(b), 0.0, 1.0)
	return lerpf(_flat(a), _flat(b), t) + 0.05


## The lie of the land round a point, taking no notice of a ditch.
func _flat(p: Vector2) -> float:
	return maxf(ground.base[ground.index(p.x, p.y)], -0.15)


# --- the clock -------------------------------------------------------------------------------------------------

func _river_at(t: float) -> float:
	var c: Dictionary = spec.clock
	if not timed:
		return c.low
	if t < float(c.reaches):
		return lerpf(c.low, 0.0, t / float(c.reaches))
	return lerpf(0.0, c.peak, smoothstep(float(c.reaches), float(c.peaks), t))


func left() -> float:
	return maxf(float(spec.clock.reaches) - time, 0.0)


## The player says it's ready (or there's no clock): the river comes up now.
func bring_the_river() -> void:
	timed = true
	time = maxf(time, float(spec.clock.reaches) - 1.0)


func step() -> void:
	var dt := Defs.TICK
	if over:
		return
	time += dt
	river = _river_at(time)
	for m: Machine in machines:
		m.step(dt)
	for bi in buildings.size():
		var b: Building = buildings[bi]
		b.settle()
		for r: Array in b.released:
			_falling.append([bi, r[0], r[1]])
		b.released.clear()
	_fall(dt)
	ground.settle()
	# The paths catch up with the ground a few tiles at a time.
	var n := 0
	for tile: int in ground.route_changed.keys():
		n += 1
		if n > 2:
			break
		ground.route_changed.erase(tile)
		nav.refresh(Rect2i(tile % Ground.TX * Ground.TILE, tile / Ground.TX * Ground.TILE, Ground.TILE, Ground.TILE))
	_slow += dt
	if _slow > 0.5:
		_slow = 0.0
		_slowly()
	if breach != Vector2.INF:
		flood += dt
		if flood > 9.0:
			over = true
			tell("lost")


func _slowly() -> void:
	levee.measure()
	var walls_changed := false
	for b: Building in buildings:
		walls_changed = walls_changed or b.changed
		b.changed = false
	if walls_changed:
		_walls()
		for b: Building in buildings:
			ground.mark_tiles(b.at.x - 12, b.at.y - 8, b.at.x + 12, b.at.y + 8, false)
	if absf(nav.water - river) > 0.12:
		nav.water = river
		ground.mark_tiles(levee.x0 - 8, 14, levee.x1 + 8, 34, false)
	for m: Machine in machines:
		m.recheck()
	if river > 0.0 and breach == Vector2.INF:
		if not levee.holds(river):
			var at := 0
			for i in levee.sections.size():
				if levee.sections[i] < levee.sections[at]:
					at = i
			breach = Vector2(levee.x0 + at + 0.5, levee.z)
			tell("breach", null, Vector3(breach.x, river, breach.y))
		elif time > float(spec.clock.ends):
			over = true
			held = true
			tell("held")


func _walls() -> void:
	var all: Array = []
	for b: Building in buildings:
		all.append_array(b.footprint())
	for f: Dictionary in spec.get("fixed", []):
		all.append([Vector2(f.at[0], f.at[1]), Vector2(f.size[0], f.size[1]) * 0.5])
	nav.walls(all)


# --- falling ----------------------------------------------------------------------------------------------------

func _fall(dt: float) -> void:
	var still: Array = []
	for f: Array in _falling:
		f[2] -= dt
		if f[2] > 0.0:
			still.append(f)
			continue
		var b: Building = buildings[f[0]]
		if f.size() == 3:                   # lets go now; lands a moment later
			f.append(true)
			var p := b.where[f[1]]
			var drop := maxf(p.y - b.reach[f[1]].y - ground.height(p.x, p.z), 0.05)
			f[2] = sqrt(2.0 * drop / Defs.GRAVITY)
			tell("falls", null, Vector3(f[0], f[1], 0))
			b.land_on(f[1])
			still.append(f)
		elif not physical:
			var p := b.where[f[1]]
			var off := Vector2(rng.randfn(), rng.randfn()) * (0.35 + p.y * 0.14)
			landed(f[0], f[1], Vector2(p.x, p.z) + off)
	_falling = still


## A piece has come to rest: it's rubble now.
func landed(building: int, piece: int, at: Vector2) -> void:
	var b: Building = buildings[building]
	if b.state[piece] == Building.DOWN:
		return
	b.state[piece] = Building.DOWN
	var v: float = b.pieces[piece].v * Defs.BULK
	ground.add(at.x, at.y, Vector2(0, v), 0.8)
	tell("lands", null, Vector3(building, piece, 0))
