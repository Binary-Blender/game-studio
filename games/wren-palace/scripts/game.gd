extends Control
## The play screen: the scene's picture on the left with the moment buttons, the drift
## meter, the compass and what you carry under it; the page of text on the right, where
## every highlighted word is a link. Clicking a word opens a short menu of what you can do
## with it; clicking a carried thing and choosing Use makes the next click use it on
## something. Every click becomes one World action (scripts/story/world.gd), and the story
## is saved after each one. Everything is laid out by hand in _layout() on resize.

signal to_title

const Style := preload("res://scripts/ui/style.gd")
const World := preload("res://scripts/story/world.gd")
const MapView := preload("res://scripts/ui/map_view.gd")
const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
const FADE := 0.6
## The compass: direction -> [its button's text, its cell in a 4 x 3 grid].
const COMPASS := {
	"north": ["N", Vector2i(1, 0)], "west": ["W", Vector2i(0, 1)], "east": ["E", Vector2i(2, 1)],
	"south": ["S", Vector2i(1, 2)], "up": ["Up", Vector2i(3, 0)], "down": ["Down", Vector2i(3, 2)],
}

var world: World
## A carried item picked up to use on the next thing clicked, or "".
var holding := ""
## The card shown over the screen (map, journal, menu, settings, the end), or null.
var overlay: Control

var pic: TextureRect
var pic_old: TextureRect
var pic_frame: Panel
var page: RichTextLabel
var page_panel: PanelContainer
var status: Label
var layer_buttons := {}
var drift_meter: Control
var drift_label: Label
var compass := {}
var compass_box: Control
var carry_label: Label
var carry_box: HFlowContainer
var look_button: Button
var quill_button: Button
var top_buttons: HBoxContainer
var verb_menu: PopupMenu
## What the open verb menu is about: the thing's id and the verbs in menu order.
var menu_target := ""
var menu_verbs: Array = []
var _image := ""


func start(w: World) -> void:
	world = w
	theme = Style.theme()
	set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	_build()
	resized.connect(_layout)
	_layout()
	refresh(true)


func _build() -> void:
	var bg := ColorRect.new()
	bg.color = Style.INK
	bg.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	bg.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(bg)
	pic_frame = Panel.new()
	pic_frame.add_theme_stylebox_override("panel", Style.box(Style.PANEL_DARK, 6, Style.GOLD.darkened(0.6), 1, 0))
	pic_frame.clip_contents = true
	pic_frame.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(pic_frame)
	for i in 2:
		var t := TextureRect.new()
		t.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
		t.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
		t.mouse_filter = MOUSE_FILTER_IGNORE
		pic_frame.add_child(t)
		if i == 0:
			pic_old = t
		else:
			pic = t

	for lay: String in World.LAYERS:
		var b := Style.button(World.LAYERS[lay].name, Vector2(104, 46), 20)
		b.toggle_mode = true
		b.tooltip_text = "Come back up to the present moment." if lay == World.NOW else "Dive into the past of this place."
		b.pressed.connect(func() -> void: _on_layer(lay))
		add_child(b)
		layer_buttons[lay] = b
	drift_meter = Control.new()
	drift_meter.custom_minimum_size = Vector2(150, 14)
	drift_meter.mouse_filter = MOUSE_FILTER_PASS
	drift_meter.tooltip_text = "Drift: time-sickness. It rises each turn you spend in the past and falls in the Now. When it's full you're pulled back up, and memory-things you took slip back to where they were."
	drift_meter.draw.connect(_draw_drift)
	add_child(drift_meter)
	drift_label = Style.label("", 16, Style.MUTED)
	add_child(drift_label)
	look_button = Style.button("Look around", Vector2(140, 46), 18)
	look_button.tooltip_text = "Describe this place again."
	look_button.pressed.connect(func() -> void: act({"do": "look"}))
	add_child(look_button)
	quill_button = Style.button("Ask Quill", Vector2(130, 46), 18)
	quill_button.tooltip_text = "Quill knows the house. Ask for a hint."
	quill_button.pressed.connect(func() -> void: act({"do": "hint"}))
	add_child(quill_button)

	compass_box = Control.new()
	compass_box.mouse_filter = MOUSE_FILTER_IGNORE
	add_child(compass_box)
	for dir: String in COMPASS:
		var b := Style.button(COMPASS[dir][0], Vector2(52, 44), 17)
		b.tooltip_text = "Go " + dir
		b.pressed.connect(func() -> void: act({"do": "go", "dir": dir}))
		compass_box.add_child(b)
		compass[dir] = b
	carry_label = Style.label("You carry", 16, Style.MUTED, "italic")
	add_child(carry_label)
	carry_box = HFlowContainer.new()
	carry_box.add_theme_constant_override("h_separation", 8)
	carry_box.add_theme_constant_override("v_separation", 8)
	add_child(carry_box)

	top_buttons = HBoxContainer.new()
	top_buttons.add_theme_constant_override("separation", 8)
	add_child(top_buttons)
	for entry: Array in [["Map", show_map, ""], ["Journal", show_journal, ""], ["Menu", show_menu, "back"]]:
		var b := Style.button(entry[0], Vector2(108, 44), 18)
		b.pressed.connect(entry[1])
		if entry[2] != "":
			b.set_meta("shortcut", entry[2])
		top_buttons.add_child(b)
	page_panel = PanelContainer.new()
	page_panel.add_theme_stylebox_override("panel", Style.box(Style.PANEL, 8, Style.GOLD.darkened(0.6), 1, 18))
	add_child(page_panel)
	page = RichTextLabel.new()
	page.bbcode_enabled = true
	page.scroll_active = true
	page.selection_enabled = false
	page.meta_underlined = false
	page.meta_clicked.connect(func(meta: Variant) -> void: click_link(str(meta)))
	page.mouse_default_cursor_shape = Control.CURSOR_ARROW
	page.meta_hover_started.connect(func(_m: Variant) -> void: page.mouse_default_cursor_shape = Control.CURSOR_POINTING_HAND)
	page.meta_hover_ended.connect(func(_m: Variant) -> void: page.mouse_default_cursor_shape = Control.CURSOR_ARROW)
	page_panel.add_child(page)
	status = Style.label("", 16, Style.MUTED, "italic")
	status.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	add_child(status)

	verb_menu = PopupMenu.new()
	verb_menu.theme = theme
	verb_menu.id_pressed.connect(func(i: int) -> void: choose_verb(i))
	add_child(verb_menu)


