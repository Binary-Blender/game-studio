extends Control
## Standalone Full-3D Emberfall Miniatures Battle Table & 3D Terrain Builder!
## 100% mouse-first controls (including on-screen orbit/zoom buttons alongside right-drag & wheel).

signal back_to_lobby

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")
const GeneralAI := preload("res://scripts/ai.gd")
const Table3D := preload("res://scripts/table_3d.gd")

const WOOD_DARK := Color(0.18, 0.13, 0.10)
const PAPER := Color(0.97, 0.94, 0.86)
const PAPER_2 := Color(0.93, 0.88, 0.77)
const BORDER := Color(0.76, 0.66, 0.50)
const INK := Color(0.22, 0.16, 0.12)
const INK_SOFT := Color(0.45, 0.36, 0.28)
const GOLD := Color(0.96, 0.76, 0.24)
const TEAL := Color(0.18, 0.56, 0.48)
const RED := Color(0.80, 0.26, 0.26)

var _config: Dictionary = {}
var _state: Dictionary = {}
var _rng := RandomNumberGenerator.new()

var _terrain_mode: bool = false
var _brush: String = "w"
var _mirror_brush: bool = true
var _edit_terrain: Array[String] = []
var _edit_shards: Array[Vector2i] = []

var _selected_uid: int = -1
var _planned_pos: Vector2i = Vector2i(-1, -1)
var _reach_map: Dictionary = {}
var _shoot_ids: Dictionary = {}
var _fight_ids: Dictionary = {}
var _busy_ai: bool = false
var _orbit_dragging: bool = false
var _last_mouse: Vector2 = Vector2.ZERO
var _reported_end: bool = false

var _vp_container: SubViewportContainer
var _viewport: SubViewport
var _table_3d: Node3D

var _title_lbl: Label
var _score_lbl: Label
var _round_lbl: Label
var _terrain_bar: PanelContainer
var _brush_btns: Dictionary = {}
var _mirror_btn: Button

var _opp_crest_panel: PanelContainer
var _opp_crest_lbl: Label
var _opp_name_lbl: Label
var _opp_sub_lbl: Label
var _unit_title_lbl: Label
var _unit_stats_lbl: Label
var _turn_hint_lbl: Label
var _hold_btn: Button
var _cancel_btn: Button
var _dice_lbl: Label
var _log_box: VBoxContainer

var _result_panel: PanelContainer
var _result_title: Label
var _result_sub: Label
var _result_next_btn: Button

