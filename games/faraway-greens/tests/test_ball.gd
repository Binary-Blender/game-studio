extends RefCounted
## The ball's own physics and each toy on the courses, with no graphics.

const Ball := preload("res://sim/ball.gd")
const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Levels := preload("res://sim/levels.gd")
const Swing := preload("res://sim/swing.gd")
const Toys := preload("res://sim/toys.gd")

var courses := {}


func _ball(id: String, hole: int, at := Vector2.INF) -> Ball:
	if not courses.has(id):
		courses[id] = Course.load_course(id)
	var b := Ball.new()
	b.setup(courses[id], hole)
	if at != Vector2.INF:
		b.place(b.course.on_ground(at.x, at.y))
	return b


## Runs a shot to its end; returns the names of everything that happened.
func _play(b: Ball, most := 60.0) -> Array:
	var seen := []
	var t := 0.0
	while t < most:
		b.step()
		t += Defs.TICK
		for e: Array in b.events:
			seen.append(e[0])
		b.events.clear()
		if b.is_done():
			break
	return seen


func run(t) -> void:
	_first_light(t)
	_runs_on(t)
	_firmer(t)
	_plain(t)
	_toys(t)
	_new_toys(t)


func _toy(b: Ball, kind: String) -> Dictionary:
	return b.toys.filter(func(x: Dictionary) -> bool: return x.kind == kind)[0]


## Sends the ball at a toy from `at` (along, up, across, from the toy's middle) and says how far
## past the middle it gets in `ticks`.
func _past(id: String, hole: int, kind: String, at: Vector3, speed: Vector3, clock := 0.0, ticks := 84) -> float:
	var b := _ball(id, hole)
	var toy := _toy(b, kind)
	var frame: Transform3D = toy.frame
	b.clock = clock
	b.pos = frame * at
	b.strike(frame.basis * speed)
	for i in ticks:
		b.step()
	return (frame.affine_inverse() * b.pos).x


## The toys of 0.3.0.
func _new_toys(t) -> void:
	# The geyser takes the ball, waits, and throws it on towards the green.
	var b := _ball("coral_fire", 1)
	var vent := _toy(b, "geyser")
	b.place(b.course.on_ground(vent.pos.x - 8.0, vent.pos.z))
	b.strike(Vector3(vent.pos.x - b.pos.x, 0, vent.pos.z - b.pos.z).normalized() * 9.0)
	var from := Vector2(b.pos.x - b.cup.x, b.pos.z - b.cup.z).length()
	var seen := _play(b)
	t.check("load" in seen and "fire" in seen, "rolling into the geyser and waiting fires it")
	t.check(b.state == Ball.RESTING and Vector2(b.pos.x - b.cup.x, b.pos.z - b.cup.z).length() < minf(45.0, from * 0.5), "the geyser drops the ball by the green")

	# The gate and the wreck: clear through the middle, solid beside it.
	t.check(_past("coral_karst", 1, "gate", Vector3(-14, 4, 0), Vector3(40, 2, 0)) > 4.0, "a ball flies through the temple gate")
	t.check(_past("coral_karst", 1, "gate", Vector3(-14, 4, Toys.GATE_HALF + 2.6), Vector3(40, 2, 0)) < 4.0, "and not through its pier")
	t.check(_past("ember_dunes", 2, "wreck", Vector3(-14, 4, 0), Vector3(40, 2, 0)) > 4.0, "a ball flies through the break in the wreck")
	t.check(_past("ember_dunes", 2, "wreck", Vector3(-14, 4, Toys.WRECK_GAP + 12.0), Vector3(40, 2, 0)) < 4.0, "and not through its hull")

	# The ribs: clear down the middle, and one of them stops a ball from the side.
	t.check(_past("ember_dunes", 1, "ribs", Vector3(-26, 3, 0), Vector3(44, 2, 0), 0.0, 130) > 20.0, "a ball flies down the inside of the ribs")
	b = _ball("ember_dunes", 1)
	var bones := _toy(b, "ribs")
	var rib: Vector3 = bones.frame.affine_inverse() * (bones.frame * Toys.rib_at(2, 0.25))
	b.pos = bones.frame * (rib + Vector3(0, 0, -10))
	b.strike(bones.frame.basis * Vector3(0, 0, 40))
	var hit := false
	for i in 60:
		b.step()
		for e: Array in b.events:
			hit = hit or e[0] in ["hit", "bounce", "knock"]
		b.events.clear()
	t.check(hit, "a rib knocks a ball aside")

	# The cable car crosses back and forth.
	b = _ball("cloudpine_sky", 2)
	var car := _toy(b, "gondola")
	var reach := [0.0, 0.0]
	for i in 200:
		var off: float = (car.frame.affine_inverse() * Toys.gondola_at(car, float(car.period) * i / 200.0)).origin.z
		reach = [minf(reach[0], off), maxf(reach[1], off)]
	t.check(reach[0] < -10.0 and reach[1] > 10.0, "the cable car crosses the whole fairway")

	# What the ball is lost in has its own name, and pools and lava have heights of their own.
	for wet: Array in [["cloudpine_lake", "water"], ["cloudpine_sky", "cloud"], ["coral_fire", "water"]]:
		var c: Course = _ball(wet[0], 0).course
		var found := ""
		for x in range(-300, 300, 20):
			for z in range(-300, 300, 20):
				if found == "" and c.is_wet(x, z) and is_equal_approx(c.surface(x, z), c.water):
					found = c.wet_kind(x, z)
		t.check(found == wet[1], "%s is surrounded by %s (%s)" % [wet[0], wet[1], found])
	for flow: Array in [["coral_fire", "lava"], ["ember_falls", "water"]]:
		var c: Course = _ball(flow[0], 0).course
		var line: Array = c.header.ribbons[0]
		var p: Array = line[line.size() / 2]
		t.check(c.is_wet(p[0], p[2]) and c.wet_kind(p[0], p[2]) == flow[1], "%s has %s running through it" % flow)