func _layout() -> void:
	var s := size
	var m := 16.0
	var right_w := clampf(s.x * 0.40, 470.0, 680.0)
	var left_w := s.x - right_w - m * 3.0
	var pic_h := minf(left_w * 768.0 / 1344.0, s.y - 250.0)
	pic_frame.position = Vector2(m, m)
	pic_frame.size = Vector2(left_w, pic_h)
	for t: TextureRect in [pic, pic_old]:
		t.position = Vector2.ZERO
		t.size = pic_frame.size
	# The row under the picture: moments, drift; Look and Quill at its right end.
	var y := m + pic_h + 12.0
	var x := m
	for lay: String in World.LAYERS:
		var b: Button = layer_buttons[lay]
		b.position = Vector2(x, y)
		b.size = b.custom_minimum_size
		x += b.size.x + 8.0
	drift_label.position = Vector2(x + 10.0, y + 2.0)
	drift_meter.position = Vector2(x + 10.0, y + 28.0)
	drift_meter.size = drift_meter.custom_minimum_size
	quill_button.size = quill_button.custom_minimum_size
	quill_button.position = Vector2(m + left_w - quill_button.size.x, y)
	look_button.size = look_button.custom_minimum_size
	look_button.position = Vector2(quill_button.position.x - 8.0 - look_button.size.x, y)
	# Under that: the compass, then what you carry.
	y += 58.0
	compass_box.position = Vector2(m, y)
	compass_box.size = Vector2(4 * 58.0, 3 * 48.0)
	for dir: String in compass:
		var cell: Vector2i = COMPASS[dir][1]
		var b: Button = compass[dir]
		b.size = b.custom_minimum_size
		b.position = Vector2(cell.x * 58.0 + (12.0 if cell.x == 3 else 0.0), cell.y * 48.0)
	var carry_x := m + compass_box.size.x + 36.0
	carry_label.position = Vector2(carry_x, y)
	carry_box.position = Vector2(carry_x, y + 28.0)
	carry_box.size = Vector2(m + left_w - carry_x, s.y - y - 28.0 - m)
	# The right column: buttons on top, the page, the status line.
	var rx := m * 2.0 + left_w
	top_buttons.size = top_buttons.get_combined_minimum_size()
	top_buttons.position = Vector2(s.x - m - top_buttons.size.x, m)
	page_panel.position = Vector2(rx, m + 56.0)
	page_panel.size = Vector2(right_w, s.y - m * 2.0 - 56.0 - 52.0)
	status.position = Vector2(rx + 4.0, s.y - m - 46.0)
	status.size = Vector2(right_w - 8.0, 46.0)


