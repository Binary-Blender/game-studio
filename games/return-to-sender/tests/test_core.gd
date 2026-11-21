extends RefCounted
## Game state basics: flags, party, inventory, save and load round trip.


func run(t) -> void:
	Game.flags = {}
	Game.set_flag("met_howie")
	t.check(Game.check("met_howie") and not Game.check("!met_howie") and Game.check(""), "flag checks")
	Game.party = []
	Game.join_party("stamp")
	Game.join_party("stamp")
	t.check(Game.party == ["stamp"], "joining twice is once")
	Game.items = {}
	Game.give("oil_can", 2)
	t.check(Game.take("oil_can") and Game.count("oil_can") == 1 and not Game.take("oil_can", 5), "inventory counts")
	Game.scrap = 0
	Game.add_scrap(30)
	Game.player_pos = Vector2(3.5, -1)
	Game.area_id = "test_area"
	t.check(Game.save_game(3), "save writes")
	Game.scrap = 0
	Game.flags = {}
	var info: Dictionary = Game.save_info(3)
	t.check(info.get("area_id") == "test_area", "save info reads back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Game._slot_path(3)))
	t.check(not Game.has_save(3), "test save cleaned up")
	t.check(Game.save_dir.begins_with(Game.TEST_SAVE_DIR), "tests write to the test save folder, never the player's")
	test_reset(t)


## A lost boss fight's parked commands must not survive into a new game.
func test_reset(t) -> void:
	Game.set_meta("world_resume", [{"flag": "reclaimer_beaten"}])
	Game.battle_request = {"encounter": "reclaimer_boss"}
	Game._reset_transient()
	t.check(not Game.has_meta("world_resume") and Game.battle_request.is_empty(), "transient state cleared")
