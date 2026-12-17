extends Control
## Arcade: Binary Blender's game launcher. Shows every game it can find as a
## shelf of covers, launches them and keeps play time.
##
## Keyboard and gamepad: arrows/stick move between covers, Enter/A selects and
## jumps to Play, Esc/B goes back to the covers, F5 refreshes.

const Library := preload("res://library.gd")

const STUDIO := "BINARY BLENDER"
const APP := "ARCADE"

const BG := Color("131518")
const PANEL := Color("1c1f24")
const CARD := Color("24282e")
const CARD_HOVER := Color("2f343b")
const TEXT := Color("ece6da")
const MUTED := Color("8e887d")
const ACCENT := Color("e0812f")
const INK := Color("1a1410")

## Tests point these at their own files before adding the screen, so they never read
## or write this PC's real Arcade settings and play times.
var settings_path := "user://settings.cfg"
var stats_path := "user://stats.cfg"

var _settings := ConfigFile.new()
var _stats := ConfigFile.new()
var _font := SystemFont.new()
var _font_bold := SystemFont.new()
var _all_games: Array = []
var _games: Array = []
var _active_shelf: String = Library.DEFAULT_SHELF
var _shelf_btns := {}   # shelf id -> Button
var _cards: Array = []
var _selected := -1
var _running := {}   # game id -> {"pid": int, "started": float}
var _covers := {}    # cover path -> Texture2D
var _poll := 0.0

var _grid: HFlowContainer
var _empty: Label
var _status: Label
var _detail: Control
var _d_cover: TextureRect
var _d_title: Label
var _d_tagline: Label
var _d_meta: Label
var _d_desc: Label
var _d_stats: Label
var _play: Button
var _play_dev: Button
var _files: Button


func _ready() -> void:
	_settings.load(settings_path)   # a missing file just means defaults
	_stats.load(stats_path)
	# Bahnschrift ships with Windows 10/11 and suits the industrial look.
	var names := PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "sans-serif"])
	_font.font_names = names
	_font_bold.font_names = names
	_font_bold.font_weight = 700
	theme = _make_theme()
	_build_ui()
	refresh_library()


func library_dir() -> String:
	var dir: String = _settings.get_value("paths", "library_dir", "")
	return dir if dir != "" else Library.default_library_dir()


## Settings first, then arcade.cfg beside an installed Arcade.exe, then the
## folder the launcher is running from.
func repo_dir() -> String:
	var dir: String = _settings.get_value("paths", "repo_dir", "")
	if dir != "":
		return dir
	var beside := ConfigFile.new()
	if beside.load(OS.get_executable_path().get_base_dir().path_join("arcade.cfg")) == OK:
		dir = beside.get_value("paths", "repo_dir", "")
		if Library.is_repo(dir):
			return dir
	return Library.detect_repo_dir()


func set_shelf(shelf: String) -> void:
	if not (shelf in Library.SHELVES):
		return
	_active_shelf = shelf
	_rebuild_shelf()


func refresh_library() -> void:
	_all_games = Library.scan(library_dir(), repo_dir())
	_rebuild_shelf()


func _rebuild_shelf() -> void:
	var keep_id := ""
	if _selected >= 0 and _selected < _games.size():
		keep_id = _games[_selected].id
	_games = Library.filter_shelf(_all_games, _active_shelf)
	_update_shelf_tabs()
	for card in _cards:
		card.queue_free()
	_cards.clear()
	for i in _games.size():
		var card := _make_card(_games[i], i)
		_grid.add_child(card)
		_cards.append(card)

	_empty.visible = _games.is_empty()
	if _active_shelf == "kettle-creek":
		_empty.text = "No Kettle Creek games on this shelf yet.\n\nAdd \"shelf\": \"kettle-creek\" to a game's game.json in games\\ to show it here."
	else:
		_empty.text = "No games installed.\n\nInstall one with  tools\\export.ps1 games\\<id> -Install,\nor run Arcade from the repo (Arcade.cmd) to play the games in games\\ from source."
	_detail.visible = not _games.is_empty()
	_status.text = "%d %s   ·   %s" % [_games.size(), "game" if _games.size() == 1 else "games", library_dir()]
	_selected = -1
	if _games.is_empty():
		return
	var index := 0
	for i in _games.size():
		if _games[i].id == keep_id:
			index = i
	_select(index)
	_cards[index].grab_focus.call_deferred()


