extends Control
## Banners of Brindle — Full-screen 2-to-4 Player Voronoi Archipelago Battle Screen.

signal back_to_lobby

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")
const RivalAI := preload("res://scripts/ai.gd")

const BG_DARK := Color(0.10, 0.15, 0.20)
const SEA_BG := Color(0.16, 0.34, 0.46)
const PANEL_BG := Color(0.96, 0.93, 0.86)
const PANEL_ALT := Color(0.91, 0.86, 0.76)
const BORDER := Color(0.68, 0.58, 0.42)
const INK := Color(0.19, 0.14, 0.10)
const INK_SOFT := Color(0.42, 0.34, 0.26)
const NEU_COL := Color(0.46, 0.44, 0.42)
const GOLD := Color(0.98, 0.80, 0.24)
const ATK_RING := Color(0.96, 0.32, 0.26)

var _config: Dictionary = {}
var _seats: Array[Dictionary] = []
var _state: Dictionary = {}
var _rng := RandomNumberGenerator.new()
var _busy: bool = false
var _fast_ai: bool = false
var _recorded: bool = false
var _ai_token: int = 0

var _selected_t: int = -1
var _hovered_t: int = -1
var _hovered_region: String = ""
var _muster_all: bool = false
var _attack_all: bool = true
var _last_arrow: Dictionary = {} # {from, to, color, took}
var _log_lines: Array[Dictionary] = []

var _season_lbl: Label
var _speed_btn: Button
var _map_canvas: Control
var _regions_row: HBoxContainer
var _toggle_btn: Button
var _phase_btn: Button
var _houses_box: VBoxContainer
var _phase_lbl: Label
var _dice_lbl: Label
var _log_box: VBoxContainer
var _overlay: PanelContainer
var _ov_title: Label
var _ov_sub: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()


