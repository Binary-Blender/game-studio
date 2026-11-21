extends RefCounted
## The cut-paper UI kit: cream card panels with ink outlines and offset drop
## shadows, rust-red and postal-blue accents, Bahnschrift.
##   const UI := preload("res://scripts/ui/theme.gd")
##   control.theme = UI.build()
##   var b := UI.button("New Game"); UI.tilt(b, -1.5)

const PAPER := Color("ece2cb")
const PAPER_LIGHT := Color("f6eedb")
const PAPER_DARK := Color("d6c7a4")
const INK := Color("201a15")
const INK_SOFT := Color("5b4f43")
const RUST := Color("9a3f24")
const POSTAL := Color("3f6f8c")
const BRASS := Color("d8b35b")
const SHADOW := Color(0, 0, 0, 0.42)
const DIM := Color(0.06, 0.05, 0.05, 0.7)

static var _font: SystemFont
static var _bold: SystemFont
static var _theme: Theme


static func font() -> Font:
	if _font == null:
		_font = SystemFont.new()
		_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "sans-serif"])
	return _font


static func bold() -> Font:
	if _bold == null:
		_bold = SystemFont.new()
		_bold.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "sans-serif"])
		_bold.font_weight = 700
	return _bold


## A paper card. shadow: drop-shadow offset in px (0 = none).
static func card(color := PAPER, border := INK, shadow := 7, pad := 18, border_width := 3) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_corner_radius_all(3)
	box.set_content_margin_all(pad)
	if shadow > 0:
		box.shadow_color = SHADOW
		box.shadow_offset = Vector2(shadow * 0.8, shadow)
		box.shadow_size = 1
	box.anti_aliasing = true
	return box


static func build() -> Theme:
	if _theme:
		return _theme
	var t := Theme.new()
	t.default_font = font()
	t.default_font_size = 20
	t.set_color("font_color", "Label", INK)

	t.set_stylebox("normal", "Button", card(PAPER, INK, 5, 12))
	t.set_stylebox("hover", "Button", card(PAPER_LIGHT, INK, 6, 12))
	var pressed := card(PAPER_DARK, INK, 2, 12)
	pressed.content_margin_top = 14
	pressed.content_margin_bottom = 10
	t.set_stylebox("pressed", "Button", pressed)
	t.set_stylebox("hover_pressed", "Button", pressed)
	t.set_stylebox("disabled", "Button", card(PAPER_DARK.darkened(0.08), INK_SOFT, 3, 12, 2))
	var focus := card(Color.TRANSPARENT, RUST, 0, 12, 4)
	focus.draw_center = false
	focus.expand_margin_left = 3
	focus.expand_margin_right = 3
	focus.expand_margin_top = 3
	focus.expand_margin_bottom = 3
	t.set_stylebox("focus", "Button", focus)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", INK)
	t.set_color("font_disabled_color", "Button", INK_SOFT)
	t.set_font("font", "Button", bold())
	t.set_font_size("font_size", "Button", 20)

	t.set_stylebox("panel", "PanelContainer", card())
	t.set_stylebox("panel", "Panel", card())

	var track := StyleBoxFlat.new()
	track.bg_color = PAPER_DARK
	track.border_color = INK
	track.set_border_width_all(2)
	track.set_corner_radius_all(3)
	track.content_margin_top = 4
	track.content_margin_bottom = 4
	var fill := track.duplicate()
	fill.bg_color = POSTAL
	t.set_stylebox("slider", "HSlider", track)
	t.set_stylebox("grabber_area", "HSlider", fill)
	t.set_stylebox("grabber_area_highlight", "HSlider", fill)
	var slider_focus := card(Color.TRANSPARENT, RUST, 0, 4, 3)
	slider_focus.draw_center = false
	slider_focus.expand_margin_top = 6
	slider_focus.expand_margin_bottom = 6
	t.set_stylebox("focus", "HSlider", slider_focus)

	t.set_stylebox("background", "ProgressBar", track)
	var bar := track.duplicate()
	bar.bg_color = RUST
	t.set_stylebox("fill", "ProgressBar", bar)
	t.set_color("font_color", "ProgressBar", INK)

	var scroll := StyleBoxFlat.new()
	scroll.bg_color = Color(INK, 0.15)
	scroll.set_corner_radius_all(3)
	t.set_stylebox("scroll", "VScrollBar", scroll)
	var grab := scroll.duplicate()
	grab.bg_color = Color(INK, 0.5)
	t.set_stylebox("grabber", "VScrollBar", grab)
	t.set_stylebox("grabber_highlight", "VScrollBar", grab)
	t.set_stylebox("grabber_pressed", "VScrollBar", grab)
	_theme = t
	return t


static func label(text: String, size := 20, color := INK, is_bold := false) -> Label:
	var l := Label.new()
	l.text = text
	l.add_theme_font_size_override("font_size", roundi(size * text_scale()))
	l.add_theme_color_override("font_color", color)
	if is_bold:
		l.add_theme_font_override("font", bold())
	return l


