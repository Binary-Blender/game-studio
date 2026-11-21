extends CanvasLayer
## The shop screen: a shopkeeper's greeting, Buy and Sell tabs, prices, how
## many you own, and a cash-register ring when Scrap changes hands.
##
##   var shop = load("res://scenes/ui/shop.tscn").instantiate()
##   shop.shop_id = "customer_service"   # before add_child
##   add_child(shop)                     # pauses the tree itself
##   await shop.closed                   # unpaused again by then
##
## Shops come from data/shops.json: {"<id>": {"name", "greeting", "stock": [ids]}}
## (optional "keeper": a portrait art name). Prices and the trade itself go
## through scripts/battle/rules.gd (buy_price, sell_price, buy, sell) when it has
## them; until then an item's "price" buys and half of it sells.
##
## Plays the "shop" music while open and puts the area's music back after.
## Keys: up/down choose, left/right how many, confirm buys or sells,
## Q/E or LB/RB switch Buy and Sell, Esc/B backs out and leaves.

signal closed

const UI := preload("res://scripts/ui/theme.gd")
const SHOPS_PATH := "res://data/shops.json"
const TABS := ["BUY", "SELL"]
## A purchase this big, or one that spends most of your Scrap, asks first.
const CONFIRM_AT := 60
const MAX_QTY := 99
const NEON_A := Color("4fd1c5")
const NEON_B := Color("e0679a")

const THANKS_BUY := [
	"Thank you for your purchase! Your loyalty has been noted. Permanently.",
	"Wonderful choice! Valued Customer approves. Valued Customer always approves.",
	"Ring-a-ding! Your receipt will be kept on file. Forever.",
	"Another happy customer! Please remain happy.",
	"Excellent! You are now eligible for nothing. Congratulations!",
]
const THANKS_SELL := [
	"We'll take that! We take everything, eventually.",
	"Buy-back complete! It will be lovingly resold to you later.",
	"Scrap for your scraps! Everybody wins. Mostly us!",
]
const HINT := "Up / Down  choose     Left / Right  how many     Enter / A  %s     Q / E  or  LB / RB  buy / sell     Esc / B  leave"
const TOO_POOR := "Oh dear! Your Scrap balance is... sad. Have you tried having more?"

var shop_id := ""
## Set before add_child to use this instead of data/shops.json (tests, demos).
var shop_data := {}
var mode := "buy"
var qty := 1
var tab_buttons: Array = []
var list_buttons: Array = []
var selected := ""

var _rules: Object
var _armed := false
var _confirming := false
var _confirm_time := 0
var _shown_scrap := 0.0
var _root: Control
var _list: VBoxContainer
var _list_title: Label
var _detail: VBoxContainer
var _speech: Label
var _scrap_label: Label
var _scrap_card: Control
var _face: Control
var _stamp_layer: Control
var _hint: Label
var _price_head: Label
var _music_before := ""


func _ready() -> void:
	layer = 55
	process_mode = Node.PROCESS_MODE_ALWAYS
	get_tree().paused = true
	_rules = UI.rules()
	if shop_data.is_empty():
		shop_data = shop_info(shop_id)
	_shown_scrap = Game.scrap
	_build()
	set_mode("buy")
	Audio.sfx("chime")
	_music_before = Audio.current_music()
	Audio.music("shop", 0.8)
	await get_tree().process_frame
	_armed = true


## {"name", "greeting", "stock"} for a shop id from data/shops.json (or DB.shops
## once the lead adds it), with a cheerful default when the id is unknown.
static func shop_info(id: String) -> Dictionary:
	var shops = DB.get("shops")
	if !(shops is Dictionary) or shops.is_empty():
		shops = {}
		if FileAccess.file_exists(SHOPS_PATH):
			var data = JSON.parse_string(FileAccess.get_file_as_string(SHOPS_PATH))
			if data is Dictionary:
				shops = data
	var info: Dictionary = shops.get(id, {}).duplicate()
	if not info.has("name"):
		info["name"] = id.replace("_", " ").capitalize() if id != "" else "Shop"
	if not info.has("greeting"):
		info["greeting"] = "Welcome, Valued Customer! Every exit is temporarily closed for your convenience."
	if !(info.get("stock") is Array):
		info["stock"] = []
	return info


# --- prices and trades (rules.gd when it has them) ------------------------------

func _has(method: String) -> bool:
	return _rules != null and _rules.has_method(method)


