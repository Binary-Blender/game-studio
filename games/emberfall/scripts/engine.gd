extends RefCounted
## Emberfall Miniatures — Core Tactical Skirmish Wargame Engine (pure headless GDScript).
## 15x9 battlefield with Woods (cover + slow), Crag Rocks (impassable + blocks LOS),
## Stone Ruins (hard cover vs shooting & melee), and Ember Shard objectives.

const Catalog := preload("res://scripts/catalog.gd")

const W := 15
const H := 9
const HOLD_DIST := 1
const AURA_DIST := 2
const RAISE_DIST := 3


static func mirror_half(half_rows: Array) -> Array[String]:
	var out: Array[String] = []
	for r_v in half_rows:
		var r := str(r_v)
		var rev := ""
		for i in range(r.length() - 2, -1, -1):
			rev += r.substr(i, 1)
		out.append(r + rev)
	return out


static func new_game(seed_val: int, first_side: int, lists: Array, scenario_id: String = "shardfall", custom_terrain: Array = [], custom_shards: Array = []) -> Dictionary:
	var sc: Dictionary = Catalog.get_scenario(scenario_id)
	var terrain: Array[String] = []
	var shards: Array[Vector2i] = []

	if not custom_terrain.is_empty():
		for r_v in custom_terrain:
			terrain.append(str(r_v))
		for sh in custom_shards:
			shards.append(sh as Vector2i)
	else:
		var full: Array[String] = mirror_half(sc["half"])
		for y in range(H):
			var row: String = full[y]
			var clean := ""
			for x in range(W):
				var ch := row.substr(x, 1)
				if ch == "o":
					shards.append(Vector2i(x, y))
					clean += "."
				else:
					clean += ch
			terrain.append(clean)

	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var units: Array[Dictionary] = []
	for u in _deploy(lists[0], 0, terrain, 0):
		units.append(u)
	for u in _deploy(lists[1], 1, terrain, 100):
		units.append(u)

	var s := {
		"scenario_id": str(sc["id"]),
		"max_rounds": int(sc["rounds"]),
		"shard_vp": int(sc["shard_vp"]),
		"leader_bounty": int(sc["leader_bounty"]),
		"terrain": terrain,
		"shards": shards,
		"held": [] as Array[int],
		"units": units,
		"round": 1,
		"to_move": first_side % 2,
		"first": first_side % 2,
		"vp": [0, 0],
		"over": false,
		"champ": -1,
		"turns": 0,
		"seed": rng.randi(),
		"last_clash": {},
		"events": [] as Array[Dictionary],
	}
	s["held"] = compute_holders(s)
	return s


static func _deploy(list: Array, side: int, terrain: Array[String], first_id: int) -> Array[Dictionary]:
	var front_col := 1 if side == 0 else W - 2
	var back_col := 0 if side == 0 else W - 1
	var front_slots: Array[Vector2i] = _deploy_order(front_col, terrain)
	var back_slots: Array[Vector2i] = _deploy_order(back_col, terrain)

	var out: Array[Dictionary] = []
	for i in range(list.size()):
		var uid := str(list[i])
		var tpl: Dictionary = Catalog.get_unit(uid)
		var role := str(tpl["role"])
		var is_rear := role == "leader" or role == "ranged" or (role == "monster" and int(tpl["shots"]) > 0)
		var pos := Vector2i(front_col, 4)
		if is_rear:
			if not back_slots.is_empty():
				pos = back_slots.pop_front()
			elif not front_slots.is_empty():
				pos = front_slots.pop_front()
		else:
			if not front_slots.is_empty():
				pos = front_slots.pop_front()
			elif not back_slots.is_empty():
				pos = back_slots.pop_front()

		var max_w := int(tpl["models"]) * int(tpl["w"])
		out.append({
			"id": first_id + i,
			"type": uid,
			"side": side,
			"x": pos.x,
			"y": pos.y,
			"wounds": max_w,
			"max_wounds": max_w,
			"acted": false,
		})
	return out


static func _deploy_order(col: int, terrain: Array[String]) -> Array[Vector2i]:
	var ys: Array[int] = [4, 3, 5, 2, 6, 1, 7, 0, 8]
	var out: Array[Vector2i] = []
	for y in ys:
		if terrain[y].substr(col, 1) != "r":
			out.append(Vector2i(col, y))
	return out


