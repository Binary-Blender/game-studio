extends RefCounted
## Records survive a restart, a broken file and a crash half way through saving, and the
## test never touches the player's own.

const PATH := "user://tests/records.json"


func _put(path: String, text: String) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(text)
	f.close()


func _wipe() -> void:
	for end: String in ["", ".bak", ".tmp"]:
		if FileAccess.file_exists(PATH + end):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + end))


func run(t) -> void:
	var records: Node = t.get_tree().root.get_node("Records")
	var real: String = records.path
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path("user://tests"))
	records.path = PATH
	_wipe()
	records.load_records()
	t.check(records.of("coral").best == 0 and records.aces == 0, "no file means no records")

	t.check(records.hole_done("coral", 1, 4), "a first score is a best")
	t.check(not records.hole_done("coral", 1, 5) and records.hole_done("coral", 1, 1), "only a lower one beats it")
	t.check(records.round_done("coral", [3, 1, 5]) and not records.round_done("coral", [3, 4, 5]), "the lowest card is kept")
	records.load_records()
	var c: Dictionary = records.of("coral")
	t.check(c.best == 9 and c.card == [3, 1, 5] and c.holes == [0, 1] and c.rounds == 2 and records.aces == 1, "it all loads back")

	# Every level keeps its own, and Easy is where the scores from before there were levels are.
	t.check(records.of("coral", 2).best == 0, "a best on Easy isn't one on Hard")
	t.check(records.round_done("coral", [5, 5, 5], 2) and records.hole_done("coral", 1, 6, 2), "Hard has bests of its own")
	records.load_records()
	t.check(records.of("coral").best == 9 and records.of("coral", 2).best == 15 and records.of("coral", 2).holes == [0, 6] and records.of("coral", 3).best == 0, "and they stay apart")

	# The last good copy steps in for a broken file.
	_put(PATH, '{"courses": {"cor')
	records.load_records()
	t.check(records.of("coral").best == 9, "a file cut short falls back to the backup")
	_put(PATH + ".bak", "nonsense")
	records.load_records()
	t.check(records.of("coral").best == 0, "two broken files start afresh, without a crash")

	_put(PATH, '{"version": 2, "courses": {"coral": {"best": -4, "card": [99, "x", null], "holes": 7, "rounds": "many"}, "silver": 3}, "aces": -1}')
	records.load_records()
	c = records.of("coral")
	t.check(c.best == 0 and c.card == [10, 0, 0] and c.holes == [] and c.rounds == 0 and records.aces == 0, "silly values are dropped, not trusted")
	t.check(not records.courses.has("silver"), "and so is a course that isn't one")

	# Three-hole cards from before 0.3.0 are put by; the best score on each hole carries on.
	_put(PATH, '{"version": 1, "courses": {"ember": {"best": 11, "card": [2, 4, 5], "holes": [2, 3, 5], "rounds": 4}}, "aces": 1}')
	records.load_records()
	c = records.of("ember")
	t.check(c.best == 0 and c.card == [] and c.holes == [2, 3, 5] and c.rounds == 4 and c.short.best == 11, "an old three-hole card doesn't beat a nine-hole one")
	t.check(records.round_done("ember", [3, 4, 5, 3, 4, 5, 3, 4, 5]), "so the first nine-hole round is a best")
	records.load_records()
	c = records.of("ember")
	t.check(c.best == 36 and c.card.size() == 9 and c.short.card == [2, 4, 5], "and both are kept")

	_wipe()
	records.path = real
	records.load_records()
	t.check(records.path == "user://records.json", "the real records path is restored")
