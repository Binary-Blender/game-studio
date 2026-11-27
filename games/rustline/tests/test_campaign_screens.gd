extends RefCounted
## The campaign's screens, played with the mouse the way a player would: the title's
## Campaign, the mission cards (a locked one can't start), the briefing, Start, the
## mission's briefing card, winning, the end card's grade and unlocks, Next mission, a
## commander choice, losing and Try again, Continue with the mission's context, Start
## asking before replacing a battle, Back. On a small campaign of its own (FIXTURE), with
## its saves in a test folder.

const Main := preload("res://scripts/main.gd")
const Game := preload("res://scripts/game.gd")
const Campaign := preload("res://scripts/ui/campaign.gd")
const Title := preload("res://scripts/ui/title.gd")
const DB := preload("res://scripts/db.gd")

const FIXTURE_PATH := "user://test_campaign_fixture/campaign.json"
const FIXTURE := {
	"start_commanders": ["vell"],
	"acts": [{"id": "act1", "title": "The Test Frontier", "about": "Three missions to try the screens.",
		"missions": [
			{"id": "t01", "map": "outpost", "title": "First Steps", "briefing": "Grist's scouts hold the yards. Take them.",
				"commander": "vell", "par": {"rounds": 12, "lost": 4}, "unlocks": ["mira"]},
			{"id": "t02", "map": "outpost", "title": "A Choice", "briefing": "Pick who leads.",
				"commander": null, "par": {"rounds": 10, "lost": 2}, "unlocks": []},
			{"id": "t03", "map": "outpost", "title": "The Last", "briefing": "Finish it.",
				"commander": "vell", "par": {"rounds": 10, "lost": 2}, "unlocks": [],
				"epilogue": "The frontier is quiet at last."},
		]}],
}


## Points DB at the fixture campaign (undo with use_fixture(false)).
static func use_fixture(on := true) -> void:
	if on:
		DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(FIXTURE_PATH.get_base_dir()))
		var file := FileAccess.open(FIXTURE_PATH, FileAccess.WRITE)
		file.store_string(JSON.stringify(FIXTURE, "  "))
		file.close()
		DB.campaign_path = FIXTURE_PATH
	else:
		DB.campaign_path = "res://data/campaign.json"
	DB.forget_campaign()


