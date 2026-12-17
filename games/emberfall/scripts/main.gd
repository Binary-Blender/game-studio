extends Control
## Top-level coordinator for standalone Emberfall Miniatures.
## Switches cleanly between Lobby (Army Builder / Scenarios / Store Cup) and the 3D Battle Table,
## and supports `--demo=lobby|tournament|terrain|battle` user arguments for frame capture.

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")
const GeneralAI := preload("res://scripts/ai.gd")
const LobbyScene := preload("res://scripts/lobby.gd")
const BattleScene := preload("res://scripts/battle_screen.gd")

var _lobby: Control
var _battle: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_lobby = LobbyScene.new()
	_lobby.battle_requested.connect(_on_battle_requested)
	_lobby.quit_requested.connect(func() -> void: get_tree().quit())
	add_child(_lobby)

	_battle = BattleScene.new()
	_battle.visible = false
	_battle.back_to_lobby.connect(_on_back_to_lobby)
	add_child(_battle)

	_apply_demo_args()


func _unhandled_input(event: InputEvent) -> void:
	if event.is_action_pressed("toggle_fullscreen"):
		Settings.toggle_fullscreen()
		get_viewport().set_input_as_handled()


func _on_battle_requested(cfg: Dictionary) -> void:
	_lobby.visible = false
	_battle.visible = true
	_battle.call("start_battle", cfg)


func _on_back_to_lobby() -> void:
	_battle.visible = false
	_lobby.visible = true
	_lobby.call("_refresh")


func _apply_demo_args() -> void:
	var demo := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo="):
			demo = arg.trim_prefix("--demo=")
	if demo == "":
		return
	match demo:
		"tournament":
			_lobby.call("set_mode", "tournament")
		"terrain":
			_on_battle_requested({
				"mode": "skirmish",
				"tournament_round": -1,
				"player_faction": "boiler",
				"player_list": Catalog.preset_army("boiler", "balanced"),
				"opp_npc_id": "marge",
				"opp_faction": "thorn",
				"opp_skill": Catalog.SKILL_MASTER,
				"opp_list": Catalog.preset_army("thorn", "balanced"),
				"scenario_id": "ember_spire",
				"edit_terrain": true,
			})
		"battle":
			_on_battle_requested({
				"mode": "tournament",
				"tournament_round": 2,
				"player_faction": "boiler",
				"player_list": Catalog.preset_army("boiler", "balanced"),
				"opp_npc_id": "marge",
				"opp_faction": "thorn",
				"opp_skill": Catalog.SKILL_MASTER,
				"opp_list": Catalog.preset_army("thorn", "balanced"),
				"scenario_id": "shardfall",
				"edit_terrain": false,
			})
			var st: Dictionary = _battle.get("_state")
			var rng := RandomNumberGenerator.new()
			rng.seed = 42
			for _k in range(10):
				if bool(st["over"]):
					break
				st = EngineLogic.act(st, GeneralAI.choose(st, Catalog.SKILL_MASTER, rng))
			if int(st["to_move"]) == 1 and not bool(st["over"]):
				st = EngineLogic.act(st, GeneralAI.choose(st, Catalog.SKILL_MASTER, rng))
			_battle.set("_state", st)
			for u_v in (st["units"] as Array):
				var u: Dictionary = u_v
				if int(u["side"]) == 0 and not bool(u["acted"]):
					_battle.set("_selected_uid", int(u["id"]))
					_battle.set("_planned_pos", Vector2i(int(u["x"]), int(u["y"])))
					_battle.set("_reach_map", EngineLogic.reach(st, u))
					_battle.call("_compute_selection_targets")
					break
			var t3d: Node = _battle.get("_table_3d")
			if t3d:
				t3d.call("orbit", 0.34, -0.08)
				t3d.call("zoom", -1.4)
			_battle.call("_refresh_all")
