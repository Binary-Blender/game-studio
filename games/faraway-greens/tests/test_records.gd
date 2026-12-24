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

	# The last good copy steps in for a broken file.
	_put(PATH, '{"courses": {"cor')
	records.load_records()
	t.check(records.of("coral").best == 9, "a file cut short falls back to the backup")
	_put(PATH + ".bak", "nonsense")
	records.load_records()
	t.check(records.of("coral").best == 0, "two broken files start afresh, without a crash")

	_put(PATH, '{"courses": {"coral": {"best": -4, "card": [99, "x", null], "holes": 7, "rounds": "many"}, "silver": 3}, "aces": -1}')
	records.load_records()
	c = records.of("coral")
	t.check(c.best == 0 and c.card == [10, 0, 0] and c.holes == [] and c.rounds == 0 and records.aces == 0, "silly values are dropped, not trusted")
	t.check(not records.courses.has("silver"), "and so is a course that isn't one")

	_wipe()
	records.path = real
	records.load_records()
	t.check(records.path == "user://records.json", "the real records path is restored")
