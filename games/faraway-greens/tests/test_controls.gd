extends RefCounted
## Mouse first: every keyboard shortcut duplicates an on-screen button (one carrying
## set_meta("shortcut", action)), so nothing needs the keyboard. And no key does two
## things.

const Controls := preload("res://autoload/controls.gd")


func run(t) -> void:
	var clickable := {}
	var records: Node = t.get_tree().root.get_node("Records")
	var real: String = records.path
	records.path = "user://tests/controls.json"
	var main: Node = load("res://game/main.tscn").instantiate()
	t.add_child(main)
	while main._busy:
		await t.get_tree().process_frame
	_collect(main, clickable)
	await main.start_course("cloudpine")      # the course's own buttons exist once you're on one
	_collect(main, clickable)
	main.queue_free()
	await t.get_tree().process_frame
	records.path = real
	records.load_records()

	var keys := {}
	for action: String in Controls.DEFAULTS:
		t.check(InputMap.has_action(action), "the %s action exists" % action)
		t.check(clickable.has(action), "%s has an on-screen button too (mouse first)" % action)
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				t.check(not keys.has(e.physical_keycode), "%s's key %s isn't already used by %s" % [action, OS.get_keycode_string(e.physical_keycode), keys.get(e.physical_keycode, "")])
				keys[e.physical_keycode] = action


func _collect(scene: Node, clickable: Dictionary) -> void:
	for button: Node in scene.find_children("*", "BaseButton", true, false):
		if button.has_meta("shortcut"):
			clickable[button.get_meta("shortcut")] = true
