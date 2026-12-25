extends RefCounted
## The bot plays every hole through the same Round a player uses, and finishes each one
## inside the ten-stroke limit, at every level. BOT_COURSE=<land> (in the environment) plays just one land.

const Bot := preload("res://sim/bot.gd")
const Course := preload("res://sim/course.gd")
const Defs := preload("res://sim/defs.gd")
const Levels := preload("res://sim/levels.gd")
const Round := preload("res://sim/round.gd")


func run(t) -> void:
	var only := OS.get_environment("BOT_COURSE")
	for id: String in Course.land_names():
		if only != "" and id != only:
			continue
		var course := Course.load_course(id)
		for level in Levels.LEVELS.size():
			var r := Round.new()
			r.setup(course, -1, level)
			for hole in 3:
				var log: Array = []
				for go in 1 if level == Levels.EASY else 6:      # past Easy it plays like a person, luck and all, and gets a few tries
					r.card = r.card.slice(0, hole)
					r.start_hole(r.course.first + hole)
					var bot := Bot.new()
					bot.rng.seed = 11 + go
					bot.error = 0.1
					bot.hands = 0.0 if level == Levels.EASY else 0.02
					while not r.hole_over:
						if not bot.play_shot(r):
							break
					log = bot.log
					if r.hole_over and r.strokes < Defs.MAX_STROKES:
						break
				t.check(r.hole_over and r.strokes < Defs.MAX_STROKES, "%s %d can be finished on %s: %d strokes (%s)" % [id, hole + 1, Levels.LEVELS[level].name, r.strokes, ", ".join(log)])
			if level == Levels.EASY:
				t.check(r.against_par() <= 4, "%s: a steady round is near par (%+d)" % [id, r.against_par()])