static func button(text: String, size := 20, min_width := 0) -> Button:
	var b := Button.new()
	b.text = text
	b.add_theme_font_size_override("font_size", roundi(size * text_scale()))
	b.custom_minimum_size.x = min_width
	b.focus_entered.connect(func(): Audio.sfx("cursor"))
	return b


## Rotates a control around its centre. Containers reset their children's
## rotation, so inside a container add tilted(control) instead.
static func tilt(control: Control, degrees: float) -> void:
	control.rotation_degrees = degrees
	var recentre := func(): control.pivot_offset = control.size / 2.0
	control.resized.connect(recentre)
	recentre.call()


## Wraps a control so it can sit tilted inside a container:
##   box.add_child(UI.tilted(button, -1.5))
static func tilted(control: Control, degrees: float) -> Control:
	var holder := Control.new()
	holder.size_flags_horizontal = control.size_flags_horizontal
	holder.size_flags_vertical = control.size_flags_vertical
	holder.mouse_filter = Control.MOUSE_FILTER_IGNORE
	holder.add_child(control)
	control.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var sync := func(): holder.custom_minimum_size = control.get_combined_minimum_size()
	control.minimum_size_changed.connect(sync)
	sync.call()
	tilt(control, degrees)
	return holder


## A texture for an art name from the manifests (first frame of a strip), else
## the SVG fallback, else null.
static func art_texture(name: String, fallback := "") -> Texture2D:
	var info: Dictionary = DB.art(name)
	var file: String = info.get("file", "")
	if file != "" and ResourceLoader.exists(file):
		var tex: Texture2D = load(file)
		var frames := int(info.get("frames", 1))
		if frames > 1:
			var atlas := AtlasTexture.new()
			atlas.atlas = tex
			atlas.region = Rect2(0, 0, tex.get_width() / frames, tex.get_height())
			return atlas
		return tex
	if fallback != "" and ResourceLoader.exists(fallback):
		return load(fallback)
	return null


## Display name for a robot, item, part or chip id.
static func name_of(id: String) -> String:
	for table in [DB.party, DB.items, DB.parts, DB.chips, DB.enemies]:
		if table.has(id) and table[id] is Dictionary and table[id].has("name"):
			return str(table[id].name)
	return id.replace("_", " ").capitalize()


## Field abilities: id -> [display name, what it does in a few words].
const FIELD_ABILITIES := {
	"flatpack": ["Flat-pack", "Folds flat through slots and vents"],
	"smash": ["Smash", "Breaks walls and wrecks"],
	"scan": ["Scan", "Shows hidden paths"],
	"wade": ["Wade", "Leads the party through deep water"],
	"dig": ["Dig", "Unearths caches and tunnels"],
	"power": ["Power", "Runs dead doors and lifts"],
	"grapple": ["Grapple", "Swings across gaps"],
}
## When party.json doesn't say.
const DEFAULT_FIELD := {"stamp": "flatpack", "howie": "smash", "mercy": "scan", "pick": "dig"}


## A robot's field ability ids. party.json's "field" may be one id or a list.
static func field_abilities(robot_id: String) -> Array:
	var field = DB.party.get(robot_id, {}).get("field", DEFAULT_FIELD.get(robot_id, ""))
	var out := []
	for f in (field if field is Array else [field]):
		if str(f) != "":
			out.append(str(f))
	return out


static func ability_name(ability: String) -> String:
	return str(FIELD_ABILITIES.get(ability, [ability.replace("_", " ").capitalize()])[0])


static func ability_text(ability: String) -> String:
	return str(FIELD_ABILITIES.get(ability, ["", ""])[1])


static func describe(id: String) -> String:
	for table in [DB.items, DB.parts, DB.chips]:
		if table.has(id) and table[id] is Dictionary:
			return str(table[id].get("description", table[id].get("desc", "")))
	return ""


## The battle rules script (scripts/battle/rules.gd) as an object to call, or
## null until the battle workstream has delivered it.
static func rules() -> Object:
	const PATH := "res://scripts/battle/rules.gd"
	if not ResourceLoader.exists(PATH):
		return null
	var script: Script = load(PATH)
	if script == null or not script.can_instantiate():
		return null
	# An instance answers both static and instance methods; a Node would leak, so
	# fall back to the script itself (static calls only) in that case.
	var inst = script.new()
	if inst is RefCounted:
		return inst
	if inst is Object:
		inst.free()
	return script


## The most recently written save slot, or 0 if there are none.
static func newest_slot() -> int:
	var best := 0
	var best_time := -1
	for slot in range(1, Game.SAVE_SLOTS + 1):
		var info: Dictionary = Game.save_info(slot)
		if not info.is_empty() and int(info.saved_at) > best_time:
			best_time = int(info.saved_at)
			best = slot
	return best


## Large text: font sizes in menus and dialogue grow by this much.
static func text_scale() -> float:
	const Settings := preload("res://scripts/ui/settings.gd")
	return 1.2 if str(Settings.value("text_size")) == "large" else 1.0


static func format_time(seconds: float) -> String:
	var s := int(seconds)
	return "%d:%02d" % [s / 3600, (s % 3600) / 60]