func _update_shelf_tabs() -> void:
	var labels := {"studio": "Studio", "kettle-creek": "Kettle Creek"}
	for shelf_id in Library.SHELVES:
		if not _shelf_btns.has(shelf_id):
			continue
		var btn: Button = _shelf_btns[shelf_id]
		var count: int = Library.filter_shelf(_all_games, shelf_id).size()
		btn.text = "%s (%d)" % [labels.get(shelf_id, shelf_id), count]
		var active: bool = shelf_id == _active_shelf
		btn.add_theme_stylebox_override("normal", _box(ACCENT if active else CARD, 8, Color.TRANSPARENT, 0, 10))
		btn.add_theme_stylebox_override("hover", _box(ACCENT.lightened(0.1) if active else CARD_HOVER, 8, Color.TRANSPARENT, 0, 10))
		btn.add_theme_stylebox_override("pressed", _box(ACCENT.darkened(0.1) if active else CARD_HOVER, 8, Color.TRANSPARENT, 0, 10))
		for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
			btn.add_theme_color_override(state, INK if active else TEXT)


func _process(delta: float) -> void:
	_poll += delta
	if _poll < 1.0 or _running.is_empty():
		return
	_poll = 0.0
	for id in _running.keys():
		var run: Dictionary = _running[id]
		if OS.is_process_running(run.pid):
			continue
		var seconds := int(Time.get_unix_time_from_system() - float(run.started))
		_stats.set_value(id, "playtime", int(_stats.get_value(id, "playtime", 0)) + seconds)
		_stats.save(stats_path)
		_running.erase(id)
		if _selected >= 0 and _games[_selected].id == id:
			_select(_selected)


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		refresh_library()
	elif event.is_action_pressed("ui_cancel") and _selected >= 0:
		_cards[_selected].grab_focus()


# --- selection and launching -------------------------------------------------

func _select(index: int) -> void:
	_selected = index
	var game: Dictionary = _games[index]
	var installed: bool = game.install_dir != ""
	var dev: bool = game.dev_dir != ""
	_d_cover.texture = _cover(game)
	_d_title.text = game.title
	_d_tagline.text = game.tagline
	_d_tagline.visible = game.tagline != ""
	var where := "Installed" if installed else "From source"
	if installed and dev:
		where = "Installed · source available"
	_d_meta.text = "%s   ·   v%s   ·   %s" % [game.developer, game.version, where]
	_d_desc.text = game.description
	_d_stats.text = _stats_text(game.id)

	var running := _running.has(game.id)
	if running:
		_play.text = "STOP"
	else:
		_play.text = "PLAY" if installed else "PLAY FROM SOURCE"
	_play.disabled = not running and not installed and _dev_godot() == ""
	_play_dev.visible = installed and dev and not running


func _on_play_pressed() -> void:
	if _selected < 0:
		return
	var game: Dictionary = _games[_selected]
	if _running.has(game.id):
		OS.kill(_running[game.id].pid)
		return
	_launch(game, game.install_dir == "")


func _launch(game: Dictionary, use_dev: bool) -> void:
	var godot := _dev_godot()
	var dev_dir: String = game.dev_dir
	if use_dev and godot != "" and not DirAccess.dir_exists_absolute(dev_dir.path_join(".godot")):
		# Godot only loads imported assets; a fresh checkout needs one import pass.
		_status.text = "Preparing %s for its first run..." % game.title
		await get_tree().process_frame
		await get_tree().process_frame
		OS.execute(godot, ["--headless", "--path", dev_dir, "--import"])
	var command := Library.launch_command(game, use_dev, godot)
	if command.is_empty():
		_status.text = "Can't start %s: its files are missing." % game.title
		return
	var pid := OS.create_process(command.path, command.args)
	if pid <= 0:
		_status.text = "Windows wouldn't start %s." % command.path
		return
	var now := Time.get_unix_time_from_system()
	_running[game.id] = {"pid": pid, "started": now}
	_stats.set_value(game.id, "last_played", int(now))
	_stats.save(stats_path)
	_status.text = "Playing %s" % game.title
	_select(_selected)


func _dev_godot() -> String:
	return Library.dev_godot(repo_dir())


func _stats_text(id: String) -> String:
	var seconds := int(_stats.get_value(id, "playtime", 0))
	var last := int(_stats.get_value(id, "last_played", 0))
	if last == 0:
		return "Not played yet"
	var played := "%d min" % (seconds / 60)
	if seconds >= 3600:
		played = "%dh %02dm" % [seconds / 3600, (seconds % 3600) / 60]
	return "Played %s   ·   last played %s" % [played, _ago(last)]


func _ago(unix: int) -> String:
	var days := int((Time.get_unix_time_from_system() - unix) / 86400)
	if days <= 0:
		return "today"
	if days == 1:
		return "yesterday"
	return "%d days ago" % days


# --- building the screen -----------------------------------------------------

