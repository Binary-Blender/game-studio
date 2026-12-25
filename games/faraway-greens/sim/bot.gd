extends RefCounted
## Plays the game the way a careful person would: looks at a handful of spots, tries each
## one in its head, and swings at the best with a little human error. It only ever uses
## Round.swing(), so a hole the bot can finish is a hole a player can finish.

const Ball := preload("res://sim/ball.gd")
const Defs := preload("res://sim/defs.gd")
const Levels := preload("res://sim/levels.gd")
const Round := preload("res://sim/round.gd")
const Swing := preload("res://sim/swing.gd")

var rng := RandomNumberGenerator.new()
var error := 0.35               # how wild its accuracy clicks are (0 = perfect)
## Or, to see how hard a level is: how many seconds out its clicks are, as a rule, and how much of
## the wind it allows for. 0 hands means `error` is used instead.
var hands := 0.0
var reads := 1.0
var log: Array = []


## The shot it would play now: {club, dir, power}.
func choose(round_: Round) -> Dictionary:
	var ball := round_.ball
	var course := round_.course
	var lie := ball.lie()
	var best := {}
	var best_cost := 1e9
	var tried: Array = []
	for spot: Vector3 in _upwind(round_, _spots(round_, lie)):
		var club := Swing.pick(course, lie, ball.pos, spot)
		var power := Swing.power_for(course, club, lie, ball.pos, spot)
		if power > 1.0:
			continue
		var dir := Vector3(spot.x - ball.pos.x, 0, spot.z - ball.pos.z).normalized()
		var end := try_shot(ball, club, dir, power, reads)
		var cost := _cost(round_, end)
		tried.append({"club": club, "dir": dir, "power": power, "cost": cost, "state": end.state})
		if cost < best_cost:
			best_cost = cost
			best = tried.back()
		if cost <= 0.0 and hands <= 0.0:
			break
	if hands > 0.0 and lie == Defs.FAIRWAY:            # rolled into the cannon with a putter
		for toy: Dictionary in ball.toys:
			var way := Vector3(toy.pos.x - ball.pos.x, 0, toy.pos.z - ball.pos.z)
			if toy.kind in ["cannon", "geyser"] and way.length() < 40.0:
				for power: float in [0.5, 0.75, 1.0]:
					var end := try_shot(ball, Defs.PUTTER, way.normalized(), power, reads)
					tried.append({"club": Defs.PUTTER, "dir": way.normalized(), "power": power, "cost": _cost(round_, end), "state": end.state})
					if tried.back().cost < best_cost:
						best = tried.back()
						best_cost = best.cost
	if hands > 0.0 and best_cost < 900.0:
		best = _safest(round_, tried)
	if best.is_empty() or best_cost >= 900.0:
		best = _escape(round_, best)
	return best


## On the windier levels, each spot again with the drift taken off.
func _upwind(round_: Round, spots: Array) -> Array:
	if round_.level == Levels.EASY and hands <= 0.0:
		return spots
	var ball := round_.ball
	var out := spots.duplicate()
	for spot: Vector3 in spots:
		var d := Vector2(spot.x - ball.pos.x, spot.z - ball.pos.z).length()
		if d > 25.0:
			# The higher the club, the longer it hangs in the wind.
			var club := Swing.pick(ball.course, ball.lie(), ball.pos, spot)
			var drift := ball.wind * reads * d * tan(deg_to_rad(Defs.CLUBS[club].loft)) / ball.course.gravity
			out.append(ball.course.on_ground(spot.x - drift.x, spot.z - drift.z))
	return out


## Of the few best shots, the one that still ends well when the clicks are a little out.
func _safest(round_: Round, tried: Array) -> Dictionary:
	tried.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return a.cost < b.cost)
	var l: Dictionary = Levels.LEVELS[round_.level]
	var best := {}
	var least := 1e9
	var bad := _left(round_, round_.ball.pos) + 45.0      # a stroke gone, and no nearer
	for shot: Dictionary in tried.slice(0, 6):
		var out := hands / float(l.power_time) + (0.0 if l.marker else 0.04 * float(shot.power))
		var miss := hands / maxf(float(l.fall_least), float(l.fall_time) * float(shot.power)) * float(shot.power) * 2.0
		var sum: float = minf(shot.cost, bad)
		if bad - 45.0 > 40.0 and float(shot.cost) > bad - 53.0:
			sum += bad * 3.5                             # a tap that gets nowhere is a stroke gone too
		for way: Vector2 in [Vector2(1, 1), Vector2(-1, -1), Vector2(1, -1), Vector2(-1, 1)]:
			sum += minf(_cost(round_, try_shot(round_.ball, shot.club, shot.dir, clampf(float(shot.power) + way.x * out, 0.02, 1.0), reads, way.y * miss)), bad)
		if sum < least:
			least = sum
			best = shot
	return best


