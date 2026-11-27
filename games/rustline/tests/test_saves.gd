extends RefCounted
## Saves: a battle survives saving and loading (with its mission), a damaged file falls
## back to the backup and is set aside (never deleted), and a finished battle isn't kept to
## continue. Campaign progress: grades (the best kept), missions opening in order, unlocks,
## ranks after every two missions won, and damaged files. A skirmish's settings in the
## battle save (0.8's theme and enemy, the ground the same in every theme); the skirmish
## score and the top fives (best first, the place returned, theme and enemy recorded,
## damaged files).

const Battle := preload("res://scripts/rules/battle.gd")
const DB := preload("res://scripts/db.gd")
const PATH := "user://test_saves/battle.json"
const CAMPAIGN_PATH := "user://test_saves/campaign.json"
const SKIRMISH_PATH := "user://test_saves/skirmish.json"
const Saves := preload("res://autoload/saves.gd")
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
	# A mission whose map has changed since the save (a retuned map) isn't offered to continue.
	var moved: Dictionary = saves.data.battle.duplicate(true)
	t.check(saves._ground_unchanged(moved), "a mission's save matches its map as shipped")
	moved.ground = int(moved.ground) + 1
	t.check(not saves._ground_unchanged(moved), "a mission save on changed ground can't continue")
	moved.erase("ground")
	t.check(saves._ground_unchanged(moved), "a save from before the fingerprint continues")
	# A skirmish keeps its settings (not its map); older saves and malformed ones.
	var sk := Battle.new()
	var settings := {"seed": 4242, "size": "small", "style": "ridges", "difficulty": "hard"}
	sk.setup(DB.skirmish_map(4242, "small", "ridges"), DB.rules(), {"commanders": ["vell", "grist"], "skirmish": settings})
	t.check(sk.skirmish == settings and sk.to_dict().skirmish == settings, "a skirmish's settings are in to_dict()")
	saves.save_battle(sk)
	saves.load_saves()
	t.check(saves.has_battle() and str(saves.data.battle.map) == "skirmish" and int(saves.data.battle.skirmish.seed) == 4242, "and in the save, with the map named skirmish")
	var sk_back := Battle.new()
	sk_back.setup(DB.skirmish_map(4242, "small", "ridges"), DB.rules())
	sk_back.from_dict(saves.data.battle)
	t.check(sk_back.skirmish.size == "small" and int(sk_back.skirmish.seed) == 4242 and sk_back.skirmish.difficulty == "hard", "from_dict() restores them")
	var plain := Battle.new()
	plain.setup(DB.map("outpost"), DB.rules())
	var old := plain.to_dict()
	t.check(plain.skirmish.is_empty() and Battle.valid_save(old), "a battle without settings saves {}")
	old.erase("skirmish")
	t.check(Battle.valid_save(old), "a save from before 0.5 (no skirmish) is valid")
	var restored := Battle.new()
	restored.setup(DB.map("outpost"), DB.rules())
	restored.from_dict(old)
	t.check(restored.skirmish.is_empty(), "and loads without settings")
	var bad := sk.to_dict()
	bad.skirmish = {"seed": "x", "size": "small", "style": "ridges", "difficulty": "hard"}
	t.check(not Battle.valid_save(bad), "a malformed skirmish setting isn't loaded")
	bad.skirmish = [1, 2]
	t.check(not Battle.valid_save(bad), "nor a skirmish that isn't a dictionary")
	bad.skirmish = {}
	t.check(not Battle.valid_save(bad), "nor a generated map without the settings to remake it")
	# 0.8: the theme and the enemy ride in the settings; the theme leaves the ground alone.
	var rust := DB.skirmish_map(4242, "small", "ridges")
	var frost := DB.skirmish_map(4242, "small", "ridges", "frost")
	var city := DB.skirmish_map(4242, "small", "ridges", "city")
	t.check(str(rust.theme) == "rust" and str(frost.theme) == "frost" and str(city.theme) == "city", "a skirmish map takes its theme")
	t.check(Battle.map_digest(rust) == Battle.map_digest(frost) and Battle.map_digest(rust) == Battle.map_digest(city) and frost.tiles == rust.tiles and frost.heights == rust.heights and frost.buildings == rust.buildings and frost.units == rust.units, "the ground, its digest and the armies are the same in every theme")
	t.check(str(DB.skirmish_map(4242, "small", "ridges", "lava").theme) == "rust", "an unknown theme draws rust")
	t.check(str(DB.skirmish_map(0, "outpost", "", "frost").get("theme", "rust")) == "rust" and not DB.map("outpost").has("theme"), "Outpost stays rust (its cached map untouched)")
	var themed := Battle.new()
	var themed_settings := {"seed": 4242, "size": "small", "style": "ridges", "difficulty": "standard", "theme": "frost", "enemy": "marrow"}
	themed.setup(frost, DB.rules(), {"commanders": ["vell", "marrow"], "skirmish": themed_settings})
	saves.save_battle(themed)
	saves.load_saves()
	t.check(saves.has_battle() and str(saves.data.battle.skirmish.theme) == "frost" and str(saves.data.battle.skirmish.enemy) == "marrow" and int(saves.data.battle.skirmish.seed) == 4242 and saves.data.battle.commanders[1] == "marrow", "a frost skirmish against Marrow saves its theme and enemy")
	t.check(saves._ground_unchanged(saves.data.battle), "and its ground matches the seed's (themes don't move it)")
	t.check(Battle.valid_save(saves.data.battle), "and is a valid save")
	_clean()
	saves.path = real_path
	saves.load_saves()
	_score(t)
	_scores(t, saves)
	await _campaign(t, saves)


