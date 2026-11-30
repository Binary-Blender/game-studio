extends RefCounted
## Mouse first: every keyboard shortcut duplicates an on-screen button (one carrying
## set_meta("shortcut", action)), so nothing needs the keyboard. And no key does two
## things. List here every scene that holds a shortcut's button. The main scene is
## scanned on the title, with its settings card open, and with a story begun.

const Controls := preload("res://autoload/controls.gd")
const SCENES := ["res://main.tscn"]


func run(t) -> void:
	var clickable := {}
	for path: String in SCENES:
		var scene: Node = load(path).instantiate()
		t.add_child(scene)
		await t.get_tree().process_frame
		_scan(scene, clickable)
		# The settings card (over the title), then the play screen.
		scene._title_choice("settings")
		_scan(scene, clickable)
		var saves: Node = t.get_tree().root.get_node("Saves")
		var saved_path: String = saves.path
		saves.path = "user://test_saves/controls_story.json"
		scene.new_story()
		await t.get_tree().process_frame
		_scan(scene, clickable)
		for suffix in ["", ".bak", ".tmp"]:
			DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.path + suffix))
		saves.path = saved_path
		saves.load_story()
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


func _scan(scene: Node, clickable: Dictionary) -> void:
	for button: Node in scene.find_children("*", "BaseButton", true, false):
		if button.has_meta("shortcut"):
			clickable[button.get_meta("shortcut")] = true
