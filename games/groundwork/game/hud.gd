extends CanvasLayer
## Everything on the screen while you play: how the levee or the road is coming on at the top, the crew along
## the bottom with the chosen machine's orders above them, the clock's speed, and the camera.

const CHARTS := {"levee": preload("res://game/levee_chart.gd"), "road": preload("res://game/road_chart.gd")}
const Ui := preload("res://game/ui.gd")

signal menu

const ORDERS := {
	"excavator": [["dig", "Dig", "Then click loose dirt or rubble. It keeps digging there and loading trucks until it's gone."], ["wreck", "Pull down", "Then click a building."]],
	"truck": [["tip", "Haul somewhere else", "Then click where it should tip its loads."]],
	"crusher": [["crush", "Crush", "Works beside the excavator, wherever it digs, and turns rubble into gravel."]],
	"dozer": [["wreck", "Knock down", "Then click a building. It shoves the walls out from under it, and leaves the excavator free to dig."], ["push", "Push", "Click where to start, then where to push it. Good for filling a ditch."]],
}
## What the crew is here to build, first in the row.
const GOALS := {
	"levee": {"truck": ["levee", "Haul to the levee", "Load from the excavator and tip behind the gap, over and over."],
		"dozer": ["levee", "Build the levee", "Push whatever is tipped behind the gap up into shape."]},
	"road": {"truck": ["road", "Haul to the road", "Back down the new road and tip where the next load is wanted, over and over."],
		"dozer": ["road", "Build the road", "Spread whatever is tipped on the road, up to level."]},
}

var play
var orders
var said := ""                   # the last thing announced, for tests

var _cards: Array = []
var _order_row: HBoxContainer
var _order_buttons := {}
var _clock: Label
var _sub: Label
var _tip: PanelContainer
var _tip_label: Label
var _guide: PanelContainer
var _guide_label: Label
var _toast: Label
var _toast_t := 0.0
var _speeds := {}
var _rush: Button
var _held := {}                  # camera buttons held down
var _follow: Button


func setup(play_, orders_) -> void:
	play = play_
	orders = orders_
	var root := Ui.fill(Control.new())
	add_child(root)
	_top(root)
	_crew(root)
	_right(root)
	_camera(root)
	_cursor(root)
	orders.chose.connect(func(_i: int) -> void: _show_orders())
	orders.ordered.connect(func(_text: String) -> void: Audio.play("order"))
	_show_orders()
	refresh()


# --- building it ------------------------------------------------------------------------------------

func _top(root: Control) -> void:
	var p := Ui.panel(12)
	p.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	p.grow_horizontal = Control.GROW_DIRECTION_BOTH
	p.offset_top = 14
	root.add_child(p)
	var v := Ui.column(6)
	p.add_child(v)
	var h := Ui.row(14)
	v.add_child(h)
	_clock = Ui.label("", 26)
	_clock.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	h.add_child(_clock)
	_sub = Ui.label("", 20, Ui.SOFT, false)
	h.add_child(_sub)
	var chart = CHARTS[play.site.goal.id].new()
	chart.site = play.site
	v.add_child(chart)
	_toast = Ui.label("", 28)
	_toast.set_anchors_and_offsets_preset(Control.PRESET_CENTER_TOP)
	_toast.grow_horizontal = Control.GROW_DIRECTION_BOTH
	_toast.offset_top = 262
	_toast.add_theme_constant_override("outline_size", 8)
	_toast.add_theme_color_override("font_outline_color", Color(0, 0, 0, 0.75))
	root.add_child(_toast)
	_guide = Ui.panel(12)
	var middle := CenterContainer.new()          # keeps it centred whatever it says
	middle.set_anchors_and_offsets_preset(Control.PRESET_TOP_WIDE)
	middle.offset_top = 178
	middle.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(middle)
	_guide.mouse_filter = Control.MOUSE_FILTER_IGNORE
	middle.add_child(_guide)
	_guide_label = Ui.label("", 24, Ui.ORANGE)
	_guide.add_child(_guide_label)


