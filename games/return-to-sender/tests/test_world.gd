extends RefCounted
## The world engine against the dev sandbox areas: building, conditions,
## followers, every event command, abilities, field battles, exits.

const AREA := "res://scenes/world/area.tscn"
const Backdrops := preload("res://scripts/world/backdrops.gd")


func run(t) -> void:
	Game.set_meta("world_test", true)
	Game.flags = {}
	Game.items = {}
	Game.scrap = 0
	Game.party = []
	Game.join_party("stamp")
	Game.join_party("howie")
	Game.last_battle = {}
	Game.pending_event = ""

	var area = await _load_area(t, "dev_sandbox", "start")
	t.check(area.is_loaded, "dev_sandbox loads")
	t.check(area.actors.size() == 5, "actors plus ability pieces built (got %d)" % area.actors.size())
	t.check(not area.actors.crate.node.visible, "hidden crate starts hidden")
	t.check(area.followers.size() == 1, "Howie follows")
	await area.runner.run([{"join": "howie"}])
	t.check(not area.actors.howie.node.visible, "joining hides the NPC copy at once")
	area.actors.howie.erase("override")
	area.refresh_conditions()

	# Followers trail the leader; a trigger fires once on the way.
	var start_x: float = area.player.position.x
	area.player.auto_input = Vector2(1, 0)
	for i in 45:
		await t.get_tree().physics_frame
	area.player.auto_input = Vector2.ZERO
	var follower = area.followers[0]
	t.check(area.player.position.x > start_x + 2.0, "player walks")
	t.check(follower.position.x > start_x and follower.position.x < area.player.position.x, "follower trails behind")
	t.check(Game.check("dev_first_step"), "once-trigger fired")

	# Every event command.
	var script := [
		{"say": "STAMP", "text": "Testing."},
		{"choice": [["Yes", [{"flag": "t_choice"}]], ["No", [{"flag": "t_wrong"}]]]},
		{"flag": "t_a"}, {"unflag": "t_a"},
		{"if": "t_choice", "then": [{"flag": "t_then"}], "else": [{"flag": "t_else"}]},
		{"give": "oil_can", "count": 2}, {"take": "oil_can"},
		{"if": "item:oil_can", "then": [{"flag": "t_item"}]},
		{"scrap": 25},
		{"join": "mercy"}, {"leave": "mercy"}, {"join": "mercy"},
		{"move": "howie", "to": [8, -1.0], "time": 0.2}, {"face": "howie", "dir": "left"},
		{"wait": 0.1}, {"shake": 0.2}, {"fade": "out"}, {"fade": "in"},
		{"sfx": "confirm"}, {"music": "depot"}, {"title": "Chapter One", "subtitle": "Test"},
		{"heal": "all"}, {"save": true}, {"hide": "sign"}, {"show": "sign"},
		{"dance": "badly"},
	]
	await area.runner.run(script)
	t.check(Game.check("t_choice") and not Game.check("t_wrong"), "choice runs the picked option")
	t.check(not Game.check("t_a"), "flag then unflag")
	t.check(Game.check("t_then") and not Game.check("t_else"), "if/then/else")
	t.check(Game.count("oil_can") == 1 and Game.check("t_item"), "give, take, item: condition")
	t.check(Game.scrap == 25, "scrap")
	t.check(Game.party == ["stamp", "howie", "mercy"] and area.followers.size() == 2, "join/leave rebuild followers")
	t.check(area.actors.howie.node.position.distance_to(Vector3(8, 0, -1)) < 0.05, "move")
	t.check(area.actors.howie.node.mirrored, "face left mirrors the card")
	t.check(area.requested.get("save", false), "save opens the save prompt")
	t.check(area.actors.sign.node.visible, "hide then show")
	var kinds: Array = area.runner.history
	for kind in ["say", "choice", "flag", "unflag", "if", "join", "leave", "give", "take", "scrap",
			"move", "face", "wait", "shake", "fade", "sfx", "music", "title", "heal", "save", "show", "hide", "?"]:
		t.check(kind in kinds, "event command ran: %s" % kind)
	t.check(not area.busy, "player free after the event")

	# Conditions are live: a flag hides an actor without reloading.
	Game.set_flag("dev_howie_joined")
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	t.check(not area.actors.howie.node.visible, "unless_flag re-checked after a flag change")

	# Mercy finds hidden things by walking close.
	area.player.position = Vector3(10, 0, -0.6)
	for i in 3:
		await t.get_tree().process_frame
	t.check(area.actors.crate.node.visible and Game.check("found.dev_sandbox.crate"), "Mercy reveals the hidden crate")

	# A blocker that spans the strip is a wall: no sliding round its back edge.
	t.check(area.actors.rubble.blocker.get("wall", false), "rubble spanning the strip is a wall")
	for push in [Vector2(1, -1), Vector2(1, 1)]:
		area.player.position = Vector3(11.5, 0, 0)
		area.player.auto_input = push
		for i in 90:
			await t.get_tree().physics_frame
		area.player.auto_input = Vector2.ZERO
		t.check(area.player.position.x <= 16.0 - 2.8 + 0.01, "walking at the rubble toward %s stops at it (x=%.2f)" % [push, area.player.position.x])

	# Howie smashes the rubble for good.
	area.player.position = Vector3(14.2, 0, 0)
	await t.get_tree().process_frame
	await area.interact()
	await t.get_tree().process_frame
	t.check(Game.check("cleared.dev_sandbox.rubble"), "smash sets cleared flag")
	t.check(not area.actors.rubble.node.visible and not area.actors.rubble.blocker.active, "smashed rubble gone and walkable")

	# Stamp flat-packs through the mail-slot gate.
	area.player.position = Vector3(-7.4, 0, 0)
	await t.get_tree().process_frame
	await area.interact()
	t.check(area.player.position.x < -10.5, "flat-pack carries Stamp through the gate (x=%.1f)" % area.player.position.x)

	# A field enemy starts a battle on contact.
	area.requested = {}
	area.player.position = area.enemies[0].position + Vector3(0.3, 0, 0)
	for i in 20:
		await t.get_tree().process_frame
		if not area.requested.is_empty():
			break
	t.check(area.requested.get("battle", "") == "rats_pair" and area.requested.opts.field_enemy == "rat1", "touching an enemy requests its battle")

	# A battle inside an event parks the rest of the event.
	area.set_busy(false)
	area.requested = {}
	area.runner.run([{"say": "HOWIE", "text": "Contact."}, {"battle": "tutorial_rat", "lose": "continue"}, {"flag": "after_battle"}])
	for i in 5:
		await t.get_tree().process_frame
	var resume: Array = area.requested.get("resume", [])
	t.check(area.requested.get("battle", "") == "tutorial_rat" and resume.size() == 1 and resume[0].get("flag") == "after_battle", "event battle parks the rest")
	Game.remove_meta("world_resume")

	# Exits.
	area.set_busy(false)
	area.requested = {}
	area._exits_armed = true
	area.player.position = Vector3(25.5, 0, 0)
	for i in 5:
		await t.get_tree().process_frame
	t.check(area.requested.get("goto", "") == "dev_suburb", "walking into an exit changes area")
	area.queue_free()
	await t.get_tree().process_frame

	# A locked exit stays shut until its flag, then lets Stamp flat-pack through.
	var room = await _load_area(t, "dev_room", "start")
	room._exits_armed = true
	room.player.position = Vector3(9.6, 0, 0)
	for i in 4:
		await t.get_tree().process_frame
	t.check(room.requested.is_empty() and room.player.position.x < 9.0, "locked exit pushes back")
	Game.set_flag("dev_parcel")
	room._exits_armed = true
	room.player.position = Vector3(9.6, 0, 0)
	for i in 4:
		await t.get_tree().process_frame
	t.check(room.requested.get("goto", "") == "dev_sandbox", "unlocked flat-pack exit works")
	room.queue_free()

	# Parked event commands replay after a win, not after fleeing.
	for outcome in ["flee", "win"]:
		Game.set_meta("world_resume", [{"flag": "resumed_" + outcome}])
		Game.last_battle = {"outcome": outcome}
		Game.battle_request = {"lose": "continue", "can_flee": false}
		var back = await _load_area(t, "dev_room", "start")
		for i in 5:
			await t.get_tree().process_frame
		back.queue_free()
		await t.get_tree().process_frame
	t.check(not Game.check("resumed_flee"), "fleeing an event battle drops the rest of the event")
	t.check(Game.check("resumed_win"), "winning plays the rest of the event")

	await _chapter_three(t)
	await _chapter_four(t)

	# Every backdrop preset builds.
	for preset in Backdrops.PRESETS:
		var holder := Node3D.new()
		t.add_child(holder)
		Backdrops.build(holder, preset, "ground_dirt", [-10, -2, 10, 2])
		t.check(holder.get_child_count() >= 4, "backdrop %s builds" % preset)
		holder.queue_free()
	await t.get_tree().process_frame
	Game.remove_meta("world_test")
	Game.flags = {}


