extends RefCounted
## Verifies Emberfall's main screen boots cleanly, switches between Lobby, 3D Terrain Builder,
## and live 3D Battle mode without errors.

const Catalog := preload("res://scripts/catalog.gd")


func run(t) -> void:
	var main: Control = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	t.check(main._lobby.visible and not main._battle.visible, "starts on the Lobby screen")

	main._lobby.call("set_mode", "tournament")
	await t.get_tree().process_frame
	t.check(main._lobby._mode == "tournament", "switches to Saturday Store Cup tab")

	# Launch into 3D Terrain Builder mode and paint a tile
	main._on_battle_requested({
		"mode": "skirmish",
		"tournament_round": -1,
		"player_faction": "boiler",
		"player_list": Catalog.preset_army("boiler", "balanced"),
		"opp_npc_id": "dale",
		"opp_faction": "thorn",
		"opp_skill": Catalog.SKILL_CLUB,
		"opp_list": Catalog.preset_army("thorn", "balanced"),
		"scenario_id": "sandbox",
		"edit_terrain": true,
	})
	await t.get_tree().process_frame
	t.check(main._battle.visible and main._battle._terrain_mode, "enters 3D Terrain Builder mode")
	main._battle._paint_terrain(Vector2i(5, 4))
	t.check(main._battle._edit_terrain[4].substr(5, 1) == "w", "terrain brush paints Pine Woods on the 3D table")
	t.check(main._battle._edit_terrain[4].substr(9, 1) == "w", "mirror symmetry mirrors terrain onto opposite half")

	# Finish terrain setup and enter live battle
	main._battle._finish_terrain_setup()
	await t.get_tree().process_frame
	t.check(not main._battle._terrain_mode and not main._battle._state.is_empty(), "transitions cleanly from Terrain Builder to Battle")

	main.queue_free()
	await t.get_tree().process_frame