func _data(id: String) -> Dictionary:
	for table in [DB.items, DB.parts, DB.chips]:
		if table.has(id) and table[id] is Dictionary:
			return table[id]
	return {}


func buy_price(id: String) -> int:
	if _has("buy_price"):
		return int(_rules.buy_price(id))
	return int(_data(id).get("price", 0))


func sell_price(id: String) -> int:
	if _has("sell_price"):
		return int(_rules.sell_price(id))
	return int(_data(id).get("price", 0)) / 2


## Key items ("key": true, e.g. a delivery being carried) can't be sold.
func is_key(id: String) -> bool:
	return bool(_data(id).get("key", false))


## How many the player could sell: installed chips and key items stay behind.
func sellable_count(id: String) -> int:
	if is_key(id):
		return 0
	var n := Game.count(id)
	if id in Game.chips_installed:
		n -= 1
	return maxi(0, n)


## Buys up to n; returns how many were bought.
func buy(id: String, n := 1) -> int:
	var done := 0
	for i in n:
		var ok := false
		if _has("buy"):
			ok = bool(_rules.buy(id))
		else:
			var price := buy_price(id)
			if price > 0 and Game.scrap >= price:
				Game.add_scrap(-price)
				Game.give(id)
				ok = true
		if not ok:
			break
		done += 1
	return done


## Sells up to n; returns how many were sold.
func sell(id: String, n := 1) -> int:
	var done := 0
	for i in n:
		var ok := false
		if is_key(id):
			break
		if _has("sell"):
			ok = bool(_rules.sell(id))
		else:
			var price := sell_price(id)
			if price > 0 and sellable_count(id) > 0 and Game.take(id):
				Game.add_scrap(price)
				ok = true
		if not ok:
			break
		done += 1
	return done


## The ids listed on the current tab (selling hides key items: deliveries aren't for sale).
func listed() -> Array:
	if mode == "buy":
		return shop_data.get("stock", []).filter(func(id): return not _data(str(id)).is_empty())
	var out := []
	for id in Game.items:
		if Game.count(id) > 0 and not _data(id).is_empty() and not is_key(id):
			out.append(id)
	out.sort_custom(func(a, b): return [_kind_order(a), UI.name_of(a)] < [_kind_order(b), UI.name_of(b)])
	return out


func _kind_order(id: String) -> int:
	return ["item", "part", "chip"].find(DB.kind_of(id))


# --- building -------------------------------------------------------------------------

