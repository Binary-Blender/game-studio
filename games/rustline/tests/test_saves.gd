extends RefCounted
## Saves: a battle survives saving and loading, a damaged file falls back to the backup and
## is set aside (never deleted), and a finished battle isn't kept to continue.

const Battle := preload("res://scripts/rules/battle.gd")
const DB := preload("res://scripts/db.gd")
const PATH := "user://test_saves/battle.json"


func _clean() -> void:
	var dir := ProjectSettings.globalize_path(PATH.get_base_dir())
	for name in DirAccess.get_files_at(dir):
		DirAccess.remove_absolute(dir.path_join(name))


func run(t) -> void:
	var saves: Node = t.get_tree().root.get_node("Saves")
	var real_path: String = saves.path
	saves.path = PATH
	_clean()
	saves.load_saves()
	t.check(not saves.has_battle(), "no battle at first")
	var b := Battle.new()
	b.setup(DB.map("outpost"), DB.rules())
	b.move_unit(b.unit_at(Vector2i(2, 11)), Vector2i(4, 9))
	b.end_turn()
	b.end_turn()
	saves.save_battle(b)
	saves.load_saves()
	t.check(saves.has_battle() and int(saves.data.battle.round) == 2, "a saved battle comes back")
	b.end_turn()
	saves.save_battle(b)
	# Damage the main file: the backup (the round-2 save) loads, and the damaged file is kept.
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	file.store_string("{ not json")
	file.close()
	saves.load_saves()
	t.check(saves.has_battle() and int(saves.data.battle.round) == 2, "a damaged save falls back to the backup")
	saves.save_battle(b)
	var kept := DirAccess.get_files_at(ProjectSettings.globalize_path(PATH.get_base_dir()))
	t.check(Array(kept).any(func(n: String) -> bool: return n.contains(".damaged-")), "the damaged file is set aside, not deleted")
	b._finish(0, "commander")
	saves.save_battle(b)
	saves.load_saves()
	t.check(not saves.has_battle(), "a finished battle isn't kept to continue")
	_clean()
	saves.path = real_path
	saves.load_saves()
