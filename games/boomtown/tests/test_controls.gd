extends RefCounted
## Mouse first: every keyboard shortcut duplicates an on-screen button (one carrying
## set_meta("shortcut", action)), so nothing needs the keyboard. And no key does two
## things. List here every scene that holds a shortcut's button. Boomtown's main scene
## is scanned twice: on the title, then with a level open (pause and turn buttons).

const Controls := preload("res://autoload/controls.gd")
const SCENES := ["res://main.tscn"]


func run(t) -> void:
	var clickable := {}
	for path: String in SCENES:
		var scene: Node = load(path).instantiate()
		t.add_child(scene)
		await t.get_tree().process_frame
		for button: Node in scene.find_children("*", "BaseButton", true, false):
			if button.has_meta("shortcut"):
				clickable[button.get_meta("shortcut")] = true
		if scene.has_method("show_level"):
			scene.show_level(0)
			await t.get_tree().process_frame
			for button: Node in scene.find_children("*", "BaseButton", true, false):
				if button.has_meta("shortcut"):
					clickable[button.get_meta("shortcut")] = true
		scene.queue_free()
		await t.get_tree().process_frame

	var keys := {}
	for action: String in Controls.DEFAULTS:
		t.check(InputMap.has_action(action), "the %s action exists" % action)
		t.check(clickable.has(action), "%s has an on-screen button too (mouse first)" % action)
		for e in InputMap.action_get_events(action):
			if e is InputEventKey:
				t.check(not keys.has(e.physical_keycode), "%s's key %s isn't already used by %s" % [action, OS.get_keycode_string(e.physical_keycode), keys.get(e.physical_keycode, "")])
				keys[e.physical_keycode] = action