func start_match(cfg: Dictionary) -> void:
	_config = cfg.duplicate(true)
	_seats.clear()
	for s_v in (cfg.get("seats", []) as Array):
		_seats.append(s_v as Dictionary)
	var n_players: int = clampi(int(cfg.get("n_players", 4)), 2, 4)
	var seed_val: int = int(cfg.get("seed", 0))
	if seed_val != 0:
		_rng.seed = seed_val
	else:
		_rng.randomize()

	_ai_token += 1
	_busy = false
	_recorded = false
	_selected_t = -1
	_hovered_t = -1
	_hovered_region = ""
	_muster_all = false
	_attack_all = true
	_last_arrow = {}
	_log_lines.clear()
	_overlay.visible = false

	_state = EngineLogic.new_game(seed_val, 0, n_players)
	_add_log("Season 1 begins! First House to %d lands wins." % int(_state["win_at"]), INK_SOFT)
	_refresh_all()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = BG_DARK
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 14)
	margin.add_theme_constant_override("margin_right", 14)
	margin.add_theme_constant_override("margin_top", 10)
	margin.add_theme_constant_override("margin_bottom", 10)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 8)
	margin.add_child(root)

	# Top bar
	var top := PanelContainer.new()
	top.add_theme_stylebox_override("panel", _style(Color(0.15, 0.22, 0.29), 8, 14, 7, Color(0.36, 0.48, 0.56)))
	root.add_child(top)
	var thb := HBoxContainer.new()
	thb.add_theme_constant_override("separation", 12)
	top.add_child(thb)

	var brand := _lbl("BANNERS OF BRINDLE", 18, Color(0.98, 0.94, 0.84))
	thb.add_child(brand)

	_season_lbl = _lbl("Season 1 / 12  •  Goal: 12 Lands", 14, Color(0.78, 0.88, 0.93))
	_season_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	thb.add_child(_season_lbl)

	_speed_btn = _btn("AI Speed: Normal", Color(0.24, 0.34, 0.42), Color(0.95, 0.95, 0.92), Vector2(138, 30), 12)
	_speed_btn.pressed.connect(func() -> void:
		Sfx.play_ui("click")
		_fast_ai = not _fast_ai
		_speed_btn.text = "AI Speed: Fast" if _fast_ai else "AI Speed: Normal"
	)
	thb.add_child(_speed_btn)

	var fs_btn := _btn("Fullscreen", Color(0.24, 0.34, 0.42), Color(0.95, 0.95, 0.92), Vector2(96, 30), 12)
	fs_btn.pressed.connect(func() -> void:
		Sfx.play_ui("click")
		Settings.toggle_fullscreen()
	)
	thb.add_child(fs_btn)

	var lobby_btn := _btn("Lobby", Color(0.46, 0.20, 0.20), Color(0.98, 0.94, 0.92), Vector2(82, 30), 12)
	lobby_btn.set_meta("shortcut", "back")
	lobby_btn.pressed.connect(func() -> void:
		Sfx.play_ui("cancel")
		_ai_token += 1
		back_to_lobby.emit()
	)
	thb.add_child(lobby_btn)

	# Main area: Left map column + Right tactical rail
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	root.add_child(body)

	var map_col := VBoxContainer.new()
	map_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	map_col.size_flags_vertical = Control.SIZE_EXPAND_FILL
	map_col.add_theme_constant_override("separation", 8)
	body.add_child(map_col)

	var mpanel := PanelContainer.new()
	mpanel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	mpanel.add_theme_stylebox_override("panel", _style(SEA_BG, 10, 4, 4, Color(0.55, 0.46, 0.32), 2))
	map_col.add_child(mpanel)

	_map_canvas = Control.new()
	_map_canvas.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_map_canvas.mouse_filter = Control.MOUSE_FILTER_STOP
	_map_canvas.draw.connect(_draw_map)
	_map_canvas.gui_input.connect(_on_map_input)
	mpanel.add_child(_map_canvas)

	# Bottom bar: Region bonus badges + action controls
	var bot := PanelContainer.new()
	bot.add_theme_stylebox_override("panel", _style(PANEL_BG, 8, 10, 6, BORDER))
	map_col.add_child(bot)
	var bhb := HBoxContainer.new()
	bhb.add_theme_constant_override("separation", 8)
	bot.add_child(bhb)

	_regions_row = HBoxContainer.new()
	_regions_row.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_regions_row.add_theme_constant_override("separation", 5)
	bhb.add_child(_regions_row)

	_toggle_btn = _btn("Place: +1", PANEL_ALT, INK, Vector2(118, 34), 12)
	_toggle_btn.pressed.connect(_on_toggle_mode)
	bhb.add_child(_toggle_btn)

	var h0: Dictionary = Catalog.get_house(0)
	_phase_btn = _btn("Hold → March", h0["color"] as Color, Color.WHITE, Vector2(130, 34), 12)
	_phase_btn.name = "PhaseButton"
	_phase_btn.pressed.connect(_on_phase_advance)
	bhb.add_child(_phase_btn)

	# Right Tactical Rail
	var rail := VBoxContainer.new()
	rail.custom_minimum_size = Vector2(310, 0)
	rail.size_flags_vertical = Control.SIZE_EXPAND_FILL
	rail.add_theme_constant_override("separation", 8)
	body.add_child(rail)

	# Houses standings
	var hcard := PanelContainer.new()
	hcard.add_theme_stylebox_override("panel", _style(PANEL_BG, 10, 12, 10, BORDER))
	rail.add_child(hcard)
	var hvb := VBoxContainer.new()
	hvb.add_theme_constant_override("separation", 6)
	hcard.add_child(hvb)
	hvb.add_child(_lbl("Noble Houses", 15, INK))
	_houses_box = VBoxContainer.new()
	_houses_box.add_theme_constant_override("separation", 6)
	hvb.add_child(_houses_box)

	# Phase & Battle Dice card
	var pcard := PanelContainer.new()
	pcard.add_theme_stylebox_override("panel", _style(PANEL_ALT, 10, 12, 10, BORDER))
	rail.add_child(pcard)
	var pvb := VBoxContainer.new()
	pvb.add_theme_constant_override("separation", 4)
	pcard.add_child(pvb)
	_phase_lbl = _lbl("Your Turn — Muster", 14, INK)
	_phase_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pvb.add_child(_phase_lbl)
	_dice_lbl = _lbl("Click one of your islands to deploy armies.", 12, INK_SOFT)
	_dice_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	pvb.add_child(_dice_lbl)

	# Campaign Chronicle
	var lcard := PanelContainer.new()
	lcard.size_flags_vertical = Control.SIZE_EXPAND_FILL
	lcard.add_theme_stylebox_override("panel", _style(PANEL_BG, 10, 12, 10, BORDER))
	rail.add_child(lcard)
	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 5)
	lcard.add_child(lvb)
	lvb.add_child(_lbl("Campaign Chronicle", 14, INK))
	_log_box = VBoxContainer.new()
	_log_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_log_box.add_theme_constant_override("separation", 4)
	lvb.add_child(_log_box)

	# Victory / Defeat overlay
	_overlay = PanelContainer.new()
	_overlay.visible = false
	_overlay.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	_overlay.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_overlay.grow_vertical = Control.GROW_DIRECTION_BOTH
	_overlay.custom_minimum_size = Vector2(460, 220)
	_overlay.add_theme_stylebox_override("panel", _style(Color(0.13, 0.19, 0.25, 0.96), 14, 26, 22, GOLD, 3))
	add_child(_overlay)
	var ovb := VBoxContainer.new()
	ovb.alignment = BoxContainer.ALIGNMENT_CENTER
	ovb.add_theme_constant_override("separation", 12)
	_overlay.add_child(ovb)
	_ov_title = _lbl("VICTORY!", 28, GOLD)
	_ov_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	ovb.add_child(_ov_title)
	_ov_sub = _lbl("", 14, Color(0.92, 0.94, 0.96))
	_ov_sub.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_ov_sub.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ovb.add_child(_ov_sub)
	var ob_row := HBoxContainer.new()
	ob_row.alignment = BoxContainer.ALIGNMENT_CENTER
	ob_row.add_theme_constant_override("separation", 12)
	ovb.add_child(ob_row)
	var rematch := _btn("Rematch", Color(0.16, 0.56, 0.48), Color.WHITE, Vector2(140, 40), 14)
	rematch.pressed.connect(func() -> void:
		Sfx.play_ui("click")
		start_match(_config)
	)
	ob_row.add_child(rematch)
	var back_b := _btn("Back to Lobby", Color(0.46, 0.20, 0.20), Color.WHITE, Vector2(140, 40), 14)
	back_b.pressed.connect(func() -> void:
		Sfx.play_ui("click")
		back_to_lobby.emit()
	)
	ob_row.add_child(back_b)


