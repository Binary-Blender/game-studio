extends "res://sim/machine.gd"
## Digs and loads, or pulls a building down. The sim moves the bucket's pin (how far out, how
## high) and the bucket's curl at the speeds real hydraulics would, so a long swing to a badly
## placed truck really does cost time. The view works out the joints from those three.
##
## Jobs: {"do": "dig", "at": Vector2}, {"do": "wreck", "building": index, "from": Vector2}

const SHUT := -3.2               # curl with the bucket full: teeth pointing back
const OPEN := -1.0

const TALL := 7.6                # nothing over this can be got at; it comes down with what's under it

var slew := 0.0                  # the house, relative to the tracks
var reach := 5.5
var lift := 3.2
var curl := SHUT
var bucket := Vector3.ZERO       # dirt, rubble, gravel
var slots: Array = []            # trucks being served: {truck, at, yaw}
var strikes := 0

var _phase := ""
var _wait := 0.0
var _spot := Vector2.INF         # what it's digging or hitting
var _high := 0.0
var _stand := Vector2.INF
var _look := 0.0
var _boxed := 0                   # trucks turned away for want of room beside it
var _fails := 0                   # times it has moved up and still found nothing to bite


func order(job_: Dictionary) -> void:
	super(job_)
	_phase = ""
	_fails = 0
	_boxed = 0
	_stand = Vector2.INF
	_spot = Vector2.INF
	for s: Dictionary in slots:
		s.truck.loader_left()
	slots.clear()


func _work(dt: float) -> void:
	match job.do:
		"dig": _dig(dt)
		"wreck": _wreck(dt)
		"move":
			doing = "Moving"
			_fold(dt)
			if go(job.at, dt, 1.2):
				job = {}


## Moves the arm towards a pose. True when it's there.
func arm(to_slew: float, to_reach: float, to_lift: float, to_curl: float, dt: float, haste := 1.0) -> bool:
	var off := wrapf(to_slew - slew, -PI, PI)
	# Ease into the end of a swing: tonnes of steel don't stop dead.
	var rate := Defs.SLEW * haste * clampf(absf(off) * 2.4, 0.25, 1.0)
	slew = wrapf(slew + clampf(off, -rate * dt, rate * dt), -PI, PI)
	reach = move_toward(reach, to_reach, Defs.ARM * haste * dt)
	lift = move_toward(lift, to_lift, Defs.HOIST * haste * dt)
	curl = move_toward(curl, to_curl, Defs.CURL * haste * dt)
	return absf(off) < 0.05 and absf(reach - to_reach) < 0.06 and absf(lift - to_lift) < 0.06 and absf(curl - to_curl) < 0.08


func _fold(dt: float) -> void:
	arm(0.0, 4.6, 2.6, SHUT, dt)


func _slew_to(p: Vector2) -> float:
	return wrapf(Defs.yaw_of(p - pos) - yaw, -PI, PI)


func held_load() -> float:
	return bucket.x + bucket.y + bucket.z


func full() -> bool:
	return held_load() > Defs.BUCKET * 0.35


# --- digging and loading ------------------------------------------------------------------------

