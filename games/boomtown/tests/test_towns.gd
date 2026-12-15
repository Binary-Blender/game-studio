extends RefCounted
## 500 Towns (scripts/city/towns.gd): every town is in the table and has its own name and
## map, the same number always makes the same town, the ladder gets harder, the skip-ahead
## rule goes by the clock and tightens up the ladder, progress saves and survives old and
## damaged saves, the screens play a town through, and (the slow part) the bot replays a
## spread of towns and must hit exactly the target and par in data/towns.json, so the
## table can't silently go stale when the rules, the map maker or the bot change.

const DB := preload("res://scripts/db.gd")
const Towns := preload("res://scripts/city/towns.gd")
const City := preload("res://scripts/city/city.gd")
const Bot := preload("res://scripts/city/bot.gd")
const PATH := "user://test_saves/towns.json"
## Towns the bot replays: the first few, every trouble's first town, and a spread to the top.
const REPLAYED := [1, 2, 3, 4, 30, 60, 137, 250, 333, 421, 499, 500]


func run(t) -> void:
	_table(t)
	_ladder(t)
	_jumps(t)
	await _progress(t)
	await _screens(t)
	_replay(t)


func _table(t) -> void:
	var table := DB.town_table()
	var n := Towns.count()
	t.check(n == 500 and table.size() == n, "the table has a row for each of the %d towns (%d)" % [n, table.size()])
	var names := {}
	var seeds := {}
	var kinds := {}
	var ok_rows := true
	var ok_land := true
	for town in range(1, n + 1):
		var row: Array = table[town - 1]
		var time := float(Towns.settings().time)
		ok_rows = ok_rows and row.size() == 3 and int(row[1]) >= int(Towns.settings().min_target) and float(row[2]) > 0.0 and float(row[2]) <= time - 20.0
		seeds[int(row[0])] = true
		var level := Towns.level(town)
		names[str(level.name)] = true
		kinds[level.kind] = int(kinds.get(level.kind, 0)) + 1
		for entry: Array in level.entries:
			ok_land = ok_land and str(level.terrain[int(entry[1])])[int(entry[0])] == "." and (int(entry[0]) == 0 or int(entry[0]) == 15)
	t.check(ok_rows, "every row is [seed, a target of at least min_target, a par that leaves 20 s or more]")
	t.check(seeds.size() == n, "every town has its own seed")
	t.check(names.size() == n, "every town has its own name (%d different)" % names.size())
	t.check(ok_land, "every town's highways are on land at the west and east edges")
	t.check(kinds.size() == 5 and kinds.values().min() >= 50, "all five kinds of land turn up, each at least 50 times (%s)" % [kinds])
	var first := Towns.level(37)
	var again := Towns.level(37)
	t.check(first.terrain == again.terrain and first.name == again.name and first.seed == again.seed, "the same town number makes the same town")
	t.check(Towns.level(0).town == 1 and Towns.level(9999).town == n, "town numbers outside the ladder are clamped")


func _ladder(t) -> void:
	var s := Towns.settings()
	t.check(Towns.trouble_for(1).is_empty(), "town 1 has no trouble")
	t.check(Towns.trouble_for(int(s.fires.from)) == ["fires"], "fires start at town %d" % int(s.fires.from))
	t.check(Towns.trouble_for(int(s.jams.from)) == ["fires", "blackouts", "jams"], "by town %d there's every trouble" % int(s.jams.from))
	var low := Towns.level(int(s.jams.from))
	var high := Towns.level(Towns.count())
	t.check(high.fires.every < low.fires.every and high.jams.every < low.jams.every, "trouble comes more often up the ladder")
	t.check(high.coins < Towns.level(1).coins, "towns start with fewer coins up the ladder")
	var early := 0.0
	var late := 0.0
	for town in range(1, 51):
		early += float(DB.town_table()[town - 1][2]) / float(s.time)
		late += float(DB.town_table()[Towns.count() - town][2]) / float(s.time)
	t.check(late > early + 0.25 * 50, "par leaves less spare time near the top (%.2f vs %.2f of the clock)" % [late / 50.0, early / 50.0])
	var twin_early := false
	for town in range(1, int(s.twin_from) + 1):
		twin_early = twin_early or Towns.level(town).kind == "twin"
	t.check(not twin_early, "no two-river towns in the first %d" % int(s.twin_from))