func _build() -> void:
	_root = Control.new()
	_root.theme = UI.build()
	_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_root)
	var dim := ColorRect.new()
	dim.color = Color(0.05, 0.06, 0.08, 0.78)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_root.add_child(dim)
	# Two dead neon tubes along the top: the mall's own light, mostly off.
	for i in 2:
		var tube := ColorRect.new()
		tube.color = Color(NEON_A if i == 0 else NEON_B, 0.5)
		tube.position = Vector2(0, 8 + i * 10)
		tube.size = Vector2(1280, 3)
		tube.anchor_right = 1.0
		tube.offset_right = 0
		tube.mouse_filter = Control.MOUSE_FILTER_IGNORE
		_root.add_child(tube)
		var flicker := tube.create_tween().set_loops()
		flicker.tween_property(tube, "modulate:a", 0.35, 0.08).set_delay(1.7 + i * 1.3)
		flicker.tween_property(tube, "modulate:a", 1.0, 0.05)
		flicker.tween_property(tube, "modulate:a", 0.5, 0.06)
		flicker.tween_property(tube, "modulate:a", 1.0, 0.1)

	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left", "right"]:
		margin.add_theme_constant_override("margin_" + side, 52)
	margin.add_theme_constant_override("margin_top", 30)
	margin.add_theme_constant_override("margin_bottom", 22)
	_root.add_child(margin)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", 6)
	margin.add_child(col)

	# Shopkeeper and wallet.
	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 26)
	col.add_child(top)
	var keeper := PanelContainer.new()
	keeper.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	keeper.add_theme_stylebox_override("panel", UI.card(UI.PAPER, UI.INK, 7, 14))
	top.add_child(UI.tilted(keeper, -0.8))
	var keeper_row := HBoxContainer.new()
	keeper_row.add_theme_constant_override("separation", 16)
	keeper.add_child(keeper_row)
	_face = _keeper_face()
	keeper_row.add_child(_face)
	var talk := VBoxContainer.new()
	talk.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	talk.alignment = BoxContainer.ALIGNMENT_CENTER
	talk.add_theme_constant_override("separation", 4)
	keeper_row.add_child(talk)
	talk.add_child(UI.label(str(shop_data.get("name", "Shop")).to_upper(), 26, UI.RUST, true))
	_speech = UI.label(str(shop_data.get("greeting", "")), 18, UI.INK)
	_speech.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_speech.custom_minimum_size = Vector2(560, 50)
	talk.add_child(_speech)

	var wallet := PanelContainer.new()
	wallet.custom_minimum_size = Vector2(200, 0)
	wallet.add_theme_stylebox_override("panel", UI.card(UI.BRASS, UI.INK, 7, 14))
	_scrap_card = UI.tilted(wallet, 1.6)
	top.add_child(_scrap_card)
	var wallet_col := VBoxContainer.new()
	wallet_col.alignment = BoxContainer.ALIGNMENT_CENTER
	wallet_col.add_theme_constant_override("separation", -4)
	wallet.add_child(wallet_col)
	var wallet_title := UI.label("YOUR SCRAP", 15, UI.INK, true)
	wallet_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wallet_col.add_child(wallet_title)
	_scrap_label = UI.label(str(Game.scrap), 46, UI.INK, true)
	_scrap_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	wallet_col.add_child(_scrap_label)

	# Tabs.
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 10)
	var tabs_margin := MarginContainer.new()
	tabs_margin.add_theme_constant_override("margin_top", 10)
	tabs_margin.add_theme_constant_override("margin_left", 14)
	tabs_margin.add_theme_constant_override("margin_right", 14)
	tabs_margin.add_child(tabs)
	col.add_child(tabs_margin)
	for i in TABS.size():
		var tab := UI.button(TABS[i], 19, 130)
		tab.custom_minimum_size.y = 44
		tab.focus_mode = Control.FOCUS_NONE   # Q/E switch; focus stays in the list
		tab.pressed.connect(set_mode.bind(TABS[i].to_lower()))
		tabs.add_child(UI.tilted(tab, [-2.0, 1.5][i]))
		tab_buttons.append(tab)
	var gap := Control.new()
	gap.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tabs.add_child(gap)
	var leave := UI.button("LEAVE", 19, 130)
	leave.custom_minimum_size.y = 44
	leave.focus_mode = Control.FOCUS_NONE
	leave.pressed.connect(close)
	tabs.add_child(UI.tilted(leave, 1.2))

	# The counter: list on the left, the tag for the chosen thing on the right.
	var content := PanelContainer.new()
	content.size_flags_vertical = Control.SIZE_EXPAND_FILL
	content.add_theme_stylebox_override("panel", UI.card(UI.PAPER, UI.INK, 9, 22))
	col.add_child(content)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 26)
	content.add_child(row)
	var left := VBoxContainer.new()
	left.custom_minimum_size.x = 560
	left.add_theme_constant_override("separation", 8)
	row.add_child(left)
	var heads := HBoxContainer.new()
	_list_title = UI.label("", 24, UI.RUST, true)
	_list_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	heads.add_child(_list_title)
	for h in [["OWN", 64], ["PRICE", 96]]:
		var head := UI.label(h[0], 14, UI.INK_SOFT, true)
		if h[0] == "PRICE":
			_price_head = head
		head.custom_minimum_size.x = h[1]
		head.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
		head.size_flags_vertical = Control.SIZE_SHRINK_END
		heads.add_child(head)
	var heads_margin := MarginContainer.new()
	heads_margin.add_theme_constant_override("margin_right", 34)
	heads_margin.add_child(heads)
	left.add_child(heads_margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.follow_focus = true
	left.add_child(scroll)
	var list_margin := MarginContainer.new()
	list_margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "top", "bottom"]:
		list_margin.add_theme_constant_override("margin_" + side, 6)
	list_margin.add_theme_constant_override("margin_right", 16)
	scroll.add_child(list_margin)
	_list = VBoxContainer.new()
	_list.add_theme_constant_override("separation", 8)
	list_margin.add_child(_list)

	var right := Control.new()
	right.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(right)
	_detail = VBoxContainer.new()
	_detail.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_detail.add_theme_constant_override("separation", 8)
	right.add_child(_detail)
	_stamp_layer = Control.new()
	_stamp_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	_stamp_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	right.add_child(_stamp_layer)

	_hint = UI.label("", 14, UI.PAPER)
	_hint.add_theme_color_override("font_outline_color", UI.INK)
	_hint.add_theme_constant_override("outline_size", 5)
	_hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	var hint_margin := MarginContainer.new()
	hint_margin.add_theme_constant_override("margin_top", 8)
	hint_margin.add_child(_hint)
	col.add_child(hint_margin)


