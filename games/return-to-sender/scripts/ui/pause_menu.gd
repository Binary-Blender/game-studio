extends CanvasLayer
## The pause menu: Party, Items, Parts, Chips, Log (the Courier's Log), Save,
## Settings, Quit.
##
##   var menu = load("res://scenes/ui/pause_menu.tscn").instantiate()
##   add_child(menu)                  # pauses the tree itself
##   await menu.closed                # unpaused again by then
##
## Store Game.player_pos before opening it, so a save lands where Stamp stands.
## Keys: Q/E or LB/RB switch tabs, Esc/B backs out, Start closes.

signal closed

const UI := preload("res://scripts/ui/theme.gd")
const SaveMenu := preload("res://scripts/ui/save_menu.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const CourierLog := preload("res://scripts/ui/courier_log.gd")
const TABS := ["PARTY", "ITEMS", "PARTS", "CHIPS", "LOG", "SAVE", "SETTINGS", "QUIT"]
const DEFAULT_SLOTS := ["chassis", "tool", "sensor", "cell"]

var tab_buttons: Array = []
var current_tab := -1

var _root: Control
var _content: PanelContainer
var _info: Label
var _rules: Object
var _armed := false        # ignore the key press that opened us
var _selected_robot := ""


func _ready() -> void:
	layer = 50
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_rules = UI.rules()
	_build()
	select_tab(0)
	tab_buttons[0].grab_focus.call_deferred()
	Audio.sfx("confirm")
	await get_tree().process_frame
	_armed = true


func _build() -> void:
	_root = Control.new()
	_root.theme = UI.build()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = UI.DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 56)
	for side in ["top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 36)
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 0)
	margin.add_child(col)

	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	col.add_child(header)
	var title := UI.label("DEPOT SEVEN POSTAL SERVICE  ·  COURIER LOG", 16, UI.PAPER, true)
	title.add_theme_color_override("font_outline_color", UI.INK)
	title.add_theme_constant_override("outline_size", 6)
	header.add_child(title)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header.add_child(gap)
	_info = UI.label("", 16, UI.PAPER, true)
	_info.add_theme_color_override("font_outline_color", UI.INK)
	_info.add_theme_constant_override("outline_size", 6)
	header.add_child(_info)

	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	var tabs_margin := MarginContainer.new()
	tabs_margin.add_theme_constant_override("margin_top", 12)
	tabs_margin.add_theme_constant_override("margin_left", 14)
	tabs_margin.add_child(tabs)
	col.add_child(tabs_margin)
	for i in TABS.size():
		var tab := UI.button(TABS[i], 17, 104)
		tab.custom_minimum_size.y = 44
		tab.focus_entered.connect(select_tab.bind(i))
		tab.pressed.connect(func(): _focus_content())
		tabs.add_child(UI.tilted(tab, [-2.0, 1.5, -1.0, 2.0, -1.5, 1.0, -2.0, 1.5][i % 8]))
		tab_buttons.append(tab)

	_content = PanelContainer.new()
	_content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_content.add_theme_stylebox_override("panel", UI.card(UI.PAPER, UI.INK, 9, 26))
	col.add_child(_content)

	var hint := UI.label("Q / E  or  LB / RB  tabs      Esc / B  back      Start  close", 14, UI.PAPER)
	hint.add_theme_color_override("font_outline_color", UI.INK)
	hint.add_theme_constant_override("outline_size", 5)
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hint_margin := MarginContainer.new()
	hint_margin.add_theme_constant_override("margin_top", 10)
	hint_margin.add_child(hint)
	col.add_child(hint_margin)
	_update_info()


func select_tab(index: int) -> void:
	if index == current_tab:
		return
	current_tab = index
	for i in tab_buttons.size():
		var tab: Button = tab_buttons[i]
		var selected := i == index
		tab.add_theme_stylebox_override("normal", UI.card(UI.POSTAL if selected else UI.PAPER, UI.INK, 5 if selected else 3, 10))
		tab.add_theme_color_override("font_color", UI.PAPER if selected else UI.INK)
		tab.add_theme_color_override("font_focus_color", UI.PAPER if selected else UI.INK)
		tab.add_theme_color_override("font_hover_color", UI.PAPER if selected else UI.INK)
	for child in _content.get_children():
		child.queue_free()
	var page: Control
	match TABS[index]:
		"PARTY": page = _party_page()
		"ITEMS": page = _items_page()
		"PARTS": page = _parts_page()
		"CHIPS": page = _chips_page()
		"LOG": page = CourierLog.new()
		"SAVE": page = _save_page()
		"SETTINGS": page = _settings_page()
		_: page = _quit_page()
	_content.add_child(page)


