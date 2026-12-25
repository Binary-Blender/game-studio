extends "res://sim/machine.gd"
## Pushes. The blade shaves whatever stands above its line and fills whatever lies below it, so
## one rule spreads heaps, fills a ditch and shapes the levee.
##
## Jobs: {"do": "levee"} or {"do": "road"} (the site's goal), {"do": "push", "from": Vector2, "to": Vector2},
## {"do": "wreck", "building": index, "from": Vector2}: it can't reach up, so it shoves the ground
## floor out and lets what's above come down behind it.

const RUN_UP := 6.5              # from the wall to where it starts from
const THROUGH := 4.0             # how far past the wall it shoves
const MIGHT := 1.6               # the first blow, with the run-up behind it
const SHOVE := 0.35              # seconds between one heave and the next

var blade := 0.0                 # 0 on the ground .. 1 carried high
var load_ := Vector3.ZERO        # riding in front of the blade
var pushed := 0.0

var _phase := ""
var _a := Vector2.INF
var _b := Vector2.INF
var _lane := 0
var _empty := 0
var _look := 0.0
var _t := 0.0
var _duds := {}                  # heaps that turned out to have nothing to push
var _bare := {}                  # strips of a push that came up empty: what was lying there
var _strip := 0
var _there := 0.0
var _heap: Array = []            # the one it's on: [cell, how much seemed to be there]
var _goal_aside := Vector2.INF
var _got := 0.0                  # picked up on this pass
var _hit := false                # the blade is against something
var _heave := 0.0
var _missed := {}                # pieces it couldn't get at, and how often it tried
var rams := 0


func order(job_: Dictionary) -> void:
	super(job_)
	_drop()
	_phase = ""
	_lane = 0
	_empty = 0
	_look = 0.0
	_missed = {}
	_bare = {}


func held_load() -> float:
	return load_.x + load_.y + load_.z


func edge() -> Vector2:
	return pos + forward() * 2.75


func step(dt: float) -> void:
	super(dt)
	if _phase in ["ram_up", "ram"] and not job.is_empty():
		blade = move_toward(blade, 0.45, dt * 1.6)
	elif job.is_empty() or not _phase in ["line_up", "push"]:
		blade = move_toward(blade, 1.0, dt * 1.6)


## Lets go of what's on the blade.
func _drop() -> void:
	if held_load() > 0.01:
		var e := edge() + forward() * 0.6
		site.ground.add(e.x, e.y, load_, 1.3)
	load_ = Vector3.ZERO


func _work(dt: float) -> void:
	match job.do:
		"move":
			doing = "Moving"
			if go(job.at, dt, 1.2):
				job = {}
			return
		"wreck":
			_wreck(dt)
			return
	match _phase:
		"":
			_look -= dt
			if _look > 0.0:
				_brake(dt)
				waiting = doing.begins_with("Waiting")
				return
			_look = 0.5
			if job.do == "road" and site.goal.make_way(pos):
				_phase = "aside"
				_goal_aside = site.goal.aside(pos)
				return
			if not _choose():
				_brake(dt)
				return
			_phase = "go"
		"aside":
			# A truck is coming down the road: off to the side, blade up.
			doing = "Making way for a truck"
			var clear: Vector2 = site.goal.spot(pos)
			if absf(clear.y) < site.goal.half + 2.9 and clear.x > -4.0:
				go(_goal_aside, dt, 0.6)
			else:
				_brake(dt)
				waiting = true
			if not site.goal.make_way(pos):
				_phase = ""
				_look = 0.0
		"go":
			doing = "Lining up"
			var start := _a - (_b - _a).normalized() * 4.2
			if pos.distance_to(start) < 1.2 or go(start, dt, 1.0) or (waiting and _stuck > 2.0):
				_phase = "line_up"
				_t = 0.0
		"line_up":
			doing = "Lining up"
			_t += dt
			blade = move_toward(blade, 0.0, dt * 1.6)
			if (face(Defs.yaw_of(_b - pos), dt) and blade < 0.05) or _t > 5.0:
				_phase = "push"
				_t = 0.0
				_got = 0.0
		"push":
			doing = "Shaping the %s" % job.do if job.do == site.goal.id else "Pushing"
			_push(dt)
		"back":
			doing = "Backing up"
			_t += dt
			if back(_a - (_b - _a).normalized() * 3.0, spec.back, dt, 1.0) or _t > 8.0:
				_phase = ""
				_look = 0.0


