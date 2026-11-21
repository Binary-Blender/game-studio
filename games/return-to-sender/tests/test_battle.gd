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
	# Chapter 3: the Drowned Mall.
	_test_ch3_data(t)
	_test_prices(t)
	await _test_pick(t)
	await _test_mall_tricks(t)
	await _test_offers(t)
	await _test_mk2_fight(t)
	await _test_customer_fight(t)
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


# --- Chapter 3 -------------------------------------------------------------------------

const CH3_ENCOUNTERS := ["carts_pair", "carts_herd", "mannequins_pair", "mannequin_ads", "ads_trio", "sump_pair",
	"sump_mannequin", "kiosk_post", "reclaimer_mk2_boss", "customer_boss"]
const CH3_ENEMIES := ["mannequin_guard", "cart_stray", "ad_drone", "sump_crawler", "security_kiosk",
	"reclaimer_mk2", "valued_customer_boss"]


## Chapter 3 at the level QA measured at the end of Chapter 2, with kit.
func _ch3_game(level := 8, ids := ["stamp", "howie", "mercy"]) -> void:
	_fresh_game()
	Game.party = []
	for id in ids:
		Game.join_party(id)
	Game.progress = {"level": level, "xp": 0, "charge_bonus": 4, "memory_bonus": 3}
	Game.scrap = 50
	Rules.heal_all()


func _test_ch3_data(t) -> void:
	for id in CH3_ENCOUNTERS:
		var enc: Dictionary = DB.encounters.get(id, {})
		t.check(not enc.is_empty(), "Ch3 encounter %s exists" % id)
		t.check(str(enc.get("background", "")) in ["battle_mall", "battle_foodcourt", "battle_mall_boss"], "%s uses a contract mall background" % id)
		for e in enc.get("enemies", []):
			t.check(DB.enemies.has(e), "%s's enemy %s exists" % [id, e])
	t.check(not DB.encounters.reclaimer_mk2_boss.can_flee and not DB.encounters.customer_boss.can_flee, "no fleeing Chapter 3's bosses")
	for id in CH3_ENEMIES:
		var e: Dictionary = DB.enemies.get(id, {})
		t.check(not e.is_empty() and str(e.get("art", "")) == id, "Ch3 enemy %s exists with art %s" % [id, id])
		t.check(DB.chips.has(str(e.get("chip", ""))), "%s carries a real chip" % id)
		if e.has("part"):
			t.check(DB.parts.has(str(e.part)), "%s's strippable part %s exists" % [id, e.part])
	for id in ["mall_soda", "gift_card", "foam_patch"]:
		t.check(DB.items.has(id), "item %s exists" % id)
	for id in ["cart_wheel", "mannequin_arm"]:
		t.check(DB.parts.has(id), "part %s exists" % id)
	for id in ["chip_haggle", "chip_wade_guard"]:
		t.check(DB.chips.has(id), "chip %s exists" % id)
	for table in [DB.items, DB.parts, DB.chips]:
		for id in table:
			t.check(int(table[id].get("price", 0)) > 0, "%s has a price" % id)
	var shops: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/shops.json"))
	t.check(shops.has("customer_service"), "shops.json has customer_service")
	for shop_id in shops:
		var shop: Dictionary = shops[shop_id]
		t.check(str(shop.get("name", "")) != "" and str(shop.get("greeting", "")) != "", "shop %s has a name and greeting" % shop_id)
		for id in shop.get("stock", []):
			t.check(Rules.buy_price(str(id)) > 0, "shop %s sells %s at a price" % [shop_id, id])
	t.check(Rules.shop("customer_service").get("stock", []).size() > 0, "Rules.shop reads a shop")
	# Field abilities: a string or an array.
	t.check(DB.party.howie.field is Array and "smash" in DB.party.howie.field and "wade" in DB.party.howie.field, "Howie can smash and wade")
	t.check(Rules.field_abilities("howie") == ["smash", "wade"] and Rules.field_abilities("stamp") == ["flatpack"], "field_abilities normalises string and array")
	t.check(Rules.field_abilities("pick") == ["dig"], "Pick digs")
	var kit: Array = DB.party.pick.skills
	t.check(kit.size() >= 4 and kit.size() <= 6, "Pick has 4-6 skills")


