extends "res://sim/machine.gd"
## A jaw crusher on tracks. It works beside the excavator, which drops rubble in the hopper; the
## jaw breaks it, a magnet pulls the steel out, and gravel runs up the belt into a waiting truck,
## or onto a heap if no truck comes here for its loads. It follows the excavator along.
##
## Job: {"do": "crush"}

const MOUTH := -4.3              # the hopper, along its length
const BELT := 8.3                # where the gravel falls
const HOLDS := 8.0
const RATE := 0.31               # cubic metres a second
const STEEL := 0.022             # tonnes of steel in a cubic metre of rubble
const HEAP := 2.1                # as high as the heap can stand under the belt

var hopper := 0.0
var running := false             # the jaw is turning
var pouring := false             # and gravel is coming off the belt
var made := 0.0
var steel := 0.0
## Truck under the belt or on its way there: {truck, at, yaw, enter}
var slot := {}

var _to := {}                    # where it's off to: {pos, yaw}
var _look := 0.0
var _lone := 0.0                 # seconds with nothing in the hopper


func order(job_: Dictionary) -> void:
	super(job_)
	_to = {}
	_look = 0.0
	if job.get("do", "") != "crush":
		_drop_truck()


func bulk() -> Array:
	return [pos - forward() * 4.0, pos, pos + forward() * 4.0]


func discs() -> Array:
	return [[pos, 3.0], [pos - forward() * 4.0, 3.0], [pos + forward() * 4.2, 2.6]]


func mouth() -> Vector2:
	return pos + forward() * MOUTH


func tip() -> Vector2:
	return pos + forward() * BELT


## Will it take this bucketful?
func takes(what: Vector3) -> bool:
	return job.get("do", "") == "crush" and _to.is_empty() and absf(speed) < 0.1 and hopper < HOLDS - Defs.BUCKET * 0.7 and what.y > (what.x + what.z)


func receive(what: Vector3) -> void:
	hopper += what.x + what.y + what.z


func held_load() -> float:
	return hopper


func step(dt: float) -> void:
	super(dt)
	running = false
	pouring = false
	if _to.is_empty() and absf(speed) < 0.1 and job.get("do", "") == "crush":
		_crush(dt)


func _work(dt: float) -> void:
	if job.do == "move":
		doing = "Moving"
		if go(job.at, dt, 1.5):
			job = {}
		return
	var d = site.digger()
	if not _to.is_empty():
		doing = "Moving up"
		if path.is_empty() and pos.distance_to(_to.pos) < 1.0 or go(_to.pos, dt, 0.9) or (waiting and _stuck > 5.0):
			if face(_to.yaw, dt):
				_to = {}
		return
	_brake(dt)
	_lone = 0.0 if hopper > 0.05 else _lone + dt
	doing = "Crushing"
	if _lone > 1.5:
		doing = "Waiting for rubble"
		waiting = true
	_look -= dt
	if _look > 0.0 or d == null or d.job.get("do", "") != "dig" or d.job.get("gravel", false) or d.on_the_move():
		return
	_look = 0.8
	var far := mouth().distance_to(d.pos)
	var clogged: bool = site.ground.loose(tip().x, tip().y) > 1.0 and _wanted()
	if (far > 7.9 or far < 4.3 or clogged) and hopper < 1.0:
		var next := _beside(d)
		if not next.is_empty():
			_to = next
			_drop_truck()


## Does any truck come here for its loads?
func _wanted() -> bool:
	return site.trucks().any(func(t) -> bool: return t.source == "crusher" and t.job.get("do", "") == "haul")


func _crush(dt: float) -> void:
	if hopper <= 0.0:
		return
	var at := tip()
	var truck = slot.get("truck")
	if truck != null and truck.under_bucket:
		if truck.is_brimful():
			return
	elif _wanted():
		doing = "Waiting for a truck"
		waiting = true
		return
	elif site.ground.loose(at.x, at.y) > HEAP:
		doing = "The heap's up to the belt"
		waiting = true
		return
	running = true
	pouring = true
	doing = "Crushing"
	var part := minf(RATE * dt, hopper)
	hopper -= part
	made += part
	steel += part * STEEL
	site.scrap_at(pos + forward() * 1.6 + forward().orthogonal() * 2.9, part * STEEL)
	if truck != null and truck.under_bucket:
		truck.receive(Vector3(0, 0, part))
	else:
		site.ground.add(at.x, at.y, Vector3(0, 0, part), 0.6)


## A place to stand with the hopper in the excavator's reach and the belt where trucks can get
## under it: {pos, yaw}.
func _beside(d) -> Dictionary:
	var best := {}
	var least := 1e9
	for k in 16:
		var hop: Vector2 = d.pos + Vector2.RIGHT.rotated(k * TAU / 16.0) * 6.2
		for j in 12:
			var to := j * TAU / 12.0
			var f := Defs.forward(to)
			var at := hop - f * MOUTH
			if (at - d.pos).dot(f) < 0.0:                 # its tail to the digger, not its belt
				continue
			var clear := true
			for off: float in [-5.5, -2.5, 0.5, 3.5, 6.0]:
				var q := at + f * off
				if not site.nav.open(q, true) or site.ground.loose(q.x, q.y) > 0.8 or site.near_machine(q, 4.0, self):
					clear = false
					break
			if not clear:
				continue
			var out := at + f * BELT
			if site.ground.loose(out.x, out.y) > 0.45 or not Defs.on_site(out, 8.0):
				continue
			var cost := at.distance_to(pos) + absf(wrapf(to - yaw, -PI, PI)) * 3.0
			if _under(out, f, out).is_empty():
				cost += 40.0
			# Not where it's about to dig.
			cost += site.ground.volume(hop.x, hop.y, 3.0).length() * 0.6
			if cost < least:
				least = cost
				best = {"pos": at, "yaw": to}
	return best


# --- trucks -------------------------------------------------------------------------------------

## A place under the belt for a truck, or {} if it's taken or can't be reached.
func ask_slot(truck) -> Dictionary:
	if slot.get("truck") == truck:
		return slot
	if not slot.is_empty() or not _to.is_empty() or job.get("do", "") != "crush":
		return {}
	var out := _under(tip(), forward(), truck.pos)
	if out.is_empty():
		return {}
	out.truck = truck
	slot = out
	return slot


## Trucks pull through square to the belt.
func _under(at: Vector2, f: Vector2, from: Vector2) -> Dictionary:
	if site.ground.loose(at.x, at.y) > 0.6:
		return {}
	var best := {}
	var least := 1e9
	for s: float in [1.0, -1.0]:
		var d := f.orthogonal() * s
		var enter := at - d * 9.0
		if not site.nav.open(enter, false) or not site.nav.open(at - d * 4.5, false) or not site.nav.open(at, false) or not site.nav.open(at + d * 5.0, false):
			continue
		var cost := from.distance_to(enter)
		if cost < least:
			least = cost
			best = {"at": at, "yaw": Defs.yaw_of(d), "enter": enter}
	return best


func leave_slot(truck) -> void:
	if slot.get("truck") == truck:
		slot = {}


## Nothing coming for a while: a truck with a fair load may as well go.
func giving() -> bool:
	return _lone < 1.5 and not waiting


func dry() -> bool:
	return _lone > 12.0


func _drop_truck() -> void:
	if not slot.is_empty():
		var t = slot.truck
		slot = {}
		t.loader_left()