var _font := SystemFont.new()
var _font_bold := SystemFont.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var names := PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "sans-serif"])
	_font.font_names = names
	_font_bold.font_names = names
	_font_bold.font_weight = 700
	_rng.randomize()
	_build_ui()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = Color(0.09, 0.07, 0.06)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 8)
	margin.add_child(root_vb)

	# 1. Top Wood Header Bar
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _style(WOOD_DARK, 12, 14, 6, GOLD.darkened(0.2)))
	root_vb.add_child(top)
	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 10)
	top.add_child(thb)

	_title_lbl = _lbl("Emberfall Miniatures — Shardfall Basin", 19, PAPER, true)
	_title_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thb.add_child(_title_lbl)

	_round_lbl = _lbl("Round 1 / 5", 14, GOLD, true)
	thb.add_child(_round_lbl)

	var sc_pill := PanelContainer.new()
	sc_pill.add_theme_stylebox_override("panel", _style(Color(0.26, 0.20, 0.14), 8, 12, 3, GOLD))
	_score_lbl = _lbl("You 0 VP  —  0 VP Foe", 13, Color(1.0, 0.95, 0.82), true)
	sc_pill.add_child(_score_lbl)
	thb.add_child(sc_pill)

	var cam_b := _top_btn("Reset Cam")
	cam_b.pressed.connect(func() -> void:
		if _table_3d:
			_table_3d.call("reset_camera")
		Sfx.play_ui("click")
	)
	thb.add_child(cam_b)

	var lob_b := _top_btn("Lobby / Warbands")
	lob_b.custom_minimum_size = Vector2(130, 28)
	lob_b.set_meta("shortcut", "back")
	lob_b.pressed.connect(func() -> void:
		Sfx.play_ui("cancel")
		back_to_lobby.emit()
	)
	thb.add_child(lob_b)

	# 2. Main 2-Column Body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root_vb.add_child(body)

	var left_vb := VBoxContainer.new()
	left_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_vb.add_theme_constant_override("separation", 6)
	body.add_child(left_vb)

	var vp_frame := PanelContainer.new()
	vp_frame.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vp_frame.add_theme_stylebox_override("panel", _style(Color(0.12, 0.10, 0.08), 12, 3, 3, Color(0.55, 0.44, 0.28)))
	left_vb.add_child(vp_frame)

	_vp_container = SubViewportContainer.new()
	_vp_container.stretch = true
	_vp_container.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_vp_container.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_vp_container.mouse_filter = Control.MOUSE_FILTER_STOP
	_vp_container.gui_input.connect(_on_3d_input)
	vp_frame.add_child(_vp_container)

	_viewport = SubViewport.new()
	_viewport.own_world_3d = true
	_viewport.msaa_3d = Viewport.MSAA_4X
	_viewport.handle_input_locally = false
	_viewport.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	_vp_container.add_child(_viewport)

	_table_3d = Table3D.new()
	_viewport.add_child(_table_3d)

	# 3D Terrain Builder Bar
	_terrain_bar = PanelContainer.new()
	_terrain_bar.add_theme_stylebox_override("panel", _style(PAPER, 10, 8, 5, GOLD))
	_terrain_bar.visible = false
	left_vb.add_child(_terrain_bar)
	var tb_hb := HBoxContainer.new()
	tb_hb.add_theme_constant_override("separation", 6)
	_terrain_bar.add_child(tb_hb)
	tb_hb.add_child(_lbl("3D Terrain:", 12, INK, true))
	for bcfg in [["w", "Pine Woods"], ["r", "Crag Rocks"], ["u", "Stone Ruins"], ["o", "Ember Shard"], [".", "Clear"]]:
		var bid := str(bcfg[0])
		var bb := Button.new()
		bb.text = str(bcfg[1])
		bb.add_theme_font_size_override("font_size", 11)
		bb.pressed.connect(func() -> void:
			_brush = bid
			Sfx.play_ui("click")
			_refresh_terrain_bar()
		)
		tb_hb.add_child(bb)
		_brush_btns[bid] = bb

	_mirror_btn = Button.new()
	_mirror_btn.text = "Mirror: ON"
	_mirror_btn.add_theme_font_size_override("font_size", 11)
	_mirror_btn.pressed.connect(func() -> void:
		_mirror_brush = not _mirror_brush
		Sfx.play_ui("click")
		_refresh_terrain_bar()
	)
	tb_hb.add_child(_mirror_btn)

	var deploy_b := Button.new()
	deploy_b.text = "Deploy Warbands →"
	deploy_b.add_theme_font_size_override("font_size", 12)
	deploy_b.add_theme_stylebox_override("normal", _style(TEAL, 8, 10, 4, TEAL.darkened(0.25)))
	deploy_b.add_theme_color_override("font_color", Color.WHITE)
	deploy_b.pressed.connect(_finish_terrain_setup)
	tb_hb.add_child(deploy_b)

	# Dice Tray + Mouse-First Camera Controls Footer
	var foot := PanelContainer.new()
	foot.add_theme_stylebox_override("panel", _style(WOOD_DARK, 10, 10, 5, GOLD.darkened(0.25)))
	left_vb.add_child(foot)
	var fhb := HBoxContainer.new()
	fhb.add_theme_constant_override("separation", 6)
	foot.add_child(fhb)
	_dice_lbl = _lbl("Dice Tray: Click a ready Teal miniature on the 3D table to activate!", 12, GOLD)
	_dice_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_dice_lbl.clip_text = true
	fhb.add_child(_dice_lbl)

	for cam_cfg in [
		["↺", func(): _table_3d.call("orbit", -0.35, 0.0)],
		["↻", func(): _table_3d.call("orbit", 0.35, 0.0)],
		["+", func(): _table_3d.call("zoom", -1.4)],
		["−", func(): _table_3d.call("zoom", 1.4)],
	]:
		var cb := Button.new()
		cb.text = str(cam_cfg[0])
		cb.custom_minimum_size = Vector2(30, 24)
		cb.add_theme_font_size_override("font_size", 12)
		cb.add_theme_stylebox_override("normal", _style(Color(0.28, 0.22, 0.17), 6, 4, 1, GOLD.darkened(0.3)))
		cb.add_theme_color_override("font_color", PAPER)
		var fn: Callable = cam_cfg[1]
		cb.pressed.connect(func() -> void:
			fn.call()
			Sfx.play_ui("click")
		)
		fhb.add_child(cb)

	# RIGHT TACTICAL COMMAND RAIL
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(318, 0)
	right.add_theme_constant_override("separation", 8)
	body.add_child(right)

	var opp_card := PanelContainer.new()
	opp_card.add_theme_stylebox_override("panel", _style(PAPER, 12, 10, 8, RED))
	right.add_child(opp_card)
	var ohb := HBoxContainer.new()
	ohb.add_theme_constant_override("separation", 10)
	opp_card.add_child(ohb)

	_opp_crest_panel = PanelContainer.new()
	_opp_crest_panel.custom_minimum_size = Vector2(54, 54)
	_opp_crest_panel.add_theme_stylebox_override("panel", _style(RED, 10, 4, 4, RED.darkened(0.2)))
	_opp_crest_lbl = _lbl("M", 22, Color.WHITE, true)
	_opp_crest_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_opp_crest_lbl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	_opp_crest_panel.add_child(_opp_crest_lbl)
	ohb.add_child(_opp_crest_panel)

	var o_info := VBoxContainer.new()
	o_info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	o_info.add_theme_constant_override("separation", 2)
	ohb.add_child(o_info)
	_opp_name_lbl = _lbl("Marge Okafor", 15, INK, true)
	o_info.add_child(_opp_name_lbl)
	_opp_sub_lbl = _lbl("The Thornwild  •  Town Master", 11, INK_SOFT)
	_opp_sub_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	o_info.add_child(_opp_sub_lbl)

	var ucard := PanelContainer.new()
	ucard.add_theme_stylebox_override("panel", _style(PAPER, 12, 10, 8, TEAL))
	right.add_child(ucard)
	var uvb := VBoxContainer.new()
	uvb.add_theme_constant_override("separation", 5)
	ucard.add_child(uvb)
	_unit_title_lbl = _lbl("Unit Inspector", 15, TEAL, true)
	uvb.add_child(_unit_title_lbl)
	_unit_stats_lbl = _lbl("Click any painted miniature on the 3D table to inspect stats, movement & range.", 11, INK_SOFT)
	_unit_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	uvb.add_child(_unit_stats_lbl)
	_turn_hint_lbl = _lbl("Your Activation — Click a ready Teal unit!", 12, INK, true)
	_turn_hint_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	uvb.add_child(_turn_hint_lbl)

	var act_row := HBoxContainer.new()
	act_row.add_theme_constant_override("separation", 6)
	uvb.add_child(act_row)
	_hold_btn = Button.new()
	_hold_btn.text = "Confirm Move / Hold"
	_hold_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_hold_btn.add_theme_font_size_override("font_size", 11)
	_hold_btn.add_theme_stylebox_override("normal", _style(TEAL, 8, 8, 5, TEAL.darkened(0.25)))
	_hold_btn.add_theme_color_override("font_color", Color.WHITE)
	_hold_btn.pressed.connect(_on_confirm_move_only)
	act_row.add_child(_hold_btn)

	_cancel_btn = Button.new()
	_cancel_btn.text = "Cancel"
	_cancel_btn.custom_minimum_size = Vector2(72, 28)
	_cancel_btn.add_theme_font_size_override("font_size", 11)
	_cancel_btn.add_theme_stylebox_override("normal", _style(PAPER_2, 8, 6, 5, BORDER))
	_cancel_btn.add_theme_color_override("font_color", INK)
	_cancel_btn.pressed.connect(func() -> void:
		_selected_uid = -1
		_planned_pos = Vector2i(-1, -1)
		_refresh_all()
	)
	act_row.add_child(_cancel_btn)

	var lcard := PanelContainer.new()
	lcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lcard.add_theme_stylebox_override("panel", _style(PAPER, 12, 10, 8, BORDER))
	right.add_child(lcard)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 5)
	lcard.add_child(lvb)
	lvb.add_child(_lbl("Battle Chronicle", 15, INK, true))
	_log_box = VBoxContainer.new()
	_log_box.add_theme_constant_override("separation", 4)
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lvb.add_child(_log_box)

	# Match Over Overlay
	_result_panel = PanelContainer.new()
	_result_panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_result_panel.custom_minimum_size = Vector2(460, 185)
	_result_panel.offset_left = -230
	_result_panel.offset_right = 230
	_result_panel.offset_top = -95
	_result_panel.offset_bottom = 90
	_result_panel.add_theme_stylebox_override("panel", _style(PAPER, 18, 20, 16, GOLD))
	_result_panel.visible = false
	add_child(_result_panel)
	var rvb := VBoxContainer.new()
	rvb.add_theme_constant_override("separation", 10)
	rvb.alignment = BoxContainer.ALIGNMENT_CENTER
	_result_panel.add_child(rvb)
	_result_title = _lbl("Victory!", 24, TEAL, true)
	_result_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	rvb.add_child(_result_title)
	_result_sub = _lbl("", 13, INK)
	_result_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_result_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rvb.add_child(_result_sub)
	var rbtns := HBoxContainer.new()
	rbtns.alignment = BoxContainer.ALIGNMENT_CENTER
	rbtns.add_theme_constant_override("separation", 10)
	rvb.add_child(rbtns)
	_result_next_btn = _top_btn("Rematch")
	_result_next_btn.pressed.connect(_on_result_primary)
	rbtns.add_child(_result_next_btn)
	var r_exit := _top_btn("Back to Lobby")
	r_exit.pressed.connect(func() -> void: back_to_lobby.emit())
	rbtns.add_child(r_exit)


