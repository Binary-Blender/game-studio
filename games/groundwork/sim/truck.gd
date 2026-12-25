extends "res://sim/machine.gd"
## An articulated dump truck: pulls up beside the excavator, waits to be filled, drives to where
## the load is wanted, backs up to the heap and tips. Then round again until told otherwise.
##
## Job: {"do": "haul", "to": "levee"} or {"do": "haul", "to": Vector2}

var load_ := Vector2.ZERO        # dirt, rubble
var under_bucket := false
var tipping := 0.0               # 0 down .. 1 up
var trips := 0
var carried := 0.0

var _phase := ""
var _slot := {}
var _tip := {}                   # {at, yaw, line}
var _wait := 0.0


func order(job_: Dictionary) -> void:
	super(job_)
	_leave()
	_phase = "haul" if held_load() > Defs.MACHINES.truck.holds * 0.45 else ""


func held_load() -> float:
	return load_.x + load_.y


func is_full() -> bool:
	return held_load() > Defs.MACHINES.truck.holds - Defs.BUCKET * 0.55


## The middle of the hopper.
func bed() -> Vector2:
	return pos - forward() * 2.9


func receive(what: Vector2) -> void:
	load_ += what


func loader_left() -> void:
	under_bucket = false
	_slot = {}
	if _phase in ["pull_in", "fill"]:
		_phase = "haul" if held_load() > float(spec.holds) * 0.4 else ""


func _leave() -> void:
	under_bucket = false
	if not _slot.is_empty():
		site.digger().leave_slot(self)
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
			var digger = site.digger()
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
			doing = "Driving to the digger"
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
			waiting = site.digger().waiting or site.digger().job.get("do", "") != "dig"
			if is_full():
				_leave()
				_phase = "haul"
		"haul":
			doing = "Hauling to the levee" if job.to is String else "Hauling"
			if _tip.is_empty():
				_tip = site.tipping_place(self, job.to)
				if _tip.is_empty():
					doing = "Nowhere to tip"
					waiting = true
					_brake(dt)
					_wait -= dt
					return
			if go(_tip.line, dt, 2.2) or (waiting and _stuck > 5.0):
				_phase = "swing"
				_wait = 0.0
		"swing":
			# Come round until the tail points at the heap.
			doing = "Turning to tip"
			_wait += dt
			var off := wrapf(float(_tip.yaw) - yaw, -PI, PI)
			if absf(off) < 0.5 or _wait > 9.0:
				_phase = "back"
				_wait = 0.0
			else:
				var ahead := pos + Defs.forward(yaw + clampf(off, -1.2, 1.2)) * 6.0
				steer(ahead, 3.2, dt)
		"back":
			doing = "Backing up"
			_wait += dt
			var stop_at: Vector2 = _tip.at + Defs.forward(_tip.yaw) * 6.2
			if back(stop_at, spec.back, dt, 0.7) or _wait > 12.0:
				_phase = "tip"
				_wait = 0.0
		"tip":
			doing = "Tipping"
			_brake(dt)
			tipping = move_toward(tipping, 1.0, dt / 1.8)
			if tipping > 0.45 and held_load() > 0.0:
				var part := minf(1.0, dt / 1.5 * float(spec.holds) / held_load())
				var out := load_ * part
				var tail := pos - forward() * (5.9 + 0.8 * tipping)
				site.ground.add(tail.x, tail.y, out, 1.3)
				load_ -= out
				carried += out.x + out.y
				if held_load() < 0.05:
					load_ = Vector2.ZERO
					site.tell("tipped", self, Vector3(tail.x, 0, tail.y))
			if held_load() == 0.0:
				# Creep forward as the last of it slides out.
				_wait += dt
				speed = 1.0
				pos += forward() * speed * dt
				if _wait > 1.0:
					trips += 1
					_tip = {}
					_phase = ""
					_wait = 0.0
					site.tell("trip", self)


var _goal_wait := Vector2.INF
