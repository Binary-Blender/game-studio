extends Control
## The railroad, being played: the HUD (cash, the date and the quarter's progress, share
## price, score, speed, and the Info and Tools buttons that show or hide the sidebar and
## the bottom bar), the sidebar at the right with three tabs (Railroad: the next region's
## goal, the cash after the bills, the events now and next, the goods' key; Goals: goals,
## perks to take, major lines; Books: the last report and recent quarters), the bottom bar (the selected line and its locomotives, or the selected town's trade and
## a new industry; engines, bonds and shares), the quarterly report card, and the pause,
## region-opened and bankruptcy cards. Rules are in scripts/rail/world.gd and the map is
## drawn by scripts/board.gd; this screen connects them and tells the player what's
## happening.

## "title": back to the title screen.
signal finished(action: String)

const World := preload("res://scripts/rail/world.gd")
const Board := preload("res://scripts/board.gd")
const Bot := preload("res://scripts/rail/bot.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const TOP_BAR := 64.0
const BOTTOM_BAR := 92.0
const SPEEDS := [0, 1, 2, 3]
const REPORT_SECONDS := 9.0
## The sidebar's width (the map fits beside it, or takes the full width while it's hidden).
const SIDE_W := 300.0
const TABS := ["railroad", "cards", "books"]

var world: World
var board: Board
## 0 is paused; 1-3 times normal.
var speed := 1
## "playing", "paused" (the pause card) or "bankrupt"
var phase := "playing"

var _cash: Label
var _date: Label
var _quarter_bar: ProgressBar
var _price: Label
var _fortune: Label
var _goal: Label
## Under the goal: the cash expected once the quarter's bills are paid, coloured by
## world.outlook(), so trouble shows before the books close.
var _close: Label
## This quarter's event and the next one's (the forecast), under the goal.
var _forecast: Label
## The quarter ("year|quarter") the danger warning was last given in: once a quarter.
var _warned := ""
var _info: Label
var _line_label: Label
var _speed_buttons := {}
var _loco_buttons := {}
var _bond_button: Button
var _repay_button: Button
var _share_button: Button
var _engine_button: Button
var _industry_button: Button
## The row of goods to choose from for a new industry (above the bottom bar), or null.
var _picker: Control
## The opportunity cards' column, and what it last showed (rebuilt when that changes).
var _cards: VBoxContainer
var _cards_key := ""
## Whether the sidebar and the bottom bar are hidden, and the sidebar's tab: they last the
## session (static: a new or reloaded railroad keeps them).
static var side_hidden := false
static var bar_hidden := false
static var side_tab := "railroad"
var _side: Control
var _pages := {}                # tab -> its page (a VBoxContainer)
var _tab_buttons := {}
var _info_button: Button
var _tools_button: Button
var _side_key := ""
var _books: VBoxContainer
var _books_key := ""
var _bottom: Control
var _toast: Control
var _toast_label: Label
var _goal_detail: Label
## The picked town's lines, as buttons above the bottom bar (or null), and what it shows.
var _town_lines: Control
var _town_lines_key := ""
var _report: Control
var _report_left := 0.0
var _banner: Control
var _banner_left := 0.0
var _banners: Array = []        # [title, text, seconds, after_report] waiting their turn
var _overlay: Control
var _audio: Node
var _saves: Node
var _seen_events := 0
var _refusal := ""
var _refusal_left := 0.0
var _notice := ""
var _notice_left := 0.0
## --demo-screen=live: the bot keeps playing in real time (for --demo-bench).
var _live_bot: Bot
var _speed_before_pause := 1
## How long the rules (and a live demo's bot) took in the last frame, in microseconds (for --bench).
var sim_usec := 0


func _ready() -> void:
	# A screen's parent is a plain Node, so anchors would give it no size: set it, and
	# again whenever the window changes shape.
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_on_resize)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Style.theme()
	_audio = get_tree().root.get_node("Audio")
	_saves = get_tree().root.get_node("Saves")


## Starts a railroad: a new one, or one from a save (`saved`, a World.to_dict()).
func start(saved: Dictionary = {}, seed_value: int = 0) -> void:
	world = World.new()
	_warned = ""
	if saved.is_empty():
		world.setup(DB.map(), DB.rules(), seed_value if seed_value != 0 else randi())
		world.run_id = "%08x%08x" % [randi(), int(Time.get_unix_time_from_system()) & 0xffffffff]
	else:
		world.from_dict(saved, DB.map(), DB.rules())
	_seen_events = world.events.size()
	_build()
	if saved.is_empty():
		_saves.save_railroad(world, true)
		_show_banner("Iron East", str(world.map.regions[0].intro), 7.0)


func _build() -> void:
	for child in get_children():
		child.queue_free()
	_town_lines = null
	_town_lines_key = ""
	_picker = null
	_cards = null
	_goal_detail = null
	_side = null
	_pages = {}
	_tab_buttons = {}
	_side_key = ""
	_books = null
	_books_key = ""
	_cards_key = ""
	var table := ColorRect.new()
	table.color = Style.TABLE
	table.set_anchors_preset(PRESET_FULL_RECT)
	table.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(table)
	board = Board.new()
	board.world = world
	add_child(board)
	board.acted.connect(_on_board_acted)
	board.refused.connect(_on_refused)
	board.line_selected.connect(func(_i: int) -> void: _update_bottom())
	board.city_selected.connect(func(_i: int) -> void:
		_close_picker()
		_update_bottom())
	_fit_board()
	board.frame_open_cities()
	_build_top_bar()
	_build_side()
	_build_bottom_bar()
	_build_toast()
	_update_hud()
	_update_bottom()


func _on_resize() -> void:
	size = get_viewport_rect().size
	if board != null:
		_fit_board()
	_place_side()


func _fit_board() -> void:
	board.fit(Rect2(0, TOP_BAR, size.x - right_width(), size.y - TOP_BAR - bottom_height()))


## How much of the right edge the sidebar takes (none while it's hidden).
func right_width() -> float:
	return 0.0 if side_hidden else SIDE_W + 12.0


## How much of the bottom the bar takes (none while it's hidden: picking a line or a town
## shows it over the map, without moving the map).
func bottom_height() -> float:
	return 0.0 if bar_hidden else BOTTOM_BAR


# --- the HUD --------------------------------------------------------------------------------

