extends SceneTree
## Balance runner: the bot plays careers haul by haul, shopping in between.
## Prints, per haul, the result and where the damage came from.
## godot --headless --path <project> --script res://tests/balance.gd

const Bot := preload("res://sim/bot.gd")
const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Sim := preload("res://sim/sim.gd")

const RUNS := 3
const HAULS := 7


func _initialize() -> void:
	var t0 := Time.get_ticks_msec()
	for run in RUNS:
		var c := Career.fresh(run + 11)
		print("=== run %d" % run)
		var tries := 0
		while c.haul_index <= HAULS and tries < HAULS * 3:
			tries += 1
			Bot.shop(c)
			var snap := c.to_dict()
			var h := c.haul()
			var sim := Sim.new(h, c.build_vehicle(), run * 100 + tries)
			var bot := Bot.new()
			var taken := {}   # "player<-scrapper/bullet" -> dmg
			var min_car := 1.0
			while not sim.finished and sim.time < 600.0:
				bot.tick(sim)
				sim.step()
				for e in sim.take_events():
					if e["t"] == "hit":
						var v := sim.get_v(e["id"])
						if v == null or v.team == Defs.TEAM_RAIDER:
							continue
						var who := "car" if v.team == Defs.TEAM_PLAYER else "rig"
						var key := "%s<-%s/%s" % [who, e["by"], e["kind"]]
						taken[key] = float(taken.get(key, 0.0)) + float(e["dmg"])
				if not sim.player.dead:
					min_car = minf(min_car, sim.player.structure / sim.player.structure_max)
			var rigs := ""
			for t in sim.trucks:
				rigs += "%d%% " % int(100.0 * t.structure / t.structure_max)
			var line := "haul %d %-8s %-12s %3.0fs kills %2d  car low %3d%%  rigs %s chassis %s mass %d/%d $%d" % [
				h.index, h.threat(), sim.result, sim.time, sim.kills, int(min_car * 100.0), rigs,
				c.chassis, c.load_used(), c.load_cap(), c.money]
			print(line)
			var keys := taken.keys()
			keys.sort()
			var parts: Array = []
			for k in keys:
				parts.append("%s %.0f" % [k, taken[k]])
			print("      " + ", ".join(parts))
			if sim.result == "delivered":
				c.settle(sim)
			else:
				var failed := c.failed + 1
				c = Career.from_dict(snap)
				c.failed = failed
		print("run %d: reached haul %d, %d failures" % [run, c.haul_index, c.failed])
	print("took %.1fs" % ((Time.get_ticks_msec() - t0) / 1000.0))
	quit(0)
