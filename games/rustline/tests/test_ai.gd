extends RefCounted
## The AI and the walkthrough (stack/07): every action it picks is legal, and the bot,
## playing your side, beats the enemy AI on Outpost within 40 rounds without losing its
## commander. A battle is deterministic, but a battle between two AIs is touchy (a small
## change can swing its length a lot), so the walkthrough is played at a few settings of
## both sides' caution, not one lucky game. The AI must also build a mixed army and put
## the newer units to work, and use each commander's ability when it pays.
##
## Since 0.4 Grist has Scrap Rush (an Overclock), which makes bot-against-AI a near mirror
## match; the bot plays Vell at rank 2 (a campaign veteran), Grist stays at rank 1.

const Battle := preload("res://scripts/rules/battle.gd")
const AI := preload("res://scripts/rules/ai.gd")
const DB := preload("res://scripts/db.gd")

const ROUNDS := 40
## [the bot's caution, the enemy's]. The bot plays a bolder game than the enemy AI (a
## player who presses the attack); the enemy's default is 0.6.
const WALKTHROUGHS := [[0.35, 0.6], [0.45, 0.6], [0.35, 0.7]]
const NEW_UNITS := ["lancer", "flyer", "mender", "siege"]
## The longest a think(…, 3.0) slice may take (generous: test machines vary; about 4 ms here).
## One slice may go over it: the OS can stall the process for 10 ms or more at any point
## (another program's load, WSL), and a stall lands in whatever is running, even a step of
## a few microseconds. Measured on a busy loop that only reads the clock, such stalls come
## once in a while on a quiet machine and hundreds of times a run under load. So the check
## is on the second-longest slice: a real step that ignores the deadline overruns again and
## again (every turn it comes up), a stall once.
const SLICE_LIMIT_MS := 12
## The ranks the walkthrough is played at: [the bot's Vell, the enemy's Grist].
const WALKTHROUGH_RANKS := [2, 1]


func run(t) -> void:
	var actions := 0
	var ms := 0
	var built := [{}, {}]      # {type: count} for each side, over every walkthrough
	var attacked := {}         # {attacking type: count}
	var repaired := 0
	var longest := [0.0, 0.0]  # the two longest think() slices (ms), over every walkthrough
	var abilities := [0, 0]
	for setting: Array in WALKTHROUGHS:
		var game := _walkthrough(t, float(setting[0]), float(setting[1]))
		actions += int(game.actions)
		ms += int(game.ms)
		repaired += int(game.repaired)
		for owner in 2:
			_add(built[owner], game.built[owner])
		_add(attacked, game.attacked)
		for took: float in game.longest:
			_note_slice(longest, took)
		for owner in 2:
			abilities[owner] += int(game.abilities[owner])
	print("NOTE built: bot %s, enemy %s; attacks by %s; %d hit points mended" % [built[0], built[1], attacked, repaired])
	var each := float(ms) / maxf(1.0, actions)
	print("NOTE the AI took %.1f ms an action over %d actions" % [each, actions])
	t.check(each < 120.0, "the AI decides quickly (under 120 ms an action: %.1f)" % each)
	# The game gives think() 3 ms a frame; a slice that runs far over stutters the frame.
	print("NOTE the longest think(3 ms) slices took %.1f and %.1f ms" % longest)
	t.check(float(longest[1]) < SLICE_LIMIT_MS, "think() keeps to its slices (the two longest %.1f and %.1f ms of 3; the second must be under %d)" % [longest[0], longest[1], SLICE_LIMIT_MS])

	t.check(abilities[0] > 0 and abilities[1] > 0, "both sides use their abilities (Overclock %d times, Scrap Rush %d)" % abilities)

	_check_targets(t)
	_check_abilities(t)

	# A mixed army: neither side builds just one kind, and the new units are built and used.
	for owner in 2:
		var who: String = ["the bot", "the enemy"][owner]
		var kinds: Dictionary = built[owner]
		t.check(kinds.size() >= 3, "%s builds at least three kinds of unit (%s)" % [who, kinds])
		var newer: Array = NEW_UNITS.filter(func(type: String) -> bool: return kinds.has(type))
		t.check(newer.size() >= 2, "%s builds at least two of the new units (%s)" % [who, newer])
		var most := 0
		var total := 0
		for type: String in kinds:
			most = maxi(most, int(kinds[type]))
			total += int(kinds[type])
		# (Early on, with little scrap, lancers are most of what it can afford.)
		t.check(most * 3 <= total * 2, "%s builds no one kind more than two times in three (%s)" % [who, kinds])
	var fought: Array = ["lancer", "flyer", "siege"].filter(func(type: String) -> bool: return attacked.has(type))
	t.check(fought.size() >= 2, "lancers, flyers and siege walkers fight (%s attacked)" % [fought])
	var menders: bool = built[0].has("mender") or built[1].has("mender")
	t.check(repaired > 0 or not menders, "menders that are built mend (%d hit points)" % repaired)

	# The enemy plays to win too: left alone, it takes your buildings and wins.
	var enemy := AI.new()
	var idle := Battle.new()
	idle.setup(DB.map("outpost"), DB.rules())
	var guard := 0
	while idle.state == "playing" and idle.round_number <= ROUNDS and guard < 2000:
		guard += 1
		if idle.side == 0:
			idle.end_turn()
		else:
			AI.apply(idle, enemy.next_action(idle))
	t.check(idle.state == "over" and idle.winner == 1, "an idle player loses (round %d, %s)" % [idle.round_number, idle.reason])


