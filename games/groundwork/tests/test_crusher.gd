extends RefCounted
## The crusher, where trucks load, what counts as a road, chimneys, and the convoy.

const Defs := preload("res://sim/defs.gd")
const Site := preload("res://sim/site.gd")


func run(t) -> void:
	_feeding(t)
	_heap(t)
	_road(t)
	_chimney(t)
	_convoy(t)


func _site(timed := true) -> Site:
	var s := Site.new()
	s.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/soft_ground.json")), timed, 5)
	return s


func _run(s: Site, seconds: float, until := Callable()) -> bool:
	var end := s.time + seconds
	while s.time < end:
		s.step()
		s.events.clear()
		if until.is_valid() and until.call():
			return true
	return false


## Rubble in, gravel out, nothing lost.
func _feeding(t) -> void:
	var s := _site()
	var c = s.crusher()
	var truck = s.trucks()[0]
	var before := s.ground.total()
	s.order_dig(Vector2(90, 76))
	s.order_crush()
	s.order_source(truck, "crusher")
	s.order_haul(truck, "road")
	t.check(_run(s, 200.0, func() -> bool: return truck.held_load() > 6.0), "a truck told to load at the crusher gets filled off its belt")
	t.check(truck.load_.z > 5.9 and truck.load_.y < 0.01, "with gravel and nothing else")
	t.check(c.steel > 0.05 and not s.scraps.is_empty(), "the magnet pulls the steel out (%.2f t)" % c.steel)
	var dug := before.y - s.ground.total().y
	var held: float = c.hopper + truck.load_.z + s.digger().held_load() + s.ground.total().z
	for other in s.trucks():
		held += 0.0 if other == truck else other.held_load()
	t.check(absf(dug - held) < 0.05, "every cubic metre dug is somewhere (%.2f dug, %.2f held)" % [dug, held])
	s.order_source(truck, "digger")
	t.check(truck.source == "digger" and c.slot.is_empty(), "sent to the excavator instead, it leaves the belt free")
	s.close()


## With no truck to fill it makes a heap, and stops before it buries itself.
func _heap(t) -> void:
	var s := _site()
	s.order_dig(Vector2(90, 76))
	s.order_crush()
	_run(s, 260.0)
	var made := s.ground.total().z
	t.check(made > 6.0, "with no trucks it heaps gravel under its belt (%.1f m3)" % made)
	var at: Vector2 = s.crusher().tip()
	t.check(s.ground.loose(at.x, at.y) < 2.6, "no higher than the belt")
	s.close()


func _road(t) -> void:
	var s := _site()
	var road = s.goal
	var spot: Vector2 = road.place(20.5)
	t.check(not s.nav.open(spot, false), "wheels can't cross the bog")
	_lay(s, 18, 24, Vector3(0, 1, 0))
	road.measure()
	t.check(road.based(20) and not road.done(20), "rubble up to level is only the underneath of a road")
	_lay(s, 18, 24, Vector3(0, 0, 1))
	road.measure()
	t.check(road.done(20), "with gravel on top it's a road")
	t.check(not road.shaped() and s.convoy == null, "but not the whole of it")
	s.call_it()
	t.check(s.convoy == null, "and the convoy won't set off over half a road")
	s.close()


## Undercut, it goes over away from the excavator, all in one go.
func _chimney(t) -> void:
	var s := _site()
	var b = s.buildings[0]
	var stack: Array = range(b.pieces.size()).filter(func(i: int) -> bool: return b.pieces[i].k == "stack")
	var top: int = stack.reduce(func(a: int, i: int) -> int: return i if b.where[i].y > b.where[a].y else a)
	t.check(b.where[top].y > 12.0, "the cannery's chimney is a tall one (%.1f m)" % b.where[top].y)
	b.lean = Vector2(-1, 0)                           # pushed from the far side, towards the cannery
	var foot: Vector3 = b.where[stack[0]]
	for k in 4:
		b.hit(Vector3(foot.x, 1.4, foot.z), 1.6, 9.0)
	var walls := 0
	for i in b.pieces.size():
		walls += 1 if b.state[i] == b.STANDING and b.pieces[i].k != "stack" else 0
	_run(s, 5.0)
	t.check(stack.all(func(i: int) -> bool: return b.state[i] != b.STANDING or b.where[i].y < 3.4), "cut at the foot, all of it comes down")
	var left := 0
	for i in b.pieces.size():
		left += 1 if b.state[i] == b.STANDING and b.pieces[i].k != "stack" else 0
	t.check(left < walls - 20, "and takes part of the cannery with it (%d pieces)" % (walls - left))
	s.close()


func _convoy(t) -> void:
	var s := _site(false)
	_lay(s, 0, s.goal.length, Vector3(0, 0, 1))
	s.goal.measure()
	t.check(s.goal.shaped(), "a whole road of gravel is a finished road (%d of %d)" % [s.goal.finished(), s.goal.length])
	s.dozer().pos = s.goal.place(20)
	s.call_it()
	t.check(s.convoy != null, "then the convoy can be sent")
	var clear := true
	var from := s.time
	while not s.over and s.time < from + 120.0:
		s.step()
		s.events.clear()
		for k in 3:
			for m in s.machines:
				clear = clear and (s.convoy.place(k)[0] as Vector2).distance_to(m.pos) > 2.6
	t.check(s.held and s.time > from + 12.0, "it drives over to the village (%.0f s)" % (s.time - from))
	t.check(clear, "and everybody gets out of its way first")
	s.close()


## Fills a stretch of the road to level, or tops it up.
func _lay(s: Site, from: int, to: int, what: Vector3) -> void:
	var g = s.ground
	var road = s.goal
	for z in range(int((road.a.y - to) * 2.0) - 1, int((road.a.y - from) * 2.0) + 1):
		for x in range(int((road.a.x - road.half) * 2.0) - 1, int((road.a.x + road.half) * 2.0) + 2):
			var i: int = z * g.NX + x
			var top: float = g.base[i] + g.dirt[i] + g.rub[i] + g.grav[i]
			var up: float = maxf(road.height - (0.12 if what.y > 0.0 else 0.0) - top, 0.12)
			if what.y > 0.0:
				g.rub[i] += up
			else:
				g.grav[i] += up
	g.mark_tiles(road.a.x - 5, road.a.y - to - 2, road.a.x + 5, road.a.y - from + 2)
	s.nav.refresh(Rect2i(0, 0, g.NX, g.NZ))
