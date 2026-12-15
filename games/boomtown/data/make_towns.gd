extends SceneTree
## Makes data/towns.json: each 500 Towns town's [seed, target, par].
##   godot --headless --path games/boomtown -s res://data/make_towns.gd
## Rerun it after changing "towns" in data/levels.json, the rules in data/buildings.json,
## the map maker or the bot: tests/test_walkthrough.gd replays a sample of towns and fails
## if any no longer matches this file.
##
## For each town the walkthrough bot plays the whole clock with no target. The target is
## the population it had at `par_fraction` of the clock (rounded down to 10), and par is
## when it first reached that, so the bot always wins with time to spare. A town where
## the bot doesn't reach `min_target` is thrown away and the next seed tried.

const Towns := preload("res://scripts/city/towns.gd")
const DB := preload("res://scripts/db.gd")


func _init() -> void:
	var rows := []
	var thrown := 0
	var started := Time.get_ticks_msec()
	for town in range(1, Towns.count() + 1):
		var made := []
		for attempt in 20:
			var seed_value := Towns.seed_for(town, attempt)
			made = Towns.par_for(Towns.raw_level(town, seed_value), seed_value)
			if not made.is_empty():
				break
			thrown += 1
		if made.is_empty():
			push_error("town %d: no seed worked" % town)
			quit(1)
			return
		rows.append(made)
		if town % 50 == 0:
			print("town %d: seed %d, target %d, par %.2f s  (%d s so far)" % [town, made[0], made[1], made[2], (Time.get_ticks_msec() - started) / 1000])
	var out := {
		"_comment": "Made by data/make_towns.gd; don't edit by hand. One row per town, town 1 first: [seed, population target, par in seconds]. See scripts/city/towns.gd.",
		"towns": rows,
	}
	var file := FileAccess.open("res://data/towns.json", FileAccess.WRITE)
	file.store_string(JSON.stringify(out, "", false) + "\n")
	file.close()
	print("wrote %d towns (%d maps thrown away)" % [rows.size(), thrown])
	quit()
