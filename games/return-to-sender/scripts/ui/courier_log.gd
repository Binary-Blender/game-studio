extends HBoxContainer
## The Courier's Log: the pause menu's LOG tab. Every delivery Stamp has taken
## on, from data/deliveries.json (story owns it) and Game.flags:
##
##   {"<id>": {"title": "...", "from": "Corporal Hatch", "to": "Lieutenant Vane",
##             "start_flag": "...", "done_flag": "...", "text": "one line about it"}}
##
## A delivery shows once its start_flag is set ("" or missing: always) and is
## delivered once its done_flag is set (missing: never). Open ones come first,
## then the delivered ones, each kept in file order. The list is on the left
## (up/down to move, the waybill follows focus); the waybill is on the right,
## rubber-stamped DELIVERED when it's done.

const UI := preload("res://scripts/ui/theme.gd")
const PATH := "res://data/deliveries.json"

## Tests and screenshot demos set this to stand in for the file (null: use the file).
static var fixture = null

var rows: Array = []        # one Button per listed delivery, in display order
var entries: Array = []     # the matching entry dictionaries

var _detail: PanelContainer
var _detail_col: VBoxContainer
var _stamp: Stamp


# --- data ------------------------------------------------------------------------------------

## id -> entry, from the fixture, DB (if the lead adds DB.deliveries) or the file.
## Anything malformed is skipped; a missing file is simply an empty log.
static func data() -> Dictionary:
	var raw = fixture
	if raw == null:
		var from_db = DB.get("deliveries")
		if from_db is Dictionary and not from_db.is_empty():
			raw = from_db
		elif FileAccess.file_exists(PATH):
			raw = JSON.parse_string(FileAccess.get_file_as_string(PATH))
	var out := {}
	if raw is Dictionary:
		for id in raw:
			if raw[id] is Dictionary and not str(id).begins_with("_"):
				out[str(id)] = raw[id]
	return out


static func is_started(entry: Dictionary) -> bool:
	return Game.check(str(entry.get("start_flag", "")))


static func is_done(entry: Dictionary) -> bool:
	var flag := str(entry.get("done_flag", ""))
	return flag != "" and Game.check(flag)


## The deliveries to list: open ones first, then delivered, each in file order.
## Each is the file's entry plus "id", "number" (its place in the file, from 1)
## and "done".
static func listed(source = null) -> Array:
	var all: Dictionary = source if source is Dictionary else data()
	var open := []
	var done := []
	var number := 0
	for id in all:
		number += 1
		var entry: Dictionary = all[id].duplicate()
		entry["id"] = id
		entry["number"] = number
		entry["done"] = is_done(entry)
		if entry.done:
			done.append(entry)
		elif is_started(entry):
			open.append(entry)
	return open + done


## Key items in the satchel (items.json "key": true): what Stamp is carrying.
static func carried() -> Array:
	var out := []
	for id in Game.items:
		var info = DB.items.get(id, {})
		if info is Dictionary and info.get("key", false) and Game.count(id) > 0:
			out.append(str(id))
	return out


## A stand-in log for tests and screenshots until story's file lands.
static func demo_data() -> Dictionary:
	return {
		"the_parcel": {"title": "The Parcel", "from": "Unknown sender", "to": "Return address: Vault Twelve",
			"start_flag": "", "done_flag": "",
			"text": "A parcel with no stamp and a return address nobody's heard of. Stamp means to deliver it."},
		"sealed_orders": {"title": "Sealed Orders", "from": "Corporal Hatch", "to": "Lieutenant Vane",
			"start_flag": "demo_orders_given", "done_flag": "",
			"text": "Orders for the Other Line, sealed with wax and old tape. Hatch won't say what they say."},
		"white_flag": {"title": "A White Flag", "from": "Lieutenant Vane", "to": "Corporal Hatch",
			"start_flag": "demo_flag_given", "done_flag": "",
			"text": "A pillowcase on a broom handle, folded very carefully. Vane asked that it not be waved yet."},
		"bushels_letter": {"title": "Bushel's Apple Count", "from": "Bushel", "to": "Both Lines",
			"start_flag": "demo_count_given", "done_flag": "demo_count_done",
			"text": "Thirty-eight years of apple counts, one sheet per year, for anyone who will read them."},
		"mops_note": {"title": "A Note for the Night Shift", "from": "Mop", "to": "Coin",
			"start_flag": "demo_note_given", "done_flag": "demo_note_done",
			"text": "\"The floor is wet. It is always wet. Thank you for the coins.\""},
		"not_yet": {"title": "Not Started", "from": "Nobody", "to": "Nobody",
			"start_flag": "demo_never_set", "done_flag": "", "text": "Never listed."},
	}


