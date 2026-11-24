extends RefCounted
## The screens, driven the way the mouse drives them: the title (Continue, a New railroad
## that asks first), a fresh railroad (the goal, the hint), dragging from city to city to
## lay track, clicking track to pick a line, buying a train, the money buttons, a quarterly
## report, a broken-down train fixed by a click, the pause card, text-size rebuilds, and
## bankruptcy going back to the checkpoint. Saves go to a test file.

const Main := preload("res://scripts/main.gd")
const Game := preload("res://scripts/game.gd")
const Title := preload("res://scripts/ui/title.gd")
const World := preload("res://scripts/rail/world.gd")
const Style := preload("res://scripts/ui/style.gd")
const PATH := "user://test_saves/screens_railroad.json"


func run(t) -> void:
	var saves: Node = t.get_tree().root.get_node("Saves")
	var real_path: String = saves.path
	saves.path = PATH
	_clean()
	saves.load_saves()

	# --- the title, with no railroad ---
	var title: Control = Title.new()
	t.add_child(title)
	await t.get_tree().process_frame
	t.check(title.continue_button == null and title.new_button.text == "New railroad", "with no railroad, the title offers a new one")
	var chosen := []
	title.chosen.connect(func(a: String) -> void: chosen.append(a))
	title.new_button.pressed.emit()
	t.check(chosen == ["new"], "New railroad starts straight away when there's nothing to lose")
	title.queue_free()

	# --- a fresh railroad ---
	var game: Control = Game.new()
	t.add_child(game)
	game.start({}, 11)
	await t.get_tree().process_frame
	var world: World = game.world
	t.check(saves.has_railroad() and saves.data.checkpoint != null, "a new railroad is saved, with its starting checkpoint")
	t.check(game._goal.text.contains("Open %s" % world.map.regions[1].name), "the goal names the next region")
	t.check(game._forecast.text == "This quarter: Calm\nNext quarter: Calm", "the forecast starts calm")
	world.next_event = {"kind": "boom", "good": "coal", "city": -1}
	world.event = {"kind": "winter", "good": "", "city": -1}
	game._update_hud()
	t.check(game._forecast.text.contains("This quarter: Hard winter (trains run 20% slower") and game._forecast.text.contains("Next quarter: Coal in demand (coal crates pay twice as much)"), "the Railroad tab says what this quarter and the next will bring")
	t.check(game.board.winter, "snow on the ground in a hard winter")
	world.event = {"kind": "fair", "good": "", "city": 0}
	t.check(game.event_text(world.event) == ["Fair in Philadelphia", "Passengers turn up in Philadelphia three times as fast"], "a fair names its town")
	world.events.append({"kind": "event", "event": world.event.duplicate()})
	game._handle_events()
	t.check(game._banners.any(func(b: Array) -> bool: return b[0] == "Fair in Philadelphia!"), "a banner announces an event as it starts")
	game._banners.clear()
	if game._banner != null:
		game._banner_left = 0.0
	game._show_report({"year": 1830, "quarter": 1, "revenue": 0.0, "costs": 0.0, "profit": 0.0, "price": 10.0, "price_before": 10.0})
	game._queue_banner("Hard winter!", "test", 6.0, true)
	game._process(0.01)
	t.check(game._banner == null and game._banners.size() == 1, "an event's banner waits while the report card is up")
	game._report_left = 0.0
	game._process(0.01)
	t.check(game._banner != null and game._banners.is_empty(), "and shows once it closes")
	world.event = {"kind": "calm", "good": "", "city": -1}
	world.next_event = {"kind": "calm", "good": "", "city": -1}
	game._update_hud()
	t.check(not game.board.winter, "and the snow goes with the winter")
	game._update_info()
	t.check(game._info.text.begins_with("Drag from a town to one that wants"), "the hint says how to start, and that the goods matter")
	var key_names := []
	for label: Node in game._goal.get_parent().find_children("*", "Label", true, false):
		key_names.append(label.text)
	t.check(["Coal", "Iron", "Grain", "Cloth", "Fish"].all(func(n: String) -> bool: return n in key_names), "the goal panel has a key to the goods' colours")
	for i in world.cities.size():
		if world.city_open(i):
			var p: Vector2 = game.board.tile_to_pos(Vector2(world.city_cell(i)))
			t.check(Rect2(Vector2(0, Game.TOP_BAR), game.size - Vector2(0, Game.TOP_BAR + Game.BOTTOM_BAR)).has_point(p), "%s is on screen at the start" % world.cities[i].name)

	# Drag Philadelphia to Trenton: press on one, let go on the other.
	var philly: Vector2 = game.board.tile_to_pos(Vector2(world.city_cell(0)))
	var trenton: Vector2 = game.board.tile_to_pos(Vector2(world.city_cell(1)))
	game.board.press(philly)
	t.check(game.board.drag_from == 0, "pressing on a city starts a line")
	game.board.move_to(trenton)
	var plan: Dictionary = game.board.current_plan()
	t.check(plan.ok and plan.cost > 0.0, "dragging to another city shows the route and its cost")
	var cash: float = world.cash
	game.board.release(trenton)
	t.check(world.lines.size() == 1 and world.cash < cash, "letting go on it lays the track")
	t.check(game.board.selected_line == 0, "the new line is selected")
	t.check(game._loco_buttons.grasshopper.visible and not game._loco_buttons.grasshopper.disabled, "a locomotive can be bought for it")
	t.check(game._fortune.text == "Score 0", "a new railroad's score starts at 0")
	t.check(game._loco_buttons.pioneer.disabled and game._loco_buttons.pioneer.text.contains("1836"), "a later locomotive says when it comes")
	t.check(not game._loco_buttons.american.visible, "the bar offers two locomotives: the newest built and the next")
	var year_then: int = world.year
	world.year = 1841
	game._update_bottom()
	t.check(game._loco_buttons.american.visible and game._loco_buttons.ten_wheeler.visible and not game._loco_buttons.pioneer.visible and not game._loco_buttons.american.disabled and game._loco_buttons.ten_wheeler.disabled, "once the American is built: it, and the Ten-Wheeler to come")
	world.year = 1850
	game._update_bottom()
	t.check(game._loco_buttons.american.visible and game._loco_buttons.ten_wheeler.visible and not game._loco_buttons.ten_wheeler.disabled, "and once every one is built, the newest two")
	world.year = year_then
	game._update_bottom()
	game._loco_buttons.grasshopper.pressed.emit()
	t.check(world.trains.size() == 1 and world.trains[0].line == 0, "the button puts a train on the line")

	# The opportunity cards: a perk taken with its button, once a quarter.
	world.opportunities.append({"id": 900, "kind": "land_grant", "city": -1, "good": "", "need": 0, "have": 0, "reward": 0.0})
	world.opportunities.append({"id": 901, "kind": "engineers", "city": -1, "good": "", "need": 0, "have": 0, "reward": 0.0})
	world.perk_quarter = -1
	game._update_cards()
	var takes: Array = game._cards.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return b.text == "Take" and int(b.get_meta("card", 0)) == 900)
	t.check(takes.size() == 1 and not takes[0].disabled, "a perk card has a Take button")
	takes[0].pressed.emit()
	t.check(world.perks.land_grant and world.card_by_id(900).is_empty(), "Take gives the perk")
	game._update_cards()
	await t.get_tree().process_frame
	var labels: Array = game._cards.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.check(labels.any(func(w: String) -> bool: return w.begins_with("Ready for your next line: land grant")), "the column says the perk is waiting for the next line")
	var waiting_perk: Array = game._cards.find_children("*", "Button", true, false).filter(func(b: Button) -> bool: return int(b.get_meta("card", 0)) == 901)
	t.check(waiting_perk.size() == 1 and waiting_perk[0].disabled, "and other perks wait for next quarter")
	t.check(labels.has("Major lines"), "the major lines are listed")
	# The sidebar: tabs, and hiding it (the map widens; Info says when there's news).
	t.check(game._tab_buttons.cards.text == "Goals %d" % world.opportunities.size(), "the Goals tab counts the cards")
	game.set_tab("books")
	t.check(game._pages.books.visible and not game._pages.cards.visible and Game.side_tab == "books", "a tab shows its page")
	game.set_tab("railroad")
	var map_width: float = game.board._area.size.x
	game.toggle_side()
	t.check(Game.side_hidden and not game._side.visible and game.board._area.size.x > map_width, "the sidebar can be hidden, and the map widens")
	world.opportunities.append({"id": 903, "kind": "hotel", "city": 0, "good": "", "need": 0, "have": 0, "reward": 0.0})
	world.perk_quarter = -1
	game._update_hud()
	t.check(game._info_button.text == "Info: perk!" and not game._info_button.button_pressed, "hidden, Info lights up when a perk can be taken")
	world.opportunities = world.opportunities.filter(func(c: Dictionary) -> bool: return int(c.id) != 903)
	game.toggle_side()
	t.check(not Game.side_hidden and game._side.visible and game.right_width() > 0.0 and game._info_button.button_pressed, "and shown again")
	# The bottom bar: hidden, it comes back while a line or town is picked; notices float.
	var map_height: float = game.board._area.size.y
	game.board.select_line(-1)
	game.toggle_bar()
	t.check(Game.bar_hidden and not game._bottom.visible and game.board._area.size.y > map_height, "the bottom bar can be hidden, and the map grows")
	game.board.select_line(0)
	game._update_bottom()
	t.check(game._bottom.visible, "picking a line shows it (its Buy buttons)")
	game.board.select_line(-1)
	game._update_bottom()
	t.check(not game._bottom.visible, "and it goes again when nothing's picked")
	game._say("Track laid for $9,000.")
	game._process(0.0)
	t.check(game._toast.visible and game._toast_label.text == "Track laid for $9,000.", "with the bar hidden, notices float over the map")
	game._notice_left = 0.0
	game.toggle_bar()
	game._process(0.0)
	t.check(not Game.bar_hidden and game._bottom.visible and not game._toast.visible, "shown again, notices are back in the bar")
	# Tools with a line picked: the bar still hides (it lets go of the line).
	game.board.select_line(0)
	game._update_bottom()
	game.toggle_bar()
	t.check(Game.bar_hidden and not game._bottom.visible and game.board.selected_line == -1, "Tools hides the bar even with a line picked")
	game.toggle_bar()
	world.perks.land_grant = false
	world.opportunities = world.opportunities.filter(func(c: Dictionary) -> bool: return int(c.id) != 901)
	world.opportunities.append({"id": 902, "kind": "connect", "city": 2, "good": "", "need": 0, "have": 0, "reward": 20.0})
	world._claim(world.card_by_id(902))
	game._process(0.0)
	t.check(game._notice.begins_with("Bounty: +$20,000"), "winning a bounty is announced")
	game._notice_left = 0.0

	# Clicking a town: its trade, and a new industry from a row of goods.
	game.board.press(trenton)
	game.board.release(trenton)
	t.check(game.board.selected_city == 1 and game.board.selected_line == -1, "clicking a town picks it (and drops the line)")
	t.check(game._line_label.text.begins_with("Trenton makes iron") and game._line_label.text.contains("wants coal"), "the bottom bar says what it makes and wants")
	t.check(game._industry_button.visible and not game._loco_buttons.grasshopper.visible, "and offers a new industry instead of locomotives")
	world.cash += 100.0
	game._industry_button.pressed.emit()
	t.check(game._picker != null, "New industry shows the goods it could make")
	var fish: Button = null
	for b: Node in game._picker.find_children("*", "Button", true, false):
		if b.text == "Fish":
			fish = b
	t.check(fish != null and fish.tooltip_text.begins_with("Wanted in"), "each says where it's wanted")
	fish.pressed.emit()
	t.check(world.cities[1].industry == "fish" and game._picker == null and not game._industry_button.visible, "picking one builds it (and a town gets only one)")
	game._update_info()
	t.check(game._info.text.begins_with("Pick one of its lines (above) to buy trains") and game._info.text.contains("Crates go to towns that want them"), "a town with lines: the hint points at them, and says where crates go")
	var range_before := world.engine_range()
	game._engine_button.pressed.emit()
	t.check(world.engine_range() == range_before + 1, "the Engines button buys better engines")
	game.board.select_line(0)
	t.check(game.board.selected_city == -1 and game._loco_buttons.grasshopper.visible, "picking a line drops the town")

	# The outlook under the goal, and warnings before money trouble, not after.
	game._process(0.0)
	t.check(game._close.text.begins_with("After this quarter's bills") and game._close.get_theme_color("font_color") == Style.MUTED, "the goal panel shows the cash left after the quarter's bills")
	var saved_cash: float = world.cash
	world.cash = world.quarter_costs() - 5.0
	game._process(0.0)
	t.check(game._close.text.contains("bank will lend") and game._close.get_theme_color("font_color") == Style.GOLD, "short, with credit: it says the bank will cover it")
	world.bonds = world.bond_limit()
	game._process(0.0)
	t.check(game._close.text.contains("won't lend") and game._close.get_theme_color("font_color") == Style.BAD, "short, with no credit: it says so in red")
	t.check(game._notice.begins_with("Danger"), "and the moment it turns to danger, the game warns out loud")
	game._notice_left = 0.0
	world.cash = 500.0
	game._process(0.0)
	world.cash = world.quarter_costs() - 5.0
	game._process(0.0)
	t.check(game._notice_left <= 0.0, "hovering near the line, it warns only once a quarter")
	game.board.press(game.board.tile_to_pos(Vector2(world.city_cell(2))))
	game.board.move_to(philly)
	var line_cost: float = world.plan_line(2, 0).cost
	world.cash = line_cost + world.quarter_costs() * 0.5   # enough to build, not to run it
	game._say("Track laid for $9,000.")
	game._update_info()
	t.check(game._info.text.begins_with("Careful") and game._info.get_theme_color("font_color") == Style.BAD, "dragging a line you can't afford to run warns before you let go, even over another message")
	game.board.cancel()
	world.bonds = 0
	world.cash = saved_cash
	game._notice_left = 0.0

	# Right-click deselects; clicking the track picks the line again; a drag that goes
	# nowhere is dropped.
	game.board.cancel()
	t.check(game.board.selected_line == -1, "right-click deselects")
	t.check(game._loco_buttons.grasshopper.visible and game._loco_buttons.grasshopper.text.begins_with("Buy Grasshopper"), "the Buy train buttons stay in view")
	var trains_before := world.trains.size()
	game._loco_buttons.grasshopper.pressed.emit()
	t.check(world.trains.size() == trains_before and game._refusal.begins_with("Click a line's track first"), "with no line picked, buying a train says how to pick one")
	t.check(game._engine_button.text.begins_with("Longer hauls") and game._engine_button.tooltip_text.begins_with("Not a train"), "the range upgrade can't be mistaken for buying trains")
	var mid_cell: Vector2i = world.lines[0].path[world.lines[0].path.size() / 2]
	var on_track: Vector2 = game.board.tile_to_pos(Vector2(mid_cell))
	game.board.press(on_track)
	game.board.release(on_track)
	t.check(game.board.selected_line == 0, "clicking the track picks its line")
	game.board.cancel()
	var near_town: Vector2 = game.board.tile_to_pos(Vector2(world.lines[0].path[1]))
	game.board.press(near_town)
	game.board.release(near_town)
	t.check(game.board.selected_line == 0 and game.board.selected_city == -1 and game.board.drag_from == -1, "even right next to a town, clicking its track picks the line")
	game.board.press(philly)
	game.board.release(philly)
	t.check(game.board.selected_city == 0, "a click on the station itself picks the town")
	t.check(game._town_lines != null, "and lists the town's lines")
	var to_trenton: Button = null
	for b: Node in game._town_lines.find_children("*", "Button", true, false):
		if b.text.begins_with("To Trenton"):
			to_trenton = b
	t.check(to_trenton != null and to_trenton.text.contains("train"), "each with its trains")
	to_trenton.pressed.emit()
	t.check(game.board.selected_line == 0 and game.board.selected_city == -1 and game._loco_buttons.grasshopper.visible and game._town_lines == null, "picking one picks the line, ready to buy a train for it")
	game.board.cancel()
	game.board.press(philly)
	game.board.release(philly + Vector2(400, 300))
	t.check(world.lines.size() == 1 and game.board.drag_from == -1, "letting go away from any city builds nothing")
	game.board.press(philly)
	game.board.cancel()
	t.check(game.board.drag_from == -1, "right-click drops a drag")
	game.board.press(philly)
	var let_go := InputEventMouseButton.new()
	let_go.button_index = MOUSE_BUTTON_LEFT
	let_go.pressed = false
	let_go.position = Vector2(game.size.x / 2.0, game.size.y - 20.0)   # over the bottom bar
	game.board._input(let_go)
	t.check(game.board.drag_from == -1, "letting go over a panel still ends the drag")
	var locked := -1
	for i in world.cities.size():
		if not world.city_open(i):
			locked = i
			break
	var refusals := []
	game.board.refused.connect(func(r: String) -> void: refusals.append(r))
	game.board.press(game.board.tile_to_pos(Vector2(world.city_cell(locked))))
	t.check(game.board.drag_from == -1 and refusals.size() == 1 and refusals[0].contains("opens with"), "a city in a closed region says when it opens")

	# The view: scrolling zooms, dragging empty ground pans, a still click deselects.
	var zoom_before: float = game.board.zoom
	game.board.zoom_at(game.size / 2.0, 1.15)
	t.check(game.board.zoom > zoom_before, "scrolling zooms in")
	game.board.zoom_at(game.size / 2.0, 0.01)
	t.check(game.board.zoom == game.board.MIN_ZOOM, "zoom stops at its limits")
	# The Blender trains and stations.
	var Stock := preload("res://scripts/rolling_stock.gd")
	t.check(Stock.available(world.rules.locomotives) and Stock.station(0) != null, "there's Blender art for every locomotive, the coach, the wagon and the station")
	t.check([Stock.heading(Vector2(1, 0)), Stock.heading(Vector2(1, 1)), Stock.heading(Vector2(0, 1)), Stock.heading(Vector2(-1, 0)), Stock.heading(Vector2(0, -1))] == [0, 1, 2, 4, 6], "a direction on the board picks the sprite's heading")
	t.check(game.board._towns.any(func(item: Array) -> bool: return item[1] == "station"), "each town has a station house")
	await t.get_tree().process_frame
	t.check(not game.board._stock.is_empty() and game.board._sprite_keys.size() == 3 * world.trains.size(), "trains are drawn with the Blender sprites, three cars each")
	var label_out: float = game.board.label_scale()
	game.board.zoom_at(game.size / 2.0, 100.0)
	t.check(game.board.label_scale() == 1.0 and label_out < 1.0, "town labels are full size zoomed in and shrink with the map zoomed out (%.2f)" % label_out)
	game.board.zoom_at(game.size / 2.0, 0.01)

	# The money buttons.
	var bonds: int = world.bonds
	game._bond_button.pressed.emit()
	t.check(world.bonds == bonds + 1, "Borrow sells a bond")
	game._repay_button.pressed.emit()
	t.check(world.bonds == bonds, "Repay pays it back")
	var shares: int = world.shares
	game._share_button.pressed.emit()
	t.check(world.shares == shares + 1, "Sell share issues a share")

	# A quarter ends: the report card, and an autosave.
	world.quarter_time = float(world.rules.quarter_seconds) - 0.01
	game._process(0.2)
	t.check(game._report != null and world.history.size() == 1, "the quarter's report card shows")
	var report_words: Array = game._report.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.check(report_words.has("Freight") and report_words.has("Passengers"), "it splits freight from passengers")
	t.check(report_words.has("Bonuses"), "and shows the quarter's bonuses")
	t.check(saves.data.railroad.history.size() == 1, "the railroad autosaves each quarter")

	# A breakdown: click the train to fix it.
	world.trains[0].state = "moving"
	world._break_down()
	game._process(0.0)
	t.check(game._notice.contains("broke down"), "a breakdown is announced")
	var train_at: Vector2 = game.board.tile_to_pos(game.board.train_tile(0)) + Vector2(0, -game.board.half.y * 0.3)
	world.trains[0].broken = 0.5
	game.board.press(train_at + Vector2(6, 0))
	t.check(world.trains[0].broken == 0.0, "clicking the broken train fixes it")
	# A working train passing right over a broken one: the click still fixes the broken one.
	game.board.select_line(0)
	world.add_train(0, "grasshopper")
	world.trains[1].pos = world.trains[0].pos + 0.05
	world.trains[0].broken = 0.5
	game.board.press(game.board.tile_to_pos(game.board.train_tile(1)) + Vector2(0, -game.board.half.y * 0.3))
	t.check(world.trains[0].broken == 0.0, "a broken train wins the click over a working one")
	# Its badge (drawn above the towns' labels) can be clicked, even when a label hides
	# the train itself.
	world.trains[0].broken = 0.5
	game.board._layers.moving.queue_redraw()
	await t.get_tree().process_frame
	await t.get_tree().process_frame
	t.check(game.board._train_badges.has(0), "a broken train has a badge")
	game.board.press(game.board._train_badges[0])
	t.check(world.trains[0].broken == 0.0, "clicking its badge fixes it")

	# Speed and pause.
	game.set_speed(3)
	t.check(game.speed == 3 and game._speed_buttons[3].button_pressed, "the 3x button speeds the game up")
	game.toggle_speed_pause()
	t.check(game.speed == 0, "Space (or Pause) stops the clock")
	game.toggle_speed_pause()
	t.check(game.speed == 3, "and again carries on at the same speed")
	game.toggle_pause()
	t.check(game.phase == "paused" and game._overlay != null, "the menu pauses with its card")
	var time: float = world.quarter_time
	game._process(1.0)
	t.check(world.quarter_time == time, "nothing moves while paused")
	game.toggle_pause()
	t.check(game.phase == "playing" and game._overlay == null, "the menu again resumes")

	# A new text size rebuilds the HUD around the same railroad.
	var settings: Node = t.get_tree().root.get_node("Settings")
	settings.text_scale = 1.25
	game._rebuild_ui()
	await t.get_tree().process_frame
	t.check(game.world == world and game.board.selected_line == 0, "the rebuild keeps the railroad and the selection")
	t.check(game._cash.get_theme_font_size("font_size") > 26, "large text is larger")
	await t.get_tree().process_frame
	var top_buttons: Array = game._cash.get_parent().get_children().filter(func(c: Node) -> bool: return c is Button)
	t.check(top_buttons.size() >= 7 and top_buttons.all(func(b: Button) -> bool: return b.get_global_rect().end.x <= game.size.x + 0.5), "with large text, every top-bar button is still on screen (%s wide)" % str(game.size.x))
	settings.text_scale = 1.0
	game._rebuild_ui()

	# Bankruptcy: the card, the fortune recorded, and Try again from the checkpoint.
	world.bonds = world.bond_limit()
	world.cash = -50.0
	world.quarter_time = float(world.rules.quarter_seconds) - 0.01
	game._process(0.2)
	t.check(world.state == "bankrupt" and game.phase == "bankrupt", "running out of cash and credit is bankruptcy")
	t.check(saves.data.top.size() == 1 and saves.data.top[0].run == world.run_id, "the railroad's best fortune is recorded, once")
	t.check(game._fortune.text == "Score 0", "the shares of a bankrupt railroad are worth nothing: the score is 0 (and shown without a dollar sign)")
	var card_words: Array = game._overlay.find_children("*", "Label", true, false).map(func(l: Label) -> String: return l.text)
	t.check(card_words.has("Your shares are worthless now.") and card_words.any(func(w: String) -> bool: return w.begins_with("Your best score, ") and not "$" in w), "the card says the shares are gone and the best score is kept")
	t.check(int(saves.data.railroad.unlocked) == 1 and saves.data.railroad.lines.is_empty(), "the save goes back to the checkpoint, so Continue isn't a dead end")
	var again: Button = null
	for b: Node in game._overlay.find_children("*", "Button", true, false):
		if b.text.begins_with("Try again"):
			again = b
	t.check(again != null, "the bankruptcy card offers to try again")
	again.pressed.emit()
	await t.get_tree().process_frame
	t.check(game.world.state == "playing" and game.world.lines.is_empty() and game.phase == "playing", "trying again starts from the checkpoint")
	t.check(game.world.run_id == world.run_id, "it's the same railroad (so it's listed once however often it tries again)")
	game.queue_free()
	await t.get_tree().process_frame

	# --- the title, with a railroad in progress ---
	title = Title.new()
	t.add_child(title)
	await t.get_tree().process_frame
	t.check(title.continue_button != null, "with a railroad saved, the title offers Continue")
	chosen.clear()
	title.chosen.connect(func(a: String) -> void: chosen.append(a))
	title.new_button.pressed.emit()
	t.check(chosen.is_empty() and title.new_button.text.begins_with("Yes"), "New railroad asks first when one would be replaced")
	title.new_button.pressed.emit()
	t.check(chosen == ["new"], "and starts one when asked again")
	title.queue_free()

	# Main: Continue resumes the saved railroad.
	var main: Node = Main.new()
	t.add_child(main)
	await t.get_tree().process_frame
	saves.data.railroad.cash = 4321.0
	main._on_title_choice("continue")
	await t.get_tree().process_frame
	t.check(main.screen is Game and is_equal_approx(main.screen.world.cash, 4321.0), "Continue loads the saved railroad")
	main.screen.toggle_pause()
	for b: Node in main.screen._overlay.find_children("*", "Button", true, false):
		if b.text.begins_with("Save and"):
			b.pressed.emit()
	await t.get_tree().process_frame
	t.check(main.screen is Title, "Save and go to the title goes to the title")
	main.queue_free()
	await t.get_tree().process_frame

	# Spring floods on screen: the notice, the badge on the bridge, and a click on it.
	var wet: Control = Game.new()
	t.add_child(wet)
	wet.start({}, 5)
	await t.get_tree().process_frame
	var ww: World = wet.world
	ww.build_line(ww.city_index("philadelphia"), ww.city_index("camden"))
	ww.add_train(0, "grasshopper")
	t.check(not ww.bridges(0).is_empty(), "Philadelphia to Camden crosses the Delaware")
	t.check(wet.event_text({"kind": "flood", "good": "", "city": -1})[0] == "Spring floods", "a flood's forecast")
	ww.next_event = {"kind": "flood", "good": "", "city": -1}
	ww._turn_event()
	wet._process(0.01)
	t.check(ww.washed_out(0) and wet._notice.contains("washed out the bridge between Philadelphia and Camden"), "a washed-out bridge is announced")
	wet._notice_left = 0.0
	wet.board.select_line(0)
	wet._update_info()
	t.check(wet._info.text.contains("rebuild it for"), "the washed-out line says how to get it running")
	var wet_cash: float = ww.cash
	wet.board.press(wet.board.washout_badge(0))
	t.check(not ww.washed_out(0) and ww.cash < wet_cash, "a click on the bridge's badge rebuilds it")
	wet.queue_free()
	await t.get_tree().process_frame

	t.check(Main.parse_args(PackedStringArray(["--demo-play=60", "--demo-screen=report", "--demo-play=x", "--other"])) == {"play": "60", "screen": "report"}, "demo arguments parse; bad ones are ignored")
	_clean()
	saves.path = real_path
	saves.load_saves()


func _clean() -> void:
	for suffix in ["", ".bak", ".tmp", ".damaged"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH + suffix))