static func clone_state(s: Dictionary) -> Dictionary:
	var uc: Array[Dictionary] = []
	for u in (s["units"] as Array):
		uc.append((u as Dictionary).duplicate())
	return {
		"scenario_id": str(s["scenario_id"]),
		"max_rounds": int(s["max_rounds"]),
		"shard_vp": int(s["shard_vp"]),
		"leader_bounty": int(s["leader_bounty"]),
		"terrain": (s["terrain"] as Array).duplicate(),
		"shards": (s["shards"] as Array).duplicate(),
		"held": (s["held"] as Array).duplicate(),
		"units": uc,
		"round": int(s["round"]),
		"to_move": int(s["to_move"]),
		"first": int(s["first"]),
		"vp": (s["vp"] as Array).duplicate(),
		"over": bool(s["over"]),
		"champ": int(s["champ"]),
		"turns": int(s["turns"]),
		"seed": int(s["seed"]),
		"last_clash": (s["last_clash"] as Dictionary).duplicate(true),
		"events": (s["events"] as Array).duplicate(),
	}


static func dist(ax: int, ay: int, bx: int, by: int) -> int:
	return maxi(absi(ax - bx), absi(ay - by))


static func terrain_at(s: Dictionary, x: int, y: int) -> String:
	if x < 0 or y < 0 or x >= W or y >= H:
		return "r"
	return str((s["terrain"] as Array)[y]).substr(x, 1)


static func models_left(u: Dictionary) -> int:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	var per_w := maxi(1, int(tpl["w"]))
	return int(ceil(float(int(u["wounds"])) / float(per_w)))


static func unit_at(s: Dictionary, x: int, y: int) -> Dictionary:
	for u_v in (s["units"] as Array):
		var u: Dictionary = u_v
		if int(u["x"]) == x and int(u["y"]) == y:
			return u
	return {}


static func by_id(s: Dictionary, id: int) -> Dictionary:
	for u_v in (s["units"] as Array):
		var u: Dictionary = u_v
		if int(u["id"]) == id:
			return u
	return {}


static func has_key(u: Dictionary, key: String) -> bool:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	return (tpl["keys"] as Array).has(key)


static func near_ally_with(s: Dictionary, u: Dictionary, x: int, y: int, key: String) -> bool:
	var side := int(u["side"])
	var uid := int(u["id"])
	for f_v in (s["units"] as Array):
		var f: Dictionary = f_v
		if int(f["side"]) == side and int(f["id"]) != uid and has_key(f, key) and dist(int(f["x"]), int(f["y"]), x, y) <= AURA_DIST:
			return true
	return false


static func compute_holders(s: Dictionary) -> Array[int]:
	var out: Array[int] = []
	for sh_v in (s["shards"] as Array):
		var sh: Vector2i = sh_v
		var has0 := false
		var has1 := false
		for u_v in (s["units"] as Array):
			var u: Dictionary = u_v
			if dist(int(u["x"]), int(u["y"]), sh.x, sh.y) <= HOLD_DIST:
				if int(u["side"]) == 0:
					has0 = true
				else:
					has1 = true
		if has0 and not has1:
			out.append(0)
		elif has1 and not has0:
			out.append(1)
		else:
			out.append(-1)
	return out


static func reach(s: Dictionary, u: Dictionary) -> Dictionary:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	var move_lim := int(tpl["move"])
	var is_swift := (tpl["keys"] as Array).has("swift")
	var start := Vector2i(int(u["x"]), int(u["y"]))
	var cost := {start: 0}
	var queue: Array = [[start.x, start.y, 0]]
	var side := int(u["side"])

	while not queue.is_empty():
		var best_k := 0
		for i in range(1, queue.size()):
			if int(queue[i][2]) < int(queue[best_k][2]):
				best_k = i
		var cur: Array = queue[best_k]
		queue.remove_at(best_k)
		var cx := int(cur[0])
		var cy := int(cur[1])
		var cc := int(cur[2])

		for dy in range(-1, 2):
			for dx in range(-1, 2):
				if dx == 0 and dy == 0:
					continue
				var nx := cx + dx
				var ny := cy + dy
				var g := terrain_at(s, nx, ny)
				if g == "r":
					continue
				var occ: Dictionary = unit_at(s, nx, ny)
				if not occ.is_empty() and int(occ["side"]) != side:
					continue
				var step_c := 2 if (g == "w" and not is_swift) else 1
				var nc := cc + step_c
				if nc > move_lim:
					continue
				var np := Vector2i(nx, ny)
				if nc < int(cost.get(np, 99)):
					cost[np] = nc
					queue.append([nx, ny, nc])

	var uid := int(u["id"])
	var remove_keys: Array[Vector2i] = []
	for p_v in cost.keys():
		var p: Vector2i = p_v
		var occ: Dictionary = unit_at(s, p.x, p.y)
		if not occ.is_empty() and int(occ["id"]) != uid:
			remove_keys.append(p)
	for p in remove_keys:
		cost.erase(p)
	return cost


