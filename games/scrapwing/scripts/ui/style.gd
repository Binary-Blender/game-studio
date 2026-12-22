extends RefCounted
## Scrapwing's look in one place: the palette, fonts, and small builders for labels,
## buttons and panels, so every screen matches (made from Rustline's).

## The playfield's colours drawn in code: bullets, shots, the weapon colours.
const BULLET_CORE := Color("ff3d6e")
const BULLET_RIM := Color("fff4f8")
const BULLET_EDGE := Color("2a0610")
## Scatter, Lance, Arc: the pick-up colours and the weapons' light.
const WEAPON := [Color("ff5a3c"), Color("3fa2ff"), Color("5ef07a")]
const WEAPON_NAMES := ["Scatter", "Lance", "Arc"]
const SUB_NAMES := {"darts": "Homing darts", "busters": "Ground-busters"}
const SHOT := Color("ffd27a")
const DART := Color("ffe9a6")
const FRAME := Color("0d1014")
const METAL := Color("2a2f36")
const METAL_LIGHT := Color("3b424b")
const RIVET := Color("59616b")
const HAZARD := Color("e0a12f")

const PANEL := Color("1f2733")
const PANEL_LIGHT := Color("2c3747")
const TEXT := Color("f5f1e6")
const MUTED := Color("a9b3c1")
const GOLD := Color("ffc93c")
const GOOD := Color("7ddc6f")
const BAD := Color("ff6b5b")
const ACCENT := Color("e0812f")
const PANEL_DARK := Color("12161c")

static var _fonts := {}
## The smallest text anywhere, at 1280 x 720 (stack/11-player-trust.md).
const MIN_TEXT := 18.0


## A font size with the floor and the player's text size applied.
static func px(size: float) -> int:
	return roundi(maxf(size, MIN_TEXT) * text_scale())


static func text_scale() -> float:
	var settings := _settings()
	return float(settings.text_scale) if settings != null else 1.0


## True when the player asked for calm effects (no flickering or pulsing).
static func calm() -> bool:
	var settings := _settings()
	return settings != null and bool(settings.calm)


static func _settings() -> Node:
	var tree := Engine.get_main_loop() as SceneTree
	return tree.root.get_node_or_null("Settings") if tree != null else null


## Bahnschrift ships with Windows 10/11 and reads well as a chunky arcade face.
static func font(bold := false) -> Font:
	var key := "bold" if bold else "regular"
	if not _fonts.has(key):
		var f := SystemFont.new()
		f.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "sans-serif"])
		f.font_weight = 700 if bold else 400
		_fonts[key] = f
	return _fonts[key]


static func box(color: Color, radius := 10, border := Color.TRANSPARENT, border_width := 0, pad := 12) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.draw_center = color.a > 0.0
	b.set_corner_radius_all(radius)
	b.border_color = border
	b.set_border_width_all(border_width)
	b.set_content_margin_all(pad)
	return b


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = px(18)
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("normal", "Button", box(PANEL_LIGHT, 10, Color.TRANSPARENT, 0, 12))
	t.set_stylebox("hover", "Button", box(PANEL_LIGHT.lightened(0.15), 10, Color.TRANSPARENT, 0, 12))
	t.set_stylebox("pressed", "Button", box(ACCENT.darkened(0.2), 10, Color.TRANSPARENT, 0, 12))
	t.set_stylebox("hover_pressed", "Button", box(ACCENT.darkened(0.1), 10, Color.TRANSPARENT, 0, 12))
	t.set_stylebox("focus", "Button", box(Color.TRANSPARENT, 10, GOLD, 2, 12))
	t.set_stylebox("disabled", "Button", box(PANEL.lightened(0.05), 10, Color.TRANSPARENT, 0, 12))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", MUTED)
	t.set_font("font", "Button", font(true))
	# Tooltips: a dark card with padding (Settings wraps their text).
	t.set_stylebox("panel", "TooltipPanel", box(PANEL_DARK, 8, MUTED.darkened(0.3), 1, 10))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", px(18))
	# Scrollbars wide enough to grab with the mouse.
	for bar: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(PANEL_DARK, 6, Color.TRANSPARENT, 0, 8))
		t.set_stylebox("grabber", bar, box(MUTED.darkened(0.35), 6, Color.TRANSPARENT, 0, 8))
		t.set_stylebox("grabber_highlight", bar, box(MUTED.darkened(0.15), 6, Color.TRANSPARENT, 0, 8))
		t.set_stylebox("grabber_pressed", bar, box(MUTED, 6, Color.TRANSPARENT, 0, 8))
	return t


static func label(text: String, size := 18, color := TEXT, bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", color)
	if bold:
		l.add_theme_font_override("font", font(true))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, min_size := Vector2(160, 52), size := 20) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", px(size))
	b.focus_mode = Control.FOCUS_NONE   # mouse-driven: no keyboard focus rings
	b.pressed.connect(click_sound)
	return b


## A big orange button for the main action on a panel.
static func primary(text: String, min_size := Vector2(200, 60)) -> Button:
	var b := button(text, min_size, 24)
	b.add_theme_stylebox_override("normal", box(ACCENT, 10))
	b.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.12), 10))
	b.add_theme_stylebox_override("pressed", box(ACCENT.darkened(0.15), 10))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Color("2a1a0e"))
	return b


static func panel(color := PANEL, radius := 14, pad := 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius, Color.TRANSPARENT, 0, pad))
	return p


## A five-point star polygon centred on `c`.
static func star_points(c: Vector2, r: float) -> PackedVector2Array:
	var pts := PackedVector2Array()
	for i in 10:
		var radius := r if i % 2 == 0 else r * 0.45
		var a := -PI / 2.0 + i * PI / 5.0
		pts.append(c + Vector2(cos(a), sin(a)) * radius)
	return pts


## A Control that draws `count` stars, `lit` of them gold.
static func stars(count: int, lit: int, size := 28.0) -> Control:
	var c := Control.new()
	c.custom_minimum_size = Vector2(count * size * 1.15, size)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.draw.connect(func() -> void:
		for i in count:
			var centre := Vector2(size * 0.55 + i * size * 1.15, size * 0.5)
			c.draw_colored_polygon(star_points(centre, size * 0.5), GOLD if i < lit else Color(1, 1, 1, 0.18)))
	return c


## The button click, from wherever a button lives (Style has no node of its own).
static func click_sound() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio := tree.root.get_node_or_null("Audio") if tree != null else null
	if audio != null:
		audio.play("click")


static func thousands(n: int) -> String:
	var s := str(absi(n))
	var out := ""
	while s.length() > 3:
		out = "," + s.substr(s.length() - 3) + out
		s = s.substr(0, s.length() - 3)
	return ("-" if n < 0 else "") + s + out
