extends RefCounted
## Sound: every id the game plays exists and loads (and no file in audio/sfx goes unused),
## the Music and Effects buses exist and the volume settings drive them, a sound repeated
## too fast is skipped, unknown ids are skipped, railroad events map to the right sounds,
## a live railroad plays them, and the Settings panel works on a test settings file,
## never the player's. The owner's theme, Rail of Light, loads, loops and plays.

const Game := preload("res://scripts/game.gd")
const USED := ["click", "error", "fixed", "star", "win", "lose", "whistle", "track", "cash", "bell", "clank", "sold", "bankrupt"]
const SETTINGS_PATH := "user://test_saves/audio_settings.cfg"


func run(t) -> void:
	var audio: Node = t.get_tree().root.get_node("Audio")
	for id: String in USED:
		t.check(audio.has_sound(id), "sound %s is in audio/manifest.json and loads" % id)
	for file in DirAccess.get_files_at("res://audio/sfx"):
		if file.ends_with(".wav"):
			t.check(USED.has(file.get_basename()), "audio/sfx/%s is a sound the game uses" % file)

	t.check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("Effects") >= 0, "the Music and Effects buses exist")
	t.check(audio.has_track("rail_of_light"), "the theme, Rail of Light, loads")
	var track: AudioStream = load("res://audio/music/rail_of_light.mp3")
	t.check(track.get("loop") == true, "the theme loops")
	t.check(audio.play_music("rail_of_light") and audio.current_track == "rail_of_light", "the theme plays")
	t.check(not audio.play_music("no_such_song"), "an unknown track is refused")

	t.check(not audio.play("no_such_sound"), "an unknown sound is skipped")
	t.check(audio.play("star") and audio.last_played == "star", "a known sound plays")
	t.check(audio.play("cash"), "(set-up) cash plays")
	t.check(not audio.play("cash"), "the same sound again straight away is skipped (its min gap)")
	OS.delay_msec(120)
	t.check(audio.play("cash"), "after its gap it plays again")

	# Volume settings drive the buses; 0 mutes.
	var settings: Node = t.get_tree().root.get_node("Settings")
	var saved := [settings.path, settings.volume, settings.music, settings.effects]
	settings.path = SETTINGS_PATH
	# Start without the folder, as on a fresh PC or CI (it once existed only locally).
	var folder := ProjectSettings.globalize_path(SETTINGS_PATH.get_base_dir())
	for file in (DirAccess.get_files_at(folder) if DirAccess.dir_exists_absolute(folder) else PackedStringArray()):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH.get_base_dir()).path_join(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH.get_base_dir()))
	settings.effects = 0.5
	settings.apply()
	var fx := AudioServer.get_bus_index("Effects")
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(fx), linear_to_db(0.5)) and not AudioServer.is_bus_mute(fx), "the effects volume sets the Effects bus")
	settings.music = 0.0
	settings.apply()
	t.check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music at zero mutes the Music bus")

	# Which sound each railroad event makes.
	for pair: Array in [["delivered", "cash"], ["built", "track"], ["train", "whistle"], ["breakdown", "clank"], ["bond_sold", "sold"], ["share_issued", "sold"], ["quarter", "bell"], ["region", "win"], ["bankrupt", "bankrupt"]]:
		t.check(Game.sound_for({"kind": pair[0]}) == pair[1], "%s sounds like %s" % pair)
		t.check(USED.has(Game.sound_for({"kind": pair[0]})), "%s's sound is one the game has" % pair[0])
	t.check(Game.sound_for({"kind": "fixed"}) == "", "the world's own repair event is silent (the click already chimed)")

	# A live railroad plays them.
	var saves: Node = t.get_tree().root.get_node("Saves")
	var saves_path: String = saves.path
	saves.path = "user://test_saves/audio_railroad.json"
	saves.load_saves()
	var game: Control = Game.new()
	t.add_child(game)
	game.start({}, 3)
	game.board.press(Vector2(-500, -500))
	game.board.release(Vector2(-500, -500))
	game.buy_train("grasshopper")
	t.check(audio.last_played == "error", "a refused purchase plays the error sound")
	game.world.build_line(0, 1)
	game._process(0.0)
	t.check(audio.last_played == "track", "laying track clacks")
	game.world.add_train(0, "grasshopper")
	game._process(0.0)
	t.check(audio.last_played == "whistle", "a new train whistles")

	# The Settings panel: sliders change the settings live, Done saves them.
	var panel: Control = game.open_settings()
	await t.get_tree().process_frame
	t.check(panel.sliders.size() == 3, "Settings has master, music and effects sliders")
	panel.sliders.effects.value = 0.25
	t.check(is_equal_approx(settings.effects, 0.25), "moving a slider changes the setting at once")
	panel.close()
	var cfg := ConfigFile.new()
	t.check(cfg.load(SETTINGS_PATH) == OK and is_equal_approx(float(cfg.get_value("audio", "effects", 0.0)), 0.25), "Done saves the settings")
	game.queue_free()
	await t.get_tree().process_frame
	for suffix in ["", ".bak", ".tmp"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(saves.path + suffix))
	saves.path = saves_path
	saves.load_saves()

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	settings.path = saved[0]
	settings.volume = saved[1]
	settings.music = saved[2]
	settings.effects = saved[3]
	settings.apply()
	t.check(settings.path == "user://settings.cfg", "the real settings path is restored")
