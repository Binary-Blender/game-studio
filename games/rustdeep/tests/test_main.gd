extends RefCounted
## The prototype starts a fight and the player's clicks do what the design says:
## clicking a robot takes control of it, clicking the floor moves it, clicking an
## enemy attacks, clicking its name again hands it back, pause stops the fight but not
## orders, stances apply to one robot or all three, abilities fire or start aiming,
## and demo arguments set the scene up.

const Unit := preload("res://scripts/sim/unit.gd")


func run(t) -> void:
	var main: Node = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	var game = main.game
	var sim = game.sim
	t.check(sim != null and sim.crew().size() == 3, "a fight starts with a crew of three")
	t.check(game.hud.cards.size() == 3, "each robot has a card")

	var gunner: Unit = sim.crew()[1]
	game.click_floor(gunner.pos)
	# Clicks are tested on a still fight (the real-time part has its own checks below).
	game.paused = true
	t.check(gunner.controlled, "clicking a robot takes control of it")
	game.click_floor(Vector2(10, 8))
	t.check(gunner.order.get("move") == Vector2(10, 8), "clicking the floor sends it there")
	var crawler: Unit = sim.add_unit(Unit.ENEMY, "crawler", gunner.pos + Vector2(5, 0))
	game.click_floor(crawler.pos)
	t.check(gunner.order.get("attack") == crawler.id, "clicking an enemy attacks it")
	game.toggle_control(1)
	t.check(not gunner.controlled and sim.controlled() == null, "clicking its name again hands it back")
	game.toggle_control(0)
	game.toggle_control(2)
	t.check(sim.controlled() == sim.crew()[2] and not sim.crew()[0].controlled, "only one robot is driven at a time")

	game.toggle_pause()
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	t.check(sim.time > 0.0, "the fight runs when not paused")
	game.toggle_pause()
	var before: float = sim.time
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	t.check(sim.time == before, "pause stops the fight")
	game.click_floor(Vector2(5, 5))
	t.check(sim.controlled().order.get("move") == Vector2(5, 5), "orders still work while paused")

	game.set_stance(0, Unit.Stance.HOLD)
	t.check(sim.crew()[0].stance == Unit.Stance.HOLD and sim.crew()[1].stance == Unit.Stance.DEFENSIVE, "a card's stance sets that robot's")
	game.set_stance(-1, Unit.Stance.AGGRESSIVE)
	t.check(sim.crew().all(func(u: Unit) -> bool: return u.stance == Unit.Stance.AGGRESSIVE), "the top row sets the whole crew's")

	var bulwark: Unit = sim.crew()[0]
	game.ability_pressed(bulwark, "brace")
	t.check(bulwark.brace_left > 0.0 and bulwark.cooldowns["brace"] > 0.0, "a self ability fires at once")
	game.ability_pressed(gunner, "volley")
	t.check(game.aiming.get("ability") == "volley", "a targeted ability starts aiming")
	game.click_floor(crawler.pos)
	t.check(game.aiming.is_empty() and gunner.cooldowns["volley"] > 0.0 and crawler.hp < crawler.max_hp, "the next click fires it there")
	game.ability_pressed(gunner, "roll")
	game.cancel()
	t.check(game.aiming.is_empty() and gunner.cooldowns["roll"] == 0.0, "cancelling aiming uses nothing")

	main.seed = 3
	main.new_fight()
	await t.get_tree().process_frame
	main.apply_args(main.parse_args(PackedStringArray(["--demo-time=8", "--demo-control=2", "--demo-paused", "--demo-junk"])))
	t.check(main.game.sim.time > 7.9 and main.game.paused and main.game.sim.crew()[1].controlled, "demo arguments set up the fight")
	main.queue_free()
	await t.get_tree().process_frame