## One walkthrough: the bot (your side) against the enemy AI, thinking in 3 ms slices as
## in the game. Returns {actions, ms, built (for each side), attacked, repaired,
## longest (its two longest think() slices, in ms)}.
func _walkthrough(t, bot_caution: float, enemy_caution: float) -> Dictionary:
	var b := Battle.new()
	b.setup(DB.map("outpost"), DB.rules(), {"ranks": WALKTHROUGH_RANKS})
	var bot := AI.new()
	bot.caution = bot_caution
	var enemy := AI.new()
	enemy.caution = enemy_caution
	var illegal := []
	var actions := 0
	var built := [{}, {}]
	var attacked := {}
	var repaired := 0
	var abilities := [0, 0]
	var longest := [0.0, 0.0]
	var slices := 0
	var slow := 0
	var seen := 0
	var reach_checked := 0
	var reach_wrong := []
	var checking := 0          # usec spent checking reach (not counted as the AI's time)
	var started := Time.get_ticks_msec()
	while b.state == "playing" and b.round_number <= ROUNDS:
		var ai := bot if b.side == 0 else enemy
		var owner := b.side
		var guard := 0
		while b.state == "playing" and b.side == owner and guard < 200:
			guard += 1
			var action := {}
			while action.is_empty():
				var slice := Time.get_ticks_usec()
				action = ai.think(b, 3.0)
				var took := float(Time.get_ticks_usec() - slice) / 1000.0
				_note_slice(longest, took)
				slices += 1
				if took > 6.0:
					slow += 1
			if actions % 10 == 0:
				# The AI's quick reach must be the rules' reach exactly (cells and order),
				# with and without Overclock.
				var check_started := Time.get_ticks_usec()
				for i in b.units.size():
					var unit_side := int(b.units[i].side)
					var saved: bool = b.boosted[unit_side]
					for boost: bool in [false, true]:
						b.boosted[unit_side] = boost
						reach_checked += 1
						if ai._reach_cells(b, i) != b.reach(i).keys():
							reach_wrong.append([str(b.units[i].type), b.units[i].cell, boost])
					b.boosted[unit_side] = saved
				checking += Time.get_ticks_usec() - check_started
			var attacker := ""
			if str(action.kind) == "act" and str(action.action) == "attack":
				attacker = str(b.units[b.unit_by_id(int(action.unit))].type)
			var result := AI.apply(b, action)
			actions += 1
			if not result in ["used", "built", "attacked", "captured", "capturing", "waited", "ended"]:
				illegal.append([action, result])
			if result == "attacked":
				attacked[attacker] = int(attacked.get(attacker, 0)) + 1
			while seen < b.events.size():
				var e: Dictionary = b.events[seen]
				seen += 1
				if str(e.kind) == "built":
					built[owner][str(e.type)] = int(built[owner].get(str(e.type), 0)) + 1
				elif str(e.kind) == "repaired":
					repaired += int(e.amount)
				elif str(e.kind) == "ability":
					abilities[int(e.side)] += 1
		t.check(guard < 200, "a turn ends (round %d)" % b.round_number)
	var ms := Time.get_ticks_msec() - started - checking / 1000
	var name := "bot %.2f vs enemy %.2f" % [bot_caution, enemy_caution]
	t.check(reach_checked > 0 and reach_wrong.is_empty(), "%s: the AI's reach matches the rules' (%d checked, wrong: %s)" % [name, reach_checked, str(reach_wrong.slice(0, 3))])
	t.check(illegal.is_empty(), "%s: every action the AI picks is allowed (%s)" % [name, str(illegal.slice(0, 3))])
	t.check(b.state == "over" and b.winner == 0, "%s: the bot beats the enemy AI on Outpost within %d rounds (winner %d, round %d)" % [name, ROUNDS, b.winner, b.round_number])
	t.check(b.commander_of(0) >= 0, "%s: with its commander standing" % name)
	t.check(b.buildings_of(0) > 2, "%s: having captured buildings on the way" % name)
	print("NOTE outpost, %s: bot won by %s in round %d; lost %s; %d actions in %d ms (%.0f ms each)" % [name, b.reason, b.round_number, b.lost, actions, ms, float(ms) / maxf(1.0, actions)])
	print("NOTE %s: %d think() slices, longest %.1f ms, next %.1f ms, %d over 6 ms" % [name, slices, longest[0], longest[1], slow])
	return {"actions": actions, "ms": ms, "built": built, "attacked": attacked, "repaired": repaired, "longest": longest, "abilities": abilities}


