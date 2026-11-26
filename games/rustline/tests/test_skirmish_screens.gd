extends RefCounted
## The skirmish, played with the mouse the way a player would (docs/skirmish.md): the
## title's Skirmish opens the skirmish screen; its choices (size, style, the seed typed or
## rolled, a commander the campaign unlocked at their rank, the difficulty) and the map
## drawn small; Start; the briefing; Continue remaking the map from the saved seed; a win's
## score, its parts and the top five with the new entry; Same map (the identical map) and
## Play again (a new seed); a loss (no score; Try again, New map); Outpost as the classic
## map; a 0.4 save; Start asking before replacing a battle. Saves go to a test folder.

const Main := preload("res://scripts/main.gd")
const Game := preload("res://scripts/game.gd")
const Skirmish := preload("res://scripts/ui/skirmish.gd")
const Title := preload("res://scripts/ui/title.gd")
const Battle := preload("res://scripts/rules/battle.gd")
const DB := preload("res://scripts/db.gd")
const Saves := preload("res://autoload/saves.gd")
const Screens := preload("res://tests/test_campaign_screens.gd")


func run(t) -> void:
	var saves: Node = t.get_tree().root.get_node("Saves")
	var real := [saves.path, saves.campaign_path, saves.skirmish_path]
	saves.path = "user://test_saves/skirmish_screens_battle.json"
	saves.campaign_path = "user://test_saves/skirmish_screens_progress.json"
	saves.skirmish_path = "user://test_saves/skirmish_screens_scores.json"
	saves.forget_battle()
	saves.reset_campaign()
	saves.reset_scores()
	# Mira has joined in the campaign, at rank 2; Okon hasn't.
	saves.progress.unlocked = ["mira"]
	saves.progress.ranks = {"mira": 2}
	var main: Node = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame

	# The title's Skirmish opens the skirmish screen.
	main.screen.skirmish_button.pressed.emit()
	await t.get_tree().process_frame
	var screen: Skirmish = main.screen
	t.check(screen is Skirmish, "the title's Skirmish opens the skirmish screen")
	t.check(screen.size_buttons.keys() == ["small", "medium", "large", "outpost"] and screen.style_buttons.keys() == ["river", "ridges", "ruins", "mixed"], "it offers the sizes (and Outpost) and the styles")
	t.check(screen.difficulty_buttons.keys() == ["calm", "standard", "hard"] and Screens._has_text(screen, "Standard"), "and Calm, Standard and Hard")
	t.check(screen.commander_buttons.keys() == ["vell", "mira"], "the commanders are Vell and those the campaign unlocked (%s)" % [screen.commander_buttons.keys()])
	t.check(screen.map_seed > 0 and Screens._has_text(screen, str(screen.map_seed)) and screen.new_map_button != null, "the seed shows, with New map")
	t.check(screen.preview.battle != null and not screen.preview.interactive, "the map is drawn small, not to be played on")
	t.check(Screens._has_text(screen, "No scores yet"), "no scores yet in the top five")

	# The choices.
	screen.size_buttons.small.pressed.emit()
	screen.style_buttons.ridges.pressed.emit()
	screen.commander_buttons.mira.pressed.emit()
	screen.difficulty_buttons.hard.pressed.emit()
	var rolled: int = screen.map_seed
	screen.new_map_button.pressed.emit()
	t.check(screen.map_seed != rolled, "New map rolls another seed")
	screen.seed_edit.text = "4242"
	screen.seed_edit.text_changed.emit("4242")
	t.check(screen.map_seed == 4242 and Screens._has_text(screen, "4242"), "a typed seed is used")
	screen.seed_edit.text_changed.emit("42x")
	t.check(screen.map_seed == 4242, "typing that isn't a number is ignored")
	var expected := DB.skirmish_map(4242, "small", "ridges")
	t.check(screen.preview.battle.map.tiles == expected.tiles, "the preview is the chosen map")
	t.check(screen.preview.battle.width == 12, "a small map is 12 wide")
	screen.seed_edit.text_changed.emit("0")
	t.check(screen.map_seed == 4242, "a seed of 0 isn't taken (seeds start at 1)")
	t.check(screen.settings() == {"seed": 4242, "size": "small", "style": "ridges", "difficulty": "hard", "commander": "mira"}, "the screen holds the choices (%s)" % screen.settings())
	t.check(Screens._has_text(screen, "Mira, rank 2") and Screens._has_text(screen, "at rank 2. Scores × 1.5"), "the commander's rank and the difficulty are explained")
	screen.size_buttons.outpost.pressed.emit()
	t.check(not screen.style_buttons.river.is_visible_in_tree() and not screen.new_map_button.is_visible_in_tree(), "Outpost has no style or seed to choose")
	t.check(screen.preview.battle.map.id == "outpost", "and its preview is the Outpost")
	screen.size_buttons.small.pressed.emit()
	t.check(screen.style_buttons.ridges.is_visible_in_tree() and screen.map_seed == 4242 and screen.style == "ridges", "back to Small, the style and seed come back")

	# Start: the battle on that map, the briefing.
	screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	var game: Game = main.screen
	t.check(game is Game and game.battle.skirmish == {"seed": 4242, "size": "small", "style": "ridges", "difficulty": "hard"}, "Start begins the skirmish with its settings (%s)" % [game.battle.skirmish])
	t.check(game.battle.commanders == ["mira", "grist"] and game.battle.ranks == [2, 2], "the chosen commander at their campaign rank against Grist at Hard's rank 2")
	t.check(is_equal_approx(game.enemy_ai.caution, 0.45), "Hard's AI caution")
	t.check(game.battle.map.tiles == expected.tiles and game.battle.mission == "", "on the generated map")
	var first_units := _starts(game.battle)
	t.check(game._pause_card != null and Screens._has_text(game._pause_card, "Small ridges") and Screens._has_text(game._pause_card, "seed 4242") and Screens._has_text(game._pause_card, "Hard") and Screens._has_text(game._pause_card, "Destroy Grist"), "the briefing names the map, seed and difficulty above the goals")
	Screens._press(game._pause_card, "Begin")
	t.check(saves.has_battle() and saves.data.battle.skirmish.size == "small" and int(saves.data.battle.skirmish.seed) == 4242, "the save keeps the skirmish's settings")
	var real_digest: Variant = saves.data.battle.get("ground")
	t.check(real_digest != null, "and a fingerprint of its ground")
	saves.data.battle.ground = int(real_digest) + 1
	t.check(not saves.has_battle(), "a skirmish whose ground this version would make differently isn't offered to continue")
	saves.data.battle.ground = real_digest
	t.check(str(saves.data.battle.map) == "skirmish" and not saves.data.battle.has("tiles"), "not the whole map")

	# Continue: the map made again from the seed.
	game.battle.end_turn()
	game.finish_enemy_turn()
	var round_before: int = game.battle.round_number
	game.finished.emit("title")
	await t.get_tree().process_frame
	t.check(main.screen is Title and main.screen.continue_button.text.contains("Small ridges"), "the title's Continue names the skirmish (%s)" % main.screen.continue_button.text)
	main.screen.continue_button.pressed.emit()
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.battle.map.tiles == expected.tiles and game.battle.heights.size() == expected.heights.size() and game.battle.round_number == round_before, "Continue remakes the same map from the seed")
	t.check(game.battle.skirmish.difficulty == "hard" and is_equal_approx(game.enemy_ai.caution, 0.45) and game.battle.commanders[0] == "mira", "with its difficulty and commander")

	# Win: the score, its parts, the top five.
	_win(game)
	var score: Dictionary = Saves.skirmish_score("small", "hard", game.battle.round_number, int(game.battle.lost[1]), int(game.battle.lost[0]), game.battle.buildings_of(0))
	t.check(int(game.result.rank) == 1 and int(saves.top_scores("small")[0].score) == int(score.score), "the win's score is recorded first in Small's top five")
	t.check(Screens._has_text(game._end_card, "Score " + Style_thousands(int(score.score))) and Screens._has_text(game._end_card, "New best"), "the end card shows the score")
	t.check(Screens._has_text(game._end_card, "Rounds %d (par 12)" % game.battle.round_number) and Screens._has_text(game._end_card, "Enemy destroyed") and Screens._has_text(game._end_card, "Units lost") and Screens._has_text(game._end_card, "Buildings held") and Screens._has_text(game._end_card, "× Hard (1.5)"), "and its parts")
	t.check(Screens._has_text(game._end_card, "Top five: Small maps") and _gold_rows(game._end_card) == 1, "and the top five, the new entry picked out")
	t.check(Screens._has_button(game._end_card, "Play again") and Screens._has_button(game._end_card, "Same map") and Screens._has_button(game._end_card, "Title"), "then Play again, Same map, Title")
	t.check(not saves.has_battle(), "the finished battle isn't kept to continue")

	# Same map: the identical map, afresh.
	Screens._press(game._end_card, "Same map")
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.battle.skirmish.seed == 4242 and game.battle.map.tiles == expected.tiles and _starts(game.battle) == first_units and game.battle.round_number == 1, "Same map regenerates the identical map")
	# A slower win places second.
	game.battle.round_number = 30
	_win(game)
	t.check(int(game.result.rank) == 2 and Screens._has_text(game._end_card, "2nd in the top five") and _gold_rows(game._end_card) == 1, "a lower score places second, highlighted")
	t.check(saves.top_scores("small").size() == 2 and int(saves.top_scores("small")[0].score) >= int(saves.top_scores("small")[1].score), "best first")

	# Play again: the same choices on a new seed, with the briefing.
	Screens._press(game._end_card, "Play again")
	await t.get_tree().process_frame
	game = main.screen
	var s: Dictionary = game.battle.skirmish
	t.check(int(s.seed) != 4242 and s.size == "small" and s.style == "ridges" and s.difficulty == "hard" and game.battle.commanders[0] == "mira", "Play again keeps the choices with a new seed (%s)" % [s])
	t.check(game._pause_card != null, "and opens with the briefing")
	Screens._press(game._pause_card, "Begin")
	var new_seed := int(s.seed)

	# Lose: nothing recorded; Try again (same map), New map.
	game.battle._finish(1, "commander")
	game._after_change()
	game._show_end()
	t.check(saves.top_scores("small").size() == 2 and game.result.is_empty(), "a loss scores nothing")
	t.check(Screens._has_button(game._end_card, "Try again") and Screens._has_button(game._end_card, "New map") and Screens._has_button(game._end_card, "Title") and not Screens._has_button(game._end_card, "Play again"), "a loss offers Try again, New map, Title")
	Screens._press(game._end_card, "Try again")
	await t.get_tree().process_frame
	game = main.screen
	t.check(int(game.battle.skirmish.seed) == new_seed and game.battle.round_number == 1, "Try again is the same map")
	game.battle._finish(1, "hq")
	game._after_change()
	game._show_end()
	Screens._press(game._end_card, "New map")
	await t.get_tree().process_frame
	game = main.screen
	t.check(int(game.battle.skirmish.seed) != new_seed and game.battle.skirmish.size == "small", "New map is another seed")
	Screens._press(game._pause_card, "Begin")

	# Back on the skirmish screen: the choices as left; Start asks before replacing a battle.
	game.finished.emit("title")
	await t.get_tree().process_frame
	main.screen.skirmish_button.pressed.emit()
	await t.get_tree().process_frame
	screen = main.screen
	t.check(screen.size_id == "small" and screen.style == "ridges" and screen.commander == "mira" and screen.difficulty == "hard", "the skirmish screen keeps the last choices")
	t.check(Screens._has_text(screen, "Top five: Small maps") and _rows(screen) == 2, "and shows Small's top five")
	screen.size_buttons.outpost.pressed.emit()
	screen.difficulty_buttons.calm.pressed.emit()
	screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen == screen and screen.start_button.text == "Yes, start over", "with a battle in progress, Start asks first")
	screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	game = main.screen

	# Outpost: the classic map, its own top five.
	t.check(game.battle.map.id == "outpost" and game.battle.skirmish.size == "outpost" and game.battle.ranks[1] == 1 and is_equal_approx(game.enemy_ai.caution, 0.8), "Outpost at Calm: the map from its file, Grist at rank 1, a careful AI")
	_win(game)
	t.check(int(game.result.rank) == 1 and saves.top_scores("outpost").size() == 1 and saves.top_scores("small").size() == 2, "Outpost keeps its own top five")
	t.check(Screens._has_button(game._end_card, "Play again") and not Screens._has_button(game._end_card, "Same map"), "Outpost's one map needs no Same map")
	Screens._press(game._end_card, "Play again")
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.battle.map.id == "outpost" and game.battle.round_number == 1, "Play again replays the Outpost")

	# A 0.4 save (no skirmish settings) continues as Outpost at Standard.
	var old := Battle.new()
	old.setup(DB.map("outpost"), DB.rules())
	var saved := old.to_dict()
	saved.erase("skirmish")
	saves.data.battle = saved
	saves.save()
	saves.load_saves()
	t.check(saves.has_battle(), "a 0.4 skirmish save loads")
	game.finished.emit("title")
	await t.get_tree().process_frame
	main.screen.continue_button.pressed.emit()
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.battle.map.id == "outpost" and game.battle.skirmish == Game.CLASSIC and is_equal_approx(game.enemy_ai.caution, 0.6), "and continues as Outpost at Standard")

	# Back.
	game.finished.emit("title")
	await t.get_tree().process_frame
	main.screen.skirmish_button.pressed.emit()
	await t.get_tree().process_frame
	main.screen.back_button.pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen is Title, "Back returns to the title")

	# Demo arguments.
	t.check(Main.parse_args(PackedStringArray(["--demo-screen=skirmish", "--demo-size=large", "--demo-style=ruins", "--demo-seed=77", "--demo-difficulty=hard", "--demo-seed=x"])) == {"screen": "skirmish", "size": "large", "style": "ruins", "seed": "77", "difficulty": "hard"}, "skirmish demo arguments parse")

	main.queue_free()
	await t.get_tree().process_frame
	saves.forget_battle()
	var dir := ProjectSettings.globalize_path("user://test_saves")
	for name in DirAccess.get_files_at(dir):
		if name.begins_with("skirmish_screens"):
			DirAccess.remove_absolute(dir.path_join(name))
	saves.path = real[0]
	saves.campaign_path = real[1]
	saves.skirmish_path = real[2]
	saves.load_saves()
	saves.load_campaign()
	saves.load_scores()


