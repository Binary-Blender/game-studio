extends Control
## Full-screen Tabletop RPG Session Frame — GBA Final Fantasy HD-2D Edition!
## Combines procedural 3/4-perspective dungeons, auto-tiled walls/sconces, smooth camera,
## animated HD-2D sprites, slash/spell VFX, and themed beveled RPG windows with
## Kettle Creek's GM Screen, live polyhedral Dice Tray, and Table Talk & Combat Log.

signal session_closed

const RpgCatalog := preload("res://scripts/catalog.gd")
const RpgEngine := preload("res://scripts/engine.gd")
const SpriteCache := preload("res://scripts/sprite_cache.gd")
const TilesetArt := preload("res://scripts/tileset_art.gd")

const TILE_SZ := 58.0
const GOLD := Color(0.96, 0.78, 0.28)
const RED := Color(0.86, 0.28, 0.28)
const GREEN := Color(0.30, 0.88, 0.46)
const TEAL := Color(0.18, 0.56, 0.48)

var _module_id: String = "bramble_and_bone"
var _class_idx: int = 0
var _state: Dictionary = {}
var _reported_end: bool = false
var _theme: Dictionary = {}

# Animation & camera state
var _time_s: float = 0.0
var _cam_pos: Vector2 = Vector2.ZERO
var _cam_snap: bool = true
var _hero_facing: int = 1 # 1 = right, -1 = left
var _hero_lunge: Vector2 = Vector2.ZERO
var _shake_t: float = 0.0
var _fx: Array[Dictionary] = [] # {"kind": "slash"|"burst", "pos": Vector2, "t": float, "dur": float, "col": Color}

# UI nodes
var _bg_rect: ColorRect
var _top_panel: PanelContainer
var _title_lbl: Label
var _floor_lbl: Label
var _clock_pill: PanelContainer
var _clock_lbl: Label
var _top_btns: Array[Button] = []

var _gm_card: PanelContainer
var _gm_portrait_box: PanelContainer
var _gm_portrait: TextureRect
var _gm_name_lbl: Label
var _gm_style_lbl: Label
var _gm_quote_lbl: Label

var _hero_card: PanelContainer
var _hero_sprite_rect: TextureRect
var _hero_name_lbl: Label
var _hero_hp_lbl: Label
var _hero_hp_bar: ProgressBar
var _hero_xp_bar: ProgressBar
var _hero_stats_lbl: Label

var _party_card: PanelContainer
var _party_title_lbl: Label
var _party_box: VBoxContainer
var _ctrl_hint_lbl: Label

var _center_panel: PanelContainer
var _map_canvas: Control
var _hovered_tile: Vector2i = Vector2i(-1, -1)
var _bar_panel: PanelContainer
var _skill_btns: Array[Button] = []
var _potion_btn: Button
var _search_btn: Button
var _dice_box: PanelContainer
var _dice_lbl: Label

var _right_panel: PanelContainer
var _log_title_lbl: Label
var _log_box: VBoxContainer

var _result_panel: PanelContainer
var _result_title: Label
var _result_sub: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	visible = false
	mouse_filter = Control.MOUSE_FILTER_STOP
	_theme = TilesetArt.window_theme(_module_id)
	_build_ui()


func _process(delta: float) -> void:
	if not visible or _state.is_empty():
		return
	_time_s += delta
	_hero_lunge = _hero_lunge.lerp(Vector2.ZERO, minf(1.0, delta * 14.0))
	if _shake_t > 0.0:
		_shake_t = maxf(0.0, _shake_t - delta)

	# Decay VFX
	for i in range(_fx.size() - 1, -1, -1):
		var f: Dictionary = _fx[i]
		f["t"] = float(f["t"]) + delta
		if float(f["t"]) >= float(f["dur"]):
			_fx.remove_at(i)

	# Smoothly follow hero
	var target := _desired_cam_pos()
	if _cam_snap:
		_cam_pos = target
		_cam_snap = false
	else:
		_cam_pos = _cam_pos.lerp(target, minf(1.0, delta * 9.0))

	_map_canvas.queue_redraw()


func _desired_cam_pos() -> Vector2:
	var sz := _map_canvas.size
	var world_w := float(RpgEngine.MAP_W) * TILE_SZ
	var world_h := float(RpgEngine.MAP_H) * TILE_SZ
	var hero: Dictionary = _state["hero"]
	var hx := (float(hero["x"]) + 0.5) * TILE_SZ
	var hy := (float(hero["y"]) + 0.5) * TILE_SZ
	var cx := (world_w - sz.x) * 0.5 if world_w <= sz.x else clampf(hx - sz.x * 0.5, 0.0, world_w - sz.x)
	var cy := (world_h - sz.y) * 0.5 if world_h <= sz.y else clampf(hy - sz.y * 0.5, 0.0, world_h - sz.y)
	return Vector2(cx, cy)