func start_battle(cfg: Dictionary) -> void:
	_config = cfg.duplicate(true)
	_reported_end = false
	_busy_ai = false
	_selected_uid = -1
	_planned_pos = Vector2i(-1, -1)
	_result_panel.visible = false

	var sc: Dictionary = Catalog.get_scenario(str(cfg["scenario_id"]))
	var full: Array[String] = EngineLogic.mirror_half(sc["half"])
	_edit_terrain.clear()
	_edit_shards.clear()
	for y in range(EngineLogic.H):
		var clean := ""
		for x in range(EngineLogic.W):
			var ch := full[y].substr(x, 1)
			if ch == "o":
				_edit_shards.append(Vector2i(x, y))
				clean += "."
			else:
				clean += ch
		_edit_terrain.append(clean)

	if bool(cfg.get("edit_terrain", false)):
		_terrain_mode = true
		_state = {}
		_terrain_bar.visible = true
		_refresh_terrain_bar()
		_table_3d.call("sync_terrain", _edit_terrain, _edit_shards, [])
		_table_3d.call("sync_units", {"units": []}, -1)
		_table_3d.call("set_highlights", [] as Array[Vector2i], [] as Array[Vector2i], Vector2i(-1, -1))
		_update_header_and_opp()
		_turn_hint_lbl.text = "3D TERRAIN BUILDER: Left-click tiles on the 3D table to place Woods, Rocks, Ruins, or Ember Shards!"
		_dice_lbl.text = "Terrain Setup — Design your tabletop battlefield, then click Deploy Warbands!"
		_hold_btn.disabled = true
		_cancel_btn.disabled = true
	else:
		_terrain_mode = false
		_terrain_bar.visible = false
		_launch_engine_from_terrain()