## The demo log's flags: two open, two delivered (the parcel is always open).
static func seed_demo_flags() -> void:
	for flag in ["demo_orders_given", "demo_flag_given", "demo_count_given", "demo_count_done",
			"demo_note_given", "demo_note_done"]:
		Game.flags[flag] = true


# --- building --------------------------------------------------------------------------------

func _ready() -> void:
	add_theme_constant_override("separation", 26)
	entries = listed()
	var left := VBoxContainer.new()
	left.add_theme_constant_override("separation", 10)
	left.custom_minimum_size.x = 470
	add_child(left)
	left.add_child(UI.label("COURIER'S LOG", 26, UI.RUST, true))
	var open_count := entries.filter(func(e): return not e.done).size()
	left.add_child(UI.label("%d open     %d delivered" % [open_count, entries.size() - open_count], 15, UI.INK_SOFT, true))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	left.add_child(scroll)
	var list := VBoxContainer.new()
	list.add_theme_constant_override("separation", 8)
	list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(list)
	if entries.is_empty():
		var none := UI.label("Nothing in the log yet. Every delivery Stamp takes on is written down here.", 18, UI.INK_SOFT)
		none.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		none.custom_minimum_size.x = 440   # an autowrapped label needs a width, or it stands one letter wide
		list.add_child(none)
	for entry in entries:
		var b := _row(entry)
		list.add_child(b)
		rows.append(b)
	var carrying := carried()
	if not carrying.is_empty():
		var names := PackedStringArray()
		for id in carrying:
			names.append(UI.name_of(id))
		var bag := UI.label("IN THE SATCHEL:  " + ", ".join(names), 15, UI.POSTAL, true)
		bag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		bag.custom_minimum_size.x = 440
		left.add_child(bag)

	_detail = PanelContainer.new()
	_detail.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_detail.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	_detail.add_theme_stylebox_override("panel", UI.card(UI.PAPER_LIGHT, UI.INK, 6, 22))
	_detail_col = VBoxContainer.new()
	_detail_col.add_theme_constant_override("separation", 10)
	_detail.add_child(_detail_col)
	_stamp = Stamp.new()
	_stamp.font_size = roundi(40 * UI.text_scale())
	_stamp.angle = -11.0
	_stamp.corner = Vector2(1.0, 1.0)
	_stamp.inset = Vector2(6, 2)
	_detail.add_child(_stamp)
	var right := VBoxContainer.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	right.add_child(_detail)
	add_child(right)
	show_entry(0)


## One line of the list: an OPEN tag or a small DELIVERED stamp, the title,
## and who it's from and for.
func _row(entry: Dictionary) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, roundi(60 * UI.text_scale()))
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var index := rows.size()
	b.focus_entered.connect(func():
		Audio.sfx("cursor")
		show_entry(index))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.add_theme_constant_override("separation", 12)
	b.add_child(row)
	var col := VBoxContainer.new()
	col.alignment = BoxContainer.ALIGNMENT_CENTER
	col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	col.add_theme_constant_override("separation", 0)
	row.add_child(col)
	var title := UI.label(str(entry.get("title", entry.id)), 19, UI.INK_SOFT if entry.done else UI.INK, true)
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	title.clip_text = true
	col.add_child(title)
	var route := UI.label(_route(entry), 14, UI.INK_SOFT)
	route.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	route.clip_text = true
	col.add_child(route)
	if entry.done:
		var mark := Stamp.new()
		mark.font_size = roundi(13 * UI.text_scale())
		mark.angle = -7.0
		mark.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		mark.custom_minimum_size = mark.needed_size()
		row.add_child(mark)
	else:
		var tag := UI.label(" OPEN ", 13, UI.PAPER, true)
		var box := UI.card(UI.POSTAL, UI.INK, 0, 2, 2)
		box.content_margin_left = 6
		box.content_margin_right = 6
		tag.add_theme_stylebox_override("normal", box)
		tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		row.add_child(tag)
	for child in row.find_children("*", "Control", true, false):
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b


func _route(entry: Dictionary) -> String:
	return "%s  →  %s" % [str(entry.get("from", "?")), str(entry.get("to", "?"))]