func _build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = BG
	bg.set_anchors_preset(PRESET_FULL_RECT)
	add_child(bg)

	var margin := MarginContainer.new()
	margin.set_anchors_preset(PRESET_FULL_RECT)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, 32)
	add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 24)
	margin.add_child(column)

	# Header: studio mark, status, refresh.
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 16)
	column.add_child(header)
	var brand := VBoxContainer.new()
	brand.add_theme_constant_override("separation", -4)
	header.add_child(brand)
	var studio := _label(STUDIO, 13, ACCENT, true)
	var spaced := FontVariation.new()
	spaced.base_font = _font_bold
	spaced.spacing_glyph = 4
	studio.add_theme_font_override("font", spaced)
	brand.add_child(studio)
	brand.add_child(_label(APP, 40, TEXT, true))
	var tabs := HBoxContainer.new()
	tabs.add_theme_constant_override("separation", 8)
	tabs.size_flags_vertical = SIZE_SHRINK_CENTER
	header.add_child(tabs)
	for shelf_id in Library.SHELVES:
		var tbtn := Button.new()
		tbtn.custom_minimum_size = Vector2(138, 38)
		tbtn.add_theme_font_override("font", _font_bold)
		tbtn.add_theme_font_size_override("font_size", 15)
		tbtn.focus_mode = FOCUS_CLICK
		var captured: String = shelf_id
		tbtn.pressed.connect(func(): set_shelf(captured))
		tabs.add_child(tbtn)
		_shelf_btns[shelf_id] = tbtn
	var gap := Control.new()
	gap.size_flags_horizontal = SIZE_EXPAND_FILL
	header.add_child(gap)
	_status = _label("", 13, MUTED)
	_status.size_flags_vertical = SIZE_SHRINK_CENTER
	header.add_child(_status)
	var refresh := Button.new()
	refresh.text = "Refresh"
	refresh.size_flags_vertical = SIZE_SHRINK_CENTER
	refresh.focus_mode = FOCUS_CLICK
	refresh.pressed.connect(refresh_library)
	header.add_child(refresh)

	var body := HBoxContainer.new()
	body.size_flags_vertical = SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 28)
	column.add_child(body)

	# The shelf.
	var scroll := ScrollContainer.new()
	scroll.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	var shelf := VBoxContainer.new()
	shelf.size_flags_horizontal = SIZE_EXPAND_FILL
	scroll.add_child(shelf)
	_grid = HFlowContainer.new()
	_grid.size_flags_horizontal = SIZE_EXPAND_FILL
	_grid.add_theme_constant_override("h_separation", 20)
	_grid.add_theme_constant_override("v_separation", 20)
	shelf.add_child(_grid)
	_empty = _label("No games installed.\n\nInstall one with  tools\\export.ps1 games\\<id> -Install,\nor run Arcade from the repo (Arcade.cmd) to play the games in games\\ from source.", 16, MUTED)
	shelf.add_child(_empty)

	# The details panel.
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(440, 0)
	panel.add_theme_stylebox_override("panel", _box(PANEL, 14, Color.TRANSPARENT, 0, 26))
	body.add_child(panel)
	_detail = panel
	var detail := VBoxContainer.new()
	detail.add_theme_constant_override("separation", 14)
	panel.add_child(detail)

	var top := HBoxContainer.new()
	top.add_theme_constant_override("separation", 20)
	detail.add_child(top)
	_d_cover = TextureRect.new()
	_d_cover.custom_minimum_size = Vector2(150, 225)
	_d_cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	_d_cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	top.add_child(_d_cover)
	var info := VBoxContainer.new()
	info.size_flags_horizontal = SIZE_EXPAND_FILL
	info.add_theme_constant_override("separation", 8)
	top.add_child(info)
	_d_title = _wrapped(_label("", 30, TEXT, true))
	info.add_child(_d_title)
	_d_tagline = _wrapped(_label("", 16, ACCENT))
	info.add_child(_d_tagline)
	_d_meta = _wrapped(_label("", 13, MUTED))
	info.add_child(_d_meta)

	_d_desc = _wrapped(_label("", 16, TEXT))
	_d_desc.size_flags_vertical = SIZE_EXPAND_FILL
	detail.add_child(_d_desc)
	_d_stats = _label("", 13, MUTED)
	detail.add_child(_d_stats)

	_play = Button.new()
	_play.custom_minimum_size = Vector2(0, 60)
	_play.add_theme_font_override("font", _font_bold)
	_play.add_theme_font_size_override("font_size", 22)
	_play.add_theme_stylebox_override("normal", _box(ACCENT, 8))
	_play.add_theme_stylebox_override("hover", _box(ACCENT.lightened(0.12), 8))
	_play.add_theme_stylebox_override("pressed", _box(ACCENT.darkened(0.15), 8))
	_play.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, 8, TEXT, 3))
	_play.add_theme_stylebox_override("disabled", _box(CARD, 8))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		_play.add_theme_color_override(state, INK)
	_play.pressed.connect(_on_play_pressed)
	detail.add_child(_play)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 10)
	detail.add_child(row)
	_play_dev = Button.new()
	_play_dev.text = "Play from source"
	_play_dev.size_flags_horizontal = SIZE_EXPAND_FILL
	_play_dev.pressed.connect(func(): _launch(_games[_selected], true))
	row.add_child(_play_dev)
	_files = Button.new()
	_files.text = "Show files"
	_files.size_flags_horizontal = SIZE_EXPAND_FILL
	_files.pressed.connect(_on_files_pressed)
	row.add_child(_files)


