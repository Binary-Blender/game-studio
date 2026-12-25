extends RefCounted
## Whole sites, start to finish, played by the bot with only the orders a player has. Busy hands
## win, a forgotten bulldozer loses, and solving the ditch is worth the trouble.

const Bot := preload("res://sim/bot.gd")
const Defs := preload("res://sim/defs.gd")
const Site := preload("res://sim/site.gd")


func run(t) -> void:
	var lazy := _play("lazy")
	t.check(not lazy.held, "without the bulldozer the river gets through")
	var calm := _play("keen", false)
	t.check(calm.held, "with no clock the river waits for the levee, then comes and is held")
	var canny := _play("canny")
	t.check(canny.held, "a good foreman holds the river (levee %.1f m at its lowest)" % canny.low)
	t.check(canny.safe < 800.0, "with time to spare (safe at %.0f s)" % canny.safe)
	t.check(canny.idle < 0.6, "nobody stands about for most of it (%.0f%% idle)" % (canny.idle * 100.0))


func _play(style: String, timed := true) -> Dictionary:
	var s := Site.new()
	s.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/high_water.json")), timed, 3)
	var bot := Bot.new()
	bot.setup(s, style)
	var safe := 9999.0
	while not s.over and s.time < 2000.0:
		if not s.timed and s.levee.shaped():
			s.bring_the_river()
		s.step()
		s.events.clear()
		bot.step(Defs.TICK)
		if safe > 9000.0 and s.levee.lowest() > 1.47:
			safe = s.time
	var held := 0.0
	var all := 0.0
	for m in s.machines:
		held += m.held
		all += m.held + m.working
	var out := {"held": s.held, "low": s.levee.lowest(), "safe": safe, "idle": held / all}
	bot.site = null
	s.close()
	return out
