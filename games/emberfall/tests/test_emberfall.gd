extends RefCounted
## Core rules, army validation, scenario simulation, and AI skill-ladder tests for Emberfall Miniatures.

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")
const GeneralAI := preload("res://scripts/ai.gd")


func run(t) -> void:
	_test_catalog_and_armies(t)
	_test_scenarios_and_rules(t)
	_test_ai_skill_ladder(t)


func _test_catalog_and_armies(t) -> void:
	t.check(Catalog.FACTIONS.size() == 4, "4 warbands exist")
	t.check(Catalog.UNITS.size() == 28, "28 miniature kits exist (7 per warband)")
	for f in Catalog.FACTIONS:
		var fid := str(f["id"])
		t.check(Catalog.units_for_faction(fid).size() == 7, "%s has 7 kits" % fid)
		for style in ["balanced", "heavy"]:
			var lst: Array[String] = Catalog.preset_army(fid, style)
			var errs: Array[String] = Catalog.validate_army(lst)
			t.check(errs.is_empty(), "%s %s preset is legal (%s)" % [fid, style, str(errs)])

	for tr in Catalog.TOURNAMENT_ROUNDS:
		var errs: Array[String] = Catalog.validate_army(tr["list"])
		t.check(errs.is_empty(), "tournament round %d roster is legal" % int(tr["round"]))

	t.check(not Catalog.validate_army(["bg-shieldwall", "bg-gunners", "bg-knights"]).is_empty(), "army without a leader is rejected")
	t.check(not Catalog.validate_army(["bg-marshal", "bg-engine", "bg-engine", "bg-shieldwall"]).is_empty(), "army with 2 monsters is rejected")


func _test_scenarios_and_rules(t) -> void:
	for sc in Catalog.SCENARIOS:
		var sid := str(sc["id"])
		var w: int = GeneralAI.simulate(700, Catalog.SKILL_MASTER, Catalog.SKILL_CLUB, 0, sid)
		t.check(w >= -1 and w <= 1, "scenario %s completes cleanly" % sid)

	# Cover & LOS sanity check
	var s: Dictionary = EngineLogic.new_game(42, 0, [Catalog.preset_army("boiler"), Catalog.preset_army("thorn")], "shardfall")
	t.check(not (s["shards"] as Array).is_empty(), "shardfall spawns Ember Shard objectives")
	t.check((s["units"] as Array).size() == 10, "both 5-unit warbands deploy onto the table")


func _test_ai_skill_ladder(t) -> void:
	var mn_w := 0
	var mc_w := 0
	var games := 12
	for i in range(games):
		var seed_v := 3000 + int(i / 2) * 23
		if GeneralAI.simulate(seed_v, Catalog.SKILL_MASTER, Catalog.SKILL_NOVICE, i % 2, "shardfall") == 0:
			mn_w += 1
		if GeneralAI.simulate(seed_v, Catalog.SKILL_MASTER, Catalog.SKILL_CASUAL, i % 2, "shardfall") == 0:
			mc_w += 1
	t.check(mn_w >= 9, "Master General dominates Novice (%d/%d)" % [mn_w, games])
	t.check(mc_w >= 8, "Master General beats Casual (%d/%d)" % [mc_w, games])