## Wins the battle now and shows the end card.
static func _win(game: Game) -> void:
	if game._pause_card != null:
		Screens._press(game._pause_card, "Begin")
	game.battle._finish(0, "commander")
	game._after_change()
	game._show_end()


## Where every unit starts: [type, side, cell].
static func _starts(battle: Battle) -> Array:
	return battle.units.map(func(u: Dictionary) -> Array: return [u.type, u.side, u.cell])


static func Style_thousands(n: int) -> String:
	return preload("res://scripts/ui/style.gd").thousands(n)


## Table rows in the top five picked out in gold.
static func _gold_rows(root: Node) -> int:
	var n := 0
	for node: Node in root.find_children("*", "PanelContainer", true, false):
		var box: Variant = (node as PanelContainer).get_theme_stylebox("panel")
		if box is StyleBoxFlat and (box as StyleBoxFlat).border_color == preload("res://scripts/ui/style.gd").GOLD and (box as StyleBoxFlat).border_width_top > 0:
			n += 1
	return n


## Score rows shown in a top-five table (tooltips carry each one's details).
static func _rows(root: Node) -> int:
	var n := 0
	for node: Node in root.find_children("*", "PanelContainer", true, false):
		if (node as Control).tooltip_text.contains("·"):
			n += 1
	return n
