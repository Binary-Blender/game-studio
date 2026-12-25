extends SceneTree
## Dev tool, not part of the check: the bot plays each hole a few times and prints what
## it took. Headless:
##   godot --headless --path games/faraway-greens --script res://tests/balance.gd -- coral 4 [level] [seconds out]
## The last two play as a person would: a level (easy, normal, hard, nightmare) and how far out
## the clicks are, as a rule (0.03 is a steady hand).
## Give each course its own process to run them side by side.

const Bot := preload("res://sim/bot.gd")
const Course := preload("res://sim/course.gd")
const Levels := preload("res://sim/levels.gd")
const Round := preload("res://sim/round.gd")


func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var ids: Array = [args[0]] if args.size() > 0 else Course.land_names()
	var tries := int(args[1]) if args.size() > 1 else 3
	for id: String in ids:
		var t0 := Time.get_ticks_msec()
		var course: Course = Course.load_course(id)
		print("%s: loaded in %d ms, %d solids" % [id, Time.get_ticks_msec() - t0, course.solid_count()])
		for hole in course.holes.size():
			for seed_ in tries:
				var r := Round.new()
				r.setup(course, -1, Levels.find(args[2]) if args.size() > 2 else Levels.EASY)
				r.start_hole(course.first + hole)
				var bot := Bot.new()
				bot.rng.seed = seed_ * 77 + 5
				if args.size() > 3:
					bot.hands = float(args[3])
					bot.reads = 0.85
				var t1 := Time.get_ticks_msec()
				while not r.hole_over:
					if not bot.play_shot(r):
						bot.log.append("stuck at %s" % r.ball.pos)
						break
				print("  %d %-20s par %d: %d  ring %s  (%s)  %d ms" % [course.first + hole + 1, course.holes[hole].name, r.par(), r.strokes, r.rings.has(course.first + hole), ", ".join(bot.log), Time.get_ticks_msec() - t1])
	quit()