## Nothing it can see is in reach (the bottom of a crater, say): a full wedge, whichever
## way ends up best.
func _escape(round_: Round, fallback: Dictionary) -> Dictionary:
	var best := fallback
	var best_cost := 900.0
	for i in 12:
		var dir := Vector3.RIGHT.rotated(Vector3.UP, i * TAU / 12.0)
		var cost := _cost(round_, try_shot(round_.ball, Defs.WEDGE, dir, 1.0, reads))
		if cost < best_cost or best.is_empty():
			best_cost = cost
			best = {"club": Defs.WEDGE, "dir": dir, "power": 1.0, "cost": cost}
	return best


func play_shot(round_: Round) -> bool:
	var shot := choose(round_)
	if shot.is_empty():
		return false
	var miss := clampf(rng.randfn(0.0, 0.4) * error, -1.0, 1.0)
	var power := clampf(float(shot.power) * (1.0 + rng.randfn(0.0, 0.035) * error * 2.0), 0.02, 1.0)
	if hands > 0.0:
		var l: Dictionary = Levels.LEVELS[round_.level]
		power = clampf(float(shot.power) + rng.randfn(0.0, hands) / float(l.power_time), 0.02, 1.0)
		if not l.marker:
			power = clampf(power * rng.randfn(1.0, 0.04), 0.02, 1.0)       # judged by eye
		var falls := maxf(float(l.fall_least), float(l.fall_time) * power) / power
		miss = clampf(rng.randfn(0.0, hands) / falls * 2.0, -1.0, 1.0)
	log.append("%s %.0f%%" % [Defs.CLUBS[shot.club].name, power * 100.0])
	round_.swing(shot.club, shot.dir, power, miss)
	while not round_.step():
		pass
	if round_.penalty != "":
		log.append("%s at (%d, %d, %d) after %.0f s" % [round_.penalty, round_.ball.pos.x, round_.ball.pos.y, round_.ball.pos.z, round_.ball.flight])
		round_.drop_back()
	return true


## Runs a copy of the ball through a shot at half the usual tick rate.
static func try_shot(ball: Ball, club: int, dir: Vector3, power: float, wind_share := 1.0, miss := 0.0) -> Ball:
	var b := Ball.new()
	b.level = ball.level
	b.setup(ball.course, ball.hole)
	b.pos = ball.pos
	b.clock = ball.clock
	Swing.strike(b, club, dir, power, miss)
	b.wind *= wind_share
	for i in 60 * 50:
		b.step(1.0 / 60.0)
		if b.is_done():
			break
	return b


## Places worth trying: a fan round the cup, and points along the way there.
func _spots(round_: Round, lie: int) -> Array:
	var ball := round_.ball
	var cup := ball.cup
	var out: Array = []
	var to := Vector3(cup.x - ball.pos.x, 0, cup.z - ball.pos.z)
	var d := to.length()
	var ahead := to / maxf(d, 0.01)
	var side := ahead.cross(Vector3.UP)
	if lie == Defs.GREEN and d < 40.0:
		for long: float in [1.05, 1.2, 1.4, 1.7]:
			for wide: float in [0.0, -0.06, 0.06, -0.14, 0.14, -0.25, 0.25]:
				out.append(cup + ahead * d * (long - 1.0) + side * d * wide)
		return out
	for short: float in [0.0, 4.0, 9.0, 15.0]:
		for wide: float in [0.0, -5.0, 5.0]:
			out.append(ball.course.on_ground(cup.x - ahead.x * short + side.x * wide, cup.z - ahead.z * short + side.z * wide))
	var route := ball.course.route(round_.spot)
	for i in range(1, route.size()):
		out.append(route[i])
		out.append(route[i].lerp(route[i - 1], 0.5))
	for toy: Dictionary in ball.toys:
		if toy.kind != "devil" and toy.kind != "lighthouse":
			out.append(toy.pos)
	return out


## How bad an ending is: roughly, metres left to go, plus the trouble it's in.
func _cost(round_: Round, end: Ball) -> float:
	if end.state == Ball.HOLED:
		return 0.0
	if end.state != Ball.RESTING:
		return 900.0
	var left := _left(round_, end.pos)
	match end.course.ground(end.pos.x, end.pos.z):
		Defs.SAND: left += 30.0
		Defs.ROUGH: left += 14.0
		Defs.STONE: left += 18.0
	return left + 1.0


## Metres to the cup down the hole's own route, not through the hills.
func _left(round_: Round, at: Vector3) -> float:
	var r := round_.course.route(round_.spot)
	var cup := r[r.size() - 1]
	var straight := Vector2(at.x - cup.x, at.z - cup.z).length()
	if straight < 60.0:
		return straight
	var best := 1e9
	var after := 0.0
	for i in range(r.size() - 2, -1, -1):
		var a := Vector2(r[i].x, r[i].z)
		var b := Vector2(r[i + 1].x, r[i + 1].z)
		var q := Geometry2D.get_closest_point_to_segment(Vector2(at.x, at.z), a, b)
		best = minf(best, q.distance_to(b) + after + q.distance_to(Vector2(at.x, at.z)) * 1.5)
		after += a.distance_to(b)
	return best
