extends RefCounted
## Unit and simulation tests for Banners of Brindle (2, 3, and 4 players).

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")
const RivalAI := preload("res://scripts/ai.gd")


func run(t) -> void:
	# 1. Deterministic Voronoi map structure
	var m: Dictionary = EngineLogic.get_map()
	var terrs: Array = m["territories"]
	t.check(int(m["count"]) == 26, "map has 26 territories (got %d)" % int(m["count"]))
	t.check((m["sea_routes"] as Array).size() == 5, "map has 5 sea routes")
	t.check((m["in_region"] as Dictionary).size() == 6, "map has 6 bonus regions")
	var sym_ok := true
	for i in range(terrs.size()):
		for nb_v in (terrs[i]["neighbors"] as Array):
			if not EngineLogic.adjacent(int(nb_v), i):
				sym_ok = false
	t.check(sym_ok, "territory adjacency is symmetric")

	# 2. 2P, 3P, 4P starting land counts & win goals
	for cfg in [[2, 9, 8, 16], [3, 7, 5, 14], [4, 5, 6, 12]]:
		var n: int = int(cfg[0])
		var s: Dictionary = EngineLogic.new_game(100 + n, 0, n)
		t.check(int(s["n"]) == n, "%dP state records n=%d" % [n, n])
		t.check(int(s["win_at"]) == int(cfg[3]), "%dP win goal is %d" % [n, int(cfg[3])])
		var all_each := true
		for seat in range(n):
			if EngineLogic.held(s, seat) != int(cfg[1]):
				all_each = false
		t.check(all_each, "%dP starts every House with %d lands" % [n, int(cfg[1])])
		t.check(EngineLogic.held(s, EngineLogic.NEUTRAL) == int(cfg[2]), "%dP leaves %d neutral lands" % [n, int(cfg[2])])

	# 3. Core phase transitions: muster -> attack -> march -> next seat
	var st: Dictionary = EngineLogic.new_game(55, 0, 4)
	t.check(str(st["phase"]) == "muster", "new game begins in muster phase")
	var my_t := -1
	for i in range((st["owner"] as Array).size()):
		if int((st["owner"] as Array)[i]) == 0:
			my_t = i
			break
	var bad_place: Dictionary = EngineLogic.act(st, {"kind": "hold"})
	t.check(str(bad_place["phase"]) == "muster", "cannot hold before finishing muster")
	var m_amt := int(st["muster"])
	st = EngineLogic.act(st, {"kind": "place", "t": my_t, "n": m_amt})
	t.check(str(st["phase"]) == "attack", "placing full muster advances to attack phase")
	st = EngineLogic.act(st, {"kind": "hold"})
	t.check(str(st["phase"]) == "march", "holding advances to march phase")
	st = EngineLogic.act(st, {"kind": "done"})
	t.check(int(st["to_move"]) == 1 and str(st["phase"]) == "muster", "ending march passes turn to seat 1 in muster")

	# 4. Full simulated 3P and 4P games finish cleanly
	var sim_ok := true
	for k in range(6):
		var w3: int = RivalAI.simulate(200 + k, [Catalog.SKILL_CASUAL, Catalog.SKILL_CLUB, Catalog.SKILL_NOVICE], k % 3)
		var w4: int = RivalAI.simulate(300 + k, [Catalog.SKILL_MASTER, Catalog.SKILL_CLUB, Catalog.SKILL_CASUAL, Catalog.SKILL_NOVICE], k % 4)
		if w3 < -1 or w3 >= 3 or w4 < -1 or w4 >= 4:
			sim_ok = false
	t.check(sim_ok, "3P and 4P simulated games return valid winners or draw")

	# 5. Skill ladder: 1 Master vs 3 Novices wins well above 25% baseline
	var master_wins := 0
	var games := 40
	for g in range(games):
		var w: int = RivalAI.simulate(1000 + g, [Catalog.SKILL_MASTER, Catalog.SKILL_NOVICE, Catalog.SKILL_NOVICE, Catalog.SKILL_NOVICE], g % 4)
		if w == 0:
			master_wins += 1
	t.check(master_wins >= 16, "Master beats 3 Novices well above 25%% baseline (%d/%d)" % [master_wins, games])