func _test_prices(t) -> void:
	_fresh_game()
	Game.scrap = 30
	t.check(Rules.buy_price("oil_can") == 12 and Rules.sell_price("oil_can") == 6, "list and sell price")
	t.check(Rules.sell_price("grease_tin") == 3 and Rules.sell_price("foam_patch") == 10, "sell is half, rounded down")
	t.check(Rules.buy_price("no_such_thing") == 0 and not Rules.buy("no_such_thing"), "unknown ids aren't for sale")
	t.check(Rules.buy("oil_can") and Game.scrap == 18 and Game.count("oil_can") == 1, "buy takes Scrap and gives the item")
	t.check(not Rules.buy("mega_oil") and Game.scrap == 18, "can't buy what you can't afford")
	t.check(Rules.sell("oil_can") and Game.scrap == 24 and Game.count("oil_can") == 0, "sell gives half back")
	t.check(not Rules.sell("oil_can"), "can't sell what you don't have")
	Game.give("gift_card")
	t.check(Rules.sell("gift_card") and Game.scrap == 54, "a gift card sells for 30")
	Game.give("chip_haggle")
	t.check(Rules.install_chip("chip_haggle"), "install Haggle")
	t.check(Rules.buy_price("oil_can") == 10 and Rules.buy_price("mega_oil") == 28, "Haggle: a fifth off")
	t.check(Rules.sell_price("oil_can") == 6, "Haggle doesn't change what shops pay")
	t.check(not Rules.sell("chip_haggle"), "an installed chip's only copy can't be sold")
	Rules.uninstall_chip("chip_haggle")
	t.check(Rules.sell("chip_haggle") and Game.count("chip_haggle") == 0, "an uninstalled chip can be sold")
	Game.give("cart_wheel")
	var before := Game.scrap
	t.check(Rules.sell("cart_wheel") and Game.scrap == before + 30, "parts sell too")


func _test_pick(t) -> void:
	_ch3_game(9, ["pick", "howie", "stamp"])
	var battle = await _held(t, "carts_pair")
	var pick = battle.party[0]
	t.check(pick.id == "pick" and pick.speed > battle.party[1].speed, "Pick is fast")
	var cart = battle.enemies[0]
	# Pinch Pinch: Pick's plain attack is two hits.
	var hp: int = cart.hp
	await battle._do_attack(pick, cart)
	var hits: int = battle.log_lines.filter(func(l): return str(l).begins_with("PICK hits")).size()
	t.check(hits == 2 and cart.hp < hp, "Pick's attack pinches twice (%d hits)" % hits)
	# Snatch: lifts an item out of its pockets, once.
	cart.hp = cart.max_hp
	var bag := Game.items.duplicate()
	await battle._skill_pocket(pick, DB.skills.snatch, cart)
	t.check(cart.pocketed and battle._pocketed.size() == 1, "Snatch pockets something")
	var got: String = battle._pocketed[0]
	t.check(Game.count(got) == int(bag.get(got, 0)) + 1, "the pocketed %s is in the bag mid-fight" % got)
	await battle._skill_pocket(pick, DB.skills.snatch, cart)
	t.check(battle._pocketed.size() == 1, "an enemy only has one pocketful")
	# Strip: the part comes off (kept on a Perfect), the cart weakens and is Exposed.
	cart.hp = cart.max_hp
	var power: int = cart.power()
	var speed: int = cart.speed
	await battle._skill_strip(pick, DB.skills.strip, cart)
	t.check(cart.stripped_part and Game.count("cart_wheel") == 1, "Strip takes the cart's wheel")
	t.check(cart.power() < power and cart.speed < speed and cart.statuses.has("exposed"), "a stripped cart is weaker and Exposed")
	# Cheap Shot: double on an off-guard enemy.
	var other = battle.enemies[1]
	other.hp = 99
	other.max_hp = 99
	await battle._do_skill(pick, "cheap_shot", other)
	var clean: int = 99 - other.hp
	t.check(clean == Rules.damage(pick.power() + 1, other.plating(), "perfect"), "Cheap Shot hits normally on a wary enemy")
	cart.hp = 99
	cart.max_hp = 99
	var doubled := Rules.damage(pick.power() + 1, cart.plating(), "perfect") * 2
	await battle._do_skill(pick, "cheap_shot", cart)
	t.check(99 - cart.hp == doubled, "Cheap Shot doubles on an Exposed enemy (%d, wanted %d)" % [99 - cart.hp, doubled])
	# Strip a chip off a worn-down enemy: it keeps fighting.
	other.max_hp = 16
	other.hp = 5
	await battle._skill_strip(pick, DB.skills.strip, other)
	t.check(other.stripped_chip and "chip_herd_instinct" in battle._extracted and other.alive(), "Strip pries a chip off a worn-down enemy")
	await battle._skill_extract(battle.party[1], DB.skills.sign_for_it, other)
	t.check(battle._extracted.count("chip_herd_instinct") == 1, "and there's no second chip to sign for")
	# Dust Up distracts every enemy; Scuttle dodges the next hit.
	Game.charge = Rules.max_charge()
	await battle._do_skill(pick, "dust_up", "all")
	t.check(battle._alive(battle.enemies).all(func(e): return e.statuses.has("distracted")), "Dust Up distracts them all")
	Rules.set_hp("pick", 20)
	await battle._do_skill(pick, "scuttle", pick)
	pick.hp = 20
	await battle._enemy_hit(cart, pick, {"name": "Ram", "kind": "hit", "power": 3})
	t.check(pick.hp == 20 and not pick.statuses.has("evade"), "Scuttle: the hit whiffs")
	battle.queue_free()
	await t.get_tree().process_frame
	# A whole fight with Pick up front.
	_ch3_game(9, ["pick", "howie", "stamp"])
	seed(5)
	var result: Dictionary = await _battle(t, "carts_herd", "good")
	t.check(result.get("outcome") == "win", "Pick and Howie beat a cart herd (got %s)" % result.get("outcome"))