func close() -> void:
	get_tree().paused = false
	Audio.sfx("cancel")
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not _armed:
		return
	var pressed_key: bool = event is InputEventKey and event.pressed and not event.echo
	var pressed_pad: bool = event is InputEventJoypadButton and event.pressed
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		var focus := get_viewport().gui_get_focus_owner()
		if focus == null or focus in tab_buttons:
			close()
		else:
			Audio.sfx("cancel")
			tab_buttons[current_tab].grab_focus()
	elif (pressed_key and event.physical_keycode == KEY_Q) or (pressed_pad and event.button_index == JOY_BUTTON_LEFT_SHOULDER):
		get_viewport().set_input_as_handled()
		tab_buttons[posmod(current_tab - 1, TABS.size())].grab_focus()
	elif (pressed_key and event.physical_keycode == KEY_E) or (pressed_pad and event.button_index == JOY_BUTTON_RIGHT_SHOULDER):
		get_viewport().set_input_as_handled()
		tab_buttons[posmod(current_tab + 1, TABS.size())].grab_focus()
	elif pressed_pad and event.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		close()


func _focus_content() -> void:
	var target := _first_focusable(_content)
	if target:
		target.grab_focus()


func _first_focusable(node: Node) -> Control:
	for child in node.get_children():
		if child is Control and child.focus_mode == Control.FOCUS_ALL and child.is_visible_in_tree() \
				and not (child is BaseButton and child.disabled):
			return child
		var found := _first_focusable(child)
		if found:
			return found
	return null


func _update_info() -> void:
	var level := int(Game.progress.get("level", 1))
	var charge = _call("max_charge")
	var parts := PackedStringArray(["LV %d" % level])
	if charge != null:
		parts.append("CHARGE %d/%d" % [Game.charge, int(charge)])
	parts.append("SCRAP %d" % Game.scrap)
	parts.append(UI.format_time(Game.playtime))
	_info.text = "     ".join(parts)


# --- rules (the battle workstream's scripts/battle/rules.gd) ---------------------

func _has(method: String) -> bool:
	return _rules != null and _rules.has_method(method)


func _call(method: String, args := []):
	return _rules.callv(method, args) if _has(method) else null


func _party_ids() -> Array:
	return Game.party if not Game.party.is_empty() else []


func _max_integrity(id: String) -> int:
	var v = _call("max_integrity", [id])
	if v != null:
		return int(v)
	return int(DB.party.get(id, {}).get("base", {}).get("integrity", 0))


# --- pages ----------------------------------------------------------------------------

func _party_page() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 12)
	var row := HBoxContainer.new()
	var ids := _party_ids()
	var compact := ids.size() >= 4
	row.add_theme_constant_override("separation", 14 if compact else 22)
	row.size_flags_vertical = Control.SIZE_EXPAND_FILL
	col.add_child(row)
	if ids.is_empty():
		row.add_child(UI.label("Nobody's on the route yet.", 22, UI.INK_SOFT))
	for i in ids.size():
		row.add_child(UI.tilted(_robot_card(str(ids[i]), compact), [-1.2, 0.9, -0.6, 1.1][i % 4]))
	var foot := PackedStringArray()
	var next = _call("xp_to_next")
	if next != null:
		foot.append("NEXT FIRMWARE UPDATE IN %d XP" % int(next))
	foot.append("SCRAP %d" % Game.scrap)
	if ids.size() > 2:
		foot.append("THE FIRST TWO FIGHT; THE REST WAIT IN RESERVE")
	col.add_child(UI.label("     ".join(foot), 15, UI.INK_SOFT, true))
	return col


