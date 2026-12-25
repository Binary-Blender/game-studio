extends RefCounted
## What every machine has: a place, a heading, a path to follow, and a job. Each kind of
## machine (excavator.gd, truck.gd, dozer.gd) turns its job into steps.

const Defs := preload("res://sim/defs.gd")
const Nav := preload("res://sim/nav.gd")

var site                          # sim/site.gd (untyped: the two scripts use each other)
var index := 0
var kind := ""
var spec := {}
var title := ""                   # "Dump truck 1"
var pos := Vector2.ZERO
var yaw := 0.0
var speed := 0.0                  # signed: backwards is negative
var turning := 0.0                # radians a second, for the tracks and the steering
var job := {}                     # what it was told to do; {} is standing by
var doing := "Standing by"        # what it's doing about it, for the player
var waiting := false              # held up by something else, not by its own work
var working := 0.0                # seconds spent working, and held up
var held := 0.0

var path := PackedVector2Array()
var _leg := 0
var _stuck := 0.0
var _goal := Vector2.INF
var _jam := 0.0                   # how long somebody has been in its way
var _squeeze := 0.0               # it has waited long enough: past it goes, at a crawl


func setup(site_, index_: int, kind_: String, title_: String, at: Vector2, yaw_: float) -> void:
	site = site_
	index = index_
	kind = kind_
	title = title_
	spec = Defs.MACHINES[kind]
	pos = at
	yaw = yaw_


func forward() -> Vector2:
	return Defs.forward(yaw)


## Where the bulk of it is, for others to steer round.
func bulk() -> Array:
	return [pos]


## The ground it covers, as [[middle, radius], ...].
func discs() -> Array:
	return [[pos, float(spec.radius) + 0.6]]


## A fresh order; whatever it was half-way through is dropped.
func order(job_: Dictionary) -> void:
	job = job_
	waiting = false
	stop()


func stop() -> void:
	path = PackedVector2Array()
	_goal = Vector2.INF


func step(dt: float) -> void:
	waiting = false
	turning = 0.0
	_squeeze = maxf(_squeeze - dt, 0.0)
	if job.is_empty():
		doing = "Standing by"
		_brake(dt)
		return
	_work(dt)
	if absf(speed) > 0.3 and site != null and site.goal.id == "road":
		for p: Vector2 in axles():
			site.goal.roll(p, yaw)
	if waiting:
		held += dt
	else:
		working += dt


## Where its weight comes down.
func axles() -> Array:
	return [pos]


func _work(_dt: float) -> void:
	pass


func _brake(dt: float) -> void:
	speed = move_toward(speed, 0.0, 9.0 * dt)
	pos += forward() * speed * dt


# --- driving -----------------------------------------------------------------------------------

## Heads for a place by the open ways. True once there. A place that can't be reached is
## reported in `doing`.
func go(to: Vector2, dt: float, near := 0.8) -> bool:
	if pos.distance_to(to) < near:
		_brake(dt)
		return absf(speed) < 0.6
	if _goal.distance_to(to) > 0.5:
		_plan(to)
	if path.is_empty():
		_stuck += dt
		if fposmod(_stuck, 1.5) < dt:
			_plan(to)
		# On tracks, dug onto an island or boxed in by rubble: crawl out over it.
		var step := pos + (to - pos).normalized() * 2.5
		if spec.tracks and _stuck > 2.0 and site.nav.passable(step):
			doing = "Climbing out"
			steer(to, 1.0, dt)
			return false
		_brake(dt)
		waiting = true
		doing = "No way through"
		return false
	_stuck = 0.0
	while _leg < path.size() - 1 and (pos.distance_to(path[_leg]) < _reach() or _passed(_leg)):
		_leg += 1
	var last := _leg == path.size() - 1
	var target := path[_leg]
	if last and pos.distance_to(target) < maxf(near, 1.0):
		_brake(dt)
		return absf(speed) < 0.6
	if not last:
		# Look a little past the corner, so it's driven as a curve.
		var d := pos.distance_to(target)
		if d < _reach() * 1.6:
			target = target.lerp(path[_leg + 1], 0.35)
	var fast: float = float(spec.speed) * site.going(pos, spec.tracks)
	if last:
		fast = minf(fast, 1.2 + pos.distance_to(target) * 0.9)
	steer(target, fast, dt)
	return false


