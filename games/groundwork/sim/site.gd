extends RefCounted
## One job site: the land, the buildings, the crew, what they're there to build (the goal: a
## levee before the river, or a road before the convoy), and the clock. The player's orders come in here (order_*), step() moves everything on by a tick, and the view reads the
## result. No graphics, so tests and the bot run it far faster than real time.

const Building := preload("res://sim/building.gd")
const Convoy := preload("res://sim/convoy.gd")
const Crusher := preload("res://sim/crusher.gd")
const Defs := preload("res://sim/defs.gd")
const Dozer := preload("res://sim/dozer.gd")
const Excavator := preload("res://sim/excavator.gd")
const Ground := preload("res://sim/ground.gd")
const Lay := preload("res://sim/lay.gd")
const LayBog := preload("res://sim/lay_bog.gd")
const LayRiver := preload("res://sim/lay_river.gd")
const Levee := preload("res://sim/levee.gd")
const Machine := preload("res://sim/machine.gd")
const Nav := preload("res://sim/nav.gd")
const Roadway := preload("res://sim/roadway.gd")
const Truck := preload("res://sim/truck.gd")

const KINDS := {"excavator": Excavator, "truck": Truck, "dozer": Dozer, "crusher": Crusher}

var spec := {}
var ground := Ground.new()
var nav := Nav.new()
var lay: Lay
var goal                          # what the crew is here to build: a Levee or a Roadway
var levee: Levee                  # the goal, if it's a levee
var convoy: Convoy                # once it's on its way
var buildings: Array = []
var machines: Array = []
var time := 0.0
var river := -1.5
## False: no clock. The river, or the convoy, waits until it's called.
var timed := true
var over := false
var held := false                 # it was done in time: the levee held, the convoy got through
var breach := Vector2.INF
var scraps: Array = []            # steel the magnet has pulled out: [place, tonnes]
var flood := 0.0                  # seconds since it broke
## Things that happened, for the view and the sounds: [what, machine index or -1, Vector3]
var events: Array = []
## The view may let real physics drop the pieces; then it says where each one landed.
var physical := false
var rng := RandomNumberGenerator.new()

var _falling: Array = []          # [building, piece, seconds left]
var _slow := 0.0


func setup(spec_: Dictionary, timed_ := true, seed_ := 1) -> void:
	spec = spec_
	timed = timed_
	rng.seed = seed_
	if spec.has("levee"):
		levee = Levee.new()
		levee.setup(spec.levee, ground)
		goal = levee
		lay = LayRiver.new()
		lay.levee = levee
	else:
		goal = Roadway.new()
		goal.setup(spec.road, ground)
		lay = LayBog.new()
	lay.setup(spec)
	_shape()
	for b: Dictionary in spec.buildings:
		var file: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/%s.json" % b.model))
		_place(b.name, file.meshes, file[b.get("part", "pieces")], b)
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
	nav.shore = levee.z if levee != null else -99.0
	_walls()
	nav.refresh(Rect2i(0, 0, Ground.NX, Ground.NZ))
	ground.changed.clear()
	ground.route_changed.clear()
	goal.measure()


func _place(name: String, meshes: Array, pieces: Array, s: Dictionary) -> void:
	var b := Building.new()
	b.tough = s.get("tough", 1.0)
	b.setup(name, meshes, pieces, Vector2(s.at[0], s.at[1]), deg_to_rad(s.yaw), float(s.get("floor", 0.0)))
	b.model = s.model
	if s.has("clear"):
		b.wide = Vector2(s.clear[0], s.clear[1])
	buildings.append(b)


## The land before anyone touches it.
func _shape() -> void:
	for iz in Ground.NZ:
		var z := (iz + 0.5) * Ground.CELL
		for ix in Ground.NX:
			var x := (ix + 0.5) * Ground.CELL
			var i := iz * Ground.NX + ix
			var here := lay.lie(x, z)
			ground.base[i] = here.x
			ground.kind[i] = int(here.y)
			ground.soft[i] = lay.soft(x, z)
	if spec.has("pit"):
		_pit(spec.pit)
	for heap: Dictionary in spec.get("heaps", []):
		ground.add(heap.at[0], heap.at[1], Vector3(heap.stuff[0], heap.stuff[1], heap.stuff[2]), heap.r)
	while not ground.resting():
		ground.settle(100000)


