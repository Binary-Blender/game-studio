extends Node
## First scene: the title screen if ui-audio has made one, else straight into
## a new game. User args for recordings and quick tests:
##   -- --demo-area <id> [--demo-party stamp,howie,mercy]
##        loads that area with that party and lets it play itself
##   -- --battle-demo <encounter>   the battle scene plays that fight by itself
##   -- --ui-demo <what>            the title scene's screenshot modes


func _ready() -> void:
	var args := OS.get_cmdline_user_args()
	if args.has("--battle-demo"):
		get_tree().change_scene_to_file.call_deferred(Game.BATTLE_SCENE)
		return
	var at := args.find("--demo-area")
	if at >= 0 and at + 1 < args.size():
		var party := ["stamp"]
		var p := args.find("--demo-party")
		if p >= 0 and p + 1 < args.size():
			party = Array(args[p + 1].split(","))
		Game.party = []
		for id in party:
			Game.join_party(id)
		Game.set_meta("world_demo", true)
		Game.goto_area(args[at + 1], "start")
		return
	if ResourceLoader.exists(Game.TITLE_SCENE):
		get_tree().change_scene_to_file.call_deferred(Game.TITLE_SCENE)
	else:
		Game.new_game()
