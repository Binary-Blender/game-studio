extends Control
## Standalone Emberfall Miniatures Lobby:
## Skirmish & Custom 3D Tabletop Sandbox, Saturday Store Cup (3-Round Tournament),
## and live 100-Point Warband Builder across all 4 factions (28 miniature kits).

signal battle_requested(config: Dictionary)
signal quit_requested

const Catalog := preload("res://scripts/catalog.gd")

const BG := Color(0.09, 0.07, 0.06)
const PAPER := Color(0.97, 0.94, 0.86)
const PAPER_2 := Color(0.93, 0.88, 0.77)
const BORDER := Color(0.76, 0.66, 0.50)
const INK := Color(0.22, 0.16, 0.12)
const INK_SOFT := Color(0.45, 0.36, 0.28)
const ACCENT := Color(0.84, 0.44, 0.16)
const TEAL := Color(0.18, 0.52, 0.45)
const RED := Color(0.78, 0.26, 0.26)

var _mode: String = "skirmish"
var _player_faction: String = "boiler"
var _player_list: Array[String] = []
var _scenario_id: String = "shardfall"
var _opp_npc_id: String = "dale"
var _opp_faction: String = "thorn"
var _edit_terrain_first: bool = false

var _mode_btns: Dictionary = {}
var _left_col: VBoxContainer
var _right_col: VBoxContainer
var _army_pts_lbl: Label
var _army_err_lbl: Label
var _launch_btn: Button
var _font := SystemFont.new()
var _font_bold := SystemFont.new()


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var names := PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "sans-serif"])
	_font.font_names = names
	_font_bold.font_names = names
	_font_bold.font_weight = 700
	_player_list = Catalog.preset_army(_player_faction, "balanced")
	_build_ui()
	_refresh()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = BG
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(PAPER, 20, 22, 16, ACCENT))
	margin.add_child(card)

	var root_vb := VBoxContainer.new()
	root_vb.add_theme_constant_override("separation", 10)
	card.add_child(root_vb)

	var hdr := HBoxContainer.new()
	hdr.add_theme_constant_override("separation", 10)
	root_vb.add_child(hdr)
	var title := _lbl("Emberfall Miniatures — 3D Skirmish Wargame", 24, INK, true)
	title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hdr.add_child(title)

	for mcfg in [["skirmish", "Skirmish & Sandbox"], ["tournament", "Saturday Store Cup"]]:
		var mid := str(mcfg[0])
		var b := Button.new()
		b.text = str(mcfg[1])
		b.custom_minimum_size = Vector2(174, 34)
		b.pressed.connect(func() -> void:
			_mode = mid
			Sfx.play_ui("click")
			_refresh()
		)
		hdr.add_child(b)
		_mode_btns[mid] = b

	var fs_b := Button.new()
	fs_b.text = "Fullscreen"
	fs_b.custom_minimum_size = Vector2(100, 34)
	fs_b.set_meta("shortcut", "toggle_fullscreen")
	fs_b.add_theme_stylebox_override("normal", _style(PAPER_2, 10, 8, 5, BORDER))
	fs_b.add_theme_color_override("font_color", INK)
	fs_b.pressed.connect(func() -> void:
		Settings.toggle_fullscreen()
		Sfx.play_ui("click")
	)
	hdr.add_child(fs_b)

	var quit_b := Button.new()
	quit_b.text = "Quit Game"
	quit_b.custom_minimum_size = Vector2(106, 34)
	quit_b.set_meta("shortcut", "back")
	quit_b.add_theme_stylebox_override("normal", _style(PAPER_2, 10, 10, 5, BORDER))
	quit_b.add_theme_color_override("font_color", INK)
	quit_b.pressed.connect(func() -> void:
		Sfx.play_ui("cancel")
		quit_requested.emit()
	)
	hdr.add_child(quit_b)

	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	root_vb.add_child(body)

	var left_panel := PanelContainer.new()
	left_panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left_panel.add_theme_stylebox_override("panel", _style(PAPER_2, 14, 12, 10, BORDER))
	body.add_child(left_panel)
	_left_col = VBoxContainer.new()
	_left_col.add_theme_constant_override("separation", 8)
	left_panel.add_child(_left_col)

	var right_panel := PanelContainer.new()
	right_panel.custom_minimum_size = Vector2(540, 0)
	right_panel.add_theme_stylebox_override("panel", _style(PAPER_2, 14, 12, 10, BORDER))
	body.add_child(right_panel)
	_right_col = VBoxContainer.new()
	_right_col.add_theme_constant_override("separation", 6)
	right_panel.add_child(_right_col)

	var foot := HBoxContainer.new()
	foot.add_theme_constant_override("separation", 12)
	root_vb.add_child(foot)

	_army_err_lbl = _lbl("Warband Legal! Ready to deploy.", 13, TEAL, true)
	_army_err_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	foot.add_child(_army_err_lbl)

	_launch_btn = Button.new()
	_launch_btn.text = "Deploy to 3D Battle Table  →"
	_launch_btn.custom_minimum_size = Vector2(290, 42)
	_launch_btn.add_theme_font_override("font", _font_bold)
	_launch_btn.add_theme_font_size_override("font_size", 15)
	_launch_btn.pressed.connect(_on_launch)
	foot.add_child(_launch_btn)


