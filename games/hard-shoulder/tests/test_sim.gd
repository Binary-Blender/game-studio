extends RefCounted
## The rules, with no graphics: armor sides, damage, the curving road, station keeping
## (on straights and through bends), gun arcs, guns knocked out, the save round trip,
## and the bot (mouse orders only) getting haul 1 through the swarm.

const Bot := preload("res://sim/bot.gd")
const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Haul := preload("res://sim/haul.gd")
const Road := preload("res://sim/road.gd")
const Sim := preload("res://sim/sim.gd")
const Vehicle := preload("res://sim/vehicle.gd")

var _t


func ok(name: String, cond: bool, extra := "") -> void:
	_t.check(cond, name if extra == "" else "%s (%s)" % [name, extra])


func run(t) -> void:
	_t = t
	Career.save_path = "user://tests/career.json"
	var c := Career.fresh(1)
	ok("starter car is within its load", not c.overloaded(), "%d/%d kg" % [c.load_used(), c.load_cap()])
	var p := c.perf()
	ok("starter car outruns the convoy", float(p["top"]) > Defs.CONVOY_SPEED + 8.0, str(p))

	var v := c.build_vehicle()
	v.pos = Vector2.ZERO
	v.h = 0.0
	ok("hit from ahead lands on the front", v.side_toward(Vector2(10, 0)) == Defs.FRONT)
	ok("hit from +y lands on the right", v.side_toward(Vector2(0, 5)) == Defs.RIGHT)
	ok("hit from behind lands on the back", v.side_toward(Vector2(-10, 0.5)) == Defs.BACK)
	ok("hit from -y lands on the left", v.side_toward(Vector2(1, -5)) == Defs.LEFT)
	v.h = PI / 2.0
	ok("sides turn with the car", v.side_toward(Vector2(0, 10)) == Defs.FRONT and v.side_toward(Vector2(-5, 0)) == Defs.RIGHT)

	# Armor soaks damage first, the rest goes into the structure.
	var h := Haul.make(1, 1)
	var sim := Sim.new(h, c.build_vehicle(), 1)
	var pl := sim.player
	pl.armor[Defs.LEFT] = 5.0
	var s0 := pl.structure
	sim.damage(pl, Defs.LEFT, 8.0, -1, "bullet")
	ok("armor absorbs, overflow hits structure", pl.armor[Defs.LEFT] == 0.0 and is_equal_approx(pl.structure, s0 - 3.0))
	var other: float = pl.armor[Defs.RIGHT]
	sim.damage(pl, Defs.FRONT, 3.0, -1, "bullet")
	ok("other sides untouched", pl.armor[Defs.RIGHT] == other)

	_road_tests()

	# Station keeping: click a spot beside the truck, the car settles there and rides along.
	sim = Sim.new(Haul.make(1, 2), c.build_vehicle(), 2)
	sim.haul.waves.clear()
	sim.set_station(sim.at(12.0, 6.0))
	for i in 60 * 7:
		sim.step()
	var want := sim.station_point()
	var pl2 := sim.player
	var along := sim.road.tangent(pl2.rs)
	ok("car settles on the clicked station", pl2.pos.distance_to(want) < 1.5, "off by %.2f" % pl2.pos.distance_to(want))
	ok("and moves with the convoy", absf(pl2.vel.dot(along) - sim.convoy_speed) < 1.0 and absf(pl2.vel.cross(along)) < 0.8)
	ok("it faces down the road", absf(_off_road_line(sim, pl2)) < 0.1)
	# A spot behind: the car eases off instead of turning round.
	sim.set_station(sim.at(-30.0, 6.0))
	var turned := false
	for i in 60 * 6:
		sim.step()
		if absf(_off_road_line(sim, sim.player)) > 1.2:
			turned = true
	ok("dropping back never turns the car round", not turned)
	ok("and it gets there", sim.player.pos.distance_to(sim.station_point()) < 2.0)

	# Arcs: a raider ahead draws the front gun, one off the right side draws the right gun, one on the left draws nothing.
	for case in [[Vector2(20, 0), Defs.FRONT], [Vector2(0, 9), Defs.RIGHT], [Vector2(0, -9), -1]]:
		sim = Sim.new(Haul.make(1, 3), c.build_vehicle(), 3)
		sim.haul.waves.clear()
		sim.player.pos = Vector2(0, -5)
		var r := sim.spawn_raider("buzzard", "behind", -1, 0)
		r.pos = sim.player.pos + case[0]
		r.vel = sim.player.vel
		r.brain = null
		r.mounts.clear()
		var fired := {}
		for i in 30:
			sim.step()
			r.pos = sim.player.pos + case[0]
			for e in sim.take_events():
				if e["t"] == "shot" and e["id"] == sim.player.id:
					for m: Vehicle.Mount in sim.player.mounts:
						if m.fired_at == sim.time:
							fired[m.side] = true
		if case[1] == -1:
			ok("nothing bears on the left", fired.is_empty(), str(fired.keys()))
		else:
			ok("%s gun fires at a raider on that side" % Defs.SIDE_NAME[case[1]], fired.has(case[1]) and fired.size() == 1, str(fired.keys()))

	# Losing all the armor on a side starts knocking guns out.
	sim = Sim.new(Haul.make(1, 4), c.build_vehicle(), 4)
	sim.player.armor[Defs.RIGHT] = 0.0
	sim.player.structure = 1000.0
	for i in 60:
		sim.damage(sim.player, Defs.RIGHT, 6.0, -1, "bullet")
	var right_alive := false
	for m: Vehicle.Mount in sim.player.mounts:
		if m.side == Defs.RIGHT and m.alive:
			right_alive = true
	ok("an unarmored side loses its gun", not right_alive)

	# Save round trip.
	c.money = 777
	c.buy_weapon("mines", Defs.BACK)
	var c2 := Career.from_dict(JSON.parse_string(JSON.stringify(c.to_dict())))
	ok("save round trip", c2.money == c.money and c2.mounts.size() == c.mounts.size() and c2.armor_max == c.armor_max)
	ok("mine layer refuses the front", Career.fresh(1).buy_weapon("mines", Defs.FRONT) != "")

	# The bot (mouse orders only) gets the first convoy through most of the time,
	# and the swarm keeps it busy.
	var delivered := 0
	var notes: Array = []
	for sd in [1, 2, 3, 4, 5]:
		var cc := Career.fresh(sd)
		var s := Sim.new(cc.haul(), cc.build_vehicle(), sd)
		var bot := Bot.new()
		var guard := 0
		var crates := 0
		var locks := 0
		while not s.finished and guard < 60 * 400:
			bot.tick(s)
			s.step()
			for e in s.take_events():
				if e["t"] == "crate":
					crates += 1
				elif e["t"] == "lock":
					locks += 1
			guard += 1
		if s.result == "delivered":
			delivered += 1
		notes.append("seed %d %s %.0fs kills %d crates %d locks %d" % [sd, s.result, s.time, s.kills, crates, locks])
		if sd == 1:
			ok("a swarm: 30+ raiders wrecked on haul 1", s.kills >= 30, notes[-1])
			ok("wrecks drop crates", crates > 0, notes[-1])
			ok("the rocket truck locks on", locks > 0, notes[-1])
	ok("bot delivers haul 1 on 4 of 5 seeds", delivered >= 4, " | ".join(notes))

	# Through a bend: the rig keeps its lane and the car keeps its station all the way round.
	var hb := Haul.make(2, 5)
	sim = Sim.new(hb, Career.fresh(5).build_vehicle(), 5)
	sim.haul.waves.clear()
	sim.next_trickle = INF
	var bend := sim.road.next_bend(0.0)
	sim.set_station(sim.at(-6.0, -6.0))
	var worst_car := 0.0
	var worst_rig := 0.0
	var swing := 0.0
	var h0 := sim.road.angle(0.0)
	while sim.anchor_x < bend + 150.0 and not sim.finished:
		sim.step()
		if sim.time > 6.0:
			worst_car = maxf(worst_car, sim.player.pos.distance_to(sim.station_point()))
			worst_rig = maxf(worst_rig, absf(sim.trucks[0].rd - Defs.TRUCK_LANE_Y))
		swing = maxf(swing, absf(sim.trucks[0].h - h0))
	ok("the road really turns", swing > 0.3, "the rig swung %.2f rad" % swing)
	ok("the rig holds its lane round the bend", worst_rig < 1.2, "%.2f m off" % worst_rig)
	ok("the car holds its station round the bend", worst_car < 3.0, "%.2f m off" % worst_car)

	# Saves are written safely and survive a damaged file (stack/11).
	Career.wipe()
	var first := Career.fresh(7)
	first.money = 111
	first.save()
	first.money = 222
	first.save()
	ok("a save loads back", Career.load_saved() != null and Career.load_saved().money == 222)
	var full := ProjectSettings.globalize_path(Career.save_path)
	ok("the previous save is kept as .bak", FileAccess.file_exists(full + ".bak") and not FileAccess.file_exists(full + ".tmp"))
	var f := FileAccess.open(full, FileAccess.WRITE)
	f.store_string("{ half a save")
	f.close()
	ok("a damaged save falls back to the .bak", Career.load_saved() != null and Career.load_saved().money == 111)
	ok("a save missing fields still loads", Career.from_dict({"v": 1}).money == 2500)
	Career.wipe()
	ok("wipe leaves no save", not Career.has_save())


