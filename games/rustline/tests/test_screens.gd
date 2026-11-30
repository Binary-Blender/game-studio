extends RefCounted
## The screens, played with the mouse the way a player would: the title, a battle (pick a
## unit, move, act, attack with the forecast, capture, build, Overclock, end the turn, the
## enemy's turn), pause, and the end card. Saves go to a test folder.

const Main := preload("res://scripts/main.gd")
const Game := preload("res://scripts/game.gd")
const Board := preload("res://scripts/board.gd")
const Style := preload("res://scripts/ui/style.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")


func run(t) -> void:
	var saves: Node = t.get_tree().root.get_node("Saves")
	var real_path: String = saves.path
	saves.path = "user://test_saves/screens_battle.json"
	saves.forget_battle()
	var main: Node = load("res://main.tscn").instantiate()
	t.add_child(main)
	await t.get_tree().process_frame
	t.check(main.screen.skirmish_button != null and main.screen.campaign_button != null and main.screen.continue_button == null, "the title offers the campaign and a skirmish (nothing to continue yet)")
	main.screen.skirmish_button.pressed.emit()
	await t.get_tree().process_frame
	# The skirmish screen: the classic Outpost (this test's cells are on it), then Start.
	t.check(main.screen.get("size_buttons") != null and main.screen.size_buttons.has("outpost"), "Skirmish opens the skirmish screen")
	main.screen.size_buttons.outpost.pressed.emit()
	main.screen.start_button.pressed.emit()
	await t.get_tree().process_frame
	var game: Game = main.screen
	t.check(game is Game and game.battle.side == 0 and game.mode == "idle", "Start on Outpost starts on your turn")
	t.check(saves.has_battle(), "and saves it")
	var battle = game.battle
	var board: Board = game.board

	# The briefing: how to win, holding the battle until Begin.
	t.check(game._pause_card != null and _has_text(game._pause_card, "Destroy Grist") and _has_text(game._pause_card, "Capture their headquarters"), "a new battle opens with how to win")
	game.click_cell(Vector2i(2, 11))
	t.check(game.mode == "idle", "the battle waits behind the briefing")
	_press(game._pause_card, "Begin")
	t.check(game._pause_card == null, "Begin closes it")
	game.toggle_pause()
	t.check(_has_text(game._pause_card, "Win by"), "the menu repeats how to win")
	game.toggle_pause()
	var grist := -1
	var their_hq := -1
	for i in battle.units.size():
		if str(battle.units[i].type) == "commander" and int(battle.units[i].side) == 1:
			grist = i
	for b in battle.buildings.size():
		if str(battle.buildings[b].kind) == "hq" and int(battle.buildings[b].owner) == 1:
			their_hq = b
	game._show_info(battle.units[grist].cell)
	t.check(game._info_label.text.contains("Destroy it to win"), "pointing at Grist says destroying it wins")
	game._show_info(battle.buildings[their_hq].cell)
	t.check(game._info_label.text.contains("Capture it to win"), "pointing at their headquarters says capturing it wins")
	game._show_info(Board.NO_CELL)

	# Every cell's top is where a click there lands.
	var miss := 0
	for y in battle.height:
		for x in battle.width:
			var cell := Vector2i(x, y)
			var landed := board.cell_at(board.cell_top(cell))
			# A unit standing in front may cover a tile: the click picks the unit instead.
			# So may a taller tile in front.
			if landed != cell and battle.unit_at(landed) < 0 and board._depth(landed) < board._depth(cell):
				miss += 1
	t.check(miss == 0, "a click on any tile lands on that tile, or a unit or taller tile in front of it (%d missed)" % miss)
	var unit_cell := Vector2i(2, 11)
	t.check(board.cell_at(board.unit_point(battle.units[battle.unit_at(unit_cell)]) + Vector2(0, -board.half * 0.5)) == unit_cell, "a click on a unit's body picks its tile")
	for turns in 4:
		board.turn_view(1)
		t.check(board.cell_at(board.cell_top(Vector2i(5, 3))) == Vector2i(5, 3), "turned %d quarters, clicks still land" % (turns + 1))

	# Pick the scout, move it, take it back, move it again and wait.
	game.click_cell(unit_cell)
	t.check(game.mode == "move" and board.lit_move.size() > 5 and board.selected == unit_cell, "clicking your scout lights where it can go")
	game.hover_cell(Vector2i(4, 9))
	t.check(board.path.size() >= 2 and board.path[-1] == Vector2i(4, 9), "hovering a tile shows the path")
	game.click_cell(Vector2i(4, 9))
	t.check(board.busy(), "the scout drives there")
	while board.busy():
		await t.get_tree().process_frame
	await t.get_tree().process_frame
	t.check(game.mode == "act" and game._actions.visible and game._wait_button.visible, "then Wait and Undo show")
	game.undo_pressed()
	t.check(game.mode == "move" and battle.units[battle.unit_by_id(game.picked)].cell == unit_cell, "Undo puts it back, still picked")
	game.cancel()
	t.check(game.mode == "idle" and game.picked == -1, "right-click lets go")
	battle.power[0] = 99
	game.click_cell(unit_cell)
	t.check(not game._ability_open(), "the ability waits while a unit is picked (its move could be taken back)")
	game.cancel()
	t.check(game._ability_open(), "and is there again once it's let go")
	battle.power[0] = 0
	game.click_cell(unit_cell)
	game.click_cell(Vector2i(4, 9))
	while board.busy():
		await t.get_tree().process_frame
	await t.get_tree().process_frame
	game.click_cell(Vector2i(4, 9))
	t.check(game.mode == "idle" and battle.units[battle.unit_at(Vector2i(4, 9))].done, "clicking it again waits")
	game.click_cell(Vector2i(4, 9))
	t.check(game.mode == "idle", "a unit that's done can't be picked")

	# Capture with a scavenger, over the yard.
	game.click_cell(Vector2i(1, 10))
	game.click_cell(Vector2i(1, 8))
	while board.busy():
		await t.get_tree().process_frame
	await t.get_tree().process_frame
	t.check(game._capture_button.visible and game._capture_button.text.contains("20 → 10"), "on a yard, Capture shows what it will take")
	game.capture_pressed()
	t.check(int(battle.buildings[battle.building_at(Vector2i(1, 8))].capture) == 10, "Capture works on it")
	for i in 3:
		await t.get_tree().process_frame
	t.check(game._toast.text.begins_with("Not yours yet: 10 points left"), "a half-done capture says it isn't yours yet, and to capture again next turn")
	game._show_info(Vector2i(1, 8))
	t.check(game._info_label.text.contains("nobody's") and game._info_label.text.contains("You're capturing it: 10 of 20 points left"), "the yard's card says who is capturing it and what's left")

	# Build at the factory.
	game.click_cell(Vector2i(3, 12))
	t.check(game.mode == "build" and game._build_card != null, "clicking your factory opens the build card")
	await t.get_tree().process_frame
	var buttons: Array = game._build_card.find_children("*", "Button", true, false)
	var brawler_button: Button = buttons.filter(func(b: Button) -> bool: return b.text.begins_with("Brawler"))[0]
	t.check(brawler_button.disabled and brawler_button.tooltip_text.begins_with("Need %d more scrap" % (int(battle.info("brawler").cost) - battle.scrap[0])), "what you can't afford is greyed, and says how much more it needs (%s)" % brawler_button.tooltip_text)
	game.build_pressed("scavenger")
	t.check(battle.unit_at(Vector2i(3, 12)) >= 0 and game._build_card == null, "building puts a unit on the factory and closes the card")

	# Attack with the forecast: a brawler next to an enemy scout on open ground.
	battle.units[battle.unit_at(Vector2i(11, 2))].cell = Vector2i(5, 11)   # the enemy scout comes close
	var enemy_scout := battle.unit_at(Vector2i(5, 11))
	game.click_cell(Vector2i(3, 11))
	t.check(board.lit_attack.has(Vector2i(5, 11)), "the enemy in reach lights red")
	game.hover_cell(Vector2i(5, 11))
	t.check(game._forecast.visible and game._forecast_label.text.begins_with("Brawler hits Scout"), "hovering it shows the forecast (%s: %s)" % [game._forecast.visible, game._forecast_label.text])
	var forecast: Dictionary = battle.forecast(battle.unit_by_id(game.picked), enemy_scout, game._attack_cell(battle.unit_by_id(game.picked), enemy_scout))
	game.click_cell(Vector2i(5, 11))
	while board.busy() or not game._pending.is_empty():
		await t.get_tree().process_frame
	var after := battle.unit_by_id(int(battle.units[enemy_scout].id)) if enemy_scout < battle.units.size() else -1
	t.check(battle.lost[1] == 1 or (after >= 0 and int(battle.units[after].hp) == int(forecast.target_hp)), "clicking it moves in and attacks, as forecast")

	# Two of a kind: the forecast says whose is whose.
	var mine := -1
	var theirs := -1
	for i in battle.units.size():
		if int(battle.units[i].side) == 0 and str(battle.units[i].type) == "brawler":
			mine = i
		elif int(battle.units[i].side) == 1 and str(battle.units[i].type) != "commander":
			theirs = i
	var was := str(battle.units[theirs].type)
	battle.units[theirs].type = "brawler"
	var twins := game.forecast_text(mine, theirs, battle.units[mine].cell)
	battle.units[theirs].type = was
	t.check(twins.begins_with("Your Brawler hits their Brawler"), "same types read as yours and theirs (%s)" % twins.replace("\n", " / "))

	# Overclock.
	battle.power[0] = 20
	game._after_change()
	t.check(not game._ability_button.disabled and game._ability_button.tooltip_text.begins_with("Charged: click"), "a full meter lights Overclock")
	game.ability_pressed()
	t.check(battle.boosted[0] and game._ability_button.disabled, "pressing it overclocks your units")

	# End the turn: it asks while units are ready.
	game.end_turn_pressed()
	t.check(battle.side == 0 and game._end_button.text.ends_with("unmoved: end?") and game._end_button.tooltip_text.contains("Click again"), "End turn asks first while units haven't moved (%s)" % game._end_button.text)
	t.check(game._end_button.text != "Enemy moving…" and not game._end_button.disabled, "End turn is there on your turn")
	game.end_turn_pressed()
	t.check(battle.side == 1 and game.mode == "enemy", "the second press ends it: the enemy's turn")
	game._show_info(Board.NO_CELL)
	t.check(game._round_label.tooltip_text.begins_with("The enemy's turn") and game._end_button.text == "Enemy moving…" and game._end_button.disabled and game._info_label.text.begins_with("The enemy is moving"), "and says it's the enemy's (%s, %s, %s)" % [game._round_label.text, game._end_button.text, game._info_label.text])
	t.check(game._ability_button.tooltip_text.begins_with("Overclock is on") or game._ability_button.tooltip_text.begins_with("Charging") or game._ability_button.tooltip_text.begins_with("Charged"), "the ability's tooltip says why it's greyed (%s)" % game._ability_button.tooltip_text)
	game.click_cell(Vector2i(2, 12))
	t.check(game.picked == -1, "you can't pick units on their turn")
	# The enemy's turn plays itself.
	var frames := 0
	while battle.side == 1 and battle.state == "playing" and frames < 3000:
		await t.get_tree().process_frame
		game._process(0.2)
		frames += 1
	t.check(battle.side == 0 and battle.round_number == 2 and game.mode == "idle", "the enemy's turn plays out and hands back (%d frames)" % frames)
	t.check(int(saves.data.battle.round) == 2, "your turn is saved as it starts")

	# Pause and the menu.
	game.toggle_pause()
	t.check(game._pause_card != null, "Menu pauses")
	game.end_turn_pressed()
	game.end_turn_pressed()
	t.check(battle.side == 0, "End turn does nothing while paused")
	game.toggle_pause()
	t.check(game._pause_card == null, "and resumes")

	# Leaving and continuing.
	main.screen.finished.emit("title")
	await t.get_tree().process_frame
	t.check(main.screen.continue_button != null and main.screen.continue_button.text.contains("round 2"), "the title offers to continue")
	main.screen.continue_button.pressed.emit()
	await t.get_tree().process_frame
	game = main.screen
	t.check(game.battle.round_number == 2 and game.battle.lost[1] == battle.lost[1], "Continue brings the battle back")

	# The end card.
	game.battle._finish(0, "commander")
	game._after_change()
	game._show_end()
	t.check(game._end_card != null and game.end_reason().contains("Grist"), "victory says what happened")
	t.check(not saves.has_battle(), "a finished battle isn't offered to continue")

	await _top_bar_fits(t, main)

	# Demo arguments.
	t.check(Main.parse_args(PackedStringArray(["--demo-play=3", "--demo-screen=forecast", "--demo-turn=x", "--other"])) == {"play": "3", "screen": "forecast"}, "demo arguments parse; bad ones are ignored")

	main.queue_free()
	await t.get_tree().process_frame
	saves.forget_battle()
	saves.path = real_path
	saves.load_saves()