func set_mode(mode_id: String) -> void:
	_mode = mode_id
	_refresh()


func _clear_box(box: Node) -> void:
	while box.get_child_count() > 0:
		var c := box.get_child(0)
		box.remove_child(c)
		c.queue_free()


func _refresh() -> void:
	for mid in _mode_btns.keys():
		var b: Button = _mode_btns[mid]
		var sel := (str(mid) == _mode)
		b.add_theme_stylebox_override("normal", _style(TEAL if sel else PAPER_2, 10, 10, 5, TEAL.darkened(0.2) if sel else BORDER))
		b.add_theme_color_override("font_color", Color.WHITE if sel else INK)

	_rebuild_left()
	_rebuild_army_builder()

	var errs: Array[String] = Catalog.validate_army(_player_list)
	var valid := errs.is_empty()
	_launch_btn.disabled = not valid
	if valid:
		_army_err_lbl.text = "✓ Legal %s Warband (%d / 100 pts, %d units)" % [
			str(Catalog.get_faction(_player_faction)["name"]),
			Catalog.points_of(_player_list), _player_list.size()
		]
		_army_err_lbl.add_theme_color_override("font_color", TEAL)
		var bg := ACCENT if _mode == "tournament" else TEAL
		_launch_btn.add_theme_stylebox_override("normal", _style(bg, 12, 14, 8, bg.darkened(0.25)))
		_launch_btn.add_theme_color_override("font_color", Color.WHITE)
		if _mode == "tournament":
			_launch_btn.text = "Enter Saturday Cup (Round 1)  →"
		elif _scenario_id == "sandbox" or _edit_terrain_first:
			_launch_btn.text = "Open 3D Terrain Builder  →"
		else:
			_launch_btn.text = "Deploy to 3D Battle Table  →"
	else:
		_army_err_lbl.text = "⚠ " + str(errs[0])
		_army_err_lbl.add_theme_color_override("font_color", RED)
		_launch_btn.add_theme_stylebox_override("normal", _style(Color(0.80, 0.76, 0.70), 12, 14, 8, BORDER))
		_launch_btn.add_theme_color_override("font_color", INK_SOFT)


func _rebuild_left() -> void:
	_clear_box(_left_col)

	if _mode == "tournament":
		_left_col.add_child(_lbl("Third Shelf Saturday Skirmish Cup (3 Rounds)", 17, INK, true))
		_left_col.add_child(_lbl("Win 3 straight battles across 3 escalating scenarios to hoist the Store Cup!\nStore Cups Won: %d   •   Lifetime Skirmish Record: %dW – %dL" % [Progress.cups, Progress.wins, Progress.losses], 12, INK_SOFT))

		for tr_v in Catalog.TOURNAMENT_ROUNDS:
			var tr: Dictionary = tr_v
			var gen: Dictionary = Catalog.get_general(str(tr["npc_id"]))
			var fac: Dictionary = Catalog.get_faction(str(tr["faction"]))
			var sc: Dictionary = Catalog.get_scenario(str(tr["scenario"]))
			var sk := int(tr["skill"])
			var scol: Color = Catalog.skill_color(sk)

			var card := PanelContainer.new()
			card.add_theme_stylebox_override("panel", _style(PAPER, 12, 12, 10, scol))
			_left_col.add_child(card)
			var hb := HBoxContainer.new()
			hb.add_theme_constant_override("separation", 12)
			card.add_child(hb)

			var crest := PanelContainer.new()
			crest.custom_minimum_size = Vector2(54, 54)
			crest.add_theme_stylebox_override("panel", _style(fac["color"] as Color, 10, 4, 4, scol))
			var cl := _lbl(str(gen["first"]).left(1), 22, Color.WHITE, true)
			cl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			cl.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			crest.add_child(cl)
			hb.add_child(crest)

			var ivb := VBoxContainer.new()
			ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			ivb.add_theme_constant_override("separation", 2)
			hb.add_child(ivb)
			ivb.add_child(_lbl("Round %d: %s" % [int(tr["round"]), str(tr["stage"])], 13, ACCENT, true))
			ivb.add_child(_lbl("%s (%s %s)  —  %s" % [str(gen["name"]), Catalog.skill_stars(sk), Catalog.skill_label(sk), str(fac["name"])], 12, INK))
			ivb.add_child(_lbl("Scenario: %s" % str(sc["name"]), 11, INK_SOFT))
		return

	_left_col.add_child(_lbl("1. Choose Battlefield Scenario", 16, INK, true))
	var sc_grid := GridContainer.new()
	sc_grid.columns = 2
	sc_grid.add_theme_constant_override("h_separation", 6)
	sc_grid.add_theme_constant_override("v_separation", 6)
	_left_col.add_child(sc_grid)

	var active_sc: Dictionary = Catalog.get_scenario(_scenario_id)
	for sc in Catalog.SCENARIOS:
		var sid := str(sc["id"])
		var sel := (sid == _scenario_id)
		var b := Button.new()
		b.text = str(sc["name"])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(180, 34)
		b.add_theme_font_size_override("font_size", 12)
		b.add_theme_stylebox_override("normal", _style(TEAL if sel else PAPER, 8, 8, 4, TEAL.darkened(0.2) if sel else BORDER))
		b.add_theme_color_override("font_color", Color.WHITE if sel else INK)
		b.pressed.connect(func() -> void:
			_scenario_id = sid
			Sfx.play_ui("click")
			_refresh()
		)
		sc_grid.add_child(b)

	var sc_desc := _lbl(str(active_sc["blurb"]), 12, INK_SOFT)
	sc_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_left_col.add_child(sc_desc)

	var terr_btn := Button.new()
	var t_on := _edit_terrain_first or _scenario_id == "sandbox"
	terr_btn.text = "3D Terrain Placement Before Battle: %s" % ("ON (Place Woods, Rocks, Ruins & Shards!)" if t_on else "OFF (Use Preset Map)")
	terr_btn.add_theme_font_size_override("font_size", 12)
	terr_btn.add_theme_stylebox_override("normal", _style(Color(0.99, 0.92, 0.72) if t_on else PAPER, 8, 10, 6, ACCENT if t_on else BORDER))
	terr_btn.add_theme_color_override("font_color", INK)
	terr_btn.pressed.connect(func() -> void:
		_edit_terrain_first = not _edit_terrain_first
		Sfx.play_ui("click")
		_refresh()
	)
	_left_col.add_child(terr_btn)

	_left_col.add_child(_lbl("2. Choose Rival General & Enemy Warband", 16, INK, true))
	var opp_row := HBoxContainer.new()
	opp_row.add_theme_constant_override("separation", 6)
	_left_col.add_child(opp_row)
	for gen in Catalog.GENERALS:
		var oid := str(gen["id"])
		var osk := int(gen["skill"])
		var sel := (oid == _opp_npc_id)
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(76, 50)
		b.text = "%s\n%s" % [str(gen["first"]), Catalog.skill_stars(osk)]
		b.add_theme_font_size_override("font_size", 11)
		var scol: Color = Catalog.skill_color(osk)
		b.add_theme_stylebox_override("normal", _style(scol if sel else PAPER, 8, 4, 4, scol.darkened(0.2) if sel else BORDER))
		b.add_theme_color_override("font_color", Color.WHITE if sel else INK)
		b.pressed.connect(func() -> void:
			_opp_npc_id = oid
			Sfx.play_ui("click")
			_refresh()
		)
		opp_row.add_child(b)

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 6)
	_left_col.add_child(frow)
	for f in Catalog.FACTIONS:
		var fid := str(f["id"])
		var sel := (fid == _opp_faction)
		var fcol: Color = f["color"]
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(90, 32)
		b.text = "vs " + str(f["name"]).replace("The ", "")
		b.add_theme_font_size_override("font_size", 11)
		b.add_theme_stylebox_override("normal", _style(fcol if sel else PAPER, 8, 4, 3, fcol.darkened(0.2) if sel else BORDER))
		b.add_theme_color_override("font_color", Color.WHITE if sel else INK)
		b.pressed.connect(func() -> void:
			_opp_faction = fid
			Sfx.play_ui("click")
			_refresh()
		)
		frow.add_child(b)

	var stats_l := _lbl("Career Record: %dW – %dL   •   Store Cups Won: %d" % [Progress.wins, Progress.losses, Progress.cups], 12, INK_SOFT)
	_left_col.add_child(stats_l)


func _rebuild_army_builder() -> void:
	_clear_box(_right_col)

	var top_r := HBoxContainer.new()
	_right_col.add_child(top_r)
	var hdr := _lbl("Your 100-Point Warband Builder", 16, INK, true)
	hdr.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	top_r.add_child(hdr)
	_army_pts_lbl = _lbl("%d / 100 pts (%d/7)" % [Catalog.points_of(_player_list), _player_list.size()], 13, TEAL, true)
	top_r.add_child(_army_pts_lbl)

	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 5)
	_right_col.add_child(frow)
	for f in Catalog.FACTIONS:
		var fid := str(f["id"])
		var sel := (fid == _player_faction)
		var fcol: Color = f["color"]
		var b := Button.new()
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.custom_minimum_size = Vector2(90, 32)
		b.text = str(f["name"]).replace("The ", "")
		b.add_theme_font_size_override("font_size", 11)
		b.add_theme_stylebox_override("normal", _style(fcol if sel else PAPER, 8, 4, 3, fcol.darkened(0.2) if sel else BORDER))
		b.add_theme_color_override("font_color", Color.WHITE if sel else INK)
		b.pressed.connect(func() -> void:
			if _player_faction != fid:
				_player_faction = fid
				_player_list = Catalog.preset_army(fid, "balanced")
				Sfx.play_ui("click")
				_refresh()
		)
		frow.add_child(b)

	var prow := HBoxContainer.new()
	prow.add_theme_constant_override("separation", 6)
	_right_col.add_child(prow)
	var fac_blurb := _lbl(str(Catalog.get_faction(_player_faction)["blurb"]), 11, INK_SOFT)
	fac_blurb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fac_blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	prow.add_child(fac_blurb)
	for pstyle in [["balanced", "Preset: Classic"], ["heavy", "Preset: Elite"]]:
		var st_id := str(pstyle[0])
		var pb := Button.new()
		pb.text = str(pstyle[1])
		pb.add_theme_font_size_override("font_size", 10)
		pb.add_theme_stylebox_override("normal", _style(PAPER, 6, 6, 3, BORDER))
		pb.add_theme_color_override("font_color", INK)
		pb.pressed.connect(func() -> void:
			_player_list = Catalog.preset_army(_player_faction, st_id)
			Sfx.play_ui("click")
			_refresh()
		)
		prow.add_child(pb)

	for u in Catalog.units_for_faction(_player_faction):
		var uid := str(u["id"])
		var cnt := 0
		for id_v in _player_list:
			if str(id_v) == uid:
				cnt += 1

		var row := PanelContainer.new()
		row.add_theme_stylebox_override("panel", _style(Color(0.99, 0.97, 0.90) if cnt > 0 else PAPER, 8, 8, 4, TEAL if cnt > 0 else BORDER))
		_right_col.add_child(row)
		var hb := HBoxContainer.new()
		hb.add_theme_constant_override("separation", 6)
		row.add_child(hb)

		var ivb := VBoxContainer.new()
		ivb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		ivb.add_theme_constant_override("separation", 1)
		hb.add_child(ivb)
		var keys_s := ", ".join((u["keys"] as Array).map(func(k): return str(k).capitalize()))
		var title_s := "%s [%s] — %d pts%s" % [str(u["name"]), str(u["role"]).capitalize(), int(u["points"]), "  •  " + keys_s if keys_s != "" else ""]
		ivb.add_child(_lbl(title_s, 12, INK, true))
		var shoot_s := " · Shoot %dd@%d+ R%d" % [int(u["models"]) * int(u["shots"]), int(u["shoot"]), int(u["range"])] if int(u["shots"]) > 0 else ""
		var stat_s := "%dM/%dW · Mv%d · Fight %dd@%d+%s · Sv %d+" % [
			int(u["models"]), int(u["w"]), int(u["move"]), int(u["models"]) * int(u["a"]), int(u["hit"]), shoot_s, int(u["save"])
		]
		ivb.add_child(_lbl(stat_s, 10, INK_SOFT))

		var minus_b := Button.new()
		minus_b.text = "−"
		minus_b.custom_minimum_size = Vector2(28, 26)
		minus_b.disabled = cnt <= 0
		minus_b.add_theme_stylebox_override("normal", _style(PAPER_2, 6, 2, 1, BORDER))
		minus_b.add_theme_color_override("font_color", INK)
		minus_b.pressed.connect(func() -> void:
			var idx := _player_list.find(uid)
			if idx >= 0:
				_player_list.remove_at(idx)
				Sfx.play_ui("click")
				_refresh()
		)
		hb.add_child(minus_b)

		var cnt_l := _lbl("×%d" % cnt, 12, TEAL if cnt > 0 else INK_SOFT, true)
		cnt_l.custom_minimum_size = Vector2(24, 0)
		cnt_l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		hb.add_child(cnt_l)

		var plus_b := Button.new()
		plus_b.text = "+"
		plus_b.custom_minimum_size = Vector2(28, 26)
		var max_c := 1 if (str(u["role"]) == "leader" or str(u["role"]) == "monster") else Catalog.MAX_SAME
		plus_b.disabled = cnt >= max_c or _player_list.size() >= Catalog.MAX_UNITS or Catalog.points_of(_player_list) + int(u["points"]) > Catalog.POINTS_LIMIT
		plus_b.add_theme_stylebox_override("normal", _style(TEAL, 6, 2, 1, TEAL.darkened(0.2)))
		plus_b.add_theme_color_override("font_color", Color.WHITE)
		plus_b.pressed.connect(func() -> void:
			_player_list.append(uid)
			Sfx.play_ui("click")
			_refresh()
		)
		hb.add_child(plus_b)


func _on_launch() -> void:
	if not Catalog.validate_army(_player_list).is_empty():
		Sfx.play_ui("cancel")
		return
	Sfx.play_ui("confirm")
	Progress.save_army_list(_player_faction, _player_list)
	if _mode == "tournament":
		var r1: Dictionary = Catalog.TOURNAMENT_ROUNDS[0]
		battle_requested.emit({
			"mode": "tournament",
			"tournament_round": 0,
			"player_faction": _player_faction,
			"player_list": _player_list.duplicate(),
			"opp_npc_id": str(r1["npc_id"]),
			"opp_faction": str(r1["faction"]),
			"opp_skill": int(r1["skill"]),
			"opp_list": (r1["list"] as Array).duplicate(),
			"scenario_id": str(r1["scenario"]),
			"edit_terrain": false,
		})
	else:
		var gen: Dictionary = Catalog.get_general(_opp_npc_id)
		battle_requested.emit({
			"mode": "skirmish",
			"tournament_round": -1,
			"player_faction": _player_faction,
			"player_list": _player_list.duplicate(),
			"opp_npc_id": _opp_npc_id,
			"opp_faction": _opp_faction,
			"opp_skill": int(gen["skill"]),
			"opp_list": Catalog.preset_army(_opp_faction, "balanced"),
			"scenario_id": _scenario_id,
			"edit_terrain": _edit_terrain_first or _scenario_id == "sandbox",
		})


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
