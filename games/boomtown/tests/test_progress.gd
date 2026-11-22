extends RefCounted
## Progress (best scores and stars) saves safely, survives a damaged file through its
## backup, unlocks levels in order, and never touches the player's real save.

const PATH := "user://test_saves/progress.json"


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

	_clear()
	progress.path = real_path
	progress.data = real_data
	t.check(progress.path == "user://saves/progress.json", "the real save path is restored")


func _clear() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))