func _finish_terrain_setup() -> void:
	if _edit_shards.is_empty():
		_edit_shards.append(Vector2i(7, 4))
	_terrain_mode = false
	_terrain_bar.visible = false
	Sfx.play_ui("confirm")
	_launch_engine_from_terrain()


func _launch_engine_from_terrain() -> void:
	_state = EngineLogic.new_game(0, 0, [_config["player_list"], _config["opp_list"]], str(_config["scenario_id"]), _edit_terrain, _edit_shards)
	_selected_uid = -1
	_planned_pos = Vector2i(-1, -1)
	_busy_ai = false
	_dice_lbl.text = "Dice Tray: Click a ready Teal miniature on the 3D table to activate!"
	_refresh_all()


func _process(delta: float) -> void:
	if not visible or _table_3d == null:
		return
	if Input.is_key_pressed(KEY_Q):
		_table_3d.call("orbit", -1.6 * delta, 0.0)
	if Input.is_key_pressed(KEY_E):
		_table_3d.call("orbit", 1.6 * delta, 0.0)


func _unhandled_input(event: InputEvent) -> void:
	if not visible:
		return
	if event is InputEventKey:
		var k := event as InputEventKey
		if k.pressed and not k.echo and k.keycode == KEY_ESCAPE:
			Sfx.play_ui("cancel")
			back_to_lobby.emit()
			get_viewport().set_input_as_handled()