## How far a car points off the road's line where it is.
func _off_road_line(sim: Sim, v: Vehicle) -> float:
	return wrapf(v.h - sim.road.angle(v.rs), -PI, PI)


func _road_tests() -> void:
	var bent := 0
	var worst := 0.0
	var seam := 0.0
	var max_h := 0.0
	for idx in [1, 4, 9]:
		for sd in [1, 2, 3]:
			var r := Road.make(idx, sd, 3000.0)
			for i in r.curv.size():
				if r.curv[i] != 0.0:
					bent += 1
				max_h = maxf(max_h, absf(r.ang[i]))
				if i > 0:
					seam = maxf(seam, absf(r.pts[i].distance_to(r.pts[i - 1]) - Road.STEP))
			ok("haul %d seed %d starts straight" % [idx, sd], r.next_bend(-400.0) > Road.START_STRAIGHT)
			var rng := RandomNumberGenerator.new()
			rng.seed = idx * 10 + sd
			for k in 200:
				var s := rng.randf_range(0.0, 3000.0)
				var d := rng.randf_range(-40.0, 40.0)
				var back := r.to_road(r.to_world(s, d), s + rng.randf_range(-80.0, 80.0))
				worst = maxf(worst, Vector2(s, d).distance_to(back))
	ok("roads have bends", bent > 1000, "%d bent samples" % bent)
	ok("and never swing round on themselves", max_h <= Road.MAX_HEADING + 0.01, "%.2f rad" % max_h)
	ok("samples are evenly spaced", seam < 0.01, "%.4f" % seam)
	ok("world to road and back", worst < 0.05, "worst %.3f m" % worst)
