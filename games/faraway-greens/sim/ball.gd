extends RefCounted
## One ball on one hole, stepped Defs.TICK at a time. Everything that happens to it on
## the way is added to `events` for the view and the sounds: [name, where, how hard].
## The bot and the tests run the same code with no graphics.

const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Levels := preload("res://sim/levels.gd")
const Toys := preload("res://sim/toys.gd")

enum { RESTING, MOVING, HOLED, WET, LOST, LOADED }

const R := Defs.BALL_R
const STOP_SPEED := 0.35
const RAIL_R := 0.5
const RAIL_BOUNCE := 0.62
const CUP_SPEED := 9.0          # faster than this, it skips over the hole
const CUP_PULL := 5.0
const TOO_LONG := 45.0          # seconds; nothing should roll this long

var course: Course
var hole := 0
var level := Levels.EASY        # set before setup(): the wind and the ground follow it
var turf: Dictionary = Defs.GROUND
var toys: Array = []
var cup := Vector3.ZERO
var wind := Vector3.ZERO
var pos := Vector3.ZERO
var vel := Vector3.ZERO
var state := RESTING
var grounded := true
## Hole time: the sails and the cart follow it, so it runs while the player aims too.
var clock := 0.0
var flight := 0.0               # seconds since the shot
var events: Array = []
var curve := Vector3.ZERO       # the sideways push of a missed accuracy click
var grip := 1.0                 # how much forward speed this club's landings keep
var flew := false               # has it left the ground since the shot?

var _still := 0.0
var _hopping := false           # on its way up from a bounce: the ground lets go of it
var _loaded_for := 0.0
var _cannon := {}
var _rails: Array = []          # [a, b, middle, reach] for each piece of rail
var _drum_rest := 0.0


func setup(course_: Course, hole_: int, with_toys := true) -> void:
	course = course_
	hole = hole_
	cup = course.cup(hole)
	pos = course.tee(hole)
	vel = Vector3.ZERO
	state = RESTING
	turf = Levels.ground(level, course.holes[hole].get("holds", false))
	wind = _hole_wind()
	toys = course.toys(hole) if with_toys else []
	_rails = []
	for line: Array in course.rails(hole):
		for i in line.size() - 1:
			var a := Vector3(line[i][0], line[i][1], line[i][2])
			var b := Vector3(line[i + 1][0], line[i + 1][1], line[i + 1][2])
			_rails.append([a, b, (a + b) / 2.0, a.distance_to(b) / 2.0 + 1.5])


func _hole_wind() -> Vector3:
	var w: Array = course.holes[hole].wind
	return Vector3(w[0], 0, w[1]) * float(Levels.LEVELS[level].wind)


func place(at: Vector3) -> void:
	pos = course.on_ground(at.x, at.z, R)
	# On a bridge or a ramp, the ground is the deck.
	for toy: Dictionary in toys:
		for box: Dictionary in toy.boxes:
			var local: Vector3 = (box.at as Transform3D).affine_inverse() * at
			var h: Vector3 = box.half
			if absf(local.x) < h.x and absf(local.z) < h.z and local.y > 0.0 and local.y < h.y + R + 0.5:
				pos.y = maxf(pos.y, at.y)
	vel = Vector3.ZERO
	state = RESTING


## What it's sitting on: a bridge's deck, or the ground.
func lie() -> int:
	return Defs.STONE if Toys.deck(toys, pos.x, pos.z, pos.y) > course.height(pos.x, pos.z) else course.ground(pos.x, pos.z)


func strike(velocity: Vector3, side_push := Vector3.ZERO, club_grip := 1.0) -> void:
	vel = velocity
	curve = side_push
	grip = club_grip
	state = MOVING
	grounded = velocity.y < 0.5
	flew = false
	flight = 0.0
	_hopping = false
	wind = _hole_wind()       # a cannon shot turned it off; the next swing has it back
	_still = 0.0


func is_done() -> bool:
	return state != MOVING and state != LOADED


func step(dt := Defs.TICK) -> void:
	clock += dt
	_drum_rest = maxf(0.0, _drum_rest - dt)
	for toy: Dictionary in toys:
		if not toy.moving.is_empty():
			Toys.pose(toy, clock)
	if state == LOADED:
		_loaded_for -= dt
		if _loaded_for <= 0.0:
			pos = _cannon.muzzle
			strike(_cannon.launch, Vector3.ZERO, 0.45)
			wind = Vector3.ZERO     # the cannon allows for it
			events.append(["fire", pos, 1.0, _cannon.kind])
		return
	if state != MOVING:
		return
	flight += dt
	vel.y -= course.gravity * dt
	if not grounded:
		flew = true
		vel += (wind + curve) * dt
	_zones(dt)
	if state != MOVING:
		return
	pos += vel * dt
	grounded = false
	_boxes()
	_rail_hits()
	_tree_hits()
	_land(dt)
	_endings(dt)


