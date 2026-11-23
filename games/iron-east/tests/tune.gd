extends SceneTree
## Not a test: prints how the walkthrough bot's railroad does, quarter by quarter.
##   godot --headless --path games/iron-east -s res://tests/tune.gd -- [quarters] [seed]

const World := preload("res://scripts/rail/world.gd")
const Bot := preload("res://scripts/rail/bot.gd")


func _init() -> void:
	var args := OS.get_cmdline_user_args()
	var quarters := int(args[0]) if args.size() > 0 else 24
	var seed_value := int(args[1]) if args.size() > 1 else 1
	var world := World.new()
	world.setup(JSON.parse_string(FileAccess.get_file_as_string("res://data/map.json")), JSON.parse_string(FileAccess.get_file_as_string("res://data/rules.json")), seed_value)
	var bot := Bot.new()
	var seen := 0
	while world.history.size() < quarters and world.state == "playing":
		bot.act(world, World.TICK)
		world.update(World.TICK)
		for e: Dictionary in world.events.slice(seen):
			match e.kind:
				"built": print("  built %s-%s for %.0f" % [world.cities[world.lines[e.line].a].name, world.cities[world.lines[e.line].b].name, e.cost])
				"quarter":
					var r: Dictionary = e.report
					print("%d Q%d  rev %6.1f  cost %5.1f  profit %6.1f  cash %6.1f  bonds %d  price %5.2f  trains %d  annual %6.1f streak %d" % [r.year, r.quarter, r.revenue, r.costs, r.profit, world.cash, world.bonds, world.price, world.trains.size(), world.annual_profit(), world.profit_streak()])
				"region": print("  ** opened %s (+%.0f)" % [world.map.regions[e.region].name, e.investment])
				"bankrupt": print("  !! BANKRUPT")
				"emergency_bond": print("  emergency bond")
		seen = world.events.size()
	print("final: state %s, fortune %.1f, regions %d" % [world.state, world.fortune(), world.unlocked])
	quit()
