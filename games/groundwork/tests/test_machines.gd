extends RefCounted
## Each machine does its whole job from one order, the way the real one would.

const Defs := preload("res://sim/defs.gd")
const Site := preload("res://sim/site.gd")


func run(t) -> void:
	_load_and_haul(t)
	_ditch(t)
	_wreck(t)
	_ram(t)
	_bare_push(t)
	_island(t)
	_dry_land(t)


static func site(timed := false) -> Site:
	var s := Site.new()
	s.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/high_water.json")), timed, 5)
	return s


func _load_and_haul(t) -> void:
	var s := site()
	var before := s.ground.total()
	s.order_dig(Vector2(30, 66))
	var truck = s.trucks()[0]
	s.order_haul(truck, "levee")
	var tight := 0.0
	var was_yaw: float = truck.yaw
	var was: Vector2 = truck.pos
	var fullest := 0.0
	var slewed := false
	for k in 30 * 150:
		s.step()
		s.events.clear()
		var d: float = was.distance_to(truck.pos)
		if absf(truck.speed) > 3.0:                          # at speed it needs its full circle
			tight = maxf(tight, absf(wrapf(truck.yaw - was_yaw, -PI, PI)) / maxf(d, 0.01))
		was_yaw = truck.yaw
		was = truck.pos
		fullest = maxf(fullest, truck.held_load())
		slewed = slewed or absf(s.digger().slew) > 0.8
		if truck.trips >= 1:
			break
	t.check(truck.trips == 1, "one order loads, hauls, backs up and tips (%.0f s)" % s.time)
	t.check(fullest > 8.0 and fullest <= Defs.MACHINES.truck.holds + 1.5, "it left with a proper load (%.1f cubic metres)" % fullest)
	t.check(slewed, "the excavator swung round to load it")
	t.check(tight < 1.0 / Defs.TRUCK_TURN + 0.06, "it never turned tighter than its steering allows at speed (%.2f a metre)" % tight)
	var carried := Vector3.ZERO
	for x in s.trucks():
		carried += x.load_
	carried += s.digger().bucket
	t.check((s.ground.total() + carried).distance_to(before) < 0.05, "no dirt was lost on the way")
	t.check(s.ground.volume(80, 42, 14.0).x > 7.0, "the load is behind the levee")
	s.close()


func _ditch(t) -> void:
	var s := site()
	var a := Vector2(90, 60)
	var b := Vector2(110, 60)
	var round_ := s.nav.length(s.nav.way(a, b, false))
	t.check(round_ > 45.0, "wheels have to go round the ditch (%.0f m)" % round_)
	t.check(s.nav.length(s.nav.way(a, b, true)) < 30.0, "tracks go straight across")
	for z: float in [58.0, 61.0]:
		s.ground.add(93.0, z, Vector3(14, 0, 0), 2.0)
	s.order_push(Vector2(91, 60), Vector2(101, 60))
	for k in 30 * 120:
		s.step()
		s.events.clear()
		if s.dozer().job.is_empty():
			break
	for k in 200:
		s.step()
	var after := s.nav.length(s.nav.way(a, b, false))
	t.check(after < 30.0 and after > 0.0, "the bulldozer fills it and trucks can cross (%.0f m now, in %.0f s)" % [after, s.time])
	s.close()


func _wreck(t) -> void:
	var s := site()
	s.order_wreck(0, Vector2(112, 62))
	for k in 30 * 220:
		s.step()
		s.events.clear()
		if s.digger().job.is_empty():
			break
	t.check(s.buildings[0].gone(), "one order brings the whole motel down (%.0f s)" % s.time)
	var rubble := s.ground.total().y
	t.check(rubble > 130.0 and rubble < 220.0, "and leaves it as rubble to haul (%.0f cubic metres)" % rubble)
	s.close()


## The bulldozer can bring it down too, from the ground floor up, while the excavator digs.
func _ram(t) -> void:
	var s := site()
	var b = s.buildings[0]
	var d = s.dozer()
	s.order_dig(Vector2(30, 66))
	s.order_wreck(0, d.pos, d)
	t.check(s.digger().job.get("do", "") == "dig", "the excavator keeps digging while the bulldozer knocks it down")
	var high := 0.0
	var was: int = b.standing
	for k in 30 * 220:
		s.step()
		for e: Array in s.events:
			if e[0] == "ram":
				high = maxf(high, e[2].y - s.ground.height(e[2].x, e[2].z))
		s.events.clear()
		if d.job.is_empty():
			break
	t.check(b.gone(), "the bulldozer brings the whole motel down (%.0f s)" % s.time)
	t.check(high < 2.6 and d.rams < was / 10, "by shoving at the ground floor: never over %.1f m, %d runs at it for %d pieces" % [high, d.rams, was])
	s.close()


## A film too thin for the blade isn't something to push.
func _bare_push(t) -> void:
	var s := site()
	s.order_push(Vector2(60, 58), Vector2(72, 58))
	for off: float in [-2.0, 0.0, 2.0]:
		s.ground.add(59, 58 + off, Vector3(0.45, 0, 0), 2.2)
	for k in 30 * 120:
		s.step()
		s.events.clear()
		if s.dozer().job.is_empty():
			break
	t.check(s.dozer().job.is_empty(), "a push ends when the blade comes up empty (%.0f s)" % s.time)
	s.close()


## Boxed in by banks too steep to plan a way over, it crawls out; it doesn't wait there for ever.
func _island(t) -> void:
	var s := site()
	var d = s.digger()
	d.pos = Vector2(60, 60)
	for x in range(50, 71):
		for z in range(50, 71):
			for half: Vector2 in [Vector2(0.25, 0.25), Vector2(0.75, 0.25), Vector2(0.25, 0.75), Vector2(0.75, 0.75)]:
				var p := Vector2(x, z) + half
				var far := p.distance_to(d.pos)
				if far > 5.0 and far < 8.0:
					s.ground.base[s.ground.index(p.x, p.y)] = 2.6
	s.nav.refresh(Rect2i(96, 96, 50, 50))
	t.check(s.nav.way(d.pos, Vector2(76, 60), true).is_empty(), "there's no easy way out")
	s.order_move(d, Vector2(76, 60))
	for k in 30 * 60:
		s.step()
		s.events.clear()
		if d.job.is_empty():
			break
	t.check(d.pos.distance_to(Vector2(76, 60)) < 2.5, "a tracked machine climbs out anyway (%.0f s)" % s.time)
	s.close()


## With the river standing higher than the site, the land behind the levee is still land.
func _dry_land(t) -> void:
	var s := site()
	s.nav.water = 1.4
	s.nav.refresh(Rect2i(0, 0, 320, 224))
	t.check(s.nav.open(Vector2(60, 60), true) and s.nav.open(Vector2(60, 60), false), "a high river doesn't close the ground behind the levee")
	t.check(not s.nav.open(Vector2(60, 15), true), "and nobody drives into the river")
	s.close()
