extends "res://sim/machine.gd"
## Pushes. The blade shaves whatever stands above its line and fills whatever lies below it, so
## one rule spreads heaps, fills a ditch and shapes the levee.
##
## Jobs: {"do": "levee"} or {"do": "road"} (the site's goal), {"do": "push", "from": Vector2, "to": Vector2}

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
var _heap: Array = []            # the one it's on: [cell, how much seemed to be there]
var _goal_aside := Vector2.INF
var _got := 0.0                  # picked up on this pass


func order(job_: Dictionary) -> void:
	super(job_)
	_drop()
	_phase = ""
	_lane = 0
	_empty = 0


func held_load() -> float:
	return load_.x + load_.y + load_.z


func edge() -> Vector2:
	return pos + forward() * 2.75


func step(dt: float) -> void:
	super(dt)
	if job.is_empty() or not _phase in ["line_up", "push"]:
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
		var off: float = [0.0, 2.4, -2.4, 4.4, -4.4][_lane % 5]
		_lane += 1
		var a := from + side * off
		if site.ground.volume(a.x, a.y, 2.2).length() > 0.9:
			_a = a - way * 1.5
			_b = to + side * off * 0.35
			return true
	doing = "Nothing left to push"
	site.tell("push_done", self)
	job = {}
	return false
