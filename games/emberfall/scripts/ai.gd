extends RefCounted
## 4-tier Emberfall Miniatures AI General (Novice -> Town Master).

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")


static func _per_wound(u: Dictionary) -> float:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	return float(tpl["points"]) / float(maxi(1, int(u["max_wounds"])))


static func _expected_dmg(s: Dictionary, att: Dictionary, def: Dictionary, kind: String, from: Vector2i, moved: bool, att_models: int = -1) -> float:
	var o: Dictionary = EngineLogic.combat_odds(s, att, def, kind, from, moved)
	var cur_m := maxi(1, EngineLogic.models_left(att))
	var use_m := cur_m if att_models < 0 else att_models
	var dice := float(int(o["dice"])) * float(use_m) / float(cur_m)
	var hit_p := float(7 - int(o["need"])) / 6.0
	var save_n := int(o["save"])
	var through_p := float(save_n - 1) / 6.0 if save_n <= 6 else 1.0
	return minf(float(int(def["wounds"])), dice * hit_p * through_p * float(int(o["dmg"])))


static func _kill_bonus(s: Dictionary, u: Dictionary) -> float:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	return float(int(s["leader_bounty"])) * 8.0 if str(tpl["role"]) == "leader" else 8.0


static func _danger(s: Dictionary, u: Dictionary, x: int, y: int) -> float:
	var d := 0.0
	var side := int(u["side"])
	var here := u.duplicate()
	here["x"] = x
	here["y"] = y
	for e_v in (s["units"] as Array):
		var e: Dictionary = e_v
		if int(e["side"]) == side:
			continue
		var tpl: Dictionary = Catalog.get_unit(str(e["type"]))
		var far: int = EngineLogic.dist(int(e["x"]), int(e["y"]), x, y)
		var mult := 0.5 if bool(e["acted"]) else 1.0
		if far <= int(tpl["move"]) + 1:
			d += _expected_dmg(s, e, here, "fight", Vector2i(int(e["x"]), int(e["y"])), true) * mult
		elif int(tpl["shots"]) > 0 and far <= int(tpl["range"]) + maxi(0, int(tpl["move"]) - 1):
			d += _expected_dmg(s, e, here, "shoot", Vector2i(int(e["x"]), int(e["y"])), false) * mult
	return d


static func _ground_score(s: Dictionary, u: Dictionary, x: int, y: int, skill: int) -> float:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	var side := int(u["side"])
	var uid := int(u["id"])
	var v := 0.0
	var nearest := 99
	var svp := float(int(s["shard_vp"]))

	var shards: Array = s["shards"]
	var held: Array = s["held"]
	for i in range(shards.size()):
		var sh: Vector2i = shards[i]
		var d: int = EngineLogic.dist(x, y, sh.x, sh.y)
		var foes := false
		var friends := false
		for o_v in (s["units"] as Array):
			var o: Dictionary = o_v
			if EngineLogic.dist(int(o["x"]), int(o["y"]), sh.x, sh.y) <= EngineLogic.HOLD_DIST:
				if int(o["side"]) != side:
					foes = true
				elif int(o["id"]) != uid:
					friends = true
		if d <= EngineLogic.HOLD_DIST:
			v += (3.8 if foes else (1.0 if friends else 6.8)) * svp
		if not (int(held[i]) == side and friends):
			nearest = mini(nearest, d)

	var has_shots := int(tpl["shots"]) > 0
	if nearest < 99 and nearest > EngineLogic.HOLD_DIST:
		v -= float(nearest) * (0.35 if (has_shots and str(tpl["role"]) != "leader") else 0.72)

	if has_shots:
		for e_v in (s["units"] as Array):
			if int(e_v["side"]) != side and EngineLogic.dist(int(e_v["x"]), int(e_v["y"]), x, y) <= 1:
				v -= 3.2
				break

	var g: String = EngineLogic.terrain_at(s, x, y)
	if skill >= Catalog.SKILL_CLUB and (g == "w" or g == "u"):
		v += 0.85

	if skill >= Catalog.SKILL_CLUB and int(s["round"]) < int(s["max_rounds"]):
		var risk_w := 0.14 if skill == Catalog.SKILL_MASTER else 0.08
		v -= _danger(s, u, x, y) * _per_wound(u) * risk_w

	if str(tpl["role"]) == "leader" and skill >= Catalog.SKILL_CASUAL:
		var threats := 0
		for e_v in (s["units"] as Array):
			if int(e_v["side"]) != side and EngineLogic.dist(int(e_v["x"]), int(e_v["y"]), x, y) <= int(Catalog.get_unit(str(e_v["type"]))["move"]) + 1:
				threats += 1
		v -= float(threats) * 0.9

	return v


