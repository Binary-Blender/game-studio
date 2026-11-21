extends RefCounted
## Player settings, kept in user://settings.cfg and applied at startup by the
## Audio autoload. Use it anywhere:
##   const Settings := preload("res://scripts/ui/settings.gd")
##   var speed: float = Settings.value("text_speed")   # 0.5 slow .. 2.0 fast
##   if Settings.value("screen_shake"): ...
##   Settings.value("text_size")      "normal" or "large" (dialogue and menus)
##   Settings.value("hold_to_skip")   true: holding confirm fast-forwards dialogue

const PATH := "user://settings.cfg"
const DEFAULTS := {
	"music_volume": 0.8,
	"sfx_volume": 0.9,
	"fullscreen": false,
	"text_speed": 1.0,
	"screen_shake": true,
	"text_size": "normal",
	"hold_to_skip": false,
}

static var _values := {}
static var _loaded := false


static func value(key: String):
	_ensure()
	return _values.get(key, DEFAULTS.get(key))


static func set_value(key: String, v) -> void:
	_ensure()
	_values[key] = v


static func load_file() -> void:
	var cfg := ConfigFile.new()
	cfg.load(PATH)   # a missing file just means defaults
	for key in DEFAULTS:
		_values[key] = cfg.get_value("settings", key, DEFAULTS[key])
	_loaded = true


static func save_file() -> void:
	var cfg := ConfigFile.new()
	for key in DEFAULTS:
		cfg.set_value("settings", key, value(key))
	cfg.save(PATH)


## Pushes volumes and window mode to the engine.
static func apply() -> void:
	_set_bus("Music", float(value("music_volume")))
	_set_bus("SFX", float(value("sfx_volume")))
	if DisplayServer.get_name() != "headless":
		var want_full: bool = value("fullscreen")
		var is_full := DisplayServer.window_get_mode() == DisplayServer.WINDOW_MODE_FULLSCREEN
		if want_full != is_full:
			DisplayServer.window_set_mode(DisplayServer.WINDOW_MODE_FULLSCREEN if want_full else DisplayServer.WINDOW_MODE_WINDOWED)


static func _set_bus(bus: String, linear: float) -> void:
	var index := AudioServer.get_bus_index(bus)
	if index >= 0:
		AudioServer.set_bus_volume_db(index, linear_to_db(maxf(linear, 0.0001)))
		AudioServer.set_bus_mute(index, linear <= 0.001)


static func _ensure() -> void:
	if not _loaded:
		load_file()
