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
