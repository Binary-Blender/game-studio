extends "res://sim/machine.gd"
## An articulated dump truck: pulls up beside the excavator, waits to be filled, drives to where
## the load is wanted, backs up to the heap and tips. Then round again until told otherwise.
##
## Job: {"do": "haul", "to": Vector2} or, for what the crew is here to build, the goal's name:
## {"do": "haul", "to": "levee"}. On a new road it has to back in the whole way, one truck at a time.

var load_ := Vector3.ZERO        # dirt, rubble, gravel
var under_bucket := false
var tipping := 0.0               # 0 down .. 1 up
var trips := 0
## Who fills it: "digger" or "crusher".
var source := "digger"
var carried := 0.0

var _phase := ""
var _slot := {}
var _tip := {}                   # {at, yaw, line}
var _wait := 0.0


func order(job_: Dictionary) -> void:
	super(job_)
	_leave()
	_let_go()
	_phase = "haul" if held_load() > Defs.MACHINES.truck.holds * 0.45 else ""


func held_load() -> float:
	return load_.x + load_.y + load_.z


func is_full() -> bool:
	return held_load() > Defs.MACHINES.truck.holds - Defs.BUCKET * 0.55


## Not another shovelful: off the crusher's belt it can be filled right up.
func is_brimful() -> bool:
	return held_load() >= float(spec.holds)


func discs() -> Array:
	return [[pos, float(spec.radius) + 0.6], [bed(), 3.0]]


func axles() -> Array:
	return [pos + forward() * 0.6, pos - forward() * 3.9]


func bulk() -> Array:
	return [pos - forward() * 2.5]


func giver():
	return site.crusher() if source == "crusher" else site.digger()


## Change of plan: loads come from somewhere else now.
func load_at(from: String) -> void:
	if from == source:
		return
	_leave()
	source = from
	if _phase in ["", "come", "pull_in", "fill"]:
		_phase = "haul" if held_load() > float(spec.holds) * 0.45 else ""


## It has tipped, and is far enough back along the road for the bulldozer to start.
func leaving() -> bool:
	return _phase == "" or _phase == "out" and _clear_of > 11.0

## The middle of the hopper.
func bed() -> Vector2:
	return pos - forward() * 2.9


func receive(what: Vector3) -> void:
	load_ += what


func loader_left() -> void:
	under_bucket = false
	_slot = {}
	if _phase in ["pull_in", "fill"]:
		_phase = "haul" if held_load() > float(spec.holds) * 0.4 else ""


func _leave() -> void:
	under_bucket = false
	if not _slot.is_empty():
		giver().leave_slot(self)
		_slot = {}


func step(dt: float) -> void:
	super(dt)
	if job.is_empty() or _phase != "tip":
		tipping = move_toward(tipping, 0.0, dt / 1.6)


