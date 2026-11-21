extends RefCounted
## Menus build and navigate, settings round-trip, the save menu lists slots,
## Audio plays known ids and ignores unknown ones, the pause menu works with
## the real battle rules and data, game over and credits build.

const UI := preload("res://scripts/ui/theme.gd")
const Settings := preload("res://scripts/ui/settings.gd")
const Title := preload("res://scripts/ui/title.gd")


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
	t.check(Settings.value("text_size") in ["normal", "large"] and Settings.value("hold_to_skip") is bool, "accessibility settings exist")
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
	t.check(title.menu_buttons.size() == 6, "title has six menu entries")
	var focus := title.get_viewport().gui_get_focus_owner()
	t.check(focus in title.menu_buttons, "a title menu button has focus")
	t.check(title.menu_buttons[0].find_next_valid_focus() in title.menu_buttons, "focus moves along the menu")
	title._open_settings()
	await tree.process_frame
	t.check(title.overlay != null and title.menu_buttons[0].focus_mode == Control.FOCUS_NONE, "settings overlay takes focus")
	title._close_overlay()
	t.check(title.overlay == null and title.menu_buttons[0].focus_mode == Control.FOCUS_ALL, "closing the overlay hands focus back")
	# With no saves: New Game has focus, Continue and Load can't take it.
	title.menu_buttons[1].disabled = true
	title.menu_buttons[2].disabled = true
	title._focus_menu()
	t.check(title.get_viewport().gui_get_focus_owner() == title.menu_buttons[0], "no saves: New Game has focus")
	t.check(title.menu_buttons[1].focus_mode == Control.FOCUS_NONE and title.menu_buttons[0].find_next_valid_focus() == title.menu_buttons[3], "no saves: the cursor skips Continue and Load")
	# Settings' controls page opens and backs out.
	title._open_settings()
	await tree.process_frame
	var panel = title.overlay.find_children("*", "PanelContainer", true, false)[0]
	panel.show_controls()
	t.check(panel.showing_controls(), "controls page opens")
	panel._hide_controls()
	t.check(not panel.showing_controls(), "controls page closes")
	title._close_overlay()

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
	await tree.process_frame

	# Real data: the rules drive stats, equipping, chips and items.
	var keep := [Game.party, Game.robots, Game.items, Game.chips_installed, Game.progress, Game.charge, Game.area_id]
	Title.seed_demo_state()
	pause = load("res://scenes/ui/pause_menu.tscn").instantiate()
	t.add_child(pause)
	await tree.process_frame
	t.check(pause._rules != null and pause._has("equip"), "pause menu found the battle rules")
	var stats_before: int = pause._call("stat", ["stamp", "power"])
	t.check(pause._call("equip", ["stamp", "tool", "steel_knuckle"]) and Game.robots.stamp.parts.tool == "steel_knuckle", "equip a part")
	t.check(Game.count("magnet_hand") == 1, "the old part goes back to the bag")
	t.check(pause._call("stat", ["stamp", "power"]) != stats_before or DB.parts.steel_knuckle.get("bonus", {}).get("power", 0) == DB.parts.magnet_hand.get("bonus", {}).get("power", 0), "stats follow the part")
	t.check(not pause._call("equip", ["stamp", "sensor", "med_sensor"]), "Mercy-only part refused for Stamp")
	var used: int = pause._call("memory_used")
	t.check(pause._call("install_chip", ["chip_counter"]) and pause._call("memory_used") > used, "install a chip")
	var hp: int = pause._hp("stamp")
	t.check(pause._call("use_item_field", ["oil_can", "stamp"]) and pause._hp("stamp") > hp, "an oil can repairs Stamp")
	t.check(not pause._call("use_item_field", ["coolant", "stamp"]), "battle-only item refused outside battle")
	for i in pause.TABS.size():
		pause.select_tab(i)
		await tree.process_frame
		t.check(pause._content.get_child_count() > 0, "real-data tab %s builds" % pause.TABS[i])
	pause.select_tab(0)
	await tree.process_frame
	t.check(pause._content.find_children("*", "GridContainer", true, false)[0].get_child_count() >= 6, "party cards list stats")
	pause.close()
	Game.party = keep[0]; Game.robots = keep[1]; Game.items = keep[2]; Game.chips_installed = keep[3]
	Game.progress = keep[4]; Game.charge = keep[5]; Game.area_id = keep[6]

	# Game over and credits build (their buttons change scene, so they aren't pressed here).
	var over: Control = load("res://scenes/ui/game_over.tscn").instantiate()
	t.add_child(over)
	await tree.process_frame
	t.check(over.buttons.size() == 2 and over.get_viewport().gui_get_focus_owner() == over.buttons[0], "game over offers retry, focused")
	over.queue_free()
	var credits: Control = load("res://scenes/ui/credits.tscn").instantiate()
	t.add_child(credits)
	await tree.process_frame
	t.check(credits.roll.get_child_count() > 15, "credits roll has content")
	credits.set_process(false)
	credits.set_process_unhandled_input(false)
	credits.queue_free()
	title.queue_free()
	Game.area_id = saved_area
	await tree.process_frame
