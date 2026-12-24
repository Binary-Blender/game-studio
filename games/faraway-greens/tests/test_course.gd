extends RefCounted
## Every course's data makes sense, and the baked land matches it: tees and cups where
## the holes say, nothing growing on the fairway, and every gold ring within a shot.

const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Round := preload("res://sim/round.gd")


func run(t) -> void:
	for id: String in Course.names():
		t.check(Course.all_holes(id).size() == Course.HOLES and Course.par_of(id) == 36, "%s has nine holes, par 36" % id)
		for i in Course.HOLES:
			t.check(Course.land_of(id, i) == Course.LANDS[id][i / 3], "%s: hole %d is in the right land" % [id, i + 1])
	var only := OS.get_environment("LAND")
	for id: String in Course.land_names():
		if only != "" and id != only:
			continue
		var began := Time.get_ticks_msec()
		var c: Course = Course.load_course(id)
		t.check(Time.get_ticks_msec() - began < 2000, "%s loads in under two seconds" % id)
		t.check(c.holes.size() == 3, "%s has three holes" % id)
		for i in c.holes.size():
			var name_ := "%s %d" % [id, i + 1]
			var cup: Vector3 = c.cup(i)
			t.check(c.ground(cup.x, cup.z) == Defs.GREEN, "%s: the cup is on the green" % name_)
			t.check(c.normal(cup.x, cup.z).y > 0.985, "%s: the ground is nearly level at the cup" % name_)
			var tee: Vector3 = c.tee(i)
			t.check(c.ground(tee.x, tee.z) == Defs.FAIRWAY, "%s: the tee is mown" % name_)
			t.check(not c.is_wet(tee.x, tee.z), "%s: the tee is dry" % name_)
			var blocked := 0
			var wet := 0
			for pad: Dictionary in c.holes[i].pads:
				for p: Array in pad.path:
					wet += 1 if c.is_wet(p[0], p[1]) else 0
					for s: PackedFloat32Array in c.solids_near(p[0], p[1]):
						blocked += 1 if Vector2(s[0] - p[0], s[2] - p[1]).length() < s[3] + 1.0 else 0
			t.check(blocked == 0 and wet == 0, "%s: the middle of the fairway is dry and clear" % name_)
			for s: Array in c.holes[i].get("sand", []):
				var bad := 0
				for x in range(-8, 9):
					for z in range(-8, 9):
						if Vector2(x, z).length() < s[2] + 1.0 and c.ground(s[0] + x, s[1] + z) == Defs.SAND:
							bad += 1 if c.is_wet(s[0] + x, s[1] + z) or c.normal(s[0] + x, s[1] + z).y < 0.58 else 0
				t.check(bad == 0, "%s: the sand at %d, %d is dry and not up a cliff" % [name_, s[0], s[1]])
			t.check(_ring_in_reach(c, i), "%s: a plain shot from the tee or fairway goes through the ring" % name_)


## Rolling into a cannon or a geyser counts: that's what its ring is for.
func _ring_in_reach(c: Course, hole: int) -> bool:
	var starts: Array[Vector3] = [Vector3.INF]
	for pad: Dictionary in c.holes[hole].pads:
		for p: Array in pad.path:
			starts.append(c.on_ground(p[0], p[1]))
	var cannon: bool = c.holes[hole].features.any(func(f: Dictionary) -> bool: return f.kind in ["cannon", "geyser"])
	for start in starts:
		for club in 3:
			for p in range(20, 5, -1):
				for turn: float in [0.0, -3.0, 3.0]:
					var r := Round.new()
					r.setup(c)
					r.start_hole(c.first + hole)
					if start != Vector3.INF:
						r.ball.place(start)
					var to := r.ring_pos() - r.ball.pos
					r.swing(club, Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, deg_to_rad(turn)), p / 20.0, 0.0)
					while not r.step(1.0 / 60.0):
						if r.rings.has(c.first + hole):
							return true
						if r.ball.flight > 0.5 and r.ball.grounded and not cannon:
							break
	return false