static func _best_for_unit(s: Dictionary, u: Dictionary, skill: int, rng: RandomNumberGenerator) -> Dictionary:
	var wobble := 0.05
	match skill:
		Catalog.SKILL_NOVICE:
			wobble = 28.0
		Catalog.SKILL_CASUAL:
			wobble = 14.0
		Catalog.SKILL_CLUB:
			wobble = 2.0
		Catalog.SKILL_MASTER:
			wobble = 0.05

	var uid := int(u["id"])
	var ux := int(u["x"])
	var uy := int(u["y"])
	var top_a := {"unit": uid, "to": Vector2i(ux, uy), "shoot": -1, "fight": -1}
	var top_v := -1e9
	var rmap: Dictionary = EngineLogic.reach(s, u)

	for p_v in rmap.keys():
		var p: Vector2i = p_v
		var moved := (p.x != ux or p.y != uy)
		var base := _ground_score(s, u, p.x, p.y, skill)
		var w0 := base + (rng.randf() - 0.5) * wobble
		if w0 > top_v:
			top_v = w0
			top_a = {"unit": uid, "to": p, "shoot": -1, "fight": -1}

		if skill == Catalog.SKILL_NOVICE and rng.randf() < 0.25:
			continue

		for e in EngineLogic.shootable(s, u, p.x, p.y):
			var dealt := _expected_dmg(s, u, e, "shoot", p, moved)
			var val := base + dealt * _per_wound(e) * 1.15
			if dealt >= float(int(e["wounds"])) - 0.4:
				val += _kill_bonus(s, e) * minf(1.0, dealt / float(maxi(1, int(e["wounds"]))))
			var w := val + (rng.randf() - 0.5) * wobble
			if w > top_v:
				top_v = w
				top_a = {"unit": uid, "to": p, "shoot": int(e["id"]), "fight": -1}

		for e in EngineLogic.fightable(s, u, p.x, p.y):
			var dealt := _expected_dmg(s, u, e, "fight", p, moved)
			var rem := maxf(0.0, float(int(e["wounds"])) - dealt)
			var back := 0.0
			if rem > 0.0 and skill >= Catalog.SKILL_CLUB:
				var e_tpl: Dictionary = Catalog.get_unit(str(e["type"]))
				var rem_m := int(ceil(rem / float(maxi(1, int(e_tpl["w"])))))
				var here := u.duplicate()
				here["x"] = p.x
				here["y"] = p.y
				back = _expected_dmg(s, e, here, "fight", Vector2i(int(e["x"]), int(e["y"])), false, rem_m)
			var val := base + dealt * _per_wound(e) * 1.15
			if dealt >= float(int(e["wounds"])) - 0.4:
				val += _kill_bonus(s, e) * minf(1.0, dealt / float(maxi(1, int(e["wounds"]))))
			val -= back * _per_wound(u)
			if back >= float(int(u["wounds"])):
				val -= _kill_bonus(s, u)
			var w := val + (rng.randf() - 0.5) * wobble
			if w > top_v:
				top_v = w
				top_a = {"unit": uid, "to": p, "shoot": -1, "fight": int(e["id"])}

	return {"a": top_a, "v": top_v}


static func choose(s: Dictionary, skill: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var mine: Array[Dictionary] = []
	var side := int(s["to_move"])
	for u_v in (s["units"] as Array):
		var u: Dictionary = u_v
		if int(u["side"]) == side and not bool(u["acted"]):
			mine.append(u)
	if mine.is_empty():
		return {}

	if skill <= Catalog.SKILL_CASUAL:
		var pick_u := mine[r.randi_range(0, mine.size() - 1)]
		return _best_for_unit(s, pick_u, skill, r)["a"]

	var best_a: Dictionary = {}
	var best_urg := -1e9
	for u in mine:
		var b := _best_for_unit(s, u, skill, r)
		var still := _ground_score(s, u, int(u["x"]), int(u["y"]), skill)
		var urg := float(b["v"]) - still
		if skill == Catalog.SKILL_MASTER:
			urg += _danger(s, u, int(u["x"]), int(u["y"])) * _per_wound(u) * 0.25
		if urg > best_urg:
			best_urg = urg
			best_a = b["a"]
	return best_a


static func simulate(seed_val: int, skill0: int, skill1: int, first_side: int = 0, scenario_id: String = "shardfall") -> int:
	var f0 := "boiler" if (first_side % 2 == 0) else "thorn"
	var f1 := "thorn" if (first_side % 2 == 0) else "boiler"
	var l0: Array[String] = Catalog.preset_army(f0, "balanced")
	var l1: Array[String] = Catalog.preset_army(f1, "balanced")
	var s: Dictionary = EngineLogic.new_game(seed_val, first_side, [l0, l1], scenario_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 2654435761 + 43
	var guard := 0
	while not bool(s["over"]) and guard < 120:
		guard += 1
		var sk := skill0 if int(s["to_move"]) == 0 else skill1
		var a := choose(s, sk, rng)
		if a.is_empty():
			break
		s = EngineLogic.act(s, a)
	return EngineLogic.winner(s)
