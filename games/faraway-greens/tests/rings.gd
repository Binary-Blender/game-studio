extends SceneTree
## Dev tool: which shots go through each hole's gold ring, from the tee and from along
## the fairway, and how near the best miss comes.
##   godot --headless --path games/faraway-greens --script res://tests/rings.gd -- <course>

const Course := preload("res://sim/course.gd")
const Round := preload("res://sim/round.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	for id: String in Course.land_names():
		if not args.is_empty() and id != args[0]:
			continue
		var course := Course.load_course(id)
		for hole in 3:
			var starts: Array[Vector3] = [Vector3.INF]
			for pad: Dictionary in course.spec.holes[hole].pads:
				for p: Array in pad.path:
					starts.append(course.on_ground(p[0], p[1]))
			for s in starts:
				_from(course, hole, s)
	quit()


func _from(course: Course, hole: int, start: Vector3) -> void:
	var good := []
	var near := 1e9
	var best := ""
	for club in 3:
		for p in range(8, 21):
			for turn: float in [-3.0, 0.0, 3.0]:
				var r := Round.new()
				r.setup(course)
				r.start_hole(course.first + hole)
				if start != Vector3.INF:
					r.ball.place(start)
				var to := r.ring_pos() - r.ball.pos
				r.swing(club, Vector3(to.x, 0, to.z).normalized().rotated(Vector3.UP, deg_to_rad(turn)), p / 20.0, 0.0)
				for i in 120 * 14:
					var over := r.step()
					var d := r.ball.pos.distance_to(r.ring_pos())
					if d < near:
						near = d
						best = "%d@%d%% %+.0f high" % [club, p * 5, r.ball.pos.y - r.ring_pos().y]
					if over or r.rings.has(course.first + hole) or (i > 60 and r.ball.grounded):
						break
				if r.rings.has(course.first + hole):
					good.append("%d@%d%%" % [club, p * 5])
	print("%s %d from %s: %d good, nearest %.0f (%s)" % [course.id, hole + 1, "tee" if start == Vector3.INF else str(start.round()), good.size(), near, best])
