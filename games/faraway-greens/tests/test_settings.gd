extends RefCounted
## Settings survive a restart, broken or missing files fall back to defaults, and the
## test never touches the player's real settings file.

const PATH := "user://test_settings.cfg"


func run(t) -> void:
	var settings: Node = t.get_tree().root.get_node("Settings")
	var real_path: String = settings.path
	var real_fullscreen: bool = settings.fullscreen
	var real_volume: float = settings.volume
	settings.path = PATH

	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	settings.fullscreen = true
	settings.volume = 0.3
	settings.load_settings()
	t.check(settings.fullscreen and is_equal_approx(settings.volume, 0.3), "a missing file leaves the values alone")

	settings.save_settings()
	settings.fullscreen = false
	settings.volume = 1.0
	settings.load_settings()
	t.check(settings.fullscreen and is_equal_approx(settings.volume, 0.3), "saved settings load back")

	var real := [settings.picture, settings.text_scale, settings.calm, settings.level]
	settings.picture = 2
	settings.text_scale = 1.25
	settings.calm = true
	settings.level = 3
	settings.save_settings()
	settings.picture = 0
	settings.text_scale = 1.0
	settings.calm = false
	settings.level = 0
	settings.load_settings()
	t.check(settings.picture == 2 and settings.text_scale > 1.2 and settings.calm and settings.level == 3, "picture, text size, calm effects and difficulty load back")

	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", 7.5)
	cfg.set_value("display", "picture", 9)
	cfg.set_value("game", "level", 12)
	cfg.set_value("display", "text_scale", 40.0)
	cfg.save(PATH)
	settings.load_settings()
	t.check(is_equal_approx(settings.volume, 1.0), "an out-of-range volume is clamped")
	t.check(settings.picture == 2 and is_equal_approx(settings.text_scale, 1.25) and settings.level == 3, "so are a silly picture, text size and difficulty")
	settings.picture = real[0]
	settings.text_scale = real[1]
	settings.calm = real[2]
	settings.level = real[3]
	t.check(not settings.fullscreen, "a missing value falls back to its default")

	settings.toggle_fullscreen()
	t.check(settings.fullscreen, "toggling fullscreen flips it")
	var saved := ConfigFile.new()
	saved.load(PATH)
	t.check(saved.get_value("display", "fullscreen", false) == true, "toggling saves straight away")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))
	settings.path = real_path
	settings.fullscreen = real_fullscreen
	settings.volume = real_volume
	t.check(settings.path == "user://settings.cfg", "the real settings path is restored")
