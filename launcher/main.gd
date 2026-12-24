extends Control
## Arcade: Binary Blender's game launcher. Shows every game it can find as a
## shelf of covers, launches them and keeps play time. Games in the studio's store
## (shop.gd) install, update and uninstall from here, and Arcade updates itself.
##
## Keyboard and gamepad: arrows/stick move between covers, Enter/A selects and
## jumps to Play, Esc/B goes back to the covers, F5 checks for updates.

const Library := preload("res://library.gd")
const Shop := preload("res://shop.gd")
const Store := preload("res://store.gd")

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

const EMPTY := "No games here yet.\n\nConnect to the internet and press Check for updates to see the studio's games."
const CHECK_EVERY_SEC := 3600.0

## Tests point these at their own files before adding the screen, so they never read
## or write this PC's real Arcade settings and play times.
var settings_path := "user://settings.cfg"
var stats_path := "user://stats.cfg"
var store_dir := "user://store"
## A second copy of Arcade leaves this file, and the first one comes to the front.
var show_path := "user://show-window"
## Off for tests and headless runs, which must not touch the network or this PC's games.
var online := DisplayServer.get_name() != "headless"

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
var _shop: Shop
var _since_check := 0.0
var _problems := {}  # game id -> why its last install failed
var _setup := ""     # the new Arcade's installer, once it's here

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
var _update: Button
var _remove: Button
var _bar: ProgressBar
var _note: Label
var _auto: CheckButton
var _arcade_update: Button
var _confirm: ConfirmationDialog


func _ready() -> void:
	var catalog_url := _read_arguments()
	if online and not OS.has_feature("editor") and await _hand_over():
		get_tree().quit()
		return
	_settings.load(settings_path)   # a missing file just means defaults
	_stats.load(stats_path)
	# Bahnschrift ships with Windows 10/11 and suits the industrial look.
	var names := PackedStringArray(["Bahnschrift", "Segoe UI", "Noto Sans", "sans-serif"])
	_font.font_names = names
	_font_bold.font_names = names
	_font_bold.font_weight = 700
	theme = _make_theme()
	_build_ui()
	_shop = Shop.new()
	_shop.cache_dir = store_dir
	_shop.library_dir = library_dir()
	if catalog_url != "":
		_shop.catalog_url = catalog_url
		_shop.sources = [catalog_url.get_base_dir() + "/"]
	add_child(_shop)
	_shop.catalog_changed.connect(_on_catalog_changed)
	_shop.cover_ready.connect(_on_cover_ready)
	_shop.changed.connect(_on_shop_changed)
	_shop.finished.connect(_on_shop_finished)
	_shop.arcade_ready.connect(func(path: String): _setup = path)
	if online:
		_shop.tidy()
		Store.repair(library_dir())
	refresh_library()
	if online:
		_shop.check()


## For trying Arcade out without touching this PC's real one (after a bare "--"):
##   --profile=<dir>   settings, play times, downloads and library all in <dir>
##   --store=<url>     another catalog, on this PC only
##   --minimized       start out of the way (used when Windows starts Arcade)
func _read_arguments() -> String:
	var catalog_url := ""
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--profile="):
			var dir := arg.trim_prefix("--profile=").replace("\\", "/")
			DirAccess.make_dir_recursive_absolute(dir)
			settings_path = dir.path_join("settings.cfg")
			stats_path = dir.path_join("stats.cfg")
			store_dir = dir.path_join("store")
			show_path = dir.path_join("show-window")
			_settings.set_value("paths", "library_dir", dir.path_join("Library"))
		elif arg.begins_with("--store=http://127.0.0.1:"):
			catalog_url = arg.trim_prefix("--store=")
		elif arg == "--minimized" and online:
			get_window().mode = Window.MODE_MINIMIZED
	return catalog_url


## True if another Arcade is already open and has come to the front instead. The open
## one deletes the file; if nobody does, it was left by a crash and this one carries on.
func _hand_over() -> bool:
	var file := FileAccess.open(show_path, FileAccess.WRITE)
	if file == null:
		return false
	file.close()
	for i in 12:
		await get_tree().create_timer(0.1).timeout
		if not FileAccess.file_exists(show_path):
			return true
	DirAccess.remove_absolute(show_path)
	return false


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
	_covers.clear()   # an updated game may have a new cover at the same path
	_all_games = Store.merge(Library.scan(library_dir(), repo_dir()), _shop.catalog, _shop.covers_dir())
	_rebuild_shelf()


func _on_refresh_pressed() -> void:
	_problems.clear()
	refresh_library()
	if not online:
		return
	_status.text = "Checking for updates..."
	_since_check = 0.0
	if not await _shop.check():
		_status.text = "Can't reach the store. Your installed games still work."