func _to_screen(pt: Vector2) -> Vector2:
	var sz := _map_canvas.size
	var pad := 16.0
	var sx := (sz.x - pad * 2.0) / EngineLogic.MAP_W
	var sy := (sz.y - pad * 2.0) / EngineLogic.MAP_H
	return Vector2(pad + pt.x * sx, pad + pt.y * sy)


func _from_screen(pt: Vector2) -> Vector2:
	var sz := _map_canvas.size
	var pad := 16.0
	var sx := (sz.x - pad * 2.0) / EngineLogic.MAP_W
	var sy := (sz.y - pad * 2.0) / EngineLogic.MAP_H
	return Vector2((pt.x - pad) / maxf(0.001, sx), (pt.y - pad) / maxf(0.001, sy))


func _draw_map() -> void:
	if _state.is_empty():
		return
	var sz := _map_canvas.size
	if sz.x < 20.0 or sz.y < 20.0:
		return

	_map_canvas.draw_rect(Rect2(Vector2.ZERO, sz), SEA_BG, true)
	# Subtle cartographic grid lines
	var grid_col := Color(0.24, 0.44, 0.56, 0.28)
	var gx := 80.0
	while gx < sz.x:
		_map_canvas.draw_line(Vector2(gx, 0.0), Vector2(gx, sz.y), grid_col, 1.0)
		gx += 80.0
	var gy := 80.0
	while gy < sz.y:
		_map_canvas.draw_line(Vector2(0.0, gy), Vector2(sz.x, gy), grid_col, 1.0)
		gy += 80.0

	var m: Dictionary = EngineLogic.get_map()
	var terrs: Array = m["territories"]
	var own: Array = _state["owner"]
	var arm: Array = _state["armies"]
	var phase := str(_state["phase"])
	var your_turn := (not _busy and not bool(_state["over"]) and int(_state["to_move"]) == 0)

	# Dashed sea routes
	for pair in (m["sea_routes"] as Array):
		var pa := _to_screen(terrs[int(pair[0])]["at"] as Vector2)
		var pb := _to_screen(terrs[int(pair[1])]["at"] as Vector2)
		_map_canvas.draw_dashed_line(pa, pb, Color(0.90, 0.96, 1.0, 0.72), 2.5, 7.0)

	# Coastal shadow pass
	for i in range(terrs.size()):
		var poly_raw: PackedVector2Array = terrs[i]["shape"]
		var shadow := PackedVector2Array()
		for pt in poly_raw:
			shadow.append(_to_screen(pt) + Vector2(3.5, 4.5))
		_map_canvas.draw_colored_polygon(shadow, Color(0.06, 0.16, 0.24, 0.55))

	# Voronoi island polygons (pure region colors so bonus groups are unmistakable!)
	for i in range(terrs.size()):
		var t: Dictionary = terrs[i]
		var reg := str(t["region"])
		var poly_raw: PackedVector2Array = t["shape"]
		var poly_s := PackedVector2Array()
		for pt in poly_raw:
			poly_s.append(_to_screen(pt))
		var reg_col: Color = EngineLogic.REGIONS[reg]["color"] as Color
		var fill := reg_col
		if _hovered_region != "" and reg != _hovered_region:
			fill = reg_col.darkened(0.18)

		var is_sel := (i == _selected_t)
		var is_atk_target := false
		var is_march_target := false
		if your_turn and _selected_t >= 0:
			if phase == "attack" and EngineLogic.can_attack(_state, _selected_t, i):
				is_atk_target = true
			elif phase == "march" and EngineLogic.can_march(_state, _selected_t, i):
				is_march_target = true
		if is_sel or is_atk_target or is_march_target or i == _hovered_t or (_hovered_region != "" and reg == _hovered_region):
			fill = fill.lightened(0.14)

		_map_canvas.draw_colored_polygon(poly_s, fill)

	# Pass 2a: Thin interior borders between territories in the SAME region
	for i in range(terrs.size()):
		var t: Dictionary = terrs[i]
		var reg := str(t["region"])
		var reg_col: Color = EngineLogic.REGIONS[reg]["color"] as Color
		var poly_raw: PackedVector2Array = t["shape"]
		var cnt := poly_raw.size()
		for e in range(cnt):
			var a_raw := poly_raw[e]
			var b_raw := poly_raw[(e + 1) % cnt]
			if _edge_same_region(terrs, i, reg, a_raw, b_raw):
				_map_canvas.draw_line(_to_screen(a_raw), _to_screen(b_raw), reg_col.darkened(0.36), 1.4, true)

	# Pass 2b: Bold dark ink borders along coastlines & between DIFFERENT regions
	for i in range(terrs.size()):
		var t: Dictionary = terrs[i]
		var reg := str(t["region"])
		var poly_raw: PackedVector2Array = t["shape"]
		var cnt := poly_raw.size()
		var region_lit := (_hovered_region != "" and reg == _hovered_region)
		for e in range(cnt):
			var a_raw := poly_raw[e]
			var b_raw := poly_raw[(e + 1) % cnt]
			if not _edge_same_region(terrs, i, reg, a_raw, b_raw):
				var bcol := GOLD if region_lit else Color(0.14, 0.11, 0.08, 0.92)
				var bw := 3.8 if region_lit else 3.2
				_map_canvas.draw_line(_to_screen(a_raw), _to_screen(b_raw), bcol, bw, true)

	# Pass 2c: Selection & attack/march target highlight outlines
	for i in range(terrs.size()):
		var is_sel := (i == _selected_t)
		var is_atk_target := false
		var is_march_target := false
		if your_turn and _selected_t >= 0:
			if phase == "attack" and EngineLogic.can_attack(_state, _selected_t, i):
				is_atk_target = true
			elif phase == "march" and EngineLogic.can_march(_state, _selected_t, i):
				is_march_target = true
		if not (is_sel or is_atk_target or is_march_target):
			continue
		var poly_raw: PackedVector2Array = terrs[i]["shape"]
		var closed := PackedVector2Array()
		for pt in poly_raw:
			closed.append(_to_screen(pt))
		closed.append(closed[0])
		_map_canvas.draw_polyline(closed, GOLD if (is_sel or is_march_target) else ATK_RING, 3.8, true)

	# Last battle arrow
	if not _last_arrow.is_empty():
		var fa := _to_screen(terrs[int(_last_arrow["from"])]["at"] as Vector2)
		var fb := _to_screen(terrs[int(_last_arrow["to"])]["at"] as Vector2)
		var acol: Color = _last_arrow["color"] as Color
		var dir := (fb - fa).normalized()
		var p1 := fa + dir * 18.0
		var p2 := fb - dir * 20.0
		if p1.distance_to(p2) > 8.0:
			_map_canvas.draw_line(p1, p2, Color(0.08, 0.06, 0.05, 0.75), 5.5, true)
			_map_canvas.draw_line(p1, p2, acol.lightened(0.15), 3.0, true)
			var perp := Vector2(-dir.y, dir.x)
			var head := PackedVector2Array([p2 + dir * 5.0, p2 - dir * 8.0 + perp * 7.0, p2 - dir * 8.0 - perp * 7.0])
			_map_canvas.draw_colored_polygon(head, acol.lightened(0.2))

	# Banner shields, army counts, territory names (ownership lives on bold House medallions!)
	var font := ThemeDB.fallback_font
	for i in range(terrs.size()):
		var t: Dictionary = terrs[i]
		var center := _to_screen(t["at"] as Vector2)
		var o := int(own[i])
		var is_sel := (i == _selected_t)

		if o >= 0:
			var badge_col: Color = Catalog.get_house(o)["color"] as Color
			if is_sel:
				_map_canvas.draw_circle(center, 22.0, GOLD)
			_map_canvas.draw_circle(center + Vector2(1.5, 2.2), 18.0, Color(0.05, 0.04, 0.03, 0.45))
			_map_canvas.draw_circle(center, 18.0, Color(0.12, 0.10, 0.08))
			_map_canvas.draw_circle(center, 16.0, Color(0.98, 0.96, 0.90))
			_map_canvas.draw_circle(center, 14.0, badge_col)
		else:
			_map_canvas.draw_circle(center, 13.5, Color(0.18, 0.16, 0.14, 0.85))
			_map_canvas.draw_circle(center, 11.5, NEU_COL)

		var a_txt := str(int(arm[i]))
		var fsz := 15 if o >= 0 else 13
		var tw := font.get_string_size(a_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz).x
		_map_canvas.draw_string(font, center + Vector2(-tw * 0.5, 5.5), a_txt, HORIZONTAL_ALIGNMENT_LEFT, -1, fsz, Color.WHITE)

		var tname := str(t["name"])
		var nw := font.get_string_size(tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11).x
		var npos := center + Vector2(-nw * 0.5, 30.0 if o >= 0 else 25.0)
		_map_canvas.draw_string(font, npos + Vector2(1.2, 1.2), tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.06, 0.05, 0.04, 0.92))
		_map_canvas.draw_string(font, npos, tname, HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.99, 0.96, 0.88))

	# Subtle compass rose in bottom-right corner
	var cc := Vector2(sz.x - 42.0, sz.y - 42.0)
	_map_canvas.draw_arc(cc, 20.0, 0.0, TAU, 24, Color(0.88, 0.94, 0.98, 0.35), 1.5, true)
	_map_canvas.draw_line(cc + Vector2(0, -24), cc + Vector2(0, 24), Color(0.88, 0.94, 0.98, 0.40), 1.5)
	_map_canvas.draw_line(cc + Vector2(-24, 0), cc + Vector2(24, 0), Color(0.88, 0.94, 0.98, 0.40), 1.5)
	_map_canvas.draw_string(font, cc + Vector2(-4.5, -26), "N", HORIZONTAL_ALIGNMENT_LEFT, -1, 11, Color(0.95, 0.92, 0.82, 0.70))


