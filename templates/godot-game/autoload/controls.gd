extends Node
## The game's actions and their default keyboard and gamepad bindings, in one place.
## Gameplay code asks about actions ("move_left"), never keys or buttons, so controls
## can be rebound later without touching it. Add an action here, not in project.godot.

const DEADZONE := 0.25

## action -> {"keys": [...], "buttons": [...], "axis": [axis, direction]}
const DEFAULTS := {
	"move_left": {"keys": [KEY_A, KEY_LEFT], "buttons": [JOY_BUTTON_DPAD_LEFT], "axis": [JOY_AXIS_LEFT_X, -1.0]},
	"move_right": {"keys": [KEY_D, KEY_RIGHT], "buttons": [JOY_BUTTON_DPAD_RIGHT], "axis": [JOY_AXIS_LEFT_X, 1.0]},
	"move_up": {"keys": [KEY_W, KEY_UP], "buttons": [JOY_BUTTON_DPAD_UP], "axis": [JOY_AXIS_LEFT_Y, -1.0]},
	"move_down": {"keys": [KEY_S, KEY_DOWN], "buttons": [JOY_BUTTON_DPAD_DOWN], "axis": [JOY_AXIS_LEFT_Y, 1.0]},
	"confirm": {"keys": [KEY_ENTER, KEY_SPACE], "buttons": [JOY_BUTTON_A]},
	"back": {"keys": [KEY_ESCAPE], "buttons": [JOY_BUTTON_B]},
	"toggle_fullscreen": {"keys": [KEY_F11], "buttons": []},
}


func _ready() -> void:
	for action: String in DEFAULTS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, DEADZONE)
		var binding: Dictionary = DEFAULTS[action]
		for key: int in binding.keys:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		for button: int in binding.buttons:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
		if binding.has("axis"):
			var event := InputEventJoypadMotion.new()
			event.axis = binding.axis[0]
			event.axis_value = binding.axis[1]
			InputMap.action_add_event(action, event)
