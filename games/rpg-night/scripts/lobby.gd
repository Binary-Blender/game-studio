extends Control
## RPG Night — Full-screen Game Master, Rulebook & Class Selection Lobby.

signal session_selected(module_id: String, class_idx: int)
signal quit_requested

const RpgCatalog := preload("res://scripts/catalog.gd")
const SpriteCache := preload("res://scripts/sprite_cache.gd")

const BG_DARK := Color(0.11, 0.09, 0.08)
const WOOD := Color(0.18, 0.13, 0.10)
const PAPER := Color(0.97, 0.93, 0.85)
const PAPER_2 := Color(0.93, 0.87, 0.75)
const BORDER := Color(0.76, 0.66, 0.50)
const INK := Color(0.22, 0.16, 0.12)
const INK_SOFT := Color(0.45, 0.36, 0.28)
const ACCENT := Color(0.82, 0.42, 0.18)
const TEAL := Color(0.18, 0.50, 0.44)
const GOLD := Color(0.94, 0.74, 0.24)

var _selected_mod_id: String = "bramble_and_bone"
var _selected_class_idx: int = 0
var _mod_row: HBoxContainer
var _class_row: HBoxContainer
var _info_lbl: Label
var _start_btn: Button


func _ready() -> void:
	set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	mouse_filter = Control.MOUSE_FILTER_STOP
	_build_ui()
	_refresh()


func select_module(module_id: String, class_idx: int = 0) -> void:
	_selected_mod_id = module_id
	_selected_class_idx = class_idx
	_refresh()


func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.color = BG_DARK
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 24)
	margin.add_theme_constant_override("margin_right", 24)
	margin.add_theme_constant_override("margin_top", 18)
	margin.add_theme_constant_override("margin_bottom", 18)
	add_child(margin)

	var root := VBoxContainer.new()
	root.add_theme_constant_override("separation", 14)
	margin.add_child(root)

	# Header
	var hdr := PanelContainer.new()
	hdr.add_theme_stylebox_override("panel", _style(WOOD, 12, 18, 12, GOLD.darkened(0.25)))
	root.add_child(hdr)
	var hhb := HBoxContainer.new()
	hhb.add_theme_constant_override("separation", 12)
	hdr.add_child(hhb)

	var tvb := VBoxContainer.new()
	tvb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tvb.add_theme_constant_override("separation", 2)
	hhb.add_child(tvb)
	tvb.add_child(_lbl("THIRD SHELF GAMES — RPG NIGHT", 26, PAPER))
	tvb.add_child(_lbl("Three tabletop rulebooks, three Game Masters, one shared turn-based roguelike engine.", 13, Color(0.84, 0.78, 0.68)))

	var fs_btn := _btn("Fullscreen", Color(0.28, 0.22, 0.18), PAPER, Vector2(118, 38), 13)
	fs_btn.set_meta("shortcut", "toggle_fullscreen")
	fs_btn.pressed.connect(func() -> void:
		Sfx.play_ui("click")
		Settings.toggle_fullscreen()
	)
	hhb.add_child(fs_btn)

	var quit_btn := _btn("Quit Game", Color(0.48, 0.20, 0.20), PAPER, Vector2(118, 38), 13)
	quit_btn.set_meta("shortcut", "back")
	quit_btn.pressed.connect(func() -> void:
		Sfx.play_ui("cancel")
		quit_requested.emit()
	)
	hhb.add_child(quit_btn)

	# Main parchment sheet
	var card := PanelContainer.new()
	card.size_flags_vertical = Control.SIZE_EXPAND_FILL
	card.add_theme_stylebox_override("panel", _style(PAPER, 14, 22, 18, BORDER))
	root.add_child(card)

	var vb := VBoxContainer.new()
	vb.add_theme_constant_override("separation", 12)
	card.add_child(vb)

	vb.add_child(_lbl("1. Choose a Game Master & Rulebook", 17, INK))

	_mod_row = HBoxContainer.new()
	_mod_row.add_theme_constant_override("separation", 14)
	vb.add_child(_mod_row)

	var info_panel := PanelContainer.new()
	info_panel.add_theme_stylebox_override("panel", _style(PAPER_2, 8, 12, 8, BORDER))
	vb.add_child(info_panel)
	_info_lbl = _lbl("", 13, INK)
	_info_lbl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	info_panel.add_child(_info_lbl)

	vb.add_child(_lbl("2. Choose Your Character Class", 17, INK))

	_class_row = HBoxContainer.new()
	_class_row.add_theme_constant_override("separation", 14)
	_class_row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	vb.add_child(_class_row)

	# Footer launch row
	var frow := HBoxContainer.new()
	frow.add_theme_constant_override("separation", 12)
	vb.add_child(frow)
	var hint := _lbl("Controls: Click map or WASD/Arrows to move & attack  •  [1]/[2] Class Skills  •  [3] Potion  •  [Space] Search Traps", 12, INK_SOFT)
	hint.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	hint.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	frow.add_child(hint)

	_start_btn = _btn("Roll Initiative & Start Session  →", TEAL, Color.WHITE, Vector2(310, 48), 16)
	_start_btn.name = "StartSessionButton"
	_start_btn.pressed.connect(func() -> void:
		Sfx.play_ui("confirm")
		session_selected.emit(_selected_mod_id, _selected_class_idx)
	)
	frow.add_child(_start_btn)