## One robot's card. compact: four across (Chapter 3 on), so everything is
## a little smaller and the parts share one wrapped line.
func _robot_card(id: String, compact := false) -> Control:
	var card := PanelContainer.new()
	var width := 242 if compact else 250
	card.custom_minimum_size = Vector2(width, 0)
	card.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	card.add_theme_stylebox_override("panel", UI.card(UI.PAPER_LIGHT, UI.INK, 5, 12 if compact else 14))
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 4 if compact else 6)
	card.add_child(col)
	var data: Dictionary = DB.party.get(id, {})
	col.add_child(_portrait_box(id, data, 112 if compact else 150))
	col.add_child(UI.label(UI.name_of(id).to_upper(), 24 if compact else 26, UI.RUST, true))
	var sub := str(data.get("title", ""))
	if data.has("class"):
		sub += ("  ·  " if sub != "" else "") + str(data["class"])
	if sub != "":
		var sub_label := UI.label(sub, 14 if compact else 15, UI.INK_SOFT)
		sub_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		sub_label.custom_minimum_size.x = width - 30
		sub_label.clip_text = true
		col.add_child(sub_label)
	if data.has("blurb"):
		var blurb := UI.label(str(data.blurb), 13 if not compact else 12, UI.INK_SOFT)
		blurb.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		blurb.custom_minimum_size.x = width - 30
		if compact:
			blurb.max_lines_visible = 2
			blurb.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
		col.add_child(blurb)
	var max_hp := _max_integrity(id)
	var hp := mini(_hp(id), max_hp)
	if max_hp > 0:
		var bar := ProgressBar.new()
		bar.max_value = max_hp
		bar.value = hp
		bar.show_percentage = false
		bar.custom_minimum_size.y = 14 if compact else 18
		col.add_child(UI.label("INTEGRITY  %d / %d" % [hp, max_hp], 15, UI.INK, true))
		col.add_child(bar)
	var grid := GridContainer.new()
	grid.columns = 4 if compact else 2
	grid.add_theme_constant_override("h_separation", 10 if compact else 18)
	grid.add_theme_constant_override("v_separation", 0)
	var base: Dictionary = data.get("base", {})
	for key in base:
		if key == "integrity":
			continue
		var v = _call("stat", [id, key])
		var short: String = {"plating": "PLATE", "heat_cap": "HEAT"}.get(key, str(key).to_upper()) if compact else str(key).replace("_", " ").to_upper()
		grid.add_child(UI.label(short, 14 if compact else 15, UI.INK_SOFT))
		grid.add_child(UI.label(str(v if v != null else base[key]), 14 if compact else 15, UI.INK, true))
	col.add_child(grid)
	col.add_child(_field_row(id))
	var parts: Dictionary = Game.robots.get(id, {}).get("parts", {})
	if compact and not parts.is_empty():
		var bits := PackedStringArray()
		for slot in parts:
			bits.append(UI.name_of(str(parts[slot])))
		var line := UI.label(" · ".join(bits), 13, UI.POSTAL)
		line.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		line.custom_minimum_size.x = width - 30
		col.add_child(line)
	else:
		for slot in parts:
			col.add_child(UI.label("%s: %s" % [str(slot).capitalize(), UI.name_of(str(parts[slot]))], 14, UI.POSTAL))
	return card


## The portrait, or a lettered paper disc in the robot's colour until its art exists.
func _portrait_box(id: String, data: Dictionary, height: int) -> Control:
	var tex := _portrait(id)
	if tex:
		var portrait := TextureRect.new()
		portrait.texture = tex
		portrait.custom_minimum_size = Vector2(0, height)
		portrait.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		portrait.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return portrait
	var holder := CenterContainer.new()
	holder.custom_minimum_size = Vector2(0, height)
	var disc := PanelContainer.new()
	var box := UI.card(Color(str(data.get("color", "#8a7a66"))), UI.INK, 5, 0, 3)
	box.set_corner_radius_all(height)
	disc.add_theme_stylebox_override("panel", box)
	disc.custom_minimum_size = Vector2(height - 16, height - 16)
	var letter := UI.label(UI.name_of(id).left(1).to_upper(), int(height * 0.45), UI.PAPER, true)
	letter.add_theme_color_override("font_outline_color", UI.INK)
	letter.add_theme_constant_override("outline_size", 6)
	letter.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	letter.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	disc.add_child(letter)
	holder.add_child(disc)
	return holder


## "FIELD  [Smash] [Wade]": the abilities that open paths in the world.
func _field_row(id: String) -> Control:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", 6)
	row.add_theme_constant_override("v_separation", 4)
	var abilities := UI.field_abilities(id)
	var caption := UI.label("FIELD", 13, UI.INK_SOFT, true)
	caption.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(caption)
	if abilities.is_empty():
		row.add_child(UI.label("—", 14, UI.INK_SOFT))
	for ability in abilities:
		var tag := UI.label(UI.ability_name(ability).to_upper(), 13, UI.PAPER, true)
		var box := UI.card(UI.POSTAL, UI.INK, 2, 0, 2)
		box.content_margin_left = 7
		box.content_margin_right = 7
		box.content_margin_top = 1
		box.content_margin_bottom = 1
		tag.add_theme_stylebox_override("normal", box)
		tag.tooltip_text = UI.ability_text(ability)
		tag.mouse_filter = Control.MOUSE_FILTER_PASS
		row.add_child(tag)
	return row


func _hp(id: String) -> int:
	var v = _call("current_hp", [id])
	if v != null:
		return int(v)
	var hp := int(Game.robots.get(id, {}).get("integrity", -1))
	return _max_integrity(id) if hp < 0 else hp


