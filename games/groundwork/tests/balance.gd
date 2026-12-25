extends SceneTree
## How each way of playing turns out:
##   godot --headless --script res://tests/balance.gd -- keen|canny|lazy|brute [site] [seed] [trace seconds]
const Bot := preload("res://sim/bot.gd")
const Defs := preload("res://sim/defs.gd")
const Site := preload("res://sim/site.gd")

func _initialize() -> void:
	var args := OS.get_cmdline_user_args()
	var style := args[0] if not args.is_empty() else "keen"
	var which := args[1] if args.size() > 1 else "high_water"
	var trace := float(args[3]) if args.size() > 3 else 0.0
	var s := Site.new()
	s.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/sites/%s.json" % which)), true, int(args[2]) if args.size() > 2 else 3)
	var bot := Bot.new()
	bot.setup(s, style)
	var up := -1.0
	var next := trace
	var out := "SIM %s:" % style
	while not s.over and s.time < 1500.0:
		s.step()
		bot.step(Defs.TICK)
		for e: Array in s.events:
			if e[0] in ["dug_out", "wrecked", "push_done", "breach", "convoy"]:
				out += " %s %.0f," % [e[0], s.time]
		s.events.clear()
		if up < 0.0 and (s.levee.lowest() > 1.47 if s.levee != null else s.goal.shaped()):
			up = s.time
			out += " safe %.0f (river %.2f)," % [up, s.river]
		if trace > 0.0 and s.time > next:
			next += trace
			print("T %4.0f %3.0f%% %s" % [s.time, s.goal.share() * 100.0, " | ".join(s.machines.map(func(m): return "%s (%d,%d) %s" % [m.kind.left(5), m.pos.x, m.pos.y, m.doing]))])
	out += " %s at %.0f; %s %.0f%%, trips %s, held up %s" % ["HELD" if s.held else "LOST", s.time, s.goal.id, s.goal.share() * 100.0, s.trucks().map(func(t): return t.trips), s.machines.map(func(m): return "%s %d%%" % [m.kind.left(5), 100.0 * m.held / maxf(m.held + m.working, 1.0)])]
	print(out)
	bot.site = null
	s.close()
	quit()
