extends RefCounted
## The high-score table (autoload/records.gd): best first, ten at most, survives a
## restart, falls back to the backup when the file is broken, and the test never touches
## the player's own records.

const PATH := "user://test_saves/records.json"


func run(t) -> void:
	var records: Node = t.get_tree().root.get_node("Records")
	var real: String = records.path
	records.path = PATH
	records.delete_files()
	records.load_records()
	t.check(records.scores.is_empty() and records.best() == 0 and records.reached == 1, "no file: an empty table")
	t.check(records.record(1000, "normal", 1, false) == 0, "the first score goes to the top")
	t.check(records.record(5000, "hard", 1, true) == 0, "a better one goes above it")
	t.check(records.record(3000, "easy", 1, false) == 1, "one in between lands between")
	t.check(records.best() == 5000, "the best is on top")
	for i in 12:
		records.record(100 + i, "normal", 1, false)
	t.check(records.scores.size() == 10, "the table keeps ten")
	t.check(records.record(1, "normal", 1, false) == -1, "a score too low for the table isn't added")
	t.check(records.record(0, "normal", 1, false) == -1, "nor is zero")
	records.load_records()
	t.check(records.scores.size() == 10 and records.best() == 5000, "the table survives a restart")
	t.check(str(records.scores[0].difficulty) == "hard" and records.scores[0].cleared, "with each score's details")

	# A broken file: the backup is used.
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	records.load_records()
	t.check(records.scores.size() == 10, "a broken file falls back to the backup")
	records.delete_files()
	var g := FileAccess.open(PATH, FileAccess.WRITE)
	g.store_string(JSON.stringify({"scores": [{"score": -50, "difficulty": "silly", "stage": 99}], "reached": 40}))
	g.close()
	records.load_records()
	t.check(records.scores.size() == 1 and int(records.scores[0].score) == 0 and records.scores[0].difficulty == "normal" and int(records.scores[0].stage) == 8, "odd values are clamped")
	t.check(records.reached == 8, "and so is the stage reached")

	records.delete_files()
	records.path = real
	records.load_records()
	t.check(records.path == "user://records.json", "the real records path is restored")
