extends RefCounted
## Turning a club, a direction, a power and an accuracy into a ball in the air, and the
## other way round: how much power would land it there?

const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Ball := preload("res://sim/ball.gd")
const Levels := preload("res://sim/levels.gd")
const Toys := preload("res://sim/toys.gd")


## The furthest this club goes from here on level ground (a putter: how far it rolls).
static func reach(course: Course, club: int, lie: int) -> float:
	var c: Dictionary = Defs.CLUBS[club]
	if club == Defs.PUTTER:
		return c.carry
	var left := float(Defs.GROUND[lie].lie)
	if club == Defs.WEDGE:
		left = lerpf(left, 1.0, 0.6)     # made for bad places
	return float(c.carry) * course.carry * left


static func launch_speed(course: Course, club: int, distance: float, level := Levels.EASY) -> float:
	if club == Defs.PUTTER:
		return sqrt(2.0 * float(Levels.ground(level)[Defs.GREEN].roll) * distance)
	return sqrt(distance * course.gravity / sin(2.0 * deg_to_rad(Defs.CLUBS[club].loft)))


## Power is the share of the club's reach, so half way up the bar is half the distance.
static func velocity(course: Course, club: int, lie: int, dir: Vector3, power: float, level := Levels.EASY) -> Vector3:
	var speed := launch_speed(course, club, maxf(0.02, power) * reach(course, club, lie), level)
	var loft := deg_to_rad(Defs.CLUBS[club].loft)
	return dir * cos(loft) * speed + Vector3.UP * sin(loft) * speed


## Hits the ball. miss: -1 (early, left) .. 1 (late, right).
static func strike(ball: Ball, club: int, dir: Vector3, power: float, miss: float) -> void:
	var lie := ball.lie()
	var l: Dictionary = Levels.LEVELS[ball.level]
	if absf(miss) <= float(l.perfect):
		miss = 0.0
	var off := dir.rotated(Vector3.UP, -deg_to_rad(l.putt_angle if club == Defs.PUTTER else l.miss_angle) * miss)
	var push := dir.cross(Vector3.UP) * float(l.miss_curve) * miss * (ball.course.gravity / 9.8)
	if club == Defs.PUTTER:
		push = Vector3.ZERO
	ball.strike(velocity(ball.course, club, lie, off, power, ball.level), push, Defs.CLUBS[club].grip)


## The power that first lands the ball on `to` (still air). Over 1 means out of reach.
static func power_for(course: Course, club: int, lie: int, from: Vector3, to: Vector3) -> float:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	var full := reach(course, club, lie)
	if club == Defs.PUTTER:
		return flat / full
	var loft := deg_to_rad(Defs.CLUBS[club].loft)
	var room := flat * tan(loft) - (to.y + Defs.BALL_R - from.y)
	if room <= 0.01:
		return 9.0
	var speed_sq := course.gravity * flat * flat / (2.0 * cos(loft) ** 2 * room)
	return speed_sq * sin(2.0 * loft) / course.gravity / full


## The club for the job: a putter on (or just off) the green, else the shortest that
## gets there.
static func pick(course: Course, lie: int, from: Vector3, to: Vector3) -> int:
	var flat := Vector2(to.x - from.x, to.z - from.z).length()
	if lie == Defs.GREEN and flat < 40.0:
		return Defs.PUTTER
	for club: int in [Defs.WEDGE, Defs.IRON]:
		if power_for(course, club, lie, from, to) <= 1.0:
			return club
	return Defs.DRIVER


## The still-air path up to the first thing it touches, for the aiming arc.
static func arc(course: Course, toys: Array, from: Vector3, v: Vector3, gap := 1.0 / 30.0) -> PackedVector3Array:
	var out := PackedVector3Array([from])
	var p := from
	var dt := 1.0 / 60.0
	var since := 0.0
	var wells := toys.filter(func(t: Dictionary) -> bool: return t.kind == "devil")
	for i in 60 * 30:
		v.y -= course.gravity * dt
		for w: Dictionary in wells:
			v += Toys.devil_pull(w, p, course.gravity) * dt
		p += v * dt
		since += dt
		var ground := maxf(maxf(course.height(p.x, p.z), course.surface(p.x, p.z)), Toys.deck(toys, p.x, p.z, p.y))
		if p.y <= ground + Defs.BALL_R and v.y < 0.0:
			out.append(Vector3(p.x, ground, p.z))
			return out
		if since >= gap:
			since = 0.0
			out.append(p)
	return out
