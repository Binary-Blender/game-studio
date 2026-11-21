extends CanvasLayer
## The field overlay: party tags and Scrap, the area name as you arrive, the
## "joined the party" / "got an item" banners, toasts, chapter title cards,
## fades and flashes. Set `fast` in tests to skip every wait.
##
## Blasts (mines, shells) call blast_flash(). If ui-audio has made
## BLAST_FLASH_SCENE, the HUD adds it once and calls its play(strength)
## instead of drawing its own red flash; either way `blast_flashed` fires.

signal blast_flashed(strength: float)

const BLAST_FLASH_SCENE := "res://scenes/ui/blast_flash.tscn"

const PAPER := Color("ece2cb")
const INK := Color("201a15")
const RUST := Color("9a3f24")

var fast := false

var _font := SystemFont.new()
var _party: Label
var _scrap: Label
var _area_plate: PanelContainer
var _area_name: Label
var _banner: PanelContainer
var _banner_label: Label
var _toast: Label
var _toast_tween: Tween
var _title_layer: ColorRect
var _title: Label
var _subtitle: Label
var _fade: ColorRect
var _flash: ColorRect
var _help: Label
var _red: ColorRect
var _vignette: TextureRect
var _blast_overlay: Node = null
var _blast_tween: Tween
## Blast flashes shown (tests read it).
var blast_count := 0


func _ready() -> void:
	layer = 20
	_font.font_names = PackedStringArray(["Bahnschrift", "Segoe UI", "sans-serif"])
	_font.font_weight = 600

	_party = _label(18, PAPER)
	_party.position = Vector2(28, 22)
	add_child(_party)
	_scrap = _label(18, PAPER)
	_scrap.anchor_left = 1.0
	_scrap.anchor_right = 1.0
	_scrap.offset_left = -260
	_scrap.offset_right = -28
	_scrap.offset_top = 22
	_scrap.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	add_child(_scrap)

	# Arriving somewhere: its name on a paper banner, top centre.
	_area_plate = PanelContainer.new()
	_area_plate.anchor_left = 0.5
	_area_plate.anchor_right = 0.5
	_area_plate.offset_top = 62
	_area_plate.grow_horizontal = Control.GROW_DIRECTION_BOTH
	var plate := StyleBoxFlat.new()
	plate.bg_color = PAPER
	plate.border_color = INK
	plate.set_border_width_all(3)
	plate.set_corner_radius_all(2)
	plate.shadow_color = Color(0, 0, 0, 0.5)
	plate.shadow_offset = Vector2(5, 6)
	plate.content_margin_left = 30
	plate.content_margin_right = 30
	plate.content_margin_top = 10
	plate.content_margin_bottom = 12
	_area_plate.add_theme_stylebox_override("panel", plate)
	_area_name = _label(28, INK, false)
	_area_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_area_plate.add_child(_area_name)
	_area_plate.modulate.a = 0.0
	_area_plate.rotation_degrees = -1.2
	add_child(_area_plate)

	_banner = PanelContainer.new()
	_banner.set_anchors_preset(Control.PRESET_CENTER_TOP)
	_banner.offset_top = 150
	var box := StyleBoxFlat.new()
	box.bg_color = PAPER
	box.border_color = INK
	box.set_border_width_all(3)
	box.shadow_color = Color(0, 0, 0, 0.45)
	box.shadow_offset = Vector2(6, 7)
	box.set_content_margin_all(18)
	box.content_margin_left = 34
	box.content_margin_right = 34
	_banner.add_theme_stylebox_override("panel", box)
	_banner_label = _label(26, INK, false)
	_banner.add_child(_banner_label)
	_banner.visible = false
	add_child(_banner)

	_toast = _label(20, PAPER)
	_toast.set_anchors_preset(Control.PRESET_BOTTOM_WIDE)
	_toast.offset_top = -250
	_toast.offset_bottom = -216
	_toast.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_toast.modulate.a = 0.0
	add_child(_toast)

	_help = _label(14, Color(PAPER, 0.7))
	_help.text = "Move  WASD / stick      Interact  E / A      Ability  Q / X      Leader  Tab / Y      Menu  Esc / Start"
	_help.anchor_top = 1.0
	_help.anchor_bottom = 1.0
	_help.offset_left = 28
	_help.offset_top = -30
	add_child(_help)

	_title_layer = ColorRect.new()
	_title_layer.color = Color(0.05, 0.045, 0.04, 0.88)
	_title_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	_title_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_title_layer.visible = false
	add_child(_title_layer)
	var title_box := VBoxContainer.new()
	title_box.set_anchors_preset(Control.PRESET_FULL_RECT)
	title_box.alignment = BoxContainer.ALIGNMENT_CENTER
	_title_layer.add_child(title_box)
	_subtitle = _label(22, Color("d79a63"))
	_subtitle.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_title = _label(64, PAPER)
	_title.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	title_box.add_child(_subtitle)
	title_box.add_child(_title)

	# The blast flash: a red wash and a darker red rim, both fading out.
	_red = ColorRect.new()
	_red.color = Color(0.78, 0.1, 0.05, 0.0)
	_red.set_anchors_preset(Control.PRESET_FULL_RECT)
	_red.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_red)
	_vignette = TextureRect.new()
	var rim := GradientTexture2D.new()
	rim.fill = GradientTexture2D.FILL_RADIAL
	rim.fill_from = Vector2(0.5, 0.5)
	rim.fill_to = Vector2(1.05, 1.05)
	var ramp := Gradient.new()
	ramp.offsets = PackedFloat32Array([0.0, 0.55, 1.0])
	ramp.colors = PackedColorArray([Color(0.5, 0.02, 0.0, 0.0), Color(0.5, 0.02, 0.0, 0.15), Color(0.42, 0.0, 0.0, 0.95)])
	rim.gradient = ramp
	_vignette.texture = rim
	_vignette.stretch_mode = TextureRect.STRETCH_SCALE
	_vignette.set_anchors_preset(Control.PRESET_FULL_RECT)
	_vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	_vignette.modulate.a = 0.0
	add_child(_vignette)

	_flash = ColorRect.new()
	_flash.color = Color(1, 0.97, 0.9, 0.0)
	_flash.set_anchors_preset(Control.PRESET_FULL_RECT)
	_flash.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_flash)
	_fade = ColorRect.new()
	_fade.color = Color(0.03, 0.03, 0.03, 1.0)
	_fade.set_anchors_preset(Control.PRESET_FULL_RECT)
	_fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(_fade)

	Game.party_changed.connect(refresh)
	Game.scrap_changed.connect(refresh)
	refresh()