func _refresh() -> void:
	while _mod_row.get_child_count() > 0:
		var ch := _mod_row.get_child(0)
		_mod_row.remove_child(ch)
		ch.queue_free()
	while _class_row.get_child_count() > 0:
		var ch := _class_row.get_child(0)
		_class_row.remove_child(ch)
		ch.queue_free()

	var active_mod: Dictionary = RpgCatalog.get_module(_selected_mod_id)

	# 1. Rulebook + GM cards
	for mod in RpgCatalog.all_modules():
		var mid := str(mod["id"])
		var is_sel := (mid == _selected_mod_id)
		var gm: Dictionary = RpgCatalog.get_npc(str(mod["gm_id"]))
		var rec: Dictionary = Progress.get_record(mid)
		var scol: Color = mod["status_color"] as Color

		var card_btn := Button.new()
		card_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		card_btn.custom_minimum_size = Vector2(320, 198)
		var bg := Color(1.0, 0.98, 0.91) if is_sel else PAPER_2
		var bcol := TEAL if is_sel else BORDER
		card_btn.add_theme_stylebox_override("normal", _style(bg, 12, 12, 10, bcol, 3 if is_sel else 2))
		card_btn.add_theme_stylebox_override("hover", _style(Color(1.0, 0.99, 0.94), 12, 12, 10, ACCENT, 3))
		var cap_mid := mid
		card_btn.pressed.connect(func() -> void:
			_selected_mod_id = cap_mid
			_selected_class_idx = 0
			Sfx.play_ui("click")
			_refresh()
		)

		var cvb := VBoxContainer.new()
		cvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cvb.offset_left = 14
		cvb.offset_right = -14
		cvb.offset_top = 12
		cvb.offset_bottom = -12
		cvb.add_theme_constant_override("separation", 6)
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		card_btn.add_child(cvb)

		var top_r := HBoxContainer.new()
		top_r.add_theme_constant_override("separation", 6)
		top_r.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(top_r)
		var t_lbl := _lbl(str(mod["title"]), 16, INK)
		t_lbl.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		t_lbl.clip_text = true
		t_lbl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_r.add_child(t_lbl)
		var pill := PanelContainer.new()
		pill.add_theme_stylebox_override("panel", _style(scol, 7, 7, 2, scol.darkened(0.25), 1))
		pill.mouse_filter = Control.MOUSE_FILTER_IGNORE
		var pl := _lbl(str(mod["print_status"]), 10, Color.WHITE)
		pl.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pill.add_child(pl)
		top_r.add_child(pill)

		var pub := _lbl("%s (%s)  •  %s" % [str(mod["publisher"]), str(mod["year"]), str(mod["module_name"])], 12, INK_SOFT)
		pub.clip_text = true
		pub.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(pub)

		var gmrow := HBoxContainer.new()
		gmrow.add_theme_constant_override("separation", 10)
		gmrow.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(gmrow)
		var pbox := PanelContainer.new()
		pbox.custom_minimum_size = Vector2(64, 78)
		pbox.add_theme_stylebox_override("panel", _style(PAPER, 8, 2, 2, bcol, 2))
		pbox.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gmrow.add_child(pbox)
		var tr := TextureRect.new()
		var ppath := str(gm.get("portrait", ""))
		if ppath != "" and ResourceLoader.exists(ppath):
			tr.texture = load(ppath) as Texture2D
		tr.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		tr.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		tr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pbox.add_child(tr)

		var gm_vb := VBoxContainer.new()
		gm_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gm_vb.add_theme_constant_override("separation", 3)
		gm_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gmrow.add_child(gm_vb)
		var gmn := _lbl("GM: %s" % str(gm["name"]), 14, TEAL if is_sel else INK)
		gmn.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gm_vb.add_child(gmn)
		var gms := _lbl(str(mod["gm_style"]), 12, INK_SOFT)
		gms.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		gms.mouse_filter = Control.MOUSE_FILTER_IGNORE
		gm_vb.add_child(gms)

		var sys_l := _lbl("Dice: %s  •  Clock: %s  •  %d Floors" % [
			str(mod["dice_system"]).to_upper(), str(mod["clock_label"]), int(mod["floors"])
		], 12, INK)
		sys_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(sys_l)

		var clears := int(rec.get("clears", 0))
		var best_g := int(rec.get("best_gold", 0))
		var pal: Dictionary = mod["palette"] as Dictionary
		var rec_l := _lbl("Clears: %d   •   Best %s: %d %s" % [
			clears, str(pal["loot_name"]), best_g, str(pal["loot_unit"])
		], 12, ACCENT if clears > 0 else INK_SOFT)
		rec_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(rec_l)

		_mod_row.add_child(card_btn)

	# Selected module summary line
	var party_names: Array[String] = []
	for p_v in (active_mod["party"] as Array):
		var p: Dictionary = p_v
		var npc: Dictionary = RpgCatalog.get_npc(str(p["npc_id"]))
		party_names.append("%s as %s" % [str(npc["first"]), str(p["char_name"])])
	_info_lbl.text = "Module: %s  •  Rules: %s  •  Table Party: %s" % [
		str(active_mod["module_name"]), str(active_mod["dice_label"]), " & ".join(party_names)
	]

	# 2. Character Classes
	var classes: Array = active_mod["classes"]
	for i in range(classes.size()):
		var cls: Dictionary = classes[i]
		var is_sel := (i == _selected_class_idx)
		var ccol: Color = cls["color"] as Color

		var cbtn := Button.new()
		cbtn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cbtn.custom_minimum_size = Vector2(320, 148)
		cbtn.add_theme_stylebox_override("normal", _style(Color(1.0, 0.98, 0.91) if is_sel else PAPER_2, 12, 12, 10, ccol if is_sel else BORDER, 3 if is_sel else 2))
		cbtn.add_theme_stylebox_override("hover", _style(Color(1.0, 0.99, 0.94), 12, 12, 10, ACCENT, 3))
		var idx := i
		cbtn.pressed.connect(func() -> void:
			_selected_class_idx = idx
			Sfx.play_ui("click")
			_refresh()
		)

		var cvb := VBoxContainer.new()
		cvb.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		cvb.offset_left = 14
		cvb.offset_right = -14
		cvb.offset_top = 12
		cvb.offset_bottom = -12
		cvb.add_theme_constant_override("separation", 5)
		cvb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cbtn.add_child(cvb)

		var top_cls := HBoxContainer.new()
		top_cls.add_theme_constant_override("separation", 10)
		top_cls.mouse_filter = Control.MOUSE_FILTER_IGNORE
		cvb.add_child(top_cls)

		var spr_rect := TextureRect.new()
		spr_rect.custom_minimum_size = Vector2(48, 48)
		spr_rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		spr_rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		spr_rect.texture = SpriteCache.hero_tex(_selected_mod_id, str(cls["id"]))
		spr_rect.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_cls.add_child(spr_rect)

		var hdr_vb := VBoxContainer.new()
		hdr_vb.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		hdr_vb.alignment = BoxContainer.ALIGNMENT_CENTER
		hdr_vb.add_theme_constant_override("separation", 2)
		hdr_vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
		top_cls.add_child(hdr_vb)

		var chdr := _lbl("%s%s" % [str(cls["name"]), "  ★" if is_sel else ""], 16, ccol.darkened(0.22))
		chdr.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hdr_vb.add_child(chdr)

		var atk_str := "%d%%" % int(cls["atk"]) if str(active_mod["dice_system"]) == "d100" else "+%d" % int(cls["atk"])
		var stat_l := _lbl("HP %d  •  ATK %s  •  AC %d  •  DMG %d–%d" % [
			int(cls["hp"]), atk_str, int(cls["ac"]), int(cls["dmg_min"]), int(cls["dmg_max"])
		], 12, INK)
		stat_l.mouse_filter = Control.MOUSE_FILTER_IGNORE
		hdr_vb.add_child(stat_l)

		for sk_v in (cls["skills"] as Array):
			var sk: Dictionary = sk_v
			var sl := _lbl("• %s: %s" % [str(sk["name"]), str(sk["desc"])], 12, INK_SOFT)
			sl.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
			sl.mouse_filter = Control.MOUSE_FILTER_IGNORE
			cvb.add_child(sl)

		_class_row.add_child(cbtn)


func _lbl(txt: String, sz: int, col: Color) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", sz)
	l.add_theme_color_override("font_color", col)
	return l


func _btn(txt: String, bg: Color, fg: Color, min_sz: Vector2, sz: int) -> Button:
	var b := Button.new()
	b.text = txt
	b.custom_minimum_size = min_sz
	b.add_theme_font_size_override("font_size", sz)
	b.add_theme_stylebox_override("normal", _style(bg, 10, 12, 6, bg.darkened(0.28), 2))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.08), 10, 12, 6, ACCENT, 2))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.1), 10, 12, 6, bg.darkened(0.35), 2))
	b.add_theme_color_override("font_color", fg)
	b.add_theme_color_override("font_hover_color", fg)
	b.add_theme_color_override("font_pressed_color", fg)
	return b


func _style(bg: Color, r: int, px: int, py: int, bcol: Color = BORDER, bw: int = 2) -> StyleBoxFlat:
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
