extends Control
## One level, start to finish: the intro card, the HUD (clock, population bar, coins,
## score, combo), the toolbar, pause, and the results with stars. The city's rules are
## in scripts/city/city.gd and the map is drawn by scripts/board.gd; this screen only
## connects them and tells the player what's going on.

signal finished(action: String)   # "next", "retry" or "levels"

const DB := preload("res://scripts/db.gd")
const City := preload("res://scripts/city/city.gd")
const Board := preload("res://scripts/board.gd")
const Style := preload("res://scripts/ui/style.gd")
const Towns := preload("res://scripts/city/towns.gd")
## What each trouble is, for a 500 Towns intro in the first few towns that have it.
const TROUBLE_HINTS := {
	"fires": "Fires: click one to put it out",
	"blackouts": "Blackouts: click a broken power plant to repair it",
	"jams": "Traffic jams: click one to clear it",
}
const TOP_BAR := 64.0
const TOOL_BAR := 86.0
const NEEDS := {
	"road": "Needs a road that reaches the highway",
	"power": "Needs power: a working power plant nearby, joined to a road",
	"traffic": "Stuck in a traffic jam: click the jam to clear it",
	"shop": "Needs a shop nearby to grow",
	"smoke": "Smoke nearby stops it growing",
	"jobs": "Needs jobs nearby: a factory or a big shop",
	"people": "Needs more people living nearby",
	"workers": "Needs more workers (people) nearby",
}

var level_index := 0
var level: Dictionary = {}
var city: City
var board: Board
## "intro", "playing", "paused" or "over"
var phase := "intro"
var new_best := false
## 500 Towns: the town being played, and (once built) how many towns it moved you up.
var town := 0
var town_jump := 0

var _timer: Label
var _pop_bar: ProgressBar
var _pop_text: Label
var _coins: Label
var _score: Label
var _combo: Label
var _info: Label
var _tool_buttons := {}
var _overlay: Control
var _over_delay := 0.0
var _audio: Node
var _last_multiplier := 1
var _last_tick := -1
## --demo-screen=live: the bot keeps building in real time (for --demo-bench).
var _live := false
var _live_plan: Array = []
var _undo_button: Button


func _ready() -> void:
	# A screen's parent is a plain Node, so anchors would give it no size: set it,
	# and again whenever the window changes shape (fullscreen on a 16:10 laptop).
	size = get_viewport_rect().size
	get_viewport().size_changed.connect(_on_resize)
	mouse_filter = MOUSE_FILTER_IGNORE
	theme = Style.theme()
	_audio = get_tree().root.get_node("Audio")


func _on_resize() -> void:
	size = get_viewport_rect().size
	if board != null:
		_fit_board()


## Builds the level (0-based index into data/levels.json) and shows its intro card.
## (index past the last level is the endless mode, on a map made from the seed.)
func start(index: int, seed_value: int = 0) -> void:
	const Mapgen := preload("res://scripts/city/mapgen.gd")
	level_index = index
	var seed_used := seed_value if seed_value != 0 else randi()
	if index == DB.levels().size() + 1:
		# 500 Towns: the town the ladder is on (or the one asked for), on its own seed.
		town = seed_value if seed_value > 0 else int(get_tree().root.get_node("Progress").town())
		level = Towns.level(town)
		town = int(level.town)
		seed_used = int(level.seed)
	else:
		level = DB.level(index) if index < DB.levels().size() else Mapgen.endless_level(seed_used, DB.endless())
	city = City.new()
	city.setup(level, DB.buildings(), seed_used)
	for child in get_children():
		child.queue_free()
	_tool_buttons.clear()
	_build()
	_show_intro()


func _process(delta: float) -> void:
	if city == null:
		return
	if phase == "playing":
		if _live:
			preload("res://scripts/city/bot.gd").act(city, _live_plan)
		city.update(delta)
		_countdown()
		if city.state != "playing":
			phase = "over"
			board.interactive = false
			_over_delay = 1.0
			# Saved the moment it's won (or an endless run ends), not when the results
			# appear a second later.
			# (An endless run where nothing was built isn't a score worth keeping.)
			if towns():
				if city.state == "won":
					town_jump = Towns.jump(city.time_left, float(level.time), float(level.par), town)
					get_tree().root.get_node("Progress").record_town(town, town_jump)
			elif city.state == "won" or (city.state == "ended" and city.score > 0):
				new_best = get_tree().root.get_node("Progress").record(str(level.id), city.stars(), city.score)
	elif phase == "over" and _overlay == null:
		_over_delay -= delta
		if _over_delay <= 0.0:
			_show_results()
	_refresh_hud()


