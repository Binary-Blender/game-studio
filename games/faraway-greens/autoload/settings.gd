extends Node
## Player settings that outlive a session: window mode, the three volumes (master, music,
## effects), picture quality, text size and calm effects. Saved to user://settings.cfg, which is
## %APPDATA%\BinaryBlender\<Exe>\settings.cfg on Windows.
## Tests point `path` at their own file before saving (stack/07-testing-and-qa.md).

signal changed

const VERSION := 1
## Volume settings and the audio bus each one drives (default_bus_layout.tres).
const BUSES := {"volume": "Master", "music": "Music", "effects": "Effects"}

var path := "user://settings.cfg"
var fullscreen := false
## The level of difficulty last chosen: 0 easy to 3 nightmare (sim/levels.gd).
var level := 0
var volume := 0.8    # 0..1, everything
var music := 0.7     # 0..1, the Music bus
var effects := 0.8   # 0..1, the Effects bus
## How much the picture asks of the graphics card: 0 fast, 1 balanced, 2 best.
var picture := 1
## Accessibility (stack/11): 1.0 normal or 1.25 large text; calm stops camera shake and confetti.
var text_scale := 1.0
var calm := false


func _ready() -> void:
	load_settings()
	apply()
	get_tree().node_added.connect(_on_node_added)


## Long tooltips wrap (Godot's own run on in one line, off the screen): the engine makes a
## fresh label for each tooltip it shows, its text already set; wrapping it here, before
## the engine sizes and places the popup, lets the engine flip it clear of the cursor.
const TIP_COLUMNS := 46

func _on_node_added(node: Node) -> void:
	if node is Label and node.theme_type_variation == &"TooltipLabel":
		var label := node as Label
		label.text = wrap_text(label.text, TIP_COLUMNS)


## `text` with line breaks so no line is much over `columns` characters (words kept whole;
## existing breaks kept).
static func wrap_text(text: String, columns: int) -> String:
	var out := PackedStringArray()
	for paragraph: String in text.split("\n"):
		var line := ""
		for word: String in paragraph.split(" ", false):
			if line != "" and line.length() + 1 + word.length() > columns:
				out.append(line)
				line = word
			else:
				line = word if line == "" else line + " " + word
		out.append(line)
	return "\n".join(out)


## Reads the file; anything missing or broken falls back to the default.
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK and cfg.load(path + ".tmp") != OK:     # .tmp: a crash mid-swap
		return
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	volume = clampf(float(cfg.get_value("audio", "volume", 0.8)), 0.0, 1.0)
	music = clampf(float(cfg.get_value("audio", "music", 0.7)), 0.0, 1.0)
	effects = clampf(float(cfg.get_value("audio", "effects", 0.8)), 0.0, 1.0)
	picture = clampi(int(cfg.get_value("display", "picture", 1)), 0, 2)
	text_scale = 1.25 if float(cfg.get_value("display", "text_scale", 1.0)) > 1.1 else 1.0
	level = clampi(int(cfg.get_value("game", "level", 0)), 0, 3)
	calm = bool(cfg.get_value("display", "calm", false))


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "effects", effects)
	cfg.set_value("display", "picture", picture)
	cfg.set_value("display", "text_scale", text_scale)
	cfg.set_value("display", "calm", calm)
	cfg.set_value("game", "level", level)
	# ConfigFile.save() won't create folders, and a fresh PC (or CI) has none yet.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	# Whole or not at all: write beside it, then swap.
	if cfg.save(path + ".tmp") != OK:
		return
	var real := ProjectSettings.globalize_path(path)
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(real)
	DirAccess.rename_absolute(real + ".tmp", real)


func apply() -> void:
	changed.emit()
	for setting: String in BUSES:
		var bus := AudioServer.get_bus_index(BUSES[setting])
		if bus < 0:
			continue
		var level: float = get(setting)
		# 0 is a mute, not -inf dB.
		AudioServer.set_bus_mute(bus, level <= 0.0)
		AudioServer.set_bus_volume_db(bus, linear_to_db(maxf(level, 0.0001)))
	# Headless runs (tests, CI) have no window to change.
	if DisplayServer.get_name() == "headless":
		return
	# The 3D picture is drawn smaller and scaled up when the setting asks for speed;
	# the words and buttons always stay at full size.
	var view := get_viewport()
	view.scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if picture < 2 else Viewport.SCALING_3D_MODE_BILINEAR
	view.scaling_3d_scale = [0.6, 0.8, 1.0][picture]
	# On an Iris Xe at 1080p MSAA costs 5 ms a frame, FXAA about half of one.
	view.msaa_3d = Viewport.MSAA_2X if picture == 2 else Viewport.MSAA_DISABLED
	view.screen_space_aa = Viewport.SCREEN_SPACE_AA_DISABLED if picture == 2 else Viewport.SCREEN_SPACE_AA_FXAA
	# Only when it changes, or moving a slider would un-maximise the window.
	var is_full := DisplayServer.window_get_mode() in [DisplayServer.WINDOW_MODE_FULLSCREEN, DisplayServer.WINDOW_MODE_EXCLUSIVE_FULLSCREEN]
	if is_full != fullscreen:
		DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED)


func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply()
	save_settings()
