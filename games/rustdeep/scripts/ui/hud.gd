extends Control
## The fight's buttons, all mouse first: a card per crew robot along the bottom (its
## name takes control, its health, what it's doing, its stance and its two abilities),
## a crew-wide stance row and the wave at the top, Pause, zoom and Menu at the top
## right, and the menu and end cards.

const Unit := preload("res://scripts/sim/unit.gd")
const Abilities := preload("res://scripts/sim/abilities.gd")
const Data := preload("res://scripts/data.gd")

const STANCE_TIPS := [
	"Aggressive: seeks out enemies and attacks, the weakest in reach first.",
	"Defensive: stays near the crew, attacks what threatens it, guards the most hurt.",
	"Hold: stays where it is now and fights from there.",
	"Follow: sticks to the robot you're driving and only fights back.",
]
const PANEL := Color(0.07, 0.08, 0.09, 0.9)
const ACCENT := Color(0.36, 0.88, 0.83)

var game
var cards: Array = []   # per crew robot: {name, hp, hp_text, doing, stances: [Button], abilities: [Button]}
var all_stances: Array = []
var wave_label: Label
var pause_button: Button
var pause_banner: Label
var menu_card: PanelContainer
var end_card: PanelContainer
var end_title: Label
var end_text: Label
var _toast: Label
var _toast_left := 0.0
var _top_left: HBoxContainer
var _top_right: HBoxContainer
var _cards_row: HBoxContainer


func build(g) -> void:
	game = g
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	_top_bar()
	_crew_cards()
	_toast = _label("", 20)
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.add_theme_constant_override("outline_size", 6)
	_toast.add_theme_color_override("font_outline_color", Color.BLACK)
	add_child(_toast)
	pause_banner = _label("Paused. Orders still work: click to command, then press Resume.", 18)
	pause_banner.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	pause_banner.add_theme_constant_override("outline_size", 6)
	pause_banner.add_theme_color_override("font_outline_color", Color.BLACK)
	pause_banner.visible = false
	add_child(pause_banner)
	_menu()
	_end()
	resized.connect(_layout)
	_layout()
	refresh(true)


## Places everything for the window's size (the HUD is designed at 1280 x 720 and
## stretches with it).
func _layout() -> void:
	_top_left.position = Vector2(12, 10)
	_top_right.size = _top_right.get_combined_minimum_size()
	_top_right.position = Vector2(size.x - _top_right.size.x - 12, 10)
	wave_label.size = Vector2(320, 30)
	wave_label.position = Vector2((size.x - 320) / 2.0, 56)
	for l: Label in [_toast, pause_banner]:
		l.size = Vector2(minf(900, size.x - 40), 30)
		l.position.x = (size.x - l.size.x) / 2.0
	_toast.position.y = 92
	pause_banner.position.y = 126
	var row := _cards_row.get_combined_minimum_size()
	_cards_row.size = row
	_cards_row.position = Vector2((size.x - row.x) / 2.0, size.y - row.y - 10)
	for c: PanelContainer in [menu_card, end_card]:
		c.size = c.get_combined_minimum_size()
		c.position = (size - c.size) / 2.0


func _top_bar() -> void:
	var left := HBoxContainer.new()
	_top_left = left
	left.add_theme_constant_override("separation", 6)
	add_child(left)
	left.add_child(_label("Whole crew:", 15))
	for s in 4:
		var b := _button(Unit.STANCE_NAMES[s], Vector2(96, 36), 14)
		b.tooltip_text = STANCE_TIPS[s]
		b.pressed.connect(func(): game.set_stance(-1, s))
		left.add_child(b)
		all_stances.append(b)
	wave_label = _label("", 18)
	wave_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	add_child(wave_label)
	var right := HBoxContainer.new()
	_top_right = right
	right.add_theme_constant_override("separation", 6)
	add_child(right)
	var zoom_in := _button("+", Vector2(40, 40), 20)
	zoom_in.tooltip_text = "Zoom in (or the mouse wheel)"
	zoom_in.pressed.connect(func(): game.world.set_zoom(game.world.zoom - 1.5))
	right.add_child(zoom_in)
	var zoom_out := _button("−", Vector2(40, 40), 20)
	zoom_out.tooltip_text = "Zoom out (or the mouse wheel)"
	zoom_out.pressed.connect(func(): game.world.set_zoom(game.world.zoom + 1.5))
	right.add_child(zoom_out)
	pause_button = _button("Pause", Vector2(130, 40), 17)
	pause_button.set_meta("shortcut", "pause")
	pause_button.tooltip_text = "Stop the fight to think. You can still give orders. (Space)"
	pause_button.pressed.connect(game.toggle_pause)
	right.add_child(pause_button)
	var menu := _button("Menu", Vector2(130, 40), 17)
	menu.set_meta("shortcut", "back")
	menu.pressed.connect(toggle_menu)
	right.add_child(menu)


