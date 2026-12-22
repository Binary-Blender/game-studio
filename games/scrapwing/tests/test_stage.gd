extends RefCounted
## The walkthrough (stack/07): bots fly Stage 1 from start to boss.
## - An invincible bot, collecting pick-ups as a player would, reaches the boss and
##   beats it in reasonable time, with every wave appearing.
## - A real (mortal) bot on each difficulty: how far it gets, as a NOTE (tuning info).

const World := preload("res://scripts/sim/world.gd")
const Bot := preload("res://scripts/sim/bot.gd")


func run(t) -> void:
	var w := World.new("scrap_coast", "normal", 3)
	w.invincible = true
	var bot := Bot.new(w)
	var steps := 0
	var limit := int((w.boss_at() + 150.0) * 60.0)
	var boss_seen := false
	while w.state != "done" and steps < limit:
		w.step(bot.aim())
		w.events.clear()
		if w.state == "boss":
			boss_seen = true
		steps += 1
	t.check(boss_seen, "the invincible bot reaches the boss")
	t.check(w.state == "done", "and beats it within 150 s (state %s at %.0f s)" % [w.state, w.time])
	t.check(w.spawned >= w.stage.waves.size(), "every wave appeared (%d enemies)" % w.spawned)
	print("NOTE invincible bot: %s at %.0f s, score %d, %d of %d destroyed (%.0f%%), %d medals, weapon %s %d, sub %s %d, bombs used %d, boss fight %.0f s" % [w.state, w.time, w.score, w.kills, w.spawned, 100.0 * w.kills / maxi(1, w.spawned), w.medals, w.weapon, w.level, w.sub, w.sub_level, w.bombs_used, w.time - w.boss_at() - World.WARNING_TIME - (World.CLEAR_TIME if w.state == "done" else 0.0)])

	for diff in ["easy", "normal", "hard"]:
		var m := World.new("scrap_coast", diff, 5)
		var b := Bot.new(m)
		var n := 0
		var lives_lost_at := []
		var last_deaths := 0
		while m.state != "done" and m.state != "over" and n < limit:
			m.step(b.aim())
			m.events.clear()
			if m.deaths > last_deaths:
				last_deaths = m.deaths
				lives_lost_at.append(int(m.time))
			n += 1
		print("NOTE %s bot: %s at %.0f s, score %d, deaths at %s, bombs used %d" % [diff, m.state, m.time, m.score, str(lives_lost_at), m.bombs_used])
