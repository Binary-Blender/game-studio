extends RefCounted
## 4-tier Banners of Brindle AI supporting 2, 3, and 4 player multiplayer free-for-alls!
## Club & Master houses compute region-completion prizes, break rival region bonuses,
## pressure whichever rival is closest to victory, defend held regions, and march to the front.

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")


static func _mine_of(s: Dictionary, seat: int) -> Array[int]:
	var out: Array[int] = []
	var own: Array = s["owner"]
	for i in range(own.size()):
		if int(own[i]) == seat:
			out.append(i)
	return out


static func _foes(s: Dictionary, seat: int, tid: int) -> Array[int]:
	var out: Array[int] = []
	var nb: Array = (EngineLogic.get_map()["territories"] as Array)[tid]["neighbors"]
	var own: Array = s["owner"]
	for n_v in nb:
		var n := int(n_v)
		if int(own[n]) != seat:
			out.append(n)
	return out


static func _threat(s: Dictionary, seat: int, tid: int) -> int:
	var sum := 0
	var own: Array = s["owner"]
	var arm: Array = s["armies"]
	for n in _foes(s, seat, tid):
		if int(own[n]) != EngineLogic.NEUTRAL:
			sum += int(arm[n]) - 1
	return sum


static func _share(s: Dictionary, seat: int, tid: int) -> float:
	var m: Dictionary = EngineLogic.get_map()
	var reg := str((m["territories"] as Array)[tid]["region"])
	var all_t: Array = m["in_region"][reg]
	var own: Array = s["owner"]
	var k := 0
	for x_v in all_t:
		if int(own[int(x_v)]) == seat:
			k += 1
	return float(k) / float(maxi(1, all_t.size()))


static func _prize(s: Dictionary, seat: int, to_t: int) -> float:
	var m: Dictionary = EngineLogic.get_map()
	var reg := str((m["territories"] as Array)[to_t]["region"])
	var all_t: Array = m["in_region"][reg]
	var own: Array = s["owner"]
	var defender := int(own[to_t])
	var mine := 0
	var def_all := true
	for x_v in all_t:
		var o := int(own[int(x_v)])
		if o == seat:
			mine += 1
		if o != defender:
			def_all = false
	var bonus := float(EngineLogic.REGIONS[reg]["bonus"])
	var goal := int(s["win_at"])
	var v := 1.0 + bonus * (float(mine) / float(all_t.size())) * 2.0
	if mine == all_t.size() - 1:
		v += bonus * 3.2
	if defender != EngineLogic.NEUTRAL and def_all:
		v += bonus * 2.8
	if defender != EngineLogic.NEUTRAL and EngineLogic.held(s, defender) <= 2:
		v += 3.5
	if EngineLogic.held(s, seat) + 1 >= goal:
		v += 60.0
	if defender != EngineLogic.NEUTRAL and EngineLogic.held(s, defender) >= goal - 2:
		v += 5.0 # dogpile the table leader before they win!
	return v


static func _odds(a: int, d: int) -> float:
	var x := float(a - 1) * 1.0 - float(d) * 1.15
	if x >= 3.0:
		return 0.95
	if x >= 1.5:
		return 0.82
	if x >= 0.5:
		return 0.66
	if x >= -0.5:
		return 0.45
	if x >= -1.5:
		return 0.25
	return 0.08


static func _muster_move(s: Dictionary, skill: int, rng: RandomNumberGenerator) -> Dictionary:
	var seat := int(s["to_move"])
	var mine := _mine_of(s, seat)
	var borders: Array[int] = []
	for t in mine:
		if not _foes(s, seat, t).is_empty():
			borders.append(t)
	var pool: Array[int] = borders if not borders.is_empty() else mine
	var muster := int(s["muster"])
	var arm: Array = s["armies"]

	if skill == Catalog.SKILL_NOVICE:
		return {"kind": "place", "t": pool[rng.randi_range(0, pool.size() - 1)], "n": muster}

	if skill == Catalog.SKILL_CASUAL:
		var best_t := pool[0]
		var best_s := 1e9
		for t in pool:
			var wk := 99
			for f in _foes(s, seat, t):
				wk = mini(wk, int(arm[f]))
			var sc := float(wk) - float(arm[t]) * 0.1 + rng.randf() * 0.8
			if sc < best_s:
				best_s = sc
				best_t = t
		return {"kind": "place", "t": best_t, "n": muster}

	var holding: Array[String] = EngineLogic.regions_of(s, seat)
	var terrs: Array = EngineLogic.get_map()["territories"]
	var danger := -1
	var worst := 0.0
	for t in borders:
		if not holding.has(str(terrs[t]["region"])):
			continue
		var gap := float(_threat(s, seat, t)) - float(arm[t]) * 1.6 - 1.0
		if gap > worst:
			worst = gap
			danger = t
	if danger >= 0 and muster > 1:
		var spend := mini(int(ceil(float(muster) * 0.5)), maxi(1, int(ceil(worst))))
		return {"kind": "place", "t": danger, "n": spend}

	var best_t := pool[0]
	var best_v := -1e9
	for t in pool:
		for to_t in _foes(s, seat, t):
			var v := _prize(s, seat, to_t) * _odds(int(arm[t]) + muster, int(arm[to_t])) + float(arm[t]) * 0.05
			if skill == Catalog.SKILL_MASTER:
				v += float(_foes(s, seat, to_t).size()) * 0.18
			else:
				v += rng.randf() * 1.2
			if v > best_v:
				best_v = v
				best_t = t
	return {"kind": "place", "t": best_t, "n": muster}


static func _attack_move(s: Dictionary, skill: int, rng: RandomNumberGenerator) -> Dictionary:
	var seat := int(s["to_move"])
	var terrs: Array = EngineLogic.get_map()["territories"]
	var arm: Array = s["armies"]
	var options: Array[Dictionary] = []
	for from_t in _mine_of(s, seat):
		for to_v in (terrs[from_t]["neighbors"] as Array):
			var to_t := int(to_v)
			if EngineLogic.can_attack(s, from_t, to_t):
				options.append({"from": from_t, "to": to_t})
	if options.is_empty():
		return {"kind": "hold"}

	if skill == Catalog.SKILL_NOVICE:
		var bold: Array[Dictionary] = []
		for o in options:
			if int(arm[int(o["from"])]) > int(arm[int(o["to"])]) + 1:
				bold.append(o)
		if not bold.is_empty() and rng.randf() < 0.78:
			var pick := bold[rng.randi_range(0, bold.size() - 1)]
			return {"kind": "attack", "from": int(pick["from"]), "to": int(pick["to"]), "all": true}
		return {"kind": "hold"}

	if skill == Catalog.SKILL_CASUAL:
		var good: Array[Dictionary] = []
		for o in options:
			if int(arm[int(o["from"])]) - 1 >= int(arm[int(o["to"])]) + 2:
				good.append(o)
		if good.is_empty():
			return {"kind": "hold"}
		var pick := good[0]
		for o in good:
			if int(arm[int(o["to"])]) < int(arm[int(pick["to"])]):
				pick = o
		return {"kind": "attack", "from": int(pick["from"]), "to": int(pick["to"]), "all": true}

	var holding: Array[String] = EngineLogic.regions_of(s, seat)
	var best: Dictionary = {}
	var best_v := 0.0
	var min_p := 0.45 if skill == Catalog.SKILL_MASTER else 0.50
	for o in options:
		var ft := int(o["from"])
		var tt := int(o["to"])
		var p := _odds(int(arm[ft]), int(arm[tt]))
		var guard := 1.5 if (holding.has(str(terrs[ft]["region"])) and _threat(s, seat, ft) > 0) else 0.6
		var v := p * _prize(s, seat, tt) - (1.0 - p) * guard * 2.0
		if skill == Catalog.SKILL_CLUB:
			v += rng.randf() * 0.9
		if p >= min_p and v > best_v:
			best_v = v
			best = o
	if not best.is_empty():
		return {"kind": "attack", "from": int(best["from"]), "to": int(best["to"]), "all": true}
	return {"kind": "hold"}


static func _march_move(s: Dictionary, skill: int) -> Dictionary:
	if skill == Catalog.SKILL_NOVICE:
		return {"kind": "done"}
	var seat := int(s["to_move"])
	var terrs: Array = EngineLogic.get_map()["territories"]
	var arm: Array = s["armies"]
	var best: Dictionary = {"kind": "done"}
	var best_v := 0.0
	for from_t in _mine_of(s, seat):
		if int(arm[from_t]) < 2 or not _foes(s, seat, from_t).is_empty():
			continue
		for to_v in (terrs[from_t]["neighbors"] as Array):
			var to_t := int(to_v)
			if not EngineLogic.can_march(s, from_t, to_t):
				continue
			var is_front := not _foes(s, seat, to_t).is_empty()
			var need := (2.0 + float(_threat(s, seat, to_t)) * 0.25 + (_share(s, seat, to_t) if skill >= Catalog.SKILL_CLUB else 0.0)) if is_front else 0.5
			var v := float(int(arm[from_t]) - 1) * need
			if v > best_v:
				best_v = v
				best = {"kind": "march", "from": from_t, "to": to_t, "n": int(arm[from_t]) - 1}
	return best


static func choose(s: Dictionary, skill: int, rng: RandomNumberGenerator = null) -> Dictionary:
	var r := rng if rng else RandomNumberGenerator.new()
	if rng == null:
		r.randomize()
	var phase := str(s["phase"])
	if phase == "muster":
		return _muster_move(s, skill, r)
	if phase == "attack":
		return _attack_move(s, skill, r)
	return _march_move(s, skill)


static func simulate(seed_val: int, skills: Array, first_seat: int = 0) -> int:
	var n := clampi(skills.size(), 2, 4)
	var s: Dictionary = EngineLogic.new_game(seed_val, first_seat, n)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 2654435761 + 59
	var guard := 0
	while not bool(s["over"]) and guard < 1200:
		guard += 1
		var seat := int(s["to_move"])
		var sk := int(skills[seat])
		s = EngineLogic.act(s, choose(s, sk, rng))
	return EngineLogic.winner(s)
