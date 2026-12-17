extends RefCounted
const RpgCatalog := preload("res://scripts/catalog.gd")
## Shared Turn-Based Tabletop Roguelike Engine for Kettle Creek!
## Powers every RPG system, Game Master, and adventure module in RpgCatalog:
## procedural room-and-corridor dungeons, FOV/fog of war, modular dice rules (d20 / 2d6 / d100),
## pluggable system clocks (Torchlight / Sec-Alert / Sanity), AI party companions, traps,
## loot chests, leveling, boss fights, and KoDT-style GM + party table banter!

const MAP_W := 21
const MAP_H := 15

const T_WALL := 0
const T_FLOOR := 1
const T_STAIRS := 2
const T_CHEST := 3
const T_NODE := 4
const T_TRAP_HIDDEN := 5
const T_TRAP_SHOWN := 6
const T_TRAP_SPRUNG := 7


static func new_run(module_id: String, class_idx: int = 0, seed_val: int = 0) -> Dictionary:
	var mod := RpgCatalog.get_module(module_id)
	var classes: Array = mod["classes"]
	var cidx := clampi(class_idx, 0, classes.size() - 1)
	var cls: Dictionary = classes[cidx]
	var rng := RandomNumberGenerator.new()
	if seed_val != 0:
		rng.seed = seed_val
	else:
		rng.randomize()

	var skills_state: Array[Dictionary] = []
	for sk in (cls["skills"] as Array):
		var d := (sk as Dictionary).duplicate(true)
		d["cd_left"] = 0
		skills_state.append(d)

	var hero := {
		"name": str(cls["name"]),
		"class_id": str(cls["id"]),
		"glyph": str(cls["glyph"]),
		"color": cls["color"],
		"x": 1,
		"y": 1,
		"hp": int(cls["hp"]),
		"max_hp": int(cls["hp"]),
		"atk": int(cls["atk"]),
		"ac": int(cls["ac"]),
		"dmg_min": int(cls["dmg_min"]),
		"dmg_max": int(cls["dmg_max"]),
		"level": 1,
		"xp": 0,
		"next_xp": 55,
		"gold": 0,
		"potions": 2,
		"weapon_bonus": 0,
		"skills": skills_state,
	}

	var allies: Array[Dictionary] = []
	for p_v in (mod["party"] as Array):
		var p: Dictionary = p_v
		allies.append({
			"npc_id": str(p["npc_id"]),
			"name": str(p["char_name"]),
			"glyph": str(p["glyph"]),
			"color": p["color"],
			"role": str(p["role"]),
			"x": 1,
			"y": 1,
			"hp": int(p["hp"]),
			"max_hp": int(p["hp"]),
			"atk": int(p["atk"]),
			"ac": int(p["ac"]),
			"dmg_min": int(p["dmg_min"]),
			"dmg_max": int(p["dmg_max"]),
			"heal_cd": 0,
			"alive": true,
			"banter_hit": p["banter_hit"],
			"banter_heal": p["banter_heal"],
			"banter_loot": p["banter_loot"],
		})

	var s := {
		"module_id": str(mod["id"]),
		"floor": 1,
		"max_floors": int(mod["floors"]),
		"turn": 0,
		"clock": int(mod["clock_start"]),
		"clock_max": int(mod["clock_max"]),
		"seed": rng.randi(),
		"hero": hero,
		"allies": allies,
		"enemies": [] as Array[Dictionary],
		"tiles": [] as Array[int],
		"vis": [] as Array[int], # 0 = unseen, 1 = explored, 2 = visible
		"rooms": [] as Array[Rect2i],
		"over": false,
		"won": false,
		"boss_slain": false,
		"kills": 0,
		"last_roll": "Ready to roll!",
		"gm_line": str(mod["gm_intro"]),
		"events": [] as Array[Dictionary], # {"speaker": String, "text": String, "kind": String}
		"pops": [] as Array[Dictionary], # {"x": int, "y": int, "text": String, "color": Color}
	}
	_generate_floor(s, 1)
	return s


static func _rng_from(s: Dictionary) -> RandomNumberGenerator:
	var r := RandomNumberGenerator.new()
	r.seed = int(s["seed"])
	return r


static func _save_rng(s: Dictionary, r: RandomNumberGenerator) -> void:
	s["seed"] = r.randi()


static func _idx(x: int, y: int) -> int:
	return y * MAP_W + x


static func _in_bounds(x: int, y: int) -> bool:
	return x >= 1 and x < MAP_W - 1 and y >= 1 and y < MAP_H - 1


static func _log(s: Dictionary, speaker: String, text: String, kind: String = "info") -> void:
	var evs: Array = s["events"]
	evs.append({"speaker": speaker, "text": text, "kind": kind})
	if evs.size() > 16:
		evs.remove_at(0)


static func _pop(s: Dictionary, x: int, y: int, text: String, col: Color) -> void:
	(s["pops"] as Array).append({"x": x, "y": y, "text": text, "color": col})


static func _pick(arr: Array, r: RandomNumberGenerator) -> String:
	if arr.is_empty():
		return ""
	return str(arr[r.randi_range(0, arr.size() - 1)])