func _jumps(t) -> void:
	var time := 180.0
	var par := 100.0
	t.check(Towns.jump(time - par, time, par, 1) == 1, "finishing at par moves you up one town")
	t.check(Towns.jump(time - par - 30.0, time, par, 1) == 1, "finishing after par still moves you up one")
	t.check(Towns.jump(time - par * 0.5, time, par, 1) == 5, "finishing in half of par skips five")
	var times := Towns.jump_times(par, 1)
	var fives: Array = times[0]
	t.check(int(fives[0]) == 5, "the fastest jump is listed first")
	# The clock as shown: finishing with the shown time to spare earns the jump; a
	# second less doesn't.
	var needed := ceilf(time - float(fives[1]) - 0.001)
	t.check(Towns.jump(needed - 0.5, time, par, 1) == 5, "the clock showing %d s left at the finish earns five" % int(needed))
	t.check(Towns.jump(needed - 1.0, time, par, 1) < 5, "a second less doesn't")
	var high := Towns.count()
	t.check(Towns.jump(time - par * 0.69, time, par, 1) == 5 and Towns.jump(time - par * 0.69, time, par, high) < 5, "the same speed skips fewer towns near the top")


func _progress(t) -> void:
	var progress: Node = t.get_tree().root.get_node("Progress")
	var real_path: String = progress.path
	var real_data: Dictionary = progress.data.duplicate(true)
	progress.path = PATH
	_clear()
	progress.load_progress()
	t.check(progress.town() == 1 and int(progress.data.towns.built) == 0, "the ladder starts at town 1")
	var towns_index := DB.levels().size() + 1
	t.check(not progress.unlocked(towns_index), "500 Towns starts locked")
	progress.record(str(Towns.settings().unlock_after), 1, 10)
	t.check(progress.unlocked(towns_index), "a star on %s opens 500 Towns" % Towns.settings().unlock_after)
	progress.record_town(1, 3)
	t.check(progress.town() == 4 and int(progress.data.towns.highest) == 4 and int(progress.data.towns.built) == 1, "building town 1 with a jump of 3 moves to town 4")
	progress.load_progress()
	t.check(progress.town() == 4, "the ladder loads back")
	progress.record_town(498, 5)
	t.check(progress.town() == Towns.count() and not progress.data.towns.done, "a jump never goes past the last town")
	progress.record_town(Towns.count(), 2)
	t.check(progress.town() == Towns.count() and progress.data.towns.done, "building the last town finishes the ladder, and stays on it")

	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string('{"version": 2, "levels": {"boomtown": {"stars": 1, "best": 10, "top": []}}}')
	file.close()
	progress.load_progress()
	t.check(progress.stars("boomtown") == 1 and progress.town() == 1, "a version-2 save loads, starting the ladder at town 1")
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string('{"version": 3, "levels": {}, "towns": {"town": 9999, "highest": 3, "built": -4, "done": false}}')
	file.close()
	progress.load_progress()
	t.check(progress.town() == Towns.count() and int(progress.data.towns.highest) == Towns.count() and int(progress.data.towns.built) == 0, "out-of-range town values are clamped")
	progress.record_town(Towns.count(), 1)   # a good .bak to fall back on
	progress.record_town(Towns.count(), 1)
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string('{"version": 3, "levels": {}, "towns": {"town": "seven"}}')
	file.close()
	progress.load_progress()
	t.check(progress.data.towns.done and int(progress.data.towns.built) >= 1, "a damaged towns entry falls back to the backup")
	_clear()
	progress.path = real_path
	progress.data = real_data