func _build_top_bar() -> void:
	var bar := Style.panel(Color(Style.PANEL, 0.94), 0, 10)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	bar.custom_minimum_size = Vector2(0, TOP_BAR)
	add_child(bar)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	_cash = Style.label("", 26, Style.GOOD, true)
	_cash.tooltip_text = "The railroad's cash. If it's below zero when a quarter ends and the bank won't lend more, the railroad is bankrupt."
	_cash.mouse_filter = MOUSE_FILTER_PASS
	row.add_child(_cash)
	var when := VBoxContainer.new()
	when.add_theme_constant_override("separation", 2)
	row.add_child(when)
	_date = Style.label("", 20, Style.TEXT, true)
	when.add_child(_date)
	_quarter_bar = ProgressBar.new()
	_quarter_bar.show_percentage = false
	_quarter_bar.custom_minimum_size = Vector2(130, 8)
	_quarter_bar.max_value = float(world.rules.quarter_seconds)
	_quarter_bar.add_theme_stylebox_override("background", Style.box(Style.PANEL_LIGHT, 4, Color.TRANSPARENT, 0, 0))
	_quarter_bar.add_theme_stylebox_override("fill", Style.box(Style.GOLD, 4, Color.TRANSPARENT, 0, 0))
	_quarter_bar.tooltip_text = "Time until the quarter's books close"
	when.add_child(_quarter_bar)
	_fortune = Style.label("", 20, Style.GOLD, true)
	_fortune.tooltip_text = "Your score: how much your shares have gained since the railroad began, at today's share price. It isn't money to spend. Your best is kept on the title screen; if the railroad goes bankrupt, your shares are worthless."
	_fortune.mouse_filter = MOUSE_FILTER_PASS
	row.add_child(_fortune)
	var spacer := Control.new()
	spacer.size_flags_horizontal = SIZE_EXPAND_FILL
	spacer.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(spacer)
	_info_button = Style.button("Info", Vector2(64, 44), 18)
	_info_button.toggle_mode = true
	_info_button.tooltip_text = "Show or hide the sidebar: the goal, events, cards and books"
	_info_button.pressed.connect(toggle_side)
	row.add_child(_info_button)
	_tools_button = Style.button("Tools", Vector2(64, 44), 18)
	_tools_button.toggle_mode = true
	_tools_button.tooltip_text = "Show or hide the bottom bar (it still shows when you pick a line or a town)"
	_tools_button.pressed.connect(toggle_bar)
	row.add_child(_tools_button)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(6, 0)
	row.add_child(gap)
	for s: int in SPEEDS:
		var b := Style.button("Pause" if s == 0 else "%dx" % s, Vector2(58 if s > 0 else 84, 44), 18)
		b.toggle_mode = true
		b.set_meta("shortcut", "pause" if s == 0 else "speed_%d" % s)
		b.tooltip_text = "Pause (Space)" if s == 0 else "%dx speed (%d)" % [s, s]
		b.pressed.connect(set_speed.bind(s))
		row.add_child(b)
		_speed_buttons[s] = b
	var menu := Style.button("Menu", Vector2(84, 44), 18)
	menu.set_meta("shortcut", "back")
	menu.tooltip_text = "Pause, settings, and saving (Esc)"
	menu.pressed.connect(toggle_pause)
	row.add_child(menu)
	_label_speed()


## The sidebar: a row of tabs over a scrolling page.
func _build_side() -> void:
	var panel := Style.panel(Color(Style.PANEL, 0.96), 12, 10)
	add_child(panel)
	_side = panel
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 4)
	column.add_child(tabs)
	var group := ButtonGroup.new()
	for tab: String in TABS:
		var b := Style.button({"railroad": "Status", "cards": "Goals", "books": "Books"}[tab], Vector2(0, 40), 16)
		b.toggle_mode = true
		b.button_group = group
		b.clip_text = true
		b.size_flags_horizontal = SIZE_EXPAND_FILL
		b.pressed.connect(set_tab.bind(tab))
		tabs.add_child(b)
		_tab_buttons[tab] = b
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = SIZE_EXPAND_FILL
	column.add_child(scroll)
	var pages := VBoxContainer.new()
	pages.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(pages)
	for tab: String in TABS:
		var page := VBoxContainer.new()
		page.size_flags_horizontal = SIZE_EXPAND_FILL
		page.add_theme_constant_override("separation", 8 if tab == "cards" else 4)
		pages.add_child(page)
		_pages[tab] = page
	_build_railroad_page(_pages.railroad)
	_cards = _pages.cards
	_books = _pages.books
	set_tab(side_tab)
	_place_side()
	_update_cards()


## The Railroad tab: the next region's goal, the cash after the bills, the events now and
## next, and the goods' colours (its tab says "Status").
func _build_railroad_page(page: VBoxContainer) -> void:
	page.add_child(_heading("Next region"))
	_goal = _wrapped("", 18, Style.TEXT, true)
	_goal.mouse_filter = MOUSE_FILTER_PASS
	page.add_child(_goal)
	_goal_detail = _wrapped("", 16, Style.MUTED)
	page.add_child(_goal_detail)
	page.add_child(_heading("Cash"))
	_close = _wrapped("", 16)
	_close.mouse_filter = MOUSE_FILTER_PASS
	page.add_child(_close)
	page.add_child(_heading("Shares"))
	# (In the sidebar, not the top bar: with large text the top bar had no room for it.)
	_price = _wrapped("", 16)
	_price.tooltip_text = "Your railroad's share price. It follows the company's cash, debts, track and trains, and above all its profit over the last year."
	_price.mouse_filter = MOUSE_FILTER_PASS
	page.add_child(_price)
	page.add_child(_heading("Events"))
	_forecast = _wrapped("", 16)
	_forecast.mouse_filter = MOUSE_FILTER_PASS
	_forecast.tooltip_text = "Each quarter's event is announced a quarter ahead, so you can get ready."
	page.add_child(_forecast)
	page.add_child(_heading("Goods"))
	# The key: each good's colour, as its crates show on platforms, wagons and labels.
	var key := HFlowContainer.new()
	key.add_theme_constant_override("h_separation", 12)
	key.add_theme_constant_override("v_separation", 4)
	page.add_child(key)
	for g: Dictionary in world.rules.goods:
		var item := HBoxContainer.new()
		item.add_theme_constant_override("separation", 5)
		var swatch := ColorRect.new()
		swatch.color = Color(str(g.colour))
		swatch.custom_minimum_size = Vector2(Style.px(14), Style.px(14))
		swatch.size_flags_vertical = SIZE_SHRINK_CENTER
		item.add_child(swatch)
		item.add_child(Style.label(g.name, 16, Style.MUTED))
		key.add_child(item)
	page.add_child(_wrapped("On a town's label, under its name: a filled crate and a count for what it makes, an outline for what it wants, a figure for passengers waiting (gold when crowded).", 15, Style.MUTED))


## A section heading in the sidebar.
func _heading(text: String) -> Label:
	var label := Style.label(text, 16, Style.ACCENT, true)
	label.custom_minimum_size = Vector2(0, Style.px(26))
	label.vertical_alignment = VERTICAL_ALIGNMENT_BOTTOM
	return label


## A label that wraps to the sidebar's width.
func _wrapped(text: String, font_size: int, colour := Style.TEXT, bold := false) -> Label:
	var label := Style.label(text, font_size, colour, bold)
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.custom_minimum_size = Vector2(SIDE_W - 48.0, 0)
	return label


## Shows one of the sidebar's tabs.
func set_tab(tab: String) -> void:
	side_tab = tab if tab in TABS else "railroad"
	for name: String in _pages:
		_pages[name].visible = name == side_tab
		_tab_buttons[name].set_pressed_no_signal(name == side_tab)
	if side_tab == "books":
		_update_books()


## Shows or hides the sidebar (the map widens to fill the space).
func toggle_side() -> void:
	side_hidden = not side_hidden
	_place_side()
	_fit_board()
	_label_side()


## Shows or hides the bottom bar (picking a line or a town still shows it).
func toggle_bar() -> void:
	bar_hidden = not bar_hidden
	if bar_hidden:
		# A picked line or town keeps the bar up: let go of it, so the bar does hide.
		board.select_line(-1)
		board.select_city(-1)
	_place_side()
	_fit_board()
	_update_bottom()
	_label_side()


func _place_side() -> void:
	if _side == null:
		return
	_side.visible = not side_hidden
	_side.position = Vector2(size.x - SIDE_W - 8.0, TOP_BAR + 8.0)
	_side.size = Vector2(SIDE_W, size.y - TOP_BAR - bottom_height() - 16.0)


