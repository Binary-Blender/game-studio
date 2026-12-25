extends Node
## Turns clicks into orders. Whatever is under the mouse is named before you click it, for the
## machine you've chosen; the same orders are on buttons (hud.gd calls arm() and quick()).

const Building := preload("res://sim/building.gd")
const Ground := preload("res://sim/ground.gd")

const WRECKERS := "Send the excavator or the bulldozer to bring it down"

signal chose(index: int)
signal ordered(text: String)

var play
var chosen := -1
## "" lets the click decide; otherwise the next click on the ground is this order.
var armed := ""
## What a click would do now: {text, do: Callable, ok}
var offer := {}

var _from := Vector2.INF         # the start of a push
var _spot := Vector2.INF
var _mat: ShaderMaterial


func setup(play_) -> void:
	play = play_
	_mat = play.world.land.mat


func machine():
	return play.site.machines[chosen] if chosen >= 0 else null


func choose(i: int) -> void:
	chosen = i
	disarm()
	chose.emit(i)


func disarm() -> void:
	armed = ""
	_from = Vector2.INF


func arm(what: String) -> void:
	_from = Vector2.INF
	armed = "" if armed == what else what


# --- what's under the mouse -------------------------------------------------------------------------

func pick(at: Vector2) -> Dictionary:
	var cam: Camera3D = play.world.rig
	var from := cam.project_ray_origin(at)
	var dir := cam.project_ray_normal(at)
	var out := {}
	var best := 1e9
	for i in play.world.crew.size():
		var v: Node3D = play.world.crew[i]
		var inv := v.global_transform.affine_inverse()
		var hit = (v.box() as AABB).intersects_ray(inv * from, inv.basis * dir)
		if hit != null and from.distance_to(v.global_transform * hit) < best:
			best = from.distance_to(v.global_transform * hit)
			out = {"machine": i}
	var ground := _ground(from, dir)
	for bi in play.site.buildings.size():
		var b: Building = play.site.buildings[bi]
		if b.gone():
			continue
		for i in b.pieces.size():
			if b.state[i] != Building.STANDING or b.pieces[i].k == "base":
				continue
			var hit = AABB(b.where[i] - b.reach[i], b.reach[i] * 2.0).intersects_ray(from, dir)
			if hit != null and from.distance_to(hit) < best:
				best = from.distance_to(hit)
				out = {"building": bi, "at": Vector2(hit.x, hit.z)}
	if ground != Vector3.INF and from.distance_to(ground) < best - 0.5:
		return {"at": Vector2(ground.x, ground.z)}
	return out


func _ground(from: Vector3, dir: Vector3) -> Vector3:
	if dir.y > -0.02:
		return Vector3.INF
	var g: Ground = play.site.ground
	var t := maxf((from.y - 9.0) / -dir.y, 0.0)
	for k in 700:
		var p := from + dir * t
		if p.y < -4.0:
			return Vector3.INF
		var h := g.height(p.x, p.z)
		if p.y <= h:
			return p if Ground.inside(p.x, p.z, 2.0) else Vector3.INF
		t += clampf((p.y - h) * 0.6, 0.06, 3.0)
	return Vector3.INF


## Is this where the crew is building: on, or just behind, the gap in the levee, or on the new road?
func _at_goal(p: Vector2) -> bool:
	var l = play.site.levee
	if l == null:
		return play.site.goal.near(p)
	return p.x > l.x0 - 4.0 and p.x < l.x1 + 4.0 and p.y > l.z - 6.0 and p.y < l.toe() + 5.0


## Works out the offer for this spot on the screen. Call when the mouse moves or things change.
func look(at: Vector2) -> Dictionary:
	offer = {}
	_spot = Vector2.INF
	var hit := pick(at)
	play.world.pieces.highlight(-1)
	var m = machine()
	if hit.has("machine") and armed == "":
		var i: int = hit.machine
		if i != chosen and m != null and m.kind == "truck" and gives(play.site.machines[i]) not in ["", m.source]:
			offer = {"text": "Load at the %s" % play.site.machines[i].title.to_lower(), "do": load_at.bind(gives(play.site.machines[i])), "machine": i}
		elif i != chosen:
			offer = {"text": play.site.machines[i].title, "do": func() -> void: choose(i), "machine": i}
		return offer
	if m == null or not hit.has("at"):
		return offer
	var p: Vector2 = hit.at
	_spot = p
	match m.kind:
		"excavator": _excavator(hit, p)
		"truck": _truck(m, hit, p)
		"dozer": _dozer(hit, p)
		"crusher":
			if hit.has("building"):
				offer = {"text": WRECKERS}
			else:
				_offer_move(p)
	return offer


## What a truck calls this machine as a place to load, or "" if trucks have no choice of it.
func gives(m) -> String:
	if play.site.crusher() == null:
		return ""
	return {"excavator": "digger", "crusher": "crusher"}.get(m.kind, "")


## The chosen truck gets its loads somewhere else from now on.
func load_at(from: String) -> void:
	var m = machine()
	_give("Loading at the crusher" if from == "crusher" else "Loading at the excavator", play.site.order_source.bind(m, from))


