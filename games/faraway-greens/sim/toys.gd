extends RefCounted
## The big toys (a hole's "features"): what each is made of as far as a ball can tell.
## A toy is a Dictionary with its kind, place and settings, plus
##   boxes: [{at: Transform3D, half: Vector3, ground: int}]  solid blocks (smooth: a ball rides up it)
##   moving: like boxes, but worked out again each tick by pose()
## Zones (the drum, the cannon's mouth, the boost strip, the dust devil) act on the ball in
## ball.gd. The models in assets/models are built to these same sizes.

const Defs := preload("res://sim/defs.gd")

const MILL_SPIN := 0.62          # radians a second
const MILL_ARM := 9.6
const MILL_HUB := 9.9            # above the ground: low enough that a sail stops a rolling ball
const MILL_FRONT := 6.4          # how far the sails stand in front of the tower's middle
const MILL_GATE := 2.7           # half the tunnel's width
const DRUM_R := 6.2
const DRUM_TOP := 2.2            # above the water
const DRUM_KICK := 15.0
const CANNON_R := 2.7
const CANNON_WAIT := 1.4
const CANNON_LOFT := 44.0
const BOOST_HALF := Vector2(4.5, 2.6)
const ARCH_REACH := 23.0         # half the way across, to the middle of a leg
const ARCH_TOP := 38.0
const ARCH_DEEP := 4.6
const VENT_R := 3.6
const VENT_LOFT := 58.0
const ERUPT := 2.4               # how long each eruption lasts
const GATE_HALF := 4.6           # half the doorway
const GATE_TOP := 10.0
const RIBS := 6                  # pairs of ribs, RIB_GAP apart along the way
const RIB_GAP := 6.2
const RIB_WIDE := 7.6
const RIB_TALL := 11.0
const WRECK_GAP := 7.0           # half the break in the hull
const CABIN := Vector3(1.9, 2.0, 2.7)
const CABIN_UP := 2.7            # the middle of the cabin, over the ground
const RAMP_LENGTH := 13.0
const RAMP_RISE := 3.6


static func build(course: RefCounted, features: Array) -> Array:
	var out := []
	for f: Dictionary in features:
		var x := float(f.at[0])
		var z := float(f.at[1])
		var toy := f.duplicate(true)
		var y := float(f.get("y", course.height(x, z)))
		if f.kind == "drum":
			y = course.water
		toy.pos = Vector3(x, y, z)
		toy.dir = Defs.heading(float(f.get("yaw", 0.0)))
		# Model space: +x forward, +y up, +z to the right.
		toy.frame = Transform3D(Basis(toy.dir, Vector3.UP, toy.dir.cross(Vector3.UP)), toy.pos)
		toy.boxes = []
		toy.moving = []
		match f.kind:
			"windmill": _windmill(toy)
			"bridge": _bridge(toy)
			"cannon": _cannon(toy, course)
			"ramp": _ramp(toy)
			"lighthouse": _box(toy, Vector3(0, 9, 0), Vector3(2.6, 9, 2.6))
			"arch": _arch(toy)
			"geyser": _throw(toy, course, VENT_LOFT, 1.5, 0.5)
			"gate": _gate(toy)
			"ribs": _ribs(toy)
			"wreck": _wreck(toy)
			"gondola": toy.moving = [{"at": Transform3D(), "half": CABIN, "ground": Defs.STONE}]
			"cart": toy.moving = [{"at": Transform3D(), "half": Vector3(3.4, 1.9, 2.2), "ground": Defs.STONE}]
		pose(toy, 0.0)
		out.append(toy)
	return out


static func _box(toy: Dictionary, at: Vector3, half: Vector3, turn := Basis(), ground := Defs.STONE) -> void:
	toy.boxes.append({"at": toy.frame * Transform3D(turn, at), "half": half, "ground": ground})


