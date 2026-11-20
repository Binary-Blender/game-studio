extends SceneTree
## Launcher tests. Run headless:
##   godot --headless --path launcher --script res://tests/run_tests.gd

const Library := preload("res://library.gd")

var _failures := 0
var _count := 0


func _initialize() -> void:
	_run.call_deferred()


func _run() -> void:
	_test_manifest_parsing()
	_test_scan_merges_installed_and_source()
	_test_launch_command()
	await _test_screen_builds()
	print("%d checks, %d failed" % [_count, _failures])
	quit(1 if _failures else 0)


func _check(ok: bool, what: String) -> void:
	_count += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + what)


func _test_manifest_parsing() -> void:
	var game := Library.parse_manifest('{"id": "robo-quest", "title": "Robo Quest", "version": "1.2.0"}')
	_check(game.id == "robo-quest", "valid manifest keeps its id")
	_check(game.developer == "Binary Blender", "developer defaults to the studio")
	_check(game.accent == "#e0812f", "missing accent gets the default")
	_check(Library.parse_manifest('{"title": "No Id"}').is_empty(), "manifest without id is rejected")
	_check(Library.parse_manifest('{"id": "x", "title": ""}').is_empty(), "manifest without title is rejected")
	_check(Library.parse_manifest('{"id": "Bad Id!", "title": "T"}').is_empty(), "id with spaces/capitals is rejected")
	_check(Library.parse_manifest('not json').is_empty(), "broken JSON is rejected")
	_check(Library.parse_manifest('{"id": "a", "title": "A", "accent": "nope"}').accent == "#e0812f", "bad accent colour falls back")


func _test_scan_merges_installed_and_source() -> void:
	var root := ProjectSettings.globalize_path("user://test_scan")
	_rmdir(root)
	_write(root + "/library/alpha/game.json", '{"id": "alpha", "title": "Alpha", "exe": "Alpha.exe", "cover": "cover.png"}')
	_write(root + "/library/broken/game.json", '{oops')
	_write(root + "/repo/games/alpha/game.json", '{"id": "alpha", "title": "Alpha (source)"}')
	_write(root + "/repo/games/beta/game.json", '{"id": "beta", "title": "beta"}')
	var games := Library.scan(root + "/library", root + "/repo")
	_check(games.size() == 2, "two games found, broken manifest skipped (got %d)" % games.size())
	if games.size() == 2:
		_check(games[0].id == "alpha" and games[1].id == "beta", "sorted by title")
		_check(games[0].title == "Alpha", "installed manifest wins over source")
		_check(games[0].install_dir.ends_with("library/alpha") and games[0].dev_dir.ends_with("games/alpha"), "both copies recorded")
		_check(games[0].cover_path.ends_with("library/alpha/cover.png"), "cover resolved beside the manifest")
		_check(games[1].install_dir == "" and games[1].dev_dir != "", "source-only game")
	_check(Library.scan(root + "/nowhere", "").is_empty(), "missing library folder is just empty")
	_rmdir(root)


func _test_launch_command() -> void:
	var game := {"install_dir": "C:/nope", "exe": "Game.exe", "dev_dir": "C:/src/game"}
	_check(Library.launch_command(game, false, "").is_empty(), "missing exe can't launch")
	var dev := Library.launch_command(game, true, "C:/godot.exe")
	_check(dev.path == "C:/godot.exe" and dev.args == PackedStringArray(["--path", "C:/src/game"]), "source runs through Godot --path")
	_check(Library.launch_command(game, true, "").is_empty(), "no Godot binary, no source launch")


func _test_screen_builds() -> void:
	var main: Control = load("res://main.tscn").instantiate()
	root.add_child(main)
	await process_frame
	_check(main.get_child_count() > 0, "launcher screen builds")
	main.queue_free()
	await process_frame


func _write(path: String, text: String) -> void:
	DirAccess.make_dir_recursive_absolute(path.get_base_dir())
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)


func _rmdir(path: String) -> void:
	if not DirAccess.dir_exists_absolute(path):
		return
	for dir in DirAccess.get_directories_at(path):
		_rmdir(path.path_join(dir))
	for file in DirAccess.get_files_at(path):
		DirAccess.remove_absolute(path.path_join(file))
	DirAccess.remove_absolute(path)
