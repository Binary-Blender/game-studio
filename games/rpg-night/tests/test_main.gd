extends RefCounted
## Integration smoke test: boot main.tscn, switch rulebooks, start a session, take a turn, and return to lobby.

func run(t) -> void:
	var main: Control = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame

	var lobby: Control = main.get("_lobby") as Control
	var table: Control = main.get("_table") as Control
	t.check(lobby != null and lobby.visible, "lobby is visible on boot")
	t.check(table != null and not table.visible, "table screen is hidden on boot")

	lobby.call("select_module", "chrome_corridor", 1)
	await t.get_tree().process_frame
	t.check(str(lobby.get("_selected_mod_id")) == "chrome_corridor", "lobby switches to Chrome Corridor 2094")

	var start_btn: Button = lobby.find_child("StartSessionButton", true, false) as Button
	t.check(start_btn != null, "StartSessionButton exists in lobby")
	start_btn.pressed.emit()
	await t.get_tree().process_frame

	t.check(table.visible and not lobby.visible, "starting switches to table screen")
	var st: Dictionary = table.get("_state")
	t.check(str(st.get("module_id", "")) == "chrome_corridor", "active session uses selected module")

	table.call("_do_action", {"kind": "search"})
	await t.get_tree().process_frame
	var st2: Dictionary = table.get("_state")
	t.check(int(st2.get("turn", 0)) >= 1, "search action increments session turn")

	table.call("close_session")
	await t.get_tree().process_frame
	t.check(lobby.visible and not table.visible, "closing session returns to lobby")

	main.queue_free()
	await t.get_tree().process_frame