static func _generate_floor(s: Dictionary, floor_num: int) -> void:
	var mod := RpgCatalog.get_module(str(s["module_id"]))
	var r := _rng_from(s)
	s["floor"] = floor_num
	s["pops"] = []

	var tiles: Array[int] = []
	var vis: Array[int] = []
	tiles.resize(MAP_W * MAP_H)
	vis.resize(MAP_W * MAP_H)
	for i in range(MAP_W * MAP_H):
		tiles[i] = T_WALL
		vis[i] = 0

	var rooms: Array[Rect2i] = []
	for _attempt in range(55):
		if rooms.size() >= 7:
			break
		var rw := r.randi_range(3, 5)
		var rh := r.randi_range(3, 4)
		var rx := r.randi_range(1, MAP_W - rw - 2)
		var ry := r.randi_range(1, MAP_H - rh - 2)
		var rect := Rect2i(rx, ry, rw, rh)
		var padded := rect.grow(1)
		var overlaps := false
		for other in rooms:
			if padded.intersects(other):
				overlaps = true
				break
		if not overlaps:
			rooms.append(rect)
			for yy in range(ry, ry + rh):
				for xx in range(rx, rx + rw):
					tiles[_idx(xx, yy)] = T_FLOOR

	# Fallback guaranteed minimum rooms if RNG got unlucky
	if rooms.size() < 2:
		var r0 := Rect2i(2, 2, 4, 4)
		var r1 := Rect2i(MAP_W - 7, MAP_H - 6, 4, 4)
		rooms = [r0, r1]
		for rect in rooms:
			for yy in range(rect.position.y, rect.end.y):
				for xx in range(rect.position.x, rect.end.x):
					tiles[_idx(xx, yy)] = T_FLOOR

	# Connect every room center in order with L-shaped hallways
	for i in range(1, rooms.size()):
		var a := rooms[i - 1].get_center()
		var b := rooms[i].get_center()
		if r.randf() < 0.5:
			_carve_h(tiles, a.x, b.x, a.y)
			_carve_v(tiles, a.y, b.y, b.x)
		else:
			_carve_v(tiles, a.y, b.y, a.x)
			_carve_h(tiles, a.x, b.x, b.y)

	s["tiles"] = tiles
	s["vis"] = vis
	s["rooms"] = rooms

	# Place Hero & Party in Room 0
	var start_room := rooms[0]
	var sc := start_room.get_center()
	var hero: Dictionary = s["hero"]
	hero["x"] = sc.x
	hero["y"] = sc.y

	var used_pos := {Vector2i(sc.x, sc.y): true}
	for ally_v in (s["allies"] as Array):
		var ally: Dictionary = ally_v
		# Revive fallen party members with half HP on new floor!
		if not bool(ally["alive"]):
			ally["alive"] = true
			ally["hp"] = maxi(1, int(ally["max_hp"]) / 2)
		var placed := false
		for yy in range(start_room.position.y, start_room.end.y):
			for xx in range(start_room.position.x, start_room.end.x):
				var p := Vector2i(xx, yy)
				if not used_pos.has(p):
					ally["x"] = xx
					ally["y"] = yy
					used_pos[p] = true
					placed = true
					break
			if placed:
				break

	# Furthest room from Room 0 gets Stairs (Floors 1-2) or Boss (Floor 3)
	var far_idx := rooms.size() - 1
	var far_dist := -1
	for i in range(1, rooms.size()):
		var c := rooms[i].get_center()
		var d := absi(c.x - sc.x) + absi(c.y - sc.y)
		if d > far_dist:
			far_dist = d
			far_idx = i
	var goal_c := rooms[far_idx].get_center()

	var enemies: Array[Dictionary] = []
	var is_boss_floor := (floor_num >= int(s["max_floors"]))
	if not is_boss_floor:
		tiles[_idx(goal_c.x, goal_c.y)] = T_STAIRS
		used_pos[goal_c] = true
	else:
		var b_tpl: Dictionary = mod["boss"]
		enemies.append({
			"id": 999,
			"name": str(b_tpl["name"]),
			"glyph": str(b_tpl["glyph"]),
			"color": b_tpl["color"],
			"x": goal_c.x,
			"y": goal_c.y,
			"hp": int(b_tpl["hp"]),
			"max_hp": int(b_tpl["hp"]),
			"atk": int(b_tpl["atk"]),
			"ac": int(b_tpl["ac"]),
			"dmg_min": int(b_tpl["dmg_min"]),
			"dmg_max": int(b_tpl["dmg_max"]),
			"xp": int(b_tpl["xp"]),
			"stun": 0,
			"boss": true,
		})
		used_pos[goal_c] = true

	# Populate middle rooms with Chests, System Nodes, Hidden Traps & Enemies
	var pool: Array[Dictionary] = []
	for e_v in (mod["enemies"] as Array):
		var e: Dictionary = e_v
		if int(e["floor_min"]) <= floor_num:
			pool.append(e)

	var next_eid := 1
	var chests_placed := 0
	var nodes_placed := 0
	var traps_placed := 0

	for ri in range(1, rooms.size()):
		var rm := rooms[ri]
		# 1-2 enemies per non-start room
		var ecnt := 1 if ri == far_idx and is_boss_floor else r.randi_range(1, 2)
		for _k in range(ecnt):
			var pt := _free_tile_in_room(rm, tiles, used_pos, r)
			if pt.x >= 0 and not pool.is_empty():
				var tpl := pool[r.randi_range(0, pool.size() - 1)]
				var hp_scale := int(tpl["hp"]) + (floor_num - 1) * 3
				enemies.append({
					"id": next_eid,
					"name": str(tpl["name"]),
					"glyph": str(tpl["glyph"]),
					"color": tpl["color"],
					"x": pt.x,
					"y": pt.y,
					"hp": hp_scale,
					"max_hp": hp_scale,
					"atk": int(tpl["atk"]),
					"ac": int(tpl["ac"]),
					"dmg_min": int(tpl["dmg_min"]),
					"dmg_max": int(tpl["dmg_max"]),
					"xp": int(tpl["xp"]),
					"stun": 0,
					"boss": false,
				})
				next_eid += 1
				used_pos[pt] = true

		if chests_placed < 3 and r.randf() < 0.65:
			var cp := _free_tile_in_room(rm, tiles, used_pos, r)
			if cp.x >= 0:
				tiles[_idx(cp.x, cp.y)] = T_CHEST
				used_pos[cp] = true
				chests_placed += 1
		if nodes_placed < 2 and r.randf() < 0.55:
			var np := _free_tile_in_room(rm, tiles, used_pos, r)
			if np.x >= 0:
				tiles[_idx(np.x, np.y)] = T_NODE
				used_pos[np] = true
				nodes_placed += 1
		if traps_placed < 3 and r.randf() < 0.60:
			var tp := _free_tile_in_room(rm, tiles, used_pos, r)
			if tp.x >= 0:
				tiles[_idx(tp.x, tp.y)] = T_TRAP_HIDDEN
				used_pos[tp] = true
				traps_placed += 1

	# Ensure at least 1 chest & 1 system node per floor
	if chests_placed == 0 and rooms.size() >= 2:
		var cp := _free_tile_in_room(rooms[1], tiles, used_pos, r)
		if cp.x >= 0:
			tiles[_idx(cp.x, cp.y)] = T_CHEST
			used_pos[cp] = true
	if nodes_placed == 0 and rooms.size() >= 2:
		var np := _free_tile_in_room(rooms[rooms.size() - 1], tiles, used_pos, r)
		if np.x >= 0:
			tiles[_idx(np.x, np.y)] = T_NODE
			used_pos[np] = true

	s["enemies"] = enemies
	_save_rng(s, r)

	var fl_lines: Array = mod["gm_floor"]
	var fl_desc := str(fl_lines[mini(floor_num - 1, fl_lines.size() - 1)])
	s["gm_line"] = fl_desc
	var gm_name := str(RpgCatalog.get_npc(str(mod["gm_id"]))["first"])
	_log(s, "GM %s" % gm_name, fl_desc, "gm")
	_recompute_fov(s)


