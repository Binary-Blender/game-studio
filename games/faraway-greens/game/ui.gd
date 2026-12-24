extends RefCounted
## The look of every button, panel and label, in one place.

const Look := preload("res://game/look.gd")

const INK := Color(0.05, 0.13, 0.17)
const PANEL := Color(0.04, 0.12, 0.16, 0.78)
const LINE := Color(1, 1, 1, 0.14)
const PAPER := Color(0.97, 0.98, 0.96)
const SOFT := Color(0.78, 0.86, 0.88)
const GOLD := Color(1.0, 0.82, 0.32)
const GREEN := Color(0.3, 0.72, 0.32)
const MEDALS := {"gold": Color(1.0, 0.8, 0.28), "silver": Color(0.82, 0.88, 0.93), "bronze": Color(0.85, 0.56, 0.34)}


static func size(px: int) -> int:
	return int(px * Settings.text_scale)


static func box(colour := PANEL, radius := 14, pad := 14, border := LINE) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = colour
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(pad)
	s.border_color = border
	s.set_border_width_all(1 if border.a > 0.0 else 0)
	s.anti_aliasing = true
	return s


static func label(text: String, px := 24, colour := PAPER, bold := true) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_override("font", Look.font(bold))
	l.add_theme_font_size_override("font_size", size(px))
	l.add_theme_color_override("font_color", colour)
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func title(text: String, px := 60, colour := PAPER) -> Label:
	var l := label(text, px, colour)
	l.add_theme_font_override("font", Look.title_font())
	l.add_theme_color_override("font_shadow_color", Color(0, 0.05, 0.08, 0.45))
	l.add_theme_constant_override("shadow_offset_y", 3)
	l.add_theme_constant_override("shadow_outline_size", 8)
	return l


static func button(text: String, action: Callable, px := 26, main := false) -> Button:
	var b := Button.new()
	b.text = text
	b.focus_mode = Control.FOCUS_NONE
	b.custom_minimum_size = Vector2(0, 52)
	b.add_theme_font_override("font", Look.font())
	b.add_theme_font_size_override("font_size", size(px))
	dress(b, main)
	b.pressed.connect(func() -> void: Audio.play("click"))
	b.pressed.connect(action)
	return b


static func dress(b: Button, main := false) -> void:
	var base := GREEN if main else PANEL
	var hover := base.lightened(0.18) if main else Color(0.1, 0.27, 0.33, 0.92)
	b.add_theme_stylebox_override("normal", box(base, 12, 12))
	b.add_theme_stylebox_override("hover", box(hover, 12, 12, Color(1, 1, 1, 0.5)))
	b.add_theme_stylebox_override("pressed", box(base.darkened(0.2), 12, 12, Color(1, 1, 1, 0.5)))
	b.add_theme_stylebox_override("disabled", box(Color(PANEL, 0.4), 12, 12, Color(1, 1, 1, 0.05)))
	for state: String in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, PAPER)
	b.add_theme_color_override("font_disabled_color", Color(1, 1, 1, 0.35))


static func panel(pad := 24) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(Color(0.04, 0.12, 0.16, 0.88), 20, pad))
	return p


static func column(gap := 10) -> VBoxContainer:
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", gap)
	return v


static func row(gap := 10) -> HBoxContainer:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", gap)
	return h


## Fills its parent and passes clicks through.
static func fill(c: Control) -> Control:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return c