func _excavator(hit: Dictionary, p: Vector2) -> void:
	var s = play.site
	if hit.has("building") and armed in ["", "wreck"]:
		var b: int = hit.building
		play.world.pieces.highlight(b)
		offer = {"text": "Pull the %s down" % str(s.buildings[b].name).to_lower(), "do": func() -> void: _give("Pulling it down", s.order_wreck.bind(b, p))}
	elif armed == "wreck":
		offer = {"text": "Point at a building"}
	elif armed == "move":
		_offer_move(p)
	elif s.ground.volume(p.x, p.y, 3.0).length() > 1.5:
		offer = {"text": "Dig here and load the trucks", "ring": 9.0, "do": func() -> void: _give("Digging", s.order_dig.bind(p))}
	elif armed == "dig":
		offer = {"text": "Nothing loose to dig here"}
	else:
		_offer_move(p)


func _truck(m, hit: Dictionary, p: Vector2) -> void:
	var s = play.site
	if armed == "move":
		_offer_move(p)
	elif _at_goal(p):
		offer = {"text": "Haul loads to the %s" % s.goal.id, "do": func() -> void: _give("Hauling to the %s" % s.goal.id, s.order_haul.bind(m, s.goal.id))}
	elif hit.has("building"):
		offer = {"text": WRECKERS}
	else:
		offer = {"text": "Haul loads to here", "ring": 3.0, "do": func() -> void: _give("Hauling", s.order_haul.bind(m, p))}


func _dozer(hit: Dictionary, p: Vector2) -> void:
	var s = play.site
	if armed == "move":
		_offer_move(p)
	elif hit.has("building") and armed in ["", "wreck"] and _from == Vector2.INF:
		var b: int = hit.building
		play.world.pieces.highlight(b)
		offer = {"text": "Knock the %s down" % str(s.buildings[b].name).to_lower(), "do": func() -> void: _give("Knocking it down", s.order_wreck.bind(b, p, machine()))}
	elif _from != Vector2.INF:
		var from := _from
		if from.distance_to(p) < 3.0:
			offer = {"text": "Now click where to push it"}
		else:
			offer = {"text": "Push it to here", "do": func() -> void: _give("Pushing", s.order_push.bind(from, p))}
	elif _at_goal(p) and armed == "":
		offer = {"text": "Build up the levee" if s.levee != null else "Build the road", "do": func() -> void: _give("Building the %s" % s.goal.id, s.order_build)}
	elif armed == "wreck":
		offer = {"text": "Point at a building"}
	else:
		offer = {"text": "Push from here...", "ring": 1.9, "do": func() -> void: _from = p}


func _offer_move(p: Vector2) -> void:
	var m = machine()
	offer = {"text": "Drive here", "ring": 1.6, "do": func() -> void: _give("On the way", play.site.order_move.bind(m, p))}


func _give(text: String, order: Callable) -> void:
	order.call()
	disarm()
	ordered.emit(text)


## A click on the site. True if it did something.
func click(at: Vector2) -> bool:
	look(at)
	if offer.has("do"):
		offer.do.call()
		return true
	return false


## An order straight from a button, with nowhere to point at.
func quick(what: String) -> void:
	var m = machine()
	if m == null:
		return
	var s = play.site
	match what:
		"levee", "road":
			_give(("Hauling to the %s" if m.kind == "truck" else "Building the %s") % what, s.order_haul.bind(m, what) if m.kind == "truck" else s.order_build)
		"crush":
			_give("Crushing", s.order_crush)
		"source":
			load_at("digger" if m.source == "crusher" else "crusher")
		"stop":
			_give("Standing by", s.order_stop.bind(m))


# --- marks on the ground --------------------------------------------------------------------------------

## Every frame: rings and arrows for the offer, or for the job the chosen machine is on.
func mark() -> void:
	var m = machine()
	var under := Vector4.ZERO
	var ring := Vector4.ZERO
	var arrow := Vector4.ZERO
	var seen := 0.0
	if m != null:
		var v: Node3D = play.world.crew[chosen]
		var mid: Vector2 = m.bed() * 0.5 + m.pos * 0.5 if m.kind == "truck" else Vector2(v.position.x, v.position.z)
		under = Vector4(mid.x, mid.y, {"truck": 5.6, "crusher": 7.6}.get(m.kind, 3.6), 0.9)
		var job: Dictionary = m.job
		match job.get("do", ""):
			"dig": ring = Vector4(job.at.x, job.at.y, job.get("r", 9.0), 0.45)
			"move": ring = Vector4(job.at.x, job.at.y, 1.6, 0.6)
			"push":
				arrow = Vector4(job.from.x, job.from.y, job.to.x, job.to.y)
				seen = 0.5
			"haul":
				if job.to is Vector2:
					ring = Vector4(job.to.x, job.to.y, 3.0, 0.5)
		if offer.has("ring") and _spot != Vector2.INF:
			ring = Vector4(_spot.x, _spot.y, offer.ring, 0.9)
		if _from != Vector2.INF:
			var to := _spot if _spot != Vector2.INF else _from
			arrow = Vector4(_from.x, _from.y, to.x, to.y)
			seen = 0.9
	_mat.set_shader_parameter("ring2", under)
	_mat.set_shader_parameter("ring", ring)
	_mat.set_shader_parameter("arrow", arrow)
	_mat.set_shader_parameter("arrow_seen", seen)
	for i in play.world.crew.size():
		play.world.crew[i].light(0.5 if offer.get("machine", -1) == i else 0.0)