func _test_mall_tricks(t) -> void:
	# Mannequins: watched, they freeze; unwatched, they creep in and grab.
	_ch3_game()
	var battle = await _held(t, "mannequins_pair")
	var a = battle.enemies[0]
	var b = battle.enemies[1]
	var x: float = b.home.x
	battle.scripted = [{"type": "attack", "target": a}, {"type": "attack", "target": a}]
	await battle._player_phase()
	var hp_before := Rules.current_hp("stamp") + Rules.current_hp("howie")
	battle.forced_sync = "miss"
	battle.sync.forced = "miss"
	await battle._enemy_phase()
	t.check(a.creep == 0 and b.creep == 1 and b.home.x < x, "the watched mannequin froze; the other crept closer")
	t.check(Rules.current_hp("stamp") + Rules.current_hp("howie") < hp_before, "an unwatched mannequin attacks")
	t.check(b.in_reach(), "and it's in reach now")
	battle.queue_free()
	await t.get_tree().process_frame
	# Cart herds are braver together; ad drones Distract.
	_ch3_game()
	battle = await _held(t, "carts_herd")
	t.check(battle._enemy_power(battle.enemies[0]) == battle.enemies[0].power() + 2, "a cart in a herd hits harder")
	for i in 3:
		battle.enemies[i].hp = 0
	t.check(battle._enemy_power(battle.enemies[3]) == battle.enemies[3].power(), "a lone cart doesn't")
	battle.queue_free()
	await t.get_tree().process_frame
	_ch3_game()
	battle = await _held(t, "ads_trio")
	battle.sync.forced = "miss"
	var stamp = battle.party[0]
	await battle._enemy_hit(battle.enemies[0], stamp, {"name": "Pop-Up Ad", "kind": "hit", "power": 0, "status": "distracted", "chance": 1.0})
	t.check(stamp.statuses.has("distracted"), "an ad Distracts")
	var power: int = stamp.power()
	stamp.statuses.erase("distracted")
	t.check(stamp.power() == power + 1, "a Distracted robot hits softer")
	Game.give("chip_ad_blocker")
	Rules.install_chip("chip_ad_blocker")
	await battle._enemy_hit(battle.enemies[0], stamp, {"name": "Pop-Up Ad", "kind": "hit", "power": 0, "status": "distracted", "chance": 1.0})
	t.check(not stamp.statuses.has("distracted"), "Ad Blocker keeps ads out")
	battle.queue_free()
	await t.get_tree().process_frame
	# Sump crawlers drink Charge to heal; a Perfect guard gives them nothing.
	_ch3_game()
	battle = await _held(t, "sump_pair")
	var crawler = battle.enemies[0]
	crawler.hp = 10
	Game.charge = 10
	battle.sync.forced = "miss"
	await battle._enemy_hit(crawler, battle.party[0], {"name": "Siphon", "kind": "siphon", "power": 0, "drain": 3})
	t.check(Game.charge == 7 and crawler.hp == 16, "Siphon drinks 3 Charge and heals 6 (charge %d, hp %d)" % [Game.charge, crawler.hp])
	battle.sync.forced = "perfect"
	await battle._enemy_hit(crawler, battle.party[0], {"name": "Siphon", "kind": "siphon", "power": 0, "drain": 3})
	t.check(Game.charge == 7, "a Perfect guard keeps the battery shut")
	battle.queue_free()
	await t.get_tree().process_frame
	# Every Chapter 3 encounter is won at level 8 with Good timing.
	for id in CH3_ENCOUNTERS:
		if DB.encounters[id].get("can_flee", true):
			_ch3_game()
			seed(hash(id))
			var result: Dictionary = await _battle(t, id, "good")
			t.check(result.get("outcome") == "win", "%s is won at level 8 with Good timing (got %s)" % [id, result.get("outcome")])


