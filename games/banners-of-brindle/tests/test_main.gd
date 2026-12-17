extends RefCounted
## Integration smoke test: boot main.tscn, switch table size, launch a 4-player match, and place muster armies.

func run(t) -> void:
	var main: Control = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame

	var lobby: Control = main.get("_lobby") as Control
	var battle: Control = main.get("_battle") as Control
	t.check(lobby != null and lobby.visible, "lobby is visible on boot")
	t.check(battle != null and not battle.visible, "battle screen is hidden on boot")

	lobby.call("set_player_count", 3)
	await t.get_tree().process_frame
	t.check(int(lobby.get("_n_players")) == 3, "lobby switches to 3 players")

	lobby.call("set_player_count", 4)
	await t.get_tree().process_frame
	var launch_btn: Button = lobby.find_child("LaunchButton", true, false) as Button
	t.check(launch_btn != null, "LaunchButton exists in lobby")
	launch_btn.pressed.emit()
	await t.get_tree().process_frame

	t.check(battle.visible and not lobby.visible, "launching switches to battle screen")
	var st: Dictionary = battle.get("_state")
	t.check(int(st.get("n", 0)) == 4, "launched match has 4 players")
	t.check(str(st.get("phase", "")) == "muster", "launched match starts in muster phase")

	# Place 1 army on the first player-owned island
	var own: Array = st["owner"]
	var my_t := -1
	for i in range(own.size()):
		if int(own[i]) == 0:
			my_t = i
			break
	var before_a := int((st["armies"] as Array)[my_t])
	var before_m := int(st["muster"])
	battle.call("_handle_click", my_t)
	await t.get_tree().process_frame
	var st2: Dictionary = battle.get("_state")
	t.check(int((st2["armies"] as Array)[my_t]) == before_a + 1, "clicking owned island adds 1 army")
	t.check(int(st2["muster"]) == before_m - 1, "muster pool decrements by 1")

	main.queue_free()
	await t.get_tree().process_frame