func _build_ui() -> void:
	_bg_rect = ColorRect.new()
	_bg_rect.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_bg_rect.color = Color(0.05, 0.05, 0.06)
	add_child(_bg_rect)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	margin.add_child(root_vb)

	# 1. Top GBA RPG Header Bar
	_top_panel = PanelContainer.new()
	root_vb.add_child(_top_panel)
	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 8)
	_top_panel.add_child(thb)

	_title_lbl = _lbl("Bramble & Bone (1st Ed.)", 17, Color.WHITE)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_title_lbl.clip_text = true
	_title_lbl.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	thb.add_child(_title_lbl)

	_floor_lbl = _lbl("Floor 1 / 3  •  Turn 0", 13, GOLD)
	thb.add_child(_floor_lbl)

	_clock_pill = PanelContainer.new()
	_clock_lbl = _lbl("Torchlight: 65/75", 13, Color.WHITE)
	_clock_pill.add_child(_clock_lbl)
	thb.add_child(_clock_pill)

	var restart_btn := _top_btn("New Delve", 96)
	restart_btn.pressed.connect(func() -> void:
		Sfx.play_ui("confirm")
		start_session(_module_id, _class_idx)
	)
	thb.add_child(restart_btn)

	var fs_btn := _top_btn("Fullscreen", 88)
	fs_btn.pressed.connect(func() -> void:
		Sfx.play_ui("click")
		Settings.toggle_fullscreen()
	)
	thb.add_child(fs_btn)

	var leave_btn := _top_btn("Lobby", 72)
	leave_btn.set_meta("shortcut", "back")
	leave_btn.pressed.connect(close_session)
	thb.add_child(leave_btn)

	# 2. Main 3-Column Body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root_vb.add_child(body)

	# LEFT RAIL: GM Screen + Hero Sheet + Party Roster
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(248, 0)
	left.add_theme_constant_override("separation", 8)
	body.add_child(left)

	_gm_card = PanelContainer.new()
	left.add_child(_gm_card)
	var gmvb := VBoxContainer.new()
	gmvb.add_theme_constant_override("separation", 5)
	_gm_card.add_child(gmvb)

	var gmh := HBoxContainer.new()
	gmh.add_theme_constant_override("separation", 8)
	gmvb.add_child(gmh)
	_gm_portrait_box = PanelContainer.new()
	_gm_portrait_box.custom_minimum_size = Vector2(54, 66)
	gmh.add_child(_gm_portrait_box)
	_gm_portrait = TextureRect.new()
	_gm_portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_gm_portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	_gm_portrait_box.add_child(_gm_portrait)

	var gm_info := VBoxContainer.new()
	gm_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gm_info.add_theme_constant_override("separation", 2)
	gmh.add_child(gm_info)
	_gm_name_lbl = _lbl("GM Dale Pruitt", 14, Color.WHITE)
	gm_info.add_child(_gm_name_lbl)
	_gm_style_lbl = _lbl("Old-School Referee", 11, Color(0.8, 0.8, 0.8))
	_gm_style_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gm_info.add_child(_gm_style_lbl)

	_gm_quote_lbl = _lbl("", 11, Color(0.92, 0.90, 0.84))
	_gm_quote_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	gmvb.add_child(_gm_quote_lbl)

	# Hero Character Sheet Card (with HD hero sprite & HP/XP bars)
	_hero_card = PanelContainer.new()
	left.add_child(_hero_card)
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 4)
	_hero_card.add_child(hvb)

	var htop := HBoxContainer.new()
	htop.add_theme_constant_override("separation", 8)
	hvb.add_child(htop)
	_hero_sprite_rect = TextureRect.new()
	_hero_sprite_rect.custom_minimum_size = Vector2(46, 46)
	_hero_sprite_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_hero_sprite_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	htop.add_child(_hero_sprite_rect)
	var htxt := VBoxContainer.new()
	htxt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	htxt.add_theme_constant_override("separation", 1)
	htop.add_child(htxt)
	_hero_name_lbl = _lbl("Delver Knight — Lv 1", 14, GOLD)
	htxt.add_child(_hero_name_lbl)
	_hero_hp_lbl = _lbl("HP: 34 / 34   •   XP: 0 / 55", 11, Color.WHITE)
	htxt.add_child(_hero_hp_lbl)

	_hero_hp_bar = _bar(GREEN, 8)
	hvb.add_child(_hero_hp_bar)
	_hero_xp_bar = _bar(Color(0.36, 0.68, 0.98), 5)
	hvb.add_child(_hero_xp_bar)

	_hero_stats_lbl = _lbl("ATK +5  •  AC 14  •  DMG 4–8\nGold: 0 gp  •  Potions: 2", 11, Color(0.85, 0.85, 0.85))
	hvb.add_child(_hero_stats_lbl)

	# Party Roster Card
	_party_card = PanelContainer.new()
	_party_card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	left.add_child(_party_card)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 6)
	_party_card.add_child(pvb)
	_party_title_lbl = _lbl("Party Roster", 13, GOLD)
	pvb.add_child(_party_title_lbl)
	_party_box = VBoxContainer.new()
	_party_box.add_theme_constant_override("separation", 5)
	pvb.add_child(_party_box)
	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	pvb.add_child(spacer)
	_ctrl_hint_lbl = _lbl("• Click / WASD: Move & Attack\n• [1]/[2] Skills  •  [3] Potion\n• [Space] Search Traps / Wait", 11, Color(0.75, 0.78, 0.82))
	_ctrl_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pvb.add_child(_ctrl_hint_lbl)

	# CENTER STAGE: Full-bleed HD-2D Dungeon Viewport + Command & Dice Bar
	var center_vb := VBoxContainer.new()
	center_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	center_vb.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vb.add_theme_constant_override("separation", 8)
	body.add_child(center_vb)

	_center_panel = PanelContainer.new()
	_center_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_center_panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	center_vb.add_child(_center_panel)

	_map_canvas = Control.new()
	_map_canvas.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_map_canvas.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_map_canvas.clip_contents = true
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.draw.connect(_draw_battle_mat)
	_map_canvas.gui_input.connect(_on_map_input)
	_center_panel.add_child(_map_canvas)

	# Bottom Command & Dice Tray Bar
	_bar_panel = PanelContainer.new()
	center_vb.add_child(_bar_panel)
	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 5)
	_bar_panel.add_child(bvb)

	var btn_row := HBoxContainer.new()
	btn_row.add_theme_constant_override("separation", 6)
	bvb.add_child(btn_row)

	_skill_btns.clear()
	for i in range(2):
		var sb := Button.new()
		sb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		sb.custom_minimum_size = Vector2(140, 34)
		sb.add_theme_font_size_override("font_size", 12)
		var slot := i
		sb.pressed.connect(func() -> void: _do_action({"kind": "skill", "slot": slot}))
		btn_row.add_child(sb)
		_skill_btns.append(sb)

	_potion_btn = Button.new()
	_potion_btn.custom_minimum_size = Vector2(122, 34)
	_potion_btn.add_theme_font_size_override("font_size", 12)
	_potion_btn.pressed.connect(func() -> void: _do_action({"kind": "potion"}))
	btn_row.add_child(_potion_btn)

	_search_btn = Button.new()
	_search_btn.text = "[Space] Search"
	_search_btn.custom_minimum_size = Vector2(122, 34)
	_search_btn.add_theme_font_size_override("font_size", 12)
	_search_btn.pressed.connect(func() -> void: _do_action({"kind": "search"}))
	btn_row.add_child(_search_btn)

	_dice_box = PanelContainer.new()
	bvb.add_child(_dice_box)
	_dice_lbl = _lbl("Dice Tray: Ready to roll!", 12, GOLD)
	_dice_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_dice_box.add_child(_dice_lbl)

	# RIGHT RAIL: Table Talk & Combat Log
	_right_panel = PanelContainer.new()
	_right_panel.custom_minimum_size = Vector2(252, 0)
	body.add_child(_right_panel)
	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 6)
	_right_panel.add_child(rvb)
	_log_title_lbl = _lbl("Table Talk & Log", 14, GOLD)
	rvb.add_child(_log_title_lbl)
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 5)
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rvb.add_child(_log_box)

	# Session Over Overlay
	_result_panel = PanelContainer.new()
	_result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result_panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_result_panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	_result_panel.custom_minimum_size = Vector2(460, 190)
	_result_panel.visible = false
	add_child(_result_panel)
	var res_vb := VBoxContainer.new()
	res_vb.add_theme_constant_override("separation", 12)
	res_vb.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_panel.add_child(res_vb)
	_result_title = _lbl("Module Cleared!", 26, GOLD)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	res_vb.add_child(_result_title)
	_result_sub = _lbl("", 13, Color.WHITE)
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	res_vb.add_child(_result_sub)
	var res_btns := HBoxContainer.new()
	res_btns.alignment = BoxContainer.ALIGNMENT_CENTER
	res_btns.add_theme_constant_override("separation", 12)
	res_vb.add_child(res_btns)
	var again_b := _top_btn("Roll Again", 132)
	again_b.pressed.connect(func() -> void: start_session(_module_id, _class_idx))
	res_btns.add_child(again_b)
	var exit_b := _top_btn("Back to Lobby", 132)
	exit_b.pressed.connect(close_session)
	res_btns.add_child(exit_b)

	_apply_window_theme()


