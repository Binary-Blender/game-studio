extends Control
const RpgCatalog := preload("res://scripts/catalog.gd")
const RpgEngine := preload("res://scripts/engine.gd")
## Full-screen Tabletop RPG Session Frame:
## GM Screen (portrait + live narration), Hero Character Sheet & Party Roster,
## Interactive Dry-Erase Tactical Roguelike Battle Mat, Live Polyhedral Dice Tray,
## and Knights-of-the-Dinner-Table Party Banter & Combat Log!

signal session_closed

const WOOD_DARK := Color(0.18, 0.13, 0.10)
const FELT := Color(0.14, 0.25, 0.20)
const PAPER := Color(0.97, 0.94, 0.86)
const PAPER_2 := Color(0.93, 0.88, 0.77)
const BORDER := Color(0.76, 0.66, 0.50)
const INK := Color(0.22, 0.16, 0.12)
const INK_SOFT := Color(0.45, 0.36, 0.28)
const GOLD := Color(0.96, 0.76, 0.24)
const TEAL := Color(0.18, 0.56, 0.48)
const RED := Color(0.80, 0.26, 0.26)

const TILE_SZ := 32.0

var _module_id: String = "bramble_and_bone"
var _class_idx: int = 0
var _state: Dictionary = {}
var _reported_end: bool = false

var _title_lbl: Label
var _floor_lbl: Label
var _clock_pill: PanelContainer
var _clock_lbl: Label

var _gm_portrait: TextureRect
var _gm_name_lbl: Label
var _gm_style_lbl: Label
var _gm_quote_lbl: Label

var _hero_name_lbl: Label
var _hero_hp_lbl: Label
var _hero_stats_lbl: Label
var _party_box: VBoxContainer

var _map_canvas: Control
var _skill_btns: Array[Button] = []
var _potion_btn: Button
var _search_btn: Button
var _dice_lbl: Label
var _log_box: VBoxContainer

var _result_panel: PanelContainer
var _result_title: Label
var _result_sub: Label