## The Goals tab's count (gold when a perk can be taken), and the Info and Tools buttons:
## Info lights up while the sidebar is hidden and there's a perk to take or the bills
## look like trouble.
func _label_side() -> void:
	if _side == null:
		return
	var perk := world.perk_ready() and world.opportunities.any(func(c: Dictionary) -> bool: return world.is_perk(c))
	var outlook := world.outlook() if world.state == "playing" else "ok"
	var key := "%s|%s|%s|%s|%d" % [side_hidden, bar_hidden, perk, outlook, world.opportunities.size()]
	if key == _side_key:
		return
	_side_key = key
	var cards: Button = _tab_buttons.cards
	cards.text = "Goals %d" % world.opportunities.size()
	if perk:
		cards.add_theme_color_override("font_color", Style.GOLD)
	else:
		cards.remove_theme_color_override("font_color")
	_info_button.set_pressed_no_signal(not side_hidden)
	_tools_button.set_pressed_no_signal(not bar_hidden)
	_info_button.text = "Info"
	_info_button.remove_theme_color_override("font_color")
	if side_hidden and outlook == "danger":
		_info_button.text = "Info: cash!"
		_info_button.add_theme_color_override("font_color", Style.BAD)
	elif side_hidden and perk:
		_info_button.text = "Info: perk!"
		_info_button.add_theme_color_override("font_color", Style.GOLD)


## The Books tab: the last quarter's report and the quarters before it.
func _update_books() -> void:
	if _books == null:
		return
	var key := "%d|%s" % [world.history.size(), world.state]
	if key == _books_key:
		return
	_books_key = key
	for child in _books.get_children():
		child.queue_free()
	if world.history.is_empty():
		_books.add_child(_wrapped("The first report comes when this quarter's books close.", 16, Style.MUTED))
		return
	var last: Dictionary = world.history[-1]
	_books.add_child(_heading("%d  Q%d" % [int(last.year), int(last.quarter)]))
	_report_rows(_books, last, 16, 110.0)
	_books.add_child(_heading("Recent quarters"))
	var recent: Array = world.history.slice(maxi(0, world.history.size() - 8))
	recent.reverse()   # newest first
	for report: Dictionary in recent:
		var profit := float(report.profit)
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var when := Style.label("%d  Q%d" % [int(report.year), int(report.quarter)], 16, Style.MUTED)
		when.custom_minimum_size = Vector2(110, 0)
		line.add_child(when)
		line.add_child(Style.label(money(profit), 16, Style.GOOD if profit > 0.0 else Style.BAD, true))
		_books.add_child(line)


## A floating message over the map for notices and refusals while the bottom bar (where
## they usually show) is hidden.
func _build_toast() -> void:
	_toast = Style.panel(Color(Style.PANEL, 0.94), 10, 10)
	_toast.mouse_filter = MOUSE_FILTER_IGNORE
	_toast_label = Style.label("", 18)
	_toast.add_child(_toast_label)
	_toast.visible = false
	add_child(_toast)


func _update_toast() -> void:
	if _toast == null:
		return
	var show := not _bottom.visible and (_refusal_left > 0.0 or _notice_left > 0.0 or board.drag_from >= 0)
	_toast.visible = show
	if not show:
		return
	if _toast_label.text != _info.text:
		_toast_label.text = _info.text
		_toast.reset_size()
	_toast_label.add_theme_color_override("font_color", _info.get_theme_color("font_color"))
	_toast.position = Vector2(maxf(8.0, (size.x - right_width() - _toast.size.x) / 2.0), size.y - _toast.size.y - 16.0)


func _build_bottom_bar() -> void:
	var bar := Style.panel(Color(Style.PANEL, 0.94), 0, 10)
	bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	bar.offset_top = -BOTTOM_BAR
	add_child(bar)
	_bottom = bar
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	bar.add_child(row)
	var words := VBoxContainer.new()
	words.size_flags_horizontal = SIZE_EXPAND_FILL
	words.add_theme_constant_override("separation", 0)
	row.add_child(words)
	_line_label = Style.label("", 20, Style.TEXT, true)
	_line_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_line_label)
	_info = Style.label("", 18, Style.MUTED)
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info.max_lines_visible = 2
	_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	words.add_child(_info)
	for loco: Dictionary in world.rules.locomotives:
		var b := Style.button("", Vector2(150, 64), 18)
		b.pressed.connect(buy_train.bind(loco.id))
		row.add_child(b)
		_loco_buttons[loco.id] = b
	_industry_button = Style.button("", Vector2(150, 64), 18)
	_industry_button.pressed.connect(func() -> void: _show_picker(board.selected_city))
	row.add_child(_industry_button)
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(8, 0)
	row.add_child(gap)
	_engine_button = Style.button("", Vector2(132, 64), 18)
	_engine_button.pressed.connect(upgrade_engines)
	row.add_child(_engine_button)
	_bond_button = Style.button("Borrow", Vector2(118, 64), 18)
	_bond_button.pressed.connect(_finance.bind("borrow"))
	row.add_child(_bond_button)
	_repay_button = Style.button("Repay", Vector2(108, 64), 18)
	_repay_button.pressed.connect(_finance.bind("repay"))
	row.add_child(_repay_button)
	_share_button = Style.button("Sell share", Vector2(128, 64), 18)
	_share_button.pressed.connect(_finance.bind("share"))
	row.add_child(_share_button)


## The score: what the player's shares have gained since the railroad began (fortune(),
## in $1,000s, less what they were worth at the start), so it starts at 0. Plain points,
## never dollars: it isn't money the player can spend.
static func score_text(fortune: float) -> String:
	var start: Dictionary = DB.rules().start
	var at_start := float(start.player_shares) * float(start.price)
	return Style.thousands(maxi(0, roundi((fortune - at_start) * 1000.0)))


static func money(thousands: float) -> String:
	var dollars := roundi(thousands * 1000.0)
	return ("-$" if dollars < 0 else "$") + Style.thousands(absi(dollars))


func _update_hud() -> void:
	_cash.text = money(world.cash)
	_cash.add_theme_color_override("font_color", Style.GOOD if world.cash >= 0.0 else Style.BAD)
	_date.text = "%d  Q%d" % [world.year, world.quarter]
	_quarter_bar.value = world.quarter_time
	var change := ""
	if not world.history.is_empty():
		var before := float(world.history[-1].price_before)
		if before > 0.0:
			var pct := roundi((world.price / before - 1.0) * 100.0)
			change = " (%s%d%% this quarter)" % ["+" if pct >= 0 else "", pct]
	_price.text = "Share price %s%s\nYou own %d of %d shares (%d%%)" % [_price_text(world.price), change, world.player_shares, world.shares, roundi(world.stake() * 100.0)]
	_fortune.text = "Score %s" % score_text(world.fortune())
	var g := world.goal()
	if g.get("has_next", false):
		_goal.text = "Open %s: %d of %d quarters" % [g.name, mini(g.streak, g.need_streak), g.need_streak]
		_goal_detail.text = "A profit of %s or more a quarter, %d in a row. Last quarter: %s" % [money(g.need_profit), g.need_streak, money(g.last_profit)]
		_goal.tooltip_text = "To open %s, make a profit of at least %s a quarter, %d quarters in a row (bonuses don't count)." % [g.name, money(g.need_profit), g.need_streak]
	else:
		_goal.text = "Every region is open"
		_goal_detail.text = "Grow your score!"
	_update_outlook()
	_update_forecast()
	_label_side()
	if side_tab == "books":
		_update_books()