func _apply_window_theme() -> void:
	_theme = TilesetArt.window_theme(_module_id)
	var bg: Color = _theme["bg"] as Color
	var bg_alt: Color = _theme["bg_alt"] as Color
	var bdr: Color = _theme["border"] as Color
	var ink: Color = _theme["ink"] as Color
	var soft: Color = _theme["ink_soft"] as Color
	var acc: Color = _theme["accent"] as Color
	var hdr: Color = _theme["header"] as Color
	var felt: Color = _theme["felt"] as Color

	_bg_rect.color = felt.darkened(0.25)
	_top_panel.add_theme_stylebox_override("panel", _style(hdr, 10, 14, 7, bdr, 2))
	_title_lbl.add_theme_color_override("font_color", ink)
	_floor_lbl.add_theme_color_override("font_color", acc)

	for b in _top_btns:
		b.add_theme_stylebox_override("normal", _style(bg_alt, 7, 8, 4, bdr.darkened(0.18), 2))
		b.add_theme_stylebox_override("hover", _style(bg_alt.lightened(0.14), 7, 8, 4, acc, 2))
		b.add_theme_color_override("font_color", ink)
		b.add_theme_color_override("font_hover_color", Color.WHITE)

	_gm_card.add_theme_stylebox_override("panel", _style(bg, 10, 10, 8, bdr, 2))
	_gm_portrait_box.add_theme_stylebox_override("panel", _style(bg_alt, 7, 2, 2, acc, 2))
	_gm_name_lbl.add_theme_color_override("font_color", acc)
	_gm_style_lbl.add_theme_color_override("font_color", soft)
	_gm_quote_lbl.add_theme_color_override("font_color", ink)

	_hero_card.add_theme_stylebox_override("panel", _style(bg, 10, 10, 8, acc, 2))
	_hero_name_lbl.add_theme_color_override("font_color", acc)
	_hero_hp_lbl.add_theme_color_override("font_color", ink)
	_hero_stats_lbl.add_theme_color_override("font_color", soft)

	_party_card.add_theme_stylebox_override("panel", _style(bg, 10, 10, 8, bdr, 2))
	_party_title_lbl.add_theme_color_override("font_color", acc)
	_ctrl_hint_lbl.add_theme_color_override("font_color", soft)

	_center_panel.add_theme_stylebox_override("panel", _style(felt, 10, 3, 3, bdr, 3))
	_bar_panel.add_theme_stylebox_override("panel", _style(bg, 10, 8, 6, bdr, 2))
	_search_btn.add_theme_stylebox_override("normal", _style(bg_alt, 7, 6, 4, bdr.darkened(0.15), 2))
	_search_btn.add_theme_stylebox_override("hover", _style(bg_alt.lightened(0.12), 7, 6, 4, acc, 2))
	_search_btn.add_theme_color_override("font_color", ink)
	_search_btn.add_theme_color_override("font_hover_color", Color.WHITE)

	_dice_box.add_theme_stylebox_override("panel", _style(hdr.darkened(0.15), 7, 10, 4, acc.darkened(0.2), 1))
	_dice_lbl.add_theme_color_override("font_color", acc)

	_right_panel.add_theme_stylebox_override("panel", _style(bg, 10, 10, 8, bdr, 2))
	_log_title_lbl.add_theme_color_override("font_color", acc)

	_result_panel.add_theme_stylebox_override("panel", _style(hdr, 14, 24, 20, acc, 3))
	_result_sub.add_theme_color_override("font_color", ink)


