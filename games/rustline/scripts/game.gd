extends Control
## A battle being played: the board, the top bar (round and whose turn, scrap, the
## commander's ability, view and turn buttons, Menu), the info card (what's under the
## mouse), the forecast (what an attack will do, both ways), the unit's actions after a
## move (Capture, Wait, Undo), the build card at a factory, banners, the pause card and
## the end card.
##
## Your turn: click a unit (its reach lights blue, what it can attack red), click a blue
## tile to move there or a red enemy to move next to it and attack, then act. The enemy's
## turn plays itself, one action at a time, each one animated.

## What the player chose to do next: "title", "restart" (this battle afresh: Same map,
## Try again, the menu's Restart), "campaign" (the campaign screen), "next" (the next
## mission) or "new_map" (a skirmish with the same choices on a new seed: Play again,
## New map).
signal finished(action: String)

const Battle := preload("res://scripts/rules/battle.gd")
const AI := preload("res://scripts/rules/ai.gd")
const Board := preload("res://scripts/board.gd")
const Art := preload("res://scripts/art.gd")
const DB := preload("res://scripts/db.gd")
const Style := preload("res://scripts/ui/style.gd")
const Skirmish := preload("res://scripts/ui/skirmish.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const Guide := preload("res://scripts/ui/guide.gd")

const TOP_BAR := 64.0
## The classic skirmish's map.
const SKIRMISH_MAP := "outpost"
## A skirmish saved before 0.5 (or set up without settings): Outpost at Standard, against
## Grist.
const CLASSIC := {"seed": 0, "size": "outpost", "style": "", "difficulty": "standard", "theme": "rust", "enemy": "grist"}
## Seconds between the enemy's actions, at normal speed.
const ENEMY_PAUSE := 0.35
## How long the AI may think in one frame (it carries on next frame), so a frame never
## stalls (stack/05).
const THINK_MS := 3.0

var battle: Battle
var board: Board
## The map this battle is on (data/maps/<id>.json) and the options it was set up with
## (Battle.setup()), for --demo-screen=live's next battle.
var map_id := SKIRMISH_MAP
var _map := {}
var _options := {}
## A won mission's record (Saves.record_win()): its grade, unlocks and rank gained. A won
## skirmish's: {"score": Saves.skirmish_score()'s parts, "rank": its place in the top
## five (0 if none), "key": the size or "outpost"}.
var result := {}
var enemy_ai := AI.new()
## The AI playing the player's side too (--demo-screen=live), or null.
var auto_player: AI
## "idle" (nothing picked), "move" (a unit picked), "act" (it has moved), "build" (the
## factory card is open), "enemy" (the enemy's turn), "over".
var mode := "idle"
var picked := -1                  # the picked unit's id
var build_at := -1                # the factory whose card is open
## The enemy plays fast (the speed button).
static var fast_enemy := false

var _seen_events := 0
## A move under way, and what to do when it lands: {unit: id, then: "act"|"attack", target: id}.
var _pending := {}
var _enemy_wait := 0.0
var _confirm_end := false
var _round_label: Label
var _scrap_label: Label
var _power_bar: ProgressBar
var _ability_button: Button
var _commander_label: Label
var _end_button: Button
var _speed_button: Button
var _menu_button: Button
var _rank_stars: Control
var _top_bar: PanelContainer
var _top_left: HBoxContainer
## The HUD's nodes (everything but the table and the board), rebuilt when the text size
## changes.
var _hud: Array[Node] = []
var _info: PanelContainer
var _info_label: Label
var _forecast: PanelContainer
var _forecast_label: Label
var _actions: HBoxContainer
var _capture_button: Button
var _wait_button: Button
var _cancel_button: Button
var _build_card: PanelContainer
var _banner: Label
var _banner_left := 0.0
var _pause_card: Control
## The Field guide, open over the pause card (null when closed).
var _guide: Control
var _end_card: Control
var _toast: Label
var _toast_left := 0.0
## Recorded frames hold their forecast (a stray hover would hide it).
var _hold_hover := false


## A new battle on `map` (an id, or a map itself) with Battle.setup()'s `options`
## (commanders, ranks, mission, skirmish), or a saved one (on the map it names, or a
## skirmish's made again from its seed) when `saved` isn't empty.
func start(saved: Dictionary, map: Variant = SKIRMISH_MAP, options := {}) -> void:
	if not saved.is_empty():
		_map = saved_map(saved)
	elif map is Dictionary:
		_map = map
	else:
		_map = DB.map(str(map))
	map_id = str(_map.get("id", SKIRMISH_MAP))
	_options = options
	battle = Battle.new()
	battle.setup(_map, DB.rules(), options)
	if not saved.is_empty():
		battle.from_dict(saved)
	if battle.mission == "" and battle.skirmish.is_empty():
		battle.skirmish = CLASSIC.duplicate()
	if not battle.skirmish.is_empty():
		enemy_ai.caution = float(DB.difficulty(str(battle.skirmish.get("difficulty", ""))).caution)
	_seen_events = battle.events.size()
	_build()
	_after_change()
	_show_info(Board.NO_CELL)
	if battle.side == 0:
		_show_banner("Your turn", Style.TEAM[0])
		_save()
	else:
		_begin_enemy_turn()


## The map a saved battle was on: a skirmish's made again from its seed, size and style
## (the generator makes the same map every time) in its theme (rust in a save from before
## 0.8), else data/maps/<id>.json.
static func saved_map(saved: Dictionary) -> Dictionary:
	var settings: Variant = saved.get("skirmish", {})
	if str(saved.get("map", "")) == "skirmish" and settings is Dictionary and not settings.is_empty():
		return DB.skirmish_map(int(settings.get("seed", 0)), str(settings.get("size", "")), str(settings.get("style", "")), str(settings.get("theme", "rust")))
	return DB.map(str(saved.get("map", SKIRMISH_MAP)))


## This skirmish's choices, for playing it again: {"seed", "size", "style", "difficulty",
## "commander", "theme", "enemy"} (a save from before 0.8: rust, against Grist).
func skirmish_settings() -> Dictionary:
	var out := CLASSIC.duplicate() if battle.skirmish.is_empty() else battle.skirmish.duplicate()
	out.seed = int(out.get("seed", 0))
	out.commander = str(battle.commanders[0])
	out.theme = DB.skirmish_theme(out.get("theme", "rust"))
	out.enemy = DB.skirmish_enemy(out.get("enemy", "grist"))
	return out


func _build() -> void:
	theme = Style.theme()
	set_anchors_preset(PRESET_FULL_RECT)
	size = get_viewport_rect().size
	mouse_filter = MOUSE_FILTER_IGNORE
	var table := ColorRect.new()
	table.color = Style.TABLE
	table.set_anchors_preset(PRESET_FULL_RECT)
	table.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(table)
	board = Board.new()
	board.battle = battle
	add_child(board)
	board.clicked.connect(click_cell)
	board.hovered.connect(hover_cell)
	board.cancelled.connect(cancel)
	_build_hud()
	get_viewport().size_changed.connect(_layout)
	_layout()


## The top bar, the cards, the action buttons, the banner and the toast, at the current
## text size.
func _build_hud() -> void:
	theme = Style.theme()
	_build_top_bar()
	_build_info()
	_build_forecast()
	_build_actions()
	_banner = Style.label("", 44, Style.TEXT, true)
	_banner.add_theme_constant_override("outline_size", 10)
	_banner.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.8))
	_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_banner)
	_toast = Style.label("", 20, Style.TEXT, true)
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.9))
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(_toast)
	_hud.append_array([_info, _forecast, _actions, _banner, _toast])