func _on_3d_input(ev: InputEvent) -> void:
	if _table_3d == null:
		return
	if ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.button_index == MOUSE_BUTTON_RIGHT:
			_orbit_dragging = mb.pressed
			_last_mouse = mb.position
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_UP:
			_table_3d.call("zoom", -1.1)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_WHEEL_DOWN:
			_table_3d.call("zoom", 1.1)
			return
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			var tile: Vector2i = _table_3d.call("tile_at_screen_pos", mb.position)
			if tile.x >= 0:
				if _terrain_mode:
					_paint_terrain(tile)
				else:
					_on_battle_tile_clicked(tile)
	elif ev is InputEventMouseMotion:
		var mm := ev as InputEventMouseMotion
		if _orbit_dragging:
			var d := mm.position - _last_mouse
			_last_mouse = mm.position
			_table_3d.call("orbit", -d.x * 0.009, d.y * 0.007)
		else:
			var tile: Vector2i = _table_3d.call("tile_at_screen_pos", mm.position)
			_table_3d.call("set_hover_tile", tile)


func _paint_terrain(t: Vector2i) -> void:
	var pts: Array[Vector2i] = [t]
	if _mirror_brush:
		var mx := EngineLogic.W - 1 - t.x
		if mx != t.x:
			pts.append(Vector2i(mx, t.y))

	for p in pts:
		if _brush == "r" and (p.x <= 1 or p.x >= EngineLogic.W - 2):
			continue
		if _brush == "o":
			var idx := _edit_shards.find(p)
			if idx >= 0:
				_edit_shards.remove_at(idx)
			else:
				_set_edit_tile(p.x, p.y, ".")
				_edit_shards.append(p)
		else:
			var idx := _edit_shards.find(p)
			if idx >= 0:
				_edit_shards.remove_at(idx)
			_set_edit_tile(p.x, p.y, _brush)

	Sfx.play_ui("click")
	_table_3d.call("sync_terrain", _edit_terrain, _edit_shards, [])


func _set_edit_tile(x: int, y: int, ch: String) -> void:
	var row := _edit_terrain[y]
	_edit_terrain[y] = row.substr(0, x) + ch + row.substr(x + 1)


func _on_battle_tile_clicked(tile: Vector2i) -> void:
	if _busy_ai or _state.is_empty() or bool(_state["over"]) or int(_state["to_move"]) != 0:
		return

	if _selected_uid >= 0:
		if _shoot_ids.has(tile):
			_execute_action({"unit": _selected_uid, "to": _planned_pos, "shoot": int(_shoot_ids[tile]), "fight": -1})
			return
		if _fight_ids.has(tile):
			_execute_action({"unit": _selected_uid, "to": _planned_pos, "shoot": -1, "fight": int(_fight_ids[tile])})
			return
		if _reach_map.has(tile):
			_planned_pos = tile
			Sfx.play_ui("click")
			_compute_selection_targets()
			_refresh_all()
			return

	var u: Dictionary = EngineLogic.unit_at(_state, tile.x, tile.y)
	if not u.is_empty():
		_show_unit_card(u)
		if int(u["side"]) == 0 and not bool(u["acted"]):
			_selected_uid = int(u["id"])
			_planned_pos = Vector2i(int(u["x"]), int(u["y"]))
			_reach_map = EngineLogic.reach(_state, u)
			_compute_selection_targets()
			Sfx.play_ui("click")
			_refresh_all()
			return
		else:
			Sfx.play_ui("click")
			return

	_selected_uid = -1
	_planned_pos = Vector2i(-1, -1)
	_refresh_all()