## The shopkeeper's portrait, or (until the art lands) a kiosk screen face.
func _keeper_face() -> Control:
	var tex := UI.art_texture(str(shop_data.get("keeper", "valued_customer_portrait")))
	if tex == null:
		tex = UI.art_texture("valued_customer")
	if tex:
		var rect := TextureRect.new()
		rect.texture = tex
		rect.custom_minimum_size = Vector2(108, 100)
		rect.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		rect.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
		return rect
	var face := ScreenFace.new()
	face.custom_minimum_size = Vector2(108, 100)
	return face


## A kiosk screen with a smile. mood: "smile", "happy" (^ ^ eyes), "sorry".
class ScreenFace extends Control:
	var mood := "smile":
		set(v):
			mood = v
			queue_redraw()
	var _blink := 0.0
	var _t := 0.0

	func _ready() -> void:
		process_mode = Node.PROCESS_MODE_ALWAYS

	func _process(delta: float) -> void:
		_t += delta
		var blinking := fmod(_t, 3.4) > 3.25
		if blinking != (_blink > 0.0):
			_blink = 1.0 if blinking else 0.0
			queue_redraw()

	func _draw() -> void:
		var r := Rect2(Vector2(6, 4), size - Vector2(12, 14))
		draw_rect(Rect2(r.position + Vector2(5, 6), r.size), Color(0, 0, 0, 0.35))
		draw_rect(r.grow(4), Color("cfc6b4"))
		draw_rect(r.grow(4), Color("201a15"), false, 3.0)
		draw_rect(r, Color("173338"))
		for y in range(int(r.position.y) + 3, int(r.end.y), 4):
			draw_line(Vector2(r.position.x, y), Vector2(r.end.x, y), Color(1, 1, 1, 0.05))
		var glow := Color("7ff0dc")
		var c := r.get_center()
		var ex := r.size.x * 0.2
		var ey := c.y - r.size.y * 0.12
		for side in [-1, 1]:
			var e := Vector2(c.x + side * ex, ey)
			if mood == "happy":
				draw_polyline(PackedVector2Array([e + Vector2(-7, 4), e + Vector2(0, -4), e + Vector2(7, 4)]), glow, 3.0)
			elif _blink > 0.0 or mood == "sorry":
				draw_line(e + Vector2(-7, 0), e + Vector2(7, 0), glow, 3.0)
			else:
				draw_circle(e, 6.0, glow)
		var mouth := PackedVector2Array()
		var down := mood == "sorry"
		for i in 13:
			var a := PI * i / 12.0
			mouth.append(Vector2(c.x - cos(a) * ex * 1.15, c.y + r.size.y * 0.14 + (sin(a) * -10.0 if down else sin(a) * 12.0)))
		draw_polyline(mouth, glow, 3.5)
		draw_rect(Rect2(Vector2(c.x - 12, r.end.y + 4), Vector2(24, 6)), Color("201a15"))


# --- tabs and the list ---------------------------------------------------------------

func set_mode(new_mode: String) -> void:
	if new_mode != mode or list_buttons.is_empty():
		qty = 1
	mode = new_mode
	_confirming = false
	for i in tab_buttons.size():
		var tab: Button = tab_buttons[i]
		var on: bool = TABS[i].to_lower() == mode
		tab.add_theme_stylebox_override("normal", UI.card(UI.POSTAL if on else UI.PAPER, UI.INK, 5 if on else 3, 10))
		for state in ["font_color", "font_hover_color", "font_focus_color"]:
			tab.add_theme_color_override(state, UI.PAPER if on else UI.INK)
	_list_title.text = "ON THE SHELVES" if mode == "buy" else "YOUR BAG"
	_hint.text = HINT % mode
	_price_head.text = "PRICE" if mode == "buy" else "PAYS"
	_rebuild_list("")


func _rebuild_list(keep: String) -> void:
	var index := maxi(0, list_buttons.find(_button_for(keep if keep != "" else selected)))
	for child in _list.get_children():
		child.queue_free()
		_list.remove_child(child)
	list_buttons.clear()
	var ids := listed()
	if ids.is_empty():
		var empty := UI.label("The shelves are bare. How unusual!" if mode == "buy" \
			else "Your bag is empty! Have you considered filling it? We can help!", 18, UI.INK_SOFT)
		empty.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		empty.custom_minimum_size.x = 480
		_list.add_child(empty)
		selected = ""
		_show_detail()
		return
	for id in ids:
		_list.add_child(_row(str(id)))
	var focus_id := keep if keep in ids else str(ids[mini(index, ids.size() - 1)])
	selected = focus_id
	var target := _button_for(focus_id)
	if target:
		_focus_later.call_deferred(target)
	_show_detail()