func _edge_same_region(terrs: Array, tid: int, reg: String, a: Vector2, b: Vector2) -> bool:
	for nb_v in (terrs[tid]["land"] as Array):
		var other: Dictionary = terrs[int(nb_v)]
		if str(other["region"]) != reg:
			continue
		var opoly: PackedVector2Array = other["shape"]
		var has_a := false
		var has_b := false
		for pt in opoly:
			if absf(pt.x - a.x) < 0.08 and absf(pt.y - a.y) < 0.08:
				has_a = true
			if absf(pt.x - b.x) < 0.08 and absf(pt.y - b.y) < 0.08:
				has_b = true
		if has_a and has_b:
			return true
	return false


func _hit_territory(pos: Vector2) -> int:
	var mp := _from_screen(pos)
	var terrs: Array = EngineLogic.get_map()["territories"]
	for i in range(terrs.size()):
		if Geometry2D.is_point_in_polygon(mp, terrs[i]["shape"] as PackedVector2Array):
			return i
	return -1


func _on_map_input(ev: InputEvent) -> void:
	if ev is InputEventMouseMotion:
		var h := _hit_territory((ev as InputEventMouseMotion).position)
		if h != _hovered_t:
			_hovered_t = h
			_map_canvas.queue_redraw()
	elif ev is InputEventMouseButton:
		var mb := ev as InputEventMouseButton
		if mb.pressed and mb.button_index == MOUSE_BUTTON_LEFT:
			if _busy or bool(_state.get("over", true)) or int(_state["to_move"]) != 0:
				return
			var tid := _hit_territory(mb.position)
			if tid < 0:
				_selected_t = -1
				_map_canvas.queue_redraw()
				return
			_handle_click(tid)


