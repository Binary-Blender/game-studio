extends RefCounted
## Battle rules and full fights, run fast (no waiting, Syncs forced).

const Rules := preload("res://scripts/battle/rules.gd")
const BattleScene := preload("res://scenes/battle/battle.tscn")


func run(t) -> void:
	_fresh_game()
	_test_data(t)
	_test_rules(t)
	_test_math(t)
	await _test_victory(t)
	await _test_extract(t)
	await _test_flee(t)
	await _test_boss_reassembles(t)
	_test_level_up(t)
	await _test_swap(t)
	await _test_flee_request(t)
	await _test_victory_hp(t)
	_test_old_save_parts(t)
	_fresh_game()


func _fresh_game() -> void:
	Game.party = []
	Game.robots = {}
	Game.progress = {"level": 1, "xp": 0}
	Game.items = {}
	Game.chips_installed = []
	Game.scrap = 0
	Game.charge = 0
	Game.flags = {}
	Game.battle_request = {}
	Game.join_party("stamp")
	Game.join_party("howie")
	Rules.ensure_full()


func _test_data(t) -> void:
	var contract := ["rats_pair", "rats_trio", "drone_single", "drones_pair", "ticks_swarm", "rustler_rats",
		"rustlers_pair", "turret_post", "reclaimer_boss", "lawnbots_pair", "sprinkler_lawnbot", "watch_patrol",
		"watch_squad", "prim_boss", "tutorial_rat"]
	for id in contract:
		t.check(DB.encounters.has(id), "encounter %s exists" % id)
		for e in DB.encounters.get(id, {}).get("enemies", []):
			t.check(DB.enemies.has(e), "%s's enemy %s exists" % [id, e])
	for id in ["oil_can", "spare_cell", "coolant", "patch_kit", "scrap_bomb"]:
		t.check(DB.items.has(id), "item %s exists" % id)
	for id in ["magnet_hand", "reinforced_chassis"]:
		t.check(DB.parts.has(id), "part %s exists" % id)
	for id in ["chip_first_strike", "chip_counter"]:
		t.check(DB.chips.has(id), "chip %s exists" % id)
	for id in DB.enemies:
		t.check(DB.chips.has(str(DB.enemies[id].get("chip", ""))), "%s carries a real chip" % id)
	for id in DB.party:
		for s in DB.party[id].skills:
			t.check(DB.skills.has(s), "%s's skill %s exists" % [id, s])


func _test_rules(t) -> void:
	t.check(Rules.stat("stamp", "integrity") == 20 and Rules.max_integrity("stamp") == 20, "Stamp starts at 20 Integrity")
	t.check(Rules.current_hp("stamp") == 20 and Game.charge == Rules.max_charge(), "ensure_full fills HP and Charge")
	Game.give("reinforced_chassis")
	t.check(Rules.equip("stamp", "chassis", "reinforced_chassis"), "equip a part")
	t.check(Rules.max_integrity("stamp") == 25 and Rules.stat("stamp", "plating") == 1, "part bonuses apply")
	t.check(not Rules.equip("stamp", "tool", "reinforced_chassis"), "wrong slot refused")
	Rules.unequip("stamp", "chassis")
	t.check(Game.count("reinforced_chassis") == 1 and Rules.max_integrity("stamp") == 20, "unequip returns it")
	Game.give("chip_gnaw")
	Game.give("chip_drone_eye")
	Game.give("chip_reclaim")
	t.check(Rules.install_chip("chip_gnaw") and Rules.memory_used() == 2, "install a chip")
	t.check(Rules.stat("howie", "power") == 5, "chip bonus reaches the whole party")
	t.check(not Rules.can_install("chip_drone_eye"), "memory budget enforced (2 + 2 > 3)")
	Rules.uninstall_chip("chip_gnaw")
	t.check(Rules.memory_used() == 0 and Rules.can_install("chip_reclaim"), "uninstall frees memory")
	Rules.set_hp("stamp", 5)
	Game.give("oil_can")
	t.check(Rules.use_item_field("oil_can", "stamp") and Rules.current_hp("stamp") == 15, "oil can in the field")
	t.check(not Rules.use_item_field("coolant", "stamp"), "battle-only item refused in the field")
	Rules.heal_all()
	t.check(Rules.current_hp("stamp") == 20, "heal_all")