## This quarter's event and the forecast for the next, in the goal panel.
func _update_forecast() -> void:
	_forecast.text = forecast_text()
	_forecast.add_theme_color_override("font_color", Style.MUTED if world.event.kind == "calm" and world.next_event.kind == "calm" else Style.GOLD)
	board.set_winter(world.event.kind == "winter")


## "This quarter: ...\nNext quarter: ...", each event with what it does.
func forecast_text() -> String:
	var parts := PackedStringArray()
	for pair: Array in [["This quarter", world.event], ["Next quarter", world.next_event]]:
		var words := event_text(pair[1])
		parts.append("%s: %s%s" % [pair[0], words[0], "" if pair[1].kind == "calm" else " (%s)" % _lower_first(words[1])])
	return "\n".join(parts)


## An event's name and what it does: [title, text].
func event_text(e: Dictionary) -> Array:
	var info := world.event_info(str(e.kind))
	var good: String = str(world.good_info(str(e.get("good", ""))).get("name", ""))
	match str(e.kind):
		"winter":
			return ["Hard winter", "Trains run %d%% slower and break down %s as often" % [roundi((1.0 - float(info.speed)) * 100.0), _times(float(info.breakdowns))]]
		"panic":
			return ["Bank panic", "The share price falls %d%% and bond interest is %s as high" % [roundi((1.0 - float(info.price)) * 100.0), _times(float(info.interest))]]
		"strike":
			return ["Firemen's strike", "Trains cost %d%% more to run" % roundi((float(info.running) - 1.0) * 100.0)]
		"boom":
			return ["%s in demand" % good, "%s crates pay %s as much" % [good, _times(float(info.pay))]]
		"harvest":
			return ["Plenty of %s" % good.to_lower(), "Towns refill their %s %s as fast" % [good.to_lower(), _times(float(info.refill))]]
		"fair":
			var town: String = world.cities[int(e.city)].name if int(e.city) >= 0 else ""
			return ["Fair in %s" % town, "Passengers turn up in %s %s as fast" % [town, _times(float(info.passengers))]]
		"flood":
			return ["Spring floods", "Your busiest line across water loses its bridge, and its trains stop until you rebuild it"]
	return ["Calm", "Nothing out of the ordinary"]


## An event's words for its banner, as it starts.
func banner_text(e: Dictionary) -> String:
	var words := event_text(e)
	if str(e.kind) == "flood":
		return "%s." % words[1]   # it happens now, not over the quarter
	return "%s this quarter." % words[1]


static func _lower_first(text: String) -> String:
	return text.left(1).to_lower() + text.substr(1)


static func _upper_first(text: String) -> String:
	return text.left(1).to_upper() + text.substr(1)


static func _times(factor: float) -> String:
	match roundi(factor * 10.0):
		20:
			return "twice"
		30:
			return "three times"
	return "%sx" % str(snappedf(factor, 0.01))


## The cash expected at the quarter's end, and a warning the moment it turns to danger.
func _update_outlook() -> void:
	_close.visible = world.state == "playing"
	if not _close.visible:
		return
	var outlook := world.outlook()
	var text := "After this quarter's bills: about %s" % money(world.cash_at_close())
	match outlook:
		"ok":
			_close.add_theme_color_override("font_color", Style.MUTED)
		"borrow":
			text += ". Short, but the bank will lend to cover it."
			_close.add_theme_color_override("font_color", Style.GOLD)
		"danger":
			text += ". Short, and the bank won't lend more! Sell a share."
			_close.add_theme_color_override("font_color", Style.BAD)
	_close.text = text
	_close.tooltip_text = "Today's cash, plus fares for the rest of the quarter at last quarter's pace, minus the bills: running the trains, track upkeep and bond interest."
	var now := "%d|%d" % [world.year, world.quarter]
	if outlook == "danger" and _warned != now:
		_warned = now
		_say("Danger: at this rate the railroad can't pay its bills this quarter. Sell a share, or stop spending.", 6.0)
		_audio.play("error")


## A share's price (in $1,000s like all money).
static func _price_text(price: float) -> String:
	return money(price)


## The two locomotives the bottom bar offers: the newest built and the next to come (or,
## once every one is built, the newest two), so the bar never grows with the roster.
func _offered_locos() -> Array:
	var all: Array = world.rules.locomotives
	var next := all.size()
	for i in all.size():
		if int(all[i].year) > world.year:
			next = i
			break
	var first := clampi(next - 1, 0, maxi(0, all.size() - 2))
	return all.slice(first, first + 2).map(func(loco: Dictionary) -> String: return str(loco.id))


## The bottom bar: the selected line and its locomotives, the money buttons, and a hint.
func _update_bottom() -> void:
	var line := board.selected_line
	var town := board.selected_city
	if town >= 0 and town < world.cities.size():
		_line_label.text = trade_text(town)
	elif line >= 0 and line < world.lines.size():
		var l: Dictionary = world.lines[line]
		var count := 0
		var earned := 0.0
		for train: Dictionary in world.trains:
			if int(train.line) == line:
				count += 1
				earned += float(train.earned)
		_line_label.text = "%s to %s: %d %s, earned %s" % [world.cities[l.a].name, world.cities[l.b].name, count, "train" if count == 1 else "trains", money(earned)]
	else:
		_line_label.text = "%d %s, %d %s" % [world.lines.size(), "line" if world.lines.size() == 1 else "lines", world.trains.size(), "train" if world.trains.size() == 1 else "trains"]
	var offered := _offered_locos()
	for id: String in _loco_buttons:
		var loco: Dictionary = world.locomotive(id)
		var b: Button = _loco_buttons[id]
		b.visible = town < 0 and id in offered   # always offered, except while a town's trade is showing
		var built := int(loco.year) <= world.year
		b.text = "Buy %s\n%s" % [loco.name, money(float(loco.cost)) if built else "from %d" % int(loco.year)]
		b.disabled = not built or world.state != "playing"
		b.tooltip_text = "%s: carries %d passengers and %d crates at %.1f tiles a second; costs %s a quarter to run" % [loco.name, int(loco.passengers), int(loco.crates), float(loco.speed), money(float(loco.running) * world.effect("running"))]
	_show_town_lines(town)
	var options: Array = world.industry_options(town) if town >= 0 else []
	_industry_button.visible = town >= 0 and not options.is_empty()
	_industry_button.text = "New industry\n%s" % money(float(world.rules.industry.cost))
	_industry_button.disabled = world.state != "playing"
	_industry_button.tooltip_text = "Start a works here: the town makes a new good from now on (%d crates to start, %d more a quarter). One per town." % [int(world.rules.industry.stock), int(world.rules.industry.refill)]
	var next := world.next_engine()
	if next.is_empty():
		_engine_button.text = "Longer hauls\nthe longest"
		_engine_button.disabled = true
		_engine_button.tooltip_text = "Crates already ride as far as they can: up to %d lines." % world.engine_range()
	else:
		_engine_button.text = "Longer hauls\n%s" % money(float(next.cost))
		_engine_button.disabled = world.state != "playing"
		_engine_button.tooltip_text = "Not a train: lets crates ride up to %d lines instead of %d, changing trains where lines meet, to reach buyers farther away. Farther pays more." % [int(next.range), world.engine_range()]
	var bond := float(world.rules.bonds.size)
	_bond_button.text = "Borrow\n%s" % money(bond)
	_bond_button.disabled = world.bonds >= world.bond_limit() or world.state != "playing"
	_bond_button.tooltip_text = "Sell a bond: %s now, %d%% a year interest until you repay it%s. Bonds: %d of %d." % [money(bond), roundi(float(world.rules.bonds.interest) * 100.0), " (%s as high this quarter: a bank panic)" % _times(world.effect("interest")) if world.effect("interest") != 1.0 else "", world.bonds, world.bond_limit()]
	_repay_button.text = "Repay\n%s" % money(bond)
	_repay_button.disabled = world.bonds <= 0 or world.cash < bond
	_repay_button.tooltip_text = "Pay back a bond (%d owed)" % world.bonds
	var raise := world.price * float(world.rules.shares.issue_discount)
	_share_button.text = "Sell share\n%s" % money(raise)
	_share_button.disabled = world.shares >= int(world.rules.shares.limit) or world.state != "playing"
	_share_button.tooltip_text = "Issue a new share: cash for the railroad, but your own stake shrinks (you own %d of %d shares, %d%%)" % [world.player_shares, world.shares, roundi(world.stake() * 100.0)]
	_bottom.visible = not bar_hidden or line >= 0 or town >= 0


func _update_info() -> void:
	if _refusal_left > 0.0:
		_info.text = _refusal
		_info.add_theme_color_override("font_color", Style.BAD)
		return
	_info.add_theme_color_override("font_color", Style.MUTED)
	# While dragging, the line's hint and any money warning come before other messages.
	if board.drag_from >= 0:
		_info.text = "Let go on another city to lay track from %s. Right-click to cancel." % world.cities[board.drag_from].name
		var plan: Dictionary = board.current_plan()
		if plan.get("ok", false):
			match world.outlook(world.plan_spend(plan)):
				"borrow":
					_info.text = "This would leave too little for the quarter's bills: you'd have to borrow."
					_info.add_theme_color_override("font_color", Style.GOLD)
				"danger":
					_info.text = "Careful: this would leave too little for the quarter's bills, and the bank won't lend more. Bankruptcy!"
					_info.add_theme_color_override("font_color", Style.BAD)
		return
	if _notice_left > 0.0:
		_info.text = _notice
		_info.add_theme_color_override("font_color", Style.GOLD)
		return
	if board.selected_city >= 0:
		var reach := "Crates go to towns that want them (the outlines), up to %d %s away." % [world.engine_range(), "line" if world.engine_range() == 1 else "lines"]
		_info.text = ("Pick one of its lines (above) to buy trains. " if _town_lines != null else "Drag from here to a town that wants what it makes. ") + reach
	elif world.lines.is_empty():
		_info.text = "Drag from a town to one that wants what it makes (the crates under each name). Click a town for its trade."
	elif world.washed_out(board.selected_line):
		_info.text = "Its bridge is washed out and its trains have stopped: click the bridge (the gold badge) to rebuild it for %s." % money(float(world.lines[board.selected_line].washed))
		_info.add_theme_color_override("font_color", Style.BAD)
	elif board.selected_line >= 0:
		_info.text = "Buy a train for this line (the Buy buttons); it runs back and forth by itself. Right-click to deselect."
	elif world.trains.is_empty():
		_info.text = "Click a line's track, then Buy a train to run on it. Lines without trains earn nothing."
	else:
		_info.text = "Click track to pick a line. Drag the map to look around; scroll to zoom."


func _on_refused(reason: String) -> void:
	_refusal = reason
	_refusal_left = 2.5
	_audio.play("error")


func _say(text: String, seconds := 4.0) -> void:
	_notice = text
	_notice_left = seconds


## A town's trade in words: "Reading makes coal (4 crates) and iron (3); wants grain."
func trade_text(index: int) -> String:
	var city: Dictionary = world.cities[index]
	var made := PackedStringArray()
	for good: String in city.makes:
		made.append("%s (%d)" % [str(world.good_info(good).name).to_lower(), int(city.stock.get(good, 0.0))])
	var wanted := PackedStringArray()
	for good: String in city.wants:
		wanted.append(str(world.good_info(good).name).to_lower())
	var waiting: int = city.waiting.size()
	return "%s makes %s; wants %s%s" % [city.name, _list(made), _list(wanted), ("; %d changing trains" % waiting) if waiting > 0 else ""]


static func _list(items: PackedStringArray) -> String:
	if items.size() <= 1:
		return "".join(items)
	return ", ".join(items.slice(0, items.size() - 1)) + " and " + items[items.size() - 1]


# --- opportunity cards -------------------------------------------------------------------------

## Rebuilds the column when what it shows changes.
func _update_cards() -> void:
	if _cards == null:
		return
	var parts := PackedStringArray([str(world.unlocked), str(world.perk_ready()), str(world.majors_done), str(world.perks), world.state])
	for card: Dictionary in world.opportunities:
		parts.append("%d:%d" % [int(card.id), int(card.have)])
	var key := "|".join(parts)
	if key == _cards_key:
		return
	_cards_key = key
	_label_side()
	for child in _cards.get_children():
		child.queue_free()
	var held := PackedStringArray()
	if world.perks.land_grant:
		held.append("land grant")
	if world.perks.engineers:
		held.append("engineers")
	if not held.is_empty():
		var note := Style.label("Ready for your next line: %s" % " and ".join(held), 16, Style.GOOD, true)
		note.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_cards.add_child(note)
	for card: Dictionary in world.opportunities:
		_cards.add_child(_card_panel(card))
	var majors := _majors_panel()
	if majors != null:
		_cards.add_child(majors)


## A card's title and words: [title, text].
func card_text(card: Dictionary) -> Array:
	var town: String = world.cities[int(card.city)].name if int(card.city) >= 0 else ""
	var good: String = str(world.good_info(str(card.good)).get("name", "")).to_lower()
	match str(card.kind):
		"connect":
			return ["Bounty", "First line into %s" % town]
		"deliver":
			return ["Order", "Deliver %d %s to %s (%d of %d)" % [int(card.need), good, town, int(card.have), int(card.need)]]
		"variety":
			return ["Every good", "Deliver all five goods (%d of %d)" % [int(card.have), int(card.need)]]
		"land_grant":
			return ["Land grant", "Your next line's track on open land is free"]
		"engineers":
			return ["Engineers", "Your next line's bridges are half price"]
		"boom":
			return ["Boom in %s" % town, "%d more %s crates to ship, beyond a full stock" % [int(card.need), good]]
		"works":
			return ["Investors in %s" % town, "A free %s works: the town makes %s from now on" % [good, good]]
		"hotel":
			return ["Hotel in %s" % town, "+%s for every crate delivered to %s, for good" % [money(float(world.rules.opportunities.hotel)), town]]
	return [str(card.kind), ""]


func _card_panel(card: Dictionary) -> Control:
	var perk := world.is_perk(card)
	var panel := Style.panel(Style.PANEL_LIGHT, 12, 10)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var words := card_text(card)
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 8)
	column.add_child(top)
	var title := Style.label(words[0], 18, Style.ACCENT if perk else Style.GOLD, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.size_flags_horizontal = SIZE_EXPAND_FILL
	top.add_child(title)
	if not perk:
		top.add_child(Style.label("+%s" % money(float(card.reward)), 18, Style.GOOD, true))
	var body := Style.label(words[1], 16, Style.TEXT)
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	body.custom_minimum_size = Vector2(SIDE_W - 72.0, 0)
	column.add_child(body)
	if perk:
		var take := Style.button("Take", Vector2(0, 40), 16)
		take.set_meta("card", int(card.id))
		take.disabled = not world.perk_ready()
		take.tooltip_text = "Free. One perk a quarter." if world.perk_ready() else "One perk a quarter: you can take another after the books close."
		take.pressed.connect(take_card.bind(int(card.id)))
		column.add_child(take)
	return panel


## The major lines: each a pair of far-apart towns to join through your own lines.
func _majors_panel() -> Control:
	var majors: Array = world.map.get("major_lines", [])
	if majors.is_empty():
		return null
	var panel := Style.panel(Style.PANEL_LIGHT, 12, 10)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 4)
	panel.add_child(column)
	var heading := Style.label("Major lines", 18, Style.GOLD, true)
	column.add_child(heading)
	panel.tooltip_text = "Join each pair of towns through your own lines (any route) for a one-time bonus."
	var done := 0
	for i in majors.size():
		var a := world.city_index(str(majors[i].a))
		var b := world.city_index(str(majors[i].b))
		if a < 0 or b < 0:
			continue
		var text := "%s to %s" % [world.cities[a].name, world.cities[b].name]
		var colour := Style.TEXT
		if i in world.majors_done:
			done += 1
			continue
		elif not world.city_open(a) or not world.city_open(b):
			text += ": later"
			colour = Style.MUTED
		else:
			text += ": +%s" % money(float(majors[i].reward))
		var row := Style.label(text, 16, colour)
		row.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		row.custom_minimum_size = Vector2(SIDE_W - 72.0, 0)
		column.add_child(row)
	if done > 0:
		heading.text = "Major lines (%d of %d done)" % [done, majors.size()]
	return panel


func take_card(id: int) -> void:
	var result := world.take_card(id)
	if result != "taken":
		_on_refused(result)
	_update_bottom()
	_update_cards()


# --- actions ----------------------------------------------------------------------------------

func upgrade_engines() -> void:
	var result := world.upgrade_engines()
	if result != "upgraded":
		_on_refused(result)
	_update_bottom()


## The goods a new industry in `town` could make, as a row of buttons above the bottom bar.
func _show_picker(town: int) -> void:
	_close_picker()
	if town < 0:
		return
	var panel := Style.panel(Color(Style.PANEL, 0.97), 12, 12)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	column.add_child(Style.label("A new industry for %s: what should it make?" % world.cities[town].name, 18, Style.GOLD, true))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	column.add_child(row)
	for good: String in world.industry_options(town):
		var info := world.good_info(good)
		var b := Style.button(str(info.name), Vector2(110, 52), 18)
		var swatch := Image.create(Style.px(16), Style.px(16), false, Image.FORMAT_RGBA8)
		swatch.fill(Color(str(info.colour)))
		swatch.fill_rect(Rect2i(0, 0, swatch.get_width(), 1), Style.TEXT)   # a light rim, so dark coal shows
		swatch.fill_rect(Rect2i(0, swatch.get_height() - 1, swatch.get_width(), 1), Style.TEXT)
		swatch.fill_rect(Rect2i(0, 0, 1, swatch.get_height()), Style.TEXT)
		swatch.fill_rect(Rect2i(swatch.get_width() - 1, 0, 1, swatch.get_height()), Style.TEXT)
		b.icon = ImageTexture.create_from_image(swatch)
		var buyers := PackedStringArray()
		for i in world.cities.size():
			if world.city_open(i) and world.wants(i, good):
				buyers.append(world.cities[i].name)
		b.tooltip_text = "Wanted in %s" % (_list(buyers) if not buyers.is_empty() else "no open town yet")
		b.pressed.connect(build_industry.bind(town, good))
		row.add_child(b)
	var never := Style.button("Cancel", Vector2(100, 52), 18)
	never.pressed.connect(_close_picker)
	row.add_child(never)
	add_child(panel)
	panel.reset_size()
	panel.position = Vector2(size.x - panel.size.x - 12.0, size.y - BOTTOM_BAR - panel.size.y - 10.0)
	_picker = panel


## A picked town's lines, each a button that picks it (then its Buy buttons show): a town
## is where players look for its lines. Rebuilt only when what it shows changes.
func _show_town_lines(town: int) -> void:
	var mine := []
	if town >= 0 and world.state == "playing":
		for i in world.lines.size():
			if int(world.lines[i].a) == town or int(world.lines[i].b) == town:
				mine.append(i)
	var key := "%d|%d|%d|%d" % [town, world.lines.size(), world.trains.size(), int(size.y)]
	if key == _town_lines_key and (_town_lines != null) == not mine.is_empty():
		return
	_town_lines_key = key
	if _town_lines != null:
		_town_lines.queue_free()
		_town_lines = null
	if mine.is_empty():
		return
	var panel := Style.panel(Color(Style.PANEL, 0.97), 12, 12)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	panel.add_child(column)
	column.add_child(Style.label("%s's lines: pick one to buy trains for it" % world.cities[town].name, 18, Style.GOLD, true))
	# Rows of four, built by hand: a wrapping container hasn't measured itself yet when the
	# panel is placed, and it overlapped the bottom bar.
	var row: HBoxContainer = null
	for i: int in mine:
		if row == null or row.get_child_count() == 4:
			row = HBoxContainer.new()
			row.add_theme_constant_override("separation", 8)
			column.add_child(row)
		var line: Dictionary = world.lines[i]
		var other := int(line.b) if int(line.a) == town else int(line.a)
		var count := 0
		for train: Dictionary in world.trains:
			if int(train.line) == i:
				count += 1
		var b := Style.button("To %s\n%s" % [world.cities[other].name, "no trains" if count == 0 else "%d %s" % [count, "train" if count == 1 else "trains"]], Vector2(150, 56), 17)
		if count == 0:
			b.add_theme_color_override("font_color", Style.GOLD)
		b.pressed.connect(board.select_line.bind(i))
		row.add_child(b)
	add_child(panel)
	panel.reset_size()
	panel.position = Vector2(12.0, size.y - BOTTOM_BAR - panel.size.y - 10.0)
	_town_lines = panel


func _close_picker() -> void:
	if _picker != null:
		_picker.queue_free()
		_picker = null


func build_industry(town: int, good: String) -> void:
	var result := world.build_industry(town, good)
	if result != "built":
		_on_refused(result)
	_close_picker()
	_update_bottom()


func buy_train(loco_id: String) -> void:
	if board.selected_line < 0:
		_on_refused("Click a line's track first, then buy its train" if not world.lines.is_empty() else "Drag from town to town to lay a line first")
		return
	var result := world.add_train(board.selected_line, loco_id)
	if result != "added":
		_on_refused(result)
	_update_bottom()


func _finance(what: String) -> void:
	var result := ""
	match what:
		"borrow":
			result = world.sell_bond()
		"repay":
			result = world.repay_bond()
		"share":
			result = world.issue_share()
	if not result in ["sold", "repaid", "issued"]:
		_on_refused(result)
	elif result == "repaid":
		_audio.play("sold")
	_update_hud()
	_update_bottom()


func set_speed(s: int) -> void:
	if phase != "playing":
		_label_speed()
		return
	speed = s
	_label_speed()


func _label_speed() -> void:
	for s: int in _speed_buttons:
		_speed_buttons[s].set_pressed_no_signal(s == speed)


## Space: pause, or carry on at the speed before.
func toggle_speed_pause() -> void:
	if speed == 0:
		set_speed(maxi(1, _speed_before_pause))
	else:
		_speed_before_pause = speed
		set_speed(0)


func _on_board_acted(what: String, detail: Dictionary) -> void:
	match what:
		"fixed":
			_audio.play("fixed")
			board.popup(board.train_tile(detail.train), "-%s" % money(float(detail.cost)), Style.BAD)
		"rebuilt":
			_audio.play("fixed")
			var cells: Array = world.bridges(int(detail.line))
			if not cells.is_empty():
				board.popup(Vector2(cells[cells.size() / 2]), "-%s" % money(float(detail.cost)), Style.BAD)
			_say("Bridge rebuilt: the trains are running again.", 4.0)
	_update_hud()
	_update_bottom()


# --- every frame --------------------------------------------------------------------------------

func _process(delta: float) -> void:
	if world == null:
		return
	var started := Time.get_ticks_usec()
	if phase == "playing":
		if _live_bot != null:
			_live_bot.act(world, delta * speed)
		world.update(delta * speed)
	sim_usec = Time.get_ticks_usec() - started
	_handle_events()
	_refusal_left -= delta
	_notice_left -= delta
	if _report != null:
		_report_left -= delta
		if _report_left <= 0.0:
			_report.queue_free()
			_report = null
	if _banner != null:
		_banner_left -= delta
		if _banner_left <= 0.0:
			_banner.queue_free()
			_banner = null
	# The next banner waiting, once the last has gone (an event's waits for the report too).
	if _banner == null and not _banners.is_empty() and not (_banners[0][3] and _report != null):
		var next: Array = _banners.pop_front()
		_show_banner(next[0], next[1], next[2])
	_update_hud()
	_update_info()
	_update_toast()
	_update_cards()


func _handle_events() -> void:
	var changed := false
	while _seen_events < world.events.size():
		var e: Dictionary = world.events[_seen_events]
		_seen_events += 1
		changed = true
		var sound := sound_for(e)
		if sound != "":
			_audio.play(sound)
		match e.kind:
			"delivered":
				board.popup(Vector2(world.city_cell(int(e.city))), "+%s" % money(float(e.paid)), Style.GOOD)
			"built":
				_say("Track laid for %s." % money(float(e.cost)))
			"breakdown":
				_say("A train broke down! Click it to fix it (%s)." % money(float(e.get("cost", 0.0))), 5.0)
			"washout":
				var washed: Dictionary = world.lines[int(e.line)]
				_say("Floods washed out the bridge between %s and %s! Click its gold badge to rebuild it (%s)." % [world.cities[washed.a].name, world.cities[washed.b].name, money(float(e.cost))], 8.0)
			"engines":
				_say("Longer hauls: crates can now ride up to %d lines to a buyer." % int(e.range), 5.0)
			"industry":
				_say("%s now makes %s." % [world.cities[int(e.city)].name, str(world.good_info(str(e.good)).name).to_lower()], 5.0)
				board.popup(Vector2(world.city_cell(int(e.city))), "-%s" % money(float(e.cost)), Style.BAD)
			"emergency_bond":
				_say("Short of cash: the bank lent you %s as a bond to pay the bills." % money(float(world.rules.bonds.size)), 6.0)
			"new_locomotive":
				var loco := world.locomotive(str(e.loco))
				_queue_banner("New locomotive: %s" % loco.name, "Faster and bigger: %d passengers at %.1f tiles a second." % [int(loco.passengers), float(loco.speed)], 5.0)
			"quarter":
				_show_report(e.report)
				if world.state == "playing":
					_saves.save_railroad(world)
			"claimed":
				_say("%s: +%s!" % [card_text(e.card)[0], money(float(e.card.reward))], 5.0)
				if int(e.card.city) >= 0:
					board.popup(Vector2(world.city_cell(int(e.card.city))), "+%s" % money(float(e.card.reward)), Style.GOLD)
			"major":
				var m: Dictionary = world.map.major_lines[int(e.major)]
				_queue_banner("Major line!", "%s to %s, joined by your own lines: +%s" % [world.cities[world.city_index(m.a)].name, world.cities[world.city_index(m.b)].name, money(float(e.reward))], 6.0)
			"perk":
				_say("%s: %s" % card_text(e.card), 5.0)
			"event":
				var words := event_text(e.event)
				_queue_banner("%s!" % words[0], banner_text(e.event), 6.0, true)
			"region":
				var region: Dictionary = world.map.regions[int(e.region)]
				_queue_banner("%s opens!" % region.name, str(region.intro), 8.0)
				board.frame_open_cities()
				_saves.save_railroad(world, true)
			"bankrupt":
				_show_bankrupt()
	# The board's events list grows forever otherwise.
	if _seen_events > 500:
		world.events = world.events.slice(_seen_events)
		_seen_events = 0
	if changed:
		_update_bottom()


## The sound a world event makes ("" for none).
static func sound_for(e: Dictionary) -> String:
	return {"delivered": "cash", "built": "track", "train": "whistle", "breakdown": "clank", "washout": "clank", "bond_sold": "sold",
		"share_issued": "sold", "quarter": "bell", "region": "win", "bankrupt": "bankrupt", "new_locomotive": "whistle",
		"engines": "star", "industry": "track", "claimed": "star", "major": "win", "perk": "sold"}.get(e.kind, "")


# --- cards ------------------------------------------------------------------------------------

## The quarterly report: revenue, costs, profit, share price. It stays for a few
## seconds without stopping the game; a click closes it.
func _show_report(report: Dictionary) -> void:
	if _report != null:
		_report.queue_free()
	var card := Style.panel(Color(Style.PANEL, 0.96), 14, 18)
	card.mouse_filter = MOUSE_FILTER_STOP
	card.gui_input.connect(func(event: InputEvent) -> void:
		if event is InputEventMouseButton and event.pressed:
			_report_left = 0.0)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	column.add_child(Style.label("%d  Q%d report" % [int(report.year), int(report.quarter)], 24, Style.GOLD, true))
	var profit := float(report.profit)
	var freight := float(report.get("freight", 0.0))
	_report_rows(column, report, 20, 130.0)
	var verdict := "A profitable quarter." if profit > 0.0 else "A loss: watch your costs (trains that don't earn their keep, idle track, interest)."
	if profit > 0.0 and freight < float(report.revenue) * 0.25:
		verdict += " Freight pays best: join towns that make goods to towns that want them."
	var words := Style.label(verdict, 18, Style.MUTED)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(320, 0)
	column.add_child(words)
	if world.history.size() > 0 and report == world.history[-1]:
		var ahead := Style.label(forecast_text(), 18, Style.GOLD)
		ahead.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		ahead.custom_minimum_size = Vector2(320, 0)
		column.add_child(ahead)
	add_child(card)
	card.reset_size()
	card.position = Vector2(maxf(8.0, size.x - right_width() - card.size.x - 12.0), TOP_BAR + 56.0)
	_report = card
	_report_left = REPORT_SECONDS


## A report's rows (freight, passengers, bonuses, costs, profit, share price) into `column`.
func _report_rows(column: VBoxContainer, report: Dictionary, font_size: int, name_width: float) -> void:
	var profit := float(report.profit)
	var freight := float(report.get("freight", 0.0))
	var crates := int(report.get("crates", 0))
	var bonuses := float(report.get("bonuses", 0.0))
	var rows := [["Freight", "%s  (%d %s)" % [money(freight), crates, "crate" if crates == 1 else "crates"], Style.TEXT], ["Passengers", money(float(report.revenue) - freight - bonuses), Style.TEXT]]
	if bonuses > 0.0:
		rows.append(["Bonuses", money(bonuses), Style.GOLD])
	for row: Array in rows + [["Costs", money(-float(report.costs)), Style.TEXT], ["Profit", money(profit), Style.GOOD if profit > 0.0 else Style.BAD], ["Share price", "%s to %s" % [_price_text(float(report.price_before)), _price_text(float(report.price))], Style.TEXT]]:
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var name := Style.label(row[0], font_size, Style.MUTED)
		name.custom_minimum_size = Vector2(name_width, 0)
		line.add_child(name)
		line.add_child(Style.label(row[1], font_size, row[2], true))
		column.add_child(line)