func _plain(t) -> void:
	for id: String in Course.land_names():
		for hole in 3:
			var b := _ball(id, hole)
			var from := b.pos
			_play(b, 1.0)
			t.check(b.pos.is_equal_approx(from) and b.state == Ball.RESTING, "%s %d: a ball on the tee stays put" % [id, hole + 1])

			# A short putt at the middle of the cup drops, from four sides.
			for deg in [0.0, 90.0, 180.0, 270.0]:
				var at := b.cup + Defs.heading(deg) * 3.0
				b = _ball(id, hole, Vector2(at.x, at.z))
				Swing.strike(b, Defs.PUTTER, -Defs.heading(deg), 0.14, 0.0)
				t.check("cup" in _play(b) and b.state == Ball.HOLED, "%s %d: a three-metre putt from %d degrees drops" % [id, hole + 1, deg])

	# Too fast skips over.
	var fast := _ball("cloudpine", 0)
	var start := fast.cup + Vector3(4, 0, 0)
	fast.place(start)
	fast.strike(Vector3(-16, 0, 0))
	for i in 60:
		fast.step()
	t.check(fast.state != Ball.HOLED, "a ball at 16 m/s skips over the cup")

	# The first landing is where the power bar says, in still air.
	for id: String in Course.land_names():
		for club: int in [Defs.DRIVER, Defs.IRON, Defs.WEDGE]:
			var b := _ball(id, 0)
			var way := b.course.route(0)[1] - b.pos
			var dir := Vector3(way.x, 0, way.z).normalized()
			var target := b.pos + dir * Swing.reach(b.course, club, Defs.FAIRWAY) * 0.6
			target.y = maxf(b.course.height(target.x, target.z), b.course.surface(target.x, target.z))
			var power := Swing.power_for(b.course, club, Defs.FAIRWAY, b.pos, target)
			var path := Swing.arc(b.course, [], b.pos, Swing.velocity(b.course, club, Defs.FAIRWAY, dir, power))
			t.check(path[-1].distance_to(target) < 3.0, "%s: a %s aimed at a spot lands on it (%.1f m off)" % [id, Defs.CLUBS[club].name, path[-1].distance_to(target)])

	# A green gives way under a hard landing, but not dead: more than a ball's width up (the owner
	# found a 10 m skip "concrete" and a 0.3 m hop "hardly at all").
	for drop: Array in [[20.9, 18.8, 1.0, 1.9], [11.5, 17.0, 1.0, 1.9], [6.0, 5.0, 0.15, 0.6]]:
		var b := _ball("cloudpine", 0)
		var way := Vector3(1, 0, 0)
		b.place(b.cup - way * 9.0 + Vector3(0, 0, 4.0))
		t.check(b.lie() == Defs.GREEN, "the landing test starts on the green")
		b.strike(way * drop[0] + Vector3(0, 1.0, 0))
		b.vel.y = -drop[1]
		b.grounded = false
		var top := 0.0
		for i in 120:
			b.step()
			top = maxf(top, b.pos.y - Defs.BALL_R - b.course.height(b.pos.x, b.pos.z))
		t.check(top > drop[2] and top < drop[3], "a ball coming down at %.0f m/s hops %.2f m off the green" % [drop[1], top])

	# A late click goes right, an early one left, a gold one dead straight.
	var ends := []
	for miss: float in [-1.0, Levels.LEVELS[0].perfect * 0.9, 0.0, 1.0]:
		var b := _ball("ember", 1)
		var dir := Vector3(b.cup.x - b.pos.x, 0, b.cup.z - b.pos.z).normalized()
		var from := b.pos
		Swing.strike(b, Defs.IRON, dir, 0.6, miss)
		for i in 240:
			b.step()
		ends.append((b.pos - from).dot(dir.cross(Vector3.UP)))
	t.check(ends[0] < -1.0 and ends[3] > 1.0, "a missed click goes left when early and right when late")
	t.check(is_equal_approx(ends[1], ends[2]), "anywhere in the gold is dead straight")

	var wet := _ball("coral", 0)
	wet.strike(Vector3(-8, 8, 30))
	t.check("splash" in _play(wet) and wet.state == Ball.WET, "a ball in the sea is wet")


