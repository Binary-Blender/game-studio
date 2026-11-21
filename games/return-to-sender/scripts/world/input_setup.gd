extends RefCounted
## Default input actions, added in code so a fresh checkout plays. An action
## the project's Input Map already defines is left alone.

const KEYS := {
	"move_left": [KEY_A, KEY_LEFT], "move_right": [KEY_D, KEY_RIGHT],
	"move_up": [KEY_W, KEY_UP], "move_down": [KEY_S, KEY_DOWN],
	"interact": [KEY_E, KEY_ENTER, KEY_SPACE], "ability": [KEY_Q, KEY_F],
	"pause": [KEY_ESCAPE, KEY_P], "switch_leader": [KEY_TAB, KEY_R],
}
const PADS := {
	"move_left": [JOY_BUTTON_DPAD_LEFT], "move_right": [JOY_BUTTON_DPAD_RIGHT],
	"move_up": [JOY_BUTTON_DPAD_UP], "move_down": [JOY_BUTTON_DPAD_DOWN],
	"interact": [JOY_BUTTON_A], "ability": [JOY_BUTTON_X], "pause": [JOY_BUTTON_START],
	"switch_leader": [JOY_BUTTON_Y],
}
const STICKS := {
	"move_left": [JOY_AXIS_LEFT_X, -1.0], "move_right": [JOY_AXIS_LEFT_X, 1.0],
	"move_up": [JOY_AXIS_LEFT_Y, -1.0], "move_down": [JOY_AXIS_LEFT_Y, 1.0],
}


static func ensure() -> void:
	for action in KEYS:
		if InputMap.has_action(action):
			continue
		InputMap.add_action(action, 0.25)
		for key in KEYS[action]:
			var event := InputEventKey.new()
			event.physical_keycode = key
			InputMap.action_add_event(action, event)
		for button in PADS[action]:
			var event := InputEventJoypadButton.new()
			event.button_index = button
			InputMap.action_add_event(action, event)
		if STICKS.has(action):
			var event := InputEventJoypadMotion.new()
			event.axis = STICKS[action][0]
			event.axis_value = STICKS[action][1]
			InputMap.action_add_event(action, event)