var _font_display: Font
var _font_body: Font


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_font_display = null
	_font_body = null
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.10, 0.08, 0.07, 0.96)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 16)
	margin.add_theme_constant_override("margin_right", 16)
	margin.add_theme_constant_override("margin_top", 12)
	margin.add_theme_constant_override("margin_bottom", 12)
	add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	margin.add_child(root_vb)

	# 1. Top Wood Header Bar
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _style(WOOD_DARK, 12, 14, 7, GOLD.darkened(0.2)))
	root_vb.add_child(top)
	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 8)
	top.add_child(thb)

	_title_lbl = _lbl("Bramble & Bone (1st Ed.)", 17, PAPER)
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thb.add_child(_title_lbl)

	_floor_lbl = _lbl("Floor 1 / 3", 14, GOLD)
	thb.add_child(_floor_lbl)

	_clock_pill = PanelContainer.new()
	_clock_pill.add_theme_stylebox_override("panel", _style(Color(0.28, 0.22, 0.16), 8, 10, 3, GOLD))
	_clock_lbl = _lbl("Torchlight: 65/75", 13, Color(1.0, 0.94, 0.80))
	_clock_pill.add_child(_clock_lbl)
	thb.add_child(_clock_pill)

	var restart_btn := _top_btn("New Delve")
	restart_btn.custom_minimum_size = Vector2(98, 30)
	restart_btn.pressed.connect(func() -> void:
		Sfx.play_ui("confirm")
		start_session(_module_id, _class_idx)
	)
	thb.add_child(restart_btn)

	var fs_btn := _top_btn("Fullscreen")
	fs_btn.custom_minimum_size = Vector2(90, 30)
	fs_btn.pressed.connect(func() -> void:
		Sfx.play_ui("click")
		Settings.toggle_fullscreen()
	)
	thb.add_child(fs_btn)

	var leave_btn := _top_btn("Lobby")
	leave_btn.custom_minimum_size = Vector2(74, 30)
	leave_btn.set_meta("shortcut", "back")
	leave_btn.pressed.connect(close_session)
	thb.add_child(leave_btn)

	# 2. Main 3-Column Tabletop Body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 12)
	root_vb.add_child(body)

	# LEFT RAIL: GM Screen + Character Sheet + Party
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(256, 0)
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)

	# GM Screen Card
	var gm_card := PanelContainer.new()
	gm_card.add_theme_stylebox_override("panel", _style(PAPER, 12, 10, 8, GOLD))
	left.add_child(gm_card)
	var gmvb := VBoxContainer.new()
	gmvb.add_theme_constant_override("separation", 5)
	gm_card.add_child(gmvb)

	var gmh := HBoxContainer.new()
	gmh.add_theme_constant_override("separation", 8)
	gmvb.add_child(gmh)
	var gp_box := PanelContainer.new()
	gp_box.custom_minimum_size = Vector2(58, 70)
	gp_box.add_theme_stylebox_override("panel", _style(PAPER_2, 8, 2, 2, GOLD))
	gmh.add_child(gp_box)
	_gm_portrait = TextureRect.new()
	_gm_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gm_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	gp_box.add_child(_gm_portrait)

	var gm_info := VBoxContainer.new()
	gm_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gm_info.add_theme_constant_override("separation", 2)
	gmh.add_child(gm_info)
	_gm_name_lbl = _lbl("GM Dale Pruitt", 15, INK)
	gm_info.add_child(_gm_name_lbl)
	_gm_style_lbl = _lbl("Old-School Referee", 11, INK_SOFT)
	_gm_style_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gm_info.add_child(_gm_style_lbl)

	_gm_quote_lbl = _lbl("", 11, Color(0.32, 0.22, 0.14))
	_gm_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gmvb.add_child(_gm_quote_lbl)

	# Hero Character Sheet Card
	var hcard := PanelContainer.new()
	hcard.add_theme_stylebox_override("panel", _style(PAPER, 12, 10, 8, TEAL))
	left.add_child(hcard)
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 4)
	hcard.add_child(hvb)
	_hero_name_lbl = _lbl("Delver Knight — Lv 1", 15, TEAL)
	hvb.add_child(_hero_name_lbl)
	_hero_hp_lbl = _lbl("HP: 34 / 34   •   XP: 0 / 55", 12, INK)
	hvb.add_child(_hero_hp_lbl)
	_hero_stats_lbl = _lbl("ATK +5  •  AC 14  •  DMG 4–8\nGold: 0 gp  •  Potions: 2", 11, INK_SOFT)
	hvb.add_child(_hero_stats_lbl)

	# Party Table Roster Card
	var pcard := PanelContainer.new()
	pcard.add_theme_stylebox_override("panel", _style(PAPER, 12, 10, 8, BORDER))
	pcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(pcard)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 5)
	pcard.add_child(pvb)
	pvb.add_child(_lbl("Table Party & Controls", 14, INK))
	_party_box = VBoxContainer.new()
	_party_box.add_theme_constant_override("separation", 4)
	pvb.add_child(_party_box)
	var ctrl_hint := _lbl("• WASD / Arrows or Click Map: Move & Attack\n• [1]/[2] Class Skills  •  [3] Potion\n• [Space] Search Traps / Wait", 11, INK_SOFT)
	ctrl_hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pvb.add_child(ctrl_hint)

	# CENTER STAGE: Battle Mat + Action & Dice Bar
	var center_panel := PanelContainer.new()
	center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_panel.add_theme_stylebox_override("panel", _style(FELT, 14, 10, 8, Color(0.55, 0.44, 0.28)))
	body.add_child(center_panel)

	var cvb := VBoxContainer.new()
	cvb.add_theme_constant_override("separation", 8)
	center_panel.add_child(cvb)

	# Battle Mat Wrapper (centered exact 672x480 grid)
	var mat_wrap := CenterContainer.new()
	mat_wrap.size_flags_vertical = Control.SIZE_EXPAND_FILL
	cvb.add_child(mat_wrap)

	_map_canvas = Control.new()
	_map_canvas.custom_minimum_size = Vector2(RpgEngine.MAP_W * TILE_SZ, RpgEngine.MAP_H * TILE_SZ)
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.draw.connect(_draw_battle_mat)
	_map_canvas.gui_input.connect(_on_map_input)
	mat_wrap.add_child(_map_canvas)

	# Bottom Skills & Live Dice Tray Bar
	var bar := PanelContainer.new()
	bar.add_theme_stylebox_override("panel", _style(PAPER, 10, 8, 6, BORDER))
	cvb.add_child(bar)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 5)
	bar.add_child(bvb)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	bvb.add_child(btn_row)

	_skill_btns.clear()
	for i in range(2):
		var sb := Button.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(140, 32)
		sb.add_theme_font_size_override("font_size", 11)
		var slot := i
		sb.pressed.connect(func() -> void: _do_action({"kind": "skill", "slot": slot}))
		btn_row.add_child(sb)
		_skill_btns.append(sb)

	_potion_btn = Button.new()
	_potion_btn.custom_minimum_size = Vector2(115, 32)
	_potion_btn.add_theme_font_size_override("font_size", 11)
	_potion_btn.pressed.connect(func() -> void: _do_action({"kind": "potion"}))
	btn_row.add_child(_potion_btn)

	_search_btn = Button.new()
	_search_btn.text = "[Space] Search"
	_search_btn.custom_minimum_size = Vector2(115, 32)
	_search_btn.add_theme_font_size_override("font_size", 11)
	_search_btn.add_theme_stylebox_override("normal", _style(PAPER_2, 8, 6, 4, BORDER))
	_search_btn.add_theme_stylebox_override("hover", _style(Color(1.0, 0.97, 0.89), 8, 6, 4, GOLD))
	_search_btn.add_theme_color_override("font_color", INK)
	_search_btn.pressed.connect(func() -> void: _do_action({"kind": "search"}))
	btn_row.add_child(_search_btn)

	# Dice Tray readout
	var dice_box := PanelContainer.new()
	dice_box.add_theme_stylebox_override("panel", _style(WOOD_DARK, 8, 10, 4, GOLD.darkened(0.25)))
	bvb.add_child(dice_box)
	_dice_lbl = _lbl("Dice Tray: Ready to roll!", 12, GOLD)
	_dice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	dice_box.add_child(_dice_lbl)

	# RIGHT RAIL: Table Talk & Combat Log
	var right := PanelContainer.new()
	right.custom_minimum_size = Vector2(268, 0)
	right.add_theme_stylebox_override("panel", _style(PAPER, 12, 10, 8, BORDER))
	body.add_child(right)
	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 6)
	right.add_child(rvb)
	rvb.add_child(_lbl("Table Talk & Log", 16, INK))
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 4)
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_child(_log_box)

	# Session Over Banner (centered overlay)
	_result_panel = PanelContainer.new()
	_result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result_panel.custom_minimum_size = Vector2(440, 175)
	_result_panel.offset_left = -220
	_result_panel.offset_right = 220
	_result_panel.offset_top = -90
	_result_panel.offset_bottom = 85
	_result_panel.add_theme_stylebox_override("panel", _style(PAPER, 18, 20, 16, GOLD))
	_result_panel.visible = false
	add_child(_result_panel)
	var res_vb := VBoxContainer.new()
	res_vb.add_theme_constant_override("separation", 10)
	res_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_panel.add_child(res_vb)
	_result_title = _lbl("Module Cleared!", 24, TEAL)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res_vb.add_child(_result_title)
	_result_sub = _lbl("", 13, INK)
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	res_vb.add_child(_result_sub)
	var res_btns := HBoxContainer.new()
	res_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	res_btns.add_theme_constant_override("separation", 12)
	res_vb.add_child(res_btns)
	var again_b := _top_btn("Roll Again")
	again_b.pressed.connect(func() -> void: start_session(_module_id, _class_idx))
	res_btns.add_child(again_b)
	var exit_b := _top_btn("Back to Lobby")
	exit_b.pressed.connect(close_session)
	res_btns.add_child(exit_b)


