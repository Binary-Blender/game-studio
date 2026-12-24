extends RefCounted
## Every course's data makes sense, and the baked land matches it: tees and cups where
## the holes say, nothing growing on the fairway, and every gold ring within a shot.

const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Round := preload("res://sim/round.gd")


func run(t) -> void:
	for id: String in Course.names():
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
			t.check(_ring_in_reach(c, i), "%s: a plain shot from the tee or fairway goes through the ring" % name_)


## Rolling into a cannon counts: that's what its ring is for.
func _ring_in_reach(c: Course, hole: int) -> bool:
	var starts: Array[Vector3] = [Vector3.INF]
	for pad: Dictionary in c.holes[hole].pads:
		for p: Array in pad.path:
			starts.append(c.on_ground(p[0], p[1]))
	var cannon: bool = c.holes[hole].features.any(func(f: Dictionary) -> bool: return f.kind == "cannon")
	for start in starts:
		for club in 3:
			for p in range(20, 5, -1):
				for turn: float in [0.0, -3.0, 3.0]:
					var r := Round.new()
					r.setup(c)
					r.start_hole(hole)
					if start != Vector3.INF:
						r.ball.place(start)
					var to := r.ring_pos() - r.ball.pos
					r.swing(club, Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, deg_to_rad(turn)), p / 20.0, 0.0)
					while not r.step(1.0 / 60.0):
						if r.rings.has(hole):
							return true
						if r.ball.flight > 0.5 and r.ball.grounded and not cannon:
							break
	return false
