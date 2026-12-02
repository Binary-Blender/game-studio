extends SceneTree
## Quick look at the swarm: the bot plays haul N with a stock career car on several seeds.
## Prints pack size over time and where the damage came from.

const Bot := preload("res://sim/bot.gd")
const Career := preload("res://sim/career.gd")
const Defs := preload("res://sim/defs.gd")
const Sim := preload("res://sim/sim.gd")

const SEEDS := 5


func _initialize() -> void:
	for idx in [1]:
		for sd in SEEDS:
			var c := Career.fresh(sd + 1)
			c.haul_index = idx
			if idx > 1:
				c.money = 6000 * idx
				Bot.shop(c)
			var h := c.haul()
			var sim := Sim.new(h, c.build_vehicle(), sd + 1)
			var bot := Bot.new()
			var taken := {}
			var alive_sum := 0.0
			var alive_n := 0
			var alive_max := 0
			var min_car := 1.0
			while not sim.finished and sim.time < 600.0:
				bot.tick(sim)
				sim.step()
				if int(sim.time * 60.0) % 30 == 0:
					var a := sim.raiders().size()
					alive_sum += a
					alive_n += 1
					alive_max = maxi(alive_max, a)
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
			print("haul %d seed %d %-10s %3.0fs kills %2d chain %d pack avg %.1f max %d car low %3d%% rigs %s %s $%d" % [
				idx, sd + 1, sim.result, sim.time, sim.kills, sim.best_chain, alive_sum / maxf(1.0, alive_n), alive_max,
				int(min_car * 100.0), rigs, c.chassis, sim.bounty])
			var keys := taken.keys()
			keys.sort()
			var parts: Array = []
			for k in keys:
				parts.append("%s %.0f" % [k, taken[k]])
			print("      " + ", ".join(parts))
	quit(0)
