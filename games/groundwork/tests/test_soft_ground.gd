extends RefCounted
## Soft Ground, start to finish, played by the bot with only the orders a player has. Rubble
## underneath and gravel on top gets the convoy over; a road of rubble alone doesn't.

const Bot := preload("res://sim/bot.gd")
const Defs := preload("res://sim/defs.gd")
const Site := preload("res://sim/site.gd")


func run(t) -> void:
	var canny := _play("canny")
	t.check(canny.held, "a good foreman gets the convoy over (%d%% of the road)" % int(canny.share * 100.0))
	t.check(canny.safe < 860.0, "with time to spare (road done at %.0f s)" % canny.safe)
	t.check(canny.steel > 1.0, "and saves some steel (%.1f t)" % canny.steel)
	var lazy := _play("lazy")
	t.check(not lazy.held and lazy.share < 0.3, "without the crusher there's no road")


func _play(style: String) -> Dictionary:
	var s := Site.new()
	s.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/soft_ground.json")), true, 3)
	var bot := Bot.new()
	bot.setup(s, style)
	var safe := 9999.0
	while not s.over and s.time < 2000.0:
		s.step()
		s.events.clear()
		bot.step(Defs.TICK)
		if safe > 9000.0 and s.goal.shaped():
			safe = s.time
	var out := {"held": s.held, "share": s.goal.share(), "safe": safe, "steel": s.crusher().steel}
	bot.site = null
	s.close()
	return out