func start_session(module_id: String, class_idx: int) -> void:
	_module_id = module_id
	_class_idx = class_idx
	_reported_end = false
	_hero_facing = 1
	_hero_lunge = Vector2.ZERO
	_shake_t = 0.0
	_fx.clear()
	_cam_snap = true
	_state = RpgEngine.new_run(module_id, class_idx, 0)
	_result_panel.visible = false
	_apply_window_theme()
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


func _screen_to_tile(pos: Vector2) -> Vector2i:
	var wp := pos + _cam_pos
	return Vector2i(int(floor(wp.x / TILE_SZ)), int(floor(wp.y / TILE_SZ)))


func _on_map_input(ev: InputEvent) -> void:
	if _state.is_empty():
		return
	if ev is InputEventMouseMotion:
		var t := _screen_to_tile((ev as InputEventMouseMotion).position)
		if t.x < 0 or t.x >= RpgEngine.MAP_W or t.y < 0 or t.y >= RpgEngine.MAP_H:
			_hovered_tile = Vector2i(-1, -1)
		else:
			_hovered_tile = t
		return
	if bool(_state.get("over", false)):
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var tp := _screen_to_tile(mb.position)
			if tp.x < 0 or tp.x >= RpgEngine.MAP_W or tp.y < 0 or tp.y >= RpgEngine.MAP_H:
				return
			var hx := int(_state["hero"]["x"])
			var hy := int(_state["hero"]["y"])
			var dx := tp.x - hx
			var dy := tp.y - hy
			if dx == 0 and dy == 0:
				_do_action({"kind": "search"})
			elif absi(dx) <= 1 and absi(dy) <= 1:
				_do_action({"kind": "move", "dx": dx, "dy": dy})
			else:
				var step_x := signi(dx) if absi(dx) >= absi(dy) else 0
				var step_y := 0 if absi(dx) >= absi(dy) else signi(dy)
				_do_action({"kind": "move", "dx": step_x, "dy": step_y})


func _do_action(a: Dictionary) -> void:
	if bool(_state.get("over", false)):
		return
	var kind := str(a.get("kind", ""))
	if kind == "move":
		var dx := int(a.get("dx", 0))
		var dy := int(a.get("dy", 0))
		if dx < 0:
			_hero_facing = -1
		elif dx > 0:
			_hero_facing = 1
		_hero_lunge = Vector2(float(dx), float(dy)) * 10.0

	var prev_floor := int(_state["floor"])
	var prev_kills := int(_state["kills"])
	var prev_hp := int(_state["hero"]["hp"])
	_state = RpgEngine.act(_state, a)

	if int(_state["floor"]) != prev_floor:
		_cam_snap = true
		_fx.clear()

	# Spawn quick slash/spell VFX at popped combat tiles
	var acc: Color = _theme.get("accent", GOLD) as Color
	if kind == "skill":
		var hx := (float(_state["hero"]["x"]) + 0.5) * TILE_SZ
		var hy := (float(_state["hero"]["y"]) + 0.5) * TILE_SZ
		_fx.append({"kind": "burst", "pos": Vector2(hx, hy), "t": 0.0, "dur": 0.36, "col": acc})
		_shake_t = 0.14
	for pop_v in (_state["pops"] as Array):
		var p: Dictionary = pop_v
		var txt := str(p["text"])
		if txt.begins_with("-") or txt.contains("CRIT"):
			var pp := Vector2((float(p["x"]) + 0.5) * TILE_SZ, (float(p["y"]) + 0.5) * TILE_SZ)
			_fx.append({"kind": "slash", "pos": pp, "t": 0.0, "dur": 0.24, "col": p["color"] as Color})
	if int(_state["hero"]["hp"]) < prev_hp or int(_state["kills"]) > prev_kills:
		_shake_t = 0.16

	if int(_state["floor"]) > prev_floor or int(_state["kills"]) > prev_kills:
		Sfx.play_ui("confirm")
	else:
		Sfx.play_ui("click")
	_refresh_ui()

	if bool(_state["over"]) and not _reported_end:
		_reported_end = true
		var mod: Dictionary = RpgCatalog.get_module(_module_id)
		var won := bool(_state["won"])
		var gold := int(_state["hero"]["gold"])
		Progress.record_result(_module_id, won, gold)
		_result_title.text = "Module Cleared!" if won else "Total Party Wipe!"
		_result_title.add_theme_color_override("font_color", GOLD if won else RED)
		_result_sub.text = "%s\nReached Floor %d/%d  •  Level %d  •  %d Foes  •  %d %s" % [
			str(_state["gm_line"]), int(_state["floor"]), int(_state["max_floors"]),
			int(_state["hero"]["level"]), int(_state["kills"]), gold, str(mod["palette"]["loot_unit"])
		]
		_result_panel.visible = true
		Sfx.play_ui("trophy" if won else "cancel")


