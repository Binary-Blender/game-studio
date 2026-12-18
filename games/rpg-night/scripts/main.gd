extends Control
## Top-level coordinator for standalone RPG Night.
## Switches between the GM/Rulebook Lobby and the Tactical Tabletop Session,
## and supports `--demo=lobby|bramble|chrome|saltmarsh` for GPU frame capture.

const RpgEngine := preload("res://scripts/engine.gd")
const LobbyScene := preload("res://scripts/lobby.gd")
const TableScene := preload("res://scripts/table_screen.gd")

var _lobby: Control
var _table: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_lobby = LobbyScene.new()
	_lobby.session_selected.connect(_on_session_selected)
	_lobby.quit_requested.connect(func() -> void: get_tree().quit())
	add_child(_lobby)

	_table = TableScene.new()
	_table.visible = false
	_table.session_closed.connect(_on_session_closed)
	add_child(_table)

	_apply_demo_args()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()
	elif event.is_action_pressed("back"):
		if _table.visible:
			_table.call("close_session")
		else:
			get_tree().quit()
		get_viewport().set_input_as_handled()


func _on_session_selected(module_id: String, class_idx: int) -> void:
	_lobby.visible = false
	_table.call("start_session", module_id, class_idx)


func _on_session_closed() -> void:
	_lobby.visible = true
	_lobby.call("_refresh")


func _apply_demo_args() -> void:
	var demo := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo="):
			demo = arg.trim_prefix("--demo=")
	if demo == "" or demo == "lobby":
		return

	var mod_id := "bramble_and_bone"
	var cls_idx := 0
	var seed_val := 1983
	match demo:
		"chrome":
			mod_id = "chrome_corridor"
			cls_idx = 0
			seed_val = 2094
		"saltmarsh":
			mod_id = "shadows_saltmarsh"
			cls_idx = 0
			seed_val = 1989

	_lobby.visible = false
	_table.set("_module_id", mod_id)
	_table.set("_class_idx", cls_idx)
	_table.set("_reported_end", false)
	_table.set("_cam_snap", true)
	_table.call("_apply_window_theme")
	var st: Dictionary = RpgEngine.new_run(mod_id, cls_idx, seed_val)
	# Take a few exploratory steps so fog-of-war reveals a room/corridor & action
	for dir in [Vector2i(1, 0), Vector2i(1, 0), Vector2i(0, 1), Vector2i(1, 0), Vector2i(0, 0)]:
		if bool(st["over"]):
			break
		if dir == Vector2i.ZERO:
			st = RpgEngine.act(st, {"kind": "search"})
		else:
			st = RpgEngine.act(st, {"kind": "move", "dx": dir.x, "dy": dir.y})
	_table.set("_state", st)
	_table.visible = true
	_table.call("_refresh_ui")