func _push(dt: float) -> void:
	_t += dt
	var way := (_b - _a).normalized()
	var left := (_b - edge()).dot(way)
	var weight := held_load() / float(spec.holds)
	var fast := float(spec.speed) * (1.0 - 0.35 * weight)
	if left < 0.1 or _t > 22.0:
		_drop()
		if job.do == "push" and _got < 0.3:
			_bare[_strip] = _there                     # only a film the blade rides over
		if _got < 0.8 and not _heap.is_empty():
			_duds[_heap[0]] = _heap[1]
			if job.do == "road":                       # and don't keep trying for the same metre
				var metre := int(site.goal.spot(_b).x - 1.2)
				for k in range(metre - 2, metre + 3):
					_duds[k] = float(_duds.get(k, 0.0)) + 1.0
		_phase = "back"
		_t = 0.0
		return
	steer(pos + way * 4.0 + way.orthogonal() * (_b - pos).dot(way.orthogonal()) * 0.6, fast, dt)
	# The cells under the blade's edge.
	var side := forward().orthogonal()
	var e := edge()
	var before := held_load()
	var last := -1
	for k in range(-8, 9):
		for deep: float in [0.0, 0.35]:
			var p := e + side * (k / 8.0 * Defs.BLADE * 0.5) - forward() * deep
			var i: int = site.ground.index(p.x, p.y)
			if i == last:
				continue
			last = i
			load_ = site.ground.grade(i, site.blade_line(p, job, _a, _b, load_), load_, spec.holds)
	pushed += maxf(held_load() - before, 0.0)
	_got += maxf(held_load() - before, 0.0)
	# More than it can hold rolls off the ends.
	if held_load() > float(spec.holds) * 0.96:
		var spill := load_ * 0.03
		load_ -= spill
		for s: float in [-1.0, 1.0]:
			var p := e + side * s * (Defs.BLADE * 0.5 + 0.4)
			site.ground.add(p.x, p.y, spill * 0.5, 0.6)


## Picks the next pass. False (with the reason in `doing`) if there's nothing to do.
func _choose() -> bool:
	if job.do == site.goal.id:
		if site.goal.shaped():
			doing = "The %s is done" % job.do
			site.tell("built", self)
			job = {}
			return false
		var pass_: Array = site.goal.next_pass(site, pos, _duds)
		if pass_.is_empty():
			doing = "Waiting for fill"
			waiting = true
			return false
		_a = pass_[0]
		_b = pass_[1]
		_heap = [pass_[2], pass_[3]]
		return true
	_heap = []
	var from: Vector2 = job.from
	var to: Vector2 = job.to
	var way := (to - from).normalized()
	var side := way.orthogonal()
	for n in 5:
		_strip = _lane % 5
		var off: float = [0.0, 2.4, -2.4, 4.4, -4.4][_strip]
		_lane += 1
		var a := from + side * off
		_there = site.ground.volume(a.x, a.y, 2.2).length()
		if _there > maxf(0.9, float(_bare.get(_strip, 0.0)) + 0.4):
			_a = a - way * 1.5
			_b = to + side * off * 0.35
			return true
	doing = "Nothing left to push"
	site.tell("push_done", self)
	job = {}
	return false


# --- knocking down ---------------------------------------------------------------------------------