func _land(dt: float) -> void:
	var h := course.height(pos.x, pos.z)
	if pos.y - h > R + 0.6:
		return
	var up := course.normal(pos.x, pos.z)
	var gap := (pos.y - h) * up.y - R
	if gap > 0.02:
		return
	pos += up * -gap if gap < 0.0 else Vector3.ZERO
	_touch(up, course.ground(pos.x, pos.z), dt)


## The ball is against something solid facing `up`: bounce if it came in hard, else roll.
func _touch(up: Vector3, ground: int, dt: float) -> void:
	var g: Dictionary = turf[ground]
	var into := vel.dot(up)
	var along := vel - up * into
	if _hopping and into > 0.0:
		return
	_hopping = into < -maxf(1.2, course.gravity * 0.16)
	if _hopping:
		var bounce := float(g.bounce)
		var keep := float(g.keep)
		var bite := Defs.BITE
		if g.has("soft"):
			var hard := clampf((-into - Defs.HARD_FROM) / (Defs.HARD_AT - Defs.HARD_FROM), 0.0, 1.0)
			bounce = lerpf(bounce, g.soft[0], hard)
			keep = lerpf(keep, g.soft[1], hard)
			bite = Defs.TURF_BITE
		vel = along * lerpf(1.0, keep * grip, clampf(-into / bite, 0.0, 1.0)) - up * into * bounce
		events.append(["land", pos, -into, ground])
		curve = Vector3.ZERO
		return
	grounded = true
	var speed := along.length()
	var slow := float(g.roll) * dt
	vel = along * (maxf(0.0, speed - slow) / speed) if speed > 0.001 else Vector3.ZERO


func _boxes() -> void:
	for toy: Dictionary in toys:
		if absf(pos.x - toy.pos.x) > 50.0 or absf(pos.z - toy.pos.z) > 50.0:
			continue
		for box: Dictionary in toy.boxes:
			_box_hit(box, Vector3.ZERO, "knock")
		for i: int in toy.moving.size():
			_box_hit(toy.moving[i], _box_speed(toy, i), "swat")


## How fast a moving block is going where the ball is.
func _box_speed(toy: Dictionary, i: int) -> Vector3:
	if toy.kind == "windmill":
		var hub: Vector3 = toy.frame * Vector3(-Toys.MILL_FRONT, Toys.MILL_HUB, 0)
		return (toy.dir as Vector3).cross(pos - hub) * Toys.MILL_SPIN
	return (Toys.sweep(toy, clock + 0.02).origin - (toy.moving[i].at as Transform3D).origin) / 0.02


func _box_hit(box: Dictionary, speed: Vector3, sound: String) -> void:
	var at: Transform3D = box.at
	var half: Vector3 = box.half
	var local := at.basis.transposed() * (pos - at.origin)
	var near := local.clamp(-half, half)
	var off := local - near
	var d := off.length()
	if d > R:
		return
	var up: Vector3
	if d > 0.0001:
		up = off / d
	else:
		# Its middle is inside: leave by the nearest face.
		var depth := half - local.abs()
		var axis := depth.min_axis_index()
		up = Vector3.ZERO
		up[axis] = signf(local[axis]) if local[axis] != 0.0 else 1.0
		d = -depth[axis]
	var out := at.basis * up
	pos += out * (R - d)
	var rel := vel - speed
	var into := rel.dot(out)
	if out.y > 0.7:
		vel = rel
		if box.get("smooth", false) and into < 0.0 and into > -0.45 * rel.length():
			vel = (rel - out * into).normalized() * rel.length()     # it rides up a ramp's foot
		_touch(out, int(box.ground), Defs.TICK)
		vel += speed
	elif into < 0.0:
		vel = rel - out * into * 1.6 + speed
		if into < -0.8:
			events.append([sound, pos, -into])


func _rail_hits() -> void:
	for r: Array in _rails:
		var mid: Vector3 = r[2]
		if absf(pos.x - mid.x) > r[3] or absf(pos.z - mid.z) > r[3] or absf(pos.y - mid.y) > 3.0:
			continue
		var near := Geometry3D.get_closest_point_to_segment(pos, r[0], r[1])
		var off := pos - near
		var d := off.length()
		if d >= R + RAIL_R or d < 0.001:
			continue
		var out := off / d
		# A rolling ball meets a rail like a wall, never a kicker.
		if grounded or out.y < 0.75:
			out = Vector3(out.x, 0, out.z).normalized() if Vector2(out.x, out.z).length() > 0.05 else out
		pos += out * (R + RAIL_R - d)
		var into := vel.dot(out)
		if into < 0.0:
			vel -= out * into * (1.0 + RAIL_BOUNCE)
			if into < -0.6:
				events.append(["rail", pos, -into])


func _tree_hits() -> void:
	for s: PackedFloat32Array in course.solids_near(pos.x, pos.z):
		var up := pos.y - s[1]
		if s[5] <= 0.0:
			_ball_hit(Vector3(s[0], s[1] + s[3] * 0.2, s[2]), s[3])
		elif up < -1.0 or up > s[5]:
			continue
		elif s[4] <= 0.0 or up < s[5] * 0.28:
			_post_hit(s, s[3])
		elif Vector2(pos.x - s[0], pos.z - s[2]).length() < s[4] * (1.15 - up / s[5]) and vel.length() > 7.0:
			vel *= 0.3                  # leaves: it drops through
			events.append(["leaves", pos, 5.0])