func _test_math(t) -> void:
	t.check(Rules.damage(3, 0, "good") == 3, "good hit = power - plating")
	t.check(Rules.damage(3, 0, "perfect") == 5, "perfect = x1.5, rounded")
	t.check(Rules.damage(3, 0, "miss") == 2, "miss = half, rounded")
	t.check(Rules.damage(1, 5, "good") == 1, "always at least 1")
	t.check(Rules.damage(3, 2, "good", false, true) == 3, "pierce ignores plating")
	t.check(Rules.damage(4, 0, "good", true) == 6, "supercharged x1.5")
	t.check(Rules.guarded(6, "perfect") == 0 and Rules.guarded(6, "good") == 3 and Rules.guarded(6, "miss") == 6, "guard math")


func _battle(t, encounter: String, sync := "perfect"):
	var battle = BattleScene.instantiate()
	battle.setup(encounter)
	battle.fast = true
	battle.auto = true
	battle.forced_sync = sync
	var box := {"result": {}}
	battle.finish_hook = func(r): box.result = r
	t.add_child(battle)
	for i in 4000:
		await t.get_tree().process_frame
		if not box.result.is_empty():
			break
	battle.queue_free()
	await t.get_tree().process_frame
	return box.result


func _test_victory(t) -> void:
	_fresh_game()
	seed(7)
	var scrap_before := Game.scrap
	var result: Dictionary = await _battle(t, "rats_pair")
	t.check(result.get("outcome") == "win", "a fight against two rats is won (got %s)" % result.get("outcome"))
	t.check(int(result.get("rewards", {}).get("xp", 0)) == 4, "XP from both rats")
	t.check(Game.scrap > scrap_before, "scrap paid out")
	t.check(Rules.current_hp("stamp") == 20, "perfect guards took no damage")


func _held(t, encounter: String):
	var battle = BattleScene.instantiate()
	battle.setup(encounter)
	battle.fast = true
	battle.autostart = false
	battle.forced_sync = "perfect"
	t.add_child(battle)
	await t.get_tree().process_frame
	return battle


func _test_extract(t) -> void:
	_fresh_game()
	var battle = await _held(t, "rats_pair")
	var stamp = battle.party[0]
	var rat = battle.enemies[0]
	rat.hp = rat.max_hp   # healthy: refuses to sign
	await battle._skill_extract(stamp, DB.skills.sign_for_it, rat)
	t.check(battle._extracted.is_empty() and rat.alive(), "a healthy enemy won't sign")
	rat.hp = 2            # half health: a Perfect gets it
	await battle._skill_extract(stamp, DB.skills.sign_for_it, rat)
	t.check(battle._extracted == ["chip_gnaw"] and not rat.alive(), "Sign for It takes the chip and delivers the enemy")
	battle.queue_free()
	await t.get_tree().process_frame


func _test_flee(t) -> void:
	_fresh_game()
	var battle = await _held(t, "rats_pair")
	await battle._flee()
	t.check(battle.outcome == "flee", "a perfect mash always gets away")
	battle.queue_free()
	var boss = await _held(t, "reclaimer_boss")
	await boss._flee()
	t.check(boss.outcome == "", "no fleeing a boss")
	boss.queue_free()
	await t.get_tree().process_frame