## Focus once the rebuilt list is laid out, unless it was rebuilt again meanwhile.
func _focus_later(target: Control) -> void:
	if is_instance_valid(target) and target.is_inside_tree():
		target.grab_focus()


func _button_for(id: String) -> Button:
	for b in list_buttons:
		if b.get_meta("id") == id:
			return b
	return null


func _row(id: String) -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(0, 42)
	b.set_meta("id", id)
	b.focus_entered.connect(_on_row_focus.bind(id))
	b.pressed.connect(_on_row_pressed.bind(id))
	b.gui_input.connect(_on_row_input.bind(b))
	var row := HBoxContainer.new()
	row.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	row.offset_left = 14
	row.offset_right = -14
	row.mouse_filter = Control.MOUSE_FILTER_IGNORE
	b.add_child(row)
	var price := buy_price(id) if mode == "buy" else sell_price(id)
	var can := _can_trade(id)
	var tone := UI.INK if can else UI.INK_SOFT
	var tag := UI.label(_kind_tag(id), 12, UI.PAPER, true)
	tag.add_theme_stylebox_override("normal", _tag_box(id))
	tag.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(tag)
	var name_label := UI.label(UI.name_of(id), 19, tone, true)
	name_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	name_label.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	name_label.clip_text = true
	row.add_child(name_label)
	var own := UI.label("×%d" % Game.count(id), 17, UI.INK_SOFT)
	own.custom_minimum_size.x = 64
	own.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(own)
	var cost := UI.label(str(price) if price > 0 else "—", 19, UI.RUST if can else UI.INK_SOFT, true)
	cost.custom_minimum_size.x = 96
	cost.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	row.add_child(cost)
	for child in row.get_children():
		child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	list_buttons.append(b)
	return b


func _kind_tag(id: String) -> String:
	match DB.kind_of(id):
		"part": return " PART "
		"chip": return " CHIP "
	return " ITEM "


func _tag_box(id: String) -> StyleBoxFlat:
	var box := UI.card({"part": UI.RUST, "chip": Color("5a4a7a")}.get(DB.kind_of(id), UI.POSTAL), UI.INK, 0, 2, 2)
	box.content_margin_left = 4
	box.content_margin_right = 4
	return box


## Whether at least one can be bought or sold right now.
func _can_trade(id: String) -> bool:
	if mode == "buy":
		var p := buy_price(id)
		return p > 0 and Game.scrap >= p
	return sell_price(id) > 0 and sellable_count(id) > 0


func max_qty(id: String) -> int:
	if mode == "buy":
		var p := buy_price(id)
		return clampi(Game.scrap / p if p > 0 else 1, 1, MAX_QTY)
	return clampi(sellable_count(id), 1, MAX_QTY)


func _on_row_focus(id: String) -> void:
	if selected != id:
		qty = 1
	selected = id
	_confirming = false
	Audio.sfx("cursor")
	_show_detail()


func _on_row_input(event: InputEvent, b: Button) -> void:
	var step := 0
	if event.is_action_pressed("ui_left", true):
		step = -1
	elif event.is_action_pressed("ui_right", true):
		step = 1
	if step == 0:
		return
	b.accept_event()
	change_qty(step)


func change_qty(step: int) -> void:
	if selected == "":
		return
	var top := max_qty(selected)
	var next := qty + step
	if next < 1:
		next = top        # wrap round: quick to max out
	elif next > top:
		next = 1
	if next != qty:
		qty = next
		Audio.sfx("cursor", 0.05)
		_show_detail()


# --- the tag on the right ------------------------------------------------------------------