## The skirmish score (docs/skirmish.md).
func _score(t) -> void:
	var even := Saves.skirmish_score("medium", "standard", 16, 0, 0, 0)
	t.check(int(even.score) == 1000 and int(even.par) == 16, "at par with nothing else: 1000")
	var s := Saves.skirmish_score("medium", "standard", 10, 8, 3, 9)
	t.check(int(s.rounds) == 360 and int(s.destroyed) == 200 and int(s.lost) == -120 and int(s.held) == 135 and int(s.score) == 1575, "6 rounds under par +360, 8 destroyed +200, 3 lost -120, 9 held +135 (%s)" % s)
	t.check(int(Saves.skirmish_score("medium", "hard", 10, 8, 3, 9).score) == 2363, "Hard × 1.5, rounded")
	t.check(int(Saves.skirmish_score("medium", "calm", 10, 8, 3, 9).score) == 945, "Calm × 0.6")
	t.check(int(Saves.skirmish_score("small", "standard", 14, 0, 0, 0).score) == 880, "over par costs 60 a round (small's par 12)")
	t.check(int(Saves.skirmish_score("large", "standard", 20, 0, 0, 0).par) == 20 and int(Saves.skirmish_score("outpost", "standard", 14, 0, 0, 0).score) == 1000, "par: large 20, Outpost 14")
	t.check(int(Saves.skirmish_score("large", "calm", 60, 0, 10, 0).score) == 100, "never below 100")
	t.check(int(Saves.skirmish_score("medium", "nonsense", 16, 0, 0, 0).score) == 1000, "an unknown difficulty scores as Standard")


