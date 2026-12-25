extends SceneTree
## How each way of playing turns out: godot --headless --script res://tests/balance.gd -- keen
const Bot := preload("res://sim/bot.gd")
const Defs := preload("res://sim/defs.gd")
const Site := preload("res://sim/site.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var style := args[0] if not args.is_empty() else "keen"
	var s := Site.new()
	s.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/high_water.json")), true, 3)
	var bot := Bot.new()
	bot.setup(s, style)
	var up := -1.0
	var out := "SIM %s:" % style
	while not s.over and s.time < 1000.0:
		s.step()
		bot.step(Defs.TICK)
		for e: Array in s.events:
			if e[0] in ["dug_out", "wrecked", "push_done", "breach"]:
				out += " %s %.0f," % [e[0], s.time]
		s.events.clear()
		if up < 0.0 and s.levee.lowest() > 1.47:
			up = s.time
			out += " safe %.0f (river %.2f)," % [up, s.river]
	out += " %s at %.0f; levee %.0f%%, trips %s, held up %s" % ["HELD" if s.held else "LOST", s.time, s.levee.share() * 100.0, s.trucks().map(func(t): return t.trips), s.machines.map(func(m): return "%s %d%%" % [m.kind.left(5), 100.0 * m.held / maxf(m.held + m.working, 1.0)])]
	print(out)
	quit()