## Shows a banner after any already showing or waiting (so none is lost); with
## `after_report` (the default), after the quarter's report card closes too (it would
## cover it).
func _queue_banner(title: String, text: String, seconds: float, after_report := true) -> void:
	_banners.append([title, text, seconds, after_report])


## A big message across the top of the map for a few seconds.
func _show_banner(title: String, text: String, seconds: float) -> void:
	if _banner != null:
		_banner.queue_free()
	var card := Style.panel(Color(Style.PANEL, 0.92), 14, 18)
	card.mouse_filter = MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	card.add_child(column)
	var heading := Style.label(title, 34, Style.GOLD, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	var words := Style.label(text, 20)
	words.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(520, 0)
	column.add_child(words)
	add_child(card)
	card.reset_size()
	# Centred over the map (left of the sidebar when it's showing).
	var right := size.x - right_width()
	card.position = Vector2(maxf(8.0, (right - card.size.x) / 2.0), TOP_BAR + 24.0)
	_banner = card
	_banner_left = seconds


func _card(title: String, colour := Style.GOLD) -> VBoxContainer:
	if _overlay != null:
		_overlay.queue_free()
	var dim := ColorRect.new()
	dim.color = Color(0.03, 0.04, 0.06, 0.6)
	dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_STOP
	add_child(dim)
	_overlay = dim
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	dim.add_child(centre)
	var card := Style.panel(Style.PANEL, 16, 28)
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	var heading := Style.label(title, 44, colour, true)
	heading.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(heading)
	return column


func toggle_pause() -> void:
	if phase == "bankrupt":
		return
	if phase == "paused":
		_close_overlay()
		return
	phase = "paused"
	var column := _card("Paused")
	var resume := Style.primary("Resume")
	resume.pressed.connect(_close_overlay)
	column.add_child(resume)
	var settings := Style.button("Settings", Vector2(260, 56))
	settings.pressed.connect(open_settings)
	column.add_child(settings)
	var leave := Style.button("Save and go to the title", Vector2(260, 56))
	leave.pressed.connect(func() -> void:
		_saves.save_railroad(world)
		finished.emit("title"))
	column.add_child(leave)


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null
	phase = "playing"


func open_settings() -> Control:
	var panel := SettingsPanel.new()
	add_child(panel)
	panel.closed.connect(func(rebuild: bool) -> void:
		if rebuild:
			_rebuild_ui())
	return panel


## A new text size: rebuild the HUD and cards around the same railroad.
func _rebuild_ui() -> void:
	theme = Style.theme()
	var selected := board.selected_line
	var town := board.selected_city
	var view := [board.zoom, board.pan]
	_close_picker()
	_build()
	board.zoom = view[0]
	board.pan = view[1]
	board._place()
	board.select_line(selected)
	board.select_city(town)
	if phase == "paused":
		phase = "playing"
		toggle_pause()


func _show_bankrupt() -> void:
	phase = "bankrupt"
	# Saving a bankrupt railroad keeps its peak in the best fortunes and puts the
	# checkpoint back as the railroad to continue, so Continue on the title is the same
	# as Try again here, never a railroad that's already bankrupt.
	_saves.save_railroad(world)
	var best: bool = _saves.last_rank == 1
	var checkpoint: Variant = _saves.data.checkpoint
	var column := _card("Bankrupt!", Style.BAD)
	var words := Style.label("The railroad couldn't pay its bills at the end of %d Q%d, and the bank won't lend any more." % [world.history[-1].year, world.history[-1].quarter], 20)
	words.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	words.custom_minimum_size = Vector2(520, 0)
	column.add_child(words)
	column.add_child(Style.label("Your shares are worthless now.", 20, Style.MUTED))
	# The railroad's entry in the best fortunes (its best over every try), if it made the list.
	var listed: Array = _saves.data.top.filter(func(e: Dictionary) -> bool: return e.run == world.run_id and world.run_id != "")
	if not listed.is_empty():
		column.add_child(Style.label("Your best score, %s in %d, stays on the list%s" % [score_text(float(listed[0].fortune)), int(listed[0].year), ": a new record!" if best else "."], 22, Style.GOLD, true))
	else:
		column.add_child(Style.label("Your best score: %s (not in the top five)." % score_text(world.peak_fortune), 22, Style.GOLD, true))
	if checkpoint != null:
		var again := Style.primary("Try again from %d" % int(checkpoint.year), Vector2(320, 60))
		again.tooltip_text = "Go back to when your current region opened"
		again.pressed.connect(func() -> void:
			_close_overlay()
			start(checkpoint.duplicate(true)))
		column.add_child(again)
	var leave := Style.button("Title screen", Vector2(320, 56))
	leave.pressed.connect(func() -> void: finished.emit("title"))
	column.add_child(leave)


# --- demo -----------------------------------------------------------------------------------------

## For recorded frames and benchmarks (scripts/main.gd): the bot plays `seconds` first,
## instantly; then `screen` is shown.
func demo(seconds: float, screen: String, select: int) -> void:
	var bot := Bot.new()
	var t := 0.0
	while t < seconds and world.state == "playing":
		bot.act(world, World.TICK)
		world.update(World.TICK)
		t += World.TICK
	_seen_events = world.events.size()
	if world.state == "bankrupt":
		_show_bankrupt()
	if select >= 0 and select < world.lines.size() and screen != "industry":
		board.select_line(select)
	board.frame_open_cities()
	if _banner != null:
		_banner.queue_free()
		_banner = null
	match screen:
		"pause":
			toggle_pause()
		"settings":
			toggle_pause()
			open_settings()
		"industry":
			# The town picked by --demo-select (a city index here), with its industries offered.
			board.select_city(clampi(select, 0, world.cities.size() - 1))
			_update_bottom()
			_show_picker(board.selected_city)
		"report":
			if not world.history.is_empty():
				_show_report(world.history[-1])
				_report_left = 9999.0
		"bankrupt":
			world.state = "bankrupt"
			world.price = 0.0
			world.history.append({"year": world.year, "quarter": world.quarter, "revenue": 0.0, "costs": 0.0, "profit": 0.0, "price": world.price, "price_before": world.price})
			_show_bankrupt()
		"live":
			_live_bot = bot
		"hidden":
			if not side_hidden:
				toggle_side()
			if not bar_hidden:
				toggle_bar()
		"books":
			set_tab("books")
		"cards":
			set_tab("cards")
		"event":
			# A hard winter now, with a coal boom forecast (for the screenshots).
			world.event = {"kind": "winter", "good": "", "city": -1}
			world.next_event = {"kind": "boom", "good": "coal", "city": -1}
			var words := event_text(world.event)
			_show_banner("%s!" % words[0], banner_text(world.event), 9999.0)
		"flood":
			# Spring floods wash out the busiest bridge (for the screenshots).
			world.next_event = {"kind": "flood", "good": "", "city": -1}
			world._turn_event()
			for i in world.lines.size():
				if world.washed_out(i):
					board.select_line(i)
					board.look_at_cell(Vector2(world.bridges(i)[0]))
	_update_hud()
	_update_bottom()
