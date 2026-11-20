extends Control
## Three save slots: where, who, level, play time, when. In "save" mode a
## filled slot asks for a second press before it's overwritten; in "load" mode
## empty slots are disabled. Emits `closed` on Back or cancel.
##
##   var menu = load("res://scenes/ui/save_menu.tscn").instantiate()
##   menu.mode = "load"; add_child(menu)

signal closed

const UI := preload("res://scripts/ui/theme.gd")
const MONTHS := ["Jan", "Feb", "Mar", "Apr", "May", "Jun", "Jul", "Aug", "Sep", "Oct", "Nov", "Dec"]

@export var mode := "save"
## Inside another menu: no dim and frame of its own, and that menu handles cancel.
var embedded := false
var handle_cancel := true
var slot_buttons: Array = []

var _status: Label
var _confirm_slot := -1


func _ready() -> void:
	theme = UI.build()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 14)
	if embedded:
		col.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(col)
	else:
		var dim := ColorRect.new()
		dim.color = UI.DIM
		dim.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(dim)
		var center := CenterContainer.new()
		center.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		add_child(center)
		var panel := PanelContainer.new()
		panel.custom_minimum_size = Vector2(760, 0)
		panel.add_theme_stylebox_override("panel", UI.card(UI.PAPER, UI.INK, 9, 28))
		center.add_child(UI.tilted(panel, -0.6))
		panel.add_child(col)

	col.add_child(UI.label("SAVE GAME" if mode == "save" else "LOAD GAME", 30, UI.RUST, true))
	for slot in range(1, Game.SAVE_SLOTS + 1):
		var button := Button.new()
		button.custom_minimum_size = Vector2(0, 96)
		button.pressed.connect(_on_slot.bind(slot))
		button.focus_entered.connect(func(): Audio.sfx("cursor"))
		col.add_child(button)
		slot_buttons.append(button)
	_status = UI.label("", 18, UI.INK_SOFT)
	col.add_child(_status)
	var back := UI.button("Back", 20, 160)
	back.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	back.pressed.connect(_close)
	col.add_child(back)
	refresh()
	if not embedded:
		focus_first()


func focus_first() -> void:
	for button in slot_buttons:
		if not button.disabled:
			button.grab_focus.call_deferred()
			return


func refresh() -> void:
	for i in slot_buttons.size():
		var slot := i + 1
		var button: Button = slot_buttons[i]
		for child in button.get_children():
			child.queue_free()
		var lines := slot_lines(slot)
		var row := HBoxContainer.new()
		row.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
		row.offset_left = 18
		row.offset_right = -18
		row.add_theme_constant_override("separation", 22)
		var number := UI.label(str(slot), 44, UI.RUST, true)
		number.size_flags_vertical = SIZE_SHRINK_CENTER
		row.add_child(number)
		var text := VBoxContainer.new()
		text.alignment = BoxContainer.ALIGNMENT_CENTER
		text.size_flags_horizontal = SIZE_EXPAND_FILL
		text.add_child(UI.label(lines[0], 22, UI.INK, true))
		if lines[1] != "":
			text.add_child(UI.label(lines[1], 16, UI.INK_SOFT))
		row.add_child(text)
		for child in [row, number, text] + text.get_children():
			child.mouse_filter = MOUSE_FILTER_IGNORE
		button.add_child(row)
		var empty := not Game.has_save(slot)
		button.disabled = (mode == "load" and empty) or (mode == "save" and Game.area_id == "")
	if mode == "save" and Game.area_id == "":
		_status.text = "Nothing to save yet."


## [headline, details] for a slot, e.g. ["Depot Seven: Yard", "Stamp · Howie   Lv 3   0:25   Nov 20, 14:05"].
func slot_lines(slot: int) -> Array:
	var info: Dictionary = Game.save_info(slot)
	if info.is_empty():
		return ["Empty", ""]
	var area: Dictionary = DB.area(str(info.area_id))
	var where: String = area.get("name", str(info.area_id).replace("_", " ").capitalize())
	var who := PackedStringArray()
	for id in info.party:
		who.append(UI.name_of(str(id)).capitalize())
	var details := "%s     Lv %d     %s     %s" % [" · ".join(who), int(info.level), UI.format_time(float(info.playtime)), _date(int(info.saved_at))]
	return [where, details]


func _date(unix: int) -> String:
	var bias := int(Time.get_time_zone_from_system().get("bias", 0)) * 60
	var d := Time.get_datetime_dict_from_unix_time(unix + bias)
	return "%s %d, %02d:%02d" % [MONTHS[int(d.month) - 1], d.day, d.hour, d.minute]


func _on_slot(slot: int) -> void:
	if mode == "load":
		if not Game.has_save(slot):
			return
		Audio.sfx("confirm")
		get_tree().paused = false
		closed.emit()
		Game.load_game(slot)
		return
	if Game.has_save(slot) and _confirm_slot != slot:
		_confirm_slot = slot
		_status.text = "Slot %d has a save. Press again to overwrite it." % slot
		Audio.sfx("cursor")
		return
	_confirm_slot = -1
	if Game.save_game(slot):
		Audio.sfx("save")
		_status.text = "Saved to slot %d." % slot
	else:
		Audio.sfx("cancel")
		_status.text = "Couldn't write the save file."
	refresh()


func _unhandled_input(event: InputEvent) -> void:
	if handle_cancel and is_visible_in_tree() and event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		_close()


func _close() -> void:
	Audio.sfx("cancel")
	closed.emit()