## "+1 Power, +2 Plating" from a part's bonus table.
func _bonus_text(part_id: String) -> String:
	var bits := PackedStringArray()
	var bonus: Dictionary = DB.parts.get(part_id, {}).get("bonus", {})
	for key in bonus:
		bits.append("%+d %s" % [int(bonus[key]), str(key).replace("_", " ").capitalize()])
	return ", ".join(bits)


func _portrait(id: String) -> Texture2D:
	var tex := UI.art_texture(id + "_portrait")
	if tex == null:
		tex = UI.art_texture(id, "res://art/%s.svg" % id)
	return tex


func _owned(kind: String) -> Array:
	var out := []
	for id in Game.items:
		var k: String = DB.kind_of(id)
		if k == "":
			k = "chip" if str(id).begins_with("chip_") else "item"
		if k == kind and Game.count(id) > 0:
			out.append(id)
	out.sort()
	return out


## A two-column page: a list of buttons on the left, details on the right.
func _list_page(title: String, note: String) -> Array:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size.x = 420
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	left.add_child(UI.label(title, 26, UI.RUST, true))
	left.add_child(scroll)
	row.add_child(left)
	var right := VBoxContainer.new()
	right.add_theme_constant_override("separation", 12)
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	var status := UI.label(note, 17, UI.INK_SOFT)
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	right.add_child(status)
	return [row, list, right, status]


