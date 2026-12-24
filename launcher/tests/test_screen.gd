extends RefCounted
## Arcade's screen builds, and shows an empty shelf (not an error) when there are
## no games. It uses its own settings, stats and library folder, never this PC's.

const ROOT := "user://test_screen"


func run(t) -> void:
	var root := ProjectSettings.globalize_path(ROOT)
	var library := root.path_join("library")
	DirAccess.make_dir_recursive_absolute(library)
	var settings := ConfigFile.new()
	settings.set_value("paths", "library_dir", library)
	settings.set_value("paths", "repo_dir", root.path_join("no-repo"))
	settings.save(ROOT + "/settings.cfg")

	var main: Control = load("res://main.tscn").instantiate()
	main.settings_path = ROOT + "/settings.cfg"
	main.stats_path = ROOT + "/stats.cfg"
	main.store_dir = ROOT + "/store"
	t.add_child(main)
	await t.get_tree().process_frame
	t.check(main.get_child_count() > 0, "the launcher screen builds")
	t.check(main.library_dir() == library, "the library folder comes from settings")
	t.check(main._games.is_empty() and main._empty.visible, "an empty library shows the empty-shelf message")
	t.check(not main._detail.visible, "no details panel without a game")

	# One installed game: a card, the details panel, and a Play button.
	var game_dir := library.path_join("alpha")
	DirAccess.make_dir_recursive_absolute(game_dir)
	var file := FileAccess.open(game_dir.path_join("game.json"), FileAccess.WRITE)
	file.store_string('{"id": "alpha", "title": "Alpha", "tagline": "A test game.", "exe": "Alpha.exe", "version": "1.0.0"}')
	file.close()
	main.refresh_library()
	await t.get_tree().process_frame
	t.check(main._games.size() == 1 and main._cards.size() == 1, "an installed game gets a card")
	t.check(main._detail.visible and main._d_title.text == "Alpha", "the details panel shows the selected game")
	t.check(main._play.text == "PLAY", "an installed game offers PLAY")
	t.check(main._d_stats.text == "Not played yet", "a new game has no play time")

	main._arcade_update.visible = true
	main._status.text = "A long message that must not push the buttons off the window ".repeat(4)
	await t.get_tree().process_frame
	t.check(main.get_combined_minimum_size().x <= 1280.0 and main.get_child(1).get_combined_minimum_size().x <= 1280.0, "everything fits a 1280-wide window (%d)" % main.get_child(1).get_combined_minimum_size().x)

	# A Kettle Creek shelf game appears under the Kettle Creek tab, not the Studio tab.
	var kc_dir := library.path_join("emberfall")
	DirAccess.make_dir_recursive_absolute(kc_dir)
	var kfile := FileAccess.open(kc_dir.path_join("game.json"), FileAccess.WRITE)
	kfile.store_string('{"id": "emberfall", "title": "Emberfall", "tagline": "3D Skirmish.", "exe": "Emberfall.exe", "version": "0.1.0", "shelf": "kettle-creek"}')
	kfile.close()
	main.refresh_library()
	await t.get_tree().process_frame
	t.check(main._games.size() == 1 and main._games[0].id == "alpha", "Studio tab only lists studio games")
	main.set_shelf("kettle-creek")
	await t.get_tree().process_frame
	t.check(main._games.size() == 1 and main._games[0].id == "emberfall", "Kettle Creek tab lists kettle-creek games")

	main.queue_free()
	await t.get_tree().process_frame
	DirAccess.remove_absolute(kc_dir.path_join("game.json"))
	DirAccess.remove_absolute(kc_dir)
	DirAccess.remove_absolute(game_dir.path_join("game.json"))
	DirAccess.remove_absolute(game_dir)
	DirAccess.remove_absolute(library)
	DirAccess.remove_absolute(ROOT + "/settings.cfg")
	DirAccess.remove_absolute(root)