func start_session(module_id: String, class_idx: int) -> void:
	_module_id = module_id
	_class_idx = class_idx
	_reported_end = false
	_state = RpgEngine.new_run(module_id, class_idx, 0)
	_result_panel.visible = false
	visible = true
	_refresh_ui()


func close_session() -> void:
	visible = false
	Sfx.play_ui("cancel")
	session_closed.emit()


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if not k.pressed or k.echo:
			return
		
		if bool(_state.get("over", false)):
			return
		match k.keycode:
			KEY_W, KEY_UP:
				_do_action({"kind": "move", "dx": 0, "dy": -1})
			KEY_S, KEY_DOWN:
				_do_action({"kind": "move", "dx": 0, "dy": 1})
			KEY_A, KEY_LEFT:
				_do_action({"kind": "move", "dx": -1, "dy": 0})
			KEY_D, KEY_RIGHT:
				_do_action({"kind": "move", "dx": 1, "dy": 0})
			KEY_1:
				_do_action({"kind": "skill", "slot": 0})
			KEY_2:
				_do_action({"kind": "skill", "slot": 1})
			KEY_3:
				_do_action({"kind": "potion"})
			KEY_SPACE, KEY_PERIOD:
				_do_action({"kind": "search"})
			_:
				return
		get_viewport().set_input_as_handled()


