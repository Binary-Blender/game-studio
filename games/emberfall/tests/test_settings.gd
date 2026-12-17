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

	var cfg := ConfigFile.new()
	cfg.set_value("audio", "volume", 7.5)
	cfg.save(PATH)
	settings.load_settings()
	t.check(is_equal_approx(settings.volume, 1.0), "an out-of-range volume is clamped")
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
