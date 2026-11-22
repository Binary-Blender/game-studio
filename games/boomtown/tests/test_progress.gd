extends RefCounted
## Progress (best scores and stars) saves safely, survives a damaged file through its
## backup, unlocks levels in order, and never touches the player's real save.

const PATH := "user://test_saves/progress.json"
const DB := preload("res://scripts/db.gd")


func run(t) -> void:
	var progress: Node = t.get_tree().root.get_node("Progress")
	var real_path: String = progress.path
	var real_data: Dictionary = progress.data.duplicate(true)
	progress.path = PATH
	_clear()

	progress.load_progress()
	t.check(progress.data.levels.is_empty(), "no file means no progress")
	t.check(progress.unlocked(0) and not progress.unlocked(1), "only the first level is open at the start")
	t.check(progress.record("first_street", 2, 1000), "a first score is a new best")
	t.check(progress.unlocked(1), "a star on level 1 opens level 2")
	var after := str(DB.endless().unlock_after)
	var endless_index: int = DB.levels().size()
	t.check(not progress.unlocked(endless_index), "the endless mode starts locked")
	progress.record(after, 1, 10)
	t.check(progress.unlocked(endless_index), "a star on %s opens the endless mode" % after)
	t.check(not progress.record("first_street", 1, 500), "a lower score isn't a new best")
	t.check(progress.stars("first_street") == 2 and progress.best("first_street") == 1000, "best stars and score are both kept")
	progress.record("first_street", 3, 2000)

	progress.load_progress()
	t.check(progress.best("first_street") == 2000 and progress.stars("first_street") == 3, "progress loads back")
	t.check(FileAccess.file_exists(PATH + ".bak"), "the previous save is kept as .bak")
	t.check(not FileAccess.file_exists(PATH + ".tmp"), "no .tmp file is left behind")

	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{ half a sa")
	file.close()
	progress.load_progress()
	t.check(progress.best("first_street") == 1000, "a damaged save falls back to the backup")
	progress.record("factory_town", 1, 5)
	t.check(FileAccess.get_file_as_string(PATH + ".damaged") == "{ half a sa", "saving after a damaged load sets the damaged file aside, not deletes it")

	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string('{"version": 1, "levels": {"first_street": {"stars": 9, "best": -5}}}')
	file.close()
	progress.load_progress()
	t.check(progress.stars("first_street") == 3 and progress.best("first_street") == 0, "out-of-range values are clamped")

	# One wrong-typed value must not lose everything, and must not cost the backup.
	_clear()
	progress.load_progress()
	progress.record("first_street", 2, 700)
	progress.record("first_street", 3, 900)   # .bak now holds the 700 save
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string('{"version": 1, "levels": {"first_street": {"stars": null, "best": 100}}}')
	file.close()
	progress.load_progress()
	t.check(progress.best("first_street") == 700 and progress.stars("first_street") == 2, "a save with a null value falls back to the backup")
	progress.record("factory_town", 1, 50)
	var bak := FileAccess.get_file_as_string(PATH + ".bak")
	t.check(bak.contains("700"), "saving after a damaged load keeps the good backup")
	progress.load_progress()
	t.check(progress.best("first_street") == 700 and progress.best("factory_town") == 50, "and the new save has everything")

	# A save interrupted between its two renames leaves only .tmp and .bak.
	DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH), ProjectSettings.globalize_path(PATH + ".tmp"))
	progress.load_progress()
	t.check(progress.best("factory_town") == 50, "an interrupted save is recovered from .tmp")

	# Top scores: best first, five at most, and where a new run landed.
	_clear()
	progress.load_progress()
	for score in [300, 900, 100, 700, 500, 200]:
		progress.record("first_street", 1, score)
	var scores: Array = progress.top("first_street").map(func(e: Dictionary) -> int: return e.score)
	t.check(scores == [900, 700, 500, 300, 200], "the top five, best first (%s)" % [scores])
	progress.record("first_street", 2, 800)
	t.check(progress.last_rank == 2, "a new score says where it landed (2nd)")
	progress.record("first_street", 1, 50)
	t.check(progress.last_rank == 0, "a score below the top five doesn't land")
	t.check(progress.top("first_street")[0].date.length() == 10, "each entry is dated")
	progress.load_progress()
	t.check(progress.top("first_street").size() == 5, "top scores load back")

	# Equal scores: the new one ranks after the older ones, and one that falls off the
	# table ranks 0, even though it looks identical.
	_clear()
	progress.load_progress()
	for i in 5:
		progress.record("first_street", 1, 500)
	t.check(progress.last_rank == 5, "a fifth equal score ranks 5th")
	progress.record("first_street", 1, 500)
	t.check(progress.last_rank == 0, "a sixth equal score doesn't land, so it isn't highlighted")
	var odd := FileAccess.open(PATH, FileAccess.WRITE)
	odd.store_string('{"version": 2, "levels": {"first_street": {"stars": 1, "best": 100, "top": [{"score": 900, "stars": 1, "date": ""}]}}}')
	odd.close()
	progress.load_progress()
	t.check(progress.best("first_street") == 900, "a best that disagrees with the top table is raised to match it")

	# A version-1 save (no top scores) loads, with its best as the only entry.
	var old := FileAccess.open(PATH, FileAccess.WRITE)
	old.store_string('{"version": 1, "levels": {"first_street": {"stars": 2, "best": 1234}}}')
	old.close()
	progress.load_progress()
	t.check(progress.best("first_street") == 1234 and progress.top("first_street").size() == 1 and progress.top("first_street")[0].score == 1234, "an old save keeps its best as its only top score")

	_clear()
	progress.path = real_path
	progress.data = real_data
	t.check(progress.path == "user://saves/progress.json", "the real save path is restored")


func _clear() -> void:
	for suffix in ["", ".bak", ".tmp", ".damaged"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))
