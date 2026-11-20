extends RefCounted
## Menus build and navigate, settings round-trip, the save menu lists slots,
## Audio plays known ids and ignores unknown ones.

const UI := preload("res://scripts/ui/theme.gd")
const Settings := preload("res://scripts/ui/settings.gd")


func run(t) -> void:
	var tree: SceneTree = t.get_tree()
	t.check(UI.build().default_font != null, "theme builds with a font")

	# Settings round-trip through the file, then restore.
	var before = Settings.value("music_volume")
	Settings.set_value("music_volume", 0.3)
	Settings.save_file()
	Settings.set_value("music_volume", 1.0)
	Settings.load_file()
	t.check(is_equal_approx(float(Settings.value("music_volume")), 0.3), "settings survive save and load")
	Settings.set_value("music_volume", before)
	Settings.save_file()
	t.check(AudioServer.get_bus_index("Music") >= 0 and AudioServer.get_bus_index("SFX") >= 0, "Music and SFX buses exist")

	# Audio.
	Audio.sfx("no_such_sound")
	var playing: String = Audio.current_music()   # other tests may have started music
	Audio.music("no_such_track")
	t.check(Audio.current_music() == playing, "unknown music id is ignored")
	Audio.music("title", 0.0)
	t.check(Audio.current_music() == "title", "known music plays")
	var deck: AudioStreamPlayer = Audio._decks[Audio._active]
	t.check(deck.stream is AudioStreamWAV and deck.stream.loop_mode == AudioStreamWAV.LOOP_FORWARD, "music loops")
	Audio.music("none", 0.0)
	t.check(Audio.current_music() == "", "music 'none' stops it")
	for id in ["confirm", "hit", "talk_blip", "thunder", "crash"]:
		t.check(Audio.has_sound(id), "sfx %s exists" % id)
	Audio.sfx("confirm")
	t.check(Audio._pool.any(func(p): return p.stream != null), "sfx plays from the pool")

	# Title: builds, focus starts on the menu, keyboard order runs down the list.
	var title: Control = load("res://scenes/ui/title.tscn").instantiate()
	t.add_child(title)
	await tree.process_frame
	await tree.process_frame
	t.check(title.menu_buttons.size() == 5, "title has five menu entries")
	var focus := title.get_viewport().gui_get_focus_owner()
	t.check(focus in title.menu_buttons, "a title menu button has focus")
	t.check(title.menu_buttons[0].find_next_valid_focus() in title.menu_buttons, "focus moves along the menu")
	title._open_settings()
	await tree.process_frame
	t.check(title.overlay != null and title.menu_buttons[0].focus_mode == Control.FOCUS_NONE, "settings overlay takes focus")
	title._close_overlay()
	t.check(title.overlay == null and title.menu_buttons[0].focus_mode == Control.FOCUS_ALL, "closing the overlay hands focus back")

	# Save menu lists three slots and shows a real save.
	var saved_area := Game.area_id
	Game.area_id = "depot_yard"
	Game.party = ["stamp", "howie"]
	var had_slot := Game.has_save(3)
	if not had_slot:
		Game.save_game(3)
	var saves: Control = load("res://scenes/ui/save_menu.tscn").instantiate()
	saves.mode = "load"
	t.add_child(saves)
	await tree.process_frame
	t.check(saves.slot_buttons.size() == 3, "three save slots")
	t.check(saves.slot_lines(3)[0] != "Empty" and not saves.slot_buttons[2].disabled, "a filled slot shows its save")
	saves.queue_free()
	if not had_slot:
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://saves/slot_3.json"))

	# Pause menu pauses, every tab builds, closing unpauses and emits closed.
	var pause: CanvasLayer = load("res://scenes/ui/pause_menu.tscn").instantiate()
	var closed := [false]
	pause.closed.connect(func(): closed[0] = true)
	t.add_child(pause)
	await tree.process_frame
	t.check(tree.paused, "pause menu pauses the game")
	for i in pause.TABS.size():
		pause.select_tab(i)
		t.check(pause.current_tab == i and pause._content.get_child_count() > 0, "tab %s builds" % pause.TABS[i])
	pause.close()
	t.check(not tree.paused and closed[0], "closing unpauses and emits closed")
	title.queue_free()
	Game.area_id = saved_area
	await tree.process_frame