func _compute_selection_targets() -> void:
	_shoot_ids.clear()
	_fight_ids.clear()
	if _selected_uid < 0 or _state.is_empty():
		return
	var u: Dictionary = EngineLogic.by_id(_state, _selected_uid)
	if u.is_empty():
		return
	for e in EngineLogic.shootable(_state, u, _planned_pos.x, _planned_pos.y):
		_shoot_ids[Vector2i(int(e["x"]), int(e["y"]))] = int(e["id"])
	for e in EngineLogic.fightable(_state, u, _planned_pos.x, _planned_pos.y):
		_fight_ids[Vector2i(int(e["x"]), int(e["y"]))] = int(e["id"])


func _on_confirm_move_only() -> void:
	if _busy_ai or _selected_uid < 0 or bool(_state.get("over", false)):
		return
	_execute_action({"unit": _selected_uid, "to": _planned_pos, "shoot": -1, "fight": -1})


func _execute_action(a: Dictionary) -> void:
	_state = EngineLogic.act(_state, a)
	_selected_uid = -1
	_planned_pos = Vector2i(-1, -1)
	_reach_map.clear()
	_shoot_ids.clear()
	_fight_ids.clear()

	var clash: Dictionary = _state["last_clash"]
	if not clash.is_empty():
		Sfx.play_ui("shoot" if str(clash["kind"]) == "shoot" else "fight")
		_table_3d.call("spawn_clash_fx", clash["from"] as Vector2i, clash["target_pos"] as Vector2i, str(clash["kind"]))
		var out: Dictionary = clash["out"]
		var d_txt := ",".join((out["dice"] as Array).map(func(x): return str(x)))
		var s_txt := ",".join((out["saves"] as Array).map(func(x): return str(x)))
		var sv_part := " | Saves[%s] %d+" % [s_txt, int(out["save_need"])] if not (out["saves"] as Array).is_empty() else ""
		_dice_lbl.text = "%s → %s: Hit[%s] (%d+)%s → %d Wounds!" % [
			str(clash["attacker_name"]), str(clash["target_name"]), d_txt, int(out["need"]), sv_part, int(out["dealt"])
		]
	else:
		Sfx.play_ui("click")

	_refresh_all()

	if bool(_state["over"]):
		_handle_game_over()
		return

	if int(_state["to_move"]) == 1:
		_run_ai_activation()


func _run_ai_activation() -> void:
	_busy_ai = true
	_refresh_all()
	await get_tree().create_timer(0.50).timeout
	if not is_inside_tree() or bool(_state.get("over", true)):
		return
	var sk := int(_config.get("opp_skill", Catalog.SKILL_CLUB))
	var act: Dictionary = GeneralAI.choose(_state, sk, _rng)
	_busy_ai = false
	if not act.is_empty():
		_execute_action(act)


func _handle_game_over() -> void:
	if _reported_end:
		return
	_reported_end = true
	var w: int = EngineLogic.winner(_state)
	var you_won := (w == 0)
	var vp: Array = _state["vp"]
	var is_tourney := str(_config.get("mode", "skirmish")) == "tournament"
	var tr_idx := int(_config.get("tournament_round", -1))

	if is_tourney and you_won and tr_idx == Catalog.TOURNAMENT_ROUNDS.size() - 1:
		Progress.record_result(true, true)
		_result_title.text = "Store Cup Champion!!"
		_result_title.add_theme_color_override("font_color", GOLD.darkened(0.15))
		_result_sub.text = "You conquered all 3 rounds of the Third Shelf Saturday Skirmish Cup!\nFinal Score: You %d VP — %d VP Foe" % [int(vp[0]), int(vp[1])]
		_result_next_btn.text = "Play Again"
		Sfx.play_ui("trophy")
	elif is_tourney and you_won:
		Progress.record_result(true, false)
		var nxt: Dictionary = Catalog.TOURNAMENT_ROUNDS[tr_idx + 1]
		_result_title.text = "Round %d Cleared!" % (tr_idx + 1)
		_result_title.add_theme_color_override("font_color", TEAL)
		_result_sub.text = "Final Score: You %d VP — %d VP Foe\nNext Up: %s vs %s!" % [int(vp[0]), int(vp[1]), str(nxt["stage"]), str(Catalog.get_general(str(nxt["npc_id"]))["name"])]
		_result_next_btn.text = "Advance to Round %d →" % (tr_idx + 2)
		Sfx.play_ui("trophy")
	else:
		Progress.record_result(you_won, false)
		_result_title.text = "Victory!" if you_won else ("Draw!" if w == -1 else "Warband Defeated!")
		_result_title.add_theme_color_override("font_color", TEAL if you_won else RED)
		_result_sub.text = "Final Score: You %d VP  —  %d VP %s" % [int(vp[0]), int(vp[1]), str(Catalog.get_general(str(_config["opp_npc_id"]))["first"])]
		_result_next_btn.text = "Rematch"
		Sfx.play_ui("trophy" if you_won else "cancel")
	_result_panel.visible = true