func _toys(t) -> void:
	# The cannon loads, fires, and drops the ball by the green; the wind comes back after.
	var b := _ball("coral", 1)
	var gun: Dictionary = b.toys.filter(func(x: Dictionary) -> bool: return x.kind == "cannon")[0]
	b.place(b.course.on_ground(gun.pos.x - 8.0, gun.pos.z + 1.0))
	var aim: Vector3 = gun.pos - b.pos
	b.strike(Vector3(aim.x, 0, aim.z).normalized() * 9.0)
	var seen := _play(b)
	t.check("load" in seen and "fire" in seen, "rolling into the cannon loads and fires it")
	t.check(b.state == Ball.RESTING and Vector2(b.pos.x - b.cup.x, b.pos.z - b.cup.z).length() < 45.0, "the cannon's shot comes down near the green")
	Swing.strike(b, Defs.PUTTER, Vector3.RIGHT, 0.1, 0.0)
	t.check(b.wind.length() > 0.1, "the wind blows again on the swing after a cannon shot")

	# A drum throws a dropped ball back up.
	b = _ball("coral", 2)
	var drum: Dictionary = b.toys.filter(func(x: Dictionary) -> bool: return x.kind == "drum")[0]
	b.pos = drum.pos + Vector3(0, 14, 0)
	b.strike(Vector3(0, -1, 0))
	var highest := -100.0
	var hit := false
	for i in 480:
		b.step()
		for e: Array in b.events:
			hit = hit or e[0] == "drum"
		b.events.clear()
		if hit:
			highest = maxf(highest, b.pos.y)
	t.check(hit and highest > drum.pos.y + 6.0, "a drum throws the ball back up")

	# The bridge carries a rolling ball over the gorge.
	b = _ball("cloudpine", 2)
	var bridge: Dictionary = b.toys.filter(func(x: Dictionary) -> bool: return x.kind == "bridge")[0]
	b.place(b.course.on_ground(bridge.pos.x + float(bridge.length) / 2.0 + 8.0, bridge.pos.z))
	b.strike(Vector3(-24, 0, 0))
	_play(b)
	t.check(b.state == Ball.RESTING and b.pos.x < bridge.pos.x, "a firm roll crosses the bridge")

	# And the marker knows the deck is there: aimed at from the fairway, the arc ends on it.
	b = _ball("cloudpine", 2)
	b.place(b.course.on_ground(bridge.pos.x + 60.0, bridge.pos.z + 2.0))
	var deck := Vector3(bridge.pos.x + 8.0, 0, bridge.pos.z)
	deck.y = Toys.deck(b.toys, deck.x, deck.z, 100.0)
	t.check(deck.y > b.course.height(deck.x, deck.z) + 10.0, "the bridge stands well above the gorge")
	var way := Vector3(deck.x - b.pos.x, 0, deck.z - b.pos.z).normalized()
	var p := Swing.power_for(b.course, Defs.IRON, Defs.FAIRWAY, b.pos, deck)
	var path := Swing.arc(b.course, b.toys, b.pos, Swing.velocity(b.course, Defs.IRON, Defs.FAIRWAY, way, p))
	t.check(path[-1].distance_to(deck) < 2.0, "an arc aimed at the bridge ends on the bridge")
	b.pos = deck + Vector3(0, Defs.BALL_R, 0)
	t.check(b.lie() == Defs.STONE, "a ball on the bridge lies on planks, not on the gorge below")

	# The mill lets some balls through and stops others, depending on the sails.
	var through := 0
	var stopped := 0
	for i in 12:
		b = _ball("cloudpine", 1)
		var mill: Dictionary = b.toys.filter(func(x: Dictionary) -> bool: return x.kind == "windmill")[0]
		b.clock = i * 0.7
		var from: Vector3 = mill.pos - (mill.dir as Vector3) * 20.0
		b.place(b.course.on_ground(from.x, from.z))
		b.strike((mill.dir as Vector3) * 17.0)
		_play(b)
		if (b.pos - (mill.pos as Vector3)).dot(mill.dir) > 0.0:
			through += 1
		else:
			stopped += 1
	t.check(through >= 2 and stopped >= 2, "the mill's gate is a matter of timing (%d through, %d stopped)" % [through, stopped])

	# The dust devil bends a passing flight, and never holds one up.
	b = _ball("ember", 2)
	var devil: Dictionary = b.toys.filter(func(x: Dictionary) -> bool: return x.kind == "devil")[0]
	b.pos = devil.pos + Vector3(-float(devil.radius), 4.0, float(devil.radius) * 0.5)
	var line := b.pos.z
	b.strike(Vector3(34, 14, 0))
	for i in 260:
		b.step()
	t.check(b.pos.z < line - 1.0, "the dust devil bends a flight towards it")
	b = _ball("ember", 2)
	b.pos = b.course.on_ground(devil.pos.x + 3.0, devil.pos.z, 3.0)
	b.strike(Vector3(1, 2, 0))
	_play(b)
	t.check(b.is_done(), "a ball under the dust devil comes to rest")

	# The arch: through the window is clear, a leg and the span are solid.
	b = _ball("ember", 0)
	var arch: Dictionary = b.toys.filter(func(x: Dictionary) -> bool: return x.kind == "arch")[0]
	var across: Vector3 = (arch.dir as Vector3).cross(Vector3.UP)
	for shot: Array in [[Vector3(0, 15, 0), true, "through its window"], [across * 23.0 + Vector3(0, 6, 0), false, "its leg"], [Vector3(0, 38, 0), false, "its span"]]:
		b = _ball("ember", 0)
		b.pos = arch.pos + shot[0] - (arch.dir as Vector3) * 16.0
		b.strike((arch.dir as Vector3) * 40.0 + Vector3(0, 2, 0))
		for i in 84:
			b.step()
		t.check(((b.pos - (arch.pos as Vector3)).dot(arch.dir) > 4.0) == shot[1], "the arch %s a ball at %s" % ["lets by" if shot[1] else "stops", shot[2]])

	# The cart sweeps its track, and the ramp carries a boosted ball over the gap.
	b = _ball("ember", 1)
	var cart: Dictionary = b.toys.filter(func(x: Dictionary) -> bool: return x.kind == "cart")[0]
	var sides := [0.0, 0.0]
	for i in 70:
		var off := (Toys.cart_at(cart, i * 0.1).origin - (cart.pos as Vector3)).dot((cart.dir as Vector3).cross(Vector3.UP))
		sides = [minf(sides[0], off), maxf(sides[1], off)]
	t.check(sides[0] < -8.0 and sides[1] > 8.0, "the cart crosses the whole fairway")
	var over := 0
	for nudge: float in [-1.5, 0.0, 1.5]:
		b = _ball("ember", 1)
		b.place(b.course.on_ground(230.0 + nudge, 90.0))
		b.strike(Vector3(0, 0, -14))
		_play(b)
		over += 1 if b.pos.z < 26.0 and b.state != Ball.WET else 0
	t.check(over == 3, "a ball rolled at the boost strip clears the gap (%d of 3)" % over)