func _work(dt: float) -> void:
	if job.do == "move":
		doing = "Moving"
		if go(job.at, dt, 1.5):
			job = {}
		return
	match _phase:
		"":
			var digger = giver()
			if digger == null:
				doing = "Nobody to load it"
				waiting = true
				_brake(dt)
				return
			_slot = digger.ask_slot(self)
			if not _slot.is_empty():
				_phase = "come"
				return
			doing = "Waiting to be loaded"
			waiting = true
			# Wait near by, not in the way.
			_wait -= dt
			if _wait <= 0.0:
				_wait = 2.0
				_slot = {}
				_goal_wait = site.waiting_place(self, digger)
			if _goal_wait != Vector2.INF and pos.distance_to(_goal_wait) > 5.0:
				go(_goal_wait, dt, 3.0)
				waiting = true
				doing = "Waiting to be loaded"
			else:
				_brake(dt)
		"come":
			doing = "Driving to the %s" % source
			if _slot.is_empty():
				_phase = ""
			elif go(_slot.enter, dt, 2.6) or (waiting and _stuck > 5.0):
				_phase = "pull_in"
		"pull_in":
			doing = "Pulling in"
			# Aim along the line it should end up on.
			var at: Vector2 = _slot.at + Defs.forward(_slot.yaw) * 2.9
			var along := Defs.forward(_slot.yaw)
			var left := (at - pos).dot(along)
			if left < 0.25:
				_brake(dt)
				if absf(speed) < 0.2:
					_phase = "fill"
					under_bucket = true
			else:
				steer(at - along * maxf(left - 4.0, -2.0) if left > 4.0 else at + along * 1.5, minf(4.0, 0.5 + left * 0.9), dt)
		"fill":
			_brake(dt)
			doing = "Being loaded" if held_load() > 0.0 else "Under the bucket"
			waiting = not giver().giving()
			if (is_brimful() if source == "crusher" else is_full()) or source == "crusher" and giver().dry() and held_load() > 4.0:
				_leave()
				_phase = "haul"
		"haul":
			doing = "Hauling to the %s" % job.to if job.to is String else "Hauling"
			if _tip.is_empty():
				_tip = site.tipping_place(self, job.to)
				if _tip.is_empty():
					doing = "Nowhere to tip"
					waiting = true
					_brake(dt)
					_wait -= dt
					return
			if _tip.has("road"):
				_road(dt)
				return
			if site.goal.id == "road" and job.to is String:
				doing = "No more rubble needed there"
			if go(_tip.line, dt, 2.2) or (waiting and _stuck > 5.0):
				_phase = "swing"
				_wait = 0.0
		"swing":
			# Come round until the tail points at the heap.
			doing = "Turning to tip"
			_wait += dt
			var off := wrapf(float(_tip.yaw) - yaw, -PI, PI)
			if absf(off) < 0.5 or _wait > 9.0:
				_phase = "in" if _tip.has("road") else "back"
				_wait = 0.0
			else:
				var ahead := pos + Defs.forward(yaw + clampf(off, -1.2, 1.2)) * 6.0
				steer(ahead, 3.2, dt)
		"in":
			# Backwards along the new road, keeping to the middle.
			doing = "Backing down the road"
			_wait += dt
			var q: Vector2 = site.goal.spot(pos)
			var want: float = _tip.s - 6.2
			if site.goal.blocked(site, self, q.x - 2.0, q.x + 15.0) and _wait < 60.0:
				_brake(dt)
				waiting = true
			elif q.x > want - 0.3 or _wait > 60.0:
				_brake(dt)
				if absf(speed) < 0.3:
					_phase = "tip"
					_wait = 0.0
			else:
				back(site.goal.place(q.x + 7.5), minf(4.2, 0.8 + (want - q.x) * 0.8), dt, 0.1)
		"out":
			doing = "Heading back"
			var q: Vector2 = site.goal.spot(pos)
			_clear_of = float(_tip.s) - q.x
			if q.x < -5.0:
				_tip = {}
				_phase = ""
				_let_go()
			else:
				steer(site.goal.place(q.x - 9.0), 6.0, dt)
		"back":
			doing = "Backing up"
			_wait += dt
			var stop_at: Vector2 = _tip.at + Defs.forward(_tip.yaw) * 6.2
			if back(stop_at, spec.back, dt, 0.7) or _wait > 12.0:
				_phase = "tip"
				_wait = 0.0
		"tip":
			doing = "Tipping"
			var ribbon: float = _tip.get("spread", 0.0)
			tipping = move_toward(tipping, 1.0 if ribbon == 0.0 else 0.8, dt / 1.8)
			if tipping > 0.5 and ribbon > 0.0:             # rolls forward as it pours
				doing = "Spreading"
				steer(site.goal.place(site.goal.spot(pos).x - 9.0), 2.2, dt)
			else:
				_brake(dt)
			if tipping > 0.45 and held_load() > 0.0:
				var secs := maxf(1.5, ribbon / 2.2)
				var part := minf(1.0, dt / secs * float(spec.holds) / held_load())
				var out := load_ * part
				var tail := pos - forward() * (5.9 + 0.8 * tipping)
				site.ground.add(tail.x, tail.y, out, 1.3)
				load_ -= out
				carried += out.x + out.y + out.z
				if held_load() < 0.05:
					load_ = Vector3.ZERO
					site.tell("tipped", self, Vector3(tail.x, 0, tail.y))
			if held_load() == 0.0:
				# Creep forward as the last of it slides out.
				_wait += dt
				speed = 1.0
				pos += forward() * speed * dt
				if _wait > 1.0:
					trips += 1
					_wait = 0.0
					_clear_of = 0.0
					if _tip.has("road"):
						_phase = "out"
					else:
						_tip = {}
						_phase = ""
					site.tell("trip", self)



## At the near end of the new road: waits for whoever's on it, then has it to itself.
func _road(dt: float) -> void:
	var road = site.goal
	if road.share() >= 1.0:
		go(road.wait, dt, 2.5)
		doing = "The road has all it needs"
		waiting = true
		return
	if road.rough(load_) and road.frontier(true) >= road.length:
		_tip = site.tipping_place(self, road.spare)          # no more wanted underneath
		return
	if road.holder != null and road.holder != self:
		if go(road.wait, dt, 2.5):
			doing = "Waiting for the road"
			waiting = true
		return
	if not go(road.line, dt, 2.2) and not (waiting and _stuck > 5.0):
		return
	road.holder = self
	_tip = road.tipping(site, self)
	_phase = "swing"
	_wait = 0.0


func _let_go() -> void:
	if site != null and site.goal.id == "road" and site.goal.holder == self:
		site.goal.holder = null


var _clear_of := 0.0
var _goal_wait := Vector2.INF
