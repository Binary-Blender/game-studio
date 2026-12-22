extends RefCounted
## Sound: every id in audio/manifest.json has its file and loads (and no file in audio/sfx
## goes unused), the Music and Effects buses exist and the volume settings drive them, a
## sound repeated too fast is skipped, unknown sounds and tracks are skipped without
## fuss, and the Settings panel's sliders work on a test settings file, never the
## player's.

const SettingsPanel := preload("res://scripts/ui/settings_panel.gd")
## Every sound the game has; game.gd plays them by these ids (world events carry them).
const IDS := ["click", "shot", "enemy_shot", "arc", "dart", "buster", "explode", "explode_big", "explode_boss", "bomb", "die", "powerup", "medal", "extend", "warning", "ping"]
## Every track: the title, the three stage tracks, the boss, the ending.
const TRACKS := ["title", "stage_1", "stage_2", "stage_3", "boss", "ending"]
const SETTINGS_PATH := "user://test_saves/audio_settings.cfg"


func run(t) -> void:
	var audio: Node = t.get_tree().root.get_node("Audio")
	var manifest: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://audio/manifest.json"))
	var sounds: Dictionary = manifest.sounds
	t.check(sounds.size() == IDS.size(), "the manifest has exactly the game's %d sounds" % IDS.size())
	for id: String in sounds:
		t.check(IDS.has(id), "manifest sound %s is one the game knows" % id)
		t.check(ResourceLoader.exists("res://audio/" + str(sounds[id].file)), "sound %s's file audio/%s exists" % [id, sounds[id].file])
	for id: String in IDS:
		t.check(audio.has_sound(id), "sound %s is in audio/manifest.json and loads" % id)
	for file in DirAccess.get_files_at("res://audio/sfx"):
		if file.ends_with(".wav"):
			t.check(IDS.has(file.get_basename()), "audio/sfx/%s is a sound the game uses" % file)
	for id: String in manifest.music:
		t.check(audio.has_track(id), "music %s loads" % id)

	t.check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("Effects") >= 0, "the Music and Effects buses exist")
	t.check(manifest.music.size() == TRACKS.size(), "the manifest has the %d tracks" % TRACKS.size())
	t.check(audio.play_music("title") and audio.current_track == "title", "the title theme plays")
	t.check(audio.play_music("title"), "asking again keeps it going")
	t.check(audio.play_music("boss") and audio.current_track == "boss", "the boss theme plays")
	t.check(not audio.play_music("no_such_track"), "an unknown track is refused, not an error")
	var stage: Dictionary = JSON.parse_string(FileAccess.get_file_as_string("res://data/stages/scrap_coast.json"))
	t.check(manifest.music.has(stage.music) and manifest.music.has(stage.boss_music), "Stage 1's tracks are in the manifest")
	for id: String in TRACKS:
		var stream: AudioStreamMP3 = load("res://audio/" + str(manifest.music[id].file))
		t.check(stream.loop, "music %s loops" % id)
		t.check(stream.loop_offset < stream.get_length() - 60.0, "music %s loops back to near its start" % id)

	t.check(not audio.play("no_such_sound"), "an unknown sound is skipped")
	t.check(audio.play("explode") and audio.last_played == "explode", "a known sound plays")
	OS.delay_msec(100)
	t.check(audio.play("shot"), "(set-up) a shot plays")
	t.check(not audio.play("shot"), "another shot straight away is skipped (its min gap)")
	OS.delay_msec(100)
	t.check(audio.play("shot"), "after its gap it plays again")
	OS.delay_msec(100)
	t.check(audio.play("medal", 1.2), "a sound can be pitched")

	# Volume settings drive the buses; 0 mutes.
	var settings: Node = t.get_tree().root.get_node("Settings")
	var saved := [settings.path, settings.volume, settings.music, settings.effects, settings.mouse]
	settings.path = SETTINGS_PATH
	settings.effects = 0.5
	settings.apply()
	var fx := AudioServer.get_bus_index("Effects")
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(fx), linear_to_db(0.5)) and not AudioServer.is_bus_mute(fx), "the effects volume sets the Effects bus")
	settings.music = 0.0
	settings.apply()
	t.check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Music")), "music at zero mutes the Music bus")

	# The Settings panel: three sliders that change the settings live; Done saves them.
	var panel: Control = SettingsPanel.new()
	t.add_child(panel)
	await t.get_tree().process_frame
	t.check(panel.sliders.size() == 4 and panel.sliders.has("mouse") and panel.sliders.has("volume") and panel.sliders.has("music") and panel.sliders.has("effects"), "Settings has master, music, effects and mouse speed sliders")
	t.check(is_equal_approx(panel.sliders.effects.value, 0.5), "a slider starts at the current setting")
	panel.sliders.effects.value = 0.25
	t.check(is_equal_approx(settings.effects, 0.25), "moving a slider changes the setting at once")
	t.check(is_equal_approx(AudioServer.get_bus_volume_db(fx), linear_to_db(0.25)), "and the bus follows")
	panel.sliders.volume.value = 0.0
	t.check(AudioServer.is_bus_mute(AudioServer.get_bus_index("Master")), "master at zero mutes everything")
	panel.sliders.volume.value = 0.6
	panel.sliders.mouse.value = 1.5
	t.check(is_equal_approx(settings.mouse, 1.5), "the mouse speed slider sets the mouse speed")
	panel.close()
	await t.get_tree().process_frame
	var cfg := ConfigFile.new()
	t.check(cfg.load(SETTINGS_PATH) == OK and is_equal_approx(float(cfg.get_value("audio", "effects", 0.0)), 0.25) and is_equal_approx(float(cfg.get_value("audio", "volume", 0.0)), 0.6), "Done saves the volumes")
	# Esc closes the panel and nothing else (it used to fall through and quit from the title).
	var esc_panel: Control = SettingsPanel.new()
	t.add_child(esc_panel)
	await t.get_tree().process_frame
	var closes := [0]
	esc_panel.closed.connect(func(_rebuild: bool) -> void: closes[0] += 1)
	var esc := InputEventAction.new()
	esc.action = "back"
	esc.pressed = true
	t.get_tree().root.push_input(esc)
	await t.get_tree().process_frame
	t.check(closes[0] == 1 and not is_instance_valid(esc_panel) or esc_panel.is_queued_for_deletion(), "Esc closes Settings")
	# Long tooltips wrap.
	var wrapped: String = settings.wrap_text("Every unit that hasn't moved gets 2 more move points this turn (one more per rank above 1).", 46)
	t.check(wrapped.split("\n").size() == 2 and Array(wrapped.split("\n")).all(func(l: String) -> bool: return l.length() <= 46), "a long tooltip wraps at about 46 characters, words whole")
	t.check(settings.wrap_text("Short tip", 46) == "Short tip", "a short one stays as it is")

	DirAccess.remove_absolute(ProjectSettings.globalize_path(SETTINGS_PATH))
	settings.path = saved[0]
	settings.volume = saved[1]
	settings.music = saved[2]
	settings.effects = saved[3]
	settings.mouse = saved[4]
	settings.apply()
	t.check(settings.path == "user://settings.cfg", "the real settings path is restored")