func _on_catalog_changed() -> void:
	refresh_library()
	_auto_update()


func _on_cover_ready() -> void:
	refresh_library()


func _auto_update() -> void:
	if not online:
		return
	if _can_update_arcade() and _setup == "":
		_shop.fetch_arcade()
	if not _auto.button_pressed:
		return
	for game in _all_games:
		if Store.has_update(game) and not _running.has(game.id) and not _problems.has(game.id):
			_shop.install(game.store)


## Only the copy the installer put there replaces itself, not one run from the repo.
func _can_update_arcade() -> bool:
	var home := Library.default_library_dir().get_base_dir().path_join("Arcade")
	var here := OS.get_executable_path().replace("\\", "/").get_base_dir()
	return not OS.has_feature("editor") and here.to_lower() == home.to_lower() \
		and not _shop.catalog.arcade.is_empty() \
		and Store.is_newer(_shop.catalog.arcade.version, ProjectSettings.get_setting("application/config/version"))


func _on_arcade_update_pressed() -> void:
	if OS.create_process(_setup, ["/VERYSILENT", "/SUPPRESSMSGBOXES", "/NORESTART", "/UPDATE=1"]) > 0:
		get_tree().quit()
	else:
		_status.text = "Windows wouldn't start the update."


func _on_shop_changed(id: String) -> void:
	if _selected >= 0 and _selected < _games.size() and _games[_selected].id == id:
		_show_actions()


func _on_shop_finished(id: String, problem: String) -> void:
	if id == Shop.ARCADE:
		_arcade_update.visible = _setup != ""
		return
	if problem == "":
		_problems.erase(id)
	else:
		_problems[id] = problem
	refresh_library()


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
		_empty.text = EMPTY
	_detail.visible = not _games.is_empty()
	_status.text = "%d %s" % [_games.size(), "game" if _games.size() == 1 else "games"]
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
	_since_check += delta
	if _poll < 0.5 or _shop == null:
		return
	_poll = 0.0
	if online and FileAccess.file_exists(show_path):
		DirAccess.remove_absolute(show_path)
		if get_window().mode == Window.MODE_MINIMIZED:
			get_window().mode = Window.MODE_WINDOWED
		get_window().grab_focus()
	if online and _since_check > CHECK_EVERY_SEC:
		_since_check = 0.0
		_problems.clear()
		_shop.check()
	for id in _running.keys():
		var run: Dictionary = _running[id]
		if OS.is_process_running(run.pid):
			continue
		var seconds := int(Time.get_unix_time_from_system() - float(run.started))
		_stats.set_value(id, "playtime", int(_stats.get_value(id, "playtime", 0)) + seconds)
		_stats.save(stats_path)
		_running.erase(id)
		_problems.erase(id)
		if _selected >= 0 and _games[_selected].id == id:
			_select(_selected)
		_auto_update()   # an update may have been waiting for the game to close


func _unhandled_input(event: InputEvent) -> void:
	if event is InputEventKey and event.pressed and event.keycode == KEY_F5:
		_on_refresh_pressed()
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
	var where := "Installed" if installed else "From source" if dev else "Not installed"
	if installed and dev:
		where = "Installed · source available"
	_d_meta.text = "%s   ·   v%s   ·   %s" % [game.developer, game.version, where]
	_d_desc.text = game.description
	_d_stats.text = _stats_text(game.id)

	_show_actions()


## The buttons under the description, for whatever the selected game can do now.
func _show_actions() -> void:
	var game: Dictionary = _games[_selected]
	var installed: bool = game.install_dir != ""
	var dev: bool = game.dev_dir != ""
	var entry: Dictionary = game.store
	var running := _running.has(game.id)
	var busy := _shop.is_busy(game.id)
	var unpacking := _shop.is_unpacking(game.id)
	var newer := Store.has_update(game)
	_play.disabled = false
	if running:
		_play.text = "STOP"
	elif installed:
		_play.text = "PLAY"
		_play.disabled = unpacking
	elif not entry.is_empty():
		_play.text = "INSTALLING" if busy else "INSTALL   ·   %s" % _megabytes(entry.size)
		_play.disabled = busy
	else:
		_play.text = "PLAY FROM SOURCE"
		_play.disabled = _dev_godot() == ""
	_play_dev.visible = dev and (installed or not entry.is_empty()) and not running and _dev_godot() != ""
	_files.visible = installed or dev
	_remove.visible = installed and not running and not busy
	_update.visible = (busy and not unpacking) or (newer and not busy and not running)
	_update.text = "Cancel" if busy else "Update to %s" % entry.get("version", "")

	var done := _shop.progress(game.id)
	_bar.visible = busy
	_bar.value = maxf(done, 0.0) * 100.0
	if busy and done < 0.0:
		_note.text = "Waiting for another download"
	elif unpacking:
		_note.text = "Checking and unpacking..."
	elif busy:
		_note.text = "Downloading version %s: %s of %s" % [entry.version, _megabytes(int(done * entry.size)), _megabytes(entry.size)]
	else:
		_note.text = _problems.get(game.id, "")
	_note.visible = _note.text != ""


