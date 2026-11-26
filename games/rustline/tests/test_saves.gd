extends RefCounted
## Saves: a battle survives saving and loading (with its mission), a damaged file falls
## back to the backup and is set aside (never deleted), and a finished battle isn't kept to
## continue. Campaign progress: grades (the best kept), missions opening in order, unlocks,
## ranks after every two missions won, and damaged files.

const Battle := preload("res://scripts/rules/battle.gd")
const DB := preload("res://scripts/db.gd")
const PATH := "user://test_saves/battle.json"
const CAMPAIGN_PATH := "user://test_saves/campaign.json"
const Screens := preload("res://tests/test_campaign_screens.gd")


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
	# A mission's battle keeps its mission, commanders and ranks.
	var m := Battle.new()
	m.setup(DB.map("outpost"), DB.rules(), {"commanders": ["mira", "grist"], "ranks": [2, 1], "mission": "t02"})
	saves.save_battle(m)
	saves.load_saves()
	t.check(saves.battle_mission() == "t02", "a mission's save names its mission")
	var back := Battle.new()
	back.setup(DB.map("outpost"), DB.rules())
	back.from_dict(saves.data.battle)
	t.check(back.mission == "t02" and back.commanders[0] == "mira" and back.ranks[0] == 2, "and loads back with its commander and rank")
	_clean()
	saves.path = real_path
	saves.load_saves()
	await _campaign(t, saves)


func _campaign(t, saves: Node) -> void:
	var real_campaign: String = saves.campaign_path
	saves.campaign_path = CAMPAIGN_PATH
	Screens.use_fixture()
	saves.load_campaign()
	t.check(saves.progress.won.is_empty() and saves.unlocked_commanders() == ["vell"], "no progress at first: only the starting commander")
	t.check(saves.mission_state("t01") == "open" and saves.mission_state("t02") == "locked" and saves.mission_state("t03") == "locked", "only the first mission is open")
	var t01 := DB.mission("t01")
	t.check(saves.grade(t01, 12, 4) == "S" and saves.grade(t01, 12, 5) == "A" and saves.grade(t01, 16, 0) == "A" and saves.grade(t01, 17, 0) == "B", "grades: S within par, A within par + 4 rounds, else B")
	var r: Dictionary = saves.record_win(t01, "vell", 15, 2)
	t.check(r.grade == "A" and r.first and not r.new_best and r.unlocked == ["mira"] and int(r.rank) == 0, "a first win: its grade, who joined (%s)" % r)
	t.check(saves.mission_state("t01") == "won" and saves.mission_state("t02") == "open" and saves.mission_state("t03") == "locked", "winning opens the next mission")
	t.check(saves.unlocked_commanders() == ["vell", "mira"], "Mira joins")
	r = saves.record_win(t01, "vell", 20, 0)
	t.check(r.grade == "B" and not r.new_best and str(saves.best("t01").grade) == "A" and int(saves.best("t01").rounds) == 15, "a worse replay keeps the best grade")
	t.check(r.unlocked.is_empty() and int(saves.progress.wins_with.vell) == 1, "a replay unlocks nobody again and doesn't count toward rank")
	r = saves.record_win(t01, "vell", 10, 1)
	t.check(r.grade == "S" and r.new_best and str(saves.best("t01").grade) == "S", "a better replay is a new best")
	saves.record_win(DB.mission("t02"), "mira", 9, 0)
	t.check(saves.rank("mira") == 1 and saves.rank("vell") == 1, "one win: still rank 1")
	r = saves.record_win(DB.mission("t03"), "vell", 9, 0)
	t.check(int(r.rank) == 2 and saves.rank("vell") == 2, "two missions won with Vell: rank 2")
	for i in 4:
		r = saves.record_win({"id": "x%d" % i, "par": {"rounds": 10, "lost": 2}}, "vell", 9, 0)
		if i == 1:
			t.check(int(r.rank) == 3 and saves.rank("vell") == 3, "four wins: rank 3")
	t.check(saves.rank("vell") == 3 and int(r.rank) == 0 and int(saves.progress.wins_with.vell) == 6, "rank 3 is the highest")
	saves.load_campaign()
	t.check(str(saves.best("t01").grade) == "S" and saves.rank("vell") == 3 and saves.unlocked_commanders() == ["vell", "mira"] and saves.is_won("t03"), "progress comes back from the file")
	var raw := JSON.parse_string(FileAccess.get_file_as_string(CAMPAIGN_PATH)) as Dictionary
	t.check(int(raw.version) == 1 and raw.won is Dictionary and raw.unlocked is Array and raw.ranks is Dictionary and raw.wins_with is Dictionary, "the file is the contract's shape")

	# A damaged file: the backup loads, and the damaged one is set aside, never deleted.
	var file := FileAccess.open(CAMPAIGN_PATH, FileAccess.WRITE)
	file.store_string("{\"version\": 1, \"won\": [")
	file.close()
	saves.load_campaign()
	t.check(saves.is_won("t01") and saves.is_won("t03"), "a damaged campaign file falls back to the backup")
	saves.save_campaign()
	var kept := Array(DirAccess.get_files_at(ProjectSettings.globalize_path(CAMPAIGN_PATH.get_base_dir())))
	t.check(kept.any(func(n: String) -> bool: return n.begins_with("campaign.json.damaged-")), "the damaged campaign file is set aside")
	file = FileAccess.open(CAMPAIGN_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "won": {"t01": {"grade": "Z"}}, "unlocked": [], "ranks": {}, "wins_with": {}}))
	file.close()
	saves.load_campaign()
	t.check(str(saves.best("t01").get("grade", "")) == "S", "a file with a grade that can't be is damaged too")
	file = FileAccess.open(CAMPAIGN_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 99, "won": {}}))
	file.close()
	saves.load_campaign()
	t.check(saves.is_won("t01"), "a file from a newer version isn't read over the backup")
	_clean()
	saves.load_campaign()
	t.check(saves.progress.won.is_empty(), "no files: a fresh campaign")
	saves.campaign_path = real_campaign
	saves.load_campaign()
	Screens.use_fixture(false)