func _on_files_pressed() -> void:
	var game: Dictionary = _games[_selected]
	var dir: String = game.install_dir if game.install_dir != "" else game.dev_dir
	OS.shell_open(dir)


func _make_card(game: Dictionary, index: int) -> Button:
	var card := Button.new()
	card.custom_minimum_size = Vector2(200, 356)
	card.add_theme_stylebox_override("normal", _box(CARD, 10))
	card.add_theme_stylebox_override("hover", _box(CARD_HOVER, 10))
	card.add_theme_stylebox_override("pressed", _box(CARD_HOVER, 10))
	card.add_theme_stylebox_override("focus", _box(Color.TRANSPARENT, 10, ACCENT, 3))

	var cover := TextureRect.new()
	cover.texture = _cover(game)
	cover.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	cover.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	cover.position = Vector2(8, 8)
	cover.size = Vector2(184, 276)
	card.add_child(cover)

	var title := _label(game.title, 17, TEXT, true)
	title.position = Vector2(12, 294)
	title.size = Vector2(176, 24)
	title.clip_text = true
	title.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	card.add_child(title)
	var where := "Installed" if game.install_dir != "" else "Source"
	var sub := _label("%s · v%s" % [where, game.version], 13, MUTED)
	sub.position = Vector2(12, 320)
	sub.size = Vector2(176, 20)
	card.add_child(sub)
	for child in card.get_children():
		child.mouse_filter = MOUSE_FILTER_IGNORE

	card.focus_entered.connect(_select.bind(index))
	card.pressed.connect(func():
		_select(index)
		_play.grab_focus())
	card.gui_input.connect(func(event: InputEvent):
		if event is InputEventMouseButton and event.double_click and event.button_index == MOUSE_BUTTON_LEFT:
			_on_play_pressed())
	return card


func _cover(game: Dictionary) -> Texture2D:
	var path: String = game.get("cover_path", "")
	if _covers.has(path):
		return _covers[path]
	var texture: Texture2D = null
	if path != "" and FileAccess.file_exists(path):
		var image := Image.new()
		var err := OK
		if path.get_extension().to_lower() == "svg":
			err = image.load_svg_from_buffer(FileAccess.get_file_as_bytes(path), 1.0)
		else:
			err = image.load(path)
		if err == OK:
			texture = ImageTexture.create_from_image(image)
	if texture == null:
		var gradient := Gradient.new()
		gradient.set_color(0, Color(game.accent).darkened(0.25))
		gradient.set_color(1, BG)
		var placeholder := GradientTexture2D.new()
		placeholder.gradient = gradient
		placeholder.width = 64
		placeholder.height = 96
		placeholder.fill_to = Vector2(0, 1)
		texture = placeholder
	_covers[path] = texture
	return texture


func _make_theme() -> Theme:
	var t := Theme.new()
	t.default_font = _font
	t.default_font_size = 16
	t.set_color("font_color", "Label", TEXT)
	t.set_stylebox("normal", "Button", _box(CARD, 8, Color.TRANSPARENT, 0, 12))
	t.set_stylebox("hover", "Button", _box(CARD_HOVER, 8, Color.TRANSPARENT, 0, 12))
	t.set_stylebox("pressed", "Button", _box(CARD_HOVER.lightened(0.1), 8, Color.TRANSPARENT, 0, 12))
	t.set_stylebox("focus", "Button", _box(Color.TRANSPARENT, 8, ACCENT, 2, 12))
	t.set_stylebox("disabled", "Button", _box(CARD.darkened(0.2), 8, Color.TRANSPARENT, 0, 12))
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color", "font_hover_pressed_color"]:
		t.set_color(state, "Button", TEXT)
	t.set_color("font_disabled_color", "Button", MUTED)
	return t


func _box(color: Color, radius := 8, border := Color.TRANSPARENT, border_width := 0, pad := 10) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = color
	box.draw_center = color.a > 0.0
	box.set_corner_radius_all(radius)
	box.border_color = border
	box.set_border_width_all(border_width)
	box.set_content_margin_all(pad)
	return box


func _label(text: String, size: int, color: Color, bold := false) -> Label:
	var label := Label.new()
	label.text = text
	label.add_theme_font_size_override("font_size", size)
	label.add_theme_color_override("font_color", color)
	if bold:
		label.add_theme_font_override("font", _font_bold)
	return label


func _wrapped(label: Label) -> Label:
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label