func _test_boss_reassembles(t) -> void:
	_fresh_game()
	Game.join_party("mercy")
	Game.progress["level"] = 6
	Rules.heal_all()
	seed(11)
	var battle = BattleScene.instantiate()
	battle.setup("reclaimer_boss")
	battle.fast = true
	battle.auto = true
	battle.forced_sync = "perfect"
	var box := {"result": {}}
	battle.finish_hook = func(r): box.result = r
	t.add_child(battle)
	for i in 6000:
		await t.get_tree().process_frame
		if not box.result.is_empty():
			break
	t.check(box.result.get("outcome") == "win", "the Reclaimer can be beaten (got %s)" % box.result.get("outcome"))
	var boss = battle.enemies[0]
	t.check(boss.reassembled and boss.phase == 2, "the Reclaimer reassembled once")
	t.check("chip_reclaim" in box.result.get("rewards", {}).get("chips", []), "boss chip on defeat")
	battle.queue_free()
	await t.get_tree().process_frame


func _test_level_up(t) -> void:
	_fresh_game()
	var levels := Rules.add_xp(Rules.xp_threshold() + 1)
	t.check(levels == 1 and Rules.level() == 2 and Rules.xp_to_next() == Rules.xp_threshold() - 1, "level up carries extra XP")
	t.check(Rules.stat("stamp", "integrity") == 23, "growth applies on level 2")
	var charge := Rules.max_charge()
	Rules.firmware("charge")
	t.check(Rules.max_charge() == charge + 3, "firmware: +3 Charge")
	var memory := Rules.max_memory()
	Rules.firmware("memory")
	t.check(Rules.max_memory() == memory + 1, "firmware: +1 Memory")


func _test_swap(t) -> void:
	_fresh_game()
	Game.join_party("mercy")
	Rules.ensure_full()
	var battle = await _held(t, "rats_pair")
	var charge_before: int = Game.charge
	battle.scripted = [{"type": "swap", "to": "mercy"}, {"type": "vent"}]
	await battle._player_phase()
	var ids: Array = battle.party.map(func(f): return f.id)
	t.check("mercy" in ids and not "stamp" in ids, "Swap brings Mercy in for Stamp (party: %s)" % [ids])
	t.check(Game.charge == mini(charge_before + 1, Rules.max_charge()) or charge_before == Rules.max_charge(), "the turn carried on after the swap (Howie vented)")
	t.check(battle.scripted.is_empty(), "both queued actions were taken")
	battle.queue_free()
	await t.get_tree().process_frame


func _test_flee_request(t) -> void:
	_fresh_game()
	Game.battle_request = {"can_flee": false}
	var battle = await _held(t, "rats_pair")
	await battle._flee()
	t.check(battle.outcome == "", "a battle the world marked unfleeable can't be fled")
	battle.queue_free()
	Game.battle_request = {}
	await t.get_tree().process_frame


func _test_victory_hp(t) -> void:
	_fresh_game()
	var battle = await _held(t, "rats_pair")
	var box := {"result": {}}
	battle.finish_hook = func(r): box.result = r
	battle.party[1].hp = 0   # Howie went down but the fight was won
	battle.outcome = "win"
	await battle._finish()
	t.check(Rules.current_hp("howie") == 1, "a robot downed in a won fight limps home on 1 Integrity (got %d)" % Rules.current_hp("howie"))
	battle.queue_free()
	await t.get_tree().process_frame

	_fresh_game()
	Game.progress["xp"] = Rules.xp_threshold() - 1
	battle = await _held(t, "rats_pair")
	battle.finish_hook = func(r): box.result = r
	battle.party[0].hp = 5
	battle.outcome = "win"
	await battle._finish()
	t.check(Rules.level() == 2 and Rules.current_hp("stamp") == Rules.max_integrity("stamp"), "a level-up repairs the party fully")
	t.check(Game.charge == Rules.max_charge(), "the battery is full after a +Charge firmware choice (%d/%d)" % [Game.charge, Rules.max_charge()])
	battle.queue_free()
	await t.get_tree().process_frame


func _test_old_save_parts(t) -> void:
	_fresh_game()
	Game.robots["stamp"] = {"integrity": 10, "heat": 0}   # a save from before parts existed
	Game.give("magnet_hand")
	t.check(Rules.equip("stamp", "tool", "magnet_hand"), "equipping works on a save without parts")
	Rules.unequip("stamp", "tool")
	t.check(Game.count("magnet_hand") == 1, "and unequipping gives it back")