static func _carve_h(tiles: Array[int], x0: int, x1: int, y: int) -> void:
	for x in range(mini(x0, x1), maxi(x0, x1) + 1):
		if _in_bounds(x, y):
			tiles[_idx(x, y)] = T_FLOOR


static func _carve_v(tiles: Array[int], y0: int, y1: int, x: int) -> void:
	for y in range(mini(y0, y1), maxi(y0, y1) + 1):
		if _in_bounds(x, y):
			tiles[_idx(x, y)] = T_FLOOR


static func _free_tile_in_room(rm: Rect2i, tiles: Array[int], used: Dictionary, r: RandomNumberGenerator) -> Vector2i:
	for _t in range(18):
		var x := r.randi_range(rm.position.x, rm.end.x - 1)
		var y := r.randi_range(rm.position.y, rm.end.y - 1)
		var p := Vector2i(x, y)
		if tiles[_idx(x, y)] == T_FLOOR and not used.has(p):
			return p
	return Vector2i(-1, -1)


static func vision_radius(s: Dictionary) -> int:
	var mod := RpgCatalog.get_module(str(s["module_id"]))
	var ckind := str(mod["clock_kind"])
	var cv := int(s["clock"])
	if ckind == "torch":
		if cv >= 35:
			return 6
		if cv >= 15:
			return 4
		return 3
	if ckind == "sanity":
		return 4 if cv < 35 else 6
	return 6


static func _recompute_fov(s: Dictionary) -> void:
	var tiles: Array = s["tiles"]
	var vis: Array = s["vis"]
	for i in range(vis.size()):
		if int(vis[i]) == 2:
			vis[i] = 1
	var rad := vision_radius(s)
	var origins: Array[Vector2i] = [Vector2i(int(s["hero"]["x"]), int(s["hero"]["y"]))]
	for a_v in (s["allies"] as Array):
		var a: Dictionary = a_v
		if bool(a["alive"]):
			origins.append(Vector2i(int(a["x"]), int(a["y"])))

	for orig in origins:
		for dy in range(-rad, rad + 1):
			for dx in range(-rad, rad + 1):
				if dx * dx + dy * dy > rad * rad:
					continue
				var tx := orig.x + dx
				var ty := orig.y + dy
				if tx < 0 or tx >= MAP_W or ty < 0 or ty >= MAP_H:
					continue
				if _has_los(tiles, orig.x, orig.y, tx, ty):
					vis[_idx(tx, ty)] = 2


static func _has_los(tiles: Array, x0: int, y0: int, x1: int, y1: int) -> bool:
	var dx := absi(x1 - x0)
	var dy := absi(y1 - y0)
	var sx := 1 if x0 < x1 else -1
	var sy := 1 if y0 < y1 else -1
	var err := dx - dy
	var cx := x0
	var cy := y0
	while cx != x1 or cy != y1:
		var e2 := 2 * err
		if e2 > -dy:
			err -= dy
			cx += sx
		if e2 < dx:
			err += dx
			cy += sy
		if cx == x1 and cy == y1:
			return true
		if int(tiles[_idx(cx, cy)]) == T_WALL:
			return false
	return true


static func _enemy_at(s: Dictionary, x: int, y: int) -> Dictionary:
	for e_v in (s["enemies"] as Array):
		var e: Dictionary = e_v
		if int(e["hp"]) > 0 and int(e["x"]) == x and int(e["y"]) == y:
			return e
	return {}


static func _ally_at(s: Dictionary, x: int, y: int) -> Dictionary:
	for a_v in (s["allies"] as Array):
		var a: Dictionary = a_v
		if bool(a["alive"]) and int(a["x"]) == x and int(a["y"]) == y:
			return a
	return {}


static func _roll_attack(mod: Dictionary, atk: int, target_ac: int, dmg_min: int, dmg_max: int, r: RandomNumberGenerator, force_crit: bool = false) -> Dictionary:
	var sys := str(mod["dice_system"])
	var base_dmg := r.randi_range(dmg_min, dmg_max)
	if force_crit:
		return {"hit": true, "crit": true, "fumble": false, "dmg": base_dmg * 2, "text": "CRIT SKILL! Guaranteed 2× → %d dmg!" % (base_dmg * 2)}

	if sys == "d20":
		var roll := r.randi_range(1, 20)
		var total := roll + atk
		if roll == 20:
			return {"hit": true, "crit": true, "fumble": false, "dmg": base_dmg * 2, "text": "d20 [20] NAT CRIT! → %d dmg" % (base_dmg * 2)}
		if roll == 1:
			return {"hit": false, "crit": false, "fumble": true, "dmg": 0, "text": "d20 [1] FUMBLE! Missed!"}
		var hit := total >= target_ac
		return {"hit": hit, "crit": false, "fumble": false, "dmg": base_dmg if hit else 0, "text": "d20 [%d]+%d=%d vs AC %d → %s" % [roll, atk, total, target_ac, "%d dmg" % base_dmg if hit else "MISS"]}
	elif sys == "2d6":
		var d1 := r.randi_range(1, 6)
		var d2 := r.randi_range(1, 6)
		var total := d1 + d2 + atk
		if total >= 10:
			var cd := int(ceil(float(base_dmg) * 1.5))
			return {"hit": true, "crit": true, "fumble": false, "dmg": cd, "text": "2d6 [%d,%d]+%d=%d CRIT! → %d dmg" % [d1, d2, atk, total, cd]}
		if total >= 7:
			return {"hit": true, "crit": false, "fumble": false, "dmg": base_dmg, "text": "2d6 [%d,%d]+%d=%d → HIT (%d dmg)" % [d1, d2, atk, total, base_dmg]}
		return {"hit": false, "crit": false, "fumble": total <= 5, "dmg": 0, "text": "2d6 [%d,%d]+%d=%d → MISS" % [d1, d2, atk, total]}
	else:
		# d100 Percentile Roll-Under
		var roll := r.randi_range(1, 100)
		if roll <= 8:
			return {"hit": true, "crit": true, "fumble": false, "dmg": base_dmg * 2, "text": "d100 [%02d] ≤ %d%% IMPALE! → %d dmg" % [roll, atk, base_dmg * 2]}
		if roll >= 96:
			return {"hit": false, "crit": false, "fumble": true, "dmg": 0, "text": "d100 [%02d] DREAD FUMBLE!" % roll}
		var hit := roll <= atk
		return {"hit": hit, "crit": false, "fumble": false, "dmg": base_dmg if hit else 0, "text": "d100 [%02d] vs %d%% → %s" % [roll, atk, "%d dmg" % base_dmg if hit else "MISS"]}