## Keeps `top` ([longest, next], in ms) up to date with a slice that took `took` ms.
func _note_slice(top: Array, took: float) -> void:
	if took > float(top[0]):
		top[1] = top[0]
		top[0] = took
	elif took > float(top[1]):
		top[1] = took


## Units head for what they can hurt, and find the way to it even when it stands where they
## can't (on ruins, over water).
func _check_targets(t) -> void:
	# A brawler can't touch a flyer: with a flyer on the near bridge and their commander far
	# off, it mustn't go and stand beside the flyer.
	var b := Battle.new()
	b.setup(DB.map("outpost"), DB.rules())
	for i in range(b.units.size() - 1, -1, -1):
		var u: Dictionary = b.units[i]
		if not (str(u.type) == "commander" or (int(u.side) == 0 and str(u.type) == "brawler")):
			b.units.remove_at(i)
	b.units[b.commander_of(1)].cell = Vector2i(12, 0)
	b.units[b.commander_of(0)].done = true
	b._add_unit("flyer", 1, Vector2i(3, 6))
	var ai := AI.new()
	ai.caution = 0.0
	var action := ai.next_action(b)
	var moved_to: Vector2i = action.get("cell", Vector2i(3, 11))
	t.check(str(action.kind) == "act" and _distance(moved_to, Vector2i(3, 6)) > 1, "a brawler doesn't chase a flyer it can't hit (went to %s)" % moved_to)

	# Distances reach a goal on ground the mover can't enter, from the cells beside it.
	var field := ai._field(b, "scout", [Vector2i(4, 1)])   # ruins: wheels can't enter
	t.check(field[11 * b.width + 3] < AI.UNREACHABLE, "a scout finds its way toward an enemy on ruins")
	field = ai._field(b, "lancer", [Vector2i(5, 6)])        # water
	t.check(field[11 * b.width + 3] < AI.UNREACHABLE, "a lancer finds its way toward a flyer over water")