static func sight(s: Dictionary, ax: int, ay: int, bx: int, by: int) -> bool:
	var n := dist(ax, ay, bx, by)
	for i in range(1, n):
		var rx := int(roundf(float(ax) + float(bx - ax) * float(i) / float(n)))
		var ry := int(roundf(float(ay) + float(by - ay) * float(i) / float(n)))
		if terrain_at(s, rx, ry) == "r":
			return false
	return true


static func is_engaged(s: Dictionary, u: Dictionary, x: int, y: int) -> bool:
	var side := int(u["side"])
	for e_v in (s["units"] as Array):
		var e: Dictionary = e_v
		if int(e["side"]) != side and dist(int(e["x"]), int(e["y"]), x, y) <= 1:
			return true
	return false


static func shootable(s: Dictionary, u: Dictionary, x: int, y: int) -> Array[Dictionary]:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	if int(tpl["shots"]) <= 0 or is_engaged(s, u, x, y):
		return []
	var rng_lim := int(tpl["range"])
	var side := int(u["side"])
	var out: Array[Dictionary] = []
	for e_v in (s["units"] as Array):
		var e: Dictionary = e_v
		if int(e["side"]) != side and dist(int(e["x"]), int(e["y"]), x, y) <= rng_lim and sight(s, x, y, int(e["x"]), int(e["y"])):
			out.append(e)
	return out


static func fightable(s: Dictionary, u: Dictionary, x: int, y: int) -> Array[Dictionary]:
	var side := int(u["side"])
	var out: Array[Dictionary] = []
	for e_v in (s["units"] as Array):
		var e: Dictionary = e_v
		if int(e["side"]) != side and dist(int(e["x"]), int(e["y"]), x, y) <= 1:
			out.append(e)
	return out


static func combat_odds(s: Dictionary, att: Dictionary, def: Dictionary, kind: String, from: Vector2i, moved: bool) -> Dictionary:
	var a: Dictionary = Catalog.get_unit(str(att["type"]))
	var d: Dictionary = Catalog.get_unit(str(def["type"]))
	var a_keys: Array = a["keys"]
	var n := models_left(att)

	var dice := 0
	var need := 4
	if kind == "shoot":
		dice = n * int(a["shots"]) + (1 if near_ally_with(s, att, from.x, from.y, "tinker") else 0)
		if a_keys.has("blast") and models_left(def) >= 4:
			dice += 2
		need = int(a["shoot"])
	else:
		var per_m := int(a["a"]) + (1 if (moved and a_keys.has("charge")) else 0)
		dice = n * per_m
		need = maxi(2, int(a["hit"]) - (1 if near_ally_with(s, att, from.x, from.y, "rally") else 0))

	var save := int(d["save"])
	if near_ally_with(s, def, int(def["x"]), int(def["y"]), "bulwark"):
		save -= 1
	var def_t := terrain_at(s, int(def["x"]), int(def["y"]))
	if kind == "shoot" and (def_t == "w" or def_t == "u") and not a_keys.has("snipe"):
		save -= 1
	elif kind == "fight" and def_t == "u":
		save -= 1
	if kind == "fight" and a_keys.has("rend"):
		save += 1

	return {
		"dice": dice,
		"need": need,
		"save": maxi(2, save),
		"dmg": int(a["dmg"]),
	}


static func _roll_volley(s: Dictionary, att: Dictionary, def: Dictionary, kind: String, from: Vector2i, moved: bool, rng: RandomNumberGenerator) -> Dictionary:
	var o: Dictionary = combat_odds(s, att, def, kind, from, moved)
	var dice: Array[int] = []
	var hits := 0
	for _i in range(int(o["dice"])):
		var r := rng.randi_range(1, 6)
		dice.append(r)
		if r >= int(o["need"]):
			hits += 1
	var saves: Array[int] = []
	var through := hits
	var save_need := int(o["save"])
	if save_need <= 6:
		through = 0
		for _i in range(hits):
			var sr := rng.randi_range(1, 6)
			saves.append(sr)
			if sr < save_need:
				through += 1
	var dealt := mini(int(def["wounds"]), through * int(o["dmg"]))
	return {
		"dice": dice,
		"need": int(o["need"]),
		"hits": hits,
		"saves": saves,
		"save_need": save_need,
		"dealt": dealt,
	}