func _megabytes(bytes: int) -> String:
	return "%d MB" % maxi(roundi(bytes / 1000000.0), 1)


func _on_update_pressed() -> void:
	var game: Dictionary = _games[_selected]
	if _shop.is_busy(game.id):
		_shop.cancel(game.id)
	else:
		_problems.erase(game.id)
		_shop.install(game.store)


func _on_remove_pressed() -> void:
	var game: Dictionary = _games[_selected]
	_confirm.dialog_text = "Uninstall %s?\n\nYour saves and settings for it are kept." % game.title
	_confirm.set_meta("id", game.id)
	_confirm.popup_centered()


func _on_remove_confirmed() -> void:
	var id: String = _confirm.get_meta("id")
	_problems.erase(id)
	if not Store.uninstall(id, library_dir()):
		_problems[id] = "Windows wouldn't remove it. Is the game still open?"
	refresh_library()


func _on_play_pressed() -> void:
	if _selected < 0:
		return
	var game: Dictionary = _games[_selected]
	if _running.has(game.id):
		OS.kill(_running[game.id].pid)
		return
	if game.install_dir == "" and not game.store.is_empty():
		_problems.erase(game.id)
		_shop.install(game.store)
		return
	if _shop.is_unpacking(game.id):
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
	# Takes whatever room is left and trims, so a long message never widens the window.
	_status = _label("", 16, MUTED)
	_status.size_flags_vertical = SIZE_SHRINK_CENTER
	_status.size_flags_horizontal = SIZE_EXPAND_FILL
	_status.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_status.clip_text = true
	_status.text_overrun_behavior = TextServer.OVERRUN_TRIM_ELLIPSIS
	header.add_child(_status)
	_arcade_update = Button.new()
	_arcade_update.text = "Restart to update Arcade"
	_arcade_update.visible = false
	_arcade_update.size_flags_vertical = SIZE_SHRINK_CENTER
	_arcade_update.pressed.connect(_on_arcade_update_pressed)
	header.add_child(_arcade_update)
	_auto = CheckButton.new()
	_auto.text = "Auto-update games"
	_auto.size_flags_vertical = SIZE_SHRINK_CENTER
	_auto.focus_mode = FOCUS_CLICK
	_auto.tooltip_text = "Update installed games as soon as a new version is out"
	_auto.button_pressed = _settings.get_value("store", "auto_update", true)
	_auto.toggled.connect(_on_auto_toggled)
	header.add_child(_auto)
	var refresh := Button.new()
	refresh.text = "Check for updates"
	refresh.size_flags_vertical = SIZE_SHRINK_CENTER
	refresh.focus_mode = FOCUS_CLICK
	refresh.pressed.connect(_on_refresh_pressed)
	header.add_child(refresh)

	_confirm = ConfirmationDialog.new()
	_confirm.title = "Uninstall"
	_confirm.ok_button_text = "Uninstall"
	_confirm.confirmed.connect(_on_remove_confirmed)
	add_child(_confirm)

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
	_empty = _label(EMPTY, 18, MUTED)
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
	_bar = ProgressBar.new()
	_bar.custom_minimum_size = Vector2(0, 10)
	_bar.show_percentage = false
	_bar.add_theme_stylebox_override("background", _box(CARD, 5, Color.TRANSPARENT, 0, 0))
	_bar.add_theme_stylebox_override("fill", _box(ACCENT, 5, Color.TRANSPARENT, 0, 0))
	detail.add_child(_bar)
	_note = _wrapped(_label("", 16, TEXT))
	detail.add_child(_note)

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
	var row2 := HBoxContainer.new()
	row2.add_theme_constant_override("separation", 10)
	detail.add_child(row2)
	_update = Button.new()
	_update.size_flags_horizontal = SIZE_EXPAND_FILL
	_update.pressed.connect(_on_update_pressed)
	row2.add_child(_update)
	_remove = Button.new()
	_remove.text = "Uninstall"
	_remove.size_flags_horizontal = SIZE_EXPAND_FILL
	_remove.pressed.connect(_on_remove_pressed)
	row2.add_child(_remove)


func _on_auto_toggled(on: bool) -> void:
	_settings.set_value("store", "auto_update", on)
	_settings.save(settings_path)
	if on:
		_auto_update()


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
	var where := "Installed" if game.install_dir != "" else "Not installed" if not game.store.is_empty() else "Source"
	if Store.has_update(game):
		where = "Update ready"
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