func _crew(root: Control) -> void:
	var v := Ui.column(8)
	v.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_LEFT)
	v.grow_vertical = Control.GROW_DIRECTION_BEGIN
	v.offset_left = 14
	v.offset_bottom = -14
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(v)
	_order_row = Ui.row(8)
	v.add_child(_order_row)
	var row := Ui.row(8)
	v.add_child(row)
	for i in play.site.machines.size():
		var m = play.site.machines[i]
		var b := Ui.button("", func() -> void: _card(i))
		b.custom_minimum_size = Vector2(232 if play.site.machines.size() < 6 else 206, 78)
		b.tooltip_text = "Choose this machine. Click again to look at it."
		if i < 6:
			b.set_meta("shortcut", "machine_%d" % (i + 1))
		row.add_child(b)
		var c := Ui.fill(Ui.column(0)) as VBoxContainer
		c.offset_left = 14
		c.offset_top = 8
		c.alignment = BoxContainer.ALIGNMENT_BEGIN
		b.add_child(c)
		c.add_child(Ui.label(m.title, 24))
		var state := Ui.label("", 20, Ui.SOFT, false)
		c.add_child(state)
		_cards.append({"button": b, "state": state, "on": false})


func _right(root: Control) -> void:
	var h := Ui.row(8)
	h.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	h.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	h.offset_right = -14
	h.offset_top = 14
	root.add_child(h)
	for k: int in [0, 1, 2]:
		var b := Ui.button(["Pause", "1x", "2x"][k], func() -> void: set_speed(k))
		b.custom_minimum_size = Vector2(90 if k == 0 else 58, 52)
		if k == 0:
			b.set_meta("shortcut", "pause")
			b.tooltip_text = "Stop the clock. You can still give orders. (Space)"
		h.add_child(b)
		_speeds[k] = b
	var m := Ui.button("Menu", func() -> void: menu.emit())
	m.set_meta("shortcut", "back")
	h.add_child(m)
	_rush = Ui.button("Let the river come" if play.site.levee != null else "Send the convoy", _rush_on, 26, true)
	_rush.set_anchors_and_offsets_preset(Control.PRESET_TOP_RIGHT)
	_rush.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	_rush.offset_right = -14
	_rush.offset_top = 76
	_rush.visible = false
	root.add_child(_rush)


func _camera(root: Control) -> void:
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 6)
	g.add_theme_constant_override("v_separation", 6)
	g.set_anchors_and_offsets_preset(Control.PRESET_BOTTOM_RIGHT)
	g.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	g.grow_vertical = Control.GROW_DIRECTION_BEGIN
	g.offset_right = -14
	g.offset_bottom = -14
	root.add_child(g)
	for k: Array in [["turn_left", "↶", "Turn the view (or drag with the right button)"], ["up", "↑", "Move the view (or drag the ground)"], ["turn_right", "↷", "Turn the view (or drag with the right button)"],
			["left", "←", "Move the view (or drag the ground)"], ["follow", "◎", "Follow the chosen machine"], ["right", "→", "Move the view (or drag the ground)"],
			["out", "−", "Further away (or roll the wheel)"], ["down", "↓", "Move the view (or drag the ground)"], ["in", "+", "Closer (or roll the wheel)"]]:
		var name: String = k[0]
		var b := Ui.button(k[1], func() -> void: _camera_once(name))
		b.custom_minimum_size = Vector2(52, 52)
		b.tooltip_text = k[2]
		b.button_down.connect(func() -> void: _held[name] = true)
		b.button_up.connect(func() -> void: _held.erase(name))
		g.add_child(b)
		if name == "follow":
			_follow = b


func _cursor(root: Control) -> void:
	_tip = PanelContainer.new()
	_tip.add_theme_stylebox_override("panel", Ui.box(Color(0.06, 0.06, 0.065, 0.92), 6, 8))
	_tip.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_tip.visible = false
	root.add_child(_tip)
	_tip_label = Ui.label("", 22)
	_tip.add_child(_tip_label)


# --- the chosen machine's orders ---------------------------------------------------------------------

func _card(i: int) -> void:
	if orders.chosen == i:
		play.world.rig.follow = play.world.crew[i]
	orders.choose(i)


func _show_orders() -> void:
	for c in _order_row.get_children():
		c.queue_free()
	_order_buttons.clear()
	var m = orders.machine()
	if m == null:
		return
	var first: Array = [GOALS[play.site.goal.id][m.kind]] if GOALS[play.site.goal.id].has(m.kind) else []
	if m.kind == "truck" and play.site.crusher() != null:
		first.append(["source", "", "Rubble straight from the excavator is quicker, and good for underneath. Gravel from the crusher goes on top."])
	for o: Array in first + ORDERS[m.kind] + [["move", "Drive", "Then click where it should go."], ["stop", "Stop", "Stand by."]]:
		var what: String = o[0]
		var b := Ui.button(o[1], func() -> void: orders.quick(what) if what in ["levee", "road", "crush", "source", "stop"] else orders.arm(what), 24)
		b.tooltip_text = o[2]
		b.custom_minimum_size = Vector2(76, 52)
		_order_buttons[what] = b
		_order_row.add_child(b)