func _wreck(dt: float) -> void:
	var b = site.buildings[job.building]
	match _phase:
		"":
			_brake(dt)
			_look -= dt
			if _look > 0.0:
				return
			_look = 0.25
			if b.gone():
				doing = "That's down"
				site.tell("wrecked", self)
				job = {}
				return
			var next := _low(b, job.from if job.has("from") else pos)
			job.erase("from")
			if next < 0:
				return                                 # the last of it is on its way down
			_heap = [next]
			_b = Vector2(b.where[next].x, b.where[next].z)
			_a = _square_to(b, _b)
			_phase = "ram_go"
		"ram_go":
			doing = "Moving into position"
			if go(_a, dt, 0.9) or waiting and _stuck > 3.0:
				_phase = "ram_up"
				_t = 0.0
		"ram_up":
			doing = "Lining up"
			_t += dt
			if face(Defs.yaw_of(_b - pos), dt) or _t > 5.0:
				_phase = "ram"
				_t = 0.0
				_hit = false
				_heave = 0.0
		"ram":
			doing = "Knocking it down"
			_ram(b, dt)
		"ram_back":
			doing = "Backing out"
			_t += dt
			if back(_a, spec.back, dt, 1.0) or _t > 6.0:
				_phase = ""
				_look = 0.0


## Up to the wall at a run, then leaning on it until it gives.
func _ram(b, dt: float) -> void:
	_t += dt
	_heave -= dt
	var way := (_b - _a).normalized()
	var side := forward().orthogonal()
	var y: float = site.ground.height(pos.x, pos.y)
	var touching := false
	for k: float in [-1.0, 0.0, 1.0]:
		var p := edge() + side * k * Defs.BLADE * 0.4
		touching = touching or b.touches(Vector3(p.x, y + 0.9, p.y), 0.5)
	if touching:
		if _heave <= 0.0:
			_heave = SHOVE
			var force := MIGHT if not _hit else MIGHT * 0.65
			if not _hit:
				rams += 1
			_hit = true
			b.lean = forward()
			for k: float in [-1.0, 0.0, 1.0]:
				var p := edge() + side * k * Defs.BLADE * 0.4
				b.hit(Vector3(p.x, y + 0.7, p.y), 0.9, force)
				b.hit(Vector3(p.x, y + 1.7, p.y), 0.9, force * 0.7)
			var e := edge()
			site.tell("ram", self, Vector3(e.x, y + 1.0, e.y))
		speed = minf(speed, 0.5)
	# The cab takes out whatever is left hanging in the gap.
	if _hit and _heave > SHOVE - dt * 1.5:
		b.hit(Vector3(pos.x, y + 2.4, pos.y), 1.0, 1.0)
	if (edge() - _b).dot(way) > THROUGH or _t > 11.0:
		if not _hit or b.state[_heap[0]] == b.STANDING:
			_missed[_heap[0]] = int(_missed.get(_heap[0], 0)) + 1
		_phase = "ram_back"
		_t = 0.0
		return
	steer(pos + way * 4.0 + way.orthogonal() * (_b - pos).dot(way.orthogonal()) * 0.6, 0.5 if touching else spec.speed, dt)


## The next thing at blade height: the nearest, unless it has already been tried.
func _low(b, from: Vector2) -> int:
	var best := -1
	var least := 1e9
	for i in b.pieces.size():
		if b.state[i] != b.STANDING or b.pieces[i].k in ["base", "loose"]:
			continue
		var p: Vector3 = b.where[i]
		if p.y - b.reach[i].y > site.ground.height(p.x, p.z) + 1.3:
			continue
		var cost := Vector2(p.x, p.z).distance_to(from) + float(_missed.get(i, 0)) * 12.0
		if b.pieces[i].k in b.WEAK:
			cost += 6.0                                    # railings and doors go with the walls
		if cost < least:
			least = cost
			best = i
	return best


## Where to start from: square to the walls if there's room, out in the open.
func _square_to(b, p: Vector2) -> Vector2:
	var best := Vector2.INF
	var least := 1e9
	for k in 8:
		for off: float in [RUN_UP, RUN_UP + 2.5, RUN_UP + 5.0]:
			var q := p + Vector2.RIGHT.rotated(-b.yaw + k * TAU / 8.0) * (off + 2.75)
			if not site.nav.open(q, true) or not site.ground.inside(q.x, q.y, 3.0):
				continue
			var cost: float = q.distance_to(pos) + (off - RUN_UP) * 1.5 + (5.0 if k % 2 == 1 else 0.0)
			if cost < least:
				least = cost
				best = q
	if best != Vector2.INF:
		return best
	return site.nav.nearest(p + (pos - p).normalized() * RUN_UP, true)