static func act(s: Dictionary, action: Dictionary) -> Dictionary:
	if bool(s["over"]):
		return s
	s["pops"] = []
	var mod := RpgCatalog.get_module(str(s["module_id"]))
	var gm_name := "GM " + str(RpgCatalog.get_npc(str(mod["gm_id"]))["first"])
	var r := _rng_from(s)
	var hero: Dictionary = s["hero"]
	var kind := str(action.get("kind", "wait"))
	var acted := false

	match kind:
		"move":
			var dx := int(action.get("dx", 0))
			var dy := int(action.get("dy", 0))
			var nx := int(hero["x"]) + dx
			var ny := int(hero["y"]) + dy
			if nx >= 0 and nx < MAP_W and ny >= 0 and ny < MAP_H:
				var foe := _enemy_at(s, nx, ny)
				if not foe.is_empty():
					_hero_attack(s, mod, foe, r, false, 0)
					acted = true
				elif int((s["tiles"] as Array)[_idx(nx, ny)]) != T_WALL:
					# Swap seamlessly with allied party member if standing there!
					var ally := _ally_at(s, nx, ny)
					if not ally.is_empty():
						ally["x"] = int(hero["x"])
						ally["y"] = int(hero["y"])
					hero["x"] = nx
					hero["y"] = ny
					_handle_hero_tile(s, mod, gm_name, r)
					acted = true
		"skill":
			var slot := int(action.get("slot", 0))
			acted = _use_skill(s, mod, gm_name, slot, r)
		"potion":
			if int(hero["potions"]) > 0 and int(hero["hp"]) < int(hero["max_hp"]):
				hero["potions"] = int(hero["potions"]) - 1
				var heal := mini(16, int(hero["max_hp"]) - int(hero["hp"]))
				hero["hp"] = int(hero["hp"]) + heal
				s["last_roll"] = "Drank Potion → +%d HP!" % heal
				_pop(s, int(hero["x"]), int(hero["y"]), "+%d HP" % heal, Color(0.32, 0.92, 0.50))
				_log(s, "You", "Used a Healing Potion (+%d HP)." % heal, "heal")
				acted = true
		"search":
			_do_search(s, mod, gm_name, r)
			acted = true
		"wait":
			acted = true

	if not acted:
		_save_rng(s, r)
		return s

	# If we just descended stairs or won, finish turn cleanly without enemies hitting us on entry
	if bool(s["over"]):
		_save_rng(s, r)
		return s

	# Tick cooldowns & System Clock
	s["turn"] = int(s["turn"]) + 1
	for sk in (hero["skills"] as Array):
		if int(sk["cd_left"]) > 0:
			sk["cd_left"] = int(sk["cd_left"]) - 1
	_tick_clock(s, mod, gm_name, r)

	# AI Party Companions act
	_run_allies_turn(s, mod, r)

	# Enemies act
	if not bool(s["over"]):
		_run_enemies_turn(s, mod, gm_name, r)

	# Check Hero death
	if int(hero["hp"]) <= 0 and not bool(s["over"]):
		hero["hp"] = 0
		s["over"] = true
		s["won"] = false
		s["gm_line"] = str(mod["gm_lose"])
		_log(s, gm_name, str(mod["gm_lose"]), "gm")

	_recompute_fov(s)
	_save_rng(s, r)
	return s


static func _hero_attack(s: Dictionary, mod: Dictionary, foe: Dictionary, r: RandomNumberGenerator, force_crit: bool, bonus_dmg: int, stun_turns: int = 0) -> void:
	var hero: Dictionary = s["hero"]
	var gm_name := "GM " + str(RpgCatalog.get_npc(str(mod["gm_id"]))["first"])
	var atk_val := int(hero["atk"]) + int(hero["weapon_bonus"])
	var dmin := int(hero["dmg_min"]) + int(hero["weapon_bonus"]) + bonus_dmg
	var dmax := int(hero["dmg_max"]) + int(hero["weapon_bonus"]) + bonus_dmg
	var res := _roll_attack(mod, atk_val, int(foe["ac"]), dmin, dmax, r, force_crit)
	s["last_roll"] = str(res["text"])

	if bool(res["hit"]):
		var dmg := int(res["dmg"])
		foe["hp"] = int(foe["hp"]) - dmg
		if stun_turns > 0:
			foe["stun"] = maxi(int(foe["stun"]), stun_turns)
		_pop(s, int(foe["x"]), int(foe["y"]), "-%d%s" % [dmg, "!" if bool(res["crit"]) else ""], Color(1.0, 0.86, 0.25) if bool(res["crit"]) else Color(0.98, 0.42, 0.36))
		_log(s, "You", "Hit %s for %d dmg%s." % [str(foe["name"]), dmg, " (CRIT!)" if bool(res["crit"]) else ""], "hit")
		if bool(res["crit"]):
			var q := _pick(mod["gm_crit"], r)
			s["gm_line"] = q
			_log(s, gm_name, q, "gm")
		if int(foe["hp"]) <= 0:
			_on_enemy_killed(s, mod, foe, r)
	else:
		_pop(s, int(foe["x"]), int(foe["y"]), "MISS", Color(0.75, 0.78, 0.82))
		_log(s, "You", "Missed %s (%s)." % [str(foe["name"]), str(res["text"])], "miss")
		if bool(res["fumble"]):
			var q := _pick(mod["gm_fumble"], r)
			s["gm_line"] = q
			_log(s, gm_name, q, "gm")


