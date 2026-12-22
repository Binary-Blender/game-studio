extends RefCounted
## The screens, driven the way a player drives them, headless: the title (with the stage
## flying itself behind it), Fly, the side panels, pause and resume, Settings from the
## pause card, game over and continue, the results card and its high score, the high
## scores from the title, and Esc at each step. Records go to a test file.

const Main := preload("res://main.tscn")
const Game := preload("res://scripts/game.gd")
const Title := preload("res://scripts/ui/title.gd")
const PATH := "user://test_saves/screens_records.json"


func _buttons(node: Node) -> Dictionary:
	var out := {}
	for b: Node in node.find_children("*", "Button", true, false):
		if b is Button and b.is_visible_in_tree():
			out[(b as Button).text] = b
	return out


func run(t) -> void:
	var records: Node = t.get_tree().root.get_node("Records")
	var real: String = records.path
	records.path = PATH
	records.delete_files()
	records.load_records()

	var main: Node = Main.instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	t.check(main.screen is Title, "the game opens on the title")
	t.check(main.screen.attract.world != null and main.screen.attract.attract, "with the stage flying itself behind it")
	for i in 30:
		await t.get_tree().process_frame
	t.check(main.screen.attract.world.time > 0.0, "and it moves")
	var title_buttons := _buttons(main.screen)
	for name in ["Fly", "Easy", "Normal", "Hard", "High scores", "Settings", "Fullscreen", "Quit"]:
		t.check(title_buttons.has(name), "the title has %s" % name)
	title_buttons["Hard"].pressed.emit()
	t.check(main.screen.difficulty == "hard" and records.difficulty == "hard", "picking Hard remembers it")
	title_buttons["High scores"].pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen.scores_card != null, "High scores opens the table")
	t.check(main.screen.back_pressed() and main.screen.scores_card == null, "Esc closes it")
	title_buttons["Normal"].pressed.emit()

	title_buttons["Fly"].pressed.emit()
	await t.get_tree().process_frame
	var game: Game = main.screen
	t.check(game is Game and not game.attract and game.difficulty == "normal", "Fly starts Stage 1 on the chosen difficulty")
	for i in 20:
		await t.get_tree().process_frame
	t.check(game.world.time > 0.0, "the stage runs")
	game.aim = Vector2(100, 400)
	for i in 30:
		await t.get_tree().process_frame
	t.check(game.world.player.x < 200.0, "the ship follows the aim point")

	var click := InputEventMouseButton.new()
	click.button_index = MOUSE_BUTTON_LEFT
	click.pressed = true
	var bombs: int = game.world.bombs
	game._input(click)
	t.check(game.world.bombs == bombs - 1, "left click drops a bomb")
	var right := InputEventMouseButton.new()
	right.button_index = MOUSE_BUTTON_RIGHT
	right.pressed = true
	game._input(right)
	t.check(game.paused and game.card != null, "right click pauses")
	var at: float = game.world.time
	for i in 10:
		await t.get_tree().process_frame
	t.check(game.world.time == at, "nothing moves while paused")
	var pause := _buttons(game.card)
	t.check(pause.has("Resume") and pause.has("Settings") and pause.has("Quit to title"), "the pause card has Resume, Settings and Quit to title")
	pause["Settings"].pressed.emit()
	await t.get_tree().process_frame
	t.check(game.find_children("*", "ColorRect", true, false).any(func(n: Node) -> bool: return n.get_script() == preload("res://scripts/ui/settings_panel.gd")), "Settings opens over the pause card")
	game.back_pressed()
	t.check(not game.paused, "Esc resumes")
	game.back_pressed()
	t.check(game.paused, "and pauses again")
	game.set_paused(false)

	# Game over, continue.
	game.world.lives = 1
	game.world.safe = 0.0
	game.world.bomb_time = 0.0
	game.world.score = 12345
	game.world._hit_player()
	game._take_events(true)
	t.check(game.card != null and _buttons(game.card).has("Continue"), "the last life lost: the continue card")
	t.check(records.best() == 12345, "the score goes on the table")
	_buttons(game.card)["Continue"].pressed.emit()
	t.check(game.card == null and game.world.state != "over" and game.world.score == 0, "Continue carries on with the score at zero")

	# The results card.
	game.world.invincible = true
	game.fast_forward(600.0)
	t.check(game.world.state == "done" and game.card != null, "beating the boss shows the results")
	var results := _buttons(game.card)
	t.check(results.has("Play again") and results.has("Title"), "with Play again and Title")
	t.check(records.scores.any(func(s: Dictionary) -> bool: return s.cleared), "a cleared stage goes on the table")
	results["Title"].pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen is Title, "Title goes back to the title")

	main.queue_free()
	await t.get_tree().process_frame
	records.delete_files()
	records.path = real
	records.load_records()
