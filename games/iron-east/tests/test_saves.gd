extends RefCounted
## The railroad's save (autoload/saves.gd), always on a test file, never the player's:
## saving and loading a railroad and its checkpoint, a fresh start, the top fortunes, and
## damage: a broken main file falls back to the .bak and is set aside, never deleted.

const World := preload("res://scripts/rail/world.gd")
const DB := preload("res://scripts/db.gd")
const PATH := "user://test_saves/railroad.json"


func run(t) -> void:
	var saves: Node = t.get_tree().root.get_node("Saves")
	var real_path: String = saves.path
	saves.path = PATH
	_clean()
	saves.load_saves()
	t.check(not saves.has_railroad() and saves.data.top.is_empty(), "no file: no railroad, no fortunes")

	var world := World.new()
	world.setup(DB.map(), DB.rules(), 3)
	saves.save_railroad(world, true)
	world.build_line(0, 1)
	world.cash = 77.0
	saves.save_railroad(world)
	saves.load_saves()
	t.check(saves.has_railroad() and saves.data.railroad.lines.size() == 1 and is_equal_approx(float(saves.data.railroad.cash), 77.0), "the railroad saves and loads")
	t.check(saves.data.checkpoint.lines.is_empty(), "the checkpoint stays where it was taken")

	# The best fortunes: each railroad once, at its peak.
	var first := _railroad("aaa", 120.0, 1831)
	t.check(saves.record_fortune(first) and saves.last_rank == 1, "a first fortune is the best")
	t.check(not saves.record_fortune(_railroad("bbb", 80.0, 1832)) and saves.last_rank == 2, "a smaller one ranks second")
	first.peak_fortune = 300.0
	saves.record_fortune(first)
	t.check(saves.data.top.size() == 2 and is_equal_approx(saves.best_fortune(), 300.0), "the same railroad doing better replaces its own entry")
	first.peak_fortune = 50.0
	saves.record_fortune(first)
	t.check(saves.data.top.size() == 2 and is_equal_approx(saves.best_fortune(), 300.0), "and never lowers it (trying again after a bankruptcy)")
	for i in 5:
		saves.record_fortune(_railroad("r%d" % i, 1.0 + i, 1830))
	t.check(saves.data.top.size() == 5, "only the top five are kept")
	t.check(not saves.record_fortune(_railroad("tiny", 0.5, 1830)) and saves.last_rank == 0, "a fortune below the top five isn't listed")

	# A bankrupt railroad is never kept to continue: the checkpoint is.
	var sunk := World.new()
	sunk.setup(DB.map(), DB.rules(), 4)
	saves.save_railroad(sunk, true)
	sunk.build_line(0, 1)
	sunk.state = "bankrupt"
	saves.save_railroad(sunk)
	t.check(saves.data.railroad.state == "playing" and saves.data.railroad.lines.is_empty(), "saving a bankrupt railroad keeps the checkpoint to continue")
	var file_data: Dictionary = saves.data.duplicate(true)
	file_data.railroad = sunk.to_dict()
	var raw := FileAccess.open(PATH, FileAccess.WRITE)
	raw.store_string(JSON.stringify(file_data))
	raw.close()
	saves.load_saves()
	t.check(saves.data.railroad.state == "playing" and saves.data.railroad.lines.is_empty(), "a bankrupt railroad in an old file loads as its checkpoint")
	var future: Dictionary = saves.data.duplicate(true)
	future.railroad.layout = 99
	var future_file := FileAccess.open(PATH, FileAccess.WRITE)
	future_file.store_string(JSON.stringify(future))
	future_file.close()
	t.check(saves._read(PATH) == null, "a railroad saved on a newer map layout (a downgrade) isn't loaded without its track")

	saves.forget_railroad()
	saves.load_saves()
	t.check(not saves.has_railroad() and saves.data.checkpoint == null and saves.data.top.size() == 5, "a fresh start forgets the railroad, not the fortunes")

	# Damage: the main file broken, the previous one (.bak) loads instead.
	saves.save_railroad(world)
	saves.save_railroad(world)
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	saves.load_saves()
	t.check(saves.has_railroad(), "a damaged save falls back to the backup")
	saves.save_railroad(world)
	t.check(_damaged().size() == 1, "the damaged file is set aside, not deleted")
	var hand_edited := {"version": 1, "railroad": {"cash": "lots"}, "checkpoint": null, "top": []}
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(hand_edited))
	file.close()
	saves.load_saves()
	t.check(saves.has_railroad() and typeof(saves.data.railroad.cash) != TYPE_STRING, "a save with a broken railroad is refused (the backup loads)")
	var bad_top := {"version": 1, "railroad": null, "checkpoint": null, "top": [{"fortune": "big"}]}
	file = FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify(bad_top))
	file.close()
	saves.load_saves()
	t.check(saves.data.top.size() == 5, "a malformed fortunes list counts as damage too")

	_clean()
	saves.path = real_path
	saves.load_saves()
	t.check(saves.path == "user://saves/railroad.json", "the real save path is restored")


func _railroad(run: String, peak: float, year: int) -> World:
	var w := World.new()
	w.setup(DB.map(), DB.rules(), 1)
	w.run_id = run
	w.peak_fortune = peak
	w.peak_year = year
	return w


func _damaged() -> Array:
	var folder := ProjectSettings.globalize_path(PATH.get_base_dir())
	return Array(DirAccess.get_files_at(folder)).filter(func(f: String) -> bool: return f.begins_with(PATH.get_file() + ".damaged"))


func _clean() -> void:
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))
	if DirAccess.dir_exists_absolute(ProjectSettings.globalize_path(PATH.get_base_dir())):
		for f: String in _damaged():
			DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH.get_base_dir()).path_join(f))