func _handle_click(tid: int) -> void:
	var phase := str(_state["phase"])
	var own: Array = _state["owner"]
	var arm: Array = _state["armies"]

	if phase == "muster":
		if int(own[tid]) == 0:
			var n := int(_state["muster"]) if _muster_all else 1
			_apply_action({"kind": "place", "t": tid, "n": n})
		else:
			Sfx.play_ui("cancel")
		return

	if phase == "attack":
		if _selected_t >= 0 and EngineLogic.can_attack(_state, _selected_t, tid):
			var from_t := _selected_t
			_apply_action({"kind": "attack", "from": from_t, "to": tid, "all": _attack_all})
			if int((_state["owner"] as Array)[tid]) == 0 and int((_state["armies"] as Array)[tid]) >= 2:
				_selected_t = tid
			elif int((_state["armies"] as Array)[from_t]) < 2:
				_selected_t = -1
			_map_canvas.queue_redraw()
			return
		if int(own[tid]) == 0 and int(arm[tid]) >= 2:
			_selected_t = tid
			Sfx.play_ui("click")
			_map_canvas.queue_redraw()
		else:
			_selected_t = -1
			Sfx.play_ui("cancel")
			_map_canvas.queue_redraw()
		return

	if phase == "march":
		if _selected_t >= 0 and EngineLogic.can_march(_state, _selected_t, tid):
			var move_n := int(arm[_selected_t]) - 1
			_apply_action({"kind": "march", "from": _selected_t, "to": tid, "n": move_n})
			return
		if int(own[tid]) == 0 and int(arm[tid]) >= 2:
			_selected_t = tid
			Sfx.play_ui("click")
			_map_canvas.queue_redraw()
		else:
			_selected_t = -1
			Sfx.play_ui("cancel")
			_map_canvas.queue_redraw()