# --- what the player does ----------------------------------------------------------------

func select_tool(tool_id: String) -> void:
	board.tool = tool_id
	for id: String in _tool_buttons:
		_tool_buttons[id].button_pressed = id == tool_id


func begin() -> void:
	_close_overlay()
	phase = "playing"
	board.interactive = true


## Takes back the last click or drag (Undo button, or Z), if it still can be.
func undo() -> void:
	if phase == "playing" and not city.undo():
		_audio.play("error")


func toggle_pause() -> void:
	if phase == "playing":
		phase = "paused"
		board.interactive = false
		_show_pause()
	elif phase == "paused":
		_close_overlay()
		phase = "playing"
		board.interactive = true


# --- the screen -----------------------------------------------------------------------

func _build() -> void:
	var sky := Style.sky()
	add_child(sky)

	board = Board.new()
	board.city = city
	board.interactive = false
	_fit_board()
	add_child(board)
	board.happened.connect(_on_city_event)
	board.refused.connect(func(_reason: String) -> void: _audio.play("error"))
	board.turned.connect(func() -> void: _audio.play("turn"))

	# Top bar: level, clock, population, coins, score, combo, pause.
	var top := Style.panel(Style.PANEL, 0, 10)
	top.set_anchors_preset(PRESET_TOP_WIDE)
	top.custom_minimum_size = Vector2(0, TOP_BAR)
	add_child(top)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 22)
	top.add_child(row)
	row.add_child(Style.label(_short_title(), 20, Style.TEXT, true))
	_timer = Style.label("3:00", 30, Style.TEXT, true)
	row.add_child(_timer)
	var pop := VBoxContainer.new()
	pop.add_theme_constant_override("separation", 2)
	pop.size_flags_horizontal = SIZE_EXPAND_FILL
	row.add_child(pop)
	_pop_text = Style.label("", 15, Style.MUTED)
	pop.add_child(_pop_text)
	_pop_bar = ProgressBar.new()
	_pop_bar.show_percentage = false
	_pop_bar.custom_minimum_size = Vector2(0, 14)
	_pop_bar.add_theme_stylebox_override("background", Style.box(Style.PANEL_LIGHT, 7, Color.TRANSPARENT, 0, 0))
	_pop_bar.add_theme_stylebox_override("fill", Style.box(Style.ZONE.home, 7, Color.TRANSPARENT, 0, 0))
	_pop_bar.mouse_filter = MOUSE_FILTER_IGNORE
	pop.add_child(_pop_bar)
	_coins = Style.label("", 22, Style.GOLD, true)
	row.add_child(_coins)
	_score = Style.label("", 22, Style.TEXT, true)
	_score.custom_minimum_size = Vector2(190, 0)
	_score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(_score)
	_combo = Style.label("", 24, Style.ACCENT, true)
	_combo.custom_minimum_size = Vector2(70, 0)
	row.add_child(_combo)
	var pause := Style.button("Pause", Vector2(96, 44), 18)
	pause.set_meta("shortcut", "back")
	pause.pressed.connect(toggle_pause)
	row.add_child(pause)

	# Toolbar: one button per tool in this level, and the info line.
	var bottom := Style.panel(Style.PANEL, 0, 12)
	bottom.set_anchors_preset(PRESET_BOTTOM_WIDE)
	bottom.offset_top = -TOOL_BAR
	bottom.grow_vertical = Control.GROW_DIRECTION_BEGIN   # if it ever must grow, upwards
	add_child(bottom)
	var tools := HBoxContainer.new()
	tools.add_theme_constant_override("separation", 10)
	bottom.add_child(tools)
	var all_tools: Dictionary = DB.buildings().tools
	for tool_id: String in level.tools:
		var tool: Dictionary = all_tools[tool_id]
		var many: bool = level.tools.size() > 5
		var b := Style.button("%s\n%s" % [tool.name, "free" if int(tool.cost) == 0 else "%d coins" % int(tool.cost)], Vector2(104 if many else 124, 60), 15 if many else 16)
		b.toggle_mode = true
		var colour: Color = Style.ZONE.get(tool_id, Style.ROAD if tool_id == "road" else Style.BAD)
		b.add_theme_stylebox_override("pressed", Style.box(colour.darkened(0.15), 10, Style.GOLD, 3, 8))
		b.add_theme_stylebox_override("hover_pressed", Style.box(colour.darkened(0.05), 10, Style.GOLD, 3, 8))
		b.add_theme_stylebox_override("normal", Style.box(Style.PANEL_LIGHT, 10, colour, 2, 8))
		b.pressed.connect(select_tool.bind(tool_id))
		tools.add_child(b)
		_tool_buttons[tool_id] = b
	_info = Style.label("", 17, Style.TEXT)
	_info.size_flags_horizontal = SIZE_EXPAND_FILL
	_info.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	# Two lines at most: a long hint mustn't push the toolbar off the screen.
	_info.max_lines_visible = 2
	_info.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_info.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	tools.add_child(_info)
	_undo_button = Style.button("Undo", Vector2(88, 60), 16)
	_undo_button.set_meta("shortcut", "undo")
	_undo_button.tooltip_text = "Take back your last click or drag (Z), within %d seconds" % int(city.rules.undo_seconds)
	_undo_button.pressed.connect(undo)
	tools.add_child(_undo_button)
	for step in [-1, 1]:
		tools.add_child(_turn_button(step))
	select_tool("road")