## The dirt bank: a cut into good soil, with a heap already standing on it.
func _pit(p: Dictionary) -> void:
	for iz in Ground.NZ:
		var z := (iz + 0.5) * Ground.CELL
		for ix in Ground.NX:
			var x := (ix + 0.5) * Ground.CELL
			var i := iz * Ground.NX + ix
			var wob := lay.wobble(x, z)
			var e := Vector2((x - p.at[0]) / (p.size[0] * 0.5), (z - p.at[1]) / (p.size[1] * 0.5)).length() + wob * 0.25
			if e < 1.0:
				var k := 1.0 - smoothstep(0.62, 1.0, e)
				ground.base[i] = ground.base[i] - float(p.depth) * k
				ground.dirt[i] = float(p.depth) * k + float(p.heap) * (1.0 - smoothstep(0.1, 0.85, e)) * (1.0 + wob * 0.8)
				ground.kind[i] = Defs.SOIL
			elif e < 1.35:
				ground.kind[i] = Defs.SOIL


## Lets go of everyone: the site and its machines know each other, so neither would ever be
## freed otherwise. Call when done with it.
func close() -> void:
	convoy = null
	if goal != null and levee == null:
		goal.holder = null
	if crusher() != null:
		crusher().slot = {}
	for m: Machine in machines:
		m.order({})
		m.site = null
	machines.clear()


# --- who's who ----------------------------------------------------------------------------------------

func crusher() -> Crusher:
	for m: Machine in machines:
		if m is Crusher:
			return m
	return null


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

## Digs what's loose there and loads whoever is waiting. On a heap of gravel it digs only that,
## and anywhere else leaves gravel alone.
func order_dig(at: Vector2, r := 9.0) -> void:
	var lies := ground.volume(at.x, at.y, 2.5)
	digger().order({"do": "dig", "at": at, "r": r, "gravel": lies.z > (lies.x + lies.y) * 1.5})


## The excavator's job unless it's given to the bulldozer.
func order_wreck(building: int, from: Vector2, who: Machine = null) -> void:
	(who if who != null else digger()).order({"do": "wreck", "building": building, "from": from})


func order_haul(m: Truck, to) -> void:
	m._tip = {}
	m.order({"do": "haul", "to": to})


func order_levee() -> void:
	order_build()


## The bulldozer shapes the levee, or the road.
func order_build() -> void:
	dozer().order({"do": goal.id})


## Where a truck goes for its loads: "digger" or "crusher".
func order_source(m: Truck, from: String) -> void:
	m.load_at(from)


func order_crush() -> void:
	crusher().order({"do": "crush"})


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
		var near: float = (float(m.spec.radius) + float(o.spec.radius))
		for mid: Vector2 in o.bulk():
			var d := mid - m.pos
			var along := d.dot(f)
			var side := absf(d.dot(f.orthogonal()))
			if along <= 0.0 or along > near + 9.0 or side > near * 0.62:
				continue
			most = minf(most, maxf(along - near - 0.5, 0.0) * 1.4)
	return most


## Steel off the crusher's magnet lands beside it.
func scrap_at(p: Vector2, tonnes: float) -> void:
	for s: Array in scraps:
		if (s[0] as Vector2).distance_to(p) < 2.0:
			s[1] += tonnes
			return
	scraps.append([p, tonnes])


## The convoy is on its way: everyone off the road, and nobody back on it.
func clear_the_road() -> void:
	var n := 0
	for m: Machine in machines:
		var q: Vector2 = goal.spot(m.pos)
		var on := q.x > -14.0 and absf(q.y) < 9.0
		if on or m.job.get("do", "") == goal.id or str(m.job.get("to", "")) == goal.id:
			var at: Array = spec.convoy.aside[n % spec.convoy.aside.size()]
			n += 1
			order_move(m, Vector2(at[0], at[1]))


## The machines that aren't going anywhere, for someone finding a way round: [place, radius].
func standing_about(but: Machine) -> Array:
	var out: Array = []
	for m: Machine in machines:
		if m != but and absf(m.speed) < 0.3:
			out.append_array(m.discs())
	return out


func near_machine(p: Vector2, r: float, but) -> bool:
	for m: Machine in machines:
		if m != but:
			for d: Array in m.discs():
				if (d[0] as Vector2).distance_to(p) < r:
					return true
	return false


## The nearest loose heap to dig inside a job's circle.
func nearest_heap(at: Vector2, r: float, from: Vector2, but: Machine = null, gravel := false) -> Vector2:
	var best := Vector2.INF
	var least := 1e9
	for dx in range(-int(r), int(r) + 1):
		for dz in range(-int(r), int(r) + 1):
			var p := at + Vector2(dx, dz)
			if p.distance_to(at) > r or not Ground.inside(p.x, p.y, 2.0):
				continue
			var deep := ground.loose(p.x, p.y)
			if deep > 0.3 and ground.mostly_gravel(p.x, p.y) == gravel and not near_machine(p, 3.4, but):
				var cost: float = p.distance_to(from) - minf(deep, 1.5) * 4.0
				if cost < least:
					least = cost
					best = p
	return best