# --- one action -------------------------------------------------------------------------------

## Does one action, plays its sounds, saves, and updates the screen.
func act(action: Dictionary) -> void:
	if world.ended != "":
		return
	world.do_action(action)
	var audio: Node = get_tree().root.get_node_or_null("Audio")
	if audio != null:
		for id: String in world.sounds:
			audio.play(id)
		if world.sounds.is_empty():
			audio.play("page")
	get_tree().root.get_node("Saves").save_story(world.to_dict())
	refresh(world.scene_changed)
	if world.ended != "":
		show_end()


## A link in the page was clicked: an exit ("g:north") goes; a thing ("t:clock") is used
## with what you're holding, or opens its verb menu (or, with only one verb, just does it).
func click_link(meta: String) -> void:
	if overlay != null:
		return
	if meta.begins_with("g:"):
		act({"do": "go", "dir": meta.substr(2)})
		return
	var id := meta.substr(2)
	if holding != "":
		var item := holding
		set_holding("")
		act({"do": "use", "item": item, "id": id})
		return
	open_verbs(id)


## Opens the menu of what you can do with a thing, at the mouse.
func open_verbs(id: String) -> void:
	var verbs := world.verbs_for(id)
	if verbs.is_empty():
		act({"do": "verb", "verb": "look", "id": id})
		return
	if verbs.size() == 1:
		act({"do": "verb", "verb": verbs[0], "id": id})
		return
	menu_target = id
	menu_verbs = verbs
	verb_menu.clear()
	var name := world.name_of(id)
	verb_menu.add_separator(name.substr(0, 1).to_upper() + name.substr(1))
	for i in verbs.size():
		var label := world.verb_label(verbs[i])
		verb_menu.add_item(label + ("…" if verbs[i] == "use" else ""), i)
	if DisplayServer.get_name() != "headless":
		verb_menu.reset_size()
		var at := get_global_mouse_position() + Vector2(8, 8)
		var limit := get_viewport_rect().size - Vector2(verb_menu.size) - Vector2(8, 8)
		verb_menu.position = Vector2i(at.clamp(Vector2.ZERO, limit))
		verb_menu.popup()


## A verb chosen from the open menu (by its index in menu_verbs).
func choose_verb(index: int) -> void:
	if index < 0 or index >= menu_verbs.size():
		return
	var verb: String = menu_verbs[index]
	var id := menu_target
	verb_menu.hide()
	if verb == "use":
		set_holding(id)
		return
	act({"do": "verb", "verb": verb, "id": id})


## Picks up a carried thing to use on the next click, or puts it away ("").
func set_holding(id: String) -> void:
	holding = id
	_refresh_carry()
	_refresh_status()


func _on_layer(lay: String) -> void:
	set_holding("")
	if lay == world.layer:
		layer_buttons[lay].button_pressed = true
		return
	act({"do": "shift", "layer": lay})


func _gui_input(event: InputEvent) -> void:
	# A right-click anywhere puts down what you were about to use.
	if event is InputEventMouseButton and event.pressed and event.button_index == MOUSE_BUTTON_RIGHT and holding != "":
		set_holding("")
		accept_event()


# --- showing the state ------------------------------------------------------------------------

func refresh(scene := false) -> void:
	if scene or _image != world.image():
		_show_picture(world.image())
	_render_page()
	var known := world.layers_known()
	for lay: String in layer_buttons:
		var b: Button = layer_buttons[lay]
		b.visible = lay in known and known.size() > 1
		b.set_pressed_no_signal(lay == world.layer)
	var diving := known.size() > 1
	drift_meter.visible = diving
	drift_label.visible = diving
	drift_label.text = "Drift %d / %d" % [world.drift, world.drift_max()]
	drift_meter.queue_redraw()
	var dirs := world.directions()
	for dir: String in compass:
		var b: Button = compass[dir]
		b.visible = dir in dirs
		var open := world.exits().has(dir)
		b.modulate = Color.WHITE if open else Color(1, 1, 1, 0.45)
		b.tooltip_text = ("Go " + dir) if open else ("Go %s (the way looks blocked)" % dir)
	quill_button.visible = world.flags.has("met_quill")
	_refresh_carry()
	_refresh_status()