func _items_page() -> Control:
	var page := _list_page("ITEMS", "" if _has("use_item_field") else "Items can be used here once the battle update lands.")
	var list: VBoxContainer = page[1]
	var right: VBoxContainer = page[2]
	var status: Label = page[3]
	var owned := _owned("item")
	if owned.is_empty():
		list.add_child(UI.label("Your satchel is empty.", 18, UI.INK_SOFT))
	for id in owned:
		var b := UI.button("%s   ×%d" % [UI.name_of(id), Game.count(id)], 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.focus_entered.connect(func(): status.text = UI.describe(id))
		b.pressed.connect(func(): _choose_target(right, id, status))
		list.add_child(b)
	return page[0]


func _choose_target(right: VBoxContainer, item: String, status: Label) -> void:
	for child in right.get_children():
		if child != status:
			child.queue_free()
	if not _has("use_item_field"):
		status.text = "Items can be used here once the battle update lands."
		return
	right.add_child(UI.label("Use %s on:" % UI.name_of(item), 20, UI.INK, true))
	var first: Button = null
	for id in _party_ids():
		var b := UI.button("%s     %d / %d" % [UI.name_of(str(id)).capitalize(), _hp(str(id)), _max_integrity(str(id))], 18, 260)
		b.pressed.connect(func():
			var ok = _call("use_item_field", [item, str(id)])
			if ok:
				Audio.sfx("heal")
				select_tab_refresh()
			else:
				Audio.sfx("cancel")
				status.text = "That won't do anything right now.")
		right.add_child(b)
		if first == null:
			first = b
	if first:
		first.grab_focus.call_deferred()


func select_tab_refresh() -> void:
	var tab := current_tab
	current_tab = -1
	select_tab(tab)
	_update_info()
	_focus_content.call_deferred()


func _parts_page() -> Control:
	var can_equip := _has("equip")
	var page := _list_page("PARTS", "" if can_equip else "Fitting parts arrives with the battle update.")
	var list: VBoxContainer = page[1]
	var right: VBoxContainer = page[2]
	var status: Label = page[3]
	if _selected_robot == "" or not _selected_robot in _party_ids():
		_selected_robot = str(_party_ids()[0]) if not _party_ids().is_empty() else ""
	var robots := HBoxContainer.new()
	robots.add_theme_constant_override("separation", 8)
	list.add_child(robots)
	for id in _party_ids():
		var b := UI.button(UI.name_of(str(id)), 16)
		if str(id) == _selected_robot:
			b.add_theme_stylebox_override("normal", UI.card(UI.POSTAL, UI.INK, 4, 10))
			b.add_theme_color_override("font_color", UI.PAPER)
		b.pressed.connect(func():
			_selected_robot = str(id)
			select_tab_refresh())
		robots.add_child(b)
	if _selected_robot == "":
		return page[0]
	var slots: Array = DB.party.get(_selected_robot, {}).get("slots", DEFAULT_SLOTS)
	var fitted: Dictionary = Game.robots.get(_selected_robot, {}).get("parts", {})
	for slot in slots:
		var current: String = fitted.get(slot, "")
		var fitted_text := "%s  %s" % [UI.name_of(current), _bonus_text(current)] if current != "" else "(empty)"
		var b := UI.button("%s   ·   %s" % [str(slot).to_upper(), fitted_text], 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not can_equip
		b.pressed.connect(func(): _choose_part(right, str(slot), status))
		list.add_child(b)
	var owned := _owned("part")
	if owned.is_empty():
		status.text += ("\n\n" if status.text != "" else "") + "No spare parts. Salvage some on the road."
	return page[0]


func _choose_part(right: VBoxContainer, slot: String, status: Label) -> void:
	for child in right.get_children():
		if child != status:
			child.queue_free()
	right.add_child(UI.label("Fit to %s:" % slot.to_upper(), 20, UI.INK, true))
	var first: Button = null
	for id in _owned("part"):
		if str(DB.parts.get(id, {}).get("slot", slot)) != slot:
			continue
		var b := UI.button("%s   %s" % [UI.name_of(id), _bonus_text(id)], 18, 300)
		b.focus_entered.connect(func(): status.text = UI.describe(id))
		b.pressed.connect(func():
			if not _call("equip", [_selected_robot, slot, id]):
				Audio.sfx("cancel")
				status.text = "%s can't use that." % UI.name_of(_selected_robot).capitalize()
				return
			Audio.sfx("confirm")
			select_tab_refresh())
		right.add_child(b)
		if first == null:
			first = b
	var remove := UI.button("Remove", 18, 260)
	remove.pressed.connect(func():
		_call("unequip", [_selected_robot, slot])
		Audio.sfx("cancel")
		select_tab_refresh())
	right.add_child(remove)
	(first if first else remove).grab_focus.call_deferred()


func _chips_page() -> Control:
	var can_install := _has("install_chip")
	var page := _list_page("CHIPS", "" if can_install else "Installing chips arrives with the battle update.")
	var list: VBoxContainer = page[1]
	var right: VBoxContainer = page[2]
	var status: Label = page[3]
	var used = _call("memory_used")
	var cap = _call("max_memory")
	if used == null:
		used = Game.chips_installed.size()
	if cap == null:
		cap = 3
	var memory := UI.label("MEMORY  %d / %d" % [int(used), int(cap)], 20, UI.INK, true)
	right.add_child(memory)
	right.move_child(memory, 0)
	var bar := ProgressBar.new()
	bar.max_value = maxi(int(cap), 1)
	bar.value = int(used)
	bar.show_percentage = false
	bar.custom_minimum_size = Vector2(0, 22)
	right.add_child(bar)
	right.move_child(bar, 1)
	var owned := _owned("chip")
	if owned.is_empty():
		list.add_child(UI.label("No chips yet. Every enemy carries one.", 18, UI.INK_SOFT))
	for id in owned:
		var on: bool = id in Game.chips_installed
		var cost := int(DB.chips.get(id, {}).get("memory", DB.chips.get(id, {}).get("cost", 1)))
		var b := UI.button("%s  %s   ·   %d MB" % ["[ON] " if on else "[  ]", UI.name_of(id), cost], 18)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		b.disabled = not can_install
		b.focus_entered.connect(func(): status.text = UI.describe(id))
		b.pressed.connect(func():
			if on:
				_call("uninstall_chip", [id])
				Audio.sfx("cancel")
			elif _call("can_install", [id]) == false:
				Audio.sfx("cancel")
				status.text = "Not enough Memory for that chip."
				return
			else:
				_call("install_chip", [id])
				Audio.sfx("chip")
			select_tab_refresh())
		list.add_child(b)
	return page[0]


func _save_page() -> Control:
	var menu: Control = SaveMenu.new()
	menu.mode = "save"
	menu.embedded = true
	menu.handle_cancel = false
	menu.custom_minimum_size = Vector2(0, 460)
	menu.closed.connect(func(): tab_buttons[current_tab].grab_focus())
	return menu


func _settings_page() -> Control:
	var panel: PanelContainer = SettingsPanel.new()
	panel.embedded = true
	panel.handle_cancel = false
	panel.closed.connect(func(): tab_buttons[current_tab].grab_focus())
	return panel


func _quit_page() -> Control:
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 18)
	col.add_child(UI.label("QUIT TO TITLE", 30, UI.RUST, true))
	col.add_child(UI.label("Anything since your last save will be lost.", 20, UI.INK))
	var quit := UI.button("Quit to title", 20, 260)
	quit.pressed.connect(func():
		get_tree().paused = false
		closed.emit()
		queue_free()
		Game.game_over())
	col.add_child(quit)
	var stay := UI.button("Keep going", 20, 260)
	stay.pressed.connect(func(): tab_buttons[current_tab].grab_focus())
	col.add_child(stay)
	return col