## The top bar at both text sizes with the longest it gets (a rank 3 commander's stars,
## "Overclock on", the end-turn question): everything fits 1280 px and Menu is whole. Text
## size changed from the pause card's Settings rebuilds the HUD at once, the battle kept.
## Capture, Wait and Undo move stay clear of the info card.
func _top_bar_fits(t, main: Node) -> void:
	var settings: Node = t.get_tree().root.get_node("Settings")
	var real_scale: float = settings.text_scale
	var real_settings: String = settings.path
	settings.path = "user://test_saves/screens_settings.cfg"
	settings.text_scale = 1.0
	main.start_skirmish({"size": "outpost", "difficulty": "standard", "commander": "vell"}, false)
	await t.get_tree().process_frame
	var game: Game = main.screen
	var battle = game.battle
	battle.ranks[0] = 3
	battle.power[0] = 99
	battle.round_number = 12   # two digits, and three of scrap
	battle.scrap[0] = 450
	game.rebuild_hud()
	game.ability_pressed()
	game.end_turn_pressed()
	var width: float = game.get_viewport_rect().size.x
	for large in [false, true]:
		if large:
			game.toggle_pause()
			_press(game._pause_card, "Settings")
			var panel: Node = game.get_children().filter(func(n: Node) -> bool: return n is SettingsPanel)[0]
			settings.text_scale = 1.25
			panel.close()
			t.check(game._pause_card != null and game._round_label.get_theme_font_size("font_size") == Style.px(20), "a new text size from the pause card's Settings rebuilds the HUD at once, the pause card back")
			t.check(game.battle == battle and battle.boosted[0], "and keeps the battle")
			game.toggle_pause()
			game.end_turn_pressed()
		for i in 3:
			await t.get_tree().process_frame
		var what := "large" if large else "normal"
		var menu: Rect2 = game._menu_button.get_global_rect()
		t.check(game._ability_button.text == "Overclock on" and game._end_button.text.ends_with("unmoved: end?") and (game._rank_stars.visible or game._commander_label.tooltip_text.contains("rank 3")), "%s text: the bar's longest state (%s, %s)" % [what, game._ability_button.text, game._end_button.text])
		t.check(menu.position.x >= 0.0 and menu.end.x <= width, "%s text: Menu is whole on screen (%s)" % [what, menu])
		var left: Rect2 = game._top_left.get_global_rect()
		var clip: Rect2 = game._top_left.get_parent().get_global_rect()
		t.check(left.end.x <= clip.end.x + 0.5 and clip.end.x <= game._speed_button.get_global_rect().position.x, "%s text: round, scrap, commander, rank and ability all fit beside the buttons (%.0f of %.0f px)" % [what, left.size.x, clip.size.x])
		# A unit moved: its buttons beside the info card, not over it.
		game.cancel()
		for i in battle.units.size():
			if battle.can_move(i) and str(battle.units[i].type) == "scavenger":
				game._pick(i)
				var cell: Vector2i = battle.units[i].cell
				for c: Vector2i in game.board.lit_move:
					if c != cell:
						cell = c
						break
				game.click_cell(cell)
				break
		while game.board.busy() or not game._pending.is_empty():
			await t.get_tree().process_frame
		await t.get_tree().process_frame
		t.check(game.mode == "act" and game._actions.visible and not game._actions.get_global_rect().intersects(game._info.get_global_rect()) and game._actions.get_global_rect().end.x <= width, "%s text: Capture, Wait and Undo move clear of the info card" % what)
		# A text-size rebuild with a unit half-moved keeps it picked: it can still act or undo.
		var moved_unit := game.picked
		game.toggle_pause()
		game.rebuild_hud()
		game.toggle_pause()
		await t.get_tree().process_frame
		t.check(game.mode == "act" and game.picked == moved_unit and game._actions.visible, "%s text: a rebuild mid-move keeps the unit's move to finish or undo" % what)
		game.undo_pressed()
		t.check(game.mode != "act" and battle.can_move(battle.unit_by_id(moved_unit)), "%s text: and Undo move still takes it back" % what)
		game.cancel()
	settings.text_scale = real_scale
	settings.path = real_settings
	DirAccess.remove_absolute(ProjectSettings.globalize_path("user://test_saves/screens_settings.cfg"))


static func _has_text(root: Node, text: String) -> bool:
	for node: Node in root.find_children("*", "Label", true, false):
		if (node as Label).text.contains(text):
			return true
	return false


static func _press(root: Node, text: String) -> void:
	for node: Node in root.find_children("*", "Button", true, false):
		if (node as Button).text == text:
			(node as Button).pressed.emit()
			return
