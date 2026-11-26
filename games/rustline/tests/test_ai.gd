extends RefCounted
## The AI and the walkthrough (stack/07): every action it picks is legal, and the bot,
## playing your side, beats the enemy AI on Outpost within 40 rounds without losing its
## commander. A battle is deterministic, but a battle between two AIs is touchy (a small
## change can swing its length a lot), so the walkthrough is played at a few settings of
## both sides' caution, not one lucky game. The AI must also build a mixed army and put
## the newer units to work.

const Battle := preload("res://scripts/rules/battle.gd")
const AI := preload("res://scripts/rules/ai.gd")
const DB := preload("res://scripts/db.gd")

const ROUNDS := 40
## [the bot's caution, the enemy's]. The bot plays a bolder game than the enemy AI (a
## player who presses the attack); the enemy's default is 0.6.
const WALKTHROUGHS := [[0.35, 0.6], [0.45, 0.6], [0.35, 0.7]]
const NEW_UNITS := ["lancer", "flyer", "mender", "siege"]
## The longest a think(…, 3.0) slice may take (generous: test machines vary; about 4 ms here).
const SLICE_LIMIT_MS := 12


func run(t) -> void:
	var actions := 0
	var ms := 0
	var built := [{}, {}]      # {type: count} for each side, over every walkthrough
	var attacked := {}         # {attacking type: count}
	var repaired := 0
	var worst_slice := 0.0
	for setting: Array in WALKTHROUGHS:
		var game := _walkthrough(t, float(setting[0]), float(setting[1]))
		actions += int(game.actions)
		ms += int(game.ms)
		repaired += int(game.repaired)
		for owner in 2:
			_add(built[owner], game.built[owner])
		_add(attacked, game.attacked)
		worst_slice = maxf(worst_slice, float(game.worst_slice))
	print("NOTE built: bot %s, enemy %s; attacks by %s; %d hit points mended" % [built[0], built[1], attacked, repaired])
	var each := float(ms) / maxf(1.0, actions)
	print("NOTE the AI took %.1f ms an action over %d actions" % [each, actions])
	t.check(each < 120.0, "the AI decides quickly (under 120 ms an action: %.1f)" % each)
	# The game gives think() 3 ms a frame; a slice that runs far over stutters the frame.
	print("NOTE the longest think(3 ms) slice took %.1f ms" % worst_slice)
	t.check(worst_slice < SLICE_LIMIT_MS, "think() keeps to its slices (longest %.1f ms of 3, limit %d)" % [worst_slice, SLICE_LIMIT_MS])

	_check_targets(t)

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
## worst_slice}.
func _walkthrough(t, bot_caution: float, enemy_caution: float) -> Dictionary:
	var b := Battle.new()
	b.setup(DB.map("outpost"), DB.rules())
	var bot := AI.new()
	bot.caution = bot_caution
	var enemy := AI.new()
	enemy.caution = enemy_caution
	var illegal := []
	var actions := 0
	var built := [{}, {}]
	var attacked := {}
	var repaired := 0
	var worst_slice := 0.0
	var slices := 0
	var slow := 0
	var seen := 0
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
				worst_slice = maxf(worst_slice, took)
				slices += 1
				if took > 6.0:
					slow += 1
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
		t.check(guard < 200, "a turn ends (round %d)" % b.round_number)
	var ms := Time.get_ticks_msec() - started
	var name := "bot %.2f vs enemy %.2f" % [bot_caution, enemy_caution]
	t.check(illegal.is_empty(), "%s: every action the AI picks is allowed (%s)" % [name, str(illegal.slice(0, 3))])
	t.check(b.state == "over" and b.winner == 0, "%s: the bot beats the enemy AI on Outpost within %d rounds (winner %d, round %d)" % [name, ROUNDS, b.winner, b.round_number])
	t.check(b.commander_of(0) >= 0, "%s: with its commander standing" % name)
	t.check(b.buildings_of(0) > 2, "%s: having captured buildings on the way" % name)
	print("NOTE outpost, %s: bot won by %s in round %d; lost %s; %d actions in %d ms (%.0f ms each)" % [name, b.reason, b.round_number, b.lost, actions, ms, float(ms) / maxf(1.0, actions)])
	print("NOTE %s: %d think() slices, longest %.1f ms, %d over 6 ms" % [name, slices, worst_slice, slow])
	return {"actions": actions, "ms": ms, "built": built, "attacked": attacked, "repaired": repaired, "worst_slice": worst_slice}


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