func _post_hit(s: PackedFloat32Array, radius: float) -> void:
	var off := Vector3(pos.x - s[0], 0, pos.z - s[2])
	_push_out(off, radius)


func _ball_hit(centre: Vector3, radius: float) -> void:
	_push_out(pos - centre, radius)


func _push_out(off: Vector3, radius: float) -> void:
	var d := off.length()
	if d >= radius + R or d < 0.001:
		return
	var out := off / d
	pos += out * (radius + R - d)
	var into := vel.dot(out)
	if into < 0.0:
		vel -= out * into * 1.45
		if into < -0.8:
			events.append(["knock", pos, -into])


func _zones(dt: float) -> void:
	for toy: Dictionary in toys:
		var off: Vector3 = pos - toy.pos
		var flat := Vector2(off.x, off.z).length()
		match toy.kind:
			"drum":
				if flat < Toys.DRUM_R and off.y < Toys.DRUM_TOP + R and off.y > -1.0 and _drum_rest <= 0.0:
					if off.y > Toys.DRUM_TOP - 1.2 and vel.y < 0.0:
						pos.y = toy.pos.y + Toys.DRUM_TOP + R
						vel.y = maxf(-vel.y * 0.9, Toys.DRUM_KICK)
						_drum_rest = 0.2
						events.append(["drum", pos, vel.y])
					elif vel.dot(Vector3(off.x, 0, off.z)) < 0.0:
						var out := Vector3(off.x, 0, off.z).normalized()
						vel -= out * vel.dot(out) * 1.5
						events.append(["knock", pos, 4.0])
			"cannon":
				if flat < Toys.CANNON_R and off.y < 3.0 and off.y > -1.0:
					state = LOADED
					_cannon = toy
					_loaded_for = Toys.CANNON_WAIT
					vel = Vector3.ZERO
					pos = toy.pos + Vector3(0, 1.2, 0)
					events.append(["load", pos, 1.0, "cannon"])
					return
			"geyser":                    # it sits in the vent until the next eruption
				if vel.y < 1.0 and flat < Toys.VENT_R and off.y < (3.0 if Toys.quiet_for(toy, clock) > 0.0 else 9.0) and off.y > -1.5:
					state = LOADED
					_cannon = toy
					_loaded_for = maxf(0.12, Toys.quiet_for(toy, clock))
					vel = Vector3.ZERO
					pos = Vector3(toy.pos.x, minf(pos.y, toy.pos.y + 0.6), toy.pos.z)
					events.append(["load", pos, 1.0, "geyser"])
					return
			"boost":
				var ahead := off.dot(toy.dir)
				var side := off.dot((toy.dir as Vector3).cross(Vector3.UP))
				if absf(ahead) < Toys.BOOST_HALF.x and absf(side) < Toys.BOOST_HALF.y and off.y < 1.6:
					var want := float(toy.speed)
					if vel.dot(toy.dir) < want - 0.5:
						if vel.dot(toy.dir) < want * 0.7:
							events.append(["boost", pos, want])
						vel = vel.move_toward((toy.dir as Vector3) * want + Vector3(0, vel.y, 0), 90.0 * dt)
			"devil":
				if not grounded:
					vel += Toys.devil_pull(toy, pos, course.gravity) * dt


func _endings(dt: float) -> void:
	var off := Vector2(pos.x - cup.x, pos.z - cup.z)
	var d := off.length()
	if d < 3.0 and pos.y - cup.y < 1.4 and pos.y - cup.y > -1.0:
		var speed := Vector2(vel.x, vel.z).length()
		if d < Defs.CUP_R and speed < CUP_SPEED:
			state = HOLED
			events.append(["cup", cup, speed])
			vel = Vector3.ZERO
			return
		if grounded and speed < 4.0 and d < 2.2:   # the lip leans in: near enough is good enough
			vel += Vector3(-off.x, 0, -off.y) / maxf(d, 0.1) * CUP_PULL * dt
	if course.is_wet(pos.x, pos.z) and pos.y < course.surface(pos.x, pos.z):
		state = WET
		events.append(["splash", Vector3(pos.x, course.surface(pos.x, pos.z), pos.z), vel.length(), course.wet_kind(pos.x, pos.z)])
		vel = Vector3.ZERO
		return
	if not course.inside(pos.x, pos.z) or flight > TOO_LONG:
		state = LOST
		events.append(["lost", pos, 1.0])
		return
	if grounded and vel.length() < STOP_SPEED:
		_still += dt
		if _still > 0.25:
			state = LOST if course.distance_to_play(pos.x, pos.z, hole) > Defs.LOST_DISTANCE else RESTING
			vel = Vector3.ZERO
			events.append(["lost" if state == LOST else "stop", pos, 1.0])
	else:
		_still = 0.0