func set_speed(k: int) -> void:
	if k == 0:
		play.running = not play.running
	else:
		play.running = true
		play.set_speed(k)
	refresh()


func _rush_on() -> void:
	play.running = true
	if play.site.levee == null:
		play.site.call_it()
		play.set_speed(1)
	else:
		if not play.site.timed:
			play.site.call_it()
		play.set_speed(8)
	refresh()


# --- the camera pad -------------------------------------------------------------------------------------

func _camera_once(name: String) -> void:
	if name == "follow":
		var rig = play.world.rig
		if rig.follow != null or orders.chosen < 0:
			rig.follow = null
		else:
			rig.follow = play.world.crew[orders.chosen]
			rig.away = minf(rig.away, 30.0)


func _camera_held(dt: float) -> void:
	var rig = play.world.rig
	var step: float = rig.away * dt * 0.9
	for name: String in _held:
		match name:
			"up": rig.move(Vector2(0, -step))
			"down": rig.move(Vector2(0, step))
			"left": rig.move(Vector2(-step, 0))
			"right": rig.move(Vector2(step, 0))
			"in": rig.zoom(1.0 - dt * 1.4)
			"out": rig.zoom(1.0 + dt * 1.4)
			"turn_left": rig.turn(Vector2(-dt * 1.3, 0))
			"turn_right": rig.turn(Vector2(dt * 1.3, 0))


# --- every frame ------------------------------------------------------------------------------------------

func say(text: String, colour := Ui.PAPER) -> void:
	said = text
	_toast.text = text
	_toast.add_theme_color_override("font_color", colour)
	_toast_t = 4.5


func _process(dt: float) -> void:
	if play == null:
		return
	_camera_held(dt)
	_toast_t -= dt
	_toast.modulate.a = clampf(_toast_t, 0.0, 1.0)
	refresh()


func point(at: Vector2, offer: Dictionary) -> void:
	_tip.visible = offer.has("text")
	if not _tip.visible:
		return
	_tip_label.text = offer.text
	_tip_label.add_theme_color_override("font_color", Ui.ORANGE if offer.has("do") else Ui.SOFT)
	_tip.reset_size()
	_tip.position = (at + Vector2(22, 18)).clamp(Vector2.ZERO, _tip.get_parent_control().size - _tip.size)


static func clock(seconds: float) -> String:
	return "%d:%02d" % [int(seconds) / 60, int(seconds) % 60]


func _road_clock() -> void:
	var s = play.site
	_sub.text = "Road %d%% done" % int(s.goal.share() * 100.0)
	if s.convoy != null:
		_clock.text = "The convoy is crossing"
	elif not s.timed:
		_clock.text = "The convoy is waiting"
	else:
		_clock.text = "Convoy arrives in %s" % clock(s.left())
	_clock.add_theme_color_override("font_color", Ui.BAD if s.timed and s.convoy == null and s.left() < 90.0 and not s.goal.shaped() else Ui.PAPER)


func _levee_clock() -> void:
	var s = play.site
	var low: float = s.levee.lowest()
	if not s.timed:
		_clock.text = "The river is waiting"
		_sub.text = "Lowest point %.1f of %.1f m" % [low, s.levee.height]
	elif s.left() > 0.0:
		_clock.text = "River arrives in %s" % clock(s.left())
		_clock.add_theme_color_override("font_color", Ui.BAD if s.left() < 60.0 and low < 0.3 else Ui.PAPER)
		_sub.text = "Lowest point %.1f of %.1f m" % [low, s.levee.height]
	else:
		_clock.text = "River %.1f m up" % maxf(s.river, 0.0)
		_clock.add_theme_color_override("font_color", Ui.BAD if low < s.river + 0.25 else Ui.PAPER)
		_sub.text = "Lowest point %.1f m. Hold for %s" % [low, clock(maxf(float(s.spec.clock.ends) - s.time, 0.0))]