# --- sound ---------------------------------------------------------------------------

## The sound for a city event, as [id, pitch], or [] for none. Growth pops climb in pitch
## with the combo and the stage, so a booming town sounds like it's going up.
static func sound_for(e: Dictionary) -> Array:
	match e.kind:
		"placed":
			return [{"road": "road", "bulldoze": "bulldoze"}.get(e.tool, "place"), 1.0]
		"grew":
			if e.points == 0:
				return []
			return ["pop", 1.0 + 0.06 * (e.multiplier - 1) + 0.04 * (e.level - 1)]
		"won", "ended":
			return ["win", 1.0]
		"milestone":
			return ["combo_up", 1.2]
		"undone":
			return ["turn", 0.8]
		"lost":
			return ["lose", 1.0]
		"fire", "fire_out", "burned", "combo_lost":
			return [e.kind, 1.0]
		"blackout":
			return ["power_down", 1.0]
		"repaired":
			return ["fixed", 1.0]
		"jam":
			return ["honk", 1.0]
		"unjammed":
			return ["cleared", 1.0]
	return []


func _on_city_event(e: Dictionary) -> void:
	if e.kind == "milestone":
		_banner("+%d:%02d   ·   %s people!" % [int(e.extra) / 60, int(e.extra) % 60, Style.thousands(int(e.population))])
	var sound := sound_for(e)
	if not sound.is_empty():
		_audio.play(sound[0], sound[1])
	if e.kind == "grew" and e.points > 0 and e.multiplier > _last_multiplier:
		_audio.play("combo_up", 1.0 + 0.05 * (e.multiplier - 2))
	if e.kind in ["grew", "combo_lost"]:
		_last_multiplier = 1 if e.kind == "combo_lost" else int(e.multiplier)


## A tick each second through the last ten, a little higher for the last three.
func _countdown() -> void:
	var secs := int(ceil(city.time_left))
	if secs <= 10 and secs > 0 and secs != _last_tick and city.state == "playing":
		_last_tick = secs
		_audio.play("tick", 1.25 if secs <= 3 else 1.0)


## A round button with a curved arrow that turns the map a quarter turn.
func _turn_button(step: int) -> Button:
	var b := Style.button("", Vector2(60, 60))
	b.tooltip_text = "Turn the map (%s)" % ("Q" if step < 0 else "E")
	b.set_meta("shortcut", "turn_left" if step < 0 else "turn_right")
	b.pressed.connect(func() -> void: board.rotate_view(step))
	b.draw.connect(func() -> void:
		var c := b.size / 2.0
		var r := 15.0
		# A three-quarter circle with an arrowhead at the end it turns towards.
		var a0 := -PI * 0.9 if step > 0 else -PI * 0.1
		var a1 := a0 + PI * 1.4 * step
		b.draw_arc(c, r, minf(a0, a1), maxf(a0, a1), 24, Style.TEXT, 4.0, true)
		var tip := c + Vector2(cos(a1), sin(a1)) * r
		var along := Vector2(-sin(a1), cos(a1)) * step
		var out := Vector2(cos(a1), sin(a1))
		b.draw_colored_polygon(PackedVector2Array([tip + along * 9.0, tip - out * 7.0, tip + out * 7.0]), Style.TEXT))
	return b


func _fit_board() -> void:
	var view := get_viewport_rect().size
	var area := Rect2(0, TOP_BAR, view.x, view.y - TOP_BAR - TOOL_BAR)
	board.fit(area)
	board.play_area = area
	board.min_badge_y = TOP_BAR + 6.0


func _refresh_hud() -> void:
	var secs := int(ceil(city.time_left))
	_timer.text = "%d:%02d" % [secs / 60, secs % 60]
	_timer.add_theme_color_override("font_color", Style.BAD if secs <= 30 and phase == "playing" else Style.TEXT)
	var pop := city.population()
	var target := int(level.target)
	if endless():
		# The bar fills toward the next bonus minute.
		target = city.next_milestone()
	_pop_bar.max_value = target
	_pop_bar.value = mini(pop, target)
	_pop_text.text = ("Population %s   ·   next minute at %s" if endless() else "Population %s / %s") % [Style.thousands(pop), Style.thousands(target)]
	if towns():
		var par_left := float(level.time) - float(level.par)
		_pop_text.text += "   ·   par %s" % clock(par_left) if city.time_left >= par_left or city.state == "won" else "   ·   past par"
	_coins.text = "%s coins  +%.1f/s" % [Style.thousands(int(city.coins)), city.income_per_second()]
	_score.text = "Score %s" % Style.thousands(city.score)
	_combo.text = "x%d" % city.multiplier if city.multiplier > 1 else ""
	_undo_button.disabled = phase != "playing" or not city.can_undo()
	_info.text = info_text()


## The info line: what's under the mouse, or what the selected tool does.
func info_text() -> String:
	var tool: Dictionary = DB.buildings().tools[board.tool]
	var cell := board.hover
	if not city.in_bounds(cell) or not phase in ["playing", "frozen"]:
		return "%s: %s" % [tool.name, tool.hint]
	var t := city.tile(cell)
	if t.fire > 0.0:
		return "FIRE! Click it to put it out (+%d)" % int(city.rules.fire_points)
	if t.broken > 0.0:
		return "BLACKOUT! Click the power plant to repair it (+%d)" % int(city.rules.fix_points)
	if t.jam > 0.0:
		return "TRAFFIC JAM! Click it to clear it (+%d)" % int(city.rules.jam_points)
	var p := board.current_preview()
	if p.get("ok", false):
		var parts := ["%s: %s" % [tool.name, "free" if p.cost == 0 else "%d coins" % p.cost]]
		if t.hill and tool.kind == "zone":
			parts.append("hill: double cost, double points")
		elif t.hill and tool.kind != "bulldoze":
			parts.append("hill: double cost")
		if p.ready:
			parts.append("starts growing")
		if p.helps > 0:
			parts.append("helps %d nearby" % p.helps)
		if p.hurts > 0:
			parts.append("blocks %d nearby" % p.hurts)
		return "   ·   ".join(parts)
	if City.STRUCTURES.has(t.type):
		var structure: Dictionary = DB.buildings().tools[t.type]
		return "%s: %s" % [structure.name, structure.hint]
	if City.ZONES.has(t.type):
		var name: String = DB.buildings().tools[t.type].name
		var need := city.missing(cell)
		var status: String = "fully grown" if t.level >= City.MAX_LEVEL else (NEEDS[need] if need != "" else "growing")
		if need == "smoke" and level.tools.has("park"):
			status += ": put a park next to it"
		return "%s, stage %d of 3: %s" % [name, t.level, status]
	return p.get("reason", "")


func _show_intro() -> void:
	phase = "intro"
	var title := str(level.name) if endless() else "Level %d: %s" % [level_index + 1, level.name]
	if towns():
		title = "Town %d of %d: %s" % [town, Towns.count(), level.name]
	var body := _open_overlay(title)
	var blurb := Style.label(level.blurb, 20, Style.TEXT)
	blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	blurb.custom_minimum_size = Vector2(560, 0)
	body.add_child(blurb)
	if endless():
		body.add_child(Style.label("Every %s people adds a minute. How big can it get?" % Style.thousands(int(level.milestone)), 22, Style.GOLD, true))
	elif towns():
		body.add_child(Style.label("Reach %s people in %s." % [Style.thousands(int(level.target)), clock(float(level.time))], 22, Style.GOLD, true))
		var best: Array = Towns.jump_times(float(level.par), town)[0]
		body.add_child(Style.label("Par: finish with %s still on the clock. Finish with %s left to skip %d towns." % [clock(float(level.time) - float(level.par)), clock(float(level.time) - float(best[1])), int(best[0])], 17, Style.TEXT))
		var trouble := Towns.trouble_for(town)
		if not trouble.is_empty():
			var lines := []
			for kind: String in trouble:
				if town < int(Towns.settings()[kind].from) + 5:
					lines.append("New: " + TROUBLE_HINTS[kind])
			if lines.is_empty():
				lines.append("Trouble here: " + ", ".join(trouble.map(func(k: String) -> String: return "traffic jams" if k == "jams" else k)))
			for line: String in lines:
				body.add_child(Style.label(line, 17, Style.ACCENT))
	else:
		body.add_child(Style.label("Reach %s people in %d:%02d." % [Style.thousands(int(level.target)), int(level.time) / 60, int(level.time) % 60], 22, Style.GOLD, true))
	body.add_child(Style.label("Left-click or drag to build  ·  right-click to bulldoze  ·  hover to see what anything needs", 15, Style.MUTED))
	var go := Style.primary("Start")
	go.pressed.connect(begin)
	body.add_child(go)


func _show_pause() -> void:
	var body := _open_overlay("Paused")
	for item in [["Resume", toggle_pause], ["Settings", open_settings], ["Restart", func() -> void: finished.emit("retry")], ["Levels", func() -> void: finished.emit("levels")]]:
		var b: Button = Style.primary(item[0]) if item[0] == "Resume" else Style.button(item[0], Vector2(200, 52))
		b.pressed.connect(item[1])
		body.add_child(b)


func _show_results() -> void:
	var won := city.state == "won"
	var ended := city.state == "ended"
	var stars := city.stars()
	var body := _open_overlay(("Town built!" if towns() else "Boomtown!") if won else ("What a town!" if ended else "Time's up"))
	if towns():
		_town_results(body, won)
		return
	if not ended:
		body.add_child(Style.stars(3, stars, 54.0))
	for i in stars:
		get_tree().create_timer(0.3 + 0.3 * i).timeout.connect(_audio.play.bind("star", 1.0 + 0.12 * i))
	body.add_child(Style.label("Score %s" % Style.thousands(city.score), 30, Style.TEXT, true))
	if won:
		body.add_child(Style.label("Time bonus +%s" % Style.thousands(city.time_bonus), 18, Style.GOOD))
	if ended:
		body.add_child(Style.label("Your town reached %s people" % Style.thousands(city.population()), 20, Style.GOOD))
	if (won or ended) and new_best:
		body.add_child(Style.label("New best!", 22, Style.GOLD, true))
	if won:
		body.add_child(Style.label("Two stars at %s, three at %s" % [Style.thousands(int(level.stars[0])), Style.thousands(int(level.stars[1]))], 15, Style.MUTED))
	elif not ended:
		body.add_child(Style.label("Population %s of %s" % [Style.thousands(city.population()), Style.thousands(int(level.target))], 18, Style.MUTED))
	body.add_child(top_scores_table())
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	# After the last level, "next" is the endless mode (once it's unlocked).
	var progress: Node = get_tree().root.get_node("Progress")
	var has_next: bool = won and level_index + 1 <= DB.levels().size() and progress.unlocked(level_index + 1)
	var next_label := "Endless" if level_index + 1 >= DB.levels().size() else "Next level"
	var actions := [[next_label, "next"], ["Retry", "retry"], ["Levels", "levels"]] if has_next else [["Play again" if ended else "Retry", "retry"], ["Levels", "levels"]]
	for item in actions:
		var b: Button = Style.primary(item[0]) if row.get_child_count() == 0 else Style.button(item[0], Vector2(160, 60))
		b.pressed.connect(func() -> void: finished.emit(item[1]))
		row.add_child(b)


## 500 Towns' results: how fast against par, how many towns that moved you up and
## which town is next; or, when time ran out, that it's the same town again.
func _town_results(body: VBoxContainer, won: bool) -> void:
	body.add_child(Style.label("Score %s" % Style.thousands(city.score), 26, Style.TEXT, true))
	var progress: Node = get_tree().root.get_node("Progress")
	if won:
		var par_left := float(level.time) - float(level.par)
		body.add_child(Style.label("Built with %s left   ·   par %s" % [clock(city.time_left), clock(par_left)], 20, Style.GOOD))
		for i in mini(town_jump, 3):
			get_tree().create_timer(0.3 + 0.3 * i).timeout.connect(_audio.play.bind("star", 1.0 + 0.12 * i))
		body.add_child(Style.label("Up %d town%s!" % [town_jump, "" if town_jump == 1 else "s"], 34, Style.GOLD, true))
		# What the next jump up would have taken, so there's always something to chase.
		for step: Array in Towns.jump_times(float(level.par), town):
			if int(step[0]) == town_jump + 1:
				body.add_child(Style.label("Finish with %s left to skip %d." % [clock(float(level.time) - float(step[1])), int(step[0])], 16, Style.MUTED))
		if town >= Towns.count():
			body.add_child(Style.label("You've built all %d towns!" % Towns.count(), 24, Style.GOLD, true))
		else:
			var next := Towns.level(progress.town())
			body.add_child(Style.label("Next: Town %d, %s" % [int(next.town), next.name], 18, Style.TEXT))
	else:
		body.add_child(Style.label("Population %s of %s" % [Style.thousands(city.population()), Style.thousands(int(level.target))], 18, Style.MUTED))
		body.add_child(Style.label("Same town again: same map, same trouble.", 16, Style.MUTED))
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	body.add_child(row)
	var first := "Play again" if won and town >= Towns.count() else ("Next town" if won else "Try again")
	for item in [[first, "next" if won else "retry"], ["Levels", "levels"]]:
		var b: Button = Style.primary(item[0]) if row.get_child_count() == 0 else Style.button(item[0], Vector2(160, 60))
		b.pressed.connect(func() -> void: finished.emit(item[1]))
		row.add_child(b)


## Seconds as m:ss, rounded up like the clock.
static func clock(seconds: float) -> String:
	var secs := int(ceil(seconds - 0.001))
	return "%d:%02d" % [secs / 60, secs % 60]


## The level's name for the top bar.
func _short_title() -> String:
	if towns():
		return "Town %d: %s" % [town, level.name]
	return str(level.name) if endless() else "%d. %s" % [level_index + 1, level.name]


## The level's top scores (best first), with this run's entry highlighted if it landed.
func top_scores_table() -> Control:
	var progress: Node = get_tree().root.get_node("Progress")
	var scores: Array = progress.top(str(level.id))
	var table := VBoxContainer.new()
	table.add_theme_constant_override("separation", 2)
	if scores.is_empty():
		return table
	table.add_child(Style.label("Top scores", 16, Style.MUTED, true))
	var mine := int(progress.last_rank) if city.state in ["won", "ended"] else 0
	for i in scores.size():
		var entry: Dictionary = scores[i]
		var line := HBoxContainer.new()
		line.add_theme_constant_override("separation", 12)
		var colour := Style.GOLD if i + 1 == mine else Style.TEXT
		line.add_child(Style.label("%d." % (i + 1), 17, colour, i + 1 == mine))
		var score := Style.label(Style.thousands(int(entry.score)), 17, colour, i + 1 == mine)
		score.custom_minimum_size = Vector2(90, 0)
		score.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		line.add_child(score)
		if not endless():
			line.add_child(Style.stars(3, int(entry.stars), 16.0))
		line.add_child(Style.label(str(entry.date), 15, Style.MUTED))
		table.add_child(line)
	return table


## A big message that floats up from the top of the map and fades (endless milestones).
func _banner(text: String) -> void:
	var label := Style.label(text, 34, Style.GOLD, true)
	label.add_theme_constant_override("outline_size", 10)
	label.add_theme_color_override("font_outline_color", Color("2a1a0e"))
	label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	label.size = Vector2(size.x, 50)
	label.position = Vector2(0, TOP_BAR + 30)
	add_child(label)
	var tween := create_tween()
	tween.tween_property(label, "position:y", TOP_BAR + 6.0, 1.6)
	tween.parallel().tween_property(label, "modulate:a", 0.0, 1.6).set_delay(0.6)
	tween.tween_callback(label.queue_free)


func endless() -> bool:
	return level.get("endless", false)


func towns() -> bool:
	return int(level.get("town", 0)) > 0


## The Settings card over the pause menu (or anything else); returns it for tests.
func open_settings() -> Control:
	const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
	var panel := SettingsPanel.new()
	add_child(panel)
	panel.closed.connect(func(rebuild: bool) -> void:
		if rebuild:
			rebuild_ui.call_deferred())
	return panel


## Rebuilds the HUD and board (after a text size change), keeping the city, the tool,
## the map's turn and whatever card was showing.
func rebuild_ui() -> void:
	var was := phase
	var tool_id := board.tool
	var turned := board.turns
	_overlay = null
	for child in get_children():
		child.queue_free()
	_tool_buttons.clear()
	theme = Style.theme()
	_build()
	select_tool(tool_id)
	board.turns = turned   # set directly: rotate_view() would play the turn sound
	_fit_board()
	match was:
		"paused":
			_show_pause()
		"intro":
			_show_intro()
		"over":
			_show_results()
	board.interactive = phase == "playing"


## A dimmed backdrop with a centred card; returns the card's column to fill.
func _open_overlay(title: String) -> VBoxContainer:
	_close_overlay()
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.07, 0.1, 0.55)
	dim.set_anchors_preset(PRESET_FULL_RECT)
	dim.mouse_filter = MOUSE_FILTER_STOP
	add_child(dim)
	_overlay = dim
	var centre := CenterContainer.new()
	centre.set_anchors_preset(PRESET_FULL_RECT)
	dim.add_child(centre)
	var card := Style.panel(Style.PANEL, 16, 28)
	centre.add_child(card)
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.add_theme_constant_override("separation", 16)
	column.child_entered_tree.connect(func(child: Node) -> void:
		if child is Control:
			child.size_flags_horizontal = Control.SIZE_SHRINK_CENTER)
	card.add_child(column)
	column.add_child(Style.label(title, 40, Style.TEXT, true))
	return column


func _close_overlay() -> void:
	if _overlay != null:
		_overlay.queue_free()
		_overlay = null


# --- demo frames (stack/07-testing-and-qa.md) ---------------------------------------------

## For recorded frames: the bot plays `seconds` instantly, then the screen holds still
## on `screen` ("game", "pause" or "results"), optionally hovering a cell with a tool.
func demo(seconds: float, screen: String, tool_id: String, hover: Vector2i) -> void:
	const Bot := preload("res://scripts/city/bot.gd")
	_close_overlay()
	if seconds > 0.0:
		Bot.play(city, seconds)
	city.events.clear()
	if tool_id != "" and level.tools.has(tool_id):
		select_tool(tool_id)
	board.hover = hover
	board.hover_locked = true
	match screen:
		"intro":
			_show_intro()
		"pause":
			phase = "playing"
			toggle_pause()
		"live":
			_live_plan = preload("res://scripts/city/bot.gd").plan(city)
			_live = true
			begin()
		"settings":
			phase = "playing"
			toggle_pause()
			open_settings()
		"results":
			phase = "playing"
			while city.state == "playing":
				city.update(0.25)
			_process(0.0)
			_show_results()
		_:
			phase = "frozen"
			board.interactive = true