## The text size changed (Settings from the pause card): the HUD again at the new size,
## the battle as it was (a picked or half-moved unit stays picked, so its move can still
## be finished or undone), and the pause card back.
func rebuild_hud() -> void:
	_close_build()
	_confirm_end = false
	for node: Node in _hud:
		if is_instance_valid(node):
			remove_child(node)
			node.queue_free()
	_hud.clear()
	var paused := _pause_card != null
	if paused:
		_pause_card.queue_free()
		_pause_card = null
	_build_hud()
	_layout()
	_light()
	_after_change()
	_show_info(board.hover)
	if paused:
		toggle_pause()


func _layout() -> void:
	size = get_viewport_rect().size
	board.fit(Rect2(0, TOP_BAR, size.x, size.y - TOP_BAR))
	_banner.position = Vector2(0, size.y * 0.3)
	_banner.size = Vector2(size.x, 80)
	_toast.position = Vector2(0, size.y - 150)
	_toast.size = Vector2(size.x, 40)
	_info.position = Vector2(12, size.y - _info.size.y - 12)
	_place_actions()
	_label_top()   # the round's words fit (or not) at this width


## Capture, Wait and Undo move: centred at the bottom, but right of the info card; above
## it if there's no room beside it (large text on a narrow window).
func _place_actions() -> void:
	_actions.reset_size()
	var left := _info.position.x + _info.size.x + 16.0
	var x := maxf((size.x - _actions.size.x) / 2.0, left)
	var y := size.y - _actions.size.y - 16.0
	if x + _actions.size.x > size.x - 12.0:
		x = 12.0
		y = _info.position.y - _actions.size.y - 12.0
	_actions.position = Vector2(x, y)


func _build_top_bar() -> void:
	var bar := Style.panel(Style.PANEL, 0, 10)
	bar.custom_minimum_size = Vector2(0, TOP_BAR)
	bar.set_anchors_and_offsets_preset(PRESET_TOP_WIDE)
	add_child(bar)
	_hud.append(bar)
	_top_bar = bar
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	bar.add_child(row)
	# The left part (round, scrap, commander, ability) may shrink and clip at very large
	# text; the right part (view, speed, End turn, Menu) is pinned, so Menu (the mouse's
	# only way to the pause card) is always on screen.
	var clip := Control.new()
	clip.clip_contents = true
	clip.size_flags_horizontal = SIZE_EXPAND_FILL
	clip.mouse_filter = MOUSE_FILTER_IGNORE
	row.add_child(clip)
	var left := HBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.set_anchors_and_offsets_preset(PRESET_LEFT_WIDE)
	left.mouse_filter = MOUSE_FILTER_IGNORE
	clip.add_child(left)
	_top_left = left
	var k := Style.text_scale()
	_round_label = Style.label("", 20, Style.TEXT, true)
	_round_label.mouse_filter = MOUSE_FILTER_PASS
	_round_label.size_flags_vertical = SIZE_SHRINK_CENTER
	left.add_child(_round_label)
	_scrap_label = Style.label("", 20, Style.GOLD, true)
	_scrap_label.mouse_filter = MOUSE_FILTER_PASS
	_scrap_label.tooltip_text = "Scrap builds units at your factories. Every building you hold pays 10 at the start of your turn."
	_scrap_label.custom_minimum_size = Vector2(150 * k, 0)   # room for 3 digits without the bar jumping
	_scrap_label.size_flags_vertical = SIZE_SHRINK_CENTER
	left.add_child(_scrap_label)
	_commander_label = Style.label("", 18, Style.TEXT)
	_commander_label.mouse_filter = MOUSE_FILTER_PASS
	_commander_label.size_flags_vertical = SIZE_SHRINK_CENTER
	left.add_child(_commander_label)
	var rank := int(battle.ability(0).get("rank", 1))
	_rank_stars = Style.stars(3, rank, roundf(12 * k))
	_rank_stars.tooltip_text = "%s is rank %d of 3: %s grows stronger with rank." % [_name(0), rank, str(battle.ability(0).get("ability_name", "the ability"))]
	_rank_stars.mouse_filter = MOUSE_FILTER_PASS
	_rank_stars.size_flags_vertical = SIZE_SHRINK_CENTER
	left.add_child(_rank_stars)
	# The ability button carries its meter as a gold strip along its foot.
	_ability_button = Style.button("", Vector2(124, 44), 18)
	_ability_button.size_flags_vertical = SIZE_SHRINK_CENTER
	_ability_button.pressed.connect(ability_pressed)
	left.add_child(_ability_button)
	_power_bar = ProgressBar.new()
	_power_bar.show_percentage = false
	_power_bar.add_theme_stylebox_override("background", Style.box(Style.PANEL_DARK, 3, Color.TRANSPARENT, 0, 0))
	_power_bar.add_theme_stylebox_override("fill", Style.box(Style.GOLD, 3, Color.TRANSPARENT, 0, 0))
	_power_bar.mouse_filter = MOUSE_FILTER_IGNORE
	_power_bar.set_anchors_and_offsets_preset(PRESET_BOTTOM_WIDE)
	_power_bar.offset_left = 8
	_power_bar.offset_right = -8
	_power_bar.offset_top = -9
	_power_bar.offset_bottom = -4
	_ability_button.add_child(_power_bar)
	var right := HBoxContainer.new()
	right.add_theme_constant_override("separation", 4)
	row.add_child(right)
	var turn_left := Style.button("⟲", Vector2(44, 44), 20)
	turn_left.tooltip_text = "Turn the view (Q)"
	turn_left.set_meta("shortcut", "turn_left")
	turn_left.pressed.connect(func() -> void: board.turn_view(-1))
	right.add_child(turn_left)
	var turn_right := Style.button("⟳", Vector2(44, 44), 20)
	turn_right.tooltip_text = "Turn the view (E)"
	turn_right.set_meta("shortcut", "turn_right")
	turn_right.pressed.connect(func() -> void: board.turn_view(1))
	right.add_child(turn_right)
	var zoom_out := Style.button("−", Vector2(44, 44), 20)
	zoom_out.tooltip_text = "Zoom out (or the mouse wheel)"
	zoom_out.pressed.connect(func() -> void: board.set_zoom(board.zoom / 1.25))
	right.add_child(zoom_out)
	var zoom_in := Style.button("+", Vector2(44, 44), 20)
	zoom_in.tooltip_text = "Zoom in (or the mouse wheel)"
	zoom_in.pressed.connect(func() -> void: board.set_zoom(board.zoom * 1.25))
	right.add_child(zoom_in)
	# The enemy's speed: one arrow steady, two fast, drawn (no font needed).
	_speed_button = Style.button("", Vector2(46, 44), 18)
	_speed_button.pressed.connect(func() -> void:
		fast_enemy = not fast_enemy
		if mode == "enemy":
			board.speed = 2.5 if fast_enemy else 1.0
		_label_speed())
	_speed_button.draw.connect(_draw_speed)
	right.add_child(_speed_button)
	_end_button = Style.primary("End turn", Vector2(136, 44))
	_end_button.add_theme_font_size_override("font_size", Style.px(18))
	_end_button.set_meta("shortcut", "end_turn")
	_end_button.pressed.connect(end_turn_pressed)
	right.add_child(_end_button)
	var menu := Style.button("Menu", Vector2(84, 44), 18)
	menu.tooltip_text = "Pause, settings, leave (Esc)"
	menu.set_meta("shortcut", "back")
	menu.pressed.connect(toggle_pause)
	right.add_child(menu)
	_menu_button = menu
	_label_speed()


## The speed button's arrows: one for steady, two for fast.
func _draw_speed() -> void:
	var b := _speed_button
	var h := 16.0 * Style.text_scale()
	var w := h * 0.8
	var count := 2 if fast_enemy else 1
	var x := (b.size.x - w * count) / 2.0
	var y := (b.size.y - h) / 2.0
	var colour := b.get_theme_color("font_hover_color" if b.is_hovered() else "font_color")
	for i in count:
		var at := Vector2(x + w * i, y)
		b.draw_colored_polygon(PackedVector2Array([at, at + Vector2(w, h / 2.0), at + Vector2(0, h)]), colour)