static func _on_enemy_killed(s: Dictionary, mod: Dictionary, foe: Dictionary, r: RandomNumberGenerator) -> void:
	var hero: Dictionary = s["hero"]
	var gm_name := "GM " + str(RpgCatalog.get_npc(str(mod["gm_id"]))["first"])
	s["kills"] = int(s["kills"]) + 1
	var xp := int(foe["xp"])
	var loot_g := r.randi_range(8, 18) * int(s["floor"])
	hero["xp"] = int(hero["xp"]) + xp
	hero["gold"] = int(hero["gold"]) + loot_g
	_log(s, "Loot", "%s defeated! +%d XP, +%d %s." % [str(foe["name"]), xp, loot_g, str(mod["palette"]["loot_unit"])], "loot")

	# Level up check
	while int(hero["xp"]) >= int(hero["next_xp"]):
		hero["xp"] = int(hero["xp"]) - int(hero["next_xp"])
		hero["level"] = int(hero["level"]) + 1
		hero["next_xp"] = int(hero["next_xp"]) + 35
		hero["max_hp"] = int(hero["max_hp"]) + 6
		hero["hp"] = mini(int(hero["max_hp"]), int(hero["hp"]) + 10)
		hero["atk"] = int(hero["atk"]) + (4 if str(mod["dice_system"]) == "d100" else 1)
		hero["dmg_min"] = int(hero["dmg_min"]) + 1
		hero["dmg_max"] = int(hero["dmg_max"]) + 1
		_pop(s, int(hero["x"]), int(hero["y"]), "LV %d!" % int(hero["level"]), Color(0.98, 0.88, 0.28))
		_log(s, gm_name, "DING! You reached Level %d (+6 Max HP, +1 DMG)!" % int(hero["level"]), "gm")

	# Boss victory!
	if bool(foe["boss"]):
		s["boss_slain"] = true
		s["over"] = true
		s["won"] = true
		hero["gold"] = int(hero["gold"]) + 150
		s["gm_line"] = str(mod["gm_win"])
		_log(s, gm_name, str(mod["gm_win"]), "gm")


static func _handle_hero_tile(s: Dictionary, mod: Dictionary, gm_name: String, r: RandomNumberGenerator) -> void:
	var hero: Dictionary = s["hero"]
	var hx := int(hero["x"])
	var hy := int(hero["y"])
	var tiles: Array = s["tiles"]
	var t := int(tiles[_idx(hx, hy)])

	if t == T_CHEST:
		tiles[_idx(hx, hy)] = T_FLOOR
		var g := r.randi_range(22, 48) * int(s["floor"])
		hero["gold"] = int(hero["gold"]) + g
		var bonus_txt := ""
		var roll := r.randf()
		if roll < 0.45:
			hero["potions"] = int(hero["potions"]) + 1
			bonus_txt = " & +1 Potion"
		elif roll < 0.82:
			hero["weapon_bonus"] = int(hero["weapon_bonus"]) + 1
			bonus_txt = " & +1 Masterwork Gear!"
		else:
			hero["ac"] = int(hero["ac"]) + 1
			bonus_txt = " & +1 Armor!"
		_pop(s, hx, hy, "+%d%s" % [g, str(mod["palette"]["loot_unit"])], Color(0.98, 0.84, 0.26))
		_log(s, "Chest", "Opened treasure! +%d %s%s" % [g, str(mod["palette"]["loot_unit"]), bonus_txt], "loot")
		# Party companion chimes in on loot!
		var allies: Array = s["allies"]
		if not allies.is_empty():
			var a: Dictionary = allies[r.randi_range(0, allies.size() - 1)]
			var q := _pick(a["banter_loot"], r)
			if q != "":
				_log(s, str(a["name"]), q, "party")

	elif t == T_NODE:
		tiles[_idx(hx, hy)] = T_FLOOR
		var ckind := str(mod["clock_kind"])
		var nlbl := str(mod["palette"]["node_label"])
		if ckind == "torch":
			s["clock"] = mini(int(s["clock_max"]), int(s["clock"]) + 28)
			_pop(s, hx, hy, "+28 Torch", Color(0.98, 0.68, 0.22))
			_log(s, nlbl, "Lit a fresh torch at the Brazier! (+28 Torchlight)", "info")
		elif ckind == "alert":
			s["clock"] = maxi(0, int(s["clock"]) - 28)
			# Hacking terminal reveals the entire floor!
			var vis: Array = s["vis"]
			for i in range(vis.size()):
				if int(vis[i]) == 0:
					vis[i] = 1
			_pop(s, hx, hy, "-28% Alert!", Color(0.24, 0.94, 0.96))
			_log(s, nlbl, "Hacked Data Terminal! -28% Sec-Alert & full floor map revealed!", "info")
		else:
			s["clock"] = mini(int(s["clock_max"]), int(s["clock"]) + 30)
			hero["hp"] = mini(int(hero["max_hp"]), int(hero["hp"]) + 6)
			_pop(s, hx, hy, "+30 Sanity", Color(0.76, 0.62, 0.98))
			_log(s, nlbl, "Rested by the Lantern Shrine (+30 Sanity, +6 HP).", "heal")

	elif t == T_TRAP_HIDDEN or t == T_TRAP_SHOWN:
		tiles[_idx(hx, hy)] = T_TRAP_SPRUNG
		var dmg := r.randi_range(3, 6) + int(s["floor"])
		hero["hp"] = int(hero["hp"]) - dmg
		if str(mod["clock_kind"]) == "alert":
			s["clock"] = mini(int(s["clock_max"]), int(s["clock"]) + 12)
		elif str(mod["clock_kind"]) == "sanity":
			s["clock"] = maxi(0, int(s["clock"]) - 10)
		var q := _pick(mod["gm_trap"], r)
		s["gm_line"] = q
		_pop(s, hx, hy, "TRAP -%d" % dmg, Color(0.98, 0.30, 0.24))
		_log(s, gm_name, "%s (-%d HP)" % [q, dmg], "gm")

	elif t == T_STAIRS:
		var nxt := int(s["floor"]) + 1
		if nxt <= int(s["max_floors"]):
			_save_rng(s, r)
			_generate_floor(s, nxt)
			return