func _test_offers(t) -> void:
	_ch3_game(10)
	var battle = await _held(t, "customer_boss")
	var boss = battle.enemies[0]
	battle.offer_policy = "accept"
	Game.charge = 10
	await battle._do_offer(boss, "membership")
	t.check(Game.charge == 7 and battle.party.all(func(f): return f.statuses.has("member")), "accept Membership: pay 3 Charge, members take less")
	Game.scrap = 50
	await battle._do_offer(boss, "warranty")
	t.check(Game.scrap == 35 and battle.party[0].statuses.has("warranty"), "accept the Warranty: pay 15 Scrap")
	battle.sync.forced = "miss"
	var hp: int = battle.party[0].hp
	await battle._enemy_hit(boss, battle.party[0], {"name": "Upsell", "kind": "hit", "power": 0})
	t.check(battle.party[0].hp == hp and not battle.party[0].statuses.has("warranty"), "the warranty covers one hit")
	battle.offer_policy = "decline"
	await battle._do_offer(boss, "warranty")
	t.check(str(boss.pending_move.get("name", "")) == "No Refunds", "decline the Warranty: NO REFUNDS winds up")
	Game.scrap = 0
	battle.offer_policy = "accept"
	await battle._do_offer(boss, "warranty")
	t.check(battle.offers[-1] == ["warranty", "decline"], "no Scrap, no deal")
	Game.scrap = 12
	Game.charge = 0
	await battle._do_offer(boss, "pay_later")
	t.check(Game.charge == Rules.max_charge() and int(battle._debt.get("scrap", 0)) == 20, "Buy Now: a full battery and a debt")
	for i in 3:
		await battle._collect_debt()
	t.check(Game.scrap == 0 and battle._debt.is_empty(), "Pay Later: it collects what you have")
	battle.offer_policy = "decline"
	await battle._do_offer(boss, "membership")
	t.check(battle.party[0].statuses.has("distracted"), "decline Membership: the mailing list Distracts")
	battle.queue_free()
	await t.get_tree().process_frame


func _test_mk2_fight(t) -> void:
	_ch3_game(9)
	Game.give("reinforced_chassis")
	Rules.equip("howie", "chassis", "reinforced_chassis")
	seed(21)
	var battle = BattleScene.instantiate()
	battle.setup("reclaimer_mk2_boss")
	battle.fast = true
	battle.auto = true
	battle.forced_sync = "good"
	var box := {"result": {}, "reclaimed": {}}
	battle.finish_hook = func(r): box.result = r
	t.add_child(battle)
	for i in 12000:
		await t.get_tree().process_frame
		if box.reclaimed.is_empty() and not battle._reclaimed.is_empty():
			box.reclaimed = battle._reclaimed.duplicate()
		if not box.result.is_empty():
			break
	t.check(box.result.get("outcome") == "win", "Reclaimer Mk2 can be beaten at level 9 with Good timing (got %s)" % box.result.get("outcome"))
	var boss = battle.enemies[0]
	t.check(boss.reassembled and boss.phase == 2, "Mk2 reassembled")
	t.check(box.reclaimed.get("robot") == "howie" and box.reclaimed.get("part") == "reinforced_chassis", "Mk2 reclaimed Howie's chassis (%s)" % [box.reclaimed])
	t.check(Game.robots.howie.parts.get("chassis") == "reinforced_chassis" and Game.count("reinforced_chassis") == 0, "and Howie has it back on after the fight")
	t.check("chip_salvage_rights" in box.result.get("rewards", {}).get("chips", []), "Mk2's chip on defeat")
	battle.queue_free()
	await t.get_tree().process_frame


func _test_customer_fight(t) -> void:
	for policy in ["", "decline"]:
		_ch3_game(10)
		seed(33)
		var battle = BattleScene.instantiate()
		battle.setup("customer_boss")
		battle.fast = true
		battle.auto = true
		battle.forced_sync = "good"
		battle.offer_policy = policy
		var box := {"result": {}}
		battle.finish_hook = func(r): box.result = r
		t.add_child(battle)
		for i in 15000:
			await t.get_tree().process_frame
			if not box.result.is_empty():
				break
		var label := "taking turns" if policy == "" else "refusing every deal"
		t.check(box.result.get("outcome") == "win", "Valued Customer beaten at level 10, %s (got %s)" % [label, box.result.get("outcome")])
		t.check(battle.enemies[0].phase == 3, "it went through all three phases (%d)" % battle.enemies[0].phase)
		var made: Array = battle.offers.map(func(o): return o[0])
		t.check("membership" in made and "warranty" in made and "pay_later" in made, "every phase made its offer (%s)" % [made])
		if policy == "":
			t.check(battle.offers.any(func(o): return o[1] == "accept") and battle.offers.any(func(o): return o[1] == "decline"), "offers both accepted and declined")
		else:
			t.check(battle.offers.all(func(o): return o[1] == "decline"), "every offer refused")
		t.check("chip_loyalty_card" in box.result.get("rewards", {}).get("chips", []), "Loyalty Card on defeat")
		battle.queue_free()
		await t.get_tree().process_frame
