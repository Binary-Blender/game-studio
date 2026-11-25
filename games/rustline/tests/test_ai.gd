extends RefCounted
## The AI and the walkthrough (stack/07): every action it picks is legal, and the bot,
## playing your side, beats the enemy AI on Outpost within 40 rounds without losing its
## commander. The battle is deterministic, so this is the same game every run.

const Battle := preload("res://scripts/rules/battle.gd")
const AI := preload("res://scripts/rules/ai.gd")
const DB := preload("res://scripts/db.gd")

const ROUNDS := 40
const BOT_CAUTION := 0.35


func run(t) -> void:
	var b := Battle.new()
	b.setup(DB.map("outpost"), DB.rules())
	# The bot plays a bolder game than the enemy AI (a player who presses the attack);
	# mirror-matched, two AIs tend to trade for a long time.
	var bot := AI.new()
	bot.caution = BOT_CAUTION
	var enemy := AI.new()
	var illegal := []
	var actions := 0
	var started := Time.get_ticks_msec()
	while b.state == "playing" and b.round_number <= ROUNDS:
		var ai := bot if b.side == 0 else enemy
		var owner := b.side
		var guard := 0
		while b.state == "playing" and b.side == owner and guard < 200:
			guard += 1
			var action := ai.next_action(b)
			var result := AI.apply(b, action)
			actions += 1
			if not result in ["used", "built", "attacked", "captured", "capturing", "waited", "ended"]:
				illegal.append([action, result])
		t.check(guard < 200, "a turn ends (round %d)" % b.round_number)
	var ms := Time.get_ticks_msec() - started
	t.check(illegal.is_empty(), "every action the AI picks is allowed (%s)" % str(illegal.slice(0, 3)))
	t.check(b.state == "over" and b.winner == 0, "the bot beats the enemy AI on Outpost (winner %d, round %d)" % [b.winner, b.round_number])
	t.check(b.commander_of(0) >= 0, "with its commander standing")
	t.check(b.buildings_of(0) > 2, "having captured buildings on the way")
	print("NOTE outpost: bot won by %s in round %d; lost %s; %d actions in %d ms (%.0f ms each)" % [b.reason, b.round_number, b.lost, actions, ms, float(ms) / maxf(1.0, actions)])
	t.check(float(ms) / maxf(1.0, actions) < 120.0, "the AI decides quickly (under 120 ms an action)")

	# The enemy plays to win too: left alone, it takes your buildings and wins.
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