static func _use_skill(s: Dictionary, mod: Dictionary, gm_name: String, slot: int, r: RandomNumberGenerator) -> bool:
	var hero: Dictionary = s["hero"]
	var skills: Array = hero["skills"]
	if slot < 0 or slot >= skills.size():
		return false
	var sk: Dictionary = skills[slot]
	if int(sk["cd_left"]) > 0:
		return false

	var skind := str(sk["kind"])
	var srange := int(sk["range"])
	var hx := int(hero["x"])
	var hy := int(hero["y"])

	if skind == "heal_self":
		var heal := mini(12, int(hero["max_hp"]) - int(hero["hp"]))
		hero["hp"] = int(hero["hp"]) + heal
		var ckind := str(mod["clock_kind"])
		if ckind == "torch":
			s["clock"] = mini(int(s["clock_max"]), int(s["clock"]) + 12)
		elif ckind == "alert":
			s["clock"] = maxi(0, int(s["clock"]) - 10)
		else:
			s["clock"] = mini(int(s["clock_max"]), int(s["clock"]) + 20)
		sk["cd_left"] = int(sk["cd"]) + 1
		s["last_roll"] = "%s → +%d HP!" % [str(sk["name"]), heal]
		_pop(s, hx, hy, "+%d HP" % heal, Color(0.32, 0.94, 0.52))
		_log(s, "You", "Used %s (+%d HP)." % [str(sk["name"]), heal], "heal")
		return true

	if skind == "reveal_heal":
		var tiles: Array = s["tiles"]
		var found := 0
		for i in range(tiles.size()):
			if int(tiles[i]) == T_TRAP_HIDDEN:
				tiles[i] = T_TRAP_SHOWN
				found += 1
		var heal := mini(6, int(hero["max_hp"]) - int(hero["hp"]))
		hero["hp"] = int(hero["hp"]) + heal
		if str(mod["clock_kind"]) == "alert":
			s["clock"] = maxi(0, int(s["clock"]) - 15)
		elif str(mod["clock_kind"]) == "sanity":
			s["clock"] = mini(int(s["clock_max"]), int(s["clock"]) + 15)
		sk["cd_left"] = int(sk["cd"]) + 1
		s["last_roll"] = "%s → Revealed %d traps & +%d HP!" % [str(sk["name"]), found, heal]
		_pop(s, hx, hy, "SCAN!", Color(0.45, 0.92, 0.96))
		_log(s, "You", "Used %s: spotted %d traps & healed +%d HP." % [str(sk["name"]), found, heal], "info")
		return true

	if skind == "aoe_pulse":
		var hits := 0
		for e_v in (s["enemies"] as Array):
			var e: Dictionary = e_v
			if int(e["hp"]) <= 0:
				continue
			var d := maxi(absi(int(e["x"]) - hx), absi(int(e["y"]) - hy))
			if d <= srange:
				var dmg := r.randi_range(6, 10) + int(hero["weapon_bonus"])
				e["hp"] = int(e["hp"]) - dmg
				hits += 1
				_pop(s, int(e["x"]), int(e["y"]), "-%d!" % dmg, Color(0.96, 0.72, 0.24))
				if int(e["hp"]) <= 0:
					_on_enemy_killed(s, mod, e, r)
		if hits == 0:
			s["last_roll"] = "No enemies within %d tiles for %s!" % [srange, str(sk["name"])]
			return false
		sk["cd_left"] = int(sk["cd"]) + 1
		s["last_roll"] = "%s blasted %d foe(s)!" % [str(sk["name"]), hits]
		_log(s, "You", "Unleashed %s hitting %d foe(s)!" % [str(sk["name"]), hits], "hit")
		return true

	# Targeted single-enemy skills (stun_strike, crit_strike, ranged_blast)
	var target := _nearest_visible_enemy(s, hx, hy, srange)
	if target.is_empty():
		s["last_roll"] = "No visible foe within range %d for %s!" % [srange, str(sk["name"])]
		return false

	sk["cd_left"] = int(sk["cd"]) + 1
	if skind == "stun_strike":
		_hero_attack(s, mod, target, r, false, 3, 2)
		_log(s, "You", "%s stunned %s!" % [str(sk["name"]), str(target["name"])], "hit")
		return true
	if skind == "crit_strike":
		_hero_attack(s, mod, target, r, true, 1, 0)
		return true
	if skind == "ranged_blast":
		var dmg := r.randi_range(7, 11) + int(hero["weapon_bonus"])
		target["hp"] = int(target["hp"]) - dmg
		if str(mod["clock_kind"]) == "torch":
			s["clock"] = mini(int(s["clock_max"]), int(s["clock"]) + 4)
		elif str(mod["clock_kind"]) == "alert":
			s["clock"] = maxi(0, int(s["clock"]) - 8)
		s["last_roll"] = "%s → %d dmg to %s!" % [str(sk["name"]), dmg, str(target["name"])]
		_pop(s, int(target["x"]), int(target["y"]), "-%d" % dmg, Color(0.42, 0.86, 1.0))
		_log(s, "You", "Fired %s at %s for %d dmg!" % [str(sk["name"]), str(target["name"]), dmg], "hit")
		if int(target["hp"]) <= 0:
			_on_enemy_killed(s, mod, target, r)
		return true
	return false


static func _nearest_visible_enemy(s: Dictionary, x: int, y: int, max_range: int) -> Dictionary:
	var vis: Array = s["vis"]
	var best: Dictionary = {}
	var best_d := 999
	for e_v in (s["enemies"] as Array):
		var e: Dictionary = e_v
		if int(e["hp"]) <= 0:
			continue
		var ex := int(e["x"])
		var ey := int(e["y"])
		if int(vis[_idx(ex, ey)]) != 2:
			continue
		var d := maxi(absi(ex - x), absi(ey - y))
		if d <= max_range and d < best_d:
			best_d = d
			best = e
	return best


static func _do_search(s: Dictionary, mod: Dictionary, gm_name: String, r: RandomNumberGenerator) -> void:
	var hero: Dictionary = s["hero"]
	var hx := int(hero["x"])
	var hy := int(hero["y"])
	var tiles: Array = s["tiles"]
	var disarmed := 0
	for dy in range(-2, 3):
		for dx in range(-2, 3):
			var nx := hx + dx
			var ny := hy + dy
			if _in_bounds(nx, ny):
				var t := int(tiles[_idx(nx, ny)])
				if t == T_TRAP_HIDDEN or t == T_TRAP_SHOWN:
					tiles[_idx(nx, ny)] = T_TRAP_SPRUNG
					disarmed += 1
					hero["xp"] = int(hero["xp"]) + 10
					_pop(s, nx, ny, "DISARMED", Color(0.42, 0.90, 0.56))
	if disarmed > 0:
		s["last_roll"] = "Search Check → Disarmed %d trap(s) (+%d XP)!" % [disarmed, disarmed * 10]
		_log(s, gm_name, "Good eye! You spotted & disarmed %d trap(s)." % disarmed, "gm")
	else:
		s["last_roll"] = "Searched area — coast is clear!"