func _on_toggle_mode() -> void:
	if _state.is_empty():
		return
	Sfx.play_ui("click")
	if str(_state["phase"]) == "muster":
		_muster_all = not _muster_all
	else:
		_attack_all = not _attack_all
	_refresh_controls()


func _on_phase_advance() -> void:
	if _busy or _state.is_empty() or bool(_state["over"]) or int(_state["to_move"]) != 0:
		return
	var phase := str(_state["phase"])
	if phase == "attack":
		_selected_t = -1
		_apply_action({"kind": "hold"})
	elif phase == "march":
		_selected_t = -1
		_apply_action({"kind": "done"})


func _apply_action(a: Dictionary) -> void:
	var actor := int(_state["to_move"])
	var hcol: Color = Catalog.get_house(actor)["color"] as Color
	var aname := _seat_name(actor)
	var terrs: Array = EngineLogic.get_map()["territories"]
	var kind := str(a.get("kind", ""))

	var next_s: Dictionary = EngineLogic.act(_state, a)
	if next_s == _state:
		return
	_state = next_s

	match kind:
		"place":
			Sfx.play_ui("muster")
			if actor != 0:
				_add_log("%s musters +%d at %s." % [aname, int(a["n"]), str(terrs[int(a["t"])]["name"])], hcol.darkened(0.2))
		"attack":
			var b: Dictionary = _state["battle"] as Dictionary
			var from_t := int(b.get("from", a["from"]))
			var to_t := int(b.get("to", a["to"]))
			var took := bool(b.get("took", false))
			var elim := bool(b.get("eliminated", false))
			_last_arrow = {"from": from_t, "to": to_t, "color": hcol, "took": took}
			var fn := str(terrs[from_t]["name"])
			var tn := str(terrs[to_t]["name"])
			var verb_cap := "capture" if actor == 0 else "captures"
			var verb_elim := "eliminate" if actor == 0 else "eliminates"
			var verb_clash := "clash" if actor == 0 else "clashes"
			if took:
				Sfx.play_ui("capture")
				if elim:
					var def_s := int(b.get("defender", -1))
					_add_log("%s %s %s and %s %s!" % [aname, verb_cap, tn, verb_elim, _seat_name(def_s)], hcol.darkened(0.25))
				else:
					_add_log("%s %s %s from %s!" % [aname, verb_cap, tn, fn], hcol.darkened(0.2))
			else:
				Sfx.play_ui("clash")
				_add_log("%s %s at %s (-%d / -%d)." % [aname, verb_clash, tn, int(b.get("lost_a", 0)), int(b.get("lost_d", 0))], hcol.darkened(0.15))
		"march":
			Sfx.play_ui("click")
			_selected_t = -1
			var verb_march := "march" if actor == 0 else "marches"
			_add_log("%s %s %d → %s." % [aname, verb_march, int(a["n"]), str(terrs[int(a["to"])]["name"])], hcol.darkened(0.15))
		"hold":
			Sfx.play_ui("click")
		"done":
			Sfx.play_ui("click")

	_refresh_all()

	if bool(_state["over"]):
		_on_game_over()
	elif int(_state["to_move"]) != 0 and not _busy:
		_run_ai_turns(_ai_token)


func _run_ai_turns(token: int) -> void:
	_busy = true
	_refresh_controls()
	while token == _ai_token and not _state.is_empty() and not bool(_state["over"]) and int(_state["to_move"]) != 0:
		var delay := 0.08 if _fast_ai else 0.34
		if DisplayServer.get_name() == "headless":
			await get_tree().process_frame
		else:
			await get_tree().create_timer(delay).timeout
		if token != _ai_token or _state.is_empty() or bool(_state["over"]):
			break
		var seat := int(_state["to_move"])
		var sk := int(_seats[seat].get("skill", Catalog.SKILL_CASUAL)) if seat < _seats.size() else Catalog.SKILL_CASUAL
		var move: Dictionary = RivalAI.choose(_state, sk, _rng)
		_apply_action(move)
	if token == _ai_token:
		_busy = false
		_refresh_all()


func _on_game_over() -> void:
	var champ: int = EngineLogic.winner(_state)
	var n_players: int = int(_state["n"])
	var won := (champ == 0)
	if not _recorded:
		_recorded = true
		Progress.record_result(won, n_players)
	if won:
		Sfx.play_ui("trophy")
		_ov_title.text = "VICTORY!"
		_ov_title.add_theme_color_override("font_color", GOLD)
		_ov_sub.text = "House Brindle claims the archipelago in Season %d (%d lands held)!" % [
			int(_state["season"]), EngineLogic.held(_state, 0)
		]
	elif champ < 0:
		Sfx.play_ui("click")
		_ov_title.text = "STALEMATE"
		_ov_title.add_theme_color_override("font_color", Color(0.86, 0.88, 0.90))
		_ov_sub.text = "After 12 Seasons, the Noble Houses stand deadlocked."
	else:
		Sfx.play_ui("cancel")
		var h: Dictionary = Catalog.get_house(champ)
		_ov_title.text = "DEFEAT"
		_ov_title.add_theme_color_override("font_color", (h["color"] as Color).lightened(0.2))
		_ov_sub.text = "%s (%s) wins the Isles in Season %d with %d lands!" % [
			str(h["name"]), _seat_name(champ), int(_state["season"]), EngineLogic.held(_state, champ)
		]
	_overlay.visible = true


func _seat_name(seat: int) -> String:
	if seat >= 0 and seat < _seats.size():
		return str(_seats[seat]["name"])
	return str(Catalog.get_house(seat)["short"])


func _add_log(msg: String, col: Color) -> void:
	_log_lines.push_front({"text": msg, "color": col})
	if _log_lines.size() > 10:
		_log_lines.resize(10)


func _refresh_all() -> void:
	if _state.is_empty():
		return
	_season_lbl.text = "Season %d / %d  •  Goal: %d Lands  •  %d Players" % [
		int(_state["season"]), EngineLogic.SEASONS, int(_state["win_at"]), int(_state["n"])
	]
	_refresh_houses()
	_refresh_regions()
	_refresh_controls()
	_refresh_dice()
	_refresh_log()
	_map_canvas.queue_redraw()


func _refresh_houses() -> void:
	while _houses_box.get_child_count() > 0:
		var ch := _houses_box.get_child(0)
		_houses_box.remove_child(ch)
		ch.queue_free()

	var n := int(_state["n"])
	var turn := int(_state["to_move"])
	var goal := int(_state["win_at"])
	var over := bool(_state["over"])
	for s in range(n):
		var h: Dictionary = Catalog.get_house(s)
		var hcol: Color = h["color"] as Color
		var is_alive: bool = EngineLogic.alive(_state, s)
		var active := (not over and s == turn)
		var bg: Color = (h["tint"] as Color) if is_alive else Color(0.84, 0.82, 0.78)
		var bd: Color = GOLD if active else (hcol if is_alive else Color(0.58, 0.56, 0.52))
		var card := PanelContainer.new()
		card.add_theme_stylebox_override("panel", _style(bg, 7, 9, 6, bd, 3 if active else 2))

		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 8)
		card.add_child(hb)

		var bar := ColorRect.new()
		bar.custom_minimum_size = Vector2(8, 34)
		bar.color = hcol if is_alive else NEU_COL
		hb.add_child(bar)

		var vb := VBoxContainer.new()
		vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		vb.add_theme_constant_override("separation", 1)
		hb.add_child(vb)

		var label_top := "%s (%s)" % [str(h["short"]), _seat_name(s)] if s > 0 else "House Brindle (You)"
		if s > 0 and s < _seats.size():
			label_top += " " + Catalog.skill_stars(int(_seats[s]["skill"]))
		var top_l := _lbl(label_top, 12, hcol.darkened(0.28) if is_alive else INK_SOFT)
		top_l.clip_text = true
		vb.add_child(top_l)

		if is_alive:
			var lands: int = EngineLogic.held(_state, s)
			var armies: int = EngineLogic.total_armies(_state, s)
			var next_m: int = EngineLogic.muster_for(_state, s)
			vb.add_child(_lbl("Lands: %d/%d  •  Armies: %d  •  +%d/turn" % [lands, goal, armies, next_m], 11, INK_SOFT))
		else:
			vb.add_child(_lbl("ELIMINATED", 11, Color(0.58, 0.20, 0.20)))

		_houses_box.add_child(card)


func _refresh_regions() -> void:
	while _regions_row.get_child_count() > 0:
		var ch := _regions_row.get_child(0)
		_regions_row.remove_child(ch)
		ch.queue_free()

	var n := int(_state["n"])
	for r in EngineLogic.REGION_IDS:
		var rd: Dictionary = EngineLogic.REGIONS[r] as Dictionary
		var owner_seat := -1
		for s in range(n):
			if EngineLogic.regions_of(_state, s).has(r):
				owner_seat = s
				break
		var rcol: Color = rd["color"] as Color
		var bd: Color = (Catalog.get_house(owner_seat)["color"] as Color) if owner_seat >= 0 else rcol.darkened(0.38)
		var chip := PanelContainer.new()
		chip.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		chip.mouse_filter = Control.MOUSE_FILTER_STOP
		chip.add_theme_stylebox_override("panel", _style(rcol, 6, 6, 4, bd, 3 if owner_seat >= 0 else 2))
		var cap_r := r
		chip.mouse_entered.connect(func() -> void:
			_hovered_region = cap_r
			_map_canvas.queue_redraw()
		)
		chip.mouse_exited.connect(func() -> void:
			if _hovered_region == cap_r:
				_hovered_region = ""
				_map_canvas.queue_redraw()
		)
		var l := _lbl("%s +%d" % [str(rd["name"]), int(rd["bonus"])], 11, INK)
		l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		l.clip_text = true
		chip.add_child(l)
		_regions_row.add_child(chip)


func _refresh_controls() -> void:
	var turn := int(_state["to_move"])
	var phase := str(_state["phase"])
	var yours := (turn == 0 and not _busy and not bool(_state["over"]))

	if bool(_state["over"]):
		_phase_lbl.text = "Campaign Complete"
	elif turn != 0:
		var h: Dictionary = Catalog.get_house(turn)
		_phase_lbl.text = "%s (%s) — %s..." % [str(h["short"]), _seat_name(turn), phase.capitalize()]
		_phase_lbl.add_theme_color_override("font_color", (h["color"] as Color).darkened(0.25))
	else:
		var h0: Dictionary = Catalog.get_house(0)
		_phase_lbl.add_theme_color_override("font_color", (h0["color"] as Color).darkened(0.25))
		if phase == "muster":
			_phase_lbl.text = "Your Turn — Muster (%d left)" % int(_state["muster"])
		elif phase == "attack":
			_phase_lbl.text = "Your Turn — Attack Phase"
		else:
			_phase_lbl.text = "Your Turn — March Phase"

	if phase == "muster":
		_toggle_btn.text = "Place: +All" if _muster_all else "Place: +1"
		_toggle_btn.disabled = not yours
		_phase_btn.text = "Muster First"
		_phase_btn.disabled = true
	elif phase == "attack":
		_toggle_btn.text = "Fight: All-Out" if _attack_all else "Fight: 1 Clash"
		_toggle_btn.disabled = not yours
		_phase_btn.text = "Hold → March"
		_phase_btn.disabled = not yours
	else:
		_toggle_btn.text = "March: All-1"
		_toggle_btn.disabled = true
		_phase_btn.text = "End Turn"
		_phase_btn.disabled = not yours


func _refresh_dice() -> void:
	var b: Dictionary = _state["battle"] as Dictionary
	if b.is_empty():
		var phase := str(_state["phase"])
		if int(_state["to_move"]) == 0:
			if phase == "muster":
				_dice_lbl.text = "Click one of your teal islands to place reinforcements."
			elif phase == "attack":
				_dice_lbl.text = "Click an island with 2+ armies, then click an adjacent red-bordered foe."
			else:
				_dice_lbl.text = "Optionally shift spare armies between adjacent teal islands, or End Turn."
		else:
			_dice_lbl.text = "Rival general is weighing moves..."
		return

	var att: Array = b.get("attack", []) as Array
	var def: Array = b.get("defend", []) as Array
	var as_s := _join_dice(att)
	var ds_s := _join_dice(def)
	var res := "CAPTURED!" if bool(b.get("took", false)) else "Held (-%d atk / -%d def)" % [int(b.get("lost_a", 0)), int(b.get("lost_d", 0))]
	_dice_lbl.text = "Atk [%s] vs Def [%s]  →  %s" % [as_s, ds_s, res]


func _join_dice(arr: Array) -> String:
	var parts: PackedStringArray = PackedStringArray()
	for v in arr:
		parts.append(str(int(v)))
	return ", ".join(parts)


func _refresh_log() -> void:
	while _log_box.get_child_count() > 0:
		var ch := _log_box.get_child(0)
		_log_box.remove_child(ch)
		ch.queue_free()

	for entry in _log_lines:
		var l := _lbl(str(entry["text"]), 11, entry["color"] as Color)
		l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		_log_box.add_child(l)


func _lbl(txt: String, size: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	return l


func _btn(txt: String, bg: Color, fg: Color, min_sz: Vector2, size: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", size)
	b.add_theme_stylebox_override("normal", _style(bg, 7, 8, 4, bg.darkened(0.28), 2))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.08), 7, 8, 4, bg.darkened(0.2), 2))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.1), 7, 8, 4, bg.darkened(0.35), 2))
	b.add_theme_stylebox_override("disabled", _style(Color(0.76, 0.72, 0.66), 7, 8, 4, Color(0.58, 0.54, 0.48), 1))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.42, 0.38))
	return b


func _style(bg: Color, rad: int, px: int, py: int, bd: Color, bw: int = 2) -> StyleBoxFlat:
	var sb := StyleBoxFlat.new()
	sb.bg_color = bg
	sb.border_color = bd
	sb.set_border_width_all(bw)
	sb.set_corner_radius_all(rad)
	sb.content_margin_left = px
	sb.content_margin_right = px
	sb.content_margin_top = py
	sb.content_margin_bottom = py
	return sb