func _refresh_ui() -> void:
	if _state.is_empty():
		return
	var mod: Dictionary = RpgCatalog.get_module(_module_id)
	var gm: Dictionary = RpgCatalog.get_npc(str(mod["gm_id"]))
	var hero: Dictionary = _state["hero"]
	var pal: Dictionary = mod["palette"] as Dictionary
	var ink: Color = _theme["ink"] as Color
	var soft: Color = _theme["ink_soft"] as Color
	var acc: Color = _theme["accent"] as Color
	var bg_alt: Color = _theme["bg_alt"] as Color

	_title_lbl.text = "%s  —  %s (%s)" % [str(mod["title"]), str(mod["module_name"]), str(mod["year"])]
	_floor_lbl.text = "Floor %d / %d  •  Turn %d" % [int(_state["floor"]), int(_state["max_floors"]), int(_state["turn"])]

	var cval := int(_state["clock"])
	var cmax := int(_state["clock_max"])
	var ckind := str(mod["clock_kind"])
	var unit := "%" if ckind == "alert" else "/%d" % cmax
	_clock_lbl.text = "%s: %d%s" % [str(mod["clock_label"]), cval, unit]
	var warn := (ckind == "alert" and cval >= 70) or (ckind != "alert" and cval <= 20)
	_clock_pill.add_theme_stylebox_override("panel", _style(RED.darkened(0.35) if warn else bg_alt, 7, 10, 3, RED if warn else acc, 2))

	# GM Screen
	var ppath := str(gm.get("portrait", ""))
	if ppath != "" and ResourceLoader.exists(ppath):
		_gm_portrait.texture = load(ppath) as Texture2D
	_gm_name_lbl.text = "GM %s" % str(gm["name"])
	_gm_style_lbl.text = str(mod["gm_style"])
	_gm_quote_lbl.text = "\"%s\"" % str(_state["gm_line"])

	# Hero Character Sheet
	_hero_sprite_rect.texture = SpriteCache.hero_tex(_module_id, str(hero.get("class_id", "")))
	_hero_name_lbl.text = "%s — Lv %d" % [str(hero["name"]), int(hero["level"])]
	var hp := int(hero["hp"])
	var mhp := maxi(1, int(hero["max_hp"]))
	var xp := int(hero["xp"])
	var nxp := maxi(1, int(hero["next_xp"]))
	_hero_hp_lbl.text = "HP %d/%d   •   XP %d/%d" % [hp, mhp, xp, nxp]
	_hero_hp_bar.max_value = float(mhp)
	_hero_hp_bar.value = float(hp)
	_set_bar_color(_hero_hp_bar, GREEN if float(hp) / float(mhp) > 0.35 else RED)
	_hero_xp_bar.max_value = float(nxp)
	_hero_xp_bar.value = float(xp)

	var atk_v := int(hero["atk"]) + int(hero["weapon_bonus"])
	var atk_s := "%d%%" % atk_v if str(mod["dice_system"]) == "d100" else "+%d" % atk_v
	var dmin := int(hero["dmg_min"]) + int(hero["weapon_bonus"])
	var dmax := int(hero["dmg_max"]) + int(hero["weapon_bonus"])
	_hero_stats_lbl.text = "ATK %s  •  AC %d  •  DMG %d–%d\n%s: %d %s  •  Potions: %d" % [
		atk_s, int(hero["ac"]), dmin, dmax,
		str(pal["loot_name"]), int(hero["gold"]), str(pal["loot_unit"]), int(hero["potions"])
	]

	# Party Companions (with mini HD sprite & HP bar!)
	while _party_box.get_child_count() > 0:
		var ch := _party_box.get_child(0)
		_party_box.remove_child(ch)
		ch.queue_free()
	for a_v in (_state["allies"] as Array):
		var a: Dictionary = a_v
		var npc: Dictionary = RpgCatalog.get_npc(str(a["npc_id"]))
		var alive := bool(a["alive"])
		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style(bg_alt if alive else Color(0.24, 0.12, 0.12), 7, 7, 5, (a["color"] as Color) if alive else RED, 2))
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 7)
		row.add_child(hb)

		var icon := TextureRect.new()
		icon.custom_minimum_size = Vector2(34, 34)
		icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		icon.texture = SpriteCache.ally_tex(_module_id, str(a["npc_id"]))
		if not alive:
			icon.modulate = Color(0.45, 0.45, 0.45, 0.7)
		hb.add_child(icon)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 2)
		hb.add_child(vb)
		var ahp := int(a["hp"])
		var amhp := maxi(1, int(a["max_hp"]))
		var nl := _lbl("%s (%s)" % [str(a["name"]), str(npc["first"])], 11, ink if alive else RED.lightened(0.2))
		nl.clip_text = true
		vb.add_child(nl)
		if alive:
			var pb := _bar(GREEN if float(ahp) / float(amhp) > 0.35 else RED, 6)
			pb.max_value = float(amhp)
			pb.value = float(ahp)
			vb.add_child(pb)
			vb.add_child(_lbl("HP %d / %d" % [ahp, amhp], 10, soft))
		else:
			vb.add_child(_lbl("DOWN — rallies next floor", 10, RED.lightened(0.25)))
		_party_box.add_child(row)

	# Skill & Potion Buttons
	var skills: Array = hero["skills"]
	for i in range(mini(2, skills.size())):
		var sk: Dictionary = skills[i]
		var cd := int(sk["cd_left"])
		var b := _skill_btns[i]
		b.text = "[%d] %s%s" % [i + 1, str(sk["name"]), " (%dt)" % cd if cd > 0 else ""]
		b.disabled = cd > 0 or bool(_state["over"])
		var sbg := TEAL if cd == 0 else bg_alt.darkened(0.25)
		b.add_theme_stylebox_override("normal", _style(sbg, 7, 6, 4, acc.darkened(0.15) if cd == 0 else soft.darkened(0.4), 2))
		b.add_theme_stylebox_override("hover", _style(sbg.lightened(0.1), 7, 6, 4, acc, 2))
		b.add_theme_stylebox_override("disabled", _style(bg_alt.darkened(0.35), 7, 6, 4, soft.darkened(0.5), 1))
		b.add_theme_color_override("font_color", Color.WHITE)
		b.add_theme_color_override("font_disabled_color", soft.darkened(0.25))

	var pots := int(hero["potions"])
	_potion_btn.text = "[3] Potion (×%d)" % pots
	_potion_btn.disabled = pots <= 0 or hp >= mhp or bool(_state["over"])
	_potion_btn.add_theme_stylebox_override("normal", _style(Color(0.72, 0.24, 0.28), 7, 6, 4, Color(0.95, 0.52, 0.54), 2))
	_potion_btn.add_theme_stylebox_override("hover", _style(Color(0.82, 0.30, 0.34), 7, 6, 4, acc, 2))
	_potion_btn.add_theme_stylebox_override("disabled", _style(bg_alt.darkened(0.35), 7, 6, 4, soft.darkened(0.5), 1))
	_potion_btn.add_theme_color_override("font_color", Color.WHITE)
	_potion_btn.add_theme_color_override("font_disabled_color", soft.darkened(0.25))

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
		var pbg := bg_alt
		var pbdr := soft.darkened(0.3)
		match ek:
			"gm":
				pbg = bg_alt.lerp(acc, 0.16)
				pbdr = acc
			"party":
				pbg = bg_alt.lerp(TEAL, 0.22)
				pbdr = TEAL.lightened(0.25)
			"enemy":
				pbg = bg_alt.lerp(RED, 0.24)
				pbdr = RED.lightened(0.15)
			"loot":
				pbg = bg_alt.lerp(GOLD, 0.20)
				pbdr = GOLD
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", _style(pbg, 7, 8, 5, pbdr, 1))
		var l := _lbl("%s: %s" % [str(ev["speaker"]), str(ev["text"])], 11, ink)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pill.add_child(l)
		_log_box.add_child(pill)

	if _cam_snap:
		_cam_pos = _desired_cam_pos()
	_map_canvas.queue_redraw()


