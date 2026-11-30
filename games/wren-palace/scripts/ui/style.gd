extends RefCounted
## The Wren Palace's look in one place: ink-dark panels, warm paper text, amber links,
## and the Windows serif (Georgia, loaded from the system, not shipped; any serif falls
## back). Builders for labels, buttons and panels so every screen matches.

const INK := Color("0d0f16")
const PANEL := Color("161924")
const PANEL_LIGHT := Color("232838")
const PANEL_DARK := Color("0a0c12")
const TEXT := Color("e6dcc8")
const MUTED := Color("8d93a8")
const GOLD := Color("e8b867")
const ACCENT := Color("d9934a")
const EXIT := Color("9cc3e6")
const DRIFT := Color("c98fa0")
const THEN := Color("e0b062")
const NOW_BLUE := Color("7f9cc9")

static var _fonts := {}


## Text sizes are given at normal size and scaled by the text-size setting.
static func px(size: int) -> int:
	var tree := Engine.get_main_loop() as SceneTree
	var settings: Node = tree.root.get_node_or_null("Settings") if tree != null else null
	var scale: float = settings.text_scale if settings != null else 1.0
	return int(round(size * scale))


## The serif, in "regular", "bold" or "italic".
static func font(style := "regular") -> Font:
	if _fonts.has(style):
		return _fonts[style]
	var f := SystemFont.new()
	f.font_names = PackedStringArray(["Georgia", "Palatino Linotype", "Cambria", "Times New Roman", "serif"])
	f.font_weight = 700 if style == "bold" else 400
	f.font_italic = style == "italic"
	f.antialiasing = TextServer.FONT_ANTIALIASING_GRAY
	_fonts[style] = f
	return f


static func box(color: Color, radius := 10, border := Color.TRANSPARENT, border_width := 0, pad := 12) -> StyleBoxFlat:
	var b := StyleBoxFlat.new()
	b.bg_color = color
	b.set_corner_radius_all(radius)
	b.border_color = border
	b.set_border_width_all(border_width)
	b.set_content_margin_all(pad)
	b.anti_aliasing = true
	return b


static func theme() -> Theme:
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = px(20)
	t.set_color("font_color", "Label", TEXT)
	var edge := MUTED.darkened(0.45)
	t.set_stylebox("normal", "Button", box(PANEL_LIGHT, 8, edge, 1, 10))
	t.set_stylebox("hover", "Button", box(PANEL_LIGHT.lightened(0.12), 8, GOLD.darkened(0.3), 1, 10))
	t.set_stylebox("pressed", "Button", box(ACCENT.darkened(0.35), 8, GOLD, 1, 10))
	t.set_stylebox("hover_pressed", "Button", box(ACCENT.darkened(0.25), 8, GOLD, 1, 10))
	t.set_stylebox("focus", "Button", StyleBoxEmpty.new())
	t.set_stylebox("disabled", "Button", box(PANEL, 8, edge.darkened(0.3), 1, 10))
	for state in ["font_color", "font_hover_color", "font_focus_color"]:
		t.set_color(state, "Button", TEXT)
	for state in ["font_pressed_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", Color.WHITE)
	t.set_color("font_disabled_color", "Button", MUTED.darkened(0.3))
	t.set_font_size("font_size", "Button", px(19))
	# The verb menu that a click on a word opens.
	t.set_stylebox("panel", "PopupMenu", box(PANEL_DARK, 8, GOLD.darkened(0.4), 1, 8))
	t.set_stylebox("hover", "PopupMenu", box(PANEL_LIGHT, 6, Color.TRANSPARENT, 0, 6))
	t.set_color("font_color", "PopupMenu", TEXT)
	t.set_color("font_hover_color", "PopupMenu", GOLD)
	t.set_font_size("font_size", "PopupMenu", px(20))
	t.set_constant("v_separation", "PopupMenu", px(14))
	t.set_stylebox("panel", "TooltipPanel", box(PANEL_DARK, 8, MUTED.darkened(0.3), 1, 10))
	t.set_color("font_color", "TooltipLabel", TEXT)
	t.set_font_size("font_size", "TooltipLabel", px(17))
	t.set_color("default_color", "RichTextLabel", TEXT)
	t.set_font("normal_font", "RichTextLabel", font())
	t.set_font("bold_font", "RichTextLabel", font("bold"))
	t.set_font("italics_font", "RichTextLabel", font("italic"))
	t.set_font_size("normal_font_size", "RichTextLabel", px(20))
	t.set_font_size("bold_font_size", "RichTextLabel", px(20))
	t.set_font_size("italics_font_size", "RichTextLabel", px(20))
	t.set_constant("line_separation", "RichTextLabel", px(5))
	for bar: String in ["VScrollBar", "HScrollBar"]:
		t.set_stylebox("scroll", bar, box(PANEL_DARK, 6, Color.TRANSPARENT, 0, 6))
		t.set_stylebox("grabber", bar, box(MUTED.darkened(0.45), 6, Color.TRANSPARENT, 0, 6))
		t.set_stylebox("grabber_highlight", bar, box(MUTED.darkened(0.2), 6, Color.TRANSPARENT, 0, 6))
		t.set_stylebox("grabber_pressed", bar, box(MUTED, 6, Color.TRANSPARENT, 0, 6))
	return t


static func label(text: String, size := 20, color := TEXT, style := "regular") -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", px(size))
	l.add_theme_color_override("font_color", color)
	if style != "regular":
		l.add_theme_font_override("font", font(style))
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return l


static func button(text: String, min_size := Vector2(150, 48), size := 19) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = min_size
	b.add_theme_font_size_override("font_size", px(size))
	b.focus_mode = Control.FOCUS_NONE   # mouse-driven: no keyboard focus rings
	b.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND
	b.pressed.connect(click_sound)
	return b


## The main action on a card: amber.
static func primary(text: String, min_size := Vector2(220, 56)) -> Button:
	var b := button(text, min_size, 22)
	b.add_theme_stylebox_override("normal", box(ACCENT.darkened(0.1), 8))
	b.add_theme_stylebox_override("hover", box(ACCENT.lightened(0.1), 8))
	b.add_theme_stylebox_override("pressed", box(ACCENT.darkened(0.3), 8))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color"]:
		b.add_theme_color_override(state, Color("1c1208"))
	return b


static func panel(color := PANEL, radius := 12, pad := 20) -> PanelContainer:
	var p := PanelContainer.new()
	p.add_theme_stylebox_override("panel", box(color, radius, GOLD.darkened(0.55), 1, pad))
	return p


## A full-screen dimmer holding a centred card; returns [dimmer, the card's column].
static func card(title: String, width := 560) -> Array:
	var dim := ColorRect.new()
	dim.color = Color(0.02, 0.03, 0.06, 0.72)
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.mouse_filter = Control.MOUSE_FILTER_STOP
	var centre := CenterContainer.new()
	centre.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dim.add_child(centre)
	var p := panel(PANEL, 12, 28)
	p.custom_minimum_size = Vector2(width, 0)
	centre.add_child(p)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 16)
	p.add_child(column)
	if title != "":
		column.add_child(label(title, 32, GOLD, "bold"))
	return [dim, column]


## The button click, from wherever a button lives (Style has no node of its own).
static func click_sound() -> void:
	var tree := Engine.get_main_loop() as SceneTree
	var audio := tree.root.get_node_or_null("Audio") if tree != null else null
	if audio != null:
		audio.play("click")