## Somewhere for an empty truck to wait its turn.
func waiting_place(m: Truck, d: Machine) -> Vector2:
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
	if to is String:
		return goal.tipping(self, m)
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


## The line the blade holds at a point: the lie of the land, or the shape of what's being built.
func blade_line(p: Vector2, job: Dictionary, a: Vector2, b: Vector2, load_: Vector3) -> float:
	if job.do == goal.id:
		return goal.blade_line(p, load_)
	var t := clampf((p - a).dot(b - a) / a.distance_squared_to(b), 0.0, 1.0)
	return lerpf(_flat(a), _flat(b), t) + 0.05


## The lie of the land round a point, taking no notice of a ditch.
func _flat(p: Vector2) -> float:
	return maxf(ground.base[ground.index(p.x, p.y)], -0.15)


# --- the clock -------------------------------------------------------------------------------------------------

func _river_at(t: float) -> float:
	var c: Dictionary = spec.clock
	if levee == null or not timed:
		return c.low
	if t < float(c.reaches):
		return lerpf(c.low, 0.0, t / float(c.reaches))
	return lerpf(0.0, c.peak, smoothstep(float(c.reaches), float(c.peaks), t))


## Seconds until the river reaches the levee, or until the convoy can't wait any longer.
func left() -> float:
	return maxf(float(spec.clock.reaches if levee != null else spec.clock.ends) - time, 0.0)


## The player says it's ready (or there's no clock): here comes the river, or the convoy.
func call_it() -> void:
	if levee == null:
		if convoy == null and goal.shaped():
			convoy = Convoy.new()
			convoy.setup(self)
			tell("convoy")
		return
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
	if convoy != null:
		convoy.step(dt)
		if convoy.across():
			over = true
			held = true
			tell("held")
	elif breach != Vector2.INF:
		flood += dt
		if flood > 9.0:
			over = true
			tell("lost")


func _slowly() -> void:
	goal.measure()
	var walls_changed := false
	for b: Building in buildings:
		walls_changed = walls_changed or b.changed
		b.changed = false
	if walls_changed:
		_walls()
		for b: Building in buildings:
			ground.mark_tiles(b.at.x - b.wide.x, b.at.y - b.wide.y, b.at.x + b.wide.x, b.at.y + b.wide.y, false)
	if levee != null and absf(nav.water - river) > 0.12:
		nav.water = river
		ground.mark_tiles(levee.x0 - 8, 14, levee.x1 + 8, 34, false)
	for m: Machine in machines:
		m.recheck()
	if levee == null:
		if timed and convoy == null and left() <= 0.0:
			if goal.shaped():
				call_it()
			else:
				over = true
				tell("lost")
	elif river > 0.0 and breach == Vector2.INF:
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
			if b.pieces[f[1]].k == "stack":
				f[2] = 1.5 + 0.06 * p.y
				tell("falls", null, Vector3(f[0], f[1], 0))
				still.append(f)
				continue
			var drop := maxf(p.y - b.reach[f[1]].y - ground.height(p.x, p.z), 0.05)
			f[2] = sqrt(2.0 * drop / Defs.GRAVITY)
			tell("falls", null, Vector3(f[0], f[1], 0))
			b.land_on(f[1])
			still.append(f)
			continue
		if b.pieces[f[1]].k == "stack":
			_struck(b.thrown(f[1]), b.pieces[f[1]].v)
			if not physical:
				landed(f[0], f[1], b.thrown(f[1]) + Vector2(rng.randfn(), rng.randfn()) * 0.5)
		elif not physical:
			var p := b.where[f[1]]
			var off := Vector2(rng.randfn(), rng.randfn()) * (0.35 + p.y * 0.14)
			landed(f[0], f[1], Vector2(p.x, p.z) + off)
	_falling = still


## Part of a chimney comes down on whatever stands there.
func _struck(at: Vector2, v: float) -> void:
	for b: Building in buildings:
		for y: float in [1.6, 3.2, 4.8, 6.6]:
			b.hit(Vector3(at.x, y, at.y), 1.1, v * 2.6)


## A piece has come to rest: it's rubble now.
func landed(building: int, piece: int, at: Vector2) -> void:
	var b: Building = buildings[building]
	if b.state[piece] == Building.DOWN:
		return
	b.state[piece] = Building.DOWN
	var v: float = b.pieces[piece].v * Defs.BULK
	ground.add(at.x, at.y, Vector3(0, v, 0), 0.8)
	tell("lands", null, Vector3(building, piece, 0))