## The top fives: best first, five a key, the place returned, safe files.
func _scores(t, saves: Node) -> void:
	var real: String = saves.skirmish_path
	saves.skirmish_path = SKIRMISH_PATH
	saves.load_scores()
	t.check(saves.top_scores("small").is_empty(), "no scores at first")
	var places := []
	for score: int in [1200, 900, 1500, 1200, 300, 2000]:
		places.append(saves.record_skirmish("small", {"score": score, "rounds": 10, "lost": 2, "difficulty": "standard", "style": "river", "seed": score, "commander": "vell"}))
	t.check(places == [1, 2, 1, 3, 5, 1], "each record returns its place (%s)" % [places])
	var list: Array = saves.top_scores("small")
	t.check(list.map(func(e: Dictionary) -> int: return int(e.score)) == [2000, 1500, 1200, 1200, 900], "five kept, best first (%s)" % [list.map(func(e: Dictionary) -> int: return int(e.score))])
	t.check(int(list[2].seed) == 1200 and str(list[0].date) != "", "an equal score goes below the one already there; entries are dated")
	t.check(saves.record_skirmish("small", {"score": 500, "rounds": 20, "lost": 9, "difficulty": "calm", "style": "ruins", "seed": 1, "commander": "vell"}) == 0, "a score below the five returns 0")
	t.check(saves.top_scores("small").size() == 5 and saves.top_scores("medium").is_empty(), "each size keeps its own")
	saves.record_skirmish("outpost", {"score": 1000, "rounds": 14, "lost": 0, "difficulty": "hard", "style": "", "seed": 0, "commander": "mira"})
	saves.load_scores()
	t.check(int(saves.top_scores("small")[0].score) == 2000 and str(saves.top_scores("outpost")[0].commander) == "mira", "scores come back from the file")
	var raw := JSON.parse_string(FileAccess.get_file_as_string(SKIRMISH_PATH)) as Dictionary
	var e: Dictionary = raw.top.small[0]
	t.check(int(raw.version) == 1 and raw.top is Dictionary and e.has_all(["score", "rounds", "lost", "difficulty", "style", "seed", "commander", "date"]), "the file is the contract's shape")
	# 0.8: entries record the theme and the enemy; older ones read as rust against Grist.
	saves.record_skirmish("medium", {"score": 1700, "rounds": 12, "lost": 1, "difficulty": "hard", "style": "ruins", "seed": 77, "commander": "vell", "theme": "frost", "enemy": "marrow"})
	saves.load_scores()
	var themed_entry: Dictionary = saves.top_scores("medium")[0]
	t.check(str(themed_entry.theme) == "frost" and str(themed_entry.enemy) == "marrow", "an entry keeps its theme and enemy through the file (%s)" % [themed_entry])
	t.check(str(saves.top_scores("small")[0].theme) == "rust" and str(saves.top_scores("small")[0].enemy) == "grist", "an entry without them reads as rust against Grist")
	# Damaged: the backup loads, the damaged file is set aside.
	var file := FileAccess.open(SKIRMISH_PATH, FileAccess.WRITE)
	file.store_string("{\"version\": 1, \"top\": {")
	file.close()
	saves.load_scores()
	t.check(saves.top_scores("small").size() == 5, "a damaged scores file falls back to the backup")
	saves.record_skirmish("large", {"score": 100, "rounds": 40, "lost": 9, "difficulty": "calm", "style": "mixed", "seed": 9, "commander": "vell"})
	var kept := Array(DirAccess.get_files_at(ProjectSettings.globalize_path(SKIRMISH_PATH.get_base_dir())))
	t.check(kept.any(func(n: String) -> bool: return n.begins_with("skirmish.json.damaged-")), "the damaged scores file is set aside")
	file = FileAccess.open(SKIRMISH_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "top": {"small": [{"score": "lots"}]}}))
	file.close()
	saves.load_scores()
	t.check(saves.top_scores("small").size() == 5, "an entry without a score number makes the file damaged too")
	file = FileAccess.open(SKIRMISH_PATH, FileAccess.WRITE)
	file.store_string(JSON.stringify({"version": 1, "top": {"small": [{"score": 5}, {"score": 50}, {"score": 1}, {"score": 7}, {"score": 9}, {"score": 3}]}}))
	file.close()
	saves.load_scores()
	t.check(saves.top_scores("small").map(func(x: Dictionary) -> int: return int(x.score)) == [50, 9, 7, 5, 3], "a file out of order is sorted and cut to five")
	_clean()
	saves.load_scores()
	t.check(saves.top_scores("small").is_empty(), "no files: no scores")
	saves.skirmish_path = real
	saves.load_scores()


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
