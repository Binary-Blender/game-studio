extends RefCounted
## Shared look for the interface: colours, fonts, panels, buttons.

const Look := preload("res://game/look.gd")

const BG := Color(0.07, 0.06, 0.05, 0.84)
const BG_SOFT := Color(0.07, 0.06, 0.05, 0.6)
const EDGE := Color(0.95, 0.62, 0.2, 0.55)
const AMBER := Color(0.98, 0.66, 0.22)
const TEXT := Color(0.95, 0.92, 0.86)
const DIM := Color(0.68, 0.64, 0.58)
const GOOD := Color(0.45, 0.9, 0.6)
const WARN := Color(1.0, 0.75, 0.25)
const BAD := Color(1.0, 0.35, 0.25)
const TEAL := Color(0.35, 0.95, 0.85)


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = Look.font("barlow-condensed-500")
	t.default_font_size = 20
	t.set_color("font_color", "Label", TEXT)
	t.set_color("font_color", "Button", TEXT)
	t.set_color("font_hover_color", "Button", Color(1, 1, 1))
	t.set_color("font_pressed_color", "Button", AMBER)
	t.set_color("font_disabled_color", "Button", Color(0.5, 0.47, 0.43))
	t.set_stylebox("normal", "Button", box(Color(0.14, 0.12, 0.1, 0.92), Color(0.95, 0.62, 0.2, 0.35), 6, 1))
	t.set_stylebox("hover", "Button", box(Color(0.24, 0.18, 0.12, 0.96), AMBER, 6, 2))
	t.set_stylebox("pressed", "Button", box(Color(0.3, 0.2, 0.1, 1.0), AMBER, 6, 2))
	t.set_stylebox("disabled", "Button", box(Color(0.1, 0.09, 0.08, 0.8), Color(0.3, 0.28, 0.25, 0.5), 6, 1))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("panel", "PanelContainer", box(BG, EDGE, 8, 1))
	t.set_stylebox("panel", "TooltipPanel", box(Color(0.06, 0.05, 0.04, 0.95), AMBER, 6, 1))
	t.set_color("font_color", "TooltipLabel", TEXT)
	return t


static func box(bg: Color, border: Color, radius := 8, bw := 1, pad := 10) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.content_margin_left = pad
	s.content_margin_right = pad
	s.content_margin_top = pad * 0.7
	s.content_margin_bottom = pad * 0.7
	s.anti_aliasing = true
	return s


static func label(text: String, size := 20, col := TEXT, heading := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if heading:
		l.add_theme_font_override("font", Look.font("oswald-600"))
	return l


static func button(text: String, size := 20, min_w := 0.0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", size)
	b.custom_minimum_size = Vector2(min_w, 0)
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	return b


static func panel(bg := BG, border := EDGE) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(bg, border, 8, 1, 14))
	return p


## Pin a control to a point on the screen and let it grow away from that edge.
static func place(c: Control, preset: int, x: float, y: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = x
	c.offset_right = x
	c.offset_top = y
	c.offset_bottom = y
	if is_equal_approx(c.anchor_left, 1.0):
		c.grow_horizontal = Control.GROW_DIRECTION_BEGIN
	elif is_equal_approx(c.anchor_left, 0.5):
		c.grow_horizontal = Control.GROW_DIRECTION_BOTH
	else:
		c.grow_horizontal = Control.GROW_DIRECTION_END
	if is_equal_approx(c.anchor_top, 1.0):
		c.grow_vertical = Control.GROW_DIRECTION_BEGIN
	elif is_equal_approx(c.anchor_top, 0.5):
		c.grow_vertical = Control.GROW_DIRECTION_BOTH
	else:
		c.grow_vertical = Control.GROW_DIRECTION_END


static func money(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-$" if n < 0 else "$") + s + out


static func frac_color(f: float) -> Color:
	if f > 0.6:
		return GOOD
	if f > 0.3:
		return WARN
	return BAD