func _build_info() -> void:
	_info = Style.panel(Color(Style.PANEL, 0.92), 12, 12)
	_info.custom_minimum_size = Vector2(380, 0)
	_info.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(_info)
	_info_label = Style.label("", 18)
	_info_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_info_label.custom_minimum_size = Vector2(356, 0)
	_info.add_child(_info_label)
	_info.resized.connect(_layout)


func _build_forecast() -> void:
	_forecast = Style.panel(Color(Style.PANEL_DARK, 0.95), 12, 12)
	_forecast.mouse_filter = MOUSE_FILTER_IGNORE
	_forecast.visible = false
	add_child(_forecast)
	_forecast_label = Style.label("", 18)
	_forecast.add_child(_forecast_label)


func _build_actions() -> void:
	_actions = HBoxContainer.new()
	_actions.add_theme_constant_override("separation", 12)
	add_child(_actions)
	_capture_button = Style.primary("Capture", Vector2(150, 56))
	_capture_button.tooltip_text = "Work on taking this building: it falls when its points run out"
	_capture_button.pressed.connect(capture_pressed)
	_actions.add_child(_capture_button)
	_wait_button = Style.button("Wait", Vector2(130, 56))
	_wait_button.tooltip_text = "End this unit's turn here (or click it again)"
	_wait_button.pressed.connect(wait_pressed)
	_actions.add_child(_wait_button)
	_cancel_button = Style.button("Undo move", Vector2(150, 56))
	_cancel_button.tooltip_text = "Put it back where it was (Z, or right-click)"
	_cancel_button.set_meta("shortcut", "undo")
	_cancel_button.pressed.connect(undo_pressed)
	_actions.add_child(_cancel_button)
	_actions.visible = false


# --- clicks -----------------------------------------------------------------------------------

## The ability can be used: your turn, and no unit picked or mid-move.
func _ability_open() -> bool:
	return _player_turn() and mode == "idle" and _pending.is_empty()


func _player_turn() -> bool:
	return battle.state == "playing" and battle.side == 0 and mode != "enemy" and mode != "over" and auto_player == null and _pause_card == null


func click_cell(cell: Vector2i) -> void:
	if not _player_turn() or board.busy() or not _pending.is_empty() or _pause_card != null:
		return
	_confirm_end = false
	var at := battle.unit_at(cell)
	var me := _picked_index()
	match mode:
		"move":
			if me >= 0 and board.lit_attack.has(cell) and at >= 0:
				_move_and_attack(me, at)
				return
			if me >= 0 and board.lit_move.has(cell):
				_move_picked(cell)
				return
		"act":
			if me >= 0 and at >= 0 and board.lit_attack.has(cell):
				_attack(me, at)
				return
			if me >= 0 and at == me:
				wait_pressed()
				return
			if me >= 0:
				# Clicking elsewhere after a move: take the move back first.
				undo_pressed()
				return
		"build":
			_close_build()
	if at >= 0 and battle.can_move(at):
		_pick(at)
		return
	var b := battle.building_at(cell)
	if b >= 0 and battle.can_build_at(b):
		_open_build(b)
		return
	_unpick()


func hover_cell(cell: Vector2i) -> void:
	if _hold_hover:
		return
	_show_info(cell)
	_forecast.visible = false
	board.path = []
	var me := _picked_index()
	if me < 0 or not _player_turn():
		return
	var at := battle.unit_at(cell)
	if mode == "move":
		if board.lit_attack.has(cell) and at >= 0:
			var from := _attack_cell(me, at)
			if from != Board.NO_CELL:
				board.path = battle.path_to(me, from)
				_show_forecast(me, at, from)
		elif board.lit_move.has(cell):
			board.path = battle.path_to(me, cell)
	elif mode == "act" and board.lit_attack.has(cell) and at >= 0:
		_show_forecast(me, at, battle.units[me].cell)


## Right-click or Esc: back a step (an open card, a move, then the pick).
func cancel() -> void:
	if mode == "build":
		_close_build()
	elif mode == "act":
		undo_pressed()
	elif mode == "move":
		_unpick()


func _picked_index() -> int:
	return battle.unit_by_id(picked) if picked >= 0 else -1


func _pick(index: int) -> void:
	if picked != int(battle.units[index].id):
		sound("select")
	picked = int(battle.units[index].id)
	mode = "move"
	_light()


func _unpick() -> void:
	picked = -1
	mode = "idle" if battle.side == 0 else mode
	_light()


## Lights the picked unit's reach and what it can attack (from anywhere it can reach, or
## from where it stands once it has moved).
func _light() -> void:
	board.lit_move = {}
	board.lit_attack = {}
	board.path = []
	board.selected = Board.NO_CELL
	_forecast.visible = false
	var me := _picked_index()
	if me >= 0:
		var u: Dictionary = battle.units[me]
		board.selected = u.cell
		if mode == "move":
			var reached := battle.reach(me)
			board.lit_move = reached
			for cell: Vector2i in reached:
				for t: int in battle.targets_from(me, cell):
					board.lit_attack[battle.units[t].cell] = true
		elif mode == "act":
			for t: int in battle.targets_from(me, u.cell):
				board.lit_attack[battle.units[t].cell] = true
	_label_actions()
	board.refresh()


## The best cell to attack `target` from: where it can already fire, else the reachable
## cell in range with the most cover (then the nearest).
func _attack_cell(me: int, target: int) -> Vector2i:
	var u: Dictionary = battle.units[me]
	if battle.targets_from(me, u.cell).has(target):
		return u.cell
	var best := Board.NO_CELL
	var best_score := -INF
	var reached := battle.reach(me)
	for cell: Vector2i in reached:
		if not battle.targets_from(me, cell).has(target):
			continue
		var score := battle.defence(cell, battle.units[target].cell) * 10.0 - float(reached[cell][0]) * 0.1
		if score > best_score:
			best_score = score
			best = cell
	return best


func _move_picked(cell: Vector2i) -> void:
	var me := _picked_index()
	var result := battle.move_unit(me, cell)
	if result != "moved":
		_say(result)
		return
	_pending = {"unit": picked, "then": "act"}
	_after_change()


func _move_and_attack(me: int, target: int) -> void:
	var from := _attack_cell(me, target)
	if from == Board.NO_CELL:
		return
	var target_id := int(battle.units[target].id)
	battle.move_unit(me, from)
	_pending = {"unit": picked, "then": "attack", "target": target_id}
	_after_change()


func _attack(me: int, target: int) -> void:
	var result := battle.attack(me, target)
	if result != "attacked":
		_say(result)
		return
	picked = -1
	mode = "idle"
	_after_change()


func wait_pressed() -> void:
	var me := _picked_index()
	if me < 0 or mode != "act":
		return
	battle.wait(me)
	picked = -1
	mode = "idle"
	_after_change()


func capture_pressed() -> void:
	var me := _picked_index()
	if me < 0 or mode != "act" or not battle.can_capture(me):
		return
	battle.capture(me)
	picked = -1
	mode = "idle"
	_after_change()


## Takes back the picked unit's move (Undo, or a right-click after moving).
func undo_pressed() -> void:
	if not _player_turn() or board.busy():
		return
	var me := _picked_index()
	if me < 0 or mode != "act":
		return
	if battle.undo_move(me) == "undone":
		mode = "move"
		_after_change()


func ability_pressed() -> void:
	# Not while a unit is mid-move: its move could then be taken back after the ability
	# (a Barrage fired from a step forward, say).
	if not _ability_open():
		return
	if battle.use_ability(0) == "used":
		var a := battle.ability(0)
		_show_banner("%s: %s!" % [str(a.name), str(a.ability_name)], Style.GOLD)
		_after_change()