func _show_detail() -> void:
	for child in _detail.get_children():
		child.queue_free()
		_detail.remove_child(child)
	if selected == "":
		return
	var id := selected
	var data := _data(id)
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 16)
	_detail.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.add_theme_constant_override("separation", 2)
	head.add_child(titles)
	var name_label := UI.label(UI.name_of(id).to_upper(), 28, UI.RUST, true)
	name_label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	titles.add_child(name_label)
	var kind := DB.kind_of(id)
	var sub: String = {"part": "Part  ·  %s slot" % str(data.get("slot", "")).capitalize(),
		"chip": "Chip  ·  %d MB of Memory" % int(data.get("memory", 1))}.get(kind, "Item")
	titles.add_child(UI.label(sub, 16, UI.INK_SOFT, true))
	head.add_child(UI.tilted(_price_tag(id), 4.0))
	var bonus := _bonus_text(id)
	if bonus != "":
		_detail.add_child(UI.label(bonus, 19, UI.RUST, true))
	var desc := UI.label(UI.describe(id), 18, UI.INK)
	desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	desc.custom_minimum_size.x = 380
	_detail.add_child(desc)
	var own_text := "You own %d" % Game.count(id)
	var fitted := _fitted_count(id)
	if fitted > 0:
		own_text += "  (+%d fitted)" % fitted
	if id in Game.chips_installed:
		own_text += "  (1 installed)"
	_detail.add_child(UI.label(own_text, 16, UI.POSTAL, true))
	var only: Array = data.get("robots", [])
	if not only.is_empty():
		var names := PackedStringArray()
		for r in only:
			names.append(UI.name_of(str(r)).capitalize())
		_detail.add_child(UI.label("Fits %s only" % " and ".join(names), 16, UI.INK_SOFT, true))

	var spacer := Control.new()
	spacer.size_flags_vertical = Control.SIZE_EXPAND_FILL
	_detail.add_child(spacer)
	if _confirming:
		_build_confirm()
		return
	var price := buy_price(id) if mode == "buy" else sell_price(id)
	var problem := _problem(id)
	var qty_row := HBoxContainer.new()
	qty_row.add_theme_constant_override("separation", 10)
	_detail.add_child(qty_row)
	qty_row.add_child(UI.label("HOW MANY", 16, UI.INK_SOFT, true))
	var minus := _mouse_button("<", -1)
	qty_row.add_child(minus)
	var count := UI.label(str(qty), 30, UI.INK, true)
	count.custom_minimum_size.x = 44
	count.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	qty_row.add_child(count)
	qty_row.add_child(_mouse_button(">", 1))
	var total := UI.label("%s  %d SCRAP" % ["TOTAL" if mode == "buy" else "YOU GET", price * qty], 24, UI.INK if problem == "" else UI.INK_SOFT, true)
	_detail.add_child(total)
	var verb := UI.button("%s  %d" % ["BUY" if mode == "buy" else "SELL", qty], 20, 200)
	verb.custom_minimum_size.y = 46
	verb.focus_mode = Control.FOCUS_NONE
	verb.disabled = problem != ""
	verb.pressed.connect(_on_row_pressed.bind(id))
	verb.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	_detail.add_child(UI.tilted(verb, -1.0))
	if problem != "":
		var why := UI.label(problem, 15, UI.RUST)
		why.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
		why.custom_minimum_size.x = 380
		_detail.add_child(why)


## A paper price tag on a string: what one costs (or fetches).
func _price_tag(id: String) -> Control:
	var price := buy_price(id) if mode == "buy" else sell_price(id)
	var tag := TagCard.new()
	tag.custom_minimum_size = Vector2(112, 0)
	var box := UI.card(UI.PAPER_LIGHT, UI.INK, 5, 10, 3)
	box.content_margin_left = 22
	tag.add_theme_stylebox_override("panel", box)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -6)
	tag.add_child(col)
	var big := UI.label(str(price) if price > 0 else "—", 38, UI.RUST, true)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(big)
	var each := UI.label("SCRAP EACH" if mode == "buy" else "PAID EACH", 12, UI.INK_SOFT, true)
	each.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(each)
	return tag


## A card with a punched hole and a bit of string.
class TagCard extends PanelContainer:
	func _draw() -> void:
		var c := Vector2(11, size.y / 2.0)
		draw_line(c, c + Vector2(-16, -size.y * 0.7), Color("201a15"), 2.0, true)
		draw_circle(c, 5.0, Color("8a7a66"))
		draw_arc(c, 5.0, 0, TAU, 16, Color("201a15"), 2.0, true)


## "+1 Power, +2 Plating" from a part's or chip's bonus table.
func _bonus_text(id: String) -> String:
	var bits := PackedStringArray()
	var bonus: Dictionary = _data(id).get("bonus", {})
	for key in bonus:
		bits.append("%+d %s" % [int(bonus[key]), str(key).replace("_", " ").capitalize()])
	return ", ".join(bits)