func _draw_battle_mat() -> void:
	if _state.is_empty():
		return
	var mod: Dictionary = RpgCatalog.get_module(_module_id)
	var pal: Dictionary = mod["palette"] as Dictionary
	var tiles: Array = _state["tiles"]
	var vis: Array = _state["vis"]
	var font := ThemeDB.fallback_font
	var c_void: Color = pal["void"] as Color
	var c_accent: Color = pal["accent"] as Color
	var c_node: Color = pal["node_color"] as Color

	_map_canvas.draw_rect(Rect2(Vector2.ZERO, _map_canvas.size), c_void, true)

	var shake := Vector2.ZERO
	if _shake_t > 0.0:
		shake = Vector2(sin(_time_s * 68.0), cos(_time_s * 54.0)) * (_shake_t * 22.0)
	var off := -_cam_pos + shake

	var chest_tex: Texture2D = SpriteCache.prop_tex(_module_id, "chest")
	var node_tex: Texture2D = SpriteCache.prop_tex(_module_id, "node")

	# Pass 1: 3/4 textured floors, walls, ambient occlusion, stairs, traps
	for y in range(RpgEngine.MAP_H):
		for x in range(RpgEngine.MAP_W):
			var idx := y * RpgEngine.MAP_W + x
			var v := int(vis[idx])
			if v == 0:
				continue
			var r := Rect2(off.x + float(x) * TILE_SZ, off.y + float(y) * TILE_SZ, TILE_SZ, TILE_SZ)
			if r.end.x < -TILE_SZ or r.end.y < -TILE_SZ or r.position.x > _map_canvas.size.x + TILE_SZ or r.position.y > _map_canvas.size.y + TILE_SZ:
				continue
			var dim := 0.42 if v == 1 else 1.0
			var t := int(tiles[idx])
			if t == RpgEngine.T_WALL:
				TilesetArt.draw_wall(_map_canvas, _module_id, pal, x, y, r, dim, tiles, RpgEngine.MAP_W, RpgEngine.MAP_H, _time_s)
			else:
				TilesetArt.draw_floor(_map_canvas, _module_id, pal, x, y, r, dim, tiles, RpgEngine.MAP_W, RpgEngine.MAP_H)
				if t == RpgEngine.T_STAIRS:
					TilesetArt.draw_stairs(_map_canvas, r, dim, c_accent, _time_s)
				elif t == RpgEngine.T_TRAP_SHOWN:
					TilesetArt.draw_trap(_map_canvas, _module_id, r, false, dim)
				elif t == RpgEngine.T_TRAP_SPRUNG:
					TilesetArt.draw_trap(_map_canvas, _module_id, r, true, dim)
				elif t == RpgEngine.T_CHEST:
					_draw_prop(r, chest_tex, Color(0.72, 0.46, 0.16), GOLD, dim)
				elif t == RpgEngine.T_NODE:
					if v == 2:
						var pulse := 0.88 + 0.12 * sin(_time_s * 3.8 + float(x))
						TilesetArt.draw_radial_glow(_map_canvas, r.get_center(), TILE_SZ * 1.15 * pulse, Color(c_node.r, c_node.g, c_node.b, 0.30))
					_draw_prop(r, node_tex, c_node, GOLD, dim)

	# Hover tile cursor
	if _hovered_tile.x >= 0 and _hovered_tile.y >= 0 and _hovered_tile.x < RpgEngine.MAP_W and _hovered_tile.y < RpgEngine.MAP_H:
		var hv := int(vis[_hovered_tile.y * RpgEngine.MAP_W + _hovered_tile.x])
		if hv > 0 and int(tiles[_hovered_tile.y * RpgEngine.MAP_W + _hovered_tile.x]) != RpgEngine.T_WALL:
			var hr := Rect2(off.x + float(_hovered_tile.x) * TILE_SZ, off.y + float(_hovered_tile.y) * TILE_SZ, TILE_SZ, TILE_SZ)
			_map_canvas.draw_rect(hr.grow(-2.0), Color(c_accent.r, c_accent.g, c_accent.b, 0.65), false, 2.2)

	# Soft warm radial torchlight around hero
	var hero: Dictionary = _state["hero"]
	var h_center := off + Vector2((float(hero["x"]) + 0.5) * TILE_SZ, (float(hero["y"]) + 0.5) * TILE_SZ) + _hero_lunge
	var flk := 0.94 + 0.06 * sin(_time_s * 5.2)
	TilesetArt.draw_radial_glow(_map_canvas, h_center, TILE_SZ * 2.8 * flk, Color(c_accent.r, c_accent.g, c_accent.b, 0.18))

	# Pass 2: Y-sorted sprites (enemies, allies, hero) for true 3/4 depth overlap!
	var actors: Array[Dictionary] = []
	for e_v in (_state["enemies"] as Array):
		var e: Dictionary = e_v
		if int(e["hp"]) <= 0:
			continue
		var ex := int(e["x"])
		var ey := int(e["y"])
		if int(vis[ey * RpgEngine.MAP_W + ex]) != 2:
			continue
		var face := 1 if ex < int(hero["x"]) else -1
		actors.append({
			"y": ey, "x": ex, "kind": "enemy",
			"tex": SpriteCache.enemy_tex(str(e["name"])),
			"col": e["color"] as Color, "glyph": str(e["glyph"]),
			"hp": int(e["hp"]), "max_hp": int(e["max_hp"]),
			"boss": bool(e["boss"]), "stun": int(e["stun"]) > 0,
			"face": -face, # enemy source sheets face left by default
			"phase": float(ex * 7 + ey * 13), "lunge": Vector2.ZERO, "is_hero": false,
		})
	for a_v in (_state["allies"] as Array):
		var a: Dictionary = a_v
		if not bool(a["alive"]):
			continue
		var ax := int(a["x"])
		var ay := int(a["y"])
		actors.append({
			"y": ay, "x": ax, "kind": "ally",
			"tex": SpriteCache.ally_tex(_module_id, str(a["npc_id"])),
			"col": a["color"] as Color, "glyph": str(a["glyph"]),
			"hp": int(a["hp"]), "max_hp": int(a["max_hp"]),
			"boss": false, "stun": false,
			"face": _hero_facing,
			"phase": float(ax * 5 + 2), "lunge": Vector2.ZERO, "is_hero": false,
		})
	actors.append({
		"y": int(hero["y"]), "x": int(hero["x"]), "kind": "hero",
		"tex": SpriteCache.hero_tex(_module_id, str(hero.get("class_id", ""))),
		"col": hero["color"] as Color, "glyph": str(hero["glyph"]),
		"hp": int(hero["hp"]), "max_hp": int(hero["max_hp"]),
		"boss": false, "stun": false,
		"face": _hero_facing,
		"phase": 0.0, "lunge": _hero_lunge, "is_hero": true,
	})
	actors.sort_custom(func(a: Dictionary, b: Dictionary) -> bool: return int(a["y"]) < int(b["y"]))

	for ac in actors:
		_draw_actor(ac, off, c_accent, font)

	# Pass 3: Combat VFX (slashes & skill bursts)
	for f in _fx:
		var prog := clampf(float(f["t"]) / maxf(0.01, float(f["dur"])), 0.0, 1.0)
		var fp := off + (f["pos"] as Vector2)
		var fc := f["col"] as Color
		var alpha := (1.0 - prog)
		if str(f["kind"]) == "slash":
			var r := 22.0
			_map_canvas.draw_arc(fp, r, -PI * 0.75 + prog * 0.6, PI * 0.25 + prog * 0.6, 12, Color(1, 1, 1, alpha * 0.9), 5.0 * alpha, true)
			_map_canvas.draw_arc(fp, r - 4.0, -PI * 0.7, PI * 0.2, 10, Color(fc.r, fc.g, fc.b, alpha * 0.85), 3.0 * alpha, true)
		else:
			var r := lerpf(16.0, TILE_SZ * 2.1, prog)
			_map_canvas.draw_arc(fp, r, 0.0, TAU, 32, Color(fc.r, fc.g, fc.b, alpha * 0.85), 5.0 * alpha, true)
			_map_canvas.draw_circle(fp, r * 0.65, Color(fc.r, fc.g, fc.b, alpha * 0.16))

	# Pass 4: Crisp floating combat/loot numbers
	for pop_v in (_state["pops"] as Array):
		var p: Dictionary = pop_v
		var txt := str(p["text"])
		var tw := font.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14).x
		var pt := off + Vector2((float(p["x"]) + 0.5) * TILE_SZ - tw * 0.5, float(p["y"]) * TILE_SZ - 4.0)
		_map_canvas.draw_string(font, pt + Vector2(1.5, 1.5), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.95))
		_map_canvas.draw_string(font, pt + Vector2(-1, -1), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, Color(0, 0, 0, 0.75))
		_map_canvas.draw_string(font, pt, txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 14, p["color"] as Color)