func _dig(dt: float) -> void:
	var y: float = site.ground.height(pos.x, pos.y)
	match _phase:
		"":
			if full():
				_phase = "carry"
				return
			_fold(dt)
			_look -= dt
			if _look > 0.0:
				_brake(dt)
				return
			_look = 0.4
			_spot = _best_bite()
			if _spot == Vector2.INF:
				var far: Vector2 = site.nearest_heap(job.at, job.get("r", 9.0), pos, self, job.get("gravel", false))
				_fails += 1
				if far == Vector2.INF and _fails < 12:
					doing = "Waiting for room"          # a truck is standing on it
					waiting = true
					return
				if far == Vector2.INF or _fails > 12:
					doing = "All dug out here"
					site.tell("dug_out", self)
					job = {}
					return
				_stand = _standing_place(far, 6.2 - 0.6 * (_fails % 3))
				_phase = "walk"
			else:
				_fails = 0
				_phase = "over"
		"walk":
			doing = "Moving up"
			if not slots.is_empty():
				_free_slots()
			_fold(dt)
			if go(_stand, dt, 1.0) or waiting and _stuck > 4.0:
				_phase = ""
				_look = 0.0
		"over":
			doing = "Digging"
			_brake(dt)
			var d := pos.distance_to(_spot)
			if arm(_slew_to(_spot), clampf(d + 0.5, Defs.REACH_NEAR, Defs.REACH_FAR), site.ground.height(_spot.x, _spot.y) - y + 1.75, OPEN, dt):
				_phase = "bite"
		"bite":
			var d := pos.distance_to(_spot)
			if arm(_slew_to(_spot), clampf(d - 1.3, Defs.REACH_NEAR - 0.6, Defs.REACH_FAR), site.ground.height(_spot.x, _spot.y) - y + 0.75, SHUT, dt, 0.85):
				bucket = site.ground.take(_spot.x, _spot.y, 1.25, Defs.BUCKET, site.ground.base[site.ground.index(_spot.x, _spot.y)] - 0.5)
				site.tell("scoop", self, Vector3(_spot.x, 0, _spot.y))
				_phase = "raise"
		"raise":
			if arm(slew, clampf(reach, 4.6, 7.0), 4.4, SHUT, dt):
				_phase = "carry" if full() or held_load() > 0.05 else ""
		"carry":
			_brake(dt)
			var truck = _ready_taker()
			if truck == null:
				doing = "Waiting for a truck" if not _feeds() else "Waiting for the crusher"
				waiting = true
				if _boxed >= 4 and slots.is_empty():      # they're here, but can't get beside it
					_boxed = 0
					_stand = _standing_place(_spot if _spot != Vector2.INF else pos, 6.2)
					if _stand.distance_to(pos) > 2.0:
						_phase = "walk"
						return
				# Swing round ready for the next one, as a good operator does.
				if not slots.is_empty():
					arm(_slew_to(slots[0].at) * 0.8, 6.0, 4.4, SHUT, dt)
				return
			doing = "Loading"
			var at: Vector2 = _over(truck)
			if arm(_slew_to(at), clampf(pos.distance_to(at), 4.4, Defs.REACH_FAR), 5.3 if truck.kind == "crusher" else 4.7, SHUT, dt):
				_phase = "tip"
		"tip":
			_brake(dt)
			var truck = _ready_taker()
			if truck == null:
				_phase = "carry"
				return
			if arm(slew, reach, lift, OPEN - 0.1, dt, 1.1):
				truck.receive(bucket)
				bucket = Vector3.ZERO
				site.tell("load", self, Vector3(_over(truck).x, 0, _over(truck).y))
				_phase = ""
				_look = 0.0


## Is there a crusher here to feed?
func _feeds() -> bool:
	var c = site.crusher()
	return c != null and c.job.get("do", "") == "crush" and bucket.y > bucket.x + bucket.z


func _over(taker) -> Vector2:
	return taker.mouth() if taker.kind == "crusher" else taker.bed()


func on_the_move() -> bool:
	return _phase == "walk" or absf(speed) > 0.2


## Who gets the next bucketful: the crusher while it has room and it's rubble, else a truck.
func _ready_taker():
	if _feeds():
		var c = site.crusher()
		if c.takes(bucket) and c.mouth().distance_to(pos) < Defs.REACH_FAR:
			return c
	for s: Dictionary in slots:
		if s.truck.under_bucket and not s.truck.is_full():
			return s.truck
	return null


## The deepest loose spot it can reach, preferring what's close to where it's facing.
func _best_bite() -> Vector2:
	var best := Vector2.INF
	var most := -1e9
	var home: Vector2 = job.at
	var r: float = job.get("r", 9.0)
	var gravel: bool = job.get("gravel", false)
	for dx in range(-8, 9):
		for dz in range(-8, 9):
			var p := pos + Vector2(dx, dz)
			var d := p.distance_to(pos)
			if d < Defs.REACH_NEAR + 0.4 or d > Defs.REACH_FAR - 0.3 or p.distance_to(home) > r or not site.ground.inside(p.x, p.y, 2.0):
				continue
			var deep: float = site.ground.loose(p.x, p.y)
			if deep < 0.22 or site.ground.mostly_gravel(p.x, p.y) != gravel:
				continue
			var v := minf(deep, 1.6) * 1.6 - absf(wrapf(_slew_to(p) - slew, -PI, PI)) * 0.35 - d * 0.06
			if site.near_machine(p, 3.2, self):
				continue
			if v > most:
				most = v
				best = p
	return best


## Somewhere to stand to reach a spot, on the side it's coming from.
func _standing_place(target: Vector2, off: float) -> Vector2:
	var away := (pos - target).normalized()
	if away == Vector2.ZERO:
		away = Vector2.DOWN
	var best := Vector2.INF
	var least := 1e9
	var crusher = site.crusher()
	for k in 16:
		var a := away.rotated(k * TAU / 16.0)
		var p := target + a * off
		if not site.nav.open(p, true) or site.near_machine(p, 5.0, self):
			continue
		var cost: float = p.distance_to(pos) + site.ground.loose(p.x, p.y) * 5.0
		if _room_for(p, Defs.yaw_of(target - p), p).is_empty():
			cost += 30.0                              # no truck could get beside it there
		if crusher != null and absf(crusher.mouth().distance_to(p) - 6.1) < 1.6:
			cost -= 14.0                              # the crusher needn't move
		if cost < least:
			least = cost
			best = p
	return best if best != Vector2.INF else site.nav.nearest(target + away * off, true)


## A place beside the machine for a truck to load, or {} if both sides are taken.
func ask_slot(truck) -> Dictionary:
	for s: Dictionary in slots:
		if s.truck == truck:
			return s
	if slots.size() >= 2 or job.get("do", "") != "dig" or _phase == "walk":
		return {}
	var best := _room_for(pos, Defs.yaw_of((_spot if _spot != Vector2.INF else Vector2(job.at)) - pos), truck.pos)
	if best.is_empty():
		if slots.is_empty():
			_boxed += 1
		return {}
	best.truck = truck
	slots.append(best)
	return best


## Where a truck coming from `from` could stand to be loaded by a machine at `here`, facing `dig`.
func _room_for(here: Vector2, dig: float, from: Vector2) -> Dictionary:
	var best := {}
	var least := 1e9
	var crusher = site.crusher()
	for side: float in [1.15, -1.15, 1.6, -1.6, 2.1, -2.1, 2.7, -2.7]:
		var a := dig + side
		var at := here + Defs.forward(a) * 6.1
		if not site.nav.open(at, false) or site.ground.loose(at.x, at.y) > 0.7:
			continue
		if crusher != null and site.near_machine(at, 5.0, null) and crusher.discs().any(func(q: Array) -> bool: return (q[0] as Vector2).distance_to(at) < 5.0):
			continue
		if slots.any(func(s: Dictionary) -> bool: return s.at.distance_to(at) < 6.5):
			continue
		for way: float in [PI / 2, -PI / 2]:
			var to := a + way
			var enter := at - Defs.forward(to) * 9.0
			if not site.nav.open(enter, false) or not site.nav.open(at - Defs.forward(to) * 4.5, false) or not site.nav.open(at + Defs.forward(to) * 5.0, false):
				continue
			var cost: float = absf(side) * 7.0 + from.distance_to(enter)
			if cost < least:
				least = cost
				best = {"at": at, "yaw": wrapf(to, -PI, PI), "enter": enter}
	return best


func giving() -> bool:
	return not waiting and job.get("do", "") == "dig"


func leave_slot(truck) -> void:
	slots = slots.filter(func(s: Dictionary) -> bool: return s.truck != truck)


## Before moving on, send off the trucks that were lined up beside it.
func _free_slots() -> void:
	for s: Dictionary in slots:
		s.truck.loader_left()
	slots.clear()


# --- pulling down ----------------------------------------------------------------------------------