func _mouse_button(text: String, step: int) -> Button:
	var b := UI.button(text, 20, 40)
	b.focus_mode = Control.FOCUS_NONE
	b.pressed.connect(change_qty.bind(step))
	return b


## Why the selected trade can't happen, or "".
func _problem(id: String) -> String:
	if mode == "buy":
		var p := buy_price(id)
		if p <= 0:
			return "Not for sale. Everything else is, though!"
		if Game.scrap < p * qty:
			return "You need %d more Scrap." % (p * qty - Game.scrap)
		return ""
	if is_key(id):
		return "That's somebody's post. A courier can't sell it."
	if sell_price(id) <= 0:
		return "Valued Customer can't put a price on that. Sentimental value only!"
	if id in Game.chips_installed and sellable_count(id) <= 0:
		return "That chip is installed. Removing it would void your warranty! Uninstall it first."
	return ""


func _fitted_count(id: String) -> int:
	var n := 0
	for robot in Game.robots:
		if id in Game.robots[robot].get("parts", {}).values():
			n += 1
	return n


func _build_confirm() -> void:
	var total := buy_price(selected) * qty
	var what := UI.name_of(selected) if qty == 1 else "%d × %s" % [qty, UI.name_of(selected)]
	var ask := UI.label("%s for %d Scrap?" % [what, total], 20, UI.INK, true)
	ask.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	ask.custom_minimum_size.x = 380
	_detail.add_child(ask)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 14)
	_detail.add_child(row)
	var yes := UI.button("Ring it up", 20, 180)
	yes.custom_minimum_size.y = 46
	yes.pressed.connect(func():
		if Time.get_ticks_msec() - _confirm_time < 250:
			return   # a double-tap shouldn't spend the Scrap
		_confirming = false
		_trade(selected))
	row.add_child(UI.tilted(yes, -1.2))
	var no := UI.button("Not today", 20, 160)
	no.custom_minimum_size.y = 46
	no.pressed.connect(cancel_confirm)
	row.add_child(UI.tilted(no, 1.0))
	yes.focus_neighbor_right = no.get_path()
	no.focus_neighbor_left = yes.get_path()
	_focus_later.call_deferred(yes)


func cancel_confirm() -> void:
	_confirming = false
	Audio.sfx("cancel")
	_show_detail()
	var b := _button_for(selected)
	if b:
		b.grab_focus()


# --- trading ------------------------------------------------------------------------------

func _on_row_pressed(id: String) -> void:
	selected = id
	var problem := _problem(id)
	if problem != "":
		Audio.sfx("cancel")
		say(TOO_POOR if mode == "buy" and buy_price(id) > 0 else problem, "sorry")
		_shake(_scrap_card if mode == "buy" else _detail)
		_show_detail()
		return
	var total := buy_price(id) * qty
	if mode == "buy" and (total >= CONFIRM_AT or total * 4 > Game.scrap * 3):
		_confirming = true
		_confirm_time = Time.get_ticks_msec()
		Audio.sfx("confirm")
		say("Big spender! Shall I ring it up? No refunds, no regrets, no exits!", "happy")
		_show_detail()
		return
	_trade(id)


func _trade(id: String) -> void:
	var before := Game.scrap
	var done := buy(id, qty) if mode == "buy" else sell(id, qty)
	if done <= 0:
		Audio.sfx("cancel")
		say(TOO_POOR if mode == "buy" else "Valued Customer cannot accept that. Policy!", "sorry")
		_rebuild_list(id)
		return
	Audio.sfx("register")
	for i in mini(done, 4):
		_coin_later(0.12 + i * 0.09)
	var lines: Array = THANKS_BUY if mode == "buy" else THANKS_SELL
	say(lines[randi() % lines.size()], "happy")
	_roll_scrap(before, Game.scrap)
	_stamp("SOLD!" if mode == "buy" else "THANK YOU!", "%s  ×%d" % [UI.name_of(id), done])
	qty = 1
	_rebuild_list(id)


func _coin_later(delay: float) -> void:
	await get_tree().create_timer(delay, true).timeout
	Audio.sfx("coin", 0.08)


## The shopkeeper says something. mood: "smile", "happy", "sorry".
func say(text: String, mood := "smile") -> void:
	_speech.text = text
	if _face is ScreenFace:
		(_face as ScreenFace).mood = mood
	var t := _face.create_tween()
	_face.pivot_offset = _face.size / 2.0
	t.tween_property(_face, "scale", Vector2(1.08, 1.08), 0.07)
	t.tween_property(_face, "scale", Vector2.ONE, 0.18).set_trans(Tween.TRANS_BACK)
	if mood != "smile":
		t.tween_interval(1.6)
		t.tween_callback(_calm_face)