## A tower astride the fairway: two legs, the rooms above, and four sails sweeping
## across the front of the tunnel.
static func _windmill(toy: Dictionary) -> void:
	var leg := (5.6 - MILL_GATE) / 2.0
	for side: float in [-1.0, 1.0]:
		_box(toy, Vector3(0, 2.6, side * (MILL_GATE + leg)), Vector3(4.6, 2.6, leg))
	_box(toy, Vector3(0, 10.0, 0), Vector3(4.2, 4.8, 4.6))
	for i in 4:
		toy.moving.append({"at": Transform3D(), "half": Vector3(0.25, MILL_ARM / 2.0 - 0.6, 1.15), "ground": Defs.STONE})


static func _bridge(toy: Dictionary) -> void:
	var reach := float(toy.length) / 2.0
	_box(toy, Vector3(0, -0.35, 0), Vector3(reach, 0.4, 4.2), Basis(), Defs.STONE)
	for side: float in [-1.0, 1.0]:
		_box(toy, Vector3(0, 0.6, side * 4.3), Vector3(reach, 0.6, 0.22))


## The cannon swallows the ball, turns to its target and fires it there.
static func _cannon(toy: Dictionary, course: RefCounted) -> void:
	_throw(toy, course, CANNON_LOFT, 4.0, 3.0)


## Works out the flight from here to the toy's target, for whatever does the throwing.
static func _throw(toy: Dictionary, course: RefCounted, degrees: float, up: float, out: float) -> void:
	var to: Vector3 = course.on_ground(float(toy.to[0]), float(toy.to[1]))
	var from: Vector3 = toy.pos + Vector3(0, up, 0)
	var flat := Vector3(to.x - from.x, 0, to.z - from.z)
	var loft := deg_to_rad(degrees)
	var d := flat.length()
	var speed := sqrt(course.gravity * d * d / (2.0 * cos(loft) ** 2 * (d * tan(loft) - (to.y - from.y))))
	toy.aim = flat.normalized()
	toy.muzzle = from + (toy.aim * cos(loft) + Vector3.UP * sin(loft)) * out
	toy.launch = (toy.aim * cos(loft) + Vector3.UP * sin(loft)) * speed


## Seconds until a geyser blows; 0 while it's blowing. It keeps time from the start of the hole.
static func quiet_for(toy: Dictionary, t: float) -> float:
	var at := fmod(t, float(toy.period))
	return 0.0 if at < ERUPT * 0.5 else float(toy.period) - at