func _on_map_input(ev: InputEvent) -> void:
	if bool(_state.get("over", false)):
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var tx := int(floor(mb.position.x / TILE_SZ))
			var ty := int(floor(mb.position.y / TILE_SZ))
			if tx < 0 or tx >= RpgEngine.MAP_W or ty < 0 or ty >= RpgEngine.MAP_H:
				return
			var hx := int(_state["hero"]["x"])
			var hy := int(_state["hero"]["y"])
			var dx := tx - hx
			var dy := ty - hy
			if dx == 0 and dy == 0:
				_do_action({"kind": "search"})
			elif absi(dx) <= 1 and absi(dy) <= 1:
				_do_action({"kind": "move", "dx": dx, "dy": dy})
			else:
				# Click distant tile -> take one smart cardinal step toward it
				var step_x := signi(dx) if absi(dx) >= absi(dy) else 0
				var step_y := 0 if absi(dx) >= absi(dy) else signi(dy)
				_do_action({"kind": "move", "dx": step_x, "dy": step_y})


func _do_action(a: Dictionary) -> void:
	if bool(_state.get("over", false)):
		return
	var prev_floor := int(_state["floor"])
	var prev_kills := int(_state["kills"])
	_state = RpgEngine.act(_state, a)
	if int(_state["floor"]) > prev_floor or int(_state["kills"]) > prev_kills:
		Sfx.play_ui("confirm")
	else:
		Sfx.play_ui("click")
	_refresh_ui()

	if bool(_state["over"]) and not _reported_end:
		_reported_end = true
		var mod := RpgCatalog.get_module(_module_id)
		var won := bool(_state["won"])
		var gold := int(_state["hero"]["gold"])
		Progress.record_result(_module_id, won, gold)
		_result_title.text = "Module Cleared!" if won else "Total Party Wipe!"
		_result_title.add_theme_color_override("font_color", TEAL if won else RED)
		_result_sub.text = "%s\nReached Floor %d/%d  •  Level %d  •  %d Foes  •  %d %s" % [
			str(_state["gm_line"]), int(_state["floor"]), int(_state["max_floors"]),
			int(_state["hero"]["level"]), int(_state["kills"]), gold, str(mod["palette"]["loot_unit"])
		]
		_result_panel.visible = true
		Sfx.play_ui("trophy" if won else "cancel")