func _calm_face() -> void:
	if _face is ScreenFace:
		(_face as ScreenFace).mood = "smile"


func _roll_scrap(from: int, to: int) -> void:
	var t := _scrap_label.create_tween()
	t.tween_method(func(v: float): _scrap_label.text = str(roundi(v)), float(from), float(to), 0.5).set_trans(Tween.TRANS_QUAD)
	var flash := UI.RUST if to < from else Color("2f7a4a")
	_scrap_label.add_theme_color_override("font_color", flash)
	t.tween_callback(func(): _scrap_label.add_theme_color_override("font_color", UI.INK))
	var delta := UI.label("%+d" % (to - from), 24, flash, true)
	delta.add_theme_color_override("font_outline_color", UI.PAPER)
	delta.add_theme_constant_override("outline_size", 6)
	_root.add_child(delta)
	var at := _scrap_card.get_global_rect()
	delta.position = Vector2(at.position.x - 10, at.end.y - 24)
	var d := delta.create_tween().set_parallel()
	d.tween_property(delta, "position:y", delta.position.y + 34, 0.9).set_trans(Tween.TRANS_SINE)
	d.tween_property(delta, "modulate:a", 0.0, 0.9).set_delay(0.3)
	d.chain().tween_callback(delta.queue_free)


## A rubber stamp thumped onto the counter.
func _stamp(word: String, line: String) -> void:
	for child in _stamp_layer.get_children():
		child.queue_free()
	var box := PanelContainer.new()
	var style := UI.card(Color(UI.PAPER_LIGHT, 0.92), UI.RUST, 0, 12, 5)
	box.add_theme_stylebox_override("panel", style)
	var col := VBoxContainer.new()
	col.add_theme_constant_override("separation", -4)
	box.add_child(col)
	var big := UI.label(word, 44, UI.RUST, true)
	big.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(big)
	var small := UI.label(line.to_upper(), 15, UI.RUST, true)
	small.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	col.add_child(small)
	_stamp_layer.add_child(box)
	box.reset_size()
	box.position = Vector2(_stamp_layer.size.x - box.size.x - 20, 150)
	box.pivot_offset = box.size / 2.0
	box.rotation_degrees = -9.0
	box.scale = Vector2(1.9, 1.9)
	box.modulate.a = 0.0
	var t := box.create_tween()
	t.tween_property(box, "scale", Vector2.ONE, 0.14).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_IN)
	t.parallel().tween_property(box, "modulate:a", 1.0, 0.1)
	t.tween_property(box, "scale", Vector2(1.04, 1.04), 0.05)
	t.tween_property(box, "scale", Vector2.ONE, 0.08)
	t.tween_interval(1.1)
	t.tween_property(box, "modulate:a", 0.0, 0.4)
	t.tween_callback(box.queue_free)


func _shake(c: Control) -> void:
	var start := c.position
	var t := c.create_tween()
	for x in [8.0, -7.0, 5.0, -3.0, 0.0]:
		t.tween_property(c, "position:x", start.x + x, 0.04)


# --- input and leaving ---------------------------------------------------------------------

func close() -> void:
	if not is_inside_tree():
		return
	get_tree().paused = false
	Audio.sfx("cancel")
	if Audio.current_music() == "shop":
		Audio.music(_music_before if _music_before != "" else "none", 0.8)
	closed.emit()
	queue_free()


func _unhandled_input(event: InputEvent) -> void:
	if not _armed:
		return
	var pressed_key: bool = event is InputEventKey and event.pressed and not event.echo
	var pressed_pad: bool = event is InputEventJoypadButton and event.pressed
	if event.is_action_pressed("ui_cancel"):
		get_viewport().set_input_as_handled()
		if _confirming:
			cancel_confirm()
		else:
			close()
	elif (pressed_key and event.physical_keycode in [KEY_Q, KEY_E]) \
			or (pressed_pad and event.button_index in [JOY_BUTTON_LEFT_SHOULDER, JOY_BUTTON_RIGHT_SHOULDER]):
		get_viewport().set_input_as_handled()
		Audio.sfx("cursor")
		set_mode("sell" if mode == "buy" else "buy")
	elif pressed_pad and event.button_index == JOY_BUTTON_START:
		get_viewport().set_input_as_handled()
		close()