func _on_result_primary() -> void:
	var is_tourney := str(_config.get("mode", "skirmish")) == "tournament"
	var tr_idx := int(_config.get("tournament_round", -1))
	if is_tourney and EngineLogic.winner(_state) == 0 and tr_idx >= 0 and tr_idx < Catalog.TOURNAMENT_ROUNDS.size() - 1:
		var nxt: Dictionary = Catalog.TOURNAMENT_ROUNDS[tr_idx + 1]
		var next_cfg := _config.duplicate(true)
		next_cfg["tournament_round"] = tr_idx + 1
		next_cfg["opp_npc_id"] = str(nxt["npc_id"])
		next_cfg["opp_faction"] = str(nxt["faction"])
		next_cfg["opp_skill"] = int(nxt["skill"])
		next_cfg["opp_list"] = (nxt["list"] as Array).duplicate()
		next_cfg["scenario_id"] = str(nxt["scenario"])
		next_cfg["edit_terrain"] = false
		start_battle(next_cfg)
		return
	start_battle(_config)


func _update_header_and_opp() -> void:
	var sc: Dictionary = Catalog.get_scenario(str(_config.get("scenario_id", "shardfall")))
	var prefix := ""
	if str(_config.get("mode", "")) == "tournament":
		var tr: Dictionary = Catalog.TOURNAMENT_ROUNDS[clampi(int(_config.get("tournament_round", 0)), 0, 2)]
		prefix = "[%s]  " % str(tr["stage"])
	_title_lbl.text = "%sEmberfall — %s" % [prefix, str(sc["name"])]

	var gen: Dictionary = Catalog.get_general(str(_config.get("opp_npc_id", "dale")))
	var fac: Dictionary = Catalog.get_faction(str(_config.get("opp_faction", "thorn")))
	var sk := int(_config.get("opp_skill", Catalog.SKILL_CLUB))
	_opp_crest_panel.add_theme_stylebox_override("panel", _style(fac["color"] as Color, 10, 4, 4, Catalog.skill_color(sk)))
	_opp_crest_lbl.text = str(gen["first"]).left(1)
	_opp_name_lbl.text = str(gen["name"])
	_opp_sub_lbl.text = "%s\n%s %s" % [str(fac["name"]), Catalog.skill_stars(sk), Catalog.skill_label(sk)]


func _show_unit_card(u: Dictionary) -> void:
	var tpl: Dictionary = Catalog.get_unit(str(u["type"]))
	var m_left: int = EngineLogic.models_left(u)
	_unit_title_lbl.text = "%s (%d/%d W)" % [str(tpl["name"]), int(u["wounds"]), int(u["max_wounds"])]
	var shoot_s := "  •  Shoot %dd@%d+ (R%d)" % [m_left * int(tpl["shots"]), int(tpl["shoot"]), int(tpl["range"])] if int(tpl["shots"]) > 0 else ""
	var k_lines: Array[String] = []
	for k in (tpl["keys"] as Array):
		k_lines.append(str(Catalog.KEY_TEXT.get(str(k), str(k))))
	var rules_s := ("\n" + "\n".join(k_lines)) if not k_lines.is_empty() else ""
	_unit_stats_lbl.text = "Models: %d  •  Move %d  •  Fight %dd@%d+%s  •  Save %d+%s" % [
		m_left, int(tpl["move"]), m_left * int(tpl["a"]), int(tpl["hit"]), shoot_s, int(tpl["save"]), rules_s
	]