## End turn: once there are no units left to act; otherwise the button asks once.
func end_turn_pressed() -> void:
	if not _player_turn() or board.busy() or not _pending.is_empty():
		return
	var waiting := battle.ready_units().filter(func(i: int) -> bool: return not battle.units[i].moved).size()
	if waiting > 0 and not _confirm_end:
		_confirm_end = true
		_end_button.text = "%d unmoved: end?" % waiting
		_end_button.tooltip_text = "%d of your units haven't moved. Click again to end your turn." % waiting
		_fit_top_bar()
		return
	_confirm_end = false
	picked = -1
	_close_build()
	battle.end_turn()
	_after_change()
	_begin_enemy_turn()


# --- building ---------------------------------------------------------------------------------

func _open_build(b: int) -> void:
	_close_build()
	build_at = b
	mode = "build"
	board.selected = battle.buildings[b].cell
	_build_card = Style.panel(Color(Style.PANEL, 0.96), 14, 16)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	_build_card.add_child(column)
	column.add_child(Style.label("Build at the factory  ·  scrap %d" % battle.scrap[0], 22, Style.GOLD, true))
	# Two columns of buttons, each with the robot's picture, its name and its cost.
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	column.add_child(grid)
	for type: String in battle.buildable():
		var unit := battle.info(type)
		var button := Style.button("%s\n%d scrap" % [str(unit.name), int(unit.cost)], Vector2(250, 62), 18)
		button.alignment = HORIZONTAL_ALIGNMENT_LEFT
		var icon := Art.unit_icon(type, 0)
		if icon != null:
			button.icon = icon
			button.expand_icon = true
			button.add_theme_constant_override("icon_max_width", 48)
		button.disabled = battle.scrap[0] < int(unit.cost)
		button.tooltip_text = "%s Moves %d, %s." % [str(unit.about), int(unit.move), _attack_text(type)]
		if button.disabled:
			button.tooltip_text = "Need %d more scrap.\n%s" % [int(unit.cost) - battle.scrap[0], button.tooltip_text]
		button.pressed.connect(build_pressed.bind(type))
		grid.add_child(button)
	var close := Style.button("Close", Vector2(250, 46), 18)
	close.size_flags_horizontal = Control.SIZE_SHRINK_END
	close.pressed.connect(_close_build)
	column.add_child(close)
	add_child(_build_card)
	await get_tree().process_frame
	if _build_card != null:
		_build_card.position = Vector2(size.x - _build_card.size.x - 16, TOP_BAR + 16)
	board.refresh()


func build_pressed(type: String) -> void:
	if build_at < 0:
		return
	var result := battle.build(build_at, type)
	if result != "built":
		_say(result)
		return
	_close_build()
	_after_change()


func _close_build() -> void:
	if _build_card != null:
		_build_card.queue_free()
		_build_card = null
	build_at = -1
	if mode == "build":
		mode = "idle"
	board.selected = Board.NO_CELL
	board.refresh()


func _range_text(r: Array) -> String:
	return str(int(r[0])) if int(r[0]) == int(r[1]) else "%d-%d" % [int(r[0]), int(r[1])]


## "range 1", "range 3-5", or "can't attack" for a unit that hits nothing (a mender).
func _attack_text(type: String) -> String:
	for other: String in battle.rules.damage[type]:
		if battle.can_hit(type, other):
			return "range " + _range_text(battle.info(type).range)
	return "can't attack"


# --- the enemy's turn -------------------------------------------------------------------------

func _begin_enemy_turn() -> void:
	if battle.state != "playing":
		return
	mode = "enemy"
	_light()
	_show_banner("Enemy turn", Style.TEAM[1])
	_label_top()
	_show_info(board.hover)
	sound("enemy_turn")
	_enemy_wait = 0.9
	board.speed = 2.5 if fast_enemy else 1.0


## Plays the rest of the enemy's turn at once (tests, and nothing else).
func finish_enemy_turn() -> void:
	while battle.state == "playing" and battle.side == 1:
		AI.apply(battle, enemy_ai.next_action(battle))
	_pending = {}
	board.skip_animations()
	_after_change()
	_start_player_turn()


func _start_player_turn() -> void:
	board.speed = 1.0
	if battle.state != "playing":
		return
	mode = "idle"
	picked = -1
	_light()
	_show_banner("Your turn", Style.TEAM[0])
	_label_top()
	_show_info(board.hover)
	sound("your_turn")
	# The scrap from your buildings comes in just after the horn.
	sound("income", 1.0, 0.6)
	_save()


## One enemy action, once the last one has finished playing.
func _enemy_step() -> void:
	var action := enemy_ai.think(battle, THINK_MS)
	if action.is_empty():
		return   # still thinking: more next frame
	match str(action.kind):
		"act":
			var index := battle.unit_by_id(int(action.unit))
			if battle.move_unit(index, action.cell) == "moved":
				_pending = {"unit": int(action.unit), "then": str(action.action), "target": int(action.target), "enemy": true}
			else:
				battle.wait(index)   # never leave a unit the AI can't finish with
		"end":
			battle.end_turn()
			_after_change()
			_start_player_turn()
			return
		_:
			AI.apply(battle, action)
	_after_change()
	_enemy_wait = ENEMY_PAUSE * (0.35 if fast_enemy else 1.0)


## A move has landed: do what was meant to follow it.
func _land(pending: Dictionary) -> void:
	var index := battle.unit_by_id(int(pending.unit))
	if index < 0:
		return
	match str(pending.then):
		"act":
			mode = "act"
			_light()
			return
		"attack":
			var target := battle.unit_by_id(int(pending.get("target", -1)))
			if target < 0 or battle.attack(index, target) != "attacked":
				battle.wait(index)
		"capture":
			if not battle.capture(index) in ["captured", "capturing"]:
				battle.wait(index)
		_:
			battle.wait(index)
	if not pending.get("enemy", false):
		picked = -1
		mode = "idle"
	_after_change()


func _process(delta: float) -> void:
	if battle == null:
		return
	_banner_left -= delta
	_banner.modulate.a = clampf(_banner_left / 0.4, 0.0, 1.0)
	_toast_left -= delta
	_toast.visible = _toast_left > 0.0
	if _pause_card != null:
		return
	if not _pending.is_empty() and not board.busy():
		var pending := _pending
		_pending = {}
		_land(pending)
		return
	if auto_player != null and battle.state == "playing" and _pending.is_empty() and not board.busy():
		_enemy_wait -= delta
		if _enemy_wait <= 0.0:
			_auto_step()
		return
	if mode == "enemy" and battle.state == "playing" and battle.side == 1 and _pending.is_empty() and not board.busy():
		_enemy_wait -= delta
		if _enemy_wait <= 0.0:
			_enemy_step()


## --demo-screen=live: the AI plays both sides in real time (for the bench).
func _auto_step() -> void:
	var ai := auto_player if battle.side == 0 else enemy_ai
	var action := ai.think(battle, THINK_MS)
	if action.is_empty():
		return
	if str(action.kind) == "act":
		var index := battle.unit_by_id(int(action.unit))
		if battle.move_unit(index, action.cell) == "moved":
			_pending = {"unit": int(action.unit), "then": str(action.action), "target": int(action.target), "enemy": true}
		else:
			battle.wait(index)
	else:
		AI.apply(battle, action)
	_after_change()
	_enemy_wait = 0.15
	if battle.state != "playing":
		battle.setup(_map, DB.rules(), _options)
		board.reset_battle()
		_seen_events = 0
		_after_change()


# --- after every change -------------------------------------------------------------------------

func _after_change() -> void:
	_play_events()
	_label_top()
	if mode == "act" or mode == "move":
		_light()
	else:
		_label_actions()
	board.refresh()
	if battle.state == "over" and mode != "over" and auto_player == null:
		mode = "over"
		_light()
		# The result is kept at once (the card follows a second later), so leaving in
		# between can't lose a won mission.
		_record_result()
		get_tree().create_timer(1.0).timeout.connect(_show_end)


func _record_result() -> void:
	var saves: Node = get_tree().root.get_node("Saves")
	saves.forget_battle()
	var m := mission_data()
	if battle.winner != 0 or not result.is_empty():
		return
	if not m.is_empty():
		result = saves.record_win(m, battle.commanders[0], battle.round_number, int(battle.lost[0]))
	elif not battle.skirmish.is_empty():
		var key := str(battle.skirmish.get("size", "outpost"))
		var difficulty := str(battle.skirmish.get("difficulty", "standard"))
		var score: Dictionary = saves.skirmish_score(key, difficulty, battle.round_number, int(battle.lost[1]), int(battle.lost[0]), battle.buildings_of(0))
		var settings := skirmish_settings()
		var place: int = saves.record_skirmish(key, {"score": int(score.score), "rounds": battle.round_number, "lost": int(battle.lost[0]),
			"difficulty": difficulty, "style": str(battle.skirmish.get("style", "")), "seed": int(battle.skirmish.get("seed", 0)), "commander": str(battle.commanders[0]),
			"theme": str(settings.theme), "enemy": str(settings.enemy)})
		result = {"score": score, "rank": place, "key": key}


## Turns the battle's new events into animations and words.
func _play_events() -> void:
	while _seen_events < battle.events.size():
		var e: Dictionary = battle.events[_seen_events]
		_seen_events += 1
		match str(e.kind):
			"undo":
				board.undo_facing(int(e.unit))
			"move":
				board.animate_move(int(e.unit), e.path)
				var mover := battle.unit_by_id(int(e.unit))
				if mover >= 0:
					sound("move_" + str(battle.unit_info(mover).get("class", "foot")), randf_range(0.95, 1.05))
			"attack":
				var shooter := battle.unit_by_id(int(e.unit))
				var ranged := shooter >= 0 and battle.is_ranged(shooter)
				board.animate_attack(int(e.unit), e.to, e.to, int(e.damage), int(e.counter), e.at, ranged)
				sound("artillery" if ranged else "hit", randf_range(0.93, 1.07))
			"destroyed":
				board.animate_wreck(e.cell, {"id": -1 - int(e.unit), "type": str(e.type), "side": int(e.side), "cell": e.cell, "hp": int(battle.rules.hp), "done": false})
				sound("wreck")
			"captured":
				board.popup(e.cell, "Captured!", Style.GOLD)
				sound("captured")
			"capturing":
				board.popup(e.cell, "%d left" % int(e.left), Style.TEXT)
				sound("capture_tick")
				# A capture takes more than one turn: say so, or a half-taken yard looks won.
				var by := battle.unit_by_id(int(e.unit))
				if by >= 0 and int(battle.units[by].side) == 0 and auto_player == null:
					_note("Not yours yet: %d points left. Capture again next turn with the same unit." % int(e.left))
			"repaired":
				board.popup(e.cell, "+%d" % int(e.amount), Style.GOOD)
				sound("repair")
			"barrage":
				board.popup(e.cell, "-%d" % int(e.damage), Style.BAD)
				sound("artillery", randf_range(0.93, 1.07))
			"built":
				board.popup(e.cell, "+%s" % str(battle.info(str(e.type)).name), Style.TEXT)
				sound("build")
			"ability":
				sound("ability")
				if int(e.side) == 1:
					var a := battle.ability(1)
					_show_banner("%s: %s!" % [str(a.get("name", "The enemy")), str(a.get("ability_name", "power up"))], Style.TEAM[1])


func _label_top() -> void:
	var yours := battle.side == 0
	# Whose turn in words as well as colour (if the bar has room; End turn also reads
	# "Enemy moving…" and the info card says so).
	_round_label.text = "Round %d  ·  %s" % [battle.round_number, "Your turn" if yours else "Enemy turn"]
	_round_label.add_theme_color_override("font_color", Style.TEAM[0] if yours else Style.TEAM[1])
	_round_label.tooltip_text = "Your turn: move, fight, capture and build, then End turn." if yours else "The enemy's turn plays itself. Menu pauses it."
	_scrap_label.text = "Scrap %d +%d" % [battle.scrap[0], battle.income(0)]
	var a := battle.ability(0)
	_commander_label.text = str(a.name)
	var charge := maxi(1, int(a.get("charge", 1)))
	var power := mini(int(battle.power[0]), charge)
	_power_bar.max_value = charge
	_power_bar.value = power
	var meter := "Charged." if power >= charge else "Charging: %d of %d." % [power, charge]
	var rank := int(a.get("rank", 1))
	_commander_label.tooltip_text = "%s%s %s's %s: %s It charges as your units deal and take damage." % ["%s, rank %d of 3. " % [str(a.name), rank] if rank > 1 else "", meter, str(a.name), str(a.ability_name), str(a.about)]
	_ability_button.text = str(a.ability_name) if not battle.boosted[0] else "%s on" % str(a.ability_name)
	_ability_button.disabled = not battle.ability_ready(0) or not _ability_open()
	_ability_button.tooltip_text = "%s\n%s's %s: %s It charges as your units deal and take damage." % [_ability_state(), str(a.name), str(a.ability_name), str(a.about)]
	if battle.ability_ready(0) and _ability_open():
		_ability_button.add_theme_color_override("font_color", Style.GOLD)
	else:
		_ability_button.remove_theme_color_override("font_color")
	if mode == "enemy" or (battle.side == 1 and battle.state == "playing"):
		_end_button.text = "Enemy moving…"
		_end_button.tooltip_text = "The enemy is moving. Menu pauses."
		_confirm_end = false
	elif not _confirm_end:
		_end_button.text = "End turn"
		_end_button.tooltip_text = "End your turn (Space)"
	_end_button.disabled = not _player_turn()
	_fit_top_bar()


## When the bar's left part wouldn't fit beside its pinned buttons (large text with a
## wide font), drops "· Your turn" from the round, then the rank stars (the rank is in
## the commander's tooltip too).
func _fit_top_bar() -> void:
	var right: Control = _end_button.get_parent()
	var room := size.x - 20.0 - right.get_combined_minimum_size().x - 8.0
	_rank_stars.visible = int(battle.ability(0).get("rank", 1)) > 1
	if _top_left.get_combined_minimum_size().x > room:
		_round_label.text = "Round %d" % battle.round_number
	if _top_left.get_combined_minimum_size().x > room:
		_rank_stars.visible = false


## Why the ability can or can't be used now, for its button's tooltip.
func _ability_state() -> String:
	var a := battle.ability(0)
	var charge := maxi(1, int(a.get("charge", 1)))
	if battle.boosted[0]:
		return "%s is on." % str(a.ability_name)
	if int(battle.power[0]) < charge:
		return "Charging: %d of %d." % [int(battle.power[0]), charge]
	if battle.side != 0 or mode == "enemy":
		return "Charged: use it on your turn."
	if mode in ["move", "act"] or not _pending.is_empty():
		return "Charged: finish or undo this unit's move first."
	if mode == "build":
		return "Charged: close the build card first."
	return "Charged: click to use it."


func _label_actions() -> void:
	var me := _picked_index()
	_actions.visible = mode == "act" and me >= 0 and _player_turn()
	if _actions.visible:
		_capture_button.visible = battle.can_capture(me)
		var b := battle.building_at(battle.units[me].cell)
		if _capture_button.visible and b >= 0:
			var building: Dictionary = battle.buildings[b]
			var left := int(building.capture) if int(building.capturer) == picked else int(battle.rules.capture_points)
			_capture_button.text = "Capture  %d → %d" % [left, maxi(0, left - int(battle.units[me].hp))]
		_place_actions()
	_label_top()


func _label_speed() -> void:
	_speed_button.tooltip_text = ("The enemy's turn plays fast. Click for steady (easier to follow)." if fast_enemy
		else "The enemy's turn plays steady, easy to follow. Click for fast.")
	_speed_button.queue_redraw()


# --- words ------------------------------------------------------------------------------------

## The info card: the unit under the mouse (or picked), and the ground there.
func _show_info(cell: Vector2i) -> void:
	if cell == Board.NO_CELL:
		cell = battle.units[_picked_index()].cell if _picked_index() >= 0 else Board.NO_CELL
	if cell == Board.NO_CELL:
		if mode == "enemy" or (battle.side == 1 and battle.state == "playing"):
			_info_label.text = "The enemy is moving. Menu pauses."
		else:
			# Two lines, so "Right-click" never breaks at its hyphen.
			_info_label.text = "Click one of your units to move it.\nRight-click to step back."
		return
	var lines := PackedStringArray()
	var at := battle.unit_at(cell)
	if at >= 0:
		var u: Dictionary = battle.units[at]
		var unit := battle.unit_info(at)
		lines.append("%s  (%s)  ·  %d/%d" % [battle.unit_name(at), "yours" if int(u.side) == 0 else "enemy", int(u.hp), int(battle.rules.hp)])
		lines.append("Moves %d  ·  %s%s%s" % [battle.move_points(at), _attack_text(str(u.type)), "  ·  flies" if battle.is_air(at) else "", "  ·  captures" if bool(unit.get("captures", false)) else ""])
		if str(u.type) == "commander" and int(u.side) == 1:
			lines.append("The enemy commander. Destroy it to win.")
		else:
			lines.append(str(unit.about))
	var t := battle.terrain(cell)
	var ground := "%s  ·  height %d  ·  cover %d%%" % [str(t.name), battle.level(cell), roundi(float(t.defence) * 100.0)]
	var b := battle.building_at(cell)
	if b >= 0:
		var owner := int(battle.buildings[b].owner)
		ground += "  ·  %s, pays %d" % ["yours" if owner == 0 else ("the enemy's" if owner == 1 else "nobody's"), int(battle.rules.income.get(str(battle.buildings[b].kind), 0))]
	lines.append(ground)
	if b >= 0:
		var building: Dictionary = battle.buildings[b]
		var taker := battle.unit_by_id(int(building.capturer))
		if taker >= 0 and int(building.capture) < int(battle.rules.capture_points):
			var points := "%d of %d points left" % [int(building.capture), int(battle.rules.capture_points)]
			if int(battle.units[taker].side) == 0:
				lines.append("You're capturing it: %s. Capture again each turn until it's yours." % points)
			else:
				lines.append("The enemy is capturing it: %s. Drive them off to stop it." % points)
	if b >= 0 and str(battle.buildings[b].kind) == "hq":
		lines.append("Capture it to win." if int(battle.buildings[b].owner) == 1 else "If it's captured, you lose.")
	_info_label.text = "\n".join(lines)


## The forecast card by the mouse: the hit, and the hit back.
func _show_forecast(me: int, target: int, from: Vector2i) -> void:
	_forecast_label.text = forecast_text(me, target, from)
	_forecast.visible = true
	_forecast.reset_size()
	var at := get_local_mouse_position() + Vector2(24, 16)
	at.x = minf(at.x, size.x - _forecast.size.x - 8)
	at.y = minf(at.y, size.y - _forecast.size.y - 8)
	_forecast.position = at


func forecast_text(me: int, target: int, from: Vector2i) -> String:
	var f := battle.forecast(me, target, from)
	var a: Dictionary = battle.units[me]
	var t: Dictionary = battle.units[target]
	var lines := PackedStringArray()
	# Two of a kind read as yours and theirs.
	var same := battle.unit_name(me) == battle.unit_name(target)
	var mine := ("Your %s" if same else "%s") % battle.unit_name(me)
	var theirs := ("their %s" if same else "%s") % battle.unit_name(target)
	lines.append("%s hits %s:  %d → %d%s" % [mine, theirs, int(t.hp), int(f.target_hp), "  destroyed!" if bool(f.kills) else ""])
	if int(f.counter) > 0:
		lines.append("%s hits back:  %d → %d%s" % [("Their %s" % battle.unit_name(target)) if same else theirs, int(a.hp), int(f.attacker_hp), "  destroyed!" if bool(f.dies) else ""])
	elif not bool(f.kills):
		if battle.is_ranged(me):
			lines.append("Fired from range: no hit back.")
		elif battle.is_ranged(target):
			lines.append("%s can't hit back up close." % battle.unit_name(target))
		elif not battle.can_hit(str(t.type), str(a.type)):
			lines.append("%s can't hit back." % battle.unit_name(target))
		else:
			lines.append("No hit back.")
	if float(f.get("guard", 0.0)) > 0.0:
		lines.append("Behind Bulwark: %d%% less" % roundi(float(f.guard) * 100.0))
	if float(f.get("counter_guard", 0.0)) > 0.0 and int(f.counter) > 0:
		lines.append("Your Bulwark: the hit back is %d%% less" % roundi(float(f.counter_guard) * 100.0))
	if battle.is_air(target):
		lines.append("In the air: no cover.")
	elif float(f.defence) > 0.0:
		var why := str(battle.terrain(t.cell).name).to_lower()
		if int(f.height) > 0:
			why += ", high ground"
		lines.append("Their cover: %d%% (%s)" % [roundi(float(f.defence) * 100.0), why])
	if battle.is_ranged(me) and battle.level(from) > battle.level(t.cell):
		lines.append("High ground: +1 range")
	return "\n".join(lines)


func _show_banner(text: String, colour: Color) -> void:
	_banner.text = text
	_banner.add_theme_color_override("font_color", colour)
	_banner_left = 1.6


## Plays a sound effect by id (audio/manifest.json), if the Audio autoload is there;
## `delay` seconds from now (it still plays if the battle closes meanwhile).
func sound(id: String, pitch := 1.0, delay := 0.0) -> void:
	var audio := get_tree().root.get_node_or_null("Audio") if is_inside_tree() else null
	if audio == null:
		return
	if delay > 0.0:
		get_tree().create_timer(delay).timeout.connect(audio.play.bind(id, pitch))
	else:
		audio.play(id, pitch)


func _say(text: String) -> void:
	sound("error")
	_toast.text = text
	_toast_left = 2.5


## A quiet note at the bottom (no error sound), for a few seconds.
func _note(text: String) -> void:
	_toast.text = text
	_toast_left = 3.5


func _save() -> void:
	if auto_player == null:
		get_tree().root.get_node("Saves").save_battle(battle)


# --- pause and the end --------------------------------------------------------------------------

func toggle_pause() -> void:
	if _end_card != null or mode == "over":
		return
	if _pause_card != null:
		_pause_card.queue_free()
		_pause_card = null
		return
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.04, 0.06, 0.6)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_STOP
	add_child(veil)
	_pause_card = veil
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.add_child(centre)
	var card := Style.panel(Style.PANEL, 16, 28)
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	card.add_child(column)
	column.add_child(Style.label("Paused", 36, Style.TEXT, true))
	_goal_lines(column, 0.8, false)
	var resume := Style.primary("Resume", Vector2(320, 60))
	resume.pressed.connect(toggle_pause)
	resume.size_flags_horizontal = SIZE_SHRINK_CENTER
	column.add_child(resume)
	var guide := Style.button("Field guide", Vector2(320, 52))
	guide.tooltip_text = "How to win, and what every unit, ground, building and commander does"
	guide.pressed.connect(open_guide)
	guide.size_flags_horizontal = SIZE_SHRINK_CENTER
	column.add_child(guide)
	var settings := Style.button("Settings", Vector2(320, 52))
	settings.pressed.connect(func() -> void:
		var panel := SettingsPanel.new()
		add_child(panel)
		panel.closed.connect(func(rebuild: bool) -> void:
			if rebuild:
				rebuild_hud()))
	settings.size_flags_horizontal = SIZE_SHRINK_CENTER
	column.add_child(settings)
	var restart := Style.button("Restart the battle", Vector2(320, 52))
	restart.pressed.connect(func() -> void:
		if restart.text != "Yes, start over":
			restart.text = "Yes, start over"
			return
		finished.emit("restart"))
	restart.size_flags_horizontal = SIZE_SHRINK_CENTER
	column.add_child(restart)
	var leave := Style.button("Save and quit to title", Vector2(320, 52))
	leave.pressed.connect(func() -> void:
		_save()
		finished.emit("title"))
	leave.size_flags_horizontal = SIZE_SHRINK_CENTER
	column.add_child(leave)


## The Field guide over the paused battle, open at `tab`. The pause card hides behind it
## (still there, so the battle stays paused) and comes back when it closes.
func open_guide(tab := "win") -> void:
	if _guide != null or _pause_card == null:
		return
	_guide = Guide.new()
	_guide.standalone = false
	_guide.palette = board.theme()
	_guide.tab = tab
	add_child(_guide)
	_pause_card.visible = false
	_guide.closed.connect(close_guide)


func close_guide() -> void:
	if _guide == null:
		return
	_guide.queue_free()
	_guide = null
	if _pause_card != null:
		_pause_card.visible = true


## How a battle is won and lost, in the briefing and the pause card, with this battle's
## commanders' names.
func goals() -> Array:
	return [
		"Win by any one of these:",
		"   •  Destroy %s, the enemy commander" % _name(1),
		"   •  Capture their headquarters",
		"   •  Destroy every enemy machine",
		"You lose if %s falls, your headquarters is taken, or your army is gone." % _name(0),
	]


const GOAL_TIPS := [
	"Commanders and headquarters carry a gold star.",
	"Every building you hold pays 10 scrap a turn: take the salvage yards with scavengers,",
	"then spend the scrap at your factory to build more machines.",
]


## A side's commander's name.
func _name(owner: int) -> String:
	return str(battle.ability(owner).get("name", "your commander" if owner == 0 else "the enemy commander"))


## The campaign mission this battle is ({} in a skirmish).
func mission_data() -> Dictionary:
	return DB.mission(battle.mission) if battle.mission != "" else {}


## The goals (and, in the briefing, the tips) into a column.
func _goal_lines(column: VBoxContainer, size_k: float, tips: bool) -> void:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 2)
	column.add_child(box)
	for line: String in goals():
		var bullet := line.begins_with(" ")
		if line.begins_with("You lose"):
			var gap := Control.new()
			gap.custom_minimum_size = Vector2(0, 6)
			box.add_child(gap)
		box.add_child(Style.label(line, roundi(22 * size_k), Style.TEXT if bullet else Style.GOLD, not bullet))
	if tips:
		var gap := Control.new()
		gap.custom_minimum_size = Vector2(0, 6)
		box.add_child(gap)
		for line: String in GOAL_TIPS:
			box.add_child(Style.label(line, roundi(19 * size_k), Style.MUTED))


## A wrapped paragraph `width` wide.
static func _paragraph(text: String, size: int, colour: Color, width: float) -> Label:
	var l := Style.label(text, size, colour)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(width, 0)
	return l


## A new battle opens with what to do (a mission: its title and briefing first). It holds
## the battle like the pause card (Esc or Begin closes it).
func show_briefing() -> void:
	if _pause_card != null:
		return
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.04, 0.06, 0.6)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_STOP
	add_child(veil)
	_pause_card = veil
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.add_child(centre)
	var card := Style.panel(Style.PANEL, 16, 30)
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	card.add_child(column)
	var m := mission_data()
	if m.is_empty():
		column.add_child(Style.label("Defeat %s's raiders" % _name(1), 40, Style.TEAM[0], true))
		for line: String in skirmish_lines():
			column.add_child(_paragraph(line, 20, Style.MUTED, 820))
	else:
		column.add_child(Style.label(str(m.get("title", "")), 40, Style.TEAM[0], true))
		column.add_child(_paragraph(str(m.get("briefing", "")), 20, Style.TEXT, 820))
	column.add_child(Style.label("You lead %s's crew (teal, square flags). %s's raiders fly red, pointed flags." % [_name(0), _name(1)], 20, Style.MUTED))
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, 6)
	column.add_child(gap)
	# A mission's briefing is longer: its tips stay for the skirmish (and the first mission).
	_goal_lines(column, 1.0, m.is_empty() or DB.missions().size() > 0 and str(DB.missions()[0].mission.id) == battle.mission)
	var begin := Style.primary("Begin", Vector2(320, 60))
	begin.pressed.connect(toggle_pause)
	var row := CenterContainer.new()
	row.custom_minimum_size = Vector2(0, 76)
	row.add_child(begin)
	column.add_child(row)


## The skirmish's map, the enemy commander and their ability, the difficulty and how it
## scores, for the briefing.
func skirmish_lines() -> Array:
	var settings := skirmish_settings()
	var size := str(settings.size)
	var d := DB.difficulty(str(settings.difficulty))
	var out := []
	if size == "outpost":
		out.append("The Outpost: a ruined frontier camp split by a river, with salvage yards worth fighting over.")
	else:
		out.append("%s (%s): %d × %d tiles, from seed %d." % [DB.skirmish_title(settings), str(DB.THEME_NAMES.get(settings.theme, "Frontier")), battle.width, battle.height, int(settings.seed)])
	out.append("Difficulty: %s. %s at rank %d.   Par: %d rounds." % [str(d.name), _name(1), int(battle.ranks[1]), int(DB.SKIRMISH_PAR.get(size, 14))])
	var foe := battle.ability(1)
	out.append("%s's %s: %s" % [_name(1), str(foe.get("ability_name", "ability")), str(foe.get("about", ""))])
	out.append("Score: win fast, destroy their machines, keep yours and hold buildings.")
	return out


func _show_end() -> void:
	if _end_card != null:
		return
	_record_result()
	var won := battle.winner == 0
	var m := mission_data()
	sound("win" if won else "lose")
	var veil := ColorRect.new()
	veil.color = Color(0.03, 0.04, 0.06, 0.55)
	veil.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.mouse_filter = MOUSE_FILTER_STOP
	add_child(veil)
	_end_card = veil
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	veil.add_child(centre)
	var card := Style.panel(Style.PANEL, 16, 30)
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	# The campaign's last mission carries an epilogue; its first win ends the campaign.
	var epilogue := str(m.get("epilogue", "")) if won else ""
	var title := "Campaign complete" if epilogue != "" and bool(result.get("first", false)) else ("Victory" if won else "Defeat")
	column.add_child(Style.label(title, 52, Style.GOLD if won else Style.BAD, true))
	column.add_child(Style.label(end_reason(), 22))
	if m.is_empty():
		_skirmish_end(column, won)
		return
	var par: Dictionary = m.get("par", {})
	if won:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 16)
		column.add_child(row)
		row.add_child(Style.label("Grade %s" % str(result.grade), 40, Style.GOLD, true))
		if bool(result.new_best):
			var best := Style.label("New best", 22, Style.GOOD, true)
			best.size_flags_vertical = SIZE_SHRINK_CENTER
			row.add_child(best)
	column.add_child(Style.label("Rounds %d (par %d)  ·  units lost %d (par %d)  ·  enemy destroyed %d" % [battle.round_number, int(par.get("rounds", 0)), battle.lost[0], int(par.get("lost", 0)), battle.lost[1]], 20, Style.MUTED))
	if won:
		for who: String in result.unlocked:
			var c := DB.commander(who)
			column.add_child(Style.label("%s joins your crew, with %s." % [str(c.get("name", who)), str(c.get("ability_name", "an ability"))], 22, Style.GOOD, true))
		if int(result.rank) > 0:
			column.add_child(Style.label("%s reaches rank %d: %s grows stronger." % [_name(0), int(result.rank), str(battle.ability(0).get("ability_name", "the ability"))], 22, Style.GOLD, true))
		if epilogue != "":
			column.add_child(_paragraph(epilogue, 21, Style.TEXT, 720.0))
		# The last mission of an act (not the campaign's): the act is done, the next one opens.
		var acts: Array = DB.campaign().get("acts", [])
		var a := DB.act_index(battle.mission)
		if a >= 0 and a + 1 < acts.size() and str(acts[a].missions[-1].id) == battle.mission:
			column.add_child(Style.label("Act complete: %s" % str(acts[a].title), 26, Style.GOLD, true))
			column.add_child(_paragraph("Next, %s: %s" % [str(acts[a + 1].title), str(acts[a + 1].get("about", ""))], 20, Style.MUTED, 720.0))
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_child(buttons)
	if won:
		if DB.next_mission(battle.mission) != "":
			var next := Style.primary("Next mission", Vector2(260, 60))
			next.pressed.connect(func() -> void: finished.emit("next"))
			buttons.add_child(next)
	else:
		var again := Style.primary("Try again", Vector2(260, 60))
		again.pressed.connect(func() -> void: finished.emit("restart"))
		buttons.add_child(again)
	var back := Style.button("Campaign", Vector2(220, 60))
	back.pressed.connect(func() -> void: finished.emit("campaign"))
	buttons.add_child(back)