func refresh() -> void:
	var names := PackedStringArray()
	for id in Game.party:
		names.append(str(DB.party.get(id, {}).get("name", str(id).to_upper())))
	# The leader (who walks in front and uses the field) comes first, marked.
	if names.size() > 1:
		names[0] = "▸ " + names[0]
	_party.text = "  ·  ".join(names)
	_scrap.text = "SCRAP  %d" % Game.scrap


func set_help_visible(on: bool) -> void:
	_help.visible = on


func show_area_name(text: String) -> void:
	if fast or text == "":
		return
	_area_name.text = text
	_area_plate.reset_size()
	var tween := create_tween()
	tween.tween_interval(0.4)
	tween.tween_property(_area_plate, "modulate:a", 1.0, 0.5)
	tween.tween_interval(2.4)
	tween.tween_property(_area_plate, "modulate:a", 0.0, 0.8)


## A paper plate that pops in mid-screen, then goes.
func banner(text: String) -> void:
	_banner_label.text = text
	if fast:
		return
	_banner.visible = true
	_banner.pivot_offset = _banner.size / 2.0
	_banner.modulate.a = 0.0
	_banner.scale = Vector2(0.85, 0.85)
	await get_tree().process_frame
	_banner.offset_left = -_banner.size.x / 2.0
	_banner.offset_right = _banner.size.x / 2.0
	_banner.pivot_offset = _banner.size / 2.0
	var tween := create_tween().set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	tween.tween_property(_banner, "modulate:a", 1.0, 0.18)
	tween.parallel().tween_property(_banner, "scale", Vector2.ONE, 0.3)
	tween.tween_interval(1.5)
	tween.tween_property(_banner, "modulate:a", 0.0, 0.35)
	await tween.finished
	_banner.visible = false


func toast(text: String) -> void:
	_toast.text = text
	if fast:
		return
	if _toast_tween:
		_toast_tween.kill()
	var tween := create_tween()
	_toast_tween = tween
	_toast.modulate.a = 0.0
	tween.tween_property(_toast, "modulate:a", 1.0, 0.2)
	tween.tween_interval(2.0)
	tween.tween_property(_toast, "modulate:a", 0.0, 0.6)


## Menus open over the field: nothing of ours should sit on top of them.
func clear_toast() -> void:
	if _toast_tween:
		_toast_tween.kill()
	_toast.modulate.a = 0.0
	_toast.text = ""


func title_card(title: String, subtitle: String) -> void:
	_title.text = title
	_subtitle.text = subtitle
	if fast:
		return
	_title_layer.visible = true
	_title_layer.modulate.a = 0.0
	var tween := create_tween()
	tween.tween_property(_title_layer, "modulate:a", 1.0, 0.6)
	tween.tween_interval(2.6)
	tween.tween_property(_title_layer, "modulate:a", 0.0, 0.8)
	await tween.finished
	_title_layer.visible = false


func fade_out(time := 0.35) -> void:
	if fast:
		_fade.color.a = 1.0
		return
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 1.0, time)
	await tween.finished


func fade_in(time := 0.45) -> void:
	if fast:
		_fade.color.a = 0.0
		return
	var tween := create_tween()
	tween.tween_property(_fade, "color:a", 0.0, time)
	await tween.finished


func is_faded() -> bool:
	return _fade.color.a > 0.5


func flash(strength := 0.8) -> void:
	if fast:
		return
	_flash.color.a = strength
	create_tween().tween_property(_flash, "color:a", 0.0, 0.3)


## A mine or shell hit the party: a red flash (or ui-audio's overlay).
func blast_flash(strength := 1.0) -> void:
	blast_count += 1
	blast_flashed.emit(strength)
	if _blast_overlay == null and ResourceLoader.exists(BLAST_FLASH_SCENE):
		_blast_overlay = load(BLAST_FLASH_SCENE).instantiate()
		add_child(_blast_overlay)
	if _blast_overlay != null and _blast_overlay.has_method("play"):
		_blast_overlay.play(strength)
		return
	if fast:
		return
	if _blast_tween:
		_blast_tween.kill()
	_red.color.a = 0.45 * strength
	_vignette.modulate.a = strength
	_blast_tween = create_tween().set_parallel(true)
	_blast_tween.tween_property(_red, "color:a", 0.0, 0.45).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	_blast_tween.tween_property(_vignette, "modulate:a", 0.0, 0.9).set_delay(0.15).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_IN)


func _label(size: int, color: Color, outline := true) -> Label:
	var label := Label.new()
	label.add_theme_font_override("font", _font)
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if outline:
		label.add_theme_color_override("font_outline_color", INK)
		label.add_theme_constant_override("outline_size", 8)
	return label
