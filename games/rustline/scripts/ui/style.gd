extends RefCounted
## Rustline's look in one place: the palette, fonts, and small builders for labels,
## buttons and panels, so every screen matches. The battlefield and (for now) the units
## are drawn in code from these colours (scripts/board.gd).

const TABLE := Color("17191d")
const GROUND := Color("a87650")
const GROUND_ALT := Color("a07049")
const ROAD := Color("8c8780")
const ROAD_EDGE := Color("6f6a63")
const RUBBLE := Color("6d5847")
const RUINS := Color("8b867d")
const WATER := Color("39687e")
const WATER_ALT := Color("3f7088")
const BRIDGE := Color("6b5442")
const METAL := Color("4d5057")
const METAL_LIGHT := Color("7a7f88")
## The two sides, and buildings nobody holds. Never colour alone: the player's units fly a
## square banner, the enemy's a pointed pennant.
const TEAM := [Color("38c4b0"), Color("e8563b")]
const NEUTRAL := Color("a4a9ae")
const MOVE := Color("4aa8ff")
const ATTACK := Color("ff4a3a")

## The ground's palettes, by a map's "theme" (docs/campaign.md): the board reads every
## ground colour from theme_colours(). "rust" is act one's frontier (the constants above,
## exactly as before themes); "city" is act two's ruined city: concrete and asphalt greys
## with rust stains, kept mid-light and only slightly warm so the teal and red-orange
## robots and the blue and red lit tiles stand out on it. "frost" is act three's Boneyard:
## blue-grey snow over frozen earth with patches of ice, packed-snow tracks with tyre
## ruts, black open water with floes and a white rim, rock faces hung with icicles. The
## snow is kept a little below white and nearly unsaturated, so the sides' colours and the
## lit tiles keep their contrast; the hover outline and the path ("mark") turn dark on it.
const THEMES := ["rust", "city", "frost"]
const _THEME_COLOURS := {
	"rust": {
		"ground": GROUND, "ground_alt": GROUND_ALT,
		"road": ROAD, "bridge": BRIDGE, "rubble": RUBBLE, "ruins": RUINS,
		"water": WATER, "water_alt": WATER_ALT,
		# Block edges and the layer lines down a cliff face.
		"edge": Color(0, 0, 0, 0.25), "cliff_edge": Color(0, 0, 0, 0.2), "layer": Color(0, 0, 0, 0.12),
		# Open ground: pebbles, dry cracks, scrub.
		"speck": Color(0.3, 0.2, 0.12, 0.35), "crack": Color(0.25, 0.16, 0.1, 0.4), "weed": Color(0.45, 0.42, 0.22, 0.8),
		"shimmer": Color(1, 1, 1, 0.18),
		# The hover outline and the path.
		"mark": Color(1, 1, 1, 0.85),
		# The city's detail (rust stains, litter, lane marks, slab seams, rebar, an oily
		# sheen); the rust theme doesn't draw them.
		"stain": Color(0.45, 0.24, 0.12, 0.0), "litter": Color(0.8, 0.76, 0.66, 0.0), "lane": Color(0.86, 0.8, 0.6, 0.0),
		"seam": Color(0, 0, 0, 0.0), "rebar": Color("8e4f2c"), "sheen": Color(0.6, 0.4, 0.8, 0.0),
		# The frost's detail (rock showing on the block faces, its alpha how much; snow
		# lips, ice, tyre ruts, the white rim of open water, floes); unused here.
		"face": Color(0.36, 0.36, 0.38, 0.0), "snow": Color(0.93, 0.95, 0.97, 0.0), "ice": Color(0.66, 0.8, 0.9, 0.0),
		"rut": Color(0.4, 0.44, 0.48, 0.0), "rim": Color(0.94, 0.97, 1.0, 0.0), "floe": Color(0.85, 0.9, 0.94, 0.0),
	},
	"city": {
		"ground": Color("8e8b85"), "ground_alt": Color("878480"),
		"road": Color("3e3f43"), "bridge": Color("5f6266"), "rubble": Color("7c7a76"), "ruins": Color("8a8781"),
		"water": Color("263238"), "water_alt": Color("2a363d"),
		"edge": Color(0, 0, 0, 0.32), "cliff_edge": Color(0, 0, 0, 0.28), "layer": Color(0, 0, 0, 0.2),
		"speck": Color(0.25, 0.24, 0.23, 0.35), "crack": Color(0.16, 0.15, 0.15, 0.55), "weed": Color(0.42, 0.5, 0.24, 0.85),
		"shimmer": Color(0.75, 0.8, 0.85, 0.16),
		"mark": Color(1, 1, 1, 0.85),
		"stain": Color(0.52, 0.28, 0.13, 0.3), "litter": Color(0.82, 0.78, 0.68, 0.7), "lane": Color(0.86, 0.8, 0.58, 0.38),
		"seam": Color(0, 0, 0, 0.14), "rebar": Color("8e4f2c"), "sheen": Color(0.62, 0.42, 0.78, 0.22),
		"face": Color(0.36, 0.36, 0.38, 0.0), "snow": Color(0.93, 0.95, 0.97, 0.0), "ice": Color(0.66, 0.8, 0.9, 0.0),
		"rut": Color(0.4, 0.44, 0.48, 0.0), "rim": Color(0.94, 0.97, 1.0, 0.0), "floe": Color(0.85, 0.9, 0.94, 0.0),
	},
	"frost": {
		"ground": Color("c3ccd4"), "ground_alt": Color("bcc5ce"),
		"road": Color("9ea4aa"), "bridge": Color("5a5650"), "rubble": Color("6b737b"), "ruins": Color("7b828a"),
		"water": Color("12181d"), "water_alt": Color("151c22"),
		"edge": Color(0.08, 0.12, 0.2, 0.3), "cliff_edge": Color(0, 0, 0, 0.3), "layer": Color(0, 0, 0, 0.2),
		# Frozen earth and stones through the snow, wind ripples, dead grass.
		"speck": Color(0.26, 0.28, 0.31, 0.55), "crack": Color(0.47, 0.56, 0.66, 0.45), "weed": Color(0.5, 0.43, 0.3, 0.9),
		"shimmer": Color(0.6, 0.72, 0.85, 0.2),
		"mark": Color(0.06, 0.1, 0.17, 0.85),
		"stain": Color(0.45, 0.24, 0.12, 0.0), "litter": Color(0.8, 0.76, 0.66, 0.0), "lane": Color(0.86, 0.8, 0.6, 0.0),
		"seam": Color(0, 0, 0, 0.0), "rebar": Color("3a3e44"), "sheen": Color(0.6, 0.4, 0.8, 0.0),
		"face": Color(0.33, 0.34, 0.37, 0.8), "snow": Color(0.95, 0.97, 0.99, 1.0), "ice": Color(0.62, 0.76, 0.87, 0.8),
		"rut": Color(0.36, 0.4, 0.45, 0.55), "rim": Color(0.94, 0.97, 1.0, 0.9), "floe": Color(0.84, 0.89, 0.93, 1.0),
	},
}


## The ground palette for a map's theme (an unknown theme draws as "rust").
static func theme_colours(name: String) -> Dictionary:
	return _THEME_COLOURS.get(name, _THEME_COLOURS.rust)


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