## A skirmish's end card: on a win the score, its parts and the top five (the new entry
## in gold), then Play again (a new seed), Same map and Title; on a loss Try again (the
## same map), New map and Title. Outpost has one map: Play again and Try again replay it.
func _skirmish_end(column: VBoxContainer, won: bool) -> void:
	var settings := skirmish_settings()
	var outpost := str(settings.size) == "outpost"
	var buttons := HBoxContainer.new()
	buttons.add_theme_constant_override("separation", 12)
	buttons.alignment = BoxContainer.ALIGNMENT_CENTER
	if not won:
		column.add_child(Style.label("%s  ·  Rounds %d  ·  units lost %d  ·  enemy destroyed %d" % [DB.skirmish_title(settings), battle.round_number, battle.lost[0], battle.lost[1]], 20, Style.MUTED))
		column.add_child(Style.label("A loss scores nothing.", 20, Style.MUTED))
		column.add_child(buttons)
		var again := Style.primary("Try again", Vector2(240, 60))
		again.tooltip_text = "The same map again"
		again.pressed.connect(func() -> void: finished.emit("restart"))
		buttons.add_child(again)
		if not outpost:
			var other := Style.button("New map", Vector2(200, 60))
			other.tooltip_text = "Same choices, another seed"
			other.pressed.connect(func() -> void: finished.emit("new_map"))
			buttons.add_child(other)
		_title_button(buttons)
		return
	var score: Dictionary = result.get("score", {})
	var place := int(result.get("rank", 0))
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 16)
	column.add_child(top)
	top.add_child(Style.label("Score %s" % Style.thousands(int(score.get("score", 0))), 40, Style.GOLD, true))
	var where := Style.label(("New best" if place == 1 else "%s in the top five" % _ordinal(place)) if place > 0 else "Not in the top five this time", 22, Style.GOOD if place > 0 else Style.MUTED, true)
	where.size_flags_vertical = SIZE_SHRINK_CENTER
	top.add_child(where)
	var halves := HBoxContainer.new()
	halves.add_theme_constant_override("separation", 32)
	column.add_child(halves)
	var parts := GridContainer.new()
	parts.columns = 2
	parts.add_theme_constant_override("h_separation", 24)
	parts.add_theme_constant_override("v_separation", 2)
	halves.add_child(parts)
	var lines := [
		["A win", int(score.get("base", 0))],
		["Rounds %d (par %d)" % [battle.round_number, int(score.get("par", 0))], int(score.get("rounds", 0))],
		["Enemy destroyed %d" % battle.lost[1], int(score.get("destroyed", 0))],
		["Units lost %d" % battle.lost[0], int(score.get("lost", 0))],
		["Buildings held %d" % battle.buildings_of(0), int(score.get("held", 0))],
	]
	for line: Array in lines:
		parts.add_child(Style.label(str(line[0]), 20, Style.TEXT))
		var points := Style.label(("+" if int(line[1]) > 0 else "") + Style.thousands(int(line[1])) if int(line[1]) != 0 else "0", 20, Style.BAD if int(line[1]) < 0 else Style.TEXT, true)
		points.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		parts.add_child(points)
	parts.add_child(Style.label("× %s (%s)" % [str(DB.difficulty(str(settings.difficulty)).name), str(score.get("factor", 1.0))], 20, Style.MUTED))
	parts.add_child(Control.new())
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 4)
	halves.add_child(table)
	table.add_child(Style.label("Top five: %s" % ("Outpost" if outpost else str(settings.size).capitalize() + " maps"), 20, Style.GOLD, true))
	table.add_child(Skirmish.top_table(get_tree().root.get_node("Saves").top_scores(str(result.get("key", settings.size))), place))
	column.add_child(buttons)
	var again := Style.primary("Play again", Vector2(240, 60))
	again.tooltip_text = "The same choices on a new map" if not outpost else "The Outpost again"
	again.pressed.connect(func() -> void: finished.emit("restart" if outpost else "new_map"))
	buttons.add_child(again)
	if not outpost:
		var same := Style.button("Same map", Vector2(200, 60))
		same.tooltip_text = "This map again (seed %d)" % int(settings.seed)
		same.pressed.connect(func() -> void: finished.emit("restart"))
		buttons.add_child(same)
	_title_button(buttons)


func _title_button(row: HBoxContainer) -> void:
	var title := Style.button("Title", Vector2(180, 60))
	title.pressed.connect(func() -> void: finished.emit("title"))
	row.add_child(title)


static func _ordinal(n: int) -> String:
	return ["", "1st", "2nd", "3rd", "4th", "5th"][clampi(n, 0, 5)]


func end_reason() -> String:
	var won := battle.winner == 0
	match battle.reason:
		"commander":
			return "%s has fallen. The raiders scatter." % _name(1) if won else "%s has fallen." % _name(0)
		"hq":
			return "You took their headquarters." if won else "They took your headquarters."
		"routed":
			return "Not one of their machines is left." if won else "Not one of your machines is left."
	return ""


## For recorded frames: what --demo-screen asks to show.
func demo(rounds: int, screen: String) -> void:
	var bot := AI.new()
	while battle.state == "playing" and battle.round_number <= rounds:
		(bot if battle.side == 0 else enemy_ai).play_turn(battle)
	_seen_events = battle.events.size()
	if battle.side == 1 and battle.state == "playing":
		enemy_ai.play_turn(battle)
		_seen_events = battle.events.size()
	mode = "idle"
	_after_change()
	match screen:
		"select", "forecast":
			for i in battle.units.size():
				if battle.can_move(i) and not battle.is_ranged(i):
					_pick(i)
					if screen == "forecast" and not board.lit_attack.is_empty():
						var cell: Vector2i = board.lit_attack.keys()[0]
						board.hover = cell
						var target := battle.unit_at(cell)
						var from := _attack_cell(i, target)
						board.path = battle.path_to(i, from)
						_forecast.visible = true
						_forecast_label.text = forecast_text(i, target, from)
						_forecast.reset_size()
						_forecast.position = board.position + board.cell_top(cell) + Vector2(30, -20)
						_hold_hover = true
					if screen == "select" or not board.lit_attack.is_empty():
						break
		"build":
			for b in battle.buildings.size():
				if battle.can_build_at(b):
					_open_build(b)
					break
		"pause":
			toggle_pause()
		"briefing":
			show_briefing()
		"settings":
			toggle_pause()
			add_child(SettingsPanel.new())
		"over", "lost":
			battle._finish(0 if screen == "over" else 1, "commander")
			_after_change()
			_show_end()
		"live":
			auto_player = AI.new()
			mode = "idle"
	_banner_left = 0.0
