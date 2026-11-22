extends RefCounted
## Every action exists with keyboard and gamepad bindings (fullscreen is keyboard
## only), and no key or button does two things.

const Controls := preload("res://autoload/controls.gd")


func run(t) -> void:
	var keys := {}
	var buttons := {}
	for action: String in Controls.DEFAULTS:
		t.check(InputMap.has_action(action), "the %s action exists" % action)
		var events := InputMap.action_get_events(action)
		var has_key := events.any(func(e: InputEvent) -> bool: return e is InputEventKey)
		var has_pad := events.any(func(e: InputEvent) -> bool: return e is InputEventJoypadButton or e is InputEventJoypadMotion)
		t.check(has_key, "%s has a key" % action)
		if action != "toggle_fullscreen":
			t.check(has_pad, "%s works on a gamepad" % action)
		for e in events:
			if e is InputEventKey:
				t.check(not keys.has(e.physical_keycode), "%s's key %s isn't already used by %s" % [action, OS.get_keycode_string(e.physical_keycode), keys.get(e.physical_keycode, "")])
				keys[e.physical_keycode] = action
			elif e is InputEventJoypadButton:
				t.check(not buttons.has(e.button_index), "%s's button %d isn't already used" % [action, e.button_index])
				buttons[e.button_index] = action
