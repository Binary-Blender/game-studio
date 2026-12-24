extends RefCounted
## The bot plays every hole through the same Round a player uses, and finishes each one
## inside the ten-stroke limit. BOT_COURSE=<land> (in the environment) plays just one land.

const Bot := preload("res://sim/bot.gd")
const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Round := preload("res://sim/round.gd")


func run(t) -> void:
	var only := OS.get_environment("BOT_COURSE")
	for id: String in Course.land_names():
		if only != "" and id != only:
			continue
		var r := Round.new()
		r.setup(Course.load_course(id))
		for hole in 3:
			r.start_hole(r.course.first + hole)
			var bot := Bot.new()
			bot.rng.seed = 11
			bot.error = 0.1
			while not r.hole_over:
				if not bot.play_shot(r):
					break
			t.check(r.hole_over and r.strokes < Defs.MAX_STROKES, "%s %d can be finished: %d strokes (%s)" % [id, hole + 1, r.strokes, ", ".join(bot.log)])
		t.check(r.against_par() <= 4, "%s: a steady round is near par (%+d)" % [id, r.against_par()])
