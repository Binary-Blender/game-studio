extends RefCounted
## Sound: every id the game plays exists and loads (and no file in audio/sfx goes unused),
## the Music and Effects buses exist and the volume settings drive them, a sound repeated
## too fast is skipped, unknown ids are skipped, city events map to the right sounds, a
## live level plays them, the theme loads and loops, and the Settings panel works on a
## test settings file, never the player's.

const Game := preload("res://scripts/game.gd")
const USED := ["pop", "place", "road", "bulldoze", "error", "click", "combo_up", "combo_lost", "fire", "fire_out", "burned", "tick", "win", "lose", "star", "turn", "power_down", "fixed", "honk", "cleared"]
const SETTINGS_PATH := "user://test_saves/audio_settings.cfg"


func run(t) -> void:
	var audio: Node = t.get_tree().root.get_node("Audio")
	for id: String in USED:
		t.check(audio.has_sound(id), "sound %s is in audio/manifest.json and loads" % id)
	for file in DirAccess.get_files_at("res://audio/sfx"):
		if file.ends_with(".wav"):
			t.check(USED.has(file.get_basename()), "audio/sfx/%s is a sound the game uses" % file)

	t.check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("Effects") >= 0, "the Music and Effects buses exist")
	t.check(audio.has_track("building_a_city"), "the theme, Building a City, loads")
	var track: AudioStream = load("res://audio/music/building_a_city.mp3")
	t.check(track.get("loop") == true, "the theme loops")
	t.check(audio.play_music("building_a_city") and audio.current_track == "building_a_city", "the theme plays")
	t.check(not audio.play_music("no_such_song"), "an unknown track is refused")

	t.check(not audio.play("no_such_sound"), "an unknown sound is skipped")
	t.check(audio.play("star") and audio.last_played == "star", "a known sound plays")
	t.check(audio.play("bulldoze"), "(set-up) bulldoze plays")
	t.check(not audio.play("bulldoze"), "the same sound again straight away is skipped (its min gap)")
	OS.delay_msec(80)
	t.check(audio.play("bulldoze"), "after its gap it plays again")

	# Volume settings drive the buses; 0 mutes.
	var settings: Node = t.get_tree().root.get_node("Settings")
	var saved := [settings.path, settings.volume, settings.music, settings.effects]
	settings.path = SETTINGS_PATH
	# Start without the folder, as on a fresh PC or CI (it once existed only locally).
	for file in DirAccess.get_files_at(ProjectSettings.globalize_path(SETTINGS_PATH.get_base_dir())):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH.get_base_dir()).path_join(file))
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH.get_base_dir()))
	settings.effects = 0.5
	settings.apply()
	var fx := AudioServer.get_bus_index("Effects")
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(fx), linear_to_db(0.5)) and not AudioServer.is_bus_mute(fx), "the effects volume sets the Effects bus")
	settings.music = 0.0
	settings.apply()
	t.check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music at zero mutes the Music bus")

	# Which sound each city event makes.
	t.check(Game.sound_for({"kind": "placed", "tool": "road"}) == ["road", 1.0], "a road thuds")
	t.check(Game.sound_for({"kind": "placed", "tool": "shop"})[0] == "place", "a lot toks")
	t.check(Game.sound_for({"kind": "placed", "tool": "bulldoze"})[0] == "bulldoze", "bulldozing crunches")
	t.check(Game.sound_for({"kind": "grew", "points": 0, "multiplier": 1, "level": 1}).is_empty(), "regrowth that pays nothing is silent")
	var low: Array = Game.sound_for({"kind": "grew", "points": 10, "multiplier": 1, "level": 1})
	var high: Array = Game.sound_for({"kind": "grew", "points": 50, "multiplier": 4, "level": 3})
	t.check(low[0] == "pop" and high[0] == "pop" and high[1] > low[1], "growth pops, higher with the combo and the stage")
	for kind: String in ["fire", "fire_out", "burned", "combo_lost"]:
		t.check(Game.sound_for({"kind": kind})[0] == kind, "%s has its sound" % kind)
	t.check(Game.sound_for({"kind": "won"})[0] == "win" and Game.sound_for({"kind": "lost"})[0] == "lose", "winning and losing have their sounds")
	for pair: Array in [["blackout", "power_down"], ["repaired", "fixed"], ["jam", "honk"], ["unjammed", "cleared"]]:
		t.check(Game.sound_for({"kind": pair[0]})[0] == pair[1], "%s sounds like %s" % pair)
	t.check(Game.sound_for({"kind": "jam_cleared"}).is_empty(), "a jam clearing by itself is silent")

	# A live level plays them.
	var game: Control = Game.new()
	t.add_child(game)
	game.start(0, 3)
	game.begin()
	game.board.press(Vector2i(0, 6))   # the highway: "Already built"
	t.check(audio.last_played == "error", "a refused click plays the error sound")
	game.board.rotate_view(1)
	t.check(audio.last_played == "turn", "turning the map swooshes")
	game.city.time_left = 9.5
	game._process(0.0)
	t.check(audio.last_played == "tick", "the last ten seconds tick")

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

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	settings.path = saved[0]
	settings.volume = saved[1]
	settings.music = saved[2]
	settings.effects = saved[3]
	settings.apply()
	t.check(settings.path == "user://settings.cfg", "the real settings path is restored")