## Fill the waybill with entry i (of entries).
func show_entry(i: int) -> void:
	for child in _detail_col.get_children():
		_detail_col.remove_child(child)
		child.queue_free()
	_stamp.visible = false
	if i < 0 or i >= entries.size():
		_detail.visible = not entries.is_empty()
		return
	var entry: Dictionary = entries[i]
	_detail.visible = true
	_detail_col.add_child(UI.label("WAYBILL  No. %04d" % int(entry.number), 14, UI.INK_SOFT, true))
	var title := UI.label(str(entry.get("title", entry.id)).to_upper(), 28, UI.RUST, true)
	title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	title.custom_minimum_size.x = 300
	_detail_col.add_child(title)
	var grid := GridContainer.new()
	grid.columns = 2
	grid.add_theme_constant_override("h_separation", 16)
	grid.add_theme_constant_override("v_separation", 4)
	for pair in [["FROM", entry.get("from", "?")], ["TO", entry.get("to", "?")]]:
		grid.add_child(UI.label(pair[0], 15, UI.INK_SOFT, true))
		var who := UI.label(str(pair[1]), 20, UI.INK, true)
		who.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		who.custom_minimum_size.x = 260
		who.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(who)
	_detail_col.add_child(grid)
	var rule := ColorRect.new()
	rule.color = Color(UI.INK, 0.35)
	rule.custom_minimum_size.y = 2
	_detail_col.add_child(rule)
	var text := UI.label(str(entry.get("text", "")), 18, UI.INK)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size.x = 300
	_detail_col.add_child(text)
	var status := UI.label("Delivered." if entry.done else "In the satchel. Not delivered yet.", 16,
		UI.RUST if entry.done else UI.POSTAL, true)
	_detail_col.add_child(status)
	if entry.done:   # room under the text for the stamp to land
		var room := Control.new()
		room.custom_minimum_size.y = _stamp.needed_size().y * 0.7
		_detail_col.add_child(room)
	_stamp.visible = entry.done
	_stamp.queue_redraw()


## A rubber stamp, inked a little unevenly: DELIVERED in a double box, tilted.
## As a child of a PanelContainer it covers the content and draws at `corner`
## (0..1 of its size) less `inset`; in a box container it sizes to fit itself.
class Stamp extends Control:
	const RUST := Color("9a3f24")
	const PAPER := Color("f6eedb")
	var word := "DELIVERED"
	var font_size := 16
	var angle := -8.0
	var corner := Vector2(0.5, 0.5)
	var inset := Vector2.ZERO
	var color := RUST

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _font() -> Font:
		return preload("res://scripts/ui/theme.gd").bold()

	func _box_size() -> Vector2:
		var text := _font().get_string_size(word, HORIZONTAL_ALIGNMENT_LEFT, -1, font_size)
		return text + Vector2(font_size * 0.9, font_size * 0.5)

	## The space a tilted stamp needs in a container.
	func needed_size() -> Vector2:
		var s := _box_size()
		var a := deg_to_rad(absf(angle))
		return Vector2(s.x * cos(a) + s.y * sin(a), s.x * sin(a) + s.y * cos(a)).ceil()

	func _draw() -> void:
		var box := _box_size()
		var extent := needed_size()
		# corner 0 / 0.5 / 1 on each axis: hug that edge (less inset) or centre.
		var centre := Vector2(
			lerpf(inset.x + extent.x / 2.0, size.x - inset.x - extent.x / 2.0, corner.x),
			lerpf(inset.y + extent.y / 2.0, size.y - inset.y - extent.y / 2.0, corner.y))
		draw_set_transform(centre, deg_to_rad(angle))
		var ink := Color(color, 0.82)
		var rect := Rect2(-box / 2.0, box)
		var line := maxf(2.0, font_size * 0.11)
		draw_rect(rect, ink, false, line)
		draw_rect(rect.grow(-line * 1.9), ink, false, maxf(1.0, line * 0.45))
		var font := _font()
		var ascent := font.get_ascent(font_size)
		var descent := font.get_descent(font_size)
		draw_string(font, Vector2(-box.x / 2.0, (ascent - descent) / 2.0), word, HORIZONTAL_ALIGNMENT_CENTER, box.x, font_size, ink)
		# Where the ink didn't take: a few paper-coloured flecks, the same every time.
		var r := RandomNumberGenerator.new()
		r.seed = hash(word) + font_size
		for i in int(box.x * box.y / 260.0):
			var p := Vector2(r.randf_range(-box.x, box.x) / 2.0, r.randf_range(-box.y, box.y) / 2.0)
			draw_circle(p, r.randf_range(0.6, 1.8) * font_size / 16.0, Color(PAPER, r.randf_range(0.35, 0.8)))
		draw_set_transform(Vector2.ZERO)
