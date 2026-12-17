extends Control
## Top-level coordinator for standalone Banners of Brindle.
## Switches cleanly between Lobby (2-4 player setup) and the Battle Screen,
## and supports `--demo=lobby|battle` user arguments for frame capture.

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")
const RivalAI := preload("res://scripts/ai.gd")
const LobbyScene := preload("res://scripts/lobby.gd")
const BattleScene := preload("res://scripts/battle_screen.gd")

var _lobby: Control
var _battle: Control


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

	_lobby = LobbyScene.new()
	_lobby.match_requested.connect(_on_match_requested)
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
	elif event.is_action_pressed("back"):
		if _battle.visible:
			_battle.set("_ai_token", int(_battle.get("_ai_token")) + 1)
			_on_back_to_lobby()
		else:
			get_tree().quit()
		get_viewport().set_input_as_handled()


func _on_match_requested(cfg: Dictionary) -> void:
	_lobby.visible = false
	_battle.visible = true
	_battle.call("start_match", cfg)


func _on_back_to_lobby() -> void:
	_battle.visible = false
	_lobby.visible = true
	_lobby.call("_refresh")


func _apply_demo_args() -> void:
	var demo := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--demo="):
			demo = arg.trim_prefix("--demo=")
	if demo != "battle":
		return

	var cfg := {
		"n_players": 4,
		"seed": 7742,
		"seats": [
			{"seat": 0, "human": true, "name": "You", "rival_id": "", "skill": -1},
			{"seat": 1, "human": false, "name": "Dale", "rival_id": "dale", "skill": Catalog.SKILL_CLUB},
			{"seat": 2, "human": false, "name": "Toby", "rival_id": "toby", "skill": Catalog.SKILL_CASUAL},
			{"seat": 3, "human": false, "name": "Marge", "rival_id": "marge", "skill": Catalog.SKILL_CLUB},
		],
	}
	_on_match_requested(cfg)

	var st: Dictionary = _battle.get("_state")
	var rng := RandomNumberGenerator.new()
	rng.seed = 7742
	var guard := 0
	# Advance into Season 3 so all 4 Houses have expanded, then stop on seat 0's Attack phase.
	while not bool(st["over"]) and guard < 240:
		if int(st["season"]) >= 3 and int(st["to_move"]) == 0 and str(st["phase"]) == "attack":
			break
		guard += 1
		var seat := int(st["to_move"])
		var sk := Catalog.SKILL_CLUB if seat == 0 else int((cfg["seats"] as Array)[seat]["skill"])
		var mv: Dictionary = RivalAI.choose(st, sk, rng)
		var nxt: Dictionary = EngineLogic.act(st, mv)
		if str(mv.get("kind", "")) == "attack":
			var b: Dictionary = nxt["battle"] as Dictionary
			var terrs: Array = EngineLogic.get_map()["territories"]
			var aname := str((cfg["seats"] as Array)[seat]["name"])
			var hcol: Color = Catalog.get_house(seat)["color"] as Color
			var tn := str(terrs[int(mv["to"])]["name"])
			var v_cap := "capture" if seat == 0 else "captures"
			var v_clash := "clash" if seat == 0 else "clashes"
			if bool(b.get("took", false)):
				_battle.call("_add_log", "%s %s %s!" % [aname, v_cap, tn], hcol.darkened(0.2))
			else:
				_battle.call("_add_log", "%s %s at %s." % [aname, v_clash, tn], hcol.darkened(0.15))
			_battle.set("_last_arrow", {
				"from": int(mv["from"]),
				"to": int(mv["to"]),
				"color": hcol,
				"took": bool(b.get("took", false)),
			})
		st = nxt

	_battle.set("_state", st)
	# Highlight a strong player island with an attackable neighbor.
	var own: Array = st["owner"]
	var arm: Array = st["armies"]
	var terrs: Array = EngineLogic.get_map()["territories"]
	var best_t := -1
	var best_a := -1
	for i in range(own.size()):
		if int(own[i]) == 0 and int(arm[i]) >= 2:
			for nb_v in (terrs[i]["neighbors"] as Array):
				if EngineLogic.can_attack(st, i, int(nb_v)) and int(arm[i]) > best_a:
					best_a = int(arm[i])
					best_t = i
	_battle.set("_selected_t", best_t)
	_battle.call("_refresh_all")
