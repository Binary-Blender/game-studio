extends Node
## Keyboard shortcuts, in one place. Binary Blender games are played with the mouse
## alone (stack/03-gdscript.md, "Input"); a shortcut is an optional extra for something
## that also has an on-screen button. Each such button carries
## `set_meta("shortcut", "<action>")`, and tests/test_controls.gd checks every action
## here has one.

## action -> its default keys
const DEFAULTS := {
	"back": [KEY_ESCAPE],
	"toggle_fullscreen": [KEY_F11],
	"end_turn": [KEY_SPACE],
	"undo": [KEY_Z],
	"turn_left": [KEY_Q],
	"turn_right": [KEY_E],
}


func _ready() -> void:
	for action: String in DEFAULTS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action)
		for key: int in DEFAULTS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