func _refresh_terrain_bar() -> void:
	for bid in _brush_btns.keys():
		var b: Button = _brush_btns[bid]
		var sel := (str(bid) == _brush)
		b.add_theme_stylebox_override("normal", _style(GOLD if sel else PAPER_2, 6, 8, 3, Color(0.82, 0.44, 0.16) if sel else BORDER))
		b.add_theme_color_override("font_color", INK)
	_mirror_btn.text = "Mirror: ON" if _mirror_brush else "Mirror: OFF"
	_mirror_btn.add_theme_stylebox_override("normal", _style(TEAL if _mirror_brush else PAPER_2, 6, 8, 3, BORDER))
	_mirror_btn.add_theme_color_override("font_color", Color.WHITE if _mirror_brush else INK)


func _refresh_all() -> void:
	if _state.is_empty():
		return
	_update_header_and_opp()
	var vp: Array = _state["vp"]
	_round_lbl.text = "Round %d / %d" % [int(_state["round"]), int(_state["max_rounds"])]
	_score_lbl.text = "You %d VP  —  %d VP %s" % [int(vp[0]), int(vp[1]), str(Catalog.get_general(str(_config["opp_npc_id"]))["first"])]

	_table_3d.call("sync_terrain", _state["terrain"], _state["shards"], _state["held"])
	_table_3d.call("sync_units", _state, _selected_uid)

	var moves: Array[Vector2i] = []
	var targs: Array[Vector2i] = []
	for p_v in _reach_map.keys():
		moves.append(p_v as Vector2i)
	for p_v in _shoot_ids.keys():
		targs.append(p_v as Vector2i)
	for p_v in _fight_ids.keys():
		if not targs.has(p_v as Vector2i):
			targs.append(p_v as Vector2i)
	_table_3d.call("set_highlights", moves, targs, _planned_pos)

	var your_turn := (not _busy_ai and not bool(_state["over"]) and int(_state["to_move"]) == 0)
	_hold_btn.disabled = not (your_turn and _selected_uid >= 0)
	_cancel_btn.disabled = not (your_turn and _selected_uid >= 0)

	if bool(_state["over"]):
		_turn_hint_lbl.text = "Battle Complete!"
	elif not your_turn:
		_turn_hint_lbl.text = "%s is moving miniatures..." % str(Catalog.get_general(str(_config["opp_npc_id"]))["first"])
	elif _selected_uid < 0:
		_turn_hint_lbl.text = "Your Activation: Click a ready Teal miniature squad on the 3D table!"
	else:
		var u: Dictionary = EngineLogic.by_id(_state, _selected_uid)
		if not u.is_empty():
			_show_unit_card(u)
		_turn_hint_lbl.text = "Click Teal square to move, Red target (%d in range!) to attack, or Confirm Move." % targs.size()

	while _log_box.get_child_count() > 0:
		var ch := _log_box.get_child(0)
		_log_box.remove_child(ch)
		ch.queue_free()
	var evs: Array = _state["events"]
	var start_i := maxi(0, evs.size() - 8)
	for i in range(start_i, evs.size()):
		var ev: Dictionary = evs[i]
		var s_id := int(ev["side"])
		var pbg := Color(0.86, 0.94, 0.89) if s_id == 0 else (Color(0.96, 0.88, 0.86) if s_id == 1 else Color(0.98, 0.93, 0.78))
		var bcol := TEAL if s_id == 0 else (RED if s_id == 1 else GOLD)
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", _style(pbg, 8, 8, 4, bcol))
		var l := _lbl(str(ev["text"]), 11, INK)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		pill.add_child(l)
		_log_box.add_child(pill)


func _top_btn(txt: String) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = Vector2(98, 28)
	b.add_theme_font_size_override("font_size", 11)
	b.add_theme_stylebox_override("normal", _style(PAPER_2, 8, 8, 4, BORDER))
	b.add_theme_stylebox_override("hover", _style(Color(1.0, 0.97, 0.89), 8, 8, 4, GOLD))
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	return b


func _lbl(txt: String, sz: int, col: Color, bold: bool = false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_override("font", _font_bold if bold else _font)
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