func _refresh_ui() -> void:
	if _state.is_empty():
		return
	var mod := RpgCatalog.get_module(_module_id)
	var gm := RpgCatalog.get_npc(str(mod["gm_id"]))
	var hero: Dictionary = _state["hero"]
	var pal: Dictionary = mod["palette"]

	_title_lbl.text = "%s  —  %s (%s)" % [str(mod["title"]), str(mod["module_name"]), str(mod["year"])]
	_floor_lbl.text = "Floor %d / %d  •  Turn %d" % [int(_state["floor"]), int(_state["max_floors"]), int(_state["turn"])]

	var cval := int(_state["clock"])
	var cmax := int(_state["clock_max"])
	var ckind := str(mod["clock_kind"])
	var unit := "%" if ckind == "alert" else "/%d" % cmax
	_clock_lbl.text = "%s: %d%s" % [str(mod["clock_label"]), cval, unit]
	var warn := (ckind == "alert" and cval >= 70) or (ckind != "alert" and cval <= 20)
	_clock_pill.add_theme_stylebox_override("panel", _style(RED.darkened(0.2) if warn else Color(0.28, 0.22, 0.16), 8, 10, 3, RED if warn else GOLD))

	# GM Screen
	_gm_portrait.texture = load(str(gm["portrait"])) as Texture2D
	_gm_name_lbl.text = "GM %s" % str(gm["name"])
	_gm_style_lbl.text = str(mod["gm_style"])
	_gm_quote_lbl.text = "\"%s\"" % str(_state["gm_line"])

	# Hero Character Sheet
	_hero_name_lbl.text = "%s — Lv %d" % [str(hero["name"]), int(hero["level"])]
	_hero_hp_lbl.text = "HP: %d / %d   •   XP: %d / %d" % [int(hero["hp"]), int(hero["max_hp"]), int(hero["xp"]), int(hero["next_xp"])]
	var atk_v := int(hero["atk"]) + int(hero["weapon_bonus"])
	var atk_s := "%d%%" % atk_v if str(mod["dice_system"]) == "d100" else "+%d" % atk_v
	var dmin := int(hero["dmg_min"]) + int(hero["weapon_bonus"])
	var dmax := int(hero["dmg_max"]) + int(hero["weapon_bonus"])
	_hero_stats_lbl.text = "ATK %s  •  AC %d  •  DMG %d–%d\n%s: %d %s  •  Potions: %d" % [
		atk_s, int(hero["ac"]), dmin, dmax,
		str(pal["loot_name"]), int(hero["gold"]), str(pal["loot_unit"]), int(hero["potions"])
	]

	# Party Buddies
	while _party_box.get_child_count() > 0:
		var ch := _party_box.get_child(0)
		_party_box.remove_child(ch)
		ch.queue_free()
	for a_v in (_state["allies"] as Array):
		var a: Dictionary = a_v
		var npc := RpgCatalog.get_npc(str(a["npc_id"]))
		var alive := bool(a["alive"])
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style(PAPER_2 if alive else Color(0.86, 0.80, 0.78), 8, 8, 4, a["color"] as Color if alive else RED))
		var txt := "[%s] %s (%s)\nHP: %d / %d" % [str(a["glyph"]), str(a["name"]), str(npc["first"]), int(a["hp"]), int(a["max_hp"])] if alive else "[X] %s — DOWN (rallies next floor)" % str(a["name"])
		row.add_child(_lbl(txt, 11, INK if alive else RED))
		_party_box.add_child(row)

	# Skill & Potion Buttons
	var skills: Array = hero["skills"]
	for i in range(mini(2, skills.size())):
		var sk: Dictionary = skills[i]
		var cd := int(sk["cd_left"])
		var b := _skill_btns[i]
		b.text = "[%d] %s%s" % [i + 1, str(sk["name"]), " (%dt)" % cd if cd > 0 else ""]
		b.disabled = cd > 0 or bool(_state["over"])
		var bg := TEAL if cd == 0 else Color(0.75, 0.72, 0.66)
		b.add_theme_stylebox_override("normal", _style(bg, 8, 6, 4, bg.darkened(0.25)))
		b.add_theme_stylebox_override("hover", _style(bg.lightened(0.08), 8, 6, 4, GOLD))
		b.add_theme_stylebox_override("disabled", _style(Color(0.82, 0.78, 0.72), 8, 6, 4, BORDER))
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_disabled_color", INK_SOFT)

	var pots := int(hero["potions"])
	_potion_btn.text = "[3] Potion (×%d)" % pots
	_potion_btn.disabled = pots <= 0 or int(hero["hp"]) >= int(hero["max_hp"]) or bool(_state["over"])
	_potion_btn.add_theme_stylebox_override("normal", _style(Color(0.76, 0.30, 0.32), 8, 6, 4, Color(0.54, 0.18, 0.20)))
	_potion_btn.add_theme_stylebox_override("disabled", _style(Color(0.82, 0.78, 0.72), 8, 6, 4, BORDER))
	_potion_btn.add_theme_color_override("font_color", Color.WHITE)
	_potion_btn.add_theme_color_override("font_disabled_color", INK_SOFT)

	_dice_lbl.text = "Dice Tray: %s" % str(_state["last_roll"])

	# Table Talk & Combat Log (latest 9 entries)
	while _log_box.get_child_count() > 0:
		var ch := _log_box.get_child(0)
		_log_box.remove_child(ch)
		ch.queue_free()
	var evs: Array = _state["events"]
	var start_i := maxi(0, evs.size() - 9)
	for i in range(start_i, evs.size()):
		var ev: Dictionary = evs[i]
		var ek := str(ev["kind"])
		var pbg := PAPER_2
		var pbdr := BORDER
		match ek:
			"gm":
				pbg = Color(0.98, 0.92, 0.76)
				pbdr = GOLD
			"party":
				pbg = Color(0.86, 0.94, 0.89)
				pbdr = TEAL
			"enemy":
				pbg = Color(0.96, 0.86, 0.84)
				pbdr = RED
			"loot":
				pbg = Color(0.99, 0.95, 0.80)
				pbdr = GOLD
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", _style(pbg, 8, 8, 4, pbdr))
		var l := _lbl("%s: %s" % [str(ev["speaker"]), str(ev["text"])], 11, INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pill.add_child(l)
		_log_box.add_child(pill)

	_map_canvas.queue_redraw()


func _draw_battle_mat() -> void:
	if _state.is_empty():
		return
	var mod := RpgCatalog.get_module(_module_id)
	var pal: Dictionary = mod["palette"]
	var tiles: Array = _state["tiles"]
	var vis: Array = _state["vis"]
	var font := ThemeDB.fallback_font

	var c_void: Color = pal["void"]
	var c_wall: Color = pal["wall"]
	var c_wtop: Color = pal["wall_top"]
	var c_floor: Color = pal["floor"]
	var c_falt: Color = pal["floor_alt"]
	var c_grid: Color = pal["grid"]
	var c_accent: Color = pal["accent"]
	var c_node: Color = pal["node_color"]

	_map_canvas.draw_rect(Rect2(Vector2.ZERO, _map_canvas.size), c_void, true)

	for y in range(RpgEngine.MAP_H):
		for x in range(RpgEngine.MAP_W):
			var idx := y * RpgEngine.MAP_W + x
			var v := int(vis[idx])
			if v == 0:
				continue
			var r := Rect2(x * TILE_SZ, y * TILE_SZ, TILE_SZ, TILE_SZ)
			var t := int(tiles[idx])
			var dim := 0.45 if v == 1 else 1.0

			if t == RpgEngine.T_WALL:
				_map_canvas.draw_rect(r, c_wall * dim, true)
				_map_canvas.draw_rect(Rect2(r.position.x + 2, r.position.y + 2, TILE_SZ - 4, TILE_SZ * 0.48), c_wtop * dim, true)
			else:
				var fl := (c_floor if ((x + y) % 2 == 0) else c_falt) * dim
				_map_canvas.draw_rect(r, fl, true)
				_map_canvas.draw_rect(r, c_grid, false, 1.0)

				var cx := r.position.x + TILE_SZ * 0.5
				var cy := r.position.y + TILE_SZ * 0.5
				if t == RpgEngine.T_STAIRS:
					_map_canvas.draw_rect(r.grow(-5.0), Color(0.14, 0.12, 0.10) * dim, true)
					_map_canvas.draw_rect(r.grow(-5.0), GOLD * dim, false, 2.0)
					_map_canvas.draw_string(font, Vector2(cx - 5, cy + 5), "▼", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD * dim)
				elif t == RpgEngine.T_CHEST:
					_map_canvas.draw_rect(Rect2(cx - 8, cy - 6, 16, 12), Color(0.62, 0.36, 0.14) * dim, true)
					_map_canvas.draw_rect(Rect2(cx - 8, cy - 6, 16, 12), GOLD * dim, false, 2.0)
					_map_canvas.draw_rect(Rect2(cx - 2, cy - 2, 4, 4), GOLD * dim, true)
				elif t == RpgEngine.T_NODE:
					_map_canvas.draw_circle(Vector2(cx, cy), 9.0, Color(c_node.r, c_node.g, c_node.b, 0.32 * dim))
					_map_canvas.draw_circle(Vector2(cx, cy), 5.5, c_node * dim)
				elif t == RpgEngine.T_TRAP_SHOWN:
					_map_canvas.draw_line(Vector2(cx - 6, cy - 6), Vector2(cx + 6, cy + 6), RED * dim, 2.0)
					_map_canvas.draw_line(Vector2(cx + 6, cy - 6), Vector2(cx - 6, cy + 6), RED * dim, 2.0)
				elif t == RpgEngine.T_TRAP_SPRUNG:
					_map_canvas.draw_circle(Vector2(cx, cy), 3.0, Color(0.35, 0.32, 0.30) * dim)

	# Draw Visible Enemies (miniature tokens + HP bars!)
	for e_v in (_state["enemies"] as Array):
		var e: Dictionary = e_v
		if int(e["hp"]) <= 0:
			continue
		var ex := int(e["x"])
		var ey := int(e["y"])
		if int(vis[ey * RpgEngine.MAP_W + ex]) != 2:
			continue
		_draw_token(ex, ey, e["color"] as Color, str(e["glyph"]), int(e["hp"]), int(e["max_hp"]), bool(e["boss"]), int(e["stun"]) > 0, font)

	# Draw Party Companions
	for a_v in (_state["allies"] as Array):
		var a: Dictionary = a_v
		if not bool(a["alive"]):
			continue
		_draw_token(int(a["x"]), int(a["y"]), a["color"] as Color, str(a["glyph"]), int(a["hp"]), int(a["max_hp"]), false, false, font)

	# Draw Hero Token (with golden miniature rim!)
	var hero: Dictionary = _state["hero"]
	var hx := int(hero["x"])
	var hy := int(hero["y"])
	var hpt := Vector2((hx + 0.5) * TILE_SZ, (hy + 0.5) * TILE_SZ)
	_map_canvas.draw_circle(hpt, 14.5, c_accent)
	_draw_token(hx, hy, hero["color"] as Color, str(hero["glyph"]), int(hero["hp"]), int(hero["max_hp"]), false, false, font)

	# Floating combat/loot callouts
	for pop_v in (_state["pops"] as Array):
		var p: Dictionary = pop_v
		var pt := Vector2((int(p["x"]) + 0.1) * TILE_SZ, (int(p["y"]) + 0.15) * TILE_SZ)
		_map_canvas.draw_string(font, pt + Vector2(1, 1), str(p["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0, 0, 0, 0.9))
		_map_canvas.draw_string(font, pt, str(p["text"]), HORIZONTAL_ALIGNMENT_LEFT, -1, 11, p["color"] as Color)


func _draw_token(tx: int, ty: int, col: Color, glyph: String, hp: int, max_hp: int, is_boss: bool, stunned: bool, font: Font) -> void:
	var c := Vector2((tx + 0.5) * TILE_SZ, (ty + 0.5) * TILE_SZ)
	var r := 13.0 if is_boss else 11.5
	if is_boss:
		_map_canvas.draw_circle(c, r + 2.5, GOLD)
	_map_canvas.draw_circle(c, r, Color(0.10, 0.09, 0.08))
	_map_canvas.draw_circle(c, r - 2.0, col)
	var tw := font.get_string_size(glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 13).x
	_map_canvas.draw_string(font, c + Vector2(-tw * 0.5, 4.5), glyph, HORIZONTAL_ALIGNMENT_LEFT, -1, 13, Color.WHITE)
	if stunned:
		_map_canvas.draw_circle(c + Vector2(8, -8), 3.2, GOLD)
	# Mini HP bar along bottom edge of tile
	if hp < max_hp:
		var bw := TILE_SZ - 6.0
		var frac := clampf(float(hp) / float(maxi(1, max_hp)), 0.0, 1.0)
		var by := (ty + 1.0) * TILE_SZ - 4.5
		_map_canvas.draw_rect(Rect2(tx * TILE_SZ + 3.0, by, bw, 3.0), Color(0.12, 0.08, 0.08), true)
		_map_canvas.draw_rect(Rect2(tx * TILE_SZ + 3.0, by, bw * frac, 3.0), Color(0.32, 0.90, 0.44) if frac > 0.4 else RED, true)


func _top_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(118, 30)
	b.add_theme_font_size_override("font_size", 12)
	b.add_theme_stylebox_override("normal", _style(PAPER_2, 8, 10, 4, BORDER))
	b.add_theme_stylebox_override("hover", _style(Color(1.0, 0.97, 0.89), 8, 10, 4, GOLD))
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	return b


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	var f := _font_display if sz >= 16 else _font_body
	if f:
		l.add_theme_font_override("font", f)
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _style(bg: Color, r: int, px: int, py: int, bcol: Color = BORDER) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bcol
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb
