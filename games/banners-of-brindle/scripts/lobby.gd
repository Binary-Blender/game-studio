extends Control
## Banners of Brindle — Campaign Lobby (2, 3, or 4 player setup with Kettle Creek rivals).

signal match_requested(config: Dictionary)
signal quit_requested

const Catalog := preload("res://scripts/catalog.gd")
const EngineLogic := preload("res://scripts/engine.gd")

const BG_DARK := Color(0.11, 0.16, 0.21)
const CARD_BG := Color(0.96, 0.93, 0.86)
const CARD_ALT := Color(0.91, 0.86, 0.76)
const BORDER := Color(0.68, 0.58, 0.42)
const INK := Color(0.19, 0.14, 0.10)
const INK_SOFT := Color(0.42, 0.34, 0.26)
const ACCENT := Color(0.78, 0.27, 0.24)
const GOLD := Color(0.86, 0.64, 0.18)

var _n_players: int = 4
var _rival_ids: Array[String] = ["dale", "toby", "marge"]
var _count_btns: Dictionary = {}
var _seats_box: VBoxContainer
var _stats_lbl: Label
var _goal_lbl: Label


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_build_ui()
	_refresh()


func set_player_count(n: int) -> void:
	_n_players = clampi(n, 2, 4)
	_refresh()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = BG_DARK
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 28)
	margin.add_theme_constant_override("margin_right", 28)
	margin.add_theme_constant_override("margin_top", 20)
	margin.add_theme_constant_override("margin_bottom", 20)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 16)
	margin.add_child(root)

	# Header bar
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _style(Color(0.15, 0.22, 0.29), 12, 18, 12, Color(0.36, 0.48, 0.56)))
	root.add_child(hdr)
	var hhb := HBoxContainer.new()
	hhb.add_theme_constant_override("separation", 14)
	hdr.add_child(hhb)

	var title_box := VBoxContainer.new()
	title_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	title_box.add_theme_constant_override("separation", 2)
	hhb.add_child(title_box)

	var title := _lbl("BANNERS OF BRINDLE", 28, Color(0.98, 0.94, 0.84))
	title_box.add_child(title)
	var sub := _lbl("Archipelago Dice War  •  Third Shelf Games, Kettle Creek", 13, Color(0.76, 0.84, 0.89))
	title_box.add_child(sub)

	var fs_btn := _btn("Fullscreen", Color(0.24, 0.34, 0.42), Color(0.95, 0.95, 0.92), Vector2(118, 38), 13)
	fs_btn.set_meta("shortcut", "toggle_fullscreen")
	fs_btn.pressed.connect(func() -> void:
		Sfx.play_ui("click")
		Settings.toggle_fullscreen()
	)
	hhb.add_child(fs_btn)

	var quit_btn := _btn("Quit Game", Color(0.46, 0.20, 0.20), Color(0.98, 0.94, 0.92), Vector2(118, 38), 13)
	quit_btn.set_meta("shortcut", "back")
	quit_btn.pressed.connect(func() -> void:
		Sfx.play_ui("cancel")
		quit_requested.emit()
	)
	hhb.add_child(quit_btn)

	# Main two-column body
	var body := HBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 18)
	root.add_child(body)

	# Left: Table Setup (Player Count + House Seats)
	var left := PanelContainer.new()
	left.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	left.size_flags_stretch_ratio = 1.65
	left.add_theme_stylebox_override("panel", _style(CARD_BG, 12, 20, 18, BORDER))
	body.add_child(left)

	var lvb := VBoxContainer.new()
	lvb.add_theme_constant_override("separation", 14)
	left.add_child(lvb)

	var sec_cnt := _lbl("1. Choose Table Size", 17, INK)
	lvb.add_child(sec_cnt)

	var cnt_row := HBoxContainer.new()
	cnt_row.add_theme_constant_override("separation", 10)
	lvb.add_child(cnt_row)
	for n in [2, 3, 4]:
		var goal: int = EngineLogic.win_at(n)
		var b := _btn("%d Players\nWin at %d Lands" % [n, goal], CARD_ALT, INK, Vector2(0, 56), 14)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var cap_n: int = n
		b.pressed.connect(func() -> void:
			Sfx.play_ui("click")
			_n_players = cap_n
			_refresh()
		)
		cnt_row.add_child(b)
		_count_btns[n] = b

	var sep := HSeparator.new()
	lvb.add_child(sep)

	var sec_seats := _lbl("2. Noble Houses & Rival Generals", 17, INK)
	lvb.add_child(sec_seats)

	_seats_box = VBoxContainer.new()
	_seats_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_seats_box.add_theme_constant_override("separation", 10)
	lvb.add_child(_seats_box)

	# Right: Campaign Brief, Rules, Career Stats, Launch
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.size_flags_stretch_ratio = 1.0
	right.add_theme_constant_override("separation", 14)
	body.add_child(right)

	var brief := PanelContainer.new()
	brief.add_theme_stylebox_override("panel", _style(CARD_BG, 12, 18, 16, BORDER))
	brief.size_flags_vertical = Control.SIZE_EXPAND_FILL
	right.add_child(brief)

	var bvb := VBoxContainer.new()
	bvb.add_theme_constant_override("separation", 10)
	brief.add_child(bvb)

	bvb.add_child(_lbl("How to Conquer the Isles", 17, INK))
	_goal_lbl = _lbl("", 14, ACCENT)
	_goal_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	bvb.add_child(_goal_lbl)

	var rules := _lbl(
		"• 26 territories across 6 bonus regions, linked by land borders and 5 dashed sea routes.\n\n" +
		"• MUSTER: Gain max(3, lands / 3) armies + full Region Bonuses (+2 or +3) + 1 Spoils if you captured a land last turn.\n\n" +
		"• ATTACK: Select an adjacent enemy or neutral island. Roll up to 3 dice (hit on 4+) vs up to 2 defender dice (hit on 3+). Toggle 1 Clash or All-Out.\n\n" +
		"• MARCH: Once per turn, shift spare armies between two adjacent friendly territories.\n\n" +
		"• 12 SEASONS: If no House hits the victory goal by Season 12, the House holding the most lands wins (tiebreak: total armies).",
		13, INK_SOFT
	)
	rules.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	rules.size_flags_vertical = Control.SIZE_EXPAND_FILL
	bvb.add_child(rules)

	var stats_card := PanelContainer.new()
	stats_card.add_theme_stylebox_override("panel", _style(CARD_ALT, 12, 18, 12, BORDER))
	right.add_child(stats_card)
	var svb := VBoxContainer.new()
	svb.add_theme_constant_override("separation", 4)
	stats_card.add_child(svb)
	svb.add_child(_lbl("Your Ledger", 15, INK))
	_stats_lbl = _lbl("", 13, INK_SOFT)
	_stats_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	svb.add_child(_stats_lbl)

	var launch := _btn("Launch Campaign →", ACCENT, Color.WHITE, Vector2(0, 56), 19)
	launch.name = "LaunchButton"
	launch.pressed.connect(_on_launch)
	right.add_child(launch)


func _refresh() -> void:
	for n in [2, 3, 4]:
		var b: Button = _count_btns[n]
		var active: bool = (n == _n_players)
		var bg_c: Color = Color(0.16, 0.50, 0.44) if active else CARD_ALT
		var bd_c: Color = GOLD if active else BORDER
		var tx_c: Color = Color.WHITE if active else INK
		b.add_theme_stylebox_override("normal", _style(bg_c, 8, 10, 6, bd_c, 3 if active else 2))
		b.add_theme_stylebox_override("hover", _style(bg_c.lightened(0.08), 8, 10, 6, bd_c, 3 if active else 2))
		b.add_theme_color_override("font_color", tx_c)
		b.add_theme_color_override("font_hover_color", tx_c)

	while _seats_box.get_child_count() > 0:
		var ch := _seats_box.get_child(0)
		_seats_box.remove_child(ch)
		ch.queue_free()

	for seat in range(_n_players):
		_seats_box.add_child(_build_seat_row(seat))

	var goal: int = EngineLogic.win_at(_n_players)
	var start_l: int = int(EngineLogic.START_LAND_BY_N[_n_players])
	var neutral_l: int = 26 - start_l * _n_players
	_goal_lbl.text = "%d-Player Campaign: Each House starts with %d lands (%d neutral). First to %d lands wins!" % [
		_n_players, start_l, neutral_l, goal
	]

	var w2: int = int(Progress.wins_by_count.get("2", 0))
	var w3: int = int(Progress.wins_by_count.get("3", 0))
	var w4: int = int(Progress.wins_by_count.get("4", 0))
	_stats_lbl.text = "Record: %dW – %dL   |   Wins: 2P (%d)  •  3P (%d)  •  4P (%d)" % [
		Progress.wins, Progress.losses, w2, w3, w4
	]


func _build_seat_row(seat: int) -> PanelContainer:
	var house: Dictionary = Catalog.get_house(seat)
	var hcol: Color = house["color"] as Color
	var card := PanelContainer.new()
	card.add_theme_stylebox_override("panel", _style(house["tint"] as Color, 10, 14, 10, hcol, 2))

	var hb := HBoxContainer.new()
	hb.add_theme_constant_override("separation", 12)
	card.add_child(hb)

	var crest := ColorRect.new()
	crest.custom_minimum_size = Vector2(28, 42)
	crest.color = hcol
	hb.add_child(crest)

	var info := VBoxContainer.new()
	info.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 2)
	hb.add_child(info)
	info.add_child(_lbl("Seat %d — %s" % [seat + 1, str(house["name"])], 15, hcol.darkened(0.25)))

	if seat == 0:
		info.add_child(_lbl("Human Commander (You)", 13, INK_SOFT))
		var tag := _lbl("READY", 12, Color(0.12, 0.44, 0.36))
		tag.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
		hb.add_child(tag)
	else:
		var r_idx: int = seat - 1
		var rival: Dictionary = Catalog.get_rival(_rival_ids[r_idx])
		var sk: int = int(rival["skill"])
		var stars: String = Catalog.skill_stars(sk)
		var sk_lbl: String = Catalog.skill_label(sk)
		info.add_child(_lbl("%s  •  %s  %s" % [str(rival["name"]), sk_lbl, stars], 13, INK))

		var prev_b := _btn("◀", CARD_ALT, INK, Vector2(38, 36), 14)
		var cap_idx: int = r_idx
		prev_b.pressed.connect(func() -> void:
			Sfx.play_ui("click")
			_cycle_rival(cap_idx, -1)
		)
		hb.add_child(prev_b)

		var next_b := _btn("▶", CARD_ALT, INK, Vector2(38, 36), 14)
		next_b.pressed.connect(func() -> void:
			Sfx.play_ui("click")
			_cycle_rival(cap_idx, 1)
		)
		hb.add_child(next_b)

	return card


func _cycle_rival(r_idx: int, delta: int) -> void:
	var cur_id: String = _rival_ids[r_idx]
	var cur_pos: int = 0
	for i in range(Catalog.RIVALS.size()):
		if str(Catalog.RIVALS[i]["id"]) == cur_id:
			cur_pos = i
			break
	var next_pos: int = posmod(cur_pos + delta, Catalog.RIVALS.size())
	_rival_ids[r_idx] = str(Catalog.RIVALS[next_pos]["id"])
	_refresh()


func _on_launch() -> void:
	Sfx.play_ui("muster")
	var seats: Array[Dictionary] = [
		{"seat": 0, "human": true, "name": "You", "rival_id": "", "skill": -1},
	]
	for s in range(1, _n_players):
		var r: Dictionary = Catalog.get_rival(_rival_ids[s - 1])
		seats.append({
			"seat": s,
			"human": false,
			"name": str(r["first"]),
			"rival_id": str(r["id"]),
			"skill": int(r["skill"]),
		})
	match_requested.emit({
		"n_players": _n_players,
		"seats": seats,
		"seed": 0,
	})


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
	b.add_theme_stylebox_override("normal", _style(bg, 8, 10, 6, bg.darkened(0.28), 2))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.08), 8, 10, 6, bg.darkened(0.2), 2))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.1), 8, 10, 6, bg.darkened(0.35), 2))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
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
