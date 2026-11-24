extends Node
## Player settings that outlive a session: window mode and volume. Saved to
## user://settings.cfg, which is %APPDATA%\BinaryBlender\<Exe>\settings.cfg on Windows.
## Tests point `path` at their own file before saving (stack/07-testing-and-qa.md).

const VERSION := 1

var path := "user://settings.cfg"
var fullscreen := false
var volume := 0.8   # 0..1, the master bus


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


func save_settings() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("meta", "version", VERSION)
	cfg.set_value("display", "fullscreen", fullscreen)
	cfg.set_value("audio", "volume", volume)
	# ConfigFile.save() won't create folders, and a fresh PC (or CI) has none yet.
	DirAccess.make_dir_recursive_absolute(ProjectSettings.globalize_path(path.get_base_dir()))
	cfg.save(path)


func apply() -> void:
	AudioServer.set_bus_volume_db(0, linear_to_db(volume))
	# Headless runs (tests, CI) have no window to change.
	if DisplayServer.get_name() == "headless":
		return
	var mode := DisplayServer.WINDOW_MODE_FULLSCREEN if fullscreen else DisplayServer.WINDOW_MODE_WINDOWED
	DisplayServer.window_set_mode(mode)


func toggle_fullscreen() -> void:
	fullscreen = not fullscreen
	apply()
	save_settings()