static func _tick_clock(s: Dictionary, mod: Dictionary, gm_name: String, r: RandomNumberGenerator) -> void:
	var ckind := str(mod["clock_kind"])
	if ckind == "torch":
		s["clock"] = maxi(0, int(s["clock"]) - 1)
		if int(s["clock"]) == 15:
			_log(s, gm_name, "Your torch gutters low—vision is shrinking! Find a Brazier!", "gm")
	elif ckind == "alert":
		# Security alert creeps up slowly when foes are visible
		var any_vis := false
		var vis: Array = s["vis"]
		for e_v in (s["enemies"] as Array):
			var e: Dictionary = e_v
			if int(e["hp"]) > 0 and int(vis[_idx(int(e["x"]), int(e["y"]))]) == 2:
				any_vis = true
				break
		if any_vis:
			s["clock"] = mini(int(s["clock_max"]), int(s["clock"]) + 2)
		if int(s["clock"]) >= 100:
			s["clock"] = 60
			# Spawn a corporate Sec-Drone reinforcement!
			var rm: Rect2i = (s["rooms"] as Array)[0]
			var pt := rm.get_center()
			var tpl: Dictionary = (mod["enemies"] as Array)[0]
			(s["enemies"] as Array).append({
				"id": 800 + int(s["turn"]),
				"name": "Strike Drone",
				"glyph": "D",
				"color": Color(0.98, 0.34, 0.42),
				"x": pt.x,
				"y": pt.y,
				"hp": 14,
				"max_hp": 14,
				"atk": 2,
				"ac": 12,
				"dmg_min": 3,
				"dmg_max": 6,
				"xp": 18,
				"stun": 0,
				"boss": false,
			})
			_log(s, gm_name, "ALERT 100%! Arcology dispatched a Strike Drone!", "gm")
	elif ckind == "sanity":
		# Eldritch dread if standing next to monsters
		var hero: Dictionary = s["hero"]
		for e_v in (s["enemies"] as Array):
			var e: Dictionary = e_v
			if int(e["hp"]) > 0 and maxi(absi(int(e["x"]) - int(hero["x"])), absi(int(e["y"]) - int(hero["y"]))) <= 2:
				s["clock"] = maxi(0, int(s["clock"]) - 2)
				break
		if int(s["clock"]) == 0:
			hero["hp"] = int(hero["hp"]) - 1


static func _run_allies_turn(s: Dictionary, mod: Dictionary, r: RandomNumberGenerator) -> void:
	var hero: Dictionary = s["hero"]
	var tiles: Array = s["tiles"]
	for ally_v in (s["allies"] as Array):
		var ally: Dictionary = ally_v
		if not bool(ally["alive"]):
			continue
		if int(ally["heal_cd"]) > 0:
			ally["heal_cd"] = int(ally["heal_cd"]) - 1

		var ax := int(ally["x"])
		var ay := int(ally["y"])

		# 1. Healer role heals hero or injured buddy if low!
		if str(ally["role"]) == "healer" and int(ally["heal_cd"]) == 0:
			if int(hero["hp"]) < int(hero["max_hp"]) * 65 / 100:
				var heal := mini(9, int(hero["max_hp"]) - int(hero["hp"]))
				hero["hp"] = int(hero["hp"]) + heal
				ally["heal_cd"] = 4
				_pop(s, int(hero["x"]), int(hero["y"]), "+%d HP" % heal, Color(0.40, 0.96, 0.62))
				_log(s, str(ally["name"]), "%s (+%d HP)" % [_pick(ally["banter_heal"], r), heal], "party")
				continue

		# 2. Attack adjacent enemy
		var foe := _nearest_visible_enemy(s, ax, ay, 1)
		if not foe.is_empty():
			var res := _roll_attack(mod, int(ally["atk"]), int(foe["ac"]), int(ally["dmg_min"]), int(ally["dmg_max"]), r, false)
			if bool(res["hit"]):
				var dmg := int(res["dmg"])
				foe["hp"] = int(foe["hp"]) - dmg
				_pop(s, int(foe["x"]), int(foe["y"]), "-%d" % dmg, ally["color"] as Color)
				if r.randf() < 0.35:
					_log(s, str(ally["name"]), "%s (%d dmg to %s)" % [_pick(ally["banter_hit"], r), dmg, str(foe["name"])], "party")
				if int(foe["hp"]) <= 0:
					_on_enemy_killed(s, mod, foe, r)
					if bool(s["over"]):
						return
			continue

		# 3. Move toward nearest visible enemy within 5 tiles, else follow Hero
		var target_pos := Vector2i(int(hero["x"]), int(hero["y"]))
		var near_foe := _nearest_visible_enemy(s, ax, ay, 5)
		if not near_foe.is_empty():
			target_pos = Vector2i(int(near_foe["x"]), int(near_foe["y"]))
		elif maxi(absi(ax - target_pos.x), absi(ay - target_pos.y)) <= 1:
			continue
		var step := _step_toward(s, tiles, ax, ay, target_pos.x, target_pos.y)
		if step.x >= 0:
			ally["x"] = step.x
			ally["y"] = step.y