func _load_area(t, id: String, entry: String):
	Game.area_id = id
	Game.pending_entry = entry
	var area = load(AREA).instantiate()
	t.add_child(area)
	for i in 30:
		await t.get_tree().process_frame
		if area.is_loaded:
			break
	return area


## Chapter 3 world features: flat pieces, water, wading, digging, shops,
## and the party's field abilities as a string or a list.
func _chapter_three(t) -> void:
	Game.flags = {}
	Game.items = {}
	Game.scrap = 0
	Game.party = []
	for id in ["stamp", "howie", "mercy"]:
		Game.join_party(id)

	# party.json "field": a string or a list; the contract's defaults always count.
	DB.party["t_list"] = {"field": ["dig", "wade"]}
	DB.party["t_string"] = {"field": "scan"}
	var AreaScript = load("res://scripts/world/area.gd")
	t.check(AreaScript.abilities_of("t_list") == ["dig", "wade"], "field as a list")
	t.check(AreaScript.abilities_of("t_string") == ["scan"], "field as a string")
	t.check("wade" in AreaScript.abilities_of("howie") and "smash" in AreaScript.abilities_of("howie"), "Howie smashes and wades")
	t.check("dig" in AreaScript.abilities_of("pick"), "Pick digs")
	DB.party.erase("t_list")
	DB.party.erase("t_string")

	var mall = await _load_area(t, "dev_mall", "start")
	t.check(mall.is_loaded, "dev_mall loads")

	# Flat pieces lie on the ground; water art gets the water surface.
	var rug = null
	var puddle = null
	for piece in mall._pieces:
		if piece.data.get("art") == "ground_linoleum":
			rug = piece.node
		if piece.data.get("art") == "creek_water":
			puddle = piece.node
	t.check(rug != null and rug.mesh != null and is_equal_approx(rug.mesh.rotation_degrees.x, -90.0), "a flat piece lies on the ground")
	t.check(rug != null and is_equal_approx((rug.mesh.material_override as StandardMaterial3D).uv1_scale.x, 2.0), "a flat piece tiles its art")
	t.check(puddle is MeshInstance3D and puddle.mesh is PlaneMesh, "manifest-flat water art is a water surface")
	t.check(mall.water.zones.size() == 3 and mall.water.surfaces.size() >= 4, "water zones and surfaces built")

	# Shallow water slows walking.
	t.check(mall.water.speed_scale(Vector3(0, 0, 0)) < 1.0 and mall.water.speed_scale(Vector3(-12, 0, 0)) == 1.0, "shallow water has a speed scale")
	var dry := await _walk_for(t, mall, Vector3(-13, 0, 1.6), 20)
	var wet := await _walk_for(t, mall, Vector3(-1.5, 0, 1.6), 20)
	t.check(wet < dry * 0.9, "shallow water slows walking (%.2f vs %.2f)" % [wet, dry])

	# Deep water stops the party unless Howie leads.
	await _walk_for(t, mall, Vector3(4.5, 0, 0), 70)
	t.check(mall.player.position.x < 6.0, "deep water stops Stamp (x=%.2f)" % mall.player.position.x)
	t.check(mall.switch_leader("howie") and Game.party[0] == "howie", "Howie takes the lead")
	t.check(mall.player.can_wade and Game.party.size() == 3 and mall.followers.size() == 2, "the party re-forms behind Howie")
	await _walk_for(t, mall, Vector3(5.0, 0, 0), 80)
	t.check(mall.player.position.x > 8.0, "Howie wades into deep water (x=%.2f)" % mall.player.position.x)
	for i in 30:
		await t.get_tree().physics_frame
	var all_riding := true
	for f in mall.followers:
		all_riding = all_riding and f.riding and f.position.y > 0.3
	t.check(all_riding, "the others ride on Howie's back")
	t.check(not mall.switch_leader() and Game.party[0] == "howie", "no changing leader in deep water")
	mall.player.position = Vector3(-12, 0, 0)
	for i in 50:
		await t.get_tree().physics_frame
	t.check(mall.followers.all(func(f): return not f.riding and f.position.y < 0.05), "riders hop down on dry land")
	t.check(mall.switch_leader("stamp") and Game.party[0] == "stamp" and not mall.player.can_wade, "Stamp leads again")

	# Dig: nothing without Pick; with Pick the mound gives its contents for good.
	var cache = null
	for piece in mall._pieces:
		if piece.data.get("id", "") == "cache":
			cache = piece.node
	t.check(cache != null and not cache.visible, "a buried cache starts hidden")
	await mall.use_actor(mall.actors.mound)
	t.check(not Game.check("cleared.dev_mall.mound"), "no digging without a digger")
	await mall.runner.run([{"join": "pick"}])
	mall.player.position = Vector3(-7.2, 0, -1.0)
	await t.get_tree().process_frame
	await mall.use_actor(mall.actors.mound)
	for i in 5:
		await t.get_tree().process_frame
	t.check(Game.check("cleared.dev_mall.mound") and not mall.actors.mound.node.visible, "Pick digs the mound up for good")
	t.check(Game.count("oil_can") == 2 and Game.scrap == 15, "digging gives its contents")
	t.check(cache.visible, "digging reveals the buried cache")
	t.check(not mall.busy, "player free after digging")

	# The shop command: skipped (and logged) without the scene; with it, the
	# game pauses until the shop closes, then the event goes on.
	await mall.runner.run([{"shop": "customer_service"}, {"flag": "t_after_shop"}])
	t.check("customer_service" in mall.shops_opened and Game.check("t_after_shop") and not mall.busy, "shop without a scene is skipped")
	var script := GDScript.new()
	script.source_code = "extends Node\nsignal closed\nvar shop_id := \"\"\nfunc _ready() -> void:\n\tGame.set_meta(\"t_shop_seen\", shop_id)\n\tawait get_tree().create_timer(0.15).timeout\n\tclosed.emit()\n"
	script.reload()
	var stand_in := Node.new()
	stand_in.set_script(script)
	var packed := PackedScene.new()
	packed.pack(stand_in)
	stand_in.free()
	mall.shop_packed = packed
	mall.runner.run([{"shop": "food_court"}, {"flag": "t_after_shop2"}])
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	t.check(t.get_tree().paused and not Game.check("t_after_shop2"), "the game pauses under the shop")
	for i in 60:
		await t.get_tree().process_frame
		if Game.check("t_after_shop2"):
			break
	t.check(Game.get_meta("t_shop_seen", "") == "food_court", "the shop gets its id")
	t.check(not t.get_tree().paused and Game.check("t_after_shop2") and not mall.busy, "the event goes on after the shop closes")
	Game.remove_meta("t_shop_seen")
	mall.queue_free()
	await t.get_tree().process_frame

	# Wade on exits and actors: the leader must wade; asking puts Howie in front.
	Game.party = []
	for id in ["stamp", "howie", "mercy"]:
		Game.join_party(id)
	var tunnels = await _load_area(t, "dev_tunnels", "start")
	var flood: Dictionary = tunnels.actors.flood
	t.check(flood.blocker.active, "deep-water actor blocks while Stamp leads")
	tunnels._exits_armed = true
	tunnels.player.position = Vector3(21.5, 0, 0)
	for i in 4:
		await t.get_tree().process_frame
	t.check(tunnels.requested.is_empty() and tunnels.player.position.x < 21.0, "wade exit pushes Stamp back")
	tunnels.player.position = Vector3(3.6, 0, 0)
	await t.get_tree().process_frame
	await tunnels.use_actor(flood)
	t.check(Game.party[0] == "howie" and not flood.blocker.active, "asking to wade puts Howie in front")
	t.check(tunnels.player.position.x > 9.0, "Howie wades across (x=%.2f)" % tunnels.player.position.x)
	tunnels._exits_armed = true
	tunnels.player.position = Vector3(21.5, 0, 0)
	for i in 4:
		await t.get_tree().process_frame
	t.check(tunnels.requested.get("goto", "") == "dev_lot", "wade exit lets Howie through")
	tunnels.queue_free()
	await t.get_tree().process_frame
	Game.flags = {}