static func _say(s: Dictionary, text: String, side: int) -> void:
	var evs: Array = s["events"]
	evs.append({"side": side, "text": text})
	if evs.size() > 10:
		evs.remove_at(0)


static func _bounty(s: Dictionary, u: Dictionary) -> int:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	return int(s["leader_bounty"]) if str(tpl["role"]) == "leader" else 1


static func _hurt_unit(s: Dictionary, uid: int, dmg: int) -> bool:
	if dmg <= 0:
		return false
	var units: Array = s["units"]
	for i in range(units.size()):
		var u: Dictionary = units[i]
		if int(u["id"]) == uid:
			u["wounds"] = int(u["wounds"]) - dmg
			if int(u["wounds"]) <= 0:
				units.remove_at(i)
				return true
			return false
	return false


static func act(state: Dictionary, a: Dictionary) -> Dictionary:
	if bool(state["over"]):
		return state
	var uid := int(a.get("unit", -1))
	var to_v: Vector2i = a.get("to", Vector2i(-1, -1))
	var u0: Dictionary = by_id(state, uid)
	if u0.is_empty() or int(u0["side"]) != int(state["to_move"]) or bool(u0["acted"]):
		return state
	if not reach(state, u0).has(to_v):
		return state

	var shoot_id := int(a.get("shoot", -1))
	var fight_id := int(a.get("fight", -1))
	if shoot_id >= 0 and fight_id >= 0:
		return state

	var ns: Dictionary = clone_state(state)
	var moved := (int(u0["x"]) != to_v.x or int(u0["y"]) != to_v.y)
	var me: Dictionary = by_id(ns, uid)
	me["x"] = to_v.x
	me["y"] = to_v.y
	me["acted"] = true
	ns["last_clash"] = {}

	var me_name := str(Catalog.get_unit(str(me["type"]))["name"])
	var rng := RandomNumberGenerator.new()
	rng.seed = int(ns["seed"])

	if shoot_id < 0 and fight_id < 0:
		_say(ns, "%s %s." % [me_name, "advanced" if moved else "held position"], int(me["side"]))
		return _advance_turn(ns, rng)

	var kind := "shoot" if shoot_id >= 0 else "fight"
	var tid := shoot_id if shoot_id >= 0 else fight_id
	var target: Dictionary = by_id(ns, tid)
	if target.is_empty():
		return state
	if kind == "shoot" and not _id_in_list(shootable(ns, me, to_v.x, to_v.y), tid):
		return state
	if kind == "fight" and not _id_in_list(fightable(ns, me, to_v.x, to_v.y), tid):
		return state

	var t_name := str(Catalog.get_unit(str(target["type"]))["name"])
	var out: Dictionary = _roll_volley(ns, me, target, kind, to_v, moved, rng)
	var dealt := int(out["dealt"])
	var target_bounty := _bounty(ns, target)
	var t_slain := _hurt_unit(ns, tid, dealt)
	var clash := {
		"attacker": uid,
		"target": tid,
		"attacker_name": me_name,
		"target_name": t_name,
		"from": to_v,
		"target_pos": Vector2i(int(target["x"]), int(target["y"])),
		"kind": kind,
		"out": out,
		"back": {},
		"slain": [] as Array[int],
	}

	var verb := "fired on" if kind == "shoot" else ("charged" if moved else "fought")
	var msg := "%s %s %s (%dW)" % [me_name, verb, t_name, dealt]
	if t_slain:
		(clash["slain"] as Array).append(tid)
		(ns["vp"] as Array)[int(me["side"])] = int((ns["vp"] as Array)[int(me["side"])]) + target_bounty
		msg += " — SLAIN (+%d VP)!" % target_bounty
	elif kind == "fight":
		var left_t: Dictionary = by_id(ns, tid)
		var back: Dictionary = _roll_volley(ns, left_t, me, "fight", Vector2i(int(left_t["x"]), int(left_t["y"])), false, rng)
		var b_dealt := int(back["dealt"])
		clash["back"] = back
		var me_bounty := _bounty(ns, me)
		var me_slain := _hurt_unit(ns, uid, b_dealt)
		msg += "; struck back for %dW" % b_dealt
		if me_slain:
			(clash["slain"] as Array).append(uid)
			var opp := 1 - int(me["side"])
			(ns["vp"] as Array)[opp] = int((ns["vp"] as Array)[opp]) + me_bounty
			msg += " & felled them!"

	ns["last_clash"] = clash
	ns["seed"] = rng.randi()
	_say(ns, msg, int(me["side"]))
	return _advance_turn(ns, rng)


static func _id_in_list(arr: Array[Dictionary], tid: int) -> bool:
	for u in arr:
		if int(u["id"]) == tid:
			return true
	return false


static func _advance_turn(s: Dictionary, rng: RandomNumberGenerator) -> Dictionary:
	s["turns"] = int(s["turns"]) + 1
	s["held"] = compute_holders(s)
	s["seed"] = rng.randi()

	var alive0 := false
	var alive1 := false
	for u_v in (s["units"] as Array):
		if int(u_v["side"]) == 0:
			alive0 = true
		else:
			alive1 = true
	if not alive0 or not alive1:
		s["over"] = true
		s["champ"] = 0 if alive0 else 1
		_say(s, "Swept the enemy warband off the table!", int(s["champ"]))
		return s

	var cur := int(s["to_move"])
	var other := 1 - cur
	if _has_unacted(s, other):
		s["to_move"] = other
		return s
	if _has_unacted(s, cur):
		return s

	var held: Array = s["held"]
	var svp := int(s["shard_vp"])
	var g0 := 0
	var g1 := 0
	for h_v in held:
		if int(h_v) == 0:
			g0 += svp
		elif int(h_v) == 1:
			g1 += svp
	(s["vp"] as Array)[0] = int((s["vp"] as Array)[0]) + g0
	(s["vp"] as Array)[1] = int((s["vp"] as Array)[1]) + g1
	if g0 > 0 or g1 > 0:
		_say(s, "End of Round %d Shards: You +%d VP, Foe +%d VP." % [int(s["round"]), g0, g1], -1)

	if int(s["round"]) >= int(s["max_rounds"]):
		return _finish_game(s)

	for u_v in (s["units"] as Array):
		u_v["acted"] = false
	for u_v in (s["units"] as Array):
		var u: Dictionary = u_v
		if has_key(u, "mend"):
			u["wounds"] = mini(int(u["max_wounds"]), int(u["wounds"]) + 1)
		if has_key(u, "raise"):
			var worst: Dictionary = {}
			var worst_miss := 0
			for f_v in (s["units"] as Array):
				var f: Dictionary = f_v
				if int(f["side"]) == int(u["side"]) and int(f["id"]) != int(u["id"]) and dist(int(f["x"]), int(f["y"]), int(u["x"]), int(u["y"])) <= RAISE_DIST:
					var miss := int(f["max_wounds"]) - int(f["wounds"])
					if miss > worst_miss:
						worst_miss = miss
						worst = f
			if not worst.is_empty():
				worst["wounds"] = mini(int(worst["max_wounds"]), int(worst["wounds"]) + 2)

	s["round"] = int(s["round"]) + 1
	s["first"] = 1 - int(s["first"])
	s["to_move"] = int(s["first"])
	return s


static func _has_unacted(s: Dictionary, side: int) -> bool:
	for u_v in (s["units"] as Array):
		if int(u_v["side"]) == side and not bool(u_v["acted"]):
			return true
	return false


static func _finish_game(s: Dictionary) -> Dictionary:
	var vp0 := int((s["vp"] as Array)[0])
	var vp1 := int((s["vp"] as Array)[1])
	s["over"] = true
	if vp0 != vp1:
		s["champ"] = 0 if vp0 > vp1 else 1
		return s
	var pts0 := _remaining_points(s, 0)
	var pts1 := _remaining_points(s, 1)
	if absf(pts0 - pts1) < 0.01:
		s["champ"] = -1
	else:
		s["champ"] = 0 if pts0 > pts1 else 1
	return s


static func _remaining_points(s: Dictionary, side: int) -> float:
	var sum := 0.0
	for u_v in (s["units"] as Array):
		var u: Dictionary = u_v
		if int(u["side"]) == side:
			var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
			sum += float(tpl["points"]) * float(int(u["wounds"])) / float(maxi(1, int(u["max_wounds"])))
	return sum


static func winner(s: Dictionary) -> int:
	return int(s["champ"]) if bool(s["over"]) else -1