## A full drive bounds on down an ordinary fairway: 0.2.3 stopped it dead 10 m from where it
## landed ("three tiny bounces at the end", said the owner). The last of these lands in rough.
func _runs_on(t) -> void:
	for at: Array in [["coral", 1, 14.0, 24.0], ["coral", 2, 14.0, 24.0], ["ember", 1, 14.0, 24.0], ["cloudpine", 1, 6.0, 10.0]]:
		var course: Course = Course.load_course(at[0])
		var ball := Ball.new()
		ball.setup(course, at[1])
		var way: Vector3 = course.route(at[1])[1] - ball.pos
		Swing.strike(ball, Defs.DRIVER, Vector3(way.x, 0, way.z).normalized(), 1.0, 0.0)
		var lands: Array[Vector3] = []
		while not ball.is_done():
			ball.step()
			for e: Array in ball.events:
				if e[0] == "land":
					lands.append(e[1])
			ball.events.clear()
		var hop := lands[0].distance_to(lands[1]) if lands.size() > 1 else 0.0
		var run := lands[0].distance_to(ball.pos) if lands else 0.0
		t.check(hop > at[2] and hop < 30.0, "%s %d: a full drive's first bounce carries %.0f m" % [at[0], at[1] + 1, hop])
		t.check(run > at[3] and run < 60.0 and ball.state == Ball.RESTING, "%s %d: and it runs on %.0f m" % [at[0], at[1] + 1, run])