func _wreck(dt: float) -> void:
	var b = site.buildings[job.building]
	var y: float = site.ground.height(pos.x, pos.y)
	match _phase:
		"":
			_fold(dt)
			_look -= dt
			if _look > 0.0:
				_brake(dt)
				return
			_look = 0.25
			if b.gone():
				doing = "That's down"
				site.tell("wrecked", self)
				job = {}
				return
			var from: Vector2 = job.from if job.has("from") else pos
			var near: int = _target(b, pos, Defs.REACH_FAR + 0.6)
			if near >= 0:
				job.erase("from")
				_aim(b, near)
				_phase = "wind"
			else:
				var next: int = _target(b, from, 1e9)
				if next < 0:
					job = {}
					return
				_stand = _beside(b, next)
				_phase = "walk"
		"walk":
			doing = "Moving into position"
			_fold(dt)
			if go(_stand, dt, 1.0) or waiting and _stuck > 3.0:
				_phase = ""
				_look = 0.0
				if _target(b, pos, Defs.REACH_FAR + 0.6) < 0:
					# Rubble's in the way: go in over it.
					var next: int = _target(b, pos, 1e9)
					if next >= 0:
						_stand = pos.move_toward(Vector2(b.where[next].x, b.where[next].z), 2.0)
						_phase = "edge"
		"edge":
			doing = "Climbing the rubble"
			steer(_stand, 1.2, dt)
			_fold(dt)
			_wait += dt
			if pos.distance_to(_stand) < 0.5 or _wait > 3.0:
				_wait = 0.0
				_phase = ""
		"wind":
			doing = "Pulling it down"
			_brake(dt)
			if arm(_slew_to(_spot), clampf(pos.distance_to(_spot) - 0.3, Defs.REACH_NEAR, Defs.REACH_FAR), clampf(_high - y + 1.9, 0.8, Defs.REACH_UP), OPEN + 0.3, dt):
				_phase = "strike"
		"strike":
			if arm(_slew_to(_spot), clampf(pos.distance_to(_spot) - 1.0, Defs.REACH_NEAR - 0.5, Defs.REACH_FAR), clampf(_high - y + 0.5, 0.5, Defs.REACH_UP), OPEN - 1.0, dt, 1.5):
				strikes += 1
				b.lean = (_spot - pos).normalized()
				b.hit(Vector3(_spot.x, _high, _spot.y), 1.15, 1.35)
				site.tell("strike", self, Vector3(_spot.x, _high, _spot.y))
				_phase = "pull"
		"pull":
			if arm(slew, clampf(reach - 0.8, Defs.REACH_NEAR - 0.6, Defs.REACH_FAR), lift, SHUT + 0.6, dt, 0.9):
				_phase = ""
				_look = 0.0


## The piece to go for next: within `far` of a place, highest first, nearest next.
func _target(b, from: Vector2, far: float) -> int:
	var best := -1
	var least := 1e9
	for i in b.pieces.size():
		if b.state[i] != b.STANDING or b.pieces[i].k in ["base", "loose"]:
			continue
		var p: Vector3 = b.where[i]
		if p.y > (b.LOW if b.pieces[i].k == "stack" else TALL):
			continue
		var d := Vector2(p.x - from.x, p.z - from.y).length()
		if d > far or d < 2.6:
			continue
		var cost: float = d - (13.0 if b.pieces[i].k == "stack" else p.y * 1.7)      # a chimney first, never reached past
		if cost < least:
			least = cost
			best = i
	if best < 0 and far > 100.0:
		for i in b.pieces.size():
			if b.state[i] == b.STANDING and b.pieces[i].k != "base":
				return i
	return best


func _aim(b, i: int) -> void:
	_spot = Vector2(b.where[i].x, b.where[i].z)
	_high = b.where[i].y


## A place to work from: clear of the walls, square to them.
func _beside(b, i: int) -> Vector2:
	var p := Vector2(b.where[i].x, b.where[i].z)
	var best := Vector2.INF
	var least := 1e9
	for k in 24:
		for off: float in [6.8, 7.8]:
			var q := p + Vector2.RIGHT.rotated(k * TAU / 24.0) * off
			if not site.nav.open(q, true) or not site.ground.inside(q.x, q.y, 3.0):
				continue
			# Never right under what's still up.
			var cover := 99.0
			for j in b.pieces.size():
				if b.state[j] == b.STANDING and b.pieces[j].k == "wall":
					cover = minf(cover, Vector2(b.where[j].x - q.x, b.where[j].z - q.y).length())
			if cover < 4.6:
				continue
			var cost: float = q.distance_to(pos) + absf(off - 6.8) + site.ground.loose(q.x, q.y) * 3.0
			if cost < least:
				least = cost
				best = q
	if best != Vector2.INF:
		return best
	return site.nav.nearest(p + (pos - p).normalized() * 6.8, true)