func _screens(t) -> void:
	const Main := preload("res://scripts/main.gd")
	var progress: Node = t.get_tree().root.get_node("Progress")
	var real_path: String = progress.path
	var real_data: Dictionary = progress.data.duplicate(true)
	progress.path = PATH
	_clear()
	progress.load_progress()
	progress.record(str(Towns.settings().unlock_after), 1, 10)
	var main: Node = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	var card: Button = main.screen.cards[-1]
	t.check(not card.disabled, "with a star on %s the 500 Towns card is open" % Towns.settings().unlock_after)
	card.pressed.emit()
	await t.get_tree().process_frame
	var game: Control = main.screen
	t.check(game.towns() and game.town == 1 and game.phase == "intro", "the card opens town 1's intro")
	t.check(int(game.city.level.target) == int(DB.town_table()[0][1]), "town 1 is played with its target from the table")
	game.begin()
	# Win it well inside par: a jump of more than one.
	game.city.time_left = float(game.level.time) - float(game.level.par) * 0.5
	game.city.state = "won"
	game._process(0.1)
	game._process(2.0)
	t.check(game.town_jump == 5 and progress.town() == 6, "winning in half of par moves the ladder up five towns (to %d)" % progress.town())
	t.check(game._overlay != null and _has_text(game._overlay, "Up 5 towns!"), "the results say how far you moved up")
	game.finished.emit("next")
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.towns() and game.town == 6, "Next town plays town 6")
	game.begin()
	game.city.time_left = 0.0
	game.city.update(0.1)
	game._process(0.1)
	game._process(2.0)
	t.check(game.city.state == "lost" and progress.town() == 6, "running out of time leaves the ladder where it was")
	t.check(_has_text(game._overlay, "Try again"), "and offers to try the same town again")
	game.finished.emit("retry")
	await t.get_tree().process_frame
	t.check(main.screen.town == 6, "Try again plays the same town")
	main.screen.finished.emit("levels")
	await t.get_tree().process_frame
	t.check(_has_text(main.screen.cards[-1], "Next: town 6"), "the title's card says which town is next")
	main.queue_free()
	await t.get_tree().process_frame
	_clear()
	progress.path = real_path
	progress.data = real_data


## The bot replays a spread of towns: each must be won at exactly the table's par, with
## the table's target, and the bot (who is par) moves up one town.
func _replay(t) -> void:
	for town: int in REPLAYED:
		var level := Towns.level(town)
		var city := City.new()
		city.setup(level, DB.buildings(), int(level.seed))
		Bot.play(city, float(level.time) + 1.0)
		var made := Towns.par_for(Towns.raw_level(town, int(level.seed)), int(level.seed))
		print("NOTE town %d %s (%s, %s): %s at %.2f s, par %.2f, target %d" % [town, level.name, level.kind, ", ".join(Towns.trouble_for(town)), city.state, city.elapsed, float(level.par), int(level.target)])
		t.check(city.state == "won", "town %d can be won (the bot built it)" % town)
		t.check(absf(city.elapsed - float(level.par)) < 0.01 and _same_row(made, DB.town_table()[town - 1]), "town %d still matches data/towns.json (rerun data/make_towns.gd if the rules, map maker or bot changed)" % town)
		t.check(Towns.jump(city.time_left, float(level.time), float(level.par), town) == 1, "town %d: the bot, finishing at par, moves up one" % town)


## A fresh [seed, target, par] against the table's (JSON loads every number as a float).
func _same_row(made: Array, row: Array) -> bool:
	return made.size() == 3 and int(made[0]) == int(row[0]) and int(made[1]) == int(row[1]) and absf(float(made[2]) - float(row[2])) < 0.01


func _has_text(node: Node, text: String) -> bool:
	if (node is Label or node is Button) and node.text.contains(text):
		return true
	for child in node.get_children():
		if _has_text(child, text):
			return true
	return false


func _clear() -> void:
	for suffix in ["", ".bak", ".tmp", ".damaged"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))
