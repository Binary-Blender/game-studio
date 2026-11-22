extends Node
## Player settings that outlive a session: window mode and the three volumes (master,
## music, effects). Saved to user://settings.cfg, which is
## %APPDATA%\BinaryBlender\<Exe>\settings.cfg on Windows.
## Tests point `path` at their own file before saving (stack/07-testing-and-qa.md).

const VERSION := 1
## Volume settings and the audio bus each one drives (default_bus_layout.tres).
const BUSES := {"volume": "Master", "music": "Music", "effects": "Effects"}

var path := "user://settings.cfg"
var fullscreen := false
var volume := 0.8    # 0..1, everything
var music := 0.7     # 0..1, the Music bus
var effects := 0.8   # 0..1, the Effects bus


func _ready() -> void:
	load_settings()
	apply()


## Reads the file; anything missing or broken falls back to the default.
func load_settings() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(path) != OK:
		return
	fullscreen = bool(cfg.get_value("display", "fullscreen", false))
	volume = clampf(float(cfg.get_value("audio", "volume", 0.8)), 0.0, 1.0)
	music = clampf(float(cfg.get_value("audio", "music", 0.7)), 0.0, 1.0)
	effects = clampf(float(cfg.get_value("audio", "effects", 0.8)), 0.0, 1.0)


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("audio", "volume", volume)
	cfg.set_value("audio", "music", music)
	cfg.set_value("audio", "effects", effects)
	# ConfigFile.save() won't create folders, and a fresh PC (or CI) has none yet.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	cfg.save(path)


func apply() -> void:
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
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply()
	save_settings()