func _draw_prop(r: Rect2, tex: Texture2D, col: Color, rim: Color, dim: float) -> void:
	var c := r.get_center()
	# Ground shadow
	_map_canvas.draw_circle(c + Vector2(0, 14), 14.0, Color(0, 0, 0, 0.35 * dim))
	if tex != null:
		var sz := TILE_SZ * 0.90
		var dr := Rect2(c.x - sz * 0.5, r.end.y - sz - 3.0, sz, sz)
		_map_canvas.draw_texture_rect(tex, dr, false, Color(dim, dim, dim, 1.0))
	else:
		_map_canvas.draw_rect(Rect2(c.x - 11, c.y - 8, 22, 16), col * dim, true)
		_map_canvas.draw_rect(Rect2(c.x - 11, c.y - 8, 22, 16), rim * dim, false, 2.0)


func _draw_actor(ac: Dictionary, off: Vector2, accent: Color, font: Font) -> void:
	var tx := float(ac["x"])
	var ty := float(ac["y"])
	var lunge: Vector2 = ac["lunge"] as Vector2
	var foot := off + Vector2((tx + 0.5) * TILE_SZ, (ty + 0.88) * TILE_SZ) + lunge
	var is_boss := bool(ac["boss"])
	var is_hero := bool(ac["is_hero"])
	var is_ally := str(ac["kind"]) == "ally"
	var bob := sin(_time_s * 3.6 + float(ac["phase"])) * 2.2
	var spr_sz := TILE_SZ * (1.42 if is_boss else 1.08)

	# Ground aura / flat 3/4 elliptical ring & drop shadow
	_map_canvas.draw_set_transform(foot + Vector2(0, 1.0), 0.0, Vector2(1.0, 0.44))
	_map_canvas.draw_circle(Vector2.ZERO, 24.0 if is_boss else 18.0, Color(0.02, 0.02, 0.02, 0.58))
	if is_boss:
		_map_canvas.draw_arc(Vector2.ZERO, 28.0, 0.0, TAU, 28, GOLD, 4.0, true)
	elif is_hero:
		_map_canvas.draw_arc(Vector2.ZERO, 21.0, 0.0, TAU, 24, Color(accent.r, accent.g, accent.b, 0.90), 3.6, true)
	elif is_ally:
		_map_canvas.draw_arc(Vector2.ZERO, 18.5, 0.0, TAU, 20, Color(0.36, 0.90, 0.68, 0.60), 2.8, true)
	_map_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	if is_boss:
		var p := 0.85 + 0.15 * sin(_time_s * 3.2)
		TilesetArt.draw_radial_glow(_map_canvas, foot + Vector2(0, -14), 52.0 * p, Color(RED.r, 0.25, 0.45, 0.35))

	var tex: Texture2D = ac["tex"] as Texture2D
	if tex != null:
		var face := int(ac["face"])
		_map_canvas.draw_set_transform(Vector2(foot.x, foot.y + bob), 0.0, Vector2(float(face), 1.0))
		_map_canvas.draw_texture_rect(tex, Rect2(-spr_sz * 0.5, -spr_sz + 4.0, spr_sz, spr_sz), false, Color.WHITE)
		_map_canvas.draw_set_transform(Vector2.ZERO, 0.0, Vector2.ONE)
	else:
		# Fallback crisp medallion for future GM modules without PNGs yet
		var c := foot + Vector2(0, -18.0 + bob)
		var r := 20.0 if is_boss else 16.0
		_map_canvas.draw_circle(c, r, Color(0.10, 0.09, 0.08))
		_map_canvas.draw_circle(c, r - 2.5, ac["col"] as Color)
		var g := str(ac["glyph"])
		var tw := font.get_string_size(g, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
		_map_canvas.draw_string(font, c + Vector2(-tw * 0.5, 6.0), g, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, Color.WHITE)

	# Stun indicator
	if bool(ac["stun"]):
		_map_canvas.draw_string(font, foot + Vector2(-8, -spr_sz - 2), "★", HORIZONTAL_ALIGNMENT_LEFT, -1, 14, GOLD)

	# Mini HP bar for wounded units (or always for bosses)
	var hp := int(ac["hp"])
	var mhp := maxi(1, int(ac["max_hp"]))
	if hp < mhp or is_boss:
		var bw := 48.0 if is_boss else 36.0
		var frac := clampf(float(hp) / float(mhp), 0.0, 1.0)
		var bx := foot.x - bw * 0.5
		var by := foot.y + 6.0
		_map_canvas.draw_rect(Rect2(bx - 1, by - 1, bw + 2, 6.0), Color(0.05, 0.04, 0.04, 0.9), true)
		_map_canvas.draw_rect(Rect2(bx, by, bw * frac, 4.0), GREEN if frac > 0.4 else RED, true)


func _bar(col: Color, h: int) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.show_percentage = false
	pb.custom_minimum_size = Vector2(0, h)
	var bg := StyleBoxFlat.new()
	bg.bg_color = Color(0.06, 0.08, 0.12, 0.9)
	bg.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("background", bg)
	_set_bar_color(pb, col)
	return pb


func _set_bar_color(pb: ProgressBar, col: Color) -> void:
	var fg := StyleBoxFlat.new()
	fg.bg_color = col
	fg.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", fg)


func _top_btn(txt: String, w: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(w, 30)
	b.add_theme_font_size_override("font_size", 12)
	_top_btns.append(b)
	return b


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _style(bg: Color, r: int, px: int, py: int, bcol: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bcol
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(r)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb
