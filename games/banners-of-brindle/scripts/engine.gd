extends RefCounted
## Banners of Brindle — 2-to-4 Player Archipelago Area-Control Dice War Engine!
## 26 deterministic Voronoi-clipped territories across 6 bonus regions + 5 dashed sea routes.
## Canon multi-player scaling: 2P (9 start / 16 to win), 3P (7 start / 14 to win), 4P (5 start / 12 to win).
## 12 seasons max; Muster -> Attack (<=3 dice hit 4+ vs <=2 defend dice hit 3+) -> March once.

const MAP_W := 1000.0
const MAP_H := 640.0
const COLS := 8
const ROWS := 5

const CHART: Array[String] = [
	".aa.cc..",
	"aab.ccd.",
	".bbb.ddd",
	"eeb.ffd.",
	".ee.ff..",
]

const REGION_IDS: Array[String] = ["a", "b", "c", "d", "e", "f"]
const REGIONS := {
	"a": {"name": "Northmoor", "bonus": 2, "color": Color(0.66, 0.79, 0.89)},
	"b": {"name": "Heartlands", "bonus": 3, "color": Color(0.72, 0.84, 0.52)},
	"c": {"name": "The Skerries", "bonus": 2, "color": Color(0.88, 0.84, 0.74)},
	"d": {"name": "Eastmarch", "bonus": 3, "color": Color(0.90, 0.69, 0.48)},
	"e": {"name": "Southfen", "bonus": 2, "color": Color(0.84, 0.70, 0.74)},
	"f": {"name": "Sunport", "bonus": 2, "color": Color(0.96, 0.87, 0.48)},
}

const NAMES := {
	"a": ["Frostgate", "Elk Fell", "Greywater", "Stonewick"],
	"b": ["Lantern Hill", "Millbrook", "Brindle Keep", "Oxbow", "Harrow Field"],
	"c": ["Gull Rock", "Lighthouse Pt", "Saltmarsh", "Wrecker's Bay"],
	"d": ["Foxhollow", "Amber Hills", "Windmill Pln", "Redcliff", "Dunmere"],
	"e": ["Reedwater", "Heron Marsh", "Mudlark", "Pike's Ldg"],
	"f": ["Citrus Grove", "Goldsand", "Port Marigold", "Coral Quay"],
}

const SEA_LATTICE := [
	[[2, 1], [4, 1]],
	[[3, 2], [5, 2]],
	[[2, 3], [4, 3]],
	[[2, 4], [4, 4]],
	[[2, 0], [4, 0]],
]

const SEASONS := 12
const WIN_AT_BY_N := {2: 16, 3: 14, 4: 12}
const START_LAND_BY_N := {2: 9, 3: 7, 4: 5}
const START_ARMIES := 2
const MIN_MUSTER := 3
const ATTACK_DICE := 3
const DEFEND_DICE := 2
const ATTACK_HIT := 4
const DEFEND_HIT := 3
const NEUTRAL := -1

static var _map_cache: Dictionary = {}


static func _clip_poly(poly: Array[Vector2], a: Vector2, b: Vector2) -> Array[Vector2]:
	var mid := (a + b) * 0.5
	var n := b - a
	var out: Array[Vector2] = []
	var cnt := poly.size()
	for i in range(cnt):
		var p := poly[i]
		var q := poly[(i + 1) % cnt]
		var sp := (p - mid).dot(n)
		var sq := (q - mid).dot(n)
		if sp <= 0.0:
			out.append(p)
		if (sp < 0.0 and sq > 0.0) or (sp > 0.0 and sq < 0.0):
			var t := sp / (sp - sq)
			out.append(p + (q - p) * t)
	return out


static func get_map() -> Dictionary:
	if not _map_cache.is_empty():
		return _map_cache

	var rng := RandomNumberGenerator.new()
	rng.seed = 20261110
	var cw := MAP_W / (float(COLS) + 0.5)
	var ch := MAP_H / float(ROWS)

	var sites: Array[Dictionary] = []
	for r in range(ROWS):
		var row_s := CHART[r]
		for c in range(COLS):
			var x := (float(c) + 0.5 + (0.5 if (r % 2 == 1) else 0.0)) * cw + (rng.randf() - 0.5) * cw * 0.42
			var y := (float(r) + 0.5) * ch + (rng.randf() - 0.5) * ch * 0.42
			var ch_mark := row_s.substr(c, 1)
			sites.append({"c": c, "r": r, "p": Vector2(x, y), "region": "" if ch_mark == "." else ch_mark})

	var cells: Array = []
	for i in range(sites.size()):
		var poly: Array[Vector2] = [Vector2(0, 0), Vector2(MAP_W, 0), Vector2(MAP_W, MAP_H), Vector2(0, MAP_H)]
		var pi: Vector2 = sites[i]["p"]
		for j in range(sites.size()):
			if j != i and not poly.is_empty():
				poly = _clip_poly(poly, pi, sites[j]["p"] as Vector2)
		cells.append(poly)

	var land_idx: Array[int] = []
	var id_of := {}
	for i in range(sites.size()):
		if str(sites[i]["region"]) != "":
			id_of[i] = land_idx.size()
			land_idx.append(i)

	var counts := {}
	var territories: Array[Dictionary] = []
	for tid in range(land_idx.size()):
		var si := land_idx[tid]
		var reg := str(sites[si]["region"])
		var k := int(counts.get(reg, 0))
		counts[reg] = k + 1
		var poly: Array[Vector2] = cells[si]
		var cx := 0.0
		var cy := 0.0
		var shape_p := PackedVector2Array()
		for pt in poly:
			shape_p.append(pt)
			cx += pt.x
			cy += pt.y
		var at_pt := Vector2(cx / float(maxi(1, poly.size())), cy / float(maxi(1, poly.size())))

		var land_nb: Array[int] = []
		for other_tid in range(land_idx.size()):
			if other_tid == tid:
				continue
			var oj := land_idx[other_tid]
			var opoly: Array[Vector2] = cells[oj]
			var shared := 0
			for p1 in poly:
				for p2 in opoly:
					if absf(p1.x - p2.x) < 0.05 and absf(p1.y - p2.y) < 0.05:
						shared += 1
						break
				if shared >= 2:
					break
			if shared >= 2:
				land_nb.append(other_tid)

		var rnames: Array = NAMES[reg]
		var tname := str(rnames[k]) if k < rnames.size() else "Isle %d" % tid
		territories.append({
			"id": tid,
			"name": tname,
			"region": reg,
			"shape": shape_p,
			"at": at_pt,
			"land": land_nb,
			"sea": [] as Array[int],
			"neighbors": land_nb.duplicate(),
		})

	var sea_routes: Array = []
	for pair in SEA_LATTICE:
		var a_cr: Array = pair[0]
		var b_cr: Array = pair[1]
		var ta := _find_tid(sites, id_of, int(a_cr[0]), int(a_cr[1]))
		var tb := _find_tid(sites, id_of, int(b_cr[0]), int(b_cr[1]))
		if ta >= 0 and tb >= 0:
			sea_routes.append([ta, tb])
			(territories[ta]["sea"] as Array).append(tb)
			(territories[tb]["sea"] as Array).append(ta)
			if not (territories[ta]["neighbors"] as Array).has(tb):
				(territories[ta]["neighbors"] as Array).append(tb)
			if not (territories[tb]["neighbors"] as Array).has(ta):
				(territories[tb]["neighbors"] as Array).append(ta)

	var in_region := {}
	for r in REGION_IDS:
		in_region[r] = [] as Array[int]
	for t in territories:
		(in_region[str(t["region"])] as Array).append(int(t["id"]))

	_map_cache = {
		"territories": territories,
		"sea_routes": sea_routes,
		"in_region": in_region,
		"count": territories.size(),
	}
	return _map_cache


static func _find_tid(sites: Array[Dictionary], id_of: Dictionary, c: int, r: int) -> int:
	for i in range(sites.size()):
		if int(sites[i]["c"]) == c and int(sites[i]["r"]) == r:
			return int(id_of.get(i, -1))
	return -1


static func win_at(n_players: int) -> int:
	return int(WIN_AT_BY_N.get(clampi(n_players, 2, 4), 16))


static func adjacent(a: int, b: int) -> bool:
	var m := get_map()
	var t: Dictionary = (m["territories"] as Array)[a]
	return (t["neighbors"] as Array).has(b)


static func held(s: Dictionary, seat: int) -> int:
	var k := 0
	for o_v in (s["owner"] as Array):
		if int(o_v) == seat:
			k += 1
	return k


static func total_armies(s: Dictionary, seat: int) -> int:
	var sum := 0
	var own: Array = s["owner"]
	var arm: Array = s["armies"]
	for i in range(own.size()):
		if int(own[i]) == seat:
			sum += int(arm[i])
	return sum


static func alive(s: Dictionary, seat: int) -> bool:
	return held(s, seat) > 0


static func regions_of(s: Dictionary, seat: int) -> Array[String]:
	var in_reg: Dictionary = get_map()["in_region"]
	var own: Array = s["owner"]
	var out: Array[String] = []
	for r in REGION_IDS:
		var all_mine := true
		for tid_v in (in_reg[r] as Array):
			if int(own[int(tid_v)]) != seat:
				all_mine = false
				break
		if all_mine:
			out.append(r)
	return out


static func muster_for(s: Dictionary, seat: int) -> int:
	var base := maxi(MIN_MUSTER, int(held(s, seat) / 3))
	var bonus := 0
	for r in regions_of(s, seat):
		bonus += int(REGIONS[r]["bonus"])
	var sp := 1 if bool((s["spoils"] as Array)[seat]) else 0
	return base + bonus + sp


static func _start_turn(s: Dictionary, seat: int) -> Dictionary:
	var ns := clone_state(s)
	ns["to_move"] = seat
	ns["phase"] = "muster"
	ns["took_now"] = false
	ns["battle"] = {}
	var opening := 1 if (int(ns["turns"]) == 0 and int(ns["n"]) == 2) else 0
	ns["muster"] = maxi(1, muster_for(ns, seat) - opening)
	(ns["spoils"] as Array)[seat] = false
	return ns