func _show_picture(id: String) -> void:
	_image = id
	var path := "res://art/scenes/%s.jpg" % id
	var tex: Texture2D = load(path) if ResourceLoader.exists(path) else null
	var calm: bool = get_tree().root.get_node("Settings").calm
	pic_old.texture = pic.texture
	pic_old.modulate.a = 1.0
	pic.texture = tex
	if calm or pic_old.texture == null or not is_inside_tree():
		pic.modulate.a = 1.0
		pic_old.texture = null
		return
	pic.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(pic, "modulate:a", 1.0, FADE)
	tw.tween_callback(func() -> void: pic_old.texture = null)


static var _strip := RegEx.create_from_string("\\[/?(url|color)[^\\]]*\\]")

## The page: what's happened since you arrived here is live (its links work); older
## entries are dimmed, links and all. Scrolls so the newest entry starts in view.
func _render_page() -> void:
	var log: Array = world.log
	var live_from := log.size()
	while live_from > 0 and str(log[live_from - 1].get("at", "")) == world.here():
		live_from -= 1
	var parts := PackedStringArray()
	var newest_line := 0
	var lines := 0
	for i in log.size():
		var e: Dictionary = log[i]
		var text := str(e.text)
		var chunk := ""
		if str(e.echo) != "":
			chunk = "[color=#7d8398][i]› %s[/i][/color]\n" % e.echo
		if i < live_from:
			chunk += "[color=#747a8c]%s[/color]" % _strip.sub(text, "", true)
		else:
			chunk += text
		if i == log.size() - 1:
			newest_line = lines
		parts.append(chunk)
		lines += chunk.count("\n") + 2
	page.text = "\n\n".join(parts).replace("[font_size=%d]" % World.HEADING_SIZE, "[font_size=%d]" % Style.px(World.HEADING_SIZE))
	_scroll_to.call_deferred(newest_line)


func _scroll_to(paragraph: int) -> void:
	if not is_inside_tree():
		return
	await get_tree().process_frame
	if is_instance_valid(page):
		page.scroll_to_paragraph(paragraph)


func _refresh_carry() -> void:
	for c in carry_box.get_children():
		c.queue_free()
	for id: String in world.inventory:
		var item: Dictionary = world.data.items[id]
		var b := Style.button(str(item.name), Vector2(0, 42), 17)
		b.toggle_mode = true
		b.set_pressed_no_signal(id == holding)
		if item.get("memory", false):
			b.add_theme_color_override("font_color", Style.THEN)
			b.add_theme_color_override("font_hover_color", Style.THEN.lightened(0.2))
			b.tooltip_text = "A memory-thing, taken from another moment. Drift too far and it slips back."
		b.pressed.connect(func() -> void: click_item(id))
		b.set_meta("item", id)
		carry_box.add_child(b)


## A carried thing was clicked: with something held, use the held thing on it (or put it
## down if it's the same); otherwise its verb menu.
func click_item(id: String) -> void:
	if holding == id:
		set_holding("")
		return
	if holding != "":
		var item := holding
		set_holding("")
		act({"do": "use", "item": item, "id": id})
		return
	open_verbs(id)
	_refresh_carry()


func _refresh_status() -> void:
	if holding != "":
		status.text = "Using %s: click what to use it on. Right-click, or click it again, to stop." % world.the(holding)
		status.add_theme_color_override("font_color", Style.GOLD)
	else:
		status.text = "Click a highlighted word to see what you can do with it."
		status.add_theme_color_override("font_color", Style.MUTED)


func _draw_drift() -> void:
	var r := Rect2(Vector2.ZERO, drift_meter.size)
	drift_meter.draw_rect(r, Style.PANEL_DARK)
	var frac := clampf(float(world.drift) / world.drift_max(), 0.0, 1.0)
	var warn := world.drift >= world.drift_max() - World.WARN_AT
	drift_meter.draw_rect(Rect2(r.position, Vector2(r.size.x * frac, r.size.y)), Style.DRIFT if warn else Style.DRIFT.darkened(0.25))
	drift_meter.draw_rect(r, Style.MUTED.darkened(0.4), false, 1.0)


# --- cards ------------------------------------------------------------------------------------

func close_overlay() -> void:
	if overlay != null:
		overlay.queue_free()
		overlay = null


func _open(dim: Control) -> void:
	close_overlay()
	set_holding("")
	overlay = dim
	add_child(dim)