func run(t) -> void:
	var saves: Node = t.get_tree().root.get_node("Saves")
	var real_path: String = saves.path
	var real_campaign: String = saves.campaign_path
	saves.path = "user://test_saves/campaign_screens_battle.json"
	saves.campaign_path = "user://test_saves/campaign_screens_progress.json"
	use_fixture()
	saves.forget_battle()
	saves.reset_campaign()
	var main: Node = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame

	# The title's Campaign opens the campaign screen on the first mission.
	t.check(main.screen.campaign_button != null and main.screen.skirmish_button != null, "the title offers Campaign and Skirmish")
	main.screen.campaign_button.pressed.emit()
	await t.get_tree().process_frame
	var screen: Campaign = main.screen
	t.check(screen is Campaign, "Campaign opens the campaign screen")
	t.check(_has_text(screen, "The Test Frontier") and _has_text(screen, "Three missions"), "it shows the act's title and line")
	t.check(screen.mission == "t01" and screen.cards.size() == 3, "its missions are cards, the first picked")
	t.check(screen.progress_text() == "0 of 3 won", "the act's progress: nothing won yet (one act, so no act count)")
	t.check(not screen.cards.t01.disabled and screen.cards.t02.disabled and screen.cards.t03.disabled, "only the first is open; the rest are locked")
	t.check(_has_text(screen, "First Steps") and _has_text(screen, "Grist's scouts hold the yards"), "the picked mission's title and briefing show")
	t.check(_has_text(screen, "Vell") and _has_text(screen, "Overclock") and _has_text(screen, "Rank 1"), "and its commander, rank and ability")
	t.check(screen.commander_buttons.is_empty(), "a mission with its own commander offers no choice")

	# A locked mission can't be picked or started.
	screen.cards.t02.pressed.emit()
	screen.select("t03")
	t.check(screen.mission == "t01", "a locked mission can't be picked")

	# Start: the mission, with its briefing card.
	screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	var game: Game = main.screen
	t.check(game is Game and game.battle.mission == "t01" and game.battle.commanders[0] == "vell", "Start begins the mission with its commander")
	t.check(game._pause_card != null and _has_text(game._pause_card, "First Steps") and _has_text(game._pause_card, "Grist's scouts hold the yards") and _has_text(game._pause_card, "Destroy Grist"), "the briefing shows the mission's title and briefing above the goals")
	t.check(saves.has_battle() and saves.battle_mission() == "t01", "the save carries the mission")
	_press(game._pause_card, "Begin")
	t.check(game._commander_label.text.begins_with("Vell") and game._ability_button.text == "Overclock", "the top bar names the commander and the ability")

	# The build card lists only what the battle allows.
	game.battle.buildable_types = ["scavenger", "scout"]
	game.click_cell(Vector2i(3, 12))
	await t.get_tree().process_frame
	var builds: Array = game._build_card.find_children("*", "Button", true, false) if game._build_card != null else []
	t.check(builds.size() == 3, "the build card offers only the battle's units (%d buttons, with Close)" % builds.size())
	game.cancel()

	# A Barrage's hits pop up.
	var enemy := -1
	for i in game.battle.units.size():
		if int(game.battle.units[i].side) == 1:
			enemy = i
	var popups_before: int = game.board._popups.size()
	game.battle.events.append({"kind": "barrage", "unit": int(game.battle.units[enemy].id), "cell": game.battle.units[enemy].cell, "damage": 2})
	game._after_change()
	t.check(game.board._popups.size() == popups_before + 1 and str(game.board._popups[-1].text) == "-2", "a Barrage's damage pops up")

	# Leave and continue: the mission comes back.
	game.finished.emit("title")
	await t.get_tree().process_frame
	t.check(main.screen is Title and main.screen.continue_button.text.contains("First Steps"), "the title's Continue names the mission")
	main.screen.continue_button.pressed.emit()
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.battle.mission == "t01" and game.battle.commanders[0] == "vell", "Continue brings the mission back with its context")

	# Win: the grade, the unlock, Next mission.
	game.battle._finish(0, "commander")
	game._after_change()
	game._show_end()
	t.check(_has_text(game._end_card, "Grade S") and _has_text(game._end_card, "Mira joins"), "the end card shows the grade and who joined")
	t.check(_has_button(game._end_card, "Next mission") and _has_button(game._end_card, "Campaign") and not _has_button(game._end_card, "Fight again"), "it offers Next mission and Campaign")
	t.check(saves.is_won("t01") and str(saves.best("t01").grade) == "S" and saves.is_unlocked("mira"), "the win is recorded")
	t.check(not saves.has_battle(), "the finished battle isn't kept to continue")

	# Next mission lets the player choose a commander: the campaign screen, on it.
	_press(game._end_card, "Next mission")
	await t.get_tree().process_frame
	screen = main.screen
	t.check(screen is Campaign and screen.mission == "t02", "Next mission on a choice opens the campaign screen on it")
	t.check(screen.commander_buttons.has("vell") and screen.commander_buttons.has("mira"), "the choice is the unlocked commanders")
	t.check(not screen.cards.t01.disabled and not screen.cards.t02.disabled and screen.cards.t03.disabled, "the won mission replays; the next is open")
	t.check(_has_text(screen.cards.t01, "S"), "the won mission's card shows its grade")
	screen.commander_buttons.mira.pressed.emit()
	await t.get_tree().process_frame
	t.check(screen.commander == "mira" and _has_text(screen, "Patchwork"), "picking Mira shows her ability")
	screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.battle.mission == "t02" and game.battle.commanders[0] == "mira" and game._commander_label.text.begins_with("Mira"), "the mission starts with the chosen commander")
	_press(game._pause_card, "Begin")

	# Lose: Try again replays the same mission.
	game.battle._finish(1, "commander")
	game._after_change()
	game._show_end()
	t.check(_has_button(game._end_card, "Try again") and _has_button(game._end_card, "Campaign") and not _has_button(game._end_card, "Next mission"), "a lost mission offers Try again and Campaign")
	t.check(not saves.is_won("t02"), "a loss isn't recorded as a win")
	_press(game._end_card, "Try again")
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.battle.mission == "t02" and game.battle.commanders[0] == "mira" and game.battle.round_number == 1, "Try again restarts it with the same commander")

	# Win, then Next mission with its own commander goes straight to the battle.
	game.battle._finish(0, "hq")
	game._after_change()
	game._show_end()
	_press(game._end_card, "Next mission")
	await t.get_tree().process_frame
	game = main.screen
	t.check(game is Game and game.battle.mission == "t03" and game.battle.commanders[0] == "vell", "Next mission with its own commander starts it")
	t.check(game._pause_card != null and _has_text(game._pause_card, "The Last"), "with its briefing")
	_press(game._pause_card, "Begin")

	# Back to the campaign with a battle in progress: Start asks first.
	game.finished.emit("campaign")
	await t.get_tree().process_frame
	screen = main.screen
	t.check(screen is Campaign and screen.mission == "t03", "Campaign comes back on the mission")
	t.check(screen.progress_text().begins_with("2 of 3 won"), "and counts the wins")
	screen.select("t01")
	screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen == screen and screen.start_button.text == "Yes, start over", "with a battle in progress, Start asks first")
	screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	game = main.screen
	t.check(game is Game and game.battle.mission == "t01", "and the second press starts the mission")

	# The last mission's end card has no Next mission.
	game.finished.emit("campaign")
	await t.get_tree().process_frame
	main.screen.select("t03")
	main.screen.start_button.pressed.emit()
	main.screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	game = main.screen
	game.battle._finish(0, "commander")
	game._after_change()
	game._show_end()
	t.check(not _has_button(game._end_card, "Next mission") and _has_button(game._end_card, "Campaign"), "the last mission ends with Campaign only")
	t.check(_has_text(game._end_card, "rank 2"), "Vell's second mission won earns rank 2")
	t.check(_has_text(game._end_card, "Campaign complete") and _has_text(game._end_card, "The frontier is quiet at last."), "the last mission's first win completes the campaign, with the epilogue")
	t.check(not _has_text(game._end_card, "Act complete"), "the campaign's last mission isn't an act ending")
	_press(game._end_card, "Campaign")
	await t.get_tree().process_frame
	t.check(main.screen is Campaign and _has_text(main.screen, "Rank 2"), "the campaign shows the new rank")

	# Back to the title.
	main.screen.back_button.pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen is Title, "Back returns to the title")

	# Demo arguments for the campaign.
	t.check(Main.parse_args(PackedStringArray(["--demo-screen=campaign", "--demo-mission=m02", "--demo-won=x"])) == {"screen": "campaign", "mission": "m02"}, "campaign demo arguments parse")

	main.queue_free()
	await t.get_tree().process_frame
	saves.forget_battle()
	var dir := ProjectSettings.globalize_path("user://test_saves")
	for name in DirAccess.get_files_at(dir):
		if name.begins_with("campaign_screens"):
			DirAccess.remove_absolute(dir.path_join(name))
	saves.path = real_path
	saves.campaign_path = real_campaign
	saves.load_saves()
	saves.load_campaign()
	use_fixture(false)


static func _has_text(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text.contains(text):
			return true
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text.contains(text):
			return true
	return false


static func _has_button(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			return true
	return false


static func _press(root: Node, text: String) -> void:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			(node as Button).pressed.emit()
			return