static func _run_enemies_turn(s: Dictionary, mod: Dictionary, gm_name: String, r: RandomNumberGenerator) -> void:
	var hero: Dictionary = s["hero"]
	var tiles: Array = s["tiles"]
	var vis: Array = s["vis"]

	for e_v in (s["enemies"] as Array):
		var e: Dictionary = e_v
		if int(e["hp"]) <= 0:
			continue
		if int(e["stun"]) > 0:
			e["stun"] = int(e["stun"]) - 1
			_pop(s, int(e["x"]), int(e["y"]), "STUN", Color(0.95, 0.85, 0.30))
			continue

		var ex := int(e["x"])
		var ey := int(e["y"])
		# Only activate if visible or within 6 tiles of hero
		var hd := maxi(absi(ex - int(hero["x"])), absi(ey - int(hero["y"])))
		if int(vis[_idx(ex, ey)]) != 2 and hd > 6:
			continue

		# Pick nearest living party member (hero or ally)
		var best_target := hero
		var best_is_hero := true
		var best_d := hd
		for a_v in (s["allies"] as Array):
			var a: Dictionary = a_v
			if bool(a["alive"]):
				var d := maxi(absi(ex - int(a["x"])), absi(ey - int(a["y"])))
				if d < best_d:
					best_d = d
					best_target = a
					best_is_hero = false

		if best_d <= 1:
			var res := _roll_attack(mod, int(e["atk"]), int(best_target["ac"]), int(e["dmg_min"]), int(e["dmg_max"]), r, false)
			if bool(res["hit"]):
				var dmg := int(res["dmg"])
				best_target["hp"] = int(best_target["hp"]) - dmg
				_pop(s, int(best_target["x"]), int(best_target["y"]), "-%d" % dmg, Color(0.98, 0.28, 0.26))
				var tname := "you" if best_is_hero else str(best_target["name"])
				_log(s, str(e["name"]), "Struck %s for %d dmg!" % [tname, dmg], "enemy")
				if not best_is_hero and int(best_target["hp"]) <= 0:
					best_target["hp"] = 0
					best_target["alive"] = false
					_log(s, gm_name, "%s went down! Descend to the next floor to rally them." % str(best_target["name"]), "gm")
		else:
			var step := _step_toward(s, tiles, ex, ey, int(best_target["x"]), int(best_target["y"]))
			if step.x >= 0:
				e["x"] = step.x
				e["y"] = step.y


static func _step_toward(s: Dictionary, tiles: Array, x: int, y: int, tx: int, ty: int) -> Vector2i:
	var candidates: Array[Vector2i] = []
	var dx := signi(tx - x)
	var dy := signi(ty - y)
	if dx != 0:
		candidates.append(Vector2i(x + dx, y))
	if dy != 0:
		candidates.append(Vector2i(x, y + dy))
	if dx != 0 and dy != 0:
		candidates.append(Vector2i(x + dx, y + dy))
	for p in candidates:
		if not _in_bounds(p.x, p.y):
			continue
		if int(tiles[_idx(p.x, p.y)]) == T_WALL:
			continue
		if p.x == int(s["hero"]["x"]) and p.y == int(s["hero"]["y"]):
			continue
		if not _enemy_at(s, p.x, p.y).is_empty():
			continue
		if not _ally_at(s, p.x, p.y).is_empty():
			continue
		return p
	return Vector2i(-1, -1)


static func simulate_run(module_id: String, class_idx: int, seed_val: int) -> Dictionary:
	## Automated headless playtest agent for verifying dungeon connectivity, combat & progression!
	var s := new_run(module_id, class_idx, seed_val)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_val * 2654435761 + 19

	for _step in range(260):
		if bool(s["over"]):
			break
		var hero: Dictionary = s["hero"]
		var hx := int(hero["x"])
		var hy := int(hero["y"])

		# 1. Drink potion if hurt
		if int(hero["hp"]) < int(hero["max_hp"]) / 2 and int(hero["potions"]) > 0:
			s = act(s, {"kind": "potion"})
			continue

		# 2. Fire ready skill if foe visible
		var used_sk := false
		for si in range((hero["skills"] as Array).size()):
			var sk: Dictionary = (hero["skills"] as Array)[si]
			if int(sk["cd_left"]) == 0:
				var skind := str(sk["kind"])
				if (skind == "heal_self" or skind == "reveal_heal") and int(hero["hp"]) < int(hero["max_hp"]) * 70 / 100:
					s = act(s, {"kind": "skill", "slot": si})
					used_sk = true
					break
				elif skind != "heal_self" and skind != "reveal_heal":
					var f := _nearest_visible_enemy(s, hx, hy, int(sk["range"]))
					if not f.is_empty():
						s = act(s, {"kind": "skill", "slot": si})
						used_sk = true
						break
		if used_sk:
			continue

		# 3. Walk toward nearest visible enemy, else toward Stairs/Boss via BFS!
		var goal := Vector2i(-1, -1)
		var f_near := _nearest_visible_enemy(s, hx, hy, 5)
		if not f_near.is_empty():
			goal = Vector2i(int(f_near["x"]), int(f_near["y"]))
		else:
			var tiles: Array = s["tiles"]
			for y in range(MAP_H):
				for x in range(MAP_W):
					if int(tiles[_idx(x, y)]) == T_STAIRS:
						goal = Vector2i(x, y)
						break
			if goal.x < 0:
				for e_v in (s["enemies"] as Array):
					var e: Dictionary = e_v
					if int(e["hp"]) > 0:
						goal = Vector2i(int(e["x"]), int(e["y"]))
						break

		if goal.x >= 0:
			var next_step := _bfs_first_step(s["tiles"], Vector2i(hx, hy), goal)
			if next_step.x >= 0:
				s = act(s, {"kind": "move", "dx": next_step.x - hx, "dy": next_step.y - hy})
				continue

		s = act(s, {"kind": "search"})

	return {
		"won": bool(s["won"]),
		"over": bool(s["over"]),
		"floor": int(s["floor"]),
		"kills": int(s["kills"]),
		"turns": int(s["turn"]),
		"gold": int(s["hero"]["gold"]),
	}


static func _bfs_first_step(tiles: Array, start: Vector2i, goal: Vector2i) -> Vector2i:
	var q: Array[Vector2i] = [start]
	var prev := {start: start}
	var head := 0
	var dirs: Array[Vector2i] = [Vector2i(1, 0), Vector2i(-1, 0), Vector2i(0, 1), Vector2i(0, -1)]
	while head < q.size():
		var cur := q[head]
		head += 1
		if cur == goal:
			break
		for d in dirs:
			var nxt := cur + d
			if nxt.x < 0 or nxt.x >= MAP_W or nxt.y < 0 or nxt.y >= MAP_H:
				continue
			if prev.has(nxt):
				continue
			if int(tiles[_idx(nxt.x, nxt.y)]) == T_WALL:
				continue
			prev[nxt] = cur
			q.append(nxt)
	if not prev.has(goal):
		return Vector2i(-1, -1)
	var at := goal
	while prev[at] != start:
		at = prev[at]
	return at