static func new_game(seed_val: int = 0, first_seat: int = 0, n_players: int = 4) -> Dictionary:
	var n := clampi(n_players, 2, 4)
	var m := get_map()
	var cnt := int(m["count"])
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var order: Array[int] = []
	for i in range(cnt):
		order.append(i)
	for i in range(cnt - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var tmp := order[i]
		order[i] = order[j]
		order[j] = tmp

	var owner: Array[int] = []
	var armies: Array[int] = []
	for _i in range(cnt):
		owner.append(NEUTRAL)
		armies.append(START_ARMIES)

	var each := int(START_LAND_BY_N[n])
	var f := posmod(first_seat, n)
	for k in range(each * n):
		owner[order[k]] = posmod(f + n - 1 - (k % n), n)

	var spoils: Array[bool] = []
	for _i in range(n):
		spoils.append(false)

	var s := {
		"n": n,
		"win_at": win_at(n),
		"owner": owner,
		"armies": armies,
		"phase": "muster",
		"muster": 0,
		"took_now": false,
		"spoils": spoils,
		"to_move": f,
		"first": f,
		"season": 1,
		"over": false,
		"champ": -1,
		"turns": 0,
		"seed": rng.randi(),
		"battle": {},
	}
	return _start_turn(s, f)


static func clone_state(s: Dictionary) -> Dictionary:
	return {
		"n": int(s["n"]),
		"win_at": int(s["win_at"]),
		"owner": (s["owner"] as Array).duplicate(),
		"armies": (s["armies"] as Array).duplicate(),
		"phase": str(s["phase"]),
		"muster": int(s["muster"]),
		"took_now": bool(s["took_now"]),
		"spoils": (s["spoils"] as Array).duplicate(),
		"to_move": int(s["to_move"]),
		"first": int(s["first"]),
		"season": int(s["season"]),
		"over": bool(s["over"]),
		"champ": int(s["champ"]),
		"turns": int(s["turns"]),
		"seed": int(s["seed"]),
		"battle": (s["battle"] as Dictionary).duplicate(true),
	}


static func can_attack(s: Dictionary, from_t: int, to_t: int) -> bool:
	if str(s["phase"]) != "attack":
		return false
	var seat := int(s["to_move"])
	var own: Array = s["owner"]
	return int(own[from_t]) == seat and int(own[to_t]) != seat and int((s["armies"] as Array)[from_t]) >= 2 and adjacent(from_t, to_t)


static func can_march(s: Dictionary, from_t: int, to_t: int) -> bool:
	if str(s["phase"]) != "march" or from_t == to_t:
		return false
	var seat := int(s["to_move"])
	var own: Array = s["owner"]
	return int(own[from_t]) == seat and int(own[to_t]) == seat and int((s["armies"] as Array)[from_t]) >= 2 and adjacent(from_t, to_t)


static func _clash(s: Dictionary, from_t: int, to_t: int) -> Dictionary:
	var ns := clone_state(s)
	var arm: Array = ns["armies"]
	var own: Array = ns["owner"]
	var defender := int(own[to_t])
	var a_cnt := mini(ATTACK_DICE, int(arm[from_t]) - 1)
	var d_cnt := mini(DEFEND_DICE, int(arm[to_t]))

	var rng := RandomNumberGenerator.new()
	rng.seed = int(ns["seed"])
	var att_rolls: Array[int] = []
	for _i in range(a_cnt):
		att_rolls.append(rng.randi_range(1, 6))
	att_rolls.sort()
	att_rolls.reverse()
	var def_rolls: Array[int] = []
	for _i in range(d_cnt):
		def_rolls.append(rng.randi_range(1, 6))
	def_rolls.sort()
	def_rolls.reverse()
	ns["seed"] = rng.randi()

	var hits_a := 0
	for r in att_rolls:
		if r >= ATTACK_HIT:
			hits_a += 1
	var hits_d := 0
	for r in def_rolls:
		if r >= DEFEND_HIT:
			hits_d += 1

	var lost_d := mini(int(arm[to_t]), hits_a)
	var lost_a := mini(a_cnt, hits_d)
	arm[from_t] = int(arm[from_t]) - lost_a
	arm[to_t] = int(arm[to_t]) - lost_d

	var took := false
	if int(arm[to_t]) == 0 and int(arm[from_t]) > 1:
		took = true
		own[to_t] = int(ns["to_move"])
		arm[to_t] = int(arm[from_t]) - 1
		arm[from_t] = 1
	elif int(arm[to_t]) == 0:
		arm[to_t] = 1

	ns["battle"] = {
		"from": from_t,
		"to": to_t,
		"defender": defender,
		"attack": att_rolls,
		"defend": def_rolls,
		"lost_a": lost_a,
		"lost_d": lost_d,
		"took": took,
		"eliminated": (took and defender != NEUTRAL and not alive(ns, defender)),
	}
	ns["took_now"] = bool(ns["took_now"]) or took
	return ns


static func _settle(s: Dictionary) -> Dictionary:
	if bool(s["over"]):
		return s
	var n := int(s["n"])
	var living: Array[int] = []
	for i in range(n):
		if alive(s, i):
			living.append(i)
	if living.size() == 1:
		s["over"] = true
		s["champ"] = living[0]
		return s
	var goal := int(s["win_at"])
	for i in living:
		if held(s, i) >= goal:
			s["over"] = true
			s["champ"] = i
			return s
	return s


static func _count_leader(s: Dictionary) -> int:
	var n := int(s["n"])
	var best_seat := -1
	var best_h := -1
	var best_a := -1
	var tied := false
	for i in range(n):
		if not alive(s, i):
			continue
		var h := held(s, i)
		var a := total_armies(s, i)
		if h > best_h or (h == best_h and a > best_a):
			best_seat = i
			best_h = h
			best_a = a
			tied = false
		elif h == best_h and a == best_a:
			tied = true
	return -1 if tied else best_seat


static func _end_turn(s: Dictionary) -> Dictionary:
	var ns := clone_state(s)
	var n := int(ns["n"])
	ns["turns"] = int(ns["turns"]) + 1
	(ns["spoils"] as Array)[int(ns["to_move"])] = bool(ns["took_now"])

	var nxt := (int(ns["to_move"]) + 1) % n
	var season := int(ns["season"])
	for _guard in range(n):
		if nxt == int(ns["first"]):
			season += 1
		if alive(ns, nxt):
			break
		nxt = (nxt + 1) % n

	if season > SEASONS:
		ns["over"] = true
		ns["champ"] = _count_leader(ns)
		return ns

	ns["season"] = season
	return _start_turn(ns, nxt)


static func act(s: Dictionary, a: Dictionary) -> Dictionary:
	if bool(s["over"]):
		return s
	var seat := int(s["to_move"])
	var kind := str(a.get("kind", ""))

	match kind:
		"place":
			var tid := int(a.get("t", -1))
			var n := int(a.get("n", 1))
			if str(s["phase"]) != "muster" or tid < 0 or int((s["owner"] as Array)[tid]) != seat or n < 1 or n > int(s["muster"]):
				return s
			var ns := clone_state(s)
			(ns["armies"] as Array)[tid] = int((ns["armies"] as Array)[tid]) + n
			ns["muster"] = int(ns["muster"]) - n
			if int(ns["muster"]) <= 0:
				ns["phase"] = "attack"
			return ns
		"attack":
			var from_t := int(a.get("from", -1))
			var to_t := int(a.get("to", -1))
			var fight_all := bool(a.get("all", false))
			if from_t < 0 or to_t < 0 or not can_attack(s, from_t, to_t):
				return s
			var ns := _clash(s, from_t, to_t)
			var guard := 0
			while fight_all and not bool((ns["battle"] as Dictionary).get("took", false)) and int((ns["armies"] as Array)[from_t]) >= 2 and guard < 40:
				guard += 1
				ns = _clash(ns, from_t, to_t)
			ns = _settle(ns)
			if bool(ns["over"]):
				ns["turns"] = int(ns["turns"]) + 1
			return ns
		"hold":
			if str(s["phase"]) != "attack":
				return s
			var ns := clone_state(s)
			ns["phase"] = "march"
			ns["battle"] = {}
			return ns
		"march":
			var from_t := int(a.get("from", -1))
			var to_t := int(a.get("to", -1))
			var n := int(a.get("n", 1))
			if from_t < 0 or to_t < 0 or not can_march(s, from_t, to_t) or n < 1 or n > int((s["armies"] as Array)[from_t]) - 1:
				return s
			var ns := clone_state(s)
			(ns["armies"] as Array)[from_t] = int((ns["armies"] as Array)[from_t]) - n
			(ns["armies"] as Array)[to_t] = int((ns["armies"] as Array)[to_t]) + n
			return _end_turn(ns)
		"done":
			if str(s["phase"]) != "march":
				return s
			return _end_turn(s)
	return s


static func winner(s: Dictionary) -> int:
	return int(s["champ"]) if bool(s["over"]) else -1