func show_map() -> void:
	var made := Style.card("Map", 900)
	var column: VBoxContainer = made[1]
	column.add_child(Style.label("Places you've visited. Click one to walk there (some ways are only open in another moment).", 17, Style.MUTED, "italic"))
	var view := MapView.new()
	view.world = world
	view.custom_minimum_size = Vector2(840, 300)
	view.room_clicked.connect(func(id: String) -> void:
		close_overlay()
		act({"do": "travel", "room": id}))
	column.add_child(view)
	var close := Style.primary("Close")
	close.pressed.connect(close_overlay)
	column.add_child(close)
	_open(made[0])


func show_journal() -> void:
	var made := Style.card("Journal", 700)
	var column: VBoxContainer = made[1]
	var moments := world.layers_known().map(func(l: String) -> String: return World.LAYERS[l].name)
	column.add_child(Style.label("Memories reclaimed: %d of %d.   Moments you can reach: %s." % [world.reclaimed.size(), int(world.data.get("reclaim_total", 0)), ", ".join(moments)], 17, Style.GOLD))
	var scroll := ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(640, 380)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var notes := RichTextLabel.new()
	notes.bbcode_enabled = true
	notes.fit_content = true
	notes.custom_minimum_size = Vector2(620, 0)
	notes.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var out := PackedStringArray()
	for id: String in world.notes:
		var note: Dictionary = world.data.notes[id]
		out.append("[b][color=#e8b867]%s[/color][/b]\n%s" % [note.title, note.text])
	notes.text = "\n\n".join(out)
	scroll.add_child(notes)
	var close := Style.primary("Close")
	close.pressed.connect(close_overlay)
	column.add_child(close)
	_open(made[0])


func show_menu() -> void:
	var made := Style.card("Paused", 420)
	var column: VBoxContainer = made[1]
	column.add_child(Style.label("Your story is saved after everything you do.", 17, Style.MUTED, "italic"))
	var resume := Style.primary("Resume", Vector2(360, 56))
	resume.pressed.connect(close_overlay)
	column.add_child(resume)
	var settings := Style.button("Settings", Vector2(360, 52))
	settings.pressed.connect(show_settings)
	column.add_child(settings)
	var title := Style.button("Title screen", Vector2(360, 52))
	title.pressed.connect(func() -> void: to_title.emit())
	column.add_child(title)
	var quit := Style.button("Quit", Vector2(360, 52))
	quit.pressed.connect(func() -> void: get_tree().root.get_node("Audio").quit_game())
	column.add_child(quit)
	_open(made[0])


func show_settings() -> void:
	close_overlay()
	var panel := SettingsPanel.new()
	panel.closed.connect(func(rebuild: bool) -> void:
		overlay = null
		if rebuild:
			theme = Style.theme()
			verb_menu.theme = theme
			refresh(true)
		show_menu())
	overlay = panel
	add_child(panel)


func show_end() -> void:
	close_overlay()
	var holder := Control.new()
	holder.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	holder.mouse_filter = MOUSE_FILTER_STOP
	var below := TextureRect.new()
	below.texture = load("res://art/scenes/below.jpg")
	below.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	below.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	below.set_anchors_and_offsets_preset(PRESET_FULL_RECT)
	holder.add_child(below)
	var made := Style.card("End of the first part", 640)
	(made[0] as ColorRect).color = Color(0.02, 0.03, 0.06, 0.45)
	var column: VBoxContainer = made[1]
	var text := Style.label("You fall into the violet dark under Wren House, with Quill tumbling after you.\n\nThe Compost, the forgotten wilderness below the palace, comes in the next part of the story.", 20)
	text.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	text.custom_minimum_size = Vector2(580, 0)
	column.add_child(text)
	column.add_child(Style.label("Memories reclaimed: %d of %d" % [world.reclaimed.size(), int(world.data.get("reclaim_total", 0))], 20, Style.GOLD))
	var back := Style.primary("Back to the title", Vector2(300, 56))
	back.pressed.connect(func() -> void: to_title.emit())
	column.add_child(back)
	holder.add_child(made[0])
	if not get_tree().root.get_node("Settings").calm:
		holder.modulate.a = 0.0
		create_tween().tween_property(holder, "modulate:a", 1.0, 1.5)
	overlay = holder
	add_child(holder)


## Esc: close the open card (the settings panel handles its own), else open the menu.
func back() -> void:
	if overlay is SettingsPanel:
		return
	if holding != "":
		set_holding("")
	elif overlay != null and world.ended == "":
		close_overlay()
	elif overlay == null:
		show_menu()