## Chapter 4 world features: mines (a blast, its damage and floor, the push
## back, the spent flag, the hint, scan marking and blocking, a blast with
## another leader) and shelling (a hit, a dodge, until_flag).
func _chapter_four(t) -> void:
	var Rules = load("res://scripts/battle/rules.gd")
	Game.flags = {}
	Game.items = {}
	Game.robots = {}
	Game.party = []
	for id in ["stamp", "howie", "mercy"]:
		Game.join_party(id)
	Rules.heal_all()

	var orchard = await _load_area(t, "dev_orchard", "start")
	var hz = orchard.hazards
	t.check(orchard.is_loaded and hz.mines.size() == 10, "dev_orchard loads its mines")
	var m1: Dictionary = hz.mine("m1")
	t.check(hz.mine_state(m1) == "hidden" and m1.node == null and not m1.blocker.active, "a mine starts hidden, unmarked and not blocking")
	var heard: Array = []
	orchard.blasted.connect(func(at: Vector3, kind: String): heard.append(kind))

	# Walking onto a hidden mine sets it off.
	var before := {}
	for id in Game.party:
		before[id] = Rules.current_hp(str(id))
	orchard.player.auto_input = Vector2(1, 0)
	for i in 200:
		await t.get_tree().physics_frame
		if hz.blasts > 0:
			break
	orchard.player.auto_input = Vector2.ZERO
	t.check(hz.blasts == 1 and heard == ["mine"], "walking onto a hidden mine sets it off (and the area says so)")
	t.check(orchard.hud.blast_count == 1, "the HUD flashes for the blast")
	t.check(Game.check("mine.dev_orchard.m1") and hz.mine_state(m1) == "spent", "the mine is spent: flag mine.<area>.<id>")
	var hurt_ok := true
	for id in Game.party:
		var top: int = Rules.max_integrity(str(id))
		hurt_ok = hurt_ok and Rules.current_hp(str(id)) == int(before[id]) - maxi(1, ceili(top * 0.1))
	t.check(hurt_ok, "every robot loses 10% of its max Integrity")
	t.check(orchard.requested.is_empty(), "no battle starts")
	for i in 30:
		await t.get_tree().process_frame
		if not orchard.busy:
			break
	t.check(not orchard.busy and Game.check("mine_hint.dev_orchard"), "the first blast runs the mine hint, then the party is free")
	var m1_pos: Vector3 = m1.pos
	t.check(Vector2(orchard.player.position.x - m1_pos.x, orchard.player.position.z - m1_pos.z).length() >= hz.MINE_SAFE - 0.01,
		"the blast throws the leader back to a safe spot (x=%.2f)" % orchard.player.position.x)
	for i in 40:
		await t.get_tree().physics_frame
	var behind := true
	for f in orchard.followers:
		behind = behind and f.position.x < orchard.player.position.x + 0.1
	t.check(behind and orchard.followers.size() == 2, "the followers re-form behind the leader")

	# A spent mine stays spent.
	orchard.player.position = Vector3(m1_pos.x, 0, m1_pos.z)
	for i in 4:
		await t.get_tree().process_frame
	t.check(hz.blasts == 1, "a spent mine doesn't go off again")

	# The damage floor: never below 1, and a robot already down stays down.
	Rules.set_hp("stamp", 1)
	Rules.set_hp("howie", 2)
	Rules.set_hp("mercy", 0)
	hz.hurt_party()
	t.check(Rules.current_hp("stamp") == 1 and Rules.current_hp("howie") == 1 and Rules.current_hp("mercy") == 0,
		"a blast never takes a robot below 1 Integrity")
	Rules.heal_all()

	# Mercy's scan marks the mines within SCAN_RANGE, and marked mines block.
	orchard.player.position = Vector3(-1, 0, 0)
	await t.get_tree().process_frame
	await orchard.scan()
	var m2: Dictionary = hz.mine("m2")
	var m4: Dictionary = hz.mine("m4")
	var m5: Dictionary = hz.mine("m5")
	t.check(hz.mine_state(m2) == "marked" and hz.mine_state(m4) == "marked" and Game.check("mine_seen.dev_orchard.m4"), "scan marks the mines in range")
	t.check(hz.mine_state(m5) == "hidden", "scan leaves mines out of range hidden")
	t.check(m4.node != null and m4.node.visible and m4.blocker.active, "a marked mine shows its marker and blocks")
	orchard.player.position = Vector3(2.8, 0, -0.2)
	orchard.player.auto_input = Vector2(1, 0)
	for i in 40:
		await t.get_tree().physics_frame
	orchard.player.auto_input = Vector2.ZERO
	t.check(orchard.player.position.x < 4.5 - 0.45 and hz.blasts == 1, "walking into a marked mine stops at it, no blast (x=%.2f)" % orchard.player.position.x)

	# Another leader: Howie sets one off just the same, and the party holds together.
	t.check(orchard.switch_leader("howie"), "Howie takes the lead in the minefield")
	var m5_pos: Vector3 = m5.pos
	orchard.player.position = Vector3(m5_pos.x - 1.6, 0, m5_pos.z)
	for i in 3:
		await t.get_tree().process_frame
	orchard.player.auto_input = Vector2(1, 0)
	for i in 60:
		await t.get_tree().physics_frame
		if hz.blasts > 1:
			break
	orchard.player.auto_input = Vector2.ZERO
	for i in 30:
		await t.get_tree().process_frame
		if not orchard.busy:
			break
	t.check(hz.blasts == 2 and Game.party[0] == "howie" and orchard.followers.size() == 2 and not orchard.busy,
		"a mine under Howie blasts too; he still leads and the party is free")
	t.check(orchard.switch_leader("stamp"), "leader switching still works after a blast")

	# if_flag / unless_flag: a cleared mine is gone.
	Game.set_flag("dev_mines_cleared")
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	var gone: Dictionary = hz.mine("gone")
	t.check(hz.mine_state(gone) == "off", "unless_flag clears a mine")
	orchard.player.position = gone.pos
	for i in 4:
		await t.get_tree().process_frame
	t.check(hz.blasts == 2, "a cleared mine never goes off")
	orchard.queue_free()
	await t.get_tree().process_frame

	# Marks and spent mines survive leaving and coming back.
	var again = await _load_area(t, "dev_orchard", "start")
	var m2_again: Dictionary = again.hazards.mine("m2")
	t.check(again.hazards.mine_state(m2_again) == "marked" and m2_again.blocker.active and m2_again.node.visible, "a marked mine is still marked next visit")
	t.check(again.hazards.mine_state(again.hazards.mine("m1")) == "spent", "a spent mine is still spent next visit")
	again.queue_free()
	await t.get_tree().process_frame

	# Shelling: standing still under the shadow gets the party hit.
	Rules.heal_all()
	var trench = await _load_area(t, "dev_trench", "start")
	var guns = trench.hazards
	var zone: Dictionary = guns.zones[0]
	for i in 10:
		await t.get_tree().process_frame
	t.check(guns.shells.is_empty(), "no shells while the leader is outside the zone")
	trench.player.position = Vector3(5, 0, 0)
	zone.clock = zone.period - 0.001
	for i in 3:
		await t.get_tree().process_frame
	t.check(guns.shells.size() == 1 and guns.shells[0].rig.visible, "a shell whistles in and its shadow shows")
	var hp_before: int = Rules.current_hp("howie")
	for i in 400:
		await t.get_tree().process_frame
		if guns.shells_landed > 0:
			break
	t.check(guns.shells_landed == 1 and guns.blasts == 1, "the shell lands on a leader who stayed put")
	t.check(Rules.current_hp("howie") < hp_before, "a shell hit hurts like a mine")
	for i in 30:
		await t.get_tree().process_frame
		if not trench.busy:
			break
	t.check(Vector2(trench.player.position.x - 5.0, trench.player.position.z).length() >= guns.SHELL_SAFE - 0.01 and not trench.busy,
		"the hit throws the leader clear and frees the party")
	t.check(Game.check("shell_hint.dev_trench"), "the first shell hit runs the shell hint")

	# Dodging: step out from under the shadow in time.
	trench.player.position = Vector3(5, 0, 0)
	zone.clock = zone.period - 0.001
	for i in 3:
		await t.get_tree().process_frame
	trench.player.position = Vector3(5 + guns.SHELL_RADIUS + 0.6, 0, 0)
	for i in 400:
		await t.get_tree().process_frame
		if guns.shells_landed > 1:
			break
	t.check(guns.shells_landed == 2 and guns.blasts == 1, "stepping away from the shadow dodges the shell")

	# until_flag: the guns fall silent for good.
	Game.set_flag("dev_guns_quiet")
	zone.clock = zone.period - 0.001
	for i in 5:
		await t.get_tree().process_frame
	t.check(guns.shells.is_empty() and not guns.zone_live(zone), "until_flag stops the shelling")
	trench.queue_free()
	await t.get_tree().process_frame
	Rules.heal_all()
	Game.flags = {}


## Walks right from `from` for `frames` physics frames; returns the distance.
func _walk_for(t, area, from: Vector3, frames: int) -> float:
	area.player.position = from
	area.player.auto_input = Vector2(1, 0)
	for i in frames:
		await t.get_tree().physics_frame
	area.player.auto_input = Vector2.ZERO
	return area.player.position.x - from.x