func _distance(a: Vector2i, b: Vector2i) -> int:
	return absi(a.x - b.x) + absi(a.y - b.y)


func _add(into: Dictionary, counts: Dictionary) -> void:
	for key: String in counts:
		into[key] = int(into.get(key, 0)) + int(counts[key])


## A battle on a flat open map, w by h, with only the given units ([type, side, cell]) and
## the given commanders and ranks.
func _flat(w: int, h: int, list: Array, chosen: Array, ranks := [1, 1]) -> Battle:
	var rows := []
	var levels := []
	for y in h:
		rows.append(".".repeat(w))
		levels.append("0".repeat(w))
	var b := Battle.new()
	b.setup({"id": "flat", "tiles": rows, "heights": levels, "buildings": [], "units": [], "commanders": chosen}, DB.rules(), {"ranks": ranks})
	for item: Array in list:
		b._add_unit(item[0], item[1], item[2])
	return b


## The first thing the AI does now, thinking in 3 ms slices as in the game; the two longest
## slices go into `slices` (see _note_slice()).
func _first(ai: AI, b: Battle, slices: Array) -> Dictionary:
	var action := {}
	var guard := 0
	while action.is_empty() and guard < 10000:
		guard += 1
		var at := Time.get_ticks_usec()
		action = ai.think(b, 3.0)
		_note_slice(slices, float(Time.get_ticks_usec() - at) / 1000.0)
	return action


## Whether the AI, playing out the side's turn, uses its ability (and what it did).
func _turn_uses(b: Battle, slices: Array) -> bool:
	var ai := AI.new()
	var owner := b.side
	var guard := 0
	while b.state == "playing" and b.side == owner and guard < 100:
		guard += 1
		var action := _first(ai, b, slices)
		if str(action.kind) == "ability":
			return AI.apply(b, action) == "used"
		AI.apply(b, action)
	return false


