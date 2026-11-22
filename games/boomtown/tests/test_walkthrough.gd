extends RefCounted
## The walkthrough: the bot (scripts/city/bot.gd) plays every level start to finish
## and must win each one with time to spare, so no level ships unwinnable. Its scores
## are printed (NOTE lines) because the star thresholds in data/levels.json are tuned
## against them: two stars a little above the bot, three well above it.

const DB := preload("res://scripts/db.gd")
const City := preload("res://scripts/city/city.gd")
const Bot := preload("res://scripts/city/bot.gd")


func run(t) -> void:
	for i in DB.levels().size():
		var level := DB.level(i)
		var city := City.new()
		city.setup(level, DB.buildings(), 7)
		Bot.play(city, float(level.time) + 1.0)
		print("NOTE %s: %s with %ds left, score %d, %d stars, population %d/%d, coins %d" % [level.id, city.state, int(city.time_left), city.score, city.stars(), city.population(), int(level.target), int(city.coins)])
		t.check(city.state == "won", "%s can be won (the bot finished it: %s)" % [level.id, city.state])
		t.check(city.time_left >= 20.0, "%s leaves the bot at least 20 s to spare (%d s)" % [level.id, int(city.time_left)])
		t.check(city.score < int(level.stars[0]), "%s: two stars need more than the bot's plain play (%d < %d)" % [level.id, city.score, int(level.stars[0])])

	# The endless mode: a generated map the bot can build on, where milestones buy time,
	# trouble speeds up, and the run ends (it can't be won).
	# Several seeds, including ones that once stranded the bot (a power plant built
	# long before the road that joins it).
	const Mapgen := preload("res://scripts/city/mapgen.gd")
	for seed_value in [12345, 10, 28, 54, 63]:
		var endless := Mapgen.endless_level(seed_value, DB.endless())
		var run := City.new()
		run.setup(endless, DB.buildings(), seed_value)
		var todo := Bot.plan(run)
		var milestones := 0
		var t_played := 0.0
		while run.state == "playing" and t_played < 1500.0:
			Bot.act(run, todo)
			run.update(0.25)
			t_played += 0.25
			for e: Dictionary in run.events:
				if e.kind == "milestone":
					milestones += 1
			run.events.clear()
		print("NOTE endless (seed %d): %s after %ds, population %d, score %d, %d milestones" % [seed_value, run.state, int(t_played), run.population(), run.score, milestones])
		t.check(milestones >= 2 and t_played > float(endless.time), "seed %d: the bot earns at least two bonus minutes in the endless mode" % seed_value)
		t.check(run.state == "ended" and run.stars() == 0, "seed %d: an endless run ends (no stars) when time runs out" % seed_value)

	# Doing nothing loses: the clock is real.
	var idle := City.new()
	idle.setup(DB.level(0), DB.buildings(), 7)
	for step in int(float(DB.level(0).time) / 0.25) + 4:
		idle.update(0.25)
	t.check(idle.state == "lost" and idle.stars() == 0, "a level with nothing built is lost when time runs out")