func _crew_cards() -> void:
	var row := HBoxContainer.new()
	_cards_row = row
	row.add_theme_constant_override("separation", 10)
	add_child(row)
	var crew: Array = game.sim.crew()
	for i in crew.size():
		var u: Unit = crew[i]
		var panel := PanelContainer.new()
		panel.add_theme_stylebox_override("panel", _box(PANEL, 8))
		row.add_child(panel)
		var v := VBoxContainer.new()
		v.add_theme_constant_override("separation", 4)
		panel.add_child(v)
		var card := {}
		var top := HBoxContainer.new()
		v.add_child(top)
		var name := _button(u.name, Vector2(170, 38), 17)
		name.set_meta("shortcut", "crew_%d" % (i + 1))
		name.tooltip_text = "%s (%s)\n%s\nClick to drive it yourself; click again to hand it back. (%d)" % [u.name, Data.chassis(u.kind)["role"], Data.chassis(u.kind)["blurb"], i + 1]
		name.pressed.connect(func(): game.toggle_control(i))
		top.add_child(name)
		card["name"] = name
		var hp_text := _label("", 15)
		hp_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hp_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		top.add_child(hp_text)
		card["hp_text"] = hp_text
		var hp := ProgressBar.new()
		hp.custom_minimum_size = Vector2(0, 8)
		hp.show_percentage = false
		hp.add_theme_stylebox_override("background", _box(Color(0, 0, 0, 0.7), 2))
		hp.add_theme_stylebox_override("fill", _box(ACCENT, 2))
		v.add_child(hp)
		card["hp"] = hp
		var doing := _label("", 13)
		doing.custom_minimum_size = Vector2(300, 0)
		doing.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		doing.clip_text = true
		doing.add_theme_color_override("font_color", Color(0.75, 0.8, 0.85))
		v.add_child(doing)
		card["doing"] = doing
		var stances := HBoxContainer.new()
		stances.add_theme_constant_override("separation", 3)
		v.add_child(stances)
		card["stances"] = []
		for s in 4:
			var b := _button(Unit.STANCE_NAMES[s], Vector2(73, 32), 12)
			b.tooltip_text = STANCE_TIPS[s]
			b.pressed.connect(func(): game.set_stance(i, s))
			stances.add_child(b)
			card["stances"].append(b)
		var abilities := HBoxContainer.new()
		abilities.add_theme_constant_override("separation", 4)
		v.add_child(abilities)
		card["abilities"] = []
		for a: String in u.abilities:
			var d := Data.ability(a)
			var b := _button(d["name"], Vector2(148, 36), 14)
			b.tooltip_text = "%s\n%s\nRecharges in %d s." % [d["name"], d["blurb"], int(d["cooldown"])] + ("" if d["target"] == "self" else "\nClick, then click where (right-click cancels).")
			b.pressed.connect(func(): game.ability_pressed(u, a))
			b.set_meta("ability", a)
			abilities.add_child(b)
			card["abilities"].append(b)
		cards.append(card)


func _menu() -> void:
	menu_card = _card("Menu")
	var v: VBoxContainer = menu_card.get_child(0)
	var resume := _button("Resume", Vector2(240, 46), 18)
	resume.pressed.connect(toggle_menu)
	v.add_child(resume)
	var restart := _button("Restart the room", Vector2(240, 46), 18)
	restart.pressed.connect(func(): game.restart_requested.emit())
	v.add_child(restart)
	var full := _button("Fullscreen", Vector2(240, 46), 18)
	full.set_meta("shortcut", "toggle_fullscreen")
	full.pressed.connect(Settings.toggle_fullscreen)
	v.add_child(full)
	var quit := _button("Quit", Vector2(240, 46), 18)
	quit.pressed.connect(func(): game.quit_requested.emit())
	v.add_child(quit)


func _end() -> void:
	end_card = _card("")
	var v: VBoxContainer = end_card.get_child(0)
	end_title = v.get_child(0)
	end_text = _label("", 16)
	end_text.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(end_text)
	var again := _button("Play the room again", Vector2(260, 46), 18)
	again.pressed.connect(func(): game.restart_requested.emit())
	v.add_child(again)
	var quit := _button("Quit", Vector2(260, 46), 18)
	quit.pressed.connect(func(): game.quit_requested.emit())
	v.add_child(quit)


func toggle_menu() -> void:
	if end_card.visible:
		return
	menu_card.visible = not menu_card.visible
	if menu_card.visible != game.paused:
		game.toggle_pause()


func show_end(result: String) -> void:
	menu_card.visible = false
	end_card.visible = true
	end_title.text = "Room cleared" if result == "won" else "Your crew was wrecked"
	var standing: int = game.sim.crew().filter(func(u: Unit) -> bool: return u.alive()).size()
	end_text.text = "%d waves in %d s.\n%d of 3 robots still standing." % [game.sim.wave, int(game.sim.time), standing]


func toast(text: String) -> void:
	_toast.text = text
	_toast_left = 2.5


## Updates what changes: health, what each robot is doing, cooldowns, highlights.
func refresh(_force := false) -> void:
	var sim = game.sim
	var dt := get_process_delta_time()
	_toast_left -= dt
	_toast.modulate.a = clampf(_toast_left, 0.0, 1.0)
	pause_button.text = "Resume" if game.paused else "Pause"
	pause_banner.visible = game.paused and not menu_card.visible and not end_card.visible
	var shown := mini(sim.wave, sim.wave_count)
	var foes: int = sim.enemies().size()
	wave_label.text = "Wave %d of %d  ·  %d %s" % [maxi(1, shown), sim.wave_count, foes, "enemy" if foes == 1 else "enemies"]
	var crew: Array = sim.crew()
	var common := -1
	for i in crew.size():
		var u: Unit = crew[i]
		var card: Dictionary = cards[i]
		var name: Button = card["name"]
		name.text = ("▶ " if u.controlled else "") + u.name + ("  (you)" if u.controlled else "")
		name.modulate = Color(1, 1, 1) if u.alive() else Color(0.6, 0.6, 0.6)
		card["hp"].value = u.hp_frac() * 100.0
		card["hp_text"].text = "%d / %d" % [ceili(u.hp), int(u.max_hp)]
		if not u.alive():
			card["doing"].text = "Wrecked: a repair field brings it back"
		elif u.controlled:
			card["doing"].text = "You're driving: " + u.doing
		else:
			card["doing"].text = (u.doing[0].to_upper() + u.doing.substr(1)) if u.doing else "Waiting"
		for s in 4:
			var b: Button = card["stances"][s]
			_lit(b, s == u.stance)
		for b: Button in card["abilities"]:
			var a: String = b.get_meta("ability")
			var left: float = u.cooldowns.get(a, 0.0)
			var nm: String = Data.ability(a)["name"]
			b.text = nm if left <= 0.0 else "%s  %d" % [nm, ceili(left)]
			b.disabled = left > 0.0 or not u.alive()
			_lit(b, game.aiming.get("unit") == u and game.aiming.get("ability") == a)
		common = u.stance if i == 0 else (common if common == u.stance else -2)
	for s in 4:
		_lit(all_stances[s], s == common)


func _lit(b: Button, on: bool) -> void:
	b.modulate = Color(0.6, 1.25, 1.2) if on else Color(1, 1, 1)


func _card(title: String) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", _box(Color(0.06, 0.07, 0.08, 0.95), 18))
	p.visible = false
	add_child(p)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	p.add_child(v)
	var t := _label(title, 28)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	v.add_child(t)
	p.visibility_changed.connect(_layout)
	return p


func _label(text: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", font_size)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


func _button(text: String, min_size: Vector2, font_size: int) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", font_size)
	b.focus_mode = Control.FOCUS_NONE
	return b


func _box(c: Color, pad: float) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(6)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.75
	s.content_margin_bottom = pad * 0.75
	return s