func refresh() -> void:
	var s = play.site
	if s.levee != null:
		_levee_clock()
	else:
		_road_clock()
	for i in _cards.size():
		var m = s.machines[i]
		var c: Dictionary = _cards[i]
		c.state.text = m.doing
		c.state.add_theme_color_override("font_color", Ui.ORANGE if m.waiting or m.job.is_empty() else Ui.SOFT)
		if c.on != (orders.chosen == i):
			c.on = orders.chosen == i
			c.button.add_theme_stylebox_override("normal", Ui.box(Color(0.32, 0.19, 0.04, 0.95) if c.on else Ui.PANEL, 8, 12, Ui.ORANGE if c.on else Ui.LINE))
	for what: String in _order_buttons:
		_order_buttons[what].modulate = Color(1.35, 1.1, 0.7) if orders.armed == what else Color.WHITE
	if _order_buttons.has("source") and orders.machine() != null:
		_order_buttons["source"].text = "Loads at the %s" % ("crusher" if orders.machine().source == "crusher" else "excavator")
	_speeds[0].text = "Pause" if play.running else "Go on"
	for k: int in _speeds:
		_speeds[k].modulate = Color(1.35, 1.1, 0.7) if (k == 0 and not play.running) or (play.running and k == play.speed) else Color.WHITE
	_rush.visible = s.goal.shaped() and not s.over and play.speed < 8 and s.breach == Vector2.INF and s.convoy == null
	_follow.modulate = Color(1.35, 1.1, 0.7) if play.world.rig.follow != null else Color.WHITE
	_guide.visible = not s.over and _toast_t < 0.3
	if _guide.visible:
		_guide_label.text = _guide_levee() if s.levee != null else _guide_road()
		_guide.visible = _guide_label.text != ""


## What to do next, until the site is running; then only when a machine has nothing to do.
func _guide_levee() -> String:
	var s = play.site
	var text := ""
	var digger = s.digger()
	var trucks: Array = s.trucks().filter(func(t) -> bool: return t.job.is_empty())
	var m = orders.machine()
	if s.levee.shaped():
		text = "The levee is up. Let the river come whenever you're ready." if play.speed < 8 else ""
	elif digger.job.is_empty() and s.ground.dirt[s.ground.index(s.spec.pit.at[0], s.spec.pit.at[1])] > 0.8:
		text = "Click the excavator" if m != digger else "Now click the heap of dirt to dig it%s" % (", or the motel to pull it down" if s.dozer().job.get("do", "") != "wreck" and s.buildings[0].standing > 0 else "")
	elif not trucks.is_empty():
		text = "Click %s" % ("a dump truck" if trucks.size() > 1 else str(trucks[0].title).to_lower().replace("dump", "dump")) if m == null or m.kind != "truck" or not m.job.is_empty() else "Tell it to haul to the levee"
	elif s.dozer().job.is_empty():
		text = "Click the bulldozer" if m != s.dozer() else "Tell it to build the levee, or to push dirt somewhere"
	elif digger.job.is_empty():
		text = "The excavator needs work. The motel, or its rubble, will do" if s.buildings[0].standing > 0 or s.ground.total().y > 5.0 else ""
	return text


func _guide_road() -> String:
	var s = play.site
	var m = orders.machine()
	var digger = s.digger()
	var crusher = s.crusher()
	var idle: Array = s.trucks().filter(func(t) -> bool: return t.job.is_empty())
	if s.convoy != null:
		return ""
	if s.goal.shaped():
		return "The road is ready. Send the convoy whenever you like"
	if digger.job.is_empty() and s.time < 60.0:
		return "Click the excavator" if m != digger else "Now click the pile of rubble beside the road to dig it"
	if crusher.job.is_empty():
		return "Click the crusher" if m != crusher else "Tell it to crush. It works beside the excavator"
	if not idle.is_empty():
		if m == null or m.kind != "truck" or not m.job.is_empty():
			return "Click a dump truck"
		return "Choose where it loads, then tell it to haul to the road"
	if s.dozer().job.is_empty():
		return "Click the bulldozer" if m != s.dozer() else "Tell it to build the road"
	if s.trucks().all(func(t) -> bool: return t.source == "digger"):
		return "The top has to be gravel. Click a truck and have it load at the crusher"
	if s.goal.frontier(true) >= s.goal.length and s.goal.share() < 1.0 and s.trucks().any(func(t) -> bool: return t.source == "digger" and t.job.get("do", "") == "haul"):
		return "There's rubble under the whole road now. Have every truck load at the crusher"
	if digger.job.is_empty() and (s.buildings[0].standing > 0 or s.ground.total().y > 5.0):
		return "The excavator needs work. The cannery, or its rubble, will do"
	return ""