## Each ability is used in a set-up where it pays, and held where it doesn't.
func _check_abilities(t) -> void:
	var slices := [0.0, 0.0]
	# Overclock: with the army still to move.
	var oc := _flat(12, 5, [["commander", 0, Vector2i(0, 2)], ["scout", 0, Vector2i(1, 1)], ["brawler", 0, Vector2i(1, 2)], ["lancer", 0, Vector2i(1, 3)],
		["commander", 1, Vector2i(11, 2)], ["scavenger", 1, Vector2i(9, 2)]], ["vell", "grist"])
	oc.power[0] = oc.charge_needed(0)
	t.check(str(_first(AI.new(), oc, slices).kind) == "ability", "Vell overclocks with the army still to move")

	# Patchwork: when the side has lost a lot of health, not for a scratch.
	var hurt := _flat(10, 5, [["commander", 0, Vector2i(0, 2)], ["brawler", 0, Vector2i(1, 1)], ["lancer", 0, Vector2i(1, 2)], ["scout", 0, Vector2i(1, 3)],
		["commander", 1, Vector2i(9, 2)], ["scavenger", 1, Vector2i(8, 2)]], ["mira", "grist"])
	for c: Vector2i in [Vector2i(1, 1), Vector2i(1, 2), Vector2i(1, 3)]:
		hurt.units[hurt.unit_at(c)].hp = 5
	hurt.power[0] = hurt.charge_needed(0)
	var before := 0
	for u: Dictionary in hurt.units:
		before += int(u.hp) if int(u.side) == 0 else 0
	t.check(_turn_uses(hurt, slices), "Mira uses Patchwork when her units are badly hurt")
	var after := 0
	for u: Dictionary in hurt.units:
		after += int(u.hp) if int(u.side) == 0 else 0
	t.check(after == before + 9, "and it mends them (%d to %d)" % [before, after])
	var scratch := _flat(10, 5, [["commander", 0, Vector2i(0, 2)], ["brawler", 0, Vector2i(1, 1)], ["lancer", 0, Vector2i(1, 2)],
		["commander", 1, Vector2i(9, 2)], ["scavenger", 1, Vector2i(8, 2)]], ["mira", "grist"])
	scratch.units[scratch.unit_at(Vector2i(1, 1))].hp = 9
	scratch.power[0] = scratch.charge_needed(0)
	t.check(not _turn_uses(scratch, slices), "but not for a scratch")

	# Barrage: three or more enemies in reach, or their hurt commander.
	var crowd := _flat(12, 7, [["commander", 0, Vector2i(3, 3)], ["scavenger", 1, Vector2i(5, 3)], ["lancer", 1, Vector2i(3, 5)], ["scout", 1, Vector2i(4, 1)],
		["commander", 1, Vector2i(11, 6)], ["brawler", 0, Vector2i(0, 0)]], ["okon", "grist"])
	crowd.power[0] = crowd.charge_needed(0)
	t.check(_turn_uses(crowd, slices) and _kinds(crowd, "barrage").size() == 3, "Okon fires a Barrage at three enemies in reach")
	var lone := _flat(12, 7, [["commander", 0, Vector2i(3, 3)], ["scavenger", 1, Vector2i(5, 3)], ["commander", 1, Vector2i(11, 6)], ["brawler", 0, Vector2i(0, 0)]], ["okon", "grist"])
	lone.power[0] = lone.charge_needed(0)
	t.check(not _turn_uses(lone, slices), "but not at one")
	var weak := _flat(12, 7, [["commander", 0, Vector2i(3, 3)], ["commander", 1, Vector2i(5, 4)], ["brawler", 0, Vector2i(0, 0)]], ["okon", "grist"])
	weak.units[weak.commander_of(1)].hp = 5
	weak.power[0] = weak.charge_needed(0)
	t.check(_turn_uses(weak, slices) and weak.state == "playing" and int(weak.units[weak.commander_of(1)].hp) == 3, "nor kill: it brings their hurt commander low (to 3) for the finish")

	# Bulwark: at the end of the turn, when many units stand under threat.
	var line := _flat(10, 7, [["commander", 0, Vector2i(0, 6)], ["scavenger", 0, Vector2i(3, 1)], ["lancer", 0, Vector2i(3, 3)], ["scout", 0, Vector2i(3, 5)],
		["brawler", 1, Vector2i(5, 1)], ["brawler", 1, Vector2i(5, 3)], ["brawler", 1, Vector2i(5, 5)], ["commander", 1, Vector2i(9, 6)]], ["brann", "grist"])
	for u: Dictionary in line.units:
		if int(u.side) == 0 and str(u.type) != "commander":
			u.done = true
			u.moved = true
	line.units[line.commander_of(0)].done = true
	line.power[0] = line.charge_needed(0)
	var first := _first(AI.new(), line, slices)
	t.check(str(first.kind) == "ability" and AI.apply(line, first) == "used" and line.guarded[0], "Brann raises Bulwark with three units under threat")
	t.check(str(_first(AI.new(), line, slices).kind) == "end", "then ends the turn")
	var calm := _flat(16, 7, [["commander", 0, Vector2i(0, 6)], ["scavenger", 0, Vector2i(1, 1)], ["lancer", 0, Vector2i(1, 3)],
		["brawler", 1, Vector2i(14, 1)], ["commander", 1, Vector2i(15, 6)]], ["brann", "grist"])
	for u: Dictionary in calm.units:
		if int(u.side) == 0:
			u.done = true
			u.moved = true
	calm.power[0] = calm.charge_needed(0)
	t.check(str(_first(AI.new(), calm, slices).kind) == "end", "but not with nothing near")
	print("NOTE ability set-ups: longest think(3 ms) slices %.1f and %.1f ms" % slices)
	t.check(float(slices[1]) < SLICE_LIMIT_MS, "think() keeps to its slices in the ability set-ups (the two longest %.1f and %.1f ms; the second must be under %d)" % [slices[0], slices[1], SLICE_LIMIT_MS])


func _kinds(b: Battle, kind: String) -> Array:
	return b.events.filter(func(e: Dictionary) -> bool: return str(e.kind) == kind)
