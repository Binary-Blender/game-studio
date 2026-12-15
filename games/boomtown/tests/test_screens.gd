extends RefCounted
## The screens, driven the way a player drives them (clicks and Esc), on a test save:
## the title's level cards, starting a level, building with real mouse events, pausing,
## and the results recording stars. Also the --demo-* argument parser.

const Main := preload("res://scripts/main.gd")
const PATH := "user://test_saves/screens.json"


func _click(board: Node, cell: Vector2i, right := false) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_RIGHT if right else MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = board.cell_to_pos(cell)
	board._unhandled_input(event)
	var release := event.duplicate()
	release.pressed = false
	board._input(release)


func run(t) -> void:
	var progress: Node = t.get_tree().root.get_node("Progress")
	var real_path: String = progress.path
	var real_data: Dictionary = progress.data.duplicate(true)
	progress.path = PATH
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	progress.load_progress()

	var main: Node = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	var title: Control = main.screen
	t.check(title.size == title.get_viewport_rect().size, "the title fills the window (screens must be sized, not just anchored)")
	t.check(title.cards.size() == preload("res://scripts/db.gd").levels().size() + 2, "the title shows a card per level, and one each for the endless mode and 500 Towns")
	t.check(title.cards[-2].disabled and title.cards[-1].disabled, "the endless mode and 500 Towns are locked on a fresh save")
	t.check(not title.cards[0].disabled and title.cards[1].disabled and title.cards[2].disabled, "only level 1 is open on a fresh save")

	title.cards[0].pressed.emit()
	await t.get_tree().process_frame
	var game: Control = main.screen
	t.check(game.get_script() == Main.Game and game.phase == "intro", "a level card opens that level's intro")
	t.check(game.size == game.get_viewport_rect().size, "the level screen fills the window")
	var board: Node = game.board
	var start_coins: float = game.city.coins
	_click(board, Vector2i(1, 5))
	t.check(game.city.tile(Vector2i(1, 5)).type == "grass", "clicks do nothing before Start")

	game.begin()
	_click(board, Vector2i(1, 5))
	t.check(game.city.tile(Vector2i(1, 5)).type == "road", "a left click builds with the selected tool (road)")
	t.check(game.city.coins < start_coins, "building costs coins")
	game.select_tool("home")
	_click(board, Vector2i(1, 4))
	t.check(game.city.tile(Vector2i(1, 4)).type == "home", "picking Homes on the toolbar, then clicking, paints a home lot")
	_click(board, Vector2i(1, 4), true)
	t.check(game.city.tile(Vector2i(1, 4)).type == "grass", "a right click bulldozes")

	# A drag paints every tile along the way, even when the mouse skips some.
	game.select_tool("road")
	var press := InputEventMouseButton.new()
	press.button_index = MOUSE_BUTTON_LEFT
	press.pressed = true
	press.position = board.cell_to_pos(Vector2i(2, 5))
	board._unhandled_input(press)
	var motion := InputEventMouseMotion.new()
	motion.position = board.cell_to_pos(Vector2i(6, 5))
	board._input(motion)
	var lifted := press.duplicate()
	lifted.pressed = false
	board._input(lifted)
	var all_road := true
	for x in range(2, 7):
		all_road = all_road and game.city.tile(Vector2i(x, 5)).type == "road"
	t.check(all_road, "dragging a road from x=2 to x=6 lays all five tiles")

	# A drag that leaves over the toolbar and comes back in elsewhere paints nothing in between.
	game.select_tool("road")
	press.position = board.cell_to_pos(Vector2i(2, 8))
	board._unhandled_input(press)
	motion.position = Vector2(game.size.x / 2.0, game.size.y - 20.0)   # over the toolbar
	board._input(motion)
	t.check(board.hover == Vector2i(-99, -99), "no hover while the mouse is over the HUD")
	motion.position = board.cell_to_pos(Vector2i(7, 8))
	board._input(motion)
	board._input(lifted)
	var gap_empty := true
	for x in range(3, 7):
		gap_empty = gap_empty and game.city.tile(Vector2i(x, 8)).type == "grass"
	t.check(gap_empty and game.city.tile(Vector2i(7, 8)).type == "road", "a drag that crosses the HUD restarts where it comes back, with no line across")

	# Flames stand above the roof: a click on them must hit the burning building, not
	# the ground tile behind it (which would build a road and leave the fire burning).
	var burning := Vector2i(9, 3)
	var bt: Dictionary = game.city.tile(burning)
	bt.type = "home"
	bt.level = 3
	bt.fire = 5.0
	var behind: Dictionary = game.city.tile(Vector2i(8, 2))
	var flames := InputEventMouseButton.new()
	flames.button_index = MOUSE_BUTTON_LEFT
	flames.pressed = true
	flames.position = board.cell_to_pos(burning) + Vector2(0, -board.half.y * 4.0)
	t.check(board.pos_to_cell(flames.position) != burning, "(set-up) the click point is above the building, off its tile")
	board._unhandled_input(flames)
	var up := flames.duplicate()
	up.pressed = false
	board._input(up)
	t.check(bt.fire == 0.0, "clicking a burning building's flames puts the fire out")
	t.check(behind.type == "grass", "and builds nothing behind it")

	# Turning the map: every cell still maps back to itself, and clicks land where they should.
	for turn in 4:
		var round_trip := true
		for c: Vector2i in game.city.cells():
			round_trip = round_trip and board.pos_to_cell(board.cell_to_pos(c)) == c
		t.check(round_trip, "turn %d: every cell is picked back from where it's drawn" % board.turns)
		board.rotate_view(1)
	t.check(board.turns == 0, "four quarter turns come back round")
	board.rotate_view(1)
	game.select_tool("road")
	_click(board, Vector2i(10, 10))
	t.check(game.city.tile(Vector2i(10, 10)).type == "road", "after a turn, a click still builds on the clicked tile")
	var q := InputEventAction.new()
	q.action = "turn_left"
	q.pressed = true
	main._unhandled_input(q)
	t.check(board.turns == 0, "Q turns the map back")
	var turn_buttons := game.find_children("*", "Button", true, false).filter(func(b: Node) -> bool: return b.get_meta("shortcut", "") == "turn_right")
	t.check(turn_buttons.size() == 1, "there's an on-screen turn button")
	if turn_buttons.size() == 1:
		turn_buttons[0].pressed.emit()
		t.check(board.turns == 1, "clicking it turns the map")
		board.rotate_view(-1)

	# A tall building in front of a hovered tile turns see-through; one behind it doesn't.
	var front: Dictionary = game.city.tile(Vector2i(5, 9))
	front.type = "shop"
	front.level = 3
	t.check(board.occludes(Vector2i(5, 9), Vector2i(4, 8)), "a tower just in front of a tile covers it (and is drawn see-through)")
	t.check(not board.occludes(Vector2i(5, 9), Vector2i(6, 10)), "a building behind a tile doesn't")
	t.check(not board.occludes(Vector2i(5, 9), Vector2i(5, 9)), "a building doesn't hide itself")
	front.type = "grass"
	front.level = 0
	t.check(not board.occludes(Vector2i(5, 9), Vector2i(4, 8)), "an empty tile hides nothing")

	# Trouble: a click on a jam's ring hits the jam, fixing it isn't a refusal, and a drag
	# along the road doesn't fix it.
	var jam_cell := Vector2i(7, 5)
	game.city.tile(jam_cell).jam = 5.0
	game.city.level["jams"] = {"first": 999, "every": 999, "last": 8}
	var ring: Vector2 = board.cell_to_pos(jam_cell) + Vector2(0, -board.half.y - 30.0 * board.half.x / 32.0)
	t.check(board.cell_at(ring) == jam_cell, "a click on a jam's countdown ring hits the jam")
	press.position = board.cell_to_pos(Vector2i(4, 5))
	board._unhandled_input(press)
	motion.position = board.cell_to_pos(Vector2i(9, 5))
	board._input(motion)
	board._input(lifted)
	t.check(game.city.tile(jam_cell).jam > 0.0, "dragging along a jammed road doesn't clear the jam")
	var popups_before: int = board.popups.size()
	t.check(board.press(jam_cell) == "unjammed", "a click clears it")
	t.check(board.popups.size() == popups_before, "clearing it isn't shown as a refusal")

	board.hover = Vector2i(7, 5)
	t.check(game.info_text().begins_with("Road: 10 coins"), "hovering shows what a click would cost (%s)" % game.info_text())
	board.hover = Vector2i(1, 5)
	game.select_tool("home")
	t.check(game.info_text() != "", "hovering a built tile explains it")

	# A text size change rebuilds the screen but keeps the game: same city, tool and turn.
	var kept_city: Object = game.city
	game.select_tool("shop")
	game.board.rotate_view(1)
	game.rebuild_ui()
	await t.get_tree().process_frame
	t.check(is_same(game.city, kept_city) and game.board.tool == "shop" and game.board.turns == 1 and game.phase == "playing", "rebuilding for a new text size keeps the city, tool and turn")
	game.board.rotate_view(-1)
	game.select_tool("road")
	board = game.board

	var escape := InputEventAction.new()
	escape.action = "back"
	escape.pressed = true
	main._unhandled_input(escape)
	t.check(game.phase == "paused" and not board.interactive, "Esc pauses the level")
	var clock: float = game.city.time_left
	game._process(1.0)
	t.check(game.city.time_left == clock, "the clock stops while paused")
	main._unhandled_input(escape)
	t.check(game.phase == "playing", "Esc again resumes")

	# Finish the level and check the results record it.
	game.city.state = "won"
	game.city.score = 99999
	game._process(0.1)
	game._process(2.0)
	t.check(game.phase == "over" and game._overlay != null, "winning shows the results")
	t.check(progress.stars("first_street") == 3 and progress.best("first_street") == 99999, "the result is saved")
	t.check(progress.unlocked(1), "and the next level opens")

	game.finished.emit("levels")
	await t.get_tree().process_frame
	t.check(not main.screen.cards[1].disabled, "back on the title, level 2's card is open")
	main.queue_free()
	await t.get_tree().process_frame

	var args := Main.parse_args(PackedStringArray(["--demo-level=2", "--demo-play=30", "--demo-hover=3,4", "--demo-tool=shop", "--demo-hover=bad", "--other"]))
	t.check(args.level == "2" and args.play == "30" and args.hover == Vector2i(3, 4) and args.tool == "shop", "demo arguments parse, and bad ones are ignored")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + ".bak"))
	progress.path = real_path
	progress.data = real_data