func _reach() -> float:
	return 1.3 if spec.tracks else 3.2


func _passed(i: int) -> bool:
	if i == 0 or i >= path.size() - 1:
		return i == 0
	var along := path[i + 1] - path[i]
	return (pos - path[i]).dot(along) > 0.0 and pos.distance_to(path[i]) < 6.0


func _plan(to: Vector2) -> void:
	if _goal.distance_to(to) > 0.5:
		_stuck = 0.0
	_goal = to
	_leg = 0
	path = site.nav.way(pos, to, spec.tracks, site.standing_about(self))
	if path.is_empty():
		path = site.nav.way(pos, to, spec.tracks)


## Forgets the path if the ground on it has changed for the worse.
func recheck() -> void:
	if path.is_empty() or _goal == Vector2.INF:
		return
	for i in range(_leg, path.size()):
		if not site.nav.open(path[i], spec.tracks):
			_plan(_goal)
			return


## Drives forwards at a point. Tracks turn where they stand; wheels need a curve.
func steer(target: Vector2, fast: float, dt: float) -> void:
	var off := wrapf(Defs.yaw_of(target - pos) - yaw, -PI, PI)
	var most: float = spec.turn
	if spec.tracks:
		if absf(off) > 0.5:
			fast = 0.0 if absf(off) > 1.0 else fast * 0.35
	else:
		fast *= clampf(1.25 - absf(off) * 0.75, 0.3, 1.0)
		# Tighter, and slower, for something close inside its turning circle.
		var need := 2.0 * absf(sin(clampf(off, -PI / 2, PI / 2))) / maxf(pos.distance_to(target), 1.0)
		var bend := clampf(need, 1.0 / Defs.TRUCK_TURN, 1.0 / Defs.TRUCK_TIGHT)
		if bend > 1.0 / Defs.TRUCK_TURN:
			fast = minf(fast, 2.6)
		most = minf(most, maxf(absf(speed), 1.2) * bend)
	fast = _give_room(fast, 1.0, dt)
	speed = move_toward(speed, fast, (3.5 if fast > speed else 8.0) * dt)
	_turn(off, most, dt)
	pos += forward() * speed * dt


## Backs towards a point. True once the tail is there.
func back(target: Vector2, fast: float, dt: float, near := 0.6) -> bool:
	var to := target - pos
	if to.length() < near or to.dot(-forward()) < 0.0:
		_brake(dt)
		return absf(speed) < 0.4
	var off := wrapf(Defs.yaw_of(-to) - yaw, -PI, PI)
	fast = minf(fast, 0.7 + to.length() * 0.8)
	fast = _give_room(fast, -1.0, dt)
	speed = move_toward(speed, -fast, 5.0 * dt)
	_turn(off, float(spec.turn) if spec.tracks else minf(spec.turn, maxf(absf(speed), 0.8) / Defs.TRUCK_TURN), dt)
	pos += forward() * speed * dt
	return false


## Slows for whoever is in the way. Held up for a moment, it looks for a way round; held up for
## longer, it edges past.
func _give_room(fast: float, way: float, dt: float) -> float:
	if _squeeze > 0.0:
		return minf(fast, 1.8)
	var room: float = site.room_ahead(self, way)
	if room > 0.3 or fast < 0.05:
		_jam = maxf(_jam - dt, 0.0)
		return minf(fast, room)
	waiting = true
	_jam += dt
	if _jam > 1.2 and _jam - dt <= 1.2 and _goal != Vector2.INF and way > 0.0:
		_plan(_goal)
	if _jam > 3.0 + index * 0.7:
		_jam = 0.0
		_squeeze = 3.5
	return room


func _turn(off: float, most: float, dt: float) -> void:
	var by := clampf(off, -most * dt, most * dt)
	yaw = wrapf(yaw + by, -PI, PI)
	turning = by / dt


## Turns on the spot (tracks only). True once facing it.
func face(to: float, dt: float) -> bool:
	_brake(dt)
	var off := wrapf(to - yaw, -PI, PI)
	_turn(off, spec.turn, dt)
	return absf(off) < 0.04