## Each level's ground is firmer than the last's, so the same drive runs on further; greens still
## hold, and Easy's ground is exactly the one the owner called perfect.
func _firmer(t) -> void:
	t.check(Levels.ground(Levels.EASY) == Defs.GROUND and Levels.LEVELS[0].wind == 1.0 and Levels.LEVELS[0].perfect == 0.09 and Levels.LEVELS[0].power_time == 1.25 and Levels.LEVELS[0].fall_time == 1.1, "Easy is the game as it was")
	var course: Course = Course.load_course("ember")
	var last := 0.0
	for level in Levels.LEVELS.size():
		var ball := Ball.new()
		ball.level = level
		ball.setup(course, 1)
		var way: Vector3 = course.route(1)[1] - ball.pos
		Swing.strike(ball, Defs.DRIVER, Vector3(way.x, 0, way.z).normalized(), 1.0, 0.0)
		ball.wind = Vector3.ZERO
		var land := Vector3.INF
		while not ball.is_done():
			ball.step()
			for e: Array in ball.events:
				if e[0] == "land" and land == Vector3.INF:
					land = e[1]
			ball.events.clear()
		var run := land.distance_to(ball.pos)
		t.check(run > last + 1.0 and run < 90.0, "on %s the drive runs %.0f m (%.0f before)" % [Levels.LEVELS[level].name, run, last])
		last = run
		# A putt still reaches the spot it's aimed at, however fast the green.
		var putt := Ball.new()
		putt.level = level
		putt.setup(course, 0)
		var speed := Swing.launch_speed(course, Defs.PUTTER, 12.0, level)
		var roll := float(Levels.ground(level)[Defs.GREEN].roll)
		t.check(absf(speed * speed / (2.0 * roll) - 12.0) < 0.01, "and a 12 m putt is still 12 m")


## The owner's shot (2026-12-24): off Cloudpine's ledge, aimed 161 m out, it took one 70 m
## bounce off the fairway into the lake. A drive onto a fairway stays in play, and still bounces.
func _first_light(t) -> void:
	var course: Course = Course.load_course("cloudpine")
	var tee: Vector3 = course.tee(0)
	var line: Vector3 = course.cup(0) - tee
	for turn: float in [-6.0, -3.0, 0.0, 3.0]:
		var dir := Vector3(line.x, 0, line.z).normalized().rotated(Vector3.UP, -deg_to_rad(turn))
		var ball := Ball.new()
		ball.setup(course, 0)
		var spot: Vector3 = course.on_ground(tee.x + dir.x * 161.0, tee.z + dir.z * 161.0)
		Swing.strike(ball, Defs.DRIVER, dir, Swing.power_for(course, Defs.DRIVER, ball.lie(), ball.pos, spot), 0.0)
		var top := 0.0
		var landed := false
		while not ball.is_done():
			ball.step()
			if landed:
				top = maxf(top, ball.pos.y - course.height(ball.pos.x, ball.pos.z) - Defs.BALL_R)
			landed = landed or ball.events.any(func(e: Array) -> bool: return e[0] == "land")
		t.check(ball.state in [Ball.RESTING, Ball.HOLED], "First Light, 161 m, %+.0f degrees: it stays dry" % turn)
		t.check(top > 1.2 and top < 3.5, "and hops like a ball on turf (%.1f m)" % top)