## A ruined gateway across the fairway: two piers and the lintel over them.
static func _gate(toy: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		_box(toy, Vector3(0, 6.0, side * (GATE_HALF + 2.6)), Vector3(2.6, 7.0, 2.6))
	_box(toy, Vector3(0, GATE_TOP + 1.7, 0), Vector3(2.8, 1.7, GATE_HALF + 6.4))


## Something enormous died here. The way runs down the inside of its ribs.
static func _ribs(toy: Dictionary) -> void:
	for k in RIBS:
		for i in 6:
			var a := rib_at(k, i / 6.0)
			var b := rib_at(k, (i + 1) / 6.0)
			var along := b - a
			_box(toy, (a + b) / 2.0, Vector3(0.6, along.length() / 2.0 + 0.2, 0.6), Basis(Vector3(1, 0, 0), atan2(along.z, along.y)))


## Rib k's middle line, from the sand on one side (0) over the backbone to the other (1).
static func rib_at(k: int, t: float) -> Vector3:
	var grow := 1.0 - 0.09 * absf(k - 2.0)
	return Vector3((k - (RIBS - 1) / 2.0) * RIB_GAP, sin(t * PI) ** 0.75 * RIB_TALL * grow - 0.4, cos(t * PI) * RIB_WIDE * grow)


## A ship broken in two, lying across the way: you go through the break.
static func _wreck(toy: Dictionary) -> void:
	for side: float in [-1.0, 1.0]:
		_box(toy, Vector3(0, 4.0, side * (WRECK_GAP + 13.0)), Vector3(5.2, 5.4, 13.0))


static func _ramp(toy: Dictionary) -> void:
	var tilt := atan2(RAMP_RISE, RAMP_LENGTH)
	var long := sqrt(RAMP_LENGTH ** 2 + RAMP_RISE ** 2) / 2.0
	_box(toy, Vector3(0, RAMP_RISE / 2.0 - 0.4, 0), Vector3(long, 0.4, 4.4), Basis(Vector3(0, 0, 1), tilt), Defs.STONE)
	toy.boxes[0].smooth = true


## The top of a bridge or ramp at x, z, for something at height `from_y` (you can't land on
## a deck you're under). -INF where there isn't one.
static func deck(toys: Array, x: float, z: float, from_y: float) -> float:
	for toy: Dictionary in toys:
		if toy.kind != "bridge" and toy.kind != "ramp":
			continue
		var box: Dictionary = toy.boxes[0]
		var at: Transform3D = box.at
		var half: Vector3 = box.half
		var top := at * Vector3(0, half.y, 0)
		var up := at.basis.y
		var y := top.y - ((x - top.x) * up.x + (z - top.z) * up.z) / up.y
		var local := at.affine_inverse() * Vector3(x, y, z)
		if absf(local.x) <= half.x and absf(local.z) <= half.z and from_y > y - 0.6:
			return y
	return -INF


## A natural arch astride the way: a chain of blocks along its curve, and two feet.
static func _arch(toy: Dictionary) -> void:
	var parts := 14
	for i in parts:
		var a := arch_at(float(i) / parts)
		var b := arch_at(float(i + 1) / parts)
		var along := b - a
		var turn := Basis(Vector3(1, 0, 0), atan2(along.z, along.y))
		var t := (i + 0.5) / parts
		_box(toy, (a + b) / 2.0, Vector3(ARCH_DEEP, along.length() / 2.0 + 0.5, arch_thick(t)), turn)
	for side: float in [-1.0, 1.0]:
		_box(toy, Vector3(0, -5.0, side * ARCH_REACH), Vector3(ARCH_DEEP + 0.5, 6.0, arch_thick(0.0) + 0.5))


## The middle of the stone, from one foot (0) over the top to the other (1).
static func arch_at(t: float) -> Vector3:
	return Vector3(0, sin(t * PI) ** 0.8 * ARCH_TOP, cos(t * PI) * ARCH_REACH)


static func arch_thick(t: float) -> float:
	return lerpf(6.4, 4.2, sin(t * PI))


## The dust devil's tug on a ball at `at`. It bends a flight; it never holds a ball up.
static func devil_pull(toy: Dictionary, at: Vector3, gravity: float) -> Vector3:
	var to: Vector3 = toy.pos - at
	var d := to.length()
	if d >= float(toy.radius):
		return Vector3.ZERO
	var pull := to / maxf(d, 1.0) * float(toy.pull) * (1.0 - d / float(toy.radius)) * 2.0
	pull.y = minf(pull.y, gravity * 0.45)
	return pull


## Puts the moving parts where they are at time t.
static func pose(toy: Dictionary, t: float) -> void:
	match toy.kind:
		"windmill":
			for i in 4:
				var turn := Basis(Vector3(1, 0, 0), mill_angle(t) + i * PI / 2.0)
				var hub := Vector3(-MILL_FRONT, MILL_HUB, 0)
				toy.moving[i].at = toy.frame * Transform3D(turn, hub + turn * Vector3(0, MILL_ARM / 2.0 + 0.6, 0))
		"cart", "gondola":
			toy.moving[0].at = sweep(toy, t)


static func mill_angle(t: float) -> float:
	return t * MILL_SPIN


## Where a toy that goes to and fro is now.
static func sweep(toy: Dictionary, t: float) -> Transform3D:
	return gondola_at(toy, t) if toy.kind == "gondola" else cart_at(toy, t)


## The cable car: steady across the ridge, with a pause at each end.
static func gondola_at(toy: Dictionary, t: float) -> Transform3D:
	var swing := clampf(sin(t * TAU / float(toy.period)) * 1.12, -1.0, 1.0)
	return toy.frame * Transform3D(Basis(), Vector3(0, CABIN_UP, swing * float(toy.span)))


## The mine cart rolls across the fairway and back, slowing as it turns round.
static func cart_at(toy: Dictionary, t: float) -> Transform3D:
	var swing := sin(t * TAU / float(toy.period))
	return toy.frame * Transform3D(Basis(Vector3.UP, PI / 2.0), Vector3(0, 1.9, swing * float(toy.span)))
